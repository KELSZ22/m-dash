"""Build from verified V1 backup with Blender 5.3.
blender -b --factory-startup --python-exit-code 1 -P tools/blender/main_character_v2.py
Pass -- --study for smaller renders without replacing the final file.
"""
import bpy
import bmesh
import json
import sys
from math import pi, sin, cos, radians
from pathlib import Path
from mathutils import Vector as V

base = Path(__file__).resolve().parent
study = '--study' in sys.argv
out = base / 'review/main_character_v2'
if study:
    out /= 'study'
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.open_mainfile(filepath=str(base/'sources/main_character_pre_v2.blend'))
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
cam = scene.camera
scene.render.engine = 'BLENDER_EEVEE'
scene.view_settings.view_transform = 'Standard'
scene.view_settings.exposure = 0
scene.eevee.taa_render_samples = 8 if study else 48
scene.render.resolution_percentage = 100
scene.world.node_tree.nodes['Background'].inputs[1].default_value = 0
scene.render.film_transparent = True
# Composite over indigo independently of the light seen by the shader.
tree = bpy.data.node_groups.new('Turnaround', 'CompositorNodeTree')
tree.interface.new_socket(name='Image', in_out='OUTPUT', socket_type='NodeSocketColor')
# Blender 5.3 legacy scene compositor, isolated here for the preview background.
import warnings
with warnings.catch_warnings():
    warnings.simplefilter("ignore", DeprecationWarning)
    scene.compositing_node_group = tree
layers = tree.nodes.new('CompositorNodeRLayers')
over = tree.nodes.new('CompositorNodeAlphaOver')
layers.location=(-450,0)
over.location=(-170,0)
over.inputs['Background'].default_value = (.024,.012,.047,1)
tree.links.new(layers.outputs[0], over.inputs['Foreground'])
result=tree.nodes.new('NodeGroupOutput')
result.location=(150,0)
tree.links.new(over.outputs[0],result.inputs[0])

def rgb(code):
    def linear(v):
        x = v/255
        return x/12.92 if x < .04045 else ((x+.055)/1.055)**2.4
    return (*map(linear,bytes.fromhex(code)),1)

def cel(name, shadow, base_color, highlight, cuts=(.17,.8)):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = rgb(base_color)
    mat.roughness = 1
    mat.specular_intensity = 0

    nt = mat.node_tree
    nt.nodes.clear()
    def node(kind,x):
        n = nt.nodes.new('ShaderNode'+kind)
        n.location = (x,100)
        return n
    diffuse = node('BsdfDiffuse',-700)
    diffuse.inputs[0].default_value = (1,1,1,1)
    convert = node('ShaderToRGB',-480)
    ramp = node('ValToRGB',-270)
    ramp.label = 'Shadow   /   Base   /   Light'
    ramp.color_ramp.interpolation = 'CONSTANT'
    stops = ramp.color_ramp.elements
    stops[0].color = rgb(shadow)
    stops[1].position = cuts[1]
    stops[1].color = rgb(highlight)
    stops.new(cuts[0]).color = rgb(base_color)
    emit = node('Emission',70)
    output = node('OutputMaterial',310)
    for a,b in [(diffuse,convert),(convert,ramp),(ramp,emit),(emit,output)]:
        nt.links.new(a.outputs[0],b.inputs[0])
    return mat

skin = cel('Apricot','CD7954','F7AE79','FFC793',(.16,.85))
ear = cel('Ear recess','A85235','D27D52','EB9666')
hair = cel('Midnight','13101F','252133','40384F',(.19,.78))
deep = cel('Underlayer','100D1A','1D192B','342F43')
white = cel('Sando','C7B9D1','ECE5F1','FFFAFF',(.3,.81))
trim = cel('Cotton binding','D6C9DE','F9F5FB','FFFFFF')
navy = cel('Navy','111537','1E2453','2A3060',(.24,.81))
rib = cel('Rib knit','0F1331','171C43','262B56')
stripe = cel('Twin tapes','C9BFD9','F7F3FC','FFFFFF')
band = cel('Wrist band','101023','1C1B31','2A2942')
ink = cel('Ink','130F1C','1E1725','2A2030')
brown = cel('Iris','25182A','3C2933','523644')
lip = cel('Sepia','633021','80402B','914F33')
glint = cel('Glint','FFFFFC','FFFFFE','FFFFFF')

# Drawing coordinates are measured from the front turnaround centerline.
unit = 1.76/478
def xyz(p):
    x,y,z = p
    return V((-x,z,586-y))*unit

