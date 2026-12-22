"""Implantation du mobilier urbain, des arbres, des voitures en stationnement et du graphe de circulation."""
import pickle,json,math,random,numpy as np,shapely
from shapely.geometry import Point,LineString,Polygon,box
from shapely.ops import unary_union
from shapely.strtree import STRtree
from plan import *
from geo import *
P=pickle.load(open(TMP+"/plan.pkl","rb")); S=pickle.load(open(TMP+"/sol.pkl","rb")); E=S["E"]; H=HeightField(E); road=P["road"]; R=random.Random(42)
from sol_util import frame
IT=[]; used=[]
class Occ:
    """Grille d'occupation : garantit qu'aucun objet n'en traverse un autre."""
    def __init__(s): s.g={}
    def ok(s,x,z,r):
        for i in range(int((x-3)//3),int((x+3)//3)+1):
            for j in range(int((z-3)//3),int((z+3)//3)+1):
                for a,b,c in s.g.get((i,j),()):
                    if (a-x)**2+(b-z)**2<(r+c)**2: return False
        return True
    def add(s,x,z,r): s.g.setdefault((int(x//3),int(z//3)),[]).append((x,z,r))
O=Occ(); BT=STRtree([b["poly"] for b in P["B"]]); BP=[b["poly"] for b in P["B"]]
rb=shapely.prepared.prep(road); RIEN=[]
def put(t,p,rot=0.,y=None,r=.4,s=1.,free=True,chk=True,dy=SW,**k):
    x,z=float(p[0]),float(p[1])
    if chk and not O.ok(x,z,r): return False
    if free and any(BP[j].distance(Point(x,z))<r*.8 for j in BT.query(Point(x,z).buffer(r+.5))): return False
    O.add(x,z,r); IT.append(dict(t=t,x=round(x,3),z=round(z,3),y=round(float(H([(x,z)])[0])+dy if y is None else y,3),r=round(rot,4),s=round(s,3),**k)); return True
ang=lambda v:math.atan2(-v[1],v[0])   # lacet Godot dont l'axe X local suit v
LAMPS=[]
def lamp(t,p,rot,h,col,pw,**k):
    if put(t,p,rot,r=.35,**k): i=IT[-1]; LAMPS.append((i["x"],i["z"],i["y"],h,col,pw)); return True
CH,BL,OR=(1.,.78,.50),(1.,.93,.80),(1.,.66,.34)
nd={}
for e in E:
    for k in(e.a,e.b): nd.setdefault(k,[]).append(e)
# feux tricolores
FEUX=[]
for k,v in nd.items():
    big=[e for e in v if e.cls in("bd","av","pont")]
    if len([e for e in v if e.half>0])>=3 and len(big)>=2 and k!="O":
        FEUX.append(k)
        for e in v:
            if e.half<=0: continue
            end=0 if e.a==k else 1; s=(e.ta+4.4) if end==0 else (e.len-e.tb-4.4)
            if e.len<30: continue
            p,t,r=frame(e,np.array([s])); sd=-1 if end==0 else 1; q=p[0]+r[0]*sd*(e.half+.55); f=t[0]*(-1 if end==1 else 1); put("feu",q,ang(f)-math.pi/2,r=.3,chk=False,noeud=k,arete=e.i,bout=end)
for e in E:
    if e.half<=0 and e.cls!="pieton": continue
    z=zone(*e.pts[len(e.pts)//2]); s0,s1=e.ta+3,e.len-e.tb-3; L=s1-s0
    if L<8: continue
    zeb=getattr(e,"zebra",[]) or []; nearz=lambda s,d=3.2: any(abs(s-q)<d for q in zeb)
    kind={"centre":"lanterne","butte":"applique" if e.cls in("ruelle","pieton") else "lanterne","maritime":"lampadaire2","rive":"lampadaire"}.get(z,"lampadaire"); step={"lanterne":22,"applique":17,"lampadaire":29,"lampadaire2":28}[kind]
    # éclairage
    if e.cls=="pont": pass
    else:
        n=max(1,round(L/step)); 
        for i in range(n):
            s=s0+(i+.5)*L/n; sides=(-1,1) if e.cls=="bd" else ((1,) if i%2 else (-1,))
            for sd in sides:
                p,t,r=frame(e,np.array([s])); q=p[0]+r[0]*sd*(e.half+.62 if kind!="applique" else e.half+e.walk-.02); rot=ang(-r[0]*sd)
                if kind=="applique":
                    b=[j for j in BT.query(Point(q).buffer(.9))]
                    if not b: lamp("lanterne",p[0]+r[0]*sd*(e.half+e.walk-.5),rot,4.,CH,.8); continue
                    lamp("applique",q,rot,3.6,CH,.75,free=False,dy=SW+3.3)
                else: lamp(kind,q,rot,{"lanterne":4.2,"lampadaire":8.2,"lampadaire2":7.4}[kind],{"lanterne":CH,"lampadaire":BL if z=="affaires" else OR,"lampadaire2":CH}[kind],{"lanterne":1.,"lampadaire":1.5,"lampadaire2":1.35}[kind])
    if e.cls in("dock","pont"): continue
    # arbres d'alignement
    ts={"bd":10.5,"av":11.5,"rue":17. if z in("residence","maritime") else 0,"ruelle":0,"pieton":0}.get(e.cls,0)
    if z=="docks": ts=0
    if z=="affaires": ts*=1.25
    if ts:
        kind="palmier" if (z=="maritime" and e.cls in("av","bd")) else ("platane" if e.cls in("bd","av") else R.choice(["tilleul","jacaranda"]))
        if "Lône" in e.name: kind="pin"
        n=int(L/ts)
        for i in range(n):
            s=s0+(i+.5)*L/n+R.uniform(-.4,.4)
            if nearz(s,5): continue
            for sd in(-1,1):
                if R.random()<.07: continue
                p,t,r=frame(e,np.array([s])); q=p[0]+r[0]*sd*(e.half+1.05); put(kind,q,R.uniform(0,6.28),r=.75,s=R.uniform(.85,1.15))
    # stationnement
    if e.park>0:
        for sd in(-1,1):
            if e.park<2 and sd<0 and e.half<5: continue
            s=s0+7
            while s<s1-6:
                if not nearz(s,8) and R.random()<.74 and e.half>4.4: 
                    p,t,r=frame(e,np.array([s])); w=1.05; q=p[0]+r[0]*sd*(e.half-w-.12); d=t[0]*(1 if sd>0 else -1); put("voiture",q,ang(d)-math.pi/2,r=1.2,free=False,dy=0.,g=R.randrange(8),c=R.randrange(12))
                s+=R.uniform(5.7,6.4)
    # bancs, corbeilles, coffrets, bornes, parcmètres, panneaux
    s=s0+4
    while s<s1-3:
        sd=R.choice((-1,1)); p,t,r=frame(e,np.array([s])); of=e.half+.7; q=p[0]+r[0]*sd*of; rot=ang(-r[0]*sd); w=e.walk
        if not nearz(s):
            c=R.random()
            if c<.20 and w>=3.2: put("banc",p[0]+r[0]*sd*(e.half+1.0),rot+math.pi/2+(math.pi if R.random()<.5 else 0),r=1.0)
            elif c<.40 and w>2: put("corbeille",q,rot,r=.35)
            elif c<.48 and w>=3: put(R.choice(["coffret1","coffret2"]),p[0]+r[0]*sd*(e.half+e.walk-.35),rot+math.pi/2,r=.5)
            elif c<.56 and e.park>0: put("horodateur",q,rot,r=.25)
            elif c<.62: put("bouche_incendie",q,rot,r=.3)
            elif c<.72: put("panneau",q,ang(t[0]*sd)-math.pi/2+math.pi,r=.25,g=R.choice([1,5,6,1,5]))
            elif c<.80 and w>=3: put("arceaux",p[0]+r[0]*sd*(e.half+.9),rot,r=1.3)
            elif c<.86 and w>=3.2: put("scooter",p[0]+r[0]*sd*(e.half+.85),rot+R.uniform(-.3,.3),r=.9,c=R.randrange(8))
            elif c<.91 and w>=3 and z in("centre","maritime","affaires"): put("jardiniere",q,rot,r=.8)
            elif c<.95 and w>=4 and z in("centre","maritime","affaires"): put("mupi",p[0]+r[0]*sd*(e.half+1.0),ang(t[0]),r=.9,g=8+R.randrange(8))
        s+=R.uniform(5,11)
    if e.cls in("av","bd") and L>90 and z!="rive":   # arrêt de bus
        for sd in(-1,1):
            s=s0+L*(.35 if sd>0 else .65)
            for _ in range(6):
                p,t,r=frame(e,np.array([s]))
                if put("abribus",p[0]+r[0]*sd*(e.half+e.walk-1.35),ang(-r[0]*sd)-math.pi/2+math.pi,r=2.0): break
                s+=5
    # terrasses de café contre les façades
    if z in("centre","maritime","butte") and e.walk>=3.2:
        s=s0+8
        while s<s1-8:
            if R.random()<(.34 if z!="butte" else .2):
                sd=R.choice((-1,1)); p,t,r=frame(e,np.array([s]))
                if BT.query(Point(p[0]+r[0]*sd*(e.half+e.walk+1.2)),predicate="intersects").size and e.walk>=4.4 or R.random()<.25:
                    for k in range(R.choice([2,3,4])): p,t,r=frame(e,np.array([s+k*2.1])); put("terrasse",p[0]+r[0]*sd*(e.half+e.walk-.95),ang(t[0])+R.uniform(-.2,.2),r=.85,g=R.randrange(3))
                    s+=9
            s+=R.uniform(9,18)
    # plaques d'égout sur la chaussée
    if e.half>0:
        s=s0+5
        while s<s1: p,t,r=frame(e,np.array([s])); u=R.uniform(-.55,.55)*(e.half-1); put("plaque",p[0]+r[0]*u,R.uniform(0,6.28),r=.05,chk=False,free=False,dy=.004); s+=R.uniform(22,48)
# potelets aux angles
for k,v in nd.items():
    if zone(*N[k][:2]) not in("centre","maritime","butte"): continue
    c=Point(N[k][:2]); ring=road.buffer(.45).boundary.intersection(c.buffer(max(e.half for e in v)+13))
    for l in(ring.geoms if hasattr(ring,"geoms") else [ring]):
        if l.length<4 or l.length>40: continue
        for i in range(int(l.length/1.7)):
            q=np.array(l.interpolate(i*1.7+.4).coords[0]); near=min(((abs(e.len-(e.tb+2.4)-s) if e.b==k else abs(e.ta+2.4-s)) for e in v if e.half>0 for s in [e.line.project(Point(q))]),default=9)
            if near>2.6 and near<9: put("potelet",q,0,r=.12)
# terre-pleins plantés
for i,q in S["MED"]:
    e=E[i]; L=e.line.length; z=zone(*e.pts[len(e.pts)//2]); mid=LineString(e.pts); a,b=q.bounds[:2],q.bounds[2:]
    s=0.
    while s<L:
        p=np.array(mid.interpolate(s).coords[0])
        if q.buffer(-.4).contains(Point(p)): put("palmier" if z in("maritime","affaires","centre") else "platane",p,R.uniform(0,6.28),r=.7,s=R.uniform(.9,1.2),dy=.16)
        s+=9.5
    s=4.5
    while s<L:
        p=np.array(mid.interpolate(s).coords[0])
        if q.buffer(-.3).contains(Point(p)): put(R.choice(["arbuste","arbuste","massif"]),p,R.uniform(0,6.28),r=.7,dy=.16,s=R.uniform(.7,1.1))
        s+=R.uniform(2.2,4)
# jardins des cours
for c,g in zip(P["courts"],S["garden"]):
    if g is None or g.is_empty: continue
    f=None
    for a in polys(g):
        n=int(a.area/75); x0,y0,x1,y1=a.bounds; k=t=0
        while k<n and t<n*8:
            t+=1; p=(R.uniform(x0,x1),R.uniform(y0,y1))
            if not a.buffer(-1.6).contains(Point(p)): continue
            r=shapely.segmentize(c["poly"].exterior,4); 
            if f is None:
                from scipy.spatial import cKDTree
                cc=np.array(r.coords); hh=H(cc)+SW; tr=cKDTree(cc)
                def f(q): d,i=tr.query([q],k=12); w=1/(d+.02)**3; return float((hh[i]*w).sum(1)[0]/w.sum(1)[0])
            ty=R.choice(["tilleul","jacaranda","tilleul","arbuste","arbuste","massif"] if c["zone"]!="butte" else ["olivier","arbuste","olivier","pin","massif"])
            if put(ty,p,R.uniform(0,6.28),y=f(p)-.03,r=1.9 if ty not in("arbuste","massif") else .8,s=R.uniform(.8,1.2)): k+=1
# promenade du front de mer
pr=P["prom"]; edge=P["filled"].buffer(11.6).boundary.intersection(pr)
for l in(edge.geoms if hasattr(edge,"geoms") else [edge]):
    if l.length<12: continue
    for i in range(int(l.length/9)):
        s=i*9+4; q=np.array(l.interpolate(s).coords[0]); q2=np.array(l.interpolate(min(l.length,s+.5)).coords[0]); t=(q2-q)/max(np.hypot(*(q2-q)),1e-6); nr=np.array([-t[1],t[0]]); sg=1 if Point(q+nr*6).distance(P["filled"])<Point(q-nr*6).distance(P["filled"]) else -1; inn=nr*sg
        if i%3==0: lamp("lanterne2",q+inn*.4,ang(inn),4.2,CH,1.1,y=6+SW)
        elif i%3==1: put("banc",q+inn*1.2,ang(-inn)+math.pi/2*1,y=6+SW,r=1.0)
        else: put("palmier",q+inn*6.0,R.uniform(0,6.28),y=6+SW,r=.8,s=R.uniform(.9,1.25))
# bord supérieur des môles
import sites; sites.plantes(put,lamp,P,R,H)
json.dump(IT,open(TMP+"/mobilier.json","w")); pickle.dump(LAMPS,open(TMP+"/lampes.pkl","wb"))
from collections import Counter; print(len(IT),Counter(i["t"] for i in IT).most_common()); print("feux",len(FEUX))
# --- graphe de circulation
G=dict(noeuds={k:[*v[:2],v[2] if len(v)>2 else 6.] for k,v in N.items()},aretes=[dict(a=e.a,b=e.b,cls=e.cls,nom=e.name,demi=e.half,trottoir=e.walk,park=e.park,med=e.median,voies=e.lanes,ta=round(e.ta,2),tb=round(e.tb,2),long=round(e.len,2),feu=[e.a in FEUX,e.b in FEUX],zebra=[round(q,2) for q in(getattr(e,"zebra",None) or [])],p=[[round(float(a),2),round(float(y),2),round(float(b),2)] for (a,b),y in zip(e.pts,e.y)]) for e in E])
json.dump(G,open(TMP+"/graphe.json","w"),separators=(",",":"))
