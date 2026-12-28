## godot --fixed-fps 60 --script tools/review_speed_vault.gd -- --vault-zones
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const OUTPUT := "res://.godot/speed_vault/"
const Zone = preload("res://world/obstacles/perfect_jump_zone.gd")
const HURDLE := preload("res://world/obstacles/lane_hurdle.tscn")


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	var game := load("res://modes/raid/main.tscn").instantiate() as Raid
	root.add_child(game)
	var runner := game.runner
	var visual := runner.get_node("Visual")
	var camera := game.get_node("FollowCamera") as Camera3D
	for chunk in game.course.chunks:
		chunk.clear_row()
	if "--warning" in OS.get_cmdline_user_args():
		var first := HURDLE.instantiate() as StaticBody3D
		game.add_child(first)
		first.position.z = -3.2
		for tick in 80:
			await physics_frame
	for tick in 60:
		await physics_frame
	var hurdle := HURDLE.instantiate() as StaticBody3D
	game.add_child(hurdle)
	var zone := hurdle.get_node("PerfectJumpZone") as Zone
	zone.set_pace(runner.difficulty_scale)
	hurdle.position.z = runner.position.z - zone.position.z - runner.running_speed * 18.0 / Engine.physics_ticks_per_second
	for tick in 18:
		await physics_frame
	runner.command(&"jump")
	for tick in range(1, 55):
		await physics_frame
		print(tick, " ", runner.position, " ", visual.motion, " ", visual.playback.get_current_play_position(),
			" cam ", camera.position - runner.position, " score ", game.get_node("Parkour").score.points)
		if tick not in [1, 5, 9, 12, 14, 16, 18, 19, 20, 22, 24, 27, 29, 32, 35, 38, 43, 52]:
			continue
		await RenderingServer.frame_post_draw
		paused = true
		var saved := camera.transform
		var fov := camera.fov
		await _save("game", tick)
		game.get_node("Overlay").hide()
		var center := runner.position + Vector3(0, 1.1, -.15)
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 4.5
		camera.look_at_from_position(center + Vector3(5, .55, -1.6), center)
		await _save("side", tick)
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = fov
		camera.transform = saved
		game.get_node("Overlay").show()
		paused = false
	quit()


func _save(view: String, tick: int) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(OUTPUT + "%s_%02d.png" % [view, tick]) != OK:
		quit(1)
