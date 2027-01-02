class_name ParkourController
extends Node

const Stance = preload("res://features/stances/parkour_stance.gd")
const Player = preload("res://features/player/runner.gd")
const Ability = preload("parkour_ability.gd")
const Effect = preload("ability_effect.gd")
const Dash = preload("dash_effect.gd")
const Score = preload("res://features/scoring/style_score.gd")
const SpeedVault = preload("speed_vault.gd")
const Resolver = preload("context/action_resolver.gd")
const MAX_ENERGY := 100.0
const KEYS := [&"activate_ability", &"ability_two", &"ability_three"]

signal dash_phase(clip: StringName, seconds: float)
signal activated(ability: Ability)
signal ended(ability: Ability, cancelled: bool)

@export var speed_vault: SpeedVault = preload("abilities/speed_vault.tres")
@export var player: Player
@export var slot_one: Ability
@export var slot_two: Ability
@export var slot_three: Ability
@export_range(0, 100) var regeneration: float = 8.0
var stance: Stance = preload("res://features/stances/rookie.tres")
var slots: Array[Ability] = [null, null, null]
var cooldowns: Array[float] = [0.0, 0.0, 0.0]
var energy: float = MAX_ENERGY
var score := Score.new()
var active: Ability
var _dash_index := -1
var remaining: float = 0.0
var vault_cooldown := 0.0


func _ready() -> void:
	player.ramp_completed.connect(_reward_ramp)
	player.ramp_missed.connect(cancel)
	player.jump_requested.connect(_try_vault)
	player.vault_completed.connect(_reward_vault)
	player.state_changed.connect(_on_state)
	player.hazard_contact.connect(_on_contact)
	player.get_node("Impact").penalty.connect(_on_penalty)
	for index in 3:
		if not equip(index, [slot_one, slot_two, slot_three][index]):
			push_warning("Invalid or duplicate ability in slot %d" % (index + 1))


func _try_vault() -> void:
	if active or not can_process() or not speed_vault or not speed_vault.available or vault_cooldown > 0.0:
		return
	var lane_x := player.lane_x(player.lane)
	var pace := player.running_speed * player.forward_scale * player.stumble_scale
	var zone := Resolver.vault_zone(player, lane_x, pace)
	if zone and player.begin_vault(zone, speed_vault.duration):
		vault_cooldown = speed_vault.cooldown * stance.cooldown


func _reward_ramp(path: Player.RampMotion) -> void:
	score.award_fixed(path.reward(), int(path.outcome == Player.RampMotion.Outcome.PERFECT))


func _reward_vault() -> void:
	score.award_fixed(speed_vault.style_points, speed_vault.combo_contribution)


func equip(index: int, ability: Ability) -> bool:
	if index < 0 or index >= 3 or active or cooldowns[index] > 0 or ramp_pending():
		return false
	if ability:
		if not stance.compatible(ability.id) or ability.id.is_empty() or not ability.effect or ability.duration <= 0:
			return false
		for other in 3:
			if other != index and slots[other] and slots[other].id == ability.id:
				return false
	slots[index] = ability
	return true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"cancel_ability"):
		cancel()
	for index in 3:
		if event.is_action_pressed(KEYS[index]):
			activate(index)


func can_start_ramp() -> bool:
	if not can_process() or player.guided or player.state != Player.State.RUNNING or not player.is_on_floor():
		return false
	for index in slots.size():
		var ability := slots[index]
		if ability and ability.id == &"phantom_dash" and ability.effect is Dash:
			return can_activate(index)
	return false


## The stream sets approach only after validating both decks and the live Dash.
## Keep the slot and energy available without another timer or a synthetic input.
func ramp_pending() -> bool:
	return player.approach != null and player.approach.visible and not player.transition


func reserved_for_ramp(ability: Ability) -> bool:
	if not ramp_pending():
		return false
	if ability.id != &"phantom_dash" or not ability.effect is Dash:
		return true
	# An immediate Dash at the first preview can expire before the jump window.
	var ramp := player.approach
	var seconds := (player.global_position.z - ramp.global_position.z) / player.running_speed
	return seconds > ramp.config.dash_cue_seconds


