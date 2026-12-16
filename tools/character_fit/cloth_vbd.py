"""Evaluate Newton VBD using the detective's BS-Cloth contact lattice."""
from cloth_trial import lab,seed,prepare
from bs_plate import evaluate,array
import numpy as np,json,re,sys,time
def obj(path):
    lines=path.read_text().splitlines()
    return (np.array([l.split()[1:4] for l in lines if l.startswith('v ')],float),
            np.array([l.split()[1:4] for l in lines if l.startswith('f ')],int)-1)
shapes=json.loads((seed/'layout.json').read_text())
sizes=[(int(y),int(x)) for x,y in re.findall(r'linear_resolution:\s+x: (\d+)\s+y: (\d+)',(seed/'config.yaml').read_text())]
grids=[]
flat=[]
for k,((_,h,w),(m,n)) in enumerate(zip(shapes,sizes)):
    grids.append(sum(t.size for t in grids)+np.arange(m*n).reshape(m,n))
    uv=array(seed/f'models/flat{k}.yaml').reshape(h,w,2)
    flat.extend(evaluate(uv,np.linspace(0,1,m),np.linspace(0,1,n)).reshape(-1,2))
N=len(flat)
flat=np.column_stack([flat,np.zeros(N)])
orig,faces=obj(seed/'ipc_surf/start.obj')
tri=faces[faces[:,0]<N]
body=faces[faces[:,0]>=N]-N
seams=[]
for f in sorted((seed/'seam').glob('*.yaml')):
    i,j=map(int,f.stem[1:].split('_'))
    for u,v,a,b in array(f):seams.append((i,u,v,j,a,b))
def index(k,u,v):
    m,n=sizes[k]
    return int(grids[k][round(v*(m-1)),round(u*(n-1))])
if __name__=='__main__':
    import warp as wp,newton
    fine="fine" in sys.argv
    dt=.00025 if fine else .0005
    wp.init()
    wp.set_device('cuda:0')
    build=newton.ModelBuilder()
    build.add_cloth_mesh(pos=wp.vec3(0.),rot=wp.quat_identity(),scale=1.,vel=wp.vec3(0.),
        vertices=[wp.vec3(*v) for v in flat],indices=tri.ravel().tolist(),density=.18,
        tri_ke=150.,tri_ka=350.,tri_kd=.0002,edge_ke=float(sys.argv[2]),edge_kd=.00001,particle_radius=.005 if fine else .003 if "thick" in sys.argv else .0007)
    projected='project' in sys.argv
    if projected:
        from cloth_compare import C
        from scipy.sparse.linalg import factorized
        from scipy.sparse import eye
        project=factorized((C@C.T+.04*eye(C.shape[0])).tocsc())
    pairs=set()
    for i,u,v,j,a,b in seams:
        l,r=sorted([index(i,u,v),index(j,a,b)])
        if not projected and l!=r and (l,r) not in pairs:
            pairs.add((l,r))
            build.add_spring(l,r,500.,.008,0.)
            build.spring_rest_length[-1]=.0006
    build.particle_q[:]=[wp.vec3(*v) for v in orig[:N]]
    proxy='proxy' in sys.argv
    if proxy:
        build.add_cloth_mesh(pos=wp.vec3(0.),rot=wp.quat_identity(),scale=1.,vel=wp.vec3(0.),
            vertices=[wp.vec3(*v) for v in orig[N:]],indices=body.ravel().tolist(),density=1.,
            tri_ke=0.,tri_ka=0.,tri_kd=0.,edge_ke=0.,edge_kd=0.,particle_radius=.0003)
        for i in range(N,len(orig)):
            build.particle_flags[i]=0
            build.particle_mass[i]=0.
    else:build.add_shape_mesh(body=-1,mesh=newton.Mesh(orig[N:].astype('f'),body.ravel().astype('i'),compute_inertia=False))
    build.color(include_bending=True)
    model=build.finalize()
    model.soft_contact_ke=8000.
    model.soft_contact_kd=.1
    model.soft_contact_mu=.1
    pipeline=newton.CollisionPipeline(model,broad_phase='nxn',soft_contact_gap=.004)
    solver=newton.solvers.SolverVBD(model,iterations=12,particle_enable_self_contact=True,
        particle_self_contact_margin=.0014 if "wide" in sys.argv else .0006,particle_self_contact_gap=.003,collision_pipeline=pipeline)
    a,b=model.state(),model.state()
    ctl=model.control()
    dst=prepare(sys.argv[1])
    samples=5 if 'long' in sys.argv else 1
    for step in range(1,(192 if fine else 96)*samples+1):
        a.clear_forces()
        solver.step(a,b,ctl,None,dt)
        if projected:
            p=b.particle_q.numpy()
            delta=np.zeros_like(p)
            delta[:N]=-C.T@project(C@p[:N])
            b.particle_q.assign((p+delta).astype('f'))
            b.particle_qd.assign((b.particle_qd.numpy()+delta/dt).astype('f'))
        a,b=b,a
        if step%(32 if fine else 16)==0:
            p=a.particle_q.numpy()
            if proxy:assert abs(p[N:]-orig[N:]).max()<1e-6
            p=p[:N]
            assert np.isfinite(p).all()
            print(step,np.percentile(np.linalg.norm(p-orig[:N],axis=1)*1000,[50,95,100]),flush=True)
            np.save(dst/f'{step//2 if fine else step}.npy',p)
