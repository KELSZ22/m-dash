class_name AbilityEffect
extends Resource

const Player = preload("res://features/player/runner.gd")
enum Contact { NORMAL, ABSORB_ONCE, PHASE }

@export var forward_multiplier: float = 1.0
@export var vertical_pulse: float = 0.0
@export var contact: Contact = Contact.NORMAL
@export var style_multiplier: int = 1


# Shared definitions stay immutable. Subclasses can extend these hooks.
func begin(player: Player) -> void:
	player.forward_scale = forward_multiplier
	if vertical_pulse > 0:
		player.velocity.y = vertical_pulse


func finish(player: Player) -> void:
	player.forward_scale = 1.0
