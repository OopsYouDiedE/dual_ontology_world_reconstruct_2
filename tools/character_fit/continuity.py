"""Restore local continuity from the earlier, non-intersecting SOMA-X study.

An identity solve can exchange the order of adjacent folds.  Transfer their
differential shape through the *same* vertex ids in the neutral reference.
Only positions change.  The skin is never split into separate limbs.
"""
import numpy as np
from soma_fit import smooth,blend


def align(v,source,mask):
    """Least-squares similarity using physical landmarks in a common pose."""
    a,b=source[mask],v[mask]
    center=a.mean(axis=0)
    to=b.mean(axis=0)
    u,s,vt=np.linalg.svd((a-center).T@(b-to))
    assert np.linalg.det(u@vt)>0
    scale=s.sum()/np.sum((a-center)**2)
    return (source-center)@(u@vt)*scale+to


def correct(b):
    raw=b.raw.copy()
    donor=b.data['reference'].astype(float)
    R=donor.copy()
    # One side supplies paired differential data. Never average a hairline
    # fold at the tear duct with its differently posed opposite side.
    reverse=(R[:,0]<0)&(b.mirror!=np.arange(len(R)))
    R[reverse]=R[b.mirror[reverse]]*[-1,1,1]
    x,y,d=R.T
    side=np.where(x<0,-1.,1.)
    mag=np.abs(x)
    def transfer(mask,alpha):
        nonlocal raw
        trial=align(raw,R,mask&(x>0))
        trial[x<0]=trial[b.mirror[x<0]]*[-1,1,1]
        raw=blend(raw,trial,alpha)
    # Keep the finger and toe webs in strict registration. The fitted
    # palm and forefoot carry the scale rather than squeezing each toe.
    transfer(b.foot>.92,smooth((154-y)/71))
    wrist=b.joint('Hand')
    # Reference fingers extend sideways while the fitted hand is vertical.
    # Fade the rigid hand match along the target wrist, not the donor X axis.
    transfer(b.hand>.83,smooth((wrist[1]+28-raw[:,1])/66)*smooth((mag-407)/43))
    for center,radius,outer in [([30,1642,114],[18,9,14],2.55),
                                 ([0,1572,132],[28,16,26],2.1)]:
        r=np.linalg.norm((np.column_stack((mag,y,d))-center)/radius,axis=1)
        transfer(r<1.23,smooth((outer-r)/(outer-1.25)))
    return raw


def diffuse(v,faces,weight,count):
    a=faces.ravel()
    b=np.roll(faces,1,axis=1).ravel()
    indices=weight>0
    divisor=np.bincount(a)
    for _ in range(count):
        center=np.stack([np.bincount(a,weights=column[b]) for column in v.T],axis=-1)
        v[indices]+=(center[indices]/divisor[indices,None]-v[indices])*weight[indices,None]
    return v


def axilla(b):
    """Reopen the compressed axilla below the arm during adduction."""
    ref=b.data['reference']
    x,h,d=ref.T
    t=np.sqrt(((np.abs(x)-178)/57)**2+((h-1330)/63)**2+((d+17)/95)**2)
    weight=smooth((1.39-t)/.97)
    it={'hale':19,'porter':42,'elder':19}.get(b.c.key,10)
    b.verts=diffuse(b.verts,b.f,weight*.56,it)
    # Keep the plantar web on the neutral mesh from folding back against
    # the little toe. Only the first two rings around this edge are affected.
    q=np.arange(len(h))
    web=np.isin(q,[1958,8472])
    web|=web[b.mirror]
    foot=np.zeros(len(q))
    foot[np.unique(b.f[web[b.f].any(1)])]=.17
    foot[web]=.37
    b.verts=diffuse(b.verts,b.f,foot,3)
    # Paired web corrective, in mm. Derived by minimizing the squared
    # negative normal dot product and a displacement penalty on these rings.
    for i,dx,dy,dd in [(1958,-.29,.05,.31),(8471,-.28,.05,-.20),
                       (8472,-.29,.05,.39),(8567,.49,-.08,-.31),
                       (15470,-.20,.03,-.145),(15520,.43,-.07,-.265)]:
        b.verts[i]+=np.array([dx,dy,dd])/b.mm
        b.verts[b.mirror[i]]+=np.array([-dx,dy,dd])/b.mm
    return b
