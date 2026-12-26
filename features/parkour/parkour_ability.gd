class_name ParkourAbility
extends Resource

const Dash = preload("dash_effect.gd")
const Effect = preload("ability_effect.gd")

@export var id: StringName
@export var display_name: String
@export var icon: Texture2D
@export var animation_key: StringName
@export_range(0, 100) var energy_cost: int
@export_range(0, 60) var cooldown: float
@export_range(0.05, 30) var duration: float:
	get:
		return effect.total_seconds() if effect is Dash else duration
@export var unlock_cost: int = 0
@export var score_modifier: float = 1.0
@export var style_points: int = 50
@export var airborne_only: bool
## Required time until the floor, including a visual recovery margin.
@export_range(0, 2.0) var minimum_airtime: float = 0.0
@export var tint: Color = Color.CYAN
@export var effect: Effect
