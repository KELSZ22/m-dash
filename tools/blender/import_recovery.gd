## After export_recovery.py, run godot --headless --script tools/blender/import_recovery.gd
extends SceneTree


func _initialize() -> void:
	quit(preload("bake_clips.gd").bake("recovery", [0, 18, 20, 38, 40, 54, 56, 70],
		[&"ClimbOverRecovery", &"", &"CrouchRecovery", &"", &"LaneRedirectLeft", &"", &"LaneRedirectRight"], &""))
