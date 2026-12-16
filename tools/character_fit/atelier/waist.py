"""Press four short, released waist tucks over a continuous front and back."""
import numpy as np
from body import stack,norm,unit,profile,section
from upper import inside
from lower import arc,clock,legs
from net import smooth,true_seams,length

def pleated(b):
    assert b.key=='quer'
    n=inside(b)
    n.title='立领衫 · 四道活褶'
    n.detail.update(hinges=[],folds=[],across={})
    for sign,side,txt in legs:
        for back in [True,False]:
            g=n['back'][:,n['back'].shape[1]//2::sign] if back else n['front'+side]
            rows=g[-16:]
            # In the lower draft the sleeve and chest stay unchanged.
            # Each row wraps the same material around the tuck's return.
            k=6
            pinch=rows[6:11]
            n.mark(txt+('后' if back else '前')+'褶脊',pinch[:,k],'mountain')
            n.mark('褶底',pinch[:,k+1],'valley')
            for row,r in enumerate(rows):
                amount=smooth((row+.35)/6.2)*smooth((16.5-row)/6.0)
                if amount<1.e-5:continue
                if row>11:
                    n.flat[r,0]*=1-.045*smooth((row-11)/4)
                # The previous guide settled about 17 mm higher at the waist.
                z=n.guide[r,2]
                y=z.mean()+15
                hull=max(b.slice(y+.137),key=lambda q:np.ptp(q[:,0]))[:,:2]
                a,d,c,e,t=profile(hull)
                center=.5*(d+e)
                rx=(c-a)*.5+8.2
                ry=(e-d)*.5+10.2
                # Add intake at the waist before turning the inner pleat.
                s=np.linspace(0.,1.,len(r))
                X=n.flat[r,0]
                nominal=abs(X[-1]-X[0])
                target=arc(0.,np.pi/2,rx,ry)+5.6
                n.flat[r,0]=X+s*np.sign(X[-1]-X[0])*amount*(target-nominal)
                walk=np.linspace(0,target,len(r))
                walk[k]-=1.3
                walk[k+1:]-=5.6
                t=clock(walk/(target-5.6)*.25,ry/rx)
                h=np.zeros(len(r))
                h[k-2:k+2]=[1.,1.6,5.7,-1.1]
                front=1 if back else -1
                p=stack(sign*(rx+h)*np.sin(t),center+front*(ry+h)*np.cos(t),z+15)
                n.guide[r]+=(p-n.guide[r])*amount
                if row<6 or row>10:continue
                u=unit(stack(sign*rx*np.cos(t[k]),-front*ry*np.sin(t[k]),0))
                v=unit(stack(sign*np.sin(t[k])/rx,front*np.cos(t[k])/ry,0))
                n.detail['hinges'].extend(r[k:k+2])
                # Released tuck with two separate crest and valley lines.
                # A shallow return is enough without stacking the whole facing.
                A,B,C,D=r[k-1:k+3]
                n.detail['folds'].extend([(B,C,v,6.7),(A,C,v,1.1),(B,D,v,4.2),
                                           (B,A,u,8.),(C,B,u,5.5),(D,C,u,8.)])
                if row==8:
                    n.pin(B)
                    n.hold[B]=48.
    return true_seams(n)


def tuck(n,x):
    """Close the inside of the waist stay around a settled blouse."""
    from drape import Registry,Obstacle
    b=n.body
    body=np.concatenate([n[key].ravel() for key in ('frontL','frontR','back')])
    z=x[body,2]
    cy=np.interp(z,[995.,1040.,1083.,1112.,1157.,1190.],[-5.,-9.,-13.,-14.,-15.,-17.])
    rx=np.interp(z,[995.,1040.,1083.,1112.,1157.,1190.],[147.,120.,94.,91.,105.,140.])
    ry=np.interp(z,[995.,1040.,1083.,1112.,1157.,1190.],[122.,106.,97.,99.,107.,123.])
    a=x[body,:2]-stack(0.,cy)
    d=np.sqrt((a[:,0]/rx)**2+(a[:,1]/ry)**2)
    q=a/np.maximum(1.e-5,d[:,None])
    inward=unit(-q/stack(rx,ry)**2)
    saved=n.planes.copy()
    for i in np.flatnonzero((d>.88)&(z<1195)):
        n.plane(np.array([body[i]]),[*inward[i],0.],inward[i]@(q[i]+[0,cy[i]])-.6)
    v=Registry(n,[Obstacle(b.skin)]).solve(x,final=True,rounds=6)
    n.planes=saved
    y=x.copy()
    y[body]+=smooth((1200-z[:,None])/42)*(v[body]-x[body])
    return y

def skirt_on(b):
    from lower import skirt
    n=skirt(b)
    n.title='六片裙 · 合腰版'
    for p in n.panels.values():
        g=p.g
        x=n.guide[g]
        z=x[:,:,2]
        t=smooth((z-995.)/88.)
        # A tailored top stays below the closure and follows the blouse.
        n.guide[g,0]*=1.+t*.015
        n.guide[g,1]-=t*1.
        n.guide[g,2]+=t*9.
        n.flat[g,0]*=1.+t*.014
        n.flat[g,1]-=t*9.
    return true_seams(n)
