"""Build a player-only preview with the existing Athlete rest matrices."""
from pathlib import Path
from math import cos, sin
import bpy


root = Path(__file__).resolve().parents[2]
bpy.ops.wm.open_mainfile(filepath=str(root / 'tools/blender/review/runner_blockout/runner_blockout.blend'))
with bpy.data.libraries.load(str(root / 'assets/models/characters/main_character_base.blend')) as (_, data):
    data.objects = ['Athlete']
rig = data.objects[0]
bpy.context.scene.collection.objects.link(rig)
rig.hide_set(False)
rig.hide_select = False
rig.hide_viewport = False
rig.hide_render = False


def ramp(x, low, high):
    t = max(0, min(1, (x-low)/(high-low)))
    return t*t*(3-2*t)


def fit(name, collection, p):
    x, y, z = p
    side = 1 if x > 0 else -1
    x = abs(x)
    suffix = '.L' if side > 0 else '.R'
    if name.startswith(('Track', 'Bare')):
        # Fit the instep and inner trouser panel to the folded slide leg.
        if name.startswith("Bare"):
            p.y *= .80 if y < 0 else .76
            p.x += side * max(0, .162-x) * .19
            p.z += .003 * (1-ramp(z, .02, .08))
        else:
            axis = .162 - .108*(z-.116)
            inner = max(0, axis-x)
            p.x += side * inner * .56 * (1-ramp(z, .72, .855))
            p.y *= .84 + .11*ramp(z, .68, .88)
        leg = 1-ramp(z, .855, .99)
        knee = 1-ramp(z, .46, .62)
        ankle = 1-ramp(z, .09, .19)
        return {'Pelvis': 1-leg, 'Thigh'+suffix: leg-knee,
                'Shin'+suffix: knee-ankle, 'Foot'+suffix: ankle}
    if collection.startswith(('03', '04')) or name.startswith(('Head', 'Ear')):
        return {'Head': 1}
    arm = 0
    if name.startswith(('Right wrist', 'Thumb')):
        arm = 1
    elif name.startswith('Shoulders'):
        arm = ramp(x, .125, .18) if z > 1.23 else ramp(x, .13, .17)
    if arm:
        # Swing relaxed arms out to the rig's A-pose around each shoulder.
        angle = .55 * arm
        dx, dz = x-.164, z-1.386
        p.x = side*(.164 + dx*cos(angle) - dz*sin(angle))
        p.z = 1.386 + dx*sin(angle) + dz*cos(angle)
        elbow = 1-ramp(z, 1.137, 1.225)
        wrist = 1-ramp(z, .935, .99)
        return {'Chest': 1-arm, 'UpperArm'+suffix: arm*(1-elbow),
                'Forearm'+suffix: arm*(elbow-wrist), 'Hand'+suffix: arm*wrist}
    spine = ramp(z, 1.01, 1.13)
    chest = ramp(z, 1.15, 1.31)
    neck = ramp(z, 1.435, 1.5) * (1-ramp(x, .056, .095))
    head = ramp(z, 1.5, 1.55)*neck
    return {'Pelvis': 1-spine, 'Spine': spine-chest, 'Chest': chest-neck,
            'Neck': neck-head, 'Head': head}


bpy.ops.object.select_all(action='DESELECT')
parts = [o for o in bpy.context.scene.objects if o.type == 'MESH']
for obj in parts:
    for mod in obj.modifiers:
        if mod.type == 'SUBSURF':
            mod.levels = 1
bpy.context.view_layer.update()
dg = bpy.context.evaluated_depsgraph_get()
for obj in parts:
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
    obj.modifiers.clear()
    obj.data = mesh
    groups = {}
    for v in mesh.vertices:
        weights = fit(obj.name, obj.users_collection[0].name, v.co)
        assert abs(sum(weights.values())-1) < 1e-5 and min(weights.values()) >= 0
        for bone, w in weights.items():
            if w:
                assert bone in rig.data.bones
                if bone not in groups:
                    groups[bone] = obj.vertex_groups.new(name=bone)
                groups[bone].add([v.index], w, 'REPLACE')
    obj.select_set(True)
bpy.context.view_layer.objects.active = parts[0]
bpy.ops.object.join()
body = bpy.context.object
body.name = 'Body'
body.parent = rig
body.modifiers.new('Athlete', 'ARMATURE').object = rig
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
for bone in rig.pose.bones:
    bone.keyframe_insert('rotation_quaternion', frame=0)
    bone.keyframe_insert('location', frame=0)
rig.animation_data.action.name = 'Rest'
assert 'FINISHED' in bpy.ops.export_scene.gltf(
    filepath=str(root / '.godot/runner_blockout.glb'), use_selection=True,
    export_format='GLB', export_animation_mode='ACTIVE_ACTIONS',
    export_anim_single_armature=True, export_force_sampling=True)
