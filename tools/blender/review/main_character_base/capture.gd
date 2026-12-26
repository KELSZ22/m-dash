extends SceneTree
const Raid = preload("res://modes/raid/raid_run.gd")
func _initialize() -> void:
	Raid.save_path = ""
	run.call_deferred()

func run() -> void:
	var game := load("res://modes/raid/main.tscn").instantiate() as Raid
	root.add_child(game)
	current_scene = game
	var camera: Camera3D = game.get_node("FollowCamera")
	for i in 38:
		await physics_frame
		if i == 6:
			camera.set_physics_process(false)
			game.get_node("Overlay").hide()
			game.get_node("Course").hide()
		if i >= 6:
			camera.position = game.runner.position + Vector3(3.0, 0.91, 0.9)
			camera.look_at(game.runner.position + Vector3(0,0.91,0))
			camera.size = 3.3
			camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		if i == 4 or i >= 7:
			await RenderingServer.frame_post_draw
			var img := root.get_texture().get_image()
			if img != null:
				img.save_png("res://tools/blender/review/main_character_base/run_%d.png" % i)
	quit()

