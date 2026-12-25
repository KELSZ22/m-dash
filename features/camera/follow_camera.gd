extends Camera3D

@export var target: Node3D
@export var offset := Vector3(0, 3.8, 6.2)
@export var response: float = 9.0


func _ready() -> void:
	global_position = target.global_position + offset
	rotation_degrees.x = -16.0


func _physics_process(delta: float) -> void:
	var goal := target.global_position + offset
	goal.x -= target.global_position.x * 0.35
	goal.y -= target.global_position.y * 0.75
	global_position = global_position.lerp(goal, 1.0 - exp(-response * delta))
