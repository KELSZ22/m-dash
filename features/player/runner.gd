class_name Runner
extends CharacterBody3D

const Config = preload("movement_config.gd")
const Resolver = preload("res://features/parkour/context/action_resolver.gd")
const Vault = preload("res://features/parkour/vault_motion.gd")
const RampMotion = preload("res://features/parkour/ramp/ramp_motion.gd")
var transfer: RampMotion.Ramp
var lane_origin := 0.0
var approach: RampMotion.Ramp
var transition: RampMotion
var scripted_travel := false
signal ramp_completed(path: RampMotion)
signal ramp_missed

enum State { RUNNING, AIRBORNE, SLIDING, STOPPED, RECOVERING, PERFECT_JUMP_DETECTED, SPEED_VAULT,
	AIR_ROLL_PREPARE, GROUND_ROLL, BUILDING_TRANSITION, CLIMB }
const NO_LANE := 99

signal jump_requested
signal vault_completed
signal landed(impact_speed: float)
signal unprotected_hit(body: PhysicsBody3D, normal: Vector3)
signal hazard_bypassed(body: PhysicsBody3D)
signal hazard_contact(body: PhysicsBody3D)
signal state_changed(state: State)

@export var movement: Config
@export var lane_width: float = 2.5
var reacting := false
var flipping := false
var stumble_scale: float = 1.0
var forward_scale: float = 1.0
var difficulty_scale := 1.0
var phasing := false
var phantom_dash_active := false
var dash_peak_scale := 1.0
var dash_drive := 0.0
var _phase_hit := KinematicCollision3D.new()
var running_speed: float:
	get:
		return movement.speed * difficulty_scale
## Set by the obstacle recovery controller. Metres per second in world axes.
## A NAN vertical component leaves gravity in charge.
var guided := false
var guide := Vector3.ZERO
## Seconds that the newest input survives while a recovery is in control.
@export_range(0.0, 1.0) var recovery_input_buffer: float = .35
var _queued: StringName = &""
var _queued_left := 0.0
var _passed: Array[PhysicsBody3D] = []
var lane: int = 0
var state: State = State.RUNNING
var _remaining: float = 0.0
var _slide_time := 0.0
var _slide_extension := 0.0
# The skinned roll fits the slide box throughout this interval.
const TUCK_START := .20
const TUCK_END := .76
var _roll_phase := 0.0
var _roll_probe := PhysicsShapeQueryParameters3D.new()
var _low_query := PhysicsShapeQueryParameters3D.new()
var vault: Vault
var _fresh_jump := false
var _slide_jump_left := 0.0
var _action: StringName
var _clearance_query := PhysicsShapeQueryParameters3D.new()

@onready var standing: CollisionShape3D = $Standing
@onready var sliding: CollisionShape3D = $Sliding
@onready var recovering: CollisionShape3D = $Recovering


func _ready() -> void:
	_clearance_query.shape = standing.shape.duplicate()
	if _clearance_query.shape is BoxShape3D and sliding.shape is BoxShape3D:
		var box := _clearance_query.shape as BoxShape3D
		var low := sliding.shape as BoxShape3D
		# Protect the head and trailing shoulder through the full recovery arc.
		box.size.x = maxf(box.size.x, low.size.x)
		box.size.z = maxf(box.size.z, low.size.z)
	_clearance_query.exclude = [get_rid()]
	_roll_probe.shape = BoxShape3D.new()
	_roll_probe.exclude = [get_rid()]
	_low_query.shape = sliding.shape
	_low_query.exclude = [get_rid()]


func command(action: StringName) -> void:
	if state == State.STOPPED:
		return
	if guided or transition:
		_queued = action
		_queued_left = recovery_input_buffer
		return
	match action:
		&"move_left":
			lane = maxi(-1, lane - 1)
		&"move_right":
			lane = mini(1, lane + 1)
		&"jump", &"slide":
			if action == &"slide" and state == State.AIRBORNE and not reacting and not flipping:
				# Cut ascent immediately. Gravity and move_and_slide still resolve touchdown.
				_roll_phase = 0.0
				velocity.y = minf(velocity.y, -movement.roll_descent_speed)
				_set_state(State.AIR_ROLL_PREPARE)
			elif not reacting and (state == State.RUNNING or (state == State.SLIDING and action == &"jump")):
				_action = action
				_fresh_jump = action == &"jump"


func begin_vault(zone: Vault.Zone, seconds: float) -> bool:
	if state != State.RUNNING or not _fresh_jump or reacting or guided or not is_on_floor():
		return false
	var path := Vault.new()
	if not path.start(zone, global_position, running_speed * forward_scale * stumble_scale, half_depth(), seconds):
		return false
	vault = path
	_set_state(State.PERFECT_JUMP_DETECTED)
	if state != State.PERFECT_JUMP_DETECTED:
		return false
	_set_state(State.SPEED_VAULT)
	return true


