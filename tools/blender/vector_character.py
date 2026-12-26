"""Phase 7.4.4. Landmark cage in the approved sheet's front-view pixel space.
The drawing axes are right, down, toward camera. The standing height is 596 units.
Run from the project root with blender -b --factory-startup --python-exit-code 1 -P tools/blender/vector_character.py
"""
import sys
import json
from pathlib import Path
from math import cos, sin, pi
import bpy
import bmesh
from mathutils import Vector as V

if not bpy.app.background:
    raise RuntimeError("Use background Blender")
base = Path(__file__).resolve().parent
sys.path.insert(0,str(base))
sys.dont_write_bytecode = True
from validate_character import inspect_character
draft = '--draft' in sys.argv
folder = base/'review/character_01_vector'
if draft:
    folder = folder/'study'
source = (folder if draft else base/'sources')/'character_01_vector.blend'
model = (folder if draft else base.parents[1]/'assets/models/characters')/'character_01_vector.glb'
for d in (folder,source.parent,model.parent):
    d.mkdir(exist_ok=True,parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
mat = bpy.data.materials.new('vector_cotton')
mat.use_nodes = True
nt = mat.node_tree
bs = nt.nodes.get('Principled BSDF')
bs.inputs['Roughness'].default_value = .98
bs.inputs['Specular IOR Level'].default_value = 0
vc = nt.nodes.new('ShaderNodeVertexColor')
vc.layer_name = 'Color'
nt.links.new(vc.outputs[0],bs.inputs['Base Color'])
skin = 'E19A67'
shade = 'C67A51'
ivory, bright, piping = 'EDE7E9','FFF9F8','D5CFD9'
blue,deep,tape = '293351','1E2741','8A92AD'
ink = '1B1720'
S = 1.80/596


def mix(a,b,t):
    return tuple(V(a).lerp(V(b),t))


class Cage:
    """Faces share identical landmarks. Color boundaries do not split the cage."""
    def __init__(self,name):
        self.name = name
        self.index = {}
        self.faces = []
        self.colors = []
        self.flat = []
        self.sign = 1

    def id(self,p):
        x,y,d = p
        key = (round(-x*self.sign,4),round(d,4),round(632-y,4))
        return self.index.setdefault(key,len(self.index))

    def face(self,points,color,flat=False):
        idx = list(dict.fromkeys(self.id(p) for p in points))
        if len(idx)<3:
            return
        self.faces.append(idx)
        self.colors.append(color)
        self.flat.append(flat)

    def join(self,a,b,color,flat=False,closed=False):
        assert len(a)==len(b)
        for j in range(len(a) if closed else len(a)-1):
            k=(j+1)%len(a)
            self.face([a[j],a[k],b[k],b[j]],color[j] if isinstance(color,list) else color,flat)

    def finish(self,crease=1.14):
        m=bpy.data.meshes.new(self.name)
        m.from_pydata([V(p)*S for p in self.index],[],self.faces)
        m.update()
        bm=bmesh.new()
        bm.from_mesh(m)
        bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces))
        bm.to_mesh(m)
        bm.free()
        m.update()
        if m.validate():
            raise RuntimeError(self.name+' contains invalid faces')
        m.set_sharp_from_angle(angle=crease)
        m.materials.append(mat)
        attr=m.color_attributes.new(name='Color',type='BYTE_COLOR',domain='CORNER')
        for i,p in enumerate(m.polygons):
            p.use_smooth=not self.flat[i]
            col=[v/255 for v in bytes.fromhex(self.colors[i])]+[1]
            for k in p.loop_indices:
                attr.data[k].color_srgb=col
        # Soften shared ridges inside broad planes without splitting by triangle.
        if self.name in ('Sando','Head_neck','Navy','Shoulder_hand','Shin_instep'):
            m.update()
            normals=[]
            for p in m.polygons:
                a=abs(p.normal.y)
                w={'Sando':.62,'Head_neck':.28,'Navy':.48,'Shoulder_hand':.33,'Shin_instep':.34}[self.name]
                if self.name=='Head_neck' and abs(p.center.x)<.019 and 1.51<p.center.z<1.63:
                    w=.53
                for k in p.loop_indices:
                    normals.append(m.corner_normals[k].vector.lerp(p.normal,w).normalized())
            m.normals_split_custom_set(normals)
        ob=bpy.data.objects.new(self.name,m)
        bpy.context.collection.objects.link(ob)
        return ob


