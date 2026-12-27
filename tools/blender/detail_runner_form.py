"""Refine the runner turnaround toward the supplied character sheet.

Keeps the original blend untouched. Writes runner_form_detailed.blend beside it.
The original hands, feet and face stay intact; those forms already read better
than a rebuilt fist or a displaced head.
"""
from math import exp, sin
from pathlib import Path

import bpy
from mathutils import Color, Vector

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "tools/blender/review/runner_form/runner_form.blend"
TARGET = ROOT / "tools/blender/review/runner_form/runner_form_detailed.blend"


def srgb(hex_color):
    value = Color(tuple(int(hex_color[i:i + 2], 16) / 255 for i in (0, 2, 4)))
    return (*value.from_srgb_to_scene_linear(), 1.0)


def set_swatch(name, hex_color):
    material = bpy.data.materials.get(name)
    if material is None:
        return
    color = srgb(hex_color)
    material.diffuse_color = color
    if material.node_tree:
        shader = next((n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if shader:
            shader.inputs["Base Color"].default_value = color


def gauss(value, center, width):
    t = (value - center) / width
    return exp(-t * t)


def smoothstep(edge0, edge1, x):
    t = max(0.0, min(1.0, (x - edge0) / (edge1 - edge0)))
    return t * t * (3.0 - 2.0 * t)


def apply_palette():
    set_swatch("Skin  |  swatch", "DBA27A")
    set_swatch("Hair  |  base", "1F1F24")
    set_swatch("Hair  |  crown", "2A2A32")
    set_swatch("Hair  |  lowlights", "141418")
    set_swatch("Sando", "F5F5F5")
    set_swatch("Sando  |  binding", "E4E4EA")
    set_swatch("Track navy", "1E2A5B")
    set_swatch("Stripe", "D9D9D9")
    set_swatch("Band", "15151A")
    set_swatch("Brow", "1A1418")
    set_swatch("Lip line", "8A4A3A")


def sculpt_arms(obj):
    mesh = obj.data
    for vert in mesh.vertices:
        p = vert.co
        side = 1.0 if p.x >= 0.0 else -1.0
        x = abs(p.x)
        if p.z < 0.92:
            # Subtle knuckle ridge on the existing fist, no grooves.
            if x > 0.22 and 0.80 < p.z < 0.86 and p.y < -0.04:
                p.y -= 0.004 * gauss(p.z, 0.83, 0.025)
            vert.co = p
            continue
        delt = gauss(p.z, 1.34, 0.055) * gauss(x, 0.155, 0.045)
        p.x += side * 0.010 * delt
        p.z += 0.005 * delt
        upper = gauss(p.z, 1.16, 0.07) * smoothstep(0.12, 0.16, x)
        p.y -= 0.008 * upper * gauss(p.y, -0.03, 0.05)
        p.y += 0.006 * upper * gauss(p.y, 0.04, 0.04)
        elbow = gauss(p.z, 1.04, 0.035) * gauss(x, 0.20, 0.04)
        p.y += 0.006 * elbow
        vert.co = p
    mesh.update()


def sculpt_shirt(obj):
    mesh = obj.data
    for vert in mesh.vertices:
        p = vert.co
        if p.z > 1.36 or abs(p.x) > 0.14:
            continue
        fold = sin((p.z - 1.02) * 36.0) * gauss(p.z, 1.08, 0.08)
        radial = Vector((p.x, p.y, 0.0))
        if radial.length > 1e-5:
            p += radial.normalized() * 0.0035 * fold
        vert.co = p
    mesh.update()


def sculpt_pants(obj):
    mesh = obj.data
    for vert in mesh.vertices:
        p = vert.co
        radial = Vector((p.x, p.y * 0.85, 0.0))
        thigh = gauss(p.z, 0.72, 0.10)
        calf = gauss(p.z, 0.38, 0.10)
        if radial.length > 1e-5:
            p += radial.normalized() * (0.004 * thigh + 0.003 * calf)
        knee = gauss(p.z, 0.50, 0.045) * smoothstep(-0.02, -0.10, p.y)
        p.y -= 0.004 * knee
        # Keep the cuffs and soles inside the existing slide clearance.
        vert.co = p
    mesh.update()


def sharpen_hair(obj):
    mesh = obj.data
    if not mesh.vertices:
        return
    coords = [v.co.copy() for v in mesh.vertices]
    center = sum(coords, Vector()) / len(coords)
    crown = Vector((0.0, -0.02, 1.68))
    tip = max(coords, key=lambda p: (p - crown).length)
    axis = tip - center
    if axis.length < 1e-5:
        return
    axis.normalize()
    for vert in mesh.vertices:
        p = vert.co
        along = (p - center).dot(axis)
        radial = (p - center) - axis * along
        tipness = smoothstep(0.0, 0.045, along)
        vert.co = center + axis * (along + 0.007 * tipness) + radial * (1.0 - 0.14 * tipness)
    mesh.update()


def shade_smooth(obj):
    for poly in obj.data.polygons:
        poly.use_smooth = True
    obj.data.update()


def build():
    bpy.ops.wm.open_mainfile(filepath=str(SOURCE))
    apply_palette()
    sculpt_arms(bpy.data.objects["Shoulders, arms and neck"])
    sculpt_shirt(bpy.data.objects["Sando  |  cut and drape"])
    sculpt_pants(bpy.data.objects["Track pants  |  twin stripe"])

    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        collection = obj.users_collection[0].name if obj.users_collection else ""
        if collection.startswith("03"):
            sharpen_hair(obj)
        if collection.startswith(("01", "02", "03", "04")):
            shade_smooth(obj)

    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(TARGET), compress=True)
    print("Wrote", TARGET)


if __name__ == "__main__":
    build()
