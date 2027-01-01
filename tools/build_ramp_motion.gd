## godot --headless --script tools/build_ramp_motion.gd
## Shared body tracks only. No root keys or edits to either imported model.
extends "res://tools/build_runner_animations.gd"

const KNEE_DRIVE := [.83, 34, -13, -.28, .65, 55, .36, .62, 19, 48, 73, -62, 52]
const REACH := [.85, 19, 4, -.49, .36, 49, .11, .42, 28, 90, 30, 75, 38]
const HANG := [.83, 8, 1, -.22, .23, 34, -.08, .34, 35, 105, 16, 102, 20]
const LOAD_ARMS := [.79, 16, -2, -.29, .30, 43, .08, .48, 35, 81, 54, 79, 55]
const CLEAR := [.62, 53, 7, -.36, .29, 35, .26, .32, 20, -4, 40, -7, 39]
const FLARE := [.86, 5, -14, -.30, .38, 28, .34, .47, 26, 98, 48, -57, 58]
const DROP := [.85, -7, 8, .18, .28, 21, -.31, .30, 44, 114, 18, 93, 40]
const FILE := "res://assets/animations/ramp_motion.res"


func _initialize() -> void:
	var model := RIG.instantiate()
	root.add_child(model)
	skeleton = model.get_node("Athlete/Skeleton3D")
	for i in skeleton.get_bone_count():
		rest.append(skeleton.get_bone_global_rest(i))
	_bake(&"PerfectLaunch", .18, false)
	_bake(&"CinematicAirRoll", .82, false)
	_bake(&"RoofFlight", .56, false)
	_bake(&"LedgeReach", .58, false)
	_bake(&"LedgeHang", .16, false)
	_bake(&"LedgePull", .38, false)
	_bake(&"RoofRecover", .24, false)
	_bake(&"MissedJump", .56, false)
	model.free()
	quit(ResourceSaver.save(library, FILE, ResourceSaver.FLAG_COMPRESS))


func _pose(name: StringName, phase: float) -> void:
	var t := smoothstep(0, 1, phase)
	match name:
		&"PerfectLaunch":
			_athletic_pose(DRIVE, RISE, t)
		&"CinematicAirRoll":
			_air_roll(phase)
			return
		&"RoofFlight":
			if phase < .45:
				_athletic_pose(RISE, KNEE_DRIVE, smoothstep(0, .45, phase))
			else:
				_athletic_pose(KNEE_DRIVE, STRIKE, smoothstep(.45, 1, phase))
		&"LedgeReach":
			if phase < .6:
				_athletic_pose(DRIVE, REACH, smoothstep(0, .6, phase))
			else:
				_athletic_pose(REACH, HANG, smoothstep(.6, 1, phase))
		&"LedgeHang":
			_athletic_pose(HANG, LOAD_ARMS, t)
		&"LedgePull":
			_athletic_pose(LOAD_ARMS, CLEAR, t)
		&"RoofRecover":
			_athletic_pose(CLEAR, STRIKE, t)
		&"MissedJump":
			if phase < .48:
				_athletic_pose(STRIKE, FLARE, smoothstep(0, .48, phase))
			else:
				_athletic_pose(FLARE, DROP, smoothstep(.48, 1, phase))
	_lift_low_feet()


## One off-axis rotation authored on the pelvis only. The first and last
## poses match PerfectLaunch and LandNormal. The actor root never rotates.
func _air_roll(t: float) -> void:
	const SWEEP := [.89, 29, -17, -.37, .46, 59, .26, .58, 27, 52, 76, -42, 49]
	const FOLD := [.93, 40, -9, .035, .64, 42, .19, .71, 32, 19, 56, 7, 72]
	const RELEASE := [.88, 34, 12, .09, .61, 38, .35, .46, 8, -17, 61, 19, 70]
	if t < .16:
		_athletic_pose(RISE, SWEEP, smoothstep(0, .16, t))
	elif t < .39:
		_athletic_pose(SWEEP, FOLD, smoothstep(.16, .39, t))
	elif t < .74:
		_athletic_pose(FOLD, RELEASE, smoothstep(.47, .74, t))
	else:
		_athletic_pose(RELEASE, STRIKE, smoothstep(.74, 1, t))
	var curl := smoothstep(.08, .36, t) * (1 - smoothstep(.57, .86, t))
	_orient("Neck", lerpf(10.5, 47.0, curl), -5 * curl)
	_orient("Head", lerpf(4.6, 61.0, curl), -8 * curl)
	# Ease continuously through inversion without pausing at key poses.
	var u := clampf((t - .015) / .91, 0.0, 1.0)
	var turn := TAU * (u - .66 * sin(TAU * u) / TAU)
	var bank := Quaternion(Vector3(.94, .08, -.33).normalized(), turn)
	var hips := skeleton.find_bone("Pelvis")
	_set_global_rotation(hips, bank * _global_pose(hips).basis.get_rotation_quaternion())
