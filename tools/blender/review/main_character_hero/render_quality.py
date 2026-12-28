import bpy
from mathutils import Vector
from pathlib import Path

OUT = Path("/mnt/storage/Linux/Personal-projects/m-dash/tools/blender/review/main_character_hero/quality")
OUT.mkdir(parents=True, exist_ok=True)

bpy.ops.wm.open_mainfile(
    filepath="/mnt/storage/Linux/Personal-projects/m-dash/tools/blender/review/main_character_hero/hero_rigged.blend"
)

body = bpy.data.objects["Body"]
src = bpy.data.objects.get("SourceBody")
if src:
    src.hide_render = True
    src.hide_set(True)
athlete = bpy.data.objects.get("Athlete")
if athlete:
    athlete.hide_render = True

scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "TEXTURE"
scene.render.resolution_x = 768
scene.render.resolution_y = 1024
scene.render.film_transparent = False
scene.render.image_settings.file_format = "PNG"
scene.render.filepath = str(OUT / "tmp.png")

world = scene.world or bpy.data.worlds.new("World")
scene.world = world

cam_data = bpy.data.cameras.new("QualityCam")
cam = bpy.data.objects.new("QualityCam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
cam_data.lens = 70


def look_at(eye, target):
    cam.location = Vector(eye)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()


shots = {
    "front": ((0.0, -3.1, 0.95), (0.0, 0.0, 0.9)),
    "shirt": ((0.0, -0.72, 1.28), (0.0, -0.02, 1.26)),
    "pants": ((0.0, -0.85, 0.62), (0.0, -0.02, 0.58)),
    "face": ((0.0, -0.55, 1.62), (0.0, -0.02, 1.60)),
    "hand": ((0.52, -0.42, 0.92), (0.48, -0.03, 0.90)),
}
for name, (eye, target) in shots.items():
    look_at(eye, target)
    scene.render.filepath = str(OUT / f"hero_{name}.png")
    bpy.ops.render.render(write_still=True)
    print("wrote", name)

# clay for holes
scene.display.shading.color_type = "SINGLE"
scene.display.shading.single_color = (0.72, 0.72, 0.74)
for name in ("shirt", "pants"):
    eye, target = shots[name]
    look_at(eye, target)
    scene.render.filepath = str(OUT / f"hero_{name}_clay.png")
    bpy.ops.render.render(write_still=True)
    print("wrote clay", name)
print("done")
