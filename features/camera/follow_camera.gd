## Close portrait follow camera. Sphere sweeps provide SpringArm-like clearance.
extends Camera3D

const Player = preload("res://features/player/runner.gd")
const Catcher = preload("res://features/catcher/catcher.gd")
const CatcherConfig = preload("res://features/catcher/catcher_config.gd")
const DEFAULT_CATCHER = preload("res://features/catcher/catcher_config.tres")

@export var target: Node3D
@export var catcher_config: CatcherConfig = DEFAULT_CATCHER
@export_group("Framing")
@export_range(2.0, 6.0) var camera_distance: float = 3.4
@export_range(.8, 3.4) var camera_height: float = 2.05
@export_range(0.0, 28.0) var downward_tilt: float = 12.0
@export_range(60.0, 100.0) var base_fov: float = 80.0
@export_range(.0, 1.0) var horizontal_tracking: float = .85
@export_range(.0, 1.0) var maximum_lateral_offset: float = .35
@export_range(.0, 1.0) var jump_tracking: float = .25
@export_range(.0, 1.5) var maximum_jump_rise: float = .65
@export_range(.01, .15) var screen_margin: float = .06
@export_range(.6, 2.5) var character_height: float = 1.8
@export_group("Smoothing")
@export_range(1.0, 30.0) var forward_response: float = 14.0
@export_range(1.0, 30.0) var horizontal_response: float = 12.0
@export_range(1.0, 30.0) var vertical_response: float = 6.0
@export_range(1.0, 20.0) var fov_response: float = 3.0
@export_group("Momentum")
@export_range(0.0, 10.0) var speed_fov_increase: float = 5.0
@export_range(1.0, 30.0) var cruising_speed: float = 10.0
@export_range(1.0, 40.0) var maximum_fov_speed: float = 18.0
@export_group("Collision")
@export_flags_3d_physics var camera_collision_mask: int = 3
@export_flags_3d_physics var ground_collision_mask: int = 1
@export_range(.05, .4) var collision_radius: float = .16
@export_range(.01, .2) var collision_margin: float = .04
@export_range(1.0, 20.0) var clearance_response: float = 5.0
@export_range(.0, .6) var obstruction_lookahead: float = .35
@export_range(1.0, 25.0) var obstruction_response: float = 18.0
@export_range(3.0, 15.0) var clearance_drop_speed: float = 9.0
@export_range(.5, 1.5) var low_clearance_height: float = .80

@export_group("Impact")
@export_range(0, .12) var impact_dip: float = .055
@export_range(.1, .5) var impact_seconds: float = .26
var _hit_phase := 1.0
var _hit_strength := 0.0

@export_group("Landing")
@export_range(0.0, .12) var landing_dip: float = .035
@export_range(.1, .4) var landing_duration: float = .21

var _slide_framing := 0.0
var _warning_blend := 0.0
var _recovery_body: PhysicsBody3D
var _anchor: Vector3
var _last_target: Vector3
var _dip_phase: float = 1.0
var _dip_strength: float = 0.0
var _ground_height: float
var _arm_fraction: float = 1.0
var _clearance_drop: float = 0.0
var _forward_velocity: float = 0.0
var _body: CharacterBody3D
var _runner: Player
var _query := PhysicsShapeQueryParameters3D.new()
var _ground_query := PhysicsRayQueryParameters3D.new()
var _sphere := SphereShape3D.new()


func _ready() -> void:
	if not is_instance_valid(target):
		push_error("Follow camera needs a target")
		set_physics_process(false)
		return
	_body = target as CharacterBody3D
	_runner = target as Player
	if _runner:
		_runner.landed.connect(_on_landed)
		_runner.get_node("Impact").penalty.connect(_on_penalty)
	_forward_velocity = _body.velocity.z if _body else 0.0
	if _runner and _runner.state == Player.State.RUNNING:
		_forward_velocity = -_runner.movement.speed * _runner.forward_scale
	if catcher_config == null:
		catcher_config = DEFAULT_CATCHER
	# Move after player physics, animation, catcher state and course origin rebasing.
	process_physics_priority = target.process_physics_priority + 3
	projection = Camera3D.PROJECTION_PERSPECTIVE
	keep_aspect = Camera3D.KEEP_HEIGHT
	near = .05
	fov = base_fov
	rotation_degrees = Vector3(-downward_tilt, 0, 0)
	_anchor = target.global_position
	_ground_height = _anchor.y
	_anchor.y += camera_height
	_last_target = target.global_position
	global_position = _anchor + Vector3.BACK * camera_distance
	_sphere.radius = collision_radius
	_query.shape = _sphere
	_query.margin = collision_margin
	_ground_query.collision_mask = ground_collision_mask
	if _body:
		_query.exclude = [_body.get_rid()]
		_ground_query.exclude = [_body.get_rid()]
	_sync_recovery_exclude()


