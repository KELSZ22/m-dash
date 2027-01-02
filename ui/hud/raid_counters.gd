## Numbers stay aligned to the right edge as the wallet and distance grow.
extends Control

const INK := Color("10141f")
const PAPER := Color("fffaf4")
const GOLD := Color("ffd24d")
const VIOLET := Color("ce72ff")
var _font := FontVariation.new()
var _distance := "0 m"
var _balance := "0"
var _energy := ""
var _unsaved := false


func _ready() -> void:
	_font.base_font = get_theme_default_font()
	_font.variation_transform = Transform2D(Vector2(.82, .18), Vector2(0, 1), Vector2.ZERO)
	_font.variation_embolden = 1.1


static func grouped(amount: int) -> String:
	var digits := str(amount)
	for i in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, ",")
	return digits


func set_distance(metres: int) -> void:
	_distance = grouped(metres) + " m"
	queue_redraw()


func set_balance(coins: int, unsaved := false) -> void:
	_balance = grouped(coins)
	_unsaved = unsaved
	queue_redraw()


func set_energy(value: int, maximum: int) -> void:
	_energy = "%d/%d" % [value, maximum]
	queue_redraw()


func _draw() -> void:
	_tab(16, 60, 209, _distance, 38)
	var x := _tab(85, 49, 144, _balance, 31, true)
	_coin(Vector2(x, 109))
	x = _tab(143, 49, 144, _energy, 29, true)
	_bolt(Vector2(x, 167))
	if _unsaved:
		_text("Unsaved", Vector2(size.x - 122, 219), 22, GOLD)


func _tab(top: float, height: float, width: float, caption: String, pixels: int, icon := false) -> float:
	var length := _font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var indent := height * .5
	var start := size.x - maxf(width, length + indent + (68 if icon else 44))
	var mid := top + indent
	var edge := start + indent
	var points := PackedVector2Array([Vector2(start, mid), Vector2(edge, top),
		Vector2(size.x, top), Vector2(size.x, top + height), Vector2(edge, top + height)])
	draw_polygon(points, PackedColorArray([Color("273144e6"), Color("354054ea"),
		Color("19202cd9"), Color("101520de"), Color("131b29e3")]))
	draw_line(points[1], points[2], Color("ffffff50"), 1.4, true)
	draw_line(points[3], points[4], Color("0509139e"), 2, true)
	var right := size.x - 22
	_text(caption, Vector2(right - length, mid + pixels * .36), pixels, PAPER)
	return right - length - 26


func _text(caption: String, at: Vector2, pixels: int, color: Color) -> void:
	draw_string_outline(_font, at + Vector2(0, 2), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 4, INK)
	draw_string(_font, at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)


func _coin(at: Vector2) -> void:
	draw_circle(at + Vector2(0, 2), 18, INK, true, -1, true)
	draw_circle(at + Vector2(0, 1), 16.8, Color("b25c10"), true, -1, true)
	draw_circle(at, 16, GOLD, true, -1, true)
	draw_circle(at, 12.5, Color("d57c0c"), true, -1, true)
	draw_circle(at + Vector2(0, 1), 11.5, Color("efa51c"), true, -1, true)
	draw_arc(at, 14.6, -2.95, -1.1, 20, Color("fff7b1"), 2.3, true)
	var star := PackedVector2Array()
	for i in 10:
		star.append(at + Vector2.UP.rotated(i * TAU / 10) * (9 if i % 2 == 0 else 4.9))
	draw_colored_polygon(star, Color("fff3a0"))


func _bolt(at: Vector2) -> void:
	var shape := PackedVector2Array([Vector2(0, -16), Vector2(13, -16),
		Vector2(3, -4), Vector2(14, -4), Vector2(-9, 18), Vector2(-4, 2), Vector2(-14, 2)])
	for i in shape.size():
		shape[i] += at
	draw_colored_polygon(shape, VIOLET)
	draw_colored_polygon(PackedVector2Array([shape[5], shape[3], shape[4]]), Color("a140ed"))
	shape.append(shape[0])
	draw_polyline(shape, Color("481470"), 2, true)
	draw_line(at + Vector2(1, -14), at + Vector2(-9, 0), Color("f9c6ff"), 2.2, true)
