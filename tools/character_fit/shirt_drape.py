"""Recover flat mid-surfaces, then drape them in the registered detective pose."""
import json
import numpy as np
from cut_chart import work,studio,flatten,read,split
from scipy.optimize import minimize
from scipy.spatial import cKDTree
from detective_fit import Surface
from PIL import Image,ImageDraw,ImageFont

def norm(v):
    return np.linalg.norm(v,axis=-1)

def cross(x,y):
    return x[...,0]*y[...,1]-x[...,1]*y[...,0]

def area(q,f):
    a,b,c=q[f].transpose(1,0,2)
    return cross(b-a,c-a)

from detective_panels import polygons
from collections import defaultdict
from scipy.sparse import coo_matrix

meta,v,faces,bits=read('detective','Shirt')
v*=1000
copies=np.arange(len(v))
for i in meta['duplicates']:
    copies[i]=copies[i-1]
def select(test):
    return np.concatenate([np.arange(g['offset']//3,(g['offset']+g['count'])//3)
                           for g in meta['batches'] if test(g)])

ix=select(lambda g:g['piece']=='shirt' and g.get('part')!='button' and g['kind']!='line')
f,src,labels,borders=split(v,copies[faces[ix]],bits[ix],topology=True)
assert len(borders)==12
xyz=v[src]
q=np.zeros((len(src),2))
quads=[]
pairs=defaultdict(list)
parts=[]
for i,border in enumerate(borders):
    rows=labels==i
    ids,t=np.unique(f[rows],return_inverse=True)
    t=t.reshape(-1,3)
    quads.extend(ids[np.array(list(polygons(t,bits[ix][rows])))])
    boundary=np.array(border)
    p=flatten(xyz[ids],t,np.searchsorted(ids,np.unique(boundary[:,:2])))
    if np.median(area(p,t))<0:
        p[:,0]*=-1
    q[ids]=p
    edges,n=np.unique(np.sort(t[:,[0,1,1,2,2,0]].reshape(-1,2)),axis=0,return_counts=True)
    holes=7 if i==8 else 1 if i>=10 else 0
    assert n.max()==2 and len(ids)-len(edges)+len(t)==1-holes
    assert len(np.unique(boundary[:,:2]))==len(boundary)==sum(n==1)
    for a,b,k in border:
        if k:pairs[k].append([a,b])
    parts.append((ids,boundary))
assert all(np.array_equal(src[a],src[b[::-1]]) for a,b in pairs.values())
def check(q):
    for i,(ids,border) in enumerate(parts):
        a,b=q[border[:,:2]].transpose(1,0,2)
        side=cross((b-a)[:,None],a[None]-a[:,None])*cross((b-a)[:,None],b[None]-a[:,None])
        hit=side< -1e-7
        assert not (hit&hit.T).any()
        print(i+1,np.ptp(q[ids],0).round(),sum(area(q,f[labels==i])<=0),np.sum(hit&hit.T)//2)
quad=np.array(quads)
rim=np.unique(np.sort(quad[:,[0,1,1,2,2,3,3,0]].reshape(-1,2)),axis=0)
edges=np.vstack((rim,quad[:,[0,2]],quad[:,[1,3]]))
def lengths(p,edges):
    return norm(p[edges[:,0]]-p[edges[:,1]])

def scatter(n,ids,d):
    return np.stack([np.bincount(ids,x,minlength=n) for x in d.T],axis=1)

def springs(p,e,target,w):
    a,b=e.T
    dx=p[a]-p[b]
    l=norm(dx)
    r=l-target
    grad=(w*r/np.maximum(l,1e-8))[:,None]*dx
    return .5*np.sum(w*r*r),scatter(len(p),a,grad)-scatter(len(p),b,grad)

# Fit planar edge lengths while keeping both lips of each stitch close
# to their common measured length. Protect positive triangle areas.
sewn=np.array(list(pairs.values())).reshape(-1,2)
flat_edges=np.vstack((edges,sewn))
l0=lengths(xyz,flat_edges)
weights=np.r_[np.ones(len(rim)),np.full(2*len(quad),.4),np.full(len(sewn),9.)]
weights*=np.clip(12/l0,.5,5)**1.5
minimum=.45*area(q,f)
def iron(x):
    x=x.reshape(-1,2)
    loss,g=springs(x,flat_edges,l0,weights)
    a,b=sewn.T
    diff=x[a]-x[b]
    l=norm(diff)
    mismatch=l-l.reshape(-1,2)[:,::-1].ravel()
    cost=16.
    delta=(cost*mismatch/l)[:,None]*diff
    g+=scatter(len(x),a,delta)-scatter(len(x),b,delta)
    loss+=.25*cost*mismatch@mismatch
    r=np.minimum(0,area(x,f)-minimum)/minimum
    a,b,c=x[f].transpose(1,0,2)
    for i,d in enumerate([b-c,c-a,a-b]):
        g+=scatter(len(x),f[:,i],(50*r/minimum)[:,None]*d[:,::-1]*[1,-1])
    return loss+25*r@r,g.ravel()

q=minimize(iron,q.ravel(),jac=True,method='L-BFGS-B',options=dict(maxiter=320)).x.reshape(-1,2)
check(q)
assert np.min(area(q,f))>0
print('stitch mismatch mm',np.percentile(abs(np.diff(lengths(q,sewn).reshape(-1,2))),[50,95,100]))
print('strain',np.percentile(abs(lengths(xyz,rim)/lengths(q,rim)-1)*100,[50,90,99,100]))
out=studio/'evidence'
def plot():
    scale=2
    canvas=Image.new('RGB',(2000*scale,1360*scale),'#f7f5ef')
    pen=ImageDraw.Draw(canvas)
    def label(x,y,text,size,color='#183c45',anchor='lt'):
        pen.text((scale*x,scale*y),text,font=ImageFont.truetype('C:/Windows/Fonts/msyh.ttc',size*scale),fill=color,anchor=anchor)
    label(55,38,'侦探   /   衬衫平面裁片',36)
    label(1945,48,'A 姿网格展开     ·     12 片     ·     同一比例     ·     未加缝份',23,anchor='rt')
    for y in [105,796,1255]:
        pen.line((110,y*2,3890,y*2),fill='#a6b9b7',width=2)
    cells=[(615,457),(1000,543),(1385,457),(1000,226),(260,430),(1740,430),
           (356,921),(957,992),(1653,1026),(1845,1026),(352,1060),(352,1180)]
    names=['左前片','后身','右前片','后育克','左袖','右袖','领座','翻领','门襟','底襟','右袖口','左袖口']
    for i,((ids,boundary),center,title) in enumerate(zip(parts,cells,names)):
        geom=q.copy()
        if i>=10:
            vec=np.linalg.svd(q[ids]-q[ids].mean(0),full_matrices=False)[2][0]
            u,w=vec
            geom=q@np.array([[u,-w],[w,u]])
        factor=1.0
        xy=((geom-(geom[ids].min(0)+geom[ids].max(0))/2)*factor+center)*scale
        for row in quad[np.isin(quad[:,0],ids)]:
            pen.polygon([tuple(x) for x in xy[row]],fill='#e1ece9',outline='#58777e',width=1)
        for a,b,k in boundary:
            pen.line([tuple(xy[a]),tuple(xy[b])],fill='#ba482b' if k else '#1b404b',width=4)
        y=747 if i<6 else (998 if i in (8,9) else 818)
        if i==3:y=350
        if i>=10:y=center[1]-8
        label(center[0]-102 if i in (8,9) else center[0] if i<10 else 65,y,f'{i+1:02}   {title}',21,anchor='mt' if i<10 else 'lt')
    pen.line((110,2610,310,2610),fill='#193c42',width=6)
    label(180,1294,'100 mm',20)
    label(440,1294,'红线    配对缝边',21,'#ae4029')
    label(780,1294,'深线    自由边与扣眼',21)
    label(1940,1294,'7 个前扣眼   /   2 个袖扣眼   /   纽扣独立',21,anchor='rt')
    canvas.save(out/'shirt-flat.png')
    canvas.resize((2000,1360),Image.Resampling.LANCZOS).save(work/'shirt-flat-preview.png')
plot()
# Matched seam copies share one solve index. Keep distinct render UVs.
unique,idx=np.unique(src,return_inverse=True)
base=v[unique]
rest=lengths(q,edges)
e=idx[edges]
w=np.clip(12/rest,.5,5)**1.7
w[len(rim):]*=.32
n=len(base)
def lap(edges):
    a,b=np.vstack([edges,edges[:,::-1]]).T
    return coo_matrix((np.ones(len(a))/np.bincount(a)[a],(a,b)),shape=(n,n)).tocsr()-coo_matrix((np.ones(n),(np.arange(n),np.arange(n))),shape=(n,n))
L=lap(e[:len(rim)])
skin=Surface(v,faces[select(lambda g:g['piece'] in ('neck','head','hands','limbs','anatomy'))])
pin=np.full(n,.014)
for i in range(6,12):
    pin[idx[parts[i][0]]]=.8
pin[idx[sewn.ravel()]]=np.maximum(.08,pin[idx[sewn.ravel()]])
goal=base.copy()
goal[:,2]-=np.clip((1.45e3-base[:,2])/300,0,1)*4
samples=np.vstack([np.repeat(np.arange(n)[:,None],2,axis=1),e[:len(rim)]])
# Keep the pressed cuff bands in their registered orientation.
fixed=np.concatenate([idx[ids] for ids,_ in parts[10:]])
goal[fixed]=base[fixed]
pin[fixed]=50
# Separate the inner sleeve from the side body near the armpit.
role=np.zeros(n)
for i,(ids,_) in enumerate(parts[:6]):
    role[idx[ids]]=-1 if i<4 else 1
shared=np.intersect1d(np.concatenate([idx[p[0]] for p in parts[:4]]),
                      np.concatenate([idx[p[0]] for p in parts[4:6]]))
role[shared]=0
a,b,c=base.T
limit=153+.0017*b*b
region=(abs(abs(a)-limit)<15)&(c>1250)&(c<1335+.002*b*b)&(abs(b)<65)
weight=region*4.
def solve(x):
    p=x.reshape(-1,3)
    loss,g=springs(p,e,rest,w)
    r=np.minimum(0,role*(abs(p[:,0])-limit)-2.2)
    loss+=.5*np.sum(weight*r*r)
    g[:,0]+=r*role*np.sign(p[:,0])*weight
    bend=L@p
    delta=p-goal
    loss+=.5*np.sum(pin[:,None]*delta**2)+.16*np.sum(bend**2)
    g+=pin[:,None]*delta+.32*(L.T@bend)
    r=np.minimum(0,np.sum((p[near].mean(1)-hit)*normal,axis=1)-gap)
    loss+=6*r@r
    g+=scatter(n,near.ravel(),np.repeat((6*r)[:,None]*normal,2,axis=0))
    g[fixed]=0
    return loss,g.ravel()

x=base.copy()
for iteration in range(4):
    s=x[samples].mean(1)
    h,normal=skin.project(s)
    active=norm(s-h)<13
    near,hit,normal=samples[active],h[active],normal[active]
    gap=2.0
    x=minimize(solve,x.ravel(),jac=True,method='L-BFGS-B',options=dict(maxiter=75)).x.reshape(-1,3)
    print('drape',iteration,np.percentile(abs(lengths(x,idx[rim])/rest[:len(rim)]-1)*100,[50,90,99,100]),np.percentile(norm(x-base),[50,90,100]))
result=v.copy()
result[unique]=x
result=result[copies]
for g in meta['batches']:
    if g.get('part')=='button':
        ids=np.unique(faces[g['offset']//3:(g['offset']+g['count'])//3])
        _,j=cKDTree(base).query(v[ids].mean(0))
        result[ids]+=x[j]-base[j]
(result/1000).astype('<f4').tofile(work/'shirt_drape.xyz')
