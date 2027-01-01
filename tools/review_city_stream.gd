## godot --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script tools/review_city_stream.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Session = preload("res://modes/raid/session.tscn")
const City = preload("res://world/vertical/city_stream.gd")
const OUT := "res://docs/tondo/vertical/live/"
var seen := {}


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.set_disable_input(true)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var game := Session.instantiate() as Raid
	game.get_node("Opening").settings_path = ""
	root.add_child(game)
	var course := game.course as City
	var actor := game.runner
	var controller := game.get_node("Parkour") as ParkourController
	for tick in 11000:
		await physics_frame
		var metres := game.distance_offset - actor.position.z
		if tick == 5:
			RenderingServer.force_draw(false)
		if tick == 105:
			await _shot("opening")
		if actor.state == Runner.State.STOPPED:
			break
		if actor.approach and not actor.transition:
			var left := (actor.position.z - actor.approach.global_position.z) / actor.running_speed
			if left < .76 and not actor.phantom_dash_active:
				controller.activate(1)
			elif left < .13:
				actor.command(&"jump")
		if actor.state == Runner.State.RUNNING and actor.is_on_floor():
			for lot in course.lots:
				var remaining := lot.spec.service_at - metres
				if lot.spec.services.has(0) and remaining > 0 and remaining <= actor.running_speed * .32:
					actor.command(&"jump")
		if metres > 182 and actor.transition and actor.transition.progress > .39:
			var source := course.lots[course._cursor] as City.Lot
			var stage: String = City.Plan.Stage.keys()[source.spec.stage].to_lower()
			if actor.transition.phase == Runner.RampMotion.Phase.AIRBORNE:
				await _shot(stage)
			elif actor.transition.phase == Runner.RampMotion.Phase.AIR_ROLL:
				await _shot(stage + "_roll")
		if seen.size() >= 11 or metres > 2499:
			break
	print(seen.keys(), " metres ", game.difficulty.distance, " recycles ", course.recycled)
	quit(0 if seen.size() >= 11 else 1)


func _shot(label: String) -> void:
	if seen.has(label):
		return
	seen[label] = true
	await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(OUT + label + ".png")
