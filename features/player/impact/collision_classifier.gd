extends RefCounted

const Player = preload("res://features/player/runner.gd")
const Recovery = preload("res://features/player/recovery/obstacle_recovery_controller.gd")
const Path = Recovery.Definition.Path


## Impact clip for the contact. Recovery clips start only after recoil and delay.
static func classify(state: Player.State, plan: Recovery.Plan) -> StringName:
	if plan.path == Path.BREAK:
		return plan.definition.impact_animation
	if state == Player.State.AIRBORNE:
		return &"HitAirborne"
	if state == Player.State.SLIDING:
		return &"HitSlide"
	if plan.side_contact or plan.definition.category == Recovery.Definition.Category.SIDE_OBSTACLE:
		return plan.clip
	return plan.definition.impact_animation
