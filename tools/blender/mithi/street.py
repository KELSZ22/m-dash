"""Street craft. Jeepney faces local -X, tricycle faces local -Y."""
from garden import *

def wheel(m,x,y,z,r):
    with m.at(x,y,z,pitch=90):
        m.lathe(0,0,[(-.15,r*.83),(-.105,r),(.11,r),(.15,r*.83)],'ink',24)
        m.rod((0,0,-.157),(0,0,.157),r*.63,'chrome',18)
        m.rod((0,0,-.17),(0,0,.17),r*.38,'iron',14)
        m.rod((0,0,-.182),(0,0,.182),r*.25,'gold',12)
        for k in range(8):
            a=k*pi/4
            m.rod((r*.48*cos(a),r*.48*sin(a),-.164),(r*.48*cos(a),r*.48*sin(a),.164),r*.069,'dark',6)

def jeep(c):
    m=Mesh()
    b=m.box
    b(.12,0,.605,5.46,1.59,.345,'dark',.15)
    b(.67,0,1.024,4.48,1.856,.77,'silver',.128)
    b(-2.029,0,1.04,1.45,1.285,.61,c,.12)
    b(-2.06,0,1.351,1.409,1.392,.108,'chrome',.111)
    b(-.955,0,1.778,1.2,1.74,.904,'glass',.178)
    b(.58,0,2.267,4.74,2.019,.164,c,.19)
    b(.58,0,2.186,4.81,2.07,.063,'chrome',.147)
    b(.58,0,2.088,4.593,1.937,.184,'gold',.111)
    b(.74,0,1.431,4.221,1.86,.159,'iron')
    b(2.801,0,1.778,.099,1.716,.72,'night')
    for x in [-1.577,2.744]: b(x,0,1.778,.074,.064,.84,'silver')
    for s in (-1,1):
        y=s*.96
        for x in (-2.06,1.91):
            wheel(m,x,s*.869,.455,.455)
            with m.at(x,y,.485,pitch=90):
                for j in range(10):
                    a,beta=j*pi/10,(j+1)*pi/10
                    m.add([(r*cos(t),r*sin(t),z) for z in [-.145,.145] for r in [.494,.573] for t in [a,beta]],
                          [(0,1,3,2),(4,6,7,5),(2,3,7,6),(0,4,5,1)],c)
        b(.704,y,1.234,4.33,.075,.35,c)
        for z in (1.029,1.424,1.872,2.033): b(.69,y,z,4.4,.055,.045,'chrome')
        b(-.167,y,.44,2.43,.281,.095,'chrome')
        for x in [-1.48,-.42,.24,.87,1.5,2.125,2.79]:
            b(x,y,1.786,.075,.079,.862,'silver')
        for j in range(3):
            b(1.151,y,1.532+.11*j,3.249,.033,.032,'chrome')
        with m.at(.674,y*1.048,1.231,0 if s<0 else 180):
            b(0,-.016,0,3.18,.041,.292,'yellow')
            m.text('M I T H I    •    I L A Y A',0,-.049,0,2.82,.174,'ink')
        m.line([(-1.476,y,1.573),(-1.51,y*1.29,1.643),(-1.51,y*1.29,1.877)],.024,'chrome')
        b(-1.51,y*1.29,1.878,.072,.226,.289,'chrome',.034)
        b(.62,y*.856,2.516,4.286,.052,.054,'chrome')
        for x in [-1.44,-.14,1.14,2.69]:
            b(x,y*.856,2.406,.048,.048,.216,'chrome')
            b(x,0,2.363,.049,1.664,.045,'chrome')
        b(-2.561,s*.847,1.078,.396,.475,.373,c,.094)
        for r,x,tint in [(.169,-2.852,'chrome'),(.126,-2.878,'linen')]:
            m.rod((-2.748,s*.847,1.125),(x,s*.847,1.125),r,tint,16)
        for j in range(2):
            m.rod((-1.67,.46*s,2.392+j*.081),(-1.29,.46*s,2.392+j*.081),.058,'chrome')
    b(-2.793,0,1.035,.117,1.218,.756,'silver',.04)
    b(-2.862,0,1.02,.048,1.069,.62,'dark')
    for j in range(-6,7): b(-2.893,j*.08,1.015,.037,.039,.604,'chrome')
    b(-2.89,0,.6,.251,2.22,.167,'chrome',.09)
    b(-3.035,0,.613,.058,.535,.156,'gold')
    for y in (-.52,.52):
        b(-3.006,y,.654,.142,.105,.457,'iron')
        m.rod((-2.848,y,1.433),(-1.662,y,1.433),.026,'chrome')
    with m.at(-1.789,0,2.161,-90):
        b(0,0,0,1.735,.067,.305,'marine')
        m.text('L I W A N A G',0,-.057,0,1.5,.179,'white')
    m.finish('Jeepney '+c,7)

