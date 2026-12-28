## Sample on a fresh physics jump. Pooled rows can move without overlap events.
class_name PerfectJumpZone
extends Node3D

@export var vault_compatible := true
@export var dimensions := Vector3(1.6, .6, 2.0)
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


func contains(point: Vector3, lane_x: float) -> bool:
	if not live():
		return false
	var half_width := (collision.shape as BoxShape3D).size.x * .5
	var offset := to_local(point).abs()
	return absf(lane_x - collision.global_position.x) <= half_width and (
		offset.x <= dimensions.x * .5 and offset.y <= dimensions.y * .5 and offset.z <= dimensions.z * .5)
