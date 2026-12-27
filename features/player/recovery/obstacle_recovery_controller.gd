## Plans and drives one automatic obstacle recovery along a predefined path.
##
## Impact gates collisions and reports penalties. This node only validates space,
## supplies guided velocities and names the clip for the current phase. The
## obstacle stays solid, so the runner cannot be carried through it.
extends Node

const Player = preload("res://features/player/runner.gd")
const Definition = preload("obstacle_recovery.gd")
const DEFAULT = preload("definitions/high_wall.tres")
const SIDE = preload("definitions/side_obstacle.tres")

enum Phase { IDLE, IMPACT, RECOIL, DELAY, DROP, ENTRY, CROSS, EXIT }

signal recovery_started(category: Definition.Category, clip: StringName)
signal phase_changed(phase: Phase, clip: StringName)
## Completed is false when the path was abandoned and the obstacle released.
signal recovery_finished(category: Definition.Category, completed: bool)

const SKIN := .03
const DROP_SPEED := 7.0
const AIRBORNE_REBOUND := 1.7
const REDIRECT_CLIP_SECONDS := 14.0 / 30.0

class Plan:
	var body: PhysicsBody3D
	var definition: Definition
	var path: Definition.Path = Definition.Path.BREAK
	var clip: StringName
	var impact_clip: StringName
	var lane: int = 0
	var side_contact := false
	var contact_normal := Vector3.ZERO

@export_flags_3d_physics var hazard_mask: int = 2
@export_flags_3d_physics var floor_mask: int = 1
## Clear distance required beyond the contact in a redirect lane.
@export_range(1.0, 12.0) var redirect_lookahead: float = 5.0

var active := false
var phase: Phase = Phase.IDLE
var clip: StringName
## High-level animation state for this recovery, independent of the clip name.
var presentation: StringName = &"Run"
## Clip playback multiplier that keeps poses aligned with the path.
var clip_rate := 1.0
## Clip time to jump to when a phase was skipped. Negative means none.
var clip_start := -1.0
var plan: Plan
var _elapsed := 0.0
var _phase_elapsed := 0.0
var _floor := 0.0
var _start := Vector3.ZERO
var _speed := 0.0
var _box := BoxShape3D.new()
var _query := PhysicsShapeQueryParameters3D.new()

@onready var runner: Player = get_parent()


func _ready() -> void:
	_query.shape = _box
	_query.exclude = [runner.get_rid()]


static func definition_of(body: PhysicsBody3D) -> Definition:
	var data := body.get_meta(&"recovery") as Definition if body.has_meta(&"recovery") else null
	return data if data else DEFAULT


## Pure decision. It changes neither the runner nor the obstacle.
func make_plan(body: PhysicsBody3D, normal: Vector3) -> Plan:
	var result := Plan.new()
	result.body = body
	result.definition = definition_of(body)
	result.side_contact = absf(normal.x) > .55
	result.contact_normal = normal
	var path := result.definition.path
	if path == Definition.Path.BREAK:
		result.clip = result.definition.animation
		return result
	# Brushing a flank is a sideways mistake whatever the obstacle is.
	if result.side_contact:
		path = Definition.Path.REDIRECT
		result.definition = SIDE
	if path != Definition.Path.REDIRECT:
		result.path = path
		result.clip = result.definition.animation
		return result
	var lane := find_lane(body, normal.x if result.side_contact else 0.0)
	if lane == Player.NO_LANE:
		result.clip = result.definition.blocked_animation
		return result
	result.path = path
	result.lane = lane
	var left := lane * runner.lane_width < runner.global_position.x
	if result.definition.animation == &"HitSide":
		# These clips name the side that was struck, opposite the escape.
		result.clip = &"HitSideRight" if left else &"HitSideLeft"
	else:
		result.clip = StringName(String(result.definition.animation) + ("Left" if left else "Right"))
	return result


## Nearest open lane reachable without crossing solid geometry.
func find_lane(body: PhysicsBody3D, away: float = 0.0) -> int:
	var origin := runner.global_position
	var best := Player.NO_LANE
	var best_cost := INF
	for lane in range(-1, 2):
		var x := lane * runner.lane_width
		var offset := x - origin.x
		if absf(offset) > runner.lane_width * 1.2 or (away != 0.0 and offset * away < 0.0):
			continue
		if not _lane_open(origin, x):
			continue
		var cost := absf(offset)
		# From dead centre, favour the side the runner already leans towards,
		# then the middle of the course where both next moves remain open.
		var lean := signf(origin.x - body.global_position.x)
		if absf(origin.x - body.global_position.x) > .05:
			cost -= .05 * lean * signf(offset)
		cost += .01 * absi(lane)
		if cost < best_cost:
			best_cost = cost
			best = lane
	return best


