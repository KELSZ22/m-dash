"""Keep the supplied hero mesh intact so clothing, hair and skin stay complete."""
from pathlib import Path

import bpy

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "tools/blender/review/main_character_hero"
SOURCE = OUT / "source/main-character.glb"


def triangle_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def apply_object(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def optimize():
    if not bpy.app.background:
        raise RuntimeError("Run in background Blender to preserve the live scene")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    obj = next(o for o in bpy.data.objects if o.type == "MESH")
    apply_object(obj)
    print("imported", len(obj.data.vertices), "verts", triangle_count(obj), "tris")
    obj.name = "HeroOptimized"
    obj.data.name = "HeroOptimized"

    for image in bpy.data.images:
        if image.size[0] >= 1024:
            print("keep", image.name, tuple(image.size))

    mat = obj.data.materials[0]
    mat.name = "Outfit"
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "optimized.blend"), compress=True)
    print("saved", OUT / "optimized.blend")


if __name__ == "__main__":
    optimize()
