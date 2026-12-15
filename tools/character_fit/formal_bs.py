"""Run BS-Cloth on the measured formal nets and lift displacements to the original vertices."""
import json,os,sys,subprocess,re
from collections import defaultdict
from scipy.ndimage import map_coordinates
from scipy.sparse import coo_matrix,block_diag,kron
from scipy.optimize import minimize
from scipy.interpolate import BSpline
from formal_fit import Net,lab,read,save,skin,v,skinF,np

exe=lab/'bscloth/B-Spline-IPC/dll/garment.exe'
bends={'light':30000.,'plain':500000.,'stiff':5000000.}

def fmt(row):
    return '- ['+', '.join('%.10f'%x for x in row)+']\n'

def basis(n,t):
    return BSpline.design_matrix(np.asarray(t)*(n-2),np.r_[0,0,np.arange(n-1),n-2,n-2],2)

def draft(base,key):
    net=Net(key)
    x,t=read(base,key)
    assert np.array_equal(net.t,t)
    blocks=[]
    for name,g in net.grids.items():
        if name.startswith('skirt'):
            blocks.extend([g[:5],g[4:,:23]])
        elif name.startswith('bag'):
            blocks.extend([g[:,:15],g[:,14:]])
        else:blocks.append(g)
    locations=defaultdict(list)
    flat=[];starts=[];maps=[];samples=[]
    for k,g in enumerate(blocks):
        h,w=g.shape
        assert g.min()>=0
        ny,nx=[max(5,round((n-1)/3)+1) for n in (h,w)]
        def axis(n):return np.r_[0,(np.arange(n-2)+.5)/(n-2),1]
        yx=np.meshgrid(axis(ny)*(h-1),axis(nx)*(w-1),indexing='ij')
        def interp(p):
            return np.stack([map_coordinates(c,yx,order=1) for c in p[g].transpose(2,0,1)],axis=2)
        rest=interp(net.flat)
        if rest[0,0,0]>rest[0,-1,0]:rest[:,:,0]*=-1
        flat.append(rest-rest[0,0])
        starts.append(interp(x))
        maps.append(kron(basis(ny,np.linspace(0,1,h)),basis(nx,np.linspace(0,1,w)),format='csr'))
        samples.append(kron(basis(ny,np.linspace(0,1,2*ny-1)),basis(nx,np.linspace(0,1,2*nx-1)),format='csr'))
        for j,r in np.ndindex(g.shape):
            locations[g[j,r]].append((k,r/(w-1),j/(h-1)))
    links=defaultdict(list)
    # Independent constraints at coincident junctions.
    parent={}
    def root(x):
        while x in parent:x=parent[x]
        return x
    def link(a,b):
        i,j=root(a),root(b)
        if i==j:return
        parent[i]=j
        links[a[0],b[0]].append((*a[1:],*b[1:]))
    for group in locations.values():
        for loc in group[1:]:link(group[0],loc)
    for i,j in net.pairs:link(locations[i][0],locations[j][0])
    indices=np.concatenate([g.ravel() for g in blocks])
    weights=1/np.bincount(indices)[indices]
    restore=coo_matrix((weights,(indices,np.arange(len(indices)))),shape=(len(x),len(indices))).tocsr()
    M=restore@block_diag(maps,format='csr')
    S=block_diag(samples,format='csr')
    # Both subpatches of an L cut or a folded bag meet at every shared sample.
    rows=[];cols=[];weights=[]
    offsets=np.cumsum([0]+[p.size//3 for p in starts])
    count=0
    for (a,b),pairs in links.items():
        for u,w,r,s in pairs:
            for k,y,z,sign in [(a,w,u,1),(b,s,r,-1)]:
                h,l,_=starts[k].shape
                R=kron(basis(h,[y]),basis(l,[z]),format='coo')
                rows.extend([count]*len(R.data));cols.extend(offsets[k]+R.col);weights.extend(sign*R.data)
            count+=1
    C=coo_matrix((weights,(rows,cols)),shape=(count,offsets[-1])).tocsr()
    init=np.vstack([p.reshape(-1,3) for p in starts])
    p=init.copy()
    for it in range(5):
        sample=S@p
        hit,n=skin.project(sample)
        ids=np.linalg.norm(hit-sample,axis=1)<20
        R,h,N=S[ids],hit[ids],n[ids]
        def obj(u):
            z=u.reshape(-1,3)
            delta=M@z-x
            gap=np.minimum(0,((R@z-h)*N).sum(1)-3.4)
            seam=C@z
            return (.5*(delta**2).sum()+.15*((z-init)**2).sum()+85*(seam**2).sum()+75*gap@gap,
                    (M.T@delta+.3*(z-init)+170*(C.T@seam)+150*(R.T@(N*gap[:,None]))).ravel())
        p=minimize(obj,p.ravel(),jac=True,method='L-BFGS-B',options=dict(maxiter=135)).x.reshape(-1,3)
    print('registered gaps',np.percentile(np.linalg.norm(C@p,axis=1),[95,100]),flush=True)
    return net,x,flat,p,links,offsets,M

def solve(base,key,case,steps,data):
    net,x,flat,start,links,offsets,M=data
    d=base/key/case
    d.mkdir(parents=True,exist_ok=False)
    for folder in ('models','seam'):(d/folder).mkdir()
    z=v[skinF,2]
    lo,hi=(55,1210) if key=='trouser' else (450,1570)
    f=skinF[(z.max(1)>lo)&(z.min(1)<hi)]
    points,t=np.unique(v[f].reshape(-1,3),axis=0,return_inverse=True)
    t=t.reshape(-1,3)
    t=t[np.all(np.diff(np.sort(t,axis=1),axis=1)>0,axis=1)]
    with (d/'models/body.obj').open('w') as out:
        np.savetxt(out,points/1000,fmt='v %.9f %.9f %.9f')
        np.savetxt(out,t+1,fmt='f %d %d %d')
    cfg=(lab/'bs07/plain/config.yaml').read_text().split('bs_surfaces:')[0]
    cfg=re.sub('max_steps: .*',f'max_steps: {steps}',cfg)
    cfg=re.sub('bending_youngs_modulus: .*',f'bending_youngs_modulus: {bends[case]}',cfg)
    cfg+='bs_surfaces:\n'
    for k,q in enumerate(flat):
        ny,nx,_=q.shape
        for stem,arr in [('flat',q.reshape(-1,2)),('start',start[offsets[k]:offsets[k+1]])]:
            (d/f'models/{stem}{k}.yaml').write_text(''.join(fmt(row/1000) for row in arr))
        cfg+=f"""  - resolution:
      x: {nx}
      y: {ny}
    linear_resolution:
      x: {2*nx-1}
      y: {2*ny-1}
    rest_node_file: flat{k}
    start_node_file: start{k}
"""
    cfg+='seams:\n'
    for (a,b),pairs in links.items():
        stem=f's{a}_{b}'
        cfg+=f'  - idx_pair: [{a}, {b}]\n    seaming_points_file: {stem}\n'
        (d/f'seam/{stem}.yaml').write_text('in_canonical_coord: true\nseams:\n'+''.join(map(fmt,pairs)))
    (d/'config.yaml').write_text(cfg)
    print('starting',d,len(start),flush=True)
    with (d/'run.log').open('wb') as log:
        subprocess.run([exe],cwd=d,stdout=log,stderr=subprocess.STDOUT,timeout=780,check=True)
    text=(d/f'steps/step_{steps}.yaml').read_text()
    blocks=text.split('    control_nodes:\n')[1:]
    final=np.concatenate([np.array(re.findall(r'^        - ([-+.0-9eE]+)$',b.split('    est_velocity:')[0],re.M),float) for b in blocks]).reshape(-1,3)*1000
    assert final.shape==start.shape and np.isfinite(final).all()
    p=x+M@(final-start)
    save(d,key,p,net.t)
    log=(d/'run.log').read_text(errors='replace')
    assert not re.search(r'\bnan\b',log,re.I)
    stats=dict(bend_pa=bends[case],steps=steps,controls=len(start),residual=float(re.findall(r'residue: ([0-9.e+-]+)',log)[-1]),
               displacement_p95_mm=np.percentile(np.linalg.norm(p-x,axis=1),95))
    print(case,stats,flush=True)
    (d/'solver.json').write_text(json.dumps(stats,indent=2))

if __name__=='__main__':
    tag,key,steps,*cases=sys.argv[1:]
    base=lab/tag
    data=draft(base,key)
    for case in cases or bends:solve(base,key,case,int(steps),data)
