"""Silong, a finite market block. Blender X across, Y along the street, Z up."""
from pathlib import Path
import json
import math
import sys
import bpy
from mathutils import Matrix

sys.dont_write_bytecode = True
sys.path.insert(0, str(Path(__file__).resolve().parent))
from tondo_parts import (ROOT, SOURCE, Part, kit, block, solids, plan, rng, pose,
                         frontage, wash, antenna, foliage, iron, place, row, apartment)

DEST = ROOT / 'assets/models/silong'
block.name = 'Silong'
rng.seed(429)
# Names and addresses describe independent parcels. Contact walls share an edge.
PARCELS = [
    ('Sikat', -.25, -17, 17, 8.8, 7.7, 2, 'plaster','brick','SARI-SARI'),
    ('Palay', .1, 17, 47, 8.6, 9.8, 3, 'cream','sea','BIGAS'),
    ('Luz', -.18, 47, 81, 9.4, 11.9, 4, 'concrete','rust','LUTONG BAHAY'),
    ('Oras', -1.15, 97, 122, 8.3, 8.8, 3, 'pool','red','ORAS'),
    ('Sinta', -1.55, 122, 144, 9.1, 10.9, 3, 'butter','marine','PANADERYA'),
    ('Habi', 1.32, 151, 183, 8.7, 9.3, 3,'mint','brick','HABI')]


def cistern(m,x,y,z):
    b=m.box
    b(x,y,z+.09,1.52,1.52,.18,'base')
    for i in [-.58,.58]:
        for j in [-.58,.58]:
            b(x+i,y+j,z+.49,.09,.09,.88,'ink')
    b(x,y,z+.92,1.53,1.53,.12,'frame')
    m.tube(x,y,z+.98,.705,1.52,'marine',24)
    for level in [1,1.17,1.61,2.13,2.43]:
        m.tube(x,y,z+level,.736,.065,'navy',24)
    m.tube(x,y,z+2.5,.61,.11,'marine',24)
    m.tube(x,y,z+2.61,.28,.09,'navy')
    m.tube(x+.76,y,z,.037,1.33,'sea',8)
    b(x+.71,y,z+1.31,.19,.08,.08,'sea')


def rail(m,x,y,h,length,color='ochre'):
    m.box(x,y,h+.125,.23,length,.25,'plaster')
    m.box(x,y,h+.26,.26,length,.07,'cream')
    for z in [.54,.94]:
        m.box(x,y,h+z,.056,length,.064,color)
    n=math.ceil(length/2)
    for j in range(n+1):
        m.tube(x,y+(j/n-.5)*length,h+.29,.037,.68,color,8)


def mural(m,word):
    b=m.box
    b(0,-.015,0,3.93,.045,1.89,'brick')
    for i in range(13):
        a = i*math.pi/12
        m.add([(r*math.cos(angle),-.044,.35+r*math.sin(angle))
               for r,angle in [(.73,a-.06),(1.08,a-.05),(1.08,a+.05),(.73,a+.06)]],
              [(0,1,2,3)],'sun')
    m.label(word,0,-.056,.16,3.66,1.03,'paper')
    m.label('M A N I L A',0,-.058,-.5,3.19,.47,'butter')


