"""Run from project root using Blender background mode."""
import sys
from pathlib import Path
import bpy
import json
if not bpy.app.background:
    raise RuntimeError("Build in a separate Blender background session")
sys.dont_write_bytecode = True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from mathutils import Vector
from studio import kit, block, dest, source, proxies
from buildings import buildings
from facades import components
from rooftops import props
from barrio import compose
from review import scene, shoot, stand, plain, camera, plate, swatches

sizes = buildings()
parts = components()
equipment = props()
plan = compose()
plan['solids'] = sizes
stand.hide_render = stand.hide_viewport = True
proxies.hide_viewport = True
# Spread the GLB nodes out for model viewers. Only local meshes are shared
# with the review scene, whose transforms come from the art layout.
for i,ob in enumerate(kit.objects):
    ob.location = ((i%7-3)*18, (i//7-3)*19, 0) if ob.name!='Kalye' else (0,0,-1)
if '--export' in sys.argv:
    (dest/'dalisay.json').write_text(json.dumps(plan,indent=1)+'\n')
    bpy.ops.object.select_all(action='DESELECT')
    for ob in kit.objects:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=str(dest/'dalisay.glb'),export_format='GLB',
        use_selection=True,export_yup=True,export_texcoords=True,export_normals=True,
        export_animations=False,export_cameras=False,export_lights=False)
for ob in kit.objects:
    ob.location.x += 280
    if ob.name+'Proxy' in proxies.objects:
        proxies.objects[ob.name+'Proxy'].location = ob.location
kit.hide_viewport = True
if '--export' in sys.argv:
    camera.location = (11,-13,18)
    camera.rotation_euler = (Vector((-5,7,8))-camera.location).to_track_quat('-Z','Y').to_euler()
    camera.data.lens = 35
    scene.render.resolution_x,scene.render.resolution_y = 1536,960
    scene.render.filepath = '//dalisay_review.png'
    bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True)
print('Dalisay',len(plan['placements']),'instances')

if '--block' in sys.argv or '--overview' in sys.argv:
    shoot('05_block',(0,18,5),(2,-55,131),126,(1520,1280),samples=4)
if '--block' in sys.argv:
    shoot('05_aerial',(-2,6,6),(25,-23,46),0,(1584,1080),42,6)
    shoot('06_isometric',(-2,6,6),(55,-55,55),53,(1500,1120),samples=6)
if '--block' in sys.argv or '--details' in sys.argv:
    scene.view_settings.exposure = .31
    shoot('09_street',(-3.07,8.8,4.26),(3.59,-7.62,-2.51),0,(1500,1000),20,8)
    scene.view_settings.exposure = -.83
    scene.view_layers[0].material_override = plain
    shoot('12_clay',(-4,7,7),(19,-21,18),0,(1320,880),33)
    scene.view_layers[0].material_override = None
    scene.view_settings.exposure = 0
    for ob,p in zip(block.objects,plan['placements']):
        ob.hide_render = p[1]>-3 or p[1]<-15 or p[2]<-11 or p[2]>13 or p[5]=='street'
    shoot('07_front',(-8,1,7.5),(65,0,0),28.5,(1460,850))
    for ob,p in zip(block.objects,plan['placements']):
        ob.hide_render = ob.hide_render or p[2]<-4
    shoot('08_side',(-9,3,7.5),(0,-55,0),20.6,(1160,912))

if '--plates' in sys.argv:
    plate('01_houses',list(sizes),3,17,26,37,55,(1560,1160))
    plate('02_modules',parts,4,7.6,9,37,32,(1460,1040))
if '--props' in sys.argv:
    plate('03_rooftops',equipment,4,4.6,7.5,35,21,(1270,1320))
    swatches()
