"""Planches ajourées (tableau 1024×1024) : ferronneries, stores, enseignes françaises, enseignes drapeau, affiches et panneaux."""
import os,math,random,numpy as np
from PIL import Image,ImageDraw,ImageFont,ImageFilter
FT=os.environ.get("VILLE_FONTS","/tmp/claude-0/s/270480241889/scratchpad/ville/fonts")
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),"../../city/tex")
S=4
def F(n,s,w=None):
    f=ImageFont.truetype(f"{FT}/{n}.ttf",s)
    if w:
        try: f.set_variation_by_axes([w])
        except Exception: pass
    return f
def row(fn):
    """Une rangée 4 m × 1 m : 1024×256, dessinée quatre fois plus grande."""
    im=Image.new("RGBA",(1024*S,256*S),(235,235,235,0)); fn(ImageDraw.Draw(im),1024*S,256*S,im); return im.resize((1024,256),Image.LANCZOS)
C=(235,235,235,255); px=256*S  # un mètre
def bar(d,x,y0,y1,w): d.rectangle([x-w/2,y0,x+w/2,y1],fill=C)
def hbar(d,W,y,w): d.rectangle([0,y-w/2,W,y+w/2],fill=C)
def volutes(d,W,H,im):
    hbar(d,W,H*.05,H*.055); hbar(d,W,H*.16,H*.022); hbar(d,W,H*.93,H*.03); m=px/2
    for i in range(9):
        x=i*m; bar(d,x,H*.05,H,9*S/4*2)
        for sg in(-1,1):
            for cy,r in((.36,.13),(.72,.13)):
                cx=x+sg*m*.27; R=r*H
                for k in range(3):
                    q=R*(1-.3*k); d.arc([cx-q,cy*H-q,cx+q,cy*H+q],k*90,k*90+290,fill=C,width=int(5*S/4*2))
            d.arc([x+sg*m*.25-m*.24,H*.2,x+sg*m*.25+m*.24,H*.9],0,360,fill=C,width=int(5*S/4*2))
        for y in(.54,): d.ellipse([x+m/2-m*.06,H*y-m*.06,x+m/2+m*.06,H*y+m*.06],fill=C)
        d.polygon([(x+m/2,H*.2),(x+m/2+m*.05,H*.28),(x+m/2,H*.36),(x+m/2-m*.05,H*.28)],fill=C)
def barreaux(d,W,H,im):
    hbar(d,W,H*.03,H*.05); hbar(d,W,H*.92,H*.035)
    for i in range(37): bar(d,i*W/36,H*.03,H*.93,H*.026)
    for i in range(5): bar(d,i*W/4,0,H,H*.05)
def horizontal(d,W,H,im):
    for y in(.05,.25,.45,.65,.85): hbar(d,W,H*y,H*(.05 if y<.1 else .03))
    for i in range(5): bar(d,i*W/4,0,H,H*.05)
def verre(d,W,H,im):
    d.rectangle([0,H*.07,W,H*.94],fill=(150,185,180,120)); hbar(d,W,H*.04,H*.05); hbar(d,W,H*.96,H*.05)
    for i in range(5): bar(d,i*W/4,0,H,H*.045)
def deco(d,W,H,im):
    hbar(d,W,H*.04,H*.05); hbar(d,W,H*.93,H*.035)
    for i in range(9):
        x=i*W/8; bar(d,x,0,H,H*.035)
        for k in range(1,5): r=k*H*.1; d.arc([x+W/16-r,H*.93-r*2,x+W/16+r,H*.93],180,360,fill=C,width=int(H*.025))
        bar(d,x+W/16,H*.04,H*.93,H*.02)
def caillebotis(d,W,H,im):
    for i in range(49): bar(d,i*W/48,0,H,H*.035)
    for i in range(7): hbar(d,W,i*H/6,H*.03)
def grillage(d,W,H,im):
    n=48
    for i in range(-n,2*n):
        a=i*W/n; d.line([(a,0),(a+H,H)],fill=C,width=int(H*.014)); d.line([(a+H,0),(a,H)],fill=C,width=int(H*.014))
    hbar(d,W,H*.02,H*.04)
def lances(d,W,H,im):
    hbar(d,W,H*.22,H*.03); hbar(d,W,H*.9,H*.035)
    for i in range(29):
        x=i*W/28; bar(d,x,H*.12,H,H*.026); d.polygon([(x,0),(x+H*.03,H*.09),(x,H*.15),(x-H*.03,H*.09)],fill=C)
