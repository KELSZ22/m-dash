extends Node

signal command(action: StringName)

const ACTIONS := [&"move_left", &"move_right", &"jump", &"slide", &"restart"]
@export_range(0.02, 0.3) var swipe_fraction: float = 0.08
var _finger: int = -1
var _origin: Vector2


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _finger == -1:
			_finger = event.index
			_origin = event.position
		elif event.index == _finger and not event.pressed:
			if not event.canceled:
				_check_swipe(event.position)
			_finger = -1
	elif event is InputEventScreenDrag:
		if event.index == _finger:
			_check_swipe(event.position)
	else:
		for action: StringName in ACTIONS:
			if event.is_action_pressed(action):
				command.emit(action)
				return


func _check_swipe(point: Vector2) -> void:
	var offset := point - _origin
	var size := get_viewport().get_visible_rect().size
	if offset.length() < minf(size.x, size.y) * swipe_fraction:
		return
	_finger = -1
	if absf(offset.x) > absf(offset.y):
		command.emit(&"move_right" if offset.x > 0 else &"move_left")
	else:
		command.emit(&"slide" if offset.y > 0 else &"jump")
