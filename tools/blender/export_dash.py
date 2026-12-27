"""blender -b -t 4 -P tools/blender/export_dash.py
Reuses the runner's bound skin and absolute-to-local pose conversion.
The editable take uses 48 intervals at 60 fps for the 24-frame reference.
"""
import sys
from pathlib import Path
from math import radians, sin, cos, sqrt
from mathutils import Vector as V, Quaternion as Q
import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from export_runner_base import body, bones, rig, scene, pose, point, X, Y, Z, root

# Frame, hips, pitch, twist, bank, drive, then each ankle (forward, height,
# pitch) and each arm (swing, elbow flexion). The foot on the left sweeps
# back as the right knee drives through. Frames 7 and 15 share one pose.
hold = (.638, 63,-17,-10,1, -.83,.245,57, .054,.352,56, -105,14, -28,106)
keys = [
    (0, .828,22,9,0,0, -.155,.225,40, .105,.12,0, 0,78, -52,79),
    (2, .635,39,5,-2,.15, -.31,.22,41, .15,.12,0, -12,63, -55,72),
    (3, .505,49,0,-5,.33, -.395,.208,33, .126,.12,0, -40,37, -24,62),
    (4, .571,52,-6,-7,.52, -.56,.215,41, .08,.235,25, -68,26, -5,75),
    (5, .698,55,-11,-9,.72, -.72,.241,50, .076,.348,42, -86,18, -4,94),
    (7, *hold),
    (9, .599,67,-21,-13,1, -.88,.249,62, .012,.358,62, -110,11, -37,110),
    (11,.637,64,-16,-10,1, -.83,.245,57, .028,.366,53, -104,15, -27,103),
    (13,.665,60,-13,-7,.96, -.79,.236,51, .082,.365,51, -99,19, -16,96),
    (15,*hold),
    (16,.685,56,-12,-8,.83, -.69,.276,63, .19,.325,36, -84,27, -16,88),
    (17,.713,47,-6,-5,.58, -.59,.328,73, .36,.25,19, -55,48, -22,79),
    (18,.692,42,0,-3,.37, -.50,.385,83, .43,.147,4, -26,69, -32,70),
    (19,.634,38,4,-2,.28, -.40,.406,89, .31,.12,0, -6,79, -45,69),
    (20,.642,34,3,-1,.20, -.29,.45,91, .075,.12,0, -9,73, -39,69),
    (21,.69,31,0,0,.14, -.12,.49,84, -.18,.12,0, -27,69, -20,71),
    (22,.75,27,-4,0,.08, .135,.45,56, -.43,.19,38, -52,72, 1,81),
    (22.5,.782,25,-6,0,.05, .27,.328,35, -.54,.224,56, -66,76, 10,86),
    (23,.804,24,-8,0,.03, .394,.186,14, -.62,.346,71, -77,79, 17,92),
    (24,.828,22,-9,0,0, .392,.12,0, -.652,.548,90, -88,82, 22,94),
]
by_frame = {key[0]: key for key in keys}


def tangent(index, channel):
    # Match the loop seam. Flatten only reversals so the launch doesn't
    # pause between the compression, drive and extension keys.
    if index in (0, len(keys)-1):
        return 0
    key = keys[index]
    prev, nxt = keys[index-1], keys[index+1]
    if key[0] in (7,15):
        prev, nxt = by_frame[13], by_frame[9]
        left = (key[channel]-prev[channel])/2
        right = (nxt[channel]-key[channel])/2
    else:
        left = (key[channel]-prev[channel])/(key[0]-prev[0])
        right = (nxt[channel]-key[channel])/(nxt[0]-key[0])
    return 2*left*right/(left+right) if left*right > 0 else 0


def sample(t):
    for i,(a,b) in enumerate(zip(keys,keys[1:])):
        if t <= b[0]:
            span = b[0]-a[0]
            u = (t-a[0])/span
            return [x+(y-x)*u*u*(3-2*u)+span*u*(1-u)*(
                (1-u)*tangent(i,j)-u*tangent(i+1,j))
                for j,(x,y) in enumerate(zip(a[1:],b[1:]),1)]


def leg(side, sign, drive, reach, height, pitch):
    hip = rig.pose.bones['Thigh'+side].head
    axis = V((sign*(.093+.062*drive), -reach, height))-hip
    l1, l2 = bones['Thigh'+side].length, bones['Shin'+side].length
    d = min(axis.length, l1+l2-.001)
    axis.normalize()
    pole = V((sign*(.13+.11*drive), -1, 0))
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
    height, lean, twist, bank, drive, *limbs = sample(frame/2)
    yaw = radians(twist)
    hips = Q(Z,-yaw*.62) @ Q(X,radians(8+22*drive))
    pose('Pelvis', hips, V((0,0,height)))
    pose('Spine', Q(Y,radians(bank*.75)) @ Q(X,radians(lean-2)))
    chest = Q(Y,radians(bank)) @ Q(X,radians(lean)) @ Q(Z,yaw)
    pose('Chest', chest)
    pose('Neck', Q(X,radians(lean*.49)))
    pose('Head', Q(X,radians(lean*.208)))
    for i, (sign, side) in enumerate(((1,'.L'),(-1,'.R'))):
        leg(side, sign, drive, *limbs[i*3:i*3+3])
        pose('Clavicle'+side, chest)
        upper, flex = map(radians, limbs[6+i*2:8+i*2])
        lower = upper+flex
        # Open a gap between the trailing arm and the torso in chase view.
        spread = .32 + drive*(.44 if sign > 0 else .34)
        point('UpperArm'+side, V((sign*spread,-sin(upper),-cos(upper))))
        inward = -.15 + drive*(.48 if sign > 0 else -.22)
        point('Forearm'+side, V((sign*inward,-sin(lower),-cos(lower))))
        point('Hand'+side, V((sign*inward,-sin(lower-.12),-cos(lower-.12))))
    # Ground the actual skinned shoe, including the rolled toe.
    mesh = body.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    bottom = min(v.co.z for v in mesh.vertices)
    # The ankle sweeps fastest during push-off. Leave room for subframe rotation.
    clearance = .017 if 6 <= frame <= 11 or 44 <= frame <= 47 else .009
    pose('Pelvis', hips, V((0,0,height-bottom+clearance)))

rig.animation_data.action.name = 'Dash'
out = root/'.godot'/'dash'
out.mkdir(parents=True, exist_ok=True)
bpy.context.view_layer.objects.active = rig
for name, frame in [('DashStart',0),('DashAccelerate',6),('DashSustain',14),
                    ('DashDecelerate',30),('DashRecovery',38),('Run',48)]:
    scene.timeline_markers.new(name, frame=frame)
scene.frame_set(18)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'dash.blend'), compress=True)
assert 'FINISHED' in bpy.ops.export_scene.gltf(
    filepath=str(out/'dash.glb'), use_selection=True, export_format='GLB',
    export_yup=True, export_skins=True, export_animations=True,
    export_animation_mode='ACTIVE_ACTIONS', export_frame_range=True,
    export_force_sampling=True, export_anim_single_armature=True)
