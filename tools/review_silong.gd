## Render a playable take and a missed cue with the existing Raid commands.
## godot --disable-render-loop --fixed-fps 60 --script tools/review_silong.gd -- --record
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Block = preload("res://modes/raid/silong.tscn")
const Pursuer = preload("res://features/catcher/catcher.gd")
const Course = preload("res://world/vertical/silong.gd")
const OUT := "res://docs/tondo/silong/"
const FRAMES := "res://.godot/silong_review/"
var seen := {}
var record := false
var preview := false


func _initialize() -> void:
	Raid.save_path = ""
	preview = "--loop" in OS.get_cmdline_user_args()
	record = not preview and "--record" in OS.get_cmdline_user_args()
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.set_disable_input(true)
	if preview:
		root.title = "M-Dash | Silong | Gameplay preview"
		while preview:
			await _take(false)
		return
	for path: String in [OUT, FRAMES]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
	await _take(false)
	await _take(true)
	print(seen)
	quit(int(seen.size() != 12))


func _take(miss: bool) -> void:
	var game := Block.instantiate() as Raid
	root.add_child(game)
	var actor := game.runner
	var npc := game.get_node("Catcher") as Pursuer
	var course := game.course as Course
	var controller := game.get_node("Parkour") as ParkourController
	var view := game.get_node("FollowCamera") as Course.Camera
	var dash := false
	var jump := false
	var vault := false
	var first_slide := false
	var last_slide := false
	var frame := 0
	for tick in 1150:
		await physics_frame
		var s := -actor.position.z
		if tick == 2:
			RenderingServer.force_draw(false)
		if s > 27.4 and not vault:
			vault = true
			actor.command(&"jump")
		if s > 57 and not first_slide:
			first_slide = true
			actor.command(&"slide")
		if s > 162 and not last_slide:
			last_slide = true
			actor.command(&"slide")
		if not miss and actor.approach and not actor.transition:
			var left := (actor.position.z - actor.approach.global_position.z) / actor.running_speed
			if left <= .77 and not dash:
				dash = controller.activate(1)
			if left <= .14 and not jump:
				actor.command(&"jump")
				jump = true
		if miss:
			if npc.warning_active() and npc.movement.clip == &"Climb" and npc.movement.elapsed > .28:
				_shot("11_pursuit")
				var observe := Camera3D.new()

				observe.environment = view.environment
				observe.position = npc.position + Vector3(1.34, 1.82, 4.5)
				observe.look_at_from_position(observe.position, npc.position + Vector3(-1.18, 1, -.75))
				game.add_child(observe)
				observe.make_current()
				observe.reset_physics_interpolation()
				game.get_node("Overlay").hide()
				await physics_frame
				_shot("11_catcher")
				break
			continue
		if record and tick % 3 == 0:
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg(FRAMES + "frame_%04d.jpg" % frame, .96)
			frame += 1
		if preview:
			if actor.state == Runner.State.STOPPED:
				break
			continue
		if s > 1.3:
			_shot("05_market")
		if s > 5.75:
			_shot("05_sprint")
		if s > 10:
			_shot("05_wall")
		if view.context == &"Climb" and actor.transition.progress >= .40:
			_shot("06_climb")
		if view.context == &"Climb" and actor.transition.progress >= .66:
			_shot("06_crest")
		if actor.vault and actor.vault.phase > .45:
			_shot("07_vault")
		if s > 60.4 and actor.state == Runner.State.SLIDING:
			_shot("08_slide")
		if view.context == &"BuildingDash" and s > 75.5:
			_shot("09_dash")
		if view.context == &"AirRoll" and actor.transition.progress >= .46:
			_shot("10_transition")
		if actor.state == Runner.State.STOPPED:
			break
	if not miss and not preview:
		if record:
			var file := FileAccess.open(FRAMES + "frames.txt", FileAccess.WRITE)
			file.store_string(str(frame))
			file.close()
		await _debug(game, course, view)
	game.free()
	await process_frame


func _shot(key: String) -> void:
	if seen.has(key):
		return
	if key in ["11_catcher", "13_collision"]:
		RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	var image := root.get_texture().get_image()
	if image.save_png(OUT + key + ".png") == OK:
		seen[key] = true


func _debug(game: Raid, course: Course, view: Camera3D) -> void:
	game.get_node("Overlay").hide()
	game.runner.hide()
	game.get_node("Catcher").hide()
	course.district.hide()
	for hazard in course.hazards:
		hazard.hide()
	for child in course.get_children():
		if child is Area3D:
			child.hide()
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 162
	camera.environment = view.environment.duplicate()
	camera.environment.fog_enabled = false
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("151e33")
	camera.position = Vector3(36, 143, 85)
	camera.look_at_from_position(camera.position, Vector3(0, 5, -83))
	game.add_child(camera)
	camera.make_current()
	camera.reset_physics_interpolation()
	for shape: Node in course.find_children("*", "CollisionShape3D", true, false):
		var solid := shape as CollisionShape3D
		if not solid.shape is BoxShape3D or solid.disabled or not solid.get_parent() is StaticBody3D:
			continue
		var box := solid.shape as BoxShape3D
		var color := Color("52add3") if solid.name == "Floor" else Color("fc6240")
		_box(game, solid.global_position, box.size, color)
	for link in course.links:
		var color := Color("ffd348") if link.climb else Color("b57ffd")
		var width := 6.1
		_box(game, link.global_position + Vector3.UP * .25, Vector3(width, .5, .33), color)
		_box(game, link.ledge.global_position + Vector3.UP * .25, Vector3(width, .5, .33), Color("63ffae"))
	await physics_frame
	_shot("13_collision")


func _box(game: Raid, center: Vector3, size: Vector3, color: Color) -> void:
	var draw := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material = mat
	draw.mesh = mesh
	draw.position = center
	game.add_child(draw)
