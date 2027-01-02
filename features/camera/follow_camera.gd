## Close portrait follow camera. Sphere sweeps provide SpringArm-like clearance.
extends Camera3D

const Player = preload("res://features/player/runner.gd")
const Catcher = preload("res://features/catcher/catcher.gd")
const CatcherConfig = preload("res://features/catcher/catcher_config.gd")
const DEFAULT_CATCHER = preload("res://features/catcher/catcher_config.tres")

const Profile = preload("chase_profile.gd")
const Visual = preload("res://features/player/runner_animation.gd")

@export var target: Node3D
@export var catcher_config: CatcherConfig = DEFAULT_CATCHER
@export var profile: Profile = preload("portrait_chase.tres")
@export var reduced_motion := false
var context := &"Sprint"
var vault_shot: Profile.Shot
var slide_shot: Profile.Shot
var _offset := Vector3.ZERO
var _lens := Vector3.ZERO
var _side := 1.0
var _landing_left := 0.0
var _catcher: Catcher
var _visual: Visual
var _tilt_pace := 0.0
var _dash := 0.0
var _pace_fov := 0.0
var _stride := Vector3.ZERO

@export_group("Collision")
@export_flags_3d_physics var camera_collision_mask: int = 3
@export_flags_3d_physics var ground_collision_mask: int = 1
@export_range(.05, .4) var collision_radius: float = .16
@export_range(.01, .2) var collision_margin: float = .04
@export_range(1.0, 20.0) var clearance_response: float = 5.0
@export_range(.0, .6) var obstruction_lookahead: float = .35
@export_range(1.0, 25.0) var obstruction_response: float = 18.0
@export_range(3.0, 15.0) var clearance_drop_speed: float = 9.0
@export_range(.5, 1.5) var low_clearance_height: float = .80

@export_group("Impact")
@export_range(0, .12) var impact_dip: float = .055
@export_range(.1, .5) var impact_seconds: float = .26
var _hit_phase := 1.0
var _hit_strength := 0.0

@export_group("Landing")
@export_range(0.0, .12) var landing_dip: float = .035
@export_range(.1, .4) var landing_duration: float = .21

var _slide_framing := 0.0
var _slide_velocity := 0.0
var _rolling := false
var _ledge_focus := 0.0
var _spread := 0.0
var _warning_pullback := 0.0
var _warning_time := 0.0
var _warning_blend := 0.0
var _bypassed: Array[PhysicsBody3D] = []
var _recovery_body: PhysicsBody3D
var _anchor: Vector3
var _last_target: Vector3
var _dip_phase: float = 1.0
var _dip_strength: float = 0.0
var _ground_height: float
var _arm_fraction: float = 1.0
var _clearance_drop: float = 0.0
var _forward_velocity: float = 0.0
var _body: CharacterBody3D
var _runner: Player
var _query := PhysicsShapeQueryParameters3D.new()
var _ground_query := PhysicsRayQueryParameters3D.new()
var _sphere := SphereShape3D.new()


func _ready() -> void:
	if not is_instance_valid(target):
		push_error("Follow camera needs a target")
		set_physics_process(false)
		return
	_catcher = get_parent().get_node_or_null("Catcher") as Catcher
	_body = target as CharacterBody3D
	_runner = target as Player
	if _runner:
		_visual = _runner.get_node("Visual")
		_runner.hazard_bypassed.connect(_on_bypass)
		_runner.landed.connect(_on_landed)
		_runner.ramp_completed.connect(_on_roof_contact)
		_runner.get_node("Impact").penalty.connect(_on_penalty)
	if profile == null:
		profile = Profile.new()
	if catcher_config == null:
		catcher_config = DEFAULT_CATCHER
	# Move after player physics, animation, catcher state and course origin rebasing.
	process_physics_priority = target.process_physics_priority + 3
	projection = Camera3D.PROJECTION_PERSPECTIVE
	keep_aspect = Camera3D.KEEP_HEIGHT
	near = .05
	reset_tracking()
	_sphere.radius = collision_radius
	_query.shape = _sphere
	_query.margin = collision_margin
	_ground_query.collision_mask = ground_collision_mask
	if _body:
		_query.exclude = [_body.get_rid()]
		_ground_query.exclude = [_body.get_rid()]
	_sync_recovery_exclude()


