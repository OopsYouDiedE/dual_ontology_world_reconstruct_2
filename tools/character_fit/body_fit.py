"""Fit body silhouettes in 900 px orthographic sheet space. No rig or UV changes."""
import json
import numpy as np
from mathutils.kdtree import KDTree

# Model row, drawing row, front left/right, profile anterior/posterior,
# rear left/right. Arm rows use the outer span, excluding the torso in profile.
NAMES = '肩外缘 上臂外缘 肘外缘 前臂外缘 肋弓 上腰 腰线 髂嵴 髋外缘 大腿根 大腿上段 大腿下段 膝外缘 小腿上段 腿肚 小腿下段 踝上'.split()
SECTIONS = [
    [(210,211,230,450,729,819,1069,1292),
     (290,302,210,470,753,802,1049,1312),
     (330,349,194,486,759,797,1033,1328),
     (385,415,173,505,747,788,1014,1348),
     (290,300,269,412,707,810,1108,1252),
     (310,325,278,403,708,803,1117,1243),
     (334,356,282,399,710,794,1121,1239),
     (385,410,273,408,705,800,1112,1249),
     (425,470,259,422,702,818,1098,1262),
     (470,521,254,428,705,805,1092,1268),
     (495,551,252,429,708,804,1091,1269),
     (555,635,262,419,724,793,1099,1260),
     (585,682,262,418,730,794,1099,1260),
     (650,735,253,427,743,808,1089,1269),
     (685,769,248,432,744,814,1082,1276),
     (749,843,256,423,754,802,1090,1268),
     (800,900,262,417,756,796,1097,1262)],
    [(240,314,98,338,501,609,790,1037),
     (300,402,87,346,532,591,780,1046),
     (342,484,71,362,538,582,763,1063),
     (395,570,50,382,523,567,741,1081),
     (320,427,145,291,460,587,838,988),
     (335,454,150,285,461,581,844,982),
     (352,483,155,280,465,580,849,977),
     (395,556,127,308,465,599,821,1005),
     (435,616,110,325,476,626,803,1021),
     (480,680,98,337,472,607,790,1032),
     (505,720,100,335,472,599,792,1029),
     (565,840,121,313,494,589,812,1008),
     (600,900,122,311,504,585,814,1005),
     (670,959,111,322,520,595,802,1014),
     (710,1016,101,332,524,609,791,1024),
     (750,1070,105,326,530,605,795,1020),
     (805,1185,117,312,536,588,806,1005)]
]


