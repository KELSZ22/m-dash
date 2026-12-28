"""Pose the optimized hero onto the existing Athlete rest rig with a helper armature."""
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "tools/blender/review/main_character_hero"
OPTIMIZED = OUT / "optimized.blend"
RIG_BLEND = ROOT / "tools/blender/review/raid_runner/raid_runner.blend"
TARGET_HEIGHT = 1.812388
SOLE_Z = 0.006569


def triangle_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def apply_transforms(obj):
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def ground(obj):
    zs = [v.co.z for v in obj.data.vertices]
    obj.location.z += SOLE_Z - min(zs)
    apply_transforms(obj)
    zs = [v.co.z for v in obj.data.vertices]
    print("grounded", min(zs), max(zs), "height", max(zs) - min(zs))


def centroid(points):
    acc = Vector((0.0, 0.0, 0.0))
    for point in points:
        acc += point
    return acc / float(len(points))


def bone_distance(point, head, tail):
    span = tail - head
    length_sq = span.length_squared
    if length_sq < 1e-10:
        return (point - head).length
    t = max(0.0, min(1.0, (point - head).dot(span) / length_sq))
    return (point - (head + span * t)).length


def landmarks(obj):
    pts = [v.co.copy() for v in obj.data.vertices]
    minz = min(p.z for p in pts)
    maxz = max(p.z for p in pts)
    height = maxz - minz

    def band(z0, z1, pred):
        found = [p for p in pts if z0 <= p.z <= z1 and pred(p)]
        return found

    marks = {
        "pelvis": Vector((0.0, 0.0, minz + 0.52 * height)),
        "spine": Vector((0.0, 0.0, minz + 0.58 * height)),
        "chest": Vector((0.0, 0.0, minz + 0.70 * height)),
        "neck": Vector((0.0, 0.0, minz + 0.84 * height)),
        "head": Vector((0.0, 0.0, minz + 0.90 * height)),
        "head_tip": Vector((0.0, 0.0, maxz - 0.02)),
    }
    for side, suffix in ((1.0, "L"), (-1.0, "R")):
        shoulder = band(minz + 0.74 * height, minz + 0.81 * height, lambda p, s=side: p.x * s > 0.10)
        elbow = band(minz + 0.60 * height, minz + 0.67 * height, lambda p, s=side: p.x * s > 0.12)
        wrist = band(minz + 0.48 * height, minz + 0.55 * height, lambda p, s=side: p.x * s > 0.16)
        hand = band(minz + 0.40 * height, minz + 0.48 * height, lambda p, s=side: p.x * s > 0.14)
        hip = band(minz + 0.50 * height, minz + 0.56 * height, lambda p, s=side: 0.02 < p.x * s < 0.10)
        knee = band(minz + 0.28 * height, minz + 0.34 * height, lambda p, s=side: 0.04 < p.x * s < 0.20)
        ankle = band(minz + 0.05 * height, minz + 0.11 * height, lambda p, s=side: p.x * s > 0.08)
        toe = band(minz, minz + 0.05 * height, lambda p, s=side: p.x * s > 0.08)
        marks["clavicle" + suffix] = Vector((0.02 * side, 0.0, minz + 0.78 * height))
        marks["shoulder" + suffix] = centroid(shoulder) if shoulder else Vector((0.15 * side, 0.0, minz + 0.78 * height))
        marks["elbow" + suffix] = centroid(elbow) if elbow else Vector((0.20 * side, 0.0, minz + 0.63 * height))
        marks["wrist" + suffix] = centroid(wrist) if wrist else Vector((0.26 * side, 0.0, minz + 0.51 * height))
        marks["hand" + suffix] = centroid(hand) if hand else marks["wrist" + suffix] + Vector((0.0, 0.0, -0.10))
        marks["hip" + suffix] = centroid(hip) if hip else Vector((0.07 * side, 0.0, minz + 0.52 * height))
        marks["knee" + suffix] = centroid(knee) if knee else Vector((0.12 * side, 0.0, minz + 0.31 * height))
        marks["ankle" + suffix] = centroid(ankle) if ankle else Vector((0.16 * side, 0.0, minz + 0.08 * height))
        marks["toe" + suffix] = centroid(toe) if toe else marks["ankle" + suffix] + Vector((0.02 * side, -0.08, -0.02))
        marks["toe_tip" + suffix] = marks["toe" + suffix] + Vector((0.02 * side, -0.08, -0.01))
    for key, value in marks.items():
        print("mark", key, tuple(round(c, 4) for c in value))
    return marks


