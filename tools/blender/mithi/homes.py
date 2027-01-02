"""Fixed house schedule. Hinge points are the centre of each entrance wall."""
from facades import *

floor_h=3.12
houses={}
# Name, frontage, depth, storeys, finish, ridge, sheet, street detail, equipment.
schedule="""
Nena     6.8 8.4 2 butter   gable   sea    Sari-sari    aerial
Bughaw   4.7 7.9 1 powder   saltbox blue   porch        -
Rosas    5.8 9.3 3 guava    flat    clay   bay          tank
Maya     5.1 7.1 2 mint     offset  tin    timber       aerial
Pilar    4.2 6.8 1 blossom  lean    grey   grille       -
Sinag    6.4 8.1 2 bone     ridge   red    veranda      dish
Bituin   5.5 7.2 2 lagoon   flat    sea    screen       wash
Sinta    4.9 7.5 1 ochre    gable   clay   timber       -
Duyan    7.3 9.4 3 powder   ridge   grey   gallery      aerial
Lola     5.3 8.3 2 shell    saltbox red    bay          -
Puno     5.6 7.8 2 moss     lean    fern   veranda      dish
Sikat    5.2 6.6 1 render   offset  tin    porch        -
Ligaya   6.9 8.8 2 blossom  flat    blue   Panaderya    kitchen
Tala     4.6 7.2 2 indigo   gable   tin    timber       -
Amihan   5.4 8.2 2 mint     flat    red    screen       silver
Habagat  6.2 8.7 3 ochre    offset  clay   gallery      dish
Luntian  4.3 6.9 1 lagoon   ridge   sea    grille       -
Agos     5.7 8.3 2 bone     gable   blue   porch        aerial
Ilaw     6.1 7.8 1 butter   saltbox grey   bay          -
Lirio    5.3 8.1 2 guava    flat    grey   timber       kitchen
Paz      4.8 6.5 2 powder   lean    blue   grille       -
Narra    6.5 9.2 3 mint     flat    tin    gallery      wash
Isla     5.7 7.4 2 shell    ridge   sea    veranda      -
Habi     4.4 7.4 1 moss     gable   red    porch        -
Kanto    6.8 8.5 1 mint     ridge   clay   Kusina       -
Alon     5.1 7.8 2 ochre    saltbox tin    bay          -
Perlas   5.9 8.3 2 bone     flat    blue   veranda      tank
Tamis    4.5 7.3 1 guava    offset  grey   timber       -
Lakambini 6.3 8.4 3 render  gable   blue   screen       aerial
Balsa    5.3 7.7 2 lagoon   ridge   fern   bay          -
Likha    5.6 7.5 1 shell    lean    red    grille       -
Hapon    6.1 8.6 2 powder   offset  clay   porch        -
"""

def terrace(col,m,w,d,z,c,gear,i):
    b=m.box
    b(0,d/2,z-.065,w+.17,d+.2,.19,'cement')
    for side in [-1,1]:
        b(side*(w*.5-.062),d*.5,z+.316,.14,d,.65,c)
        b(side*(w*.5-.062),d*.5,z+.661,.18,d+.04,.069,'bone')
    put(col,'Parapet',0,d-.11,z,scale=(w/2.26,1,1))
    put(col,'Rehas '+str(i%3),0,.055,z,scale=(w/3.6,1,1))
    if gear in ('kitchen','tank','silver'):
        put(col,'Roof kitchen',-w/2+1.45,d-2.32,z)
        put(col,'Cistern '+('silver' if gear=='silver' else 'cobalt'),w/2-1.41,d-1.63,z,180)
        put(col,'Utility return',w/2-.48,d-3.05,z,-90)
        put(col,'Split condenser',-w/2+.5,d-2.87,z)
        put(col,'Dish',-w/2+.62,1.51,z,-39)
    if gear in ('wash','kitchen'):
        put(col,'Sampayan',.21,1.66,z,8)
        put(col,'Storage tub',-w*.34,2.52,z,11)
    if gear=='wash':
        with m.at(0,d-.15,z+2.47,pitch=9): sheet(m,w-.19,3.29,'grey')
        for x in [-w/2+.22,w/2-.22]:
            for y,h in [(d-.24,2.42),(d-3.2,1.94)]: b(x,y,z+h*.5,.09,.09,h,'iron')
        put(col,'Split condenser',1,d-1.6,z)
        put(col,'Aerial',-w/2+.21,d-3.18,z)
    for j in range(3):
        put(col,'Gabi' if j%2 else 'Gumamela',w/2-.53-j*.68,.5,z,73*j,1.35-j*.18)

