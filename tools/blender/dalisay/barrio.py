"""Fixed art layout. Coordinates in Blender metres. No runtime scatter or routing."""
from studio import Mesh, pose, kit, block
from mathutils import Vector

placements = []
cues = {}
lots = []


def put(key,x,y,z=0,yaw=0,layer='street',cue=''):
    obj = kit.objects[key].copy()
    block.objects.link(obj)
    obj.matrix_world = pose(x,y,z,yaw)
    if cue:
        obj['arcade_reference'] = cue
        cues[len(placements)] = cue
    placements.append([key,round(x,3),round(y,3),z,yaw,layer])


def lot(key,x,y,yaw,dressing=(),layer='near',cue=''):
    # Street-level footprints, including the setback wings.
    w,d = dict(Lila=(6,8),Sampaloc=(8,9),Rehas=(8,10),Sela=(8,10),
               Pinto=(10,10),Talyer=(12,12))[key]
    if yaw%180:
        w,d = d,w
    for name,a,b,u,v in lots:
        assert abs(x-a)>=(w+u)*.5 or abs(y-b)>=(d+v)*.5,(key,x,y,name,a,b)
    lots.append((key,x,y,w,d))
    put(key,x,y,0,yaw,layer,cue)
    for prop,u,v,h,turn,*action in dressing:
        point = pose(x,y,0,yaw) @ Vector((u,v,0))
        put(prop,point.x,point.y,h,yaw+turn,'roof',*action)


# Composed roof vignettes with pivots on the actual slabs.
wash = [('Sampay',1.39,1.97,6.15,0),('Halaman',2.95,-1.12,6.15,0),
        ('Aerial',-3.02,3.3,8.77,0),('Halaman',-.26,-2.99,3.1,0)]
blue = [('Tangke',2.24,2.66,9,0),('Halaman',1.14,1.63,9,20),
        ('Aerial',-3.09,3.2,11.61,0),('AC',-2.94,-1.75,9,90)]
shop = [('Sampay',-1.84,1.3,9.6,0),('AC',2.63,3.6,9.6,0),
        ('Dish',-2.56,3.08,12.13,0),('Halaman',-2.97,-5.66,3.5,0),
        ('Halaman',3.38,-5.54,6.55,30),('Kahon',-2.23,-6.21,0,0)]
silver = [('Inox',2.36,2.57,12.32,0),('Dish',-3.44,-3.64,14.95,0),
          ('Sampay',.12,-1.15,12.32,0),('Halaman',4.28,-1.89,12.32,0),
          ('Halaman',-.46,-3.54,6.16,0)]
works = [('Tubo',-.1,-5.26,6.8,0),('Vent',1.96,-1.84,6.8,0)]
yard = [('Yero',2.04,2.67,9,0),('Kahon',2.89,.72,9,0),('Dish',-2,2.94,11.57,0),
        ('Sampay',-1.63,-2.4,9,0)]


def frontage():
    # Shared service wall between the two adjoining stepped roofs.
    wall = Mesh()
    wall.box(0,0,4.43,8.69,.584,8.86,'stone')
    wall.box(0,0,8.87,8.7,.58,.08,'cement')
    for x in [-4.35,4.35]:
        wall.tube(x,0,.1,.08,8.78,'steel')
    wall.finish('Medianera')
    put('Medianera',-8.93,4.29,0,0,'near')
    # West side. Open a view into the cross alley immediately beyond Sela.
    lot('Sampaloc',-8.4,-25.66,90,wash)
    lot('Pinto',-9,-16.08,90,silver)
    lot('Lila',-7.83,-7.56,90,[('Halaman',2,-3.9,0,0)])
    lot('Rehas',-8.8,0,90,blue+[
        ('Halaman',-2.01,-4.22,9,0),('Kahon',-.71,3.77,9,0),
        ('Coping',2.61,.69,9,90,'Speed Vault')],'focus','Ledge Recovery')
    lot('Sela',-9.11,8.58,90,shop+[
        ('Halaman',-.71,-3.22,9.6,7),('AC',1.87,.26,9.6,-90),
        ('Tubo',-2.56,-.58,9.6,90,'Jump'),('Halaman',2.96,-4.24,9.6,0),
        ('Guard',.7,-4.81,9.95,0)],'focus','Scripted Building Transition')
    lot('Sampaloc',-8.53,20.9,90,wash,cue='Climb')
    lot('Pinto',-8.94,30.48,90,[('Yero',1.62,3.4,12.32,0),('Vent',1.6,.4,12.32,0)])
    lot('Talyer',-10.12,42.07,90,works)
    lot('Lila',-7.99,51.65,90)
    # Opposite frontage. Offset the party walls from those across the road.
    lot('Talyer',10.2,-24,-90,works)
    lot('Rehas',9.08,-13.44,-90,yard)
    lot('Sampaloc',8.56,-4.83,-90,wash+[('Tangke',1.7,.02,6.15,0)])
    lot('Pinto',9.24,4.77,-90,silver+[('Tubo',4.12,1.33,12.32,90),('Vent',-2.85,.2,12.32,0),('Aerial',-3.53,2.78,14.92,0),('Halaman',-1.34,-3.37,3.08,0)])
    lot('Lila',8.14,13.32,-90)
    lot('Rehas',8.91,20.89,-90,yard+[('AC',1,-3.04,9,0,'Directional Avoidance')])
    lot('Sela',9.11,29.46,-90,shop+[('Shade',1.78,-2,9.6,0,'Slide')])
    lot('Lila',8.2,37.03,-90)
    lot('Pinto',9.2,45.6,-90,silver)


