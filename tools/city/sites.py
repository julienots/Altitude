"""Grands îlots paysagés : dessin des sols (parc, stade, parvis, hôpital, laboratoire, chantier) et plantations."""
import math,random,numpy as np,shapely
from shapely.geometry import Polygon,LineString,Point,box
from shapely.ops import unary_union
from shapely import affinity
METRO=(-212.,50.5,6.4,3.0)
def courbe(P,w):
    from plan import catmull
    return LineString(catmull(P)).buffer(w/2,cap_style="round",quad_segs=4)
PARC=[([(-446,140),(-400,120),(-345,128),(-318,138),(-280,128),(-230,146),(-178,140)],4.2),([(-318,138),(-312,96),(-268,66),(-226,52),(-190,40)],4.2),([(-318,138),(-350,170),(-372,208),(-378,244)],3.6),([(-318,138),(-286,176),(-262,214),(-250,254)],3.6),
      ([(-345,128),(-372,92),(-410,66),(-444,52)],3.4),([(-280,128),(-262,160),(-222,188),(-180,214)],3.0),([(-268,66),(-330,60),(-390,74)],2.6),([(-390,104),(-420,170),(-396,212),(-350,218),(-300,222),(-250,226),(-212,206),(-196,170),(-206,130),(-226,104),(-232,72)],3.0)]
ETANG=Polygon([(-300,186),(-316,178),(-338,182),(-344,198),(-330,208),(-308,212),(-290,206),(-286,194)]).buffer(6).buffer(-3)
KIO=Point(-318,138).buffer(13)
def chemins(): return unary_union([courbe(p,w) for p,w in PARC]+[KIO])
def sol(kind,poly,surf,slab,f):
    hf=lambda q:f(q)
    S=lambda g,m,col=(.5,.5,.5,1),y=0.,mode=20,p2=0,p3=0,rot=0.: surf(g.intersection(poly),m,y=y,col=col,hf=hf,mode=mode,seg=6,rot=rot,p2=p2,p3=p3)
    if kind=="parc":
        x,z,L,W=METRO; tr=box(x-L/2,z-W/2,x+L/2,z+W/2); ch=chemins().intersection(poly); ch=ch.difference(ETANG.buffer(1.2)); entree=box(x-8,z-4.5,x+10,z+5).union(poly.difference(poly.buffer(-4.2))); ch=ch.union(entree).difference(tr)
        bord=ch.buffer(.18).difference(ch).intersection(poly).difference(tr); dalle=entree.intersection(ch); S(dalle,"dalles",(.6,.57,.5,1)); S(ch.difference(dalle),"stabilise",(.55,.52,.46,1)); S(bord,"granit",(.42,.42,.41,1)); g=poly.difference(ch.buffer(.18)).difference(ETANG.buffer(.6)).difference(tr)
        for i in range(-20,-6):
            for j in range(0,13): S(g.intersection(box(i*24,j*22,i*24+24,j*22+22)),"herbe",mode=21)
        S(ETANG.buffer(.6).difference(ETANG),"moellon",(.55,.53,.48,1)); S(ETANG,"roche",(.2,.24,.2,1),y=-.28,mode=22); return
    if kind=="stade":
        c=Point(592,-372); el=affinity.rotate(affinity.scale(c.buffer(74),1.24,1.0),math.degrees(-.62)*1,origin=c); inn=affinity.rotate(affinity.scale(c.buffer(45),1.26,1.),math.degrees(-.62),origin=c); S(inn,"piste" if False else "beton_sol",(.42,.24,.2,1)); ring=el.difference(inn); S(ring,"dalles_beton",(.5,.49,.47,1)); rest=poly.difference(el); park=box(392,-398,470,-330).buffer(-1).union(Polygon([(400,-520),(520,-520),(505,-470),(440,-425),(400,-425)])).intersection(rest.buffer(-5)); S(park,"asphalte",(.5,.5,.5,1),mode=0); g=rest.buffer(-6,join_style="mitre").difference(park.buffer(1.5)); S(g,"herbe",mode=21); S(rest.difference(g).difference(park),"dalles_beton",(.52,.5,.47,1)); return
    if kind=="helion":
        g=[Point(p).buffer(r) for p,r in(((160,-120),7),((209,-60),6),((300,-80),7),((318,-72),4),((262,-88),0.1),((214,-196),8),((276,-196),9),((286,-160),7))]; v=unary_union(g).intersection(poly.buffer(-3)); m=affinity.scale(Point(222,-84).buffer(8),2.,.7); bande=unary_union([box(140+i*9,-245,140.8+i*9,-30) for i in range(24)]); bande=affinity.rotate(bande,-12,origin=(236,-140)); base=poly.difference(v.buffer(.3)).difference(m); S(base.difference(bande),"dalles",(.52,.51,.49,1),rot=.2); S(base.intersection(bande),"granit",(.28,.28,.29,1),rot=.2); S(v.buffer(.3).difference(v),"granit",(.6,.6,.58,1)); S(v,"herbe",mode=21); S(m,"granit",(.1,.12,.13,1),y=-.03,mode=22); return
    if kind=="hopital":
        r=LineString([(168,-528),(232,-530),(262,-532),(322,-524)]).buffer(4.2); park=box(264,-548,330,-534).buffer(-.5); a=unary_union([r,park]).intersection(poly.buffer(-.5)); S(a,"asphalte",mode=0); g=poly.buffer(-3).difference(a.buffer(2.2)).difference(affinity.rotate(box(178,-576,292,-532),4.5)); S(g,"herbe",mode=21); S(poly.difference(a).difference(g),"dalles_beton",(.54,.53,.5,1)); return
    if kind=="labo":
        r=unary_union([LineString([(605,120),(605,56)]).buffer(4),box(536,66,668,104)]).intersection(poly.buffer(-1)); S(r,"asphalte_fissure",(.5,.5,.5,1),mode=0); g=unary_union([box(530,108,598,120),box(612,108,664,120),box(524,-44,684,-20),box(668,-20,684,60)]).intersection(poly.buffer(-2)); S(g,"herbe",mode=21); b=affinity.scale(Point(611,22).buffer(20),1.25,1.).difference(r); S(b,"roche",(.33,.3,.28,1)); S(poly.difference(r).difference(g).difference(b),"beton_sol",(.5,.5,.49,1)); return
    if kind=="chantier":
        t=poly.buffer(-3); S(poly.difference(t),"dalles_beton",(.5,.49,.46,1)); p=LineString([(462,-76),(456,-112),(420,-124),(410,-150)]).buffer(4).intersection(t); S(p,"gravillon",(.5,.48,.45,1)); S(t.difference(p),"stabilise",(.52,.48,.42,1)); return
