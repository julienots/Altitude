"""Cuit chaque travée en tuile 256 px : couleur + masque de teinte, normale + rugosité + masque de vitrage. C'est la façade vue de loin et celle des tours."""
import pickle,sys,numpy as np
from PIL import Image
from geo import *
import modules as X
from batiments import lin,make_pal,CFG
import random
Image.MAX_IMAGE_PIXELS=None
OUT=HERE+"/../../city/tex"; S=512; O=128
mc=lin(np.asarray(Image.open(OUT+"/materiaux_c.webp").convert("RGB").resize((4096,9216)),"u1").astype("f4")/255); mn=np.asarray(Image.open(OUT+"/materiaux_n.webp").convert("RGBA").resize((4096,9216)),"u1").astype("f4")/255
pl=np.asarray(Image.open(OUT+"/planches.png").resize((4096,3072)),"u1").astype("f4")/255
TINT={LAYER[k] for k in("pierre","pierre_taille","enduit","enduit_vieux","brique_claire","beton_banche","beton_use","peinture","tole","rideau","beton_joint","granit","conteneur","ardoise")}
def raster(mod,w,h,buf,alpha=False):
    z,col,nrm,mask=buf; px=S/w; py=S/h
    for q in range(mod["nq"]):
        k=slice(q*4,q*4+4); p,n=mod["p"][k],mod["n"][q*4]
        if n[2]<.08: continue
        x=(p[:,0]+w/2)*px; y=(h-p[:,1])*py
        for T in((0,1,2),(0,2,3)):
            xt,yt=x[list(T)],y[list(T)]; x0,x1=max(0,int(np.floor(xt.min()))),min(S,int(np.ceil(xt.max()))+1); y0,y1=max(0,int(np.floor(yt.min()))),min(S,int(np.ceil(yt.max()))+1)
            if x1<=x0 or y1<=y0: continue
            gx,gy=np.meshgrid(np.arange(x0,x1)+.5,np.arange(y0,y1)+.5); den=(yt[1]-yt[2])*(xt[0]-xt[2])+(xt[2]-xt[1])*(yt[0]-yt[2])
            if abs(den)<1e-9: continue
            a=((yt[1]-yt[2])*(gx-xt[2])+(xt[2]-xt[1])*(gy-yt[2]))/den; b=((yt[2]-yt[0])*(gx-xt[2])+(xt[0]-xt[2])*(gy-yt[2]))/den; c=1-a-b; e=-1e-6; m=(a>=e)&(b>=e)&(c>=e)
            if not m.any(): continue
            A=np.stack([a[m],b[m],c[m]],1); I=[q*4+t for t in T]; zz=A@mod["p"][I,2]; r,cc=np.nonzero(m); r+=y0; cc+=x0; ok=zz>z[r,cc]+(-1 if alpha else 1e-5) if not alpha else zz>z[r,cc]-1e-3
            r,cc,A,zz=r[ok],cc[ok],A[ok],zz[ok]
            if len(r)==0: continue
            uv=A@mod["uv"][I]; lay=int(mod["lay"][q*4]); pal=int(mod["pal"][q*4]); mode=int(mod["mode"][q*4]); ao=A@mod["ao"][I]
            if alpha:
                u=(uv[:,0]%1*1024).astype(int)%1024; v=np.clip((uv[:,1]*1024).astype(int),0,1023); t=pl[(lay//4)*1024+v,(lay%4)*1024+u]; al=t[:,3:4]; c0=PAL[pal]*lin(t[:,:3])/.8; s=al[:,0]>.4; r,cc=r[s],cc[s]; col[r,cc]=c0[s]*ao[s,None]; nrm[r,cc]=(.5,.5,.6,0); z[r,cc]=zz[s]; mask[r,cc]=0; continue
            z[r,cc]=zz
            if mode==X.GLASS: col[r,cc]=(.05,.055,.06); nrm[r,cc]=(.5,.5,.08,1); mask[r,cc]=0; continue
            uv=uv/mod["met"][q*4]; u=((uv[:,0]%1)*1024).astype(int)%1024; v=((uv[:,1]%1)*1024).astype(int)%1024; g=mc[(lay//4)*1024+v,(lay%4)*1024+u]; nn=mn[(lay//4)*1024+v,(lay%4)*1024+u]
            t=1. if pal==X.P_MUR else (.5 if pal in(X.P_VOLET,X.P_DEVANT) else 0.); base=g*2*(PAL[pal] if t==0 else 1.)*ao[:,None]
            if t: base=base*.9   # la teinte vient du sommet
            col[r,cc]=base; mask[r,cc]=t; nx=(nn[:,0]-.5)*1.1+n[0]*.5; ny=(nn[:,1]-.5)*1.1+n[1]*.5; nrm[r,cc]=np.c_[np.clip(nx+.5,0,1),np.clip(ny+.5,0,1),nn[:,2],np.zeros(len(r))]
D=pickle.load(open(TMP+"/tuiles.pkl","rb")); T=D["TILES"]; n=len(T); C=8; R=(max(n,1)+C-1)//C
A=np.zeros((R*O,C*O,4),"u1"); B=np.zeros((R*O,C*O,4),"u1")
for key,(l,w,h) in T.items():
    st,kd,var=key; gfn={"shop":X.shop,"mur":X.rdc_mur,"entree":X.entree,"garage":X.garage,"quai":X.quai}.get(st)
    style=kd if gfn else st; z0={"haussmann":"centre","provencal":"butte","brique":"centre","industriel":"docks","annees70":"residence","moderne":"residence","artdeco":"maritime"}.get(style,"affaires"); PAL,_,_=make_pal(z0,style if style in CFG else "haussmann",random.Random(3)); PAL=[lin(np.array(p)) for p in PAL]
    m,a=gfn(w,h,var,kd if kd!="enduit" else "provencal") if gfn else X.bay(st,kd,w,h,var)
    buf=(np.full((S,S),-9.),np.full((S,S,3),.3),np.full((S,S,4),.5),np.zeros((S,S))); raster(m,w,h,buf); z,col,nrm,mask=buf
    z=np.where(z<-8,0,z); occ=np.zeros((S,S)); k=0   # occlusion d'après le relief
    for rad in(6,14,30):
        for q in range(12):
            dx,dy=int(round(np.cos(q*.5236)*rad)),int(round(np.sin(q*.5236)*rad)); occ+=np.clip((np.roll(z,(dy,dx),(0,1))-z)/(rad*w/S*1.2),0,1); k+=1
    col*=(1-.75*occ/k)[...,None]**1.3
    if a is not None: raster(a,w,h,(z,col,nrm,mask),True)
    f=lambda v:v.reshape(O,S//O,O,S//O,-1).mean((1,3))
    c=f(col); c=np.where(c<=.0031308,c*12.92,1.055*np.maximum(c,1e-6)**(1/2.4)-.055); y,x=(l//C)*O,(l%C)*O
    A[y:y+O,x:x+O]=np.clip(np.dstack([c,f(mask)])*255+.5,0,255); B[y:y+O,x:x+O]=np.clip(f(nrm)*255+.5,0,255)
Image.fromarray(A).save(OUT+"/tuiles_c.png",optimize=True); Image.fromarray(B).save(OUT+"/tuiles_n.png",optimize=True)
Image.fromarray(A[...,:3]).save("/tmp/claude-0/s/270480241889/scratchpad/ville/sheets/tuiles.jpg"); json.dump(dict(n=n,colonnes=C,rangees=R),open(TMP+"/tuiles.json","w")); print(n,C,R)
