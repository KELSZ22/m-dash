## godot --fixed-fps 60 --script tools/review_recovery.gd
## Records the real chase camera and a side view for every recovery category.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const OUTPUT := "res://.godot/recovery/frames/"
const W := "res://world/obstacles/wall.tscn"
const H := "res://world/obstacles/lane_hurdle.tscn"
const B := "res://world/obstacles/lane_beam.tscn"
## Obstacles as scene, lane and distance ahead, then an optional timed command.
const SCENES := {
	"crouch": [[[B, 0, 5.0]], 0, &""],
	"climb": [[[H, 0, 5.0]], 0, &""],
	"redirect_left": [[[W, 0, 5.0], [H, 1, 5.0]], 0, &""],
	"redirect_right": [[[W, 0, 5.0], [H, -1, 5.0]], 0, &""],
	"blocked": [[[W, 0, 5.0], [W, -1, 5.0], [W, 1, 5.0]], 0, &""],
	"side": [[[W, 1, 3.4]], 8, &"move_right"],
	"side_post": [[["res://world/obstacles/side_post.tscn", .2, 5.0]], 0, &""],
	"minor": [[["res://world/obstacles/debris.tscn", 0, 5.0]], 0, &""],
	"airborne_wall": [[[W, 0, 5.6]], 12, &"jump"],
	"capture": [[[H, 0, 4.0], [B, 0, 7.6]], 0, &""],
}


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _save(name: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(OUTPUT + name) != OK:
		quit(1)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var only := OS.get_cmdline_user_args()
	for label: String in SCENES:
		if not only.is_empty() and not label in only:
			continue
		var setup: Array = SCENES[label]
		var game := load("res://modes/raid/main.tscn").instantiate() as Raid
		root.add_child(game)
		current_scene = game
		var runner := game.runner
		var camera := game.get_node("FollowCamera") as Camera3D
		for chunk in game.course.chunks:
			chunk.clear_row()
		for tick in 6:
			await physics_frame
		for item: Array in setup[0]:
			var body := (load(item[0]) as PackedScene).instantiate() as Node3D
			game.add_child(body)
			body.position = Vector3(item[1] * 2.5, 0, runner.position.z - item[2])
		for tick in 140:
			await physics_frame
			if setup[2] != &"" and tick == setup[1]:
				runner.command(setup[2])
			if tick < 18 or tick % 2 == 1:
				continue
			await RenderingServer.frame_post_draw
			paused = true
			var saved := camera.transform
			var fov := camera.fov
			await _save("%s_game_%03d.png" % [label, tick])
			game.get_node("Overlay").hide()
			var center := runner.position + Vector3(0, .9, -.3)
			camera.projection = Camera3D.PROJECTION_ORTHOGONAL
			camera.size = 5.0
			# Redirects read best from the front quarter, the rest in profile.
			var direction := Vector3(.55, .35, -1) if label.begins_with("redirect") else Vector3.RIGHT
			camera.look_at_from_position(center + direction.normalized() * 5.0, center)
			await _save("%s_side_%03d.png" % [label, tick])
			camera.projection = Camera3D.PROJECTION_PERSPECTIVE
			camera.fov = fov
			camera.transform = saved
			game.get_node("Overlay").show()
			paused = false
		game.free()
		await process_frame
	quit()
