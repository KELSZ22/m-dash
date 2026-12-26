## Offline authoring tool: Godot --headless --path . --script tools/build_runner_animations.gd
## Writes animation resources only; never changes the character mesh, skin or rest rig.
extends SceneTree

const RIG = preload("res://assets/models/characters/runner_rig.scn")
const OUTPUT := "res://assets/animations/runner_motion.tres"
# Phase, forward reach, ankle height, foot pitch. Stance travels backwards at
# exactly five metres per cycle. Recovery folds at the knee before reaching out.
const FOOT := [
	[0.0, .35, .119, 0.0], [.05, .10, .119, 0.0], [.10, -.15, .119, 0.0],
	[.15, -.40, .163, 22.0], [.20, -.57, .273, 49.0], [.28, -.71, .48, 76.0],
	[.37, -.62, .64, 89.0], [.46, -.40, .68, 83.0], [.58, -.07, .60, 65.0],
	[.69, .22, .44, 36.0], [.80, .45, .30, 8.0], [.89, .57, .218, -6.0],
	[.94, .55, .161, -5.0], [.98, .445, .126, -2.0], [1.0, .35, .119, 0.0]]
# Authored contact, compression, toe-off and flight poses (half cycle mirrored).
# Phase, pelvis height, pelvis yaw, chest yaw, lateral weight shift.
const BODY := [
	[0.0, .854, -4.0, 5.0, .012], [.10, .840, 0.0, 0.0, .018],
	[.25, .905, 7.0, -8.0, 0.0], [.40, .888, 6.0, -7.0, -.012],
	[.50, .854, 4.0, -5.0, -.012], [.60, .840, 0.0, 0.0, -.018],
	[.75, .905, -7.0, 8.0, 0.0], [.90, .888, -6.0, 7.0, .012],
	[1.0, .854, -4.0, 5.0, .012]]
# Phase, humerus swing, elbow flexion. Opposite arm is offset by half a cycle.
const ARM := [[0.0, -39.0, 83.0], [.15, 9.0, 82.0], [.35, 35.0, 77.0],
	[.50, 24.0, 80.0], [.70, -25.0, 96.0], [.85, -56.0, 94.0], [1.0, -39.0, 83.0]]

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
	_bake(&"Run", .5, true)
	_bake(&"Sprint", .5, true)
	_bake(&"Idle", 1.0, true)
	_bake(&"Jump", .24, false)
	_bake(&"Fall", .3, true)
	_bake(&"Land", .14, false)
	_bake(&"SlideEnter", .14, false)
	_bake(&"SlideLoop", .4, true)
	_bake(&"SlideExit", .18, false)
	DirAccess.make_dir_recursive_absolute("res://assets/animations")
	var result := ResourceSaver.save(library, OUTPUT)
	model.free()
	print("Baked nine in-place skeletal clips: ", error_string(result))
	quit(result)


func _sample(keys: Array, phase: float) -> Array[float]:
	# Shape-preserving cubic smoothstep; stance segments stay linear for foot lock.
	for i in range(keys.size() - 1):
		var a: Array = keys[i]
		var b: Array = keys[i + 1]
		if phase > float(b[0]):
			continue
		var t := clampf((phase - float(a[0])) / (float(b[0]) - float(a[0])), 0.0, 1.0)
		var eased := smoothstep(0.0, 1.0, t)
		var values: Array[float] = []
		for j in range(1, a.size()):
			var weight := t if keys == FOOT and i < 2 else eased
			values.append(lerpf(float(a[j]), float(b[j]), weight))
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


func _pelvis(position: Vector3, yaw: float = 0.0, roll: float = 0.0) -> void:
	_orient("Pelvis", 0.0, yaw, roll)
	var i := skeleton.find_bone("Pelvis")
	var parent := skeleton.get_bone_parent(i)
	skeleton.set_bone_pose_position(i, _global_pose(parent).affine_inverse() * position)


