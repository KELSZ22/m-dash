"""blender -b -t 4 -P tools/blender/export_recovery.py
Bake the in-place obstacle recoveries on the current bound runner rig.
Blender coordinates are X left, -Y forward, Z up. Times are 30 fps frames.
Gameplay owns all travel: planted feet slide back at the guided speed.
"""
import sys
from pathlib import Path
from math import radians, sin, cos
from mathutils import Vector as V, Quaternion as Q
import bpy

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from export_runner_base import body, bones, rig, scene, pose, point, X, Y, Z, root
from slide_ik import joint

FIELDS = ('h', 'lean', 'twist', 'bank', 'turn',
          'lx', 'lr', 'lz', 'lp', 'rx', 'rr', 'rz', 'rp',
          'las', 'laf', 'ras', 'raf', 'wx', 'wr', 'wz', 'ww')


def key(t, h, lean, left, right, arms, twist=0, bank=0, turn=0, wrist=(.2, .36, .5, 0)):
    """Feet: lateral, reach, ankle height, pitch. Arms: swing, flex per side.
    Wrist: half spread, reach, height, weight of the contact solve."""
    return t, dict(zip(FIELDS, (h, lean, twist, bank, turn, *left, *right, *arms, *wrist)))


def run_contact(t):
    # First frame of the Run clip: right foot strikes, left leg trails.
    return key(t, .83, 19, (.093,-.49,.48,82), (-.093,.34,.12,0), (22,94,-88,82), twist=9)


CLIMB = [
    key(0, .80,14, (.09,-.25,.34,45), (-.09,.12,.12,5), (30,80,-30,80)),
    key(1, .68,34, (.10,-.02,.34,25), (-.09,-.06,.13,20), (50,40,40,45), wrist=(.21,.42,.64,.8)),
    key(2, .57,56, (.11,.06,.27,12), (-.10,-.14,.14,38), (60,30,60,30), wrist=(.21,.44,.41,1)),
    key(3, .46,64, (.11,.12,.20,5), (-.10,-.16,.15,42), (40,40,40,40), wrist=(.21,.44,.23,1)),
    key(5, .50,56, (.11,.20,.118,0), (-.10,-.16,.19,42), (10,55,-10,60), wrist=(.21,.30,.16,.25)),
    key(7, .62,42, (.10,-.17,.13,12), (-.10,.10,.32,15), (-30,60,20,75), twist=-5),
    key(9, .71,32, (.09,-.52,.22,55), (-.10,.34,.34,0), (12,80,-40,75), twist=2),
    key(12, .77,27, (.09,-.50,.42,76), (-.10,.30,.36,2), (30,90,-66,78), twist=8),
    key(15, .80,22, (.093,-.49,.46,79), (-.093,.37,.23,-7), (28,94,-84,80), twist=9),
    run_contact(18),
]

CROUCH = [
    key(0, .79,10, (.09,-.25,.34,45), (-.09,.16,.12,0), (30,85,-20,80)),
    key(1, .67,-4, (.10,-.22,.32,42), (-.10,.12,.118,0), (52,100,40,105)),
    key(2, .48,6, (.12,-.16,.29,36), (-.12,.08,.118,0), (50,92,46,94)),
    key(3, .40,38, (.12,-.08,.27,28), (-.12,.0,.118,0), (40,80,38,82)),
    key(4, .41,64, (.12,.08,.24,14), (-.12,-.10,.12,8), (36,74,34,78)),
    key(6, .42,68, (.12,.30,.118,0), (-.11,-.42,.21,48), (18,80,52,62), twist=-7),
    key(8, .41,69, (.12,-.12,.12,6), (-.12,-.02,.25,28), (38,74,34,76)),
    key(10, .43,67, (.11,-.46,.21,50), (-.12,.30,.118,0), (54,62,16,80), twist=7),
    key(12, .48,60, (.12,-.06,.29,30), (-.12,-.12,.12,6), (40,82,40,84)),
    key(14, .63,43, (.10,.32,.118,0), (-.10,-.46,.30,60), (-30,75,46,88), twist=-7),
    key(16, .76,28, (.09,-.14,.12,8), (-.09,.10,.42,32), (-8,82,-24,82), twist=1),
    run_contact(18),
]

