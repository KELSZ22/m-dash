class_name RoutePlanner
extends RefCounted

const RAMP = preload("res://features/parkour/ramp/default_ramp.tres")
const Profile = preload("course_profile.gd")
const Movement = preload("res://features/player/movement_config.gd")

const Director = preload("res://features/difficulty/difficulty_director.gd")
const Validator = preload("res://features/difficulty/difficulty_validator.gd")

class Row:
	var elevation := 0.0
	var ramp_candidate := false
	var drop := 0.0
	var tier := 0
	var lane: int = 0
	var hazards := PackedInt32Array([-1, -1, -1])
	var roof: int = 0
	var speed := 10.0

var _profile: Profile
var _random := RandomNumberGenerator.new()
var _routes := RandomNumberGenerator.new()
var _next_ramp := 0
var _landing_row := false
var _previous: int = 0
var _index: int = 0
var director: Director
var validator: Validator
var _last_hazard := 0.0


func _init(profile: Profile, course_seed: int, movement: Movement, difficulty: Director = null) -> void:
	_profile = profile
	_random.seed = course_seed
	_routes.seed = course_seed ^ 0x4431
	_next_ramp = RAMP.first_row if RAMP.valid() else -1
	director = difficulty if difficulty else Director.new(movement)
	validator = Validator.new(director)


static func reachable(from: int, to: int, movement: Movement, gap: float = Profile.LENGTH) -> bool:
	if from == to:
		return absi(to) <= 1
	var check := Validator.new(Director.new(movement))
	return absi(to) <= 1 and check.spacing(movement.speed, 0, absi(to - from)) <= gap


## A wall can only be escaped sideways. If both blocked lanes are adjacent and the
## outer one is a wall, swap it for something the runner can climb or duck.
## No random draw is consumed, so existing seeds keep their routes.
func _open_wall_escapes(row: Row) -> void:
	if row.hazards[1] == -1:
		return
	for outer in [0, 2]:
		if row.hazards[outer] == 0:
			row.hazards[outer] = 1 + _index % 2


static func wall_has_escape(row: Row, index: int) -> bool:
	return (index > 0 and row.hazards[index - 1] == -1) or (index < 2 and row.hazards[index + 1] == -1)


func _hazard(weights: Vector3) -> int:
	var draw := _random.randf() * (weights.x + weights.y + weights.z)
	return 0 if draw < weights.x else (1 if draw < weights.x + weights.y else 2)


func next() -> Row:
	var row := Row.new()
	row.lane = _previous
	var z := Profile.FIRST_ROW + _index * Profile.LENGTH
	var distance := director.start_distance + z
	var tier := director.config.tier_at(distance)
	var pattern := director.config.patterns[tier]
	var weights := director.config.hazards[tier]
	# The pool is populated ahead of the runner. A temporary slow-down must
	# never authorize a gap that is unsafe at the arrival speed.
	var speed := maxf(director.speed, director.speed_at(distance))
	row.speed = speed
	row.tier = tier
	var gap := z - _last_hazard
	if _last_hazard == 0.0:
		gap += (validator.depth + validator.player_depth) * .5
	director.min_spacing = validator.spacing(speed, tier, 1)
	row.roof = _random.randi_range(0, _profile.rooftops.size() - 1)
	var first := _index == 0
	_index += 1
	# Reserve three hazard-free rows. The stream checks the live ability
	# and the actual landing body before cutting the roof.
	if _landing_row or _index == _next_ramp - 1:
		_landing_row = false
		director.empty += 1
		return row
	if _index == _next_ramp:
		_next_ramp += maxi(4, RAMP.intervals[tier] + _routes.randi_range(-1, 1))
		if gap - 8.0 >= director.min_spacing:
			row.ramp_candidate = true
			row.drop = RAMP.drops[_routes.randi_range(0, RAMP.drops.size() - 1)]
			_landing_row = true
			_last_hazard = z
			director.accepted += 1
			return row
	if not first and _random.randf() > pattern.x:
		director.empty += 1
		return row
	var turn := first or _random.randf() < pattern.y
	if turn:
		row.lane = 0 if _previous != 0 else (-1 if _random.randi_range(0, 1) == 0 else 1)
	var blocked := _previous if turn else (row.lane + _random.randi_range(1, 2) + 1) % 3 - 1
	row.hazards[blocked + 1] = 0 if first else _hazard(weights)
	if not first and _random.randf() < pattern.z:
		row.hazards[1 - blocked - row.lane] = _hazard(weights)
	_open_wall_escapes(row)
	if not validator.allows(row.hazards, _previous, row.lane, gap, speed, tier):
		director.rejected += 1
		# Keep the existing lane and extend the safe interval.
		row.lane = _previous
		row.hazards.fill(-1)
		director.empty += 1
		return row
	_last_hazard = z
	_previous = row.lane
	director.accepted += 1
	return row
