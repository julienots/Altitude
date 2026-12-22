"""Réseaux de circulation : voies et raccordements des voitures (courbes, vitesses, conflits, feux) et cheminements des piétons."""
import pickle,json,math,heapq,numpy as np,shapely
from shapely.geometry import Point,LineString,Polygon
from shapely.ops import unary_union,substring
from shapely.strtree import STRtree
from scipy.ndimage import distance_transform_edt
from plan import *
from geo import *
from sol_util import frame
P=pickle.load(open(TMP+"/plan.pkl","rb")); S=pickle.load(open(TMP+"/sol.pkl","rb")); E=S["E"]; H=HeightField(E); IT=json.load(open(TMP+"/mobilier.json")); nd={}
for e in E:
    for k in(e.a,e.b): nd.setdefault(k,[]).append(e)
FEUX={i["noeud"] for i in IT if i["t"]=="feu"}; CH=[]; ROUL=[e for e in E if e.half>0]
VIT=dict(bd=13.5,av=12.,rue=9.5,ruelle=5.5,dock=8.5,pont=15.)
def zeb(e,end):
    L=[z for z in(getattr(e,"zebra",None) or []) if (z>e.len/2)==(end==1)]; return L[0] if L else None
def voie_dec(e,sd,k):
    if e.cls=="bd": return (6.75,3.05)[k]
    if e.cls=="pont": return (5.7,2.0)[k]
    if e.cls=="rue": return 1.35 if sd>0 else 2.05
    return dict(av=1.85,ruelle=1.3,dock=2.9)[e.cls]
def ligne(pts,vmax,h=1.6):
    """Rééchantillonne à pas constant et calcule la vitesse permise par la courbure."""
    pts=np.asarray(pts,float); d=np.r_[0,np.cumsum(np.linalg.norm(np.diff(pts[:,[0,2]],axis=0),axis=1))]; n=max(2,int(d[-1]/h)+1); s=np.linspace(0,d[-1],n+1); q=np.c_[[np.interp(s,d,pts[:,i]) for i in range(3)]].T
    t=np.gradient(q[:,[0,2]],axis=0); t/=np.linalg.norm(t,axis=1,keepdims=True)+1e-9; k=np.linalg.norm(np.gradient(t,axis=0),axis=1)/(d[-1]/n); k=np.convolve(np.r_[k[0],k,k[-1]],[.25,.5,.25],"valid"); v=np.minimum(vmax,np.sqrt(2.3/np.maximum(k,1e-4))); return q,np.maximum(v,2.6),float(d[-1])
def add(genre,pts,vmax,**k):
    q,v,L=ligne(pts,vmax); 
    ds=L/(len(q)-1)
    for i in range(len(v)-2,-1,-1): v[i]=min(v[i],math.sqrt(v[i+1]**2+2*2.2*ds))
    CH.append(dict(g=genre,p=q,v=v,L=L,suite=[],conf=[],**k)); return len(CH)-1
ENT={}; SOR={}     # (nœud) -> voies entrantes / sortantes
for e in ROUL:
    for sd in(1,-1):
        fin=1 if sd>0 else 0; a,b=(e.a,e.b) if sd>0 else (e.b,e.a); za,zb=zeb(e,1-fin),zeb(e,fin); s0=(e.ta if sd>0 else e.len-e.tb); s1=(e.len-e.tb if sd>0 else e.ta)
        dead=len(nd[b])==1
        if zb is not None: s1=zb-sd*3.4
        elif dead: s1=(e.len-(13 if e.cls=="dock" else 12)) if sd>0 else (13 if e.cls=="dock" else 12)
        else: s1-=sd*(.5 if len([q for q in nd[b] if q.half>0])<3 else 1.5)
        if za is not None: s0=za+sd*3.
        elif len(nd[a])==1: s0=(e.len-(13 if e.cls=="dock" else 12)) if sd<0 else (13 if e.cls=="dock" else 12)
        ss=np.linspace(s0,s1,max(3,int(abs(s1-s0)/1.6)))
        p,t,r=frame(e,ss)
        for k in range(e.lanes):
            q=p+r*sd*voie_dec(e,sd,k); y=np.interp(ss,e.s,e.y); i=add("voie",np.c_[q[:,0],y,q[:,1]],VIT[e.cls],e=e.i,sd=sd,k=k,n=b,za=-1,zb=-1,cls=e.cls)
            ENT.setdefault(b,[]).append(i); SOR.setdefault(a,[]).append(i)
