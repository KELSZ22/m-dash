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
	if not is_equal_approx(mesh.get_aabb().size.y, 1.812388):
		return false
	var weighted: Dictionary[StringName, bool] = {}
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
					var joint := binding.get_bind_bone(bones[j])
					weighted[skeleton.get_bone_name(joint)] = true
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
	for side in [".L", ".R"]:
		for helper in ["Wrist", "Knee", "Elbow"]:
			if not weighted.has(StringName(helper + side)):
				return false
		for digit in ["Thumb", "Index", "Middle", "Ring", "Little"]:
			var parent := skeleton.find_bone("Hand" + side)
			for joint in range(1, 4):
				var name := StringName(digit + str(joint) + side)
				var bone := skeleton.find_bone(name)
				if not weighted.has(name) or bone < 0 or skeleton.get_bone_parent(bone) != parent:
					push_error("Unbound digit or broken joint chain at " + name)
					return false
				if side == ".L":
					var normal := skeleton.get_bone_global_rest(bone).basis.z
					var mirror := skeleton.find_bone(digit + str(joint) + ".R")
					normal.x = -normal.x
					if mirror < 0 or normal.dot(skeleton.get_bone_global_rest(mirror).basis.z) < .999:
						push_error("Asymmetric finger curl axis at " + name)
						return false
				parent = bone
	var open_edges := edges.values().count(1)
	print("Hero mesh has %d triangles, %d open edges and %d right wrist watch vertices" % [
		triangles, open_edges, watch_vertices])
	return triangles <= 6000 and open_edges == 0 and watch_vertices > 0
