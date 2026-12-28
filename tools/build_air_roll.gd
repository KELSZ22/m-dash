## godot --headless --script tools/build_air_roll.gd
## Author on the existing rig. Only the shared body tracks ship in the library.
extends "res://tools/build_runner_animations.gd"

const HERO = preload("res://assets/models/characters/main_character_hero.scn")
const SPRINT = preload("res://assets/animations/sprint.res")
const JOINTS = preload("res://features/player/joint_pose.gd")
const DESTINATION := "res://assets/animations/air_roll.res"
# Pelvis height, spine pitch, twist, ankle paths and arm drive in rig space.
const GATHER := [.78, 36, -6, -.42, .42, 58, .22, .57, 25, 22, 71, -36, 78]
const FOLD := [.72, 46, -3, -.29, .46, 63, .15, .45, 33, 9, 62, -16, 70]
const REACH := [.58, 54, -2, -.25, .23, 29, .12, .127, 0, -11, 38, -18, 37]
const RISE_OUT := [.52, 54, 4, .13, .126, 0, -.37, .238, 34, -32, 46, -6, 53]
var _body: MeshInstance3D
var _joints: JOINTS


func _initialize() -> void:
	var model := HERO.instantiate()
	root.add_child(model)
	skeleton = model.get_node("Athlete/Skeleton3D")
	_body = skeleton.get_node("Body")
	_joints = JOINTS.new(skeleton)
	for i in skeleton.get_bone_count():
		rest.append(skeleton.get_bone_global_rest(i))
	_bake(&"AirRollPrepare", .76, false)
	_bake(&"GroundRoll", .35, false)
	for name in library.get_animation_list():
		var clip := library.get_animation(name)
		# Finger and fold supports are procedural at runtime.
		for i in range(skeleton.get_bone_count() - 2, RIG_BONES - 2, -1):
			clip.remove_track(i)
	var result := ResourceSaver.save(library, DESTINATION, ResourceSaver.FLAG_COMPRESS)
	model.free()
	quit(result)


const RIG_BONES := 22


func _pose(name: StringName, phase: float) -> void:
	if name == &"AirRollPrepare":
		if phase < .55:
			_athletic_pose(GATHER, FOLD, smoothstep(0, .55, phase))
		else:
			_athletic_pose(FOLD, REACH, smoothstep(.55, 1, phase))
		return

	# Gather around a moving centre. Wind the pelvis through a complete
	# turn without moving Root, the CharacterBody or the camera.
	var fold := smoothstep(.0, .28, phase) * (1.0 - smoothstep(.64, .84, phase))
	_athletic_pose(REACH, RISE_OUT, smoothstep(.36, .65, phase))
	var open_pose := _snapshot()
	_pelvis(Vector3.ZERO, -5, 0, 18)
	_orient("Spine", 38, 3)
	_orient("Chest", 63, 8)
	_orient("Neck", 96, 6)
	_orient("Head", 125, 4)
	for side: String in [".L", ".R"]:
		var outward := 1.0 if side == ".L" else -1.0
		var thigh := deg_to_rad(109.0 + outward * 4.0)
		var calf := deg_to_rad(-35.0 + outward * 4.0)
		_point("Thigh" + side, Vector3(outward * .18, -cos(thigh), sin(thigh)))
		_point("Shin" + side, Vector3(-outward * .10, -cos(calf), sin(calf)))
		_orient("Foot" + side, 58)
		_orient("Toes" + side, 49)
		_orient("Clavicle" + side, 63, 8)
		_arm(side, outward, -23 + outward * 5, 106, .39)
	for i in range(1, RIG_BONES):
		skeleton.set_bone_pose_rotation(i, open_pose[i].slerp(skeleton.get_bone_pose_rotation(i), fold))
	var turn := TAU * smoothstep(.045, .84, phase)
	var axis := Vector3(1, 0, -.13).normalized()
	var rotation := Quaternion(axis, turn)
	var pelvis := skeleton.find_bone("Pelvis")
	_set_global_rotation(pelvis, rotation * _global_pose(pelvis).basis.get_rotation_quaternion())
	var center := rotation * Vector3(0, .09, .21)
	var unfold := smoothstep(.80, 1.0, phase)
	var sprint := SPRINT.get_animation(&"Run")
	for i in range(1, RIG_BONES):
		var target := sprint.rotation_track_interpolate(i - 1, 0.0)
		skeleton.set_bone_pose_rotation(i, skeleton.get_bone_pose_rotation(i).slerp(target, unfold))
	# Account for the actual skinned hair, hands, back and feet in each pose.
	# Discard secondary wrist corrections after sampling the support height.
	var pose := _snapshot()
	_joints.apply(name, phase, .35 / 84.0)
	var floor_y := _lowest_vertex()
	for i in range(1, RIG_BONES):
		skeleton.set_bone_pose_rotation(i, pose[i])
	var height := _global_pose(pelvis).origin.y - floor_y + .012
	var position := Vector3(-center.x * fold, height, -center.z * fold)
	skeleton.set_bone_pose_position(pelvis, _global_pose(skeleton.get_bone_parent(pelvis)).affine_inverse() * position)


func _snapshot() -> Array[Quaternion]:
	var rotations: Array[Quaternion] = []
	for i in RIG_BONES:
		rotations.append(skeleton.get_bone_pose_rotation(i))
	return rotations


func _lowest_vertex() -> float:
	var matrices: Array[Transform3D] = []
	for bind in _body.skin.get_bind_count():
		var bone := _body.skin.get_bind_bone(bind)
		if not _body.skin.get_bind_name(bind).is_empty():
			bone = skeleton.find_bone(_body.skin.get_bind_name(bind))
		matrices.append(_global_pose(bone) * _body.skin.get_bind_pose(bind))
	var low := INF
	for surface in _body.mesh.get_surface_count():
		var arrays := _body.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var influences := bones.size() / vertices.size()
		for v in vertices.size():
			var y := 0.0
			for j in influences:
				var index := v * influences + j
				y += (matrices[bones[index]] * vertices[v]).y * weights[index]
			low = minf(low, y)
	return low
