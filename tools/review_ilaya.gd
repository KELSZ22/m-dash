## Run with --disable-render-loop --fixed-fps 60. Capture live physics and HUD.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const Motion = preload("res://features/parkour/ramp/ramp_motion.gd")
const BLOCK := preload("res://modes/raid/ilaya.tscn")
const OUT := "res://docs/tondo/ilaya/"
const FRAMES := "res://.godot/ilaya_review/"
const EXPECTED := {"05_sprint": &"Sprint", "05_ascent": &"Sprint", "06_dash": &"BuildingDash", "07_air_roll": &"AirRoll"}
var saved: Dictionary[String, bool] = {}


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.set_disable_input(true)
	var game := BLOCK.instantiate() as Raid
	root.add_child(game)
	game.get_node("RunnerInput").process_mode = Node.PROCESS_MODE_DISABLED
	var controller := game.get_node("Parkour") as ParkourController
	controller.set_process_unhandled_input(false)
	var runner := game.runner
	var camera := game.get_node("FollowCamera") as Camera3D
	var dash := false
	var jump := false
	var vault := false
	var record := "--record" in OS.get_cmdline_user_args()
	var frame := 0
	if record:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FRAMES))
	for tick in 1100:
		await physics_frame
		if tick == 2:
			RenderingServer.force_draw(false)
		var s := -runner.position.z
		if record and tick % 3 == 0:
			RenderingServer.force_draw(false)
			if root.get_texture().get_image().save_jpg(FRAMES + "frame_%04d.jpg" % frame, .96) != OK:
				quit(1)
				return
			frame += 1
		if s > 7.5:
			_shot("05_sprint", camera)
		if s > 28.8:
			_shot("05_ascent", camera)
		if runner.approach and not runner.transition:
			var left := (runner.position.z - runner.approach.global_position.z) / runner.running_speed
			if left < .78 and not dash:
				dash = controller.activate(1)
			if left < .32 and dash:
				_shot("06_dash", camera)
			if left < .14 and not jump:
				runner.command(&"jump")
				jump = true
		if runner.transition and runner.transition.phase == Motion.Phase.AIR_ROLL \
				and runner.transition.progress > .44:
			_shot("07_air_roll", camera)
		if s > 113.5 and not vault:
			runner.command(&"jump")
			vault = true
		if runner.state == Runner.State.STOPPED:
			break
	print("End ", runner.position, " pixels ", root.get_texture().get_size())
	var success := _at_end(runner) and dash and jump and saved.size() == EXPECTED.size()
	if record:
		var counts := FileAccess.open(FRAMES + "frames.txt", FileAccess.WRITE)
		counts.store_string(str(frame))
	game.queue_free()
	await process_frame
	quit(0 if success else 1)


func _at_end(runner: Runner) -> bool:
	return runner.position.z <= -158 and runner.state == Runner.State.STOPPED


func _shot(key: String, camera: Camera3D) -> void:
	if saved.has(key):
		return
	RenderingServer.force_draw(false)
	var path := OUT + key + ".png"
	var context: StringName = camera.get("context")
	if context != EXPECTED[key] or root.get_texture().get_image().save_png(path) != OK:
		push_error("Capture failed " + key + " in " + str(context))
		return
	print(key, " ", context, " FOV ", camera.fov)
	saved[key] = true