def store(stripe):
    def f(d,W,H,im):
        n=40; sc=H*.72
        for i in range(n):
            a,b=i*W/n,(i+1)*W/n; col=(250,248,240,255) if (i%2 and stripe) else (190,190,190,254); d.rectangle([a,0,b,H*.86],fill=col); d.pieslice([a,H*.86-(b-a)*.7,b,H*.86+(b-a)*.7],0,180,fill=col)
        d.rectangle([0,sc-H*.012,W,sc+H*.012],fill=(120,120,120,254))
    return f
def filins(d,W,H,im):
    for y in(.1,.35,.6,.85): hbar(d,W,H*y,H*.02)
def echelle(d,W,H,im):
    d.rectangle([0,0,W,H*.12],fill=C); d.rectangle([0,H*.88,W,H],fill=C)
    for i in range(44): bar(d,(i+.5)*W/44,0,H,H*.075)
ENS=[("BOULANGERIE","PlayfairDisplay",800,"f2e6c8"),("Le Comptoir du Port","Lobster",0,"f4efe2"),("PHARMACIE DE LA PLACE","Montserrat",700,"dff5e4"),("Librairie des Embruns","PlayfairDisplay",600,"f0ead8"),("BRASSERIE DU PHARE","Limelight",0,"f3d58a"),("Chez Madeleine","Pacifico",0,"f7efe0"),("QUINCAILLERIE VIDAL","Oswald",600,"f1c84c"),("PRESSING DU CENTRE","BebasNeue",0,"ffffff"),
("FROMAGERIE","AbrilFatface",0,"f6edd6"),("Coiffure Élodie","GreatVibes",0,"ffffff"),("ÉPICERIE FINE","Cinzel",700,"e8c98c"),("POISSONNERIE","Righteous",0,"cfe8f5"),("CAVE DES TANNEURS","Cinzel",600,"e6cda0"),("Fleurs de Garance","Pacifico",0,"f8d6dc"),("OPTIQUE LUMIÈRE","JosefinSans",600,"ffffff"),("LAVERIE 7 JOURS SUR 7","BebasNeue",0,"9fe0ff"),
("BOUCHERIE MARTEL","PlayfairDisplay",800,"ffffff"),("TABAC · PRESSE","Oswald",600,"ffffff"),("Hôtel de la Lône","Lobster",0,"f4e3b8"),("LES GALERIES","AbrilFatface",0,"f7f2e6"),("CORDONNERIE","JosefinSans",700,"f0d9a8"),("Pizzeria Santa Lucia","Pacifico",0,"fff3da"),("BANQUE DU LITTORAL","Cinzel",700,"f0f0ea"),("AUTO-ÉCOLE DU PARC","Oswald",500,"ffffff"),
("CAFÉ DES CORDIERS","Limelight",0,"f6e2ac"),("PAPETERIE","PlayfairDisplay",700,"ffffff"),("Bar des Voiliers","Righteous",0,"ffd3a0"),("CYCLES ROUVIÈRE","BebasNeue",0,"ffffff"),("PÂTISSERIE LENOIR","AbrilFatface",0,"f7d7b5"),("INSTITUT CAMILLE","Cinzel",500,"ffffff"),("Tapas & Vin","Lobster",0,"ffdf9b"),("ASSURANCES DU SUD","Montserrat",600,"ffffff"),
("PRIMEUR","Righteous",0,"d9f2a8"),("La Table de Noé","GreatVibes",0,"fff6e0"),("DISQUAIRE","BebasNeue",0,"ff9d8a"),("ANTIQUITÉS","Cinzel",700,"e3c68f"),("HÔTEL MARITIME","Limelight",0,"ffffff"),("SUPÉRETTE","Montserrat",800,"ffe26a"),("CINÉMA LE REX","Limelight",0,"ff8f7a"),("AGENCE DU PORT","JosefinSans",600,"ffffff")]
def hexc(h): return tuple(int(h[i:i+2],16) for i in(0,2,4))
def sign(t,font,w,col):
    im=Image.new("RGBA",(2048,256),(*hexc(col),0)); d=ImageDraw.Draw(im); s=190
    while True:
        f=F(font,s,w or None); b=d.textbbox((0,0),t,font=f)
        if b[2]-b[0]<1960 and b[3]-b[1]<205: break
        s-=6
    x,y=1024-(b[0]+b[2])/2,128-(b[1]+b[3])/2; sh=Image.new("RGBA",im.size,(12,10,8,0)); ImageDraw.Draw(sh).text((x+6,y+7),t,font=f,fill=(12,10,8,255)); d=ImageDraw.Draw(im); d.text((x,y),t,font=f,fill=(*hexc(col),255)); return Image.alpha_composite(sh,im).resize((1024,128),Image.LANCZOS)