func _lane_open(origin: Vector3, x: float) -> bool:
	var space := runner.get_world_3d().direct_space_state
	_query.collision_mask = hazard_mask
	# The destination corridor, including space to resume running.
	_box.size = Vector3(.76, 1.6, redirect_lookahead + .6)
	_query.motion = Vector3.ZERO
	_query.transform = Transform3D(Basis.IDENTITY,
		Vector3(x, origin.y + .9, origin.z - redirect_lookahead * .5))
	if not space.intersect_shape(_query, 1).is_empty():
		return false
	# The sideways sweep starts just clear of the face that was hit.
	_box.size = Vector3(.6, 1.6, .56)
	_query.transform.origin = Vector3(origin.x, origin.y + .9, origin.z + .06)
	_query.motion = Vector3(x - origin.x, 0, 0)
	if space.cast_motion(_query)[0] < 1.0:
		return false
	var ray := PhysicsRayQueryParameters3D.create(Vector3(x, origin.y + .3, origin.z - 1.0),
		Vector3(x, origin.y - 4.0, origin.z - 1.0), floor_mask)
	return not space.intersect_ray(ray).is_empty()


func start(next: Plan, speed_multiplier: float) -> void:
	plan = next
	active = true
	clip = plan.impact_clip if plan.impact_clip != &"" else plan.definition.impact_animation
	clip_rate = 1.0
	clip_start = -1.0
	_elapsed = 0.0
	_start = runner.global_position
	_floor = _floor_height()
	_speed = runner.movement.speed * speed_multiplier
	# Keep the current collision shape through impact so a failed slide still
	# reads as a standing hit, then compress or climb after the delay.
	runner.begin_guided(0.0)
	_enter(Phase.IMPACT)
	recovery_started.emit(plan.definition.category, clip)
	_drive(0.0)


func in_impact_sequence() -> bool:
	return active and phase in [Phase.IMPACT, Phase.RECOIL, Phase.DELAY]


func blend_seconds() -> float:
	if plan:
		return plan.definition.blend_seconds
	return .06


## Stop immediately without completing the path, for capture or shutdown.
func cancel() -> void:
	if active:
		_finish(false)
	presentation = &"Run"


func _lane_seconds(distance: float) -> float:
	# Short corrections stay brisk, but never exceed the full-lane pace.
	return plan.definition.lane_seconds * clampf(distance / runner.lane_width, .45, 1.0)


func _enter(next: Phase) -> void:
	phase = next
	_phase_elapsed = 0.0
	presentation = _presentation_for(next)
	phase_changed.emit(phase, clip)


func _presentation_for(current: Phase) -> StringName:
	match current:
		Phase.IMPACT:
			return &"ObstacleImpact"
		Phase.RECOIL:
			return &"ImpactRecoil"
		Phase.DELAY:
			return &"ImpactDelay"
		Phase.DROP, Phase.ENTRY, Phase.CROSS, Phase.EXIT:
			if plan == null:
				return &"Run"
			match plan.path:
				Definition.Path.UNDER:
					return &"CrouchRecovery"
				Definition.Path.OVER:
					return &"ClimbOverRecovery"
				Definition.Path.REDIRECT:
					return &"LaneRedirectRecovery"
				_:
					return &"ObstacleImpact"
		_:
			return &"Run"


## Called once per physics tick by Impact, before the runner moves.
func advance(delta: float) -> void:
	if not active:
		return
	_elapsed += delta
	_phase_elapsed += delta
	if not is_instance_valid(plan.body) or _elapsed > plan.definition.timeout_seconds:
		_abandon()
		return
	_drive(delta)


func _drive(delta: float) -> void:
	if phase in [Phase.IMPACT, Phase.RECOIL, Phase.DELAY]:
		_drive_impact()
		return
	match plan.path:
		Definition.Path.UNDER: _drive_under()
		Definition.Path.OVER: _drive_over(delta)
		Definition.Path.REDIRECT: _drive_redirect(delta)


