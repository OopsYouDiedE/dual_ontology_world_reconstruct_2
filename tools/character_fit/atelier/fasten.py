"""Fasten the lower sleeve opening after settling. Retain the cut in the archive."""
import numpy as np
from body import norm,unit,work
from drape import Registry,Obstacle
from audit import watertest
from net import smooth

def fasten(n,x):
    # The small gauntlet is pressed closed at its button line. This is the
    # closed-state position constraint only. Neither button nor placket lip
    # is joined across the opening as a material continuation.
    b=n.body
    active=[]
    for j in list(n.joins):
        if j.kind=='cut' and '袖片同布' in j.name:
            A=n[list(n.panels)[n.owner[j.a[0]]]]
            B=n[list(n.panels)[n.owner[j.b[0]]]]
            r=len(j.a)-1
            n.join(j.name[0]+'袖衩闭合',A[r:,-1],B[r:,0],'zip')
            active.append((j.name[0],A,B,r))
    if not active:return x
    flat,guide,hold=n.flat,n.guide,n.hold
    n.end()
    n.flat,n.guide,n.hold=flat,guide,hold
    e,w=b.arm[1:]
    axis=unit(w-e)
    lat=unit(np.cross(axis,[0.,1.,0.]))
    ortho=unit(np.cross(axis,lat))
    target=x.copy()
    blur=np.zeros(len(n.flat))
    for name,A,B,r in active:
        side=[1 if name=='左' else -1,1,1]
        ids=np.hstack([A[:,:-1],B])
        # Gradually take up the extra distance at each edge. Keep the
        # gathered sleeve over the straight cuff, do not flatten the elbow.
        for k in range(r-6,len(ids)):
            row=ids[k]
            p=x[row]*side-w
            z=p@axis
            theta=np.unwrap(np.arctan2(p@ortho,p@lat))
            offset=np.linspace(0.,1.,len(row))
            angle=theta[0]+np.sign(theta[-1]-theta[0])*offset*np.pi*2.
            dist=norm(p-z[:,None]*axis)
            estimate=np.linalg.norm(n.flat[row[1:]]-n.flat[row[:-1]],axis=-1)
            circumference=np.sum(estimate)
            t=smooth((k-r+6)/7)
            radius=np.clip(dist,circumference*.127,circumference*.19)
            q=w+(z*.33+np.mean(z)*.67)[:,None]*axis
            q+=radius[:,None]*(np.cos(angle)[:,None]*lat+np.sin(angle)[:,None]*ortho)
            target[row]+=t*(q*side-target[row])
            target[A[k,-1]]=target[B[k,0]]
        for g in [A,B]:
            blur[g]=smooth((np.arange(len(g))[:,None]-(r-7))/6.)
        blur[n['cuff'+('L' if name=='左' else 'R')]]=1.
    reg=Registry(n,[Obstacle(b.skin)])
    v=reg.solve(target,final=True,rounds=6)
    y=x+(v-x)*blur[:,None]
    return y
