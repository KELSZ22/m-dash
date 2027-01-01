## Probe the live collision world across all lanes, including both lips.
extends SceneTree

const Planner = preload("res://world/chunks/route_planner.gd")
const COURSE = preload("res://world/chunks/default_course.tres")
const MOVEMENT = preload("res://features/player/default_movement.tres")
const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const Controller = preload("res://features/parkour/parkour_controller.gd")
enum Case { READY, UNEQUIPPED, LOW_ENERGY, COOLDOWN, ACTIVE, DISABLED, NARROW, INVALID, INVALID_RECOVERY, LEVEL, UPHILL, BLOCKED, LIVE_SOLID, INVALID_TIER, INVALID_SOURCE, MOVED_SLOT }
var failed := false


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	if not _plans():
		push_error("Unstable seed or unreserved approach and landing")
		return quit(1)
	for scenario in Case.values():
		await _probe(scenario)
	print("Gate and collision tests failed" if failed else "Building transition gate, roof geometry and 20,000 planned rows passed")
	quit(int(failed))


func _check(value: bool, scenario: Case, reason: String) -> void:
	if not value:
		push_error("%s: %s" % [Case.keys()[scenario], reason])
		failed = true


func _probe(scenario: Case) -> void:
	var game := MAIN.instantiate() as Raid
	root.add_child(game)
	var controller := game.get_node("Parkour") as Controller
	var chunks := game.course.chunks
	var source := chunks[2]
	var landing := chunks[3]
	var floor_shape := landing.get_node("RoofBody/Floor") as CollisionShape3D
	for chunk in chunks:
		chunk.row.hazards.fill(-1)
		chunk.row.ramp_candidate = chunk == source
		chunk.row.drop = chunk.ramp.config.drops[1]
		chunk.populate(chunk.row)
	match scenario:
		Case.UNEQUIPPED: controller.equip(1, null)
		Case.LOW_ENERGY: controller.energy = 0
		Case.COOLDOWN: controller.cooldowns[1] = 4
		Case.ACTIVE: controller.activate(2)
		Case.DISABLED: floor_shape.disabled = true
		Case.NARROW: (floor_shape.shape as BoxShape3D).size.x = 4
		Case.INVALID:
			source.ramp.config = source.ramp.config.duplicate()
			source.ramp.config.landing_depth = NAN
		Case.INVALID_RECOVERY:
			source.ramp.config = source.ramp.config.duplicate()
			source.ramp.config.pull_seconds = 0
		Case.LEVEL: source.row.drop = 0
		Case.UPHILL: source.row.drop = -3.1
		Case.BLOCKED: landing.row.hazards[0] = 0
		Case.LIVE_SOLID: landing.hazards[0].collision_layer = 2
		Case.INVALID_TIER: source.row.tier = -1
		Case.INVALID_SOURCE: source.get_node("RoofBody").position.x = 1.0
		Case.MOVED_SLOT:
			var dash := controller.slots[1]
			controller.equip(1, null)
			controller.equip(0, dash)
	for tick in 115:
		await physics_frame
		if tick == 90:
			controller.cooldowns[1] = 0
			controller.energy = 100
	var opened := scenario in [Case.READY, Case.MOVED_SLOT]
	_check(source.ramp.available() == opened and source.ramp.visible == opened, scenario, "gate")
	_check((game.runner.approach == source.ramp) == opened, scenario, "cue")
	_check((landing.position.y < -2) == opened, scenario, "destination height")
	var space := game.runner.get_world_3d().direct_space_state
	for x: float in [-3.9, -2.5, 0, 2.5, 3.9]:
		for offset: float in [1.0, -.1, -5, -9.9, -12, -15.9, -18]:
			if offset < -10 and scenario in [Case.DISABLED, Case.NARROW]:
				continue
			if scenario == Case.INVALID_SOURCE and offset > -10 and x < -3:
				continue
			var z := source.position.z + offset
			var query := PhysicsRayQueryParameters3D.create(Vector3(x, 5, z), Vector3(x, -10, z), 1, [game.runner.get_rid()])
			var hit := space.intersect_ray(query)
			_check(hit.is_empty() == (opened and offset < 0 and offset > -16), scenario, "floor at %s" % Vector2(x, offset))
			if opened and offset == 1:
				_check(not hit.is_empty() and absf(hit.position.y) < .01, scenario, "source roof must stay level")
	if scenario == Case.READY:
		var visual := game.runner.get_node("Visual")
		_check(visual.supports_ramp(), scenario, "clips missing")
		visual.motion_library.remove_animation(&"LedgePull")
		_check(not visual.supports_ramp(), scenario, "missing pull-up allowed")
	source.populate(source.row)
	_check(not source.ramp.visible and not source.ramp.approach.monitoring and
			source.get_node("RoofBody/Floor").shape.size.z == Planner.Profile.LENGTH, scenario, "pool reset")
	game.free()
	await process_frame


func _plans() -> bool:
	var variants := {}
	for i in 20:
		var source := Planner.new(COURSE, i, MOVEMENT)
		var replay := Planner.new(COURSE, i, MOVEMENT)
		var previous: Planner.Row
		for j in 1000:
			var row := source.next()
			var other := replay.next()
			if row.ramp_candidate != other.ramp_candidate or row.drop != other.drop:
				return false
			if previous and previous.ramp_candidate and (row.ramp_candidate or row.hazards.count(-1) != 3):
				return false
			if row.ramp_candidate:
				if not previous or previous.hazards.count(-1) != 3 or row.hazards.count(-1) != 3:
					return false
				if row.drop <= 0 or not Planner.RAMP.drops.has(row.drop):
					return false
				variants[row.drop] = true
			previous = row
	return variants.size() == Planner.RAMP.drops.size()
