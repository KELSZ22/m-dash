## godot --disable-vsync --fixed-fps 60 --script tools/review_air_roll.gd -- game 8
## Views: game, side, rear. Supply swipe tick, then optionally "beam".
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const OUTPUT := "res://.godot/roll/"


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var view := args[0] if args.size() else "game"
	var review := view in ["side", "rear"]
	var beam := args.has("beam")
	var down := int(args[1]) if args.size() > 1 else 8
	var game := load("res://modes/raid/main.tscn").instantiate() as Raid
	root.size = Vector2i(448, 448) if review else Vector2i(360, 640)
	root.add_child(game)
	game.get_node("RunnerInput").set_process_input(false)
	game.get_node("RunnerInput").set_process_unhandled_input(false)
	var runner := game.runner
	var camera: Camera3D
	if review:
		camera = Camera3D.new()
		game.add_child(camera)
		camera.environment = game.get_node("FollowCamera").environment
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 2.36
		camera.make_current()
		game.get_node("Overlay").hide()
	for chunk in game.course.chunks:
		chunk.clear_row()
		if review:
			for coin in chunk.coins:
				coin.hide()
	for i in 24:
		await physics_frame
	var frame := 0
	var start := Engine.get_physics_frames()
	var fps := roundi(1.0 / runner.get_process_delta_time())
	var folder := OUTPUT + "%s%d_%d/" % [view + ("_beam" if beam else ""), down, fps]
	DirAccess.make_dir_recursive_absolute(folder)
	var log := FileAccess.open(folder + "frames.txt", FileAccess.WRITE)
	var sent := false
	var jumped := false
	while Engine.get_physics_frames() - start < 105:
		var tick := Engine.get_physics_frames() - start - 12
		if tick >= 0 and not jumped:
			runner.command(&"jump")
			jumped = true
		if tick >= down and not sent:
			if beam:
				var obstacle := preload("res://world/obstacles/lane_beam.tscn").instantiate() as StaticBody3D
				obstacle.position.z = runner.position.z - runner.running_speed * .15 - 1.45
				game.add_child(obstacle)
			runner.command(&"slide")
			sent = true
		await physics_frame
		var visual := runner.get_node("Visual")
		if review:
			var target := runner.position + Vector3(0, .92 - runner.position.y * .18, 0)
			camera.look_at_from_position(target + (Vector3(1.9, .03, -.12) if view == "side" else Vector3(0, .25, 2.5)), target)
		await RenderingServer.frame_post_draw
		log.store_line("%d %d %s %s %.3f %.3f" % [frame, tick, visual.motion, visual.playback.get_current_node(),
			visual.playback.get_current_play_position(), runner.position.y])
		if root.get_texture().get_image().save_jpg(folder + "%03d.jpg" % frame, .94) != OK:
			quit(1)
			return
		frame += 1
	quit()
