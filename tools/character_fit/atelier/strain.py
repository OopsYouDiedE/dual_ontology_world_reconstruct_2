"""Constrained strain relaxation on the exported cut mesh, after BS-Cloth transfer.

Use both singular values of the 3 x 2 map from material to world, so an
inextensible but skewed grid still incurs a penalty. Shared seam unknowns and
all supports are kept. No changes to the paper pattern, grain or skin.
"""
import os
os.environ['OPENBLAS_NUM_THREADS']='1'
import numpy as np
from scipy.optimize import minimize
from scipy.sparse import eye,vstack
from body import norm,unit,merge
from drape import Obstacle,metrics
from audit import crossing,internal
from separate import support

def dot(a,b):
    return np.einsum('ij,ij->i',a,b)

class Material:
    def __init__(self,n,orig):
        self.n=n
        _,ids=np.unique(n.group,return_index=True)
        self.ref=orig[ids]
        self.tri=n.group[n.tri]
        assert np.max(abs(self.ref[n.group]-orig))<1.e-7
        self.V=eye(n.count,format='csr')[n.group]
        self.free=np.ones(n.count,bool)
        self.free[n.group[n.freezes]]=False
        a,b,c=n.tri.T
        inv=np.linalg.inv(np.stack([n.flat[b]-n.flat[a],n.flat[c]-n.flat[a]],axis=2))
        self.area=.5/np.abs(np.linalg.det(inv))
        e1=self.V[b]-self.V[a]
        e2=self.V[c]-self.V[a]
        def axis(i):
            return (e1.multiply(inv[:,0,i:i+1])+e2.multiply(inv[:,1,i:i+1])).tocsr()
        self.X=axis(0)
        self.Y=axis(1)
        self.Dx=self.X.T.tocsr()
        self.Dy=self.Y.T.tocsr()
        self.N=unit(np.cross(self.X@self.ref,self.Y@self.ref))
        self.target=np.zeros_like(self.ref)
        self.contacts=[]
        self.local=False
        self.B=None
        self.tol={'jersey':.095,'silk':.075,'linen':.069}.get(n.fabric,.055)
    def singular(self,x):
        u,v=self.X@x,self.Y@x
        a,b,c=dot(u,u),dot(u,v),dot(v,v)
        d=np.sqrt((a-c)**2+4*b*b+1.e-18)
        s1=np.sqrt(np.maximum(.5*(a+c+d),1.e-14))
        s2=np.sqrt(np.maximum(.5*(a+c-d),1.e-14))
        return u,v,s1,s2,(a-c)/d,b/d
    def stat(self,x):
        u,v,large,small,_,_=self.singular(x)
        peak=np.maximum(abs(large-1),abs(small-1))
        signed=dot(self.N,np.cross(u,v))
        return dict(principal_pct=np.round(100*np.percentile(peak,[50,90,99,100]),3).tolist(),
                    worst_area=round(float(signed.min()),6),rev=int((signed<=0.).sum()))
    def energy(self,value):
        delta=np.zeros_like(self.ref)
        delta[self.free]=value.reshape(-1,3)
        x=self.ref+delta
        u,v,s1,s2,q,h=self.singular(x)
        # A soft elastic response, with higher stiffness outside the free band.
        def branch(s):
            e=s-1.
            t=e-np.clip(e,-self.tol,self.tol)
            w=e-np.clip(e,-.112,.112)
            loss=(.19*e*e+3.5*t*t+42.*w*w)@self.area
            g=(.19*e+3.5*t+42.*w)*self.area/s
            if self.local:
                peak=e-np.clip(e,-.15,.15)
                w2=peak*peak
                loss+=4200.*((w2*w2)@self.area)
                g+=8400.*(w2*peak)*self.area/s
            return loss,g
        l1,z1=branch(s1)
        l2,z2=branch(s2)
        g=.5*(z1+z2)
        j=.5*(z1-z2)*q
        k=(z1-z2)*h
        du=u*(g+j)[:,None]+v*k[:,None]
        dv=u*k[:,None]+v*(g-j)[:,None]
        # Keep each face in its original hemisphere, including compressed folds.
        proj=dot(self.N,np.cross(u,v))
        lower=np.minimum(0.,proj-.44)
        dw=16.*self.area*lower
        du+=np.cross(v,self.N)*dw[:,None]
        dv+=np.cross(self.N,u)*dw[:,None]
        pos=.17
        shift=delta-self.target
        loss=l1+l2+dw@lower+pos*np.sum(shift*shift)
        grad=self.Dx@du+self.Dy@dv+shift*pos
        if self.B is not None:
            diff=np.minimum(dot(self.B@x,self.axes)-self.offset,0.)
            loss+=105.*(diff@diff)
            grad+=105.*(self.B.T@(diff[:,None]*self.axes))
        return .5*loss,grad[self.free].ravel()
    def block(self,x,obs):
        # Only forward crossing pairs are constrained. A separating axis from
        # the certified placement determines which side each triangle keeps.
        hits=0
        for o in [None,*obs]:
            if o is None:
                h=internal((x,self.tri))
                if not len(h):continue
                hits+=len(h)
                A,B=self.tri[h].transpose(1,0,2)
                keep=~(A[:,:,None]==B[:,None,:]).any((1,2))
                A,B=A[keep],B[keep]
                if not len(A):continue
                y0=self.ref[B]
                y1=x[B]
            else:
                h=crossing((x,self.tri),(o.v,o.f))
                if not len(h):continue
                hits+=len(h)
                A=self.tri[h[:,0]]
                y1=y0=o.v[o.f[h[:,1]]]
            d,_=support(self.ref[A],y0,x[A],y1,.85)
            low=(self.ref[A]*d[:,None]).sum(2).min(1)
            high=(y0*d[:,None]).sum(2).max(1)
            pad=np.clip(.62*(low-high),0,.85)
            I=eye(self.n.count,format='csr')
            if o is None:
                m=I[np.repeat(A,3,axis=1).ravel()]-I[np.tile(B,(1,3)).ravel()]
                self.contacts.append((m,d.repeat(9,axis=0),pad.repeat(9)))
            else:
                self.contacts.append((I[A.ravel()],d.repeat(3,axis=0),(high+pad).repeat(3)))
        if self.contacts:
            b,a,t=zip(*self.contacts)
            self.B=vstack(b,format='csr')
            self.axes=np.vstack(a)
            self.offset=np.hstack(t)
        return hits
    def solve(self,obs,verbose=False):
        ref=self.ref
        cur=ref
        history=[]
        for i in range(7):
            delta=(cur-ref)[self.free].ravel()
            res=minimize(self.energy,delta,jac=True,method='L-BFGS-B',
                         options={'maxiter':150 if i==0 else 69,'ftol':4.e-9,'maxcor':8})
            cur=ref.copy()
            cur[self.free]+=res.x.reshape(-1,3)
            hits=self.block(cur,obs)
            stat=self.stat(cur)
            history.append(hits)
            if verbose:print(i,res.nit,hits,stat,flush=True)
            if not hits and not stat['rev']:break
        else:
            for fraction in (.8,.6,.4,.25,.1,0.):
                test=ref+(cur-ref)*fraction
                if not self.block(test,obs) and not self.stat(test)['rev']:
                    cur=test
                    break
            else:raise ValueError('input intersects')
        x=cur[self.n.group]
        assert np.array_equal(cur[~self.free],ref[~self.free])
        return x,dict(contact_iterations=history,initial=self.stat(ref),result=self.stat(cur),
                      mm=np.percentile(norm(cur-ref),[50,95,99,100]).round(5).tolist())

