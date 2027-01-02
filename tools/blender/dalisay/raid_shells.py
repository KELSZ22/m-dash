"""Export the live Raid facades with Dalisay UVs and the existing lot dimensions."""
import json
import sys
from pathlib import Path

import bpy

if not bpy.app.background:
    raise RuntimeError("Build in a separate Blender background session")
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from studio import Mesh, dest, root, source, kit
from mathutils import Vector
from facades import awning, balcony, door, hut, rail, roof, sheet, shop, window
from rooftops import cistern, condenser, laundry, pipe, plant, vent

# Keys identify dimensions and service schedules in CityPlan. Each address
# has its own finish, roof composition and preferred side for the taller wing.
addresses = {
    'Terminal': ('jade', 'market', -1),
    'Azotea': ('coral', 'gallery', 1),
    'Rosal': ('ochre', 'gallery', -1),
    'RosalUpper': ('jade', 'gallery', 1),
    'Mercado': ('plaster', 'market', 1),
    'Luntian': ('jade', 'gallery', -1),
    'Habihan': ('cement', 'works', 1),
    'HabihanUpper': ('marine', 'works', -1),
    'Silangan': ('coral', 'court', 1),
    'SilanganUpper': ('plaster', 'court', -1),
    'Dama': ('ochre', 'gallery', -1),
    'Sampaloc': ('coral', 'court', 1),
    'Parian': ('jade', 'market', -1),
    'Talyer': ('stone', 'works', 1),
    'Bodega': ('marine', 'works', -1),
    'Tala': ('cement', 'court', 1),
    'Bituin': ('ochre', 'gallery', -1),
}
library = bpy.data.collections.new("Raid")
bpy.context.scene.collection.children.link(library)


def inset(m, lit):
    # The lower windows are only seen from above. Keep a projecting sill
    # but use three outward-facing quads for the recess and glass.
    def pane(x,y,w,h,color):
        m.add([(x-w/2,y,1.54-h/2),(x+w/2,y,1.54-h/2),
               (x+w/2,y,1.54+h/2),(x-w/2,y,1.54+h/2)],[(0,1,2,3)],color)
    pane(0,-.045,1.96,1.51,'ink')
    pane(-.46,-.057,.86,1.32,'glass')
    pane(.46,-.057,.86,1.32,'glow' if lit else 'dusk')
    m.box(0,-.13,.78,2.08,.27,.11,'cement')


def facade(m, w, h, color, style, side, near=False):
    levels = round(h/3.18)
    step = h/levels
    bays = max(3, int(w/2.9))
    b = m.box
    for i in range(bays+1):
        x = (i/bays-.5)*(w-.32)
        b(x,-.08,h/2,.21,.22,h-.1,'cement')
    for j in range(levels):
        with m.at(z=j*step):
            b(0,-.09,step-.23,w-.16,.26,.21,'plaster')
            if near and j==0 and style=='market':
                shop(m)
                with m.at(x=3.84):
                    door(m)
                with m.at(x=-3.84):
                    window(m,1.26,0)
                continue
            for i in range(bays):
                x = ((i+.5)/bays-.5)*(w-.32)
                with m.at(x):
                    if not near or j<levels-2:
                        if j==0 and i==bays//2:
                            b(0,-.055,1.13,1.2,.14,2.26,'teak')
                        else:
                            inset(m,(i+j)%5==2)
                        continue
                    if j==0 and i==bays//2:
                        door(m,'teak')
                    elif style=='works':
                        window(m,1.96,0)
                    elif j>0 and i==(0 if side<0 else bays-1):
                        b(0,-.15,step/2,w/bays-.34,.32,step-.1,color)
                        with m.at(y=-.31):
                            window(m,1.59,1)
                    else:
                        window(m,1.69,(i+j)%3)
                    if style in ('gallery','court') and j and i==bays//2:
                        balcony(m,w/bays-.12,'rail')
                    if j==levels-1 and (i%2==0 or style=='works'):
                        with m.at(z=step-.35):
                            awning(m,w/bays-.05,'tin' if i%3 else 'rust',.85)
    m.tube(side*(w/2-.34),-.26,0,.073,h-.1,'steel',8)


