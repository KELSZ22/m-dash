extends Control

const Manager = preload("res://features/loadout/loadout_manager.gd")
const Ability = preload("res://features/parkour/parkour_ability.gd")
signal restart_requested

@onready var shop: VBoxContainer = $Panel/Store
var pending: StringName
var manager: Manager
var draft: Array[Ability] = []
@onready var body: VBoxContainer = $Panel/Body
@onready var selectors: Array[OptionButton] = [$Panel/Body/E, $Panel/Body/F, $Panel/Body/Q]


func configure(loadout: Manager) -> void:
	manager = loadout
	$Open.text = "Loadout / " + manager.stances.equipped.display_name
	$Open.pressed.connect(open)
	body.get_node("Stance").item_selected.connect(_select)
	body.get_node("Apply").pressed.connect(_apply)
	body.get_node("Shop").pressed.connect(_open_shop)
	shop.get_node("Back").pressed.connect(_back)
	shop.get_node("Buy").pressed.connect(_buy)
	for item: Resource in Array(manager.catalog) + Array(manager.stances.catalog):
		if item.unlock_cost <= 0:
			continue
		var button := Button.new()
		button.name = item.id
		button.custom_minimum_size.y = 92
		button.add_theme_font_size_override("font_size", 26)
		button.pressed.connect(_preview.bind(item.id))
		shop.get_node("Items").add_child(button)
	body.get_node("Back").pressed.connect(close)
	for index in 3:
		var selector := selectors[index]
		selector.item_selected.connect(_choose.bind(index))
		var prefix := String(selector.name) + "     "
		selector.add_item(prefix + "Empty")
		for ability in manager.catalog:
			selector.add_item(prefix + ability.display_name + "   /   %d energy" % ability.energy_cost)
			if ability.minimum_airtime > 0.0:
				selector.set_item_tooltip(selector.item_count - 1,
					"Jump first, then activate early in the air to complete the stunt.")
	for control in [body.get_node("Stance"), selectors[0], selectors[1], selectors[2]]:
		var popup: PopupMenu = control.get_popup()
		popup.add_theme_font_size_override("font_size", 26)
		popup.add_theme_constant_override("v_separation", 32)


func open() -> void:
	draft.assign(manager.slots)
	$Panel.show()
	get_tree().paused = true
	_refresh()


func close() -> void:
	if not manager.path.is_empty() and not manager.save_selection():
		push_warning("Could not save stance preview")
	_resume()


func _resume() -> void:
	$Panel.hide()
	get_tree().paused = false


func _select(index: int) -> void:
	manager.stances.select(manager.stances.catalog[index].id)
	_refresh()


func _choose(item: int, index: int) -> void:
	draft[index] = manager.catalog[item - 1] if item else null
	_refresh()


func _refresh() -> void:
	var stances := manager.stances
	var stance := stances.selected
	var picker := body.get_node("Stance") as OptionButton
	picker.clear()
	for option in stances.catalog:
		var status := "Owned" if stances.owned.has(option.id) else "Locked"
		if option == stances.equipped:
			status = "Equipped"
		picker.add_item(option.display_name + "   /   " + status)
	picker.select(stances.catalog.find(stance))
	var details := "Air style %d%%   /   Other abilities %d%%\n" % [
			roundi(100 * stance.aerial_style), roundi(100 * stance.ability_style)]
	details += "Energy regen %d%%   /   Cooldown %d%%\nCombo time %.2f s" % [
			roundi(100 * stance.regeneration), roundi(100 * stance.cooldown), 3 * stance.combo_window]
	body.get_node("Details").text = details
	body.get_node("Details").modulate = stance.color
	body.get_node("Shop").text = "Shop    /    %d coins" % manager.wallet.coins
	for i in 3:
		var selector := selectors[i]
		selector.select(manager.catalog.find(draft[i]) + 1)
		for j in manager.catalog.size():
			var ability := manager.catalog[j]
			var locked := not manager.owns(ability.id)
			var suffix := "Locked" if locked else "%d energy" % ability.energy_cost
			selector.set_item_text(j + 1, "%s     %s   /   %s" % [selector.name, ability.display_name, suffix])
			selector.set_item_disabled(j + 1, locked or not stance.compatible(ability.id))
	var error := manager.validate(stance, draft)
	body.get_node("Message").text = error if error else "Changes start a new run."
	body.get_node("Apply").disabled = not error.is_empty()


func _open_shop() -> void:
	body.hide()
	shop.show()
	pending = &""
	shop.get_node("Balance").text = "%d coins     /     %d XP" % [manager.wallet.coins, manager.wallet.xp]
	for item: Resource in Array(manager.catalog) + Array(manager.stances.catalog):
		if item.unlock_cost <= 0:
			continue
		var button := shop.get_node("Items/" + String(item.id)) as Button
		button.disabled = manager.owns(item.id)
		var price := "Owned" if button.disabled else "%d coins" % item.unlock_cost
		var kind := "Ability" if item is Ability else "Stance"
		button.text = "%s    /    %s    /    %s" % [kind, item.display_name, price]
	shop.get_node("Buy").disabled = true
	shop.get_node("Buy").text = "Choose an item"
	shop.get_node("Notice").text = "Collect gold coins in Raid. Each pickup earns 1 coin and 1 XP. Purchases are permanent on this profile."


func _preview(id: StringName) -> void:
	var item: Resource = manager.find(id)
	if not item:
		item = manager.stances.find(id)
	pending = id
	var left: int = manager.wallet.coins - item.unlock_cost
	var buy := shop.get_node("Buy") as Button
	buy.disabled = left < 0
	buy.text = "Buy %s for %d coins" % [item.display_name, item.unlock_cost]
	var detail := "Balance after purchase: %d coins." % left if left >= 0 else "Need %d more coins." % -left
	var stats: String
	if item is Ability:
		stats = "%d energy / %.1fs cooldown / %.1fs duration" % [item.energy_cost, item.cooldown, item.duration]
	else:
		stats = "Energy recovery %d%% / Cooldown %d%% / Combo %.2fs" % [
				roundi(item.regeneration * 100), roundi(item.cooldown * 100), item.combo_window * 3]
	shop.get_node("Notice").text = stats + "\n" + detail


func _buy() -> void:
	if manager.purchase(pending):
		_open_shop()
		shop.get_node("Notice").text = "Purchased. Return to Loadout to equip."
	else:
		shop.get_node("Notice").text = "Purchase failed. No coins spent."


func _back() -> void:
	shop.hide()
	body.show()
	_refresh()


func _apply() -> void:
	if not manager.commit(draft):
		body.get_node("Message").text = "Could not save loadout."
		return
	_resume()
	restart_requested.emit()
