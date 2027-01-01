## Elevated residential neighborhood for the live Raid session.
## Street batches stay unscaled when Raid trims a deck for a transition.
extends Node

const Raid = preload("res://modes/raid/raid_run.gd")
const Buildings = preload("buildings.gd")
const Chunk = preload("res://world/chunks/chunk.gd")
const WALLS := ["e4b36c", "71ada4", "d68167", "ecd4ac", "8baec1", "e0a28e", "97b496"]
const SHADES := ["b2533b", "357c82", "425375", "658859"]
const METAL := ["ae4936", "39797c", "667c50", "975034"]
const INK := "343552"
const GLASS := "405566"
const TRIM := "f3dfba"
const ASPHALT := "4a4e56"
const WALK := "8b8478"
const SHOP := ["PAN DE SAL", "TINDAHAN\nNI LUZ", "SIKAD\nBISIKLETA"]
const STREET := Buildings.STREET
const ROOFS := [-0.45, -3.6, 0.85, -5.4, 1.25, -2.3, 0.15, -4.5, 2.1]
const SETBACKS := [8.4, 11.2, 9.1, 8.2, 10.5, 8.6, 12.0, 9.3]
const Blocks = preload("blocks.gd")
const Fixtures = preload("fixtures.gd")
const VARIATIONS := 17
var _parts := Blocks.new()
var _buildings := Buildings.new()
var _fixtures := Fixtures.new()
var _streets: Array[MultiMesh] = []
var _terraces: Array[MultiMesh] = []
var _signs: Array[Vector3] = []
var _tanks: Array[MultiMesh] = []
var _drum := CylinderMesh.new()
var _seed: int


func _ready() -> void:
	var game := get_parent() as Raid
	# The session populates Course and the opening camera adds its lead-in first.
	game.ready.connect(_build, CONNECT_ONE_SHOT)


func _build() -> void:
	var game := get_parent() as Raid
	_seed = game.course.course_seed
	_skyline(game)
	_drum.radial_segments = 12
	_drum.rings = 1
	for id in VARIATIONS:
		_street(id)
		_streets.append(_parts.bake())
		_tanks.append(_water_tanks(id))
		_terrace(id)
		_terraces.append(_parts.bake())
	for i in game.course.chunks.size():
		var chunk := game.course.chunks[i]
		_fixtures.install(chunk)
		_court(chunk.ramp)
		_install(chunk, i)
	game.course.chunk_recycled.connect(_dress)
	var start := game.get_node("StartRoof") as Chunk
	if not start.is_queued_for_deletion():
		_install(start, -1)
		var index := -2
		for child in start.get_children():
			if child is Chunk:
				_install(child, index)
				index -= 1


func _install(chunk: Chunk, index: int) -> void:
	if not chunk.row:
		# Opening roofs are instantiated directly by the opening camera.
		chunk.roofs.append(chunk.get_node("Deck"))
		chunk.fit_building(get_parent().course.profile, _seed, index)
	_buildings.install(chunk)
	var street := MultiMeshInstance3D.new()
	street.name = "Neighborhood"
	street.visibility_range_end = 108.0
	chunk.add_child(street)
	var tanks := MultiMeshInstance3D.new()
	tanks.name = "Tanks"
	tanks.visibility_range_end = 78
	chunk.add_child(tanks)
	var sign := Label3D.new()
	sign.name = "Shop"
	sign.font_size = 64
	sign.line_spacing = -14
	sign.outline_size = 0
	sign.modulate = Color("843f34")
	sign.visibility_range_end = 48.0
	chunk.add_child(sign)
	# Never squeeze side structures with the launch or landing deck.
	var terrace := MultiMeshInstance3D.new()
	terrace.name = "Terrace"
	terrace.visibility_range_end = 82.0
	chunk.add_child(terrace)
	chunk.footprint_changed.connect(func(length: float) -> void:
		terrace.visible = is_equal_approx(length, Chunk.Profile.LENGTH)
	)
	_dress(chunk, index)