func _drive_impact() -> void:
	var data := plan.definition
	var clip_length := .24
	match phase:
		Phase.IMPACT:
			# Reach the brace pose, then hold it through recoil and delay.
			clip_rate = (clip_length * .42) / maxf(data.impact_seconds, .04)
			var progress := clampf(_phase_elapsed / maxf(data.impact_seconds, .04), 0.0, 1.0)
			var forward := lerpf(_speed, 0.0, smoothstep(0.0, 1.0, progress))
			runner.guide = Vector3(_centring() * .35, NAN, -forward)
			if _phase_elapsed >= data.impact_seconds:
				_enter(Phase.RECOIL)
		Phase.RECOIL:
			clip_rate = 0.0
			runner.guide = Vector3(_centring() * .2, NAN, data.recoil_speed())
			if _phase_elapsed >= data.recoil_seconds:
				_enter(Phase.DELAY)
		Phase.DELAY:
			clip_rate = 0.0
			# Hold, and keep easing back if the contact is still overlapping.
			var clear := _contact_gap()
			var back := data.recoil_speed() * .35 if clear < .08 else 0.0
			runner.guide = Vector3(0.0, NAN, back)
			if _phase_elapsed >= data.delay_seconds and (clear >= .06 or _phase_elapsed >= data.delay_seconds + .08):
				_begin_path()


func _begin_path() -> void:
	_start = runner.global_position
	_floor = _floor_height()
	clip = plan.clip
	clip_rate = 1.0
	clip_start = -1.0
	if plan.path == Definition.Path.REDIRECT:
		var lane := find_lane(plan.body, plan.contact_normal.x if plan.side_contact else 0.0)
		if lane == Player.NO_LANE:
			if is_instance_valid(plan.body):
				runner.release_hazard(plan.body)
			_finish(false)
			return
		plan.lane = lane
		var left := lane * runner.lane_width < runner.global_position.x
		if plan.definition.animation == &"HitSide":
			plan.clip = &"HitSideRight" if left else &"HitSideLeft"
		elif plan.impact_clip in [&"HitSlide", &"HitAirborne"]:
			# Keep the airborne or sliding reaction through the redirect.
			plan.clip = plan.impact_clip
		else:
			plan.clip = StringName(String(plan.definition.animation) + ("Left" if left else "Right"))
		clip = plan.clip
		runner.lane = plan.lane
		runner.begin_guided(0.0)
		_enter(Phase.CROSS)
		var distance := absf(plan.lane * runner.lane_width - _start.x)
		var seconds := _lane_seconds(distance)
		if clip.begins_with("LaneRedirect"):
			clip_rate = REDIRECT_CLIP_SECONDS / (seconds + .06)
		return
	if plan.path != Definition.Path.REDIRECT:
		runner.lane = _lane_across()
	match plan.path:
		Definition.Path.UNDER:
			runner.begin_guided(plan.definition.body_height)
			if _start.y > _floor + .08:
				clip = plan.definition.animation
				_enter(Phase.DROP)
			else:
				_enter(Phase.ENTRY)
		Definition.Path.OVER:
			runner.begin_guided(plan.definition.body_height)
			if _start.y >= _top() - .06:
				clip_start = plan.definition.cross_mark
				_enter(Phase.CROSS)
			else:
				_enter(Phase.ENTRY)
		_:
			_finish(false)


func _drive_under() -> void:
	var data := plan.definition
	if phase == Phase.DROP:
		# Fall clear of the face before ducking. Raised knees need the room.
		runner.guide = Vector3(_centring(), -DROP_SPEED,
			data.rebound_speed * AIRBORNE_REBOUND * (1.0 - smoothstep(.05, .15, _phase_elapsed)))
		if not runner.is_on_floor() or _phase_elapsed == 0.0:
			return
		clip = data.animation
		_enter(Phase.ENTRY)
	if phase == Phase.ENTRY:
		clip_rate = data.cross_mark / data.entry_seconds
		if _phase_elapsed >= data.entry_seconds:
			clip_rate = _cross_rate()
			_enter(Phase.CROSS)
	if phase == Phase.CROSS and _passed():
		clip_rate = 1.0
		_enter(Phase.EXIT)
	if phase == Phase.EXIT and _phase_elapsed >= data.exit_seconds and runner.can_stand():
		_finish(true)
		return
	runner.guide = Vector3(_centring(), NAN, -_forward())