func _leg(side: String, ankle: Vector3, pitch: float, pole: Vector3 = Vector3(0, 0, 1)) -> void:
	var thigh := skeleton.find_bone("Thigh" + side)
	var shin := skeleton.find_bone("Shin" + side)
	var foot := skeleton.find_bone("Foot" + side)
	var hip := _global_pose(thigh).origin
	var l1 := rest[thigh].origin.distance_to(rest[shin].origin)
	var l2 := rest[shin].origin.distance_to(rest[foot].origin)
	var axis := (ankle - hip).normalized()
	var distance := clampf(ankle.distance_to(hip), absf(l1 - l2) + .001, l1 + l2 - .001)
	var bend := (pole - axis * pole.dot(axis)).normalized()
	var along := (distance * distance + l1 * l1 - l2 * l2) / (2.0 * distance)
	var knee := axis * along + bend * sqrt(maxf(0.0, l1 * l1 - along * along))
	_point("Thigh" + side, knee)
	_point("Shin" + side, axis * distance - knee)
	# Positive foot pitch lifts the heel as the toe pushes off.
	_orient("Foot" + side, pitch)
	_orient("Toes" + side, pitch * .65)


func _arm(side: String, sign_value: float, swing: float, elbow: float) -> void:
	var upper := deg_to_rad(swing)
	var lower := deg_to_rad(swing + elbow)
	_point("UpperArm" + side, Vector3(sign_value * .26, -cos(upper), sin(upper)))
	_point("Forearm" + side, Vector3(-sign_value * .16, -cos(lower), sin(lower)))
	_point("Hand" + side, Vector3(-sign_value * .14, -cos(lower - .08), sin(lower - .08)))


func _run_pose(phase: float, sprint: bool = false) -> void:
	var torso := _sample(BODY, phase)
	_pelvis(Vector3(torso[3], torso[0], 0), torso[1])
	_orient("Spine", 10.0 if sprint else 7.0, torso[2] * .25)
	_orient("Chest", 15.0 if sprint else 11.0, torso[2])
	_orient("Neck", 5.0, torso[2] * .25)
	_orient("Head", 1.5, 0.0)
	for side in [".L", ".R"]:
		var sign_value := 1.0 if side == ".L" else -1.0
		var p := fposmod(phase + (0.0 if side == ".L" else .5), 1.0)
		var foot := _sample(FOOT, p)
		_leg(side, Vector3(sign_value * .075, foot[1], foot[0]), foot[2], Vector3(sign_value * .1, 0, 1))
		_orient("Clavicle" + side, 11.0, torso[2])
		var arm := _sample(ARM, p)
		_arm(side, sign_value, arm[0], arm[1])


