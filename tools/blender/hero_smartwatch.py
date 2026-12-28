"""Build a rigid, right-forearm watch on the fitted Athlete mesh."""
import math

import bmesh
import bpy
from mathutils import Vector

# 96 strap triangles, 92 case and glass triangles, 12 crown triangles.
TRIANGLES = 200


def watch_material():
    # One small dial and three neutral swatches for the strap, case and rim.
    # Godot tints the bright dial marks with the equipped stance's emission.
    image = bpy.data.images.new("WatchDial", 128, 128, alpha=False)
    clock = (
        "010 111   111 111",
        "110 101 . 101 101",
        "010 101   101 111",
        "010 101 . 101 101",
        "111 111   111 111",
    )
    pixels = []
    for row in range(128):
        for col in range(128):
            x, y = col - 64, row - 72
            radius = math.hypot(x, y)
            angle = math.atan2(x, y)
            if row < 16:
                shade = (0.014, 0.055, 0.215)[col // 43]
            elif 40 < radius < 45 and abs(angle) < 2.62:
                shade = 0.80 if angle < 1.34 else 0.085
            elif -34 <= x < 34 and -10 <= y < 10:
                glyph = clock[(9 - y) // 4][(x + 34) // 4]
                shade = 1.0 if glyph == "1" or (glyph == "." and x % 4 in (0, 1)) else 0.003
            elif abs(x) < 11 and -26 <= y < -21:
                shade = 0.52
            else:
                shade = 0.003
            pixels.extend((shade * 0.82, shade * 0.93, shade, 1))
    image.pixels.foreach_set(pixels)
    image.pack()
    material = bpy.data.materials.new("Smartwatch")
    tree = material.node_tree
    texture = tree.nodes.new("ShaderNodeTexImage")
    texture.image = image
    shader = tree.nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = 0.56
    tree.links.new(texture.outputs["Color"], shader.inputs["Base Color"])
    return material


def add_watch(body, rig):
    mesh = body.data
    mesh.materials.append(watch_material())
    bone = rig.data.bones["Forearm.R"]
    group = body.vertex_groups[bone.name].index
    along = (bone.head_local - bone.tail_local).normalized()
    outside = Vector((-1, 0, 0))
    outside = (outside - along * outside.dot(along)).normalized()
    front = along.cross(outside)
    # Measured centre of the sculpted wrist relative to the animation pivot.
    center = bone.tail_local + along * 0.045 + outside * 0.022 + front * 0.028
    normal = (outside + front * 0.30).normalized()
    across = along.cross(normal)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    deform = bm.verts.layers.deform.active
    uv = bm.loops.layers.uv.active
    strap, case, rim = (0.16, 0.0625), (0.5, 0.0625), (0.84, 0.0625)
    faces = []

    def vertex(offset):
        v = bm.verts.new(center + offset)
        v[deform][group] = 1.0
        return v

    def face(vertices, swatch):
        f = bm.faces.new(vertices)
        f.material_index = 1
        faces.append(f)
        for loop in f.loops:
            delta = loop.vert.co - center
            loop[uv].uv = swatch or (0.5 + delta.dot(across) * 14, 0.5625 + delta.dot(along) * 14)

    def bridge(a, b, swatch):
        for i in range(len(a)):
            face([a[i - 1], a[i], b[i], b[i - 1]], swatch)

    # A closed strap with the inside tucked into the skin to avoid daylight.
    rings = []
    for height, radius in [(-0.016, 0.046), (0.016, 0.049), (0.016, 0.034), (-0.016, 0.034)]:
        rings.append([vertex(along * height + radius * (normal * math.cos(t) + across * math.sin(t)))
                      for t in (i * math.tau / 12 for i in range(12))])
    for i in range(4):
        bridge(rings[i - 1], rings[i], strap)

    # Rounded-square housing, chamfer, inset bezel and glass.
    def outline(depth, size):
        points = []
        for i in range(4):
            angle = i * math.pi / 2
            corner = angle + math.pi / 4
            for j in range(3):
                arc = angle + j * math.pi / 4
                x = (size - 0.010) * math.sqrt(2) * math.cos(corner) + 0.010 * math.cos(arc)
                y = (size - 0.010) * math.sqrt(2) * math.sin(corner) + 0.010 * math.sin(arc)
                points.append(vertex(normal * depth + across * x + along * y))
        return points

    base = outline(0.039, 0.033)
    edge = outline(0.056, 0.033)
    lip = outline(0.059, 0.030)
    glass = outline(0.059, 0.027)
    face(base[::-1], case)
    bridge(base, edge, case)
    bridge(edge, lip, rim)
    bridge(lip, glass, strap)
    face(glass, None)

    crown = [[vertex(across * x + along * y + normal * z)
              for y, z in [(-0.007, 0.046), (0.007, 0.046), (0.007, 0.054), (-0.007, 0.054)]]
             for x in (0.032, 0.037)]
    bridge(*crown, rim)
    face(crown[0][::-1], rim)
    face(crown[1], rim)
    bmesh.ops.recalc_face_normals(bm, faces=faces)
    bmesh.ops.triangulate(bm, faces=faces)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()
