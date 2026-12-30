extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const Manager = preload("res://features/loadout/loadout_manager.gd")
const Store = preload("res://core/save/loadout_store.gd")
var failed := false


func _initialize() -> void:
	Raid.save_path = "res://.godot/test_wallet_%d.json" % Time.get_ticks_usec()
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func _run() -> void:
	var game := MAIN.instantiate() as Raid
	root.add_child(game)
	current_scene = game
	var manager := game.loadout
	_check(manager.wallet.coins == 0 and manager.wallet.abilities.size() == 4
			and manager.owns(&"front_flip"), "New wallet includes free Front Flip")
	_check(not manager.purchase(&"air_boost") and not manager.purchase(&"unknown"), "Reject")
	var draft := manager.slots.duplicate()
	draft[0] = manager.find(&"air_boost")
	_check(not manager.commit(draft), "Locked ability")
	var row := 0
	for tick in 700:
		await physics_frame
		var chunk := game.course.chunks[row]
		if game.runner.lane != chunk.row.lane:
			game.runner.command(&"move_left" if game.runner.lane > chunk.row.lane else &"move_right")
		if game.runner.position.z < chunk.position.z - chunk.ROW_OFFSET - 2.0:
			row += 1
		if game.coins == 15:
			break
	_check(game.coins == 15 and manager.wallet.coins == 15 and manager.wallet.xp == 15, "Pickup credit")
	game.runner.stop()
	var loaded := Manager.new(Raid.save_path)
	loaded.restore([])
	_check(loaded.wallet.coins == 15 and loaded.wallet.xp == 15, "Collision checkpoint")
	manager.path = ""
	_check(not manager.purchase(&"air_boost") and not manager.owns(&"air_boost") and
			manager.wallet.coins == 15, "Failed save rollback")
	manager.path = Raid.save_path
	_check(manager.purchase(&"air_boost") and manager.wallet.coins == 0, "Exact balance")
	_check(not manager.purchase(&"air_boost") and manager.commit(draft), "Ownership")
	game.get_node("Overlay/Restart").pressed.emit()
	await scene_changed
	game = current_scene as Raid
	_check(game.coins == 0 and game.loadout.wallet.coins == 0 and game.loadout.wallet.xp == 15
			and game.get_node("Parkour").slots[0].id == &"air_boost", "Reload purchase")
	var data := Store.read(Raid.save_path)
	data.coins = -1
	Store.write(Raid.save_path, data)
	loaded = Manager.new(Raid.save_path)
	loaded.restore([])
	_check(loaded.wallet.coins == 0 and not loaded.owns(&"air_boost"), "Invalid balance")
	var legacy := FileAccess.open(Raid.save_path, FileAccess.WRITE)
	legacy.store_string(JSON.stringify({"version": 1, "owned": ["phantom"],
			"selected": "phantom", "equipped": "phantom",
			"slots": ["air_boost", "time_shift", "combo_surge"]}))
	legacy.close()
	loaded = Manager.new(Raid.save_path)
	loaded.restore([])
	_check(loaded.wallet.abilities.size() == 7 and loaded.stances.equipped.id == &"phantom"
			and loaded.slots[0].id == &"air_boost" and loaded.save_selection(), "Legacy migration")
	_check(Store.read(Raid.save_path).version == 2, "New version")
	DirAccess.remove_absolute(Raid.save_path)
	print("Economy tests failed" if failed else "Economy tests passed")
	quit(1 if failed else 0)
