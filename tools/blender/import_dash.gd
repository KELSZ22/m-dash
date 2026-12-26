## After export_dash.py, run godot --headless --script tools/blender/import_dash.gd
extends SceneTree

const BOUNDS := [0, 3, 7, 15, 19, 24]
const CLIPS := [&"DashStart", &"DashAccelerate", &"DashSustain", &"DashDecelerate", &"DashRecovery"]


func _initialize() -> void:
	quit(preload("bake_clips.gd").bake("dash", BOUNDS, CLIPS, &"DashSustain"))
