extends RefCounted

const Player = preload("res://features/player/runner.gd")


static func classify(state: Player.State, body: PhysicsBody3D, normal: Vector3) -> StringName:
	if state == Player.State.AIRBORNE:
		return &"HitAirborne"
	if state == Player.State.SLIDING:
		return &"HitSlide"
	# World X points right. A positive normal pushes away from a left obstacle.
	if absf(normal.x) > .55:
		return &"HitSideLeft" if normal.x > 0.0 else &"HitSideRight"
	if body.get_meta(&"impact_kind", &"heavy") == &"light":
		return &"HitLight"
	return &"HitHeavy"
