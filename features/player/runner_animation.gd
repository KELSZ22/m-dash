## In-place presentation only. Runner owns movement, slide timing and clearance.
extends Node3D

signal capture_finished

const Step = preload("sprint_step.gd")
const LocomotionPose = preload("locomotion_pose.gd")
const JointPose = preload("joint_pose.gd")
const Impact = preload("impact/impact_controller.gd")
const Player = preload("res://features/player/runner.gd")
const MOTION = preload("res://assets/animations/runner_motion.tres")
const ROLL_LIBRARY = preload("res://assets/animations/flow_roll.res")
const SPRINT_LIBRARY = preload("res://assets/animations/power_sprint.res")
const VAULT_LIBRARY = preload("res://assets/animations/speed_vault.res")
const STRIDES: Array[StringName] = [&"Run", &"Sprint", &"PressureSprint", &"DashSprint"]
const SLIDE_LIBRARY = preload("res://assets/animations/flow_slide.res")
const SLIDES: Array[StringName] = [&"SlideEnter", &"SlideSustain", &"SlideExit"]
const BRACE_LIBRARY = preload("res://assets/animations/brace.res")
const RECOVERY_LIBRARY = preload("res://assets/animations/recovery.res")
const RECOVERIES: Array[StringName] = [&"CrouchRecovery", &"ClimbOverRecovery", &"LaneRedirectLeft", &"LaneRedirectRight"]
const LANDINGS: Array[StringName] = [&"LandLight", &"LandNormal", &"LandHeavy"]
const STATES: Array[StringName] = [&"GroundRoll", &"speed_vault", &"Idle", &"Run", &"JumpStart", &"JumpRise", &"JumpApex", &"Fall",
	&"LandLight", &"LandNormal", &"LandHeavy", &"Recovery", &"SlideEnter", &"SlideSustain", &"SlideExit", &"FrontFlip",
	&"HitLight", &"HitSideLeft", &"HitSideRight", &"HitHeavy", &"HitBrace", &"HitAirborne", &"HitSlide",
	&"Stumble", &"Caught", &"CrouchRecovery", &"ClimbOverRecovery", &"LaneRedirectLeft", &"LaneRedirectRight"]
const PHASES: Array[StringName] = [&"Run", &"ObstacleImpact", &"ImpactRecoil",
	&"CrouchRecovery", &"ClimbOverRecovery", &"LaneRedirectRecovery", &"Accelerate", &"Caught"]

# Replace bindings and the library together when changing character rigs.
@export var player_path: NodePath = ^"Model/AnimationPlayer"
@export var body_path: NodePath = ^"Model/Athlete/Skeleton3D/Body"
@export var motion_library: AnimationLibrary = MOTION
@export_range(.01, 100.0) var stride_metres: float = Step.STRIDE
@export_range(.04, .3) var intensity_blend_seconds: float = .12
## Limit arm turnover at high speed. Feet keep matching roof travel
## through the shorter support window in _plant_step.
@export_range(2.2, 3.2) var maximum_cadence := 2.58
@export_range(0.0, .25) var dash_cadence_gain := .14
@export_range(1.0, 30.0) var sprint_threshold: float = 16.0
@export_range(.01, .3) var blend_seconds: float = .08
## Spread opposite-foot entries over the first few physics ticks.
@export_range(.04, .12) var stride_exit_seconds: float = .115
@export_range(.12, .25) var roll_exit_seconds := .20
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
@export_range(14.0, 40.0) var run_lean_degrees: float = 31.0
@export_range(16.0, 42.0) var sprint_lean_degrees: float = 35.5
@export_range(0.0, 10.0) var lane_lean_degrees: float = 8.5
@export_range(.03, .4) var posture_blend_seconds: float = .16
@export var spine_bone: StringName = &"Spine"
@export var head_bone: StringName = &"Head"

var under_pressure := false
var stride_intensity := 0.0
var _blend_from: Array[Quaternion] = []
var _blend_hips: Vector3
var _pose_blend := 1.0
var _pose_seconds := .064
var _roll_exit := false
var _slide_return := false
var _roll_legs: Array[int] = []
var _dash_clip: StringName
var _bypassed := false
var _impact: StringName = &""
var _pelvis: int
var _hands: Vector2i
var _spine: int
var _head: int
var _posture: LocomotionPose
var _bank: float:
	get: return _posture.bank