func lane_x(index: int) -> float:
	return lane_origin + index * lane_width


## Retarget from the current velocity, even mid-step. The braking limit
## accounts for travel during this tick, so the last step cannot overshoot.
func _lane_velocity(delta: float) -> float:
	var offset := lane_x(lane) - position.x
	var pace := movement.lane_pace(lane_width)
	var brake := pace / movement.settle_seconds
	var half_step := .5 * brake * delta
	var limit := sqrt(2.0 * brake * absf(offset) + half_step * half_step) - half_step
	var desired := signf(offset) * minf(pace, limit)
	var lateral := move_toward(velocity.x, desired, pace * delta / movement.prepare_seconds)
	if lateral * offset >= 0.0 and absf(lateral * delta) >= absf(offset) - .0001:
		return offset / delta
	return clampf(lateral, (lane_x(-1) - position.x) / delta, (lane_x(1) - position.x) / delta)


func _check_building_transition(delta: float) -> void:
	if transition:
		return
	var link := transfer if transfer else approach
	if not link:
		return
	var jump := _fresh_jump and state == State.RUNNING and is_on_floor() and not reacting and not guided
	var advance := running_speed * forward_scale * stumble_scale * delta
	var result := Resolver.crossing(link, global_position, jump, running_speed, phantom_dash_active, transfer != null, advance)
	if result >= 0:
		_begin_crossing(link, result as RampMotion.Outcome)


func _begin_crossing(link: RampMotion.Ramp, result: RampMotion.Outcome) -> void:
	_action = &""
	_queued = &""
	transition = RampMotion.new(link, result, global_position)
	_set_state(State.CLIMB if result == RampMotion.Outcome.CLIMB else State.BUILDING_TRANSITION)


func _finish_building_transition() -> void:
	var completed := transition
	transition = null
	_set_state(State.RUNNING)
	landed.emit(completed.ramp.config.landing_impact)
	if completed.outcome == RampMotion.Outcome.MISSED:
		ramp_missed.emit()
	elif completed.outcome != RampMotion.Outcome.TRANSFER:
		ramp_completed.emit(completed)
	if _queued != &"" and _queued_left > 0.0:
		command(_queued)
		_fresh_jump = false
	_queued = &""


