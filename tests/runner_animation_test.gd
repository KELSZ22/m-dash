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
	for name in visual.STATES + [&"Sprint", &"PressureSprint", &"DashSprint", &"Tag"]:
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
			_check(shoulders.z > hips.z + .28 and hand.z > shoulders.z + .08
				and _global_pose(skeleton, skeleton.find_bone("Hand.L")).origin.z < hips.z,
				"Forward slide lean with the palm ahead and the free arm trailing")
			_check(hips.y < .22 and _global_pose(skeleton, lead).origin.z - hips.z > .7,
				"Low hip and extended lead leg")
			_check(hand.y < .09, "Supporting wrist near roof")
			_apply(clip, skeleton, clip.length * .25)
			_check(absf(_global_pose(skeleton, pelvis).origin.y - hips.y) > .005,
				"Weight shifts during sustain")
		if name in [&"SlideSustain", &"HitSlide"]:
			_check(maximum <= 1.02, "Slide fits low collider")
	var normal_reach := 0.0
	for name in visual.STRIDES:
		var clip := visual.motion_library.get_animation(name)
		var back := INF
		var front := -INF
		var start := Vector3.ZERO
		var drift := 0.0
		var lift := 0.0
		var low_hip := INF
		var high_hip := -INF
		for track in clip.get_track_count():
			if clip.track_get_type(track) != Animation.TYPE_ROTATION_3D:
				continue
			var previous: Quaternion = clip.track_get_key_value(track, 0)
			for key in range(1, clip.track_get_key_count(track)):
				var next: Quaternion = clip.track_get_key_value(track, key)
				_check(previous.dot(next) > cos(deg_to_rad(10.0) * .5),
					"Continuous sprint rotation %s %s" % [name, clip.track_get_path(track)])
				previous = next
		for frame in 128:
			_apply(clip, skeleton, frame * clip.length / 128.0)
			var height := _global_pose(skeleton, skeleton.find_bone("Pelvis")).origin.y
			low_hip = minf(low_hip, height)
			high_hip = maxf(high_hip, height)
			var ankle := _global_pose(skeleton, skeleton.find_bone("Foot.L")).origin
			back = minf(back, ankle.z)
			front = maxf(front, ankle.z)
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
		if name == &"DashSprint":
			_check(front - back > normal_reach + .065, "Dash extends farther than maximum normal sprint")
		else:
			normal_reach = maxf(normal_reach, front - back)
		print(name, " ankle range ", front - back, " stance drift in metres ", drift, " and ankle lift ", lift)
		_check(drift < .005 and lift > .3, "Planted foot and knee recovery")
		_check(high_hip - low_hip < .06 and high_hip - low_hip > .03, "Controlled pelvic compression")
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
		var slant: float = [31.0, 35.5, 37.0, 41.5][visual.STRIDES.find(name)]
		_check(absf((lean_range.x + lean_range.y) * .5 - slant) < .3, "Authored body slant " + name)
		var excursion := lean_range.y - lean_range.x
		_check(excursion > 2.8 and excursion < 3.5, "Controlled phase-dependent posture " + name)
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


func _check_live_strides() -> void:
	for metres in [0, 10000]:
		var game := MAIN.instantiate() as Raid
		game.preview_distance = metres
		root.add_child(game)
		game.runner.collision_mask = 1
		var visual := game.runner.get_node("Visual") as Visual
		await _frames(24)
		var support := -1
		var anchor := Vector3.ZERO
		var contacts := 0
		var previous := visual.playback.get_current_play_position()
		for tick in 120:
			await physics_frame
			var time := visual.playback.get_current_play_position()
			var length := visual.playback.get_current_length()
			var step := fposmod(time - previous, length) / length
			var cadence := visual.cadence_for(-game.runner.velocity.z)
			_check(absf(step * Engine.physics_ticks_per_second - cadence) < .001, "Steady body cadence")
			previous = time
			var leg := 1 if time >= length * .5 else 0
			var ankle := visual._bone_pose(visual._legs[leg].z).origin
			if ankle.y > .112:
				support = -1
				continue
			var world := visual._skeleton.global_transform * ankle
			if support == leg:
				_check(world.distance_to(anchor) < .005, "Support foot stays on the roof")
				contacts += 1
			support = leg
			anchor = world
		_check(contacts >= 2, "Sampled consecutive support frames at %d metres" % metres)
		game.free()