def upper_wing(m, side, width, length, color, stories):
    # Project the gallery out over the side wall. Keep the open deck continuous.
    b = m.box
    height = 2.86*stories
    b(0,0,height/2,width,length,height,color)
    with m.at(0,-length/2):
        for j in range(stories):
            with m.at(z=2.86*j):
                window(m,min(width-.34,1.79),j)
    with m.at(-side*width/2,0,0,-side*90):
        for j in range(stories):
            for i in [-1,1]:
                with m.at(i*length*.24,0,2.86*j):
                    if j==0 and i<0:
                        door(m,'marine')
                    else:
                        window(m,1.53,i+j)
    b(0,0,height,width+.23,length+.19,.18,'plaster')
    if stories==1 and width>2.08:
        with m.at(z=height+.09):
            cistern(m)
    else:
        with m.at(z=height+.38):
            sheet(m,width+.4,length+.39,'rust',4)


def roof_line(m, w, d, h, style, side):
    # Interrupted coping on the outside walls only. Leave both ends open.
    for s in [-1,1]:
        with m.at(s*(w/2-.16),0,h,90*s):
            for y,span in [(-.35,.26),(.22,.43)]:
                m.box(d*y,0,.16,d*span,.24,.32,'cement')
                m.box(d*y,0,.34,d*span+.06,.29,.07,'plaster')
            with m.at(d*(-.35 if s==side else .22),0,.37):
                rail(m,min(3.4,d*.24),'brass')
    # Setbacks keep the existing lateral movement envelope clear.
    room = w/2-4.08
    x = side*(w/2-room/2)
    if w>=11.3 and style!='works':
        span = w/2-4.08
        length = min(7.1,d*.35)
        with m.at(side*(4.63+span/2),d*.16,h):
            upper_wing(m,side,span,length,'ochre' if style=='court' else 'cement',
                       2 if style=='gallery' and w>13 else 1)
    else:
        with m.at(x,d*.19,h):
            if room>=3.35:
                hut(m,'jade')
            elif room>=1.95:
                cistern(m,True)
            else:
                vent(m)
    if w>13:
        with m.at(-x,d*.09,h,180):
            cistern(m)
    with m.at(-x,-d*.23,h,90*side):
        if style=='works':
            pipe(m)
        elif style=='gallery':
            laundry(m)
        else:
            condenser(m)
    for s,t in [(side,-.29),(-side,.32)]:
        with m.at(s*(w/2-.86),d*t,h):
            plant(m)
    if w>=14:
        with m.at(-side*(w/2-1.22),d*.35,h,side*90):
            vent(m)
        with m.at(side*5.04,-d*.21,h,90):
            pipe(m)
    if d>40:
        with m.at(-5.54,23,h):
            upper_wing(m,-1,1.95,6.5,'coral',1)
        with m.at(4.95,-6,h,90):
            laundry(m)
        with m.at(-5.18,18.1,h):
            cistern(m)
        with m.at(-4.83,15.62,h):
            plant(m)
        with m.at(5.19,22,h,90):
            pipe(m)


def building(key, dimensions):
    w,d,h = dimensions[:3]
    color,style,side = addresses[key]
    m = Mesh()
    b = m.box
    # Split long party walls into independently colored street addresses.
    sections = max(2,round(d/9))
    for i in range(sections):
        finish = [color,'plaster','cement','coral'][i%4]
        with m.at(y=d*((i+.5)/sections-.5)):
            b(0,0,(h-.12)/2,w,d/sections,h-.12,finish)
            for s in [-1,1]:
                with m.at(s*w/2,0,0,s*90):
                    facade(m,d/sections,h,finish,'court' if i%2 else 'works',s)
    for angle in (0,180):
        with m.at(turn=angle),m.at(y=-d/2):
            facade(m,w,h,color,style,side,angle==0)
    b(0,0,h-.2,w+.11,d+.1,.21,'stone')
    nx,ny = round(w/2.2),round(d/2.2)
    for i in range(nx):
        for j in range(ny):
            b(w*((i+.5)/nx-.5),d*((j+.5)/ny-.5),h-.057,w/nx,d/ny,.114,'slab')
    roof_line(m,w,d,h,style,side)
    m.finish('Raid'+key,library)


