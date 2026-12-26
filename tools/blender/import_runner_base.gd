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
	var player := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var library := player.get_animation_library(&"")
	var clip := library.get_animation(library.get_animation_list()[0])
	clip.loop_mode = Animation.LOOP_LINEAR
	library.rename_animation(library.get_animation_list()[0], &"Run")
	print(clip.length, " tracks ", clip.get_track_count())
	var packed := PackedScene.new()
	var err := packed.pack(scene)
	if err == OK:
		err = ResourceSaver.save(packed, TARGET, ResourceSaver.FLAG_COMPRESS)
	scene.free()
	quit(err)

