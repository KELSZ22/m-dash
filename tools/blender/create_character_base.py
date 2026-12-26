"""M-Dash blank modeling mannequin. Run from the repo root with
blender -b --factory-startup --python-exit-code 1 -P tools/blender/create_character_base.py
Add -- --verify to reopen and check only, -- --draft for small test renders.
Rebuilding replaces the generated file. Save manual edits under another name first.
"""
import sys
import json
from pathlib import Path
from math import pi, sin, cos, radians
from array import array

import bpy
import bmesh
from mathutils import Vector as V
from mathutils.bvhtree import BVHTree

if not bpy.app.background:
    raise RuntimeError("Run from background Blender to protect the open working scene.")
ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "assets/references/main_character.png"
FILE = ROOT / "assets/models/characters/main_character_base.blend"
DRAFT = "--draft" in sys.argv
OUT = ROOT / "tools/blender/review/main_character_base"
if DRAFT:
    OUT /= "draft"
    FILE = OUT / FILE.name
OUT.mkdir(parents=True, exist_ok=True)
GROUPS = ("REFERENCES","BASE_MESH","ARMATURE","CAMERAS","LIGHTING")
# Sheet coordinates: height measured downwards, depth positive toward front.
# +X is character left, front faces -Y. 1.76 m excludes hair.
U = 1.76 / (586-115)
def world(x, y, depth=0):
    return V((x,-depth,586-y))*U

def link(group, name, data):
    ob = bpy.data.objects.new(name,data)
    bpy.data.collections[group].objects.link(ob)
    return ob

class Cage:
    def __init__(self):
        self.verts=[]
        self.faces=[]

    def vertex(self, p):
        self.verts.append(V(p))
        return len(self.verts)-1

    def row(self, ps):
        return [self.vertex(p) for p in ps]

    def bridge(self, a, b, closed=True, skip=()):
        assert len(a)==len(b)
        for i in range(len(a) if closed else len(a)-1):
            if i in skip:
                continue
            j=(i+1)%len(a)
            self.faces.append((a[i],a[j],b[j],b[i]))

    def cap(self, ring, bump=V((0,0,0)), half=False):
        """Quad grid with a Coons patch interior. Half caps end at the mirror plane."""
        n=len(ring)//(2 if half else 4)
        assert len(ring)==(2*n+1 if half else 4*n) and n%2==0
        start=0 if half else n//2
        w=n//2 if half else n
        def edge(i):
            return ring[(i-start)%len(ring)]
        top=[edge(i) for i in range(w+1)]
        bottom=[edge(2*w+n-i) for i in range(w+1)]
        right=[edge(w+i) for i in range(n+1)]
        p=self.verts
        if half:
            left=[top[0]]+[self.vertex(p[top[0]].lerp(p[bottom[0]],j/n)+
                  bump*sin(pi*j/n)) for j in range(1,n)]+[bottom[0]]
        else:
            left=[edge(-j) for j in range(n+1)]
        last=top
        for j in range(1,n):
            t=j/n
            row=[left[j]]
            for i in range(1,w):
                u=i/w
                along=p[top[i]].lerp(p[bottom[i]],t)
                across=p[left[j]].lerp(p[right[j]],u)
                corners=p[top[0]].lerp(p[top[-1]],u).lerp(
                    p[bottom[0]].lerp(p[bottom[-1]],u),t)
                row.append(self.vertex(along+across-corners+
                    (V((0,0,0)) if half else bump*sin(pi*u)*sin(pi*t))))
            row.append(right[j])
            self.bridge(last,row,False)
            last=row
        self.bridge(last,bottom,False)

    def make(self):
        m=bpy.data.meshes.new("Mannequin | editable half")
        m.from_pydata(self.verts,[],self.faces)
        bm=bmesh.new()
        bm.from_mesh(m)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        if bm.calc_volume(signed=True)<0:
            bmesh.ops.reverse_faces(bm,faces=list(bm.faces))
        for f in bm.faces:
            f.smooth=True
        bm.to_mesh(m)
        bm.free()
        m.update()
        assert not m.validate()
        body=link("BASE_MESH","Base | A-pose",m)
        mirror=body.modifiers.new("Symmetry | X • clip center","MIRROR")
        mirror.use_clip=True
        mirror.use_mirror_merge=True
        mirror.merge_threshold=.0001
        sub=body.modifiers.new("Surface preview | optional","SUBSURF")
        sub.levels=sub.render_levels=1
        sub.show_only_control_edges=True
        return body

