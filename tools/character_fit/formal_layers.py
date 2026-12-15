"""Static contact correction on original topology after B-spline displacement transfer."""
from formal_fit import Net,lab,skin,v,skinF,read,save,np,json,sys,ramp
from scipy.spatial import ConvexHull
from scipy.ndimage import gaussian_filter,map_coordinates
from scipy.sparse.csgraph import connected_components
from scipy.sparse import coo_matrix

def envelope(points,tri,lo,hi,limit):
    # Sample horizontal convex sections, interpolated periodically in azimuth.
    edges=points[tri[:,[0,1,1,2,2,0]].reshape(-1,2)]
    dirs=np.c_[np.cos(np.arange(180)*np.pi/90),np.sin(np.arange(180)*np.pi/90)]
    radii=[]
    for z in range(lo,hi+1,4):
        a,b=edges[(edges[:,0,2]<=z)&(edges[:,1,2]>z)].transpose(1,0,2)
        p=a+(b-a)*((z-a[:,2])/(b[:,2]-a[:,2]))[:,None]
        p=p[np.abs(p[:,0])<limit,:2]
        h=ConvexHull(p).equations
        radii.append((-h[:,2:]/np.maximum(h[:,:2]@dirs.T,1e-7)).min(0))
    field=gaussian_filter(np.array(radii),[1.5,1],mode=['nearest','wrap'])
    field=np.c_[field,field[:,0]]
    def sample(p):
        return map_coordinates(field,[(p[:,2]-lo)/4,np.arctan2(p[:,1],p[:,0])*90/np.pi%180],order=1,mode='nearest')
    return sample

def radius(p):return np.linalg.norm(p[:,:2],axis=1)

def radial(p,r):
    q=p.copy()
    q[:,:2]*=(r/np.maximum(radius(p),.01))[:,None]
    return q

def press(x,t):
    # Press only the section below the waistband, not the hands or sleeves.
    layout=json.loads((lab/'bs07/plain/layout.json').read_text())
    body_end=sum((3*h-5)*(3*w-5) for i,h,w in layout if i<4)
    ids=np.where(x[:body_end,2]<1186)[0]
    p=x[ids]
    h=ramp((1186-p[:,2])/55)
    x[ids]=radial(p,radius(p)*(1-h)+(waist(p)+2.8)*h)
    return x

def reconcile(net,p):
    a,b=net.pairs.T
    _,group=connected_components(coo_matrix((np.ones(len(a)),(a,b)),shape=(len(p),len(p))),directed=False)
    return np.stack([np.bincount(group,q)[group]/np.bincount(group)[group] for q in p.T],axis=1)

def trousers(net,p):
    q=p.copy()
    for k,g in net.grids.items():
        a=p[g.ravel()]
        z=a[:,2]
        layer=waist(a)
        r=radius(a)
        if k.startswith(('front','back')):
            # The shell must leave space for shirt, lining and pocket bag.
            target=np.maximum(layer+11,r)
            target=r+(target-r)*ramp((z-846)/69)
        else:
            off=np.full(g.shape,7.)
            if k.startswith('bag'):
                off[:,:14]=8.4
                off[:,14:]=6.3
                off[:,14]=7.3
                off[:16,0]=11
                off[:16,-1]=11
            if k.startswith('facing'):off[:,-1]=11
            if k.startswith('lining'):off[-1]=11
            if k.startswith('fly'):
                off[:]=6 if k.endswith('R') else 8
                off[:,0]=11
            target=layer+off.ravel()
        q[g.ravel()]=radial(a,target)
    return q

def diffuse(t,x,steps):
    i,j=np.concatenate([t[:,[0,1]],t[:,[1,2]],t[:,[2,0]]]).T
    A=coo_matrix((np.ones(len(i)),(i,j)),shape=(len(x),len(x))).tocsr()
    A=(A+A.T).tocsr()
    degree=np.maximum(1,A.sum(axis=1).A)
    for _ in range(steps):
        x=.5*x+.5*(A@x)/degree
    return x