class Surface:
    def __init__(self,name):
        self.name = name
        self.points = []
        self.faces = []
        self.colors = []
        self.creases = set()

    def row(self,points):
        start = len(self.points)
        self.points.extend(points)
        return list(range(start,len(self.points)))

    def face(self,ids,color):
        ids = list(dict.fromkeys(ids))
        if len(ids)>=3:
            self.faces.append(ids)
            self.colors.append(color)

    def join(self,a,b,color,closed=True):
        assert len(a)==len(b)
        for j in range(len(a) if closed else len(a)-1):
            k=(j+1)%len(a)
            self.face([a[j],a[k],b[k],b[j]],color[j] if isinstance(color,list) else color)

    def crease(self,row):
        self.creases.update(tuple(sorted(e)) for e in zip(row,row[1:]+row[:1]))

    def finish(self):
        m=bpy.data.meshes.new(self.name)
        m.from_pydata([xyz(p) for p in self.points],[],self.faces)
        mats=list(dict.fromkeys(self.colors))
        for mat in mats:
            m.materials.append(mat)
        for f,c in zip(m.polygons,self.colors):
            f.material_index=mats.index(c)
            f.use_smooth=True
        for e in m.edges:
            e.use_edge_sharp=e.key in self.creases
        bm=bmesh.new()
        bm.from_mesh(m)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(m)
        bm.free()
        m.update()
        assert not m.validate(), self.name
        obj=bpy.data.objects.new(self.name,m)
        scene.collection.objects.link(obj)
        return obj

def circle(n):
    return [2*pi*i/n for i in range(n)]

def tube(s,side,rows,mat,n=8):
    last=None
    for x,y,z,w,r,tilt in rows:
        row=s.row([(side*(x+w*cos(a)),y+tilt*cos(a),z+r*sin(a)) for a in circle(n)])
        if last:
            s.join(last,row,mat)
        else:
            s.face(row,mat)
            s.crease(row)
        last=row
    s.face(last,mat)
    s.crease(last)

# Preserve the original jaw, neck and foot cages, clearing baked faceted normals.
for ob in list(scene.objects):
    if ob.type!='MESH':
        continue
    if not ob.name.startswith(('Head_neck','Shin_instep')):
        bpy.data.objects.remove(ob,do_unlink=True)
        continue
    old=ob.data
    m=bpy.data.meshes.new(ob.name+' smooth')
    m.from_pydata([v.co for v in old.vertices],[],[tuple(f.vertices) for f in old.polygons])
    ob.data=m
    m.materials.append(skin)
    for f in m.polygons:
        f.use_smooth=True
    if ob.name.startswith('Head'):
        head=ob
        for v in m.vertices:
            x,d,h=v.co/unit
            y=586-h
            # Identify V1 rings by connectivity order. Their heights overlap at the jaw.
            ring=v.index//10 if v.index<190 else (v.index-190)//8
            t=1 if ring<=12 else 0
            # Lift chin and eyes, soften the projecting bridge and taper the jaw.
            yy=104+(y-108.5)*.938
            if d>25 and abs(x)<3 and 153<yy<170:
                d -= max(0,d-25)*.18
            x*=1-t*(.022+.021*max(0,min(1,(yy-162)/14)))
            if ring in (11,12):
                d-=max(0,d-14)*.12
            if 9<=ring<=12:
                yy-=max(0,1-d/22)*min(4,(ring-8)*1.5)
            if ring==13:
                y=176+.17*d
                d-=1
            elif ring==14:
                y=190+.16*d
            elif ring==15:
                y-=3
            v.co=xyz((-x,y+(yy-y)*t,d*(1-.055*t)))
        bm=bmesh.new()
        bm.from_mesh(m)
        bmesh.ops.smooth_vert(bm,verts=[v for v in bm.verts if abs(v.co.x)>unit*7],
            factor=.33,use_axis_x=True,use_axis_y=True,use_axis_z=True)
        jaw={*range(120,130),*range(286,294)}
        for e in bm.edges:
            if all(v.index in jaw for v in e.verts):
                e.smooth=False
        # Trim the hidden lower chest inside the shirt.
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if (180<=v.index<=189 or v.index>=334)],context='VERTS')
        bm.to_mesh(m)
        bm.free()
        m.update()
        # Smooth cheek shading toward the chin without rounding the jaw edge.
        normals=[c.vector.copy() for c in m.corner_normals]
        for f in m.polygons:
            for k in f.loop_indices:
                p=m.vertices[m.loops[k].vertex_index].co/unit
                y=586-p.z
                if 164<y<182 and p.y>8 and f.normal.z>-.7:
                    aim=V((p.x*1.22,p.y,(163-y)*.52)).normalized()
                    normals[k]=normals[k].lerp(aim,.69).normalized()
                if 167<y<184 and (f.normal.z<-.55 or (f.normal.z<0 and y>177 and p.y>14)):
                    normals[k]=normals[k].lerp(V((0,0,-1)),.65).normalized()
        m.normals_split_custom_set(normals)
    else:
        # Retain the original arch and tapered toes with only their end rings.
        bm=bmesh.new()
        bm.from_mesh(m)
        seen=set()
        for v in bm.verts:
            if v in seen:
                continue
            comp={v}
            stack=[v]
            while stack:
                for e in stack.pop().link_edges:
                    for p in e.verts:
                        if p not in comp:
                            comp.add(p)
                            stack.append(p)
            seen.update(comp)
            if len(comp)==24:
                ordered=sorted(comp,key=lambda p:p.co.y)
                for layer in [ordered[12:18],ordered[6:12]]:
                    edges=[e for e in bm.edges if all(p in layer for p in e.verts)]
                    bmesh.ops.dissolve_edges(bm,edges=edges,use_verts=True)
        bm.to_mesh(m)
        bm.free()
        for v in m.vertices:
            v.co.x*=.965
    m.update()
