class_name MovementConfig
extends Resource

@export_range(1, 25) var speed: float = 10.0
@export_range(1, 20) var lane_speed: float = 12.0
@export_range(1, 20) var jump_speed: float = 10.0
@export_range(1, 60) var gravity: float = 26.0
@export_range(6.0, 24.0) var roll_descent_speed := 14.0
## Nominal swipe-to-stride duration and travel budget for the tucked part.
@export_range(.32, .60) var roll_seconds: float = .38
@export_range(1.2, 3.0) var roll_metres := 1.8
@export_range(0.0, .40) var slide_jump_buffer_seconds := .32
@export_range(0.1, 2.0) var slide_seconds: float = 0.75
@export_range(0.04, 0.3) var slide_entry_seconds: float = 0.22
@export_range(0.04, 0.3) var slide_recovery_seconds: float = 0.26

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
