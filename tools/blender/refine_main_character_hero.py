"""Build the mobile hero from the full-resolution, unposed HeroOptimized mesh.

blender -b --factory-startup --python-exit-code 1 -P tools/blender/refine_main_character_hero.py
godot --headless --path . --script tools/blender/import_main_character_hero.gd -- refined
"""
import math
from pathlib import Path
import sys

import bmesh
import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import rig_main_character_hero as hero
import hero_smartwatch

OUTPUT = hero.OUT / "refined"
TRIANGLES = 6000
ATLAS_SIZE = 1024
UNDERARM = 1.21


def simplify(body):
    # The GLB duplicates vertices along UV seams. Collapse edges only after
    # welding them, or neighboring UV charts pull apart when posed.
    mesh = body.data
    if mesh.has_custom_normals:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.000001)
    bm.to_mesh(mesh)
    bm.free()

    first = body.modifiers.new("Silhouette", "DECIMATE")
    first.ratio = 30000 / len(mesh.polygons)
    first.use_collapse_triangulate = True
    bpy.ops.object.modifier_apply(modifier=first.name)
    bpy.ops.object.shade_smooth()

    # Reserve more of the final budget for the folds around flexing joints.
    joints = body.vertex_groups.new(name="Joints")
    scale = hero.TARGET_HEIGHT / body.dimensions.z
    base = body.bound_box[0][2]
    for vertex in mesh.vertices:
        x = abs(vertex.co.x) * scale
        z = (vertex.co.z - base) * scale + hero.SOLE_Z
        if abs(z - 0.53) < 0.13 or (abs(z - 1.16) < 0.10 and x > 0.15):
            joints.add([vertex.index], 1.0, "REPLACE")
    final = body.modifiers.new("Joint detail", "DECIMATE")
    final.ratio = (TRIANGLES - hero_smartwatch.TRIANGLES) / len(mesh.polygons)
    final.vertex_group = joints.name
    final.invert_vertex_group = True
    final.vertex_group_factor = 0.045
    bpy.ops.object.modifier_apply(modifier=final.name)
    body.vertex_groups.clear()
    mesh = body.data

    bm = bmesh.new()
    bm.from_mesh(mesh)
    if any(e.is_boundary for e in bm.edges) or len(hero.mesh_islands(mesh)) != 1:
        raise RuntimeError("Hero has an open seam or detached geometry")
    bm.free()
    if not 3000 <= hero.triangle_count(body) <= TRIANGLES:
        raise RuntimeError("Unexpected mobile triangle count")


def bake_outfit(body, source):
    # Bake the supplied colors onto new UVs before fitting the A-pose.
    # Reusing decimated UVs breaks the stripes and bleeds skin onto the pants.
    mesh = body.data
    mesh.uv_layers.remove(mesh.uv_layers.active)
    mesh.uv_layers.new()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(64), island_margin=0.003,
                             margin_method="FRACTION")
    bpy.ops.object.mode_set(mode="OBJECT")

    material = bpy.data.materials.new("Hero")
    mesh.materials[0] = material
    nodes = material.node_tree.nodes
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = bpy.data.images.new("HeroAtlas", ATLAS_SIZE, ATLAS_SIZE, alpha=False)
    nodes.active = texture
    source.select_set(True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 6
    result = bpy.ops.object.bake(
        type="DIFFUSE", pass_filter={"COLOR"}, use_selected_to_active=True,
        cage_extrusion=body.dimensions.z * 0.004, max_ray_distance=body.dimensions.z * 0.013,
        margin=8, margin_type="EXTEND",
    )
    if "FINISHED" not in result:
        raise RuntimeError("Hero color bake failed")
    texture.image.pack()
    material.node_tree.links.new(texture.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])


def restore_skin(source):
    # The original cuffs are painted directly onto the hands. Bake the
    # surrounding forearm tone over them while the two arms are still down.
    mesh = source.data
    skin = mesh.materials[0].copy()
    tree = skin.node_tree
    color = tree.nodes["Principled BSDF"].inputs["Base Color"]
    original = color.links[0].from_socket
    # Fade the new skin tone into the original palm and forearm.
    height = tree.nodes.new("ShaderNodeSeparateXYZ")
    tree.links.new(tree.nodes.new("ShaderNodeTexCoord").outputs["Generated"], height.inputs[0])
    ramp = tree.nodes.new("ShaderNodeValToRGB")
    tree.links.new(height.outputs["Z"], ramp.inputs[0])
    stops = ramp.color_ramp.elements
    for z, value in [(0.864, 0), (0.888, 1), (1.013, 1), (1.052, 0)]:
        stop = stops.new((z - hero.SOLE_Z) / hero.TARGET_HEIGHT)
        stop.color = (value, value, value, 1)
    mix = tree.nodes.new("ShaderNodeMixRGB")
    tree.links.new(ramp.outputs[0], mix.inputs[0])
    tree.links.new(original, mix.inputs[1])
    mix.inputs[2].default_value = (0.65, 0.335, 0.175, 1)
    tree.links.new(mix.outputs[0], color)
    mesh.materials.append(skin)
    scale = hero.TARGET_HEIGHT / source.dimensions.z
    base = source.bound_box[0][2]
    for face in mesh.polygons:
        p = face.center
        z = (p.z - base) * scale + hero.SOLE_Z
        if abs(p.x) * scale > 0.21 and 0.855 < z < 1.06:
            face.material_index = len(mesh.materials) - 1