func reset_tracking() -> void:
	_offset = Vector3.ZERO
	_lens = Vector3.ZERO
	_landing_left = 0.0
	_stride = Vector3.ZERO
	_forward_velocity = _body.velocity.z if _body else 0.0
	if _runner and _runner.state == Player.State.RUNNING:
		_forward_velocity = -_runner.running_speed * _runner.forward_scale
	_dash = 0.0
	_slide_framing = 0.0
	_slide_velocity = 0.0
	_pace_fov = profile.base_fov
	fov = _pace_fov
	_tilt_pace = 0.0
	rotation_degrees = Vector3(-profile.downward_tilt, 0, 0)
	_anchor = target.global_position
	_ground_height = _anchor.y
	_anchor.y += profile.camera_height
	_last_target = target.global_position
	global_position = _anchor + Vector3.BACK * profile.camera_distance


func _on_penalty(_clip: StringName, severity: float) -> void:
	_hit_strength = severity * impact_dip
	_hit_phase = 0.0


func _on_landed(speed: float) -> void:
	# A roll absorbs the landing over the turn. Avoid a second impact dip.
	if _runner.state == Player.State.GROUND_ROLL:
		return
	_dip_phase = 0.0
	_dip_strength = landing_dip * clampf(speed / 10.0, 0.0, 1.5)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(target):
		return
	if _runner and _runner.state == Player.State.STOPPED and not (_catcher and _catcher.caught):
		return
	_sync_recovery_exclude()
	var point := target.global_position
	var travel := point - _last_target
	_last_target = point
	var rebased := travel.length_squared() > 40.0 * 40.0
	if rebased:
		# Course origin shifts must not leave a stale camera anchor behind.
		_anchor.z = point.z
		_anchor.x += travel.x
		_anchor.y += travel.y
		_ground_height += travel.y
	else:
		# Dampen speed changes, with velocity lead to avoid a permanent trailing
		# gap at constant speed. The close camera stays close during a sprint.
		var speed_z := _body.velocity.z if _body else travel.z / maxf(delta, .00001)
		var fast := smoothstep(profile.maximum_fov_speed, 2.0 * profile.maximum_fov_speed, -speed_z)
		var weight := _weight(profile.forward_response * (1.0 + fast), delta)
		_forward_velocity = lerpf(_forward_velocity, speed_z, weight)
		var lead := _forward_velocity * delta * (1.0 - weight) / maxf(weight, .00001)
		_anchor.z = lerpf(_anchor.z, point.z + lead, weight)
		# Limit forward overshoot on deceleration so the feet stay above the HUD.
		_anchor.z = clampf(_anchor.z, point.z - .10, point.z + .28)
	_update_warning_blend(delta)
	var lateral := point.x * profile.horizontal_tracking
	if _catcher:
		# Keep the collision sweep anchored to the runner during a drop.
		var close := _runner and _runner.transition and _runner.transition.outcome != Player.RampMotion.Outcome.PERFECT
		_ledge_focus = move_toward(_ledge_focus, float(close), delta * 3.0)
		var difference := _catcher.global_position.x - point.x
		var framing := _warning_blend * (1.0 - _ledge_focus)
		var weight := framing * smoothstep(.2, 2.0, absf(difference))
		_spread = lerpf(_spread, weight, _weight(9.0, delta))
		lateral = lerpf(lateral, _catcher.global_position.x, profile.pursuit_tracking * framing)
		# Allow a little extra depth for the reveal and a trailing recovery.
		# Keep long separations and cinematic shots centered on the player.
		var gap := _catcher.global_position.z - point.z
		var extra := clampf(gap - 1.5, 0.0, 1.6) * framing
		var wide := maxf(0.0, absf(difference) - 2.5) * framing
		var pullback := catcher_config.camera_warning_distance_offset * _warning_blend
		pullback += extra + profile.pursuit_pullback * _spread + wide
		_warning_pullback = move_toward(_warning_pullback, pullback, delta * 7.2)
	var tracking := _weight(profile.horizontal_response, delta)
	# Carry part of the measured lateral step into the follow anchor.
	# This keeps a fast change of direction off the hard framing limit.
	if not rebased:
		var diagonal := absf(travel.x) / maxf(.001, Vector2(travel.x, travel.z).length())
		_anchor.x += travel.x * lerpf(.68, .78, diagonal)
	_anchor.x = lerpf(_anchor.x, lateral, tracking)
	# Keep the trailing palm inside a narrow portrait frame under beams.
	# Ease the lateral limit in during the drop and out as the runner rises.
	var roll := _runner != null and _runner.state in [Player.State.AIR_ROLL_PREPARE, Player.State.GROUND_ROLL]
	if roll and not _rolling:
		# At the apex the framing guard can lift the lens above the follow
		# anchor. Begin the descent from the actual shot.
		_anchor.y = maxf(_anchor.y, global_position.y + _clearance_drop + profile.dash_drop * _dash)
	_rolling = roll
	# Rise together with the body. The spring eases in and out of each move.
	var sliding := _runner != null and not roll and _runner.body_height() < 1.1
	_follow_slide(1.0 if sliding else 0.0, delta)
	var limit := lerpf(profile.maximum_lateral_offset, minf(.145, profile.maximum_lateral_offset), _slide_framing)
	limit = lerpf(limit, profile.pursuit_reach, _spread)
	_anchor.x = clampf(_anchor.x, point.x - limit, point.x + limit)
	_update_ground(point)
	# Keep Dash independent of the ordinary pace lens, even at the speed cap.
	var cinematic := _runner and (_runner.approach or _runner.transition or _landing_left > 0)
	var boost := _visual.dash_weight if _visual and not reduced_motion and not cinematic else 0.0
	_dash = lerpf(_dash, boost, _weight(profile.dash_response, delta))
	_blend_shot(delta)
	var pace := smoothstep(profile.cruising_speed, profile.maximum_fov_speed, _runner.running_speed) if _runner else 0.0
	var height := profile.camera_height + _offset.x + profile.fast_height * pace + catcher_config.camera_warning_height_offset * _warning_blend
	var distance := profile.camera_distance + _offset.y + _warning_pullback
	distance += profile.slide_pullback * _slide_framing + profile.dash_pullback * _dash
	var jump := clampf((point.y - _ground_height) * profile.jump_tracking, 0.0, profile.maximum_jump_rise)
	# The compact roll needs no slide pullback. Follow the roof as soon
	# as the dive starts, without inheriting the skeleton's pitch.
	if roll:
		jump = 0.0
	var center := _ground_height + jump
	var vertical_rate := 8.0 if roll else profile.vertical_response
	if _runner and _runner.transition:
		# There is no ground ray over the open gap. Track the physics anchor
		# through the drop and rise, leaving the skeleton free to rotate.
		center = point.y
		vertical_rate = profile.transition_response
		if _runner.transition.outcome == Player.RampMotion.Outcome.TRANSFER:
			# Track the changing roof height and let the jump read in frame.
			center = lerpf(_runner.transition.roof_line, point.y, profile.jump_tracking)
		elif _runner.transition.outcome == Player.RampMotion.Outcome.PERFECT:
			# Anchor the orbit to the continuous authored path, even on
			# a steep descent. No bone transforms enter the chase rig.
			_anchor.y += travel.y if not rebased else 0.0
	_anchor.y = lerpf(_anchor.y, center + height, _weight(vertical_rate, delta))
	var speed := maxf(0.0, -_body.velocity.z) if _body else 0.0
	if _runner and _runner.dash_drive > 0.0:
		speed = _runner.running_speed
	var momentum := clampf(inverse_lerp(profile.cruising_speed, maxf(profile.cruising_speed + .1, profile.maximum_fov_speed), speed), 0.0, 1.0)
	if reduced_motion:
		momentum = 0.0
	var warning_fov := 0.0 if reduced_motion else catcher_config.camera_warning_fov_offset * _warning_blend
	var baseline := profile.base_fov + momentum * profile.speed_fov_increase + warning_fov
	_pace_fov = lerpf(_pace_fov, baseline, _weight(profile.fov_response, delta))
	fov = _pace_fov + profile.dash_fov * _dash + _lens.z
	# Keep pitch in step with the smoothed chase height when pace changes.
	_tilt_pace = lerpf(_tilt_pace, pace, _weight(profile.vertical_response, delta))
	var tilt := profile.downward_tilt + _offset.z + profile.fast_tilt * _tilt_pace + profile.warning_tilt * _warning_blend
	var glide := 0.0 if reduced_motion else _slide_framing
	var yaw := rad_to_deg(atan2(_lens.y, distance))
	rotation_degrees = Vector3(-tilt + profile.dash_tilt_relief * _dash + profile.slide_tilt_relief * glide, yaw, 0)
	var goal := _anchor + Vector3.BACK * distance - Vector3.UP * (profile.dash_drop * _dash + profile.slide_drop * glide)
	goal.x += _lens.x
	distance = Vector2(distance, _lens.x).length()
	_hit_phase = minf(1.0, _hit_phase + delta / impact_seconds)
	if reduced_motion:
		_stride = Vector3.ZERO
	else:
		var stride := _stride_offset(delta, momentum)
		goal.x += stride.x
		goal.y += stride.y
		rotation.z = stride.z
		goal.y -= _hit_strength * smoothstep(0, .25, _hit_phase) * (1.0 - smoothstep(.25, 1, _hit_phase))
	_dip_phase = minf(1.0, _dip_phase + delta / landing_duration)
	if not reduced_motion:
		goal.y -= _dip_strength * smoothstep(0, .32, _dip_phase) * (1.0 - smoothstep(.32, 1, _dip_phase))
	goal.y = _frame_height(goal.y, distance, point)
	var pivot := Vector3(lerpf(_anchor.x, point.x, _ledge_focus), point.y + .22, point.z)
	var fraction := _clear_fraction(pivot, goal)
	if fraction < .98 and _catcher and _catcher.warning_active():
		if _clear_trailing_obstruction(pivot, goal, fraction):
			fraction = _clear_fraction(pivot, goal)
	var low_goal := goal
	low_goal.y = _frame_height(_ground_height + low_clearance_height, distance, point)
	var lower_for_clearance := false
	if fraction < .98:
		lower_for_clearance = _clear_fraction(pivot, low_goal) > fraction + .05
	if _body and obstruction_lookahead > 0.0:
		var anticipation := Vector3(0, 0, maxf(-5.0, _body.velocity.z * obstruction_lookahead))
		var future_fraction := _clear_fraction(pivot + anticipation, goal + anticipation)
		if future_fraction < .98:
			lower_for_clearance = lower_for_clearance or _clear_fraction(pivot + anticipation, low_goal + anticipation) > future_fraction + .05
		# Bridge the gap between the predictive and current sweeps so the
		# camera stays under the same beam until the lens has passed it.
		if not lower_for_clearance and _clearance_drop > .01:
			var mid := anticipation * .5
			var midway := _clear_fraction(pivot + mid, goal + mid)
			lower_for_clearance = midway < .98 and _clear_fraction(pivot + mid, low_goal + mid) > midway + .05
	# Anticipate a beam before the camera reaches it. Lowering is only used if
	# that path has more clearance, not simply because the player is sliding.
	var desired_drop := maxf(0.0, goal.y - low_goal.y) if lower_for_clearance else 0.0
	var response := obstruction_response if desired_drop > _clearance_drop else clearance_response
	# A higher chase angle needs more travel. Limit the first step under a beam
	# while retaining the sphere sweep below for immediate obstacle clearance.
	var eased_drop := lerpf(_clearance_drop, desired_drop, _weight(response, delta))
	_clearance_drop = minf(eased_drop, _clearance_drop + clearance_drop_speed * delta)
	goal.y = _frame_height(goal.y - _clearance_drop, distance, point)
	if _clearance_drop > .001:
		fraction = _clear_fraction(pivot, goal)
	# Obstruction moves inward immediately for safety; release is damped.
	_arm_fraction = fraction if fraction < _arm_fraction else lerpf(_arm_fraction, fraction, _weight(clearance_response, delta))
	var resolved := pivot.lerp(goal, _arm_fraction)
	global_position = resolved


