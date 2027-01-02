"""Metre-scale mesh tools for the Dalisay art study. Facades face -Y."""
import sys
from pathlib import Path
from contextlib import contextmanager
from math import cos, sin, tau, radians
import bpy
import numpy as np
from mathutils import Matrix, Vector

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import tondo_parts as base

root = Path.cwd()
dest = root/'assets/models/dalisay'
preview = root/'docs/tondo/dalisay'
source = base.SOURCE/'dalisay.blend'
kit, block, proxies = base.kit, base.block, base.solids
pose = base.pose
block.name = 'Dalisay'
for obj in list(kit.objects):
    if obj.name not in ['Jeepney','Tricycle','Lamp','Wires']:
        bpy.data.objects.remove(obj, do_unlink=True)

# sRGB swatches. The last two channels of the second atlas carry
# roughness and metalness, so the kit stays on a single glTF surface.
inks = dict(
    plaster='e0cdb1', cement='aa9d8f', slab='b6a394', stone='857b73',
    chalk='f8e4c2', coral='be5d47', ochre='dfa449', jade='548681',
    white='f1e8d6', blue='1364bd', cobalt='113b84', sky='8fbbcd',
    rust='954234', tin='a5afbd', red='bb4830', zinc='798da1',
    brass='ffb123', steel='454554', ink='212332', rail='443737',
    glass='34465a', glow='ffbd61', timber='946046', teak='cc8955',
    leaf='519232', tip='a3c842', palm='287049', bark='684334',
    tile='d98655', road='524e58', linen='f4ddd6', rose='dc4861',
    marine='285362', indigo='374a82', mango='ffbb45', mint='8cb392',
    frame='454554', wine='822f39', shade='655c5b', clay='af5841',
    fern='386338', lime='72aa38', petal='fc6972', butter='ffe186',
    chrome='cad6df', smoke='716e73', dusk='506b82', patina='578e91')
base.tiles = list(inks)


