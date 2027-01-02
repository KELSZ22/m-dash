"""Architectural details, folded sheet assemblies and shop fronts."""
from garden import *

def sheet(m,w,length,c,mend=False):
    # Local origin at high edge. Each sheet has six pressed ribs and a seam.
    count=max(1,round(w/.87))
    for i in range(count):
        span=w/count
        left=-w/2+i*span
        col=('grey' if c=='tin' else 'tin') if mend and i==count-2 else c
        profile=[(left+(j+t)*span/6,z) for j in range(6)
                 for t,z in [(0,0),(.18,.032),(.38,.032),(.56,0)]]+[(left+span,0)]
        n=len(profile)
        m.add([(x,y,z) for y in (-length,0) for x,z in profile],
              [(j,j+1,n+j+1,n+j) for j in range(n-1)],col)
        m.box(left+.012,-length/2,.024,.033,length,.042,col)
        if length>1.8:
            for y in [-length+.21,-.26]:
                for j in (1,4): m.box(left+span*(j+.3)/6,y,.042,.035,.037,.019,'steel')
    m.box(0,-length*.5,-.046,w,length,.089,'coffee')
    m.box(0,-length,-.049,w+.04,.055,.12,c)
    for s in [-1,1]: m.box(s*w*.5,-length*.5,-.027,.064,length,.146,c)

def roof(w,d,style,c,paint):
    name=f'{style} • {c} • {w:.2f} × {d:.2f} • {paint}'
    if name in bpy.data.meshes: return name
    m=Mesh()
    gable=style in ('gable','saltbox')
    span,run=(d,w) if gable else (w,d)
    peak=run*{'gable':0,'saltbox':-.17,'ridge':.087,'lean':.5,'offset':-.21}[style]
    rise=run*{'gable':.235,'saltbox':.19,'ridge':.15,'lean':.139,'offset':.172}[style]
    with m.at(0,d*.5,0,90 if gable else 0):
        with m.at(0,0,0,90,90):
            m.prism([(-run/2,-.07),(run/2,-.07),(peak,rise)],-span/2,span/2,paint)
            if gable:
                for j in range(4):
                    m.box(peak*.53,rise*.41+j*.092,-span/2-.044,.97-.133*j,.055,.102,'coffee')
        for s in (-1,1):
            a=run/2-peak*s
            if a<.01: continue
            angle=degrees(atan2(rise,a))
            length=hypot(rise,a)+(.38 if not gable else .19)
            with m.at(0,peak,rise+.077,0 if s<0 else 180,angle):
                sheet(m,span+(.73 if gable else .32),length,c,style in ('offset','saltbox'))
                m.box(0,-length+.042,-.146,span+.4,.14,.137,'grey')
                for i in range(round(span/.57)):
                    m.box(-span/2+.3+i*.57,-length+.22,-.139,.072,.47,.094,'narra')
        m.box(0,peak,rise+.139,span+(.8 if gable else .4),.23,.11,c)
    if gable:
        peak=-peak  # The ridge was drawn in a frame rotated 90 degrees.
        for side in (-1,1):
            start=(run/2*side,-.376,.01)
            end=(peak,-.376,rise+.019)
            m.rod(start,end,.064,'bone')
            m.rod((run/2*side,-.37,-.06),(peak,-.37,-.06),.049,'narra')
            for j in range(1,6):
                x=peak+(run*side/2-peak)*j/6
                m.box(x,-.358,rise*(1-j/6)*.5,.052,.068,rise*(1-j/6),'narra')
    m.finish(name,4)
    return name

def canopy(m,x,y,z,w,d,c):
    with m.at(x,y,z,pitch=14):
        sheet(m,w,d,c)
        for s in (-1,1):
            xx=s*w*.401
            m.rod((xx,-d+.11,-.075),(xx,-.11,-.49),.023,'iron')

def railing(m,w,variant):
    b=m.box
    b(0,0,.96,w,.073,.076,'narra' if variant==1 else 'iron')
    b(0,0,.14,w,.061,.061,'iron')
    count=round(w/.21)
    for j in range(count+1):
        x=(j/count-.5)*w
        if variant==1:
            m.lathe(x,0,[(.08,.072),(.24,.067),(.36,.036),(.66,.078),(.79,.04),(.89,.067),(.96,.069)],'bone',8)
        else:
            b(x,0,.55,.03,.029,.84,'iron')
            if variant==2 and j<count:
                m.line([(x,0,.52),(x+w/count*.5,0,.8),(x+w/count,0,.52),(x+w/count*.5,0,.24),(x,0,.52)],.014,'iron',4)
    if variant==0:
        for z in (.31,.79): b(0,0,z,w,.036,.036,'iron')

