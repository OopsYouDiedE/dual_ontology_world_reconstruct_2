"""Run the official BS-Cloth executable in a fresh isolated directory per fabric.
Run cut_source.cjs and detective_sew.py first. All solver lengths are metres.
"""
import json,sys,os,subprocess
from collections import defaultdict
from pathlib import Path
from scipy.ndimage import map_coordinates
from net_layout import flat,mesh,index,ids,slit,vent,work,Q,skinF,v,np,net
solver=work/'lab/bscloth/B-Spline-IPC/dll/garment.exe'
fabric={
    'light':(300.,6.e5,.07,3.e4),
    'plain':(300.,6.e5,.07,5.e5),
    'stiff':(300.,6.e5,.07,5.e6)
}
from scipy.interpolate import BSpline
from scipy.sparse import kron,eye,vstack
from scipy.optimize import minimize
from detective_fit import Surface
skin=Surface(v,skinF)
def prepare(p):
    ny,nx,_=p.shape
    def basis(n):
        t=np.r_[0,0,np.arange(n-1),n-2,n-2]
        return BSpline.design_matrix(np.linspace(0,n-2,n),t,2)
    interp=kron(basis(ny),basis(nx),format='csr')
    idx=np.arange(nx*ny).reshape(ny,nx)
    a,b,c,d=[r.ravel() for r in (idx[:-1,:-1],idx[:-1,1:],idx[1:,1:],idx[1:,:-1])]
    edges=np.vstack([np.column_stack(z) for z in [(a,b),(a,c),(b,d),(c,d),(a,d),(b,c)]])
    A=eye(nx*ny,format='csr')
    L=A[edges[:,0]]-A[edges[:,1]]
    M=vstack([interp,(interp[edges[:,0]]+interp[edges[:,1]])*.5,
              (interp[a]+interp[b]+interp[c]+interp[d])*.25],format='csr')
    p=p.reshape(-1,3)
    x=p.copy()
    for it in range(5):
        points=M@x
        hit,norm=skin.project(points)
        active=np.linalg.norm(points-hit,axis=1)<18
        R=M[active]
        h=hit[active]
        normals=norm[active]
        def obj(x):
            x=x.reshape(-1,3)
            r=np.minimum(0,((R@x-h)*normals).sum(1)-3.0)
            dx=x-p
            l=L@dx
            return (.5*(dx*dx).sum()+.25*(l*l).sum()+25*r@r,
                    (dx+.5*(L.T@l)+R.T@((50*r)[:,None]*normals)).ravel())
        x=minimize(obj,x.ravel(),jac=True,method='L-BFGS-B',options=dict(maxiter=35)).x.reshape(-1,3)
    return x.reshape(ny,nx,3)
def fmt(row):
    return '- ['+', '.join('%.10f'%x for x in row)+']\n'
