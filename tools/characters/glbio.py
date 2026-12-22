import json,struct,numpy as np
CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}
NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
class Glb:
    def __init__(s,path):
        b=open(path,'rb').read()
        if b[:4]==b'glTF':
            n=struct.unpack('<I',b[12:16])[0]; s.j=json.loads(b[20:20+n]); s.bin=b[28+n:]; s.bufs=[s.bin]
        else:
            import os
            s.j=json.loads(b); s.bufs=[open(os.path.join(os.path.dirname(path),x['uri']),'rb').read() for x in s.j['buffers']]
        s.vb={}
        for k,v in enumerate(s.j.get('bufferViews',[])):
            x=v.get('extensions',{}).get('EXT_meshopt_compression')
            if not x: continue
            import meshoptimizer as mo
            src=np.frombuffer(s.bin,np.uint8,x['byteLength'],x.get('byteOffset',0)); n,st=x['count'],x['byteStride']
            if x['mode']=='ATTRIBUTES':
                d=np.asarray(mo.decode_vertex_buffer(n,st,src.tobytes())); raw=np.frombuffer(d.tobytes(),np.uint8).copy(); f=x.get('filter','NONE')
                if f=='EXPONENTIAL':
                    a=np.frombuffer(raw.tobytes(),np.int32); e=a>>24; m=(a<<8)>>8; raw=(m.astype(np.float32)*np.exp2(e.astype(np.float32))).astype(np.float32).tobytes()
                elif f=='QUATERNION':
                    a=np.frombuffer(raw.tobytes(),np.int16).reshape(-1,4).astype(np.int64); sc=(a[:,3]|3)/np.sqrt(2)
                    v3=a[:,:3]/(sc[:,None]*2) if False else a[:,:3]/((a[:,3]|3)[:,None])/np.sqrt(2)
                    w=np.sqrt(np.maximum(0,1-(v3**2).sum(1))); qc=a[:,3]&3; o=np.zeros((len(a),4))
                    for r in range(len(a)):
                        o[r,(qc[r]+1)&3]=v3[r,0]; o[r,(qc[r]+2)&3]=v3[r,1]; o[r,(qc[r]+3)&3]=v3[r,2]; o[r,qc[r]]=w[r]
                    raw=np.round(o*32767).astype(np.int16).tobytes()
                elif f=='OCTAHEDRAL': raise Exception('oct')
                else: raw=raw.tobytes()
            else:
                isz=st; d=np.asarray(mo.decode_index_buffer(n,st,src.tobytes()) if x['mode']=='TRIANGLES' else mo.decode_index_sequence(n,st,src.tobytes())); raw=d.astype(np.uint16 if st==2 else np.uint32).tobytes()
            s.vb[k]=raw
    def acc(s,i):
        a=s.j['accessors'][i]; v=s.j['bufferViews'][a['bufferView']]; dt=np.dtype(CT[a['componentType']]); n=NC[a['type']]
        off=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',dt.itemsize*n)
        if a['bufferView'] in s.vb: buf=s.vb[a['bufferView']]; off=a.get('byteOffset',0)
        else: buf=s.bufs[v.get('buffer',0)]
        if st==dt.itemsize*n: r=np.frombuffer(buf,dt,a['count']*n,off).reshape(-1,n)
        else:
            r=np.stack([np.frombuffer(buf,dt,n,off+k*st) for k in range(a['count'])])
        r=r.astype(np.float64) if (a.get('normalized') or dt==np.float32) else r.astype(np.int64)
        if a.get('normalized'): r=r/np.iinfo(dt).max
        return r
