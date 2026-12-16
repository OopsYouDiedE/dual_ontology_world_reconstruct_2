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

legs=((1,'L','左'),(-1,'R','右'))
def pants(b,short=False):
    from net import true_seams
    i=b.i
    heavy=i==1 and not short
    n=Net(b,'shorts' if short else 'pants','针织短裤' if short else ('工装裤身' if heavy else '高腰西裤'),
          'jersey' if short else ('denim' if heavy else 'twill'),
          'umberDark' if short else ['smoke','bib','umber','plum'][i],12 if short else 13)
    w=b.sections['waist']
    s=b.sections['seat']
    # Outside leg, rise, opening and thigh room are chosen independently.
    ht=b.waist
    bh=26 if short else [38,42,32,36][i]
    ht0=ht-bh
    zc=b.fork-(10 if short else [26,42,18,21][i])
    hem=b.fork-[125,142,106,137][i] if short else [107,228,0,164][i]
    rise=n.steps(ht0-zc+(44 if heavy else 26))
    low=n.steps(zc-hem)
    knee=b.knee
    z=np.r_[np.linspace(ht0,zc,rise+1),np.linspace(zc,hem,low+1)[1:]]
    extra=(7 if short else [20,25,17,19][i])
    rx=w['width']*.5+extra
    ry=w['depth']*.5+extra
    cy=(w['front']+w['back'])*.5
    wx=rx+(6 if short else 9)
    wy=ry+(6 if short else 9)
    wy0=cy+2
    seatX=s['width']*.5+(9 if short else (30 if heavy else 17))
    seatY=s['depth']*.5+(10 if short else (27 if heavy else 18))
    seatMid=(s['front']+s['back'])*.5
    # Leg stations are measured on the limb, not the clothing.
    def leg(at):
        r=max(b.slice(at+.137),key=lambda p:p[:,0].mean())
        a,d,c,e,_=profile(r[:,:2])
        return np.array([(a+c)/2,(d+e)/2,(c-a)/2,(e-d)/2])
    cx,cz,ax,az=leg(zc)
    thighX=max(cx+ax+(8 if short else (28 if heavy else 16)),seatX)
    thighY=az+(8 if short else (26 if heavy else 16))
    # The two fork curves arrive at one saddle. Below that they are separate legs.
    high=Curve([zc,b.seat,ht0,ht],
               [[thighX,thighY,cz],[seatX,seatY,seatMid],[wx,wy,wy0],[rx,ry,cy]])
    outside,depth,mid=high(np.maximum(z,zc)).T
    zs=np.array([hem,(hem+zc)*.5,zc]) if short else np.array([hem,max(hem+60,390),knee,zc-95,zc])
    leg_data=[]
    for j,h in enumerate(zs):
        x0,y0,xx,yy=leg(max(h,141))
        if j==len(zs)-1:
            leg_data.append([thighX*.5,cz,thighX*.5,thighY])
        elif short:
            leg_data.append([x0,y0,xx+7,yy+7])
        else:
            legx=[[53,61,65,79],[93,94,91,110],[],[52,60,63,80]][i][j]
            legy=[[68,69,72,93],[99,106,101,124],[],[57,67,71,91]][i][j]
            if j==0:
                x0,y0=([129,203,156,114][i],[-6,-2,0,-7][i])
            leg_data.append([max(x0,legx+7),y0,max(xx+9,legx),max(yy+10,legy)])
    lower=Curve(zs,leg_data)
    center,legmid,legX,legY=lower(np.minimum(z,zc)).T
    # A smooth crotch extension developed from the hip quarter to the thigh half.
    blend=smooth((b.seat+14-z)/(b.seat+14-zc))
    seatArc=arc(0.,np.pi*.5,seatX,seatY)
    legArc=arc(0.,np.pi,thighX/2,thighY)
    avg=n.steps((seatArc+legArc)*.5)
    c=avg if not heavy else 28
    u=np.linspace(0.,1.,c+1)[None,:]
    def col(v):return np.asarray(v)[:,None]
    u0=u*np.pi*.5
    block=stack(col(outside)*np.sin(u0),col(depth)*np.cos(u0))
    legxy=stack(col(center)-col(legX)*np.cos(2*u0),col(legY)*np.sin(2*u0))
    blend=col(blend)
    xy=lerp(block,legxy,blend[:,:,None])
    # A shaped crotch curve with a shorter front fork than back fork.
    full=arc(np.zeros(len(z)),np.full(len(z),np.pi*.5),outside,depth)
    half=arc(np.zeros(len(z)),np.full(len(z),np.pi),legX,legY)
    widths=lerp(full,half,np.sqrt(blend[:,0]))
    widths*=.995 if short else 1.003
    hemEase=0 if short else (22 if heavy else 11)
    fly=min(rise-3,n.steps([158,142,106,163][i]))
    waist=arc(0.,np.pi*.5,wx,wy)
    widthTop=arc(0.,np.pi*.5,rx,ry)
    widths[0]=waist
    # Draw from a crease line, not by scaling an existing trouser.
    for sign,side,txt in legs:
        for rear,name,label,diry in [(False,'front','前',-1),(True,'rear','后',1)]:
            bias=(1 if rear else -1)*(4 if short else 8)
            reach=(ht0-z)+hemEase*smooth((zc-z)/(zc-hem))
            adjust=(1-smooth((ht0-z)/(ht0-zc)))
            centerRaise=(5 if short else (16 if rear else -3))*col(adjust)*(1-u)**2
            # Straight centre down to the base of the rise, then a smooth
            # horizontal crotch extension and an independent inner leg.
            width=widths+bias*(1-adjust)
            hip=seatArc
            extraRise=0 if short else (6 if heavy else 19)
            corner=hip-width[rise]-extraRise
            outerTop=waist+(hip-waist)*.39
            r=ht0-zc
            t=np.linspace(0,1,120)
            startX=outerTop-waist
            curveX=(2 if short else (7 if rear else 4))
            ybend=min(r*.57,(curveX-corner)*.87+26)
            q0=stack(lerp(startX,curveX,t),lerp(-centerRaise[0,0],r-ybend,t))
            theta=t*np.pi/2
            q1=stack(curveX+(corner-curveX)*(1-np.cos(theta)),r-ybend+ybend*np.sin(theta))
            route=np.vstack([q0,q1[1:]])
            dist=np.r_[0,norm(np.diff(route,axis=0)).cumsum()]
            cut=np.linspace(0,dist[-1],rise+1)
            left=stack(*[np.interp(cut,dist,v) for v in route.T])
            rail=np.interp(z,[hem,zc],[.5*(width[-1]+hip),hip])
            rail[:rise+1]=outerTop+(hip-outerTop)*smooth((ht0-z[:rise+1])/(ht0-b.seat))
            inner=rail-width
            inner[:rise+1]=left[:,0]
            inner[rise:]=Curve([hem,(hem+zc)/2 if short else knee,zc-52,zc],
                         [inner[-1],inner[rise+low//2] if short else np.interp(knee,z[::-1],inner[::-1]),
                          np.interp(zc-52,z[::-1],inner[::-1])-extraRise*.15,corner])(z[rise:]) if low>9 else np.linspace(corner,inner[-1],low+1)
            yedge=reach.copy()
            yedge[:rise+1]=left[:,1]
            Y=col(reach)+col(yedge-reach)*(1-u)**2
            p=stack(lerp(col(inner),col(rail),u),Y)
            x=stack(sign*xy[:,:,0],col(np.where(z>zc,mid,legmid))+diry*xy[:,:,1],col(z)+centerRaise*.45)
            # Set a small, deterministic knee break only on the initial placement.
            if not short:
                f=np.exp(-((col(z)-knee)/69)**2)*np.sin(.16*col(z)+u*4+sign*.34)
                x[:,:,1]+=diry*(6 if heavy else 3)*f*np.sin(u*np.pi)
            g=n.add(name+'Leg'+side,txt+label+'裤片',p,x,sign*diry,flip=(sign*diry>0))
            n.plane(g[:rise+1,0],[sign,0,0],0)
            n.plane(g[:rise+1,1:4],[sign,0,0],np.array([1.4,2.2,3.1]))
            n.plane(g[rise+1:,:6],[sign,0,0],2.4)
            if not short:
                # Temporary support along the pressed crease at the shoe break.
                # The hem itself, knees and inside/outside seams remain free.
                n.pin(g[-3,c//2])
            n.mark(txt+'裤中线',g[2:-2,c//2],'grain')
            if not short and not rear:
                n.mark('斜插袋口',g[1:min(fly,rise),-3],'welt')
            # Waistband over each quarter. Centre front is openable.
            U,V=grid(c,n.steps(bh))
            RX,RY,CY=lerp(rx,wx,V),lerp(ry,wy,V),lerp(cy,wy0,V)
            X=stack(sign*RX*np.sin(U*np.pi/2),CY+diry*RY*np.cos(U*np.pi/2),
                    ht-bh*V+centerRaise[0]*.45)
            P=stack(U*lerp(widthTop,width[0],V),bh*V-centerRaise[0])
            band=n.add(name+'Band'+side,txt+label+'腰片',P,X,sign*diry,flip=sign*diry>0)
            n.join(txt+label+'腰节',band[-1],g[0])
            n.pin(band[0,c//2],band[0,-1])
        front,back=n['frontLeg'+side],n['rearLeg'+side]
        n.join(txt+'外侧缝',front[:,-1],back[:,-1])
        n.join(txt+'内侧缝',front[rise:,0],back[rise:,0])
        n.join(txt+'腰侧',n['frontBand'+side][:,-1],n['rearBand'+side][:,-1])
        if heavy:
            rings=[]
            # The visible reverse of the turned-up leg starts on the joined bottom.
            for name,diry,label in [('front',-1,'前'),('rear',1,'后')]:
                g=n[name+'Leg'+side]
                U,V=grid(c,5)
                A=U*np.pi
                x0,y0,xx,yy=leg_data[0]
                X=stack(sign*(x0-(xx+8*V)*np.cos(A)),y0+diry*(yy+8*V)*np.sin(A),
                        hem-52*V+sign*10*V*np.cos(A))
                P=stack(U*lerp(widths[-1],widths[-1]+23,V),54*V)
                r=n.add('turn'+name+side,txt+label+'反口',P,X,sign*diry,cloth='tan',flip=sign*diry>0)
                n.join(txt+label+'脚口',g[-1],r[0])
                rings.append(r)
            for e in (0,-1):n.join(txt+'反口侧缝',rings[0][:,e],rings[1][:,e])
    for k in ('rear','front'):
        a,d=n[k+'LegL'],n[k+'LegR']
        split=fly if not short and k=='front' else 0
        if split:
            n.join('裤门开合',a[:split+1,0],d[:split+1,0],'zip')
            n.mark('门襟压线',a[:split+1,2])
        n.join(('前' if k=='front' else '后')+'浪缝',a[split:rise+1,0],d[split:rise+1,0])
        n.join('腰中缝' if not split else '腰扣',n[k+'BandL'][:,0],n[k+'BandR'][:,0],'sew' if not split else 'zip')
    return true_seams(n.end())