def sando():
    # Tailored front panel. Fold crests sweep from the left waist to the right chest.
    c=Cage('Sando')
    for front in [True,False]:
        f=1 if front else -1
        def pt(x,y,d):
            return (x,y,d*f)
        # The contour nodes on each side seam are shared by front and back.
        def drape(row):
            return [pt(x,y,d) for x,y,d in row]
        if front:
            lines=[
            [(-50,230,0),(-42,232,22),(-28,237,33),(-9,235,39),(12,219,38),(29,217,31),(41,219,22),(50,230,0)],
            [(-48,253,0),(-42,252,19),(-28,251,29),(-4,240,36),(11,225,37),(25,244,33),(39,250,22),(48,253,0)],
            [(-45,277,0),(-39,277,18),(-26,269,29),(-4,252,36),(10,232,38),(18,256,35),(39,267,20),(45,277,0)],
            [(-46,288,0),(-41,289,19),(-26,282,30),(-2,260,36),(9,243,36),(13,269,34),(39,279,20),(46,288,0)],
            [(-51,296,0),(-42,293,19),(-21,293,31),(0,278,36),(9,262,37),(23,281,31),(40,288,21),(51,296,0)],
            [(-49,301,0),(-39,302,23),(-16,299,36),(4,289,38),(17,276,34),(29,286,29),(42,292,21),(49,301,0)],
            [(-53,312,0),(-42,309,19),(-19,307,33),(5,301,36),(29,290,30),(39,295,24),(45,302,18),(53,312,0)],
            [(-54,318,0),(-44,319,23),(-24,320,34),(1,317,39),(26,311,34),(38,307,27),(46,312,20),(54,318,0)]]
        else:
            lines=[
            [(-50,230,0),(-41,231,23),(-29,224,29),(-10,212,36),(8,214,36),(28,226,30),(41,232,21),(50,230,0)],
            [(-48,253,0),(-38,256,21),(-22,252,30),(-6,245,34),(14,229,35),(28,240,29),(40,246,22),(48,253,0)],
            [(-45,277,0),(-39,273,16),(-24,265,28),(1,262,34),(20,254,30),(28,249,26),(39,269,19),(45,277,0)],
            [(-46,288,0),(-41,287,20),(-25,281,29),(3,283,34),(18,270,32),(29,264,27),(40,280,21),(46,288,0)],
            [(-51,296,0),(-41,292,20),(-25,290,31),(2,296,36),(21,281,30),(34,278,26),(43,291,19),(51,296,0)],
            [(-49,301,0),(-40,298,20),(-22,296,31),(0,304,35),(24,291,32),(34,287,27),(44,295,20),(49,301,0)],
            [(-53,312,0),(-42,306,24),(-21,303,34),(2,310,37),(22,303,34),(34,300,29),(45,305,22),(53,312,0)],
            [(-54,318,0),(-44,315,24),(-24,313,34),(1,318,38),(26,312,34),(38,310,28),(46,311,21),(54,318,0)]]
        rows=[drape(l) for l in lines]
        for k,(a,b) in enumerate(zip(rows,rows[1:])):
            cols=[ivory]*7
            # Shape the value change with depth rather than painting row stripes.
            c.join(a,b,cols)
        hem=drape([(-55,321,0),(-46,322,24),(-25,324,36),(0,325,40),(24,324,36),(39,323,29),(47,322,22),(55,321,0)])
        lip=[(x*1.02,y+7,d*1.02) for x,y,d in hem]
        c.join(rows[-1],hem,ivory)
        c.join(hem,lip,bright)
        c.join(lip,[(x*.946,y-1,d*.94) for x,y,d in lip],piping,True)
        # Shaped yoke made of pairs of front/back straps, joined over the shoulder.
        for side in (-1,1):
            def strip(seq):
                return [pt(x*side,y,z) for x,y,z in seq]
            start=[pt(0,228 if front else 213,39 if front else 36)]
            start+=list(reversed(rows[0][:4])) if side<0 else rows[0][4:]
            if front:
                breast=strip([(0,209,40),(15,206,39),(29,201,34),(38,200,28),(42,201,25)])
                inner=strip([(0,196,37),(15,193,35),(26,184,31),(31,165,0),(43,169,0)])
                binding=strip([(0,201,39),(17,197,37),(30,186,30),(34,166,0),(43,169,0)])
                high=strip([(0,205,40),(19,201,38),(32,190,31),(36,175,25),(42,177,22)])
            else:
                breast=strip([(0,197,36),(16,197,34),(29,195,31),(38,199,26),(42,201,24)])
                inner=strip([(0,177,26),(15,175,25),(25,171,21),(31,165,0),(43,169,0)])
                binding=strip([(0,181,28),(16,179,27),(27,175,24),(34,166,0),(43,169,0)])
                high=strip([(0,187,34),(17,186,32),(31,183,26),(36,175,22),(42,177,22)])
            c.join(inner[:4],binding[:4],bright)
            c.join(binding,high,['E2DCE0','E2DCE0',ivory,ivory])
            c.join(high,breast,ivory)
            c.join(breast,start,ivory)
            opening=[start[-1],breast[-1],high[-1],inner[-1]]
            c.join(opening,[(x+side*2.6,y,d*.91) for x,y,d in opening],bright)
        c.face([rows[0][3],start[0],rows[0][4]],ivory)
    c.finish()


