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
print("shoulder islands:")
rows = []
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
    min_x = min(p.x for p in pts)
    max_x = max(p.x for p in pts)
    if max_z >= 1.20 and min_z <= 1.45 and max(abs(min_x), abs(max_x)) >= 0.12:
        region = "body"
        if cz >= 1.50 or min_z >= 1.48:
            region = "head"
        elif abs(cx) >= 0.18 and cz >= 0.78 and min_z >= 0.78:
            region = "arm"
        elif abs(cx) >= 0.16 and cz >= 0.96 and min_z >= 0.90:
            region = "arm"
        rows.append((len(island), region, round(cx, 3), round(cz, 3), round(min_z, 3), round(max_z, 3), round(min_x, 3), round(max_x, 3)))
rows.sort(reverse=True)
for row in rows[:40]:
    print(row)
print("count", len(rows), "verts", sum(r[0] for r in rows))
print("by region", {k: sum(r[0] for r in rows if r[1]==k) for k in ("arm","body","head")})
