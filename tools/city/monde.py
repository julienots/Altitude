"""Cartes du monde (1792 m de côté) : toits et ciel visible, lumière des lampadaires, profondeur de la mer, plan de la ville."""
import json,pickle,numpy as np,math
from PIL import Image,ImageDraw,ImageFont,ImageFilter
from scipy.interpolate import LinearNDInterpolator
from scipy.ndimage import gaussian_filter,maximum_filter,zoom
from plan import *
from geo import *
OUT=HERE+"/../../city/tex"; W=1792.; n=2048; px=W/n
I=json.load(open(TMP+"/bat_info.json")); rel=np.load(TMP+"/relief.npz"); P=pickle.load(open(TMP+"/plan.pkl","rb")); LA=pickle.load(open(TMP+"/lampes.pkl","rb")); IT=json.load(open(TMP+"/mobilier.json"))
X=lambda c:[((p[0]+W/2)/px,(p[1]+W/2)/px) for p in c]
g=(np.arange(512)+.5)*W/512-W/2; gx,gz=np.meshgrid(g,g); T=LinearNDInterpolator(rel["q"],rel["h"])(gx,gz); T=zoom(np.nan_to_num(T,nan=6.),4,order=1)
G=Image.fromarray(np.maximum(T,0).astype("f4"),"F"); d=ImageDraw.Draw(G)
H=HeightField(P["E"])
bl=P["blocks"]+P["belts"]
sol=np.array(G).copy()
hs=sorted([(h["y1"],h["c"]) for b in I for h in b["hulls"] if "c" in h],key=lambda a:a[0]); rid=[h for b in I for h in b["hulls"] if "r" in h]
for y,c in hs: d.polygon(X(c),fill=float(y))
for h in rid: d.polygon(X(h["c"]),fill=float(h["y0"]*.0+(h["y1"]+h["yr"])/2))
Z=np.array(G); bat=Z>np.maximum(sol,6)+2
# ciel visible au niveau du sol, à mi-résolution
q=Z[::2,::2]; s0=np.where(bat[::2,::2],np.nan,q); base=np.where(bat[::2,::2],6.2,np.maximum(sol[::2,::2],6)); vis=np.zeros_like(q); k=16; p2=px*2
for i in range(k):
    a=i*2*np.pi/k; mx=np.zeros_like(q)
    for r in(2,4,6.5,10,15,21,29,40,56,80):
        dx,dz=int(round(math.cos(a)*r/p2)),int(round(math.sin(a)*r/p2))
        if (dx,dz)==(0,0): continue
        s=np.roll(q,(-dz,-dx),(0,1)); mx=np.maximum(mx,(s-base-1)/r)
    vis+=1/(1+mx*mx)
vis/=k; m=bat[::2,::2]; w=(~m).astype(float); vis=np.where(m,gaussian_filter(vis*w,4)/np.maximum(gaussian_filter(w,4),1e-3),vis); vis=zoom(gaussian_filter(vis,.7),2,order=1)
can=np.where(bat,Z,0); cm=maximum_filter(can[::4,::4],size=9); cm=zoom(gaussian_filter(cm,5),4,order=1)*.8
# canopée des arbres dans la carte des hauteurs, pour leurs ombres lointaines
TR=Image.fromarray(Z.astype("f4"),"F"); td=ImageDraw.Draw(TR)
for i in IT:
    if i["t"] in("platane","tilleul","jacaranda","pin","olivier"):
        c=X([(i["x"],i["z"])])[0]; r={"platane":4.,"tilleul":3.4,"jacaranda":3.8,"pin":3.2,"olivier":2.6}[i["t"]]*i["s"]/px*.8; hh={"platane":9.,"tilleul":7.5,"jacaranda":7.,"pin":10,"olivier":4.5}[i["t"]]*i["s"]*.8; iy,ix=int(min(max(c[1],0),n-1)),int(min(max(c[0],0),n-1))
        if Z[iy,ix]<i["y"]+hh: td.ellipse([c[0]-r,c[1]-r,c[0]+r,c[1]+r],fill=float(i["y"]+hh))
Zt=np.maximum(np.array(TR),Z)
Image.fromarray(np.dstack([np.clip(Zt/300*255+.5,0,255),np.clip(vis*255+.5,0,255),np.clip(cm/300*255+.5,0,255)]).astype("u1")).save(OUT+"/monde.png",optimize=True)
Zt.astype("<f4").tofile(TMP+"/hauteurs.f32")
# lampadaires : éclairement au sol, à demi-résolution
L=np.zeros((1024,1024,3),"f4"); p2=W/1024
LA=list(LA)+[(q[0],q[2],6.,q[1]-6,q[3:6],q[7]*(.055 if q[1]>20 else .28)) for q in json.load(open(TMP+"/projecteurs.json")) if q[10]]
for x,z,y,h,c,pw in LA:
    RM=26. if h<14 else 62.; R=int(RM/p2); cx,cz=(x+W/2)/p2,(z+W/2)/p2; i0,j0=int(cz)-R,int(cx)-R
    if i0<0 or j0<0 or i0+2*R>1024 or j0+2*R>1024: continue
    zz,xx=np.mgrid[i0:i0+2*R,j0:j0+2*R]; d2=((xx+.5-cx)**2+(zz+.5-cz)**2)*p2*p2; e=pw*(h*h/(h*h+d2))**1.12*np.clip(1-d2/RM**2,0,1); L[i0:i0+2*R,j0:j0+2*R]+=e[...,None]*np.array(c)