def terrace(index, dims):
    key,x,start,end,w,h,n,wall,accent,shop=dims
    d=end-start
    y=(end+start)*.5
    m=Part()
    b=m.box
    b(0,0,h*.5-.07,w-.08,d-.04,h-.14,wall)
    # Full facades along the avenue. Walls inside a party joint have no windows.
    for side in [-1,1]:
        m.space=pose(side*(w*.5-.046),0,0,side*90)
        for j in range(3):
            m.space=pose(side*(w*.5-.046),side*(j-1)*d/3,0,side*90)
            frontage(m,d/3-.26,h,n,j+index,wall,accent,shop if side>0 and j==1 else '')
    if index in [0,3,5]:
        m.space=pose(0,-d*.5+.02)
        frontage(m,w-.26,h,n,index,wall,accent,shop)
    if index in [2,4,5]:
        m.space=pose(0,d*.5-.02,0,180)
        frontage(m,w-.26,h,n,index+2,wall,accent)
    m.space=Matrix.Identity(4)
    b(0,0,h-.165,w,d,.13,'grey')
    b(0,0,h-.05,w,d,.10,['patch','floor','concrete'][index%3])
    if index in [1,2,4]:
        # Plaster joints, a chipped oxide band and a narrow sunlit flashing.
        b(0,-d*.5-.009,h-.71,w-.1,.03,1.27,'brick' if index!=2 else 'teal')
        for k in range(24):
            a=(k+.5)/24-.5
            b(a*(w-.1),-d*.5-.027,h-1.37,(w-.1)/24,.01,rng.uniform(.08,.28),'grey')
        for a in [-.43,-.24,.18,.36]:
            b(a*w,-d*.5-.03,h-1.11,.022,.018,1.98,'base')
        b(0,-d*.5-.042,h-.085,w,.095,.17,'sun')
        for a in [-1,1]:
            b(a*(w*.5-.17),-d*.5-.05,h-1.1,.21,.11,1.95,'plaster')
    # Short, staggered concrete pours with scored expansion joints.
    cursor=-d/2+1.3
    while cursor<d/2:
        length=min(rng.uniform(1.7,3.8),d/2-cursor)
        b(0,cursor,h+.001,w-.08,.022,.005,'grey')
        for j in range(3):
            seam=(j-1)*w/4+rng.uniform(-.57,.58)
            b(seam,cursor+length*.5,h+.001,.016,length,.006,'line')
        cursor+=length
    for side in [-1,1]:
        if side==-1 and index%2==0:
            continue
        for k in [0,1]:
            length=d*(.41 if k==0 else .3)
            rail(m,side*(w*.5-.13),(.19 if k else -.29)*d,h,length,
                 'ochre' if (k+index)%2 else 'frame')
    for k in range(5):
        xx=(w/2-.44)*(-1 if k<3 else 1)
        yy=d*[-.35,-.30,.32,.08,.12][k]
        foliage(m,xx,yy,h)
    # Projecting wash porch over the market side, on independent corbels.
    side=1 if index in [0,2,4] else -1
    xx=side*(w/2+.91)
    yy=d*(.24 if index%2 else -.23)
    b(xx,yy,h-.15,2.18,5.44,.30,'cream')
    for j in [-2.25,0,2.25]:
        b(xx,yy+j,h-.41,2.2,.2,.48,'grey')
    if index%2:
        cistern(m,xx,yy,h)
    else:
        for a in [-1,1]:
            for t in [-1,1]:
                b(xx+.88*a,yy+2.34*t,h+1.2,.086,.09,2.4+t*.36,'frame')
        iron(m,xx,yy,h+2.43,2.51,5.44,accent,.078)
        m.space=pose(xx,yy,h,side*90)
        wash(m,0,0,0)
        m.space=Matrix.Identity(4)
    # Rooftop homes and drying yards use the closed side of each parcel.
    # Keep overhangs outside the full movement envelope.
    side = -1 if index in (0,1,3,5) else 1
    sign_x = [-3.53,-3.47,3.49,-4.68,2.31,-2.33][index]-x
    at = d*[.35,-.27,-.24,.20,.18,-.19][index]
    width = [5.6,10.0,8.7,7.8,7.15,8.32][index]
    height = [3.07,4.31,3.21,3.7,2.85,3.85][index]
    m.space=pose(sign_x,at,h,-side*90)
    home=m.space
    b(0,1.12,height*.5,width,2.24,height,wall)
    b(0,.03,.22,width,.12,.43,'grey')
    b(0,1.12,height,width+.32,2.38,.19,'base')
    b(0,1.12,height+.1,width+.35,2.4,.09,'cream')
    for a in [-1,1]:
        b(a*(width/2-.11),-.035,height/2,.21,.14,height,'concrete')
        b(a*width*.23,-.02,1.68,width*.32,.125,1.68,'ink')
        b(a*width*.23,-.092,1.68,width*.30,.04,1.52,'glass')
        for j in range(8):
            b(a*width*.23+(j-3.5)*width*.037,-.128,1.68,.032,.046,1.55,'bronze')
        for j in range(3):
            b(a*width*.23,-.159,1.68+.56*(j-1),width*.31,.048,.042,'frame')
        b(a*width*.23,-.124,.84,width*.34,.23,.11,'cream')
        m.space=home@pose(a*width*.5,1.12,0,a*90)
        b(0,-.024,1.71,1.51,.11,1.51,'frame')
        b(0,-.102,1.71,1.38,.065,1.36,'navy')
        for j in range(5):
            b(.27*(j-2),-.157,1.71,.035,.06,1.4,'cream')
        m.space=home
    iron(m,0,-.19,2.79,width+.11,.68,accent,.28)
    if index in (0,2,3,5):
        cistern(m,-width*.21,1.1,height+.15)
    if index in (1,4):
        for a in [-1,1]:
            for j in [-1,1]:
                b(a*width*.4,1+.91*j,height+1.24,.09,.09,2.28+.36*j,'ink')
        iron(m,0,1,height+2.42,width*.92,2.84,'rust',.19)
        wash(m,0,.4,height+.14)
        antenna(m,-width*.32,1.15,height+.16)
    for a in [-1,0,1]:
        foliage(m,width*.27+.69*a,.4,height+.15)
    # The visible edge returns into a painted service bay with a real drainpipe.
    if index in (1,2,4):
        m.space=Matrix.Identity(4)
        xx=(w/2-.38)*(-1 if index==2 else 1)
        b(xx,-d*.5+.43,h+.48,.66,1.02,.96,'concrete')
        b(xx,-d*.5+.43,h+1.02,.73,1.1,.13,'cream')
        foliage(m,xx,-d*.5+.43,h+1.1)
        m.tube(xx,-d*.5-.16,h-2.09,.078,2.17,'zinc',10)
        for j in range(4):
            m.tube(xx,-d*.5-.16,h-1.92+j*.58,.109,.06,'ink',10)
    # A narrow service return breaks up the long terrace on the street side.
    if index in (0,1,2,4):
        m.space=Matrix.Identity(4)
        u = (1 if side==-1 else -1)*(w/2-.54)
        v = d*.19
        b(u,v,h+.44,.75,3.25,.88,'grey')
        b(u,v,h+.91,.84,3.34,.11,'cream')
        for j in range(3):
            foliage(m,u,v-.82+j*.81,h+.97)
    if index==0:
        m.space=pose(-w/2+.12,5.4,h,90)
        b(0,0,1.04,6.15,.24,2.08,'plaster')
        b(0,0,2.12,6.27,.37,.14,'rust')
        mural_space=m.space
        m.space=mural_space@pose(0,-.13,1)
        mural(m,'TONDO')
    # Stepped cantilevered bays above the avenue.
    m.space=Matrix.Identity(4)
    if index in (1,2,3,5):
        east=w*.5+.61
        fy=d*(.25 if index==3 else -.29)
        b(east,fy,h-.21,2.42,6.53,.41,'concrete')
        for j in [-2.61,0,2.61]:
            b(east,fy+j,h-.71,2.38,.26,.73,'grey')
        if index in (1,5):
            b(east,fy,h+1.21,2.32,6.33,2.42,'plaster')
            b(east,fy-3.19,h+1.17,1.67,.1,1.58,'frame')
            for j in range(8):
                b(east,fy-3.27,h+.52+j*.186,1.55,.08,.078,'zinc')
            b(east,fy,h+2.47,2.55,6.62,.22,'concrete')
            cistern(m,east,fy-2,h+2.58)
            m.space=pose(east+1.16,fy,h,90)
            frontage(m,6.3,2.43,1,1,'plaster',accent,detail=False)
            m.space=Matrix.Identity(4)
            for k in range(3):
                foliage(m,east-.76,fy+.7*k,h+2.58)
        else:
            for a in [-1,1]:
                for j in [-1,1]:
                    b(east+a,fy+j*2.96,h+1.31,.11,.11,2.62+.42*j,'frame')
            iron(m,east,fy,h+2.66,2.69,6.62,'rust',.077)
            m.space=pose(east,fy,h,-90)
            wash(m,0,0,.04)
            m.space=Matrix.Identity(4)
    if index in (1,3):
        for x0 in [-2.85,-1.88,1.97,2.83]:
            b(x0,-d*.5-.041,h-.61,.21,.044,.22,'rust')
            b(x0,-d*.5-.069,h-.60,.14,.032,.11,'ink')
            b(x0,-d*.5-.101,h-.68,.23,.18,.054,'plaster')
    if index==1:
        for a in [-1,1]:
            m.tube(a*3.85,-d*.5+1.7,h,.071,4.46,'bark',8)
            b(a*3.85,-d*.5+1.7,h+4.25,.15,1.06,.097,'ink')
        for j in [-1,1]:
            for k in range(16):
                t=(k+.5)/16
                m.space=pose((t-.5)*7.7,-d*.5+1.7+.38*j,h+4.27-(.97+j*.14)*4*t*(1-t))
                m.space @= Matrix.Rotation(math.atan((.97+j*.14)*4*(1-2*t)/7.7),4,'Y')
                b(0,0,0,.505,.026,.026,'ink')
    m.finish(key)
    plan['buildings'][key]=[w,d,h]
    place(key,x,y,group='main')
    proxy=Part()
    proxy.box(0,0,h*.5,w,d,h,'teal')
    proxy.finish(key+'Solid',solids).location=(x,y,0)


