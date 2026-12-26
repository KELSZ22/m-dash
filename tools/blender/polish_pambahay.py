# Blender 5.3 background script. Author in cm, front toward -Y.
from pathlib import Path
from math import sin, cos, pi
import json
import sys
import bpy
import bmesh
from mathutils import Vector as V

base = Path(__file__).resolve().parent
sys.path.insert(0, str(base))
sys.dont_write_bytecode = True
from validate_character import inspect_character

draft = '--draft' in sys.argv
source = base / 'sources/character_01_pambahay_polished.blend'
model = base.parents[1] / 'assets/models/characters/character_01_pambahay_polished.glb'
review = base / 'review/character_01_pambahay_polished'
original = source.with_name('character_01_pambahay.blend')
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

skin = 'D98E5F'
cloth, edge, binding = 'EEE9EA','CBC4CD','FFF9F5'
navy, stripe = '202B4B','9399B1'


def reuse():
    # Append selected pieces only. Never edit or resave the streetwear file.
    keep = {'ear','ear_fold','finger','thumb','arms'}
    with bpy.data.libraries.load(str(original),link=False) as (src,dst):
        dst.objects = [n for n in src.objects if n.split('.')[0] in keep]
    for ob in dst.objects:
        bpy.context.collection.objects.link(ob)
        kind = ob.name.split('.')[0]
        for v in ob.data.vertices:
            p = v.co
            if kind.startswith('ear'):
                p.z -= .007
                p.x *= 1.035
            else:
                # Set the line of action from the deltoid through the wrist.
                sign = 1 if p.x>0 else -1
                z = p.z*100
                x = abs(p.x)*100
                if kind == 'arms' and z>94:
                    stations = [(94,28.5,33,1),(100,28,31.42,.93),(108,27,29.12,1),
                                (114,26,26.64,.94),(120,24,24.1,1.01),(126,22,21.69,.985),
                                (131,20,19.42,.95),(135,18,17.13,1.02),(145,18,16,1.04)]
                    for a,b in zip(stations,stations[1:]):
                        if a[0] <= z <= b[0]:
                            _,cx,tx,scale = V(a).lerp(V(b),(z-a[0])/(b[0]-a[0]))
                            break
                    # Asymmetric extensor ridge, elbow and forward biceps.
                    t = (x-cx)/5
                    lift = max(0,1-abs(z-122)/5)
                    ridge = max(0,1-abs(z-109)/6)
                    x = tx+(x-cx)*scale + ridge*.32*t
                    p.y += .01*(lift*max(0,p.y*18)-ridge*.44*t)
                    p.z += .01*(lift*.85*t-ridge*.72*t)
                else:
                    x += 4.5-.13*max(0,91-z)
                    if kind == 'finger':
                        p.y += .07*(p.y-.034)
                        x -= max(0,79-z)*.23
                    if kind == 'thumb':
                        x -= .45
                    p.z -= .014*min(1,max(0,(93-z)/6))
                p.x = sign*x*.01
        ob.data.update()
    material = bpy.data.objects['arms'].data.materials[0]
    material.name = 'pambahay_matte'
    shader = material.node_tree.nodes.get('Principled BSDF')
    shader.inputs['Roughness'].default_value = .96
    shader.inputs['Specular IOR Level'].default_value = .1
    return material


mat = reuse()


def surface(name, points, faces, colors, mirror=1, angle=1.0):
    # Match the imported model's -Z forward after GLB conversion.
    data = bpy.data.meshes.new(name)
    data.from_pydata([(-mirror*x*.01,-y*.01,z*.01) for x,y,z in points],[],faces)
    if mirror < 0:
        data.flip_normals()
    data.update()
    data.set_sharp_from_angle(angle=angle)
    data.materials.append(mat)
    attr = data.color_attributes.new(name='Color',type='BYTE_COLOR',domain='CORNER')
    for p,c in zip(data.polygons,colors,strict=True):
        p.use_smooth = True
        rgb = [v/255 for v in bytes.fromhex(c)]+[1]
        for i in p.loop_indices:
            attr.data[i].color_srgb = rgb
    obj = bpy.data.objects.new(name,data)
    bpy.context.collection.objects.link(obj)
    return obj


