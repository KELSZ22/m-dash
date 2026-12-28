## In-place presentation only. Runner owns movement, slide timing and clearance.
extends Node3D

signal capture_finished

const JointPose = preload("joint_pose.gd")
const Impact = preload("impact/impact_controller.gd")
const Player = preload("res://features/player/runner.gd")
const MOTION = preload("res://assets/animations/runner_motion.tres")
const VAULT_LIBRARY = preload("res://assets/animations/speed_vault.res")
const DASH_LIBRARY = preload("res://assets/animations/dash.res")
const SLIDE_LIBRARY = preload("res://assets/animations/slide.res")
const BRACE_LIBRARY = preload("res://assets/animations/brace.res")
const RECOVERY_LIBRARY = preload("res://assets/animations/recovery.res")
const RECOVERIES: Array[StringName] = [&"CrouchRecovery", &"ClimbOverRecovery", &"LaneRedirectLeft", &"LaneRedirectRight"]
const LANDINGS: Array[StringName] = [&"LandLight", &"LandNormal", &"LandHeavy"]
const STATES: Array[StringName] = [&"speed_vault", &"Idle", &"Run", &"Sprint", &"JumpStart", &"JumpRise", &"JumpApex", &"Fall",
	&"LandLight", &"LandNormal", &"LandHeavy", &"Recovery", &"SlideEnter", &"SlideSustain", &"SlideExit", &"FrontFlip",
	&"HitLight", &"HitSideLeft", &"HitSideRight", &"HitHeavy", &"HitBrace", &"HitAirborne", &"HitSlide",
	&"Stumble", &"Caught", &"CrouchRecovery", &"ClimbOverRecovery", &"LaneRedirectLeft", &"LaneRedirectRight"]
const PHASES: Array[StringName] = [&"Run", &"ObstacleImpact", &"ImpactRecoil",
	&"CrouchRecovery", &"ClimbOverRecovery", &"LaneRedirectRecovery", &"Accelerate", &"Caught"]

# Replace bindings and the library together when changing character rigs.
@export var player_path: NodePath = ^"Model/AnimationPlayer"
@export var body_path: NodePath = ^"Model/Athlete/Skeleton3D/Body"
@export var motion_library: AnimationLibrary = MOTION
@export_range(.01, 100.0) var stride_metres: float = 5.0
@export_range(.01, 100.0) var sprint_stride_metres: float = 5.0
@export_range(1.0, 30.0) var sprint_threshold: float = 12.0
@export_range(.01, .3) var blend_seconds: float = .08
@export_range(.01, .3) var landing_seconds: float = .105
@export_range(.04, .2) var recovery_seconds: float = .08
@export_range(.005, .08) var action_blend_seconds: float = .032
## Crossfade into an obstacle recovery from any point in the stride.
@export_range(.02, .15) var recovery_blend_seconds: float = .06
@export_range(0.0, 10.0) var light_impact_speed: float = 6.0
@export_range(10.0, 30.0) var heavy_impact_speed: float = 12.0
@export_range(.5, 3.0) var apex_speed: float = 1.55
@export var leg_bones: PackedStringArray = ["Thigh.L", "Shin.L", "Foot.L", "Thigh.R", "Shin.R", "Foot.R"]
@export_range(.05, .4) var foot_forward_length: float = .20
@export_range(.02, .2) var foot_heel_length: float = .08
@export_range(.0, .04) var sole_clearance: float = .025

@export_group("Running posture")
@export_range(14.0, 30.0) var run_lean_degrees: float = 18.6
@export_range(16.0, 32.0) var sprint_lean_degrees: float = 22.4
@export_range(0.0, 10.0) var lane_lean_degrees: float = 7.0
@export_range(.03, .4) var posture_blend_seconds: float = .12
@export var spine_bone: StringName = &"Spine"
@export var head_bone: StringName = &"Head"

