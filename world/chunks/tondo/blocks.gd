## Temporary architectural masses. Bake each group to a shared primitive batch.
extends RefCounted

var _box := BoxMesh.new()
var _poses: Array[Transform3D] = []
var _colors: Array[Color] = []


func _init() -> void:
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.roughness = 1.0
	_box.material = paint


func add(center: Vector3, size: Vector3, color: String, tilt := 0.0, pitch := 0.0) -> void:
	var basis := Basis(Vector3.RIGHT, pitch) * Basis(Vector3.BACK, tilt) * Basis.from_scale(size)
	_poses.append(Transform3D(basis, center))
	_colors.append(Color(color))


func bake() -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_colors = true
	batch.mesh = _box
	batch.instance_count = _poses.size()
	for i in _poses.size():
		batch.set_instance_transform(i, _poses[i])
		batch.set_instance_color(i, _colors[i])
	_poses.clear()
	_colors.clear()
	return batch


func place(parent: Node3D, label: String, distance: float) -> MultiMeshInstance3D:
	var visual := MultiMeshInstance3D.new()
	visual.name = label
	visual.multimesh = bake()
	visual.visibility_range_end = distance
	parent.add_child(visual)
	return visual
