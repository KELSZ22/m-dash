"""Encode the 20 fps Godot review frames with Blender 5.3's video sequencer."""
from pathlib import Path

import sys

import bpy

vertical = "--vertical" in sys.argv
out = Path(".godot/vertical_review" if vertical else ".godot/building_review").resolve()
ilaya = "--ilaya" in sys.argv
if ilaya:
    out = Path(".godot/ilaya_review").resolve()
if "--silong" in sys.argv:
    out = Path(".godot/silong_review").resolve()
count = int((out / "frames.txt").read_text())
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.resolution_x = 720
scene.render.resolution_y = 1280
scene.render.resolution_percentage = 100
scene.render.fps = 20
scene.render.fps_base = 1
scene.render.image_settings.media_type = "VIDEO"
scene.render.ffmpeg.format = "MPEG4"
scene.render.ffmpeg.codec = "H264"
scene.render.ffmpeg.constant_rate_factor = "HIGH"
movie = Path("docs/tondo/vertical/sampaguita.mp4").resolve() if vertical else out / "building_transition.mp4"
if ilaya:
    movie = Path("docs/tondo/ilaya/ilaya.mp4").resolve()
if "--silong" in sys.argv:
    movie = Path("docs/tondo/silong/silong.mp4").resolve()
scene.render.filepath = str(movie)
scene.view_settings.view_transform = "Standard"
strip = scene.sequence_editor_create().strips.new_image("Raid", str(out / "frame_0000.jpg"), 1, 1)
for index in range(1, count):
    strip.elements.append(f"frame_{index:04d}.jpg")
strip.frame_final_duration = count
scene.frame_start = 1
scene.frame_end = count
bpy.ops.render.render(animation=True)
