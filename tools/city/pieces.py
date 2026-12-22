"""Rend les pièces vues derrière les vitres (Blender Cycles) : 24 intérieurs meublés, projection adaptée à la parallaxe d'intérieur.
La caméra est devant l'ouverture à une distance égale à la profondeur : le mur du fond occupe la moitié centrale de l'image."""
import bpy,math,random,glob,os,sys
SRC=os.environ.get("VILLE_SRC","/tmp/claude-0/s/270480241889/scratchpad/ville/dl/_"); TMP=os.environ.get("VILLE_TMP","/tmp/claude-0/s/270480241889/scratchpad/ville/data")+"/pieces"; os.makedirs(TMP,exist_ok=True)
C={}
def mat(c,r=.7,e=0.):
    m=bpy.data.materials.new("m"); m.use_nodes=True; b=m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value=(*c,1); b.inputs["Roughness"].default_value=r
    if e: b.inputs["Emission Color"].default_value=(*c,1); b.inputs["Emission Strength"].default_value=e
    return m
def box(x0,x1,y0,y1,z0,z1,m):
    bpy.ops.mesh.primitive_cube_add(size=1,location=((x0+x1)/2,(y0+y1)/2,(z0+z1)/2)); o=bpy.context.object; o.scale=(x1-x0,y1-y0,z1-z0); o.data.materials.append(m); return o
def put(name,x,y,rot=0,s=1.,z=0.):
    """x en largeur, y vers le fond ; instancie le modèle en le posant au sol."""
    if name not in C:
        f=glob.glob(f"{SRC}/{name}/1k/*.gltf")+glob.glob(f"{SRC}/{name}/*.gltf")
        if not f: print("absent",name); C[name]=None; return
        pre=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f[0]); new=[o for o in bpy.data.objects if o not in pre]; col=bpy.data.collections.new(name)
        ms=[o for o in new if o.type=="MESH"]; bpy.context.view_layer.update(); zs=[(o.matrix_world@v.co) for o in ms for v in o.data.vertices]; mn=[min(p[i] for p in zs) for i in range(3)]; mx=[max(p[i] for p in zs) for i in range(3)]
        for o in new:
            for c in list(o.users_collection): c.objects.unlink(o)
            col.objects.link(o)
        col.instance_offset=((mn[0]+mx[0])/2,(mn[1]+mx[1])/2,mn[2]); C[name]=(col,[b-a for a,b in zip(mn,mx)])
    if not C[name]: return
    e=bpy.data.objects.new(name,None); e.instance_type="COLLECTION"; e.instance_collection=C[name][0]; e.location=(x,y,z); e.rotation_euler=(0,0,math.radians(rot)); e.scale=(s,s,s); bpy.context.scene.collection.objects.link(e)
def clear():
    for o in list(bpy.context.scene.collection.objects): bpy.data.objects.remove(o)
def hx(h): c=[int(h[i:i+2],16)/255 for i in(0,2,4)]; return tuple(x**2.2 for x in c)
def room(i,W,H,D,wall,floor,ceil="f2f0ea",fn=None,back=None,lamp=(1,.86,.66),power=90,neon=False):
    clear(); r=random.Random(i); w=mat(hx(wall),.85); bk=mat(hx(back or wall),.85); fl=mat(hx(floor),.45); ce=mat(hx(ceil),.9)
    box(-W/2-.1,-W/2,0,D,0,H,w); box(W/2,W/2+.1,0,D,0,H,w); box(-W/2,W/2,D,D+.1,0,H,bk); box(-W/2,W/2,0,D,-.1,0,fl); box(-W/2,W/2,0,D,H,H+.1,ce)
    pl=mat((.75,.74,.7)); box(-W/2,W/2,D-.02,D,0,.12,pl); box(-W/2,-W/2+.02,0,D,0,.12,pl); box(W/2-.02,W/2,0,D,0,.12,pl)
    fn(W,H,D,r)
    if neon:
        e=mat((1,.98,.93),.5,7)
        for y in(D*.3,D*.72):
            for x in(-W/4,W/4): box(x-.6,x+.6,y-.07,y+.07,H-.05,H-.02,e)
    L=bpy.data.lights.new("l","AREA"); L.energy=power; L.color=lamp; L.size=W*.6; o=bpy.data.objects.new("l",L); o.location=(0,D*.5,H-.12); bpy.context.scene.collection.objects.link(o)
    F=bpy.data.lights.new("f","AREA"); F.energy=power*.35; F.size=W; F.color=(.9,.95,1); o=bpy.data.objects.new("f",F); o.location=(0,-.3,H*.6); o.rotation_euler=(math.pi/2,0,0); bpy.context.scene.collection.objects.link(o)
    cam=bpy.data.cameras.new("c"); cam.sensor_fit="HORIZONTAL"; cam.sensor_width=36; cam.lens=36*D/W; cam.clip_start=D*.999; ob=bpy.data.objects.new("c",cam); ob.location=(0,-D,H/2); ob.rotation_euler=(math.pi/2,0,0); s=bpy.context.scene; s.collection.objects.link(ob); s.camera=ob
    s.render.engine="CYCLES"; s.cycles.samples=48; s.cycles.use_denoising=True; s.render.resolution_x=256; s.render.resolution_y=256; s.render.pixel_aspect_x=1; s.render.pixel_aspect_y=1
    # cadrage exact de l'ouverture W×H dans une image carrée
    if W>=H: s.render.pixel_aspect_y=1; s.render.pixel_aspect_x=W/H
    else: s.render.pixel_aspect_y=H/W
    s.view_settings.view_transform="Standard"; s.render.filepath=f"{TMP}/p{i:02d}.png"; bpy.ops.render.render(write_still=True)
