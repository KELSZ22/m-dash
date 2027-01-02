## godot --disable-render-loop --audio-driver Dummy --fixed-fps 60 --script tools/review_city_stream.gd
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Session = preload("res://modes/raid/session.tscn")
const City = preload("res://world/vertical/city_stream.gd")
const OUT := "res://docs/tondo/mithi/live/"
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
	if "--profile" in OS.get_cmdline_user_args():
		await _profile(game)
		return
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
		if tick == 182:
			await _shot("handoff")
		if metres > 1020 and actor.is_on_floor():
			await _shot("rooftop")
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
		if seen.size() >= 13 or metres > 2499:
			break
	print(seen.keys(), " metres ", game.difficulty.distance, " recycles ", course.recycled)
	quit(0 if seen.size() >= 13 else 1)


func _shot(label: String) -> void:
	if seen.has(label):
		return
	seen[label] = true
	await process_frame
	RenderingServer.force_draw(false)
	var frame := root.get_texture().get_image()
	print(label, " ", frame.get_size(), " calls ", RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " primitives ",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	if frame.save_png(OUT + label + ".png") != OK:
		push_error("Failed to save " + label)
		quit(1)


## Short moving sample across the opening roofs. Exclude shader warmup,
## PNG encoding and display presentation. Fence the batch with a readback.
func _profile(game: Raid) -> void:
	const SAMPLES := 150
	game.get_node("Sun").shadow_enabled = not "--no-shadows" in OS.get_cmdline_user_args()
	for tick in 200:
		await physics_frame
		if tick >= 180:
			RenderingServer.force_draw(false)
	var size := root.get_texture().get_image().get_size()
	var start := Time.get_ticks_usec()
	for tick in SAMPLES:
		await physics_frame
		RenderingServer.force_draw(false)
	root.get_texture().get_image()
	var elapsed := Time.get_ticks_usec() - start
	print("Moving sample ", size, " ms/frame ", elapsed / (1000.0 * SAMPLES),
		" metres ", game.difficulty.distance,
		" static MiB ", Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		" video MiB ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
	quit(int(game.runner.state == Runner.State.STOPPED))