def trunk(c):
    # Continuous center seam from the blank cranium to the pelvis.
    # Row fields: height, half-width, front and rear radii, forward offset, lateral rise.
    sections=[
        (118,11,12,13,1,0),(122,17.8,18,20,1,0),(129,22,22,24,1,0),
        (138,23.5,23.8,25,1,0),(146,23.6,24.2,25,1,0),
        (153,23,23.6,24,1.2,0),(160,22,23.6,23,1.5,-1),
        (166,20.7,22.7,21,2,-2),(172,18.9,21.8,18.5,2.3,-3.5),
        (177.5,16.2,20.8,16,2.4,-5.5),(181,13.5,18.4,14.6,2.6,-6.1),
        (182,12.3,14.8,13,1.8,-4),(184,11.9,12.3,12.8,1,-1.5),
        (189,12.2,12.7,13.1,.6,-1),(194,13.3,14,14,0,-1),
        (198,17,16,16,0,-2),(201,24,19,18,0,-3.6),
        (205,33,21,20.3,0,-5.4),(210,37,24,22,.2,-5),
        (216,39,26,23,.5,-4),(222,40,27.4,24,.7,-2),
        (228,39.8,28.2,24,.9,-1),(234,39,28,24,.8,0),
        (241,37,27,23.8,.5,0),(249,35,25.6,23,.2,0),
        (260,32,23.7,22,0,0),(272,30,22.5,21.5,0,0),
        (284,29.8,22.8,21.7,0,0),(295,31,23.4,22.4,0,-1),
        (306,32.7,24,23.8,-.4,-2),(316,34,24,25,-1,-2),
        (326,35.5,23.8,26.4,-1.5,-1.5),(335,36,23.1,27,-1.5,-1),
        (343,36,22.3,26,-1,-2),(349,35.7,21,24,-.7,-2)]
    rows=[]
    for i,(y,w,front,rear,center,rise) in enumerate(sections):
        ps=[]
        for j in range(13):
            a=pi*j/12
            x=w*sin(a) if j not in (0,12) else 0
            d=(front if j<=6 else rear)*cos(a)+center
            h=y+rise*sin(a)**2
            if 3<=i<=10 and j<6:
                d+=2.75*sin(a*2)**2*cos(a)
                h+=min(0,170-y)*.29*(1-cos(a))
            if 17<i<23 and 4<j<8:
                ps.append(None)
            else:
                ps.append(c.vertex(world(x,h,d)))
        if rows:
            c.bridge(rows[-1],ps,False,range(4,8) if 17<i<=23 else ())
        else:
            c.cap(ps,V((0,0,3.2*U)),True)
        rows.append(ps)
    # A rectangular patch opening gives a twenty-edge deltoid ring.
    socket=(rows[17][4:9]+[rows[i][8] for i in range(18,24)]+
            rows[23][4:8][::-1]+[rows[i][4] for i in range(22,17,-1)])
    pelvis=rows[-1]+c.row([world(0,354,-13),world(0,357,-1),world(0,355,10)])
    # Ease the top seam into a rounded, blank cranium.
    for p in c.verts:
        if p.z>=world(0,118)[2]-.00001:
            p.z=world(0,115)[2]-U*3*((p.x/U/11)**2+((p.y/U+1)/12.5)**2)
    return socket,pelvis

