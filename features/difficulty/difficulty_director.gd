class_name DifficultyDirector
extends RefCounted

const Config = preload("difficulty_config.gd")
const DEFAULT = preload("default_difficulty.tres")
const Movement = preload("res://features/player/movement_config.gd")

var config: Config
var movement: Movement
var distance := 0.0
var start_distance := 0.0
var tier := 0
var elapsed := 0.0
var peak_speed := 0.0
var speed := 0.0
var target := 0.0
var accepted := 0
var rejected := 0
var empty := 0
var min_spacing := 0.0
## Development tuning only. The maximum speed still applies.
var pace_multiplier := 1.0


func _init(settings: Movement, profile: Config = DEFAULT, start := 0.0) -> void:
	movement = settings
	config = profile if profile and profile.valid() else DEFAULT
	start_distance = maxf(0, start)
	distance = start_distance
	tier = config.tier_at(distance)
	target = speed_at(distance)
	speed = target


func speed_at(metres: float) -> float:
	var pace := lerpf(movement.speed, config.maximum_speed, config.progress_at(metres))
	return minf(config.maximum_speed, pace * pace_multiplier)


func advance(metres: float, actual_speed: float, delta: float) -> void:
	# Monotonic course coordinate excludes recoil and re-traversing lost ground.
	distance = maxf(distance, start_distance + metres)
	tier = config.tier_at(distance)
	target = speed_at(distance)
	speed = move_toward(speed, target, config.acceleration * delta)
	peak_speed = maxf(peak_speed, actual_speed)
	elapsed += delta


func stats(points: int, course_seed: int) -> Dictionary:
	return {"score": points, "distance": distance, "peak_speed": peak_speed,
		"tier": config.TIERS[tier], "duration": elapsed, "version": config.version, "seed": course_seed}