# Exact critically damped step, identical in feel at 30 and 60 Hz.
func _follow_slide(goal: float, delta: float) -> void:
	var omega := 4.0 / profile.slide_response_seconds
	var offset := _slide_framing - goal
	var carry := (_slide_velocity + omega * offset) * delta
	var decay := exp(-omega * delta)
	_slide_velocity = (_slide_velocity - omega * carry) * decay
	_slide_framing = clampf(goal + (offset + carry) * decay, 0.0, 1.0)


# Follow weight transfer with a short lag. Filter the offset itself so
# switching support legs after a stunt never snaps the camera sideways.
func _stride_offset(delta: float, momentum: float) -> Vector3:
	var offset := Vector3.ZERO
	if _visual and _visual.is_striding() and _runner.is_on_floor() and not _runner.reacting:
		var length := _visual.playback.get_current_length()
		var angle := TAU * _visual.playback.get_current_play_position() / maxf(.001, length)
		# Favor the tracking anchor over shoulder sway during a hard cut.
		var cut := smoothstep(0.0, _runner.movement.lane_pace(_runner.lane_width), absf(_runner.velocity.x))
		var drive := (1.0 - .25 * momentum) * (1.0 - .40 * cut)
		var sway := -(cos(angle - .48) + .10 * sin(2.0 * angle)) * drive
		offset.x = profile.stride_sway * sway
		offset.y = -cos(2.0 * angle - 1.24) * profile.stride_bob * drive
		offset.z = deg_to_rad(profile.stride_roll_degrees) * sway
	_stride = _stride.lerp(offset, _weight(26.0, delta))
	return _stride


