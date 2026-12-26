## Raid pursuit. Gap measures the remaining lead beyond tagging distance.
extends Node3D

const Player = preload("res://features/player/runner.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const MOTION = preload("res://assets/animations/runner_motion.tres")

signal captured
signal gap_changed(metres: float)

@export var runner: Player
@export_range(.5, 2.0) var starting_gap: float = 1.1
@export_range(.1, 1.0) var pursuit_gain: float = .5
@export_range(.1, 10.0) var recovery_delay: float = 3.0
@export_range(.1, 2.0) var recovery_speed: float = .5

# Keep a short distance-indexed trail. It survives course origin shifts.
const SAMPLES := 64
var _distance := 0.0
var _write := 0
var _read := 0
var _trail := PackedVector3Array()
var _clips: Array[StringName] = []
var _motion: StringName = &"Sprint"
var gap: float
var caught := false
var _loss := 0.0
var _clean_time := 0.0
var _last_decimetres := -1
@onready var visual: Visual = runner.get_node("Visual")
@onready var animator: AnimationPlayer = $Model/AnimationPlayer


func _ready() -> void:
	process_physics_priority = runner.process_physics_priority + 2
	_trail.resize(SAMPLES)
	_clips.resize(SAMPLES)
	_clips.fill(&"Run")
	gap = starting_gap
	runner.get_node("Impact").lost_ground.connect(_on_loss)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("ff7933")
	$Model/Athlete/Skeleton3D/Body.material_override = material
	animator.stop()
	animator.add_animation_library(&"chase", MOTION)
	animator.play(&"chase/Sprint")
	animator.seek(.23, true)
	_follow_trail()


func _on_loss(metres: float) -> void:
	_loss += metres * pursuit_gain


func _physics_process(delta: float) -> void:
	if caught:
		return
	if runner.state == Player.State.STOPPED:
		animator.pause()
		return
	var pace := runner.movement.speed * runner.forward_scale
	var prior := gap
	if _loss > 0.0:
		gap = maxf(0.0, gap - _loss)
		_loss = 0.0
		_clean_time = 0.0
	elif pace > 0.0 and gap > 0.0:
		_clean_time += delta
		if _clean_time >= recovery_delay:
			gap = move_toward(gap, starting_gap, recovery_speed * delta)
	_distance += maxf(0.0, -runner.get_position_delta().z)
	_follow_trail()
	var marker := maxi(1, roundi(gap * 10)) if gap > 0.0 else 0
	if marker != _last_decimetres:
		_last_decimetres = marker
		gap_changed.emit(marker / 10.0)
	# Complete the tag on solid ground, with standing clearance.
	if gap <= 0.0 and runner.state == Player.State.RUNNING and runner.is_on_floor():
		caught = true
		animator.speed_scale = 1.0
		animator.play(&"chase/Tag", .08)
		captured.emit()
		return
	var speed := maxf(0.0, pace * runner.stumble_scale + (prior - gap) / delta)
	animator.speed_scale = speed * MOTION.get_animation(&"Sprint").length / 5.0 if _motion == &"Sprint" else 1.0


func _follow_trail() -> void:
	var point := runner.global_position
	_trail[_write] = Vector3(point.x, point.y, _distance)
	_clips[_write] = visual.motion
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
	if clip.begins_with("Hit") or clip == &"Stumble":
		clip = &"Run"
	if clip in [&"Run", &"FrontFlip"]:
		clip = &"Sprint" if clip == &"Run" else &"JumpApex"
	if clip != _motion:
		_motion = clip
		animator.play("chase/" + clip, .04)
	# Stay off the runner's shoulder so both silhouettes remain readable.
	var offset := lerpf(.36, .65, gap / starting_gap)
	sample = sample.lerp(point, 1.0 - smoothstep(0, .35, gap))
	global_position = Vector3(sample.x - offset, sample.y, point.z + reach)
	_write = (_write + 1) % SAMPLES
	if _read == _write:
		_read = (_read + 1) % SAMPLES
