"""Immeubles : choix des styles, volumes, façades détaillées (niveau 0) et façades en tuiles (niveau 1), toitures, équipements, collisions."""
import pickle, math, random, numpy as np, shapely, sys, json
from shapely.geometry import Polygon, Point, LineString, box
from shapely.strtree import STRtree
from shapely.ops import unary_union, triangulate
from scipy.spatial import cKDTree
from plan import *
from geo import *
from modules import *
def rgb(h): return [int(h[i:i+2],16)/255 for i in(0,2,4)]
MURS={"centre":["ddd0b4","d8c8a6","e2d8c2","cfc0a0","d9cdb8","e6dcc6"],"butte":["e0b070","d9925e","e8cf96","d8a48c","ecdcb4","c97f5a","e3bd84","d4b8a0","cfd3c4","e9e0cc","dfa66f","c9b48a"],"residence":["ece8df","dcd6c8","c9c4b8","e4dccb","d2d6d6","e9e2d2","bfb5a4"],
"affaires":["b9bcbd","a7a9a8","cfcac0","8d8f92","d9d6cf","a89f92"],"maritime":["f0ebde","e9e4d8","efe0c4","dfe6e4","f2e6d6","e8d3bc"],"docks":["9aa7ad","b7b3a6","7f94a0","a3a69a","c3beb0","6f8a7a"]}
VOLETS=["3f5f6e","5b7f86","4a6b4f","6e8f7c","7a3b30","8a5a3a","9fb4b8","d8d4c6","2f4050","6d7a4a","b8a078","4d4d50","a0522d","37564a","88a0b0","c7b48e"]
DEVANT=["1f3a34","5a1e22","1e2c48","2b2b2d","e8e2d2","7a5a34","37506a","8a2f24","2f4a2c","c9b27a","503a50","dcdcdc","16555a","b0552a","3c3c40","6a7f5a"]
def lin(c): c=np.asarray(c,float); return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
PALB=[rgb(c) for c in VOLETS+DEVANT]
N735=[.735]*3
# tuiles du niveau 1 : clé -> couche ; largeur et hauteur nominales
TILES={}
def tile(key,w=3.2,h=3.2):
    if key not in TILES: TILES[key]=(len(TILES),w,h)
    return TILES[key][0]
CFG={ # hauteur rdc, étage, largeur de travée, variantes
 "haussmann":(4.3,3.35,3.0,[0]),"provencal":(3.3,2.95,2.9,[0,1,2,4]),"brique":(4.3,3.7,3.9,[0,1,3]),"annees70":(3.4,2.85,3.5,[0,1,3,5]),"moderne":(3.9,3.05,3.7,[0,1,2,3]),"artdeco":(4.0,3.15,3.3,[0]),
 "bande":(4.8,3.7,3.2,[0,1]),"grille":(5.0,3.75,3.3,[0,1]),"rideau":(5.2,3.8,3.0,[0]),"lames":(5.2,3.8,2.9,[0]),"industriel":(5.6,4.2,5.0,[0,1])}
SOUCHES=[]
ROOM={"bande":3,"grille":3,"rideau":3,"lames":3,"industriel":3}
def inset(c,d):
    """Décale chaque côté i (c[i]→c[i+1]) vers l'intérieur de d[i] ; contour orienté « normale sortante = (-dz, dx) »."""
    n=len(c); a=np.roll(c,1,0); e=np.roll(c,-1,0)-c; L=np.linalg.norm(e,axis=1); t=e/L[:,None]; nn=np.c_[-t[:,1],t[:,0]]; out=np.empty_like(c)
    for i in range(n):
        j=(i-1)%n; A=np.array([nn[j],nn[i]]); b=np.array([nn[j]@c[i]-d[j],nn[i]@c[i]-d[i]]); det=np.linalg.det(A)
        out[i]=np.linalg.solve(A,b) if abs(det)>.08 else c[i]-nn[i]*d[i]
    return out
def orient(p):
    c=np.array(p.exterior.coords[:-1]) if hasattr(p,"exterior") else np.asarray(p,float); x,z=c[:,0],c[:,1]; A=(x*np.roll(z,-1)-np.roll(x,-1)*z).sum(); return c[::-1].copy() if A>0 else c
def valid(c,ref,k=.12):
    p=Polygon(c); return p.is_valid and p.area>k*Polygon(ref).area and Polygon(ref).buffer(.05).contains(p)
def convex_parts(c):
    p=Polygon(c); 
    if p.area/p.convex_hull.area>.97: return [np.array(p.convex_hull.exterior.coords[:-1])]
    T=[Polygon(t.exterior) for t in shapely.constrained_delaunay_triangles(p).geoms]; ch=True
    while ch:
        ch=False
        for i in range(len(T)):
            for j in range(i+1,len(T)):
                if T[i].boundary.intersection(T[j].boundary).length<.05: continue
                u=T[i].union(T[j])
                if u.geom_type=="Polygon" and u.area/u.convex_hull.area>.985: T[i]=u.convex_hull; T.pop(j); ch=True; break
            if ch: break
    return [np.array(t.exterior.coords[:-1]) for t in T]
class Vol:
    """Un volume : contour, altitude, étages (hauteur, type de travée), nature de chaque côté (rue, cour, mitoyen, aveugle)."""
    def __init__(s,c,y,floors,kinds,cover=None): s.c=c; s.y=y; s.floors=floors; s.kinds=kinds; s.cover=cover or [0.]*len(c); s.top=y+sum(f[0] for f in floors)
class Build:
    def __init__(s,i,style,zone,seed,var): s.id=i; s.style=style; s.zone=zone; s.rng=random.Random(seed); s.var=var; s.vols=[]; s.L0=None; s.hull=[]; s.top=0; s.meta={}
def make_pal(z,style,rng):
    wall=rgb(rng.choice(MURS[z])); k=rng.uniform(.94,1.05); wall=[min(.93,x*k) for x in wall]; vi,di=rng.randrange(16),16+rng.randrange(16)
    if style in("annees70","moderne","bande","artdeco"): vi=rng.choice([1,6,7,13,14,15,11])
    trim=[min(.92,x*.6+.36) for x in wall] if style!="haussmann" else [min(.92,x*1.02) for x in wall]
    ch=rng.choice(["f0ede4","e9e6dc","d9d4c4","4a4c4e","6b5038"]) if style!="moderne" else rng.choice(["3a3c3e","2c2e30","e6e6e4"])
    fer=rng.choice(["232527","2c3032","1d2a26"]) if style not in("annees70",) else rng.choice(["8a8f92","4a5055","d0d0cc"])
    if style in("rideau","lames","bande","grille"): fer=rng.choice(["3a3e42","55595c","8b8f92","2a2d30"]); vi=rng.choice([0,8,11,14])
    toit=rng.choice(["5b6066","666b70","4e5359"]) ; bois=rng.choice(["7a5230","5e3c22","8a6a44","4a3524"])
    return [wall,trim,rgb(ch),PALB[vi],rgb(fer),rgb(rng.choice(["8a867e","77746e","9a958a"])),rgb(toit),[x*(.55+.45*k_) for x,k_ in zip(rgb(bois),(1.,1.12,1.3))],N735,PALB[di]],vi,di