var _dash_clip: StringName
var _impact: StringName = &""
var _pelvis: int
var _hands: Vector2i
var _spine: int
var _head: int
var _pitch_offset: float = 0.0
var _bank: float = 0.0
var _heading := 0.0
var _support_leg := -1
var _plant := Vector3.ZERO
var _arms: Vector2i

@onready var body: MeshInstance3D = get_node(body_path)
@onready var animator: AnimationPlayer = get_node(player_path)
var _capturing := false
var _reaction_recovery := false
@onready var reaction: Impact = $"../Impact"
@onready var runner: Player = get_parent()

var tree: AnimationTree
var playback: AnimationNodeStateMachinePlayback
var motion: StringName = &"Run"
## Gameplay-facing recovery state. Clip playback still uses `motion`.
var phase: StringName = &"Run"
var playback_rate: float = 1.0
var _elapsed: float = 0.0
var _previous_state: Player.State = Player.State.RUNNING
var _contact_remaining: float = 0.0
var _skeleton: Skeleton3D
var _joints: JointPose
var _legs: Array[Vector3i] = []
var _sole_probes: Array[PackedVector3Array] = []
var _stunt_clip: StringName = &""
var _stunt_duration: float = 0.0
var _stunt_remaining: float = 0.0


func _ready() -> void:
	process_physics_priority = runner.process_physics_priority + 1
	runner.landed.connect(_on_landed)
	animator.stop()
	motion_library = motion_library.duplicate(false)
	# Override the legacy clips locally. Keep the imported rig and shared library intact.
	for name in [&"SlideEnter", &"SlideLoop", &"SlideExit", &"HitSlide"]:
		if motion_library.has_animation(name):
			motion_library.remove_animation(name)
	for name in SLIDE_LIBRARY.get_animation_list():
		motion_library.add_animation(name, SLIDE_LIBRARY.get_animation(name))
	for name in DASH_LIBRARY.get_animation_list():
		motion_library.add_animation(name, DASH_LIBRARY.get_animation(name))
	for name in RECOVERY_LIBRARY.get_animation_list():
		motion_library.add_animation(name, RECOVERY_LIBRARY.get_animation(name))
	motion_library.add_animation(&"HitBrace", BRACE_LIBRARY.get_animation(&"HitBrace"))
	motion_library.add_animation(&"speed_vault", VAULT_LIBRARY.get_animation(&"speed_vault"))
	animator.add_animation_library(&"athletic", motion_library)
	_skeleton = body.get_node(body.skeleton) as Skeleton3D
	_joints = JointPose.new(_skeleton)
	_pelvis = _skeleton.find_bone(&"Pelvis")
	_arms = Vector2i(_skeleton.find_bone(&"UpperArm.L"), _skeleton.find_bone(&"UpperArm.R"))
	_hands = Vector2i(_skeleton.find_bone(&"Hand.L"), _skeleton.find_bone(&"Hand.R"))
	_spine = _skeleton.find_bone(spine_bone)
	_head = _skeleton.find_bone(head_bone)
	_bind_feet()
	var states := STATES + DASH_LIBRARY.get_animation_list()
	var machine := AnimationNodeStateMachine.new()
	for i in states.size():
		var name := states[i]
		var clip := AnimationNodeAnimation.new()
		clip.animation = StringName("athletic/" + name)
		var branch := AnimationNodeBlendTree.new()
		branch.add_node(&"Clip", clip)
		branch.add_node(&"Rate", AnimationNodeTimeScale.new())
		branch.add_node(&"Phase", AnimationNodeTimeSeek.new())
		branch.connect_node(&"Phase", 0, &"Clip")
		branch.connect_node(&"Rate", 0, &"Phase")
		branch.connect_node(&"output", 0, &"Rate")
		machine.add_node(name, branch, Vector2((i % 3) * 220, (i / 3) * 120))
	for from in states:
		for to in states:
			if from == to:
				continue
			var transition := AnimationNodeStateMachineTransition.new()
			transition.xfade_time = blend_seconds
			if to.begins_with("Hit") or to == &"Stumble" or to in LANDINGS or to in [&"Recovery", &"JumpStart", &"JumpRise", &"JumpApex",
					&"Fall", &"SlideEnter", &"SlideSustain", &"SlideExit"] or from == &"Recovery":
				transition.xfade_time = action_blend_seconds
			if to == &"SlideEnter":
				transition.xfade_time = minf(blend_seconds, runner.movement.slide_entry_seconds * .4)
			if to.begins_with("Dash") or from.begins_with("Dash") or from == &"SlideExit":
				transition.xfade_time = action_blend_seconds
			if to == &"DashStart" and from in [&"Run", &"Sprint"]:
				transition.xfade_time = blend_seconds
			if to in RECOVERIES or from in RECOVERIES or to.begins_with("Hit") or from.begins_with("Hit"):
				transition.xfade_time = recovery_blend_seconds
			if to == &"HitBrace":
				transition.xfade_time = action_blend_seconds
			var curve := Curve.new()
			curve.add_point(Vector2.ZERO, 0.0, 0.0)
			curve.add_point(Vector2.ONE, 0.0, 0.0)
			transition.xfade_curve = curve
			if from in [&"Run", &"Sprint"] and to in [&"Run", &"Sprint"]:
				transition.switch_mode = AnimationNodeStateMachineTransition.SWITCH_MODE_SYNC
			machine.add_transition(from, to, transition)
	tree = AnimationTree.new()
	tree.name = "RunnerAnimationTree"
	add_child(tree)
	tree.anim_player = tree.get_path_to(animator)
	tree.tree_root = machine
	tree.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	playback = tree.get("parameters/playback")
	tree.active = true
	playback.start(motion)
	tree.advance(0.0)


