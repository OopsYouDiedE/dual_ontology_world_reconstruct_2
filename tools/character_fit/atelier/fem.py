"""Offline quadratic BS-Cloth adapter. Contact uses fixed body triangles with the local seam filters."""
from collections import defaultdict
from time import perf_counter
from hashlib import sha256
from pathlib import Path
import sys, os, json, re, subprocess
import numpy as np
from scipy.interpolate import BSpline
from scipy.ndimage import map_coordinates
from scipy.sparse import coo_matrix, block_diag, kron, vstack
from scipy.optimize import minimize
from body import lab,work,norm
from drape import Registry, concat, barriers, metrics, Obstacle, merge

exe=lab/'bscloth/B-Spline-IPC/dll/atelierSeams.exe'
# density (kg/m^3), membrane modulus (Pa), shear ratio, bending modulus (Pa), thickness (m)
materials={
    'twill': (340, 1.55e6,.15, 1.65e6,.00069),
    'shirting': (285, 1.2e6,.12, 4.5e5,.00051),
    'linen': (265, 9.5e5,.115, 2.6e5,.00050),
    'jersey': (285, 3.7e5,.05, 1.05e5,.00061),
    'denim': (420, 2.0e6,.18, 2.8e6,.00082),
    'suiting': (355, 1.65e6,.15, 2.1e6,.00074),
    'broadcloth': (390,1.75e6,.15, 2.85e6,.00084),
    'silk': (215, 8.e5,.09, 1.4e5,.00046),
    'leather': (470,2.15e6,.2,4.2e6,.00087)
}

def basis(n,t):
    return BSpline.design_matrix(np.asarray(t)*(n-2),np.r_[0,0,np.arange(n-1),n-2,n-2],2)

def abscissa(n):
    return np.r_[0,(np.arange(n-2)+.5)/(n-2),1]

def tensor(ny,nx,h,w):
    return kron(basis(ny,np.linspace(0.,1.,h)),basis(nx,np.linspace(0.,1.,w)),format='csr')

def yaml_points(arr):
    return ''.join('- ['+', '.join('%.10f'%x for x in row)+']\n' for row in arr)