def loft(name,rows,color,mirror=1,cap=True,angle=1.0):
    n = len(rows[0])
    faces, colors = [], []
    for k in range(len(rows)-1):
        for j in range(n):
            a,b = k*n+j,k*n+(j+1)%n
            faces.append((a,b,b+n,a+n))
            colors.append(color(k,j) if callable(color) else color)
    if cap:
        last = n*(len(rows)-1)
        faces.extend([list(reversed(range(n))),list(range(last,last+n))])
        colors.extend([colors[0],colors[-1]])
    return surface(name,sum(rows,[]),faces,colors,mirror,angle)


def oval(x,y,z,w,d,n):
    return [(x+w*sin(2*pi*i/n),y-d*cos(2*pi*i/n),z) for i in range(n)]


def rings(name,profile,n,mirror=1):
    loft(name,[oval(*p,n) for p in profile],skin,mirror)


def head():
    # Each row specifies chin-to-temple width, facial depth, rear depth,
    # nose projection, cheek projection and the rise of the jaw toward the ear.
    rows = []
    for z,w,d,rear,nose,cheek,rise in [
        (145.95,3.02,9.37,-5.25,0,0,.46),(146.62,3.92,9.96,-2.6,0,0,.86),
        (148.5,6.11,10.1,2.62,0,0,.95),(149.96,6.92,10.21,4.4,0,.18,.94),
        (151.05,7.22,10.32,6.2,0,.29,.71),(152.48,7.49,10.18,7.15,0,.54,.41),
        (153.05,7.63,9.98,7.64, .53,.66,.22),(153.63,7.82,9.98,8,2.12,.7,.15),
        (154.08,7.96,9.92,8.4,2.49,.88,.04),(154.72,8.07,9.97,8.7,1.95,.93,0),
        (156.21,8.38,10.04,9.1,1.22,.91,0),(157.68,8.48,9.84,9.5,.86,.35,0),
        (158.92,8.55,9.98,9.64,.56,.5,0),(160.21,8.58,10.46,9.73,.22,.68,0),
        (161.4,8.68,10.62,9.84,0,.47,0),(164.65,8.89,10.29,10,0,.33,0),
        (168,8.78,9.22,9.96,0,.12,0),(172,6.18,6.4,7.26,0,0,0)]:
        half = []
        for i,(u,inset) in enumerate([(0,0),(.077,.009),(.146,.028),(.204,.058),
                (.325,.17),(.56,.68),(.768,1.76),(.896,3.54),(.984,6.4),(1,9.76)]):
            projection = [1,.96,.53,.06,0,0,0,0,0,0][i]
            if z>154.5 and i in (1,2,3):
                projection *= (.73 if i==1 else .16)
            y = -d+inset*min(1,(rear+d)/17)-nose*projection-cheek*[0,0,0,0,.12,.54,.87,.32,.12,0][i]
            half.append((u*w,y,z+rise*u*u))
        y0 = half[-1][1]
        half.extend([(w*cos(a*pi/12),y0+(rear-y0)*sin(a*pi/12),z+rise) for a in range(1,7)])
        rows.append(half+[(-x,y,h) for x,y,h in reversed(half[1:-1])])
    face = loft('face',rows,skin,angle=1.33)
    bpy.context.view_layer.update()

    def point(x,z,off):
        hit,p,_,_ = face.ray_cast((-x*.01,.26,z*.01),(0,-1,0))
        if not hit:
            raise ValueError((x,z))
        if 156.35 < z < 159.4 and x>1.5:
            # A continuous curved eye surface keeps the iris above the sclera.
            return (x,-10.63+.035*x*x-off,z)
        return (x,-p.y*100-off,z)

    def ribbon(name,path,color,off,sign=1):
        dense = [V(a).lerp(V(b),i/3) for a,b in zip(path,path[1:]) for i in range(3)]+[path[-1]]
        pts = [point(x,z+k*h,off) for x,z,h in dense for k in (-1,1)]
        faces = [(i,i+2,i+3,i+1) for i in range(0,len(pts)-2,2)]
        surface(name,pts,faces,[color]*len(faces),sign)

    ribbon('mouth',[(-2.61,150.63,.038),(-1.55,150.84,.136),(-.47,150.93,.132),
           (.01,150.9,.135),(1.48,150.8,.128),(2.58,150.57,.065)],'58271F',.095)
    ribbon('lip',[(-1.65,150.06,.01),(-.7,149.94,.16),(.66,149.93,.14),
           (1.63,150.02,.016)],'AD603D',.082)
    for sign in (1,-1):
        ribbon('nostril',[(.56,153.45,.015),(.92,153.58,.098),(1.43,153.68,.012)],'823D28',.102,sign)
        ribbon('eye',[(1.64,157.24,.022),(2.2,157.53,.57),(3.09,157.68,.97),
            (4.17,157.71,1.02),(5.18,157.87,.82),(6,158.05,.47),(6.49,158.31,.02)],'FFF3E7',.165,sign)
        count = 20
        pts,faces,colors = [],[],[]
        for r,cy in [(1.113,157.86),(.945,157.82),(.69,158.04)]:
            pts += [point(3.89+r*cos(i*pi/10),cy+r*sin(i*pi/10),.31) for i in range(count)]
        pts.append(point(3.89,158.04,.32))
        for j,col in enumerate(['26151B','5C3524','17131A']):
            for k in range(count):
                i,l = j*count+k,j*count+(k+1)%count
                faces.append((i,l,l+count,i+count) if j<2 else (i,l,60))
                colors.append(col)
        surface('iris',pts,faces,colors,sign)
        surface('glint',[point(3.89-.39*sign+.178*cos(i*pi/5),158.23+.178*sin(i*pi/5),.39)
                for i in range(10)],[list(range(10))],['FFFAED'],sign)
        ribbon('lid',[(1.54,157.12,.026),(2.2,158.12,.175),(3.2,158.71,.238),
            (4.22,158.91,.276),(5.53,158.8,.25),(6.74,158.24,.05)],'19121A',.406,sign)
        ribbon('waterline',[(2,156.99,.013),(3.32,156.66,.047),(4.56,156.72,.079),
            (5.53,157.21,.081),(6.52,158.26,.043)],'5C2D22',.246,sign)
        ribbon('brow',[(1.23,160.02,.52),(1.58,160.14,.74),(3.28,160.59,.76),
            (4.93,161.08,.684),(5.54,161.03,.535),(6.86,160.16,.048)],'211920',.21,sign)


