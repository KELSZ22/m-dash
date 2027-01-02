"""One fixed residential study. Run from the project root with Blender -b -P.
Coordinates are across, forward, up. The GLB reuses the Dalisay atlas in Godot.
"""
import json
import math
import sys
from pathlib import Path
import bpy
from mathutils import Vector

if not bpy.app.background:
    raise RuntimeError("Use a separate Blender background session")
sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from studio import Mesh, root, source, kit
from facades import window, awning, balcony, door, rail, sheet, shop, hut
from rooftops import condenser, laundry, plant, dish, cistern

out = root / 'assets/models/sampayan'
library = bpy.data.collections.new("Sampayan")
bpy.context.scene.collection.children.link(library)
plan = dict(buildings={}, placements=[], props=[], homes={})
swatches = ['jade','coral','ochre','marine','mint','clay','indigo','patina','plaster']
metals = ['rust','tin','red','zinc','patina']


def place(key,x,y,h=0,turn=0,group='life',prop=False):
    plan['props' if prop else 'placements'].append([key,round(x,3),round(y,3),h,turn,group])


def zinc(m,w,d,h,style,tint):
    # Gables, asymmetric ridges and single pitches. Close both end walls
    # all the way to the folds. Alternate repaired panels and rolled seams.
    peak = [0,.19,-.18,.5][style%4]*d
    rise = d * [.18,.14,.22,.13,.26][style%5]
    outline = [(-d/2,0),(d/2,0),(peak,rise)]
    with m.at(0,0,h-.04,90,90):
        m.extrude(outline,-w/2,w/2,tint)
    for s in [-1,1]:
        run = d/2-s*peak
        if run < .01:
            continue
        pitch = math.degrees(math.atan2(rise,run))
        with m.at(0,peak,h+rise,0 if s<0 else 180):
            with m.at(pitch=pitch):
                length = math.hypot(run,rise)+.29
                n = round(w/.84)
                span = (w+.45)/n
                m.box(0,-length/2,-.055,w+.48,length,.09,'rail')
                for i in range(n):
                    x = (i-(n-1)/2)*span
                    c = metals[style%5] if (i+style+s)%5 else ('tin' if style%5!=1 else 'rust')
                    m.box(x,-length/2,0,span,length,.023,c)
                    # Thin trapezoidal corrugations give the sheet a lit and a shaded side.
                    for j in range(5):
                        u = x+span*(j-2)/5
                        m.add([(u+a,y,z) for y in [-length,0] for a,z in
                               [(-.042,.01),(-.013,.043),(.013,.043),(.042,.01)]],
                              [(k,k+1,k+5,k+4) for k in range(3)],c)
                m.box(0,-length,-.027,w+.53,.08,.13,'zinc')
    m.box(0,peak,h+rise+.047,w+.54,.21,.12,'tin')


def pane(m,w,lit):
    # Inset panes on the party walls and back, with real projecting sills.
    b = m.box
    b(0,-.035,1.58,w+.16,.09,1.45,'rail')
    for s in [-1,1]:
        b(s*w*.25,-.09,1.58,w*.5-.045,.03,1.31,'glow' if lit and s==1 else 'glass')
    b(0,-.15,.86,w+.24,.31,.09,'plaster')