func _on_bypass(body: PhysicsBody3D) -> void:
	# Dash and Shield pass through solid walls. Keep the collision exception
	# local to the camera and clear the visual before it fills the lens.
	_bypassed.append(body)
	body.hide()


## A row can stay solid behind the player for the catcher. If that row
## intercepts the warning lens, hide only the obstructing mesh until the
## camera passes. Neither character receives a collision exception.
func _clear_trailing_obstruction(pivot: Vector3, goal: Vector3, fraction: float) -> bool:
	_query.transform = Transform3D(Basis.IDENTITY, pivot.lerp(goal, fraction + .01))
	_query.motion = Vector3.ZERO
	var changed := false
	for hit in get_world_3d().direct_space_state.intersect_shape(_query, 3):
		var body := hit.collider as PhysicsBody3D
		if body and body.is_in_group(&"hazard") and body.global_position.z > pivot.z + .5:
			_on_bypass(body)
			changed = true
	if changed:
		_sync_recovery_exclude()
	return changed


func _sync_recovery_exclude() -> void:
	if _body == null:
		return
	var exclude: Array[RID] = [_body.get_rid()]
	var recovery := _runner.get_node_or_null("Recovery") if _runner else null
	if recovery and recovery.active and recovery.plan and is_instance_valid(recovery.plan.body):
		_recovery_body = recovery.plan.body
	# Reuse the same sweep exclusion for a vault. Leave the hurdle visible
	# and solid while the camera travels over it after the runner lands.
	if _runner and _runner.vault and is_instance_valid(_runner.vault.target):
		_recovery_body = _runner.vault.target.obstacle
	if is_instance_valid(_recovery_body):
		# Keep the recovered obstacle out of the camera sweep until the chase
		# camera has moved past it. Releasing exclusion on the finish frame snaps.
		if global_position.z < _recovery_body.global_position.z - 1.2:
			_recovery_body = null
		else:
			exclude.append(_recovery_body.get_rid())
	for i in range(_bypassed.size() - 1, -1, -1):
		var body := _bypassed[i]
		if not is_instance_valid(body):
			_bypassed.remove_at(i)
		elif global_position.z < body.global_position.z - 1.2:
			if body.collision_layer & camera_collision_mask:
				body.show()
			_bypassed.remove_at(i)
		else:
			exclude.append(body.get_rid())
	_query.exclude = exclude