func _slide_pose(recovery: float = 0.0) -> void:
	# Asymmetric seated slide: one leg extended, the other folded; shoulders back,
	# arms bracing beside the hips. No scaled bones or mesh transforms.
	_pelvis(Vector3(0, .225, -.02), -8.0)
	_orient("Spine", -67.0, -5.0)
	_orient("Chest", -68.0, 5.0)
	_orient("Neck", -54.0)
	_orient("Head", -44.0)
	_leg(".L", Vector3(.10, .145, .69), -9.0, Vector3(.15, 1, .1))
	_leg(".R", Vector3(-.14, .13, .08), -3.0, Vector3(-.3, 1, .35))
	for side in [".L", ".R"]:
		var sign_value := 1.0 if side == ".L" else -1.0
		_orient("Clavicle" + side, -58.0, 5.0)
		_arm(side, sign_value, -72.0, 135.0)
	if recovery > 0.0:
		var low: Array[Transform3D] = []
		for i in skeleton.get_bone_count():
			low.append(skeleton.get_bone_pose(i))
		_lunge_pose()
		var lunge: Array[Transform3D] = []
		for i in skeleton.get_bone_count():
			lunge.append(skeleton.get_bone_pose(i))
		_run_pose(0.0)
		var weight := recovery / .55 if recovery < .55 else (recovery - .55) / .45
		for i in range(1, skeleton.get_bone_count()):
			var target := skeleton.get_bone_pose(i)
			if recovery < .55:
				skeleton.set_bone_pose(i, low[i].interpolate_with(lunge[i], weight))
			else:
				skeleton.set_bone_pose(i, lunge[i].interpolate_with(target, weight))
		# Pose blending alone traces arcs through the ground. Author the support
		# foot trajectory explicitly and solve the knees at each sampled key.
		var left := _sample(FOOT, 0.0)
		var right := _sample(FOOT, .5)
		var left_ankle := Vector3(.10, .145, .69).lerp(Vector3(.09, .13, .46), weight)
		var right_ankle := Vector3(-.14, .13, .08).lerp(Vector3(-.10, .16, -.38), weight)
		if recovery >= .55:
			left_ankle = Vector3(.09, .13, .46).lerp(Vector3(.075, left[1], left[0]), weight)
			right_ankle = Vector3(-.10, .16, -.38).lerp(Vector3(-.075, right[1], right[0]), weight)
		var left_pitch := lerpf(-9.0, 0.0, weight) if recovery < .55 else lerpf(0.0, left[2], weight)
		var right_pitch := lerpf(-3.0, 0.0, weight) if recovery < .55 else lerpf(0.0, right[2], weight)
		_leg(".L", left_ankle, left_pitch, Vector3(.15, 1.0 - recovery, recovery))
		_leg(".R", right_ankle, right_pitch, Vector3(-.15, 1.0 - recovery, recovery))


func _lunge_pose() -> void:
	# Reference sequence: plant, lower through a lunge, then extend into the slide.
	# Reverse this supported pose to push off the ground during recovery.
	_pelvis(Vector3(0, .48, 0), -4.0)
	_orient("Spine", 24.0)
	_orient("Chest", 28.0, 6.0)
	_orient("Neck", 9.0)
	_orient("Head", 2.0)
	for side in [".L", ".R"]:
		var sign_value := 1.0 if side == ".L" else -1.0
		_orient("Clavicle" + side, 24.0, 6.0)
		_arm(side, sign_value, -12.0 if side == ".L" else -42.0, 95.0 if side == ".L" else 65.0)


func _pose(name: StringName, phase: float) -> void:
	match name:
		&"Run", &"Sprint":
			_run_pose(phase, name == &"Sprint")
		&"SlideLoop":
			_slide_pose()
		&"SlideEnter":
			_slide_pose(1.0 - smoothstep(0.0, 1.0, phase))
		&"SlideExit":
			_slide_pose(smoothstep(0.0, 1.0, phase))
		&"Jump", &"Fall", &"Land", &"Idle":
			var idle := name == &"Idle"
			var land := name == &"Land"
			var height := .89 if idle else .78
			if land:
				height = lerpf(.78, .89, smoothstep(0.0, 1.0, phase))
			_pelvis(Vector3(0, height, 0))
			_orient("Spine", 4.0 if idle else 12.0)
			_orient("Chest", 4.0 if idle else 17.0)
			_orient("Neck", 2.0)
			_orient("Head", 0.0)
			for side in [".L", ".R"]:
				var sign_value := 1.0 if side == ".L" else -1.0
				var lift := .12 if idle or land else (.29 if side == ".L" else .36)
				var reach := 0.0 if idle else (.21 if side == ".L" else -.2)
				_leg(side, Vector3(sign_value * .09, lift, reach), 0.0)
				_orient("Clavicle" + side, 4.0 if idle else 12.0)
				_arm(side, sign_value, 0.0 if idle else (20.0 if side == ".L" else -30.0), 12.0 if idle else 90.0)


func _bake(name: StringName, seconds: float, loop: bool) -> void:
	var clip := Animation.new()
	clip.length = seconds
	clip.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	var frames := int(ceil(seconds * 60.0))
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

