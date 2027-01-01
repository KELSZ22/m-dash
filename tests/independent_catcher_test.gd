## Run with --headless --fixed-fps 30 or 60. Exercise both physics rates.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const Catcher = preload("res://features/catcher/catcher.gd")
const State = Catcher.Motion.State
const WALL = preload("res://world/obstacles/wall.tscn")
const BEAM = preload("res://world/obstacles/lane_beam.tscn")
const HURDLE = preload("res://world/obstacles/lane_hurdle.tscn")
var failed := false
var game: Raid
var npc: Catcher
var hits: Array[PhysicsBody3D] = []
var hz: int


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		push_error("%d Hz %s at %s, player %s, state %s" % [hz, label, npc.position,
			game.runner.position, State.keys()[npc.movement.state]])
		failed = true


func _start(fast := false) -> void:
	if game:
		game.free()
	game = MAIN.instantiate() as Raid
	game.preview_distance = 10000 if fast else 0
	root.add_child(game)
	npc = game.get_node("Catcher")
	hits.clear()
	npc.movement.obstacle_hit.connect(func(body: PhysicsBody3D) -> void: hits.append(body))
	for chunk in game.course.chunks:
		chunk.clear_row()
		chunk.row.hazards.fill(-1)
		chunk.row.ramp_candidate = false
	# Isolate the NPC's response to actual live solids.
	game.runner.collision_mask = 1
	game.runner.get_node("Impact").penalty.emit(&"Test", 1.0)


func _run() -> void:
	await physics_frame
	for rate: int in [30, 60]:
		hz = rate
		Engine.physics_ticks_per_second = hz
		# Let the old fixed step drain before comparing two fresh runs.
		await process_frame
		await physics_frame
		var reference := await _sample(false)
		var altered := await _sample(true)
		for i in reference.size():
			# Jolt can round forward travel differently on touchdown.
			var diff := (reference[i] - altered[i]).abs()
			_check(diff.x == 0 and diff.y <= 1 and diff.z == 0, "Unnecessary jumps and slides changed the pursuit")
		for fast in [false, true]:
			await _follow(fast)
			await _course(fast)
			await _pressure(fast)
			for scene: PackedScene in [WALL, HURDLE, BEAM]:
				await _late_contact(scene, fast)
		print("Completed pursuit scenarios at ", hz, " Hz")
	game.free()
	quit(int(failed))


func _sample(with_inputs: bool) -> Array[Vector3i]:
	_start()
	var trace: Array[Vector3i] = []
	for tick in hz * 2:
		await physics_frame
		if with_inputs:
			if tick == 3:
				game.runner.command(&"jump")
			if tick == hz:
				game.runner.command(&"slide")
		_check(npc.tree.playback != npc.visual.playback, "Separate playback")
		_check(npc.movement.lane == 0 and npc.movement.clip == &"PressureSprint", "Unnecessary maneuver")
		trace.append(Vector3i(npc.movement.state, roundi(npc.position.z * 100), roundi(npc.position.y * 100)))
	return trace


func _follow(fast: bool) -> void:
	_start(fast)
	var camera := game.get_node("FollowCamera") as Camera3D
	for tick in hz:
		await physics_frame
	game.runner.command(&"move_left")
	await physics_frame
	_check(npc.movement.lane == 0, "Mirrored a lane command")
	var lanes := [0]
	var framed := false
	for tick in hz * 2:
		await physics_frame
		if tick == hz:
			game.runner.command(&"move_right")
			game.runner.command(&"move_right")
		if npc.movement.lane != lanes.back():
			lanes.append(npc.movement.lane)
		if absf(game.runner.position.x - npc.position.x) > 2.0:
			framed = framed or (camera.is_position_in_frustum(npc.position + Vector3.UP)
				and camera.is_position_in_frustum(game.runner.position + Vector3.UP))
		_check(npc.position.z > game.runner.position.z and npc.warning_active(), "Proximity triggered capture")
	_check(framed and lanes == [0, -1, 0, 1], "Different-lane framing or transitions %s" % [lanes])
	_check(absf(npc.position.x - game.runner.lane_width) < .02, "Never regained player lane")


