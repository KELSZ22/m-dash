"""Export the approved scene from a disposable Blender process, keeping linked placements."""
from collections import Counter
from pathlib import Path
import sys
import bpy
import numpy as np
from mathutils import Matrix

if not bpy.app.background or 'M_DASH_TONDO' not in bpy.data.collections:
    raise RuntimeError('Open mithi.blend in Blender background mode')

target = Path(__file__).resolve().parents[3] / 'assets/models/mithi/mithi.glb'
target.parent.mkdir(parents=True, exist_ok=True)
palette = sorted((m for m in bpy.data.materials if m.asset_data), key=lambda m: m.name)
cols, rows, tile = 9, 8, 128
assert len(palette) <= cols * rows


def atlas():
    """Convert Blender's packed finish maps to a single mobile glTF surface."""
    color = np.ones((tile * rows, tile * cols, 4), 'f')
    orm = np.ones_like(color)
    finishes = {}
    for pic in bpy.data.images:
        if pic.name.endswith('color • finish'):
            pixels = np.empty(512 * 512 * 4, 'f')
            pic.pixels.foreach_get(pixels)
            finishes[pic] = pixels.reshape(tile, 4, tile, 4, 4).mean(axis=(1, 3))
    for i, mat in enumerate(palette):
        y, x = divmod(i, cols)
        sl = np.s_[y*tile:(y+1)*tile, x*tile:(x+1)*tile]
        shader = mat.node_tree.nodes['Principled BSDF']
        rgb = np.array(mat.diffuse_color[:3])
        roughness = shader.inputs['Roughness'].default_value
        for node in mat.node_tree.nodes:
            if node.type == 'TEX_IMAGE' and node.image in finishes:
                values = finishes[node.image]
                rgb = rgb * values[:, :, :1] * 1.27
                roughness = values[:, :, 1]
        color[sl][:, :, :3] = 1.055 * rgb ** (1/2.4) - .055
        orm[sl][:, :, 1] = roughness
        orm[sl][:, :, 2] = shader.inputs['Metallic'].default_value

    mat = bpy.data.materials.new('Mithi daylight')
    nodes = mat.node_tree.nodes
    link = mat.node_tree.links.new
    shader = nodes['Principled BSDF']
    for name, data in [('MithiPigment', color), ('MithiFinish', orm)]:
        pic = bpy.data.images.new(name, width=cols*tile, height=rows*tile)
        pic.colorspace_settings.name = 'Non-Color'
        pic.pixels.foreach_set(data.clip(0, 1).ravel())
        pic.pack()
        tex = nodes.new('ShaderNodeTexImage')
        tex.image = pic
        if data is color:
            pic.colorspace_settings.name = 'sRGB'
            link(tex.outputs[0], shader.inputs['Base Color'])
        else:
            split = nodes.new('ShaderNodeSeparateColor')
            link(tex.outputs[0], split.inputs[0])
            link(split.outputs[1], shader.inputs['Roughness'])
            link(split.outputs[2], shader.inputs['Metallic'])
    return mat


finish = atlas()
slots = {mat: i for i, mat in enumerate(palette)}


def retain(mesh, poly):
    # Omit bolts, backs of tiny trim and condenser grille wires. Keep lettering,
    # folded sheet profiles, hanging cables and double-sided foliage.
    name = mesh.name
    if 'walls and trim' in name and mesh.materials[poly.material_index].name == 'Canvas | linen':
        return True  # Side-facing BUKAS lettering
    if name in ('Sari-sari', 'Panaderya', 'Kusina'):
        return poly.area > .003 or poly.normal.y < -.97
    if name in ('Bougainvillea', 'Gumamela'):
        return poly.area > .008 or poly.normal.y < -.62
    if name == 'Split condenser':
        return poly.area > .009 or (poly.normal.y < -.9 and poly.index % 3 == 0)
    if name.startswith(('Sidewalks', 'Jeepney', 'Tricycle', 'Niyog', 'Sampayan', 'Gabi')):
        return True
    if name == 'Manga':
        # Retain the leaf clusters, discard the small accent leaves.
        return len(poly.vertices) > 3
    if name.startswith('Bintana'):
        return poly.area > .025 and (poly.normal.y < -.3 or poly.normal.z > .6)
    return poly.area > .009