def annex(index,wall,accent):
    # Deep inset verandas, alternating half-storeys and a laundry penthouse.
    key='Looban'+str(index)
    w,d=[(8.45,6.7),(7.5,6.2),(9.1,6.6),(7.85,6.3)][index]
    n=[4,5,4,6][index]
    h=n*3.02
    m=Part()
    b=m.box
    b(0,0,h*.5,w,d,h,wall)
    for face in range(4):
        span,depth=(w,d) if face%2==0 else (d,w)
        m.space=pose(turn=face*90)@pose(y=-depth/2)
        frontage(m,span-.17,h,n,index+face,wall,accent,detail=face<2)
    m.space=Matrix.Identity(4)
    b(0,0,h,w+.38,d+.51,.2,'cream')
    b(-1.85,.1,h+1.38,3.21,d-.4,2.76,wall)
    m.space=pose(-1.85,-d*.5+.19,h)
    frontage(m,3.15,2.76,1,2,wall,accent)
    m.space=Matrix.Identity(4)
    iron(m,-1.85,0,h+2.84,3.63,d+.85,accent,.09)
    if index%2:
        cistern(m,1.55,-.28,h+.1)
    else:
        wash(m,1.51,-1.9,h+.1)
        antenna(m,2.35,.4,h+.1)
    for k in range(4):
        foliage(m,1.1+.74*k,-d*.5+.26,h+.1)
    for k in range(1,n):
        if k%2==0:
            iron(m,0,-d*.5-.55,k*3.02+.12,w-.21,1.52,accent,.23)
        if (k+index)%2==1:
            for j in [-1,1]:
                foliage(m,j*1.23,-d*.5-.31,k*3.02+.04)
                b(j*1.23,-d*.5-.3,k*3.02,.69,.7,.16,'grey')
    m.finish(key)
    plan['buildings'][key]=[w,d,h]


