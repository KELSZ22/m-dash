## A pooled slice of Mithi, including the incoming cross street.
## All positions are local to the moving lot. Art never consumes the layout RNG.
extends Node3D

const Plan = preload("city_plan.gd")
# In CityPlan.Stage order. Mithi homes include their own roof furniture.
const FRONTAGES := [
	["Nena", "Bughaw", "Rosas", "Maya", "Pilar", "Sinag", "Bituin", "Sinta"],
	["Duyan", "Lola", "Puno", "Agos", "Tala", "Amihan", "Habi", "Rosas"],
	["Ligaya", "Nena", "Habagat", "Kanto", "Isla", "Lirio", "Luntian"],
	["Paz", "Sikat", "Ilaw", "Likha", "Alon", "Hapon", "Tamis", "Balsa"],
	["Lakambini", "Narra", "Perlas", "Duyan", "Rosas", "Habagat", "Amihan"],
]
# Width, depth and eave elevation in the original Blender entrance frame.
const UPPER := {
	"Hapon": Vector3(6.1, 8.6, 6.24), "Agos": Vector3(5.7, 8.3, 6.24),
	"Isla": Vector3(5.7, 7.4, 6.24), "Lola": Vector3(5.3, 8.3, 6.24),
	"Lirio": Vector3(5.3, 8.1, 6.24), "Puno": Vector3(5.6, 7.8, 6.24),
	"Rosas": Vector3(5.8, 9.3, 9.36), "Habagat": Vector3(6.2, 8.7, 9.36),
	"Duyan": Vector3(7.3, 9.4, 9.36), "Narra": Vector3(6.5, 9.2, 9.36),
	"Lakambini": Vector3(6.3, 8.4, 9.36),
}
const SKYLINE := ["Hapon", "Rosas", "Duyan", "Agos", "Isla", "Habagat", "Narra",
	"Lola", "Puno", "Lakambini", "Lirio"]
const CROSSINGS := ["MithiKanto", "MithiBughaw", "MithiHabi", "MithiSinta"]
const CARS := ["MithiTricyclegold", "MithiJeepneyscarlet", "MithiJeepneyteal"]
# At most 12 plots per row, 3 raised plots in every 5, plus eight street
# and balcony pieces per side. Keep room for the incoming cross street.
const CAPACITY := 98
var _art: Array[MeshInstance3D] = []
var _road := MeshInstance3D.new()
var _walks: Array[MeshInstance3D] = []
var _rng := RandomNumberGenerator.new()
var _count := 0
var _paint: Material
var frontage: MeshInstance3D


func build(asphalt: BoxMesh, paving: BoxMesh, paint: Material) -> void:
	_paint = paint
	_road.mesh = asphalt
	_road.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_road)
	for side in 2:
		var walk := MeshInstance3D.new()
		walk.mesh = paving
		walk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(walk)
		_walks.append(walk)
	for i in CAPACITY:
		var view := MeshInstance3D.new()
		view.hide()
		add_child(view)
		_art.append(view)


func place(lot: Plan.Lot, prior: Plan.Lot, meshes: Dictionary) -> bool:
	var gap := lot.back() - prior.front() if prior else 0.0
	var length := lot.size.z + gap
	_road.scale = Vector3(182, .12, length)
	_road.position = Vector3(0, -.06, gap * .5)
	for i in _count:
		_art[i].hide()
	_count = 0
	frontage = null
	_rng.seed = lot.detail_seed
	var shell: AABB = meshes["Raid" + lot.key].get_aabb()
	for side: int in [-1, 1]:
		var edge := lot.x + (shell.position.x if side < 0 else shell.end.x)
		var street_width := 4.8 if side == 1 else 2.3
		var curb := edge + side * (street_width - .25)
		var walk := _walks[0 if side < 0 else 1]
		walk.scale = Vector3(29, .08, length)
		walk.position = Vector3(curb + side * 14.5, 0, gap * .5)
		var start := -lot.size.z * .5
		var end := start + length
		_row(lot, meshes, side, curb + side * .25, start, end, true)
		_row(lot, meshes, side, curb + side * 14.7, start, end, false)
		var tower := "Tower" + str(_rng.randi_range(0, 4))
		var backdrop := _draw(meshes[tower], Vector3(curb + side * 37, 0, start + 7), 0, false)
		backdrop.scale.y = .72
		var yaw := -side * PI * .5
		# Face the balcony out over the street. Its inner edge stays outside the playable roof.
		var balcony := "Veranda" if (lot.index + int(side > 0)) % 2 else "Wash"
		var lip := lot.x + side * (lot.size.x * .5 + .19)
		var along := .32 if lot.index == 0 and side > 0 else .11
		_draw(meshes[balcony], Vector3(lip, lot.size.y, along * lot.size.z), -yaw)
		var palm := _draw(meshes["MithiNiyog"], Vector3(curb, .04, start + 3), yaw)
		palm.scale = Vector3.ONE * _rng.randf_range(1.35, 1.81)
		_draw(meshes["MithiPoste"], Vector3(curb, .04, start + 9), yaw)
		if length > 21:
			var mango := _draw(meshes["MithiManga"], Vector3(curb, .04, end - 5), yaw)
			mango.scale = Vector3.ONE * 1.46
			# The canopy is below the chase view beyond the adjacent lot.
			mango.visibility_range_end = 38.0
		if side > 0:
			var car: String = CARS[lot.index % CARS.size()]
			var turn := 0.0 if car.begins_with("MithiTricycle") else PI * .5
			_draw(meshes[car], Vector3(edge + 2, 0, start + 6), turn + PI * (lot.index % 2))
			if length > 17:
				_draw(meshes["Wires"], Vector3(curb - .25, 0, start + 8.5), PI * .5)
				var stall := "MithiPalengkesea" if lot.index % 2 else "MithiPalengkescarlet"
				_draw(meshes[stall], Vector3(curb - .65, 0, start + 13), yaw)
	return prior == null or _cross_street(lot, prior, gap, meshes)