def trike(c):
    m=Mesh()
    b=m.box
    for x,y in [(-.46,-.84),(-.46,.61),(.82,.36)]:
        with m.at(x,y,0,90): wheel(m,0,0,.298,.298)
    m.line([(-.46,-.84,.36),(-.46,-.58,1.11),(-.46,-.08,.45),(-.46,.62,.49)],.061,'iron')
    m.rod((-.82,-.56,1.082),(-.14,-.56,1.082),.034,'chrome')
    m.rod((-.46,-.62,.948),(-.46,-.78,.948),.12,'white',14)
    b(-.46,-.229,.768,.371,.529,.31,c,.162)
    b(-.46,.394,.795,.38,.769,.149,'ink',.143)
    b(.325,.064,.507,.929,1.439,.294,c,.141)
    b(.323,.582,.96,.91,.36,.837,'dark',.086)
    b(.319,-.509,.909,.91,.177,.63,c,.053)
    b(.319,-.494,1.376,.845,.048,.518,'pane')
    b(.021,.067,1.729,1.706,1.707,.125,'iron',.196)
    b(.021,.067,1.678,1.745,1.747,.056,'silver',.171)
    for x in (-.697,-.098,.759):
        for y in (-.568,.762):
            m.rod((x,y,.61),(x,y+.07,1.68),.024,'chrome')
    b(.324,-.61,.928,.701,.034,.26,'white')
    m.text('0 8 2' if c=='gold' else '1 4 7',.324,-.643,.93,.53,.179,'ink')
    m.finish('Tricycle '+c,7)

