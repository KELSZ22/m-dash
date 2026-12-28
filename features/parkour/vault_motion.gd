## The hitbox stays solid to every hazard during the vault.
extends RefCounted

const Zone = preload("res://world/obstacles/perfect_jump_zone.gd")
var target: Zone
var phase := 0.0
var floor_y: float
var cleared := false
var _crossing: float
var _duration: float
var _elapsed := 0.0
var _margin: float
var _lift: float


func start(zone: Zone, point: Vector3, speed: float, depth: float, seconds: float) -> bool:
	if speed <= 0.0 or not is_finite(seconds) or seconds <= 0.0:
		return false
	var box := zone.collision.shape as BoxShape3D
	var distance := point.z - zone.collision.global_position.z
	_margin = box.size.z * .5 + depth
	# Both sides need room for the solid shape and the animated stride.
	if minf(distance, seconds * speed - distance) < _margin + 1.0:
		return false
	target = zone
	_crossing = distance / speed
	_duration = seconds
	floor_y = point.y
	_lift = zone.collision.global_position.y + box.size.y * .5 - floor_y + .06
	return true


func advance(delta: float, height: float) -> float:
	_elapsed += delta
	if _duration - _elapsed <= .000001:
		_elapsed = _duration
	# Retime both halves around the actual hurdle without changing forward speed.
	if _elapsed < _crossing:
		phase = .5 * _elapsed / _crossing
	else:
		phase = .5 + .5 * (_elapsed - _crossing) / (_duration - _crossing)
	var rise := smoothstep(.09, .25, phase)
	var drop := smoothstep(.76, .88, phase)
	var y := floor_y + _lift * (rise - drop)
	return (y - height) / delta if y > floor_y else (floor_y - height - .01) / delta


func check_pass(point: Vector3) -> void:
	if not is_instance_valid(target) or not target.live():
		return
	var offset := point - target.collision.global_position
	var box := target.collision.shape as BoxShape3D
	if offset.z <= -_margin:
		cleared = absf(offset.x) <= box.size.x * .5 and offset.y >= box.size.y * .5
		target = null
