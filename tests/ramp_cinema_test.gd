## Check the animated skin in portrait, including the inverted pose.
extends "res://tests/camera_test.gd"


func _run() -> void:
	root.content_scale_size = Vector2i.ZERO
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	for hz in [30, 60]:
		Engine.physics_ticks_per_second = hz
		for lane in [-1, 0, 1]:
			for fast in [false, true]:
				root.size = Vector2i(720, 1280 if lane == 0 else 1600)
				await _cross(lane, fast, hz)
	print("Cinematic tests failed" if failed else "Portrait launch, roll, landing and camera return passed")
	quit(int(failed))


func _cross(lane: int, fast: bool, hz: int) -> void:
	game = MAIN.instantiate()
	game.preview_distance = 10000 if fast else 0
	root.add_child(game)
	camera = game.get_node("FollowCamera")
	visual = game.runner.get_node("Visual")
	var rig := visual.body.get_node(visual.body.skeleton) as Skeleton3D
	var head := rig.find_bone(&"Head")
	var pelvis := rig.find_bone(&"Pelvis")
	var player := game.runner
	player.lane = lane
	player.position.x = lane * player.lane_width
	camera.reset_tracking()
	var source := game.course.chunks[2]
	for chunk in game.course.chunks:
		chunk.row.hazards.fill(-1)
		chunk.row.ramp_candidate = chunk == source
		chunk.row.drop = source.ramp.config.drops[2]
		chunk.populate(chunk.row)
	var dash := false
	var jumped := false
	var inverted := false
	var clips: Array[StringName] = []
	var shots := {}
	var yaw := 0.0
	var last_phase := -1.0
	var previous_z := player.position.z
	for frame in hz * 8:
		await physics_frame
		var left := (player.position.z - source.position.z) / player.running_speed
		if not dash and left <= .74:
			dash = game.get_node("Parkour").activate(1)
		if not jumped and left < .14:
			jumped = true
			player.command(&"jump")
		if dash:
			label = "%d Hz lane %d fast=%s %s frame %d" % [hz, lane, fast, visual.motion, frame]
			_check(player.position.z < previous_z, "Forward travel " + label)
			_check(_camera_clear() and camera._arm_fraction > .97, "Clear lens " + label)
			_check(absf(camera.rotation_degrees.z) < .1, "Level horizon " + label)
			_check(absf(camera.rotation_degrees.y - yaw) < 200.0 / hz, "Yaw step " + label)
			if frame % 3 == 0 or visual.motion == &"CinematicAirRoll":
				_check_silhouette()
			shots[camera.context] = true
			if clips.is_empty() or clips.back() != visual.motion:
				clips.append(visual.motion)
			if visual.motion == &"CinematicAirRoll":
				_check(player.transition.progress > last_phase, "Roll phase restarted")
				last_phase = player.transition.progress
				if _pose(rig, head).origin.y < _pose(rig, pelvis).origin.y - .28:
					inverted = true
					_check(absf(yaw) > 20 and camera.position.y - player.position.y > 2.5, "Elevated orbit " + label)
			if camera.context == &"BuildingDash" and left < .28:
				_check(camera.position.z - player.position.z < camera.profile.camera_distance and absf(yaw) > 4, "Shoulder shot")
		yaw = camera.rotation_degrees.y
		previous_z = player.position.z
		if player.position.z < -94:
			break
	for shot in [&"BuildingDash", &"BuildingTransition", &"AirRoll", &"BuildingLanding", &"Sprint"]:
		_check(shots.has(shot), "Missing shot " + shot)
	var launch := clips.find(&"PerfectLaunch")
	_check(launch >= 0 and clips.slice(launch, launch + 4) == [&"PerfectLaunch", &"CinematicAirRoll", &"LandNormal", &"Recovery"], str(clips))
	_check(inverted and clips.count(&"CinematicAirRoll") == 1 and visual.is_striding(), "Single complete roll")
	_check(absf(yaw) < .25 and camera.context == &"Sprint", "Restore chase")
	game.free()
	await process_frame