def wrist_center(sign, z):
    # Landmarks measured on the grounded source, including its slight asymmetry.
    return Vector((0.0024 + sign * (0.296 - 0.13 * (z - 0.94)), -0.044 + 0.40 * (z - 0.94), z))


def reshape_wrist(p, sign):
    # Taper the raised cuff into the heel of the hand and the forearm.
    influence = smooth(0.875, 0.918, p.z) * smooth(1.062, 1.014, p.z)
    if influence == 0:
        return p
    center = wrist_center(sign, p.z)
    radius = 0.036 + 0.011 * smooth(0.93, 1.047, p.z) + 0.010 * smooth(0.925, 0.875, p.z)
    delta = p - center
    delta.y /= 1.1
    delta = delta.normalized() * radius
    delta.y *= 1.1
    return p.lerp(center + delta, influence)


def smooth(start, end, value):
    t = min(1.0, max(0.0, (value - start) / (end - start)))
    return t * t * (3.0 - 2.0 * t)


def torso_weights(p):
    if p.z > 1.38:
        head = smooth(1.47, 1.53, p.z)
        neck = smooth(1.40, 1.48, p.z) * smooth(0.125, 0.055, abs(p.x))
        return {"Head": head, "Neck": neck * (1 - head), "Chest": (1 - neck) * (1 - head)}
    chest = smooth(1.12, 1.32, p.z)
    spine = smooth(0.95, 1.11, p.z)
    return {"Pelvis": 1 - spine, "Spine": spine * (1 - chest), "Chest": chest}


def fit_leg(vertex, sign, side):
    # Taper just the inseam and back folds. Leave the outer stripes in place
    # and keep the heel and toes inside the slide's contact envelope.
    x, y, z = vertex.co
    fabric = smooth(0.163, 0.253, z) * smooth(0.832, 0.653, z)
    taper = 0.034 + 0.016 * smooth(0.47, 0.30, z)
    foot = smooth(0.19, 0.07, z)
    vertex.co.x += sign * (fabric * taper * smooth(0.238, 0.04, abs(x)) - 0.006 * foot)
    vertex.co.y -= 0.18 * max(0, y) * fabric
    vertex.co.y += foot * (0.012 * smooth(-0.056, -0.15, y) - 0.025 * smooth(-0.10, 0.04, y))

    hip = smooth(0.78, 0.996, z)
    knee = smooth(0.41, 0.68, z)
    ankle = smooth(0.08, 0.18, z)
    toes = smooth(-0.073, -0.139, y)
    return {
        "Pelvis": hip, "Thigh." + side: knee * (1 - hip), "Shin." + side: (1 - knee) * ankle,
        "Foot." + side: (1 - ankle) * (1 - toes), "Toes." + side: (1 - ankle) * toes,
    }


def forearm_vertices(mesh):
    # Fingers sit close to the trousers. Follow the connected surface from
    # each cuff up to a cross section below the armpit.
    links = [[] for _ in mesh.vertices]
    for edge in mesh.edges:
        a, b = edge.vertices
        links[a].append(b)
        links[b].append(a)
    stack = [v.index for v in mesh.vertices if abs(v.co.x) > 0.27 and 0.91 < v.co.z < 0.98]
    arms = set()
    while stack:
        index = stack.pop()
        if index in arms or mesh.vertices[index].co.z >= UNDERARM:
            continue
        arms.add(index)
        stack.extend(links[index])
    if not arms or min(mesh.vertices[i].co.z for i in arms) < 0.75:
        raise RuntimeError("Could not isolate the cuffs and fists")
    return arms


