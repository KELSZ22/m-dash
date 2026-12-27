## Rebuild the player-only packed scene after export_runner_form.py.
extends SceneTree

const SOURCE := "res://tools/blender/review/runner_form/runner_form.glb"
const TARGET := "res://assets/models/characters/runner_form.scn"
const BASE := preload("res://assets/models/characters/runner_rig.scn")
const SKELETON_PATH := ^"Athlete/Skeleton3D"


func _initialize() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_file(SOURCE, state)
	if err != OK:
		quit(err)
		return
	var imported := doc.generate_scene(state, 60.0)
	var actor := BASE.instantiate()
	var source := imported.get_node_or_null(SKELETON_PATH) as Skeleton3D
	var target := actor.get_node(SKELETON_PATH) as Skeleton3D
	if source == null or not _compatible(source, target):
		push_error("Player rig does not match the animation skeleton")
		err = ERR_INVALID_DATA
	else:
		err = _pack_player(actor, source, target)
	imported.free()
	actor.free()
	quit(err)


func _compatible(source: Skeleton3D, target: Skeleton3D) -> bool:
	if source.get_bone_count() != target.get_bone_count():
		return false
	for bone in target.get_bone_count():
		if source.get_bone_name(bone) != target.get_bone_name(bone) \
				or source.get_bone_parent(bone) != target.get_bone_parent(bone) \
				or not source.get_bone_rest(bone).is_equal_approx(target.get_bone_rest(bone)):
			return false
	return true


func _pack_player(actor: Node, source: Skeleton3D, target: Skeleton3D) -> Error:
	var model := source.get_node_or_null("Body") as MeshInstance3D
	if model == null or model.skin == null or model.mesh == null:
		return ERR_INVALID_DATA
	# Reuse the original node paths, rest tracks and player orientation.
	var body := target.get_node("Body") as MeshInstance3D
	# glTF stores linear vertex colors. Compatibility shades in sRGB space.
	var mesh := ArrayMesh.new()
	for i in model.mesh.get_surface_count():
		var arrays := model.mesh.surface_get_arrays(i)
		var material := model.mesh.surface_get_material(i) as StandardMaterial3D
		if material.vertex_color_use_as_albedo:
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			for j in colors.size():
				colors[j] = colors[j].linear_to_srgb()
			arrays[Mesh.ARRAY_COLOR] = colors
			material.vertex_color_is_srgb = true
			material.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT_WRAP
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(i, material)
	body.mesh = mesh
	body.skin = model.skin
	print("Player ", target.get_bone_count(), " bones, ", body.skin.get_bind_count(),
			" binds, ", body.mesh.get_surface_count(), " surfaces, ", body.get_aabb())
	var packed := PackedScene.new()
	var err := packed.pack(actor)
	if err != OK:
		return err
	return ResourceSaver.save(packed, TARGET, ResourceSaver.FLAG_COMPRESS)
