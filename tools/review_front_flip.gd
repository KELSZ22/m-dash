## Run Godot --path . --fixed-fps 60 --script tools/review_front_flip.gd
## Captures the actual controller-driven stunt without writing a player save.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const FLIP = preload("res://features/parkour/abilities/front_flip.tres")


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	var game := load("res://modes/raid/main.tscn").instantiate() as Raid
	root.add_child(game)
	current_scene = game
	var runner := game.runner
	runner.collision_mask = 1
	var controller := game.get_node("Parkour") as ParkourController
	controller.equip(0, FLIP)
	var camera := game.get_node("FollowCamera") as Camera3D
	DirAccess.make_dir_recursive_absolute("res://.godot/front_flip_review")
	for frame in 70:
		if frame == 8:
			runner.command(&"jump")
		if frame == 11:
			if not controller.activate(0):
				push_error("Could not activate Front Flip for review")
				quit(1)
				return
		await physics_frame
		if frame in [7, 12, 17, 23, 28, 33, 39, 45, 51, 65]:
			paused = true
			var saved_camera := camera.transform
			camera.set_physics_process(false)
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/front_flip_review/rear_%02d.png" % frame)
			camera.projection = Camera3D.PROJECTION_ORTHOGONAL
			camera.size = 3.8
			camera.position = runner.position + Vector3(3.5, 1.15, .5)
			camera.look_at(runner.position + Vector3(0, .85, 0))
			game.get_node("Course").hide()
			game.get_node("Overlay").hide()
			await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/front_flip_review/side_%02d.png" % frame)
			game.get_node("Course").show()
			game.get_node("Overlay").show()
			camera.projection = Camera3D.PROJECTION_PERSPECTIVE
			camera.transform = saved_camera
			camera.set_physics_process(true)
			paused = false
	game.loadout.path = ""
	quit()
