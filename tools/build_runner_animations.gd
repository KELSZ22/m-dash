## Offline authoring tool: Godot --headless --path . --script tools/build_runner_animations.gd
## Writes animation resources only; never changes the character mesh, skin or rest rig.
extends SceneTree

const RIG = preload("res://assets/models/characters/runner_rig.scn")
const OUTPUT := "res://assets/animations/runner_motion.tres"
const CYCLE := 32.0
const RUN_SECONDS := CYCLE / 30.0
# Per-leg frames from strike, forward reach, ankle height and pitch.
# Match five metres of travel per cycle through the flat support interval.
const RUN_HALF_WIDTH := .061
const FOOT := [
	[0, .392, .120, 0.0], [4, -.233, .120, 0.0],
	[6, -.495, .228, 36.0], [8, -.594, .318, 58.0],
	[12, -.685, .453, 84.0], [16, -.597, .540, 90.0],
	[20, -.340, .612, 80.0], [22, -.176, .635, 70.0], [24, -.010, .624, 58.0],
	[26, .162, .578, 36.0], [28, .360, .505, 16.0],
	[30, .544, .282, -7.0], [31, .523, .175, -5.0], [32, .392, .120, 0.0]]
# Left support first internally for the slide's lunge. Run starts half a
# cycle later on the right. Frame, height, hip/chest yaw, weight shift, pitch.
const BODY := [
	[0, .828, -6.5, 9.0, .014, 18.4], [4, .798, 0.0, 1.5, .020, 19.5],
	[8, .854, 6.5, -9.0, .006, 17.6], [12, .886, 10.0, -12.0, -.012, 16.2],
	[16, .828, 6.5, -9.0, -.014, 18.4], [20, .798, 0.0, -1.5, -.020, 19.5],
	[24, .854, -6.5, 9.0, -.006, 17.6], [28, .886, -10.0, 12.0, .012, 16.2],
	[32, .828, -6.5, 9.0, .014, 18.4]]
# Upper arm swing, elbow flexion, lateral elbow drive.
const ARM := [[0, -88.0, 82.0, .54], [4, -48.0, 88.0, .40],
	[8, 10.0, 98.0, .28], [12, 38.0, 104.0, .24],
	[16, 22.0, 94.0, .27], [20, -10.0, 90.0, .34],
	[24, -52.0, 84.0, .46], [28, -96.0, 82.0, .56], [32, -88.0, 82.0, .54]]

var skeleton: Skeleton3D
var library := AnimationLibrary.new()
var rest: Array[Transform3D] = []


func _global_pose(index: int) -> Transform3D:
	# Compose authored local poses directly. Godot's final global-pose cache is
	# updated by the skeleton process, not during this offline sampling loop.
	var pose := skeleton.get_bone_pose(index)
	var parent := skeleton.get_bone_parent(index)
	while parent >= 0:
		pose = skeleton.get_bone_pose(parent) * pose
		parent = skeleton.get_bone_parent(parent)
	return pose


func _initialize() -> void:
	var model := RIG.instantiate()
	root.add_child(model)
	skeleton = model.find_child("Skeleton3D", true, false) as Skeleton3D
	for i in skeleton.get_bone_count():
		rest.append(skeleton.get_bone_global_rest(i))
	_bake(&"Run", RUN_SECONDS, true)
	_bake(&"Sprint", RUN_SECONDS, true)
	_bake(&"Idle", 1.0, true)
	_bake(&"JumpStart", .10, false)
	_bake(&"JumpRise", .22, false)
	_bake(&"JumpApex", .12, false)
	_bake(&"Fall", .31, false)
	for name in [&"LandLight", &"LandNormal", &"LandHeavy"]:
		_bake(name, .11, false)
	_bake(&"Recovery", .09, false)
	_bake(&"SlideEnter", .14, false)
	_bake(&"SlideLoop", .4, true)
	_bake(&"SlideExit", .18, false)
	_bake(&"FrontFlip", .52, false)
	for name in [&"HitLight", &"HitSideLeft", &"HitSideRight", &"HitHeavy", &"HitAirborne", &"HitSlide"]:
		_bake(name, .24, false)
	_bake(&"Stumble", .13, false)
	_bake(&"Caught", .62, false)
	_bake(&"Tag", .62, false)
	DirAccess.make_dir_recursive_absolute("res://assets/animations")
	var result := ResourceSaver.save(library, OUTPUT)
	model.free()
	print("Baked twenty-four in-place skeletal clips: ", error_string(result))
	quit(result)


