## Run with --headless for structural validation or --disable-render-loop for PNGs.
extends SceneTree

const SOURCE := preload("res://features/world/prototypes/dalisay.tscn")
const Study = preload("res://features/world/prototypes/dalisay.gd")
const OUT := "res://docs/tondo/dalisay/"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var block := SOURCE.instantiate() as Study
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root.add_child(block)
	for i in 13:
		await physics_frame
	var notes: Array[String] = []
	for view: MeshInstance3D in block.district.get_children():
		assert(view.mesh != null and view.mesh.get_surface_count() > 0)
		if view.has_meta("art_note"):
			notes.append(view.get_meta("art_note"))
	for key in ["Jump", "Climb", "Slide", "Directional Avoidance", "Speed Vault",
			"Scripted Building Transition", "Ledge Recovery"]:
		assert(notes.has(key))
	var mark := block.runner.global_position
	var probe := PhysicsRayQueryParameters3D.create(mark + Vector3.UP, mark + Vector3.DOWN, 1)
	var hit := block.get_world_3d().direct_space_state.intersect_ray(probe)
	assert(not hit.is_empty() and mark.distance_to(hit.position) < 0.001)
	assert(block.chase.current and block.chase.is_position_in_frustum(mark + Vector3.UP))
	print("Dalisay instances ", block.district.get_child_count(), " | ", notes, " | roof ", hit.position)
	if DisplayServer.get_name() != "headless":
		if "--profile" in OS.get_cmdline_user_args():
			_measure("Portrait")
			block.get_node("Sun").shadow_enabled = false
			_measure("Portrait without sun shadows")
			quit()
			return
		await _shot("10_portrait")
		var camera := Camera3D.new()
		block.add_child(camera)
		camera.make_current()
		root.content_scale_size = Vector2i(1536, 960)
		camera.fov = 49
		camera.look_at_from_position(Vector3(1.46, 15.6, 9.8), Vector3(-5.3, 8.6, -7.7))
		await _shot("11_cinematic")
		camera.fov = 54
		camera.look_at_from_position(Vector3(-.92, 22, 17), Vector3(.15, 6, -6))
		await _shot("13_godot")
	quit()


func _shot(label: String) -> void:
	await process_frame
	for i in 3:
		RenderingServer.force_draw(false)
	var frame := root.get_texture().get_image()
	print(label, " ", frame.get_size(), " draws ", RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " primitives ",
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var result := frame.save_png(OUT + label + ".png")
	assert(result == OK)


## Static view throughput including one end-of-batch readback. No simulation.
func _measure(label: String) -> void:
	const FRAMES := 60
	for i in 8:
		RenderingServer.force_draw(false)
	root.get_texture().get_image()
	var start := Time.get_ticks_usec()
	for i in FRAMES:
		RenderingServer.force_draw(false)
	root.get_texture().get_image()
	var elapsed := Time.get_ticks_usec() - start
	print(label, " ms/draw ", elapsed / (1000.0 * FRAMES),
		" calls ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		" static MiB ", Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		" video MiB ", Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0)
