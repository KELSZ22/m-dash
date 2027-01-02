"""Six separate designs. Solid entries are local centres and box sizes."""
from studio import Mesh, proxies
from facades import window, awning, door, balcony, rail, shop, roof, gable, sheet, hut

solids = {}


def shell(m,x,y,w,d,levels,c,front=True,back=True):
    h = sum(levels)
    b = m.box
    solids.setdefault(m,[]).append([x,y,h/2,w,d,h])
    with m.at(x,y):
        b(0,0,(h-.07)/2,w,d,h-.07,c)
        b(0,0,.28,w+.05,d+.05,.56,'stone')
        for i in range(4):
            if (not front and i==0) or (not back and i==2):
                continue
            width,depth = (d,w) if i%2 else (w,d)
            with m.at(turn=90*i),m.at(y=-depth/2):
                for s in [-1,1]:
                    b(s*(width/2-.16),-.056,h/2,.26,.13,h,'cement')
                z = 0
                for k,step in enumerate(levels):
                    b(0,-.083,z+step-.17,width-.025,.2,.17,'plaster')
                    if i:
                        n = int(width/2.65)
                        for j in range(n):
                            with m.at((j-(n-1)/2)*width/n,0,z+.12):
                                window(m,1.53,k+j+i)
                                if i==2 and (k+i+j)%3==1:
                                    with m.at(z=2.54):
                                        awning(m,2.05,'rust',.68)
                    z += step
                if i!=2:
                    a = width/2-.37
                    m.tube(a,-.151,.13,.062,h-.14,'steel',8)
                    for k in range(len(levels)):
                        m.tube(a,-.151,k*3+.67,.078,.08,'tin',8)


def house(m):
    shell(m,0,.95,6,6.1,[3.2],'ochre')
    gable(m,6,6.1,3.2,'rust')
    shell(m,-1.37,-3.05,3.25,1.9,[2.86],'plaster',back=False)
    with m.at(-1.37,-4):
        window(m,2.09)
    with m.at(1.23,-2.1):
        door(m,'teak')
    with m.at(0,-3.1,2.98):
        sheet(m,6.39,2.54,'tin',7)
    for x in [.44,2.69]:
        m.box(x,-3.84,1.4,.11,.11,2.8,'timber')
    with m.at(2.68,-3,turn=90):
        rail(m,1.72)


def azotea(m):
    shell(m,0,1.1,8,6.8,[3.1,3.05],'coral')
    with m.at(-1.67,-2.3):
        window(m,2.48,1)
        with m.at(z=3.1):
            balcony(m,4.34)
            with m.at(x=-.98):
                door(m,'marine')
            with m.at(x=.82):
                window(m,1.4)
            with m.at(z=2.68):
                awning(m,4.46,'tin',1.62)
    shell(m,2.36,-3.4,3.28,2.2,[3.1,2.85],'plaster',back=False)
    with m.at(2.36,-4.5):
        door(m)
        with m.at(z=3.1):
            window(m,1.92,2)
    with m.at(2.36,-3.4):
        gable(m,3.28,2.2,5.95,'rust')
    roof_at(m,0,1.1,8,6.8,6.15)
    with m.at(-2.32,2.88,6.15):
        hut(m,'ochre')
    with m.at(1.93,3.2,6.15):
        rail(m)


def roof_at(m,x,y,*args):
    with m.at(x,y):
        roof(m,*args)


def grille(m):
    shell(m,0,0,8,10,[3,3,3],'cement')
    b = m.box
    with m.at(y=-5):
        b(-2.38,-.12,4.5,2.72,.27,9,'jade')
        for k in range(3):
            with m.at(-2.38,-.26,k*3):
                if k==0:
                    door(m,'timber')
                else:
                    window(m,1.86,0)
            with m.at(1.19,0,k*3):
                window(m,3.22,k*3)
                with m.at(z=2.65):
                    awning(m,4.32,'rust' if k==1 else 'tin',.9)
        for j in range(3):
            b(-1.07+j*.19,-.26,4.5,.105,.42,9,'chalk')
    roof(m,8,10,9,'jade',True)
    with m.at(-2.3,2.96,9):
        hut(m,'cement')
    with m.at(-2.13,-4.84,9):
        rail(m,3.18,'brass')
    with m.at(3.8,-2.6,9,90):
        rail(m,3.85)


