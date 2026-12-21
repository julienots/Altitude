"""Generate car bodies, street furniture, street trees and articulated crowd LOD."""
from mesh import *
from random import Random
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
import fast_simplification as simplify
rng=Random(3179)
pack=Asset()
dark='272e35'; black='14191d'; chrome='9caaaf'
# Vehicles face positive Z. Closed lofts give the fenders and roof a curved silhouette.
def vehicle(name,suv,taxi):
    m=Mesh();body='fafafa';height=.19*suv
    def loft(sections,profile,kind,col):
        prev=None
        for z,w,b,t in sections:
            loop=[(w*x,b+y*(t-b),z) for x,y in profile]
            if prev:
                for j in range(len(loop)):m.quad(prev[j-1],prev[j],loop[j],loop[j-1],col,kind)
            else:
                for j in range(1,len(loop)-1):m.quad(prev0:=loop[0],loop[j+1],loop[j],prev0,col,kind)
            prev=loop
        for j in range(1,len(loop)-1):m.quad(loop[0],loop[j],loop[j+1],loop[0],col,kind)
    # Counterclockwise looking towards the rear of the car.
    cross=[(-.86,0),(.86,0),(.965,.15),(1,.57),(.976,.86),(.84,.966),(0,1),(-.84,.966),(-.976,.86),(-1,.57),(-.965,.15)]
    loft([(-2.245,.699,.303,.79+height),(-2.156,.835,.183,.915+height),(-1.72,.912,.167,.956+height),(-1.34,.936,.161,.989+height),(.95,.927,.155,.922+height),(1.54,.93,.153,.90+height),(2.09,.86,.197,.778+height),(2.218,.71,.265,.671+height)],cross,1,body)
    low=.840+height;top=1.462+height
    back=-1.98 if suv else -1.644
    rear=-1.657 if suv else -.96
    loft([(back,.74,low-.042,low+.087),(rear,.829,low,top-.073),(rear+.249,.838,low,top),(.272,.821,low,top-.017),(1.04,.795,low-.047,low+.083)],[(-1,0),(1,0),(.885,.91),(.786,.985),(.0,1.),(-.786,.985),(-.885,.91)],2,'244055')
    loft([(rear-.04,.655,top-.11,top-.064),(rear+.21,.724,top-.054,top+.018),(.208,.703,top-.068,top+.003),(.323,.641,top-.073,top-.046)],cross,1,body)
    # Side glazing edges, pillars, mirrors and narrow panel lines.
    for s in [-1,1]:
        m.box(s*.903,.547,0,.033,.026,2.14,'67707a',3)
        m.box(s*.888,.219,0,.094,.093,2.15,black)
        m.rod((s*.832,low+.017,.996),(s*.706,top-.051,.271),.046,body,5,kind=1)
        m.rod((s*.817,low+.004,back+.049),(s*.689,top-.074,rear+.035),.076,body,5,kind=1)
        m.rod((s*.838,low,-.32),(s*.74,top-.042,-.30),.061,black,4)
        m.box(s*.918,.562,-.29,.024,.626,.015,dark)
        for z in [.0,-.941]:
            m.box(s*.921,.756+height*.62,z,.039,.037,.184,chrome,3)
        m.box(s*.929,.931+height,.681,.237,.095,.152,body,1)
        m.box(s*.97,.93+height,.599,.15,.062,.025,dark)
        for z in [-1.396,1.405]:
            # Alloy wheel face and tyre shoulder.
            for j in range(16):
                def spot(q,r,offset):
                    a=q*pi/8
                    return (s*offset,.343+cos(a)*r,z+sin(a)*r)
                a=spot(j,.352,.967);b=spot(j+1,.352,.967)
                m.quad(a,b,spot(j+1,.352,.736),spot(j,.352,.736),black,7)
                m.quad(a,spot(j,.306,.983),spot(j+1,.306,.983),b,'212327',7)
            m.wall(s*.984,z,.037,.612,.612,s,0,'373b40',6,1 if s>0 else -1)
        # Recessed red tail strips and headlamps.
        m.box(s*.56,.725+height, -2.202,.468,.12,.09,'820d0c',4)
        m.box(s*.59,.748+height, -2.251,.344,.024,.016,'ff3524',4)
        m.box(s*.54,.612+height,2.173,.413,.122,.089,'334557',2)
        m.box(s*.54,.64+height,2.224,.366,.038,.033,'e5f4fa',5)
        m.box(s*.69,.345,2.192,.166,.076,.045,dark)
        if suv:m.box(s*.593,top+.037,-.641,.052,.059,1.73,chrome,3)
    m.box(0,.456+height*.6,2.203,.853,.23+height*.5,.091,black)
    for i in range(4):m.box(0,.391+.052*i+height*.6,2.253,.846,.012,.014,'697682',3)
    for z in [-2.269,2.277]:
        m.box(0,.417+height*.6,z,.43,.115,.023,'eee9d9')
        m.box(0,.425+height*.6,z+(.014 if z>0 else -.014),.29,.036,.007,'393c3e')
    m.box(0,.775+height,-2.253,.08,.063,.02,chrome,3)
    if taxi:
        m.box(0,top+.123,-.343,.571,.214,.24,'f1bc2c',5)
        for s in [-1,1]:
            for i in range(9):m.box(s*.942,.656,i*.19-.76,.013,.073,.19,black if i%2 else 'fff4bd')
    m.top(0,.023,0,2.39,5.51,'17181a',8)
    pack.push(name,m)
