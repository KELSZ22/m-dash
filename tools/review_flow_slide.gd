## godot --fixed-fps 60 --resolution 360x640 --script tools/review_flow_slide.gd -- after
## Repeat with --fixed-fps 30. Input ticks refer to 60 Hz physics.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Session = preload("res://modes/raid/session.tscn")
const Visual = preload("res://features/player/runner_animation.gd")
const Beam = preload("res://world/obstacles/lane_beam.tscn")
const TAKES := ["normal", "side", "front", "rear", "quarter", "maximum", "beam", "repeat"]
const OUTPUT := "res://.godot/slide_flow/"


func _initialize() -> void:
	Raid.save_path = ""
	root.gui_disable_input = true
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var label := args[0].validate_filename() if args else "review"
	await process_frame
	var start := Engine.get_physics_frames()
	await process_frame
	var interval := Engine.get_physics_frames() - start
	if interval not in [1, 2] or Engine.physics_ticks_per_second != 60:
		push_error("Use --fixed-fps 30 or 60 at 60 Hz physics")
		quit(1)
		return
	for take: String in TAKES:
		var path := OUTPUT + "%s_%d_%s/" % [label, 60 / interval, take]
		DirAccess.make_dir_recursive_absolute(path)
		var log := FileAccess.open(path + "frames.csv", FileAccess.WRITE)
		log.store_line("tick,motion,clip_time,metres,speed,camera_y,camera_z,low")
		var game := Session.instantiate() as Raid
		game.preview_distance = 10000.0 if take in ["maximum", "beam", "repeat"] else .01
		game.get_node("Opening").settings_path = ""
		await process_frame
		root.add_child(game)
		current_scene = game
		game.get_node("RunnerInput").set_process_unhandled_input(false)
		var parkour := game.get_node("Parkour") as ParkourController
		parkour.set_process_unhandled_input(false)
		var runner := game.runner
		var visual := runner.get_node("Visual") as Visual
		var camera := game.get_node("FollowCamera") as Camera3D
		var inspection := take in ["side", "rear", "front", "quarter"]
		if inspection:
			var lens := Camera3D.new()
			game.add_child(lens)
			lens.environment = camera.environment
			lens.projection = Camera3D.PROJECTION_ORTHOGONAL
			lens.size = 3.72
			lens.make_current()
			game.get_node("Overlay").hide()
			camera = lens
		# Keep the take clear until the recovery ends. Leave later rows visible.
		for chunk in game.course.chunks:
			if -chunk.position.z + chunk.ROW_OFFSET < 54.0 or inspection:
				chunk.clear_row()
				for coin in chunk.coins:
					coin.hide()
		var down := 16
		var frame := 0
		for tick in (132 if take == "repeat" else 84):
			await physics_frame
			if tick == down or (take == "repeat" and tick == 81):
				if take == "beam":
					var obstacle := Beam.instantiate() as StaticBody3D
					obstacle.position.z = runner.position.z - runner.running_speed * .46
					game.add_child(obstacle)
				runner.command(&"slide")
			if (tick + 1) % interval:
				continue
			await process_frame
			if inspection:
				var aim := runner.position + Vector3.UP * .85
				var offset := Vector3(2.5, .11, 0)
				match take:
					"front": offset = Vector3(0, .24, -2.5)
					"rear": offset = Vector3(0, .25, 2.5)
					"quarter": offset = Vector3(2.4, .35, -1.7)
				camera.look_at_from_position(aim + offset, aim)
			await RenderingServer.frame_post_draw
			log.store_line("%d,%s,%.4f,%.4f,%.3f,%.4f,%.4f,%d" % [tick, visual.motion,
				visual.playback.get_current_play_position(), -runner.position.z, -runner.get_real_velocity().z,
				camera.position.y, camera.position.z - runner.position.z, int(not runner.sliding.disabled)])
			if root.get_texture().get_image().save_png(path + "%03d.png" % frame) != OK:
				quit(1)
				return
			frame += 1
		print(path, " frames ", frame)
		game.free()
	quit()
