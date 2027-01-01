## A finite kit of inhabited buildings. Only the roof footprint is shared with
## physics. Rebuild neither windows nor floor heights when a roof is shortened.
extends RefCounted

const Chunk = preload("../chunk.gd")
const Blocks = preload("blocks.gd")
const PAINT := ["e5a54f", "449e99", "c96a4d", "7d9fb3", "f0c787", "8eb490"]
const METAL := ["a94336", "27757d", "416585", "b55439", "498778", "b46142"]
const PLASTER := ["edd7bf", "c7d8d6", "dfc9ae", "bfd0d5", "e7d6c2", "cdd0be"]
const GLASS := ["30465b", "476476", "375867", "294053"]
const TRIM := "ffe7c3"
const INK := "343444"
const STREET := -17.4
var _parts := Blocks.new()
var _facades: Dictionary[Vector2i, MultiMesh] = {}
var _surfaces: Array[ShaderMaterial] = []


func install(chunk: Chunk) -> void:
	var facade := MultiMeshInstance3D.new()
	facade.name = "House"
	chunk.add_child(facade)
	chunk.footprint_changed.connect(_fit.bind(chunk, facade))


func dress(chunk: Chunk) -> void:
	var house := chunk.get_node("House") as MultiMeshInstance3D
	for roof in chunk.roofs:
		var surface := roof.get_node("Surface") as MeshInstance3D
		if _surfaces.is_empty():
			for shade: String in PLASTER:
				var material := surface.mesh.material.duplicate() as ShaderMaterial
				material.set_shader_parameter("plaster", Color(shade))
				_surfaces.append(material)
		surface.material_override = _surfaces[chunk.footprint_index % _surfaces.size()]
	_fit(Chunk.Profile.LENGTH, chunk, house)


func _fit(footprint: float, chunk: Chunk, house: MultiMeshInstance3D) -> void:
	var floor_box := chunk.get_node("RoofBody/Floor") as CollisionShape3D
	var size := (floor_box.shape as BoxShape3D).size
	var id := chunk.footprint_index % PAINT.size()
	var key := Vector2i(chunk.footprint_index, roundi(size.z * 100))
	if not _facades.has(key):
		_build(id, size.x, size.z, footprint < Chunk.Profile.LENGTH)
		_facades[key] = _parts.bake()
	house.multimesh = _facades[key]
	house.position = chunk.get_node("RoofBody").position


