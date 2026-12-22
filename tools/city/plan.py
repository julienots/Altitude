"""Plan de Port Azur : réseau de rues, îlots, parcelles, relief. Produit plan.pkl (géométrie shapely) pour les autres étapes.
x vers l'est, z vers le sud. La mer est au sud (y=0), les rues à y=6, le plateau de la Butte à y=14."""
import math, os, pickle, sys
import numpy as np
from scipy.spatial import cKDTree
from shapely.geometry import Polygon, LineString, Point, MultiPolygon, box
from shapely.ops import unary_union, split, polygonize
from shapely import affinity
import random

TMP = os.environ.get("VILLE_TMP", "/tmp/claude-0/s/270480241889/scratchpad/ville/data")
SW = 0.14  # relief des trottoirs

# classe : (demi-chaussée, trottoir, voies par sens, stationnement par côté, revêtement)
CLASSES = {
    "bd":   dict(half=8.6, walk=5.0, lanes=2, park=0.0, mat="asphalte", median=2.4),
    "av":   dict(half=5.8, walk=4.5, lanes=1, park=2.3, mat="asphalte", median=0),
    "rue":  dict(half=4.6, walk=3.2, lanes=1, park=1.2, mat="asphalte", median=0),
    "ruelle": dict(half=2.6, walk=1.7, lanes=1, park=0.0, mat="paves", median=0),
    "pieton": dict(half=0.0, walk=3.4, lanes=0, park=0.0, mat="dalles", median=0),
    "pont": dict(half=7.6, walk=3.0, lanes=2, park=0.0, mat="asphalte", median=0),
    "dock": dict(half=6.0, walk=2.0, lanes=1, park=0.0, mat="asphalte", median=0),
}
N = {  # nom : (x, z, y)
    "O": (0, 0), "A1": (-14, -168), "A2": (-34, -315), "A3": (-56, -470), "N4": (-66, -625),
    "D1": (128, -128), "D2": (246, -262), "D3": (366, -402), "N6": (330, -585), "N7": (548, -545),
    "E1": (182, -22), "E2": (346, -52), "E3": (520, -66), "N10": (700, -40),
    "S1": (134, 122), "S2": (236, 226), "M8": (322, 326),
    "V1": (8, 164), "V2": (22, 306), "M6": (44, 452),
    "P1": (-172, 12), "P2": (-318, 34), "P3": (-458, 30), "M0": (-582, 52),
    "Q1": (-124, -118), "Q2": (-232, -226, 14),
    "W1": (-158, 138), "W2": (-180, 262), "M4": (-206, 446), "X1": (-446, 236), "X2": (-318, 262), "M3": (-344, 410),
    "M1": (-566, 186), "M2": (-498, 306), "M5": (-84, 462), "M7": (190, 408), "M9": (372, 292),
    "V3": (-88, 292), "S3": (128, 268),
    "N0": (-592, -150), "N1": (-572, -400), "N2": (-440, -590), "N3": (-240, -650), "N5": (140, -610),
    "N8": (720, -372), "N9": (724, -200), "N11": (676, 130), "N12": (612, 290),
    "K1": (352, 146), "K2": (508, 132), "K3": (490, 290),
    "F1": (546, -250), "F2": (400, -196), "B1": (112, -300), "B2": (150, -446),
    "T1": (-196, -436, 14), "T2": (-318, -478, 14), "T5": (-446, -398, 14), "T6": (-452, -150, 14), "T7": (-326, -176, 14),
    "T8": (-336, -318, 14), "T9": (-222, -330, 14), "TA": (-452, -272, 14),
    "C1": (-61, -548), "C2": (146, -528), "C3": (347, -496), "H1": (264, -39), "J1": (434, -62), "J2": (430, 140),
    "R1": (-196, -548), "R2": (-330, -560),
    "BW": (-884, 118, 8), "L1": (-918, 226, 8), "L2": (-985, 352, 11), "L3": (-1088, 452, 17), "L4": (-1172, 548, 24),
    "L0": (-930, -40, 9), "LN": (-955, -230, 13),
    "G1": (474, 420), "G2": (474, 590), "G3": (730, 420), "G4": (730, 620), "G0": (730, 290),
}
Ed = [  # de, vers, classe, nom, points intermédiaires
    ("O","A1","av","Avenue du Nord",[]), ("A1","A2","av","Avenue du Nord",[]), ("A2","A3","av","Avenue du Nord",[]), ("A3","C1","av","Avenue du Nord",[]), ("C1","N4","av","Avenue du Nord",[]), ("C1","C2","rue","Rue des Lilas",[]), ("C2","C3","rue","Rue des Lilas",[]), ("N0","T6","rue","Rampe de la Lône",[]), ("H1","S2","rue","Rue du Grand-Pavois",[(258,90)]), ("J1","J2","rue","Rue Fresnel",[]), ("R2","T2","pieton","Escaliers des Treilles",[]),
    ("O","D1","av","Rue Montgolfier",[]), ("D1","D2","av","Rue Montgolfier",[]), ("D2","D3","av","Rue Montgolfier",[]), ("D3","N7","rue","Allée du Stade",[]),
    ("O","E1","bd","Avenue Hélion",[]), ("E1","H1","bd","Avenue Hélion",[]), ("H1","E2","bd","Avenue Hélion",[]), ("E2","J1","bd","Avenue Hélion",[]), ("J1","E3","bd","Avenue Hélion",[]), ("E3","N10","bd","Avenue Hélion",[]),
    ("O","S1","av","Cours des Arsenaux",[]), ("S1","S2","av","Cours des Arsenaux",[]), ("S2","M8","av","Cours des Arsenaux",[]),
    ("O","V1","bd","Avenue de la Mer",[]), ("V1","V2","bd","Avenue de la Mer",[]), ("V2","M6","bd","Avenue de la Mer",[]),
    ("O","P1","bd","Boulevard du Parc",[]), ("P1","P2","bd","Boulevard du Parc",[(-245,30)]), ("P2","P3","bd","Boulevard du Parc",[]), ("P3","M0","bd","Boulevard du Parc",[]),
    ("O","Q1","av","Montée de la Butte",[]), ("Q1","Q2","rue","Montée de la Butte",[]),
    # première ceinture
    ("A1","D1","rue","Rue des Cordiers",[(62,-166)]), ("D1","E1","rue","Rue des Cordiers",[(170,-84)]), ("E1","S1","rue","Rue de l'Horloge",[(176,56)]),
    ("S1","V1","rue","Rue de l'Horloge",[(76,160)]), ("V1","W1","rue","Rue Jean-Mermoz",[(-74,158)]), ("W1","P1","rue","Rue du Kiosque",[]),
    ("P1","Q1","rue","Rue des Tanneurs",[(-162,-60)]), ("Q1","A1","rue","Rue des Tanneurs",[(-74,-158)]),
    # sud, parc et front de mer
    ("W1","W2","rue","Rue du Kiosque",[]), ("W2","X2","rue","Rue des Embruns",[]), ("X2","X1","rue","Rue des Embruns",[]), ("X1","P3","rue","Rue des Platanes",[(-462,130)]),
    ("X1","M1","rue","Rue des Embruns",[]), ("X1","M2","rue","Rue des Palmes",[]), ("X2","M3","rue","Rue du Vieux-Lavoir",[]), ("W2","M4","rue","Rue du Casino",[]),
    ("W2","V3","rue","Rue Garance",[(-134,284)]), ("V3","V2","rue","Rue Garance",[]), ("V3","M5","ruelle","Passage des Mouettes",[]), ("V2","S3","rue","Rue Garance",[]), ("S3","S2","rue","Rue Garance",[]),
    ("S3","M7","rue","Rue des Voiliers",[]), ("S2","K1","rue","Rue des Forges",[]), ("K1","E2","rue","Rue des Forges",[]), ("K1","J2","rue","Rue de la Douane",[]), ("J2","K2","rue","Rue de la Douane",[]),
    ("K1","M9","rue","Rue du Transit",[]), ("K2","E3","rue","Rue des Ateliers",[]), ("K2","K3","rue","Rue des Ateliers",[]), ("K2","N11","rue","Rue de la Douane",[]), ("V1","V3","ruelle","Rue des Lampistes",[(-50,232)]),
    # boulevard maritime
    ("M0","M1","av","Quai de la Lône",[]), ("M1","M2","av","Boulevard Maritime",[]), ("M2","M3","av","Boulevard Maritime",[(-424,370)]), ("M3","M4","av","Boulevard Maritime",[]),
    ("M4","M5","av","Boulevard Maritime",[]), ("M5","M6","av","Boulevard Maritime",[]), ("M6","M7","av","Boulevard Maritime",[(120,436)]), ("M7","M8","av","Boulevard Maritime",[]), ("M8","M9","av","Boulevard Maritime",[]),
    ("M9","K3","av","Quai des Docks",[]), ("K3","N12","av","Quai des Docks",[]), ("N12","G0","dock","Quai des Docks",[]),
    # ceinture nord
    ("M0","N0","av","Quai de la Lône",[]), ("N0","N1","av","Quai de la Lône",[]), ("N1","N2","av","Boulevard Carnot",[(-520,-510)]), ("N2","N3","av","Boulevard Carnot",[]), ("N3","N4","av","Boulevard Carnot",[]),
    ("N4","N5","av","Boulevard Carnot",[]), ("N5","N6","av","Boulevard Carnot",[(236,-606)]), ("N6","N7","av","Boulevard Carnot",[]), ("N7","N8","av","Boulevard Carnot",[(656,-476)]), ("N8","N9","av","Boulevard Carnot",[]),
    ("N9","N10","av","Boulevard Carnot",[]), ("N10","N11","av","Boulevard des Industries",[]), ("N11","N12","av","Boulevard des Industries",[]),
    # affaires
    ("D2","E2","av","Rue de la Bourse",[(312,-166)]), ("D2","A2","rue","Rue de la Bourse",[]) if False else ("D2","B1","rue","Rue du Télégraphe",[]), ("B1","A2","rue","Rue du Télégraphe",[]), ("B1","D1","rue","Rue Ampère",[(114,-210)]),
    ("B1","B2","rue","Rue Ampère",[]), ("B2","A3","rue","Rue des Écoles",[]), ("B2","D3","rue","Rue des Écoles",[(262,-440)]), ("B2","C2","rue","Rue Ampère",[]), ("C2","N5","rue","Rue Ampère",[]),
    ("D3","C3","rue","Rue des Sports",[]), ("C3","N6","rue","Rue des Sports",[]), ("D3","F1","rue","Rue du Stade",[(470,-338)]) , ("F1","N9","rue","Rue du Stade",[]), ("F1","E3","rue","Rue des Turbines",[]), ("F2","E2","rue","Rue Volta",[]), ("F2","F1","rue","Rue des Turbines",[(474,-206)]), ("F2","D2","rue","Rue des Turbines",[]),
    # la Butte
    ("Q2","T7","ruelle","Rue Haute",[]), ("T7","T6","rue","Rue du Moulin",[]), ("T6","P3","rue","Rampe du Moulin",[]), ("T7","T8","ruelle","Rue des Potiers",[(-314,-246)]), ("T8","T9","ruelle","Rue Saint-Elme",[(-280,-338)]),
    ("T9","Q2","ruelle","Rue du Belvédère",[]), ("T9","T1","ruelle","Rue du Belvédère",[]), ("T8","T2","ruelle","Rue des Potiers",[]), ("T1","T2","rue","Rue des Remparts",[]), ("T2","T5","rue","Rue des Remparts",[]),
    ("T8","TA","ruelle","Rue de la Treille",[(-396,-300)]), ("T6","TA","ruelle","Rue du Puits",[]), ("TA","T5","ruelle","Rue du Puits",[]), ("T5","N1","rue","Rampe des Remparts",[]), ("T1","A3","rue","Rampe Sainte-Anne",[]),
    ("T7","P2","pieton","Escaliers de la Butte",[]), ("T9","A2","pieton","Escaliers du Belvédère",[(-120,-326)]),
    ("T1","R1","pieton","Escaliers des Remparts",[]), ("R1","N3","rue","Rue des Jacarandas",[]), ("R1","R2","rue","Rue des Jacarandas",[]), ("R2","N2","rue","Rue des Jacarandas",[]), ("R1","A3","rue","Rue des Jacarandas",[(-120,-536)]),
    # rive ouest
    ("M0","BW","pont","Pont des Embruns",[]), ("BW","L1","rue","Quai des Villas",[]), ("L1","L2","rue","Quai des Villas",[]), ("L2","L3","rue","Route du Phare",[]), ("L3","L4","rue","Route du Phare",[]),
    ("BW","L0","rue","Chemin des Pins",[]), ("L0","LN","rue","Chemin des Pins",[]),
    # môles
    ("K3","G1","dock","Môle Est",[]), ("G1","G2","dock","Môle Est",[]), ("G0","G3","dock","Môle Neuf",[]), ("G3","G4","dock","Môle Neuf",[]),
]

