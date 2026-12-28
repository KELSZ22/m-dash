class_name RoutePlanner
extends RefCounted

const Profile = preload("course_profile.gd")
const Movement = preload("res://features/player/movement_config.gd")

class Row:
	var lane: int = 0
	var hazards := PackedInt32Array([-1, -1, -1])
	var roof: int = 0

var _profile: Profile
var _random := RandomNumberGenerator.new()
var _previous: int = 0
var _index: int = 0
var _can_turn: bool
var _can_open_turn: bool


func _init(profile: Profile, course_seed: int, movement: Movement) -> void:
	_profile = profile
	_random.seed = course_seed
	_can_turn = reachable(0, 1, movement)
	_can_open_turn = reachable(0, 1, movement, 12.0)


static func reachable(from: int, to: int, movement: Movement, gap: float = Profile.LENGTH) -> bool:
	# Exclude both collision envelopes, reaction time and two physics ticks.
	var available := (gap - 2.0) / movement.speed - 0.45 - 2.0 / Engine.physics_ticks_per_second
	if from == to:
		return absi(to) <= 1
	return absi(to) <= 1 and movement.lane_travel_time(Profile.SPACING, absi(to - from)) <= available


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


func next() -> Row:
	var row := Row.new()
	var difficulty := minf(1.0, float(_index) / _profile.ramp_rows)
	var chance := lerpf(_profile.initial_turn_chance, _profile.final_turn_chance, difficulty)
	row.lane = _previous
	var turn := _can_open_turn if _index == 0 else _can_turn and _random.randf() < chance
	if turn:
		row.lane = 0 if _previous != 0 else (-1 if _random.randi_range(0, 1) == 0 else 1)
	# Only fill the two lanes outside the protected route.
	var first := _previous if row.lane != _previous else (row.lane + 2) % 3 - 1
	row.hazards[first + 1] = 0 if _index == 0 else _random.randi_range(0, 2)
	if _random.randf() < difficulty * _profile.final_double_chance:
		row.hazards[1 - first - row.lane] = _random.randi_range(0, 2)
	_open_wall_escapes(row)
	row.roof = _random.randi_range(0, _profile.rooftops.size() - 1)
	_previous = row.lane
	_index += 1
	return row

