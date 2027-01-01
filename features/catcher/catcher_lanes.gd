## A snapshot of the nearest live solid in each lane, sampled on the decision clock.
extends RefCounted

const Profile = preload("res://world/chunks/course_profile.gd")
const Definition = preload("res://features/player/recovery/obstacle_recovery.gd")
var _origin_z := 0.0
var _solids: Array[PhysicsBody3D] = [null, null, null]


static func action(body: PhysicsBody3D) -> StringName:
	if not is_instance_valid(body) or body.collision_layer == 0:
		return &""
	var definition := body.get_meta(&"recovery", null) as Definition
	if definition:
		match definition.category:
			Definition.Category.LOW_OVERHEAD: return &"slide"
			Definition.Category.LOW_BARRIER, Definition.Category.MINOR_OBSTACLE: return &"jump"
	return &"redirect"


func scan(sensor: Area3D, horizon: float, origin := 0.0) -> void:
	_origin_z = sensor.global_position.z
	_solids.fill(null)
	for node in sensor.get_overlapping_bodies():
		var body := node as PhysicsBody3D
		if not body or body.collision_layer == 0:
			continue
		var distance := _origin_z - body.global_position.z
		if distance < -1.0 or distance > horizon:
			continue
		var shape := body.get_node_or_null("Collision") as CollisionShape3D
		var half_width := Profile.SPACING * .5
		if shape and shape.shape is BoxShape3D:
			half_width = (shape.shape as BoxShape3D).size.x * .5
		for i in 3:
			if absf(body.global_position.x - origin - (i - 1) * Profile.SPACING) > half_width + .35:
				continue
			if not _solids[i] or body.global_position.z > _solids[i].global_position.z:
				_solids[i] = body


func obstacle(lane: int) -> PhysicsBody3D:
	var body := _solids[lane + 1]
	return body if is_instance_valid(body) and body.collision_layer != 0 else null


func choose(lane: int, goal: int, approach: float, forced_exit := false) -> int:
	var here := action(obstacle(lane))
	var direction := signi(goal - lane)
	if not forced_exit and here != &"redirect":
		if direction == 0:
			return lane # Stay on the pursuit line and handle a hurdle or beam.
		var next := obstacle(lane + direction)
		if not next or (action(next) != &"redirect" and _origin_z - next.global_position.z >= approach):
			return lane + direction
		if here == &"":
			return lane
	# Prefer a clear adjacent lane, then a traversable one. Break ties
	# toward the goal, then left. Never cut straight across two lanes.
	if direction == 0:
		direction = -1
	for pass_index in 2:
		for side in 2:
			var candidate := lane + (direction if side == 0 else -direction)
			if absi(candidate) > 1:
				continue
			var response := action(obstacle(candidate))
			if response == &"" or (pass_index == 1 and response != &"redirect"):
				return candidate
	return lane
