"""Local nonpenetration constraints for a draped panel net.

For a pair of crossing triangles, derive a supporting direction from the last
separated placement. Apply the resulting inequalities symmetrically to both
faces. No vertices are culled and there are no stitches across a fold.
"""
import numpy as np
from body import norm,unit
from audit import internal,crossing

def axes(a,b):
    u=np.roll(a,-1,axis=1)-a
    v=np.roll(b,-1,axis=1)-b
    n=np.cross(u[:,0],u[:,1])
    m=np.cross(v[:,0],v[:,1])
    e=np.cross(u[:,:,None],v[:,None,:]).reshape(len(a),9,3)
    dirs=unit(np.concatenate([n[:,None],m[:,None],e,np.cross(n[:,None],u),np.cross(m[:,None],v)],axis=1))
    A=np.einsum('ijk,ilk->ijl',dirs,a)
    B=np.einsum('ijk,ilk->ijl',dirs,b)
    lower=A.min(2)-B.max(2)
    upper=B.min(2)-A.max(2)
    score=np.maximum(lower,upper)
    best=np.argmax(score,axis=1)
    ids=np.arange(len(a))
    return score[ids,best],dirs[ids,best]*np.where(lower[ids,best]>=upper[ids,best],1.,-1.)[:,None]

def support(a0,b0,a1,b1,clearance):
    start,initial=axes(a0,b0)
    left=np.zeros(len(a0));right=np.ones(len(a0))
    for _ in range(9):
        t=(left+right)*.5
        f=t[:,None,None]
        d,n=axes(a0+f*(a1-a0),b0+f*(b1-b0))
        good=d>=np.minimum(start*.52,clearance)
        left=np.where(good,t,left)
        right=np.where(good,right,t)
    f=left[:,None,None]*.89
    sep,n=axes(a0+f*(a1-a0),b0+f*(b1-b0))
    return n,np.clip(start*.64,.35,clearance)

def obstruct(net,ref,x,clearance=2.35):
    _,ids=np.unique(net.group,return_index=True)
    tris=net.group[net.tri]
    h=internal((x[ids],tris))
    if not len(h):return [],0
    ok=~(tris[h[:,0],:,None]==tris[h[:,1],None,:]).any((1,2))
    sets=net.tri[h[ok]]
    if not len(sets):return [],len(h)
    a,b=sets.transpose(1,0,2)
    n,gap=support(ref[a],ref[b],x[a],x[b],clearance)
    return [(left,right,normal,eps) for A,B,normal,eps in zip(a,b,n,gap)
            for left in A for right in B],len(h)

def close(reg,ref=None,extra=1.1,limit=9,verbose=False):
    net=reg.net
    ref=(net.mean@net.guide)[net.group] if ref is None else ref
    x=reg.solve(net.guide,extra=extra)
    best=None
    for i in range(limit):
        constraints,hits=obstruct(net,ref,x)
        if verbose:print('margin',i,hits,flush=True)
        if best is None or hits<best[0]:best=(hits,x.copy())
        if not constraints:break
        reg.contacts.extend(constraints)
        x=reg.solve(net.guide,extra=extra,rounds=3,guess=x)
    return best[1]
