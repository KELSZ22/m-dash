extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Main = preload("res://modes/raid/main.tscn")
const Controller = preload("res://features/parkour/parkour_controller.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const Camera = preload("res://features/camera/follow_camera.gd")

var game: Raid
var controller: Controller
var visual: Visual
var failed := false


func _initialize() -> void:
	Raid.save_path = "res://.godot/test_dash_%d.json" % Time.get_ticks_usec()
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func _ticks(count: int) -> void:
	for i in count:
		await physics_frame


func _reset() -> void:
	if current_scene:
		game.get_node("Overlay/Restart").pressed.emit()
		await scene_changed
	else:
		game = Main.instantiate()
		root.add_child(game)
		current_scene = game
	game = current_scene
	controller = game.get_node("Parkour")
	visual = game.get_node("Runner/Visual")
	await _ticks(5)
	_check(not controller.active and controller.cooldowns[1] == 0 and
		game.runner.forward_scale == 1 and visual.motion == &"Run", "Fresh run")


func _check_footwork() -> void:
	var peak := 0.0
	for offset in range(0, 30, 5):
		await _reset()
		game.runner.collision_mask = 1
		await _ticks(offset)
		var feet := [visual._skeleton.find_bone("Foot.L"), visual._skeleton.find_bone("Foot.R")]
		var clock := visual.playback.get_current_play_position()
		var previous := [visual._bone_pose(feet[0]).origin, visual._bone_pose(feet[1]).origin]
		_check(controller.activate(1), "Dash from stride offset %d" % offset)
		for tick in 52:
			await physics_frame
			var time := visual.playback.get_current_play_position()
			var elapsed := fposmod(time - clock, visual.playback.get_current_length())
			_check(absf(elapsed - visual.playback_rate / Engine.physics_ticks_per_second) < .001,
				"Dash carries stride phase through every speed change")
			clock = time
			for i in feet.size():
				var ankle := visual._bone_pose(feet[i]).origin
				var last: Vector3 = previous[i]
				peak = maxf(peak, ankle.distance_to(last))
				if tick >= 37 and maxf(ankle.y, last.y) < .15:
					_check(ankle.z <= last.z + .01, "Planted foot reversed during recovery")
				previous[i] = ankle
	print("Peak ankle travel per 60 Hz tick in metres ", peak)
	_check(peak < .35, "Abrupt dash foot swap")


func _run() -> void:
	await _check_footwork()
	await _reset()
	var camera := game.get_node("FollowCamera") as Camera
	var runner := game.runner
	var dash := controller.slots[1].effect as Controller.Dash
	_check(controller.activate(1) and controller.energy == 70 and not controller.activate(1),
		"Immediate, exclusive activation")
	var sequence: Array[StringName] = []
	var peak := camera.fov
	for tick in 50:
		await physics_frame
		if sequence.is_empty() or sequence.back() != visual.motion:
			sequence.append(visual.motion)
		peak = maxf(peak, camera.fov)
		if tick == 9:
			_check(runner.forward_scale > 1 and runner.forward_scale < dash.forward_multiplier, "Acceleration")
			runner.command(&"move_right")
		if tick == 19:
			var menu := game.get_node("Overlay/Loadout")
			var left := controller.remaining
			var time := visual.playback.get_current_play_position()
			var position := runner.position
			menu.open()
			await _ticks(6)
			_check(paused and controller.remaining == left and runner.position == position
				and visual.playback.get_current_play_position() == time, "Pause freezes all clocks")
			menu.close()
		if tick >= 16 and tick < 28:
			_check(is_equal_approx(-runner.velocity.z, runner.movement.speed * dash.forward_multiplier),
				"Sustained velocity")
		if tick == 34:
			_check(runner.forward_scale > 1 and runner.forward_scale < dash.forward_multiplier, "Braking")
	_check(sequence == dash.CLIPS + [&"Run"], "Unexpected sequence %s" % [sequence])
	_check(runner.lane == 1 and is_equal_approx(runner.position.x, runner.lane_width), "Lane change")
	_check(not controller.active and runner.forward_scale == 1 and not controller.activate(1), "Cooldown")
	runner.collision_mask = 1
	await _ticks(80)
	print("FOV base, peak, restored: ", camera.profile.base_fov, ", ", peak, ", ", camera.fov)
	_check(peak > camera.profile.base_fov and peak <= camera.profile.base_fov + camera.profile.speed_fov_increase
		and absf(camera.fov - camera.profile.base_fov) < .1, "Smooth camera return")
	await _ticks(170)
	_check(controller.activate(1), "Ready after five seconds")
	await _ticks(16)
	await _reset()
	for action in [&"jump", &"slide"]:
		_check(controller.activate(1), "Ready before interruption")
		await _ticks(16)
		game.runner.command(action)
		await _ticks(2)
		_check(not controller.active and game.runner.forward_scale == 1
			and visual.motion == (&"JumpStart" if action == &"jump" else &"SlideEnter"),
			"Interrupt with " + action)
		await _reset()
	var custom := controller.slots[1].duplicate(true) as Controller.Ability
	custom.effect.sustain_seconds = 1.5
	custom.effect.contact = Controller.Effect.Contact.NORMAL
	_check(controller.equip(1, custom) and controller.activate(1), "Configurable dash")
	await _ticks(40)
	_check(visual.motion == &"DashSustain" and controller.remaining > 1.0, "Extended sustain")
	for tick in 30:
		await physics_frame
		if game.runner.reacting:
			break
	_check(visual.motion == visual.reaction.clip and visual.motion in [&"LaneRedirectLeft", &"LaneRedirectRight", &"HitBrace"]
		and not controller.active and game.runner.stumble_scale < 1
		and game.runner.state == Controller.Player.State.RUNNING, "Normal wall interrupts without ending run")
	await _reset()
	_check(controller.activate(1), "Ready before capture")
	await _ticks(16)
	game.get_node("Catcher").request_capture()
	await _ticks(2)
	_check(not controller.active and game.runner.forward_scale == 1 and visual.motion == &"Caught"
		and game.runner.state == Controller.Player.State.STOPPED, "Catcher takes priority")
	game.loadout.path = ""
	DirAccess.remove_absolute(Raid.save_path)
	print("Dash tests failed" if failed else "Dash tests passed")
	quit(1 if failed else 0)
