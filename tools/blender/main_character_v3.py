"""Rebuild the V2 character for visual review with Blender 5.3.
blender -b --factory-startup --python-exit-code 1 -P tools/blender/main_character_v3.py
Pass -- --study for smaller renders without replacing the final file.
"""
import bpy
import bmesh
import json
import sys
from math import pi, sin, cos, exp, sqrt
from pathlib import Path
from mathutils import Vector as V

base = Path(__file__).resolve().parent
study = '--study' in sys.argv
out = base / 'review/main_character_v3'
if study:
    out /= 'study'
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.open_mainfile(filepath=str(base/'sources/main_character_v2.blend'))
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
# Retain the turnaround camera and compositor from the V2 scene.
for ob in list(scene.objects):
    if ob!=cam:
        bpy.data.objects.remove(ob, do_unlink=True)
bpy.data.orphans_purge(do_recursive=True)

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
    # A narrow silhouette light goes through the very same three-color ramp.
    if name in ('Midnight','Underlayer','Navy','Sando','Apricot'):
        facing=node('LayerWeight',-890)
        facing.location.y=-160
        step=node('Math',-670)
        step.location.y=-180
        step.operation='GREATER_THAN'
        step.inputs[1].default_value=.76 if name in ('Midnight','Underlayer') else .84
        key=node('Math',-460)
        key.location.y=-150
        key.operation='MAXIMUM'
        nt.links.new(facing.outputs['Facing'],step.inputs[0])
        nt.links.new(convert.outputs[0],key.inputs[0])
        nt.links.new(step.outputs[0],key.inputs[1])
        if name=='Apricot':
            # Painted light bias on the editable face cage models the shadow of
            # the jaw, avoiding speckled screen-space shadows in the previews.
            attr=node('Attribute',-885)
            attr.location.y=-400
            attr.attribute_name='Jaw'
            diff=node('Math',-260)
            diff.location.y=-210
            diff.operation='SUBTRACT'
            nt.links.new(key.outputs[0],diff.inputs[0])
            nt.links.new(attr.outputs['Fac'],diff.inputs[1])
            # Reduce noise from small changes of normal on the lower cheek.
            mask=node('Attribute',-895)
            mask.location.y=-670
            mask.attribute_name='Cheek'
            mix=node('MixRGB',-20)
            mix.location.y=-250
            mix.inputs[2].default_value=(.52,.52,.52,1)
            nt.links.new(mask.outputs['Fac'],mix.inputs[0])
            nt.links.new(diff.outputs[0],mix.inputs[1])
            ramp.location.x=220
            emit.location.x=550
            output.location.x=790
            nt.links.new(mix.outputs[0],ramp.inputs[0])
        else:
            nt.links.new(key.outputs[0],ramp.inputs[0])
    return mat

skin = cel('Apricot','D98258','FFB77D','FFCF9A',(.21,.88))
ear = cel('Ear recess','A85235','D27D52','EB9666')
hair = cel('Midnight','100D1A','252133','443D56',(.2,.74))
deep = cel('Underlayer','100D1A','1D192B','342F43')
white = cel('Sando','C9BBD2','F1EAF5','FFFCFF',(.27,.80))
trim = cel('Cotton binding','D6C9DE','F9F5FB','FFFFFF')
navy = cel('Navy','111537','1E2453','2A3060',(.23,.85))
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

    def finish(self,level=0,weld=False):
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
        if weld:
            bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.000005)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.to_mesh(m)
        bm.free()
        m.update()
        assert not m.validate(), self.name
        obj=bpy.data.objects.new(self.name,m)
        scene.collection.objects.link(obj)
        if level:
            mod=obj.modifiers.new('Contour refinement','SUBSURF')
            mod.levels=mod.render_levels=level
            mod.show_only_control_edges=True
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