def plantes(put,lamp,P,R,H):
    """Arbres, bancs et lampadaires des grands îlots."""
    CH,BL=(1.,.78,.50),(1.,.93,.80); Y=6.14; ch=chemins(); S=P["special"]; parc=S["parc"]["poly"]; no=unary_union([ch.buffer(1.3),ETANG.buffer(2.2),box(-226,42,-198,60)])
    for k in range(1500):
        p=(R.uniform(-452,-168),R.uniform(34,250)); q=Point(p)
        if not parc.buffer(-3).contains(q) or no.contains(q): continue
        d=q.distance(Point(-318,138)); cl=math.sin(p[0]*.045)+math.cos(p[1]*.052+1.)   # clairières
        if cl<-.35 and R.random()<.93: continue
        t=R.choice(["platane","tilleul","tilleul","pin","jacaranda"]) if k%4 else R.choice(["arbuste","massif"]); put(t,p,R.uniform(0,6.28),y=Y,r=2.5 if t not in("arbuste","massif") else .8,s=R.uniform(.85,1.3))
    for k in range(46): a=k/46*6.283; p=ETANG.exterior.interpolate(k/46,normalized=True); put("massif",(p.x+math.cos(a)*1.3,p.y+math.sin(a)*1.3),a,y=Y,r=.5,s=R.uniform(.6,1.1)) if R.random()<.6 else None
    for pts,w in PARC:
        from plan import catmull
        c=catmull(pts); d=np.r_[0,np.cumsum(np.hypot(*np.diff(c,axis=0).T))]; s=6.; i=0
        while s<d[-1]-4:
            j=int(np.searchsorted(d,s)); t=c[min(j+1,len(c)-1)]-c[j-1]; t=t/np.hypot(*t); n=np.array([-t[1],t[0]])*(1 if i%2 else -1); p=c[j]+n*(w/2+.75)
            if not ch.contains(Point(p)) and not ETANG.buffer(1.5).contains(Point(p)):
                if i%3==0: lamp("lanterne",p,math.atan2(n[1],-n[0]),4.2,CH,1.,y=Y)
                elif i%3==1: put("banc",p,math.atan2(n[1],-n[0])+math.pi/2,y=Y,r=1.)
                elif R.random()<.5: put("corbeille",p,0,y=Y,r=.35)
            s+=8.5; i+=1
    # parvis Hélion
    for p,r in(((160,-120),7),((209,-60),6),((300,-80),7),((214,-196),8),((276,-196),9),((286,-160),7)):
        for k in range(5): a=k*1.257+r; put(R.choice(["tilleul","jacaranda","pin"]),(p[0]+math.cos(a)*r*.6,p[1]+math.sin(a)*r*.6),a,y=Y,r=1.6,s=R.uniform(.8,1.1))
    for p in((196,-74),(252,-76),(276,-90),(228,-100),(262,-112),(206,-150),(214,-172),(300,-140),(270,-182),(232,-222)): lamp("lampadaire2",p,R.uniform(0,6),7.4,BL,1.5,y=Y)
    for k in range(10): put("banc",(200+k*5.2,-72+(k%2)*3-k*.6),.2,y=Y,r=1.)
    for k in range(6): put("jardiniere",(246+k*4,-106-k*.6),.2,y=Y,r=.9)
    st=S["stade"]["poly"]; c=Point(592,-372)
    for k in range(420):
        x0,z0,x1,z1=st.bounds; p=(R.uniform(x0,x1),R.uniform(z0,z1)); q=Point(p); d=math.hypot((p[0]-592)/1.24,p[1]+372)
        if st.buffer(-3).contains(q) and d>84 and not (390<p[0]<472 and -400<p[1]<-328) and not(398<p[0]<522 and p[1]<-423): put(R.choice(["pin","platane","tilleul","arbuste","olivier"]),p,k,y=Y,r=2.6,s=R.uniform(.85,1.2))
    for i in range(3):
        for j in range(12):
            if R.random()<.7: put("voiture",(402+j*5.4,-388+i*17),math.pi/2*0+(math.pi if j%2 else 0),y=6.14,r=1.2,free=False,g=R.randrange(8),c=R.randrange(12))
    for k in range(18): a=k/18*6.283; lamp("lampadaire",(592+math.cos(a)*104,-372+math.sin(a)*88),-a,8.2,BL,1.4,y=Y)
    for x in(272,277.5,283,288.5,294,305,310.5,321): put("voiture",(x,-541),0,y=6.14,r=1.2,free=False,g=R.randrange(8),c=R.randrange(12))
    for p in((190,-534),(238,-536),(300,-530)): lamp("lampadaire",p,1.57,8.2,BL,1.4,y=Y)
    ho=S["hopital"]["poly"]
    for k in range(120):
        p=(R.uniform(150,336),R.uniform(-598,-512)); q=Point(p)
        if ho.buffer(-2).contains(q) and not affinity.rotate(box(174,-580,296,-530),4.5).contains(q) and q.distance(LineString([(168,-528),(232,-530),(262,-532),(322,-524)]))>6 and not box(262,-550,332,-532).contains(q): put(R.choice(["tilleul","jacaranda","arbuste","massif"]),p,k,y=Y,r=2.,s=R.uniform(.8,1.1))
    for p in((560,72),(590,78),(632,78),(660,84),(605,112)): lamp("lampadaire",p,1.57,8.2,(1.,.66,.34),1.3,y=Y)
    for k in range(7):
        if k!=3: put("voiture",(546+k*5.5,98),0,y=6.14,r=1.2,free=False,g=R.randrange(8),c=R.randrange(12))
    # môles et docks
    for z in range(330,600,36): lamp("lampadaire",(466,z),math.pi,8.2,(1.,.66,.34),1.6,y=Y); lamp("lampadaire",(722,z+20),math.pi,8.2,(1.,.66,.34),1.6,y=Y)
