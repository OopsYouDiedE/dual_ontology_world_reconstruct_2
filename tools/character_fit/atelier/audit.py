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