def leg(c,last):
    # Match front, outer hip, back and inner seam to the thigh.
    # Support loops flank hip, knee and ankle. A slight knee bend points forward.
    for y,x,w,front,back,d,tilt in [
        (355,18.8,18,20.9,23.3,-1,-1),(361,19.6,18.3,21,22.7,-.5,0),
        (368,20.8,18.6,21.4,22.2,0,0),(380,22.4,18.9,21.8,21.7,.7,0),
        (397,25,17.9,20.3,20,1.4,0),(414,27.3,15.7,17.9,17.6,2,0),
        (427,29.2,13.7,15,15,2.8,0),(434,30.2,13,14.2,14,3.5,0),
        (440,31,12.9,14.6,13.4,3.8,0),(446,31.8,12.5,13.4,13.5,3.1,0),
        (452,32.5,12.5,13,14,2.6,0),(462,33.5,13.6,13.1,16.4,1.4,0),
        (477,35.5,15.2,13.9,18.8,.5,0),(490,37,14.8,13.4,18.4,0,0),
        (507,39,12.5,11.8,15.8,-.3,0),(527,41,10.3,10.6,12.6,-.6,0),
        (540,42.3,9.4,9.8,11,-.4,0),(549,43,9.6,9.8,10.6,0,0),
        (555,43.4,10.3,10.6,11.1,0,.6),(559,43.7,10.9,11.6,12,.2,1.2),
        (563,44,11.4,14,12.9,.5,2.3),(567,44.5,12.1,19,14,.6,3.5),
        (570,45.4,12.8,26,14.7,.7,4.9),(573,46.3,13.6,36,15,.6,3.5),
        (576,47,14,45,15,.5,1.95),(580,47,14.2,47,14.6,.4,1.2),
        (584,47,14,47,14,0,.5),(586,47,13,46,13,0,0),
        (586,47,11.6,43,11,0,0)]:
        points=[]
        for j in range(16):
            a=(j-2)*pi/8
            z=d+cos(a)*(front if cos(a)>0 else back)
            h=y+tilt*cos(a)
            width=w
            xx=x
            if y>=563:
                t=max(0,cos(a))
                xx+=.21*t*front
                width*=1+.33*t
                h-=max(0,-sin(a))**6*max(0,1-abs(y-578)/8)*2.5
            points.append(world(xx+width*sin(a),h,z))
        row=c.row(points)
        c.bridge(last,row)
        last=row
    c.cap(last)


