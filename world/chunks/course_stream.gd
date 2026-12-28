class_name CourseStream
extends Node3D

const Profile = preload("course_profile.gd")
const Planner = preload("route_planner.gd")
const Chunk = preload("chunk.gd")
const Movement = preload("res://features/player/movement_config.gd")
const CHUNK = preload("chunk.tscn")
const CAPACITY := 8

signal coin_collected(body: Node3D)

@export var profile: Profile = preload("default_course.tres")
@export var course_seed: int = 7403
var chunks: Array[Chunk] = []
var recycled: int = 0
var _planner: Planner
var _next: int = 0


func start(movement: Movement, lane_width: float) -> bool:
	if not chunks.is_empty() or not profile or profile.rooftops.is_empty() or profile.rooftops.has(null):
		return false
	if not is_equal_approx(lane_width, Profile.SPACING) or movement.speed <= 0 or movement.lane_speed <= 0:
		return false
	_planner = Planner.new(profile, course_seed, movement)
	for index in CAPACITY:
		var chunk := CHUNK.instantiate() as Chunk
		add_child(chunk)
		chunk.prepare(profile)
		chunk.position.z = -8.0 - index * Profile.LENGTH
		chunk.collected.connect(coin_collected.emit)
		chunk.populate(_planner.next())
		chunks.append(chunk)
	return true


func advance(local_z: float) -> void:
	# A missed coin can otherwise fill the close chase lens after a lane change.
	chunks[_next].cull_passed_coins(local_z)
	# The previous row is cleared only after the runner's entire shape passes it.
	while local_z < chunks[_next].position.z - 5.0:
		chunks[_next].clear_row()
		_next = (_next + 1) % CAPACITY
		if _next == recycled % CAPACITY:
			break
	var oldest := chunks[recycled % CAPACITY]
	while local_z < oldest.position.z - Profile.LENGTH:
		oldest.position.z -= CAPACITY * Profile.LENGTH
		oldest.populate(_planner.next())
		recycled += 1
		oldest = chunks[recycled % CAPACITY]


func rebase(amount: float) -> void:
	for chunk in chunks:
		chunk.position.z += amount