def hair():
    # The cap closes at the nape. Each lock has a convex ridge and a tucked underside.
    rows = []
    for z,w,d,y,tilt in [(154.44,5.48,4.26,2.02,4.21),(157.21,8.67,7.18,2.1,3.83),(161.22,9.6,9.81,.62,4.13),
             (165,10.86,11.45,.37,2.55),(170.4,11.68,11.35,.83,.46),
             (174.3,10.05,9.93,.36,.02),(177.83,6.47,6.87,-.7,0)]:
        rows.append([(x,b,h+tilt*cos(i*pi/8)-abs(sin(i*pi/8))*(.8 if z<155 else 0))
                     for i,(x,b,h) in enumerate(oval(0,y,z,w,d,16))])
    loft('hair_base',rows,'201C26')
    def blade(path,axis,col):
        rows = []
        for i,(x,y,z,w,d) in enumerate(path):
            t = (V(path[min(i+1,len(path)-1)][:3])-V(path[max(0,i-1)][:3])).normalized()
            u = V(axis).cross(t).normalized()
            v = t.cross(u)
            rows.append([V((x,y,z))+a*w*u+b*d*v for a,b in
                         [(-1,0),(-.35,-.46),(.9,-.26),(1,.04),(.14,1),(-.72,.58)]])
        loft('lock',rows,col)
    front = (0,-1,0)
    blade([(5,-6,172,1.87,2.1),(2.76,-10.02,168.4,2.3,2.73),
           (-.56,-11.08,164.31,1.87,1.87),(-2.58,-11.18,161.04,.08,.12)],front,'282330')
    blade([(5.2,-5.2,174.23,2,2.5),(1.05,-9,171.49,3.39,3.28),
           (-4.86,-10.16,167.33,3.31,2.67),(-9.77,-6.73,163.06,1.93,1.64),
           (-14.27,-3.3,162.05,.12,.08)],front,'211E28')
    blade([(4.77,-5.72,174.65,2.06,2.46),(-2.1,-7.34,174.83,3.54,3.24),
           (-8.76,-6.74,171.4,3.67,2.74),(-12.58,-4.05,168.9,2.18,1.44),
           (-15.82,-2.34,167.77,.08,.1)],front,'302A37')
    blade([(6.46,-4.29,171.6,1.86,1.98),(4.69,-4.23,175.82,2.53,2.91),
           (.5,-3.92,178.03,1.89,2.2),(-6.5,-1.33,176.21,2.27,2.2),
           (-11.86,.18,176.09,.1,.06)],front,'302A38')
    blade([(5.56,-6.6,171.31,2.03,1.8),(8.91,-6,168.7,2.63,2.17),
           (10.81,-4.21,164.18,1.88,1.85),(10.31,-3.16,159.43,.09,.1)],front,'211C28')
    for s in (-1,1):
        blade([(s*8,-5,166.6,1.72,2),(s*8.83,-5,161.73,1.61,1.79),
               (s*8.05,-5.17,156.91,.08,.12)],(s,-.56,0),'211D25')
        blade([(s*1.73,5,174.4,2.6,3),(s*5.12,8.91,170.43,4.82,3.55),
               (s*10.44,7.59,166.43,2.87,2.5),(s*13.81,6.8,163.62,.08,.11)],(s*.3,1,0),'28232F')
        blade([(s*6,5,169,3,2.37),(s*4.96,8.71,163.62,3.2,2.87),
               (s*4.42,7.37,157.85,2.74,2.26),(s*2.7,5.22,150.14,.08,.1)],(s*.38,1,0),'1C1921')
    blade([(1,0,177.76,1.92,2.2),(-1,6,175.43,4.06,3.26),
           (0,10,170.26,5.04,4.04),(-1.2,12,163.82,.1,.1)],(0,1,.66),'27202D')