func begin_capture() -> void:
	_capturing = true
	motion = &"Caught"
	phase = &"Caught"
	playback.travel(motion)
	_elapsed = 0.0


func _physics_process(delta: float) -> void:
	# The authored pelvis already includes the arc. Subtract only the
	# hitbox's vertical displacement, keeping all forward movement on Runner.
	if runner.vault:
		position.y = runner.vault.floor_y - runner.global_position.y
	elif position.y != 0.0:
		# On interruption, release the compensation with the impact crossfade.
		position.y = move_toward(position.y, 0.0, delta / recovery_blend_seconds)
	if _capturing:
		tree.advance(delta)
		_joints.apply(motion, 0.0, delta)
		_elapsed += delta
		if _elapsed < blend_seconds + .04:
			_keep_feet_above_floor()
		if _elapsed >= motion_library.get_animation(motion).length + delta:
			_capturing = false
			capture_finished.emit()
		return
	if runner.state == Player.State.STOPPED:
		return
	_elapsed += delta
	var next := _desired_motion()
	phase = _desired_phase()
	if next != motion:
		if next.begins_with("Hit"):
			_reaction_recovery = true
		elif next in [&"Idle", &"Run", &"Sprint", &"JumpStart", &"SlideEnter"]:
			_reaction_recovery = false
		if next.begins_with("Hit") or motion == &"Stumble" or next == &"Stumble" or next in LANDINGS or (
				next in [&"SlideEnter", &"SlideExit", &"Recovery"] or motion in [&"Recovery", &"SlideExit"]):
			_contact_remaining = blend_seconds + .04
		# The five dash clips share grounded boundary keys. Only correct
		# crossfades to other motion sets, preserving the authored toe roll.
		if motion.begins_with("Dash") != next.begins_with("Dash"):
			_contact_remaining = maxf(_contact_remaining, action_blend_seconds)
		if next == &"DashStart" and motion in [&"Run", &"Sprint"]:
			_contact_remaining = maxf(_contact_remaining, blend_seconds)
		var blend := reaction.recovery.blend_seconds() if reaction.recovery.active else recovery_blend_seconds
		if next in RECOVERIES or motion in RECOVERIES or next.begins_with("Hit") or motion.begins_with("Hit"):
			_contact_remaining = maxf(_contact_remaining, blend + .02)
		if next == &"speed_vault" or motion == &"speed_vault":
			_contact_remaining = blend_seconds + .02
		if next in RECOVERIES and reaction.recovery.clip_start >= 0.0:
			_seek(next, reaction.recovery.clip_start)
		elif motion in [&"DashRecovery", &"LaneRedirectRight"] and next in [&"Run", &"Sprint"]:
			# Both actions land left foot first, half a cycle after the right strike.
			_seek(next, motion_library.get_animation(next).length * .5)
		elif motion == &"speed_vault" and next in [&"Run", &"Sprint"]:
			_seek(next, 0.0)
		motion = next
		_elapsed = 0.0
		playback.travel(motion)
		if next.begins_with("Hit"):
			tree.advance(0.0)
	var speed := maxf(0.0, -runner.velocity.z)
	var run_length := motion_library.get_animation(&"Run").length
	var sprint_length := motion_library.get_animation(&"Sprint").length
	playback_rate = speed * (sprint_length / sprint_stride_metres if motion == &"Sprint" else run_length / stride_metres)
	tree.set("parameters/Run/Rate/scale", speed * run_length / stride_metres)
	tree.set("parameters/Sprint/Rate/scale", speed * sprint_length / sprint_stride_metres)
	tree.set("parameters/SlideEnter/Rate/scale",
		motion_library.get_animation(&"SlideEnter").length / runner.movement.slide_entry_seconds)
	tree.set("parameters/SlideExit/Rate/scale",
		motion_library.get_animation(&"SlideExit").length / runner.movement.slide_recovery_seconds)
	if motion.begins_with("Hit"):
		var rate := motion_library.get_animation(motion).length
		rate *= reaction.recovery.hit_rate if reaction.recovery.active else 1.0 / reaction.profile.hit_seconds
		tree.set("parameters/%s/Rate/scale" % motion, rate)
	if motion in RECOVERIES and runner.reacting:
		tree.set("parameters/%s/Rate/scale" % motion, reaction.recovery.clip_rate)
	if motion in LANDINGS:
		tree.set("parameters/%s/Rate/scale" % motion, motion_library.get_animation(motion).length / landing_seconds)
	tree.set("parameters/Recovery/Rate/scale", motion_library.get_animation(&"Recovery").length / recovery_seconds)
	if _stunt_remaining > 0.0:
		tree.set("parameters/FrontFlip/Rate/scale", motion_library.get_animation(&"FrontFlip").length / _stunt_duration)
	if runner.vault:
		_seek(motion, runner.vault.phase * motion_library.get_animation(motion).length)
	tree.advance(delta)
	_apply_posture(delta)
	if reaction.recovery.active:
		_fit_contact()
	_stunt_remaining = maxf(0.0, _stunt_remaining - delta)
	var lifting := motion == &"ClimbOverRecovery" and _elapsed < recovery_blend_seconds
	if _contact_remaining > 0.0 and (runner.is_on_floor() or lifting):
		_keep_feet_above_floor()
		_contact_remaining -= delta
	var progress := playback.get_current_play_position() / maxf(.001, playback.get_current_length())
	_joints.apply(motion, progress, delta)
	_previous_state = runner.state


