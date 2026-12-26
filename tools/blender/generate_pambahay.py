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
source = base / 'sources/character_01_pambahay.blend'
model = base.parents[1] / 'assets/models/characters/character_01_pambahay.glb'
review = base / 'review/character_01_pambahay'
original = source.with_name('character_01_refined.blend')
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
    head = set('face nose mouth lip_light hair_cap quiff ear ear_fold temple nape back_lock crown nostril eye iris glint lid lower_lid brow'.split())
    hand = {'palm','finger','thumb'}
    with bpy.data.libraries.load(str(original), link=False) as (src,dst):
        dst.objects = [n for n in src.objects if n.split('.')[0] in head | hand]
    for obj in dst.objects:
        bpy.context.collection.objects.link(obj)
        key = obj.name.split('.')[0]
        for v in obj.data.vertices:
            p = v.co
            if key in head:
                p.x *= 1.064
                p.y *= 1.055
                p.z = 1.8+(p.z-1.8)*1.17
                if key in ('brow','eye','iris','glint','lid','lower_lid'):
                    p.z = 1.586+(p.z-1.586)*.86
                if key == 'quiff':
                    p.x *= 1.062
            else:
                offset = .086 + min(.015,max(0,1.01-p.z)*.12)
                p.x -= offset if p.x > 0 else -offset
                p.z -= .062
        if key in hand | {'face','nose','ear','ear_fold','lip_light'}:
            for attr in obj.data.color_attributes['Color'].data:
                r,g,b,a = attr.color_srgb
                attr.color_srgb = (r*.917,g*.929,b*.896,a)
        obj.data.update()
    shared = bpy.data.objects['face'].data.materials[0]
    shared.name = 'pambahay'
    return shared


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


def sando():
    rings('neck_and_shoulders',[(0,0,117,13,7),(0,0,125,15.6,8.4),
          (0,0,130,16.4,8.12),(0,0,135,17.1,7.33),(0,0,137.4,16.5,6.95),
          (0,0,139.5,12.5,5.87),(0,0,141,7.6,5.7),(0,0,142.7,5.6,5.13),
          (0,0,146,5.16,5.17),(0,0,152,5.23,5.12)],18)
    # Sculpt the fabric from the hem to the bottom of the arm openings.
    rows = []
    for z,w,d,fold in [(91.4,17.3,11.9,0),(91.9,17.38,12,0),(93.4,17.14,11.76,0),
                       (96,16.7,11.54,.58),(98.3,16,11.3,-.74),
                       (101,16.31,11.46,.92),(104,15.25,10.75,-.63),
                       (115,15.1,10.46,.45),(120,16.22,10.72,0)]:
        row = []
        for j,(x,y,h) in enumerate(oval(0,0,z,w,d,40)):
            a = j*pi/20
            row.append((x,y-.82*fold*cos(a)*sin(3*a+.4),h+fold*.94*sin(2*a+.6)-.6*cos(a)**2))
        rows.append(row)
    if any(p[2] >= q[2] for lo,hi in zip(rows,rows[1:]) for p,q in zip(lo,hi)):
        raise ValueError('Sando waist fold crosses adjacent row')
    loft('sando',rows,lambda k,j: [edge,binding,'D8D1D6'][k] if k<3 else cloth,cap=False)
    # Upper fabric panels follow the scooped neckline, straps and curved armholes.
    for back in [False,True]:
        for sign in [1,-1]:
            lower = [rows[-1][20-j if back else j] for j in range(11)]
            direction = 1 if back else -1
            top = []
            for j in range(11):
                a = min(j/7,1)*pi/2
                x = 9.12*sin(a)+max(j-7,0)*1.38
                y = direction*cos(a)*(8.94 if back else 10.45)
                z = 141.45-(4.12 if back else 9.25)*cos(a)**2-max(j-7,0)*.29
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
                    x += .26*sin(t*pi)*u
                    row.append((x,y,z))
                grid.append(row)
            faces,colors = [],[]
            for k in range(len(grid)-1):
                for j in range(10):
                    i=k*11+j
                    f=(i,i+1,i+12,i+11)
                    faces.append(f[::-1] if back else f)
                    if j==9 or (j<7 and k==6):
                        colors.append(binding)
                    elif j==8 or (j<7 and k in (5,7)):
                        colors.append('DCD6DB')
                    else:
                        colors.append(cloth)
            surface('sando_strap',sum(grid,[]),faces,colors,sign)