def fit(body, rig):
    groups = {b.name: body.vertex_groups.new(name=b.name) for b in rig.data.bones if b.use_deform}
    arms = forearm_vertices(body.data)
    # Relax the old cuff rims so the lip cannot fold over the replacement skin.
    bm = bmesh.new()
    bm.from_mesh(body.data)
    wrists = [v for v in bm.verts if v.index in arms and 0.888 < v.co.z < 1.021]
    for _ in range(3):
        bmesh.ops.smooth_vert(bm, verts=wrists, factor=0.45, use_axis_x=True,
                              use_axis_y=True, use_axis_z=True)
    bm.to_mesh(body.data)
    bm.free()
    for sign, side in ((1, "L"), (-1, "R")):
        # Landmarks in metres on the supplied, grounded hero. Map the two
        # segments onto the Athlete rest pose without changing any bone rests.
        upper = rig.data.bones["UpperArm." + side]
        fore = rig.data.bones["Forearm." + side]
        shoulder = Vector((sign * 0.169, 0.019, 1.370))
        elbow = Vector((sign * 0.249, 0.032, 1.16))
        wrist = Vector((sign * 0.296, -0.039, 0.94))
        arm_rotation = (elbow - shoulder).rotation_difference(upper.tail_local - upper.head_local)
        fore_rotation = (wrist - elbow).rotation_difference(fore.tail_local - fore.head_local)
        fore_axis = (wrist - elbow).normalized()
        bend_axis = (wrist - shoulder).normalized()
        # Seat the closed fist on the existing open-hand wrist pivot.
        cuff_offset = Vector((0.015 * sign, -0.026, 0.029))
        for vertex in body.data.vertices:
            p = vertex.co.copy()
            if (p.x >= 0) != (sign > 0):
                continue
            if p.z < UNDERARM:
                arm = float(vertex.index in arms)
            else:
                edge = 0.151 + 0.015 * smooth(1.25, 1.39, p.z)
                width = 0.009 + 0.061 * smooth(UNDERARM, 1.34, p.z)
                arm = smooth(edge - width, edge + width, abs(p.x)) * smooth(1.48, 1.40, p.z)
            if arm > 0:
                p = reshape_wrist(p, sign)
                flex = smooth(-0.085, 0.085, (p - elbow).dot(bend_axis))
                hand = smooth(-0.025, 0.063, (p - wrist).dot(fore_axis))
                a = upper.head_local + arm_rotation @ (p - shoulder)
                b = fore.head_local + fore_rotation @ (p - elbow)
                b += cuff_offset * smooth(0, 0.28, (p - elbow).dot(fore_axis))
                vertex.co = p.lerp(a.lerp(b, flex), arm)
                weights = {k: w * (1 - arm) for k, w in torso_weights(p).items()}
                weights["UpperArm." + side] = arm * (1 - flex)
                weights["Forearm." + side] = arm * flex * (1 - hand)
                weights["Hand." + side] = arm * flex * hand
            elif p.z < 0.97:
                weights = fit_leg(vertex, sign, side)
            else:
                weights = torso_weights(p)
                # Keep the rear spikes closer to the skull in the deep tuck.
                if p.z > 1.50:
                    vertex.co.y -= 0.22 * max(0, p.y - 0.055)
            active = [(k, w) for k, w in weights.items() if w > 0.00001]
            if not 1 <= len(active) <= 4:
                raise RuntimeError(f"Invalid influences at {vertex.index}")
            total = sum(w for _, w in active)
            for name, weight in active:
                groups[name].add([vertex.index], weight / total, "REPLACE")
    body.data.update()


def build():
    if not bpy.app.background:
        raise RuntimeError("Run in background Blender to preserve the live scene")
    bpy.ops.wm.open_mainfile(filepath=str(hero.OPTIMIZED))
    body = bpy.data.objects["HeroOptimized"]
    hero.apply_transforms(body)
    source = body.copy()
    source.data = body.data.copy()
    bpy.context.scene.collection.objects.link(source)
    source.select_set(False)
    simplify(body)
    restore_skin(source)
    bake_outfit(body, source)
    bpy.data.objects.remove(source, do_unlink=True)
    bpy.data.orphans_purge(do_recursive=True)

    body.scale = (hero.TARGET_HEIGHT / body.dimensions.z,) * 3
    hero.apply_transforms(body)
    hero.ground(body)
    rig, template = hero.load_athlete()
    bpy.data.objects.remove(template, do_unlink=True)
    body.name = body.data.name = "Body"
    fit(body, rig)
    body.data.materials[0].name = "Outfit"
    hero_smartwatch.add_watch(body, rig)
    if hero.triangle_count(body) > TRIANGLES:
        raise RuntimeError("Watch exceeds the mobile triangle budget")
    hero.bind(body, rig, "Athlete")
    rig.data.pose_position = "POSE"
    bpy.data.orphans_purge(do_recursive=True)
    OUTPUT.mkdir(exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT / "hero_rigged.blend"), compress=True)
    hero.export_glb(OUTPUT / "main_character_hero.glb")
    print("Exported", hero.triangle_count(body), "triangles to", OUTPUT)


if __name__ == "__main__":
    build()
