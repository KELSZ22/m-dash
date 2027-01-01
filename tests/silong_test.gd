extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Course = preload("res://world/vertical/silong.gd")
const Pursuer = preload("res://features/catcher/catcher.gd")
const BLOCK = preload("res://modes/raid/silong.tscn")
const Motion = Runner.RampMotion
var failed := false
var scores: Dictionary[int, int] = {}


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)


func _run() -> void:
	for hz in [30, 60]:
		Engine.physics_ticks_per_second = hz
		await _controls(hz)
		for attempt in [Motion.Outcome.PERFECT, Motion.Outcome.EARLY, Motion.Outcome.MISSED]:
			await _play(hz, attempt)
			if failed:
				quit(1)
				return
	quit(0)


func _controls(hz: int) -> void:
	var game := BLOCK.instantiate() as Raid
	root.add_child(game)
	current_scene = game
	var player := game.runner
	await physics_frame
	await physics_frame
	game._on_command(&"move_right")
	game._on_command(&"jump")
	await physics_frame
	_check(player.lane == 1 and player.state == Runner.State.AIRBORNE, "Ordinary Jump or direction lost")
	for i in hz * 2:
		await physics_frame
		if player.state == Runner.State.CLIMB:
			break
	_check(player.state == Runner.State.CLIMB, "No automatic climb")
	var frozen := player.position
	game.get_node("Overlay/Loadout").open()
	for i in 4:
		await physics_frame
	_check(paused and player.position == frozen, "Pause moved player")
	game.get_node("Overlay/Loadout").close()
	await physics_frame
	_check(not paused and player.position != frozen, "Did not resume")
	game._on_command(&"restart")
	await scene_changed
	await physics_frame
	var restarted := current_scene as Raid
	_check(restarted.runner.lane == 0 and restarted.runner.transition == null and restarted.runner.position.z > -1, "Restart retained state")
	current_scene = null
	restarted.free()
	await process_frame


func _play(hz: int, attempt: Motion.Outcome) -> void:
	var game := BLOCK.instantiate() as Raid
	root.add_child(game)
	var course := game.course as Course
	var npc := game.get_node("Catcher") as Pursuer
	var player := game.runner
	var controller := game.get_node("Parkour") as ParkourController
	var seen := {}
	var contacts := [{}, {}]
	var events: Array[int] = []
	var independent := false
	var activated := false
	var jumped := false
	var vault := false
	var slide := false
	var last_slide := false
	var manual := false
	var npc_climbs := 0
	var climbing := false
	var view := game.get_node("FollowCamera") as Course.Camera
	player.ramp_completed.connect(func(path: Motion) -> void: events.append(path.outcome))
	player.ramp_missed.connect(func() -> void: events.append(Motion.Outcome.MISSED))
	_check(course.links.size() == 5 and game.loadout.path.is_empty(), "Invalid block")
	for link in course.links:
		_check(link.available(), "Invalid connection")
		if link.climb:
			link.destination.position.y += .25
			_check(not link.available(), "Detached wall accepted")
			link.destination.position.y -= .25
	for tick in hz * 22:
		await physics_frame
		if player.state == Runner.State.STOPPED:
			break
		var s := -player.position.z
		var motion: StringName = player.get_node("Visual").motion
		seen[motion] = true
		if OS.get_cmdline_user_args().has("--trace") and tick % 4 == 0:
			print(tick, " ", player.position, " ", motion, " ", view.context, " npc ", npc.position, " ", npc.movement.clip)
		for actor: CharacterBody3D in [player, npc]:
			for i in actor.get_slide_collision_count():
				var hit := actor.get_slide_collision(i)
				if hit.get_normal().y > .95:
					contacts[0 if actor == player else 1][hit.get_collider().name] = true
		if player.state == Runner.State.CLIMB:
			if player.transition and player.transition.progress <= 1.01 / (hz * Course.STEP.duration) and events.is_empty():
				_check((s < 14.46) == (attempt == Motion.Outcome.PERFECT), "Climb input window ignored")
			_check(player.transition != null and motion == &"Climb" and view.context == &"Climb", "Mixed climb state")
			if npc.movement.clip != motion:
				independent = true
		if motion == &"speed_vault":
			_check(view.context == &"SpeedVault", "Missing vault shot")
		if motion == &"SlideSustain":
			_check(view.context == &"Slide", "Missing slide shot")
		if npc.movement.clip == &"Climb" and player.state == Runner.State.CLIMB:
			_check(player.position.distance_to(npc.position) > .65, "Overlapping climb actors")
		if npc.movement.clip == &"Climb" and not climbing:
			npc_climbs += 1
		climbing = npc.movement.clip == &"Climb"
		if attempt == Motion.Outcome.PERFECT and not manual and s > 13.1:
			manual = true
			player.command(&"jump")
		if s > 27.4 and not vault:
			vault = true
			player.command(&"jump")
		if s > 57 and not slide:
			slide = true
			player.command(&"slide")
		if player.approach and not player.transition and attempt != Motion.Outcome.MISSED:
			var left := (player.position.z - player.approach.global_position.z) / player.running_speed
			if left <= .77 and not activated:
				activated = controller.activate(1)
			if left < (.39 if attempt == Motion.Outcome.EARLY else .14) and not jumped:
				jumped = true
				player.command(&"jump")
		if s > 162 and not last_slide:
			last_slide = true
			player.command(&"slide")
	print(hz, " Hz ", Motion.Outcome.keys()[attempt], " score ", controller.score.points,
		" penalties ", npc.failures, " independent climbs ", npc_climbs)
	_check(controller.score.points >= 3 * Course.STEP.style, "No climb score")
	if scores.has(attempt):
		_check(scores[attempt] == controller.score.points, "Score differs across tick rates")
	scores[attempt] = controller.score.points
	_check(events == [Motion.Outcome.CLIMB, Motion.Outcome.CLIMB, attempt, Motion.Outcome.CLIMB], "Wrong movement order")
	_check(npc_climbs == 3 and independent, "Missing independent climb")
	_check(player.position.z <= -179 and not npc.caught, "Incomplete run")
	_check(seen.has_all([&"Climb", &"speed_vault", &"SlideSustain"]), "Missing contextual clip")
	_check(seen.has(&"CinematicAirRoll") == (attempt == Motion.Outcome.PERFECT), "Wrong roll")
	_check(npc.failures == int(attempt == Motion.Outcome.MISSED), "Wrong penalty")
	for roof: String in course.roofs:
		for contact: Dictionary in contacts:
			_check(contact.has(roof + "Body"), "Missing roof " + roof)
	game.free()
	await process_frame
