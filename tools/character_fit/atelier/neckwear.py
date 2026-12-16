"""Separate fabric worn around the neck. Inputs are millimetres."""
from extras import *

def tape_xyz(points,axis=1):
    path=norm(np.diff(points,axis=axis)).cumsum(axis)
    if axis==1:return np.c_[np.zeros(len(points)),path]
    return np.vstack((np.zeros((1,points.shape[1])),path))

def scarf(b,under):
    # A single strip. Separate parameter domains at the two changes of direction
    # allow the free ends to turn independently without any cut across the silk.
    n=acces(b,'scarf','偏结长丝巾','silk','russet',10.)
    rows=7
    u,v=grid(69,rows)
    theta=lerp(-4.31,1.35,u)
    front=(1+np.cos(theta))*.5
    right=np.maximum(0.,np.sin(theta))
    tie=right**4
    shoulder=np.sin(theta)**4
    breadth=76.-27.*shoulder-10*tie
    ridge=7.8*np.sin(v*np.pi*3.-np.sin(theta)*.85)*np.sin(np.pi*v)
    rx=99.+44*v-10*tie+ridge
    ry=98.+30*v+ridge
    top=b.neck+25.-(20.+9*np.sin(theta))*front**2 + shoulder*8.
    z=top-v*breadth-8*front**3*np.sin(np.pi*v)
    x=stack(rx*np.sin(theta),-ry*np.cos(theta),z)
    bodylen=length(x[rows//2])
    edge=norm(x[-1]-x[0])
    flat=stack(bodylen*u,(v-.5)*edge)
    g=n.add('wrap','偏结丝巾',flat,x,-1,parent='scarf')
    for j in np.flatnonzero(shoulder[0]>.35):
        n.plane(g[:,j],[0.,0.,1.],z[:,j]-3.)
    for j in np.flatnonzero(np.cos(theta[0])>.45):
        n.plane(g[2:,j],[0.,-1.,0.],-x[2:,j,1]-4.5)
    n.pin(g[0,::10],g[0,-1],g[-1,[0,-1]],g[::2,-1],g[::2,0])
    n.mark('翻卷线',g[2],'fold')
    for high,label in ((False,'后带'),(True,'前带')):
        edge=g[:,-1 if high else 0]
        q=x[:,-1 if high else 0]
        # At the left shoulder one end turns over the other; the longer end
        # trails lower. Keep a complete, free hem through to both points.
        u,v=grid(34 if high else 36,rows)
        if not high:u=1.-u
        p=u[...,None]
        far=np.array([390.,163.,1257.]) if high else np.array([363.,295.,1129.])
        t=v-.5
        fan=np.sin(np.pi*u)**.8
        mid=q.mean(0)
        aim=lerp(mid,far,p)
        aim[:,:,0]+=18.*np.sin(np.pi*u)+19.*t*u
        aim[:,:,1]+=21.*np.sin(np.pi*u*2)-18.*u*t
        aim[:,:,2]+=(54. if high else 39.)*np.sin(np.pi*u)
        depth=37.+43.*fan
        aim[:,:,2]-=depth*t
        aim[:,:,1]-=9.*fan*np.sin(v*3*np.pi+u*5)
        aim[:,:,0]-=36.*u**6*v
        aim[:,:,2]-=26.*u**5*(1.-v)
        pos=aim+(q[:,None,:]-aim[:,(-1 if not high else 0),:][:,None,:])*(1.-smooth(u/.33))[...,None]
        width=lerp(norm(q[-1]-q[0]),depth,smooth(u/.35))
        a=length(pos[rows//2])
        # Pattern domains share the exact same edge in the flat.
        X=(bodylen+a*u if high else -a*u)-36.*u**6*v
        Y=t*width
        f=stack(X,Y)
        f[:,-1 if not high else 0]=flat[:,-1 if high else 0]
        h=n.add('stream'+str(int(high)),label,f,pos,-1,parent='scarf')
        n.join(label+'转折',edge,h[:,0 if high else -1],'cut')
        n.pin(h[3,5 if high else -6])
        n.mark(label+'卷边',h[-2],'topstitch')
    return n.end()

def cape(b,under):
    """Front and rear shoulder sectors with a free centre opening and a back seam."""
    n=acces(b,'cape','双滚边短披肩','broadcloth','berry',12.)
    y=b.neck
    seams=[]
    for sign,side,label in legs:
        halves=[]
        for j in range(2):
            cols=23 if j else 17
            u,v=grid(cols,29)
            t0=np.pi/2 if j else .57-.20*v
            t1=np.pi if j else np.pi/2
            a=lerp(t0,t1,u)
            # Draw the width from the shoulder ridge rather than a circular cone.
            station=[0.,.20,.42,.74,1.]
            rx=Spline(station,[105.,204.,246.,302.,331.])(v)
            ry=Spline(station,[108.,124.,146.,167.,192.])(v)
            z=y+Spline(station,[21.,-25.,-84.,-190.,-276.])(v)
            z-=20.*np.cos(a)**2*(1.-v)
            z-=18.*np.sin(a)**2*v+13.*np.sin(3.*a)**2*v**3
            z-=(3.*sign+13.*np.cos(6.*a+.65*sign)*v**2.8)*v
            roll=(15.*np.cos(a*9.+.45*sign)-2.)*v**2
            ry=ry+16.*np.maximum(0.,-np.cos(a))**4*(1.-v)
            pos=stack(sign*(rx+roll)*np.sin(a),-(ry+roll)*np.cos(a),z)
            tape=tape_xyz(pos)
            run=tape_xyz(pos,0).mean(1)[:,None]
            width=tape[:,-1:]
            flare=(width[-1,0]-width[0,0])/run[-1,0]
            radius=width/flare
            angle=(tape/width-.5)*flare
            p=stack(radius*np.sin(angle),run+radius*(np.cos(angle)-1.))
            g=n.add('cape'+('Back' if j else 'Front')+side,label+('后披肩' if j else '前披肩'),p,pos,-sign,flip=sign<0)
            n.mark('双滚边',g[-2],'trim')
            n.mark('下摆止口',g[-3],'trim')
            n.pin(g[0,::4],g[0,-1],g[3,cols//2])
            if j:
                n.plane(g[3:14,-3:],[0.,1.,0.],pos[3:14,-3:,1]-6.)
                n.join(label+'过肩',halves[0][:,-1],g[:,0])
                seams.append(g[:,-1])
                n.pin(g[5,0])
            halves.append(g)
    n.join('披肩后中',seams[0],seams[1])
    return true_seams(n.end())

def cravat(b,under):
    """A pleated bow held by its knot. Two ends hang independently below it."""
    n=acces(b,'cravat','丝质领巾','silk','ivory',7.)
    z0=b.neck-23.
    u,v=grid(10,6)
    w=42.+6*np.sin(np.pi*v)
    root=-122.-9.*np.sin(np.pi*u)
    pos=stack(w*(u-.5),root-9.*np.sin(np.pi*v),z0-42*v)
    flat=stack((u-.5)*(w+3),v*46.)
    knot=n.add('knot','领结结面',flat,pos,-1,'cream')
    n.pin(knot[0,::2],knot[-1,::2],knot[3,[0,-1]])
    for sign,side,txt in legs:
        u,v=grid(12,6)
        h=42.+45.*smooth(u/.88)
        x=21.+u*(71.-18.*v+9*np.sin(np.pi*v))
        p=stack(x,(v-.5)*h-4.*u)
        z=z0-21.-(v-.5)*h-9*u-24*u*v
        y=-122.-np.sin(np.pi*v)*8.-smooth(u/.36)*26.-u*(10.+np.sin(3.*np.pi*v)*8.)
        wing=stack(x*sign,y,z)
        wing[:,0]=pos[:,-1 if sign>0 else 0]
        wing[:,:,0]+=sign*10.*np.sin(.89*np.pi*u)
        path=tape_xyz(wing)
        p[:,:,0]=gaussian_filter1d(path,.9,axis=0)
        p[:,:,1]=(v-.5)*h+u*10.
        leaf=n.add('bow'+side,txt+'结翼',p,wing,-sign,flip=sign<0)
        n.join(txt+'束口',knot[:,-1 if sign>0 else 0],leaf[:,0])
        n.pin(leaf[0,5],leaf[1,-2])
        n.plane(leaf[:,3:],[0.,-1.,0.],148.)
        n.mark('束褶',leaf[3,:8],'fold')
        u,v=grid(5,26)
        width=21.+36.*smooth(v/.61)
        end=164. if sign>0 else 191.
        diagonal=22.*u*v**4
        z=z0-42.-end*v+diagonal
        x=u*width+5.*v+2.*np.sin(v*np.pi)
        y=-124.-10.*np.sin(np.pi*v*.84)-6.*np.sin(np.pi*u*2.+.24)*np.sin(np.pi*v)
        hanging=stack(x*sign,y,z)
        ids=knot[-1,5::sign]
        hanging[0]=pos[-1,5::sign]
        p=stack(width*u,end*v-diagonal)
        tail=n.add('fall'+side,txt+'垂巾',p,hanging,-sign,flip=sign<0)
        n.join(txt+'垂巾入结',ids,tail[0])
        n.pin(tail[6,2])
        n.mark('垂褶',tail[1:-3,2],'fold')
        n.plane(tail[1:,1:],[sign,0.,0.],3.)
        n.plane(tail[1:10],[0.,1.,0.],-139.)
        if sign<0:
            for i in range(1,len(tail)):
                n.detail.setdefault('spacers',[]).append((other[i,0],tail[i,0],[1.,0.,0.],min(5.,i*1.3)))
        else:other=tail
    return true_seams(n.end())
