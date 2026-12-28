"""Build articulated hands on the refined hero. The source rig stays intact.

blender -b --factory-startup --python-exit-code 1 -P tools/blender/articulate_hero.py
godot --headless --script tools/blender/import_main_character_hero.gd -- articulated
"""
from pathlib import Path
import math
import sys
import bpy
import bmesh
from mathutils import Vector as V

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
import rig_main_character_hero as hero

OUT = hero.ROOT / '.godot' / 'articulation'
# Flat forearm swatch on the refined 1024px outfit atlas.
SKIN = (933 / 1024, 5 / 1024)
DIGITS = ('Little', 'Ring', 'Middle', 'Index', 'Thumb')


def smooth(a, b, x):
    t = min(1., max(0., (x-a)/(b-a)))
    return t*t*(3-2*t)


def hand(body, rig, bm, sign, side, chains):
    bones = rig.data.bones
    wrist = bones['Hand'+side].head_local.copy()
    d = (wrist - bones['Forearm'+side].head_local).normalized()
    outside = V((sign, 0, 0))
    outside = (outside - d * outside.dot(d)).normalized()
    front = outside.cross(d) * -sign
    # Move the offset cuff back over the original animated wrist pivot.
    shift = outside * .022 + front * .028
    watch = {v for f in bm.faces if f.material_index == 1 for v in f.verts}
    for v in bm.verts:
        if v.co.x * sign < .27:
            continue
        t = (v.co - wrist).dot(d)
        if v in watch:
            v.co -= shift
        else:
            v.co -= shift * smooth(-.18, -.08, t)
    plane = wrist - d * .018
    geom = [e for e in bm.edges if all(v.co.x*sign > .30 and v not in watch for v in e.verts)]
    faces = {f for e in geom for f in e.link_faces}
    bmesh.ops.bisect_plane(bm, geom=geom+list(faces), dist=.000001, plane_co=plane, plane_no=d)
    cut = [v for v in bm.verts if v not in watch and (v.co-plane).dot(d) > .000001 and v.co.x*sign > .30]
    bmesh.ops.delete(bm, geom=cut, context='VERTS')
    rim = [v for v in bm.verts if v.is_boundary and v.co.x*sign > .30]
    assert len(rim) >= 6 and all(abs((v.co-plane).dot(d)) < .0001 for v in rim)
    deform = bm.verts.layers.deform.active
    uv = bm.loops.layers.uv.active
    palm = 'Hand' + side
    fore = 'Forearm' + side
    for v in rim:
        v[deform].clear()
        v[deform][body.vertex_groups[fore].index] = 1.
    # Roll the back of the hand toward the existing run clip's palm normal.
    back = (outside * .88 + front * .475).normalized()
    radial = back.cross(d) * -sign
    new_faces = []

    def vert(co, weights):
        v = bm.verts.new(co)
        for name, amount in weights.items():
            if name not in body.vertex_groups:
                body.vertex_groups.new(name=name)
            v[deform][body.vertex_groups[name].index] = amount
        return v

    def face(vs):
        f = bm.faces.new(vs)
        f.smooth = True
        new_faces.append(f)
        for loop in f.loops:
            loop[uv].uv = SKIN

    def bridge(a, b, skip=-1):
        for i in range(len(a)):
            if i != skip:
                face([a[i-1], a[i], b[i], b[i-1]])

    def section(t, width, depth, weights):
        ring = []
        for j in range(10):
            x = ((j if j < 5 else 9-j) - 2) * .5
            y = (1 if j < 5 else -1) * (1 - .47 * x*x)
            ring.append(vert(wrist + d*t + radial*(x*width) + back*(y*depth), weights))
        return ring

    heel = section(.006, .036, .030, {palm:.65, fore:.35})
    middle = section(.041, .043, .024, {palm:1})
    knuckles = section(.082, .044, .016, {palm:1})
    # The cut follows existing triangles, so its vertex count varies by side.
    def angle(v):
        p = v.co - wrist
        return math.atan2(p.dot(back), p.dot(radial))
    rim.sort(key=angle)
    ring = sorted(heel, key=angle)
    i = j = 0
    while i < len(rim) or j < len(ring):
        a, b = rim[i-1], ring[j-1]
        if j == len(ring) or (i < len(rim) and angle(rim[i]) < angle(ring[j])):
            face([a, b, rim[i]])
            i += 1
        else:
            face([a, b, ring[j]])
            j += 1
    bridge(heel, middle, 5)
    bridge(middle, knuckles)

    for digit, name in enumerate(DIGITS):
        if digit == 4:
            base = [heel[4], middle[4], middle[5], heel[5]]
            axis = (d*.82 + radial - back*.52).normalized()
            length = .068
        else:
            base = [knuckles[digit], knuckles[digit+1], knuckles[8-digit], knuckles[9-digit]]
            axis = (d + radial * ((digit-1.5)*.048)).normalized()
            length = (.060, .076, .081, .074)[digit]
        origin = sum((v.co for v in base), V()) / 4
        wide = (radial - axis*radial.dot(axis)).normalized() if digit < 4 else (d-axis*d.dot(axis)).normalized()
        normal = wide.cross(axis) * sign
        if normal.dot(back) < 0:
            normal.negate()
        names = [f'{name}{k}{side}' for k in (1, 2, 3)]
        stations = [origin + axis * length * f for f in (0, .45, .76, 1)]
        for k, bone in enumerate(names):
            chains.append((bone, names[k-1] if k else palm, stations[k], stations[k+1], -normal))
        last = base
        radius = (.009, .010, .010, .010, .012)[digit]
        for t, scale, weights in [
                (.19, 1, {names[0]:1}), (.45, .94, {names[0]:.48, names[1]:.52}),
                (.76, .85, {names[1]:.48, names[2]:.52}), (.89, .81, {names[2]:1}),
                (.975, .48, {names[2]:1})]:
            ring = [vert(origin + axis*(length*t) + (wide*x + normal*y)*radius*scale, weights)
                    for x, y in ((-1,1), (1,1), (1,-1), (-1,-1))]
            bridge(last, ring)
            last = ring
        tip = vert(stations[-1], {names[2]:1})
        for k in range(4):
            face([last[k-1], last[k], tip])

    bmesh.ops.triangulate(bm, faces=new_faces)


