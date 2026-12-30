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
			_check(not runner.is_on_floor() and visual.motion == &"AirRollPrepare" and visual.playback.get_current_node() == &"GroundRoll", "Air tuck")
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
	_check(ticks <= 8 and ticks + rolls == roundi(runner.movement.roll_seconds * 60) - 1 and contacts == 1, "Single roll with bounded descent")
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


func _beam(at: float, too_late: bool, late_exit := false) -> void:
	await _start(at)
	runner.command(&"jump")
	await _frames(12)
	var pace := runner.running_speed
	var distance := 1.6 if too_late else pace * .15 + 1.45
	if late_exit:
		distance = pace * .37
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
		if late_exit:
			_check(low > ceilf((Player.TUCK_END - Player.TUCK_START) * runner.movement.roll_seconds * 60),
				"Hold low until the trailing shoulder clears")
		print("Beam at ", pace, " m/s, low ticks ",low, " underneath ", under)
		_check(under > 0 and runner.state == Player.State.RUNNING and contacts == 1, "Beam to sprint")
		_check(not runner.reacting and game.get_node("Parkour").score.points == 0, "No automatic reward")


func _check_return_blend(metres: int) -> void:
	await _start(metres)
	runner.collision_mask = 1
	runner.command(&"jump")
	await _frames(16)
	runner.command(&"move_right")
	await _frames(5)
	_swipe_down()
	for tick in 40:
		await physics_frame
		if runner.state == Player.State.RUNNING:
			break
	_check(visual.is_striding() and contacts == 1, "Roll returns directly to stride")
	for tick in ceili(visual.roll_exit_seconds * 60) + 1:
		var low := _mesh_bounds(visual.body, visual._skeleton).x + runner.position.y
		_check(low >= -.001, "Grounded roll exit at %d m, tick %d, height %.4f" % [metres, tick, low])
		await physics_frame


func _continuity(hz: int, at: int, dash: bool) -> void:
	Engine.physics_ticks_per_second = hz
	await _start(at)
	var camera := game.get_node("FollowCamera") as Camera3D
	runner.command(&"jump")
	await _frames(roundi(hz * .03))
	if dash:
		_check(game.get_node("Parkour").activate(1), "Dash before dive")
	await _frames(roundi(hz * .30))
	runner.command(&"slide")
	var start := runner.position
	var previous := visual._bone_pose(visual._pelvis).basis.y
	var camera_y := camera.position.y
	var camera_z := camera.position.z
	var previous_pose: Array[Quaternion] = []
	for bone in visual._skeleton.get_bone_count():
		previous_pose.append(visual._skeleton.get_bone_pose_rotation(bone))
	var max_joint_step := 0.0
	var max_turn := 0.0
	var max_drop := 0.0
	var total := runner.movement.roll_seconds + visual.roll_exit_seconds
	for tick in ceili(hz * total):
		await physics_frame
		var t := float(tick + 1) / hz
		for bone in previous_pose.size():
			var rotation := visual._skeleton.get_bone_pose_rotation(bone)
			max_joint_step = maxf(max_joint_step, rad_to_deg(previous_pose[bone].angle_to(rotation)))
			previous_pose[bone] = rotation
		var current := visual._bone_pose(visual._pelvis).basis.y
		max_turn = maxf(max_turn, absf(rad_to_deg(previous.signed_angle_to(current, Vector3.RIGHT))))
		previous = current
		max_drop = maxf(max_drop, absf(camera.position.y - camera_y))
		camera_y = camera.position.y
		_check(camera.position.z < camera_z, "Continuous chase")
		camera_z = camera.position.z
		_check(absf(start.z - runner.position.z - t * runner.running_speed) < .004
			and is_equal_approx(start.x, runner.position.x), "Travel on the same lane")
		if t < runner.movement.roll_seconds:
			var position := visual.playback.get_current_play_position()
			_check(visual.playback.get_current_node() == &"GroundRoll" and absf(position - t) < .001,
				"One synchronized clip at %d Hz, tick %d, time %.4f" % [hz, tick, position])
		else:
			_check(visual.is_striding() and runner.state == Player.State.RUNNING, "Live stride in recovery")
	_check(visual._pose_blend == 1.0 and contacts == 1, "Single touchdown and complete recovery")
	_check(max_turn * hz < 1320.0 and max_drop * hz < 8.0, "Bounded angular speed and camera descent")
	_check(max_joint_step * hz < 2700.0, "No joint snaps on entry or recovery")
	print("%d Hz, %.1f m/s, Dash %s, peak turn %.2f degrees, joint step %.2f degrees, camera step %.3f m" % [
		hz, runner.running_speed, dash, max_turn, max_joint_step, max_drop])
	Engine.physics_ticks_per_second = 60


func _interrupt_return(action: StringName) -> void:
	await _start(10000)
	runner.command(&"jump")
	await _frames(20)
	runner.command(&"slide")
	await _frames(roundi(runner.movement.roll_seconds * 60))
	_check(visual.is_striding() and visual._pose_blend < 1.0, "Recovery accepts a new command")
	var shin := visual._legs[0].y
	var pose := visual._skeleton.get_bone_pose_rotation(shin)
	runner.command(action)
	await physics_frame
	var next := &"SlideEnter" if action == &"slide" else &"JumpStart"
	_check(visual.motion == next and visual.playback.get_current_node() == next, "Immediate " + action)
	for tick in 7:
		var current := visual._skeleton.get_bone_pose_rotation(shin)
		_check(rad_to_deg(current.angle_to(pose)) < 45.0, "Continuous support knee into " + action)
		pose = current
		var low := _mesh_bounds(visual.body, visual._skeleton).x + runner.position.y
		_check(low >= -.004, "Sole clears roof entering %s at tick %d, y %.4f" % [action, tick, low])
		await physics_frame


func _dash_interrupts() -> void:
	for clip in ParkourController.Dash.CLIPS:
		await _start(10000)
		var parkour := game.get_node("Parkour") as ParkourController
		runner.command(&"jump")
		await physics_frame
		_check(parkour.activate(1), "Airborne Dash at maximum difficulty")
		for tick in 45:
			await physics_frame
			if visual.motion == clip:
				break
		_check(visual.motion == clip and not runner.is_on_floor(), "Airborne " + clip)
		runner.command(&"slide")
		_check(not runner.phasing and not parkour.active and runner.state == Player.State.AIR_ROLL_PREPARE,
			"Down cancels " + clip)
		await _frames(30)
		_check(visual.is_striding() and contacts == 1 and parkour.score.points == 0,
			"Single roll and no free reward after " + clip)


func _run() -> void:
	await _dash_interrupts()
	await _interrupt_return(&"jump")
	await _interrupt_return(&"slide")
	for hz in [30, 60]:
		await _continuity(hz, 0, false)
		await _continuity(hz, 10000, false)
		await _continuity(hz, 10000, true)
	for metres in [0, 10000]:
		await _check_return_blend(metres)
		await _beam(metres, false, true)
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