func _build(id: int, width: float, depth: float, separated: bool) -> void:
	var paint: String = PAINT[id]
	var metal: String = METAL[id]
	var w := width * .5
	var d := depth * .5
	_parts.add(Vector3(0, (STREET - .6) * .5, 0), Vector3(width - .2, -STREET - .6, depth - .24), paint)
	_parts.add(Vector3(0, -.46, 0), Vector3(width + .02, .22, depth + .018), TRIM)
	for side: int in [-1, 1]:
		for storey in 5:
			var y := -1.89 - storey * 3.06
			var z := side * (d - .1)
			var shade: String = GLASS[(storey + id) % GLASS.size()]
			var bays := 2 + id % 2
			var span := (width - .8) / bays
			for bay in bays:
				var x := (bay - (bays - 1) * .5) * span
				_parts.add(Vector3(x, y, z), Vector3(span - .6, 1.55, .06), INK)
				_parts.add(Vector3(x, y, z + side * .04), Vector3(span - .81, 1.35, .04), shade)
				_parts.add(Vector3(x + .21, y, z + side * .07), Vector3(.09, 1.44, .04), TRIM)
				_parts.add(Vector3(x, y - .8, z + side * .04), Vector3(span - .43, .11, .12), TRIM)
			# The first storey is flush for the scripted hang and pull-up.
			if separated and storey > 0 and (id + storey) % 2 == 0:
				_parts.add(Vector3(0, y + 1, z + side * .38), Vector3(width - .5, .11, .93), metal, 0, side * .21)
			var wall := side * (w - .09)
			_parts.add(Vector3(wall, y - 1.25, 0), Vector3(.2, .19, depth - .15), TRIM)
			var count := maxi(2, int(depth / 3.2))
			var spacing := (depth - .6) / count
			for bay in count:
				var along := (bay - (count - 1) * .5) * spacing
				_parts.add(Vector3(wall, y, along), Vector3(.14, 1.48, spacing - .87), shade)
				_parts.add(Vector3(wall + side * .08, y, along), Vector3(.05, 1.52, .12), TRIM)
			if storey % 2 == id % 2:
				_parts.add(Vector3(wall + side * .39, y + .9, 0), Vector3(.9, .12, depth - 1), metal, side * .22)
		_parts.add(Vector3(side * (w - .4), STREET + 1.2, 0), Vector3(.66, 2.4, depth - .15), INK)
		_parts.add(Vector3(0, STREET + 1.18, side * (d - .11)), Vector3(width - 1.1, 2.36, .14), INK)
		_parts.add(Vector3(side * (w - .2), -8.76, d - .06), Vector3(.12, 16.5, .1), metal)
		# Broken parapets, never guide stripes. Leave a wide clear centre.
		var length := minf(depth - .5, 2.1 + (id + side + 2) % 4 * 1.3)
		var at := (d - length * .5 - .18) * side
		_parts.add(Vector3(side * (w - .14), .21, at), Vector3(.23, .44, length), paint)
		_parts.add(Vector3(side * (w - .14), .46, at), Vector3(.28, .08, length + .05), TRIM)
	# A service room, a ribbed metal roof or a planted terrace changes the
	# silhouette of each building without extending across either end.
	var wing := 1 if id % 2 else -1
	if separated:
		_garden(-wing * (w - .56), d - 1.65, metal)
	if id == 0 or id == 4:
		_laundry(wing * (w - .38), -.4, metal)
	elif id == 2:
		_garden(wing * (w - .5), .2, metal)
	elif width >= 9.5:
		var x := wing * (w - .64)
		var height := 1.8 if id == 1 else 2.42
		_parts.add(Vector3(x, height * .5, .4), Vector3(1.26, height, 3.35), paint)
		_parts.add(Vector3(x, height * .59, 2.09), Vector3(.83, .74, .07), INK)
		_parts.add(Vector3(x, height * .59, 2.14), Vector3(.07, .74, .04), TRIM)
		_parts.add(Vector3(x, height + .07, .4), Vector3(1.58, .16, 3.78), metal, -.13 * wing)
		for rib in 11:
			_parts.add(Vector3(x, height + .16, -1.3 + rib * .34), Vector3(1.58, .04, .045), TRIM, -.13 * wing)

		if id == 5:
			_parts.add(Vector3(x, height + 1.28, 0), Vector3(.06, 2.6, .06), INK)
			for arm in 3:
				_parts.add(Vector3(x, height + 2.21 + .15 * arm, 0), Vector3(1.44 - .28 * arm, .045, .05), INK)


func _garden(x: float, z: float, metal: String) -> void:
	for pot in 3:
		var at := Vector3(x, .0, z + .67 * pot)
		_parts.add(at + Vector3.UP * .22, Vector3(.54, .44, .56), "aa503a" if pot else metal)
		_parts.add(at + Vector3.UP * .43, Vector3(.6, .12, .62), "dc8253")
		for leaf in range(-2, 3):
			var h := (.94 if pot == 1 else .69) - .09 * absi(leaf)
			_parts.add(at + Vector3(leaf * .13, .43 + .4 * h, leaf * .07),
				Vector3(.16, h, .21), "478055" if leaf % 2 else "91b344", -.47 * leaf)


func _laundry(x: float, z: float, metal: String) -> void:
	for side: int in [-1, 1]:
		_parts.add(Vector3(x, 1, z + side * 1.95), Vector3(.09, 2, .09), metal)
	_parts.add(Vector3(x, 1.84, z), Vector3(.05, .05, 3.98), INK)
	for i in 5:
		var h := .64 + .21 * (i % 3)
		_parts.add(Vector3(x, 1.86 - h * .5, z - 1.5 + .73 * i), Vector3(.08, h, .54), PAINT[i], .08 * (i - 2))
