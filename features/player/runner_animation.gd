## In-place presentation only. Runner owns movement, slide timing and clearance.
extends Node3D

signal capture_finished

const JointPose = preload("joint_pose.gd")
const Impact = preload("impact/impact_controller.gd")
const Player = preload("res://features/player/runner.gd")
const MOTION = preload("res://assets/animations/runner_motion.tres")
const ROLL_LIBRARY = preload("res://assets/animations/air_roll.res")
const SPRINT_LIBRARY = preload("res://assets/animations/sprint.res")
const VAULT_LIBRARY = preload("res://assets/animations/speed_vault.res")
const STRIDES: Array[StringName] = [&"Run", &"Sprint", &"DashSprint"]
const SLIDE_LIBRARY = preload("res://assets/animations/slide.res")
const BRACE_LIBRARY = preload("res://assets/animations/brace.res")
const RECOVERY_LIBRARY = preload("res://assets/animations/recovery.res")
const RECOVERIES: Array[StringName] = [&"CrouchRecovery", &"ClimbOverRecovery", &"LaneRedirectLeft", &"LaneRedirectRight"]
const LANDINGS: Array[StringName] = [&"LandLight", &"LandNormal", &"LandHeavy"]
const STATES: Array[StringName] = [&"AirRollPrepare", &"GroundRoll", &"speed_vault", &"Idle", &"Run", &"JumpStart", &"JumpRise", &"JumpApex", &"Fall",
	&"LandLight", &"LandNormal", &"LandHeavy", &"Recovery", &"SlideEnter", &"SlideSustain", &"SlideExit", &"FrontFlip",
	&"HitLight", &"HitSideLeft", &"HitSideRight", &"HitHeavy", &"HitBrace", &"HitAirborne", &"HitSlide",
	&"Stumble", &"Caught", &"CrouchRecovery", &"ClimbOverRecovery", &"LaneRedirectLeft", &"LaneRedirectRight"]
const PHASES: Array[StringName] = [&"Run", &"ObstacleImpact", &"ImpactRecoil",
	&"CrouchRecovery", &"ClimbOverRecovery", &"LaneRedirectRecovery", &"Accelerate", &"Caught"]

# Replace bindings and the library together when changing character rigs.
@export var player_path: NodePath = ^"Model/AnimationPlayer"
@export var body_path: NodePath = ^"Model/Athlete/Skeleton3D/Body"
@export var motion_library: AnimationLibrary = MOTION
@export_range(.01, 100.0) var stride_metres: float = 4.8
@export_range(.04, .3) var intensity_blend_seconds: float = .12
## Cadence at the 2.5x difficulty cap. Stride length grows so playback
## does not race the whole cycle as speed rises.
@export_range(2.2, 3.2) var maximum_cadence := 2.52
@export_range(1.0, 30.0) var sprint_threshold: float = 12.0
@export_range(.01, .3) var blend_seconds: float = .08
## Spread opposite-foot entries over the first few physics ticks.
@export_range(.04, .12) var stride_exit_seconds: float = .115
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
@export_range(14.0, 30.0) var run_lean_degrees: float = 21.0
@export_range(16.0, 32.0) var sprint_lean_degrees: float = 27.0
@export_range(0.0, 10.0) var lane_lean_degrees: float = 7.0
@export_range(.03, .4) var posture_blend_seconds: float = .16
@export var spine_bone: StringName = &"Spine"
@export var head_bone: StringName = &"Head"

var under_pressure := false
var stride_intensity := 0.0
var _blend_from: Array[Quaternion] = []
var _blend_hips: Vector3
var _pose_blend := 1.0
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
var _arm_cycle := -1.0
var _arm_tracks: Dictionary = {}


