## Two soft contact patches on the current Raid roof, shared mesh, no shadow pass.
extends Node3D

@onready var runner: CharacterBody3D = $"../Runner"
@onready var skeleton: Skeleton3D = $"../Runner/Visual/Model/Athlete/Skeleton3D"
var _feet: Array[int] = []
var _patches: Array[MeshInstance3D] = []


func _ready() -> void:
	process_physics_priority = 5
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(.035, .018, .08, .60), Color(.035, .018, .08, 0)])
	var texture := GradientTexture2D.new()
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5, .5)
	texture.fill_to = Vector2(1, .5)
	texture.gradient = gradient
	var plane := PlaneMesh.new()
	plane.size = Vector2(.35, .53)
	for side in ["L", "R"]:
		_feet.append(skeleton.find_bone("Foot." + side))
		var patch := MeshInstance3D.new()
		patch.mesh = plane
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_texture = texture
		patch.material_override = material
		_patches.append(patch)
		add_child(patch)
	get_parent().ready.connect(_physics_process.bind(0.0))


func _physics_process(_delta: float) -> void:
	for i in _feet.size():
		var ankle := skeleton.global_transform * skeleton.get_bone_global_pose(_feet[i])
		var patch := _patches[i]
		var height := ankle.origin.y - runner.global_position.y
		patch.visible = runner.is_on_floor() and height < .58
		if patch.visible:
			patch.global_position = Vector3(ankle.origin.x, runner.global_position.y + .004, ankle.origin.z - .045)
			var material := patch.material_override as StandardMaterial3D
			material.albedo_color.a = 1.0 - smoothstep(.12, .58, height)
