## godot --headless --script tools/build_flow_slide.gd
## In-place slide on the bound hero. Rig space is +Z forward, +X left.
## The left heel leads, the right palm skims the roof ahead of the shoulder
## and the left arm trails for balance. slide.res stays untouched.
extends "res://tools/build_air_roll.gd"

const PATH := "res://assets/animations/flow_slide.res"
const POWER = preload("res://assets/animations/power_sprint.res")
const ENTER_SECONDS := .12
const SUSTAIN_SECONDS := .35
const EXIT_SECONDS := .18
const FLOOR := .008

# Channel layout shared by every key pose.
enum { HIP_X, HIP_Y, HIP_Z, HIP_PITCH, HIP_YAW, HIP_ROLL,
	CHEST_PITCH, CHEST_YAW, CHEST_ROLL, HEAD_PITCH,
	LEAD_X, LEAD_LIFT, LEAD_Z, LEAD_PITCH, LEAD_KNEE,
	TUCK_X, TUCK_LIFT, TUCK_Z, TUCK_PITCH, TUCK_KNEE,
	ARM_SWING, ARM_BEND, ARM_SPREAD,
	PALM_X, PALM_Y, PALM_Z, WEIGHT }

# Matches the left strike of the power sprint.
const STRIKE_LEFT := [.016, .81, 0, 9.6, -7.5, -2.5,
	38, 14.5, 5, 5.5,
	.061, 0, .351, 0, 0,
	-.061, .34, -.566, 99, 0,
	-75, 80, .70,
	-.11, 1.17, .56, 0]
# Matches the right strike, where SlideExit hands back to the stride.
const STRIKE_RIGHT := [-.016, .81, 0, 9.6, 7.5, 2.5,
	38, -14.5, -5, 5.5,
	.061, .34, -.566, 99, 0,
	-.061, 0, .351, 0, 0,
	27, 101, .27,
	-.29, .95, .01, 0]
const GLIDE := [.05, .175, -.16, 16, -16, 8,
	58, 20, 26, 10,
	.18, 0, .66, -50, 12,
	-.12, 0, -.10, 30, 82,
	-80, 14, .55,
	-.40, 0, .40, 1]

var _vertices := PackedVector3Array()
var _binds := PackedInt32Array()
var _weights := PackedFloat32Array()
var _influences := 4
var _bind_bones: Array[int] = []
var _groups := {}
var _run: Animation
var _sway := 0.0


func _initialize() -> void:
	var model := HERO.instantiate()
	root.add_child(model)
	skeleton = model.get_node("Athlete/Skeleton3D")
	_body = skeleton.get_node("Body")
	_joints = JOINTS.new(skeleton)
	_run = POWER.get_animation(&"Run")
	for i in skeleton.get_bone_count():
		rest.append(skeleton.get_bone_global_rest(i))
	_cache_skin()
	_bake(&"SlideEnter", ENTER_SECONDS, false)
	_bake(&"SlideSustain", SUSTAIN_SECONDS, true)
	_bake(&"SlideExit", EXIT_SECONDS, false)
	_bake(&"HitSlide", .20, false)
	for name in library.get_animation_list():
		var clip := library.get_animation(name)
		# Secondary joints belong to JointPose, both here and at runtime.
		for i in range(skeleton.get_bone_count() - 2, RIG_BONES - 2, -1):
			clip.remove_track(i)
	model.free()
	quit(ResourceSaver.save(library, PATH, ResourceSaver.FLAG_COMPRESS))


func _cache_skin() -> void:
	var skin := _body.skin
	var owner: Array[String] = []
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if not skin.get_bind_name(bind).is_empty():
			bone = skeleton.find_bone(skin.get_bind_name(bind))
		_bind_bones.append(bone)
		var group := "body"
		var walk := bone
		while walk > 0:
			var bone_name := skeleton.get_bone_name(walk)
			if bone_name.begins_with("Foot") or bone_name == "Hand.R":
				group = bone_name
				break
			walk = skeleton.get_bone_parent(walk)
		owner.append(group)
	for group in ["body", "Foot.L", "Foot.R", "Hand.R"]:
		_groups[group] = []
	for surface in _body.mesh.get_surface_count():
		var arrays := _body.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		_influences = bones.size() / vertices.size()
		for v in vertices.size():
			var best := 0
			for j in _influences:
				if arrays[Mesh.ARRAY_WEIGHTS][v * _influences + j] > arrays[Mesh.ARRAY_WEIGHTS][v * _influences + best]:
					best = j
			_groups[owner[bones[v * _influences + best]]].append(_vertices.size())
			_vertices.append(vertices[v])
		_binds.append_array(bones)
		_weights.append_array(arrays[Mesh.ARRAY_WEIGHTS])


