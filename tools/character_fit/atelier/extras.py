"""Small material pieces with their own flat coordinates, separate from the findings."""
from scipy.interpolate import PchipInterpolator as Spline
from scipy.spatial import ConvexHull
from scipy.ndimage import gaussian_filter1d
import numpy as np
from body import stack,unit,norm,profile,section
from net import Net,grid,lerp,length,smooth,true_seams
from lower import legs,arc
from layers import Cloth,Obstacle

def acces(b,key,title,fabric,cloth,dx):
    n=Net(b,key,title,fabric,cloth,dx)
    n.detail.update(locked=True,midpoint_barriers=True)
    return n

def surface(n,x,starts=(),skip=()):
    labels=np.array(list(n.panels))[n.owner[n.tri[:,0]]]
    good=np.array([(not starts or k.startswith(starts)) and not k.startswith(skip) for k in labels])
    return x[n.tri[good]]

def rim(pts,angle,extra=0.,center=(0.,0.)):
    """A tape measured over a convex form, including the cloth already worn."""
    v=pts-center
    eq=ConvexHull(np.vstack([v,[[3.,3.],[-3.,3.],[0.,-3.]]])).equations
    ray=stack(np.sin(angle),-np.cos(angle))
    r=(-(eq[:,2:]-extra)/np.maximum(eq[:,:2]@ray.T,1.e-10)).min(0)
    return center+ray*r[:,None]

def equal_arc(profile,u):
    s=np.r_[0,norm(np.diff(profile,axis=0)).cumsum()]
    return stack(*[np.interp(s[-1]*u,s,a) for a in profile.T])

def samples(y,z):
    y=y[(y[:,:,2].min(1)<z)&(y[:,:,2].max(1)>=z)]
    d=y[:,:,2]-z
    r,j=np.where((d<0)!=(np.roll(d,-1,1)<0))
    t=(j+1)%3
    return y[r,j,:2]+(y[r,t,:2]-y[r,j,:2])*(d[r,j]/(d[r,j]-d[r,t]))[:,None]

def torso(composite):
    return np.concatenate([surface(n,x,skip=('sleeve','under','cuff','roll','leaf','stand','binding','lapel'))
                           for n,x in composite])