func _dress(chunk: Chunk, index: int) -> void:
	# Independent of gameplay RNG, position rebasing and the pool slot.
	var key := hash(Vector2i(_seed, index))
	_buildings.dress(chunk)
	var street := posmod(key, VARIATIONS)
	chunk.get_node("Neighborhood").multimesh = _streets[street]
	var sign := chunk.get_node("Shop") as Label3D
	sign.position = _signs[street]
	var shop := posmod(key >> 8, SHOP.size())
	sign.text = SHOP[shop]
	sign.pixel_size = .0058
	chunk.get_node("Tanks").multimesh = _tanks[street]
	var layout := posmod(key >> 12, VARIATIONS)
	chunk.get_node("Terrace").multimesh = _terraces[layout]
	if chunk.row:
		_fixtures.dress(chunk, key)


func _skyline(game: Raid) -> void:
	# Distant houses follow translation only, so pooled chunks stay cheap.
	var horizon := RemoteTransform3D.new()
	horizon.update_rotation = false
	horizon.update_scale = false
	game.runner.add_child(horizon)
	# The only camera-relative geometry is beyond the detailed streets.
	# Keep the near balconies anchored to their own foundations.
	for i in range(-3, 4):
		var x := 9.8 * i
		var top := 9.5 + posmod(3 * i + 5, 8)
		var z := -110.0 - posmod(i, 3) * 4.0
		_distant_house(1, x, z, top, i + 12, false)
		for floor_index in 5:
			_parts.add(Vector3(x, top - 1.5 - 2.8 * floor_index, z + 5), Vector3(7.3, 1.18, .22), GLASS)
	# Farther houses keep overlapping silhouettes. Leave the running line open.
	for side: int in [-1, 1]:
		for i in range(0, 8):
			var top := 5.0 + float((i * i * 5 + 4) % 14)
			var z := -96.0 - 6.5 * (i % 3)
			_distant_house(side, side * (13.2 + 11.0 * i), z, top, i + 20, i < 3)
	for i in range(-6, 7):
		if absi(i) < 1:
			continue
		var top := 2.5 + float((i * i * 7) % 12)
		_distant_house(1 if i > 0 else -1, 14.0 * i, 74.0 + 5.0 * (i % 2), top, i + 31, false)
	var skyline := _parts.place(game, "Horizon", 0.0)
	skyline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	horizon.remote_path = horizon.get_path_to(skyline)


func _distant_house(side: int, x: float, z: float, top: float, id: int, detailed: bool) -> void:
	var paint: String = WALLS[posmod(id, WALLS.size())]
	var accent: String = SHADES[posmod(id, SHADES.size())]
	var depth := 7.4 + .6 * (id % 3)
	var width := 8.6 + .5 * (id % 4)
	_mass(Vector3(x, top, z), Vector3(depth, top - STREET, width), paint, not detailed)
	_roof_cap(x, top, z, depth + .3, width + .2, paint, id)
	var floors := 3 if detailed else 2
	for floor_index in floors:
		var y := top - 1.7 - floor_index * 3.0
		if y < STREET + 2.2:
			break
		_parts.add(Vector3(x - side * (depth * .5 + .06), y, z), Vector3(.1, 1.15, width - 1.6), GLASS)
	if detailed:
		_parts.add(Vector3(x - side * (depth * .5 + .45), top - 3.3, z), Vector3(.9, .14, width - 2.2), TRIM)
		if id % 2 == 0:
			_parts.add(Vector3(x + side * 1.4, top + 1.15, z - 1.2), Vector3(2.6, 2.1, 2.5), paint)
			_parts.add(Vector3(x + side * 1.4, top + 2.28, z - 1.2), Vector3(3.0, .16, 2.8), accent)
		if id % 3 == 0:
			_parts.add(Vector3(x - side * 1.6, top + 1.5, z + 1.4), Vector3(.1, 2.6, .1), INK)
	elif id % 3 == 1:
		_parts.add(Vector3(x, top + 1.6, z), Vector3(3.8, 3.0, 3.6), accent)


func _tank_base(id: int) -> float:
	return 1.1 if id % 4 in [1, 2] else .64


