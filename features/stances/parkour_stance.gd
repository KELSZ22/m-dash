class_name ParkourStance
extends Resource

@export var id: StringName
@export var display_name: String
@export_range(0, 100000) var unlock_cost: int = 0
@export var starting_owned: bool = true
@export var excluded: PackedStringArray
@export_range(0.75, 1.25) var regeneration: float = 1.0
@export_range(0.75, 1.25) var ability_style: float = 1.0
@export_range(0.75, 1.25) var aerial_style: float = 1.0
@export_range(0.75, 1.25) var cooldown: float = 1.0
@export_range(0.75, 1.25) var combo_window: float = 1.0

@export_group("Animation profile")
@export var animation_key: StringName
@export var cadence: float = 10.0
@export var sway: float = 0.04
@export var lean: float = 0.0
@export var color: Color = Color.CYAN


func compatible(ability_id: StringName) -> bool:
	return not excluded.has(String(ability_id))
