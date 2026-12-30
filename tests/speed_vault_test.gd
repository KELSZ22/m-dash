## godot --headless --fixed-fps 60 --script tests/speed_vault_test.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const HURDLE = preload("res://world/obstacles/lane_hurdle.tscn")
const WALL = preload("res://world/obstacles/wall.tscn")
const Player = preload("res://features/player/runner.gd")
const Controller = preload("res://features/parkour/parkour_controller.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const Catcher = preload("res://features/catcher/catcher.gd")
var game: Raid
var runner: Player
var visual: Visual
var controller: Controller
var catcher: Catcher
var failed := false
var transitions: Array[int] = []
var awards := 0


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func _frames(count: int) -> void:
	for tick in count:
		await physics_frame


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
	controller = game.get_node("Parkour")
	controller.speed_vault = controller.speed_vault.duplicate()
	catcher = game.get_node("Catcher")
	for chunk in game.course.chunks:
		chunk.clear_row()
		for coin in chunk.coins:
			coin.hide()
	await _frames(8)
	transitions.clear()
	awards = 0
	runner.state_changed.connect(func(state: int) -> void: transitions.append(state))
	runner.vault_completed.connect(func() -> void: awards += 1)


func _obstacle(distance: float, lane := 0, scene := HURDLE) -> StaticBody3D:
	var body := scene.instantiate() as StaticBody3D
	game.add_child(body)
	body.position = runner.position + Vector3(lane * runner.lane_width, -runner.position.y, -distance)
	return body


# Check the actual skinned hero on both surfaces against the hurdle and roof.
func _check_mesh(body: StaticBody3D, distance: float, tick: int) -> void:
	var model := visual.body
	var skel := model.get_parent() as Skeleton3D
	var skin := model.skin
	var matrices: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if not skin.get_bind_name(i).is_empty():
			bone = skel.find_bone(skin.get_bind_name(i))
		matrices.append(body.global_transform.affine_inverse() * skel.global_transform *
			skel.get_bone_global_pose(bone) * skin.get_bind_pose(i))
	var low := INF
	var floor_y := INF
	var shape := body.get_node("Collision") as CollisionShape3D
	var half := (shape.shape as BoxShape3D).size * .5
	for surface in model.mesh.get_surface_count():
		var arrays := model.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for index in vertices.size():
			var point := Vector3.ZERO
			for slot in range(index * 4, index * 4 + 4):
				point += (matrices[bones[slot]] * vertices[index]) * weights[slot]
			floor_y = minf(floor_y, point.y)
			if absf(point.x) < half.x and absf(point.z) < half.z:
				low = minf(low, point.y)
	_check(low >= shape.position.y + half.y, "Hurdle penetration %.3f at %d, distance %.2f" % [low, tick, distance])
	_check(floor_y > -.005, "Roof penetration %.3f at %d" % [floor_y, tick])


func _mesh_floor() -> float:
	var model := visual.body
	var skel := model.get_parent() as Skeleton3D
	var skin := model.skin
	var matrices: Array[Transform3D] = []
	for i in skin.get_bind_count():
		var bone := skin.get_bind_bone(i)
		if not skin.get_bind_name(i).is_empty():
			bone = skel.find_bone(skin.get_bind_name(i))
		matrices.append(skel.global_transform * skel.get_bone_global_pose(bone) * skin.get_bind_pose(i))
	var floor_y := INF
	for surface in model.mesh.get_surface_count():
		var arrays := model.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for index in vertices.size():
			var point := Vector3.ZERO
			for slot in range(index * 4, index * 4 + 4):
				point += (matrices[bones[slot]] * vertices[index]) * weights[slot]
			floor_y = minf(floor_y, point.y)
	return floor_y


func _perfect(distance: float) -> void:
	await _start()
	distance *= runner.running_speed / 10.0
	var hurdle := _obstacle(distance)
	controller.reward_style(5)
	var start := runner.position.z
	runner.command(&"jump")
	var previous := 0.0
	for tick in range(1, 37):
		await physics_frame
		_check(absf(start - runner.position.z - tick * runner.running_speed / 60.0) < .003, "Constant forward pace")
		if tick < 36:
			_check(runner.vault != null and visual.motion == &"speed_vault", "Vault state at %d" % tick)
			_check(visual.playback.get_current_play_position() > previous, "Continuous pose progression")
			previous = visual.playback.get_current_play_position()
			_check(awards == 0 and controller.score.points == 5, "No early reward")
			_check(not controller.activate(1), "Dash excluded")
			runner.command(&"jump")
		_check_mesh(hurdle, distance, tick)
	_check(transitions == [Player.State.PERFECT_JUMP_DETECTED, Player.State.SPEED_VAULT,
		Player.State.RUNNING], "Single transition sequence at %.2f" % distance)
	_check(awards == 1 and controller.score.points == 55 and controller.score.combo == 2, "Fixed bonus + combo")
	_check(visual.motion == &"Run" and not catcher.warning_active(), "Clean return to run")


func _ordinary_jumps() -> void:
	for reason: String in ["early", "late", "lane", "wall", "disabled", "unmarked", "pooled", "buffered", "dash"]:
		await _start()
		var distance := 4.21 if reason == "early" else (2.19 if reason == "late" else 3.2)
		var body := _obstacle(distance * runner.running_speed / 10.0, 1 if reason == "lane" else 0, WALL if reason == "wall" else HURDLE)
		match reason:
			"disabled":
				controller.speed_vault.available = false
			"unmarked":
				body.get_node("PerfectJumpZone").vault_compatible = false
			"pooled":
				body.collision_layer = 0
				body.hide()
			"buffered":
				runner.begin_guided(0.0)
			"dash":
				_check(controller.activate(1), "Dash before jump")
		runner.command(&"jump")
		if reason == "buffered":
			runner.end_guided()
		await physics_frame
		_check(runner.state == Player.State.AIRBORNE and runner.velocity.y > 9.0, "Normal jump " + reason)
		await _frames(42)
		_check(not transitions.has(Player.State.SPEED_VAULT) and awards == 0, "No retroactive vault " + reason)
	await _start()
	_obstacle(.32 * runner.running_speed)
	await _frames(21)
	_check(catcher.warning_active() and runner.reacting and awards == 0, "No press retains impact")
	await _start()
	_obstacle(.32 * runner.running_speed)
	_obstacle(.45 * runner.running_speed, 0, WALL)
	runner.command(&"jump")
	await _frames(36)
	_check(not runner.vault and catcher.warning_active() and awards == 0, "Another hazard interrupts the vault")
	await _start()
	_obstacle(.32 * runner.running_speed)
	runner.command(&"jump")
	await _frames(4)
	runner.stop()
	await _frames(40)
	_check(not runner.vault and awards == 0, "Stop clears the action")


func _consecutive() -> void:
	await _start()
	_obstacle(.32 * runner.running_speed)
	_obstacle(1.12 * runner.running_speed)
	var key := InputEventKey.new()
	key.physical_keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)
	await _frames(48)
	_check(awards == 1 and game.get_node("Overlay/VaultNotice").visible, "Keyboard and comic feedback")
	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(320, 620)
	touch.pressed = true
	root.push_input(touch, true)
	touch.position.y -= 180
	touch.pressed = false
	root.push_input(touch, true)
	await _frames(38)
	_check(awards == 2 and controller.score.points == 100 and controller.score.combo == 2, "Consecutive swipe")
	await _start()
	controller.speed_vault.cooldown = 1.5
	controller.speed_vault.combo_contribution = 2
	controller.speed_vault.style_points = 80
	controller.speed_vault.duration = .7
	_obstacle(.32 * runner.running_speed)
	runner.command(&"jump")
	await _frames(40)
	_check(runner.vault != null and awards == 0, "Custom duration")
	await _frames(8)
	_check(controller.score.combo == 2 and controller.score.points == 80, "Configured reward")
	_obstacle(.32 * runner.running_speed)
	runner.command(&"jump")
	await physics_frame
	_check(runner.state == Player.State.AIRBORNE and controller.vault_cooldown > 0, "Cooldown fallback")
	await _frames(52)
	_check(controller.vault_cooldown == 0, "Cooldown expires")
	_obstacle(.32 * runner.running_speed)
	runner.command(&"jump")
	await _frames(44)
	_check(awards == 2, "Skill reusable after cooldown")


