# Blender 5.3 background script. Author in cm, front toward -Y.
from pathlib import Path
from math import sin, cos, pi
import json
import sys
import bpy
from mathutils import Vector as V

base = Path(__file__).resolve().parent
sys.path.insert(0, str(base))
from validate_character import inspect_character

source = base / 'sources/character_01.blend'
model = base.parents[1] / 'assets/models/characters/character_01.glb'
review = base / 'review/character_01'
for directory in (source.parent, model.parent, review):
    directory.mkdir(parents=True, exist_ok=True)

if not bpy.app.background:
    raise RuntimeError('Use background Blender')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
mat = bpy.data.materials.new('streetwear')
mat.use_nodes = True
nodes = mat.node_tree.nodes
bs = nodes.get('Principled BSDF')
bs.inputs['Roughness'].default_value = .84
vc = nodes.new('ShaderNodeVertexColor')
vc.layer_name = 'Color'
mat.node_tree.links.new(vc.outputs[0], bs.inputs['Base Color'])
skin, shadow, hair, ink = 'ED996A','B95940','251F27','15131B'
red, rib, cream, white = 'BB3039','812131','F2DCCA','FFF3E4'
pants, black, bag, steel = '423F49','25232C','262731','ABA29E'
side = 1


def mesh(name, points, faces, color, smooth=False, vary=0):
    data = bpy.data.meshes.new(name)
    data.from_pydata([(side*x*.01,y*.01,z*.01) for x,y,z in points], [], faces)
    if name in ('palm','finger','thumb'):
        for v in data.vertices:
            dx,dy = v.co.x*side-.42,v.co.y+.035
            v.co.x = side*(.42+dx*.85+dy*.53)
            v.co.y = -.035+dy*.85-dx*.53
    if side < 0:
        data.flip_normals()
    data.update()
    ob = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(ob)
    data.materials.append(mat)
    attr = data.color_attributes.new(name='Color', type='BYTE_COLOR', domain='CORNER')
    for i, poly in enumerate(data.polygons):
        poly.use_smooth = smooth
        rgb = bytes.fromhex(color if isinstance(color,str) else color[i])
        gain = 1 + vary * sin(i*73.1)
        for j in poly.loop_indices:
            attr.data[j].color_srgb = [min(1,c*gain/255) for c in rgb]+[1]


def loft(name, rows, color, smooth=False, vary=.04):
    n = len(rows[0])
    last = (len(rows)-1)*n
    faces = [list(reversed(range(n))), list(range(last,last+n))]
    for i in range(last):
        j = i+1 if (i+1)%n else i+1-n
        faces.append((i,j,j+n,i+n))
    mesh(name, sum(rows,[]), faces, color, smooth, vary)


def rings(name, profile, color, n=10, smooth=False, vary=.04, power=1):
    def curve(v):
        return (1 if v>=0 else -1)*abs(v)**power
    rows = []
    for x,y,z,w,d,*twist in profile:
        angles = [2*pi*i/n + (twist or [0])[0] for i in range(n)]
        rows.append([(x+w*curve(sin(a)), y-d*curve(cos(a)), z) for a in angles])
    loft(name, rows, color, smooth, vary)


def tube(name, profile, color, n=8, smooth=False, vary=.04):
    rows = []
    if name in ('finger','lace','zip','buckle','drawcord','sleeve_tape','tip'):
        n = 4
    for i, (x,y,z,w,*d) in enumerate(profile):
        t = V(profile[min(i+1,len(profile)-1)][:3])-V(profile[max(0,i-1)][:3])
        t.normalize()
        u = t.cross(V((0,1,0)) if abs(t.y)<.95 else V((1,0,0))).normalized()
        v = t.cross(u)
        phase = (.27 if i%2 else 0) if name == 'sleeve' else 0
        rows.append([V((x,y,z))+u*(w*cos(2*pi*k/n+phase))+v*((d or [w])[0]*sin(2*pi*k/n+phase)) for k in range(n)])
    loft(name,rows,color,smooth,vary)


def panel(name, pts, color):
    # Outline in counterclockwise order as seen from the exterior.
    mesh(name,pts,[list(range(len(pts)))],color)


