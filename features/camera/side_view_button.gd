## Temporary live animation inspection. The chase camera keeps tracking in the background.
extends Button

const Follow = preload("res://features/camera/follow_camera.gd")
@export var chase: Follow
var _side: Camera3D


func _ready() -> void:
	if not OS.is_debug_build():
		process_mode = Node.PROCESS_MODE_DISABLED
		return
	_side = Camera3D.new()
	_side.name = "SideCamera"
	_side.environment = chase.environment
	_side.keep_aspect = Camera3D.KEEP_WIDTH
	# Slice through the current lane so nearer lanes cannot obscure the rig.
	_side.set_orthogonal(3.85, .15, 2.4)
	_side.rotation_degrees = Vector3(-5, 90, 0)
	chase.add_sibling.call_deferred(_side)
	process_physics_priority = chase.process_physics_priority + 1
	set_physics_process(false)
	pressed.connect(_toggle)
	show()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_V:
		_toggle()
		get_viewport().set_input_as_handled()


func _toggle() -> void:
	if _side.current:
		chase.make_current()
		text = "Side view  [V]"
		set_physics_process(false)
	else:
		_physics_process(0.0)
		_side.make_current()
		text = "Chase view  [V]"
		set_physics_process(true)


func _physics_process(_delta: float) -> void:
	var point := chase.target.global_position
	var ground := chase._ground_height
	_side.global_position = Vector3(point.x + 1.2, ground + 1.87 + (point.y - ground) * .55, point.z + .68)