def limbs():
    # Explicit near/far silhouette, ridge and valley landmarks, no circular sections.
    for sign in (-1,1):
        c=Cage('Shoulder_hand')
        c.sign=sign
        paths=[
        [(28,174,0),(40,171,10),(48,171,11),(55,174,9),(60,177,0)],
        [(32,201,0),(39,195,15),(54,186,20),(64,186,16),(68,186,0)],
        [(42,218,0),(47,210,16),(56,204,22),(71,205,15),(76,202,0)],
        [(50,228,0),(52,221,13),(60,214,20),(73,218,14),(78,215,0)],
        [(58,242,0),(59,242,13),(68,238,17),(79,241,13),(84,234,0)],
        [(64,252,-2),(65,256,11),(74,252,13),(85,248,11),(87,246,0)],
        [(68,264,-3),(72,265,9),(78,258,11),(86,255,9),(91,254,-1)],
        [(71,274,-3),(75,274,9),(82,268,13),(92,264,10),(96,262,0)],
        [(78,289,-2),(82,289,12),(92,278,16),(98,270,10),(100,267,1)],
        [(88,304,0),(92,304,11),(99,298,15),(104,290,10),(106,288,2)],
        [(98,325,3),(100,322,10),(106,318,14),(111,316,11),(114,313,4)],
        [(99,332,5),(101,330,12),(107,329,16),(113,326,13),(116,325,5)],
        [(99,343,7),(102,344,16),(112,344,18),(118,343,11),(119,340,4)],
        [(106,353,6),(108,355,14),(114,357,16),(120,356,12),(121,355,5)]]
        # Rear highlights track the triceps and the point of the elbow.
        shifts=[(0,1,0),(1,2,-1),(2,3,-3),(2,5,-3),(2,1,-3),
                (2,2,-5),(1,4,-6),(0,4,-4),(-1,6,-3),(-1,4,1),
                (0,1,6),(0,1,9),(0,1,9),(0,1,9)]
        rows=[]
        for row,(sx,sy,dz) in zip(paths,shifts):
            rows.append(row+[(x+sx,y+sy,dz-z) for x,y,z in row[-2:0:-1]])
        for i,(a,b) in enumerate(zip(rows,rows[1:])):
            colors=[skin]*8
            c.join(a,b,colors,closed=True)
        c.face(rows[0],skin)
        c.face(rows[-1],skin)
        def digit(path,r):
            prev=None
            for (x,y,z),w in zip(path,[1,.98,.87,.79,.48]):
                a=r*w
                row=[(x-a,y,z),(x-.65*a,y,z+a*.83),(x+.59*a,y,z+a*.93),
                     (x+a,y,z),(x+.51*a,y,z-a*.8),(x-.65*a,y,z-a*.77)]
                if prev:
                    c.join(prev,row,skin,closed=True)
                else:
                    c.face(row,skin)
                prev=row
            c.face(row,skin)
        for i,(x,y,z,l) in enumerate([(111,352,13,28),(115,353,8,32),(117,353,3,29),(116,351,-2,23)]):
            digit([(x,y,z),(x+1.51,y+l*.33,z),(x+1.8,y+l*.66,z+.33),
                   (x-3.5,y+l*.91,z+1),(x-6,y+l,z+1.5)],3.14-i*.21)
        digit([(106,338,10),(102,344,14),(97,350,16),(96,357,15),(97,360,14)],4.72)
        c.finish()
        c=Cage('Shin_instep')
        c.sign=sign
        # Each tuple runs from the medial edge across the tibia to the outer calf.
        rows=[
        [(27,438,0),(30,437,15),(43,436,22),(58,436,16),(62,438,0),(58,440,-15),(45,440,-18),(30,439,-15)],
        [(28,454,0),(30,454,14),(42,452,22),(57,452,14),(61,453,0),(57,451,-13),(44,454,-18),(32,454,-14)],
        [(29,465,1),(32,465,15),(42,464,21),(54,468,14),(59,466,1),(55,465,-12),(44,465,-17),(32,464,-12)],
        [(28,479,0),(32,477,13),(43,473,18),(54,476,12),(61,477,0),(56,478,-14),(45,476,-18),(32,478,-15)],
        [(26,495,-5),(31,498,11),(44,493,15),(57,492,11),(65,492,-2),(60,491,-18),(47,493,-25),(31,498,-18)],
        [(28,513,-6),(34,516,8),(47,510,14),(60,512,8),(66,506,-2),(61,510,-19),(46,514,-24),(32,518,-16)],
        [(35,536,-4),(40,538,7),(50,541,13),(60,540,7),(64,536,-1),(60,536,-14),(48,539,-17),(39,540,-12)],
        [(40,570,-3),(43,570,7),(51,570,12),(58,571,8),(62,569,0),(58,569,-10),(51,571,-13),(43,571,-10)],
        [(40,588,0),(43,584,10),(51,585,14),(60,585,10),(64,587,0),(60,586,-11),(52,588,-13),(43,587,-10)],
        [(39,600,1),(43,595,15),(53,594,20),(62,594,14),(65,597,1),(62,598,-11),(52,599,-16),(43,596,-11)],
        [(40,614,12),(44,607,29),(56,604,35),(69,607,25),(68,611,6),(64,613,-12),(53,612,-18),(43,613,-12)],
        [(39,621,28),(44,618,45),(61,616,49),(79,619,35),(70,620,9),(65,624,-14),(54,625,-18),(42,624,-11)],
        [(40,626,32),(45,624,49),(62,623,52),(81,625,38),(72,627,11),(65,631,-14),(54,631,-18),(43,631,-11)],
        [(41,631,33),(46,632,48),(62,632,51),(80,632,38),(70,631,11),(63,632,-13),(53,632,-16),(43,632,-10)]]
        for a,b in zip(rows,rows[1:]):
            c.join(a,b,skin,closed=True)
        c.face(rows[0],skin)
        c.face(rows[-1],skin)
        for x,z,w,l in [(49,46,4.95,16),(58,46,4.25,16),(66,44,3.63,14),(73,41,3.34,12),(78,37,3.06,10)]:
            prev=None
            for t,h,b in [(0,617,.88),(.53,619,1),(.86,621,.94),(1,624,.62)]:
                u=x+3*t
                row=[(u+w*b*i,y,z+l*t) for i,y in [(-1,627),(-.68,h),(.63,h),(.97,627),(.67,631.9),(-.7,631.9)]]
                if prev:
                    c.join(prev,row,skin,closed=True)
                else:
                    c.face(row,skin)
                prev=row
            c.face(row,skin)
        c.finish()