def atlas():
    n = 256
    rng = np.random.default_rng(34)
    y, x = np.mgrid[0:n,0:n] / (n-1)
    edge = np.minimum.reduce([x,y,1-x,1-y])
    rgb = np.ones((6*n,8*n,4), dtype='f')
    orm = np.ones_like(rgb)
    def noise(w,h):
        a = rng.normal(size=(h+1,w+1))
        i,j = (x*w).astype(int).clip(max=w-1),(y*h).astype(int).clip(max=h-1)
        s,t = x*w-i,y*h-j
        return (1-t)*((1-s)*a[j,i]+s*a[j,i+1])+t*((1-s)*a[j+1,i]+s*a[j+1,i+1])
    for k,(name,color) in enumerate(inks.items()):
        tint = np.array(list(bytes.fromhex(color)))/255
        coarse = noise(7,7)
        mid = noise(30,30)
        fine = rng.normal(size=x.shape)
        variation = .025*coarse + .025*mid + .02*fine
        metal,rough = 0.,.72
        if k < 8 or name in ('road','shade','clay'):
            rain = noise(84,5)
            variation += .052*coarse + .038*noise(80,80) + .03*fine + .042*rain
            variation -= .16*np.exp(-edge*15)+.095*(mid+rain*.45 < -1)
            if name == 'slab':
                variation = .70*variation + .025*mid - .3*(edge<.022) + .13*((edge>.022)&(edge<.033))
                rough = .58
        elif name in ('tin','red','zinc','rust','patina'):
            stain = noise(73,5)
            variation += .075*stain + .04*noise(118,21) - .16*(coarse+mid>1.4)
            variation -= .22*np.exp(-edge*18)
            metal,rough = .48,.42
        elif name in ('steel','rail','chrome','brass','blue','cobalt','white'):
            metal,rough = .32,.35
        elif name in ('timber','teak','bark'):
            variation += .11*noise(118,6)
        elif name in ('glass','dusk','glow','sky'):
            variation += .44*y-.25 + .14*(np.mod(x-.8*y,1)<.16)
            metal,rough = .24,.19
        elif name == 'tile':
            variation -= .28*((np.minimum(x%0.25,y%0.25))<.01)
            rough = .31
        sl = np.s_[k//8*n:(k//8+1)*n,k%8*n:(k%8+1)*n]
        rgb[sl][:,:,:3] = tint*(1+variation[:,:,None])
        orm[sl][:,:,1] = rough-.24*variation
        orm[sl][:,:,2] = metal
    mat = bpy.data.materials.new('Dalisay | plaster, zinc & sun')
    mat.use_nodes = True
    tree = mat.node_tree
    bsdf = tree.nodes.get('Principled BSDF')
    for name,data in [('Pigment',rgb),('Finish',orm)]:
        pic = bpy.data.images.new(name,width=8*n,height=6*n)
        pic.colorspace_settings.name = 'Non-Color'
        pic.pixels.foreach_set(data.clip(0,1).ravel())
        pic.pack()
        tex = tree.nodes.new('ShaderNodeTexImage')
        tex.image = pic
        if name == 'Pigment':
            pic.colorspace_settings.name = 'sRGB'
            tex.location = (-580,400)
            tree.links.new(tex.outputs[0],bsdf.inputs['Base Color'])
        else:
            tex.location = (-790,-20)
            sep = tree.nodes.new('ShaderNodeSeparateColor')
            sep.location = (-410,-20)
            tree.links.new(tex.outputs[0],sep.inputs[0])
            for channel,key in [(1,'Roughness'),(2,'Metallic')]:
                tree.links.new(sep.outputs[channel],bsdf.inputs[key])
    return mat


finish = atlas()


class Mesh(base.Part):
    @contextmanager
    def at(self,x=0,y=0,z=0,turn=0,pitch=0):
        parent = self.space
        self.space = parent @ pose(x,y,z,turn) @ Matrix.Rotation(radians(pitch),4,'X')
        try:
            yield
        finally:
            self.space = parent

    def rod(self,a,b,r,c,n=6):
        line = Vector(b)-Vector(a)
        parent = self.space
        self.space = parent @ Matrix.Translation(a) @ line.to_track_quat('Z','Y').to_matrix().to_4x4()
        self.tube(0,0,0,r,line.length,c,n)
        self.space = parent

    def turn(self,profile,c,n=16):
        """Lathe a radial section from bottom to top, with end caps."""
        pts = [(r*cos(i*tau/n),r*sin(i*tau/n),z) for r,z in profile for i in range(n)]
        faces = [tuple(reversed(range(n))),tuple(range(len(pts)-n,len(pts)))]
        for j in range(0,len(pts)-n,n):
            for i in range(n):
                k = (i+1)%n
                faces.append((j+i,j+k,j+k+n,j+i+n))
        self.add(pts,faces,c)

    def finish(self,key,collection=kit):
        data = bpy.data.meshes.new(key)
        data.from_pydata(self.points,[],self.faces)
        assert not data.validate(verbose=True),key
        data.update()
        data.materials.append(finish)
        layer = data.uv_layers.new(name='Atlas')
        for face,tile in zip(data.polygons,self.inks):
            assert face.area > 1e-11,(key,face.index)
            normal = face.normal
            vertical = Vector((0,0,1)) if abs(normal.z)<.9 else Vector((0,1,0))
            across = vertical.cross(normal).normalized()
            up = normal.cross(across)
            coords = [(self.points[i].dot(across),self.points[i].dot(up)) for i in face.vertices]
            u,v = zip(*coords)
            left,bottom = min(u),min(v)
            width,height = max(u)-left,max(v)-bottom
            for idx,(s,t) in zip(face.loop_indices,coords):
                layer.data[idx].uv = ((tile%8+.016+.968*(s-left)/width)/8,
                                      (tile//8+.016+.968*(t-bottom)/height)/6)
        ob = bpy.data.objects.new(key,data)
        collection.objects.link(ob)
        return ob
