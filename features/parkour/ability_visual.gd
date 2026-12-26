extends MeshInstance3D

const Controller = preload("parkour_controller.gd")
const Ability = preload("parkour_ability.gd")
const RunnerAnimation = preload("res://features/player/runner_animation.gd")
@export var controller: Controller
var _visual: RunnerAnimation


func _ready() -> void:
	controller.activated.connect(_begin)
	controller.ended.connect(_finish)
	_visual = controller.player.get_node("Visual")
	controller.dash_phase.connect(_visual.set_dash_phase)
	hide()


func _begin(ability: Ability) -> void:
	if ability.effect is Ability.Dash:
		hide()
		return
	if ability.animation_key == &"front_flip":
		_visual.start_stunt(&"FrontFlip", ability.duration)
		# Keep the somersault silhouette clear on the portrait gameplay camera.
		hide()
		return
	var material := material_override as StandardMaterial3D
	material.albedo_color = ability.tint
	show()


func _process(_delta: float) -> void:
	if not visible or not controller.active:
		return
	var phase := 1.0 - controller.remaining / controller.active.duration
	rotation.z = sin(phase * TAU) * 0.45
	scale = Vector3.ONE * (1.0 + 0.12 * sin(phase * TAU * 2))
	if controller.active.animation_key == &"air_spin":
		_visual.rotation.y = TAU * phase


func _finish(_ability: Ability, _cancelled: bool) -> void:
	if _ability.effect is Ability.Dash:
		_visual.set_dash_phase(&"", 0.0)
	if _ability.animation_key == &"front_flip":
		_visual.end_stunt()
	_visual.rotation.y = 0
	hide()