def shorts():
    c=Cage('Navy')
    for side in (-1,1):
        c.sign=side
        # Inner seam flows from the fly down to the inset hem.
        for front in (True,False):
            f=1 if front else -1
            rows=[
            [(0,317,29),(12,317,31),(39,316,21),(45,316,15),(48,316,11),(49,316,7),(50,316,4),(50,316,0)],
            [(0,337,34),(10,339,36),(41,338,23),(49,338,16),(51,338,12),(52,338,8),(53,338,5),(54,338,0)],
            [(0,353,31),(8,357,34),(39,349,29),(51,350,17),(53,350,13),(54,350,9),(56,350,5),(57,350,0)],
            [(0,370,0),(14,366,23),(37,360,31),(54,364,17),(55,364,13),(56,364,9),(58,364,5),(59,364,0)],
            [(4,393,0),(12,384,23),(39,388,34),(56,384,18),(58,384,14),(60,384,10),(61,384,6),(62,384,0)],
            [(6,428,0),(13,426,21),(42,432,32),(62,416,20),(63,416,15),(65,416,10),(66,416,6),(67,416,0)],
            [(6,454,0),(14,456,23),(43,457,34),(67,451,21),(69,451,16),(70,451,10),(72,451,5),(73,451,0)],
            [(6,460,0),(14,462,23),(43,463,34),(67,457,21),(69,457,16),(70,457,10),(72,457,5),(73,457,0)]]
            rows=[[(x,y,f*d) for x,y,d in row] for row in rows]
            for i,(a,b) in enumerate(zip(rows,rows[1:])):
                cols=[blue,blue,blue,tape,blue,tape,blue]
                if i==2:
                    cols[0:2]=[deep,'222C48']
                if i==6:
                    cols[:3]=['222C48']*3
                c.join(a,b,cols)
            c.join(rows[-1],[(x*.96,y-3,d*.94) for x,y,d in rows[-1]],deep,True)
    c.finish(.99)


