"""Modules de façade paramétriques : chaque travée est une petite maquette (mur, tableau, châssis, vitrage, appui, volets, balcon…).
Repère local : x le long de la façade, y vers le haut, z vers la rue (0 = nu du mur)."""
import numpy as np, math
from geo import LAYER,METRES
OPA,TILE,GLASS,METAL=0,1,2,5
# palette par bâtiment : indices de couleur
P_MUR,P_TRIM,P_CHASSIS,P_VOLET,P_FER,P_SOCLE,P_TOIT,P_BOIS,P_NEUTRE,P_DEVANT=range(10)
ROOM_LOG,ROOM_BUR,ROOM_COM,ROOM_IND=0,1,2,3
class Mo:
    """Collecte de quadrilatères : sommets, normale, matière, couleur de palette, occlusion."""
    def __init__(s): s.v=[];s.n=[];s.uv=[];s.lay=[];s.mode=[];s.pal=[];s.ao=[];s.par=[];s.met=[]
    def q(s,pts,n,mat,pal,ao=1.,mode=OPA,uv=None,par=0):
        p=np.asarray(pts,float); n=np.asarray(n,float); n=n/np.linalg.norm(n)
        if uv is None:
            if abs(n[1])>.8: uv=p[:,[0,2]]*[1,1]
            elif abs(n[0])>.8: uv=np.c_[p[:,2],-p[:,1]]
            else: uv=np.c_[p[:,0],-p[:,1]]
        s.v.append(p); s.n.append(n); s.uv.append(np.asarray(uv,float)); s.lay.append(LAYER[mat] if isinstance(mat,str) else mat); s.mode.append(mode); s.pal.append(pal); s.ao.append(np.broadcast_to(np.asarray(ao,float),(4,))); s.par.append(par); s.met.append(METRES[mat] if isinstance(mat,str) else 1.)
    def rect(s,x0,x1,y0,y1,z,mat,pal,ao=1.,mode=OPA,uv=None,par=0):
        if x1-x0<1e-4 or y1-y0<1e-4: return
        s.q([(x0,y0,z),(x1,y0,z),(x1,y1,z),(x0,y1,z)],(0,0,1),mat,pal,ao,mode,uv,par)
    def box(s,x0,x1,y0,y1,z0,z1,mat,pal,f="flrtb",ao=1.,mode=OPA):
        if "f" in f: s.rect(x0,x1,y0,y1,z1,mat,pal,ao,mode)
        if "l" in f: s.q([(x0,y0,z0),(x0,y0,z1),(x0,y1,z1),(x0,y1,z0)],(-1,0,0),mat,pal,ao,mode)
        if "r" in f: s.q([(x1,y0,z1),(x1,y0,z0),(x1,y1,z0),(x1,y1,z1)],(1,0,0),mat,pal,ao,mode)
        if "t" in f: s.q([(x0,y1,z1),(x1,y1,z1),(x1,y1,z0),(x0,y1,z0)],(0,1,0),mat,pal,ao,mode)
        if "b" in f: s.q([(x0,y0,z0),(x1,y0,z0),(x1,y0,z1),(x0,y0,z1)],(0,-1,0),mat,pal,ao*.6,mode)
    def prof(s,x0,x1,yz,mat,pal,ao=1.,ends=True):
        """Profil (y,z) extrudé en x, du bas vers le haut, face vers l'extérieur."""
        u=0.
        for (y0,z0),(y1,z1) in zip(yz[:-1],yz[1:]):
            d=math.hypot(y1-y0,z1-z0); n=(0,-(z1-z0),(y1-y0)); a=ao*(.62 if n[1]<-.3*d else 1.)
            s.q([(x0,y0,z0),(x1,y0,z0),(x1,y1,z1),(x0,y1,z1)],n,mat,pal,a,uv=[(x0,-u),(x1,-u),(x1,-u-d),(x0,-u-d)]); u+=d
        if ends:
            for x,sg in((x0,-1),(x1,1)):
                for (y0,z0),(y1,z1) in zip(yz[:-1],yz[1:]):
                    if abs(y1-y0)<1e-4: continue
                    s.q([(x,y0,0),(x,y0,z0),(x,y1,z1),(x,y1,0)],(sg,0,0),mat,pal,ao)
    def done(s):
        k=len(s.v); 
        if k==0: return None
        return dict(p=np.concatenate(s.v),n=np.repeat(np.array(s.n),4,0),uv=np.concatenate(s.uv),lay=np.repeat(s.lay,4),mode=np.repeat(s.mode,4),pal=np.repeat(s.pal,4),ao=np.concatenate(s.ao),par=np.repeat(s.par,4),met=np.repeat(s.met,4),nq=k)
