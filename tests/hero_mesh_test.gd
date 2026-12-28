## godot --headless --path . --script tests/hero_mesh_test.gd
extends SceneTree

const HERO := preload("res://assets/models/characters/main_character_hero.scn")


func _initialize() -> void:
	var actor := HERO.instantiate()
	var body := actor.get_node("Athlete/Skeleton3D/Body") as MeshInstance3D
	var valid := _check_mesh(body.mesh, body.skin, body.get_parent() as Skeleton3D)
	actor.free()
	if not valid:
		push_error("Hero mesh failed validation")
	quit(0 if valid else 1)


func _check_mesh(mesh: Mesh, binding: Skin, skeleton: Skeleton3D) -> bool:
	if mesh.get_surface_count() != 2:
		return false
	var triangles := 0
	var points: Dictionary[Vector3, int] = {}
	var influences: Array[Dictionary] = []
	var edges: Dictionary[Vector2i, int] = {}
	var watch_vertices := 0
	for surface in 2:
		var material := mesh.surface_get_material(surface) as StandardMaterial3D
		if not material or material.resource_name != ["Outfit", "Smartwatch"][surface]:
			return false
		if surface == 1 and (not material.emission_enabled or not material.emission_texture):
			return false
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		triangles += indices.size() / 3
		if bones.size() != 4 * vertices.size() or weights.size() != bones.size():
			return false
		# The GLB splits vertices by UV chart and material. Copies must still
		# follow the same bones, or the seam will open during animation.
		for i in vertices.size():
			var p := vertices[i]
			var skin: Dictionary[int, float] = {}
			var total := 0.0
			for j in range(i * 4, i * 4 + 4):
				if weights[j] > 0.0:
					skin[bones[j]] = weights[j]
					total += weights[j]
			if absf(total - 1.0) > .001:
				return false
			if not points.has(p):
				points[p] = influences.size()
				influences.append(skin)
			elif influences[points[p]] != skin:
				push_error("Inconsistent skin weights at %s" % p)
				return false
			if surface == 1:
				# The right arm has negative X in the model's rest pose.
				if p.x > -.32 or p.y < .93 or p.y > 1.20 or skin.size() != 1:
					return false
				var slot: int = skin.keys()[0]
				var bone := binding.get_bind_name(slot)
				if bone.is_empty():
					bone = skeleton.get_bone_name(binding.get_bind_bone(slot))
				if bone != &"Forearm.R":
					return false
				watch_vertices += 1
		for i in range(0, indices.size(), 3):
			for j in 3:
				var a := points[vertices[indices[i + j]]]
				var b := points[vertices[indices[i + (j + 1) % 3]]]
				var edge := Vector2i(mini(a, b), maxi(a, b))
				edges[edge] = edges.get(edge, 0) + 1
	var open_edges := edges.values().count(1)
	print("Hero mesh has %d triangles, %d open edges and %d right wrist watch vertices" % [
		triangles, open_edges, watch_vertices])
	return triangles <= 6000 and open_edges == 0 and watch_vertices > 0