def configuration(steps,params,dt=.008):
    rho,e,shear,bend,thick=params
    return f"""continue_on_step: false
max_ls_iterations: 22
max_newton_iterations: 30
stretching_youngs_modulus: {float(e)}
shear_stretch_ratio: {shear}
bending_youngs_modulus: {float(bend)}
seam_strength: 165.0
friction_mu: 0.13
contact_stiffness: 1e5
max_steps: {steps}
density: {float(rho)}
quad_order: 3
per_patch_mesh: 2
screenshot: false
write_ipc_mesh: true
write_iter_mesh: false
enable_contact: true
contact_threshold: 0.0014
poisson_ratio: 0.243
thickness: {thick}
timestep: {dt}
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

class BS:
    def __init__(self,net,obs,x,step=33,contacts=()):
        # A shallow pressed crease narrower than the spline spacing can
        # only be enforced on the original material net. Keep its waist
        # supports on the spline, then recover the local crease on transfer.
        self.contacts=contacts[len(net.detail.get('folds',())):]
        self.net,self.obs,self.x=net,obs,x
        self.models=[]
        self.links=defaultdict(list)
        offsets=[0]
        uv=np.zeros((len(x),2))
        controls=[]
        patchmap=[]
        samples=[]
        for key,p in net.panels.items():
            h,w=p.g.shape
            # Keep the knots of equally sampled seam paths aligned.
            ny,nx=(max(5,round((v-1)*net.spacing/step)+2) for v in (h,w))
            nx=max(nx,net.detail.get('across',{}).get(key,0))
            yx=np.meshgrid(abscissa(ny)*(h-1),abscissa(nx)*(w-1),indexing='ij')
            def interp(arr):
                return np.stack([map_coordinates(c,yx,order=1) for c in arr[p.g].transpose(2,0,1)],axis=2)
            rest=interp(net.flat)
            rest=rest-rest[0,0]
            pin=np.isin(p.g,net.freezes)
            fixed=sorted({int(np.argmin(abs(abscissa(ny)-j/(h-1)))*nx+
                              np.argmin(abs(abscissa(nx)-i/(w-1)))) for j,i in zip(*np.nonzero(pin))})
            self.models.append((rest,fixed))
            controls.append(interp(x).reshape(-1,3))
            offsets.append(offsets[-1]+ny*nx)
            patchmap.append(tensor(ny,nx,h,w))
            samples.append(tensor(ny,nx,2*ny-1,2*nx-1))
            uv[p.g]=np.stack(np.meshgrid(np.linspace(0,1,w),np.linspace(0,1,h)),axis=2)
        self.offsets=offsets
        self.M=block_diag(patchmap,format='csr')
        self.S=block_diag(samples,format='csr')
        # One independent connection per coincident vertex. Keep all original path samples.
        parent={}
        def root(a):
            while a in parent:a=parent[a]
            return a
        self.pairs=[]
        for j in net.joins:
            for a,b in zip(j.a,j.b):
                i,l=root(a),root(b)
                if i==l:continue
                parent[i]=l
                self.links[int(net.owner[a]),int(net.owner[b])].append((*uv[a],*uv[b]))
                self.pairs.append((a,b))
        # At a T or cross seam, nonconsecutive panels also meet at a single
        # physical vertex. Include those endpoint springs in the local filter.
        from itertools import combinations
        seen={tuple(sorted(q)) for q in self.pairs}
        for group in np.flatnonzero(np.bincount(net.group)>2):
            for a,b in combinations(np.flatnonzero(net.group==group),2):
                if (a,b) in seen:continue
                self.links[int(net.owner[a]),int(net.owner[b])].append((*uv[a],*uv[b]))
                self.pairs.append((a,b))
        # A very narrow band can have only two to four rows in the original
        # net, but at least nine contact samples across a quadratic patch.
        # Interpolate additional surface samples along the SAME stitch line
        # to cover those contact cells, without changing the original cuts.
        for join in net.joins:
            if join.kind=='snap':continue
            for a,b,c,d in zip(join.a,join.b,join.a[1:],join.b[1:]):
                i,j=int(net.owner[a]),int(net.owner[b])
                if i!=net.owner[c] or j!=net.owner[d]:continue
                def subdivisions(k,p,q):
                    ny,nx,_=self.models[k][0].shape
                    return np.max(abs(uv[p]-uv[q])*[2*nx-2,2*ny-2])
                count=int(np.ceil(max(subdivisions(i,a,c),subdivisions(j,b,d))-1e-6))
                for r in range(1,count):
                    t=r/count
                    self.links[i,j].append((*(uv[a]*(1-t)+uv[c]*t),*(uv[b]*(1-t)+uv[d]*t)))
        r=np.asarray(self.pairs,int).reshape(-1,2)
        self.C=self.M[r[:,0]]-self.M[r[:,1]]
        self.start=self.register(np.vstack(controls))
    def register(self,init):
        # Fit the sampled B-spline to the closed placement before gravity is enabled.
        M,C,S=self.M,self.C,self.S
        p=init.copy()
        if self.net.detail.get('midpoint_barriers'):
            # Check both cell diagonals and edge midpoints on the tessellation.
            from net import quads
            q=[];offset=0
            for rest,_ in self.models:
                h,w=2*np.array(rest.shape[:2])-1
                g=np.arange(h*w).reshape(h,w)+offset
                offset+=h*w
                q.append(quads(g))
            Q=np.vstack(q)
            ab=np.unique(np.sort(Q[:,[0,1,1,2,2,3,3,0,0,2,1,3]].reshape(-1,2),axis=1),axis=0)
            S=vstack([S,(S[ab[:,0]]+S[ab[:,1]])*.5],format='csr')
        # On a tight turn the spline least-squares fit can double back inside
        # one patch even if the input control mesh itself is injective.
        # Bound the signed projection of edges and diagonals onto their
        # registered material directions, on the solver's sampling grid.
        guard=[]
        offset=0
        for (rest,_),panel in zip(self.models,self.net.panels.values()):
            h,w=2*np.array(rest.shape[:2])-1
            if panel.key.startswith(tuple(self.net.detail.get('orientation_checks',()))):
                from net import quads
                q=quads(np.arange(h*w).reshape(h,w))
                ab=np.unique(np.sort(q[:,[0,1,1,2,2,3,3,0,0,2,1,3]].reshape(-1,2),axis=1),axis=0)
                g=panel.g
                uv=np.meshgrid(np.linspace(0,len(g)-1,h),np.linspace(0,g.shape[1]-1,w),indexing='ij')
                Y=np.column_stack([map_coordinates(coord,uv,order=1).ravel()
                                   for coord in self.x[g].transpose(2,0,1)])
                A,B=ab.T
                vec=Y[B]-Y[A]
                length=norm(vec)
                guard.append((S[B+offset]-S[A+offset],vec/np.maximum(length,1.e-7)[:,None],length*.46))
            offset+=h*w
        for _ in range(5):
            ids,N,h=barriers(self.obs,S@p,.55)
            H=S[ids]
            for src,axes,lengths in guard:
                H=vstack([H,src],format='csr')
                N=np.vstack([N,axes])
                h=np.r_[h,lengths]
            if self.net.planes:
                index,normals,limits=zip(*self.net.planes)
                H=vstack([H,M[list(index)]],format='csr')
                N=np.vstack([N,normals])
                h=np.r_[h,limits]
            if self.contacts:
                left,right,normals,limits=zip(*self.contacts)
                H=vstack([H,M[list(left)]-M[list(right)]],format='csr')
                N=np.vstack([N,normals])
                h=np.r_[h,limits]
            def objective(u):
                z=u.reshape(-1,3)
                delta=M@z-self.x
                gap=np.minimum(0,((H@z)*N).sum(1)-h)
                seam=C@z
                return (.5*(delta**2).sum()+.023*((z-init)**2).sum()+50*(seam**2).sum()+31*gap@gap,
                        (M.T@delta+.046*(z-init)+100*(C.T@seam)+62*(H.T@(N*gap[:,None]))).ravel())
            p=minimize(objective,p.ravel(),jac=True,method='L-BFGS-B',
                       options=dict(maxiter=147,ftol=1e-9)).x.reshape(-1,3)
        return p
    def write(self,d,steps,fabric,dt):
        d.mkdir(parents=True,exist_ok=False)
        for sub in ('models','seam'):(d/sub).mkdir()
        obs=[m for o in self.obs if (m:=o.crop(self.x,72)) is not None]
        if not obs:obs=[(self.obs[0].v,self.obs[0].f)]
        v,f=concat(obs)
        with (d/'models/body.obj').open('w') as out:
            np.savetxt(out,v*.001,fmt='v %.9f %.9f %.9f')
            np.savetxt(out,f+1,fmt='f %d %d %d')
        cfg=configuration(steps,materials[fabric],dt)
        if self.net.detail.get('locked'):
            cfg=cfg.replace('max_newton_iterations: 30','max_newton_iterations: 80')
        for k,(p,fixed) in enumerate(self.models):
            ny,nx,_=p.shape
            for stem,data in [('flat',p.reshape(-1,2)),('start',self.start[self.offsets[k]:self.offsets[k+1]])]:
                (d/f'models/{stem}{k}.yaml').write_text(yaml_points(data*.001))
            cfg+=f"""  - resolution:
      x: {nx}
      y: {ny}
    linear_resolution:
      x: {2*nx-1}
      y: {2*ny-1}
    rest_node_file: flat{k}
    start_node_file: start{k}