# Push off the obstacle towards +X (screen left), then drive out of the cut.
LEFT = [
    key(0, .80,8, (.09,-.22,.38,50), (-.11,.16,.12,0), (40,85,10,85)),
    key(1.5, .72,-6, (.13,-.08,.30,30), (-.17,.12,.118,0), (70,60,70,60),
        bank=-6, turn=4, wrist=(.21,.29,1.14,1)),
    key(3.5, .66,8, (.34,.06,.27,8), (-.40,.0,.13,14), (56,60,46,66),
        bank=15, turn=24, wrist=(.24,.27,1.04,.45)),
    key(5.5, .69,18, (.36,.12,.118,0), (-.50,-.22,.27,52), (-34,70,22,92), twist=-6, bank=16, turn=34),
    key(7.5, .68,22, (.02,-.06,.12,6), (-.22,-.12,.38,48), (-10,82,10,85), bank=9, turn=30),
    key(9.5, .74,22, (.03,-.36,.20,48), (-.09,.22,.36,14), (18,88,-46,80), twist=5, bank=2, turn=17),
    key(12, .81,20, (.09,-.49,.42,76), (-.093,.37,.18,-6), (26,93,-80,80), twist=9, turn=4),
    run_contact(14),
]


def mirror(keys):
    result = []
    for t, k in keys:
        m = dict(k)
        for a, b, sign in (('lx','rx',-1),('lr','rr',1),('lz','rz',1),('lp','rp',1),
                           ('las','ras',1),('laf','raf',1)):
            m[a], m[b] = sign*k[b], sign*k[a]
        for name in ('twist', 'bank', 'turn'):
            m[name] = -k[name]
        result.append((t, m))
    return result


def sample(keys, t):
    # Monotone cubic interpolation: smooth velocity without overshooting keys.
    def slope(k, f):
        if k in (0, len(keys)-1):
            return 0
        a = (keys[k][1][f]-keys[k-1][1][f])/(keys[k][0]-keys[k-1][0])
        b = (keys[k+1][1][f]-keys[k][1][f])/(keys[k+1][0]-keys[k][0])
        return 2*a*b/(a+b) if a*b > 0 else 0
    for i, ((t0, a), (t1, b)) in enumerate(zip(keys, keys[1:])):
        if t <= t1:
            d, u = t1-t0, (t-t0)/(t1-t0)
            return {f: a[f]+(b[f]-a[f])*u*u*(3-2*u) + d*u*(1-u)*(
                (1-u)*slope(i, f)-u*slope(i+1, f)) for f in FIELDS}