func _low(group: String) -> float:
	var matrices := {}
	var low := INF
	for v: int in _groups[group]:
		var y := 0.0
		for j in _influences:
			var slot := v * _influences + j
			var weight := _weights[slot]
			if weight <= 0.0:
				continue
			var bind := _binds[slot]
			if not matrices.has(bind):
				matrices[bind] = _global_pose(_bind_bones[bind]) * _body.skin.get_bind_pose(bind)
			y += (matrices[bind] * _vertices[v]).y * weight
		low = minf(low, y)
	return low


## Ease that leaves the start promptly and settles without a hold.
func _flow(t: float, from: float, to: float) -> float:
	var u := clampf(inverse_lerp(from, to, t), 0.0, 1.0)
	return lerpf(u, u * u * (3.0 - 2.0 * u), .5)


func _mix(a: Array, b: Array, t: float, windows: Dictionary) -> Array:
	var v := a.duplicate()
	for c in a.size():
		var w: Vector2 = windows.get(c, Vector2(0, 1))
		v[c] = lerpf(a[c], b[c], _flow(t, w.x, w.y))
	return v


func _window(windows: Dictionary, channels: Array, from: float, to: float) -> void:
	for c: int in channels:
		windows[c] = Vector2(from, to)


func _enter_channels(t: float) -> Array:
	var w := {}
	# The chest and reaching palm lead, the hips follow, the heel shoots last.
	_window(w, [CHEST_PITCH, CHEST_YAW, CHEST_ROLL, HEAD_PITCH], 0, .85)
	_window(w, [HIP_X, HIP_Y, HIP_Z, HIP_PITCH, HIP_YAW, HIP_ROLL, WEIGHT], 0, .95)
	_window(w, [PALM_X, PALM_Y, PALM_Z], 0, .9)
	_window(w, [TUCK_X, TUCK_LIFT, TUCK_Z, TUCK_PITCH, TUCK_KNEE], 0, .95)
	_window(w, [LEAD_X, LEAD_Z, LEAD_PITCH, LEAD_KNEE], .12, 1)
	_window(w, [ARM_SWING, ARM_BEND, ARM_SPREAD], .1, 1)
	var v := _mix(STRIKE_LEFT, GLIDE, t, w)
	# A brief gather under the hips before the heel extends.
	var gather := sin(PI * clampf(t / .8, 0, 1))
	v[LEAD_Z] -= .10 * gather * gather
	v[LEAD_LIFT] += .025 * gather * gather
	v[CHEST_PITCH] += 5 * pow(sin(PI * t), 2)
	return v


func _exit_channels(t: float) -> Array:
	var w := {}
	# The lead heel sweeps back under the body while the tucked foot drives
	# forward. Both arms exchange places on the way up.
	_window(w, [LEAD_X, LEAD_Z, LEAD_PITCH, LEAD_KNEE], 0, 1)
	_window(w, [LEAD_LIFT], .45, 1)
	_window(w, [TUCK_X, TUCK_Z, TUCK_PITCH], 0, .9)
	_window(w, [TUCK_KNEE], 0, .7)
	_window(w, [HIP_X, HIP_Y, HIP_Z, HIP_PITCH, HIP_YAW, HIP_ROLL, WEIGHT], .05, 1)
	_window(w, [CHEST_PITCH, CHEST_YAW, CHEST_ROLL, HEAD_PITCH], .1, 1)
	_window(w, [PALM_X, PALM_Y, PALM_Z], .08, 1)
	_window(w, [ARM_SWING, ARM_BEND, ARM_SPREAD], .05, 1)
	var v := _mix(GLIDE, STRIKE_RIGHT, t, w)
	var arc := pow(sin(PI * t), 2)
	v[CHEST_PITCH] += 12 * arc
	v[HIP_PITCH] += 8 * arc
	v[PALM_X] -= .06 * arc
	return v


