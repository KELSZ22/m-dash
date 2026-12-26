## Single clock for the visual hit, recovery and momentum envelope.
extends Node

const Player = preload("res://features/player/runner.gd")
const Profile = preload("impact_profile.gd")
const Classifier = preload("collision_classifier.gd")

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
var _cooldown := 0.0
@onready var runner: Player = get_parent()


func _ready() -> void:
	process_physics_priority = runner.process_physics_priority - 1
	runner.unprotected_hit.connect(_contact)
	runner.landed.connect(_landed)
	runner.state_changed.connect(_state_changed)


func _contact(body: PhysicsBody3D, normal: Vector3) -> void:
	# Release only this hazard even during grace. The chunk pool resets it.
	runner.pass_hazard(body)
	body.hide()
	body.collision_layer = 0
	if _cooldown > 0.0 or runner.reacting:
		return
	clip = Classifier.classify(runner.state, body, normal)
	match clip:
		&"HitLight": profile = light
		&"HitSideLeft", &"HitSideRight": profile = side
		&"HitAirborne": profile = airborne
		&"HitSlide":
			profile = slide
			runner.interrupt_slide(profile.hit_seconds)
		_: profile = heavy
	elapsed = 0.0
	_cooldown = cooldown_seconds
	runner.reacting = true
	runner.stumble_scale = profile.speed_multiplier
	penalty.emit(clip, profile.severity)


func _landed(_speed: float) -> void:
	if clip == &"HitAirborne":
		runner.reacting = false


func _state_changed(state: Player.State) -> void:
	if state == Player.State.STOPPED:
		_finish()


func _finish() -> void:
	clip = &""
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
	if elapsed >= profile.hit_seconds:
		var progress := clampf((elapsed - profile.hit_seconds) / profile.recovery_seconds, 0, 1)
		runner.stumble_scale = profile.speed_at(progress, restoration)
		if not (clip == &"HitAirborne" and runner.reacting and runner.state == Player.State.AIRBORNE):
			runner.reacting = false
			if progress >= 1.0:
				_finish()
	var loss := 1.0 - (before + runner.stumble_scale) * .5
	if loss > .00001:
		lost_ground.emit(runner.movement.speed * runner.forward_scale * loss * delta)
