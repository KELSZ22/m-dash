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
			# The test roof is at world Y=0. During takeoff the body origin
			# is already above it, so include its displacement in live samples.
			var minimum := _mesh_bounds(visual.body, skeleton).x + skeleton.global_position.y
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
	var base := preload("res://assets/models/characters/runner_rig.scn").instantiate()
	var original := base.get_node("Athlete/Skeleton3D") as Skeleton3D
	_check(visual.body.skin != null and skeleton.get_bone_count() == 58, "Articulated hero")
	for i in original.get_bone_count():
		_check(skeleton.get_bone_name(i) == original.get_bone_name(i) and
			skeleton.get_bone_parent(i) == original.get_bone_parent(i) and
			skeleton.get_bone_rest(i).is_equal_approx(original.get_bone_rest(i)), "Preserve base joint %d" % i)
	base.free()
	_check_joint_motion(visual, skeleton)
	for name in visual.STATES + [&"Sprint", &"DashSprint", &"Tag"]:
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
		var samples := 256 if name in visual.STRIDES else 20
		if name.begins_with("Slide"):
			samples = 64
		for frame in range(samples + 1):
			_apply(clip, skeleton, clip.length * frame / float(samples))
			var bounds := _mesh_bounds(visual.body, skeleton)
			minimum = minf(minimum, bounds.x)
			maximum = maxf(maximum, bounds.y)
		print(name, " skinned vertex height range: ", minimum, " to ", maximum)
		_check(minimum >= (0.0 if samples >= 64 else -.005), "Ground clipping " + name)
		if name in visual.STRIDES:
			_check(minimum < .002, "Grounded foot contact " + name)
		if name == &"SlideSustain":
			_check(clip.loop_mode == Animation.LOOP_LINEAR, "Sustain must loop")
			var pelvis := skeleton.find_bone("Pelvis")
			var lead := skeleton.find_bone("Foot.L")
			var wrist := skeleton.find_bone("Hand.R")
			var hips := _global_pose(skeleton, pelvis).origin
			var shoulders := _global_pose(skeleton, skeleton.find_bone("Neck")).origin
			var hand := _global_pose(skeleton, wrist).origin
			_check(shoulders.z < hips.z - .35 and hand.z < hips.z - .60,
				"Deep slide lean with the brace behind the shoulders")
			_check(hips.y < .14 and _global_pose(skeleton, lead).origin.z - hips.z > .65,
				"Low hip and extended lead leg")
			_check(hand.y < .08, "Supporting wrist near roof")
			_apply(clip, skeleton, clip.length * .25)
			_check(absf(_global_pose(skeleton, pelvis).origin.y - hips.y) > .005,
				"Weight shifts during sustain")
		if name in [&"SlideSustain", &"HitSlide"]:
			_check(maximum <= 1.02, "Slide fits low collider")
	for name in visual.STRIDES:
		var clip := visual.motion_library.get_animation(name)
		var start := Vector3.ZERO
		var drift := 0.0
		var lift := 0.0
		for frame in 128:
			_apply(clip, skeleton, frame * clip.length / 128.0)
			var ankle := _global_pose(skeleton, skeleton.find_bone("Foot.L")).origin
			if frame == 0:
				start = ankle
			if frame <= 16:
				drift = maxf(drift, absf(ankle.z + visual.stride_metres * frame / 128.0 - start.z))
				_check(absf(ankle.y - .120) < .016, "Foot contact height")
			if frame == 0 or frame == 64:
				var other := _global_pose(skeleton, skeleton.find_bone("Foot.R")).origin
				var wrist := _global_pose(skeleton, skeleton.find_bone("Hand.L")).origin
				var opposite := _global_pose(skeleton, skeleton.find_bone("Hand.R")).origin
				_check((ankle.z - other.z) * (wrist.z - opposite.z) < 0.0, "Arm/leg opposition")
			lift = maxf(lift, ankle.y - start.y)
		print(name, " stance drift in metres ", drift, " and ankle lift ", lift)
		_check(drift < .005 and lift > .3, "Planted foot and knee recovery")
	_check_posture(visual, skeleton)
	visual.playback.start(&"Run")
	visual.tree.advance(0.0)


func _forward_lean(direction: Vector3) -> float:
	return rad_to_deg(atan2(direction.z, direction.y))


func _live_lean(visual: Visual, skeleton: Skeleton3D) -> float:
	var hips := _global_pose(skeleton, skeleton.find_bone("Pelvis")).origin
	var neck := _global_pose(skeleton, skeleton.find_bone("Neck")).origin
	return _forward_lean(neck - hips)