var _heading: float:
	get: return _posture.heading
var _plant_heading := 0.0
var _last_contact := 0.0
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
var _toes: Array[int] = []
var _sole_probes: Array[PackedVector3Array] = []
var _stunt_clip: StringName = &""
var _stunt_duration: float = 0.0
var _stunt_remaining: float = 0.0
var _pace := 0.0
var _warning := 0.0
var dash_weight := 0.0
var _foot_effort := 0.0


func _ready() -> void:
	process_physics_priority = runner.process_physics_priority + 1
	runner.landed.connect(_on_landed)
	runner.hazard_bypassed.connect(func(_body: PhysicsBody3D) -> void: _bypassed = true)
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
	_posture = LocomotionPose.new(_skeleton, _pelvis, _spine, _head)
	_bind_feet()
	var states := STATES
	var machine := AnimationNodeStateMachine.new()
	for i in states.size():
		var name := states[i]
		var branch := AnimationNodeBlendTree.new()
		var output := &"Clip"
		if name == &"Run":
			# Feed all four in-place cycles through one seek and rate.
			# Even zero-weight inputs advance through every marker.
			branch.add_node(output, _clip_node(&"Run"))
			var layers: Array[StringName] = [&"Pace", &"Warning", &"Boost"]
			for layer in layers.size():
				var clip := STRIDES[layer + 1]
				var mix := AnimationNodeBlend2.new()
				mix.sync = true
				branch.add_node(clip, _clip_node(clip))
				branch.add_node(layers[layer], mix)
				branch.connect_node(layers[layer], 0, output)
				branch.connect_node(layers[layer], 1, clip)
				output = layers[layer]
		else:
			branch.add_node(&"Clip", _clip_node(name))
		branch.add_node(&"Rate", AnimationNodeTimeScale.new())
		branch.add_node(&"Phase", AnimationNodeTimeSeek.new())
		branch.connect_node(&"Phase", 0, output)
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
			if from == &"Run" and to == &"JumpStart":
				transition.xfade_time = minf(stride_exit_seconds, .10)
			if from == &"SlideExit":
				transition.xfade_time = action_blend_seconds
			if to in RECOVERIES or from in RECOVERIES or to.begins_with("Hit") or from.begins_with("Hit"):
				transition.xfade_time = recovery_blend_seconds
			if to == &"HitBrace":
				transition.xfade_time = .05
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
	# Frame zero is a left strike. Carry that plant through the first
	# movement tick, including when the opening starts above clip speed.
	if _legs.size() == 2:
		_support_leg = 0
		_plant = _bone_pose(_legs[0].z).origin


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


