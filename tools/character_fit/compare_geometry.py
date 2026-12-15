"""Fixed-camera shape validation on the four original six-view drawings.

Cameras are registered once, independently of the reconstructions. The two
validation shapes (rear oblique and opposite oblique) are never supplied to a
solver. This tests novel contour extrapolation conditional on known cameras.
No metric 3D ground truth for these drawings exists.
"""
import argparse
import json
from pathlib import Path
import numpy as np
from scipy import ndimage as nd
from skimage.measure import marching_cubes

from audit_heads import REG,OUT,ROOT
from dimensions import Measurements
from soma_fit import Body
from soma_face import marks,join,FACE_WIDTH
from views import targets
from gesture import Gesture

WORK=ROOT/'artifacts/figure_fit'
INPUT=(0,1,2,4)
TEST=(3,5)
CAST=json.loads((OUT/'atlas.js').read_text('utf8').split('=',1)[1])
Y=np.linspace(.033,.965,119)
GRID=112


def person(key):
    c=Measurements(next(p for p in CAST if p['key']==key))
    marks(c)
    return c


def template(key,views=INPUT,ridge=.56):
    c=person(key)
    b=join(Body(c),views,ridge)
    # The complete template is preserved. Only the skull participates in
    # support measurements. Ear and neck contours are not skull observations.
    f=b.f[(b.head[b.f].sum(1)>=2)&(b.cranium[b.f].sum(1)>=3)]
    return b.local,np.vstack([f[:,[0,1,2]],f[:,[2,3,0]]])


def compact(mesh):
    verts,tris=mesh
    ix,inv=np.unique(tris.ravel(),return_inverse=True)
    return verts[ix],inv.reshape(-1,3)


def cameras(key,indices):
    return np.array([REG[key]['views'][i]['angle'] for i in indices])


def grid(n=GRID):
    return [np.linspace(-.54,.54,n,dtype='f'),np.linspace(-.028,1.028,n,dtype='f'),
            np.linspace(-.72,.68,int(n*1.25),dtype='f')]


def support(key,y,indices=INPUT):
    """Horizontal slabs in head-height units, with missing ear segments
    interpolated. Rear views constrain the upper vault only. The depth prior
    at the hinge is shared by all of the free-surface methods.
    """
    goals=targets(REG[key],y)
    bounds=[]
    for j in indices:
        (lo,a),(hi,b)=goals[j]
        def fill(v,w):
            visible=w>0
            return np.interp(y,y[visible],v[visible])
        lo=fill(lo,a)
        hi=fill(hi,b)
        if j==0:
            half=(hi-lo)*.5
            m=(y>.44)&(y<.73)
            half[m]=np.interp(y[m],[.44,.55,.66,.73],FACE_WIDTH[key])
            lo,hi=-half,half
        bounds.append([lo,hi])
    return np.asarray(bounds)


def hull(key,axes=None):
    """Intersection of oriented silhouette slabs with one symmetry plane."""
    xs,ys,zs=axes if axes is not None else grid()
    x,y,z=np.ix_(xs,ys,zs)
    field=np.broadcast_to(np.minimum(y,1-y),(len(xs),len(ys),len(zs))).copy()
    bounds=support(key,ys)
    for j,i in enumerate(INPUT):
        lo,hi=bounds[j][:,None,:].astype('f')[:,:,:,None]
        theta=np.deg2rad(cameras(key,[i])[0])
        u=x*np.float32(np.cos(theta))-z*np.float32(np.sin(theta))
        # On the oblique the rear half is occluded below the ear. Mirroring
        # the observed cheek does not restore that missing observation.
        w=np.minimum(u-lo,hi-u)
        if i==1:
            w=np.where(y>.43,u-lo,w)
        if i==4:
            w=np.where(y>.43,1.,w)
        np.minimum(field,w,out=field)
    return np.minimum(field,field[::-1])


def surface(field,axes=None,sigma=.65):
    axes=axes or grid()
    if sigma:
        field=nd.gaussian_filter(field,sigma)
    # A missing surface cannot win thanks to a small error on a few samples.
    assert np.min(field)<0<np.max(field)
    v,f,_,_=marching_cubes(field,level=0,spacing=[t[1]-t[0] for t in axes],allow_degenerate=False)
    return v+np.array([a[0] for a in axes]),f