# Head landmarks use the larger portrait panel rather than the small turnaround.
def portrait(x,y,d):
    return x*.383,36+(y-17)*.383,d*.383


def skull():
    c=Cage('Head_neck')
    # Nose bridge, cheek, orbital rim and jaw landmarks. Each cheek column
    # changes direction at the socket and turns behind the ear.
    rows=[
    [(0,87,64),(15,87,71),(26,86,69),(48,90,57),(60,96,45),(68,103,24),(70,109,0),(58,111,-55),(30,106,-76),(0,101,-81)],
    [(0,157,87),(13,159,87),(31,154,83),(57,153,74),(71,157,59),(80,166,34),(84,176,-1),(74,164,-61),(39,153,-88),(0,150,-95)],
    [(0,192,89),(13,191,89),(31,186,87),(58,179,80),(72,184,67),(78,191,49),(84,199,2),(76,195,-59),(39,193,-91),(0,190,-95)],
    [(0,210,92),(11,211,82),(32,205,81),(55,199,78),(70,202,65),(75,205,49),(81,218,5),(74,214,-60),(39,211,-88),(0,210,-94)],
    [(0,222,96),(11,224,84),(27,223,84),(51,221,81),(67,215,68),(75,211,52),(79,230,4),(73,230,-57),(37,233,-84),(0,234,-90)],
    [(0,241,107),(12,241,90),(23,234,86),(48,233,80),(64,225,72),(73,222,57),(77,244,7),(70,247,-49),(37,245,-78),(0,246,-80)],
    [(0,246,107),(14,247,93),(28,248,83),(43,249,78),(63,237,68),(72,232,54),(75,253,13),(66,258,-48),(38,257,-71),(0,256,-75)],
    [(0,254,91),(12,251,88),(22,257,83),(42,262,77),(62,255,64),(70,248,53),(71,261,19),(60,265,-41),(36,266,-62),(0,268,-65)],
    [(0,268,89),(12,267,88),(24,269,84),(42,276,75),(61,271,60),(68,261,50),(68,268,22),(56,272,-39),(33,274,-56),(0,274,-58)],
    [(0,275,90),(12,275,89),(26,276,83),(38,288,74),(57,282,60),(65,277,48),(64,275,24),(51,281,-32),(30,283,-49),(0,284,-52)],
    [(0,288,86),(12,289,85),(23,291,81),(32,301,72),(45,294,58),(55,286,44),(58,282,22),(47,289,-28),(29,291,-46),(0,293,-49)],
    [(0,309,86),(11,309,85),(19,310,79),(23,311,69),(32,306,53),(46,297,38),(51,292,21),(42,296,-26),(27,298,-43),(0,299,-48)],
    [(0,314,80),(10,314,79),(17,314,74),(22,314,66),(31,310,52),(42,302,36),(49,296,20),(43,302,-25),(28,303,-43),(0,303,-47)]]
    chin=[[portrait(*p) for p in row] for row in rows]
    neck=[
    [(0,152,20),(3.9,152,19.8),(7,152,19),(10,152,16),(13,151,13),(16,149,9),(17.4,148,4),(17,151,-8),(10,152,-15),(0,153,-16)],
    [(0,163,18),(4,165,18),(7,162,17),(10,158,17),(13,156,14),(17,155,10),(18,154,5),(19,156,-8),(11,156,-15),(0,157,-17)],
    [(0,179,23),(6,175,21),(10,169,19),(14,165,16),(17,163,14),(20,164,10),(22,164,2),(20,164,-9),(14,161,-17),(0,162,-19)],
    [(0,190,31),(11,185,29),(18,179,25),(24,176,16),(30,175,11),(37,174,7),(44,176,0),(36,175,-8),(20,173,-14),(0,171,-21)],
    [(0,211,35),(9,208,33),(16,203,31),(24,201,26),(29,201,21),(37,200,16),(46,195,0),(38,198,-15),(19,194,-25),(0,194,-30)],
    [(0,228,33),(9,228,32),(14,228,30),(20,228,28),(29,228,23),(36,226,17),(45,223,0),(36,225,-16),(20,225,-24),(0,225,-32)]]
    for sign in (1,-1):
        c.sign=sign
        path=chin+neck
        for i,(a,b) in enumerate(zip(path,path[1:])):
            colors=[skin]*9
            if i==6:
                colors[0]='B76A43'
            if i==12:
                colors[:5]=['B96A44']*5
            c.join(a,b,colors)
    ob=c.finish(1.1)
    bpy.context.view_layer.update()
    return ob


