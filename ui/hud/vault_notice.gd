extends Control

const Controller = preload("res://features/parkour/parkour_controller.gd")
@export var controller: Controller
var _font := FontVariation.new()
var _pop: Tween
var _caption := ""


func _ready() -> void:
	hide()
	_font.base_font = get_theme_default_font()
	_font.variation_embolden = .8
	_font.variation_transform = Transform2D(Vector2.RIGHT, Vector2(-.2, 1), Vector2.ZERO)
	rotation = -.065
	controller.player.vault_completed.connect(_show_reward)
	controller.player.ramp_completed.connect(_show_ramp)


func _show_ramp(path: Controller.Player.RampMotion) -> void:
	var label := "PERFECT LAUNCH" if path.outcome == Controller.Player.RampMotion.Outcome.PERFECT else "RECOVERY"
	_show_reward("%s  +%d" % [label, path.reward()])


func _show_reward(caption := "") -> void:
	_caption = caption if caption else "PERFECT VAULT  +%d" % controller.speed_vault.style_points
	if _pop:
		_pop.kill()
	var power := controller.speed_vault.effect_intensity
	scale = Vector2.ONE * (1.0 - .28 * power)
	modulate.a = 1.0
	show()
	queue_redraw()
	_pop = create_tween()
	_pop.tween_property(self, "scale", Vector2.ONE, .13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_pop.tween_interval(.34)
	_pop.tween_property(self, "modulate:a", 0.0, .18)
	_pop.tween_callback(hide)


func _draw() -> void:
	var skill := controller.speed_vault
	var ink := Color("230e42")
	var cut := PackedVector2Array([Vector2(-226, -37), Vector2(232, -37),
		Vector2(209, 37), Vector2(-246, 37), Vector2(-192, 7), Vector2(-251, 13), Vector2(-205, -9)])
	draw_colored_polygon(cut, ink)
	draw_colored_polygon(PackedVector2Array([Vector2(-206, -30), Vector2(222, -30),
		Vector2(201, 30), Vector2(-225, 30), Vector2(-170, 4)]), Color("7224c9"))
	var flare := skill.tint
	flare.a = minf(1.0, skill.effect_intensity)
	for i in 3:
		var corner := Vector2(227 + i * 18, -30)
		draw_colored_polygon(PackedVector2Array([corner, corner + Vector2(12, 0),
			corner + Vector2(-17, 60), corner + Vector2(-29, 60)]), flare)
	var text := _caption
	var origin := Vector2(-_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 37).x * .5, 13)
	draw_string_outline(_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 37, 7, ink)
	draw_string(_font, origin, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 37, Color.WHITE)