func _on_penalty(_clip: StringName, severity: float) -> void:
	_hit_strength = severity * impact_dip
	_hit_phase = 0.0


func _on_landed(speed: float) -> void:
	_dip_phase = 0.0
	_dip_strength = landing_dip * clampf(speed / 10.0, 0.0, 1.5)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	if _runner and _runner.state == Player.State.STOPPED:
		return
	_sync_recovery_exclude()
	var point := target.global_position
	var travel := point - _last_target
	_last_target = point
	if travel.length() > 40.0:
		# Course origin shifts must not leave a stale camera anchor behind.
		_anchor.z = point.z
		_anchor.x += travel.x
		_anchor.y += travel.y
		_ground_height += travel.y
	else:
		# Dampen speed changes, with velocity lead to avoid a permanent trailing
		# gap at constant speed. The close camera stays close during a sprint.
		var weight := _weight(forward_response, delta)
		var speed_z := _body.velocity.z if _body else travel.z / maxf(delta, .00001)
		_forward_velocity = lerpf(_forward_velocity, speed_z, weight)
		var lead := _forward_velocity * delta * (1.0 - weight) / maxf(weight, .00001)
		_anchor.z = lerpf(_anchor.z, point.z + lead, weight)
	_anchor.x = lerpf(_anchor.x, point.x * horizontal_tracking,
		_weight(horizontal_response, delta))
	# Keep the trailing palm inside a narrow portrait frame under beams.
	# Ease the lateral limit in during the drop and out as the runner rises.
	var sliding := _runner != null and _runner.body_height() < 1.1
	_slide_framing = lerpf(_slide_framing, 1.0 if sliding else 0.0, _weight(horizontal_response, delta))
	var limit := lerpf(maximum_lateral_offset, minf(.23, maximum_lateral_offset), _slide_framing)
	_anchor.x = clampf(_anchor.x, point.x - limit, point.x + limit)
	_update_ground(point)
	_update_warning_blend(delta)
	var height := camera_height + catcher_config.camera_warning_height_offset * _warning_blend
	var distance := camera_distance + catcher_config.camera_warning_distance_offset * _warning_blend
	var jump := clampf((point.y - _ground_height) * jump_tracking, 0.0, maximum_jump_rise)
	_anchor.y = lerpf(_anchor.y, _ground_height + height + jump,
		_weight(vertical_response, delta))
	var speed := maxf(0.0, -_body.velocity.z) if _body else 0.0
	var momentum := clampf(inverse_lerp(cruising_speed, maxf(cruising_speed + .1, maximum_fov_speed), speed), 0.0, 1.0)
	var warning_fov := catcher_config.camera_warning_fov_offset * _warning_blend
	fov = lerpf(fov, base_fov + momentum * speed_fov_increase + warning_fov, _weight(fov_response, delta))
	rotation_degrees = Vector3(-downward_tilt, 0, 0)
	var goal := _anchor + Vector3.BACK * distance
	_hit_phase = minf(1.0, _hit_phase + delta / impact_seconds)
	goal.y -= _hit_strength * smoothstep(0, .25, _hit_phase) * (1.0 - smoothstep(.25, 1, _hit_phase))
	_dip_phase = minf(1.0, _dip_phase + delta / landing_duration)
	goal.y -= _dip_strength * smoothstep(0, .32, _dip_phase) * (1.0 - smoothstep(.32, 1, _dip_phase))
	goal.y = _frame_height(goal.y, distance, point)
	var pivot := Vector3(_anchor.x, point.y + .22, point.z)
	var fraction := _clear_fraction(pivot, goal)
	var low_goal := goal
	low_goal.y = _frame_height(_ground_height + low_clearance_height, distance, point)
	var lower_for_clearance := false
	if fraction < .98:
		lower_for_clearance = _clear_fraction(pivot, low_goal) > fraction + .05
	if _body and obstruction_lookahead > 0.0:
		var anticipation := Vector3(0, 0, _body.velocity.z * obstruction_lookahead)
		var future_fraction := _clear_fraction(pivot + anticipation, goal + anticipation)
		if future_fraction < .98:
			lower_for_clearance = lower_for_clearance or _clear_fraction(pivot + anticipation, low_goal + anticipation) > future_fraction + .05
	# Anticipate a beam before the camera reaches it. Lowering is only used if
	# that path has more clearance, not simply because the player is sliding.
	var desired_drop := maxf(0.0, goal.y - low_goal.y) if lower_for_clearance else 0.0
	var response := obstruction_response if desired_drop > _clearance_drop else clearance_response
	# A higher chase angle needs more travel. Limit the first step under a beam
	# while retaining the sphere sweep below for immediate obstacle clearance.
	var eased_drop := lerpf(_clearance_drop, desired_drop, _weight(response, delta))
	_clearance_drop = minf(eased_drop, _clearance_drop + clearance_drop_speed * delta)
	goal.y = _frame_height(goal.y - _clearance_drop, distance, point)
	if _clearance_drop > .001:
		fraction = _clear_fraction(pivot, goal)
	# Obstruction moves inward immediately for safety; release is damped.
	_arm_fraction = fraction if fraction < _arm_fraction else lerpf(_arm_fraction, fraction, _weight(clearance_response, delta))
	var resolved := pivot.lerp(goal, _arm_fraction)
	global_position = resolved