def tenement(key, color, h):
    m = Mesh()
    m.box(0,0,(h-.08)/2,8.6,9,h-.08,color)
    for i in range(4):
        w,d = (8.6,9) if i%2==0 else (9,8.6)
        with m.at(turn=i*90),m.at(y=-d/2):
            facade(m,w,h,color,'gallery',1,i==0)
    roof(m,8.6,9,h,color)
    with m.at(-2.34,2.35,h):
        hut(m,'plaster')
    with m.at(2.53,-2.73,h):
        cistern(m,color=='jade')
    with m.at(-1.62,-2.42,h):
        laundry(m)
    m.finish(key,library)


def services():
    # Compact paired storefront under a crossing, inside the low-detail band.
    m = Mesh()
    m.box(0,0,2.65,9.4,4,5.3,'coral')
    for angle in (0,180):
        with m.at(turn=angle),m.at(y=-2):
            for x in [-3.3,0,3.3]:
                with m.at(x,0,2.62):
                    inset(m,x==0)
                with m.at(x,0,0):
                    if x==0:
                        door(m,'marine')
                    else:
                        window(m,1.93,1)
    with m.at(z=5.49):
        sheet(m,9.66,4.57,'rust',4)
    m.finish('Kanto',library)

    # The three existing hazard shapes remain authoritative.
    m = Mesh()
    m.box(0,0,1.43,2.05,.92,2.86,'jade')
    with m.at(0,-.39):
        door(m,'teak')
    with m.at(z=2.91):
        sheet(m,2.1,1.13,'rust',5)
    m.finish('Stairwell',library)
    m = Mesh()
    for x in [-.745,.745]:
        with m.at(x):
            condenser(m)
    m.points = [Vector((v.x*.70,v.y*.91,v.z*.735)) for v in m.points]
    m.finish('Condenser',library)
    m = Mesh()
    for i in range(11):
        m.box(0,0,1.15+i*.19,2.04,.85,.18,'marine')
    m.box(0,0,1.115,2.09,.98,.13,'brass')
    # Cantilever from the outside parapet. CityLot mirrors the full
    # assembly for a left-hand service without obstructing the next bay.
    m.box(1.39,0,1.59,.22,.81,3.18,'steel')
    m.box(1.39,0,.21,.38,.98,.42,'cement')
    m.box(.19,0,3.06,2.62,.95,.16,'rail')
    for i in range(5):
        m.box(-.84+i*.42,-.496,1.115,.18,.027,.13,'ink')
    with m.at(.21,0,3.14):
        sheet(m,2.53,1.13,'rust',6)
    m.finish('Shutter',library)


sizes = {}
for file in ('ilaya/ilaya','vertical/avenues'):
    sizes.update(json.loads((root/'assets/models'/f'{file}.json').read_text())['buildings'])
for name in addresses:
    building(name,sizes[name])
services()
tenement('Gallery','jade',18.6)
tenement('Courtyard','coral',24.8)
bpy.ops.object.select_all(action='DESELECT')
for i,ob in enumerate(library.objects):
    ob.location = ((i%5)*24,(i//5)*48,0)
    ob.select_set(True)
# The live mesh bank binds the approved GLB material once, avoiding duplicate atlases.
bpy.ops.export_scene.gltf(filepath=str(dest/'raid_shells.glb'),export_format='GLB',
    use_selection=True,export_materials='NONE',export_texcoords=True,export_normals=True,
    export_animations=False,export_cameras=False,export_lights=False)
kit.hide_viewport = kit.hide_render = True
bpy.ops.wm.save_as_mainfile(filepath=str(source.with_name('raid_shells.blend')),compress=True)
