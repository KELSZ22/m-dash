"""Reusable architectural bays. Local zero is the wall at finished floor."""
from studio import Mesh, sin, cos, radians


def sheet(m,w,d,color='rust',slope=13):
    """Folded standing ribs with lapped, differently finished repair sheets."""
    with m.at(pitch=slope):
        b = m.box
        b(0,0,-.045,w,d,.08,'rail')
        n = max(1,round(w/.83))
        for i in range(n):
            x = w*((i+.5)/n-.5)
            c = ('zinc' if color in ['tin','rust'] else 'tin') if i%7==2 else color
            b(x,0,0,w/n,d,.027,c)
            for j in range(4):
                b(x+w/n*(j/4-.375),0,.025,.045,d,.034,c)
        b(0,-d/2,-.046,w+.06,.07,.14,'steel')
        b(0,-d/2-.044,-.022,w,.024,.054,'tin')


def awning(m,w,c='rust',d=1.1):
    with m.at(0,-d*.48,-d*.1):
        sheet(m,w,d,c)
    for i in [-1,1]:
        m.rod((i*w*.4,0,-.68),(i*w*.4,-d*.83,-.24),.029,'rail')


def window(m,w=1.64,style=0):
    b = m.box
    b(0,-.036,1.62,w+.2,.11,1.55,'shade')
    b(0,-.10,1.62,w+.09,.08,1.44,'ink')
    n = 3 if w>1.5 else 2
    for i in range(n):
        x = w*((i+.5)/n-.5)
        pane = ['glass','dusk','glow','glass','sky','dusk'][(i+style*2)%6]
        b(x,-.145,1.62,w/n-.045,.024,1.33,pane)
        b(x,-.167,2.09,w/n,.04,.052,'rail')
    b(0,-.155,.88,w+.32,.34,.115,'cement')
    b(0,-.15,2.41,w+.34,.37,.11,'plaster')
    if style%3==0:
        for i in range(8):
            b((i/7-.5)*w,-.225,1.63,.023,.028,1.39,'steel')
        for z in (1.25,1.88):
            b(0,-.235,z,w,.04,.028,'steel')
    elif style%3==1:
        for i in range(5):
            with m.at(0,-.21,1.09+.196*i,pitch=20):
                b(0,0,0,w,.075,.044,'timber')


def door(m,c='marine'):
    b = m.box
    b(0,-.055,1.14,1.18,.16,2.28,'shade')
    b(0,-.15,1.12,1.03,.06,2.19,c)
    for i in range(5):
        b(0,-.20,1.72+i*.084,.79,.05,.046,'ink')
    for x in [-.21,.21]:
        b(x,-.19,.86,.36,.04,1.37,c)
    b(.39,-.23,1,.085,.1,.17,'brass')
    b(0,-.25,.065,1.35,.6,.13,'stone')


def rail(m,w=3,c='rail',h=.96):
    b = m.box
    for z in (.13,h*.57,h):
        b(0,0,z,w,.055,.055,c)
    n = max(1,round(w/1.15))
    for i in range(n+1):
        b(w*(i/n-.5),0,h/2,.055,.062,h,c)


def balcony(m,w=4,c='rail'):
    b = m.box
    b(0,-.63,-.095,w,1.32,.19,'cement')
    b(0,-1.26,-.065,w+.05,.13,.105,'chalk')
    with m.at(y=-1.24):
        rail(m,w-.12,c)
    for s in [-1,1]:
        with m.at(s*(w/2-.06),-.64,turn=90):
            rail(m,1.21,c)
        m.rod((s*w*.42,0,-.83),(s*w*.42,-1.08,-.18),.056,'steel')


