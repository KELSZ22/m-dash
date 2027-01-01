## Authoritative Raid pursuit. One qualifying hit warns; a second hit before recovery captures.
extends CharacterBody3D

const Player = preload("res://features/player/runner.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const Dash = preload("res://features/parkour/dash_effect.gd")
const Ability = preload("res://features/parkour/parkour_ability.gd")
const Config = preload("res://features/catcher/catcher_config.gd")
const DEFAULT_CONFIG = preload("res://features/catcher/catcher_config.tres")

enum RunState { SAFE, WARNING, CAPTURED }
enum Presence { HIDDEN, REVEAL, RUN, RETREAT, CAPTURE }

signal captured
signal gap_changed(metres: float)
signal state_changed(state: RunState)
signal presence_changed(presence: Presence)
signal recovery_changed(progress: float, required: float)

@export var runner: Player
@export var config: Config = DEFAULT_CONFIG

const Motion = preload("catcher_motion.gd")
const ChaseTree = preload("catcher_animation.gd")
var movement: Motion
@onready var tree := ChaseTree.new()
var failures := 0
var gap: float
var caught := false
var state: RunState = RunState.SAFE
var presence: Presence = Presence.HIDDEN
var recovery_progress := 0.0
var _event_cooldown := 0.0
var _reveal := 0.0
var _last_decimetres := -1
var _last_recovery_marker := -1
@onready var visual: Visual = runner.get_node("Visual")
@onready var animator: AnimationPlayer = $Model/AnimationPlayer


func _ready() -> void:
	if config == null:
		config = DEFAULT_CONFIG
	process_physics_priority = runner.process_physics_priority + 2
	movement = Motion.new(config, get_parent().get_node_or_null("Course"), self)
	position.z = config.trailing_distance
	gap = config.warning_distance
	runner.ramp_missed.connect(_on_penalty.bind(&"RampMiss", 1.0))
	runner.get_node("Impact").penalty.connect(_on_penalty)
	state_changed.connect(func(next: RunState) -> void: visual.under_pressure = next == RunState.WARNING)
	var parkour := get_parent().get_node_or_null("Parkour")
	if parkour:
		parkour.activated.connect(_on_ability)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("ff7933")
	$Model/Athlete/Skeleton3D/Body.material_override = material
	add_child(tree)
	tree.setup(animator, visual.motion_library)
	_apply_presence()


func warning_active() -> bool:
	return state == RunState.WARNING


func _on_penalty(_clip: StringName, _severity: float) -> void:
	if state == RunState.CAPTURED or runner.state == Player.State.STOPPED:
		return
	if _event_cooldown > 0.0:
		return
	failures += 1
	_event_cooldown = config.collision_event_cooldown
	if state == RunState.SAFE:
		_enter_warning()
	elif state == RunState.WARNING:
		_enter_captured()


func _on_ability(ability: Ability) -> void:
	if state != RunState.WARNING or not config.dash_recovery_enabled:
		return
	if ability and ability.effect is Dash:
		_recover()


func _physics_process(delta: float) -> void:
	_event_cooldown = maxf(0.0, _event_cooldown - delta)
	if runner.state == Player.State.STOPPED and not caught:
		return
	_update_recovery()
	_update_presence(delta)
	var separation := global_position.z - runner.global_position.z
	# Observe the occupied lane, never the input or intended lane.
	var goal := clampi(roundi((runner.global_position.x - runner.lane_origin) / runner.lane_width), -1, 1)
	movement.advance(separation, goal, _reveal,
		presence != Presence.HIDDEN, presence == Presence.RETREAT, delta)
	if warning_active():
		gap = maxf(.01, global_position.z - runner.global_position.z)
		_emit_gap()
	if presence != Presence.HIDDEN:
		$Model.rotation.z = movement.bank
		tree.animate(movement, delta)


func _update_recovery() -> void:
	if state != RunState.WARNING or not config.distance_recovery_enabled:
		return
	var recovery := runner.get_node_or_null("Recovery")
	# Count only after the automatic recovery animation has finished.
	if runner.scripted_travel or runner.reacting or (recovery and recovery.active):
		return
	var travel := runner.get_position_delta()
	# Count only uninterrupted forward displacement. Lane changes, pause and
	# origin rebases must not advance or rewind the tracker.
	var forward := -travel.z
	if forward > 0.0 and travel.length() < 40.0:
		recovery_progress = minf(config.recovery_distance, recovery_progress + forward)
		_emit_recovery()
	if recovery_progress >= config.recovery_distance:
		_recover()


func _enter_warning() -> void:
	state = RunState.WARNING
	recovery_progress = 0.0
	gap = config.warning_distance
	_set_presence(Presence.REVEAL)
	state_changed.emit(state)
	_emit_recovery()
	_emit_gap()


func _recover() -> void:
	if state != RunState.WARNING:
		return
	state = RunState.SAFE
	recovery_progress = 0.0
	gap = config.warning_distance
	_set_presence(Presence.RETREAT)
	state_changed.emit(state)
	_emit_recovery()
	_emit_gap()


func _enter_captured() -> void:
	state = RunState.CAPTURED
	caught = true
	recovery_progress = 0.0
	gap = 0.0
	movement.begin_capture()
	_set_presence(Presence.CAPTURE)
	state_changed.emit(state)
	_emit_gap()
	captured.emit()


func _set_presence(next: Presence) -> void:
	if presence == next:
		return
	presence = next
	presence_changed.emit(presence)
	_apply_presence()


func _update_presence(delta: float) -> void:
	match presence:
		Presence.REVEAL:
			_reveal = minf(1.0, _reveal + delta / maxf(.05, config.reveal_seconds))
			if _reveal >= 1.0:
				_set_presence(Presence.RUN)
		Presence.RETREAT:
			_reveal = maxf(0.0, _reveal - delta / maxf(.05, config.retreat_seconds))
			if _reveal <= 0.0:
				_set_presence(Presence.HIDDEN)
		Presence.RUN, Presence.CAPTURE:
			_reveal = 1.0
		_:
			_reveal = 0.0
	_apply_presence()


func _apply_presence() -> void:
	var model := $Model as Node3D
	model.visible = presence != Presence.HIDDEN


func _emit_gap() -> void:
	var marker := maxi(1, roundi(gap * 10)) if gap > 0.0 else 0
	if marker != _last_decimetres:
		_last_decimetres = marker
		gap_changed.emit(marker / 10.0)


func _emit_recovery() -> void:
	var marker := roundi(recovery_progress * 10.0)
	if marker != _last_recovery_marker:
		_last_recovery_marker = marker
		recovery_changed.emit(recovery_progress, config.recovery_distance)
