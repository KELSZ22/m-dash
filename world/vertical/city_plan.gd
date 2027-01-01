## Distances here remain absolute across origin shifts. Only the layout RNG
## chooses addresses. Street dressing has a separate random sequence.
extends RefCounted

const ILAYA := preload("res://assets/models/ilaya/ilaya.json")
const AVENUES := preload("res://assets/models/vertical/avenues.json")
const Director = preload("res://features/difficulty/difficulty_director.gd")
const Timing = preload("res://features/parkour/ramp/default_ramp.tres")
enum Stage { RESIDENTIAL, DENSE, COMMERCIAL, INDUSTRIAL, ELEVATED }
const STAGE_LENGTH := 500
# Each pair uses one drop already approved by the precision timing profile.
const PRECISION_PAIRS := [
	["Dama", "Habihan"], ["Sampaloc", "Rosal"], ["Parian", "Luntian"],
	["Bodega", "Talyer"], ["Bituin", "Tala"], ["Tala", "Bodega"],
]
const STYLES := [
	["Dama", "Rosal", "Sampaloc", "HabihanUpper", "Azotea"],
	["Sampaloc", "Silangan", "Luntian", "Dama", "Mercado", "Azotea"],
	["Mercado", "Luntian", "HabihanUpper", "Tala", "Silangan"],
	["Bodega", "Talyer", "HabihanUpper", "Mercado", "Silangan", "Bodega"],
	["Tala", "Bituin", "Mercado", "SilanganUpper", "Bituin", "Azotea"],
]
# Addresses in the approved first neighborhood. Terminal extends back to
# accommodate the camera introduction. All six forward edges are preserved.
const OPENING := [
	["Terminal", .8, -19.0, 0.0, "Stairwell", 1, 2.2],
	["RosalUpper", -4.55, 25.0, -4.0, "Condenser", -1, 24.0],
	["Mercado", 2.25, 54.0, 1.5, "", 0, 0.0],
	["Luntian", 4.62, 91.0, 5.5, "Shutter", 1, 91.0],
	["HabihanUpper", 1.69, 119.0, 1.0, "Condenser", 0, 118.0],
	["Silangan", -5.0, 150.0, -4.5, "Stairwell", 1, 149.0],
]

class Lot:
	var index: int
	var stage: Stage
	var tier: int
	var key: String
	var size: Vector3
	var x: float
	var center: float
	var distance: float
	var landing := ""
	var precision: bool:
		get: return not landing.is_empty()
	var services: Dictionary[int, String] = {}
	var service_at: float
	var reward_lane := 0
	var detail_seed: int

	func front() -> float:
		return distance + size.z * .5

	func back() -> float:
		return distance - size.z * .5


var dimensions: Dictionary = ILAYA.data.buildings.duplicate()
var _rng := RandomNumberGenerator.new()
var _director: Director
var _previous: Lot
var _precision_due := 2
var _last_key := ""


func _init(course_seed: int, director: Director) -> void:
	dimensions.merge(AVENUES.data.buildings)
	_rng.seed = course_seed
	_director = director


func next() -> Lot:
	var lot := Lot.new()
	lot.index = _previous.index + 1 if _previous else 0
	lot.detail_seed = _rng.randi()
	var metres := _director.start_distance + (_previous.front() if _previous else 0.0)
	lot.stage = (floori(metres / STAGE_LENGTH) % Stage.size()) as Stage
	lot.tier = _director.config.tier_at(metres)
	if lot.index < OPENING.size() and _director.start_distance == 0:
		var item: Array = OPENING[lot.index]
		lot.key = item[0]
		lot.x = item[1]
		lot.distance = item[2]
		lot.center = item[3]
		lot.landing = "Luntian" if lot.index == 2 else ""
		if item[4] != "":
			lot.services[item[5]] = item[4]
			lot.service_at = item[6]
		lot.size = _size(lot.key)
	else:
		_generate(lot)
	if lot.precision:
		# Preserve approximately the same cue spacing as the old 20 m rows.
		_precision_due = lot.index + ceili(Timing.intervals[lot.tier] * 20.0 / 33.0)
	_last_key = _previous.key if _previous else ""
	_previous = lot
	_director.accepted += 1
	return lot


func _size(key: String) -> Vector3:
	var shape: Array = dimensions[key]
	return Vector3(shape[0], shape[2], shape[1])


func _generate(lot: Lot) -> void:
	if not _previous:
		lot.key = "Terminal"
		lot.size = _size(lot.key)
		lot.distance = -19
		return
	var gap := float(_rng.randi_range(7, 9))
	var pair: Array = PRECISION_PAIRS[lot.stage]
	if lot.stage == Stage.ELEVATED and not _compatible(pair[0]):
		pair = PRECISION_PAIRS.back()
	if _previous.precision:
		lot.key = _previous.landing
		gap = 16
	elif lot.index >= _precision_due and _compatible(pair[0]):
		lot.key = pair[0]
		lot.landing = pair[1]
	else:
		var options: Array[String] = []
		for key: String in STYLES[lot.stage]:
			if key != _last_key and _compatible(key):
				options.append(key)
		if options.is_empty():
			# Step down from the skyline before entering a lower district.
			for key: String in ["SilanganUpper", "Tala", "Mercado", "Bodega", "Silangan", "HabihanUpper", "Dama"]:
				if _compatible(key):
					options.append(key)
		lot.key = options[_rng.randi_range(0, options.size() - 1)]
	lot.size = _size(lot.key)
	lot.distance = _previous.front() + gap + lot.size.z * .5
	var step := _rng.randi_range(2, 5) * .5
	if _previous.center > 2 or (_previous.center >= -2 and _rng.randf() < .5):
		step = -step
	lot.center = _previous.center + step
	lot.x = lot.center + _rng.randi_range(-1, 1) * .5
	# Keep the occupied width clear of the market stall and east penthouse.
	if lot.key == "Mercado":
		lot.x = lot.center
	elif lot.key == "Azotea":
		lot.x = lot.center + .48
	_plan_services(lot)


func _compatible(key: String) -> bool:
	var change := absf(_size(key).y - _previous.size.y)
	return change >= .65 and change <= 2.5


func _plan_services(lot: Lot) -> void:
	var config := _director.config
	var pattern := config.patterns[lot.tier]
	if lot.precision or _rng.randf() > pattern.x:
		return
	var pace := _director.speed_at(_director.start_distance + lot.distance)
	var lead := pace * (config.reaction_seconds[lot.tier] + config.input_seconds)
	lot.service_at = maxf(lot.distance, lot.back() + Timing.landing_depth + lead)
	if lot.front() - lot.service_at < 8:
		return
	# Put the projecting service wing on the open side of the roof.
	var side := -1 if _rng.randf() < .5 else 1
	if lot.key in ["Sampaloc", "Luntian", "Rosal", "RosalUpper", "Silangan", "SilanganUpper"]:
		side = 1
	elif lot.key in ["Tala", "Habihan", "HabihanUpper", "Mercado", "Parian", "Azotea"]:
		side = -1
	var weights := config.hazards[lot.tier]
	var roll := _rng.randf() * (weights.x + weights.y + weights.z)
	if roll < weights.x:
		lot.services[side] = "Stairwell"
	elif roll < weights.x + weights.y:
		lot.services[_rng.randi_range(-1, 1)] = "Condenser"
	else:
		lot.services[side] = "Shutter"
	if lot.services.has(side) and lot.services[side] != "Condenser" and _rng.randf() < pattern.z:
		lot.services[-side] = "Condenser"
	if lot.services.has(0):
		lot.reward_lane = -1 if _rng.randf() < .5 else 1
