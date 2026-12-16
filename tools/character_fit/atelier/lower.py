"""Six-gore skirt, leggings and independent split trouser drafts."""
import numpy as np
from scipy.interpolate import PchipInterpolator as Curve
from body import stack, norm, unit, profile
from net import Net,grid,lerp,smooth,length

def ellipse(u,rx,ry,cy=0,cx=0):
    return stack(cx+rx*np.sin(u),cy-ry*np.cos(u))

def arc(a,b,rx,ry):
    return norm(np.diff(ellipse(np.linspace(a,b,81),rx,ry),axis=0)).sum(0)

def clock(t,ratio=.813):
    # Equal arc material coordinate on a nominal ellipse, one turn per band.
    a=np.linspace(-np.pi*2.1,np.pi*4.1,2001)
    s=np.r_[0,norm(np.diff(ellipse(a,1,ratio),axis=0)).cumsum()]
    s-=np.interp(0,a,s)
    return np.interp(t*np.interp(2*np.pi,a,s),s,a)

def skirt(b):
    n=Net(b,'skirt','六片钟形裙','twill','umber',12.)
    w=b.sections['waist']
    s=b.sections['seat']
    band,hem=30.,374.
    top=b.waist-band
    m=n.steps(top-hem)
    opening=n.steps(184)
    # Tape plus the tucked blouse, waist stay and hip ease.
    x0=w['width']/2+15
    y0=w['depth']/2+14
    x1=s['width']/2+23
    y1=s['depth']/2+39
    levels=[hem,625,b.seat-70,b.seat,b.waist-74,top,b.waist]
    dims=Curve(levels,[[308,217,9],[238,177,12],[194,154,13],
                       [x1,y1,14],[135,125,-2],[x0+10,y0+9,-9],[x0,y0,-12]])
    c=15
    def wrap(t,z):
        rx,ry,cy=dims(z).transpose(2,0,1)
        theta=np.stack([clock(ti,dy/dx) for ti,dx,dy in zip(t,rx[:,0],ry[:,0])])
        # Flutes die out before the waistband. The cut supplies the extra sweep.
        f=10*smooth((top-z)/520)*(np.cos(12*theta+.3)+.42*np.sin(6*theta-.5))
        return stack((rx+f)*np.sin(theta),cy-(ry+f)*np.cos(theta),z)
    u,v=grid(c,m)
    z=lerp(top,hem,v)
    # Waist circumference is distributed by equal subdivisions of the stay.
    # Use a shaped hip, then open each gore on a straight grain.
    rx,ry,cy=dims(z[:,0]).T
    width=arc(np.zeros(m+1),np.full(m+1,2*np.pi),rx,ry)
    width=width[:,None]/6+11*v
    reach=np.r_[0,np.sqrt(np.diff(z[:,0])**2+np.diff((rx+ry)*.5)**2).cumsum()][:,None]
    cuts=[]
    for i,txt in enumerate(['右前侧','前中','左前侧','左后侧','后中','右后侧']):
        p=stack((u-.5)*width,reach+4*(u-.5)**2*(1-v*4))
        x=wrap((i+u-1.5)/6,z)
        cuts.append(n.add('gore'+str(i),txt,p,x))
        n.mark('经向',cuts[-1][4:-3,c//2],'grain')
    for i,g in enumerate(cuts):
        h=cuts[(i-1)%6]
        r=opening if i==3 else 0
        if r: n.join('左侧隐形拉链',h[:r+1,-1],g[:r+1,0],'zip')
        n.join('纵缝 '+str(i+1),h[r:,-1],g[r:,0])
    bands=[]
    for j in range(2):
        u,v=grid(3*c,3)
        z=b.waist-band*v
        x=wrap((j+u)/2-.25,z)
        wt=length(x[0]);wb=length(x[-1])
        # Conical waistband unrolled into an annular sector.
        tilt=(wb-wt)/np.hypot(band,(wb-wt)/np.pi)
        r=lerp(wt,wb,v)/tilt
        p=stack(r*np.sin(tilt*(u-.5)),r*np.cos(tilt*(u-.5)))
        g=n.add('band'+str(j),['前腰头','后腰头'][j],p,x,cloth='umberDark')
        bands.append(g)
        for i in range(3):
            n.join('腰节 '+str(i+3*j+1),g[-1,i*c:(i+1)*c+1],cuts[i+j*3][0])
        n.pin(g[0,[0,22,45]])
    n.join('腰头接缝',bands[1][:,-1],bands[0][:,0])
    n.join('腰头钩扣',bands[0][:,-1],bands[1][:,0],'zip')
    return n.end()

def stockings(b):
    n=Net(b,'stockings','后缝长袜','jersey','stocking',10)
    top,hem=b.knee-5, b.ankle-9
    z=np.linspace(hem,top,24)
    # Cross sections on the actual calf. Smooth tapers, no skin offset mesh.
    sections=np.array([profile(max(b.slice(y+.13),key=lambda p:p[:,0].mean())[:,:2]) for y in z])
    a,d,c,e,t=sections.T
    vals=Curve(z,stack((a+c)/2,(d+e)/2,(c-a)*.51+4,(e-d)*.51+4,t+17))
    for sign,side,txt in ((1,'L','左'),(-1,'R','右')):
        h=n.steps(top-hem);w=n.steps(t.mean()+17)
        u,v=grid(w,h)
        y=top-(top-hem)*v
        cx,cy,rx,ry,size=vals(y).transpose(2,0,1)
        # Back seam. A short knitted welt is indicated on the same cut.
        p=stack((u-.5)*size,(top-y)*1.012)
        a0=2*np.pi*(u-.5)
        x=stack(sign*(cx+rx*np.sin(a0)),cy-ry*np.cos(a0),y)
        g=n.add('sock'+side,txt+'袜筒',p,x,-sign,flip=sign<0)
        n.join(txt+'袜后缝',g[:,0],g[:,-1])
        n.mark('罗纹口',g[3],'welt')
        n.pin(g[0,::5])
    return n.end()
