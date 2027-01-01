## Consecutive staged connectors through the live Raid pool and pursuit rules.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const Motion = preload("res://features/parkour/ramp/ramp_motion.gd")
const Catcher = preload("res://features/catcher/catcher.gd")
const Camera = preload("res://features/camera/follow_camera.gd")
const Controller = preload("res://features/parkour/parkour_controller.gd")
var failed := false


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _check(ok: bool, message: String) -> void:
	if not ok and not failed:
		push_error(message)
		failed = true


func _run() -> void:
	for hz in [30, 60]:
		Engine.physics_ticks_per_second = hz
		for fast in [true, false]:
			await _sequence(fast, true)
			await _sequence(fast, false)
	print("Ramp sequences failed" if failed else "Pressure, camera, combo and repeat miss passed")
	quit(int(failed))


func _sequence(fast: bool, capture: bool) -> void:
	var game := MAIN.instantiate() as Raid
	game.preview_distance = 10000 if fast else 0
	root.add_child(game)
	var camera := game.get_node("FollowCamera") as Camera
	var npc := game.get_node("Catcher") as Catcher
	var controller := game.get_node("Parkour") as Controller
	var player := game.runner
	var chunks := game.course.chunks
	for i in chunks.size():
		var chunk := chunks[i]
		var row := chunk.row
		row.lane = 0
		row.hazards.fill(-1)
		row.ramp_candidate = i in [2, 5]
		row.drop = chunk.ramp.config.drops[1 if i == 2 else 2]
		chunk.populate(row)
	var jumped := false
	var activated := false
	var clean := -1.0
	var saw_hang := false
	var saw_launch := false
	var saw_landing := false
	var ramp := chunks[5].ramp
	player.command(&"move_right")
	for tick in 900:
		await physics_frame
		var left := (player.position.z - ramp.global_position.z) / player.running_speed
		if left < .74 and not activated and not npc.caught:
			_check(npc.warning_active() and npc.failures == 1 and controller.score.points == 0, "First miss must warn once")
			_check(ramp.available() and ramp.rise < 0, "Second transition unavailable")
			if not capture:
				activated = controller.activate(1)
				_check(activated and not npc.warning_active(), "Phantom Dash must clear pressure")
		if activated and not jumped and left <= ramp.config.window(ramp.tier) + .12:
			player.command(&"jump")
			jumped = true
		if left <= 0 and npc.movement.state == Catcher.Motion.State.BUILDING_TRANSITION:
			saw_launch = true
		if saw_launch and npc.movement.state == Catcher.Motion.State.LANDING:
			saw_landing = true
		if player.transition and player.transition.ramp == ramp:
			if clean < 0:
				clean = npc.recovery_progress
			_check(is_equal_approx(npc.recovery_progress, clean), "Scripted recovery earned distance")
			_check(controller.score.points <= controller.slots[1].style_points, "Award before contact")
			if player.transition.phase == Motion.Phase.HANG:
				saw_hang = true
				_check(camera.context == &"LedgeRecovery" and camera._arm_fraction > .95, "Occluded ledge")
		if npc.caught or player.position.z < -127:
			break
	if capture:
		_check(npc.caught and npc.failures == 2 and camera.context == &"Capture", "Duplicate failure or missing capture")
		_check(player.state == player.State.STOPPED, "Capture must stop player")
		_check(saw_launch and saw_landing, "Catcher did not complete its own transition")
	else:
		_check(saw_hang and npc.failures == 1 and player.state == player.State.RUNNING, "Ledge recovery did not finish")
		_check(controller.score.points == ramp.config.ledge_style + controller.slots[1].style_points, "Ledge reward")
	game.free()
	await process_frame
