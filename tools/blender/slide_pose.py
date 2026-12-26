"""Single pose study. Run blender -b -t 4 -P tools/blender/slide_pose.py -- --deep for the reclined variant."""
import sys
from pathlib import Path
from math import radians
import bpy
from mathutils import Vector as V, Quaternion as Q

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).parent))
from export_runner_base import body, bones, rig, scene, pose, point, X, root

from slide_ik import joint, orient

# Keep the approved pose available alongside the deeper lean study.
deep = '--deep' in sys.argv
out = root / 'tools/blender/review' / ('slide_pose_deep' if deep else 'slide_pose')
out.mkdir(exist_ok=True, parents=True)
scene.frame_start = scene.frame_end = 1
scene.frame_set(1)
rig.animation_data_clear()
for bone in rig.pose.bones:
    bone.matrix_basis.identity()
bpy.context.view_layer.update()

# Forward is -Y. Leave the root and all bone lengths unchanged.
pose('Pelvis', orient(-26,-10,-6), V((0,0,.098)))
pose('Spine', orient(-56 if deep else -39,-24,-15))
chest = orient(-51 if deep else -34,-25,-24)
pose('Chest', chest)
pose('Neck', orient(-17 if deep else -6,-12,-12))
pose('Head', orient(8 if deep else 13,-5,-9))
for side in ('.L','.R'):
    pose('Clavicle'+side, chest)

joint('Thigh.L','Shin.L',(.36,-.758,.110),(.18,-.2,1))
shin = joint('Thigh.R','Shin.R',(-.414,.218,.052),(-.3,-1,-.034))
for part in ('Foot','Toes'):
    pose(part+'.L',orient(-48,8,20))
    pose(part+'.R',shin @ Q(X,radians(27)))
brace = (-.485,.659,.046) if deep else (-.53,.506,.047)
joint('UpperArm.R','Forearm.R',brace,(-.35,.95,0))
axis = V((-.54,.84,-.083)).normalized()
hand = bones['Hand.R']
pose('Hand.R', Q(axis,radians(69)) @ (hand.tail_local-hand.head_local).rotation_difference(axis))
point('UpperArm.L',V((.83,-.54,-.09)))
point('Forearm.L',V((.6,-.79,-.26)))
point('Hand.L',V((.55,-.8,-.35)))
rig.animation_data.action.name='SlideSustainPose'
bpy.context.view_layer.update()
mesh = body.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
print('Bounds',min(v.co.z for v in mesh.vertices),max(v.co.z for v in mesh.vertices))
for name in ['Hand.R','Foot.L','Foot.R','Toes.R','Pelvis','Thigh.R','Shin.R']:
    ids = [v.index for v in body.data.vertices if any(g.group==body.vertex_groups[name].index and g.weight>.45 for g in v.groups)]
    print(name,tuple(round(x,3) for x in rig.pose.bones[name].head),round(min(mesh.vertices[i].co.z for i in ids),4))
assert min(v.co.z for v in mesh.vertices) >= 0, "Pose intersects the floor"
assert all((b.scale - V((1,1,1))).length < 1e-5 for b in rig.pose.bones)
print("Checked unscaled skeleton and floor clearance", flush=True)
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(out/'sustain.blend'),compress=True)

# Temporary studio for the three orthographic views.
scene.render.engine='CYCLES'
scene.cycles.samples=18
scene.cycles.use_denoising=True
scene.render.resolution_x=840
scene.render.resolution_y=560
scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.render.film_transparent=False
scene.world=bpy.data.worlds.new('Studio')
scene.world.node_tree.nodes.get("Background").inputs[0].default_value=(.10,.13,.21,1)
for obj in scene.objects:
    if obj.type=='LIGHT':
        obj.hide_render=True
bpy.ops.mesh.primitive_plane_add(size=200)
ground=bpy.context.object
ground.data.materials.append(bpy.data.materials.new('Floor'))
ground.active_material.node_tree.nodes.get("Principled BSDF").inputs[0].default_value=(.04,.051,.085,1)
for location, power, color in [((-2,-3,4),310,(1,.93,.89)),((3,-1,2),175,(.7,.84,1)),((1,3,3),315,(.83,.77,1))]:
    bpy.ops.object.light_add(type='AREA',location=location)
    light=bpy.context.object
    light.data.energy=power
    light.data.color=color
    light.data.shape='DISK'
    light.data.size=3
    light.rotation_euler=(-V(location)).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add()
camera=bpy.context.object
camera.data.type='ORTHO'
camera.data.ortho_scale=2.12 if deep else 1.94
scene.camera=camera
for name, direction in [('side',(-4,0,.46)), ('front',(0,-4,.62)), ('rear',(0,4,.62))]:
    target = V((0,-.02 if deep else -.103,.40))
    camera.location = target+V(direction)
    camera.rotation_euler=(-V(direction)).to_track_quat('-Z','Y').to_euler()
    scene.render.filepath=str(out/(name+'.png'))
    bpy.ops.render.render(write_still=True)
