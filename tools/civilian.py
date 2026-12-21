"""Generate civilian.glb, using MakeHuman's CC0 hm08 base.obj and Noctis's articulated hands.
Run from project root with Python and NumPy: python tools/civilian.py path/to/base.obj
"""
import sys,struct,json
from pathlib import Path
import numpy as np
from math import sin,cos,pi
from collections import defaultdict
rng=np.random.default_rng(411)
fil=open('hero.glb','rb')
fil.seek(12)
size,tag=struct.unpack('<II',fil.read(8))
src=json.loads(fil.read(size))
fil.read(8)
raw=fil.read()
def read(a):
    t=src['accessors'][a]
    v=src['bufferViews'][t['bufferView']]
    shape={'VEC3':3,'VEC4':4,'SCALAR':1,'MAT4':16}[t['type']]
    dtype={5121:'u1',5123:'<u2',5125:'<u4',5126:'<f4'}[t['componentType']]
    return np.frombuffer(raw,dtype,count=t['count']*shape,offset=v.get('byteOffset',0)+t.get('byteOffset',0)).reshape(-1,shape)
joints=src['nodes'][9:]
bone={n['name']:i for i,n in enumerate(joints)}
for n in joints:
    if 'children' in n:n['children']=[k-8 for k in n['children']]
def rgb(c):
    return np.array([int(c[i:i+2],16)/255 for i in [0,2,4]])**2.2
def smooth(a,b,t):
    t=np.clip((t-a)/(b-a),0.,1.)
    return t*t*(3-2*t)
parts=[]
def piece(v,f,color,group):
    v=np.asarray(v,float); f=np.array(f,dtype='i').reshape(-1,3)
    c=np.broadcast_to(rgb(color) if isinstance(color,str) else color,v.shape).copy()
    x,y,z=v.T
    weights=np.zeros((len(v),len(joints)))
    def put(key,val):weights[:,bone[key]]=val
    if group=='body':
        a=smooth(1.09,1.235,y);b=smooth(1.235,1.39,y)
        put('Hips',1-a);put('Spine',a-b);put('Chest',b)
    elif group=='face':
        a=smooth(1.58,1.648,y);b=smooth(1.65,1.704,y)
        put('Chest',1-a);put('Neck',a-b);put('Head',b)
    elif group=='hands':
        for s,key in [(1,'L'),(-1,'R')]:
            put('Wrist'+key,(s*x>0))
    elif group.startswith('denim'):
        k=group[-1];hip=smooth(.952,1.10,y);knee=1-smooth(.425,.61,y)
        put('Hips',hip);put('Thigh'+k,1-hip-knee);put('Knee'+k,knee)
    elif group.startswith('sleeve'):
        k=group[-1];el=1-smooth(1.15,1.325,y);sh=smooth(1.535,1.63,y)*.74
        put('Arm'+k,1-sh-el);put('Elbow'+k,el);put('Clavicle'+k,sh)
    else:put(group,1.)
    indices=np.argsort(-weights)[:,:4]
    parts.append((v,f,c,indices,np.take_along_axis(weights,indices,axis=1)))
def strip(m,n,wrap=True):
    triangles=[]
    for j in range(m-1):
        for i in range(n if wrap else n-1):
            a=j*n+i;b=j*n+(i+1)%n
            triangles.extend([[a,b,a+n],[b,b+n,a+n]])
    return triangles
def loft(profile,c,g,n=28,wrinkle=0.,gap=0.,phase=0.):
    v=[];colors=[]
    for k,(y,x,z,w,d) in enumerate(profile):
        for i in range(n):
            a=gap+(2*pi-2*gap)*i/(n-int(gap>0))
            r=wrinkle*(.57*sin(5*a+55*y+phase)+.35*sin(9*a+3*y)+.65*cos(88*y+3*a+phase))
            v.append([x+(w+r)*sin(a),y+wrinkle*.9*sin(a*3+12*y),z+(d+r)*cos(a)])
            col=c if isinstance(c,str) else c[k]
            colors.append(rgb(col)*(1+.05*sin(6*a+phase)+.048*sin(87*y+phase+a)+r*15))
    piece(v,strip(len(profile),n,gap==0),colors,g)
def ball(center,scale,c,g,n=16):
    x,y,z=center;a,b,d=scale
    loft([(y+b*sin(t),x,z,max(.00005,a*cos(t)),max(.00005,d*cos(t))) for t in np.linspace(-pi/2,pi/2,11)],c,g,n)