## One continuous wave through all three phases. Each part of the body
## follows the hips with its own delay.
func _drift(v: Array, cycle: float, amount: float) -> void:
	var a := TAU * cycle
	amount *= 1.35
	v[HIP_Y] += .011 * sin(a) * amount
	v[HIP_Z] += .012 * sin(a - .5) * amount
	v[HIP_YAW] += 3 * sin(a - .3) * amount
	v[CHEST_PITCH] += 3.5 * sin(a - .9) * amount
	v[CHEST_YAW] += 5 * sin(a - 1.2) * amount
	v[CHEST_ROLL] += 3 * sin(a - .7) * amount
	v[HEAD_PITCH] += 2.5 * sin(a - 1.7) * amount
	v[LEAD_Z] += .018 * sin(a - .4) * amount
	v[LEAD_PITCH] += 7 * sin(a - 1.0) * amount
	v[LEAD_X] += .015 * sin(a - 1.4) * amount
	_sway = 5 * sin(a - .8) * amount
	v[ARM_SWING] += 6 * sin(a - 1.6) * amount
	v[ARM_BEND] += 8 * sin(a - 2.2) * amount
	v[ARM_SPREAD] += .12 * sin(a - 1.9) * amount
	v[PALM_Z] += .035 * sin(a - .6) * amount
	v[PALM_X] += .012 * sin(a - 1.1) * amount


func _recoil(v: Array, t: float) -> void:
	var pulse := smoothstep(0, .3, t) * (1.0 - smoothstep(.3, 1, t))
	v[HIP_Z] -= .05 * pulse
	v[CHEST_PITCH] += 6 * pulse
	v[CHEST_YAW] -= 14 * pulse
	v[CHEST_ROLL] += 6 * pulse
	v[HEAD_PITCH] += 12 * pulse
	v[LEAD_Z] -= .09 * pulse
	v[LEAD_PITCH] += 14 * pulse
	v[ARM_SWING] -= 10 * pulse
	v[ARM_BEND] += 22 * pulse
	v[PALM_Z] -= .07 * pulse


func _frame(direction: Vector3, hinge: Vector3) -> Basis:
	var y := direction.normalized()
	var x := hinge.slide(y).normalized()
	return Basis(x, y, x.cross(y))


## Rotate a limb so its hinge axis stays consistent through the fold.
func _hinge(bone: int, direction: Vector3, hinge: Vector3, rest_hinge: Vector3) -> void:
	var turn := _frame(direction, hinge) * _frame(rest[bone].basis.y, rest_hinge).inverse()
	_set_global_rotation(bone, turn.get_rotation_quaternion() * rest[bone].basis.get_rotation_quaternion())


func _solve(upper: int, lower: int, end: int, target: Vector3, pole: Vector3, limit: float) -> Array[Vector3]:
	var origin := _global_pose(upper).origin
	var a := rest[upper].origin.distance_to(rest[lower].origin)
	var b := rest[lower].origin.distance_to(rest[end].origin)
	var offset := target - origin
	var reach := (a + b) * limit
	# Soft limit keeps the joint from locking straight.
	var soft := reach - .04
	var d := maxf(offset.length(), .3)
	if d > soft:
		d = soft + .04 * (1.0 - exp(-(d - soft) / .04))
	var axis := offset.normalized()
	var bend := pole.slide(axis).normalized()
	var along := (d * d + a * a - b * b) / (2.0 * d)
	var knee := axis * along + bend * sqrt(maxf(0.0, a * a - along * along))
	return [knee, axis * d - knee, bend.cross(axis).normalized()]


func _slide_leg(side: String, ankle: Vector3, pitch: float, splay: float, load: float) -> void:
	var thigh := skeleton.find_bone("Thigh" + side)
	var shin := skeleton.find_bone("Shin" + side)
	var foot := skeleton.find_bone("Foot" + side)
	var toes := skeleton.find_bone("Toes" + side)
	var outward := 1.0 if side == ".L" else -1.0
	var forward := rest[toes].origin - rest[foot].origin
	var align := Quaternion(Vector3.UP, -atan2(forward.x, forward.z))
	var turn := Quaternion(Vector3.UP, deg_to_rad(outward * splay * .35)) * Quaternion(Vector3.BACK, deg_to_rad(-outward * splay * .75))
	var toe_pitch := pitch * lerpf(.65, 1.0, load)
	var clearance := FLOOR + ankle.y
	ankle.y += .12
	for attempt in 4:
		var axis := (ankle - _global_pose(thigh).origin).normalized()
		var pole := axis.cross(Vector3.RIGHT).normalized().rotated(axis, deg_to_rad(-outward * splay))
		var chain := _solve(thigh, shin, foot, ankle, pole, .995)
		_hinge(thigh, chain[0], chain[2], Vector3.RIGHT)
		_hinge(shin, chain[1], chain[2], Vector3.RIGHT)
		_set_global_rotation(foot, turn * Quaternion(Vector3.RIGHT, deg_to_rad(pitch)) * align * rest[foot].basis.get_rotation_quaternion())
		_set_global_rotation(toes, turn * Quaternion(Vector3.RIGHT, deg_to_rad(toe_pitch)) * align * rest[toes].basis.get_rotation_quaternion())
		ankle.y += clearance - _low("Foot" + side)