"""
            if fixed:cfg+=f'    fixed_nodes: {fixed}\n'
        if self.links:cfg+='seams:\n'
        for (i,j),pairs in self.links.items():
            name=f's{i}_{j}'
            cfg+=f'  - idx_pair: [{i}, {j}]\n    seaming_points_file: {name}\n'
            (d/f'seam/{name}.yaml').write_text('in_canonical_coord: true\nseams:\n'+yaml_points(pairs))
        (d/'config.yaml').write_text(cfg)
        np.savez_compressed(d/'placement.npz',registered=self.x,start=self.start,guide=self.net.guide,flat=self.net.flat)
    def run(self,d,steps=8,fabric=None,dt=.008,timeout=1440):
        net=self.net
        fabric=fabric or net.fabric
        self.write(d,steps,fabric,dt)
        binary=exe.with_name('atelierFixed.exe') if net.detail.get('locked') else exe
        if net.detail.get('locked') and os.environ.get('ATELIER_THREADS'):
            binary=exe.with_name('atelierFixed'+str(int(os.environ['ATELIER_THREADS']))+'.exe')
        print('BS-Cloth',net.body.key,net.key,fabric,len(self.start),'controls',len(self.pairs),'links',flush=True)
        t=perf_counter()
        with (d/'run.log').open('wb') as log:
            with subprocess.Popen([binary],cwd=d,stdout=log,stderr=subprocess.STDOUT,
                                  env={**os.environ,'OPENBLAS_NUM_THREADS':'1'}) as job:
                try:
                    while job.poll() is None:
                        try: job.wait(timeout=4)
                        except subprocess.TimeoutExpired:
                            if perf_counter()-t>timeout:
                                raise TimeoutError(str(d))
                            # Reject invalid initial states early, before IPC
                            # continues iterating a line search on an overlap.
                            buf=(d/'run.log').read_bytes()
                            if re.search(rb'\b(?:nan|inf)\b',buf,re.I) or b'intersect [pre-LS CCD]' in buf:
                                raise RuntimeError('Invalid IPC input or line search in '+str(d))
                    if job.returncode: raise subprocess.CalledProcessError(job.returncode,[binary])
                finally:
                    if job.poll() is None:job.kill()
        elapsed=perf_counter()-t
        log=(d/'run.log').read_text(errors='replace')
        if re.search(r'\b(?:nan|inf)\b',log,re.I):raise ValueError('Non-finite solver log')
        residue=[float(v) for v in re.findall(r'residue: ([0-9.e+-]+)',log)]
        if 'BSIPC: Exception:' in log or not (d/f'steps/step_{steps}.yaml').exists():
            raise RuntimeError(next((l for l in log.splitlines() if 'Exception:' in l),str(d)))
        final=controls(d,steps)
        assert final.shape==self.start.shape and np.isfinite(final).all()
        delta=self.M@(final-self.start)
        raw=self.x+delta
        held=[i+offset for offset,(_,indices) in zip(self.offsets,self.models) for i in indices]
        errors=norm(final[held]-self.start[held])
        if net.detail.get('locked') and len(errors) and errors.max()>.001:
            raise ValueError(('unstable support',errors.max()))
        info=dict(solver=binary.name,sha256=sha256(binary.read_bytes()).hexdigest(),
                  fixed_error_mm=percentiles(errors),ls_limits=log.count('Line search: reached max iterations'),
                  fabric=fabric,parameters=materials[fabric],steps=steps,dt=dt,controls=len(final),
                  fixed=sum(len(m[1]) for m in self.models),obstacles=[o.label for o in self.obs],
                  ccd_limits=log.count('CCD max iterations reached'),pre_ccd=log.count('intersect [pre-LS CCD]'),elapsed=round(elapsed,3),residual=residue[-1] if residue else None,
                  b_spline_seam_mm=percentiles(norm(self.C@final)),motion_mm=percentiles(norm(delta)),
                  initial=metrics(net,self.x),transferred=metrics(net,raw))
        np.save(d/'raw.npy',raw)
        (d/'solve.json').write_text(json.dumps(info,indent=2))
        return raw,info

def controls(d,step):
    text=(d/f'steps/step_{step}.yaml').read_text()
    blocks=text.split('    control_nodes:\n')[1:]
    return np.concatenate([np.array(re.findall(r'^        - ([-+.0-9eE]+)$',b.split('    est_velocity:')[0],re.M),float)
                           for b in blocks]).reshape(-1,3)*1000

def percentiles(x):
    return np.percentile(x,[50,95,100]).round(5).tolist() if len(x) else []

def fit(net,obs,d,steps=8,step=33,extra=1.1,**opts):
    reg=Registry(net,obs)
    x=reg.solve(net.guide,extra=extra)
    bs=BS(net,obs,x,step)
    raw,info=bs.run(d,steps,**opts)
    sewn=reg.solve(raw,final=True)
    info.update(finish=metrics(net,sewn),correction_mm=percentiles(norm(sewn-raw)))
    (d/'result.json').write_text(json.dumps(info,indent=2))
    np.save(d/'sewn.npy',sewn)
    print('FINISHED',d.name,info['residual'],info['motion_mm'],info['correction_mm'],info['finish'],flush=True)
    return sewn
