"""Transfer all solver samples to the same contact topology for Blender BVH audit."""
from cloth_vbd import *
from scipy.sparse import csr_matrix
import shutil
d=lab/'clothTrial'
def row(k,u,v):
    m,n=sizes[k]
    x,y=u*(n-1),v*(m-1)
    a,b=min(n-2,int(x)),min(m-2,int(y))
    x-=a
    y-=b
    return grids[k][b:b+2,a:a+2].ravel(),np.array([(1-x)*(1-y),x*(1-y),(1-x)*y,x*y])
def matrix():
    ids=[]
    weights=[]
    for i,u,v,j,a,b in seams:
        for s,pt in [(1,(i,u,v)),(-1,(j,a,b))]:
            q,w=row(*pt)
            ids.extend(q)
            weights.extend(w*s)
    return csr_matrix((weights,ids,np.arange(len(seams)+1)*8),shape=(len(seams),N))
C=matrix()
def save(key,p):
    assert p.shape==(N,3) and np.isfinite(p).all()
    dst=d/key
    if not dst.exists():prepare(key)
    ip=dst/'ipc_surf'
    ip.mkdir(exist_ok=True)
    if not (ip/'start.obj').exists():shutil.copy(seed/'ipc_surf/start.obj',ip/'start.obj')
    with (ip/'trial.obj').open('w') as f:
        np.savetxt(f,np.vstack([p,orig[N:]]),fmt='v %.12g %.12g %.12g')
        np.savetxt(f,faces+1,fmt='f %d %d %d')
    with (dst/'shirt.obj').open('w') as f:
        np.savetxt(f,p,fmt='v %.12g %.12g %.12g')
        np.savetxt(f,tri+1,fmt='f %d %d %d')
    p.astype('<f4').tofile(dst/'cloth.xyz')
    tri.astype('<u4').tofile(dst/'cloth.tri')
    # Hide only internal quad diagonals in the wire view.
    width=np.repeat([n for m,n in sizes],[m*n for m,n in sizes])
    mask=np.zeros(len(tri),dtype='u1')
    for j in range(3):
        diff=abs(tri[:,j]-tri[:,(j+1)%3])
        mask|=(((diff==1)|(diff==width[tri[:,0]]))<<j).astype('u1')
    mask.tofile(dst/'cloth.edges')
    diff=[]
    for g in grids:
        for axis in [0,1]:
            def length(z):return np.linalg.norm(np.diff(z[g],axis=axis),axis=2)
            diff.extend(abs(length(p)/length(flat)-1).ravel()*100)
    stats=dict(edge_p90_pct=float(np.percentile(diff,90)),gap_p95_mm=float(np.percentile(np.linalg.norm(C@p,axis=1)*1000,95)),
               shift_p95_mm=float(np.percentile(np.linalg.norm(p-orig[:N],axis=1)*1000,95)))
    print(key,stats)
    (dst/'shared.json').write_text(json.dumps(stats))
if __name__=='__main__':
    for name in sys.argv[1:]:
        if name=='initial':p=orig[:N]
        elif name in ('old','filtered'):
            p=obj((seed if name=='old' else d/'local')/'ipc_surf/surf_6.obj')[0][:N]
        elif name.startswith('stark'):
            path=d/name/'result.txt'
            with path.open() as f:assert abs(float(f.readline())-.048)<1e-6
            p=np.loadtxt(path,skiprows=1)
        elif name=='wideEnd':p=np.load(d/'wide/480.npy')
        elif name.startswith('frame'):p=np.load(d/'long'/(name[5:]+'.npy'))
        else:p=np.load(d/name/'96.npy')
        save(name,p)