func _pooled_hurdle() -> void:
	await _start()
	var row := preload("res://world/chunks/route_planner.gd").Row.new()
	row.hazards[2] = 1
	var chunk := game.course.chunks[0]
	chunk.populate(row)
	runner.command(&"move_right")
	for tick in 60:
		await physics_frame
		if runner.position.z - chunk.hazards[2].global_position.z <= .32 * runner.running_speed:
			break
	_check(is_equal_approx(runner.position.x, runner.lane_width), "Approach in right lane")
	runner.command(&"jump")
	await _frames(40)
	_check(not chunk.hazards[2].visible and awards == 1 and controller.score.points == 50,
		"Course cleanup after crossing preserves the pending reward")
	_check(runner.get_collision_exceptions().is_empty(), "No collision exception left on pooled hurdle")


func _fast_hurdle(at: float, lead: float) -> void:
	await _start(at)
	var chunk := game.course.chunks[1]
	var row := chunk.row
	row.hazards.fill(-1)
	row.hazards[1] = 1
	chunk.populate(row)
	for coin in chunk.coins:
		coin.hide()
	var body := chunk.hazards[2]
	# Jump on the first physics tick within the chosen time to crossing.
	for tick in 180:
		if runner.position.z - body.global_position.z <= lead * runner.running_speed:
			break
		await physics_frame
	var distance := runner.position.z - body.global_position.z
	runner.command(&"jump")
	await physics_frame
	var valid := lead >= .22 and lead <= .42
	_check((runner.vault != null) == valid, "Vault timing at %d m, %.3f s lead" % [at, lead])
	for tick in range(2, 38):
		await physics_frame
		if valid and runner.vault and body.visible and absf(runner.position.z - body.global_position.z) < 1.6:
			_check_mesh(body, distance, tick)
	_check(awards == int(valid) and controller.score.points == 50 * int(valid),
		"One reward per valid press at %d m, %.3f s lead" % [at, lead])
	if valid:
		_check(not catcher.warning_active() and visual.is_striding(), "Clean fast clearance")


