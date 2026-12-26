# Blender 5.3 background script. Author in cm, front toward -Y.
from pathlib import Path
from math import sin, cos, pi
import json
import sys
import bpy
from mathutils import Vector as V

base = Path(__file__).resolve().parent
sys.path.insert(0, str(base))
sys.dont_write_bytecode = True
from validate_character import inspect_character

draft = '--draft' in sys.argv
source = base / 'sources/character_01_refined.blend'
model = base.parents[1] / 'assets/models/characters/character_01_refined.glb'
review = base / 'review/character_01_refined'
original = model.with_name('character_01.glb')
if draft:
    review = review / 'draft'
    source = review / source.name
    model = review / model.name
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


def mesh(name, points, faces, color):
    data = bpy.data.meshes.new(name)
    data.from_pydata([(side*x*.01,y*.01,z*.01) for x,y,z in points], [], faces)
    if name in ('palm','finger','thumb'):
        for v in data.vertices:
            dx,dy = v.co.x*side-.42,v.co.y+.035
            angle = .558 * min(1,max(0,(.934-v.co.z)/.04))
            v.co.x = side*(.42+dx*cos(angle)+dy*sin(angle))
            v.co.y = -.035+dy*cos(angle)-dx*sin(angle)
    if side < 0:
        data.flip_normals()
    data.update()
    ob = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(ob)
    data.materials.append(mat)
    attr = data.color_attributes.new(name='Color', type='BYTE_COLOR', domain='CORNER')
    hard = {'quiff','crown','temple','nape','hair_cap','back_lock','lid','brow',
            'label','heel','heel_mark','shoe_flash','neckline'}
    smooth = name not in hard
    if smooth:
        data.set_sharp_from_angle(angle=1.04 if name not in ('jacket','sleeve','trouser') else .72)
    for i, poly in enumerate(data.polygons):
        poly.use_smooth = smooth
        rgb = bytes.fromhex(color if isinstance(color,str) else color[i])
        for j in poly.loop_indices:
            attr.data[j].color_srgb = [c/255 for c in rgb]+[1]


def loft(name, rows, color):
    n = len(rows[0])
    last = (len(rows)-1)*n
    faces = [list(reversed(range(n))), list(range(last,last+n))]
    for i in range(last):
        j = i+1 if (i+1)%n else i+1-n
        faces.append((i,j,j+n,i+n))
    if name == 'trouser':
        for i,tilt in [(2,.85),(3,-.73),(4,-1.62),(5,-1.2),(7,.93),(8,1.14)]:
            rows[i] = [(x,y,z+tilt*cos(2*pi*j/n+.7)) for j,(x,y,z) in enumerate(rows[i])]
    if name == 'sleeve':
        color = [cream if 2 <= i//n <= 4 and i%n == n-1 else red
                 for i in range(-2,last)]
    mesh(name, sum(rows,[]), faces, color)


def rings(name, profile, color, n=10, power=1):
    def curve(v):
        return (1 if v>=0 else -1)*abs(v)**power
    rows = []
    for x,y,z,w,d,*twist in profile:
        angles = [2*pi*i/n + (twist or [0])[0] for i in range(n)]
        rows.append([(x+w*curve(sin(a)), y-d*curve(cos(a)), z) for a in angles])
    loft(name, rows, color)


def tube(name, profile, color, n=8):
    rows = []
    if name in ('zip','drawcord','tip'):
        n = 7
    for i, (x,y,z,w,*d) in enumerate(profile):
        t = V(profile[min(i+1,len(profile)-1)][:3])-V(profile[max(0,i-1)][:3])
        t.normalize()
        u = t.cross(V((0,1,0)) if abs(t.y)<.95 else V((1,0,0))).normalized()
        if name == 'collar':
            # Transport the local axis through both bends without flipping rings.
            if i:
                u = (previous - t*previous.dot(t)).normalized()
            previous = u
        v = t.cross(u)
        rows.append([V((x,y,z))+u*(w*cos(2*pi*k/n))+v*((d or [w])[0]*sin(2*pi*k/n)) for k in range(n)])
    if name == 'sleeve':
        for i, bias in [(5,-.6),(6,-1.25),(7,-1.3),(8,-.9),(10,1.1),(11,1.16),(12,.84)]:
            for j,p in enumerate(rows[i]):
                p.z += bias*sin(2*pi*j/n+.7)
    loft(name,rows,color)


