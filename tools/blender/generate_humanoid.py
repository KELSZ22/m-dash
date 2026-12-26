"""Run with blender -b --factory-startup --python-exit-code 1 -P tools/blender/generate_humanoid.py"""

from pathlib import Path

import bpy


def material(name, rgb):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*rgb, 1.0)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    shader.inputs["Base Color"].default_value = mat.diffuse_color
    return mat


def box(name, center, size, mat):
    bpy.ops.mesh.primitive_cube_add(size=1, location=center)
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = size
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(mat)


def build():
    teal = material("Teal", (0.02, 0.52, 0.45))
    navy = material("Navy", (0.02, 0.04, 0.1))
    gold = material("Gold", (1.0, 0.48, 0.04))
    box("Helmet", (0, 0, 1.58), (.38, .36, .36), teal)
    box("Visor", (0, -.18, 1.59), (.32, .05, .12), gold)
    box("Torso", (0, 0, 1.1), (.5, .32, .6), teal)
    for side, sign in (("L", 1), ("R", -1)):
        x = sign * .14
        box("Arm." + side, (sign * .35, 0, 1.12), (.18, .24, .52), navy)
        box("Glove." + side, (sign * .35, 0, .78), (.19, .25, .16), gold)
        box("Leg." + side, (x, 0, .47), (.23, .27, .66), navy)
        box("Boot." + side, (x, -.05, .07), (.25, .38, .14), gold)


def verify(path, expected):
    meshes = {obj.name: obj.active_material.name for obj in bpy.context.scene.objects
              if obj.type == "MESH" and obj.data.polygons and obj.active_material}
    if meshes != expected or not path.stat().st_size:
        raise RuntimeError(f"Invalid character in {path}: {meshes}")
    print(f"Verified {path} ({len(meshes)} meshes, {len(set(meshes.values()))} materials)")


def main():
    if not bpy.app.background:
        raise RuntimeError("Run in background mode to protect the open scene")
    print("Blender", bpy.app.version_string)
    output = Path(__file__).resolve().parent / "test_assets"
    output.mkdir(exist_ok=True)
    blend = output / "humanoid.blend"
    glb = output / "humanoid.glb"
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version = 0
    build()
    expected = {obj.name: obj.active_material.name for obj in bpy.context.scene.objects}
    if "FINISHED" not in bpy.ops.wm.save_as_mainfile(filepath=str(blend)):
        raise RuntimeError("Blend save failed")
    if "FINISHED" not in bpy.ops.export_scene.gltf(filepath=str(glb), export_format="GLB"):
        raise RuntimeError("GLB export failed")
    bpy.ops.wm.open_mainfile(filepath=str(blend))
    verify(blend, expected)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(glb))
    verify(glb, expected)


if __name__ == "__main__":
    main()
