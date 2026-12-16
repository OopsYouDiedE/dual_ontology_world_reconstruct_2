"""Independent preflight on the contact grid immediately before IPC."""
import numpy as np
from audit import crossing,internal
from net import quads
from body import norm
from collections import Counter

def inspect(bs):
    p=bs.S@bs.start
    offset=0
    blocks=[];labels=[]
    for (rest,_),name in zip(bs.models,bs.net.panels):
        a,b=2*np.array(rest.shape[:2])-1
        g=np.arange(a*b).reshape(a,b)+offset
        offset+=a*b
        tris=quads(g)[:,[0,1,2,0,2,3]].reshape(-1,3)
        blocks.append(tris)
        labels.extend([name]*len(tris))
    faces=np.vstack(blocks)
    labels=np.array(labels)
    i=internal((p,faces)).astype(int)
    print('Self incl adjacent seams',Counter((str(a),str(b)) for a,b in labels[i]).most_common(10),flush=True)
    for o in bs.obs:
        hits=crossing((p,faces),(o.v,o.f)).astype(int)
        sd,_,_=o.nearest(p)
        print(o.label,'hits',len(hits),Counter(map(str,labels[hits[:,0]])).most_common(8),'d',np.round(np.percentile(sd,[0,1,5]),2),flush=True)
    return p,faces
