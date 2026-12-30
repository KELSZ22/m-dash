## Authoritative Raid pursuit. One qualifying hit warns; a second hit before recovery captures.
extends Node3D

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
@export_range(.5, 2.0) var starting_gap: float = 1.1

# Keep a short distance-indexed trail. It survives course origin shifts.
const SAMPLES := 64
var _distance := 0.0
var _write := 0
var _read := 0
var _trail := PackedVector3Array()
var _clips: Array[StringName] = []
var _pose_times := PackedFloat32Array()
var _motion: StringName = &"Sprint"
var gap: float
var caught := false
var state: RunState = RunState.SAFE
var presence: Presence = Presence.HIDDEN
var recovery_progress := 0.0
var _event_cooldown := 0.0
var _recovering_motion := false
var _reveal := 0.0
var _last_decimetres := -1
var _last_recovery_marker := -1
@onready var visual: Visual = runner.get_node("Visual")
@onready var animator: AnimationPlayer = $Model/AnimationPlayer


func _ready() -> void:
	if config == null:
		config = DEFAULT_CONFIG
	process_physics_priority = runner.process_physics_priority + 2
	_trail.resize(SAMPLES)
	_pose_times.resize(SAMPLES)
	_clips.resize(SAMPLES)
	_clips.fill(&"Run")
	gap = config.warning_distance
	starting_gap = config.warning_distance
	runner.get_node("Impact").penalty.connect(_on_penalty)
	state_changed.connect(func(next: RunState) -> void: visual.under_pressure = next == RunState.WARNING)
	var parkour := get_parent().get_node_or_null("Parkour")
	if parkour:
		parkour.activated.connect(_on_ability)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("ff7933")
	$Model/Athlete/Skeleton3D/Body.material_override = material
	animator.stop()
	animator.add_animation_library(&"chase", visual.motion_library)
	animator.play(&"chase/Sprint")
	animator.seek(.23, true)
	_follow_trail()
	_apply_presence()


func warning_active() -> bool:
	return state == RunState.WARNING


func request_capture() -> void:
	if state != RunState.CAPTURED:
		_enter_captured()


func _on_penalty(_clip: StringName, _severity: float) -> void:
	if state == RunState.CAPTURED or runner.state == Player.State.STOPPED:
		return
	if _event_cooldown > 0.0:
		return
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
	if state == RunState.CAPTURED:
		caught = true
		_update_presence(delta)
		_follow_trail()
		return
	if runner.state == Player.State.STOPPED:
		animator.pause()
		_apply_presence()
		return
	_update_recovery(delta)
	_distance += maxf(0.0, -runner.get_position_delta().z)
	_update_presence(delta)
	_follow_trail()
	_emit_gap()
	var speed := maxf(0.0, runner.running_speed * runner.forward_scale * runner.stumble_scale)
	match _motion:
		&"Sprint":
			var cycle := animator.current_animation_position / visual.motion_library.get_animation(&"Sprint").length
			animator.speed_scale = visual.stride_rate(speed, cycle, delta)
		&"SlideEnter":
			animator.speed_scale = visual.motion_library.get_animation(_motion).length / runner.movement.slide_entry_seconds
		&"SlideSustain":
			animator.speed_scale = visual.motion_library.get_animation(_motion).length / runner.movement.slide_sustain_seconds
		&"SlideExit":
			animator.speed_scale = visual.motion_library.get_animation(_motion).length / runner.movement.slide_recovery_seconds
		_:
			animator.speed_scale = 1.0


func _update_recovery(_delta: float) -> void:
	if state != RunState.WARNING or not config.distance_recovery_enabled:
		return
	var recovery := runner.get_node_or_null("Recovery")
	# Count only after the automatic recovery animation has finished.
	if runner.reacting or (recovery and recovery.active):
		_recovering_motion = true
		return
	if _recovering_motion:
		_recovering_motion = false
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
	_recovering_motion = true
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
	_recovering_motion = false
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
	animator.speed_scale = 1.0
	animator.play(&"chase/Tag", .08)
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


func _follow_trail() -> void:
	var point := runner.global_position
	# The vault clip includes its own vertical arc. Follow the visual origin
	# and the retimed pose so the trailing character does not rise twice.
	_trail[_write] = Vector3(point.x, visual.global_position.y, _distance)
	if runner.vault or visual.motion in [&"AirRollPrepare", &"GroundRoll"]:
		_pose_times[_write] = visual.playback.get_current_play_position()
	_clips[_write] = &"GroundRoll" if visual.motion == &"AirRollPrepare" else visual.motion
	var reach := gap + .42
	var trail_distance := _distance - reach
	while _read != _write and _trail[(_read + 1) % SAMPLES].z <= trail_distance:
		_read = (_read + 1) % SAMPLES
	var sample := _trail[_read]
	if _read != _write:
		var next := _trail[(_read + 1) % SAMPLES]
		if next.z > sample.z:
			sample = sample.lerp(next, clampf((trail_distance - sample.z) / (next.z - sample.z), 0, 1))
	var clip := _clips[_read]
	if clip.begins_with("Dash") or clip.begins_with("Hit") or clip.begins_with("LaneRedirect") or clip == &"Stumble":
		clip = &"Run"
	if clip in [&"Run", &"FrontFlip"]:
		clip = &"Sprint" if clip == &"Run" else &"JumpApex"
	if clip != _motion and presence != Presence.CAPTURE:
		_motion = clip
		animator.play("chase/" + clip, .04)
		# The trail is indexed by distance, so the stationary brace has already
		# happened. Join the climb or crouch at its crossing pose.
		if clip in [&"ClimbOverRecovery", &"CrouchRecovery"]:
			animator.seek(.15, true)
	if clip in [&"speed_vault", &"GroundRoll"] and presence != Presence.CAPTURE:
		animator.seek(_pose_times[_read], true)
	# Stay off the runner's shoulder so both silhouettes remain readable.
	var offset := lerpf(.36, .65, gap / maxf(.01, config.warning_distance))
	sample = sample.lerp(point, 1.0 - smoothstep(0, .35, gap))
	var chase := Vector3(sample.x - offset, sample.y, point.z + reach)
	var hidden := _hidden_position(point)
	global_position = hidden.lerp(chase, smoothstep(0.0, 1.0, _reveal))
	_write = (_write + 1) % SAMPLES
	if _read == _write:
		_read = (_read + 1) % SAMPLES


func _hidden_position(point: Vector3) -> Vector3:
	var camera := get_viewport().get_camera_3d()
	var behind := 5.4
	if camera:
		behind = maxf(behind, camera.global_position.z - point.z + 1.8)
	return Vector3(point.x - .65, point.y, point.z + behind)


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