func _water_tanks(index: int) -> MultiMesh:
	if not _drum.material:
		_drum.material = _streets[0].mesh.material
	for side: int in [-1, 1]:
		var key := 3 * index + (5 if side > 0 else 0)
		var top := _roof_top(key)
		if top < -2.0:
			continue
		var x := side * (float(SETBACKS[key % SETBACKS.size()]) + 1.35)
		var bottom := top + _tank_base(key)
		var z := 7.2
		_parts.add(Vector3(x, bottom + .82, z), Vector3(1.53, .82, 1.53), "8797a0")
		for ring in 4:
			_parts.add(Vector3(x, bottom + .08 + .51 * ring, z), Vector3(1.63, .036, 1.63), "46576a")
		_parts.add(Vector3(x, bottom + 1.68, z), Vector3(.65, .04, .65), "c9bfad")
	var batch := _parts.bake()
	batch.mesh = _drum
	return batch


func _street(index: int) -> void:
	# Ground plane and the alleys that make the drop to street readable.
	_parts.add(Vector3(0, STREET - .08, 0), Vector3(78, .16, 20.2), ASPHALT)
	for side: int in [-1, 1]:
		_parts.add(Vector3(side * 14.4, STREET + .04, 0), Vector3(3.6, .08, 20.1), WALK)
		# Open alley beside the playable roof so the drop to street stays readable.
		_parts.add(Vector3(side * 6.15, STREET + .03, 0), Vector3(3.5, .07, 20.1), "6d675e")
		_parts.add(Vector3(side * 6.15, STREET + .05, 0), Vector3(2.3, .05, 19.6), ASPHALT)
		var key := posmod(3 * index + (5 if side > 0 else 0), 72)
		var cursor := 10.0
		for bay in 3:
			var id := key + bay
			var face: float = SETBACKS[id % SETBACKS.size()]
			var top := _roof_top(id)
			var gap := .85 + .22 * ((id + bay) % 3)
			var width := 5.2 + .28 * ((id * 7) % 4) if bay < 2 else cursor + 10.0 - gap
			var z := cursor - width * .5
			cursor -= width + gap
			_house(side, face, z, top, id, width)
			if bay == 0 and top >= -2:
				_parts.add(Vector3(side * (face + 1.35), top + _tank_base(key) * .5, 7.2), Vector3(1.65, _tank_base(key), 1.65), INK)
			if bay == 1 and posmod(index, 2) == (0 if side < 0 else 1):
				_sign(side, face, z + width * .5)
			# Street life sits in the alley gaps, below the parapet line.
			if bay != 1:
				_vehicle(side, index + bay, id, z - width * .5 - gap * .45)
		_pole(side, 8.2 - 6.4 * (key % 3))
		# Lower residential roofs sit one storey down, visible over parapets.
		if key % 3 != 1:
			var low := -5.4 - .4 * (key % 3)
			var lz := -2.2 + 2.4 * (key % 4)
			_house(side, 12.8 + .4 * (key % 2), lz, low, key + 11, 5.4)
		# Second row: taller blocks and comparable rooftops beyond the alley.
		for bay in 2:
			var upper := 5.4 + (key + bay * 3) % 8
			var z := 4.95 - bay * 9.9
			var x := side * (21.6 + .8 * ((key + bay) % 3))
			var paint: String = WALLS[(key + bay) % WALLS.size()]
			_mass(Vector3(x, upper, z), Vector3(8.2, upper - STREET, 9.4), paint, false)
			_roof_cap(x, upper, z, 8.4, 9.6, paint, key + bay)
			for floor_index in 7:
				var fy := upper - 1.8 - 3.05 * floor_index
				for end: int in [-1, 1]:
					_parts.add(Vector3(x, fy, z + end * 4.71), Vector3(6.7, 1.48, .13), GLASS)
					_parts.add(Vector3(x, fy - .84, z + end * 4.8), Vector3(7.1, .16, .31), TRIM)
					for pier: int in [-1, 1]:
						_parts.add(Vector3(x + pier * 1.18, fy, z + end * 4.79), Vector3(.16, 1.48, .1), paint)
				_parts.add(Vector3(x - side * 4.15, upper - 1.8 - 3.05 * floor_index, z),
					Vector3(.14, 1.25, 7.4), GLASS)
			if (key + bay) % 2 == 0:
				_parts.add(Vector3(x - side * 4.55, upper - 3.4, z), Vector3(.9, .16, 6.2), TRIM)
		# Third simplified row for cinematic depth.
		var far_top := 8.0 + (key % 9)
		var far_z := 1.4 - 4.0 * (key % 3)
		_mass(Vector3(side * 33.5, far_top, far_z), Vector3(10.5, far_top - STREET, 16.5),
			WALLS[(key + 3) % WALLS.size()], true)
		if key % 2 == 0:
			_parts.add(Vector3(side * 33.5, far_top + 2.1, far_z), Vector3(5.2, 4.0, 5.4),
				SHADES[key % SHADES.size()])


