"""Sampayan, roof equipment, garden and cooling."""
from workshop import *

def cable(m,a,b,sag,r=.012,c='ink',count=16):
    def point(t):
        v=Vector(a).lerp(Vector(b),t)
        v.z-=4*t*(1-t)*sag
        return v
    m.line([point(i/count) for i in range(count+1)],r,c)
    return point

def bud(m,x,y,z,r,c):
    m.lathe(x,y,[(z-r*.85,r*.4),(z,r),(z+r*.85,r*.42)],c,6)

def vegetation():
    for flowering in (False,True):
        m=Mesh()
        m.lathe(0,0,[(0,.13),(.25,.18),(.26,.21),(.31,.21),(.32,.16)],'clay' if not flowering else 'pool')
        m.lathe(0,0,[(.31,.16),(.325,.16)],'coffee')
        for i in range(19):
            with m.at(0,0,.32,i*137.5):
                h=.85-i*.028
                l=.16+i*.018
                p=[(l*t,0,h*(1.4*t-.72*t*t)) for t in (0,.25,.5,.75,1)]
                m.rod(p[0],p[1],.008,'palm')
                for s in (-1,1):
                    m.add(p[1:]+[(x,y+s*w,z-.04) for (x,y,z),w in zip(p[1:],[.009,.079,.066,.003])],
                          [(k,k+1,k+5,k+4) for k in range(3)],['leaf','palm','lime','deep'][i%4])
                if flowering and i%2:
                    for j in range(4):
                        bud(m,l+.05*cos(2*j),.06*sin(2*j),h*.7+.036*j,.041,'petal' if j<3 else 'bloom')
        m.finish('Gumamela' if flowering else 'Gabi',8)
    m=Mesh()
    for i in range(27):
        x=(i/26-.5)*1.94
        h=.32+.19*sin(i*4)
        m.rod((x,0,0),(x,-.14,h),.014,'palm')
        for j in range(10):
            p=(x+.085*cos(j*4+i),-.16+.105*sin(i+j*2),h-j*.078)
            bud(m,*p,.079,['palm','leaf','lime','deep'][j%4])
            if j%3==0 or (i+j)%5==0: bud(m,p[0],p[1]-.084,p[2]+.055,.048,['bloom','petal','pink'][i%3])
    m.box(0,0,0,2,.28,.24,'brick')
    m.finish('Bougainvillea',8)

    m=Mesh()
    for i in range(43):
        z=i*7/43
        r=.162-z*.01+.072*max(1-2*z,0)
        m.lathe(.011*z*z,0,[(z,r),(z+.138,r-.01),(z+.166,r+.004)],'bark' if i%4 else 'coffee',10)
    with m.at(.54,0,7):
        for i in range(6): bud(m,.19*cos(i),.19*sin(i),.04,.18,'moss')
        for i in range(23):
            with m.at(turn=i*137.51):
                l=1.16+1.59*sin(.13*i)+.23*cos(i*4)
                h=3.5-.198*i
                def rib(t): return Vector((l*t,.23*sin(pi*t),h*t-2.45*t*t))
                m.line([rib(j/10) for j in range(11)],.028,'leaf',5)
                for j in range(24):
                    t=.09+j*.037
                    for s in (-1,1):
                        a,b=rib(t),rib(t+.054)
                        d=.49*sin(pi*t)**.58*(1+.11*sin(j*6.78+i))
                        v=Vector((.27,s*d,-.44*d-.12*t))
                        m.add([a,b,b+v*.54,a+v*.54,(a+b)*.5+v+Vector((.12,0,-.24))],
                              [(0,1,2,3),(3,2,4)],['palm','leaf','lime','leaf','deep'][(i+int(j%6==1))%5])
    m.finish('Niyog',8)

    m=Mesh()
    m.lathe(0,0,[(0,.26),(1.6,.15),(3,.09)],'bark')
    for k in range(17):
        with m.at(turn=k*137.5):
            h=5.4-.14*k
            x=.24+.1*k
            m.line([(0,0,1.6),(x*.6,0,h-.86),(x,0,h)],.072,'bark')
            for i in range(36):
                t=i*2.4
                px=x+.92*cos(t)*i/36
                py=.82*sin(t)*i/36
                z=h+.28*sin(t*4)
                bud(m,px,py,z,.26,['leaf','palm','deep'][i%3])
                for j in range(4):
                    with m.at(px,py,z+.16,90*j+i*22):
                        m.add([(0,0,0),(.31,-.13,.12),(.58,0,-.035),(.32,.13,.15),(.3,0,.19)],
                              [(0,1,4),(1,2,4),(2,3,4),(3,0,4)],['lime','leaf','palm','leaf'][j])
    m.finish('Manga',8)