# A single connected cage from the brow through the chin to the clavicles.
# Paired landmarks run from facial center to nape. Each loop keeps the same
# columns through the nose wing, inner eye corner, cheek and temple.
s=Surface('Head and neck')
rows=[
 (119,12,13,14,0,0,0),(128,19,20,22,0,0,0),
 (139,22.1,23.7,25,0,0,0),(145,22.6,24,25,.1,0,0),
 (148,22.5,24.2,25,.3,0,0),(150,22.3,23.7,25,.65,.5,0),
 (154,22,23.3,24,1.6,.65,0),(157,21.8,23.5,23,2.1,.23,0),
 (160,21.4,23.5,21,3.2,0,0),(162,21,23.4,19,4.9,0,0),
 (163.3,20.6,23.3,18,4.76,0,0),(164.6,20,23.2,17,1.8,0,-.3),
 (166,19.6,23.2,16,.5,0,-.9),(168.7,18.8,23.3,15,.1,0,-2),
 (170.2,18.3,23.4,14,.1,0,-2.8),(171.4,17.94,23.23,13,.1,0,-3.3),
 (172.5,17.48,23.06,12.8,0,0,-3.8),(174,16.95,22.85,12.6,0,0,-4.6),
 (177.9,15.5,22.4,12.3,0,0,-5.9),(180.7,13.8,22.05,12.2,0,0,-7.2),
 (181.85,12.8,20.9,12.1,0,0,-7.55),(181.5,12.1,15.6,12,0,0,-5.4),
 (182,12,13.1,12,0,0,-3),(185,12.1,12.8,12.5,0,0,-2),
 (192,13.1,13.5,13.7,0,0,-1),(196,14.1,15.3,14.5,0,0,-1),
 (201,20,16,15.5,0,0,-3),(208,30,18,17,0,0,-6),
 (216,39,22,20,0,0,-6),(229,38,25,22,0,0,0)]
last=None
for i,(y,w,d,back,nose,socket,slant) in enumerate(rows):
    half=[]
    for angle in (0,4,8,13,19,27,36,46,56,67,78,90,106,126,145,164,180):
        a=angle*pi/180
        x=w*sin(a)
        depth=(d if angle<90 else back)*cos(a)
        height=y+slant*min(1,(1-cos(a))*1.5)
        if angle<90:
            if i<21:
                depth+=3.55*sin(2*a)**2*cos(a)
                depth+=nose*exp(-(x/2.03)**2)-socket*exp(-((x-10)/6)**2)
                if i in (9,10,11):
                    depth+=.96*exp(-((x-2.5)/1.14)**2)
                if 16<=i<=20:
                    depth-=max(0,x-4)*.22*(i-16)/4*sin(2*a)
                    height-=max(0,x-3)*.08*(i-16)/4*cos(a)
            elif i>24:
                depth+=2*sin(2*a)**2
                height-=max(0,x-14)*.10
        half.append((x,height,depth))
    row=s.row(half+[(-x,y0,z) for x,y0,z in half[-2:0:-1]])
    if last:
        s.join(last,row,skin)
    else:
        s.face(row,skin)
    last=row
s.face(last,skin)
head=s.finish(2)
head.data.attributes.new('Jaw','FLOAT','POINT')
cheek=head.data.attributes.new('Cheek','FLOAT','POINT')
jaw=head.data.attributes['Jaw']
for v in head.data.vertices:
    ring=v.index//32
    x,d,h=v.co/unit
    if ring in range(3,21):
        cheek.data[v.index].value=min(1,max(0,(abs(x)-3)/8),max(0,(ring-2)/7+.18*(abs(x)-15)),(21-ring)/2)*.79
        if 16<=ring<=19:
            cheek.data[v.index].value=max(.65,cheek.data[v.index].value)
    if ring in (20,21,22,23,24):
        bias={20:.85,21:1.4,22:1.28,23:.95,24:.01}[ring]
        jaw.data[v.index].value=bias*max(0,min(1,(d+4)/13))*(1-.36*x/16)
    elif ring in (17,18,19):
        jaw.data[v.index].value=-.05
    elif 8<=ring<=11:
        jaw.data[v.index].value=-.06
bpy.context.view_layer.update()
face_mesh=head.evaluated_get(bpy.context.evaluated_depsgraph_get())

def on_face(x,y,lift=.12):
    hit,p,n,_=face_mesh.ray_cast(xyz((x,y,80)),(0,-1,0))
    assert hit,(x,y)
    return x,y,p.y/unit+lift

def spline(path,steps=4):
    pts=[V(p) for p in path]
    for i,(b,c) in enumerate(zip(pts,pts[1:])):
        a=pts[max(0,i-1)]
        d=pts[min(i+2,len(pts)-1)]
        for j in range(steps):
            u=j/steps
            yield b+.5*u*((c-a)+u*((2*a-5*b+4*c-d)+u*(3*(b-c)-a+d)))
    yield pts[-1]

s=Surface('Expression')
def stroke(points,mat,lift=.18,project=on_face):
    path=list(spline(points))
    s.join(s.row([project(x,y-w,lift) for x,y,w in path]),
           s.row([project(x,y+w,lift) for x,y,w in path]),mat,False)

stroke([(-6.1,170.4,.05),(-4.5,170,.31),(-1.1,169.84,.41),
        (2.6,169.93,.38),(5.8,170.54,.07)],lip)
