## godot --disable-vsync --fixed-fps 30 --script tools/review_raid_session.gd
## Capture the real session at 30 fps without reading or writing a player profile.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const SESSION = preload("res://modes/raid/session.tscn")
const OUTPUT := "res://.godot/raid_review/"


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	root.set_disable_input(true)
	root.size = Vector2i(450, 800)
	await RenderingServer.frame_post_draw
	await _sequence("opening", 250)
	await _sequence("pursuit", 470)
	root.size = Vector2i(360, 800)
	await RenderingServer.frame_post_draw
	await _sequence("tall", 154)
	quit()


func _sequence(label: String, frames: int) -> void:
	var dir := OUTPUT + label + "/"
	DirAccess.make_dir_recursive_absolute(dir)
	var game := SESSION.instantiate() as Raid
	game.get_node("Opening").settings_path = ""
	root.add_child(game)
	current_scene = game
	var camera := game.get_node("FollowCamera") as Camera3D
	var runner := game.runner
	var catcher := game.get_node("Catcher")
	var visual := runner.get_node("Visual")
	for i in frames:
		await process_frame
		if label == "opening":
			match i:
				104: runner.command(&"move_left")
				130: runner.command(&"jump")
				163: runner.command(&"slide")
				203: game.get_node("Parkour").activate(1)
		elif label == "tall" and i == 113:
			game.get_node("Parkour").activate(1)
		if i % 5 == 0:
			print(label, " ", i, " ", visual.motion, " ", runner.position, " FOV ", camera.fov,
				" state ", catcher.state, " recovery ", catcher.recovery_progress)
		await RenderingServer.frame_post_draw
		var frame := root.get_texture().get_image()
		if frame.save_png(dir + "%03d.png" % i) != OK:
			push_error("Could not write camera capture")
			quit(1)
			return
	game.free()
	await process_frame
