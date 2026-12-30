## godot --headless --fixed-fps 60 --script tests/sprint_lab_test.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Main = preload("res://modes/raid/main.tscn")
const Lab = preload("res://features/difficulty/sprint_lab.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const Follow = preload("res://features/camera/follow_camera.gd")
const Movement = preload("res://features/player/default_movement.tres")
const Chase = preload("res://features/camera/portrait_chase.tres")
const HAZARDS := [preload("res://world/obstacles/wall.tscn"),
	preload("res://world/obstacles/lane_hurdle.tscn"), preload("res://world/obstacles/lane_beam.tscn")]
var game: Raid
var lab: Lab
var visual: Visual
var camera: Follow
var failed := false


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failed = true


func _frames(n: int) -> void:
	for tick in n:
		await physics_frame


func _start(enabled := true, at := 0.0) -> void:
	if game:
		game.free()
		await process_frame
	game = Main.instantiate()
	game.sprint_lab = enabled
	game.preview_distance = at
	game.loadout.path = "res://.godot/sprint_lab_unused.json"
	root.add_child(game)
	current_scene = game
	if enabled:
		_check(game.loadout.path.is_empty(), "Tuning runs cannot write records")
	game.loadout.path = ""
	lab = game.get_node_or_null("Overlay/SprintLab") as Lab
	visual = game.runner.get_node("Visual")
	camera = game.get_node("FollowCamera")
	game.runner.collision_mask = 1
	await _frames(3)


func _key(code: Key, times := 1) -> void:
	for i in times:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = true
		root.push_input(event)
		event = event.duplicate()
		event.pressed = false
		root.push_input(event)


## Ramp through the director and measure the planted ankle in world space.
func _ramp(ticks: int, label: String) -> void:
	var player := game.runner
	var step := game.difficulty.config.acceleration / Engine.physics_ticks_per_second
	var speed := -player.velocity.z
	var time := visual.playback.get_current_play_position()
	var length := visual.playback.get_current_length()
	var support := -1
	var plant := Vector3.ZERO
	var drift := 0.0
	var samples := 0
	for tick in ticks:
		await physics_frame
		var now := -player.velocity.z
		_check(absf(now - speed) <= step + .001, "Acceleration limit in " + label)
		speed = now
		var next := visual.playback.get_current_play_position()
		var advance := fposmod(next - time, length)
		_check(visual.is_striding() and absf(advance - visual.playback_rate / Engine.physics_ticks_per_second) < .002,
			"Continuous stride in " + label)
		_check(absf(visual.cadence_for(now) * length - visual.playback_rate) < .001, "Cadence follows pace in " + label)
		time = next
		var cycle := time / length
		var leg := 1 if cycle >= .5 else 0
		var t := visual.Step.contact_phase(fposmod(cycle, .5), visual._support_ratio(player.get_real_velocity()))
		if t < visual.Step.SUPPORT:
			var ankle: Vector3 = visual._skeleton.global_transform * visual._bone_pose(visual._legs[leg].z).origin
			if support == leg:
				drift = maxf(drift, ankle.distance_to(plant))
				samples += 1
			else:
				plant = ankle
			support = leg
		else:
			support = -1
	_check(samples > 0 and drift < .005, "Planted foot in %s (%.4f m)" % [label, drift])
	print("%s: reached %.1f m/s, %d support samples, peak drift %.2f mm" % [label, speed, samples, drift * 1000.0])


func _controls() -> void:
	await _start(false)
	_check(lab == null and game.runner.movement == Movement and camera.profile == Chase,
		"Lab is absent unless requested")
	await _start()
	_check(lab != null, "Lab opens in debug builds")
	if lab == null:
		return
	var defaults := lab.values()
	for index in Lab.LABELS.size():
		var limits: Vector3 = Lab.LIMITS[index]
		_key(KEY_MINUS)
		_check(is_equal_approx(lab.values()[index], defaults[index] - limits.z), "Adjust " + Lab.LABELS[index])
		_key(KEY_BRACKETRIGHT)
	_check(Movement.speed == defaults[Lab.Setting.BASE] and Chase.camera_height == defaults[Lab.Setting.HEIGHT]
		and Raid.Director.DEFAULT.maximum_speed == defaults[Lab.Setting.MAXIMUM], "Shared resources stay untouched")
	var tuned := lab.values()
	_key(KEY_F4)
	_check(lab.values() == defaults, "Compare against defaults")
	_key(KEY_F4)
	_check(lab.values() == tuned, "Return to tuned values")
	_key(KEY_F3)
	_key(KEY_EQUAL)
	_check(not lab.visible and lab.values() == tuned, "Hidden lab ignores tuning keys")
	_key(KEY_F3)
	await _start()
	_check(lab.values() == tuned and is_equal_approx(game.runner.running_speed, game.difficulty.speed_at(0)),
		"Tuned values survive a restart")
	await _frames(30)
	_check(absf(camera.position.z - game.runner.position.z - tuned[Lab.Setting.DISTANCE]) < .03
		and absf(camera.position.y - tuned[Lab.Setting.HEIGHT]) < .02, "Camera applies tuned framing")
	_key(KEY_BACKSPACE)
	_check(lab.values() == defaults, "Reset")
	await _frames(30)
	_key(KEY_EQUAL, 20)
	_check(lab.values()[Lab.Setting.BASE] == Lab.LIMITS[Lab.Setting.BASE].y, "Upper limit")
	await _ramp(60, "Base speed ramp")
	_key(KEY_BRACKETLEFT)
	_key(KEY_EQUAL, 30)
	await _ramp(80, "Difficulty ramp")
	_check(is_equal_approx(game.difficulty.speed, defaults[Lab.Setting.MAXIMUM]), "Multiplier respects the cap")
	_key(KEY_BRACKETRIGHT)
	_key(KEY_BRACKETRIGHT, 2)
	_key(KEY_MINUS, 10)
	await _ramp(120, "Slower stride rate")
	_key(KEY_BACKSPACE)


func _collisions() -> void:
	for scene: PackedScene in HAZARDS:
		for offset: float in [0.0, .13, .29]:
			await _start(false, 10000)
			var player := game.runner
			player.collision_mask = 3
			var body := scene.instantiate() as StaticBody3D
			game.add_child(body)
			body.position = Vector3(0, 0, player.position.z - 6.0 - offset)
			var hits := [0]
			player.hazard_contact.connect(func(_body: PhysicsBody3D) -> void: hits[0] += 1)
			await _frames(30)
			_check(hits[0] == 1, "Collision at top speed with " + scene.resource_path.get_file())


func _run() -> void:
	await _controls()
	await _collisions()
	game.free()
	print("Sprint lab tests failed" if failed else "Sprint lab tests passed")
	quit(1 if failed else 0)
