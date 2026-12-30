## godot --headless --script tools/build_power_sprint.gd
## In-place actions for the shared 22-bone rig. The hero supplies the fingers
## and twist bones at runtime. All four loops share a left strike at zero.
extends "res://tools/build_runner_animations.gd"

const Step = preload("res://features/player/sprint_step.gd")
const PATH := "res://assets/animations/power_sprint.res"
# Lumbar pitch, rib counter-turn, free leg effort, arm drive.
const PROFILES := {
	&"Run": Vector4(36, 15, 0, 0),
	&"Sprint": Vector4(41.4, 17, 1, .4),
	&"PressureSprint": Vector4(43.3, 19, 1, .65),
	&"DashSprint": Vector4(49, 21, 2, 1),
}
# Phase in 32nds, shoulder swing, elbow flexion, elbow spread.
# The elbow opens behind the hip and folds late on the way up.
const STROKE := [
	[0, -77, 80, .66], [3, -52, 79, .55], [6, -13, 84, .38],
	[9, 22, 97, .29], [12, 41, 103, .22], [14, 41, 104, .22],
	[17, 25, 100, .27], [21, -18, 89, .39], [25, -64, 83, .58],
	[29, -84, 81, .69], [32, -77, 80, .66]]


func _initialize() -> void:
	var model := RIG.instantiate()
	root.add_child(model)
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	for i in skeleton.get_bone_count():
		rest.append(skeleton.get_bone_global_rest(i))
	for name: StringName in PROFILES:
		_bake(name, .48, true)
	var result := ResourceSaver.save(library, PATH, ResourceSaver.FLAG_COMPRESS)
	model.free()
	quit(result)


func _pose(name: StringName, phase: float) -> void:
	var profile: Vector4 = PROFILES[name]
	var drive := profile.w
	var a := TAU * phase
	var load := cos(2.0 * a - 1.18)
	var shift := (.018 + .004 * drive) * cos(a - .43)
	var height := .822 - .013 * drive - (.023 - .005 * drive) * load
	_pelvis(Vector3(shift, height, 0), -(9.5 + 2.2 * drive) * cos(a + .66),
		-2.6 * cos(a - .27), 9.6 + drive + .56 * sin(2.0 * a))
	# Transfer the push up the back. Hips lead the shoulders, the collar
	# follows the ribs, and the neck counter-rotates to keep a level gaze.
	var twist := profile.y * cos(a + .25)
	var roll := (5.0 + 2.1 * drive) * cos(a - .16)
	_orient("Spine", profile.x + 1.82 * cos(2.0 * a - 1.42), 6.2 * cos(a + .49), .54 * roll)
	_orient("Chest", profile.x + 1.7 + 1.81 * cos(2.0 * a - 1.82), twist, roll)
	_orient("Neck", 18.0 + 7.0 * drive - .8 * load, .19 * twist, .23 * roll)
	_orient("Head", 5.5, .75 * cos(a - .17))
	for side: String in [".L", ".R"]:
		var sign_x := 1.0 if side == ".L" else -1.0
		var t := fposmod(phase + (0.0 if side == ".L" else .5), 1.0)
		var foot := Step.power_step(t, profile.z)
		_leg(side, Vector3(sign_x * Step.WIDTH, foot.y, foot.x), foot.z, Vector3.BACK, true)
		_orient("Clavicle" + side, profile.x + 1.0, twist + 5.0 * cos(a - .09),
			roll + 2.1 * cos(a - .47))
		var pump := _sample(STROKE, fposmod(t + .006 * sign_x, 1.0), true)
		var back := 1.0 - smoothstep(-74, 20, pump[0])
		var swing := pump[0] + drive * lerpf(5, -13, back) + sign_x
		_arm(side, sign_x, swing, pump[1] + drive, pump[2] + .05 * back + drive * (.045 + .21 * back))
		var hand := skeleton.find_bone("Hand" + side)
		var lag := Quaternion(Vector3.RIGHT, deg_to_rad(-7 * sin(TAU * t + .42)))
		_set_global_rotation(hand, lag * _global_pose(hand).basis.get_rotation_quaternion())