def band(name, path, width, color):
    rows = []
    for i,p in enumerate(path):
        t = V(path[min(i+1,len(path)-1)])-V(path[max(i-1,0)])
        u = V((t.z,0,-t.x)).normalized()*width/2
        rows.append([V(p)-u,V(p)+u])
    mesh(name,sum(rows,[]),[(i,i+1,i+3,i+2) for i in range(0,len(rows)*2-2,2)],color)


def head():
    rings('neck',[(0,0,140,6,6),(0,0,148,4.9,5),(0,0,157,5,5)],skin,12,True)
    rings('face',[(0,-5.6,151,3.1,4),(0,-2.7,153,5.8,7.3),
          (0,-.6,156,7.2,9.37),(0,0,160,8,10),(0,.1,163,8.2,9.8),
          (0,.1,166,8.4,10.2),(0,0,170,8,9),(0,0,174,6,6)],skin,16,False,.015,.78)
    rings('nose',[(0,-9.6,157.9,1.15,.65),(0,-10.5,158.7,1.4,1.7),
          (0,-9.45,159.4,.87,1.85),(0,-9.2,162,.57,.65)],'E88B60',6)
    band('lip',[(-2.45,-9.76,155.86),(-.55,-10.1,156.15),(1,-10.05,156.12),(2.38,-9.76,155.97)],.32,'682D2A')
    band('lower_lip',[(-1,-10.03,155.3),(0,-10.07,155.25),(1,-10.03,155.3)],.23,'FFAE85')
    rings('hair_cap',[(0,4,154,4,5),(0,3,159,8.9,8),(0,2,165,10,10),
          (0,1,170,10.6,11.6),(0,1,175,8.4,9),(0,1,177.4,5,6)],hair,12,False,.14)
    # Swept forelock and layered crown
    locks = [
        [(5,-6,173,3),(1,-9,171,4.3,3),(-3,-10.4,168,3,2),(-7.8,-10,162.7,.14)],
        [(4,-5,174,2),(-2,-7.8,173.3,3.8),(-7.5,-7.7,170,3),(-14,-5,167.5,.13)],
        [(3,-2,175,2),(-2,-3,176,2.4),(-10.9,-2,175.8,.12)],
        [(6,-6,170,2),(5,-7,174,2.5),(3,-6,177,1.3),(-.6,-5,179.9,.1)],
        [(5,-6,172,2),(8,-5,169,3.2),(10,-4,165,2),(10.1,-3,160,.1)],
        [(6,-1,172,2),(10,0,170,2.3),(13,2,165,.12)],
        [(-5,-6,169,3),(-9,-4,166,3),(-13.1,-1,162,.12)],
        [(0,-3,175,2),(0,4,176,2.5),(-4,12,173,.1)]]
    for i,p in enumerate(locks):
        tube('quiff',p,['231E25','302931','3A3035','30262B'][i%4],6,vary=.16)


def features():
    rings('ear',[(8,-.4,156,.6,.6),(8.7,-.4,157.5,1.4,1.1),(9,-.4,160,1.45,1.1),(8.7,0,161.5,.8,.7)],skin,8)
    tube('ear_fold',[(8.6,-1.4,157.5,.23),(9.35,-1.45,159,.55),(9,-1.43,160,.35)],shadow,6)
    tube('temple',[(8,-4,169,2),(8,-5,164,1.9),(7.7,-5.1,159.6,.1)],hair,6)
    tube('nape',[(5,6,167,4),(6,6,161,3),(4,6.5,152,.12)],hair,6)
    tube('back_lock',[(2,6,175,2),(5,9,170,3.75),(9,8,166,.14)],'29232C',6)
    tube('crown',[(3,4,175,3),(8,6,171,3),(12,7,167,.1)],'302931',6)
    def point(x,z,offset=0):
        return (x,-10.11+.033*x*x-offset,z)
    def detail(name,coords,col,off):
        panel(name,[point(x,z,off) for x,z in coords],col)
    detail('eye',[(1.35,161.2),(2.8,160.55),(4.5,160.65),(6.1,161.65),(5,162.25),(3.45,162.5),(2.15,162.1)],white,0)
    for name,x,z,r,c,off in [('iris',3.47,161.57,1.04,'542B20',.14),('pupil',3.47,161.7,.73,ink,.19),('glint',3.12,162,.24,white,.25)]:
        detail(name,[(x+r*cos(i*pi/5),z+r*sin(i*pi/5)) for i in range(10)],c,off)
    detail('lid',[(1.25,161.14),(2.3,162),(3.8,162.35),(5,162.14),(6.3,161.47),(5.25,162.6),(3.65,162.88),(2.1,162.28)],ink,.32)
    detail('brow',[(1.35,163.2),(4.95,164.02),(6.55,163.85),(5.32,164.98),(4.2,165.13),(1.06,164.28)],hair,.28)


