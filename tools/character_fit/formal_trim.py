"""Independent accessories on the selected static outfit. Work in mm, export in m."""
from pathlib import Path
from collections import defaultdict
import json
import numpy as np
import trimesh as tm
from scipy.spatial import ConvexHull
from trimesh.visual.material import PBRMaterial

root=Path(__file__).resolve().parents[2]
out=root/'docs/design/character_fit/evidence'
work=root/'artifacts/figure_fit/formal-trim'
work.mkdir(exist_ok=True,parents=True)
parts=defaultdict(list)
palette=dict(shirt='eee0c6',trouser='665e5b',coat='394252',satin='505970',silk='532936',
             pleat='341f2a',brass='c69451',light='ffda87',horn='382d2b',thread='967054',
             ivory='ffedce',shade='c6b499',welt='283144',leather='392c2b',ink='211e22')
metal={'brass','light'}
meshes=[]
points=[]
for line in (out/'formal-tailcoat.obj').read_text().splitlines():
    if line.startswith('v '):points.append(line.split()[1:])
    if line.startswith('o '):name=line[2:]
    if line.startswith('f '):
        a,b,c,d=[int(s)-1 for s in line.split()[1:]]
        parts[name].extend([[a,b,c],[a,c,d]])
v=np.array(points,float)*1000
g=json.loads((out/'detective-tailcoat-net.json').read_text())['grids']
start=min(min(t) for t in parts['tailcoat_upper_collar'])
for name,faces in parts.items():
    ids,f=np.unique(faces,return_inverse=True)
    mat=name.split('_')[0]
    if mat=='tailcoat':mat='satin' if 'lapel' in name or 'collar' in name else 'coat'
    meshes.append((name,mat,tm.Trimesh(v[ids],f.reshape(-1,3),process=False)))
cloth_count=len(meshes)

def unit(a):
    return a/np.linalg.norm(a)

def add(name,mat,obj):
    meshes.append((name,mat,obj))

