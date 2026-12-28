## godot --disable-vsync --fixed-fps 60 --script tools/review_sprint.gd -- [side|views|game|profile] [label]
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const OUTPUT := "res://.godot/sprint/"
const HURDLE = preload("res://world/obstacles/lane_hurdle.tscn")


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var view := args[0] if not args.is_empty() else "game"
	var folder := OUTPUT + (args[1] if args.size() > 1 else view) + "/"
	DirAccess.make_dir_recursive_absolute(folder)
	var game := load("res://modes/raid/main.tscn").instantiate() as Raid
	root.size = Vector2i(360, 640) if view == "game" else Vector2i(448, 448)
	root.add_child(game)
	var runner := game.runner
	var camera: Camera3D
	if view != "game":
		camera = Camera3D.new()
		game.add_child(camera)
		camera.environment = game.get_node("FollowCamera").environment
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 2.08
		camera.make_current()
		game.get_node("Overlay").hide()
	for chunk in game.course.chunks:
		chunk.clear_row()
		if camera:
			for coin in chunk.coins:
				coin.hide()
	for i in 36:
		await physics_frame
	var log := FileAccess.open(folder + "frames.txt", FileAccess.WRITE)
	for tick in (278 if view in ["game", "profile"] else 60):
		if view in ["game", "profile"]:
			if tick == 0:
				var hurdle := HURDLE.instantiate() as StaticBody3D
				game.add_child(hurdle)
				hurdle.position.z = runner.position.z - 9.0
			if tick == 190 and not game.get_node("Parkour").activate(1):
				quit(1)
				return
			if tick == 247:
				runner.command(&"move_left")
		await physics_frame
		var visual := runner.get_node("Visual")
		if camera:
			var direction := Vector3(1, .06, 0)
			if view == "views":
				direction = [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3(1, .18, -.8)][tick / 15]
			var target := runner.position + Vector3(0, .91, 0)
			camera.look_at_from_position(target + direction.normalized() * 1.7, target)
		await RenderingServer.frame_post_draw
		log.store_line("%s %s %.3f %.2f" % [visual.motion, game.get_node("Catcher").state,
			visual.playback.get_current_play_position(), -runner.velocity.z])
		var frame := root.get_texture().get_image()
		if frame.save_jpg(folder + "%03d.jpg" % tick, .93) != OK:
			quit(1)
			return
	quit()
