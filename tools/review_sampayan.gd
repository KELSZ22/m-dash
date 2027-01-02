## godot --audio-driver Dummy --disable-render-loop --fixed-fps 60 --script tools/review_sampayan.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Scene = preload("res://modes/raid/sampayan.tscn")
const OUT := "res://docs/tondo/sampayan/"
var seen := {}
var failed := false


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.set_disable_input(true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var game := Scene.instantiate() as Raid
	root.add_child(game)
	var player := game.runner
	var skills := game.get_node("Parkour") as ParkourController
	var vault := false
	var slide := false
	var dash := false
	var jump := false
	var barrier := false
	for tick in 1550:
		await physics_frame
		var s := -player.position.z
		if player.state == Runner.State.STOPPED:
			break
		if tick == 2:
			RenderingServer.force_draw(false)
		if tick == 4:
			_snap("portrait")
		if s >= 13:
			_snap("terrace")
		if s >= 66:
			_snap("step")
		if s >= 106:
			_snap("shutter")
		if s >= 223:
			_snap("courtyard")
		if s >= 34 - .32 * player.running_speed and not vault:
			vault = true
			player.command(&"jump")
		if s >= 121 - .29 * player.running_speed and not slide:
			slide = true
			player.command(&"slide")
		if player.approach and not player.transition:
			var left := (player.position.z - player.approach.global_position.z) / player.running_speed
			if left <= .76 and not dash:
				dash = skills.activate(1)
			if left <= .14 and not jump:
				jump = true
				player.command(&"jump")
		if s >= 238 - .34 * player.running_speed and not barrier:
			barrier = true
			player.command(&"jump")
		if player.transition and player.transition.phase == Runner.RampMotion.Phase.AIR_ROLL:
			_snap("crossing")
	print("Travel ", -player.position.z, " penalties ", game.get_node("Catcher").failures)
	failed = failed or player.position.z > -280 or game.get_node("Catcher").failures != 0
	await _observe(game)
	quit(int(failed or seen.size() < 8))


func _observe(game: Raid) -> void:
	game.get_node("Overlay").hide()
	var camera := Camera3D.new()
	game.add_child(camera)
	camera.environment = game.get_node("FollowCamera").environment.duplicate()
	camera.environment.fog_depth_begin = 64
	camera.environment.fog_depth_end = 118
	camera.fov = 53
	camera.make_current()
	root.content_scale_size = Vector2i(1920, 1200)
	root.size = Vector2i(960, 600)
	await process_frame
	for shot: Array in [
		["aerial", Vector3(14, 28, -2), Vector3(0, 5, -21)],
		["street", Vector3(5.98, 2.05, -12), Vector3(7.45, 4.08, -24)],
	]:
		camera.look_at_from_position(shot[1], shot[2])
		camera.reset_physics_interpolation()
		await physics_frame
		RenderingServer.force_draw(false)
		_snap(shot[0])


func _snap(label: String) -> void:
	if seen.has(label):
		return
	seen[label] = true
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	print(label, " ", image.get_size(), " calls ", RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " triangles ",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if image.save_png(OUT + label + ".png") != OK:
		failed = true
