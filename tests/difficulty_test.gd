## godot --headless --fixed-fps 60 --script tests/difficulty_test.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Main = preload("res://modes/raid/main.tscn")
const Director = preload("res://features/difficulty/difficulty_director.gd")
const Planner = preload("res://world/chunks/route_planner.gd")
const Profile = preload("res://world/chunks/default_course.tres")
const Movement = preload("res://features/player/default_movement.tres")
const Wall = preload("res://world/obstacles/wall.tscn")
const Hurdle = preload("res://world/obstacles/lane_hurdle.tscn")
const DISTANCES := [0, 500, 1000, 2000, 3000, 5000, 8000, 10000, 50000]
const SPEEDS := [14.0, 15.1, 16.2, 17.96, 19.72, 21.92, 23.9, 25.0, 25.0]
var game: Raid
var failed := false


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok:
		push_error(reason)
		failed = true


func _frames(n: int) -> void:
	for tick in n:
		await physics_frame


func _start(at: float, clear := true) -> void:
	if game:
		game.free()
		await process_frame
	game = Main.instantiate()
	game.preview_distance = at
	root.add_child(game)
	current_scene = game
	if clear:
		for chunk in game.course.chunks:
			chunk.clear_row()
			for coin in chunk.coins:
				coin.hide()
	await _frames(3)


func _plans() -> void:
	var config := Director.DEFAULT
	_check(config.valid(), "Invalid config")
	var invalid := config.duplicate() as Director.Config
	invalid.input_seconds = NAN
	_check(not invalid.valid() and Director.new(Movement, invalid).config == config, "Invalid profile fallback")
	var turns := PackedInt32Array([0, 0, 0, 0, 0, 0])
	var counts := turns.duplicate()
	var filled := turns.duplicate()
	for course_seed in 32:
		var planner := Planner.new(Profile, course_seed, Movement)
		var replay := Planner.new(Profile, course_seed, Movement)
		var previous := 0
		var last := 0.0
		for index in 800:
			var row := planner.next()
			var other := replay.next()
			var position := Planner.Profile.FIRST_ROW + index * Planner.Profile.LENGTH
			var tier := config.tier_at(position)
			counts[tier] += 1
			_check(row.hazards == other.hazards and row.lane == other.lane and row.roof == other.roof, "Seed replay")
			_check(row.hazards[row.lane + 1] == -1, "Blocked route")
			if row.hazards.count(-1) == 3:
				continue
			var room := minf(config.visible_metres, position - last) - (.8 if last == 0 else 1.6)
			var seconds := room / row.speed
			if row.lane != previous:
				turns[tier] += 1
				seconds -= Movement.lane_travel_time(2.5, absi(row.lane - previous))
			_check(seconds >= config.reaction_seconds[tier] + config.input_seconds, "Insufficient reaction time")
			var needed := planner.validator.spacing(row.speed, tier, absi(row.lane - previous))
			var burst := planner.validator.PHANTOM.effect.extra_travel_seconds() * row.speed
			_check(needed + burst <= config.visible_metres, "Dash exit inside the visible course")
			previous = row.lane
			last = position
			filled[tier] += 3 - row.hazards.count(-1)
	var density := 0.0
	var turn_rate := 0.0
	for tier in counts.size():
		var rate := float(turns[tier]) / counts[tier]
		var mean := float(filled[tier]) / counts[tier]
		print(config.TIERS[tier], " hazards per row %.3f turns %.3f" % [mean, rate])
		_check(rate > turn_rate and mean > density, "Difficulty regression")
		density = mean
		turn_rate = rate
	var validator := Planner.new(Profile, 1, Movement).validator
	var short_view := config.duplicate() as Director.Config
	short_view.visible_metres = 26.0
	var limited := Planner.new(Profile, 1, Movement, Director.new(Movement, short_view)).validator
	_check(not limited.allows([-1, 0, 1], 0, -1, 40, 25, 5), "Reject a blind turn after Dash")
	_check(not validator.allows([0, 1, 2], 0, 1, 40, 10, 0), "Full blockade")
	_check(not validator.allows([1, 0, -1], -1, 1, 20, 25, 5), "Unreachable two-lane change")


