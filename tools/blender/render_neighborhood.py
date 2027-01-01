"""Run from the project root after tools/review_tondo_city.gd.
blender -b --factory-startup --python tools/blender/render_neighborhood.py
"""
import json
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

OUT = Path(".godot/building_review").resolve()
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 10
scene.cycles.max_bounces = 3
scene.cycles.use_denoising = True
scene.render.resolution_x, scene.render.resolution_y = 1440, 960
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.view_settings.look = "AgX - Medium High Contrast"
scene.world = bpy.data.worlds.new("Afternoon")
scene.world.use_nodes = True
sky = scene.world.node_tree.nodes.get("Background")
sky.inputs[0].default_value = (.54, .71, 1, 1)
sky.inputs[1].default_value = 1.15
bpy.ops.object.light_add(type="SUN", location=(10, -15, 22))
sun = bpy.context.object
sun.data.energy = 4.1
sun.data.angle = .14
sun.data.color = (1, .79, .57)
sun.rotation_euler = (-sun.location).to_track_quat("-Z", "Y").to_euler()

# One mesh with a small palette. Godot Y is up and -Z is forward.
verts, faces, colors = [], [], []
palette = {}
for item in json.loads((OUT / "city.json").read_text()):
    x, y, z = item[:3]
    basis = Matrix((item[3:6], item[6:9], item[9:12])).transposed()
    color, drum = item[12:]
    index = palette.setdefault(color, len(palette))
    start = len(verts)
    sides = 12 if drum else 4
    for level in (-1, 1):
        for corner in range(sides):
            angle = 2 * math.pi * corner / sides + (0 if drum else math.pi / 4)
            r = .5 if drum else .5 * math.sqrt(2)
            dx, dy, dz = basis @ Vector((r * math.cos(angle), level * (1 if drum else .5),
                                         -r * math.sin(angle)))
            verts.append((x + dx, -z - dz, y + dy))
    bottom = list(range(start, start + sides))
    faces.extend([bottom[::-1], [i + sides for i in bottom]])
    for i, j in zip(bottom, bottom[1:] + bottom[:1]):
        faces.append((i, j, j + sides, i + sides))
    colors.extend([index] * (sides + 2))

mesh = bpy.data.meshes.new("Raid neighborhood")
mesh.from_pydata(verts, [], faces)
for code in palette:
    mat = bpy.data.materials.new(code)
    mat.use_nodes = True
    paint = mat.node_tree.nodes.get("Principled BSDF")
    paint.inputs["Base Color"].default_value = [pow(v / 255, 2.2) for v in bytes.fromhex(code)] + [1]
    paint.inputs["Roughness"].default_value = .84
    mesh.materials.append(mat)
mesh.polygons.foreach_set("material_index", colors)
mesh.update()
city = bpy.data.objects.new("Buildings and courtyard", mesh)
scene.collection.objects.link(city)
bpy.ops.object.camera_add()
camera = scene.camera = bpy.context.object
camera.data.type = "ORTHO"


def render(label, target, offset, width):
    camera.location = Vector(target) + Vector(offset)
    camera.rotation_euler = (-Vector(offset)).to_track_quat("-Z", "Y").to_euler()
    camera.data.ortho_scale = width
    scene.render.filepath = str(OUT / (label + ".png"))
    bpy.ops.render.render(write_still=True)


render("neighborhood", (0, 8, -3), (23, -38, 38), 59)
render("courtyard", (0, 12, -6), (-12, -52, 47), 31)