def arm(c,last):
    # Coordinates down the arm. The section normal turns from horizontal
    # at the shoulder into the arm axis, then rolls into the relaxed palm.
    for x,y,d,w,r,angle,roll in [
        (41,220,0,19.7,17.2,5,2),(46,221,0,19.8,18.2,13,2),
        (51,222,0,19,18.1,24,2),(55,223,0,17.6,17.5,36,2),
        (60,225,0,16.4,16.6,45,2.2),(65,231,0,15.1,15.8,49,2.6),
        (70,237,0,14.5,15.2,51,3),(76,245,0,13.4,14.3,52,3.4),
        (81,251,0,11.9,12.4,52,3.7),(84,255,0,11,11.4,52,4),
        (87,259,0,10.6,11.1,52,4.1),(90,263,.6,10.9,11.6,52,4.2),
        (94,268,1.2,11.8,12.7,52,4.3),(99,274,2,12.6,13.6,52,4.5),
        (105,282,3,12,13.1,52,4.7),(112,291,4,10.1,11.2,52,4.8),
        (119,300,5,8.3,9.4,52,4.9),(123,305,5.5,7.8,8.8,52,5),
        (126,309,6,7.6,8.6,52,5)]:
        a=radians(angle)
        points=[]
        for j in range(20):
            b=(j-roll)*pi/10-.49*max(0,min(1,(y-265)/44))
            points.append(world(x+w*cos(b)*sin(a),y-w*cos(b)*cos(a),d-r*sin(b)))
        row=c.row(points)
        c.bridge(last,row)
        last=row
    # Local coordinates are length, back-of-hand height, and palm width.
    def hand(t,h,b):
        h,b=h*cos(.49)+b*sin(.49),b*cos(.49)-h*sin(.49)
        return world(126+.61*t+.793*h,309+.793*t-.61*h,6+.105*t-b)
    palm=[]
    for t,w,r,flatten in [(4,7.3,9,0),(9,7,10.7,.08),(14,6.7,12.4,.18),
                          (19,6,13.1,.45),(23,5.5,13.1,.75),(26,4.8,13,1)]:
        ps=[]
        for j in range(20):
            a=(j-5)*pi/10
            u,v=cos(a),sin(a)
            if j not in (0,10):
                b=((j if j<10 else 20-j)-5)/4
                v+=flatten*(b-v)
                u+=flatten*((1 if j<10 else -1)*(.91-.16*b*b)-u)
            ps.append(hand(t-2.3*flatten*v*v,w*u,r*v))
        row=[None if t==14 and j==19 else c.vertex(p) for j,p in enumerate(ps)]
        c.bridge(last,row,True,(18,19) if t in (14,19) else ())
        if t in (9,14,19):
            palm.append(row)
        last=row
    # Four eight-edge finger loops share the interdigital web.
    knuckles=last
    web=[last[0]]
    for j in (3,5,7):
        p=(c.verts[last[j]]+c.verts[last[20-j]])*.5
        web.append(c.vertex(p))
    web.append(last[10])
    for i,(length,radius) in enumerate([(25.3,3.16),(28,3.26),(26,3.06),(20.7,2.81)]):
        k=1+2*i
        last=knuckles[k:k+3]+[web[i+1]]+knuckles[18-k:21-k]+[web[i]]
        for f,w in [(.12,1.03),(.32,.96),(.44,.95),(.52,.91),(.67,.86),
                    (.76,.85),(.84,.81),(.94,.75),(.99,.6),(1,.36)]:
            t=26+length*f-(2 if i in (0,3) else 0)
            b=(i-1.5)*(6.5+1.05*f)
            h=-3.7*f*f
            row=c.row([hand(t+.21*f*radius*cos(a),h+radius*w*cos(a),
                            b+radius*w*sin(a)) for a in [(j-1)*pi/4 for j in range(8)]])
            c.bridge(last,row)
            last=row
        c.cap(last)
    # Thumb uses an opening cut into the palm, not a detached cylinder.
    a,b,d=palm
    last=a[18:20]+[a[0],b[0],d[0],d[19],d[18],b[18]]
    for t,h,v,r in [(15,-5.6,-14.8,4.25),(17.6,-6.9,-16.5,4.15),
                    (20,-7.8,-18.2,3.94),(22,-8.3,-19.4,3.8),
                    (24,-8.6,-20.3,3.65),(27,-8.9,-21.6,3.4),
                    (30,-9.2,-22.4,3.12),(31.2,-9.4,-22.6,2.5),(31.8,-9.5,-22.7,1.5)]:
        points=[]
        for j in range(8):
            a=(j-1)*pi/4
            turn=radians(46+min(26,(t-15)*1.85))
            side=r*sin(a)
            along=r*sin(turn)*cos(a)
            points.append(hand(t-r*cos(turn)*cos(a),h+.89*side-.45*along,
                               v-.45*side-.89*along))
        row=c.row(points)
        c.bridge(last,row)
        last=row
    c.cap(last)

