"""Static sewn test. Units mm. Run after cut_source.cjs from the repository root."""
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
rim=np.unique(np.sort(quads[:,[0,1,1,2,2,3,3,0]].reshape(-1,2)),axis=0)
diag=quads[:,[0,2,1,3]].reshape(-1,2)
edges=np.vstack((rim,diag))
rest=size(flat,edges)
E=index[edges]
weight=np.clip(11/rest,.6,2.3)**1.5
weight[len(rim):]*=.46
a,b=np.unique(np.vstack([E[:len(rim)],E[:len(rim),::-1]]),axis=0).T
lap=coo_matrix((1/np.bincount(a)[a],(a,b)),shape=(n,n)).tocsr()-coo_matrix((np.ones(n),(np.arange(n),np.arange(n))),shape=(n,n))
from net_spline import patch_matrices,membrane
patches=mesh[:4]+mesh[6:]
for s in (sr,sl):
    patches.extend([s[:-vent],s[-vent-2:,:slit+1],s[-vent-2:,slit+1:]])
ops=patch_matrices(patches,flat,index)
pin=np.full(n,.001)
goal=base.copy()
goal[:,2]-=7
for i in (6,7,8,9):
    j=index[mesh[i]]
    pin[j]=.92 if i==7 else .32
    goal[j]=grids[i]
for f in (fr,fl):
    j=index[f[:,1]]
    pin[j]=.15
    goal[j,0]=0
    goal[j,1]=np.interp(goal[j,2],[880,1000,1150,1300,1440],[-121,-127,-119,-128,-70])+(2 if f is fr else -2)
    pin[index[f[:,0]]]=.09
    goal[index[f[:,0]]]=goal[j]+[12 if f is fr else -12,0,0]
for s in (sr,sl):
    base[index[s[0,0]],2]=1274
    j=index[s[0,N]]
    goal[j]=[np.sign(base[j,0])*183,0,1453]
    pin[j]=.4
for s,new in zip((sr,sl),ids):
    u=index[s[-vent:,slit]]
    w=index[new]
    pin[u]=pin[w]=.45
    goal[u]=goal[w]=base[u]
    goal[w,1]-=1.5
for f in (fl,fr):
    for k in range(3):
        j=index[f[:,k]]
        pin[j]=.035
        goal[j,1]=goal[index[f[:,1]],1]
        goal[j,0]=(1 if f is fl else -1)*[-12,0,11][k]
for i,row in enumerate(tucks):
    a,b,c=index[row]
    assert a==c
    sign=-1 if i<2 else 1
    theta=((net.folds[i%2]+1)/N-1)*np.pi
    goal[b]=goal[a]+10*np.array([sign*np.cos(theta),np.sin(theta),.32])
    base[b]=goal[b]
    pin[b]=.8