def catmull(P, step=2.0):
    P = np.array(P, float)
    if len(P) == 2:
        n = max(2, int(np.linalg.norm(P[1]-P[0])/step)+1)
        return P[0]+(P[1]-P[0])*np.linspace(0,1,n)[:,None]
    Q = np.vstack([2*P[0]-P[1], P, 2*P[-1]-P[-2]]); out=[]
    for i in range(1,len(Q)-2):
        p0,p1,p2,p3=Q[i-1:i+3]; n=max(2,int(np.linalg.norm(p2-p1)/step)+1)
        for t in np.linspace(0,1,n)[:-1]:
            out.append(.5*((2*p1)+(-p0+p2)*t+(2*p0-5*p1+4*p2-p3)*t*t+(-p0+3*p1-3*p2+p3)*t**3))
    out.append(P[-1]); return np.array(out)

def smooth(a,b,x):
    t=np.clip((np.asarray(x,float)-a)/(b-a),0,1); return t*t*(3-2*t)

class Edge: pass

def build_edges():
    """Chaque arête : tracé dont la tangente suit la rue de même nom de l'autre côté du nœud."""
    deg={}
    for e in Ed:
        for k in e[:2]: deg.setdefault(k,[]).append(e)
    E=[]
    for i,(a,b,c,name,mid) in enumerate(Ed):
        e=Edge(); e.i=i; e.a=a; e.b=b; e.cls=c; e.name=name; e.__dict__.update(CLASSES[c])
        pa,pb=np.array(N[a][:2],float),np.array(N[b][:2],float)
        pts=[pa]+[np.array(m,float) for m in mid]+[pb]
        # prolongement tangent
        def ext(k,me,p,q):
            for o in deg[k]:
                if o is not me and o[3]==name and k!="O":
                    other=o[4][0] if (o[0]==k and o[4]) else (o[4][-1] if (o[1]==k and o[4]) else N[o[1] if o[0]==k else o[0]][:2])
                    return np.array(other,float)
            return 2*p-q
        P=[ext(a,Ed[i],pa,pts[1])]+pts+[ext(b,Ed[i],pb,pts[-2])]
        Q=np.array(P); out=[]
        for j in range(1,len(Q)-2):
            p0,p1,p2,p3=Q[j-1:j+3]; L=np.linalg.norm(p2-p1); n=max(2,int(L/2)+1)
            m1=(p2-p0)/max(np.linalg.norm(p2-p0),1e-6)*L; m2=(p3-p1)/max(np.linalg.norm(p3-p1),1e-6)*L
            if j==1 and np.allclose(p0,2*p1-p2): m1=p2-p1
            if j==len(Q)-3 and np.allclose(p3,2*p2-p1): m2=p2-p1
            for t in np.linspace(0,1,n)[:-1]:
                out.append((2*t**3-3*t*t+1)*p1+(t**3-2*t*t+t)*m1+(-2*t**3+3*t*t)*p2+(t**3-t*t)*m2)
        out.append(Q[-2]); e.pts=np.array(out)
        ls=LineString(e.pts); n=max(3,int(ls.length/2)+1)
        e.pts=np.array([ls.interpolate(s).coords[0] for s in np.linspace(0,ls.length,n)])
        e.s=np.linspace(0,ls.length,n); e.len=ls.length; e.line=LineString(e.pts)
        ya=N[a][2] if len(N[a])>2 else 6.; yb=N[b][2] if len(N[b])>2 else 6.
        e.ya,e.yb=float(ya),float(yb)
        flat=min(20,e.len*.2)
        if c=="pont": e.y=ya+(yb-ya)*e.s/e.len+12*np.sin(np.pi*np.clip((e.s-14)/(e.len-28),0,1))**1.2
        elif c=="pieton" and ya!=yb:
            mid_s={"Escaliers de la Butte":.42,"Escaliers du Belvédère":.30,"Escaliers des Remparts":.5,"Escaliers des Treilles":.5}[name]*e.len; w=11.
            e.y=ya+(yb-ya)*np.clip((e.s-(mid_s-w))/(2*w),0,1); e.stairs=(mid_s-w,mid_s+w)
        else: e.y=ya+(yb-ya)*smooth(flat,e.len-flat,e.s)*1.0
        E.append(e)
    return E