func _route(at: int) -> void:
	await _start(at, false)
	var player := game.runner
	var index := 0
	var wait := 0.0
	for tick in 2400:
		await physics_frame
		var stream := game.course
		var chunk := stream.chunks[index % stream.chunks.size()]
		if player.approach and not player.transition:
			var left := (player.position.z - player.approach.global_position.z) / player.running_speed
			if left < .74 and not player.phantom_dash_active:
				game.get_node("Parkour").activate(1)
			elif left < .10 and player.phantom_dash_active:
				player.command(&"jump")
		if wait <= 0 and player.lane != chunk.row.lane:
			player.command(&"move_left" if player.lane > chunk.row.lane else &"move_right")
		wait -= 1.0 / Engine.physics_ticks_per_second
		if player.position.z < chunk.position.z - chunk.ROW_OFFSET - .8:
			index += 1
			wait = game.difficulty.config.reaction_seconds[game.difficulty.tier]
		if index >= 16 or player.reacting:
			if player.reacting:
				print("Hit ", player.position, " target ",chunk.position, " ",chunk.row.lane, " ",chunk.row.hazards, " ", player.lane," ",player.get_node("Impact").clip)
			break
	_check(index == 16 and not game.get_node("Catcher").warning_active(), "Delayed route at %d row %d" % [at, index])


func _abilities(at: int) -> void:
	await _start(at)
	var player := game.runner
	var d := game.difficulty
	var parkour := game.get_node("Parkour")
	var before := d.distance
	var duration := d.elapsed
	paused = true
	await _frames(5)
	_check(d.distance == before and d.elapsed == duration, "Paused progression")
	paused = false
	_check(parkour.activate(1), "Dash")
	await _frames(19)
	_check(is_equal_approx(-player.velocity.z, player.running_speed * 1.7), "Dash pace")
	await _frames(35)
	_check(is_equal_approx(-player.velocity.z, d.speed) or absf(-player.velocity.z - d.speed) < .021, "Dash release")
	player.command(&"jump")
	await _frames(12)
	player.command(&"slide")
	await _frames(33)
	_check(player.state == player.State.RUNNING, "Roll recovery")
	player.command(&"slide")
	await _frames(50)
	_check(player.state == player.State.RUNNING, "Slide recovery")
	var hurdle := Hurdle.instantiate() as StaticBody3D
	game.add_child(hurdle)
	var zone := hurdle.get_node("PerfectJumpZone") as Node3D
	hurdle.position.z = player.position.z - zone.position.z * player.running_speed / 10.0
	var points: int = parkour.score.points
	player.command(&"jump")
	await _frames(38)
	_check(not player.vault and parkour.score.points == points + 50, "Vault at %d" % at)
	var wall := Wall.instantiate() as StaticBody3D
	game.add_child(wall)
	wall.position.z = player.position.z - 4
	before = d.speed
	await _frames(32)
	var catcher := game.get_node("Catcher")
	_check(catcher.warning_active() and d.speed >= before, "Impact at %d" % at)
	await _frames(85)
	_check(not player.reacting and absf(player.velocity.z + d.speed) < .021, "Speed restoration at %d" % at)
	_check(d.peak_speed >= before and d.speed <= d.config.maximum_speed, "Cap")
	print("Checked ", at, " m, running ", d.speed, " peak ", d.peak_speed)


