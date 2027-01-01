"""Build the original Ilaya block from the project root."""
import sys
from pathlib import Path
from itertools import combinations
import math
import json
import bpy
from mathutils import Matrix

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from tondo_parts import (DEST, SOURCE, WINGS, Part, kit, block, solids, plan, rng, pose,
                         frontage, tank, wash, antenna, foliage, iron, place, row, apartment)


def landmark(key,w,d,h,n,style,wall,accent,shop):
    m = Part()
    b = m.box
    fh = h/n
    # Set back upper floors along a different side of each parcel.
    side = 1 if style in (0,2,4) else -1
    wing = WINGS[style]
    offset = side*(w+wing)/2
    length = d*[.5,.72,.56,.47,.67,.59][style]
    at = d*(.5-length/d/2)*(-1 if style in (1,2,5) else 1)
    top = h-fh*(2 if style in (0,2,5) else 1)
    b(offset,at,top/2,wing,length,top,accent,.27)
    for angle in (0,180,90*side):
        width,depth = (wing,length) if angle%180==0 else (length,wing)
        m.space = pose(offset,at,0,angle) @ pose(y=-depth/2)
        frontage(m,width-.5,top,round(top/fh),style+2,accent,wall,detail=False)
    m.space = Matrix.Identity(4)
    b(offset,at,top,wing+.17,length+.19,.19,'paper',.31)
    if style%2:
        tank(m,offset,at,top+.1)
        wash(m,offset,at-length*.35,top+.1)
    else:
        iron(m,offset,at,top+.72,wing+.15,length+.31,accent,.075)
        for i in [-1,1]:
            for j in [-1,1]:
                b(offset+i*(wing/2-.22),at+j*(length/2-.28),top+.35+j*.018*length,.13,.13,.7+j*.036*length,'frame')
    # Recessed facade bands, deep projecting brows and rounded corner fins.
    b(0,0,(h-.27)/2,w-.16,d-.16,h-.27,wall,.54)
    b(0,0,.26,w,d,.52,'base',.54)
    for face in range(4):
        width,depth = (w,d) if face%2==0 else (d,w)
        m.space = pose(turn=face*90) @ pose(y=-depth/2+.08)
        frontage(m,width-1.08,h,n,style+face,wall,accent,shop if not face else '',face!=2)
    m.space = Matrix.Identity(4)
    for j in range(1,n):
        b(0,0,fh*j-.08,w+.47,d+.43,.16,'cream' if style%2 else accent,.72)
    for i in [-1,1]:
        for j in [-1,1]:
            b(i*(w/2-.44),j*(d/2-.37),h*.5,.86,.93,h-.22,accent,.38)
    if style in (2,4):
        for i in range(3):
            b(-w*.5+.54+i*.25,-d*.5-.32,h*.55,.164,.42,h*.84,'butter',.07)
    b(0,0,h-.31,w+.31,d+.29,.31,accent,.59)
    b(0,0,h-.13,w+.18,d+.2,.14,'cream',.57)
    surface = ['patch','concrete','floor','patch','line','plaster'][style]
    b(0,0,h-.055,w,d,.11,surface,.51)
    # Individual repairs have non-rectangular edges and no longitudinal guides.
    for i in range(9):
        x,y = rng.uniform(-w*.4,w*.4),rng.uniform(-d*.43,d*.43)
        r = rng.uniform(.04,.24)
        outline = [(x+math.cos(j*math.pi/4)*rng.uniform(.58,1)*r,
                    y+math.sin(j*math.pi/4)*rng.uniform(.24,.55)*r) for j in range(8)]
        m.extrude(outline,h-.012,h+.002+i*.0001,'line' if i%3 else 'floor')
    for sign in [-1,1]:
        span = d*(.32 if sign==side else .61)
        center = (d-span)*.43*sign
        x = sign*(w*.5-.17)
        b(x,center,h+.28,.29,span,.56,wall)
        b(x,center,h+.59,.36,span+.09,.085,'cream')
        b(x,d*.5-.26,h+.22,.48,.49,.44,accent)
        b(x,d*.5-.26,h+.46,.54,.52,.07,'white')
        for i in range(2):
            a,y = sign*(w*.5-.73),d*(.27-.49*i)
            b(a,y,h+.013,.48,.64,.035,'frame')
            for j in range(6):
                b(a,y+(j-2.5)*.096,h+.04,.47,.044,.035,'zinc')
    # Offset roof repairs laid in short, uneven pours, with broken corners.
    seam = -d*.5+rng.uniform(1.2,2.7)
    while seam < d*.5-.55:
        split = rng.uniform(-w*.29,w*.29)
        deep = min(d*.5-seam-.15,rng.uniform(2.75,5.45))
        b(0,seam,h+.003,w-.63,.017,.009,'line')
        b(split,seam+deep*.5,h+.003,.016,deep,.009,'line')
        for i in range(5):
            b(split+.065+i*.099,seam+.052+i*.041,h+.005,.11,.013,.011,'line')
        seam += deep
    # Stepped cornices and projecting bays on the corner facing the avenue.
    if style in (0,2,3,5):
        edge = -side
        bay = d*.23
        x = edge*(w*.5+.79)
        y = d*.28
        b(x,y,h*.5,2.0,bay,h-.06,wall,.48)
        for j in range(n):
            z = j*fh
            b(x,y,z+fh*.53,2.07,bay+.07,1.78,'frame',.46)
            b(x,y,z+fh*.53,2.13,bay+.13,1.44,'glass',.45)
            for k in range(4):
                b(x+edge*1.08,y+(k-1.5)*(bay-.98)/3,z+fh*.53,.08,.07,1.52,'cream')
            b(x,y,z+fh-.16,2.37,bay+.39,.26,accent,.58)
        b(x,y,h-.04,2.43,bay+.46,.09,'cream',.59)
        for i in [-1,1]:
            for j in [-1,1]:
                height = 2.52+j*bay*.059
                b(x+i*.83,y+j*bay*.44,h+height/2,.104,.11,height,'bronze')
        iron(m,x,y,h+2.53,2.74,bay+.7,accent,.13)
        for j in range(3):
            foliage(m,x,y+.9*(j-1),h)
    if style in (1,2,4):
        # Lettering sits on a real corner facade, below the roof lip.
        x = w*.24
        b(x,-d*.5-.52,h-1.13,4.46,.22,1.31,accent,.09)
        b(x,-d*.5-.65,h-1.71,4.25,.071,.057,'butter')
        m.label(['','ROSAL','ILAYA','','HABI'][style],x,-d*.5-.667,h-1.09,4.12,1.24,'white')
    if style==2:
        # The market has an inset sheet-metal penthouse and a shaded stall.
        b(4.8,8.91,h+1.42,2.19,5.08,2.84,'teal',.19)
        b(4.8,6.33,h+1.28,1.37,.14,2.56,'frame')
        b(4.8,6.23,h+1.22,1.23,.12,2.44,'rust')
        for i in range(5):
            b(4.8,6.135,h+1.58+i*.11,1,.08,.058,'bronze')
        iron(m,4.8,8.91,h+3.12,2.42,5.61,'red',.09)
        for i in [-1,1]:
            b(-3.28,4+i*1.83,h+1.04,.123,.123,2.08,'wood')
        iron(m,-4.21,4,h+2.23,2.58,4.38,'sea',.055)
        b(-4.21,4,h+.34,2.39,3.64,.68,'teal')
    # A local roof pavilion, offset away from the active terrace.
    x = side*(w*.5-1.19)
    y = -d*.22 if style!=0 else d*.3
    if style in (1,3,4):
        b(x,y,h+1.22,2.14,3.68,2.44,wall,.09)
        b(x,y-1.88,h+1.34,1.67,.11,1.21,'frame')
        b(x,y-1.95,h+1.34,1.48,.06,1.06,'glass')
        for j in [-.47,0,.47]:
            b(x+j,y-2,h+1.34,.052,.04,1.14,'white')
        iron(m,x,y,h+2.76,2.46,4.25,accent,.13)
        antenna(m,x,y,h+2.84)
    else:
        tank(m,x,y,h)
        antenna(m,x,y+.89,h)
    for j in range(3):
        foliage(m,-side*(w/2-.79),d*.31-j*.75,h)
    m.space = pose(side*(w*.5-.66),-y,h,90)
    wash(m,0,0,0)
    m.finish(key)
    plan['buildings'][key] = [w,d,h]
    proxy = Part()
    proxy.box(0,0,h/2,w,d,h,'teal')
    proxy.finish(key+'_solid',solids)


