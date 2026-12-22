"""Voitures originales sans marque : carrosserie lissée par surface B-spline, vitrages, phares, passages de roue, roues séparées. Avant vers -Z.
Matière (premier octet CUSTOM0) : 0 peinture, 1 vitre, 2 plastique, 3 jante/chrome, 4 phare, 5 feu arrière, 6 pneu, 7 plaque, 8/9 clignotant gauche/droit, 10 dessous."""
import numpy as np,math,json
from geo import *
PEINT,VITRE,PLAST,CHROME,PHARE,FEU,PNEU,PLAQUE,CLG,CLD,NOIR=range(11)
def bsp(P,u):
    """B-spline cubique uniforme avec extrémités tenues ; u dans [0, n-1]."""
    n=len(P); i=np.clip(np.floor(u).astype(int),0,n-2); t=(u-i)[:,None]; g=lambda k:P[np.clip(k,0,n-1)]+np.where((k<0)[:,None],P[0]-P[1],0)+np.where((k>n-1)[:,None],P[-1]-P[-2],0)
    return ((1-t)**3*g(i-1)+(3*t**3-6*t*t+4)*g(i)+(-3*t**3+3*t*t+3*t+1)*g(i+1)+t**3*g(i+2))/6
# profils : L, l, garde, ceinture, stations (z relatif 0..1, haut capot/coffre/toit, largeur toit relative, 1 si habitacle), roues (z avant, arrière), rayon
T={
 "citadine":dict(ph=0.7,L=3.95,W=1.76,wb=(.80,3.28),r=.31,g=.19,st=[(0,.60,0),(.03,.70,0),(.10,.80,0),(.19,.90,0),(.255,.95,0),(.41,1.40,1),(.55,1.47,1),(.72,1.46,1),(.86,1.36,1),(.965,.96,0),(.99,.80,0),(1,.62,0)]),
 "berline":dict(ph=0.65,L=4.65,W=1.83,wb=(.88,3.62),r=.33,g=.17,st=[(0,.56,0),(.025,.66,0),(.09,.76,0),(.20,.86,0),(.27,.91,0),(.42,1.36,1),(.54,1.43,1),(.66,1.41,1),(.80,1.12,1),(.86,1.0,0),(.965,.97,0),(.99,.84,0),(1,.62,0)]),
 "break":dict(ph=0.665,L=4.62,W=1.82,wb=(.88,3.60),r=.33,g=.17,st=[(0,.56,0),(.025,.67,0),(.09,.78,0),(.19,.88,0),(.26,.93,0),(.40,1.39,1),(.54,1.47,1),(.72,1.47,1),(.88,1.42,1),(.975,1.0,0),(.992,.84,0),(1,.62,0)]),
 "suv":dict(ph=0.83,L=4.48,W=1.88,wb=(.88,3.52),r=.36,g=.24,st=[(0,.70,0),(.025,.84,0),(.08,.97,0),(.17,1.04,0),(.24,1.08,0),(.37,1.56,1),(.52,1.66,1),(.72,1.65,1),(.88,1.56,1),(.975,1.12,0),(.992,.94,0),(1,.70,0)]),
 "utilitaire":dict(ph=0.9,L=5.1,W=1.98,wb=(.92,4.10),r=.34,g=.22,st=[(0,.72,0),(.02,.90,0),(.06,1.05,0),(.11,1.16,0),(.15,1.24,0),(.255,1.86,1),(.36,2.06,1),(.60,2.10,1),(.90,2.08,1),(.975,2.02,1),(.992,1.5,0),(1,.8,0)]),
}
def caisse(nom,c,du,dv):
    M=Mesh(); L,W,g=c["L"],c["W"],c["g"]; st=c["st"]; hw=W/2; S=[]; belt=max(h for u,h,k in st if not k)*.985 if nom!="utilitaire" else 1.16
    for u,h,k in st:
        z=(u-.5)*L; e=1-.17*(max(0,.13-u)/.13)**2-.13*(max(0,u-.90)/.10)**2 if True else 1; w=hw*e*1.04; b=min(h,belt)
        if u in(0,1): S.append([(w*x,y,z) for x,y in((.55,g+.08),(.72,g+.1),(.80,g+.2),(.80,h*.72),(.78,h*.94),(.70,h),(.40,h),(0,h))]); continue
        rw=.80 if nom!="utilitaire" else .93
        if k: S.append([(w*x,y,z) for x,y in((.90,g),(.985,g+.05),(1.02,g+.32),(.985,b),(rw*1.0+.03,h-.09),(rw*.90,h+.012),(rw*.45,h+.05),(0,h+.055))])
        else: S.append([(w*x,y,z) for x,y in((.90,g),(.985,g+.05),(1.02,g+.32),(.985,b-.09),(.93,h-.015),(.80,h+.02),(.42,h+.045),(0,h+.05))])
    S=np.array(S); nS,nP=S.shape[:2]; U=np.linspace(0,nS-1,du); 
    # colonnes supplémentaires pour des arêtes nettes de vitrage
    v_=np.linspace(0,nP-1,dv); A=np.stack([bsp(S[:,j],U) for j in range(nP)],1); G=np.stack([bsp(A[i],v_) for i in range(du)])
    # passages de roue
    zc=[w-L/2 for w in c["wb"]]; ra=c["r"]+.055; low=np.ones((du,dv),bool); arch=np.zeros((du,dv),bool)
    for z0 in zc:
        dz=G[...,2]-z0; dy=G[...,1]-c["r"]; d=np.hypot(dz,dy); m=(d<ra)&(G[...,1]<c["r"]+ra); m&=(v_<4)[None]; k=np.sqrt(np.maximum(ra*ra-dz*dz,0))+c["r"]; G[...,1]=np.where(m,k,G[...,1]); arch|=m
    k=[h for h in range(nS) if st[h][2]]; ka,kb=k[0],k[-1]; Uc=(U[:-1]+U[1:])/2; Vc=(v_[:-1]+v_[1:])/2; mat=np.zeros((du-1,dv-1),int)
    hc=(G[:-1,:-1,1]+G[1:,1:,1]+G[1:,:-1,1]+G[:-1,1:,1])/4; xc=(G[:-1,:-1,0]+G[1:,1:,0])/2; zcn=(G[:-1,:-1,2]+G[1:,1:,2])/2
    # vitres latérales, pare-brise, lunette
    van=nom=="utilitaire"; sideend=kb+.35 if not van else ka+1.35
    lat=(Vc[None]>3.18)&(Vc[None]<4.05)&(Uc[:,None]>ka-.35)&(Uc[:,None]<sideend); pil=np.zeros(du-1,bool)
    for p in((ka+kb)/2+.02,)+((kb-.35,) if nom in("break","suv","berline") else ()): pil|=np.abs(Uc-p)<.075 if not van else False
    mat[lat&~pil[:,None]]=VITRE; mat[lat&pil[:,None]]=PLAST
    pb=(Vc[None]>4.55)&(Uc[:,None]>ka-.86)&(Uc[:,None]<ka-.10); mat[pb]=VITRE
    if not van: mat[(Vc[None]>4.75)&(Uc[:,None]>kb+.12)&(Uc[:,None]<kb+.78)]=VITRE
    mat[(hc<c["g"]+.13)&(Vc[None]<3)]=PLAST
    # face avant et arrière : le bout est fermé par une calotte
    def bout(end):
        i=0 if end==0 else du-1; sg=-1 if end==0 else 1; ring=G[i]; m=11 if dv>15 else 4; X=np.linspace(1,0,m); pts=np.stack([np.c_[ring[:,0]*x,ring[:,1],ring[:,2]+sg*.05*(1-x*x)] for x in X],1); return pts
    parts=[(G,mat)]
    for end in(0,1):
        B=bout(end); h=B[:,:,1]; hm=(h[:-1,:-1]+h[1:,1:])/2; xm=np.abs(B[:-1,:-1,0]+B[1:,1:,0])/2; top=B[...,1].max(); m=np.zeros(hm.shape,int); m[hm<g+.16]=PLAST; rel=(hm-g)/(top-g)
        if end==0: m[(rel>.30)&(rel<.55)&(xm<hw*.52)]=PLAST; m[(rel>.66)&(rel<.88)&(xm<hw*.40)]=PLAST; m[(rel>.36)&(rel<.5)&(xm<.24)]=PLAQUE
        else: m[(rel>.60)&(rel<.8)&(xm<.26)]=PLAQUE
        parts.append((B,m))
    # retour des phares et feux sur l'aile
    z=zcn; fr=(z<-L/2+.30)&(hc>g+.62*(st[1][1]-g))&(hc<st[1][1]*1.0)&(Vc[None]<4.3)&(Vc[None]>1.6); ar=(z>L/2-.22)&(hc>g+.60*(st[-2][1]-g))&(hc<st[-2][1]*1.12)&(Vc[None]<4.3)&(Vc[None]>1.6); 
    dent={}
    for P,m in parts:
        du_,dv_=P.shape[:2]; tu=np.gradient(P,axis=0); tv=np.gradient(P,axis=1); N=np.cross(tv,tu); l=np.linalg.norm(N,axis=-1,keepdims=True); N=N/np.maximum(l,1e-9)
        for i in range(du_-1):
            for j in range(dv_-1):
                q=np.array([P[i,j],P[i,j+1],P[i+1,j+1],P[i+1,j]]); 
                if np.linalg.norm(np.cross(q[2]-q[0],q[3]-q[1]))<1e-6: continue
                n=np.array([N[i,j],N[i,j+1],N[i+1,j+1],N[i+1,j]]); f=np.cross(q[1]-q[0],q[3]-q[0])+np.cross(q[3]-q[2],q[1]-q[2]); c_=q.mean(0)-np.array([0,.55,0]); f=f if f@(c_*[1,1,.6])>0 else -f; f/=np.linalg.norm(f)+1e-9; n=np.where((n@f)[:,None]<0,-n,n); k=int(m[i,j]); ao=np.clip(.45+(q[:,1]-g)*1.1,.35,1)
                if k==VITRE: q=q-n*.012
                for s in(1,-1):
                    qq,nn=q*[s,1,1],n*[s,1,1]; M.add(qq,nn,qq[:,[2,1]],[[0,1,2],[0,2,3]],col=np.c_[np.full((4,3),.735),ao],cus=(k,round(L*50),round(c["ph"]*150),round(W*100)))
    # bas de caisse, dessous sombre, puits de roue
    def bx(x0,x1,y0,y1,z0,z1,k,ao=1.):
        for ax,sg in((0,-1),(0,1),(1,-1),(1,1),(2,-1),(2,1)):
            lo,hi=np.array([x0,y0,z0]),np.array([x1,y1,z1]); o=[a for a in range(3) if a!=ax]; q=np.array([lo]*4,float); q[:,ax]=hi[ax] if sg>0 else lo[ax]; q[1,o[0]]=hi[o[0]]; q[2,o[0]]=hi[o[0]]; q[2,o[1]]=hi[o[1]]; q[3,o[1]]=hi[o[1]]; n=[0,0,0]; n[ax]=sg; M.add(q,n,q[:,[2,1]],[[0,1,2],[0,2,3]],col=(.735,.735,.735,ao),cus=(k,0,0,0))
    bx(-hw*.80,hw*.80,g+.02,.62,-L/2+.25,L/2-.25,NOIR,.3)
    def coque(x,y,z,a,b,d,k):   # rétroviseur ovoïde
        th=np.linspace(0,2*np.pi,9); ph=np.linspace(-1.4,1.4,5); g_=np.array([[(x+a*math.cos(t)*math.cos(q)**.6,y+b*math.sin(t)*math.cos(q)**.6,z+d*math.sin(q)) for t in th] for q in ph]); n_=(g_-[x,y,z])/[a,b,d]**1 if False else (g_-np.array([x,y,z]))/np.array([a*a,b*b,d*d]); n_/=np.linalg.norm(n_,axis=-1,keepdims=True)+1e-9
        for i in range(4):
            for j in range(8): M.add([g_[i,j],g_[i,j+1],g_[i+1,j+1],g_[i+1,j]],[n_[i,j],n_[i,j+1],n_[i+1,j+1],n_[i+1,j]],[(0,0)]*4,[[0,1,2],[0,2,3]],col=(.735,.735,.735,1.),cus=(k,0,0,0))
    if dv>15:
        for s in(-1,1):
            zr=(st[ka-1][0]-.5)*L+.24*L/4.; yb=belt+.02; bx(*(sorted((s*hw*.95,s*(hw+.03)))),yb+.03,yb+.06,zr+.02,zr+.07,PLAST); coque(s*(hw+.10),yb+.075,zr+.03,.085,.062,.055,PEINT)
            for zd in((.5,.70) if nom!="utilitaire" else (.33,)): zz=(zd-.5)*L; bx(*(sorted((s*hw*1.0,s*(hw*1.0+.022)))),belt-.13,belt-.10,zz,zz+.17,CHROME)
    return M
