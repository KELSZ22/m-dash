## Run tools/blender/refine_sprint.py in Blender first. Import only edited
## channels. JointPose still owns the final forearm twist, wrists and fingers.
extends SceneTree

const RIG = preload("res://assets/models/characters/runner_rig.scn")
const SOURCE = preload("res://assets/animations/fluid_sprint.res")
const PATH := "res://assets/animations/urgent_sprint.res"


func _initialize() -> void:
	var rig := RIG.instantiate()
	var skeleton := rig.find_child("Skeleton3D", true, false) as Skeleton3D
	var library := AnimationLibrary.new()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://.godot/urgent/rotations.json"))
	if not data is Dictionary or data.size() != 4:
		push_error("Generate the four actions with tools/blender/refine_sprint.py first")
		rig.free()
		quit(1)
		return
	for name: String in data:
		var source := "Sprint" if name == "PressureSprint" else name
		var clip := SOURCE.get_animation(source).duplicate() as Animation
		clip.resource_name = name
		var channels: Dictionary = data[name]
		var count := 0
		for track in clip.get_track_count():
			var bone := clip.track_get_path(track).get_subname(0)
			if not channels.has(bone):
				continue
			var rest := skeleton.get_bone_rest(skeleton.find_bone(bone)).basis.get_rotation_quaternion()
			var keys: Array = channels[bone]
			assert(clip.track_get_key_count(track) == keys.size() + 1)
			for i in range(keys.size() + 1):
				var v: Array = keys[i % keys.size()]
				var q := rest * Quaternion(v[1], v[2], v[3], v[0])
				clip.track_set_key_value(track, i, q.normalized())
			count += 1
		assert(count == channels.size())
		library.add_animation(name, clip)
	rig.free()
	quit(ResourceSaver.save(library, PATH, ResourceSaver.FLAG_COMPRESS))
