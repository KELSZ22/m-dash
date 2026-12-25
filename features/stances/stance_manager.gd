class_name StanceManager
extends RefCounted

const Stance = preload("parkour_stance.gd")
signal selected_changed(stance: Stance)
signal equipped_changed(stance: Stance)
signal unlocked(id: StringName)

var catalog: Array[Stance] = [
	preload("rookie.tres"), preload("freestyler.tres"), preload("acrobat.tres"),
	preload("phantom.tres"), preload("flow_master.tres")]
var owned: Array[StringName] = []
var selected: Stance
var equipped: Stance


func _init() -> void:
	for stance in catalog:
		if stance.starting_owned:
			owned.append(stance.id)
	equipped = catalog[0]
	selected = equipped


func find(id: StringName) -> Stance:
	for stance in catalog:
		if stance.id == id:
			return stance
	return null


func select(id: StringName) -> bool:
	var stance := find(id)
	if not stance:
		return false
	selected = stance
	selected_changed.emit(selected)
	return true


func unlock(id: StringName) -> bool:
	if not find(id) or owned.has(id):
		return false
	owned.append(id)
	unlocked.emit(id)
	return true


func equip() -> bool:
	if not owned.has(selected.id):
		return false
	equipped = selected
	equipped_changed.emit(equipped)
	return true
