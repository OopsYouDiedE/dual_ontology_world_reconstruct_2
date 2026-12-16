"""Nonlinear registration and contact polishing around the B-spline solve.

Shared DOFs enforce the seam graph exactly at the final sampling resolution.
There is no clothing-to-skin vertex assignment.
"""
from functools import cached_property
import numpy as np
from scipy.optimize import minimize
from scipy.sparse import coo_matrix, eye, vstack
from body import merge,norm,unit,stack
import igl

def concat(items):
    v,f=[],[]
    k=0
    for p,t in items:
        if len(t):
            f.append(t+k)
            v.append(p)
            k+=len(p)
    return np.vstack(v),np.vstack(f)

class Obstacle:
    def __init__(self,mesh,label='skin',mode='out',gap=2.6):
        self.v,self.f=mesh
        self.v=np.ascontiguousarray(self.v,float)
        self.f=np.ascontiguousarray(self.f,np.int64)
        self.label,self.mode,self.gap=label,mode,gap
        self.tree=igl.AABB()
        self.tree.init(self.v,self.f)
        a,b,c=self.v[self.f].transpose(1,0,2)
        self.normal=unit(np.cross(b-a,c-a))
        self.lo=self.v.min(0)-50
        self.hi=self.v.max(0)+50
    def nearest(self,x):
        d,ids,hit=self.tree.squared_distance(self.v,self.f,np.ascontiguousarray(x,float))
        normal=self.normal[ids]
        delta=x-hit
        # Smooth the face normal through exact edges by using the nearest vector.
        l=np.sqrt(d)
        sign=np.where(np.sum(delta*normal,axis=1)>=0,1.,-1.)
        if self.mode=='inside':sign=-sign
        if self.label!='skin':
            # A negative dot product beyond a free rim is not penetration.
            outside=((x<self.lo+50)|(x>self.hi-50)).any(1)
            sign[outside]=1.
        if self.mode=='both':sign[:]=1.
        n=np.where((l>1e-5)[:,None],unit(delta)*sign[:,None],normal)
        return l*sign,n,hit
    def barriers(self,x,pad=0,margin=5.):
        ids=np.flatnonzero(((x>=self.lo)&(x<=self.hi)).all(1))
        if not len(ids):return ids,np.empty((0,3)),np.empty(0)
        sd,n,h=self.nearest(x[ids])
        gap=self.gap+pad
        ok=(sd<gap+margin)&(sd>(-62 if self.label=='skin' else -36))
        return ids[ok],n[ok],(h[ok]*n[ok]).sum(1)+gap
    def crop(self,points,margin=50):
        lo,hi=points.min(0)-margin,points.max(0)+margin
        p=self.v[self.f]
        keep=np.logical_and(p.min(1)<hi,p.max(1)>lo).all(1)
        if not np.any(keep):return None
        return merge(self.v,self.f[keep])

def barriers(obstacles,p,pad=0):
    pieces=[o.barriers(p,pad) for o in obstacles]
    return tuple(np.concatenate(q) for q in zip(*pieces))

def average(M,ids):
    a=M[ids[:,0]]
    for i in range(1,ids.shape[1]):
        a=a+M[ids[:,i]]
    return a/ids.shape[1]

def edge_matrix(n,pairs,group):
    return coo_matrix((np.tile([1.,-1.],len(pairs)),
                       (np.repeat(np.arange(len(pairs)),2),group[pairs].ravel())),shape=(len(pairs),n)).tocsr()

