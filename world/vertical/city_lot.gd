## A reusable building, service volumes, pickup and incoming connection.
extends Node3D

const Plan = preload("city_plan.gd")
const Streetscape = preload("streetscape.gd")
const Link = preload("building_link.gd")
const Prototype = preload("neighborhood.gd")
const Chunk = preload("res://world/chunks/chunk.gd")
const WIDTH := Chunk.Profile.SPACING
var spec: Plan.Lot
var building := StaticBody3D.new()
var link := Prototype.LINK.instantiate() as Link
var _shape := BoxShape3D.new()
var _house := MeshInstance3D.new()
var _street := Streetscape.new()
var _services: Dictionary[String, StaticBody3D] = {}
var _coin := Chunk.COIN.instantiate() as Area3D
var _collected := false


func build(meshes: Dictionary, asphalt: BoxMesh, paving: BoxMesh, award: Callable,
		paint: Material) -> void:
	var surface := CollisionShape3D.new()
	surface.name = "Floor"
	surface.shape = _shape
	building.add_child(surface)
	add_child(building)
	_house.material_override = paint
	_house.visibility_range_end = 106.0
	add_child(_house)
	add_child(link)
	add_child(_street)
	_street.build(asphalt, paving, paint)
	for key: String in Prototype.SERVICES:
		var service := Chunk.HAZARDS[Prototype.SERVICES[key]].instantiate() as StaticBody3D
		service.get_node(NodePath(service.name)).free()
		var art := MeshInstance3D.new()
		art.name = "Architecture"
		art.mesh = meshes[key]
		art.material_override = paint
		art.visibility_range_end = 106.0
		service.add_child(art)
		add_child(service)
		_services[key] = service
	_coin.get_node("Disc").hide()
	_coin.body_entered.connect(func(body: Node3D) -> void:
		if not _collected:
			_collected = true
			award.call(body)
	)
	add_child(_coin)


func configure(plan: Plan.Lot, prior: Node3D, origin: float, meshes: Dictionary) -> bool:
	hide()
	link.reset()
	spec = plan
	position.z = origin - spec.distance
	_house.mesh = meshes["Raid" + spec.key]
	_house.position.x = spec.x
	building.position = Vector3(spec.x, spec.size.y, 0)
	_shape.size = spec.size
	building.get_node("Floor").position.y = -spec.size.y * .5
	for service in _services.values():
		service.hide()
		service.collision_layer = 0
	for lane in spec.services:
		var key: String = spec.services[lane]
		var service := _services[key]
		service.position = Vector3(spec.center + lane * WIDTH, spec.size.y, spec.distance - spec.service_at)
		if absf(service.position.x - spec.x) + 1.05 >= spec.size.x * .5 \
				or spec.service_at - spec.back() < 5 or spec.front() - spec.service_at < 4:
			return false
		service.get_node("Architecture").scale.x = -1.0 if lane < 0 and key != "Condenser" else 1.0
		service.collision_layer = 2
		service.show()
	_collected = false
	_coin.position = Vector3(spec.center + spec.reward_lane * WIDTH, spec.size.y + .9,
		spec.distance - 4 if spec.index == 0 else -4.0)
	if prior:
		link.tier = prior.spec.tier
		if not link.connect_roofs(prior.building, building, prior.spec.center, spec.center, prior.spec.precision):
			return false
	if not _street.place(spec, prior.spec if prior else null, meshes):
		return false
	show()
	return true
