## Immutable timing shared by movement and the in-place animation.
extends "ability_effect.gd"

const CLIPS := [&"DashStart", &"DashAccelerate", &"DashSustain", &"DashDecelerate", &"DashRecovery"]

@export var allow_airborne := true
@export_range(0.05, 1.0) var start_seconds := 3.0 / 30.0
@export_range(0.05, 1.0) var acceleration_seconds := 4.0 / 30.0
@export_range(0.05, 10.0) var sustain_seconds := 8.0 / 30.0
@export_range(0.05, 1.0) var deceleration_seconds := 4.0 / 30.0
@export_range(0.05, 1.0) var recovery_seconds := 5.0 / 30.0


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
	player.phasing = contact == Contact.PHASE
	player.dash_peak_scale = forward_multiplier
	player.forward_scale = speed_at(.5 / Engine.physics_ticks_per_second)


func finish(player: Player) -> void:
	super.finish(player)
	player.phasing = false
	player.dash_peak_scale = 1.0


func speed_at(elapsed: float) -> float:
	# Use the entire start and recovery for travel. Both joins to sustain
	# have zero slope, even when the phase durations are retuned.
	var peak := start_seconds + acceleration_seconds
	var drive := smoothstep(0.0, peak, elapsed)
	drive *= 1.0 - smoothstep(peak + sustain_seconds, total_seconds(), elapsed)
	return lerpf(1.0, forward_multiplier, drive)


## Each smoothstep ramp contributes half its duration at peak boost.
## The result is the extra distance per metre/second of normal pace.
func extra_travel_seconds() -> float:
	return maxf(0.0, forward_multiplier - 1.0) * .5 * (total_seconds() + sustain_seconds)