for i,entry in enumerate(PARCELS):
    terrace(i,entry)
for i,palette in enumerate([('plaster','rust'),('cream','red'),('pool','sea'),('concrete','marine')]):
    annex(i,*palette)
for i,levels in enumerate([(2,3,2),(3,2,3),(2,2,1),(1,2,2),(3,4,2),(2,3,4)]):
    row('Barrio'+str(i),i,levels)
for i,(w,d,n,wall,accent) in enumerate([(9,10,5,'mint','sea'),(11,11,7,'cream','brick'),
        (8,9,4,'salmon','wine'),(10,10,6,'butter','marine'),(9,11,8,'paper','teal')]):
    apartment('Bayan'+str(i),w,d,n,i,wall,accent)
# Street facing the six terraces. Leave the transverse avenue open for traffic.
m=Part()
b=m.box
b(0,90,-.13,265,345,.25,'asphalt')
for lo,hi in [(-52,81.5),(96.5,223)]:
    for x0,x1 in [(-86,6.9),(13.35,90)]:
        b((x0+x1)*.5,(lo+hi)*.5,-.066,x1-x0,hi-lo,.14,'walk')
    for x in [6.4,13.76]:
        for j in range(int((hi-lo)/1.55)):
            b(x,lo+.78+j*1.55,.06,1.12,1.51,.11,'patch')
for y in [78,100]:
    for j in range(9):
        b(7.43+j*.66,y,.004,.37,2.31,.024,'cream')
for y in range(-12,180,8):
    b(10.1,y,.005,.081,2.85,.021,'butter')
m.finish('Daan')
place('Daan',0,0,group='street')

