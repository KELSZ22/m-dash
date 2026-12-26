extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const Player = preload("res://features/player/runner.gd")
const MAIN = preload("res://modes/raid/main.tscn")
var failed: bool = false
var _sample_blends: bool = false
var _live_minimum: float = INF


func _initialize() -> void:
	Raid.save_path = "res://.godot/test_animation_%d.json" % Time.get_ticks_usec()
	_run.call_deferred()


func _check(valid: bool, message: String) -> void:
	if not valid:
		failed = true
		push_error(message)


func _frames(count: int) -> void:
	for i in count:
		await physics_frame
		if _sample_blends:
			var visual := current_scene.get_node("Runner/Visual") as Visual
			var skeleton := visual.body.get_node(visual.body.skeleton) as Skeleton3D
			var minimum := _mesh_bounds(visual.body, skeleton).x
			if minimum < _live_minimum and minimum < -.005:
				print("Blend dip in ", visual.motion, " at ", visual.playback.get_current_play_position(), ": ", minimum)
			_live_minimum = minf(_live_minimum, minimum)


func _global_pose(skeleton: Skeleton3D, index: int) -> Transform3D:
	var pose := skeleton.get_bone_pose(index)
	var parent := skeleton.get_bone_parent(index)
	while parent >= 0:
		pose = skeleton.get_bone_pose(parent) * pose
		parent = skeleton.get_bone_parent(parent)
	return pose


func _apply(clip: Animation, skeleton: Skeleton3D, time: float) -> void:
	skeleton.reset_bone_poses()
	for track in clip.get_track_count():
		var bone := skeleton.find_bone(clip.track_get_path(track).get_subname(0))
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D:
			skeleton.set_bone_pose_rotation(bone, clip.rotation_track_interpolate(track, time))
		elif clip.track_get_type(track) == Animation.TYPE_POSITION_3D:
			skeleton.set_bone_pose_position(bone, clip.position_track_interpolate(track, time))


func _mesh_bounds(body: MeshInstance3D, skeleton: Skeleton3D) -> Vector2:
	var skin := body.skin
	var matrices: Array[Transform3D] = []
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if not skin.get_bind_name(bind).is_empty():
			bone = skeleton.find_bone(skin.get_bind_name(bind))
		matrices.append(_global_pose(skeleton, bone) * skin.get_bind_pose(bind))
	var bounds := Vector2(INF, -INF)
	for surface in body.mesh.get_surface_count():
		var arrays := body.mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var influences := bones.size() / vertices.size()
		for vertex in vertices.size():
			var position := Vector3.ZERO
			for influence in influences:
				var slot := vertex * influences + influence
				position += (matrices[bones[slot]] * vertices[vertex]) * weights[slot]
			bounds.x = minf(bounds.x, position.y)
			bounds.y = maxf(bounds.y, position.y)
	return bounds


func _check_clips(visual: Visual) -> void:
	var skeleton := visual.body.get_node(visual.body.skeleton) as Skeleton3D
	_check(visual.body.skin != null and skeleton.get_bone_count() == 22, "Preserve bound skeleton")
	for name in visual.STATES:
		var clip := visual.motion_library.get_animation(name)
		_check(clip != null, "Missing state clip " + name)
		var minimum := INF
		var maximum := -INF
		for track in clip.get_track_count():
			var path := clip.track_get_path(track)
			_check(path.get_subname_count() == 1 and path.get_subname(0) != &"Root", "Root motion")
			if clip.loop_mode == Animation.LOOP_LINEAR:
				var first: Variant = clip.track_get_key_value(track, 0)
				var last: Variant = clip.track_get_key_value(track, clip.track_get_key_count(track) - 1)
				if first is Quaternion:
					_check(absf(first.dot(last)) > .99999, "Rotation seam " + name)
				else:
					_check(first.distance_to(last) < .0001, "Position seam " + name)
		for frame in 21:
			_apply(clip, skeleton, clip.length * frame / 20.0)
			var bounds := _mesh_bounds(visual.body, skeleton)
			minimum = minf(minimum, bounds.x)
			maximum = maxf(maximum, bounds.y)
		print(name, " skinned vertex height range: ", minimum, " to ", maximum)
		_check(minimum >= -.005, "Ground clipping " + name)
		if name == &"SlideLoop":
			_check(maximum <= .77, "Slide fits low collider")
	var clip := visual.motion_library.get_animation(&"Run")
	var start := Vector3.ZERO
	var drift := 0.0
	var lift := 0.0
	for frame in 30:
		_apply(clip, skeleton, frame * clip.length / 30.0)
		var ankle := _global_pose(skeleton, skeleton.find_bone("Foot.L")).origin
		if frame == 0:
			start = ankle
		if frame <= 3:
			drift = maxf(drift, absf(ankle.z + visual.stride_metres * frame / 30.0 - start.z))
			_check(absf(ankle.y - .119) < .016, "Foot contact height")
		if frame == 0 or frame == 15:
			var other := _global_pose(skeleton, skeleton.find_bone("Foot.R")).origin
			var wrist := _global_pose(skeleton, skeleton.find_bone("Hand.L")).origin
			var opposite := _global_pose(skeleton, skeleton.find_bone("Hand.R")).origin
			_check((ankle.z - other.z) * (wrist.z - opposite.z) < 0.0, "Arm/leg opposition")
		lift = maxf(lift, ankle.y - start.y)
	print("Run stance drift: ", drift, " m; ankle lift: ", lift, " m")
	_check(drift < .015 and lift > .3, "Planted foot and knee recovery")
	visual.playback.start(&"Run")
	visual.tree.advance(0.0)


