import bmesh
import bpy

def hole_stats(label, obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    bm.edges.ensure_lookup_table()
    boundary = [e for e in bm.edges if e.is_boundary]
    visited = set()
    loops = []
    for e in boundary:
        if e.index in visited:
            continue
        stack = [e]
        n = 0
        while stack:
            cur = stack.pop()
            if cur.index in visited:
                continue
            visited.add(cur.index)
            n += 1
            for v in cur.verts:
                for ne in v.link_edges:
                    if ne.is_boundary and ne.index not in visited:
                        stack.append(ne)
        loops.append(n)
    loops.sort(reverse=True)
    islands = 0
    seen = set()
    for v in bm.verts:
        if v.index in seen:
            continue
        islands += 1
        stack = [v]
        seen.add(v.index)
        while stack:
            cur = stack.pop()
            for e in cur.link_edges:
                o = e.other_vert(cur)
                if o.index not in seen:
                    seen.add(o.index)
                    stack.append(o)
    print(
        label,
        "verts",
        len(bm.verts),
        "faces",
        len(bm.faces),
        "boundary",
        len(boundary),
        "loops",
        len(loops),
        "islands",
        islands,
        "largest",
        loops[:8],
    )
    bm.free()


bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(
    filepath="/mnt/storage/Linux/Personal-projects/m-dash/tools/blender/review/main_character_hero/source/main-character.glb"
)
src = next(o for o in bpy.data.objects if o.type == "MESH")
hole_stats("source", src)

bpy.ops.wm.open_mainfile(
    filepath="/mnt/storage/Linux/Personal-projects/m-dash/tools/blender/review/main_character_hero/optimized.blend"
)
opt = next(o for o in bpy.data.objects if o.type == "MESH")
hole_stats("optimized", opt)
