## The live pool owns one stretch of street per lot, including the incoming
## crossing. Geometry is local to the lot so rebasing moves the whole block.
extends Node3D

const Plan = preload("city_plan.gd")
const APARTMENTS := [
	["Bayan0", "Bayan2"], ["Bayan1", "Bayan3", "Bayan4"],
	["Bayan0", "Bayan1", "Bayan3"], ["Bayan2", "Bayan3"], ["Bayan1", "Bayan4"],
]
const ROWS := ["Purok0", "Purok1", "Purok2", "Purok3", "Purok4", "Purok5"]
const LOW := ["Dugtong0", "Dugtong1", "Dugtong2"]
# Two sides, three bands of up to two groups, a skyline and two props per
# side, then a low frontage, two vehicles and a cable span.
const CAPACITY := 22
var _art: Array[MeshInstance3D] = []
var _road := MeshInstance3D.new()
var _pavement := MeshInstance3D.new()
var _rng := RandomNumberGenerator.new()
var _count := 0
var frontage: MeshInstance3D


func build(asphalt: BoxMesh, paving: BoxMesh, paint: Material) -> void:
	_road.mesh = asphalt
	_pavement.mesh = paving
	for ground in [_road, _pavement]:
		ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ground)
	for i in CAPACITY:
		var view := MeshInstance3D.new()
		view.material_override = paint
		view.visibility_range_end = 115
		add_child(view)
		_art.append(view)


func place(lot: Plan.Lot, prior: Plan.Lot, meshes: Dictionary, authored: bool) -> bool:
	var gap := lot.back() - prior.front() if prior else 0.0
	var length := lot.size.z + gap
	_road.scale = Vector3(182, .12, length)
	_road.position = Vector3(0, -.1, gap * .5)
	_pavement.scale = Vector3(98, .08, lot.size.z + 1.6)
	_pavement.position = Vector3(0, -.04, 0)
	for view in _art:
		view.hide()
	_count = 0
	frontage = null
	if authored and lot.index > 0:
		return true
	_rng.seed = lot.detail_seed
	# Fit to the actual asymmetric bays and extensions, not the collision box.
	var shell: AABB = meshes[lot.key].get_aabb()
	var begin := -lot.size.z * .5
	var end := lot.size.z * .5 - (31.0 if authored else 0.0)
	for side: int in [-1, 1]:
		var edge := lot.x + (shell.position.x if side < 0 else shell.end.x)
		_flank(lot, meshes, side, edge, begin, end)
	if not prior:
		return true
	return _cross_street(lot, prior, gap, meshes)


func _flank(lot: Plan.Lot, meshes: Dictionary, side: int, edge: float, begin: float, end: float) -> void:
	var options: Array = APARTMENTS[lot.stage]
	var cursor := edge + side * _rng.randf_range(1.2, 2.0)
	for band in 3:
		var depth := begin
		var occupied := 0.0
		for i in 2:
			var key: String = ROWS[_rng.randi_range(0, ROWS.size() - 1)]
			var angle := -side * PI * .5
			if end - depth < 16.4 or (band > 0 and _rng.randf() < .46):
				if end - depth < 10.0:
					break
				key = options[_rng.randi_range(0, options.size() - 1)]
			if band > 0:
				angle += _rng.randf_range(-.08, .08)
			var mesh: Mesh = meshes[key]
			var bounds := Transform3D(Basis(Vector3.UP, angle), Vector3.ZERO) * mesh.get_aabb()
			if depth + bounds.size.z > end:
				if i > 0:
					break
				# Shorter buildings can take a whole row facing the cross street.
				mesh = meshes[ROWS[_rng.randi_range(0, ROWS.size() - 1)]]
				angle = 0
				bounds = mesh.get_aabb()
			var recess := _rng.randf_range(.05, 1.05)
			var x := cursor + side * recess - (bounds.position.x if side > 0 else bounds.end.x)
			var slack := end - depth - bounds.size.z
			if slack < 10.0:
				depth += _rng.randf_range(0, maxf(slack, 0.0))
			_draw(mesh, x, depth + bounds.end.z, angle, band == 0)
			occupied = maxf(occupied, recess + bounds.size.x)
			depth += bounds.size.z + .16
		cursor += side * (occupied + _rng.randf_range(.25, 1.2))
	var far: Mesh = meshes["Far" + str(_rng.randi_range(0, 4))]
	_draw(far, cursor + side * 10, (begin + end) * .5, 0, false)
	var palm: String = ["Palm6", "Palm11", "Palm15"][_rng.randi_range(0, 2)]
	_draw(meshes[palm], edge + side * .75, lerpf(begin, end, _rng.randf_range(.23, .83)), _rng.randf() * TAU)
	_draw(meshes["Lamp"], edge + side * .65, begin + .4, -PI * .5)


func _cross_street(lot: Plan.Lot, prior: Plan.Lot, gap: float, meshes: Dictionary) -> bool:
	var near_edge := -lot.size.z * .5 - gap
	var center := (prior.x + lot.x) * .5
	var max_height := minf(prior.size.y, lot.size.y - (Plan.Timing.fall_depth if prior.precision else 0.0))
	var first := _rng.randi_range(0, LOW.size() - 1)
	for i in LOW.size():
		var mesh: Mesh = meshes[LOW[(first + i) % LOW.size()]]
		var bounds := mesh.get_aabb()
		if bounds.size.z + 1.0 > gap or bounds.end.y >= max_height - .5:
			continue
		var offset := near_edge + .55 + bounds.end.z
		frontage = _draw(mesh, center + _rng.randf_range(-1.5, 1.5), offset, 0)
		var street := near_edge + (gap + .55 + bounds.size.z) * .5
		if gap - bounds.size.z > 5.0:
			_draw(meshes["Jeepney"], center - 4, street, PI * .5)
			_draw(meshes["Tricycle"], center + 4, street, -PI * .5)
			if max_height > 11.0:
				_draw(meshes["Wires"], center, street + 1.45, 0)
		return true
	return false


func _draw(mesh: Mesh, x: float, distance: float, angle: float, shadows := true) -> MeshInstance3D:
	var view := _art[_count]
	_count += 1
	view.mesh = mesh
	view.position = Vector3(x, 0, -distance)
	view.rotation.y = angle
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.show()
	return view
