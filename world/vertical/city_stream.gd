## Live Raid. Reuse a rolling set of addresses and their individual solids.
extends "neighborhood.gd"

const Pursuer = preload("res://features/catcher/catcher.gd")
const Plan = preload("city_plan.gd")
const Lot = preload("city_lot.gd")
const DALISAY := preload("res://assets/models/dalisay/dalisay.glb")
const MITHI := preload("res://assets/models/mithi/mithi.glb")
const DETAILS := preload("res://assets/models/mithi/mithi_details.glb")
const SHELLS := preload("res://assets/models/dalisay/raid_shells.glb")
const POOL_SIZE := 12
var lots: Array[Lot] = []
var _mesh_bank: Dictionary[String, Mesh] = {}
var _plan: Plan
var _origin := 0.0
var _paint: Material
var _horizon := Node3D.new()


func start(movement: Movement, lane_width: float, difficulty: Planner.Director = null,
		player: Player = null, parkour: Parkour = null) -> bool:
	if not player or not difficulty or not lots.is_empty() or movement.speed <= 0 \
			or not is_equal_approx(lane_width, Profile.SPACING):
		return false
	hide()
	_player = player
	_parkour = parkour
	_end_z = -INF
	_plan = Plan.new(course_seed, difficulty)
	add_child(district)
	district.modules = DALISAY
	district.layout = preload("res://assets/models/dalisay/dalisay.json")
	for source: PackedScene in [district.modules, SHELLS, MITHI, DETAILS]:
		var kit := source.instantiate()
		for mesh: MeshInstance3D in kit.get_children():
			# Mithi is the actual art scene. Its numbered nodes share the original meshes.
			if source == MITHI and "_" in mesh.name:
				continue
			if source == DETAILS:
				# Bind the atlas locally. Imported meshes can also be in use by other scenes.
				var extension := mesh.mesh.duplicate() as ArrayMesh
				extension.surface_set_material(0, _mesh_bank["MithiNena"].surface_get_material(0))
				_mesh_bank[mesh.name] = extension
			else:
				_mesh_bank[mesh.name] = mesh.mesh
		kit.free()
	# Raid shells carry UVs only. Share the kit's original PBR maps.
	_paint = _mesh_bank["Rehas"].surface_get_material(0)
	if not _paint:
		return false
	var asphalt := _ground(Color("554f5b"))
	var paving := _ground(Color("867974"))
	for i in POOL_SIZE:
		var lot := Lot.new()
		district.add_child(lot)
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
	# Keep the live portrait profile. The finite gallery uses a wider lens.
	(get_node("../FollowCamera") as Camera).reset_tracking()
	_build_horizon()
	show()
	return true


## Distant silhouettes remain beyond the playable lots' visibility range.
## Only the group's depth follows the runner, including world-origin shifts.
func _build_horizon() -> void:
	district.add_child(_horizon)
	_horizon.position.z = -132
	for i in 17:
		var tower := MeshInstance3D.new()
		tower.mesh = _mesh_bank["Tower" + str((i * 7) % 5)]
		tower.position = Vector3((i - 8) * 11.5, 0, -12 * (i % 2))
		tower.scale.y = .65 + (i * 3 % 7) * .068
		tower.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_horizon.add_child(tower)
	var camera := get_node("../FollowCamera") as Camera
	camera.environment = camera.environment.duplicate()
	camera.environment.fog_depth_end = 177.0


func _ground(color: Color) -> BoxMesh:
	var ground := BoxMesh.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	ground.material = material
	return ground


func _append(lot: Lot) -> bool:
	var previous: Lot = lots.back() if not lots.is_empty() else null
	var spec := _plan.next()
	if not lot.configure(spec, previous, _origin, _mesh_bank) \
			or (previous and not _clear_crossing(lot.link)):
		push_error("Invalid address %d (%s)" % [spec.index, spec.key])
		return false
	if previous:
		links.append(lot.link)
	lots.append(lot)
	return true


func advance(local_z: float, catcher_z := -INF, catcher_visible := false) -> void:
	super.advance(local_z, catcher_z, catcher_visible)
	_horizon.position.z = local_z - 132
	# Keep the entire incoming crossing until both independent actors land.
	if _cursor > 0 and maxf(local_z, catcher_z) < links[0].recovery.global_position.z - 12:
		links.pop_front().reset()
		_cursor -= 1
		var retired: Lot = lots.pop_front()
		if not _append(retired):
			_player.stop()
			return
		recycled += 1


func rebase(amount: float, _lift := 0.0) -> void:
	_origin += amount
	_horizon.position.z += amount
	for lot in lots:
		lot.position.z += amount
