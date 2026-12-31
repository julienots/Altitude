"""Repères et lieux nommés : tours, hôpital, laboratoire, stade, chantier, pont, port, phare, villas, kiosque, métro."""
import math,random,json,numpy as np,shapely
from shapely.geometry import Polygon,Point,box,LineString
from shapely import affinity
from geo import *
from plan import *
from modules import *
import batiments as BA
LIEUX={}
PROJ=[]   # projecteurs : x, y, z, r, v, b, halo, énergie, portée, éclaire aussi la ville (0/1), cuit dans la carte des lampes (0/1)
def projecteur(x,y,z,col=(1.,.93,.80),halo=1.4,en=5.,portee=34.,ville=0,cuit=1): PROJ.append([round(float(v),2) for v in(x,y,z,*col,halo,en,portee,ville,cuit)])
UP=np.array([0,1.,0])
R3=lambda a,b:np.array([math.cos(a)*b,math.sin(a)*b])
def rgb(h): return [int(h[i:i+2],16)/255 for i in(0,2,4)]
def pal(mur="d8d4ca",trim="c8c4ba",ch="3a3e42",volet="3b5066",fer="33373b",socle="8a867e",toit="5b6066",bois="6b4a30",dev="8a2f24"):
    return [rgb(mur),rgb(trim),rgb(ch),rgb(volet),rgb(fer),rgb(socle),rgb(toit),rgb(bois),BA.N735,rgb(dev)]
class Rep(BA.Maker):
    """Un repère : mêmes outils que les immeubles, plus poutres, anneaux et tours à plan libre."""
    def __init__(s,nom,style,zone,y0,p,seed,vi=0,di=16):
        style=style if style in BA.CFG else "haussmann"
        b=BA.Build(seed,style,zone,seed*31+7,0); b.roofs=[];b.boxes=[];b.hullextra=[];b.ridges=[]; b.y0=y0;b.gmin=y0-1.5;b.meta["nom"]=nom; super().__init__(b,p,vi,di); s.y=y0; s.pts=[]
    def q2(s,pts,n,mat,p,lv=3,**k):
        for bit,o in((1,s.d),(2,s.f)):
            if lv&bit: o.quad(pts,n,mat,p,**k)
    def beam(s,a,b,w,h=None,mat="peinture",p=P_FER,lv=3,col=None,ao=1.):
        a,b=np.array(a,float),np.array(b,float); h=h or w; d=b-a; L=np.linalg.norm(d)
        if L<1e-3: return
        d/=L; r=np.cross(d,UP) if abs(d[1])<.98 else np.array([1.,0,0]); r/=np.linalg.norm(r); u=np.cross(r,d); m=METRES[mat]
        for n,t in((r*w/2,u*h/2),(-r*w/2,u*h/2),(u*h/2,r*w/2),(-u*h/2,r*w/2)):
            tw=np.linalg.norm(t)*2; s.q2([a+n-t,b+n-t,b+n+t,a+n+t],n,mat,p,lv,uv=np.array([(0,0),(L,0),(L,tw),(0,tw)])/m,col=col,ao=ao)
    def ring(s,cx,cz,prof,mat,p,n=24,lv=3,col=None,sx=1.,sz=1.,ang=0.,a0=0.,a1=2*math.pi,ao=1.):
        """Révolution (éventuellement elliptique) d'un profil [(r,y)…], face à l'extérieur dans le sens du profil."""
        A=np.linspace(a0,a1,n+1); ca,sa=math.cos(ang),math.sin(ang); m=METRES[mat]
        def P(a,r,y): x,z=math.cos(a)*r*sx,math.sin(a)*r*sz; return (cx+x*ca-z*sa,y,cz+x*sa+z*ca)
        for (r0,y0),(r1,y1) in zip(prof[:-1],prof[1:]):
            h=math.hypot(r1-r0,y1-y0)
            if h<1e-5: continue
            for i in range(n):
                a=(A[i]+A[i+1])/2; pp=[P(A[i],r0,y0),P(A[i+1],r0,y0),P(A[i+1],r1,y1),P(A[i],r1,y1)]
                x,z=math.cos(a)/sx,math.sin(a)/sz; k=math.hypot(x,z); x/=k; z/=k; no=(y1-y0)/h; nn=((x*ca-z*sa)*no,-(r1-r0)/h,(x*sa+z*ca)*no); w=(A[i+1]-A[i])*max(r0,r1)*(sx+sz)/2
                s.q2(pp,nn,mat,p,lv,uv=np.array([(i*w,-y0-r0),(i*w+w,-y0-r0),(i*w+w,-y1-r1),(i*w,-y1-r1)])/m,col=col,ao=ao)
    def enseigne(s,k,c,t,n,y,W,lv=3):
        """Grande enseigne k (couche 10), centrée en c, le long de t, face n."""
        H=W/8; v0,v1=k/8+.003,(k+1)/8-.003; a,b=np.array(c)-np.array(t)*W/2,np.array(c)+np.array(t)*W/2
        if np.dot(np.array([t[0],t[1]]),np.array([n[1],-n[0]]))<0: a,b=b,a
        s.q2([(a[0],y,a[1]),(b[0],y,b[1]),(b[0],y+H,b[1]),(a[0],y+H,a[1])],(n[0],0,n[1]),None,P_NEUTRE,lv,uv=[(0,v1),(1,v1),(1,v0),(0,v0)],par=1,alpha=True,lay=10,col=[1,1,1])
    def ajour(s,a,b,y,h,row="barreaux",p=P_FER,lv=3,y2=None):
        a,b=np.array(a,float),np.array(b,float); L=np.linalg.norm(b-a)
        if L<.05: return
        v0,v1=row_uv(row); t=(b-a)/L; y2=y if y2 is None else y2; s.q2([(a[0],y,a[1]),(b[0],y2,b[1]),(b[0],y2+h,b[1]),(a[0],y+h,a[1])],(-t[1],0,t[0]),None,p,lv,uv=[(0,v1),(L/4,v1),(L/4,v0),(0,v0)],alpha=True,lay=row_layer(row))
    def box(s,c,y,sx,sy,sz,ang=0.,mat="beton_banche",p=P_MUR,lv=3,hull=True,col=None,faces="nsewt",ao=1.):
        s.bx(c[0],c[1],y,sx,sy,sz,ang,mat,p,lv,faces,ao,col)
        if hull: s.b.boxes.append((tuple(c),y,sx,sy,sz,ang))
    def volume(s,c,y,floors,kinds=None,shops=0,roof="plat",equip=True):
        c=BA.orient(np.asarray(c,float)); V=BA.Vol(c,y,floors,kinds or ["rue"]*len(c)); s.b.vols.append(V)
        for i in range(len(c)): s.edge(V,i,shops)
        s.sweep(V,[(-1.6,.03),(-.02,.03),(0,0)],"granit",P_SOCLE,("rue","cour","aveugle"),y=y,ao=.8)
        if roof=="plat": s.roof_flat(V,"gravillon",.95,equip)
        elif roof=="tuile": s.roof_tiles(V)
        elif roof=="tole": s.roof_tiles(V,.16,"tole",.3)
        return V
    def tour(s,C,nf,h0,he,seg,kw,tile="rideau",y=None,cap=True,rail=True,fins=True,pile=.05,bandeau=.62):
        """Tour à plan variable : C(u) rend le contour (seg points) à la hauteur relative u."""
        y=s.y if y is None else y; ys=[y]+[y+h0+he*i for i in range(nf)]; H=ys[-1]-y; key=(tile,"etage",0); l=BA.tile(key,3.,3.8); s.cell+=seg+2; cb=s.cell; R_=[np.asarray(C((v-y)/H)) for v in ys]
        q=lambda P,yy:(P[0],yy,P[1])
        for f in range(nf):
            A,B=R_[f],R_[f+1]; y0,y1=ys[f],ys[f+1]; sp=bandeau if f else .8
            for i in range(seg):
                j=(i+1)%seg; a,b,a1,b1=A[i],A[j],B[i],B[j]; t=b-a; L=np.hypot(*t)
                if L<.02: continue
                t/=L; n=np.array([-t[1],t[0]]); c=(a+b)/2-A.mean(0); n=n if n@c>0 else -n; u=1-sp/(y1-y0); am,bm=a+(a1-a)*u,b+(b1-b)*u; ym=y0+(y1-y0)*u
                s.d.quad([q(a,y0),q(b,y0),q(bm,ym),q(am,ym)],(n[0],0,n[1]),None,P_NEUTRE,1,mode=GLASS,uv=[(cb+i,f+200),(cb+i+1,f+200),(cb+i+1,f+200+u),(cb+i,f+200+u)],lay=0,par=ROOM_BUR)
                o=n*.07; s.d.quad([q(am+o,ym),q(bm+o,ym),q(b1+o,y1),q(a1+o,y1)],(n[0],0,n[1]),"peinture",P_VOLET)
                s.d.quad([q(am,ym),q(bm,ym),q(bm+o,ym),q(am+o,ym)],(0,-1,0),"peinture",P_VOLET,.5)
                if fins:
                    g=n*fins*.22+n*.05; w=t*pile
                    s.d.quad([q(a-w+g,y0),q(a+w+g,y0),q(a1+w+g,y1),q(a1-w+g,y1)],(n[0],0,n[1]),"peinture",P_TRIM)
                    for sg in(-1,1): s.d.quad([q(a+w*sg,y0),q(a+w*sg+g,y0),q(a1+w*sg+g,y1),q(a1+w*sg,y1)],(t[0]*sg,0,t[1]*sg),"peinture",P_TRIM,.8)
        # niveau 1 : panneaux de plusieurs étages
        st=kw.get("pas",4); f=0; seg2=kw.get("joint",1)
        while f<nf:
            e=min(nf,f+st); A,B=R_[f],R_[e]; i=0
            for i in range(0,seg,seg2):
                j=(i+seg2)%seg; a,b,a1,b1=A[i],A[j],B[i],B[j]; t=b-a; L=np.hypot(*t); 
                if L<.02: continue
                n=np.array([-t[1],t[0]])/L; n=n if n@((a+b)/2-A.mean(0))>0 else -n
                s.f.quad([q(a,ys[f]),q(b,ys[f]),q(b1,ys[e]),q(a1,ys[e])],(n[0],0,n[1]),None,P_MUR,1,mode=3,uv=[(cb+i,f+200),(cb+i+seg2,f+200),(cb+i+seg2,e+200),(cb+i,e+200)],lay=l,par=s.vi)
            f=e
        # collisions : tranches convexes
        k=max(1,int(nf/6))
        for f in range(0,nf,k):
            e=min(nf,f+k); c=np.vstack([R_[f],R_[e]]); h=np.array(shapely.convex_hull(shapely.multipoints(c)).exterior.coords[:-1]); s.b.hullextra.append((h if e<nf else np.array(Polygon(R_[-1]).convex_hull.exterior.coords[:-1]),ys[f]+(1 if f else -.5),ys[e]))
        if cap: s.cap(R_[-1],ys[-1],"gravillon",P_SOCLE)
        s.b.roofs.append((Polygon(R_[-1]),ys[-1])); return ys[-1],R_[-1]
    def parapet(s,c,y,h,mat="peinture",p=P_FER,lv=3,top=None):
        c=np.asarray(c); n=len(c); top=top if top is not None else np.full(n,y+h)
        d_=np.roll(c,-1,0)-c; nv=np.c_[-d_[:,1],d_[:,0]]/np.maximum(np.hypot(*d_.T),1e-6)[:,None]; nv=nv if (nv*((c+np.roll(c,-1,0))/2-c.mean(0))).sum()>0 else -nv; vn=nv+np.roll(nv,1,0); vn/=np.maximum((vn*vn).sum(1)/2,.4)[:,None]; ci=c-vn*.25   # onglets partagés : pas de fente entre panneaux
        for i in range(n):
            j=(i+1)%n; a,b=c[i],c[j]; t=b-a; L=np.hypot(*t)
            if L<.02: continue
            nn=np.array([-t[1],t[0]])/L; nn=nn if nn@((a+b)/2-c.mean(0))>0 else -nn; ai,bi=ci[i],ci[j]; q=lambda P,yy:(P[0],yy,P[1])
            s.q2([q(a,y),q(b,y),q(b,top[j]),q(a,top[i])],(nn[0],0,nn[1]),mat,p,lv); s.q2([q(ai,y),q(bi,y),q(bi,top[j]),q(ai,top[i])],(-nn[0],0,-nn[1]),mat,p,lv,ao=.8); s.q2([q(a,top[i]),q(b,top[j]),q(bi,top[j]),q(ai,top[i])],(0,1,0),mat,p,lv)
    def fini(s,foot,top):
        s.b.top=top; return s.b,s.finish(),np.asarray(foot,float)
def lisse(pts,n):
    """Contour régulier de n points sur une courbe fermée."""
    l=LineString(np.vstack([pts,pts[:1]])); return np.array([l.interpolate(i/n,normalized=True).coords[0] for i in range(n)])
def reuleaux(c,r,k,n,rot=0.,p=2.6):
    a=np.linspace(0,2*np.pi,400,endpoint=False); R=r*(1+.13*np.cos(3*a)-.02*np.cos(6*a)); P=np.c_[np.cos(a+rot)*R,np.sin(a+rot)*R]*k; return lisse(P,n)+c
