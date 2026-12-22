"""Assemble les matériaux photo (CC0) en deux planches 1024 px par couche : couleur, puis normale xy + rugosité + occlusion."""
import glob,os,sys,json
import numpy as np
from PIL import Image
SRC=os.environ.get("VILLE_SRC","/tmp/claude-0/s/270480241889/scratchpad/ville/dl/_")
OUT=os.path.join(os.path.dirname(__file__),"../../city/tex")
# nom : (ressource, mètres par répétition, teintable, réglages)
M=[("pierre","Concrete047A",3.0,.85),("pierre_taille","Bricks066",2.4,.9),("enduit","Plaster003",3.0,1),("enduit_vieux","PaintedPlaster015",3.2,.9),("enduit_brique","damaged_plaster",3.0,0),
("brique_rouge","brick_wall_006",2.6,.1),("brique_brune","Bricks073B",1.6,0),("brique_claire","Bricks060",1.4,.8),("beton_banche","Concrete007",3.6,1),("beton_use","Concrete044B",4.0,.7),
("moellon","Bricks044",2.6,0),("tuile","RoofingTiles014B",2.2,0),("ardoise","grey_roof_tiles_02",2.4,.8),("peinture","Paint004",3.0,1),("gravillon","gravel_floor_02",2.5,.5),
("tole","CorrugatedSteel007A",2.4,1),("rideau","painted_metal_shutter",2.0,1),("bois","japanese_cedar_planks",2.2,.45),("beton_joint","concrete_slab_wall",3.0,.9),("granit","granite_tile",2.0,.8),
("tole_rouille","CorrugatedSteel007C",2.4,0),("conteneur","container_side",2.4,1),("asphalte","Asphalt024A",4.0,0),("asphalte_fissure","Asphalt026C",4.0,0),("dalles_beton","concrete_pavement",3.0,.5),
("paves","PavingStones070",2.4,.3),("dalles","large_grey_tiles",3.0,.4),("paves_eventail","floor_pattern_02",3.0,.3),("herbe","Grass004",3.0,0),("stabilise","park_sand",3.0,.55),
("sable","coast_sand_01",4.0,0),("roche","aerial_rocks_02",14.0,.4),("garrigue","leafy_grass",4.0,0),("beton_sol","Concrete042A",5.0,.5),("ponton","Planks023A",2.4,0),("falaise","cliff_side",9.0,.55)]
def find(d,*pat):
    for p in pat:
        g=[f for f in glob.glob(d+"/**/*",recursive=True) if any(f.lower().endswith(p+x) for x in(".jpg","_1k.jpg",".png","_1k.png"))]
        if g: return Image.open(sorted(g,key=len)[0])
def lin(a): return np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4)
def srgb(a): a=np.clip(a,0,1); return np.where(a<=.0031308,a*12.92,1.055*a**(1/2.4)-.055)
def load(name,S=1024):
    d=f"{SRC}/{name}"
    c=np.asarray(find(d,"_color","_diff","_diffuse","_col_1","_col_01").convert("RGB").resize((S,S),Image.LANCZOS),float)/255
    n=np.asarray(find(d,"normalgl","nor_gl").convert("RGB").resize((S,S),Image.LANCZOS),float)/255
    r=find(d,"_roughness","_rough"); r=np.asarray(r.convert("L").resize((S,S),Image.LANCZOS),float)/255 if r else np.full((S,S),.8)
    a=find(d,"_ambientocclusion","_ao"); a=np.asarray(a.convert("L").resize((S,S),Image.LANCZOS),float)/255 if a else np.ones((S,S))
    return lin(c),n,r,a
TARGET={"asphalte":.085,"asphalte_fissure":.075,"herbe":.085,"garrigue":.085,"sable":.33,"stabilise":.30,"roche":.16,"falaise":.20,"tuile":.17,"bois":.17,"brique_rouge":.16,"brique_brune":.12,"moellon":.30,"enduit_brique":.33,"tole_rouille":.2,"paves":.17,"paves_eventail":.13,"dalles":.27,"dalles_beton":.27,"beton_sol":.24,"ponton":.17}
def main():
    os.makedirs(OUT,exist_ok=True); C=4; R=(len(M)+C-1)//C; S=1024
    A=Image.new("RGB",(C*S,R*S)); B=Image.new("RGBA",(C*S,R*S)); info=[]
    for i,(k,src,m,desat) in enumerate(M):
        c,n,r,a=load(src,S); lum=(c@[.2126,.7152,.0722])[...,None]
        c=lum*desat+c*(1-desat); mean=c.mean((0,1)); L=float(mean@[.2126,.7152,.0722]); t=TARGET.get(k,.5)
        c=c*t/L
        # compresse les hautes lumières au lieu d'écrêter
        c=np.where(c>.8,.8+.2*(1-np.exp(-(c-.8)/.2)),c)
        # égalise les basses fréquences : moins de répétition visible
        low=np.asarray(Image.fromarray((np.clip(c@[.33,.34,.33],0,1)*255).astype("uint8")).resize((8,8),Image.BOX).resize((S,S),Image.BICUBIC),float)/255
        c*=((low.mean()/np.maximum(low,.02))**.55)[...,None]
        A.paste(Image.fromarray((srgb(c)*255+.5).astype("uint8")),((i%C)*S,(i//C)*S))
        B.paste(Image.fromarray((np.dstack([n[...,0],n[...,1],r,a])*255+.5).clip(0,255).astype("uint8"),"RGBA"),((i%C)*S,(i//C)*S))
        info.append(dict(nom=k,metres=m,couche=i,moyenne=[float(x) for x in c.mean((0,1))])); print(i,k,round(L,3),[round(x,2) for x in mean/L])
    A.resize((C*768,R*768),Image.LANCZOS).save(OUT+"/materiaux_c.webp",quality=90,method=4); B.resize((C*512,R*512),Image.BOX).save(OUT+"/materiaux_n.webp",quality=82,method=4,exact=True)
    json.dump(info,open(os.path.dirname(__file__)+"/materiaux.json","w"),indent=0,ensure_ascii=False)
    A.resize((C*400,R*400)).save("/tmp/claude-0/s/270480241889/scratchpad/ville/sheets/mat.jpg")
main()
