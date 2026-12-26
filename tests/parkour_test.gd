extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const Controller = preload("res://features/parkour/parkour_controller.gd")
const Player = preload("res://features/player/runner.gd")
const BOOST = preload("res://features/parkour/abilities/air_boost.tres")
const TIME = preload("res://features/parkour/abilities/time_shift.tres")
const SURGE = preload("res://features/parkour/abilities/combo_surge.tres")
var failed: bool = false
var controller: Controller
var player: Player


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


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _restart() -> void:
	_key(KEY_R)
	await scene_changed
	await _frames(3)
	controller = current_scene.get_node("Parkour")
	player = controller.player
	_check(controller.active == null and controller.energy == 100 and
			controller.cooldowns == [0.0, 0.0, 0.0] and controller.score.points == 0 and
			controller.score.combo == 0 and player.forward_scale == 1, "Reset")


func _run() -> void:
	var main := MAIN.instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(10)
	controller = main.get_node("Parkour")
	player = controller.player
	_check(not controller.activate(0) and controller.energy == 100, "Ground lock")
	_check(not controller.equip(1, controller.slot_one) and not controller.activate(3), "Slot checks")
	_key(KEY_SPACE)
	await _frames(3)
	_key(KEY_E)
	_check(controller.active == controller.slot_one and controller.energy == 85, "Air Spin cost")
	_check(not controller.activate(0) and not controller.activate(2), "Exclusive activation")
	await _frames(20)
	_check(not controller.active and controller.score.points == 100, "Spin completion")
	_check(is_equal_approx(controller.energy, 85.0 + 8.0 / 3.0), "Regeneration")
	_check(not controller.activate(0), "Cooldown lock")
	_key(KEY_F)
	_check(player.forward_scale > 1, "Dash")
	_key(KEY_X)
	_check(not controller.active and player.forward_scale == 1 and controller.cooldowns[1] == 5,
			"Cancel keeps cooldown")
	await _restart()
	player.command(&"jump")
	await _frames(38)
	_check(controller.activate(0), "Late spin")
	await _frames(13)
	_check(player.state == Player.State.RUNNING and not controller.active and
			controller.score.points == 0, "Landing cancels incomplete spin")
	await _restart()
	controller.energy = 1
	_check(not controller.activate(2) and controller.energy == 1, "Insufficient energy")
	controller.energy = 100
	await _frames(10)
	var button := current_scene.get_node("Overlay/AbilityHUD/Slots/Slot3") as Button
	var touch := InputEventScreenTouch.new()
	touch.position = button.get_global_rect().get_center()
	touch.pressed = true
	root.push_input(touch, true)
	touch.pressed = false
	root.push_input(touch, true)
	_check(controller.active == controller.slot_three, "Touch activation")
	await _frames(76)
	_check(player.state == Player.State.RUNNING and player.position.z < -13 and
			not controller.active and controller.score.points == 50, "Shield consumed on wall")
	_check(is_equal_approx(current_scene.get_node("Catcher").gap, 1.1), "Shield preserves lead")
	_check(player.get_collision_exceptions().is_empty(), "Release exception")
	await _restart()
	await _frames(53)
	_key(KEY_F)
	await _frames(roundi(controller.slot_two.duration * Engine.physics_ticks_per_second) + 1)
	_check(player.position.z < -16 and player.state == Player.State.RUNNING and
			player.forward_scale == 1, "Dash crossed wall")
	_check(is_equal_approx(current_scene.get_node("Catcher").gap, 1.1), "Dash preserves lead")
	await _restart()
	await _frames(71)
	_check(player.stumble_scale < 1.0 and player.state == Player.State.RUNNING, "Impact slows runner")
	# Isolate clean recovery from subsequent hazards.
	player.collision_mask = 1
	await _frames(720)
	_check(current_scene.get_node("Catcher").state == current_scene.get_node("Catcher").RunState.SAFE
			and is_equal_approx(current_scene.get_node("Catcher").gap, 1.1), "Clean running restores lead")
	await _restart()
	_check(controller.equip(0, BOOST) and controller.equip(1, TIME) and
			controller.equip(2, SURGE), "Alternate slots")
	player.command(&"jump")
	await _frames(15)
	_check(controller.activate(0) and player.velocity.y == 8, "Boost pulse")
	controller.cancel()
	_check(controller.activate(1) and is_equal_approx(player.forward_scale, 0.45), "Time Shift")
	controller.cancel()
	_check(controller.activate(2), "Surge")
	controller.reward_style(5)
	controller.reward_style(5)
	_check(controller.score.points == 30 and controller.score.combo == 2, "Surge combo")
	controller.cancel()
	controller.score.advance(3.0)
	_check(controller.score.combo == 0 and controller.score.points == 30, "Combo expiration")
	# Isolate the clock from course collisions.
	player.set_physics_process(false)
	await _frames(179)
	_check(controller.cooldowns[0] > 0, "Cooldown still active one tick before expiry")
	await _frames(1)
	_check(controller.cooldowns[0] == 0, "Cooldown expires at 180 physics ticks")
	await _restart()
	player.command(&"slide")
	await _frames(3)
	_check(not controller.activate(1), "Slide lock")
	await _frames(48)
	_check(controller.equip(1, TIME) and controller.activate(1), "Timed effect before stop")
	player.stop()
	_check(not controller.active and player.forward_scale == 1 and not controller.activate(2),
			"Stopped cleanup")
	await _restart()
	_key(KEY_F)
	await _restart()
	print("Parkour tests failed" if failed else "Parkour tests passed")
	quit(1 if failed else 0)
