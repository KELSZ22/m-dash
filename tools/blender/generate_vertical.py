"""Build the fictional Sampaguita block. Run with Blender from the project root."""
import bpy
import json
import sys
import math
import random
from mathutils import Vector, Matrix
from pathlib import Path
from itertools import combinations

ROOT = Path.cwd()
ASSETS = ROOT / "assets/models/vertical"
SOURCE = ROOT / "tools/blender/sources/vertical"
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
library = bpy.data.collections.new("Independent modules")
scene.collection.children.link(library)
city = bpy.data.collections.new("Sampaguita | assembled")
scene.collection.children.link(city)

# Palette UV islands are shared by matching painted parts. A wide gutter keeps
# neighboring swatches separate through the first mip levels.
swatches = """
ink:25253a frame:303647 glass:365368 sky:598799 ice:87b9be light:ffeacc cream:f7d6a1 plaster:e6c6a7
white:fff4d9 floor:b89f8d patch:c1a891 line:a58e81 base:635761 grey:878088 shade:695966 concrete:a59691
red:c74232 brick:963f33 rust:ac533b clay:e37443 melon:f59561 sun:ffc04e ochre:d78835 yellow:ffdc71
teal:31867f mint:73bba1 jade:318d70 aqua:4eafb0 sea:30687a azure:428fab navy:334d72 lilac:9e8baa
wine:853847 pink:df796b peach:f6a783 butter:f4ce79 sage:a8c395 pool:86c7cc smoke:94a4ae blue:507aa3
bark:795042 wood:ac694a cane:cf8f5e bronze:664435 forest:155452 leaf:36835b lime:88b64e tips:c7d657
silver:b5c7cc asphalt:554f5b walk:b49c89 curb:e6c5a2 tire:252339 chrome:d7ded9 violet:645483 salmon:ea6256
dawn:f4be94 paper:eae0cc zinc:738793 plum:553f54 dusk:767999 marine:327990 viridian:276962 mango:efa33e
"""
colors = dict(pair.split(":") for pair in swatches.split())
lookup = {name: i for i, name in enumerate(colors)}
image = bpy.data.images.new("Sampaguita paint", width=256, height=256)
rng = random.Random(3491)
pixels = []
for y in range(256):
    for x in range(256):
        hexcode = list(colors.values())[x // 32 + y // 32 * 8]
        f = .974 + .026 * ((y % 32) / 31) + rng.uniform(-.009, .009)
        pixels.extend([min(1, v * f / 255) for v in bytes.fromhex(hexcode)] + [1])
image.pixels.foreach_set(pixels)
image.pack()
paint = bpy.data.materials.new("Sampaguita • painted masonry")
paint.use_nodes = True
nodes = paint.node_tree.nodes
bsdf = nodes.get("Principled BSDF")
bsdf.inputs["Roughness"].default_value = .86
tex = nodes.new('ShaderNodeTexImage')
tex.image = image
paint.node_tree.links.new(tex.outputs[0], bsdf.inputs["Base Color"])

modules = {}
manifest = {"buildings": {}, "placements": []}
V = Vector
TAU = math.tau


class Mesh:
    def __init__(self):
        self.verts, self.faces, self.inks = [], [], []
        self.space = Matrix.Identity(4)

    def add(self, vertices, faces, color):
        n = len(self.verts)
        self.verts.extend(self.space @ V(p) for p in vertices)
        self.faces.extend(tuple(i + n for i in f) for f in faces)
        self.inks.extend([color] * len(faces))

    def prism(self, outline, z, height, color):
        n = len(outline)
        points = [(x, y, level) for level in (z, z + height) for x, y in outline]
        fs = [tuple(reversed(range(n))), tuple(range(n, 2*n))]
        fs += [(i, (i+1)%n, n+(i+1)%n, n+i) for i in range(n)]
        self.add(points, fs, color)

    def box(self, x, y, z, w, d, h, color, cut=0):
        a, b = w/2, d/2
        c = min(cut, a*.85, b*.85)
        corners = [(-a,-b),(a,-b),(a,b),(-a,b)] if not cut else [
            (-a+c,-b),(a-c,-b),(a,-b+c),(a,b-c),(a-c,b),(-a+c,b),(-a,b-c),(-a,-b+c)]
        self.prism([(x+i, y+j) for i,j in corners], z-h/2, h, color)

    def rod(self, a, b, radius, color, sides=8, tip=None):
        a, b = V(a), V(b)
        axis = (b-a).normalized()
        u = axis.orthogonal().normalized()
        v = axis.cross(u)
        points = []
        for end,r in ((a,radius),(b,tip if tip is not None else radius)):
            for i in range(sides):
                angle = TAU * i / sides
                points.append(end + r * (math.cos(angle)*u + math.sin(angle)*v))
        fs = [tuple(reversed(range(sides))), tuple(range(sides, 2*sides))]
        fs += [(i,(i+1)%sides,sides+(i+1)%sides,sides+i) for i in range(sides)]
        self.add(points, fs, color)

    def sign(self, word, at, width, color):
        font = bpy.data.curves.new(word, 'FONT')
        font.body = word
        font.align_x = 'CENTER'
        font.align_y = 'CENTER'
        font.resolution_u = 2
        font.extrude = .012
        obj = bpy.data.objects.new(word, font)
        library.objects.link(obj)
        graph = bpy.context.evaluated_depsgraph_get()
        surface = obj.evaluated_get(graph).to_mesh()
        scale = min(.66, width / max(.1, obj.dimensions.x))
        self.add([V(at) + V((v.co.x, -v.co.z, v.co.y))*scale for v in surface.vertices],
                 [p.vertices[:] for p in surface.polygons], color)
        bpy.data.objects.remove(obj, do_unlink=True)
        bpy.data.curves.remove(font)

    def finish(self, name):
        data = bpy.data.meshes.new(name)
        data.from_pydata(self.verts, [], self.faces)
        assert not data.validate(verbose=True), name
        data.update()
        data.materials.append(paint)
        uv = data.uv_layers.new(name="Paint")
        for face, key in zip(data.polygons, self.inks):
            tile = lookup[key]
            # Orthonormal planar projection onto a padded material island.
            axis = face.normal.orthogonal().normalized()
            other = face.normal.cross(axis)
            for loop in face.loop_indices:
                vec = self.verts[data.loops[loop].vertex_index] - face.center
                factor = .34 / max(.02, vec.length)
                uv.data[loop].uv = ((tile%8 + .5 + factor * axis.dot(vec))/8,
                                    (tile//8 + .5 + factor * other.dot(vec))/8)
        obj = bpy.data.objects.new(name, data)
        library.objects.link(obj)
        modules[name] = obj
        return obj


def place(key, x, s, h=0, yaw=0, group="city"):
    ob = modules[key].copy()
    city.objects.link(ob)
    ob.location = (x,s,h)
    ob.rotation_euler.z = math.radians(yaw)
    manifest["placements"].append([key,x,s,h,yaw,group])
    return ob


def tank(m,x,y,z):
    for i in range(4):
        a = TAU*(i+.5)/4
        m.box(x+.57*math.cos(a), y+.57*math.sin(a), z+.25,.09,.09,.5,'ink')
    m.rod((x,y,z+.43),(x,y,z+2.08),.77,'silver',14)
    for height in [.43,.68,1.52,1.97,2.08]:
        m.rod((x,y,z+height),(x,y,z+height+.065),.803,'zinc',14)
    m.rod((x,y,z+2.14),(x,y,z+2.32),.79,'chrome',14,.37)
    m.rod((x,y,z+2.3),(x,y,z+2.4),.34,'sea',12)
    m.rod((x+.83,y,z),(x+.83,y,z+1.85),.054,'sea')


def aerial(m,x,y,z):
    m.rod((x,y,z),(x,y,z+3.55),.037,'ink',6)
    m.rod((x-.92,y,z+3.25),(x+.92,y,z+3.25),.036,'ink',5)
    for k in range(5):
        r = .64-.07*k
        m.rod((x-.8+.39*k,y-r,z+3.25),(x-.8+.39*k,y+r,z+3.25),.024,'frame',5)


def fronds(m, x, y, z, size):
    for j in range(11):
        a = j*2.4
        along = V((math.cos(a),math.sin(a),0))
        across = V((-along.y,along.x,0))
        r = size*(.93 if j%3 else .67)
        color = ['leaf','lime','forest','leaf','jade'][j%5]
        last = V((x,y,z))
        for k in range(1,6):
            t = k*.2
            mid = V((x,y,z+r*(.33*math.sin(math.pi*t)+(.44 if j%3==0 else -.26)*t)))+r*t*along
            for sign in [-1,1]:
                side = sign*across*r
                p = last + side*(.04+.12*math.sin((t-.2)*math.pi)) + along*r*.06
                q = mid + side*(.02+.12*math.sin(t*math.pi)) + along*r*.015
                p.z -= .07*r
                q.z -= .09*r
                # Folded leaves have both a sunlit face and a dark underside.
                vs = [last,mid,q,p] if sign>0 else [p,q,mid,last]
                m.add(vs+[v-V((0,0,.018*size)) for v in vs],
                      [(0,1,2),(2,3,0),(6,5,4),(4,7,6),(1,0,4,5),(2,1,5,6),(3,2,6,7),(0,3,7,4)],
                      color if sign>0 else ['leaf','lime','jade'][j%3])
            last = mid


def pot(m,x,y,z):
    m.rod((x,y,z),(x,y,z+.43),.19,'rust',8,.3)
    m.rod((x,y,z+.4),(x,y,z+.5),.33,'clay',8)
    fronds(m,x,y,z+.5,.59)


def laundry(m,x,y,z):
    for j in [-1,1]:
        m.rod((x,y+j*1.88,z),(x,y+j*1.88,z+1.95),.036,'ink',6)
    for j,c in enumerate(['white','teal','sun','red','ice','light']):
        at = y-1.52+j*.61
        top = z+1.88-.23*math.sin(math.pi*j/5)
        m.rod((x,at-.33,top),(x,at+.33,top),.018,'ink',4)
        length = .72 + j%3*.14
        m.box(x,at,top-length*.5,.055,.45,length,c)
        if j%2:
            m.box(x,at,top-.12,.072,.61,.22,c)
        m.box(x,at,top-length+.1,.068,.45,.05,'cream')


def gable(m, x, y, z, w, d, rise, color, wall):
    # Closed triangular end walls and two corrugated roof sheets.
    a = w/2
    points = [(x+dx, y+dy, z+h) for dy in (-d/2,d/2) for dx,h in [(-a,0),(a,0),(0,rise)]]
    m.add(points, [(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)],wall)
    for side in [-1,1]:
        keep = m.space
        m.space = keep @ Matrix.Translation((x+side*a/2,y,z+rise/2+.06)) @ Matrix.Rotation(math.atan2(rise*side,a),4,'Y')
        length = math.hypot(a,rise)+.45
        m.box(0,0,0,length,d+.6,.105,color)
        for j in range(int(d/.36)+1):
            m.box(0,-d/2+j*.36,.068,length,.047,.049,'rust' if color=='red' else 'zinc')
        m.space = keep
    m.rod((x,y-d/2-.32,z+rise+.12),(x,y+d/2+.32,z+rise+.12),.095,color,8)


def facade(m, width, h, count, style, color, accent, shop, front):
    b = m.box
    fh = h/count
    bays = max(1, int((width-1.4)/(2.6+style%3*.43)))
    step = (width-1.45)/bays
    for level in range(count):
        z = fh*level
        if level == 0 and shop:
            b(0,-.055,1.25,width-1.52,.16,2.5,'ink')
            for j in range(bays):
                x = -width/2+.725+step*(j+.5)
                b(x,-.16,1.14,step-.19,.1,2.28,'glass' if j else 'wood')
                if not j:
                    for k in range(7):
                        b(x,-.23,.24+.29*k,step-.28,.05,.045,'bronze')
                else:
                    b(x,-.24,.44,step-.24,.16,.85,accent)
                    b(x,-.23,1.56,.085,.14,1.44,'cream')
            if front:
                b(0,-.28,fh-.45,width-.77,.36,.87,accent,.1)
                m.sign(shop,(0,-.48,fh-.46),width-1.07,'light')
            save=m.space
            m.space=save @ Matrix.Translation((0,-.77,fh-1.12)) @ Matrix.Rotation(.235,4,'X')
            for j in range(13):
                x=(j-6)*(width-.95)/13
                b(x,0,0,(width-.95)/13,1.43,.095,accent if j%2==0 else 'light')
                b(x,-.72,-.09,(width-.95)/13,.067,.22,accent if j%2==0 else 'light')
            m.space=save
            continue
        if level and (style%2 or level%2==0):
            b(0,-.055,z,width-1.1,.14,.14,'cream')
        for bay in range(bays):
            x = (bay-(bays-1)/2)*step
            if not level and not bay:
                b(x,-.07,1.22,min(1.48,step-.2),.15,2.44,'frame')
                b(x,-.17,1.14,min(1.28,step-.3),.08,2.28,'wood')
                b(x+.4,-.23,1.09,.08,.08,.24,'sun')
                continue
            w = step*(.78 if style%2 else .67)
            y = z+fh*.55
            pane = ['glass','sky','sea','navy','glass','ice'][(level+style+bay)%6]
            b(x,-.056,y,w+.22,.145,1.64,'cream')
            b(x,-.145,y,w,.073,1.46,'frame')
            b(x,-.19,y,w-.14,.054,1.27,pane)
            b(x,-.228,y,.065,.06,1.35,'ink')
            b(x,-.226,y+.33,w-.08,.055,.062,'frame')
            b(x,-.19,y-.85,w+.32,.42,.105,'plaster')
            if (bay+level+style)%4==0 and not (front and level==count-1):
                b(x+w*.24,-.37,y-.66,.85,.51,.57,'paper')
                for j in range(3):
                    b(x+w*.24,-.64,y-.8+.14*j,.72,.035,.05,'zinc')
            elif style%3==1:
                b(x,-.34,y+.93,w+.48,.74,.11,accent)
        if level and (level+style)%3==1 and width>5 and (level<count-1 or not front):
            span=width*.72
            b(0,-.55,z+.18,span+.22,1.18,.22,'plaster',.09)
            b(0,-1.06,z+.56,span,.15,.61,color)
            b(0,-1.06,z+1.14,span+.12,.16,.09,'ink')
            for i in range(9):
                b((i-4)*span/8,-1.06,z+.96,.048,.07,.4,'ink')
            for side in [-1,1]:
                b(side*span*.5,-.55,z+.73,.1,1.12,.92,color)
            if style%2:
                for j,c in enumerate(['yellow','teal','salmon','light']):
                    b(-span*.29+j*.59,-1.16,z+.83,.069,.5,.63,c)
    b(-width/2+.65,-.17,h/2,.09,.1,h,'zinc')


def building(name,w,d,h,n,style,wall,accent,roof,shop='',play=False):
    m=Mesh()
    b=m.box
    cut=[.28,.57,.18,.47][style%4]
    b(0,0,(h-.32)/2,w-.16,d-.16,h-.32,wall,cut)
    # Articulated plinth, corner pilasters and setbacks.
    b(0,0,.26,w-.04,d-.04,.52,'base',cut)
    for i in [-1,1]:
        for j in [-1,1]:
            b(i*(w/2-.65),j*(d/2-.06),h*.5,.23,.22,h-.32,
              'cream' if style%2 else accent)
    for face in range(4):
        length,depth=(w,d) if face%2==0 else (d,w)
        m.space=Matrix.Rotation(face*math.pi/2,4,'Z') @ Matrix.Translation((0,-depth/2+.08,0))
        facade(m,length,h,n,style+face,wall,accent,shop if face!=2 else '',face==0)
    m.space=Matrix.Identity(4)
    b(0,0,h-.24,w+.09,d+.08,.22,accent,cut)
    surface = ['floor','line','concrete','patch'][style%4] if play else ['floor','plaster','paper','patch'][style%4]
    b(0,0,h-.08,w,d,.16,surface,cut)
    if play:
        # Patchwork screed poured in unequal sections. Stagger the joints.
        r=random.Random(style)
        y=-d/2+cut
        while y<d/2-cut-.25:
            deep=min(d/2-cut-y,r.uniform(2.3,4.1))
            x=-w/2+.14
            while x<w/2-.32:
                wide=min(w/2-.14-x,r.uniform(3.4,7.9))
                b(x+wide/2,y+deep/2,h-.007,wide-.023,deep-.025,.028,r.choice([surface,surface,'floor','line']),.034)
                x+=wide
            y+=deep
        # Side wings, sheltered verandas and projecting bays break up the
        # footprints without occupying the open space between roofs.
        if name != "Rosal":
            side = -1 if name in ['Rosal','Luntian','Silangan'] else 1
            end = -1 if name in ['Azotea','Silangan','Luntian'] else 1
            at = d*.23*end
            length=d*(.41 if style%2 else .32)
            offset=side*(w*.5-.11)
            top=h-h/n*(1 if name in ['Rosal','Azotea','Silangan'] else 2)
            b(offset,at,top*.5,2.55,length,top,accent,.33)
            for level in range(round(top*n/h)):
                z=level*h/n
                b(offset,at,z+.11,2.71,length+.21,.22,'cream',.35)
                for j in [-1,1]:
                    b(side*1.28+offset,at+j*length*.21,z+1.67,.14,length*.35,1.67,'frame')
                    b(side*1.36+offset,at+j*length*.21,z+1.67,.05,length*.31,1.46,'sky')
                    b(side*1.4+offset,at+j*length*.21,z+1.67,.052,.065,1.51,'cream')
            b(offset,at,top,2.77,length+.2,.24,'cream',.34)
            gable(m,offset,at,top+.12,2.57,length,.55,accent,wall)
        # Corner upstands, intake vents and weather hoods, never a transverse rail.
        for sign in [-1,1]:
            length=1.28 if sign<0 else 1.58
            x=sign*(w/2-length*.5-cut)
            b(x,d/2-.18,h+.28,length,.26,.56,wall,.049)
            b(x,d/2-.18,h+.59,length+.07,.34,.078,'cream',.05)
        if name in ['Rosal','Mercado','Habihan','Silangan']:
            sign=1 if name in ['Rosal','Mercado'] else -1
            x=sign*(w/2-.92)
            y=d*.33
            for j in range(3):
                b(x,y+j*.45,h+.41,.95,.39,.82,'zinc',.07)
                b(x,y+j*.45,h+.87,1.05,.43,.15,'chrome')
                b(x,y+j*.45-.21,h+.58,.73,.07,.26,'frame')
        if name in ['Mercado','Habihan','Silangan','Azotea']:
            sign=1 if name in ['Mercado','Habihan'] else -1
            x=sign*(w/2-1.03)
            y=-d*.28
            for j in [-1,1]:
                b(x+sign*.57,y+j*2.14,h+1.09,.13,.13,2.18,'bronze')
                b(x-sign*.66,y+j*2.14,h+1.09,.13,.13,2.18,'bronze')
            gable(m,x,y,h+2.17,1.92,4.68,.36,accent,wall)
            for j in range(3):
                pot(m,x,y-.99+j*.9,h)
    if roof in ('pitch','mill'):
        bays=3 if roof=='mill' else 1
        for bay in range(bays):
            gable(m,(bay-(bays-1)/2)*w/bays,0,h,w/bays,d,1.26 if bays==1 else 1.03,accent,wall)
        if n<=3:
            aerial(m,w*.29,0,h+.4)
    else:
        side = 1 if style%2 else -1
        edge = side*(w/2-.24)
        for j in [-1,1]:
            length = d*(.31 if j==side else .53)
            at=(d-length)*.39*j
            b(j*(w/2-.22),at,h+.29,.25,length,.58,wall)
            b(j*(w/2-.22),at,h+.59,.32,length+.08,.085,'cream')
        if not play:
            b(0,-d/2+.21,h+.23,w-.5,.25,.48,wall)
            tank(m,-w*.28,d*.19,h)
        if roof=='millhouse':
            for sign in [-1,1]:
                x=sign*(w/2-1.53)
                for j in range(3):
                    y=(j-1)*d*.29
                    b(x,y,h+.61,2.48,d*.25,1.22,'zinc')
                    b(x,y-d*.125,h+.66,2.15,.09,.86,'glass')
                    gable(m,x,y,h+1.22,2.61,d*.25,.64,accent,'cream')
        elif roof=='loft':
            sw = 2.48 if play else min(w*.48,4.1)
            x=side*(w/2-sw/2-.17)
            at = d*.19
            b(x,at,h+1.29,sw,3.8,2.58,wall,.12)
            b(x,at-1.93,h+1.47,sw*.73,.12,1.28,'frame')
            b(x,at-2,h+1.47,.09,.055,1.28,'cream')
            gable(m,x,at,h+2.58,sw,3.86,.59,accent,wall)
            aerial(m,x,at,h+3.1)
        elif roof=='tank':
            tank(m,side*(w/2-1.21),d*.21,h)
            aerial(m,edge,-d*.23,h)
        elif roof=='garden':
            laundry(m,side*(w/2-.74),-d*.15,h)
            for j in range(4):
                pot(m,side*(w/2-.74),d*.11+j*.87,h)
        if play:
            # Recessed drains and irregular concrete repairs avoid route markings.
            for j in range(3):
                x=(-1)**j*(w/2-.91)
                b(x,d*(.24-j*.19),h+.009,.62,.38,.015,'base')
                for i in range(5):
                    b(x+(i-2)*.105,d*(.24-j*.19),h+.023,.04,.36,.025,'zinc')
            for j in range(2):
                pot(m,-side*(w/2-.76),d*.22+j*.74,h)
    m.finish(name)
    manifest['buildings'][name]=[w,d,h,n,cut]

# Each address is independent from its neighbors. Coordinates are in Blender
# metres (east, north, up). Only the Godot scene assigns a traversal order.
lots = [
    ('Azotea',11.8,19,16,5,1,'ochre','sea','tank','PANADERYA'),
    ('Rosal',12.6,15,12,4,2,'mint','red','loft',''),
    ('Mercado',14.2,25,17.5,5,3,'clay','teal','garden','PALENGKE'),
    ('Luntian',13.8,17,14.4,4,6,'teal','sun','loft','BOTIKA'),
    ('Habihan',14.4,22,9.9,3,5,'butter','brick','tank','TAHIAN'),
    ('Silangan',15,24,15,5,4,'pool','red','garden',''),
    ('Luz',7,7,3.8,1,2,'butter','red','pitch','TINDAHAN'),
    ('Nipa',7.7,9,6.3,2,4,'jade','teal','pitch',''),
    ('Bughaw',8.3,7,9.6,3,3,'azure','sun','loft',''),
    ('Manga',8,8.6,7.4,2,6,'melon','teal','garden','MERYENDA'),
    ('Alon',10,10,19.2,6,1,'peach','brick','tank',''),
    ('Palma',9.8,11,13.4,4,0,'sage','sea','loft',''),
    ('Liwasan',11.3,9,22.4,7,5,'paper','marine','garden','LIBRERIA'),
    ('Pabrika',16,15,8.2,2,4,'plaster','red','mill',''),
    ('Harana',7.6,8.5,10,3,0,'pink','sea','pitch',''),
    ('Sinag',10.3,12.5,27.4,8,7,'sun','sea','loft',''),
    ('Kanto',9,7.6,11,3,3,'pool','red','tank','SARI-SARI'),
    ('Bahay',6.3,7,4.3,1,0,'teal','rust','pitch',''),
    ('Araw',8.9,8,15.3,5,2,'lilac','brick','garden',''),
]
for i,spec in enumerate(lots):
    building(*spec,play=i<6)

for i,(x,s) in enumerate([(.8,0),(-4.7,25),(2.65,54),(4.2,91),(1.4,119),(-5.4,150)]):
    place(lots[i][0],x,s,group='main')

# Courtyard infill, corner shops, a diagonal cluster, and taller inland blocks.
sites = [
 ('Nipa',-13,-8,-11),('Alon',-19,5,9),('Bahay',-9.5,13,-4),
 ('Harana',13,1,8),('Luz',8.2,15,4),('Liwasan',20,17,-12),
 ('Kanto',8.4,26,-6),('Palma',-20,24,10),('Pabrika',-17,43,-7),
 ('Bughaw',6.9,36.6,3),('Alon',19,39,8),('Bahay',-5,37.2,-3),
 ('Sinag',-22,60,5),('Manga',-10.2,55.5,-6),('Luz',-9.7,65.5,1),
 ('Harana',17.4,54,-4),('Palma',27,65,7),('Nipa',16.1,65,4),
 ('Manga',-20,81,0),('Kanto',-9.6,82,2),('Luz',16,82,-4),
 ('Alon',-20,97,-8),('Harana',-7.9,94,5),('Bughaw',20,93,-8),
 ('Bahay',-10,104,9),('Pabrika',24,112,7),('Liwasan',-19,114,-7),
 ('Luz',-10.9,124,4),('Nipa',17,129,-8),('Araw',-21,130,-8),
 ('Palma',9.5,141,2),('Bughaw',-22,145,3),('Sinag',21,148,10),
 ('Bahay',8,154,11),('Luntian',-22,169,0),('Manga',0,174,4),
 ('Alon',14,169,-5),('Araw',-10,186,3)]
for i,(name,x,y,r) in enumerate(sites):
    place(name,x,y,yaw=r)
for j in [-1,1]:
    for i in range(12):
        if i == 5:
            continue
        name = rng.choice(['Sinag','Liwasan','Harana','Alon','Palma','Bughaw','Araw'])
        place(name,j*(40+rng.uniform(0,4)),i*17-11,yaw=rng.uniform(-15,15),group='outer')

# Test the four separating axes of every rotated pair of main footprints.
def radius_on(lot, axis):
    w,d = manifest['buildings'][lot[0]][:2]
    angle = axis - math.radians(lot[4])
    return (abs(w*math.cos(angle)) + abs(d*math.sin(angle))) * .5


def separation(a, b, axis):
    distance = (a[1]-b[1])*math.cos(axis) + (a[2]-b[2])*math.sin(axis)
    return abs(distance) - radius_on(a,axis) - radius_on(b,axis)


for first,second in combinations(manifest['placements'],2):
    axes = [math.radians(lot[4]+offset) for lot in (first,second) for offset in (0,90)]
    assert max(separation(first,second,axis) for axis in axes) > .5, (first,second)

# Street furniture and vehicles have independent pivots and meshes.
for height in [6,11,15]:
    m=Mesh()
    m.rod((0,0,0),(.37,.14,height*.53),.29,'bark',9,.21)
    m.rod((.37,.14,height*.53),(.2,.38,height),.212,'cane',9,.124)
    fronds(m,.2,.38,height,2.55+height*.065)
    m.finish('Palm'+str(height))
m=Mesh()
b=m.box
b(0,0,.72,2.14,5.45,.69,'marine',.22)
b(0,.46,1.24,2.06,4.48,.62,'sun',.18)
b(0,.46,1.77,2.025,4.4,.86,'glass',.17)
b(0,.46,2.24,2.24,4.72,.19,'chrome',.22)
b(0,-2.21,1.13,1.91,1.17,.48,'red',.13)
b(0,-2.84,.91,1.19,.11,.66,'ink')
for i in range(9):
    b((i-4)*.119,-2.92,.94,.069,.11,.52,'chrome')
for j in [-1,1]:
    for i in range(6):
        b(j*1.018,-1.53+i*.79,1.79,.06,.092,.88,'silver')
    b(j*1.049,.49,1.26,.09,4.23,.165,'red')
    for i in [-1.72,1.66]:
        m.rod((j*.88,i,.49),(j*1.19,i,.49),.48,'tire',12)
        m.rod((j*1.19,i,.49),(j*1.22,i,.49),.263,'silver',10)
    m.rod((j*.77,-2.67,1.06),(j*.77,-2.86,1.06),.184,'light',10)
b(0,-2.95,.52,2.2,.16,.23,'chrome',.07)
b(0,-1.82,2,1.87,.1,.38,'ink')
m.sign("IKOT",(0,-1.89,2),1.65,'light')
m.finish('Jeepney')
m=Mesh()
b=m.box
b(.38,0,.82,1.14,1.92,.94,'teal',.23)
b(.38,0,1.51,1.05,1.53,.74,'glass',.21)
b(0,.03,1.96,2.18,1.83,.16,'sun',.08)
b(-.58,.28,.78,.57,1.49,.48,'brick',.14)
for x,y in [(-.58,-.89),(-.58,.8),(.86,.36)]:
    m.rod((x-.11,y,.36),(x+.11,y,.36),.355,'tire',12)
    m.rod((x-.13,y,.36),(x+.13,y,.36),.21,'silver',10)
    m.rod((x,y,.36),(x,y*.6,1.31),.044,'chrome')
for x in [-.89,.89]:
    m.rod((x,.6,.85),(x,.6,1.97),.046,'ink')
m.finish("Tricycle")
m=Mesh()
m.rod((0,0,0),(0,0,7.6),.119,'sea',8,.084)
m.rod((0,0,7.5),(1.27,0,8.2),.075,'sea')
m.box(1.52,0,8.18,1.02,.43,.21,'ink',.11)
m.box(1.52,0,8.07,.92,.38,.12,'light',.1)
m.finish('Lamp')
m=Mesh()
for i in [-1,1]:
    m.rod((i*8,0,0),(i*8,0,10.5),.18,'wood',8,.117)
    m.box(i*8,0,10.1,.19,2.29,.16,'bronze')
    for y in [-.85,0,.85]:
        m.rod((i*8,y,10.13),(i*8,y,10.45),.106,'silver',7)
for j in range(3):
    def knot(i):
        return (i-8,(j-1)*.85,10.44-(1.38+j*.32)*math.sin(math.pi*i/16))
    for i in range(16):
        m.rod(knot(i),knot(i+1),.036,'ink',5)
m.finish('Wires')

m=Mesh()
b=m.box
b(0,77,-.31,216,292,.62,'asphalt')
for x,s,w,d in [(-5,22,65,11),(1,54,68,36),(0,90,68,23),(0,119,72,27),(0,151,70,27),(0,0,74,22)]:
    b(x,s,-.049,w,d,.16,'walk',.83)
for s in [70.6,77.4]:
    b(0,s,.024,81,.42,.14,'curb',.042)
    b(0,s+(-.96 if s<74 else .96),-.018,80,1.71,.144,'walk')
for j in range(8):
    b(-15,71.62+.67*j,.002,2.23,.33,.04,'paper')
m.finish('Streets')
place('Streets',0,0,group='street')
for x,s,ang in [(-4,75,-99),(22,72,-90),(12.8,31,22),(-26,40,0),(11,104,96),(-10,12,90)]:
    place('Jeepney',x,s,yaw=ang,group='life')
for x,s,ang in [(5,72.5,-75),(-12,76,108),(14,77,-107),(-3,39,40),(9,11,-70),(-13,105,-57),(14,140,30)]:
    place('Tricycle',x,s,yaw=ang,group='life')
for x,s,h in [(-3,79,11),(12,79,6),(-17,68,11),(22,68,15),(-6,48,11),
              (12,46,15),(-13,16,11),(13,10,6),(12,21,15),(-4,103,6),(-12,100,11),
              (14,98,11),(-9,114,11),(11,132,15),(10,151,6),(12,34,6),(-12,30,11),
              (-9,-3,11),(10,3,15),(-15,134,11),(-15,157,15),(-1,166,6)]:
    place('Palm'+str(h),x,s,yaw=rng.randrange(360),group='life')
for x,s in [(-17,70),(-1,70),(15,70),(6,78),(-11,78),(22,78),(-13,36),(10,16),(14,103)]:
    place('Lamp',x,s,yaw=90 if s<75 else -90,group='life')
for x,s,angle in [(-9,77.8,0),(8,77.8,0),(10,70,0),(-12,69.9,0),(-13,23,90),(12,27,90),(-14,103,90)]:
    place('Wires',x,s,yaw=angle,group='life')

# Service pods have a structural part outside the movement envelope and
# a smaller interaction volume on the inside face.
m=Mesh()
m.box(.67,0,1.43,3.4,1,2.86,'teal',.07)
m.box(.67,0,2.91,3.56,1.2,.18,'cream',.06)
m.box(-.13,-.52,1.18,1.46,.08,2.36,'ink')
m.box(-.13,-.58,1.14,1.25,.066,2.28,'rust')
for j in range(6):
    m.box(-.13,-.62,1.48+j*.103,1,.047,.061,'bronze')
m.box(.31,-.65,1,.12,.051,.09,'sun')
m.box(1.45,-.54,1.61,1.13,.11,1.13,'glass')
m.box(1.45,-.61,1.61,.08,.09,1.13,'light')
m.finish('Stairwell')
m=Mesh()
m.box(0,0,.395,2.08,.78,.77,'zinc',.065)
m.box(0,0,.798,2.1,.8,.104,'paper')
for side in [-1,1]:
    m.rod((side*.51,-.39,.431),(side*.51,-.413,.431),.32,'ink',12)
    for i in range(4):
        m.box(side*.51,-.423,.253+.11*i,.56,.018,.036,'silver')
m.finish('Condenser')
m=Mesh()
m.box(1.91,0,1.64,1.72,1.92,3.28,'ochre',.11)
m.box(0,0,2.15,2.1,1,2.2,'sea',.04)
for j in range(11):
    m.box(0,-.505,1.19+j*.177,2.05,.04,.033,'ink')
m.box(0,0,1.12,2.1,1,.14,'cream')
m.box(1.89,-.98,1.87,1.21,.075,1.55,'glass')
m.box(1.89,-1.05,1.87,.067,.07,1.55,'cream')
gable(m,.84,0,3.25,4.01,2.04,.67,'red','clay')
m.finish('Shutter')
for name,x,s,h in [('Stairwell',2.5,2.2,16),('Condenser',-6.5,24,12),('Shutter',8,91,14.4),
                   ('Condenser',1,118,9.9),('Stairwell',-2,149,15)]:
    place(name,x,s,h,group='utility')

# Low-detail skyline meshes are separate from the foreground kit.
for j in range(5):
    m=Mesh()
    w,d,h=11+j,13,21+j*4
    m.box(0,0,h*.5,w,d,h,['smoke','peach','sage','plaster','pool'][j],1.2)
    m.box(-1,1,h+1.45,w*.72,d*.62,2.9,'concrete',.52)
    for level in range(int(h/3)):
        for side in [-1,1]:
            m.box(0,side*d*.5,h-1.7-level*3,w-2.3,.19,1.35,'sky')
            m.box(side*w*.5,0,h-1.7-level*3,.19,d-2.3,1.35,'sky')
    m.finish("Far"+str(j))
for i in range(-5,6):
    place("Far"+str(rng.randrange(5)),i*18,209+rng.uniform(-7,6),group='sky')
for side in [-1,1]:
    for j in range(12):
        place("Far"+str(rng.randrange(5)),side*rng.uniform(57,70),-20+j*20,group='sky')

# Export a separate kit for the live stream without changing the review block.
stem = "district"
blend_name = "sampaguita"
if "--stream" in sys.argv:
    stem = "avenues"
    blend_name = "avenues"
    for obj in list(city.objects) + list(library.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    modules.clear()
    manifest = {"buildings": {}, "placements": []}
    for i,spec in enumerate([
        ('Terminal',13,57,16,5,1,'ochre','sea','tank','PANADERYA'),
        ('Dama',13.4,27,12.4,3,4,'pink','jade','garden',''),
        ('Sampaloc',14.3,27,15.1,4,6,'jade','clay','loft',''),
        ('Parian',16.2,29,17.5,5,3,'peach','marine','garden','PALENGKE'),
        ('Talyer',17.2,27,12.6,3,2,'smoke','brick','millhouse','TALYER'),
        ('Bodega',18,27,16.3,4,4,'plaster','sea','millhouse',''),
        ('Tala',15.4,27,20,6,1,'azure','rust','loft',''),
        ('Bituin',15,28,23.7,7,5,'paper','jade','garden',''),
    ]):
        building(*spec,play=True)
        place(spec[0],(i%4)*25,i//4*51,group="main")

# Export named meshes once. All placements use the same identity-scale geometry.
ASSETS.mkdir(exist_ok=True,parents=True)
SOURCE.mkdir(exist_ok=True,parents=True)
(ASSETS/(stem+'.json')).write_text(json.dumps(manifest,indent=1)+'\n')
bpy.ops.object.select_all(action='DESELECT')
for obj in modules.values():
    obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(ASSETS/(stem+'.glb')),export_format='GLB',
    use_selection=True,export_yup=True,export_texcoords=True,export_normals=True,
    export_animations=False,export_cameras=False,export_lights=False)
for i,obj in enumerate(modules.values()):
    obj.location=(130+(i%7)*24, -12+(i//7)*32,0)
library.hide_render=True
library.hide_viewport=True
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE/(blend_name+'.blend')),compress=True)
print('Module count',len(modules),'placements',len(manifest['placements']))
