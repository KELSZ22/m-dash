extends VBoxContainer

const Controller = preload("res://features/parkour/parkour_controller.gd")
const LABELS := ["E", "F", "Q"]
@export var controller: Controller
var _timer: float = 0.0


func _ready() -> void:
	for index in 3:
		var button := $Slots.get_child(index) as Button
		button.pressed.connect(controller.activate.bind(index))
		button.gui_input.connect(_touch.bind(index))
	$Status/Cancel.pressed.connect(controller.cancel)
	$Status/Cancel.gui_input.connect(_touch.bind(-1))
	controller.score.changed.connect(_score)
	_score(0, 0)
	_refresh()


func _touch(event: InputEvent, index: int) -> void:
	if event is InputEventScreenTouch and event.pressed:
		if index < 0:
			controller.cancel()
		else:
			controller.activate(index)
		accept_event()


func _score(points: int, combo: int) -> void:
	$Status/Style.text = "Style %d   x%d" % [points, combo]


func _process(delta: float) -> void:
	_timer -= delta
	if _timer <= 0:
		_timer = 0.1
		_refresh()


func _refresh() -> void:
	$Status/Energy.value = controller.energy
	$Status/Cancel.disabled = not controller.active
	for index in 3:
		var button := $Slots.get_child(index) as Button
		var ability := controller.slots[index]
		button.disabled = not controller.can_activate(index)
		if not ability:
			button.text = "Empty"
			continue
		var detail := "%d energy" % ability.energy_cost
		if controller.active == ability:
			detail = "Active %.1fs" % controller.remaining
		elif controller.cooldowns[index] > 0:
			detail = "Wait %.1fs" % controller.cooldowns[index]
		elif controller.reserved_for_ramp(ability):
			detail = "Wait for cue" if ability.id == &"phantom_dash" else "After jump"
		elif ability.minimum_airtime > 0.0:
			detail = "Early air / %d" % ability.energy_cost
		elif ability.airborne_only:
			detail = "Air / %d" % ability.energy_cost
		button.text = "%s  %s\n%s" % [LABELS[index], ability.display_name, detail]
