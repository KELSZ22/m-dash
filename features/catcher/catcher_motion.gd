## Drives only the catcher. Player penalties and the second-chance rules live in Catcher.
extends RefCounted

const Config = preload("catcher_config.gd")
const Stream = preload("res://world/chunks/course_stream.gd")
const Lanes = preload("catcher_lanes.gd")
const SPACING := Stream.Profile.SPACING
const LAUNCH_FRACTION := .22
enum State { INACTIVE, PURSUIT, LANE_TRANSITION, OBSTACLE_RESPONSE, IMPACT,
	RECOVERY, RAMP_TRANSITION, AIRBORNE, LANDING, LOSING_DISTANCE, CAPTURE }

signal obstacle_hit(body: PhysicsBody3D)

var state := State.INACTIVE
var config: Config
var speed := 0.0
var flight_length := 0.0
var lane := 0
var bank := 0.0
var clip := &"PressureSprint"
var elapsed := 0.0
var _course: Stream
var _actor: CharacterBody3D
var _sensor: Area3D
var _standing: CollisionShape3D
var _sliding: CollisionShape3D
var _clearance := PhysicsShapeQueryParameters3D.new()
var _lanes := Lanes.new()
var _decision_left := 0.0
var _lane_start := 0.0
var _lane_time := 1.0
var _ramp: Stream.Chunk.Ramp
var _response: PhysicsBody3D
var _jump := false
var _hit: PhysicsBody3D
var _recovery_clip: StringName
var _capture := false


func _init(settings: Config, course: Stream, actor: CharacterBody3D) -> void:
	config = settings
	_course = course
	_actor = actor
	_sensor = actor.get_node("LookAhead")
	_standing = actor.get_node("Standing")
	_sliding = actor.get_node("Sliding")
	_clearance.shape = _standing.shape
	_clearance.collision_mask = _sensor.collision_mask


func _enter(next: State, animation: StringName = &"PressureSprint") -> void:
	if state == next and animation == clip:
		return
	state = next
	clip = animation
	elapsed = 0.0


func begin_capture() -> void:
	# Finish any crossing on the way to the stopped runner. A tag never
	# overrides a collision, pulls the body sideways or cuts across a gap.
	_capture = true
	_decision_left = 0.0


func advance(separation: float, goal: int, reveal: float, visible: bool,
		retreat: bool, delta: float) -> void:
	elapsed += delta
	_decision_left -= delta
	var cruise := _course.pace() if is_instance_valid(_course) else 14.0
	var point := _actor.global_position
	# A second failure can stop the runner just short of our planned jump.
	if _capture and is_instance_valid(_response) and point.z - _response.global_position.z >= separation:
		_response = null
	if is_instance_valid(_hit) and (point.z < _hit.global_position.z - 1.0 or _hit.collision_layer == 0):
		_hit = null
	if state == State.IMPACT and elapsed >= config.impact_seconds:
		_recover_hit(goal)
	if state == State.RECOVERY and elapsed >= config.penalty_seconds:
		_enter(State.PURSUIT)
	if state == State.LANDING and elapsed >= config.landing_seconds:
		_enter(State.PURSUIT)
	if not _ramp and not _response and state not in [State.IMPACT, State.RECOVERY, State.CAPTURE]:
		_check_ramp(point.z)
		if not _ramp:
			_plan(goal, point, separation)
	_drive(cruise, separation, reveal, delta)
	var forward := speed * delta
	var lateral := _steer(point.x, delta)
	var vertical := _vertical_step(point, forward, delta)
	if not _ramp and not _response and state not in [State.IMPACT, State.RECOVERY, State.LANDING]:
		if _capture and separation <= config.tag_distance + .85 and absf(point.x - goal * SPACING) <= .85:
			_enter(State.CAPTURE, &"Tag")
		elif not visible:
			_enter(State.INACTIVE)
		elif retreat:
			_enter(State.LOSING_DISTANCE)
		elif _lane_time < 1.0:
			_enter(State.LANE_TRANSITION)
		else:
			_enter(State.PURSUIT)
	_actor.velocity = Vector3(lateral, vertical, -forward) / delta
	_actor.move_and_slide()
	_resolve_contacts()


