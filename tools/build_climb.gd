## Bake just the new body tracks. The existing motion libraries remain untouched.
extends "res://tools/build_runner_animations.gd"

const REACH := [.84, 13, -8, -.42, .34, 53, .19, .52, 27, 115, 24, 110, 29]
const DRAW := [.78, 34, 4, -.32, .49, 58, .11, .61, 26, 62, 66, 48, 77]
const FOLD := [.71, 57, 10, -.35, .39, 48, .28, .49, 21, -6, 32, -17, 41]
const EXIT := [.76, 38, -3, -.39, .34, 38, .26, .16, 8, -31, 59, 6, 67]


func _initialize() -> void:
	var model := RIG.instantiate()
	root.add_child(model)
	skeleton = model.get_node("Athlete/Skeleton3D")
	for i in skeleton.get_bone_count():
		rest.append(skeleton.get_bone_global_rest(i))
	_bake(&"Climb", .6, false)
	model.free()
	quit(ResourceSaver.save(library, "res://assets/animations/climb.res", ResourceSaver.FLAG_COMPRESS))


func _pose(_name: StringName, t: float) -> void:
	if t < .28:
		_athletic_pose(DRIVE, REACH, smoothstep(0, .28, t))
	elif t < .48:
		_athletic_pose(REACH, DRAW, smoothstep(.28, .48, t))
	elif t < .68:
		_athletic_pose(DRAW, FOLD, smoothstep(.48, .68, t))
	elif t < .86:
		_athletic_pose(FOLD, EXIT, smoothstep(.68, .86, t))
	else:
		_athletic_pose(EXIT, STRIKE, smoothstep(.86, 1, t))
	_lift_low_feet()
