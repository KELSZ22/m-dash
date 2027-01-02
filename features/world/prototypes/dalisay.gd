## Fixed art review. No connection to the Raid stream or interaction resolver.
extends Node3D

const KIT := preload("res://assets/models/dalisay/dalisay.glb")
const PLAN := preload("res://assets/models/dalisay/dalisay.json")
@onready var runner: Runner = $Runner
@onready var chase: Camera3D = $FollowCamera
@onready var district: Node3D = $District


func _ready() -> void:
	var library := KIT.instantiate()
	var plan: Dictionary = PLAN.data
	for index in plan.placements.size():
		var p: Array = plan.placements[index]
		var instance := MeshInstance3D.new()
		instance.name = "%s_%03d" % [p[0], index]
		instance.mesh = (library.get_node(p[0]) as MeshInstance3D).mesh
		instance.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(p[4])), Vector3(p[1], p[3], -p[2]))
		if plan.art_notes.has(str(index)):
			instance.set_meta("art_note", plan.art_notes[str(index)])
		if p[5] in ["sky", "middle"]:
			instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		district.add_child(instance)
		if p[5] == "focus":
			_add_shell(instance, plan.solids[p[0]])
	library.free()
	# Sample the existing animation in place. The body stays on the reference mark.
	runner.set_physics_process(false)
	runner.velocity.z = -runner.running_speed


func _add_shell(art: MeshInstance3D, boxes: Array) -> void:
	var body := StaticBody3D.new()
	art.add_child(body)
	for dimensions: Array in boxes:
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(dimensions[3], dimensions[5], dimensions[4])
		collision.shape = shape
		collision.position = Vector3(dimensions[0], dimensions[2], -dimensions[1])
		body.add_child(collision)
