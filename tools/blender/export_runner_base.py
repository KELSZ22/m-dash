"""Blender background export of the bound mannequin. Stored weights are preserved."""
from pathlib import Path
import bpy
from mathutils import Vector as V

if not bpy.app.background:
    raise RuntimeError("Run in background Blender")
root = Path(__file__).resolve().parents[2]
bpy.ops.wm.open_mainfile(filepath=str(root / "assets/models/characters/main_character_base.blend"))
scene = bpy.context.scene
body, = bpy.data.collections["BASE_MESH"].objects
rig, = bpy.data.collections["ARMATURE"].objects
body.name = "Body"
rig.name = "Athlete"
if not body.vertex_groups:
    raise RuntimeError("Mannequin is missing stored vertex groups")
if body.parent != rig:
    raise RuntimeError("Mannequin is not parented to the armature")
if not any(mod.type == "ARMATURE" and mod.object == rig for mod in body.modifiers):
    raise RuntimeError("Mannequin is missing its armature modifier")

bones = rig.data.bones
bpy.ops.object.select_all(action="DESELECT")
body.select_set(True)
rig.select_set(True)
bpy.context.view_layer.objects.active = rig
rig.show_in_front = False
scene.render.fps = 60
scene.frame_start = 0
scene.frame_end = 1
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))
previous = {}


def pose(name, rotation, location=None):
    # Set absolute orientation in armature space, then key local pose deltas.
    b = rig.pose.bones[name]
    rest = bones[name].matrix_local
    target = rotation @ rest.to_quaternion()
    if b.parent:
        target = (
            b.parent.matrix.to_quaternion()
            @ b.parent.bone.matrix_local.to_quaternion().inverted()
            @ rest.to_quaternion()
        ).inverted() @ target
    else:
        target = rest.to_quaternion().inverted() @ target
    if name in previous and previous[name].dot(target) < 0:
        target.negate()
    previous[name] = target.copy()
    b.rotation_mode = "QUATERNION"
    b.rotation_quaternion = target
    b.keyframe_insert("rotation_quaternion")
    if location is not None:
        b.location = rest.to_quaternion().inverted() @ (location - rest.translation)
        b.keyframe_insert("location")
    bpy.context.view_layer.update()


def point(name, direction):
    pose(name, (bones[name].tail_local - bones[name].head_local).rotation_difference(direction))


if __name__ == "__main__":
    # Rest clip keeps the Godot importer on the same packed-scene path.
    for bone in rig.pose.bones:
        bone.rotation_mode = "QUATERNION"
        bone.rotation_quaternion = (1, 0, 0, 0)
        bone.location = (0, 0, 0)
        bone.scale = (1, 1, 1)
        bone.keyframe_insert("rotation_quaternion")
        bone.keyframe_insert("location")
    rig.animation_data.action.name = "Rest"
    out = root / "tools/blender/review/main_character_base/run.glb"
    out.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.view_layer.objects.active = rig
    assert "FINISHED" in bpy.ops.export_scene.gltf(
        filepath=str(out),
        use_selection=True,
        export_format="GLB",
        export_yup=True,
        export_skins=True,
        export_animations=True,
        export_animation_mode="ACTIVE_ACTIONS",
        export_frame_range=True,
        export_force_sampling=True,
        export_anim_single_armature=True,
    )
    print("exported", out, "verts", len(body.data.vertices), "bones", len(bones))