func _physics_process(delta: float) -> void:
	if state == State.STOPPED:
		return
	_queued_left = maxf(0, _queued_left - delta)
	_check_building_transition(delta)
	scripted_travel = transition != null
	if state in [State.AIR_ROLL_PREPARE, State.GROUND_ROLL]:
		_advance_roll(delta)
	elif state == State.SLIDING:
		_remaining -= delta
		_slide_time += delta
		if not is_on_floor():
			_set_state(State.AIRBORNE)
		else:
			# Honour a live buffer on the clearance tick before the timer expires.
			var jump := not reacting and not guided and (_action == &"jump" or _slide_jump_left > 0.0)
			var expired := _remaining <= .0001
			if expired and not jump and _slide_extension > 0.0 and not reacting and not guided:
				# Look across the distance this velocity covers before the body rises.
				var ahead := running_speed * forward_scale * stumble_scale * _slide_extension
				if _roll_clearance_distance(ahead) > 0.0:
					expired = false
					_slide_extension = maxf(0.0, _slide_extension - delta)
			if (expired or jump) and can_stand():
				_set_state(State.RUNNING)
				if jump:
					# Only the original input tick retains _fresh_jump for vault timing.
					_action = &"jump"
			elif jump:
				if _action == &"jump":
					_slide_jump_left = movement.slide_jump_buffer_seconds
				else:
					_slide_jump_left = maxf(0.0, _slide_jump_left - delta)
			else:
				_slide_jump_left = maxf(0.0, _slide_jump_left - delta)
	# Consume a slide cancel immediately with the normal standing collider.
	if state == State.RUNNING and is_on_floor():
		if _action == &"jump":
			if _fresh_jump and not reacting and not guided:
				jump_requested.emit()
			if state == State.RUNNING:
				velocity.y = movement.jump_speed
				_set_state(State.AIRBORNE)
		elif _action == &"slide":
			_remaining = movement.slide_seconds - delta
			_slide_time = delta
			_slide_extension = movement.slide_lookahead_seconds
			_set_state(State.SLIDING)
	_action = &""
	_fresh_jump = false
	velocity.x = guide.x if guided else _lane_velocity(delta)
	# Latch the weight used for this move before Parkour prepares the next.
	dash_drive = clampf((forward_scale - 1.0) / (dash_peak_scale - 1.0), 0.0, 1.0) if dash_peak_scale > 1.0 else 0.0
	velocity.z = -running_speed * forward_scale * stumble_scale
	if guided:
		velocity.z = guide.z
		# Keep the newest command alive for the whole recovery, including impact.
		_queued_left = recovery_input_buffer
	# Release temporary exceptions before pooled obstacles are reused.
	for i in range(_passed.size() - 1, -1, -1):
		var body := _passed[i]
		if not is_instance_valid(body) or global_position.z < body.global_position.z - 1.0:
			if is_instance_valid(body):
				remove_collision_exception_with(body)
			_passed.remove_at(i)
	var drift := 0.0
	if transition:
		var step := transition.velocity(global_position, -velocity.z, delta)
		velocity.z = step.x
		velocity.y = step.y
		var link := transition.ramp
		drift = link.offset_at(global_position.z + velocity.z * delta) - link.offset_at(global_position.z)
		velocity.x += drift / delta
	elif vault:
		velocity.y = vault.advance(delta, global_position.y)
	elif guided and not is_nan(guide.y):
		velocity.y = guide.y
	else:
		velocity.y -= movement.gravity * delta
	if phasing:
		_phase_through_hazards(velocity * delta)
	var impact_speed := maxf(0.0, -velocity.y)
	move_and_slide()
	lane_origin += drift
	velocity.x -= drift / delta
	for index in get_slide_collision_count():
		var hit := get_slide_collision(index)
		var body := hit.get_collider() as PhysicsBody3D
		# One recovery at a time. A second obstacle qualifies once it finishes.
		if guided:
			break
		if body and body.is_in_group(&"hazard") and not _passed.has(body):
			if vault or transition:
				transition = null
				_set_state(State.AIRBORNE)
			hazard_contact.emit(body)
			if not _passed.has(body):
				# Restore the ordinary impact category before recovery takes over.
				if state == State.AIR_ROLL_PREPARE:
					_set_state(State.AIRBORNE)
				elif state == State.GROUND_ROLL:
					_set_state(State.RUNNING)
				unprotected_hit.emit(body, hit.get_normal())
	if transition:
		if transition.on_destination(self):
			_finish_building_transition()
		return
	if vault:
		vault.check_pass(global_position)
		if vault.phase >= 1.0:
			var success := vault.cleared and is_on_floor()
			_set_state(State.RUNNING if is_on_floor() else State.AIRBORNE)
			if success:
				vault_completed.emit()
		return
	if state in [State.AIRBORNE, State.AIR_ROLL_PREPARE] and is_on_floor():
		# A bypassed or removed hazard top cannot start a landing.
		for index in get_slide_collision_count():
			var contact := get_slide_collision(index)
			var surface := contact.get_collider()
			if contact.get_normal().y <= .7 or _passed.has(surface):
				continue
			if state == State.AIR_ROLL_PREPARE and not reacting and not guided and not surface.is_in_group(&"hazard"):
				_set_state(State.GROUND_ROLL)
			else:
				_set_state(State.RUNNING)
			landed.emit(impact_speed)
			break
	elif state in [State.RUNNING, State.GROUND_ROLL] and not is_on_floor():
		_set_state(State.AIRBORNE)


func roll_progress() -> float:
	return _roll_phase


func _advance_roll(delta: float) -> void:
	# A single clock across touchdown. Travel comes exclusively from move_and_slide.
	var step := delta / movement.roll_seconds
	if not sliding.disabled:
		# Extra clearance can lengthen the tuck, never speed up the turn.
		# Include one physics step for the switch before move_and_slide.
		var remaining := TUCK_END - _roll_phase
		var travel := running_speed * forward_scale * stumble_scale * delta
		var room := _roll_clearance_distance(remaining * travel / step)
		if room > 0.0:
			step = minf(step, remaining * travel / (room + travel))
		if step >= remaining and not can_stand():
			step = 0.0
	_roll_phase = minf(1.0, _roll_phase + step)
	if is_equal_approx(_roll_phase, TUCK_START):
		_roll_phase = TUCK_START
	elif is_equal_approx(_roll_phase, 1.0):
		_roll_phase = 1.0
	if _roll_phase >= TUCK_START and _roll_phase < TUCK_END and sliding.disabled:
		# The slide box is longer. Expanding inside a wall would cause depenetration.
		_low_query.transform = sliding.global_transform
		_low_query.transform.origin.y += .001
		_low_query.collision_mask = collision_mask
		if get_world_3d().direct_space_state.intersect_shape(_low_query, 1).is_empty():
			standing.disabled = true
			sliding.disabled = false
	elif _roll_phase >= TUCK_END and not sliding.disabled:
		sliding.disabled = true
		standing.disabled = false
	if _roll_phase >= 1.0 and state == State.GROUND_ROLL:
		_set_state(State.RUNNING)