# Periodic Hermite tangents keep limbs moving through intermediate poses.
# Flatten extrema and match the planted ankle to the belt speed at both ends.
func _tangent(keys: Array, i: int, channel: int) -> float:
	var count := keys.size() - 1
	i %= count
	if keys == FOOT and i <= 1:
		return -5.0 / CYCLE if channel == 1 else 0.0
	var prev: Array = keys[(i + count - 1) % count]
	var key: Array = keys[i]
	var next: Array = keys[i + 1]
	var left: float = (key[channel] - prev[channel]) / (key[0] - prev[0] + (CYCLE if i == 0 else 0.0))
	var right: float = (next[channel] - key[channel]) / (next[0] - key[0])
	return 0.0 if left * right <= 0.0 else 2.0 * left * right / (left + right)


func _sample(keys: Array, phase: float, cyclic := false) -> Array[float]:
	cyclic = cyclic or keys == FOOT or keys == BODY or keys == ARM
	if cyclic:
		phase *= CYCLE
	# Non-cyclic stunt keys retain their authored ease-in and ease-out.
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if phase > float(b[0]):
			continue
		var t := clampf((phase - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
		var eased := smoothstep(0.0, 1.0, t)
		var values: Array[float] = []
		for j in range(1, a.size()):
			var value := lerpf(float(a[j]), float(b[j]), eased)
			if cyclic:
				var span: float = b[0] - a[0]
				value += span * t * (1.0 - t) * ((1.0 - t) * _tangent(keys, i, j)
					- t * _tangent(keys, i + 1, j))
			values.append(value)
		return values
	return []


func _orient(bone: String, pitch: float, yaw: float = 0.0, roll: float = 0.0) -> void:
	var i := skeleton.find_bone(bone)
	var rotation := Quaternion.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), deg_to_rad(roll)))
	_set_global_rotation(i, rotation * rest[i].basis.get_rotation_quaternion())


func _set_global_rotation(i: int, rotation: Quaternion) -> void:
	var parent := skeleton.get_bone_parent(i)
	var parent_rotation := _global_pose(parent).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(i, (parent_rotation.inverse() * rotation).normalized())


func _point(bone: String, direction: Vector3) -> void:
	var i := skeleton.find_bone(bone)
	var rotation := Quaternion(rest[i].basis.y.normalized(), direction.normalized())
	_set_global_rotation(i, rotation * rest[i].basis.get_rotation_quaternion())


func _pelvis(position: Vector3, yaw: float = 0.0, roll: float = 0.0, pitch: float = 0.0) -> void:
	_orient("Pelvis", pitch, yaw, roll)
	var i := skeleton.find_bone("Pelvis")
	var parent := skeleton.get_bone_parent(i)
	skeleton.set_bone_pose_position(i, _global_pose(parent).affine_inverse() * position)