def sheet(name,mat,grid):
    p=np.array(grid,float)
    q=np.arange(p.size//3).reshape(p.shape[:2])
    a,b,c,d=[u.ravel() for u in [q[:-1,:-1],q[:-1,1:],q[1:,1:],q[1:,:-1]]]
    faces=np.stack([a,b,c,a,c,d],1).reshape(-1,3)
    if name.startswith('collar_tip_1') or name in ('tie_knot','tie_blade'):
        faces=faces[:,::-1]
    add(name,mat,tm.Trimesh(p.reshape(-1,3),faces,process=False))

def tube(name,mat,path,radius,steps=8):
    p=np.array(path,float)
    tangent=np.gradient(p,axis=0)
    basis=np.eye(3)[np.argmin(abs(unit(tangent[0])))]
    rows=[]
    for center,axis in zip(p,tangent):
        n=unit(axis)
        basis=unit(basis-n*(basis@n))
        other=np.cross(n,basis)
        rows.append([center+radius*(basis*np.cos(a)+other*np.sin(a)) for a in np.linspace(0,2*np.pi,steps+1)])
    sheet(name,mat,rows)

def disk(name,mat,c,n,r,h):
    add(name,mat,tm.creation.cylinder(radius=r,segment=[c-n*h/2,c+n*h/2],sections=16))

def button(name,point,normal,r):
    n=unit(np.array(normal,float))
    center=np.array(point)+n*(r*.26+(2.5 if name.startswith("tail_") else .9))
    a=unit(np.cross(n,[0,0,1]))
    disk(name,'horn',center,n,r,r*.48)
    disk(name+'_rim','brass',center+n*(r*.25),n,r*.86,r*.08)
    disk(name+'_face','horn',center+n*(r*.30),n,r*.71,r*.08)
    for j in [-1,1]:
        disk(name+'_stitch'+str(j),'thread',center+n*(r*.36)+a*(j*r*.21),n,r*.10,.45)

def surface(names):
    p=v[np.vstack([parts[k] for k in names])]
    # Orthographic triangle queries on just the intended panel group.
    m=(p[:,1:,[0,2]]-p[:,:1,[0,2]]).transpose(0,2,1)
    ok=abs(np.linalg.det(m))>1e-5
    p=p[ok]
    inv=np.linalg.inv(m[ok])
    def query(x,z,rear=False):
        uv=np.einsum('ijk,ik->ij',inv,[x,z]-p[:,0,[0,2]])
        ids=(uv.min(1)>=-1e-6)&(uv.sum(1)<=1.000001)
        if not ids.any():raise ValueError((names,x,z))
        y=p[ids,0,1]+((p[ids,1:,1]-p[ids,:1,1])*uv[ids]).sum(1)
        return np.array([x,y.max() if rear else y.min(),z])
    return query

front=surface(['tailcoat_front_L','tailcoat_front_R'])
back=surface(['tailcoat_back_L','tailcoat_back_R'])
for side,s in [('L',1),('R',-1)]:
    for j,(x,z) in enumerate([(102,1282),(96,1216),(91,1150)]):
        p=front(s*x,z)
        n=unit(np.cross(front(s*x+4,z)-p,front(s*x,z+4)-p))
        button(f'coat_{side}_{j}',p,n,9)
    button('tail_'+side,back(s*52,1127,True),[-.04*s,1,.11],8.8)
    sleeve=v[start+np.array(g['upper_'+side])]
    if s<0:sleeve=sleeve[:,::-1]
    for j in range(3):
        i=len(sleeve)-3-2*j
        p=sleeve[i,8]
        n=unit(np.cross(sleeve[i+1,8]-sleeve[i-1,8],sleeve[i,9]-sleeve[i,7]))
        if n[0]*s<0:n=-n
        button(f'sleeve_{side}_{j}',p,n,5.5)

# A folded cravat knot, narrow four-in-hand blade and bar.
levels=[(1479,18,-91),(1468,20,-94),(1447,12,-89),(1443,11,-88),
        (1400,14,-86),(1360,15,-103),(1310,16,-124),(1260,17,-129),
        (1205,18,-131),(1158,19,-124),(1129,20,-123),(1109,.7,-124)]
def tie(rows,name):
    grid=[]
    for z,w,y in rows:
        grid.append([[u*w,y-(1-u*u)*5+2*np.exp(-u*u*15),z] for u in np.linspace(-1,1,11)])
    sheet(name,'silk',grid)
    for i in [0,-1]:tube(name+'_selvedge'+str(i),'pleat',np.array(grid)[:,i],.66)
tie(levels[:4],'tie_knot')
tie(levels[3:],'tie_blade')
for s in [-1,1]:
    # Folded tips cover the neckband. The fitted shirt itself stays intact.
    rows=[[(13,-96,1479),(29,-81,1491),(48,-46,1502)],
          [(18,-97,1464),(37,-88,1474),(53,-65,1480)],
          [(25,-96,1447),(40,-89,1452),(52,-79,1458)],
          [(32,-90,1432),(40,-87,1434),(46,-85,1437)],
          [(37,-85,1423),(38,-84,1423),(39,-83,1424)]]
    rows=np.array(rows,float)*[s,1,1]
    band=rows[:2,:2].copy()
    band[:,:,1]+=2.8
    sheet('tie_band_'+str(s),'pleat',band)
    sheet('collar_tip_'+str(s),'ivory',rows)
    tube('collar_stitch_'+str(s),'shade',rows[:,0],.6)
    tube('collar_edge_'+str(s),'shade',rows[:,-1],.66)
tube('tie_bar','brass',[[-17,-128,1316],[17,-128,1316]],2.15)
tube('tie_bar_glint','light',[[-16,-129.8,1317],[15,-129.8,1317]],.58)

# Welt and three folded linen peaks on the left breast.
def pocket_point(x,z,depth):
    return front(x,z)+[0,-depth,0]
xvals=np.linspace(80,145,15)
sheet('breast_welt','satin',[[pocket_point(x,1336+(x-80)*.115+h,6) for x in xvals] for h in [0,5,11]])
tube('welt_edge','welt',[pocket_point(x,1347+(x-80)*.115,7) for x in xvals],1.1)
for i,(lo,peak,hi,z) in enumerate([(85,98,114,1364),(96,119,133,1375),(112,137,141,1366)]):
    grid=[]
    for t in np.linspace(0,.99,6):
        grid.append([pocket_point(x,(1344+(x-80)*.115)*(1-t)+z*t,2.5+i+np.sin(np.pi*u/4)*.7)
                    for u,x in enumerate(np.linspace(lo*(1-t)+peak*t,hi*(1-t)+peak*t,5))])
    sheet('square_'+str(i),'ivory' if i!=1 else 'shade',grid)

# Pocket watch chain, looped to a welt on the right.
def path(t):
    x=-96-47*t
    z=1216-19*t-38*4*t*(1-t)
    return front(x,z)+[0,-(8+6*t+10*np.sin(np.pi*t)),0]
chain=np.array([path(t) for t in np.linspace(0,1,150)])
arc=np.r_[0,np.cumsum(np.linalg.norm(np.diff(chain,axis=0),axis=1))]
for j,d in enumerate(np.linspace(0,arc[-1],32)):
    i=np.clip(np.searchsorted(arc,d),1,len(chain)-2)
    a=unit(chain[i+1]-chain[i-1])
    b=unit(np.cross(a,[.55,1,0]))
    b=unit(b+(-1)**j*.74*np.cross(a,b))
    tube(f'watch_link_{j:02d}','light' if j%3==0 else 'brass',
         [chain[i]+a*3.45*np.cos(t)+b*1.82*np.sin(t) for t in np.linspace(0,2*np.pi,13)],.79,6)
tube('watch_welt','welt',[pocket_point(x,1196+(x+143)*.23,12) for x in np.linspace(-146,-116,9)],2.1)
disk('watch_eyelet','brass',path(1)+[-1,0,0],unit(np.array([-.8,-1,0])),3.8,2)

# The belt follows the actual trouser cross-section. The frame is separate.
pants=v[:min(min(t) for t in parts['shirt_shirt'])]
belt=[]
angles=np.linspace(0,2*np.pi,113)
direction=np.c_[np.sin(angles),-np.cos(angles)]
for z in [1074,1084,1094,1104]:
    hull=ConvexHull(pants[abs(pants[:,2]-z)<8,:2]).equations
    r=(-hull[:,2:]/np.maximum(hull[:,:2]@direction.T,1e-8)).min(0)+2.5
    belt.append(np.c_[r[:,None]*direction,np.full(len(r),z)])
sheet('belt','leather',belt)
for i in (0,-1):tube('belt_piping'+str(i),'ink',belt[i],.86)
for i in range(8):
    j=i*14+7
    sheet('keeper_'+str(i),'trouser',np.array(belt)[:,j-1:j+2]*[1.016,1.016,1])
frame=[[-22,-127,1073],[22,-127,1073],[22,-127,1105],[-22,-127,1105]]
for i in range(4):tube('buckle_'+str(i),'brass',[frame[i],frame[(i+1)%4]],2.45)
tube('buckle_pin','light',[[-20,-130,1089],[6,-130,1089]],1.65)

scene=tm.Scene()
data=[]
for i,(name,mat,m) in enumerate(meshes):
    assert np.isfinite(m.vertices).all() and m.area_faces.min()>1e-8,name
    color=palette[mat]
    data.append(dict(name=name,hex=color,faces=m.faces.ravel().tolist(),points=(m.vertices/1000).round(7).ravel().tolist()))
    m.visual=tm.visual.TextureVisuals(material=PBRMaterial(name=mat,
        baseColorFactor=list(bytes.fromhex(color))+[255],doubleSided=True,
        metallicFactor=.76 if mat in metal else 0.,roughnessFactor=.26 if mat in metal else .72))
    m.apply_scale(.001)
    m.apply_transform(tm.transformations.rotation_matrix(-np.pi/2,[1,0,0]))
    scene.add_geometry(m,node_name=name,geom_name=name)
(work/'scene.json').write_text(json.dumps(data,separators=(',',':')))
file=out/'detective-accessorized.glb'
scene.export(file)
check=tm.load_scene(file,process=False)
assert len(check.geometry)==len(meshes)
for name,_,mesh in meshes:
    saved=check.geometry[name]
    assert np.allclose(mesh.vertices,saved.vertices,rtol=0,atol=1e-6)
    assert np.array_equal(mesh.faces,saved.faces)
print(cloth_count,len(meshes),check.bounds)
