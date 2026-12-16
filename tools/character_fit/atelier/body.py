"""Calibrated A-pose landmarks and exact plane / triangle sections. Millimetres."""
from pathlib import Path
import json
import sys
import numpy as np
from scipy.spatial import ConvexHull
from scipy.interpolate import PchipInterpolator
from scipy.sparse.csgraph import connected_components
from scipy.sparse import coo_matrix

root = Path(__file__).resolve().parents[3]
lab = root/'artifacts/figure_fit/lab'
work = lab/'atelier'
out = root/'docs/design/character_fit/atelier'
sys.path.insert(0, str(work/'deps'))
actors = ('detective', 'hale', 'quer', 'lucian')
names = dict(zip(actors, ('侦探', 'Hale', '雀儿', 'Lucian')))
# Shoulder, elbow and wrist landmarks from the individual bind poses.
arms = np.array([[[167,2,1416],[255,11,1159],[335,-23,919]],
                 [[201,2,1466],[306,11,1208],[379,-24,963]],
                 [[130,2,1326],[209,10,1116],[294,-22,911]],
                 [[173,2,1500],[255,11,1238],[342,-24,985]]],float)

def norm(x):
    return np.linalg.norm(x,axis=-1)

def unit(x):
    return x/np.maximum(1e-8,norm(x))[...,None]

def stack(*x):
    return np.stack(np.broadcast_arrays(*x),axis=-1)

def section(tris, z, axis=2):
    """Return separate contours, joined at duplicate UV vertices only."""
    d = tris[:,:,axis]-z
    ids = np.nonzero((d.min(1)<0)&(d.max(1)>=0))[0]
    if not len(ids):
        return []
    i, j = np.nonzero((d[ids]<0)!=(np.roll(d[ids],-1,1)<0))
    i = ids[i]
    a, b = tris[i,j], tris[i,(j+1)%3]
    p = a + (b-a)*(d[i,j]/(d[i,j]-d[i,(j+1)%3]))[:,None]
    p, inv = np.unique(np.round(p,3),axis=0,return_inverse=True)
    pairs = inv.reshape(-1,2)
    n, labels = connected_components(coo_matrix((np.ones(len(pairs)),pairs.T),shape=(len(p),len(p))),directed=False)
    return sorted([p[labels==i] for i in range(n) if (labels==i).sum()>=3],key=lambda x:-np.ptp(x,axis=0).max())

def profile(q):
    return np.r_[q.min(0),q.max(0),ConvexHull(q).area]

def merge(v, t):
    pts,inv = np.unique(v[t].reshape(-1,3),axis=0,return_inverse=True)
    f = inv.reshape(-1,3)
    a,b,c = pts[f].transpose(1,0,2)
    good = norm(np.cross(b-a,c-a))>1e-6
    return pts,f[good].astype(np.int64)

class Body:
    def __init__(self,key):
        self.key = key
        self.i = i = actors.index(key)
        self.arm = arms[i]
        f = work/key
        self.v = np.fromfile(f.with_suffix('.xyz'),'<f4').reshape(-1,3).astype(float)*1000.
        self.tri = np.fromfile(f.with_suffix('.tri'),'<i4').reshape(-1,3)
        self.groups = json.loads(f.with_suffix('.json').read_text())
        self.skin = merge(self.v,self.faces('neck','head','limbs','hands','anatomy','feet'))
        self.all = self.skin[0][self.skin[1]]
        self.tape = self.v[self.faces('neck','limbs','anatomy','feet')]
        self.shoes = merge(self.v,self.faces('shoes'))
    def faces(self,*parts):
        return np.concatenate([self.tri[a:b] for p,a,b in self.groups if p in parts])
    def slice(self,z):
        return section(self.tape,z)

    def take(self):
        # Heights are selected in each character's rest space. Waist = garment band.
        self.neck,self.bust,self.waist,self.seat,self.knee,self.ankle = [
            (1503,1300,1115,932,580,131), (1575,1322,1100,901,597,143),
            (1400,1214,1083,896,539,121), (1590,1384,1229,998,628,142)
        ][self.i]
        self.sections = {}
        for attr in ('neck','bust','waist','seat','knee','ankle'):
            z = getattr(self,attr)
            loops = self.slice(z+.137)
            pts = (max(loops,key=lambda p:p[:,0].mean()) if attr in ('knee','ankle')
                   else max(loops,key=lambda p:np.ptp(p[:,0])))
            a,b,c,d,size = profile(pts[:,:2])
            self.sections[attr] = dict(z=z,width=c-a,depth=d-b,front=b,back=d,
                                       mid_x=(a+c)*.5,tape=size)
        def split(z):
            p = self.slice(z+.137)
            return len(p)>=3 if z>self.waist else not any(x[:,0].min()<0<x[:,0].max() for x in p)
        def limit(top,bottom):
            while top-bottom>1:
                z=(top+bottom)//2
                if split(z): bottom=z
                else: top=z
            return bottom
        self.pit = limit(round(self.arm[0,2])-50,self.bust-30)
        self.fork = limit(self.seat+8,self.seat-112)
        shoulder = self.arm[0,0]
        self.peak = max(p[:,2].max() for p in section(self.tape,shoulder+.137,0))
        self.reach = norm(np.diff(np.vstack(([shoulder,2,self.peak],self.arm[1:])),axis=0)).sum()
        assert self.fork<self.seat<self.waist<self.bust<self.pit<self.peak<self.neck
        return self

def tape_report():
    from hashlib import sha256
    records = {}
    for key in actors:
        b = Body(key).take()
        records[key] = dict(
            skin_sha256=sha256(b.skin[0].tobytes()+b.skin[1].tobytes()).hexdigest(),
            skin_triangles=len(b.skin[1]), sections=b.sections, landmarks=b.arm.tolist(),
            pit_z=b.pit, crotch_z=b.fork, shoulder_top_z=b.peak, arm_path=b.reach)
        print(key, b.pit,b.fork,round(b.peak),round(b.reach),
              *[round(s['tape']) for s in b.sections.values()])
    out.mkdir(exist_ok=True,parents=True)
    (out/'body.json').write_text(json.dumps(records,indent=2,default=float)+'\n',encoding='utf8')

if __name__=='__main__':
    tape_report()