func _drive_over(delta: float) -> void:
	var data := plan.definition
	var lift := _top() + .025
	var height := lift
	if phase == Phase.ENTRY:
		clip_rate = data.cross_mark / data.entry_seconds
		var progress := clampf(_phase_elapsed / data.entry_seconds, 0.0, 1.0)
		# Quick push, then settle onto the top edge.
		height = lerpf(_start.y, lift, sin(progress * PI * .5))
		if progress >= 1.0:
			clip_rate = _cross_rate()
			_enter(Phase.CROSS)
	if phase == Phase.CROSS and _passed():
		clip_rate = 1.0
		_enter(Phase.EXIT)
	if phase == Phase.EXIT:
		var fall := _phase_elapsed / data.exit_seconds
		height = lerpf(lift, _floor, clampf(fall * fall, 0.0, 1.0))
		if runner.is_on_floor() and runner.global_position.y < _floor + .05:
			_finish(true)
			return
	var vertical := (height - runner.global_position.y) / maxf(delta, .0001) if delta > 0.0 else 0.0
	# Keep pressing down at touchdown so the floor contact is registered.
	if phase == Phase.EXIT and height <= _floor + .001:
		vertical = minf(vertical, -2.0)
	runner.guide = Vector3(_centring(), clampf(vertical, -14.0, 12.0), -_forward())


func _drive_redirect(delta: float) -> void:
	var target := plan.lane * runner.lane_width
	var distance := target - _start.x
	var seconds := _lane_seconds(absf(distance))
	var progress := clampf(_elapsed / seconds, 0.0, 1.0)
	var x := _start.x + distance * smoothstep(0.0, 1.0, progress)
	var lateral := (x - runner.global_position.x) / delta if delta > 0.0 else 0.0
	var forward := _speed
	if not plan.side_contact:
		if _flank_clear() and phase == Phase.CROSS:
			_enter(Phase.EXIT)
		# Cut across the face, then accelerate past the edge.
		if phase == Phase.CROSS:
			forward = _speed * .35 * smoothstep(0.0, .08, _phase_elapsed)
		else:
			forward = _speed * smoothstep(-.02, .12, _phase_elapsed)
	runner.guide = Vector3(clampf(lateral, -16.0, 16.0), NAN, -forward)
	if progress >= 1.0 and absf(target - runner.global_position.x) < .02:
		_finish(true)


func _forward() -> float:
	if phase != Phase.ENTRY:
		return _speed
	var progress := _phase_elapsed / plan.definition.entry_seconds
	# Recoil already happened. Ease from a stop into the recovery path.
	return lerpf(0.0, _speed, smoothstep(0.0, 1.0, progress))


func _cross_rate() -> float:
	var data := plan.definition
	var remaining := runner.global_position.z - _far_edge()
	return (data.exit_mark - data.cross_mark) * _speed / maxf(remaining, .1)


func _centring() -> float:
	# Finish on the lane centre so an off-centre hit leaves no lateral snap.
	var target := runner.lane * runner.lane_width
	return clampf((target - runner.global_position.x) * 8.0, -5.0, 5.0)


func _lane_across() -> int:
	var bounds := _bounds()
	var inset := minf(runner.half_width(), bounds.size.x * .5)
	var x := clampf(runner.global_position.x, bounds.position.x + inset, bounds.end.x - inset)
	return clampi(roundi(x / runner.lane_width), -1, 1)


func _bounds() -> AABB:
	var collision := plan.body.get_node_or_null("Collision") as CollisionShape3D
	if collision and collision.shape is BoxShape3D:
		var size := (collision.shape as BoxShape3D).size
		return AABB(collision.global_position - size * .5, size)
	return AABB(plan.body.global_position - Vector3(1, 0, .5), Vector3(2, 1, 1))


func _top() -> float:
	return _bounds().end.y


func _far_edge() -> float:
	return _bounds().position.z - runner.half_depth() - SKIN


func _passed() -> bool:
	return runner.global_position.z <= _far_edge()


func _flank_clear() -> bool:
	var bounds := _bounds()
	var x := runner.global_position.x
	var reach := runner.half_width() + SKIN
	return x >= bounds.end.x + reach or x <= bounds.position.x - reach or _passed()


func _contact_gap() -> float:
	if plan == null or not is_instance_valid(plan.body):
		return INF
	var bounds := _bounds()
	var face := bounds.end.z
	return runner.global_position.z - runner.half_depth() - face


func _floor_height() -> float:
	var from := runner.global_position + Vector3.UP * .1
	var ray := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 12.0, floor_mask)
	var hit := runner.get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit.position as Vector3).y if not hit.is_empty() else runner.global_position.y


func _abandon() -> void:
	# Last resort against deadlock: the original release-and-stagger behaviour.
	if is_instance_valid(plan.body):
		runner.release_hazard(plan.body)
	_finish(false)


func _finish(completed: bool) -> void:
	var category := plan.definition.category
	active = false
	phase = Phase.IDLE
	presentation = &"Accelerate" if completed else &"Run"
	plan = null
	clip_rate = 1.0
	runner.end_guided()
	recovery_finished.emit(category, completed)
