## Exercise the actual assembled block, including its loaded kit and collision bodies.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Course = preload("res://world/vertical/neighborhood.gd")
const Catcher = preload("res://features/catcher/catcher.gd")
const Motion = preload("res://features/parkour/ramp/ramp_motion.gd")
const BLOCK := preload("res://modes/raid/vertical_neighborhood.tscn")
var _scene := BLOCK
var failed := false
var outcomes: Array[int] = []


func _initialize() -> void:
	Raid.save_path = ""
	if "--ilaya" in OS.get_cmdline_user_args():
		_scene = load("res://modes/raid/ilaya.tscn") as PackedScene
	_run.call_deferred()


func _check(condition: bool, detail: String) -> void:
	if not condition:
		push_error(detail)
		failed = true


func _run() -> void:
	for hz in [30, 60]:
		Engine.physics_ticks_per_second = hz
		for outcome in [Motion.Outcome.PERFECT, Motion.Outcome.EARLY, Motion.Outcome.MISSED, Motion.Outcome.TRANSFER]:
			await _attempt(hz, outcome)
	quit(int(failed))


func _attempt(hz: int, outcome: Motion.Outcome) -> void:
	var label := "%d Hz %s" % [hz, Motion.Outcome.keys()[outcome]]
	var game := _scene.instantiate() as Raid
	root.add_child(game)
	var course := game.course as Course
	var player := game.runner
	var npc := game.get_node("Catcher") as Catcher
	var controller := game.get_node("Parkour") as ParkourController
	_check(game.loadout.path.is_empty() and course.chunks.is_empty(), label + " isolation")
	_check(course.links.size() == 5 and course.hazards.size() == 5, label + " connection count")
	if _scene != BLOCK:
		_check(course.district.infill.size() == 5, label + " lower frontages")
		var infill := course.district.infill[0]
		var height := infill.position.y
		infill.position.y += 12.0
		_check(not course._clear_crossing(course.links[0]), label + " raised frontage accepted")
		infill.position.y = height
	for link in course.links:
		_check(link.available() and absf(link.rise) > 2.5, label + " elevation")
		link.destination.position.y += .2
		_check(not link.available(), label + " invalid destination accepted")
		link.destination.position.y -= .2
	var service := course.hazards.front() as StaticBody3D
	var at := service.position
	service.position.z = course.links[0].position.z - .5
	_check(not course._clear_crossing(course.links[0]), label + " blocked transition accepted")
	service.position = at
	if outcome == Motion.Outcome.TRANSFER:
		controller.cooldowns[1] = 99
	outcomes.clear()
	player.ramp_completed.connect(func(path: Motion) -> void: outcomes.append(path.outcome))
	player.ramp_missed.connect(func() -> void: outcomes.append(Motion.Outcome.MISSED))
	var dash := false
	var jumped := false
	var changed := false
	var vault_input := false
	var slide_input := false
	var returned := false
	var seen := {}
	var player_contacts := {}
	var npc_contacts := {}
	var independent := false
	for tick in hz * 18:
		await physics_frame
		for actor: CharacterBody3D in [player, npc]:
			for hit in actor.get_slide_collision_count():
				var contact := actor.get_slide_collision(hit)
				if contact.get_normal().y > .95:
					var contacts := player_contacts if actor == player else npc_contacts
					contacts[contact.get_collider().name] = true
		if player.state == Runner.State.STOPPED:
			break
		seen[player.get_node("Visual").motion] = true
		var s := -player.position.z
		if player.transition and npc.movement.state != Catcher.Motion.State.AIRBORNE:
			independent = true
		if player.approach and not player.transition and outcome in [Motion.Outcome.PERFECT, Motion.Outcome.EARLY]:
			var left := (player.position.z - player.approach.global_position.z) / player.running_speed
			if left <= .78 and not dash:
				dash = controller.activate(1)
			if not jumped and left <= (.39 if outcome == Motion.Outcome.EARLY else .14):
				jumped = true
				player.command(&"jump")
		if outcome == Motion.Outcome.EARLY and s > 46 and not changed:
			player.command(&"move_left")
			changed = true
		if outcome == Motion.Outcome.TRANSFER:
			if s > 46 and not changed:
				player.command(&"move_right")
				changed = true
			if s > 86 and not slide_input:
				slide_input = true
				player.command(&"slide")
			if s > 122 and not returned:
				returned = true
				player.command(&"move_left")
		if s > 113.5 and not vault_input and player.lane == 0:
			player.command(&"jump")
			vault_input = true
	_check(outcomes == ([] if outcome == Motion.Outcome.TRANSFER else [outcome]), label + " wrong result " + str(outcomes))
	_check(npc.failures == int(outcome == Motion.Outcome.MISSED), label + " penalties " + str(npc.failures))
	_check(not npc.caught and independent, label + " pursuit")
	for key: String in Course.ROOFS:
		var name := key + "Body"
		_check(player_contacts.has(name) and npc_contacts.has(name), label + " missing landing on " + name)
	_check(absf(player.lane_origin + 4.5) < .01 and absf(npc.movement.lane_origin + 4.5) < .01, label + " local origin")
	_check(player.position.z <= -158 and player.state == Runner.State.STOPPED, label + " end " + str(player.position))
	if outcome == Motion.Outcome.PERFECT:
		_check(seen.has(&"CinematicAirRoll") and seen.has(&"speed_vault"), label + " missing clips " + str(seen.keys()))
	if outcome == Motion.Outcome.EARLY:
		_check(seen.has(&"LedgeHang") and seen.has(&"LedgePull"), label + " missing ledge clips")
	if outcome == Motion.Outcome.MISSED:
		_check(seen.has(&"MissedJump") and npc.warning_active(), label + " warning")
	if outcome == Motion.Outcome.TRANSFER:
		_check(seen.has(&"SlideSustain"), label + " shutter clearance")
	print(label, " runner ", player.position, " catcher ", npc.position, " results ", outcomes)
	game.free()
