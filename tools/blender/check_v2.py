import bpy, json
from pathlib import Path
scene=bpy.context.scene
objects=[o for o in scene.objects if o.type=='MESH']
mats={m for o in objects for m in o.data.materials}
assert not any(o.type=='ARMATURE' or o.animation_data for o in scene.objects)
assert scene.render.engine=='BLENDER_EEVEE'
for m in mats:
    nodes=m.node_tree.nodes
    assert {'SHADERTORGB','BSDF_DIFFUSE','EMISSION'} <= {n.type for n in nodes}
    ramp=next(n for n in nodes if n.type=='VALTORGB').color_ramp
    assert len(ramp.elements)==3 and ramp.interpolation=='CONSTANT' and m.specular_intensity==0
meshes=[o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data for o in objects]
for m in meshes:
    m.calc_loop_triangles()
    assert all(t.area>1e-12 for t in m.loop_triangles)
    assert all(f.use_smooth for f in m.polygons)
total=sum(len(m.loop_triangles) for m in meshes)
print('Reopened',len(meshes),len(mats),total)
print('Vertices',sum(len(m.vertices) for m in meshes))
