extends SceneTree

const MAIN = preload("res://modes/raid/main.tscn")
const Raid = preload("res://modes/raid/raid_run.gd")
const Profile = preload("res://world/chunks/default_course.tres")
const Planner = preload("res://world/chunks/route_planner.gd")
const Movement = preload("res://features/player/movement_config.gd")
const Player = preload("res://features/player/runner.gd")
const WALL = preload("res://world/obstacles/wall.tscn")
const ROWS := 1200


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _fail(label: String) -> void:
	push_error(label)
	quit(1)


func _plans() -> bool:
	var movement := Movement.new()
	var early := 0
	var late := 0
	var variants := {}
	for course_seed in 100:
		var a := Planner.new(Profile, course_seed, movement)
		var b := Planner.new(Profile, course_seed, movement)
		var previous := 0
		for index in 200:
			var row := a.next()
			var replay := b.next()
			if row.lane != replay.lane or row.roof != replay.roof or row.hazards != replay.hazards:
				return false
			if not Planner.reachable(previous, row.lane, movement) or row.hazards[row.lane + 1] != -1:
				return false
			if index == 0:
				variants[Vector2i(row.lane, row.roof)] = true
			if row.hazards.count(-1) == 1:
				if index < 10:
					early += 1
				elif index >= 190:
					late += 1
			previous = row.lane
	movement.speed = 25
	movement.lane_speed = 20
	var fast := Planner.new(Profile, 123, movement)
	if fast.next().lane != 0:
		return false
	movement.lane_speed = 1
	var slow := Planner.new(Profile, 123, movement)
	for index in 100:
		if slow.next().lane != 0:
			return false
	return late > early and variants.size() > 1


func _run() -> void:
	if not _plans():
		return _fail("Seed replay, progression or route validation")
	print("20,000 rows validated and replayed")
	var game := MAIN.instantiate() as Raid
	root.add_child(game)
	current_scene = game
	for tick in 140:
		await physics_frame
	var catcher := game.get_node("Catcher") as Node3D
	if game.runner.state == Player.State.STOPPED or catcher.get("caught"):
		return _fail("Opening wall should warn without ending Raid")
	if game.runner.position.z > -13 or not is_equal_approx(game.runner.stumble_scale, 1.0):
		return _fail("Runner did not resume after impact")
	paused = true
	var frozen := catcher.position
	var frozen_progress: float = catcher.get("recovery_progress")
	for tick in 6:
		await physics_frame
	if catcher.position != frozen or catcher.get("recovery_progress") != frozen_progress:
		return _fail("Catcher moved while paused")
	paused = false
	for chunk in game.course.chunks:
		chunk.clear_row()
	if catcher.get("state") != catcher.RunState.WARNING:
		var warn := WALL.instantiate() as StaticBody3D
		game.add_child(warn)
		warn.position = game.runner.position + Vector3.FORWARD * 3.0
		for tick in 40:
			await physics_frame
			if catcher.get("state") == catcher.RunState.WARNING:
				break
	for tick in 80:
		await physics_frame
		if not game.runner.reacting and is_equal_approx(game.runner.stumble_scale, 1.0):
			break
	var second := WALL.instantiate() as StaticBody3D
	game.add_child(second)
	second.position = game.runner.position + Vector3.FORWARD * 3.2
	for tick in 80:
		await physics_frame
		if catcher.get("caught"):
			break
	for tick in 50:
		await physics_frame
		if game.get_node("Overlay/Restart").visible:
			break
	if game.runner.state != Player.State.STOPPED or not catcher.get("caught") or not game.get_node("Overlay/Restart").visible:
		return _fail("Second collision before recovery should capture")
	game.get_node("Overlay/Restart").pressed.emit()
	await scene_changed
	# Side camera is added after scene initialization.
	await physics_frame
	game = current_scene as Raid
	if game.get_node("Catcher").state != game.get_node("Catcher").RunState.SAFE \
			or not is_equal_approx(game.get_node("Catcher").gap, 1.1):
		return _fail("Catcher did not reset")
	catcher = game.get_node("Catcher")
	var stream := game.course
	var ids := stream.chunks.duplicate()
	var initial_nodes := get_node_count()
	var baseline := 0
	var peak := 0
	var index := 0
	var steps := 0
	var crossings := [0, 0]
	game.runner.ramp_completed.connect(func(_motion: RefCounted) -> void: crossings[0] += 1)
	game.runner.ramp_missed.connect(func() -> void: crossings[1] += 1)
	while index < ROWS:
		await physics_frame
		steps += 1
		var runner := game.runner
		var gap := catcher.position.z - runner.position.z
		if gap > Profile.LENGTH * 3 or catcher.position.y < stream.elevation - 2.5:
			return _fail("Catcher left the streamed course at row %d, position %s, gap %.2f" % [
				index, catcher.position, gap])
		if runner.state == Player.State.STOPPED or steps > ROWS * 130 or runner.position.y < stream.elevation - 2.5:
			return _fail("Route failed at row %d, position %s" % [index, runner.position])
		var chunk := stream.chunks[index % stream.CAPACITY]
		if runner.approach and not runner.transition:
			var left := (runner.position.z - runner.approach.global_position.z) / runner.running_speed
			if left < .74 and not runner.phantom_dash_active:
				game.get_node("Parkour").activate(1)
			elif left < .10 and runner.phantom_dash_active:
				runner.command(&"jump")
		if runner.lane != chunk.row.lane:
			runner.command(&"move_left" if runner.lane > chunk.row.lane else &"move_right")
		if runner.position.z > chunk.position.z - chunk.ROW_OFFSET - 2.0:
			continue
		index += 1
		if game.coins != index * 3 or stream.chunks != ids or get_node_count() != initial_nodes:
			return _fail("Pool or pickup failure at %d with %d coins" % [index, game.coins])
		if index % 300 == 0:
			print("Row ", index, " memory ", OS.get_static_memory_usage())
		if index == 30:
			baseline = OS.get_static_memory_usage()
		if index >= 30:
			peak = maxi(peak, OS.get_static_memory_usage())
	if stream.recycled < ROWS - 2 or game.distance_offset < 5000:
		return _fail("Recycling or origin shift failed")
	print("Rows=", index, " recycles=", stream.recycled, " coins=", game.coins,
			" nodes=", initial_nodes, " memory bytes baseline/peak/end=", baseline,
			"/", peak, "/", OS.get_static_memory_usage())
	if peak - baseline > 2097152:
		return _fail("Memory increased by more than 2 MiB after warmup")
	if crossings[0] <= 0 or crossings[1] != 0:
		return _fail("Ramp completion/misses " + str(crossings))
	print("World tests passed, successful transitions ", crossings[0])
	quit(0)
