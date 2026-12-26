## In-place presentation only. Runner owns movement, slide timing and clearance.
extends Node3D

const Player = preload("res://features/player/runner.gd")
const MOTION = preload("res://assets/animations/runner_motion.tres")
const STATES: Array[StringName] = [&"Idle", &"Run", &"Sprint", &"Jump", &"Fall",
	&"Land", &"SlideEnter", &"SlideLoop", &"SlideExit"]

# Replace bindings and the library together when changing character rigs.
@export var player_path: NodePath = ^"Model/AnimationPlayer"
@export var body_path: NodePath = ^"Model/Athlete/Skeleton3D/Body"
@export var motion_library: AnimationLibrary = MOTION
@export_range(.01, 100.0) var stride_metres: float = 5.0
@export_range(.01, 100.0) var sprint_stride_metres: float = 5.0
@export_range(1.0, 30.0) var sprint_threshold: float = 12.0
@export_range(.01, .3) var blend_seconds: float = .08
@export_range(.01, .3) var landing_seconds: float = .14
@export var leg_bones: PackedStringArray = ["Thigh.L", "Shin.L", "Foot.L", "Thigh.R", "Shin.R", "Foot.R"]
@export_range(.05, .4) var foot_forward_length: float = .20
@export_range(.02, .2) var foot_heel_length: float = .08
@export_range(.0, .04) var sole_clearance: float = .025

@onready var body: MeshInstance3D = get_node(body_path)
@onready var animator: AnimationPlayer = get_node(player_path)
@onready var runner: Player = get_parent()

var tree: AnimationTree
var playback: AnimationNodeStateMachinePlayback
var motion: StringName = &"Run"
var playback_rate: float = 1.0
var _elapsed: float = 0.0
var _previous_state: Player.State = Player.State.RUNNING
var _contact_remaining: float = 0.0
var _skeleton: Skeleton3D
var _legs: Array[Vector3i] = []
var _sole_probes: Array[PackedVector3Array] = []


func _ready() -> void:
	process_physics_priority = runner.process_physics_priority + 1
	animator.stop()
	animator.add_animation_library(&"athletic", motion_library)
	_skeleton = body.get_node(body.skeleton) as Skeleton3D
	_bind_feet()
	var machine := AnimationNodeStateMachine.new()
	for i in STATES.size():
		var name := STATES[i]
		var clip := AnimationNodeAnimation.new()
		clip.animation = StringName("athletic/" + name)
		var branch := AnimationNodeBlendTree.new()
		branch.add_node(&"Clip", clip)
		branch.add_node(&"Rate", AnimationNodeTimeScale.new())
		branch.connect_node(&"Rate", 0, &"Clip")
		branch.connect_node(&"output", 0, &"Rate")
		machine.add_node(name, branch, Vector2((i % 3) * 220, (i / 3) * 120))
	for from in STATES:
		for to in STATES:
			if from == to:
				continue
			var transition := AnimationNodeStateMachineTransition.new()
			transition.xfade_time = blend_seconds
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


func _physics_process(delta: float) -> void:
	# Collision holds the current pose. SceneTree pause freezes this component;
	# scene reload constructs fresh playback clocks and state.
	if runner.state == Player.State.STOPPED:
		return
	_elapsed += delta
	var next := _desired_motion()
	if next != motion:
		if next in [&"SlideEnter", &"SlideExit"] or motion == &"SlideExit":
			_contact_remaining = blend_seconds + .04
		motion = next
		_elapsed = 0.0
		playback.travel(motion)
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
	tree.set("parameters/Land/Rate/scale", motion_library.get_animation(&"Land").length / landing_seconds)
	tree.advance(delta)
	if _contact_remaining > 0.0 and runner.is_on_floor():
		_keep_feet_above_floor()
		_contact_remaining -= delta
	_previous_state = runner.state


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
		var thigh := _bone_pose(bones.x)
		var shin := _bone_pose(bones.y)
		var foot := _bone_pose(bones.z)
		var minimum := INF
		for point in _sole_probes[chain]:
			minimum = minf(minimum, (foot * point).y)
		if minimum >= sole_clearance:
			continue
		var ankle := foot.origin + Vector3.UP * (sole_clearance - minimum)
		var l1 := thigh.origin.distance_to(shin.origin)
		var l2 := shin.origin.distance_to(foot.origin)
		var axis := (ankle - thigh.origin).normalized()
		var distance := clampf(ankle.distance_to(thigh.origin), absf(l1 - l2) + .001, l1 + l2 - .001)
		var pole := shin.origin - thigh.origin
		var bend := (pole - axis * pole.dot(axis)).normalized()
		var along := (distance * distance + l1 * l1 - l2 * l2) / (2.0 * distance)
		var knee := axis * along + bend * sqrt(maxf(0.0, l1 * l1 - along * along))
		_set_bone_rotation(bones.x, Quaternion(thigh.basis.y.normalized(), knee.normalized()) * thigh.basis.get_rotation_quaternion())
		shin = _bone_pose(bones.y)
		var lower := axis * distance - knee
		_set_bone_rotation(bones.y, Quaternion(shin.basis.y.normalized(), lower.normalized()) * shin.basis.get_rotation_quaternion())
		_set_bone_rotation(bones.z, foot.basis.get_rotation_quaternion())


func _desired_motion() -> StringName:
	if runner.state == Player.State.AIRBORNE:
		return &"Jump" if runner.velocity.y > 0.0 else &"Fall"
	if runner.state == Player.State.SLIDING:
		if _previous_state != Player.State.SLIDING:
			return &"SlideEnter"
		if motion == &"SlideEnter" and _elapsed < runner.movement.slide_entry_seconds:
			return &"SlideEnter"
		return &"SlideLoop"
	if _previous_state == Player.State.SLIDING:
		return &"SlideExit"
	if motion == &"SlideExit" and _elapsed < runner.movement.slide_recovery_seconds:
		return &"SlideExit"
	if _previous_state == Player.State.AIRBORNE:
		return &"Land"
	if motion == &"Land" and _elapsed < landing_seconds:
		return &"Land"
	if -runner.velocity.z < .05:
		return &"Idle"
	# Hysteresis avoids toggling near the sprint threshold. Ignore lane velocity.
	var threshold := sprint_threshold - .5 if motion == &"Sprint" else sprint_threshold
	return &"Sprint" if -runner.velocity.z >= threshold else &"Run"