bpy.context.view_layer.update()


# Ink strokes are conformed to the reshaped face so the profile stays readable.
s=Surface('Portrait')
def project(x,y,lift):
    hit,p,_,_=head.ray_cast(xyz((x,y,80)),(0,-1,0))
    assert hit,(x,y)
    return x,y,p.y/unit+lift

def stroke(points,mat,lift):
    s.join(s.row([project(x,y-w,lift) for x,y,w in points]),
           s.row([project(x,y+w,lift) for x,y,w in points]),mat,False)

stroke([(-6,170,.11),(-3.5,169.5,.41),(0,169.35,.43),(3,169.55,.38),(5.8,170.3,.13)],lip,.24)
stroke([(-3.6,171.8,.04),(0,172.1,.52),(3,172,.03)],ear,.19)
s.face(s.row([project(-14.3+.55*cos(a),158+.55*sin(a),.23) for a in circle(8)]),lip)
for side in [-1,1]:
    stroke([(side*x,y,w) for x,y,w in [(3,149.6,1.4),(6,148.7,1.61),
        (11,147,1.57),(14.4,146.6,1.37),(17.8,148,.23)]],ink,.64)
    stroke([(side*x,y,w) for x,y,w in [(.7,164.2,.09),(1.7,164,.29),(2.7,163.8,.05)]],lip,.36)
    # A single convex surface for each eye, with a clipped upper iris.
    def eye(x,y,h=0):
        return (side*x,y,23.8-.019*(x-5)**2+h)
    xs=[4.3,5.8,8,10.4,13,15.1,16.9]
    upper=[155.9,154.1,152.7,152,151.7,151.9,152.55]
    lower=[155.9,156.25,156.63,156.9,156.6,155.4,152.55]
    top=s.row([eye(x,y) for x,y in zip(xs,upper)])
    bottom=s.row([eye(x,y) for x,y in zip(xs,lower)])
    bottom[0],bottom[-1]=top[0],top[-1]
    s.join(top,bottom,trim,False)
    def disk(x,y,r,h,mat,count):
        s.face(s.row([eye(x+r*cos(a),y+r*sin(a),h) for a in circle(count)]),mat)
    disk(10.05,154.25,2.71,.28,brown,14)
    disk(10.05,153.9,1.94,.51,ink,12)
    disk(10.05-.91*side,153.36,.51,.7,glint,7)
    s.join(s.row([eye(x,y+.24,.83) for x,y in zip(xs,upper)]),
           s.row([eye(x,y-w,.81) for x,y,w in zip(xs,upper,[0,.53,.85,1,1,.81,.39])]),ink,False)
    s.join(bottom,s.row([eye(x,y+w,.17) for x,y,w in zip(xs,lower,[.04,.1,.13,.16,.18,.29,.15])]),lip,False)

    # Shell, helix and recessed inner curve.
    outline=[(18,153,8),(20.5,150.7,8),(23.5,150.3,6.3),(25.5,152.6,5),
             (25.6,156.3,5),(24,160.2,5.8),(20.7,163.2,7.8),(18,162.2,9)]
    outer=s.row([(side*x,y,z) for x,y,z in outline])
    inner=s.row([(side*(21.5+(x-21.5)*.63),156.6+(y-156.6)*.66,z+1.6) for x,y,z in outline])
    back=s.row([(side*(x-1),y,-.4) for x,y,z in outline])
    s.join(outer,inner,skin)
    s.join(outer,back,skin)
    s.face(back,skin)
    pit=s.row([(side*21.5,157,6)])
    s.join(inner,pit*8,ear)