Image.fromarray(np.clip(np.sqrt(np.clip(L*.62,0,1))**(1/2.2)*255+.5,0,255).astype("u1")).save(OUT+"/lampes.png",optimize=True)
# fonds marins : 3072 m, 0 = -12 m, 1 = +3 m
g=(np.arange(1024)+.5)*3-1536; gx,gz=np.meshgrid(g,g); D=LinearNDInterpolator(rel["q"],rel["h"])(gx,gz); D=np.nan_to_num(D,nan=-12.)
u=Image.fromarray(np.zeros((1024,1024),"u1")); du=ImageDraw.Draw(u)
for a in polys(P["filled"].union(P["prom"]).union(P["mole"])): du.polygon([((p[0]+1536)/3,(p[1]+1536)/3) for p in a.exterior.coords],fill=255)
D=np.where((np.array(u)>0)&(D<3),D,D); Image.fromarray(np.clip((D+12)/15*255,0,255).astype("u1")).save(OUT+"/fonds.png",optimize=True)
# --- plan lisible, 1024 px
CX,CZ,W=-1280.,-1120.,2240.; S=4096; k=S/W; im=Image.new("RGB",(S,S),(58,98,124)); dr=ImageDraw.Draw(im); Y=lambda c:[((p[0]-CX)*k,(p[1]-CZ)*k) for p in c]
def poly(g,c,hole=None,o=None,w=0):
    for a in polys(g):
        dr.polygon(Y(a.exterior.coords),fill=c)
        if o: dr.line(Y(a.exterior.coords),fill=o,width=w)
        if hole:
            for r in a.interiors: dr.polygon(Y(r.coords),fill=hole)
for r,c in((24,(66,110,136)),(12,(78,124,148))): poly(P["est"].buffer(r).union(P["ouest"].buffer(r)),c)
poly(P["est"].union(P["ouest"]),(104,122,92)); hy=T[::1,::1]; 
poly(P["prom"],(214,200,168)); poly(P["mole"],(150,148,142)); poly(P["corr"],(206,200,186),(172,176,150))
for c in P["courts"]:
    z=c["zone"]; poly(c["poly"],{"parc":(112,146,92),"stade":(132,152,118)}.get(c["kind"],{"docks":(168,164,156),"affaires":(184,184,182)}.get(z,(166,172,142))))
poly(P["road"],(244,240,228),None)
for a in polys(P["road"]):
    for r in a.interiors:
        q=Polygon(r); 
for c in P["blocks"]: poly(P["corr"].intersection(c.buffer(.1)),(206,200,186))
rd=Image.new("L",(S,S),0); rr=ImageDraw.Draw(rd)
for a in polys(P["road"]):
    rr.polygon(Y(a.exterior.coords),fill=255)
    for r in a.interiors: rr.polygon(Y(r.coords),fill=0)
bg=Image.new("L",(S,S),0); bb=ImageDraw.Draw(bg)
for a in polys(P["corr"]):
    bb.polygon(Y(a.exterior.coords),fill=255)
    for r in a.interiors: bb.polygon(Y(r.coords),fill=0)
im.paste((208,202,188),mask=bg); im.paste((247,243,231),mask=rd); dr=ImageDraw.Draw(im)

import sites
poly(P["special"]["parc"]["poly"],(128,160,104)); poly(sites.chemins(),(226,214,184)); poly(sites.ETANG,(72,116,140)); poly(P["special"]["stade"]["poly"],(140,166,118)); poly(P["special"]["helion"]["poly"],(206,204,198)); poly(P["special"]["chantier"]["poly"],(188,166,132))
C={"centre":(203,178,140),"butte":(204,138,104),"residence":(188,170,182),"affaires":(134,156,182),"maritime":(214,200,164),"docks":(142,132,122),"rive":(200,170,140)}
for b in I:
    dr.polygon([(x+7,y+9) for x,y in Y(b["foot"])],fill=(92,88,80))
for b in I: dr.polygon(Y(b["foot"]),fill=C[b["zone"]]); dr.line(Y(b["foot"]+[b["foot"][0]]),fill=tuple(int(v*.72) for v in C[b["zone"]]),width=3)
for i in IT:
    if i["t"] in("platane","tilleul","jacaranda","pin","olivier","palmier"): c=Y([(i["x"],i["z"])])[0]; r=2.6*k*i["s"]; dr.ellipse([c[0]-r,c[1]-r,c[0]+r,c[1]+r],fill=(92,128,78))
im.resize((1024,1024),Image.LANCZOS).quantize(255,dither=0).convert("RGB").save(OUT+"/plan.png",optimize=True); print("ciel moyen",vis[~bat].mean(),"haut",Z.max())
