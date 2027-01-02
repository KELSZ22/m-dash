"""Render the saved Blender file. Specify shot numbers after --."""
from pathlib import Path
import bpy
import sys

scene=bpy.context.scene
args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []
preview='draft' in args
folder=Path('/tmp/mithi') if preview else Path(__file__).resolve().parents[3]/'docs/tondo/mithi'
folder.mkdir(exist_ok=True,parents=True)
numbers=[int(arg) for arg in args if arg.isdigit()] or list(range(1,9))
scene.render.use_persistent_data=True
scene.cycles.samples=3 if preview else 7
if preview: scene.cycles.max_bounces=2
original={ob:ob.hide_render for ob in bpy.context.view_layer.objects}
for num in numbers:
    keep={6:('Nena','Rosas','Bughaw'),7:('Nena','Amihan')}.get(num)
    for ob,hidden in original.items():
        if ob.type not in ('CAMERA','LIGHT'):
            ob.hide_render=hidden if not keep else (ob.name!='Elevation ground' and ob.get('elevation') not in keep)
    cam=next(o for o in scene.objects if o.type=='CAMERA' and o.name.startswith(f'{num:02}_'))
    scene.camera=cam
    scene.world.mist_settings.start=cam['mist_start']
    scene.world.mist_settings.depth=cam['mist_depth']
    size=(832,468) if preview else (2304,1296)
    if num==8: size=(504,896) if preview else (1440,2560)
    scene.render.resolution_x,scene.render.resolution_y=size
    scene.render.filepath=str(folder/(cam.name+'.png'))
    print('Rendering',cam.name,flush=True)
    bpy.ops.render.render(write_still=True)
