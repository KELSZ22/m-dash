"""blender -b -t 4 -P tools/blender/export_dash.py
Reuses the runner's temporary skin and absolute-to-local pose conversion.
The editable take uses 48 intervals at 60 fps for the 24-frame reference.
"""
import sys
from pathlib import Path
from math import radians, sin, cos, sqrt
from mathutils import Vector as V, Quaternion as Q
import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from export_runner_base import body, bones, rig, scene, pose, point, X, Z, root

# Frame, hips, lean, twist, left and right ankle (reach, height, pitch),
# upper arm swing and elbow bend per side. Negative reach trails the hips.
keys = [
    (0, .83, 19, 8, -.55,.45,74, .32,.12,0, 24,92, -76,85),
    (3, .58, 42, 2, -.43,.21,36, .21,.12,0, -24,45, -47,61),
    (5, .72, 44,-7, -.72,.24,53, .07,.31,37, -69,24, 4,88),
    (7, .67, 56,-11, -.82,.23,54, .02,.36,52, -94,12, -22,92),
    (9, .63, 59,-14, -.86,.24,60, -.06,.33,66, -99,9, -30,98),
    (11, .66, 57,-10, -.82,.23,55, .05,.38,45, -92,16, -18,85),
    (13, .69, 54,-8, -.78,.22,49, .11,.34,40, -89,18, -16,82),
    (15, .67, 56,-11, -.82,.23,54, .02,.36,52, -94,12, -22,92),
    (17, .72, 43,-6, -.55,.29,64, .38,.12,0, -73,31, -8,81),
    (19, .58, 38, 3, -.35,.2,33, .16,.12,0, -31,53, -36,57),
    (21, .71, 29, 7, -.36,.31,55, -.06,.12,0, 4,81, -54,76),
    (24, .83, 19, 9, -.49,.48,82, .34,.12,0, 22,94, -88,82),
]


def sample(t):
    for a, b in zip(keys, keys[1:]):
        if t <= b[0]:
            u = (t-a[0])/(b[0]-a[0])
            return [x+(y-x)*u*u*(3-2*u) for x,y in zip(a[1:], b[1:])]


def leg(side, sign, reach, height, pitch):
    hip = rig.pose.bones['Thigh'+side].head
    axis = V((sign*.093, -reach, height))-hip
    l1, l2 = bones['Thigh'+side].length, bones['Shin'+side].length
    d = min(axis.length, l1+l2-.001)
    axis.normalize()
    pole = V((sign*.13, -1, 0))
    bend = (pole-axis*pole.dot(axis)).normalized()
    along = (d*d+l1*l1-l2*l2)/(2*d)
    knee = axis*along+bend*sqrt(max(0, l1*l1-along*along))
    point('Thigh'+side, knee)
    point('Shin'+side, axis*d-knee)
    for part in ('Foot', 'Toes'):
        pose(part+side, Q(X,radians(pitch)))


scene.frame_end = 48
for frame in range(49):
    scene.frame_set(frame)
    height, lean, twist, *limbs = sample(frame/2)
    yaw = radians(twist)
    hips = Q(Z,-yaw*.62)
    pose('Pelvis', hips, V((0,0,height)))
    pose('Spine', Q(X,radians(lean*.90)))
    chest = Q(X,radians(lean)) @ Q(Z,yaw)
    pose('Chest', chest)
    pose('Neck', Q(X,radians(lean*.60)))
    pose('Head', Q(X,radians(lean*.24)))
    for i, (sign, side) in enumerate(((1,'.L'),(-1,'.R'))):
        leg(side, sign, *limbs[i*3:i*3+3])
        pose('Clavicle'+side, chest)
        upper, flex = map(radians, limbs[6+i*2:8+i*2])
        lower = upper+flex
        point('UpperArm'+side, V((sign*.32,-sin(upper),-cos(upper))))
        for part in ('Forearm', 'Hand'):
            point(part+side, V((-sign*.15,-sin(lower),-cos(lower))))
    # Ground the actual skinned shoe, including the rolled toe.
    mesh = body.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    bottom = min(v.co.z for v in mesh.vertices)
    # The ankle sweeps fastest during push-off. Leave room for subframe rotation.
    clearance = .017 if 6 <= frame <= 11 else .009
    pose('Pelvis', hips, V((0,0,height-bottom+clearance)))

rig.animation_data.action.name = 'Dash'
out = root/'.godot'/'dash'
out.mkdir(parents=True, exist_ok=True)
bpy.context.view_layer.objects.active = rig
scene.frame_set(22)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'dash.blend'), compress=True)
assert 'FINISHED' in bpy.ops.export_scene.gltf(
    filepath=str(out/'dash.glb'), use_selection=True, export_format='GLB',
    export_yup=True, export_skins=True, export_animations=True,
    export_animation_mode='ACTIVE_ACTIONS', export_frame_range=True,
    export_force_sampling=True, export_anim_single_armature=True)
