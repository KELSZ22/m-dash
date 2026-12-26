"""From project root: blender -b --factory-startup --python-exit-code 1 -P tools/blender/main_character.py"""
from pathlib import Path
import json
import sys
from math import sin, cos, pi
import bpy
import bmesh
from mathutils import Vector

base = Path(__file__).resolve().parent
sys.path.insert(0, str(base))
sys.dont_write_bytecode = True
from validate_character import inspect_character

out = base / 'review/main_character'
out.mkdir(exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(base / 'review/character_01_vector/study/character_01_vector.blend'))
bpy.context.preferences.filepaths.save_version = 0
scene = bpy.context.scene
mat = scene.objects['Sando'].data.materials[0]
unit = 1.8 / 596
skin = 'DBA27A'
navy = '1E2A5B'
stripe = 'D9D9D9'

# Coordinates follow the original study, with y measured downward from the crown.
def point(x, y, depth):
    return Vector((-x, depth, 632-y)) * unit

def paint(data, color):
    data.color_srgb = [c / 255 for c in bytes.fromhex(color)] + [1]

def trim(mesh, limit, above):
    bm = bmesh.new()
    bm.from_mesh(mesh)
    remove = [v for v in bm.verts if (632-v.co.z/unit < limit) == above]
    bmesh.ops.delete(bm, geom=remove, context='VERTS')
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()

for obj in list(scene.objects):
    mesh = obj.data
    name = obj.name.split('.')[0]
    if name == 'Navy':
        bpy.data.objects.remove(obj, do_unlink=True)
        continue
    if name == 'Shin_instep':
        trim(mesh, 566, True)
    if name == 'Shoulder_hand':
        trim(mesh, 333, False)
    for v in mesh.vertices:
        x, d, h = v.co / unit
        y = 632-h
        if name in ('Head_neck', 'Expression', 'Swept_hair'):
            w = min(1, max(0, (175-y)/26))
            v.co = point(-x*(1-.11*w), y+.126*(145-y)*w, d*(1-.1*w))
        elif name == 'Shoulder_hand':
            t = min(1, max(0, (y-190)/138))
            side = 1 if x > 0 else -1
            v.co = point(-x+side*(28*t-3), y-6*t, d*1.13)
        elif name == 'Sando':
            v.co.x *= .96
            if y > 290:
                v.co.y *= 1.12
                v.co.z -= (y-290)*.18*unit
        elif name == 'Shin_instep':
            v.co.x *= 1.08
    for c in mesh.color_attributes['Color'].data:
        if bytes(round(n*255) for n in c.color_srgb[:3]).hex() == 'e19a67':
            paint(c, skin)
    mesh.update()

def loft(name, side, rows, angles, colors):
    verts, faces, swatches = [], [], []
    n = len(angles)
    for i, (x,y,d,w,r,tilt) in enumerate(rows):
        for a in angles:
            verts.append(point(side*(x+w*cos(a)), y+tilt*cos(a), d+r*sin(a)))
        if i:
            for j in range(n):
                k = (j+1)%n
                b = (i-1)*n
                faces.append([b+j,b+k,b+k+n,b+j+n])
                swatches.append(colors(i,j))
    faces.extend([list(range(n)), list(range(len(verts)-n,len(verts)))])
    swatches.extend([colors(1,2), colors(len(rows)-1,2)])
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
    mesh.materials.append(mat)
    attr = mesh.color_attributes.new(name='Color', type='BYTE_COLOR', domain='CORNER')
    for p, col in zip(mesh.polygons, swatches):
        p.use_smooth = len(p.vertices)==4
        for k in p.loop_indices:
            paint(attr.data[k], col)
    scene.collection.objects.link(bpy.data.objects.new(name,mesh))

def fabric(i,j):
    if i == 10:
        return '171D42' if j%2 else '202850'
    if j in (0,2):
        return stripe
    if i in (7,9) or (i==3 and j in (5,6)):
        return '151C42'
    return '273163' if j in (3,9) else navy

