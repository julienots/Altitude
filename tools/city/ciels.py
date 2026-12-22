"""Ciels HDRI (CC0) : recadre sur le soleil, compresse la dynamique dans une image 8 bits (v = sqrt(c/(1+c)))."""
import os,glob,sys,numpy as np
import bpy
SRC=os.environ.get("VILLE_SRC","/tmp/claude-0/s/270480241889/scratchpad/ville/dl/_"); OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),"../../city/tex")
from PIL import Image
S=[("ciel_jour","kloofendal_48d_partly_cloudy_puresky",.95),("ciel_soir",sys.argv[1] if len(sys.argv)>1 else "belfast_sunset_puresky",.8),("ciel_nuit","EveningSkyHDRI017B",.5),("ciel_couvert","overcast_soil_puresky",.75)]
for n,src,k in S:
    f=(glob.glob(f"{SRC}/{src}/**/*2k.hdr",recursive=True)+glob.glob(f"{SRC}/{src}/**/*2K*.exr",recursive=True)+glob.glob(f"{SRC}/{src}/**/*2K*.hdr",recursive=True))[0]
    im=bpy.data.images.load(f); w,h=im.size; a=np.empty(w*h*im.channels,"f4"); im.pixels.foreach_get(a); a=a.reshape(h,w,-1)[::-1,:,:3]
    L=a@np.array([.2126,.7152,.0722]); y,x=np.unravel_index(np.argmax(np.where(np.arange(h)[:,None]<h*.55,L,0)),L.shape); top=L[:h//2]; el=90-180*y/h
    a=np.roll(a,w//2-x,1); m=np.average(np.minimum(top,20),weights=np.cos((np.arange(h//2)/h-.5)*np.pi*0+0)[:,None]*np.ones(w)*np.sin(np.pi*(np.arange(h//2)+.5)/h)[:,None])
    a=a*k/m; print(n,src,(w,h),"soleil élévation",round(el,1),"moyenne",m,"max",L.max())
    # estompe le disque saturé : le nôtre est dessiné par le shader
    a=np.minimum(a,30); v=np.sqrt(a/(1+a)); Image.fromarray((v*255+.5).astype("u1")).resize((2048,1024),Image.LANCZOS).save(f"{OUT}/{n}.webp",quality=93)
