## Jump supplies the input independently of the three slots.
extends "parkour_ability.gd"

@export var available := true
@export_range(0, 10) var combo_contribution := 1
@export_range(0.0, 2.0) var effect_intensity := 1.0
