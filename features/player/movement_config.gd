class_name MovementConfig
extends Resource

## Target pace at the start line, in metres per second.
@export_range(1, 25) var speed: float = 10.0
@export_range(1, 20) var lane_speed: float = 12.0
@export_range(1, 20) var jump_speed: float = 10.0
@export_range(1, 60) var gravity: float = 26.0
@export_range(6.0, 24.0) var roll_descent_speed := 14.0
## Swipe to control release. The visual recovery overlaps normal running.
@export_range(.40, .60) var roll_seconds: float = .50
@export_range(0.0, .40) var slide_jump_buffer_seconds := .32
@export_range(0.04, 0.3) var slide_entry_seconds: float = 0.12
@export_range(0.1, 1.7) var slide_sustain_seconds: float = 0.35
## The visual recovery overlaps normal running, so input stays live.
@export_range(0.04, 0.3) var slide_recovery_seconds: float = 0.18
## Extra sustain allowed to reach an overhead obstacle that would
## otherwise meet the rising body. Zero disables the look-ahead.
@export_range(0.0, 0.4) var slide_lookahead_seconds: float = 0.18
## Minimum time in the low collision profile.
var slide_seconds: float:
	get: return slide_entry_seconds + slide_sustain_seconds

@export_group("Lane change")
## Ramp up, step, cross at pace, then brake to the lane centre.
@export_range(.02, .2) var prepare_seconds := .08
@export_range(.02, .2) var step_seconds := .10
@export_range(.02, .3) var cross_seconds := .16
@export_range(.02, .3) var settle_seconds := .16


func lane_pace(width: float) -> float:
	# Each velocity ramp contributes half its duration at full speed.
	var cruise := step_seconds + cross_seconds + .5 * (prepare_seconds + settle_seconds)
	return minf(lane_speed, width / cruise)


func lane_travel_time(width: float, lanes: int) -> float:
	return width * lanes / lane_pace(width) + .5 * (prepare_seconds + settle_seconds)
