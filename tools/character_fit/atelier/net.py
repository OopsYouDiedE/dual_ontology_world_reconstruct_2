"""A pattern consists of named, grained 2D cuts, 3D placement guides and matching sewing paths."""
from dataclasses import dataclass
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from body import stack, unit, norm

def grid(cols, rows):
    assert cols>=2 and rows>=2
    return np.meshgrid(np.linspace(0.,1.,cols+1),np.linspace(0.,1.,rows+1))

def lerp(a,b,t):
    return (1-t)*a+t*b

def smooth(t):
    t=np.clip(t,0,1)
    return t*t*(3-2*t)

def along(*paths):
    out=paths[0]
    for p in paths[1:]:
        if p[0]==out[-1]: p=p[1:]
        else: raise ValueError(('Not a continuous boundary',out[-1],p[0]))
        out=np.r_[out,p]
    return out

def length(p):
    return norm(np.diff(p,axis=0)).sum()

def orient2(p):
    a,b,c,d=p[:-1,:-1],p[:-1,1:],p[1:,1:],p[1:,:-1]
    return np.stack([u[...,0]*v[...,1]-u[...,1]*v[...,0]
                     for x,y,z in [(a,b,d),(b,c,a),(c,d,b),(d,a,c)] for u,v in [(y-x,z-x)]])

def quads(g):
    return stack(g[:-1,:-1],g[:-1,1:],g[1:,1:],g[1:,:-1]).reshape(-1,4)

def boundary(g):
    return along(g[0],g[:,-1],g[-1,::-1],g[::-1,0])

def half_edges(path):
    return [tuple(sorted((a,b))) for a,b in zip(path,path[1:])]

@dataclass
class Panel:
    key: str
    label: str
    g: np.ndarray
    cloth: str
    sign: int
    flip: bool
    parent: str

@dataclass
class Stitch:
    name: str
    a: np.ndarray
    b: np.ndarray
    kind: str
    note: str

class Net:
    def __init__(self, body, key, title, fabric, cloth, spacing=12):
        self.body=body
        self.key,self.title,self.fabric,self.cloth,self.spacing = key,title,fabric,cloth,spacing
        self.panels={}
        self.joins=[]
        self.freezes=[]
        self.planes=[]
        self.marks=[]
        self._pieces=[]
        self._size=0
        self._taken=set()
        self._margin=set()
        self.detail={}
    def steps(self,mm):
        return max(2,round(mm/self.spacing))
    def add(self,key,label,p,x,sign=-1,cloth=None,flip=False,parent=None):
        if key in self.panels: raise KeyError(key)
        p=np.asarray(p,float)
        x=np.asarray(x,float)
        assert p.shape[:2]==x.shape[:2] and p.shape[2]==2 and x.shape[2]==3
        assert np.isfinite(p).all() and np.isfinite(x).all() and sign in [-1,1]
        det=orient2(p)
        if det.min()<=.05:
            raise ValueError((key,'inverted pattern cell',det.min(),np.unravel_index(det.argmin(),det.shape)))
        g=np.arange(np.prod(p.shape[:2])).reshape(p.shape[:2])+self._size
        self._size+=g.size
        self._pieces.append((p.reshape(-1,2),x.reshape(-1,3)))
        self.panels[key]=Panel(key,label,g,cloth or self.cloth,sign,flip,parent or key)
        self._margin.update(half_edges(boundary(g)))
        return g
    def __getitem__(self,key):
        return self.panels[key].g
    def join(self,name,a,b,kind='sew',note=''):
        """Sew and ease are permanent. A closure is reversible. No inferred joins."""
        a,b=np.asarray(a).ravel(),np.asarray(b).ravel()
        if len(a)!=len(b) or len(a)<2: raise ValueError((name,len(a),len(b)))
        assert kind in ('sew','ease','zip','cut','bind','snap')
        # A path may pass from a yoke onto a body panel. Split at that
        # existing junction so each half-edge has an actual owner.
        if kind not in ('snap','bind'):
            # Resolve a boundary transition independently on each side before
            # splitting. Two yokes may both end at the same notch.
            def segments(path):
                pieces=[]
                for i,e in enumerate(half_edges(path)):
                    l,r=path[i],path[i+1]
                    if e not in self._margin:
                        def twins(index):
                            yield index
                            for j in self.joins:
                                if j.kind=='snap':continue
                                for source,target in ((j.a,j.b),(j.b,j.a)):
                                    yield from target[source==index]
                        choice=next(((s,t) for s in twins(l) for t in twins(r)
                                     if tuple(sorted((s,t))) in self._margin and tuple(sorted((s,t))) not in self._taken),None)
                        if choice is None:raise ValueError((name,'no matching edge',e))
                        l,r=choice
                    pieces.append((l,r))
                return np.array(pieces)
            left,right=segments(a),segments(b)
            cuts=np.flatnonzero((left[:-1,1]!=left[1:,0])|(right[:-1,1]!=right[1:,0]))+1
            def sequence(path,i,j):
                return np.r_[path[i:j,0],path[j-1,1]]
            if len(cuts):
                for m,(i,j) in enumerate(zip(np.r_[0,cuts],np.r_[cuts,len(left)])):
                    self.join(name+'·'+str(m+1),sequence(left,i,j),sequence(right,i,j),kind,note)
                return
            a,b=sequence(left,0,len(left)),sequence(right,0,len(right))
        if kind!='snap':
            for path in (a,b):
                for e in half_edges(path):
                    if kind!='bind' and (e not in self._margin or e in self._taken):
                        raise ValueError((name,kind,'edge missing or already sewn',e))
                    if kind!='bind': self._taken.add(e)
        self.joins.append(Stitch(name,a,b,kind,note))
    def plane(self,indices,normal,offset):
        vec=np.asarray(normal,float)
        for i,d in zip(indices.ravel(),np.broadcast_to(offset,indices.shape).ravel()):
            self.planes.append((i,vec,d))
    def pin(self,*indices):
        self.freezes.extend(np.concatenate([np.atleast_1d(ids).ravel() for ids in indices]).tolist())
    def mark(self,name,ids,kind='fold'):
        self.marks.append((name,np.asarray(ids).ravel(),kind))
    def end(self):
        self.flat,self.guide=[np.concatenate(x) for x in zip(*self._pieces)]
        self.quad=np.concatenate([quads(p.g)[:,::p.sign] for p in self.panels.values()])
        self.tri=self.quad[:,[0,1,2,0,2,3]].reshape(-1,3)
        self.lines=np.unique(np.sort(self.quad[:,[0,1,1,2,2,3,3,0]].reshape(-1,2),axis=1),axis=0)
        self.diag=self.quad[:,[0,2,1,3]].reshape(-1,2)
        self.hold=np.full(len(self.flat),1.)
        self.hold[self.freezes]=48.
        self.owner=np.concatenate([np.full(p.g.size,i) for i,p in enumerate(self.panels.values())])
        self.pairs=np.asarray([(a,b) for j in self.joins if j.kind!='snap' for a,b in zip(j.a,j.b)],int).reshape(-1,2)
        self.count,self.group=connected_components(coo_matrix((np.ones(len(self.pairs)),self.pairs.T),
                                                             shape=(self._size,self._size)),directed=False)
        assert np.all(np.diff(np.sort(self.group[self.quad],axis=1),axis=1)>0)
        self.mean=coo_matrix((1./np.bincount(self.group)[self.group],
                              (self.group,np.arange(len(self.group)))),shape=(self.count,self._size)).tocsr()
        return self
    def report(self):
        rows=[]
        for seam in self.joins:
            if seam.kind=='snap': continue
            a,b=[length(self.flat[p]) for p in (seam.a,seam.b)]
            rows.append((seam.name,seam.kind,len(seam.a)-1,round(a,3),round(b,3),round(abs(a-b)/max(a,b)*100,2)))
        return rows
    def check(self):
        print(self.body.key,self.key,len(self.panels),'patches',len(self.quad),'quads',
              len(self.joins),'paths',len(self.pairs),'pairs')
        print('edges',np.round(np.percentile(norm(np.diff(self.flat[self.lines],axis=1)[:,0]),[0,5,50,95,100]),2),
              'gap before sewing', np.round(np.percentile(norm(self.guide[self.pairs[:,0]]-self.guide[self.pairs[:,1]]),[50,95,100]),2) if len(self.pairs) else '-')
        print('worst seam lengths',sorted(self.report(),key=lambda a:-a[-1])[:3])

