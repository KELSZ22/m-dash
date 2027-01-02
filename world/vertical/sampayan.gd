## Three attached terraces for a fixed Raid playtest. No changes to CityPlan.
extends "res://world/vertical/neighborhood.gd"

const PLAN := preload("res://assets/models/sampayan/sampayan.json")
const PROPS := preload("res://assets/models/dalisay/dalisay.glb")
const STEP := preload("res://features/parkour/context/terrace.tres")
var _paint: Material


func _init() -> void:
	roofs = ["Liwayway", "Sampaguita", "Amihan"]
	centers = [0.0, 0.0, -1.25]
	steps = {"Liwayway": STEP}
	precision_source = "Sampaguita"
	pickup_offsets = {"Liwayway": -17.0, "Sampaguita": -25.0, "Amihan": -20.0}
	district.modules = preload("res://assets/models/sampayan/sampayan.glb")
	district.layout = PLAN
	district.child_entered_tree.connect(_finish_mesh)


func start(movement: Movement, lane_width: float, difficulty: Planner.Director = null,
		player: Player = null, parkour: Parkour = null) -> bool:
	var kit := PROPS.instantiate()
	_paint = (kit.get_node("Rehas") as MeshInstance3D).mesh.surface_get_material(0)
	kit.free()
	if not _paint or not super.start(movement, lane_width, difficulty, player, parkour):
		return false
	var street := District.new()
	street.modules = PROPS
	street.layout = JSON.new()
	street.layout.data = {"placements": PLAN.data.props}
	add_child(street)
	return street.assemble()


func _finish_mesh(child: Node) -> void:
	if child is GeometryInstance3D:
		child.material_override = _paint


func _prepare_camera() -> void:
	# The first continuous slab begins behind the start line.
	_player.position.z = 0.0
	(get_node("../FollowCamera") as Camera).reset_tracking()


func _attach_service(art: MeshInstance3D) -> bool:
	# Both low objects share the lane hurdle dimensions. Only the AC bank
	# has a Speed Vault window. Ordinary jump stays available at the divider.
	var divider: bool = art.get_meta("module") == "Divider"
	if divider:
		art.set_meta("module", "Condenser")
	if not super._attach_service(art):
		return false
	if divider:
		art.set_meta("module", "Divider")
		art.get_parent().get_node("PerfectJumpZone").vault_compatible = false
	return true


func advance(local_z: float, catcher_z := -INF, catcher_visible := false) -> void:
	# Do not reserve skills or switch to a wide shot for an entire block.
	if _cursor < links.size():
		var link := links[_cursor]
		if local_z - link.global_position.z > link.config.approach_distance:
			return
	super.advance(local_z, catcher_z, catcher_visible)
