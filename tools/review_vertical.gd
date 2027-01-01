## godot --disable-render-loop --fixed-fps 60 --script tools/review_vertical.gd [-- --record]
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const BLOCK := preload("res://modes/raid/vertical_neighborhood.tscn")
const Course = preload("res://world/vertical/neighborhood.gd")
const Motion = preload("res://features/parkour/ramp/ramp_motion.gd")
const OUT := "res://docs/tondo/vertical/"
const FRAMES := "res://.godot/vertical_review/"
var saved := {}


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	var early := "--early" in OS.get_cmdline_user_args()
	var miss := "--miss" in OS.get_cmdline_user_args()
	var record := "--record" in OS.get_cmdline_user_args()
	var frame := 0
	var game := BLOCK.instantiate() as Raid
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.set_disable_input(true)
	root.add_child(game)
	game.get_node("RunnerInput").process_mode = Node.PROCESS_MODE_DISABLED
	var controller := game.get_node("Parkour") as ParkourController
	controller.set_process_unhandled_input(false)
	var player := game.runner
	var dash := false
	var jumped := false
	var vault := false
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FRAMES))
	for tick in 1200:
		await physics_frame
		if tick == 2:
			RenderingServer.force_draw(false)
		if record and tick % 3 == 0:
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg(FRAMES + "frame_%04d.jpg" % frame, .95)
			frame += 1
		var s := -player.position.z
		if tick % 30 == 0:
			print(tick, " runner ", player.position, " ", game.get_node("FollowCamera").context,
				" catcher ", game.get_node("Catcher").position)
		if early or miss:
			if player.transition:
				if player.transition.phase == Motion.Phase.HANG:
					await _shot("early_hang")
				if player.transition.phase == Motion.Phase.PULL_UP and early and player.transition.progress >= .63:
					await _shot("early_pull")
				if player.transition.phase == Motion.Phase.FALL and player.transition.progress >= .72:
					await _shot("miss_fall")
			if s >= 93:
				await _shot("miss_warning" if miss else "early_sprint")
				quit(0 if saved.size() >= 2 else 1)
				return
		elif s > 30.45:
			await _shot("05_sprint_uphill")
		elif s > 7.6:
			await _shot("05_sprint")
		if not miss and player.approach and not player.transition:
			var left := (player.position.z - player.approach.global_position.z) / player.running_speed
			if left < .78 and not dash:
				dash = controller.activate(1)
			if not early and left < .32 and dash:
				await _shot("06_dash")
			if left < (.39 if early else .14) and not jumped:
				player.command(&"jump")
				jumped = true
		if player.transition and player.transition.phase == Motion.Phase.AIR_ROLL and player.transition.progress > .43:
			await _shot("07_air_roll")
		if s > 113.5 and not vault:
			player.command(&"jump")
			vault = true
		if player.state == Runner.State.STOPPED:
			break
	if record:
		var file := FileAccess.open(FRAMES + "frames.txt", FileAccess.WRITE)
		file.store_string(str(frame))
	_debug(game, game.course as Course)
	await process_frame
	await _shot("09_collision")
	print(root.get_texture().get_size(), " saved ", saved.keys())
	quit(0 if saved.size() == 5 and player.position.z <= -158 else 1)


func _shot(key: String) -> void:
	if saved.has(key):
		return
	saved[key] = true
	await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(OUT + key + ".png")


func _debug(game: Raid, course: Course) -> void:
	game.hide()
	game.get_node("Overlay").hide()
	var debug := Node3D.new()
	root.add_child(debug)
	var camera := Camera3D.new()
	debug.add_child(camera)
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("122137")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("a3bcea")
	camera.look_at_from_position(Vector3(42, 138, 37), Vector3(0, 8, -76), Vector3.UP)
	camera.set_orthogonal(160, .1, 420)
	camera.make_current()
	var light := DirectionalLight3D.new()
	debug.add_child(light)
	light.rotation_degrees = Vector3(-55, 36, 0)
	for body: StaticBody3D in course.district.buildings.values() + course.hazards:
		var hazard := body.is_in_group(&"hazard")
		var shape := body.get_node("Collision" if hazard else "Floor") as CollisionShape3D
		var mesh := BoxMesh.new()
		mesh.size = (shape.shape as BoxShape3D).size
		_marker(debug, shape.global_position, mesh, Color("ff6b45" if hazard else "308da6"))
	for link in course.links:
		var start := link.global_position + Vector3.BACK * 1.2
		var outcome := Motion.Outcome.PERFECT if link.precision else Motion.Outcome.TRANSFER
		var motion := Motion.new(link, outcome, start)
		var point := start
		var step := (start.z - link.recovery.global_position.z) / 17
		for i in 17:
			var vel := motion.velocity(point, step, 1)
			point += Vector3(0, vel.y, vel.x)
			point.x = start.x + link.offset_at(point.z)
			var bead := SphereMesh.new()
			bead.radius = .32
			bead.height = .64
			_marker(debug, point + Vector3.UP * .35, bead, Color("ffbc32" if link.precision else "c2ffeb"))


func _marker(parent: Node3D, point: Vector3, mesh: PrimitiveMesh, color: Color) -> void:
	var node := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material = material
	node.mesh = mesh
	node.position = point
	parent.add_child(node)
