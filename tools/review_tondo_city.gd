## godot --disable-render-loop --fixed-fps 60 --script tools/review_tondo_city.gd
## Use -- --early or -- --miss for the alternative authored outcomes.
## Use -- --record for the perfect sequence sampled at 20 fps.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const TONDO = preload("res://modes/raid/tondo_blockout.tscn")
const Motion = preload("res://features/parkour/ramp/ramp_motion.gd")
const OUTPUT := "res://.godot/building_review/"
var _saved := {}


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var early := "--early" in args
	var miss := "--miss" in args
	var record := "--record" in args
	var frame := 0
	var game := TONDO.instantiate() as Raid
	game.get_node("Opening").settings_path = ""
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.set_disable_input(true)
	root.add_child(game)
	game.get_node("RunnerInput").process_mode = Node.PROCESS_MODE_DISABLED
	game.get_node("Parkour").set_process_unhandled_input(false)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	for tick in 36:
		await physics_frame
	RenderingServer.force_draw(false)
	game.get_node("Opening").skip()
	var rows := game.course.chunks
	for i in rows.size():
		var row := rows[i].row
		row.hazards.fill(-1)
		if i == 0:
			row.hazards[0] = 0
			row.hazards[2] = 1
		elif i == 4:
			row.hazards[2] = 2
		row.lane = 0
		row.ramp_candidate = i == 2
		row.drop = rows[i].ramp.config.drops[1]
		rows[i].populate(row)
		game.get_node("Tondo")._dress(rows[i], i)
	var player := game.runner
	var controller := game.get_node("Parkour") as ParkourController
	var dash := false
	var jumped := false
	var crossed := false
	for tick in 600:
		await physics_frame
		if record and tick % 3 == 0 and player.position.z < 0:
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg(OUTPUT + "frame_%04d.jpg" % frame, .95)
			frame += 1
		if not early and not miss and player.position.z < -5 and not _saved.has("sprint"):
			await _shot("sprint")
		if player.approach and not crossed:
			var link := player.approach
			var left := (player.position.z - link.global_position.z) / player.running_speed
			if not early and not miss and left < 1.1 and not _saved.has("approach"):
				_export_city(rows, link.global_position)
				await _shot("approach")
			if not miss and left < .74 and not dash:
				dash = controller.activate(1)
			elif dash and left < (.35 if early else .14) and not jumped:
				player.command(&"jump")
				jumped = true
			elif dash and not early and left < .32:
				await _shot("dash")
		if player.transition:
			crossed = true
			var path := player.transition
			match path.phase:
				Motion.Phase.LAUNCH:
					if not early:
						await _shot("launch")
				Motion.Phase.AIR_ROLL:
					if path.progress >= .46:
						await _shot("roll")
				Motion.Phase.HANG: await _shot("hang")
				Motion.Phase.PULL_UP:
					if early and path.progress > .60:
						await _shot("pull_up")
				Motion.Phase.FALL:
					if path.progress >= .65:
						await _shot("miss")
		elif crossed:
			if early or miss:
				if miss:
					# Let the existing warning shot widen after the first penalty.
					for step in 30:
						await physics_frame
				await _shot("second_chance" if miss else "recovery")
				break
			await _shot("landing")
			if player.position.z < -83:
				await _shot("return")
				break
	if record:
		var count := FileAccess.open(OUTPUT + "frames.txt", FileAccess.WRITE)
		count.store_string(str(frame))
		print("Recorded ", frame, " frames")
	print("Godot viewport ", root.get_texture().get_size(), " saved ", _saved.keys())
	quit(0 if crossed and (miss or jumped) else 1)


func _shot(label: String) -> void:
	if _saved.has(label):
		return
	_saved[label] = true
	print("Capturing ", label)
	await process_frame
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_png(OUTPUT + label + ".png")


## Record the actual visible architectural batches, including their placement,
## for a Blender review without recreating the street from a second seed.
func _export_city(rows: Array, origin: Vector3) -> void:
	var boxes := []
	for chunk: Node3D in rows:
		if absf(chunk.position.z - origin.z) > 61.0:
			continue
		for node: MultiMeshInstance3D in chunk.find_children("*", "MultiMeshInstance3D", true, false):
			if not node.is_visible_in_tree() or not node.multimesh:
				continue
			var batch := node.multimesh
			for i in batch.instance_count:
				var pose := node.global_transform * batch.get_instance_transform(i)
				boxes.append(_part(pose, origin, batch.get_instance_color(i), batch.mesh is CylinderMesh))
		for deck: Node3D in chunk.roofs:
			if deck.visible:
				var roof := deck.get_node("Surface") as MeshInstance3D
				var pose := roof.global_transform.scaled_local(roof.mesh.size)
				var tint: Color = roof.material_override.get_shader_parameter("plaster")
				boxes.append(_part(pose, origin, tint.darkened(.14), false))
	var file := FileAccess.open(OUTPUT + "city.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(boxes))


func _part(pose: Transform3D, origin: Vector3, tint: Color, cylinder: bool) -> Array:
	var p := pose.origin - origin
	var b := pose.basis
	return [p.x, p.y, p.z, b.x.x, b.x.y, b.x.z, b.y.x, b.y.y, b.y.z,
		b.z.x, b.z.y, b.z.z, tint.to_html(false), cylinder]