## Touchdown changes the public motion but keeps the same clip and seek.
func _tree_node() -> StringName:
	if is_striding():
		return &"Run"
	return &"GroundRoll" if motion == &"AirRollPrepare" else motion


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
	var speed := maxf(0.0, -runner.velocity.z)
	# A shield or Dash grants the exception after move_and_slide has
	# zeroed velocity. Keep this tick on the controller's running cadence.
	if _bypassed and speed < .05 and not runner.reacting:
		speed = runner.running_speed * runner.forward_scale * runner.stumble_scale
	_bypassed = false
	var next := _desired_motion(speed)
	phase = _desired_phase()
	if next != motion:
		if next.begins_with("Hit"):
			_reaction_recovery = true
		elif next in [&"Idle", &"Run", &"Sprint", &"JumpStart", &"SlideEnter"]:
			_reaction_recovery = false
		if next.begins_with("Hit") or motion == &"Stumble" or next == &"Stumble" or next in LANDINGS or (
				next == &"Recovery" or motion == &"Recovery"):
			_contact_remaining = maxf(blend_seconds + .04, stride_exit_seconds)
		var blend := reaction.recovery.blend_seconds() if reaction.recovery.active else recovery_blend_seconds
		if next in RECOVERIES or motion in RECOVERIES or next.begins_with("Hit") or motion.begins_with("Hit"):
			_contact_remaining = maxf(_contact_remaining, blend + .02)
		if next == &"GroundRoll":
			_contact_remaining = 0.0
		if next == &"speed_vault" or motion == &"speed_vault":
			_contact_remaining = blend_seconds + .02
		if motion.begins_with("Slide") and next == &"JumpStart":
			_contact_remaining = maxf(_contact_remaining, .08)
		if next in RECOVERIES and reaction.recovery.clip_start >= 0.0:
			_seek(next, reaction.recovery.clip_start)
		var previous_node := _tree_node()
		motion = next
		var node := _tree_node()
		_elapsed = 0.0
		if node != previous_node:
			var resume := node == &"Run"
			var roll_cancel := _roll_exit
			_roll_exit = resume and previous_node == &"GroundRoll"
			_slide_return = resume and previous_node == &"SlideExit"
			if resume:
				_match_strike(previous_node)
			var slide_cancel := previous_node.begins_with("Slide") and node in [&"JumpStart", &"speed_vault"]
			# Carry the actual lane bank and contact solve into the first hit.
			var sprint_hit := previous_node == &"Run" and node.begins_with("Hit")
			# The three slide clips share one clock. Only a handoff that
			# leaves the authored seam needs a blend from the live pose.
			var slide := node in SLIDES
			var seam := (previous_node == &"SlideEnter" and node == &"SlideSustain") or (
				previous_node == &"SlideSustain" and node == &"SlideExit" and _sustain_seam())
			if seam:
				playback.start(node)
			elif slide or sprint_hit or slide_cancel or roll_cancel or resume or node == &"GroundRoll":
				# Travel queues behind a running crossfade. Start on this physics
				# tick and blend from the actual pose, even during slide entry.
				_pose_seconds = .064
				if node == &"GroundRoll":
					_pose_seconds = runner.movement.roll_seconds * Player.TUCK_START
				elif _roll_exit:
					_pose_seconds = roll_exit_seconds
				elif roll_cancel and node in [&"JumpStart", &"SlideEnter"]:
					_pose_seconds = .10
				elif node == &"SlideEnter":
					_pose_seconds = runner.movement.slide_entry_seconds
				elif slide:
					_pose_seconds = minf(.09, runner.movement.slide_recovery_seconds * .6)
				elif resume and previous_node == &"SlideExit":
					_pose_seconds = .08
				_blend_hips = _skeleton.get_bone_pose_position(_pelvis)
				for i in _blend_from.size():
					_blend_from[i] = _skeleton.get_bone_pose_rotation(i)
				_pose_blend = 0.0
				playback.start(node)
				if resume:
					# Consume the seek now so the next tick advances normally.
					tree.advance(0.0)
			else:
				_pose_blend = 1.0
				playback.travel(node)
		if next.begins_with("Hit"):
			tree.advance(0.0)
	var run_length := motion_library.get_animation(&"Run").length
	# One uninterrupted clock for the pelvis, shoulder girdle and limbs.
	# Only the feet need to accelerate through support at higher speeds.
	playback_rate = cadence_for(speed) * run_length
	tree.set("parameters/Run/Rate/scale", playback_rate)
	_blend_strides(speed, delta)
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
	elif motion in SLIDES:
		tree.set("parameters/%s/Rate/scale" % motion, 0.0)
		_seek(motion, _slide_phase(delta) * motion_library.get_animation(motion).length)
	elif motion in [&"AirRollPrepare", &"GroundRoll"]:
		_seek(&"GroundRoll", runner.roll_progress() * motion_library.get_animation(&"GroundRoll").length)
	tree.advance(delta)
	if _pose_blend < 1.0:
		_pose_blend = minf(1.0, _pose_blend + delta / _pose_seconds)
		var weight := smoothstep(0.0, 1.0, _pose_blend)
		if motion == &"SlideEnter" or _slide_return:
			# Spread a leg swap evenly across the short handoff.
			weight = lerpf(_pose_blend, weight, .35)
		# The lead leg has only one support window to join the live stride.
		# Let the hips rise behind it while the shoulders finish opening.
		var hips := smoothstep(0.0, .65, _pose_blend) if _roll_exit else weight
		var legs := 1.0 - pow(1.0 - minf(1.0, _pose_blend / .51), 2.0) if _roll_exit else weight
		for i in _blend_from.size():
			var influence := hips if i == _pelvis else weight
			if _roll_exit and i in _roll_legs:
				influence = legs
			var target := _skeleton.get_bone_pose_rotation(i)
			_skeleton.set_bone_pose_rotation(i, _blend_from[i].slerp(target, influence))
		_skeleton.set_bone_pose_position(_pelvis, _blend_hips.lerp(_skeleton.get_bone_pose_position(_pelvis), hips))
	_apply_posture(delta)
	if _pose_blend >= 1.0:
		_roll_exit = false
		_slide_return = false
	if reaction.recovery.active:
		_fit_contact()
	_stunt_remaining = maxf(0.0, _stunt_remaining - delta)
	var lifting := motion == &"ClimbOverRecovery" and _elapsed < recovery_blend_seconds
	# Slide-to-jump starts airborne on the takeoff tick, so keep the soles
	# above the roof until the pose blend has lifted the trail foot.
	# The vault rig stays at roof level even after its collider lifts.
	var takeoff := runner.vault != null or (motion == &"JumpStart" and runner.global_position.y < .45)
	# A roll can finish well after its initial contact guard expired.
	# Protect the whole return blend, including the new support leg.
	var returning := (is_striding() or motion == &"GroundRoll" or motion in SLIDES) and _pose_blend < 1.0
	if (returning or _contact_remaining > 0.0) and (runner.is_on_floor() or lifting or takeoff):
		_keep_feet_above_floor()
		_contact_remaining = maxf(0.0, _contact_remaining - delta)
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