def create_helper(marks, athlete):
    armature = bpy.data.armatures.new("HelperRig")
    helper = bpy.data.objects.new("HelperRig", armature)
    bpy.context.scene.collection.objects.link(helper)
    bpy.context.view_layer.objects.active = helper
    bpy.ops.object.mode_set(mode="EDIT")
    bones = armature.edit_bones

    def add(name, head, tail, parent=None):
        bone = bones.new(name)
        bone.head = head
        bone.tail = tail if (tail - head).length > 0.01 else head + Vector((0.0, 0.0, 0.05))
        if parent:
            bone.parent = bones[parent]
        bone.use_deform = name != "Root"
        return bone

    root = athlete.data.bones["Root"]
    add("Root", root.head_local.copy(), root.tail_local.copy())
    add("Pelvis", marks["pelvis"], marks["spine"], "Root")
    add("Spine", marks["spine"], marks["chest"], "Pelvis")
    add("Chest", marks["chest"], marks["neck"], "Spine")
    add("Neck", marks["neck"], marks["head"], "Chest")
    add("Head", marks["head"], marks["head_tip"], "Neck")
    for suffix in ("L", "R"):
        add("Clavicle." + suffix, marks["clavicle" + suffix], marks["shoulder" + suffix], "Chest")
        add("UpperArm." + suffix, marks["shoulder" + suffix], marks["elbow" + suffix], "Clavicle." + suffix)
        add("Forearm." + suffix, marks["elbow" + suffix], marks["wrist" + suffix], "UpperArm." + suffix)
        add("Hand." + suffix, marks["wrist" + suffix], marks["hand" + suffix], "Forearm." + suffix)
        add("Thigh." + suffix, marks["hip" + suffix], marks["knee" + suffix], "Pelvis")
        add("Shin." + suffix, marks["knee" + suffix], marks["ankle" + suffix], "Thigh." + suffix)
        add("Foot." + suffix, marks["ankle" + suffix], marks["toe" + suffix], "Shin." + suffix)
        add("Toes." + suffix, marks["toe" + suffix], marks["toe_tip" + suffix], "Foot." + suffix)
    bpy.ops.object.mode_set(mode="OBJECT")
    print("helper bones", [bone.name for bone in helper.data.bones])
    return helper


def mesh_islands(mesh):
    count = len(mesh.vertices)
    adjacency = [[] for _ in range(count)]
    for edge in mesh.edges:
        a, b = edge.vertices
        adjacency[a].append(b)
        adjacency[b].append(a)
    visited = [False] * count
    islands = []
    for start in range(count):
        if visited[start]:
            continue
        stack = [start]
        visited[start] = True
        island = [start]
        while stack:
            current = stack.pop()
            for other in adjacency[current]:
                if not visited[other]:
                    visited[other] = True
                    stack.append(other)
                    island.append(other)
        islands.append(island)
    return islands


def classify_islands(body):
    regions = ["body"] * len(body.data.vertices)
    counts = {}
    for island in mesh_islands(body.data):
        points = [body.data.vertices[index].co for index in island]
        center = centroid(points)
        min_z = min(point.z for point in points)
        max_z = max(point.z for point in points)
        region = "body"
        if center.z >= 1.50 or min_z >= 1.48:
            region = "head"
        elif max_z <= 0.18:
            region = "foot.L" if center.x >= 0.0 else "foot.R"
        elif abs(center.x) >= 0.18 and center.z >= 0.78 and min_z >= 0.78:
            region = "arm.L" if center.x >= 0.0 else "arm.R"
        elif abs(center.x) >= 0.16 and center.z >= 0.96 and min_z >= 0.90:
            region = "arm.L" if center.x >= 0.0 else "arm.R"
        counts[region] = counts.get(region, 0) + len(island)
        for index in island:
            regions[index] = region
    print("island regions", counts)
    return regions


def bones_for_region(region):
    if region == "head":
        return {"Head", "Neck"}
    if region == "arm.L":
        return {"Clavicle.L", "UpperArm.L", "Forearm.L", "Hand.L"}
    if region == "arm.R":
        return {"Clavicle.R", "UpperArm.R", "Forearm.R", "Hand.R"}
    if region == "foot.L":
        return {"Shin.L", "Foot.L", "Toes.L"}
    if region == "foot.R":
        return {"Shin.R", "Foot.R", "Toes.R"}
    return {
        "Pelvis", "Spine", "Chest", "Neck",
        "Thigh.L", "Shin.L", "Foot.L", "Toes.L",
        "Thigh.R", "Shin.R", "Foot.R", "Toes.R",
    }


