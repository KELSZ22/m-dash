## godot --headless --fixed-fps 60 --script tests/flow_slide_test.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const BEAM = preload("res://world/obstacles/lane_beam.tscn")
const Player = preload("res://features/player/runner.gd")
const Visual = preload("res://features/player/runner_animation.gd")

var failed := false
var game: Raid
var runner: Player
var visual: Visual
var camera: Camera3D
var hits := 0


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


func _start(hz: int, at: float) -> void:
	if is_instance_valid(game):
		game.free()
	Engine.physics_ticks_per_second = hz
	await process_frame
	game = MAIN.instantiate()
	game.preview_distance = at
	root.add_child(game)
	current_scene = game
	runner = game.runner
	visual = runner.get_node("Visual")
	camera = game.get_node("FollowCamera")
	game.course.set_physics_process(false)
	for chunk in game.course.chunks:
		chunk.clear_row()
	hits = 0
	runner.unprotected_hit.connect(func(_body: PhysicsBody3D, _normal: Vector3) -> void: hits += 1)
	await _frames(hz / 2)


func _beam(distance: float) -> StaticBody3D:
	var body := BEAM.instantiate() as StaticBody3D
	game.add_child(body)
	body.position = Vector3(runner.position.x, 0, runner.position.z - distance)
	return body


## Consecutive slides, the second one interrupting the recovery.
func _consecutive(hz: int, at: float) -> void:
	await _start(hz, at)
	var config := runner.movement
	var dt := 1.0 / hz
	var cruise := camera.position.y
	var lowest := cruise
	var camera_step := 0.0
	var joint_step := 0.0
	var difficulty := runner.difficulty_scale
	for gap: float in [config.slide_recovery_seconds + .25, .08, .4]:
		runner.command(&"slide")
		var sequence: Array[StringName] = []
		var low_ticks := 0
		var exit_ticks := 0
		var last_time := -1.0
		var previous: Array[Quaternion] = []
		for i in 22:
			previous.append(visual._skeleton.get_bone_pose_rotation(i))
		for tick in roundi((config.slide_seconds + gap) * hz):
			var z := runner.position.z
			var y := camera.position.y
			if tick == hz / 5:
				runner.command(&"slide")
			await physics_frame
			var speed := runner.running_speed
			_check(absf((z - runner.position.z) - speed * dt) < .01, "Unbroken forward travel")
			_check(runner.difficulty_scale >= difficulty, "Difficulty is preserved")
			_check(visual.position == Vector3.ZERO, "No visual root motion")
			camera_step = maxf(camera_step, absf(camera.position.y - y))
			lowest = minf(lowest, camera.position.y)
			for i in 22:
				var q := visual._skeleton.get_bone_pose_rotation(i)
				joint_step = maxf(joint_step, rad_to_deg(q.angle_to(previous[i])))
				previous[i] = q
			var sliding := runner.state == Player.State.SLIDING
			low_ticks += int(sliding)
			exit_ticks += int(visual.motion == &"SlideExit")
			_check(sliding == (visual.motion in [&"SlideEnter", &"SlideSustain"]), "Pose matches collision state")
			_check(runner.sliding.disabled != sliding and runner.standing.disabled == sliding, "One active collider")
			var time := visual.playback.get_current_play_position()
			if sequence.is_empty() or sequence.back() != visual.motion:
				sequence.append(visual.motion)
			elif visual.motion in Visual.SLIDES:
				_check(time > last_time, "Slide clock advances in " + visual.motion)
			last_time = time
		_check(absf(low_ticks * dt - config.slide_seconds) <= dt + .001, "Low profile lasts %.2f s" % (low_ticks * dt))
		_check(sequence.slice(0, 3) == Visual.SLIDES, "Single slide sequence %s" % [sequence])
		if gap > config.slide_recovery_seconds:
			_check(visual.is_striding() and absf(exit_ticks * dt - config.slide_recovery_seconds) <= dt + .001,
				"Recovery returns to the stride")
	await _frames(hz)
	_check(cruise - lowest > .15, "Camera lowers during the slide")
	_check(absf(camera.position.y - cruise) < .03, "Camera returns to the sprint framing")
	_check(camera_step * hz < 3.0, "Smooth camera travel")
	_check(joint_step * hz / 60.0 < 60.0, "Bounded joint rotation %.1f" % joint_step)
	print("%d Hz at %.0f m/s: camera drop %.3f m, step %.3f m, joint step %.1f deg" % [
		hz, runner.running_speed, cruise - lowest, camera_step, joint_step])


func _clearance(hz: int, at: float) -> void:
	await _start(hz, at)
	var config := runner.movement
	# This beam arrives just after the nominal sustain ends.
	var beam := _beam(runner.running_speed * (config.slide_seconds + .08) + 1.375)
	runner.command(&"slide")
	var held := 0.0
	for tick in hz * 2:
		await physics_frame
		if runner.state == Player.State.SLIDING:
			held = runner.slide_time()
		else:
			break
	_check(hits == 0 and held > config.slide_seconds + .05, "Sustain extends under a late beam")
	_check(runner.position.z < beam.position.z, "Stand only after clearing the beam")
	beam.free()
	await _frames(hz / 2)
	# A beam well beyond the look-ahead still counts as a failed slide.
	_beam(runner.running_speed * (config.slide_seconds + config.slide_lookahead_seconds + .3) + 1.375)
	runner.command(&"slide")
	for tick in hz * 2:
		await physics_frame
		if hits > 0:
			break
	_check(hits == 1, "No immunity beyond the slide window")


func _configured() -> void:
	await _start(60, 0)
	runner.movement = runner.movement.duplicate()
	runner.movement.slide_entry_seconds = .2
	runner.movement.slide_sustain_seconds = .6
	runner.movement.slide_recovery_seconds = .25
	runner.command(&"slide")
	runner.command(&"move_left")
	await _frames(10)
	_check(visual.motion == &"SlideEnter", "Configured entry")
	await _frames(36)
	_check(visual.motion == &"SlideSustain" and is_equal_approx(runner.position.x, -runner.lane_width),
		"Configured sustain across a lane change")
	await _frames(14)
	_check(visual.motion == &"SlideExit", "Configured recovery")
	await _frames(5)
	_check(visual.is_striding(), "Configured slide ends")
	runner.command(&"jump")
	await _frames(8)
	runner.command(&"slide")
	await _frames(2)
	_check(visual.motion == &"AirRollPrepare", "Airborne swipe stays an Air Roll")


func _run() -> void:
	_check(ResourceLoader.exists("res://assets/animations/slide.res"), "Original slide is preserved")
	for hz in [30, 60]:
		for at in [0.0, 10000.0]:
			await _consecutive(hz, at)
			await _clearance(hz, at)
	await _configured()
	game.free()
	print("Flow slide tests failed" if failed else "Flow slide tests passed")
	quit(1 if failed else 0)