def bake(key, components):
    # Collapse only within a single design. The first node and all copies reference
    # the same mesh. Keep the original entrance origin for street placement.
    vertices, faces, colors = [], [], []
    for part, transform in components:
        data = part.data
        first = len(vertices)
        vertices.extend(transform @ v.co for v in data.vertices)
        local = [slots[mat] for mat in data.materials]
        for poly in data.polygons:
            if retain(data, poly):
                faces.append(tuple(first + k for k in poly.vertices))
                colors.append(local[poly.material_index])
    mesh = bpy.data.meshes.new(key)
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(finish)
    mesh.update()
    # Project each face into its padded swatch, preserving direction and aspect
    # across the pressed roof strips. The pack has one material per mesh.
    counts = np.array([len(f) for f in faces])
    starts = counts.cumsum() - counts
    indices = np.empty(len(mesh.loops), 'i')
    mesh.loops.foreach_get('vertex_index', indices)
    p = np.array(vertices, dtype='f')[indices]
    normals = np.empty((len(faces), 3), 'f')
    mesh.polygons.foreach_get('normal', normals.ravel())
    axis = np.repeat(np.abs(normals).argmax(axis=1), counts)
    uv = np.column_stack((np.where(axis == 0, p[:, 1], p[:, 0]),
                          np.where(axis == 2, p[:, 1], p[:, 2])))
    lo = np.minimum.reduceat(uv, starts)
    span = np.maximum.reduceat(uv, starts) - lo
    uv -= np.repeat(lo, counts, axis=0)
    uv /= np.repeat(np.maximum(span, 1.4), counts, axis=0)
    y, x = np.divmod(colors, cols)
    uv = (uv * .89 + .055 + np.repeat(np.column_stack((x, y)), counts, axis=0)) / (cols, rows)
    mesh.uv_layers.new(name='Mithi').data.foreach_set('uv', uv.astype('f').ravel())
    return mesh


class Trim:
    """Simple architectural infill for the taller Raid addresses. One draw per assembly."""
    def __init__(self):
        self.verts, self.faces, self.colors, self.parts = [], [], [], []

    def box(self, x, y, z, w, d, h, color):
        base = len(self.verts)
        for k in (-1, 1):
            for i, j in [(-1, -1), (1, -1), (1, 1), (-1, 1)]:
                self.verts.append((x+i*w/2, y+j*d/2, z+k*h/2))
        for face in [(3,2,1,0), (4,5,6,7), (0,1,5,4), (1,2,6,5), (2,3,7,6), (3,0,4,7)]:
            self.faces.append(tuple(base + j for j in face))
            self.colors.append(slots[bpy.data.materials[color]])

    def attach(self, name, location, scale=(1, 1, 1)):
        transform = Matrix.Translation(location) @ Matrix.Diagonal((*scale, 1))
        self.parts.append((bpy.data.objects.new('Part', bpy.data.meshes[name]), transform))

    def finish(self, key):
        mesh = bpy.data.meshes.new('Infill')
        mesh.from_pydata(self.verts, [], self.faces)
        for mat in palette:
            mesh.materials.append(mat)
        mesh.polygons.foreach_set('material_index', np.array(self.colors, 'i'))
        mesh.update()
        self.attach(mesh.name, (0, 0, 0))
        return bake(key, self.parts)


def lower_floors(n):
    m = Trim()
    h = 3.12*n
    m.box(0, 4, h/2, 6, 8, h, 'Limewash | render')
    # The original ground floor now opens onto an outdoor gallery.
    m.box(0, -1.06, h-.105, 6.08, 2.23, .21, 'Limewash | bone')
    m.box(0, -2.13, h+.99, 6.06, .067, .069, 'Enamel | iron')
    for post in range(23):
        m.box((post-11)*.27, -2.13, h+.49, .034, .034, 1, 'Enamel | iron')
    for side in (-1, 1):
        m.box(2.96*side, -1.06, h+.49, .126, 2.18, 1, 'Limewash | cement')
        m.box(2.82*side, -.91, h-.34, .17, 1.86, .35, 'Limewash | cement')
    for j in range(n):
        z = j*3.12
        m.box(0, 4, z+2.97, 6.26, 8.26, .26, 'Limewash | bone')
        for side in (-1, 1):
            for y in (1.89, 5.92):
                m.box(3.03*side, y, z+1.62, .09, 1.51, 1.34, 'Glass | glass')
                m.box(3.08*side, y, z+.94, .26, 1.71, .1, 'Limewash | bone')
            x = side*1.42
            if j == 0:
                m.box(x, -.07, 1.26, 2.44, .16, 2.51, 'Galvanized | smoke')
                for k in range(9):
                    m.box(x, -.16, .12+k*.26, 2.43, .034, .04, 'Steel | steel')
            else:
                m.attach('Bintana 1' if j%2 else 'Bintana 2', (x, 0, z))
    return m.finish('Storeys' + str(n))


