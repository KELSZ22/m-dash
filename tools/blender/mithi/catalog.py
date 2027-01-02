"""An optional orthographic index for the individual collection assets.
Run against the saved file. Changes only the disposable background session.
"""
from math import radians, sin, cos
from pathlib import Path
import sys
import bpy
from mathutils import Vector

assert bpy.app.background
scene=bpy.context.scene
for obj in bpy.context.view_layer.objects:
    if obj.type not in {'CAMERA','LIGHT'}:
        obj.hide_render=True
scene.render.use_compositing=False
scene.world.mist_settings.start=400
scene.render.resolution_x=3200
scene.render.resolution_y=2000
scene.cycles.samples=4
scene.cycles.max_bounces=2
scene.render.filepath=str(Path(__file__).resolve().parents[3]/'docs/tondo/mithi/house_index.png')
camera=scene.camera
angle=radians(61)
camera.rotation_euler=(angle,0,0)
camera.location=(0,-210*sin(angle),210*cos(angle)+3.12)
camera.data.type='ORTHO'
camera.data.ortho_scale=127.2
ground=bpy.data.objects['Elevation ground']
ground.hide_render=False
ground.scale=(8,8,1)
ground.data.materials[0]=bpy.data.materials['Enamel | white']
labels=bpy.data.materials['Enamel | marine']
assets=sorted([c for c in bpy.data.collections if c.asset_data],key=lambda c:c.name)
for i,c in enumerate(assets):
    x=(i%8-3.5)*15.9
    y=(1.5-i//8)*19.5/sin(radians(29))
    obj=bpy.data.objects.new('Plate '+c.name,None)
    scene.collection.objects.link(obj)
    obj.instance_type='COLLECTION'
    obj.instance_collection=c
    obj.rotation_euler[2]=radians(-28)
    obj.location=Vector((x,y,0))-obj.rotation_euler.to_matrix() @ Vector((0,3.5,0))
    text=bpy.data.curves.new(c.name,'FONT')
    text.body=c.name.upper()
    text.space_character=1.13
    text.align_x=text.align_y='CENTER'
    text.size=1.24
    text.materials.append(labels)
    caption=bpy.data.objects.new('Name • '+c.name,text)
    scene.collection.objects.link(caption)
    caption.location=(x,y-8.16,.034)
    caption.scale[1]=1/cos(angle)
if 'draft' in sys.argv:
    scene.render.resolution_percentage=40
    scene.cycles.samples=2
    scene.render.filepath='/tmp/mithi/index.png'
bpy.ops.render.render(write_still=True)