class Registry:
    def __init__(self,net,obstacles):
        self.net,self.obstacles=net,obstacles
        self.contacts=list(net.detail.get('folds',()))+list(net.detail.get('spacers',()))
        group=net.group
        self.V=eye(net.count,format='csr')[group]
        self.c=net.count
        self.edges=np.vstack((net.lines,net.diag))
        self.E=edge_matrix(self.c,self.edges,group)
        self.r=norm(np.diff(net.flat[self.edges],axis=1)[:,0])
        self.W=np.r_[np.ones(len(net.lines)),np.full(len(net.diag),.53)]
        # Strip curvature along the actual warp and weft, never across a free edge.
        triples=np.vstack([stack(g[:-2],g[1:-1],g[2:]).reshape(-1,3)
                           for p in net.panels.values() for g in (p.g,p.g.T)])
        self.B=self.V[triples[:,0]]-2*self.V[triples[:,1]]+self.V[triples[:,2]]
        if 'hinges' in net.detail:
            hinge=np.isin(triples[:,1],net.detail['hinges'])
            self.B=self.B.multiply(np.where(hinge,.14,1)[:,None]).tocsr()
        self.regular=vstack((self.V,average(self.V,net.quad)),format='csr')
        self.fine=vstack((self.regular,average(self.V,net.lines)),format='csr')
        self.db=self.B.T.tocsr()
        self.de=self.E.T.tocsr()
        self.dv=self.V.T.tocsr()
    def solve(self,start,final=False,rounds=None,extra=0.,guess=None):
        net=self.net
        x=net.mean@(start if guess is None else guess)
        V=self.V
        E=self.E
        B=self.B
        target=start
        k=np.where(net.hold>1,1.5 if final else .52,.21 if final else .005)[:,None]
        if final:k*=1.5
        nrounds=rounds or (4 if final else 6)
        for step in range(nrounds):
            S=self.fine if (final or net.detail.get('midpoint_barriers')) and step>=nrounds-2 else self.regular
            w=step/max(1,nrounds-1)
            p=S@x
            ids,N,h=barriers(self.obstacles,p,pad=extra)
            H=S[ids]
            if net.planes:
                index,normals,limits=zip(*net.planes)
                H=vstack([H,self.V[list(index)]],format='csr')
                N=np.vstack([N,normals])
                h=np.r_[h,limits]
            if self.contacts:
                left,right,normals,limits=zip(*self.contacts)
                H=vstack([H,self.V[list(left)]-self.V[list(right)]],format='csr')
                N=np.vstack([N,normals])
                h=np.r_[h,limits]
            ht=H.T.tocsr()
            stiff=(48. if final else 13.)+135*w**2
            bend=.022 if final else .066
            def energy(y):
                z=y.reshape(-1,3)
                dx=V@z-target
                grad=self.dv@(k*dx)
                loss=(k*dx*dx).sum()
                e=E@z
                l=norm(e)
                stretch=l-self.r
                mod=self.W*stretch
                grad+=self.de@(e*(mod/np.maximum(1e-8,l))[:,None])
                loss+=mod@stretch
                curve=B@z
                grad+=bend*(self.db@curve)
                loss+=bend*(curve*curve).sum()
                pen=np.minimum(((H@z)*N).sum(1)-h,0)
                grad+=stiff*(ht@(pen[:,None]*N))
                loss+=stiff*(pen@pen)
                return .5*loss,grad.ravel()
            x=minimize(energy,x.ravel(),jac=True,method='L-BFGS-B',
                       options=dict(maxiter=(42 if final else 78),ftol=5e-9,maxcor=9)).x.reshape(-1,3)
        return V@x

def metrics(net,x):
    a,b=net.lines.T
    strain=100*abs(norm(x[a]-x[b])/norm(net.flat[a]-net.flat[b])-1)
    p,q=net.pairs.T
    gap=norm(x[p]-x[q]) if len(p) else np.array([0.])
    a,b,c=net.tri.T
    return dict(edge_pct=np.percentile(strain,[50,90,99,100]).round(4).tolist(),
                seam_mm=np.percentile(gap,[95,100]).round(5).tolist(),
                min_double_area=float(norm(np.cross(x[b]-x[a],x[c]-x[a])).min()))

class Tuck(Obstacle):
    """Keep the lower garment outside an open shirt tail.

    Its hem has no signed interior below it. Radial supports from short torso
    slices keep the pre-fit away from that rim without pulling the cloth down.
    FEM and the intersection test use the complete triangulated inner layer.
    """
    def __init__(self,n,x,gap=2.8):
        from scipy.spatial import ConvexHull
        from scipy.ndimage import gaussian_filter,maximum_filter
        super().__init__(merge(x,n.tri),n.key,'both',gap)
        ids=np.concatenate([p.g.ravel() for p in n.panels.values() if p.key.startswith(('front','back'))])
        torso=x[ids]
        self.z0=torso[:,2].min()-6
        self.z1=n.body.waist+36
        z=np.arange(self.z0,self.z1+5,4.)
        a=np.arange(144)*np.pi/72
        dirs=stack(np.cos(a),np.sin(a))
        self.table=[]
        for h in z:
            q=torso[np.abs(torso[:,2]-h)<15,:2]
            if len(q)<5:q=torso[np.abs(torso[:,2]-h)<30,:2]
            eq=ConvexHull(np.vstack((q,[[5.,5.],[-5.,5.],[0.,-6.]]))).equations
            self.table.append(np.min(-eq[:,2:]/np.maximum(eq[:,:2]@dirs.T,1e-9),axis=0))
        R=gaussian_filter(maximum_filter(self.table,[4,3],mode=('nearest','wrap')),[.9,.75],mode=('nearest','wrap'))
        self.table=np.c_[R,R[:,0]]
    def barriers(self,x,pad=0,margin=5):
        from scipy.ndimage import map_coordinates
        z=x[:,2]
        p=np.flatnonzero((z>=self.z0)&(z<=self.z1))
        angle=np.arctan2(x[p,1],x[p,0])*72/np.pi%144
        bound=map_coordinates(self.table,[(z[p]-self.z0)/4,angle],order=1,mode='nearest')+self.gap+pad
        r=norm(x[p,:2])
        good=r<bound+margin
        target=p[good]
        ids,n,h=super().barriers(x,pad,margin)
        # Above the dress opening, use the outer radial side even when a raw
        # guess started inside. A nearest-point push there has the wrong sign.
        keep=(x[ids,2]<self.z0)
        return (np.r_[ids[keep],target],np.vstack((n[keep],unit(x[target]*[1,1,0]))),np.r_[h[keep],bound[good]])
