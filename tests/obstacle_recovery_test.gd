## Godot --headless --fixed-fps 60 --script tests/obstacle_recovery_test.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const Player = preload("res://features/player/runner.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const Catcher = preload("res://features/catcher/catcher.gd")
const Recovery = preload("res://features/player/recovery/obstacle_recovery_controller.gd")
const Definition = preload("res://features/player/recovery/obstacle_recovery.gd")
const Planner = preload("res://world/chunks/route_planner.gd")
const Movement = preload("res://features/player/movement_config.gd")
const WALL = preload("res://world/obstacles/wall.tscn")
const HURDLE = preload("res://world/obstacles/lane_hurdle.tscn")
const BEAM = preload("res://world/obstacles/lane_beam.tscn")
const WIDE_BEAM = preload("res://world/obstacles/beam.tscn")
const POST = preload("res://world/obstacles/side_post.tscn")
const DEBRIS = preload("res://world/obstacles/debris.tscn")

var failed := false
var scenario := ""
var game: Raid
var runner: Player
var visual: Visual
var recovery: Recovery
var catcher: Catcher
var hits: Array[StringName] = []
var starts := 0
var results: Array[bool] = []


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error("%s: %s" % [scenario, label])


func _bind(raid: Raid) -> void:
	game = raid
	runner = game.runner
	visual = runner.get_node("Visual")
	recovery = runner.get_node("Recovery")
	catcher = game.get_node("Catcher")
	game.get_node("RunnerInput").set_process_unhandled_input(false)
	hits.clear()
	results.clear()
	starts = 0
	runner.get_node("Impact").penalty.connect(func(clip: StringName, _s: float) -> void: hits.append(clip))
	recovery.recovery_started.connect(func(_c: int, _clip: StringName) -> void: starts += 1)
	recovery.recovery_finished.connect(func(_c: int, ok: bool) -> void: results.append(ok))


func _start(label: String, lane: int = 0) -> void:
	scenario = label
	if is_instance_valid(game):
		game.free()
		await process_frame
	var raid := MAIN.instantiate() as Raid
	root.add_child(raid)
	current_scene = raid
	_bind(raid)
	for chunk in game.course.chunks:
		chunk.clear_row()
	await _frames(6)
	if lane != 0:
		runner.command(&"move_left" if lane < 0 else &"move_right")
		await _frames(20)


func _frames(count: int) -> void:
	for tick in count:
		await physics_frame


func _place(scene: PackedScene, x: float, ahead: float) -> StaticBody3D:
	var body := scene.instantiate() as StaticBody3D
	game.add_child(body)
	body.position = Vector3(x, 0, runner.position.z - ahead)
	return body


func _await_hit(limit: int = 90) -> bool:
	for tick in limit:
		await physics_frame
		if not hits.is_empty():
			return true
	_check(false, "Expected a qualifying collision")
	return false


func _await_phase(expected: StringName, limit: int = 40) -> bool:
	for tick in limit:
		if visual.phase == expected:
			return true
		await physics_frame
	_check(false, "Expected phase " + expected)
	return false


## Probe the whole outfit. A sparse sample can miss the lowest knee fold.
func _mesh_probe(bodies: Array[StaticBody3D]) -> Vector2:
	var skeleton := visual.body.get_node(visual.body.skeleton) as Skeleton3D
	var skin := visual.body.skin
	var matrices: Array[Transform3D] = []
	for bind in skin.get_bind_count():
		var bone := skin.get_bind_bone(bind)
		if not skin.get_bind_name(bind).is_empty():
			bone = skeleton.find_bone(skin.get_bind_name(bind))
		matrices.append(skeleton.global_transform * visual._bone_pose(bone) * skin.get_bind_pose(bind))
	var boxes: Array[AABB] = []
	for body in bodies:
		if body.visible and body.collision_layer != 0:
			var shape := body.get_node("Collision") as CollisionShape3D
			var size := (shape.shape as BoxShape3D).size
			boxes.append(AABB(shape.global_position - size * .5, size))
	var arrays := visual.body.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var influences := bones.size() / vertices.size()
	var depth := 0.0
	var low := INF
	for vertex in vertices.size():
		var point := Vector3.ZERO
		for influence in influences:
			var slot := vertex * influences + influence
			point += (matrices[bones[slot]] * vertices[vertex]) * weights[slot]
		low = minf(low, point.y)
		for box in boxes:
			if box.has_point(point):
				var inner := (point - box.position).min(box.end - point)
				depth = maxf(depth, minf(inner.x, minf(inner.y, inner.z)))
	return Vector2(depth, low)


