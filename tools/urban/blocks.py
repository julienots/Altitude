"""Generate the downtown blocks, sidewalk props, signs, occlusion and collision map."""
from mesh import *
from curves import rounded_tower
from random import Random
from PIL import Image,ImageDraw,ImageFont,ImageFilter
rng=Random(284)
city=Asset()
profiles=[];walls=[]; trees=[]; benches=[]; lights=[]; lamps=[]; park=[]; bins=[]; cars=[]
facades=[('738d9a','b0bec1'),('b29781','c8ac92'),('626364','c9c0ad'),('43627a','697d89'),('896353','cba48c'),('d2caba','9c9485'),('4b7279','8dabae')]
signs=['M É R I D I E N','CAFÉ  AZUR','HÔTEL  RIVAGE','OCTAVE','MARCHÉ  CENTRAL','V É L O','LES  ARCADES','TERRA   •   BIO','PHARMACIE  +','L U M E N','QUAI  09','STUDIO   K','MONTAIGNE','BISTRO  DU  PORT','N O R D','TECH   /   HUB','LE  KIOSQUE','LA  ROTONDE','LIBRAIRIE','H A L L E S','GALERIE  21','BOULANGERIE','CINÉMA','JARDIN  BLEU','PORT  AZUR','AV. DU PARC','RUE  DU  PHARE','STATION  A','P','BUS','TAXI','30']
colors=['182534','98482e','193f46','33333d','84412b','284e6a','5d3b33','325348','206548','183841','5a3432','191e26','22242a','7f3026','355361','26292f','3e5641','402634','3c3332','213640','1e2732','994d25','953439','203355','165058','16445b','245060','203246','284f8c','303d55','f7bd4c','eee5cd']
img=Image.new('RGB',(2048,1024))
dr=ImageDraw.Draw(img)
for i,title in enumerate(signs):
    xx=i%4*512;yy=i//4*128
    dr.rectangle((xx,yy,xx+511,yy+127),fill='#'+colors[i])
    typ=['Serif','Sans-Bold','SansCondensed','SansCondensed-Bold'][i%4]
    def font(n):
        return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVu'+typ+'.ttf',n)
    size=min(81,int(460*48/font(48).getlength(title)))
    f=font(size)
    dr.text((xx+256,yy+61),title,font=f,anchor='mm',fill='#fff5de' if i<30 else '#1a2330')
    if i%3==0:dr.rectangle((xx+7,yy+7,xx+505,yy+121),outline='#be9a6a',width=3)
