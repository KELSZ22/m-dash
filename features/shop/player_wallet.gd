class_name PlayerWallet
extends RefCounted

signal changed

const LIMIT := 1000000000
var coins: int = 0
var xp: int = 0
var dirty: bool = false
var abilities: Array[StringName] = []


func collect() -> void:
	coins = mini(coins + 1, LIMIT)
	xp = mini(xp + 1, LIMIT)
	dirty = true
	changed.emit()


func can_buy(price: int) -> bool:
	return price > 0 and coins >= price


func restore(data: Dictionary) -> bool:
	for key in ["coins", "xp"]:
		var value: Variant = data.get(key)
		if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
			return false
		if not is_finite(value) or value < 0 or value > LIMIT or value != floor(value):
			return false
	coins = int(data.coins)
	xp = int(data.xp)
	return true
