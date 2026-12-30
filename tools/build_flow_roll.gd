## godot --headless --script tools/build_flow_roll.gd
## Reuse the hero skin probes and rig helpers. Leave the original roll library intact.
extends "res://tools/build_air_roll.gd"

const PATH := "res://assets/animations/flow_roll.res"
const LAUNCH := [.53, 67, 6, .18, .12, 0, -.35, .25, 38, -42, 57, -3, 69]


func _initialize() -> void:
	var model := HERO.instantiate()
	root.add_child(model)
	skeleton = model.get_node("Athlete/Skeleton3D")
	_body = skeleton.get_node("Body")
	_joints = JOINTS.new(skeleton)
	for i in skeleton.get_bone_count():
		rest.append(skeleton.get_bone_global_rest(i))
	_bake(&"GroundRoll", .50, false)
	var clip := library.get_animation(&"GroundRoll")
	# The runtime wrist and joint solver owns the secondary bones.
	for i in range(skeleton.get_bone_count() - 2, RIG_BONES - 2, -1):
		clip.remove_track(i)
	_smooth_support(clip)
	model.free()
	quit(ResourceSaver.save(library, PATH, ResourceSaver.FLAG_COMPRESS))


## A rounded velocity ramp at either end and constant angular momentum
## across the back. Integrating smoothstep gives continuous acceleration.
func _turn(phase: float) -> float:
	var t := clampf(inverse_lerp(.12, 1.0, phase), 0.0, 1.0)
	const RAMP := .28
	var u := minf(t, 1.0 - t) / RAMP
	if u >= 1.0:
		return (t - .5 * RAMP) / (1.0 - RAMP)
	var arc := RAMP * u * u * u * (1.0 - .5 * u) / (1.0 - RAMP)
	return arc if t < .5 else 1.0 - arc


func _pose(name: StringName, phase: float) -> void:
	# Wind in from the jump, then step out with the left foot forward.
	_athletic_pose(FOLD, REACH, smoothstep(0, .22, phase))
	var reaching := _snapshot()
	_athletic_pose(LAUNCH, LAUNCH, 0)
	_orient("Neck", 55, 3)
	_orient("Head", 39, 2)
	var launch := _snapshot()
	var angle := TAU * _turn(phase)
	var compress := sin(.5 * angle)
	var twist := sin(angle + .42)
	_pelvis(Vector3.ZERO, -4 + 4 * twist, 0, 19)
	_orient("Spine", 40 + 6 * compress, 3 * twist)
	_orient("Chest", 68 + 7 * compress, 8 * twist)
	_orient("Neck", 97 + 7 * compress, 6 * twist)
	_orient("Head", 123 + 7 * compress, 3 * twist)
	for side: String in [".L", ".R"]:
		var sign_x := 1.0 if side == ".L" else -1.0
		var thigh := deg_to_rad(107.0 + sign_x * (6.0 - 4.0 * compress) + 4.0 * compress)
		var calf := deg_to_rad(-35.0 + sign_x * 5.0 - 6.0 * compress)
		_point("Thigh" + side, Vector3(sign_x * .18, -cos(thigh), sin(thigh)))
		_point("Shin" + side, Vector3(-sign_x * .10, -cos(calf), sin(calf)))
		_orient("Foot" + side, 54 + 9 * compress)
		_orient("Toes" + side, 45 + 8 * compress)
		_orient("Clavicle" + side, 65 + 7 * compress, 9 * twist)
		_arm(side, sign_x, -22 + sign_x * 6 * twist, 94 + 15 * compress, .42)
	# Fold the head before the shoulders, and let the trail ankle finish last.
	for i in range(1, RIG_BONES):
		var bone := skeleton.get_bone_name(i)
		var lag := 0.0
		if bone.begins_with("Hand") or bone.begins_with("Forearm"):
			lag = .042
		elif bone in [&"Head", &"Neck"]:
			lag = -.036
		elif bone.ends_with(".R"):
			lag = .018
		var gather := smoothstep(.035 + lag, .31 + lag, phase)
		# Keep the chin close to the chest while the heels swing under.
		var opening := .815 if bone in [&"Head", &"Neck", &"Chest"] else .745 + lag
		var release := smoothstep(opening, 1.0, phase)
		var tuck := skeleton.get_bone_pose_rotation(i)
		var q := reaching[i].slerp(tuck, gather).slerp(launch[i], release)
		skeleton.set_bone_pose_rotation(i, q.normalized())
	var pelvis := skeleton.find_bone("Pelvis")
	var rotation := Quaternion(Vector3(1, 0, -.09).normalized(), angle)
	_set_global_rotation(pelvis, rotation * _global_pose(pelvis).basis.get_rotation_quaternion())
	var fold := smoothstep(.06, .32, phase) * (1.0 - smoothstep(.73, 1, phase))
	var center := rotation * Vector3(0, .09, .205) * fold
	var saved := _snapshot()
	_joints.apply(name, phase, 1.0 / 240)
	var floor_y := _lowest_vertex()
	for i in range(1, RIG_BONES):
		skeleton.set_bone_pose_rotation(i, saved[i])
	var height := _global_pose(pelvis).origin.y - floor_y + .011
	var parent := _global_pose(skeleton.get_bone_parent(pelvis))
	skeleton.set_bone_pose_position(pelvis, parent.affine_inverse() * Vector3(-center.x, height, -center.z))


## Smooth the handoff between successive support vertices offline. The
## filtered path may lift off the floor slightly, never below the measured skin.
func _smooth_support(clip: Animation) -> void:
	var track := clip.get_track_count() - 1
	var keys := PackedVector3Array()
	var up := _global_pose(skeleton.get_bone_parent(skeleton.find_bone("Pelvis"))).basis.inverse() * Vector3.UP
	for i in clip.track_get_key_count(track):
		keys.append(clip.track_get_key_value(track, i))
	for i in keys.size():
		var lift := 0.0
		for j in range(-5, 6):
			var point := keys[clampi(i + j, 0, keys.size() - 1)]
			lift += (point - keys[i]).dot(up) * (6 - absi(j)) / 36.0
		clip.track_set_key_value(track, i, keys[i] + up * maxf(0, lift))
