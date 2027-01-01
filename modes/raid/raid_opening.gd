## A second lens follows the live player. The chase stays warm during the orbit.
extends Camera3D

const Raid = preload("raid_run.gd")
const Follow = preload("res://features/camera/follow_camera.gd")
const ACCELERATE_AT := 1.35
const DURATION := 3.0
const RETRY_DURATION := .48

static var _retry_next := false
@export var settings_path := "user://camera.cfg"
@onready var game := get_parent() as Raid
@onready var chase: Follow = $"../FollowCamera"
var elapsed := 0.0
var _start_scale := 1.0
var _ramp := 0.0
var _rise_at := 0.0
var active := false
var retry := false


func _ready() -> void:
	process_physics_priority = chase.process_physics_priority + 1
	set_physics_process(false)
	set_process(false)
	set_process_unhandled_key_input(false)
	game.ready.connect(_begin)
	game.restarting.connect(_mark_retry)
	$Controls/Skip.pressed.connect(skip)


func _mark_retry() -> void:
	_retry_next = true


func _begin() -> void:
	retry = _retry_next
	_retry_next = false
	_configure_accessibility()
	var platform := get_node_or_null("../StartRoof") as Node3D
	if chase.reduced_motion or game.runner.state == Runner.State.STOPPED or game.difficulty.start_distance > 0:
		if platform:
			platform.queue_free()
		$Controls.hide()
		return
	# Cover the approach before the first row. Smoothstep averages half
	# the speed change, so control returns at the original start line.
	var pace := game.runner.running_speed
	var config := game.difficulty.config
	var start := minf(pace, config.starting_speed)
	_start_scale = start / pace
	# A smoothstep peaks at 1.5 times its mean slope. Reserve the last
	# quarter second at full speed so the handoff has no velocity step.
	_ramp = clampf(1.5 * (pace - start) / config.acceleration, .05, DURATION - .25)
	_rise_at = minf(ACCELERATE_AT, DURATION - .25 - _ramp)
	var lead := DURATION - (1.0 - _start_scale) * (_rise_at + _ramp * .5)
	game.runner.forward_scale = 1.0 if retry else _start_scale
	game.runner.position.z = (RETRY_DURATION if retry else lead) * pace
	game.runner.velocity.z = -game.runner.forward_scale * pace
	if platform:
		_extend_blockout(platform)
	else:
		# The first market already contains the full run-in and trailing actor.
		game.get_node("Catcher").position.z += game.runner.position.z
	chase.reset_tracking()
	_set_playing(false)
	environment = chase.environment
	_compose()
	make_current()


func _extend_blockout(platform: Node3D) -> void:
	var roof := game.course.profile.rooftops[game.course.chunks[0].row.roof]
	platform.add_child(roof.instantiate())
	# Keep the roof edge out of the low tracking shot at higher run speeds.
	var length := game.course.profile.LENGTH
	var end := platform.position.z + length * .5
	while end < game.runner.position.z + 4.0:
		var extension := game.course.CHUNK.instantiate() as Node3D
		extension.position.z = end + length * .5 - platform.position.z
		extension.add_child(roof.instantiate())
		$"../StartRoof".add_child(extension)
		end += length


func _set_playing(playing: bool) -> void:
	active = not playing
	set_physics_process(active)
	set_process_unhandled_key_input(active)
	$Controls.visible = active
	game.get_node("Overlay").visible = playing
	for node: Node in [$"../RunnerInput", $"../Parkour", $"../Overlay"]:
		node.process_mode = Node.PROCESS_MODE_INHERIT if playing else Node.PROCESS_MODE_DISABLED


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER]:
		get_viewport().set_input_as_handled()
		skip()


func skip() -> void:
	if not active:
		return
	game.runner.forward_scale = 1.0
	chase.make_current()
	_set_playing(true)
	set_process(has_node("../StartRoof"))


func _process(_delta: float) -> void:
	# A skip can leave the player on the approach. Retire it once the
	# chase has passed the seam, before the course recycles its origin.
	if chase.position.z < 1.0:
		$"../StartRoof".queue_free()
		set_process(false)


func _physics_process(delta: float) -> void:
	elapsed += delta
	if not retry:
		# The next physics tick moves the actual body. Run cadence is driven
		# by that velocity in RunnerAnimation, including during acceleration.
		var gain := smoothstep(_rise_at, _rise_at + _ramp, elapsed + delta * .5)
		game.runner.forward_scale = lerpf(_start_scale, 1.0, gain)
	_compose()
	if elapsed + .00001 >= (RETRY_DURATION if retry else DURATION):
		skip()


func _compose() -> void:
	var point := game.runner.global_position
	var rise := smoothstep(.49, 1.34, elapsed)
	var stride := smoothstep(1.38, 2.22, elapsed)
	var behind := smoothstep(2.07, DURATION, elapsed)
	var azimuth := 6.0 + 23.0 * rise + 66.0 * stride
	var radius := lerpf(1.39, 1.24, rise) + 1.04 * stride
	var height := lerpf(.20, 1.43, rise) - .46 * stride
	var aim := lerpf(.37, 1.42, rise) - .55 * stride
	var lens := 51.0 + 11.0 * stride
	if retry:
		behind = smoothstep(0.0, RETRY_DURATION, elapsed)
		azimuth = 158.0
		radius = 2.53
		height = 1.38
		aim = .93
		lens = 69.0
	# Portrait crops horizontally. Leave room for the hair and trailing foot.
	var size := get_viewport().get_visible_rect().size
	var narrow := clampf((.5625 - size.aspect()) / .1125, 0.0, 1.0)
	if not retry:
		radius *= 1.0 + .19 * narrow + (.175 + .11 * narrow) * stride
	var angle := deg_to_rad(lerpf(azimuth, 180.0, behind))
	var offset := chase.global_position - point
	var distance := lerpf(radius, offset.z, behind)
	var direction := Vector3(sin(angle), 0.0, -cos(angle))
	global_position = point + direction * distance
	global_position.x += offset.x * behind
	global_position.y += lerpf(height, offset.y, behind)
	var pitch := lerpf(atan2(aim - height, radius), chase.rotation.x, behind)
	var lead := (.037 + .065 * rise - .14 * stride) * (1.0 - behind) if not retry else 0.0
	rotation = Vector3(pitch, PI - angle - lead, chase.rotation.z * behind)
	fov = lerpf(lens, chase.fov, behind)


func _configure_accessibility() -> void:
	var config := ConfigFile.new()
	if not settings_path.is_empty() and config.load(settings_path) == OK:
		var preference: Variant = config.get_value("camera", "reduced_motion", false)
		if preference is bool:
			chase.reduced_motion = preference
	var toggle := CheckButton.new()
	toggle.text = "Reduce camera motion"
	toggle.custom_minimum_size.y = 78
	toggle.add_theme_font_size_override("font_size", 26)
	toggle.button_pressed = chase.reduced_motion
	var body := $"../Overlay/Loadout/Panel/Body"
	body.add_child(toggle)
	body.move_child(toggle, body.get_node("Apply").get_index())
	toggle.toggled.connect(_set_reduced_motion)


func _set_reduced_motion(enabled: bool) -> void:
	chase.reduced_motion = enabled
	if settings_path.is_empty():
		return
	var config := ConfigFile.new()
	config.set_value("camera", "reduced_motion", enabled)
	if config.save(settings_path) != OK:
		push_warning("Could not save camera preference")
