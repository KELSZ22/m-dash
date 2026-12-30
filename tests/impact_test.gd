## Godot --headless --fixed-fps 60 --script tests/impact_test.gd
## Omit --headless and append -- preview for rendered reaction sheets.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const WALL = preload("res://world/obstacles/wall.tscn")
const LOW = preload("res://world/obstacles/debris.tscn")
const OUT := "res://.godot/collision_review/"
var failed := false
var preview := false
var hits: Array[StringName] = []
var captures := 0
var game: Raid
var visual: Visual


func _initialize() -> void:
	Raid.save_path = ""
	preview = "preview" in OS.get_cmdline_user_args()
	if preview:
		DirAccess.make_dir_recursive_absolute(OUT)
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func _start() -> void:
	hits.clear()
	game = MAIN.instantiate() as Raid
	root.add_child(game)
	current_scene = game
	game.get_node("RunnerInput").set_process_unhandled_input(false)
	game.get_node("Runner/Impact").penalty.connect(_record)
	game.get_node("Catcher").captured.connect(func() -> void: captures += 1)
	visual = game.runner.get_node("Visual")
	for tick in 6:
		await physics_frame


func _record(clip: StringName, _severity: float) -> void:
	hits.append(clip)


func _run() -> void:
	for expected in [&"HitLight", &"HitSideLeft", &"HitSideRight", &"HitHeavy", &"HitAirborne", &"HitSlide"]:
		await _start()
		await _scenario(expected)
		game.free()
		await process_frame
	await _start()
	await _capture_test()
	print("Impact tests failed" if failed else "Impact tests passed")
	quit(1 if failed else 0)


func _scenario(expected: StringName) -> void:
	var player := game.runner
	var catcher := game.get_node("Catcher") as Node3D
	for chunk in game.course.chunks:
		chunk.clear_row()
	var obstacle := (LOW if expected == &"HitLight" else WALL).instantiate() as StaticBody3D
	game.add_child(obstacle)
	obstacle.position = player.position + Vector3.FORWARD * 4.0
	var direction := 0
	match expected:
		&"HitSideLeft": direction = -1
		&"HitSideRight": direction = 1
		&"HitSlide": player.command(&"slide")
		&"HitAirborne": player.command(&"jump")
		&"HitHeavy":
			for side in [-1, 1]:
				var extra := WALL.instantiate() as StaticBody3D
				game.add_child(extra)
				extra.position = obstacle.position + Vector3(side * player.lane_width, 0, 0)
	obstacle.position.x = direction * player.lane_width
	if preview:
		game.get_node("Overlay/SideView").pressed.emit()
	var seen: Array[StringName] = []
	var slowest := 1.0
	var restoring := false
	var last_scale := 1.0
	var paused_once := false
	var first := -1
	for tick in 140:
		if tick == roundi((4.0 / player.running_speed - .10) * Engine.physics_ticks_per_second) and direction != 0:
			player.command(&"move_left" if direction < 0 else &"move_right")
		await physics_frame
		if not seen.has(visual.motion):
			seen.append(visual.motion)
		if visual.motion == &"HitSlide" and player.state == player.State.SLIDING:
			_check(player.standing.disabled and not player.sliding.disabled, "Keep low shape")
		if visual.motion == &"LandHeavy":
			_check(player.is_on_floor(), "Heavy landing requires floor contact")
		if visual.motion == expected and first < 0:
			first = tick
		if expected == &"HitHeavy" and not paused_once and first >= 0 and tick == first + 3:
			paused_once = true
			var position := player.position
			var frame := visual.playback.get_current_play_position()
			var gap: float = catcher.get("gap")
			paused = true
			for i in 5:
				await physics_frame
			_check(position == player.position and frame == visual.playback.get_current_play_position()
				and gap == catcher.get("gap"), "Pause freezes impact and pursuit")
			paused = false
		if preview and first >= 0 and tick - first in [0, 3, 6, 10, 15, 23, 30, 39]:
			await _save("%s_%02d" % [expected, tick - first])
		if player.stumble_scale > last_scale:
			restoring = true
		if restoring:
			_check(player.stumble_scale >= last_scale, "Monotonic recovery " + expected)
		last_scale = player.stumble_scale
		slowest = minf(slowest, player.stumble_scale)
	_check(hits.size() == 1 and hits[0] == expected, "Single penalty " + expected)
	_check(expected in seen and visual.motion == &"Run", "Recovery " + expected)
	_check(slowest < 1 and player.stumble_scale == 1 and player.position.z < -10, "Momentum " + expected)
	_check(not catcher.get("caught") and catcher.get("state") != catcher.RunState.CAPTURED, "Recoverable penalty")
	_check(player.sliding.disabled and not player.standing.disabled, "Controls and collision")
	if expected == &"HitAirborne":
		_check(&"LandHeavy" in seen or &"LandNormal" in seen, "Failed jump absorption")
	if expected == &"HitHeavy" or direction != 0:
		_check(&"Stumble" in seen, "Balance step")
	print(expected, "  ", seen, "  gap ", catcher.get("gap"))


func _save(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT + label + ".png")


func _capture_test() -> void:
	var restart := game.get_node("Overlay/Restart") as Button
	var player := game.runner
	for chunk in game.course.chunks:
		chunk.clear_row()
	var first := WALL.instantiate() as StaticBody3D
	game.add_child(first)
	first.position = player.position + Vector3.FORWARD * 4.0
	var placed_second := false
	var elapsed := 0
	for tick in 420:
		await physics_frame
		if captures == 0:
			if not placed_second and hits.size() == 1 and not player.get_node("Recovery").active and not player.reacting:
				placed_second = true
				var second := WALL.instantiate() as StaticBody3D
				game.add_child(second)
				second.position = Vector3(player.lane * player.lane_width, 0, player.position.z - 3.2)
			if preview and tick in [67, 72, 77, 81]:
				await _save("Chase_%d" % tick)
			continue
		elapsed += 1
		if elapsed == 1:
			game.runner.command(&"move_right")
			game.runner.command(&"jump")
		if elapsed <= 28:
			_check(not restart.visible and visual.motion == &"Caught", "Capture precedes results")
		if preview and elapsed in [2, 10, 22, 35, 45]:
			await _save("Capture_%02d" % elapsed)
		if elapsed >= 48:
			break
	_check(captures == 1 and hits.size() == 2 and restart.visible, "Single capture after consecutive hits")
	_check(game.runner.velocity == Vector3.ZERO and game.runner.state == game.runner.State.STOPPED, "Caught input lock")
	restart.pressed.emit()
	await scene_changed
	await physics_frame
	_check(current_scene.get_node("Runner/Visual").motion == &"Run" and
		not current_scene.get_node("Overlay/Restart").visible, "Fresh run")