def compress(shirt,t):
    # Reduce bulk below the coat on sleeve and torso panels. Leave the bib loose.
    p=shirt.copy()
    y=p[:,1]
    strength=ramp((p[:,2]-1110)/53)
    strength*=1-(1-ramp((abs(p[:,0])-25)/64))*ramp((-y-30)/55)
    strength*=1-ramp((p[:,2]-1430)/38)
    sleeve=(abs(p[:,0])>205)
    strength[sleeve]=ramp((p[sleeve,2]-912)/43)
    h,n=skin.project(p)
    vec=p-h
    length=np.linalg.norm(vec,axis=1)
    delta=vec*(np.minimum(0,5/np.maximum(length,.1)-1)*strength)[:,None]
    p+=diffuse(t,delta,5)
    # Lift the shirt's armpit fold into the narrower part of the axilla.
    ax=ramp((48-abs(abs(p[:,0])-155))/32)*ramp((85-abs(p[:,1]-12))/54)
    p[:,2]+=ax*44*ramp((p[:,2]-1140)/67)*ramp((1330-p[:,2])/95)
    for _ in range(4):
        h,n=skin.project(p)
        gap=((p-h)*n).sum(1)
        ids=(gap<2.6)&(strength>0)
        p[ids]+=(2.6-gap[ids,None])*n[ids]
    return p

def coat(net,p,base,shirt):
    from scipy.spatial import cKDTree
    # Local clearance from the shirt along skin normals, smoothing displacement only.
    trousers,_=read(base,'trouser')
    samples=np.vstack([shirt,trousers])
    tree=cKDTree(samples)
    x=p.copy()
    for _ in range(5):
        h,n=skin.project(x)
        d,j=tree.query(x,k=16)
        q=samples[j]-x[:,None,:]
        dot=(q*n[:,None,:]).sum(2)
        lateral=np.sqrt(np.maximum(0,d*d-dot*dot))
        desired=np.max(np.where((d<28)&(lateral<10),dot+5-.18*lateral,0),axis=1)
        desired=np.clip(desired,0,8)
        delta=desired[:,None]*n
        x+=.25*delta+.75*diffuse(net.t,delta,4)
        x=reconcile(net,x)
    # A lower scye on the outer layer, smoothly blended into the torso.
    ax=ramp((49-abs(abs(x[:,0])-155))/32)*ramp((82-abs(x[:,1]-12))/46)
    x[:,2]-=ax*13*ramp((x[:,2]-1120)/91)*ramp((1345-x[:,2])/76)
    # Separate sleeve and torso on opposite sides of the armhole seam.
    for name,grid in net.grids.items():
        if name.startswith(('lapel','skirt','upper_collar','under_collar')):continue
        ids=grid.ravel()
        side=1 if name.startswith(('upper','under')) else -1
        pos=x[ids]
        u=np.abs(pos[:,0])
        w=ramp((92-np.abs(pos[:,1]-8))/42)*ramp((1335-pos[:,2])/69)*ramp((pos[:,2]-1100)/70)
        x[ids,0]+=np.sign(pos[:,0])*side*w*np.maximum(0,5-side*(u-156))
    x=reconcile(net,x)
    for name,grid in net.grids.items():
        if name.startswith(('front','side','under_')) and 'collar' not in name:
            a=x[grid].copy()
            for _ in range(6):
                a[1:-1,1:-1]=.25*(a[1:-1,2:]+a[1:-1,:-2]+a[:-2,1:-1]+a[2:,1:-1])
            w=ramp((x[grid][:,:,2]-973)/54)
            if name.startswith('front'):
                w*=1-.68*ramp((x[grid][:,:,2]-1350)/60)
            x[grid]+=(a-x[grid])*w[:,:,None]
    # Keep collar cloth as a laminate with two independently indexed faces.
    top=net.grids['upper_collar']
    under=np.c_[net.grids['under_collar_L'][:,::-1],net.grids['under_collar_R'][:,1:]]
    mid=(x[top]+x[under])*.5
    for _ in range(4):
        mid[1:-1,1:-1]=.25*(mid[1:-1,2:]+mid[1:-1,:-2]+mid[:-2,1:-1]+mid[2:,1:-1])
    # Smooth a folded collar roll from the neckline to its free edge.
    roots=mid[0].copy()
    for _ in range(3):
        roots[1:-1]=.25*(roots[:-2]+2*roots[1:-1]+roots[2:])
    outward=roots.copy()
    outward[:,2]=0
    outward/=np.maximum(1,np.linalg.norm(outward,axis=1,keepdims=True))
    for j,(dr,dz) in enumerate([(0,0),(3,9),(10,16),(19,15),(27,10),(33,2),(39,-6),(45,-14)]):
        mid[j]=roots+dr*outward+[0,0,dz]
    norm=np.cross(np.gradient(mid,axis=0),np.gradient(mid,axis=1))
    norm/=np.maximum(1,np.linalg.norm(norm,axis=2,keepdims=True))
    norm[[0,-1]]=0
    norm[:,[0,-1]]=0
    x[top]=mid+.6*norm
    x[under]=mid-.6*norm
    x[net.grids['under_collar_R'][:,0]]=x[under[:,13]]
    return x