stroke([(-3.1,172,.025),(0,172.32,.38),(2.8,172,.025)],ear)
def ellipse(project,x,y,w,h,mat,lift):
    # Concentric rings follow the curvature, including the cheek mark.
    last=None
    for scale in (.26,.62,1):
        row=s.row([project(x+w*scale*cos(a),y+h*scale*sin(a),lift) for a in circle(24)])
        if last:
            s.join(last,row,mat)
        else:
            s.face(row,mat)
        last=row
ellipse(on_face,-14.55,158.25,.51,.54,lip,.19)
for sign in (-1,1):
    def mirror(path):
        return [(sign*x,y,w) for x,y,w in path]
    stroke(mirror([(3.05,149.8,1.46),(5.3,149.15,1.58),(10.9,147.12,1.63),
           (14.5,146.45,1.35),(16.15,146.9,1),(18.1,148.25,.05)]),ink,.29)
    stroke(mirror([(.75,164.12,.045),(1.54,163.82,.225),(2.47,163.73,.035)]),lip,.22)
    def eye(x,y,lift):
        return on_face(sign*x,y,.24+lift+.54*max(0,1-((x-10)/7)**2))
    # Angled eyelids, with the pupil and iris clipped to the lid contour.
    outline=[(4.55,155.84,155.9),(6,154.24,156.12),(8.4,152.92,156.56),
             (11.6,152.35,156.77),(14.9,151.95,155.69),(17.3,152.25,152.29)]
    curve=list(spline(outline,6))
    s.join(s.row([eye(x,y,0) for x,y,b in curve]),
           s.row([eye(x,b,0) for x,y,b in curve]),trim,False)
    for radius,mat,lift in [(2.93,brown,.14),(1.78,ink,.26)]:
        strip=[]
        for j in range(27):
            a=pi*(.005+.99*j/26)
            x=10.23-radius*cos(a)
            edge=min(curve,key=lambda p:abs(p.x-x))
            strip.append((x,max(edge.y-.25,154.02-radius*sin(a)),
                          min(edge.z-.04,154.02+radius*sin(a))))
        s.join(s.row([eye(x,y,lift) for x,y,b in strip]),
               s.row([eye(x,b,lift) for x,y,b in strip]),mat,False)
    ellipse(eye,10.23-sign*.98,153.43,.48,.5,glint,.36)
    stroke([(4.54,155.71,.045),(6,154.09,.31),(8.4,152.69,.48),
            (11.6,152,.63),(14.9,151.62,.56),(17.75,151.86,.14)],ink,.47,eye)
    stroke([(4.55,155.79,.04),(8.4,156.56,.07),(11.6,156.77,.12),
            (14.9,155.69,.15),(17.38,152.15,.24)],lip,.19,eye)
s.finish()


# Curved ears with a raised helix, recessed bowl and angled earlobe.
for sign in (-1,1):
    s=Surface('Ear')
    last=None
    for scale,depth,mat in [(.55,-1,skin),(.95,1.2,skin),(1,4,skin),(.9,6,skin),
                            (.73,6.8,skin),(.6,6.1,skin),(.47,4.2,ear),(.22,4.8,ear)]:
        row=s.row([(sign*(21.25+scale*(4.5*cos(a)-1.45*sin(a))),
                    156.65+6.8*scale*sin(a),depth-1.5*scale*cos(a)) for a in circle(14)])
        if last:
            s.join(last,row,mat)
        else:
            s.face(row,skin)
        last=row
    s.face(last,ear)
    s.finish(2)
# Scalp and individually swept strands. Each lock has a rounded crown and
# a tucked underside. The final edge follows the tangent into a single tip.
s=Surface('Crown and fringe')
last=None
for y,w,r,d,tilt in [(115,8,10,-2,0),(121,21,23,-2,-1),
                    (134,27,29,-3,-4),(148,25,26,-4,-10),
                    (155,22,20,-5,-11),(162,18,17,-7,-8),(170,13,12,-7,-4)]:
    row=s.row([(w*cos(a),y+tilt*sin(a),d+r*sin(a)) for a in circle(22)])
    if last:
        s.join(last,row,deep)
    else:
        s.face(row,deep)
    last=row
s.face(last,deep)


def lock(path,normal,mat=hair):
    # Rounded triangular sections follow the tangent, tapering to a pinched tip.
    centers=[V(p[:3]) for p in path]
    sizes=[(p[3],p[4]) for p in path[:-1]]+[(.07,.055)]
    last=None
    for i,(mid,(w,h)) in enumerate(zip(centers,sizes)):
        direct=(centers[min(i+1,len(path)-1)]-centers[max(0,i-1)]).normalized()
        across=direct.cross(V(normal)).normalized()
        outward=across.cross(direct).normalized()
        coords=[(-1.08,-.02),(-1,.32),(-.51,.92),(.04,1.15),
                (.65,.86),(1.05,.2),(1.07,-.08),(.44,-.81),(-.55,-.75)]
        row=s.row([tuple(mid+across*(a*w)+outward*(b*h)) for a,b in coords])
        if last:
            s.join(last,row,mat)
        else:
            s.face(row,mat)
        last=row
    s.face(last,mat)