ISLAND=20.0; RING=34.0   # giratoire de la place centrale

def polys(g):
    if g.is_empty: return []
    return [p for p in (g.geoms if hasattr(g,"geoms") else [g]) if p.geom_type=="Polygon" and p.area>.5]

class HeightField:
    """Altitude des rues : celle de l'échantillon d'axe le plus proche, dans la zone d'influence de chaque rue."""
    def __init__(s,E):
        P=[];Y=[];I=[]
        for e in E: P.append(e.pts);Y.append(e.y);I.append(np.full(len(e.y),e.i))
        s.P=np.vstack(P); s.Y=np.concatenate(Y); s.I=np.concatenate(I); s.t=cKDTree(s.P)
    def __call__(s,q):
        q=np.atleast_2d(np.asarray(q,float)); d,i=s.t.query(q,k=4); w=1/(d+.05)**4
        return (s.Y[i]*w).sum(1)/w.sum(1)
    def edge(s,q):
        d,i=s.t.query(np.atleast_2d(q)); return s.I[i]

def geometry(E):
    road=[]; corr=[]
    for e in E:
        if e.half>0: road.append(e.line.buffer(e.half,cap_style="flat",quad_segs=6))
        corr.append(e.line.buffer(e.half+e.walk,cap_style="flat",quad_segs=6))
    for k,v in N.items():
        inc=[e for e in E if k in (e.a,e.b)]
        r=max(e.half for e in inc); c=max(e.half+e.walk for e in inc); p=Point(v[:2])
        if r>0 and len(inc)>1: road.append(p.buffer(r,quad_segs=10))
        if len(inc)>1: corr.append(p.buffer(c,quad_segs=10))
        if len(inc)==1 and k not in("G2","G4"): road.append(p.buffer(11,quad_segs=10)); corr.append(p.buffer(14,quad_segs=10))
    road.append(Point(0,0).buffer(RING,quad_segs=24)); corr.append(Point(0,0).buffer(RING+9,quad_segs=24))
    road=unary_union(road); corr=unary_union(corr)
    road=road.buffer(6,quad_segs=5).buffer(-6,quad_segs=5).buffer(-.3).buffer(.3,quad_segs=3).simplify(.03)
    corr=corr.buffer(3,quad_segs=4).buffer(-3,quad_segs=4).union(road.buffer(1.5)).simplify(.03)
    return road,corr

