## Additive model-space offsets on the current AnimationTree sample.
## Local +Z is forward and local +X points to the runner's left.
extends RefCounted

var bank := 0.0
var heading := 0.0
var leg_shift: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

var _rig: Skeleton3D
var _pelvis: int
var _spine: int
var _chest: int
var _neck: int
var _head: int
var _thighs: Array[int] = []
var _clavicles: Array[int] = []
var _arms: Array[int] = []
var _forearms: Array[int] = []
var _pitch := 0.0
var _shoulders := 0.0
var _elbows := 0.0
var _load := 0.0
var _drive := 0.0
var _previous := Vector2.ZERO
var _initialized := false


func _init(rig: Skeleton3D, pelvis: int, spine: int, head: int) -> void:
	_rig = rig
	_pelvis = pelvis
	_spine = spine
	_head = head
	_chest = rig.find_bone(&"Chest")
	_neck = rig.find_bone(&"Neck")
	for side in [".L", ".R"]:
		_thighs.append(rig.find_bone("Thigh" + side))
		_clavicles.append(rig.find_bone("Clavicle" + side))
		_arms.append(rig.find_bone("UpperArm" + side))
		_forearms.append(rig.find_bone("Forearm" + side))


## Measure acceleration after move_and_slide. A change in the target lane
## alone must never kick the shoulders, including during a blocked input.
func advance(travel: Vector3, delta: float, lateral_pace: float, response_seconds: float,
		lean: float, pitch: float, influence: float) -> void:
	var velocity := Vector2(travel.x, -travel.z)
	var acceleration := Vector2.ZERO
	if _initialized and delta > 0.0:
		acceleration = (velocity - _previous) / delta
	_initialized = true
	_previous = velocity
	var response := 3.0 / response_seconds
	var fast := 1.0 - exp(-response * 1.45 * delta)
	var follow := 1.0 - exp(-response * delta)
	var direction := clampf(velocity.x / lateral_pace, -1.0, 1.0)
	var angle := atan2(-velocity.x, maxf(1.0, velocity.y))
	_load = lerpf(_load, clampf(acceleration.x / 120.0, -1.0, 1.0) * influence, fast)
	_drive = lerpf(_drive, clampf(acceleration.y / 65.0, -1.0, 1.0) * influence, follow)
	# Load the outside leg before the shoulders follow. Braking unwinds
	# the bank even while the hips still point into the diagonal.
	var weight := clampf(direction * influence + .32 * _load, -1.0, 1.0)
	bank = lerpf(bank, lean * weight, follow)
	heading = lerpf(heading, clampf(angle, -.49, .49) * influence, fast)
	_pitch = lerpf(_pitch, pitch + 3.2 * _drive, follow)
	_shoulders = lerpf(_shoulders, bank, fast)
	_elbows = lerpf(_elbows, _shoulders, follow)


## Aim the approaching foot into the cut before the slower hips finish
## turning. The turn is smaller when the same lane change happens at speed.
func approach_yaw(travel: Vector3) -> float:
	return clampf(atan2(-travel.x - 3.0 * _load, maxf(1.0, -travel.z)), -.67, .67)


## Each offset is relative to the authored pose. Remove the parent's
## contribution once so successive bones share a turn without multiplying it.
func _offset(bone: int, parent_offset: Quaternion, offset: Quaternion) -> void:
	var parent := _rig.get_bone_parent(bone)
	var basis := _rig.get_bone_global_pose(parent).basis.get_rotation_quaternion()
	var local := basis.inverse() * offset * parent_offset.inverse() * basis
	_rig.set_bone_pose_rotation(bone, (local * _rig.get_bone_pose_rotation(bone)).normalized())


func _rotation(pitch_deg: float, yaw_rad: float, roll_deg: float) -> Quaternion:
	return Quaternion.from_euler(Vector3(deg_to_rad(pitch_deg), yaw_rad, deg_to_rad(roll_deg)))


