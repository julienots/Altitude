"""Végétation : planche de rameaux (feuilles CC0 composées), arbres modélisés, silhouettes lointaines."""
import os,glob,math,random,json,numpy as np
from PIL import Image,ImageFilter,ImageDraw
from scipy.ndimage import label,find_objects,uniform_filter
from geo import *
SRC=os.environ.get("VILLE_SRC","/tmp/claude-0/s/270480241889/scratchpad/ville/dl/_"); OUT=HERE+"/../../city/tex"; S=512
def feuilles(nom,rot,sat=.8,lum=.8,teinte=(1,1,1)):
    d=glob.glob(f"{SRC}/{nom}/*/")[0]; c=np.asarray(Image.open(glob.glob(d+"*Color.jpg")[0]).convert("RGB")).astype(float)/255; o=np.asarray(Image.open(glob.glob(d+"*Opacity.jpg")[0]).convert("L"))
    g=c.mean(-1,keepdims=True); c=np.clip((g+(c-g)*sat)*lum*np.array(teinte),0,1); lab,n=label(o>128); L=[]
    for i,s in enumerate(find_objects(lab)):
        if (s[0].stop-s[0].start)*(s[1].stop-s[1].start)<6000: continue
        a=np.where(lab[s]==i+1,o[s],0); L.append(Image.fromarray(np.dstack([c[s]*255,a]).astype("u1")).rotate(rot,expand=True))
    return L
def rameau(F,n,taille,seed=0,brun=(70,52,38),fleurs=None,nf=0,ouv=1.):
    """Rameau vu de face : tige ramifiée, feuilles posées du fond vers l'avant avec ombrage croissant."""
    R=random.Random(seed); W=S*2; im=Image.new("RGBA",(W,W),(0,0,0,0)); P=[]; d=ImageDraw.Draw(im); tips=[]
    for k in range(9):
        t=.12+k*.09; y=W*(1-t*.9); sg=1 if k%2 else -1; L=W*.46*(1-abs(t-.5)*.7); a=R.uniform(.35,.9); x1=W/2+sg*L*math.cos(a*.6); y1=y-L*math.sin(a*.6)*.7; d.line([(W/2,y),(x1,y1)],fill=(*brun,255),width=6); tips.append((W/2,y,x1,y1,sg))
    d.line([(W/2,W),(W/2+R.uniform(-20,20),W*.12)],fill=(*brun,255),width=11)
    for i in range(n):
        x0,y0,x1,y1,sg=R.choice(tips); u=R.random()**.7*1.05; P.append((R.random(),x0+(x1-x0)*u+R.gauss(0,26*ouv),y0+(y1-y0)*u+R.gauss(0,26*ouv),sg))
    for i in range(int(n*.16)): P.append((R.random(),W/2+R.gauss(0,60),W*R.uniform(.05,.3),R.choice((-1,1))))
    for z,x,y,sg in sorted(P):
        f=R.choice(F); q=taille*R.uniform(.75,1.2)/max(f.size); f=f.resize((max(4,int(f.size[0]*q*R.uniform(.55,1.))),max(4,int(f.size[1]*q)))); f=f.rotate(-sg*R.uniform(15,95)+R.gauss(0,18),expand=True,resample=Image.BICUBIC); a=np.asarray(f).astype(float); k=(.42+.62*z)*R.uniform(.88,1.12); a[...,0]*=k*R.uniform(.92,1.12); a[...,1:3]*=k; f=Image.fromarray(np.clip(a,0,255).astype("u1")); im.alpha_composite(f,(int(np.clip(x-f.size[0]/2,0,W-f.size[0]-1)),int(np.clip(y-f.size[1]/2,0,W-f.size[1]-1))))
    d=ImageDraw.Draw(im)
    for i in range(nf):
        x0,y0,x1,y1,sg=R.choice(tips); u=R.uniform(.5,1.1); x,y=x0+(x1-x0)*u+R.gauss(0,40),y0+(y1-y0)*u+R.gauss(0,40)
        for j in range(9): r=R.uniform(7,15); cx,cy=x+R.gauss(0,16),y+R.gauss(0,20); d.ellipse([cx-r,cy-r*.8,cx+r,cy+r*.8],fill=(*[min(255,int(v*R.uniform(.75,1.1))) for v in fleurs],255))
    return im.resize((S,S),Image.LANCZOS)