def shoulder_pose_bones(point):
    side = "L" if point.x >= 0.0 else "R"
    return {"Chest", "Clavicle." + side, "UpperArm." + side, "Forearm." + side}


def assign_nearest_weights(body, rig, limit=4, pose_shoulders=False):
    body.vertex_groups.clear()
    groups = {bone.name: body.vertex_groups.new(name=bone.name) for bone in rig.data.bones}
    bones = {
        bone.name: (bone.head_local.copy(), bone.tail_local.copy())
        for bone in rig.data.bones if bone.use_deform
    }
    regions = classify_islands(body)
    shoulder_verts = 0
    for vert in body.data.vertices:
        region = regions[vert.index]
        allowed_names = bones_for_region(region)
        if (
            pose_shoulders
            and region == "body"
            and 1.12 <= vert.co.z <= 1.48
            and abs(vert.co.x) >= 0.08
        ):
            allowed_names = shoulder_pose_bones(vert.co)
            shoulder_verts += 1
        allowed = [name for name in allowed_names if name in bones]
        ranked = sorted(
            ((bone_distance(vert.co, bones[name][0], bones[name][1]), name) for name in allowed),
            key=lambda item: item[0],
        )[:limit]
        weights = [(name, 1.0 / max(dist, 0.012) ** 2) for dist, name in ranked]
        total = sum(weight for _, weight in weights)
        for name, weight in weights:
            groups[name].add([vert.index], weight / total, "REPLACE")
    if pose_shoulders:
        print("shoulder blend verts", shoulder_verts)
    print("weighted", len(body.data.vertices), "verts to", rig.name)


def bind(body, rig, name="Armature"):
    body.parent = rig
    body.parent_type = "OBJECT"
    for modifier in list(body.modifiers):
        if modifier.type == "ARMATURE":
            body.modifiers.remove(modifier)
    modifier = body.modifiers.new(name, "ARMATURE")
    modifier.object = rig
    modifier.use_vertex_groups = True
    return modifier


def pose_helper_to_athlete(helper, athlete):
    bpy.context.view_layer.objects.active = helper
    bpy.ops.object.mode_set(mode="POSE")
    helper.data.pose_position = "POSE"
    for pose_bone in helper.pose.bones:
        pose_bone.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()

    arm_bones = {
        "Clavicle.L", "UpperArm.L", "Forearm.L", "Hand.L",
        "Clavicle.R", "UpperArm.R", "Forearm.R", "Hand.R",
    }
    for pose_bone in helper.pose.bones:
        target = athlete.data.bones.get(pose_bone.name)
        if target is None or pose_bone.name not in arm_bones:
            continue
        bpy.context.view_layer.update()
        head = pose_bone.head.copy()
        current = pose_bone.tail - pose_bone.head
        desired = target.tail_local - target.head_local
        if current.length < 1e-6 or desired.length < 1e-6:
            continue
        rotation = current.normalized().rotation_difference(desired.normalized())
        posed = pose_bone.matrix.copy()
        pose_bone.matrix = Matrix.Translation(head) @ rotation.to_matrix().to_4x4() @ Matrix.Translation(-head) @ posed
        bpy.context.view_layer.update()
        print(
            "pose",
            pose_bone.name,
            "head",
            tuple(round(c, 3) for c in pose_bone.head),
            "tail",
            tuple(round(c, 3) for c in pose_bone.tail),
        )
    bpy.ops.object.mode_set(mode="OBJECT")


def apply_helper(body):
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.modifier_apply(modifier="Helper")
    body.parent = None


def load_athlete():
    with bpy.data.libraries.load(str(RIG_BLEND)) as (_, data):
        data.objects = ["Athlete", "Body"]
    athlete = None
    source = None
    for obj in data.objects:
        bpy.context.scene.collection.objects.link(obj)
        if obj.type == "ARMATURE":
            athlete = obj
        elif obj.type == "MESH":
            source = obj
            source.name = "SourceBody"
    athlete.data.pose_position = "REST"
    for material in list(bpy.data.materials):
        if material.name in {"Outfit", "Band"}:
            material.name = "Source" + material.name
    return athlete, source


