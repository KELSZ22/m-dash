extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const MAIN = preload("res://modes/raid/main.tscn")
var failed := false


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _check(valid: bool, message: String) -> void:
	if not valid:
		failed = true
		push_error(message)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check_clip(visual: Visual) -> void:
	var player := visual.animator
	var clip := player.get_animation(visual.run_clip)
	var skeleton := visual.body.get_node(visual.body.skeleton) as Skeleton3D
	_check(visual.body.skin != null and skeleton.get_bone_count() == 22, "Missing bound mannequin")
	_check(clip.loop_mode == Animation.LOOP_LINEAR, "Run must loop")
	for track in clip.get_track_count():
		var path := clip.track_get_path(track)
		_check(path.get_subname_count() == 1 and path.get_subname(0) != &"Root", "Root motion")
		var first: Variant = clip.track_get_key_value(track, 0)
		var last: Variant = clip.track_get_key_value(track, clip.track_get_key_count(track) - 1)
		if first is Quaternion:
			_check(absf(first.dot(last)) > 0.99999, "Rotation seam %s" % path)
		else:
			_check(first.distance_to(last) < 0.0001, "Translation seam %s" % path)
	var foot := skeleton.find_bone("Foot.L")
	var hand := skeleton.find_bone("Hand.L")
	var start := Vector3.ZERO
	var swing := 0.0
	var drift := 0.0
	for frame in 30:
		player.seek(frame * clip.length / 30.0, true)
		var ankle := skeleton.get_bone_global_pose(foot).origin
		var wrist := skeleton.get_bone_global_pose(hand).origin
		print(frame, " ",ankle, " ", wrist)
		if frame == 0:
			start = ankle
		if frame <= 3:
			drift = maxf(drift, absf(ankle.z + visual.stride_metres * frame / 30.0 - start.z))
			_check(absf(ankle.y - 0.116) < 0.016, "Foot contact height")
		if frame == 0 or frame == 15:
			var other := skeleton.get_bone_global_pose(skeleton.find_bone("Foot.R")).origin
			var opposite := skeleton.get_bone_global_pose(skeleton.find_bone("Hand.R")).origin
			_check((ankle.z - other.z) * (wrist.z - opposite.z) < 0.0, "Arm/leg opposition")
		swing = maxf(swing, ankle.y - start.y)
	print("Stance drift (m) ", drift, " ankle lift (m) ", swing)
	_check(drift < 0.015 and swing > 0.3, "Ground contact or knee lift")
	player.seek(0.0, true)


func _run() -> void:
	var game := MAIN.instantiate() as Raid
	root.add_child(game)
	current_scene = game
	var visual := game.runner.get_node("Visual") as Visual
	_check_clip(visual)
	await _frames(8)
	var player := visual.animator
	_check(player.is_playing() and player.current_animation_position > 0, "Automatic start")
	var before := player.current_animation_position
	game.runner.command(&"move_left")
	await _frames(5)
	_check(game.runner.position.x < 0 and player.current_animation_position > before, "Lane change")
	var menu := game.get_node("Overlay/Loadout")
	menu.open()
	before = player.current_animation_position
	await _frames(5)
	_check(paused and player.current_animation_position == before, "Paused phase")
	menu.close()
	await _frames(2)
	_check(not paused and player.current_animation_position > before, "Resume phase")
	game.runner.forward_scale = 0.45
	await _frames(3)
	_check(is_equal_approx(player.speed_scale, 0.45), "Slow motion")
	game.runner.forward_scale = 1.7
	await _frames(3)
	_check(is_equal_approx(player.speed_scale, 1.7), "Boost")
	game.runner.forward_scale = 1.0
	await _frames(20)
	_check(player.current_animation_position < before, "Loop wrap")
	game.runner.stop()
	await _frames(2)
	before = player.current_animation_position
	await _frames(3)
	_check(player.current_animation_position == before, "Stop on collision")
	game.get_node("Overlay/Restart").pressed.emit()
	await scene_changed
	visual = current_scene.get_node("Runner/Visual")
	_check(visual.animator.current_animation_position < 0.035, "Reset phase on restart")
	await _frames(5)
	_check(visual.animator.current_animation_position > 0.035, "Restart playback")
	print("Run animation tests failed" if failed else "Run animation tests passed")
	quit(1 if failed else 0)