def features(head):
    c=Cage('Expression')
    def project(x,y,lift):
        px,py,_=portrait(x,y,0)
        hit,p,n,i=head.ray_cast((-px*S,.4,(632-py)*S),(0,-1,0))
        if not hit:
            raise ValueError((x,y))
        return px,py,p.y/S+lift
    def ribbon(points,col,h):
        path=[V(a).lerp(V(b),j/2) for a,b in zip(points,points[1:]) for j in range(2)]+[points[-1]]
        c.join([project(x,y-w,h) for x,y,w in path],[project(x,y+w,h) for x,y,w in path],col)
    ribbon([(-25,272,.19),(-13,270.5,1.46),(0,270,1.32),(14,270.36,1.47),(25,272,1)],'612F22',.43)
    ribbon([(-13,280,.07),(-5,282,3),(6,282,3.1),(14,280,.09)],'BF7248',.35)
    for sign in (-1,1):
        c.sign=sign
        ribbon([(4,251,.29),(8,249.9,1.05),(13,249,.04)],'8E482E',.45)
        ribbon([(12,191.8,5.6),(17,190,6.5),(45,183.8,7.7),(56,184.6,6.7),(68,191,1.2)],'211921',.96)
        # Both eye outlines share the same curved plane. Irises are bounded by the lids.
        def eye(x,y,h):
            return portrait(x,y,91-.00415*(x-19)**2+h)
        top=[(17,217),(22,209),(29,204.5),(38,202),(46,201),(56,202),(64,205)]
        bottom=[(17,217),(22,219),(29,220.5),(38,221),(46,220),(56,216),(64,205)]
        c.join([eye(x,y,0) for x,y in top],[eye(x,y,0) for x,y in bottom],'FFF1E3')
        def disk(x,y,r,col,h):
            c.face([eye(x+r*cos(i*pi/8),y+r*sin(i*pi/8),h) for i in range(16)],col,True)
        disk(38,210.9,10.36,'321D1C',1.16)
        disk(38,211.4,8.62,'794027',1.71)
        disk(38,209.3,6.42,'201821',2.18)
        disk(38-4*sign,207.9,1.81,'FFFDF1',2.66)
        c.join([eye(x,y,2.86) for x,y in top],
               [eye(x,y-w,2.83) for (x,y),w in zip(top,[.34,3.2,4.36,4.65,4.2,3.2,1.5])],'17131B')
        c.join([eye(x,y,1.42) for x,y in bottom],
               [eye(x,y+w,1.32) for (x,y),w in zip(bottom,[.11,.4,.57,.8,1.07,1.5,.87])],'6F3927')
        # Helix and concha.
        outer=[(70,218,31),(83,202,25),(91,205,18),(96,217,16),(94,237,14),(79,254,20),(67,251,28)]
        inner=[(74,220,32),(82,212,31),(87,214,26),(90,220,24),(88,232,25),(79,245,28),(73,245,32)]
        c.join([portrait(*p) for p in outer],[portrait(*p) for p in inner],skin,closed=True)
        c.face([portrait(*p) for p in inner],'AF5E3A')
        c.join([portrait(*p) for p in outer],[portrait(x-3,y,-1) for x,y,d in outer],skin,closed=True)
        c.face([portrait(x-3,y,-1) for x,y,d in outer],shade)
    c.finish()