def market(m):
    shell(m,0,0,8,10,[3.5,3.05,3.05],'plaster')
    with m.at(y=-5):
        with m.at(x=-.75):
            shop(m)
        with m.at(x=2.64):
            door(m,'wine')
        for k in range(2):
            with m.at(z=3.5+3.05*k):
                balcony(m,7.82,'marine')
                with m.at(x=-2.37):
                    window(m,1.97,1)
                with m.at(x=.04):
                    door(m,'timber')
                with m.at(x=2.34):
                    window(m,1.76,2)
        with m.at(z=9.28):
            awning(m,8.1,'rust',1.62)
    roof(m,8,10,9.6,'coral')
    for x in [-3.54,-.24]:
        for y in [1,4.5]:
            height = 2.39+(y-2.75)*.105
            m.box(x,y,9.6+height/2,.1,.1,height,'rail')
    with m.at(-1.9,2.75,12.03):
        sheet(m,4.09,4.17,'rust',6)


def apartments(m):
    shell(m,0,1.15,10,7.7,[3.08]*4,'ochre')
    shell(m,-3.5,-3.85,3,2.3,[3.08]*4+[2.63],'marine',back=False)
    for k in range(4):
        with m.at(-3.5,-5,k*3.08):
            if k:
                window(m,1.6,1)
            else:
                door(m,'teak')
        with m.at(1.5,-2.7,k*3.08):
            for i in [-1,1]:
                with m.at(i*1.68):
                    if k:
                        balcony(m,3.31,'rail')
                    with m.at(x=-.77):
                        door(m,'wine')
                    with m.at(x=.63):
                        window(m,1.16,k+i)
    with m.at(-3.5,-5,12.32):
        window(m,1.64,1)
    with m.at(1.5,-2.7,12.13):
        awning(m,6.84,'tin',1.66)
    roof_at(m,0,1.15,10,7.7,12.32,'ochre')
    roof_at(m,-3.5,-3.85,3,2.3,14.95)
    with m.at(-3.04,2.55,12.32):
        hut(m,'coral')
    for i in range(4):
        m.box(4.3,-4.01,3.08*i+1.54,.26,.26,3.08,'plaster')


def workshop(m):
    shell(m,0,0,12,12,[3.65,3.15],'stone')
    b = m.box
    with m.at(y=-6):
        for x in [-3.02,3.02]:
            b(x,-.14,1.84,5.27,.31,3.68,'steel')
            for j in range(16):
                b(x,-.31,.14+j*.21,4.84,.13,.197,'marine')
            b(x,-.42,3.58,5.34,.21,.23,'brass')
            with m.at(x,0,3.72):
                window(m,4.51,0)
        with m.at(z=4.32):
            awning(m,11.97,'rust',1.55)
    roof(m,12,12,6.8,'stone')
    for y in [0.75,4.09]:
        with m.at(0,y,6.8):
            b(0,0,.52,11.42,3.16,1.04,'zinc')
            for i in range(9):
                b((i-4)*1.24,-1.62,.65,1.15,.09,.59,'sky')
            with m.at(0,0,1.33):
                sheet(m,11.7,3.48,'tin',10)
    for x in [-4,4]:
        with m.at(x,-3.45,6.8):
            b(0,0,.47,1.6,1.27,.94,'tin')
            for i in range(6):
                b(0,-.66,.19+i*.108,1.39,.15,.058,'steel')
            m.tube(0,0,.94,.55,.26,'steel')
            m.turn([(.31,1.18),(.58,1.27),(.58,1.32),(.22,1.46)],'chrome')


def buildings():
    sizes = {}
    for key,make in zip(['Lila','Sampaloc','Rehas','Sela','Pinto','Talyer'],
                        [house,azotea,grille,market,apartments,workshop]):
        m = Mesh()
        make(m)
        m.finish(key)
        sizes[key] = solids[m]
        proxy = Mesh()
        for box in sizes[key]:
            proxy.box(*box,'jade')
        proxy.finish(key+'Proxy',proxies).display_type = 'WIRE'
    return sizes
