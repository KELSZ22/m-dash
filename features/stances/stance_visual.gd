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
	for index in visual.body.mesh.get_surface_count():
		var surface := visual.body.mesh.surface_get_material(index) as StandardMaterial3D
		if not surface:
			continue
		if surface.resource_name == "Smartwatch":
			# Keep the dial texture and isolate the tint from other runners.
			var watch := surface.duplicate() as StandardMaterial3D
			watch.emission = stance.color
			visual.body.set_surface_override_material(index, watch)
			return
		if surface.resource_name == "Band":
			visual.body.set_surface_override_material(index, null if stance.id == &"rookie" else _accent())
			return
	if visual.body.mesh.get_surface_count() == 1:
		visual.body.material_override = _accent()


func _accent() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = profile.color
	return material
