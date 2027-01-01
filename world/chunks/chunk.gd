extends Node3D

const BuildingTransition = preload("res://features/parkour/ramp/ramp_obstacle.gd")
const CONNECTION = preload("res://features/parkour/ramp/ramp_obstacle.tscn")
var ramp: BuildingTransition
var roof_joint := 0.0
var footprint_index := 0
const ROW_OFFSET := 8.0
const Planner = preload("route_planner.gd")
const Zone = preload("res://world/obstacles/perfect_jump_zone.gd")
const Profile = preload("course_profile.gd")
const COIN = preload("res://world/collectibles/coin.tscn")
const HAZARDS := [preload("res://world/obstacles/wall.tscn"),
		preload("res://world/obstacles/lane_hurdle.tscn"),
		preload("res://world/obstacles/lane_beam.tscn")]

signal collected(body: Node3D)
signal footprint_changed(length: float)
var row: Planner.Row
var roofs: Array[Node3D] = []
var hazards: Array[StaticBody3D] = []
var coins: Array[Area3D] = []


func prepare(profile: Profile) -> void:
	roof_joint = profile.roof_joint
	ramp = CONNECTION.instantiate()
	add_child(ramp)
	ramp.reset()
	for scene in profile.rooftops:
		var roof := scene.instantiate() as Node3D
		add_child(roof)
		roofs.append(roof)
	# Two slots per type cover even a pair of identical obstacles.
	for scene: PackedScene in HAZARDS:
		for slot in 2:
			var obstacle := scene.instantiate() as StaticBody3D
			add_child(obstacle)
			hazards.append(obstacle)
	for index in 3:
		var coin := COIN.instantiate() as Area3D
		add_child(coin)
		coin.body_entered.connect(_pickup.bind(coin))
		coins.append(coin)


## Both opening and streamed roofs get their dimensions from the course.
## Width selection cannot consume the planner's hazard or transition draws.
func fit_building(profile: Profile, course_seed: int, index: int) -> void:
	if profile.roof_widths.is_empty():
		return
	var pair := posmod(hash(Vector2i(course_seed, index)) >> 16, profile.roof_widths.size() / 2)
	footprint_index = pair * 2 + posmod(index, 2)
	var width := profile.roof_widths[footprint_index]
	var offset := (width - 8.0) * (.36 if footprint_index % 2 else -.36)
	($RoofBody/Floor.shape as BoxShape3D).size.x = width
	$RoofBody.position.x = offset
	for roof in roofs:
		roof.scale.x = width / 8.0
		roof.position.x = offset


func transition_clear() -> bool:
	if row.hazards.count(-1) != 3:
		return false
	for obstacle in hazards:
		if obstacle.collision_layer != 0:
			return false
	return true


func populate(plan: Planner.Row) -> void:
	row = plan
	position.y = row.elevation
	ramp.reset()
	_set_length(Profile.LENGTH)
	for index in roofs.size():
		roofs[index].visible = index == row.roof
	clear_row()
	var slot := 0
	for index in 3:
		var kind := row.hazards[index]
		if kind >= 0:
			var obstacle := hazards[2 * kind + slot]
			obstacle.position = Vector3((index - 1) * Profile.SPACING, 0, -ROW_OFFSET)
			if kind == 1:
				var zone := obstacle.get_node("PerfectJumpZone") as Zone
				zone.set_pace(row.speed / Zone.REFERENCE_SPEED)
			obstacle.collision_layer = 2
			obstacle.show()
			slot += 1
		var coin := coins[index]
		coin.position = Vector3(row.lane * Profile.SPACING, 0.8, 6.0 - ROW_OFFSET - 3 * index)
		if row.ramp_candidate:
			coin.position.z = 9.0 - 2.3 * index
		coin.show()
		coin.get_node("Disc").show()
		coin.monitoring = true


func set_landing(trimmed: bool) -> void:
	_set_length(Profile.LENGTH - BuildingTransition.TRIM if trimmed else Profile.LENGTH, true)


func _set_length(length: float, landing := false) -> void:
	var center := (Profile.LENGTH - length) * (-.5 if landing else .5)
	var footprint := length
	if length > Profile.LENGTH * .5:
		length -= roof_joint
		center += roof_joint * .5
	($RoofBody/Floor.shape as BoxShape3D).size.z = length
	$RoofBody.position.z = center
	for roof in roofs:
		roof.scale.z = length / Profile.LENGTH
		roof.position.z = center
	footprint_changed.emit(footprint)


func open_transition() -> bool:
	_set_length(Profile.LENGTH * .5)
	if ramp.open():
		return true
	_set_length(Profile.LENGTH)
	return false


func cull_passed_coins(runner_z: float) -> void:
	# Only hide the visual. Pickup and scoring still use the original Area3D.
	for coin in coins:
		if coin.visible and position.z + coin.position.z > runner_z - .6:
			coin.get_node("Disc").hide()


## Hide a passed row from the close camera while the offscreen catcher
## still needs the solid. The next populate restores the shared hazard layer.
func retire_visuals() -> void:
	for obstacle in hazards:
		if obstacle.collision_layer != 0:
			obstacle.hide()
			obstacle.collision_layer = 16


func clear_row() -> void:
	for obstacle in hazards:
		obstacle.hide()
		obstacle.collision_layer = 0


func _pickup(body: Node3D, coin: Area3D) -> void:
	if coin.visible:
		coin.hide()
		coin.set_deferred("monitoring", false)
		collected.emit(body)