def panel(name, pts, color):
    # Outline in counterclockwise order as seen from the exterior.
    mesh(name,pts,[list(range(len(pts)))],color)


def surface(x,z,offset):
    # Project details onto the actual cheek or forehead triangles.
    hit,p,_,_ = bpy.data.objects['face'].ray_cast((x*.01,-.25,z*.01),(0,1,0))
    if not hit:
        raise ValueError((x,z))
    return (x,p.y*100-offset,z)


def contour(name, path, col, offset):
    path = [tuple((a[k]+b[k])/2 if j else a[k] for k in range(3))
            for a,b in zip(path,path[1:]) for j in range(2)] + [path[-1]]
    points = [surface(x,z+sign*h,offset) for x,z,h in path for sign in (-1,1)]
    mesh(name,points,[(i,i+2,i+3,i+1) for i in range(0,len(points)-2,2)],col)


def head():
    rings('neck',[(0,-4.6,138.8,2.4,5.4),(0,-3,141.8,5.85,6.12),
          (0,-.84,144.5,5.47,5.87),(0,-.23,146.1,5.12,5.3),
          (0,0,148,4.9,5),(0,0,157,5,5)],skin,20)
    rings('face',[(0,-5.2,151,2.2,3.75),(0,-4.8,151.55,3.65,4.8),
          (0,-2.7,153.3,5.55,7.3),(0,-1,155.2,6.65,9.22),
          (0,-.35,156,6.98,9.59),(0,-.2,157.3,7.49,9.53),
          (0,0,159.65,8.12,10.04),(0,.08,161.45,8.22,9.79),
          (0,.1,162.8,8.2,9.86),(0,.1,164,8.38,10.16),
          (0,.1,166,8.4,10.2),(0,0,170,8,9),(0,0,174,6,6)],skin,32,power=.79)
    bpy.context.view_layer.update()
    rings('nose',[(0,-9.45,157.84,.58,.64),(0,-9.63,158.27,1.36,1.69),
          (0,-9.91,158.72,1.18,1.86),(0,-9.7,159.12,.96,1.71),
          (0,-9.31,161.3,.77,.94),(0,-9.25,162.8,1,.55)],'E99265',12)
    contour('mouth',[(-2.42,155.65,.02),(-1.58,155.86,.13),(-.46,155.94,.14),
            (0,155.89,.12),(.5,155.94,.13),(1.65,155.9,.11),(2.48,155.85,.025)],'6B3025',.053)
    contour('lip_light',[(-1.38,155.43,.012),(-.44,155.36,.105),(.49,155.36,.105),
            (1.38,155.43,.01)],'FFB08C',.05)
    rings('hair_cap',[(0,4,153.5,4.5,5.4),(0,3,159,9,8.1),(0,2,165,10,10),
          (0,1,170,10.6,11.6),(0,1,175,8.4,9),(0,1,177.4,5,6)],hair,12)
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
        tube('quiff',p,['231E25','302931','3A3035','30262B'][i%4],6)