## Keep the leading joints inside the contact plane during the short blend
## from an arbitrary stride. The body and the rig root never receive motion.
func _fit_contact() -> void:
	var recovery := reaction.recovery
	if motion == &"CrouchRecovery":
		# The hero's hair clears the beam later than the base rig's forehead.
		var t := playback.get_current_play_position()
		var tuck := smoothstep(.04, .105, t) * (1.0 - smoothstep(.18, .30, t))
		var spine := _bone_pose(_spine).basis.get_rotation_quaternion()
		_set_bone_rotation(_spine, Quaternion(Vector3.RIGHT, deg_to_rad(25.5 * tuck)) * spine)
	if recovery.plan.side_contact or not (recovery.in_impact_sequence() or motion.begins_with("HitSide")):
		return
	# The leading arm of a glancing hit swings wider than the upright brace.
	if motion.begins_with("HitSide"):
		var left := motion == &"HitSideLeft"
		var arm := _arms.x if left else _arms.y
		var fade := 1.0 - smoothstep(.13, .20, playback.get_current_play_position())
		var sweep := Quaternion(Vector3.UP, (-.17 if left else .17) * fade)
		_set_bone_rotation(arm, sweep * _bone_pose(arm).basis.get_rotation_quaternion())
	if motion == &"HitAirborne":
		var flex := 1.0 - smoothstep(.025, .09, playback.get_current_play_position())
		var lift := Quaternion(Vector3.RIGHT, -.80 * flex)
		_set_bone_rotation(_hands.x, lift * _bone_pose(_hands.x).basis.get_rotation_quaternion())
		_set_bone_rotation(_hands.y, lift * _bone_pose(_hands.y).basis.get_rotation_quaternion())
	var reach := _bone_pose(_head).origin.z + .16
	var hand_length := .15 if motion == &"HitAirborne" else .11
	reach = maxf(reach, maxf(_bone_pose(_hands.x).origin.z, _bone_pose(_hands.y).origin.z) + hand_length)
	for leg in _legs:
		reach = maxf(reach, _bone_pose(leg.y).origin.z + .07)
		reach = maxf(reach, _bone_pose(leg.z).origin.z + foot_forward_length)
	var margin := .05 if motion.begins_with("HitSide") else .005
	var excess := clampf(reach + margin - recovery.face_distance(), 0.0, runner.half_depth())
	if excess > .0:
		var pelvis := _skeleton.get_bone_pose_position(_pelvis)
		pelvis += _bone_pose(_skeleton.get_bone_parent(_pelvis)).basis.inverse() * Vector3.FORWARD * excess
		_skeleton.set_bone_pose_position(_pelvis, pelvis)