def palme():
    W=S*2; im=Image.new("RGBA",(W,W),(0,0,0,0)); d=ImageDraw.Draw(im); R=random.Random(3)
    for k in range(62):
        for sg in(-1,1):
            u=(k+.5)/62; y=W*(1-u*.94)-10; L=W*.47*math.sin(min(1,u*1.15+.16)*math.pi*.86)**.6*R.uniform(.9,1.06); a=.35+.75*u; x1=W/2+sg*L*math.cos(a*.7); y1=y-L*math.sin(a*.7)*.75; c=R.uniform(.7,1.1); w=9*(1-.3*u); nx,ny=-(y1-y),(x1-W/2); q=math.hypot(nx,ny); nx,ny=nx/q*w,ny/q*w; mx,my=W/2*.45+x1*.55,y*.45+y1*.55-6
            d.polygon([(W/2,y),(mx+nx,my+ny),(x1,y1),(mx-nx,my-ny)],fill=(int(84*c),int(112*c),int(50*c),255))
    d.line([(W/2,W),(W/2,30)],fill=(128,124,70,255),width=12); return im.resize((S,S),Image.LANCZOS)
def ecorce(n): im=Image.open(glob.glob(f"{SRC}/{n}/**/*diff_1k.jpg",recursive=True)[0]).convert("RGB").resize((S,S),Image.LANCZOS); im.putalpha(255); return im
def fond(im):
    """Étend la couleur sous l'alpha pour éviter les liserés dans les mipmaps."""
    a=np.asarray(im).astype(float); w=a[...,3]/255; acc=a[...,:3]*w[...,None]; ww=w.copy(); B=lambda v,r:uniform_filter(v,2*r+1)
    for r in(2,6,18,60):
        m=1-np.clip(ww,0,1); acc=acc+m[...,None]*np.dstack([B(acc[...,i],r) for i in range(3)]); ww=ww+m*B(ww,r)
    o=np.where(w[...,None]>.5,a[...,:3],acc/np.maximum(ww,1e-3)[...,None]); return Image.fromarray(np.clip(np.dstack([o,a[...,3]]),0,255).astype("u1"))
