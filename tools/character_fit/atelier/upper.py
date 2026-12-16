"""Individual torso blocks, yokes, collar stands and inset sleeves."""
import numpy as np
from scipy.optimize import brentq
from scipy.interpolate import PchipInterpolator as Curve
from body import stack,norm,unit,profile
from lower import arc,clock,legs
from net import Net,lerp,smooth,grid,length,true_seams

class Block:
    """Half-front and half-back construction. Both follow the shoulder crest."""
    def __init__(self,n):
        b=n.body
        self.n,self.b=n,b
        i=self.i=b.i
        tank=self.tank=n.key=='tank'
        tee=self.tee=n.key=='tee'
        vest=self.vest=n.key=='vest'
        outer=self.outer=n.key in ('tailcoat','jacket','frock')
        self.dress=n.key in ('shirt','blouse')
        self.hale=outer and i==1
        self.quer=outer and i==2
        self.open=outer and not self.quer or vest
        # Shoulder endpoints are taken on the upper envelope of this avatar.
        lift=([16,23,17,22][i] if outer else (12 if vest else 7))
        self.rootZ=b.neck+lift-5
        self.peak=b.peak+lift
        self.nx=b.sections['neck']['width']*.5+([14,23,17,18][i] if outer else (13 if vest else 6))
        self.ny=b.sections['neck']['depth']*.5+([18,25,20,22][i] if outer else (13 if vest else 8))
        if tank or tee:
            self.nx+=17 if tank else 7
            self.ny+=12 if tank else 7
        self.crestX=b.arm[0,0]+([12,25,10,13][i] if outer else (-42 if tank else (-15 if vest else 3)))
        if tank:self.peak+=17
        if vest:self.peak+=6
        self.frontDrop=([63,71,57,67][i]+(22 if outer else 0))
        if tee:self.frontDrop+=11
        if tank:self.frontDrop=139
        self.rearDrop=21 if not tank else 35
        self.pit=b.pit-([52,69,46,55][i] if outer else (42 if (tank or vest) else [28,36,31,35][i]))
        if tee:self.pit=b.pit-[58,70,53,64][i]
        self.hem=b.waist+([0,-118,5,-60][i] if outer else (-66 if vest else -92))
        self.bottom=b.waist-([85,76,69,76][i] if not tee else [88,110,69,94][i]) if not (outer or vest) else self.hem
        self.neckcols=max(5,n.steps((self.nx+self.ny)*.73))
        self.sc=max(4,n.steps(np.hypot(self.crestX-self.nx,self.rootZ-self.peak)))
        self.c=self.neckcols+self.sc
        self.a=max(10,n.steps((self.peak-self.pit)*1.17))
        self.d=n.steps(self.pit-self.bottom)
        self.yoke=round(self.a*.37)
        self.back={}
        self.front={}
        self.hole={}
        self.necks={}
        self.torso_curve()
    def torso_curve(self):
        # Arc radii at waist/hip, lower chest and the actual armhole.
        b=self.b
        i=b.i
        stations=np.unique(np.r_[self.bottom,b.waist-35,b.waist,b.waist+48,
                                 (self.pit+b.waist)*.5,self.pit-31,self.pit])
        records=[]
        for z in stations:
            contour=max(b.slice(z+.117),key=lambda p:np.ptp(p[:,0]))
            a,d,c,e,_=profile(contour[:,:2])
            mid=.38*(e+d)*.5
            fraction=smooth((z-b.waist)/(self.pit-b.waist))
            if self.outer:
                extra=[29,41,26,33][i]+fraction*4
                if self.hale:extra+=4
                if self.quer:extra+=5*smooth((b.waist+64-z)/56)
            elif self.vest:
                extra=22+5*smooth((b.waist+60-z)/80)
            elif self.tee:
                extra=21+4*fraction
            elif self.tank:
                extra=6+3*fraction
            else:
                extra=8+10*fraction+8*np.exp(-((z-b.waist-61)/48)**2)
            x=(c-a)/2+extra
            if z>self.pit-32 and not (self.tank or self.tee):
                x=max(x,b.sections['bust']['width']*.5+.60*extra)
            front=mid-d+extra
            back=e-mid+extra
            records.append([x,front,back,mid])
        if self.tee:
            # Straight jersey is suspended from the chest. A section-based
            # waist suppression would leave two corners at the rising hip.
            data=np.array(records)
            lo=np.array(([149,124,114],[194,152,150],[134,120,109],[152,122,115])[i],float)
            hi=data[-1,:3]
            t=((stations-self.bottom)/(self.pit-self.bottom))[:,None]
            data[:,:3]=lerp(lo,hi,t)-np.sin(t*np.pi)*np.array([4.,3.,3.])
            records=data
        self.radius=Curve(stations,records)
    def quarter(self,rear):
        b=self.b
        side=1 if rear else -1
        a,d,c,k=self.a,self.d,self.c,self.neckcols
        # Neckline, shoulder length and pitch are independent pattern inputs.
        f=np.linspace(0,1,k+1)
        s=np.linspace(0,1,self.sc+1)[1:]
        drop=self.rearDrop if rear else self.frontDrop
        angle=f*np.pi*.5
        width=self.nx+(4 if rear else 8)
        pitch=self.rootZ-self.peak
        run=self.crestX-self.nx
        # Neck rings are elliptical. Shoulder endpoints meet exactly at the crest.
        nx=self.nx*np.sin(angle)
        ny=self.ny*np.cos(angle)
        nz=self.rootZ-drop*np.cos(angle)**1.34
        if self.tank and not rear:ny+=42*np.cos(angle)**2
        top3=stack(np.r_[nx,self.nx+s*run],np.r_[side*ny+3,s*0+3],
                   np.r_[nz,self.rootZ-pitch*s+3.5*np.sin(s*np.pi)])
        # Walk the neckline against the 3-D tape, including the posterior
        # arc that a projected half-neck width would miss.
        tape=np.r_[0,norm(np.diff(top3[:k+1],axis=0)).cumsum()]
        t=np.linspace(0,1,201)
        def outline(w):
            phase=t*np.pi/2
            if rear:return stack(w*t,drop*(1.-t**2))
            return stack(w*(.42*t+.58*np.sin(phase)),drop*np.cos(phase)**(1.02 if self.tank else 1.14))
        goal=max(drop*1.08,tape[-1]*(.98 if rear else 1.))
        width=brentq(lambda w:length(outline(w))-goal,2,240)
        line=outline(width)
        dist=np.r_[0,norm(np.diff(line,axis=0)).cumsum()]
        xneck,yneck=[np.interp(tape/tape[-1],dist/dist[-1],q) for q in line.T]
        top=stack(np.r_[xneck,width+s*run],np.r_[yneck,s*pitch])
        u,v=grid(c,a)
        def contour(z):
            xx,front,back,m=self.radius(z).transpose(2,0,1)
            radius=back if rear else front
            circ=arc(xx*0,xx*0+np.pi/2,xx,radius)
            return xx,radius,m,circ
        R,Y,C,W=[e.item() for e in contour(np.array([[float(self.pit)]]))]
        reach=self.rootZ-self.pit+10
        # Develop a shoemaker's curve into the armhole. Shape each front and
        # back differently to leave the rear shoulder blade its own volume.
        dip=(11 if rear else 17)+(9 if self.tank else 0)
        scoop=lerp(top[-1,0],W,v**3.7)-dip*np.sin(np.pi*v)
        X=lerp(top[:,0],W*u,v)+(scoop-lerp(top[-1,0],W,v))*u**2
        Yp=lerp(top[:,1],reach,v)+u**3*(12*np.sin(np.pi*v)*v)
        high=stack(X,Yp)
        ang=clock(u/4,Y/R)
        x=lerp(top3[:,0],R*np.sin(ang),v)
        y=lerp(top3[:,1],C+side*Y*np.cos(ang),v)
        z=lerp(top3[:,2],self.pit,v)
        armspace=([83,104,73,86][self.i] if self.outer else [64,80,54,67][self.i])
        if self.tank or self.vest:armspace-=6
        y+=side*np.sin(np.pi*v)*(armspace*u**2.1+12*(1-u))
        x-=(6 if not rear else 2)*np.sin(np.pi*v)*u**2
        high3=stack(x,y,z)
        u,v=grid(c,d)
        step=self.pit-self.bottom
        Z=self.pit-step*v
        R,Y,C,W=contour(Z)
        ang=np.stack([clock(t/4,dy/dx) for t,dx,dy in zip(u,R[:,0],Y[:,0])])
        ease=(1. if self.tank else 1.011)
        ease=1+(ease-1)*smooth(v*4)
        # Shirts are shaped, but the tuck has room to blouse over the waist.
        hem=0 if self.outer or self.vest else (7 if self.tank or self.tee else 26)
        tail=hem*(1-smooth(u))*v**4
        low=stack(W*u*ease,reach+step*v+tail)
        low3=stack(R*np.sin(ang),C+side*Y*np.cos(ang),Z-tail*.75)
        return np.vstack((high,low[1:])),np.vstack((high3,low3[1:]))
    def shirt(self):
        n=self.n
        a,k,c=self.a,self.neckcols,self.c
        p,x=self.quarter(True)
        P=np.concatenate([p[:,:0:-1]*[-1,1],p],1)
        X=np.concatenate([x[:,:0:-1]*[-1,1,1],x],1)
        if self.dress:
            split=self.yoke
            yoke=n.add('yoke','后过肩',P[:split+1],X[:split+1],1)
            back=n.add('back','后身',P[split:],X[split:],1)
            n.join('后育克',yoke[-1],back[0])
            back=np.vstack([yoke[:-1],back])
        else:
            back=n.add('back','后身',P,X,1)
        p,x=self.quarter(False)
        whole=self.tee or self.tank
        if whole:
            P=np.concatenate([p[:,:0:-1]*[-1,1],p],1)
            X=np.concatenate([x[:,:0:-1]*[-1,1,1],x],1)
            front=n.add('front','前身',P,X,-1)
        for sign,side,label in legs:
            g=back[:,c::sign]
            f=front[:,c::sign] if whole else n.add('front'+side,label+'前身',p,x*[sign,1,1],-sign,flip=sign<0)
            self.front[side]=f
            self.back[side]=g
            n.join(label+'肩缝',f[0,k:],g[0,k:])
            n.join(label+'侧缝',f[a:,-1],g[a:,-1])
            self.hole[side]=(f[a::-1,-1],g[:a+1,-1])
            if self.tank or self.tee:n.pin(f[a,-1])
            if self.tee:
                n.plane(f[a:a+3,-1],[0,0,-1],-self.pit-4.)
                n.plane(f[a-3:a,-1],[0,0,-1],-(self.pit+np.array([31.,19.,10.])))
                n.plane(g[a-3:a,-1],[0,0,-1],-(self.pit+np.array([31.,19.,10.])))
            self.necks[side]=(f[0,:k+1],g[0,k::-1])
            n.pin(f[0,k],f[0,-1])
            if not whole:n.mark(label+'门襟折边',f[:,2],'placket')
        if not whole:
            n.join('扣合门襟中线',self.front['L'][:,0],self.front['R'][:,0],'zip')
            n.mark('扣位',self.front['L'][3:-1:5,0],'buttons')
    def attachment(self,ids):
        p,x=[np.vstack(a) for a in zip(*self.n._pieces)]
        return p[ids],x[ids]

    def collar(self):
        n,b,i=self.n,self.b,self.i
        band=self.tank or self.tee
        height=14 if band else [31,27,25,36][i]
        leaf=(i==0 and not band)
        k=self.neckcols
        stands=[]
        leaves=[]
        for sign,side,txt in legs:
            (A,U),(B,V)=[self.attachment(ids) for ids in self.necks[side]]
            bottom=np.vstack((U,V[1:]))
            base=length(A)+length(B)
            u,v=grid(2*k,n.steps(height))
            roll=.05 if band else .08
            # Bias the ends upward on the flat stand. Its upper edge is shorter.
            lengths=np.r_[0,norm(np.diff(A,axis=0)),norm(np.diff(B,axis=0))].cumsum()
            X=lengths*(1-v*roll*.6)+v*roll*base*.3
            Y=height*v-8*(1-u)**3
            p=stack(X,Y)
            ray=unit((bottom-[0,2,0])*[1,1,0])
            target=bottom+stack(0,0,height)-ray*(6 if band else 3)
            target[:,2]+=(4 if not band else 0)*np.cos(np.linspace(0,np.pi,len(target)))
            x=lerp(bottom,target,v[:,:,None])
            g=n.add('stand'+side,txt+('领圈包边' if band else '领座'),p,x,sign,flip=sign<0)
            n.join(txt+'前领圈',self.necks[side][0],g[0,:k+1])
            n.join(txt+'后领圈',self.necks[side][1],g[0,k:])
            stands.append(g)
            if self.tee and i in (1,2,3):
                # Keep the turned rib band on the upper side of the back neckline.
                for j in range(0 if i!=1 else k-1,2*k+1):
                    for t in (1,2):
                        n.detail.setdefault('spacers',[]).append((g[t,j],g[0,j],[0.,0.,1.],t*5.65))
                n.pin(g[-1,k],g[-1,2*k])
                if i in (2,3):n.pin(g[-1,0])
            if not leaf:continue
            # Leave one interval at centre front for the collar fastener.
            u,v=grid(2*k-1,5)
            span=length(p[-1,1:])
            top=x[-1,1:]
            t=u[0]
            f=np.exp(-t*12)
            free=top+ray[1:]*(19.+19.*np.sin(t*np.pi))[:,None]
            free[:,2]-=43+25*f
            free[:,0]+=sign*(8*f+6*np.sin(t*np.pi))
            free[:,1]-=20*f
            X=u*span+v*(26*u-8*f)
            Y=v*(55+20*f)-7*np.sin(u*np.pi)
            p=stack(X,Y)
            x=lerp(top,free,v[:,:,None])+ray[1:]*np.sin(np.pi*v[:,:,None])*7
            a=n.add('leaf'+side,txt+'翻领',p,x,-sign,flip=sign<0)
            leaves.append(a)
            n.join(txt+'上领',g[-1,1:],a[0])
            n.mark('驳折线',a[1])
        n.join('领后中',stands[0][:,-1],stands[1][:,-1])
        n.join('领前中',stands[0][:,0],stands[1][:,0],'sew' if band else 'zip')
        if leaf:n.join('翻领后中',leaves[0][:,-1],leaves[1][:,-1])
    def binding(self):
        n=self.n
        for sign,side,txt in legs:
            for idx,title in [(0,'前'),(1,'后')]:
                edge=self.hole[side][idx]
                p,x=self.attachment(edge)
                u,v=grid(len(edge)-1,2)
                dist=length(p)
                lengths=np.r_[0,norm(np.diff(p,axis=0))].cumsum()
                P=stack((lengths-dist*.5)*(1-.018*v),14*v)
                move=unit(stack(sign*5,np.sin(u*np.pi)*(9 if idx==0 else -9),
                                np.cos(np.pi*u)*(10 if idx==0 else -10)))
                X=x+move*v[:,:,None]*14
                a=n.add('binding'+title+side,txt+title+'袖窿条',P,X,-sign,cloth='ecru',flip=sign<0)
                n.join(txt+title+'袖窿包边',edge,a[0])
                near=a[:,:4] if idx==0 else a[:,::-1][:,:4]
                n.plane(near,[0,0,-1],-self.b.pit+np.array([17,14,9,1]))
                if idx==0:front=a
                else:
                    n.join(txt+'包边肩端',front[:,-1],a[:,0])
                    n.join(txt+'包边腋端',front[:,0],a[:,-1])
    def sleeve(self,sign,side,label):
        n,b,i=self.n,self.b,self.i
        a=self.a
        short=self.tee or self.hale
        shirt=not self.outer and not short
        front,rear=self.hole[side]
        (P,A),(Q,B)=map(self.attachment,(front,rear))
        head=np.vstack([A,B[1:]])*[sign,1,1]
        armhole=length(P)+length(Q)
        bicep=[344,429,286,351][i]+([53,94,43,63][i] if self.outer else 0)
        bicep=min(bicep,armhole*.924)
        extension=0 if short else ([9,0,6,10][i] if not self.outer else 11)
        sleeveRise=brentq(lambda h:length(stack(np.linspace(0,bicep,2*a+1),
                                           h*np.cos(np.linspace(0,np.pi,2*a+1))**2))-armhole-extension,1.,275.)
        # Wrist measurements are taken in a plane normal to the forearm.
        cuff=[63,61,47,65][i] if shirt else 0.
        wrist=[215,256,176,215][i]
        if self.tee:
            run=[227,259,185,238][i]
            opening=bicep*.95
        elif self.hale:
            run=getattr(self,'rolled_run',294.)
            opening=487.
        elif self.outer:
            run=b.reach-9
            opening=[288,415,251,303][i]
        else:
            run=b.reach-cuff+6
            opening=wrist+[29,42,53,57][i]
        run=max(run,sleeveRise+66)
        r=n.steps(run-sleeveRise*.5)
        u,v=grid(2*a,r)
        # Walk each cap to the corresponding armhole notch by arc length.
        # Shift the crest for asymmetric front/back balance.
        fraction=length(P)/(length(P)+length(Q))
        alpha=np.linspace(0.,1.,181)
        def cap_curve(w):
            return stack(w*alpha,sleeveRise*np.cos(alpha*np.pi/2)**2)
        def proportion(w):
            L,R=length(cap_curve(w)),length(cap_curve(bicep-w))
            return L/(L+R)-fraction
        split=brentq(proportion,bicep*.2,bicep*.8)
        def walk(path,edge):
            cumulative=np.r_[0.,norm(np.diff(path,axis=0)).cumsum()]
            target=np.r_[0.,norm(np.diff(edge,axis=0)).cumsum()]
            return stack(*[np.interp(target/target[-1],cumulative/cumulative[-1],q) for q in path.T])
        capA=walk(cap_curve(split),P)
        capB=walk(cap_curve(bicep-split)[::-1]*[-1,1]+[bicep,0],Q)
        top=np.vstack((capA,capB[1:]))
        cap=top[:,1]
        width=lerp(bicep,opening,v**1.33)
        billow=[8,17,35,39][i] if shirt else 6
        width+=billow*np.sin(v*np.pi)
        X=(u-.5)*width+(top[:,0]-bicep*u)*(1-v)**3
        Y=lerp(cap,run,v)
        if self.outer:X+=10*np.sin(v*np.pi)
        p=stack(X,Y)
        shoulder,elbow,hand=b.arm
        d1=unit(elbow-shoulder)
        d2=unit(hand-elbow)
        def cross_section(center,direction,t,radius):
            lateral=unit(stack(-direction[2],0,direction[0]))
            face=unit(np.cross(direction,lateral))
            t=np.asarray(t)
            return center+(-np.cos(t)[...,None]*lateral+np.sin(t)[...,None]*face)*np.asarray(radius)[...,None]
        def ring(center,direction,radius):
            return cross_section(center,direction,u[0]*2*np.pi,radius)
        # The front and back halve on the inner seam, the top notch is at the crest.
        upper=ring(lerp(shoulder,elbow,.76),d1,bicep/(2*np.pi))
        mid=ring(elbow,unit(d1+d2),(.58*bicep+.42*opening+billow)/(2*np.pi))
        if self.tee:target=ring(lerp(shoulder,elbow,.71),d1,opening/(2*np.pi))
        elif self.hale:target=ring(elbow-d2*21,d1,opening/(2*np.pi))
        else:target=ring(hand-d2*(cuff+(10 if self.outer else 0)),d2,
                         (wrist if shirt else opening)/(2*np.pi))
        if short:
            x=lerp(head,target,v[:,:,None])
        else:
            # Ease the cap into the tilted arm before bending at the elbow.
            x=Curve([0,.31,.495,.78,1],[head,upper,mid,
                            ring(lerp(elbow,hand,.57),d2,(opening*.68+bicep*.32+billow)/(2*np.pi)),target])(v[:,0])
        x*=[sign,1,1]
        if not shirt:
            self.outer_sleeve(side,sign,label,p,x,front,rear,short)
            return
        cut=round(1.59*a)
        vent=n.steps(min(run*.27,107))
        # A continuous one-piece sleeve represented by two rectangular spline
        # charts sharing material coordinates. The last part remains slit.
        g=n.add('sleeve'+side,label+'袖身',p[:,:cut+1],x[:,:cut+1],-sign,flip=sign<0)
        h=n.add('under'+side,label+'袖身',p[:,cut:],x[:,cut:],-sign,flip=sign<0,parent='sleeve'+side)
        n.join(label+'袖片同布',g[:-vent,-1],h[:-vent,0],'cut')
        n.join(label+'袖底缝',g[:,0],h[:,-1])
        n.join(label+'前袖山',front,g[0,:a+1],'ease')
        n.join(label+'后袖山',rear[:cut-a+1],g[0,a:],'ease')
        n.join(label+'后袖山余段',rear[cut-a:],h[0],'ease')
        n.mark('袖衩折边',g[-vent-1:,-2])
        n.mark('袖衩里折边',h[-vent-1:,1])
        # A straight cuff perpendicular to the wrist axis, not the floor.
        cu,cv=grid(2*a,n.steps(cuff))
        cp=stack(cu*wrist,cv*cuff)
        angle=2*np.pi*(cu+cut/(2*a))
        cx=cross_section(hand-d2*cuff,d2,angle,wrist/(2*np.pi))+d2*cv[:,:,None]*cuff
        cx*=[sign,1,1]
        band=n.add('cuff'+side,label+'袖克夫',cp,cx,-sign,flip=sign<0)
        n.join(label+'袖口收褶 A',h[-1],band[0,:2*a-cut+1],'ease')
        n.join(label+'袖口收褶 B',g[-1],band[0,2*a-cut:],'ease')
        n.join(label+'袖扣',band[:,0],band[:,-1],'zip')
        n.pin(band[0,::max(a//2,1)],band[-1,::max(a//2,1)])
    def outer_sleeve(self,side,sign,label,p,x,front,rear,short):
        n=self.n
        a=self.a
        g=n.add('sleeve'+side,label+'短袖',p,x,-sign,flip=sign<0)
        n.join(label+'袖底',g[:,0],g[:,-1])
        n.join(label+'前袖山',front,g[0,:a+1],'ease')
        n.join(label+'后袖山',rear,g[0,a:],'ease')

def inside(b,training=False):
    i=b.i
    item='tee' if training else ['shirt','tank','blouse','shirt'][i]
    title='针织短袖' if training else ['正装衬衫','针织背心','立领褶袖衫','立领长衫'][i]
    n=Net(b,item,title,'jersey' if item in ('tank','tee') else ('shirting' if i==0 else 'linen'),
          ['cream','oat','ivory','cream'][i],12.)
    frame=Block(n)
    frame.shirt()
    frame.collar()
    if frame.tank:frame.binding()
    else:
        for sign,side,label in legs:frame.sleeve(sign,side,label)
    return true_seams(n.end())