def tube(coords,width,color,group,n=6):
    pts=np.array(coords); v=[]
    for p,d in zip(pts,np.gradient(pts,axis=0)):
        d=d/max(np.linalg.norm(d),.0000001)
        k=np.cross(d,[0,0,1] if abs(d[2])<.9 else [1,0,0])
        k=k/max(np.linalg.norm(k),1e-8)
        l=np.cross(d,k)
        for t in np.arange(n)*2*pi/n:v.append(p+width*(k*np.cos(t)+l*np.sin(t)))
    piece(v,strip(len(pts),n),color,group)
# Crop to the visible head and neck. Broaden the chin and deepen the brow.
obj=[];faces=[];body=False
for line in open(sys.argv[1]):
    t=line.split()
    if not t:continue
    if t[0]=='v':obj.append([float(c) for c in t[1:4]])
    if t[0]=='g':body=t[1]=='body'
    if t[0]=='f' and body:
        q=[int(k.split('/')[0])-1 for k in t[1:]]
        if min(obj[i][1] for i in q)>5.54 and max(abs(obj[i][0]) for i in q)<.96:
            faces.extend([[q[0],q[i-1],q[i]] for i in range(2,len(q))])
ind,inv=np.unique(faces,return_inverse=True)
x,y,z=np.array(obj)[ind].T
def human(x,y,z):
    return [x*.109*(1+.18*smooth(7.1,6.3,y)),1.705+.105*(y-6.64),.106*(z-.33)]
skin='c88e6c'
col=np.tile(rgb(skin),(len(y),1))
lips=smooth(.09,.03,abs(y-6.525))*smooth(.32,.13,abs(x))*smooth(1.3,1.42,z)
beard=smooth(6.88,6.42,y+.5*(.25-abs(x)))*smooth(.28,.65,z)
shadow=smooth(.18,.06,abs(y-7.29))*smooth(.23,.04,abs(abs(x)-.306))*smooth(.9,1.22,z)
col*=1.-beard[:,None]*.34-shadow[:,None]*.34
col+=lips[:,None]*(rgb('8d443a')-col)
# Keep the scalp inside the hairstyle even after vertex quantization.
head=np.column_stack(human(x,y,z))
a=np.arctan2(head[:,0],head[:,2]-.021)
fade=smooth(7.33+.54*np.cos(a),7.61+.56*np.cos(a),y)
head[:,0]*=1.-.14*fade
head[:,2]=.021+(head[:,2]-.021)*(1.-.12*fade)
col+=fade[:,None]*(rgb('271f1d')-col)
piece(head,inv.reshape(-1,3),col,'face')
for s in [-1,1]:
    ball(human(.308*s,7.284,1.246),(.0161,.0161,.0185),'dbccc0','Head')
    ball(human(.306*s,7.287,1.412),(.0061,.0063,.0019),'302019','Head',12)
    ball(human(.302*s,7.293,1.429),(.0032,.0033,.0009),'120e09','Head',10)
    brow=[human(s*x,y,z) for x,y,z in [(.133,7.446,1.514),(.22,7.457,1.488),(.34,7.489,1.45),(.45,7.484,1.39),(.54,7.42,1.305)]]
    tube(brow,.0043,'362421','Head')
    tube([human(s*x,y,z) for x,y,z in [(.15,7.40,1.48),(.29,7.456,1.47),(.43,7.45,1.406),(.51,7.423,1.344)]],.0025,'523229','Head')
# Textured crop, tapered at the temples and nape.
def hair(a,u):
    line=7.20+.57*cos(a)+.043*cos(2*a)+.038*sin(7*a)
    l=np.arcsin(np.clip((line-7.35)/1.34,-.99,.9))
    ang=l+u*(pi/2-l)
    r=cos(ang)
    return np.array([.092*r*sin(a)+.004*u,1.776+.134*sin(ang),.021+.121*r*cos(a)+.003*u])
v=[];cc=[]
for j in range(16):
    for i in range(56):
        v.append(hair(2*pi*i/56,j/15));cc.append(rgb('251c1a')*(1+.27*cos(i*101+j*.49)))
piece(v,strip(16,56),cc,'Head')
for i in range(200):
    a=rng.uniform(-pi,pi);u=rng.uniform(.02,.85)
    v=[];shade=rng.choice(['251914','32231c','251c17','402d20','231b18'])
    for j in range(6):
        w=j/5
        for k in range(5):
            p=hair(a+.46*w+.19*(k-2)*.5*(1.-.86*w),min(.994,u+.28*w))
            axis=(p-[0,1.78,.023]);axis/=np.linalg.norm(axis)
            v.append(p+axis*(.0006+.007*(1.-abs(k-2)/2)*sin(pi*w)))
    piece(v,strip(6,5,False),shade,'Head')