def features():
    rings('ear',[(8,-.4,156,.6,.6),(8.7,-.4,157.5,1.4,1.1),(9,-.4,160,1.45,1.1),(8.7,0,161.5,.8,.7)],skin,8)
    tube('ear_fold',[(8.6,-1.4,157.5,.23),(9.35,-1.45,159,.55),(9,-1.43,160,.35)],shadow,6)
    tube('temple',[(8,-4,169,2),(8,-5,164,1.9),(7.7,-5.1,159.6,.1)],hair,6)
    tube('nape',[(5,6,167,4),(6,6,161,3),(3.4,5.2,152,.12)],hair,6)
    tube('back_lock',[(2,6,175,2),(5,9,170,3.75),(9,8,166,.14)],'29232C',6)
    tube('crown',[(3,4,175,3),(8,6,171,3),(12,7,167,.1)],'302931',6)
    # Small inset shadows under the nose
    contour('nostril',[(.45,158.31,.01),(.83,158.37,.1),(1.12,158.46,.012)],'9D4D36',1.24)
    contour('eye',[(1.32,161.14,.03),(1.93,161.42,.56),(2.65,161.57,.92),
        (3.44,161.63,1.09),(4.23,161.64,1.04),(4.96,161.72,.81),
        (5.56,161.76,.53),(6.23,161.68,.025)],'FFF6E8',.12)
    def disc(name,x,z,r,col,off):
        pts = [surface(x,z,off)] + [surface(x+r*cos(i*pi/10),z+r*sin(i*pi/10),off)
                                     for i in range(20)]
        mesh(name,pts,[(0,1+i,1+(i+1)%20) for i in range(20)],col)
    # Three contiguous concentric loops share edges and cannot clip one another.
    circles = [(1.09,161.68),(.924,161.665),(.671,161.82)]
    points = [surface(3.55+r*cos(i*pi/12),z+r*sin(i*pi/12),.248)
              for r,z in circles for i in range(24)]
    points.append(surface(3.55,161.82,.26))
    faces = [(i,i+1 if i%24!=23 else i-23,i+25 if i%24!=23 else i+1,i+24)
             for i in range(48)] + [(72,48+i,48+(i+1)%24) for i in range(24)]
    mesh('iris',points,faces,['361E21']*24+['78432A']*24+['20161A']*24)
    disc('glint',3.55-side*.38,162.1,.203,'FFFEFA',.32)
    contour('lid',[(1.21,161.11,.025),(1.9,161.98,.15),(2.65,162.52,.2),
        (3.5,162.79,.23),(4.33,162.73,.24),(5.24,162.46,.22),
        (5.89,162.07,.15),(6.48,161.58,.01)],ink,.32)
    contour('lower_lid',[(3.9,160.55,.014),(4.92,160.83,.07),
        (5.65,161.18,.09),(6.21,161.66,.01)],'924633',.17)
    contour('brow',[(1.14,163.84,.37),(1.44,163.82,.57),(3.25,164.22,.61),
        (4.85,164.56,.53),(5.37,164.48,.42),(6.62,163.87,.042)],hair,.24)


def body():
    rings('hoodie',[(0,0,93,16,10),(0,0,97,16,10.3),(0,0,102,15,10),
          (0,0,113,14,10.4),(0,0,129,17,11),(0,0,140,16,8.75),(0,0,144,8,5)],cream,16)
    rings('waistband',[(0,0,92.4,16.9,11.5),(0,0,97,16.8,11.6)],'D9C1B4',16)
    rings('seat',[(0,0,84,12,7),(0,0,89,15.7,9.4),(0,0,96,15.5,9.3)],pants,12)
    rings('hood',[(0,12,134,1.7,2),(0,10,138,10,6),(0,7,143,14,9.3),
           (0,6.4,147,12.7,8.15),(0,6,149.6,11.5,6.45),(0,5,151,9,4)],cream,14)
    tube('zip_pull',[(6,-11,98,.5),(6,-11,101,.6)],steel,8)