func _apply_posture(delta: float) -> void:
	if _spine < 0 or _head < 0:
		return
	var pitch := 0.0
	var bank := 0.0
	var heading := 0.0
	var running := motion == &"Run" or motion == &"Sprint"
	if running:
		pitch = sprint_lean_degrees - 22.4 if motion == &"Sprint" else run_lean_degrees - 18.6
	var travel := runner.get_real_velocity()
	if not runner.reacting and (running or motion.begins_with("Dash") or motion in [
			&"JumpStart", &"JumpRise", &"JumpApex", &"Fall"]):
		var pace := runner.movement.lane_pace(runner.lane_width)
		var direction := clampf(travel.x / pace, -1.0, 1.0)
		bank = lane_lean_degrees * direction * (1.0 if running else .32)
		if running:
			heading = clampf(atan2(-travel.x, maxf(.1, -travel.z)), -.52, .52)
	var weight := 1.0 - exp(-3.0 * delta / posture_blend_seconds)
	_pitch_offset = lerpf(_pitch_offset, pitch, weight)
	_bank = lerpf(_bank, bank, weight)
	_heading = lerpf(_heading, heading, weight)
	if not running or runner.reacting:
		_support_leg = -1
	# A slide has a planted palm. Banking it would push the hand below the roof.
	if runner.reacting or motion.begins_with("Slide"):
		return
	if absf(_pitch_offset) + absf(_bank) + absf(_heading) < .001 and _support_leg < 0:
		return
	# Local +Z faces up the course. Turn the stride into the diagonal, then
	# counter-rotate the shoulders and keep the gaze level. The original
	# cycle supplies foot contact, knee flexion and opposing arm swing.
	var gaze := _bone_pose(_head).basis.get_rotation_quaternion()
	var spine := _bone_pose(_spine).basis.get_rotation_quaternion()
	var roll := Quaternion(Vector3.BACK, deg_to_rad(_bank))
	if running:
		var hips := _bone_pose(_pelvis).basis.get_rotation_quaternion()
		_set_bone_rotation(_pelvis, Quaternion(Vector3.UP, _heading) * hips)
		_plant_step(travel)
	var yaw := Quaternion(Vector3.UP, _heading * .25)
	_set_bone_rotation(_spine, roll * yaw * Quaternion(Vector3.RIGHT, deg_to_rad(_pitch_offset)) * spine)
	if running:
		var balance := Quaternion(Vector3.BACK, deg_to_rad(-_bank * 1.6))
		_set_bone_rotation(_arms.x, balance * _bone_pose(_arms.x).basis.get_rotation_quaternion())
		_set_bone_rotation(_arms.y, balance * _bone_pose(_arms.y).basis.get_rotation_quaternion())
	_set_bone_rotation(_head, gaze)


