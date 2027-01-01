## Authored, non-solid link. Endpoints are measured from actual building solids.
extends "res://features/parkour/ramp/ramp_obstacle.gd"

var precision := false


func connect_roofs(source: StaticBody3D, target: StaticBody3D, from_x: float, to_x: float,
		requires_dash: bool) -> bool:
	if not config or not source or not target or source == target:
		return false
	_source = source.get_node_or_null("Floor")
	_surface = target.get_node_or_null("Floor")
	if not _source or not _surface or not _source.shape is BoxShape3D or not _surface.shape is BoxShape3D:
		return false
	destination = target
	precision = requires_dash
	global_position = Vector3(from_x, source.global_position.y,
		source.global_position.z - (_source.shape as BoxShape3D).size.z * .5)
	span = global_position.z - target.global_position.z - (_surface.shape as BoxShape3D).size.z * .5
	lateral_shift = to_x - from_x
	rise = target.global_position.y - source.global_position.y
	ledge.position = Vector3(lateral_shift, rise, -span)
	recovery.position = ledge.position + Vector3.FORWARD * config.landing_depth
	return open()


func is_automatic() -> bool:
	return not precision and not climb


## Ordinary jumps keep their lateral momentum between the two edges.
## Ease the first and last tenth to avoid snapping the chase camera.
func offset_at(z: float) -> float:
	if climb:
		return 0.0
	if precision:
		return super.offset_at(z)
	var t := clampf((global_position.z - z) / span, 0.0, 1.0)
	var u := minf(t, 1.0 - t)
	var drift := (5.0 * u * u if u < .1 else u - .05) / .9
	return lateral_shift * (drift if t < .5 else 1.0 - drift)


func _valid_pair(_trimmed: bool) -> bool:
	if climb:
		if not climb.valid() or precision or not is_zero_approx(span) or not is_zero_approx(lateral_shift) or not is_equal_approx(rise, climb.wall_height):
			return false
	elif span < 7:
		return false
	if not config or not config.valid() or span > GAP or absf(rise) > 6 or absf(lateral_shift) > 6:
		return false
	if precision and (not is_equal_approx(span, GAP) or not _approved_drop()):
		return false
	return ledge.position.is_equal_approx(Vector3(lateral_shift, rise, -span)) \
		and recovery.position.is_equal_approx(ledge.position + Vector3.FORWARD * config.landing_depth) \
		and _valid_edge(_source, global_position, -1) and _valid_edge(_surface, ledge.global_position, 1)


func _valid_edge(floor_shape: CollisionShape3D, point: Vector3, side: int) -> bool:
	if not is_instance_valid(floor_shape) or floor_shape.disabled or not floor_shape.shape is BoxShape3D:
		return false
	var half := (floor_shape.shape as BoxShape3D).size * .5
	var at := floor_shape.to_local(point)
	return (floor_shape.get_parent().collision_layer & 1) != 0 and floor_shape.global_basis.is_equal_approx(Basis.IDENTITY) \
		and absf(at.x) + Profile.SPACING + .55 < half.x and half.z > config.landing_depth + 2 \
		and is_equal_approx(at.y, half.y) and is_equal_approx(at.z, side * half.z)


func _approved_drop() -> bool:
	for drop in config.drops:
		if is_equal_approx(drop, -rise):
			return true
	return false