def roue(n=18):
    M=Mesh(); a=np.linspace(0,2*np.pi,n+1); P=[(1.,-.30),(1.,.30),(.94,.36),(.72,.36),(.68,.30)]
    for (r0,x0),(r1,x1),k in zip(P[:-1],P[1:],(PNEU,PNEU,PNEU,CHROME)):
        for i in range(n):
            q=np.array([(x,math.cos(t)*r,math.sin(t)*r) for r,x,t in((r0,x0,a[i]),(r0,x0,a[i+1]),(r1,x1,a[i+1]),(r1,x1,a[i]))]); m=(a[i]+a[i+1])/2; d=np.array([r0-r1+1e-4,0]); nr,nx=(x1-x0),(r0-r1); l=math.hypot(nr,nx); M.add(q,(nx/l,math.cos(m)*nr/l,math.sin(m)*nr/l),q[:,[1,2]],[[0,1,2],[0,2,3]],col=(.735,.735,.735,.9),cus=(k,0,0,0))
    for i in range(5):   # branches de jante
        t=i*2*np.pi/5
        for w0,w1,x0,x1,k in((.13,.20,.31,.27,CHROME),): 
            p=lambda r,w,x:(x,math.cos(t)*r-math.sin(t)*w,math.sin(t)*r+math.cos(t)*w); M.add([p(.10,-w0,x0),p(.10,w0,x0),p(.70,w1,x1),p(.70,-w1,x1)],(1,0,0),[(0,0)]*4,[[0,1,2],[0,2,3]],col=(.735,.735,.735,1),cus=(k,0,0,0))
    c=np.array([(.18,math.cos(t)*.69,math.sin(t)*.69) for t in a[:-1]]); M.add(c,(1,0,0),c[:,1:],[[0,i,i+1] for i in range(1,n-1)],col=(.735,.735,.735,.3),cus=(NOIR,0,0,0)); c=c*[1,.99/.69,.99/.69]; c[:,0]=-.3; M.add(c,(-1,0,0),c[:,1:],[[0,i,i+1] for i in range(1,n-1)],col=(.735,.735,.735,.3),cus=(PNEU,0,0,0))
    return M