def superellipse(c,rx,rz,n,ang=0.,e=3.2):
    a=np.linspace(0,2*np.pi,400,endpoint=False); C,S=np.cos(a),np.sin(a); P=np.c_[np.sign(C)*np.abs(C)**(2/e)*rx,np.sign(S)*np.abs(S)**(2/e)*rz]; ca,sa=math.cos(ang),math.sin(ang); return lisse(P@np.array([[ca,sa],[-sa,ca]]),n)+c
def place(nom,x,y,z,cap,titre): LIEUX[nom]=dict(x=round(float(x),2),y=round(float(y),2),z=round(float(z),2),cap=round(float(cap),1),titre=titre)
G0=6.14
def helipad(r,c,y,rad=7.5):
    r.ring(c[0],c[1],[(rad,y),(rad,y+.35),(rad-.3,y+.35)],"beton_banche",P_TRIM,28); V=np.array([R3(a,rad-.3) for a in np.linspace(0,2*np.pi,28,endpoint=False)])+c; r.cap(V,y+.35,"beton_sol",P_SOCLE)
    r.ring(c[0],c[1],[(rad-1.0,y+.37),(rad-1.3,y+.37)],"peinture",P_NEUTRE,28,col=[.95,.95,.92])
    for sx in(-1.3,1.3): r.bx(c[0]+sx,c[1],y+.352,.55,.012,4.4,0,"peinture",P_NEUTRE,3,"t",1,[.95,.95,.92])
    r.bx(c[0],c[1],y+.352,2.1,.012,.55,0,"peinture",P_NEUTRE,3,"t",1,[.95,.95,.92]); r.b.boxes.append((tuple(c),y,rad*1.6,.35,rad*1.6,0))