def skeleton():
    data=bpy.data.armatures.new("Humanoid | rest skeleton")
    rig=link("ARMATURE","Skeleton | unbound",data)
    rig.show_in_front=True
    data.display_type='OCTAHEDRAL'
    data.show_axes=False
    data.use_mirror_x=True
    bpy.context.view_layer.objects.active=rig
    rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    def bone(name,start,end,parent=None,connected=False):
        b=data.edit_bones.new(name)
        b.head=world(*start)
        b.tail=world(*end)
        if parent:
            b.parent=data.edit_bones[parent]
            b.use_connect=connected
        b.use_deform=name!='Root'
        b.align_roll(V((0,1,0)) if abs(b.vector.normalized().z)>.85 else V((0,0,1)))
    bone("Root",(0,586,0),(0,586,32))
    bone("Pelvis",(0,340,0),(0,310,0),"Root")
    bone("Spine",(0,310,0),(0,256,0),"Pelvis",True)
    bone("Chest",(0,256,0),(0,201,0),"Spine",True)
    bone("Neck",(0,201,0),(0,178,0),"Chest",True)
    bone("Head",(0,178,0),(0,121,1),"Neck",True)
    for sign,suffix in [(1,".L"),(-1,".R")]:
        def chain(parent,names,points):
            for i,name in enumerate(names):
                start,end=[(sign*x,y,d) for x,y,d in points[i:i+2]]
                bone(name+suffix,start,end,parent,i>0)
                parent=name+suffix
        chain("Chest",["Clavicle","UpperArm","Forearm","Hand"],
              [(5,205,0),(44,215,0),(87,259,0),(126,309,6),(139.4,326.45,8.3)])
        chain("Pelvis",["Thigh","Shin","Foot","Toes"],
              [(18,338,-1),(31,440,3.8),(43.4,555,0),(52,579,28),(56,581,44)])
    bpy.ops.object.mode_set(mode='OBJECT')
    rig.select_set(False)
    return rig

def references():
    # Extract just the three supplied turnaround panels at native resolution.
    # Keep all image data packed so the project remains usable away from the repo.
    source=bpy.data.images.load(str(SOURCE))
    source.pack()
    w,h=source.size
    assert (w,h)==(1536,1024), "The turnaround sheet dimensions changed"
    pixels=array('f',[0])*(4*w*h)
    source.pixels.foreach_get(pixels)
    def image_empty(name,img,loc,rotation,size):
        ob=link('REFERENCES',name,None)
        ob.empty_display_type='IMAGE'
        ob.data=img
        ob.empty_display_size=size
        ob.location=loc
        ob.rotation_euler=(pi/2,0,rotation)
        ob.empty_image_depth='BACK'
        ob.empty_image_side='FRONT'
        ob.show_empty_image_orthographic=True
        ob.show_empty_image_perspective=False
        ob.show_empty_image_only_axis_aligned=True
        ob.use_empty_image_alpha=True
        ob.color[3]=.52
        ob.hide_select=True
        ob.hide_render=True
        return ob
    sheet=image_empty('00 • Original sheet (hidden)',source,(0,1,.88),0,2.8)
    sheet.hide_viewport=True
    y0,y1=104,590
    for name,x0,x1,cx,angle,offset in [
            ('01 • Front | Num 1',377,547,462,0,(0,.68)),
            ('02 • Left | Ctrl Num 3',549,691,623,-pi/2,(.68,0)),
            ('03 • Back | Ctrl Num 1',695,859,777,pi,(0,-.68))]:
        width=x1-x0
        height=y1-y0
        img=bpy.data.images.new(name,width,height,alpha=True)
        strip=array('f')
        for y in range(h-y1,h-y0):
            start=4*(w*y+x0)
            strip.extend(pixels[start:start+4*width])
        img.pixels.foreach_set(strip)
        img.update()
        img.pack()
        dx=((x0+x1)/2-cx)*U
        loc=(offset[0]+dx*cos(angle),offset[1]+dx*sin(angle),(586-(y0+y1)/2)*U)
        image_empty(name,img,loc,angle,height*U)