def contours(mesh,angles,levels=Y):
    p,f=mesh
    # Efficient row support along edge interiors. Missing scan lines are
    # explicitly marked for open or disconnected predictions.
    e=np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]])
    u,v=p[e[:,0]],p[e[:,1]]
    valid=np.abs(u[:,1]-v[:,1])>1e-9
    u,v=u[valid],v[valid]
    start=np.searchsorted(levels,np.minimum(u[:,1],v[:,1]),side='left')
    end=np.searchsorted(levels,np.maximum(u[:,1],v[:,1]),side='left')
    count=end-start
    base=np.cumsum(count)-count
    row=np.arange(count.sum())+np.repeat(start-base,count)
    idx=np.repeat(np.arange(len(count)),count)
    a,b=u[idx],v[idx]
    t=(levels[row]-a[:,1])/(b[:,1]-a[:,1])
    x,z=(a+(b-a)*t[:,None])[:,[0,2]].T
    out=np.full((len(angles),2,len(levels)),np.nan)
    for i,angle in enumerate(np.radians(angles)):
        q=x*np.cos(angle)-z*np.sin(angle)
        np.fmin.at(out[i,0],row,q)
        np.fmax.at(out[i,1],row,q)
    return out


def score(key,mesh):
    predicted=contours(mesh,cameras(key,range(6)))
    truth=np.asarray(targets(REG[key],Y))
    mask=truth[:,:,1]>0
    error=np.abs(truth[:,:,0]-predicted)
    # A missing horizontal support incurs the width of half a head.
    missing=~np.isfinite(error)
    e=100*np.where(missing,.5,error)
    all_views=[e[i][mask[i]] for i in range(6)]
    train=np.concatenate([all_views[i] for i in INPUT])
    test=np.concatenate([all_views[i] for i in TEST])
    v,f=compact(mesh)
    return dict(input=round(float(train.mean()),4),held=round(float(test.mean()),4),
                p90=round(float(np.percentile(test,90)),4),missing=int((missing&mask).sum()),
                views=[round(float(a.mean()),4) for a in all_views],vertices=len(v),faces=len(f))


def fitting(key):
    """Only the marked front and profile initialize pose. Each validation
    view keeps its original hip anchor, nominal angle and initial scale.
    """
    result={}
    for label,views,free in [('orthogonal',(0,2),False),('bundle',(0,2),True)]:
        r=Gesture(person(key),views,free).report
        n=np.array(r['count'])[[1,3]]
        val=np.array(r['perView'])[[1,3]]
        result[label]=round(float(np.average(val,weights=n)),3)
    report=Gesture(person(key)).report
    result['all']={k:report[k] for k in ('before','after','perView','count')}
    return result


def trial(key,method):
    if method=='hull':
        return surface(hull(key))
    if method=='front':
        return template(key,[0])
    if method=='pair':
        return template(key,[0,2])
    if method=='prior':
        return template(key,[],ridge=1e5)
    if method=='weak':
        return template(key,ridge=.028)
    if method=='stable':
        return template(key)
    if method=='firm':
        return template(key,ridge=2.8)
    data=np.load(WORK/f'{key}-{method}.npz')
    return data['v'],data['f']


def run(methods,pose=False):
    WORK.mkdir(exist_ok=True,parents=True)
    summary={}
    for method in methods:
        table=[]
        for key in REG:
            mesh=trial(key,method)
            result=score(key,mesh)
            table.append(result)
            p,f=compact(mesh)
            np.savez_compressed(WORK/f'{key}-{method}.npz',v=p,f=f)
        avg={name:round(float(np.mean([row[name] for row in table])),4)
             for name in ('input','held','p90','missing')}
        print(method,avg,'held-out',[row['held'] for row in table])
        summary[method]=dict(mean=avg,values=dict(zip(REG,table)))
    if pose:
        result={key:fitting(key) for key in REG}
        print(result)
        (WORK/'poses.json').write_text(json.dumps(result,indent=2),'utf8')
    for method,report in summary.items():
        (WORK/('geo-'+method+'.json')).write_text(json.dumps(report,indent=2),'utf8')


if __name__=='__main__':
    parser=argparse.ArgumentParser()
    parser.add_argument('methods',nargs='*',default=['prior','front','pair','hull','weak','stable','firm'])
    parser.add_argument('--poses',action='store_true')
    args=parser.parse_args()
    run(args.methods,args.poses)
