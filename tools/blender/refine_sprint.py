"""From the project root, run Blender in background with --python tools/blender/refine_sprint.py.
Then run godot --headless --script tools/build_urgent_sprint.gd.
"""
import json
from math import cos, radians, sin, tau
from pathlib import Path

import bpy
from mathutils import Euler, Quaternion

ROOT = Path(__file__).resolve().parents[2]
REVIEW = ROOT / "tools/blender/review"
OUTPUT = REVIEW / "urgent_sprint"
SAMPLES = 128
# Source action, extra lumbar pitch, rib turn, upper arm drive, heel lift (degrees).
PROFILES = {
    "Run": ("Normal", 7.0, 3.1, 7.0, 2.0),
    "Sprint": ("Pressure", 7.3, 3.6, 7.5, 2.8),
    "PressureSprint": ("Pressure", 10.0, 5.0, 10.0, 3.5),
    "DashSprint": ("Maximum", 9.0, 4.5, 9.0, 4.0),
}


def rotate(pitch=0, yaw=0, bank=0):
    # Athlete faces -Y. Keep the three axes in armature space.
    return Euler(tuple(map(radians, (pitch, -bank, yaw))), "XYZ").to_quaternion()


def accents(phase, pitch, twist, reach, lift):
    angle = phase * tau
    load = cos(2 * angle - 1.52)
    ribs = cos(angle + .18)
    offsets = {
        "Spine": rotate(pitch + .35 * load, .5 * twist * cos(angle + .47), .75 * ribs),
        "Chest": rotate(pitch + .55 * load, twist * ribs, 1.9 * cos(angle - .24)),
        "Neck": rotate(.36 * pitch - .45 * load, .2 * twist * ribs),
        "Head": Quaternion(),
    }
    for side, sign in ((".L", 1), (".R", -1)):
        t = (phase + (0 if sign == 1 else .5)) % 1
        stroke = cos(tau * (t + .092 + .006 * sign))
        # The scapula follows the ribs. Open the returning elbow before
        # the arm swings past the hip, then draw the lead fist inward.
        offsets["Clavicle" + side] = rotate(
            pitch, (twist + 1.5) * cos(angle - .05), 2.4 * cos(angle - .35))
        offsets["UpperArm" + side] = rotate(
            reach * stroke + sign * .65, -sign * (2.0 + 2.6 * stroke),
            sign * (3.8 + 1.9 * sin(tau * t)))
        # Confine heel pickup to free flight. Keep both the strike and
        # the accelerated contact window used by the runtime IK intact.
        pickup = sin((t - .36) * tau / .8) ** 2 if .36 < t < .76 else 0
        offsets["Thigh" + side] = rotate(-.48 * lift * pickup)
        offsets["Shin" + side] = rotate(lift * pickup)
        offsets["Foot" + side] = rotate(.32 * lift * pickup)
    return offsets


def curve_keys(action, bone):
    curves = action.layers[0].strips[0].channelbags[0].fcurves
    path = bone.path_from_id("rotation_quaternion")
    return [curves.find(path, index=i).keyframe_points for i in range(4)]


def refine(rig, name, source, *params):
    action = bpy.data.actions["Sprint • " + source].copy()
    action.name = "Urgent • " + name
    action.use_fake_user = True
    rig.animation_data.action = action
    scene = bpy.context.scene
    samples = {bone: [] for bone in accents(0, *params)}
    for i in range(SAMPLES):
        time = 1 + 48 * i / SAMPLES
        scene.frame_set(int(time), subframe=time % 1)
        offsets = accents(i / SAMPLES, *params)
        for bone, delta in offsets.items():
            pose = rig.pose.bones[bone]
            world = pose.matrix.to_quaternion()
            parent = offsets.get(pose.parent.name, Quaternion())
            # Cancel the parent's correction once, then convert to bone space.
            q = pose.rotation_quaternion @ world.inverted() @ parent.inverted() @ delta @ world
            q.normalize()
            if i and samples[bone][-1].dot(q) < 0:
                q.negate()
            samples[bone].append(q)

    # Match the in/out derivative across the duplicate seam key. Use the
    # same keys for Godot, where the rotations use spherical interpolation.
    for bone, values in samples.items():
        assert values[0].dot(values[-1]) > 0
        for axis, keys in enumerate(curve_keys(action, rig.pose.bones[bone])):
            assert len(keys) == SAMPLES + 1
            for i, key in enumerate(keys):
                x = key.co.x
                y = values[i % SAMPLES][axis]
                dy = (values[(i + 1) % SAMPLES][axis] - values[i - 1][axis]) / 6
                dx = 48 / SAMPLES / 3
                key.co.y = y
                key.interpolation = "BEZIER"
                key.handle_left_type = key.handle_right_type = "FREE"
                key.handle_left = (x - dx, y - dy)
                key.handle_right = (x + dx, y + dy)
    action.update_tag()
    return {bone: [list(q) for q in values] for bone, values in samples.items()}


bpy.ops.wm.open_mainfile(filepath=str(REVIEW / "fluid_sprint/fluid_sprint.blend"))
athlete = bpy.data.objects["Athlete"]
clips = {name: refine(athlete, name, *profile) for name, profile in PROFILES.items()}
athlete.animation_data.action = bpy.data.actions["Urgent • Run"]
bpy.context.scene.frame_set(1)
OUTPUT.mkdir(exist_ok=True)
cache = ROOT / ".godot/urgent"
cache.mkdir(parents=True, exist_ok=True)
(cache / "rotations.json").write_text(json.dumps(clips))
bpy.context.preferences.filepaths.save_version = 0
bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT / "urgent_sprint.blend"), compress=True)
