extends Control

const Controller = preload("res://features/parkour/parkour_controller.gd")
const Counters = preload("res://ui/hud/raid_counters.gd")
const Skill = preload("res://ui/hud/skill_button.gd")
@export var controller: Controller
@onready var counters: Counters = $"../Counters"
var _timer := 0.0
var _energy := -1


func _ready() -> void:
	for index in 3:
		var button := $Slots.get_child(index) as Button
		button.pressed.connect(controller.activate.bind(index))
		button.gui_input.connect(_touch.bind(index))
	$Cancel.pressed.connect(controller.cancel)
	$Cancel.gui_input.connect(_touch.bind(-1))
	controller.score.changed.connect(_score)
	controller.activated.connect(_refresh.unbind(1))
	controller.ended.connect(_refresh.unbind(2))
	_refresh()


func _touch(event: InputEvent, index: int) -> void:
	if event is InputEventScreenTouch and event.pressed:
		if index < 0:
			controller.cancel()
		else:
			controller.activate(index)
		accept_event()


func _score(points: int, combo: int) -> void:
	$Style.visible = combo > 0
	$Style.text = "Style %d   ×%d" % [points, combo]


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0:
		_timer = 0.1
		_refresh()


func _refresh() -> void:
	var energy := floori(controller.energy)
	if energy != _energy:
		_energy = energy
		counters.set_energy(energy, int(Controller.MAX_ENERGY))
	$Cancel.visible = controller.active != null
	for index in 3:
		var button := $Slots.get_child(index) as Skill
		var ability := controller.slots[index]
		var active := ability != null and controller.active == ability
		var seconds := controller.remaining if active else controller.cooldowns[index]
		button.update_skill(ability, controller.can_activate(index), active, seconds)
