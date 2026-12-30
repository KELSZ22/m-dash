## A route certificate is a continuous sequence of open lanes. Lateral movement
## remains available in jump, slide and roll, so no vertical action is mandatory.
extends RefCounted

const Director = preload("difficulty_director.gd")
const Profile = preload("res://world/chunks/course_profile.gd")
const PHANTOM = preload("res://features/parkour/abilities/phantom_dash.tres")
var director: Director
var depth := 1.0
var width := 2.1
var player_depth := .6
var slide_depth := 1.75
var player_width := .7


func _init(owner: Director) -> void:
	director = owner


func measure(hazards: Array[StaticBody3D], standing: Vector3, sliding: Vector3) -> void:
	player_depth = standing.z
	slide_depth = sliding.z
	player_width = maxf(standing.x, sliding.x)
	width = 0
	depth = 0
	for body in hazards:
		var box := (body.get_node("Collision") as CollisionShape3D).shape as BoxShape3D
		width = maxf(width, box.size.x)
		depth = maxf(depth, box.size.z)


func spacing(speed: float, tier: int, lanes: int) -> float:
	var movement := director.movement
	var config := director.config
	var latency := config.input_seconds + 1.0 / Engine.physics_ticks_per_second
	var response := config.reaction_seconds[tier] + latency
	if lanes > 0:
		response += movement.lane_travel_time(Profile.SPACING, lanes)
	# Reserve the longer side of a centred optional clearance, including a
	# dive from the apex. These overlap a lane change, never require one.
	var half_jump := movement.jump_speed / movement.gravity
	var dive := .5 * movement.jump_speed * half_jump / movement.roll_descent_speed
	var slide := maxf(movement.slide_entry_seconds, movement.slide_seconds * .5)
	var recovery := maxf(half_jump, maxf(slide + movement.slide_recovery_seconds, dive + movement.roll_seconds))
	# The protected route uses the standing box. Optional slide clearance
	# uses its longer collider and can overlap lateral input.
	return depth + maxf(player_depth + speed * response, slide_depth + speed * (recovery + latency))


func allows(hazards: PackedInt32Array, previous: int, lane: int, gap: float, speed: float, tier: int) -> bool:
	if absi(lane) > 1 or hazards.size() != 3 or hazards[lane + 1] != -1:
		return false
	if (width + player_width) * .5 >= Profile.SPACING:
		return false
	for i in 3:
		if hazards[i] < -1 or hazards[i] > 2:
			return false
		if hazards[i] == 0 and not ((i > 0 and hazards[i-1] < 0) or (i < 2 and hazards[i+1] < 0)):
			return false
	var required := spacing(speed, tier, absi(lane - previous))
	# Dash can pass intervening rows. Keep the ordinary open route between
	# solid rows, but let the player see the exit turn a full burst earlier.
	# Budget the integrated excess travel, not sustained peak speed forever.
	var extra := speed * PHANTOM.effect.extra_travel_seconds()
	return required <= gap and required + extra <= director.config.visible_metres
