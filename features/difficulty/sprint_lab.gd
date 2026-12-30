## Opt-in desktop tuning for debug builds: godot -- --sprint-lab
## The caller isolates all Resources and disables record writes before
## adding this panel to the raid overlay.
extends Label

const Director = preload("difficulty_director.gd")
const Player = preload("res://features/player/runner.gd")
const Visual = preload("res://features/player/runner_animation.gd")
const Camera = preload("res://features/camera/follow_camera.gd")
enum Setting { BASE, MAXIMUM, RATE, DISTANCE, HEIGHT, FOV, ACCELERATION, DIFFICULTY }
const LABELS := ["Base m/s", "Maximum m/s", "Stride rate", "Camera distance m",
	"Camera height m", "Vertical FOV", "Acceleration m/s²", "Difficulty ×"]
# Minimum, maximum and keyboard step. Stay inside the tested streaming horizon.
const LIMITS := [
	Vector3(10, 18, .5), Vector3(18, 25, .5), Vector3(.8, 1.2, .05),
	Vector3(2.2, 3, .05), Vector3(1.2, 2.3, .05), Vector3(65, 80, 1),
	Vector3(1, 16, .5), Vector3(.75, 1.8, .05)
]

## Survives a restart within the same session. Never written to disk.
static var _tuned: Array[float] = []
static var _comparing := false

var _director: Director
var _player: Player
var _visual: Visual
var _camera: Camera
var _selected := 0
var _defaults: Array[float] = []
var _default_tilt := 0.0
var _refresh := 0.0


func setup(director: Director, player: Player, camera: Camera) -> void:
	name = "SprintLab"
	_director = director
	_player = player
	_visual = player.get_node("Visual")
	_camera = camera
	_defaults = values()
	_default_tilt = camera.profile.downward_tilt
	if _tuned.size() != _defaults.size():
		_tuned = _defaults.duplicate()
	_apply(_defaults if _comparing else _tuned)
	# A restored setup starts at its own pace instead of ramping into it.
	_director.target = _director.speed_at(_director.distance)
	_director.speed = _director.target
	_player.difficulty_scale = _director.speed / _player.movement.speed
	_camera.reset_tracking()
	position = Vector2(18, 220)
	add_theme_font_size_override("font_size", 22)
	add_theme_color_override("font_outline_color", Color(.04, .07, .1))
	add_theme_constant_override("outline_size", 8)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	if not OS.is_debug_build() or _director == null:
		queue_free()


func values() -> Array[float]:
	return [_player.movement.speed, _director.config.maximum_speed, _visual.preview_rate,
		_camera.profile.camera_distance, _camera.profile.camera_height, _camera.profile.base_fov,
		_director.config.acceleration, _director.pace_multiplier]


func _apply(setup_values: Array[float]) -> void:
	for index in setup_values.size():
		_set_value(index, setup_values[index])


func _set_value(index: int, value: float) -> void:
	match index:
		Setting.BASE:
			_player.movement.speed = value
			# Let the director ramp toward the new target from the current pace.
			_player.difficulty_scale = _director.speed / value
		Setting.MAXIMUM: _director.config.maximum_speed = value
		Setting.RATE: _visual.preview_rate = value
		Setting.DISTANCE: _camera.profile.camera_distance = value
		Setting.HEIGHT: _camera.profile.camera_height = value
		Setting.FOV: _camera.profile.base_fov = value
		Setting.ACCELERATION: _director.config.acceleration = value
		Setting.DIFFICULTY: _director.pace_multiplier = value
	if index == Setting.DISTANCE or index == Setting.HEIGHT:
		# Keep the same point on the runner in view while moving the lens.
		var focus := _defaults[Setting.HEIGHT] - _defaults[Setting.DISTANCE] * tan(deg_to_rad(_default_tilt))
		var profile := _camera.profile
		profile.downward_tilt = rad_to_deg(atan((profile.camera_height - focus) / profile.camera_distance))


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or _director == null:
		return
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if not visible and code != KEY_F3:
		return
	match code:
		KEY_F3:
			if not key.echo:
				visible = not visible
		KEY_F4:
			if not key.echo:
				_comparing = not _comparing
				_apply(_defaults if _comparing else _tuned)
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			var step := 1 if code == KEY_BRACKETRIGHT else -1
			_selected = posmod(_selected + step, LABELS.size())
		KEY_MINUS, KEY_EQUAL, KEY_KP_SUBTRACT, KEY_KP_ADD:
			var limits: Vector3 = LIMITS[_selected]
			var step := limits.z if code in [KEY_EQUAL, KEY_KP_ADD] else -limits.z
			_comparing = false
			_tuned[_selected] = clampf(_tuned[_selected] + step, limits.x, limits.y)
			_apply(_tuned)
		KEY_BACKSPACE:
			_comparing = false
			_tuned = _defaults.duplicate()
			_apply(_tuned)
		_:
			return
	_refresh = 0.0
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_refresh -= delta
	if not visible or _refresh > 0 or _director == null:
		return
	_refresh = .1
	var lines := PackedStringArray([
		"SPRINT LAB  %s   %.1f m/s   %.1f°" % ["DEFAULT" if _comparing else "TUNED",
			-_player.get_real_velocity().z, _camera.fov],
		"[ ] select   - = adjust   F4 compare",
		"Backspace reset   F3 hide"])
	var current := values()
	for i in LABELS.size():
		lines.append("%s %s   %.2f" % [">" if i == _selected else "  ", LABELS[i], current[i]])
	text = "\n".join(lines)
