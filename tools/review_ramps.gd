## godot --fixed-fps 60 --write-movie /tmp/raid.avi --script tools/review_ramps.gd
## Add -- --early for a ledge hang or -- --capture for two missed gaps.
## Use --tondo for the residential blockout including its opening shot.
## Staged rows use the live ability gate, physical floors and Raid controls.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const TONDO = preload("res://modes/raid/tondo_blockout.tscn")


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var capture := "--capture" in args
	var early := "--early" in args
	var tondo := "--tondo" in args
	var game := (TONDO if tondo else MAIN).instantiate() as Raid
	if tondo:
		game.get_node("Opening").settings_path = ""
		root.set_disable_input(true)
	if "--fast" in args:
		game.preview_distance = 10000
	root.add_child(game)
	# Keep live desktop input from changing the staged replay.
	game.get_node("RunnerInput").process_mode = Node.PROCESS_MODE_DISABLED
	game.get_node("Parkour").set_process_unhandled_input(false)
	game.get_node("Overlay/SideView").hide()
	var player := game.runner
	var rows := game.course.chunks
	for i in rows.size():
		var chunk := rows[i]
		var row := chunk.row
		row.hazards.fill(-1)
		row.lane = 0
		row.ramp_candidate = i == 2 or (capture and i == 5)
		row.drop = chunk.ramp.config.drops[1 if i == 2 else 2]
		chunk.populate(row)
	var pressed := false
	var dash := false
	var previous := &""
	var visual := player.get_node("Visual")
	var start := Time.get_ticks_msec()
	var frames := Engine.get_frames_drawn()
	print("Viewport ", root.size)
	for tick in 900:
		await physics_frame
		if tick == 12 and capture:
			player.command(&"move_right")
		if player.position.z < -72 and player.lane == 1 and capture:
			player.command(&"move_left")
		var left := (player.position.z - rows[2].position.z) / player.running_speed
		if not capture and left < .74 and not dash:
			dash = game.get_node("Parkour").activate(1)
		if not capture and left < (rows[2].ramp.config.window(rows[2].row.tier) + .11 if early else .14) and not pressed:
			player.command(&"jump")
			pressed = true
		if previous != visual.motion:
			previous = visual.motion
			print(tick, " ", previous, " ", player.position, " camera ", game.get_node("FollowCamera").context, " npc ", game.get_node("Catcher").position)
		if "--frames" in args and tick % 5 == 0:
			await RenderingServer.frame_post_draw
			var prefix := "tondo" if tondo else "tower"
			root.get_texture().get_image().save_png("res://.godot/%s_%03d.png" % [prefix, tick])
		if tick == 60:
			frames = Engine.get_frames_drawn()
			start = Time.get_ticks_msec()
		if player.state == player.State.STOPPED:
			for frame in 60:
				await physics_frame
			break
		if player.position.z < (-138 if capture else -94):
			break
	var count := Engine.get_frames_drawn() - frames
	var elapsed := Time.get_ticks_msec() - start
	print("After warmup ", count, " frames in ", elapsed, " ms, mean FPS ", count * 1000.0 / maxf(elapsed, 1))
	quit()
