"""Lecture des sources d'animation (GLB CC0, BVH CMU) -> rotations globales et positions par os, à 30 i/s."""
import numpy as np, json, os
from glbio import Glb
def qmul(a,b):
    ax,ay,az,aw=np.moveaxis(a,-1,0); bx,by,bz,bw=np.moveaxis(b,-1,0)
    return np.stack([aw*bx+ax*bw+ay*bz-az*by, aw*by-ax*bz+ay*bw+az*bx, aw*bz+ax*by-ay*bx+az*bw, aw*bw-ax*bx-ay*by-az*bz],-1)
def qinv(a): return a*np.array([-1,-1,-1,1.])
def qrot(q,v):
    u=q[...,:3]; w=q[...,3:]; t=2*np.cross(u,v); return v+w*t+np.cross(u,t)
def qnorm(q): return q/np.linalg.norm(q,axis=-1,keepdims=True)
def qcont(q):
    q=q.copy(); 
    for i in range(1,len(q)):
        f=np.sum(q[i]*q[i-1],-1)<0; q[i][f]*=-1
    return q
def q2m(q):
    x,y,z,w=np.moveaxis(q,-1,0)
    return np.stack([np.stack([1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],-1),np.stack([2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],-1),np.stack([2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)],-1)],-2)
def m2q(m):
    from scipy.spatial.transform import Rotation as R
    s=m.shape; return R.from_matrix(m.reshape(-1,3,3)).as_quat().reshape(s[:-2]+(4,))
def qbetween(a,b):
    a=a/np.linalg.norm(a); b=b/np.linalg.norm(b); c=np.cross(a,b); w=1+a@b
    if w<1e-8: 
        p=np.cross(a,[1,0,0]); p=p if np.linalg.norm(p)>.1 else np.cross(a,[0,1,0]); return np.append(p/np.linalg.norm(p),0)
    q=np.append(c,w); return q/np.linalg.norm(q)
def slerp_track(t,q,ts):
    q=qcont(q[:,None])[:,0]; i=np.clip(np.searchsorted(t,ts,side='right')-1,0,len(t)-2) if len(t)>1 else np.zeros(len(ts),int)
    if len(t)==1: return np.repeat(q,len(ts),0)
    u=np.clip((ts-t[i])/(t[i+1]-t[i]),0,1)[:,None]; r=q[i]*(1-u)+q[i+1]*u; return qnorm(r)
class Clip: pass
def topo(par):
    o=[];
    def go(i):
        o.append(i)
        for k,p in enumerate(par):
            if p==i: go(k)
    for i,p in enumerate(par):
        if p<0: go(i)
    return o
def fk(par,order,lq,lp):
    gq=np.zeros_like(lq); gp=np.zeros_like(lp)
    for i in order:
        p=par[i]
        if p<0: gq[:,i]=lq[:,i]; gp[:,i]=lp[:,i]
        else: gq[:,i]=qmul(gq[:,p],lq[:,i]); gp[:,i]=gp[:,p]+qrot(gq[:,p],lp[:,i])
    return gq,gp
def load_glb(path,anim=0,fps=30.,rest=None):
    g=Glb(path); N=g.j['nodes']; n=len(N); par=[-1]*n
    for i,x in enumerate(N):
        for c in x.get('children',[]): par[c]=i
    T=np.array([x.get('translation',[0,0,0]) for x in N],float); Q=np.array([x.get('rotation',[0,0,0,1]) for x in N],float)
    A=g.j.get('animations',[])
    c=Clip(); c.names=[x['name'] for x in N]; c.par=par; c.order=topo(par); c.fps=fps
    c.anims=[a['name'] for a in A]
    c.restq,c.restp=fk(par,c.order,Q[None],T[None]); c.restq=c.restq[0]; c.restp=c.restp[0]
    if anim is None: return c
    a=A[c.anims.index(anim)] if isinstance(anim,str) else A[anim]
    dur=max(g.acc(s['input']).max() for s in a['samplers']); m=int(round(dur*fps))+1; ts=np.minimum(np.arange(m)/fps,dur)
    lq=np.repeat(Q[None],m,0); lp=np.repeat(T[None],m,0)
    for ch in a['channels']:
        s=a['samplers'][ch['sampler']]; k=ch['target']['node']; t=g.acc(s['input'])[:,0]; v=g.acc(s['output'])
        if s.get('interpolation')=='CUBICSPLINE': v=v.reshape(len(t),3,-1)[:,1]
        if ch['target']['path']=='rotation': lq[:,k]=slerp_track(t,v,ts)
        elif ch['target']['path']=='translation': lp[:,k]=np.stack([np.interp(ts,t,v[:,d]) for d in range(3)],-1)
    c.lq=lq; c.gq,c.gp=fk(par,c.order,lq,lp); c.n=m; return c
def load_bvh(path,fps=30.,t0=0,t1=None):
    from scipy.spatial.transform import Rotation as R
    L=open(path).read().split('\n'); names=[];par=[];off=[];chan=[];st=[];i=0;end=False
    while not L[i].startswith('MOTION'):
        w=L[i].split(); i+=1
        if not w: continue
        if w[0] in('ROOT','JOINT'): names.append(w[1]); par.append(st[-1] if st else -1); cur=len(names)-1; chan.append([])
        elif w[0]=='End': names.append(names[st[-1]]+'_end'); par.append(st[-1]); chan.append([]); cur=len(names)-1
        elif w[0]=='{': st.append(cur)
        elif w[0]=='}': st.pop()
        elif w[0]=='OFFSET': off.append([float(x) for x in w[1:4]])
        elif w[0]=='CHANNELS': chan[cur]=w[2:]
    m=int(L[i+1].split()[1]); ft=float(L[i+2].split()[-1]); D=np.array([[float(x) for x in l.split()] for l in L[i+3:i+3+m]])
    rest=D[0]; D=D[1:]; src=1/ft; t1=t1 if t1 else len(D)*ft
    ts=np.arange(int(t0*fps),int(t1*fps))/fps; idx=np.clip(np.round(ts*src).astype(int),0,len(D)-1)
    # moyenne glissante sur le pas d'échantillonnage (anti-repliement)
    c=Clip(); c.names=names;c.par=par;c.order=topo(par);c.fps=fps;S=.056444  # pouces/0.45 -> m
    def build(D):
        k=0; lq=np.zeros((len(D),len(names),4)); lq[...,3]=1; lp=np.repeat(np.array(off)[None],len(D),0)
        for j,ch in enumerate(chan):
            if not ch: continue
            if len(ch)==6: lp[:,j]=D[:,k:k+3]; k+=3; ch=ch[3:]
            lq[:,j]=R.from_euler(''.join(x[0] for x in ch).upper(),D[:,k:k+3],degrees=True).as_quat(); k+=3
        return lq,lp*S
    lq,lp=build(D[idx]); c.gq,c.gp=fk(par,c.order,lq,lp); q,p=build(rest[None]); q,p=fk(par,c.order,q,p); c.restq=q[0];c.restp=p[0]; c.n=len(idx); return c
