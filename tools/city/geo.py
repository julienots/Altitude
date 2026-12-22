"""Outils de maillage partagés : tampon de sommets, triangulation, secteurs, écriture pour l'empaqueteur Godot."""
import numpy as np, json, os, shapely
from shapely.geometry import Polygon, box
TMP=os.environ.get("VILLE_TMP","/tmp/claude-0/s/270480241889/scratchpad/ville/data")
HERE=os.path.dirname(os.path.abspath(__file__))
MAT={m["nom"]:m for m in json.load(open(HERE+"/materiaux.json"))}
LAYER={k:m["couche"] for k,m in MAT.items()}; METRES={k:m["metres"] for k,m in MAT.items()}
CELL=128.0
def sector(x,z): return int(np.floor(x/CELL)),int(np.floor(z/CELL))
def polys(g):
    if g is None or g.is_empty: return []
    return [p for p in (g.geoms if hasattr(g,"geoms") else [g]) if p.geom_type=="Polygon" and p.area>.02]
def tri(p):
    """Triangulation contrainte d'un polygone : sommets (n,2), triangles (m,3)."""
    T=shapely.constrained_delaunay_triangles(p); V=np.array([np.array(t.exterior.coords)[:3] for t in T.geoms])
    if len(V)==0: return np.zeros((0,2)),np.zeros((0,3),int)
    a=np.abs((V[:,1,0]-V[:,0,0])*(V[:,2,1]-V[:,0,1])-(V[:,1,1]-V[:,0,1])*(V[:,2,0]-V[:,0,0])); V=V[a>1e-5]
    q=np.round(V.reshape(-1,2),4); u,inv=np.unique(q,axis=0,return_inverse=True); return u,inv.reshape(-1,3)
class Mesh:
    """Liste de morceaux ; sommets : pos, nrm, uv, uv2, col (rgb srgb 0..1 + occlusion), cus (4 octets)."""
    def __init__(s): s.p=[];s.n=[];s.uv=[];s.uv2=[];s.c=[];s.k=[];s.t=[];s.count=0
    def add(s,p,n,uv,tris,col=(.5,.5,.5,1),cus=(0,0,0,0),uv2=None,orient=True):
        p=np.asarray(p,float).reshape(-1,3); N=len(p)
        if N==0 or len(tris)==0: return
        n=np.broadcast_to(np.asarray(n,float),(N,3)); t=np.asarray(tris,int).reshape(-1,3)
        if orient:
            cr=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]); f=(cr*n[t[:,0]]).sum(1)>0; t=t.copy(); t[f]=t[f][:,[0,2,1]]
        s.p.append(p); s.n.append(n); s.uv.append(np.broadcast_to(np.asarray(uv,float),(N,2))); s.uv2.append(np.zeros((N,2)) if uv2 is None else np.broadcast_to(np.asarray(uv2,float),(N,2)))
        s.c.append(np.broadcast_to(np.asarray(col,float),(N,4))); s.k.append(np.broadcast_to(np.asarray(cus,float),(N,4))); s.t.append(t+s.count); s.count+=N
    def quad(s,a,b,c,d,n,uv,**k):  # a b c d en tour
        s.add([a,b,c,d],n,uv,[[0,1,2],[0,2,3]],**k)
    def merge(s,o,M=None):
        if o.count==0: return
        A=o.arrays(); p,n=A["p"],A["n"]
        if M is not None: p=p@M[:3,:3].T+M[:3,3]; n=n@M[:3,:3].T
        s.p.append(p);s.n.append(n);s.uv.append(A["uv"]);s.uv2.append(A["uv2"]);s.c.append(A["c"]);s.k.append(A["k"]);s.t.append(A["t"]+s.count);s.count+=len(p)
    def arrays(s):
        if s.count==0: return None
        A=dict(p=np.concatenate(s.p),n=np.concatenate(s.n),uv=np.concatenate(s.uv),uv2=np.concatenate(s.uv2),c=np.concatenate(s.c),k=np.concatenate(s.k),t=np.concatenate(s.t))
        s.p=[A["p"]];s.n=[A["n"]];s.uv=[A["uv"]];s.uv2=[A["uv2"]];s.c=[A["c"]];s.k=[A["k"]];s.t=[A["t"]]; return A
    @property
    def tris(s): return sum(len(t) for t in s.t)
def split_sectors(A):
    """Répartit les triangles par secteur (centre du triangle)."""
    c=A["p"][A["t"]].mean(1); k=np.floor(c[:,[0,2]]/CELL).astype(int); u,inv=np.unique(k,axis=0,return_inverse=True); inv=inv.ravel(); out={}
    for i,q in enumerate(u):
        t=A["t"][inv==i]; v,j=np.unique(t.ravel(),return_inverse=True); out[tuple(int(x) for x in q)]={**{f:A[f][v] for f in("p","n","uv","uv2","c","k")},"t":j.reshape(-1,3)}
    return out
class Pack:
    """Fichier binaire lu par pack.gd : une ligne JSON d'index puis les tableaux bruts."""
    def __init__(s,path): s.path=path; s.idx=[]; s.f=open(path+".bin","wb"); s.o=0
    def w(s,a): b=a.tobytes(); s.f.write(b); o=s.o; s.o+=len(b); return o
    def add(s,group,name,A,origin=(0,0,0),**meta):
        if A is None or len(A["t"])==0: return
        p=(A["p"]-np.array(origin)).astype("<f4")
        c=np.clip(np.round(A["c"]*255),0,255).astype("u1"); k=np.clip(np.round(A["k"]),0,255).astype("u1")
        s.idx.append(dict(g=group,n=name,o=[float(x) for x in origin],v=len(p),i=int(A["t"].size),p=s.w(p),nn=s.w(A["n"].astype("<f4")),uv=s.w(A["uv"].astype("<f4")),uv2=s.w(A["uv2"].astype("<f4")),c=s.w(c),k=s.w(k),t=s.w(A["t"].astype("<i4")),**meta))
    def close(s): s.f.close(); json.dump(s.idx,open(s.path+".json","w"))

def scinde(a,seuil,couche=None):
    """Sépare les petits triangles (détails invisibles de loin) du reste : renvoie (principal, menus)."""
    if a is None: return None,None
    q=a["p"][a["t"]]; ar=np.linalg.norm(np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0]),axis=1)/2; m=ar<seuil
    if couche is not None: m=(m&(a["k"][a["t"][:,0],0]==couche))|(ar<.05)
    def ex(k):
        t=a["t"][k]
        if not len(t): return None
        u,i=np.unique(t.ravel(),return_inverse=True); return {n:(v[u] if n!="t" else i.reshape(-1,3)) for n,v in a.items() if v is not None}
    return ex(~m),ex(m)

def bois(p):
    """Densité des bosquets sur les collines (0..1), partagée par le semis des arbres et la teinte du relief."""
    from scipy.ndimage import gaussian_filter
    def ch(e,g): z=gaussian_filter(np.random.default_rng(g).normal(size=(512,512)),e,mode="wrap"); return z/z.std()
    def lu(z): x,y=p[:,0]/6%512,p[:,1]/6%512; i,j=x.astype(int),y.astype(int); u,v=x-i,y-j; a=lambda m,n:z[(j+n)%512,(i+m)%512]; return (a(0,0)*(1-u)+a(1,0)*u)*(1-v)+(a(0,1)*(1-u)+a(1,1)*u)*v
    return np.clip(.62+.30*lu(ch(9,1))+.14*lu(ch(3,2)),0,1)