def equipment():
    for color in ('cobalt','silver'):
        m=Mesh()
        b=m.box
        for x in [-.49,.49]:
            for y in [-.49,.49]:
                b(x,y,.45,.077,.077,.9,'iron')
                m.rod((x,y,.1),(-x,y,.8),.023,'iron')
                m.rod((x,y,.1),(x,-y,.8),.023,'iron')
        b(0,0,.89,1.23,1.23,.12,'iron')
        m.lathe(0,0,[(.95,.49),(1.03,.61),(2.25,.61),(2.39,.52),(2.52,.25)],color,28)
        m.lathe(0,0,[(2.51,.27),(2.6,.27)],'iron',24)
        for i in range(5):
            z=1.08+i*.28
            m.lathe(0,0,[(z,.605),(z+.018,.638),(z+.066,.638),(z+.078,.605)],color,28)
        m.line([(.52,0,1.2),(.78,0,1.2),(.78,0,.12),(1.1,0,.12),(1.1,0,0)],.041,'tin')
        m.finish('Cistern '+color,6)
    m=Mesh()
    b=m.box
    b(0,0,.45,1.08,.46,.76,'white',.044)
    for x in [-.41,.41]: b(x,0,.06,.084,.58,.12,'iron')
    m.rod((-.12,-.22,.46),(-.12,-.25,.46),.327,'dark',28)
    for i in range(1,10):
        r=i*.033
        m.line([(-.12+r*cos(j*pi/12),-.26,.46+r*sin(j*pi/12)) for j in range(25)],.007,'silver',4)
    for i in range(6):
        m.rod((-.12,-.27,.46),(-.12+.32*cos(i*pi/3),-.27,.46+.32*sin(i*pi/3)),.012,'silver')
        b(.363,-.234,.24+i*.034,.235,.02,.014,'steel')
    b(.36,-.235,.68,.23,.019,.071,'blue')
    m.finish('Split condenser',6)
    m=Mesh()
    m.rod((0,0,0),(0,0,3.6),.034,'steel')
    for z,a in [(3.52,25),(2.84,95)]:
        with m.at(z=z,turn=a):
            m.box(0,0,0,1.54,.036,.035,'iron')
            for i in range(8): m.box(.71-.2*i,0,.022,.019,.38+.074*i,.016,'silver')
    m.finish('Aerial',6)
    m=Mesh()
    m.box(0,0,.054,.46,.46,.108,'cement')
    m.rod((0,0,0),(0,0,.82),.036,'steel')
    with m.at(0,0,.77,pitch=52):
        m.lathe(0,0,[(0,.03),(.04,.23),(.11,.39),(.19,.49),(.206,.49),(.13,.38),(.06,.225),(.026,.03)],'white',28)
        m.rod((0,-.46,.18),(0,0,.63),.018,'iron')
        m.rod((0,0,.54),(0,0,.67),.056,'dark')
    m.finish('Dish',6)
    m=Mesh()
    for x in (-1.86,1.86): m.rod((x,0,0),(x,0,2.19),.029,'steel')
    line=cable(m,(-1.86,0,2.1),(1.86,0,2.1),.17,.009)
    for i,c in enumerate(['white','rose','azure','gold','linen','aqua']):
        p=line(.085+i*.164)
        with m.at(*p,turn=5*sin(i),pitch=6+8*sin(i*4)):
            h=.64+.19*cos(i*3)
            for k in range(9):
                def flap(j,t):
                    return (j*.052-.234,.029*sin(j*2.41+t)+t*t*.16,-h*t+.018*sin(j))
                m.add([flap(j,t) for t in (0,.44,1) for j in (k,k+1)],[(0,1,3,2),(2,3,5,4)],c)
            for s in (-1,1):
                m.box(s*.18,0,0,.035,.055,.102,'cane')
                if i in (0,2,5):
                    with m.at(s*.265,0,-.16,roll=-s*24): m.box(0,0,0,.14,.04,.22,c)
    m.finish('Sampayan',6)
    m=Mesh()
    m.box(0,0,.27,.86,.54,.54,'teal',.065)
    m.box(0,0,.55,.9,.58,.086,'sky',.055)
    for x in (-.29,.29): m.box(x,0,.28,.04,.56,.53,'marine')
    m.finish('Storage tub',6)
    m=Mesh()
    m.line([(0,0,0),(0,0,.38),(.22,0,.58),(2,0,.58),(2.2,0,.38),(2.2,0,0)],.078,'grey',12)
    for x in (.33,1.87):
        m.rod((x,0,.58),(x+.09,0,.58),.103,'silver')
        m.box(x,0,.24,.15,.18,.48,'cement')
    m.finish('Utility return',6)
    m=Mesh()
    m.box(0,0,.37,2.26,.186,.74,'cement')
    m.box(0,0,.74,2.29,.23,.09,'bone')
    m.finish('Parapet',6)

vegetation()
equipment()