func _check_posture(visual: Visual, skeleton: Skeleton3D) -> void:
	for name in visual.STRIDES:
		var clip := visual.motion_library.get_animation(name)
		_check(is_equal_approx(clip.length, .48), "Eight sprint poses in 480 ms")
		var lean_range := Vector2(INF, -INF)
		var head_range := Vector2(INF, -INF)
		for frame in 32:
			_apply(clip, skeleton, clip.length * frame / 32.0)
			var hips := _global_pose(skeleton, skeleton.find_bone("Pelvis"))
			var neck := _global_pose(skeleton, skeleton.find_bone("Neck"))
			var head := _global_pose(skeleton, skeleton.find_bone("Head"))
			if frame % 4 == 0:
				var support := ".L" if frame < 16 else ".R"
				var swing := ".R" if frame < 16 else ".L"
				var foot := _global_pose(skeleton, skeleton.find_bone("Foot" + support)).origin
				var heel := _global_pose(skeleton, skeleton.find_bone("Foot" + swing)).origin
				var knee := _global_pose(skeleton, skeleton.find_bone("Shin" + swing)).origin
				match frame % 16:
					0: _check(foot.z > .33 and foot.y < .13 and heel.z < -.45, "Strike " + support)
					4: _check(foot.y < .13 and hips.origin.y < .82, "Absorb " + support)
					8: _check(heel.y > .59 and knee.z > .2, "Passing " + support)
					12: _check(foot.z < -.60 and foot.y > .34 and heel.y > .4
						and knee.y > hips.origin.y - .08, "Knee drive in flight " + support)
			var lean := _forward_lean(neck.origin - hips.origin)
			lean_range.x = minf(lean_range.x, lean)
			lean_range.y = maxf(lean_range.y, lean)
			var head_pitch := _forward_lean(head.basis.y)
			head_range.x = minf(head_range.x, head_pitch)
			head_range.y = maxf(head_range.y, head_pitch)
			_check(_forward_lean(hips.basis.y) >= 7.0 and _forward_lean(hips.basis.y) <= 11.5,
				"Subtle forward hip tilt " + name)
			for side in [".L", ".R"]:
				var hip := _global_pose(skeleton, skeleton.find_bone("Thigh" + side)).origin
				var joint := _global_pose(skeleton, skeleton.find_bone("Shin" + side)).origin
				var ankle := _global_pose(skeleton, skeleton.find_bone("Foot" + side)).origin
				var toe := _global_pose(skeleton, skeleton.find_bone("Toes" + side)).origin
				var outward := 1.0 if side == ".L" else -1.0
				_check(ankle.x * outward > .04 and ankle.x * outward < .08,
					"Separate foot tracks under the hips " + name + side)
				_check(absf(joint.x - hip.x) < .03 and absf(joint.x - ankle.x) < .03,
					"Knee stays aligned through heel recovery " + name + side)
				_check(absf(toe.x - ankle.x) < .01, "Forward toe alignment " + name + side)
				var shoulder := _global_pose(skeleton, skeleton.find_bone("UpperArm" + side)).origin
				var elbow := _global_pose(skeleton, skeleton.find_bone("Forearm" + side)).origin
				var wrist := _global_pose(skeleton, skeleton.find_bone("Hand" + side)).origin
				var hand_axis := _global_pose(skeleton, skeleton.find_bone("Hand" + side)).basis.y
				if (side == ".L" and frame == 12) or (side == ".R" and frame == 28):
					_check(hand_axis.y > .55 and hand_axis.x * (1 if side == ".L" else -1) < -.2,
						"Lead hand rises inward " + name)
				var flexion := rad_to_deg((elbow - shoulder).angle_to(wrist - elbow))
				_check(flexion >= 78.0 and flexion <= 112.0, "Athletic elbow flexion " + name)
		var slant := visual.STRIDES.find(name)
		var minimum := 19.0 if slant == 0 else (22.4 if slant == 1 else 25.4)
		var maximum := 22.6 if slant == 0 else (25.6 if slant == 1 else 28.4)
		_check(lean_range.x >= minimum and lean_range.y <= maximum, "Reference body slant " + name)
		_check(lean_range.y - lean_range.x > 1.0, "Phase-dependent posture " + name)
		_check(absf(head_range.x) < 7.0 and head_range.y - head_range.x < .15, "Stable forward gaze " + name)
		print(name, " torso slant degrees: ", lean_range, "; head pitch: ", head_range)