def jacket():
    # Lapel to centre back, then return along the lining.
    rows = []
    for z,w,d,gap in [(97,16.7,11,6),(101,17,11.4,6),(102,18,11.9,6.15),(103.6,18.65,12.3,6.25),(106,18,12,6.1),
                      (110,17,11.8,5.6),(119,16.7,12,5.3),(130,19,12.5,5),
                      (138,20,11,5.2),(142,17,9,5),(144,10,8,5)]:
        row = []
        for inset, indices in [(0,range(13)),(.85,reversed(range(13)))]:
            for i in indices:
                a = gap/w+(pi-gap/w)*i/12
                fold = sin(a*2)*1.2 if z in (103.6,106,110) else 0
                row.append(((w-inset)*sin(a),-(d-inset)*cos(a),z+fold))
        rows.append(row)
    loft('jacket',rows[1:],red)
    loft('knit_hem',rows[:2],rib)
    tube('zip',[(6,-10.65,97,.31),(6,-11.4,103,.31),(5.25,-11.6,118,.31),
                (5,-12.1,130,.31),(5,-10,138,.31)],rib,5)
    if side == 1:
        half = [(1.6,-10.42,139.56,1.65),(5.7,-8.5,142.8,2.86),
                (9.55,-4,145.5,3.56),(10.1,.7,146.55,3.91),
                (9.3,4,147,4.2),(6,8,146,3.9)]
        collar = [(-x,y,z,r) for x,y,z,r in reversed(half)]
        tube('collar',collar+[(0,-10.7,138.87,1.28)]+half,cream,12)
    tube('drawcord',[(7,-10,144,.62),(7,-12.45,138,.57),(7.6,-13,129,.48)],white,6)
    tube('tip',[(7.6,-13,129,.38),(7.65,-13,127.4,.29)],steel,5)
    # Bias the folds to the inside of the elbow, leaving the upper arm clean.
    tube('sleeve',[(13,0,136,5.4),(16,0,135.9,7.3),(18.3,0,134.2,8.15),
        (21,0,130.5,8.05),(24,0,124.7,7.34),(26,0,120,6.65),
        (27.5,-.15,117.7,7.15),(28.5,-.25,116,7.3),(29,-.35,114.8,6.57),
        (30.4,-.5,113.3,7.16),(31,-.72,111.5,7.66),(31.6,-.86,110.2,7.13),
        (32.2,-1,109.2,6.68),(33.6,-1.28,107,7.35),(34.5,-1.45,105,7.45),
        (35.6,-1.8,103.4,6.35),(36.2,-2,102.3,5.15)],red,14)
    tube('cuff',[(35.7,-2,103.4,4.95),(36.4,-2,102.4,5.52),(37,-2,101,5.35),
        (38.25,-2.5,98,4.49),(38.45,-2.55,97.8,4.22)],rib,14)
    tube('wristband',[(39.8,-3,94.4,3.72),(41,-3,91.5,3.65)],black,10)
    tube('palm',[(37,-2,101,3.5),(39,-2.7,96,3.15),(40.9,-3,92.4,2.86,3.05),(41.8,-3.2,90,2.73,3.74),
        (42.3,-3.37,88,2.46,4.12),(42.85,-3.44,86.45,1.92,3.92),
        (43,-3.5,85.87,1.41,3.45)],skin,12)
    for i,length in enumerate([5.34,5.97,5.4,4.12]):
        y = -6.28+i*1.87
        z = 86.4-length
        r = [.94,.97,.9,.78][i]
        tube('finger',[(42.82,y,87.34,r*1.13),(43.13,y,85.78,r),
            (43.17,y,84.7,r*.88),(42.9,y,z+1.71,r*.82),
            (42.34,y,z+.51,r*.76),(41.99,y,z+.12,r*.56),(41.76,y,z,r*.28)],skin,7)
    tube('thumb',[(41.65,-5.1,89.7,1.58),(40.88,-6.3,88.34,1.52),
          (40.05,-7.22,87.21,1.14),(39.58,-7.57,85.48,1.04),
          (39.61,-7.55,84.26,.84),(39.67,-7.51,83.88,.54)],skin,9)


def leg():
    rings('trouser',[(14,0,27,4.7,5),(14,0,31,5,5.5),(14,0,33,7,7),
        (14.3,0,36,6.7,6.6,.07),(14,0,39,7.94,7.9),(13,1,44,7.6,7,.09),
        (12,0,50,6.9,7),(12,-.6,54,7.7,8,.16),(11.6,-.8,57,7.4,7.8),
        (11,-.4,61,7.7,8.4),(10,0,70,8.3,9),(9.2,0,81,8.7,9.3),
        (8,0,89,8,9.55),(6.8,0,93,6.4,6.8)],pants,14)
    rings('ankle_rib',[(14,0,20,4.45,5),(14,0,29,5.2,5.6)],black)
    rings('ankle',[(14,0,13,3.8,4.1),(14,0,24,3.8,4.4)],skin,8)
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
    shoe('tread',[(0,6,17,8),(.48,6.62,18.86,8.5),(1.32,6.86,20,8.6)],black)
    shoe('sole',[(1.26,6.74,20,8.62),(1.7,7,20.55,8.95),(4.45,7,20.64,9),(4.96,6.72,20.2,8.56)],cream)
    shoe('upper',[(4.9,6.6,19.8,8.3),(8.8,6.5,19,8),(10.2,6.1,14.5,8),(15,5.6,6.6,7.6)],black)
    shoe('toe',[(4.91,6.8,20.14,8.4),(7.48,6.79,19.9,8.35),(8.74,6.59,19.4,8.17),(9.55,6.3,16.9,8)],white)
    tube('ankle_trim',[(14,0,14.3,5.6,7.2),(14,0,15.3,5.72,7.29),(14,0,15.81,5.28,6.74)],black,14)
    tube('tongue',[(15.5,-15,9,4,1),(15,-9,13.4,3.95,1.6),(14.7,-5.8,19,3.5,1.4)],cream,8)
    for i in range(3):
        tube('lace',[(10.95,-14+i*2.25,10.7+i*1.7,.63),(15,-15+i*2.25,11.2+i*1.7,.67),
                     (19.5,-14+i*2.25,10.7+i*1.7,.63)],white,8)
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
    tube('seam',[(-17,-14,106,.18),(-13.8,-16.82,110,.18),(-10,-18.6,112.9,.18),
        (-7.1,-17.95,116,.18)],'41414A',6)
    tube('zip_tab',[(-10,-18.7,113,.4),(-10.8,-19.18,111.36,.32)],steel,6)
    tube('slider',[(.1,-15.3,122.9,4.14,1.84),(1.8,-15.3,125.2,4.14,1.84)],black,10)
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
    if part.name.split('.')[0] in ('flap','cargo','wristband','ankle_rib','waistband','snap','buckle'):
        bevel = part.modifiers.new('Soft rim','BEVEL')
        bevel.width = .0018
        bevel.segments = 1
        bevel.limit_method = 'ANGLE'
        bevel.angle_limit = .94
        bevel.harden_normals = True
        bpy.context.view_layer.objects.active = part
        bpy.ops.object.modifier_apply(modifier=bevel.name)
