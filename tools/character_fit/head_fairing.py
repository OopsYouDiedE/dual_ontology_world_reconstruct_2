"""Symmetric rest-pose fairing of the SOMA-X head without remeshing."""
import numpy as np
from mathutils.kdtree import KDTree


def fair_head(obj, female):
    mesh = obj.data
    points = np.array([v.co[:] for v in mesh.vertices])
    x,y,z = points.T*1000
    x = abs(x)
    eye = 1516 if female else 1635
    lip = 1469 if female else 1583
    nose = 1482 if female else 1597
    floor = 1380 if female else 1480
    ids = np.flatnonzero(z > floor)
    tree = KDTree(len(ids))
    for i in ids:
        tree.insert(points[i], int(i))
    tree.balance()
    reflect = np.array([-1,1,1])
    pairs = [tree.find(points[i]*reflect) for i in ids]
    mirror = np.array([p[1] for p in pairs])
    assert len(set(mirror)) == len(ids) and max(p[2] for p in pairs)<1e-6

    # Smooth the displacement field around landmarks. Lock eye openings,
    # mouth seam, nostrils and the lower boundary of the neck.
    def ramp(t):
        t = np.clip(t,0,1)
        return t*t*(3-2*t)

    def guard(cx,cy,cz,rx,ry,rz):
        r = np.sqrt(((x-cx)/rx)**2+((y-cy)/ry)**2+((z-cz)/rz)**2)
        return ramp((r-.8)/.65)

    weight = ramp((z-floor)/45)
    weight *= guard(27,-68,eye,19,16,9)
    weight *= guard(0,-70,lip,21,19,4)
    weight *= guard(0,-84,nose,14,16,6)
    weight *= 1-.76*ramp((x-51)/9)*ramp((41-abs(y))/15)
    weight *= 1-.66*ramp((z-eye-15)/30)
    edges = np.array([e.vertices[:] for e in mesh.edges])
    src,dst = np.concatenate([edges,edges[:,::-1]]).T
    lengths = np.linalg.norm(points[src]-points[dst],axis=1)
    coeff = 1/np.maximum(lengths,.0001)
    coeff /= np.bincount(src,weights=coeff)[src]

    def laplacian(p):
        return np.stack([np.bincount(src,weights=coeff*axis[dst])
                         for axis in p.T],axis=1)-p

    # Alternate diffusion and partial volume restoration. Limit movement in
    # millimetres to prevent the sparse neck loops from pulling inwards.
    p = points.copy()
    for _ in range(7):
        for step in (.54,-.32):
            p += step*weight[:,None]*laplacian(p)
    shift = p-points
    shift[ids] = (shift[ids]+shift[mirror]*reflect)/2
    limit = .0016
    shift *= np.minimum(1,limit/np.maximum(np.linalg.norm(shift,axis=1),1e-10))[:,None]
    assert np.max(abs(shift[z<=floor])) == 0
    assert np.max(abs((points+shift)[ids]-(points+shift)[mirror]*reflect))<1e-6
    print(obj.name,'head displacement mm',np.percentile(
        np.linalg.norm(shift[ids],axis=1)*1000,[50,95,100]))
    for key in mesh.shape_keys.key_blocks:
        coords = np.empty(points.size,dtype='f')
        key.data.foreach_get('co',coords)
        key.data.foreach_set('co',(coords+shift.ravel()).astype('f'))
    mesh.vertices.foreach_set('co',(points+shift).astype('f').ravel())
    mesh.update()
    if mesh.has_custom_normals:
        # Zero requests Blender's geometry normals, also after shape-key
        # evaluation. Keep the authored split normals below the neck.
        loop_ids = np.array([loop.vertex_index for loop in mesh.loops])
        custom = mesh.attributes['custom_normal'].data
        for i in np.flatnonzero(z[loop_ids]>floor):
            custom[int(i)].value = (0,0)
        mesh.update()

def fit_contours(collection, female):
    """Regularized Gaussian interpolation in the two calibrated camera planes."""
    eye = 292 if female else 271
    tip = 359 if female else 345
    lip = 390 if female else 381
    # Half-mm coordinates (lateral, profile, frontal row, vertical correction).
    # Sample both lid arcs. The pupil, brow, R/L cheek and lip are guards.
    controls = [
        (31,164,eye-3,4.5), (42,159,eye-9,1),
        (56,156,eye-10,-1.0 if female else -2.5),
        (70,158,eye-10,-1), (86,165,eye-5,-.5),
        (42,164,eye+9,1), (56,163,eye+13,-1.4),
        (72,165,eye+9,-1), (56,164,eye,0),
        (24,135,eye-25,0), (66,144,eye-36,0),
        (92,175,eye+30,0), (53,150,eye+34,0),
        (0,137,eye,0), (0,129,eye+24,-1.5),
        (0,120,tip-16,-3.5), (0,112,tip,-5),
        (18,134,tip+3,-2.5), (0,134,tip+11,-2),
        (0,132,lip-6,0), (35,161,lip-4,0), (0,145,436,0)]
    samples = np.array(controls + [(-x,y,z,d) for x,y,z,d in controls if x])
    def kernel(p):
        delta = (p[:,None,:]-samples[None,:,:3])/[23,36,20]
        return np.exp(-np.einsum('ijk,ijk->ij',delta,delta))
    weights = np.linalg.solve(kernel(samples[:,:3])+.12*np.eye(len(samples)),samples[:,3])
    unit = 2000*(1.65/1.622 if female else 1.75/1.749)
    for obj in collection.objects:
        if obj.name.split('.')[1] not in ('SOMA-X','Upper eyelid','Lower eyelid'):
            continue
        mesh = obj.data
        p = np.array([v.co[:] for v in mesh.vertices])
        projected = (p+np.array([0,0,obj.location.z]))*[unit,unit,-unit]
        projected += [0,300,3340 if female else 3520]
        ids = np.where((projected[:,2]<480)&(projected[:,1]<270))[0]
        shift = np.zeros_like(p)
        shift[ids,2] = -kernel(projected[ids])@weights/unit
        q = p+shift
        # Check every triangle, including the hidden socket lining.
        i,j,k = np.array([t.vertices[:] for t in mesh.loop_triangles]).T
        def normals(a):
            return np.cross(a[j]-a[i],a[k]-a[i])
        before,after = normals(p),normals(q)
        valid = np.linalg.norm(before,axis=1)>1e-12
        ratio = (before*after).sum(1)[valid]/(before**2).sum(1)[valid]
        print(obj.name,'controls',len(samples),'projected area ratio',ratio.min(),ratio.max(),
              'peak mm',abs(shift).max()*unit/2)
        assert ratio.min()>.65 and ratio.max()<1.35 and abs(shift).max()*unit<6
        if mesh.shape_keys:
            for key in mesh.shape_keys.key_blocks:
                coords = np.empty(p.size,dtype='f')
                key.data.foreach_get('co',coords)
                key.data.foreach_set('co',(coords+shift.ravel()).astype('f'))
        mesh.vertices.foreach_set('co',q.astype('f').ravel())
        mesh.update()
