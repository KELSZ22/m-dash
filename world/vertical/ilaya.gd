## Shared Ilaya kit and finish for the review scene and the live stream.
extends "res://world/vertical/neighborhood.gd"

var _paint := ShaderMaterial.new()


func _init() -> void:
	district.modules = preload("res://assets/models/ilaya/ilaya.glb")
	district.layout = preload("res://assets/models/ilaya/ilaya.json")
	_paint.shader = preload("ilaya.gdshader")
	_paint.set_shader_parameter("grain", preload("ilaya_grain.tres"))
	district.child_entered_tree.connect(_paint_facade)


func _paint_facade(child: Node) -> void:
	if child is GeometryInstance3D:
		if child is MeshInstance3D and not _paint.get_shader_parameter("atlas"):
			var material := child.mesh.surface_get_material(0) as StandardMaterial3D
			_paint.set_shader_parameter("atlas", material.albedo_texture)
		child.material_override = _paint


## Check the low frontage under each crossing using the imported mesh bounds.
## Leave room for the missed-jump clip below the precision destination.
func _clear_crossing(link: Link) -> bool:
	if not super._clear_crossing(link):
		return false
	var clearance := link.rise - (link.config.fall_depth if link.precision else 0.0)
	var found := false
	for art in district.infill:
		var bounds := (link.global_transform.affine_inverse() * art.global_transform) * art.get_aabb()
		if bounds.position.z >= 0.0 or bounds.end.z <= -link.span:
			continue
		if bounds.end.y >= minf(0.0, clearance) or found:
			return false
		found = true
	return found