## Match the outgoing support foot once. The ankle is already planted
## on the final action frame, so include the first tick of forward travel.
func _match_strike(previous: StringName) -> void:
	var right := previous in [&"speed_vault", &"LaneRedirectLeft", &"ClimbOverRecovery",
		&"CrouchRecovery", &"SlideExit", &"Recovery"]
	var ratio := _support_ratio(runner.get_real_velocity())
	var strike := Step.SUPPORT * .5 * (1.0 - 1.0 / ratio)
	_seek(&"Run", motion_library.get_animation(&"Run").length * (strike + (.5 if right else 0.0)))
	if (right or previous in [&"LaneRedirectRight", &"GroundRoll"]) and _legs.size() == 2:
		_support_leg = 1 if right else 0
		_plant = _bone_pose(_legs[_support_leg].z).origin
		_plant_heading = 0.0
		_last_contact = 0.0


func _blend_strides(speed: float, delta: float) -> void:
	# Independent weights let the warning remain visible at top speed and
	# let Dash fade back into the current pace or an ongoing pursuit.
	var step := delta / intensity_blend_seconds
	_pace = move_toward(_pace, intensity_for(speed) * .5, step)
	_warning = move_toward(_warning, float(under_pressure), step)
	# Use the controller's eased motion sample once. A manual cancellation
	# can cut that sample to zero, so bound the release on the shared clock.
	var boost := runner.dash_drive if motion.begins_with("Dash") else 0.0
	dash_weight = move_toward(dash_weight, boost, step)
	var pressure := smoothstep(0.0, 1.0, _warning)
	tree.set("parameters/Run/Pace/blend_amount", _pace)
	tree.set("parameters/Run/Warning/blend_amount", pressure)
	tree.set("parameters/Run/Boost/blend_amount", dash_weight)
	stride_intensity = lerpf(lerpf(_pace * 2.0, maxf(1.0, _pace * 2.0), pressure), 2.0, dash_weight)
	# Both high-speed and pressure actions share the middle foot trajectory.
	_foot_effort = lerpf(lerpf(_pace, 1.0, pressure), 2.0, dash_weight)


# These are authored clip speeds, independent of tuning the gameplay base.
const AUTHORED_SPEED := Step.STRIDE / .48
var preview_rate := 1.0


func intensity_for(speed: float) -> float:
	return 2.0 * smoothstep(AUTHORED_SPEED, 23.5, speed)


func cadence_for(speed: float) -> float:
	var cadence := speed / stride_metres
	if speed > AUTHORED_SPEED:
		# Turn over quickly during launch, then take longer steps. Time
		# Shift still plays at the exact authored metres per cycle.
		var mix := 1.0 - exp(-.20 * (speed - AUTHORED_SPEED))
		cadence = lerpf(AUTHORED_SPEED / stride_metres, maximum_cadence, mix)
	# Most of the boost comes from longer flight, with a small extra
	# turnover budget even when the normal cadence has already levelled off.
	cadence += dash_cadence_gain * smoothstep(25.0, 42.5, speed)
	return cadence * preview_rate


