## Render actual gameplay and side-view animation samples without modifying assets.
## Godot --path . --script tools/review_runner_motion.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")

func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	var game := load("res://modes/raid/main.tscn").instantiate() as Raid
	root.add_child(game)
	current_scene = game
	await physics_frame
	var runner := game.runner
	runner.set_physics_process(false)
	game.set_physics_process(false)
	var visual: Node3D = runner.get_node("Visual")
	visual.set_physics_process(false)
	visual.tree.active = false
	visual.animator.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	game.get_node("FollowCamera").set_physics_process(false)
	game.get_node("Overlay").hide()
	game.get_node("Course").hide()
	var camera := game.get_node("FollowCamera") as Camera3D
	DirAccess.make_dir_recursive_absolute("res://.godot/animation_review")
	for clip in ["Run", "SlideEnter", "SlideLoop", "SlideExit", "Jump", "Land"]:
		for phase in [0.0, .25, .5, .75]:
			visual.animator.play("athletic/" + clip)
			visual.animator.seek(phase * visual.motion_library.get_animation(clip).length, true)
			for view in ["rear", "side"]:
				if view == "rear":
					camera.projection = Camera3D.PROJECTION_PERSPECTIVE
					camera.position = runner.position + Vector3(0, 3.8, 6.2)
					camera.rotation_degrees = Vector3(-16, 0, 0)
				else:
					camera.projection = Camera3D.PROJECTION_ORTHOGONAL
					camera.size = 3.8
					camera.position = runner.position + Vector3(3.0, 1.1, .7)
					camera.look_at(runner.position + Vector3(0, .8, 0))
				await process_frame
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("res://.godot/animation_review/%s_%s_%02d.png" % [clip, view, int(phase * 100)])
	# Exercise real controller-driven transitions with the portrait gameplay camera.
	visual.animator.stop()
	visual.tree.active = true
	visual.playback.start(&"Run")
	visual.set_physics_process(true)
	runner.collision_mask = 1
	runner.set_physics_process(true)
	game.set_physics_process(true)
	game.get_node("Course").show()
	game.get_node("FollowCamera").set_physics_process(true)
	game.get_node("Overlay").show()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.rotation_degrees = Vector3(-16, 0, 0)
	camera.position = runner.position + Vector3(0, 3.8, 6.2)
	for frame in 140:
		if frame == 16:
			runner.command(&"slide")
		if frame == 30:
			runner.command(&"move_right")
		if frame == 85:
			runner.command(&"jump")
		await physics_frame
		if frame in [10, 18, 22, 30, 50, 64, 70, 78, 90, 115, 135]:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://.godot/animation_review/live_%03d_%s.png" % [frame, visual.motion])
	game.loadout.path = ""
	quit()
