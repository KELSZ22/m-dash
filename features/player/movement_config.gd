class_name MovementConfig
extends Resource

@export_range(1, 25) var speed: float = 10.0
@export_range(1, 20) var lane_speed: float = 12.0
@export_range(1, 20) var jump_speed: float = 10.0
@export_range(1, 60) var gravity: float = 26.0
@export_range(0.1, 2.0) var slide_seconds: float = 0.75
@export_range(0.04, 0.3) var slide_entry_seconds: float = 0.14
@export_range(0.04, 0.3) var slide_recovery_seconds: float = 0.18