# Corner vendors under two-tone octagonal parasols.
m=Part()
b=m.box
m.tube(0,0,0,.04,2.5,'frame',8)
for i in range(8):
    a=i*math.pi/4
    points=[(0,0,2.64),(1.24*math.cos(a),1.24*math.sin(a),2.18),
            (1.24*math.cos(a+math.pi/4),1.24*math.sin(a+math.pi/4),2.18)]
    m.add(points+[(x,y,z-.055) for x,y,z in points],
          [(0,1,2),(5,4,3),(0,3,4,1),(1,4,5,2),(2,5,3,0)],['red','sun','sea','paper'][i%4])
b(0,0,.43,.78,1.49,.86,'marine')
b(0,0,.89,.87,1.57,.12,'wood')
for j in range(3):
    b(0,(j-1)*.47,1,.66,.42,.11,'cane')
    for u in range(4):
        for v in range(3):
            m.tube((u-1.5)*.15,(j-1)*.47+(v-1)*.13,1.05,.065,.1,['lime','mango','salmon'][j],6)
m.finish('Prutas')
for x,y in [(6,15),(6.2,33),(13.92,44),(13.95,75),(5.2,103),(6.09,139)]:
    place('Prutas',x,y,.11,group='life')
for i in range(11):
    y=-12+17.6*i
    if 80<y<97:
        continue
    place('Jeepney' if i%3==0 else 'Tricycle',8.58 if i%2 else 11.74,y,
          angle=180 if i%2 else 0,group='life')
    place('Lamp',13.77,y+2,angle=-90,group='life')
    place('Palm11' if i%2 else 'Palm15',14.47,y+6,angle=33*i,group='life')
    place('Wires',13.4,y+3,angle=90,group='life')
for x in range(-48,55,15):
    place('Jeepney' if x%2 else 'Tricycle',x,89+(-1)**x*1.48,angle=90,group='life')
for i,(x,y) in enumerate([(-8.2,-9),(-8.66,.3),(-8.92,9),(-8.68,20),(-9.24,29),
        (-8.9,41),(-9.06,51),(-9.1,62),(-9.8,73),(-9.6,104),(-10.27,114),
        (-10.54,127),(-10.76,137),(-7.42,158),(-7.6,168),(-7.3,178)]):
    place('Looban'+str([2,0,1,2,3,0,2][i%7]),x,y,angle=90)
# Nearest apartments look across the road. Further rows are simplified in the distance.
for side in [-1,1]:
    for band in range(4):
        x=side*(19.9+band*12.4)
        for k,y in enumerate([-12,5,22,39,56,73,105,122,139,156,173,190]):
            j=rng.randrange(6)
            key='Barrio'+str(j)
            if (band==1 and k%3==1) or (band>1 and rng.random()<.36):
                key='Bayan'+str(rng.randrange(5))
            place(key,x+rng.uniform(-.4,.4),y,angle=-side*90,group='outer' if band else 'city')
    for i in range(14):
        place('Far'+str(rng.randrange(5)),side*rng.uniform(73,81),i*17-17,group='sky')
for x in range(-76,82,16):
    place('Far'+str(rng.randrange(5)),x,218+rng.uniform(-4,4),group='sky')
for y in (194,205):
    for x in (-8,8):
        place('Barrio'+str(rng.randrange(6)),x,y)
for key,x,y,h in [('Condenser',0,32,9.8),('Shutter',0,62,11.9),
                  ('Stairwell',-3.75,109,8.8),('Condenser',1.25,134,10.9),('Shutter',1.1,167,9.3)]:
    place(key,x,y,h,group='utility')
DEST.mkdir(parents=True,exist_ok=True)
(DEST/'silong.json').write_text(json.dumps(plan,indent=1)+'\n')
bpy.ops.object.select_all(action='DESELECT')
for obj in kit.objects:
    obj.select_set(True)
bpy.ops.export_scene.gltf(filepath=str(DEST/'silong.glb'),export_format='GLB',use_selection=True,
    export_yup=True,export_texcoords=True,export_normals=True,export_animations=False,
    export_cameras=False,export_lights=False)
for i,obj in enumerate(kit.objects):
    obj.location = (180+(i%7)*26,-15+(i//7)*42,0)
for collection in (kit,solids):
    collection.hide_render = collection.hide_viewport = True
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE/'silong.blend'),compress=True)
print('Kit:',len(kit.objects),'Placements:',len(plan['placements']))
