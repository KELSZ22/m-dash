"""Mithi • a fixed, hand-placed Blender street scene. Run in background only."""
import sys
from pathlib import Path
sys.dont_write_bytecode=True
sys.path.insert(0,str(Path(__file__).resolve().parent))
from homes import *
from daylight import finalize

# The bend in the east lane opens to a courtyard behind the store.
def row(y,heading,addresses,far=False):
    for address in addresses.split():
        name,x,offset,turn=address.split(':')
        place(name,float(x),y+float(offset),heading+float(turn),far)

row(0,0,'Nena:0:0:0 Bughaw:-5.82:.72:0 Rosas:-11.15:.12:0 Maya:-16.77:-.08:0 Pilar:-21.69:.24:1 Sinag:-27.45:-.43:2 Bituin:-33.72:-.65:2 Sinta:-39.25:-1:3')
row(0,0,'Puno:11.55:.92:-3 Tala:16.97:.84:-3 Perlas:22.51:.21:-2 Lirio:28.32:.28:-1 Ilaw:34.32:.76:0 Habagat:40.84:.5:0')
row(19,180,'Amihan:-.07:.32:0 Habi:-5.28:.08:0 Agos:-10.63:.2:0 Sikat:-16.33:-.99:1 Luntian:-21.44:-.71:2 Duyan:-27.73:.49:1 Isla:-34.64:.83:1 Tamis:-40:.19:1')
row(19,180,'Alon:10.82:.11:4 Narra:17.16:.56:3 Paz:23.15:0:3 Balsa:28.5:.19:1 Lakambini:34.84:.48:1 Likha:41:.33:2')
row(-9.5,180,'Pilar:-.8:0:0 Bituin:-5.92:.11:0 Lola:-11.44:-.35:0 Kanto:-17.76:-.24:0 Habi:-23.85:-.11:0 Hapon:-29.47:.12:-1 Alon:-35.5:.15:-1')
row(-9.5,180,'Ilaw:5.06:.04:-2 Amihan:11.45:-.34:-2 Sinta:17.37:-.22:-2 Duyan:23.88:-.62:-2 Maya:30.58:-.79:-2 Sikat:36.2:-.65:-2')
row(-29,0,'Agos:-1.6:0:0 Puno:-7.8:.47:0 Narra:-14.43:.18:1 Bughaw:-20.4:.24:1 Paz:-25.46:.64:2 Lakambini:-31.42:.11:2')
row(-29,0,'Tala:4.11:.09:0 Rosas:9.76:0:0 Balsa:15.78:.37:0 Sikat:21.44:.56:0 Isla:27.42:.21:0 Lirio:33.65:.55:0')
row(24.6,0,'Ligaya:5.43:.42:-4 Sinag:-1.56:.8:-4 Sinta:-7.72:.84:-3 Balsa:-13.15:.12:-3 Perlas:-19.12:.24:-2 Ilaw:-25.44:.56:-2 Maya:-31.33:-.06:-2 Habi:-36.72:.38:-2')
row(24.6,0,'Maya:11.93:.26:-1 Duyan:18.51:0:0 Pilar:24.51:-.28:0 Tala:29.21:.21:0 Amihan:34.58:.12:0')
row(44,180,'Narra:-1.31:0:1 Bituin:-7.69:0:1 Lola:-13.57:-.44:0 Agos:-19.34:0:0 Lirio:-25.02:.19:0 Tamis:-30.42:0:0')
row(44,180,'Hapon:5.81:.23:0 Alon:11.82:.16:0 Sinag:18.03:.45:0 Sikat:24.22:0:0 Rosas:30.28:0:0')

# Distant blocks are linked from the same compact stock of houses.
for y,angle in [(49,0),(69,180),(75,0),(-35,180)]:
    for j,name in enumerate('Balsa Lirio Habagat Ilaw Hapon Puno Bituin Alon Habi Amihan Rosas Lola Duyan Tala Isla Sikat'.split()):
        place(name,(j-7.5)*6.51+sin(y)*2,y+cos(j),angle+3*sin(j),True)
for x,angle in [(-45,90),(46,-90),(-69,90),(70,-90)]:
    for j,name in enumerate('Lola Pilar Duyan Lirio Balsa Tala Sinag Habi Agos Lakambini Isla Narra Bituin Sikat Rosas Amihan'.split()):
        place(name,x+cos(j),6.88*j-39,angle+2*sin(j),True)

for x,y,r,k in [(-8.26,-1.12,57,1.37),(8.69,1.29,6,1.54),(3.22,11.63,9,1.18),(-17.33,10.22,243,1.49),(-24,-2.07,172,1.38),(17.7,11.21,24,.95),(-13.87,-8.34,261,1.19),(14.54,-8.61,274,1.35),(-4.87,23.3,23,1.6),(9.23,23,13,1.38),(22,21,281,1.53),(-25,17,159,1.03),(1.5,-17.81,44,1.4),(-3,36,43,1.49),(28.44,-1.23,35,1.48)]:
    put(1,'Niyog',x,y,0,r,k)
for x,y,k in [(-20,-1,1.24),(-14.65,9.69,1.31),(7.71,16.4,1.21),(-3.48,10.52,1.01),(19.44,-1.58,1.07),(-10,20.71,1.48),(30,10,1.36),(-28,-8,1.22),(15.39,-17,1.27),(3.04,-8.62,.81),(-37,1,1.16),(35,19,1.36)]:
    put(1,'Manga',x,y,0,x*11,k)
import street

# A neutral ground for the two orthographic facade studies. The camera
# script isolates the actual street instances, so edits carry into both.
m=Mesh()
m.box(0,0,-1.51,62,62,3,'bone')
ground=put(11,m.finish('Elevation ground'))
ground.hide_render=True
ground.hide_set(True)
for name in ('Nena','Rosas','Bughaw','Amihan'):
    next(o for o in groups[houses[name][1]].objects if o.instance_collection==houses[name][0])['elevation']=name

# Finish samples can be enabled separately from the street.
for j,(name,mat) in enumerate(materials.items()):
    swatch=Mesh()
    swatch.box(0,0,.08,.92,.92,.16,name,.045)
    put(12,swatch.finish(mat.name+' • sample'),j%10,j//10)
finalize()