def arm(sign):
    profile = [(12.6,0,135,4.8,4.84),(15.65,0,134.16,6.28,6.45),
        (18.3,0,132.87,6.8,7.02),(20,0,130.62,6.56,6.91),
        (21.65,0,127,5.54,6.1),(22.72,-.27,123.22,5.07,5.77),
        (24.3,-.53,119.2,4.53,5.02),(25.23,0,115.7,3.98,4.34),
        (26,.15,113.6,4.12,4.25),(26.48,-.05,111.51,4.41,4.47),
        (27.4,-.6,108,4.62,4.8),(28.1,-1,104.6,4.29,4.34),
        (28.15,-1.6,100.6,3.92,4.04),(28.46,-1.93,98.2,3.78,3.88)]
    rows = []
    for i,(x,y,z,w,d) in enumerate(profile):
        a = V(profile[min(i+1,len(profile)-1)][:3])-V(profile[max(i-1,0)][:3])
        u = a.cross(V((0,1,0))).normalized()
        v = a.normalized().cross(u)
        rows.append([V((x,y,z))+u*w*cos(j*pi/6)+v*d*sin(j*pi/6) for j in range(12)])
    palm = next(o for o in bpy.context.scene.objects if o.name.startswith('palm') and
                o.data.vertices[0].co.x*sign < 0)
    wrist = [(-v.co.x*100*sign,-v.co.y*100,v.co.z*100) for v in palm.data.vertices[:12]]
    rows.append(wrist)
    loft('arm',rows,skin,sign,cap=False)


def shorts(sign):
    # Space the two stripe bands independently of the overall leg taper.
    angles = [0,.36,.7,1.02,1.29,1.44,1.64,1.79,2.1,2.48,2.8,pi,
              3.52,3.91,4.28,4.71,5.14,5.55,5.94]
    rows = []
    for z,x,w,d in [(51.7,11.81,10.05,10.48),(52.16,11.81,10.13,10.56),
            (53.35,11.77,10.09,10.53),
            (68,10.66,9.74,10.24),(78,9.88,9.6,10.3),
            (82,9.25,9.61,10.71),(87,8.5,9.04,9.91),
            (92.4,6.98,7.65,8.54)]:
        row = []
        for a in angles:
            row.append((x+w*sin(a),-d*cos(a),z+.8*sin(a)-.4*cos(a)))
        rows.append(row)
    def color(k,j):
        if j in (4,6):
            return stripe
        return ['151D36','273252'][k] if k<2 else navy
    loft('shorts',rows,color,sign,angle=.74)
    rings('leg',[(15,0,6,3.62,4.03),(15,0,10.25,3.88,4.15),
        (15.05,.18,14,3.41,3.94),(15,.23,19,3.54,4.14),
        (14.82,.66,25,4.11,4.66),(14.6,1.09,31,5.31,5.94),
        (14.36,1.15,36.7,6.22,6.71),(13.86,.89,40,6.11,6.5),
        (13.38,.08,45,5.47,5.64),(13,-.55,48,5.71,6.11),
        (12.5,-.72,51,5.81,6.33),(12.14,-.24,54,6.01,6.38),
        (11.63,0,59,6.9,7.48)],12,sign)