# Waist, straight-cut indigo jeans, canvas trainers with layered soles.
loft([(.893,0,0,.031,.042),(.935,0,0,.148,.096),(.954,0,0,.176,.109),(1.035,0,0,.171,.112),(1.118,0,0,.162,.108)],'263449','Hips',36)
for s,key in [(1,'L'),(-1,'R')]:
    leg=[(.145,.213,-.04,.061,.064),(.158,.21,-.04,.067,.067),(.178,.208,-.038,.059,.059),(.203,.206,-.04,.064,.067),(.24,.205,-.038,.059,.06),(.325,.188,-.037,.067,.076),(.42,.178,-.03,.076,.085),(.482,.171,-.02,.068,.074),(.516,.165,-.014,.078,.084),(.545,.16,-.016,.079,.077),(.573,.158,-.013,.071,.074),(.61,.156,-.012,.077,.081),(.719,.14,0,.084,.093),(.823,.123,.003,.091,.102),(.93,.103,.001,.097,.113),(1.044,.092,0,.094,.108)]
    loft([(y,s*x,z,w,d) for y,x,z,w,d in leg],'2e4055','denim'+key,28,.004,0.,s*.63)
    tube([(s*(x+w),y,z) for y,x,z,w,d in leg],.0018,'425169','denim'+key)
    # Shoes with contrast laces, heel counter and tongue.
    shoe='Foot'+key
    loft([(y,s*.214,z,w,d) for y,z,w,d in [(0,.001,.042,.098),(.008,.002,.058,.119),(.029,.002,.062,.123),(.037,.002,.06,.122),(.043,.002,.059,.118)]],['5a4f3e','aca49a','ece4d7','e9e3da','b7a99a'],shoe,28)
    loft([(y,s*.214,z,w,d) for y,z,w,d in [(.035,.002,.059,.118),(.05,.002,.06,.119),(.072,.001,.057,.116),(.083,-.008,.055,.103),(.109,-.03,.054,.084),(.145,-.046,.055,.06),(.178,-.046,.051,.056),(.181,-.046,.038,.045)]],['deddd6','ebe7dd','e8e4da','c5c6c1','e5e3d8','ecebdf','283b4c','253642'],shoe,32)
    for k in range(4):
        tube([(s*.214+a,.089+.011*k-.009*abs(a)/.025,.089-.017*k) for a in [-.028,0.,.028]],.0033,'fff9ef',shoe)
    tube([(s*.272,.048,-.075),(s*.274,.083,-.037),(s*.27,.096,-.004)],.009,'844124',shoe)
# Light jersey, layered jacket, welt pockets and cuff ribbing.
loft([(.998,0,0,.166,.101),(1.05,0,0,.164,.115),(1.22,0,0,.149,.109),(1.34,0,0,.176,.114),(1.48,0,0,.2,.13),(1.552,0,0,.15,.104),(1.606,0,0,.086,.084),(1.608,0,0,.07,.07)],'dedbd2','body',40,.002)
outer='904028';trim='5c2a22'
coat=[(1.027,.179,.13),(1.046,.183,.131),(1.092,.181,.129),(1.106,.193,.142),(1.145,.187,.134),(1.19,.18,.13),(1.26,.181,.134),(1.36,.196,.137),(1.476,.217,.153),(1.524,.233,.136),(1.564,.235,.122),(1.609,.158,.096),(1.616,.111,.094),(1.635,.103,.089),(1.634,.094,.086)]
loft([(y,0,-.013,w,d) for y,w,d in coat],[trim]*3+[outer]*9+[trim]*3,'body',52,.0032,.357)
for s,key in [(1,'L'),(-1,'R')]:
    tube([(s*w*sin(.357),y,d*cos(.357)-.013) for y,w,d in coat],.0054,'3e2622','body')
    tube([(s*w*sin(.357),y,d*cos(.357)-.007) for y,w,d in coat[:-1]],.0019,'c5a986','body')
    tube([(s*.10,1.136,.108),(s*.14,1.19,.076),(s*.169,1.26,.045)],.008,'562b23','body')
    tube([(s*.097,1.512,.131),(s*.153,1.503,.105),(s*.191,1.493,.07)],.0024,'b16342','body')
    sleeve=[(.977,.308,.023,.042),(.986,.308,.023,.051),(1.035,.307,.014,.052),(1.048,.305,.011,.062),(1.084,.305,.004,.058),(1.113,.305,-.011,.069),(1.162,.301,-.02,.072),(1.203,.301,-.031,.066),(1.227,.30,-.032,.073),(1.248,.299,-.031,.067),(1.267,.295,-.03,.075),(1.292,.29,-.029,.073),(1.343,.281,-.025,.076),(1.434,.262,-.008,.087),(1.501,.25,-.006,.095),(1.55,.238,-.005,.091),(1.582,.221,-.006,.072),(1.6,.207,-.005,.042),(1.605,.211,-.01,.012),(1.606,.21,-.01,.001)]
    loft([(y,s*x,z,r,r*1.04) for y,x,z,r in sleeve],[trim]*3+[outer]*(len(sleeve)-3),'sleeve'+key,26,.0047,0.,s*.9)
    tube([(s*(x+r),y,z) for y,x,z,r in sleeve[4:-2]],.002,'693624','sleeve'+key)