def studio(body):
    sc=bpy.context.scene
    sc.unit_settings.system='METRIC'
    sc.render.engine='CYCLES'
    sc.cycles.device='CPU'
    sc.cycles.samples=4 if DRAFT else 12
    sc.cycles.use_denoising=True
    sc.render.resolution_x=1200
    sc.render.resolution_y=1800
    sc.render.resolution_percentage=45 if DRAFT else 100
    sc.render.image_settings.file_format='PNG'
    sc.world=bpy.data.worlds.new('Slate studio')
    sc.world.color=(.055,.069,.094)
    gray=bpy.data.materials.new("Neutral gray clay")
    gray.diffuse_color=(.47,.47,.47,1)
    gray.roughness=.9
    gray.specular_intensity=.18
    shader=gray.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Base Color'].default_value=gray.diffuse_color
    shader.inputs['Roughness'].default_value=.9
    shader.inputs['Specular IOR Level'].default_value=.18
    body.data.materials.append(gray)
    target=V((0,0,.88))
    def aim(ob,pos):
        ob.location=pos
        ob.rotation_euler=(target-ob.location).to_track_quat('-Z','Y').to_euler()
    for name,pos,power,size in [('Key',(-3,-4,4.5),470,3.5),
                               ('Fill',(3,-2,2.3),180,3),
                               ('Rear softbox',(1.5,3,3.5),390,3.2),
                               ('Edge',(-2,2,1.2),125,2)]:
        data=bpy.data.lights.new(name,'AREA')
        data.shape='DISK'
        data.energy=power
        data.size=size
        aim(link("LIGHTING",name,data),pos)
    for name,pos in [('Front',(0,-5,.88)),('Side',(-5,0,.88)),
                     ('Back',(0,5,.88)),('Wireframe',(1.85,-5,1.17))]:
        data=bpy.data.cameras.new(name)
        data.type='ORTHO'
        data.ortho_scale=2.07
        data.lens=55
        aim(link("CAMERAS",name,data),pos)
    sc.camera=bpy.data.objects['Front']
    sc.render.filepath='//../../../tools/blender/review/main_character_base/front.png'

def workspace(body):
    for group in ('CAMERAS','LIGHTING'):
        for ob in bpy.data.collections[group].objects:
            ob.hide_set(True)
    bpy.context.view_layer.objects.active=body
    body.select_set(True)
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            space=area.spaces.active
            space.shading.type='SOLID'
            space.shading.color_type='MATERIAL'
            space.shading.show_cavity=True
            space.shading.cavity_type='WORLD'
            space.overlay.show_floor=False
            space.overlay.show_axis_x=False
            space.overlay.show_axis_y=False
            space.region_3d.view_distance=3.3
            space.region_3d.view_location=(0,0,.88)
            space.region_3d.view_rotation=bpy.data.objects['Front'].rotation_euler.to_quaternion()
            space.region_3d.view_perspective='ORTHO'

def render_views(body):
    # Temporary curves trace the actual mirrored cage, without triangulation
    # or hidden rear edges. Never stored in the modeling file.
    sc=bpy.context.scene
    for name in ('Front','Side','Back','Wireframe'):
        if name=='Wireframe':
            body.modifiers[1].show_viewport=False
            body.modifiers[1].show_render=False
            bpy.context.view_layer.update()
            cage=body.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
            lines=bpy.data.curves.new('Preview lines','CURVE')
            lines.dimensions='3D'
            lines.bevel_depth=.00067
            lines.bevel_resolution=0
            ink=bpy.data.materials.new('Preview graphite')
            sh=ink.node_tree.nodes.get('Principled BSDF')
            sh.inputs['Base Color'].default_value=(.009,.013,.021,1)
            sh.inputs['Specular IOR Level'].default_value=0
            lines.materials.append(ink)
            for edge in cage.edges:
                segment=lines.splines.new('POLY')
                segment.points.add(1)
                for p,i in zip(segment.points,edge.vertices):
                    p.co=(*cage.vertices[i].co,1)
            link('BASE_MESH','Preview only',lines)
        sc.camera=bpy.data.objects[name]
        sc.render.filepath=str(OUT/(name.lower()+'.png'))
        bpy.ops.render.render(write_still=True)