## Both cycles strike right at 0 and left at 0.5. Lead the ankle into
## contact, then subtract actual travel until toe-off. Keeping the anchor in
## model space avoids drift when the course origin is rebased.
func _plant_step(travel: Vector3) -> void:
	if _legs.size() != 2 or playback.get_current_length() <= .0:
		return
	var cycle := playback.get_current_play_position() / playback.get_current_length() + .00001
	var leg := 0 if cycle >= .35 and cycle < .85 else 1
	var t := fposmod(cycle + .15, .5) - .15
	if t < .0 or t >= .21:
		_support_leg = -1
	if t < -.10 or t >= .21:
		return
	var bones := _legs[leg]
	var foot := _bone_pose(bones.z)
	var target := foot.origin
	var planting := leg != _support_leg and t >= 0.0
	if leg != _support_leg:
		var straight := Quaternion(Vector3.UP, -_heading) * foot.origin
		var slope := clampf(-travel.x / maxf(1.0, -travel.z), -.9, .9)
		straight.x += slope * straight.z
		target = target.lerp(straight, smoothstep(-.10, .0, t))
	else:
		_plant -= _skeleton.global_basis.inverse() * runner.get_position_delta()
		target = target.lerp(_plant, 1.0 - smoothstep(.125, .21, t))
	target.y = foot.origin.y
	# Release an unreachable plant on abrupt reversals, without stretching.
	var correction := (target - foot.origin).limit_length(.19)
	_place_ankle(bones, foot, foot.origin + correction)
	if planting:
		_plant = _bone_pose(bones.z).origin
		_support_leg = leg


func _seek(clip: StringName, seconds: float) -> void:
	tree.set("parameters/%s/Phase/seek_request" % clip, seconds)


func set_dash_phase(clip: StringName, seconds: float) -> void:
	_dash_clip = clip
	if clip == &"":
		return
	# Repeat the moving hold at authored cadence for long boosts.
	var length := motion_library.get_animation(clip).length
	var cycles := maxi(1, roundi(seconds / length)) if clip == &"DashSustain" else 1
	tree.set("parameters/%s/Rate/scale" % clip, length * cycles / seconds)


func start_stunt(clip: StringName, seconds: float) -> void:
	if clip != &"FrontFlip" or seconds <= 0.0 or runner.state != Player.State.AIRBORNE:
		return
	_stunt_clip = clip
	_stunt_duration = seconds
	_stunt_remaining = seconds


func end_stunt() -> void:
	_stunt_remaining = 0.0
	_stunt_clip = &""


func _bind_feet() -> void:
	for chain in range(0, leg_bones.size() - 2, 3):
		var indices := Vector3i(_skeleton.find_bone(leg_bones[chain]),
			_skeleton.find_bone(leg_bones[chain + 1]), _skeleton.find_bone(leg_bones[chain + 2]))
		if indices.x < 0 or indices.y < 0 or indices.z < 0:
			continue
		_legs.append(indices)
		var foot := _skeleton.get_bone_global_rest(indices.z)
		var points := PackedVector3Array()
		for forward in [-foot_heel_length, foot_forward_length]:
			for side in [-.06, .06]:
				points.append(foot.affine_inverse() * Vector3(foot.origin.x + side, .0, forward))
		_sole_probes.append(points)


