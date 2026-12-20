"""Regenerate hero.glb from the original unskinned Noctis II mesh. Requires NumPy."""
import sys
import json,struct,numpy as np
f=open(sys.argv[1],"rb");f.seek(12);size,tag=struct.unpack('<II',f.read(8));d=json.loads(f.read(size));f.read(8);raw=f.read()
def verts(p):
 a=d['accessors'][p['attributes']['POSITION']];b=d['bufferViews'][a['bufferView']]
 return np.frombuffer(raw,'<f4',a['count']*3,b.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,3)
data=bytearray(raw)
def add(a,t):
 i=len(d['bufferViews']);d['bufferViews'].append(dict(buffer=0,byteOffset=len(data),byteLength=a.nbytes))
 data.extend(a.tobytes())
 d['accessors'].append(dict(bufferView=i,componentType=5121 if a.dtype==np.uint8 else 5126,count=len(a),type=t))
 return len(d['accessors'])-1
base=len(d['nodes']);names={};points={}
def joint(name,parent,x,y,z):
 pos=np.array([x,y,z]);names[name]=len(names);points[name]=pos
 if parent:
  d['nodes'][base+names[parent]].setdefault('children',[]).append(base+names[name])
 d['nodes'].append(dict(name=name,translation=(pos-points.get(parent,0)).tolist()))
joint('Hips',None,0,1.04,0)
joint('Spine','Hips',0,1.135,0)
joint('Chest','Spine',0,1.305,0)
joint('Neck','Chest',0,1.633,0)
joint('Head','Neck',0,1.705,0)
for s,label in [(1,'L'),(-1,'R')]:
 joint('Clavicle'+label,'Chest',s*.095,1.565,0)
 joint('Arm'+label,'Clavicle'+label,s*.245,1.555,0)
 joint('Elbow'+label,'Arm'+label,s*.30,1.245,-.04)
 joint('Wrist'+label,'Elbow'+label,s*.308,.983,.024)
 joint('Thigh'+label,'Hips',s*.108,1.015,0)
 joint('Knee'+label,'Thigh'+label,s*.165,.52,-.02)
 joint('Foot'+label,'Knee'+label,s*.214,.125,-.045)
for i in range(7):
 for track,side in [('Mid',0),('Left',1),('Right',-1)]:
  joint(track+str(i),'Chest' if not i else track+str(i-1),side*(.21+.068*i),1.49-i*.22,-.18-i*.028)
d['scenes'][0]['nodes'].append(base)
mat=np.tile(np.eye(4,dtype='f'),(len(names),1,1))
mat[:,3,:3]=-np.array(list(points.values()))
d['skins']=[dict(joints=list(range(base,len(d['nodes']))),skeleton=base,inverseBindMatrices=add(mat,'MAT4'))]
def ramp(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
for i,m in enumerate(d['meshes']):
 d['nodes'][i]['skin']=0
 for p in m['primitives']:
  v=verts(p);x,y,z=v.T
  w=np.zeros((len(v),len(names)),'f')
  def put(k,val):w[:,names[k]]=val
  if i in (0,1):put('Head',1)
  elif i==6:
   u=np.clip((1.49-y)/.22,0,6);f=ramp(1.59,1.435,y)
   put('Chest',1-f)
   wing=ramp(.015,.39+u*.077,np.abs(x))*ramp(1.43,1.27,y)
   for j in range(7):
    b=np.maximum(0,1-np.abs(u-j))*f
    put('Mid'+str(j),b*(1-wing))
    put('Left'+str(j),b*wing*(x>0))
    put('Right'+str(j),b*wing*(x<0))
  elif i in (4,7,8):
   for mask,l in [(x>0,'L'),(x<=0,'R')]:
    if i==4:
     h=ramp(1.085,.915,y);k=ramp(.605,.435,y);a=ramp(.17,.085,y)
     put('Hips',1-h);put('Thigh'+l,mask*(h-k));put('Knee'+l,mask*(k-a));put('Foot'+l,mask*a)
    else:
     a=ramp(.154,.239,np.abs(x))+ramp(1.55,1.40,y)
     a=np.minimum(a,1);e=ramp(1.32,1.17,y)
     c=np.minimum(1-a,ramp(.14,.20,np.abs(x))*(1-a))
     wrist=ramp(1.025,.947,y)
     put('Chest',1-a-c);put('Clavicle'+l,mask*c);put('Arm'+l,mask*(a-e));put('Elbow'+l,mask*(e-wrist));put('Wrist'+l,mask*wrist)
  else:
   a=ramp(1.10,1.23,y);c=ramp(1.23,1.38,y);n=ramp(1.625,1.685,y);h=ramp(1.69,1.745,y)
   put('Hips',1-a);put('Spine',a-c);put('Chest',c-n);put('Neck',n-h);put('Head',h)
  assert np.max(np.abs(w.sum(1)-1))<.0001 and (w>0).sum(1).max()<=4 and w.min()>-.0001
  j=np.argsort(-w)[:,:4];p['attributes']['JOINTS_0']=add(j.astype('uint8'),'VEC4');p['attributes']['WEIGHTS_0']=add(np.take_along_axis(w,j,axis=1),'VEC4')
d['buffers'][0]['byteLength']=len(data)
b=json.dumps(d).encode();b+=b' '*(-len(b)%4)
open(sys.argv[2],'xb').write(struct.pack('<4sIII4s',b'glTF',2,len(data)+len(b)+28,len(b),b'JSON')+b+struct.pack('<I4s',len(data),b'BIN\0')+data)
