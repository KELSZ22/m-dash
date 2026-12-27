"""Fit the isolated study to the existing Athlete rest pose without changing clips."""
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "tools/blender/review/raid_runner"
RIG = ROOT / "assets/models/characters/main_character_base.blend"


def ramp(x, a, b):
    t = max(0, min(1, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def arm_vertices(mesh):
    # Follow the mesh up from the wrists. A coordinate cut alone would count
    # some of the trouser fabric as part of the fist.
    neighbors = [[] for v in mesh.vertices]
    for edge in mesh.edges:
        a, b = edge.vertices
        neighbors[a].append(b)
        neighbors[b].append(a)
    queue = [v.index for v in mesh.vertices if abs(v.co.x) > .09 and .33 < v.co.z < .36]
    arms = set(queue)
    for index in queue:
        for n in neighbors[index]:
            if n not in arms and mesh.vertices[n].co.z < .443:
                arms.add(n)
                queue.append(n)
    assert min(mesh.vertices[i].co.z for i in arms) > .28
    return arms


def fit(p, is_arm):
    x, y, z = p
    if not is_arm:
        x -= .004 * ramp(z, .105, .255) * (1 - ramp(z, .26, .45))
    side = 1 if x > 0 else -1
    suffix = '.L' if side > 0 else '.R'
    x = abs(x)
    if z < .376 and not is_arm:
        # Align the widely spaced bare feet with the planted ankle pivots.
        ankle = 1 - ramp(z, .033, .073)
        knee = 1 - ramp(z, .165, .219)
        inseam = ramp(z, .198, .265) * (1 - ramp(x, .002, .041))
        height = .005 + 2.78 * z + .135 * inseam * (1 - ramp(z, .265, .366))
        leg = 1 - ramp(height, .852, .989)
        leg *= 1 - (1 - ramp(x, .001, .031)) * ramp(height, .796, .860)
        axis = .162 - .118 * (height - .116)
        center = .072 - .16 * (z - .045) + .001 * side
        width = 1.88 + .23 * ramp(z, .186, .29)
        foot_x = .165 + 1.68 * (x - .073) + .41 * (y - .012) + .022 * ramp(-y, .015, .075)
        foot_y = 1.73 * (y - .018) - .26 * (x - .073) + .015 * ramp(-y, .025, .08)
        # Taper the inner seam so the folded leg clears the roof during slides.
        offset = width * (x - center)
        leg_x = axis + offset - .45 * min(0, offset)
        leg_y = 1.98 * (y - .014 + .020 * ramp(z, .04, .185))
        # Draw in the back of the knee where the fabric folds during recovery.
        bend = 1 - ramp(abs(height - .524), .035, .162)
        fold = bend * ramp(leg_y + .70 * (axis - leg_x), -.025, .089)
        leg_x += .022 * fold
        leg_y -= .061 * fold
        p.x = side * (leg * (ankle * foot_x + (1 - ankle) * leg_x) + (1 - leg) * 2.36 * x)
        p.y = leg * (ankle * foot_y + (1 - ankle) * leg_y) + (1 - leg) * 2.38 * y
        p.z = height
        return {'Pelvis': 1 - leg, 'Thigh' + suffix: leg - knee,
                'Shin' + suffix: knee - ankle, 'Foot' + suffix: ankle}

    head = ramp(z, .514, .548)
    neck = ramp(z, .495, .527) * (1 - ramp(x, .027, .049))
    neck = max(neck, head)
    spine = ramp(z, .37, .417)
    chest = ramp(z, .417, .46)
    p.x *= 2.36 + .10 * head
    p.y = (y - .010 * head) * 2.38
    p.z = .005 + 2.78 * z - .27 * max(z - .5, 0)

    # Blend the deltoid into the shirt, then line the elbow and wrist up
    # with the A-pose axes. Keep the fist rigid below the cuff.
    arm = float(is_arm)
    if .443 <= z < .53:
        arm = ramp(x, .037, .063) * (1 - ramp(z, .511, .53))
    if arm:
        upper = (.495 - z) / .078
        lower = max(0, upper - 1)
        upper = min(1, upper)
        grip = ramp(lower, .92, 1.5)
        dx = x - (.061 + .019 * upper + .020 * lower - .016 * grip)
        dy = y - (.012 + .007 * upper - .015 * lower)
        target = Vector((side * (.1644 + .161 * upper + .146 * lower + 2.01 * dx + .010 * grip),
                         2.15 * dy - .022 * lower - .008 * grip,
                         1.3863 - .1644 * upper - .187 * lower + 1.16 * dx + .010 * grip))
        p[:] = p.lerp(target, arm)
        elbow = 1 - ramp(z, .395, .435)
        wrist = 1 - ramp(z, .327, .352)
        return {'Chest': 1 - arm, 'UpperArm' + suffix: arm * (1 - elbow),
                'Forearm' + suffix: arm * (elbow - wrist), 'Hand' + suffix: arm * wrist}
    return {'Pelvis': 1 - spine, 'Spine': spine - chest, 'Chest': chest - neck,
            'Neck': neck - head, 'Head': head}


def repair_grip(body, arms):
    # The four-view texture projects the trouser stripe onto the thumb and
    # leaves the newly separated palm unpainted. Bake a local skin glaze.
    mesh = body.data
    mask = mesh.attributes.new('Grip', 'FLOAT', 'POINT')
    for index in arms:
        x, _, z = mesh.vertices[index].co
        thumb = (1 - ramp(x, .083, .095)) if x > 0 else 0
        mask.data[index].value = (1 - ramp(z, .311, .333)) * (.28 + .72 * thumb)

    material = mesh.materials[0]
    tree = material.node_tree
    color = tree.nodes['Principled BSDF'].inputs['Base Color']
    texture = color.links[0].from_node
    texture.interpolation = 'Closest'
    attribute = tree.nodes.new('ShaderNodeAttribute')
    attribute.attribute_name = 'Grip'
    mix = tree.nodes.new('ShaderNodeMixRGB')
    mix.inputs[2].default_value = (.72, .256, .108, 1)
    tree.links.new(attribute.outputs['Fac'], mix.inputs[0])
    tree.links.new(texture.outputs['Color'], mix.inputs[1])
    tree.links.new(mix.outputs[0], color)
    target = tree.nodes.new('ShaderNodeTexImage')
    target.image = bpy.data.images.new("Runner", *texture.image.size, alpha=False)
    tree.nodes.active = target
    bpy.ops.object.bake(type='DIFFUSE', pass_filter={'COLOR'}, margin=6,
                        use_selected_to_active=False)
    target.image.pack()
    tree.links.new(target.outputs['Color'], color)
    for node in (texture, mix, attribute):
        tree.nodes.remove(node)
    mesh.attributes.remove(mask)


def build():
    if not bpy.app.background:
        raise RuntimeError("Run in background Blender to preserve the open scene")
    bpy.ops.wm.open_mainfile(filepath=str(OUTPUT / "study.blend"))
    body = bpy.data.objects['Body']
    mesh = body.data
    with bpy.data.libraries.load(str(RIG)) as (_, data):
        data.objects = ['Athlete']
    rig = data.objects[0]
    bpy.context.scene.collection.objects.link(rig)
    rig.hide_select = rig.hide_viewport = rig.hide_render = False
    rig.hide_set(False)
    arms = arm_vertices(mesh)
    repair_grip(body, arms)
    outfit = mesh.materials[0]
    outfit.node_tree.nodes['Principled BSDF'].inputs['Roughness'].default_value = .81
    outfit.use_backface_culling = True
    band = outfit.copy()
    band.name = 'Band'
    mesh.materials.append(band)
    for face in mesh.polygons:
        if face.vertices[0] in arms and .341 < face.center.z < .362:
            face.material_index = 1

    groups = {b.name: body.vertex_groups.new(name=b.name) for b in rig.data.bones}
    for v in mesh.vertices:
        weights = fit(v.co, v.index in arms)
        assert min(weights.values()) >= 0 and abs(sum(weights.values()) - 1) < 1e-5
        for bone, weight in weights.items():
            if weight:
                groups[bone].add([v.index], weight, 'REPLACE')
    mesh.update()
    body.parent = rig
    body.modifiers.new("Athlete", 'ARMATURE').object = rig
    rig.select_set(True)
    body.select_set(True)
    bpy.context.view_layer.objects.active = rig
    for area in bpy.context.screen.areas:
        if area.type == 'VIEW_3D':
            area.spaces.active.shading.color_type = 'TEXTURE'
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str(OUTPUT / "raid_runner.blend"), compress=True)
    result = bpy.ops.export_scene.gltf(filepath=str(OUTPUT / "raid_runner.glb"),
                                       use_selection=True, export_format='GLB',
                                       export_animations=False)
    assert 'FINISHED' in result


if __name__ == '__main__':
    build()
