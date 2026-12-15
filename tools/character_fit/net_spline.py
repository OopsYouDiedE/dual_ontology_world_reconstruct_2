"""Interior biquadratic B-spline patches with one midpoint per knot cell.
Uses a metric membrane term and rest-coordinate Hessian regularizer.
Control cage edges separately stabilize reduced integration and boundaries.
"""
import numpy as np
from scipy.sparse import coo_matrix

def patch_matrices(grids,q,index):
    stencils=[]
    for g in grids:
        s=np.lib.stride_tricks.sliding_window_view(g,(3,3)).reshape(-1,9)
        stencils.extend(s)
    stencils=np.asarray(stencils)
    w,d,h=[np.array(a) for a in ([.125,.75,.125],[-.5,0,.5],[1,-2,1])]
    first=np.stack([np.outer(w,d),np.outer(d,w)]).reshape(2,9)
    second=np.stack([np.outer(w,h),np.outer(h,w),np.outer(d,d)]).reshape(3,9)
    J=first@q[stencils]
    inv=np.linalg.inv(J)
    grad=inv@first
    # Subtract the nonuniform planar parameterization, preserving rigid motions.
    curv=second-(second@q[stencils])@grad
    A=np.abs(np.linalg.det(J))
    curv*=np.array([1,1,1.414])[None,:,None]/A[:,None,None]
    def matrix(coeff):
        rows,cols=coeff.shape[:2]
        return coo_matrix((coeff.ravel(),(np.repeat(np.arange(rows*cols),9),
            np.repeat(index[stencils],cols,axis=0).ravel())),shape=(rows*cols,index.max()+1)).tocsr()
    return matrix(grad),matrix(curv),A

def membrane(ops,x,stiff=3.,bend=2.):
    G,H,A=ops
    F=(G@x).reshape(-1,2,3)
    strain=F@F.transpose(0,2,1)-np.eye(2)
    stress=strain*(stiff*A[:,None,None]) * np.array([[1.,.62],[.62,1.15]])
    B=H@x
    M=B*(bend*np.repeat(A,3))[:,None]
    return (.125*np.sum(stress*strain)+.5*np.sum(B*M),
            G.T@(.5*stress@F).reshape(-1,3)+H.T@M)
