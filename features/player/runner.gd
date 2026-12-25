class_name Runner
extends CharacterBody3D

const Config = preload("movement_config.gd")
enum State { RUNNING, AIRBORNE, SLIDING, STOPPED }

signal hazard_contact(body: PhysicsBody3D)
signal state_changed(state: State)

@export var movement: Config
@export var lane_width: float = 2.5
var forward_scale: float = 1.0
var _passed: Array[PhysicsBody3D] = []
var lane: int = 0
var state: State = State.RUNNING
var _remaining: float = 0.0
var _action: StringName

@onready var standing: CollisionShape3D = $Standing
@onready var sliding: CollisionShape3D = $Sliding


func command(action: StringName) -> void:
	if state == State.STOPPED:
		return
	match action:
		&"move_left":
			lane = maxi(-1, lane - 1)
		&"move_right":
			lane = mini(1, lane + 1)
		&"jump", &"slide":
			if state == State.RUNNING:
				_action = action


func _physics_process(delta: float) -> void:
	if state == State.STOPPED:
		return
	if state == State.SLIDING:
		_remaining -= delta
		if _remaining <= 0 and _can_stand():
			_set_state(State.RUNNING)
	elif state == State.RUNNING and is_on_floor():
		if _action == &"jump":
			velocity.y = movement.jump_speed
			_set_state(State.AIRBORNE)
		elif _action == &"slide":
			_remaining = movement.slide_seconds
			_set_state(State.SLIDING)
	_action = &""
	velocity.x = clampf((lane * lane_width - position.x) / delta,
			-movement.lane_speed, movement.lane_speed)
	velocity.z = -movement.speed * forward_scale
	# Release temporary exceptions before pooled obstacles are reused.
	for i in range(_passed.size() - 1, -1, -1):
		var body := _passed[i]
		if not is_instance_valid(body) or global_position.z < body.global_position.z - 1.0:
			if is_instance_valid(body):
				remove_collision_exception_with(body)
			_passed.remove_at(i)
	velocity.y -= movement.gravity * delta
	move_and_slide()
	for index in get_slide_collision_count():
		var hit := get_slide_collision(index)
		var body := hit.get_collider() as PhysicsBody3D
		if body and body.is_in_group(&"hazard") and not _passed.has(body):
			hazard_contact.emit(body)
			if not _passed.has(body):
				stop()
				return
	if state == State.AIRBORNE and is_on_floor():
		_set_state(State.RUNNING)
	elif state == State.RUNNING and not is_on_floor():
		_set_state(State.AIRBORNE)


func pass_hazard(body: PhysicsBody3D) -> void:
	add_collision_exception_with(body)
	_passed.append(body)


func _can_stand() -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = standing.shape
	query.transform = standing.global_transform
	query.collision_mask = 2 # Obstacles only, excluding the floor.
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func stop() -> void:
	velocity = Vector3.ZERO
	_set_state(State.STOPPED)


func _set_state(next: State) -> void:
	if state == next:
		return
	state = next
	if state != State.STOPPED:
		standing.disabled = state == State.SLIDING
		sliding.disabled = not standing.disabled
		$Visual.scale.y = 0.42 if standing.disabled else 1.0
	state_changed.emit(state)