func stride_length_for(speed: float) -> float:
	var cadence := cadence_for(speed)
	return speed / cadence if cadence > .001 else stride_metres


## The catcher uses a plain AnimationPlayer without the ankle solver. Lengthen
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


func _apply_posture(delta: float) -> void:
	var running := is_striding() and not runner.reacting
	var jumping := motion in [&"JumpStart", &"JumpRise", &"JumpApex", &"Fall"]
	var pitch := 0.0
	if running:
		# Preserve the authored warning and Dash accents when tuning lean.
		pitch = lerpf(run_lean_degrees - 31.0, sprint_lean_degrees - 35.5, _pace) / .78
	var travel := runner.get_real_velocity()
	var sliding := motion.begins_with("Slide")
	var rolling := motion in [&"AirRollPrepare", &"GroundRoll"]
	var influence := 0.0
	if running:
		influence = 1.0
	elif jumping:
		influence = .38
	elif sliding or rolling or runner.vault:
		influence = .24
	_posture.advance(travel, delta, runner.movement.lane_pace(runner.lane_width),
		posture_blend_seconds, lane_lean_degrees, pitch, influence)
	if not running:
		_support_leg = -1
	if runner.reacting or (influence == 0.0 and motion not in LANDINGS):
		return
	var weight := smoothstep(0.0, 1.0, _pose_blend)
	var cycle := playback.get_current_play_position() / maxf(.001, playback.get_current_length())
	# During contact, steer in the roof plane. Release the bank before
	# the palm touches down, and give the vault its authored hand position.
	var free := 1.0
	if sliding or rolling:
		free = 0.0
	elif runner.vault:
		free = 1.0 - smoothstep(.0, .18, cycle) + smoothstep(.81, 1.0, cycle)
		weight *= free
	elif motion in LANDINGS:
		weight *= 1.0 - smoothstep(0.0, blend_seconds, _elapsed)
	if weight > 0.0:
		_posture.apply(cycle, weight, free, running, stride_intensity)
	if running:
		_plant_step(travel, cycle, weight)


## Diagonal travel shortens support without changing the cycle clock.
func _support_ratio(travel: Vector3) -> float:
	var cadence := cadence_for(maxf(0.0, -travel.z))
	if cadence <= .001:
		return 1.0
	return maxf(1.0, Vector2(travel.x, travel.z).length() / (cadence * Step.STRIDE))


