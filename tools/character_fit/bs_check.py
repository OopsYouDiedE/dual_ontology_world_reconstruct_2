from pathlib import Path
from mathutils.bvhtree import BVHTree
from collections import Counter
import numpy as np,json,sys
def read(folder,stem):
    lines=(folder/'ipc_surf'/f'{stem}.obj').read_text().splitlines()
    v=np.array([line.split()[1:4] for line in lines if line.startswith('v ')],float)*1000
    f=np.array([line.split()[1:4] for line in lines if line.startswith('f ')],int)-1
    assert np.isfinite(v).all()
    return v,f
def check(folder,stem):
    shapes=json.loads((folder/'layout.json').read_text())
    import re
    shapes=[(i,int(y),int(x)) for i,(x,y) in enumerate(re.findall(r'linear_resolution:\s+x: (\d+)\s+y: (\d+)',(folder/'config.yaml').read_text()))]
    n=sum(y*x for _,y,x in shapes)
    v,f=read(folder,stem)
    orig,_=read(folder,'start')
    print(folder.name,stem,'body drift',abs(v[n:]-orig[n:]).max(),'displacements',np.percentile(np.linalg.norm(v[:n]-orig[:n],axis=1),[50,95,100]))
    tags=np.repeat(np.arange(len(shapes)),[h*w for i,h,w in shapes])
    body=f[f[:,0]>=n];cloth=f[f[:,0]<n]
    def bvh(t):return BVHTree.FromPolygons(v.tolist(),t.tolist(),all_triangles=True)
    s=bvh(cloth)
    hit=s.overlap(bvh(body))
    pairs=[(i,j) for i,j in s.overlap(s) if i<j and not set(cloth[i]).intersection(cloth[j])]
    print('body',len(hit),'self',len(pairs),Counter((int(tags[cloth[i,0]]),int(tags[cloth[j,0]])) for i,j in pairs).most_common(8))
    if (folder/'shirt.obj').exists() and stem!='start':
        vv,tt=read(folder,'../shirt')
        d=BVHTree.FromPolygons(vv.tolist(),tt.tolist(),all_triangles=True)
        actual=d.overlap(bvh(body))
        # Counts include seams whose two rims are separate surface patches.
        # Also count intersections where BOTH triangles are strictly interior.
        boundary=[]
        for _,rows,cols in shapes:
            mask=np.ones((rows,cols),bool)
            mask[1:-1,1:-1]=False
            boundary.extend(mask.ravel())
        rim=np.array(boundary)[cloth].any(axis=1)
        interior=sum(not rim[i] and not rim[j] for i,j in pairs)
        same=sum(int(tags[cloth[i,0]]==tags[cloth[j,0]]) for i,j in pairs)
        print('dense/body',len(actual),'same patch',same,'interior',interior)
        (folder/'collisions.json').write_text(json.dumps(dict(contact_skin=len(hit),self_pairs=len(pairs),
            same_patch=same,interior_pairs=interior,sampled_skin=len(actual),body_drift=float(abs(v[n:]-orig[n:]).max()))))
    if hit:
        centers=v[cloth[np.array(hit)[:,0]]].mean(1)
        print(Counter(map(tuple,(centers/30).round().astype(int).tolist())).most_common(8))
        np.save(folder/(stem+'_hits.npy'),cloth[np.array(hit)[:,0]])
if __name__=='__main__':
    root=Path(__file__).resolve().parents[2]/'artifacts/figure_fit/lab'
    for s in sys.argv[sys.argv.index('--')+1:]:
        tag,name,stem=s.split('/')
        check(root/tag/name,stem)