def tableau(W,D,r,z=1.7):
    for k in range(r.choice([1,2,3])):
        x=r.uniform(-W/2+.5,W/2-.5); s=r.uniform(.3,.6); box(x-s/2,x+s/2,D-.04,D-.01,z-s*.4,z+s*.4,mat((.05,.04,.03))); box(x-s/2+.04,x+s/2-.04,D-.05,D-.03,z-s*.4+.04,z+s*.4-.04,mat((r.random()*.7,r.random()*.6,r.random()*.6)))
def rideaux(W,H,c):
    m=mat(hx(c),.9)
    for sg in(-1,1):
        for k in range(5): x=sg*(W/2-.06-k*.085); box(x-.05,x+.05,.06+(k%2)*.05,.12+(k%2)*.05,.05,H-.12,m)
def salon(a,b,c,rid):
    def f(W,H,D,r):
        put(a,-W*.1,D-.75,180); put("coffee_table_round_01" if r.random()<.5 else "modern_coffee_table_01",0,D-2.0); put(b,W/2-.7,D-1.9,60); put(c,-W/2+.35,D-.4,180); put("potted_plant_01",W/2-.35,D-.4); put("modern_ceiling_lamp_01",0,D*.55,0,1,H-.95); tableau(W,D,r); box(-.95,.95,D-3.2,D-1.3,0,.015,mat((r.uniform(.2,.6),.2,.15),.95)); rideaux(W,H,rid)
    return f
def chambre(rid):
    def f(W,H,D,r):
        m=mat((r.uniform(.3,.8),r.uniform(.3,.6),r.uniform(.3,.6)),.95); box(-.85,.85,D-2.1,D-.1,.15,.5,mat((.8,.78,.72))); box(-.87,.87,D-2.12,D-.7,.42,.58,m); box(-.7,-.08,D-.6,D-.2,.5,.68,mat((.9,.9,.88))); box(.08,.7,D-.6,D-.2,.5,.68,mat((.9,.9,.88))); box(-.95,.95,D-.1,D-.02,.2,1.15,mat((.25,.14,.08))); put("side_table_01",1.2,D-.35,0,.8); put("painted_wooden_cabinet",-W/2+.35,D*.45,90); tableau(W,D,r,1.9); rideaux(W,H,rid)
    return f
def cuisine(col):
    def f(W,H,D,r):
        m=mat(hx(col),.35); t=mat((.75,.73,.7),.3); box(-W/2,W/2,D-.62,D,.0,.88,m); box(-W/2,W/2,D-.65,D,.88,.93,t); box(-W/2,W/2,D-.36,D,1.5,2.25,m); box(-W/2,W/2,D-.02,D-.0,.93,1.5,mat((.8,.85,.82),.2)); g=mat((.05,.05,.05),.3)
        for k in range(1,6): x=-W/2+k*W/6; box(x-.008,x+.008,D-.63,D-.61,.1,.85,g); box(x-.008,x+.008,D-.37,D-.35,1.52,2.22,g)
        box(-.35,.35,D-.66,D-.6,.15,.8,mat((.02,.02,.02),.2)); put("round_wooden_table_01",0,D*.45); put("painted_wooden_chair_01",-.9,D*.45,90); put("painted_wooden_chair_01",.9,D*.45,-90); put("modern_ceiling_lamp_01",0,D*.45,0,1,H-.95)
    return f
