## Finite stepped market. No writes to the Ilaya layout or Raid generator.
extends "res://world/vertical/neighborhood.gd"

const STEP := preload("res://features/parkour/context/terrace.tres")
var paint := ShaderMaterial.new()


func _init() -> void:
	roofs = ["Sikat", "Palay", "Luz", "Oras", "Sinta", "Habi"]
	centers = [0.0, 0.0, 0.0, -1.25, -1.25, 1.1]
	steps = {"Sikat": STEP, "Palay": STEP, "Oras": STEP}
	precision_source = "Luz"
	# Separate the pickup from the landing tick of the condenser vault.
	pickup_offsets = {"Palay": 6.0}
	district.modules = preload("res://assets/models/silong/silong.glb")
	district.layout = preload("res://assets/models/silong/silong.json")
	paint.shader = preload("silong.gdshader")
	paint.set_shader_parameter("grain", preload("ilaya_grain.tres"))
	district.child_entered_tree.connect(_apply_paint)


func _apply_paint(child: Node) -> void:
	if child is GeometryInstance3D:
		if child is MeshInstance3D and not paint.get_shader_parameter("atlas"):
			var material := child.mesh.surface_get_material(0) as StandardMaterial3D
			paint.set_shader_parameter("atlas", material.albedo_texture)
		child.material_override = paint


func _prepare_camera() -> void:
	var camera := get_node("../FollowCamera") as Camera
	camera.profile = camera.profile.duplicate()
	camera.profile.camera_distance = 2.54
	camera.profile.camera_height = 1.82
	camera.profile.downward_tilt = 9.0
	camera.profile.base_fov = 69.0
	camera.profile.ramp_approach = Camera.Profile.Shot.new(Vector3(.76, .52, 8), 0, 0, 1, .48)
	camera.profile.ramp_dash = Camera.Profile.Shot.new(Vector3(.42, .22, 6), .42, .7, 3, .3)
	camera.profile.launch = Camera.Profile.Shot.new(Vector3(.8, .63, 12), .84, .82, 1.5, .3)
	camera.profile.air_roll = Camera.Profile.Shot.new(Vector3(.94, .74, 14), 1.1, .92, -1, .35)
	camera.vault_shot = Camera.Profile.Shot.new(Vector3(.25, .31, 5), .61, .8, 1, .19)
	camera.slide_shot = Camera.Profile.Shot.new(Vector3(-.04, .06, 1.5), 0, 0, 1, .17)
	camera.reset_tracking()