def fit_body(obj, female, out):
    mesh = obj.data
    keys = mesh.shape_keys.key_blocks
    basis = np.array([v.co[:] for v in keys[0].data])
    unit = (1.65/1.622 if female else 1.75/1.749)*900/1.91
    p = (basis+[0,0,obj.location.z])*[unit,unit,-unit]+[0,0,450+.89*900/1.91]
    x,y,z = p.T
    edges = np.array([e.vertices[:] for e in mesh.edges])
    sections = SECTIONS[int(female)]
    # Smooth separator through empty space between limb and flank.
    split = np.interp(z,[260,300,370,440,530],[64,66,77,102,110] if female else [76,75,88,105,110])

    def measure(points):
        a,b = points[edges].transpose(1,0,2)
        result = []
        for i,(row,*_) in enumerate(sections):
            ok = (a[:,2]>row) != (b[:,2]>row)
            u,v = a[ok],b[ok]
            ring = u+(v-u)*((row-u[:,2:])/(v-u)[:,2:])
            boundary = split[np.argmin(abs(z-row))]
            if i:
                ring = ring[(abs(ring[:,0])>boundary) == (i<4)]
            result.append([abs(ring[:,0]).max(),ring[:,1].min(),ring[:,1].max()])
        return np.array(result)

    old = measure(p)
    rows,_,l,r,an,po,bl,br = np.array(sections).T
    # Scale using chin-to-floor, not the ponytail. Average both spans and
    # remove lateral drift. Side depth hidden by arms gets less influence.
    scale = 678/1051 if female else 720/845
    width = (r-l+br-bl)*scale/4
    depth = (po-an)*scale
    radii = (old[:,2]-old[:,1])/2
    dx = np.clip((width-old[:,0])*.46,-4,4)
    dy = np.clip((depth/2-radii)*.38,-3,3)
    dy[4:9] *= .55
    # The arm obscures the rear waist. Never fit depth to an inferred edge.
    dy[6] = 0
    if female:
        dy[5] = 0
    dy[0] = 0
    # Regularized, anisotropic Gaussian interpolation along each chain.
    # Boundary guards keep head, hands, feet and the knee transition stable.
    def ramp(t):
        t = np.clip(t,0,1)
        return t*t*(3-2*t)

    def field(ids, guards, sigma):
        centers = np.r_[rows[ids],guards]
        def kernel(q):
            return np.exp(-((q[:,None]-centers)/sigma)**2)
        values = np.zeros((len(centers),2))
        values[:len(rows[ids])] = np.c_[dx[ids],dy[ids]]
        return kernel(z)@np.linalg.solve(kernel(centers)+.22*np.eye(len(centers)),values)

    arm = ramp((abs(x)-split+9)/18)
    arm_d = field(slice(0,4),[178,430],52)*ramp((432-z)/35)[:,None]
    core_d = field(slice(4,None),[255,464,599,814],46)
    core_d *= (ramp((z-245)/60)*ramp((819-z)/44))[:,None]
    d = arm[:,None]*arm_d+(1-arm[:,None])*core_d
    d *= ramp((z-(211 if female else 175))/35)[:,None]
    # Elliptical radial falloff. Fade lateral correction to zero at the
    # sagittal plane and inner thighs rather than pulling the legs apart.
    radial = np.zeros_like(p)
    for ids,mask in [(slice(0,4),arm),(slice(4,None),1-arm)]:
        def profile(values):
            return np.interp(z,rows[ids],values[ids])
        radial[:,0] += mask*x/profile(old[:,0])
        radial[:,1] += mask*(y-profile(old[:,1]+radii))/profile(radii)
    delta = np.zeros_like(p)
    delta[:,:2] = np.clip(radial[:,:2],-1,1)*d
    delta[:,0] *= 1-ramp((z-445)/75)*(1-ramp((abs(x)-22)/41))
    # Diffuse only the correction, never the anatomy itself.
    src,dst = np.vstack((edges,edges[:,::-1])).T
    free = np.any(delta!=0,axis=1)
    for _ in range(4):
        mean = np.column_stack([np.bincount(src,weights=d[dst]) for d in delta.T])
        delta[free] += .45*(mean[free]/np.bincount(src)[free,None]-delta[free])
    # Resolve the inherited sub-mm shoulder offset only for mutual pairs.
    tree = KDTree(len(p))
    for index,point in enumerate(p):
        tree.insert(point,index)
    tree.balance()
    reflect = np.array([-1,1,1])
    partner = np.array([tree.find(v*reflect)[1] for v in p])
    assert np.array_equal(partner[partner],np.arange(len(p)))
    assert np.linalg.norm(p-p[partner]*reflect,axis=1).max()<.5
    # Bound local distortion by checking the original triangles before writing.
    i,j,k = np.array([t.vertices[:] for t in mesh.loop_triangles]).T
    def normals(q):
        return np.cross(q[j]-q[i],q[k]-q[i])
    n = normals(p)
    valid = (n*n).sum(1)>1e-12
    for _ in range(12):
        trial = p+delta
        q = .5*(trial+trial[partner]*reflect)
        ratios = (n*normals(q)).sum(1)[valid]/(n*n).sum(1)[valid]
        lengths = np.linalg.norm(q[edges[:,0]]-q[edges[:,1]],axis=1)
        original = np.linalg.norm(p[edges[:,0]]-p[edges[:,1]],axis=1)
        stretch = lengths[original>1e-5]/original[original>1e-5]
        if ratios.min()>.78 and ratios.max()<1.22 and stretch.min()>.86 and stretch.max()<1.14:
            break
        delta *= .85
    else:
        raise ValueError('Body fit exceeded distortion limit')
    delta = q-p
    assert np.max(abs(q-q[partner]*reflect))<1e-8
    new = measure(q)
    print(obj.name,'body mm peak',np.linalg.norm(delta,axis=1).max()*1910/900,
          'area',ratios.min(),ratios.max(),'edge',stretch.min(),stretch.max())
    assert not np.any(delta[(z<175)|(z>=819)])
    shift = delta/[unit,unit,-unit]
    final = basis+shift
    assert np.max(abs(final-final[partner]*reflect))<1e-8
    for key in keys:
        coords = np.empty(basis.size,dtype='f')
        key.data.foreach_get('co',coords)
        key.data.foreach_set('co',(coords+shift.ravel()).astype('f'))
    raw = np.array([v.co[:] for v in mesh.vertices])
    mesh.vertices.foreach_set('co',(raw+shift).astype('f').ravel())
    mesh.update()
    report = dict(labels=NAMES,refs=sections,before=old.round(3).tolist(),
                  after=new.round(3).tolist(),target=np.c_[width,depth].round(3).tolist())
    path = out/'body_sections.js'
    with path.open('a' if female else 'w',encoding='utf8',newline='\n') as stream:
        stream.write((',\n' if female else 'const sections = [\n')+json.dumps(report,ensure_ascii=False))
        if female:
            stream.write('\n]\n')