# Back fan meets at the whorl, with staggered outer points.
for side in (-1,1):
    def fan(path,n,mat=hair):
        lock([(side*x,*rest) for x,*rest in path],(side*n[0],*n[1:]),mat)
    fan([(1,118,-14,3,3),(11,122,-24,6,4),(20,132,-24,7,4),(28,140,-26)],(.6,-.4,-1))
    fan([(0,119,-18,3,3),(9,129,-28,8,4),(15,146,-26,7,4),(16,162,-20)],(.2,0,-1))
    fan([(10,125,-16,4,3),(21,137,-13,7,5),(23,148,-15,5,4),(27,157,-25)],(1,0,-.3),deep)
    fan([(16,143,-16,5,3),(18,156,-20,6,4),(22,172,-19)],(.6,0,-1),deep)
    fan([(8,145,-24,7,4),(10,159,-25,10,5),(11,171,-20,6,3),(9,181,-16)],(.2,0,-1),deep)
lock([(0,117,-13,3,2),(-1,125,-27,8,4),(0,139,-32,8,4),(1,158,-30)],(0,0,-1))
lock([(1,145,-25,7,3),(0,160,-26,10,5),(0,181,-20)],(0,0,-1),deep)
for side in (-1,1):
    fan([(5,140,-21,5,4),(11,144,-29,7.6,5),(17,152,-31,6,4),(22,159,-36)],(.5,-.15,-1),deep)
    fan([(8,127,-19,4,3),(15,130,-27,7,5),(19,138,-31,6,4),(23,145,-38)],(.3,-.25,-1))
    fan([(4,121,-7,4,3),(11,120,-19,6,4),(12,124,-30,4,3),(16,127,-37)],(.35,-1,-.3))
# Sideburns and temples.
for sign in (-1,1):
    lock([(sign*17,131,12,6,4),(sign*22,142,11,5,4),(sign*21,156,10)],(sign,0,.6),deep)
lock([(10,122,9,4,3),(19,126,12,6,4),(24,134,10,5,4),(29,146,4)],(.7,-.3,.9))
lock([(10,122,16,4,3),(16,127,21,5,4),(19,135,19,4,3),(18,146,15)],(.5,0,1))
lock([(-6,127,15,6,3),(-17,136,14,7,4),(-24,145,8,4,3),(-31,149,5)],(-.6,0,1),deep)
lock([(6,123,15,4,3),(-9,128,22,8,4),(-22,136,16,6,4),(-35,143,8)],(-.3,-.2,1))
lock([(9,122,19,4,3),(2,129,28,7,4),(-4,139,30,5.9,4),(-6,150,24)],(0,0,1))
lock([(12,122,16,4,3),(6,124,27,6,4),(-7,130,30,7,4),(-23,145,20)],(0,-.25,1))
lock([(10,120,13,4,3),(0,118,22,6,4),(-15,123,22,6,4),(-34,127,14)],(-.2,-.7,1))
lock([(9,120,4,4,3),(1,116,8,6,4),(-11,116,6,4,3),(-25,113,4)],(0,-1,.6))
lock([(10,121,4,4,3),(6,114,3,6,4),(-1,111,2,4,3),(-13,107,1)],(0,-.8,1))
lock([(10,120,0,4,3),(14,116,-4,4,3),(17,109,-7)],(1,-.5,.3))
# Crown feathers sweep back from the same part as the long diagonal bangs.
lock([(6,120,9,3,2),(0,114,2,6,4),(-3,115,-13,6,4),(-6,113,-23)],(0,-1,-.12))
lock([(2,121,-13,4,3),(10,116,-15,5,3),(16,119,-20,4,2),(21,124,-24)],(0,-1,-.4))
lock([(-11,130,14,4,3),(-21,134,10,6,4),(-25,141,1,5,4),(-32,149,-3)],(-1,-.1,.2))
s.finish(2)


