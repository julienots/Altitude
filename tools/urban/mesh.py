"""Small indexed mesh writer for the street, vehicles and props. Units in metres."""
import struct, json, math
from pathlib import Path
import numpy as np
from math import sin,cos,pi,sqrt
from functools import lru_cache

DEST=Path(__file__).resolve().parents[2]/'city'
@lru_cache(None)
def rgb(code):
    return tuple(bytes.fromhex(code))+(255,)
def normal(a,b,c):
    x,y,z=b[0]-a[0],b[1]-a[1],b[2]-a[2]
    i,j,k=c[0]-a[0],c[1]-a[1],c[2]-a[2]
    l,m,n=y*k-z*j,z*i-x*k,x*j-y*i
    r=1/max(.0000001,sqrt(l*l+m*m+n*n))
    return l*r,m*r,n*r

class Mesh:
    def __init__(self):
        self.xyz=[];self.norm=[];self.col=[];self.uv=[];self.props=[];self.idx=[]
    def quad(self,a,b,c,d,col,kind=0,param=0,w=1,h=1):
        base=len(self.xyz)
        self.xyz.extend((a,b,c,d))
        self.norm.extend([normal(a,b,c)]*4)
        self.col.extend([rgb(col)]*4)
        self.uv.extend([(0,0),(w,0),(w,h),(0,h)])
        self.props.extend([(kind,param)]*4)
        self.idx.extend([base,base+1,base+2,base,base+2,base+3])
    def box(self,x,y,z,w,h,d,col,kind=0,param=0,bottom=True):
        l=x-w*.5;r=x+w*.5;b=y-h*.5;t=y+h*.5;f=z+d*.5;k=z-d*.5
        a=(l,b,f);c=(r,b,f);e=(r,t,f);g=(l,t,f)
        j=(l,b,k);m=(r,b,k);n=(r,t,k);o=(l,t,k)
        self.quad(a,c,e,g,col,kind,param)
        self.quad(c,m,n,e,col,kind,param)
        self.quad(m,j,o,n,col,kind,param)
        self.quad(j,a,g,o,col,kind,param)
        self.quad(g,e,n,o,col,kind,param)
        if bottom:self.quad(j,m,c,a,col,kind,param)
    def rod(self,a,b,r,col,n=7,r2=None,kind=0,param=0):
        v=np.subtract(b,a);v=v/np.linalg.norm(v)
        side=np.cross(v,(0,1,0) if abs(v[1])<.9 else (1,0,0));side/=np.linalg.norm(side)
        front=np.cross(v,side)
        if r2 is None:r2=r
        ring=[front*cos(2*pi*i/n)+side*sin(2*pi*i/n) for i in range(n)]
        for i,k in enumerate(ring):
            l=ring[i-1]
            self.quad(tuple(a+k*r),tuple(a+l*r),tuple(b+l*r2),tuple(b+k*r2),col,kind,param)
    def wall(self,x,z,y,w,h,dx,dz,col,kind=0,param=0,u=1,v=1):
        ax=dz*w*.5;az=-dx*w*.5
        self.quad((x-ax,y,z-az),(x+ax,y,z+az),(x+ax,y+h,z+az),(x-ax,y+h,z-az),col,kind,param,u,v)
    def top(self,x,y,z,w,d,col,kind=0,param=0):
        self.quad((x-w/2,y,z+d/2),(x+w/2,y,z+d/2),(x+w/2,y,z-d/2),(x-w/2,y,z-d/2),col,kind,param)

class Asset:
    def __init__(self):
        self.buf=bytearray();self.views=[];self.access=[];self.meshes=[];self.nodes=[]
    def add(self,data,kind,dtype):
        while len(self.buf)%4:self.buf.append(0)
        a=np.array(data,dtype)
        self.views.append(dict(buffer=0,byteOffset=len(self.buf),byteLength=a.nbytes))
        self.buf.extend(a.tobytes())
        att=dict(bufferView=len(self.views)-1,componentType={'<u4':5125,'<f4':5126,'u1':5121}[dtype],type=kind,count=len(a))
        if dtype=='u1':att['normalized']=True
        if kind=='VEC3':
            att['min']=a.min(0).tolist();att['max']=a.max(0).tolist()
        self.access.append(att)
        return len(self.access)-1
    def push(self,name,m):
        attr=dict(POSITION=self.add(m.xyz,'VEC3','<f4'),NORMAL=self.add(m.norm,'VEC3','<f4'),
            TEXCOORD_0=self.add(m.uv,'VEC2','<f4'),TEXCOORD_1=self.add(m.props,'VEC2','<f4'),
            COLOR_0=self.add(m.col,'VEC4','u1'))
        self.nodes.append(dict(name=name,mesh=len(self.meshes)))
        self.meshes.append(dict(name=name,primitives=[dict(attributes=attr,indices=self.add(m.idx,'SCALAR','<u4'),material=0)]))
    def save(self,name):
        d=dict(asset=dict(version='2.0',generator='Altitude urban kit'),buffers=[dict(byteLength=len(self.buf))],bufferViews=self.views,accessors=self.access,
          materials=[dict(name='Street',doubleSided=True)],meshes=self.meshes,nodes=self.nodes,scene=0,scenes=[dict(nodes=list(range(len(self.nodes))))])
        text=json.dumps(d).encode();text+=b' '*(-len(text)%4)
        out=DEST/(name+'.glb')
        out.write_bytes(struct.pack('<4sIII4s',b'glTF',2,len(self.buf)+len(text)+28,len(text),b'JSON')+text+struct.pack('<I4s',len(self.buf),b'BIN\0')+self.buf)
        print(name,len(self.meshes),'meshes',sum(a['count'] for a in self.access if a['type']=='SCALAR')//3,'triangles',out.stat().st_size)