def assign_band_material(obj):
    mesh = obj.data
    material = mesh.materials[0]
    material.name = "Outfit"
    image = None
    if material.node_tree:
        for node in material.node_tree.nodes:
            if node.type == "TEX_IMAGE" and node.image and "normal" not in node.image.name and "metallic" not in node.image.name:
                image = node.image
                break
    band = material.copy()
    band.name = "Band"
    mesh.materials.append(band)
    if image is None or mesh.uv_layers.active is None:
        print("band faces 0")
        return
    pixels = list(image.pixels)
    width, height = image.size
    uv = mesh.uv_layers.active
    count = 0
    for poly in mesh.polygons:
        center = poly.center
        if abs(center.x) < 0.28 or not (0.90 < center.z < 1.22):
            continue
        total = 0.0
        for loop_index in poly.loop_indices:
            u, v = uv.data[loop_index].uv
            x = min(width - 1, max(0, int(u * width)))
            y = min(height - 1, max(0, int(v * height)))
            idx = (y * width + x) * 4
            total += pixels[idx] + pixels[idx + 1] + pixels[idx + 2]
        if total / max(1, len(poly.loop_indices)) < 0.35:
            poly.material_index = 1
            count += 1
    print("band faces", count)


def export_glb(path):
    bpy.ops.object.select_all(action="DESELECT")
    athlete = bpy.data.objects["Athlete"]
    body = bpy.data.objects["Body"]
    athlete.hide_set(False)
    body.hide_set(False)
    athlete.select_set(True)
    body.select_set(True)
    bpy.context.view_layer.objects.active = athlete
    result = bpy.ops.export_scene.gltf(
        filepath=str(path),
        use_selection=True,
        export_format="GLB",
        export_animations=False,
        export_skins=True,
    )
    assert "FINISHED" in result


def rig():
    if not bpy.app.background:
        raise RuntimeError("Run in background Blender to preserve the live scene")
    bpy.ops.wm.open_mainfile(filepath=str(OPTIMIZED))
    body = bpy.data.objects["HeroOptimized"]
    apply_transforms(body)
    height = max(v.co.z for v in body.data.vertices) - min(v.co.z for v in body.data.vertices)
    body.scale = (TARGET_HEIGHT / height,) * 3
    apply_transforms(body)
    ground(body)

    athlete, source = load_athlete()
    marks = landmarks(body)
    helper = create_helper(marks, athlete)
    assign_nearest_weights(body, helper, pose_shoulders=True)
    bind(body, helper, "Helper")
    pose_helper_to_athlete(helper, athlete)
    apply_helper(body)
    bpy.data.objects.remove(helper, do_unlink=True)
    ground(body)
    height = max(v.co.z for v in body.data.vertices) - min(v.co.z for v in body.data.vertices)
    if abs(height - TARGET_HEIGHT) > 0.002:
        body.scale = (TARGET_HEIGHT / height,) * 3
        apply_transforms(body)
        ground(body)

    xs = [v.co.x for v in body.data.vertices]
    zs = [v.co.z for v in body.data.vertices]
    print("posed bounds x", min(xs), max(xs), "z", min(zs), max(zs), "width", max(xs) - min(xs))
    hip = [v.co for v in body.data.vertices if abs(v.co.z - 0.70) < 0.03]
    hip_width = max(p.x for p in hip) - min(p.x for p in hip)
    print("hip width", hip_width)
    if hip_width > 0.50:
        raise RuntimeError("Pants were distorted while posing the arms")

    body.name = "Body"
    body.data.name = "Body"
    assign_band_material(body)
    assign_nearest_weights(body, athlete)
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.mode_set(mode="WEIGHT_PAINT")
    bpy.ops.object.vertex_group_limit_total(limit=4)
    bpy.ops.object.vertex_group_normalize_all(lock_active=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    bind(body, athlete, "Athlete")
    source.hide_set(True)
    source.hide_render = True

    bpy.ops.wm.save_as_mainfile(filepath=str(OUT / "hero_rigged.blend"), compress=True)
    export_glb(OUT / "main_character_hero.glb")
    print("exported", OUT / "main_character_hero.glb", "tris", triangle_count(body),
          "verts", len(body.data.vertices), "groups", len(body.vertex_groups))


if __name__ == "__main__":
    rig()
