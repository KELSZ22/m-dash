## Blender placements use X across, Y forward, Z up. No lane or timing data.
extends Node3D

const KIT := preload("res://assets/models/vertical/district.glb")
const PLAN := preload("res://assets/models/vertical/district.json")
## A finite review scene can supply a different kit with the same sockets.
var layout: JSON = PLAN
var modules: PackedScene = KIT
var buildings: Dictionary[String, StaticBody3D] = {}
var infill: Array[MeshInstance3D] = []
var utilities: Array[MeshInstance3D] = []


func assemble(surroundings_only := false) -> bool:
	var plan: Dictionary = layout.data
	var kit := modules.instantiate()
	var batches: Dictionary = {}
	for item: Array in plan.placements:
		var key: String = item[0]
		var source := kit.get_node_or_null(key) as MeshInstance3D
		if not source:
			kit.free()
			return false
		var pose := Transform3D(Basis(Vector3.UP, deg_to_rad(item[4])), Vector3(item[1], item[3], -item[2]))
		var group: String = item[5]
		if surroundings_only:
			# The stream owns every street and playable lot. Leave the north
			# end open for the first generated address and its neighbors.
			if group in ["street", "main", "utility"] or item[2] > 157:
				continue
			# The long opening market replaces a low rear frontage.
			if item[2] < -9 and absf(item[1]) < 10:
				continue
		if group in ["sky", "life"]:
			var cell := key + "_" + str(floori(item[2] / 45.0))
			if not batches.has(cell):
				batches[cell] = []
			batches[cell].append(pose)
			continue
		var art := MeshInstance3D.new()
		art.name = key
		art.mesh = source.mesh
		art.transform = pose
		add_child(art, true)
		if group == "main":
			var size: Array = plan.buildings[key]
			var building := StaticBody3D.new()
			building.name = key + "Body"
			building.position = pose.origin + Vector3.UP * size[2]
			var floor_shape := CollisionShape3D.new()
			floor_shape.name = "Floor"
			var box := BoxShape3D.new()
			box.size = Vector3(size[0], size[2], size[1])
			floor_shape.shape = box
			floor_shape.position.y = -size[2] * .5
			building.add_child(floor_shape)
			add_child(building)
			buildings[key] = building
		elif group == "utility":
			art.set_meta("module", key)
			utilities.append(art)
		elif group != "street":
			if group == "infill":
				infill.append(art)
			art.visibility_range_end = 110
			if group == "outer":
				art.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for cell: String in batches:
		var key := cell.get_slice("_", 0)
		var batch := MultiMeshInstance3D.new()
		var mesh := MultiMesh.new()
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.mesh = (kit.get_node(key) as MeshInstance3D).mesh
		mesh.instance_count = batches[cell].size()
		for i in mesh.instance_count:
			mesh.set_instance_transform(i, batches[cell][i])
		batch.multimesh = mesh
		if key.begins_with("Far"):
			batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		else:
			batch.visibility_range_end = 85
		add_child(batch)
	kit.free()
	return true