func _bone_pose(index: int) -> Transform3D:
	var pose := _skeleton.get_bone_pose(index)
	var parent := _skeleton.get_bone_parent(index)
	while parent >= 0:
		pose = _skeleton.get_bone_pose(parent) * pose
		parent = _skeleton.get_bone_parent(parent)
	return pose


func _set_bone_rotation(index: int, rotation: Quaternion) -> void:
	var parent := _bone_pose(_skeleton.get_bone_parent(index)).basis.get_rotation_quaternion()
	_skeleton.set_bone_pose_rotation(index, (parent.inverse() * rotation).normalized())


func _keep_feet_above_floor() -> void:
	# Quaternion crossfades can arc a support foot below the floor even when both
	# clips are clean. Correct only these short transitions, preserving foot roll
	# and the authored knee bend. This never displaces the CharacterBody3D.
	for chain in _legs.size():
		var bones := _legs[chain]
		var foot := _bone_pose(bones.z)
		var minimum := INF
		for point in _sole_probes[chain]:
			minimum = minf(minimum, (foot * point).y)
		# The impact clips already have grounded support keys. Keep the
		# larger transition margin for ordinary slide crossfades.
		var clearance := minf(sole_clearance, .007) if _reaction_recovery and motion != &"ClimbOverRecovery" else sole_clearance
		if minimum >= clearance:
			continue
		var ankle := foot.origin + Vector3.UP * (clearance - minimum)
		_place_ankle(bones, foot, ankle)


func _place_ankle(bones: Vector3i, foot: Transform3D, ankle: Vector3) -> void:
	var thigh := _bone_pose(bones.x)
	var shin := _bone_pose(bones.y)
	var l1 := thigh.origin.distance_to(shin.origin)
	var l2 := shin.origin.distance_to(foot.origin)
	# Prioritize sole height when a diagonal step reaches full extension.
	var reach := l1 + l2 - .001
	var offset := ankle - thigh.origin
	var radius := sqrt(maxf(0.0, reach * reach - offset.y * offset.y))
	var horizontal := Vector2(offset.x, offset.z).limit_length(radius)
	ankle = thigh.origin + Vector3(horizontal.x, offset.y, horizontal.y)
	var axis := (ankle - thigh.origin).normalized()
	var distance := clampf(ankle.distance_to(thigh.origin), absf(l1 - l2) + .001, l1 + l2 - .001)
	var pole := shin.origin - thigh.origin.lerp(foot.origin, l1 / (l1 + l2))
	var bend := (pole - axis * pole.dot(axis)).normalized()
	var along := (distance * distance + l1 * l1 - l2 * l2) / (2.0 * distance)
	var knee := axis * along + bend * sqrt(maxf(0.0, l1 * l1 - along * along))
	_set_bone_rotation(bones.x, Quaternion(thigh.basis.y.normalized(), knee.normalized()) * thigh.basis.get_rotation_quaternion())
	shin = _bone_pose(bones.y)
	var lower := axis * distance - knee
	_set_bone_rotation(bones.y, Quaternion(shin.basis.y.normalized(), lower.normalized()) * shin.basis.get_rotation_quaternion())
	_set_bone_rotation(bones.z, foot.basis.get_rotation_quaternion())


func _on_landed(speed: float) -> void:
	if reaction.clip == &"HitAirborne":
		_impact = &"LandHeavy"
		return
	_impact = &"LandNormal"
	if speed < light_impact_speed:
		_impact = &"LandLight"
	elif speed >= heavy_impact_speed:
		_impact = &"LandHeavy"