def openspace(W,H,D,r):
    for y in(D*.3,D*.68):
        for x in(-W*.27,W*.27):
            box(x-.75,x+.75,y-.38,y+.38,.71,.74,mat((.75,.7,.62),.4)); box(x-.72,x-.68,y-.3,y+.3,0,.71,mat((.1,.1,.1))); box(x+.68,x+.72,y-.3,y+.3,0,.71,mat((.1,.1,.1))); box(x-.3,x+.3,y-.02,y+.0,.85,1.2,mat((.02,.02,.025),.2)); box(x-.27,x+.27,y-.025,y-.02,.88,1.17,mat((.25,.45,.7),.3,1.2 if r.random()<.6 else 0)); put("SchoolChair_01",x,y-.75,180)
    put("Shelf_01",-W/2+.5,D-.25,0); put("potted_plant_02",W/2-.4,D-.4); box(-.6,1.2,D-.03,D-.01,1.1,2.1,mat((.9,.9,.9),.3))
def reunion(W,H,D,r):
    box(-W*.3,W*.3,D*.25,D*.75,.7,.75,mat((.18,.1,.06),.25)); box(-.1,.1,D*.3,D*.7,0,.7,mat((.08,.08,.08)))
    for y in(.3,.5,.7):
        for s in(-1,1): put("dining_chair_02",s*W*.38,D*y,90*s)
    box(-.8,.8,D-.06,D-.02,1.1,2.0,mat((.02,.02,.03),.2)); box(-.77,.77,D-.065,D-.055,1.13,1.97,mat((.2,.4,.55),.3,1.0))
def archives(W,H,D,r):
    for x in(-W*.33,0,W*.33): put("Shelf_01",x,D-.3); put("wooden_bookshelf_worn",x,D*.45,180)
    put("drawer_cabinet",W/2-.6,D*.2)
def rayons(col,n=3,kind=0):
    def f(W,H,D,r):
        m=mat(hx(col),.5)
        for k in range(5):
            z=.35+k*.42; box(-W/2+.05,W/2-.05,D-.4,D,z-.03,z,m)
            x=-W/2+.12
            while x<W/2-.3:
                w=r.uniform(.07,.3); h=r.uniform(.12,.32); c=[(r.random()*.8,r.random()*.7,r.random()*.6),(r.uniform(.4,.8),r.uniform(.25,.5),.12),(r.uniform(.6,.95),)*3][kind]; box(x,x+w,D-.34,D-.08,z,z+h,mat(c,.5)); x+=w+r.uniform(.01,.06)
        for sg in(-1,1):
            for k in range(4):
                z=.35+k*.45; box(sg*(W/2-.18)-.18,sg*(W/2-.18)+.18,D*.25,D-.6,z-.03,z,m); y=D*.28
                while y<D-.8: w=r.uniform(.1,.3); box(sg*(W/2-.18)-.14,sg*(W/2-.18)+.14,y,y+w,z,z+r.uniform(.12,.3),mat((r.random()*.8,r.random()*.7,r.random()*.5),.5)); y+=w+.03
        box(-W*.22,W*.22,D*.5,D*.5+.6,0,.95,mat(hx(col),.4)); box(-W*.23,W*.23,D*.5-.03,D*.5+.63,.95,1.0,mat((.8,.78,.74),.2)); box(-.2,.05,D*.5+.1,D*.5+.4,1.0,1.25,mat((.05,.05,.05),.3))
        for x in(-W*.25,W*.25): put("hanging_industrial_lamp",x,D*.45,0,.7,H-1.1)
    return f
def cafe(W,H,D,r):
    box(-W/2+.2,W/2-.2,D-1.3,D-.8,0,1.05,mat((.16,.09,.05),.4)); box(-W/2+.15,W/2-.15,D-1.36,D-.75,1.05,1.1,mat((.5,.48,.45),.15))
    for k in range(3):
        z=1.4+k*.38; box(-W/2+.3,W/2-.3,D-.3,D,z-.03,z,mat((.2,.12,.07),.4)); x=-W/2+.4
        while x<W/2-.4: box(x,x+.07,D-.22,D-.14,z,z+r.uniform(.2,.32),mat((r.random()*.5,r.random()*.4,.05),.1)); x+=.11
    for x in(-W*.3,0,W*.3): put("round_wooden_table_01",x,D*.28,0,.75); put("painted_wooden_chair_01",x-.6,D*.28,90); put("bar_chair_round_01",x,D-1.8)
    for x in(-W*.3,0,W*.3): put("hanging_industrial_lamp",x,D*.6,0,.7,H-1.2)
def vetements(W,H,D,r):
    for y in(D*.35,D*.72):
        for sg in(-1,1):
            x=sg*W*.27; box(x-.9,x+.9,y-.015,y+.015,1.4,1.43,mat((.6,.6,.6),.2)); 
            for k in(-.88,.88): box(x+k-.015,x+k+.015,y-.015,y+.015,0,1.42,mat((.6,.6,.6),.2))
            u=x-.82; c=(r.random()*.8,r.random()*.7,r.random()*.7)
            while u<x+.8: k=r.uniform(.7,1.2); box(u,u+.05,y-.2,y+.2,r.uniform(.45,.75),1.36,mat(tuple(min(1,a*k) for a in c),.95)); u+=.08
    box(-W/2+.1,W/2-.1,D-.45,D,.9,.93,mat((.7,.65,.55))); put("mid_century_lounge_chair",0,D*.55,200)
    for k in range(9): box(-W/2+.3+k*W*.1,-W/2+.62+k*W*.1,D-.4,D-.1,.93,.93+r.uniform(.1,.3),mat((r.random(),r.random()*.8,r.random()*.8),.9))