# Tailored tank top. Matching front and rear points meet at the shoulders
# and sides. The gathered lower rings change slope and depth independently.
s=Surface('Sando')
for front in (1,-1):
    def panel(points):
        return s.row([(x,y,front*z) for x,y,z in points])
    def symmetric(half):
        return panel([(-x,y,z) for x,y,z in half[:0:-1]]+half)
    if front==1:
        neck=[(0,206,22),(9,205.5,21.5),(16,203,19.5),(21,198.5,14),(22,193.4,0),(28,195,0),(34,197,0)]
        edge=[(0,210,24),(10,209.5,23.5),(18,206.5,21),(23,201,16),(24,195,7),(28,196,7),(34,198,7)]
        strap=[(0,217,29),(10,216,28),(19,213,26),(25,208,23),(27,200,17),(31,201,17),(34,202,16)]
    else:
        neck=[(0,199,18),(9,198,17),(16,196,15),(21,194,10),(22,193.4,0),(28,195,0),(34,197,0)]
        edge=[(0,201,21),(10,200.5,20),(18,199,17),(23,197,13),(24,195,7),(28,196,7),(34,198,7)]
        strap=[(0,212,26),(10,211,25),(19,209,23),(25,205,21),(27,200,16),(31,201,16),(34,202,15)]
    opening=symmetric(neck)
    upper=symmetric(edge)
    s.join(opening,upper,trim,False)
    last=symmetric(strap)
    s.join(upper,last,white,False)
    for y,w,d,gap,wave,drift in [
        (221,35,32,17,0,0),(234,36,33,12,0,0),(246,36,32,3,0,0),
        (251,36,32,0,0,0),(263,34,30,0,2,-2),(272,33,29,0,4,-5),
        (278,34,31,0,5,-6),(281,35,31,0,5,-6),(284,34,26.5,0,4,-5),
        (287,34,28,0,2,-4),(291,37,32,0,-1,3),(294,37,32,0,-2,4),
        (297,35,28,0,-1,3),(301,36,29,0,0,1),(304,38,32,0,0,0),
        (306,38.5,32,0,0,0),(312,39,32,0,0,0),(314.4,39,32,0,0,0)]:
        if front<0:
            d*=.95
        row=panel([(w*sin(a),y+wave*cos(2*a)+drift*sin(2*a)*front+.85*cos(a),
                    d*cos(a)+gap*abs(sin(a))**5)
                   for a in (j*pi/12 for j in range(-6,7))])
        s.join(last,row,trim if y>=306 else white,False)
        last=row
shirt=s.finish(2,True)
binding=shirt.modifiers.new('Bound edges','SOLIDIFY')
binding.thickness=unit*.68
binding.offset=-1


