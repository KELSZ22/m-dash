## godot --fixed-fps 60 --script tools/review_joints.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const OUTPUT := "res://.godot/articulation/"
const HURDLE = preload("res://world/obstacles/lane_hurdle.tscn")
var camera: Camera3D
var skeleton: Skeleton3D


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(OUTPUT)
	root.size = Vector2i(640, 640)
	var game := load("res://modes/raid/main.tscn").instantiate() as Raid
	root.add_child(game)
	var runner := game.runner
	skeleton = runner.get_node("Visual/Model/Athlete/Skeleton3D")
	camera = Camera3D.new()
	camera.environment = game.get_node("FollowCamera").environment
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	game.add_child(camera)
	camera.make_current()
	game.get_node("Overlay").hide()
	game.get_node("Parkour").speed_vault.effect_intensity = 0.0
	for chunk in game.course.chunks:
		chunk.clear_row()
	for tick in 60:
		await physics_frame
	await _review("run", true)
	var hurdle := HURDLE.instantiate() as StaticBody3D
	game.add_child(hurdle)
	hurdle.position.z = runner.position.z - 3.2
	runner.command(&"jump")
	for i in range(1, 45):
		await physics_frame
		if i in [11, 16, 18, 19, 20, 22, 24, 28]:
			await _review("vault_%02d" % i, i == 19)
	runner.command(&"slide")
	for i in 24:
		await physics_frame
	await _review("slide", true)
	quit()


func _review(label: String, detail: bool) -> void:
	await RenderingServer.frame_post_draw
	paused = true
	var hand := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"Hand.R"))
	var center := hand * Vector3(0, .045, 0)
	await _save(label, center, Vector3(1, .38, -.54), .39)
	if detail:
		await _save(label + "_front", center, Vector3(.21, .48, -1), .39)
		var hips := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"Pelvis"))
		await _save(label + "_body", hips.origin, Vector3(1, .12, -.38), 2.12)
	paused = false


func _save(label: String, target: Vector3, direction: Vector3, size: float) -> void:
	camera.size = size
	camera.look_at_from_position(target + direction.normalized() * 1.6, target)
	await process_frame
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(OUTPUT + label + ".png") != OK:
		quit(1)
