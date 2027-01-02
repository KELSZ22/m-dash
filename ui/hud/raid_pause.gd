extends Control

signal restart_requested

const LoadoutMenu = preload("res://ui/menus/loadout_menu.gd")

@onready var menu: ColorRect = $Menu
@onready var loadout: LoadoutMenu = $"../Loadout"
@onready var side: Button = $"../SideView"
@onready var runner: Runner = $"../../Runner"


func _ready() -> void:
	$Toggle.pressed.connect(_toggle)
	$Toggle.draw.connect(_draw_pause)
	$Menu/Options/Resume.pressed.connect(_toggle)
	$Menu/Options/Restart.pressed.connect(_restart)
	$Menu/Options/Loadout.pressed.connect(_loadout)
	$Menu/Options/View.visible = OS.is_debug_build()
	$Menu/Options/View.pressed.connect(_change_view)
	side.hide()
	loadout.get_node("Open").hide()
	runner.state_changed.connect(_on_state)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause") and is_visible_in_tree() and not loadout.get_node("Panel").visible:
		_toggle()
		get_viewport().set_input_as_handled()


func _on_state(state: Runner.State) -> void:
	visible = state != Runner.State.STOPPED


func _toggle() -> void:
	menu.visible = not menu.visible
	get_tree().paused = menu.visible
	if menu.visible:
		$Menu/Options/View.text = side.text
		$Menu/Options/Resume.grab_focus()


func _loadout() -> void:
	menu.hide()
	loadout.open()


func _change_view() -> void:
	side.pressed.emit()
	_toggle()


func _restart() -> void:
	_toggle()
	restart_requested.emit()


func _draw_pause() -> void:
	var button := $Toggle as Button
	var border := PackedVector2Array([Vector2(20, 7), Vector2(78, 7), Vector2(83, 12),
		Vector2(69, 73), Vector2(63, 77), Vector2(6, 77), Vector2(2, 72),
		Vector2(15, 12), Vector2(20, 7)])
	button.draw_colored_polygon(border, Color("455068ef") if button.button_pressed else Color("151b28d9"))
	button.draw_polyline(border, Color("ffffffcf"), 2.6, true)
	for x in [31, 53]:
		button.draw_colored_polygon(PackedVector2Array([Vector2(x, 22), Vector2(x + 13, 22),
			Vector2(x + 4, 61), Vector2(x - 9, 61)]), Color.WHITE)