# Anatomical upper arm, elbow, forearm and palm follow the relaxed pose.
for side in (-1,1):
    s=Surface('Arm and palm')
    arm_path=[(34,199,0,3.5,4,1),(35,200.2,0,8,9,2),(39,203,0,11,12,3),
        (42,209,0,14,15,3),(44,216,0,15,17,2),(45,222,0,14.7,16,1),
        (46,228,0,13,14,-1),(47.5,232,1,12.9,14,-2),(49,239,1.5,13.3,15,-3),
        (51,246,1,13,14,-3),(53,252,0,11.3,12,-2),(54,257,-1,10,11,-2),
        (55,261,-2,9.6,11,-2),(56,265,-1.5,10,11,-2),(58,271,0,11.2,12,-2),
        (60,278,1.5,12.4,13.1,-2),(62,286,3,12,13,-2),(64,296,4,10.5,11,-2),
        (66,307,5,8.7,9.2,-2),(68,319,5.8,7.8,8.6,-1),(69,328,6.7,7.7,8.4,-1),
        (69,335,7.6,7.6,8.8,0),(69.2,340,8.3,8.3,10,0),(69.6,346,9,9.9,11.7,0),
        (69.5,352,9.4,11.2,12.4,0),(70,355,9.5,10.45,12.5,0),
        (71,357,9.5,9.25,12.7,0)]
    last=None
    palm=[]
    for x,y,d,w,r,tilt in arm_path:
        transition=max(0,min(1,(y-348)/9.8))
        points=[]
        for j in range(20):
            a=(j-4)*pi/10
            u=cos(a)
            v=sin(a)
            if j not in (9,19):
                v+=(max(-1,min(1,((j if j<=8 else 18-j)-4)/4))-v)*transition
                u+=((1 if j<=8 else -1)*(.95-.15*abs(v))-u)*transition
            px=x+w*u
            py=y+tilt*u+transition*(.65-2*v*v+1.3*u)
            points.append((side*px,py,d+r*v))
        row=s.row(points)
        if last:
            for j in range(20):
                if y in (346,352) and j in (9,10):
                    continue
                k=(j+1)%20
                s.face([last[j],last[k],row[k],row[j]],skin)
        else:
            s.face(row,skin)
        if y in (340,346,352):
            palm.append(row)
        last=row
    # The web between adjacent fingers is shared, as are the eight edges
    # at the base of the thumb. Keep the topology continuous at the wrist.
    knuckles=last
    webs=[last[19]]
    for j in (2,4,6):
        p=(V(s.points[last[j]])+V(s.points[last[18-j]]))*.5
        webs.append(s.row([tuple(p)])[0])
    webs.append(last[9])
    def curl(border,path,reverse=False):
        last=border
        for i,(x,y,z,r,depth) in enumerate(path):
            axis=(V(path[min(i+1,len(path)-1)][:3])-V(path[max(0,i-1)][:3])).normalized()
            if not reverse and i<2:
                axis=V((0,1,0)) if i==0 else V((.14,.99,0))
            ring=[]
            for a in circle(8):
                a-=pi/4
                ring.append((side*(x+r*axis.y*cos(a)),y-r*axis.x*cos(a),
                             z+depth*sin(a)*(-1 if reverse else 1)))
            if reverse and i<2:
                ring=[tuple(V(s.points[q]).lerp(V(p),.51+.33*i)) for p,q in zip(ring,border)]
            row=s.row(ring)
            s.join(last,row,skin)
            last=row
        s.face(last,skin)
    for j,(d,r,y) in enumerate([(.0,2.98,360),(6.2,3.35,362),(12.55,3.55,363),(18.86,3.53,362)]):
        k=2*j
        border=knuckles[k:k+3]+[webs[j+1]]+knuckles[16-k:19-k]+[webs[j]]
        curl(border,[(72,y,d,8,r),(73.4,y+2,d,6.74,r*1.04),
                     (74,y+4.7,d,5.16,r*1.06),(73,y+7,d,4.2,r),
                     (69.4,y+8.2,d,3.76,r),(66.1,y+7.9,d,3.7,r),
                     (63,y+6.2,d,3.55,r*.97),(61.3,y+3.7,d,3.32,r*.96),
                     (60.7,y+1,d,3.1,r*.91),(61.4,y-1.7,d,2.78,r*.86),
                     (63,y-2.9,d,2.42,r*.68),(64,y-3,d,1.8,r*.53)])
    a,b,c=palm
    curl(a[9:12]+[b[11]]+c[9:12][::-1]+[b[9]],
         [(65.1,347,19.6,5.6,5.1),(63.3,350.7,20.2,5.4,5.1),
          (62,355,21.5,5,4.9),(61.3,358,22.6,4.35,4.2),
          (62,361.5,22.8,4.15,4.2),(63.4,363.8,22.6,3.92,4.1),
          (65.4,365.2,22.3,3.42,3.6),(66.8,365.7,22,2.3,2.9)],True)
    arm=s.finish(2)
    # Turn the fist in at the wrist, with continuous forearm roll.
    for v in arm.data.vertices:
        x,d,h=v.co/unit
        t=max(0,min(1,(586-h-313)/32))
        theta=.34*t*t*(3-2*t)
        dx=(-side*x-69)*(1-.045*t)
        dz=(d-10)*(1-.035*t)
        v.co=xyz((side*(69+dx*cos(theta)+dz*sin(theta)),586-h,
                  10+dz*cos(theta)-dx*sin(theta)))
    arm.data.update()
    if side<0:
        s=Surface('Wristband')
        tube(s,side,[(68.3,322,6,9.5,10,-2),(68.3,322.3,6,10.5,11,-2),
            (68.5,324,6.4,10.55,11.1,-2),(69,335,7.5,10.45,11.3,-1.8),
            (68.3,337,7.7,10.9,11.5,-1.8),(68.3,337.7,7.7,9.7,10.7,-1.8)],band,16)
        s.finish(2)

# Trouser panels share a crotch seam. Five tightly spaced columns carry
# the two side tapes without any floating strips or texture sliding.
s=Surface('Joggers')
angles=[-.36,-.12,.12,.36,.62,.93,1.25,1.57,1.9,2.21,2.52,2.83,pi,
        3.45,3.76,4.07,4.38,4.71,5.03,5.35,5.66]
