## Timed local animation anchors for the shared-wall arcade event.
extends Resource

@export var clip: StringName = &"Climb"
@export var duration := .60
@export var wall_height := 2.1
@export var jump_window := 4.0
@export var auto_start := 2.9
@export var style := 25
@export var shot := preload("res://features/camera/ramp_shot.gd").new(Vector3(.26, .38, 4), .77, .87, 1.5, .24)


func valid() -> bool:
	return clip == &"Climb" and duration > .25 and auto_start >= 2.0 and jump_window >= auto_start \
		and is_equal_approx(wall_height, 2.1) and style >= 0 and shot != null


func anchor(t: float, start: Vector2) -> Vector2:
	# X is local forward position, Y is local height. Hold the silhouette
	# just outside the facade until the upper terrace clears the collider.
	var draw := Vector2(-.63, .46)
	var crest := Vector2(-.54, wall_height + .065)
	if t < .31:
		return start.lerp(draw, 1.0 - pow(1.0 - t / .31, 1.5))
	if t < .68:
		return draw.lerp(crest, smoothstep(.31, .68, t))
	var exit := inverse_lerp(.68, 1, t)
	return crest.lerp(Vector2(1.64, wall_height), exit * exit)