func _ready() -> void:
	process_physics_priority = runner.process_physics_priority + 1
	runner.landed.connect(_on_landed)
	animator.stop()
	motion_library = motion_library.duplicate(false)
	for name in ROLL_LIBRARY.get_animation_list():
		motion_library.add_animation(name, ROLL_LIBRARY.get_animation(name))
	for name in SPRINT_LIBRARY.get_animation_list():
		if motion_library.has_animation(name):
			motion_library.remove_animation(name)
		motion_library.add_animation(name, SPRINT_LIBRARY.get_animation(name))
	# Override the legacy clips locally. Keep the imported rig and shared library intact.
	for name in [&"SlideEnter", &"SlideLoop", &"SlideExit", &"HitSlide"]:
		if motion_library.has_animation(name):
			motion_library.remove_animation(name)
	for name in SLIDE_LIBRARY.get_animation_list():
		motion_library.add_animation(name, SLIDE_LIBRARY.get_animation(name))
	for name in RECOVERY_LIBRARY.get_animation_list():
		motion_library.add_animation(name, RECOVERY_LIBRARY.get_animation(name))
	motion_library.add_animation(&"HitBrace", BRACE_LIBRARY.get_animation(&"HitBrace"))
	motion_library.add_animation(&"speed_vault", VAULT_LIBRARY.get_animation(&"speed_vault"))
	animator.add_animation_library(&"athletic", motion_library)
	_skeleton = body.get_node(body.skeleton) as Skeleton3D
	_joints = JointPose.new(_skeleton)
	_blend_from.resize(_skeleton.get_bone_count())
	_pelvis = _skeleton.find_bone(&"Pelvis")
	_arms = Vector2i(_skeleton.find_bone(&"UpperArm.L"), _skeleton.find_bone(&"UpperArm.R"))
	_hands = Vector2i(_skeleton.find_bone(&"Hand.L"), _skeleton.find_bone(&"Hand.R"))
	_spine = _skeleton.find_bone(spine_bone)
	_head = _skeleton.find_bone(head_bone)
	_bind_feet()
	_bind_arm_tracks()
	var states := STATES
	var machine := AnimationNodeStateMachine.new()
	for i in states.size():
		var name := states[i]
		var branch := AnimationNodeBlendTree.new()
		if name == &"Run":
			# One clock for the three in-place cycles, even when a sample has
			# zero weight. Dash phase events never restart the planted foot.
			var space := AnimationNodeBlendSpace1D.new()
			space.min_space = 0.0
			space.max_space = 2.0
			space.sync = true
			for index in STRIDES.size():
				space.add_blend_point(_clip_node(STRIDES[index]), float(index), -1, STRIDES[index])
			branch.add_node(&"Clip", space)
		else:
			# Air and ground sample one forward turn at the controller's phase.
			branch.add_node(&"Clip", _clip_node(&"GroundRoll" if name == &"AirRollPrepare" else name))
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
			if from == &"Run" and to in [&"JumpStart", &"SlideEnter"]:
				var limit := runner.movement.slide_entry_seconds * .55 if to == &"SlideEnter" else .10
				transition.xfade_time = minf(stride_exit_seconds, limit)
			if from == &"SlideExit":
				transition.xfade_time = action_blend_seconds
			if to in RECOVERIES or from in RECOVERIES or to.begins_with("Hit") or from.begins_with("Hit"):
				transition.xfade_time = recovery_blend_seconds
			if to == &"HitBrace":
				transition.xfade_time = action_blend_seconds
			var curve := Curve.new()
			curve.add_point(Vector2.ZERO, 0.0, 0.0)
			curve.add_point(Vector2.ONE, 0.0, 0.0)
			transition.xfade_curve = curve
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


