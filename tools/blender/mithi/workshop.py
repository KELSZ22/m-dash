"""Batched Blender mesh drafting in metres. Local street fronts face -Y."""
from contextlib import contextmanager
from pathlib import Path
from math import sin, cos, atan2, radians, degrees, hypot, pi, tau
import sys
import bpy
import numpy as np
from mathutils import Matrix, Vector

if not bpy.app.background:
    raise RuntimeError('Run as a separate Blender background job')
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.context.preferences.filepaths.save_version=0
scene=bpy.context.scene
scene.name='Mithi | Araw'
scene.unit_settings.system='METRIC'
root=Path(__file__).resolve().parents[3]
output=root/'docs/tondo/mithi'
source=root/'tools/blender/sources/mithi.blend'

def group(name,parent=None):
    c=bpy.data.collections.new(name)
    (parent or scene.collection).children.link(c)
    return c

city=group('M_DASH_TONDO')
groups=[city]+[group(f'{i:02}_{name}',city) for i,name in enumerate(
    'Residential_Houses Apartment_Buildings Commercial_Buildings Roof_Modules Architectural_Components Rooftop_Props Street_Props Vegetation Background_Architecture Lighting Cameras Materials'.split(),1)]
libraries={i:group('Designs • '+groups[i].name[3:],groups[i]) for i in (1,2,3)}
street_kit=group('Street library',groups[7])
exclude=[*libraries.values(),*groups[4:7],street_kit,groups[8],groups[12]]

def pose(x=0,y=0,z=0,turn=0,pitch=0,roll=0):
    return (Matrix.Translation((x,y,z)) @ Matrix.Rotation(radians(turn),4,'Z')
            @ Matrix.Rotation(radians(pitch),4,'X') @ Matrix.Rotation(radians(roll),4,'Y'))

def put(parent,part,x=0,y=0,z=0,turn=0,scale=1,pitch=0):
    if isinstance(parent,int): parent=groups[parent]
    if isinstance(part,str): part=bpy.data.meshes[part]
    inst=isinstance(part,bpy.types.Collection)
    obj=bpy.data.objects.new(part.name,None if inst else part)
    if inst:
        obj.instance_type='COLLECTION'
        obj.instance_collection=part
        obj.empty_display_size=.25
    parent.objects.link(obj)
    obj.matrix_world=pose(x,y,z,turn,pitch)
    obj.scale=(scale,)*3 if isinstance(scale,(int,float)) else scale
    return obj