s.finish()

# Scalp and individually swept strands. Each lock has a rounded crown and
# a tucked underside. The final edge follows the tangent into a single tip.
s=Surface('Crown and fringe')
last=None
for y,w,r,d,tilt in [(115,8,10,-2,0),(121,21,23,-2,-1),
                    (134,26,28,-3,-4),(148,25,26,-4,-10),
                    (155,22,20,-5,-11),(162,18,17,-7,-8),(170,13,12,-7,-4)]:
    row=s.row([(w*cos(a),y+tilt*sin(a),d+r*sin(a)) for a in circle(12)])
    if last:
        s.join(last,row,deep)
    else:
        s.face(row,deep)
    last=row
s.face(last,deep)

def lock(path,normal,mat=hair):
    last=None
    for i,(x,y,d,w,h) in enumerate(path[:-1]):
        mid=V((x,y,d))
        tangent=(V(path[i+1][:3])-V(path[max(0,i-1)][:3])).normalized()
        across=tangent.cross(V(normal)).normalized()
        outward=across.cross(tangent).normalized()
        ring=s.row([tuple(mid+across*(w*a)+outward*(h*b))
                    for a,b in [(-1,0),(-.41,.91),(.51,.9),(1,0),(0,-.85)]])
        if last:
            s.join(last,ring,mat)
        else:
            s.face(ring,mat)
        last=ring
    s.join(last,s.row([path[-1]])*len(last),mat)

# Back fan meets at the whorl, with staggered outer points.
for side in (-1,1):
    def fan(path,n,mat=hair):
        lock([(side*x,*rest) for x,*rest in path],(side*n[0],*n[1:]),mat)
    fan([(1,118,-14,3,3),(11,122,-24,6,4),(20,132,-23,6,4),(29,143,-25)],(.6,-.4,-1))
    fan([(0,119,-18,3,3),(9,129,-28,8,4),(15,146,-26,7,4),(16,162,-20)],(.2,0,-1))
    fan([(10,125,-16,4,3),(21,137,-13,6,4),(23,148,-11,4,3),(25,157,-16)],(1,0,-.3),deep)
    fan([(16,143,-16,5,3),(18,156,-16,6,4),(21,172,-12)],(.6,0,-1),deep)
    fan([(8,145,-24,7,4),(10,159,-22,9,4),(11,171,-16,6,3),(8,181,-10)],(.2,0,-1),deep)
lock([(0,117,-13,3,2),(-1,125,-27,8,4),(0,139,-32,8,4),(1,158,-30)],(0,0,-1))
lock([(1,145,-25,7,3),(0,160,-24,9,4),(0,181,-17)],(0,0,-1),deep)
# Sideburns and temples.
for sign in (-1,1):
    lock([(sign*17,131,12,6,4),(sign*22,142,11,5,4),(sign*21,156,10)],(sign,0,.6),deep)
lock([(10,122,9,4,3),(19,126,12,6,4),(24,134,10,5,4),(29,146,4)],(.7,-.3,.9))
lock([(10,122,16,4,3),(16,127,21,5,4),(19,135,19,4,3),(18,146,15)],(.5,0,1))
lock([(-6,127,15,6,3),(-17,136,14,7,4),(-24,145,8,4,3),(-31,149,5)],(-.6,0,1),deep)
lock([(6,123,15,4,3),(-9,128,22,8,4),(-22,136,16,6,4),(-34,143,9)],(-.3,-.2,1))
lock([(9,122,19,4,3),(1,129,28,6,4),(-5,139,30,5,4),(-6,149,26)],(0,0,1))
lock([(12,122,16,4,3),(6,124,27,6,4),(-7,130,30,7,4),(-21,143,20)],(0,-.25,1))
lock([(10,120,13,4,3),(0,119,22,6,4),(-15,124,22,6,4),(-31,127,12)],(-.2,-.7,1))
lock([(9,120,4,4,3),(1,116,8,5,3),(-11,116,6,4,3),(-23,114,4)],(0,-1,.6))
lock([(11,121,2,4,3),(6,115,1,5,3),(-1,112,0,3,2),(-12,108,-1)],(0,-.8,1))
lock([(10,120,0,4,3),(14,116,-4,4,3),(18,110,-6)],(1,-.5,.3))
s.finish()