## The tucked knee folds outward in joint space, so the ankle never
## crosses the hip on its way in or out.
func _tuck(weight: float, sway: float) -> void:
	if weight <= 0.0:
		return
	var free: Array[Quaternion] = []
	for i in range(18, 22):
		free.append(skeleton.get_bone_pose_rotation(i))
	var turn := Quaternion(Vector3.UP, deg_to_rad(sway))
	var upper := turn * Vector3(-.62, -.13, .77).normalized()
	var lower := turn * Vector3(.42, -.02, -.91).normalized()
	var hinge := upper.cross(lower).normalized()
	_hinge(18, upper, hinge, Vector3.RIGHT)
	_hinge(19, lower, hinge, Vector3.RIGHT)
	var carry := _global_pose(19).basis.get_rotation_quaternion() * rest[19].basis.get_rotation_quaternion().inverse()
	var flex := Quaternion(hinge, deg_to_rad(45)) * carry
	_set_global_rotation(20, flex * rest[20].basis.get_rotation_quaternion())
	_set_global_rotation(21, flex * rest[21].basis.get_rotation_quaternion())
	for i in range(18, 22):
		skeleton.set_bone_pose_rotation(i, free[i - 18].slerp(skeleton.get_bone_pose_rotation(i), weight))


func _palm(target: Vector3, load: float) -> void:
	var shoulder := skeleton.find_bone("UpperArm.R")
	var elbow := skeleton.find_bone("Forearm.R")
	var hand := skeleton.find_bone("Hand.R")
	var goal := target + Vector3.UP * .07
	var finger := rest[skeleton.find_bone("Middle1.R")].basis.z
	var palm_local := rest[hand].basis.inverse() * finger
	for attempt in 3:
		var chain := _solve(shoulder, elbow, hand, goal, Vector3(-.8, .1, -.6), .99)
		_point("UpperArm.R", chain[0])
		_point("Forearm.R", chain[1])
		var along := chain[1].normalized()
		var reach := Vector3(-.30, -.22, 1).normalized()
		var aim_dir := along.slerp(reach, load).normalized()
		var angle := along.angle_to(aim_dir)
		if angle > deg_to_rad(62):
			aim_dir = along.slerp(aim_dir, deg_to_rad(62) / angle)
		var aim := Quaternion(rest[hand].basis.y.normalized(), aim_dir) * rest[hand].basis.get_rotation_quaternion()
		var facing := Vector3.RIGHT.slerp(Vector3.DOWN, load)
		var turn := (aim * palm_local).slide(aim_dir).signed_angle_to(facing.slide(aim_dir), aim_dir)
		_set_global_rotation(hand, Quaternion(aim_dir, turn) * aim)
		goal.y += FLOOR + target.y - _low("Hand.R")
	var chain := _solve(shoulder, elbow, hand, goal, Vector3(-.8, .1, -.6), .99)
	var held := _global_pose(hand).basis.get_rotation_quaternion()
	_point("UpperArm.R", chain[0])
	_point("Forearm.R", chain[1])
	_set_global_rotation(hand, held)


func _balance(swing: float, bend: float, spread: float, load: float) -> void:
	_arm(".L", 1, swing, bend, spread)
	var upper := skeleton.find_bone("UpperArm.L")
	var lower := skeleton.find_bone("Forearm.L")
	var hand := skeleton.find_bone("Hand.L")
	var u := deg_to_rad(swing)
	var l := deg_to_rad(swing + bend)
	var up_dir := _global_pose(upper).basis.y.slerp(Vector3(spread, -cos(u), sin(u)).normalized(), load)
	var low_dir := _global_pose(lower).basis.y.slerp(Vector3(spread * .8, -cos(l), sin(l)).normalized(), load)
	var hand_rot := _global_pose(hand).basis.get_rotation_quaternion()
	_point("UpperArm.L", up_dir)
	_point("Forearm.L", low_dir)
	var aim := Quaternion(rest[hand].basis.y.normalized(), low_dir.normalized()) * rest[hand].basis.get_rotation_quaternion()
	_set_global_rotation(hand, hand_rot.slerp(aim, load))