def sando():
    rings('neck_and_shoulders',[(0,0,117,13,7),(0,0,125,15.6,8.4),
          (0,0,130,16.4,8.12),(0,0,135,17.1,7.33),(0,0,137.4,16.5,6.95),
          (0,0,139.5,12.5,5.87),(0,0,141,7.6,5.7),(0,0,142.7,5.6,5.13),
          (0,0,146,5.16,5.17),(0,0,152,5.23,5.12)],18)
    # Sculpt the fabric from the hem to the bottom of the arm openings.
    rows = []
    for z,w,d,fold,sweep in [
            (91.25,16.76,11.57,0,0),(91.68,17.12,11.86,0,0),(93.9,16.84,11.74,0,0),
            (94.53,16.52,11.54,0,0),(96.44,16.31,11.33,.61,1.01),
            (97.83,15.73,11.23,-.37,1.35),(100.86,16.02,11.46,.52,1.94),
            (102.72,15.73,10.91,-.21,2.1),(106.87,14.76,10.6,.64,3.38),
            (111.62,14.85,10.68,-.11,3.2),(116.42,15.44,10.93,.45,1.37),
            (120,16.05,10.81,0,0)]:
        row = []
        for j,(x,y,h) in enumerate(oval(0,0,z,w,d,40)):
            a = j*pi/20
            
            ridge = fold*(.51+.39*cos(2*a-.3))
            if 100<z<119:
                ridge += .59*cos(3*a+(z-100)*.17)*cos(a)
            # Curved diagonal tension folds from the left waist to the right chest.
            fold_line = sweep*(.67*sin(2*a+.5)+.93*sin(a-.37))
            row.append((x+ridge*sin(a),y-ridge*cos(a),h+fold_line-.54*cos(a)**2))
        rows.append(row)
    if any(p[2]>=q[2] for lo,hi in zip(rows,rows[1:]) for p,q in zip(lo,hi)):
        raise ValueError('Sando waist fold crosses adjacent row')
    def cotton(k,j):
        return {0:edge,1:binding,2:'DDD6DA',4:'E7DFE2',6:'E6DEE1'}.get(k,cloth)
    loft('sando',rows,cotton,cap=False)
    # Upper fabric panels follow the scooped neckline, straps and curved armholes.
    for back in [False,True]:
        for sign in [1,-1]:
            lower = [rows[-1][20-j if back else j] for j in range(11)]
            direction = 1 if back else -1
            top = []
            for j in range(11):
                a = min(j/7,1)*pi/2
                x = 9.04*sin(a)+max(j-7,0)*1.27
                y = direction*cos(a)*(8.94 if back else 10.45)
                z = 141.24-(3.81 if back else 9.32)*cos(a)**1.68-max(j-7,0)*.29
                top.append((x,y,z))
            grid = []
            for t in [0,.12,.35,.54,.72,.86,.91,.978,1]:
                row = []
                for j,(lo,hi) in enumerate(zip(lower,top)):
                    x,y,z = V(lo).lerp(V(hi),t)
                    u = j/10
                    # Interpolate a rounded cross section over each shoulder.
                    mid = [11.45,11.36,11.15,10.8,10.27,9.67,9.12,8.65,8.1,7.54,7.03][j]
                    if t <= .54:
                        f = sin(t/.54*pi/2)
                        y = direction*((1-f)*abs(lo[1])+f*mid)
                    else:
                        f = (t-.54)/.46
                        y = direction*(abs(hi[1])+(mid-abs(hi[1]))*(1-f*f)**.46)
                    x -= .91*sin(t*pi)*u**3
                    row.append((x,y,z))
                grid.append(row)
            faces,colors = [],[]
            for k in range(len(grid)-1):
                for j in range(10):
                    i=k*11+j
                    f=(i,i+1,i+12,i+11)
                    faces.append(f[::-1] if back else f)
                    if j==9 or (j<7 and k in (6,7)):
                        colors.append(binding)
                    elif j<7 and k==5:
                        colors.append('DCD6DB')
                    else:
                        colors.append(cloth)
            surface('sando_strap',sum(grid,[]),faces,colors,sign)