func _check_joint_motion(visual: Visual, skeleton: Skeleton3D) -> void:
	var joints := Visual.JointPose.new(skeleton)
	var fingers: Array[int] = []
	for digit in ["Thumb", "Index", "Middle", "Ring", "Little"]:
		for n in range(1, 4):
			fingers.append(skeleton.find_bone(digit + str(n) + ".R"))
	for name in [&"Run", &"speed_vault", &"SlideSustain", &"HitBrace", &"ClimbOverRecovery"]:
		var clip := visual.motion_library.get_animation(name)
		var ticks := roundi(clip.length * 60)
		for i in range(ticks + 1):
			var phase := float(i) / ticks
			_apply(clip, skeleton, phase * clip.length)
			var wrist := skeleton.find_bone("Hand.R")
			var start := _global_pose(skeleton, wrist).origin
			joints.apply(name, phase, 1.0 / 60.0)
			_check(start.distance_to(_global_pose(skeleton, wrist).origin) < .0001, "Keep wrist path " + name)
			for side in [".L", ".R"]:
				var hand := _global_pose(skeleton, skeleton.find_bone("Hand" + side))
				var arm := _global_pose(skeleton, skeleton.find_bone("Forearm" + side))
				_check(hand.basis.y.angle_to(arm.basis.y) < deg_to_rad(74), "Wrist bend " + name)
			if i == ticks / 2:
				for bone in fingers:
					var rest := skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
					var curl := rest.angle_to(skeleton.get_bone_pose_rotation(bone))
					if name == &"Run":
						_check(curl > .2, "Running finger curl")
					elif name in [&"speed_vault", &"SlideSustain"]:
						_check(curl < .02, "Open contact hand " + name)
	skeleton.reset_bone_poses()


# The largest leg swap occurs when the takeoff clip leads with the
# opposite foot. Exercise both sides without delaying the actual input.
func _check_stride_exits() -> void:
	for action in [&"jump", &"slide"]:
		var peak := 0.0
		for offset in range(0, 30, 3):
			var game := MAIN.instantiate() as Raid
			root.add_child(game)
			game.runner.collision_mask = 1
			var visual := game.runner.get_node("Visual") as Visual
			await _frames(6 + offset)
			var previous: Array[Vector3] = []
			for leg in visual._legs:
				previous.append(visual._bone_pose(leg.z).origin)
			game.runner.command(action)
			for tick in 8:
				await physics_frame
				if tick == 0:
					_check(visual.motion == (&"JumpStart" if action == &"jump" else &"SlideEnter"),
						"Immediate sprint exit " + action)
				for i in previous.size():
					var ankle := visual._bone_pose(visual._legs[i].z).origin
					peak = maxf(peak, ankle.distance_to(previous[i]))
					previous[i] = ankle
			game.free()
		_check(peak < .35, "Smooth ankle travel entering " + action)


