## Debug launch: -- --difficulty-debug --difficulty-at=5000
extends Label

const Player = preload("res://features/player/runner.gd")
const Catcher = preload("res://features/catcher/catcher.gd")
const Camera = preload("res://features/camera/follow_camera.gd")
const Director = preload("difficulty_director.gd")
var director: Director
var player: Player
var _delay := 0.0
var _style := 0
var _award := 0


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
	var raid := player.get_parent()
	var npc := raid.get_node("Catcher") as Catcher
	var camera := raid.get_node("FollowCamera") as Camera
	var course := player.approach
	var transition_state := "clear"
	if course:
		transition_state = "Dash + Jump  destination %s" % course.available()
	if player.transition:
		transition_state = "%s  %.2f  destination %s" % [player.transition.clip(), player.transition.progress, player.transition.ramp.available()]
	text += "\nPlayer %s  lane %d\nCatcher %s  lane %d\nBuilding transition %s\nCamera %s   %.2f ms\nFailures %d   clean %.1f m\nStyle %d   last %+d" % [
		Player.State.keys()[player.state], player.lane, npc.movement.State.keys()[npc.movement.state],
		npc.movement.lane, transition_state, camera.context, delta * 1000, npc.failures,
		npc.recovery_progress, _style, _award]


func _on_score(points: int, _combo: int) -> void:
	if points != _style:
		_award = points - _style
		_style = points