def body():
    rings('hoodie',[(0,0,93,16,10),(0,0,97,16,10.3),(0,0,102,15,10),
          (0,0,113,14,10.4),(0,0,129,17,11),(0,0,140,16,9.5),(0,0,144,8,7)],cream,16)
    rings('waistband',[(0,0,92.4,16.9,11.5),(0,0,97,16.8,11.6)],'D9C1B4',16)
    rings('seat',[(0,0,84,12,7),(0,0,89,15.7,9.4),(0,0,96,15.5,9.3)],pants,12)
    rings('hood',[(0,12,135,2,2),(0,10,139,10,6),(0,7,144,14,8.6),(0,6,149,11,6),(0,5,151,9,4)],cream,10)
    panel('neckline',[(-6,-8,144),(0,-10.5,139),(6,-8,144),(0,-6,148)],skin)
    tube('zip_pull',[(6,-11,98,.5),(6,-11,101,.6)],steel,5)


def jacket():
    # Lapel to centre back, then return along the lining.
    rows = []
    for z,w,d,gap in [(97,16.7,11,6),(101,17,11.4,6),(103,19,12,6.2),
                      (110,17,11.8,5.6),(119,16.7,12,5.3),(130,19,12.5,5),
                      (138,20,11,5.2),(142,17,9,5),(144,10,8,5)]:
        row = []
        for inset, indices in [(0,range(9)),(.85,reversed(range(9)))]:
            for i in indices:
                a = gap/w+(pi-gap/w)*i/8
                row.append(((w-inset)*sin(a),-(d-inset)*cos(a),z))
        rows.append(row)
    loft('jacket',rows[1:],red,vary=.075)
    loft('knit_hem',rows[:2],rib)
    tube('zip',[(6,-10.65,97,.31),(6,-11.4,103,.31),(5.25,-11.6,118,.31),
                (5,-12.1,130,.31),(5,-10,138,.31)],rib,5)
    tube('collar',[(0,-10.55,138.7,1),(6,-8.6,143,3,2.4),(11,-3,146,3.8,3.2),
                   (10,4,147,4.2,4),(6,8,146,3.9)],cream,8)
    tube('drawcord',[(7,-10,144,.62),(7,-12.45,138,.57),(7.6,-13,129,.48)],white,6)
    tube('tip',[(7.6,-13,129,.38),(7.65,-13,127.4,.29)],steel,5)
    tube('sleeve',[(14,0,137,5),(18,0,135,8.1),(21,0,131,8),(24,0,125,7.4),
        (27,0,119,6.9),(28,0,116,7.35),(30,-.35,114,7),(31,-.6,111,7.75),
        (32.5,-1,108,7.1),(34.5,-1.4,105,7.2),(36.5,-2,101.5,5.3)],red,10,vary=.11)
    tube('cuff',[(36,-2,103,5.25),(37,-2,101,5.45),(38.3,-2.5,98,4.4)],rib,10)
    tube('sleeve_tape',[(23,-2.5,140,.8,1.8),(27.7,-2.6,133.5,.72,1.8),(32,-2.65,124,.66,1.6)],cream,6)
    tube('wrist',[(37,-2,101,3.5),(39,-2.7,96,3.15),(41,-3,92,2.9),(42,-3.3,90,3.3)],skin,10,True)
    tube('wristband',[(39.8,-3,94.4,3.72),(41,-3,91.5,3.65)],black,10)
    tube('palm',[(41,-3,92,2.8,2.9),(42,-3,89.5,2.8,3.9),(43,-3.5,85.7,2.2,4)],skin,8)
    for i,length in enumerate([4.6,5.4,4.85,3.8]):
        y = -6.35+i*1.9
        tube('finger',[(43,y,86.5,1),(43.5,y,84,.94),(42.9,y,86-length,.78),(42.3,y,85.65-length,.52)],skin,6,True)
    tube('thumb',[(41,-5.3,89,1.62),(40,-7.4,87,1.34),(39.8,-8.1,84.4,.88)],skin,7,True)