RB=P["road"].buffer(.03); shapely.prepare(RB)
def debord(ax,p0,t0):
    """Surface balayée par la caisse hors de la chaussée (la roue arrière coupe le virage)."""
    a=np.vstack([p0-t0*4,p0-t0*.05,ax[1:]]); s=np.r_[0,np.cumsum(np.hypot(*np.diff(a,axis=0).T))]; f=lambda t:np.array([np.interp(t,s,a[:,k]) for k in(0,1)]).T; t=np.arange(2.7,s[-1],.8); A,B=f(t),f(t-2.7)
    g=shapely.union_all(shapely.buffer(shapely.linestrings(np.stack([A,B],1)),.95,cap_style="flat")); return g.difference(RB).area
def rayon_min(ax):
    a,b,c=ax[:-2],ax[1:-1],ax[2:]; u,v=b-a,c-b; cr=np.abs(u[:,0]*v[:,1]-u[:,1]*v[:,0]); L=np.linalg.norm(u,axis=1)*np.linalg.norm(v,axis=1)*np.linalg.norm(c-a,axis=1); return float((L/np.maximum(2*cr,1e-6)).min())
def bez(p0,t0,p1,t1,k0=None,n=24):
    if k0 is None:
        d=np.linalg.norm(p1-p0); c=float(np.clip(t0@t1,-1,1)); k=d*(.36+.10*(1-c)); best=bez(p0,t0,p1,t1,(k,k),n); e=debord(best,p0,t0)
        if e<.05: return best
        cb=e*5+max(0,4-rayon_min(best))*4
        for u in(.25,.45,.7,1.,1.35,1.8):
            for v in(.25,.45,.7,1.,1.35,1.8):
                q=bez(p0,t0,p1,t1,(d*u,d*v),n); cc=debord(q,p0,t0)*5+max(0,4-rayon_min(q))*4+.12*np.linalg.norm(np.diff(q,axis=0),axis=1).sum()
                if cc<cb: cb,best=cc,q
        return best
    ka,kb=k0 if isinstance(k0,tuple) else (k0,k0); u=np.linspace(0,1,n)[:,None]; return (1-u)**3*p0+3*(1-u)**2*u*(p0+t0*ka)+3*(1-u)*u*u*(p1-t1*kb)+u**3*p1
def bout(i,fin):
    q=CH[i]["p"]; a,b=(q[-2],q[-1]) if fin else (q[0],q[1]); t=(b-a)[[0,2]]; return (q[-1] if fin else q[0]),t/np.linalg.norm(t)
def racc(i,j,n,**k):
    A,B=CH[i],CH[j]; p0,t0=bout(i,1); p1,t1=bout(j,0); 
    if k.get("demi"): ax=bez(p0[[0,2]],t0,p1[[0,2]],t1,9. if np.linalg.norm(p1-p0)<7 else 12.,30)
    else: ax=bez(p0[[0,2]],t0,p1[[0,2]],t1)
    if not k.get("demi") and k.pop("strict",False) and debord(ax,p0[[0,2]],t0)>1.2: return None
    k.pop("strict",None); ys=np.linspace(p0[1],p1[1],len(ax))
    for L_ in(A,B):   # l'accès au pont suit le profil exact du tablier, pas une corde
        if L_["cls"]=="pont":
            e=E[L_["e"]]; ln=e.line; d_=ln.project(shapely.points(ax)); ys=np.interp(d_,e.s,e.y); break
    c=add("racc",np.c_[ax[:,0],ys,ax[:,1]],min(VIT[A["cls"]],VIT[B["cls"]]) ,n=n,de=i,vers=j,tour=float(np.arctan2(t0[0]*t1[1]-t0[1]*t1[0],t0@t1)),za=A["e"]*2+(1 if A["sd"]>0 else 0),zb=B["e"]*2+(0 if B["sd"]>0 else 1)); A["suite"].append(c); CH[c]["suite"]=[j]; return c