## Follow one recovery to the end and enforce the shared continuity rules.
func _observe(bodies: Array[StaticBody3D], expected: StringName, solid: bool = true) -> Array[StringName]:
	var seen: Array[StringName] = []
	var phases: Array[StringName] = []
	var last := runner.global_position
	var start_z := runner.global_position.z
	var recoiled := false
	var crouched := false
	var idle := 0
	var longest_idle := 0
	var deepest := 0.0
	var late_depth := 0.0
	var lowest := INF
	var ticks := 0
	var camera := game.get_node("FollowCamera") as Camera3D
	var last_camera := camera.global_position
	var camera_step := 0.0
	var frame := root.get_visible_rect().size
	var hidden := 0
	var brace_time := -1.0
	var recoil_ticks := 0
	while ticks < 170:
		if not seen.has(visual.motion):
			seen.append(visual.motion)
		if visual.phase != &"" and not phases.has(visual.phase):
			phases.append(visual.phase)
		if runner.global_position.z > start_z + .03 or last.distance_to(runner.global_position) > .0 and runner.velocity.z > .2:
			recoiled = true
		if runner.state == Player.State.RECOVERING and runner.body_height() < 1.05:
			crouched = true
		if visual.phase == &"ImpactRecoil" and visual.motion == &"HitBrace":
			var time := visual.playback.get_current_play_position()
			_check(time > brace_time, "Recoil playback advances on every physics tick")
			brace_time = time
			recoil_ticks += 1
		var probe := _mesh_probe(bodies)
		deepest = maxf(deepest, probe.x)
		if not recovery.in_impact_sequence() and ticks > 6:
			late_depth = maxf(late_depth, probe.x)
		lowest = minf(lowest, probe.y)
		if solid and recovery.active:
			for body in bodies:
				_check(body.visible and body.collision_layer != 0, "Obstacle stays solid during recovery")
		_check(int(not runner.standing.disabled) + int(not runner.sliding.disabled)
			+ int(not runner.recovering.disabled) == 1, "Exactly one collision shape")
		_check((runner.state == Player.State.RECOVERING) == not runner.recovering.disabled, "Recovery shape follows state")
		for height in [.05, 1.0]:
			var screen := camera.unproject_position(runner.global_position + Vector3(0, height, 0))
			if screen.x < 0 or screen.x > frame.x or screen.y < 0 or screen.y > frame.y:
				hidden += 1
		if not runner.reacting and runner.stumble_scale >= .999 and visual.motion == &"Run":
			break
		await physics_frame
		ticks += 1
		var step := runner.global_position - last
		last = runner.global_position
		_check(step.length() < .32, "No position jump (%.2f m)" % step.length())
		camera_step = maxf(camera_step, (camera.global_position - last_camera).length())
		last_camera = camera.global_position
		idle = idle + 1 if step.length() < .012 else 0
		longest_idle = maxi(longest_idle, idle)
	print("%-26s %2d ticks  start depth %.3f  settled depth %.3f  lowest %.3f  held %d  camera step %.2f  %s  %s" % [
		scenario, ticks, deepest, late_depth, lowest, longest_idle, camera_step, seen, phases])
	_check(ticks < 170, "Returns to Run")
	_check(expected in seen, "Plays " + expected)
	_check(&"Idle" not in seen, "No idle pose")
	_check(hits.size() == 1 and starts == (1 if solid else 0), "One penalty and one recovery")
	_check(longest_idle <= 12, "Delay stays brief")
	if solid:
		_check(&"ObstacleImpact" in phases, "Impact phase is visible")
		_check(&"ImpactRecoil" in phases, "Recoil phase is visible")
		if &"HitBrace" in seen:
			_check(recoil_ticks >= 10, "Visible continuous recoil")
			_check(deepest < .06, "Brace and path clear the obstacle")
		if expected.begins_with("LaneRedirect"):
			_check(ticks >= 57 and ticks <= 65, "Full redirect and acceleration take about one second")
		_check(recoiled or expected.begins_with("HitSide"), "Visible backward recoil")
		var impact_clip := seen.find(&"HitBrace")
		if impact_clip < 0:
			impact_clip = seen.find(&"HitAirborne")
		if impact_clip < 0:
			impact_clip = seen.find(&"HitSlide")
		if impact_clip < 0:
			impact_clip = seen.find(&"HitSideLeft")
		if impact_clip < 0:
			impact_clip = seen.find(&"HitSideRight")
		var recovery_at := seen.find(expected)
		if expected.begins_with("Hit"):
			_check(impact_clip >= 0, "Impact clip plays first")
		else:
			_check(impact_clip >= 0 and recovery_at > impact_clip, "Impact precedes recovery")
		if expected == &"CrouchRecovery":
			_check(crouched, "Crouch shape fits the gap")
	_check(lowest > -.03, "No floor penetration")
	_check(late_depth < .12, "Body stays outside the obstacle")
	_check(camera_step < .45 and hidden == 0, "Camera follows with the body in frame")
	_check(runner.is_on_floor() and absf(runner.position.y) < .02, "Grounded")
	_check(is_equal_approx(runner.position.x, runner.lane * runner.lane_width), "Ends on a lane centre")
	_check(catcher.state == Catcher.RunState.WARNING or solid == false or catcher.recovery_progress == 0.0, "Warned")
	return seen


