extends Node

const Stance = preload("parkour_stance.gd")
const Player = preload("res://features/player/runner.gd")
var profile: Stance
var runner: Player
var visual: Node3D
var phase: float = 0.0


func configure(player: Player, stance: Stance) -> void:
	runner = player
	visual = runner.get_node("Visual")
	profile = stance
	var material := StandardMaterial3D.new()
	material.albedo_color = stance.color
	visual.get_node("Torso").material_override = material


func _process(delta: float) -> void:
	if not profile or runner.state == Player.State.STOPPED:
		return
	var running := runner.state == Player.State.RUNNING
	phase = fmod(phase + delta * profile.cadence, TAU)
	visual.rotation.x = profile.lean if running else 0.0
	visual.rotation.z = sin(phase) * profile.sway if running else 0.0