## The two half-steps share a cadence, but the swinging knee must not
## accelerate when the opposite foot plants. Retime only the ankle near
## its own contact, preserving the clip's toe roll and the rig lengths.
func _plant_step(travel: Vector3, cycle: float, weight: float) -> void:
	if _legs.size() != 2 or playback.get_current_length() <= 0.0:
		return
	var ratio := _support_ratio(travel)
	var turn := Quaternion(Vector3.UP, _heading * weight)
	for leg in 2:
		var phase := fposmod(cycle + .5 * leg, 1.0)
		var t := Step.contact_phase(phase, ratio)
		var bones := _legs[leg]
		var foot := _bone_pose(bones.z)
		var target := foot.origin
		if ratio > 1.0001 and not is_equal_approx(phase, t):
			var offset := (Step.power_step(t, _foot_effort) - Step.power_step(phase, _foot_effort)) * weight
			target += turn * Vector3(0.0, offset.y, offset.x)
			var roll := deg_to_rad(offset.z)
			foot.basis = Basis(turn * Vector3.RIGHT, roll) * foot.basis
			var toes := _toes[leg]
			if toes >= 0:
				# The bake gives the toe 65% of the heel rotation.
				var axis := foot.basis.inverse() * (turn * Vector3.RIGHT)
				var local := _skeleton.get_bone_pose_rotation(toes)
				_skeleton.set_bone_pose_rotation(toes, Quaternion(axis.normalized(), -.35 * roll) * local)
		var contact := wrapf(t + .00001, -.25, .75)
		# Seed the horizontal anchor just before touchdown. During braking
		# the support window widens between ticks, so waiting for the first
		# flat pose can pull the shoe past the actual displacement.
		const APPROACH := -.012
		if leg == _support_leg and (contact < APPROACH or contact >= .21):
			_support_leg = -1
		if contact >= -.10 and contact < .21:
			var lock := smoothstep(-.10, 0.0, contact) * (1.0 - smoothstep(Step.SUPPORT, .21, contact))
			target -= _posture.leg_shift[leg] * lock
			var anchor: Vector3
			if leg == _support_leg:
				# Stop integrating ground travel at toe-off, even if it fell
				# between physics samples. Otherwise the trailing knee snaps straight.
				var fraction := 1.0
				if contact > Step.SUPPORT:
					fraction = clampf((Step.SUPPORT - _last_contact) / maxf(.00001, contact - _last_contact), 0.0, 1.0)
				if _roll_exit and leg == 0 and _last_contact == 0.0:
					# At high speed the first heel strike falls inside the
					# physics step. Use only the travel up to mid-support.
					fraction = minf(fraction, .5 * Step.SUPPORT / maxf(.001, contact))
				_plant -= _skeleton.global_basis.inverse() * runner.get_position_delta() * fraction
				anchor = _plant
				foot.basis = Basis(Vector3.UP, (_plant_heading - _heading * weight) * lock) * foot.basis
			else:
				var lead := (_posture.approach_yaw(travel) - _heading) * weight
				anchor = Quaternion(Vector3.UP, lead) * target
			anchor.y = target.y
			# The two-bone solve clamps to the actual reach of this leg.
			target = target.lerp(anchor, lock)
		if not target.is_equal_approx(foot.origin) or _support_leg == leg:
			_place_ankle(bones, foot, target)
		if contact >= APPROACH and contact < Step.SUPPORT and leg != _support_leg:
			_plant = _bone_pose(bones.z).origin
			_plant_heading = _heading * weight
			_support_leg = leg
		if leg == _support_leg:
			_last_contact = contact


## Sample every slide phase from elapsed time, so no tick repeats a pose.
func _slide_phase(delta: float) -> float:
	var config := runner.movement
	match motion:
		&"SlideEnter":
			return clampf(runner.slide_time() / config.slide_entry_seconds, 0.0, 1.0)
		&"SlideSustain":
			return _sustain_phase()
	# Reach the strike on the last tick before the stride resumes.
	var span := maxf(delta, ceili(config.slide_recovery_seconds / delta - .01) * delta)
	return clampf((_elapsed + delta) / span, 0.0, 1.0)


func _sustain_phase() -> float:
	var config := runner.movement
	return fposmod(maxf(0.0, runner.slide_time() - config.slide_entry_seconds) / config.slide_sustain_seconds, 1.0)


func _sustain_seam() -> bool:
	var cycle := _sustain_phase()
	return minf(cycle, 1.0 - cycle) < .1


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
		_toes.append(_skeleton.find_bone("Toes.L" if chain == 0 else "Toes.R"))
		_roll_legs.append_array([indices.x, indices.y, indices.z, _toes.back()])
		var foot := _skeleton.get_bone_global_rest(indices.z)
		var points := PackedVector3Array()
		for forward in [-foot_heel_length, foot_forward_length]:
			for side in [-.06, .06]:
				points.append(foot.affine_inverse() * Vector3(foot.origin.x + side, .0, forward))
		_sole_probes.append(points)


func _bone_pose(index: int) -> Transform3D:
	return _skeleton.get_bone_global_pose(index)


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
		if is_striding():
			clearance = minf(clearance, .003)
		elif motion in SLIDES:
			clearance = minf(clearance, .012)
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
func _desired_motion(speed: float) -> StringName:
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
		if motion == &"SlideEnter" and runner.slide_time() <= runner.movement.slide_entry_seconds + .0001:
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
		if _elapsed < runner.movement.slide_recovery_seconds - .0001:
			return motion
		if _reaction_recovery:
			return &"Recovery"
	if motion in LANDINGS:
		return motion if _elapsed < landing_seconds else &"Recovery"
	if motion == &"Recovery" and _elapsed < recovery_seconds:
		return motion
	if speed < .05:
		return &"Idle"
	# Hysteresis avoids toggling near the sprint threshold. Ignore lane velocity.
	var threshold := sprint_threshold - .5 if motion == &"Sprint" else sprint_threshold
	return &"Sprint" if speed >= threshold else &"Run"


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