func _drive(cruise: float, separation: float, reveal: float, delta: float) -> void:
	var target := lerpf(config.trailing_distance, config.warning_distance + .48, smoothstep(0, 1, reveal))
	var clearance := separation - config.minimum_gap
	# The runner has already moved this tick. Predict our own step to keep
	# the equilibrium gap consistent across physics rates.
	var error := separation - speed * delta - target
	var desired := cruise + clampf(error * config.separation_response, -cruise, config.closing_speed)
	if _capture:
		clearance = separation - config.tag_distance
		desired = sqrt(2.0 * config.braking * maxf(clearance, 0.0))
	if _ramp:
		# Approach and cross at our own bounded pace. Keep moving throughout
		# the arc, even if the runner stalls at the far ledge.
		desired = minf(cruise * config.flight_speed, config.flight_limit)
	else:
		# A stationary runner can stop the approach but cannot trigger capture.
		desired = minf(desired, maxf(clearance, 0.0) / delta)
	if state == State.IMPACT:
		desired = 0.0
	elif state == State.RECOVERY:
		desired = minf(desired, cruise * config.penalty_scale)
	var rate := config.acceleration if desired > speed else config.braking
	speed = move_toward(speed, minf(desired, config.maximum_speed), rate * delta)
	if not _ramp:
		speed = minf(speed, maxf(clearance, 0.0) / delta)


func _plan(goal: int, point: Vector3, separation: float) -> void:
	if _decision_left <= 0 and _lane_time >= 1.0:
		_decision_left = config.decision_interval
		var horizon := minf(config.lookahead, separation) if _capture else config.lookahead
		_lanes.scan(_sensor, horizon)
		_change_lane(_lanes.choose(lane, goal, speed * config.lane_seconds + config.obstacle_span))
	var body := _lanes.obstacle(lane)
	if not body or body == _hit:
		return
	var distance := point.z - body.global_position.z
	if (_capture and distance >= separation) or distance < config.obstacle_span * .6 or distance > config.obstacle_span:
		return # Too late for a clean takeoff. Let contact decide the outcome.
	var action := Lanes.action(body)
	if action in [&"jump", &"slide"]:
		_jump = action == &"jump"
		_response = body


func _change_lane(next: int) -> void:
	if next == lane:
		return
	_lane_start = _actor.global_position.x
	_lane_time = 0.0
	lane = next


func _steer(x: float, delta: float) -> float:
	if state == State.IMPACT:
		bank = move_toward(bank, 0, delta)
		return 0
	_lane_time = minf(1.0, _lane_time + delta / config.lane_seconds)
	var line := lane * SPACING
	bank = signf(line - _lane_start) * sin(PI * _lane_time) * deg_to_rad(config.lane_bank)
	var next := lerpf(_lane_start, line, smoothstep(0, 1, _lane_time))
	# A blocked lateral sweep must not accumulate a catch-up step.
	return move_toward(x, next, 1.5 * SPACING * delta / config.lane_seconds) - x


func _check_ramp(z: float) -> void:
	if not is_instance_valid(_course):
		return
	for chunk in _course.chunks:
		var distance := z - chunk.global_position.z
		if chunk.ramp.visible and distance >= 0 and distance <= chunk.ramp.config.incline_length and chunk.ramp.available():
			_ramp = chunk.ramp
			# Touch down inside the deck, leaving space for the runner's recovery.
			flight_length = _ramp.GAP + _ramp.config.landing_depth * .5 + config.ramp_lead
			return