func _roof_top(id: int) -> float:
	return float(ROOFS[id % ROOFS.size()])


func _mass(center: Vector3, size: Vector3, paint: String, simple: bool) -> void:
	# center.y is the roof top. The mass always reaches the shared street.
	var top := center.y
	_parts.add(Vector3(center.x, (top + STREET) * .5, center.z), size, paint)
	if simple:
		return
	_parts.add(Vector3(center.x, top + .1, center.z),
		Vector3(size.x + .28, .2, size.z + .18), TRIM)


func _house(side: int, face: float, z: float, top: float, id: int, width: float) -> void:
	var x := side * face
	var paint: String = WALLS[id % WALLS.size()]
	var accent: String = SHADES[id % SHADES.size()]
	var depth := 6.0
	var height := top - STREET
	var mid := (top + STREET) * .5
	_parts.add(Vector3(x + side * 3, mid, z), Vector3(depth, height, width - .28), paint)
	_roof_cap(x + side * 3, top, z, depth + .38, width - .06, paint, id)
	# Front returns show through staggered setbacks, even when seen head-on.
	var floors := maxi(2, int((top - STREET) / 2.95))
	for floor_index in floors:
		var y := top - 1.55 - floor_index * 2.95
		if y < STREET + 2.4:
			break
		_parts.add(Vector3(x + side * 2.65, y, z + width * .5 - .12), Vector3(3.9, 1.38, .06), GLASS)
		_parts.add(Vector3(x + side * 2.65, y, z + width * .5 - .07), Vector3(.12, 1.38, .06), TRIM)
		_parts.add(Vector3(x + side * 2.65, y + .78, z + width * .5 - .13), Vector3(4.3, .17, .25), TRIM)
		for offset: float in [-1.32, 1.32]:
			_parts.add(Vector3(x - side * .045, y, z + offset), Vector3(.1, 1.64, 2.17), INK)
			_parts.add(Vector3(x - side * .11, y, z + offset), Vector3(.06, 1.42, 1.96), GLASS)
			_parts.add(Vector3(x - side * .15, y, z + offset), Vector3(.05, 1.44, .075), TRIM)
		if (floor_index + id) % 2 == 0:
			_parts.add(Vector3(x - side * .61, y - 1.12, z), Vector3(1.26, .2, minf(5.8, width - .4)), TRIM)
			_parts.add(Vector3(x - side * 1.15, y - .59, z), Vector3(.16, .88, minf(5.7, width - .5)), paint)
			_parts.add(Vector3(x - side * 1.15, y - .1, z), Vector3(.2, .1, minf(5.8, width - .4)), TRIM)
			_parts.add(Vector3(x - side * .68, y + 1.12, z), Vector3(1.53, .15, minf(5.85, width - .35)), accent, side * .23)
			if floor_index == id % 3:
				if id % 4 == 0:
					_parts.add(Vector3(x - side * .93, y + .14, z), Vector3(.46, .67, 2.1), "5f824e")
					_parts.add(Vector3(x - side * .93, y + .6, z + .54), Vector3(.4, .53, .72), "8ba454")
				else:
					_parts.add(Vector3(x - side * .91, y + .72, z), Vector3(.05, .05, minf(5.4, width - .6)), INK)
					for cloth in 4:
						_parts.add(Vector3(x - side * .92, y + .37, z - 1.7 + cloth),
							Vector3(.06, .67, .72), WALLS[(id + cloth) % WALLS.size()])
		else:
			_parts.add(Vector3(x - side * .26, y + .95, z), Vector3(.6, .14, minf(5.4, width - .5)), accent, side * .24)
	if id % 3 == 0 and top > -1.0 and id % 4 == 0:
		_parts.add(Vector3(x + side * 3.9, top + 1.18, z - 1.06), Vector3(3.1, 2.2, 2.83), paint)
		_parts.add(Vector3(x + side * 3.9, top + 2.35, z - 1.06), Vector3(3.6, .2, 3.1), accent)
	if top > -2.0 and id % 2 == 0:
		_parts.add(Vector3(x + side * 1.8, top + 1.55, z + 1.6), Vector3(.08, 2.7, .08), INK)
		_parts.add(Vector3(x + side * 1.8, top + 2.85, z + 1.6), Vector3(.72, .06, .06), INK)
	if top > -2.0 and id % 4 == 1:
		_parts.add(Vector3(x - side * .2, top + .55, z + 1.4), Vector3(.08, .9, 2.6), INK)
		for cloth in 3:
			_parts.add(Vector3(x - side * .55, top + .28, z + .6 + cloth * .7),
				Vector3(.7, .55, .08), WALLS[(id + cloth) % WALLS.size()])
	# Street-level shop sits a full storey below the running plane.
	var shop_y := STREET + 2.15
	_parts.add(Vector3(x - side * .08, STREET + 1.35, z), Vector3(.18, 2.5, minf(4.6, width - .8)), INK)
	_parts.add(Vector3(x - side * .16, STREET + 1.28, z), Vector3(.08, 2.2, minf(4.2, width - 1.1)), "2c3d4c")
	for stripe in 9:
		_parts.add(Vector3(x - side * .78, shop_y, z - 2.6 + stripe * .65),
			Vector3(1.62, .14, .65), accent if stripe % 2 == 0 else TRIM, side * .31)
	_parts.add(Vector3(x - side * .42, STREET + .55, z + 1.6), Vector3(.7, .9, .7), "c4a15a")
	_parts.add(Vector3(x - side * .42, STREET + .42, z - 1.7), Vector3(.55, .64, .55), "6f8f4e")


