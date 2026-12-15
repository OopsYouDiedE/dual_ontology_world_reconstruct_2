"""Initial dressing of the indexed formal nets on the unmodified detective, mm."""
import json,sys
import numpy as np
from scipy.sparse import eye
from scipy.optimize import minimize
from detective_net import skinF,v,work,studio,shoulder,wrist,elbow
from detective_fit import Surface
from scipy.spatial import cKDTree

lab=work/'lab'
skin=Surface(v,skinF)
def ramp(t):
    t=np.clip(t,0,1)
    return t*t*(3-2*t)

def read(d,key):
    return (np.fromfile(d/(key+'.xyz'),'<f4').reshape(-1,3).astype(float)*1000,
            np.fromfile(d/(key+'.tri'),'<u4').reshape(-1,3))

def save(d,key,p,t):
    (p/1000).astype('<f4').tofile(d/(key+'.xyz'))
    t.astype('<u4').tofile(d/(key+'.tri'))
    np.tile(np.uint8([3,6]),len(t)//2).tofile(d/(key+'.edges'))

def shirt():
    d=lab/'bs07/plain'
    p,t=read(d,'cloth')
    offset=0
    for i,h,w in json.loads((d/'layout.json').read_text()):
        n=(3*h-5)*(3*w-5)
        a=p[offset:offset+n]
        offset+=n
        if i>3:continue
        x,y,z=a.T
        s=ramp((1180-z)/69)
        a[:,0]*=1-.14*s
        a[:,1]-=(.17*y+12)*s
        for _ in range(5):
            hit,normal=skin.project(a)
            delta=np.sum((a-hit)*normal,axis=1)
            mask=(s>0)&(delta<2)
            a[mask]+=normal[mask]*(2-delta[mask,None])
    return p,t

class Net:
    def __init__(self,key):
        d=json.loads((studio/'evidence'/('detective-'+key+'-net.json')).read_text())
        self.key=key
        self.flat=np.array(d['points'])
        self.grids={k:np.array(g)[:,::-1] if k.endswith('_R') else np.array(g) for k,g in d['grids'].items()}
        self.x=np.zeros((len(self.flat),3))
        self.pin=np.full(len(self.x),.006)
        self.parts=[]
        faces=[]
        self.bends=[]
        for k,g in self.grids.items():
            q=np.stack([g[:-1,:-1],g[:-1,1:],g[1:,1:],g[1:,:-1]],axis=2).reshape(-1,4)
            q=q[q.min(1)>=0]
            if k.endswith('_R'):q=q[:,::-1]
            faces.extend(q)
            self.parts.extend([k]*len(q)*2)
            for a in (g,g.T):
                b=np.stack([a[:-2],a[1:-1],a[2:]],axis=2).reshape(-1,3)
                self.bends.extend(b[b.min(1)>=0])
        q=np.array(faces)
        self.t=q[:,[0,1,2,0,2,3]].reshape(-1,3)
        self.edges=np.unique(np.sort(np.vstack((q[:,[0,1]],q[:,[1,2]],q[:,[2,3]],q[:,[3,0]])),axis=1),axis=0)
        self.diag=np.vstack((q[:,[0,2]],q[:,[1,3]]))
        self.seams=d['seams']
        pairs=[(a,b) for s in self.seams for a,b in zip(s['a'],s['b']) if a!=b]
        if key=='trouser':
            for a,b in [('lining',-1),('front',-1)]:
                for r in range(5 if a=='lining' else 20):
                    pairs.append((self.grids[a+'_L'][r,0 if a=='lining' else b],self.grids[a+'_R'][r,0 if a=='lining' else b]))
        self.pairs=np.unique(np.sort(pairs,axis=1),axis=0)
        for s,sign in [('L',1),('R',-1)]:
            def group(name):return self.grids[name+'_'+s]
            if key=='trouser':self.trousers(group)
            else:self.coat(group)
            for name,g in self.grids.items():
                if name.endswith('_'+s):self.x[g[g>=0],0]*=sign
        if key=='tailcoat':
            top=self.grids['upper_collar']
            self.x[top]=np.concatenate([self.x[self.grids['under_collar_L']][:,::-1],self.x[self.grids['under_collar_R']][:,1:]],axis=1)
            self.x[top] += [0,0,1]
        self.guide=self.x.copy()

    def trousers(self,G):
        for name,side in [('front',-1),('back',1)]:
            g=G(name)
            r,u=np.mgrid[0:1:complex(len(g)),0:1:complex(g.shape[1])]
            z=np.interp(r*102,[0,15,27,55,102],[1115,965,844,580,110])
            m=ramp((957-z)/113)
            rx=np.interp(z,[110,400,580,805,844,950,1030,1115],[54,62,62,83,89,158,146,120])
            ry=np.interp(z,[110,400,580,805,844,950,1030,1115],[55,64,62,85,87,126,120,99])
            cx=m*np.interp(z,[110,580,844],[130,111,88])
            cy=np.interp(z,[110,400,580,830,950,1115],[0,11,-12,4,7,-16])
            angle=u*np.pi*.5*(1+m)
            x=cx+((1-m)*rx+m*np.interp(z,[110,580,800,844,957],[54,62,83,87,87]))*np.cos(angle)
            y=cy+side*ry*np.sin(angle)
            self.x[g]=np.stack([x,y,z],axis=-1)
            self.pin[g[0]]=.23
        a,b=G('front'),G('back')
        w=G('lining')
        edge=np.vstack([self.x[a[0,::-1]],self.x[b[0,1:10]],self.x[b[0,12:]]])
        self.x[w]=edge+np.linspace([0,0,-35],[0,0,0],5)[:,None,:]
        self.pin[w]=.12
        bag=G('bag')
        r,u=np.mgrid[0:24,0:29]
        phi=(14-abs(14-u))*.067
        self.x[bag]=np.stack([(120+np.minimum(r,14)*2.3)*np.cos(phi),-12-117*np.sin(phi)+(u>14)*3,1095-10*r],axis=2)
        self.x[G('facing')]=self.x[bag[:16,-4:]]+[1,0,0]
        self.x[G('fly')]=self.x[a[:21,-1]][:,None,:]+np.linspace([0,0,0],[43,4,1],6)

    def coat(self,G):
        def uv(g):
            return np.indices(g.shape)/np.array([len(g)-1,g.shape[1]-1])[:,None,None]
        def body(angle,z):
            rx=np.interp(z,[504,910,1115,1280,1390,1470],[190,185,149,179,191,150])
            ry=np.interp(z,[504,910,1115,1280,1390,1470],[180,156,145,139,116,75])
            return np.stack([np.sin(angle)*rx,ry*np.cos(angle)+.085*np.maximum(0,1000-z)-5,z],axis=-1)
        def blend(p,q,r):
            return p+(q-p)*r[...,None]
        a=G('back')
        r,u=uv(a)
        j=r*99
        z=1494-9.97*j
        theta=np.interp(j,[0,10,18,38,65,99],[1.49,1.18,.73,.485,.40,.34])
        self.x[a]=body(theta*u,z)
        shoulder_line=np.vstack([body(np.linspace(0,1.51,6),np.full(6,1505))*[.43,.81,1],
                                 np.linspace([68,0,1505],[193,1,1448],12)[1:]])
        self.x[a[:11]]=blend(self.x[a[:11]],shoulder_line,(1-j[:11]/11)**1.4)
        self.x[a[38:],0]+=np.maximum(0,j[38:]-38)*.21
        self.pin[a[0]]=.05

        b=G('side')
        r,u=uv(b)
        z=1115+(1-r)*(242-82*u)
        self.x[b]=body((1-u)*(.485+.69*(1-r)**1.7)+u*(1.08+.47*(1-r)),z)
        self.x[b[:,0]]=self.x[a[10:39,-1]]
        c=G('front')
        r,u=uv(c)
        j=r*50
        z=np.interp(j,[0,11,22,50],[1490,1370,1275,1115])
        theta=np.interp(j,[0,11,22,50],[1.50,2.07,1.55,1.08])
        end=np.interp(j,[0,12,30,50],[2.46,2.55,2.82,2.98])
        self.x[c]=body(theta*(1-u)+end*u,z)
        neckline=np.vstack([shoulder_line[:4:-1],np.linspace([68,0,1505],[69,-100,1441],9)[1:]])
        self.x[c[:12]]=blend(self.x[c[:12]],neckline,(1-j[:12]/12)**1.45)
        self.x[c[22:,0]]=self.x[b[:,-1]]
        self.pin[c[0]]=.05
        self.pin[c[:,-1]]=.025
        d=G('lapel')
        r,u=uv(d)
        self.x[d]=self.x[c[:,-1]][:,None,:]+np.stack([u*(47+13*np.sin(r*np.pi)),u*(18-28*r),u*31*(1-r)],axis=-1)
        self.pin[d]=.04
        e=G('skirt')
        r,u=uv(e)
        j=r*61
        z=1115-10*j
        theta=.485-.15*r+u*(2.5-1.48*r)
        self.x[e[e>=0]]=body(theta,z)[e>=0]
        self.x[e[:,0]]=self.x[a[38:,-1]]
        self.x[e[0]]=np.vstack([self.x[b[-1]],self.x[c[-1,1:]]])
        self.pin[e[-1,:23]]=.015
        for upper in [True,False]:
            g=G('upper' if upper else 'under')
            r,u=uv(g)
            angle=(u*31-16)*2*np.pi/44 if upper else (-16-u*13)*2*np.pi/44
            start=93*(1-np.cos(angle))
            f=start+(521-start)*r
            xyz=np.stack([np.interp(f,[0,267,528],axis) for axis in np.stack([shoulder,elbow,wrist]).T],axis=2)
            radius=np.interp(f,[0,142,268,528],[46,68,57,42])
            xyz+=np.stack([np.cos(angle)*radius*.945,-np.sin(angle)*radius,np.cos(angle)*radius*.31],axis=2)
            self.x[g]=xyz
            self.pin[g[-1]]=.06
        collar=G('under_collar')
        r,u=uv(collar)
        roots=np.vstack([shoulder_line[:6],neckline[12:]])
        self.x[collar]=roots[None,:,:]+np.stack([r*40*np.sin(u*2.25),r*40*np.cos(u*2.25),np.sin(r*np.pi)*17-34*r],axis=2)
        self.pin[collar]=.1

    def fit(self,inner=()):
        n=len(self.x)
        I=eye(n,format='csr')
        e=np.vstack([self.edges,self.diag])
        D=I[e[:,0]]-I[e[:,1]]
        rest=np.linalg.norm(D@self.flat,axis=1)
        weight=np.where(np.arange(len(e))<len(self.edges),1.,.48)
        a,b,c=np.array(self.bends).T
        B=I[a]-2*I[b]+I[c]
        C=I[self.pairs[:,0]]-I[self.pairs[:,1]]
        K=B.T@B
        S=C.T@C
        x=self.x
        # Closest points refreshed between nonlinear minimizations.
        for it,w in enumerate([.4,1,3,10,20,40,80,160,280]):
            hit,normal=skin.project(x)
            contact=[(np.arange(n),hit,normal,10. if self.key=="tailcoat" else 5.)]
            for tree,xyz in inner:
                dist,j=tree.query(x)
                h=xyz[j]
                vec=normal.copy()
                vec/=np.maximum(1,np.linalg.norm(vec,axis=1))[:,None]
                ids=np.where((dist<20)&(((h-hit)*normal).sum(1)>0))[0]
                contact.append((ids,h[ids],vec[ids],5.))
            A=.12*K+w*S
            pins=self.pin[:,None]*(1+max(0,4-it)*3)
            def obj(u):
                p=u.reshape(-1,3)
                dp=D@p
                length=np.maximum(1e-5,np.linalg.norm(dp,axis=1))
                err=length-rest
                state=A@p
                d=p-self.guide
                value=.5*((weight*err**2).sum()+(p*state).sum()+(pins*d*d).sum())
                grad=state+pins*d+D.T@(dp*(weight*err/length)[:,None])
                for ids,h,norm,gap in contact:
                    r=np.minimum(0,((p[ids]-h)*norm).sum(1)-gap)
                    k=min(24,1+it*3)
                    value+=.5*k*(r*r).sum()
                    grad[ids]+=k*r[:,None]*norm
                return value,grad.ravel()
            x=minimize(obj,x.ravel(),method='L-BFGS-B',jac=True,options=dict(maxiter=75,ftol=1e-10)).x.reshape(-1,3)
            print(it,'seam',np.round(np.percentile(np.linalg.norm(C@x,axis=1),[95,100]),2),
                  'strain',np.round(np.percentile(abs(np.linalg.norm(D@x,axis=1)/rest-1),[90,99]),3),flush=True)
        self.x=x


if __name__=='__main__':
    tag,key=sys.argv[1:]
    base=lab/tag
    if not tag.isalnum() or key not in ('trouser','tailcoat'):raise ValueError((tag,key))
    if key=='trouser':
        base.mkdir(exist_ok=False)
    elif not (base/'selected.json').exists():
        raise RuntimeError('Select the trouser trial first')
    save(base,'body',v,skinF)
    if key=='trouser':save(base,'shirt',*shirt())
    net=Net(key)
    inner=[]
    if key=='tailcoat':
        for part in ('trouser',):
            p,_=read(base,part)
            inner.append((cKDTree(p),p))
    net.fit(inner)
    save(base,key,net.x,net.t)
    (base/(key+'.parts')).write_text(json.dumps(net.parts))