def coast():
    est=catmull([(-500,-1700),(-640,-1420),(-706,-1180),(-612,-960),(-566,-800),(-640,-620),(-618,-420),(-624,-150),(-616,60),(-604,180),(-545,318),(-430,416),(-300,466),(-140,494),(10,496),(120,474),(228,420),(300,384),(384,342)],8)
    port=[(384,640),(562,640),(562,330),(640,330),(640,668),(822,668),(822,300)]
    este=catmull([(822,300),(900,262),(1010,240),(1150,170),(1290,120),(1420,60),(1700,20)],8)
    e=Polygon(list(map(tuple,est))+port+list(map(tuple,este[1:]))+[(1700,-1700)]).buffer(0)
    ouest=catmull([(-690,-1700),(-800,-1440),(-905,-1190),(-846,-980),(-778,-800),(-858,-600),(-834,-430),(-850,-300),(-852,40),(-862,140),(-880,240),(-940,372),(-1040,486),(-1120,575),(-1168,626),(-1230,630),(-1290,560),(-1400,500),(-1700,470)],8)
    o=Polygon(list(map(tuple,ouest))+[(-1700,-1700)]).buffer(0)
    big=lambda g:max(polys(g),key=lambda q:q.area)
    return big(e),big(o)

def zone(x,z):
    """Quartier d'un point."""
    if x<-700: return "rive"
    if (x>560 and z>-75) or (x>395 and z>55) or z>300 and x>340: return "docks"
    if x<-90 and -500<z<8 and not (x>-150 and z>-60): return "butte"
    if z<-440 or (z<-300 and x<330 and x>-60) or x>560: return "residence"
    if x>90 and z<62: return "affaires"
    if z>262 and x<330: return "maritime"
    if x<-440 and z>8: return "maritime"
    return "centre"