img.save(DEST/'signs.png')
def tower(x,z,w,d,n,style):
    color,trim=facades[style];hd=4.7;roof=hd+n*3.23
    walls.append([x,z,w,d,round(roof,3)])
    # Reserve the same sequence of sign names for both construction styles.
    names={};sides=[]
    for dx,dz in ((1,0),(-1,0),(0,1),(0,-1)):
        a=x+dx*w*.5;b=z+dz*d*.5
        if abs(a%64-32)>17. or abs(b%64-32)>17.:
            for i in range(max(1,round((d if dx else w)/13))):
                names[dx,dz,i]=rng.randrange(24)
            sides.append((dx,dz,names[dx,dz,0]))
    if w>25 or (style in (0,3,6) and len(walls)%4!=0):
        profiles.append(rounded_tower(base,sub,x,z,w,n,style,len(walls),sides,colors))
        return
    profiles.append([])
    # Chamfered vertical fluting, heavy cornice and shaded shopping arcade.
    base.box(x,4.46,z,w+.36,.48,d+.36,trim,8,0,False)
    base.box(x,roof-.15,z,w+.32,.37,d+.32,trim,8,0,False)
    base.top(x,roof+.058,z,w+.32,d+.32,'584f48',8)
    base.box(x,roof+.85,z,w*.38,1.67,d*.30,'908d84',8)
    for s in (-1,1):
        for j in range(2):
            sub.box(x+w*.29*s,roof+.55,z+d*(j-.5)*.24,2.24,1.,1.81,'888786',8)
            sub.top(x+w*.29*s,roof+1.06,z+d*(j-.5)*.24,1.67,1.35,'252b32')
        base.box(x,roof+.22,z+s*(d*.5-.12),w,.4,.21,trim)
    if n>15:
        base.box(x,roof+2.25,z,w*.22,1.3,d*.18,'455767',8)
        base.box(x,roof+5,z,.15,9,.15,'788792')
        base.box(x,roof+9.54,z,.23,.27,.23,'ff3b22',6)
        for j in range(3):base.box(x,roof+j*.39,z,w+.54+j*.16,.10,d+.54+j*.16,trim,8)
    if style in (1,4,5):
        for i in range(3,n,4):
            base.box(x,hd+i*3.23,z,w+.42,.32,d+.42,trim,8)
    for dx,dz in ((1,0),(-1,0),(0,1),(0,-1)):
        length=d if dx else w
        a=x+dx*w*.5;b=z+dz*d*.5
        bays=round(length/(2.32 if style in (0,3,6) else 2.98))
        def trimbox(off,y,ww,hh,depth,col,dist=.05,mid=sub,kind=0):
            mid.box(a+dx*dist+dz*off,y,b+dz*dist-dx*off,depth if dx else ww,hh,ww if dx else depth,col,kind)
        base.wall(a,b,hd-.04,length,roof-hd,dx,dz,color,1,style,bays,n)
        base.wall(a,b,.06,length,4.34,dx,dz,'33434c',2,style,round(length/1.94),1)
        for s in [-1,1]:
            trimbox(s*(length*.5-.14),hd+(roof-hd)*.5,.36,roof-hd,.19,trim,.04,base,8)
        step=2 if style in (0,3,6) else 3
        for i in range(step,bays,step):
            trimbox(length*(i/bays-.5),(roof+hd)*.5,.167 if style%3==0 else .33,roof-hd,.25,trim,.04,sub,8)
        for i in range(0,bays+1,2):
            trimbox(length*(i/bays-.5),2.19,.33,4.24,.42,trim,.104,sub,8)
        exterior=(abs(a%64-32)>17. or abs(b%64-32)>17.)
        if not exterior:continue
        for i in range(max(1,round(length/13))):
            off=length*((i+.5)/max(1,round(length/13))-.5)
            name=names[dx,dz,i]
            if dx==1 and -15<a<-10 and 10<b<36:name=1 if i==0 else 13
            trimbox(off,3.8,5.55,1.12,.29,colors[name],.16,base)
            base.wall(a+.32*dx+off*dz,b+.32*dz-off*dx,3.29,5.43,1.03,dx,dz,'ffffff',3,name)
            trimbox(off,3.18,6.32,.15,1.45,colors[name],.56,sub)
            trimbox(off,3.10,6.31,.11,.09,'dbb777',1.25,sub,6)
            trimbox(off,1.57,2.18,2.89,.12,'2c3539',.041)
            sub.wall(a+.115*dx+off*dz,b+.115*dz-off*dx,.15,1.91,2.75,dx,dz,'222831',2,style,2,1)
            for s in [-1.,1.]:
                trimbox(off+.117*s,1.48,.034,.59,.08,'b1a581',.158)
        if style in (1,4,5) and n>=4:
            for i in range(1,min(11,n),2):
                run=length*.52
                trimbox(0,hd+i*3.23,run,.19,1.11,trim,.46)
                trimbox(0,hd+i*3.23+.62,run,.89,.06,'48535d',.99,sub,10)
                trimbox(0,hd+i*3.23+1.09,run,.062,.12,'a6a7a4',.99)

road=Mesh()
road.top(0,0,0,402,402,'eeeeee',4)
city.push('Road',road)
for gx in range(-3,3):
    for gz in range(-3,3):
        x=gx*64+32;z=gz*64+32
        base=Mesh();sub=Mesh()
        base.box(x,.054,z,51.25,.126,51.25,'959386',8,0,False)
        base.top(x,.122,z,50.77,50.77,'ded8cb',5)
        downtown=max(abs(x),abs(z))<=96
        edge=max(abs(x),abs(z))>96
        if (gx,gz) in [(0,-1),(-2,1),(1,-3),(2,1)]:
            # A planted public square leaves a long, clear sightline across the skyline.
            base.top(x,.138,z,38,38,'7a8752',11)
            for sx in [-1,1]:
                for sz in [-1,1]:
                    for i in range(4):
                        trees.append([x+sx*rng.randint(6,17),z+sz*rng.randint(6,17),rng.randint(77,118)/100])
            for i in range(2):
                base.top(x,.145,z,5 if i else 45,45 if i else 5,'e4dace',5)
            park.append([x,z])
        else:
            tall=({(-1,-1):26,(0,-2):32,(1,-1):39,(-2,0):23,(0,1):27,(0,0):15,(-1,-2):16}).get((gx,gz),0)
            if tall or (rng.random()<.30 and (gx,gz)!=(-1,0)):
                tower(x,z,36,36,tall or rng.randint(8,21),rng.choice([0,2,3,6]))
            else:
                for sx in [-1,1]:
                    for sz in [-1,1]:
                        n=rng.randint(3,10 if edge else 16)
                        style=rng.randrange(7)
                        if (gx,gz)==(-1,0) and sx==1:style=1 if sz==-1 else 4;n=7 if sz==-1 else 9
                        tower(x+sx*10.36,z+sz*10.36,18.86,18.86,n,style)
        # Street furniture set back from the kerb, away from zebra crossings.
        for dx,dz in ((1,0),(-1,0),(0,1),(0,-1)):
            for at in [-15.,3.,15.]:
                if abs(x+dx*25)<10 and 9<z-at*dx<28 and dx==1:continue
                if rng.random()>.15:
                    trees.append([x+dx*24.12+at*dz,z+dz*24.12-at*dx,rng.randint(72,109)/100])
            lamps.append([x+dx*24.92-6*dz,z+dz*24.92+6*dx,dx,dz])
            benches.append([x+dx*23.69-10*dz,z+dz*23.69+10*dx,dx,dz])
            bins.append([x+dx*23.96+10*dz,z+dz*23.96-10*dx])
            for at in [-17.,-7.,6.,16.]:
                if rng.random()<.57:
                    cars.append([x+dx*26.97+at*dz,z+dz*26.97-at*dx,-dz,dx,rng.randint(0,9)])
            # Roadside traffic signals on the right of each approaching lane.
            lights.append([x+dx*23.94-dz*24.98,z+dz*23.94+dx*24.98,-dx,-dz])
        city.push('Block%d%d'%(gx+3,gz+3),base)
        if sub.idx:city.push('Detail%d%d'%(gx+3,gz+3),sub)