def home(i,w,d,floors,kind,paint):
    m = Mesh()
    b = m.box
    level = 3.08
    h = level*floors
    metal = metals[(i+2)%5]
    for floor in range(floors):
        z = floor*level
        tint = 'cement' if floor==0 and floors>1 and i%3==1 else paint
        b(0,0,z+level*.5,w,d,level,tint)
        b(0,0,z+.15,w+.08,d+.08,.3,'stone')
        b(0,0,z+level-.13,w+.16,d+.16,.18,'plaster')
        for side in range(4):
            span,depth = (d,w) if side%2 else (w,d)
            with m.at(z=z,turn=side*90),m.at(y=-depth/2):
                if side:
                    for s in [-1,1]:
                        with m.at(x=s*span*.24):
                            pane(m,1.43,(i+floor+side+s)%6==0)
                    if side==2:
                        with m.at(0,0,2.54):
                            awning(m,span-.33,metal,.54)
                    continue
                if kind=='store' and not floor:
                    shop(m)
                    continue
                for s in [-1,1]:
                    b(s*(w/2-.1),-.05,1.5,.16,.17,3,'cement')
                if floor and i%4==2:
                    for j in range(round(w/.21)):
                        b((j+.5)*.21-w/2,-.046,1.56,.054,.084,2.65,'tin')
                hand = 1 if i%2 else -1
                with m.at(-hand*w*.247):
                    if not floor or (floor==1 and i%3):
                        door(m,'teak' if i%2 else 'marine')
                    else:
                        window(m,w*.32,i%3)
                with m.at(hand*w*.213):
                    window(m,w*.37,(i+floor)%3)
                if floor in [1,3] and i%3:
                    balcony(m,w-.24,'brass' if i%4==1 else 'rail')
                    if i%2:
                        with m.at(y=-.96):
                            laundry(m)
                    else:
                        with m.at(w*.32,-.73):
                            plant(m)
                if floor==0 or i%2:
                    with m.at(0,0,2.78):
                        awning(m,w-.14,metal,1.36 if floor else .91)
        m.tube(w*.5-.23,-d*.5-.18,z,.06,level,'steel',7)
    # Projecting front porch, lean-to and upper tank court are independent silhouettes.
    if kind=="porch":
        with m.at(hand*w*.21,-d*.5-.74):
            b(0,0,1.38,w*.52,1.5,2.76,swatches[(i+1)%9])
            with m.at(0,-.75):
                window(m,w*.32,1)
            with m.at(z=2.92):
                sheet(m,w*.56,1.96,metal,8)
    if kind=='court':
        b(0,0,h,w+.21,d+.2,.22,'cement')
        with m.at(-.9,.6,h+.11):
            cistern(m,i%2==0)
        with m.at(0,-d/2,h+.11):
            rail(m,w,'rail')
        with m.at(1.45,-.92,h+.11):
            dish(m)
    else:
        with m.at(turn=90 if kind=='cross' else 0):
            zinc(m,d if kind=='cross' else w,w if kind=='cross' else d,h,i,paint)
    key = 'Bahay%02d'%i
    m.finish(key,library)
    plan['homes'][key] = [w,d,floors,kind,paint]