def glass(m,x0,x1,y0,y1,z,w,h,room,ao=1.):
    """Vitrage : uv = position dans la travée (0..1), lue par la parallaxe d'intérieur."""
    m.rect(x0,x1,y0,y1,z,0,P_NEUTRE,ao,GLASS,uv=[((x0+w/2)/w,y0/h),((x1+w/2)/w,y0/h),((x1+w/2)/w,y1/h),((x0+w/2)/w,y1/h)],par=room)
def frame(m,x0,x1,y0,y1,z,t,pal,nv=1,nh=0,mat="peinture",tr=None):
    """Dormant et montants : nv vantaux, nh traverses."""
    m.rect(x0,x0+t,y0,y1,z,mat,pal,.8); m.rect(x1-t,x1,y0,y1,z,mat,pal,.8); m.rect(x0+t,x1-t,y0,y0+t,z,mat,pal,.85); m.rect(x0+t,x1-t,y1-t,y1,z,mat,pal,.65)
    for i in range(1,nv): c=x0+(x1-x0)*i/nv; m.rect(c-t*.6,c+t*.6,y0+t,y1-t,z,mat,pal,.8)
    ys=[y0+(y1-y0)*(i+1)/(nh+1) for i in range(nh)] if tr is None else tr
    for y in ys: m.rect(x0+t,x1-t,y-t*.4,y+t*.4,z-.004,mat,pal,.8)
def opening(m,w,h,x0,x1,y0,y1,d,mat,pal,reveal=None,rmat=None,below=None):
    """Mur percé : quatre panneaux et le tableau de profondeur d."""
    a=.93; rp=pal if reveal is None else reveal; rm=mat if rmat is None else rmat
    m.rect(-w/2,x0,0,h,0,mat,pal); m.rect(x1,w/2,0,h,0,mat,pal)
    m.rect(x0,x1,0,y0,0,mat,pal,[1,1,.8,.8]); m.rect(x0,x1,y1,h,0,mat,pal)
    m.q([(x0,y0,0),(x0,y0,-d),(x0,y1,-d),(x0,y1,0)],(1,0,0),rm,rp,[.9,.55,.5,.85]); m.q([(x1,y0,-d),(x1,y0,0),(x1,y1,0),(x1,y1,-d)],(-1,0,0),rm,rp,[.55,.9,.85,.5])
    m.q([(x0,y0,0),(x1,y0,0),(x1,y0,-d),(x0,y0,-d)],(0,1,0),rm,rp,[1,1,.6,.6]); m.q([(x0,y1,-d),(x1,y1,-d),(x1,y1,0),(x0,y1,0)],(0,-1,0),rm,rp,[.4,.4,.65,.65])
def shutters(m,x0,x1,y0,y1,state):
    """Volets persiennés : 0 ouverts contre le mur, 1 entrouverts, 2 fermés."""
    hw=(x1-x0)/2
    if state==2:
        m.box(x0,x0+hw-.01,y0,y1,-.1,-.05,"peinture",P_VOLET,"f",.8); m.box(x0+hw+.01,x1,y0,y1,-.1,-.05,"peinture",P_VOLET,"f",.8)
        n=9
        for i in range(n): y=y0+(y1-y0)*(i+.5)/n; m.rect(x0+.07,x0+hw-.07,y-.02,y+.02,-.046,"peinture",P_VOLET,.35); m.rect(x0+hw+.07,x1-.07,y-.02,y+.02,-.046,"peinture",P_VOLET,.35)
        return
    for sg,e in((-1,x0),(1,x1)):
        a,b=(e-hw-.02,e-.02) if sg<0 else (e+.02,e+hw+.02)
        m.box(a,b,y0-.02,y1+.02,.02,.07,"peinture",P_VOLET,"flrt",.95)
        for i in range(7): y=y0+(y1-y0)*(i+.7)/7.4; m.rect(a+.07,b-.07,y-.025,y+.035,.073,"peinture",P_VOLET,.5)
def railing(A,x0,x1,y0,z,row,h=1.0,sides=0.,pal=P_FER):
    """Garde-corps ajouré (planche alpha) ; sides = profondeur des retours."""
    v0,v1=row_uv(row); L=row_len(row)
    A.q([(x0,y0,z),(x1,y0,z),(x1,y0+h,z),(x0,y0+h,z)],(0,0,1),row_layer(row),pal,1,uv=[(x0/L,v1),(x1/L,v1),(x1/L,v0),(x0/L,v0)])
    if sides:
        for x,sg in((x0,-1),(x1,1)): A.q([(x,y0,z-sides),(x,y0,z),(x,y0+h,z),(x,y0+h,z-sides)],(sg,0,0),row_layer(row),pal,1,uv=[(0,v1),(sides/L,v1),(sides/L,v0),(0,v0)])