def salon_coif(W,H,D,r):
    for x in(-W*.28,W*.05,W*.35): put("BarberShopChair_01",x,D-1.6,20); box(x-.4,x+.4,D-.04,D-.02,1.0,2.0,mat((.55,.6,.62),.05)); box(x-.5,x+.5,D-.35,D,.8,.86,mat((.8,.78,.75)))
def entrepot(W,H,D,r):
    for y in(D*.35,D*.85):
        for z in(.1,1.1,2.1):
            box(-W/2+.2,W/2-.2,y-.4,y+.4,z-.06,z,mat((.6,.25,.05),.5)); x=-W/2+.3
            while x<W/2-.8: w=r.uniform(.4,.9); box(x,x+w,y-.35,y+.35,z,z+r.uniform(.4,.85),mat((.42,.29,.17),.9)); x+=w+.08
R=[ # largeur, hauteur, profondeur, mur, sol
 (3.4,2.9,4.6,"e8e0d0","8a5f3c",salon("Sofa_01","modern_arm_chair_01","Shelf_01","d8cfc0")),(3.4,2.9,4.6,"c7d0c8","6e4a30",salon("sofa_02","mid_century_lounge_chair","wooden_bookshelf_worn","8a2f2a")),(3.4,2.9,4.6,"efe8da","a57a50",salon("Sofa_01","GreenChair_01","vintage_cabinet_01","e8e4da")),(3.4,2.9,4.2,"cfa98a","7a5236",salon("sofa_02","modern_arm_chair_01","painted_wooden_cabinet_02","f0ead8")),
 (3.4,2.9,4.2,"d6dce4","9a7450",chambre("b8c4d0")),(3.4,2.9,4.2,"ead9d0","84603f",chambre("caa8a0")),(3.4,2.9,4.0,"f0eee6","b8b0a4",cuisine("e8e6e0")),(3.4,2.9,4.0,"e6e2d4","6e6a64",cuisine("3f5a54")),(3.4,2.9,4.6,"9fb0b0","5e4630",salon("Sofa_01","mid_century_lounge_chair","modern_wooden_cabinet","5a6a70")),(3.4,2.9,4.2,"e9dfc6","8f6c48",chambre("6f7f66")),
 (6.,3.0,7.,"e4e6e6","7f858a",openspace),(6.,3.0,7.,"d9dcd8","5f676e",openspace),(6.,3.0,6.,"e8e8e6","8a7a68",reunion),(5.,3.0,6.,"dadcd8","8e8e8a",archives),(6.,3.0,7.,"cfd6da","9a9a98",openspace),
 (6.,3.6,5.5,"efe2c8","b08a5c",rayons("8a5a34",3,1)),(6.,3.6,5.5,"f2f2f0","c9c9c6",rayons("e8e8e8",3,2)),(6.,3.6,5.5,"5a4634","6a4a30",rayons("4a3020",3,0)),(6.,3.6,6.,"4a2f26","5e4030",cafe),(6.,3.6,6.,"dcd2c0","8a6a4a",cafe),(6.,3.6,6.,"f0ece6","b9a68c",vetements),(6.,3.6,5.5,"d8e4e2","a8aeb0",salon_coif),(6.,3.6,5.5,"e8efe0","b0a890",rayons("4f6a44",3,0)),
 (8.,5.,9.,"8d9294","77787a",entrepot)]
if __name__=="__main__":
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.context.scene.world=bpy.data.worlds.new("w"); sel=[int(a) for a in sys.argv[1:]] or range(len(R))
    for i in sel:
        W,H,D,w,f,fn=R[i]; room(i,W,H,D,w,f,fn=fn,neon=10<=i<=14 or i in(16,21,23),power=120 if i<10 else 330,lamp=(1,.84,.62) if i<10 else (1,.93,.82))
    if not sys.argv[1:]:
        from PIL import Image
        im=Image.new("RGB",(6*256,4*256))
        for i in range(24): im.paste(Image.open(f"{TMP}/p{i:02d}.png").convert("RGB"),(i%6*256,i//6*256))
        im.save(os.path.join(os.path.dirname(os.path.abspath(__file__)),"../../city/tex/pieces.webp"),quality=92); im.save("/tmp/claude-0/s/270480241889/scratchpad/ville/sheets/pieces.jpg")