# The six named roof sockets keep the finite test block's contact times.
# Art spans both sides of each socket. No street parcel is derived from a lane.
addresses = [
    ('Azotea',.48,0,10.8,19,16,5,'butter','sea','PANADERYA'),
    ('Rosal',-4.55,25,11.3,15,12,4,'melon','red','ROSAL'),
    ('Mercado',2.25,54,11.85,25,17.5,5,'pool','marine','PAMILIHAN'),
    ('Luntian',4.62,91,11.9,17,14.4,4,'teal','ochre','BOTIKA'),
    ('Habihan',1.69,119,11,22,9.9,3,'lilac','wine','TAHIAN'),
    ('Silangan',-5,150,11.4,24,15,5,'cream','jade','KAINAN')]
for i,(name,x,y,w,d,h,n,wall,accent,shop) in enumerate(addresses):
    landmark(name,w,d,h,n,i,wall,accent,shop)
    place(name,x,y,group='main')
    solids.objects[name+'_solid'].location = (x,y,0)
for i,levels in enumerate([(2,3,2),(3,2,3),(2,2,1),(1,2,2),(3,4,2),(2,3,4)]):
    row('Purok'+str(i),i,levels)
for i,(w,d,n,wall,accent) in enumerate([(9,10,5,'mint','sea'),(11,11,7,'cream','brick'),
        (8,9,4,'salmon','wine'),(10,10,6,'butter','marine'),(9,11,8,'paper','teal')]):
    apartment('Bayan'+str(i),w,d,n,i,wall,accent)

