## Capture the authored block separately from the live, recycled Raid streets.
extends SceneTree

const SCENE := preload("res://world/vertical/mithi.tscn")
const OUT := "res://docs/tondo/mithi/godot/"


func _initialize() -> void:
	_review.call_deferred()


func _review() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.set_disable_input(true)
	root.msaa_3d = Viewport.MSAA_4X
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var block := SCENE.instantiate()
	root.add_child(block)
	var camera := block.get_node("Portrait") as Camera3D
	await process_frame
	RenderingServer.force_draw(false)
	await _shot("portrait")
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	camera.position = Vector3(8.35, 1.68, 6.2)
	camera.look_at(Vector3(-4.8, 2.66, 2.5))
	camera.fov = 45.75
	await _shot("street")
	camera.position = Vector3(-18, 64, 34)
	camera.look_at(Vector3(-1, 3, -6))
	camera.fov = 33.17
	var environment := block.get_node("Daylight") as WorldEnvironment
	environment.environment = environment.environment.duplicate()
	environment.environment.fog_depth_begin = 61
	environment.environment.fog_depth_end = 181
	await _shot("aerial")
	quit()


func _shot(label: String) -> void:
	await process_frame
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	print(label, " ", image.get_size())
	if image.save_png(OUT + label + ".png") != OK:
		push_error("Could not write Mithi capture " + label)
		quit(1)
