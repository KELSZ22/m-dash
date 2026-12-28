## godot --headless --fixed-fps 60 --script tests/air_roll_test.gd
extends "res://tests/runner_animation_test.gd"

const BEAM := preload("res://world/obstacles/lane_beam.tscn")
const WALL := preload("res://world/obstacles/wall.tscn")
const HURDLE := preload("res://world/obstacles/lane_hurdle.tscn")
var game: Raid
var runner: Player
var visual: Visual
var states: Array[int] = []
var contacts := 0


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _start(at := 0.0) -> void:
	if game:
		game.free()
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
	await _frames(8)
	states.clear()
	contacts = 0
	runner.state_changed.connect(func(state: int) -> void: states.append(state))
	runner.landed.connect(func(_speed: float) -> void: contacts += 1)


func _swipe_down() -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = Vector2(160, 260)
	touch.pressed = true
	root.push_input(touch, true)
	touch.position.y += 125
	touch.pressed = false
	root.push_input(touch, true)


func _combo(delay: int) -> void:
	await _start()
	runner.command(&"jump")
	await _frames(delay)
	var height := runner.position.y
	var start := runner.position.z
	var camera := game.get_node("FollowCamera") as Camera3D
	_swipe_down()
	_check(runner.state == Player.State.AIR_ROLL_PREPARE and runner.velocity.y < 0, "Instant dive")
	var ticks := 0
	var rolls := 0
	var phase := 0.0
	var minimum := INF
	var pitch := 0.0
	var previous := visual._bone_pose(visual._pelvis).basis.y
	for tick in 45:
		await physics_frame
		_check(absf(start - runner.position.z - (tick + 1) * runner.movement.speed / 60) < .003,
			"Continuous forward movement")
		if tick == 0:
			_check(runner.position.y < height, "No hang time after Down")
		var current := visual._bone_pose(visual._pelvis).basis.y
		var turn := previous.signed_angle_to(current, Vector3.RIGHT)
		if phase > .17 and phase < .79:
			_check(turn > 0.0 and turn < PI * .5, "Continuous forward roll")
		pitch += turn
		previous = current
		if runner.state == Player.State.RUNNING:
			break
		_check(runner.roll_progress() > phase, "Roll clock advances across touchdown")
		phase = runner.roll_progress()
		if runner.state == Player.State.AIR_ROLL_PREPARE:
			ticks += 1
			_check(not runner.is_on_floor() and visual.playback.get_current_node() == &"AirRollPrepare", "Air tuck")
		else:
			rolls += 1
			_check(runner.is_on_floor() and visual.playback.get_current_node() == &"GroundRoll", "Roll on contact")
			_check(absf(camera.rotation_degrees.z) <= .75, "Camera stays upright")
			_check(runner.standing.disabled != runner.sliding.disabled, "Only one collider")
			minimum = minf(minimum, _mesh_bounds(visual.body, visual._skeleton).x + runner.position.y)
			if rolls == 3:
				runner.command(&"move_right")
		runner.command(&"slide")
		runner.command(&"jump")
		_check(not game.get_node("Parkour").activate(1), "No competing Dash")
	print("Down at tick ", delay, ", touchdown in ", ticks + 1, " ticks, lowest vertex ", minimum)
	_check(ticks <= 8 and ticks + rolls == 22 and contacts == 1, "Single roll with bounded descent")
	_check(absf(pitch - TAU) < .55, "One revolution, measured %s" % pitch)
	var strike := visual.playback.get_current_play_position()
	await physics_frame
	_check(visual.playback.get_current_play_position() > strike, "Stride advances immediately")
	_check(minimum > -.004, "No roof clipping")
	_check(states == [Player.State.AIRBORNE, Player.State.AIR_ROLL_PREPARE, Player.State.GROUND_ROLL,
		Player.State.RUNNING], "State sequence")
	_check(game.get_node("Parkour").score.points == 0, "No free style points")
	await _frames(9)
	_check(visual.motion == &"Run" and runner.lane == 1 and is_equal_approx(runner.position.x, runner.lane_width),
		"Resume sprint in new lane")


