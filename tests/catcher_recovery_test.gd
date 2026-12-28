## Godot --headless --fixed-fps 60 --script tests/catcher_recovery_test.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const WALL = preload("res://world/obstacles/wall.tscn")
const Catcher = preload("res://features/catcher/catcher.gd")
const Follow = preload("res://features/camera/follow_camera.gd")

var failed := false
var game: Raid
var catcher: Catcher
var camera: Follow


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


func _start() -> void:
	if game:
		game.free()
		await process_frame
	game = MAIN.instantiate() as Raid
	root.add_child(game)
	current_scene = game
	game.get_node("RunnerInput").set_process_unhandled_input(false)
	catcher = game.get_node("Catcher")
	camera = game.get_node("FollowCamera")
	for chunk in game.course.chunks:
		chunk.clear_row()
	await _frames(8)
	_check(catcher.state == Catcher.RunState.SAFE and catcher.presence == Catcher.Presence.HIDDEN,
		"Fresh run starts SAFE with the catcher hidden")
	_check(not catcher.get_node("Model").visible, "SAFE keeps the catcher out of view")


func _hit() -> void:
	var prior := catcher.state
	var wall := WALL.instantiate() as StaticBody3D
	game.add_child(wall)
	wall.position = game.runner.position + Vector3.FORWARD * 3.4
	for tick in 50:
		await physics_frame
		if catcher.state != prior or catcher.caught:
			return
	_check(false, "Timed out waiting for a qualifying collision")


func _await_motion_recovery() -> void:
	for tick in 100:
		await physics_frame
		if not game.runner.reacting and game.runner.stumble_scale >= .999:
			return
	_check(false, "Impact recovery animation did not finish")


