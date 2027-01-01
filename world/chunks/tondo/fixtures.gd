## Alternate visual shells for Raid's existing solids. These have no physics.
extends RefCounted

const Blocks = preload("blocks.gd")
const Chunk = preload("../chunk.gd")
const INK := "323347"
const CREAM := "ebd1a5"
var _parts := Blocks.new()
var _variants: Array[MultiMesh] = []
var _annexes: Array[MultiMesh] = []


func _init() -> void:
	_door("be5b3d")
	_variants.append(_parts.bake())
	_vent_stack()
	_variants.append(_parts.bake())
	_condenser("e1af56")
	_variants.append(_parts.bake())
	_skylight()
	_variants.append(_parts.bake())
	for color: String in ["376b78", "605582"]:
		_shutter(color)
		_variants.append(_parts.bake())
	for side: int in [-1, 1]:
		for center in [false, true]:
			_annex(side, center)
			_annexes.append(_parts.bake())


func _annex(side: int, center: bool) -> void:
	# An upper storey supports the shutter. The room sits beyond the outside
	# lane and the eaves over the free lane clear a full jump.
	var x := side * 4.5
	var edge := -1.09 if center else 1.41
	var width := 5.37 - edge
	var mid := side * (edge + width * .5)
	_parts.add(Vector3(x, 1.6, 0), Vector3(1.5, 4.8, 2.44), "b96244")
	_parts.add(Vector3(x, 2.47, 1.23), Vector3(1.18, 1.35, .08), INK)
	_parts.add(Vector3(x, 2.47, 1.28), Vector3(.07, 1.35, .05), CREAM)
	_parts.add(Vector3(x, 1.75, 1.28), Vector3(1.39, .1, .22), CREAM)
	_parts.add(Vector3(mid, 4.1, 0), Vector3(width, .2, 2.58), CREAM)
	_parts.add(Vector3(mid, 4.26, 0), Vector3(width + .24, .14, 2.8), "9e4534")
	for rib in 13:
		_parts.add(Vector3(side * (edge + width * rib / 12), 4.34, 0), Vector3(.05, .05, 2.79), "733b37")


func install(chunk: Chunk) -> void:
	for coin in chunk.coins:
		# populate() shows each disc again. Preserve Area3D pickup and HUD scoring.
		coin.get_node("Disc").layers = 0
	for i in chunk.hazards.size():
		var body := chunk.hazards[i]
		body.get_node(["Wall", "Hurdle", "Beam"][i / 2]).hide()
		var shell := MultiMeshInstance3D.new()
		shell.name = "Utility"
		body.add_child(shell)
	for i in [4, 5]:
		var carrier := MultiMeshInstance3D.new()
		carrier.name = "Carrier"
		chunk.hazards[i].add_child(carrier)


func dress(chunk: Chunk, variant: int) -> void:
	for i in chunk.hazards.size():
		var body := chunk.hazards[i]
		body.get_node("Utility").multimesh = _variants[i ^ (variant & 1)]
		if i >= 4:
			var carrier := body.get_node("Carrier") as MultiMeshInstance3D
			carrier.position.x = -body.position.x
			var side := signi(roundi(body.position.x))
			var center := side == 0
			if center:
				var other := chunk.hazards[9 - i]
				side = -signi(roundi(other.position.x)) if other.visible else (1 if variant & 1 else -1)
			carrier.multimesh = _annexes[(2 if side > 0 else 0) + int(center)]


func _door(paint: String) -> void:
	# Full-height stair enclosure. The coping reaches the original 3 m top.
	_parts.add(Vector3(0, 1.45, -.045), Vector3(2.04, 2.90, .91), paint)
	_parts.add(Vector3(0, 2.91, 0), Vector3(2.1, .18, 1), CREAM)
	_parts.add(Vector3(-.19, 1.13, .429), Vector3(1.27, 2.26, .055), INK)
	_parts.add(Vector3(-.19, 1.09, .469), Vector3(1.12, 2.18, .029), "386375")
	for i in 5:
		_parts.add(Vector3(-.19, 1.49 + i * .113, .49), Vector3(.89, .064, .02), INK)
	_parts.add(Vector3(.23, 1, .49), Vector3(.12, .07, .02), CREAM)
	_parts.add(Vector3(.74, 1.43, .45), Vector3(.08, 2.86, .08), "713e37")


func _vent_stack() -> void:
	_parts.add(Vector3(0, 1.44, -.04), Vector3(2.03, 2.88, .92), "a04c36")
	_parts.add(Vector3(0, 2.9, 0), Vector3(2.1, .2, 1), INK)
	for y: float in [.8, 2.1]:
		_parts.add(Vector3(0, y, .43), Vector3(1.62, 1, .06), INK)
		for i in 4:
			_parts.add(Vector3(0, y - .3 + .2 * i, .478), Vector3(1.52, .1, .044), "a8836a")


func _skylight() -> void:
	_parts.add(Vector3(0, .32, 0), Vector3(2.08, .64, .78), "bd7149")
	_parts.add(Vector3(0, .68, 0), Vector3(2.1, .14, .8), CREAM)
	_parts.add(Vector3(0, .78, 0), Vector3(2, .1, .74), "426f81")
	for x: float in [-.91, -.31, .31, .91]:
		_parts.add(Vector3(x, .79, 0), Vector3(.075, .12, .8), INK)
	for i in 7:
		_parts.add(Vector3(-.81 + i * .27, .37, .394), Vector3(.18, .23, .012), "744333")


func _condenser(paint: String) -> void:
	_parts.add(Vector3(0, .41, -.035), Vector3(2.02, .8, .73), paint)
	_parts.add(Vector3(0, .795, 0), Vector3(2.1, .11, .8), CREAM)
	_parts.add(Vector3(-.2, .417, .342), Vector3(1.44, .51, .05), INK)
	for i in 5:
		_parts.add(Vector3(-.2, .21 + .1 * i, .38), Vector3(1.45, .032, .04), "8e8a83")
	_parts.add(Vector3(.76, .43, .36), Vector3(.28, .25, .06), CREAM)


func _shutter(paint: String) -> void:
	_parts.add(Vector3(0, 3.63, 0), Vector3(2.1, .76, 1), "b96244")
	_parts.add(Vector3(0, 3.64, .51), Vector3(1.68, .38, .06), INK)
	# Hanging roller shutter. Keep the entire 1.05 m opening unobstructed.
	_parts.add(Vector3(0, 2.15, -.04), Vector3(2.06, 2.2, .92), paint)
	_parts.add(Vector3(0, 3.09, 0), Vector3(2.1, .32, 1), INK)
	for i in 8:
		_parts.add(Vector3(0, 1.37 + i * .2, .438), Vector3(2.06, .046, .05), "293948")
	_parts.add(Vector3(0, 1.13, 0), Vector3(2.1, .16, 1), CREAM)