func _pose(name: StringName, phase: float) -> void:
	var v := GLIDE.duplicate()
	var blend := 0.0
	var time := 0.0
	match name:
		&"SlideEnter":
			v = _enter_channels(phase)
			v[TUCK_Z] = lerpf(STRIKE_LEFT[TUCK_Z], -.62, phase)
			_drift(v, (phase - 1.0) * ENTER_SECONDS / SUSTAIN_SECONDS, smoothstep(.4, 1, phase))
			blend = 1.0 - smoothstep(0, .55, phase)
		&"SlideExit":
			v = _exit_channels(phase)
			_drift(v, phase * EXIT_SECONDS / SUSTAIN_SECONDS, 1.0 - smoothstep(0, .5, phase))
			blend = smoothstep(.45, 1, phase)
			# Follow the moving stride so the handoff keeps its velocity.
			time = _run.length * .5 + (phase - 1.0) * EXIT_SECONDS * .8
		&"SlideSustain":
			_drift(v, phase, 1.0)
		&"HitSlide":
			_drift(v, 0.0, 1.0)
			_recoil(v, phase)
	var load: float = v[WEIGHT]
	_pelvis(Vector3(v[HIP_X], v[HIP_Y], v[HIP_Z]), v[HIP_YAW], v[HIP_ROLL], v[HIP_PITCH])
	_orient("Spine", lerpf(v[HIP_PITCH], v[CHEST_PITCH], lerpf(.93, .8, load)),
		lerpf(v[HIP_YAW], v[CHEST_YAW], .6), lerpf(v[HIP_ROLL], v[CHEST_ROLL], .65))
	_orient("Chest", v[CHEST_PITCH], v[CHEST_YAW], v[CHEST_ROLL])
	_orient("Neck", lerpf(v[HEAD_PITCH], v[CHEST_PITCH], .42), v[CHEST_YAW] * .3, v[CHEST_ROLL] * .3)
	_orient("Head", v[HEAD_PITCH], 0, v[CHEST_ROLL] * .15)
	_orient("Clavicle.L", v[CHEST_PITCH], v[CHEST_YAW] + 4, v[CHEST_ROLL] + 3 * load)
	_orient("Clavicle.R", v[CHEST_PITCH], v[CHEST_YAW] + 4, v[CHEST_ROLL] + 16 * load)
	_slide_leg(".L", Vector3(v[LEAD_X], v[LEAD_LIFT], v[LEAD_Z]), v[LEAD_PITCH], v[LEAD_KNEE], load)
	_slide_leg(".R", Vector3(v[TUCK_X], v[TUCK_LIFT], v[TUCK_Z]), v[TUCK_PITCH], 0, load)
	_tuck(v[TUCK_KNEE] / 82.0, _sway)
	_balance(v[ARM_SWING], v[ARM_BEND], v[ARM_SPREAD], load)
	_palm(Vector3(v[PALM_X], v[PALM_Y], v[PALM_Z]), load)
	var pelvis := skeleton.find_bone("Pelvis")
	if blend > 0.0:
		for i in range(1, RIG_BONES):
			var q := skeleton.get_bone_pose_rotation(i)
			skeleton.set_bone_pose_rotation(i, q.slerp(_run.rotation_track_interpolate(i - 1, time), blend))
		var strike := _run.position_track_interpolate(_run.get_track_count() - 1, time)
		skeleton.set_bone_pose_position(pelvis, skeleton.get_bone_pose_position(pelvis).lerp(strike, blend))
	var saved := _snapshot()
	_joints.apply(name, phase, 1.0)
	var low := INF
	for group: String in _groups:
		low = minf(low, _low(group))
	for i in range(1, RIG_BONES):
		skeleton.set_bone_pose_rotation(i, saved[i])
	if low < .004:
		var up := _global_pose(skeleton.get_bone_parent(pelvis)).basis.inverse() * Vector3.UP
		skeleton.set_bone_pose_position(pelvis, skeleton.get_bone_pose_position(pelvis) + up * (.004 - low))