def coiffure():
    c=Cage('Swept_hair')
    def panel(points,col):
        c.face([portrait(*p) for p in points],col,True)
    # Explicit creases from the crown part to the tapered ends.
    def lock(upper,ridge,lower,colors,depth=10):
        top,mid,low=[[portrait(*p) for p in path] for path in (upper,ridge,lower)]
        base=[portrait(x,y,z-depth if i+1<len(ridge) else z) for i,(x,y,z) in enumerate(ridge)]
        c.join(top,mid,colors[0],True)
        c.join(mid,low,colors[1],True)
        c.join(low,base,'17151E',True)
        c.join(base,top,'201E27',True)
        for i in [0,-1]:
            c.face([top[i],mid[i],low[i],base[i]],colors[1],True)
    for sign in (1,-1):
        c.sign=sign
        a=[(0,146,70),(55,145,62),(78,160,54),(84,186,26),(86,201,5),(76,246,-20),(53,272,-37),(0,290,-48)]
        b=[(0,81,70),(47,85,67),(89,106,42),(102,141,22),(103,166,-22),(91,211,-60),(58,251,-72),(0,280,-64)]
        d=[(0,35,12),(44,45,25),(78,62,13),(102,91,-7),(111,120,-52),(93,161,-94),(62,214,-104),(0,249,-90)]
        e=[(0,43,-48),(29,48,-64),(47,55,-80),(58,88,-103),(66,119,-111),(58,163,-119),(36,201,-117),(0,225,-109)]
        for path,nxt,col in [(a,b,'201C25'),(b,d,'25232D'),(d,e,'282530')]:
            c.join([portrait(*p) for p in path],[portrait(*p) for p in nxt],col,True)
        center=[(0,43,-48),(0,48,-71),(0,55,-91),(0,88,-110),(0,119,-119),
                (0,163,-124),(0,201,-117),(0,225,-109)]
        c.join([portrait(*p) for p in e],[portrait(*p) for p in center],'211E29',True)
        lock([(8,48,-41),(59,55,-73),(102,88,-50),(121,136,-25)],
             [(9,61,-73),(51,78,-108),(95,108,-80),(121,136,-25)],
             [(0,79,-79),(41,108,-110),(76,136,-88),(121,136,-25)],('38343F','211F29'),-14)
        lock([(56,90,-78),(85,110,-82),(95,139,-68),(45,237,-76)],
             [(36,98,-106),(62,140,-120),(68,166,-105),(45,237,-76)],
             [(14,113,-103),(32,157,-128),(45,190,-110),(45,237,-76)],('292632','1C1923'),-15)
    c.sign=1
    lock([(-50,76,-72),(-26,42,-73),(0,37,-36)],[(0,122,-134),(0,67,-112),(0,37,-36)],
         [(49,80,-75),(28,46,-71),(0,37,-36)],('32303B','26232F'),-17)
    lock([(56,64,65),(70,70,66),(96,74,31),(108,108,-8)],
         [(47,77,83),(74,87,81),(98,92,43),(108,108,-8)],
         [(45,105,86),(72,109,67),(95,114,35),(108,108,-8)],('37333F','1D1C25'))
    lock([(61,89,81),(91,90,62),(112,105,40),(116,165,15)],
         [(57,113,93),(87,121,86),(106,139,57),(116,165,15)],
         [(49,130,78),(71,146,65),(79,187,42),(116,165,15)],('312E3A','1B1924'))
    lock([(51,87,82),(63,125,98),(76,156,76),(77,207,19)],
         [(45,107,99),(58,142,94),(72,175,71),(77,207,19)],
         [(46,126,74),(54,150,74),(68,172,57),(77,207,19)],('24202A','17151D'))
    lock([(-24,88,66),(-67,97,70),(-101,123,34),(-69,239,20)],
         [(-33,117,85),(-69,137,83),(-88,169,59),(-69,239,20)],
         [(-5,143,79),(-56,167,81),(-71,192,58),(-69,239,20)],('24232B','191721'))
    lock([(51,84,91),(23,84,122),(-23,125,120),(-14,186,104)],
         [(61,95,93),(31,121,135),(-3,156,122),(-14,186,104)],
         [(62,120,83),(46,142,100),(6,167,101),(-14,186,104)],('312D38','1E1C26'))
    lock([(51,61,84),(-9,71,95),(-84,114,74),(-132,175,28)],
         [(56,78,103),(-9,104,127),(-74,151,99),(-132,175,28)],
         [(43,99,106),(-21,144,109),(-69,181,78),(-132,175,28)],('393440','211E29'))
    lock([(53,59,84),(-7,42,79),(-60,62,62),(-134,117,12)],
         [(52,63,116),(-11,68,127),(-73,103,97),(-134,117,12)],
         [(40,76,107),(-10,94,125),(-83,143,86),(-134,117,12)],('45404B','2B2834'))
    lock([(67,94,73),(55,44,62),(14,17,26),(-95,46,4)],
         [(65,106,89),(41,53,95),(10,29,64),(-95,46,4)],
         [(48,99,81),(13,64,75),(-42,66,47),(-95,46,4)],('49434E','272430'))
    c.finish()