def shorts(sign):
    # Inner leg arch terminates at the centre seam. Above it, both halves
    # share one front and back edge, leaving continuous outer stripes.
    angles = [0,.32,.67,1.02,1.26,1.405,1.56,1.71,2.07,2.48,2.82,pi,
              3.47,3.83,4.14,4.47,4.712389,4.96,5.3,5.64,5.96]
    points,faces,colors = [],[],[]
    n = len(angles)
    for k,(z,cx,w,d,pinch) in enumerate([
            (51.52,11.96,10.26,10.51,0),(52.12,11.96,10.28,10.54,0),
            (53.51,11.72,10.22,10.38,.11),(59,11.14,10.07,10.18,.36),
            (70.55,10.31,9.52,10.06,.42),(76.37,9.8,9.32,10.33,.68),
            (79.96,9.3,9.3,10.43,.43),(82.3,9.14,9.14,10.48,.57),
            (84.01,9,9,10.64,.48),(88.73,8.4,8.4,9.84,.15),(94,7.22,7.22,8.23,0)]):
        for j,a in enumerate(angles):
            u,v = sin(a),-cos(a)
            crease = [0,-.53,.19,0,0,0,0,0,-.26,.19,0,-.1,.29,-.6,.28,-.28,0,-.26,.48,-.61,.39][j]
            x = cx+w*u
            y = d*v+pinch*crease*2.1
            if k in (4,5,6,7,8):
                y += (.38 if k in (4,6,8) else -.36)*v*max(0,-u+.18)
                if j in (0,1,10,11,20):
                    y += .26*pinch*v
            h = z+(.89*u-.37*v)*max(0,1-k/5)
            if k in (4,5,6,7):
                h += 1.67*sin(2*a+.58)*sin((k-3)*.83)
            if k>=6 and 11<=j<=20:
                # Spread the inner thigh into the waistband.
                t = [0,.39,.68,.93,1][k-6]
                f = 1-abs(j-16)/5
                x *= 1-.38*f*t
                y = y*(1-t)+t*(1 if j<16 else -1)*(d-.72*f*f)
                if j in (14,18):
                    y *= 1.036
                if j==16:
                    x,y,h = 0,0,z-1.23
            points.append((x,y,h))
        if k:
            for j in range(n):
                if k>6 and j in (15,16):
                    continue
                a,b = (k-1)*n+j,(k-1)*n+(j+1)%n
                faces.append((a,b,b+n,a+n))
                colors.append(stripe if j in (4,6) else ['141C36','25304E'][k-1] if k<=2 else navy)
    for k in range(7,11):
        for j in (15,17):
            i = k*n+j
            _,y,h = points[i]
            points[i]=(0,y,h)
    for a,b in [(15,16),(16,17)]:
        faces.append((6*n+a,6*n+b,7*n+(15 if a==15 else 17)))
        colors.append(navy)
    surface('shorts',points,faces,colors,sign,.89)


