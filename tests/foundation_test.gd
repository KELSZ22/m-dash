extends SceneTree

const BINDINGS := {
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"jump": [KEY_W, KEY_UP, KEY_SPACE],
	&"slide": [KEY_S, KEY_DOWN],
	&"activate_ability": [KEY_E],
	&"pause": [KEY_ESCAPE],
	&"restart": [KEY_R],
}


func _initialize() -> void:
	var scene := load(ProjectSettings.get_setting("application/run/main_scene")) as PackedScene
	if scene == null:
		quit(1)
		return
	var main := scene.instantiate() as Node3D
	var valid := main.transform == Transform3D.IDENTITY and main.has_node("RaidMode")
	valid = valid and main.get_node_or_null("Preview/Camera3D") is Camera3D
	valid = valid and ProjectSettings.get_setting("display/window/size/viewport_width") == 720
	valid = valid and ProjectSettings.get_setting("display/window/size/viewport_height") == 1280
	valid = valid and ProjectSettings.get_setting("display/window/handheld/orientation") == DisplayServer.SCREEN_PORTRAIT
	main.free()
	for action: StringName in BINDINGS:
		for physical_key: Key in BINDINGS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = physical_key
			if not InputMap.action_has_event(action, event):
				push_error("Missing binding %s for %s" % [physical_key, action])
				valid = false
	if valid:
		print("Foundation checks passed")
	else:
		push_error("Foundation checks failed")
	quit(0 if valid else 1)
