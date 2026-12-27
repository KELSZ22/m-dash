## Single gate for collisions, penalties and the momentum envelope.
## Obstacle Recovery owns impact, recoil, delay and the recovery path.
extends Node

const Player = preload("res://features/player/runner.gd")
const Profile = preload("impact_profile.gd")
const Classifier = preload("collision_classifier.gd")
const Recovery = preload("res://features/player/recovery/obstacle_recovery_controller.gd")

signal penalty(clip: StringName, severity: float)
signal lost_ground(metres: float)

@export var light: Profile
@export var side: Profile
@export var heavy: Profile
@export var airborne: Profile
@export var slide: Profile
@export var restoration: Curve
@export_range(.05, 1.0) var cooldown_seconds: float = .32

var clip: StringName = &""
var profile: Profile
var elapsed := 0.0
var accelerating := false
@onready var runner: Player = get_parent()
@onready var recovery: Recovery = $"../Recovery"
var _cooldown := 0.0


func _ready() -> void:
	process_physics_priority = runner.process_physics_priority - 1
	runner.unprotected_hit.connect(_contact)
	runner.landed.connect(_landed)
	runner.state_changed.connect(_state_changed)
	recovery.recovery_finished.connect(_recovered)


func _contact(body: PhysicsBody3D, normal: Vector3) -> void:
	if recovery.active:
		return
	# During grace, release only this hazard. The chunk pool resets it.
	if _cooldown > 0.0 or runner.reacting:
		runner.release_hazard(body)
		return
	var plan := recovery.make_plan(body, normal)
	var guided := plan.path != Recovery.Definition.Path.BREAK
	plan.impact_clip = Classifier.classify(runner.state, plan)
	clip = plan.impact_clip
	match clip:
		&"HitLight": profile = light
		&"HitHeavy": profile = heavy
		&"HitAirborne": profile = airborne
		&"HitSlide": profile = slide
		&"HitSideLeft", &"HitSideRight": profile = side
		_: profile = plan.definition
	if guided:
		profile = plan.definition
	elapsed = 0.0
	accelerating = false
	_cooldown = cooldown_seconds
	runner.reacting = true
	runner.stumble_scale = profile.speed_multiplier
	if clip == &"HitSlide" and not guided:
		runner.interrupt_slide(profile.hit_seconds)
	# The catcher decides first. A capture stops the runner, so no path starts.
	penalty.emit(clip, profile.severity)
	if runner.state == Player.State.STOPPED:
		return
	if guided:
		recovery.start(plan, profile.speed_multiplier)
		clip = recovery.clip
	else:
		runner.release_hazard(body)


func _landed(_speed: float) -> void:
	if clip != &"HitAirborne":
		return
	if recovery.active:
		# Touched down mid-redirect. Absorb it, then keep the feet moving.
		if not recovery.in_impact_sequence():
			clip = &"Stumble"
	else:
		runner.reacting = false


func _recovered(_category: int, _completed: bool) -> void:
	if clip == &"":
		return
	# Path travel is done. Accelerate back to a full run.
	accelerating = true
	elapsed = 0.0
	clip = &"Recovery"
	if not (runner.state == Player.State.AIRBORNE):
		runner.reacting = false


func _state_changed(state: Player.State) -> void:
	if state == Player.State.STOPPED:
		recovery.cancel()
		_finish()
	elif recovery.active and clip == &"HitSlide" and state == Player.State.RUNNING:
		clip = recovery.clip


func _finish() -> void:
	clip = &""
	accelerating = false
	runner.reacting = false
	runner.stumble_scale = 1.0


func _physics_process(delta: float) -> void:
	_cooldown = maxf(0, _cooldown - delta)
	if clip == &"":
		return
	# Lost distance is integrated from the active speed reduction. A long
	# flight never adds repeated penalties for the original contact.
	var before := runner.stumble_scale
	elapsed += delta
	if recovery.active:
		var shown := recovery.clip
		recovery.advance(delta)
		if recovery.active and recovery.clip != shown:
			clip = recovery.clip
		elif recovery.active:
			clip = recovery.clip
		var loss := 1.0 - (before + runner.stumble_scale) * .5
		if loss > .00001:
			lost_ground.emit(runner.movement.speed * runner.forward_scale * loss * delta)
		return
	var restore := profile.recovery_seconds
	if profile is Recovery.Definition:
		restore = (profile as Recovery.Definition).accelerate_seconds
	if accelerating or elapsed >= profile.hit_seconds:
		var progress := clampf(elapsed / maxf(restore, .04), 0, 1) if accelerating \
			else clampf((elapsed - profile.hit_seconds) / maxf(restore, .04), 0, 1)
		runner.stumble_scale = profile.speed_at(progress, restoration)
		if not (clip == &"HitAirborne" and runner.reacting and runner.state == Player.State.AIRBORNE):
			runner.reacting = false
			if progress >= 1.0:
				_finish()
	var loss := 1.0 - (before + runner.stumble_scale) * .5
	if loss > .00001:
		lost_ground.emit(runner.movement.speed * runner.forward_scale * loss * delta)