func _leg(side: String, ankle: Vector3, pitch: float, pole: Vector3 = Vector3(0, 0, 1),
		align_stride: bool = false) -> void:
	var thigh := skeleton.find_bone("Thigh" + side)
	var shin := skeleton.find_bone("Shin" + side)
	var foot := skeleton.find_bone("Foot" + side)
	var hip := _global_pose(thigh).origin
	var l1 := rest[thigh].origin.distance_to(rest[shin].origin)
	var l2 := rest[shin].origin.distance_to(rest[foot].origin)
	var axis := (ankle - hip).normalized()
	var distance := clampf(ankle.distance_to(hip), absf(l1 - l2) + .001, l1 + l2 - .001)
	# A fixed forward pole loses its direction as the heel rises behind the
	# hip. Keep the running knee in the forward/vertical plane through recovery.
	var bend := axis.cross(Vector3.RIGHT).normalized() if align_stride else pole.slide(axis).normalized()
	var along := (distance * distance + l1 * l1 - l2 * l2) / (2.0 * distance)
	var knee := axis * along + bend * sqrt(maxf(0.0, l1 * l1 - along * along))
	_point("Thigh" + side, knee)
	_point("Shin" + side, axis * distance - knee)
	# Positive foot pitch lifts the heel as the toe pushes off.
	if align_stride:
		# Remove the rig's toe-out in rest space before rolling over the toe.
		var toes := skeleton.find_bone("Toes" + side)
		var forward := rest[toes].origin - rest[foot].origin
		var align := Quaternion(Vector3.UP, -atan2(forward.x, forward.z))
		var roll := Quaternion(Vector3.RIGHT, deg_to_rad(pitch))
		var toe_roll := Quaternion(Vector3.RIGHT, deg_to_rad(pitch * .65))
		_set_global_rotation(foot, roll * align * rest[foot].basis.get_rotation_quaternion())
		_set_global_rotation(toes, toe_roll * align * rest[toes].basis.get_rotation_quaternion())
	else:
		_orient("Foot" + side, pitch)
		_orient("Toes" + side, pitch * .65)


func _arm(side: String, sign_value: float, swing: float, elbow: float, outward: float = 0.0) -> void:
	var upper := deg_to_rad(swing)
	var lower := deg_to_rad(swing + elbow)
	_point("UpperArm" + side, Vector3(sign_value * (outward if outward > 0.0 else .26), -cos(upper), sin(upper)))
	if outward == 0.0:
		_point("Forearm" + side, Vector3(-sign_value * .16, -cos(lower), sin(lower)))
		_point("Hand" + side, Vector3(-sign_value * .14, -cos(lower - .08), sin(lower - .08)))
		return
	# Bring the lead hand up and towards the sternum, trailing wrist loose.
	var drive := smoothstep(-55.0, 30.0, swing)
	var inward := lerpf(.12, .30, drive)
	_point("Forearm" + side, Vector3(-sign_value * inward, -cos(lower), sin(lower)))
	var wrist := lower + lerpf(-.14, .15, drive)
	var axis := Vector3(-sign_value * (inward + .16), -cos(wrist), sin(wrist)).normalized()
	var hand := skeleton.find_bone("Hand" + side)
	var aim := Quaternion(rest[hand].basis.y.normalized(), axis)
	# The open palm is oblique in the A-pose. Roll it inward around the wrist.
	var normal := aim * Vector3(sign_value * .69, .45, .56)
	var twist := normal.slide(axis).signed_angle_to((Vector3.RIGHT * sign_value).slide(axis), axis)
	_set_global_rotation(hand, Quaternion(axis, twist) * aim * rest[hand].basis.get_rotation_quaternion())



func _run_pose(phase: float, sprint: bool = false) -> void:
	var torso := _sample(BODY, phase)
	var lean := torso[4] + (4.0 if sprint else 0.0)
	_pelvis(Vector3(torso[3], torso[0], 0), torso[1], 0.0, 10.0 if sprint else 8.5)
	_orient("Spine", lean + 2.5, torso[2] * .28)
	_orient("Chest", lean + 4.0, torso[2])
	# Counter-extend through the neck rather than tipping the entire model.
	# The head looks ahead while the torso carries the athletic forward slant.
	_orient("Neck", 12.0 if sprint else 10.0, torso[2] * .22)
	_orient("Head", 3.0, 0.0)
	for side in [".L", ".R"]:
		var sign_value := 1.0 if side == ".L" else -1.0
		var p := fposmod(phase + (0.0 if side == ".L" else .5), 1.0)
		var foot := _sample(FOOT, p)
		_leg(side, Vector3(sign_value * RUN_HALF_WIDTH, foot[1], foot[0]), foot[2], Vector3.BACK, true)
		_orient("Clavicle" + side, lean + 4.0, torso[2])
		var arm := _sample(ARM, p)
		_arm(side, sign_value, arm[0] * (1.08 if sprint else 1.0), arm[1], arm[2] * (1.08 if sprint else 1.0))