class Maker:
    """Assemble un bâtiment en deux niveaux de détail."""
    def __init__(s,b,pal,vi,di):
        s.b=b; s.seed=(b.id*37+11)%256; s.d=Bat(pal,s.seed); s.f=Bat(pal,s.seed); s.pal=pal; s.vi=vi; s.di=di; s.cell=0
    # --- façade
    def edge(s,V,i,shops,blind_h=0.):
        c=V.c; a,b=c[i],c[(i+1)%len(c)]; d=b-a; L=float(np.hypot(*d))
        if L<.05: return
        t=d/L; n=np.array([-t[1],t[0]]); st=s.b.style; hr,he,bw,_=CFG[st]; k=V.kinds[i]; var=s.b.var; y=V.y
        cut=V.cover[i]  # hauteur masquée par le voisin
        if k=="mitoyen" or L<1.5 or k=="aveugle":
            y0=max(V.y,cut-.4) if k=="mitoyen" else V.y
            if V.top-y0>.05:
                m={"haussmann":"enduit_vieux","provencal":"enduit_vieux","brique":"brique_brune","annees70":"beton_banche","moderne":"enduit","artdeco":"enduit","industriel":"tole"}.get(st,"beton_joint"); p=P_NEUTRE if m=="brique_brune" else P_MUR
                q=[(a[0],y0,a[1]),(b[0],y0,b[1]),(b[0],V.top,b[1]),(a[0],V.top,a[1])]; uv=np.array([(0,-y0),(L,-y0),(L,-V.top),(0,-V.top)])/METRES[m]
                for o in(s.d,s.f): o.quad(q,(n[0],0,n[1]),m,p,[.75,.75,1,1],uv=uv)
            return
        nb=max(1,round(L/bw)); w=L/nb; cen=a+t[None]*((np.arange(nb)+.5)*w)[:,None]; uo=(np.arange(nb)+.5)*w; s.cell+=nb+3; cb=s.cell
        # regroupe les étages de même type pour le niveau 1
        run=[]
        for fi,(h,kind) in enumerate(V.floors):
            if kind=="rdc": s.ground(V,i,a,t,n,L,y,h,k,shops,nb,w,cen,uo); y+=h; continue
            kk="cour" if k=="cour" and kind not in("rideau",) else kind
            if st in("rideau","lames","bande","grille"): kk="etage"
            if st=="annees70" and kind=="loggia" and k=="rue" and nb>1:
                alt=(np.arange(nb)+(i%2))%2==0
                for m,kd in((alt,"loggia"),(~alt,"etage")): s.floor(cen[m],t,uo[m],y,h,w,kd,var,np.arange(nb)[m]+cb,fi)
                s.tiles(a,t,n,L,y,h,nb,cb,fi,[("loggia" if x else "etage") for x in alt],var); y+=h; continue
            if st=="provencal" and k=="rue" and kind=="etage" and nb>1 and fi==1 and s.b.id%3==0:
                m=np.arange(nb)==nb//2
                for q,kd in((m,"porte_fen"),(~m,"etage")): s.floor(cen[q],t,uo[q],y,h,w,kd,var,np.arange(nb)[q]+cb,fi)
            else: s.floor(cen,t,uo,y,h,w,kk,var,np.arange(nb)+cb,fi)
            run.append((kk,h,y,fi)); y+=h
        j=0
        while j<len(run):
            e=j
            while e+1<len(run) and run[e+1][0]==run[j][0] and abs(run[e+1][1]-run[j][1])<.01 and run[e+1][3]==run[e][3]+1: e+=1
            kd,h,yy,fi=run[j]; nf=e-j+1; s.tileq(a,b,n,yy,yy+h*nf,cb,cb+nb,fi,fi+nf,(st,kd,var)); j=e+1
    def tileq(s,a,b,n,y0,y1,u0,u1,v0,v1,key,wh=None,mode=None,palb=None):
        l=tile(key,*(wh or (CFG[key[0]][2] if key[0] in CFG else 3.2,CFG[key[0]][1] if key[0] in CFG else 3.2)))
        s.f.quad([(a[0],y0,a[1]),(b[0],y0,b[1]),(b[0],y1,b[1]),(a[0],y1,a[1])],(n[0],0,n[1]),None,P_MUR,[.85 if y0<9 else 1]*2+[1,1],mode=mode or ROOM.get(key[0],1),uv=[(u0,v0),(u1,v0),(u1,v1),(u0,v1)],lay=l,par=s.vi if palb is None else palb)
    def tiles(s,a,t,n,L,y,h,nb,cb,fi,kinds,var):
        w=L/nb
        for j,kd in enumerate(kinds): s.tileq(a+t*w*j,a+t*w*(j+1),n,y,y+h,cb+j,cb+j+1,fi,fi+1,(s.b.style,kd,var))
    def floor(s,cen,t,uo,y,h,w,kind,var,cells,fi):
        if len(cen)==0: return
        if "pub" in s.b.meta and fi<=1 and kind in("balcon","loggia"): s.b.meta["pub"][1]+=1
        m,A=bay_cached(s.b.style,kind,round(w,3),round(h,3),var); O=np.c_[cen[:,0],np.full(len(cen),y),cen[:,1]]
        s.d.put(m,O,t,uo,y,(cells,fi)); s.d.put(A,O,t,uo,alpha=True)
        if s.b.style in("haussmann","annees70","moderne","artdeco","brique") and A is not None and kind in("balcon","porte_fen"): 
            # le balcon filant reste en relief au niveau 1
            z={"haussmann":.78,"moderne":1.5,"artdeco":1.1}.get(s.b.style)
            if z:
                n=np.array([-t[1],t[0]]); a=cen[0]-t*w/2; b=cen[-1]+t*w/2; q=lambda p,yy:(p[0],yy,p[1])
                s.f.quad([q(a+n*z,y-.16),q(b+n*z,y-.16),q(b+n*z,y+.02),q(a+n*z,y+.02)],(n[0],0,n[1]),"enduit",P_TRIM); s.f.quad([q(a+n*z,y+.02),q(b+n*z,y+.02),q(b,y+.02),q(a,y+.02)],(0,1,0),"enduit",P_TRIM); s.f.quad([q(a,y-.16),q(b,y-.16),q(b+n*z,y-.16),q(a+n*z,y-.16)],(0,-1,0),"enduit",P_TRIM,.5)
                row={"haussmann":"volutes","moderne":"verre","artdeco":"horizontal"}[s.b.style]; y0=y+(.42 if s.b.style=="artdeco" else .02); hh=.62 if s.b.style=="artdeco" else 1.; v0,v1=row_uv(row); LL=np.linalg.norm(b-a)
                s.f.quad([q(a+n*z,y0),q(b+n*z,y0),q(b+n*z,y0+hh),q(a+n*z,y0+hh)],(n[0],0,n[1]),None,P_FER,1,uv=[(0,v1),(LL/4,v1),(LL/4,v0),(0,v0)],alpha=True,lay=row_layer(row))
    def ground(s,V,i,a,t,n,L,y,h,k,shops,nb,w,cen,uo):
        st=s.b.style; r=s.b.rng; units=[]
        if k=="cour": units=[("mur",L/nb)]*nb
        elif st=="industriel": units=[("quai",L/nb) if (j+i)%2==0 else ("mur",L/nb) for j in range(nb)]
        else:
            rest=L; pu=s.b.meta.get("public"); ent=not s.b.meta.get("entree") and L>5.5 and pu in(None,i); dw=2.6 if st in("haussmann","brique") else 2.2
            if ent: rest-=dw; s.b.meta["entree"]=True
            gar=pu is None and L>13 and shops<.6 and r.random()<.5
            if gar: rest-=3.8
            if r.random()<shops or shops>=1:
                m=max(1,round(rest/r.uniform(5.2,7.6))); units=[("shop" if rest>2.6 else "mur",rest/m)]*m
            else: m=max(1,round(rest/bay_w(st))); units=[("mur",rest/m)]*m
            if ent: units.insert((0 if s.b.meta.get("caserne") else len(units)//2) if pu is not None else (r.randrange(len(units)+1) if L>9 else 0),("entree",dw))
            if gar: units.insert(len(units),("garage",3.8))
        x=0.
        for kind,uw in units:
            c=a+t*(x+uw/2); O=(c[0],y,c[1]); var=r.randrange(12); fn={"shop":shop,"mur":rdc_mur,"entree":entree,"garage":garage,"quai":quai}[kind]
            if kind=="mur" and s.b.style=="industriel": var=s.b.var
            m,A=ground_cached(fn,round(uw,3),round(h,3),var,st); s.cell+=1; s.d.put(m,O,t,x+uw/2,y,(s.cell,40)); s.d.put(A,O,t,alpha=True)
            tv=var%8 if kind=="shop" else ((3 if var%4==3 else 0) if kind=="mur" else 0); sk=st if kind!="shop" else {"provencal":"enduit","artdeco":"enduit","moderne":"enduit","haussmann":"haussmann","brique":"brique"}.get(st,"granit")
            nw,nh=(6.2,4.2) if kind=="shop" else ((2.4,4.) if kind=="entree" else ((3.8,4.) if kind=="garage" else ((5.,5.6) if kind=="quai" else (3.,4.))))
            s.tileq(a+t*x,a+t*(x+uw),n,y,y+h,s.cell,s.cell+1,40,41,(kind,sk,tv),(nw,nh),{"shop":4,"quai":3}.get(kind,1),s.di if kind=="shop" else s.vi)
            if kind=="shop":
                if "pub" in s.b.meta: s.b.meta["pub"][0]+=1
                s.sign(c,t,n,y+min(h-.55,3.35)-.68+.05,uw,r,var)
                if A is not None and var%5 in(1,3) and h>3.4:  # le store reste visible de loin
                    s.f.put(A,O,t,alpha=True)
            x+=uw
    def sign(s,c,t,n,y,w,r,var):
        """Enseigne en lettres posées sur le bandeau, parfois enseigne drapeau."""
        k=r.randrange(NSIGN); W=min(w-1.0,3.7); H=W/8
        if W<1.2: return
        l=SIGN0+k//8; v0,v1=(k%8)/8+.003,(k%8+1)/8-.003; o=c+n*.135; a,b=o-t*W/2,o+t*W/2; yc=y+.24
        for q in(s.d,s.f): q.quad([(a[0],yc-H/2,a[1]),(b[0],yc-H/2,b[1]),(b[0],yc+H/2,b[1]),(a[0],yc+H/2,a[1])],(n[0],0,n[1]),None,P_NEUTRE,1,mode=0,uv=[(0,v1),(1,v1),(1,v0),(0,v0)],par=1,alpha=True,lay=l,col=[1,1,1])
        if var%4==2:
            j=r.randrange(16); u0,w0=(j%4)/4+.002,(j//4)/4+.002; p=c+t*(w/2-.35); q0,q1=p+n*.15,p+n*.95; y0=y+.9
            uv=[(u0,w0+.246),(u0+.246,w0+.246),(u0+.246,w0),(u0,w0)]
            for q in(s.d,s.f):
                q.quad([(q0[0],y0,q0[1]),(q1[0],y0,q1[1]),(q1[0],y0+.8,q1[1]),(q0[0],y0+.8,q0[1])],(-t[0],0,-t[1]),None,P_NEUTRE,1,uv=uv,par=1,alpha=True,lay=DRAP,col=[1,1,1])
    # --- moulures continues avec coupes d'onglet
    def sweep(s,V,prof,mat,pal,sel=("rue",),lv=3,ao=1.,y=None,alpha=False):
        c=V.c; n=len(c); ok=[V.kinds[i] in sel for i in range(n)]; y=V.top if y is None else y
        if not any(ok): return
        if prof[0][0]<0 and "mitoyen" not in sel and "aveugle" not in sel: y-=(s.b.id%7)*.005   # corniches de deux immeubles dos à dos jamais dans le même plan
        e=np.roll(c,-1,0)-c; L=np.linalg.norm(e,axis=1); t=e/L[:,None]; nn=np.c_[-t[:,1],t[:,0]]
        off0=nn.copy(); off1=nn.copy()  # décalage unitaire au début et à la fin de chaque côté
        for i in range(n):
            j=(i-1)%n
            if ok[i] and ok[j]:
                m=nn[i]+nn[j]; q=m/max(m@nn[i],.35); off0[i]=q; off1[j]=q
        u=0.
        for (y0,z0),(y1,z1) in zip(prof[:-1],prof[1:]):
            h=math.hypot(y1-y0,z1-z0)
            if h<1e-4: continue
            ny,no=-(z1-z0)/h,(y1-y0)/h; a=ao*(.6 if ny<-.3 else 1.)
            for i in range(n):
                if not ok[i]: continue
                A,B=c[i],c[(i+1)%n]; p=lambda P,o,z,yy:(P[0]+o[0]*z,y+yy,P[1]+o[1]*z); m=METRES[mat]
                pts=[p(A,off0[i],z0,y0),p(B,off1[i],z0,y0),p(B,off1[i],z1,y1),p(A,off0[i],z1,y1)]; uv=np.array([(0,-u),(L[i],-u),(L[i],-u-h),(0,-u-h)])/m
                for bit,o in((1,s.d),(2,s.f)):
                    if lv&bit: o.quad(pts,(nn[i][0]*no,ny,nn[i][1]*no),mat,pal,a,uv=uv)
            u+=h
    def cap(s,c,y,mat,pal,ao=1.,lv=3):
        V,T=tri(Polygon(c)); 
        for bit,o in((1,s.d),(2,s.f)):
            if lv&bit: o.caps=getattr(o,"caps",[]); o.caps.append((np.c_[V[:,0],np.full(len(V),y),V[:,1]],T,mat,o.pal[pal] if isinstance(pal,int) else pal,ao))
    def bx(s,cx,cz,y,sx,sy,sz,ang,mat,pal,lv=1,faces="nsewt",ao=1.,col=None):
        ca,sa=math.cos(ang),math.sin(ang); ax,az=np.array([ca,sa])*sx/2,np.array([-sa,ca])*sz/2; C=np.array([cx,cz]); P=[C-ax-az,C+ax-az,C+ax+az,C-ax+az]; q=lambda p,yy:(p[0],yy,p[1])
        for bit,o in((1,s.d),(2,s.f)):
            if not lv&bit: continue
            for k,(i,j,nr) in dict(n=(1,0,(sa,-ca)),e=(2,1,(ca,sa)),s=(3,2,(-sa,ca)),w=(0,3,(-ca,-sa))).items():
                if k in faces: A,B=P[i],P[j]; o.quad([q(A,y),q(B,y),q(B,y+sy),q(A,y+sy)],(nr[0],0,nr[1]),mat,pal,[ao*.75]*2+[ao]*2,col=col)
            if "t" in faces: o.quad([q(P[0],y+sy),q(P[1],y+sy),q(P[2],y+sy),q(P[3],y+sy)],(0,1,0),mat,pal,ao,col=col)
    def cyl(s,cx,cz,y0,y1,r0,r1,mat,pal,n=8,lv=1,cap=True,col=None):
        a=np.linspace(0,2*np.pi,n+1); C,S=np.cos(a),np.sin(a)
        for bit,o in((1,s.d),(2,s.f)):
            if not lv&bit: continue
            for i in range(n):
                m=(a[i]+a[i+1])/2; o.quad([(cx+C[i+1]*r0,y0,cz+S[i+1]*r0),(cx+C[i]*r0,y0,cz+S[i]*r0),(cx+C[i]*r1,y1,cz+S[i]*r1),(cx+C[i+1]*r1,y1,cz+S[i+1]*r1)],(math.cos(m),(r0-r1)/max(y1-y0,.01),math.sin(m)),mat,pal,[.8,.8,1,1],col=col)
            if cap:
                for i in range(0,n-2,2): o.quad([(cx+C[k%n]*r1,y1,cz+S[k%n]*r1) for k in(0,i+1,i+2,min(i+3,n-1))],(0,1,0),mat,pal,1,col=col)
    # --- toitures
    def roof_flat(s,V,mat="gravillon",par=.95,equip=True):
        c=V.c; rue=[k!="mitoyen" for k in V.kinds]; mp="enduit" if s.b.style in("provencal","artdeco","moderne") else ("brique_brune" if s.b.style=="brique" else ("pierre" if s.b.style=="haussmann" else "beton_joint")); pp=P_NEUTRE if mp=="brique_brune" else P_MUR
        t=.22; allk=("rue","cour","mitoyen","aveugle"); par+=(s.b.id%7)*.006   # couronnements voisins jamais dans le même plan
        s.sweep(V,[(0,0),(par,0)],mp,pp,sel=allk); s.sweep(V,[(par,.05),(par+.06,.05),(par+.06,-t-.04)],"pierre",P_TRIM,sel=allk); s.sweep(V,[(par,0),(par,.05)],"pierre",P_TRIM,sel=allk,lv=1)
        i=inset(c,[t]*len(c))
        for t in(.12,.06,.03):
            if valid(i,c,.3): break
            i=inset(c,[t]*len(c))
        if not valid(i,c,.3): g=np.array(Polygon(c).centroid.coords[0]); i=g+(c-g)*.985   # jamais dans le plan du mur
        # face intérieure de l'acrotère
        n=len(c)
        for k in range(n):
            a,b=i[(k+1)%n],i[k]; d=b-a; L=np.hypot(*d)
            if L<.05: continue
            nr=(-d[1]/L,0,d[0]/L)
            for o in(s.d,s.f): o.quad([(a[0],V.top,a[1]),(b[0],V.top,b[1]),(b[0],V.top+par,b[1]),(a[0],V.top+par,a[1])],nr,mp,pp,[.55,.55,.9,.9])
        if mat=="gravillon":   # revêtements de toiture variés : gravier, étanchéité sombre, membrane claire, dalles, toiture plantée
            mat,ct=s.b.rng.choice([("gravillon",[.60,.58,.54]),("gravillon",[.44,.44,.45]),("beton_use",[.34,.35,.37]),("beton_use",[.40,.36,.34]),("enduit_vieux",[.80,.80,.78]),("dalles_beton",[.66,.62,.56]),("dalles",[.72,.56,.44]),("herbe",[.62,.66,.50])])
        else: ct=P_SOCLE
        s.cap(i,V.top,mat,ct,.92); s.b.roofs.append((Polygon(c),V.top))
        if equip: s.equipment(Polygon(i),V.top)
    def equipment(s,poly,y,dens=1.):
        r=s.b.rng; free=poly.buffer(-1.0); 
        if free.is_empty or free.area<14: return
        r0=poly.minimum_rotated_rectangle; k=np.array(r0.exterior.coords); e=k[1]-k[0]; f=k[2]-k[1]; e=e if np.hypot(*e)>np.hypot(*f) else f; ang=math.atan2(e[1],e[0]); used=[]
        def spot(w,d,m=.5):
            for _ in range(14):
                x0,z0,x1,z1=free.bounds; p=(r.uniform(x0,x1),r.uniform(z0,z1)); q=shapely.affinity.rotate(box(p[0]-w/2-m,p[1]-d/2-m,p[0]+w/2+m,p[1]+d/2+m),ang,use_radians=True)
                if free.contains(q) and not any(q.intersects(u) for u in used): used.append(q); return p
        A=free.area
        if A>90:   # bacs plantés, chemins techniques et pergolas : lisibles du ciel
            for _ in range(1+int(A>260)+int(A>600)):
                w_,d_=r.uniform(4,8),r.uniform(2.4,4.6); p=spot(w_,d_)
                if not p: continue
                g=r.random()
                if g<.45: s.bx(*p,y,w_,.45,d_,ang,"beton_banche",P_TRIM,3); s.bx(*p,y+.45,w_-.3,.10,d_-.3,ang,"garrigue" if r.random()<.5 else "herbe",P_NEUTRE,3,"t")
                elif g<.75: s.bx(*p,y,w_,.10,d_,ang,"bois",P_BOIS,3); [s.bx(p[0]+math.cos(ang)*u,p[1]+math.sin(ang)*u,y+2.35,.09,.12,d_,ang,"peinture",P_FER,3) for u in np.linspace(-w_/2+.1,w_/2-.1,6)]; [s.bx(p[0]+math.cos(ang)*u-math.sin(ang)*v,p[1]+math.sin(ang)*u+math.cos(ang)*v,y+.1,.1,2.25,.1,ang,"peinture",P_FER,1) for u in(-w_/2+.1,w_/2-.1) for v in(-d_/2+.1,d_/2-.1)]
                else: s.bx(*p,y+.3,w_,1.5,d_,ang,"tole",P_NEUTRE,3); s.bx(*p,y+1.8,w_*.8,.12,d_*.8,ang,"rideau",P_FER,3)
        p=spot(3.2,4.4)
        if p:   # édicule d'escalier et sa porte
            s.bx(*p,y,2.6,2.6,3.8,ang,"enduit_vieux",P_MUR,3); s.bx(*p,y+2.6,2.9,.12,4.1,ang,"beton_banche",P_SOCLE,3); q=np.array(p)+np.array([-math.sin(ang),math.cos(ang)])*1.92; s.bx(q[0],q[1],y,.9,2.05,.06,ang,"peinture",P_VOLET,1); s.b.boxes.append((p,y,2.6,2.7,3.8,ang))
        for _ in range(min(7,int(A/45*dens)+1)):   # groupes de climatisation
            p=spot(1.2,.6)
            if not p: break
            nn=r.choice([1,1,2,3]); s.bx(*p,y,1.05,.12,.5,ang,"peinture",P_FER,1)
            for j in range(1): s.bx(p[0],p[1],y+.12,1.0,.85*(1+.0*nn),.42,ang,"peinture",P_TRIM,3); q=np.array(p)+np.array([-math.sin(ang),math.cos(ang)])*.215; s.bx(q[0],q[1],y+.2,.66,.66,.02,ang,"rideau",P_FER,1)
        if A>120:
            p=spot(5,1.2)
            if p:   # gaine de ventilation coudée
                s.bx(*p,y+.35,4.6,.6,.7,ang,"tole",P_NEUTRE,3); q=np.array(p)+np.array([math.cos(ang),math.sin(ang)])*2.; s.bx(q[0],q[1],y,.7,1.7,.7,ang,"tole",P_NEUTRE,3)
                for j in(-1.6,0,1.4): q=np.array(p)+np.array([math.cos(ang),math.sin(ang)])*j; s.bx(q[0],q[1],y,.1,.35,.6,ang,"peinture",P_FER,1)
        for _ in range(2+int(A/60)):   # souches et chapeaux de ventilation
            p=spot(.5,.5,.2)
            if p: s.cyl(*p,y,y+r.uniform(.5,1.1),.13,.13,"tole",P_NEUTRE,6,1); s.cyl(*p,y+1.1,y+1.25,.24,.05,"tole",P_NEUTRE,6,1)
        if r.random()<.35 and A>70:   # panneaux solaires
            for j in range(3):
                p=spot(3.4,1.6,.3)
                if p:
                    ca,sa=math.cos(ang),math.sin(ang); ax,az=np.array([ca,sa])*1.7,np.array([-sa,ca])*.75; C=np.array(p); P=[C-ax+az,C+ax+az,C+ax-az,C-ax-az]; ys=[y+.25,y+.25,y+1.05,y+1.05]
                    s.d.quad([(q[0],h,q[1]) for q,h in zip(P,ys)],(-sa*.45,.85,ca*.45),"peinture",P_FER,1,mode=6,col=[.06,.09,.17]); s.bx(p[0]+sa*.6,p[1]-ca*.6,y,3.2,.95,.05,ang,"peinture",P_FER,1)
        if s.b.style=="brique" and A>60 and r.random()<.55:   # citerne sur pieds
            p=spot(3.4,3.4)
            if p:
                for sx in(-1,1):
                    for sz in(-1,1): s.bx(p[0]+sx*1.05,p[1]+sz*1.05,y,.16,2.6,.16,0,"peinture",P_FER,3)
                s.cyl(*p,y+2.6,y+5.6,1.6,1.6,"bois",P_BOIS,12,3,False); s.cyl(*p,y+5.6,y+6.6,1.75,.08,"tole",P_SOCLE,12,3,False); s.cyl(*p,y+2.5,y+2.62,1.75,1.75,"bois",P_BOIS,12,1); s.b.boxes.append((p,y,3.,6.2,3.,0))
        if r.random()<.5:   # mât d'antenne
            p=spot(.4,.4,.2)
            if p:
                h=r.uniform(2.5,5); s.cyl(*p,y,y+h,.035,.025,"peinture",P_FER,4,1,False)
                for q in(.72,.8,.88,.96): s.bx(p[0],p[1],y+h*q,.7*(1.5-q),.02,.02,ang+.5,"peinture",P_FER,1)
    def dormer(s,p,t,n,y,w=1.25,h=1.75,depth=1.3):
        """Lucarne de mansarde : jouées, fronton, fenêtre."""
        a,b=p-t*w/2,p+t*w/2; q=lambda P,yy:(P[0],yy,P[1]); seed=s.cell; s.cell+=1
        for o in(s.d,s.f):
            o.quad([q(a,y),q(a+t*.16,y),q(a+t*.16,y+h),q(a,y+h)],(n[0],0,n[1]),"pierre",P_TRIM); o.quad([q(b-t*.16,y),q(b,y),q(b,y+h),q(b-t*.16,y+h)],(n[0],0,n[1]),"pierre",P_TRIM); o.quad([q(a+t*.16,y+h-.2),q(b-t*.16,y+h-.2),q(b-t*.16,y+h),q(a+t*.16,y+h)],(n[0],0,n[1]),"pierre",P_TRIM)
            o.quad([q(a+t*.16-n*.1,y),q(b-t*.16-n*.1,y),q(b-t*.16-n*.1,y+h-.2),q(a+t*.16-n*.1,y+h-.2)],(n[0],0,n[1]),None,P_NEUTRE,.8,mode=GLASS,uv=[(seed+.1,60),(seed+.9,60),(seed+.9,60.8),(seed+.1,60.8)],lay=0,par=0)
            for P,sg in((a,-1),(b,1)):
                k=[q(P-n*depth,y),q(P,y),q(P,y+h),q(P-n*depth,y+h)]; o.quad(k if sg>0 else k,(t[0]*sg,0,t[1]*sg),"ardoise",P_TOIT,.85)
            c=p; tp=y+h+.42
            o.quad([q(a-t*.12+n*.12,y+h),q(c+n*.12,tp),q(c-n*depth,tp),q(a-t*.12-n*depth,y+h)],(-t[0]*.45,1,-t[1]*.45),"peinture",P_TOIT); o.quad([q(c+n*.12,tp),q(b+t*.12+n*.12,y+h),q(b+t*.12-n*depth,y+h),q(c-n*depth,tp)],(t[0]*.45,1,t[1]*.45),"peinture",P_TOIT)
            o.quad([q(a-t*.12+n*.1,y+h),q(b+t*.12+n*.1,y+h),q(c+n*.1,tp),q(c+n*.1,tp)],(n[0],0,n[1]),"pierre",P_TRIM)
        s.d.quad([q(p-t*.03-n*.06,y),q(p+t*.03-n*.06,y),q(p+t*.03-n*.06,y+h-.2),q(p-t*.03-n*.06,y+h-.2)],(n[0],0,n[1]),"peinture",P_CHASSIS)
    def chimney(s,p,t,y,n=3,h=1.7):
        if any(math.hypot(p[0]-a,p[1]-b)<1.9 for a,b in SOUCHES): return
        SOUCHES.append((float(p[0]),float(p[1])))
        ang=math.atan2(t[1],t[0]); w=.35+n*.36; s.bx(p[0],p[1],y-1.5,w,h+1.5,.55,ang,"brique_rouge" if s.b.id%2 else "enduit_vieux",P_NEUTRE if s.b.id%2 else P_MUR,3); s.bx(p[0],p[1],y+h,w+.12,.1,.67,ang,"pierre",P_TRIM,1)
        for i in range(n): q=np.array(p)+np.array(t)*(i-(n-1)/2)*.36; s.cyl(q[0],q[1],y+h+.1,y+h+.55,.11,.09,"tuile",P_NEUTRE,6,1)
    def roof_mansard(s,V,h=3.1,run=1.25):
        c=V.c; d=[run if k in("rue","cour") else 0. for k in V.kinds]; i=inset(c,d)
        if not valid(i,c): return s.roof_flat(V)
        n=len(c); top=V.top+h; q=lambda P,yy:(P[0],yy,P[1])
        for k in range(n):
            a,b,a2,b2=c[k],c[(k+1)%n],i[k],i[(k+1)%n]; L=np.hypot(*(b-a)); t=(b-a)/max(L,.01); nr=np.array([-t[1],t[0]])
            if d[k]==0:
                y0=V.top
                for o in(s.d,s.f): o.quad([q(a,y0),q(b,y0),q(b2,top),q(a2,top)],(nr[0],0,nr[1]),"enduit_vieux",P_MUR); o.quad([q(a2+nr*-.35,top+.35),q(b2-nr*.35,top+.35),q(b2,top+.35),q(a2,top+.35)],(0,1,0),"pierre",P_TRIM)
                continue
            for o in(s.d,s.f): o.quad([q(a,V.top+.02),q(b,V.top+.02),q(b2,top),q(a2,top)],(nr[0]*h,run,nr[1]*h),"ardoise",P_TOIT,[.8,.8,1,1])
            nb=max(1,round(L/CFG["haussmann"][2])); w=L/nb
            if L>2.2 and V.kinds[k]=="rue":
                for j in range(nb): s.dormer(a+t*(j+.5)*w-nr*.32,t,nr,V.top+.35)
        s.cap(i,top,"peinture",P_TOIT,.95); s.b.roofs.append((Polygon(i),top)); W=Vol(i,top,[],V.kinds); W.top=top; s.sweep(W,[(-.05,0),(-.05,.12),(.06,.12),(.06,-.1)],"peinture",P_TOIT,("rue","cour"))
        for k in range(n):
            if V.kinds[k]=="mitoyen" and s.b.rng.random()<.8:
                a,b=i[k],i[(k+1)%n]; t=(b-a)/max(np.hypot(*(b-a)),.01); nr=np.array([-t[1],t[0]])
                if np.hypot(*(b-a))>5: s.chimney((a+b)/2-nr*.4+t*s.b.rng.uniform(-1.5,1.5),t,top+.2,s.b.rng.choice([3,4,5]))
        s.equipment(Polygon(i).buffer(-.6),top,.4) if Polygon(i).area>60 else None
        s.b.hullextra.append((i,V.top,top))
    def roof_tiles(s,V,pitch=.36,mat="tuile",eave=.42):
        """Toit de tuiles : deux pans entre mitoyens, sinon croupes."""
        c=V.c; n=len(c); q=lambda P,yy:(P[0],yy,P[1]); par=[k=="mitoyen" for k in V.kinds]; long=[i for i in range(n) if np.hypot(*(c[(i+1)%n]-c[i]))>1.2]; pal=P_NEUTRE if mat=="tuile" else P_TOIT
        def slope(a,b,b2,a2,ya,y2,nr):
            L=np.hypot(*(b-a)); t=(b-a)/L; r=np.hypot(*((a2+b2)/2-(a+b)/2)); m=METRES[mat]; sl=math.hypot(1,pitch)
            f=lambda P,yy:((P-a)@t/m,((P-a)@nr)*sl/m)
            for o in(s.d,s.f): o.quad([q(a,ya),q(b,ya),q(b2,y2),q(a2,y2)],(nr[0]*pitch,1,nr[1]*pitch),mat,pal,[.95,.95,1,1],uv=[f(a,0),f(b,0),f(b2,0),f(a2,0)])
            # débord : sous-face et rive
            s.d.quad([q(a,ya-.10),q(b,ya-.10),q(b,ya),q(a,ya)],(nr[0],0,nr[1]),"tuile",pal,.8); s.d.quad([q(a-nr*(eave+.02),ya-.10),q(b-nr*(eave+.02),ya-.10),q(b,ya-.10),q(a,ya-.10)],(0,-1,0),"bois",P_BOIS,.5)
        if len(long)==4 and n==4:
            L=[np.hypot(*(c[(i+1)%4]-c[i])) for i in range(4)]; g=0 if (par[0] or par[2]) and not(par[1] or par[3]) else (1 if (par[1] or par[3]) else (1 if L[0]+L[2]>L[1]+L[3] else 0))
            # pignons sur les côtés g et g+2
            A,B,C_,D=c[g],c[(g+1)%4],c[(g+2)%4],c[(g+3)%4]; m1,m2=(A+B)/2,(C_+D)/2
            def nrm(a,b): t=(b-a)/np.hypot(*(b-a)); return np.array([-t[1],t[0]])
            nb,nd=nrm(B,C_),nrm(D,A); e1,e2=(0. if par[g] else .25),(0. if par[(g+2)%4] else .25); ng,nh=nrm(A,B),nrm(C_,D); run=max(abs((m1-B)@nb),abs((m1-A)@nd)); rise=run*pitch; y=V.top; yr=y+rise
            slope(B+nb*eave+ng*e1,C_+nb*eave+nh*e2,m2+nh*e2,m1+ng*e1,y-eave*pitch+.02,yr+.02,nb); slope(D+nd*eave+nh*e2,A+nd*eave+ng*e1,m1+ng*e1,m2+nh*e2,y-eave*pitch+.02,yr+.02,nd)
            for a,b,m_,nr in((A,B,m1,ng),(C_,D,m2,nh)):
                for o in(s.d,s.f): o.quad([q(a,y),q(b,y),q(m_,yr),q(m_,yr)],(nr[0],0,nr[1]),"enduit_vieux" if mat=="tuile" else "tole",P_MUR)
            t=(m2-m1)/np.hypot(*(m2-m1)); s.b.ridges.append((np.array([A,B,C_,D]),y,np.array([m1,m2]),yr))
            for k in(0,1):   # faîtage
                pass
            if mat=="tuile":
                for _ in range(s.b.rng.choice([0,1,1,2])): u=s.b.rng.uniform(.2,.8); w=s.b.rng.choice([-1,1]); P=m1+(m2-m1)*u+nb*w*run*.35; s.chimney(P,t,y+rise*.75,s.b.rng.choice([1,2,2]),1.2)
            else:
                for j in range(2): P=m1+(m2-m1)*(.3+.4*j); s.cyl(P[0],P[1],yr-.2,yr+.7,.5,.5,"tole",P_NEUTRE,8,3)
            return
        # croupes
        r=Polygon(c); d=1.; ok=None
        d0=math.sqrt(r.area)*.42
        for f in(1,.85,.7,.55,.42,.3,.2,.12):
            i=inset(c,[0. if p else d0*f for p in par])
            if valid(i,c,.004): ok=(i,d0*f); break
        if ok is None: return s.roof_flat(V)
        i,dd=ok; o_=inset(c,[0. if p else -eave for p in par]); y=V.top; yr=y+dd*pitch
        for k in range(n):
            a,b=c[k],c[(k+1)%n]; L=np.hypot(*(b-a))
            if L<.05: continue
            t=(b-a)/L; nr=np.array([-t[1],t[0]])
            if par[k]:
                for o in(s.d,s.f): o.quad([q(a,y),q(b,y),q(i[(k+1)%n],yr),q(i[k],yr)],(nr[0],0,nr[1]),"enduit_vieux",P_MUR)
            else: slope(o_[k],o_[(k+1)%n],i[(k+1)%n],i[k],y-eave*pitch+.02,yr+.02,nr)
        s.cap(i,yr+.02,"gravillon" if mat=="tuile" else mat,P_SOCLE); s.b.hullextra.append((i,y,yr)); s.b.roofs.append((Polygon(i),yr))
    def finish(s):
        D,F,AD,AF=Mesh(),Mesh(),Mesh(),Mesh(); s.d.out(D); s.f.out(F); s.d.out(AD,True); s.f.out(AF,True)
        for o,M in((s.d,D),(s.f,F)):
            for V,T,mat,col,ao in getattr(o,"caps",[]): M.add(V,(0,1,0),V[:,[0,2]]/METRES[mat],T,col=[*col,ao],cus=(LAYER[mat],0,0,0))
        return D,F,AD,AF
SIGN0,NSIGN,DRAP=3,40,8; PUBLICS=("banque","caserne","commissariat")
_bc={}
def bay_cached(*k):
    if k not in _bc: _bc[k]=bay(*k)
    return _bc[k]
_gc={}
def ground_cached(fn,w,h,var,st):
    k=(fn.__name__,w,h,var,st)
    if k not in _gc: _gc[k]=fn(w,h,var,st)
    return _gc[k]
def bay_w(st): return CFG[st][2]
def pick_style(z,area,rng,inner,bd):
    if inner: return {"butte":"provencal","docks":"industriel","residence":"moderne","maritime":"moderne"}.get(z,"brique" if rng.random()<.5 else "provencal")
    r=rng.random()
    if z=="centre": return "haussmann" if r<.68 else ("artdeco" if r<.80 else ("brique" if r<.9 else "grille"))
    if z=="butte": return "provencal" if r<.86 else ("brique" if r<.96 else "haussmann")
    if z=="residence": return "moderne" if r<.42 else ("annees70" if r<.8 else ("brique" if r<.9 else "artdeco"))
    if z=="maritime": return "artdeco" if r<.42 else ("moderne" if r<.75 else ("annees70" if r<.88 else "haussmann"))
    if z=="docks": return "industriel" if r<.62 else "brique"
    return ["bande","grille","rideau","lames"][int(r*4)]
def assign(P,H):
    out=[]
    for i,l in enumerate(P["B"]):
        z=l["zone"]; rng=random.Random(i*97+5); c=orient(l["poly"].simplify(.08)); e=np.roll(c,-1,0)-c; L=np.hypot(e[:,0],e[:,1]); k=c[L>.35]; c=k if len(k)>=3 and Polygon(k).is_valid and abs(Polygon(k).area/l["poly"].area-1)<.03 else c
        l["c"]=c; st=pick_style(z,l["poly"].area,rng,l.get("inner"),0); var=rng.choice(CFG[st][3])
        hr,he,_,_=CFG[st]; A=l["poly"].area
        n={"centre":rng.choice([4,5,5,5,6]),"butte":rng.choice([1,2,2,2,3,3]),"residence":rng.choice([3,4,5,5,6,7,8]),"maritime":rng.choice([4,5,6,7,8,9]),"docks":rng.choice([0,0,1]) if st=="industriel" else rng.choice([3,4,5]),"affaires":rng.choice([6,8,9,11,13])}[z]
        if l.get("inner"): n=rng.choice([0,1,1,2]) if st!="moderne" else rng.choice([2,3,3])
        if A<85 and z!="butte": n=min(n,3)
        if l.get("belt") and z=="residence": n=rng.choice([4,5,7,9,11])
        ro=l.get("role")
        if ro: st,n={"banque":("haussmann",3),"caserne":("brique",3),"commissariat":("grille",5),"noe":("provencal",3)}[ro]; var=CFG[st][3][0]; hr,he,_,_=CFG[st]
        if z=="affaires" and not ro and not l.get("inner") and A>420 and rng.random()<.42: l["tour"]=rng.choice([15,18,21,24,28,33])
        l.update(style=st,var=var,n=n,rng=rng,hr=hr,he=he)
        ed=P["blockq"][l["block"]]
        mid=(c+np.roll(c,-1,0))/2; out.append(l)
    # altitude de base et nature des côtés
    B=P["B"]; tree=STRtree([l["poly"] for l in B])
    for l in B:
        c=l["c"]; e=np.roll(c,-1,0)-c; L=np.hypot(e[:,0],e[:,1]); t=e/np.maximum(L,.01)[:,None]; nn=np.c_[-t[:,1],t[:,0]]; mid=c+e/2; q=P["blockq"][l["block"]]; kinds=[]; nb=[]
        for i in range(len(c)):
            p=Point(mid[i]+nn[i]*.45); hit=[j for j in tree.query(p,predicate="intersects") if B[j] is not l]
            if hit: kinds.append("mitoyen"); nb.append(hit[0]); continue
            nb.append(-1); kinds.append("rue" if q.exterior.distance(Point(mid[i]))<(3.4 if l["zone"] in("residence","docks","affaires") else .8) and not l.get("inner") else "cour")
        l["kinds"]=kinds; l["nb"]=nb; s=[i for i,k in enumerate(kinds) if k=="rue"]
        S=np.vstack([c[i]+e[i]*u for i in s for u in(0,.5,1)]) if s else c
        l["y"]=float(H(S).max())+SW; f=l["ch"]; l["gmin"]=float(min(f(c).min(),H(S).min()))-.6; l["top"]=l["y"]+l["hr"]+l["n"]*l["he"]
        if l.get("inner"): l["y"]=float(f(c).max())+.05; l["top"]=l["y"]+l["hr"]+l["n"]*l["he"]
def build(l,i):
    if l.get("tour"): import reperes; return reperes.tour_lot(l,i)
    st=l["style"]; r=l["rng"]; b=Build(i,st,l["zone"],i*31+3,l["var"]); b.roofs=[];b.boxes=[];b.hullextra=[];b.ridges=[]; pal,vi,di=make_pal(l["zone"],st,r); m=Maker(b,pal,vi,di); c=l["c"]; n=l["n"]; hr,he=l["hr"],l["he"]; z=l["zone"]
    cover=[B_[j]["top"] if j>=0 else 0. for j in l["nb"]]
    fl=[(hr,"rdc")]
    setb=st in("moderne","artdeco") and n>=4 and r.random()<.7
    for f in range(n):
        k="etage"
        if st=="haussmann": k="balcon" if f in(1,n-1) else "etage"
        elif st=="annees70": k="loggia"
        elif st=="moderne": k="balcon" if (f+(l["var"]%2))%2==0 or l["var"]==2 else "etage"
        elif st=="artdeco": k="porte_fen" if f%2 else "etage"
        if l.get("role") in("caserne","commissariat"): k="etage"   # pas de balcon devant l'enseigne
        fl.append((he,k))
    shops={"centre":.92,"butte":.33,"residence":.28,"maritime":.85,"affaires":.6,"docks":.15}[z]
    if l.get("inner"): shops=0
    V=Vol(c,l["y"],fl if not setb else fl[:-1],l["kinds"],cover)
    if l.get("role") in PUBLICS:   # façade publique : ni commerce ni garage, l'entrée au milieu du plus long côté sur rue
        shops=0; m.b.meta["public"]=max((i for i,q in enumerate(l["kinds"]) if q=="rue"),key=lambda i:np.hypot(*(c[(i+1)%len(c)]-c[i]))); m.b.meta["pub"]=[0,0]; m.b.meta["caserne"]=l["role"]=="caserne"   # caserne : entrée au bout, les portes rouges occupent le milieu
    for e in range(len(c)): m.edge(V,e,shops)
    if l.get("role"): import reperes; reperes.service(m,l,V)
    # soubassement jusqu'au sol le plus bas
    if l["y"]-l["gmin"]>.05: m.sweep(Vol(c,l["y"],[],l["kinds"]),[(l["gmin"]-l["y"],.03),(-.02,.03),(0,0)],"moellon" if st in("provencal",) else "granit",P_NEUTRE if st=="provencal" else P_SOCLE,("rue","cour","aveugle","mitoyen"),y=l["y"],ao=.8)
    fc=("rue","cour")
    if st=="haussmann": m.sweep(V,[(-.5,0),(-.45,.08),(-.3,.12),(-.22,.3),(-.05,.5),(.05,.52),(.05,0)],"pierre",P_TRIM); y1=V.y+hr; m.sweep(V,[(-.32,0),(-.3,.06),(-.12,.1),(-.05,.2),(0,.2),(0,0)],"pierre",P_TRIM,y=y1)
    if st=="provencal":
        m.sweep(V,[(-.3,0),(-.3,.1),(-.2,.1),(-.2,.2),(-.1,.2),(-.1,.3),(0,.3)],"tuile",P_NEUTRE,fc,lv=1,ao=.75)
        for e,k in enumerate(l["kinds"]):   # gouttière et descente
            if k!="rue": continue
            a,bb=c[e],c[(e+1)%len(c)]; L=np.hypot(*(bb-a))
            if L<4: continue
            t=(bb-a)/L; nr=np.array([-t[1],t[0]]); p=a+t*.22+nr*.09; m.cyl(p[0],p[1],V.y+.1,V.top-.1,.05,.05,"tole",P_NEUTRE,6,1,False)
    if st=="brique": m.sweep(V,[(-.6,0),(-.6,.1),(-.45,.1),(-.45,.2),(-.25,.2),(-.2,.34),(0,.36),(0,0)],"brique_rouge" if l["var"]%2==0 else "brique_brune",P_NEUTRE)
    if st=="artdeco": m.sweep(V,[(-.1,0),(-.1,.22),(.1,.26),(.1,0)],"enduit",P_TRIM,fc)
    if st in("bande","grille","rideau","lames"): m.sweep(V,[(-.05,0),(-.05,.12),(.25,.12),(.25,0)],"peinture",P_FER,fc); m.sweep(V,[(-.28,0),(-.28,.7),(-.06,.75),(-.06,0)],"peinture",P_FER,("rue",),y=V.y+hr)
    b.vols.append(V)
    if setb:
        d=[(2.4 if k=="rue" else (1.2 if k=="cour" else 0.)) for k in l["kinds"]]; i2=inset(c,d)
        if valid(i2,c,.3):
            m.roof_flat(V,"dalles_beton",.95,False); W=Vol(i2,V.top,[fl[-1][:1]+("etage",)],l["kinds"],cover)
            for e in range(len(i2)): m.edge(W,e,0)
            m.sweep(W,[(-.12,0),(-.12,.6),(.08,.62),(.08,0)],"enduit",P_TRIM,fc); m.roof_flat(W,"gravillon",.35); b.vols.append(W)
        else: m.roof_flat(V)
    elif st=="haussmann": m.roof_mansard(V)
    elif st=="provencal": m.roof_tiles(V)
    elif st=="industriel" and len(c)==4: m.roof_tiles(V,.16,"tole",.3)
    else: m.roof_flat(V)
    # échelles de secours sur la brique
    if st=="brique" and n>=2 and l.get("role") not in PUBLICS:
        for e,k in enumerate(l["kinds"]):
            a,bb=c[e],c[(e+1)%len(c)]; L=np.hypot(*(bb-a))
            if k!="rue" or L<8 or r.random()<.45: continue
            fire_escape(m,a,bb,V.y+hr,he,n); break
    # climatiseurs muraux côté cour, antennes paraboliques
    for e,k in enumerate(l["kinds"]):
        a,bb=c[e],c[(e+1)%len(c)]; L=np.hypot(*(bb-a))
        if k=="cour" and L>4 and z!="affaires" and n>0:
            t=(bb-a)/L; nr=np.array([-t[1],t[0]]); nbb=max(1,round(L/CFG[st][2])); w=L/nbb
            for j in range(nbb):
                for f in range(n):
                    if r.random()<.22: p=a+t*((j+.5)*w+.95 if w>2.6 else (j+.5)*w)+nr*.28; m.bx(p[0],p[1],V.y+hr+f*he+.25,.8,.6,.3,math.atan2(t[1],t[0]),"peinture",P_TRIM,1); q=p+nr*.155; m.bx(q[0],q[1],V.y+hr+f*he+.3,.5,.5,.02,math.atan2(t[1],t[0]),"rideau",P_FER,1)
    b.top=max([v.top for v in b.vols]+[y1 for _,_,y1 in b.hullextra]+[r_[3] for r_ in b.ridges])
    return b,m.finish()
def fire_escape(m,a,b,y0,he,n):
    if "pub" in m.b.meta: m.b.meta["pub"][1]+=1
    L=np.hypot(*(b-a)); t=(b-a)/L; nr=np.array([-t[1],t[0]]); w=4.6; s0=max(.5,L/2-w/2); d=1.15; q=lambda s,z,y:((a+t*s+nr*z)[0],y,(a+t*s+nr*z)[1]); v0,v1=row_uv("caillebotis"); g0,g1=row_uv("barreaux"); e0,e1=row_uv("echelle"); fer=P_FER
    for f in range(n):
        y=y0+f*he-.05
        for o in(m.d,m.f):
            o.quad([q(s0,.1,y),q(s0+w,.1,y),q(s0+w,d,y),q(s0,d,y)],(0,1,0),None,fer,1,uv=[(0,v0),(w/4,v0),(w/4,v1),(0,v1)],alpha=True,lay=row_layer("caillebotis"))
            o.quad([q(s0,d,y),q(s0+w,d,y),q(s0+w,d,y+1),q(s0,d,y+1)],(nr[0],0,nr[1]),None,fer,1,uv=[(0,g1),(w/4,g1),(w/4,g0),(0,g0)],alpha=True,lay=row_layer("barreaux"))
        m.d.quad([q(s0,.1,y-.12),q(s0+w,.1,y-.12),q(s0+w,.1,y),q(s0,.1,y)],(nr[0],0,nr[1]),"peinture",fer); m.d.quad([q(s0,d,y-.12),q(s0+w,d,y-.12),q(s0+w,d,y),q(s0,d,y)],(nr[0],0,nr[1]),"peinture",fer)
        for s1,sg in((s0,-1),(s0+w,1)): m.d.quad([q(s1,.1,y),q(s1,d,y),q(s1,d,y+1),q(s1,.1,y+1)],(t[0]*sg,0,t[1]*sg),None,fer,1,uv=[(0,g1),(d/4,g1),(d/4,g0),(0,g0)],alpha=True,lay=row_layer("barreaux"))
        if f<n-1:
            fl=f%2; x0,x1=(s0+.5,s0+w-.6) if not fl else (s0+w-.6,s0+.5)
            for o in(m.d,m.f): o.quad([q(x0,.35,y),q(x0,.95,y),q(x1,.95,y+he),q(x1,.35,y+he)],(-t[0]*.6*(1 if x1>x0 else -1),.7,-t[1]*.6*(1 if x1>x0 else -1)),None,fer,1,uv=[(0,e1),(0,e0),(1.3,e0),(1.3,e1)],alpha=True,lay=row_layer("echelle"))
if __name__=="__main__":
    import time; T0=time.time(); sys.modules["batiments"]=sys.modules["__main__"]
    P=pickle.load(open(TMP+"/plan.pkl","rb")); E=P["E"]; H=HeightField(E); allb=P["blocks"]+P["belts"]; P["blockq"]=[]; chs=[]
    qs={}
    for c in P["courts"]: qs[id(c["poly"])]=c.get("q") or c["poly"]
    cts={}
    for bi,bk in enumerate(allb):
        m=[c for c in P["courts"] if c["poly"].equals(bk)]; P["blockq"].append((m[0].get("q") if m and m[0].get("q") is not None else bk)); cts[bi]=None
    def court_height(poly):
        r=shapely.segmentize(poly.exterior,4); c=np.array(r.coords); h=H(c)+SW; t=cKDTree(c)
        def f(q): q=np.atleast_2d(q); d,i=t.query(q,k=min(12,len(c))); w=1/(d+.02)**3; return (h[i]*w).sum(1)/w.sum(1)
        return f
    B_=P["B"]
    for l in B_:
        k=l["block"]; cts[k]=cts[k] or court_height(allb[k]); l["ch"]=cts[k]
    import reperes
    reperes.choisir(P); assign(P,H)
    extra=reperes.lots(P,H)            # tours et repères sur mesure
    pk=Pack(TMP+"/bat"); F1={}; A1={}; info=[]; tot=0; mx=0
    def emit(i,b,meshes,c):
        global tot,mx
        D,F,AD,AF=meshes; o=np.array([float(np.mean(c[:,0])),b.y0,float(np.mean(c[:,1]))]); sec=sector(o[0],o[2]); g=f"{sec[0]}_{sec[1]}"; dA,fA,aA,aF=D.arrays(),F.arrays(),AD.arrays(),AF.arrays()
        def unique(A):    # une face ne se dessine qu'une fois
            if A is None: return A
            q=np.round(A["p"][A["t"]]*500).astype(np.int64); o_=np.lexsort((q[...,2],q[...,1],q[...,0]),axis=1); q=np.take_along_axis(q,o_[...,None],1).reshape(len(q),9); nn=np.round(A["n"][A["t"][:,0]]).astype(np.int64); _,k_=np.unique(np.c_[q,nn],axis=0,return_index=True); A=dict(A); A["t"]=A["t"][np.sort(k_)]; return A
        dA,fA,aA,aF=unique(dA),unique(fA),unique(aA),unique(aF)
        for A in(dA,fA):    # seuils et marches au ras du trottoir : relevés de 12 mm pour ne jamais partager son plan
            if A is not None: q=(np.abs(A["p"][:,1]-b.y0)<.008)&(A["n"][:,1]>.99); A["p"]=A["p"].copy(); A["p"][q,1]+=.012
        t=len(dA["t"])+(len(aA["t"]) if aA else 0); tot+=t; mx=max(mx,t); pk.add("d_"+g,f"{i}_o",dA,o); pk.add("d_"+g,f"{i}_a",aA,o)
        for M,A in((F1,fA),(A1,aF)):
            if A is None: continue
            A=dict(A); A["uv2"]=np.tile([[i%64,i//64]],(len(A["p"]),1)).astype(float); m=M.setdefault(sec,Mesh()); m.p.append(A["p"]);m.n.append(A["n"]);m.uv.append(A["uv"]);m.uv2.append(A["uv2"]);m.c.append(A["c"]);m.k.append(A["k"]);m.t.append(A["t"]+m.count);m.count+=len(A["p"])
        hulls=[]
        for v in b.vols:
            top=v.top+(.95 if v is b.vols[-1] and b.style not in("haussmann","provencal") else 0)
            for q in convex_parts(v.c): hulls.append(dict(c=q.round(3).tolist(),y0=round(v.y if v is not b.vols[0] else b.gmin,3),y1=round(v.top,3)))
        for q,y0,y1 in b.hullextra:
            for k in convex_parts(q): hulls.append(dict(c=k.round(3).tolist(),y0=round(y0-1,3),y1=round(y1,3)))
        for q,y0,rg,yr in b.ridges: hulls.append(dict(c=q.round(3).tolist(),y0=round(y0-.5,3),y1=round(y0,3),r=rg.round(3).tolist(),yr=round(yr,3)))
        for p,y,sx,sy,sz,a in b.boxes: hulls.append(dict(b=[round(float(x),3) for x in(p[0],y+sy/2,p[1],sx,sy,sz,a)]))
        info.append(dict(id=i,x=round(o[0],2),z=round(o[2],2),y=round(b.y0,2),top=round(b.top,2),r=round(float(np.hypot(*(c-o[[0,2]]).T).max()),1),s=g,style=b.style,zone=b.zone,hulls=hulls,foot=c.round(2).tolist(),nom=b.meta.get("nom",""),tri=t,**({"public":b.meta["pub"]} if "pub" in b.meta else {})))
    for i,l in enumerate(B_):
        b,ms=build(l,i); b.y0=l["y"]; b.gmin=l["gmin"]; emit(i,b,ms,l["c"])
        if i%200==0: print(i,round(time.time()-T0,1),flush=True)
    for k,(b,ms,c) in enumerate(extra): emit(len(B_)+k,b,ms,c)
    for M,g in((F1,"m"),(A1,"ma")):
        for sec,m in M.items():
            for h,a in zip((g,g+"p"),scinde(m.arrays(),1.05) if g=="m" else (m.arrays(),None)):
                if a is not None: pk.add(h,f"{sec[0]}_{sec[1]}",a,((sec[0]+.5)*CELL,6,(sec[1]+.5)*CELL))
    import reperes; json.dump(reperes.LIEUX,open(TMP+"/lieux.json","w"),ensure_ascii=False,indent=1); reperes.degager()
    pk.close(); json.dump(info,open(TMP+"/bat_info.json","w")); json.dump([[float(x) for x in lin(np.array(c))] for c in PALB],open(TMP+"/teintes.json","w")); pickle.dump(dict(TILES=TILES,PALB=PALB),open(TMP+"/tuiles.pkl","wb"))
    print("bâtiments",len(info),"tri niveau 0",tot,"max",mx,"tri niveau 1",sum(m.tris for m in F1.values()),"+",sum(m.tris for m in A1.values()),"tuiles",len(TILES),round(time.time()-T0,1),"s")
