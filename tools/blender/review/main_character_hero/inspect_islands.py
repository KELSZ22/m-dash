import bpy
from mathutils import Vector

bpy.ops.wm.open_mainfile(
    filepath="/mnt/storage/Linux/Personal-projects/m-dash/tools/blender/review/main_character_hero/optimized.blend"
)
obj = bpy.data.objects["HeroOptimized"]
bpy.ops.object.select_all(action="DESELECT")
obj.select_set(True)
bpy.context.view_layer.objects.active = obj
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
height = max(v.co.z for v in obj.data.vertices) - min(v.co.z for v in obj.data.vertices)
obj.scale = (1.812388 / height,) * 3
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
zs = [v.co.z for v in obj.data.vertices]
obj.location.z += 0.006569 - min(zs)
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

mesh = obj.data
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

print("islands", len(islands), "verts", count)
candidates = []
for island in islands:
    pts = [mesh.vertices[i].co for i in island]
    cx = sum(p.x for p in pts) / len(pts)
    cy = sum(p.y for p in pts) / len(pts)
    cz = sum(p.z for p in pts) / len(pts)
    min_z = min(p.z for p in pts)
    max_z = max(p.z for p in pts)
    min_x = min(p.x for p in pts)
    max_x = max(p.x for p in pts)
    if abs(cx) >= 0.16 and cz >= 0.70:
        candidates.append((len(island), cx, cy, cz, min_z, max_z, min_x, max_x))

candidates.sort(reverse=True)
print("lateral high islands", len(candidates), "verts", sum(c[0] for c in candidates))
print("largest lateral:")
for row in candidates[:25]:
    print(" ", row)

# current classifier hits
arm = body = 0
leaks = []
for island in islands:
    pts = [mesh.vertices[i].co for i in island]
    cx = sum(p.x for p in pts) / len(pts)
    cz = sum(p.z for p in pts) / len(pts)
    min_z = min(p.z for p in pts)
    max_z = max(p.z for p in pts)
    is_arm = (abs(cx) >= 0.18 and cz >= 0.78) or (abs(cx) >= 0.16 and cz >= 0.96)
    if is_arm:
        arm += len(island)
        if min_z < 0.70:
            leaks.append((len(island), round(cx, 3), round(cz, 3), round(min_z, 3), round(max_z, 3)))
    else:
        body += len(island)
print("current arm verts", arm)
print("arm islands reaching below 0.70", len(leaks), "verts", sum(x[0] for x in leaks))
for row in sorted(leaks, reverse=True)[:20]:
    print(" leak", row)

# proposed: min_z high
prop = 0
prop_islands = 0
for island in islands:
    pts = [mesh.vertices[i].co for i in island]
    cx = sum(p.x for p in pts) / len(pts)
    cz = sum(p.z for p in pts) / len(pts)
    min_z = min(p.z for p in pts)
    max_z = max(p.z for p in pts)
    if abs(cx) >= 0.18 and min_z >= 0.78 and max_z <= 1.50:
        prop += len(island)
        prop_islands += 1
print("proposed arm verts", prop, "islands", prop_islands)
