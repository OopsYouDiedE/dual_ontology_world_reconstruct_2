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