NOMS={"rive":"Rive des Pins","docks":"Les Docks","butte":"La Butte","residence":"Les Jacarandas","affaires":"Quartier Hélion","maritime":"Front de mer","centre":"Centre"}

def chamfer(p,c):
    q=p.simplify(.35); r=q.buffer(-c,join_style="mitre").buffer(c,join_style="bevel")
    r=[g for g in polys(r)]
    return max(r,key=lambda g:g.area).simplify(.1) if r else None

def corners(p,ang=25):
    c=np.array(p.exterior.coords[:-1]); a=np.roll(c,1,0); b=np.roll(c,-1,0)
    u=c-a; v=b-c; t=np.degrees(np.abs(np.arctan2(u[:,0]*v[:,1]-u[:,1]*v[:,0],(u*v).sum(1))))
    return c[t>ang]

def ring_lots(p,depth,wmin,wmax,rng,gap=0.,skip=0.):
    """Découpe l'anneau bâti d'un îlot en parcelles, coupes perpendiculaires à la rue et loin des angles."""
    ring=p.exterior; L=ring.length; inner=p.buffer(-depth,join_style="mitre")
    band=p.difference(inner)
    cs=sorted(ring.project(Point(c)) for c in corners(p))
    if not cs: cs=[0.]
    # regrouper les angles proches (pans coupés)
    G=[[cs[0],cs[0]]]
    for c in cs[1:]:
        if c-G[-1][1]<9: G[-1][1]=c
        else: G.append([c,c])
    if len(G)>1 and G[0][0]+L-G[-1][1]<9: G[0][0]=G[-1][0]-L; G.pop()
    cuts=[]; m=depth*.55+rng.uniform(4,7)
    for i,g in enumerate(G):
        a=g[1]+m; b=(G[(i+1)%len(G)][0]+(L if i==len(G)-1 else 0))-m; w=b-a
        if w<0: 
            if w>-2*m+16: cuts.append((a+b)/2)
            continue
        n=max(1,round(w/rng.uniform(wmin,wmax))) if w>wmin*.7 else 0
        if n==0: cuts.append((a+b)/2); continue
        r=np.array([rng.uniform(.75,1.3) for _ in range(n)]); r=np.concatenate([[0],np.cumsum(r)/r.sum()])*w+a
        cuts+=list(r)
    lines=[]
    for s in cuts:
        s%=L; q=np.array(ring.interpolate(s).coords[0]); q2=np.array(ring.interpolate((s+.6)%L).coords[0]); q1=np.array(ring.interpolate((s-.6)%L).coords[0])
        t=q2-q1; t/=np.linalg.norm(t); n=np.array([-t[1],t[0]])
        if not p.contains(Point(q+n*.5)): n=-n
        lines.append(LineString([q-n*.5,q+n*(depth*1.45)]))
    g=MultiPolygon([q for q in polygonize(unary_union([band.boundary]+lines)) if band.buffer(.01).contains(q.representative_point())])
    out=[]
    for q in polys(g):
        if q.area<45: continue
        q=q.simplify(.05)
        if gap: q=max(polys(q.buffer(-gap,join_style="mitre")) or [q],key=lambda k:k.area)
        out.append(q)
    return out,inner