## Look only across the remaining low arc. Pace the turn to clear the back
## edge of a beam, including the trailing shoulder, before unfolding.
func _roll_clearance_distance(ahead: float) -> float:
	var low := (sliding.shape as BoxShape3D).size
	var high := (standing.shape as BoxShape3D).size
	var box := _roll_probe.shape as BoxShape3D
	box.size = Vector3(low.x, high.y - low.y, low.z + ahead)
	_roll_probe.transform = global_transform.translated(Vector3(0, (low.y + high.y) * .5, -ahead * .5))
	_roll_probe.collision_mask = collision_mask
	var distance := 0.0
	for hit in get_world_3d().direct_space_state.intersect_shape(_roll_probe, 4):
		var body := hit.collider as CollisionObject3D
		if not body or _passed.has(body):
			continue
		var owner := body.shape_find_owner(hit.shape)
		var shape := body.shape_owner_get_owner(owner) as CollisionShape3D
		if not shape or not shape.shape is BoxShape3D:
			continue
		var size := (shape.shape as BoxShape3D).size
		var bounds := shape.global_transform * AABB(-size * .5, size)
		if bounds.position.y >= global_position.y + low.y:
			distance = maxf(distance, global_position.z + low.z * .5 - bounds.position.z)
	return distance


func interrupt_slide(seconds: float) -> void:
	if state == State.SLIDING:
		_remaining = seconds
		_slide_extension = 0.0


## Seconds spent in the low profile, including the entry tick.
func slide_time() -> float:
	return _slide_time


## A positive height swaps in the recovery shape. Zero keeps the current state.
func begin_guided(height: float) -> void:
	var already := guided
	guided = true
	_action = &""
	if not already:
		_queued = &""
	if height > 0.0:
		var box := recovering.shape as BoxShape3D
		box.size.y = height
		recovering.position.y = height * .5
		_set_state(State.RECOVERING)


func end_guided() -> void:
	if not guided:
		return
	guided = false
	# Release the action lock before replaying a buffered jump or slide.
	reacting = false
	if state == State.RECOVERING:
		velocity.y = 0.0
		_set_state(State.RUNNING if is_on_floor() else State.AIRBORNE)
	if _queued != &"" and _queued_left > 0.0:
		command(_queued)
		# An input buffered during a recovery can only produce an ordinary jump.
		_fresh_jump = false
	_queued = &""


func _active_box() -> Vector3:
	var shape := standing
	if not sliding.disabled:
		shape = sliding
	elif not recovering.disabled:
		shape = recovering
	return (shape.shape as BoxShape3D).size


func half_width() -> float:
	return _active_box().x * .5


func half_depth() -> float:
	return _active_box().z * .5


## Height the camera has to keep in frame.
func body_height() -> float:
	return _active_box().y


func release_hazard(body: PhysicsBody3D) -> void:
	pass_hazard(body)
	body.hide()
	body.collision_layer = 0


## Register the same exceptions before move_and_slide clips the step at
## the wall. A diagonal sweep can touch both obstacles in a single row.
func _phase_through_hazards(motion: Vector3) -> void:
	if is_on_floor():
		motion.y = maxf(0, motion.y)
	for i in 2:
		if not test_move(global_transform, motion, _phase_hit, safe_margin):
			return
		var body := _phase_hit.get_collider() as PhysicsBody3D
		if not body or not body.is_in_group(&"hazard") or _passed.has(body):
			return
		hazard_contact.emit(body)
		if not _passed.has(body):
			return


func pass_hazard(body: PhysicsBody3D) -> void:
	add_collision_exception_with(body)
	_passed.append(body)
	hazard_bypassed.emit(body)


func can_stand() -> bool:
	_clearance_query.transform = standing.global_transform
	_clearance_query.collision_mask = collision_mask
	# Exclude floor contact while checking ceilings on every solid layer we use.
	_clearance_query.transform.origin.y += .01
	return get_world_3d().direct_space_state.intersect_shape(_clearance_query, 1).is_empty()


func stop() -> void:
	transition = null
	velocity = Vector3.ZERO
	_set_state(State.STOPPED)


func _set_state(next: State) -> void:
	if state == next:
		return
	state = next
	_slide_jump_left = 0.0
	if state not in [State.PERFECT_JUMP_DETECTED, State.SPEED_VAULT]:
		vault = null
	if state not in [State.STOPPED, State.GROUND_ROLL]:
		standing.disabled = state in [State.SLIDING, State.RECOVERING]
		sliding.disabled = state != State.SLIDING
		recovering.disabled = state != State.RECOVERING
	state_changed.emit(state)
