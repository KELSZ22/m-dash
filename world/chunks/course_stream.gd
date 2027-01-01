class_name CourseStream
extends Node3D

const Parkour = preload("res://features/parkour/parkour_controller.gd")
const Player = preload("res://features/player/runner.gd")
const Profile = preload("course_profile.gd")
const Planner = preload("route_planner.gd")
const Chunk = preload("chunk.gd")
const Movement = preload("res://features/player/movement_config.gd")
const CHUNK = preload("chunk.tscn")
const CAPACITY := 8

signal coin_collected(body: Node3D)
signal chunk_recycled(chunk: Chunk, row_index: int)

@export var profile: Profile = preload("default_course.tres")
@export var course_seed: int = 7403
var chunks: Array[Chunk] = []
var recycled: int = 0
var _player: Player
var _parkour: Parkour
var elevation := 0.0
var _planner: Planner
var _next: int = 0
var _clear: int = 0


func start(movement: Movement, lane_width: float, difficulty: Planner.Director = null,
		player: Player = null, parkour: Parkour = null) -> bool:
	if not chunks.is_empty() or not profile or profile.rooftops.is_empty() or profile.rooftops.has(null):
		return false
	if not profile.valid_footprints():
		return false
	if not is_equal_approx(lane_width, Profile.SPACING) or movement.speed <= 0 or movement.lane_speed <= 0:
		return false
	_player = player
	_parkour = parkour
	_planner = Planner.new(profile, course_seed, movement, difficulty)
	# Reserve the full horizon up front. Two additional chunks cover
	# the approaching seam and the roof still under the trailing camera.
	var config := _planner.director.config
	var horizon := maxf(config.visible_metres, config.generation_seconds * config.maximum_speed)
	var capacity := maxi(CAPACITY, ceili(horizon / Profile.LENGTH) + 2)
	for index in capacity:
		var chunk := CHUNK.instantiate() as Chunk
		chunk.position.z = Chunk.ROW_OFFSET - Profile.FIRST_ROW - index * Profile.LENGTH
		add_child(chunk)
		chunk.prepare(profile)
		chunk.fit_building(profile, course_seed, index)
		if index == 0 and player:
			_planner.validator.measure(chunk.hazards, (player.standing.shape as BoxShape3D).size,
				(player.sliding.shape as BoxShape3D).size)
		chunk.collected.connect(coin_collected.emit)
		chunk.populate(_planner.next())
		chunks.append(chunk)
	return true


## A candidate is still a complete ordinary roof. Decide once, at a
## distance where the whole approach is clear and the runner can react.
func _check_building_transition(index: int, local_z: float) -> void:
	var source := chunks[index]
	if not source.row.ramp_candidate:
		return
	var config := source.ramp.config
	if not config:
		source.row.ramp_candidate = false
		return
	var distance := local_z - source.position.z
	if distance > config.approach_distance:
		return
	source.row.ramp_candidate = false
	if distance < _player.running_speed * config.dash_cue_seconds or not _parkour or not _parkour.can_start_ramp():
		return
	var landing := chunks[(index + 1) % chunks.size()]
	if not source.transition_clear() or not landing.transition_clear():
		return
	var rise := -source.row.drop
	if not source.ramp.prepare(landing.get_node("RoofBody"), rise, source.row.tier, source.roof_joint):
		return
	# Validate before exposing the gap. The remaining pooled rows move
	# together, so the new roof has no vertical seam after the landing.
	landing.set_landing(true)
	landing.position.y += rise
	if not source.open_transition():
		landing.set_landing(false)
		landing.position.y -= rise
		return
	elevation = landing.position.y
	for chunk in chunks:
		if chunk.position.z < source.position.z:
			chunk.position.y = elevation
			chunk.row.elevation = chunk.position.y
	_player.approach = source.ramp


func advance(local_z: float, catcher_z := -INF, catcher_visible := false) -> void:
	# A missed coin can otherwise fill the close chase lens after a lane change.
	chunks[_next].cull_passed_coins(local_z)
	# Player cues and pickups must advance even while the catcher is recovering.
	while local_z < chunks[_next].position.z - Chunk.ROW_OFFSET - 1.0:
		if not catcher_visible:
			chunks[_next].retire_visuals()
		_next = (_next + 1) % chunks.size()
		if _next == recycled % chunks.size():
			break
	# Keep solids and takeoffs until both bodies clear them. Reserve the
	# forward half of the fixed pool even if a custom course is impassable.
	var trailing_z := clampf(catcher_z, local_z, local_z + Profile.LENGTH * 3)
	for i in chunks.size():
		if trailing_z >= chunks[_clear].position.z - Chunk.ROW_OFFSET - 1.0:
			break
		chunks[_clear].clear_row()
		_clear = (_clear + 1) % chunks.size()
	var oldest := chunks[recycled % chunks.size()]
	# Keep the takeoff until the trailing catcher and camera clear the gap.
	while trailing_z < oldest.position.z - Profile.LENGTH - (Chunk.BuildingTransition.TRIM if oldest.ramp.visible else 0.0):
		oldest.position.z -= chunks.size() * Profile.LENGTH
		var plan := _planner.next()
		plan.elevation = elevation
		oldest.fit_building(profile, course_seed, recycled + chunks.size())
		oldest.populate(plan)
		recycled += 1
		chunk_recycled.emit(oldest, recycled + chunks.size() - 1)
		oldest = chunks[recycled % chunks.size()]

	if _player:
		if _player.approach and local_z < _player.approach.global_position.z - Chunk.BuildingTransition.GAP:
			_player.approach = null
		_check_building_transition((_next + 1) % chunks.size(), local_z)
		_check_building_transition(_next, local_z)


func rebase(amount: float, lift := 0.0) -> void:
	elevation += lift
	for chunk in chunks:
		chunk.position += Vector3(0, lift, amount)
		chunk.row.elevation = chunk.position.y


func connection_near(z: float, lookahead: float) -> Chunk.BuildingTransition:
	for chunk in chunks:
		var distance := z - chunk.ramp.global_position.z
		if distance >= 0 and distance <= lookahead and chunk.ramp.available():
			return chunk.ramp
	return null


func pace() -> float:
	return _planner.director.speed if _planner else 0.0