def main():
    rng=random.Random(11); np.random.seed(7)
    E=build_edges(); road,corr=geometry(E); H=HeightField(E); est,ouest=coast()
    cc=polys(corr); filled=unary_union([Polygon(g.exterior) for g in cc])
    blocks=[Polygon(r) for g in cc for r in g.interiors if Polygon(r).area>150]
    # promenade, quais et môles
    prom=filled.buffer(13,quad_segs=4).intersection(est).difference(filled).intersection(unary_union([box(-700,-420,380,700)]))
    prom=unary_union([p for p in polys(prom.intersection(Polygon([(-700,-420),(-560,-420),(-540,60),(-440,240),(-200,300),(384,280),(384,700),(-700,700)])))if p.area>400])
    river=est.intersection(box(-700,-420,-560,190)).difference(filled); river=unary_union([p for p in polys(river) if p.area>800])
    prom=unary_union([prom,river]).buffer(.05).buffer(-.05).intersection(est).difference(filled)
    mole=est.intersection(box(384,250,822,700)).difference(filled); mole=unary_union([mole,est.intersection(box(330,300,384,400)).difference(filled).difference(prom)])
    # ceinture bâtie extérieure
    belt=filled.buffer(46,join_style="mitre").intersection(est).difference(filled.buffer(.0)).intersection(Polygon([(-470,-620),(-250,-900),(900,-900),(900,250),(716,262),(700,262),(690,-300),(500,-500),(0,-610),(-240,-630)]))
    belt=max(polys(belt),key=lambda g:g.area)
    cuts=[(-330,-630,-400,-760),(-190,-640,-200,-760),(-66,-620,-66,-760),(60,-600,64,-760),(140,-600,146,-760),(250,-590,262,-760),(372,-580,384,-760),(480,-560,520,-740),(600,-510,680,-640),(690,-440,800,-520),(710,-330,840,-350),(700,-205,860,-215),(690,-110,860,-110),(690,-20,860,-20),(670,90,860,110),(630,220,860,230)]
    bl=[belt]
    for c in cuts:
        l=LineString([c[:2],c[2:]]); bl=[r for q in bl for r in (polys(split(q,l)) if l.crosses(q) else [q])]
    belts=[max(polys(q.buffer(-4,join_style="mitre").intersection(q.buffer(-.01))),key=lambda g:g.area) for q in bl if q.area>900]
    belts=[b.union(b.buffer(4.2).intersection(filled.buffer(4.3)).intersection(belt)).buffer(.01) for b in belts]
    belts=[max(polys(b.difference(filled)),key=lambda g:g.area) for b in belts]
    B=[]; courts=[]; special={}
    SP={"parc":(-310,150),"stade":(600,-400),"helion":(235,-140),"labo":(610,40),"chantier":(470,-140),"hopital":(240,-560)}
    for bi,b in enumerate(blocks+belts):
        isbelt=bi>=len(blocks); c=b.representative_point(); cen=b.centroid; z=zone(cen.x,cen.y)
        key=[k for k,v in SP.items() if b.contains(Point(v))]
        q=chamfer(b,5.0 if z in("centre","maritime","affaires") else 3.0)
        if key: special[key[0]]=dict(poly=q,block=b); courts.append(dict(poly=b,kind=key[0],zone=z)); continue
        if q is None or q.area<250: courts.append(dict(poly=b,kind="place",zone=z)); continue
        cfg={"centre":(14.5,13,21,0,.03),"butte":(11,8.5,14.5,0,.06),"residence":(13.5,18,30,2.6,.12),"affaires":(25,26,40,1.6,.06),"maritime":(16,18,30,0,.05),"docks":(26,24,42,2.2,.12)}[z]
        dep=cfg[0]
        if isbelt: dep=min(dep,17) if z!="docks" else 30
        L,inner=ring_lots(q,dep,cfg[1],cfg[2],rng,cfg[3])
        used=[]
        for l in L:
            if isbelt and l.distance(filled)>cfg[3]+1.5: continue
            if l.area<60: continue
            ang=[g for g in corners(l,25)]
            if rng.random()<cfg[4] and len(corners(l,25))<=5: continue
            used.append(l)
        for l in used: B.append(dict(poly=l,zone=z,block=bi,belt=isbelt))
        # deuxième rideau au cœur des grands îlots
        if inner and not isbelt:
            for g in polys(inner):
                r=g.minimum_rotated_rectangle; k=np.array(r.exterior.coords); w=sorted([np.linalg.norm(k[1]-k[0]),np.linalg.norm(k[2]-k[1])])
                if z in("centre","butte","maritime","docks","residence") and w[0]>46:
                    g2=max(polys(g.buffer(-13 if z!="residence" else -16)) or [g],key=lambda a:a.area)
                    LL,_=ring_lots(chamfer(g2,2) or g2,{"docks":18,"residence":12}.get(z,10),{"butte":10}.get(z,16),{"butte":16}.get(z,28),rng,1.5)
                    for l in LL:
                        if l.area>70 and rng.random()<.75: B.append(dict(poly=l,zone=z,block=bi,belt=False,inner=True))
        courts.append(dict(poly=b,kind="cour",zone=z,q=q))
    B=[b for b in B if not b["poly"].buffer(-(1.9 if b["zone"]=="butte" else 2.6)).is_empty and b["poly"].area>=(42 if b["zone"]=="butte" else 70)]
    return dict(E=E,road=road,corr=corr,blocks=blocks,belts=belts,est=est,ouest=ouest,filled=filled,prom=prom,mole=mole,B=B,courts=courts,special=special)

