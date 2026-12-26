"""blender -b -t 4 -P tools/blender/export_slide.py
Bake a coordinated, in-place slide on the current bound runner rig.
Blender coordinates are X lateral, -Y forward, Z up.
"""
import sys
from pathlib import Path
from math import radians, sin, cos, tau
import bpy
from mathutils import Vector as V, Quaternion as Q

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from export_runner_base import body, bones, rig, scene, pose, point, X, Z, root
from slide_ik import joint, orient

# Reference frames 4..28, with a separate impact take after the run strike.
# Hip height, torso pitch/bank/yaw, glide weight, lead reach/height/pitch,
# trail reach/height/pitch, balance arm swing/flex, support wrist XYZ.
# Reach is positive toward the course. Wrist coordinates are in Blender space.
glide = (.098,-51,-25,-24,1, .758,.110,-48, -.218,.052,27, 0,0, -.485,.659,.046)
keys = [
    (0, (.828,22,0,-9,0, .392,.12,0, -.65,.548,90, -88,82, -.22,-.32,1.23)),
    (2, (.617,39,-4,-6,.05, .24,.12,0, -.46,.29,55, -58,69, -.34,-.39,.79)),
    (4, (.365,21,-14,-12,.36, .411,.12,-9, -.341,.178,27, -18,49, -.46,-.035,.32)),
    (6, (.163,-27,-24,-21,.85, .687,.117,-34, -.26,.092,21, 38,32, -.49,.445,.067)),
    (8, glide),
    (10, (.107,-54,-26,-27,1, .761,.110,-48, -.217,.052,27, 0,0, -.485,.659,.046)),
    (12, (.102,-52,-25,-24,1, .759,.110,-48, -.218,.052,27, 0,0, -.485,.659,.046)),
    (14, (.098,-49,-24,-21,1, .755,.110,-48, -.22,.052,27, 0,0, -.485,.659,.046)),
    (16, glide),
    (18, (.166,-21,-21,-19,.81, .628,.119,-26, -.267,.103,21, 42,29, -.49,.418,.09)),
    (20, (.398,27,-11,-6,.31, .21,.12,0, -.319,.193,30, -15,53, -.35,-.09,.44)),
    (22, (.66,32,-4,4,.03, -.18,.216,33, .06,.125,3, 6,78, -.32,.09,.85)),
    (24, (.828,22,0,9,0, -.652,.548,90, .392,.12,0, 22,94, -.27,.21,1.064)),
    (26, glide),
    (28, (.117,-60,-22,-32,1, .723,.11,-48, -.218,.052,27, 0,0, -.51,.675,.046)),
    (30, (.104,-55,-26,-27,1, .75,.11,-48, -.218,.052,27, 0,0, -.485,.659,.046)),
    (32, glide),
]


def sample(t):
    # Shape-preserving cubic tangents carry momentum across intermediate keys.
    for i, (a, b) in enumerate(zip(keys, keys[1:])):
        if t <= b[0]:
            u = (t-a[0])/2
            def slope(k, j):
                if k in (0, 4, 8, 12, 13, len(keys)-1):
                    return 0
                left = keys[k][1][j]-keys[k-1][1][j]
                right = keys[k+1][1][j]-keys[k][1][j]
                return 2*left*right/(left+right) if left*right > 0 else 0
            return [x+(y-x)*u*u*(3-2*u)+u*(1-u)*(
                (1-u)*slope(i,j)-u*slope(i+1,j)) for j,(x,y) in enumerate(zip(a[1], b[1]))]


