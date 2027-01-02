"""Roof equipment and street planting. All prop pivots sit on the ground."""
from studio import Mesh, tau, cos, sin, base
from facades import hut, rail, sheet


def cistern(m,silver=False):
    c,rim = ('chrome','zinc') if silver else ('blue','cobalt')
    for i in range(4):
        with m.at(turn=i*90):
            m.box(-.69,-.69,.54,.1,.1,1.08,'steel')
            m.box(0,-.69,.96,1.52,.12,.15,'rail')
            m.rod((-.68,-.69,.14),(.68,-.69,.88),.041,'steel')
    m.box(0,0,1.08,1.72,1.72,.12,'steel')
    m.turn([(.71,1.14),(.87,1.27),(.87,2.81),(.82,2.96),(.38,3.17),(.27,3.18)],c,24)
    for z in (1.28,1.71,2.48,2.87):
        m.tube(0,0,z,.896,.052,rim,24)
    m.tube(0,0,3.17,.29,.08,rim,20)
    for i in range(10):
        with m.at(turn=i*36):
            m.rod((.37,0,3.16),(.82,0,2.96),.024,rim)
    m.tube(.96,0,0,.047,1.51,'steel')
    m.rod((.96,0,1.51),(.84,0,1.51),.054,'steel')


def condenser(m):
    b = m.box
    for x in [-.46,.46]:
        b(x,0,.07,.16,.82,.14,'steel')
    b(0,0,.64,1.46,.71,1.02,'white',.058)
    b(.46,-.367,.63,.027,.028,.92,'smoke')
    b(.57,-.37,.97,.146,.03,.065,'red')
    m.rod((-.12,-.35,.64),(-.12,-.41,.64),.456,'ink',24)
    for i in range(6):
        a = i*tau/6
        m.rod((-.12,-.426,.64),(-.12+.29*cos(a),-.426,.64+.29*sin(a)),.072,'smoke')
    for i in range(-6,7):
        b(-.12,-.49,.64+i*.064,2*(.45**2-(i*.064)**2)**.5,.023,.018,'tin')
    for i in [-1,1]:
        for j in range(8):
            b(.737*i,0,.32+.085*j,.024,.52,.044,'steel')


def vent(m):
    m.box(0,0,.4,1.29,1.13,.8,'zinc')
    for i in range(7):
        m.box(0,-.59,.14+i*.09,1.12,.12,.046,'ink')
    m.turn([(.36,.8),(.36,1.06),(.58,1.18),(.58,1.22),(.19,1.34)],'chrome')


def plant(m):
    m.turn([(.18,0),(.274,.4),(.306,.41),(.306,.49),(.28,.52)],'clay',12)
    m.tube(0,0,.51,.256,.021,'bark')
    for i in range(17):
        with m.at(0,0,.49,i*137.51):
            h = .42+(i%5)*.146
            r = 1.07-h*.62
            pts = [(0,0,0),(.45*r,-.094,h*.93),(.8*r,-.065,h*.85),
                   (r,0,h*.53),(.8*r,.065,h*.85),(.45*r,.094,h*.93),
                   (.53*r,0,h),(.52*r,0,h*.83)]
            outline = [(j,(j+1)%6,6) for j in range(6)]
            m.add(pts,outline+[((j+1)%6,j,7) for j in range(6)],
                  ['fern','leaf','lime','tip'][i%4])


def tree(m):
    m.turn([(.25,0),(.17,4.58),(.08,6.11)],'bark',8)
    for i in range(11):
        with m.at(z=3.48+i*.2,turn=i*137):
            r = 2.12-.142*i
            m.rod((0,0,0),(r,0,1.76),.088,'bark')
            for j in range(4):
                with m.at(r,0,1.66,turn=90*j):
                    with m.at(.55,0,.24*(j%3)):
                        m.turn([(.11,-.65),(.88,-.35),(1,.14),(.6,.58),(.18,.74)],
                               ['palm','fern','leaf','lime'][(i+j)%4],7)
                    for k in range(7):
                        with m.at(.55,0,.26,k*51):
                            m.add([(0,0,.22),(.68,-.23,.38),(1.43,0,-.37),(.68,.23,.38),
                                   (.72,0,.54),(.68,0,.14)],
                                  [(0,1,4),(1,2,4),(2,3,4),(3,0,4),(1,0,5),(2,1,5),(3,2,5),(0,3,5)],
                                  ['fern','lime','tip','palm'][(i+k)%4])


