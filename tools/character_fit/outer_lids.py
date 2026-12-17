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
        m = o.data
        i,j,k = np.array([t.vertices[:] for t in m.loop_triangles]).T
        def normals(q):
            return np.cross(q[j]-q[i],q[k]-q[i])
        n = normals(p)
        valid = (n*n).sum(1)>1e-10
        ratio = (n*normals(p+delta)).sum(1)[valid]/(n*n).sum(1)[valid]
        print(o.name, 'area',ratio.min(),ratio.max(), 'modified',np.count_nonzero(w))
        assert ratio.min()>.52 and ratio.max()<1.6
        d = delta/[2000*o.scale.x,2000*o.scale.x,-2000*o.scale.x]
        for data in [m.vertices]+([key.data for key in m.shape_keys.key_blocks] if m.shape_keys else []):
            coords = np.empty(p.size,dtype='f')
            data.foreach_get('co',coords)
            data.foreach_set('co',(coords+d.ravel()).astype('f'))
        m.update()
    after = anchors()
    assert np.array_equal(before['Pupil'],after['Pupil'])
    def record(points):
        return {k:v.round(3).tolist() for k,v in points.items()}
    result = dict(eyes=eyes,corners=corners,target=target.round(3).tolist(),
                  before=record(before),after=record(after))
    print(actor,result)
    (out/(actor+'_corners.js')).write_text('const '+actor+'Corners = '+json.dumps(result)+'\n',encoding='utf8')
