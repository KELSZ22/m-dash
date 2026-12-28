import bpy
from mathutils import Vector
from pathlib import Path

OUT = Path("/mnt/storage/Linux/Personal-projects/m-dash/tools/blender/review/main_character_hero/quality")
OUT.mkdir(parents=True, exist_ok=True)


def setup():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_WORKBENCH"
    scene.display.shading.light = "STUDIO"
    scene.display.shading.color_type = "TEXTURE"
    scene.render.resolution_x = 768
    scene.render.resolution_y = 768
    scene.render.image_settings.file_format = "PNG"
    cam_data = bpy.data.cameras.new("ShoulderCam")
    cam = bpy.data.objects.new("ShoulderCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam_data.lens = 70
    return scene, cam


def look_at(cam, eye, target):
    cam.location = Vector(eye)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()


# posed hero
bpy.ops.wm.open_mainfile(
    filepath="/mnt/storage/Linux/Personal-projects/m-dash/tools/blender/review/main_character_hero/hero_rigged.blend"
)
src = bpy.data.objects.get("SourceBody")
if src:
    src.hide_render = True
athlete = bpy.data.objects.get("Athlete")
if athlete:
    athlete.hide_render = True
scene, cam = setup()
look_at(cam, (0.28, -0.55, 1.38), (0.16, 0.0, 1.36))
scene.render.filepath = str(OUT / "hero_shoulder_l.png")
bpy.ops.render.render(write_still=True)
look_at(cam, (-0.28, -0.55, 1.38), (-0.16, 0.0, 1.36))
scene.render.filepath = str(OUT / "hero_shoulder_r.png")
bpy.ops.render.render(write_still=True)
look_at(cam, (0.0, -1.4, 1.35), (0.0, 0.0, 1.32))
scene.render.filepath = str(OUT / "hero_chest.png")
bpy.ops.render.render(write_still=True)

# original source, scaled and grounded, arms down
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(
    filepath="/mnt/storage/Linux/Personal-projects/m-dash/tools/blender/review/main_character_hero/source/main-character.glb"
)
obj = next(o for o in bpy.data.objects if o.type == "MESH")
bpy.ops.object.select_all(action="DESELECT")
obj.select_set(True)
bpy.context.view_layer.objects.active = obj
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
height = max(v.co.z for v in obj.data.vertices) - min(v.co.z for v in obj.data.vertices)
obj.scale = (1.812388 / height,) * 3
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
zs = [v.co.z for v in obj.data.vertices]
obj.location.z += 0.006569 - min(zs)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
scene, cam = setup()
look_at(cam, (0.28, -0.55, 1.38), (0.16, 0.0, 1.36))
scene.render.filepath = str(OUT / "source_shoulder_l.png")
bpy.ops.render.render(write_still=True)
look_at(cam, (0.0, -1.4, 1.35), (0.0, 0.0, 1.32))
scene.render.filepath = str(OUT / "source_chest.png")
bpy.ops.render.render(write_still=True)
print("done")
