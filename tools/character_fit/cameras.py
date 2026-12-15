"""Horizontal pose registration for drawings that are not an exact turntable."""
from math import sin,cos,radians
import numpy as np

# Mark the pupils, nasal apex, philtrum, centre of chin and visible concha in
# each drawing. Profile eye x uses the corneal pole, not the far eyebrow.
# Order of the two eyes is image-left to image-right throughout.
FEATURES={
 'detective':[
    [222,326,273,274,273,390],[646,729,663,684,691,850],
    [1149,1149,1089,1116,1137,1300],
    [None,None,None,None,None,188],[],[1268,1359,1342,1320,1314,1145]],
 'hale':[
    [216,326,271,272,270,404],[648,735,652,681,668,867],
    [1150,1150,1081,1096,1108,1296],
    [None,None,None,None,None,154],[],[1275,1379,1368,1343,1332,1142]],
 'quer':[
    [204,318,260,260,259,382],[638,725,657,676,689,856],
    [1169,1169,1113,1129,1151,1326],
    [None,None,None,None,None,155],[],[1283,1385,1362,1336,1330,1157]],
 'lucian':[
    [235,344,290,290,289,401],[640,734,644,664,666,845],
    [1145,1145,1069,1096,1114,1285],
    [None,None,None,None,None,185],[],[1253,1356,1340,1323,1316,1143]]
}


def cranial_axis(view):
    x,y,h=view['camera']
    pts=np.array(view['edges'])
    levels=y+h*np.array([.085,.155,.218,.30,.366,.414])
    mid=.5*(np.interp(levels,pts[:,0],pts[:,1])+np.interp(levels,pts[:,0],pts[:,2]))
    return (mid-x)/h


def solve(key,views):
    """Calibrate once from drawing-to-drawing correspondences, not the fit.

    The four orthographic axes cannot be independently rescaled. Fix head
    height, use the straight-on and profile coordinates to triangulate marks,
    then solve a robust yaw and a single horizontal offset in each oblique.
    Never modify the images or the mesh for the sake of a camera match.
    """
    pts=FEATURES[key]
    x0,_,h0=views[0]['camera']
    x2,_,h2=views[2]['camera']
    x=(np.array(pts[0])-x0)/h0
    b=(np.array(pts[2])-x2)/h2
    x[0],x[1]=[-.5*(x[1]-x[0]),.5*(x[1]-x[0])]
    x[2:5]=0
    # Profile-to-front push for each visible mark. The drawing can drift
    # locally; the two pupils and the much more salient tip lead the solve.
    weights=np.array([1.,1.,1.2,.85,.76,.52])
    for i,v in enumerate(views):
        v['nominal']=v['angle']
        v['axis']=v['camera'][0]
        if i not in (1,3,5):
            continue
        x_ref,y_ref,h=v['camera']
        q=np.array(pts[i],dtype=float)
        valid=np.isfinite(q)
        wt=np.r_[weights[valid],np.full(6,.65)]
        observed=np.r_[q[valid],x_ref+h*cranial_axis(v)]
        # The near ear changes side between the two forward obliques.
        vx=x.copy()
        if i==5:
            vx[-1]*=-1
        vx=np.r_[vx[valid],cranial_axis(views[0])]
        vy=np.r_[b[valid],cranial_axis(views[2])]
        # Only the ear is visible in the rear three-quarter view. Lock its
        # angle and estimate the origin, since one ear cannot determine pose.
        lo,hi={1:(24,54),3:(135,135),5:(-42,-14)}[i]
        best=None
        for angle in np.arange(lo,hi+.01,.5):
            a=radians(angle)
            offsets=observed-h*(vx*cos(a)+vy*sin(a))
            estimate=np.median(offsets)
            for _ in range(3):
                w=wt/np.sqrt(1+((offsets-estimate)/(.028*h))**2)
                estimate=np.average(offsets,weights=w)
            cost=np.average(np.sqrt(1+((offsets-estimate)/(.028*h))**2)-1,weights=wt)
            if best is None or cost<best[0]:
                best=(cost,float(angle),round(float(estimate),2))
        _,v['angle'],v['camera'][0]=best
        v['observations']=pts[i]
    return views
