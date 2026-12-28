## After export_speed_vault.py, run godot --headless --script tools/blender/import_speed_vault.gd
extends SceneTree


func _initialize() -> void:
	quit(preload("bake_clips.gd").bake("speed_vault", [0, 18], [&"speed_vault"], &""))