def leg():
    rings('trouser',[(14,0,27,4.7,5),(14,0,31,5,5.5),(14,0,33,7,7),
        (14.3,0,36,6,6,.19),(14,0,39,8.6,8.3),(13,1,44,7.6,7,.28),
        (12,0,50,6.9,7),(12,-.6,54,7.7,8,.16),(11.6,-.8,57,7.4,7.8),
        (11,-.4,61,7.7,8.4),(10,0,70,8.3,9),(9.2,0,81,8.7,9.3),
        (8,0,89,8,9.55),(6.8,0,93,6.4,6.8)],pants,10,vary=.085)
    rings('ankle_rib',[(14,0,20,4.45,5),(14,0,29,5.2,5.6)],black)
    rings('ankle',[(14,0,13,3.8,4.1),(14,0,24,3.8,4.4)],skin,8,True)
    rings('cargo',[(18,0,60,2,5.6),(18,0,62,3,7),(17.4,0,78,2.5,7.5)],'393741',8,power=.42)
    rings('flap',[(18,-.1,72,2.85,6.55),(18,0,73,3,7.6),(17.7,0,78,2.8,7.8)],'534D55',8,power=.42)
    tube('snap',[(20.8,0,73.9,.55),(21.2,0,73.9,.55)],steel,6)
    # Asymmetric shoe profile, broad toe and narrow heel
    def shoe(name, levels, col):
        rows = []
        for z,w,front,back in levels:
            rows.append([(14+w*x-.11*y,y,z) for x,y in
                [(0,-front),(.68,-front*.97),(1,-front*.68),(.96,-front*.25),
                 (.81,back*.78),(.61,back),(-.61,back),(-.82,back*.78),
                 (-.91,-front*.25),(-1,-front*.68),(-.68,-front*.97)]])
        loft(name,rows,col)
    shoe('tread',[(0,6,18,8),(1.5,6.75,20,8.6)],black)
    shoe('sole',[(1.45,6.8,20,8.7),(4.7,7,20.5,9),(5.5,6.7,20,8.5)],cream)
    shoe('upper',[(5.4,6.6,19.8,8.3),(8.8,6.5,19,8),(10.2,6.1,14.5,8),(15,5.6,6.6,7.6)],black)
    shoe('toe',[(5.45,6.8,20,8.4),(8.6,6.65,19.4,8.2),(9.55,6.3,16.9,8)],white)
    tube('tongue',[(15.5,-15,9,4,1),(15,-9,13.4,3.95,1.6),(14.7,-5.8,19,3.5,1.4)],cream,8)
    for i in range(3):
        tube('lace',[(10.95,-14+i*2.25,10.7+i*1.7,.63),(15,-15+i*2.25,11.2+i*1.7,.67),
                     (19.5,-14+i*2.25,10.7+i*1.7,.63)],white,5)
    panel('label',[(13,-9.6,15.9),(16.4,-9.6,15.9),(16.4,-8.35,18),(13,-8.35,18)],red)
    panel('heel',[(16.8,8.65,8),(9.3,8.65,8),(9.7,7.9,14),(16.4,7.9,14)],cream)
    panel('heel_mark',[(14.6,8.43,11),(11.6,8.43,11),(11.6,8.17,13),(14.6,8.17,13)],red)
    for k,col in [(0,cream),(.24,red)]:
        panel('shoe_flash',[(20.9+k,-10,7+k*4),(19.6+k,5,6+k*5),(19.3+k,7,14-k*4),
                           (20+k,0,11-k*3),(20.6+k,-6,13-k*5)],col)