def blade(i):
    im=Image.new("RGBA",(512,512),(0,0,0,0)); d=ImageDraw.Draw(im); w=(255,255,255,255); T=[("cross",),("CAFÉ","7a2f22"),("TABAC","b8281e"),("BAR","1f3a5a"),("HÔTEL","2a2a30"),("PRESSE","c9a21c"),("PAIN","6b4423"),("OPTIQUE","20606a"),("VIN","5a1a34"),("RESTO","24402c"),("PRESSING","2c5c98"),("CLÉS","8a6a20"),("FLEURS","3f6b3a"),("LIVRES","4a3a60"),("PIZZA","a83a20"),("COIFFEUR","30343c")][i]
    if T[0]=="cross":
        g=(40,190,90,255); d.rounded_rectangle([176,40,336,472],20,fill=g); d.rounded_rectangle([40,176,472,336],20,fill=g); d.rounded_rectangle([206,70,306,442],10,fill=(210,255,225,255)); d.rounded_rectangle([70,206,442,306],10,fill=(210,255,225,255)); d.rectangle([228,90,284,422],fill=g); d.rectangle([90,228,422,284],fill=g)
    else:
        c=hexc(T[1]); 
        if i%3==0: d.ellipse([16,16,496,496],fill=(*c,255),outline=(230,215,180,255),width=16)
        elif i%3==1: d.rounded_rectangle([12,110,500,402],36,fill=(*c,255),outline=(235,230,215,255),width=12)
        else: d.rounded_rectangle([90,10,422,502],24,fill=(*c,255),outline=(235,230,215,255),width=12)
        mw=[400,430,290][i%3]; s=150
        while True:
            f=F(["Oswald","Montserrat","BebasNeue","AbrilFatface"][i%4],s,700); b=d.textbbox((0,0),T[0],font=f)
            if b[2]-b[0]<mw: break
            s-=4
        d.text((256-(b[0]+b[2])/2,256-(b[1]+b[3])/2),T[0],font=f,fill=(250,244,226,255))
        d.rectangle([0,20,40,34],fill=(40,40,44,255)) if i%3==2 else None
    return im.resize((256,256),Image.LANCZOS)