def leg(sign):
    # A single chain of cross sections carries the arch and heel into the shin.
    rows = []
    def point(x,y,z):
        return (15+.953*x-.303*y,.303*x+.953*y,z)
    for z,w,front,back,arch in [(0,4.78,15.72,5.05,1.36),(.65,5.33,17.13,5.96,1.14),
        (1.82,5.55,17.05,6.28,.93),(3.3,5.28,16.29,6.2,.33),
        (4.56,5.09,13.1,5.82,.15),(6.4,4.27,9.46,5.32,0),
        (8.45,3.88,6.39,4.85,0),(10.41,3.93,4.28,4.45,0)]:
        row = []
        for j in range(16):
            a=j*pi/8
            c,u=cos(a),sin(a)
            y=(back-front)/2-c*(front+back)/2
            x=w*u*(1+.19*c-.12*max(0,-c))
            if z<5:
                x += .67*u*max(0,c)
            row.append(point(x,y,z+arch*max(0,-u)**4))
        rows.append(row)
    for z,x,y,w,d,shin in [(12.36,15,.08,3.62,4.06,.16),(15.2,15.15,.16,3.31,3.91,.23),
             (20,15.13,.37,3.6,4.17,.48),(26.5,14.92,.84,4.27,5.04,.58),
             (32.3,14.59,1.53,5.31,6.15,.67),(36.91,14.07,1.52,6.12,6.69,.57),
             (40.34,13.73,.96,5.92,6.26,.44),(44.28,13.23,.21,5.32,5.46,.32),
             (46.31,13.13,-.47,5.31,5.59,.37),(48.3,12.84,-.61,5.64,5.89,.59),
             (50.41,12.64,-.34,5.68,6.13,.5),(53,12.23,.07,5.89,6.28,.25),
             (57,11.83,.36,6.55,7.19,.0)]:
        row = []
        for j in range(16):
            a=j*pi/8+.308*max(0,1-(z-10)/13)
            c,u=cos(a),sin(a)
            calf=max(0,1-abs(37-z)/9)
            row.append((x+w*u-.53*calf*max(0,-u)**3,
                        y-d*c-shin*max(0,c)**12,z+.91*u*calf))
        rows.append(row)
    loft('leg_and_foot',rows,skin,sign)
    for x,r,length in [(-3.94,1.42,5.73),(-1.49,1.06,5.62),(.55,.99,5.03),
                       (2.5,.9,4.29),(4.17,.79,3.44)]:
        rows = []
        for t,width,h in [(0,.75,.56),(.36,1,.12),(.63,.93,.02),(.82,.98,0),(.96,.79,.19),(1,.43,.52)]:
            rows.append([point(x*(.67+.36*t)+r*width*cos(j*pi/4),-13.24-t*(length+.94),
                        h+r*width*(1+sin(j*pi/4))) for j in range(8)])
        loft('toe',rows,skin,sign)


