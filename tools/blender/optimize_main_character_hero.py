"""Optimize the supplied hero mesh while preserving silhouette, UVs and identity."""
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "tools/blender/review/main_character_hero"
SOURCE = OUT / "source/main-character.glb"
TARGET_BODY_TRIS = 26000
TARGET_HAIR_TRIS = 7000
ALBEDO_SIZE = 2048
NORMAL_SIZE = 1024


def world_coords(obj):
    mesh = obj.data
    n = len(mesh.vertices)
    local = [0.0] * (n * 3)
    mesh.vertices.foreach_get("co", local)
    mw = obj.matrix_world
    pts = []
    for i in range(n):
        pts.append(mw @ Vector((local[3 * i], local[3 * i + 1], local[3 * i + 2])))
    return pts


def triangle_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def apply_object(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def neck_height(pts):
    zs = [p.z for p in pts]
    minz, maxz = min(zs), max(zs)
    height = maxz - minz
    best = None
    for step in range(78, 90):
        t = step / 100.0
        band = [p for p in pts if minz + (t - 0.012) * height <= p.z <= minz + (t + 0.012) * height]
        if len(band) < 20:
            continue
        width = max(p.x for p in band) - min(p.x for p in band)
        if best is None or width < best[0]:
            best = (width, minz + t * height)
    if best is None:
        return minz + 0.84 * height
    return best[1]


def separate_hair(obj, neck_z):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="DESELECT")
    bpy.ops.object.mode_set(mode="OBJECT")
    mesh = obj.data
    # Hair is the high shell above the neck pinch, including bangs that drop
    # slightly in front of the forehead.
    cutoff = neck_z + 0.012
    for poly in mesh.polygons:
        poly.select = all(mesh.vertices[i].co.z >= cutoff for i in poly.vertices)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.separate(type="SELECTED")
    bpy.ops.object.mode_set(mode="OBJECT")
    selected = [o for o in bpy.context.selected_objects if o.type == "MESH"]
    hair = next(o for o in selected if o != obj)
    hair.name = "HeroHair"
    obj.name = "HeroBody"
    return obj, hair


def decimate(obj, target_tris):
    current = triangle_count(obj)
    if current <= target_tris:
        print(obj.name, "already", current, "tris")
        return
    ratio = max(0.002, min(1.0, target_tris / float(current)))
    mod = obj.modifiers.new("Optimize", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = ratio
    mod.use_collapse_triangulate = True
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    print(obj.name, current, "->", triangle_count(obj), "tris, ratio", round(ratio, 5))


def resize_image(image, size):
    if image.size[0] <= size and image.size[1] <= size:
        return
    image.scale(size, size)
    image.pack()
    print("resized", image.name, "to", tuple(image.size))


def join_meshes(body, hair):
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    hair.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.name = "HeroOptimized"
    body.data.name = "HeroOptimized"
    return body


def cleanup(obj):
    mesh = bmesh.new()
    mesh.from_mesh(obj.data)
    bmesh.ops.remove_doubles(mesh, verts=mesh.verts, dist=0.00005)
    bmesh.ops.recalc_face_normals(mesh, faces=mesh.faces)
    mesh.to_mesh(obj.data)
    mesh.free()
    obj.data.update()


def optimize():
    if not bpy.app.background:
        raise RuntimeError("Run in background Blender to preserve the live scene")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(SOURCE))
    obj = next(o for o in bpy.data.objects if o.type == "MESH")
    apply_object(obj)
    print("imported", len(obj.data.vertices), "verts", triangle_count(obj), "tris")
    pts = [v.co.copy() for v in obj.data.vertices]
    neck = neck_height(pts)
    print("neck z", neck)
    body, hair = separate_hair(obj, neck)
    print("split body", triangle_count(body), "hair", triangle_count(hair))
    decimate(body, TARGET_BODY_TRIS)
    decimate(hair, TARGET_HAIR_TRIS)
    cleanup(body)
    cleanup(hair)
    joined = join_meshes(body, hair)
    cleanup(joined)
    print("joined", len(joined.data.vertices), "verts", triangle_count(joined), "tris")

    albedo = bpy.data.images.get("texture_pbr_20250901")
    normal = bpy.data.images.get("texture_pbr_20250901_normal")
    metal = bpy.data.images.get("texture_pbr_20250901_metallic-texture_pbr_20250901_roughness")
    if albedo:
        resize_image(albedo, ALBEDO_SIZE)
    if normal:
        resize_image(normal, NORMAL_SIZE)
    if metal:
        # Compatibility shading uses a constant roughness. Keep a packed copy
        # in the blend, but do not require the 4K map at runtime.
        metal.scale(512, 512)
        metal.pack()

    mat = joined.data.materials[0]
    mat.name = "Outfit"
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "optimized.blend"), compress=True)
    print("saved", OUT / "optimized.blend")


if __name__ == "__main__":
    optimize()