# Lower frontages tuck between the taller parcels, under the arcade events.
for i in range(3):
    m = Part()
    w,d,h = [(13,5.1,6.5),(15,5.6,8.78),(11,4.8,5.86)][i]
    for j in range(2):
        width = w/2
        x = (j-.5)*width
        height = h-j*1.24
        wall = ['mint','butter','peach','pool'][i+j]
        color = ['red','sea','zinc','jade'][i+j]
        m.box(x,0,height/2,width,d,height,wall)
        for angle in [0,180,90 if j else -90]:
            m.space = pose(x,0,0,angle) @ pose(y=-(d if angle%180==0 else width)/2)
            frontage(m,(width if angle%180==0 else d)-.27,height,3 if i==1 else 2,
                     i+j,wall,color,detail=False)
        m.space = Matrix.Identity(4)
        iron(m,x,0,height+.46,width,d+.49,color,.14)
        for s in [-1,1]:
            m.box(x+s*(width/2-.17),0,height+.24,.12,.12,.48,'frame')
    key = 'Dugtong'+str(i)
    m.finish(key)
    plan['buildings'][key] = [w,d,h]
# Keep editable proxy meshes for scenery too. Only the six contact solids
# participate in this review scene's physics. Extra proxies stay in the kit.
for index,(key,(w,d,h)) in enumerate(plan['buildings'].items()):
    if key+'_solid' in solids.objects:
        continue
    proxy = Part()
    proxy.box(0,0,h/2,w,d,h,'grey')
    proxy.finish(key+'_solid',solids).location = (185+(index%4)*23,(index//4)*24,0)

for spec in [('Dugtong1',-2,13.5),('Dugtong0',1,37),('Dugtong2',-3,69.45),
             ('Dugtong0',5.5,103.7),('Dugtong2',-4,134)]:
    place(*spec,group='infill')

# Frontages either face a street or turn into a side alley. The angle and
# number of doors change at intersections. Reserve the avenue at Y=72..78.
places = [
 (0,-11.5,0,90),(4,15.2,1,-90),(3,2,-14,180),(1,-18,13,180),
 (2,6,25.5,-90),(4,15.8,24,90),(1,-18.4,26,90),(3,15.9,37.4,180),
 (5,-10.26,48.6,90),(1,-13.45,64.65,90),(2,17.6,51,-90),(3,21.5,67,180),
 (1,-13.6,83.2,0),(0,21.3,82.8,0),(5,-10.6,96,90),(4,16.9,96,-90),
 (2,-8.5,113,90),(0,17.4,114,-90),(3,12.5,134,180),(1,-12.5,125.6,0),
 (0,-19.6,141,90),(5,7.6,148,-90),(2,-19.7,157.2,90),(4,7.6,164,90),
 (3,-6.55,168,0),(2,-14.5,177,180),(0,2,177,180)]
for i,x,y,angle in places:
    place('Purok'+str(i),x,y,angle=angle)
for i,x,y,angle in [(1,-22.6,0,-5),(3,-20.5,40,0),
                     (1,-25,59,9),(0,-22,97,-3),(3,27.4,112,3),
                     (4,-20,115,4),(2,18.5,148,6),(1,-3,189,4)]:
    place('Bayan'+str(i),x,y,angle=angle)


def parcel(item):
    key,x,y,_,angle,_ = item
    w,d = plan['buildings'][key][:2]
    for i,(name,*_) in enumerate(addresses):
        if key==name:
            wing = WINGS[i]
            w += wing
            x += wing*.5*(1 if i%2==0 else -1)
            if i in (0,2,3,5):
                w += 2.1
                x -= 1.05*(1 if i%2==0 else -1)
    return (x,y,w,d,math.radians(angle))


def separation(a,b):
    ax,ay,aw,ad,alpha = a
    bx,by,bw,bd,beta = b
    def radius(w,d,angle):
        return .5*(abs(w*math.cos(angle))+abs(d*math.sin(angle)))
    return max(abs((ax-bx)*math.cos(t)+(ay-by)*math.sin(t))-radius(aw,ad,t-alpha)-
               radius(bw,bd,t-beta) for t in (alpha,beta,alpha+math.pi/2,beta+math.pi/2))


used = [parcel(item) for item in plan['placements']]
for i,j in combinations(range(len(used)),2):
    assert separation(used[i],used[j])>=-.001,(plan["placements"][i],plan["placements"][j])
# Bounded, seeded set dressing in angled back streets, baked once into the file.
for side in (-1,1):
    for x in (25,36,47,58):
        for lo,hi in ((-20,71),(79,197)):
            y = lo
            while y<hi-8:
                typ = rng.randrange(6)
                home = rng.random() < .79
                key = 'Purok'+str(typ) if home else 'Bayan'+str(typ%5)
                length = 16 if home else plan['buildings'][key][1]
                if y+length>hi:
                    break
                item = [key,side*(x+rng.uniform(-1.1,1.1)),y+length*.5,0,
                        rng.choice([-90,90])+rng.uniform(-6,6),'outer']
                lot = parcel(item)
                if all(separation(lot,other)>.22 for other in used):
                    used.append(lot)
                    place(*item)
                    y += length+rng.uniform(.3,2.1)
                else:
                    y += 2.15
for x in range(-81,85,17):
    place('Far'+str(rng.randrange(5)),x,211+rng.uniform(-4,4),group='sky')
for side in (-1,1):
    for i in range(13):
        place('Far'+str(rng.randrange(5)),side*rng.uniform(73,80),i*17-12,group='sky')

m = Part()
b = m.box
b(0,87,-.2,220,295,.38,'asphalt')
for s in [-1,1]:
    b(0,75+70*s,-.079,138,133.6,.17,'walk')
    b(0,75+3.25*s,.048,135,.27,.132,'curb')
    for i in range(54):
        b((i-27)*2.5,75+s*4.17,.044,2.47,1.58,.106,'patch')
    for x in range(-58,59,10):
        b(x,75+2.94*s,.003,.83,.38,.04,'frame')
        for j in range(6):
            b(x+.126*(j-2.5),75+2.94*s,.03,.056,.38,.036,'grey')
for x in [-18,12]:
    for j in range(9):
        b(x,75+(j-4)*.61,.003,2.65,.32,.033,'paper')
m.finish('Kalye')
place('Kalye',0,0,group='street')
for key,points in {
    'Jeepney':[(-5,74,-88),(23,76,90),(-30,76,90)],
    'Tricycle':[(5,76,81),(-13,76.5,99),(16,74,-78)],
    'Lamp':[(-17,78.6,-90),(8,78.6,-90),(15,71.5,90),(-10,71.5,90)],
    'Wires':[(-5,78.6,0),(11,78.6,0),(-11,71.6,0),(5,71.6,0)],
    'Palm11':[(-9,78.9,90),(14,71.4,-30),(-1.25,79,-90),(-4.9,33,20),
              (4.5,15.84,-12),(9.2,135,0),(-4,107,60),(-2.6,164,0)],
    'Palm15':[(-15,71.2,12),(11,79.25,35),(-3.62,24,0),(13.1,38,40),
              (-5.5,89,0),(2.2,132,70)],
    'Palm6':[(6.1,79,40),(-21.6,78.4,-30),(19,71.5,5),(-6,10.3,0),(-2.7,137,0)]
}.items():
    for x,y,angle in points:
        if key.startswith('Palm') and any(separation((x,y,.5,.5,0),lot)<.12 for lot in used):
            continue
        place(key,x,y,angle=angle,group='life')
for key,x,y,h in [('Stairwell',2.5,2.2,16),('Condenser',-6.5,24,12),('Shutter',8,91,14.4),
                  ('Condenser',1,118,9.9),('Stairwell',-2,149,15)]:
    place(key,x,y,h,group='utility')

# Live-only variants add complete storeys without stretching windows or
# moving the original review block. Keep its seeded placements unchanged.
for i, height, floors in [(1, 15.3, 5), (4, 13.8, 4), (5, 21.6, 7)]:
    name, _, _, w, d, _, _, wall, accent, shop = addresses[i]
    key = name + 'Upper'
    landmark(key, w, d, height, floors, i, wall, accent, shop)
    solids.objects[key+'_solid'].location = (185+i*24, 140, 0)

# Export once per mesh. Godot reconstructs the simple proxies from dimensions.
DEST.mkdir(parents=True,exist_ok=True)
(DEST/'ilaya.json').write_text(json.dumps(plan,indent=1)+'\n')
bpy.ops.object.select_all(action='DESELECT')
for obj in kit.objects:
    obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(DEST/'ilaya.glb'),export_format='GLB',
    use_selection=True,export_yup=True,export_texcoords=True,export_normals=True,
    export_animations=False,export_cameras=False,export_lights=False)
for i,obj in enumerate(kit.objects):
    obj.location = (180+(i%7)*26,-15+(i//7)*36,0)
for collection in (kit,solids):
    collection.hide_render = collection.hide_viewport = True
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE/'ilaya.blend'),compress=True)
print('Kit:',len(kit.objects),'Placements:',len(plan['placements']))
