"""Blender background review. Open the generated .blend with this script."""
from pathlib import Path
import json
import sys
import bpy
from mathutils import Vector

root = Path.cwd()
out = root / 'docs/tondo/silong'
plan = json.loads((root/'assets/models/silong/silong.json').read_text())
scene = bpy.context.scene
city = bpy.data.collections['Silong']
kit = bpy.data.collections['Kit']
scene.render.engine = 'CYCLES'
scene.cycles.samples = 5
scene.cycles.max_bounces = 2
scene.cycles.use_denoising = True
scene.render.image_settings.file_format = 'PNG'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.world = bpy.data.worlds.new("Island light")
sky = scene.world.node_tree.nodes.get('Background')
sky.inputs[0].default_value = (.48,.67,1,1)
sky.inputs[1].default_value = 1.08
bpy.ops.object.light_add(type="SUN", location=(-21,-26,36))
sun = bpy.context.object
sun.data.energy = 5.4
sun.data.angle = .09
sun.data.color = (1,.77,.54)
sun.rotation_euler = (-sun.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add()
camera = scene.camera = bpy.context.object
camera.data.clip_end = 650
plain = bpy.data.materials.new('Unpainted')
plain.diffuse_color = (.39,.43,.48,1)
requested = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []


def shoot(key, target, offset, width, size=(1550,1000), focal=34):
    if requested and key not in requested and requested != ["--draft"]:
        return
    camera.location = Vector(target) + Vector(offset)
    camera.rotation_euler = (-Vector(offset)).to_track_quat("-Z","Y").to_euler()
    camera.data.type = 'ORTHO' if width else 'PERSP'
    camera.data.ortho_scale = width or 1
    camera.data.lens = focal
    scene.render.resolution_x,scene.render.resolution_y = size
    scene.render.resolution_percentage = 40 if "--draft" in requested else 100
    scene.render.filepath = str(out/(key+'.png'))
    bpy.ops.render.render(write_still=True)


def isolate(groups):
    for obj, item in zip(city.objects,plan['placements']):
        assert obj.data.name == item[0]
        obj.hide_render = item[5] not in groups


scene.view_settings.exposure = .72
shoot('04_street',(7,31,4.8),(3.5,-16,-2.88),0,(1480,980),22)
scene.view_settings.exposure = .23
isolate(['main','utility','street','life','city','outer'])
shoot('02_overview',(1,83,6),(203,-78,206),254,(1800,1120))
shoot('02_market',(4,26,7),(22,-38,25),0,(1600,960),32)
scene.view_settings.exposure = -.88
bpy.context.view_layer.material_override = plain
shoot('12_geometry',(1,40,7),(47,-42,59),79)
bpy.context.view_layer.material_override = None
scene.view_settings.exposure = .15
isolate(['main','utility','street'])
shoot('03_elevation',(0,83,8),(225,0,9),213,(2280,420))
isolate([])
kit.hide_render = kit.hide_viewport = False
names = ['Sikat','Palay','Luz','Habi','Sinta','Oras','Looban1','Looban2',
         'Barrio0','Barrio1','Bayan0','Barrio4']
for obj in kit.objects:
    obj.hide_render = obj.name not in names
    if not obj.hide_render:
        i = names.index(obj.name)
        obj.location = ((i%4-1.5)*23,[39,-2,-34][i//4],0)
        obj.rotation_euler.z = -.33
bpy.ops.mesh.primitive_plane_add(size=450)
base = bpy.context.object
base.location.z = -.024
base.data.materials.append(plain)
shoot('01_collection',(0,1,8),(0,-175,164),135,(1640,1020))