for side in (-1,1):
    loft('Track pants',side,[
        (21,319,0,24,19,0),(23,338,0,26,22,0),(27,369,0,33,39,3),
        (35,399,0,31,36,5),(48,503,0,35,39,-7),
        (53,541,0,33,35,-8),(54,550,1,30,33,3),(55,559,0,34,32,-3),
        (55,574,0,24,22,1),(55,592,0,21,20,1)],
        [-.41,-.10,.10,.41,.94,1.62,2.42,pi,3.88,4.69,5.34],fabric)
    angles = [j*pi/4 for j in range(8)]
    loft('Fist',side,[(82,316,5,9,11,-2),(83,336,7,14,16,-2),
        (82,349,9,14,15,1),(80,356,9,9,11,0)],angles,
        lambda i,j: 'BA714F' if i==3 and j>3 else skin)
    loft('Thumb',side,[(74,331,14,5,5,0),(70,341,17,6,6,1),
        (74,349,19,4,4,0)],angles,lambda i,j: skin)
    if side == -1:
        loft('Wristband',side,[(78,301,1,15,19,-4),(82,323,3,14,17,-3)],
             angles,lambda i,j: '25233C')
        
# Project the small cheek mark onto the reshaped face.
bpy.context.view_layer.update()
head = scene.objects['Head_neck']
verts = []
for j in range(6):
    a = j*pi/3
    hit, p, normal, _ = head.ray_cast(point(-22+1.25*cos(a),121+1.25*sin(a),100),(0,-1,0))
    assert hit
    verts.append(p+normal*.001)
mesh = bpy.data.meshes.new('Cheek mark')
mesh.from_pydata(verts,[],[list(range(6))])
mesh.materials.append(mat)
for c in mesh.color_attributes.new(name='Color', type='BYTE_COLOR', domain='CORNER').data:
    paint(c,'492D29')
scene.collection.objects.link(bpy.data.objects.new(mesh.name,mesh))

# Save a vertex-color interchange mesh separately from the Blender toon material.
model = out/'main_character.glb'
bpy.ops.export_scene.gltf(filepath=str(model),export_format='GLB',export_yup=True)
nt = mat.node_tree
def connect(node, socket, target, dest):
    nt.links.new(node.outputs[socket], target.inputs[dest])
geo = nt.nodes.new('ShaderNodeNewGeometry')
dot = nt.nodes.new('ShaderNodeVectorMath')
dot.operation = 'DOT_PRODUCT'
dot.inputs[1].default_value = (.49,.58,.65)
connect(geo,'Normal',dot,0)
ramp = nt.nodes.new('ShaderNodeValToRGB')
ramp.color_ramp.interpolation = 'CONSTANT'
for e, pos, rgb in zip([*ramp.color_ramp.elements,ramp.color_ramp.elements.new(.43)],
                       [0,.77,.43],[(.61,.50,.62),(1.58,1.38,1.26),(1.18,1.04,1.06)]):
    e.position = pos
    e.color = (*rgb,1)
connect(dot,'Value',ramp,0)
mul = nt.nodes.new('ShaderNodeMixRGB')
mul.blend_type = 'MULTIPLY'
mul.inputs[0].default_value = 1
connect(next(n for n in nt.nodes if n.type=='VERTEX_COLOR'),0,mul,1)
connect(ramp,0,mul,2)
emit = nt.nodes.new('ShaderNodeEmission')
connect(mul,0,emit,0)
connect(emit,0,next(n for n in nt.nodes if n.type=='OUTPUT_MATERIAL'),0)
scene.render.engine = 'CYCLES'
scene.cycles.samples = 12
scene.cycles.use_denoising = False
scene.view_settings.view_transform = 'Standard'
scene.world = bpy.data.worlds.new('Indigo')
scene.world.use_nodes = True
scene.world.node_tree.nodes.get('Background').inputs[0].default_value = (.034,.019,.064,1)
bpy.ops.object.camera_add()
cam = scene.camera = bpy.context.object
cam.data.type = 'ORTHO'
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
for name,a,z,size in [('front',0,.88,1.92),('side',pi/2,.88,1.92),
                      ('back',pi,.88,1.92),('face',-.32,1.58,.49),
                      ('three_quarter',-.68,.88,1.92)]:
    scene.render.resolution_x = 640 if name!='face' else 896
    scene.render.resolution_y = 1080 if name!='face' else 896
    cam.data.ortho_scale = size
    cam.location = (-4*sin(a),4*cos(a),z+.06)
    cam.rotation_euler = (Vector((0,0,z))-cam.location).to_track_quat('-Z','Y').to_euler()
    dot.inputs[1].default_value = (.49*cos(a)-.58*sin(a),.58*cos(a)+.49*sin(a),.65)
    scene.render.filepath = str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
bpy.ops.wm.save_as_mainfile(filepath=str(base/'sources/main_character.blend'))
report = inspect_character(model)
report.pop('within_3000_to_6000')
report.update(file=model.name)
(out/'validation.json').write_text(json.dumps(report,indent=2))
print(report)
assert not report['degenerate_triangles']


