## Immutable timing shared by movement and the in-place animation.
extends "ability_effect.gd"

const CLIPS := [&"DashStart", &"DashAccelerate", &"DashSustain", &"DashDecelerate", &"DashRecovery"]

@export var allow_airborne := true
@export_range(0.05, 1.0) var start_seconds := 3.0 / 30.0
@export_range(0.05, 1.0) var acceleration_seconds := 4.0 / 30.0
@export_range(0.05, 10.0) var sustain_seconds := 8.0 / 30.0
@export_range(0.05, 1.0) var deceleration_seconds := 4.0 / 30.0
@export_range(0.05, 1.0) var recovery_seconds := 5.0 / 30.0
@export_range(0.0, 0.25) var initial_push := 0.06


func total_seconds() -> float:
	return start_seconds + acceleration_seconds + sustain_seconds + deceleration_seconds + recovery_seconds


func phase_seconds(index: int) -> float:
	match index:
		0: return start_seconds
		1: return acceleration_seconds
		2: return sustain_seconds
		3: return deceleration_seconds
		_: return recovery_seconds


func phase_at(elapsed: float) -> int:
	for i in CLIPS.size() - 1:
		elapsed -= phase_seconds(i)
		if elapsed < -0.000001:
			return i
	return CLIPS.size() - 1


func begin(player: Player) -> void:
	player.forward_scale = speed_at(0.0)


func speed_at(elapsed: float) -> float:
	var burst := elapsed - start_seconds
	var braking := burst - acceleration_seconds - sustain_seconds
	var drive := lerpf(initial_push, 1.0, smoothstep(0.0, acceleration_seconds, burst))
	drive *= 1.0 - smoothstep(0.0, deceleration_seconds, braking)
	return lerpf(1.0, forward_multiplier, drive)
