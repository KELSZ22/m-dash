extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Session = preload("res://modes/raid/session.tscn")
const City = preload("res://world/vertical/city_stream.gd")
const Plan = preload("res://world/vertical/city_plan.gd")
const Catcher = preload("res://features/catcher/catcher.gd")
var failed := false


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _check(ok: bool, reason: String) -> void:
	if not ok and not failed:
		push_error(reason)
		failed = true


func _run() -> void:
	for hz in [30, 60]:
		Engine.physics_ticks_per_second = hz
		await _play(10000, 2300)
		await _play(0, 1100)
		if failed:
			break
	quit(int(failed))


func _play(start: float, length: float) -> void:
	var game := Session.instantiate() as Raid
	game.preview_distance = start
	game.get_node("Opening").settings_path = ""
	root.add_child(game)
	game.get_node("Opening").skip()
	var stream := game.course as City
	_check(stream.district.layout == Plan.ILAYA, "Raid must load the Ilaya layout")
	_check(stream.district.infill.size() == (5 if start == 0 else 0), "Opening frontage count")
	var npc := game.get_node("Catcher") as Catcher
	var player := game.runner
	var controller := game.get_node("Parkour") as ParkourController
	var max_gap := 0.0
	var rolls := 0
	var last_roll := -1
	var pool := stream.lots.duplicate()
	var nodes := stream.find_children("*", "", true, false).size()
	var hz := Engine.physics_ticks_per_second
	var previous := -1
	var previous_vertical := INF
	for tick in hz * 240:
		await physics_frame
		var metres := game.distance_offset - player.position.z
		var gap := npc.position.z - player.position.z
		max_gap = maxf(max_gap, gap)
		if player.state == Runner.State.STOPPED or npc.position.y < 5 or player.position.y < 5 or gap > 65:
			_check(false, "At %.2f player %s catcher %s state %s gap %.2f" % [metres, player.position, npc.position, npc.movement.state, gap])
			break
		if stream.recycled != previous:
			previous = stream.recycled
			_check(stream.lots.size() == stream.POOL_SIZE and stream.find_children("*", "", true, false).size() == nodes, "Pool size changed")
			for lot in stream.lots:
				_check(lot in pool, "Replaced a live building")
				_check(lot._house.material_override == stream._paint, "Lost the shared Ilaya finish")
				if lot.spec.index > 0 and (start > 0 or lot.spec.index >= Plan.OPENING.size()):
					_check_frontage(lot)
			for link in stream.links:
				_check(link.available(), "Lost connection to " + str(link.destination))
				if link.is_automatic():
					_check(absf(link.rise) <= 2.501 and link.span <= 9.01, "Oversized automatic jump")
		if player.transition and player.transition.outcome == Runner.RampMotion.Outcome.TRANSFER and not player.is_on_floor():
			_check(player.velocity.y < previous_vertical + .05, "Runner accelerated upward during an automatic jump at %.2f" % metres)
			previous_vertical = player.velocity.y
		else:
			previous_vertical = INF
		if player.approach and not player.transition:
			var left := (player.position.z - player.approach.global_position.z) / player.running_speed
			if left < .76 and not player.phantom_dash_active:
				_check(controller.activate(1), "Dash not available")
			elif left < .13:
				player.command(&"jump")
		if player.transition and player.transition.phase == Runner.RampMotion.Phase.AIR_ROLL:
			if tick > last_roll + 1:
				rolls += 1
			last_roll = tick
		if player.state == Runner.State.RUNNING and player.is_on_floor():
			for lot in stream.lots:
				if lot.spec.services.has(0) and lot.spec.service_at > metres and lot.spec.service_at - metres <= player.running_speed * .32:
					player.command(&"jump")
		if failed or metres >= length:
			break
	print("Hz ", hz, " start ", start, " distance ", game.difficulty.distance, " recycles ", stream.recycled,
		" rolls ", rolls, " max gap ", max_gap, " failures ", npc.failures, " coins ", game.coins)
	_check(game.distance_offset >= 1000 and game.difficulty.distance >= start + length and rolls > 1, "Incomplete run")
	_check(npc.failures == 0 and game.coins > 5, "Unexpected penalty or missing pickups")
	game.free()
	await process_frame


func _check_frontage(lot: City.Lot) -> void:
	var art := lot._street.frontage
	_check(is_instance_valid(art) and art.visible, "Missing lower homes on a recycled lot")
	if not art:
		return
	# The first lot's incoming link is retired as soon as its predecessor is reused.
	if not lot.link.available():
		return
	var link := lot.link
	var bounds := (link.global_transform.affine_inverse() * art.global_transform) * art.get_aabb()
	var lowest := minf(0.0, link.rise - (link.config.fall_depth if link.precision else 0.0))
	_check(bounds.position.z >= -link.span and bounds.end.z <= 0, "Frontage exceeds cross street")
	_check(bounds.end.y < lowest, "Frontage intrudes into arcade motion")
