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
	visual.body.material_override = material


# Skeletal clips own posture; whole-model sway would move planted feet.