for area in bpy.context.screen.areas:
    if area.type == 'VIEW_3D':
        view = area.spaces.active
        view.shading.color_type = 'VERTEX'
        view.overlay.show_overlays = False
        view.region_3d.view_location = (0,0,.9)
        view.region_3d.view_distance = 3.4
        view.region_3d.view_rotation = V((.53,-1,-.05)).to_track_quat('-Z','Y')
bpy.ops.wm.save_as_mainfile(filepath=str(source))
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = bpy.context.scene.objects['face']
bpy.ops.object.join()
obj = bpy.context.object
obj.name = 'character_01_refined'
print('Source triangles',sum(len(p.vertices)-2 for p in obj.data.polygons))
bpy.ops.export_scene.gltf(filepath=str(model),export_format='GLB',export_yup=True)
flat_count = sum(not p.use_smooth for p in obj.data.polygons)
smooth_count = len(obj.data.polygons) - flat_count
report = inspect_character(model)
report.pop('within_3000_to_6000')
report['within_6000_to_12000'] = 6000 <= report['triangles'] <= 12000
report['file'] = model.relative_to(base.parents[1]).as_posix()
report['source_flat_faces'] = flat_count
report['source_smooth_faces'] = smooth_count
report['blender'] = bpy.app.version_string
print(report)
(review/'validation.json').write_text(json.dumps(report,indent=2))
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 4 if draft else 16
scene.cycles.pixel_filter_type = 'BLACKMAN_HARRIS'
scene.cycles.filter_width = 1.5
scene.cycles.use_adaptive_sampling = True
scene.cycles.adaptive_min_samples = 4
scene.cycles.adaptive_threshold = .055
scene.cycles.max_bounces = 1
scene.cycles.use_denoising = True
scene.render.resolution_x = 1920
scene.render.resolution_y = 1920
scene.render.resolution_percentage = 40 if draft else 100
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
for loc,power in [((-2,-3,4),220),((2,3,4),175),((-3,2,2),50)]:
    bpy.ops.object.light_add(type='AREA',location=loc)
    light = bpy.context.object
    light.data.energy = power
    light.data.size = 3.5
    light.rotation_euler = (V((0,0,1))-light.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add()
cam = bpy.context.object
scene.camera = cam
cam.data.type = 'ORTHO'

def render(name, angle, z=.897, size=1.98):
    cam.data.ortho_scale = size
    cam.location = (-4*sin(angle),4*cos(angle),z+.11)
    cam.rotation_euler = (V((0,0,z))-cam.location).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath = str(review/(name+'.png'))
    bpy.ops.render.render(write_still=True)


render('face',-.32,1.608,.444)
render('three_quarter',-.78)
render('front',0)
render('side',-pi/2)
render('back',pi)
# Compare both imported GLBs under identical lighting, left to right.
current = [o for o in scene.objects if o.type == 'MESH']
bpy.ops.import_scene.gltf(filepath=str(original))
for o in scene.objects:
    if o.type == 'MESH':
        o.location.x = -.485 if o in current else .485
render('before_after',0)
