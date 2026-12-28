## godot --headless --script tools/build_sprint.gd
## Keep the legacy run library intact for comparison and stunt authoring.
extends "res://tools/build_runner_animations.gd"

const SPRINT_PATH := "res://assets/animations/sprint.res"
const STRIDE := 4.8
const SECONDS := .48
# Each four units is one of the eight poses. The extra ankle keys shape
# the toe roll, heel recovery and backward sweep just before contact.
const STEP_PATH := [
	[0, .374, .112, 0], [4, -.226, .112, 0],
	[6, -.498, .228, 36], [8, -.640, .303, 55],
	[12, -.716, .417, 78], [16, -.585, .602, 95],
	[20, -.342, .680, 86], [22, -.135, .678, 68], [24, .076, .649, 47],
	[26, .285, .592, 28], [28, .471, .471, 11],
	[30, .565, .269, -7], [31, .502, .172, -5], [32, .374, .112, 0]]
# Pelvis height, hip and shoulder counter-turn, lateral load, thoracic pitch.
const TRUNK := [
	[0, .825, -6, 8, .012, 21.0], [4, .783, -1, 2, .018, 22.2],
	[8, .847, 5, -7, .006, 21.4], [12, .878, 8, -9, -.009, 20.0],
	[16, .825, 6, -8, -.012, 21.0], [20, .783, 1, -2, -.018, 22.2],
	[24, .847, -5, 7, -.006, 21.4], [28, .878, -8, 9, .009, 20.0],
	[32, .825, -6, 8, .012, 21.0]]
# Shoulder excursion, elbow bend and abduction. Keep the pump inside a
# compact athletic arc and ease the reversal so the loop does not snap.
const PUMP := [
	[0, -54, 86, .46], [4, -32, 88, .38], [8, 6, 97, .29],
	[12, 28, 101, .24], [16, 20, 97, .27], [20, -4, 92, .34],
	[24, -34, 87, .41], [28, -52, 86, .45], [32, -54, 86, .46]]


func _initialize() -> void:
	var model := RIG.instantiate()
	root.add_child(model)
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	for i in skeleton.get_bone_count():
		rest.append(skeleton.get_bone_global_rest(i))
	for name in [&"Run", &"Sprint", &"DashSprint"]:
		_bake(name, SECONDS, true)
	var result := ResourceSaver.save(library, SPRINT_PATH, ResourceSaver.FLAG_COMPRESS)
	model.free()
	quit(result)


func _tangent(keys: Array, i: int, channel: int) -> float:
	if keys == STEP_PATH and i % (keys.size() - 1) <= 1:
		return -STRIDE / CYCLE if channel == 1 else 0.0
	return super(keys, i, channel)


func _pose(name: StringName, phase: float) -> void:
	var torso := _sample(TRUNK, fposmod(phase, 1.0), true)
	var effort := 0.0 if name == &"Run" else (1.0 if name == &"Sprint" else 2.0)
	# Speed changes the stance itself: more lean, hip/shoulder counter-turn
	# and knee recovery, while the planted foot path stays shared.
	var lean := torso[4] + effort * 3.6
	var hip_yaw := torso[1] * (1.0 + effort * .10)
	var shoulder_yaw := torso[2] * (1.0 + effort * .18)
	_pelvis(Vector3(torso[3], torso[0], 0), hip_yaw, -hip_yaw * .12, 9 + effort * .7)
	_orient("Spine", lean + 2.5, shoulder_yaw * .32)
	_orient("Chest", lean + 4.0, shoulder_yaw, hip_yaw * .22)
	_orient("Neck", 12 + effort * 1.5, shoulder_yaw * .18)
	_orient("Head", 4)
	for side: String in [".L", ".R"]:
		var left := side == ".L"
		var lateral := 1.0 if left else -1.0
		var t := fposmod(phase + (0.0 if left else .5), 1.0)
		var foot := _sample(STEP_PATH, t, true)
		# Lift during recovery only. All profiles share the support path
		# and pelvis height, even halfway through a blend.
		foot[1] += .034 * effort * smoothstep(.30, .56, t) * (1.0 - smoothstep(.72, .93, t))
		_leg(side, Vector3(lateral * RUN_HALF_WIDTH, foot[1], foot[0]), foot[2], Vector3.BACK, true)
		_orient("Clavicle" + side, lean + 4.0, shoulder_yaw, hip_yaw * .22)
		var arm := _sample(PUMP, t, true)
		# A stronger drive comes from the elbow and a slightly longer pump,
		# not from racing the reversal.
		_arm(side, lateral, arm[0] * (1.0 + .06 * effort), arm[1] + 2.5 * effort,
			maxf(.18, arm[2] - .02 * effort))