# Pose channels in rig space (+Z forward). Hips, pitch, twist, left and
# right ankle (reach, height, pitch), then the opposing arm drives.
const LOAD := [.71, 31, -4, -.25, .20, 26, .14, .13, 0, -32, 64, -55, 45]
const DRIVE := [.85, 24, -8, -.46, .245, 32, .19, .48, 31, 25, 89, -68, 64]
const RISE := [.87, 21, -10, -.60, .345, 55, .24, .56, 35, 36, 87, -75, 62]
const TUCK := [.81, 25, -6, -.11, .48, 36, .33, .51, 18, 29, 83, -51, 77]
const OPEN := [.80, 26, -4, .04, .39, 22, .40, .38, 5, 16, 66, -39, 58]
const STRIKE := [.82, 21, -5, -.18, .155, 10, .30, .121, 0, 8, 59, -47, 57]
const READY := [.728, 28, -4, -.28, .174, 16, .08, .122, 0, 7, 74, -46, 73]
const STEP := [.828, 18.4, -9, -.652, .548, 90, .392, .121, 0, 22, 94, -88, 82]


func _athletic_pose(a: Array, b: Array, weight: float) -> void:
	var v: Array[float] = []
	for i in a.size():
		v.append(lerpf(a[i], b[i], weight))
	_pelvis(Vector3(0, v[0], 0), -v[2] * .55, 0, v[1] * .42)
	_orient("Spine", v[1], v[2] * .4)
	_orient("Chest", v[1] + 4, v[2])
	_orient("Neck", v[1] * .5)
	_orient("Head", 4 + (v[1] - 18) * .2)
	_leg(".L", Vector3(.095, v[4], v[3]), v[5], Vector3(.14, 0, 1))
	_leg(".R", Vector3(-.095, v[7], v[6]), v[8], Vector3(-.14, 0, 1))
	_orient("Clavicle.L", v[1], v[2])
	_orient("Clavicle.R", v[1], v[2])
	_arm(".L", 1, v[9], v[10], .29)
	_arm(".R", -1, v[11], v[12], .37)


func _impact(name: StringName, phase: float) -> void:
	var depth := .62
	if name == &"LandLight":
		depth = .705
	elif name == &"LandHeavy":
		depth = .51
	var compressed := [depth, 30 + (.71 - depth) * 60, -2, -.16, .13, 2,
		.13, .121, 0, -9, 57, -57, 52]
	if phase < .60:
		_athletic_pose(STRIKE, compressed, smoothstep(0, .60, phase))
	else:
		_athletic_pose(compressed, READY, smoothstep(.60, 1, phase))


func _slide_pose(rise: float, settle: float = 0.0) -> void:
	# Reference slide: long lead leg, tucked trail knee, torso 30-40°,
	# head forward, right hand supporting, left arm trailing.
	var t := smoothstep(0, 1, rise)
	var pitch := lerpf(40.0 + settle * 1.5, 22.0, t)
	_pelvis(Vector3(lerpf(.018, 0.0, t), lerpf(.246 - settle * .006, .58, t), lerpf(-.070, 0.0, t)),
		lerpf(-10.0, -6.0, t), lerpf(3.0, 0.0, t), lerpf(2.0, 8.0, t))
	_orient("Spine", pitch, lerpf(-5.0, -2.0, t))
	_orient("Chest", pitch + 2.0, lerpf(7.0, 3.0, t))
	_orient("Neck", lerpf(13.0, 8.0, t), 1.0)
	_orient("Head", lerpf(12.0, 4.0, t))
	_leg(".L", Vector3(.068, .134, .790).lerp(Vector3(.10, .145, .30), t),
		lerpf(0.0, 4.0, t), Vector3(.05, .08, 1.0))
	# Drive the trail knee into the floor so the shin folds under the hip.
	_leg(".R", Vector3(-.160, .152, -.450).lerp(Vector3(-.10, .168, -.26), t),
		lerpf(2.0, 12.0, t), Vector3(-.22, -.075, -.24))
	_orient("Clavicle.L", pitch, 6.0)
	_orient("Clavicle.R", pitch, 8.0)
	# Left arm trails behind the torso for balance.
	_arm(".L", 1, lerpf(-82.0, -24.0, t), lerpf(22.0, 68.0, t))
	_point("Hand.L", Vector3(.08, -.12, -.99).lerp(Vector3(.10, -.42, -.90), t))
	# Right hand plants beside the hip, then lifts on recovery.
	_point("UpperArm.R", Vector3(-.22, -.97, .08).lerp(Vector3(-.32, -.92, -.10), t))
	_point("Forearm.R", Vector3(-.08, -.99, .12).lerp(Vector3(.16, -.80, .40), t))
	_point("Hand.R", Vector3(-.04, -.42, .90).lerp(Vector3(.20, -.70, .50), t))