func can_activate(index: int) -> bool:
	if get_tree().paused or player.reacting or player.vault or player.transition or active or index < 0 or index >= 3 or cooldowns[index] > 0:
		return false
	var ability := slots[index]
	if not ability or energy < ability.energy_cost or reserved_for_ramp(ability):
		return false
	if player.state in [Player.State.SLIDING, Player.State.STOPPED,
			Player.State.AIR_ROLL_PREPARE, Player.State.GROUND_ROLL]:
		return false
	if ability.effect is Dash and not ability.effect.allow_airborne and player.state == Player.State.AIRBORNE:
		return false
	if ability.minimum_airtime > 0.0 and _airtime_left() < ability.minimum_airtime:
		return false
	return not ability.airborne_only or player.state == Player.State.AIRBORNE


func _airtime_left() -> float:
	if player.state != Player.State.AIRBORNE or player.movement.gravity <= 0.0:
		return 0.0
	var query := PhysicsRayQueryParameters3D.create(player.global_position + Vector3.UP * .05,
		player.global_position + Vector3.DOWN * 20.0, 1, [player.get_rid()])
	var floor_hit := player.get_world_3d().direct_space_state.intersect_ray(query)
	if floor_hit.is_empty():
		return 0.0
	var height := maxf(0.0, player.global_position.y - (floor_hit.position as Vector3).y)
	var gravity := player.movement.gravity
	var vertical := player.velocity.y
	return (vertical + sqrt(vertical * vertical + 2.0 * gravity * height)) / gravity


func activate(index: int) -> bool:
	if not can_activate(index):
		return false
	active = slots[index]
	player.phantom_dash_active = active.id == &"phantom_dash" and active.effect is Dash
	player.flipping = active.animation_key == &"front_flip"
	energy -= active.energy_cost
	cooldowns[index] = active.cooldown * stance.cooldown
	remaining = active.duration
	active.effect.begin(player)
	activated.emit(active)
	if active and active.effect is Dash:
		_update_dash(active.effect)
	return true


func _update_dash(dash: Dash) -> void:
	var elapsed := dash.total_seconds() - remaining
	# Movement consumes this sample on the next physics tick.
	player.forward_scale = dash.speed_at(elapsed + .5 / Engine.physics_ticks_per_second)
	var index := dash.phase_at(elapsed)
	if index != _dash_index:
		_dash_index = index
		dash_phase.emit(dash.CLIPS[index], dash.phase_seconds(index))


func cancel() -> void:
	if active:
		_end(true)


func _end(cancelled: bool) -> void:
	var ability := active
	active = null
	player.phantom_dash_active = false
	player.flipping = false
	_dash_index = -1
	remaining = 0
	ability.effect.finish(player)
	if not cancelled:
		var factor := stance.aerial_style if ability.airborne_only else stance.ability_style
		score.award(ability.style_points, ability.score_modifier * factor)
	ended.emit(ability, cancelled)


func _on_state(state: Player.State) -> void:
	if state == Player.State.STOPPED:
		cancel()
	elif active and active.effect is Dash:
		# Lane changes and landing retain the boost. Jump and slide take priority.
		if state in [Player.State.AIRBORNE, Player.State.SLIDING, Player.State.AIR_ROLL_PREPARE]:
			cancel()
	elif active and active.airborne_only and state != Player.State.AIRBORNE:
		cancel()


func _on_penalty(_clip: StringName, _severity: float) -> void:
	cancel()


func _on_contact(body: PhysicsBody3D) -> void:
	if active and active.effect.contact != Effect.Contact.NORMAL:
		player.pass_hazard(body)
		if active.effect.contact == Effect.Contact.ABSORB_ONCE:
			_end(false)


func reward_style(points: int) -> void:
	if player.state != Player.State.STOPPED:
		score.award(points, active.effect.style_multiplier if active else 1)


func _physics_process(delta: float) -> void:
	if player.state == Player.State.STOPPED:
		return
	if vault_cooldown > 0.0:
		vault_cooldown -= delta
		if vault_cooldown < .000001:
			vault_cooldown = 0.0
	score.advance(delta)
	energy = minf(MAX_ENERGY, energy + regeneration * stance.regeneration * delta)
	for index in 3:
		if cooldowns[index] > 0:
			var left := cooldowns[index] - delta
			cooldowns[index] = left if left > 0.000001 else 0.0
	if active:
		remaining -= delta
		if remaining <= 0.000001:
			_end(false)
		elif active.effect is Dash:
			_update_dash(active.effect)
