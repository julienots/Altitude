"""Boisement des collines : pins, chênes et maquis semés par bosquets, à l'écart des routes, des rochers et du rivage."""
import pickle,json,numpy as np,shapely
from scipy.ndimage import gaussian_filter
from plan import *
from geo import bois
d=np.load(TMP+"/relief.npz"); q,h,t=d["q"],d["h"],d["t"]; P=pickle.load(open(TMP+"/plan.pkl","rb")); rg=np.random.default_rng(5); _,corr=geometry(pickle.load(open(TMP+"/sol.pkl","rb"))["E"])
a,b,c=(np.c_[q[t[:,k]],h[t[:,k]]] for k in range(3)); n=np.cross(b-a,c-a); ar=np.linalg.norm(n,axis=1)/2; ny=np.abs(n[:,2])/(2*ar+1e-9); ok=(np.minimum(np.minimum(a[:,2],b[:,2]),c[:,2])>3.)&(ny>.72); w=ar*ok; N_=90000; i=rg.choice(len(t),N_,p=w/w.sum()); u,v=rg.random((2,N_)); m=u+v>1; u[m],v[m]=1-u[m],1-v[m]; p=a[i]+(b[i]-a[i])*u[:,None]+(c[i]-a[i])*v[:,None]
g=bois(p); B=shapely.union_all([b["poly"] for b in P["B"]]).buffer(5); k=(g+rg.uniform(-.12,.12,len(p))>.56)&~shapely.contains_xy(corr.buffer(4.5),p[:,0],p[:,1])&~shapely.contains_xy(B,p[:,0],p[:,1]); p,g=p[k],g[k]
o=[]; G={}
for x,z,y in p:
    if len(o)>=11500: break
    r=3.6; c_=(int(x//4),int(z//4)); 
    if any((x-X)**2+(z-Z)**2<r*r for i in(-1,0,1) for j in(-1,0,1) for X,Z in G.get((c_[0]+i,c_[1]+j),())): continue
    G.setdefault(c_,[]).append((x,z)); s=rg.random(); e=4 if s<.5 else (3 if s<.68 else (1 if s<.82 else 6)); o+=[(x,y-.15,z,e,rg.uniform(.65,1.25) if e!=6 else rg.uniform(1.,1.9),rg.uniform(0,6.28))]
print("forêt",len(o),"candidats",len(p)); json.dump([round(float(v),2) for q_ in o for v in q_],open(TMP+"/foret.json","w"))
