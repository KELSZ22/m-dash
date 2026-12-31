extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const Follow = preload("res://features/camera/follow_camera.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const FLIP = preload("res://features/parkour/abilities/front_flip.tres")
const SPIN = preload("res://features/parkour/abilities/air_spin.tres")
const BOOST = preload("res://features/parkour/abilities/air_boost.tres")
const BEAM = preload("res://world/obstacles/beam.tscn")
var failed: bool = false
var game: Raid
var camera: Follow
var visual: Visual
var sampling: bool = true
var tick: int = 0
var label: String = "run"
var test_floor: StaticBody3D
var previous_fov: float
var run_height := Vector2(INF, -INF)


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _check(valid: bool, message: String) -> void:
	if not valid:
		failed = true
		push_error(message)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		_check(absf(camera.fov - previous_fov) < (.75 if label == "Phantom Dash" else .3), "FOV changes gradually in " + label)
		previous_fov = camera.fov
		tick += 1
		if sampling and tick % 4 == 0:
			_check_framing()
		_check(absf(camera.rotation_degrees.z) <= .75 and absf(camera.rotation.y) < .00001,
			"Stable horizon in " + label)
		_check(camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "Perspective projection")


func _pose(skeleton: Skeleton3D, index: int) -> Transform3D:
	var pose := skeleton.get_bone_pose(index)
	var parent := skeleton.get_bone_parent(index)
	while parent >= 0:
		pose = skeleton.get_bone_pose(parent) * pose
		parent = skeleton.get_bone_parent(parent)
	return pose


func _check_silhouette() -> void:
	var skeleton := visual.body.get_node(visual.body.skeleton) as Skeleton3D
	var matrices: Array[Transform3D] = []
	var skin := visual.body.skin
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if not skin.get_bind_name(bind).is_empty():
			bone = skeleton.find_bone(skin.get_bind_name(bind))
		matrices.append(skeleton.global_transform * _pose(skeleton, bone) * skin.get_bind_pose(bind))
	var minimum := Vector2(INF, INF)
	var maximum := Vector2(-INF, -INF)
	var size := camera.get_viewport().get_visible_rect().size
	for surface in visual.body.mesh.get_surface_count():
		var arrays := visual.body.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var influences := bones.size() / vertices.size()
		for vertex in vertices.size():
			var position := Vector3.ZERO
			for influence in influences:
				var slot := vertex * influences + influence
				position += (matrices[bones[slot]] * vertices[vertex]) * weights[slot]
			_check(not camera.is_position_behind(position), "Character behind camera")
			var screen := camera.unproject_position(position) / size
			minimum = minimum.min(screen)
			maximum = maximum.max(screen)
	_check(minimum.x >= .02 and maximum.x <= .98 and minimum.y >= .03 and maximum.y <= .82,
		"Full body / HUD clearance %s %s: %s to %s" % [size, label, minimum, maximum])
	if label == "run" and visual.motion == &"Run":
		var height := maximum.y - minimum.y
		run_height.x = minf(run_height.x, height)
		run_height.y = maxf(run_height.y, height)



func _check_framing() -> void:
	_check_silhouette()
	var size := camera.get_viewport().get_visible_rect().size
	# Check all three upcoming lane centers, including on the tallest portrait.
	for lane in [-1, 0, 1]:
		var ahead := Vector3(lane * game.runner.lane_width, .7, game.runner.position.z - 12.0)
		var screen := camera.unproject_position(ahead) / size
		_check(screen.x > .02 and screen.x < .98 and screen.y > .1 and screen.y < .8,
			"Upcoming lane visibility " + label)


func _floor() -> void:
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(30, .5, 2000)
	collision.shape = shape
	floor_body.add_child(collision)
	floor_body.position = Vector3(0, -.25, -900)
	game.add_child(floor_body)
	test_floor = floor_body


func _run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	game = MAIN.instantiate() as Raid
	root.add_child(game)
	current_scene = game
	game.set_physics_process(false)
	game.course.queue_free()
	_floor()
	camera = game.get_node("FollowCamera")
	previous_fov = camera.fov
	visual = game.runner.get_node("Visual")
	var player := game.runner
	var parkour: ParkourController = game.get_node("Parkour")
	for aspect in [Vector2i(720, 1280), Vector2i(720, 1440), Vector2i(720, 1600)]:
		root.size = aspect
		label = "run"
		await _frames(12)
		_check(absf(camera.position.z - player.position.z - camera.profile.camera_distance) < .03,
			"Forward following keeps configured distance")
		label = "left lane"
		player.command(&"move_left")
		await _frames(20)
		label = "across lanes"
		player.command(&"move_right")
		player.command(&"move_right")
		await _frames(30)
		label = "sprint"
		player.forward_scale = 1.7
		var old_fov := camera.fov
		await _frames(50)
		_check(camera.fov > old_fov + 2.0 and camera.fov <= camera.profile.base_fov + camera.profile.speed_fov_increase,
			"Subtle speed FOV")
		player.forward_scale = 1.0
		label = "jump"
		player.command(&"jump")
		await _frames(55)
		label = "slide"
		player.command(&"slide")
		await _frames(64)
		label = "front flip"
		parkour.cooldowns.fill(0.0)
		parkour.energy = 100.0
		_check(parkour.equip(0, FLIP), "Equip flip for camera test")
		player.command(&"jump")
		await _frames(3)
		_check(parkour.activate(0), "Start flip for camera test")
		await _frames(55)
		label = "air spin"
		parkour.cooldowns.fill(0.0)
		parkour.energy = 100.0
		_check(parkour.equip(0, SPIN), "Equip spin for camera test")
		player.command(&"jump")
		await _frames(3)
		_check(parkour.activate(0), "Start spin for camera test")
		await _frames(55)
		label = "boosted jump"
		parkour.cooldowns.fill(0.0)
		parkour.energy = 100.0
		_check(parkour.equip(0, BOOST), "Equip boost for camera test")
		player.command(&"jump")
		await _frames(10)
		_check(parkour.activate(0), "Start boost for camera test")
		await _frames(75)
		label = "Phantom Dash"
		player.difficulty_scale = game.difficulty.config.maximum_speed / player.movement.speed
		await _frames(80)
		var cruise := camera.fov
		parkour.cooldowns.fill(0.0)
		parkour.energy = 100
		_check(parkour.activate(1), "Dash at speed cap")
		await _frames(14)
		player.command(&"move_left")
		await _frames(14)
		_check(camera.fov > cruise + 5 and camera.fov < cruise + 10, "Additional Dash field of view")
		_check(camera.position.z - player.position.z > camera.profile.camera_distance + .15
			and camera.position.y < camera.profile.camera_height + camera.profile.fast_height - .06,
			"Lower, wider chase at peak speed")
		player.command(&"move_right")
		await _frames(50)
		_check(absf(camera.fov - cruise) < .15, "Return to normal speed lens")
		player.difficulty_scale = 1.0
		await _frames(90)
		print("Framing checks completed at ", aspect)
	print("Sampled running height as a fraction of the viewport: ", run_height)
	_check(run_height.x > .32 and run_height.y < .46, "Close portrait framing")
	label = "steady chase"
	player.command(&"move_left")
	for scale: float in [1.0, game.difficulty.config.maximum_speed / player.movement.speed]:
		player.difficulty_scale = scale
		await _frames(90)
		var low := Vector3(INF, INF, INF)
		var high := -low
		for frame in 60:
			await _frames(1)
			var sample := Vector3(camera.position.x, camera.position.y, camera.rotation_degrees.z)
			low = low.min(sample)
			high = high.max(sample)
		print("Camera peak-to-peak at ", player.running_speed, " m/s (x, y, roll degrees): ", high - low)
		var excursion := high - low
		_check(excursion.x > .008 and excursion.x <= 2.0 * camera.profile.stride_sway
			and excursion.y > .001 and excursion.y <= 2.0 * camera.profile.stride_bob
			and is_zero_approx(excursion.z), "Subtle stride translation with a level horizon")
	player.difficulty_scale = 1.0
	await _frames(90)
	var still := Vector3(player.position.x, camera.profile.camera_height, player.position.z + camera.profile.camera_distance)
	camera.reduced_motion = true
	await _frames(2)
	_check(absf(camera.position.y - still.y) < .001 and absf(camera.position.x - still.x) < .001
		and is_zero_approx(camera.rotation.z), "Reduced motion disables stride offsets")
	camera.reduced_motion = false
	await _frames(5)
	# Verify origin rebasing without changing the camera/target relative shot.
	label = "rebase"
	var before := camera.global_position - player.global_position
	player.position.z += 1000.0
	camera.position.z += 1000.0
	test_floor.position.z += 1000.0
	await _frames(2)
	_check((camera.global_position - player.global_position).distance_to(before) < .03,
		"Rebase does not snap the follow anchor")
	paused = true
	var transform := camera.transform
	var frozen_fov := camera.fov
	await _frames(4)
	_check(camera.transform == transform and camera.fov == frozen_fov, "Pause freezes camera")
	paused = false
	await _collision_checks()
	game.loadout.path = ""
	print("Camera tests failed" if failed else "Camera tests passed")
	quit(1 if failed else 0)


func _camera_clear() -> bool:
	var sphere := SphereShape3D.new()
	sphere.radius = camera.collision_radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, camera.global_position)
	query.collision_mask = camera.camera_collision_mask | game.runner.collision_layer
	return game.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _collision_checks() -> void:
	label = "camera wall"
	var wall := StaticBody3D.new()
	wall.collision_layer = 2
	var shape := BoxShape3D.new()
	shape.size = Vector3(8, 4, .5)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	wall.add_child(collision)
	wall.position = game.runner.position + Vector3(0, 2, camera.profile.camera_distance)
	game.add_child(wall)
	await _frames(2)
	_check(camera._arm_fraction < .97 and _camera_clear(), "Camera sphere retracts before a wall")
	wall.queue_free()
	var previous := camera._arm_fraction
	await _frames(1)
	_check(camera._arm_fraction < .999, "Collision release does not pop to full distance")
	await _frames(50)
	_check(camera._arm_fraction > previous and camera._arm_fraction > .99, "Smooth arm recovery")
	label = "under beam"
	var beam := BEAM.instantiate() as StaticBody3D
	beam.position = game.runner.position + Vector3(0, 0, -4)
	game.add_child(beam)
	game.runner.command(&"slide")
	var max_step := 0.0
	var before := camera.position.y
	for frame in 75:
		await _frames(1)
		max_step = maxf(max_step, absf(camera.position.y - before))
		before = camera.position.y
		_check(_camera_clear(), "Camera stays outside beam and player")
	_check(game.runner.state != game.runner.State.STOPPED, "Slide passes beam in camera test")
	print("Beam maximum vertical camera step: ", max_step)
	_check(max_step < .22, "Beam clearance adjustment stays smooth")
	beam.queue_free()
	await _frames(30)
	label = "stopped"
	game.runner.stop()
	await _frames(12)
	var frozen_position := camera.position
	await _frames(12)
	_check(camera.position.distance_to(frozen_position) < .04, "Camera settles after game over")