# planches ajourées : rangées de 256 px, 4 m de long
ROWS={"volutes":0,"barreaux":1,"horizontal":2,"verre":3,"deco":4,"caillebotis":5,"grillage":6,"lances":7,"store_raye":8,"store_uni":9,"filins":10,"echelle":11}
def row_layer(r): return ROWS[r]//4
def row_uv(r): k=ROWS[r]%4; return k/4+.004,(k+1)/4-.004
def row_len(r): return 4.
# ---------------------------------------------------------------- travées d'étage
def bay(style,kind,w,h,var=0):
    """Renvoie (module opaque, module ajouré)."""
    m,A=Mo(),Mo(); hw=w/2
    if style=="haussmann":
        ww=min(1.25,w*.46); y0=.12 if kind!="cour" else .85; y1=min(h-.55,y0+2.35) if kind!="cour" else min(h-.6,2.5); x0,x1=-ww/2,ww/2
        opening(m,w,h,x0,x1,y0,y1,.28,"pierre",P_MUR); glass(m,x0,x1,y0,y1,-.26,w,h,ROOM_LOG); frame(m,x0,x1,y0,y1,-.22,.07,P_CHASSIS,2,0,tr=[y1-.55] if kind!="cour" else None)
        if kind=="cour": m.prof(x0-.08,x1+.08,[(y0-.1,0),(y0-.1,.07),(y0,.08),(y0+.0,0)],"pierre",P_TRIM); return m.done(),None
        # chambranle mouluré, agrafe et bandeau d'étage
        for a,b in((x0-.17,x0),(x1,x1+.17)): m.box(a,b,y0,y1,0,.05,"pierre",P_TRIM,"flr")
        m.prof(x0-.17,x1+.17,[(y1,.05),(y1+.16,.05),(y1+.16,.12),(y1+.24,.18),(y1+.27,.18),(y1+.30,0)],"pierre",P_TRIM) if kind!="attique" else m.box(x0-.17,x1+.17,y1,y1+.15,0,.05,"pierre",P_TRIM,"flrt")
        if kind=="etage": m.prof(-.12,.12,[(y1-.05,.02),(y1+.0,.13),(y1+.16,.15)],"pierre",P_TRIM)
        m.prof(-hw,hw,[(h-.17,0),(h-.15,.05),(h-.06,.07),(h-.02,.10),(h,0)],"pierre",P_TRIM,ends=False)
        if kind=="balcon":
            m.box(-hw,hw,-.16,0.0,0,.78,"pierre",P_TRIM,"ftb",.95); 
            for x in(-ww/2-.25,ww/2+.25): m.prof(x-.09,x+.09,[(-.62,.02),(-.5,.16),(-.3,.42),(-.16,.6)],"pierre",P_TRIM,.8)
            railing(A,-hw,hw,0.02,.72,"volutes",1.0)
        else:
            m.prof(x0-.2,x1+.2,[(y0-.12,0),(y0-.12,.12),(y0-.03,.15),(y0,.15),(y0,0)],"pierre",P_TRIM); railing(A,x0-.02,x1+.02,y0,.06,"volutes",.95)
    elif style=="provencal":
        ww=min(.98,w*.4); y0=.85; y1=min(h-.38,y0+1.5); 
        if kind=="porte_fen": y0=.05; y1=min(h-.38,2.25)
        if kind=="petit": ww=.7; y0=1.0; y1=1.75
        x0,x1=-ww/2,ww/2; mat="enduit" if var%3 else "enduit_vieux"
        opening(m,w,h,x0,x1,y0,y1,.24,mat,P_MUR); glass(m,x0,x1,y0,y1,-.2,w,h,ROOM_LOG); frame(m,x0,x1,y0,y1,-.16,.06,P_CHASSIS,2 if ww>.8 else 1,2 if ww>.8 else 1)
        # encadrement peint, appui de pierre
        for a,b in((x0-.12,x0),(x1,x1+.12)): m.rect(a,b,y0,y1+.12,.012,"enduit",P_TRIM)
        m.rect(x0,x1,y1,y1+.12,.012,"enduit",P_TRIM); m.prof(x0-.14,x1+.14,[(y0-.09,0),(y0-.09,.1),(y0-.02,.12),(y0,.12),(y0,0)],"pierre",P_TRIM)
        if kind!="petit" and kind!="cour": shutters(m,x0,x1,y0,y1,[0,0,2,0][var%4])
        if kind=="porte_fen": m.box(x0-.35,x1+.35,-.12,.04,0,.62,"pierre",P_TRIM,"flrtb"); railing(A,x0-.33,x1+.33,.04,.58,"barreaux",.95,.58)
    elif style=="brique":
        bm="brique_rouge" if var%2==0 else "brique_brune"; ww=min(2.5,w-1.0); y0=.8; y1=h-.55; x0,x1=-ww/2,ww/2
        if kind=="cour": ww=1.2;x0,x1=-.6,.6
        opening(m,w,h,x0,x1,y0,y1,.32,bm,P_NEUTRE); glass(m,x0,x1,y0,y1,-.28,w,h,ROOM_LOG if var%3 else ROOM_BUR)
        n=4 if ww>1.5 else 2; frame(m,x0,x1,y0,y1,-.24,.045,P_FER,n,3)
        m.box(x0-.2,x1+.2,y1,y1+.3,0,.05,"pierre",P_TRIM,"flrtb"); m.prof(x0-.12,x1+.12,[(y0-.14,0),(y0-.14,.11),(y0-.02,.13),(y0,.13),(y0,0)],"pierre",P_TRIM)
        # pilastres et bandeau de briques en saillie
        if kind!="cour": m.box(-hw,-hw+.3,0,h,0,.12,bm,P_NEUTRE,"fr"); m.box(hw-.3,hw,0,h,0,.12,bm,P_NEUTRE,"fl")
        m.box(-hw+.3,hw-.3,h-.14,h,0,.07,bm,P_NEUTRE,"ftb",.95)
    elif style=="annees70":
        mat="beton_use" if var%2 else "enduit"
        if kind=="loggia":
            d=1.25; m.rect(-hw,-hw+.12,0,h,0,mat,P_MUR); m.rect(hw-.12,hw,0,h,0,mat,P_MUR); m.rect(-hw+.12,hw-.12,h-.25,h,0,mat,P_MUR,.95); a,b=-hw+.12,hw-.12
            m.q([(a,0,0),(a,0,-d),(a,h-.25,-d),(a,h-.25,0)],(1,0,0),mat,P_TRIM,[.8,.45,.4,.8]); m.q([(b,0,-d),(b,0,0),(b,h-.25,0),(b,h-.25,-d)],(-1,0,0),mat,P_TRIM,[.45,.8,.8,.4])
            m.q([(a,h-.25,-d),(b,h-.25,-d),(b,h-.25,0),(a,h-.25,0)],(0,-1,0),mat,P_TRIM,[.35,.35,.6,.6]); m.q([(a,0,0),(b,0,0),(b,0,-d),(a,0,-d)],(0,1,0),"dalles_beton",P_TRIM,[.7,.7,.4,.4])
            m.rect(a,-.95,0,h-.25,-d,mat,P_TRIM,.5); m.rect(-.95,1.05,2.2,h-.25,-d,mat,P_TRIM,.45); m.rect(1.05,b,0,h-.25,-d,mat,P_TRIM,.5); glass(m,-.95,1.05,0,2.2,-d,w,h,ROOM_LOG,.7); frame(m,-.95,1.05,0,2.2,-d+.03,.06,P_CHASSIS,2)
            m.box(-hw,hw,-.12,.92,0,.14,"beton_banche" if var%3 else "peinture",P_VOLET if var%3==0 else P_TRIM,"ftb"); m.q([(-hw,.92,0),(hw,.92,0),(hw,-.0,0),(-hw,-.0,0)][::-1],(0,0,-1),mat,P_TRIM,.5)
            m.box(-hw,hw,.98,1.02,.05,.09,"peinture",P_FER,"ft")
        else:
            ww=min(1.9 if kind!="cour" else 1.2,w-.8); y0=.95; y1=2.35; x0,x1=-ww/2,ww/2
            opening(m,w,h,x0,x1,y0,y1,.16,mat,P_MUR); glass(m,x0,x1,y0,y1,-.14,w,h,ROOM_LOG); frame(m,x0,x1,y0,y1,-.11,.06,P_CHASSIS,2)
            m.box(x0-.02,x1+.02,y1-.18,y1,-.1,-.03,"peinture",P_CHASSIS,"fb",.8)   # coffre de volet roulant
            if var%4==1: m.box(x0,x1,y0+.55,y1-.18,-.1,-.06,"rideau",P_CHASSIS,"fb",.75)
            m.box(x0-.05,x1+.05,y0-.06,y0,0,.06,"beton_banche",P_TRIM,"flrtb"); m.rect(-hw,hw,h-.05,h+.03,.006,mat,P_TRIM,.8)
    elif style=="moderne":
        ww=min(2.5,w-.7); y0=.06 if kind!="cour" else .9; y1=2.42; x0,x1=-ww/2+(.25 if var%2 else -.25)*(kind!="cour"),0; x1=x0+ww
        x0=max(x0,-hw+.1); x1=min(x1,hw-.1); acc="bois" if var%3==0 else "enduit"
        opening(m,w,h,x0,x1,y0,y1,.2,"enduit" if kind!="accent" else "bois",P_MUR if kind!="accent" else P_NEUTRE); glass(m,x0,x1,y0,y1,-.17,w,h,ROOM_LOG); frame(m,x0,x1,y0,y1,-.13,.055,P_FER,2 if ww<2 else 3)
        if x0+hw>.55: m.box(-hw+.06,x0-.04,y0,y1,0,.035,"bois",P_BOIS,"flrt")
        m.rect(-hw,hw,h-.03,h,.004,"peinture",P_TRIM,.7)
        if kind=="balcon": m.box(-hw+.02,hw-.02,-.2,0,0,1.5,"enduit",P_TRIM,"flrtb",.95); railing(A,-hw+.04,hw-.04,0,1.46,"verre",1.05,1.46)
    elif style=="artdeco":
        y0=.95 if kind!="porte_fen" else .05; y1=min(h-.5,2.4); ww=w-.5 if kind!="cour" else 1.2; x0,x1=-ww/2,ww/2
        opening(m,w,h,x0,x1,y0,y1,.2,"enduit",P_MUR); glass(m,x0,x1,y0,y1,-.17,w,h,ROOM_LOG); frame(m,x0,x1,y0,y1,-.13,.05,P_CHASSIS,3,1,tr=[y1-.45])
        if kind!="cour":
            m.prof(-hw,hw,[(y1+.12,0),(y1+.12,.34),(y1+.2,.36),(y1+.24,.34),(y1+.26,0)],"enduit",P_TRIM,ends=False); m.prof(-hw,hw,[(y0-.18,0),(y0-.16,.05),(y0-.04,.05),(y0-.02,0)],"enduit",P_VOLET,ends=False)
            if kind=="porte_fen": m.box(-hw,hw,-.16,0,0,1.1,"enduit",P_TRIM,"ftb",.95); m.box(-hw,hw,0,.42,1.02,1.1,"enduit",P_MUR,"ft"); railing(A,-hw,hw,.42,1.06,"horizontal",.62)
    elif style=="bande":
        y0,y1=.95,h-.45; m.rect(-hw,hw,0,y0,0,"beton_joint",P_MUR,[1,1,.95,.95]); m.rect(-hw,hw,y1,h,0,"beton_joint",P_MUR); glass(m,-hw,hw,y0,y1,-.14,w,h,ROOM_BUR)
        m.q([(-hw,y0,0),(hw,y0,0),(hw,y0,-.14),(-hw,y0,-.14)],(0,1,0),"peinture",P_FER,.8); m.q([(-hw,y1,-.14),(hw,y1,-.14),(hw,y1,0),(-hw,y1,0)],(0,-1,0),"peinture",P_FER,.5)
        for i in range(2): x=-hw+w*i/2; m.box(x-.035,x+.035,y0,y1,-.14,-.03,"peinture",P_FER,"flr")
        m.prof(-hw,hw,[(y0-.1,0),(y0-.08,.07),(y0-.02,.07),(y0,0)],"peinture",P_FER,ends=False)
        if var%2: m.box(-hw,hw,y1+.02,y1+.08,0,.55,"peinture",P_TRIM,"ftb")
    elif style=="grille":
        d=.5; x0,x1,y0,y1=-hw+.28,hw-.28,.35,h-.25; opening(m,w,h,x0,x1,y0,y1,d,"granit" if var%2 else "beton_joint",P_MUR); glass(m,x0,x1,y0,y1,-d+.02,w,h,ROOM_BUR); frame(m,x0,x1,y0,y1,-d+.06,.05,P_FER,2,0,tr=[y0+.75])
    elif style=="rideau":
        glass(m,-hw,hw,0,h,-.03,w,h,ROOM_BUR); m.rect(-hw,hw,h-.62,h,-.02,"peinture",P_VOLET,.9)
        m.box(-.03,.03,0,h,-.03,.09,"peinture",P_FER,"flr"); m.box(-hw,-hw+.03,0,h,-.03,.09,"peinture",P_FER,"fr"); m.box(hw-.03,hw,0,h,-.03,.09,"peinture",P_FER,"fl"); m.box(-hw,hw,h-.66,h-.61,-.03,.05,"peinture",P_FER,"ftb")
    elif style=="lames":
        glass(m,-hw,hw,0,h,-.22,w,h,ROOM_BUR); m.box(-hw,hw,h-.4,h,-.22,0,"peinture",P_TRIM,"ftb"); m.box(-hw,-hw+.14,0,h-.4,-.22,.28,"peinture",P_TRIM,"fr"); m.box(hw-.14,hw,0,h-.4,-.22,.28,"peinture",P_TRIM,"fl"); m.box(-.03,.03,0,h-.4,-.22,-.16,"peinture",P_FER,"flr")
    elif style=="industriel":
        mat="tole" if var%3 else "brique_brune"; pal=P_MUR if var%3 else P_NEUTRE
        if kind=="etage" and w>2.2: x0,x1,y0,y1=-hw+.4,hw-.4,h-1.9,h-.7; opening(m,w,h,x0,x1,y0,y1,.12,mat,pal); glass(m,x0,x1,y0,y1,-.1,w,h,ROOM_IND); frame(m,x0,x1,y0,y1,-.07,.05,P_FER,4,1)
        else: m.rect(-hw,hw,0,h,0,mat,pal)
        m.box(-hw,-hw+.12,0,h,0,.08,"peinture",P_FER,"fr")
    return m.done(),A.done()