def bus(lod):
    """Autobus articulé simplifié : 12 m, angles arrondis, grandes baies."""
    M=Mesh(); L,W,H=11.9,2.5,3.05; hw=W/2; g=.28; r=.22; prof=[(hw*.9,g),(hw,g+.10),(hw,.95),(hw,2.62),(hw-.03,2.80),(hw-r,H),(0,H+.03)]; zs=np.r_[-L/2,np.arange(-L/2+.35,L/2-.3,1.12 if lod else 1.12),L/2-.12,L/2]
    for a in range(len(prof)-1):
        for i in range(len(zs)-1):
            (x0,y0),(x1,y1)=prof[a],prof[a+1]; k=PLAST if a==0 else (VITRE if a==2 and 0<i<len(zs)-2 else PEINT); n=np.array([y1-y0,-(x1-x0),0.]); n/=np.linalg.norm(n); q=np.array([(x0,y0,zs[i]),(x1,y1,zs[i]),(x1,y1,zs[i+1]),(x0,y0,zs[i+1])])
            for s in(1,-1): M.add(q*[s,1,1],n*[s,1,1],q[:,[2,1]],[[0,1,2],[0,2,3]],col=(.735,.735,.735,.9),cus=(k,0,0,0)); (M.add((q+np.array([(.006,0,.04),(.006,0,.04),(.006,0,-zs[i+1]+zs[i]+.10),(.006,0,-zs[i+1]+zs[i]+.10)]))*[s,1,1],n*[s,1,1],q[:,[2,1]],[[0,1,2],[0,2,3]],col=(.735,.735,.735,.9),cus=(PLAST,0,0,0)) if k==VITRE else None)
    for z,sg in((-L/2,-1),(L/2,1)):
        for y0,y1,x0,x1,k in((g,.55,0,hw,PLAST),(.55,1.0,0,hw*.62,PEINT),(.62,.92,hw*.62,hw*.93,PHARE if sg<0 else FEU),(.55,.62,hw*.62,hw,PEINT),(.92,1.0,hw*.62,hw,PEINT),(.55,1.,hw*.93,hw,PEINT),(1.0,1.12,0,hw,PEINT),(1.12,2.5,0,hw*.95,VITRE),(1.12,2.5,hw*.95,hw,PEINT),(2.5,2.86,0,hw*.97,PLAST),(2.86,H,0,hw-r,PEINT)):
            q=np.array([(x0,y0,z),(x1,y0,z),(x1,y1,z),(x0,y1,z)])
            for s in(1,-1): M.add(q*[s,1,1],(0,0,sg),q[:,:2],[[0,1,2],[0,2,3]],col=(.735,.735,.735,.95),cus=(k,0,0,0))
    return M
if __name__=="__main__":
    pk=Pack(TMP+"/voitures"); D={}
    for n,c in T.items():
        a,b,e=caisse(n,c,36,16),caisse(n,c,16,9),caisse(n,c,12,8); pk.add("voitures",n+"_0",a.arrays()); pk.add("voitures",n+"_2",e.arrays()); pk.add("voitures",n+"_1",b.arrays()); D[n]=dict(L=c["L"],W=c["W"],H=max(s[1] for s in c["st"])+.05,wb=[w-c["L"]/2 for w in c["wb"]],r=c["r"],voie=c["W"]/2-.13); print(n,a.tris,b.tris,e.tris)
    a=bus(0); pk.add("voitures","bus_0",a.arrays()); pk.add("voitures","bus_1",a.arrays()); pk.add("voitures","bus_2",a.arrays()); D["bus"]=dict(L=11.9,W=2.5,H=3.05,wb=[-3.3,2.7],r=.48,voie=1.08); r=roue(); pk.add("voitures","roue_0",r.arrays()); r1=roue(8); pk.add("voitures","roue_1",r1.arrays()); pk.close(); json.dump(D,open(TMP+"/voitures_dim.json","w")); print("bus",a.tris,"roue",r.tris,r1.tris)
