extends Node3D

const Player = preload("res://features/player/runner.gd")
const Stream = preload("res://world/chunks/course_stream.gd")
const REBASE := 1000.0

var coins: int = 0
var distance_offset: float = 0.0
@onready var runner: Player = $Runner
@onready var course: Stream = $Course


func _ready() -> void:
	$RunnerInput.command.connect(_on_command)
	$Overlay/Restart.pressed.connect(_restart)
	runner.state_changed.connect(_on_state_changed)
	course.coin_collected.connect(_on_coin)
	if not course.start(runner.movement, runner.lane_width):
		push_error("Invalid rooftop profile or runner spacing")
		runner.stop()


func _physics_process(_delta: float) -> void:
	if runner.state == Player.State.STOPPED:
		return
	course.advance(runner.position.z)
	if runner.position.z <= -REBASE:
		distance_offset += REBASE
		course.rebase(REBASE)
		runner.position.z += REBASE
		$FollowCamera.position.z += REBASE


func _on_coin(body: Node3D) -> void:
	if body == runner and runner.state != Player.State.STOPPED:
		coins += 1
		$Parkour.reward_style(5)
		$Overlay/Coins.text = "Coins  %d" % coins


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