# ------------------------------------------------------------------ quartier Hélion
def helion(out,sid):
    c=np.array([238.,-152.]); r=Rep("Tour Hélion","rideau","affaires",G0,pal("cfd6da","e4e8ea","2f3438","1b2c36","2c3236"),sid()); N=54; nf=61
    def C(u):
        k=1.-.30*u**1.7+.05*math.sin(u*3.1); return reuleaux(c,25.5,k,N,rot=math.radians(20+48*u))
    top,ring_=r.tour(C,nf,6.6,4.0,N,dict(pas=3),fins=1.6)
    # couronne : écran de verre incliné
    a=np.arctan2(*(ring_-c).T[::-1]); th=top+7+9*np.cos(a+1.2); n=N; q=lambda P,y:(P[0],y,P[1])
    r.parapet(ring_,top,0,"peinture",P_TRIM,top=th)
    r.equipment(Polygon(ring_).buffer(-7).difference(Point(*(c+np.array([3.,2.]))).buffer(9)),top,.8); helipad(r,c+np.array([3.,2.]),top+.02,6.2)
    m=c+R3(-1.2,9.); r.cyl(m[0],m[1],top,top+30,.5,.12,"peinture",P_TRIM,8,3)
    for k in(8,14,20,26): r.cyl(m[0],m[1],top+k,top+k+.25,.9,.9,"peinture",P_FER,8,3)
    t=np.array([1.,0]); f=c+np.array([0,1.])*(np.abs(ring_-c)[:,1].max()+.2)
    # terrasse technique : montants et lisses de l'écran, gaines, échelle, aéroréfrigérants, antennes, balisage
    ri=c+(ring_-c)*.975; P3=lambda P,yy:(P[0],yy,P[1])
    for i in range(N):
        j=(i+1)%N; r.beam(P3(ri[i],top),P3(ri[i],th[i]-.15),.13,.24 if i%3 else .42,"peinture",P_FER if i%3 else P_TRIM,3 if i%3==0 else 1)
        for lv_,h_ in((3,1.1),(1,3.6),(1,6.1),(1,8.6),(1,11.1),(1,13.6)):
            if min(th[i],th[j])>top+h_+.3: r.beam(P3(ri[i],top+h_),P3(ri[j],top+h_),.07 if h_>1.2 else .10,.09,"peinture",P_FER,lv_)
    rg=c+(ring_-c)*.915; k0=int(np.argmin(((ring_-c)@np.array([1.,1.]))))
    for u in range(-9,9):
        a_,b_=rg[(k0+u)%N],rg[(k0+u+1)%N]; r.beam(P3(a_,top+.75),P3(b_,top+.75),.8,.6,"tole",P_NEUTRE,3); r.beam(P3(a_,top+1.55),P3(b_,top+1.55),.34,.34,"tole",P_NEUTRE,1); m_=(a_+b_)/2; r.box(m_,top,.12,.5,.9,0,"peinture",P_FER,1,False)
        if u%5==0: r.beam(P3(a_,top+1.0),P3(a_,top+5.4),.5,.5,"tole",P_NEUTRE,3)
    e_=ri[(k0+14)%N]; f_=ri[(k0+15)%N]; f_=e_+(f_-e_)/np.hypot(*(f_-e_))*.55; hh=float(th[(k0+14)%N]-top)
    for w_ in(e_,f_): r.beam(P3(c+(w_-c)*.985,top),P3(c+(w_-c)*.985,top+hh),.06,.06,"peinture",P_FER,1)
    for q_ in np.arange(.3,hh,.32): r.beam(P3(c+(e_-c)*.985,top+q_),P3(c+(f_-c)*.985,top+q_),.035,.035,"peinture",P_FER,1)
    for a_ in(math.radians(196),math.radians(246)): p_=c+R3(a_,12.3); r.box(p_,top,3.6,.35,3.6,a_,"beton_banche",P_SOCLE); r.ring(p_[0],p_[1],[(1.65,top+.35),(1.65,top+2.5),(1.45,top+2.9),(1.45,top+3.1),(1.2,top+3.1),(1.2,top+2.7)],"tole",P_NEUTRE,18); r.b.boxes.append((tuple(p_),top,3.3,3.1,3.3,a_))
    for a_,h_ in((172,9.),(180,6.5),(221,12.),(268,7.5),(276,10.)):
        p_=c+R3(math.radians(a_),13.6); r.cyl(p_[0],p_[1],top,top+h_,.09,.05,"peinture",P_TRIM,6,3); r.box(p_,top,.7,.25,.7,0,"beton_banche",P_SOCLE)
        for q_ in(.55,.75,.92): r.beam((p_[0]-.7*(1.3-q_),top+h_*q_,p_[1]),(p_[0]+.7*(1.3-q_),top+h_*q_,p_[1]),.035,.035,"peinture",P_TRIM,1)
        r.box(p_+R3(math.radians(a_),.22),top+h_*.42,.18,1.5,.34,math.radians(a_),"peinture",P_NEUTRE,1,False,col=[.86,.87,.87])
    for i in range(4,N,9): projecteur(*P3(ring_[i],th[i]+.35),(1.,.10,.06),1.1,0.,0.,0,0); r.cyl(ring_[i][0],ring_[i][1],th[i],th[i]+.3,.1,.1,"peinture",P_FER,6,1)
    for i in range(0,N,N//4): p_=c+(ring_[i]-c)*.94; r.box(p_,top+4.7,.5,.32,.4,math.atan2(*(p_-c)[::-1]),"peinture",P_FER,1,False); projecteur(*P3(c+(ring_[i]-c)*.90,top+4.6),(1.,.92,.80),1.0,2.6,22.,1,0)
    projecteur(m[0],top+30.4,m[1],(1.,.08,.05),1.6,0.,0.,0,0)
    # hall : colonnes inclinées et marquise
    b=reuleaux(c,25.5,1.09,N,rot=math.radians(20)); r.parapet(b,G0+6.2,.7,"peinture",P_TRIM); r.cap(b,G0+6.2,"peinture",P_TRIM,.7)
    r.cap(b[::-1],G0+6.15,"peinture",P_TRIM,.5)
    for i in range(0,N,6): r.beam((*[b[i][0]],G0,b[i][1]),(b[i][0],G0+6.3,b[i][1]),.5,.5,"peinture",P_TRIM)
    S=c+np.array([0,30.]); r.enseigne(0,c+np.array([0,28.6]),(1,0),(0,1),G0+6.4,15)
    place("tour_helion_toit",c[0]+3,top+.4,c[1]+2,0,"Toit de la tour Hélion"); place("tour_helion_parvis",244,G0,-104,0,"Parvis Hélion"); out.append(r.fini(C(0),top+30))
    # ellipse effilée
    c2=np.array([184.,-118.]); r=Rep("Tour Ampère","lames","affaires",G0,pal("c9ced0","dfe2e2","2f3438","394a50"),sid()); N=36
    f2=lambda u: superellipse(c2,17.5*(1-.22*u*u),11.5*(1-.12*u),N,math.radians(48+10*u),2.4); top,R_=r.tour(f2,35,6.,3.9,N,dict(pas=5),"lames",fins=1.8); r.parapet(R_,top,2.4,"peinture",P_TRIM); r.equipment(Polygon(R_).buffer(-2.5),top,1.2); r.cyl(*(c2+1),top,top+16,.25,.06,"peinture",P_FER,6,3); out.append(r.fini(f2(0),top+16))
    # prisme à facettes
    c3=np.array([289.,-114.]); r=Rep("Tour des Arsenaux","rideau","affaires",G0,pal("b8bcc0","c9b48a","2b2e31","26343c"),sid())
    def f3(u):
        k=6+9*abs(math.sin(u*2.6+.4)); s_=17.5-3*u; P=np.array([(s_-k,-s_),(s_,-s_+k),(s_,s_-k*.4),(s_-k*.4,s_),(-s_+k,s_),(-s_,s_-k),(-s_,-s_+k*.4),(-s_+k*.4,-s_)]); ca,sa=math.cos(-.18),math.sin(-.18); return lisse_coins(P@np.array([[ca,sa],[-sa,ca]])+c3,5)
    top,R_=r.tour(f3,27,6.2,3.9,40,dict(pas=3),fins=1.2); h=top+np.clip((R_-c3)@R3(.7,1)*.35+4,1,12); r.parapet(R_,top,0,"peinture",P_TRIM,top=h); r.equipment(Polygon(R_).buffer(-3),top,1.); out.append(r.fini(f3(0),top+12))
    # pavillon de verre courbe et fontaine-miroir
    c4=np.array([252.,-212.]); r=Rep("Pavillon Hélion","rideau","affaires",G0,pal("d8d8d4","e8e6e0","3a3e42","4a5a5a"),sid()); f4=lambda u: superellipse(c4,15*(1+.12*u),10.5*(1+.12*u),30,.5,2.2); top,R_=r.tour(f4,3,5.2,4.2,30,dict(pas=3),fins=1.5); r.parapet(R_,top,.9); r.equipment(Polygon(R_).buffer(-2),top); out.append(r.fini(f4(0),top+1))
def lisse_coins(P,k):
    out=[]
    for i in range(len(P)): a,b=P[i],P[(i+1)%len(P)]; out+=[a+(b-a)*j/k for j in range(k)]
    return np.array(out)
def tour_lot(l,i):
    """Tour élancée du quartier d'affaires sur socle, dessinée dans la parcelle l."""
    rg=l["rng"]; c=l["c"]; p=Polygon(c); st=rg.choice(["rideau","lames","rideau","lames"]); pl,vi,di=BA.make_pal("affaires",st,rg); f_=rg.randrange(8)
    # familles d'architecture : verre clair, bronze, pierre claire, noir, terre cuite, béton blanc, verre et inox
    fam=[("rideau","d4d8da","56646e","c6ccd0",.05,.62,1.2),("lames","5a4636","4a3828","6b5138",.09,.8,1.9),("grille","dccdb2","cbbb9e","e2d5bd",.34,1.25,1.5),("rideau","2a2d31","1e2124","33373b",.06,.7,1.),("grille","b06a4a","94543a","b9775a",.24,1.1,1.9),("bande","e6e4dc","dedcd4","ece9e2",.05,1.65,.5),("lames","aeb6ba","7f8b92","d5dadd",.12,.62,2.2),("grille","a9a59c","8d8a83","b7b3aa",.28,1.15,1.6)][f_]
    st=fam[0]; pl[0],pl[3],pl[1]=rgb(fam[1]),rgb(fam[2]),rgb(fam[3]); vi=int(np.argmin([sum((a-b)**2 for a,b in zip(c_,pl[3])) for c_ in BA.PALB])); r=Rep("Tour",st,"affaires",l["y"],pl,i,vi,di); r.b.id=i; r.b.gmin=l["gmin"]; y=l["y"]; nf=l["tour"]
    # socle de trois niveaux sur toute la parcelle
    V=BA.Vol(c,y,[(5.2,"rdc"),(3.8,"etage"),(3.8,"etage")],l["kinds"],[BA.B_[j]["top"] if j>=0 else 0. for j in l["nb"]])
    for e in range(len(c)): r.edge(V,e,.7)
    r.sweep(V,[(l["gmin"]-y,.03),(-.02,.03),(0,0)],"granit",P_SOCLE,("rue","cour","aveugle","mitoyen"),y=y,ao=.8); r.roof_flat(V,"dalles_beton",1.,False); r.b.vols.append(V)
    q=p.buffer(-2.2); g=q.minimum_rotated_rectangle; k=np.array(g.exterior.coords); e0,e1=k[1]-k[0],k[2]-k[1]; a0=math.atan2(e0[1],e0[0]); A_,B_=np.hypot(*e0)/2,np.hypot(*e1)/2; cc=np.array(p.representative_point().coords[0]) if not p.contains(p.centroid) else np.array(p.centroid.coords[0])
    if A_<B_: A_,B_=B_,A_; a0+=math.pi/2
    A_=min(A_,B_*1.7,21); f=rg.randrange(4); tw=rg.uniform(-14,14) if f<2 else 0; tp=rg.uniform(.05,.26); N=32
    gr=rg.random()<.45; e1_,e2_=rg.uniform(.45,.62),rg.uniform(.74,.88)
    def C(u):
        q=C_(u)
        if gr: k=1-.13*(u>e1_)-.15*(u>e2_); q=cc+(np.asarray(q)-cc)*k
        return q
    def C_(u):
        if f==0: return superellipse(cc,A_*s_*(1-tp*u*u),B_*s_*(1-tp*u*u),N,a0+math.radians(tw*u),2.3)
        if f==1: return superellipse(cc,A_*s_*(1-tp*u),B_*s_*(1-tp*u*.6),N,a0+math.radians(tw*u),4.5)
        k_=.16+.5*abs(math.sin(u*2.2+tp*20)) if f==2 else .55; x,z=A_*s_,B_*s_*(1-tp*u); w=min(x,z)*k_; P=np.array([(x-w,-z),(x,-z+w*.6),(x,z-w),(x-w*.6,z),(-x+w,z),(-x,z-w*.6),(-x,-z+w),(-x+w*.6,-z)]); ca,sa=math.cos(a0),math.sin(a0); return lisse_coins(P@np.array([[ca,sa],[-sa,ca]])+cc,4)
    s_=1.
    while s_>.45 and not p.buffer(-1.2).contains(Polygon(C(0)).union(Polygon(C(.5)))): s_-=.03
    top,R_=r.tour(C,nf,4.2,3.75,N,dict(pas=4),st,y=V.top,fins=fam[6],pile=fam[4],bandeau=fam[5]); k_=rg.randrange(3); cm=R_.mean(0); h=np.full(N,top+rg.uniform(1.2,3.5)) if k_==0 else top+np.clip(4+((R_-cm)@R3(rg.uniform(0,6),1))*rg.uniform(.2,.5),1,14)
    r.parapet(R_,top,0,"peinture",P_TRIM,top=h); r.equipment(Polygon(R_).buffer(-1.6),top,1.4)
    k_=rg.random()
    if k_<.3:   # couronne ajourée : poteaux et lisse haute
        hh=rg.uniform(5,9)
        for i_ in range(0,N,2): a_,b_=R_[i_],R_[(i_+2)%N]; m_=cm+(a_-cm)*.97; m2=cm+(b_-cm)*.97; r.beam((m_[0],h[i_]-.2,m_[1]),(m_[0],top+hh,m_[1]),.35,.35,"peinture",P_TRIM,3); r.beam((m_[0],top+hh,m_[1]),(m2[0],top+hh,m2[1]),.4,.6,"peinture",P_TRIM,3)
    elif k_<.5: V_=cm+(R_-cm)*.55; r.volume(V_[::2],top,[(5.5,"etage")],roof="plat",equip=False) if Polygon(V_[::2]).is_valid else None
    if rg.random()<.5: r.cyl(cm[0],cm[1],top,top+rg.uniform(9,22),.22,.05,"peinture",P_FER,6,3)
    b,m,_=r.fini(c,float(h.max())); return b,m
# ------------------------------------------------------------------ hôpital
def hopital(out,sid):
    r=Rep("Hôpital Saint-Elme","bande","residence",G0,pal("e6e4dc","f0efea","4a5054","3d7a86","5a6266"),sid(),vi=7); he=3.7
    a=math.radians(4.5); Rm=lambda P,c:(np.array(P,float)@np.array([[math.cos(a),math.sin(a)],[-math.sin(a),math.cos(a)]]))+c; o=np.array([243.,-560.])
    r.b.meta["pub"]=[0,0]; r.volume(Rm([(-62,-14),(18,-14),(18,2),(-62,2)],o),G0,[(4.8,"rdc")]+[(he,"etage")]*7); r.volume(Rm([(18.02,-22),(40,-22),(46,-16),(46,10),(40,16),(18.02,16)],o),G0,[(4.8,"rdc")]+[(he,"etage")]*4,equip=False); r.volume(Rm([(-40,2.02),(-24,2.02),(-24,22),(-28,26),(-36,26),(-40,22)],o),G0,[(4.8,"rdc")]+[(he,"etage")]*3)
    y=G0+4.8+he*4; h=Rm([(31,-3)],o)[0]; helipad(r,h,y+.3,8.5); y7=G0+4.8+he*7; t=np.array([math.cos(a),math.sin(a)]); n=np.array([-t[1],t[0]])
    p=o+t*-22+n*2.12; r.enseigne(1,p,t,n,y7-3.1,24); p=o+t*2+n*8
    # marquise des urgences et croix
    r.box(p,G0+4.1,20,.35,11.6,a,"peinture",P_TRIM); r.box(o+t*2+n*13.85,G0+4.45,20,.8,.25,a,"peinture",P_DEVANT,hull=False)
    for s in(-8.5,-2.8,2.8,8.5): q=o+t*(2+s)+n*13; r.cyl(q[0],q[1],G0,G0+4.1,.2,.2,"peinture",P_TRIM,8,3); r.b.boxes.append((tuple(q),G0,.4,4.1,.4,0))
    # les urgences ne dorment pas : plafonniers sous la marquise et deux appliques sur la façade longue
    for u,v,h_ in((-5.5,12.6,3.75),(2.,12.6,3.75),(9.5,12.6,3.75),(-1.,5.,3.75),(6.,5.,3.75),(-16.,3.,4.4),(-48.,3.,4.4)): q=o+t*(2+u)+n*v; projecteur(q[0],G0+h_,q[1],(1.,.95,.86),.45,1.25,18.,0,1)
    q=o+t*46.4+n*-3
    for sx,sy in((1.2,4.2),(4.2,1.2)): r.bx(q[0],q[1],G0+15-sy/2,.3,sy,sx,a,"peinture",P_NEUTRE,3,"nsewt",1,[.85,.12,.12])
    place("hopital",*(o+t*2+n*20)[[0]],G0,(o+t*2+n*20)[1]-6,0,"Hôpital Saint-Elme"); out.append(r.fini(np.vstack([v.c for v in r.b.vols]),y7+4))
# ------------------------------------------------------------------ laboratoire éventré
def labo(out,sid):
    r=Rep("Laboratoires Hélion","lames","docks",G0,pal("cfd2d2","e2e4e2","33383c","2c5a78","3a4046"),sid()); R_=random.Random(8); o=np.array([600.,20.])
    r.volume([(545,-14),(592,-14),(592,8),(545,8)],G0,[(5.,"rdc")]+[(3.8,"etage")]*4); r.volume([(628,-6),(664,-6),(664,40),(650,46),(628,46)],G0,[(5.,"rdc")]+[(3.8,"etage")]*2)
    # aile soufflée : planchers brisés, poteaux, ferraillage, gravats
    x0,x1,z0,z1=592.2,627.8,-14,16
    for f in range(5):
        y=G0+5+3.8*f; k=[0,4,9,13,18][f]; e=[(x0,z0),(x1,z0),(x1,z1-k*.3)]+[(x1-(x1-x0)*i/9,z1-k-R_.uniform(0,5)*(f>0)) for i in range(1,9)]+[(x0,z1-k*.6)]; V=np.array(e); V=BA.orient(V)
        if f==4: V=BA.orient(np.array([(x0,z0),(x0+13,z0),(x0+11,-8),(x0+7,-3),(x0,0)]))
        r.cap(V,y,"beton_use",P_SOCLE,.8); r.cap(V,y-.34,"beton_use",P_SOCLE,.35)
        r.parapet(V,y-.34,.325,"beton_use",P_SOCLE); r.b.hullextra.append((V,y+.6,y)) if False else None
        for q in BA.convex_parts(V): r.b.hullextra.append((q,y+.66,y))
        for i in range(26):
            a,b=V[R_.randrange(len(V))],None; j=R_.randrange(len(V)); a,b=V[j],V[(j+1)%len(V)]; p=a+(b-a)*R_.random()
            if p[1]<z0+3: continue
            r.beam((p[0],y-.17,p[1]),(p[0]+R_.uniform(-.5,.5),y-.17+R_.uniform(-.7,.4),p[1]+R_.uniform(.4,1.5)),.035,.035,"tole_rouille",P_NEUTRE,1)
    for x in(594.5,603,611.5,620,626):
        for z in(-12.5,-4,4.5,13):
            n=5 if z<-8 and x<606 else (4 if z<-2 else (2 if z<8 else 1)); H=5+3.8*(n-1)
            if z>8 and x in(611.5,620): H=R_.uniform(1.4,3.2)
            r.box((x,z),G0,.55,H-.3,.55,0,"beton_use",P_SOCLE)
    r.q2([(x0,G0,z0-.03),(x1,G0,z0-.03),(x1,G0+12.6,z0-.03),(x0,G0+12.6,z0-.03)],(0,0,-1),"beton_joint",P_MUR); r.q2([(x0,G0,z0+.3),(x1,G0,z0+.3),(x1,G0+12.6,z0+.3),(x0,G0+12.6,z0+.3)],(0,0,1),"beton_use",P_SOCLE,col=[.30,.28,.27]); r.b.boxes.append((((x0+x1)/2,z0+.15),G0,x1-x0,12.6,.3,0))
    for i in range(110):   # gravats
        d=abs(R_.gauss(0,1)); a=R_.uniform(.2,2.9); p=(610+math.cos(a)*d*11,14+math.sin(a)*d*9); s=R_.uniform(.25,1.7)*(1.4 if d<.8 else .8); h=s*R_.uniform(.25,.7); an=R_.uniform(0,3)
        r.beam((p[0]-s/2*math.cos(an),G0+h*.3,p[1]-s/2*math.sin(an)),(p[0]+s/2*math.cos(an),G0+h*R_.uniform(.3,1.2),p[1]+s/2*math.sin(an)),s*.7,h,R_.choice(["beton_use","beton_use","brique_brune","tole_rouille"]),P_NEUTRE,3 if s>1 else 1)
        if s>1.1: r.b.boxes.append((p,G0,s*.8,h*.9,s*.6,an))
    for k,(x,z,w,an) in enumerate([(600,24,9,.4),(618,22,7,-.7),(609,27,8,1.2)]): r.beam((x-w/2*math.cos(an),G0+.2,z-w/2*math.sin(an)),(x+w/2*math.cos(an),G0+2.6+k,z+w/2*math.sin(an)),.45,.6,"beton_use",P_SOCLE)
    r.enseigne(6,(568,8.15),(1,0),(0,1),G0+16.2,18)
    # clôture et portail
    for a,b in(((528,64),(598,66)),((612,66),(672,66)),((528,64),(533,-42))): r.ajour(a,b,G0,2.2,"grillage"); m=(np.array(a)+b)/2; d=np.array(b,float)-a; r.b.boxes.append((tuple(m),G0,float(np.hypot(*d)),2.2,.12,math.atan2(d[1],d[0])))
    for x in range(528,673,6): 
        if not 599<x<611: r.cyl(x,64+(x-528)*.014,G0,G0+2.4,.05,.05,"peinture",P_FER,5,1)
    r.box((604,86),G0,3.2,2.9,3.2,0,"enduit",P_MUR); r.box((604,86),G0+2.9,4.2,.25,4.2,0,"peinture",P_FER)
    r.cyl(655,58,G0,G0+9,2.6,2.6,"tole",P_NEUTRE,18,3); r.b.boxes.append(((655,58),G0,4.4,9,4.4,0)); r.cyl(655,58,G0+9,G0+10,2.6,.4,"tole",P_NEUTRE,18,3)
    place("labo_helion",621,G0,80,0,"Laboratoires Hélion"); out.append(r.fini([(545,-14),(664,-14),(664,66),(545,66)],G0+25))
# ------------------------------------------------------------------ stade
def stade(out,sid):
    c=np.array([592.,-372.]); ang=-.62; ca,sa=math.cos(ang),math.sin(ang); r=Rep("Stade municipal","bande","residence",G0,pal("d9d6cd","e6e3da","3a3e42","2f5d7a","4a5054",dev="1f5a8a"),sid()); A,B=1.26,1.
    rows=10; r0,y0=44.,1.1; prof=[]
    for i in range(rows): rr=r0+i*2.2; yy=G0+y0+i*1.35; prof+=[(rr,yy),(rr+2.2,yy)]; prof+=[(rr+2.2,yy+1.35)] if i<rows-1 else []
    # gradins : contremarches tournées vers la pelouse
    N=56; X=lambda a,q:(c[0]+math.cos(a)*q*A*ca-math.sin(a)*q*B*sa,c[1]+math.cos(a)*q*A*sa+math.sin(a)*q*B*ca); An=np.linspace(0,2*np.pi,N+1); COL_=[[.12,.30,.52],[.75,.76,.74],[.12,.30,.52]]
    for i in range(N):
        a0,a1=An[i],An[i+1]; vom=i%7==3; m=(a0+a1)/2; n=(math.cos(m),math.sin(m)); nn=(n[0]*ca-n[1]*sa,n[0]*sa+n[1]*ca)
        for k in range(rows):
            if vom and k in(3,4): continue
            rr=r0+k*2.2; y=G0+y0+k*1.35; col=COL_[(i//7)%3] if not vom else [.55,.55,.53]; q=lambda a,R,yy:(X(a,R)[0],yy,X(a,R)[1])
            r.q2([q(a0,rr,y-1.35 if k else G0),q(a1,rr,y-1.35 if k else G0),q(a1,rr,y),q(a0,rr,y)],(-nn[0],0,-nn[1]),"beton_banche",P_SOCLE,ao=[.6,.6,1,1]); r.q2([q(a0,rr,y),q(a1,rr,y),q(a1,rr+2.2,y),q(a0,rr+2.2,y)],(0,1,0),"beton_banche",P_SOCLE)
            for d in(.35,1.35): r.q2([q(a0,rr+d+.45,y),q(a1,rr+d+.45,y),q(a1,rr+d+.5,y+.55),q(a0,rr+d+.5,y+.55)],(-nn[0],.3,-nn[1]),"peinture",P_DEVANT,1,col=col); r.q2([q(a0,rr+d,y+.38),q(a1,rr+d,y+.38),q(a1,rr+d+.45,y+.38),q(a0,rr+d+.45,y+.38)],(0,1,0),"peinture",P_DEVANT,3,col=col)
        yt=G0+y0+rows*1.35; ro=r0+rows*2.2; p0,p1=X(a0,ro),X(a1,ro); p4=[X(a0,r0),X(a1,r0),X(a1,ro),X(a0,ro)]
        # façade extérieure à lames et coursive
        r.q2([(p0[0],G0+4.2,p0[1]),(p1[0],G0+4.2,p1[1]),(p1[0],yt+1.1,p1[1]),(p0[0],yt+1.1,p0[1])],(nn[0],0,nn[1]),"beton_joint",P_MUR); r.q2([(p0[0],yt-1.35,p0[1]),(p1[0],yt-1.35,p1[1]),(p1[0],yt+1.1,p1[1]),(p0[0],yt+1.1,p0[1])],(-nn[0],0,-nn[1]),"beton_joint",P_MUR,ao=.8)
        e0,e1=X(a0,ro-4),X(a1,ro-4); r.q2([(e0[0],G0,e0[1]),(e1[0],G0,e1[1]),(e1[0],G0+4.2,e1[1]),(e0[0],G0+4.2,e0[1])],(nn[0],0,nn[1]),"rideau" if i%4 else "beton_banche",P_VOLET,ao=.6); r.q2([(e0[0],G0+4.2,e0[1]),(e1[0],G0+4.2,e1[1]),(p1[0],G0+4.2,p1[1]),(p0[0],G0+4.2,p0[1])],(0,-1,0),"beton_banche",P_SOCLE,ao=.4)
        # poteau, bracon et toiture en porte-à-faux
        g=np.array(X(a0,ro+.6)); r.box(g,G0,.8,yt+7-G0,.8,math.atan2(nn[1],nn[0]),"beton_banche",P_TRIM); w=np.array(X(a0,ro-17)); r.beam((g[0],yt+7,g[1]),(w[0],yt+9.6,w[1]),.35,.8,"peinture",P_TRIM); r.beam((g[0],yt+11,g[1]),(w[0],yt+9.8,w[1]),.12,.12,"peinture",P_FER,1); r.beam((g[0],yt+7,g[1]),(g[0],yt+11,g[1]),.4,.4,"peinture",P_TRIM)
        R0,R1=ro+2.5,ro-17.5; t=[X(a0,R0),X(a1,R0),X(a1,R1),X(a0,R1)]; ys=[yt+7.4,yt+7.4,yt+10.1,yt+10.1]
        r.q2([(p[0],y,p[1]) for p,y in zip(t,ys)],(nn[0]*.13,1,nn[1]*.13),"tole",P_NEUTRE,col=[.86,.87,.86]); r.q2([(p[0],y-.18,p[1]) for p,y in zip(t,ys)],(-nn[0]*.13,-1,-nn[1]*.13),"peinture",P_TRIM,ao=.55); r.q2([(t[2][0],ys[2]-.7,t[2][1]),(t[3][0],ys[3]-.7,t[3][1]),(t[3][0],ys[3],t[3][1]),(t[2][0],ys[2],t[2][1])],(-nn[0],0,-nn[1]),"peinture",P_TRIM)
        # collisions : trois marches de gradins, façade, toit
        for (ra,rb_,ya) in((r0,r0+6.6,G0+y0+1.35),(r0+6.6,r0+13.2,G0+y0+1.35*4),(r0+13.2,ro,G0+y0+1.35*7)):
            r.b.hullextra.append((np.array([X(a0,ra),X(a1,ra),X(a1,rb_),X(a0,rb_)]),G0+1,ya))
        r.b.ridges.append((np.array([t[0],t[1],t[2],t[3]]),yt+7.3,np.array([t[2],t[3]]),yt+10.1))
    # pelouse
    for k in range(12):
        u0,u1=-52.5+k*8.75,-52.5+(k+1)*8.75; F=lambda u,v:(c[0]+u*ca-v*sa,G0+.03,c[1]+u*sa+v*ca); r.q2([F(u0,-34),F(u1,-34),F(u1,34),F(u0,34)],(0,1,0),"herbe",P_NEUTRE,col=[.62,.78,.55] if k%2 else [.74,.88,.62])
    W=[.93,.93,.91]; L=lambda u0,v0,u1,v1:r.q2([(c[0]+u*ca-v*sa,G0+.045,c[1]+u*sa+v*ca) for u,v in((u0,v0),(u1,v0),(u1,v1),(u0,v1))],(0,1,0),"peinture",P_NEUTRE,1,col=W)
    for a in((-50.06,-32.06,50.06,-31.94),(-50.06,31.94,50.06,32.06),(-50.06,-32,-49.94,32),(49.94,-32,50.06,32),(-.06,-32,.06,32)): L(*a)
    for s in(-1,1):
        for a in((33.5,-20.2,33.62,20.2),(33.5,-20.2,50,-20.08),(33.5,20.08,50,20.2),(44.5,-9.2,44.62,9.2),(44.5,-9.2,50,-9.08),(44.5,9.08,50,9.2)): L(min(a[0]*s,a[2]*s),a[1],max(a[0]*s,a[2]*s),a[3])
        g=[(c[0]+50.1*s*ca-v*sa,c[1]+50.1*s*sa+v*ca) for v in(-3.66,3.66)]
        for p in g: r.cyl(p[0],p[1],G0,G0+2.44,.06,.06,"peinture",P_NEUTRE,6,3,col=W)
        r.beam((g[0][0],G0+2.44,g[0][1]),(g[1][0],G0+2.44,g[1][1]),.12,.12,"peinture",P_NEUTRE,3,col=W)
    r.ring(c[0],c[1],[(9.15,G0+.045),(9.03,G0+.045)],"peinture",P_NEUTRE,32,1,W)
    yt=G0+y0+rows*1.35; p=X(1.35,ro+3.2); n=np.array([math.cos(1.35)*ca-math.sin(1.35)*sa,math.cos(1.35)*sa+math.sin(1.35)*ca]); r.enseigne(5,p,(-n[1],n[0]),n,yt+1.3,26)
    q=X(2.0,ro-8); place("stade_toit",q[0],yt+8.95,q[1],0,"Toit du stade"); out.append(r.fini([X(a,ro+2.5) for a in An[:-1]],yt+11))
# ------------------------------------------------------------------ chantier et grues
def treillis(r,a,b,w,p,lv=3,pas=None,col=None,ep=.16):
    """Poutre treillis carrée entre deux points."""
    a,b=np.array(a,float),np.array(b,float); d=b-a; L=np.linalg.norm(d); d/=L; u=np.cross(d,UP) if abs(d[1])<.9 else np.array([1.,0,0]); u/=np.linalg.norm(u); v=np.cross(u,d); C=[(u*x+v*y)*w/2 for x,y in((-1,-1),(1,-1),(1,1),(-1,1))]; n=max(1,round(L/(pas or w)))
    for c in C: r.beam(a+c,b+c,ep,ep,"peinture",p,lv,col)
    for i in range(n):
        for k in range(4): e0,e1=a+d*L*i/n,a+d*L*(i+1)/n; c0,c1=C[k],C[(k+1)%4]; (c0,c1)=(c0,c1) if i%2 else (c1,c0); r.beam(e0+c0,e1+c1,ep*.6,ep*.6,"peinture",p,lv if n<34 else 1 if i%2 else lv,col)
def grue_tour(r,c,H,ang,p=P_DEVANT,col=None):
    x,z=c; r.box(c,G0,5,1.1,5,0,"beton_banche",P_SOCLE); treillis(r,(x,G0+1,z),(x,G0+H,z),1.8,p,3,2.4,col); d=R3(ang,1.); y=G0+H
    r.box((x+d[1]*1.6,z-d[0]*1.6),y-2.4,1.5,2.3,1.6,ang,"peinture",P_TRIM,hull=False); treillis(r,(x-d[0]*14,y+.8,z-d[1]*14),(x+d[0]*48,y+.8,z+d[1]*48),1.4,p,3,2.2,col,.14)
    r.beam((x,y,z),(x,y+9,z),.6,.6,"peinture",p,3,col); r.beam((x,y+9,z),(x+d[0]*36,y+1.5,z+d[1]*36),.07,.07,"peinture",P_FER); r.beam((x,y+9,z),(x-d[0]*12,y+1.5,z-d[1]*12),.07,.07,"peinture",P_FER)
    r.box((x-d[0]*12,z-d[1]*12),y-1.8,3,2.4,1.6,ang,"beton_banche",P_SOCLE,hull=False); h=np.array(c)+d*30; r.beam((h[0],y,h[1]),(h[0],y-22,h[1]),.05,.05,"peinture",P_FER); r.box(h,y-23,.6,1.,.4,ang,"peinture",p,hull=False,col=col)
    r.b.boxes.append((c,G0,1.9,H,1.9,0)); m=np.array(c)+d*17; r.b.boxes.append((tuple(m),y+.1,62,1.4,1.4,ang))
def chantier(out,sid):
    r=Rep("Chantier Volta","grille","affaires",G0,pal("cfcac0","d8d2c4","3a3e42","b0552a","6a6e70",dev="d9a21c"),sid()); R_=random.Random(4); J=[.93,.70,.10]; x0,z0=432.,-172.; nx,nz=6,4; bx_,bz=7.,7.; nf=9
    for f in range(nf+1):
        y=G0+f*3.6; w=nx*bx_+1.6; d=nz*bz+1.6; cut=0 if f<7 else (f-6)*bx_*1.6
        if f: r.box((x0+w/2-.8-cut/2,z0+d/2-.8),y-.28,w-cut,.28,d,0,"beton_banche",P_SOCLE,faces="nsewt"); r.q2([(x0-.8,y-.28,z0-.8),(x0-.8+w-cut,y-.28,z0-.8),(x0-.8+w-cut,y-.28,z0-.8+d),(x0-.8,y-.28,z0-.8+d)],(0,-1,0),"beton_banche",P_SOCLE,ao=.35)
        if f<nf:
            for i in range(nx+1):
                if i*bx_>w-cut-1.6-(bx_*1.6 if f>=6 else 0)+.1: continue
                for j in range(nz+1): r.box((x0+i*bx_,z0+j*bz),y,.5,3.4,.5,0,"beton_banche",P_SOCLE,hull=(i in(0,nx) or j in(0,nz) or f<2))
        if 0<f<nf:
            for (a,b) in(((x0-.7,z0-.7),(x0+w-.9-cut,z0-.7)),((x0-.7,z0+d-.9),(x0+w-.9-cut,z0+d-.9)),((x0-.7,z0-.7),(x0-.7,z0+d-.9))): r.ajour(a,b,y,1.05,"horizontal",P_DEVANT)
        if f==nf:
            for i in range(nx-3):
                for j in range(nz+1):
                    for k in range(4): p=(x0+i*bx_+(k%2)*.3-.15,z0+j*bz+(k//2)*.3-.15); r.beam((p[0],y,p[1]),(p[0]+R_.uniform(-.05,.05),y+1.3,p[1]),.03,.03,"tole_rouille",P_NEUTRE,1)
    r.box((x0+3*bx_,z0+1.5*bz),G0,6.4,nf*3.6+3,6.4,0,"beton_banche",P_MUR)   # noyau
    # échafaudage sur la face sud
    zf=z0+nz*bz+1.9
    for i in range(12): 
        x=x0-.5+i*3.4
        for dz in(0,1.1): r.cyl(x,zf+dz,G0,G0+19,.045,.045,"tole",P_NEUTRE,5,1,False)
    for f in range(9):
        y=G0+.4+f*2.05; r.q2([(x0-.5,y,zf),(x0+36.9,y,zf),(x0+36.9,y,zf+1.1),(x0-.5,y,zf+1.1)],(0,1,0),"bois",P_BOIS); r.q2([(x0-.5,y-.05,zf),(x0+36.9,y-.05,zf),(x0+36.9,y-.05,zf+1.1),(x0-.5,y-.05,zf+1.1)],(0,-1,0),"bois",P_BOIS,ao=.5); r.ajour((x0-.5,zf+1.1),(x0+36.9,zf+1.1),y,1.0,"filins",P_FER); r.b.boxes.append(((x0+18.2,zf+.55),y-.1,37.4,.1,1.1,0))
    grue_tour(r,(496.,-128.),62,2.55,col=J)
    # base de vie, bennes, matériaux, palissade
    for k,(x,z,y,cl) in enumerate([(394,-108,0,[.86,.86,.82]),(394,-105.4,0,[.86,.86,.82]),(400.4,-108,0,[.25,.42,.60]),(394,-108,2.7,[.86,.86,.82]),(400.4,-108,2.7,[.86,.86,.82])]): conteneur(r,(x,z),G0+y,0,cl,6.0)
    for k in range(9): p=(R_.uniform(404,420),R_.uniform(-150,-118)); r.box(p,G0,2.4,.9,1.1,R_.uniform(0,3),R_.choice(["brique_rouge","beton_banche","bois"]),P_NEUTRE)
    for k in range(14): z=-190+k*.5; r.beam((470,G0+.2+(k%3)*.12,-212+k*.18),(482,G0+.2+(k%3)*.12,-214+k*.18),.12,.12,"tole_rouille",P_NEUTRE,1)
    F=[(371,-76),(404,-177),(476,-193),(530,-237),(539,-237),(538,-190),(511,-86),(420,-76)]
    for i in range(len(F)):
        a,b=np.array(F[i],float),np.array(F[(i+1)%len(F)],float); L=np.hypot(*(b-a)); t=(b-a)/L; gaps=[(L*.45,L*.45+9)] if i==6 else []; k=0.
        while k<L-.3:
            e=min(k+2.4,L)
            if not any(g[0]<=k<g[1] for g in gaps): p=a+t*(k+e)/2; r.box(p,G0,e-k-.02,2.3,.1,math.atan2(t[1],t[0]),"tole",P_NEUTRE,col=[.90,.90,.87] if int(k/2.4)%5 else [.10,.32,.50])
            k=e
    g=np.array(F[6])+(np.array(F[7],float)-F[6])*.47; place("chantier",g[0],G0,g[1]-9,180,"Chantier Volta"); out.append(r.fini([(371,-237),(539,-237),(539,-76),(371,-76)],G0+72))
# ------------------------------------------------------------------ port
CC=[[.62,.20,.14],[.16,.34,.50],[.20,.42,.34],[.78,.52,.16],[.55,.56,.55],[.30,.24,.34],[.72,.71,.66],[.44,.16,.18]]
def conteneur(r,c,y,ang,col,L=12.19,hull=True):
    r.box(c,y,L,2.59,2.44,ang,"conteneur",P_NEUTRE,3,hull,col); ca,sa=math.cos(ang),math.sin(ang)
    for s in(-1,1):
        for t in(-1,1): p=(c[0]+ca*s*(L/2-.05)-sa*t*1.2,c[1]+sa*s*(L/2-.05)+ca*t*1.2); r.bx(p[0],p[1],y,.16,2.6,.16,ang,"peinture",P_NEUTRE,1,"nsew",1,[x*.8 for x in col])
def portique(r,x,z,sg,col):
    """Portique à conteneurs : jambes, poutre, flèche en porte-à-faux vers la mer (sg = sens en x)."""
    B=9.; W=16.; H=30.
    for dx in(-B,B):
        for dz in(-W/2,W/2): r.beam((x+dx,G0+1.2,z+dz),(x+dx*.92,G0+H,z+dz),1.1,1.1,"peinture",P_DEVANT,3,col); r.b.boxes.append(((x+dx,z+dz),G0,1.4,H,1.4,0)); r.box((x+dx,z+dz),G0,1.2,1.2,4.4,0,"peinture",P_FER,hull=False)
        r.beam((x+dx,G0+4.5,z-W/2),(x+dx,G0+4.5,z+W/2),.8,1.1,"peinture",P_DEVANT,3,col); r.beam((x+dx*.93,G0+H,z-W/2),(x+dx*.93,G0+H,z+W/2),1.,1.4,"peinture",P_DEVANT,3,col); r.beam((x+dx,G0+5,z-W/2),(x+dx*.95,G0+H-1,z+W/2),.35,.35,"peinture",P_DEVANT,3,col)
    for dz in(-3.4,3.4): r.beam((x-sg*20,G0+H+1.4,z+dz),(x+sg*44,G0+H+1.4,z+dz),.8,1.7,"peinture",P_DEVANT,3,col)
    for k in range(9): xx=x+sg*(-20+k*8); r.beam((xx,G0+H+1.4,z-3.4),(xx,G0+H+1.4,z+3.4),.4,.6,"peinture",P_DEVANT,3,col)
    r.b.boxes.append(((x+sg*12,z),G0+H+.6,64,1.8,7.4,0))
    for dz in(-3,3): r.beam((x+sg*B*.9,G0+H,z+dz*2),(x+sg*4,G0+H+16,z+dz*.5),.6,.6,"peinture",P_DEVANT,3,col); r.beam((x-sg*B*.9,G0+H,z+dz*2),(x+sg*4,G0+H+16,z+dz*.5),.6,.6,"peinture",P_DEVANT,3,col); r.beam((x+sg*4,G0+H+16,z+dz*.5),(x+sg*38,G0+H+2.2,z+dz),.16,.16,"peinture",P_FER); r.beam((x+sg*4,G0+H+16,z+dz*.5),(x-sg*19,G0+H+2.2,z+dz),.16,.16,"peinture",P_FER)
    r.box((x-sg*9,z),G0+H+2.4,9,4,6,0,"tole",P_NEUTRE,hull=False,col=[.85,.85,.82]); r.box((x+sg*17,z+4.6),G0+H-3.2,2.4,2.6,2.2,0,"peinture",P_TRIM,hull=False)
    for dz in(-1,1): r.beam((x+sg*22,G0+H,z+dz),(x+sg*22,G0+15,z+dz),.07,.07,"peinture",P_FER,1)
    r.box((x+sg*22,z),G0+14.2,2.4,.7,12,0,"peinture",P_FER,hull=False)
def navire(r,x,z0,z1,w,col,R_):
    """Porte-conteneurs : coque galbée à étrave, pont, château, conteneurs."""
    L=z1-z0; n=26; prof=[(-1.2,.55),(1.0,.86),(3.5,.96),(8.2,1.)]
    def hw(u,k): e=min(1,(u/.10))**.6 if u<.10 else 1.; f=min(1.,((1-u)/.24))**.62*(1. if k>.95 else k**(1+(u>.76)*2.2*(u-.76)/.24)) if u>.76 else k; return w/2*max(.02,e*.96 if u<.1 else 1.)*f
    for i in range(n):
        u0,u1=i/n,(i+1)/n
        for s in(-1,1):
            for (ya,ka),(yb,kb) in zip(prof[:-1],prof[1:]):
                a=(x+s*hw(u0,ka),ya+(2.6*(u0>.86)*(u0-.86)/.14 if ya>8 else 0),z0+L*u0); b=(x+s*hw(u1,ka),ya,z0+L*u1); c=(x+s*hw(u1,kb),yb+(2.6*max(0,u1-.86)/.14 if yb>8 else 0),z0+L*u1); d=(x+s*hw(u0,kb),yb+(2.6*max(0,u0-.86)/.14 if yb>8 else 0),z0+L*u0); nn=np.cross(np.array(b)-a,np.array(d)-a); nn=nn if nn[0]*s>0 else -nn
                if np.linalg.norm(nn)<1e-6: nn=np.array([s,0,0])
                r.q2([a,b,c,d],nn,"peinture",P_NEUTRE,col=[.45,.13,.11] if yb<1.5 else col)
        yy=8.0; r.q2([(x-hw(u0,1),yy,z0+L*u0),(x-hw(u1,1),yy,z0+L*u1),(x+hw(u1,1),yy,z0+L*u1),(x+hw(u0,1),yy,z0+L*u0)],(0,1,0),"peinture",P_NEUTRE,col=[.34,.20,.17])
    r.q2([(x-w*.48,-1,z0+.4),(x+w*.48,-1,z0+.4),(x+w*.48,8.2,z0),(x-w*.48,8.2,z0)],(0,0,-1),"peinture",P_NEUTRE,col=col)
    r.b.boxes.append(((x,z0+L*.42),0,w,8.,L*.84,0)); r.b.boxes.append(((x,z0+L*.92),0,w*.4,8,L*.14,0))
    zc=z0+13; r.box((x,zc),8,w*.92,14,10,0,"peinture",P_NEUTRE,col=[.88,.88,.85]); r.box((x,zc),22,w*1.05,3,7,0,"peinture",P_NEUTRE,col=[.92,.92,.9]); r.box((x,zc+3.52),23,w*.98,1.3,.06,0,"peinture",P_NEUTRE,hull=False,col=[.08,.11,.13]); r.cyl(x,zc-3,22,31,1.6,1.3,"peinture",P_NEUTRE,12,3,col=[.75,.42,.12])
    for f in range(4):
        for sd in(-1,1):
            for k in range(4): r.box((x-w*.36+k*w*.24,zc+5.03*sd),10+f*3.,1.6,1.1,.05,0,"peinture",P_NEUTRE,1,False,[.10,.14,.16])
    for i in range(int((L*.66)/13)):
        z=zc+13+i*13
        for j in range(int(w*.94/2.6)):
            h=R_.randint(1,4)
            for k in range(h): conteneur(r,(x-w*.47+1.4+j*2.6,z),8.+k*2.6,math.pi/2,R_.choice(CC),12.19,k==h-1)
def port(out,sid):
    R_=random.Random(12); r=Rep("Portiques du port","industriel","docks",G0,pal(dev="c8572a",fer="2f3438"),sid()); O_=[.86,.36,.12]
    for z in(400,470,540): portique(r,540,z,1,O_)
    for xx in(531,549): r.box((xx,480),G0-.02,.14,.1,250,0,"tole_rouille",P_NEUTRE,hull=False)
    place("port_grues",528,G0,436,-90,"Portiques du port"); out.append(r.fini([(530,390),(585,390),(585,550),(530,550)],G0+48))
    r=Rep("Terminal à conteneurs","industriel","docks",G0,pal(),sid())
    # allées de piles par rangs de six, hauteurs voisines dans une même pile
    for x0,ni,z0,nj,pz in((392,5,372,5,38.),(498,2,392,5,34.)):
        for j in range(nj):
            if x0==498 and j==1: continue   # aire de manœuvre dégagée devant les portiques
            for i in range(ni):
                base=R_.randint(1,4) if x0<400 else R_.randint(0,3)
                for k in range(6 if x0<400 else 5):
                    h=max(0,min(5,base+R_.choice([-1,0,0,1])))
                    for f in range(h): conteneur(r,(x0+i*13.4,z0+j*pz+k*2.75),G0+f*2.6,0,R_.choice(CC),12.19,f in(0,h-1))
    out.append(r.fini([(385,370),(518,370),(518,560),(385,560)],G0+12))
    r=Rep("Mâts d'éclairage","industriel","docks",G0,pal("9aa0a2","b8bcbc","3a3e42","4a4e50","6a7074"),sid())
    for mx,mz in((526.5,412),(526.5,462),(526.5,512),(459,384),(459,432),(459,482),(459,534),(713,428),(713,518),(748,470),(644,512)):
        r.cyl(mx,mz,G0,G0+22,.26,.13,"tole",P_NEUTRE,10,3); r.box((mx,mz),G0,1.1,.5,1.1,0,"beton_banche",P_SOCLE); r.ring(mx,mz,[(1.25,G0+21.2),(1.35,G0+21.2),(1.35,G0+21.45),(1.25,G0+21.45)],"peinture",P_FER,12,1)
        for a_ in range(6): p_=np.array([mx,mz])+R3(a_*math.pi/3,1.3); r.box(p_,G0+20.85,.62,.34,.46,a_*math.pi/3,"peinture",P_NEUTRE,3,False,col=[.92,.92,.86])
        projecteur(mx,G0+20.9,mz,(1.,.90,.72),3.2,9.,46.,0,1)
    out.append(r.fini([(459,384),(526.5,384),(526.5,534),(459,534)],G0+22))
    r=Rep("Porte-conteneurs Alizé","industriel","docks",G0,pal(),sid()); navire(r,581,372,556,25,[.10,.20,.30],R_); out.append(r.fini([(568,372),(594,372),(594,556),(568,556)],34))
    # entrepôts du Môle Neuf
    r=Rep("Entrepôt 7","industriel","docks",G0,pal("9a5a44","c9bda4","3a3e42","4a5a62",dev="d9a21c"),sid(),vi=7); r.volume([(656,436),(706,436),(706,500),(656,500)],G0,[(7.2,"rdc"),(4.2,"etage")],roof="tole"); r.enseigne(7,(706.3,468),(0,1),(1,0),G0+8.2,22); place("entrepot",738,G0,493,90,"Entrepôt 7"); out.append(r.fini([(656,436),(706,436),(706,500),(656,500)],G0+16))
    r=Rep("Entrepôt 9","industriel","docks",G0,pal("7d8a90","b9c0c2","3a3e42","6a3a2a"),sid(),vi=7); r.volume([(654,520),(706,520),(706,584),(654,584)],G0,[(6.8,"rdc"),(4.2,"etage")],roof="tole"); out.append(r.fini([(654,520),(706,520),(706,584),(654,584)],G0+15))
    r=Rep("Hangar du bassin","industriel","docks",G0,pal("a8a294","c9c2b0","3a3e42","2f4a5a"),sid(),vi=7); r.volume([(758,350),(798,350),(798,440),(758,440)],G0,[(6.8,"rdc")],roof="tole"); out.append(r.fini([(758,350),(798,350),(798,440),(758,440)],G0+11))
    r=Rep("Parc à conteneurs neuf","industriel","docks",G0,pal(),sid())
    for i in range(3):
        for j in range(3):
            for k in range(3):
                for f in range(R_.randint(0,3)): conteneur(r,(752+i*13.4+6,470+j*40+k*2.75),G0+f*2.6,0,R_.choice(CC))
    for y_ in range(4): r.cyl(690+0*y_,610,G0,G0+.1,.1,.1,"peinture",P_FER,4,1)
    for k in range(4): x=664+k*13; r.cyl(x,628,G0,G0+11,5.4,5.4,"tole",P_NEUTRE,20,3); r.cyl(x,628,G0+11,G0+12.4,5.4,.5,"tole",P_NEUTRE,20,3); r.b.boxes.append(((x,628),G0,9.4,11,9.4,0))
    out.append(r.fini([(655,470),(798,470),(798,640),(655,640)],G0+13))
# ------------------------------------------------------------------ pont haubané
def pont(out,sid,P,H):
    e=[x for x in P["E"] if x.cls=="pont"][0]; r=Rep("Pont des Embruns","bande","rive",8.,pal("d9d6cc","e4e1d8","3a3e42","4a5054","e8e8e4"),sid()); S=np.linspace(0,e.len,int(e.len/4)+1); w=e.half+e.walk+.25
    p=np.array([np.interp(S,e.s,e.pts[:,0]),np.interp(S,e.s,e.pts[:,1])]).T; t=np.gradient(p,axis=0); t/=np.linalg.norm(t,axis=1,keepdims=True); n=np.c_[-t[:,1],t[:,0]]; y=np.interp(S,e.s,e.y); q=lambda i,u,dy:(p[i][0]+n[i][0]*u,y[i]+dy,p[i][1]+n[i][1]*u)
    for i in range(len(S)-1):
        for (u0,d0),(u1,d1),nn in(((w,.32),(w,-1.),1),((w,-1.),(w*.55,-2.5),1),((w*.55,-2.5),(-w*.55,-2.5),0),((-w*.55,-2.5),(-w,-1.),-1),((-w,-1.),(-w,.32),-1),((w,.32),(w-.3,.32),2),((-w,.32),(-w+.3,.32),2)):
            N_=(n[i][0]*nn,-.5 if (d0+d1)<-3 else 0,n[i][1]*nn) if abs(nn)==1 else (0,-1 if nn==0 else 1,0); r.q2([q(i,u0,d0),q(i+1,u0,d0),q(i+1,u1,d1),q(i,u1,d1)],N_,"beton_banche",P_MUR,ao=.5 if nn==0 else .9)
        for s in(-1,1): r.ajour(q(i,s*(w-.15),0)[::2],q(i+1,s*(w-.15),0)[::2],y[i]+.32,1.0,"horizontal",P_FER,y2=y[i+1]+.32); r.ajour(q(i,s*(e.half+.3),0)[::2],q(i+1,s*(e.half+.3),0)[::2],y[i]+SW,.8,"filins",P_FER,y2=y[i+1]+SW)
        m=(p[i]+p[i+1])/2; d=p[i+1]-p[i]; L=np.hypot(*d); a=math.atan2(d[1],d[0])
        c=[p[i]-n[i]*w,p[i]+n[i]*w,p[i+1]+n[i+1]*w,p[i+1]-n[i+1]*w]
        for s in(-1,1): k=m+n[i]*s*(w-.15); r.b.boxes.append((tuple(k),min(y[i],y[i+1])-.1,L,1.45,.3,a))
        if i%3==0: r.b.hullextra.append((np.array([p[i]-n[i]*w,p[i]+n[i]*w,p[min(i+3,len(p)-1)]+n[i]*w,p[min(i+3,len(p)-1)]-n[i]*w]),float(min(y[i:i+4]))-1.4,float(min(y[i:i+4]))-.45))
    L=e.len
    for k,s in enumerate((L*.27,L*.73)):
        i=int(np.argmin(np.abs(S-s))); c=p[i]; N_=n[i]; T=t[i]; yd=y[i]; top=yd+58; an=math.atan2(T[1],T[0])
        r.box(c,-8,9,10.,34,an,"beton_banche",P_SOCLE); lp=lambda sd,u:c+N_*sd*u
        for sd in(-1,1):
            a=lp(sd,w+3.2); b=lp(sd,w+1.6); m=lp(sd,1.5); r.beam((a[0],1.5,a[1]),(b[0],yd+2,b[1]),3.2,2.4,"beton_joint",P_MUR); r.beam((b[0],yd+1.2,b[1]),(m[0],yd+40,m[1]),2.6,2.2,"beton_joint",P_MUR); r.b.boxes.append((tuple(b),0,2.6,yd+9,2.6,an))
            for f in range(5): u=w+1.6+(1.5-w-1.6)*f/5; r.b.boxes.append((tuple(lp(sd,u-1)),yd+8*f+2,2.4,8,3.2,an))
        r.beam((c[0],yd+38,c[1]),(c[0],top,c[1]),3.6,2.8,"beton_joint",P_MUR); r.b.boxes.append((tuple(c),yd+38,2.8,20,3.6,an)); a,b=lp(-1,w+2),lp(1,w+2); r.beam((a[0],yd-3.2,a[1]),(b[0],yd-3.2,b[1]),2.4,1.6,"beton_banche",P_MUR); r.cyl(c[0],c[1],top,top+3,.12,.05,"peinture",P_FER,6,3)
        for j in range(1,10):
            for d in(-1,1):
                i2=int(np.argmin(np.abs(S-(s+d*j*L*.0258))))
                for sd in(-1,1): g=q(i2,sd*(w-.4),.35); h=c+N_*sd*.9; r.beam((h[0],yd+40+j*1.75,h[1]),g,.15,.15,"peinture",P_TRIM)
    # culées
    for i,sg in((0,-1),(len(S)-1,1)):
        c=p[i]-t[i]*sg*-3.; an=math.atan2(t[i][1],t[i][0]); r.box(p[i]-t[i]*sg*3.5,-7,7.4,y[i]-1.2+7,2*w+.4,an,"moellon",P_NEUTRE)
    i=len(S)//2; place("pont_milieu",*(p[i]+n[i]*(e.half+1.5))[[0]],y[i]+SW,(p[i]+n[i]*(e.half+1.5))[1],0,"Pont des Embruns"); out.append(r.fini([p[0]-n[0]*w,p[-1]-n[-1]*w,p[-1]+n[-1]*w,p[0]+n[0]*w],70))
# ------------------------------------------------------------------ rive ouest
def phare(out,sid,ter):
    c=np.array([-1190.,566.]); g=float(ter([c])[0]); r=Rep("Phare de la Lône","provencal","rive",g,pal("f0ece0","d9d2c2","f0ede4","8a2f24","2c3032",dev="b3261e"),sid()); W=[.94,.93,.89]; RD=[.68,.10,.08]
    r.ring(c[0],c[1],[(6.4,g-3),(6.4,g+1.2),(5.4,g+1.2)],"moellon",P_NEUTRE,24); r.b.boxes.append((tuple(c),g-3,11,4.2,11,.4)); y=g+1.2; H=27.; rr=lambda u:4.1-1.5*u**.8
    for k in range(6): u0,u1=k/6,(k+1)/6; r.ring(c[0],c[1],[(rr(u0),y+H*u0),(rr((u0+u1)/2),y+H*(u0+u1)/2),(rr(u1),y+H*u1)],"enduit",P_NEUTRE,24,col=W if k%2==0 else RD)
    r.b.hullextra+= [(np.array([R3(a,rr(k/3)*1.) for a in np.linspace(0,6.28,11)[:-1]])+c,y+H*k/3+1-(1 if k==0 else 0),y+H*(k+1)/3) for k in range(3)]; yt=y+H
    r.ring(c[0],c[1],[(2.6,yt-.9),(3.9,yt-.1),(3.9,yt+.2),(2.0,yt+.2)],"pierre",P_TRIM,24); r.b.hullextra.append((np.array([R3(a,3.8) for a in np.linspace(0,6.28,11)[:-1]])+c,yt+.6,yt+.2))
    A=np.linspace(0,2*np.pi,17)
    for a,b in zip(A[:-1],A[1:]): r.ajour(c+R3(a,3.75),c+R3(b,3.75),yt+.2,1.0,"barreaux",P_FER)
    r.ring(c[0],c[1],[(1.75,yt+.2),(1.75,yt+1.1)],"peinture",P_NEUTRE,16,col=RD)
    for a in A[:-1]:
        p,q_=c+R3(a,1.7),c+R3(a+2*np.pi/16,1.7); n=R3(a+np.pi/16,1); 
        for o in(r.d,r.f): o.quad([(p[0],yt+1.1,p[1]),(q_[0],yt+1.1,q_[1]),(q_[0],yt+3.5,q_[1]),(p[0],yt+3.5,p[1])],(n[0],0,n[1]),None,P_NEUTRE,1,mode=GLASS,uv=[(0,300),(.2,300),(.2,300.5),(0,300.5)],lay=0,par=2)
        r.beam((p[0],yt+1.1,p[1]),(p[0],yt+3.5,p[1]),.07,.07,"peinture",P_FER)
    r.ring(c[0],c[1],[(2.05,yt+3.5),(1.5,yt+4.3),(.7,yt+4.9),(.12,yt+5.2)],"peinture",P_NEUTRE,16,col=RD); r.cyl(c[0],c[1],yt+5.1,yt+7.5,.06,.02,"peinture",P_FER,6,3); r.b.boxes.append((tuple(c),yt,3.4,5,3.4,0))
    for k in range(5): a=1.1; y1=y+2.+k*5; R1=rr((y1-y)/H)+.03; p=c+R3(a,R1); r.box(p,y1,.12,1.3,.7,a,"peinture",P_FER,hull=False); 
    p=c+R3(-.75,4.15); r.box(p,y,.25,2.3,1.2,-.75,"bois",P_BOIS,hull=False)
    # maison du gardien
    o=c+np.array([16.,-9.]); gg=float(ter([o])[0]); r.volume([o+(-5.5,-4),o+(5.5,-4),o+(5.5,4),o+(-5.5,4)],max(gg,g)+.2,[(3.1,"rdc"),(2.9,"etage")],roof="tuile")
    place("phare",-1180,float(ter([(-1180.,518.)])[0]),518,-150,"Phare de la Lône"); out.append(r.fini([c+(-6,-6),c+(22,-14),c+(22,6),c+(-6,6)],yt+7))
def villas(out,sid,P,H,ter):
    faites=[]; R_=random.Random(21); E={e.name+e.a:e for e in P["E"]}; k=0
    for e in P["E"]:
        if e.name not in("Quai des Villas","Chemin des Pins"): continue
        for s in np.arange(16,e.len-14,31.):
            i=int(np.argmin(np.abs(e.s-s))); t=e.pts[min(i+1,len(e.pts)-1)]-e.pts[max(i-1,0)]; t=t/np.hypot(*t); n=np.array([-t[1],t[0]])
            sd=1 if n[0]<0 else -1; n=n*sd; c=e.pts[i]+n*(e.half+e.walk+R_.uniform(13,16)); w,d=R_.uniform(12,16),R_.uniform(9,11.5); f=[c-t*w/2-n*d/2,c+t*w/2-n*d/2,c+t*w/2+n*d/2,c-t*w/2+n*d/2]; hs=ter(np.array(f)); y=float(max(hs.max(),e.y[i]+SW))+.25
            if hs.max()-hs.min()>4.5 or any(np.hypot(*(c-o))<25 for o in faites): continue
            faites.append(c)
            st=R_.choice(["provencal","provencal","moderne","artdeco"]); mur=R_.choice(["efe3cc","e6c9a0","f3efe6","e9d3bd","f0e6d2"]); r=Rep("Villa",st,"rive",y,pal(mur,"f0ebe0","f0ede4",R_.choice(["3f6a78","4a6b52","7d3f34","54708c"]),"3a3e42",toit="6a5a50"),sid(),vi=R_.randrange(16)); r.b.gmin=float(hs.min())-1
            key=(e.name=="Quai des Villas" and k==1); nom="Villa des Embruns" if key else "Villa"; r.b.meta["nom"]=nom; fl=[(3.3,"rdc"),(3.0,"porte_fen" if st=="artdeco" else ("balcon" if st=="moderne" else "etage"))]
            r.volume(f,y,fl,roof="tuile" if st=="provencal" else "plat")
            c2=c+t*(w/2+2.4)*(1 if k%2 else -1)+n*1.0; f2=[c2-t*2.35-n*3,c2+t*2.35-n*3,c2+t*2.35+n*3,c2-t*2.35+n*3]; r.volume(f2,y,[(3.0,"rdc")],roof="tuile" if st=="provencal" else "plat",equip=False)
            # terrasse, muret, piscine
            tt=c-n*(d/2+2.2); r.box(tt,y-1.6,w,1.6,4.4,math.atan2(t[1],t[0]),"dalles_beton",P_TRIM); g=e.pts[i]+n*(e.half+e.walk+.35); yr=float(e.y[i])+SW
            for q,ln in((g-t*8.6,11.5),(g+t*8.6,11.5)): r.box(q,yr-1,ln,2.3,.3,math.atan2(t[1],t[0]),"enduit_vieux",P_MUR); r.box(q,yr+1.3,ln+.1,.08,.42,math.atan2(t[1],t[0]),"tuile",P_NEUTRE,hull=False)
            st_=int(max(1,round((y-yr)/.19)));
            for j in range(st_): q=g+n*(.6+j*.34); r.box(q,yr-.3,2.0,.3+(j+1)*(y-yr)/st_,.36,math.atan2(t[1],t[0]),"pierre",P_TRIM,hull=False)
            a0=g+n*.4; a1=g+n*(.6+st_*.34+.4); r.b.ridges.append((np.array([a0-t*1.,a0+t*1.,a1+t*1.,a1-t*1.]),yr-.02,np.array([a1+t*1.,a1-t*1.]),y))
            # allée du portail à la terrasse
            b0=g+n*(.6+st_*.34); b1=c-n*(d/2+4.3); L=float((b1-b0)@n)
            if L>.3: r.box((b0+b1)/2,y-1.6,2.0,1.585,L+.2,math.atan2(t[1],t[0]),"dalles_beton",P_TRIM)
            if key: place("villa_quai",-932.7,float(ter([(-932.7,196.1)])[0]),196.1,-30,"Villa du quai")
            k+=1; out.append(r.fini(f,y+9))
def mas(out,sid,ter):
    """Maisons isolées dans les collines, sur terrasses de pierre sèche."""
    R_=random.Random(77); ok=[]
    for (x0,z0,x1,z1),nb in(((-420,-1000,620,-700),13),((700,-620,1150,-260),8),((900,-150,1300,60),4),((-1330,60,-1010,360),5)):
        n_=0
        for _ in range(400):
            if n_>=nb: break
            c=np.array([R_.uniform(x0,x1),R_.uniform(z0,z1)]); a=R_.uniform(0,3.14); t=np.array([math.cos(a),math.sin(a)]); n=np.array([-t[1],t[0]]); w,d=R_.uniform(11,17),R_.uniform(8,10); f=np.array([c-t*w/2-n*d/2,c+t*w/2-n*d/2,c+t*w/2+n*d/2,c-t*w/2+n*d/2]); g=np.array([c+t*i*(w/2+4)+n*j*(d/2+5) for i in(-1,1) for j in(-1,1)]); hs=ter(np.vstack([f,g]))
            if hs.min()<7 or hs.max()-hs.min()>5.5 or any(np.hypot(*(c-o))<60 for o in ok): continue
            ok.append(c); n_+=1; y=float(hs.max())+.2; r=Rep("Mas",R_.choice(["provencal","provencal","moderne"]),"rive",y,pal(R_.choice(["e6cda4","ecdcc0","e0bf98","efe8da"]),"f0ebe0","f0ede4",R_.choice(["4f6b52","7d3f34","54708c"]),"3a3e42",toit="6a5a50"),sid(),vi=R_.randrange(16)); r.b.gmin=float(hs.min())-1; plat=r.b.style=="moderne"
            r.volume(BA.orient(f),y,[(3.2,"rdc"),(2.9,"etage")],roof="plat" if plat else "tuile"); c2=c+t*(w/2+2.6)-n*.8; r.volume(BA.orient(np.array([c2-t*2.55-n*3,c2+t*2.55-n*3,c2+t*2.55+n*3,c2-t*2.55+n*3])),y,[(2.9,"rdc")],roof="plat" if plat else "tuile",equip=False)
            r.box(c,y-6.,w+9,5.985,d+10.,a,"moellon",P_SOCLE); r.box(c+n*(d/2+4.9),y-.05,w+9,.5,.35,a,"moellon",P_SOCLE,hull=False); out.append(r.fini(np.vstack([f,g]),y+9))
# ------------------------------------------------------------------ parc, métro, digue
def kiosque(out,sid):
    c=np.array([-318.,138.]); y=G0; r=Rep("Kiosque à musique","haussmann","centre",y,pal("e6dfcc","efe9da","2c3a34","2f4a42","24352f",toit="4a6a62"),sid()); n=8; R0=5.2; a=np.arange(n)*2*np.pi/n+.39; V=np.array([R3(x,R0+.5) for x in a])+c
    r.parapet(V,y-.4,1.35,"pierre_taille",P_MUR); r.cap(V,y+.965,"bois",P_BOIS,.9); r.b.hullextra.append((V,y+.5,y+.95)); ys=y+.95
    for i in range(n):
        p=R3(a[i],R0)+c; q_=R3(a[(i+1)%n],R0)+c; r.cyl(p[0],p[1],ys,ys+3.6,.09,.07,"peinture",P_FER,8,3); r.cyl(p[0],p[1],ys,ys+.5,.16,.1,"peinture",P_FER,8,1); r.b.boxes.append((tuple(p),ys,.2,3.6,.2,0))
        if i!=1: r.ajour(p,q_,ys,1.0,"volutes",P_FER); m=(p+q_)/2; d=q_-p; r.b.boxes.append((tuple(m),ys,float(np.hypot(*d)),1.,.1,math.atan2(d[1],d[0])))
        r.ajour(p,q_,ys+3.0,.62,"volutes",P_FER)
        n1=R3(a[i]+np.pi/n,1); rr=[(R0+.9,ys+3.55),(R0*.62,ys+4.7),(R0*.25,ys+5.5),(.25,ys+6.6)]
        for (ra,ya),(rb_,yb) in zip(rr[:-1],rr[1:]):
            A,B,C_,D=[R3(a[k%n],q)+c for k,q in((i,ra),(i+1,ra),(i+1,rb_),(i,rb_))]; h=math.hypot(ra-rb_,yb-ya); nn=(n1[0]*(yb-ya)/h,(ra-rb_)/h,n1[1]*(yb-ya)/h)
            r.q2([(A[0],ya,A[1]),(B[0],ya,B[1]),(C_[0],yb,C_[1]),(D[0],yb,D[1])],nn,"peinture",P_TOIT); r.q2([(A[0],ya-.1,A[1]),(B[0],ya-.1,B[1]),(C_[0],yb-.1,C_[1]),(D[0],yb-.1,D[1])],[-x for x in nn],"bois",P_BOIS,ao=.5)
    r.b.hullextra.append((np.array([R3(x,R0+.8) for x in a])+c,ys+4.7,ys+4.1)); r.cyl(c[0],c[1],ys+6.5,ys+7.6,.12,.02,"peinture",P_FER,6,3)
    d=R3(a[1]+np.pi/n,1); 
    for j in range(5): q=c+d*(R0+.6+j*.34); r.box(q,y-.1,.36,.1+.95-(j+1)*.17+.0,2.4,math.atan2(d[1],d[0]),"pierre",P_TRIM,hull=False)
    p0,p1=c+d*(R0+.3),c+d*(R0+2.4); s=np.array([-d[1],d[0]])*1.2; r.b.ridges.append((np.array([p1-s,p1+s,p0+s,p0-s]),y,np.array([p0+s,p0-s]),ys))
    p=c+d*11; place("parc_kiosque",p[0],y,p[1],math.degrees(math.atan2(d[0],d[1])),"Kiosque du parc"); out.append(r.fini(V,ys+7.6))
METRO=(-212.,50.5,6.4,3.0)   # centre x, z, longueur (x), largeur (z) de la trémie
def metro(out,sid):
    x,z,L,W=METRO; y=G0; r=Rep("Métro Kiosque","haussmann","centre",y,pal("ece8dc","d8d2c4","24352f","2f5a42","23382f"),sid()); T=[.90,.90,.86]; x0,x1,z0,z1=x-L/2,x+L/2,z-W/2,z+W/2; yb=y-3.4
    # parois carrelées et marches descendant vers l'ouest
    r.q2([(x0-3,yb,z0),(x1,yb,z0),(x1,y,z0),(x0-3,y,z0)],(0,0,1),"peinture",P_NEUTRE,col=T,ao=[.3,.5,.9,.7]); r.q2([(x0-3,yb,z1),(x1,yb,z1),(x1,y,z1),(x0-3,y,z1)],(0,0,-1),"peinture",P_NEUTRE,col=T,ao=[.3,.5,.9,.7]); r.q2([(x0-3,yb,z0),(x0-3,yb,z1),(x0-3,yb+2.7,z1),(x0-3,yb+2.7,z0)],(1,0,0),"rideau",P_FER,ao=.35); r.q2([(x0-3,yb+2.6,z0),(x0,yb+2.6,z0),(x0,yb+2.6,z1),(x0-3,yb+2.6,z1)],(0,-1,0),"peinture",P_NEUTRE,col=T,ao=.3); r.q2([(x0,yb+2.6,z0),(x0,yb+2.6,z1),(x0,y,z1),(x0,y,z0)],(1,0,0),"peinture",P_NEUTRE,col=T,ao=.7); r.q2([(x0-3,yb-.012,z0),(x0+1,yb-.012,z0),(x0+1,yb-.012,z1),(x0-3,yb-.012,z1)],(0,1,0),"dalles",P_SOCLE,ao=.4)
    n=18
    for i in range(n): xa=x1-.3-(L-1.)*i/n; xb=x1-.3-(L-1.)*(i+1)/n; yy=y-3.4*(i+1)/n; r.q2([(xa,yy,z0),(xb,yy,z0),(xb,yy,z1),(xa,yy,z1)],(0,1,0),"granit",P_SOCLE,ao=1-.5*i/n); r.q2([(xa,yy,z0),(xa,yy,z1),(xa,yy+3.4/n,z1),(xa,yy+3.4/n,z0)],(-1,0,0),"granit",P_SOCLE,ao=.7-.4*i/n)
    r.b.ridges.append((np.array([(x0+.6,z0),(x1,z0),(x1,z1),(x0+.6,z1)]),yb-.02,np.array([(x1,z0),(x1,z1)]),y))
    r.b.boxes.append(((x-1.5,z),yb-.4,L+3.4,.4,W+.5,0))   # fond de trémie : rien ne tombe sous la ville
    for q,sx,sz in(((x-.0,z0-.14),L+.3,.26),((x-.0,z1+.14),L+.3,.26),((x0-.14,z),.26,W)): r.box(q,y-3.6,sx,3.75,sz,0,"pierre",P_TRIM); 
    for a,b in(((x0-.1,z0-.14),(x1,z0-.14)),((x0-.1,z1+.14),(x1,z1+.14)),((x0-.14,z0-.1),(x0-.14,z1+.1))): r.ajour(a,b,y+.15,1.0,"deco",P_FER); m=(np.array(a)+b)/2; d=np.array(b,float)-a; r.b.boxes.append((tuple(m),y,float(np.hypot(*d)),1.15,.12,math.atan2(d[1],d[0])))
    # marquise de verre et mâts galbés
    for zz in(z0-.14,z1+.14):
        for i in range(8): u0,u1=i/8,(i+1)/8; f=lambda u:(x1+.1+.35*math.sin(u*2.6),y+3.0*u,zz); r.beam(f(u0),f(u1),.13,.13,"peinture",P_FER)
        r.cyl(x1+.1,zz,y+2.98,y+3.28,.09,.15,"peinture",P_NEUTRE,8,3,col=[1.,.72,.40])
    r.q2([(x0-.3,y+2.55,z0-.6),(x1+.6,y+3.05,z0-.6),(x1+.6,y+2.8,z),(x0-.3,y+2.35,z)],(0,1,.1),"peinture",P_FER,col=[.45,.55,.52]); r.q2([(x0-.3,y+2.35,z),(x1+.6,y+2.8,z),(x1+.6,y+3.05,z1+.6),(x0-.3,y+2.55,z1+.6)],(0,1,-.1),"peinture",P_FER,col=[.45,.55,.52]); r.q2([(x0-.3,y+2.5,z0-.6),(x1+.6,y+3.,z0-.6),(x1+.6,y+3.,z1+.6),(x0-.3,y+2.5,z1+.6)],(0,-1,0),"peinture",P_FER,ao=.6)
    for zz in(z0-.3,z1+.3): r.cyl(x0+.2,zz,y,y+2.6,.06,.06,"peinture",P_FER,6,3)
    # totem
    c=(x1+1.6,z1+1.0); r.cyl(c[0],c[1],y,y+3.6,.07,.05,"peinture",P_FER,8,3); k=7; u0,v0=(k%4)/4+.002,(k//4)/4+.002
    for nz in(1,-1): r.q2([(c[0]-.6,y+3.3,c[1]+.05*nz),(c[0]+.6,y+3.3,c[1]+.05*nz),(c[0]+.6,y+4.5,c[1]+.05*nz),(c[0]-.6,y+4.5,c[1]+.05*nz)],(0,0,nz),None,P_NEUTRE,uv=[(u0 if nz>0 else u0+.246,v0+.246),(u0+.246 if nz>0 else u0,v0+.246),(u0+.246 if nz>0 else u0,v0),(u0 if nz>0 else u0+.246,v0)],par=1,alpha=True,lay=9,col=[1,1,1])
    place("metro_entree",x1+2.4,y,z,90,"Métro Kiosque"); out.append(r.fini([(x0-3,z0),(x1+1,z0),(x1+1,z1),(x0-3,z1)],y+4.6))
# ------------------------------------------------------------------ lots choisis pour les services publics
def devant(P,l,tree):
    """Façade sur rue la plus longue : longueur, seuil (3 m devant le mur) et rectangle de jeu de 28 m sur 26 m."""
    c=BA.orient(l["poly"].simplify(.08)); q=P["blockq"][l["block"]]; best=None
    for i in range(len(c)):
        a,b=c[i],c[(i+1)%len(c)]; L=float(np.hypot(*(b-a)))
        if L<6 or (best and L<=best[0]): continue
        t=(b-a)/L; n=np.array([-t[1],t[0]]); m=(a+b)/2
        if any(P["B"][j] is not l for j in tree.query(Point(m+n*.45),predicate="intersects")) or q.exterior.distance(Point(m))>=(3.4 if l["zone"] in("residence","docks","affaires") else .8): continue
        o=m+n*3; best=(L,o,Polygon([o-t*14,o+t*14,o+t*14+n*26,o-t*14+n*26]))
    return best
def choisir(P):
    """Donne un rôle à des parcelles existantes, les plus proches du point voulu dont le parvis de jeu est libre de tout bâtiment."""
    from shapely.strtree import STRtree
    B=P["B"]; tree=STRtree([l["poly"] for l in B]); pris=[]; FX=[Point(i["x"],i["z"]) for i in json.load(open(TMP+"/mobilier.json")) if i["t"]=="feu"]
    for nom,x,z,zs,am,lm in(("banque",38,-46,("centre","affaires"),150,12),("caserne",60,-520,None,220,13),("commissariat",270,-300,("affaires","centre"),300,12),("noe",-318,-262,("butte",),90,6)):
        ok=[]
        for l in B:
            if l.get("inner") or "role" in l or (zs and l["zone"] not in zs) or l["poly"].area<am: continue
            f=devant(P,l,tree)
            if f is None or f[0]<lm or any(B[j]["poly"] is not l["poly"] for j in tree.query(f[2].buffer(1.2,join_style="mitre"),predicate="intersects")) or any(f[2].distance(q)<1.5 for q in FX) or any(f[2].intersects(q) for q in pris): continue
            ok.append((l["poly"].centroid.distance(Point(x,z)),id(l),l,f))
        d,_,l,f=min(ok); l["role"]=nom; pris.append(f[2]); print(nom,"à",round(d),"m du point voulu, seuil",f[1].round(1),"choix",len(ok))
def service(m,l,V):
    """Habillage des parcelles à rôle, appelé après la façade : colonnes, portes rouges, enseigne."""
    r=l["role"]; c=l["c"]; k=[i for i,q in enumerate(l["kinds"]) if q=="rue"]; i=max(k,key=lambda i:np.hypot(*(c[(i+1)%len(c)]-c[i]))); a,b=c[i],c[(i+1)%len(c)]; L=float(np.hypot(*(b-a))); t=(b-a)/L; n=np.array([-t[1],t[0]]); y=V.y; mid=(a+b)/2; ang=math.atan2(t[1],t[0]); M=m
    M.beam=lambda *x,**k_:Rep.beam(M,*x,**k_); M.q2=lambda *x,**k_:Rep.q2(M,*x,**k_)
    if r=="banque":
        w=min(L-1,17.); nc=6; H=V.y+l["hr"]+l["he"]*2-.3-y
        for j in range(nc): p=mid+t*(-w/2+.6+(w-1.2)*j/(nc-1))+n*.95; M.cyl(p[0],p[1],y+.5,y+H,.46,.38,"pierre",P_TRIM,14,3); M.bx(p[0],p[1],y,1.15,.5,1.15,ang,"pierre",P_TRIM,3); M.bx(p[0],p[1],y+H-.45,1.1,.45,1.1,ang,"pierre",P_TRIM,3); M.b.boxes.append((tuple(p),y,.9,H,.9,ang))
        p=mid+n*.8; M.bx(p[0],p[1],y+H,w+.8,1.3,1.6,ang,"pierre",P_TRIM,3); M.bx(p[0],p[1],y+H+1.3,w+1.2,.25,1.9,ang,"pierre",P_TRIM,3); q=lambda s,z,yy:((mid+t*s+n*z)[0],yy,(mid+t*s+n*z)[1]); h2=y+H+1.55
        M.q2([q(-w/2-.6,1.7,h2),q(w/2+.6,1.7,h2),q(0,1.7,h2+2.6),q(0,1.7,h2+2.6)],(n[0],0,n[1]),"pierre",P_TRIM)
        for s in(-1,1): M.q2([q(s*(w/2+.7),0,h2),q(s*(w/2+.7),1.85,h2),q(0,1.85,h2+2.75),q(0,0,h2+2.75)],(t[0]*s*.25,1,t[1]*s*.25),"pierre",P_TRIM)
        Rep.enseigne(M,4,mid+n*1.63,t,n,y+H+.05,min(9.6,w*.8)); titre,k_="Banque des Arsenaux","banque"
    elif r=="caserne":
        for j in range(3): p=mid+t*(j-1)*5.4+n*.12; M.bx(p[0],p[1],y,4.3,4.0,.12,ang,"rideau",P_NEUTRE,3,"nsewt",1,[.70,.09,.07]); M.bx(p[0],p[1],y+4.,4.9,.3,.4,ang,"pierre",P_TRIM,3)
        for j in range(4): p=mid+t*(j-1.5)*5.4+n*.14; M.bx(p[0],p[1],y,.7,4.3,.3,ang,"pierre",P_TRIM,3)
        Rep.enseigne(M,2,mid+n*.32,t,n,y+4.35,9.); p=mid-n*4+t*(L/2-3.5); M.bx(p[0],p[1],V.top,4.2,9,4.2,ang,"brique_rouge",P_NEUTRE,3); M.bx(p[0],p[1],V.top+9,4.8,.4,4.8,ang,"pierre",P_TRIM,3); M.b.boxes.append((tuple(p),V.top,4.2,9.4,4.2,ang)); titre,k_="Caserne des sapeurs-pompiers","caserne"
    elif r=="commissariat":
        p=mid+n*1.3; M.bx(p[0],p[1],y+3.5,9,.35,2.6,ang,"peinture",P_NEUTRE,3,"nsewt",1,[.10,.20,.40]); M.b.boxes.append((tuple(p),y+3.5,9,.35,2.6,ang)); Rep.enseigne(M,3,mid+n*2.65,t,n,y+3.5,7.)
        for j,cl in enumerate(([.10,.18,.45],[.93,.93,.92],[.80,.12,.14])): p=mid+n*2.62; M.bx(p[0],p[1],y+3.44-j*.06,9,.06,.05,ang,"peinture",P_NEUTRE,3,"nsewt",1,cl)   # liseré tricolore sous l'auvent
        p=mid+n*1.2; projecteur(p[0],y+3.2,p[1],(1.,.93,.80),.9,2.6,14.,0,1)   # plafonnier de l'entrée
        for s in(-4,4): p=mid+t*s+n*2.3; M.cyl(p[0],p[1],y,y+3.5,.1,.1,"peinture",P_FER,8,3); M.b.boxes.append((tuple(p),y,.25,3.5,.25,0))
        p=mid+t*5.6+n*.6; M.cyl(p[0],p[1],y+4.5,y+9,.05,.04,"peinture",P_TRIM,6,3)
        for j,cl in enumerate(([.10,.18,.45],[.93,.93,.92],[.80,.12,.14])): g=p+n*(.35+j*.55); M.bx(g[0],g[1],y+7.4,.55,1.2,.02,ang+math.pi/2,"peinture",P_NEUTRE,3,"nsewt",1,cl)
        titre,k_="Commissariat central","commissariat"
    else: titre,k_="Appartement de Noé","appartement_noe"
    for j in((-1,1) if r!="noe" else (0,)): f=mid+t*min(L*.42,8.)*j+n*.55; M.bx(f[0],f[1],y+6.1,.5,.3,.4,ang,"peinture",P_FER,3); projecteur(f[0]+n[0]*.3,y+6.0,f[1]+n[1]*.3,(1.,.88,.68),1.3,3.4,24.,0,1)   # projecteurs de façade
    o=mid+n*3.0; place(k_,o[0],y,o[1],math.degrees(math.atan2(n[0],n[1])),titre); m.b.meta["nom"]=titre
# ------------------------------------------------------------------ assemblage
def lots(P,H):
    from scipy.interpolate import LinearNDInterpolator
    z=np.load(TMP+"/relief.npz"); T=LinearNDInterpolator(z["q"],z["h"]); ter=lambda q:np.nan_to_num(T(np.asarray(q,float)),nan=6.)
    out=[]; n=[len(P["B"])-1]
    def sid(): n[0]+=1; return n[0]
    for f in(helion,hopital,labo,stade,chantier,port): f(out,sid)
    pont(out,sid,P,H); phare(out,sid,ter); villas(out,sid,P,H,ter); mas(out,sid,ter); kiosque(out,sid); metro(out,sid)
    # horloge de la place
    r=Rep("Horloge de la place","haussmann","centre",G0+.16,pal("ece8dc","d8d2c4","24352f","2f5a42","23382f"),sid()); y=G0+.16; hz=-16.8
    r.ring(0,hz,[(1.5,y),(1.5,y+.35),(1.1,y+.35),(1.1,y+.7),(.55,y+.8),(.42,y+1.3)],"pierre_taille",P_TRIM,20); r.ring(0,hz,[(.30,y+1.2),(.22,y+3.2),(.19,y+5.),(.42,y+5.25),(.42,y+5.45),(.0,y+5.45)],"peinture",P_FER,14); r.b.boxes.append(((0,hz),y,2.2,.8,2.2,0)); r.b.boxes.append(((0,hz),y+.8,.6,6.4,.6,0))
    r.box((0,hz),y+5.45,1.5,1.5,1.5,0,"peinture",P_FER,3,False); r.ring(0,hz,[(1.05,y+6.95),(.8,y+7.25),(.25,y+7.75),(.05,y+8.5)],"peinture",P_FER,12)
    for k in range(4):
        n_=R3(k*math.pi/2,1); t_=np.array([-n_[1],n_[0]]); o_=np.array([0,hz])+n_*.77; F=lambda u,v,e=0.: (o_[0]+t_[0]*u+n_[0]*e,y+6.2+v,o_[1]+t_[1]*u+n_[1]*e); A_=np.linspace(0,2*np.pi,17)
        for a_,b_ in zip(A_[:-1],A_[1:]): r.q2([F(.02*math.cos(a_),.02*math.sin(a_)),F(.62*math.cos(a_),.62*math.sin(a_)),F(.62*math.cos(b_),.62*math.sin(b_)),F(.02*math.cos(b_),.02*math.sin(b_))],(n_[0],0,n_[1]),"peinture",P_NEUTRE,1,col=[.95,.93,.86])
        for a_,l_ in((math.radians(60),.34),(math.radians(148),.5)): r.beam(F(0,0,.02),F(l_*math.cos(a_),l_*math.sin(a_),.02),.05,.02,"peinture",P_FER,1)
    projecteur(0,y+5.2,hz+1.2,(1.,.84,.60),1.,2.6,16.,0,1); out.append(r.fini([(-1.5,hz-1.5),(1.5,hz-1.5),(1.5,hz+1.5),(-1.5,hz+1.5)],y+8.5))
    place("place_centrale",0,6.3,-13,0,"Place de l'Horloge"); json.dump(LIEUX,open(TMP+"/lieux.json","w"),ensure_ascii=False,indent=1)
    print("repères",len(out),"lieux",len(LIEUX),sorted(LIEUX)); return out
def aires():
    """Rectangles de jeu devant les lieux nommés : 28 m de large, 26 m de profondeur."""
    o={}
    for k,l in LIEUX.items():
        if "toit" in k or k=="pont_milieu": continue
        t=math.radians(l["cap"]); X=np.array([math.cos(t),-math.sin(t)]); Z=np.array([math.sin(t),math.cos(t)]); p=np.array([l["x"],l["z"]]); o[k]=Polygon([p-X*14,p+X*14,p+X*14+Z*26,p-X*14+Z*26])
    return o
def degager():
    """Retire le mobilier des aires de jeu et de la trémie du métro ; écrit aussi les projecteurs."""
    import pickle
    IT=json.load(open(TMP+"/mobilier.json")); LA=pickle.load(open(TMP+"/lampes.pkl","rb")); x,z,L,W=METRO; Z=[g.buffer(.8) for g in aires().values()]+[box(x-L/2-3,z-W/2-1,x+L/2+3,z+W/2+1)]; U=shapely.union_all(Z); hors=lambda a,b: not U.contains(Point(a,b))
    J=[i for i in IT if i["t"] in("voiture","feu") or hors(i["x"],i["z"])]; LA2=[l for l in LA if hors(l[0],l[1])]
    print("aires dégagées : objets retirés",len(IT)-len(J),"lampes",len(LA)-len(LA2)); json.dump(J,open(TMP+"/mobilier.json","w")); pickle.dump(LA2,open(TMP+"/lampes.pkl","wb")); json.dump(PROJ,open(TMP+"/projecteurs.json","w"))
