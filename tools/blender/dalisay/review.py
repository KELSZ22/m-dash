"""Cycles evidence from the actual linked meshes, at street and roof scale."""
import bpy
from mathutils import Vector
from studio import block,kit,preview,proxies,Mesh,pose

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 4
scene.cycles.max_bounces = 2
scene.cycles.use_denoising = True
scene.render.image_settings.file_format = 'PNG'
scene.view_settings.look = 'AgX - Medium High Contrast'
scene.world = bpy.data.worlds.new('Humid sky')
sky = scene.world.node_tree.nodes.get('Background')
sky.inputs[0].default_value = (.41,.59,1,1)
sky.inputs[1].default_value = .8
bpy.ops.object.light_add(type='SUN',location=(30,-27,40))
sun = bpy.context.object
sun.data.energy = 5.4
sun.data.color = (1,.76,.51)
sun.data.angle = .065
sun.rotation_euler = (-sun.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add()
camera = scene.camera = bpy.context.object
camera.data.clip_end = 650
stand = bpy.data.collections.new('Review')
scene.collection.children.link(stand)
ground = Mesh()
ground.box(0,0,-.16,150,150,.3,'cement')
floor = ground.finish('Backdrop',stand)
plain = bpy.data.materials.new('Clay')
plain.diffuse_color = (.38,.43,.51,1)
floor.data.materials[0] = plain
kit.hide_render = proxies.hide_render = True


def shoot(key,target,offset,width,res,lens=37,samples=4):
    camera.location = Vector(target)+Vector(offset)
    camera.rotation_euler = (-Vector(offset)).to_track_quat('-Z','Y').to_euler()
    camera.data.type = 'ORTHO' if width else 'PERSP'
    camera.data.ortho_scale = width or 1
    camera.data.lens = lens
    scene.cycles.samples = samples
    scene.render.resolution_x,scene.render.resolution_y = res
    scene.render.filepath = str(preview/(key+'.png'))
    bpy.ops.render.render(write_still=True)


def plate(key,names,cols,step,depth,tilt,span,res,angle=-24,samples=4):
    block.hide_render = True
    stand.hide_render = False
    floor.hide_render = False
    rows = (len(names)+cols-1)//cols
    for i,name in enumerate(names):
        obj = kit.objects[name].copy()
        stand.objects.link(obj)
        x = (i%cols-(cols-1)*.5)*step
        y = ((rows-1)*.5-i//cols)*depth
        obj.matrix_world = pose(x,y,-min(p[2] for p in obj.bound_box),angle)
    shoot(key,(0,0,step*.27),(0,-50,tilt),span,res,samples=samples)
    for ob in list(stand.objects):
        if ob!=floor:
            bpy.data.objects.remove(ob,do_unlink=True)
    stand.hide_render = True
    block.hide_render = False

def swatches():
    names = ['coral','cement','plaster','slab','tin','red','rust','steel','glass','teak','tile','leaf']
    for i,name in enumerate(names):
        m = Mesh()
        for j in range(3):
            m.box(0,0,.34+j*.042,2.65-.06*j,2.65-.06*j,.042,name,.15)
        if name in ('tin','red'):
            for j in range(11):
                m.box((j-5)*.22,0,.48,.064,2.43,.097,name)
        m.box(0,-1.63,.18,2.62,.14,.36,'ink')
        m.label(name.upper(),0,-1.72,.21,2.36,.36,'white')
        ob = m.finish('Sample_'+name,stand)
        ob.location = ((i%4-1.5)*3.1,(1-i//4)*3.96,0)
    block.hide_render = True
    stand.hide_render = False
    shoot('04_finishes',(0,-.22,.2),(0,-19,20),13.4,(1360,982))
    for ob in list(stand.objects):
        if ob!=floor:
            bpy.data.objects.remove(ob,do_unlink=True)
    stand.hide_render = True
    block.hide_render = False
