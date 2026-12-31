## Pooled takeoff, open air and landing markers in chunk-local space.
extends Node3D

const Config = preload("ramp_config.gd")
const Profile = preload("res://world/chunks/course_profile.gd")
const GAP := 16.0
const TRIM := GAP - Profile.LENGTH * .5
const WIDTH := 8.0
@export var config: Config = preload("default_ramp.tres")
var rise := 0.0
var tier := 0
var destination: StaticBody3D
var _surface: CollisionShape3D
@onready var recovery: Marker3D = $Recovery
@onready var ledge: MeshInstance3D = $Ledge
@onready var approach: Area3D = $Approach


func _ready() -> void:
	reset()
	var run := config.incline_length
	var lift := config.lip_height
	var wedge := PackedVector3Array()
	for x: float in [-WIDTH * .5, WIDTH * .5]:
		# Bury the back face below the roof so a fast sweep only meets
		# the incline. The forward face ends exactly at the lip.
		wedge.append_array([Vector3(x, -.6, run + 2), Vector3(x, -2 * lift / run, run + 2),
			Vector3(x, lift, 0), Vector3(x, -.6, 0)])
	var shape := ConvexPolygonShape3D.new()
	shape.points = wedge
	$Takeoff/Shape.shape = shape
	$Plate.rotation.x = atan2(lift, run)
	$Plate.position = Vector3(0, lift * .5, run * .5)
	$Plate.scale.z = Vector2(run, lift).length() / 7.0
	$Lip.position.y = lift * .5
	$Lip.scale.y = lift
	# Stagger the skyline well outside the course and leave the entire
	# foreground open. No collision bodies are used for scenery.
	var district := $District.multimesh as MultiMesh
	if district.instance_count == 0:
		const TOWERS := [
			Vector3(-8.6, -11, -7), Vector3(8.7, -15, -9),
			Vector3(-17, -4, -5), Vector3(18, -6, -10),
			Vector3(-22, 3, -18), Vector3(20, 4, -24),
			Vector3(-31, 7, -11), Vector3(30, -3, -13),
			Vector3(-23, 1, -36), Vector3(29, 2, -40),
		]
		district.instance_count = TOWERS.size()
		for i in TOWERS.size():
			var scale_xz := .70 + .12 * (i % 3)
			var basis := Basis.from_scale(Vector3(scale_xz, 1, scale_xz))
			district.set_instance_transform(i, Transform3D(basis, TOWERS[i] + Vector3.DOWN * 25))
	# All pooled instances share a single batch of three chevrons per lane.
	var arrows := $Plate/Arrows.multimesh as MultiMesh
	if arrows.instance_count == 0:
		arrows.instance_count = 18
		var index := 0
		for lane in range(-1, 2):
			for row in range(-1, 2):
				for side: float in [-1, 1]:
					var center := Vector3(lane * Profile.SPACING + side * .4, .014, 1.8 * row)
					arrows.set_instance_transform(index, Transform3D(Basis(Vector3.UP, -.64 * side), center))
					index += 1


func reset() -> void:
	hide()
	destination = null
	_surface = null
	$Takeoff.collision_layer = 0
	approach.monitoring = false


## Check the complete incoming deck, then recheck the shortened deck
## at its final elevation before turning on the takeoff.
func prepare(body: StaticBody3D, height: float, difficulty: int) -> bool:
	reset()
	if not config.valid() or not body or not is_finite(height) or not config.drops.has(-height):
		return false
	destination = body
	_surface = body.get_node_or_null("Floor")
	rise = height
	tier = difficulty
	ledge.position = Vector3(0, height - .095, -GAP)
	recovery.position = Vector3(0, height, -GAP - config.landing_depth)
	$Facade.position = Vector3(0, height - 25.04, -GAP - 4.51)
	for beacon: MeshInstance3D in [$BeaconLeft, $BeaconRight]:
		beacon.position.y = height + .77
		beacon.position.z = -GAP - .1
	return _valid_landing(height, TRIM)


func open() -> bool:
	if not _valid_landing(0):
		reset()
		return false
	$Takeoff.collision_layer = 1
	approach.monitoring = true
	show()
	return true


func available() -> bool:
	return visible and _valid_landing(0)


func _valid_landing(pending_rise: float, trim := 0.0) -> bool:
	if not is_instance_valid(destination) or not is_instance_valid(_surface):
		return false
	if _surface.disabled or not _surface.shape is BoxShape3D or (destination.collision_layer & 1) == 0:
		return false
	if not _surface.global_basis.is_equal_approx(Basis.IDENTITY):
		return false
	var half := (_surface.shape as BoxShape3D).size * .5
	var anchor := _surface.to_local(recovery.global_position - Vector3.UP * pending_rise)
	if absf(half.z * 2 - (Profile.LENGTH - TRIM + trim)) > .01:
		return false
	return anchor.is_finite() and absf(anchor.x) + Profile.SPACING + .55 <= half.x \
		and absf(anchor.z) + .55 < half.z and absf(anchor.y - half.y) < .01 \
		and absf(anchor.z + config.landing_depth + trim - half.z) < .01


func incline_height(distance: float) -> float:
	return config.lip_height * clampf(1.0 - distance / config.incline_length, 0, 1)
