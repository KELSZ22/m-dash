class_name StyleScore
extends RefCounted

signal changed(points: int, combo: int)

const WINDOW := 3.0
var window: float = WINDOW
var points: int = 0
var combo: int = 0
var remaining: float = 0.0


func award(base: int, multiplier: float = 1.0) -> void:
	award_fixed(roundi(base * multiplier * mini(10, combo + 1)), 1)


func award_fixed(bonus: int, contribution: int) -> void:
	combo = clampi(combo + contribution, 0, 10)
	remaining = window
	points += bonus
	changed.emit(points, combo)


func advance(delta: float) -> void:
	if combo > 0:
		remaining -= delta
		if remaining <= 0.000001:
			combo = 0
			changed.emit(points, combo)