for side in (-1,1):
    last=None
    for i,(x,y,w,r,z,tilt,fold) in enumerate([
        (16,305,18,22,0,0,0),(17,314,19,24.8,0,0,0),
        (18,320,19.8,27,0,0,0),(19,330,21.2,29,0,0,0),
        (20,344,22.5,30,0,0,0),(22,351,23,30,0,0,0),
        (23.4,364,23,30,0,0,0),(24,369,23,30,0,0,0),
        (25.5,380,23.7,30,0,0,0),(28,403,25,29,1,2,0),
        (30,419,26,29,2,-1,1),(32,430,28,30,2,-3,2),
        (33,441,27.6,29,2,-5,1.5),(34,451,26.5,27,1,-4,-1),
        (35,462,26.8,28,0,-1,.2),(37,475,28,30,-1,2,0),
        (39,489,29.5,32,-1,5,1),(41,501,31,33,-1,7,2),
        (42,508,31.5,33,-1,7,3),(42,513,31,30,0,5,-2),
        (42.2,517,31.6,31,0,2,.5),(42.5,522,32.7,32,0,-1,1.3),
        (43,528,31.3,30,0,-3,1),(43,534,26,26,0,-2,-1),
        (43,538,21,21,0,0,0),(43,539,18.5,18.5,0,0,0),
        (43,540,18,18,0,0,0),(43,542,17.6,17,0,0,0),
        (43,552,16.8,16,0,0,0),(43,554,16.5,15.7,0,0,0),
        (43,554.3,16,15,0,0,0)]):
        points=[]
        for j,a in enumerate(angles):
            height=y+tilt*cos(a)+min(1,abs(fold))*(4*sin(2*a)+1.9*cos(3*a))
            depth=z+r*sin(a)+fold*sin(a)**3
            if y>539:
                depth+=.7*sin(7*a)
            points.append((side*(x+w*cos(a)),height,depth))
        if i<6:
            for k in range(9):
                t=k/8
                points[8+k]=(0,y+(9 if i==5 else 0)*sin(pi*t)**2,r*.96*cos(pi*t))
            for j in (4,5,6,7,17,18,19,20):
                t=(j-3 if j<8 else 21-j)/5
                points[j]=(side*(x+w*.93)*cos(t*pi/2),
                           y,(1 if j<8 else -1)*r*(.36+.64*sin(t*pi/2)))
        row=s.row(points)
        if last:
            for j in range(len(row)):
                if i<=5 and 8<=j<16:
                    continue
                k=(j+1)%len(row)
                color=stripe if j in (0,2) else (rib if y>=540 else navy)
                s.face([last[j],last[k],row[k],row[j]],color)
        last=row
    s.face(row,rib)
pants=s.finish(2,True)

# Connected ankle, instep, ball and toes. The ten edges across the top
# of the ball branch into five toe loops sharing web edges with neighbours.
for side in (-1,1):
    s=Surface('Ankle and foot')
    widths=[0,4.6,9.2,13.15,17.1,20.6,24.1,27.3,30.5,33.3,36.1]
    last=None
    for i,(heel_y,front_y,heel_x,heel_w,rear,base_z,base_x,width,blend) in enumerate([
        (539,539,43,11,-11,11,43,11,0),(551,551,43,11,-11,11,43,11,0),
        (555,555,43,11,-11,11,43,11,0),(559,560,43,11.6,-12,12.3,43,11.6,0),
        (563,566,43,12,-12.8,16,44.5,12,.13),(567,570.5,43,12,-13.4,21.5,46,13.1,.38),
        (571,573,43,12.1,-14,27,48,15.3,.65),(574,575,43,12.2,-14.6,30,50,17,.88),
        (578,576.7,43,12.1,-15,33,51,18,1),(582,581.6,43,11.9,-14.5,33,51,18,1),
        (585.6,585.5,43,11.4,-13,33,51,17.6,1),(586,586,43,10.3,-12,29,50,16,1),
        (586,586,43,8,-9,24,49,13,1)]):
        top=[]
        for j,u in enumerate(widths):
            a=pi*j/10
            dx=(u/36.1*2-1)
            x=base_x+width*((1-blend)*(-cos(a))+blend*dx)
            z=base_z*((1-blend)*sin(a)+blend)+blend*(.8-3*dx-3.7*dx*dx)
            y=front_y+blend*(1.05*dx+1.4*dx*dx)*(1 if i<=8 else .38 if i==9 else 0)
            top.append((side*x,y,z))
        # Transition around the medial arch and outer border into the heel.
        border=[]
        for sign in (1,-1):
            vx,vy,vz=top[10 if sign>0 else 0]
            for t in (.18,.46,.73,.94):
                x=abs(vx)*(1-t)+t*(heel_x+sign*heel_w)
                arch=1 if sign<0 else 0
                x+=sign*blend*sin(pi*t)*(1.6-arch*2.6)
                y=vy*(1-t)+t*heel_y-arch*blend*sin(pi*t)*max(0,3-abs(heel_y-579)*.35)
                angle=t*.65*(1-blend)
                x+=sign*heel_w*(cos(angle)-1)
                border.append((side*x,y,vz*(1-t)+rear*sin(angle)))
        heel=[(side*(heel_x+heel_w*cos(a)),heel_y,rear*sin(a)) for a in
              (.65*(1-blend)+(pi-1.3*(1-blend))*j/10 for j in range(1,10))]
        row=s.row(top+border[:4]+heel+border[4:][::-1])
        if i==8:
            roof=row[:11]
        if i==9:
            webs=row[:11:2]
        if i==10:
            sole=row[:11]
        if i in (9,10):
            s.join(last[10:]+[last[0]],row[10:]+[row[0]],skin,False)
        elif last:
            s.join(last,row,skin)
        else:
            s.face(row,skin)
        last=row
    s.face(last,skin)
    for j,(length,height) in enumerate([(15.7,4.45),(15.2,4.12),(13.6,3.88),(11.5,3.57),(9,3.25)]):
        k=2*j
        last=roof[k:k+3]+[webs[j+1]]+sole[k:k+3][::-1]+[webs[j]]
        cx,_,cz=s.points[roof[k+1]]
        radius=(widths[k+2]-widths[k])*.5
        for t,f in [(.16,1.03),(.39,1.01),(.58,.95),(.74,.94),(.91,.9),(.995,.68),(1.03,.32)]:
            row=s.row([(cx+side*(t*length*.22+radius*f*dx),
                        586-height*(max(.89,f)+f*dy),cz+length*t-.22*radius*f*dx)
                       for dx,dy in [(-.83,.77),(0,1.05),(.83,.77),(1.04,0),
                                     (.84,-.94),(0,-1.01),(-.84,-.94),(-1.04,0)]])
            s.join(last,row,skin)
            last=row
        s.face(last,skin)
    s.finish(2)