## Highest priority first. Capture is handled before this is called.
## 1 Dash, unless a collision has already cancelled it
## 2 Landing contact, held briefly even during a redirect
## 3 The single active collision or obstacle recovery clip
## 4 Airborne: front flip, then jump phases
## 5 Slide
## 6 Stumble, slide exit, landing and Recovery tails, in that order
## 7 Idle, Run, Sprint
func _desired_motion() -> StringName:
	if runner.vault:
		_impact = &""
		return &"speed_vault"
	if _dash_clip != &"" and not runner.reacting:
		_impact = &""
		return _dash_clip
	if runner.reacting and reaction.recovery.in_impact_sequence() and reaction.clip == &"HitBrace":
		_impact = &""
		return reaction.clip
	if _impact != &"":
		var result := _impact
		_impact = &""
		return result
	if runner.reacting:
		if motion in LANDINGS and _elapsed < landing_seconds:
			return motion
		# A touchdown during a redirect must not restart the airborne hit.
		if reaction.clip == &"HitAirborne" and runner.is_on_floor():
			if motion in LANDINGS or (motion == &"Stumble" and _elapsed < motion_library.get_animation(motion).length):
				return &"Stumble"
			return &"Run"
		return reaction.clip
	# The baked paths already end on a run strike. Go directly into that
	# stride, leaving buffered jumps and slides free to take priority.
	if motion in RECOVERIES and runner.state == Player.State.RUNNING:
		return &"Run"
	if runner.state == Player.State.AIRBORNE:
		if _stunt_remaining > 0.0:
			return _stunt_clip
		var vertical := runner.velocity.y
		if vertical > apex_speed:
			if _previous_state != Player.State.AIRBORNE or (motion == &"JumpStart" and _elapsed < .10):
				return &"JumpStart"
			return &"JumpRise"
		if vertical >= -apex_speed and motion in [&"JumpStart", &"JumpRise", &"JumpApex"]:
			return &"JumpApex"
		return &"Fall"
	if runner.state == Player.State.SLIDING:
		if _previous_state != Player.State.SLIDING:
			return &"SlideEnter"
		if motion == &"SlideEnter" and _elapsed < runner.movement.slide_entry_seconds:
			return &"SlideEnter"
		return &"SlideSustain"
	if motion in [&"HitHeavy", &"HitSideRight", &"HitSideLeft"]:
		return &"Stumble"
	if motion == &"Stumble":
		return motion if _elapsed < motion_library.get_animation(motion).length else &"Recovery"
	if motion == &"HitLight":
		return &"Recovery"
	# A wall redirect ends in RECOVERING with the slide brace still held.
	# Unfold the lead knee before returning to the running stride.
	if _previous_state == Player.State.SLIDING or motion == &"HitSlide":
		return &"SlideExit"
	if motion == &"SlideExit":
		if _elapsed < runner.movement.slide_recovery_seconds:
			return motion
		if _reaction_recovery:
			return &"Recovery"
	if motion in LANDINGS:
		return motion if _elapsed < landing_seconds else &"Recovery"
	if motion == &"Recovery" and _elapsed < recovery_seconds:
		return motion
	if -runner.velocity.z < .05:
		return &"Idle"
	# Hysteresis avoids toggling near the sprint threshold. Ignore lane velocity.
	var threshold := sprint_threshold - .5 if motion == &"Sprint" else sprint_threshold
	return &"Sprint" if -runner.velocity.z >= threshold else &"Run"


func _desired_phase() -> StringName:
	if runner.vault:
		return &"speed_vault"
	if _capturing or motion == &"Caught":
		return &"Caught"
	if reaction.recovery.active:
		return reaction.recovery.presentation
	if runner.reacting and reaction.clip.begins_with("Hit"):
		return &"ObstacleImpact"
	if runner.reacting or runner.stumble_scale < .999 or motion == &"Recovery":
		return &"Accelerate"
	if motion in [&"Run", &"Sprint", &"Idle"]:
		return &"Run"
	return phase if phase != &"" else &"Run"
