extends Node3D

signal restarting

const Counters = preload("res://ui/hud/raid_counters.gd")
const Loadout = preload("res://features/loadout/loadout_manager.gd")
static var save_path: String = "user://loadout.json"
var loadout := Loadout.new(save_path)

const Player = preload("res://features/player/runner.gd")
const Stream = preload("res://world/chunks/course_stream.gd")
const REBASE := 1000.0
const Director = preload("res://features/difficulty/difficulty_director.gd")
@export var difficulty_config: Director.Config = Director.DEFAULT
var difficulty: Director
@export var preview_only := false
var preview_distance := 0.0
var sprint_lab := false

var _capturing := false
var coins: int = 0
var distance_offset: float = 0.0
var _displayed_metres := -1
@onready var _counters: Counters = $Overlay/Counters
@onready var runner: Player = $Runner
@onready var course: Stream = $Course


func _ready() -> void:
	# Sample after movement and before the camera, including the rebase tick.
	process_physics_priority = runner.process_physics_priority + 1
	var start := 0.0
	var debug := false
	var tuning := false
	if OS.is_debug_build():
		start = maxf(0.0, preview_distance)
		tuning = sprint_lab
		for arg in OS.get_cmdline_user_args():
			if arg == "--sprint-lab":
				tuning = true
			if arg == "--difficulty-debug":
				debug = true
			if arg.begins_with("--difficulty-at="):
				start = clampf(arg.get_slice("=", 1).to_float(), 0, 1000000)
				debug = true
	if tuning:
		runner.movement = runner.movement.duplicate()
		difficulty_config = difficulty_config.duplicate()
		$FollowCamera.profile = $FollowCamera.profile.duplicate()
	difficulty = Director.new(runner.movement, difficulty_config, start)
	_update_distance()
	runner.difficulty_scale = difficulty.speed / runner.movement.speed
	if start > 0 or tuning or preview_only:
		loadout.path = "" # Simulated runs cannot update the player's records.
	if tuning:
		var panel := load("res://features/difficulty/sprint_lab.gd").new() as Label
		panel.call(&"setup", difficulty, runner, $FollowCamera)
		$Overlay.add_child(panel)
	elif debug:
		var overlay := preload("res://features/difficulty/difficulty_overlay.gd").new()
		overlay.director = difficulty
		overlay.player = runner
		$Parkour.score.changed.connect(overlay._on_score)
		$Overlay.add_child(overlay)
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
	$Overlay/Pause.restart_requested.connect(_restart)
	runner.state_changed.connect(_on_state_changed)
	$Catcher.gap_changed.connect(_show_gap)
	$Catcher.recovery_changed.connect(_show_recovery)
	$Catcher.state_changed.connect(_show_state)
	$Catcher.captured.connect(_capture)
	$Runner/Visual.capture_finished.connect(_finish_capture)
	_show_gap($Catcher.gap)
	course.coin_collected.connect(_on_coin)
	var ramp_abilities: ParkourController = $Parkour if $Runner/Visual.supports_ramp() else null
	if not course.start(runner.movement, runner.lane_width, difficulty, runner, ramp_abilities):
		push_error("Invalid rooftop profile or runner spacing")
		runner.stop()


func _physics_process(delta: float) -> void:
	if runner.state == Player.State.STOPPED:
		return
	if runner.position.z <= 0.0 or distance_offset > 0.0:
		difficulty.advance(distance_offset - runner.position.z, -runner.get_real_velocity().z, delta)
		_update_distance()
		runner.difficulty_scale = difficulty.speed / runner.movement.speed
	course.advance(runner.position.z, $Catcher.position.z, $Catcher/Model.visible)
	if runner.position.z <= -REBASE:
		distance_offset += REBASE
		# Bound cumulative descent at the same origin shift. Defer the
		# vertical component during moves with absolute floor anchors.
		var lift := -course.elevation if runner.is_on_floor() and runner.state == Player.State.RUNNING and not runner.guided and not runner.reacting else 0.0
		var shift := Vector3(0, lift, REBASE)
		course.rebase(REBASE, lift)
		runner.position += shift
		$Catcher.position += shift
		$FollowCamera.position += shift


func _update_distance() -> void:
	var metres := floori(difficulty.distance)
	if metres != _displayed_metres:
		_displayed_metres = metres
		_counters.set_distance(metres)


func _show_gap(gap: float) -> void:
	_refresh_pursuit()


func _show_recovery(_progress: float, _required: float) -> void:
	_refresh_pursuit()


func _show_state(_state: int) -> void:
	_refresh_pursuit()


func _refresh_pursuit() -> void:
	var catcher := $Catcher
	var label := $Overlay/Pursuit as Label
	label.visible = catcher.state != catcher.RunState.SAFE or catcher.gap <= 0.0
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
	_counters.set_balance(loadout.wallet.coins)


func _checkpoint() -> bool:
	if difficulty and difficulty.elapsed > 0 and not loadout.path.is_empty():
		loadout.records.last_run = difficulty.stats($Parkour.score.points, course.course_seed)
		loadout.records.dirty = true
	if loadout.path.is_empty() or loadout.flush():
		return true
	_counters.set_balance(loadout.wallet.coins, true)
	return false


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_PAUSED, NOTIFICATION_WM_CLOSE_REQUEST] and is_node_ready():
		_checkpoint()


func _exit_tree() -> void:
	if not loadout.path.is_empty():
		_checkpoint()


func _capture() -> void:
	_capturing = true
	runner.stop()
	$Runner/Visual.begin_capture()


func _finish_capture() -> void:
	_capturing = false
	$Overlay/Pursuit.show()
	$Overlay/Pursuit.text = "Caught!"
	_show_records()
	$Overlay/Restart.show()


func _on_state_changed(state: Player.State) -> void:
	if state == Player.State.STOPPED:
		$Overlay/AbilityHUD.hide()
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
	# Keep loadout accessible on the results screen while Pause is hidden.
	var open := $Overlay/Loadout/Open as Button
	open.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	open.offset_left = -175
	open.offset_right = 175
	open.offset_top = -155
	open.offset_bottom = -55
	open.show()


func _on_command(action: StringName) -> void:
	if action == &"restart":
		_restart()
	else:
		runner.command(action)


func _restart() -> void:
	if not _capturing and _checkpoint():
		restarting.emit()
		get_tree().reload_current_scene()