func _sync_recovery_exclude() -> void:
	if _body == null:
		return
	var exclude: Array[RID] = [_body.get_rid()]
	var recovery := _runner.get_node_or_null("Recovery") if _runner else null
	if recovery and recovery.active and recovery.plan and is_instance_valid(recovery.plan.body):
		_recovery_body = recovery.plan.body
	if is_instance_valid(_recovery_body):
		# Keep the recovered obstacle out of the camera sweep until the chase
		# camera has moved past it. Releasing exclusion on the finish frame snaps.
		if global_position.z < _recovery_body.global_position.z - 1.2:
			_recovery_body = null
		else:
			exclude.append(_recovery_body.get_rid())
	_query.exclude = exclude


func _update_warning_blend(delta: float) -> void:
	var catcher := get_parent().get_node_or_null("Catcher") as Catcher
	var warning := catcher != null and catcher.state != Catcher.RunState.SAFE
	var duration := maxf(.05, catcher_config.camera_transition_duration)
	_warning_blend = move_toward(_warning_blend, 1.0 if warning else 0.0, delta / duration)


func _weight(response: float, delta: float) -> float:
	return 1.0 - exp(-response * delta)


func _update_ground(point: Vector3) -> void:
	_ground_query.collision_mask = ground_collision_mask
	_ground_query.from = point + Vector3.UP * .12
	_ground_query.to = point + Vector3.DOWN * 24.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ground_query)
	if not hit.is_empty():
		_ground_height = (hit.position as Vector3).y


func _frame_height(height: float, distance: float, point: Vector3) -> float:
	# Guard the head and feet without changing pitch, rolling the horizon or
	# zooming on each jump. Reserve the lower HUD area as well as screen edges.
	var half_fov := deg_to_rad(fov * .5)
	var top_angle := atan(tan(half_fov) * (1.0 - screen_margin * 2.0))
	var bottom_angle := atan(tan(half_fov) * .60)
	var depth := maxf(.5, distance - .45)
	var height_limit := character_height
	if _runner:
		height_limit = minf(height_limit, _runner.body_height())
	var minimum := point.y + height_limit - depth * tan(top_angle - deg_to_rad(downward_tilt))
	var maximum := point.y + depth * tan(bottom_angle + deg_to_rad(downward_tilt))
	return clampf(height, minimum, maxf(minimum, maximum))


func _clear_fraction(pivot: Vector3, goal: Vector3) -> float:
	_sphere.radius = collision_radius
	_query.collision_mask = camera_collision_mask
	_query.transform = Transform3D(Basis.IDENTITY, pivot)
	_query.motion = goal - pivot
	var fractions := get_world_3d().direct_space_state.cast_motion(_query)
	return fractions[0]
