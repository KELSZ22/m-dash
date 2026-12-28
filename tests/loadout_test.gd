extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const Manager = preload("res://features/loadout/loadout_manager.gd")
const Controller = preload("res://features/parkour/parkour_controller.gd")
const Ability = preload("res://features/parkour/parkour_ability.gd")
var failed := false


func _initialize() -> void:
	Raid.save_path = "res://.godot/test_loadout_%d.json" % Time.get_ticks_usec()
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func _run() -> void:
	var game := MAIN.instantiate() as Raid
	root.add_child(game)
	current_scene = game
	await process_frame
	var manager := game.loadout
	var stances := manager.stances
	var menu := game.get_node("Overlay/Loadout")
	var body := menu.get_node("Panel/Body")
	var original := game.runner.movement
	_check(stances.owned.size() == 3 and stances.equipped.id == &"rookie", "Missing save fallback")
	_check(not stances.select(&"missing") and not stances.unlock(&"missing"), "Unknown ID")
	_check(not manager.commit([]), "Slot count")
	var duplicate: Array[Ability] = [manager.catalog[0], manager.catalog[0], null]
	_check(not manager.commit(duplicate), "Duplicate slots")
	menu.get_node("Open").pressed.emit()
	_check(paused and menu.get_node("Panel").visible, "Menu open")
	body.get_node("Stance").item_selected.emit(1)
	body.get_node("Back").pressed.emit()
	var preview := Manager.new(Raid.save_path)
	preview.restore([])
	_check(not paused and preview.stances.selected.id == &"freestyler" and
			preview.stances.equipped.id == &"rookie", "Preview saved separately")
	menu.get_node("Open").pressed.emit()
	body.get_node("Stance").item_selected.emit(3)
	_check(stances.selected.id == &"phantom" and not stances.equip() and
			not manager.commit(manager.slots), "Locked preview")
	for i in 160:
		manager.wallet.collect()
	body.get_node("Shop").pressed.emit()
	var shop := menu.get_node("Panel/Store")
	shop.get_node("Items/phantom").pressed.emit()
	shop.get_node("Buy").pressed.emit()
	shop.get_node("Items/time_shift").pressed.emit()
	shop.get_node("Buy").pressed.emit()
	shop.get_node("Back").pressed.emit()
	_check(manager.wallet.coins == 75 and manager.wallet.xp == 160, "Shop costs")
	_check(stances.owned.has(&"phantom") and not manager.purchase(&"phantom"), "Unlock")
	_check(body.get_node("Apply").disabled and not manager.commit(manager.slots), "Incompatible")
	body.get_node("Q").item_selected.emit(5)
	_check(not body.get_node("Apply").disabled, "Valid replacement")
	body.get_node("Apply").pressed.emit()
	if paused:
		_fail_save()
		return
	await scene_changed
	game = current_scene as Raid
	_check(game.loadout.wallet.coins == 75 and game.loadout.wallet.xp == 160, "Balance restored")
	var controller := game.get_node("Parkour") as Controller
	_check(game.runner.movement == original and controller.stance.id == &"phantom" and
			controller.slots[2].id == &"time_shift", "Restore into Raid")
	_check(game.get_node("StanceVisual").profile == controller.stance, "Animation profile")
	var model := game.runner.get_node("Visual/Model/Athlete/Skeleton3D/Body") as MeshInstance3D
	var watch := model.get_active_material(1) as StandardMaterial3D
	_check(watch != null and watch.emission.is_equal_approx(controller.stance.color)
			and watch.emission_texture != null and model.get_surface_override_material(0) == null,
			"Stance tints the watch display and leaves the outfit intact")
	_check(not controller.equip(2, manager.find(&"flow_shield")), "Controller compatibility")
	_check(controller.activate(1) and is_equal_approx(controller.cooldowns[1], 4.5), "Cooldown")
	controller.cancel()
	controller._physics_process(1.0)
	_check(is_equal_approx(controller.energy, 77.2), "Regen")
	controller._physics_process(5.0)
	manager = game.loadout
	var choices: Array[Ability] = [manager.catalog[0], null, manager.catalog[4]]
	for stance in manager.stances.catalog:
		manager.stances.select(stance.id)
		if not manager.stances.owned.has(stance.id):
			_check(manager.purchase(stance.id), "Unlock remaining stance")
		choices[2] = manager.catalog[4] if stance.compatible(&"time_shift") else null
		_check(manager.commit(choices) and manager.apply(controller), "Equip " + stance.display_name)
		_check(controller.slots[1] == null and controller.stance == stance, "Slot clearing")
		_check(is_equal_approx(controller.score.window, 3 * stance.combo_window), "Combo window")
		game.runner.state = game.runner.State.AIRBORNE
		controller.score.combo = 0
		var before := controller.score.points
		_check(controller.activate(0), "Air ability")
		controller._physics_process(3.0)
		_check(controller.score.points - before == roundi(100 * stance.aerial_style), "Style")
	var loaded := Manager.new(Raid.save_path)
	loaded.restore([])
	_check(loaded.stances.owned.size() == 5 and loaded.stances.selected.id == &"flow_master"
			and loaded.slots[1] == null, "Round trip")
	for invalid in ["{", '{"version":99}', '{"version":1,"slots":[1,2,3],"owned":[],"selected":"rookie","equipped":"rookie"}']:
		var file := FileAccess.open(Raid.save_path, FileAccess.WRITE)
		file.store_string(invalid)
		file.close()
		loaded = Manager.new(Raid.save_path)
		loaded.restore([])
		_check(loaded.stances.equipped.id == &"rookie" and loaded.stances.owned.size() == 3,
				"Corrupt save fallback")
	DirAccess.remove_absolute(Raid.save_path)
	print("Loadout tests failed" if failed else "Loadout tests passed")
	quit(1 if failed else 0)


func _fail_save() -> void:
	push_error("Menu did not apply")
	quit(1)