def relax(net,p):
    # Minimize in-plane distortion in the subspace of exactly paired seam positions.
    from scipy.optimize import minimize
    from scipy.sparse import eye
    a,b=net.pairs.T
    n,g=connected_components(coo_matrix((np.ones(len(a)),(a,b)),shape=(len(p),len(p))),directed=False)
    ids=np.unique(g,return_index=True)[1]
    e=np.vstack([net.edges,net.diag])
    I=eye(n,format='csr')
    D=I[g[e[:,0]]]-I[g[e[:,1]]]
    l=np.linalg.norm(net.flat[e[:,0]]-net.flat[e[:,1]],axis=1)
    weight=np.where(np.arange(len(l))<len(net.edges),1.,.42)
    z=p[ids]
    def objective(x):
        x=x.reshape(-1,3)
        u=D@x
        h=np.maximum(1e-6,np.linalg.norm(u,axis=1))
        d=x-z
        return (.5*((weight*(h-l)**2).sum()+.12*(d*d).sum()),
                (.12*d+D.T@(u*(weight*(h-l)/h)[:,None])).ravel())
    return minimize(objective,z.ravel(),method='L-BFGS-B',jac=True,options=dict(maxiter=50)).x.reshape(-1,3)[g]

def protect(net,p):
    for _ in range(4):
        p=reconcile(net,p)
        hit,n=skin.project(p)
        r=np.sum((p-hit)*n,axis=1)
        ids=(r<2.5)&(np.linalg.norm(hit-p,axis=1)<24)
        if not np.any(ids):break
        p[ids]+=(2.5-r[ids,None])*n[ids]
    return reconcile(net,p)

if __name__=='__main__':
    tag,key,*cases=sys.argv[1:]
    base=lab/tag
    waist=envelope(v,skinF,844,1200,180)
    net=Net(key)
    shirt,t=read(base,'shirt')
    shirt=press(shirt,t) if key=="trouser" else compress(shirt,t)
    for case in cases:
        d=base/key/case
        raw=d/'raw'
        raw.mkdir(exist_ok=True)
        if not (raw/(key+'.xyz')).exists():save(raw,key,*read(d,key))
        p,f=read(raw,key)
        x=trousers(net,p) if key=='trouser' else coat(net,relax(net,reconcile(net,p)),base,shirt)
        x=protect(net,x)
        print(case,'correction P95',np.percentile(np.linalg.norm(x-p,axis=1),95))
        save(d,key,x,f)
        save(d,'shirt',shirt,t)
