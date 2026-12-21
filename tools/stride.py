"""Generate run_track.gd from DeepMimic's humanoid3d_run.txt and humanoid3d.txt.
Run with those two files in the working directory. Requires SciPy and NumPy.
"""
import json,numpy as np
from scipy.spatial.transform import Rotation
frames=np.array(json.load(open("humanoid3d_run.txt"))["Frames"])[:-1]
skel=json.load(open("humanoid3d.txt"))["Skeleton"]["Joints"]
R=[];pos=[]
idx=4
for j in skel:
 p=j['Parent']
 if p<0:
  pos.append(np.zeros((len(frames),3)))
 else:pos.append(pos[p]+R[p].apply([j['Attach'+k] for k in 'XYZ']))
 if j['ID'] in [4,7,10,13]:
  rot=Rotation.from_euler('z',frames[:,idx:idx+1]);idx+=1
 elif j['ID'] in [8,14]:rot=Rotation.identity(len(frames))
 else:
  rot=Rotation.from_quat(frames[:,idx:idx+4],scalar_first=True)
  idx+=4
 R.append(rot if p<0 else R[p]*rot)
from scipy.ndimage import gaussian_filter1d
from pathlib import Path
assert frames.shape==(24,44)
def curve(name,arr,blur=.84):
    data=gaussian_filter1d(arr,blur,axis=0,mode='wrap')
    result='const '+name+'=[\n'
    for row in data:
        result+='\tVector%d('%len(row)+','.join('%.6f'%e for e in row)+'),\n'
    return result+']\n'
# The source is X forward, Y up. Derive a right-side shoulder track, then
# mirror with a half-cycle offset. Keep elbow flexion separate from shoulder twist.
arm=R[6].as_rotvec()
arm_track=np.column_stack((-arm[:,2],arm[:,1],arm[:,0],frames[:,29]))
foot_track=np.column_stack((pos[5][:,0],frames[:,2]+pos[5][:,1],-R[5].as_euler('xyz')[:,2]))
rib=R[1].as_euler('xyz')
body=np.column_stack((frames[:,2],-rib[:,2],rib[:,1],rib[:,0]))
dest=Path(__file__).resolve().parents[1]/'run_track.gd'
dest.write_text('''extends RefCounted
# Derived from DeepMimic, Copyright (c) 2018 Xue Bin Peng.
# The MIT license and dataset links are in THIRD_PARTY.md.
'''+curve('ARM',arm_track,1.05)+curve('ANKLE',foot_track,.75)+curve('BODY',body,1.05)+'''
static func at(track,f):
	var cursor=fposmod(f,24.)
	var i=floori(cursor)
	var a=track[(i+23)%24]
	var b=track[i]
	var c=track[(i+1)%24]
	var d=track[(i+2)%24]
	var u=cursor-i
	return b+.5*u*((c-a)+u*((2.*a-5.*b+4.*c-d)+u*(3.*(b-c)+d-a)))
''')