# Both editable control cages and evaluated geometry are measured.
def measure(m):
    m.calc_loop_triangles()
    return dict(vertices=len(m.vertices),triangles=len(m.loop_triangles),
                quads=sum(len(f.vertices)==4 for f in m.polygons),
                degenerate=sum(t.area<1e-14 for t in m.loop_triangles),
                flat_faces=sum(not f.use_smooth for f in m.polygons))

bpy.context.view_layer.update()
deps=bpy.context.evaluated_depsgraph_get()
parts={}
for ob in scene.objects:
    if ob.type=='MESH':
        bm=bmesh.new()
        bm.from_mesh(ob.data)
        bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_edges],context='VERTS')
        bm.to_mesh(ob.data)
        bm.free()
bpy.context.view_layer.update()
for ob in scene.objects:
    if ob.type=='MESH':
        parts[ob.name]=dict(cage=measure(ob.data),evaluated=measure(ob.evaluated_get(deps).data))
def totals(stage):
    sample=next(iter(parts.values()))[stage]
    return {key:sum(row[stage][key] for row in parts.values()) for key in sample}
report=dict(blender=bpy.app.version_string,engine=scene.render.engine,
            cage=totals('cage'),evaluated=totals('evaluated'),parts=parts)
print('Measured',report['cage'],report['evaluated'],flush=True)
(out/'validation.json').write_text(json.dumps(report,indent=2))

# Camera-relative key keeps a consistent illustration light in each preview.
light=bpy.data.lights.new('Diffuse key','SUN')
light.energy=pi
light.use_shadow=False
sun=bpy.data.objects.new(light.name,light)
scene.collection.objects.link(sun)
cam.data.type='ORTHO'
for name,a in [('front',0),('side',-pi/2),('back',pi),('face',-.41),('hand',-.81),('feet',-.55),('three_quarter',-.68)]:
    if study and '--details' in sys.argv and name not in ('hand','three_quarter'):
        continue
    face=name=='face'
    target=V((0,0,.88))
    scale=1.94
    pitch=.035
    if face:
        target.z=1.59
        scale=.423
    if name=='hand':
        target=xyz((-69,344,9))
        scale=.348
        pitch=.6
    if name=='feet':
        target=xyz((0,551,18))
        scale=.62
        pitch=1.05
    cam.data.ortho_scale=scale
    cam.location=target+V((-4*sin(a),4*cos(a),pitch))
    cam.rotation_euler=(target-cam.location).to_track_quat('-Z','Y').to_euler()
    face=name in ('face','feet','hand')
    sun.rotation_euler=V((.44*cos(a)-.71*sin(a),.71*cos(a)+.44*sin(a),.56)).to_track_quat('Z','Y').to_euler()
    scene.render.resolution_x=(800 if face else 560) if study else (1600 if face else 1280)
    scene.render.resolution_y=(800 if face else 1000) if study else (1600 if face else 2240)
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
    scene.render.filepath='//../review/main_character_v3/three_quarter.png'
    bpy.ops.wm.save_as_mainfile(filepath=str(base/'sources/main_character_v3.blend'))