def surface_check(m):
    points=[v.co.copy() for v in m.vertices]
    faces=[tuple(f.vertices) for f in m.polygons]
    tree=BVHTree.FromPolygons(points,faces)
    collisions=[(i,j) for i,j in tree.overlap(tree)
                if i<j and set(faces[i]).isdisjoint(faces[j])]
    assert not collisions,collisions[:10]
    return tree

def validate():
    sc=bpy.context.scene
    assert set(x.name for x in sc.collection.children)==set(GROUPS)
    body=bpy.data.collections['BASE_MESH'].objects[0]
    rig=bpy.data.collections['ARMATURE'].objects[0]
    assert len(sc.objects)==14, len(sc.objects)
    assert len(bpy.data.collections['CAMERAS'].objects)==4
    assert all(o.type=='CAMERA' for o in bpy.data.collections['CAMERAS'].objects)
    assert body.parent is None and not body.vertex_groups and not rig.animation_data
    assert len(rig.data.bones)==22
    assert [m.type for m in body.modifiers]==['MIRROR','SUBSURF']
    assert body.modifiers[0].use_clip and body.modifiers[0].use_mirror_merge
    assert body.modifiers[1].levels==1
    assert all(len(f.vertices)==4 for f in body.data.polygons)
    for ob in bpy.data.collections['REFERENCES'].objects:
        assert ob.data.packed_file and ob.data.size[0]>0,ob.name
    body.modifiers[1].show_viewport=False
    bpy.context.view_layer.update()
    m=body.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    surface_check(m)
    bm=bmesh.new()
    bm.from_mesh(m)
    seen=set()
    todo=[next(iter(bm.verts))]
    while todo:
        v=todo.pop()
        if v not in seen:
            seen.add(v)
            todo.extend(e.other_vert(v) for e in v.link_edges)
    stats=dict(editable_vertices=len(body.data.vertices),editable_quads=len(body.data.polygons),
               mirrored_vertices=len(bm.verts),mirrored_faces=len(bm.faces),
               non_manifold=sum(not e.is_manifold for e in bm.edges),
               wrong_winding=sum(not e.is_contiguous for e in bm.edges),
               disconnected_vertices=len(bm.verts)-len(seen),
               degenerate_faces=sum(f.calc_area()<1e-12 for f in bm.faces),
               volume=bm.calc_volume(signed=True),bones=len(rig.data.bones))
    print('Reopened',stats,flush=True)
    assert stats['volume']>0
    assert all(stats[k]==0 for k in ['non_manifold','wrong_winding','disconnected_vertices','degenerate_faces'])
    assert len(bm.verts)-len(bm.edges)+len(bm.faces)==2
    bm.free()
    body.modifiers[1].show_viewport=True
    bpy.context.view_layer.update()
    m=body.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    tree=surface_check(m)
    # The floor control is deliberately outside the body.
    for bone in rig.data.bones:
        if bone.name=='Root':
            continue
        for t in (0,.25,.5,.75,1):
            p=bone.head_local.lerp(bone.tail_local,t)
            q,n,_,_=tree.find_nearest(p)
            assert (p-q).dot(n)<0,(bone.name,t,tuple(p))
    stats.update(preview_vertices=len(m.vertices),preview_triangles=len(m.loop_triangles),
                 nonadjacent_intersections=0,packed_reference_images=4,interior_bones=21)
    (OUT/'verification.json').write_text(json.dumps(stats,indent=2))
    return body

if __name__=='__main__':
    if '--verify' not in sys.argv:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        for name in GROUPS:
            bpy.context.scene.collection.children.link(bpy.data.collections.new(name))
        cage=Cage()
        socket,pelvis=trunk(cage)
        arm(cage,socket)
        leg(cage,pelvis)
        body=cage.make()
        skeleton()
        references()
        studio(body)
        workspace(body)
        FILE.parent.mkdir(parents=True,exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=str(FILE))
    bpy.ops.wm.open_mainfile(filepath=str(FILE))
    body=validate()
    if '--verify' not in sys.argv:
        if '--check-only' not in sys.argv:
            render_views(body)






