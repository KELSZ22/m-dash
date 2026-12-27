extends Node

const RunnerAnimation = preload("res://features/player/runner_animation.gd")
const Stance = preload("parkour_stance.gd")
const Player = preload("res://features/player/runner.gd")
var profile: Stance
var runner: Player
var visual: RunnerAnimation


func configure(player: Player, stance: Stance) -> void:
	runner = player
	visual = runner.get_node("Visual")
	profile = stance
	var material := StandardMaterial3D.new()
	material.albedo_color = stance.color
	# Keep the outfit intact. Rookie keeps both wristbands black.
	for index in visual.body.mesh.get_surface_count():
		var surface := visual.body.mesh.surface_get_material(index)
		if surface and surface.resource_name == "Band":
			visual.body.set_surface_override_material(index, null if stance.id == &"rookie" else material)
			return
	if visual.body.mesh.get_surface_count() == 1:
		visual.body.material_override = material


# Skeletal clips own posture; whole-model sway would move planted feet.
