"""Headless read-only checks for the Mithi source and optional render set."""
from collections import Counter
from pathlib import Path
import sys
import bpy
import numpy as np

city=bpy.data.collections['M_DASH_TONDO']
assert len(city.children)==12
assert not bpy.data.libraries
designs=[c for c in bpy.data.collections if c.asset_data]
assert len(designs)==32
assert all(c.objects and any(o.name.startswith(c.name+' • walls') for o in c.objects) for c in designs)
assert len(bpy.data.cameras)==8
placements=Counter(o.instance_collection.name for o in bpy.context.view_layer.objects if o.instance_collection)
assert set(placements)=={c.name for c in designs}
assert all(o.matrix_world.determinant()>0 for o in bpy.data.objects)
images=[im for im in bpy.data.images if im.name.startswith('Mithi')]
assert len(images)==10
assert all(im.packed_file and tuple(im.size)==(512,512) for im in images)
print('Packed maps',len(images))
print('Designs',len(designs),'Placements',sum(placements.values()))
print('Materials',len([m for m in bpy.data.materials if m.asset_data]))
for col in city.children:
    print(col.name,'direct meshes',sum(o.type=='MESH' for o in col.objects),
          'direct instances',sum(o.instance_collection is not None for o in col.objects))
errors=[]
for mesh in bpy.data.meshes:
    assert mesh.uv_layers.active and mesh.materials and len(mesh.polygons),mesh.name
    uv=np.empty(len(mesh.loops)*2,'f')
    mesh.uv_layers.active.data.foreach_get('uv',uv)
    assert np.isfinite(uv).all() and np.ptp(uv)>0,mesh.name
    normals=np.empty(len(mesh.polygons)*3,'f')
    mesh.polygons.foreach_get('normal',normals)
    assert np.isfinite(normals).all()
    if mesh.validate(verbose=False): errors.append((mesh.name,'mesh validation'))
    zero=sum(f.area<=1e-12 for f in mesh.polygons)
    if zero: errors.append((mesh.name,'zero-area faces',zero))
print(len(bpy.data.meshes),'meshes',sum(len(m.polygons) for m in bpy.data.meshes),'source faces')
assert not errors,errors
if 'renders' in sys.argv:
    out=Path(__file__).resolve().parents[3]/'docs/tondo/mithi'
    for cam in sorted(bpy.data.cameras,key=lambda c:c.name):
        image=bpy.data.images.load(str(out/(cam.name+'.png')))
        size=(1440,2560) if cam.name.startswith('08') else (2304,1296)
        assert tuple(image.size)==size,(cam.name,image.size)
        print(cam.name,size)
        bpy.data.images.remove(image)
    sheet=bpy.data.images.load(str(out/'house_index.png'))
    assert tuple(sheet.size)==(3200,2000)
    bpy.data.images.remove(sheet)
print('Source checks passed')

# Optionally simulate File > Append from a second project in this
# background process. Never save the temporary scene over the source.
if 'append' in sys.argv:
    assert bpy.app.background
    source=bpy.data.filepath
    names=[c.name for c in designs]
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with bpy.data.libraries.load(source,link=False,assets_only=True) as (available,loaded):
        assert set(names)<=set(available.collections)
        loaded.collections=names
    assert all(loaded.collections)
    for c in loaded.collections:
        bpy.context.scene.collection.children.link(c)
        assert all(o.type=='MESH' and o.data.materials for o in c.objects),c.name
    bpy.context.view_layer.update()
    # Blender may retain the source name in Libraries even for a local append.
    for kind in (bpy.data.collections,bpy.data.meshes,bpy.data.images,bpy.data.materials,bpy.data.objects):
        assert not [item.name for item in kind if item.library]
    textures=[im for im in bpy.data.images if im.name.startswith('Mithi')]
    assert textures and all(im.packed_file for im in textures)
    print('Appended',len(loaded.collections),'building assets into an empty scene')
