import bpy

bpy.ops.wm.open_mainfile(
    filepath="/mnt/storage/Linux/Personal-projects/m-dash/tools/blender/review/main_character_hero/optimized.blend"
)
obj = bpy.data.objects["HeroOptimized"]
bpy.ops.object.select_all(action="DESELECT")
obj.select_set(True)
bpy.context.view_layer.objects.active = obj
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
hands = []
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
    pts = [mesh.vertices[i].co for i in island]
    cx = sum(p.x for p in pts) / len(pts)
    cz = sum(p.z for p in pts) / len(pts)
    min_z = min(p.z for p in pts)
    max_z = max(p.z for p in pts)
    if abs(cx) >= 0.20 and 0.78 <= cz <= 0.95:
        hands.append((len(island), round(cx, 3), round(cz, 3), round(min_z, 3), round(max_z, 3)))
print("hand-height lateral islands", len(hands), "verts", sum(h[0] for h in hands))
low = [h for h in hands if h[3] < 0.78]
print("those with min_z < 0.78", len(low), "verts", sum(h[0] for h in low))
for row in sorted(hands, reverse=True)[:15]:
    print(" ", row)
print("lowest min_z", min((h[3] for h in hands), default=None))
