extends Resource

@export_range(1.0, 200.0) var recovery_distance: float = 100.0
@export var dash_recovery_enabled: bool = true
@export var distance_recovery_enabled: bool = true
@export_range(.5, 2.0) var warning_distance: float = 1.1
@export_range(.0, 1.5) var camera_warning_height_offset: float = .55
@export_range(.0, 3.0) var camera_warning_distance_offset: float = 1.6
@export_range(.0, 12.0) var camera_warning_fov_offset: float = 4.0
@export_range(.12, 1.5) var camera_transition_duration: float = .45
@export_range(.05, 1.0) var collision_event_cooldown: float = .32
@export_range(.12, 1.2) var reveal_seconds: float = .38
@export_range(.12, 1.2) var retreat_seconds: float = .42

@export_group("Independent pursuit")
@export_range(2.0, 10.0) var trailing_distance := 5.8
@export_range(1.0, 80.0) var acceleration := 48.0
@export_range(1.0, 100.0) var braking := 68.0
@export_range(1.0, 15.0) var closing_speed := 10.0
@export_range(10.0, 40.0) var maximum_speed := 35.0
@export_range(1.0, 10.0) var separation_response := 5.5
@export_range(.05, .6) var decision_interval := .18
@export_range(.18, .6) var lane_seconds := .31
@export_range(5.0, 19.0) var lookahead := 16.0
@export_range(.5, 1.5) var minimum_gap := .92
@export_range(.25, .8) var tag_distance := .52
@export_range(.2, .8) var tag_seconds := .42

@export_group("Obstacle response")
@export_range(2.0, 6.0) var obstacle_span := 4.2
@export_range(.7, 2.0) var jump_height := 1.34
@export_range(.08, .3) var impact_seconds := .15
@export_range(.22, .65) var penalty_seconds := .36
@export_range(.2, .8) var penalty_scale := .48
@export_range(3.0, 9.0) var transition_lookahead := 7.0
@export_range(.5, 2.0) var ramp_lead := 1.0
@export_range(.3, 1.0) var flight_speed := .9
@export_range(12.0, 25.0) var flight_limit := 17.3

@export_group("Animation")
@export_range(2.0, 8.0) var stride_metres := 5.3
@export_range(1.0, 4.0) var cadence_limit := 2.76
@export_range(0.0, 12.0) var lane_bank := 8.0
@export_range(.06, .3) var landing_seconds := .14
