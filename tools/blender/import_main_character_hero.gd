## Keep the game's AnimationPlayer and rest tracks. Replace only the skinned mesh.
extends SceneTree

const SOURCE := "res://tools/blender/review/main_character_hero/main_character_hero.glb"
const TARGET := "res://assets/models/characters/main_character_hero.scn"
const BASE := preload("res://assets/models/characters/runner_rig.scn")
const SKELETON := ^"Athlete/Skeleton3D"


func _initialize() -> void:
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var error := document.append_from_file(SOURCE, state)
	if error != OK:
		quit(error)
		return
	var imported := document.generate_scene(state)
	var actor := BASE.instantiate()
	var source := imported.get_node_or_null(SKELETON) as Skeleton3D
	var target := actor.get_node(SKELETON) as Skeleton3D
	error = _pack(actor, source, target)
	imported.free()
	actor.free()
	if error != OK:
		push_error("Cannot pack hero runner: " + error_string(error))
	quit(error)


func _pack(actor: Node, source: Skeleton3D, target: Skeleton3D) -> Error:
	if source == null or source.get_bone_count() != target.get_bone_count():
		return ERR_INVALID_DATA
	for bone in target.get_bone_count():
		if source.get_bone_name(bone) != target.get_bone_name(bone) \
				or source.get_bone_parent(bone) != target.get_bone_parent(bone) \
				or not source.get_bone_rest(bone).is_equal_approx(target.get_bone_rest(bone)):
			push_error("Rest mismatch on " + target.get_bone_name(bone))
			return ERR_INVALID_DATA
	var model := source.get_node_or_null("Body") as MeshInstance3D
	if model == null or model.skin == null or model.mesh.get_surface_count() != 2:
		return ERR_INVALID_DATA
	var atlas: ImageTexture
	for i in 2:
		var material := model.mesh.surface_get_material(i) as StandardMaterial3D
		if material == null or material.albedo_texture == null:
			return ERR_INVALID_DATA
		var expected: String = ["Outfit", "Band"][i]
		if material.resource_name != expected and not material.resource_name.begins_with(expected):
			push_error("Unexpected material " + material.resource_name)
			return ERR_INVALID_DATA
		material.resource_name = expected
		if atlas == null:
			var image := material.albedo_texture.get_image()
			image.generate_mipmaps()
			atlas = ImageTexture.create_from_image(image)
		material.albedo_texture = atlas
		material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		material.roughness = 0.81
		material.metallic = 0.0
	var body := target.get_node("Body") as MeshInstance3D
	body.mesh = model.mesh
	body.skin = model.skin
	print(body.skin.get_bind_count(), " binds, ", body.get_aabb())
	var packed := PackedScene.new()
	var error := packed.pack(actor)
	if error != OK:
		return error
	return ResourceSaver.save(packed, TARGET, ResourceSaver.FLAG_COMPRESS)