func _row(lot: Plan.Lot, meshes: Dictionary, side: int, edge: float,
		start: float, end: float, near_row: bool) -> void:
	var choices: Array = FRONTAGES[lot.stage]
	var yaw := -side * PI * .5
	var rotation := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO)
	var cursor := start
	var previous := ""
	for i in 12:
		var name_index := _rng.randi_range(0, choices.size() - 1)
		var design: String = choices[name_index]
		# Reuse the original upper storeys on taller blocks along the course.
		var beat := (lot.index + i + int(side > 0) + int(near_row)) % 5
		var raised := beat == 0 or beat == 2 or (beat == 4 and lot.size.y > 14)
		if raised:
			var at := _rng.randi_range(0, SKYLINE.size() - 1)
			design = SKYLINE[at]
			if design == previous:
				design = SKYLINE[(at + 1) % SKYLINE.size()]
		elif design == previous:
			design = choices[(name_index + 1) % choices.size()]
		var house: Mesh = meshes["Mithi" + design]
		var bounds: AABB = rotation * house.get_aabb()
		var remaining := end - cursor
		if remaining < 4.25:
			break
		if bounds.size.z > remaining * 1.16:
			design = "Pilar" if previous != "Pilar" else "Habi"
			raised = false
			house = meshes["Mithi" + design]
			bounds = rotation * house.get_aabb()
		# Fit the final plot within the lot so recycled addresses never overlap.
		var width := minf(remaining, bounds.size.z)
		if remaining - width < 4.25:
			width = minf(remaining, width * 1.22)
		var stretch := width / bounds.size.z
		var x := edge + side * _rng.randf_range(.04, .48)
		# Leave clearance between the curb and the projecting lower gallery.
		if raised:
			x += side * .94
		x -= bounds.position.x if side > 0 else bounds.end.x
		var point := Vector3(x, .04, cursor - bounds.position.z * stretch)
		if raised:
			var size: Vector3 = UPPER[design]
			var rise := clampf(lot.size.y - size.z + _rng.randf_range(-1.6, 2.3), 5.5, 14.5)
			var floors := clampi(roundi(rise / 3.12), 2, 4)
			var base := _draw(meshes["Storeys" + str(floors)], point, yaw, near_row)
			base.scale = Vector3(stretch * size.x / 6.0, rise / (3.12 * floors), size.y / 8.0)
			point.y += rise
		_draw(house, point, yaw, near_row).scale.x = stretch
		cursor += width + .04
		previous = design


func _cross_street(lot: Plan.Lot, prior: Plan.Lot, gap: float, meshes: Dictionary) -> bool:
	var ceiling := minf(prior.size.y, lot.size.y - (Plan.Timing.fall_depth if prior.precision else 0.0))
	var center := (prior.x + lot.x) * .5
	var start := lot.size.z * .5
	var key: String = CROSSINGS[lot.index % CROSSINGS.size()]
	var mesh: Mesh = meshes[key]
	var bounds := mesh.get_aabb()
	# Shorten the rear of the plot, preserving the street-facing elevation.
	var depth := minf(bounds.size.z, gap - (4.2 if gap > 12 else 1.6))
	if bounds.end.y >= ceiling - .5 or depth <= 0:
		return false
	var stretch := depth / bounds.size.z
	var z := start + 1.12 - bounds.position.z * stretch
	frontage = _draw(mesh, Vector3(center, 0, z), 0)
	frontage.scale = Vector3(1.18, 1, stretch)
	if gap > 12:
		var street := (start + 1.12 + depth + start + gap) * .5
		_draw(meshes["MithiJeepneyscarlet"], Vector3(center, 0, street), 0)
	return true


func _draw(mesh: Mesh, point: Vector3, angle: float, shadows := true) -> MeshInstance3D:
	var view := _art[_count]
	_count += 1
	view.mesh = mesh
	var finish := mesh.surface_get_material(0) as StandardMaterial3D
	view.material_override = null if finish and finish.albedo_texture else _paint
	view.transform = Transform3D(Basis(Vector3.UP, angle), point)
	view.lod_bias = .48 if shadows else .28
	view.visibility_range_end = 75 if shadows else 100
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.show()
	return view
