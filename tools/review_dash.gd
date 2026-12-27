## godot --fixed-fps 60 --script tools/review_dash.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Controller = preload("res://features/parkour/parkour_controller.gd")
const OUTPUT := "res://.godot/dash/frames/"


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _capture(view: String, frame: int) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.save_png(OUTPUT + "%s_%02d.png" % [view, frame]) != OK:
		quit(1)


func _run() -> void:
	var game := load("res://modes/raid/main.tscn").instantiate() as Raid
	root.add_child(game)
	current_scene = game
	var controller := game.get_node("Parkour") as Controller
	var camera := game.get_node("FollowCamera") as Camera3D
	var runner := game.runner
	var ground := Line2D.new()
	ground.width = 1.5
	ground.default_color = Color("c4e1ea")
	root.add_child(ground)
	ground.hide()
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	for tick in 80:
		await physics_frame
		if tick == 3:
			runner.command(&"move_right")
		if tick == 16 and not controller.activate(1):
			push_error("Dash unavailable")
			quit(1)
			return
		if tick % 2 == 0:
			continue
		await RenderingServer.frame_post_draw
		paused = true
		var frame := tick / 2
		var saved := camera.transform
		await _capture("gameplay", frame)
		for path in ["Course", "Overlay", "Catcher"]:
			game.get_node(path).hide()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 3.95
		var center := runner.position + Vector3.UP * .86
		var views := {"side": Vector3.RIGHT, "front": Vector3.FORWARD, "rear": Vector3.BACK}
		for view in views:
			var direction: Vector3 = views[view]
			camera.look_at_from_position(center + direction * 4.0, center)
			var y := camera.unproject_position(runner.global_position).y
			ground.points = PackedVector2Array([Vector2(0, y), Vector2(root.get_visible_rect().size.x, y)])
			ground.show()
			await _capture(view, frame)
		ground.hide()
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.transform = saved
		for path in ["Course", "Overlay", "Catcher"]:
			game.get_node(path).show()
		paused = false
	quit()
