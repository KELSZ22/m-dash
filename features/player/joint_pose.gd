## Secondary deformation on the hero only. The shared 22-bone clips still
## drive all joint positions, including the watch and the contact wrist.
extends RefCounted

const DIGITS := ["Little", "Ring", "Middle", "Index", "Thumb"]
const CURL := [Vector3(63, 85, 49), Vector3(61, 84, 48), Vector3(58, 82, 46),
	Vector3(53, 77, 41), Vector3(22, 26, 22)]
const BEND_LIMIT := deg_to_rad(72.0)
var _rig: Skeleton3D
var _digits: Array[int] = []
var _supports: Array[Vector2i] = []
var _hands: Array[int] = []
var _rest: Array[Quaternion] = []
var _grip: Array[float] = [.72, .72]
var _previous: Array[Quaternion] = []
var _forearm: Array[Quaternion] = []
var _palm_axis: Vector3


func _init(skeleton: Skeleton3D) -> void:
	_rig = skeleton
	if _rig.find_bone(&"Wrist.R") < 0:
		return
	for i in _rig.get_bone_count():
		_rest.append(_rig.get_bone_rest(i).basis.get_rotation_quaternion())
	_palm_axis = _rest[_rig.find_bone(&"Middle1.R")] * Vector3.BACK
	for side in [".L", ".R"]:
		_hands.append(_rig.find_bone("Hand" + side))
		_previous.append(_rest[_hands.back()])
		_forearm.append(_rest[_rig.get_bone_parent(_hands.back())])
		for digit: String in DIGITS:
			for n in range(1, 4):
				_digits.append(_rig.find_bone(digit + str(n) + side))
		for pair in [["Elbow", "Forearm"], ["Knee", "Shin"], ["Wrist", "Hand"]]:
			_supports.append(Vector2i(_rig.find_bone(pair[0] + side), _rig.find_bone(pair[1] + side)))


func apply(motion: StringName, phase: float, delta: float) -> void:
	for side in _hands.size():
		var grip := .48
		var planted := false
		match motion:
			&"Run", &"Sprint":
				grip = .76 + .07 * sin(TAU * phase + PI * side)
			&"AirRollPrepare", &"GroundRoll":
				grip = .06 + .57 * smoothstep(.14, .36, phase) * (1.0 - smoothstep(.58, .78, phase))
				grip += .70 * smoothstep(.84, 1.0, phase)
			&"CinematicAirRoll":
				grip = .24 + .59 * smoothstep(.06, .34, phase) * (1.0 - smoothstep(.62, .85, phase))
			&"speed_vault":
				var open := smoothstep(.18, .40, phase) * (1.0 - smoothstep(.57, .81, phase))
				grip = lerpf(.78, .0 if side == 1 else .26, open)
				if side == 1 and open > 0.0:
					_vault_palm(_hands[side], open)
			&"SlideSustain", &"SlideEnter", &"SlideExit", &"HitSlide":
				grip = .0 if side == 1 else .25
				planted = side == 1 and _rig.get_bone_global_pose(_hands[side]).origin.y < .14
			&"LedgeReach", &"LedgeHang", &"LedgePull", &"HitBrace", &"ClimbOverRecovery", &"LaneRedirectRight", &"LaneRedirectLeft":
				grip = .04
			_:
				if motion.begins_with("Dash"):
					grip = .88
		_grip[side] = 0.0 if planted else move_toward(_grip[side], grip, delta * 10.0)
		_pose_fingers(side, _grip[side])
		_balance_wrist(side, delta, planted)
	# Swing each support halfway around the fold. Ignore axial twist so
	# crossing 180 degrees of roll cannot flip a knee or elbow inside out.
	for pair in _supports:
		var relative := _rest[pair.y].inverse() * _rig.get_bone_pose_rotation(pair.y)
		var bend := Quaternion(Vector3.UP, relative * Vector3.UP)
		_rig.set_bone_pose_rotation(pair.x, _rest[pair.x] * Quaternion.IDENTITY.slerp(bend, .5))


func _pose_fingers(side: int, grip: float) -> void:
	for digit in DIGITS.size():
		for joint in 3:
			var bone := _digits[(side * DIGITS.size() + digit) * 3 + joint]
			var angle := deg_to_rad(CURL[digit][joint]) * grip
			var curl := Quaternion(Vector3.RIGHT, angle)
			if joint == 0:
				# Draw the fingers together and oppose the thumb across the palm.
				var close := .70 if digit == 4 else (digit - 1.5) * .05
				curl = Quaternion(Vector3.BACK, close * grip * (-1 if side == 0 else 1)) * curl
			_rig.set_bone_pose_rotation(bone, _rest[bone] * curl)


func _balance_wrist(side: int, delta: float, planted: bool) -> void:
	var hand := _hands[side]
	var local := _rest[hand].inverse() * _rig.get_bone_pose_rotation(hand)
	var swing := Quaternion(Vector3.UP, local * Vector3.UP)
	var twist := swing.inverse() * local
	var angle := swing.get_angle()
	if angle > BEND_LIMIT:
		swing = Quaternion.IDENTITY.slerp(swing, BEND_LIMIT / angle)
	var roll := wrapf(2.0 * atan2(twist.y, twist.w), -PI, PI)
	# Fade out ambiguous half turns in legacy brace poses. Share the
	# remaining roll along the forearm without changing the wrist position.
	roll *= 1.0 - smoothstep(1.75, PI, absf(roll))
	var arm := _rig.get_bone_parent(hand)
	var share := Quaternion(Vector3.UP, roll * .52)
	var goal := (_rig.get_bone_pose_rotation(arm) * share).normalized()
	# Preserve the authored elbow-to-wrist direction exactly. Only damp
	# rotation around that line, including the watch during HitBrace.
	var previous := _forearm[side]
	var aligned := Quaternion(previous * Vector3.UP, goal * Vector3.UP) * previous
	var turn := aligned.angle_to(goal)
	if not planted and turn > .0001:
		goal = aligned.slerp(goal, minf(1.0, delta * 24.0 / turn))
	_forearm[side] = goal
	_rig.set_bone_pose_rotation(arm, goal)
	var next := (share.inverse() * _rest[hand] * swing * Quaternion(Vector3.UP, roll)).normalized()
	# Bound discontinuities when a brace is interrupted mid-reach.
	var change := _previous[side].angle_to(next)
	if not planted and change > .0001:
		next = _previous[side].slerp(next, minf(1.0, delta * 31.0 / change))
	_previous[side] = next
	_rig.set_bone_pose_rotation(hand, next)


func _vault_palm(hand: int, weight: float) -> void:
	var arm := _rig.get_bone_parent(hand)
	var parent := _rig.get_bone_global_pose(arm).basis.get_rotation_quaternion()
	var current := _rig.get_bone_pose_rotation(hand)
	var pose := parent * current
	var direction := Vector3(-.72, -.605, .53).normalized()
	var aim := Quaternion(pose * Vector3.UP, direction) * pose
	var palm := aim * _palm_axis
	var turn := palm.slide(direction).signed_angle_to(Vector3.DOWN.slide(direction), direction)
	var target := parent.inverse() * Quaternion(direction, turn) * aim
	_rig.set_bone_pose_rotation(hand, current.slerp(target, weight))