func _slide_transition(phase: float, entering: bool) -> void:
	# Blend continuously from the run or ready pose into the low slide.
	# Feet follow a lifted path so the right toe does not arc through the floor.
	var drop := phase if entering else 1.0 - phase
	if entering:
		_run_pose(.5)
	else:
		_athletic_pose(READY, READY, 0)
	var start_left := _global_pose(skeleton.find_bone("Foot.L")).origin
	var start_right := _global_pose(skeleton.find_bone("Foot.R")).origin
	var start: Array[Transform3D] = []
	for i in skeleton.get_bone_count():
		start.append(skeleton.get_bone_pose(i))
	_slide_pose(1.0 - drop, .12 * sin(drop * PI) if entering else 0.0)
	var t := smoothstep(0.0, 1.0, drop)
	for i in range(1, skeleton.get_bone_count()):
		skeleton.set_bone_pose(i, start[i].interpolate_with(skeleton.get_bone_pose(i), t))
	var end_left := Vector3(.068, .134, .790).lerp(Vector3(.10, .145, .30), 1.0 - drop)
	var end_right := Vector3(-.160, .152, -.450).lerp(Vector3(-.10, .168, -.26), 1.0 - drop)
	var lift := .045 * sin(drop * PI)
	var left := start_left.lerp(end_left, t)
	var right := start_right.lerp(end_right, t)
	left.y = maxf(left.y, .148) + lift
	right.y = maxf(right.y, .140) + lift
	_leg(".L", left, lerpf(0.0, 6.0, t), Vector3(.10, .04, 1.0))
	_leg(".R", right, lerpf(12.0, 16.0, t), Vector3(-.22, -.075, -.24).lerp(Vector3(-.20, .04, 1.0), 1.0 - drop))
	_lift_low_feet()
	_lift_low_feet()


func _lift_low_feet() -> void:
	for side in [".L", ".R"]:
		var toes := skeleton.find_bone("Toes" + side)
		var foot := skeleton.find_bone("Foot" + side)
		var toe_y := _global_pose(toes).origin.y
		if toe_y >= .056:
			continue
		var ankle := _global_pose(foot).origin
		ankle.y += .056 - toe_y + .018
		var pole := Vector3(.12 if side == ".L" else -.12, 0.0, 1.0)
		_leg(side, ankle, 10.0, pole)


# The lead arm braces before the trailing leg steps through. Keep both
# supports close to the floor while the torso, hips and arms take the load.
const BRACE := [.76, 30, -12, -.39, .21, 24, .24, .122, 0, 71, 18, -62, 44]
const STAGGER := [.615, 43, 9, -.21, .135, 4, .14, .122, 0, -28, 43, 21, 40]
const CATCH_STEP := [.715, 34, -10, .13, .122, 0, -.25, .18, 19, -54, 67, 7, 64]
const CAPTURE := [.647, 24, 20, -.19, .123, 0, .22, .122, 0, 17, 73, -18, 99]


