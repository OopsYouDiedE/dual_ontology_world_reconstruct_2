"""Exact intersection predicates on delivered triangle meshes. No edge-band discard."""
from collections import Counter
import numpy as np
from body import merge,norm
from drape import metrics
from igl.copyleft.cgal import intersect_other,remesh_self_intersections

def crossing(mesh,other):
    return intersect_other(*mesh,*other,detect_only=True,cutoff=10000000)[0]

def internal(mesh):
    return remesh_self_intersections(*mesh,detect_only=True,cutoff=10000000)[2]

def watertest(net,x,obstacles,verbose=True):
    # Collapse only paths that are actually closed, retain all other coincidence.
    _,ids=np.unique(net.group,return_index=True)
    assert np.max(norm(x-x[ids][net.group]))<1e-6
    mesh=x[ids],net.group[net.tri]
    labels=np.concatenate([np.full(2*(p.g.shape[0]-1)*(p.g.shape[1]-1),p.key)
                           for p in net.panels.values()])
    stats=metrics(net,x)
    def name(v):
        return dict(Counter(labels[v]))
    for obs in obstacles:
        hits=crossing(mesh,(obs.v,obs.f))
        stats[obs.label]=len(hits)
        if verbose and len(hits):print(net.key,obs.label,len(hits),name(hits[:,0]))
    hits=internal(mesh)
    stats['self']=len(hits)
    if verbose and len(hits):
        print(net.key,'self',len(hits),Counter(tuple(sorted(pair)) for pair in labels[hits]).most_common(12))
    return stats

def safe_finish(reg,raw,registered,passes=6):
    """Local trust region on displacement only where the transfer crosses.
    Tape or gravity support of all other vertices stays as it was.
    """
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import dijkstra
    net=reg.net
    _,ids=np.unique(net.group,return_index=True)
    tris=net.group[net.tri]
    a,b=net.group[net.lines].T
    adj=coo_matrix((np.ones(len(a)),(a,b)),shape=(net.count,net.count)).tocsr()
    adj=adj+adj.T
    adj.data[:]=1
    weight=np.ones(len(raw))
    best=None
    for it in range(passes):
        guided=registered+(raw-registered)*weight[:,None]
        x=reg.solve(guided,final=True)
        mesh=x[ids],tris
        hits=internal(mesh).ravel().tolist()
        for ob in reg.obstacles:
            hits.extend(crossing(mesh,(ob.v,ob.f))[:,0].tolist())
        if best is None or len(hits)<best[0]:best=len(hits),x,weight.copy()
        if not hits:break
        if it==0 and len(hits)<850:
            from separate import obstruct
            constraints,_=obstruct(net,registered,x,.95)
            if constraints:
                reg.contacts.extend(constraints)
                continue
        bad=np.unique(tris[hits])
        dist=dijkstra(adj,indices=bad,min_only=True,limit=8)
        weight*=1-.38*np.maximum(0,1-dist[net.group]/8)**1.4
    return best[1],best[2]
