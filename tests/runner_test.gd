extends SceneTree

const Player = preload("res://features/player/runner.gd")
const MAIN = preload("res://modes/raid/fixed_course.tscn")
var runner: Player
var failed: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func _frames(count: int) -> void:
	for tick in count:
		await physics_frame


func _await_running() -> void:
	for tick in 120:
		if runner.state == Player.State.RUNNING and not runner.reacting:
			return
		await physics_frame
	_check(false, "Timed out waiting to resume running")


func _advance(distance: float) -> void:
	for tick in 600:
		if -runner.position.z >= distance or runner.state == Player.State.STOPPED:
			return
		await physics_frame
	_check(false, "Timed out approaching %s" % distance)


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _swipe(offset: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(160, 260)
	touch.pressed = true
	root.push_input(touch, true)
	var drag := InputEventScreenDrag.new()
	drag.position = touch.position + offset
	root.push_input(drag, true)
	touch.position = drag.position
	touch.pressed = false
	root.push_input(touch, true)


func _restart(button: bool = false) -> void:
	var old := current_scene.get_instance_id()
	if button:
		current_scene.get_node("Overlay/Restart").pressed.emit()
	else:
		_key(KEY_R)
	await _frames(4)
	runner = current_scene.get_node("Runner")
	_check(current_scene.get_instance_id() != old and runner.lane == 0 and
			runner.position.z > -2 and runner.state == Player.State.RUNNING, "Restart")


func _run() -> void:

	var main := MAIN.instantiate()
	root.add_child(main)
	current_scene = main
	runner = main.get_node("Runner")
	await _frames(10)
	_check(runner.position.z < -1 and runner.is_on_floor(), "Auto run")
	await _advance(23)
	await _await_running()
	_check(runner.state == Player.State.RUNNING and not main.get_node("Overlay/Restart").visible, "Wall is recoverable")
	var after_wall := runner.position
	await _frames(6)
	_check(runner.position.z < after_wall.z, "Forward movement resumes")
	await _restart(true)
	_key(KEY_A)
	await _frames(4)
	_check(runner.position.x < 0 and runner.position.x > -2.5, "Smooth lane change")
	_swipe(Vector2.LEFT * 120)
	await _frames(20)
	_check(is_equal_approx(runner.position.x, -2.5), "Left boundary")
	await _advance(41)
	await _await_running()
	_check(runner.state == Player.State.RUNNING and -runner.position.z >= 41, "Hurdle collision")
	await _restart()
	for attempt in 2:
		_swipe(Vector2.RIGHT * 120)
		_key(KEY_D)
		await _advance(36)
		_check(is_equal_approx(runner.position.x, 2.5), "Right boundary")
		_check(current_scene.get_node("FollowCamera").position.z < -25, "Camera follow")
		if attempt == 0:
			_key(KEY_SPACE)
		else:
			_swipe(Vector2.UP * 120)
		await _frames(10)
		_check(runner.state == Player.State.AIRBORNE and runner.position.y > 1, "Jump")
		_key(KEY_W)
		await _frames(2)
		_check(runner.state == Player.State.AIRBORNE and runner.velocity.y < 6, "No double jump")
		await _advance(51)
		_check(runner.state == Player.State.RUNNING and runner.is_on_floor(), "Landing")
		if attempt == 0:
			await _advance(60)
			await _await_running()
			_check(runner.state == Player.State.RUNNING and -runner.position.z >= 60, "Beam collision")
			await _restart()
	_swipe(Vector2.DOWN * 120)
	await _frames(3)
	await _advance(57.5)
	_key(KEY_W)
	await _frames(2)
	_check(runner.state == Player.State.SLIDING and runner.standing.disabled, "No jump into beam")
	await _advance(58.6)
	_check(runner.state == Player.State.SLIDING, "Stay low until clear")
	for tick in 30:
		if runner.state != Player.State.SLIDING:
			break
		await physics_frame
	_check(not current_scene.get_node("Course/Obstacles/Beam").visible, "Passed beam hidden")
	_check(runner.state == Player.State.AIRBORNE and runner.velocity.y > 9.0 and runner.sliding.disabled,
		"Buffered jump as soon as the beam clears")
	await _advance(65)
	_check(runner.sliding.disabled, "Standing collider after the beam jump")
	_swipe(Vector2.LEFT * 120)
	await _advance(91)
	_check(runner.state == Player.State.STOPPED and -runner.position.z >= 90, "Finish")
	await _restart()
	_swipe(Vector2(3, 0))
	_check(runner.lane == 0, "Ignore tap")
	_key(KEY_S)
	await _frames(2)
	_check(runner.state == Player.State.SLIDING, "Keyboard slide")
	_swipe(Vector2.UP * 120)
	await _frames(1)
	_check(runner.state == Player.State.AIRBORNE and runner.velocity.y > 9.0 and runner.sliding.disabled,
		"Swipe up interrupts slide entry immediately")
	print("Runner tests failed" if failed else "Runner tests passed")
	quit(1 if failed else 0)

