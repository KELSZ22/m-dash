extends Resource

## The lip is the local origin. Only the source half of the chunk is solid.
@export var drops := PackedFloat32Array([2.5, 3.1, 3.7])
@export var first_row := 9
@export var intervals := PackedInt32Array([12, 12, 11, 10, 9, 8])
@export var incline_length := 7.0
@export var lip_height := 1.12
@export var perfect_seconds := Vector2(.26, .19)
@export var early_seconds := .17
@export var arc_height := 2.05
@export var landing_depth := 2.0
@export var hang_drop := 1.43
@export var ledge_gap := .57
@export var dash_cue_seconds := .91
@export var launch_fraction := .16
@export var landing_impact := 6.0
@export var approach_distance := 30.0
@export var hang_seconds := .16
@export var pull_seconds := .38
@export var recovery_seconds := .24
@export var fall_depth := 2.25
@export var fall_seconds := .56
@export var recovery_scale := .55
@export var style := 115
@export var perfect_bonus := 35
@export var ledge_style := 20


func window(tier: int) -> float:
	return lerpf(perfect_seconds.x, perfect_seconds.y, clampf(tier / 5.0, 0, 1))


func valid() -> bool:
	if intervals.size() != 6 or first_row < 3 or drops.is_empty():
		return false
	if not (incline_length >= 5 and incline_length <= 9 and lip_height >= .5 and lip_height <= 1.3):
		return false
	if not (approach_distance >= 26 and approach_distance <= 31 and dash_cue_seconds >= .65 and dash_cue_seconds <= 1.0):
		return false
	if perfect_seconds.x + early_seconds >= dash_cue_seconds or perfect_seconds.y + early_seconds >= dash_cue_seconds:
		return false
	if ledge_gap < .5 or ledge_gap > .8:
		return false
	for drop in drops:
		if not is_finite(drop) or drop < 2.0 or drop > 4.0:
			return false
	if landing_depth < 1.5 or landing_depth > 3.0:
		return false
	if launch_fraction < .12 or launch_fraction > .25 or recovery_scale <= 0 or recovery_scale >= 1:
		return false
	for value: float in [landing_depth, ledge_gap, arc_height, recovery_scale, launch_fraction, fall_depth, landing_impact,
			hang_drop, pull_seconds, hang_seconds, fall_seconds, recovery_seconds, early_seconds, perfect_seconds.x, perfect_seconds.y]:
		if not is_finite(value) or value <= 0:
			return false
	return arc_height >= 1.0 and fall_depth > hang_drop and hang_drop > 0.0 and style > ledge_style and ledge_style >= 0