sando()
limbs()
shorts()
features(skull())
coiffure()

review=folder
for area in bpy.context.screen.areas:
    if area.type == 'VIEW_3D':
        view = area.spaces.active
        view.shading.color_type = 'VERTEX'
        view.overlay.show_overlays = False
        view.region_3d.view_location = (0,0,.9)
        view.region_3d.view_distance = 3.4
        view.region_3d.view_rotation = V((.39,-1,-.05)).to_track_quat('-Z','Y')
# Record editable edges before glTF triangulation for a true cage preview.
cage = []
topology = {}
for ob in bpy.context.scene.objects:
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bad = sum(len(e.link_faces)>2 for e in bm.edges)
    reversed_edges = sum(e.is_manifold and not e.is_contiguous for e in bm.edges)
    topology[ob.name] = dict(quads=sum(len(f.verts)==4 for f in bm.faces),
        boundary=sum(e.is_boundary for e in bm.edges),overused_edges=bad,
        inconsistent_winding=reversed_edges)
    cage.extend([(e.verts[0].co.copy(),e.verts[1].co.copy()) for e in bm.edges])
    bm.free()
(review/'topology.json').write_text(json.dumps(topology,indent=2))
print('Topology',topology)
bpy.ops.wm.save_as_mainfile(filepath=str(source))
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = bpy.context.scene.objects['Head_neck']
bpy.ops.object.join()
obj = bpy.context.object
obj.name = 'character_01_vector'
print('Source triangles',sum(len(p.vertices)-2 for p in obj.data.polygons))
bpy.ops.export_scene.gltf(filepath=str(model),export_format='GLB',export_yup=True)
flat_count = sum(not p.use_smooth for p in obj.data.polygons)
smooth_count = len(obj.data.polygons) - flat_count
report = inspect_character(model)
report.pop('within_3000_to_6000')
report['within_target'] = 8000 <= report['triangles'] <= 12000
report['within_12000'] = 0 < report['triangles'] <= 12000
report['file'] = model.relative_to(base.parents[1]).as_posix()
report['source_flat_faces'] = flat_count
report['source_smooth_faces'] = smooth_count
report['blender'] = bpy.app.version_string
print(report)
(review/'validation.json').write_text(json.dumps(report,indent=2))
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 4 if draft else 12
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
scene.view_settings.exposure = -.12
world = bpy.data.worlds.new('studio')
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get('Background')
bg.inputs[0].default_value = (.45,.44,.52,1)
bg.inputs[1].default_value = .83
ray = world.node_tree.nodes.new('ShaderNodeLightPath')
mix = world.node_tree.nodes.new('ShaderNodeMixRGB')
mix.inputs[1].default_value = (.45,.44,.52,1)
mix.inputs[2].default_value = (.034,.036,.052,1)
world.node_tree.links.new(ray.outputs[0],mix.inputs[0])
world.node_tree.links.new(mix.outputs[0],bg.inputs[0])
for loc,power in [((-2,-3,4),245),((2,3,4),225),((-3,2,2),38)]:
    bpy.ops.object.light_add(type='AREA',location=loc)
    light = bpy.context.object
    light.data.energy = power
    light.data.size = 2.65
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


if '--body-only' not in sys.argv:
    render('face',-.32,1.578,.492)
render('three_quarter',-.655)
render('front',0)
render('side',pi/2)
render('back',pi)

# Render-only material and line overlays. Neither is saved to BLEND or GLB.
clay = bpy.data.materials.new('unglazed_clay')
clay.use_nodes = True
bs = clay.node_tree.nodes.get('Principled BSDF')
bs.inputs['Base Color'].default_value = (.55,.491,.454,1)
bs.inputs['Roughness'].default_value = 1
bs.inputs['Specular IOR Level'].default_value = .05
for ob in scene.objects:
    if ob.type == 'MESH':
        ob.data.materials[0] = clay
render('clay',-.655)
