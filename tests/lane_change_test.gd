## godot --headless --fixed-fps 60 --script tests/lane_change_test.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Player = preload("res://features/player/runner.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const MAIN = preload("res://modes/raid/main.tscn")
var failed := false
var game: Raid
var runner: Player
var visual: Visual


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


func _frames(count: int) -> void:
	for tick in count:
		await physics_frame


func _shift(direction: int) -> void:
	var start := runner.position
	var previous := start
	var clock := visual.playback.get_current_play_position()
	var peak := 0.0
	var peak_bank := 0.0
	var ticks := 0
	var support := -1
	var planted := Vector3.ZERO
	var sampled := false
	var target := (runner.lane + direction) * runner.lane_width
	runner.command(&"move_left" if direction < 0 else &"move_right")
	while ticks < 40 and not is_equal_approx(runner.position.x, target):
		await physics_frame
		var step := runner.position - previous
		var speed := direction * step.x * Engine.physics_ticks_per_second
		var time := visual.playback.get_current_play_position()
		_check(speed > 0.0 and speed <= runner.movement.lane_speed + .001, "Immediate bounded travel")
		_check(absf(step.z * Engine.physics_ticks_per_second + runner.movement.speed) < .001, "Forward speed")
		_check(visual.motion == &"Run" and absf(fposmod(time - clock, visual.playback.get_current_length())
			- visual.playback_rate / Engine.physics_ticks_per_second) < .001, "Continuous run phase")
		var cycle := time / visual.playback.get_current_length()
		var phase := visual.Step.contact_phase(fposmod(cycle, .5), visual._support_ratio(runner.get_real_velocity()))
		if phase < visual.Step.SUPPORT and speed > 5.0:
			var leg := 1 if cycle + .00001 >= .5 else 0
			var ankle := visual._skeleton.global_transform * visual._bone_pose(visual._legs[leg].z).origin
			if support == leg:
				_check(ankle.distance_to(planted) < .005, "Planted ankle drift")
				sampled = true
			support = leg
			planted = ankle
		if ticks == 0:
			_check(speed < runner.movement.lane_pace(runner.lane_width) * .6, "Ease into step")
		peak = maxf(peak, speed)
		peak_bank = maxf(peak_bank, direction * visual._bank)
		clock = time
		previous = runner.position
		ticks += 1
	if start.x == 0.0 and direction == -1:
		_check(sampled, "Sampled a planted foot during the shift")
	var seconds := ticks / float(Engine.physics_ticks_per_second)
	print("Shift ", direction, " duration ", seconds, " peak speed ", peak, " bank ", peak_bank)
	_check(absf(seconds - runner.movement.lane_travel_time(runner.lane_width, 1)) < .04, "Configured lane time")
	_check(peak_bank > 4.0 and peak_bank <= visual.lane_lean_degrees, "Directional lean")
	_check(is_equal_approx(runner.position.x, target) and absf(runner.velocity.x) < peak * .25, "Smooth arrival")
	await _frames(12)
	_check(absf(visual._bank) < .1 and absf(visual._heading) < .01, "Settles into normal run")