func apply(cycle: float, weight: float, free: float, running: bool, intensity: float) -> void:
	var turn := heading * weight
	weight *= free
	var lean := bank * weight
	var load := _load * weight
	var drive := _drive * weight
	var pitch := _pitch * weight
	var shoulders := _shoulders * weight
	# Turn around the authored head axis so looking into the lane does
	# not tip the gaze with the shoulders.
	var upright := _rig.get_bone_global_pose(_head).basis.y.normalized()
	var gaze := Quaternion(upright, turn * .17 - .05 * load) * _rotation(.42 * drive, 0.0, 0.0)
	# The push travels from the hip to the ribs, then through the arm.
	# Drive all offsets from the tree sample, including through Dash.
	var angle := TAU * cycle
	var effort := (1.0 + .25 * intensity) * weight if running else 0.0
	var pump := sin(angle + .53) if running else 0.0
	var release := sin(2.0 * angle - 1.85) * effort
	var counter := cos(angle + .16) * effort
	# The outside push peaks at mid-support. Keep the feet on their
	# original heading while the hips and chest rotate in opposition.
	var cut := lean * cos(angle - .39) if running else 0.0
	var hips := _rotation(1.5 * drive + .16 * cut, turn - .032 * load, .42 * lean + 1.4 * load)
	if running:
		for leg in 2:
			leg_shift[leg] = _rig.get_bone_global_pose(_thighs[leg]).origin
		# Lower the centre of mass into a cut and release through toe-off.
		# This displacement stays on the animated pelvis, never the body root.
		var shift := Vector3(-.0036 * lean + .009 * load,
			-.012 * absf(load) - .007 * absf(drive) - .0009 * absf(lean), .012 * drive)
		var parent := _rig.get_bone_parent(_pelvis)
		var local := _rig.get_bone_global_pose(parent).basis.inverse() * shift
		_rig.set_bone_pose_position(_pelvis, _rig.get_bone_pose_position(_pelvis) + local)
	_offset(_pelvis, Quaternion.IDENTITY, hips)
	for leg in 2:
		# Let the knees track the diagonal without tipping the soles.
		_offset(_thighs[leg], hips, Quaternion(Vector3.UP, turn))
		if running:
			leg_shift[leg] = _rig.get_bone_global_pose(_thighs[leg]).origin - leg_shift[leg]
	var lumbar := _rotation(pitch - .42 * release + .11 * cut, turn * .68 - .035 * load, lean * .90)
	var chest := _rotation(pitch + drive - .75 * release + .15 * cut,
		turn * .46 - .055 * load + .035 * counter, .55 * lean + .66 * shoulders + .8 * counter)
	var neck := _rotation(.38 * pitch, turn * .33 - .05 * load, lean * .46)
	_offset(_spine, hips, lumbar)
	_offset(_chest, lumbar, chest)
	_offset(_neck, chest, neck)
	_offset(_head, neck, gaze)
	for side in 2:
		var sign_x := 1.0 if side == 0 else -1.0
		var outside := maxf(0.0, sign_x * shoulders)
		var swing := sign_x * pump
		# The outside elbow clears the ribs while the inside hand drives
		# forward. Delay the returning forearm through a change of direction.
		var reach := _rotation(.42 * drive + .22 * sign_x * lean * swing,
			-.009 * shoulders + .03 * effort * cos(angle - .13) - .023 * load,
			.23 * shoulders + .22 * sign_x * drive)
		var arm := _rotation(.57 * sign_x * lean + 2.6 * drive * swing + .25 * cut,
			.014 * shoulders, sign_x * outside * (.95 + .26 * swing) - .73 * shoulders)
		var trail := 2.4 * sign_x * effort * sin(angle + .24)
		trail += .30 * sign_x * (_elbows * weight - lean)
		var forearm := _rotation(.42 * sign_x * _elbows * weight - 1.8 * drive + trail,
			.008 * shoulders, .63 * (_elbows * weight - shoulders))
		_offset(_clavicles[side], chest, reach * chest)
		_offset(_arms[side], reach * chest, arm * chest)
		_offset(_forearms[side], arm * chest, forearm * arm * chest)