def solve(k, upright, contact_side=None):
    turn = Q(Z, radians(k['turn']))
    bank = Q(Y, radians(k['bank']))
    twist = radians(k['twist'])
    origin = V((0, 0, k['h']))
    hips = turn @ Q(Y, radians(k['bank']*.5)) @ Q(X, radians(k['lean']*.18)) @ Q(Z, -twist*.62)
    pose('Pelvis', hips, origin)
    pose('Spine', turn @ bank @ Q(X, radians(k['lean']*.9)))
    chest = turn @ bank @ Q(X, radians(k['lean'])) @ Q(Z, twist)
    pose('Chest', chest)
    # Keep the gaze close to the course, even in a folded crouch.
    gaze = Q(Z, radians(k['turn']*.35))
    pose('Neck', gaze @ Q(Y, radians(k['bank']*.5)) @ Q(X, radians(k['lean']*.66)))
    pose('Head', gaze @ Q(Y, radians(k['bank']*.2)) @ Q(X, radians(k['lean']*.36)))
    for sign, side, p in ((1, '.L', 'l'), (-1, '.R', 'r')):
        pose('Clavicle'+side, chest)
        joint_leg(side, sign, turn, k[p+'x'], k[p+'r'], k[p+'z'], k[p+'p'])
        upper, flex = radians(k[p+'as']), radians(k[p+'af'])
        lower = upper+flex
        a = (turn @ V((sign*.32, -sin(upper), -cos(upper)))).normalized()
        b = (turn @ V((-sign*.15, -sin(lower), -cos(lower)))).normalized()
        shoulder = rig.pose.bones['UpperArm'+side].head.copy()
        elbow = shoulder+a*bones['UpperArm'+side].length
        free = elbow+b*bones['Forearm'+side].length
        weight = k['ww'] if contact_side in (None, side) else 0
        target = free.lerp(V((sign*k['wx'], -k['wr'], k['wz'])), weight)
        # The free arm's own elbow defines the bend plane. Contacts flare outwards.
        pole = (elbow-(shoulder+free)*.5).normalized().lerp(V((sign*.8, .5, -.2)), weight*.7)
        joint('UpperArm'+side, 'Forearm'+side, target, pole)
        palm = V((0, -.3, 1)) if upright else V((0, -1, .15))
        point('Hand'+side, b.lerp(palm, weight))
    return hips, origin


def joint_leg(side, sign, turn, x, reach, height, pitch):
    # Knees track the hips through the cut. slide_ik treats Thigh.R as the
    # folded support leg, so solve both legs symmetrically here.
    hip = rig.pose.bones['Thigh'+side].head
    axis = V((x, -reach, height))-hip
    a, b = bones['Thigh'+side].length, bones['Shin'+side].length
    d = min(axis.length, a+b-.001)
    d = max(d, abs(a-b)+.03)
    axis.normalize()
    pole = turn @ V((sign*.13, -1, 0))
    bend = (pole-axis*pole.dot(axis)).normalized()
    along = (d*d+a*a-b*b)/(2*d)
    knee = axis*along+bend*max(0, a*a-along*along)**.5
    point('Thigh'+side, knee)
    point('Shin'+side, axis*d-knee)
    for part in ('Foot', 'Toes'):
        pose(part+side, turn @ Q(X, radians(pitch)))


# Frame 0 of each clip starts on a 30 fps boundary. Gaps are not exported.
TAKES = [('ClimbOverRecovery', 0, CLIMB), ('CrouchRecovery', 20, CROUCH),
         ('LaneRedirectLeft', 40, LEFT), ('LaneRedirectRight', 56, mirror(LEFT))]


def export(take, takes, contact_side=None):
    scene.frame_end = int((takes[-1][1] + takes[-1][2][-1][0])*2)
    for name, start, keys in takes:
        scene.timeline_markers.new(name, frame=start*2)
        for frame in range(int(keys[-1][0]*2)+1):
            scene.frame_set(start*2+frame)
            k = sample(keys, frame/2)
            hips, origin = solve(k, name.startswith(('Lane', 'Hit')), contact_side)
            mesh = body.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
            bottom = min(v.co.z for v in mesh.vertices)
            # Only push out of the support plane; airborne keys keep their height.
            # Child rotations are local, so moving the pelvis carries the feet too.
            pose('Pelvis', hips, origin+Z*max(0, .010-bottom))

    rig.animation_data.action.name = take
    out = root/'.godot'/take
    out.mkdir(parents=True, exist_ok=True)
    bpy.context.view_layer.objects.active = rig
    scene.frame_set(6)
    bpy.ops.wm.save_as_mainfile(filepath=str(out/f'{take}.blend'), compress=True)
    assert 'FINISHED' in bpy.ops.export_scene.gltf(
        filepath=str(out/f'{take}.glb'), use_selection=True, export_format='GLB',
        export_yup=True, export_skins=True, export_animations=True,
        export_animation_mode='ACTIVE_ACTIONS', export_frame_range=True,
        export_force_sampling=True, export_anim_single_armature=True)


if __name__ == "__main__":
    export('recovery', TAKES)
