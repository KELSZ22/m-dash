## Godot --path . --fixed-fps 60 --script tools/review_runner_motion.gd
## One controller-driven action per sheet. 72 frames in row-major order.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const OUTPUT := "res://.godot/impact_review/"


func _initialize() -> void:
	Raid.save_path = ""
	_capture.call_deferred()


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	for action in [&"jump", &"slide"]:
		for view in ["side", "front", "rear", "gameplay"]:
			await _sequence(action, view)
	quit()


func _sequence(action: StringName, view: String) -> void:
	var game := MAIN.instantiate() as Raid
	root.add_child(game)
	current_scene = game
	var camera := game.get_node("FollowCamera") as Camera3D
	var size := Vector2i(225, 400) if view == "gameplay" else Vector2i(225, 272)
	root.size = size
	if view != "gameplay":
		game.get_node("Overlay").hide()
		game.course.hide()
		camera.set_physics_process(false)
		camera.set_orthogonal(2.52, .05, 5.0)
	else:
		# Clear the opening wall without changing the real collision mask.
		game.runner.command(&"move_right")
		for tick in 15:
			await physics_frame
	var sheet := Image.create_empty(size.x * 9, size.y * 8, false, Image.FORMAT_RGB8)
	for i in 72:
		await process_frame
		if i == 6:
			game.runner.command(action)
		if view != "gameplay":
			var center := game.runner.global_position + Vector3.UP * .93
			var axis := Vector3.RIGHT if view == "side" else (Vector3.FORWARD if view == "front" else Vector3.BACK)
			camera.global_position = center + axis * 3.0
			camera.look_at(center)
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(frame, Rect2i(Vector2i.ZERO, size), Vector2i(i % 9, floori(i / 9.0)) * size)
	sheet.save_jpg(OUTPUT + action + "_" + view + ".jpg", .96)
	game.loadout.path = ""
	game.free()
