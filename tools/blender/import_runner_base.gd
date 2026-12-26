# Run after export_runner_base.py with Godot --headless --script tools/blender/import_runner_base.gd
extends SceneTree

const SOURCE := "res://tools/blender/review/main_character_base/run.glb"
const TARGET := "res://assets/models/characters/runner_rig.scn"


func _initialize() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(SOURCE, state) != OK:
		quit(1)
		return
	var scene := doc.generate_scene(state, 60.0)
	scene.name = "Athlete"
	var skeleton := scene.find_child("Skeleton3D", true, false) as Skeleton3D
	var body := scene.find_child("Body", true, false) as MeshInstance3D
	if skeleton == null or body == null or body.skin == null:
		push_error("Imported mannequin is missing Skeleton3D, Body, or skin")
		quit(1)
		return
	print("imported bones ", skeleton.get_bone_count(), " skin binds ", body.skin.get_bind_count())
	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err == OK:
		err = ResourceSaver.save(packed, TARGET, ResourceSaver.FLAG_COMPRESS)
	scene.free()
	quit(err)
