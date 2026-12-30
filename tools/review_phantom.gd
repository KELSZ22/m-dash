## godot --fixed-fps 60 --resolution 360x640 --script tools/review_phantom.gd -- after
## Repeat at 30 FPS. Physics stays at the project's 60 Hz in both captures.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Session = preload("res://modes/raid/session.tscn")
const Visual = preload("res://features/player/runner_animation.gd")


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
	var ticks := Engine.get_physics_frames() - start
	var fps := roundi(60.0 / ticks) if ticks else 0
	if fps not in [30, 60]:
		push_error("Pass --fixed-fps 30 or --fixed-fps 60")
		quit(1)
		return
	for extreme in [false, true]:
		var path := "res://.godot/phantom/%s_%d_%s/" % [label, fps, "cut" if extreme else "run"]
		DirAccess.make_dir_recursive_absolute(path)
		var log := FileAccess.open(path + "samples.csv", FileAccess.WRITE)
		log.store_line("frame,tick,phase,x,metres,speed,fov,height,distance,cycle")
		var game := Session.instantiate() as Raid
		game.preview_distance = 10000.0 if extreme else .01
		game.get_node("Opening").settings_path = ""
		await process_frame
		root.add_child(game)
		current_scene = game
		game.get_node("RunnerInput").set_process_unhandled_input(false)
		game.get_node("Parkour").set_process_unhandled_input(false)
		var runner := game.runner
		var visual := runner.get_node("Visual") as Visual
		var camera := game.get_node("FollowCamera") as Camera3D
		var frame := 0
		var interval := int(60.0 / fps)
		for tick in (100 if extreme else 120):
			await physics_frame
			if tick == (16 if extreme else 40):
				if not game.get_node("Parkour").activate(1):
					push_error("Dash unavailable")
					quit(1)
					return
			if extreme and tick == 30:
				runner.command(&"move_right")
			if extreme and tick == 54:
				runner.command(&"move_left")
			if (tick + 1) % interval != 0:
				continue
			await RenderingServer.frame_post_draw
			var cycle := visual.playback.get_current_play_position() / visual.playback.get_current_length()
			log.store_line("%d,%d,%s,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f,%.3f" % [
				frame, tick, visual.motion, runner.position.x, -runner.position.z, -runner.get_real_velocity().z,
				camera.fov, camera.position.y, camera.position.z - runner.position.z, cycle])
			if root.get_texture().get_image().save_png(path + "%03d.png" % frame) != OK:
				quit(1)
				return
			frame += 1
		print(path, " frames ", frame)
		game.free()
	quit()