func _clip_node(name: StringName) -> AnimationNodeAnimation:
	var clip := AnimationNodeAnimation.new()
	clip.animation = StringName("athletic/" + name)
	return clip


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
			_contact_remaining = maxf(blend_seconds + .04, stride_exit_seconds)
		var blend := reaction.recovery.blend_seconds() if reaction.recovery.active else recovery_blend_seconds
		if next in RECOVERIES or motion in RECOVERIES or next.begins_with("Hit") or motion.begins_with("Hit"):
			_contact_remaining = maxf(_contact_remaining, blend + .02)
		if next == &"GroundRoll":
			_contact_remaining = .04
		if next == &"speed_vault" or motion == &"speed_vault":
			_contact_remaining = blend_seconds + .02
		if motion.begins_with("Slide") and next == &"JumpStart":
			_contact_remaining = maxf(_contact_remaining, .08)
		if next in RECOVERIES and reaction.recovery.clip_start >= 0.0:
			_seek(next, reaction.recovery.clip_start)
		var previous_node := &"Run" if is_striding() else motion
		motion = next
		var node := &"Run" if is_striding() else motion
		_elapsed = 0.0
		if node != previous_node:
			if node == &"Run" and previous_node in [&"speed_vault", &"LaneRedirectLeft",
					&"ClimbOverRecovery", &"CrouchRecovery", &"SlideExit", &"Recovery"]:
				# These animations finish on the right strike. Right redirects
				# finish on the left strike at the beginning of the loop.
				_seek(node, motion_library.get_animation(node).length * .5)
			var slide_cancel := previous_node.begins_with("Slide") and node in [&"JumpStart", &"speed_vault"]
			if slide_cancel or node in [&"AirRollPrepare", &"GroundRoll"]:
				# Travel queues behind a running crossfade. Start on this physics
				# tick and blend from the actual pose, even during slide entry.
				if previous_node != &"AirRollPrepare":
					_blend_hips = _skeleton.get_bone_pose_position(_pelvis)
					for i in _blend_from.size():
						_blend_from[i] = _skeleton.get_bone_pose_rotation(i)
					_pose_blend = 0.0
				playback.start(node)
			else:
				_pose_blend = 1.0
				if previous_node == &"GroundRoll" and node == &"Run":
					# The authored exit matches strike zero. Travel would sample it twice.
					playback.start(node)
				else:
					playback.travel(node)
		if next.begins_with("Hit"):
			tree.advance(0.0)
	var speed := maxf(0.0, -runner.velocity.z)
	var run_length := motion_library.get_animation(&"Run").length
	var cycle := playback.get_current_play_position() / run_length if is_striding() else 0.0
	playback_rate = stride_rate(speed, cycle, delta)
	tree.set("parameters/Run/Rate/scale", playback_rate)
	var intensity := intensity_for(speed)
	if under_pressure:
		intensity = 1.0
	if motion.begins_with("Dash"):
		intensity = 2.0
	stride_intensity = move_toward(stride_intensity, intensity, delta / intensity_blend_seconds)
	tree.set("parameters/Run/Clip/blend_position", stride_intensity)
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
	elif motion in [&"AirRollPrepare", &"GroundRoll"]:
		_seek(motion, runner.roll_progress() * motion_library.get_animation(&"GroundRoll").length)
	tree.advance(delta)
	if _pose_blend < 1.0:
		_pose_blend = minf(1.0, _pose_blend + delta / .064)
		var weight := smoothstep(0.0, 1.0, _pose_blend)
		for i in _blend_from.size():
			var target := _skeleton.get_bone_pose_rotation(i)
			_skeleton.set_bone_pose_rotation(i, _blend_from[i].slerp(target, weight))
		_skeleton.set_bone_pose_position(_pelvis, _blend_hips.lerp(_skeleton.get_bone_pose_position(_pelvis), weight))
	_drive_arms(delta, speed)
	_apply_posture(delta)
	if reaction.recovery.active:
		_fit_contact()
	_stunt_remaining = maxf(0.0, _stunt_remaining - delta)
	var lifting := motion == &"ClimbOverRecovery" and _elapsed < recovery_blend_seconds
	# Slide-to-jump starts airborne on the takeoff tick, so keep the soles
	# above the roof until the pose blend has lifted the trail foot.
	var takeoff := motion == &"JumpStart" and runner.global_position.y < .45
	if _contact_remaining > 0.0 and (runner.is_on_floor() or lifting or takeoff):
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


func intensity_for(speed: float) -> float:
	var base_speed := runner.movement.speed
	if base_speed <= 0.0:
		return 0.0
	return smoothstep(base_speed, base_speed * 2.5, speed)


func cadence_for(speed: float) -> float:
	var base_speed := runner.movement.speed
	var base_cadence := base_speed / stride_metres
	if speed <= base_speed or base_speed <= 0.0:
		return speed / stride_metres
	var t := smoothstep(base_speed, base_speed * 2.5, speed)
	return lerpf(base_cadence, maximum_cadence, t)


func stride_length_for(speed: float) -> float:
	var cadence := cadence_for(speed)
	return speed / cadence if cadence > .001 else stride_metres


## Keep the authored plant locked to travel. Above the base pace, lengthen
## the stride and spend the extra cycle time in flight instead of racing
## the arms and legs together.
func stride_rate(speed: float, cycle: float, delta: float) -> float:
	var length := motion_library.get_animation(&"Run").length
	if delta <= 0.0 or speed <= 0.0:
		return 0.0
	var cadence := cadence_for(speed)
	var authored := speed / stride_metres
	if cadence >= authored - .0001:
		return speed * length / stride_metres
	var half_step := .5 / cadence
	var stance := .125 * stride_metres / speed
	var swing := maxf(half_step - stance, .001)
	var phase := fposmod(cycle, .5)
	var next := _half_phase(_half_time(phase, stance, swing) + delta, stance, swing)
	if next < phase:
		next += .5
	return (next - phase) * length / delta