def foot(sign):
    # Longitudinal sections from the heel to the ball. Raise the medial arch.
    def point(x,y,z):
        return (15+.956*x-.293*y,.293*x+.956*y,z)
    rows = []
    for y,w,b,h,arch in [(6.4,2,.87,5.38,0),(5.24,3.64,.15,8.6,0),
            (3,4.15,0,11.2,0),(0,4.12,0,12.66,0),(-3,4.25,.05,11.5,.51),
            (-6,4.44,.06,8.69,1.1),(-9,4.92,.04,6.64,.71),
            (-12.6,5.47,0,5.06,.21),(-15.23,5.34,.1,3.82,0),(-16.1,4.8,.45,2.79,0)]:
        row = []
        for j in range(12):
            a=j*pi/6
            x=w*cos(a)
            z=b+(h-b)*((sin(a)+1)/2)**1.34+arch*max(0,-cos(a))
            row.append(point(x,y,z))
        rows.append(row)
    loft('foot',rows,skin,sign)
    for x,r,length in [(-3.96,1.4,5.78),(-1.54,1.06,5.54),(.52,.98,4.96),
                       (2.43,.89,4.06),(4.06,.77,3.19)]:
        rows = []
        for t,width,base_z in [(0,.77,.6),(.38,1,.07),(.78,.97,0),(.96,.71,.22),(1,.36,.64)]:
            row = []
            for j in range(8):
                a=j*pi/4
                row.append(point(x*(.948+.09*t)+r*width*cos(a),-14.43-t*length,
                                 base_z+r*width*(1+sin(a))))
            rows.append(row)
        loft('toe',rows,skin,sign)


sando()
loft('shorts_yoke',[oval(0,0,z,w,d,18) for z,w,d in
     [(78.7,4.8,5.88),(84,13.95,10.38),(88,16.32,10.86),(94,15.1,10.08)]],navy)
for side in [1,-1]:
    arm(side)
    shorts(side)
    foot(side)
def stitch(parts, name):
    # Keep continuous normals across the panel joins and reused wrist boundaries.
    bpy.ops.object.select_all(action='DESELECT')
    for part in parts:
        part.select_set(True)
    active = parts[0]
    bpy.context.view_layer.objects.active = active
    bpy.ops.object.join()
    active.name = name
    bm = bmesh.new()
    bm.from_mesh(active.data)
    if name == 'arms':
        for f in list(bm.faces):
            if len(f.verts) == 12 and f.calc_center_median().z > .93:
                bm.faces.remove(f)
    bmesh.ops.remove_doubles(bm,verts=list(bm.verts),dist=.00001)
    bm.normal_update()
    bm.to_mesh(active.data)
    bm.free()
    active.data.update()


for prefix,types in [('arms',{'palm','arm'}),('sando',{'sando','sando_strap'})]:
    stitch([o for o in bpy.context.scene.objects if o.name.split('.')[0] in types],prefix)
bpy.ops.object.select_all(action='DESELECT')
for area in bpy.context.screen.areas:
    if area.type == 'VIEW_3D':
        view = area.spaces.active
        view.shading.color_type = 'VERTEX'
        view.overlay.show_overlays = False
        view.region_3d.view_location = (0,0,.9)
        view.region_3d.view_distance = 3.4
        view.region_3d.view_rotation = V((.39,-1,-.05)).to_track_quat('-Z','Y')
bpy.ops.wm.save_as_mainfile(filepath=str(source))
bpy.ops.object.select_all(action='SELECT')
bpy.context.view_layer.objects.active = bpy.context.scene.objects['face']
bpy.ops.object.join()
obj = bpy.context.object
obj.name = 'character_01_pambahay'
print('Source triangles',sum(len(p.vertices)-2 for p in obj.data.polygons))
bpy.ops.export_scene.gltf(filepath=str(model),export_format='GLB',export_yup=True)
flat_count = sum(not p.use_smooth for p in obj.data.polygons)
smooth_count = len(obj.data.polygons) - flat_count
report = inspect_character(model)
report.pop('within_3000_to_6000')
report['target_triangles'] = 8400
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
scene.view_settings.exposure = -.26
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


if '--body-only' not in sys.argv:
    render('face',-.32,1.578,.492)
render('three_quarter',-.78)
render('front',0)
render('side',-pi/2)
render('back',pi)
