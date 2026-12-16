"""Hale's overalls. Only the rear ends of the crossing straps are sewn."""
import numpy as np
from scipy.interpolate import CubicSpline
from body import unit,norm,stack
from net import lerp,grid,length,true_seams
from lower import pants,legs

def ribbon(route,normal,width,columns,spacing,flare=0.):
    route=np.asarray(route,float)
    s=np.r_[0,norm(np.diff(route,axis=0)).cumsum()]
    curve=CubicSpline(s,route,bc_type='natural')
    t=np.linspace(0,s[-1],600)
    arc=np.r_[0,norm(np.diff(curve(t),axis=0)).cumsum()]
    rows=round(arc[-1]/spacing)
    param=np.interp(np.linspace(0,arc[-1],rows+1),arc,t)
    axis=unit(curve(param,1))
    norm0=unit(CubicSpline(s,normal,bc_type='natural')(param))
    cross=unit(np.cross(axis,norm0))
    u,v=grid(columns,rows)
    x=(u-.5)*(width+flare*v)
    q=curve(param)[:,None,:]+cross[:,None,:]*x[:,:,None]
    return stack(x,v*arc[-1]),q

def overalls(b):
    assert b.key=='hale'
    n=pants(b)
    n.key='overalls'
    n.title='交叉背带工装裤'
    n._pieces=[(n.flat[p.g.ravel()],n.guide[p.g.ravel()]) for p in n.panels.values()]
    count=17
    A=n['frontBandR'][0,count::-1]
    B=n['frontBandL'][0,:count+1]
    foot=np.vstack((n.guide[A],n.guide[B[1:]]))
    width=length(n.flat[A])+length(n.flat[B])
    top=1419.
    h=top-b.waist
    u,v=grid(count*2,n.steps(h))
    # High bib, slightly inset at the chest. Its central utility pocket is
    # top-open and independently cut, with a lower seam and two side seams.
    p=stack((u-.5)*lerp(258.,width,v),v*(h+12))
    x=stack((u-.5)*244.,-145.+28*((u-.5)*2)**2,top)
    z=top-v*h
    x=lerp(x,foot,v[:,:,None])
    x[:,:,1]-=np.sin(v*np.pi)*(19+7*(1-v))
    x[:,:,2]=z
    g=n.add('bib','围兜',p,x,-1)
    n.join('围兜右腰',A,g[-1,:count+1])
    n.join('围兜左腰',B,g[-1,count:])
    n.pin(g[0,[3,-4]])
    n.mark('围兜压边',g[1])
    n.mark('围兜压边',g[:,1])
    n.mark('围兜压边',g[:,-2])
    y0,y1=4,15
    x0,x1=9,25
    hids=g[y0:y1+1,x0:x1+1]
    u,v=grid(x1-x0,y1-y0)
    q=x[y0:y1+1,x0:x1+1].copy()
    q[:,:,1]-=11*np.sin(np.pi*u)*(1-v**2)
    patch=n.add('bibPocket','胸贴袋',p[y0:y1+1,x0:x1+1],q,-1,cloth='denim')
    n.join('胸袋右缝',patch[:,0],hids[:,0],'bind')
    n.join('胸袋左缝',patch[:,-1],hids[:,-1],'bind')
    n.join('胸袋下缝',patch[-1],hids[-1],'bind')
    n.mark('袋口',patch[1])
    for sign,side,txt in legs:
        anchor=n['rearBand'+side][0,8:14]
        W=length(n.flat[anchor])
        base=n.guide[anchor].mean(0)
        end=x[0,3 if sign==1 else -4]+[0,-8,10]
        route=[base,[62*sign,123.,1185],[-8*sign,148+7*sign,1309],
               [-79*sign,151,1435],[-111*sign,105,1510],
               [-112*sign,24,1560],[-110*sign,-39,1540],
               [-109*sign,-97,1470],end]
        normals=[[0,1,0]]*4+[[0,.7,.7],[0,0,1],[0,-.7,.7],[0,-1,0],[0,-1,0]]
        P,X=ribbon(route,normals,W,5,13)
        if np.dot(X[0,-1]-X[0,0],n.guide[anchor[-1]]-n.guide[anchor[0]])<0:
            anchor=anchor[::-1]
        X[0]=n.guide[anchor]
        strap=n.add('strap'+side,txt+'后背带',P,X,1)
        n.join(txt+'背带根',strap[0],anchor)
        n.pin(strap[-1,[0,-1]])
        n.mark('前调节扣',strap[-2],'buckle')
    return true_seams(n.end())
