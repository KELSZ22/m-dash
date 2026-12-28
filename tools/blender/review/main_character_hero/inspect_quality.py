import bpy

bpy.ops.wm.open_mainfile(
    filepath="/mnt/storage/Linux/Personal-projects/m-dash/tools/blender/review/main_character_hero/hero_rigged.blend"
)
img = bpy.data.images.get("texture_pbr_20250901")
print("albedo", img.name, tuple(img.size), "channels", img.channels, "alpha_mode", img.alpha_mode)
w, h = img.size
px = img.pixels[:]
step = 32
zeros = partial = ones = black = total = 0
min_a = 1.0
max_a = 0.0
for y in range(0, h, step):
    row = y * w
    for x in range(0, w, step):
        i = (row + x) * 4
        a = px[i + 3]
        total += 1
        min_a = min(min_a, a)
        max_a = max(max_a, a)
        if a < 0.01:
            zeros += 1
        elif a < 0.99:
            partial += 1
        else:
            ones += 1
        if px[i] + px[i + 1] + px[i + 2] < 0.05:
            black += 1
print(
    "sampled",
    total,
    "alpha min/max",
    round(min_a, 4),
    round(max_a, 4),
    "zero",
    zeros,
    "partial",
    partial,
    "opaque",
    ones,
    "near_black",
    black,
)
print("images:")
for im in bpy.data.images:
    print(" ", im.name, tuple(im.size), "ch", im.channels)
body = bpy.data.objects["Body"]
print("body verts", len(body.data.vertices), "faces", len(body.data.polygons))
for mat in body.data.materials:
    print("mat", mat.name, "blend", getattr(mat, "blend_method", None))