def true_seams(net,limit=.35):
    """Walk both edges of each permanent seam in the flat and true short discrepancies.

    Preserve panel topology and intended gather/ease ratios. A linearised arc
    length constraint acts on the full cut through a membrane + bending metric.
    """
    from scipy.sparse import vstack,eye
    from scipy.sparse.linalg import splu
    seams=[j for j in net.joins if j.kind in ('sew','zip')]
    if not seams or not any(abs(length(net.flat[j.a])-length(net.flat[j.b]))>limit for j in seams):
        return net
    q=net.flat.copy()
    I=eye(len(q),format='csr')
    R=I[net.lines[:,0]]-I[net.lines[:,1]]
    triple=np.vstack([stack(g[:-2],g[1:-1],g[2:]).reshape(-1,3)
                      for p in net.panels.values() for g in (p.g,p.g.T)])
    D=I[triple[:,0]]-2*I[triple[:,1]]+I[triple[:,2]]
    A=splu((.0025*I+R.T@R+11*(D.T@D)).tocsc())
    for _ in range(5):
        J=np.zeros((len(q),len(seams),2))
        rhs=[]
        for i,j in enumerate(seams):
            rhs.append(length(q[j.b])-length(q[j.a]))
            for side,sg in [(j.a,1),(j.b,-1)]:
                vec=sg*unit(np.diff(q[side],axis=0))
                J[side[:-1],i]-=vec
                J[side[1:],i]+=vec
        rhs=np.asarray(rhs)
        if abs(rhs).max()<limit*.05:break
        response=A.solve(J.reshape(len(q),-1)).reshape(J.shape)
        schur=np.einsum('jik,jlk->il',J,response,optimize=True)
        step=np.linalg.solve(schur+.0005*np.eye(len(rhs)),rhs)
        delta=np.einsum('jik,i->jk',response,step)
        q+=delta
    for p in net.panels.values():
        det=orient2(q[p.g])
        if det.min()<=.1 or det.min()<.25*orient2(net.flat[p.g]).min():
            raise ValueError(('excessive truing',net.key,p.key,det.min()))
    net.flat=q
    return net
