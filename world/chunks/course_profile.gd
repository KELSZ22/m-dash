class_name CourseProfile
extends Resource

const LENGTH := 20.0
const SPACING := 2.5
@export_range(1, 100) var ramp_rows: int = 24
@export_range(0, 1) var initial_turn_chance: float = 0.3
@export_range(0, 1) var final_turn_chance: float = 0.92
@export_range(0, 1) var final_double_chance: float = 0.9
@export var rooftops: Array[PackedScene]