func _reaction_pose(name: StringName, phase: float) -> void:
	var rise := smoothstep(0, .42, phase)
	var release := smoothstep(.42, 1, phase)
	var pulse := rise * (1.0 - release)
	match name:
		&"HitSlide":
			_slide_pose(0, pulse * .16)
			_arm(".L", 1, -82 - pulse * 6, 22 + pulse * 6)
			_point("Hand.L", Vector3(.08, -.10, -.99))
		&"HitAirborne":
			var recoil := [.765, 10, 14, -.34, .38, 37, .27, .47, 5, 49, 65, -68, 47]
			if phase < .42:
				_athletic_pose(OPEN, recoil, rise)
			else:
				_athletic_pose(recoil, STRIKE, release)
		&"HitLight":
			var brush := [.76, 25, 10, -.33, .22, 20, .20, .121, 0, 5, 76, -42, 77]
			if phase < .42:
				_athletic_pose(STEP, brush, rise)
			else:
				_athletic_pose(brush, READY, release)
		&"HitSideLeft", &"HitSideRight":
			var direction := 1.0 if name == &"HitSideLeft" else -1.0
			_athletic_pose(READY, STAGGER, rise)
			_orient("Spine", 28 + 15 * rise, direction * 12 * pulse, direction * 13 * pulse)
			_orient("Chest", 32 + 15 * rise, direction * 31 * pulse + 9 * release, direction * 19 * pulse)
			_orient("Head", 7, direction * 8 * pulse, direction * 6 * pulse)
			_arm(".L", 1, 7 - 35 * rise + direction * 36 * pulse, 74 - 31 * rise, .29 + .6 * pulse)
			_arm(".R", -1, -46 + 67 * rise - direction * 36 * pulse, 73 - 33 * rise, .37 + .6 * pulse)
		&"HitHeavy":
			if phase < .42:
				_athletic_pose(READY, BRACE, rise)
			else:
				_athletic_pose(BRACE, STAGGER, release)
		&"Stumble":
			if phase < .42:
				_athletic_pose(STAGGER, CATCH_STEP, rise)
			else:
				_athletic_pose(CATCH_STEP, READY, release)
		&"Caught":
			_athletic_pose(READY, CAPTURE, smoothstep(0, .83, phase))
			_orient("Head", 7 + pulse * 11, -22 * smoothstep(.1, .85, phase))
		&"Tag":
			var reach := smoothstep(0, .36, phase)
			_athletic_pose(READY, [.75, 18, -14, -.23, .123, 0, .16, .121, 0, 9, 67, 32, 45], reach)
			_point("UpperArm.R", Vector3(-.18, -.65, .73).lerp(Vector3(-.54, -.3, .8), reach))
			_point("Forearm.R", Vector3(-.24, .4, .8).lerp(Vector3(-.6, -.5, .65), release))
			_point("Hand.R", Vector3(-.6, -.5, .65))


func _pose(name: StringName, phase: float) -> void:
	match name:
		&"HitLight", &"HitHeavy", &"HitSideLeft", &"HitSideRight", &"HitSlide", &"HitAirborne", &"Stumble", &"Caught", &"Tag":
			_reaction_pose(name, phase)
		&"FrontFlip":
			_front_flip_pose(phase)
		&"Run", &"Sprint":
			_run_pose(fposmod(phase + .5, 1.0), name == &"Sprint")
		&"SlideLoop":
			_slide_pose(0, .25 * smoothstep(0, .5, minf(phase, 1.0 - phase)))
		&"SlideEnter", &"SlideExit":
			_slide_transition(phase, name == &"SlideEnter")
		&"JumpStart":
			if phase < .33:
				_athletic_pose(STEP, LOAD, smoothstep(0, .33, phase))
			else:
				_athletic_pose(LOAD, DRIVE, smoothstep(.33, 1, phase))
		&"JumpRise":
			_athletic_pose(DRIVE, RISE, smoothstep(0, 1, phase))
		&"JumpApex":
			_athletic_pose(RISE, TUCK, smoothstep(0, 1, phase))
		&"Fall":
			if phase < .4:
				_athletic_pose(TUCK, OPEN, smoothstep(0, .4, phase))
			else:
				_athletic_pose(OPEN, STRIKE, smoothstep(.4, 1, phase))
		&"LandLight", &"LandNormal", &"LandHeavy":
			_impact(name, phase)
		&"Recovery":
			_athletic_pose(READY, STEP, smoothstep(0, 1, phase))
		&"Idle":
			_pelvis(Vector3(0, .89, 0))
			_orient("Spine", 4)
			_orient("Chest", 4)
			_orient("Neck", 2)
			_orient("Head", 0)
			for side in [".L", ".R"]:
				var sign_value := 1.0 if side == ".L" else -1.0
				_leg(side, Vector3(sign_value * .09, .12, 0), 0)
				_orient("Clavicle" + side, 4)
				_arm(side, sign_value, 0, 12)