func _swing_ease(stance: float, swing: float) -> float:
	var stance_rate := .125 / maxf(stance, .0001)
	var limit := .375 / maxf(stance_rate, .0001)
	return minf(.024, minf(swing * .22, limit * .85))


func _swing_cruise_rate(stance: float, swing: float) -> float:
	var ease := _swing_ease(stance, swing)
	var stance_rate := .125 / maxf(stance, .0001)
	return maxf(.001, (.375 - ease * stance_rate) / maxf(swing - ease, .0001))


func _ease_phase(elapsed: float, duration: float, from_rate: float, to_rate: float) -> float:
	var u := clampf(elapsed / maxf(duration, .0001), 0.0, 1.0)
	var eased := u * u * u - .5 * u * u * u * u
	return duration * (from_rate * u + (to_rate - from_rate) * eased)


## Convert a half-cycle phase into seconds. Contact stays linear so the
## support foot can lock. Rate changes happen only while the foot is airborne.
func _half_time(phase: float, stance: float, swing: float) -> float:
	var wrapped := fposmod(phase, .5)
	if wrapped <= .125:
		return wrapped / .125 * stance
	var ease := _swing_ease(stance, swing)
	var stance_rate := .125 / maxf(stance, .0001)
	var cruise := _swing_cruise_rate(stance, swing)
	var target := wrapped - .125
	var low := 0.0
	var high := swing
	for _i in 14:
		var mid := (low + high) * .5
		if _swing_phase(mid, swing, ease, stance_rate, cruise) < target:
			low = mid
		else:
			high = mid
	return stance + (low + high) * .5


func _half_phase(time: float, stance: float, swing: float) -> float:
	var half_step := stance + swing
	var wrapped := time
	while wrapped >= half_step:
		wrapped -= half_step
	while wrapped < 0.0:
		wrapped += half_step
	if wrapped <= stance:
		return wrapped / maxf(stance, .0001) * .125
	var ease := _swing_ease(stance, swing)
	var stance_rate := .125 / maxf(stance, .0001)
	var cruise := _swing_cruise_rate(stance, swing)
	return .125 + _swing_phase(wrapped - stance, swing, ease, stance_rate, cruise)


func _swing_phase(elapsed: float, swing: float, ease: float, stance_rate: float, cruise: float) -> float:
	var t := clampf(elapsed, 0.0, swing)
	if t <= ease:
		return _ease_phase(t, ease, stance_rate, cruise)
	var exit_start := swing - ease
	var cruise_phase := _ease_phase(ease, ease, stance_rate, cruise) + cruise * maxf(exit_start - ease, 0.0)
	if t <= exit_start:
		return _ease_phase(ease, ease, stance_rate, cruise) + cruise * (t - ease)
	return cruise_phase + _ease_phase(t - exit_start, ease, cruise, stance_rate)


func is_striding() -> bool:
	return motion == &"Run" or motion == &"Sprint" or motion.begins_with("Dash")


func _bind_arm_tracks() -> void:
	_arm_tracks.clear()
	for clip_name in STRIDES:
		var clip := motion_library.get_animation(clip_name)
		var tracks := {}
		for track in clip.get_track_count():
			if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
				continue
			var bone := String(clip.track_get_path(track).get_subname(0))
			if bone.begins_with("UpperArm") or bone.begins_with("Forearm") or bone.begins_with("Hand"):
				tracks[bone] = track
		_arm_tracks[clip_name] = tracks


func _clip_arm_rotation(clip_name: StringName, bone: String, time: float) -> Quaternion:
	var clip := motion_library.get_animation(clip_name)
	var tracks: Dictionary = _arm_tracks.get(clip_name, {})
	if not tracks.has(bone):
		return _skeleton.get_bone_pose_rotation(_skeleton.find_bone(bone))
	return clip.rotation_track_interpolate(int(tracks[bone]), time)


