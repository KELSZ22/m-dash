class_name LoadoutManager
extends RefCounted

const Stances = preload("res://features/stances/stance_manager.gd")
const Ability = preload("res://features/parkour/parkour_ability.gd")
const Controller = preload("res://features/parkour/parkour_controller.gd")
const Store = preload("res://core/save/loadout_store.gd")
const Wallet = preload("res://features/shop/player_wallet.gd")
signal purchased(id: StringName)
signal saved

var records := preload("res://features/scoring/style_records.gd").new()
var wallet := Wallet.new()

var stances := Stances.new()
var catalog: Array[Ability] = [
	preload("res://features/parkour/abilities/air_spin.tres"),
	preload("res://features/parkour/abilities/phantom_dash.tres"),
	preload("res://features/parkour/abilities/flow_shield.tres"),
	preload("res://features/parkour/abilities/air_boost.tres"),
	preload("res://features/parkour/abilities/time_shift.tres"),
	preload("res://features/parkour/abilities/combo_surge.tres"),
	preload("res://features/parkour/abilities/front_flip.tres")]
var slots: Array[Ability] = []
var path: String


func _init(save_path: String = "user://loadout.json") -> void:
	path = save_path
	slots.assign(catalog.slice(0, 3))
	for ability in catalog:
		if ability.unlock_cost == 0:
			wallet.abilities.append(ability.id)


func find(id: StringName) -> Ability:
	for ability in catalog:
		if ability.id == id:
			return ability
	return null


func validate(stance: Stances.Stance, choices: Array[Ability]) -> String:
	if not stance or not stances.owned.has(stance.id):
		return "Unlock this stance first."
	if choices.size() != 3:
		return "Expected three slots."
	var seen: Array[StringName] = []
	for ability in choices:
		if not ability:
			continue
		if not catalog.has(ability) or not ability.effect or ability.duration <= 0:
			return "Unknown ability."
		if not wallet.abilities.has(ability.id):
			return "Buy %s in the shop first." % ability.display_name
		if not stance.compatible(ability.id):
			return "%s cannot use %s." % [stance.display_name, ability.display_name]
		if seen.has(ability.id):
			return "Choose each ability only once."
		seen.append(ability.id)
	return ""


func restore(defaults: Array[Ability]) -> void:
	if validate(stances.equipped, defaults).is_empty():
		slots.assign(defaults)
	var data := Store.read(path)
	records.restore(data.get("style_leaders", []))
	records.restore_run(data.get("last_run"))
	if not data.get("owned") is Array or not data.get("slots") is Array:
		return
	if not data.get("equipped") is String or not data.get("selected") is String:
		return
	if data.slots.size() != 3:
		return
	var choices: Array[Ability] = []
	for id: Variant in data.slots:
		if not id is String or (id != "" and not find(id)):
			return
		choices.append(find(id))
	var stance := stances.find(data.equipped)
	if not stance or not stances.find(data.selected):
		return
	var restored := Wallet.new()
	if data.version == 2:
		if not restored.restore(data) or not data.get("abilities") is Array:
			return
	for ability in catalog:
		if data.version == 1 or ability.unlock_cost == 0 or data.abilities.has(String(ability.id)):
			restored.abilities.append(ability.id)
	var old_wallet := wallet
	wallet = restored
	var previous := stances.owned.duplicate()
	for id: Variant in data.owned:
		if id is String and stances.find(id) and not stances.owned.has(StringName(id)):
			stances.owned.append(id)
	if not validate(stance, choices).is_empty():
		wallet = old_wallet
		stances.owned = previous
		return
	stances.select(stance.id)
	stances.equip()
	stances.select(data.selected)
	slots.assign(choices)


func save_selection() -> bool:
	return _write(stances.equipped.id, slots, stances.owned)


func flush() -> bool:
	return (not wallet.dirty and not records.dirty) or save_selection()


func _write(equipped: StringName, choices: Array[Ability], owned: Array[StringName],
		price: int = 0, added: StringName = &"") -> bool:
	var ids: Array[String] = []
	for ability in choices:
		ids.append(String(ability.id) if ability else "")
	var abilities := wallet.abilities.duplicate()
	if added != &"":
		abilities.append(added)
	var ok := Store.write(path, {"owned": owned, "selected": stances.selected.id,
			"equipped": equipped, "slots": ids, "coins": wallet.coins - price,
			"xp": wallet.xp, "abilities": abilities, "style_leaders": records.leaders,
			"last_run": records.serialized_run()})
	if ok:
		records.dirty = false
		wallet.dirty = false
	return ok


func owns(id: StringName) -> bool:
	return stances.owned.has(id) or wallet.abilities.has(id)


func purchase(id: StringName) -> bool:
	var stance := stances.find(id)
	var ability := find(id)
	if owns(id) or (not stance and not ability):
		return false
	var price := stance.unlock_cost if stance else ability.unlock_cost
	if not wallet.can_buy(price):
		return false
	# Persist the debit and grant together before publishing the change.
	var owned := stances.owned.duplicate()
	if stance:
		owned.append(id)
	if not _write(stances.equipped.id, slots, owned, price, id if ability else &""):
		return false
	wallet.coins -= price
	if ability:
		wallet.abilities.append(id)
	else:
		stances.unlock(id)
	wallet.changed.emit()
	purchased.emit(id)
	return true


func commit(choices: Array[Ability]) -> bool:
	if not validate(stances.selected, choices).is_empty() or not _write(stances.selected.id, choices, stances.owned):
		return false
	slots.assign(choices)
	stances.equip()
	saved.emit()
	return true


func apply(controller: Controller) -> bool:
	if controller.active or controller.ramp_pending() or not validate(stances.equipped, slots).is_empty():
		return false
	for left in controller.cooldowns:
		if left > 0:
			return false
	controller.stance = stances.equipped
	controller.score.window = controller.score.WINDOW * controller.stance.combo_window
	for i in 3:
		controller.equip(i, null)
	for i in 3:
		if not controller.equip(i, slots[i]):
			return false
	return true