# Match the supplied hands, with a relaxed inward curl.
for part in src['meshes'][8]['primitives']:
    pos=read(part['attributes']['POSITION']).copy()
    pos[:,0]-=np.sign(pos[:,0])*.028*smooth(.90,.80,pos[:,1])
    piece(pos,read(part['indices']).reshape(-1,3),skin,'hands')
# One skinned mesh and one material. Bone list and inverse bind transforms
# match Noctis exactly, so swapping the suit preserves the active pose.
buf=bytearray();views=[];accessors=[]
def store(data,kind,component):
    while len(buf)%4:buf.append(0)
    views.append(dict(buffer=0,byteOffset=len(buf),byteLength=data.nbytes))
    buf.extend(data.tobytes())
    accessors.append(dict(bufferView=len(views)-1,componentType=component,count=len(data),type=kind))
    return len(accessors)-1
v=np.concatenate([p[0] for p in parts])
# The hero's visor is centred at 1.826 m. Keep the civilian eyes at that
# height so the transition to the visor does not change the skull position.
v[:,1]+=.049*smooth(1.59,1.694,v[:,1])*smooth(.176,.102,np.abs(v[:,0]))
f=[];offset=0
for points,faces,*_ in parts:f.append(faces+offset);offset+=len(points)
f=np.concatenate(f)
normals=np.zeros_like(v)
ns=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]])
for k in range(3):np.add.at(normals,f[:,k],ns)
normals/=np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),1e-10)
normals[np.linalg.norm(normals,axis=1)<.01]=[0.,1.,0.]
attr=dict(POSITION=store(v.astype('<f4'),'VEC3',5126),NORMAL=store(normals.astype('<f4'),'VEC3',5126))
accessors[0].update(min=v.min(axis=0).tolist(),max=v.max(axis=0).tolist())
for i,n,t,c,k in [(2,'COLOR_0','<f4',5126,'VEC3'),(3,'JOINTS_0','u1',5121,'VEC4'),(4,'WEIGHTS_0','<f4',5126,'VEC4')]:
    attr[n]=store(np.concatenate([p[i] for p in parts]).astype(t),k,c)
indices=store(f.reshape(-1).astype('<u4'),'SCALAR',5125)
bind=store(read(src['skins'][0]['inverseBindMatrices']),'MAT4',5126)
d=dict(asset=dict(version='2.0',generator='Altitude / sculpted cloth and civilian assembly'),buffers=[dict(byteLength=len(buf))],bufferViews=views,accessors=accessors,
    materials=[dict(name='Cotton',doubleSided=True,pbrMetallicRoughness=dict(metallicFactor=0,roughnessFactor=.79))],
    meshes=[dict(name='Civil',primitives=[dict(attributes=attr,indices=indices,material=0)])],nodes=[dict(mesh=0,name='Civil',skin=0)]+joints,
    skins=[dict(joints=list(range(1,1+len(joints))),skeleton=1,inverseBindMatrices=bind)],scene=0,scenes=[dict(nodes=[0,1])])
b=json.dumps(d).encode();b+=b' '*(-len(b)%4)
print('Civil:',len(v),'vertices,',len(f),'triangles')
Path('civilian.glb').write_bytes(struct.pack('<4sIII4s',b'glTF',2,len(buf)+len(b)+28,len(b),b'JSON')+b+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