func _run() -> void:
	await _start()
	await _hit()
	_check(catcher.state == Catcher.RunState.WARNING and not catcher.caught, "First collision reveals the catcher")
	_check(game.runner.state != game.runner.State.STOPPED, "Warning keeps player control")
	var reveal_z := catcher.global_position.z
	await _frames(8)
	_check(catcher.global_position.z < reveal_z - .05, "Catcher reveal moves in without teleporting")
	_check(catcher.get_node("Model").visible, "Warning shows the catcher")
	var start_distance := camera.global_position.z - game.runner.global_position.z
	var start_height := camera.global_position.y
	var max_distance_step := 0.0
	var max_height_step := 0.0
	var previous_distance := start_distance
	var previous_height := start_height
	for tick in 36:
		await physics_frame
		var distance := camera.global_position.z - game.runner.global_position.z
		max_distance_step = maxf(max_distance_step, absf(distance - previous_distance))
		max_height_step = maxf(max_height_step, absf(camera.global_position.y - previous_height))
		previous_distance = distance
		previous_height = camera.global_position.y
	_check(previous_distance > start_distance + .6, "Warning camera zooms out")
	_check(previous_height > start_height + .15, "Warning camera rises")
	_check(max_distance_step < .18 and max_height_step < .18, "Warning camera transition stays smooth")
	_check(not camera.is_position_behind(game.runner.global_position + Vector3(0, 1, 0)),
		"Warning camera keeps the runner in front")
	_check(catcher.get_node("Model").visible and not camera.is_position_behind(catcher.global_position + Vector3(0, 1, 0)),
		"Warning camera keeps the catcher in front")

	await _start()
	await _hit()
	await _await_motion_recovery()
	game.runner.collision_mask = 1
	var before := catcher.recovery_progress
	await _frames(12)
	_check(catcher.recovery_progress > before, "Recovery measures forward distance")
	_check(catcher.visual.stride_intensity == 1.0 and is_equal_approx(-game.runner.velocity.z, game.runner.movement.speed),
		"Pressure stride keeps normal movement speed")
	var held := catcher.recovery_progress
	paused = true
	await _frames(8)
	_check(is_equal_approx(catcher.recovery_progress, held), "Pause freezes recovery progress")
	paused = false
	game.runner.command(&"jump")
	await _frames(8)
	_check(catcher.state == Catcher.RunState.WARNING and catcher.recovery_progress > held,
		"Jumping preserves recovery progress")
	for tick in 50:
		await physics_frame
		if game.runner.state == game.runner.State.RUNNING:
			break
	var sliding_progress := catcher.recovery_progress
	game.runner.command(&"slide")
	await _frames(10)
	_check(catcher.state != Catcher.RunState.CAPTURED and catcher.recovery_progress >= sliding_progress,
		"Sliding preserves recovery progress")
	for tick in 720:
		await physics_frame
		if catcher.state == Catcher.RunState.SAFE:
			break
	_check(catcher.state == Catcher.RunState.SAFE, "Running 100 meters restores SAFE")
	await _frames(30)
	_check(is_equal_approx(catcher.visual.stride_intensity,
			catcher.visual.intensity_for(-game.runner.velocity.z)),
		"Distance recovery blends back to the current pace")
	_check(catcher.presence == Catcher.Presence.HIDDEN and not catcher.get_node("Model").visible,
		"Distance recovery hides the catcher")
	_check(camera.global_position.z - game.runner.global_position.z < camera.profile.camera_distance + .25,
		"Distance recovery restores the close camera")

	await _start()
	await _hit()
	await _await_motion_recovery()
	var parkour := game.get_node("Parkour")
	parkour.energy = 0.0
	_check(not parkour.activate(1) and catcher.state == Catcher.RunState.WARNING,
		"Failed Dash activation does not restore SAFE")
	parkour.energy = 100.0
	_check(parkour.activate(1) and catcher.state == Catcher.RunState.SAFE, "Successful Dash restores SAFE")
	await _frames(30)
	_check(catcher.presence == Catcher.Presence.HIDDEN, "Dash recovery retreats the catcher")
	_check(catcher.visual.stride_intensity == 2.0, "Dash takes priority over pressure")
	await _frames(36)
	_check(is_equal_approx(catcher.visual.stride_intensity,
			catcher.visual.intensity_for(-game.runner.velocity.z)),
		"Dash returns to the current pace")

	await _start()
	await _hit()
	await _await_motion_recovery()
	game.runner.collision_mask = 1
	await _frames(12)
	_check(catcher.recovery_progress < 100.0, "Still inside the recovery window")
	game.runner.collision_mask = 3
	await _hit()
	_check(catcher.caught and catcher.state == Catcher.RunState.CAPTURED, "Collision before 100 meters captures")
	_check(game.runner.state == game.runner.State.STOPPED, "Capture disables controls")
	parkour = game.get_node("Parkour")
	_check(not parkour.activate(1), "No recovery after confirmed capture")

	await _start()
	await _hit()
	await _await_motion_recovery()
	game.runner.collision_mask = 1
	for tick in 720:
		await physics_frame
		if catcher.state == Catcher.RunState.SAFE:
			break
	_check(catcher.state == Catcher.RunState.SAFE, "First recovery cycle completes")
	game.runner.collision_mask = 3
	await _hit()
	_check(catcher.state == Catcher.RunState.WARNING, "Warning can repeat in the same run")
	await _await_motion_recovery()
	_check(parkour_dash(), "Second Dash recovery succeeds")

	await _start()
	await _hit()
	game.get_node("Overlay/Restart").pressed.emit()
	await scene_changed
	await _frames(4)
	game = current_scene as Raid
	catcher = game.get_node("Catcher")
	_check(catcher.state == Catcher.RunState.SAFE and catcher.recovery_progress == 0.0
		and not catcher.caught, "Restart returns to SAFE")

	print("Catcher recovery tests failed" if failed else "Catcher recovery tests passed")
	quit(1 if failed else 0)


func parkour_dash() -> bool:
	var parkour := game.get_node("Parkour")
	parkour.cooldowns[1] = 0.0
	parkour.energy = 100.0
	return parkour.activate(1) and catcher.state == Catcher.RunState.SAFE
