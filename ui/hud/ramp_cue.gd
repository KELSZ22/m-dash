## The cue uses the same base-pace distances as precision input.
extends Label

const Controller = preload("res://features/parkour/parkour_controller.gd")
@onready var controller: Controller = $"../../Parkour"


func _physics_process(_delta: float) -> void:
	var player := controller.player
	var ramp := player.approach
	if not ramp or player.transition or player.state == player.State.STOPPED:
		hide()
		return
	var seconds := (player.global_position.z - ramp.global_position.z) / player.running_speed
	var cue := "PHANTOM DASH  +  JUMP"
	if player.phantom_dash_active:
		cue = "JUMP NOW" if seconds <= ramp.config.window(ramp.tier) else "GET READY TO JUMP"
	elif seconds <= ramp.config.dash_cue_seconds:
		cue = "DASH NOW"
	if text != cue:
		text = cue
	show()
