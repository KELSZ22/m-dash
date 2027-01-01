## godot --headless --fixed-fps 60 --script tests/raid_opening_test.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Opening = preload("res://modes/raid/raid_opening.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const SESSION = preload("res://modes/raid/session.tscn")
var failed := false
var game: Raid
var intro: Opening
var visual: Visual
var settings := "res://.godot/test_camera_%s.cfg" % Time.get_ticks_usec()


func _initialize() -> void:
	Raid.save_path = ""
	# Scene reload must also use this isolated preference file.
	node_added.connect(func(node: Node) -> void:
		if node is Opening:
			node.settings_path = settings
	)
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		failed = true
		push_error(message)


func _start() -> void:
	if game:
		game.free()
	game = SESSION.instantiate()
	intro = game.get_node("Opening")
	root.add_child(game)
	current_scene = game
	visual = game.runner.get_node("Visual")


func _frames(count: int) -> void:
	for tick in count:
		await physics_frame


func _run() -> void:
	_check(ProjectSettings.get_setting("application/run/main_scene") == SESSION.resource_path,
		"Launch through the cinematic session")
	_start()
	var runner := game.runner
	var hud := game.get_node("Overlay") as CanvasLayer
	var input := game.get_node("RunnerInput")
	var parkour := game.get_node("Parkour") as ParkourController
	_check(intro.current and intro.active and not hud.visible, "First frame opens on the runner")
	_check(not input.can_process() and not parkour.can_process(), "Input lock")
	var action := InputEventAction.new()
	action.action = &"ability_two"
	action.pressed = true
	root.push_input(action)
	var start := runner.position
	_check(visual.motion == &"Run" and runner.velocity.z < 0, "Already running on the first frame")
	var skeleton := visual.body.get_parent() as Skeleton3D
	var ankle := skeleton.find_bone("Foot.L")
	var plant := skeleton.global_transform * visual._bone_pose(ankle).origin
	await _frames(4)
	var contact := skeleton.global_transform * visual._bone_pose(ankle).origin
	_check(absf(contact.z - plant.z) < .006, "Support foot stays planted relative to the moving roof")
	await _frames(29)
	_check(runner.position.z < start.z - 2.5 and not parkour.active, "Moving before the reveal with abilities locked")
	paused = true
	var pose := intro.transform
	await _frames(6)
	_check(intro.transform == pose, "Pause freezes opening")
	paused = false
	await _frames(48)
	_check(intro.position.y > 1.4 and intro.position.z < runner.position.z, "Three-quarter reveal")
	await _frames(40)
	_check(visual.motion == &"Run" and absf(-runner.velocity.z - runner.movement.speed) < .01,
		"Actual forward acceleration and Run playback")
	_check(absf(visual.playback_rate - visual.cadence_for(-runner.velocity.z) * visual.motion_library.get_animation(&"Run").length) < .001,
		"Cadence matches velocity")
	_check(absf(intro.position.x) > 1.6 and not hud.visible, "Alongside the runner")
	await _frames(59)
	var last_phase := visual.playback.get_current_play_position()
	var last_offset := intro.position - runner.position
	_check(intro.active, "Full opening lasts three seconds")
	await _frames(1)
	_check(not intro.active and intro.chase.current and hud.visible, "Chase and HUD take over")
	_check(input.can_process() and parkour.can_process(), "Controls restored")
	_check(absf(runner.position.z) < .02 and is_equal_approx(runner.forward_scale, 1.0),
		"Full obstacle lead-in preserved")
	_check((intro.chase.position - runner.position).distance_to(last_offset) < .04,
		"Seamless camera handoff")
	var phase := visual.playback.get_current_play_position()
	var length := visual.motion_library.get_animation(&"Run").length
	_check(absf(fposmod(phase - last_phase, length) - visual.playback_rate / 60.0) < .002,
		"Run never resets at handoff")
	# Exercise the actual restart signal without writing user preferences.
	game.get_node("Overlay/Restart").pressed.emit()
	await scene_changed
	game = current_scene
	intro = game.get_node("Opening")
	_check(intro.retry and intro.active, "Restart selects the shorter shot")
	await _frames(31)
	_check(not intro.active and intro.chase.current, "Retry takes less than half a second")
	_start()
	await _frames(3)
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	root.push_input(key)
	await _frames(4)
	_check(not intro.active and game.runner.is_on_floor(), "Skip key does not also jump")
	# A dash through the first wall must never collapse the chase arm.
	for tick in 240:
		if game.runner.position.z <= 6.0:
			break
		await physics_frame
	game.runner.command(&"move_right")
	_check(game.get_node("Parkour").activate(1), "Start protected pass")
	for tick in 48:
		await physics_frame
		_check(intro.chase._arm_fraction > .99, "Bypassed wall stays out of the lens")
	_check(game.runner.position.z < -8.0 and game.get_node("Catcher").failures == 0, "Crossed the stairwell")
	_start()
	intro.get_node("Controls/Skip").pressed.emit()
	await process_frame
	_check(intro.chase.current, "Skip button")
	intro._set_reduced_motion(true)
	_start()
	_check(not intro.active and intro.chase.current and intro.chase.reduced_motion,
		"Reduced motion persists and bypasses the opening")
	game.runner.collision_mask = 1
	var base := intro.chase.fov
	game.get_node("Parkour").activate(1)
	await _frames(22)
	_check(is_equal_approx(intro.chase.fov, base), "Reduced motion suppresses boost zoom")
	DirAccess.remove_absolute(settings)
	print("Opening tests failed" if failed else "Opening tests passed")
	quit(1 if failed else 0)
