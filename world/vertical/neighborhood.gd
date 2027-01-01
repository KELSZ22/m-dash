## One finite review block. No row generation, pooled decks or world rebasing.
extends "res://world/chunks/course_stream.gd"

const District = preload("district.gd")
const Link = preload("building_link.gd")
const LINK := preload("building_link.tscn")
const Camera = preload("res://features/camera/follow_camera.gd")
const ROOFS := ["Azotea", "Rosal", "Mercado", "Luntian", "Habihan", "Silangan"]
const CENTERS := [0.0, -4.0, 1.5, 5.5, 1.0, -4.5]
const SERVICES := {"Stairwell": 0, "Condenser": 1, "Shutter": 2}
var roofs := ROOFS
var centers := CENTERS
var precision_source := "Mercado"
var steps: Dictionary[String, Link.ClimbProfile] = {}
var pickup_offsets: Dictionary[String, float] = {}
var district := District.new()
var links: Array[Link] = []
var hazards: Array[StaticBody3D] = []
var _cursor := 0
var _end_z := 0.0


func start(movement: Movement, lane_width: float, _difficulty: Planner.Director = null,
		player: Player = null, parkour: Parkour = null) -> bool:
	if not player or not links.is_empty() or movement.speed <= 0 or not is_equal_approx(lane_width, Profile.SPACING):
		return false
	hide()
	_player = player
	_parkour = parkour
	add_child(district)
	if not district.assemble() or not district.buildings.has_all(roofs):
		return false
	for art in district.utilities:
		if not _attach_service(art):
			return false
	for i in roofs.size() - 1:
		var link := LINK.instantiate() as Link
		link.climb = steps.get(roofs[i])
		add_child(link)
		if not link.connect_roofs(district.buildings[roofs[i]], district.buildings[roofs[i + 1]],
				centers[i], centers[i + 1], roofs[i] == precision_source) or not _clear_crossing(link):
			push_error("Invalid crossing from " + roofs[i])
			return false
		links.append(link)
	for i in roofs.size():
		var coin := Chunk.COIN.instantiate() as Area3D
		coin.get_node("Disc").hide()
		coin.position = district.buildings[roofs[i]].position + Vector3(0, .9, -pickup_offsets.get(roofs[i], 4.0))
		coin.position.x = centers[i]
		coin.body_entered.connect(coin_collected.emit, CONNECT_ONE_SHOT)
		add_child(coin)
	# Finish on the last building with room for the normal stopping pose.
	var last: StaticBody3D = district.buildings[roofs.back()]
	var depth := ((last.get_node("Floor") as CollisionShape3D).shape as BoxShape3D).size.z
	_end_z = last.position.z - depth * .5 + 4
	_player.position = district.buildings[roofs[0]].position
	_player.position.x = centers[0]
	get_node("../Catcher").position.y = _player.position.y
	_prepare_camera()
	show()
	return true


func _prepare_camera() -> void:
	var camera := get_node("../FollowCamera") as Camera
	camera.profile = camera.profile.duplicate()
	camera.profile.camera_distance = 4.45
	camera.profile.camera_height = 3.32
	camera.profile.downward_tilt = 24.0
	camera.reset_tracking()


func _attach_service(art: MeshInstance3D) -> bool:
	var key: String = art.get_meta("module")
	if not SERVICES.has(key):
		return false
	var anchored := false
	for building: StaticBody3D in district.buildings.values():
		var local := building.to_local(art.global_position)
		var half := ((building.get_node("Floor") as CollisionShape3D).shape as BoxShape3D).size * .5
		if absf(local.y) < .01 and absf(local.x) + 1.05 < half.x and absf(local.z) + 1 < half.z:
			anchored = true
	if not anchored:
		return false
	var service := Chunk.HAZARDS[SERVICES[key]].instantiate() as StaticBody3D
	service.get_node(NodePath(service.name)).free()
	service.position = art.position
	add_child(service, true)
	art.reparent(service)
	hazards.append(service)
	return true


func _clear_crossing(link: Link) -> bool:
	for hazard in hazards:
		var solid := hazard.get_node("Collision") as CollisionShape3D
		var z := link.to_local(solid.global_position).z
		var radius := (solid.shape as BoxShape3D).size.z * .5
		if z + radius > -link.span - link.config.landing_depth - 2 and z - radius < 4:
			return false
	for building: StaticBody3D in district.buildings.values():
		var solid := building.get_node("Floor") as CollisionShape3D
		var z := link.to_local(solid.global_position).z
		var radius := (solid.shape as BoxShape3D).size.z * .5
		if z - radius < -.01 and z + radius > -link.span + .01:
			return false
	return true


func connection_near(z: float, lookahead: float) -> Chunk.BuildingTransition:
	for link in links:
		var distance := z - link.global_position.z
		if distance >= 0 and distance <= lookahead and link.available():
			return link
	return null


func advance(local_z: float, _catcher_z := -INF, _catcher_visible := false) -> void:
	if local_z <= _end_z:
		_player.stop()
		return
	if _cursor >= links.size():
		return
	var link := links[_cursor]
	if local_z < link.ledge.global_position.z:
		_player.transfer = null
		_player.approach = null
		_cursor += 1
	elif not _player.transition and not _player.approach and not _player.transfer:
		if link.precision and _parkour and _parkour.can_start_ramp() \
				and local_z - link.global_position.z >= pace() * link.config.dash_cue_seconds:
			_player.approach = link
		else:
			_player.transfer = link


func pace() -> float:
	return _player.running_speed if _player else 0.0
