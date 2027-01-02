## godot --headless --fixed-fps 60 --script tests/raid_hud_test.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Session = preload("res://modes/raid/session.tscn")
const Counters = preload("res://ui/hud/raid_counters.gd")
var failed := false


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _check(ok: bool, description: String) -> void:
	if not ok:
		failed = true
		push_error(description)


func _tap(button: Button) -> void:
	var event := InputEventScreenTouch.new()
	event.position = button.get_global_rect().get_center()
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)


func _escape() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.physical_keycode = KEY_ESCAPE
	for down in [true, false]:
		event.pressed = down
		root.push_input(event, true)


func _run() -> void:
	var game := Session.instantiate() as Raid
	game.get_node("Opening").settings_path = ""
	root.add_child(game)
	current_scene = game
	var overlay := game.get_node("Overlay")
	var menu := overlay.get_node("Pause/Menu") as ColorRect
	var counters := overlay.get_node("Counters") as Counters
	var parkour := game.get_node("Parkour") as ParkourController
	var dash := overlay.get_node("AbilityHUD/Slots/Slot2") as Button
	var camera := game.get_node("FollowCamera") as Camera3D
	await process_frame
	_escape()
	await physics_frame
	_check(camera.current and not paused, "Escape skips the intro without pausing")
	for resolution in [Vector2i(720, 1280), Vector2i(720, 1600)]:
		root.size = resolution
		await process_frame
		await physics_frame
		var screen := root.get_visible_rect()
		var slots := overlay.get_node("AbilityHUD/Slots") as Control
		_check(screen.size.is_equal_approx(Vector2(resolution)), "Portrait resolution")
		_check(counters.size.x == screen.size.x and screen.encloses(slots.get_global_rect()),
			"Counters and skills fit %s" % resolution)
		_check(slots.position.x > screen.size.x * .8, "Skills leave the center open")
		var feet := camera.unproject_position(game.runner.global_position).y
		var head := camera.unproject_position(game.runner.global_position + Vector3.UP * 1.8).y
		var span := (feet - head) / screen.size.y
		_check(span > .40 and span < .54 and feet / screen.size.y > .8 and feet < screen.size.y,
			"Close portrait framing at %s" % resolution)
	_check(Counters.grouped(1234567) == "1,234,567", "Grouped distance and coins")
	game._on_coin(game.runner)
	_check(counters._balance == str(game.loadout.wallet.coins) and game.coins > 0, "Wallet pickup")
	_check(counters._energy == "100/100", "Initial energy")
	_tap(overlay.get_node("Pause/Toggle"))
	_check(paused and menu.visible, "Tap pause")
	var at := game.runner.position
	for tick in 5:
		await physics_frame
	_check(game.runner.position == at, "Pause freezes the runner")
	_tap(menu.get_node("Options/Resume"))
	_check(not paused and not menu.visible, "Tap resume")
	_escape()
	_check(paused and menu.visible, "Escape pauses")
	_tap(menu.get_node("Options/Loadout"))
	_check(paused and not menu.visible and overlay.get_node("Loadout/Panel").visible, "Loadout from pause")
	overlay.get_node("Loadout").close()
	_check(not paused and overlay.get_node("Pause/Toggle").visible, "Close loadout")
	_tap(dash)
	_check(parkour.active == parkour.slots[1] and counters._energy == "70/100", "Dash spends displayed energy")
	_tap(overlay.get_node("AbilityHUD/Cancel"))
	_check(not parkour.active and dash.disabled, "Cancel preserves cooldown")
	for tick in 15:
		await physics_frame
	_check(counters._energy != "70/100" and counters._energy != "100/100", "Regeneration updates energy")
	game.runner.stop()
	_check(not overlay.get_node("Pause").visible and not overlay.get_node("AbilityHUD").visible, "Stopped HUD")
	_check(overlay.get_node("Loadout/Open").visible, "Results retain loadout access")
	print("Raid HUD failed" if failed else "Raid HUD passed")
	quit(int(failed))
