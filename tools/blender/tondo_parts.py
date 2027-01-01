"""Shared facade tools, palette and fresh Blender assembly for Tondo models."""
import json
import math
import random
from pathlib import Path


import bpy
from mathutils import Matrix, Vector

ROOT = Path.cwd()
DEST = ROOT / 'assets/models/ilaya'
SOURCE = ROOT / 'tools/blender/sources'
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
kit = bpy.data.collections.new('Kit')
block = bpy.data.collections.new('Ilaya')
solids = bpy.data.collections.new('Collision proxies')
for collection in (kit, block, solids):
    scene.collection.children.link(collection)

# Reuse the project's street furniture, contact volumes' visual counterparts
# and UV palette. Only the selected mesh datablocks enter the new file.
props = ['Palm6', 'Palm11', 'Palm15', 'Jeepney', 'Tricycle', 'Wires', 'Lamp',
         'Stairwell', 'Shutter', 'Condenser'] + ['Far'+str(i) for i in range(5)]
with bpy.data.libraries.load(str(SOURCE/'vertical/sampaguita.blend'), link=False) as (_, to):
    to.meshes = props.copy()
for data in to.meshes:
    kit.objects.link(bpy.data.objects.new(data.name, data))
paint = kit.objects['Lamp'].data.materials[0]
tiles = """ink frame glass sky ice light cream plaster white floor patch line base grey shade concrete
red brick rust clay melon sun ochre yellow teal mint jade aqua sea azure navy lilac
wine pink peach butter sage pool smoke blue bark wood cane bronze forest leaf lime tips
silver asphalt walk curb tire chrome violet salmon dawn paper zinc plum dusk marine viridian mango""".split()
plan = dict(buildings={}, placements=[])
rng = random.Random(1307)
WINGS = [4.3,3.4,4.6,3.7,5.1,4]


def pose(x=0, y=0, z=0, turn=0):
    return Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(turn), 4, 'Z')


