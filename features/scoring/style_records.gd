## The previous runs stay immutable during a session. Repeated checkpoints
## replace this run's entry, even if the score has climbed several places.
extends RefCounted

const LIMIT := 5
var _previous: Array[int] = []
var leaders: Array[int] = []
var last_run: Dictionary = {}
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


func serialized_run() -> Dictionary:
	# JSON numbers cannot represent every 64-bit procedural seed exactly.
	var result := last_run.duplicate()
	if result.has("seed"):
		result.seed = str(result.seed)
	return result


func restore_run(data: Variant) -> void:
	last_run = {}
	if not data is Dictionary or not data.get("tier") is String or data.tier.length() > 32:
		return
	var seed_text := str(data.get("seed"))
	if not seed_text.is_valid_int() or str(seed_text.to_int()) != seed_text:
		return
	for field in ["score", "distance", "peak_speed", "duration", "version"]:
		var value: Variant = data.get(field)
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(value) or value < 0:
			return
	last_run = {"score": int(data.score), "distance": data.distance, "peak_speed": data.peak_speed,
		"tier": data.tier, "duration": data.duration, "version": int(data.version), "seed": seed_text.to_int()}