func _effects(at: int) -> void:
	for id: StringName in [&"air_spin", &"air_boost", &"front_flip", &"time_shift", &"combo_surge", &"flow_shield"]:
		await _start(at)
		var player := game.runner
		var controller := game.get_node("Parkour") as ParkourController
		var ability := game.loadout.find(id)
		var slot := 2 if id == &"flow_shield" else 0
		_check(controller.equip(slot, ability), "Equip " + id)
		if ability.airborne_only:
			player.command(&"jump")
			await _frames(3)
		_check(controller.activate(slot), "Activate " + id)
		if id == &"flow_shield":
			var wall := Wall.instantiate() as StaticBody3D
			game.add_child(wall)
			wall.position.z = player.position.z - 3.0
			var visual := player.get_node("Visual")
			for tick in 24:
				var before: float = visual.playback.get_current_play_position()
				await physics_frame
				_check(visual.is_striding() and visual.playback.get_current_play_position() != before,
					"Shield bypass keeps the stride moving")
		elif id == &"combo_surge":
			controller.reward_style(5)
			_check(controller.score.points == 10, "Combo multiplier independent of tier")
		await _frames(12)
		if id == &"time_shift":
			_check(absf(-player.velocity.z - player.running_speed * .45) < .02, "Time Shift")
		if ability.airborne_only or id == &"flow_shield":
			await _frames(55)
			_check(not controller.active and not player.reacting and controller.score.points > 0, "Finish " + id)
		else:
			controller.cancel()
		await _frames(4)
		_check(absf(-player.velocity.z - game.difficulty.speed) < .021, "Restore " + id)


func _records() -> void:
	await _start(0)
	var path := "res://.godot/difficulty_%d.json" % Time.get_ticks_usec()
	game.loadout.path = path
	game.course.course_seed = 9223372036854775806
	game.get_node("Parkour").reward_style(50)
	await _frames(18)
	game.runner.stop()
	var loaded := Raid.Loadout.new(path)
	loaded.restore([])
	var stats := loaded.records.last_run
	_check(loaded.records.best == 50 and stats.get("score") == 50 and stats.get("seed") == game.course.course_seed
		and stats.get("tier") == "Beginner" and stats.get("version") == Director.DEFAULT.version
		and stats.get("duration", 0) > 0 and stats.get("distance", 0) > 0 and stats.get("peak_speed", 0) > 9.9,
		"Run stats and original leaderboard round-trip")
	loaded.records.restore_run({"tier": "invalid", "score": -1})
	_check(loaded.records.last_run.is_empty(), "Reject broken statistics")
	game.loadout.path = ""
	DirAccess.remove_absolute(path)


func _pursuit() -> void:
	for dash in [false, true]:
		await _start(10000)
		var player := game.runner
		var wall := Wall.instantiate() as StaticBody3D
		game.add_child(wall)
		wall.position.z = player.position.z - 6
		await _frames(95)
		var catcher := game.get_node("Catcher")
		_check(catcher.warning_active() and not player.reacting, "Extreme warning")
		if dash:
			_check(game.get_node("Parkour").activate(1), "Recovery Dash")
		else:
			player.collision_mask = 1
			var progress: float = catcher.recovery_progress
			for tick in 300:
				await physics_frame
				if not catcher.warning_active():
					break
				progress = catcher.recovery_progress
			_check(progress > 99.5 and progress < 100, "100 m clean distance")
		_check(not catcher.warning_active() and game.difficulty.distance > 10000 and player.running_speed == 25,
			"Pursuit clears independently of difficulty")


func _run() -> void:
	_plans()
	await _records()
	await _pursuit()
	for at in [0, 3000, 10000]:
		await _effects(at)
	for i in DISTANCES.size():
		var at: int = DISTANCES[i]
		_check(is_equal_approx(Director.new(Movement).speed_at(at), SPEEDS[i]), "Milestone")
		await _route(at)
		await _abilities(at)
	await _start(0)
	_check(game.runner.running_speed == Movement.speed and game.difficulty.tier == 0, "Reset")
	print("Difficulty tests failed" if failed else "Difficulty tests passed")
	quit(1 if failed else 0)