func _roof_cap(x: float, top: float, z: float, depth: float, width: float, paint: String, id: int) -> void:
	var kind := id % 4
	var metal: String = METAL[posmod(id / 3, METAL.size())]
	if kind == 0:
		_parts.add(Vector3(x, top + .12, z), Vector3(depth, .24, width), TRIM)
		_parts.add(Vector3(x, top + .42, z), Vector3(depth - .35, .38, width - .28), paint)
	elif kind == 1 or kind == 2:
		# Ribbed gables rotate across the house, never along the running line.
		var half := depth * .25
		var pitch := .22 if kind == 1 else .34
		var high := half * tan(pitch)
		for step in 6:
			var height := high * (step + .5) / 3.0
			_parts.add(Vector3(x, top + height, z), Vector3(depth * (1 - (step + .8) / 6.0), high / 3.0, width - .18), paint)
		for side: int in [-1, 1]:
			var sheet := Vector3(x + side * half, top + high + .08, z)
			var length := (half * 2 + .32) / cos(pitch)
			_parts.add(sheet, Vector3(length, .13, width + .22), metal, -side * pitch)
			for rib in 12:
				var strip := sheet + Vector3(0, .084, (rib - 5.5) * width / 12)
				_parts.add(strip, Vector3(length, .045, .052), "794936" if metal == "ae4936" else INK, -side * pitch)
		_parts.add(Vector3(x, top + high * 2 + .14, z), Vector3(.22, .17, width + .32), metal)
	else:
		_parts.add(Vector3(x, top + .14, z), Vector3(depth + .22, .22, width), TRIM)
		_parts.add(Vector3(x + .4, top + .7, z - width * .18), Vector3(2.4, 1.15, 2.2), paint)
		_parts.add(Vector3(x + .4, top + 1.32, z - width * .18), Vector3(2.64, .16, 2.5), metal)
		_parts.add(Vector3(x + .4, top + .78, z - width * .18 + 1.11), Vector3(1.65, .5, .06), GLASS)