def terrace(name,x,start,end,h):
    # Several attached homes share one uninterrupted collision surface.
    m = Mesh()
    w,d = 8.4,end-start
    plan['buildings'][name] = [w,d,h]
    place(name,x,(start+end)/2,group='main')
    b = m.box
    b(0,0,(h-.17)/2,w,d,h-.17,'stone')
    rows = round(d/2.17)
    for j in range(rows):
        count = [3,4,3,5,4][(j//4)%5]
        for i in range(count):
            color = ['slab','slab','cement','slab','slab','slab','slab','slab'][(j*13+i*7)%8]
            if j%13==0:
                color = 'stone'
            b(((i+.5)/count-.5)*w,((j+.5)/rows-.5)*d,h-.09,w/count,d/rows,.18,color)
        if j%5==1:
            b((-1 if j%2 else 1)*3.42,((j+.5)/rows-.5)*d,h+.008,.48,.68,.018,'rail')
            for k in range(7):
                b((-1 if j%2 else 1)*3.42,((j+.5)/rows-.5)*d+(k-3)*.092,h+.02,.46,.038,.014,'zinc')
    for side in [-1,1]:
        for j in range(round(d/6)):
            n = round(d/6)
            span = d/n
            # Alternating low returns keep the street visible between extensions.
            with m.at(side*(w/2-.11),((j+.5)/n-.5)*d,h,side*90):
                b(0,0,-.16,span,.32,.26,'plaster')
                if (j+side)%4:
                    b(.31,0,.146,span-.83,.23,.3,'cement')
                    b(.31,0,.318,span-.79,.28,.065,'plaster')
                    if (j+side)%4==1:
                        with m.at(z=.35):
                            rail(m,span-1,'brass',.65)
    for s in [-1,1]:
        with m.at(0,s*(d/2-.025),0,0 if s<0 else 180):
            b(0,0,h-.14,w,.11,.23,'plaster')
            for j in range(round(h/3)):
                for i in [-1,0,1]:
                    with m.at(i*2.65,0,j*2.86):
                        if name=='Sampaguita' and s==-1 and j==2:
                            b(0,-.038,1.02,2.61,.055,1.87,'jade')
                            for u in [-.27,.27]:
                                with m.at(u,-.082,.9,pitch=90):
                                    m.extrude([(-.42,-.36),(-.07,-.36),(.31,.29),(-.04,.29)],0,.012,'chalk')
                        else:
                            pane(m,1.79,i==j)
    m.finish(name,library)


def frontage(i,levels):
    # Local +Y extends into the house. The facade faces the street.
    m = Mesh()
    w = 6
    for k in range(levels):
        with m.at(z=k*2.8):
            m.box(0,0,1.4,w,.21,2.8,swatches[(i+k)%9])
            m.box(0,-.14,2.69,w,.29,.18,'plaster')
            for x in [-1.42,1.42]:
                with m.at(x,-.12):
                    if not k and x<0:
                        door(m)
                    else:
                        pane(m,1.84,i%3==1)
            if k==levels-1:
                with m.at(0,-.13,2.56):
                    awning(m,5.77,metals[i%5],1.02)
                if i%3==1:
                    with m.at(0,-.11):
                        balcony(m,4.8)
    m.tube(-2.77,-.24,0,.065,levels*2.8,'steel')
    if levels==3:
        m.points = [Vector((p.x,p.y,p.z*.96)) for p in m.points]
    m.finish('Bay%dV%d'%(levels,i),library)



def porch(index,paint,metal):
    # Rooftop rooms with end windows, weather boarding and a shaded entrance.
    m = Mesh()
    b = m.box
    w = [5.05,4.42,5.73][index]
    n = 2 if index==0 else 1
    h = n*2.81
    b(0,0,-.13,w+.2,2.85,.26,'cement')
    for s in [-1,1]:
        m.rod((s*w*.41,1.14,-.21),(s*w*.41,-.87,-1.45),.139,'rail')
    for j in range(n):
        with m.at(z=j*2.81):
            b(0,0,1.402,w,2.59,2.81,paint if j==0 else 'plaster')
            b(0,0,.135,w+.08,2.64,.27,'stone')
            b(0,0,2.71,w+.16,2.73,.17,'chalk')
            for s in [-1,1]:
                with m.at(s*w/2,0,0,90*s):
                    window(m,1.45,(j+index)%3)
                    with m.at(z=2.58):
                        awning(m,2.45,metal,.55)
                with m.at(0,s*1.295,0,180 if s>0 else 0):
                    with m.at(-w*.24):
                        if not j:
                            door(m,'marine' if index==0 else 'teak')
                        else:
                            window(m,1.53,index)
                    with m.at(w*.2):
                        window(m,w*.37,1+j)
                    if s<0 and j:
                        balcony(m,w-.12,'rail')
                        with m.at(y=-.93):
                            laundry(m)
                    if s<0:
                        with m.at(z=2.6):
                            awning(m,w+.07,metal,1.5 if j else .85)
            m.tube(-w/2+.12,-1.42,0,.058,2.81,'steel',7)
    zinc(m,w,2.65,h,5+index,paint)
    m.finish('Silid%d'%index,library)


def palm():
    m = Mesh()
    m.turn([(.31,0),(.18,5),(.15,9.7),(.27,10.06)],'bark',9)
    for i in range(15):
        with m.at(z=10,turn=i*137.5):
            span = 2.35+i%4*.39
            lift = i%5*.32
            def spine(t):
                return Vector((t*span,0,t*(lift+2.5)-3.59*t*t))
            for j in range(10):
                a,b = spine(j*.1),spine((j+1)*.1)
                m.rod(a,b,.035,'fern',4)
                width = .14+.42*math.sin(math.pi*j*.1)
                for s in [-1,1]:
                    v = Vector((.35,width*s,-.27-.04*((i+j)%3)))
                    pts = [a,b,b+v,a+v*.94,a+v*.52+Vector((0,0,.05))]
                    m.add(pts,[(0,1,2,3),(3,2,4),(2,1,4),(1,0,4),(0,3,4)],['fern','leaf','lime','palm'][(i+j//4+s)%4])
    m.finish('Niyog',library)


def compound():
    palm()
    for i,(paint,metal) in enumerate([('clay','rust'),('ochre','tin'),('marine','red')]):
        porch(i,paint,metal)
    m = Mesh()
    for side in [-1,1]:
        m.tube(side*3.88,0,0,.052,5.21,'steel',8)
        m.box(side*3.88,0,4.92,.15,1.04,.09,'rail')
    for strand in range(3):
        def point(k):
            return (-3.88+7.76*k/12, .36*(strand-1),4.96-(.81+.15*strand)*math.sin(k*math.pi/12))
        for i in range(12):
            m.rod(point(i),point(i+1),.022,'ink',4)
    m.finish('Dropwire',library)
    m = Mesh()
    for s in [-1,1]:
        m.box(s*1.74,0,.19,.14,.5,.38,'rail')
    for i in range(2):
        m.rod((-2,-i*.25,.33),(2,-i*.25,.33),.107,'red' if not i else 'steel',10)
        for x in [-2,-1,.95,2]:
            m.rod((x-.04,-i*.25,.33),(x+.04,-i*.25,.33),.132,'rail',10)
    m.finish('Feed',library)
    m = Mesh()
    with m.at(pitch=9):
        sheet(m,5.27,2.36,'rust',0)
    for s in [-1,1]:
        m.rod((s*2,-1,-.24),(s*2,1.08,-1.44),.049,'rail')
    m.finish('Eave',library)


def fixtures():
    compound()
    m = Mesh()
    for x in [-.74,.74]:
        with m.at(x):
            condenser(m)
    m.points = [Vector((v.x*.70,v.y*.90,v.z*.63+.125)) for v in m.points]
    m.box(0,0,.065,2.1,.8,.13,'cement')
    m.box(0,-.398,.71,2.08,.05,.088,'brass')
    m.finish('Condenser',library)
    m = Mesh()
    m.box(0,0,1.41,2.06,.92,2.82,'coral')
    with m.at(0,-.39):
        door(m,'marine')
    with m.at(z=2.9):
        sheet(m,2.18,1.17,'tin',5)
    m.finish('Stairwell',library)
    m = Mesh()
    # The laundry shutter hangs from a lintel above both adjacent lanes.
    for s in [-1,1]:
        m.box(3.81*s,0,1.56,.16,.54,3.12,'steel')
        m.box(3.81*s,0,.25,.32,.74,.5,'stone')
    m.box(0,0,3.03,7.76,.73,.23,'rail')
    for j in range(10):
        m.box(0,0,1.26+j*.18,2.05,.88,.172,'patina')
    m.box(0,0,1.112,2.1,1,.125,'brass')
    for j in range(5):
        m.box(j*.42-.84,-.503,1.112,.19,.019,.123,'ink')
    with m.at(z=3.18):
        sheet(m,7.98,1.23,'rust',5)
    m.finish('Shutter',library)
    m = Mesh()
    m.box(0,0,.36,2.06,.78,.72,'cement')
    m.box(0,0,.765,2.1,.8,.17,'plaster')
    m.box(0,-.395,.53,2,.02,.18,'brass')
    for j in range(5):
        m.box(j*.41-.82,-.412,.53,.18,.02,.18,'ink')
    m.finish('Divider',library)
    m = Mesh()
    m.box(0,0,-.105,96,404,.2,'road')
    for s in [-1,1]:
        m.box(s*16.32,0,.022,14,404,.09,'stone')
    m.finish('Barangay',library)
    m = Mesh()
    hut(m,'patina')
    m.box(0,0,-.115,3.02,2.75,.23,'cement')
    for u in [-1.16,1.16]:
        m.rod((u,1.09,-.2),(u,-.95,-1.29),.105,'rail')
    m.finish('Annex',library)
    m = Mesh()
    m.tube(0,0,0,.13,9.7,'stone',8)
    for z in [8.18,9.26]:
        m.box(0,0,z,1.57,.108,.122,'rail')
        for s in [-1,1]:
            m.tube(s*.66,0,z,.058,.24,'ink',6)
            for i in range(8):
                def wire(k):
                    return s*.66,k*2,z+.23-.69*math.sin(k*math.pi/8)
                m.rod(wire(i),wire(i+1),.022,'ink',4)
    m.finish('Utility',library)


def block():
    # A fixed sequence of addresses, including two short cross alleys.
    catalog = [
        (5.2,5.6,1,'porch','ochre'), (6.1,6,2,'cross','jade'),
        (4.7,5.4,2,'gable','coral'), (5.7,6.4,1,'gable','mint'),
        (6.8,6,3,'court','plaster'), (5.4,5.7,2,'gable','indigo'),
        (5.7,5.5,2,'porch','ochre'), (4.8,6.2,1,'cross','patina'),
        (6.9,6,3,'gable','coral'), (6.3,6,2,'store','mint'),
        (5.2,5.4,1,'cross','jade'), (5.75,6.2,2,'gable','clay'),
        (6.1,6,2,'court','marine'), (4.65,5.65,2,'gable','plaster'),
        (6.45,5.8,3,'cross','jade'), (4.9,5.9,1,'gable','coral'),
        (6.15,6.1,4,'gable','clay'), (5.85,6,4,'cross','marine'),
    ]
    for i,args in enumerate(catalog):
        home(i,*args)
    for levels in [2,3]:
        for i in range(5):
            frontage(i,levels)
    fixtures()
    place('Barangay',0,157,group='street')
    streets = [
        [1,4,8,12,14,16,6,0,5,13,4,1,7,12,9,11,3,2,14,10,4,13,8,11,6,5,2,0,12,14,3,7],
        [4,12,2,1,17,8,0,10,14,5,1,7,3,4,6,8,2,15,12,0,5,4,11,2,14,9,13,1,10,8,5,6],
        [0,11,1,3,13,12,15,7,6,10,5,3,2,0,8,11,1,13,2,6,0,10,5,12,7,4,15,13,2,3,7,14],
    ]
    for side in [-1,1]:
        for row in range(4):
            order = streets[int(side>0)] if row==0 else streets[2]
            y = -19.4+row*1.75
            j = 0
            while y<351:
                i = order[(j*(1 if row<2 else 3)+side*row*5+j//32*7)%len(order)]
                w,d,levels,kind,paint = catalog[i]
                center = y+w/2
                curb = (6.52 if side<0 else 8.51)+row*9.25
                setback = [.05,.34,.18,.73,.11,.49,.3][(j+row)%7]
                if center>188 and not row:
                    curb -= side*1.25
                x = side*(curb+setback+d/2)
                turn = side*90 if row in [1,3] else -side*90
                place('Bahay%02d'%i,x,center,.054,turn,'life' if row<2 else 'outer')
                if row==0:
                    if j%4==2:
                        place('Halaman',side*(curb-.44),center-.82,.054,0,prop=True)
                    if j%8==4:
                        place('Payong',side*(curb-1.36),center,.06,0,prop=True)
                y += w+[.68,.77,.89,.71,1.05][j%5]
                if j%9==6:
                    place('Tree',x,y+.77,0,0,prop=True)
                    y += 2.23
                j += 1
    # End the sightline with the lane turning into another block.
    for j in range(10):
        place('Bahay%02d'%[8,1,2,14,4,6,0,2,8,1][j],(j%5-2)*7.45,288+j//5*8.6)
    for y in range(-12,303,16):
        dx = -1.25 if y>=196 else 0
        place('Utility',dx+7.28,y)
        if y%48==20:
            place('Utility',dx-5.43,y)
        place('Tree',dx+(-5.49 if y%32==4 else 7.32),y+6,0,0,prop=True)
    for i,y in enumerate([7,49,88,117,149,193,225,253,273]):
        place('Jeepney' if i%3==0 else 'Tricycle',6.13-(1.25 if y>196 else 0),y,.02,180*(i%2),prop=True)
    # The single cross-street has a low kiosk strip beneath the flight.
    for x in [-4.2,-1.25,1.7]:
        place('Yero',x,181,0,180,prop=True)
        place('Payong',x,183.65,0,0,prop=True)
    place('Jeepney',-.4,187.4,.02,90,prop=True)
    place('Tricycle',-3,191.2,.02,90,prop=True)
    for name,x,a,b,h in [('Liwayway',0,-14,82,6.15),('Sampaguita',0,82,178,8.25),
                         ('Amihan',-1.25,194,284,5.75)]:
        terrace(name,x,a,b,h)
        for side in [-1,1]:
            for j,y in enumerate(range(a+3,b,6)):
                levels = 3 if h>8 else 2
                place('Bay%dV%d'%(levels,(j+side+a)%5),x+side*4.16,y,0,side*90)
    # Fixed recesses along the three terraces. Huts project out over the
    # street on concrete brackets, leaving space for the outer running lanes.
    for side,addresses in [
        (-1,[-9,11,37,70,94,133,161,213,252,279]),
        (1,[-6,24,49,77,103,143,169,221,261])]:
        for j,y in enumerate(addresses):
            x,h = (0,6.15) if y<82 else ((0,8.25) if y<178 else (-1.25,5.75))
            room = ['Annex','Silid0','Silid2','Silid1'][(j+int(side>0))%4]
            place(room,x+side*4.94,y,h,-side*90)
            place('Halaman',x+side*3.48,y-(1.98 if room=='Annex' else 3.35),h,0,prop=True)
    for side,y,prop in [
            (-1,3.8,'Tangke'),(1,6.8,'Halaman'),(1,11,'Sampay'),(-1,18,'AC'),(1,29,'Dish'),
            (-1,28,'Sampay'),(1,41,'Tangke'),(-1,48,'Vent'),(1,54,'Sampay'),(-1,65,'Halaman'),
            (1,68,'Inox'),(-1,78,'Dish'),(-1,88,'Tangke'),(1,95,'Sampay'),(-1,107,'Vent'),
            (1,112,'AC'),(-1,126,'Sampay'),(1,133,'Tangke'),(-1,151,'Dish'),(1,156,'Sampay'),
            (-1,170,'Halaman'),(1,204,'Inox'),(-1,205,'Sampay'),(-1,227,'Tangke'),
            (1,232,'AC'),(1,249,'Sampay'),(-1,268,'Dish'),(1,277,'Halaman')]:
        x,h = (0,6.15) if y<82 else ((0,8.25) if y<178 else (-1.25,5.75))
        place(prop,x+side*(3.88 if prop in ('Inox','Tangke') else 3.53),y,h,-side*90,prop=True)
    for y in [16,62,108,154,226,272]:
        x,h = (0,6.15) if y<82 else ((0,8.25) if y<178 else (-1.25,5.75))
        place('Dropwire',x,y,h)
    for side,y in [(-1,22),(1,35),(-1,57),(1,88),(-1,113),(1,127),(-1,141),(1,164),(-1,202),(1,240),(-1,260)]:
        x,h = (0,6.15) if y<82 else ((0,8.25) if y<178 else (-1.25,5.75))
        place('Feed',x+side*3.58,y,h,side*90)
        place('Eave',x+side*5.18,y,h-.37,side*90)
    for side,y in [(-1,8),(1,29),(-1,42),(1,63),(-1,99),(1,111),(-1,138),(1,163),
                   (-1,176),(1,216),(-1,237),(1,255),(-1,272)]:
        place('Niyog',side*(5.32 if side<0 else 7.45)-(1.25 if y>196 else 0),y)
    for key,x,y,h in [('Condenser',0,34,6.15),('Stairwell',2.5,59,6.15),
                      ('Shutter',0,121,8.25),('Stairwell',-2.5,146,8.25),
                      ('Divider',-1.25,238,5.75),('Condenser',1.25,266,5.75)]:
        place(key,x,y,h,0,'utility')


block()
(out/'sampayan.json').write_text(json.dumps(plan,indent=1)+'\n')
bpy.ops.object.select_all(action='DESELECT')
for i,ob in enumerate(library.objects):
    ob.location = (i%7*15,i//7*19,0)
    if ob.name in plan['buildings'] or ob.name=='Barangay':
        ob.location = (-80-i*14,0,0)
    ob.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(out/'sampayan.glb'),export_format='GLB',
    use_selection=True,export_materials='NONE',export_texcoords=True,export_normals=True,
    export_animations=False,export_cameras=False,export_lights=False)
kit.hide_viewport = kit.hide_render = True
bpy.ops.wm.save_as_mainfile(filepath=str(source.with_name('sampayan.blend')),compress=True)