# ---------------------------------------------------------------- rez-de-chaussée
def shop(w,h,var,style):
    """Devanture commerciale : piédroits, soubassement, vitrines, porte en retrait, bandeau d'enseigne, store."""
    m,A=Mo(),Mo(); hw=w/2; pil=.32; top=min(h-.55,3.35); sill=[.45,.12,.6,.3][var%4]; d=.42; gt=top-.68
    wall="pierre" if style in("haussmann",) else ("enduit" if style in("provencal","artdeco","moderne") else ("brique_rouge" if style=="brique" else "granit")); wp=P_MUR if style not in("brique",) else P_NEUTRE
    m.rect(-hw,-hw+pil,0,h,0,wall,wp,[.7,.7,1,1]); m.rect(hw-pil,hw,0,h,0,wall,wp,[.7,.7,1,1]); m.rect(-hw+pil,hw-pil,top,h,0,wall,wp)
    x0,x1=-hw+pil,hw-pil; fr="peinture" if var%3 else "bois"; fp=P_DEVANT if var%3 else P_BOIS
    # habillage de devanture
    m.box(x0-.06,x0+.14,0,gt,0,.07,fr,fp,"flr",.9); m.box(x1-.14,x1+.06,0,gt,0,.07,fr,fp,"flr",.9)
    m.prof(x0-.06,x1+.06,[(gt,.0),(gt,.12),(gt+.58,.12),(gt+.62,.2),(gt+.68,.2),(gt+.70,0)],fr,fp)
    a,b=x0+.14,x1-.14; dw=min(1.05,(b-a)*.34); side=1 if var%2 else -1
    if b-a<2.0: door=(a,b)
    elif (b-a)>4.6 and var%5<2: door=(-dw/2,dw/2)
    else: door=(a,a+dw) if side<0 else (b-dw,b)
    if var%11==7:   # rideau métallique baissé
        m.rect(a,b,0,gt,-.12,"rideau",P_FER,[.5,.5,.8,.8]); m.q([(a,gt,-.12),(b,gt,-.12),(b,gt,0),(a,gt,0)],(0,-1,0),"rideau",P_FER,.4); return m.done(),None
    for u,v in((a,door[0]),(door[1],b)):
        if v-u<.2: continue
        m.box(u,v,0,sill,-.1,.02,"granit" if var%4==0 else fr,P_SOCLE if var%4==0 else fp,"ft",[.6,.6,.9,.9]); glass(m,u,v,sill,gt,-.08,w,h,ROOM_COM); n=max(1,round((v-u)/1.5)); frame(m,u,v,sill,gt,-.04,.055,fp,n,0,tr=[gt-.5] if var%2 else None,mat=fr)
    u,v=door; r=.7   # porte en retrait
    m.q([(u,0,0),(u,0,-r),(u,gt,-r),(u,gt,0)],(1,0,0),fr,fp,[.6,.35,.35,.6]); m.q([(v,0,-r),(v,0,0),(v,gt,0),(v,gt,-r)],(-1,0,0),fr,fp,[.35,.6,.6,.35]); m.q([(u,.01,0),(v,.01,0),(v,.01,-r),(u,.01,-r)],(0,1,0),"dalles",P_SOCLE,[.7,.7,.4,.4]); m.q([(u,gt,-r),(v,gt,-r),(v,gt,0),(u,gt,0)],(0,-1,0),fr,fp,.35)
    glass(m,u,v,0,gt,-r,w,h,ROOM_COM,.7); frame(m,u,v,0,gt,-r+.04,.09,fp,1,0,tr=[2.15],mat=fr); m.box(v-.2,v-.16,.95,1.35,-r+.04,-r+.1,"peinture",P_FER,"flr",.8)
    if var%5 in(1,3) and h>3.4:   # store banne : toile en pente, lambrequin
        row="store_raye" if var%2 else "store_uni"; v0,v1=row_uv(row); y,z=gt+.02,.14; o=1.25; dy=.55; L=row_len(row)
        A.q([(x0,y-dy,z+o),(x1,y-dy,z+o),(x1,y,z),(x0,y,z)],(0,o,dy),row_layer(row),P_DEVANT,1,uv=[(x0/L,v0+(v1-v0)*.72),(x1/L,v0+(v1-v0)*.72),(x1/L,v0),(x0/L,v0)])
        A.q([(x0,y-dy-.24,z+o),(x1,y-dy-.24,z+o),(x1,y-dy,z+o),(x0,y-dy,z+o)],(0,0,1),row_layer(row),P_DEVANT,1,uv=[(x0/L,v1),(x1/L,v1),(x1/L,v0+(v1-v0)*.72),(x0/L,v0+(v1-v0)*.72)])
    return m.done(),A.done()
