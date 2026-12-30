## Sample on a fresh physics jump. Pooled rows can move without overlap events.
class_name PerfectJumpZone
extends Node3D

## The original 3.2 ± 1 m zone represents 220–420 ms before crossing.
const REFERENCE_SPEED := 10.0

@export var vault_compatible := true
@export var dimensions := Vector3(1.6, .6, 2.0)
@onready var base_lead := position.z
@onready var obstacle: StaticBody3D = get_parent()
@onready var collision: CollisionShape3D = obstacle.get_node("Collision")


func _ready() -> void:
	add_to_group(&"perfect_jump_zones")
	if OS.is_debug_build() and "--vault-zones" in OS.get_cmdline_user_args():
		var preview := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = dimensions
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(.65, .25, 1, .32)
		box.material = material
		preview.mesh = box
		preview.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(preview)


func live() -> bool:
	return vault_compatible and is_visible_in_tree() and obstacle.collision_layer != 0 and not collision.disabled


## Lead and depth are authored at REFERENCE_SPEED. Scaling local Z also keeps
## the debug mesh and the physics sample in the same coordinate system.
func set_pace(pace: float) -> void:
	position.z = base_lead * pace
	scale.z = pace


func contains(point: Vector3, lane_x: float, pace: float) -> bool:
	if not live() or pace <= 0.0:
		return false
	# Replace the spawn prediction with this jump's actual movement scale.
	set_pace(pace)
	var half_width := (collision.shape as BoxShape3D).size.x * .5
	var offset := to_local(point).abs()
	return absf(lane_x - collision.global_position.x) <= half_width and (
		offset.x <= dimensions.x * .5 and offset.y <= dimensions.y * .5 and offset.z <= dimensions.z * .5)
