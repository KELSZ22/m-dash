## godot --headless --fixed-fps 60 --script tests/tondo_blockout_test.gd
extends SceneTree

const Catcher = preload("res://features/catcher/catcher.gd")
const Raid = preload("res://modes/raid/raid_run.gd")
const SESSION = preload("res://modes/raid/tondo_blockout.tscn")
const Planner = preload("res://world/chunks/route_planner.gd")
const DEFAULT = preload("res://world/chunks/default_course.tres")
const Chunk = preload("res://world/chunks/chunk.gd")
var failed := false
var peak_x := 0.0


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
		for start in [0, 10000]:
			root.size = Vector2i(720, 1280 if start == 0 else 1600)
			await _course(start)
	print("Tondo validation failed" if failed else "Tondo course passed. Max camera |x| %.3f m" % peak_x)
	quit(int(failed))


func _replay(game: Raid) -> void:
	var a := Planner.new(DEFAULT, game.course.course_seed, game.runner.movement)
	var b := Planner.new(game.course.profile, game.course.course_seed, game.runner.movement)
	for index in 2000:
		var before := a.next()
		var after := b.next()
		_check(before.lane == after.lane and before.hazards == after.hazards and before.speed == after.speed
			and before.ramp_candidate == after.ramp_candidate and before.drop == after.drop, "Seed drift at row %d" % index)


func _inspect(chunk: Chunk) -> void:
	var deck := chunk.roofs[chunk.row.roof]
	var surface := deck.get_node("Surface") as MeshInstance3D
	var floor_box := chunk.get_node("RoofBody/Floor") as CollisionShape3D
	var visible_box := surface.global_transform * surface.mesh.get_aabb()
	var size := (floor_box.shape as BoxShape3D).size
	_check(visible_box.get_center().is_equal_approx(floor_box.global_position)
		and visible_box.size.is_equal_approx(size), "Visible surface and floor differ")
	_check(chunk.get_node("Terrace").visible == is_equal_approx(size.z, Chunk.Profile.LENGTH - chunk.roof_joint), "Extension over gap")
	_check(deck.get_child_count() == 1, "Unexpected deck markings")
	for coin in chunk.coins:
		_check(coin.get_node("Disc").layers == 0, "Coin trail exposed on recycled roof")
	var house := chunk.get_node("House") as MultiMeshInstance3D
	_check(house.position.is_equal_approx(chunk.get_node("RoofBody").position), "Facade detached from roof")
	# The dummy renderer returns identity for every MultiMesh instance.
	if DisplayServer.get_name() != "headless":
		var wall := house.multimesh.get_instance_transform(0)
		_check(is_equal_approx(wall.basis.z.length(), size.z - .24)
			and is_equal_approx(wall.basis.x.length(), size.x - .2), "Facade extends beyond roof")
	_check(not chunk.ramp.has_node("Takeoff") and not chunk.ramp.has_node("Plate"), "Artificial launch")
	for item in chunk.hazards:
		if item.visible:
			_check(item.get_node("Utility").is_visible_in_tree() and item.collision_layer == 2, "Missing solid")
			if item.has_node("Carrier") and item.get_node("Carrier").visible:
				_check(is_zero_approx(item.get_node("Carrier").global_position.x), "Shutter support drifted")


func _course(start: int) -> void:
	var game := SESSION.instantiate() as Raid
	game.preview_distance = start
	game.get_node("Opening").settings_path = ""
	root.add_child(game)
	var player := game.runner
	var controller := game.get_node("Parkour") as ParkourController
	var pool := game.course.chunks.duplicate()
	var layouts := {}
	var widths := {}
	var row := 0
	var nodes := 0
	var crossed := false
	var catcher := game.get_node("Catcher") as Catcher
	var pursuing := false
	var arrived := false
	var checked_gap := false
	if start == 0:
		_replay(game)
	for tick in Engine.physics_ticks_per_second * 50:
		await physics_frame
		if failed:
			break
		if game.get_node("Opening").active:
			continue
		var camera := game.get_node("FollowCamera") as Camera3D
		peak_x = maxf(peak_x, absf(camera.global_position.x))
		_check(absf(camera.global_position.x) + .2 < 4.0, "Camera left the clear corridor")
		if catcher.movement.state == Catcher.Motion.State.BUILDING_TRANSITION:
			pursuing = true
		if pursuing and catcher.movement.state == Catcher.Motion.State.LANDING and catcher.is_on_floor():
			arrived = true
		var chunk := pool[row % pool.size()] as Chunk
		if player.approach:
			var ramp := player.approach
			_check(ramp.available(), "No landing")
			_inspect(ramp.get_parent())
			_inspect(ramp.destination.get_parent())
			var left := (player.position.z - ramp.global_position.z) / player.running_speed
			if not player.transition and left < .74 and not player.phantom_dash_active:
				_check(controller.activate(1), "Dash unavailable")
			elif not player.transition and left < .1:
				player.command(&"jump")
			if player.transition:
				crossed = true
				if not checked_gap:
					var space := player.get_world_3d().direct_space_state
					for lane in range(-1, 2):
						var mid := ramp.global_position + Vector3(lane * player.lane_width, 0, -ramp.GAP * .5)
						var ray := PhysicsRayQueryParameters3D.create(mid + Vector3.UP * 4, mid + Vector3.DOWN * 10, 1)
						_check(space.intersect_ray(ray).is_empty(), "Solid across building separation")
					checked_gap = true
		if player.lane != chunk.row.lane:
			player.command(&"move_left" if player.lane > chunk.row.lane else &"move_right")
		if player.position.z > chunk.position.z - chunk.ROW_OFFSET - 2:
			continue
		_inspect(chunk)
		widths[chunk.get_node("RoofBody/Floor").shape.size.x] = true
		layouts[chunk.get_node("Neighborhood").multimesh] = true
		row += 1
		if row == 1:
			nodes = get_node_count()
		_check(game.course.chunks == pool and get_node_count() == nodes, "Unbounded pool")
		_check(game.coins == row * 3 and game.get_node("Catcher").failures == 0, "Route or scoring changed")
		if row == 28:
			break
	_check(arrived, "Catcher did not complete an independent building transition")
	_check(row == 28 and crossed and layouts.size() >= 8 and widths.size() >= 3, "Missing route, transition or layout variation")
	print("Start ", start, " Hz ", Engine.physics_ticks_per_second, " rows ", row, " layouts ", layouts.size())
	game.free()
	await process_frame
