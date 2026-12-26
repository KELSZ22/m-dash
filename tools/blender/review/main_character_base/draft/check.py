import bpy
from mathutils.bvhtree import BVHTree
obj=bpy.data.objects['Base | A-pose']
for level in [False,True]:
    obj.modifiers[1].show_viewport=level
    bpy.context.view_layer.update()
    m=obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
    coords=[v.co.copy() for v in m.vertices]
    faces=[list(p.vertices) for p in m.polygons]
    tree=BVHTree.FromPolygons(coords,faces)
    overlap=[(a,b) for a,b in tree.overlap(tree) if a<b and not set(faces[a]).intersection(faces[b])]
    print(level,len(overlap))
    print([(a,b,tuple(round(v,3) for v in m.polygons[a].center)) for a,b in overlap if m.polygons[a].center.x>0][:20])
print([(o.name,o.type) for o in bpy.context.scene.objects])
for o in bpy.data.collections['REFERENCES'].objects: print(o.name, o.data.size[:],o.data.pixels[:4],o.empty_image_depth)