def panneau(i):
    """Signalisation routière et affichage culturel fictif (couche 9, cases 256 px)."""
    im=Image.new("RGBA",(512,512),(0,0,0,0)); d=ImageDraw.Draw(im); R,B,W_=(200,24,32,255),(16,72,160,255),(245,245,245,255)
    if i==0: d.ellipse([20,20,492,492],fill=R); d.rectangle([90,216,422,296],fill=W_)
    elif i==1: d.ellipse([20,20,492,492],fill=R); d.ellipse([70,70,442,442],fill=W_); f=F("Oswald",230,700); d.text((256,250),"30",font=f,fill=(20,20,20,255),anchor="mm")
    elif i==2: d.rounded_rectangle([20,20,492,492],40,fill=B); d.polygon([(256,90),(440,410),(72,410)],fill=W_); d.ellipse([236,180,276,220],fill=(20,20,20,255)); d.line([(256,220),(250,310),(210,390)],fill=(20,20,20,255),width=22); d.line([(250,310),(300,390)],fill=(20,20,20,255),width=22); d.line([(256,240),(310,290)],fill=(20,20,20,255),width=18)
    elif i==3: d.polygon([(256,470),(30,70),(482,70)],fill=R); d.polygon([(256,380),(110,118),(402,118)],fill=W_)
    elif i==4: k=150; d.polygon([(k,16),(512-k,16),(496,k),(496,512-k),(512-k,496),(k,496),(16,512-k),(16,k)],fill=R); d.text((256,256),"STOP",font=F("Oswald",170,700),fill=W_,anchor="mm")
    elif i==5: d.ellipse([20,20,492,492],fill=R); d.ellipse([56,56,456,456],fill=B); d.line([(120,120),(392,392)],fill=R,width=48)
    elif i==6: d.rounded_rectangle([20,20,492,492],40,fill=B); d.text((256,256),"P",font=F("Montserrat",400,700),fill=W_,anchor="mm")
    elif i==7: d.rounded_rectangle([60,20,452,492],30,fill=(18,60,110,255)); d.text((256,170),"M",font=F("Montserrat",300,800),fill=(255,214,64,255),anchor="mm"); d.text((256,410),"MÉTRO",font=F("Oswald",100,600),fill=W_,anchor="mm")
    else:
        A=[("FESTIVAL\nDES QUAIS","du 12 au 20 juillet","0f3b57","ffb347"),("OPÉRA","La Nuit du Phare","5a1024","f1d9a0"),("MARCHÉ\nAUX LIVRES","chaque dimanche","e9dfc8","7a2f22"),("RÉGATES","Port Azur","dfeef2","15507a"),("JAZZ","au Kiosque","1c1c22","f2c14e"),("EXPOSITION","Les Cordiers","c8d2b8","23402c"),("CIRQUE","ce soir 20 h","b83220","fff2cf"),("DON DU SANG","Hôpital Saint-Elme","ffffff","b8161e")][i-8]
        d.rectangle([90,8,422,504],fill=(*hexc(A[2]),255)); c=(*hexc(A[3]),255); rnd=random.Random(i)
        for k in range(5): r=rnd.randint(30,120); x,y=rnd.randint(110,400),rnd.randint(220,430); d.ellipse([max(92,x-r),y-r,min(420,x+r),min(500,y+r)],outline=(*hexc(A[3]),120),width=rnd.randint(4,18))
        s=90
        while max(d.textlength(l,font=F("BebasNeue",s)) for l in A[0].split("\n"))>300: s-=4
        d.multiline_text((256,130),A[0],font=F("BebasNeue",s),fill=c,anchor="mm",align="center"); d.text((256,455),A[1],font=F("JosefinSans",32,600),fill=c,anchor="mm")
    return im.resize((256,256),Image.LANCZOS)
def main():
    L=[]; R=[volutes,barreaux,horizontal,verre,deco,caillebotis,grillage,lances,store(True),store(False),filins,echelle]
    for k in range(3):
        im=Image.new("RGBA",(1024,1024),(235,235,235,0))
        for i in range(4): im.paste(row(R[k*4+i]),(0,i*256))
        L.append(im)
    for k in range(5):
        im=Image.new("RGBA",(1024,1024),(0,0,0,0))
        for i in range(8): im.paste(sign(*ENS[k*8+i]),(0,i*128))
        L.append(im)
    for fn in(blade,panneau):
        im=Image.new("RGBA",(1024,1024),(0,0,0,0))
        for i in range(16): im.paste(fn(i),(i%4*256,i//4*256))
        L.append(im)
    im=Image.new("RGBA",(1024,1024),(0,0,0,0))   # grandes enseignes des lieux nommés
    for i,q in enumerate([("HÉLION","Montserrat",700,"eaf6ff"),("HÔPITAL SAINT-ELME","Montserrat",600,"ffffff"),("CENTRE DE SECOURS","Oswald",700,"ffffff"),("COMMISSARIAT","Oswald",600,"ffffff"),("BANQUE DES ARSENAUX","Cinzel",700,"e9d49a"),("STADE MUNICIPAL","BebasNeue",0,"ffffff"),("LABORATOIRES HÉLION","Montserrat",600,"dff1ff"),("ENTREPÔT 7 · PORT AZUR","Oswald",600,"f4f0e4")]): im.paste(sign(*q),(0,i*128))
    L.append(im)
    while len(L)<12: L.append(Image.new("RGBA",(1024,1024),(128,128,128,0)))
    A=Image.new("RGBA",(4096,3072),(0,0,0,0))
    for i,im in enumerate(L): A.paste(im,(i%4*1024,i//4*1024))
    A.resize((3072,2304),Image.LANCZOS).save(OUT+"/planches.png",optimize=True); A.resize((1400,1050)).save("/tmp/claude-0/s/270480241889/scratchpad/ville/sheets/planches.png")
main()