func _run() -> void:
	var game := MAIN.instantiate() as Raid
	root.add_child(game)
	current_scene = game
	var runner := game.runner
	var visual := runner.get_node("Visual") as Visual
	_check_clips(visual)
	# Isolate integration checks from the generated course's hazards.
	game.course.set_physics_process(false)
	runner.collision_mask = 1
	await _frames(8)
	_check(visual.playback.get_current_node() == &"Run", "Automatic run")
	var before := visual.playback.get_current_play_position()
	runner.command(&"move_left")
	await _frames(5)
	_check(runner.position.x < 0 and visual.playback.get_current_play_position() > before,
		"Lane change preserves cycle")
	var menu := game.get_node("Overlay/Loadout")
	menu.open()
	before = visual.playback.get_current_play_position()
	var position := runner.position
	await _frames(5)
	_check(paused and visual.playback.get_current_play_position() == before and runner.position == position, "Pause")
	menu.close()
	await _frames(2)
	_check(not paused and visual.playback.get_current_play_position() > before, "Resume")
	runner.forward_scale = .45
	await _frames(3)
	_check(is_equal_approx(visual.playback_rate, .45), "Slow motion cadence")
	runner.forward_scale = 1.7
	await _frames(8)
	_check(visual.motion == &"Sprint" and is_equal_approx(visual.playback_rate, 1.7), "Sprint and boost cadence")
	runner.forward_scale = 1.0
	runner.command(&"jump")
	await _frames(4)
	_check(visual.motion == &"Jump", "Jump state")
	await _frames(25)
	_check(visual.motion == &"Fall", "Fall state")
	var landed := false
	for i in 30:
		await _frames(1)
		landed = landed or visual.motion == &"Land"
	_check(landed and visual.motion == &"Run", "Land recovery")
	_sample_blends = true
	runner.command(&"slide")
	await _frames(3)
	_check(visual.motion == &"SlideEnter" and runner.standing.disabled and not runner.sliding.disabled, "Slide entry collision")
	_check(visual.scale == Vector3.ONE, "No visual squashing")
	before = runner.position.z
	runner.command(&"jump")
	runner.command(&"slide")
	runner.command(&"move_right")
	await _frames(12)
	_check(visual.motion == &"SlideLoop" and runner.position.z < before - 1.5 and runner.lane == 0, "Slide momentum and lane change")
	# A ceiling on the floor's layer must also prevent standing.
	var ceiling := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, .3, 30)
	shape.shape = box
	ceiling.add_child(shape)
	ceiling.position = runner.position + Vector3(0, 1.15, -8)
	game.add_child(ceiling)
	await _frames(40)
	_check(runner.state == Player.State.SLIDING and visual.motion == &"SlideLoop", "Hold low under solid-layer ceiling")
	menu.open()
	before = visual.playback.get_current_play_position()
	await _frames(3)
	_check(visual.playback.get_current_play_position() == before, "Pause in slide")
	menu.close()
	ceiling.queue_free()
	await _frames(3)
	_check(visual.motion == &"SlideExit" and not runner.standing.disabled and runner.sliding.disabled, "Clearance and slide recovery")
	await _frames(15)
	_check(visual.motion == &"Run", "Return to running")
	# Exercise different support legs and points in the run cycle on entry.
	for offset in [5, 11, 17]:
		await _frames(offset)
		runner.command(&"slide")
		await _frames(64)
		_check(visual.motion == &"Run", "Repeated slide recovery")
	_sample_blends = false
	print("Live slide transition minimum mesh height: ", _live_minimum)
	_check(_live_minimum >= -.005, "Live crossfade ground contact")
	runner.forward_scale = 0.0
	await _frames(8)
	_check(visual.motion == &"Idle", "Idle state")
	runner.forward_scale = 1.0
	runner.command(&"slide")
	await _frames(12)
	runner.stop()
	before = visual.playback.get_current_play_position()
	await _frames(4)
	_check(visual.playback.get_current_play_position() == before, "Game over holds slide pose")
	game.get_node("Overlay/Restart").pressed.emit()
	await scene_changed
	visual = current_scene.get_node("Runner/Visual")
	_check(visual.motion == &"Run" and visual.playback.get_current_play_position() < .04, "Restart phase")
	await _frames(5)
	_check(visual.playback.get_current_play_position() > .04, "Restart playback")
	current_scene.loadout.path = ""
	DirAccess.remove_absolute(Raid.save_path)
	print("Runner animation tests failed" if failed else "Runner animation tests passed")
	quit(1 if failed else 0)