func _update_warning_blend(delta: float) -> void:
	var warning := _catcher != null and _catcher.state != Catcher.RunState.SAFE
	var duration := maxf(.05, catcher_config.camera_transition_duration)
	_warning_time = move_toward(_warning_time, float(warning), delta / duration)
	_warning_blend = smoothstep(0.0, 1.0, _warning_time)


func _weight(response: float, delta: float) -> float:
	return 1.0 - exp(-response * delta)


func _update_ground(point: Vector3) -> void:
	_ground_query.collision_mask = ground_collision_mask
	_ground_query.from = point + Vector3.UP * .12
	_ground_query.to = point + Vector3.DOWN * 24.0
	var hit := get_world_3d().direct_space_state.intersect_ray(_ground_query)
	if not hit.is_empty():
		_ground_height = (hit.position as Vector3).y


func _frame_height(height: float, distance: float, point: Vector3) -> float:
	# Guard the head and feet without changing pitch, rolling the horizon or
	# zooming on each jump. Reserve the lower HUD area as well as screen edges.
	var half_fov := deg_to_rad(fov * .5)
	var top_angle := atan(tan(half_fov) * (1.0 - profile.screen_margin * 2.0))
	# The tucked feet stay close to the pelvis. Leave enough room for
	# the damped anchor to settle after the body touches down.
	var bottom_limit := 1.0 - 2.0 * profile.bottom_margin
	var bottom_angle := atan(tan(half_fov) * (maxf(.64, bottom_limit) if _rolling else bottom_limit))
	# A low slide extends the trailing foot and arm towards the lens.
	var depth := maxf(.5, distance - (.10 if _rolling else lerpf(.25, .62, _slide_framing)))
	var height_limit := profile.character_height
	if _runner:
		# The collider stands instantly, but the head rises over SlideExit.
		var low := (_runner.sliding.shape as BoxShape3D).size.y
		height_limit = minf(lerpf(height_limit, low, _slide_framing), _runner.body_height())
	var minimum := point.y + height_limit - depth * tan(top_angle + rotation.x)
	var maximum := point.y + depth * tan(bottom_angle - rotation.x)
	return clampf(height, minimum, maxf(minimum, maximum))


