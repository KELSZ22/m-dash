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
		if fmod(cycle + .00001, .5) < .125 and speed > 5.0:
			var leg := 1 if cycle + .00001 >= .5 else 0
			var ankle := visual._skeleton.global_transform * visual._bone_pose(visual._legs[leg].z).origin
			if support == leg:
				_check(ankle.distance_to(planted) < .04, "Planted ankle drift")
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


func _run() -> void:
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