# Tank top. Front and back share seams. The shallow wave in the lower
# rings gives the folded fabric a continuous contour around the waist.
s=Surface('Sando')
for front in (1,-1):
    def panel(points):
        return s.row([(x,y,front*z) for x,y,z in points])
    def symmetric(half):
        return panel([(-x,y,z) for x,y,z in half[:0:-1]]+half)
    if front==1:
        neck=[(0,208,22),(12,206,20),(19,201,16),(21,194,0),(34,198,0)]
        edge=[(0,211,24),(13,209,23),(21,202,19),(26,195,6),(34,199,5)]
        strap=[(0,216,29),(14,215,28),(24,210,24),(28,201,17),(34,203,15)]
    else:
        neck=[(0,198,17),(12,197,16),(19,195,12),(21,194,0),(34,198,0)]
        edge=[(0,201,22),(13,200,21),(21,198,16),(26,195,6),(34,199,5)]
        strap=[(0,211,25),(14,210,23),(24,207,20),(28,201,15),(34,203,13)]
    top=symmetric(neck)
    upper=symmetric(edge)
    s.join(top,upper,trim,False)
    last=symmetric(strap)
    s.join(upper,last,white,False)
    for y,w,d,aperture,wave in [(222,35,31,15,0),(235,36,31,6,0),(252,36,30,0,1),
                              (278,33.5,29,0,6),
                              (285,33,27,0,5),(294,36,30,0,-4),
                              (302,36,28,0,0),(306,38,32,0,0),(314,39,33,0,0)]:
        if front<0:
            d*=.97
        row=panel([(w*sin(a),y+wave*(.55*cos(2*a)-.7*sin(a))+.9*cos(a),
                    d*cos(a)+aperture*abs(sin(a))**5)
                   for a in (j*pi/8 for j in range(-4,5))])
        s.join(last,row,trim if y==314 else white,False)
        if y in (278,294):
            s.crease(row)
        last=row
shirt=s.finish()
# Weld coincident seam and strap vertices only.
bm=bmesh.new()
bm.from_mesh(shirt.data)
bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.00001)
bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
bm.to_mesh(shirt.data)
bm.free()

for side in (-1,1):
    s=Surface('Arm and hand')
    tube(s,side,[(33,199,0,4,5,1),(36,202,0,10,10,2),(41,209,0,14,15,3),
        (44,219,0,15,17,2),(46,228,0,13,14,-2),(49,239,0,13,15,-3),
        (53,251,-1,11,12,-3),(55,260,-2,9,10,-2),(57,267,-1,10,11,-2),
        (60,276,0,12,13,-2),(63,290,2,11,12,-3),(67,311,4,7.8,9,-2),
        (70,345,9,9,10,0),
        (71,358,10,11,12,0),(69,369,12,11,11,1),(67,374,13,7,8,1)],skin)
    tube(s,side,[(65,349,14,5,5,0),(61,357,18,5,5,0),(63,365,19,3,4,0)],skin,6)
    s.finish()
    if side<0:
        s=Surface('Wristband')
        tube(s,side,[(69,322,5,10.2,11,-2),(70,338,7,10.5,11.5,-2)],band,10)
        s.finish()