func _run() -> void:
	_definitions()
	_generator()
	await _overhead()
	await _barrier()
	await _walls()
	await _minor_and_side()
	await _catcher_rules()
	await _interruptions()
	print("Obstacle recovery tests failed" if failed else "Obstacle recovery tests passed")
	quit(1 if failed else 0)


func _definitions() -> void:
	scenario = "Definitions"
	var expected := {WALL: Definition.Category.HIGH_WALL, HURDLE: Definition.Category.LOW_BARRIER,
		BEAM: Definition.Category.LOW_OVERHEAD, WIDE_BEAM: Definition.Category.LOW_OVERHEAD,
		POST: Definition.Category.SIDE_OBSTACLE, DEBRIS: Definition.Category.MINOR_OBSTACLE}
	for scene: PackedScene in expected:
		var body := scene.instantiate() as StaticBody3D
		_check(body.has_meta(&"recovery") and Recovery.definition_of(body).category == expected[scene], "Category metadata")
		body.free()
	var bare := StaticBody3D.new()
	_check(Recovery.definition_of(bare).category == Definition.Category.HIGH_WALL, "Unmarked obstacles default to walls")
	bare.free()


func _generator() -> void:
	scenario = "Generator"
	var profile := load("res://world/chunks/default_course.tres")
	var walls := 0
	for course_seed in 100:
		var planner := Planner.new(profile, course_seed, Movement.new())
		for index in 200:
			var row := planner.next()
			for slot in 3:
				if row.hazards[slot] == 0:
					walls += 1
					_check(Planner.wall_has_escape(row, slot), "Wall without an adjacent open lane")
	print("Generator: %d walls in 20,000 rows, all escapable" % walls)


