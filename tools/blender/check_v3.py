"""Run in Blender with the saved main_character_v3.blend open in background."""
from pathlib import Path
import json
import bpy
import bmesh

scene = bpy.context.scene
out = Path(__file__).resolve().parent / 'review/main_character_v3'
report = json.loads((out / 'validation.json').read_text())
deps = bpy.context.evaluated_depsgraph_get()
objects = [o for o in scene.objects if o.type == 'MESH']
assert not any(o.type == 'ARMATURE' or o.animation_data for o in scene.objects)
assert scene.render.engine == 'BLENDER_EEVEE'
checks = {}
for obj in objects:
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    stats = dict(loose_vertices=sum(not v.link_edges for v in bm.verts),
                 wire_edges=sum(e.is_wire for e in bm.edges),
                 overused_edges=sum(len(e.link_faces)>2 for e in bm.edges),
                 flipped_edges=sum(e.is_manifold and not e.is_contiguous for e in bm.edges),
                 open_edges=sum(e.is_boundary for e in bm.edges))
    bm.free()
    checks[obj.name] = stats
    print(obj.name, stats)
    for stage, m in [('cage', mesh), ('evaluated', obj.evaluated_get(deps).data)]:
        counts = report['parts'][obj.name][stage]
        m.calc_loop_triangles()
        assert (len(m.vertices),len(m.loop_triangles)) == (counts['vertices'], counts['triangles'])
        assert not any(t.area < 1e-14 for t in m.loop_triangles)
        assert all(f.use_smooth for f in m.polygons)
mats = {mat for obj in objects for mat in obj.data.materials}
for mat in mats:
    nodes = mat.node_tree.nodes
    assert {'SHADERTORGB','BSDF_DIFFUSE','EMISSION'} <= {n.type for n in nodes}
    ramp = next(n.color_ramp for n in nodes if n.type == 'VALTORGB')
    assert len(ramp.elements)==3 and ramp.interpolation=='CONSTANT' and mat.specular_intensity==0
print('Materials',len(mats),'Editable', report['cage'], 'Evaluated',report['evaluated'])
(out/'topology.json').write_text(json.dumps(checks,indent=2))
assert all(not any(n for key,n in stats.items() if key!='open_edges') for stats in checks.values())