func _course(fast: bool) -> void:
	_start(fast)
	var chunks := game.course.chunks
	# First a detour, then a hurdle and beam in the preferred lane.
	for i in 3:
		var chunk := chunks[0 if i == 0 else i + 1]
		chunk.row.hazards[1] = i
		chunk.populate(chunk.row)
	var source := chunks[5]
	source.row.ramp_candidate = true
	source.row.drop = source.ramp.config.drops[1]
	source.populate(source.row)
	var detour := false
	var vaulted := false
	var slid := false
	var launched := false
	var landed := false
	var previous := npc.position
	var last_speed := 0.0
	for tick in hz * 10:
		await physics_frame
		var speed := npc.movement.speed
		_check(speed <= npc.config.maximum_speed and speed <= last_speed + npc.config.acceleration / hz + .001,
			"Unbounded acceleration")
		_check(previous.z - npc.position.z < npc.config.maximum_speed / hz + .02, "Forward teleport")
		last_speed = speed
		previous = npc.position
		if absf(npc.position.z + 16) < .65:
			detour = absf(npc.position.x) > 2 and chunks[0].hazards[0].collision_layer == 2
		if absf(npc.position.z + 56) < .65:
			vaulted = npc.position.y > .86 and npc.movement.lane == 0
		if absf(npc.position.z + 76) < .65:
			slid = npc.get_node("Standing").disabled and npc.movement.clip == &"SlideSustain"
		if npc.movement.state == State.BUILDING_TRANSITION:
			launched = true
		if launched and npc.movement.state == State.LANDING:
			landed = npc.is_on_floor() and absf(npc.position.y - source.ramp.rise) < .03
			break
	_check(detour and vaulted and slid and hits.is_empty(), "Detour %s hurdle %s beam %s hits %d" % [
		detour, vaulted, slid, hits.size()])
	_check(landed, "Missing independent ramp launch or physical landing")


func _pressure(fast: bool) -> void:
	_start(fast)
	var penalty := game.runner.get_node("Impact")
	penalty.penalty.emit(&"Duplicate", 1.0)
	_check(npc.failures == 1 and npc.warning_active(), "Duplicate penalty captured the runner")
	for tick in hz * 2:
		await physics_frame
	var before := npc.gap
	_check(game.get_node("Parkour").activate(1), "Phantom Dash unavailable")
	var retreat := false
	for tick in hz:
		await physics_frame
		retreat = retreat or npc.movement.state == State.LOSING_DISTANCE
	_check(retreat and npc.state == Catcher.RunState.SAFE and npc.movement.state == State.INACTIVE
		and npc.position.z - game.runner.position.z > before, "Dash failed to separate the characters")
	penalty.penalty.emit(&"First", 1.0)
	var last_progress := 0.0
	for tick in hz * 9:
		await physics_frame
		if not npc.warning_active():
			break
		last_progress = npc.recovery_progress
	_check(npc.state == Catcher.RunState.SAFE and not npc.caught and last_progress >= 99.0
		and last_progress < 100.0, "100 m failed to restore safety")

	_start(fast)
	for tick in hz * 2:
		await physics_frame
	game.runner.get_node("Impact").penalty.emit(&"Second", 1.0)
	var previous := npc.position
	for tick in hz:
		await physics_frame
		_check(previous.distance_to(npc.position) <= npc.config.maximum_speed / hz + .01, "Capture teleport")
		previous = npc.position
	_check(npc.caught and npc.movement.state == State.CAPTURE and npc.movement.clip == &"Tag"
		and npc.position.z > game.runner.position.z, "Missing bounded capture")


func _late_contact(scene: PackedScene, fast: bool) -> void:
	_start(fast)
	for tick in hz:
		await physics_frame
	var body := scene.instantiate() as StaticBody3D
	body.position = npc.position + Vector3.FORWARD * .95
	game.add_child(body)
	var seen: Array[StringName] = []
	var impact := false
	var recovering := false
	for tick in hz * 2:
		await physics_frame
		var clip := npc.movement.clip
		if seen.is_empty() or seen.back() != clip:
			seen.append(clip)
		if npc.movement.state == State.IMPACT:
			var camera := game.get_node("FollowCamera") as Camera3D
			_check(camera.is_position_in_frustum(game.runner.position + Vector3.UP),
				"Trailing obstacle pushed camera inside player")
			impact = npc.movement.speed < 1.0 and npc.position.z > body.position.z
		if npc.movement.state == State.RECOVERY:
			recovering = npc.movement.speed < game.difficulty.speed
		if absf(npc.position.z - body.position.z) < .6:
			_check(absf(npc.position.x) >= 1.39 or npc.position.y >= .84
				or npc.get_node("Standing").disabled, "Crossed a solid")
		_check(npc.get_collision_exceptions().is_empty() and npc.collision_mask == 19, "Collision immunity")
	var recovery := &"ClimbOverRecovery" if scene == HURDLE else &"CrouchRecovery"
	var correct := seen.has(recovery)
	if scene == WALL:
		correct = seen.has(&"LaneRedirectLeft") or seen.has(&"LaneRedirectRight")
	_check(impact and recovering and hits == [body] and seen.count(&"HitBrace") == 1 and correct,
		"Impact or recovery %s %s" % [scene.resource_path, seen])
	_check(npc.position.z < body.position.z - 6 and npc.movement.state == State.PURSUIT
		and npc.movement.lane == 0 and not npc.get_node("Standing").disabled, "Did not resume pursuit")
	_check(npc.failures == 1 and npc.warning_active(), "Catcher impact counted against player")
