## Live Raid. Reuse a rolling set of addresses and their individual solids.
extends "ilaya.gd"

const Pursuer = preload("res://features/catcher/catcher.gd")
const Plan = preload("city_plan.gd")
const Lot = preload("city_lot.gd")
const EXTENSIONS := preload("res://assets/models/vertical/avenues.glb")
const POOL_SIZE := 12
var lots: Array[Lot] = []
var _mesh_bank: Dictionary[String, Mesh] = {}
var _plan: Plan
var _origin := 0.0
var _original := false


func start(movement: Movement, lane_width: float, difficulty: Planner.Director = null,
		player: Player = null, parkour: Parkour = null) -> bool:
	if not player or not difficulty or not lots.is_empty() or movement.speed <= 0 \
			or not is_equal_approx(lane_width, Profile.SPACING):
		return false
	hide()
	_player = player
	_parkour = parkour
	_end_z = -INF
	_original = difficulty.start_distance == 0
	_plan = Plan.new(course_seed, difficulty)
	add_child(district)
	if _original and not district.assemble(true):
		return false
	for source: PackedScene in [district.modules, EXTENSIONS]:
		var kit := source.instantiate()
		for mesh: MeshInstance3D in kit.get_children():
			_mesh_bank[mesh.name] = mesh.mesh
		kit.free()
	# A distance preview can start beyond the authored district.
	var material := _mesh_bank["Azotea"].surface_get_material(0) as StandardMaterial3D
	_paint.set_shader_parameter("atlas", material.albedo_texture)
	var asphalt := _ground(Color("554f5b"))
	var paving := _ground(Color("b49c89"))
	for i in POOL_SIZE:
		var lot := Lot.new()
		add_child(lot)
		lot.build(_mesh_bank, asphalt, paving, coin_collected.emit, _paint)
		if not _append(lot):
			return false
	_player.position = Vector3(0, lots[0].spec.size.y, 0)
	var npc := get_node("../Catcher") as Pursuer
	npc.position.y = _player.position.y
	# Frequent crossings require a cruise-capable flight. Keep the original
	# acceleration, obstacle decisions and independent spacing controller.
	npc.movement.config = npc.config.duplicate()
	npc.movement.config.flight_limit = difficulty.config.maximum_speed
	npc.movement.config.flight_speed = 1.0
	_prepare_camera()
	show()
	return true


func _ground(color: Color) -> BoxMesh:
	var ground := BoxMesh.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	ground.material = material
	return ground


func _append(lot: Lot) -> bool:
	var previous: Lot = lots.back() if not lots.is_empty() else null
	var spec := _plan.next()
	var authored := _original and spec.index < Plan.OPENING.size()
	if not lot.configure(spec, previous, _origin, _mesh_bank, authored) \
			or (authored and previous and not _clear_crossing(lot.link)):
		push_error("Invalid address %d (%s)" % [spec.index, spec.key])
		return false
	if previous:
		links.append(lot.link)
	lots.append(lot)
	return true


func advance(local_z: float, catcher_z := -INF, catcher_visible := false) -> void:
	super.advance(local_z, catcher_z, catcher_visible)
	# Keep the entire incoming crossing until both independent actors land.
	if _cursor > 0 and maxf(local_z, catcher_z) < links[0].recovery.global_position.z - 12:
		links.pop_front().reset()
		_cursor -= 1
		var retired: Lot = lots.pop_front()
		if not _append(retired):
			_player.stop()
			return
		recycled += 1
		if recycled == Plan.OPENING.size():
			district.hide()


func rebase(amount: float, _lift := 0.0) -> void:
	_origin += amount
	for lot in lots:
		lot.position.z += amount
	if district.visible:
		district.position.z += amount
