"""Fit the approved turnaround to Athlete and bake the game mesh in background Blender."""
from math import cos, sin
from pathlib import Path
import bpy

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "tools/blender/review/runner_form"
RIG = ROOT / "assets/models/characters/main_character_base.blend"


def ramp(x, low, high):
    t = max(0, min(1, (x - low) / (high - low)))
    return t * t * (3 - 2 * t)


def fit(name, collection, p):
    """Transform a rest vertex from the review pose and return its skin influences."""
    x, y, z = p
    side = 1 if x > 0 else -1
    x = abs(x)
    suffix = ".L" if side > 0 else ".R"
    if collection.startswith(("03", "04")) or name.startswith(("Head", "Ear")):
        return {"Head": 1}

    if name.startswith(("Track", "Foot")):
        # The turnaround has a wider stance and more toe-out than Athlete.
        if name.startswith("Foot"):
            dx = x - .194
            p.x = side * (.162 + .79 * dx + .10 * y)
            p.y = .695 * y - .075 * dx
            p.z += .003 * (1 - ramp(z, .02, .08))
        else:
            # Leave room for the folded leg in the low slide.
            ankle_shift = .032 * (1 - ramp(z, .14, .82))
            axis = .162 - .108 * (z - .116)
            inner = max(0, axis - x + ankle_shift)
            p.x = side * (x - ankle_shift + inner * .58 * (1 - ramp(z, .72, .855)))
            p.y *= .84 + .065 * ramp(z, .68, .88)
            # Taper the inside back of the knee where the fabric folds under
            # the leg during the transition from HitSlide to standing.
            knee_fold = 1 - ramp(abs(z - .53), .035, .175)
            tuck = knee_fold * ramp(p.y + .70 * (axis - abs(p.x)), -.015, .085)
            p.x += side * .019 * tuck
            p.y -= .040 * tuck
        leg = 1 - ramp(z, .855, .99)
        # At the inseam, blend into the pelvis instead of snapping between legs.
        leg *= 1 - ramp(z, .76, .86) * (1 - ramp(x, .002, .074))
        knee = 1 - ramp(z, .46, .62)
        ankle = 1 - ramp(z, .09, .19)
        return {"Pelvis": 1 - leg, "Thigh" + suffix: leg - knee,
                "Shin" + suffix: knee - ankle, "Foot" + suffix: ankle}

    arm = 0
    if name.startswith(("Wristband", "Thumb")):
        arm = 1
    elif name.startswith("Shoulders"):
        arm = ramp(x, .125, .182) if z > 1.23 else ramp(x, .125, .15)
    if arm:
        # Rotate around the shoulder into the A-pose without moving the bones.
        angle = .50 * arm
        # Align the clenched hand with the wrist axis so the knuckles clear
        # the ground on the supporting arm during SlideSustain.
        grip = 1 - ramp(z, .81, .935)
        x += .020 * grip
        z += .014 * grip
        p.y -= .016 * grip
        dx, dz = x - .164, z - 1.354
        p.x = side * (.164 + dx * cos(angle) - dz * sin(angle))
        p.z = 1.354 + .032 * arm + dx * sin(angle) + dz * cos(angle)
        elbow = 1 - ramp(z, 1.085, 1.185)
        wrist = 1 - ramp(z, .88, .925)
        return {"Chest": 1 - arm, "UpperArm" + suffix: arm * (1 - elbow),
                "Forearm" + suffix: arm * (elbow - wrist), "Hand" + suffix: arm * wrist}

    spine = ramp(z, 1.01, 1.13)
    chest = ramp(z, 1.15, 1.31)
    neck = ramp(z, 1.425, 1.49) * (1 - ramp(x, .055, .09))
    head = ramp(z, 1.49, 1.535) * neck
    return {"Pelvis": 1 - spine, "Spine": spine - chest, "Chest": chest - neck,
            "Neck": neck - head, "Head": head}


