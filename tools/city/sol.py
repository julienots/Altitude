"""Sols de la ville : chaussées marquées, caniveaux, bordures, trottoirs, escaliers, cours, quais, relief naturel et fonds marins."""
import pickle, math, numpy as np, random, shapely
from shapely.geometry import Polygon, LineString, Point, MultiPolygon, box, MultiLineString
from shapely.ops import unary_union, substring
from shapely.prepared import prep
from scipy.spatial import cKDTree, Delaunay
from plan import *
from geo import *
import sites
P=pickle.load(open(TMP+"/plan.pkl","rb")); E=P["E"]; H=HeightField(E); road,corr=P["road"],P["corr"]; W=1  # mode marquage dans cus[1]
G=Mesh(); COL=Mesh()   # visuel, collision supplémentaire
up=(0,1,0); GUT=.4; CURB=.22
rin=road.buffer(-GUT,join_style="mitre"); rout=road.buffer(CURB,join_style="mitre")
def surf(poly,mat,y=0.,rot=0.,col=(.5,.5,.5,1),mode=0,p2=0,p3=0,seg=5.,hf=None,flat=None):
    """Polygone horizontal suivant l'altitude des rues."""
    c,s=math.cos(rot),math.sin(rot)
    for q in polys(poly):
        if flat is None: q=shapely.segmentize(q,seg)
        V,T=tri(q)
        if len(V)==0: continue
        h=np.full(len(V),float(flat)) if flat is not None else (hf or H)(V)
        uv=np.c_[V[:,0]*c+V[:,1]*s,-V[:,0]*s+V[:,1]*c]/METRES[mat]
        G.add(np.c_[V[:,0],h+y,V[:,1]],up,uv,T,col=col,cus=(LAYER[mat],mode,p2,p3))
# --- coupes utiles de chaque rue
rb=prep(road.buffer(.06)); rbd=road.boundary; 
def frame(e,s):
    p=np.array([np.interp(s,e.s,e.pts[:,0]),np.interp(s,e.s,e.pts[:,1])]).T
    a=np.array([np.interp(np.clip(np.asarray(s)-1,0,e.len),e.s,e.pts[:,k]) for k in(0,1)]).T; b=np.array([np.interp(np.clip(np.asarray(s)+1,0,e.len),e.s,e.pts[:,k]) for k in(0,1)]).T
    t=b-a; t/=np.linalg.norm(t,axis=-1,keepdims=True); return p,t,np.stack([-t[...,1],t[...,0]],-1)
for e in E:
    e.ta=e.tb=0.
    if e.half<=0: continue
    def ok(s):
        p,t,r=frame(e,np.array([s])); q=[Point(p[0]+r[0]*e.half*k) for k in(-1,1)]
        return all(rbd.distance(x)<.06 for x in q)
    for end in(0,1):
        t=0.
        while t<e.len*.48 and not (ok(t if end==0 else e.len-t) and ok(t+1.2 if end==0 else e.len-t-1.2)): t+=.5
        if end==0: e.ta=t+.4
        else: e.tb=t+.4
deg={}
for e in E:
    for k in(e.a,e.b): deg.setdefault(k,[]).append(e)
