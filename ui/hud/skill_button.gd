extends Button

const KEYS := ["E", "F", "Q"]
const INK := Color("0f1724d9")
var _ability: ParkourAbility
var _active := false
var _tenths := 0


func _ready() -> void:
	var clear := StyleBoxEmpty.new()
	for state in ["normal", "pressed", "hover", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, clear)


func update_skill(ability: ParkourAbility, available: bool, active: bool, seconds: float) -> void:
	var tenths := ceili(seconds * 10)
	if ability == _ability and disabled == (not available) and active == _active and tenths == _tenths:
		return
	mouse_filter = MOUSE_FILTER_STOP if ability else MOUSE_FILTER_IGNORE
	disabled = not available
	_active = active
	_tenths = tenths
	if ability != _ability:
		_ability = ability
		tooltip_text = ""
		if ability:
			tooltip_text = "%s · %d energy" % [ability.display_name, ability.energy_cost]
			if ability.airborne_only:
				tooltip_text += " · Jump first"
	queue_redraw()


func _draw() -> void:
	if not _ability:
		return
	var center := size * .5
	var tint := _ability.tint.lightened(.24)
	if disabled and not _active:
		tint = tint.lerp(Color("b4becd"), .65)
	draw_circle(center, 41, INK, true, -1, true)
	draw_circle(center, 39, tint if _active else Color("ffffff90"), false, 2.5, true)
	if _tenths > 0:
		_caption("%.1f" % (_tenths * .1), center, 28, tint if _active else Color.WHITE)
	elif _ability.icon:
		draw_texture_rect(_ability.icon, Rect2(center - Vector2(24, 24), Vector2(48, 48)), false)
	else:
		draw_set_transform(center)
		_glyph(_ability.id, tint)
		draw_set_transform(Vector2.ZERO)
	var badge := center + Vector2(-31, 29)
	draw_circle(badge, 15, INK, true, -1, true)
	if OS.has_feature("mobile"):
		_caption(str(_ability.energy_cost), badge, 17, Color("dfadff"))
	else:
		_caption(KEYS[get_index()], badge, 18, Color.WHITE)


func _caption(content: String, at: Vector2, pixels: int, color: Color) -> void:
	var font := get_theme_default_font()
	var width := font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	draw_string(font, at + Vector2(-width * .5, pixels * .35), content, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)


func _glyph(id: StringName, tint: Color) -> void:
	match id:
		&"phantom_dash", &"air_boost":
			if id == &"air_boost":
				draw_set_transform(size * .5, -PI * .5)
			for x in [-14, 4]:
				draw_polyline(PackedVector2Array([Vector2(x, -17), Vector2(x + 13, 0),
					Vector2(x, 17)]), tint, 8, true)
		&"flow_shield":
			draw_colored_polygon(PackedVector2Array([Vector2(0, -22), Vector2(20, -15),
				Vector2(16, 8), Vector2(0, 23), Vector2(-16, 8), Vector2(-20, -15)]), tint)
			draw_colored_polygon(PackedVector2Array([Vector2(0, -15), Vector2(13, -10),
				Vector2(10, 6), Vector2(0, 15)]), INK)
		&"air_spin", &"front_flip":
			if id == &"air_spin":
				draw_set_transform(size * .5, -.3, Vector2(1.25, .72))
			draw_arc(Vector2.ZERO, 17, 0, 5.15, 32, tint, 6, true)
			draw_colored_polygon(PackedVector2Array([Vector2(2, -26), Vector2(20, -12), Vector2(1, -7)]), tint)
		&"time_shift":
			draw_circle(Vector2.ZERO, 20, tint, false, 5, true)
			draw_polyline(PackedVector2Array([Vector2(0, -13), Vector2.ZERO, Vector2(10, 6)]), tint, 4, true)
		&"combo_surge":
			_caption("×2", Vector2.ZERO, 30, tint)
