class_name DifficultyConfig
extends Resource

const TIERS := ["Beginner", "Normal", "Challenging", "Hard", "Expert", "Extreme"]

@export var version := 2
## Approach speed before control is handed to the player.
@export_range(1, 25) var starting_speed := 10.5
## Ceiling for the distance curve. Dash may briefly exceed it.
@export_range(1, 30) var maximum_speed := 25.0
## Peak acceleration in m/s², shared by the opening and the distance curve.
@export_range(.1, 25) var acceleration := 8.0
## Distance and fraction of the range between MovementConfig.speed and maximum_speed.
@export var milestones: Array[Vector2]
@export var tier_starts: PackedFloat32Array
## Per tier, probability of a populated row, a turn and a second obstacle.
@export var patterns: Array[Vector3]
## Relative weights for walls, hurdles and beams.
@export var hazards: Array[Vector3]
@export var reaction_seconds: PackedFloat32Array
@export_range(10, 80) var visible_metres := 32.0
@export_range(1, 6) var generation_seconds := 4.0
@export_range(0, .25) var input_seconds := .035


func valid() -> bool:
	var n := TIERS.size()
	if version < 1 or visible_metres <= 0 or generation_seconds <= 0 or input_seconds < 0:
		return false
	for value: float in [starting_speed, maximum_speed, acceleration, visible_metres, generation_seconds, input_seconds]:
		if not is_finite(value):
			return false
	if milestones.size() < 2 or milestones[0] != Vector2.ZERO or starting_speed <= 0 or maximum_speed <= 0 or acceleration <= 0:
		return false
	if tier_starts.size() != n or patterns.size() != n or hazards.size() != n or reaction_seconds.size() != n:
		return false
	for i in n:
		if not is_finite(reaction_seconds[i]) or not is_finite(tier_starts[i]):
			return false
		if not hazards[i].is_finite() or not patterns[i].is_finite():
			return false
		if reaction_seconds[i] <= 0 or (i > 0 and tier_starts[i] <= tier_starts[i-1]):
			return false
		if hazards[i] == Vector3.ZERO or hazards[i] != hazards[i].abs() or patterns[i] != patterns[i].clampf(0, 1):
			return false
	for i in range(1, milestones.size()):
		if not milestones[i].is_finite() or milestones[i].x <= milestones[i-1].x or milestones[i].y < milestones[i-1].y:
			return false
	return tier_starts[0] == 0 and milestones.back().y == 1.0


func tier_at(metres: float) -> int:
	return maxi(0, tier_starts.bsearch(metres, false) - 1)


func progress_at(metres: float) -> float:
	for i in range(1, milestones.size()):
		var end := milestones[i]
		if metres <= end.x:
			var start := milestones[i - 1]
			return lerpf(start.y, end.y, smoothstep(start.x, end.x, metres))
	return 1.0