func _sign(side: int, face: float, end: float) -> void:
	var x := side * (face - 1.06)
	var y := STREET + 2.55
	_parts.add(Vector3(x, y, end - .13), Vector3(2.22, .95, .16), TRIM)
	_parts.add(Vector3(x, y + .54, end - .13), Vector3(2.3, .14, .24), "a24c37")
	_signs.append(Vector3(x, y, end - .035))


func _vehicle(side: int, index: int, key: int, z := 0.0) -> void:
	if is_zero_approx(z):
		z = -6.4 + 4.2 * ((index + key) % 4)
	var x := side * 6.35
	if (index + side) % 2 == 0:
		# Boxy jeepney silhouette, kept below the rooftops.
		var body: String = ["3f8f86", "c46b4a", "d8c27a", "4d6f9a"][posmod(key, 4)]
		_parts.add(Vector3(x, STREET + 1.05, z), Vector3(1.85, 1.35, 2.6), body)
		_parts.add(Vector3(x, STREET + 1.85, z), Vector3(1.7, .28, 2.4), TRIM)
		_parts.add(Vector3(x - side * .2, STREET + 1.15, z + .85), Vector3(1.55, .7, .7), GLASS)
		_parts.add(Vector3(x, STREET + .42, z + .8), Vector3(1.95, .42, .42), INK)
		_parts.add(Vector3(x, STREET + .42, z - .8), Vector3(1.95, .42, .42), INK)
	else:
		var cab: String = ["d7b24a", "3d7d74", "c45c48"][posmod(key, 3)]
		_parts.add(Vector3(x + side * .35, STREET + .78, z), Vector3(1.15, .85, 1.7), cab)
		_parts.add(Vector3(x - side * .85, STREET + .7, z), Vector3(1.05, .72, 1.35), TRIM)
		_parts.add(Vector3(x + side * .35, STREET + 1.28, z), Vector3(1.05, .18, 1.5), INK)
		_parts.add(Vector3(x, STREET + .32, z + .55), Vector3(2.3, .32, .32), INK)
		_parts.add(Vector3(x + side * .35, STREET + .32, z - .7), Vector3(.32, .32, .32), INK)


func _pole(side: int, z: float) -> void:
	var x := side * 6.9
	_parts.add(Vector3(x, -7.4, z), Vector3(.16, 20, .16), "5a5348")
	_parts.add(Vector3(x, 2.25, z), Vector3(1.6, .12, .12), "5a5348")
	for wire: int in [-1, 1]:
		var at := x + .52 * wire
		_parts.add(Vector3(at, 2.36, z), Vector3(.1, .24, .1), INK)
		# Short service loops return to the same pole's building.
		var end := 6.0 if z < 0 else -6.0
		var span := (end - z) / 8.0
		for i in 8:
			var a := 2.4 - (1.1 + .18 * wire) * sin(PI * i / 8.0)
			var b := 2.4 - (1.1 + .18 * wire) * sin(PI * (i + 1) / 8.0)
			_parts.add(Vector3(at, (a + b) * .5, z + span * (i + .5)),
				Vector3(.045, .045, Vector2(span, b - a).length() + .02), INK, 0, -atan((b - a) / span))
		_parts.add(Vector3(at, 2.38, end), Vector3(.12, .14, .12), INK)
	_parts.add(Vector3(x, -7.4, 6.0 if z < 0 else -6.0), Vector3(.16, 20, .16), "5a5348")
	_parts.add(Vector3(x, 2.25, 6.0 if z < 0 else -6.0), Vector3(1.6, .15, .16), "5a5348")