RR=27.
# giratoire : chaque branche devient un petit carrefour sur l'anneau, parcouru dans le sens antihoraire vu du ciel
arms=[]
for e in nd["O"]:
    q=frame(e,np.array([38. if e.a=="O" else e.len-38.]))[0][0]; arms.append((math.atan2(-q[1],q[0]),e))
arms.sort(key=lambda a:a[0]); ring=[]; nA=len(arms)
for i,(a,e) in enumerate(arms):
    a2=arms[(i+1)%nA][0]; a2+=2*np.pi*(a2<=a); m=.31; th=np.linspace(a+m,a2-m,max(3,int((a2-a-2*m)*RR/1.6))); ring.append(add("voie",np.c_[np.cos(th)*RR,np.full(len(th),6.),-np.sin(th)*RR],7.5,e=-1,sd=1,k=0,n=f"O{(i+1)%nA}",za=-1,zb=-1,cls="rue",anneau=1))
for i,(a,e) in enumerate(arms):
    n=f"O{i}"; inn,out=ring[i-1],ring[i]
    def lien(x,y):
        A,B=CH[x],CH[y]; p0,t0=bout(x,1); p1,t1=bout(y,0); ax=bez(p0[[0,2]],t0,p1[[0,2]],t1); c=add("racc",np.c_[ax[:,0],np.full(len(ax),6.),ax[:,1]],7.,n=n,de=x,vers=y,tour=0. if A.get("anneau") and B.get("anneau") else -1.,za=(A["e"]*2+(1 if A["sd"]>0 else 0)) if A["e"]>=0 else -1,zb=(B["e"]*2+(0 if B["sd"]>0 else 1)) if B["e"]>=0 else -1,prio=1 if A.get("anneau") else 0); A["suite"].append(c); CH[c]["suite"]=[y]
    lien(inn,out)
    for x in ENT["O"]:
        if CH[x]["e"]==e.i: CH[x]["n"]=n; lien(x,out)
    for y in SOR["O"]:
        if CH[y]["e"]==e.i: lien(inn,y)
for k in ENT:
    if k=="O": continue
    for i in ENT[k]:
        A=CH[i]; outs=[j for j in SOR.get(k,[]) if CH[j]["e"]!=A["e"]]
        if not outs: 
            for j in SOR[k]: racc(i,j,k,demi=True) if CH[j]["k"]==A["k"] else None
            continue
        t0=bout(i,1)[1]; ed={}
        for j in outs: ed.setdefault(CH[j]["e"],[]).append(j)
        nl=E[A["e"]].lanes; got=0; opts=[]
        for ei,js in ed.items():
            t1=bout(js[0],0)[1]; an=math.atan2(t0[0]*t1[1]-t0[1]*t1[0],t0@t1); opts.append((an,js))
        for an,js in opts:
            js=sorted(js,key=lambda j:CH[j]["k"]); 
            if nl==2:     # file de droite (k=0) : tout droit et à droite ; file de gauche : tout droit et à gauche
                if A["k"]==0 and an<-.6 and len(opts)>1: continue
                if A["k"]==1 and an>.6 and len(opts)>1: continue
                j=js[min(A["k"],len(js)-1)]
            else: j=js[0] if an>-.6 or len(js)==1 else js[-1]
            got+=racc(i,j,k,strict=True) is not None
        if not got:
            an,js=min(opts,key=lambda o:abs(o[0])); racc(i,js[min(A["k"],len(js)-1)],k)
# conflits entre raccordements d'un même carrefour
bn={}
for i,c in enumerate(CH):
    if c["g"]=="racc": bn.setdefault(c["n"],[]).append(i)