def entree(w,h,var,style):
    """Porte d'immeuble : portail bois mouluré, imposte vitrée, encadrement, marche."""
    m=Mo(); hw=w/2; mat={"haussmann":"pierre","provencal":"enduit","brique":"brique_rouge","annees70":"beton_banche","moderne":"enduit","artdeco":"enduit"}.get(style,"granit"); pal=P_NEUTRE if style=="brique" else P_MUR
    ww=min(1.7 if style in("haussmann","brique") else 1.15,w-.5); y1=min(h-.5,3.1 if ww>1.4 else 2.55); x0,x1=-ww/2,ww/2; opening(m,w,h,x0,x1,0,y1,.35,mat,pal)
    ty=y1-.6; m.rect(x0,x1,0,ty,-.33,"bois" if var%3 else "peinture",P_BOIS if var%3 else P_VOLET,[.45,.45,.75,.75]); glass(m,x0,x1,ty,y1,-.33,w,h,ROOM_LOG,.6); frame(m,x0,x1,ty,y1,-.3,.06,P_BOIS if var%3 else P_VOLET,2)
    for i in(0,1):
        a=x0+.08+i*ww/2; b=a+ww/2-.16
        for c,e in((.2,.75),(.85,ty-.15)): m.box(a,b,c,e,-.33,-.3,"bois" if var%3 else "peinture",P_BOIS if var%3 else P_VOLET,"flrtb",.8)
    m.box(-.05,-.02,1.0,1.2,-.33,-.24,"peinture",P_FER,"flr")
    for a,b in((x0-.2,x0),(x1,x1+.2)): m.box(a,b,0,y1,0,.07,"pierre",P_TRIM,"flr",[.7,.7,1,1])
    m.prof(x0-.24,x1+.24,[(y1,.07),(y1+.22,.07),(y1+.22,.16),(y1+.32,.26),(y1+.36,.26),(y1+.4,0)],"pierre",P_TRIM); m.box(x0-.2,x1+.2,-.02,.13,0,.35,"granit",P_SOCLE,"flrt",.8)
    m.box(x1+.32,x1+.44,1.35,1.65,0,.03,"peinture",P_FER,"flrt")
    return m.done(),None