func _blended_arm_rotation(bone: String, time: float) -> Quaternion:
	if stride_intensity <= 1.0:
		return _clip_arm_rotation(&"Run", bone, time).slerp(
			_clip_arm_rotation(&"Sprint", bone, time), stride_intensity)
	return _clip_arm_rotation(&"Sprint", bone, time).slerp(
		_clip_arm_rotation(&"DashSprint", bone, time), stride_intensity - 1.0)


## Keep the arm pump on the capped cadence. Contact still speeds the legs
## so the planted foot can lock, without whipping the hands through the same spike.
func _drive_arms(delta: float, speed: float) -> void:
	if not is_striding() or runner.reacting or speed <= 0.0:
		_arm_cycle = -1.0
		return
	var length := motion_library.get_animation(&"Run").length
	var cycle := playback.get_current_play_position() / length
	if _arm_cycle < 0.0:
		_arm_cycle = cycle
	else:
		_arm_cycle = fposmod(_arm_cycle + cadence_for(speed) * delta, 1.0)
		var drift := fposmod(cycle - _arm_cycle + .5, 1.0) - .5
		if absf(drift) > .14:
			_arm_cycle = fposmod(_arm_cycle + drift * .12, 1.0)
	var time := _arm_cycle * length
	for bone in ["UpperArm.L", "Forearm.L", "Hand.L", "UpperArm.R", "Forearm.R", "Hand.R"]:
		var index := _skeleton.find_bone(bone)
		if index >= 0:
			_skeleton.set_bone_pose_rotation(index, _blended_arm_rotation(bone, time))


func _apply_posture(delta: float) -> void:
	if _spine < 0 or _head < 0:
		return
	var pitch := 0.0
	var bank := 0.0
	var heading := 0.0
	var running := is_striding()
	if running:
		var drive := clampf(stride_intensity, 0.0, 1.0)
		pitch = (sprint_lean_degrees - run_lean_degrees) * drive
		if stride_intensity > 1.0:
			pitch += 1.6 * (stride_intensity - 1.0)
	var travel := runner.get_real_velocity()
	if not runner.reacting and (running or motion in [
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
	if runner.reacting or motion.begins_with("Slide") or motion in [&"AirRollPrepare", &"GroundRoll"]:
		return
	# Local +Z faces up the course. Turn the stride into the diagonal, then
	# counter-rotate the shoulders and keep the gaze level. The original
	# cycle supplies foot contact, knee flexion and opposing arm swing.
	# Plant the support foot even on a straight stride so travel cannot skate.
	var gaze := _bone_pose(_head).basis.get_rotation_quaternion()
	var spine := _bone_pose(_spine).basis.get_rotation_quaternion()
	if running:
		var hips := _bone_pose(_pelvis).basis.get_rotation_quaternion()
		_set_bone_rotation(_pelvis, Quaternion(Vector3.UP, _heading) * hips)
		_plant_step(travel)
	if absf(_pitch_offset) + absf(_bank) + absf(_heading) < .001:
		return
	var roll := Quaternion(Vector3.BACK, deg_to_rad(_bank))
	var yaw := Quaternion(Vector3.UP, _heading * .25)
	_set_bone_rotation(_spine, roll * yaw * Quaternion(Vector3.RIGHT, deg_to_rad(_pitch_offset)) * spine)
	if running:
		var balance := Quaternion(Vector3.BACK, deg_to_rad(-_bank * 1.6))
		_set_bone_rotation(_arms.x, balance * _bone_pose(_arms.x).basis.get_rotation_quaternion())
		_set_bone_rotation(_arms.y, balance * _bone_pose(_arms.y).basis.get_rotation_quaternion())
	_set_bone_rotation(_head, gaze)


## Strike left at 0 and right at 0.5. Lead the ankle into
## contact, then subtract actual travel until toe-off. Keeping the anchor in
## model space avoids drift when the course origin is rebased.
func _plant_step(travel: Vector3) -> void:
	if _legs.size() != 2 or playback.get_current_length() <= .0:
		return
	var cycle := playback.get_current_play_position() / playback.get_current_length() + .00001
	var leg := 1 if cycle >= .35 and cycle < .85 else 0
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


func set_dash_phase(clip: StringName, _seconds: float) -> void:
	_dash_clip = clip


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
	if runner.state == Player.State.GROUND_ROLL:
		_impact = &""
		return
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
	if runner.state == Player.State.AIR_ROLL_PREPARE:
		return &"AirRollPrepare"
	if runner.state == Player.State.GROUND_ROLL:
		return &"GroundRoll"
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