def draw(P,path,S=1.1):
    from PIL import Image,ImageDraw
    im=Image.new("RGB",(2300,1650),(60,110,150)); d=ImageDraw.Draw(im); X=lambda p:((p[0]+1230)*S,(p[1]+790)*S)
    def poly(g,c,h=None,o=None):
        for q in polys(g):
            d.polygon([X(p) for p in q.exterior.coords],fill=c,outline=o)
            if h:
                for r in q.interiors: d.polygon([X(p) for p in r.coords],fill=h)
    poly(P["est"],(120,150,100)); poly(P["ouest"],(120,150,100)); poly(P["prom"],(210,190,150)); poly(P["mole"],(150,150,150)); poly(P["corr"],(190,185,175),(150,175,120)); poly(P["road"],(80,80,85),(190,185,175))
    for b in P["blocks"]+P["belts"]: poly(b,(160,180,130))
    C={"centre":(230,205,150),"butte":(225,130,90),"residence":(200,150,200),"affaires":(120,170,225),"maritime":(240,235,200),"docks":(150,130,110)}
    for b in P["B"]: poly(b["poly"],C[b["zone"]],o=(40,40,40))
    for k,v in N.items(): d.text(X(v),k,fill="blue")
    im.save(path)
if __name__=="__main__":
    P=main(); draw(P,TMP+"/plan.png"); pickle.dump(P,open(TMP+"/plan.pkl","wb"))
    from collections import Counter
    print(len(P["B"]),Counter(b["zone"] for b in P["B"]),Counter(c["kind"] for c in P["courts"]))
