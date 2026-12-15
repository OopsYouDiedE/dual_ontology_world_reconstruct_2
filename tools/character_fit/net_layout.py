"""Shared seam and registration data. Units mm. Run after cut_source.cjs from the repository root."""
from threadpoolctl import threadpool_limits
import numpy as np
from scipy.optimize import minimize
from scipy.sparse import coo_matrix
from detective_fit import Surface
threads=threadpool_limits(1)
import detective_net as net
from detective_net import parts,N,K,M,J,L,slit,vent,work,v,skinF,shoulder,elbow,wrist
def scatter(n,ids,d):
    return np.stack([np.bincount(ids,x,minlength=n) for x in d.T],axis=1)

def springs(p,e,target,w):
    a,b=e.T
    dx=p[a]-p[b]
    l=np.linalg.norm(dx,axis=1)
    r=l-target
    grad=(w*r/np.maximum(l,1e-8))[:,None]*dx
    return .5*np.sum(w*r*r),scatter(len(p),a,grad)-scatter(len(p),b,grad)


def size(p,e):
    return np.linalg.norm(p[e[:,0]]-p[e[:,1]],axis=1)

# A coarse registration atlas only seeds the nonlinear solve.
def body(q,front):
    u,h=q.transpose(2,0,1)
    z=1503-h
    r=np.interp(h,[0,80,175,228,380,500,630],[180,169,165,158,128,148,159])
    t=u/np.maximum(abs(u).max(axis=1,keepdims=True),1)*np.pi/2
    x=r*np.sin(t)
    y=np.interp(h,[0,70,190,255,390,550],[55,92,125,131,120,132])*np.cos(t)
    if front: y=-y-5
    # Pre-align the top row along the shoulder slope.
    j=np.arange(len(q))[:,None]+(K if q is parts[2] else 0)
    f=np.clip(1-j/N,0,1)**1.5
    x=(1-f)*x+f*u
    y=y*(1-f)+f*y*np.maximum(0,1-(abs(u)/76)**2)
    return np.stack((x,y,z),axis=2)
def sleeve(q,sign,cuff=False):
    j=np.arange(q.shape[1])
    if cuff:
        phi=(2*j/(2*N-4)+slit/N-1)*np.pi
        z=np.linspace(wrist[2]+49,wrist[2]-3,len(q))[:,None]+0*phi
    else:
        phi=(j/N-1)*np.pi
        z=1459-q[:,:,1]*.91-np.clip(1-np.arange(L+1)[:,None]/15,0,1)*57*(1-np.cos(phi))/2
    return tube(phi,z,sign)
def tube(phi,z,sign):
    r=np.interp(z,[920,970,1110,1270,1460],[33,34,47,56,63])
    x=np.interp(z,[wrist[2],elbow[2],shoulder[2]],[wrist[0],elbow[0],shoulder[0]])
    y=np.interp(z,[wrist[2],elbow[2],shoulder[2]],[wrist[1],elbow[1],shoulder[1]])
    return np.stack([sign*(x+r*.95*np.cos(phi)),y+r*np.sin(phi),z+r*.31*np.cos(phi)],axis=2)
def collar(q,leaf):
    t=np.linspace(0,1,len(q))[:,None]
    a=np.linspace(-1,1,q.shape[1])[None,:]
    phi=a*(3.25 if not leaf else 3.04-.12*t)
    r=57+27*t if leaf else 54+5*t
    z=1518+19*np.cos(phi)-np.maximum(0,-np.cos(phi))*24
    z=z-(t*(34+27*a**6) if leaf else t*29)
    return np.stack([r*np.sin(phi),r*np.cos(phi)-5,z],axis=2)
grids=[body(q,i in (0,3)) for i,q in enumerate(parts[:4])]
grids.extend([sleeve(parts[i],-1 if i%2==0 else 1,i>=8) if i not in (6,7) else collar(parts[i],i==7) for i in range(4,10)])
flat=[]; mesh=[]; seed=[]; quads=[]; ids=[]; labels=[]
for i,(q,p) in enumerate(zip(parts,grids)):
    g=np.arange(q.size//2).reshape(q.shape[:2])+len(flat)
    flat.extend(q.reshape(-1,2))
    seed.extend(p.reshape(-1,3))
    quad=np.stack((g[:-1,:-1],g[:-1,1:],g[1:,1:],g[1:,:-1]),axis=2)
    if i in (4,5):
        # Cut the back vent by duplicating one rim, retaining a shared tip.
        new=np.arange(len(flat),len(flat)+vent)
        flat.extend(np.array(flat)[g[-vent:,slit]])
        seed.extend(np.array(seed)[g[-vent:,slit]])
        quad[-vent:,slit,3]=new
        quad[-vent+1:,slit,0]=new[:-1]
        ids.append(new)
    mesh.append(g)
    if i in (3,5,9):quad=quad[:,:,[0,3,2,1]]
    quads.extend(quad.reshape(-1,4))
    labels.extend([i]*(quad.size//4))
flat=np.array(flat);seed=np.array(seed);quads=np.array(quads)
seams=[]
tucks=[]
def sew(a,b):
    if len(a)!=len(b): raise ValueError('unmatched sewing edges')
    u,w=[np.linalg.norm(np.diff(flat[k],axis=0),axis=1) for k in (a,b)]
    if max(abs(u-w))>.05: raise ValueError((u,w))
    print('seam',len(u),'max mismatch',round(max(abs(u-w)),4))
    seams.append((a,b))
fr,yoke,back,fl,sr,sl,stand,leaf,cr,cl=mesh
sew(yoke[-1],back[0])
for i,(f,s,c,side) in enumerate([(fr,sr,cr,0),(fl,sl,cl,-1)]):
    y=yoke[:,M::(-1 if i==0 else 1)]
    sew(f[0,9:],y[0,J:])
    sew(f[N:,-1],back[N-K:,side])
    sew(s[0,:N+1],f[:N+1,-1][::-1])
    sew(s[0,N:N+K+1],y[:,-1])
    sew(s[0,N+K:],back[:N-K+1,side])
    sew(s[:,0],s[:,-1])
    lip=np.r_[ids[i][-1],s[-1,slit+1:],s[-1,1:slit+1]]
    start=2*N-slit
    offset=0
    sew(c[0,:start+1],lip[:start+1])
    lip[start]=s[-1,0]
    for k in net.folds:
        end=k+2*N-slit
        sew(c[0,start-offset:end-offset+1],lip[start:end+1])
        tucks.append(lip[end:end+3])
        start=end+2
        offset+=2
    sew(c[0,start-offset:],lip[start:])
    sew((stand[-1] if i==0 else stand[-1,::-1])[:15],np.r_[f[0,:10],y[0,J-1::-1]])
sew(stand[0,1:-1],leaf[0])
parent=np.arange(len(flat))
for a,b in seams:
    for i,j in zip(a,b):
        while parent[i]!=i:i=parent[i]
        while parent[j]!=j:j=parent[j]
        parent[j]=i
while np.any(parent!=parent[parent]):parent=parent[parent]
_,index=np.unique(parent,return_inverse=True)
n=index.max()+1
base=scatter(n,index,seed)/np.bincount(index)[:,None]
Q=index[quads]
