## godot --headless --fixed-fps 60 --script tests/sampayan_test.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Course = preload("res://world/vertical/sampayan.gd")
const Block = preload("res://modes/raid/sampayan.tscn")
const Catcher = preload("res://features/catcher/catcher.gd")
const Motion = Runner.RampMotion
enum Route { CENTER, BYPASS, MISS }
var failed := false


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failed = true


func _run() -> void:
	_neighborhood()
	for hz in [30, 60]:
		Engine.physics_ticks_per_second = hz
		for route: Route in [Route.CENTER, Route.BYPASS, Route.MISS]:
			await _play(hz, route)
	quit(int(failed))


func _neighborhood() -> void:
	var plan: Dictionary = Course.PLAN.data
	var homes := 0
	var low := 0
	var metal := 0
	var stores := 0
	var types := {}
	for p: Array in plan.placements:
		if not plan.homes.has(p[0]):
			continue
		var shape: Array = plan.homes[p[0]]
		homes += 1
		low += int(shape[2] <= 2)
		metal += int(shape[3] != "court")
		stores += int(shape[3] == "store")
		types[p[0]] = true
	_check(types.size() >= 16 and low > .68 * homes and metal > .7 * homes and stores < .1 * homes,
		"Residential mix lost")
	print(homes, " addresses, ", low, " low-rise, ", metal, " pitched roofs, ", stores, " shops")


func _play(hz: int, route: Route) -> void:
	var game := Block.instantiate() as Raid
	root.add_child(game)
	var course := game.course as Course
	var runner := game.runner
	var npc := game.get_node("Catcher") as Catcher
	var skills := game.get_node("Parkour") as ParkourController
	var events: Array[int] = []
	var in_transition := false
	var seen := {}
	var independent := false
	var dash := false
	var jump := false
	var sprint := 0
	var frames := 0
	var contacts := {}
	var commands := {34.0: &"jump", 121.0: &"slide", 238.0: &"jump"}
	if route == Route.BYPASS:
		commands = {22.0: &"move_left", 138.0: &"move_right", 226.0: &"move_left"}
		_check(skills.equip(1, null), "Unequip dash for the alternate route")
	# Automatic transfers intentionally do not emit the style reward signal.
	# Sample the actual motion so all routes use the same event counter.
	_check(game.preview_only and game.loadout.path.is_empty(), "Preview must not save")
	_check(course.links.size() == 2 and course.hazards.size() == 6, "Unexpected layout")
	for link in course.links:
		_check(link.available() and not link.is_automatic(), "Unplanned automatic gap")
	for tick in hz * 26:
		await physics_frame
		if runner.state == Runner.State.STOPPED:
			break
		if runner.transition and not in_transition:
			events.append(runner.transition.outcome)
		in_transition = runner.transition != null
		frames += 1
		var s := -runner.position.z
		var motion: StringName = runner.get_node("Visual").motion
		seen[motion] = true
		if motion == &"Run" and runner.is_on_floor():
			sprint += 1
		if npc.movement.clip == &"Climb" and runner.state != Runner.State.CLIMB:
			independent = true
		for i in npc.get_slide_collision_count():
			var hit := npc.get_slide_collision(i)
			if hit.get_normal().y > .95:
				contacts[hit.get_collider().name] = true
		if not commands.is_empty():
			var mark: float = commands.keys()[0]
			var action: StringName = commands[mark]
			var lead := .29 if action == &"slide" else .32
			if s >= mark - runner.running_speed * lead:
				runner.command(action)
				commands.erase(mark)
		if runner.approach and not runner.transition:
			_check(s >= 148, "Skills reserved before the cue")
			var left := (runner.position.z - runner.approach.global_position.z) / runner.running_speed
			if route == Route.CENTER:
				if left <= .76 and not dash:
					dash = skills.activate(1)
				if left <= .14 and not jump:
					runner.command(&"jump")
					jump = true
	var fraction := float(sprint) / maxi(1, frames)
	print(hz, " Hz ", Route.keys()[route], " run ", snappedf(100 * fraction, .1), "% end ",
		-runner.position.z, " events ", events, " penalties ", npc.failures, " clips ", seen.keys())
	_check(runner.position.z <= -280 and not npc.caught, "Incomplete run")
	_check(npc.failures == int(route == Route.MISS), "Unexpected penalty count")
	_check(fraction >= .75, "Too little grounded sprint time")
	_check(independent and contacts.has_all([&"LiwaywayBody", &"SampaguitaBody", &"AmihanBody"]),
		"Independent catcher must reach all three terraces")
	var expected := [Motion.Outcome.PERFECT, Motion.Outcome.TRANSFER, Motion.Outcome.MISSED]
	_check(events == [Motion.Outcome.CLIMB, expected[route]], "Wrong event sequence")
	if route == Route.CENTER:
		_check(dash and seen.has_all([&"Climb", &"speed_vault", &"SlideSustain", &"CinematicAirRoll", &"JumpRise", &"DashSustain"]),
			"Missing contextual clip")
	if route == Route.BYPASS:
		_check(not jump and not seen.has(&"speed_vault"), "Lane route should require no jump presses")
	game.free()
	await process_frame