func _obstacle(scene: PackedScene, distance: float) -> void:
	var body := scene.instantiate() as StaticBody3D
	game.add_child(body)
	body.position.z = runner.position.z - distance


func _beam(at: float, too_late: bool) -> void:
	await _start(at)
	runner.command(&"jump")
	await _frames(12)
	var pace := runner.running_speed
	var distance := 1.6 if too_late else pace * .15 + 1.45
	_obstacle(BEAM, distance)
	var origin := runner.position.z
	_swipe_down()
	var under := 0
	var low := 0
	var phase := 0.0
	for tick in 55:
		await physics_frame
		if runner.reacting:
			break
		var offset := origin - runner.position.z - distance
		if runner.state == Player.State.RUNNING:
			_check(visual.is_striding() and not runner.standing.disabled and runner.sliding.disabled,
				"Direct stride with standing shape")
			break
		_check(runner.roll_progress() > phase and -runner.velocity.z >= pace - .01, "Forward turn")
		phase = runner.roll_progress()
		if not runner.sliding.disabled:
			low += 1
		if not too_late and absf(offset) < 1.375:
			under += 1
			var bounds := _mesh_bounds(visual.body, visual._skeleton)
			_check(not runner.sliding.disabled and bounds.y + runner.position.y < 1.05 and bounds.x > -.004,
				"Beam clearance at %s phase %.3f bounds %s" % [at,phase,bounds])
	_check(game.get_node("Catcher").warning_active() == too_late, "Beam warning at %s" % at)
	if not too_late:
		print("Beam at ", pace, " m/s, low ticks ",low, " underneath ", under)
		_check(under > 0 and runner.state == Player.State.RUNNING and contacts == 1, "Beam to sprint")
		_check(not runner.reacting and game.get_node("Parkour").score.points == 0, "No automatic reward")


func _run() -> void:
	for at in [0, 1000, 3000, 5000, 10000]:
		await _beam(at, false)
		await _beam(at, true)
	for delay in [1, 8, 23, 39, 44, 45]:
		await _combo(delay)
	await _start()
	_swipe_down()
	await _frames(3)
	_check(runner.state == Player.State.SLIDING and visual.motion == &"SlideEnter", "Ground slide")
	await _start()
	runner.command(&"jump")
	await _frames(10)
	var parkour := game.get_node("Parkour")
	_check(parkour.activate(1), "Airborne Dash")
	var key := InputEventKey.new()
	key.physical_keycode = KEY_S
	key.pressed = true
	root.push_input(key, true)
	key.pressed = false
	root.push_input(key, true)
	_check(runner.state == Player.State.AIR_ROLL_PREPARE and not parkour.active
		and is_equal_approx(runner.forward_scale, 1.0), "Down interrupts Dash without retaining its boost")
	await _frames(35)
	_check(visual.motion == &"Run" and parkour.score.points == 0, "No cancelled Dash reward")
	await _start()
	_obstacle(HURDLE, 3.2)
	runner.command(&"jump")
	await _frames(5)
	_swipe_down()
	await _frames(34)
	_check(not states.has(Player.State.GROUND_ROLL) and game.get_node("Parkour").score.points == 50,
		"Vault remains independent")
	for airborne in [true, false]:
		await _start()
		runner.command(&"jump")
		await _frames(20)
		_obstacle(WALL, 1.35 if airborne else 3.6)
		_swipe_down()
		await _frames(21)
		_check(game.get_node("Catcher").warning_active(), "Wall still penalizes contact")
		_check(states.has(Player.State.GROUND_ROLL) != airborne, "Contact interrupts correct phase")
		_check(runner.state != Player.State.GROUND_ROLL, "Impact cancels roll")
		await _frames(90)
		_check(not runner.reacting and runner.state == Player.State.RUNNING, "Impact recovery")
		runner.command(&"jump")
		await _frames(9)
		_swipe_down()
		await _frames(35)
		_check(game.get_node("Catcher").warning_active() and visual.under_pressure, "Warning survives roll")
	print("Air roll tests failed" if failed else "Air roll tests passed")
	quit(1 if failed else 0)
