extends Node3D

signal restarting

const Loadout = preload("res://features/loadout/loadout_manager.gd")
static var save_path: String = "user://loadout.json"
var loadout := Loadout.new(save_path)

const Player = preload("res://features/player/runner.gd")
const Stream = preload("res://world/chunks/course_stream.gd")
const REBASE := 1000.0

var _capturing := false
var coins: int = 0
var distance_offset: float = 0.0
@onready var runner: Player = $Runner
@onready var course: Stream = $Course


func _ready() -> void:
	loadout.restore($Parkour.slots)
	$Parkour.score.changed.connect(loadout.records.update)
	if not loadout.apply($Parkour):
		push_error("Could not apply loadout")
	$StanceVisual.configure(runner, loadout.stances.equipped)
	loadout.wallet.changed.connect(_balance)
	_balance()
	$Overlay/Loadout.configure(loadout)
	var checkpoint := Timer.new()
	checkpoint.wait_time = 10.0
	checkpoint.timeout.connect(_checkpoint)
	add_child(checkpoint)
	checkpoint.start()
	$Overlay/Loadout.restart_requested.connect(_restart)
	$RunnerInput.command.connect(_on_command)
	$Overlay/Restart.pressed.connect(_restart)
	runner.state_changed.connect(_on_state_changed)
	$Catcher.gap_changed.connect(_show_gap)
	$Catcher.recovery_changed.connect(_show_recovery)
	$Catcher.state_changed.connect(_show_state)
	$Catcher.captured.connect(_capture)
	$Runner/Visual.capture_finished.connect(_finish_capture)
	_show_gap($Catcher.gap)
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
		$Catcher.position.z += REBASE
		$FollowCamera.position.z += REBASE


func _show_gap(gap: float) -> void:
	_refresh_pursuit()


func _show_recovery(_progress: float, _required: float) -> void:
	_refresh_pursuit()


func _show_state(_state: int) -> void:
	_refresh_pursuit()


func _refresh_pursuit() -> void:
	var catcher := $Catcher
	var label := $Overlay/Pursuit as Label
	if catcher.state == catcher.RunState.CAPTURED or catcher.gap <= 0.0:
		label.text = "Within reach"
		label.modulate = Color("ffae73")
	elif catcher.state == catcher.RunState.WARNING:
		label.text = "Catcher  %.1f m\nRecover  %.1f / %.1f m" % [
			catcher.gap, catcher.recovery_progress, catcher.config.recovery_distance]
		label.modulate = Color("ffae73")
	else:
		label.text = "Catcher clear"
		label.modulate = Color.WHITE


func _on_coin(body: Node3D) -> void:
	if body == runner and runner.state != Player.State.STOPPED:
		coins += 1
		$Parkour.reward_style(5)
		loadout.wallet.collect()


func _balance() -> void:
	$Overlay/Coins.text = "Coins  %d" % loadout.wallet.coins


func _checkpoint() -> bool:
	if loadout.path.is_empty() or loadout.flush():
		return true
	$Overlay/Coins.text = "Coins %d (unsaved)" % loadout.wallet.coins
	return false


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and is_node_ready():
		_checkpoint()


func _exit_tree() -> void:
	if not loadout.path.is_empty():
		loadout.flush()


func _capture() -> void:
	_capturing = true
	runner.stop()
	$Runner/Visual.begin_capture()
	$Overlay/AbilityHUD.hide()


func _finish_capture() -> void:
	_capturing = false
	$Overlay/Pursuit.text = "Caught!"
	_show_records()
	$Overlay/Restart.show()


func _on_state_changed(state: Player.State) -> void:
	if state == Player.State.STOPPED:
		_checkpoint()
		if not _capturing:
			_show_records()
			$Overlay/Restart.show()


func _show_records() -> void:
	var records := loadout.records
	var lines := PackedStringArray(["Style  %d     Best  %d" % [$Parkour.score.points, records.best]])
	if not records.leaders.is_empty():
		lines.append("Local top five")
		for i in records.leaders.size():
			lines.append("%d.    %d" % [i + 1, records.leaders[i]])
	$Overlay/Records.text = "\n".join(lines)
	$Overlay/Records.show()


func _on_command(action: StringName) -> void:
	if action == &"restart":
		_restart()
	else:
		runner.command(action)


func _restart() -> void:
	if not _capturing and _checkpoint():
		restarting.emit()
		get_tree().reload_current_scene()