def rdc_mur(w,h,var,style):
    """Rez-de-chaussée sans commerce : fenêtre haute grillagée ou soupirail."""
    m,A=Mo(),Mo(); mat={"haussmann":"pierre_taille","provencal":"enduit_vieux","brique":"brique_brune","annees70":"beton_banche","moderne":"granit","artdeco":"enduit"}.get(style,"granit"); pal=P_NEUTRE if style=="brique" else (P_SOCLE if style in("moderne","bande","grille","rideau","lames") else P_MUR)
    if w>1.7 and var%4!=3:
        ww=min(1.05,w-.6); x0,x1=-ww/2,ww/2; y0,y1=1.15,min(h-.5,2.6); opening(m,w,h,x0,x1,y0,y1,.25,mat,pal); glass(m,x0,x1,y0,y1,-.22,w,h,ROOM_LOG); frame(m,x0,x1,y0,y1,-.18,.06,P_CHASSIS,2); railing(A,x0,x1,y0,-.04,"barreaux",y1-y0)
        m.prof(x0-.1,x1+.1,[(y0-.1,0),(y0-.1,.08),(y0,.1),(y0,0)],"pierre",P_TRIM)
    else: m.rect(-w/2,w/2,0,h,0,mat,pal,[.75,.75,1,1])
    m.box(-w/2,w/2,0,.55,0,.05,"granit" if style!="provencal" else "moellon",P_SOCLE if style!="provencal" else P_NEUTRE,"ft",[.6,.6,.95,.95])
    return m.done(),A.done()
