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

    def geometry(o):
        if o.modifiers.get('Lid curvature'):
            return o.evaluated_get(bpy.context.evaluated_depsgraph_get()).data
        return o.data

    def project(o):
        mesh = geometry(o)
        data = mesh.shape_keys.key_blocks[0].data if mesh.shape_keys and mesh == o.data else mesh.vertices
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

    from eye_reference import EDGES, XS, ENDS, BROW_X, traced, spline
    from mathutils.bvhtree import BVHTree
    f = int(female)
    goal = np.zeros((2,53,2))
    goal[:,:50,0] = np.tile(XS,2)
    goal[:,:50,1] = (EDGES[f].reshape(2,-1)-(780 if f else 340))/5
    goal[:,50:] = ENDS[f]
    origin = np.array([300,pupil[1]])

    def measure():
        # First visible surface, including occlusion by skin and both liners.
        trees = []
        for o in col.objects:
            part = o.name.split('.')[1]
            if part not in ('Iris','Pupil','Limbus','Sclera','Glint','SOMA-X','Upper eyelid','Lower eyelid'):
                continue
            mesh = geometry(o)
            p = project(o)-[300,0,pupil[1]]
            tree = BVHTree.FromPolygons(p.tolist(),[t.vertices[:] for t in mesh.loop_triangles],all_triangles=True)
            trees.append((tree,part in ('Iris','Pupil','Limbus','Sclera','Glint')))
        def visible(x,z):
            return min((tree.ray_cast((x,-500,z),(0,1,0))[3] or 999,eye) for tree,eye in trees)[1]
        def bounds(x):
            hits = [z for z in np.arange(-13,15,.5) if visible(x,z)]
            if not hits:
                return None
            result = []
            for z,step in ((hits[0],-.5),(hits[-1],.5)):
                for _ in range(4):
                    step *= .5
                    if visible(x,z+step):
                        z += step
                result.append(z+step*.5)
            return result
        pts = np.zeros_like(goal)
        for side,sign in enumerate((-1,1)):
            for j,x in enumerate(XS):
                a,b = bounds(x*sign)
                pts[side,j] = x,a
                pts[side,j+25] = x,b
            for j,scan in enumerate((np.arange(25,38,.25),np.arange(93,78,-.25))):
                for x in scan:
                    edge = bounds(x*sign)
                    if edge:
                        pts[side,50+j] = x,np.mean(edge)
                        break
                else:
                    raise ValueError('Missing canthus')
            pts[side,52] = (anchors()['Upper eyelid'][side]-origin)*[sign,1]
        return pts

    old = measure()
    # Regularised anisotropic RBF. The eye stays fixed inside the socket.
    src = old.mean(0)
    diff = goal.mean(0)-src
    def weights(q):
        r = (q[:,None,:]-src)/[13,10]
        return np.exp(-.5*(r*r).sum(2))
    coeff = np.linalg.solve(weights(src)+np.diag([.28]*50+[.12,.12,.32]),diff[:,1])
    for o in objs:
        part = o.name.split('.')[1]
        if part=='Pupil':
            continue
        p = project(o)
        x,y,z = p.T
        q = np.column_stack((abs(x-300),z-pupil[1]))
        active = (q[:,0]<145)&(abs(q[:,1])<55)&(y<-65)
        a,b = q[active].T
        delta = np.zeros_like(p)
        fade = np.exp(-((y[active]+139)/35)**4)
        dz = weights(q[active])@coeff
        dx = np.zeros_like(a)
        for j in [50,51]:
            t = np.exp(-.5*(((a-src[j,0])/11)**2+((b-src[j,1])/12)**2))
            dx += t*diff[j,0]
        if part=='Upper eyelid':
            t = np.clip((a-83)/11,0,1)**2
            dx += 3*t
            dz -= 2*t
        delta[active,0] = np.sign(x[active]-300)*fade*1.9*np.tanh(dx/3.8)
        delta[active,2] = fade*2.1*np.tanh(dz/3.8)
        deform(o,p,delta)
    # Move the medial junction as a neighbourhood, avoiding a sharp pull
    # on the first row of triangles. Keep the globe and nose bridge fixed.
    medial = measure()[:,50].mean(0)
    residual = goal[:,50].mean(0)-medial
    for o in objs:
        if o.name.split('.')[1]=='Pupil':
            continue
        p = project(o)
        x,y,z = p.T
        r = ((abs(x-300)-medial[0])/7)**2+((z-pupil[1]-medial[1])/13)**2
        falloff = np.exp(-.5*r-((y+139)/36)**4)*np.clip(abs(x-300)/16,0,1)
        delta = np.zeros_like(p)
        delta[:,0] = np.sign(x-300)*falloff*residual[0]*.49
        delta[:,2] = falloff*residual[1]*.31
        deform(o,p,delta)
    new = measure()
    edges,ends,arches = traced(f)
    old = new
    goal[:,:50,1] = edges.reshape(2,-1)
    goal[:,50:] = ends
    # Fair the underlying socket independently from the ink geometry.
    # Keep the cornea fixed. Only move skin within the periorbital region.
    src = old.mean(0)[:52]
    residual = goal.mean(0)[:52]-src
    def basis(q):
        r = (q[:,None]-src)/[9,8]
        return np.exp(-.5*(r*r).sum(2))
    C = np.linalg.solve(basis(src)+np.diag([.42]*50+[.22,.32]),residual)
    for o in objs:
        if o.name.split('.')[1]!='SOMA-X':
            continue
        p = project(o)
        x,y,z = p.T
        q = np.column_stack((abs(x-300),z-pupil[1]))
        mask = (q[:,0]<132)&(abs(q[:,1])<50)&(y<-70)
        weight = np.exp(-((y[mask]+138)/36)**4)*np.minimum(1,q[mask,0]/15)
        offset = np.tanh((basis(q[mask])@C)/2)*[1.1,1.65]
        delta = np.zeros_like(p)
        delta[mask,0] = np.sign(x[mask]-300)*weight*offset[:,0]
        a,b = q[mask].T
        seat = np.exp(-((a-44)/10)**2)+.65*np.exp(-((a-58)/9)**2)
        offset[:,1] += (1.65 if f else .85)*seat*np.exp(-((b-11)/9)**2)
        delta[mask,2] = weight*offset[:,1]
        deform(o,p,delta)

    # The two liners are tubes of 19 rings. Fair their centre paths, then
    # seat each ring's inner edge on the fitted curve without flattening it.
    for o in objs:
        part = o.name.split('.')[1]
        if not part.endswith('eyelid'):
            continue
        upper = part=='Upper eyelid'
        p = project(o)
        rings = p.reshape(19,6,3)
        center = rings.mean(1)
        x = abs(center[:,0]-300)
        assert np.all(np.diff(x)>0)
        margin = (rings[:,:,2].max(1) if upper else rings[:,:,2].min(1))-pupil[1]
        tx = np.r_[ends[:,0,0].mean(),XS,ends[:,1,0].mean()]
        ty = np.r_[ends[:,0,1].mean(),edges[:,int(not upper)].mean(0),ends[:,1,1].mean()]
        target = spline(tx,ty,x,26)
        fade = np.clip((86-x)/7,0,1)
        move = np.zeros_like(center)
        move[:,2] = fade*2.9*np.tanh((target-margin)/3)
        if not upper:
            move[:,2] -= (.58 if f else .51)*np.exp(-((x-40)/11)**2)
        t = np.arange(19)
        for axis in range(3):
            v = center[:,axis]+move[:,axis]
            move[:,axis] += .7*(spline(t,v,t,1.6)-v)
        if upper:
            tip = ends[:,2].mean(0)
            move[:,0] += np.sign(center[:,0]-300)*np.clip((x-85)/9,0,1)**2*min(2,tip[0]-x[-1])
        delta = np.repeat(move,6,axis=0)
        if upper:
            # Keep the leading edge seated after subdivision rounds the band.
            above = rings[:,:,2].max(1)[:,None]-rings[:,:,2]
            delta[:,2] -= (.21*above*np.exp(-((x[:,None]-69)/20)**4)).ravel()
        else:
            below = rings[:,:,2]-rings[:,:,2].min(1)[:,None]
            delta[:,2] += (.36*below*np.exp(-((x[:,None]-36)/10)**2)).ravel()
        deform(o,p,delta)
        bpy.context.view_layer.objects.active = o
        mod = o.modifiers.new('Lid curvature','SUBSURF')
        mod.levels = mod.render_levels = 2
    bpy.context.view_layer.update()
    new = measure()
    for pts in (old,new):
        err = np.linalg.norm(pts-goal,axis=2)/2
        print(actor,'aperture',err[:,:52].mean(),'ends',pts[1,50:],flush=True)
    def max_turn(points):
        arcs = points[:,:50].reshape(2,2,25,2)
        dx,dz = np.diff(arcs,axis=2).transpose(3,0,1,2)
        return np.max(abs(np.diff(np.degrees(np.arctan2(dz,dx)),axis=2)),axis=2)
    print(actor,'peak turn degrees',max_turn(old),max_turn(new))
    assert np.all(max_turn(new)<max_turn(old))
    assert np.linalg.norm(new[:,:52]-goal[:,:52]) < np.linalg.norm(old[:,:52]-goal[:,:52])
    assert np.array_equal(before['Pupil'],anchors()['Pupil'])
    def screen(pts):
        return (pts*np.array([[[-1,1]],[[1,1]]])+origin).round(3).tolist()
    brows = np.zeros((2,44,2))
    brows[:,:,0] = np.tile(BROW_X,2)
    brows[:,:,1] = arches.reshape(2,44)
    result = dict(eyes=eyes,scale=scale,cy=pupil[1],goal=screen(goal),brows=screen(brows),
                  before=screen(old),after=screen(new))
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
