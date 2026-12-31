## Exercise every lane through actual streamed takeoffs at two speeds and physics rates.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const Motion = preload("res://features/parkour/ramp/ramp_motion.gd")
const Controller = preload("res://features/parkour/parkour_controller.gd")
enum Attempt { PERFECT, EARLY, NONE, JUMP_ONLY, DASH_ONLY, SLIDE }
var outcomes: Array[int] = []
var failed := false
var crossings := 0


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	for hz in [30, 60]:
		Engine.physics_ticks_per_second = hz
		for lane in [-1, 0, 1]:
			for level in [0, 1, 2]:
				for fast in [false, true]:
					for action in [Attempt.PERFECT, Attempt.EARLY, Attempt.NONE, Attempt.JUMP_ONLY]:
						await _cross(action, level, lane, fast)
			for action in [Attempt.DASH_ONLY, Attempt.SLIDE]:
				await _cross(action, 1, lane, true)
	print("Ramp motion failed" if failed else "%d mandatory crossings passed" % crossings)
	quit(int(failed))


func _cross(action: Attempt, change: int, lane: int, fast: bool) -> void:
	var game := MAIN.instantiate() as Raid
	game.preview_distance = 10000 if fast else 0
	root.add_child(game)
	var player := game.runner
	var controller := game.get_node("Parkour") as Controller
	var source := game.course.chunks[1]
	var ramp := source.ramp
	var drop := ramp.config.drops[change]
	for chunk in game.course.chunks:
		chunk.row.hazards.fill(-1)
		chunk.row.ramp_candidate = chunk == source
		chunk.row.drop = drop
		chunk.populate(chunk.row)
		for coin in chunk.coins:
			coin.monitoring = false
	player.position = Vector3(lane * player.lane_width, 0, 0)
	player.lane = lane
	outcomes.clear()
	player.ramp_completed.connect(func(path: Motion) -> void: outcomes.append(path.outcome))
	player.ramp_missed.connect(func() -> void: outcomes.append(Motion.Outcome.MISSED))
	var visual := player.get_node("Visual")
	var saw_roll := false
	var jumped := false
	var dash := false
	var hz := Engine.physics_ticks_per_second
	var arm := action in [Attempt.PERFECT, Attempt.EARLY, Attempt.DASH_ONLY]
	var pressed := action in [Attempt.PERFECT, Attempt.EARLY, Attempt.JUMP_ONLY, Attempt.SLIDE]
	for tick in hz * 5:
		await physics_frame
		if visual.motion == &"CinematicAirRoll":
			saw_roll = true
		var left := (player.position.z - ramp.global_position.z) / player.running_speed
		if left < .75 and not dash and arm:
			dash = controller.activate(1)
		var timing := ramp.config.window(ramp.tier) + .12 if action == Attempt.EARLY else .14
		if not jumped and left <= timing and pressed:
			jumped = true
			player.command(&"slide" if action == Attempt.SLIDE else &"jump")
		if player.position.z < -53:
			break
	var result := Motion.Outcome.MISSED
	var expected := 0
	if action == Attempt.PERFECT:
		result = Motion.Outcome.PERFECT
		expected = ramp.config.style + ramp.config.perfect_bonus
	elif action == Attempt.EARLY:
		result = Motion.Outcome.EARLY
		expected = ramp.config.ledge_style
	if dash and not controller.active:
		expected += controller.slots[1].style_points
	var npc := game.get_node("Catcher")
	var correct := controller.score.points == expected and (result != Motion.Outcome.PERFECT or controller.score.combo > 0)
	correct = correct and npc.failures == int(result == Motion.Outcome.MISSED) and not npc.caught
	correct = correct and player.lane == lane and absf(player.position.y + drop) < .05
	if not correct or saw_roll != (action == Attempt.PERFECT) or outcomes != [result] or dash != arm:
		failed = true
		push_error("%d Hz fast=%s level=%d lane=%d action=%d result=%s pos=%s score=%d/%d" % [
			hz, fast, change, lane, action, outcomes, player.position, controller.score.points, expected])
	crossings += 1
	game.free()
	await process_frame
