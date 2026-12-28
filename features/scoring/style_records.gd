## The previous runs stay immutable during a session. Repeated checkpoints
## replace this run's entry, even if the score has climbed several places.
extends RefCounted

const LIMIT := 5
var _previous: Array[int] = []
var leaders: Array[int] = []
var dirty := false
var best: int:
	get:
		return leaders[0] if not leaders.is_empty() else 0


func restore(values: Variant) -> void:
	_previous.clear()
	leaders.clear()
	dirty = false
	if not values is Array or values.size() > LIMIT:
		return
	for value: Variant in values:
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value):
			continue
		if value > 0 and value <= 2147483647 and value == floor(value):
			_previous.append(int(value))
	_previous.sort()
	_previous.reverse()
	leaders.assign(_previous)


func update(points: int, _combo: int) -> void:
	if points <= 0:
		return
	var ranked := _previous.duplicate()
	ranked.append(points)
	ranked.sort()
	ranked.reverse()
	if ranked.size() > LIMIT:
		ranked.pop_back()
	if leaders != ranked:
		leaders = ranked
		dirty = true