def key_frame(t):
    (h, lean, bank, yaw, weight, lead, lead_z, lead_pitch, trail, lift, pitch,
     swing, flex, x, y, z) = sample(t)
    # Resolve the whole pose from the keyed contacts, preserving the study's
    # twist around the supporting knee and its heel and palm orientations.
    stride = -7 if t >= 16 else 7
    hip = orient(8-34*weight, -10*weight, stride*(1-weight)-6*weight)
    origin = V((0,0,h))
    pose('Pelvis', hip, origin)
    chest = orient(lean,bank,yaw)
    pose('Spine', orient(lean-3-2*weight,bank*.96,yaw*.625))
    pose('Chest', chest)
    pose('Neck', orient(10-27*weight,bank*.48,yaw*.5))
    pose('Head', orient(4+4*weight+(lean+51)*weight*.15,bank*.2,yaw*.375))
    for side in ('.L','.R'):
        pose('Clavicle'+side, chest)
    joint('Thigh.L','Shin.L',(.093+.267*weight,-lead,lead_z),(.14+.04*weight,-1+.8*weight,weight))
    shin = joint('Thigh.R','Shin.R',(-.093-.321*weight,-trail,lift),(-.14-.16*weight,-1,-.034*weight))
    for part in ('Foot','Toes'):
        pose(part+'.L', orient(lead_pitch,8*weight,20*weight))
        pose(part+'.R', Q(X,radians(pitch)).slerp(shin @ Q(X,radians(pitch)),weight))
    upper, lower = radians(swing), radians(swing+flex)
    sweep = min(lean+51, 28)*.018
    for part, start, end in [
            ('UpperArm.L',(.33,-sin(upper),-cos(upper)),(.83,-.54,-.09+sweep)),
            ('Forearm.L',(-.2,-sin(lower),-cos(lower)),(.6,-.79,-.26+sweep)),
            ('Hand.L',(-.2,-sin(lower),-cos(lower)),(.55,-.8,-.35+sweep))]:
        point(part,V(start).lerp(V(end),weight))
    wrist = V((x,y,z))
    if 2 < t < 8:
        # Extend into the deeper brace without locking the elbow mid-drop.
        shoulder = rig.pose.bones['UpperArm.R'].head
        phase = (t-2)/6
        flexion = radians(27 + 66*max(0,1-2*phase)**2 + 3*max(0,2*phase-1)**2)
        a, b = bones['UpperArm.R'].length, bones['Forearm.R'].length
        reach = (a*a + b*b + 2*a*b*cos(flexion))**.5
        wrist = shoulder + (wrist-shoulder).normalized()*reach
    elif 16 < t < 22:
        # Ease the brace into an elbow bend before the wrist swings under
        # the shoulder. A reach clamp alone would lock and then snap open.
        shoulder = rig.pose.bones['UpperArm.R'].head
        phase = (t-16)/6
        reach = .451 + .026*sin(phase*tau) - .067*phase
        release = max(0, (t-20)/2)
        guided = shoulder + (wrist-shoulder).normalized()*reach
        wrist = guided.lerp(wrist,release*release*(3-2*release))
    joint('UpperArm.R','Forearm.R',wrist,(-.35,.95,0))
    axis = V((-.54,.84,-.083)).normalized()
    rest = bones['Hand.R'].tail_local-bones['Hand.R'].head_local
    brace = Q(axis,radians(69)) @ rest.rotation_difference(axis)
    pose('Hand.R', rest.rotation_difference(V((-.18,-1,-.16))).slerp(brace,weight))
    mesh = body.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    bottom = min(v.co.z for v in mesh.vertices)
    # Extra clearance through fast interpolated changes of support.
    clearance = .004 + .008*(1-weight)
    pose('Pelvis', hip, origin+Z*(clearance-bottom))


scene.frame_end = 64
for frame in range(65):
    scene.frame_set(frame)
    key_frame(frame/2)
rig.animation_data.action.name = 'Slide'
for name, frame in [('SlideEnter',0),('SlideSustain',16),('SlideExit',32),('Run',48),('HitSlide',52)]:
    scene.timeline_markers.new(name, frame=frame)
out = root/'.godot'/'slide'
out.mkdir(parents=True, exist_ok=True)
bpy.context.view_layer.objects.active = rig
scene.frame_set(16)
bpy.ops.wm.save_as_mainfile(filepath=str(out/'slide.blend'), compress=True)
assert 'FINISHED' in bpy.ops.export_scene.gltf(
    filepath=str(out/'slide.glb'), use_selection=True, export_format='GLB',
    export_yup=True, export_skins=True, export_animations=True,
    export_animation_mode='ACTIVE_ACTIONS', export_frame_range=True,
    export_force_sampling=True, export_anim_single_armature=True)