func _overhead() -> void:
	for wide in [false, true]:
		await _start("Failed slide wide" if wide else "Failed slide")
		var beam := _place(WIDE_BEAM if wide else BEAM, 0, 4)
		if await _await_hit():
			_check(visual.phase == &"ObstacleImpact" and visual.motion.begins_with("Hit"),
				"Failed slide opens with an impact, not a crouch")
			_check(runner.state != Player.State.RECOVERING, "Standing shape through the first impact")
			var seen := await _observe([beam], &"CrouchRecovery")
			_check(&"SlideSustain" not in seen and &"SlideEnter" not in seen, "Distinct from a slide")
			_check(runner.position.z < beam.position.z - .7 and results == [true], "Passed beneath")
	await _start("Jump into overhead")
	var high := _place(BEAM, 0, 5.2)
	await _frames(8)
	runner.command(&"jump")
	if await _await_hit():
		await _observe([high], &"CrouchRecovery")
		_check(results == [true], "Drops, then ducks through")
	await _start("Successful slide")
	_place(BEAM, 0, 5)
	await _frames(10)
	runner.command(&"slide")
	await _frames(60)
	_check(hits.is_empty() and starts == 0 and catcher.state == Catcher.RunState.SAFE, "Clean slide has no recovery")


func _barrier() -> void:
	await _start("Failed jump")
	var low := _place(HURDLE, 0, 4)
	if await _await_hit():
		var peak := 0.0
		var top := .85
		_check(visual.phase == &"ObstacleImpact" and visual.motion.begins_with("Hit"),
			"Failed jump opens with an impact, not a climb")
		_check(runner.state != Player.State.RECOVERING, "Climb waits until after impact")
		runner.state_changed.connect(func(_s: int) -> void: pass)
		var seen := await _observe([low], &"ClimbOverRecovery")
		peak = runner.position.z
		_check(peak < low.position.z - .7 and results == [true] and top > 0, "Crossed over")
		_check(&"LandNormal" not in seen and &"JumpRise" not in seen, "Climb is not a jump")
	await _start("Late jump")
	low = _place(HURDLE, 0, 3.4)
	for tick in 60:
		await physics_frame
		if runner.position.z - low.position.z < 1.15:
			runner.command(&"jump")
			break
	if await _await_hit():
		await _observe([low], &"ClimbOverRecovery")
	await _start("Slide into barrier")
	low = _place(HURDLE, 0, 5)
	await _frames(12)
	runner.command(&"slide")
	if await _await_hit():
		await _observe([low], &"ClimbOverRecovery")
	await _start("Off-centre barrier")
	low = _place(HURDLE, 0, 4)
	runner.position.x = 1.15
	runner.lane = 1
	runner.position.x = 1.0
	runner.movement = runner.movement.duplicate()
	runner.movement.lane_speed = 1.0
	if await _await_hit():
		await _observe([low], &"ClimbOverRecovery")


func _walls() -> void:
	for side in [-1, 1]:
		var name := "Left" if side < 0 else "Right"
		await _start("Wall, only %s open" % name.to_lower())
		var wall := _place(WALL, 0, 4)
		var block := _place(WALL, -side * 2.5, 4)
		if await _await_hit():
			await _observe([wall, block], StringName("LaneRedirect" + name))
			_check(runner.lane == side and results == [true], "Redirected to the open lane")
	await _start("Wall, both open")
	var free := _place(WALL, 0, 4)
	if await _await_hit():
		var seen := await _observe([free], &"LaneRedirectLeft")
		_check(&"LaneRedirectRight" not in seen, "One direction only")
	for side in [-1, 1]:
		await _start("Outer wall %d" % side, side)
		var outer := _place(WALL, side * 2.5, 4)
		if await _await_hit():
			await _observe([outer], &"LaneRedirectRight" if side < 0 else &"LaneRedirectLeft")
			_check(runner.lane == 0, "Returns to the middle lane")
	await _start("Wall, no lane")
	var shut: Array[StaticBody3D] = [_place(WALL, -2.5, 4), _place(WALL, 0, 4), _place(WALL, 2.5, 4)]
	if await _await_hit():
		var seen := await _observe(shut, &"HitHeavy", false)
		_check(&"Stumble" in seen and runner.lane == 0 and not shut[1].visible, "Existing blocked-path behaviour")
	await _start("Wall, blocked further on")
	var near := _place(WALL, 0, 4)
	_place(WALL, -2.5, 6.5)
	if await _await_hit():
		await _observe([near], &"LaneRedirectRight")
		_check(runner.lane == 1, "Avoids a lane that is blocked beyond the wall")
	await _start("Airborne wall")
	var tall := _place(WALL, 0, 5)
	await _frames(8)
	runner.command(&"jump")
	if await _await_hit():
		var seen := await _observe([tall], &"HitAirborne")
		_check((&"LandHeavy" in seen or &"LandNormal" in seen) and runner.lane != 0, "Falls clear and lands beside the wall")
	await _start("Sliding wall")
	tall = _place(WALL, 0, 6)
	await _frames(12)
	runner.command(&"slide")
	if await _await_hit():
		var seen := await _observe([tall], &"HitSlide")
		_check(runner.lane != 0, "Slides off beside the wall")
		_check(&"HitSlide" in seen and &"SlideExit" in seen, "Unfold the slide after a wall redirect")
	for side in [-1, 1]:
		await _start("Side contact %d" % side)
		var flank := _place(WALL, side * 2.5, runner.running_speed * .26)
		await _frames(8)
		runner.command(&"move_left" if side < 0 else &"move_right")
		if await _await_hit():
			await _observe([flank], &"HitSideLeft" if side < 0 else &"HitSideRight")
			_check(runner.lane == 0, "Returns to the lane it came from")


