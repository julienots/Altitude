import numpy as np
def frame(e,s):
    p=np.array([np.interp(s,e.s,e.pts[:,0]),np.interp(s,e.s,e.pts[:,1])]).T
    a=np.array([np.interp(np.clip(np.asarray(s)-1,0,e.len),e.s,e.pts[:,k]) for k in(0,1)]).T; b=np.array([np.interp(np.clip(np.asarray(s)+1,0,e.len),e.s,e.pts[:,k]) for k in(0,1)]).T
    t=b-a; t/=np.linalg.norm(t,axis=-1,keepdims=True); return p,t,np.stack([-t[...,1],t[...,0]],-1)
