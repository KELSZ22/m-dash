class_name Runner
extends CharacterBody3D

const Config = preload("movement_config.gd")
enum State { RUNNING, AIRBORNE, SLIDING, STOPPED, RECOVERING }
const NO_LANE := 99

signal landed(impact_speed: float)
signal unprotected_hit(body: PhysicsBody3D, normal: Vector3)
signal hazard_bypassed(body: PhysicsBody3D)
signal hazard_contact(body: PhysicsBody3D)
signal state_changed(state: State)

@export var movement: Config
@export var lane_width: float = 2.5
var reacting := false
var stumble_scale: float = 1.0
var forward_scale: float = 1.0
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


func command(action: StringName) -> void:
	if state == State.STOPPED:
		return
	if guided:
		_queued = action
		_queued_left = recovery_input_buffer
		return
	match action:
		&"move_left":
			lane = maxi(-1, lane - 1)
		&"move_right":
			lane = mini(1, lane + 1)
		&"jump", &"slide":
			if state == State.RUNNING and not reacting:
				_action = action


func _physics_process(delta: float) -> void:
	if state == State.STOPPED:
		return
	if state == State.SLIDING:
		_remaining -= delta
		if not is_on_floor():
			_set_state(State.AIRBORNE)
		elif _remaining <= 0 and can_stand():
			_set_state(State.RUNNING)
	elif state == State.RUNNING and is_on_floor():
		if _action == &"jump":
			velocity.y = movement.jump_speed
			_set_state(State.AIRBORNE)
		elif _action == &"slide":
			_remaining = maxf(movement.slide_seconds, movement.slide_entry_seconds)
			_set_state(State.SLIDING)
	_action = &""
	velocity.x = clampf((lane * lane_width - position.x) / delta,
			-movement.lane_speed, movement.lane_speed)
	velocity.z = -movement.speed * forward_scale * stumble_scale
	if guided:
		velocity.x = guide.x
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
	if guided and not is_nan(guide.y):
		velocity.y = guide.y
	else:
		velocity.y -= movement.gravity * delta
	var impact_speed := maxf(0.0, -velocity.y)
	move_and_slide()
	for index in get_slide_collision_count():
		var hit := get_slide_collision(index)
		var body := hit.get_collider() as PhysicsBody3D
		# One recovery at a time. A second obstacle qualifies once it finishes.
		if guided:
			break
		if body and body.is_in_group(&"hazard") and not _passed.has(body):
			hazard_contact.emit(body)
			if not _passed.has(body):
				unprotected_hit.emit(body, hit.get_normal())
	# A removed hurdle top is not a landing surface.
	var grounded := is_on_floor()
	if grounded and state == State.AIRBORNE:
		grounded = false
		for index in get_slide_collision_count():
			var contact := get_slide_collision(index)
			if contact.get_normal().y > .7 and not _passed.has(contact.get_collider()):
				grounded = true
				break
	if state == State.AIRBORNE and grounded:
		_set_state(State.RUNNING)
		landed.emit(impact_speed)
	elif state == State.RUNNING and not is_on_floor():
		_set_state(State.AIRBORNE)


func interrupt_slide(seconds: float) -> void:
	if state == State.SLIDING:
		_remaining = seconds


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
	if state == State.RECOVERING:
		velocity.y = 0.0
		_set_state(State.RUNNING if is_on_floor() else State.AIRBORNE)
	if _queued != &"" and _queued_left > 0.0:
		command(_queued)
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
	velocity = Vector3.ZERO
	_set_state(State.STOPPED)


func _set_state(next: State) -> void:
	if state == next:
		return
	state = next
	if state != State.STOPPED:
		standing.disabled = state in [State.SLIDING, State.RECOVERING]
		sliding.disabled = state != State.SLIDING
		recovering.disabled = state != State.RECOVERING
	state_changed.emit(state)