def components():
    for i,c in enumerate(['teal','narra','marine','coffee']):
        m=Mesh()
        b=m.box
        b(0,-.043,1.3,1.2,.12,2.53,'iron')
        b(0,-.116,1.18,1.047,.066,2.137,c)
        for x in [-.35,-.18,0,.18,.35]:
            b(x,-.151,1.18,.019,.019,2,'coffee' if i%2 else 'dark')
        for z in [.35,1.99]: b(0,-.175,z,.94,.05,.09,c)
        for x in [-.39,-.13,.13,.39]: b(x,-.11,2.39,.23,.038,.206,'pane')
        b(.395,-.188,1.08,.081,.08,.29,'gold')
        b(0,-.234,.074,1.34,.59,.147,'tile')
        m.finish('Pinto '+str(i),5)
    for i in range(6):
        m=Mesh()
        b=m.box
        w=1.78
        b(0,-.042,1.643,w+.14,.114,1.57,'iron')
        b(0,-.14,.834,w+.28,.37,.116,'bone')
        b(0,-.107,2.466,w+.24,.245,.09,'chalk')
        for j in range(3):
            x=(j-1)*.58
            b(x,-.107,1.66,.55,.05,1.38,['glass','pane','night','glass','night'][(i+j)%5])
            if i in (1,5):
                for k in range(9):
                    with m.at(x,-.15,1.04+k*.15,pitch=22):
                        b(0,0,0,.546,.044,.116,'narra' if j!=1 and i==1 else 'pane')
            elif i==3:
                for k in range(6):
                    b(x-.23+k*.094,-.149,2.04,.097,.034,.62+sin(k*2)*.11,'linen' if k%2 else 'bone')
            b(x,-.147,2.18,.57,.05,.047,'iron')
        if i in (0,2,4):
            c='white' if i==2 else 'iron'
            for j in range(10):
                b((j-4.5)*.18,-.204,1.635,.021,.045,1.432,c)
            for z in [1.03,1.62,2.21]: b(0,-.219,z,w,.039,.027,c)
            if i==4:
                for j in range(5):
                    x=(j-2)*.36
                    m.line([(x-.18,-.225,1.62),(x,-.225,2.03),(x+.18,-.225,1.62),(x,-.225,1.21),(x-.18,-.225,1.62)],.023,c)
        m.finish('Bintana '+str(i),5)
    for j in range(3):
        m=Mesh()
        railing(m,3.6,j)
        m.finish('Rehas '+str(j),6)
    m=Mesh()
    for i in range(6):
        for j in range(3):
            with m.at((i-2.5)*.32,0,.16+j*.32,roll=45):
                for s in (-1,1):
                    m.box(.1*s,0,0,.04,.13,.24,'chalk')
                    m.box(0,0,.1*s,.2,.13,.04,'chalk')
    m.finish('Calado screen',5)
    m=Mesh()
    m.box(0,1.05,1.06,2.6,2.1,2.12,'lagoon')
    for s in [-1,1]:
        for i in range(17): m.box(s*1.317,.07+i*.122,1.07,.043,.044,2.14,'sea')
    m.box(-.36,-.047,1.02,.96,.11,2.04,'coffee')
    for i in range(6): m.box(.64,-.074,1.34+i*.09,.65,.154,.06,'iron')
    with m.at(0,2.22,2.48,pitch=7): sheet(m,2.94,2.59,'tin')
    with m.at(0,0,0,90,90):
        m.prism([(0,2),(2.1,2),(2.1,2.4),(0,2.14)],-1.3,1.3,'lagoon')
    m.finish('Roof kitchen',6)

def store(name,title,sub,c,trim,accent):
    m=Mesh()
    b=m.box
    b(0,-.051,1.35,4.15,.14,2.67,'coffee')
    b(0,-.139,1.43,3.9,.045,2.1,'ink')
    for j in range(4):
        z=.91+j*.349
        b(0,-.296,z,3.96,.31,.042,'cane')
        for i in range(23):
            x=(i-11)*.168
            h=.214+.064*cos(i*j)
            tint=['scarlet','gold','teal','azure','peach','white','leaf'][(i//3+3*j)%7]
            m.lathe(x,-.282,[(z,.062),(z+h*.69,.062),(z+h*.84,.032),(z+h,.032)],tint,7)
            b(x,-.344,z+h*.44,.096,.019,.078,'linen')
    for i in range(19):
        x=(i-9)*.191
        b(x,-.475,1.54,.021,.026,1.44,'iron')
        for j in range(2+i%4):
            b(x,-.512,2.215-j*.139,.147,.047,.143,['gold','scarlet','aqua','yellow','azure'][(i//2+j//3)%5])
            b(x,-.54,2.23-j*.139,.094,.01,.028,'white')
    for s in (-1,1):
        b(s*2.02,-.306,1.33,.159,.62,2.66,trim)
    b(0,-.385,.452,4.08,.75,.904,'pool')
    b(0,-.483,.928,4.3,1.02,.098,'tile')
    b(0,-.794,.475,2.8,.05,.49,c)
    m.text(sub,0,-.842,.475,2.48,.238,'white')
    b(-.14,-1.19,2.909,4.46,.19,.607,trim)
    b(-.14,-1.312,2.912,4.35,.085,.521,c)
    m.text(title,-.14,-1.373,2.933,3.91,.372,'linen',True)
    with m.at(0,-.19,2.56,pitch=13):
        for k in range(15):
            x=(k-7)*.304
            col='linen' if k%2 else accent
            b(x,-.734,0,.305,1.48,.057,col)
            with m.at(x,-1.458,0,pitch=77):
                m.prism([(-.152,.018),(-.152,-.081)]+[(.152*cos(pi+j*pi/8),-.081+.13*sin(pi+j*pi/8)) for j in range(1,9)]+[(.152,.018)],0,.032,col)
    for x in [-2.14,2.14]:
        m.rod((x,-.5,1.85),(x,-1.59,2.203),.029,'iron')
    m.finish(name,5)

components()
store('Sari-sari','Tindahan ni Nena','S A R I - S A R I   S T O R E','scarlet','butter','gold')
store('Panaderya','Panaderya Ligaya','P A N D E S A L','teal','chalk','sea')
store('Kusina','Kainan sa Kanto','M E R Y E N D A','marine','butter','scarlet')
