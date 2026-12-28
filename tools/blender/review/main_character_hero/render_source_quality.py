import bpy
from mathutils import Vector
from pathlib import Path

OUT = Path("/mnt/storage/Linux/Personal-projects/m-dash/tools/blender/review/main_character_hero/quality")
OUT.mkdir(parents=True, exist_ok=True)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(
    filepath="/mnt/storage/Linux/Personal-projects/m-dash/tools/blender/review/main_character_hero/source/main-character.glb"
)
obj = next(o for o in bpy.data.objects if o.type == "MESH")
print("source verts", len(obj.data.vertices), "faces", len(obj.data.polygons))
for img in bpy.data.images:
    print("img", img.name, tuple(img.size))

# scale/ground like optimize: apply transforms, keep original pose
bpy.ops.object.select_all(action="DESELECT")
obj.select_set(True)
bpy.context.view_layer.objects.active = obj
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
zs = [v.co.z for v in obj.data.vertices]
height = max(zs) - min(zs)
print("source height", height, "z", min(zs), max(zs))
# uniform scale to target height and ground
TARGET_HEIGHT = 1.812388
SOLE_Z = 0.006569
obj.scale = (TARGET_HEIGHT / height,) * 3
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
zs = [v.co.z for v in obj.data.vertices]
obj.location.z += SOLE_Z - min(zs)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

scene = bpy.context.scene
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.light = "STUDIO"
scene.display.shading.color_type = "TEXTURE"
scene.render.resolution_x = 768
scene.render.resolution_y = 1024
scene.render.image_settings.file_format = "PNG"

cam_data = bpy.data.cameras.new("QualityCam")
cam = bpy.data.objects.new("QualityCam", cam_data)
scene.collection.objects.link(cam)
scene.camera = cam
cam_data.lens = 70


def look_at(eye, target):
    cam.location = Vector(eye)
    cam.rotation_euler = (Vector(target) - cam.location).to_track_quat("-Z", "Y").to_euler()

# source is arms-down, so shirt/pants cameras still work; hands are lower
shots = {
    "front": ((0.0, -3.1, 0.95), (0.0, 0.0, 0.9)),
    "shirt": ((0.0, -0.72, 1.28), (0.0, -0.02, 1.26)),
    "pants": ((0.0, -0.85, 0.62), (0.0, -0.02, 0.58)),
    "face": ((0.0, -0.55, 1.62), (0.0, -0.02, 1.60)),
}
for name, (eye, target) in shots.items():
    look_at(eye, target)
    scene.render.filepath = str(OUT / f"source_{name}.png")
    bpy.ops.render.render(write_still=True)
    print("wrote", name)
print("done")