func _minor_and_side() -> void:
	await _start("Minor obstacle")
	var debris := _place(DEBRIS, 0, 4)
	if await _await_hit():
		await _observe([debris], &"HitLight", false)
		_check(not debris.visible, "Kicked clear")
	await _start("Side obstacle")
	var post := _place(POST, .5, 4)
	if await _await_hit():
		await _observe([post], &"HitSideRight")
		_check(runner.lane == -1, "Steps away from the post")


func _catcher_rules() -> void:
	for scene: PackedScene in [BEAM, HURDLE, WALL]:
		await _start("Catcher " + scene.resource_path.get_file())
		_place(scene, 0, 4)
		var states: Array[int] = []
		catcher.state_changed.connect(func(s: int) -> void: states.append(s))
		if not await _await_hit():
			continue
		_check(catcher.state == Catcher.RunState.WARNING, "First hit warns")
		_check(not game.get_node("Parkour").activate(1), "Dash cannot cut a recovery short")
		while recovery.active:
			_check(catcher.recovery_progress == 0.0, "Forced travel does not count")
			await physics_frame
		_check(catcher.state == Catcher.RunState.WARNING, "Recovery does not restore SAFE")
		_check(is_equal_approx(catcher.config.recovery_distance, 100.0), "One hundred metres")
		var from := NAN
		for tick in 720:
			var z := runner.position.z
			await physics_frame
			if is_nan(from) and catcher.recovery_progress > 0.0:
				from = z
			if catcher.state == Catcher.RunState.SAFE:
				break
		var distance := from - runner.position.z
		_check(catcher.state == Catcher.RunState.SAFE and distance >= 99.0 and distance < 102.0,
			"SAFE after one hundred clean metres, measured %.2f" % distance)
		await _frames(40)
		_check(not catcher.get_node("Model").visible and states == [1, 0], "Catcher retreats")
	for scene: PackedScene in [BEAM, HURDLE, WALL]:
		await _start("Second hit " + scene.resource_path.get_file())
		var first := _place(WALL, 0, 4)
		if not await _await_hit():
			continue
		while runner.reacting:
			await physics_frame
		_check(first.visible, "First wall still stands")
		var next := _place(scene, runner.lane * 2.5, 2.8)
		for tick in 60:
			await physics_frame
			if catcher.caught:
				break
		_check(catcher.state == Catcher.RunState.CAPTURED and hits.size() == 2, "Second hit captures")
		_check(starts == 1 and not recovery.active and runner.state == Player.State.STOPPED, "No second chance")
		var position := runner.position
		await _frames(70)
		_check(runner.position == position and next.visible, "Captured runner stays put")
		_check(game.get_node("Overlay/Restart").visible, "Game over after capture")
	await _start("Dash restores")
	_place(HURDLE, 0, 4)
	await _await_hit()
	while runner.reacting:
		await physics_frame
	_check(catcher.state == Catcher.RunState.WARNING, "Still warned")
	_check(game.get_node("Parkour").activate(1) and catcher.state == Catcher.RunState.SAFE, "Dash restores SAFE")
	await _start("Back-to-back obstacles")
	_place(HURDLE, 0, 4)
	_place(BEAM, 0, 5.8)
	await _await_hit()
	for tick in 120:
		await physics_frame
		if catcher.caught:
			break
	_check(catcher.caught and hits.size() == 2 and starts == 1, "Tight pair counts as two mistakes")


