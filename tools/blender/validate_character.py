"""Run with blender -b --factory-startup --python-exit-code 1 -P tools/blender/validate_character.py -- model.glb"""

import json
import sys
from pathlib import Path

import bpy


def inspect_character(path: Path) -> dict:
    """Measure the exported character in an isolated background Blender process."""
    if not bpy.app.background or path.suffix.lower() != ".glb" or not path.is_file():
        raise ValueError("Expected background Blender and an existing GLB")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    if "FINISHED" not in bpy.ops.import_scene.gltf(filepath=str(path)):
        raise RuntimeError(f"Could not import {path}")
    bpy.context.view_layer.update()
    objects = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    if not objects:
        raise ValueError("GLB contains no meshes")

    materials = set()
    missing_colors = []
    unassigned = triangles = degenerate = smooth = 0
    low = [float("inf")] * 3
    high = [float("-inf")] * 3
    for obj in objects:
        mesh = obj.data
        if not mesh.color_attributes:
            missing_colors.append(obj.name)
        for v in mesh.vertices:
            for i, value in enumerate(obj.matrix_world @ v.co):
                low[i] = min(low[i], value)
                high[i] = max(high[i], value)
        mesh.calc_loop_triangles()
        triangles += len(mesh.loop_triangles)
        degenerate += sum(t.area < 1e-12 for t in mesh.loop_triangles)
        for face in mesh.polygons:
            smooth += int(face.use_smooth)
            mat = mesh.materials[face.material_index] if mesh.materials else None
            if mat:
                materials.add(mat.name)
            else:
                unassigned += 1

    return {
        "file": str(path),
        "bytes": path.stat().st_size,
        "mesh_objects": len(objects),
        "triangles": triangles,
        "within_3000_to_6000": 3000 <= triangles <= 6000,
        "degenerate_triangles": degenerate,
        "imported_smooth_faces": smooth,
        "materials": sorted(materials),
        "unassigned_faces": unassigned,
        "meshes_without_vertex_colors": missing_colors,
        "bounds_m_blender_xyz": [[round(v, 5) for v in point] for point in (low, high)],
        "feet_at_ground": abs(low[2]) < 0.001,
    }


if __name__ == "__main__":
    model = Path(sys.argv[sys.argv.index("--") + 1]).resolve()
    print(json.dumps(inspect_character(model), indent=2, allow_nan=False))
