## Confirm that committing a gap leaves the required ability usable at its cue.
extends SceneTree

const Raid = preload("res://modes/raid/raid_run.gd")
const MAIN = preload("res://modes/raid/main.tscn")
const Controller = preload("res://features/parkour/parkour_controller.gd")
var failed := false


func _initialize() -> void:
	Raid.save_path = ""
	_run.call_deferred()


func _run() -> void:
	for hz in [30, 60]:
		Engine.physics_ticks_per_second = hz
		for start in [0, 10000]:
			for slot in [0, 1]:
				await _cross(start, slot)
	quit(int(failed))


func _cross(start: int, slot: int) -> void:
	var game := MAIN.instantiate() as Raid
	game.preview_distance = start
	root.add_child(game)
	var player := game.runner
	var parkour := game.get_node("Parkour") as Controller
	if slot == 0:
		var dash := parkour.slots[1]
		parkour.equip(1, null)
		parkour.equip(0, dash)
	var source := game.course.chunks[2]
	for chunk in game.course.chunks:
		chunk.row.hazards.fill(-1)
		chunk.row.ramp_candidate = chunk == source
		chunk.row.drop = source.ramp.config.drops[1]
		chunk.populate(chunk.row)
	var opened := false
	var protected := false
	var attempted := false
	var activated := false
	var jumped := false
	for tick in Engine.physics_ticks_per_second * 8:
		await physics_frame
		var seconds := (player.position.z - source.position.z) / player.running_speed
		if not opened and player.approach == source.ramp:
			opened = true
			var energy := parkour.energy
			var shield := parkour.activate(2)
			var too_soon := parkour.activate(slot)
			protected = not shield and not too_soon and not parkour.equip(slot, null) \
				and energy == parkour.energy and parkour.cooldowns[2] == 0.0
		if opened and not attempted and seconds <= source.ramp.config.dash_cue_seconds:
			attempted = true
			activated = parkour.activate(slot)
		if activated and not jumped and seconds <= .14:
			player.command(&"jump")
			jumped = true
		if player.position.z < -80.0:
			break
	var failures: int = game.get_node("Catcher").failures
	var released := player.approach == null and not player.transition and parkour.can_activate(2)
	if not protected or not jumped or failures != 0 or not released:
		failed = true
		push_error("%d Hz start=%d slot=%d opened=%s protected=%s activated=%s failures=%d released=%s" % [
			Engine.physics_ticks_per_second, start, slot, opened, protected, activated, failures, released])
	game.free()
	await process_frame
