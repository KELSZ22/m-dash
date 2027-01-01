## Context precedence for the existing input actions. No dependency on art.
extends RefCounted

const Zone = preload("res://world/obstacles/perfect_jump_zone.gd")
const Motion = preload("res://features/parkour/ramp/ramp_motion.gd")


static func crossing(link: Motion.Ramp, point: Vector3, jump: bool, pace: float,
		dash: bool, automatic: bool, advance: float) -> int:
	if not link:
		return -1
	var left := point.z - link.global_position.z
	if link.climb:
		var cue := link.climb.jump_window if jump else link.climb.auto_start
		return Motion.Outcome.CLIMB if left <= cue and link.available() else -1
	if automatic:
		return Motion.Outcome.TRANSFER if left <= 1.2 and link.available() else -1
	if not link.available():
		return -1
	if jump:
		var result := Motion.classify(link, left, pace, dash)
		if result >= 0:
			return result
	return Motion.Outcome.MISSED if left <= advance else -1


static func vault_zone(actor: CharacterBody3D, lane_x: float, speed: float) -> Zone:
	for zone: Zone in actor.get_tree().get_nodes_in_group(&"perfect_jump_zones"):
		if zone.get_world_3d() == actor.get_world_3d() and zone.contains(
				actor.global_position, lane_x, speed / Zone.REFERENCE_SPEED):
			return zone
	return null