def gallery(col,m,x,y,z,w,style,c,i):
    b=m.box
    depth=1.19 if style!='gallery' else 1.38
    b(x,y-depth/2,z-.094,w,depth+.085,.238,'bone',.174)
    b(x,y-depth/2-.037,z-.128,w+.056,depth+.088,.073,c,.16)
    k=1 if style in ('Sari-sari','veranda') else i%3
    put(col,'Rehas '+str(k),x,y-depth+.083,z+.024,scale=((w-.28)/3.6,1,1))
    for s in (-1,1):
        a=x+s*(w/2-.136)
        put(col,'Rehas 0',a,y-depth/2,z,90,(depth/3.6,1,1))
        b(a,y-depth+.118,z+.54,.196,.21,1.1,c)
        b(a,y-depth+.118,z+1.096,.242,.25,.08,'chalk')
        m.rod((a,y-.075,z-.87),(a,y-depth+.185,z-.206),.053,'iron')
    if style in ('Sari-sari','veranda','gallery'):
        put(col,'Bougainvillea',x+w*.19,y-depth-.026,z+.99,scale=.83)
        put(col,'Gabi',x-w*.32,y-.58,z,scale=1.48)

def build(i,row):
    name,w,d,n,c,style,metal,detail,gear=row.split()
    w,d,n=float(w),float(d),int(n)
    shop=detail in ('Sari-sari','Panaderya','Kusina')
    kind=3 if shop else 2 if detail=='gallery' else 1
    col=group(name,libraries[kind])
    col.asset_mark()
    houses[name]=(col,kind)
    m=Mesh()
    b=m.box
    h=n*floor_h
    s=1 if i%2 else -1
    trim=['teal','marine','coffee','iron'][i%4]
    projection=1.31 if detail in ('bay','timber','porch') else .67
    # A setback leaves a planted front terrace on the upper floor.
    retreat=1.29 if detail in ('screen','veranda') and n>1 else 0
    b(0,d/2,.069,w+.076,d+.071,.425,'stone')
    for level in range(n):
        top=level==n-1
        z=level*floor_h
        y=retreat if top else 0
        color='render' if not level and n>1 and i%3==2 else c
        if detail=='timber' and level: color='narra'
        b(0,(d+y)/2,z+floor_h/2,w,d-y,floor_h,color)
        b(0,(d+y)/2,z+.23,w+.05,d-y+.05,.33,'brick' if i%4==1 else 'cement')
        b(0,(d+y)/2,z+floor_h-.133,w+.132,d-y+.155,.203,'bone')
        if level and detail in ('timber','grille'):
            for j in range(18): b(0,y-.036,z+.33+.143*j,w,.08,.125,'cane' if i%2 else metal)
        # Masonry columns, rear kitchen window and side lights.
        for k in (-1,1):
            for v in [y+.073,d-.073]:
                b(k*(w*.5-.067),v,z+1.546,.212,.243,3.09,'bone' if i%3 else c)
            for j,v in enumerate([y+(d-y)*.256,y+(d-y)*.718]):
                put(col,'Bintana '+str((j+level+i)%6),k*w/2,v,z,k*90,(.68,1,.88))
            put(col,'Bintana '+str((level+i)%6),k*w*.236,d,z,180,(.81,1,1))
        if not level and shop:
            put(col,detail,-.87,0,0)
            put(col,'Pinto 1',2.25,0,0)
            put(col,'Gumamela',1.61,-.43,0,scale=1.16)
            continue
        bay=detail in ('bay','timber') and (level or n==1)
        xx=-s*w*.204
        if bay:
            b(xx,-projection/2,z+1.5,w*.487,projection+.12,3,'cane' if detail=='timber' else c)
            b(xx,-projection/2,z+.13,w*.51,projection+.29,.25,'bone')
            canopy(m,xx,0,z+3.07,w*.54,projection+.38,metal)
            for j in [-1,1]:
                b(xx+j*w*.228,-projection-.045,z+1.51,.124,.15,2.98,trim)
        if not level or detail in ('veranda','gallery','Sari-sari','Panaderya') or y:
            put(col,'Pinto '+str((level+i)%4),s*w*.238,y,z)
        else:
            put(col,'Bintana '+str((i+3)%6),s*w*.238,y,z,scale=(w*.19,1,1))
        put(col,'Bintana '+str((level+i)%6),xx,-projection-.054 if bay else y,z,scale=(w*.196,1,1))
        if level and detail in ('gallery','veranda','Sari-sari','Panaderya','screen'):
            gallery(col,m,0,y,z,w-.075,detail,c,i)
            if top: canopy(m,0,y,z+2.969,w+.15,1.52,metal)
            if detail=='screen':
                for k in range(3): put(col,'Calado screen',xx,y-1.11,z+k*.946,scale=(w*.237,1,1))
        elif not bay:
            if detail=='porch' and level==0:
                b(0,-.722,.092,w-.08,1.55,.191,'tile')
                for k in (-1,1):
                    a=k*(w/2-.29)
                    b(a,-1.21,1.335,.169,.168,2.663,trim)
                    b(a,-1.21,.453,.285,.278,.906,'bone')
                    m.rod((a,-1.21,2),(a-k*.484,-1.21,2.54),.045,trim)
            canopy(m,0,y,z+2.912,w+.13,1.63 if detail=='porch' else .78,metal if level==0 else 'tin')
        if detail=='grille':
            for j in range(10): b(xx-.91+j*.202,-.405,z+1.52,.031,.055,2.27,trim)
    # Drain stacks. Back additions and side AC trays face service courts.
    for sign in [-1,1]:
        x=sign*(w/2-.142)
        m.line([(x,-.19,.21),(x,-.19,h-.44),(x,-.29,h-.19),(x,-.29,h)],.053,'grey')
        for j in range(n*2): b(x,-.106,.52+j*1.48,.15,.245,.051,'steel')
    if n>1:
        put(col,'Split condenser',s*(w/2+.331),d*.487,h-2.86,s*90)
        b(s*(w/2+.306),d*.487,h-2.909,.663,1.25,.09,'cement')
    if detail in ('porch','grille','timber','bay'):
        b(-s*w*.21,d+.537,1.243,w*.5,1.15,2.49,'render')
        with m.at(-s*w*.21,d-.05,2.77,180,10): sheet(m,w*.565,1.48,'grey' if i%2 else metal)
        put(col,'Bintana 1',-s*w*.21,d+1.118,0,180,(.8,1,.86))
    if style=='flat':
        terrace(col,m,w,d,h,c,gear,i)
    else:
        put(col,roof(w,d-retreat,style,metal,c),0,retreat,h)
        if gear=='aerial': put(col,'Aerial',w/2-.16,d*.71,h-.26)
        if gear=='dish': put(col,'Dish',w/2-.26,d*.24,h+.23,38)
    if shop:
        # Wrap the corner with a tiled plinth, vent shades and a painted blade sign.
        with m.at(w/2,d/2,0,90):
            b(0,-.047,.411,d-.27,.102,.69,'pool')
            b(0,-.079,.758,d-.24,.18,.063,'bone')
            for x in [-d*.244,d*.218]:
                b(x,-.148,h-.555,1.89,.386,.114,'chalk')
                for k in [-1,1]:
                    b(x+k*.816,-.094,h-1.438,.084,.186,1.69,trim)
            for k in range(8 if n>1 else 0): b((k-3.5)*.307,-.064,3.355,.245,.156,.146,'brick')
            b(d*.403,-.147,h/2-.01,.089,.225,h-.10,'tin')
        b(w/2+.066,.029,2.99,.42,.119,.093,'iron')
        with m.at(w/2+.215,.056,2.47,90):
            b(-.565,0,.52,1.36,.089,.075,'iron')
            b(-.73,0,.065,.935,.155,.789,trim,.05)
            b(-.73,-.081,.065,.849,.02,.697,'scarlet')
            m.text('BUKAS',-.73,-.107,.083,.77,.214,'linen')
    if not shop:
        put(col,'Gabi',-s*(w*.5-.59),-1.02 if not bay else -1.92,.013,i*13,1.15)
        if i%3==0: put(col,'Gumamela',s*(w*.5-.51),-.77,.026,scale=.94)
    m.finish(name+' • walls and trim',col)

for index,line in enumerate(schedule.strip().splitlines()): build(index,line)

def place(name,x,y,angle=0,far=False):
    col,kind=houses[name]
    return put(9 if far else kind,col,x,y,0,angle)