nroad={k:sum(1 for e in v if e.half>0) for k,v in deg.items()}
MATTINT={"bd":(.5,.5,.52,1),"av":(.52,.52,.52,1),"rue":(.55,.54,.53,1),"ruelle":(.55,.53,.5,1),"pont":(.5,.5,.5,1),"dock":(.62,.6,.58,1)}
WALKMAT={"centre":("dalles",(.56,.54,.5,1)),"butte":("dalles_beton",(.52,.48,.42,1)),"residence":("dalles_beton",(.5,.5,.48,1)),"affaires":("granit",(.33,.33,.34,1)),"maritime":("dalles",(.6,.56,.48,1)),"docks":("beton_sol",(.5,.5,.5,1)),"rive":("beton_sol",(.55,.53,.5,1))}
strips=[]; walks=[]; med=[]
for e in E:
    if e.half<=0: continue
    s0,s1=e.ta,e.len-e.tb; h=e.half-GUT; L=s1-s0
    if L<2: e.zebra=[]; continue
    Z=[]; segs=[]; a,b=s0,s1; wear=random.Random(e.i).randint(60,230)
    big=e.cls in("bd","av","rue","pont","dock"); e.zebra=[]
    if big and L>26:
        for end,k in((0,e.a),(1,e.b)):
            if nroad[k]>=3:
                if end==0: segs+=[(a,a+.8,0),(a+.8,a+4.0,3),(a+4.0,a+7.2,4)]; e.zebra.append(a+2.4); a+=7.2
                else: segs+=[(b-7.2,b-4.0,5),(b-4.0,b-.8,3),(b-.8,b,0)]; e.zebra.append(b-2.4); b-=7.2
    base={"bd":2,"pont":2,"av":1,"rue":1,"ruelle":0,"dock":6}[e.cls]
    segs.append((a,b,base)); segs.sort()
    mat=e.mat if (e.i*7%5) else ("asphalte_fissure" if e.mat=="asphalte" else e.mat)
    if e.cls=="dock": mat="beton_sol"
    allp=[]
    for (u,v,mode) in segs:
        n=max(2,int(math.ceil((v-u)/3.))+1); s=np.linspace(u,v,n); p,t,r=frame(e,s); y=H(p); X=np.array([-h,0,h])
        V=(p[:,None]+r[:,None]*X[None,:,None]); vv=np.concatenate([V,np.broadcast_to(y[:,None,None],(n,3,1))],2).reshape(-1,3)[:,[0,2,1]]
        T=[]
        for i in range(n-1):
            for j in range(2): o=i*3+j; T+=[[o,o+1,o+4],[o,o+4,o+3]]
        uv=np.c_[np.tile(X,n),np.repeat(s,3)]/METRES[mat]; uv2=np.c_[np.tile(X,n),np.repeat((v-s) if mode==5 else ((s-u) if mode==4 else s-s0),3)]
        G.add(vv,up,uv,T,uv2=uv2,col=MATTINT[e.cls],cus=(LAYER[mat],mode,round(e.half*10),round((e.median if e.cls=="bd" else e.park)*20)))
        allp.append(Polygon(list(map(tuple,V[:,0]))+list(map(tuple,V[::-1,2]))))
    strips+= [q.buffer(0) for q in allp]
    # trottoirs parallèles
    if e.cls!="pont" or True:
        p,t,r=frame(e,np.linspace(s0,s1,max(2,int(L/3)+1))); z=zone(*p[len(p)//2]); wm,wc=WALKMAT[z]; s=np.linspace(s0,s1,len(p)); y=H(p)+SW
        for sd in(-1,1):
            ua,ub=(e.half+CURB)*sd,(e.half+e.walk)*sd; A=p+r*ua; B=p+r*ub; poly=Polygon(list(map(tuple,A))+list(map(tuple,B[::-1])))
            if not poly.is_valid or poly.difference(corr.buffer(.05)).area>.5 or poly.intersection(road).area>.02 or any(w_.intersects(poly) and w_.intersection(poly).area>.01 for w_ in walks): continue
            n=len(p); V=np.empty((2*n,3)); V[0::2]=np.c_[A[:,0],y,A[:,1]]; V[1::2]=np.c_[B[:,0],y,B[:,1]]
            T=[t for i in range(n-1) for t in([2*i,2*i+1,2*i+3],[2*i,2*i+3,2*i+2])]
            uv=np.empty((2*n,2)); uv[:,0]=np.repeat(s,2)/METRES[wm]; uv[0::2,1]=ua/METRES[wm]; uv[1::2,1]=ub/METRES[wm]
            G.add(V,up,uv,T,col=wc,cus=(LAYER[wm],20,0,0)); walks.append(poly)
# carrefours, caniveaux, bordures
SU=unary_union(strips); rest=rin.difference(SU)
isl=Point(0,0).buffer(ISLAND,quad_segs=20)
for q in polys(rest):
    c=q.representative_point(); near=min(deg,key=lambda k:(N[k][0]-c.x)**2+(N[k][1]-c.y)**2); cl={e.cls for e in deg[near]}
    m="paves" if cl<={"ruelle","pieton"} else ("beton_sol" if cl<={"dock"} else "asphalte")
    if q.contains(Point(0,0)): q=q.difference(isl)
    surf(q,m,col=MATTINT["ruelle" if m=="paves" else ("dock" if m=="beton_sol" else "av")],seg=4)
surf(road.difference(rin).difference(SU),"paves",col=(.42,.42,.42,.8),seg=3)
surf(rout.difference(road),"granit",y=SW,col=(.42,.42,.41,1),seg=3)
def wall(line,y0,y1,mat,col=(.5,.5,.5,1),side=1,cus1=20,aobas=.55,uvh=None):
    """Mur vertical le long d'une polyligne ; side=1 : face à droite du sens de parcours. y0,y1 : fonctions ou constantes."""
    c=np.array(line.coords); a,b=c[:-1],c[1:]; d=b-a; L=np.linalg.norm(d,axis=1); k=L>1e-4; a,b,d,L=a[k],b[k],d[k],L[k]; s=np.concatenate([[0],np.cumsum(L)])
    n=np.c_[-d[:,1],d[:,0]]/L[:,None]*side; f=lambda y,q: y(q) if callable(y) else np.full(len(q),float(y))
    ya0,yb0,ya1,yb1=f(y0,a),f(y0,b),f(y1,a),f(y1,b); M=len(a); V=np.empty((M*4,3)); V[0::4]=np.c_[a[:,0],ya0,a[:,1]]; V[1::4]=np.c_[b[:,0],yb0,b[:,1]]; V[2::4]=np.c_[b[:,0],yb1,b[:,1]]; V[3::4]=np.c_[a[:,0],ya1,a[:,1]]
    uv=np.empty((M*4,2)); uv[0::4,0]=uv[3::4,0]=s[:-1]; uv[1::4,0]=uv[2::4,0]=s[1:]; uv[:,1]=-V[:,1]; uv/=METRES[mat]
    cc=np.tile(np.array(col,float),(M*4,1)); cc[0::4,3]*=aobas; cc[1::4,3]*=aobas
    T=(np.arange(M)[:,None,None]*4+np.array([[0,1,2],[0,2,3]])).reshape(-1,3); G.add(V,np.repeat(np.c_[n[:,0],n[:,0]*0,n[:,1]],4,0),uv,T,col=cc,cus=(LAYER[mat],cus1,0,0))
def rings(g):
    for q in polys(g):
        q=shapely.geometry.polygon.orient(q,1.0)   # extérieur : aire signée positive en (x,z)
        yield q.exterior
        for r in q.interiors: yield r
for r in rings(road):
    r=LineString(shapely.segmentize(r,3).coords); wall(r,lambda q:H(q),lambda q:H(q)+SW,"granit",col=(.4,.4,.39,.9),side=1,aobas=.6)
# le trottoir de droite du contour orienté positivement : vérifie le sens
# reste des trottoirs
stairs=[]
for e in E:
    if hasattr(e,"stairs"):
        a,b=e.stairs; q=substring(e.line,a,b).buffer(e.walk,cap_style="flat"); stairs.append(q); e.sp=q
ST=unary_union(stairs); lots_q=[(c["poly"],c["q"]) for c in P["courts"] if c["kind"]=="cour"]
walkrest=unary_union([corr.difference(rout)]+[b.difference(q) for b,q in lots_q]).difference(unary_union(walks)).difference(ST).difference(road.buffer(.001))
HT=cKDTree(H.P)
for q in polys(walkrest):
    c=q.representative_point(); d,i=HT.query((c.x,c.y)); e=E[H.I[i]]; j=min(len(e.pts)-2,max(0,int(np.argmin(((e.pts-[c.x,c.y])**2).sum(1))))); t=e.pts[j+1]-e.pts[j]; wm,wc=WALKMAT[zone(c.x,c.y)]
    if e.cls in("pieton","ruelle"): wm,wc="paves",(.6,.57,.52,1)
    surf(q,wm,y=SW-.004,rot=math.atan2(t[1],t[0]),col=wc,mode=20,seg=4)
# escaliers
for e in E:
    if not hasattr(e,"stairs"): continue
    a,b=e.stairs; n=50; s=np.linspace(a,b,n+1); p,t,r=frame(e,s); y0,y1=e.ya+SW,e.yb+SW; ys=y0+(y1-y0)*np.arange(n+1)/n; w=e.walk; dn=y1<y0
    for i in range(n):
        y=ys[i+1] if not dn else ys[i]; A,B,C,D=p[i]-r[i]*w,p[i]+r[i]*w,p[i+1]+r[i+1]*w,p[i+1]-r[i+1]*w; tr=lambda q,y:(q[0],y,q[1])
        G.quad(tr(A,y),tr(B,y),tr(C,y),tr(D,y),up,[[-w/2,s[i]/2],[w/2,s[i]/2],[w/2,s[i+1]/2],[-w/2,s[i+1]/2]],col=(.62,.6,.55,.95),cus=(LAYER["pierre"],20,0,0))
        q0,q1=(A,B) if not dn else (D,C); nn=-t[i] if not dn else t[i]; lo=min(ys[i],ys[i+1]); hi=max(ys[i],ys[i+1])
        G.quad(tr(q0,lo),tr(q1,lo),tr(q1,hi),tr(q0,hi),(nn[0],0,nn[1]),[[-w/2,0],[w/2,0],[w/2,.07],[-w/2,.07]],col=[(.5,.48,.44,.6)]*2+[(.5,.48,.44,.95)]*2,cus=(LAYER["pierre"],20,0,0))
    for sd in(-1,1):
        for k in range(12):
            i0,i1=round(k*n/12),round((k+1)*n/12); a0,a1=p[i0]+r[i0]*w*sd,p[i1]+r[i1]*w*sd; o=r[i0]*.32*sd; h0,h1=ys[i0]+.55,ys[i1]+.55; lo=min(y0,y1)-2.
            f=lambda q,y:(q[0],y,q[1]); c4=(.6,.58,.53,1); cu=(LAYER["moellon"],20,0,0)
            u0,u1=s[i0]/2.6,s[i1]/2.6
            G.quad(f(a0,lo),f(a1,lo),f(a1,h1),f(a0,h0),(-r[i0][0]*sd,0,-r[i0][1]*sd),[[u0,-lo/2.6],[u1,-lo/2.6],[u1,-h1/2.6],[u0,-h0/2.6]],col=c4,cus=cu)
            G.quad(f(a0+o,lo),f(a1+o,lo),f(a1+o,h1),f(a0+o,h0),(r[i0][0]*sd,0,r[i0][1]*sd),[[u0,-lo/2.6],[u1,-lo/2.6],[u1,-h1/2.6],[u0,-h0/2.6]],col=c4,cus=cu)
            G.quad(f(a0,h0),f(a1,h1),f(a1+o,h1),f(a0+o,h0),up,[[u0,0],[u1,0],[u1,.12],[u0,.12]],col=(.6,.58,.53,1),cus=(LAYER["pierre"],20,0,0))
# rond-point et terre-pleins
def slab(poly,y,mat,col,h=.16,edge="granit",hf=H):
    top=poly.buffer(-.2,join_style="mitre"); surf(poly.difference(top),edge,y=h,col=(.42,.42,.41,1),hf=hf); surf(top,mat,y=h,col=col,mode=20,hf=hf)
    for r in rings(poly): wall(LineString(shapely.segmentize(r,3).coords),lambda q:hf(q),lambda q:hf(q)+h,"granit",col=(.4,.4,.39,.9),side=-1,aobas=.6)
slab(isl,0,"dalles",(.6,.57,.5,1))
MED=[]
for e in E:
    if e.cls=="bd" and e.zebra is not None:
        s0=e.ta+(7.4 if nroad[e.a]>=3 else 1); s1=e.len-e.tb-(7.4 if nroad[e.b]>=3 else 1)
        if s1-s0<12: continue
        q=substring(e.line,s0,s1).buffer(e.median/2-.35,cap_style="round",quad_segs=4).simplify(.02); MED.append((e.i,q)); slab(q,0,"herbe",(.5,.5,.5,1))
# cours et cœurs d'îlots : altitude interpolée depuis le pourtour
CH={}
def court_height(poly):
    r=shapely.segmentize(poly.exterior,4); c=np.array(r.coords); h=H(c)+SW; t=cKDTree(c)
    def f(q):
        q=np.atleast_2d(q); d,i=t.query(q,k=min(12,len(c))); w=1/(d+.02)**3; return (h[i]*w).sum(1)/w.sum(1)
    return f,float(np.ptp(h))
def grid_split(q,step):
    x0,y0,x1,y1=q.bounds; out=[]
    for i in range(int(x0//step),int(x1//step)+1):
        for j in range(int(y0//step),int(y1//step)+1):
            g=q.intersection(box(i*step,j*step,(i+1)*step,(j+1)*step)); out+=polys(g)
    return out
WK=unary_union(walks); FOOT=unary_union([b["poly"].buffer(-.6) for b in P["B"]])
rng=random.Random(5)
for ci,c in enumerate(P["courts"]):
    q=c.get("q") or c["poly"]; f,rg=court_height(c["poly"]); c["rng"]=rg
    if c["kind"] in("parc","stade","helion","labo","chantier","hopital"): sites.sol(c["kind"],c["poly"],surf,slab,f); continue
    if c["kind"]=="place": surf(q.difference(unary_union([WK,walkrest,rout])),"dalles",y=0,col=(.55,.53,.48,1),hf=f,mode=20,seg=5); continue
    z=c["zone"]; vis=q.difference(FOOT).difference(WK)
    if z=="docks": parts=[(vis,"beton_sol",(.45,.44,.43,1))]
    else:
        d={"centre":4.5,"butte":3.0,"residence":5.5,"affaires":999,"maritime":5.}[z]
        built=unary_union([b["poly"] for b in P["B"] if b["poly"].intersects(q)]); garden=vis.difference(built.buffer(d,quad_segs=3)).buffer(-1.5,quad_segs=3).buffer(1.5,quad_segs=3).intersection(vis)
        garden=garden.intersection(q.buffer(-9 if z!="residence" else -7))
        m={"centre":("dalles",(.48,.46,.42,1)),"butte":("paves",(.6,.55,.48,1)),"residence":("dalles_beton",(.52,.5,.46,1)),"affaires":("granit",(.3,.3,.31,1)),"maritime":("dalles_beton",(.55,.52,.46,1))}[z]
        gm=("herbe",(.5,.5,.5,1)) if rng.random()<.75 or z=="residence" else ("stabilise",(.5,.5,.5,1))
        parts=[(vis.difference(garden),*m),(garden,*gm)]; c["garden"]=garden
    for g,m,k in parts:
        for a in polys(g):
            for b in (grid_split(a,7) if rg>.3 else [a]): surf(b,m,col=k,hf=f,mode=20 if m!="herbe" else 21,seg=7)
# promenade, quais
hp=lambda q:np.full(len(np.atleast_2d(q)),6.+SW)
surf(P["prom"],"dalles",col=(.66,.6,.5,1),mode=20,hf=hp,seg=40); surf(P["mole"],"beton_sol",col=(.5,.5,.49,1),mode=20,hf=hp,seg=60)
D=unary_union([P["filled"],P["prom"],P["mole"]]+[b for b in P["belts"]]).buffer(.05).buffer(-.05)
land=unary_union([P["est"],P["ouest"]])
sea_edge=[]
bd=unary_union([P["prom"],P["mole"]]).boundary; inner=P["filled"].buffer(.12)
for l in (bd.difference(inner).geoms if hasattr(bd.difference(inner),"geoms") else [bd.difference(inner)]):
    l=shapely.segmentize(l,6); pol=unary_union([P["prom"],P["mole"]])
    c=np.array(l.coords)
    if len(c)<2: continue
    m=(c[0]+c[1])/2; d=c[1]-c[0]; n=np.array([-d[1],d[0]])/np.linalg.norm(d); side=1 if not pol.buffer(.02).contains(Point(m+n*.2)) else -1
    wall(LineString(c),-7.,6.+SW,"moellon" if c[:,0].mean()<380 else "beton_banche",col=(.5,.48,.45,1),side=side,aobas=.35); sea_edge.append((l,side))
# jupes verticales côté terre
for r in rings(D):
    pass
jup=P["filled"].union(unary_union(P["belts"])).buffer(.02)
for g in polys(jup):
    c=LineString(shapely.segmentize(shapely.geometry.polygon.orient(g,1).exterior,5).coords); wall(c,lambda q:H(q)-2.2,lambda q:H(q)+SW,"beton_banche",col=(.5,.48,.45,.9),side=-1)
# talus d'arrière-ceinture : sol des parcelles extérieures
# --- relief naturel
def noise(x,z,seed,f):
    r=np.random.RandomState(seed); o=np.zeros_like(x)
    for i in range(5):
        a=r.uniform(0,6.28,6); k=f*1.9**i*r.uniform(.7,1.3,6); ph=r.uniform(0,6.28,6); o+=sum(np.sin((x*np.cos(q)+z*np.sin(q))*w+p) for q,w,p in zip(a,k,ph))/6*.52**i
    return o
coastpts=np.vstack([np.array(shapely.segmentize(g.exterior,4).coords) for g in(P["est"],P["ouest"])]); CT=cKDTree(coastpts)
Dpts=np.vstack([np.array(shapely.segmentize(r,3).coords) for r in rings(D)]); DT=cKDTree(Dpts); DH=H(Dpts)
seaD=np.array([P["prom"].buffer(1).union(P["mole"].buffer(1)).contains(Point(p)) and not P["filled"].buffer(.3).contains(Point(p)) for p in Dpts])
def terrain(q):
    x,z=q[:,0],q[:,1]; inl=shapely.contains_xy(land,x,z); dc=CT.query(q)[0]*np.where(inl,1,-1); ind=shapely.contains_xy(D,x,z); dd,ii=DT.query(q); dd=np.where(ind,-dd,dd); dh=DH[ii]; near_sea=seaD[ii]
    r=np.hypot(x+0,z+40); west=x<-720
    hill=np.where(west,34+30*noise(x,z,3,.006)+smooth(-950,-1500,x)*70,95+70*noise(x,z,9,.0042)+smooth(-700,-1500,z)*110)
    grow=np.where(west,smooth(20,420,dc),smooth(40,620,dd)*smooth(0,260,dc))
    nat=np.minimum(6.0,np.maximum(dc,0)*.16+.2)+np.maximum(hill,3)*grow
    cliff=west|(x>900); nat=np.where(cliff,nat+smooth(2,16,dc)*(5+4*noise(x,z,5,.02)),nat)
    nat=np.where(inl,nat,np.maximum(dc*.09,-14)-.05)
    near=smooth(55,3,dd); h=nat*(1-near)+(dh-.3+SW)*near
    beach=near_sea&(~ind)&(x<380)&(z>150)&(dd<60); h=np.where(beach,np.where(inl,np.minimum(.12*dc+.1,2.6),np.maximum(dc*.07,-14)-.05),h)
    quay=near_sea&(~inl)&~beach; h=np.where(quay|(~inl&(dd<30)&~beach),np.minimum(-7.5,h),h)
    # sous la ville : juste dessous ; sous les bords de quai : au fond
    dn,jj=cKDTree(Dpts[seaD]).query(q); h=np.where(ind,np.where(dn<14,np.where((x<380)&(z>190),.3,-7.5),dh-.3),h)
    return h,dc,dd,ind
def pts():
    out=[]
    for st,cond in((8,lambda dc,dd:(np.abs(dc)<30)|(np.abs(dd)<26)),(20,lambda dc,dd:(np.abs(dc)<110)|(np.abs(dd)<120)),(48,lambda dc,dd:np.ones(len(dc),bool))):
        a=np.arange(-1536,1537,st)+0.; X,Z=np.meshgrid(a,a); q=np.c_[X.ravel(),Z.ravel()]; h,dc,dd,ind=terrain(q); m=cond(dc,dd)&~(ind&(dd<-24))
        out.append((st,q[m]))
    keep=out[0][1]
    for st,q in out[1:]: d=cKDTree(keep).query(q)[0]; keep=np.vstack([keep,q[d>st*.62]])
    return keep
Q=pts(); Q=Q+np.random.RandomState(1).uniform(-1.2,1.2,Q.shape)*(np.abs(Q).max(1)<1530)[:,None]; h,dc,dd,ind=terrain(Q); T=Delaunay(Q).simplices
bad=(dd[T].max(1)<-9); T=T[~bad]
e1=np.c_[Q[T[:,1]]-Q[T[:,0]],h[T[:,1]]-h[T[:,0]]]; e2=np.c_[Q[T[:,2]]-Q[T[:,0]],h[T[:,2]]-h[T[:,0]]]; fn=np.cross(e1,e2); fn*=np.sign(fn[:,2:]); nn=np.zeros((len(Q),3))
for k in range(3): np.add.at(nn,T[:,k],fn)
nn/=np.linalg.norm(nn,axis=1,keepdims=True)+1e-9; nn=nn[:,[0,2,1]]
R=Mesh(); slope=1-nn[:,1]; sand=np.clip((2.6-h)/1.2,0,1)*(np.abs(dc)<60); rock=np.clip((slope-.10)/.14,0,1)*np.clip((h-.3)/1.,0,1)
R.add(np.c_[Q[:,0],h,Q[:,1]],nn,Q/4.,T,col=np.c_[rock,bois(Q),sand,np.ones(len(Q))],cus=(0,0,0,0))
# --- écriture
pk=Pack(TMP+"/sol")
A=G.arrays()
# bordure de granit posée dans le plan d'un dallage : le dallage suffit
q=A["p"][A["t"]]; h_=np.ptp(q[...,1],axis=1)<.003; gr=np.asarray(A["k"])[A["t"][:,0],0]; e1,e2=(q[:,1]-q[:,0])[:,[0,2]],(q[:,2]-q[:,0])[:,[0,2]]; ar=np.abs(e1[:,0]*e2[:,1]-e1[:,1]*e2[:,0])/2
g_=np.flatnonzero(h_&(gr==LAYER["granit"])&(ar>.02)&(ar<1.)); o_=np.flatnonzero(h_&(gr!=LAYER["granit"])&(ar>.02)); PO=shapely.polygons(q[o_][...,[0,2]]); PG=shapely.polygons(q[g_][...,[0,2]]); a_,b_=shapely.STRtree(PO).query(PG,predicate="intersects"); s_=np.abs(q[g_[a_],0,1]-q[o_[b_],0,1])<.004; a_,b_=a_[s_],b_[s_]
co=np.bincount(a_,shapely.area(shapely.intersection(PG[a_],PO[b_])),len(g_)); X_=np.flatnonzero(co>.05); ad=[]
for i in X_:    # ne garde que la part de bordure hors du dallage, attributs interpolés
    t=A["t"][g_[i]]; P0=A["p"][t][:,[0,2]]; W_=np.linalg.inv(np.c_[P0,np.ones(3)].T)
    for r in polys(PG[i].difference(unary_union(PO[b_[a_==i]]))):
        V_,T_=tri(r)[:2]; V_=np.asarray(V_,float); w_=(W_@np.c_[V_,np.ones(len(V_))].T).T; c0=np.cross(A["p"][t[1]]-A["p"][t[0]],A["p"][t[2]]-A["p"][t[0]])[1]; T_=np.asarray(T_).copy()
        for k in range(len(T_)):
            a,b,c=V_[T_[k]]; cy=(b[1]-a[1])*(c[0]-a[0])-(b[0]-a[0])*(c[1]-a[1])
            if cy*c0<0: T_[k]=T_[k][[0,2,1]]
        ad.append((w_,t,T_))
A={k:np.asarray(v) for k,v in A.items()}; T0=np.delete(A["t"],g_[X_],0); nv=len(A["p"]); ex={k:[A[k]] for k in("p","n","uv","uv2","c","k")}; et=[T0]
for w_,t,T_ in ad:
    for k in ex: ex[k].append(np.repeat(A[k][t[:1]],len(w_),0) if k=="k" else w_@A[k][t].astype(float))
    et.append(T_+nv); nv+=len(w_)
A={k:np.concatenate(v) for k,v in ex.items()}; A["t"]=np.concatenate(et); print("bordures recoupées",len(X_))
secs=split_sectors(A)
for k,a in sorted(secs.items()):
    for g,b in zip(("sol","solp"),scinde(a,1.,LAYER["granit"])):
        if b is not None: pk.add(g,f"{k[0]}_{k[1]}",b,((k[0]+.5)*CELL,6,(k[1]+.5)*CELL))
pk.add("relief","relief",R.arrays()); pk.close()
# collision : mêmes triangles, bordures adoucies par une rampe pour ne pas arrêter un marcheur
RP=Mesh()
for r in rings(road):
    r=LineString(shapely.segmentize(r,4).coords); c=np.array(r.coords); a,b=c[:-1],c[1:]; d=b-a; L=np.linalg.norm(d,axis=1); k=L>1e-3; a,b,d,L=a[k],b[k],d[k],L[k]; n_=np.c_[-d[:,1],d[:,0]]/L[:,None]; ha,hb=H(a),H(b)
    for i in range(len(a)): q0,q1=a[i]+n_[i]*.34,b[i]+n_[i]*.34; RP.quad((q0[0],ha[i],q0[1]),(q1[0],hb[i],q1[1]),(b[i][0],hb[i]+SW,b[i][1]),(a[i][0],ha[i]+SW,a[i][1]),(0,1,0),[[0,0]]*4)
# filet : grille de 8 m sous le sol visible, qui ferme les fissures d'un millimètre entre deux polygones
from scipy.ndimage import minimum_filter; from scipy.interpolate import LinearNDInterpolator
MX,MZ,ML,MW=sites.METRO; FI=Mesh(); PA=np.vstack([A["p"],R.arrays()["p"]]); gx=np.arange(-660,860,4.); gz=np.arange(-660,640,4.); GX,GZ=np.meshgrid(gx,gz); hg=LinearNDInterpolator(PA[:,[0,2]],PA[:,1])(GX,GZ); hg=minimum_filter(np.nan_to_num(hg,nan=-20.),5)-.45
zt=unary_union([P["filled"],P["prom"],P["mole"],P["corr"]]).buffer(-1); shapely.prepare(zt); g8=hg[::2,::2]; X8,Z8=GX[::2,::2],GZ[::2,::2]; dd=shapely.contains_xy(zt,X8,Z8)
for i in range(len(g8)-1):
    for j in range(len(g8[0])-1):
        if dd[i:i+2,j:j+2].any() and g8[i:i+2,j:j+2].min()>.5 and not(X8[i,j]<MX+ML/2+4 and X8[i,j]+8>MX-ML/2-4 and Z8[i,j]<MZ+MW/2+1 and Z8[i,j]+8>MZ-MW/2-1): q=lambda a,b:(X8[a,b],g8[a,b],Z8[a,b]); FI.quad(q(i,j),q(i,j+1),q(i+1,j+1),q(i+1,j),(0,1,0),[[0,0]]*4)
print("filet",len(FI.arrays()["t"]))
with open(TMP+"/collision.bin","wb") as f:
    for M_ in(A,RP.arrays(),R.arrays(),FI.arrays()):
        for k_,a_ in split_sectors(M_).items():
            v=a_["p"][a_["t"].ravel()].astype("<f4"); f.write(np.uint32(len(v)).tobytes()); f.write(v.tobytes())
np.savez(TMP+"/relief.npz",q=Q,h=h,t=T)
pickle.dump(dict(E=E,MED=MED,garden=[c.get("garden") for c in P["courts"]]),open(TMP+"/sol.pkl","wb"))
print("sol tri",len(A["t"]),"secteurs",len(secs),"max",max(len(a["t"]) for a in secs.values()),"relief",len(T))