vehicle('Sedan',False,False);vehicle('Crossover',True,False);vehicle('Cab',False,True)

def streetlight():
    m=Mesh()
    m.rod((0,0,0),(0,7.53,0),.098,dark,7,.056)
    m.rod((0,7.40,0),(0,7.88,1.55),.061,dark)
    m.box(0,7.872,1.68,.37,.141,1.16,dark)
    m.box(0,7.80,1.72,.304,.028,.91,'eee4cf',6)
    m.box(0,.23,0,.276,.46,.276,dark)
    m.box(.071,4.87,0,.776,1.66,.081,'27515b')
    m.wall(.071,.044,4.17,.758,1.46,0,1,'ffffff',3,24)
    pack.push('Lamp',m)
    m=Mesh()
    m.rod((0,0,0),(0,3.8,0),.072,dark)
    m.box(0,.227,0,.248,.456,.248,dark)
    m.box(0,3.245,.0,.474,1.382,.344,'b68a38')
    m.box(0,3.245,.173,.407,1.334,.11,'1b2326')
    for j,c in enumerate(('ef2410','ffad0b','50ef91')):
        y=3.67-j*.423
        m.box(0,y+.159,.294,.396,.061,.291,'202b2f')
        m.wall(0,.239,y-.136,.273,.273,0,1,c,7,j)
    m.box(0,1.05,.081,.132,.231,.105,'df992a')
    pack.push('Signal',m)
    m=Mesh()
    for s in [-.727,.727]:
        m.box(s,.222,0,.098,.44,.49,dark)
        m.box(s,.637,-.206,.062,.56,.052,dark)
    for j in range(4):
        m.box(0,.463,j*.117-.185,1.835,.061,.099,'99562e')
        if j:m.box(0,.47+j*.129,-.183,1.835,.097,.063,'945231')
    pack.push('Bench',m)
    m=Mesh()
    m.box(0,.49,0,.55,.98,.475,'274448')
    m.box(0,.96,0,.574,.158,.509,'1c2b32')
    m.box(0,.82,.238,.392,.132,.011,black)
    m.top(0,1.043,0,.439,.267,'374954')
    pack.push('Bin',m)
streetlight()

