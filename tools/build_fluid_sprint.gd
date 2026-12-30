## godot --headless --script tools/build_fluid_sprint.gd
## The original sprint.res and its bake remain available for comparison.
extends "res://tools/build_runner_animations.gd"

const Step = preload("res://features/player/sprint_step.gd")
const PATH := "res://assets/animations/fluid_sprint.res"
# Frame, shoulder swing, bend, elbow width. The elbow opens on the
# backswing and folds as the hand accelerates past the hip.
const ARM_DRIVE := [
	[0, -68, 80, .57], [3, -47, 78, .50], [6, -9, 86, .37],
	[9, 20, 98, .27], [12.5, 36, 103, .19], [15, 33, 101, .21],
	[18, 14, 94, .26], [21, -17, 86, .36], [25, -55, 81, .51],
	[29, -73, 80, .60], [32, -68, 80, .57]]


func _initialize() -> void:
	var model := RIG.instantiate()
	root.add_child(model)
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	for i in skeleton.get_bone_count():
		rest.append(skeleton.get_bone_global_rest(i))
	for name in [&"Run", &"Sprint", &"DashSprint"]:
		_bake(name, .48, true)
	var result := ResourceSaver.save(library, PATH, ResourceSaver.FLAG_COMPRESS)
	model.free()
	quit(result)


func _pose(name: StringName, phase: float) -> void:
	var effort := 0.0 if name == &"Run" else (1.0 if name == &"Sprint" else 2.0)
	var angle := TAU * phase
	var load := cos(2.0 * angle - 1.24)
	var hip_turn := -(8.5 + effort) * cos(angle + .68)
	var rib_turn := (12.0 + effort * 2.1) * cos(angle + .33)
	var tilt := 9.1 + .54 * effort + .54 * sin(angle * 2.0)
	var height := .823 - .026 * load - .002 * sin(angle)
	var weight := .016 * cos(angle - .48) + .002 * sin(2.0 * angle)
	_pelvis(Vector3(weight, height, 0), hip_turn, -2.2 * cos(angle - .32), tilt)
	# The lumbar turn leads the rib cage. The clavicles finish the reach
	# later while the neck counterbalances the roll and steadies the gaze.
	var lean := 21.35 + 3.46 * effort
	var bank := (3.6 + .65 * effort) * cos(angle - .12)
	_orient("Spine", lean + 2.4 + 1.32 * cos(2.0 * angle - 1.47), 4.6 * cos(angle + .56), bank * .60)
	_orient("Chest", lean + 4.2 + 1.24 * cos(2.0 * angle - 1.84), rib_turn, bank)
	_orient("Neck", 14 + effort * 2.0 - .85 * load, rib_turn * .21, bank * .22)
	_orient("Head", 4.5, .85 * cos(angle - .14))
	for side: String in [".L", ".R"]:
		var left := side == ".L"
		var sign_x := 1.0 if left else -1.0
		var t := fposmod(phase + (0.0 if left else .5), 1.0)
		var foot := Step.sample(t, effort)
		_leg(side, Vector3(sign_x * Step.WIDTH, foot.y, foot.x), foot.z, Vector3.BACK, true)
		var reach := cos(angle + .12)
		_orient("Clavicle" + side, lean + 4.0, rib_turn + 4.0 * reach, bank + 1.8 * sin(angle))
		var pump := _sample(ARM_DRIVE, fposmod(t + sign_x * .009, 1.0), true)
		var swing := pump[0] * (1.0 + .067 * effort) + sign_x * 1.65
		var bend := pump[1] + effort * 1.3
		_arm(side, sign_x, swing, bend, pump[2] + effort * .024 + sign_x * .016)
		var hand := skeleton.find_bone("Hand" + side)
		var lag := deg_to_rad(-6.0 * sin(t * TAU + .56))
		_set_global_rotation(hand, Quaternion(Vector3.RIGHT, lag) * _global_pose(hand).basis.get_rotation_quaternion())