func _run() -> void:
	await _check_stride_exits()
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
	var skeleton := visual.body.get_node(visual.body.skeleton) as Skeleton3D
	var head := skeleton.find_bone("Head")
	var left := skeleton.global_transform * _global_pose(skeleton, head)
	_check(left.origin.x < runner.position.x - .012 and visual._bank < -4.0 and runner.rotation == Vector3.ZERO,
		"Lane bank follows travel without rotating collider")
	_check(absf(left.basis.y.x) < .01, "Level gaze while banking")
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
	_check(visual.motion == &"Sprint" and visual.cadence_for(17.0) < 17.0 / visual.stride_metres - .4,
		"Sprint lengthens the stride instead of racing the cycle")
	_check(visual.stride_length_for(17.0) > visual.stride_metres + .4, "Faster pace opens the stride")
	_check(visual.cadence_for(25.0) <= visual.maximum_cadence + .001, "Top pace keeps a capped cadence")
	runner.forward_scale = 1.0
	await _frames(16)
	var run_lean := _live_lean(visual, skeleton)
	_check(visual.stride_intensity < .08, "Base pace keeps the athletic run posture")
	runner.forward_scale = 2.5
	await _frames(24)
	_check(visual.stride_intensity > .92, "Top pace blends into the sprint posture")
	_check(_live_lean(visual, skeleton) > run_lean + 2.5, "Acceleration adds a controlled forward lean")
	_check(visual.stride_length_for(25.0) > visual.stride_length_for(10.0) + 3.0, "Top pace opens the stride")
	runner.forward_scale = 1.0
	_sample_blends = true
	_check(game.get_node("Parkour").activate(1), "Dash from sprint")
	await _frames(54)
	print("Live dash minimum mesh height: ", _live_minimum)
	_check(_live_minimum >= 0, "Live dash foot contact")
	_live_minimum = INF
	runner.command(&"jump")
	await _frames(4)
	_check(visual.motion == &"JumpStart", "Jump state")
	await _frames(8)
	_check(visual.motion == &"JumpRise", "Athletic rise")
	await _frames(12)
	_check(visual.motion == &"JumpApex", "Apex near zero vertical speed")
	await _frames(5)
	_check(visual.motion == &"Fall", "Fall state")
	var landed := false
	for i in 30:
		await _frames(1)
		landed = landed or visual.motion == &"LandNormal"
	_check(landed and visual.motion == &"Run", "Land recovery")
	_check(absf(visual._bank) < .001, "Bank clears during jump")
	runner.command(&"move_right")
	await _frames(6)
	var right := skeleton.global_transform * _global_pose(skeleton, head)
	_check(right.origin.x > runner.position.x + .012 and visual._bank > 4.0, "Right lane bank")
	runner.command(&"move_left")
	await _frames(16)
	runner.command(&"slide")
	await _frames(3)
	_check(visual.motion == &"SlideEnter" and runner.standing.disabled and not runner.sliding.disabled, "Slide entry collision")
	_check(visual.scale == Vector3.ONE, "No visual squashing")
	before = runner.position.z
	runner.command(&"slide")
	runner.command(&"move_right")
	await _frames(12)
	_check(visual.motion == &"SlideSustain" and runner.position.z < before - 1.5 and runner.lane == 0, "Slide momentum and lane change")
	# A ceiling on the floor's layer must also prevent standing.
	var ceiling := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(8, .3, 30)
	shape.shape = box
	ceiling.add_child(shape)
	ceiling.position = runner.position + Vector3(0, 1.22, -8)
	game.add_child(ceiling)
	runner.command(&"jump")
	await _frames(40)
	_check(runner.state == Player.State.SLIDING and visual.motion == &"SlideSustain", "Hold low under solid-layer ceiling")
	menu.open()
	before = visual.playback.get_current_play_position()
	await _frames(3)
	_check(visual.playback.get_current_play_position() == before, "Pause in slide")
	menu.close()
	ceiling.queue_free()
	await _frames(3)
	_check(visual.motion == &"SlideExit" and not runner.standing.disabled and runner.sliding.disabled, "Clearance and slide recovery")
	await _frames(18)
	_check(visual.motion == &"Run", "Return to running")
	# Exercise different support legs and points in the run cycle on entry.
	for offset in [5, 11, 17]:
		await _frames(offset)
		runner.command(&"slide")
		var sequence: Array[StringName] = []
		for tick in 68:
			await _frames(1)
			if sequence.is_empty() or sequence.back() != visual.motion:
				sequence.append(visual.motion)
		_check(sequence == [&"SlideEnter", &"SlideSustain", &"SlideExit", &"Run"],
			"One continuous slide, got %s" % [sequence])
	_sample_blends = false
	print("Live jump and slide minimum mesh height: ", _live_minimum)
	_check(_live_minimum >= -.005, "Live crossfade ground contact")
	runner.forward_scale = 0.0
	await _frames(8)
	_check(visual.motion == &"Idle", "Idle state")
	await _check_impacts(runner, visual, skeleton)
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


func _check_impacts(runner: Player, visual: Visual, skeleton: Skeleton3D) -> void:
	var previous := INF
	var pelvis := skeleton.find_bone("Pelvis")
	for i in 3:
		var expected: StringName = Visual.LANDINGS[i]
		runner.position.y += [0.35, 1.9, 3.6][i]
		var minimum := INF
		var recovered := false
		for tick in 56:
			await _frames(1)
			if visual.motion in Visual.LANDINGS:
				_check(runner.is_on_floor() and visual.motion == expected, "Confirmed impact " + expected)
				minimum = minf(minimum, _global_pose(skeleton, pelvis).origin.y)
			if visual.motion == &"Recovery":
				recovered = true
		print(expected, " lowest pelvis ", minimum)
		_check(recovered and minimum < previous - .04, "Progressive impact depth " + expected)
		previous = minimum
	runner.position.y += .35
	for tick in 20:
		await _frames(1)
		if visual.motion == &"LandLight":
			break
	runner.command(&"jump")
	await _frames(2)
	_check(visual.motion == &"JumpStart", "Impact does not lock input")
	await _frames(65)