func _clear_fraction(pivot: Vector3, goal: Vector3) -> float:
	_sphere.radius = collision_radius
	_query.collision_mask = camera_collision_mask
	_query.transform = Transform3D(Basis.IDENTITY, pivot)
	_query.motion = goal - pivot
	var fractions := get_world_3d().direct_space_state.cast_motion(_query)
	return fractions[0]


func _on_roof_contact(path: Player.RampMotion) -> void:
	if path.outcome == Player.RampMotion.Outcome.PERFECT:
		_landing_left = profile.landing_seconds


func _blend_shot(delta: float) -> void:
	var shot := _select_shot()
	var framing := Vector3.ZERO
	var lens := Vector3.ZERO
	var seconds := profile.sprint_return_seconds
	if shot and not reduced_motion:
		framing = Vector3(shot.height, shot.distance, shot.pitch)
		var side := _side * shot.horizontal_offset
		lens = Vector3(side, side * shot.aiming, shot.fov)
		seconds = shot.blend_seconds
		if context == &"BuildingApproach":
			var ramp := _runner.approach
			var distance := _runner.global_position.z - ramp.global_position.z
			var reveal := 1.0 - smoothstep(10, ramp.config.approach_distance, distance)
			framing *= reveal
			lens *= reveal
	var weight := _weight(3.0 / maxf(.05, seconds), delta)
	_offset = _offset.lerp(framing, weight)
	_lens = _lens.lerp(lens, weight)
	_landing_left = maxf(0, _landing_left - delta)


func _select_shot() -> Profile.Shot:
	if _catcher and _catcher.caught:
		context = &"Capture"
		return profile.capture
	if _runner and _runner.transition:
		var path := _runner.transition
		if path.outcome == Player.RampMotion.Outcome.CLIMB:
			context = &"Climb"
			_side = -1 if _runner.lane > 0 else 1
			return path.ramp.climb.shot
		if path.outcome == Player.RampMotion.Outcome.TRANSFER:
			context = &"Airborne"
			return null
		if path.outcome == Player.RampMotion.Outcome.MISSED:
			context = &"MissedJump"
			return profile.pursuit_fall if _catcher and _catcher.warning_active() else profile.miss
		if path.phase == Player.RampMotion.Phase.LAUNCH:
			context = &"BuildingTransition"
			return profile.launch
		if path.phase == Player.RampMotion.Phase.AIR_ROLL:
			if path.progress > .78:
				context = &"BuildingLanding"
				return profile.landing
			context = &"AirRoll"
			return profile.air_roll
		if path.phase == Player.RampMotion.Phase.AIRBORNE:
			context = &"Airborne"
			return profile.airborne
		context = &"LedgeRecovery"
		return profile.ledge
	if _runner and _runner.vault and vault_shot:
		context = &"SpeedVault"
		_side = -1 if _runner.lane > 0 else 1
		return vault_shot
	if _runner and _runner.state == Player.State.SLIDING and slide_shot:
		context = &"Slide"
		return slide_shot
	if _runner and _runner.approach:
		if _runner.phantom_dash_active:
			if context != &"BuildingDash":
				_side = -1.0 if _runner.lane < 0 else 1.0
			context = &"BuildingDash"
			return profile.ramp_dash
		context = &"BuildingApproach"
		return profile.ramp_approach
	if _landing_left > 0.0:
		context = &"BuildingLanding"
		return profile.landing
	context = &"Warning" if _warning_time > 0 else &"Sprint"
	if _dash > .01:
		context = &"PhantomDash"
	return null