func _terrace(id: int) -> void:
	# Setbacks, short returns and roof additions vary the slab's outline.
	# These unplayable edges stay outside the movement and camera envelope.
	for side: int in [-1, 1]:
		var key := id + (5 if side > 0 else 0)
		var z := -4.1 + 1.35 * ((key * 3) % 7)
		var length := 5.5 + .74 * (key % 6)
		var width := .75 + (key % 4) * .15
		var paint: String = WALLS[key % WALLS.size()]
		var edge := side * (3.98 + width)
		_parts.add(Vector3(side * (4 + width * .5), STREET * .5, z), Vector3(width, -STREET, length), paint)
		for floor_index in 5:
			_parts.add(Vector3(side * (4.0 + width + .06), -1.85 - 3.05 * floor_index, z),
				Vector3(.08, 1.22, maxf(1.6, length - .7)), GLASS)
		_parts.add(Vector3(edge, .25, z), Vector3(.17, .56, length), paint)
		_parts.add(Vector3(edge, .56, z), Vector3(.21, .08, length), TRIM)
		_parts.add(Vector3(side * (4 + width * .5), .18, z + length * .5 - .1),
			Vector3(width, .4, .2), paint)
		# Small rooftop utility cabinets and planters use different setbacks.
		if key % 3 == 1:
			_parts.add(Vector3(side * 4.43, .9, z - 1), Vector3(.84, 1.82, 2.4), "788b8c")
			_parts.add(Vector3(side * 4.43, 1.85, z - 1), Vector3(1, .15, 2.55), "42586a")
		else:
			for i in 3:
				var x := side * (4.19 + .12 * (i % 2))
				_parts.add(Vector3(x, .22, z + i * .64), Vector3(.38, .46, .46), "a45139")
				for leaf in range(-1, 2):
					var height := .6 + .2 * i - .13 * absf(leaf)
					_parts.add(Vector3(x + .17 * leaf, .39 + height * .4, z + i * .64 + leaf * .12),
						Vector3(.15, height, .28), "577544" if leaf else "91ac51", -.67 * leaf)
		# Low corrugated lean-to on the other half of this roof.
		var shed_z := 7.5 if z < 0 else -7.5
		var metal: String = SHADES[key % SHADES.size()]
		_parts.add(Vector3(side * 4.55, -.17, shed_z), Vector3(1.16, .11, 4.4), metal, -side * .26)
		for rib in 13:
			_parts.add(Vector3(side * 4.55, -.1, shed_z + (rib - 6) * .34),
				Vector3(1.16, .055, .045), metal, -side * .26)


func _court(connection: Node3D) -> void:
	# Street court far below the gap. Follows the validated connection.
	_parts.add(Vector3(0, STREET + .06, -8), Vector3(22, .12, 15.4), ASPHALT)
	_parts.add(Vector3(0, STREET + .12, -8), Vector3(7.4, .08, 14.6), "6d675e")
	_parts.add(Vector3(0, STREET + .16, -8), Vector3(5.6, .06, 10.4), "548c86")
	for side: int in [-1, 1]:
		_parts.add(Vector3(side * 4.3, STREET + .2, -8), Vector3(.1, .04, 13.2), TRIM)
		_parts.add(Vector3(0, STREET + .2, -8 + side * 6.55), Vector3(8.6, .04, .1), TRIM)
		_parts.add(Vector3(0, STREET + .19, -8 + side * 5.0), Vector3(3.5, .02, 3.2), "c37356")

	_parts.add(Vector3(0, STREET + .2, -8), Vector3(8.6, .04, .1), TRIM)
	_parts.add(Vector3(2.4, STREET + 1.05, -7.4), Vector3(1.85, 1.35, 5.2), "3f8f86")
	_parts.add(Vector3(2.4, STREET + 1.85, -7.4), Vector3(1.7, .28, 4.9), TRIM)
	_parts.add(Vector3(2.4, STREET + .42, -5.7), Vector3(1.95, .42, .42), INK)
	_parts.add(Vector3(2.4, STREET + .42, -9.1), Vector3(1.95, .42, .42), INK)
	_parts.add(Vector3(-2.6, STREET + .78, -10.6), Vector3(1.15, .85, 1.7), "d7b24a")
	_parts.add(Vector3(-3.7, STREET + .7, -10.6), Vector3(1.05, .72, 1.35), TRIM)
	_parts.place(connection, "Court", 72.0)
