## After export_slide.py, run godot --headless --script tools/blender/import_slide.gd
extends SceneTree


func _initialize() -> void:
	quit(preload("bake_clips.gd").bake("slide", [0, 8, 16, 24, 26, 32],
		[&"SlideEnter", &"SlideSustain", &"SlideExit", &"", &"HitSlide"], &"SlideSustain"))