def shop(m):
    b = m.box
    b(0,-.065,1.39,5.46,.15,2.78,'marine')
    b(0,-.16,1.54,5.14,.08,2.19,'ink')
    for j in range(3):
        for i in range(16):
            c = ['red','butter','jade','white','ochre','mint'][(i*5+j*2)%6]
            b((i-7.5)*.3,-.26,.93+j*.44,.23,.16,.31,c)
        b(0,-.29,.75+j*.44,5,.38,.06,'teak')
    b(0,-.38,.49,5.5,.56,.98,'tile')
    b(0,-.42,1,5.6,.74,.1,'plaster')
    for i in range(17):
        b((i-8)*.313,-.49,1.75,.022,.035,1.47,'rail')
    for x in [-2.64,2.64]:
        b(x,-.28,1.2,.22,.6,2.4,'jade')
    with m.at(0,-.96,2.49,pitch=11):
        for i in range(13):
            c = 'red' if i%2==0 else 'butter'
            b((i-6)*.46,0,0,.46,1.95,.081,c)
            b((i-6)*.46,-.95,-.105,.46,.052,.23,c)
    b(0,-1.34,3.02,5.68,.21,.78,'chalk')
    b(0,-1.46,3.02,5.56,.042,.61,'wine')
    m.label('Tindahan ni Sela',0,-1.5,3.035,5.22,.68,'butter')


def roof(m,w,d,h,c='cement',open_front=False):
    b = m.box
    b(0,0,h-.182,w+.14,d+.14,.25,'shade')
    nx,ny = round(w/2),round(d/2)
    for i in range(nx):
        for j in range(ny):
            b(w*((i+.5)/nx-.5),d*((j+.5)/ny-.5),h-.046,w/nx,d/ny,.092,'slab')
    for i in range(4):
        width,depth = (d,w) if i%2 else (w,d)
        with m.at(turn=i*90):
            b(0,-depth/2,h-.122,width-.256,.23,.21,'plaster')
            if i==0 and open_front:
                continue
            span = width-.42 if i!=1 else width*.58
            x = (width-.42-span)/2
            b(x,-depth/2+.09,h+.15,span,.18,.326,c)
            b(x,-depth/2+.09,h+.326,span+.03,.234,.054,'plaster')


def gable(m,w,d,h,c='rust',pitch=22):
    rise = d/2*sin(radians(pitch))/cos(radians(pitch))
    with m.at(0,0,h,90,90):
        m.extrude([(-d/2,0),(d/2,0),(0,rise)],-w/2,w/2,'cement')
    for turn in [0,180]:
        with m.at(z=h,turn=turn):
            with m.at(0,-d/4-.12,rise/2+.035):
                sheet(m,w+.34,(d/2+.28)/cos(radians(pitch)),c,pitch)
    m.box(0,0,h+rise+.065,w+.47,.2,.16,'tin')


def hut(m,c='jade'):
    m.box(0,0,1.24,2.85,2.48,2.48,c)
    m.box(0,0,.15,2.92,2.54,.3,'stone')
    for side in [-1,1]:
        with m.at(1.42*side,0,0,90*side):
            m.box(0,-.04,1.84,.94,.12,.66,'steel')
            for j in range(5):
                m.box(0,-.12,1.64+j*.1,.87,.08,.049,'tin')
    m.tube(1.31,1.28,0,.056,2.71,'steel',8)
    with m.at(-.53,-1.24):
        door(m,'teak')
    with m.at(.69,-1.24):
        window(m,.78,1)
    with m.at(z=2.59):
        sheet(m,3.21,2.98,'tin',5)


def components():
    def wall(m):
        m.box(0,.12,1.45,3,.24,2.9,'coral')
        m.box(0,0,.27,3,.12,.54,'stone')
        m.box(0,0,2.86,3,.29,.15,'plaster')
    parts = dict(Wall=wall, Grill=window, Jalousie=lambda m:window(m,1.4,1),
                 Casement=lambda m:window(m,1.9,2), Door=door, Balcony=balcony,
                 Sheet=lambda m:sheet(m,2.6,2.2), Canopy=lambda m:awning(m,3),
                 Gable=lambda m:gable(m,3,3,.1), Trim=lambda m:roof(m,3,2,.33),
                 Annex=hut, Tindahan=shop)
    for key,make in parts.items():
        m = Mesh()
        make(m)
        m.finish(key)
    return list(parts)