def linear(s):
    return tuple(((int(s[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4))

# Seamless packed maps. RGB channels store albedo multiplier, roughness and relief.
def packed(name,a):
    h,w=a.shape[:2]
    im=bpy.data.images.new('Mithi • '+name,width=w,height=h)
    im.colorspace_settings.name='Non-Color'
    im.pixels.foreach_set(np.dstack((a,np.ones((h,w)))).clip(0,1).astype('f').ravel())
    im.pack()
    return im

def surfaces():
    rng=np.random.default_rng(91)
    n=512
    y,x=np.mgrid[0:n,0:n]/n
    def field(u,v):
        a=rng.normal(size=(v,u))
        s,t=x*u,y*v
        i,j=s.astype(int),t.astype(int)
        s,t=s-i,t-j
        return ((1-t)*(a[j,i]*(1-s)+a[j,(i+1)%u]*s)+
                t*(a[(j+1)%v,i]*(1-s)+a[(j+1)%v,(i+1)%u]*s))
    coarse=field(5,5)
    mid=field(35,29)
    grain=field(n,n)
    plaster=.088*coarse+.072*mid+.056*field(145,173)+.089*grain+.062*field(97,6)-.13*(mid+grain*.32>1.5)
    zinc=.071*coarse+.11*field(105,7)+.073*field(220,45)+.064*grain-.19*(mid+grain*.34>1.55)
    wood=.094*field(156,4)+.047*field(29,3)+.03*grain
    tile=.03*mid-.32*((x*12%1<.045)|(y*12%1<.045))
    road=.07*coarse+.055*mid+.135*grain-.24*(grain>1.4)
    for name,a,rough,bump in [('Limewash',plaster,.78,.78),('Galvanized',zinc,.46,.4),
                             ('Timber',wood,.6,.64),('Ceramic',tile,.38,.95),('Paving',road,.84,1.2)]:
        dx,dy=[(np.roll(a,1,i)-np.roll(a,-1,i))*bump for i in (1,0)]
        normal=np.dstack((dx,dy,np.ones_like(a)))
        normal/=np.linalg.norm(normal,axis=2)[:,:,None]
        yield name,(packed(name+' color • finish',np.stack([.77+.61*a,rough-.5*a,.5+a],2)),
                    packed(name+' normal',.5+.5*normal))

maps=dict(surfaces())
materials={}
def paint(kind,swatches,rough=.58,metal=0):
    for entry in swatches.split():
        name,h=entry.split('=')
        rgb=linear(h)
        mat=materials[name]=bpy.data.materials.new(kind+' | '+name)
        mat.diffuse_color=(*rgb,1)
        mat.asset_mark()
        tree=mat.node_tree
        bs=tree.nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value=(*rgb,1)
        bs.inputs['Roughness'].default_value=rough
        bs.inputs['Metallic'].default_value=metal
        if kind not in maps: continue
        def node(key,x,y):
            a=tree.nodes.new('ShaderNode'+key)
            a.location=(x,y)
            return a
        link=tree.links.new
        tex=node('TexImage',-1000,350)
        tex.image=maps[kind][0]
        separate=node('SeparateColor',-650,350)
        link(tex.outputs[0],separate.inputs[0])
        mult=node('VectorMath',-370,350)
        mult.operation='SCALE'
        mult.inputs[0].default_value=tuple(f*1.27 for f in rgb)
        link(separate.outputs[0],mult.inputs['Scale'])
        link(mult.outputs[0],bs.inputs['Base Color'])
        link(separate.outputs[1],bs.inputs['Roughness'])
        normal=node('TexImage',-900,-140)
        normal.image=maps[kind][1]
        convert=node('NormalMap',-400,-150)
        link(normal.outputs[0],convert.inputs['Color'])
        link(convert.outputs[0],bs.inputs['Normal'])

paint('Limewash','chalk=fff1cf bone=e5d5bc render=baa999 cement=978d83 stone=776c66 shadow=544b4b ochre=f4af4b butter=ffdc8b guava=ce6956 blossom=e79c85 mint=91cfb0 lagoon=428e91 indigo=486186 powder=96bacc moss=97aa74 shell=f4c69f')
paint('Galvanized','tin=b7bdc2 grey=85909a smoke=646e79 red=bd4b38 clay=9e4032 blue=306fa7 sea=418c81 fern=40775d',.4,.45)
paint('Paving','asphalt=615d63 path=ab9b89 grit=827674')
paint('Timber','narra=9c5733 cane=d19355 bark=6d483b coffee=583732')
paint('Ceramic','pool=26928e tile=e5ddc4 brick=b85a42')
paint('Enamel','iron=343442 dark=20212a teal=116260 marine=174360 white=f9efdc scarlet=c73124 gold=ffb518 cobalt=1865ba sky=59bbc8 rose=e54562 silver=b4b9b7',.35,.24)
paint('Steel','chrome=dae0e0 steel=77848c',.24,.75)
paint('Glass','night=162432 glass=254259 pane=416075 glow=ffb052',.17,.32)
paint('Canvas','ink=191822 linen=fff4d5 peach=ff8348 yellow=ffcc36 pink=fb4969 violet=704e98 azure=218ad4 aqua=34c0ab')
paint('Botanical','deep=174840 palm=217249 leaf=4a932f lime=93bc34 tip=c6da50 petal=ed2365 bloom=ff7195')
paint('Horizon','haze=98afc1 mist=c2c9cc dusk=76839b')
bold=bpy.data.fonts.load('/usr/share/fonts/truetype/dejavu/DejaVuSansCondensed-Bold.ttf')
italic=bpy.data.fonts.load('/usr/share/fonts/truetype/liberation/LiberationSerif-BoldItalic.ttf')
for font in (bold,italic): font.pack()
class Mesh:
    def __init__(self):
        self.v,self.f,self.c=[],[],[]
        self.frame=Matrix.Identity(4)
    @contextmanager
    def at(self,*args,**kwargs):
        old=self.frame
        self.frame=old @ pose(*args,**kwargs)
        try: yield
        finally: self.frame=old
    def add(self,verts,faces,color):
        i=len(self.v)
        self.v.extend(self.frame @ Vector(v) for v in verts)
        for face in faces:
            self.f.append(tuple(i+j for j in face))
            self.c.append(color)
    def prism(self,poly,z1,z2,c):
        n=len(poly)
        self.add([(x,y,z) for z in (z1,z2) for x,y in poly],
                 [tuple(reversed(range(n))),tuple(range(n,2*n))]+
                 [(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)],c)
    def box(self,x,y,z,w,d,h,c,r=0):
        assert min(w,d,h)>0,(w,d,h)
        a,b=w/2,d/2
        if r:
            r=min(r,a*.99,b*.99)
            poly=[(x+sx*(a-r)+r*cos(i*pi/6),y+sy*(b-r)+r*sin(i*pi/6))
                  for j,(sx,sy) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]) for i in range(3*j,3*j+4)]
        else: poly=[(x-a,y-b),(x+a,y-b),(x+a,y+b),(x-a,y+b)]
        self.prism(poly,z-h/2,z+h/2,c)
    def lathe(self,x,y,profile,c,n=14,caps=True):
        v=[(x+r*cos(i*tau/n),y+r*sin(i*tau/n),z) for z,r in profile for i in range(n)]
        f=[(i+j,(i+1)%n+j,(i+1)%n+j+n,i+j+n) for j in range(0,len(v)-n,n) for i in range(n)]
        if caps: f.extend([tuple(reversed(range(n))),tuple(range(len(v)-n,len(v)))])
        self.add(v,f,c)
    def rod(self,a,b,r,c,n=7):
        old=self.frame
        v=Vector(b)-Vector(a)
        self.frame=old @ Matrix.Translation(a) @ v.to_track_quat('Z','Y').to_matrix().to_4x4()
        self.lathe(0,0,[(0,r),(v.length,r)],c,n)
        self.frame=old
    def line(self,pts,r,c,n=6):
        for a,b in zip(pts,pts[1:]): self.rod(a,b,r,c,n)
    def text(self,word,x,y,z,w,h,c,script=False):
        ft=bpy.data.curves.new(word,'FONT')
        ft.body=word
        ft.font=italic if script else bold
        ft.align_x=ft.align_y='CENTER'
        ft.resolution_u=4
        ft.extrude=.006
        obj=bpy.data.objects.new(word,ft)
        city.objects.link(obj)
        tmp=obj.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        s,t=w/obj.dimensions.x,h/obj.dimensions.y
        self.add([(x+v.co.x*s,y-v.co.z*.7,z+v.co.y*t) for v in tmp.vertices],
                 [p.vertices[:] for p in tmp.polygons],c)
        bpy.data.objects.remove(obj,do_unlink=True)
        bpy.data.curves.remove(ft)
    def finish(self,key,group=None):
        data=bpy.data.meshes.new(key)
        data.from_pydata(self.v,[],self.f)
        data.update()
        slots=list(dict.fromkeys(self.c))
        for name in slots: data.materials.append(materials[name])
        ids={c:i for i,c in enumerate(slots)}
        data.polygons.foreach_set('material_index',np.array([ids[c] for c in self.c],'i'))
        # Face projections share a physical 3 m repeat and wrap across adjacent strips.
        verts=np.array(self.v,'f')
        loops=np.empty(len(data.loops),'i')
        data.loops.foreach_get('vertex_index',loops)
        normals=np.empty((len(self.f),3),'f')
        data.polygons.foreach_get('normal',normals.ravel())
        n=np.repeat(normals,[len(f) for f in self.f],axis=0)
        axes=np.abs(n).argmax(1)
        p=verts[loops]
        u=np.where(axes==0,p[:,1],p[:,0])*np.where(np.where(axes==0,n[:,0],np.where(axes==1,-n[:,1],n[:,2]))<0,-1,1)
        v=np.where(axes==2,p[:,1],p[:,2])
        uv=data.uv_layers.new(name='Repeat • 3 m')
        uv.data.foreach_set('uv',(np.column_stack([u,v])/3).astype('f').ravel())
        if group:
            put(street_kit if group==7 else group,data)
            if isinstance(group,int) and 4<=group<=8: data.asset_mark()
        return data