def relax(mat,obs):
    # After a large contact correction the original linear contact planes can
    # be too conservative around a pin. Refine only its local neighbourhood.
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import dijkstra
    n=mat.n
    x,record=mat.solve(obs)
    record['local']=[]
    for _ in range(2):
        if record['result']['principal_pct'][-1]<20.5:break
        small=Material(n,x)
        _,_,l,s,_,_=small.singular(small.ref)
        peak=np.maximum(abs(l-1.),abs(s-1.))
        bad=np.unique(small.tri[peak>.185])
        if not len(bad):break
        ids=n.group[n.lines]
        adj=coo_matrix((np.ones(len(ids)),ids.T),shape=(n.count,n.count)).tocsr()
        adj.data[:]=1
        dist=dijkstra(adj,directed=False,indices=bad,min_only=True,limit=8)
        small.free[dist>8]=False
        small.local=True
        small.N=mat.N
        y,step=small.solve(obs)
        state=mat.stat(n.mean@y)
        prior=record['result']['principal_pct']
        now=state['principal_pct']
        if state['rev'] or now[-1]>=prior[-1]-.15 or now[2]>prior[2]+1.5:break
        if metrics(n,y)['edge_pct'][-1]>metrics(n,x)['edge_pct'][-1]+1:break
        x=y
        record['result']=state
        record['local'].append(step)
    record['mm']=np.percentile(norm(n.mean@x-mat.ref),[50,95,99,100]).round(5).tolist()
    return x,record