def supports(body, rig, bm, side, chains):
    deform = bm.verts.layers.deform.active
    for parent, child, helper in [('UpperArm','Forearm','Elbow'), ('Thigh','Shin','Knee'),
                                   ('Forearm','Hand','Wrist')]:
        bone = rig.data.bones[child+side]
        name = helper+side
        chains.append((name, parent+side, bone.head_local.copy(), bone.tail_local.copy(), bone.matrix_local.col[2].xyz))
        a, b = (body.vertex_groups[n+side].index for n in (parent, child))
        index = body.vertex_groups.new(name=name).index
        for v in bm.verts:
            w = v[deform]
            if a not in w or b not in w or len(w) > 3:
                continue
            # Preserve volume at the fold with a half-angle support joint.
            transfer = min(w[a], w[b]) * .82
            w[a] -= transfer
            w[b] -= transfer
            w[index] = transfer * 2


def build():
    if not bpy.app.background:
        raise RuntimeError('Run in a background Blender instance')
    bpy.ops.wm.open_mainfile(filepath=str(hero.OUT / 'refined' / 'hero_rigged.blend'))
    body = bpy.data.objects['Body']
    rig = bpy.data.objects['Athlete']
    bm = bmesh.new()
    bm.from_mesh(body.data)
    chains = []
    for sign, side in ((1, '.L'), (-1, '.R')):
        hand(body, rig, bm, sign, side, chains)
        supports(body, rig, bm, side, chains)
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    assert not any(e.is_boundary for e in bm.edges)
    bm.to_mesh(body.data)
    bm.free()
    bpy.context.view_layer.objects.active = rig
    # Each side gets an explicit roll. Blender's live symmetry would
    # overwrite the opposite hand's flexion axes during align_roll.
    rig.data.use_mirror_x = False
    bpy.ops.object.mode_set(mode='EDIT')
    for name, parent, start, end, z in chains:
        bone = rig.data.edit_bones.new(name)
        bone.parent = rig.data.edit_bones[parent]
        bone.head, bone.tail = start, end
        bone.align_roll(z)
    bpy.ops.object.mode_set(mode='OBJECT')
    for name, _, _, _, z in chains:
        assert rig.data.bones[name].matrix_local.col[2].xyz.dot(z) > .999, name
    # Spend the mobile triangle budget on fingers instead of flat clothing.
    group = body.vertex_groups.new(name='Clothing')
    group.add([v.index for v in body.data.vertices if abs(v.co.x) < .23 and
               (.23 < v.co.z < .39 or .65 < v.co.z < 1.28)], 1., 'REPLACE')
    bpy.context.view_layer.objects.active = body
    reduce = body.modifiers.new('Clothing detail', 'DECIMATE')
    reduce.ratio = 5999.9 / hero.triangle_count(body)
    reduce.vertex_group = group.name
    reduce.vertex_group_factor = 1000.
    reduce.use_collapse_triangulate = True
    bpy.ops.object.modifier_move_to_index(modifier=reduce.name, index=0)
    bpy.ops.object.modifier_apply(modifier=reduce.name)
    body.vertex_groups.remove(body.vertex_groups['Clothing'])
    # Collapsing a fabric edge can combine more than four influences.
    # Resolve the limit explicitly before glTF packs the skin.
    for v in body.data.vertices:
        weights = sorted(((g.weight, g.group) for g in v.groups), reverse=True)
        if len(weights) > 4:
            for _, index in weights[4:]:
                body.vertex_groups[index].remove([v.index])
            total = sum(w for w, _ in weights[:4])
            for w, index in weights[:4]:
                body.vertex_groups[index].add([v.index], w / total, 'REPLACE')
    print('Triangles', hero.triangle_count(body))
    assert hero.triangle_count(body) <= 6000
    OUT.mkdir(parents=True, exist_ok=True)
    bpy.context.preferences.filepaths.save_version = 0
    hero.export_glb(OUT/'main_character_hero.glb')
    # Blender pose previews follow the fold too. The runtime computes the
    # swing component after animation blending and has no Blender dependency.
    for side in ('.L', '.R'):
        for helper, driver in [('Elbow', 'Forearm'), ('Knee', 'Shin'), ('Wrist', 'Hand')]:
            support = rig.pose.bones[helper + side]
            copy = support.constraints.new('COPY_ROTATION')
            copy.target = rig
            copy.subtarget = driver + side
            copy.target_space = copy.owner_space = 'LOCAL'
            copy.use_y = False
            copy.influence = .5
    rig.data.display_type = 'STICK'
    rig.show_in_front = True
    bpy.context.view_layer.update()
    bpy.ops.wm.save_as_mainfile(filepath=str(OUT/'hero.blend'), compress=True)


if __name__ == '__main__':
    build()
