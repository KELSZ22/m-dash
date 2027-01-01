## Authored connection between two pooled buildings. The roofs own all solids.
extends Node3D

const Config = preload("ramp_config.gd")
const Profile = preload("res://world/chunks/course_profile.gd")
const GAP := 16.0
const TRIM := GAP - Profile.LENGTH * .5
@export var config: Config = preload("default_ramp.tres")
const ClimbProfile = preload("res://features/parkour/context/climb_profile.gd")
var climb: ClimbProfile
var span := GAP
var lateral_shift := 0.0
var rise := 0.0
var tier := 0
var destination: StaticBody3D
var _source: CollisionShape3D
var _surface: CollisionShape3D
var _joint := 0.0
@onready var recovery: Marker3D = $Recovery
@onready var ledge: Marker3D = $Ledge
@onready var approach: Area3D = $Approach


func is_automatic() -> bool:
	return false


## Each actor samples the crossing in its own physics step. Finish the
## shift before the recovery anchor so the ledge pose stays stationary.
func offset_at(z: float) -> float:
	return lateral_shift * smoothstep(0.0, .87, (global_position.z - z) / span)


func _ready() -> void:
	reset()


func reset() -> void:
	hide()
	destination = null
	_source = null
	_surface = null
	approach.monitoring = false


## Validate both complete buildings before trimming, then check the final edges
## again before making the timing cue or catcher connection available.
func prepare(body: StaticBody3D, height: float, difficulty: int, joint := 0.0) -> bool:
	reset()
	if not config or not config.valid() or not body or not config.drops.has(-height):
		return false
	if difficulty < 0 or difficulty >= config.intervals.size():
		return false
	_source = get_node_or_null("../RoofBody/Floor")
	_surface = body.get_node_or_null("Floor")
	destination = body
	_joint = joint
	rise = height
	tier = difficulty
	ledge.position = Vector3(0, height, -GAP)
	recovery.position = ledge.position + Vector3.FORWARD * config.landing_depth
	if not _valid_pair(false):
		reset()
		return false
	return true


func open() -> bool:
	if not _valid_pair(true):
		reset()
		return false
	approach.monitoring = true
	show()
	return true


func available() -> bool:
	return visible and _valid_pair(true)


func _valid_pair(trimmed: bool) -> bool:
	var half := Profile.LENGTH * .5
	var source_end := 0.0 if trimmed else -half + _joint
	var landing_start := -GAP if trimmed else -half
	return _matches(_source, source_end, half, 0.0) \
		and _matches(_surface, -3 * half + _joint, landing_start, rise if trimmed else 0.0) \
		and ledge.position.is_equal_approx(Vector3(0, rise, -GAP)) \
		and recovery.position.is_equal_approx(ledge.position + Vector3.FORWARD * config.landing_depth)


func _matches(surface: CollisionShape3D, front: float, back: float, top: float) -> bool:
	if not is_instance_valid(surface) or surface.disabled or not surface.shape is BoxShape3D:
		return false
	var body := surface.get_parent() as StaticBody3D
	if not body or (body.collision_layer & 1) == 0 or not surface.global_basis.is_equal_approx(Basis.IDENTITY):
		return false
	var half := (surface.shape as BoxShape3D).size * .5
	var center := to_local(surface.global_position)
	return absf(center.x) + Profile.SPACING + .55 <= half.x \
		and absf(center.z - half.z - front) < .01 and absf(center.z + half.z - back) < .01 \
		and absf(center.y + half.y - top) < .01