func _front_flip_pose(phase: float) -> void:
	# One in-place somersault around the pelvis: drive, tuck, rotate, open.
	# Dense quaternion keys retain the forward winding through 360 degrees.
	var keys := [[0.0, 0.0, 0.0], [.12, 22.0, .45], [.28, 98.0, 1.0],
		[.46, 196.0, 1.0], [.64, 286.0, .95], [.82, 352.0, .30],
		[.92, 360.0, 0.0], [1.0, 360.0, 0.0]]
	var pose := _sample(keys, phase)
	var tuck := pose[1]
	_pelvis(Vector3(0, lerpf(.78, .90, tuck), 0))
	_orient("Spine", lerpf(12.0, 24.0, tuck))
	_orient("Chest", lerpf(17.0, 35.0, tuck))
	_orient("Neck", lerpf(2.0, 22.0, tuck))
	_orient("Head", lerpf(0.0, 30.0, tuck))
	for side in [".L", ".R"]:
		var sign_value := 1.0 if side == ".L" else -1.0
		var airborne := Vector3(sign_value * .09, .29 if side == ".L" else .36,
			.21 if side == ".L" else -.20)
		var folded := Vector3(sign_value * .11, .68, .25)
		_leg(side, airborne.lerp(folded, tuck), lerpf(0.0, 25.0, tuck),
			Vector3(sign_value * .12, tuck, 1.0))
		_orient("Clavicle" + side, lerpf(12.0, 32.0, tuck))
		_arm(side, sign_value, lerpf(20.0 if side == ".L" else -30.0, 20.0, tuck),
			lerpf(90.0, 60.0, tuck))
	var pelvis := skeleton.find_bone("Pelvis")
	var rotation := Quaternion(Vector3.RIGHT, deg_to_rad(pose[0]))
	_set_global_rotation(pelvis, rotation * _global_pose(pelvis).basis.get_rotation_quaternion())


func _bake(name: StringName, seconds: float, loop: bool) -> void:
	var clip := Animation.new()
	clip.length = seconds
	clip.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	# Extra samples around near-extension prevent the ankle dipping between keys.
	var sample_rate := 120.0
	if name == &"FrontFlip":
		sample_rate = 60.0
	elif name in [&"SlideEnter", &"SlideExit", &"GroundRoll"]:
		sample_rate = 240.0
	var frames := 128 if name in [&"Run", &"Sprint", &"PressureSprint", &"DashSprint"] else ceili(seconds * sample_rate)
	for i in range(1, skeleton.get_bone_count()):
		var track := clip.add_track(Animation.TYPE_ROTATION_3D)
		clip.track_set_path(track, NodePath("Athlete/Skeleton3D:" + skeleton.get_bone_name(i)))
	var position_track := clip.add_track(Animation.TYPE_POSITION_3D)
	clip.track_set_path(position_track, ^"Athlete/Skeleton3D:Pelvis")
	for frame in range(frames + 1):
		var phase := float(frame) / frames
		skeleton.reset_bone_poses()
		_pose(name, phase)
		for i in range(1, skeleton.get_bone_count()):
			var rotation := skeleton.get_bone_pose_rotation(i).normalized()
			if frame > 0:
				var previous: Quaternion = clip.track_get_key_value(i - 1, frame - 1)
				if previous.dot(rotation) < 0.0:
					rotation = -rotation
			clip.rotation_track_insert_key(i - 1, phase * seconds, rotation)
		clip.position_track_insert_key(position_track, phase * seconds,
			skeleton.get_bone_pose_position(skeleton.find_bone("Pelvis")))
	library.add_animation(name, clip)

