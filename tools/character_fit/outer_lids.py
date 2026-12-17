"""Fit the outer lids in the portrait cameras. All coordinates below are half-mm."""
import bpy
import numpy as np
import json


def correct(col, female, out):
    actor = col.name
    # Independent front-sheet landmarks, in image left to right order.
    eyes, corners, chin = (
        ([(238,256),(342,254)], [(205,251),(375,248)], (294,402)) if female else
        ([(255,244),(367,240)], [(220,245),(400,237)], (318,425)))
    objs = [o for o in col.objects if o.name.split('.')[1] in
            ('SOMA-X', 'Pupil', 'Upper eyelid', 'Lower eyelid')]

    def project(o):
        mesh = o.data
        data = mesh.shape_keys.key_blocks[0].data if mesh.shape_keys else mesh.vertices
        p = np.array([v.co[:] for v in data])
        return (p*o.scale.x+[0,0,o.location.z])*[2000,2000,-2000]+[300,0,3340 if female else 3520]

    def anchors():
        result = {}
        for part in ('Pupil','Lower eyelid','Upper eyelid'):
            coords = []
            for o in objs:
                if o.name.split('.')[1] != part:
                    continue
                p = project(o)
                anchor = p.mean(0) if part == 'Pupil' else p[abs(p[:,0]-300).argmax()]
                coords.append(anchor[[0,2]])
            result[part] = np.array(sorted(coords,key=lambda v:v[0]))
        return result

    before = anchors()
    pupil = before['Pupil'].mean(0)
    center = np.mean(eyes,0)
    u = np.subtract(*eyes[::-1])
    u = u / np.linalg.norm(u)
    rotation = np.array([u,[-u[1],u[0]]]).T
    scale = (449-pupil[1])/((chin-center)@rotation)[1]
    target = (corners-center)@rotation*scale+pupil
    anchor = before['Lower eyelid']
    half = np.array([-1,1])
    shift = np.array([np.mean((target[:,0]-anchor[:,0])*half), np.mean(target[:,1]-anchor[:,1])])
    shift *= min(.87,4.4/np.linalg.norm(shift))
    cx,cz = np.mean(abs(anchor[:,0]-300)),anchor[:,1].mean()
    for o in objs:
        if o.name.split('.')[1]=='Pupil':
            continue
        p = project(o)
        x,y,z = p.T
        # Compact C2 kernel in the orbital rim. Protect the pupil and inner arc.
        r = np.sqrt(((abs(x-300)-cx)/43)**2+((z-cz)/36)**2+((y+136)/48)**2)
        t = np.clip((abs(x-300)-65)/18,0,1)
        w = np.maximum(1-r,0)**3*(1+3*r)*t*t*(3-2*t)
        delta = w[:,None]*np.column_stack([np.sign(x-300)*shift[0],x*0,x*0+shift[1]])
        deform(o,p,delta)

    # Manual inner edges of the visible lid bands in the registered 2x proof.
    # Columns run from nasal to temporal. Rows are left upper/lower, right upper/lower.
    rows = ([
        [535,526,521,518,517,518,519,522,526],
        [547,548,549,551,552,552,549,543,535],
        [534,526,520,518,517,517,518,520,523],
        [547,548,549,550,550,548,545,540,533]
    ] if female else [
        [210,201,197,196,196,197,198,201,205],
        [225,227,229,230,231,231,229,225,217],
        [209,201,197,195,194,194,196,198,201],
        [224,225,227,229,230,229,227,223,216]
    ])
    stations = np.arange(34,83,6)
    goal = np.empty((2,19,2))
    for side,sign in enumerate((-1,1)):
        goal[side,:18,0] = 300+sign*np.tile(stations,2)
        goal[side,:18,1] = pupil[1]+(np.ravel(rows[side*2:side*2+2])-(532 if female else 210))/2
        goal[side,-1] = target[side]

    def sample():
        values = anchors()
        pairs = np.empty_like(goal)
        for o in objs:
            part = o.name.split('.')[1]
            if part not in ('Upper eyelid','Lower eyelid'):
                continue
            p = project(o)[:,[0,2]]
            side = int(p[:,0].mean()>300)
            upper = part=='Upper eyelid'
            a,b = p[np.array([e.vertices[:] for e in o.data.edges])].transpose(1,0,2)
            for i,x in enumerate(300+(2*side-1)*stations):
                mask = (a[:,0]-x)*(b[:,0]-x)<0
                l,r = a[mask],b[mask]
                z = l[:,1]+(x-l[:,0])*(r[:,1]-l[:,1])/(r[:,0]-l[:,0])
                pairs[side,i if upper else i+9] = x,z.max() if upper else z.min()
        pairs[:,-1] = values['Lower eyelid']
        values['rim'] = pairs
        return values

    before = sample()
    # One symmetric, regularized displacement field for lids and underlying skin.
    src = before['rim'].mean(0)
    src[:,0] = abs(before['rim'][:,:,0]-300).mean(0)
    dz = (goal-before['rim']).mean(0)[:,1]
    def kernel(xz):
        r = (xz[:,None,:]-src)/[14,12]
        return np.exp(-.5*(r*r).sum(2))
    coeff = np.linalg.solve(kernel(src)+.19*np.eye(len(src)),dz)
    for o in objs:
        if o.name.split('.')[1]=='Pupil':
            continue
        p = project(o)
        x,y,z = p.T
        q = np.column_stack((abs(x-300),z))
        w = np.exp(-((y+139)/29)**4)
        shift = kernel(q)@coeff*w
        # At the canthus both bands project to nearly the same pixels but are
        # separate surfaces. Fit each band to its own rim near the junction.
        part = o.name.split('.')[1]
        if part.endswith('eyelid'):
            idx = list(range(9) if part=='Upper eyelid' else range(9,18))+[18]
            basis = kernel(src[idx])[:,idx]
            own = kernel(q)[:,idx]@np.linalg.solve(basis+.09*np.eye(len(idx)),dz[idx])
            blend = np.clip((q[:,0]-54)/28,0,1)
            shift += blend*blend*(3-2*blend)*(own-shift)
        delta = np.zeros_like(p)
        delta[:,2] = 4*np.tanh(shift/4)
        deform(o,p,delta)
    after = sample()
    for stage in [before,after]:
        print(actor,'rim mm',np.linalg.norm(goal-stage['rim'],axis=2).mean()/2)
    assert np.linalg.norm(goal-after['rim']) < np.linalg.norm(goal-before['rim'])
    assert np.array_equal(before['Pupil'],after['Pupil'])
    def record(points):
        return {k:v.round(3).tolist() for k,v in points.items()}
    result = dict(rim=goal.round(3).tolist(),eyes=eyes,corners=corners,target=target.round(3).tolist(),
                  before=record(before),after=record(after))

    (out/(actor+'_corners.js')).write_text('const '+actor+'Corners = '+json.dumps(result)+'\n',encoding='utf8')


def deform(o,p,delta):
    m = o.data
    i,j,k = np.array([t.vertices[:] for t in m.loop_triangles]).T
    def normals(q):
        return np.cross(q[j]-q[i],q[k]-q[i])
    n = normals(p)
    valid = (n*n).sum(1)>1e-10
    ratio = (n*normals(p+delta)).sum(1)[valid]/(n*n).sum(1)[valid]
    print(o.name, 'area',ratio.min(),ratio.max(), 'modified',np.count_nonzero(delta))
    assert ratio.min()>.52 and ratio.max()<1.6
    d = delta/[2000*o.scale.x,2000*o.scale.x,-2000*o.scale.x]
    for data in [m.vertices]+([key.data for key in m.shape_keys.key_blocks] if m.shape_keys else []):
        coords = np.empty(p.size,dtype='f')
        data.foreach_get('co',coords)
        data.foreach_set('co',(coords+d.ravel()).astype('f'))
    m.update()