def garage(w,h,var,style):
    m=Mo(); ww=min(3.2,w-.5); y1=min(h-.4,2.6 if ww<3.4 else 3.6); mat={"haussmann":"pierre","provencal":"enduit","brique":"brique_brune","annees70":"beton_banche","industriel":"tole"}.get(style,"beton_joint"); opening(m,w,h,-ww/2,ww/2,0,y1,.25,mat,P_NEUTRE if style=="brique" else P_MUR); m.rect(-ww/2,ww/2,0,y1,-.23,"rideau",P_VOLET if var%2 else P_FER,[.5,.5,.8,.8]); return m.done(),None
def quai(w,h,var,style):
    """Porte de quai industrielle avec butoirs et auvent."""
    m=Mo(); ww=min(4.2,w-.8); y1=min(h-.5,4.6); mat="tole" if var%3 else "brique_brune"; opening(m,w,h,-ww/2,ww/2,0,y1,.2,mat,P_MUR if var%3 else P_NEUTRE); m.rect(-ww/2,ww/2,0,y1,-.18,"rideau",P_VOLET,[.5,.5,.85,.85])
    for x in(-ww/2-.2,ww/2): m.box(x,x+.2,0,1.0,0,.25,"peinture",P_DEVANT,"flrt",.8)
    m.box(-ww/2-.3,ww/2+.3,y1+.25,y1+.33,0,1.3,"tole",P_FER,"flrtb"); m.box(-w/2,-w/2+.12,0,h,0,.08,"peinture",P_FER,"fr"); return m.done(),None