head()
hair()
sando()
for side in [1,-1]:
    shorts(side)
    leg(side)


def stitch(parts, name):
    # Weld mirrored panel joins without merging unrelated garments.
    bpy.ops.object.select_all(action='DESELECT')
    for part in parts:
        part.select_set(True)
    active = parts[0]
    bpy.context.view_layer.objects.active = active
    bpy.ops.object.join()
    active.name = name
    bm = bmesh.new()
    bm.from_mesh(active.data)
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.00001)
    bmesh.ops.delete(bm,geom=[v for v in bm.verts if not v.link_edges],context='VERTS')
    bm.normal_update()
    bm.to_mesh(active.data)
    bm.free()
    active.data.update()


for prefix,types in [('shorts',{'shorts'}),('sando',{'sando','sando_strap'})]:
    stitch([o for o in bpy.context.scene.objects if o.name.split('.')[0] in types],prefix)
bpy.ops.object.select_all(action='DESELECT')
def set_normals(obj):
    # Split highlights by anatomical plane, preserving interpolation within each plane.
    data = obj.data
    key = obj.name.split('.')[0]
    if key in {'lock','hair_base','brow','lid'}:
        for p in data.polygons:
            p.use_smooth = False
        return
    factor = {'face':.32,'arms':.46,'leg_and_foot':.45,'shorts':.69,
              'sando':.58,'neck_and_shoulders':.48,'toe':.24}.get(key,.16)
    if key not in {'face','arms','leg_and_foot','sando','shorts','neck_and_shoulders'}:
        return
    data.update()
    normals = []
    for poly in data.polygons:
        weight = factor
        if key=='arms' and poly.center.z < .93:
            weight = 0
        if key=='face' and poly.center.y < 0:
            weight = 0
        if key=='face' and abs(poly.center.x)<.019 and 1.52 < poly.center.z < 1.56:
            weight = .71
        for i in poly.loop_indices:
            normal = data.corner_normals[i].vector
            normals.append(normal.lerp(poly.normal,weight).normalized())
    data.normals_split_custom_set(normals)


for obj in bpy.context.scene.objects:
    set_normals(obj)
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
if not draft:
    (review/'topology.json').write_text(json.dumps(topology,indent=2))
bpy.ops.wm.save_as_mainfile(filepath=str(source))
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = bpy.context.scene.objects['face']
bpy.ops.object.join()
obj = bpy.context.object
obj.name = 'character_01_pambahay_polished'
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
lines = bpy.data.curves.new('editable_edges','CURVE')
lines.dimensions = '3D'
lines.bevel_depth = .00089
lines.bevel_resolution = 0
for a,b in cage:
    spline = lines.splines.new('POLY')
    spline.points.add(1)
    spline.points[0].co = (*a,1)
    spline.points[1].co = (*b,1)
ink = bpy.data.materials.new('graphite')
ink.use_nodes = True
ink.node_tree.nodes.get('Principled BSDF').inputs['Base Color'].default_value = (.002,.005,.011,1)
ink.node_tree.nodes.get('Principled BSDF').inputs['Roughness'].default_value = 1
ink.node_tree.nodes.get('Principled BSDF').inputs['Specular IOR Level'].default_value = 0
lines.materials.append(ink)
overlay = bpy.data.objects.new('wire',lines)
overlay.visible_shadow = False
scene.collection.objects.link(overlay)
scene.cycles.use_denoising = True
scene.cycles.samples = 8 if draft else 16
render('wireframe',-.655)