func _interruptions() -> void:
	await _start("Buffered input")
	_place(BEAM, 0, 4)
	await _await_hit()
	await _frames(18)
	runner.command(&"move_right")
	_check(runner.lane == 0, "Input waits for the path")
	while recovery.active:
		await physics_frame
	_check(runner.lane == 1, "Newest input runs on release")
	await _start("Repeated contact and buffered jump")
	var wall := _place(WALL, 0, 4)
	if await _await_hit():
		runner.command(&"jump")
		while recovery.active:
			await physics_frame
		runner.unprotected_hit.emit(wall, Vector3.BACK)
		await _frames(2)
		_check(hits.size() == 1 and catcher.state == Catcher.RunState.WARNING, "Same encounter cannot capture")
		_check(runner.state == Player.State.AIRBORNE and runner.velocity.y > 0, "Buffered jump on release")
	await _start("Pause")
	_place(HURDLE, 0, 4)
	await _await_hit()
	await _frames(12)
	var position := runner.position
	var pose := visual._bone_pose(visual._head)
	var progress := recovery._elapsed
	paused = true
	await _frames(20)
	_check(runner.position == position and visual._bone_pose(visual._head) == pose
		and recovery._elapsed == progress, "Pause freezes path and pose")
	paused = false
	await _frames(60)
	_check(results == [true] and visual.motion == &"Run", "Resumes to the end")
	await _start("Capture mid-recovery")
	_place(HURDLE, 0, 4)
	await _await_hit()
	await _frames(21)
	_check(recovery.active, "Still recovering before second penalty")
	runner.get_node("Impact").penalty.emit(&"Test", 1.0)
	await _frames(2)
	_check(not recovery.active and not runner.guided and visual.motion == &"Caught", "Capture overrides recovery")
	await _start("Origin shift")
	# The streamed roof at the rebase seam may be above street level.
	runner.position.z = -997.5
	game.course.advance(runner.position.z)
	for chunk in game.course.chunks:
		if absf(chunk.position.z - runner.position.z) < game.course.profile.LENGTH * .5:
			runner.position.y = chunk.position.y
	await _frames(2)
	_place(HURDLE, 0, .9).position.y = runner.position.y
	scenario = "Origin shift"
	if await _await_hit(20):
		var body := recovery.plan.body
		var gap := runner.position.z - body.position.z
		for tick in 60:
			var before := runner.position.z
			await physics_frame
			if runner.position.z > before + 500.0:
				body.position.z += 1000.0
			if not recovery.active:
				break
		_check(results == [true] and gap > 0.0, "Path is relative to the obstacle")
	await _start("Released obstacle")
	var gone := _place(BEAM, 0, 4)
	await _await_hit()
	await _frames(4)
	gone.free()
	await _frames(40)
	_check(not recovery.active and runner.state == Player.State.RUNNING, "Missing obstacle ends the path safely")
	await _start("Restart")
	_place(WALL, 0, 4)
	await _await_hit()
	game.get_node("Overlay/Restart").pressed.emit()
	await scene_changed
	await _frames(3)
	_bind(current_scene as Raid)
	_check(not recovery.active and not runner.guided and runner.state == Player.State.RUNNING
		and catcher.state == Catcher.RunState.SAFE and visual.motion == &"Run", "Restart clears recovery")