func _vertical_step(point: Vector3, forward: float, delta: float) -> float:
	if _ramp and state not in [State.IMPACT, State.RECOVERY]:
		var distance := point.z - forward - _ramp.global_position.z
		if distance <= config.ramp_lead:
			var t := clampf((config.ramp_lead - distance) / flight_length, 0, 1)
			var height := lerpf(_ramp.incline_height(config.ramp_lead), _ramp.rise, smoothstep(0, 1, t))
			height += _ramp.config.arc_height * 4.0 * t * (1.0 - t)
			if t < LAUNCH_FRACTION:
				_enter(State.RAMP_TRANSITION, &"JumpRise")
			else:
				_enter(State.AIRBORNE, &"RoofFlight")
			return _ramp.global_position.y + height - point.y - (.025 if t >= 1 else 0.0)
		_enter(State.PURSUIT)
	if state == State.RECOVERY and is_instance_valid(_hit):
		if _recovery_clip == &"CrouchRecovery":
			_crouch(true)
			return 0
		elif _recovery_clip == &"ClimbOverRecovery":
			var height := _hit.global_position.y + 1.15
			return move_toward(point.y, height, delta * 9.0) - point.y
	# A row may be retired after both bodies clear the solid. Its anchor
	# remains in the pool until the end of the jump or slide.
	if is_instance_valid(_response):
		var distance := point.z - forward - _response.global_position.z
		var t := clampf(.5 - .5 * distance / config.obstacle_span, 0, 1)
		if _jump:
			if t < LAUNCH_FRACTION:
				_enter(State.OBSTACLE_RESPONSE, &"JumpRise")
			else:
				_enter(State.AIRBORNE, &"JumpApex")
			var height := config.jump_height * 4.0 * t * (1.0 - t)
			return _response.global_position.y + height - point.y - (.025 if t >= 1 else 0.0)
		if t < 1:
			_crouch(t < .71)
			var slide := &"SlideEnter" if t < .29 else (&"SlideSustain" if t < .71 else &"SlideExit")
			_enter(State.OBSTACLE_RESPONSE, slide)
			return 0
	_response = null
	_crouch(false)
	# The hidden approach can start a few metres before the first streamed roof.
	if point.z > 0 and not _actor.is_on_floor():
		return 0
	return (minf(0, _actor.velocity.y) - 36.0 * delta) * delta


func _crouch(low: bool) -> void:
	if _standing.disabled == low:
		return
	if not low:
		_clearance.transform = _standing.global_transform
		if not _actor.get_world_3d().direct_space_state.intersect_shape(_clearance, 1).is_empty():
			return
	_standing.disabled = low
	_sliding.disabled = not low


func _resolve_contacts() -> void:
	for index in _actor.get_slide_collision_count():
		var collision := _actor.get_slide_collision(index)
		var body := collision.get_collider() as PhysicsBody3D
		if not body:
			continue
		if body.collision_layer & _sensor.collision_mask:
			if body != _hit:
				_hit = body
				_response = null
				speed = 0.0
				_enter(State.IMPACT, &"HitBrace")
				obstacle_hit.emit(body)
			return
		if state == State.AIRBORNE and collision.get_normal().y > .9:
			if _ramp and body != _ramp.destination:
				continue
			_ramp = null
			_response = null
			_enter(State.LANDING, &"LandNormal")


func _recover_hit(goal: int) -> void:
	_recovery_clip = &"Recovery"
	match Lanes.action(_hit):
		&"slide": _recovery_clip = &"CrouchRecovery"
		&"jump": _recovery_clip = &"ClimbOverRecovery"
		&"redirect":
			_lanes.scan(_sensor, config.lookahead)
			var from := clampi(roundi(_actor.global_position.x / SPACING), -1, 1)
			var exit := _lanes.choose(from, goal, INF, true)
			if exit != from:
				_recovery_clip = &"LaneRedirectLeft" if exit < from else &"LaneRedirectRight"
				_change_lane(exit)
	_enter(State.RECOVERY, _recovery_clip)