func _slide_cancel(at: float, buffered: bool) -> void:
	await _start(at)
	var speed := runner.running_speed
	var beam := _obstacle(speed * .31, 0, preload("res://world/obstacles/lane_beam.tscn"))
	runner.command(&"slide")
	for tick in 80:
		await physics_frame
		if buffered:
			if runner.state == Player.State.SLIDING and not runner.can_stand():
				break
		elif beam.position.z - runner.position.z >= 1.4:
			break
	_check(runner.state == Player.State.SLIDING and runner.can_stand() != buffered, "Slide past beam")
	var hurdle_gap := speed * (.36 if buffered else .32)
	if buffered:
		hurdle_gap = maxf(hurdle_gap, runner.position.z - beam.position.z + 1.6 + speed * .32)
	var hurdle := _obstacle(hurdle_gap)
	runner.command(&"jump")
	await physics_frame
	if buffered:
		_check(runner.state == Player.State.SLIDING, "Wait for physical clearance")
		for tick in 24:
			await physics_frame
			if runner.state != Player.State.SLIDING:
				break
		_check(runner.state == Player.State.AIRBORNE and runner.velocity.y > 9 and
			visual.playback.get_current_node() == &"JumpStart", "Buffered jump on first clear tick")
	else:
		_check(runner.state == Player.State.SPEED_VAULT and visual.playback.get_current_node() == &"speed_vault",
			"Slide directly to vault")
	_check(runner.sliding.disabled and not runner.standing.disabled, "Standing collider restored")
	var mesh_min := INF
	for tick in 38:
		if not buffered and tick < 6:
			_check_mesh(hurdle, hurdle_gap, tick)
		await physics_frame
		mesh_min = minf(mesh_min, _mesh_floor())
	_check(mesh_min >= -.005, "Slide cancel keeps the mesh above the roof")
	_check(not runner.reacting and not catcher.warning_active(), "Beam and hurdle cleared")
	_check(awards == int(not buffered), "Only a fresh jump awards a vault")


func _warning() -> void:
	await _start()
	_obstacle(.32 * runner.running_speed)
	await _frames(100)
	_check(catcher.warning_active() and not runner.reacting, "Recovered movement with warning")
	var progress := catcher.recovery_progress
	_obstacle(.32 * runner.running_speed)
	runner.command(&"jump")
	await _frames(38)
	_check(awards == 1 and catcher.warning_active() and catcher.config.recovery_distance == 100.0 and
		absf(catcher.recovery_progress - progress - 38.0 * runner.running_speed / 60.0) < .01, "Only actual travel counts toward 100 m")


func _offline() -> void:
	Raid.save_path = "user://test_speed_vault_%d.json" % Time.get_ticks_usec()
	await _start()
	_obstacle(.32 * runner.running_speed)
	runner.command(&"jump")
	await _frames(38)
	_check(game.loadout.flush(), "Save after vault")
	controller.reward_style(5)
	runner.stop()
	_check(game.get_node("Overlay/Records").visible, "Run summary")
	await _start()
	_check(game.loadout.records.leaders == [60], "Only one record after two checkpoints")
	_obstacle(.32 * runner.running_speed)
	runner.command(&"jump")
	await _frames(38)
	runner.stop()
	await _start()
	_check(game.loadout.records.best == 60 and game.loadout.records.leaders == [60, 50],
		"Offline best and ranking across sessions")
	game.free()
	DirAccess.remove_absolute(Raid.save_path)
	Raid.save_path = ""


func _run() -> void:
	for distance: float in [2.201, 2.27, 2.36, 3.2, 4.14, 4.199]:
		await _perfect(distance)
	await _ordinary_jumps()
	await _consecutive()
	await _pooled_hurdle()
	for at in [0, 10000]:
		await _slide_cancel(at, false)
		await _slide_cancel(at, true)
	for at in [1000, 3000, 5000, 10000]:
		for lead in [.445, .415, .32, .24, .215]:
			await _fast_hurdle(at, lead)
	await _warning()
	await _offline()
	print("Speed vault tests failed" if failed else "Speed vault tests passed")
	quit(1 if failed else 0)
