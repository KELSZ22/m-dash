## Debug launch: -- --difficulty-debug --difficulty-at=5000
extends Label

const Player = preload("res://features/player/runner.gd")
const Director = preload("difficulty_director.gd")
var director: Director
var player: Player
var _delay := 0.0


func _ready() -> void:
	position = Vector2(18, 240)
	add_theme_font_size_override("font_size", 21)
	add_theme_constant_override("outline_size", 5)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	_delay -= delta
	if _delay > 0:
		return
	_delay = .2
	var d := director
	var pattern := d.config.patterns[d.tier]
	text = "%.0f m    %s    ×%.2f\nBase %.1f    Target %.1f    Actual %.1f m/s\nTarget %.2f obstacles/row    React %.2f s\nPlanned gap ≥ %.1f m    OK %d    Rejected %d" % [
		d.distance, d.config.TIERS[d.tier], d.speed / d.movement.speed, d.movement.speed,
		d.target, -player.get_real_velocity().z, pattern.x * (1 + pattern.z), d.config.reaction_seconds[d.tier],
		d.min_spacing, d.accepted, d.rejected]