def dish(m):
    m.tube(0,0,0,.12,.17,'steel')
    m.tube(0,0,.17,.042,.85,'steel')
    with m.at(z=1,pitch=54):
        m.turn([(.08,0),(.38,.07),(.54,.18),(.54,.21),(.36,.12),(.08,.04)],'white',20)
        m.rod((0,-.52,.2),(0,0,.62),.024,'rail')
        m.tube(0,0,.56,.074,.12,'ink')


def laundry(m):
    for x in [-1.75,1.75]:
        m.tube(x,0,0,.034,2.04,'rail',6)
    for j,c in enumerate(['white','mango','rose','sky','linen','indigo']):
        x = (j-2.5)*.57
        z = 1.77+.026*(j-2.5)**2
        m.rod((x-.292,0,z-.026*(j-2.5)),(x+.292,0,z+.026*(j-2.5)),.012,'ink')
        with m.at(x,0,z,pitch=6-j*2):
            for i in range(4):
                m.box((i-1.5)*.109,.015*(i%2),-.38,.115,.024,.76,c)
            if j%3:
                m.box(0,0,-.15,.548,.05,.208,c)
            m.box(0,-.019,-.71,.44,.026,.035,'plaster')


def pipe(m):
    for x in [-1.47,1.47]:
        m.tube(x,0,0,.125,.71,'red')
        m.tube(x,0,.05,.17,.12,'steel')
        m.rod((x,0,.7),(x*.89,0,.87),.13,'red',12)
    m.rod((-1.33,0,.87),(1.33,0,.87),.125,'red',12)
    for x in [-1.23,0,1.23]:
        m.rod((x-.042,0,.87),(x+.042,0,.87),.158,'steel',12)


def crate(m):
    m.box(0,0,.397,1.04,.84,.794,'timber')
    for i in range(4):
        with m.at(turn=i*90):
            w,d = (1.04,.84) if i%2==0 else (.84,1.04)
            for z in [.08,.73]:
                m.box(0,-d/2,z,w,.11,.12,'teak')
            m.rod((-w*.44,-d/2,.11),(w*.44,-d/2,.7),.046,'teak')


def shed(m):
    m.box(0,0,1,2.54,1.86,2,'zinc')
    for i in range(14):
        m.box((i-6.5)*.18,-.95,1,.044,.067,1.98,'tin')
    m.box(-.35,-1,.91,.94,.1,1.82,'timber')
    with m.at(z=2.12):
        sheet(m,2.93,2.26,'rust',7)


def canopy(m):
    m.tube(0,0,0,.047,2.45,'rail')
    for i in range(10):
        with m.at(turn=i*36):
            m.add([(0,0,2.68),(1.4,0,2.21),(1.133,.823,2.21),(0,0,2.55)],
                  [(0,1,2),(3,2,1),(0,3,1),(2,3,0)],'red' if i%2 else 'mango')


def arcade_shade(m):
    for x in [-1.42,1.42]:
        m.box(x,0,.81,.12,.12,1.62,"steel")
    m.box(0,0,1.56,3,.19,.18,"brass")
    with m.at(z=1.75):
        sheet(m,3.24,1.2,"rust",8)


def props():
    parts = dict(Tangke=cistern,Inox=lambda m:cistern(m,True),AC=condenser,Vent=vent,
                 Stairs=hut,Guard=lambda m:rail(m,3.2,'brass'),
                 Coping=lambda m:m.box(0,0,.39,2.6,.36,.78,'cement'),
                 Aerial=lambda m:base.antenna(m,0,0,0),Dish=dish,Halaman=plant,
                 Sampay=laundry,Tubo=pipe,Kahon=crate,Yero=shed,Payong=canopy,Shade=arcade_shade,Tree=tree)
    for key,make in parts.items():
        m = Mesh()
        make(m)
        m.finish(key)
    return list(parts)[:-1]