## Compare two live runners at the same pace and phase. The control runs
## straight, isolating steering from the underlying alternating arm pump.
func _rapid_switches(metres: int) -> void:
	game = MAIN.instantiate()
	game.preview_distance = metres
	root.add_child(game)
	runner = game.runner
	visual = runner.get_node("Visual")
	var control := preload("res://features/player/runner.tscn").instantiate() as Player
	control.difficulty_scale = runner.difficulty_scale
	game.add_child(control)
	control.collision_mask = 1
	runner.collision_mask = 1
	var straight := control.get_node("Visual") as Visual
	var camera := game.get_node("FollowCamera") as Camera3D
	var previous_x := camera.position.x
	var previous_step := 0.0
	var foot := Transform3D.IDENTITY
	var support := -1
	var samples := 0
	var peak_drift := 0.0
	var peak_change := 0.0
	var chest := visual._skeleton.find_bone(&"Chest")
	var collar := visual._skeleton.find_bone(&"Clavicle.L")
	for tick in 180:
		if tick in [8, 62, 78, 94, 102]:
			runner.command(&"move_right")
		elif tick in [32, 38, 70, 86, 126]:
			runner.command(&"move_left")
		await physics_frame
		var time := visual.playback.get_current_play_position()
		_check(visual.is_striding() and is_equal_approx(time, straight.playback.get_current_play_position()),
			"Steering preserves the straight runner's phase")
		_check(is_equal_approx(runner.position.z, control.position.z) and runner.rotation == Vector3.ZERO,
			"Steering does not change forward travel or rotate the collider")
		var step := camera.position.x - previous_x
		peak_change = maxf(peak_change, absf(step - previous_step))
		previous_step = step
		previous_x = camera.position.x
		var cycle := time / visual.playback.get_current_length()
		var leg := 1 if cycle >= .5 else 0
		var t := visual.Step.contact_phase(fposmod(cycle, .5), visual._support_ratio(runner.get_real_velocity()))
		if t < visual.Step.SUPPORT and absf(runner.velocity.x) > 1.0:
			var current := visual._skeleton.global_transform * visual._bone_pose(visual._legs[leg].z)
			if support == leg:
				peak_drift = maxf(peak_drift, current.origin.distance_to(foot.origin))
				var twist := foot.basis.get_rotation_quaternion().angle_to(current.basis.get_rotation_quaternion())
				_check(twist < deg_to_rad(1.0), "Support foot holds its orientation")
				samples += 1
			support = leg
			foot = current
		else:
			support = -1
		if tick == 19 or tick == 52:
			for bone in [visual._pelvis, visual._spine, chest, collar, visual._head, visual._arms.x, visual._arms.y]:
				var actual := visual._skeleton.get_bone_pose_rotation(bone)
				var reference := straight._skeleton.get_bone_pose_rotation(bone)
				_check(actual.angle_to(reference) > .008, "Directional contribution on " + visual._skeleton.get_bone_name(bone))
	_check(samples > 0 and peak_drift < .005, "Rapid changes keep the planted ankle anchored")
	_check(peak_change < .055, "Camera follows reversals continuously")
	_check(absf(visual._bank) < .05 and absf(visual._heading) < .01, "Return to neutral after reversals")
	print("Rapid changes at ", metres, " m, support samples ", samples, ", peak drift ", peak_drift,
		", peak camera step change ", peak_change)
	game.free()


func _run() -> void:
	await _rapid_switches(0)
	await _rapid_switches(10000)
	game = MAIN.instantiate()
	root.add_child(game)
	current_scene = game
	runner = game.runner
	visual = runner.get_node("Visual")
	for chunk in game.course.chunks:
		chunk.clear_row()
	await _frames(8)
	await _shift(-1)
	await _shift(1)
	await _shift(1)
	runner.command(&"move_left")
	await _frames(5)
	runner.command(&"move_left")
	var before := runner.position.x
	for tick in 42:
		await physics_frame
		_check(runner.position.x <= before and runner.position.x >= -runner.lane_width, "Consecutive lane inputs")
		before = runner.position.x
	_check(is_equal_approx(before, -runner.lane_width), "Two-lane destination")
	for tick in 42:
		if tick % 7 == 0:
			runner.command(&"move_right" if tick % 14 == 0 else &"move_left")
		var v := runner.velocity.x
		await physics_frame
		_check(absf(runner.velocity.x - v) < 4.0 and absf(runner.position.x) <= runner.lane_width,
			"Bounded reversal")
	await _frames(32)
	_check(is_equal_approx(runner.position.x, -runner.lane_width), "Alternating input settles")
	for action in [&"jump", &"slide", &"dash"]:
		if action == &"dash":
			_check(game.get_node("Parkour").activate(1), "Dash available")
		else:
			runner.command(action)
		await _frames(3)
		var direction := -1 if action == &"slide" else 1
		var target := (runner.lane + direction) * runner.lane_width
		runner.command(&"move_left" if direction < 0 else &"move_right")
		await _frames(24)
		_check(is_equal_approx(runner.position.x, target), "Lane arrival during " + action)
		_check((action == &"jump" and runner.state == Player.State.AIRBORNE)
			or (action == &"slide" and runner.state == Player.State.SLIDING)
			or (action == &"dash" and visual.motion.begins_with("Dash")), "Action retained during " + action)
		await _frames(32)
	print("Lane change tests failed" if failed else "Lane change tests passed")
	quit(1 if failed else 0)