def neighbors():
    # Hand-authored courtyards and end walls, no RNG. A few rooflines
    # turn across the block where the side street ends.
    for x,y,yaw,keys in [
        (-22.5,-25,-90,'LGRPALGLP'),(22.5,-25,90,'APGLRAGPL'),
        (-35,-25,90,'RPLGAWGL'),(35,-25,-90,'GLRWPGLA'),
        (-48,-25,-90,'PAWLPRAG'),(48,-25,90,'WLRAPGWP')]:
        cursor = y
        for letter in keys:
            key,width,detail = dict(L=('Lila',6,()),G=('Rehas',8,yard),
                R=('Sela',8,shop),P=('Pinto',10,silver),A=('Sampaloc',8,wash),
                W=('Talyer',12,works))[letter]
            lot(key,x,cursor+width/2,yaw,detail if abs(x)<33 else (),layer='middle')
            cursor += width+.54
    for key,x,y in [('Sampaloc',-33,63),('Rehas',-24,63),('Pinto',-14,62),
                    ('Rehas',-4,63),('Lila',4,62),('Sela',12,62),
                    ('Talyer',23,62),('Pinto',35,62)]:
        lot(key,x,y,0,layer='middle')
    # The existing low-cost skyline meshes establish the final depth plane.
    for y,keys in [(83,'132031024012132'),(112,'440213431332420')]:
        for i,k in enumerate(keys):
            put('Tower'+k,(i-7)*17+(6 if y==109 else 0),y,-.11,0,'sky')
    for x,keys in [(-71,'2021042'),(70,'1230412')]:
        for i,k in enumerate(keys):
            put('Tower'+k,x,i*16-29,-.11,90,'sky')


def street():
    m = Mesh()
    b = m.box
    b(0,18,-.22,240,230,.22,'road')
    for side in [-1,1]:
        b(side*29,18,-.055,52.8,106,.11,'stone')
        for i in range(47):
            y = -31+i*2
            b(side*3.18,y,-.05,1.42,1.995,.12,'cement')
            b(side*2.51,y,-.044,.17,1.992,.15,'plaster')
            if i%4==1:
                b(side*2.2,y,-.105,.39,.83,.019,'ink')
                for j in range(6):
                    b(side*2.2,y+.12*j-.3,-.092,.38,.048,.01,'steel')
    m.finish('Kalye')
    put('Kalye',0,0)
    for key,points in {
        'Jeepney':[(.95,9.7,0),(-1.02,28,180),(-1.03,-17,180)],
        'Tricycle':[(-1.19,-6,172),(.97,19.23,0),(-1.18,44,185)],
    }.items():
        for x,y,a in points:
            put(key,x,y,-.11,a)
    for key,points in {
        'Tree':[(-3.21,-5,44),(-3.13,15,0),(3.34,13.1,0),(3.08,-10,0),
                (3.4,27,30),(-3.24,36,0),(-15,9,0),(-15,26,30),
                (15.6,2,60),(15.7,22,0),(-15,-12,0),(15.7,-16,0),
                (-28.44,17,0),(-28.41,-4,0),(28.38,15,30),(28.4,31,0),(-28.47,37,0)],
        'Lamp':[(-2.62,3,0),(2.66,14,180),(-2.65,24,0),(2.7,-8,180)],
        'Payong':[(3.09,-2,0),(-2.93,11.75,0),(3.14,31,0)],
        'Halaman':[(-3.05,5.05,0),(-3.29,5.86,0),(3.14,6.32,0),(3.19,5.3,0)],
        'Kahon':[(-3.06,11.95,0),(3.23,30.6,0)]}.items():
        for x,y,a in points:
            put(key,x,y,0,a)
    for x in (-2.79,2.82):
        for y in [-15,1,17,33]:
            put('Wires',x,y,0,90)


def compose():
    skyline()
    frontage()
    neighbors()
    street()
    return dict(placements=placements,art_notes=cues)


def skyline():
    # Set-back crowns and grouped curtain-wall fins, with inexpensive
    # opaque window strips on the two street-facing elevations.
    for i,levels in enumerate([5,8,6,10,7]):
        m = Mesh()
        w = 8+i%3
        height = 3*levels
        c = ['dusk','marine','smoke','steel','zinc'][i]
        m.box(0,0,height/2,w,9,height,c)
        m.box(-1,0,height+.87,w*.6,6,1.76,'stone')
        if i%2:
            m.tube(.73,0,height+1,.1,4.15,'steel',5)
        for side in range(4):
            with m.at(turn=90*side):
                width,depth = (w,9) if side%2==0 else (9,w)
                for j in range(levels):
                    m.box(0,-depth/2,1.64+j*3,width-.76,.09,1.6,'glass' if i%2 else 'dusk')
                for x in [-.46,-.14,.14,.46]:
                    m.box(width*x,-depth/2,height/2,.29,.3,height+.1,'zinc')
        m.finish('Tower'+str(i))
