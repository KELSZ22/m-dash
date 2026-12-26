extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const Player = preload("res://features/player/runner.gd")
const Controller = preload("res://features/parkour/parkour_controller.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const Manager = preload("res://features/loadout/loadout_manager.gd")
const FLIP = preload("res://features/parkour/abilities/front_flip.tres")
var failed: bool = false
var game: Raid
var player: Player
var controller: Controller
var visual: Visual


func _initialize() -> void:
	Raid.save_path = "res://.godot/test_front_flip_%d.json" % Time.get_ticks_usec()
	_run.call_deferred()


func _check(valid: bool, label: String) -> void:
	if not valid:
		failed = true
		push_error(label)


func _frames(count: int) -> void:
	for tick in count:
		await physics_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _bind() -> void:
	game = current_scene as Raid
	player = game.runner
	player.collision_mask = 1 # Isolate stunt tests from course hazards.
	controller = game.get_node("Parkour")
	visual = player.get_node("Visual")


func _restart() -> void:
	game.get_node("Overlay/Restart").pressed.emit()
	await scene_changed
	_bind()
	await _frames(4)
	_check(controller.active == null and controller.cooldowns[0] == 0.0
		and visual.motion == &"Run" and visual._stunt_remaining == 0.0,
		"Restart clears flip playback and cooldown")


func _global_pose(skeleton: Skeleton3D, index: int) -> Transform3D:
	var pose := skeleton.get_bone_pose(index)
	var parent := skeleton.get_bone_parent(index)
	while parent >= 0:
		pose = skeleton.get_bone_pose(parent) * pose
		parent = skeleton.get_bone_parent(parent)
	return pose


func _check_winding() -> void:
	var clip := visual.motion_library.get_animation(&"FrontFlip")
	_check(clip.loop_mode == Animation.LOOP_NONE, "Flip must not loop")
	var track := clip.find_track(^"Athlete/Skeleton3D:Pelvis", Animation.TYPE_ROTATION_3D)
	var previous := 0.0
	var total := 0.0
	var root_basis := Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))
	for sample in 65:
		var rotation := clip.rotation_track_interpolate(track, clip.length * sample / 64.0)
		var up := (root_basis * Basis(rotation)).y
		var angle := atan2(up.z, up.y)
		if sample > 0:
			var change := wrapf(angle - previous, -PI, PI)
			_check(change > -.001, "Flip rotation must always go forward")
			total += change
		previous = angle
	_check(absf(total - TAU) < .001, "Exactly one forward rotation")
	print("Front Flip authored rotation: ", rad_to_deg(total), " degrees")


func _run() -> void:
	game = MAIN.instantiate() as Raid
	root.add_child(game)
	current_scene = game
	_bind()
	await _frames(8)
	_check(game.loadout.find(&"front_flip") == FLIP and game.loadout.owns(&"front_flip"),
		"Free stunt in loadout catalog")
	var draft := game.loadout.slots.duplicate()
	draft[0] = FLIP
	_check(game.loadout.commit(draft) and game.loadout.apply(controller), "Equip Front Flip")
	var restored := Manager.new(Raid.save_path)
	restored.restore([])
	_check(restored.slots[0] == FLIP and restored.owns(&"air_spin"), "Saved flip and existing abilities")
	_check_winding()
	var energy := controller.energy
	_key(KEY_E)
	_check(controller.active == null and controller.energy == energy, "No ground activation")
	_key(KEY_SPACE)
	await _frames(3)
	_key(KEY_E)
	_check(controller.active == FLIP and is_equal_approx(controller.energy, 85.0)
		and is_equal_approx(controller.cooldowns[0], 2.5), "Keyboard activation, energy and cooldown")
	_check(not controller.activate(0) and not controller.activate(1), "No duplicate or competing ability")
	await _frames(4)
	_check(visual.motion == &"FrontFlip", "AnimationTree stunt state")
	var before_z := player.position.z
	player.command(&"move_right")
	player.command(&"slide")
	await _frames(12)
	var skeleton := visual.body.get_node(visual.body.skeleton) as Skeleton3D
	var head := _global_pose(skeleton, skeleton.find_bone("Head"))
	var hips := _global_pose(skeleton, skeleton.find_bone("Pelvis"))
	_check(head.origin.y < hips.origin.y, "Visible inverted tuck")
	_check(player.position.z < before_z - 1.5 and player.lane == 1
		and player.state == Player.State.AIRBORNE and not player.standing.disabled,
		"Forward momentum, lane change, airborne lock and unchanged collision")
	_check(visual.rotation == Vector3.ZERO and visual.scale == Vector3.ONE,
		"Skeletal flip leaves model transforms intact")
	var menu := game.get_node("Overlay/Loadout")
	menu.open()
	var remaining := controller.remaining
	var playback_time := visual.playback.get_current_play_position()
	await _frames(5)
	_check(paused and controller.remaining == remaining
		and visual.playback.get_current_play_position() == playback_time, "Pause freezes stunt")
	menu.close()
	await _frames(19)
	_check(controller.active == null and controller.score.points == 150, "Complete once and award style")
	_check(not controller.activate(0), "Cooldown blocks repeat")
	await _frames(20)
	_check(player.state == Player.State.RUNNING and visual.motion == &"Run", "Land and return to run")
	await _restart()
	player.command(&"jump")
	await _frames(23)
	energy = controller.energy
	_check(not controller.activate(0) and controller.energy == energy and controller.cooldowns[0] == 0,
		"Late jump rejects before energy or cooldown is spent")
	await _restart()
	player.command(&"slide")
	await _frames(3)
	_check(not controller.activate(0), "Slide excludes flip")
	await _restart()
	player.command(&"jump")
	await _frames(3)
	var button := game.get_node("Overlay/AbilityHUD/Slots/Slot1") as Button
	game.get_node("Overlay/AbilityHUD")._refresh()
	var touch := InputEventScreenTouch.new()
	touch.position = button.get_global_rect().get_center()
	touch.pressed = true
	root.push_input(touch, true)
	touch.pressed = false
	root.push_input(touch, true)
	_check(controller.active == FLIP, "Touch button activates Front Flip")
	await _frames(7)
	_key(KEY_X)
	await _frames(7)
	_check(controller.active == null and controller.score.points == 0
		and visual.motion != &"FrontFlip" and controller.cooldowns[0] > 0,
		"Cancel blends out without reward or cooldown refund")
	await _restart()
	player.command(&"jump")
	await _frames(3)
	_check(controller.activate(0), "Activate before collision stop")
	await _frames(8)
	player.stop()
	await _frames(2)
	playback_time = visual.playback.get_current_play_position()
	await _frames(4)
	_check(controller.active == null and controller.score.points == 0
		and visual.playback.get_current_play_position() == playback_time, "Game over cancels and holds pose")
	await _restart()
	player.command(&"jump")
	await _frames(3)
	controller.energy = 1.0
	_check(not controller.activate(0) and controller.energy == 1.0, "Energy validation")
	controller.energy = 100.0
	_check(controller.activate(0), "Activate before early landing")
	await _frames(8)
	player.position.y = .05
	player.velocity.y = -10.0
	await _frames(8)
	_check(controller.active == null and controller.score.points == 0
		and visual.motion != &"FrontFlip", "Unexpected early landing cancels stunt")
	game.loadout.path = ""
	DirAccess.remove_absolute(Raid.save_path)
	print("Front Flip tests failed" if failed else "Front Flip tests passed")
	quit(1 if failed else 0)
