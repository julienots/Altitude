"""Mobilier urbain modélisé : chaque objet est centré à l'origine, posé sur y = 0 (repères d'orientation : voir mobilier.py)."""
import sys,types,math,json,numpy as np
from reperes import *
OBJ={}; W=[.95,.95,.93]
class Obj(Rep):
    def __init__(s,**k): super().__init__("","haussmann","centre",0.,pal(**k),1)
def reg(n):
    def f(fn): OBJ[n]=fn; return fn
    return f
B_,PE,FE="beton_banche","peinture","tole"
def pan(o,k,lay,c,w,h,n,bord=True):
    """Panneau (planche, case 256 px) centré en c, face n horizontale."""
    u,v=(k%4)/4+.002,(k//4)/4+.002; t=np.array([n[1],0,-n[0]])*.5; c=np.array(c,float); up=np.array([0,h/2,0]); o.q2([c-t*w-up,c+t*w-up,c+t*w+up,c-t*w+up],(n[0],0,n[1]),None,P_NEUTRE,1,uv=[(u,v+.246),(u+.246,v+.246),(u+.246,v),(u,v)],par=0,alpha=True,lay=lay,col=[.735]*3)
def ampoule(o,x,y,z,r,h): o.ring(x,z,[(r*.6,y),(r,y+h*.3),(r*.9,y+h*.8),(r*.3,y+h)],PE,P_NEUTRE,8,1,[1.,.93,.80])
@reg("lampadaire")
def _(o):
    o.cyl(0,0,0,.5,.13,.11,PE,P_FER,8,1); o.cyl(0,0,.5,8.0,.085,.05,PE,P_FER,8,1); P=[(0,8.),(.35,8.35),(.9,8.5),(1.6,8.52)]
    for a,b in zip(P[:-1],P[1:]): o.beam((a[0],a[1],0),(b[0],b[1],0),.07,.07,PE,P_FER,1)
    o.bx(1.85,0,8.46,.85,.1,.3,0,PE,P_FER,1); o.bx(1.9,0,8.445,.6,.02,.22,0,PE,P_NEUTRE,1,"nsew",1,[1,.95,.85]); o.q2([(1.6,8.445,-.11),(2.2,8.445,-.11),(2.2,8.445,.11),(1.6,8.445,.11)],(0,-1,0),PE,P_NEUTRE,1,col=[1.,.95,.86])
@reg("lampadaire2")
def _(o):
    o.cyl(0,0,0,.35,.17,.13,PE,P_FER,10,1); o.cyl(0,0,.35,7.0,.09,.06,PE,P_FER,10,1); o.ring(0,0,[(.07,6.95),(.42,7.25),(.44,7.33),(.1,7.45)],PE,P_FER,12,1); o.ring(0,0,[(.08,6.75),(.3,7.1),(.36,7.2)],PE,P_NEUTRE,10,1,[1,.9,.75]); o.cyl(.0,0,3.4,3.46,.13,.13,PE,P_FER,8,1)
def lant(o,y,x=0.):
    o.ring(x,0,[(.09,y),(.15,y+.04),(.15,y+.08)],PE,P_FER,6,1); o.ring(x,0,[(.12,y+.08),(.22,y+.48)],PE,P_NEUTRE,6,1,[1.,.86,.62]); o.ring(x,0,[(.25,y+.48),(.25,y+.52),(.12,y+.68),(.05,y+.74),(.03,y+.86)],PE,P_FER,6,1)
    for i in range(6): a=i*math.pi/3; o.beam((x+.125*math.cos(a),y+.08,.125*math.sin(a)),(x+.225*math.cos(a),y+.49,.225*math.sin(a)),.018,.018,PE,P_FER,1)
@reg("lanterne")
def _(o): o.ring(0,0,[(.20,0),(.20,.12),(.14,.2),(.13,.55),(.16,.6),(.09,.72),(.065,1.),(.05,3.3),(.09,3.36),(.05,3.42),(.05,3.5)],PE,P_FER,10,1); lant(o,3.5)
@reg("lanterne2")
def _(o):
    o.ring(0,0,[(.24,0),(.24,.15),(.16,.25),(.14,.7),(.18,.76),(.1,.9),(.06,1.1),(.05,3.4)],PE,P_FER,10,1)
    for s in(-1,1): o.beam((0,3.1,0),(s*.32,3.35,0),.035,.035,PE,P_FER,1); o.beam((s*.32,3.35,0),(s*.5,3.45,0),.035,.035,PE,P_FER,1); lant(o,3.45,s*.5)
    lant(o,3.75)
    o.beam((0,3.4,0),(0,3.75,0),.05,.05,PE,P_FER,1)
@reg("applique")
def _(o): o.bx(.03,0,-.2,.05,.4,.16,0,PE,P_FER,1); o.beam((.05,.1,0),(.55,.22,0),.03,.03,PE,P_FER,1); o.beam((.05,-.12,0),(.4,.18,0),.02,.02,PE,P_FER,1); lant(o,-.55,.55); o.beam((.55,.2,0),(.55,.3,0),.03,.03,PE,P_FER,1)
@reg("banc")
def _(o):
    for i in range(4): o.bx(0,-.02+i*.115,.42,1.7,.035,.095,0,"bois",P_BOIS,1)
    for i in range(3): o.beam((-.85,.56+i*.125,-.10-i*.035),(.85,.56+i*.125,-.10-i*.035),.03,.095,"bois",P_BOIS,1)
    for x in(-.68,.68): o.beam((x,0,.36),(x,.41,.3),.05,.045,PE,P_FER,1); o.beam((x,0,-.12),(x,.42,-.02),.05,.045,PE,P_FER,1); o.beam((x,.40,-.05),(x,.40,.38),.045,.04,PE,P_FER,1); o.beam((x,.42,-.05),(x,.86,-.19),.045,.03,PE,P_FER,1); o.beam((x,.62,-.1),(x,.62,.34),.045,.03,PE,P_FER,1); o.beam((x,.40,.34),(x,.62,.34),.045,.03,PE,P_FER,1)
@reg("corbeille")
def _(o):
    o.cyl(0,0,.12,.82,.2,.23,PE,P_FER,12,1,False); o.ring(0,0,[(.25,.82),(.25,.87),(.19,.87),(.19,.7)],PE,P_FER,12,1); o.cyl(0,0,.1,.13,.2,.2,PE,P_FER,10,1); o.beam((-.26,0,0),(-.26,1.05,0),.05,.05,PE,P_FER,1); o.beam((-.26,1.03,0),(0,1.12,0),.2,.02,PE,P_FER,1); V=[(0.75*.24*math.cos(a),.75*.24*math.sin(a)) for a in np.linspace(0,6.283,10)[:-1]]; o.cap(np.array(V)[::-1],.68,PE,P_FER,.25,1)
@reg("coffret1")
def _(o): o.bx(0,0,0,.95,.12,.42,0,B_,P_SOCLE,1); o.bx(0,0,.12,.9,1.05,.38,0,PE,P_TRIM,1); o.bx(0,0,1.17,.98,.05,.46,0,PE,P_TRIM,1); [o.bx(x,.2,.2,.4,.9,.015,0,PE,P_TRIM,1) for x in(-.215,.215)]; o.bx(.03,.215,.65,.03,.12,.02,0,PE,P_FER,1)
@reg("coffret2")
def _(o): o.bx(0,0,0,.6,.1,.35,0,B_,P_SOCLE,1); o.bx(0,0,.1,.55,1.3,.3,0,PE,P_VOLET,1); o.bx(0,0,1.4,.6,.04,.35,0,PE,P_VOLET,1); [o.bx(0,.155,1.05+i*.06,.4,.02,.01,0,PE,P_FER,1) for i in range(4)]
@reg("horodateur")
def _(o): o.cyl(0,0,0,.08,.14,.14,PE,P_FER,8,1); o.bx(0,0,.05,.22,1.3,.2,0,PE,P_FER,1); o.bx(.115,0,.9,.01,.28,.15,0,PE,P_NEUTRE,1,col=[.75,.82,.7]); o.beam((-.05,1.35,0),(.02,1.75,0),.04,.04,PE,P_FER,1); o.bx(.02,0,1.72,.34,.03,.26,0,PE,P_NEUTRE,1,col=[.08,.10,.16])
@reg("bouche_incendie")
def _(o):
    R=[.66,.09,.06]; o.ring(0,0,[(.16,0),(.16,.05),(.1,.07),(.1,.5),(.14,.52),(.14,.57),(.11,.66),(.05,.72),(.03,.77)],PE,P_NEUTRE,10,1,R); o.beam((-.17,.42,0),(.17,.42,0),.11,.11,PE,P_NEUTRE,1,R); o.beam((0,.42,0),(0,.42,.19),.13,.13,PE,P_NEUTRE,1,R)
def mat(o,h=2.6): o.cyl(0,0,0,h,.03,.03,FE,P_NEUTRE,6,1)
def _pan(k):
    def f(o): mat(o,2.95); pan(o,k,9,(0,2.6,-.05),.62,.62,(0,-1)); o.bx(0,0,2.36,.4,.46,.02,0,PE,P_FER,1)
    return f
for k in(1,5,6): OBJ[f"panneau{k}"]=_pan(k)
@reg("feu")
def _(o):
    N=[.10,.11,.11]; o.cyl(0,0,0,.4,.1,.09,PE,P_FER,8,1); o.cyl(0,0,.4,3.6,.055,.05,PE,P_FER,8,1)
    def tete(x,y,z,s): 
        o.bx(x,z,y,.30*s,.92*s,.18*s,0,PE,P_NEUTRE,1,col=N); o.bx(x,z,y-.03,.40*s,1.0*s,.02,0,PE,P_NEUTRE,1,col=N)
        for i in range(3): o.ring(x,z-.09*s,[(.115*s,0)],PE,P_NEUTRE,6,1) if False else o.bx(x,z-.15*s,y+(.25+i*.29)*s,.24*s,.02,.14*s,0,PE,P_NEUTRE,1,col=N)
    o.beam((0,3.5,0),(1.9,3.95,0),.07,.07,PE,P_FER,1); tete(0,2.45,-.16,1.); tete(1.9,3.5,-.1,1.); o.bx(0,.1,2.1,.24,.4,.12,0,PE,P_NEUTRE,1,col=N)
@reg("arceaux")
def _(o):
    for z in(-.9,0,.9):
        for a,b in(((-.3,0,z),(-.3,.7,z)),((-.3,.7,z),(-.2,.8,z)),((-.2,.8,z),(.2,.8,z)),((.2,.8,z),(.3,.7,z)),((.3,.7,z),(.3,0,z))): o.beam(a,b,.05,.05,FE,P_NEUTRE,1)
    velo(o,.05,.45,[.12,.32,.42]); velo(o,-.05,-1.25,[.55,.16,.12])
def roue(o,x,y,z,r,e=.03,n=12,col=(.06,.06,.065),full=False):
    a=np.linspace(0,2*np.pi,n+1)
    for i in range(n):
        p=[(x+math.cos(a[i])*r,y+math.sin(a[i])*r),(x+math.cos(a[i+1])*r,y+math.sin(a[i+1])*r)]; q=[(x+math.cos(a[i])*r*.84,y+math.sin(a[i])*r*.84),(x+math.cos(a[i+1])*r*.84,y+math.sin(a[i+1])*r*.84)]; m=(a[i]+a[i+1])/2
        o.q2([(p[0][0],p[0][1],z-e/2),(p[1][0],p[1][1],z-e/2),(p[1][0],p[1][1],z+e/2),(p[0][0],p[0][1],z+e/2)],(math.cos(m),math.sin(m),0),PE,P_NEUTRE,1,col=col)
        for s in(-1,1): o.q2([(p[0][0],p[0][1],z+s*e/2),(p[1][0],p[1][1],z+s*e/2),(q[1][0],q[1][1],z+s*e/2),(q[0][0],q[0][1],z+s*e/2)],(0,0,s),PE,P_NEUTRE,1,col=col); (o.q2([(q[0][0],q[0][1],z+s*e/2),(q[1][0],q[1][1],z+s*e/2),(x,y,z+s*e*.8),(x,y,z+s*e*.8)],(0,0,s),FE,P_NEUTRE,1) if full else None)
def velo(o,x,z,c):
    roue(o,x-.52,.34,z,.34); roue(o,x+.52,.34,z,.34); L=lambda a,b,w=.035,col=c:o.beam((x+a[0],a[1],z),(x+b[0],b[1],z),w,w,PE,P_NEUTRE,1,col); L((-.52,.34),(-.1,.30)); L((-.52,.34),(-.18,.74)); L((-.1,.30),(-.22,.88)); L((-.18,.74),(.36,.80)); L((-.1,.30),(.36,.72)); L((.36,.90),(.52,.34)); o.bx(x-.23,z,.88,.26,.05,.13,0,PE,P_NEUTRE,1,col=[.05,.05,.05]); o.beam((x+.35,.98,z-.26),(x+.35,.98,z+.26),.025,.025,PE,P_NEUTRE,1,[.1,.1,.1]); L((.36,.8),(.35,.98))
@reg("scooter")
def _(o):
    G=[.09,.09,.10]; roue(o,-.62,.24,0,.24,.11,14,full=True); roue(o,.62,.24,0,.24,.11,14,full=True); q=lambda P,w0,w1,p=P_NEUTRE,c=W: [o.beam((a[0],a[1],0),(b[0],b[1],0),w,h,PE,p,1,c) for (a,b,h),w in zip(P,[w0,w1]*9)]
    q([((-.95,.56),(-.55,.60),.20),((-.6,.56),(-.12,.52),.30)],.24,.30); q([((-.3,.40),(.32,.30),.10)],.34,.3,c=G); q([((.30,.32),(.46,.92),.10)],.40,.3); q([((.40,.50),(.66,.50),.12)],.16,.16); q([((-.88,.74),(-.22,.72),.11)],.26,.26,c=G)
    o.beam((.47,.95,-.32),(.47,.95,.32),.035,.035,PE,P_NEUTRE,1,G); o.beam((.47,.7,0),(.48,1.0,0),.2,.12,PE,P_NEUTRE,1,W); o.beam((.42,.86,0),(.63,.26,0),.06,.06,PE,P_NEUTRE,1,G); o.bx(.545,0,.86,.03,.1,.14,0,PE,P_NEUTRE,1,col=[.95,.95,.9]); o.bx(-.98,0,.6,.03,.07,.16,0,PE,P_NEUTRE,1,col=[.7,.05,.04])
    for s in(-1,1): o.beam((.47,.97,s*.24),(.42,1.14,s*.3),.012,.012,PE,P_NEUTRE,1,G); o.bx(.42,s*.31,1.1,.02,.1,.13,0,PE,P_NEUTRE,1,col=G)
    o.beam((-.05,.3,.12),(-.1,0,.26),.025,.025,PE,P_NEUTRE,1,G)
@reg("jardiniere")
def _(o): o.bx(0,0,0,.6,.62,1.6,0,B_,P_TRIM,1); o.bx(0,0,.62,.66,.05,1.66,0,B_,P_TRIM,1); o.bx(0,0,.6,.5,.09,1.5,0,"garrigue",P_NEUTRE,1,"t",.6)
def _mupi(k):
    def f(o): o.bx(0,0,0,.24,.35,.5,0,PE,P_FER,1); o.bx(0,0,.35,.2,2.1,1.34,0,PE,P_FER,1); [pan(o,k,9,(s*.108,1.42,0),1.62,1.9,(s,0)) for s in(-1,1)]
    return f
for k in range(8,16): OBJ[f"mupi{k}"]=_mupi(k)
@reg("abribus")
def _(o):
    V=[.55,.66,.66]
    for x in(-1.7,0,1.7): o.bx(x,-.62,0,.09,2.5,.09,0,PE,P_FER,1)
    for x in(-1.7,1.7): o.bx(x,.45,0,.07,2.5,.07,0,PE,P_FER,1)
    o.bx(0,-.02,2.5,3.9,.1,1.6,0,PE,P_FER,1); o.bx(0,-.02,2.6,3.7,.04,1.45,0,PE,P_TRIM,1)
    v0,v1=row_uv("verre")
    for a,b in((-1.65,-.05),(.05,1.65)): o.q2([(a,.25,-.62),(b,.25,-.62),(b,2.3,-.62),(a,2.3,-.62)],(0,0,1),None,P_NEUTRE,1,uv=[(0,v1),(.4,v1),(.4,v0),(0,v0)],alpha=True,lay=row_layer("verre"))
    for i in range(3): o.bx(-.45,-.42+i*.12,.45,2.0,.03,.1,0,"bois",P_BOIS,1)
    for x in(-1.3,.4): o.bx(x,-.35,0,.06,.45,.2,0,PE,P_FER,1)
    o.bx(1.72,-.1,.25,.12,2.0,1.05,0,PE,P_FER,1); [pan(o,k,9,(1.72+s*.068,1.25,-.1),1.45,1.8,(s,0)) for s,k in((-1,10),(1,13))]; o.bx(-1.1,.62,2.62,1.2,.22,.04,0,PE,P_NEUTRE,1,col=[.10,.22,.42])
def _ter(g):
    def f(o):
        col=[[.45,.12,.10],[.12,.26,.22],[.70,.66,.58]][g]; o.cyl(0,0,.71,.74,.33,.33,"granit" if g==2 else "bois",P_TRIM if g==2 else P_BOIS,12,1); o.cyl(0,0,.03,.71,.03,.03,PE,P_FER,6,1); o.cyl(0,0,0,.03,.22,.2,PE,P_FER,8,1); o.cyl(.08,.05,.74,.84,.03,.035,PE,P_NEUTRE,6,1,col=W); o.cyl(-.1,-.08,.74,.76,.07,.07,PE,P_NEUTRE,8,1,col=W)
        for s in(-1,1):
            x=s*.62; o.bx(x,0,.44,.38,.03,.38,0,PE,P_NEUTRE,1,col=col)
            for a in(-1,1):
                for b in(-1,1): o.beam((x+a*.16,.44,b*.16),(x+a*.19,0,b*.19),.022,.022,PE,P_NEUTRE,1,col)
                o.beam((x+s*.17,.44,a*.17),(x+s*.23,.86,a*.17),.022,.022,PE,P_NEUTRE,1,col)
            for y in(.62,.73,.84): o.beam((x+s*(.17+.06*(y-.44)/.42),y,-.18),(x+s*(.17+.06*(y-.44)/.42),y,.18),.02,.06,PE,P_NEUTRE,1,col)
        if g<2:
            v0,v1=row_uv(["store_raye","store_uni"][g]); o.cyl(0,0,.74,2.45,.02,.02,PE,P_FER,5,1); R0=1.25; L=row_layer(["store_raye","store_uni"][g]); a=np.linspace(0,2*np.pi,9)
            for i in range(8): p=[(math.cos(t)*R0,2.12,math.sin(t)*R0) for t in(a[i],a[i+1])]; m=(a[i]+a[i+1])/2; o.q2([p[0],p[1],(0,2.5,0),(0,2.5,0)],(math.cos(m)*.3,1,math.sin(m)*.3),None,P_NEUTRE,1,uv=[(i*.25,v0+(v1-v0)*.7),(i*.25+.25,v0+(v1-v0)*.7),(i*.25+.12,v0),(i*.25+.12,v0)],alpha=True,lay=L,col=[.75,.2,.15] if g==0 else [.86,.82,.72]); o.q2([(p[0][0],1.98,p[0][2]),(p[1][0],1.98,p[1][2]),p[1],p[0]],(math.cos(m),0,math.sin(m)),None,P_NEUTRE,1,uv=[(i*.25,v1),(i*.25+.25,v1),(i*.25+.25,v0+(v1-v0)*.72),(i*.25,v0+(v1-v0)*.72)],alpha=True,lay=L,col=[.75,.2,.15] if g==0 else [.86,.82,.72])
    return f
for g in range(3): OBJ[f"terrasse{g}"]=_ter(g)
@reg("plaque")
def _(o): 
    a=np.linspace(0,2*np.pi,17)[:-1]; o.cap(np.c_[np.cos(a),np.sin(a)][::-1]*.36,.006,"tole_rouille",P_FER,1,1); o.cap(np.c_[np.cos(a),np.sin(a)][::-1]*.29,.009,"rideau",P_FER,1,1)
@reg("potelet")
def _(o): o.ring(0,0,[(.055,0),(.05,.1),(.04,.12),(.04,.88),(.055,.9),(.055,.96),(.02,1.02)],PE,P_FER,8,1); o.cyl(0,0,.78,.84,.043,.043,PE,P_NEUTRE,8,1,False,W)
@reg("oiseau")
def _(o):
    for s in(-1,1): o.q2([(0,0,-.10),(0,0,.12),(s*.55,.02,.10),(s*.5,.02,-.02)],(0,1,0),PE,P_NEUTRE,1,col=[.80,.80,.80]); o.q2([(0,-.01,-.10),(0,-.01,.12),(s*.55,.01,.10),(s*.5,.01,-.02)],(0,-1,0),PE,P_NEUTRE,1,col=[.9,.9,.9]); o.q2([(s*.4,.022,-.015),(s*.4,.022,.10),(s*.55,.022,.10),(s*.5,.022,-.02)],(0,1,0),PE,P_NEUTRE,1,col=[.12,.12,.13])
    o.beam((0,0,-.24),(0,0,.24),.09,.08,PE,P_NEUTRE,1,[.92,.92,.90]); o.beam((0,.02,-.32),(0,.02,-.22),.05,.05,PE,P_NEUTRE,1,[.92,.92,.90]); o.beam((0,.01,-.38),(0,.01,-.32),.02,.02,PE,P_NEUTRE,1,[.85,.6,.15])
def silhouette():
    """Passant lointain : 9 volumes ; CUSTOM0 = (zone de couleur, balancement, côté, 0) lus par le shader foule."""
    M=Mesh()
    def tr(P,n,zone,bal,cote,sx=1.):
        a=np.linspace(0,2*np.pi,n+1)
        for (r0,x0,y0,z0),(r1,x1,y1,z1) in zip(P[:-1],P[1:]):
            for i in range(n):
                q=np.array([(x0+math.cos(a[i])*r0*sx,y0,z0+math.sin(a[i])*r0),(x0+math.cos(a[i+1])*r0*sx,y0,z0+math.sin(a[i+1])*r0),(x1+math.cos(a[i+1])*r1*sx,y1,z1+math.sin(a[i+1])*r1),(x1+math.cos(a[i])*r1*sx,y1,z1+math.sin(a[i])*r1)]); nn=np.array([(math.cos(a[k]),.1,math.sin(a[k])) for k in(i,i+1,i+1,i)]); M.add(q,nn,q[:,:2],[[0,1,2],[0,2,3]],col=(.735,.735,.735,.9),cus=(zone,bal,cote,0))
    for s in(0,1):
        x=.095*(1 if s else -1); tr([(.075,x,.92,0),(.058,x,.5,.0),(.042,x,.09,0)],5,1,1,s); tr([(.05,x,.10,-.09),(.05,x,.02,-.09),(.001,x,.0,-.05)],4,3,1,s,1.); X=.215*(1 if s else -1); tr([(.052,X*.93,1.42,0),(.042,X*1.08,1.14,0),(.032,X*1.12,.86,-.04)],5,0,2,s); tr([(.036,X*1.12,.86,-.04),(.03,X*1.12,.76,-.05),(.001,X*1.12,.74,-.05)],4,2,2,s)
    tr([(.12,0,.88,0),(.115,0,1.05,0),(.135,0,1.32,0),(.10,0,1.46,0),(.05,0,1.5,0)],8,0,0,0,1.45); tr([(.05,0,1.48,0),(.05,0,1.56,0)],5,2,0,0); tr([(.045,0,1.53,-.02),(.088,0,1.61,-.01),(.092,0,1.69,0)],7,2,0,0,.85); tr([(.098,0,1.66,.015),(.095,0,1.74,.015),(.05,0,1.785,.01),(.001,0,1.79,.01)],7,4,0,0,.88); return M
if __name__=="__main__":
    pk=Pack(TMP+"/objets"); tot=0
    for n,f in OBJ.items():
        o=Obj(fer="26302f" if n not in("abribus","mupi8") else "3a4044",volet="3f5648",trim="b9b8ae"); f(o); D,F,AD,AF=o.finish(); pk.add("objets",n+"_o",D.arrays()); pk.add("objets",n+"_a",AD.arrays()) if AD.count else None; t=D.tris+AD.tris; tot+=t; print(n,t,end="  ")
    m=silhouette(); pk.add("objets","silhouette",m.arrays()); print("silhouette",m.tris); pk.close(); print("\ntotal",tot)
