"""Nature du sol au mètre près (sons de pas, effets) : 0 herbe, 1 asphalte, 2 béton, 3 sable, 4 gravier, 5 métal, 6 bois, 7 eau."""
import pickle,json,numpy as np,shapely
from PIL import Image,ImageDraw
from plan import *
import sites
P=pickle.load(open(TMP+"/plan.pkl","rb")); W=2240; im=Image.new("L",(W,W),7); d=ImageDraw.Draw(im)
def z(g,v):
    for p in polys(g): d.polygon([(x+1280,y+1120) for x,y in p.exterior.coords],fill=v)
terre=P["est"].union(P["ouest"]); z(terre,3); z(terre.buffer(-16),0); z(P["filled"],2); z(P["prom"],2); z(P["mole"],2); z(P["corr"],2); z(P["road"],1)
for h in (h for p in polys(P["road"]) for h in p.interiors): 
    q=shapely.Polygon(h); z(q.intersection(P["corr"]),2) if q.area<1e5 else None
for p in polys(P["corr"].difference(P["road"])): 
    if p.area<4e4: z(p,2)
for c in P["courts"]:
    if c["kind"] in("garden","jardin","vert"): z(c["poly"],0)
for k,v in dict(parc=0,stade=0,chantier=4,labo=2,hopital=2,helion=2).items(): z(P["special"][k]["poly"],v)
z(sites.chemins(),4); z(sites.ETANG,7); z(P["road"].intersection(P["corr"]).intersection(shapely.box(-2,-2,-1,-1)),1)
a=np.array(im); R=np.zeros((W,W),bool); road=P["road"]; gx,gz=np.meshgrid(np.arange(W)-1279.5,np.arange(W)-1119.5); m=shapely.contains_xy(road,gx,gz); a[m]=1; c=shapely.contains_xy(P["corr"],gx,gz)&~m; a[c]=2; a.astype("u1").tofile(TMP+"/surfaces.bin"); print("surfaces",np.bincount(a.ravel()))