city.save('district')
# Bake long directional shadows and ambient occlusion into one mobile texture.
N=1536;factor=N/416
cover=Image.new('L',(N,N));ao=Image.new('L',(N,N));sun=ImageDraw.Draw(cover);mask=ImageDraw.Draw(ao)
def coord(x,z):return (round((x+208)*factor),round((z+208)*factor))
for num,(x,z,w,d,h) in enumerate(walls):
    i=x-w/2;j=z-d/2
    rad=profiles[num][0][1] if profiles[num] else 0
    mask.rounded_rectangle([coord(i,j),coord(i+w,j+d)],rad*factor,255)
    a=h*.59;b=h*.75
    sun.polygon([coord(i,j),coord(i+w,j),coord(i+w,j+d),coord(i+w-a,j+d+b),coord(i-a,j+d+b),coord(i-a,j+b)],240)
for x,z,s in trees:
    sun.ellipse([coord(x-4.1*s,z+1.5*s),coord(x-.7*s,z+5.4*s)],146)
    mask.ellipse([coord(x-.9,z-.9),coord(x+.9,z+.9)],212)
Image.merge('RGB',(cover.filter(ImageFilter.GaussianBlur(2)),ao.filter(ImageFilter.GaussianBlur(6)),ao.filter(ImageFilter.GaussianBlur(27)))).save(DEST/'shade.png')
# Rect bounds, prop and static vehicle locations are also used by the simulation.
with (DEST/'map.gd').open('w') as f:
    f.write('extends RefCounted\n# Generated by tools/urban/blocks.py\n')
    for key,rows in [('WALLS',walls),('PROFILES',profiles),('TREES',trees),('LAMPS',lamps),('BENCHES',benches),('BINS',bins),('LIGHTS',lights),('PARKED',cars),('PARKS',park)]:
        f.write('const '+key+'=[\n'+',\n'.join('\t'+json.dumps(row) for row in rows)+'\n]\n')
        print(key,len(rows))

print('Curved buildings',sum(bool(v) for v in profiles))
# Alpha-cut foliage. Seeded twigs carry individual, overlapping pairs of leaves.
leaf_rng=Random(1917)
leaf=Image.new('L',(512,512))
draw=ImageDraw.Draw(leaf)
def branch(x,y,angle,length,level):
    a=angle+leaf_rng.uniform(-.26,.26)
    dx,dz=cos(a),sin(a)
    draw.line((x,y,x+dx*length,y+dz*length),fill=83,width=level+1)
    for k in range(1,6):
        side=1 if k%2 else -1
        u=k*.19
        px=x+dx*length*u;py=y+dz*length*u
        if level>0 and k in [2,3,5]:
            branch(px,py,a+side*leaf_rng.uniform(.28,.92),length*.58,level-1)
        if level<2:
            q=a+side*leaf_rng.uniform(.43,1.31)
            w=leaf_rng.uniform(13,36)
            vx=w*cos(q);vy=w*sin(q)
            shade=leaf_rng.randint(88,251)
            shape=[(px,py),(px+.49*vx-.28*vy,py+.49*vy+.28*vx),(px+vx,py+vy),(px+.45*vx+.23*vy,py+.45*vy-.23*vx)]
            draw.polygon(shape,fill=shade)
            draw.line((px,py,px+vx*.86,py+vy*.86),fill=min(255,shade+30),width=2)
for i in range(16):
    branch(256,256,2.4*i,leaf_rng.uniform(66.,126.),2)
leaf.resize((256,256),Image.Resampling.LANCZOS).save(DEST/'foliage.png')