nc=0
for k,L in bn.items():
    ln={i:LineString(CH[i]["p"][:,[0,2]]) for i in L}
    for a in range(len(L)):
        for b in range(a+1,len(L)):
            i,j=L[a],L[b]
            if CH[i]["de"]==CH[j]["de"]: continue
            if ln[i].distance(ln[j])<2.75: CH[i]["conf"].append(j); CH[j]["conf"].append(i); nc+=1
# phases des feux
PH={}
for k in FEUX:
    es=[e for e in nd[k] if e.half>0]; an={}
    for e in es:
        q=frame(e,np.array([e.ta+4 if e.a==k else e.len-e.tb-4]))[0][0]-np.array(N[k][:2]); an[e.i]=math.atan2(q[1],q[0])
    rest=sorted(an,key=lambda i:-E[i].half); g=0
    while rest:
        a=rest.pop(0); PH[f"{a}_{0 if E[a].a==k else 1}"]=g
        if rest:
            b=min(rest,key=lambda i:abs(abs((an[i]-an[a]+np.pi)%(2*np.pi)-np.pi)-np.pi)); 
            if abs(abs((an[b]-an[a]+np.pi)%(2*np.pi)-np.pi)-np.pi)<.8: rest.remove(b); PH[f"{b}_{0 if E[b].a==k else 1}"]=g
        g+=1
    PH[k]=g
mort=[i for i,c in enumerate(CH) if not c["suite"]]; print("chemins",len(CH),"raccordements",sum(len(v) for v in bn.values()),"conflits",nc,"sans suite",mort,"km",round(sum(c["L"] for c in CH)/1000,1),"courbure mini",min(c["v"].min() for c in CH))
# --- piétons
corr,road=P["corr"] if "corr" in P else None,P["road"]
if corr is None: _,corr=geometry(E)
bat=[b["poly"] for b in P["B"]]; BT=STRtree(bat); OB=[(i["x"],i["z"],dict(plaque=0,voiture=1.05,arbuste=.55,massif=.45,terrasse=1.0,abribus=1.9,scooter=.95,arceaux=1.1,banc=.8,jardiniere=.8,mupi=.7,platane=.34,tilleul=.3,jacaranda=.3,olivier=.3,pin=.3,palmier=.3,applique=0,coffret1=.55,coffret2=.45,potelet=.14).get(i["t"],.28)) for i in IT if i["t"] not in("plaque","applique")]; ot=STRtree([Point(a,b) for a,b,_ in OB]); OR=np.array([o[2] for o in OB])
def degage(x,z):
    """Distance libre autour d'un point (murs et mobilier)."""
    p=Point(x,z); d=1.5
    for j in BT.query(p.buffer(1.5)): d=min(d,bat[j].distance(p))
    for j in ot.query(p.buffer(3.4)): d=min(d,math.hypot(OB[j][0]-x,OB[j][1]-z)-OR[j])
    return d