def register(grids,links):
    from scipy.sparse import coo_matrix,block_diag
    def basis(n,u):
        return BSpline.design_matrix(np.asarray(u)*(n-2),np.r_[0,0,np.arange(n-1),n-2,n-2],2)
    base=np.vstack([p.reshape(-1,3) for p in grids])
    offsets=np.cumsum([0]+[p.size//3 for p in grids])
    rows=[];cols=[];weights=[]
    count=0
    for (a,b),pairs in links.items():
        for s,t,u,vv in pairs:
            for k,x,y,sign in [(a,s,t,1),(b,u,vv,-1)]:
                h,w,_=grids[k].shape
                R=kron(basis(h,[y]),basis(w,[x]),format='coo')
                rows.extend([count]*len(R.data));cols.extend(offsets[k]+R.col)
                weights.extend(sign*R.data)
            count+=1
    C=coo_matrix((weights,(rows,cols)),shape=(count,len(base))).tocsr()
    blocks=[]
    for p in grids:
        h,w,_=p.shape
        blocks.append(vstack([kron(basis(h,np.linspace(0,1,h)),basis(w,np.linspace(0,1,w))),
                              kron(basis(h,np.linspace(0,1,2*h-1)),basis(w,np.linspace(0,1,2*w-1)))]))
    M=block_diag(blocks,format='csr')
    p=base.copy()
    for iteration in range(4):
        points=M@p
        hits,ns=skin.project(points)
        active=np.linalg.norm(hits-points,axis=1)<12
        R,h,n=M[active],hits[active],ns[active]
        def obj(x):
            x=x.reshape(-1,3)
            gap=np.minimum(0,((R@x-h)*n).sum(1)-3.2)
            delta=x-base
            z=C@x
            return .5*(delta**2).sum()+90*(z**2).sum()+80*gap@gap,(delta+180*(C.T@z)+160*(R.T@(n*gap[:,None]))).ravel()
        p=minimize(obj,p.ravel(),method='L-BFGS-B',jac=True,options=dict(maxiter=110)).x.reshape(-1,3)
    print('initial seam gap mm',np.percentile(np.linalg.norm(C@p,axis=1),[50,95,100]))
    return np.split(p,offsets[1:-1])

def run(name,folder,steps,stride):
    folder.mkdir(parents=True,exist_ok=False)
    for sub in ('models','seam'):(folder/sub).mkdir()
    data=np.load(work/'net.npz')
    assert np.array_equal(Q[:,[0,1,2,0,2,3]].reshape(-1,3),data['tri'])
    assert np.max(abs(data['v']-v))<.001
    xyz=data['x'][index]
    # Keep the actual skin triangles in the garment's contact envelope.
    f=skinF[v[skinF][:,:,2].max(1)>780]
    f=f[v[f][:,:,2].min(1)<1550]
    points,t=np.unique(v[f].reshape(-1,3),axis=0,return_inverse=True)
    t=t.reshape(-1,3)
    t=t[np.all(np.diff(np.sort(t,axis=1),axis=1)>0,axis=1)]
    with (folder/'models/body.obj').open('w') as out:
        np.savetxt(out,points/1000,fmt='v %.9f %.9f %.9f')
        np.savetxt(out,t+1,fmt='f %d %d %d')
    rho,stretch,shear,bend=fabric[name]
    config=f"""continue_on_step: false
max_ls_iterations: 18
max_newton_iterations: 26
stretching_youngs_modulus: {stretch}
shear_stretch_ratio: {shear}
bending_youngs_modulus: {bend}
seam_strength: 120.0
friction_mu: 0.1
contact_stiffness: 1e5
max_steps: {steps}
density: {rho}
quad_order: 3
per_patch_mesh: 2
screenshot: false
write_ipc_mesh: true
write_iter_mesh: false
enable_contact: true
contact_threshold: 0.0014
poisson_ratio: 0.243
thickness: 0.0006
timestep: 0.008
residue_tolerance: 0.025
ground_height: -5.0
quad_scheme: local
cache_quad_points: false
use_cached_quad_points: false
disable_interpatch_contact: true
fixed_trig_meshes:
  - name: body
bs_surfaces:
"""
    grids=[]
    for i,g in enumerate(mesh):
        if i in (4,5):
            b=g[:,slit:].copy()
            b[-vent:,0]=ids[i-4]
            grids.extend([(i,g[:,:slit+1]),(i,b)])
        else:grids.append((i,g))
    locations=defaultdict(list)
    shapes=[];starts=[]
    for k,(i,g) in enumerate(grids):
        h,w=g.shape
        nx,ny=[max(5,round((n-1)/stride)+1) for n in (w,h)]
        shapes.append((i,ny,nx))
        def coords(n):
            return np.r_[0,(np.arange(n-2)+.5)/(n-2),1]
        sample=np.meshgrid(coords(ny)*(h-1),coords(nx)*(w-1),indexing='ij')
        def interp(arr):
            return np.stack([map_coordinates(z,sample,order=1) for z in arr[g].transpose(2,0,1)],axis=2)
        q=interp(flat)
        if i in (0,4):q[:,:,0]*=-1
        p=prepare(interp(xyz))
        for j in range(h):
            for r in range(w):
                if j in (0,h-1) or r in (0,w-1):
                    locations[index[g[j,r]]].append((k,r/(w-1),j/(h-1)))
        starts.append(p)
        for key,arr in [('flat',q)]:
            (folder/f'models/{key}{k}.yaml').write_text(''.join(fmt(row/1000) for row in arr.reshape(-1,arr.shape[2])))
        config+=f"""  - resolution:
      x: {nx}
      y: {ny}
    linear_resolution:
      x: {2*nx-1}
      y: {2*ny-1}
    rest_node_file: flat{k}
    start_node_file: start{k}
"""
    links=defaultdict(list)
    def connect(a,b):
        links[a[0],b[0]].append((*a[1:],*b[1:]))
    for group in locations.values():
        for loc in group[1:]:connect(group[0],loc)
    for j in [4,11,18,25,32,39,46]:
        connect((0,1/24,j/53),(3,1/24,j/53))
    for k,p in enumerate(register(starts,links)):
        (folder/f'models/start{k}.yaml').write_text(''.join(fmt(row/1000) for row in p))
    config+='seams:\n'
    for (a,b),pairs in links.items():
        stem=f's{a}_{b}'
        config+=f'  - idx_pair: [{a}, {b}]\n    seaming_points_file: {stem}\n'
        (folder/f'seam/{stem}.yaml').write_text('in_canonical_coord: true\nseams:\n'+''.join(map(fmt,pairs)))
    (folder/'config.yaml').write_text(config)
    (folder/'layout.json').write_text(json.dumps(shapes))
    print('starting',folder,shapes,flush=True)
    if os.getenv('BS_PREP'):return
    with (folder/'run.log').open('wb') as log:
        subprocess.run([solver],cwd=folder,env=dict(os.environ,OPENBLAS_NUM_THREADS='1'),stdout=log,stderr=subprocess.STDOUT,check=True,timeout=750)
    assert (folder/f'ipc_surf/surf_{steps}.obj').exists()

if __name__=='__main__':
    tag,steps,stride,*names=sys.argv[1:]
    if not tag.isalnum():raise ValueError(tag)
    for name in names:run(name,work/'lab'/tag/name,int(steps),float(stride))