pants=net.faces[np.concatenate([np.arange(g['offset']//3,(g['offset']+g['count'])//3) for g in net.meta['batches'] if g['piece']=='pants'])]
pantsurf=Surface(v,pants)
skin=Surface(v,skinF)
samples=np.vstack([np.arange(n)[:,None].repeat(2,axis=1),E])
role=np.zeros(n)
role[index[np.hstack([x.ravel() for x in mesh[:4]])]]=-1
for s in (sr,sl):
    role[index[s[1:]]]=1
    role[index[s[0]]]=0
def solve(x):
    p=x.reshape(-1,3)
    loss,g=springs(p,E,rest,weight)
    val,dg=membrane(ops,p,stiff=stiff,bend=.95)
    loss+=val
    g+=dg
    # Penalize departures from the measured rest metric beyond 3 percent.
    a,b=E.T
    diff=p[a]-p[b]
    ll=np.maximum(np.linalg.norm(diff,axis=1),1e-8)
    r=ll-np.clip(ll,.97*rest,1.03*rest)
    z=barrier*weight*r
    loss+=.5*r@z
    dr=diff*(z/ll)[:,None]
    g+=scatter(n,a,dr)-scatter(n,b,dr)
    # Keep the two sides of the collar fold apart (outward radial clearance).
    for u,w,axis in layers:
        dz=np.minimum(0,np.sum((p[u]-p[w])*axis,axis=1)-4)
        loss+=contact*dz@dz
        push=(2*contact*dz)[:,None]*axis
        g[u]+=push
        g[w]-=push
    for sign,j in [(-1,index[stand[:,0]]),(1,index[stand[:,-1]])]:
        dif=np.minimum(0,sign*p[j,0]-1.4)
        loss+=contact*dif@dif
        g[j,0]+=2*contact*sign*dif
    # Stay below the axillary fold where the medial axis makes nearest
    # skin normals ambiguous. Let cloth slide along this guide.
    dz=np.maximum(0,p[:,2]-1274-.009*p[:,1]**2)
    dz*=pit
    loss+=contact*dz@dz
    g[:,2]+=2*contact*dz
    g[:,1]-=.036*contact*dz*p[:,1]
    tx=p[center,0]
    loss+=.6*tx@tx
    g[center,0]+=1.2*tx
    # Ordered layers along the placket.
    dif=p[inside,1]-p[outside,1]
    r=np.minimum(dif-2,0)
    loss+=8*r@r
    np.add.at(g[:,1],inside,16*r)
    np.add.at(g[:,1],outside,-16*r)
    bend=lap@p
    delta=p-goal
    loss+=.5*np.sum(pin[:,None]*delta**2)+.35*np.sum(bend**2)
    g+=pin[:,None]*delta+.70*(lap.T@bend)
    r=np.minimum(0,np.sum((p[near].mean(1)-hit)*normal,axis=1)-gap)
    loss+=contact*r@r
    g+=scatter(n,near.ravel(),np.repeat((contact*r)[:,None]*normal,2,axis=0))
    if it>1:
        r=np.minimum(0,np.sum((p[nearT].mean(1)-hitT)*normT,axis=1)-3)
        loss+=contact*r@r
        g+=scatter(n,nearT.ravel(),np.repeat((2*contact/3*r)[:,None]*normT,3,axis=0))
    r=np.minimum(0,role*(abs(p[:,0])-limit)-2.3)
    loss+=.5*np.sum(sep*r*r)
    g[:,0]+=r*role*np.sign(p[:,0])*sep
    return loss,g.ravel()
center=index[np.r_[fl[:,1],fr[:,1]]]
layers=[]
for row in range(1,5):
    u=index[leaf[row]]
    w=index[stand[min(row,3),1:-1]]
    axis=goal[u].copy()
    axis[:,2]=0
    axis/=np.linalg.norm(axis,axis=1)[:,None]
    layers.append((u,w,axis))
inside=index[fr[1:,:3]].ravel()
outside=index[fl[1:,2::-1]].ravel()
x=base.copy()
for it in range(14):
    stiff=[.08,.35,1,2,4,6,8,9,10,10,10,10,10,10][it]
    barrier=[0,.1,.8,2,5,10,18,28,45,65,125,220,450,900][it]
    contact=6+barrier*.34
    if it>1:
        tris=Q[:,[0,1,2,0,2,3]].reshape(-1,3)
        pts=x[tris].mean(1)
        focus=(abs(pts[:,0])<205)&(pts[:,2]>1230)
        h,nt=skin.project(pts[focus])
        close=np.linalg.norm(pts[focus]-h,axis=1)<11
        nearT,hitT,normT=tris[focus][close],h[close],nt[close]
    points=x[samples].mean(1)
    h,normals=skin.project(points)
    active=np.linalg.norm(points-h,axis=1)<(48 if it==0 else 14)
    near,hit,normal=samples[active],h[active],normals[active]
    lower=points[:,2]<1110
    hp,npant=pantsurf.project(points[lower])
    close=(np.linalg.norm(hp-points[lower],axis=1)<26)&(np.sum(npant[:,:2]*hp[:,:2],axis=1)>45)
    near=np.vstack((near,samples[lower][close]))
    hit=np.vstack((hit,hp[close]))
    normal=np.vstack((normal,npant[close]))
    if it>=1:
        shell=Surface(x,Q[np.isin(labels,[0,1,2,3])][:,[0,1,2,0,2,3]].reshape(-1,3))
        j=index[leaf[1:]].ravel()
        h,normals=shell.project(x[j])
        ok=(np.linalg.norm(h-x[j],axis=1)<22)&(normals[:,2]>.15)
        near=np.vstack([near,np.repeat(j[ok,None],2,axis=1)])
        hit=np.vstack([hit,h[ok]])
        normal=np.vstack([normal,normals[ok]])
    gap=3.8
    a,b,z=x.T
    limit=154+.0005*b*b+np.maximum(0,1260-z)*.14
    pit=np.zeros(n,bool)
    for s in (sr,sl): pit[index[s[0,[0,1,-2]]]]=True
    sep=((abs(abs(a)-limit)<32)&(z>1130)&(z<1325+.003*b*b)&(abs(b)<82))*min(8,contact*.5)
    x=minimize(solve,x.ravel(),jac=True,method='L-BFGS-B',options=dict(maxiter=105 if it==0 else 55)).x.reshape(-1,3)
    strain=abs(size(x,E[:len(rim)])/rest[:len(rim)]-1)*100
    print(it,np.percentile(strain,[50,90,99,100]),flush=True)
print(x[E[np.argmax(strain)]])
tri=Q[:,[0,1,2,0,2,3]].reshape(-1,3)
mask=np.tile([3,6],len(Q))
sewn=set()
for a,b in seams:
    for u,w in zip(index[a[:-1]],index[a[1:]]):sewn.add(tuple(sorted((u,w))))
for i,row in enumerate(tri):
    for j in range(3):
        if tuple(sorted((row[j],row[(j+1)%3]))) in sewn:mask[i]|=8<<j
np.savez(work/'net.npz',x=x,tri=tri,labels=np.repeat(labels,2),skin=skinF,v=v,pants=pants)
# Buttons have their own vertices and no welded edges to the cloth.
buttons=[]; bf=[]
for row in [4,11,18,25,32,39,46]:
    c=x[index[fl[row,1]]]+[0,-2,0]
    j=len(x)+len(buttons)
    buttons.extend([c+[5*np.cos(t),0,5*np.sin(t)] for t in np.arange(6)*np.pi/3])
    bf.extend([(j,j+k,j+k+1) for k in range(1,5)])
np.vstack([x,buttons]).astype('<f4').tofile(work/'net.xyz')
np.vstack([tri,bf]).astype('<u4').tofile(work/'net.tri')
np.r_[mask,np.zeros(len(bf))].astype('u1').tofile(work/'net.edges')
print('quads',len(Q),'welded seam samples',sum(len(a) for a,b in seams))