# ---------------------------------------------------------------- mise en place vectorisée
class Bat:
    """Accumule les travées d'un bâtiment puis les transforme en tableaux Mesh."""
    def __init__(s,pal,seed): s.pal=np.asarray(pal,float); s.seed=seed; s.o=[]; s.a=[]
    def put(s,mod,O,d,uo=0.,vo=0.,cell=(0,0),alpha=False):
        """mod placé en chaque origine O (n,3), direction d (n,2) ; cell = indices de travée et d'étage."""
        if mod is None: return
        O=np.atleast_2d(np.asarray(O,float)); d=np.broadcast_to(np.atleast_2d(np.asarray(d,float)),(len(O),2)); n=np.c_[-d[:,1],d[:,0]]; M=len(O); p=mod["p"]; K=len(p)
        w=np.empty((M,K,3)); w[...,0]=O[:,0,None]+p[:,0]*d[:,0,None]+p[:,2]*n[:,0,None]; w[...,2]=O[:,2,None]+p[:,0]*d[:,1,None]+p[:,2]*n[:,1,None]; w[...,1]=O[:,1,None]+p[:,1]
        q=mod["n"]; nn=np.empty((M,K,3)); nn[...,0]=q[:,0]*d[:,0,None]+q[:,2]*n[:,0,None]; nn[...,2]=q[:,0]*d[:,1,None]+q[:,2]*n[:,1,None]; nn[...,1]=q[:,1]
        uv=np.broadcast_to(mod["uv"],(M,K,2)).copy(); g=mod["mode"]==GLASS; uo=np.broadcast_to(np.asarray(uo,float),(M,)); vo=np.broadcast_to(np.asarray(vo,float),(M,)); c0=np.broadcast_to(np.asarray(cell[0],float),(M,)); c1=np.broadcast_to(np.asarray(cell[1],float),(M,))
        if alpha: pass
        else:
            fl=np.abs(mod["n"][:,1])>.8; side=np.abs(mod["n"][:,0])>.8
            uv[...,0]+=np.where(g,c0[:,None],np.where(side,0,uo[:,None])); uv[...,1]+=np.where(g,c1[:,None],np.where(fl,0,-vo[:,None])); uv/=np.where(g,1.,mod["met"])[:,None]
        col=np.c_[s.pal[mod["pal"]],mod["ao"]]; cus=np.c_[mod["lay"],mod["mode"],np.where(g,s.seed,0),mod["par"]]
        (s.a if alpha else s.o).append((w.reshape(-1,3),nn.reshape(-1,3),uv.reshape(-1,2),np.tile(col,(M,1)),np.tile(cus,(M,1))))
    def quad(s,pts,n,mat,pal,ao=1.,mode=OPA,uv=None,par=0,alpha=False,lay=None,col=None):
        p=np.asarray(pts,float); n=np.asarray(n,float); n=n/np.linalg.norm(n); m=METRES[mat] if mat else 1.
        if uv is None:
            if abs(n[1])>.75: uv=p[:,[0,2]]/m
            else: t=np.array([n[2],0,-n[0]]); t/=np.linalg.norm(t)+1e-9; uv=np.c_[p@t,-p[:,1]]/m
        c=np.c_[np.tile(s.pal[pal] if col is None else col,(len(p),1)),np.broadcast_to(np.asarray(ao,float),(len(p),))]
        (s.a if alpha else s.o).append((p,np.tile(n,(len(p),1)),np.asarray(uv,float),c,np.tile([LAYER[mat] if mat else lay,mode,s.seed if mode in(TILE,GLASS,3,4) else 0,par],(len(p),1))))
    def poly(s,V,T,y,mat,pal,ao=1.,nrm=(0,1,0)):
        s.extra.append((V,T,y,mat,pal,ao))
    def out(s,M,alpha=False):
        L=s.a if alpha else s.o
        if not L: return
        p=np.concatenate([x[0] for x in L]); n=np.concatenate([x[1] for x in L]); uv=np.concatenate([x[2] for x in L]); c=np.concatenate([x[3] for x in L]); k=np.concatenate([x[4] for x in L]); q=np.arange(len(p)//4)[:,None,None]*4+np.array([[0,1,2],[0,2,3]]); M.add(p,n,uv,q.reshape(-1,3),col=c,cus=k)
