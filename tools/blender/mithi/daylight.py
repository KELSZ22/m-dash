"""Daylight, aerial perspective and the eight review cameras."""
from workshop import *

scene.render.engine='CYCLES'
scene.cycles.samples=12
scene.cycles.max_bounces=3
scene.cycles.diffuse_bounces=2
scene.cycles.glossy_bounces=2
scene.cycles.sample_clamp_indirect=2
scene.cycles.use_denoising=True
scene.render.image_settings.file_format='PNG'
scene.render.image_settings.color_mode='RGB'
scene.render.image_settings.compression=22
scene.view_settings.look='AgX - Medium High Contrast'
scene.world=bpy.data.worlds.new('Habagat • sea air')
tree=scene.world.node_tree
bg=tree.nodes.get('Background')
def node(typ,x,y):
    n=tree.nodes.new('ShaderNode'+typ)
    n.location=x,y
    return n

link=tree.links.new
rays=node('TexCoord',-1460,50)
sep=node('SeparateXYZ',-1220,250)
link(rays.outputs['Normal'],sep.inputs[0])
grad=node('MapRange',-1050,280)
grad.inputs[1].default_value=-.393
grad.inputs[2].default_value=0
link(sep.outputs[2],grad.inputs[0])
blue=node('MixRGB',-805,300)
blue.inputs[1].default_value=(.045,.29,.75,1)
blue.inputs[2].default_value=(.67,1.279,1.93,1)
link(grad.outputs[0],blue.inputs[0])
noise=node('TexNoise',-1010,-130)
noise.inputs['Scale'].default_value=5.6
noise.inputs['Detail'].default_value=5
link(rays.outputs['Normal'],noise.inputs[0])
cloud=node('MapRange',-735,-140)
cloud.inputs[1].default_value=.537
cloud.inputs[2].default_value=.614
link(noise.outputs[0],cloud.inputs[0])
sky=node('MixRGB',-525,260)
link(cloud.outputs[0],sky.inputs[0])
link(blue.outputs[0],sky.inputs[1])
sky.inputs[2].default_value=(2.3,2.27,2.14,1)
light=node('LightPath',-531,-102)
mix=node('MixRGB',-275,250)
link(light.outputs[0],mix.inputs[0])
mix.inputs[1].default_value=(.36,.535,.86,1)
link(sky.outputs[0],mix.inputs[2])
link(mix.outputs[0],bg.inputs[0])
bg.inputs[1].default_value=.825
sun=bpy.data.lights.new('Amihan • sun','SUN')
sun.energy=5.3
sun.color=(1,.799,.552)
sun.angle=.068
ob=put(10,sun,28,-36,49)
ob.rotation_euler=(-ob.location).to_track_quat('-Z','Y').to_euler()

# The Mist pass mixes distant streets towards a light blue horizon.
scene.view_layers[0].use_pass_mist=True
mist=scene.world.mist_settings
mist.falloff='LINEAR'
mist.start=8
mist.depth=140
comp=scene.compositing_node_group=bpy.data.node_groups.new('Tropical air','CompositorNodeTree')
comp.interface.new_socket(name='Image',in_out='OUTPUT',socket_type='NodeSocketColor')
read=comp.nodes.new('CompositorNodeRLayers')
read.location=(-520,0)
out=comp.nodes.new('NodeGroupOutput')
out.location=(300,0)
fog=comp.nodes.new('ShaderNodeMix')
fog.data_type='RGBA'
fog.inputs[7].default_value=(.69,.945,1.28,1)
factor=comp.nodes.new('ShaderNodeMath')
factor.location=(-243,-208)
factor.operation='MULTIPLY'
factor.inputs[1].default_value=.36
comp.links.new(read.outputs['Mist'],factor.inputs[0])
comp.links.new(factor.outputs[0],fog.inputs[0])
comp.links.new(read.outputs['Image'],fog.inputs[6])
comp.links.new(fog.outputs[2],out.inputs[0])

def camera(key,eye,target,lens,width=0,clip=.08,start=8,depth=140):
    data=bpy.data.cameras.new(key)
    cam=put(11,data,*eye)
    cam.rotation_euler=(Vector(target)-Vector(eye)).to_track_quat('-Z','Y').to_euler()
    data.lens=lens
    data.clip_start=clip
    data.clip_end=420
    if width:
        data.type='ORTHO'
        data.ortho_scale=width
    cam['mist_start']=start
    cam['mist_depth']=depth
    return cam

camera('01_birdseye',(-18,-34,64),(-1,6,3),34,start=61,depth=120)
camera('02_isometric',(52,-52,55),(-1,3,4),48,41,start=77,depth=114)
camera('03_street',(8.35,-6.2,1.68),(-4.8,-2.5,2.66),24)
camera('04_rooftops',(-4.14,-13.43,9.62),(-16.62,-2.9,6.05),27)
camera('05_detail',(2.44,-6.46,2.42),(-.57,0,2.39),24)
camera('06_front',(-5.36,-22,5.61),(-5.36,0,5.61),40,25.2,.1,40,120)
camera('07_side',(24,8.84,4.72),(0,8.84,4.72),40,23.75,.1,40,120)
scene.camera=camera('08_portrait',(7.17,-14.42,12.31),(-.53,5.5,4.91),33)
scene.render.resolution_x=1440
scene.render.resolution_y=2560
scene.render.resolution_percentage=100

def finalize():
    def walk(layer):
        for sub in layer.children:
            if sub.collection in exclude: sub.exclude=True
            else: walk(sub)
    walk(bpy.context.view_layer.layer_collection)
    for screen in bpy.data.screens:
        for area in screen.areas:
            if area.type=='VIEW_3D':
                space=area.spaces.active
                space.clip_end=550
                space.shading.color_type='MATERIAL'
                space.overlay.show_overlays=False
                space.region_3d.view_distance=34
                space.region_3d.view_location=(0,3,4)
                space.region_3d.view_rotation=bpy.data.objects['01_birdseye'].rotation_euler.to_quaternion()
    bpy.context.view_layer.update()
    print('Mithi',len(bpy.data.objects),'objects',len(bpy.data.meshes),'meshes',flush=True)
    bpy.ops.wm.save_as_mainfile(filepath=str(source),compress=True)
