"""Glass rotundas, setback terraces and stepped crowns for Port Azur."""
from math import cos,sin,pi,hypot

def rounded_tower(base,detail,x,z,w,n,style,number,sides,colors):
    large=w>25
    family=(number+int(x))%4
    radius=([12.1,8.0,14.7,6.6] if large else [4.6,6.3,3.8,5.1])[family]
    if (x,z)==(-32,-32):radius=14.85;family=0
    sky=['466c80','92847b','538483','475469'][family]
    trim=['a5b9c3','d8b484','e5dec0','809bac'][family]
    accent=['e9bf77','ede3cb','9ee6e8','f8bb72'][family]
    glass=[3,0,6,3][family]
    segments=7 if large else 4
    # Straight portions join four quarter-cylinders tangentially. Use the
    # analytical outward normals on the curves to avoid faceted highlights.
    def ring(inset,y,project=0.):
        half=w*.5-inset
        r=min(radius,half-.83)
        corners=[(1,1),(1,-1),(-1,-1),(-1,1)]
        out=[]
        for k,(dx,dz) in enumerate(corners):
            for i in range(segments+1):
                a=(k-1+i/segments)*pi*.5
                t=cos(a);s=-sin(a)
                out.append(((x+dx*(half-r)+t*(r+project),y,z+dz*(half-r)+s*(r+project)),(t,0.,s)))
        return out
    def band(inset,y,h,col,kind=0,param=0,floors=1,project=0.,mesh=base):
        rim=ring(inset,y,project)
        u=0
        for i,(b,nb) in enumerate(rim):
            a,na=rim[i-1]
            length=hypot(a[0]-b[0],a[2]-b[2])
            span=max(1,round(length/(1.92 if large else 1.77)))
            mesh.quad(a,b,(b[0],y+h,b[2]),(a[0],y+h,a[2]),col,kind,param,span,floors)
            mesh.norm[-4:]=[na,nb,nb,na]
            mesh.uv[-4:]=[(u,0),(u+span,0),(u+span,floors),(u,floors)]
            u+=span
    def deck(inset,y,overhang,inner,col,mesh=base):
        rim=ring(inset,y,overhang)
        inside=ring(inner,y) if inner!=None else [((x,y,z),None)]*len(rim)
        for i,(p,_) in enumerate(rim):
            mesh.quad(rim[i-1][0],p,inside[i][0],inside[i-1][0],col,8)
    band(0,.06,4.42,'405866',2,glass)
    band(0,4.27,.45,trim,8,project=.2)
    band(0,4.30,.046,accent,6,project=.21)
    # Bronze-framed entrance under a cantilevered canopy, one per street side.
    for dx,dz,name in sides:
        a=x+dx*w*.5;b=z+dz*w*.5
        length=min(5.48,w-2*radius-.32)
        def panel(off,y,ww,hh,depth,dist,col,kind=0):
            detail.box(a+dx*dist+dz*off,y,b+dz*dist-dx*off,depth if dx else ww,hh,ww if dx else depth,col,kind)
        base.wall(a+.12*dx,b+.12*dz,3.31,length, .966,dx,dz,'ffffff',3,name)
        panel(0,3.15,length+.27,.14,1.3,.57,colors[name])
        panel(0,3.11,length+.29,.05,.093,1.22,accent,6)
        for side in (-1,1):
            panel(side*1.22,1.61,.14,2.95,.16,.08,trim)
            panel(side*.18,1.53,.042,.69,.07,.092,accent)
            panel(side*length*.46,1.25,.49,2.26,.34,.15,'304144')
    # Collision data lists the exposed climbing surfaces at each setback.
    cuts=[]
    if large and n>=16:
        if family in (0,2):cuts=[(n-7,1.85),(n-3,4.05)]
        elif family==1:cuts=[(n-5,3.45)]
        else:cuts=[(n-8,2.45),(n-4,4.15),(n-2,5.95)]
    levels=[];inset=0.;start=0
    for end,after in cuts+[(n,None)]:
        y0=4.7+start*3.23;y1=4.7+end*3.23
        levels.append([round(inset,3),round(min(radius,w*.5-inset-.83),3),round(y1+.058,3)])
        band(inset,y0,y1-y0,sky,1,glass,end-start)
        # Recessed floor lines and projecting terrace rails.
        step=(3 if large else 2) if family!=2 else (5 if large else 3)
        for row in range(start+step,end,step):
            y=4.7+row*3.23
            band(inset,y-.13,.19,trim,8,project=.24,mesh=detail)
            if not large:
                deck(inset,y+.05,.51,inset,'575a5c',detail)
                band(inset,y+.05,.66,'335460',10,glass,project=.48,mesh=detail)
                band(inset,y+.70,.048,trim,project=.495,mesh=detail)
        band(inset,y1-.24,.295,trim,8,project=.155)
        deck(inset,y1+.058,.16,after,'6b6864')
        band(inset,y1-.295,.048,accent,6,project=.163)
        if after!=None:
            band(inset,y1+.058,.45,'536169',10,glass,project=.046)
            band(inset,y1+.49,.08,trim,project=.09)
        start=end;inset=after
    roof=4.7+n*3.23
    base.box(x,roof+.85,z,w*.38,1.67,w*.30,'6e777c',8)
    if n>15:
        base.box(x,roof+2.25,z,w*.22,1.30,w*.18,'40535b',8)
        height=8.+(n-16)*.51
        for side in (-1,1):
            base.rod((x+side*2.,roof+2.9,z),(x,roof+height,z),.14,trim,6,.067)
        base.rod((x,roof+2.8,z),(x,roof+height+3,z),.24,'a5b8bf',7,.058)
        base.box(x,roof+height+3.,z,.21,.32,.21,'ff3519',6)
    for k in (-1,1):
        for j in (-1,1):
            a=x+k*.29*w;b=z+j*.12*w
            detail.box(a,roof+.55,b,2.24,1.,1.81,'888786',8)
            detail.top(a,roof+1.06,b,1.67,1.35,'252b32')
    return levels