def planche():
    F22=feuilles("LeafSet022",0,.7,.62)
    I=[rameau(feuilles("LeafSet010",0,.72,.62),92,190,1),rameau(feuilles("LeafSet004",0,.62,.95),120,150,2),rameau(feuilles("LeafSet013",0,.6,.72,(.85,1.1,.8)),260,120,3,fleurs=(150,118,196),nf=26),rameau(feuilles("LeafSet013",0,.35,.95,(.92,1.02,.95)),170,150,4),rameau(feuilles("LeafSet019",90,.8,1.05,(1.05,1.,.8)),62,330,5,ouv=.8),rameau(feuilles("LeafSet024",0,.7,.68),130,150,6),rameau(F22,110,150,7,fleurs=(214,92,120),nf=16),palme(),ecorce("bark_platanus"),ecorce("bark_willow_02"),ecorce("pine_bark"),ecorce("palm_bark")]
    A=Image.new("RGBA",(4*S,3*S))
    for i,im in enumerate(I): A.paste(fond(im) if i<8 else im,(i%4*S,i//4*S))
    A.save(OUT+"/feuillage.png",optimize=True); b=Image.new("RGB",A.size,(150,170,190)); b.paste(A,mask=A.getchannel("A")); b.resize((1200,900)).save(TMP+"/../sheets/feu.jpg"); return A
def tube(M,P,r,lay,n=6,col=(.75,.72,.68)):
    P=np.array([list(map(float,p)) for p in P]); k=len(P); a=np.linspace(0,2*np.pi,n+1); T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True); up=np.array([1.,0,.3]); V=[];N_=[];U=[];s=0; C=[]
    for i in range(k):
        x=np.cross(T[i],up); x/=np.linalg.norm(x); y=np.cross(T[i],x); n_=np.cos(a)[:,None]*x+np.sin(a)[:,None]*y; V.append(P[i]+n_*r[i]); N_.append(n_); s+=np.linalg.norm(P[i]-P[i-1]) if i else 0; U.append(np.c_[a/6.283*max(1,round(r[0]*5)),np.full(n+1,-s/1.4)]); C.append(np.tile([*col,.75+.25*i/k],(n+1,1)))
    t=[]
    for i in range(k-1):
        for j in range(n): q=i*(n+1)+j; t+=[[q,q+1,q+n+2],[q,q+n+2,q+n+1]]
    V=np.vstack(V); M.add(V,np.vstack(N_),np.vstack(U),t,col=np.vstack(C),cus=np.c_[np.full(len(V),lay),np.clip((V[:,1]-1)*10,0,120),np.zeros(len(V)),np.zeros(len(V))])
def carte(M,p,d,up_,w,lay,cen,ray,ao,t,R,fold=.0):
    """Carte de feuillage : base p, axe d, côté w ; normales tournées vers l'extérieur du houppier."""
    d=np.array(d)/np.linalg.norm(d); s=np.cross(d,up_); s/=np.linalg.norm(s)+1e-9; n=np.cross(s,d); q=np.array([p-s*w/2,p+s*w/2,p+s*w/2+d*w+n*fold,p-s*w/2+d*w+n*fold]); N=(q-cen)/ray; N[:,1]=N[:,1]*.8+.35; N/=np.linalg.norm(N,axis=1,keepdims=True)
    M.add(q,N,[(0,1),(1,1),(1,0),(0,0)],[[0,1,2],[0,2,3]],col=np.c_[np.tile(t,(4,1)),np.clip(ao+np.array([0,0,.14,.14]),0,1)],cus=np.c_[np.full(4,lay),np.clip(80+q[:,1]*12,0,255),np.full(4,R.randrange(256)),np.full(4,1)],orient=False)
CF=dict(platane=(3.0,(3.5,3.4,3.5),0,9,.24,150,1.75),tilleul=(2.3,(2.7,2.9,2.7),1,8,.17,140,1.5),jacaranda=(2.4,(3.5,2.1,3.5),2,9,.18,130,1.6),olivier=(1.2,(2.2,1.6,2.2),3,9,.2,95,1.15),pin=(6.0,(3.6,1.7,3.6),4,10,.2,120,1.75))
def arbre(nom):
    R=random.Random(sum(map(ord,nom))); M=Mesh(); V3=lambda *a:np.array(a,float)
    if nom in CF:
        ht,(rx,ry,rz),lay,bk,r0,nc,sz=CF[nom]; cy=ht+ry*(.92 if nom!="pin" else .8); cen=V3(0,cy,0); ray=V3(rx,ry,rz); lean=V3(R.uniform(-.3,.3),0,R.uniform(-.3,.3))
        tube(M,[V3(0,-.3,0),V3(0,.25,0),lean*.3+V3(0,ht*.6,0),lean*.7+V3(0,ht,0),V3(0,cy-.1*ry,0)+lean],[r0*1.5,r0*1.05,r0*.85,r0*.72,r0*.35],bk,7); nb=9 if nom!="olivier" else 6
        for i in range(nb):
            a=i*2.4+R.uniform(-.3,.3); u=(i+.5)/nb; el=.15+u; e=V3(math.cos(a)*rx*.72*math.cos(el*.8),cy-ry*.35+ry*u,math.sin(a)*rz*.72*math.cos(el*.8)); b=V3(0,ht*(.78+.25*u),0)+lean*.7; tube(M,[b,(b+e)/2-V3(0,.12*ry,0),e],[r0*.42,r0*.27,r0*.09],bk,5)
        for i in range(nc):
            g=(i+.5)/nc; y=1-2*g if nom!="pin" else 1-1.45*g; f=i*2.39996; rr=math.sqrt(max(0,1-y*y)); k=R.uniform(.52,.95) if i%4 else R.uniform(.2,.5); o=V3(math.cos(f)*rr,y,math.sin(f)*rr)*k*R.uniform(.9,1.08); p=cen+o*ray; d=o*.8+V3(R.gauss(0,.45),R.uniform(-.1,.75),R.gauss(0,.45)); w=sz*R.uniform(.85,1.2); t=[.735*R.uniform(.86,1.08)]*3; t[0]*=R.uniform(.95,1.1); ao=.28+.62*min(1,np.linalg.norm(o))**1.6*(.72+.28*(o[1]+1)/2)
            carte(M,p-d/np.linalg.norm(d)*w*.45,d,V3(R.gauss(0,1),R.gauss(0,.5),R.gauss(0,1)),w,lay,cen,ray,ao,t,R,R.uniform(-.2,.2))
    elif nom=="palmier":
        P=[V3(math.sin(u*1.2)*.5,u*7.6-.3,0) for u in np.linspace(0,1,8)]; tube(M,P,[.30,.24,.2,.185,.18,.18,.185,.2],11,8); c=P[-1]
        for i in range(26):
            a=i*2.39996; el=1.25-1.9*(i/26)**.9; L=R.uniform(2.7,3.3); dr=R.uniform(.7,1.1); d=V3(math.cos(a)*math.cos(el),math.sin(el),math.sin(a)*math.cos(el)); s=V3(-math.sin(a),0,math.cos(a)); pts=[c+d*L*k/4-V3(0,dr*1.7*(k/4)**2*(1.2-.5*max(el,0)),0) for k in range(5)]
            for k in range(4):
                for sg in(-1,1):
                    w=.62; dn=V3(0,.16,0); q=np.array([pts[k],pts[k]+s*sg*w-dn,pts[k+1]+s*sg*w-dn,pts[k+1]]); n=V3(d[0]*.3,1,d[2]*.3)+s*sg*.25; n/=np.linalg.norm(n); u0,u1=1-k/4,1-(k+1)/4; t=[.735*(.75+.25*(el>0))]*3
                    M.add(q,np.tile(n,(4,1)),[(.5,u0),(.5+.5*sg,u0),(.5+.5*sg,u1),(.5,u1)],[[0,1,2],[0,2,3]],col=np.c_[np.tile(t,(4,1)),[.6+.1*k]*2+[.7+.1*k]*2],cus=np.c_[np.full(4,7),[90+k*25]*2+[115+k*25]*2,np.full(4,i*9),np.ones(4)],orient=False)
    else:
        rx,ry,lay,nc,sz=(.95,.72,5,34,.95) if nom=="arbuste" else (.72,.40,6,22,.7); cen=V3(0,ry*.55,0); ray=V3(rx,ry,rx)
        for i in range(nc):
            y=1-1.35*(i+.5)/nc; f=i*2.39996; rr=math.sqrt(max(0,1-y*y)); p=cen+V3(math.cos(f)*rr*rx,y*ry,math.sin(f)*rr*rx)*R.uniform(.45,.75); d=(p-cen)/rx+V3(R.gauss(0,.3),R.uniform(.1,.6),R.gauss(0,.3)); w=sz*R.uniform(.8,1.15); carte(M,p-d/np.linalg.norm(d)*w*.4,d,V3(R.gauss(0,1),.2,R.gauss(0,1)),w,lay,cen,ray,.45+.5*(y+1)/2,[.735*R.uniform(.85,1.1)]*3,R)
    return M.arrays()
ESP=["platane","tilleul","jacaranda","olivier","pin","palmier","arbuste","massif"]
def rendu(A,T,vue,ext,n=256):
    """Projection orthographique d'un arbre : couleur × occlusion, alpha."""
    s=2; N=n*s; lin=lambda c:c**2.2; col=np.zeros((N,N,4)); zb=np.full((N,N),-1e9); w,h=ext; p=A["p"]; X=p[:,0]; Y,Z=(p[:,1],p[:,2]) if vue=="cote" else (-p[:,2],p[:,1]); sx=(X/w+.5)*N; sy=(1-Y/h)*N if vue=="cote" else (.5-Y/w)*N
    for t in A["t"]:
        x,y,z=sx[t],sy[t],Z[t]; x0,x1,ya,yb=int(max(0,x.min())),int(min(N-1,x.max()+1)),int(max(0,y.min())),int(min(N-1,y.max()+1)); d=(y[1]-y[2])*(x[0]-x[2])+(x[2]-x[1])*(y[0]-y[2])
        if x1<=x0 or yb<=ya or abs(d)<1e-6: continue
        gx,gy=np.meshgrid(np.arange(x0,x1)+.5,np.arange(ya,yb)+.5); a=((y[1]-y[2])*(gx-x[2])+(x[2]-x[1])*(gy-y[2]))/d; b=((y[2]-y[0])*(gx-x[2])+(x[0]-x[2])*(gy-y[2]))/d; c=1-a-b; m=(a>=0)&(b>=0)&(c>=0)
        if not m.any(): continue
        W=np.stack([a,b,c],-1)[m]; iy,ix=gy[m].astype(int),gx[m].astype(int); uv=W@A["uv"][t]; l=int(A["k"][t[0],0]); u=((uv[:,0]*.998%1)*S).astype(int); v=((uv[:,1]*.998%1)*S).astype(int); q=T[(l//4)*S+v,(l%4)*S+u]; zz=W@z; k=(q[:,3]>.45)&(zz>zb[iy,ix]); iy,ix,q,zz,W=iy[k],ix[k],q[k],zz[k],W[k]; zb[iy,ix]=zz; col[iy,ix,:3]=lin(q[:,:3])*(2*lin(W@A["c"][t][:,:3]))*(.35+.65*(W@A["c"][t][:,3]))[:,None]; col[iy,ix,3]=1
    c=col.reshape(n,s,n,s,4).mean((1,3)); a=c[...,3:]; return Image.fromarray((np.dstack([np.clip(np.where(a>0,c[...,:3]/np.maximum(a,1e-4),0)**(1/2.2),0,1),a[...,0]])*255).astype("u1"))
if __name__=="__main__":
    A=np.asarray(planche()).astype(float)/255; pk=Pack(TMP+"/arbres"); L=Image.new("RGBA",(1024,1024)); EX=[]
    for i,n in enumerate(ESP):
        a=arbre(n); pk.add("arbres",n,a); r=float(np.abs(a["p"][:,[0,2]]).max())*2.05; h=float(a["p"][:,1].max())*1.03; EX.append((r,h)); print(n,len(a["t"]),round(r,1),round(h,1))
        for j,v in enumerate(("cote","haut")): L.paste(fond(rendu(a,A,v,(r,h))),((i%2*2+j)*256,i//2*256))
    pk.close(); L.save(OUT+"/arbres_loin.png",optimize=True); json.dump(EX,open(TMP+"/arbres_dim.json","w")); b=Image.new("RGB",L.size,(150,170,190)); b.paste(L,mask=L.getchannel("A")); b.save(TMP+"/../sheets/arb.jpg")
