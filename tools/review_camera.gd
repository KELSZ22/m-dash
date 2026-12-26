## Godot --path . --fixed-fps 60 --script tools/review_camera.gd
## Render current gameplay framing; never writes a player profile.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const FLIP = preload("res://features/parkour/abilities/front_flip.tres")
const SPIN = preload("res://features/parkour/abilities/air_spin.tres")
const BOOST = preload("res://features/parkour/abilities/air_boost.tres")


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _capture(label: String) -> void:
	paused = true
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/camera_review/%s.png" % label)
	paused = false


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://.godot/camera_review")
	for scenario in ["run", "sprint", "left", "right", "jump", "slide", "flip", "spin", "boost"]:
		var game := MAIN.instantiate() as Raid
		root.add_child(game)
		current_scene = game
		var runner := game.runner
		var parkour := game.get_node("Parkour") as ParkourController
		await _frames(8)
		match scenario:
			"run":
				await _capture("run_9_16")
				root.size = Vector2i(360, 800)
				await _frames(1)
				await _capture("run_9_20")
				root.size = Vector2i(360, 640)
			"sprint":
				runner.command(&"move_right")
				runner.forward_scale = 1.7
				await _frames(30)
				await _capture("sprint")
			"left", "right":
				runner.command(&"move_left" if scenario == "left" else &"move_right")
				await _frames(6)
				await _capture(scenario + "_transition")
				await _frames(15)
				await _capture(scenario + "_lane")
			"jump":
				runner.command(&"jump")
				await _frames(12)
				await _capture("jump_rise")
				await _frames(11)
				await _capture("jump_apex")
				await _frames(24)
				await _capture("jump_land")
			"slide":
				runner.command(&"slide")
				await _frames(15)
				await _capture("slide")
				await _frames(35)
				await _capture("slide_recover")
			"flip", "spin", "boost":
				parkour.equip(0, FLIP if scenario == "flip" else SPIN if scenario == "spin" else BOOST)
				runner.command(&"jump")
				await _frames(10 if scenario == "boost" else 3)
				if not parkour.activate(0):
					push_error("Could not start camera review stunt " + scenario)
					quit(1)
					return
				await _frames(10)
				await _capture(scenario + "_start")
				await _frames(8)
				await _capture(scenario + "_middle")
				await _frames(18)
				await _capture(scenario + "_recover")
		game.loadout.path = ""
		game.queue_free()
		await process_frame
	quit()
