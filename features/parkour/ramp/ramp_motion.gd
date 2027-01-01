## A path sampled by Runner before its single move_and_slide. All longitudinal
## coordinates are relative to the connector, including across origin shifts.
extends RefCounted

const Ramp = preload("ramp_obstacle.gd")
enum Outcome { PERFECT, EARLY, MISSED, TRANSFER, CLIMB }
enum Phase { LAUNCH, AIR_ROLL, AIRBORNE, HANG, PULL_UP, FALL, RECOVERY, LANDING, CLIMB }
var ramp: Ramp
var outcome: Outcome
var phase: Phase
var progress := 0.0
var _start: Vector3
var _curve := 0.0
var _apex := 0.0
var roof_line := 0.0
var _elapsed := 0.0
var _hang := false


static func classify(r: Ramp, distance: float, pace: float, dash: bool) -> int:
	if distance < 0 or pace <= 0 or not dash:
		return -1
	var seconds := distance / pace
	var perfect := r.config.window(r.tier)
	if seconds > perfect + r.config.early_seconds:
		return -1
	return Outcome.PERFECT if seconds <= perfect else Outcome.EARLY


func _init(source: Ramp, result: Outcome, point: Vector3) -> void:
	ramp = source
	outcome = result
	_start = point - source.global_position
	phase = Phase.FALL if result == Outcome.MISSED else Phase.LAUNCH
	if result == Outcome.TRANSFER:
		var rise := ramp.rise - _start.y
		_curve = jump_curve(rise, ramp.span)
		_apex = .5 + .5 * rise / _curve


## One downward acceleration over the entire arc. The minimum curvature
## leaves room to crest the higher edge before the feet touch down.
static func jump_curve(rise: float, span: float) -> float:
	return maxf(absf(rise) + 2.1, clampf(span * .43, 3.2, 4.6))


func _sample(next: Phase, t: float) -> void:
	phase = next
	progress = clampf(t, 0, 1)


func velocity(point: Vector3, pace: float, delta: float) -> Vector2:
	var local := point - ramp.global_position
	var cfg := ramp.config
	var end := -ramp.recovery.position.z
	var edge := -ramp.ledge.position.z - cfg.ledge_gap
	var forward := pace
	var height := ramp.rise
	if outcome == Outcome.CLIMB:
		_elapsed += delta
		_sample(Phase.CLIMB, _elapsed / ramp.climb.duration)
		var anchor := ramp.climb.anchor(progress, Vector2(-_start.z, _start.y))
		var y := anchor.y
		if progress >= 1.0:
			_sample(Phase.LANDING, 1)
			y = ramp.rise - .025
		return Vector2(-anchor.x - local.z, y - local.y) / delta
	if outcome == Outcome.TRANSFER:
		end = ramp.span + 1.0
		var t := clampf((_start.z - local.z + forward * delta) / (_start.z + end), 0, 1)
		var base := lerpf(_start.y, ramp.rise, t)
		roof_line = ramp.global_position.y + base
		height = base + _curve * t * (1.0 - t)
		# Match the existing push-off, knee tuck and foot strike to the
		# actual apex. The authored tuck is at 45% of RoofFlight.
		var launch := minf(.18, _apex * .5)
		if t < launch:
			_sample(Phase.LAUNCH, t / launch)
		elif t < _apex:
			_sample(Phase.AIRBORNE, .45 * inverse_lerp(launch, _apex, t))
		else:
			_sample(Phase.AIRBORNE, .45 + .55 * inverse_lerp(_apex, 1.0, t))
	elif outcome == Outcome.PERFECT:
		var t := clampf((_start.z - local.z + pace * delta) / (_start.z + end), 0, 1)
		height = lerpf(_start.y, ramp.rise, smoothstep(.17, 1, t)) + cfg.arc_height * 4 * t * (1 - t)
		if t < cfg.launch_fraction:
			_sample(Phase.LAUNCH, t / cfg.launch_fraction)
		else:
			_sample(Phase.AIR_ROLL, (t - cfg.launch_fraction) / (1.0 - cfg.launch_fraction))
	elif not _hang:
		# Ease into a fixed animation anchor. Slow the fall enough to read
		# even at maximum pace, without changing the director or Dash clock.
		if outcome == Outcome.MISSED:
			forward = minf(pace, (edge + _start.z) / cfg.fall_seconds)
		var remaining := edge + local.z
		forward = minf(forward, maxf(.01, remaining / delta))
		var t := clampf((_start.z - local.z + forward * delta) / (_start.z + edge), 0, 1)
		if outcome == Outcome.EARLY:
			_sample(Phase.AIRBORNE, t)
			height = lerpf(_start.y, ramp.rise - cfg.hang_drop, smoothstep(.43, 1, t)) + sin(PI * t) * cfg.arc_height * .91
		else:
			_sample(Phase.FALL, t)
			height = lerpf(_start.y, ramp.rise - cfg.fall_depth, smoothstep(.04, 1, t))
		_hang = t >= .9999
	else:
		_elapsed += delta
		var early := outcome == Outcome.EARLY
		var hold := cfg.hang_seconds if early else 0.0
		var pull := (_elapsed - hold) / cfg.pull_seconds
		var drop := cfg.hang_drop if early else cfg.fall_depth
		if pull < 1:
			_sample(Phase.HANG if pull < 0 else Phase.PULL_UP, _elapsed / cfg.hang_seconds if pull < 0 else pull)
			# Match the baked wrist heights at the hang and compression keys.
			var load := .10 * smoothstep(0, hold, _elapsed) if early else 0.0
			height -= drop - load
			height += (drop - load) * (.57 * smoothstep(0, .91, pull) + .43 * smoothstep(.53, .95, pull))
			height += .19 * smoothstep(.75, 1, pull)
			forward = .055 + smoothstep(.88, 1, pull) * 3.5
		else:
			var t := (_elapsed - hold - cfg.pull_seconds) / cfg.recovery_seconds
			_sample(Phase.RECOVERY, t)
			height += .19 * (1.0 - smoothstep(0, .6, t))
			forward = pace * lerpf(cfg.recovery_scale, 1.0, smoothstep(0, 1, t))
	if local.z - forward * delta <= -end:
		_sample(Phase.LANDING, 1)
		height = ramp.rise - .025
	return Vector2(-forward, (height - local.y) / delta)


func on_destination(actor: CharacterBody3D) -> bool:
	if phase != Phase.LANDING or not actor.is_on_floor() or not ramp.available():
		return false
	for i in actor.get_slide_collision_count():
		var contact := actor.get_slide_collision(i)
		if contact.get_collider() == ramp.destination and contact.get_normal().y > .9:
			return true
	return false


func clip() -> StringName:
	match phase:
		Phase.CLIMB: return ramp.climb.clip
		Phase.LAUNCH: return &"PerfectLaunch"
		Phase.AIR_ROLL: return &"CinematicAirRoll"
		Phase.AIRBORNE: return &"RoofFlight" if outcome == Outcome.TRANSFER else &"LedgeReach"
		Phase.HANG: return &"LedgeHang"
		Phase.PULL_UP: return &"LedgePull"
		Phase.FALL: return &"MissedJump"
		_: return &"RoofRecover"


func reward() -> int:
	var cfg := ramp.config
	match outcome:
		Outcome.CLIMB: return ramp.climb.style
		Outcome.PERFECT: return cfg.style + cfg.perfect_bonus
		Outcome.EARLY: return cfg.ledge_style
		_: return 0
