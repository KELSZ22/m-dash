## godot --headless --script tools/blender/import_brace.gd
extends SceneTree


func _initialize() -> void:
	quit(preload("bake_clips.gd").bake("brace", [0, 11], [&"HitBrace"], &""))