# A warning at the speed cap must still change the pose. Check the shared
# clock every tick, including when a previously silent clip starts to mix.
func _check_pressure_at_speed(visual: Visual) -> void:
	var length := visual.playback.get_current_length()
	var previous := visual.playback.get_current_play_position()
	for active in [true, false]:
		visual.under_pressure = active
		var last := float(not active)
		for tick in 12:
			await physics_frame
			var now := visual.playback.get_current_play_position()
			var step := fposmod(now - previous, length)
			_check(absf(step - visual.playback_rate / Engine.physics_ticks_per_second) < .001,
				"Warning preserves the current stride")
			var mix: float = visual.tree.get("parameters/Run/Warning/blend_amount")
			_check(absf(mix - last) < .24 and (mix >= last if active else mix <= last),
				"Warning eases continuously")
			last = mix
			previous = now
		_check(last == float(active) and visual.tree.get("parameters/Run/Pace/blend_amount") == 1.0,
			"Pressure and high-speed sprint have independent weights")


func _run() -> void:
	await _check_stride_exits()
	await _check_live_strides()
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
	_check(is_equal_approx(visual.playback_rate, runner.running_speed * .45 / visual.AUTHORED_SPEED), "Slow motion cadence")
	runner.forward_scale = 1.7
	await _frames(8)
	_check(visual.motion == &"Sprint" and visual.cadence_for(17.0) < 17.0 / visual.stride_metres - .4,
		"Sprint lengthens the stride instead of racing the cycle")
	_check(visual.stride_length_for(17.0) > visual.stride_metres + .4, "Faster pace opens the stride")
	_check(visual.cadence_for(25.0) <= visual.maximum_cadence + .001, "Top pace keeps a capped cadence")
	runner.forward_scale = 1.0
	await _frames(16)
	var run_lean := _live_lean(visual, skeleton)
	_check(is_equal_approx(visual.stride_intensity, visual.intensity_for(runner.running_speed))
		and visual.stride_intensity > .35, "Base pace engages the high-speed pose")
	runner.forward_scale = game.difficulty.config.maximum_speed / runner.running_speed
	await _frames(24)
	_check(visual.stride_intensity == 2.0, "Top pace reaches maximum sprint without Dash")
	_check(_live_lean(visual, skeleton) > run_lean + 2.5, "Acceleration adds a controlled forward lean")
	_check(visual.stride_length_for(25.0) > visual.stride_length_for(10.0) + 3.0, "Top pace opens the stride")
	await _check_pressure_at_speed(visual)
	runner.forward_scale = 1.0
	_sample_blends = true
	_check(game.get_node("Parkour").activate(1), "Dash from sprint")
	await _frames(16)
	_check(visual.tree.get("parameters/Run/Boost/blend_amount") == 1.0, "Dash reaches its dedicated clip")
	await _frames(38)
	_check(visual.tree.get("parameters/Run/Boost/blend_amount") == 0.0, "Release Dash into sprint")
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
		var last_stride := -1.0
		for tick in 68:
			await _frames(1)
			if visual.is_striding() and &"SlideExit" in sequence:
				var time := visual.playback.get_current_play_position()
				if last_stride >= 0.0:
					var step := fposmod(time - last_stride, visual.playback.get_current_length())
					_check(step > 0.0 and step < .05, "Slide exit advances past the matched strike")
				last_stride = time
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
