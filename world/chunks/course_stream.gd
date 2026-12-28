class_name CourseStream
extends Node3D

const Player = preload("res://features/player/runner.gd")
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


func start(movement: Movement, lane_width: float, difficulty: Planner.Director = null, player: Player = null) -> bool:
	if not chunks.is_empty() or not profile or profile.rooftops.is_empty() or profile.rooftops.has(null):
		return false
	if not is_equal_approx(lane_width, Profile.SPACING) or movement.speed <= 0 or movement.lane_speed <= 0:
		return false
	_planner = Planner.new(profile, course_seed, movement, difficulty)
	# Reserve the full horizon up front. Two additional chunks cover
	# the approaching seam and the roof still under the trailing camera.
	var config := _planner.director.config
	var horizon := maxf(config.visible_metres, config.generation_seconds * movement.speed * config.maximum_multiplier)
	var capacity := maxi(CAPACITY, ceili(horizon / Profile.LENGTH) + 2)
	for index in capacity:
		var chunk := CHUNK.instantiate() as Chunk
		chunk.position.z = Chunk.ROW_OFFSET - Profile.FIRST_ROW - index * Profile.LENGTH
		add_child(chunk)
		chunk.prepare(profile)
		if index == 0 and player:
			_planner.validator.measure(chunk.hazards, (player.standing.shape as BoxShape3D).size,
				(player.sliding.shape as BoxShape3D).size)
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
		_next = (_next + 1) % chunks.size()
		if _next == recycled % chunks.size():
			break
	var oldest := chunks[recycled % chunks.size()]
	while local_z < oldest.position.z - Profile.LENGTH:
		oldest.position.z -= chunks.size() * Profile.LENGTH
		oldest.populate(_planner.next())
		recycled += 1
		oldest = chunks[recycled % chunks.size()]


func rebase(amount: float) -> void:
	for chunk in chunks:
		chunk.position.z += amount