class Part:
    """Metre-scale closed solids in a local facade frame. Front is -Y."""
    def __init__(self):
        self.space = Matrix.Identity(4)
        self.points, self.faces, self.inks = [], [], []

    def add(self, points, faces, color):
        base = len(self.points)
        self.points.extend(self.space @ Vector(p) for p in points)
        self.faces.extend(tuple(base+i for i in face) for face in faces)
        self.inks.extend([tiles.index(color)]*len(faces))

    def extrude(self, outline, bottom, top, color):
        n = len(outline)
        points = [(x,y,z) for z in (bottom,top) for x,y in outline]
        faces = [tuple(reversed(range(n))), tuple(range(n,2*n))]
        faces += [(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)]
        self.add(points, faces, color)

    def box(self, x, y, z, w, d, h, color, radius=0):
        assert min(w,d,h)>0, (w,d,h)
        a,b = w/2,d/2
        if radius:
            r = min(a*.98,b*.98,radius)
            poly = []
            for i,(sx,sy) in enumerate(((1,1),(-1,1),(-1,-1),(1,-1))):
                for j in range(4):
                    angle = (i+j/3)*math.pi/2
                    poly.append((x+sx*(a-r)+r*math.cos(angle),y+sy*(b-r)+r*math.sin(angle)))
        else:
            poly = [(x-a,y-b),(x+a,y-b),(x+a,y+b),(x-a,y+b)]
        self.extrude(poly,z-h/2,z+h/2,color)

    def tube(self, x,y,z,r,h,color,n=12):
        self.extrude([(x+r*math.cos(i*math.tau/n),y+r*math.sin(i*math.tau/n))
                      for i in range(n)],z,z+h,color)

    def label(self, word, x,y,z,width,height,color):
        font = bpy.data.curves.new(word, 'FONT')
        font.body, font.align_x, font.align_y = word,'CENTER','CENTER'
        font.extrude, font.resolution_u = .015,2
        obj = bpy.data.objects.new(word,font)
        kit.objects.link(obj)
        graph = bpy.context.evaluated_depsgraph_get()
        surface = obj.evaluated_get(graph).to_mesh()
        s = min(height, width/obj.dimensions.x)
        self.add([(x+v.co.x*s,y-v.co.z*s,z+v.co.y*s) for v in surface.vertices],
                 [p.vertices[:] for p in surface.polygons], color)
        bpy.data.objects.remove(obj,do_unlink=True)
        bpy.data.curves.remove(font)

    def finish(self, key, collection=kit):
        data = bpy.data.meshes.new(key)
        data.from_pydata(self.points,[],self.faces)
        assert not data.validate(verbose=True),key
        data.update()
        data.materials.append(paint)
        uv = data.uv_layers.new(name='Swatches')
        for face,tile in zip(data.polygons,self.inks):
            assert face.area>1e-10,key
            axis = face.normal.orthogonal().normalized()
            up = face.normal.cross(axis)
            uv_scale = .31/max(.001,max((self.points[i]-face.center).length for i in face.vertices))
            for i in face.loop_indices:
                v = (self.points[data.loops[i].vertex_index]-face.center)*uv_scale
                uv.data[i].uv = ((tile%8+.5+v.dot(axis))/8,(tile//8+.5+v.dot(up))/8)
        obj = bpy.data.objects.new(key,data)
        collection.objects.link(obj)
        return obj


def place(key,x,y,z=0,angle=0,group='city'):
    ob = kit.objects[key].copy()
    block.objects.link(ob)
    ob.matrix_world = pose(x,y,z,angle)
    plan['placements'].append([key,x,y,z,angle,group])
    return ob


def iron(m,x,y,z,w,d,color,pitch=.16):
    # Lapped zinc sheets with raised seams, drip edge and two tones.
    old = m.space
    m.space = old @ pose(x,y,z) @ Matrix.Rotation(pitch,4,'X')
    b = m.box
    b(0,0,0,w,d,.095,color)
    b(0,-d/2,-.04,w,.085,.17,'frame')
    b(0,-d/2-.03,-.022,w,.06,.084,color)
    n = max(3,int(w/.21))
    for i in range(n):
        b(w*((i+.5)/n-.5),0,.058,.041,d,.037,'silver' if color=='zinc' else color)
    m.space = old


def tank(m,x,y,z):
    for i in [-.46,.46]:
        for j in [-.46,.46]:
            m.box(x+i,y+j,z+.34,.08,.08,.68,'ink')
    m.tube(x,y,z+.62,.71,1.67,'silver',16)
    for i in range(5):
        m.tube(x,y,z+.62+i*.4,.742,.055,'zinc',16)
    m.tube(x,y,z+2.29,.46,.13,'chrome')
    m.tube(x+.76,y,z,.05,2,'sea',6)


def foliage(m,x,y,z):
    m.tube(x,y,z,.24,.44,'rust',8)
    m.tube(x,y,z+.35,.28,.1,'clay',8)
    old = m.space
    for i in range(8):
        m.space = old @ pose(x,y,z+.38,i*137) @ Matrix.Rotation(.4+i%4*.27,4,'X')
        length = .53+.12*(i%3)
        m.add([(0,0,0),(.105,length*.61,0),(0,length,.04),(-.105,length*.61,0),
               (0,.4,.08),(0,.4,-.05)],[(0,1,4),(1,2,4),(2,3,4),(3,0,4),
               (1,0,5),(2,1,5),(3,2,5),(0,3,5)],['lime','leaf','forest'][i%3])
    m.space = old


def antenna(m,x,y,z):
    m.tube(x,y,z,.034,3.6,'ink',6)
    m.box(x,y,z+3.47,1.66,.05,.05,'frame')
    for i in range(6):
        m.box(x-.76+i*.3,y,z+3.5,.028,.64+i*.12,.03,'ink')


def wash(m,x,y,z):
    b = m.box
    for i in [-1,1]:
        b(x+1.65*i,y,z+.99,.05,.05,1.98,'frame')
    b(x,y,z+1.91,3.3,.028,.03,'ink')
    for i,c in enumerate(['ice','white','salmon','yellow','teal']):
        a = x+(i-2)*.62
        b(a,y,z+1.54,.43,.04,.73,c)
        if i%2==0:
            b(a,y,z+1.8,.58,.05,.21,c)
        b(a,y,z+1.26,.44,.05,.05,'cream')


def frontage(m,w,h,floors,style,wall,accent,shop='',detail=True):
    b = m.box
    fh = h/floors
    bays = max(1,int(w/2.55))
    step = (w-.68)/bays
    for level in range(floors):
        z = level*fh
        if not level and shop:
            b(0,-.052,1.33,w-.46,.13,2.63,'ink')
            for j in range(bays):
                x = (j-(bays-1)/2)*step
                b(x,-.15,1.18,step-.13,.09,2.31,'glass' if j else 'bronze')
                if not j:
                    for k in range(8):
                        b(x,-.206,.24+k*.26,step-.18,.052,.045,'wood')
                else:
                    b(x,-.22,.43,step-.1,.2,.83,accent)
                    for k in range(6):
                        b(x+step*(k-2.5)/6,-.26,1.52,.034,.04,1.29,'cream')
                    b(x,-.33,.88,step,.51,.12,'white')
            b(0,-.25,fh-.42,w-.11,.48,.85,accent,.12)
            m.label(shop,0,-.511,fh-.42,w-.43,.79,'white')
            iron(m,0,-.81,fh-.99,w-.22,1.46,accent,.23)
            continue
        balcony = detail and level and (style+level)%3==1 and w>4
        if level and (balcony or style%3==0):
            b(0,-.12,z,w-.12,.37,.17,'cream')
        for j in range(bays):
            x = (j-(bays-1)/2)*step
            if not level and not j:
                b(x,-.06,1.22,1.51,.16,2.45,'ink')
                b(x,-.16,1.15,1.27,.08,2.3,'wood')
                b(x+.41,-.238,1.12,.1,.1,.24,'sun')
                continue
            width = step*(.89 if style%2 else .7)
            center = z+.54*fh
            b(x,-.06,center,width+.17,.19,1.63,'frame')
            b(x,-.171,center,width,.064,1.43,['sea','glass','sky','navy','glass'][(style+j+level)%5])
            b(x,-.235,center,.064,.066,1.49,'paper')
            b(x,-.243,center+.36,width,.066,.055,'ink')
            b(x,-.21,center-.84,width+.29,.45,.105,'cream')
            if not detail:
                continue
            if (j+style+level)%4==2:
                for k in range(6):
                    b(x+width*(k-2.5)/6,-.296,center,.031,.045,1.45,'ink')
            elif (j+2*level+style)%5==1 and not balcony:
                b(x+.28,-.38,center-.59,.87,.54,.55,'paper')
                for k in range(4):
                    b(x+.28,-.66,center-.79+k*.119,.73,.043,.053,'zinc')
            if style%3==1:
                b(x,-.37,center+.9,width+.27,.83,.094,accent)
        if balcony:
            width = w*.84
            b(0,-.58,z+.07,width+.37,1.57,.21,'white',.38)
            b(0,-1.17,z+.49,width,.22,.7,wall)
            b(0,-1.17,z+1.17,width+.11,.17,.09,'ink')
            for sign in [-1,1]:
                b(sign*width*.5,-.62,z+.65,.14,1.21,.98,wall)
            for j in range(12):
                b(width*(j/11-.5),-1.17,z+.97,.044,.074,.41,'frame')
            if style%2:
                wash(m,0,-.96,z+.13)
            else:
                foliage(m,width*.35,-.8,z+.18)
    if detail:
        b(-w/2+.18,-.08,h*.5,.126,.19,h,'zinc')


def row(key,style,levels):
    """Three attached residences. One party wall between each pair of interiors."""
    m = Part()
    b = m.box
    colors = [('cream','red'),('mint','sea'),('melon','teal'),('lilac','navy'),
              ('butter','rust'),('pool','marine'),('paper','jade'),('peach','red')]
    widths = [4.8,5.6,5.1] if style%2 else [5.2,4.4,5.9]
    edge = -sum(widths)/2
    heights = [n*3.11+.12*((style+i)%3) for i,n in enumerate(levels)]
    for i,(w,n,h) in enumerate(zip(widths,levels,heights)):
        k = i+style
        wall,accent = colors[(style*3+2*i)%len(colors)]
        d = [7.9,6.15,7.24,6.79][k%4]
        x = edge+w*.5
        b(edge,0,max(h,heights[i-1] if i else 0)/2,.14,8,
          max(h,heights[i-1] if i else 0),'paper')
        b(x,4-d/2,h/2,w-.14,d,h,wall)
        b(x,4-d/2,.23,w-.13,d+.14,.46,'base')
        shop = ['MERYENDA','SARI-SARI','GUPIT','TINAPAY','TAHIAN','KAPE'][style%6] if i==1 else ''
        m.space = pose(x,4-d)
        frontage(m,w-.15,h,n,k,wall,accent,shop)
        m.space = pose(x,4,0,180)
        frontage(m,w-.15,h,n,k,wall,accent,detail=False)
        m.space = Matrix.Identity(4)
        if k%4==1:
            b(x,4-d/2,h,w,d+.1,.18,'cream')
            tank(m,x-.9,1.65,h+.09)
            wash(m,x,5-d,h+.09)
        else:
            rise = [.84,.65,1.24,.72][k%4]
            length = d*.5
            mid = 4-length
            m.space = pose(x,mid,h,90)
            # Closed triangular end walls under a pitched sheet roof.
            m.add([(u,v,t) for v in (-w*.5,w*.5) for u,t in
                   [(-length,0),(length,0),(0,rise)]],
                  [(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)],wall)
            m.space = Matrix.Identity(4)
            for s in [-1,1]:
                iron(m,x,mid+s*d*.25,h+rise/2+.064,w-.012,math.hypot(length,rise)+.51,
                     accent if s<0 or k%3 else 'zinc', -s*math.atan2(rise,length))
            b(x,mid,h+rise+.155,w,.21,.12,accent)
            if i==0:
                antenna(m,x,mid,h+rise)
        edge += w
    b(edge,0,heights[-1]/2,.14,8,heights[-1],'cream')
    for side,h,n in [(-1,heights[0],levels[0]),(1,heights[-1],levels[-1])]:
        m.space = pose(side*(edge+.07),0,0,side*90)
        frontage(m,7.92,h,n,style,'paper','red',detail=False)
    m.finish(key)
    plan['buildings'][key] = [15.64,8,max(heights)]


def apartment(key,w,d,n,style,wall,accent):
    m = Part()
    b = m.box
    h = n*3.13
    b(0,0,h/2,w,d,h,wall,.47)
    for face in range(4):
        width,depth = (w,d) if face%2==0 else (d,w)
        m.space = pose(turn=90*face) @ pose(y=-depth/2)
        frontage(m,width-.86,h,n,style+face,wall,accent,detail=face%2==0)
    m.space = Matrix.Identity(4)
    for j in range(1,n+1):
        b(0,0,j*3.13-.068,w+.31,d+.31,.18,accent if j%3==0 else 'paper',.56)
    for i in [-1,1]:
        b(i*(w/2-.53),-d/2,h*.5,.54,.71,h,accent,.21)
    b(-w*.21,d*.23,h+1.39,w*.48,d*.44,2.77,wall,.35)
    iron(m,-w*.21,d*.23,h+2.9,w*.5,d*.48,accent,.08)
    tank(m,w*.21,-d*.28,h)
    antenna(m,w*.24,d*.23,h)
    m.finish(key)
    plan['buildings'][key] = [w,d,h]