NP=[]; LP=[]; bouts={}
def noeud(x,y,z): NP.append((round(float(x),2),round(float(y),2),round(float(z),2))); return len(NP)-1
CZ=0
for e in E:
    s0,s1=e.ta+1.5,e.len-e.tb-1.5
    if s1-s0<4: s0,s1=e.len*.4,e.len*.6
    ss=np.linspace(s0,s1,max(3,int((s1-s0)/2)+1)); p,t,r=frame(e,ss); y=np.interp(ss,e.s,e.y)
    for sd in((1,-1) if e.half>0 else (1,)):
        c=np.linspace(e.half+.45,e.half+e.walk-.45,9) if e.half>0 else np.linspace(-e.walk+.6,e.walk-.6,9); pr=(e.half+e.walk*.62) if e.half>0 else 0.; cost=np.zeros((len(ss),9)); D=np.zeros((len(ss),9))
        for i in range(len(ss)):
            for j in range(9): q=p[i]+r[i]*sd*c[j]; D[i,j]=degage(*q); cost[i,j]=max(0,.62-D[i,j])*60+(1000 if D[i,j]<.3 else 0)+abs(c[j]-pr)*.35
        W=np.abs(c[:,None]-c[None])*2.2; A=cost.copy(); bk=np.zeros_like(cost,int)
        for i in range(1,len(ss)): m=A[i-1][:,None]+W; bk[i]=m.argmin(0); A[i]+=m.min(0)
        j=int(A[-1].argmin()); J=[j]
        for i in range(len(ss)-1,0,-1): j=int(bk[i][j]); J.append(j)
        J=J[::-1]; last=None; first=None; ids=[]
        for i in range(len(ss)):
            if i%3 and i!=len(ss)-1 and J[i]==J[i-1] and J[min(i+1,len(ss)-1)]==J[i]: continue
            q=p[i]+r[i]*sd*c[J[i]]; n=noeud(q[0],y[i]+SW,q[1]); ids.append((ss[i],n))
            if last is not None: LP.append((last,n,-1))
            last=n
        bouts.setdefault(e.a,[]).append((e.i,sd,ids[0][1])); bouts.setdefault(e.b,[]).append((e.i,sd,ids[-1][1])); e.__dict__.setdefault("tr",{})[sd]=ids
    if e.half>0:
        for z in(getattr(e,"zebra",None) or []):
            p1,_,r1=frame(e,np.array([z])); y1=float(np.interp(z,e.s,e.y)); pr=None; a=[]
            for sd in(1,-1):
                q=p1[0]+r1[0]*sd*(e.half+.55); n=noeud(q[0],y1+SW,q[1]); near=min(e.tr[sd],key=lambda u:abs(u[0]-z)); LP.append((near[1],n,-1)); a.append(n)
            LP.append((a[0],a[1],e.i*2+(1 if z>e.len/2 else 0))); CZ+=1
# angles de rue : plus court chemin sur une grille fine à l'intérieur des trottoirs
trot=corr.difference(road.buffer(.25)); PX=.5; man=0; nk=0
for k,L in bouts.items():
    if len(L)<2: continue
    xy=np.array([[NP[n][0],NP[n][2]] for _,_,n in L]); lo=xy.min(0)-9; hi=xy.max(0)+9; w,h=(np.ceil((hi-lo)/PX)).astype(int); gx,gz=np.meshgrid(lo[0]+(np.arange(w)+.5)*PX,lo[1]+(np.arange(h)+.5)*PX); ins=shapely.contains_xy(trot,gx,gz)
    zone_=shapely.box(lo[0],lo[1],hi[0],hi[1])
    for j in BT.query(zone_): ins&=~shapely.contains_xy(bat[j].buffer(.42),gx,gz)
    for j in ot.query(zone_.buffer(2)): ins&=np.hypot(gx-OB[j][0],gz-OB[j][1])>OR[j]+.33
    dist=distance_transform_edt(ins)*PX; libre=ins
    def cell(n): x,z=NP[n][0],NP[n][2]; return int((z-lo[1])/PX),int((x-lo[0])/PX)
    def proche(c):
        if libre[c]: return c
        i,j=np.nonzero(libre); m=((i-c[0])**2+(j-c[1])**2).argmin(); return int(i[m]),int(j[m])
    def vue(a,b):
        n=int(max(abs(a[0]-b[0]),abs(a[1]-b[1]))*2)+1; I=np.round(np.linspace(a[0],b[0],n)).astype(int); J=np.round(np.linspace(a[1],b[1],n)).astype(int); return libre[I,J].all()
    ang_=lambda n:math.atan2(NP[n][2]-N[k][1],NP[n][0]-N[k][0]); Ls=sorted(L,key=lambda q:ang_(q[2])); par=[(Ls[i],Ls[(i+1)%len(Ls)]) for i in range(len(Ls))]
    for A,B in par:
        if A[0]==B[0] and len(nd[k])>1 and E[A[0]].half>0: continue
        nk+=1; a,b=proche(cell(A[2])),proche(cell(B[2])); Q=[(0,a)]; G={a:0}; pv={}; ok=False
        while Q:
            f,c=heapq.heappop(Q)
            if c==b: ok=True; break
            for di,dj in((1,0),(-1,0),(0,1),(0,-1),(1,1),(1,-1),(-1,1),(-1,-1)):
                n=(c[0]+di,c[1]+dj)
                if not(0<=n[0]<h and 0<=n[1]<w) or not libre[n]: continue
                g=G[c]+math.hypot(di,dj)*(1+.8/(.3+dist[n]))
                if g<G.get(n,1e9): G[n]=g; pv[n]=c; heapq.heappush(Q,(g+math.hypot(n[0]-b[0],n[1]-b[1]),n))
        if not ok: man+=1; continue
        c=b; path=[b]
        while c!=a: c=pv[c]; path.append(c)
        path=path[::-1]; sm=[path[0]]; i=0
        while i<len(path)-1:
            j=len(path)-1
            while j>i+1 and not vue(path[i],path[j]): j-=1
            sm.append(path[j]); i=j
        last=A[2]
        for c in sm: x,z=lo[0]+(c[1]+.5)*PX,lo[1]+(c[0]+.5)*PX; n=noeud(x,float(H([(x,z)])[0])+SW,z); LP.append((last,n,-1)); last=n
        LP.append((last,B[2],-1))
