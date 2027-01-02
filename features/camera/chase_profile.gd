extends Resource

@export_group("Framing")
@export_range(2.0, 6.0) var camera_distance: float = 2.85
@export_range(.8, 3.4) var camera_height: float = 2.18
@export_range(0.0, 28.0) var downward_tilt: float = 17.5
@export_range(60.0, 100.0) var base_fov: float = 75.0
@export_range(.0, 1.0) var horizontal_tracking: float = .91
@export_range(.0, 1.0) var maximum_lateral_offset: float = .29
@export_range(.0, 1.0) var jump_tracking: float = .32
@export_range(.0, 1.5) var maximum_jump_rise: float = .65
@export_range(.01, .15) var screen_margin: float = .06
@export_range(.04, .25) var bottom_margin := .20
@export_range(.6, 2.5) var character_height: float = 1.8
@export_group("Smoothing")
@export_range(1.0, 30.0) var forward_response: float = 14.0
@export_range(1.0, 30.0) var horizontal_response: float = 21.0
@export_range(1.0, 30.0) var vertical_response: float = 6.0
@export_range(1.0, 20.0) var fov_response: float = 3.0
@export_group("Phantom Dash")
@export_range(0.0, 10.0) var dash_fov := 7.0
@export_range(0.0, .6) var dash_pullback := .23
@export_range(0.0, .25) var dash_drop := .10
@export_range(0.0, 5.0) var dash_tilt_relief := 2.5
@export_range(1.0, 30.0) var dash_response := 17.0
@export_group("Slide")
@export_range(.0, .4) var slide_drop: float = .22
@export_range(.0, .6) var slide_pullback := .22
@export_range(0.0, 5.0) var slide_tilt_relief := 1.5
@export_range(.05, .5) var slide_response_seconds := .16
@export_group("Momentum")
@export_range(0.0, 10.0) var speed_fov_increase: float = 3.6
@export_range(1.0, 30.0) var cruising_speed: float = 10.0
@export_range(1.0, 40.0) var maximum_fov_speed: float = 18.0
@export_range(0.0, .8) var fast_height := .27
@export_range(0.0, 10.0) var fast_tilt := 3.5
@export_range(.0, .04) var stride_bob: float = 0.0
@export_range(.0, .03) var stride_sway: float = 0.0
@export_range(.0, .75) var stride_roll_degrees: float = 0.0
@export_range(0.0, 8.0) var warning_tilt: float = 7.5

@export_group("Rooftop transitions")
const Shot = preload("ramp_shot.gd")
@export var ramp_approach := Shot.new(Vector3(1.65, .28, 15), 0, 0, 1, .4)
@export var ramp_dash := Shot.new(Vector3(.45, -.46, 15), .71, .57, 3, .29)
@export var launch := Shot.new(Vector3(1.03, -.73, 18), 1.22, .79, 1.5, .29)
@export var air_roll := Shot.new(Vector3(1.03, -.85, 19), 1.46, .92, -3, .40)
@export var landing := Shot.new(Vector3(.05, -.06, 10), .62, .78, 0, .42)
@export var airborne := Shot.new(Vector3(.55, .70, 7), .53, .85, 0, .38)
@export var ledge := Shot.new(Vector3(.16, .51, 2.5), .81, .94, -3, .3)
@export var miss := Shot.new(Vector3(.25, .68, 4))
@export var pursuit_fall := Shot.new(Vector3(2.2, 2.45, -3.5), 0, 0, 0, .33)
@export var capture := Shot.new(Vector3(.12, .34, 1.5))
@export var sprint_return_seconds := .46
@export var landing_seconds := .22
@export var transition_response := 9.0
@export var pursuit_tracking := .56
@export var pursuit_reach := 1.42
@export var pursuit_pullback := 1.28
