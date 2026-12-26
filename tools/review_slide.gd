## godot --fixed-fps 60 --script tools/review_slide.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const OUTPUT := "res://.godot/slide/frames/"
const VIEWS := {"side": Vector3.RIGHT, "rear": Vector3.BACK, "front": Vector3.FORWARD}
var camera: Camera3D
var skeleton: Skeleton3D
var overlay := Node2D.new()
var show_bones := false


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _guides() -> void:
	var ground := camera.unproject_position(skeleton.global_position)
	overlay.draw_line(Vector2(0, ground.y), Vector2(root.get_visible_rect().size.x, ground.y), Color("c4e1ea"), 1.5)
	if not show_bones:
		return
	for i in skeleton.get_bone_count():
		var parent := skeleton.get_bone_parent(i)
		if parent <= 0:
			continue
		var a := camera.unproject_position(skeleton.to_global(skeleton.get_bone_global_pose(parent).origin))
		var b := camera.unproject_position(skeleton.to_global(skeleton.get_bone_global_pose(i).origin))
		var color := Color("ffbb55") if skeleton.get_bone_name(i).ends_with(".R") else Color.WHITE
		overlay.draw_line(a, b, Color("132537"), 5, true)
		overlay.draw_line(a, b, color, 2, true)
		overlay.draw_circle(b, 3, color)


func _capture(view: String, frame: int) -> void:
	overlay.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if view != "gameplay":
		image = image.get_region(Rect2i(0, (image.get_height() - image.get_width()) / 2,
			image.get_width(), image.get_width()))
	if image.save_png(OUTPUT + "%s_%02d.png" % [view, frame]) != OK:
		quit(1)


func _run() -> void:
	var game := load("res://modes/raid/main.tscn").instantiate() as Raid
	root.add_child(game)
	current_scene = game
	var runner := game.runner
	camera = game.get_node("FollowCamera")
	skeleton = runner.get_node("Visual/Model/Athlete/Skeleton3D")
	root.add_child(overlay)
	overlay.draw.connect(_guides)
	overlay.hide()
	var beam := load("res://world/obstacles/beam.tscn").instantiate() as Node3D
	game.course.add_child(beam)
	beam.position = runner.position + Vector3.FORWARD * 7.5
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	for tick in 86:
		await physics_frame
		if tick == 1:
			runner.command(&"move_right")
		if tick == 12:
			runner.command(&"slide")
		if tick % 2 == 0:
			continue
		await RenderingServer.frame_post_draw
		paused = true
		var frame := tick / 2
		var saved := camera.transform
		await _capture("gameplay", frame)
		for path in ["Course", "Overlay", "Catcher"]:
			game.get_node(path).hide()
		overlay.show()
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera.size = 3.78
		var center := runner.position + Vector3.UP * .86
		for view in VIEWS:
			var direction: Vector3 = VIEWS[view]
			camera.look_at_from_position(center + direction * 4.0, center)
			await _capture(view, frame)
			if view == "side":
				show_bones = true
				await _capture("skeleton", frame)
				show_bones = false
		overlay.hide()
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.transform = saved
		for path in ["Course", "Overlay", "Catcher"]:
			game.get_node(path).show()
		paused = false
	quit()