# allées du parc
import sites
from scipy.spatial import cKDTree
base=len(NP); tr=cKDTree(np.array(NP)[:,[0,2]]); pk=[]
for pts,w in sites.PARC:
    l=sites.courbe(pts,.1); q=catmull(pts,5.); last=None
    for x,z in q:
        n=noeud(x,float(H([(x,z)])[0])+.1,z); pk.append(n)
        if last is not None: LP.append((last,n,-1))
        last=n
A=np.array(NP); kt=cKDTree(A[base:][:,[0,2]])
for i in range(base,len(NP)):
    d,j=tr.query(A[i,[0,2]]); 
    if d<9: LP.append((i,int(j),-1))
for a,b in kt.query_pairs(4.): LP.append((base+a,base+b,-1))
# contrôle : aucun lien ne traverse un mur
ko=0; good=[]
for a,b,z in LP:
    l=LineString([(NP[a][0],NP[a][2]),(NP[b][0],NP[b][2])]); 
    if any(bat[j].buffer(-.05).intersects(l) for j in BT.query(l)): ko+=1; continue
    if l.distance(Point(-318.,138.))<6.3: ko+=1; continue   # kiosque à musique
    if z<0 and l.intersection(road).length>.4: ko+=1; continue   # jamais de traversée hors passage
    if a!=b: good.append((a,b,z))
from scipy.sparse import coo_matrix; from scipy.sparse.csgraph import connected_components
g=np.array(good); nn,lab=connected_components(coo_matrix((np.ones(len(g)),(g[:,0],g[:,1])),(len(NP),)*2),directed=False); cnt=np.bincount(lab)
print("piétons : nœuds",len(NP),"liens",len(good),"passages",CZ,"angles",nk,"sans chemin",man,"liens refusés",ko,"composantes",nn,"principale",cnt.max())
keep=lab==cnt.argmax(); new=np.cumsum(keep)-1; NP=[NP[i] for i in range(len(NP)) if keep[i]]; good=[(int(new[a]),int(new[b]),z) for a,b,z in good if keep[a]]
r=lambda a,n=2:[round(float(x),n) for x in np.ravel(a)]
json.dump(dict(chemins=[dict(g=0 if c["g"]=="voie" else 1,p=r(c["p"]),v=r(c["v"],1),L=round(c["L"],3),suite=c["suite"],conf=c["conf"],n=str(c["n"]),za=c["za"],zb=c["zb"],e=c.get("e",-1),sd=c.get("sd",0),tour=round(c.get("tour",0.),2),de=c.get("de",-1),vers=c.get("vers",-1),prio=c.get("prio",0),cls=c.get("cls","")) for c in CH],phases=PH,pn=r(NP),pl=[x for l in good for x in l]),open(TMP+"/reseau.json","w"),separators=(",",":"))
