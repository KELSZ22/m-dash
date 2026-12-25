extends Node3D

const Player = preload("res://features/player/runner.gd")
var _next_obstacle: int = 0

@onready var runner: Player = $Runner
@onready var _obstacles: Array[Node] = $Course/Obstacles.get_children()


func _ready() -> void:
	$RunnerInput.command.connect(_on_command)
	$Overlay/Restart.pressed.connect(_restart)
	runner.state_changed.connect(_on_state_changed)


func _physics_process(_delta: float) -> void:
	# Clear the camera sightline after passing a full obstacle.
	while _next_obstacle < _obstacles.size():
		var obstacle := _obstacles[_next_obstacle] as Node3D
		if runner.global_position.z > obstacle.global_position.z - 0.9:
			break
		obstacle.hide()
		_next_obstacle += 1
	if runner.position.z <= -90.0 and runner.state != Player.State.STOPPED:
		runner.stop()


func _on_state_changed(state: Player.State) -> void:
	if state == Player.State.STOPPED:
		$Overlay/Restart.show()


func _on_command(action: StringName) -> void:
	if action == &"restart":
		_restart()
	else:
		runner.command(action)


func _restart() -> void:
	get_tree().reload_current_scene()