def belt(b,inner):
    i=b.i
    top=b.waist+[-3,-2,13][i]
    band=[29.,34.,24.][i]
    n=acces(b,'belt','皮腰带','leather',['jet','leather','sepia'][i],8.)
    blocks=torso(inner)
    data=np.concatenate([samples(blocks,z+.127) for z in np.linspace(top-band,top,6)])
    g=[]
    for sign,side,txt in legs:
        theta=np.linspace(0,sign*np.pi,301)
        support=rim(data,theta,5.6)
        c=n.steps(length(support))
        if g:c=g[0].shape[1]-1
        u,v=grid(c,n.steps(band))
        xy=equal_arc(support,u[0])
        r=unit(xy)
        pos=xy[None,:,:]+r[None,:,:]*((v-.5)*3.1)[:,:,None]
        x=stack(pos[:,:,0],pos[:,:,1],top-band*v)
        p=stack(u*length(x[0]),v*band)
        bandpart=n.add('waistband'+side,txt+'腰带',p,x,-sign,flip=sign<0)
        g.append(bandpart)
        n.mark('皮边压线',bandpart[1],'topstitch')
        n.pin(bandpart[0,[0,c//2,c]],bandpart[-1,[0,c//2,c]])
    n.join('后中心',g[0][:,-1],g[1][:,-1])
    n.join('扣合点',g[0][:,0],g[1][:,0],'zip')
    return true_seams(n.end())

def front_y(tris,x,z,close=7.):
    p=samples(tris,z+.1223)
    if not len(p):return -100.
    w=np.abs(p[:,0]-x)
    r=p[w<max(close,w.min()+4),1]
    return r.min()

def tie(b,under):
    n=acces(b,'tie','斜裁长领带','silk','wine',8.)
    base=surface(*under[0],skip=('sleeve','cuff','under'))
    top=b.neck-51.
    zEnd=b.waist+18.
    c=6
    u,v=grid(c,6)
    w=47-23*v
    z=top-v*39
    root=min(-83.,front_y(base,0,top,25)-18)
    fin=min(-104.,front_y(base,0,top-39,22)-10,root-5)
    f=stack((u-.5)*w,v*41.)
    x=stack((u-.5)*w,lerp(root,fin,v)-6*np.sin(np.pi*u)-9*np.sin(np.pi*v),z)
    knot=n.add('knot','结面',f,x,-1)
    n.pin(knot[0,::2],knot[-1,[0,-1]])
    u,v=grid(c,n.steps(top-39-zEnd))
    w=24+22*smooth((v-.03)/.80)
    z=lerp(top-39,zEnd,v)+v**9*abs(u-.5)*39.
    y=np.array([min(-104.,front_y(base,0,s,26.)-8.8) for s in z[:,c//2]])
    y=gaussian_filter1d(y,1.5)
    y=lerp(fin,y,smooth(v[:,0]/.21))
    t=np.r_[0,norm(np.diff(stack(y,z[:,c//2]),axis=0)).cumsum()][:,None]
    lengthwise=t-(z-z[:,c//2:c//2+1])
    p=stack((u-.5)*w,lengthwise)
    x=stack((u-.5)*w+v**3*2.4,y[:,None]-np.sin(np.pi*u)*(3+3*(1-v)),z)
    blade=n.add('blade','领带大端',p,x,-1)
    n.join('结下压口',knot[-1],blade[0])
    n.mark('斜纹折边',blade[:,1],'fold')
    n.pin(blade[len(blade)*2//3,3])
    return true_seams(n.end())

def towel(b,under):
    n=acces(b,'towel','腰侧工作巾','linen','ivory',10.)
    y=torso(under)
    begin=b.waist-22
    c=14
    g=[]
    for k in range(2):
        u,v=grid(c,19 if not k else 15)
        t=u[0]
        a=2*np.pi*t
        amp=10.5-3.5*v
        lengthwise=178. if not k else 141.
        z=(begin if not k else begin-178.)-v*(lengthwise+(0 if not k else 40*np.sin(np.pi*u)-29*u))
        center=-108.-13*v if not k else -121.-10*v
        x=center+(u-.5)*(90+21*v if not k else 111+11*v)
        p=np.empty_like(x)
        for j in range(len(x)):
            p[j]=[front_y(y,h,Z,9.) for h,Z in zip(x[j],z[j])]
        # The wipe is pleated under the belt and opens below its transverse fold.
        p=gaussian_filter1d(p,1.8,axis=0)-(15. if not k else 21.)
        d=p-amp*np.cos(2*a+.31)
        q=stack(x,d,z)
        if k:q[0]=end
        end=q[-1]
        W=length(q[0]) if not k else width
        width=length(end)
        f=stack((u-.5)*lerp(W,width,v), (z[0]-z)*1.02)
        part=n.add('wipe'+str(k),'巾身',f,q,-1,parent='wipe')
        if not k:
            n.pin(part[0,::3],part[0,-1])
            n.mark('压口',part[1])
        else:n.join('横向折痕',g[0][-1],part[0],'cut')
        g.append(part)
    # One paper pattern, continuous UV across the transverse crease.
    n.end()
    n.flat[g[1]]+=n.flat[g[0][-1,0]]-n.flat[g[1][0,0]]
    return n

def spats(b,under):
    """Outside and inside seams between the front and heel halves."""
    n=acces(b,'spats','侧扣鞋罩','leather','ivory',8.)
    legshell=surface(*under[1])
    boot=b.shoes[0][b.shoes[1]]
    high=[58.,64.,78.,100.,125.,137.,154.,162.,173.,184.,193.]
    for sign,side,txt in legs:
        axis=np.array([114.,-7.])
        count=24
        for j,part in enumerate(('front','heel')):
            u,v=grid(count,17)
            theta=np.linspace(-np.pi*.5+j*np.pi,np.pi*.5+j*np.pi,193)
            ring=[]
            for z in high:
                data=[]
                for y in [boot,legshell,b.all]:
                    p=samples(y,z+.124)*[sign,1.]
                    data.extend(p[p[:,0]>0])
                if 121.<z<177.:
                    # The tongue of the shoe and the trouser hem are open.
                    # Span this short gap without collapsing to the calf.
                    for y,h in [(boot,119.),(legshell,174.)]:
                        p=samples(y,h)*[sign,1.]
                        data.extend(p[p[:,0]>0])
                p=rim(np.array(data),theta,5.6,axis)
                ring.append(equal_arc(p,u[0]))
            ring=gaussian_filter1d(ring,.80,axis=0)
            # Keep the welt separated at the instep and scallop behind.
            dz=(57.-13*np.sin(np.pi*u)**2 if j else 57.+15*np.sin(np.pi*u)**2)
            z=lerp(189.+2*np.cos(2*np.pi*u),dz,v)
            target=np.stack([Spline(high,r[:,k])(z[:,k]) for k in range(count+1)
                             for r in (ring,)],axis=1)
            pos=stack(sign*target[:,:,0],target[:,:,1],z)
            w=np.array([length(row) for row in pos])
            y=np.vstack([np.zeros((1,count+1)),norm(np.diff(pos,axis=0)).cumsum(0)])
            y=gaussian_filter1d(y,1.8,axis=1)
            p=stack((u-.5)*w[:,None],y)
            g=n.add('spat'+part+side,txt+('后罩片' if j else '前罩片'),p,pos,-sign,flip=sign<0)
            n.pin(g[0,[2,12,-3]],g[-1,12])
            n.mark('压边',g[-2])
            if j:
                n.join(txt+'鞋罩内缝',front[:,0],g[:,-1])
                n.join(txt+'外侧排扣',front[:,-1],g[:,0],'zip')
                n.mark('鞋罩扣位',front[2:-1:3,-2],'buttons')
            else:front=g
    return true_seams(n.end())

def doublebreast(b,under):
    """A floating overstep from one princess line to the opposite row of buttons."""
    n=acces(b,'overlap','双排扣叠门','broadcloth','ochre',10.)
    coat,x=under[-1]
    front=surface(coat,x,starts=('front','lapel'))
    zhi=b.waist+180.
    hem=x[np.r_[coat['frontL'][-1],coat['frontR'][-1]],2]
    zlo=max(b.waist+9.,np.percentile(hem,92)+3.)
    u,v=grid(13,18)
    side=59.+18*(1-v)
    z=lerp(zhi+32*(1-u)**3-6*u,zlo,v)
    X=(2*u-1)*side
    X+=16*(1-v)*(u-.45)
    H=np.empty_like(z)
    for i in range(len(z)):
        for j in range(z.shape[1]):
            H[i,j]=min(-105.,front_y(front,X[i,j],z[i,j],8))-6.8
    H=gaussian_filter1d(H,.91,axis=0)
    H=gaussian_filter1d(H,.65,axis=1)
    H=np.minimum.accumulate(H,axis=0)
    pos=stack(X,H,z)
    width=np.c_[np.zeros(len(z)),norm(np.diff(pos,axis=1)).cumsum(1)]
    run=np.vstack([np.zeros((1,H.shape[1])),norm(np.diff(pos,axis=0)).cumsum(0)])
    p=stack(width-width[:,6:7],zhi-z[0]+gaussian_filter1d(run,1.,axis=1))
    g=n.add('overstep','左前叠门',p,pos,-1)
    n.plane(g,[0,-1,0],-H-1.1)
    n.mark('前缘压线',g[:,1])
    n.mark('内排扣',g[3:-1:6,2],'buttons')
    n.mark('外排扣',g[3:-1:6,-3],'buttons')
    n.pin(g[::3,-1],g[2:-1:6,2],g[0,[0,6]],g[-1,[0,6]])
    return n.end()