def prepare_mesh(obj):
    # The shirt already has dense support loops. Keep the hem and armhole thickness.
    for mod in obj.modifiers:
        if mod.type == "SUBSURF":
            mod.levels = 0 if obj.name.startswith("Sando") else 1
    simplify = obj.modifiers.new("Game silhouette", "DECIMATE")
    if obj.name.startswith("Sando"):
        simplify.ratio = .10
    elif obj.name.startswith(("Head", "Foot", "Shoulders", "Track", "Eye.", "Thumb")):
        simplify.ratio = .48
    elif obj.users_collection[0].name.startswith("04"):
        simplify.ratio = .58
    else:
        simplify.ratio = .27


def bake_color(mesh, material):
    # Face-corner colors keep the stripes, eyes and hair highlights in one surface.
    is_band = mesh.materials[0].name == "Band"
    colors = mesh.color_attributes.new(name="Color", type="BYTE_COLOR", domain="CORNER")
    for face in mesh.polygons:
        swatch = mesh.materials[face.material_index]
        color = swatch.diffuse_color
        for index in face.loop_indices:
            colors.data[index].color = color
    if is_band:
        return
    mesh.materials.clear()
    mesh.materials.append(material)


def build():
    if not bpy.app.background:
        raise RuntimeError("Run the exporter in background Blender")
    detailed = SOURCE / "runner_form_detailed.blend"
    bpy.ops.wm.open_mainfile(filepath=str(detailed if detailed.exists() else SOURCE / "runner_form.blend"))
    studio = bpy.data.collections["05   |   Studio"]
    for obj in list(studio.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    with bpy.data.libraries.load(str(RIG)) as (_, data):
        data.objects = ["Athlete"]
    rig = data.objects[0]
    bpy.context.scene.collection.objects.link(rig)
    rig.hide_select = rig.hide_viewport = rig.hide_render = False
    rig.hide_set(False)

    bpy.ops.object.select_all(action="DESELECT")
    parts = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    material = bpy.data.materials.new("Runner")
    for swatch in (material, bpy.data.materials["Band"]):
        shader = swatch.node_tree.nodes.get("Principled BSDF")
        color = swatch.node_tree.nodes.new("ShaderNodeVertexColor")
        color.layer_name = "Color"
        swatch.node_tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
        shader.inputs["Roughness"].default_value = .69
        swatch.use_backface_culling = True

    for obj in parts:
        prepare_mesh(obj)
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    for obj in parts:
        mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(dg))
        obj.modifiers.clear()
        obj.data = mesh
        bake_color(mesh, material)
        groups = {}
        for vertex in mesh.vertices:
            weights = fit(obj.name, obj.users_collection[0].name, vertex.co)
            assert abs(sum(weights.values()) - 1) < 1e-5 and min(weights.values()) >= 0
            for bone, weight in weights.items():
                if weight:
                    assert bone in rig.data.bones
                    if bone not in groups:
                        groups[bone] = obj.vertex_groups.new(name=bone)
                    groups[bone].add([vertex.index], weight, "REPLACE")
        mesh.update()
        obj.select_set(True)
    body = parts[0]
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.name = body.data.name = "Body"
    body.parent = rig
    body.modifiers.new("Athlete", "ARMATURE").object = rig
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    print("Body:", len(body.data.vertices), "vertices,", len(body.data.loop_triangles), "triangles")
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            area.spaces.active.shading.color_type = "VERTEX"
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE / "runner_form_rigged.blend"), compress=True)

    # Rest keys provide the AnimationPlayer node used by Raid's clip libraries.
    for bone in rig.pose.bones:
        bone.keyframe_insert("rotation_quaternion", frame=0)
        bone.keyframe_insert("location", frame=0)
    rig.animation_data.action.name = "Rest"
    assert "FINISHED" in bpy.ops.export_scene.gltf(
        filepath=str(SOURCE / "runner_form.glb"), use_selection=True,
        export_format="GLB", export_animation_mode="ACTIVE_ACTIONS",
        export_anim_single_armature=True, export_force_sampling=True)


if __name__ == "__main__":
    build()
