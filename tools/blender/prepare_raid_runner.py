"""Isolate the front study in the supplied four-view GLB and bake a mobile mesh."""
from pathlib import Path
import sys

import bmesh
import bpy

OUTPUT = Path(__file__).resolve().parent / "review/raid_runner"


def isolate(source):
    # Vertices are in Blender coordinates after applying the GLB's node rotation.
    mesh = bmesh.new()
    mesh.from_mesh(source.data)
    bmesh.ops.delete(mesh, geom=[v for v in mesh.verts if v.co.x > -.24], context='VERTS')
    for v in mesh.verts:
        v.co.x += .371
    mesh.to_mesh(source.data)
    mesh.free()


def free_hand(body):
    # The inside of the left fist is fused to the trousers in the source.
    # Split just that bridge and cap both sides before the arm moves away.
    mesh = bmesh.new()
    mesh.from_mesh(body.data)

    def bridge(v):
        x, _, z = v.co
        return .060 < x < .085 and .286 < z < .319

    faces = [f for f in mesh.faces if any(bridge(v) for v in f.verts)]
    edges = {e for f in faces for e in f.edges}
    verts = {v for f in faces for v in f.verts}
    cut = bmesh.ops.bisect_plane(mesh, geom=faces + list(edges) + list(verts),
                                 plane_co=(.072, 0, 0), plane_no=(1, 0, 0))
    seam = [e for e in cut['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
    # The plane also intersects the hip. Split only the closed loop on the fist.
    loop = [max(seam, key=lambda e: max(v.co.z for v in e.verts))]
    for edge in loop:
        for vertex in edge.verts:
            for other in vertex.link_edges:
                if other in seam and other not in loop:
                    loop.append(other)
    bmesh.ops.split_edges(mesh, edges=loop)
    boundary = [e for e in mesh.edges if e.is_boundary]
    caps = bmesh.ops.holes_fill(mesh, edges=boundary)['faces']
    assert len(caps) == 2 and all(f.calc_area() > 0 for f in caps)
    bmesh.ops.triangulate(mesh, faces=caps)
    assert all(e.is_manifold for e in mesh.edges)
    mesh.to_mesh(body.data)
    mesh.free()


def bake(source, body):
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 1
    body.data.materials.clear()
    material = bpy.data.materials.new('Outfit')
    body.data.materials.append(material)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=1.14, island_margin=.0035, margin_method='FRACTION')
    bpy.ops.object.mode_set(mode='OBJECT')
    atlas = bpy.data.images.new("RaidRunner", width=1536, height=1536, alpha=False)
    nodes = material.node_tree.nodes
    texture = nodes.new('ShaderNodeTexImage')
    texture.image = atlas
    nodes.active = texture
    source.select_set(True)
    bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'}, use_selected_to_active=True,
                        cage_extrusion=.003, max_ray_distance=.008, margin=6)
    material.node_tree.links.new(texture.outputs['Color'], nodes.get('Principled BSDF').inputs['Base Color'])
    atlas.pack()


def prepare(path):
    if not bpy.app.background:
        raise RuntimeError("Run in background Blender to preserve the open scene")
    OUTPUT.mkdir(parents=True, exist_ok=True)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(path), merge_vertices=True, import_shading='SMOOTH')
    source = bpy.context.object
    if source is None or source.type != 'MESH' or len(source.data.polygons) != 1_500_000:
        raise ValueError("Expected the four-view GLB supplied for the Raid runner")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    isolate(source)
    bpy.ops.object.duplicate()
    body = bpy.context.object
    body.name = body.data.name = 'Body'
    print('Source triangles', len(body.data.polygons), flush=True)
    modifier = body.modifiers.new("Game mesh", 'DECIMATE')
    modifier.ratio = 18000 / len(body.data.polygons)
    bpy.ops.object.modifier_apply(modifier=modifier.name)
    free_hand(body)
    bpy.ops.object.shade_smooth()
    bake(source, body)
    bpy.data.objects.remove(source, do_unlink=True)
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT / "study.blend"), compress=True)


if __name__ == "__main__":
    prepare(Path(sys.argv[sys.argv.index('--') + 1]).resolve())
