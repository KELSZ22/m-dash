extends SceneTree

func _initialize() -> void:
	var packed := load("res://assets/models/characters/main_character_hero.scn") as PackedScene
	if packed == null:
		push_error("missing packed hero")
		quit(1)
		return
	var actor := packed.instantiate()
	var body := actor.get_node("Athlete/Skeleton3D/Body") as MeshInstance3D
	var mesh := body.mesh
	print("surfaces ", mesh.get_surface_count())
	print("aabb ", body.get_aabb())
	print("binds ", body.skin.get_bind_count() if body.skin else 0)
	for i in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(i)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var mat := mesh.surface_get_material(i) as BaseMaterial3D
		print("surface ", i, " verts ", verts.size(), " tris ", indices.size() / 3, " mat ", mat.resource_name if mat else "none")
		if mat:
			print("  transparency ", mat.transparency, " albedo ", mat.albedo_texture.get_width() if mat.albedo_texture else 0, "x", mat.albedo_texture.get_height() if mat.albedo_texture else 0)
			print("  filter ", mat.texture_filter, " shading ", mat.shading_mode)
			if mat.albedo_texture:
				var img := mat.albedo_texture.get_image()
				if img:
					print("  image format ", img.get_format(), " mipmaps ", img.has_mipmaps(), " compressed ", img.is_compressed())
	actor.free()
	quit(0)
