## Deltas from the normal portrait chase. The lens turns toward the runner
## by a fraction of the horizontal angle, leaving room to see ahead.
extends Resource

@export var height := 0.0
@export var distance := 0.0
@export var pitch := 0.0
@export var horizontal_offset := 0.0
@export_range(0, 1) var aiming := 0.0
@export var fov := 0.0
## Seconds to cover 95 percent of a change.
@export_range(.05, 1.0) var blend_seconds := .25


func _init(framing := Vector3.ZERO, offset := 0.0, aim := 0.0, lens := 0.0, seconds := .25) -> void:
	height = framing.x
	distance = framing.y
	pitch = framing.z
	horizontal_offset = offset
	aiming = aim
	fov = lens
	blend_seconds = seconds