def tree(index):
    m=Mesh()
    m.box(0,.017,0,1.73,.049,1.73,'52534a',8)
    m.top(0,.044,0,1.59,1.59,'382a1b')
    m.rod((0,.042,0),(.084,3.35,.04),.146,'594c37',7,.076)
    for j in range(7):
        a=j*2.39;dx,dz=cos(a),sin(a);y=2.2+j*.24
        m.rod((.047,y,0),(dx*1.16,y+1.23,dz*1.16),.068,'59432c',5,.021)
    # Crossed cutout clusters with a gently wind-driven canopy.
    for j in range(61):
        a=rng.random()*pi*2;v=rng.uniform(-1,1);rad=(1-v*v)**.5*rng.uniform(.36,1.98)
        x=rad*cos(a);z=rad*sin(a);y=4.75+v*1.61
        color=rng.choice((['506428','7e922c','344d1d','89963c'] if index==0 else ['506937','31532c','395723','668347']) if v>-.39 else ['243e19','354923'])
        size=rng.uniform(.92,1.78)
        m.wall(x,z,y-size*.5,size,size,cos(a),sin(a),color,9,rng.randint(0,3))
    pack.push('Tree'+str(index),m)
tree(0);tree(1)
# Preserve the rig's anatomical tags for GPU-driven crowds and bake a
# lightweight copy of the civilian. Only the hero uses the full-cost rig.
def walkers():
    f=open(DEST.parent/'civilian.glb','rb');f.seek(12)
    n=struct.unpack('<I',f.read(4))[0];f.read(4);doc=json.loads(f.read(n));f.read(8);raw=f.read()
    def read(attr,dtype,width):
        a=doc['accessors'][attr];v=doc['bufferViews'][a['bufferView']]
        return np.frombuffer(raw,dtype,count=a['count']*width,offset=v.get('byteOffset',0)).reshape(-1,width)
    part=doc['meshes'][0]['primitives'][0];attr=part['attributes']
    v=read(attr['POSITION'],'<f4',3)
    c=read(attr['COLOR_0'],'<f4',3)
    p=read(attr['TEXCOORD_1'],'<f4',2)[:,1]
    faces=read(part['indices'],'<u4',1).reshape(-1,3)
    for budget,name in [(3220,'Person'),(790,'Far')]:
        points,indices=simplify.simplify(v.astype('float64'),faces.astype('int32'),target_count=budget)
        m=Mesh();m.xyz=points;m.idx=indices.flatten()
        # A decimated thigh can be closer to a hand than to its original
        # vertices. Transfer tags from connected surfaces before sampling colour.
        _,k=cKDTree(v).query(points)
        edges=coo_matrix((np.ones(indices.size),(indices.flatten(),np.roll(indices,1,axis=1).flatten())),shape=(len(k),len(k)))
        count,group=connected_components(edges,directed=False)
        arm=p[k]==1
        members=np.bincount(group)
        is_arm=(np.bincount(group,weights=arm)>members*.5)[group]
        for tag in [True,False]:
            wrong=(arm!=is_arm)&(is_arm==tag)
            source=np.where((p==1)==tag)[0]
            k[wrong]=source[cKDTree(v[source]).query(points[wrong])[1]]
        m.col=np.column_stack((np.clip(np.power(c[k],.50)*255,0,255),np.full(len(k),255))).astype('u1')
        normals=np.zeros_like(points)
        tri=points[indices];n=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
        for i in range(3):np.add.at(normals,indices[:,i],n)
        m.norm=normals/np.maximum(np.linalg.norm(normals,axis=1,keepdims=True),.000001)
        m.norm[np.linalg.norm(m.norm,axis=1)<.25]=[0,1,0]
        m.uv=np.column_stack((points[:,0],points[:,1]))
        category=np.where((p[k]==0)&(points[:,1]<1.07),2.,p[k])
        m.props=np.column_stack((category,points[:,2]))
        pack.push(name,m)
walkers()
pack.save('kit')
