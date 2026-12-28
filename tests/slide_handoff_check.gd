## godot --headless --fixed-fps 60 --path . --script tests/slide_handoff_check.gd
## Add -- --hz30 to sample 30 Hz physics.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const HURDLE = preload("res://world/obstacles/lane_hurdle.tscn")
const BEAM = preload("res://world/obstacles/lane_beam.tscn")
const Player = preload("res://features/player/runner.gd")
const Visual = preload("res://features/player/runner_animation.gd")

var failed := false
var game: Raid
var runner: Player
var visual: Visual
var awards := 0


func _initialize() -> void:
	Raid.save_path = ""
	if "--hz30" in OS.get_cmdline_user_args():
		Engine.physics_ticks_per_second = 30
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func _frames(count: int) -> void:
	for tick in count:
		await physics_frame


func _dt() -> float:
	return 1.0 / float(Engine.physics_ticks_per_second)


func _start(at := 0.0) -> void:
	if is_instance_valid(game):
		game.free()
		await process_frame
	game = MAIN.instantiate()
	game.preview_distance = at
	root.add_child(game)
	current_scene = game
	runner = game.runner
	visual = runner.get_node("Visual")
	for chunk in game.course.chunks:
		chunk.clear_row()
		for coin in chunk.coins:
			coin.hide()
	await _frames(4)
	awards = 0
	runner.vault_completed.connect(func() -> void: awards += 1)


func _obstacle(distance: float, scene: PackedScene) -> StaticBody3D:
	var body := scene.instantiate() as StaticBody3D
	game.add_child(body)
	body.position = runner.position + Vector3(0.0, -runner.position.y, -distance)
	return body


func _mesh_min() -> float:
	var skeleton := visual.body.get_node(visual.body.skeleton) as Skeleton3D
	var skin := visual.body.skin
	var matrices: Array[Transform3D] = []
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if not skin.get_bind_name(bind).is_empty():
			bone = skeleton.find_bone(skin.get_bind_name(bind))
		matrices.append(skeleton.global_transform * skeleton.get_bone_global_pose(bone) * skin.get_bind_pose(bind))
	var minimum := INF
	for surface in visual.body.mesh.get_surface_count():
		var arrays := visual.body.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var influences := bones.size() / vertices.size()
		for vertex in vertices.size():
			var point := Vector3.ZERO
			for influence in influences:
				var slot := vertex * influences + influence
				point += (matrices[bones[slot]] * vertices[vertex]) * weights[slot]
			minimum = minf(minimum, point.y)
	return minimum


func _block_window(at: float) -> void:
	await _start(at)
	var speed := runner.running_speed
	var beam := _obstacle(speed * .40, BEAM)
	runner.command(&"slide")
	var blocked := 0.0
	var started := false
	for tick in 90:
		await physics_frame
		var blocked_now := runner.state == Player.State.SLIDING and not runner.can_stand()
		if blocked_now:
			started = true
			blocked += _dt()
		elif started:
			print("Blocked window hz=", Engine.physics_ticks_per_second, " speed=", speed,
				" seconds=", blocked, " clear_gap=", beam.position.z - runner.position.z)
			_check(blocked > 0.0, "Beam blocks standing at %.1f" % speed)
			return
	_check(false, "Beam never blocked standing at %.1f" % speed)


func _slide_cancel(at: float, buffered: bool, early: bool) -> void:
	await _start(at)
	var speed := runner.running_speed
	var beam := _obstacle(speed * .31, BEAM)
	runner.command(&"slide")
	for tick in 90:
		await physics_frame
		var gap := beam.position.z - runner.position.z
		if buffered:
			if runner.state == Player.State.SLIDING and not runner.can_stand() and (early or gap >= .20):
				break
		elif gap >= 1.4:
			break
	_check(runner.state == Player.State.SLIDING, "Sliding at press %.1f" % speed)
	if buffered:
		_check(not runner.can_stand(), "Press under beam at %.1f early=%s" % [speed, early])
	else:
		_check(runner.can_stand(), "Press after beam at %.1f" % speed)
	# Forward is -Z, so beam-ahead distance is runner.z - beam.z.
	var hurdle_gap := speed * (.36 if buffered else .32)
	if buffered:
		hurdle_gap = maxf(hurdle_gap, runner.position.z - beam.position.z + 1.6 + speed * .32)
	_obstacle(hurdle_gap, HURDLE)
	var before := visual.motion
	runner.command(&"jump")
	await physics_frame
	if buffered:
		var waited := 0.0
		while runner.state == Player.State.SLIDING and waited < .40:
			await physics_frame
			waited += _dt()
		print("Buffered clear hz=", Engine.physics_ticks_per_second, " speed=", speed,
			" early=", early, " waited=", waited, " state=", runner.state, " motion=", visual.motion)
		_check(runner.state == Player.State.AIRBORNE and runner.velocity.y > 9.0,
			"Buffered jump after clearance at %.1f" % speed)
		_check(visual.motion == &"JumpStart", "Jump clip after clearance at %.1f from %s" % [speed, before])
	else:
		_check(runner.state == Player.State.SPEED_VAULT and visual.motion == &"speed_vault",
			"Fresh press vaults at %.1f" % speed)
	var min_mesh := _mesh_min()
	var reacted := runner.reacting
	for tick in 40:
		await physics_frame
		min_mesh = minf(min_mesh, _mesh_min())
		reacted = reacted or runner.reacting
	print("Handoff hz=", Engine.physics_ticks_per_second, " speed=", speed, " buffered=", buffered,
		" early=", early, " min_mesh=", min_mesh, " awards=", awards, " reacting=", reacted)
	_check(min_mesh >= -.005, "Roof clearance %.1f buffered=%s: %.3f" % [speed, buffered, min_mesh])
	_check(not reacted, "Cleared beam and hurdle at %.1f buffered=%s early=%s" % [speed, buffered, early])
	_check(awards == int(not buffered), "Vault reward only on fresh press at %.1f" % speed)


func _run() -> void:
	print("Slide handoff physics_ticks=", Engine.physics_ticks_per_second)
	for at in [0.0, 10000.0]:
		await _block_window(at)
		await _slide_cancel(at, false, false)
		await _slide_cancel(at, true, false)
		await _slide_cancel(at, true, true)
	print("Slide handoff checks failed" if failed else "Slide handoff checks passed")
	quit(1 if failed else 0)