def produce(c):
    m=Mesh()
    b=m.box
    b(0,0,.412,2.39,.96,.81,'cane')
    for j in range(16): b(-1.109+j*.148,-.488,.423,.121,.074,.777,'narra')
    for i,color in enumerate(['gold','leaf','scarlet','peach']):
        x=(i-1.5)*.59
        b(x,0,.854,.575,.935,.186,'coffee')
        b(x,-.49,.898,.553,.036,.141,'cane')
        for j in range(20):
            bud(m,x+(j%4-1.5)*.126,(j//4-2)*.157,.995+.032*cos(j),.084,color)
    for x in (-1.12,1.12): b(x,0,1.42,.08,.083,2.839,'narra')
    for i in range(13):
        with m.at((i-6)*.21,.53,2.69,pitch=16):
            col='linen' if i%2==1 else c
            b(0,-.71,0,.21,1.721,.059,col)
            b(0,-1.538,-.059,.212,.042,.139,col)
    m.finish('Palengke '+c,7)

def utility():
    m=Mesh()
    b=m.box
    m.lathe(0,0,[(0,.165),(8.87,.106)],'cement',12)
    m.lathe(0,0,[(.11,.172),(.92,.164)],'gold',12)
    for j in range(3): m.lathe(0,0,[(.19+j*.25,.176),(.29+j*.25,.174)],'iron',12)
    for z in (6.96,8.48):
        b(0,0,z,.159,2.45,.123,'iron')
        for y in (-1.06,-.659,.659,1.06):
            m.rod((0,y,z),(0,y,z+.24),.034,'steel')
            for k in range(3): m.rod((0,y,z+.08+k*.052),(0,y,z+.106+k*.052),.085,'coffee')
    m.lathe(.34,0,[(5.509,.244),(6.32,.244),(6.34,.286),(6.39,.286)],'steel')
    for z in (4.41,4.66,5.028,5.31): b(0,0,z,.35,.37,.067,'iron')
    m.line([(0,0,5.08),(0,-.554,5.64),(0,-1.854,5.79)],.041,'steel')
    b(0,-1.879,5.76,.388,.829,.121,'iron',.176)
    b(0,-1.879,5.7,.307,.732,.053,'white',.139)
    m.finish('Poste',7)

def bunting(m,a,b):
    line=cable(m,a,b,.73,.009)
    for i in range(25):
        v=line((i+.5)/25)
        w=line((i+1.17)/25)
        m.add([v,w,(v+w)*.5+Vector((.091,.06+sin(i)*.073,-.44-.074*sin(i)))],[(0,1,2)],
              ['scarlet','yellow','azure','white','aqua','peach'][i%6])

def street():
    for c in ['scarlet','teal']: jeep(c)
    for c in ['gold','azure']: trike(c)
    for c in ['scarlet','sea']: produce(c)
    utility()
    road=group('Kalsada • street',groups[7])
    m=Mesh()
    b=m.box
    b(0,0,-.21,370,350,.23,'asphalt')
    for x1,x2,y,d in [(-44,4.36,9.53,22.57),(7.64,44,9.61,22.13),(-44,44,-19.42,23.32),(-44,44,34.5,23.2)]:
        b((x1+x2)/2,y,-.094,x2-x1,d,.183,'path',.35)
        for s in [-1,1]:
            edge=y+s*d/2
            n=round((x2-x1)/1.21)
            w=(x2-x1)/n
            for j in range(n):
                x=x1+w*(j+.5)
                b(x,edge,-.054,w-.01,.292,.15,'cement' if j%4 else 'grit',.022)
                b(x,edge-s*.814,-.039,w-.013,1.315,.09,'path' if j%3 else 'render')
                if j%6==2:
                    b(x,edge+s*.431,-.09,.81,.381,.021,'iron')
                    for k in range(9): b(x+.079*(k-4),edge+s*.43,-.076,.027,.345,.015,'steel')
            b((x1+x2)/2,edge+s*.356,-.097,x2-x1,.465,.019,'grit')
    for j in range(-10,11):
        b(4.1*j,-4.789,-.099,4.084,5.049,.013,'grit' if j%5==1 else 'asphalt')
    for x in [-16.21,5.41,25.42]:
        m.lathe(x,-4.07,[(-.093,.427),(-.077,.427)],'iron',28)
        m.lathe(x,-4.07,[(-.077,.377),(-.072,.377)],'steel',28)
        for i in range(-4,5):
            b(x,-4.07+i*.073,-.07,.689-.024*i*i,.023,.01,'iron')

    poles=[(-40,-1.45),(-24,-1.45),(-7.08,-1.37),(8.59,-1.04),(23.7,-1.4),(40,-1.49)]
    for x,y in poles: put(road,'Poste',x,y)
    for (x,y),(xx,yy) in zip(poles,poles[1:]):
        for j,z in enumerate([8.72,8.72,8.72,6.99,6.99,5.05,5.08,5.18,4.66,4.82]):
            v=[-1.06,-.66,1.06,-1.06,.66,-.1,.1,0,.11,-.11][j]
            cable(m,(x,y+v,z),(xx,yy+v,z),.53+sin(j*2)*.21+(j%3)*.133,.014 if j<5 else .022)
    for x,y in poles[1:-1]:
        for j in range(2):
            cable(m,(x,y,5.11+j*.09),(x-3,-9.74,5.32+j*.08),.67+j*.164,.015)
    for x,y in [(-17,-.02),(-7.08,-1.37),(17.15,.97)]:
        bunting(m,(x,y,5.86),(x+4.41,-10.1,5.23))
    m.rod((-2.67,-10.1,2.69),(-2.67,-10.1,5.44),.03,'iron')
    bunting(m,(3.21,3.3,5.97),(9.1,7.22,5.47))
    bunting(m,(2.91,11.35,5.27),(9.3,14.8,5.77))
    m.finish('Sidewalks • cables • banderitas',road)
    for prop,x,y,a in [('Jeepney scarlet',-11.45,-3.61,180),('Jeepney teal',17.02,-6.45,1),
                       ('Tricycle gold',-4.38,-2.96,52),('Tricycle azure',5.32,6.48,-18),
                       ('Tricycle gold',12.47,-2.27,61),('Jeepney teal',-3.84,21.65,180),
                       ('Tricycle azure',-20,-6.74,78)]:
        put(road,prop,x,y,-.09,a)
    for x,y,a,c in [(2.46,-8.55,180,'scarlet'),(-17.38,-1.42,2,'sea'),(4.13,3.32,90,'scarlet'),
                     (4.13,6.1,90,'sea'),(9.83,-.54,0,'scarlet'),(-10.54,-8.33,180,'sea')]:
        put(road,'Palengke '+c,x,y,0,a)
    for x,y in [(3.78,.11),(-3.28,-.77),(-5.93,-.71),(8.16,2.54),(8.54,4.94),(-8.72,-7.99),(-12.44,-1.19),(7.45,-8.53),(-1.1,-8.61)]:
        put(road,'Gabi',x,y,.006,x*24,1.54)
        put(road,'Gumamela',x+.47,y-.26,.008,x*11,.87)
    # Low skyline beyond the detailed courtyards.
    m=Mesh()
    b=m.box
    for i in range(60):
        with m.at(turn=i*6):
            x=109+18*sin(i)
            h=10+5*cos(i*2.2)+11*max(0,sin(i*4))
            b(x,0,h/2,9,10,h,'mist' if i%2 else 'haze')
            b(x,0,h+.84,6,7,1.68,'dusk')
            for j in range(1,int(h/3)):
                for k in range(-3,4): b(x+k*1.137,-5.048,j*3,.73,.118,1.63,"dusk")
                b(x,0,j*3,9.26,10.26,.93,'dusk')
                for k in [-4,-2,0,2,4]: b(x-4.64,k,j*3,.27,.42,2.99,'haze')
            if i%3==0:
                m.rod((x,0,h),(x,0,h+5.1),.11,'dusk')
                b(x-1,0,h+1.79,2,3,1.51,'haze')
    m.finish('Distant Manila • silhouettes',9)

street()