def sling():
    tube('back_strap',[(-18,5,104,3,1),(-11,11,112,3.65,1.2),(0,12.9,124,3.65,1),(9,11,136,3.65,1),(13,9,142,3.5,1.3)],bag,6)
    tube('shoulder_strap',[(13,10,141,3.5,1.3),(14,0,145,3.6,1.5),(13,-9,142,3.55,1.4),
          (10,-14.8,136,3.6,1.7),(4,-15,127,3.6,1.6),(-7,-15,114,4.2,1.6)],bag,8)
    tube('pouch',[(-18,6,104,3,2),(-19,-2,104,5,4),(-15,-11,106,6.5,4.8),
          (-10,-15,110,6.4,4),(-6,-15,115,5,3),(-3,-15,119,4,2)],'20212B',10)
    tube('seam',[(-19,-10,109,.28),(-13,-16,114,.28),(-8,-17.6,118,.28)],black,5)
    corners = [(3.7,-16.35,132,.45),(10,-16.35,127.6,.45),(13.4,-16.35,132.4,.45),(7,-16.35,136.8,.45)]
    tube('buckle_insert',[(6.55,-15.25,129.7,3.9,1.2),(10.2,-15.25,135,3.9,1.2)],black,8)
    for i in range(4):
        tube('buckle',[corners[i-1],corners[i]],steel,5)


head()
body()
sling()
for side in [1,-1]:
    features()
    jacket()
    leg()
# Apply the half turn to vertex data so GLB forward is -Z at identity.
for part in bpy.context.scene.objects:
    for v in part.data.vertices:
        v.co.x *= -1
        v.co.y *= -1
    part.data.update()
bpy.ops.wm.save_as_mainfile(filepath=str(source))
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = bpy.context.scene.objects['face']
bpy.ops.object.join()
obj = bpy.context.object
obj.name = 'character_01'
print('Source triangles',sum(len(p.vertices)-2 for p in obj.data.polygons))
bpy.ops.export_scene.gltf(filepath=str(model),export_format='GLB',export_yup=True)
flat_count = sum(not p.use_smooth for p in obj.data.polygons)
smooth_count = len(obj.data.polygons) - flat_count
report = inspect_character(model)
report['file'] = model.relative_to(base.parents[1]).as_posix()
report['source_flat_faces'] = flat_count
report['source_smooth_faces'] = smooth_count
report['blender'] = bpy.app.version_string
print(report)
(review/'validation.json').write_text(json.dumps(report,indent=2))
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 12
scene.cycles.max_bounces = 1
scene.cycles.use_denoising = True
scene.render.resolution_x = 768
scene.render.resolution_y = 1080
scene.render.resolution_percentage = 100
scene.view_settings.view_transform = 'Standard'
world = bpy.data.worlds.new('studio')
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get('Background')
bg.inputs[0].default_value = (.56,.56,.61,1)
bg.inputs[1].default_value = .83
ray = world.node_tree.nodes.new('ShaderNodeLightPath')
mix = world.node_tree.nodes.new('ShaderNodeMixRGB')
mix.inputs[1].default_value = (.56,.56,.61,1)
mix.inputs[2].default_value = (.071,.089,.125,1)
world.node_tree.links.new(ray.outputs[0],mix.inputs[0])
world.node_tree.links.new(mix.outputs[0],bg.inputs[0])
for loc,power in [((-2,-3,4),185),((1,2,3),120)]:
    bpy.ops.object.light_add(type='AREA',location=loc)
    light = bpy.context.object
    light.data.energy = power
    light.data.size = 2.5
    light.rotation_euler = (V((0,0,1))-light.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add()
cam = bpy.context.object
scene.camera = cam
cam.data.type = 'ORTHO'
cam.data.ortho_scale = 1.99
for name,a in [('front',0),('three_quarter',-.78),('side',-pi/2),('back',pi)]:
    cam.location = (-4*sin(a),4*cos(a),1.03)
    cam.rotation_euler = (V((0,0,.895))-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath = str(review/(name+'.png'))
    bpy.ops.render.render(write_still=True)