def balcony(style):
    m = Trim()
    m.box(0, -.53, -.14, 4.64, 1.43, .28, 'Limewash | bone')
    m.box(0, -1.23, -.17, 4.68, .12, .13, 'Enamel | teal')
    m.attach('Rehas 1' if style == 'Veranda' else 'Rehas 0', (0, -1.19, 0), (1.24, 1, 1))
    for side in (-1, 1):
        m.box(2.2*side, -1.16, .54, .18, .18, 1.08, 'Limewash | butter')
        m.box(2.18*side, -.41, -.51, .14, .9, .76, 'Limewash | cement')
    if style == 'Wash':
        m.attach('Sampayan', (0, -.74, .01))
        m.attach('Gabi', (1.53, -.48, 0))
    else:
        m.attach('Bougainvillea', (.32, -1.2, .96), (1.23, 1, 1))
        m.attach('Gumamela', (-1.72, -.51, 0), (1.44, 1.44, 1.44))
        for side in (-1, 1):
            m.box(side*2.21, -1.14, 1.15, .096, .096, 2.3, 'Timber | narra')
            m.box(side*2.21, -.07, 1.29, .096, .096, 2.58, 'Timber | narra')
        panel = next(m for m in bpy.data.meshes if m.name.startswith('lean • blue'))
        m.attach(panel.name, (0, -1.6, 2.21), (1, .26, .46))
    return m.finish(style)


def export_details():
    bpy.ops.object.select_all(action='DESELECT')
    for mesh in [lower_floors(2), lower_floors(3), lower_floors(4), balcony('Veranda'), balcony('Wash')]:
        node = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.scene.collection.objects.link(node)
        node.select_set(True)
    bpy.context.view_layer.update()
    result = bpy.ops.export_scene.gltf(
        filepath=str(target.with_name('mithi_details.glb')), export_format='GLB',
        use_selection=True, export_yup=True, export_texcoords=True, export_normals=True,
        export_materials='NONE', export_animations=False, export_cameras=False, export_lights=False)
    assert 'FINISHED' in result


def main():
    placements = []
    meshes = {}
    for node in list(bpy.context.view_layer.objects):
        if node.hide_render:
            continue
        if node.instance_collection:
            source = node.instance_collection
            parts = [(part, part.matrix_local.copy()) for part in source.objects]
        elif node.type == 'MESH':
            source = node.data
            parts = [(node, Matrix.Identity(4))]
        else:
            continue
        key = 'Mithi' + source.name.split(' • ')[0].replace(' ', '')
        if key not in meshes:
            meshes[key] = bake(key, parts)
        placements.append((key, node.matrix_world.copy()))

    bpy.ops.object.select_all(action='DESELECT')
    used = Counter()
    for key, pose in placements:
        name = key if not used[key] else f'{key}_{used[key]:03}'
        used[key] += 1
        node = bpy.data.objects.new(name, meshes[key])
        bpy.context.scene.collection.objects.link(node)
        node.matrix_world = pose
        node.select_set(True)
    bpy.context.view_layer.update()
    print('Mithi:', len(placements), 'placements,', len(meshes), 'meshes,',
          sum(len(m.polygons) for m in meshes.values()), 'source faces')
    result = bpy.ops.export_scene.gltf(
        filepath=str(target), export_format='GLB', use_selection=True, export_yup=True,
        export_normals=True, export_texcoords=True, export_animations=False,
        export_cameras=False, export_lights=False)
    assert 'FINISHED' in result


if "details-only" not in sys.argv:
    main()
export_details()
