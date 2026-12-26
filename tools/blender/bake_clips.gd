## Split one in-place Blender take at reference frame boundaries (30 fps).
extends RefCounted


static func bake(take: String, bounds: Array, clips: Array, loop: StringName) -> Error:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file("res://.godot/%s/%s.glb" % [take, take], state) != OK:
		return ERR_FILE_CANT_READ
	var scene := doc.generate_scene(state, 60.0)
	var player := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var source := player.get_animation(player.get_animation_list()[0])
	var library := AnimationLibrary.new()
	for i in clips.size():
		if clips[i] == &"":
			continue
		var clip := Animation.new()
		clip.length = (bounds[i + 1] - bounds[i]) / 30.0
		if clips[i] == loop:
			clip.loop_mode = Animation.LOOP_LINEAR
		for track in source.get_track_count():
			var path := source.track_get_path(track)
			var kind := source.track_get_type(track)
			if kind != Animation.TYPE_ROTATION_3D and not (
					kind == Animation.TYPE_POSITION_3D and path.get_subname(0) == &"Pelvis"):
				continue
			var dest := clip.add_track(kind)
			clip.track_set_path(dest, path)
			for frame in range(bounds[i] * 2, bounds[i + 1] * 2 + 1):
				var time := frame / 60.0
				var local: float = (frame - bounds[i] * 2) / 60.0
				if kind == Animation.TYPE_ROTATION_3D:
					clip.rotation_track_insert_key(dest, local, source.rotation_track_interpolate(track, time))
				else:
					clip.position_track_insert_key(dest, local, source.position_track_interpolate(track, time))
		library.add_animation(clips[i], clip)
	scene.free()
	return ResourceSaver.save(library, "res://assets/animations/%s.res" % take, ResourceSaver.FLAG_COMPRESS)
