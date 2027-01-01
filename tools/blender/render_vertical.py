"""Blender background review. Open the generated .blend with this script."""
from pathlib import Path
import json
import math
import sys
import bpy
from mathutils import Vector

root = Path.cwd()
out = root / 'docs/tondo/vertical'
plan = json.loads((root/'assets/models/vertical/district.json').read_text())
scene = bpy.context.scene
city = bpy.data.collections['Sampaguita | assembled']
kit = bpy.data.collections['Independent modules']
scene.render.engine = 'CYCLES'
scene.cycles.samples = 7
scene.cycles.max_bounces = 3
scene.cycles.use_denoising = True
scene.render.image_settings.file_format = 'PNG'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.world = bpy.data.worlds.new("Island light")
if not scene.world.use_nodes:
    scene.world.use_nodes = True
sky = scene.world.node_tree.nodes.get('Background')
sky.inputs[0].default_value = (.54,.72,1,1)
sky.inputs[1].default_value = 1.08
bpy.ops.object.light_add(type="SUN", location=(-18,-23,32))
sun = bpy.context.object
sun.data.energy = 4.2
sun.data.angle = .14
sun.data.color = (1,.77,.54)
sun.rotation_euler = (-sun.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add()
camera = scene.camera = bpy.context.object
camera.data.clip_end = 650
plain = bpy.data.materials.new('Unpainted')
plain.diffuse_color = (.39,.43,.48,1)
requested = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else []


def shoot(key, target, offset, width, size=(1550,1000), focal=34):
    if requested and key not in requested:
        return
    camera.location = Vector(target) + Vector(offset)
    camera.rotation_euler = (-Vector(offset)).to_track_quat("-Z","Y").to_euler()
    camera.data.type = 'ORTHO' if width else 'PERSP'
    camera.data.ortho_scale = width or 1
    camera.data.lens = focal
    scene.render.resolution_x,scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.filepath = str(out/(key+'.png'))
    bpy.ops.render.render(write_still=True)


def isolate(groups):
    for obj, item in zip(city.objects,plan['placements']):
        assert obj.data.name == item[0]
        obj.hide_render = item[5] not in groups


scene.view_settings.exposure = 1.0
shoot('04_street',(-.8,81,4.6),(-12.9,-9.6,-2.7),0,(1540,960),23)
scene.view_settings.exposure = 0
isolate(['city','life','main','street','utility','outer'])
shoot('01_neighborhood',(0,77,7.5),(155,-51,170),241,(1920,1152))
shoot('01_detail',(0,73,7),(48,-86,83),68)
scene.view_settings.exposure = -1.1
bpy.context.view_layer.material_override = plain
shoot('08_geometry',(0,66,6),(-70,-36,84),110)
bpy.context.view_layer.material_override = None
scene.view_settings.exposure = 0
isolate(['main','street','utility'])
shoot('02_elevation',(0,76,8.6),(217,0,14),183,(2100,550))
isolate([])
kit.hide_render = False
kit.hide_viewport = False
names = ['Sinag','Liwasan','Mercado','Azotea','Luntian','Palma','Rosal','Habihan','Kanto','Bughaw','Nipa','Luz']
for obj in kit.objects:
    obj.hide_render = obj.name not in names
    if not obj.hide_render:
        i = names.index(obj.name)
        obj.location = ((i%4-1.5)*24,(1-i//4)*35,0)
        obj.rotation_euler.z = -.39
bpy.ops.mesh.primitive_plane_add(size=400)
base = bpy.context.object
base.location.z = -.018
base.data.materials.append(plain)
shoot('03_collection',(0,1,7),(0,-170,121),134,(1640,1120))
