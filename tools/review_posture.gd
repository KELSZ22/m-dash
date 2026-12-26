## Run with --fixed-fps 64 --script tools/review_posture.gd -- v3
extends SceneTree

const Visual = preload("res://features/player/runner_animation.gd")
const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const OUTPUT := "res://.godot/posture/"


func _initialize() -> void:
	# At 10 m/s the five-metre cycle occupies exactly 32 capture ticks.
	Engine.physics_ticks_per_second = 64
	Raid.save_path = ""
	_capture.call_deferred()


func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var label := "v3" if OS.get_cmdline_user_args().is_empty() else OS.get_cmdline_user_args()[0]
	for view in ["side", "front", "rear", "gameplay"]:
		var game := MAIN.instantiate() as Raid
		root.add_child(game)
		current_scene = game
		var camera := game.get_node("FollowCamera") as Camera3D
		var size := Vector2i(270, 480) if view == "gameplay" else Vector2i(270, 320)
		root.size = size
		if view != "gameplay":
			game.get_node("Overlay").hide()
			camera.set_physics_process(false)
			camera.set_orthogonal(2.12, .05, 5.0)
		var sheet := Image.create_empty(size.x * 8, size.y * 4, false, Image.FORMAT_RGB8)
		var visual := game.runner.get_node("Visual") as Visual
		var captured := 0
		for i in 68:
			await process_frame
			if view != "gameplay":
				var center := game.runner.global_position + Vector3.UP * .93
				var axis := Vector3.RIGHT if view == "side" else (Vector3.FORWARD if view == "front" else Vector3.BACK)
				camera.global_position = center + axis * 3.0
				camera.look_at(center)
			await RenderingServer.frame_post_draw
			var index := roundi(visual.playback.get_current_play_position() * 30.0) % 32
			if i < 4 or (captured == 0 and index != 0):
				continue
			if captured != index:
				push_error("Capture requires --fixed-fps 64")
				quit(1)
				return
			var frame := root.get_texture().get_image()
			frame.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(frame, Rect2i(Vector2i.ZERO, size), Vector2i(index % 8, floori(index / 8.0)) * size)
			captured += 1
			if captured == 32:
				break
		if captured != 32:
			push_error("Incomplete run cycle")
			quit(1)
			return
		sheet.save_jpg(OUTPUT + label + "_" + view + ".jpg", .96)
		game.loadout.path = ""
		game.free()
	quit()
