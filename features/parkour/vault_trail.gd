## Two short ribbons sampled after the AnimationTree updates. Runner-relative
## samples survive a course rebase without stretching across the scene.
extends MeshInstance3D

const Controller = preload("parkour_controller.gd")
const LENGTH := 7
@export var controller: Controller
@onready var _rig: Skeleton3D = $"../Visual/Model/Athlete/Skeleton3D"
var _ribbon := ImmediateMesh.new()
var _bones: Array[int] = []
var _samples := PackedVector3Array()
var _count := 0


func _ready() -> void:
	process_physics_priority = controller.player.process_physics_priority + 2
	mesh = _ribbon
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material_override = material
	_bones = [_rig.find_bone("Foot.L"), _rig.find_bone("Hand.R")]
	_samples.resize(LENGTH * _bones.size())


func _physics_process(_delta: float) -> void:
	var player := controller.player
	if _count > 0:
		_ribbon.clear_surfaces()
	if not player.vault or controller.speed_vault.effect_intensity <= 0:
		_count = 0
		return
	var phase := player.vault.phase
	var opacity := smoothstep(.2, .43, phase) * (1.0 - smoothstep(.6, .82, phase))
	if opacity <= 0.0:
		_count = 0
		return
	_count = mini(_count + 1, LENGTH)
	for i in _bones.size():
		var start := i * LENGTH
		for j in range(_count - 1, 0, -1):
			_samples[start + j] = _samples[start + j - 1] - player.get_position_delta()
		_samples[start] = to_local(_rig.global_transform * _rig.get_bone_global_pose(_bones[i]).origin)
		if _count < 2:
			continue
		_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for j in _count:
			var weight := 1.0 - float(j) / (_count - 1)
			var color := controller.speed_vault.tint
			color.a = minf(.85, weight * opacity * .78 * controller.speed_vault.effect_intensity)
			var width := Vector3(.045, .052, 0) * weight
			_ribbon.surface_set_color(color)
			_ribbon.surface_add_vertex(_samples[start + j] - width)
			_ribbon.surface_set_color(color.lerp(Color(.94, .77, 1, color.a), .8))
			_ribbon.surface_add_vertex(_samples[start + j] + width)
		_ribbon.surface_end()