# Each tape is a dedicated longitudinal quad strip following the cuff.
s=Surface('Joggers')
for side in (-1,1):
    last=None
    for i,(x,y,w,r,z,tilt) in enumerate([
        (16,309,18,20,0,0),(18,322,19,26,0,0),(20,341,22,30,0,0),
        (24,367,24,30,0,0),(32,431,27,28,2,-3),
        (34,450,26,26,1,-5),(38,482,27,30,0,6),(42,509,30,32,-1,9),
        (42,525,31,31,0,-4),(44,538,20,20,0,1),(44,541,18,17,0,0),
        (44,554,17,16,0,0)]):
        points=[(side*(x+w*cos(a)),y+tilt*cos(a),z+r*sin(a))
                for a in (-.36,-.12,.12,.36,.94,1.66,2.4,pi,3.89,4.62,5.34)]
        if i in (5,7,8):
            # A broad compression fold above the ankle, with a softer one at the knee.
            fold={5:2.8,7:2.5,8:-2}[i]
            for j in (5,9):
                px,py,pz=points[j]
                points[j]=(px,py-fold*1.5,pz+(fold if j==5 else -fold))
        if i<3:
            # Shared center seam above crotch. The third row continues around the inseam.
            points[5:10]=[(side*x*.81,y,r*.99),(0,y,r*.94),(0,y+11,0),
                           (0,y,-r*.94),(side*x*.81,y,-r*.99)]
        row=s.row(points)
        if last:
            for j in range(11):
                if i<=2 and j in (6,7):
                    continue
                k=(j+1)%11
                color=stripe if j in (0,2) else (rib if i==11 else navy)
                s.face([last[j],last[k],row[k],row[j]],color)
        if i==10:
            s.crease(row)
        last=row
    s.face(last,rib)
    s.crease(last)
pants=s.finish()
bm=bmesh.new()
bm.from_mesh(pants.data)
bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.00001)
bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_faces],context='VERTS')
bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
bm.to_mesh(pants.data)
bm.free()

# Recover a clean sweep on the front and back of the fabric at each fold.
# Retain smooth interpolation along the rings, with a sharp break across a tuck.
for garment, limits in [(shirt,[(276,287),(292,303)]),(pants,[(509,529)])]:
    m=garment.data
    m.update()
    normals=[c.vector.copy() for c in m.corner_normals]
    for f in m.polygons:
        y=586-f.center.z/unit
        if not any(lo<y<hi for lo,hi in limits):
            continue
        for k in f.loop_indices:
            p=m.vertices[m.loops[k].vertex_index].co/unit
            falloff=min(1,abs(p.y)/27)
            n=normals[k]
            n.z-=falloff*(.28 if garment==shirt else .38)
            n.normalize()
    m.normals_split_custom_set(normals)

# Camera-relative key keeps a consistent illustration light in each preview.
light=bpy.data.lights.new('Diffuse key','SUN')
light.energy=pi
light.use_shadow=False
sun=bpy.data.objects.new(light.name,light)
scene.collection.objects.link(sun)
cam.data.type='ORTHO'
stats={}
for ob in scene.objects:
    if ob.type!='MESH':
        continue
    m=ob.data
    m.calc_loop_triangles()
    stats[ob.name]=dict(vertices=len(m.vertices),triangles=len(m.loop_triangles),
         quads=sum(len(f.vertices)==4 for f in m.polygons),
         degenerate=sum(t.area<1e-12 for t in m.loop_triangles),
         flat_faces=sum(not f.use_smooth for f in m.polygons))
totals={key:sum(row[key] for row in stats.values()) for key in next(iter(stats.values()))}
print('Measured',totals,flush=True)
report=dict(blender=bpy.app.version_string,engine=scene.render.engine,
            totals=totals,parts=stats,materials=len({m for ob in scene.objects if ob.type=='MESH' for m in ob.data.materials}))
(out/'validation.json').write_text(json.dumps(report,indent=2))
assert not totals['degenerate']
for name,a in [('front',0),('side',-pi/2),('back',pi),('face',-.41),('three_quarter',-.72)]:
    face=name=='face'
    z=1.59 if face else .88
    cam.data.ortho_scale=.423 if face else 1.94
    cam.location=(-4*sin(a),4*cos(a),z+.035)
    cam.rotation_euler=(V((0,0,z))-cam.location).to_track_quat('-Z','Y').to_euler()
    sun.rotation_euler=V((.49*cos(a)-.66*sin(a),.66*cos(a)+.49*sin(a),.56)).to_track_quat('Z','Y').to_euler()
    scene.render.resolution_x=(640 if face else 440) if study else (1200 if face else 960)
    scene.render.resolution_y=(640 if face else 800) if study else (1200 if face else 1680)
    scene.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
if not study:
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            space=area.spaces.active
            space.shading.color_type='MATERIAL'
            space.overlay.show_overlays=False
            space.region_3d.view_perspective='CAMERA'
    bpy.ops.object.select_all(action='DESELECT')
    bpy.context.view_layer.objects.active=head
    scene.render.filepath='//../review/main_character_v2/three_quarter.png'
    bpy.ops.wm.save_as_mainfile(filepath=str(base/'sources/main_character_v2.blend'))









