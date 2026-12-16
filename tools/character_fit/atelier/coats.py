"""Fitted evening, denim and double-breasted blocks. Long skirts start at the waist seam."""
import numpy as np
from scipy.interpolate import PchipInterpolator as Curve
from body import stack,norm,unit
from net import Net,grid,lerp,smooth,length,true_seams
from lower import legs,arc,clock
from upper import Block

def combine(g,h,axis=1):
    return np.hstack((g[:,:-1],h)) if axis==1 else np.vstack((g[:-1],h))

class Tailor(Block):
    rolled_run=245.
    def __init__(self,n):
        super().__init__(n)
        i=self.i
        # The underarm has to clear both the sleeve and side of the shirt.
        self.pit=self.b.pit-(102 if self.vest else [81,88,75,119][i])
        self.a=max(10,n.steps((self.peak-self.pit)*1.13))
        self.d=n.steps(self.pit-self.bottom)
        self.yoke=round(self.a*.37)
        self.torso_curve()
        if self.quer:
            self.bottom=self.b.waist-12
            self.d=n.steps(self.pit-self.bottom)
            self.torso_curve()
        if self.outer and i==3:
            self.bottom=self.b.waist-26.
            self.d=n.steps(self.pit-self.bottom)
            self.torso_curve()
        if self.vest:
            self.bottom=self.b.waist-50.
            self.d=n.steps(self.pit-self.bottom)
            self.torso_curve()
        self.split=max(self.neckcols+2,round(self.c*.62))
    def torso_curve(self):
        # Spread armhole ease gradually down to the waist instead of expanding
        # just one row of the draft at the underarm.
        super().torso_curve()
        z=np.linspace(self.bottom,self.pit,21)
        data=self.radius(z)
        y=np.clip((z-self.b.waist-6)/(self.pit-self.b.waist-6),0,1)
        near=self.radius(self.b.waist+6)
        home=[.953,.966,.97,.965][self.i]
        r1=near[0]*.99
        r2=(self.radius(self.pit)[0]*home if not self.vest else 154)
        r=lerp(r1,r2,smooth(y*.89))
        data[:,0]=np.where(z>self.b.waist+6,r,data[:,0]*.99)
        data[:,1:3]*=1.-(.035 if self.vest else .025)
        if self.quer:
            data[:,:3]-=np.array([6.,7.,9.])*(1.-y**1.3)[:,None]
        self.radius=Curve(z,data)

    def part(self,rear):
        p,x=self.quarter(rear)
        n=self.n
        u=np.linspace(0.,1.,self.c+1)[None,:]
        v=np.linspace(0.,1.,len(x))[:,None]
        if not rear:
            # Develop an open forepart. The width of the shoulder seam stays
            # fixed. The lapel and break line will be inserted separately.
            if self.vest:
                gap=68*(1-smooth(v/.60))
            elif self.i==0:
                gap=29+29*(1-smooth(v/.67))+6*smooth((v-.84)/.16)
            elif self.hale:
                gap=73+42*smooth(v/.43)-11*smooth((v-.54)/.46)
            elif self.quer:
                gap=36*(1-smooth(v/.35))
            else:
                gap=47+18*smooth((v-.02)/.56)+7*smooth((v-.32)/.67)
            a=self.neckcols/self.c
            # Compress only the portion inside the gorge at the upper edge.
            decay=lerp(np.maximum(0,1-p[:,:,0]/p[:,self.neckcols,0:1]),1-u,smooth(v/.47))
            # Develop the opening in flat coordinates by moving the inner edge.
            move=np.minimum(gap,p[:,self.neckcols,0:1]*(.51+.38*smooth(v/.43)))
            p[:,:,0]+=move*decay
            # Angle around the form rather than pushing a front edge off the chest.
            y0=x[:,-1,1:2]
            yfront=y0-x[:,:1,1]
            radius=x[:,-1,0:1]
            x[:,:,0]+=gap*np.maximum(0,1-x[:,:,0]/radius)
            t=np.sqrt(np.clip(1-(x[:,:,0]/radius)**2,0,1))
            front=y0-yfront*t
            shift=gap**2/(radius*2)
            x[:,:,1]=lerp(x[:,:,1]+shift*decay,front,smooth(v/.55)*.80)
            # Do not move the shoulder line or its matching endpoints.
            z=self.neckcols
            raw3=self.quarter(False)[1]
            x[0,z:]=raw3[0,z:]
            if self.vest:
                point=54*np.maximum(0.,1-np.abs(u-.25)/.40)
                p[:,:,1]+=point*v**5
                x[:,:,2]-=point*v**5
        return p,x
    def cut(self,sign,side,txt,rear):
        n=self.n
        p,x=self.part(rear)
        x=x*[sign,1,1]
        cat='rear' if rear else 'front'
        name='后' if rear else '前'
        orient=sign if rear else -sign
        mirror=orient>0
        if self.hale:
            r=self.yoke if rear else self.yoke+2
            g=n.add(cat+'Yoke'+side,txt+name+'过肩',p[:r+1],x[:r+1],orient,flip=mirror)
            lower=n.add(cat+side,txt+name+'衣片',p[r:],x[r:],orient,flip=mirror)
            n.join(txt+name+'过肩缝',g[-1],lower[0])
            return combine(g,lower,0)
        if not rear and not self.quer:
            return n.add(cat+side,txt+name+'衣片',p,x,orient,flip=mirror)
        # Shape the centres of the princess or side-body seams with opposite
        # concave and convex curves. No vertices are squeezed around buttons.
        j=self.split
        t=np.linspace(0,1,len(p))
        amount=(3 if rear else 6)*np.sin(t*np.pi)**2
        left=p[:,:j+1].copy()
        right=p[:,j:].copy()
        left[:,:,0]+=amount[:,None]*np.linspace(0,1,j+1)
        right[:,:,0]-=amount[:,None]*np.linspace(1,0,p.shape[1]-j)
        g=n.add(cat+side,txt+name+'中片',left,x[:,:j+1],orient,flip=mirror)
        h=n.add(cat+'Side'+side,txt+name+'侧片',right,x[:,j:],orient,flip=mirror)
        n.join(txt+name+'分割线',g[:,-1],h[:,0])
        return combine(g,h)
    def body(self):
        a,k,n=self.a,self.neckcols,self.n
        for sign,side,txt in legs:
            f=self.cut(sign,side,txt,False)
            g=self.cut(sign,side,txt,True)
            self.front[side]=f
            self.back[side]=g
            n.join(txt+'肩缝',f[0,k:],g[0,k:])
            n.join(txt+'侧缝',f[a:,-1],g[a:,-1])
            self.hole[side]=(f[a::-1,-1],g[:a+1,-1])
            self.necks[side]=(f[0,:k+1],g[0,k::-1])
            n.pin(f[0,k],f[0,-1],f[a,-1])
            n.plane(f[a:a+3,-1],[0,0,-1],-(self.pit+4.))
            n.plane(f[a-3:a,-1],[0,0,-1],-(self.pit+np.array([36.,22.,13.])))
            n.plane(g[a-3:a,-1],[0,0,-1],-(self.pit+np.array([36.,22.,13.])))
            n.mark('驳口线',f[:,2],'lapel')
        n.join('后中缝',self.back['L'][:,0],self.back['R'][:,0])
        if self.vest or self.quer:
            r=round((len(f)-1)*(.60 if self.vest else .35))
            n.join('正面扣合',self.front['L'][r:,0],self.front['R'][r:,0],'zip')
            n.mark('扣位',self.front['L'][r+1:-1:4,1],'buttons')
    def outer_sleeve(self,side,sign,label,p,x,front,rear,short):
        n=self.n
        a=self.a
        lo,hi=round(a*.39),round(a*1.66)
        # The narrow under-sleeve crosses the parametric origin. Unroll it
        # continuously across that point, leaving two actual longitudinal seams.
        P0=p[:,hi:].copy()
        P1=p[:,:lo+1].copy()
        P0[:,:,0]-=p[:,-1:,0]
        P1[:,:,0]-=p[:,:1,0]
        P=np.concatenate([P0[:,:-1],P1],axis=1)
        X=np.concatenate([x[:,hi:-1],x[:,:lo+1]],axis=1)
        g=n.add('sleeve'+side,label+'大袖',p[:,lo:hi+1],x[:,lo:hi+1],-sign,flip=sign<0)
        h=n.add('under'+side,label+'小袖',P,X,-sign,flip=sign<0)
        cut=2*a-hi
        n.join(label+'前袖缝',g[:,0],h[:,-1])
        n.join(label+'后袖缝',g[:,-1],h[:,0])
        n.join(label+'前袖腋',front[:lo+1],h[0,cut:],'ease')
        n.join(label+'袖山前',front[lo:],g[0,:a-lo+1],'ease')
        n.join(label+'袖山后',rear[:hi-a+1],g[0,a-lo:],'ease')
        n.join(label+'后袖腋',rear[hi-a:],h[0,:cut+1],'ease')
        n.pin(g[-2,g.shape[1]//2],h[-2,cut])
        n.mark('袖衩线',g[-6:,-2],'vent')
        if self.quer or self.i==3:
            # Preserve the direction of the underarm gusset. At the pit the
            # first rows of the small sleeve must clear the side-body seam.
            for j in range(-4,5):
                col=cut+j
                for k in range(1,5):
                    heading=unit(np.array([sign*.86,-.13,-.46-.19*abs(j)]))
                    distance=length(P[:k+1,col])
                    gap=(.82-.065*abs(j))*distance
                    n.detail.setdefault('spacers',[]).append((h[k,col],h[0,col],heading,gap))
        if self.i in (1,3):
            for j in range(cut-5,cut+6):
                for k in range(2,12):
                    n.detail.setdefault('spacers',[]).append((h[k-1,j],h[k,j],[0.,0.,1.],4.5 if self.i==3 else 4.1))
        if not self.hale:return
        e,wrist=self.b.arm[1:]
        fore=unit(wrist-e)*[sign,1,1]
        center=(e-unit(wrist-e)*21)*[sign,1,1]
        for k,sleeve in enumerate((g,h)):
            A,B=self.attachment(sleeve[-1])
            u,v=grid(len(A)-1,6)
            width=length(A)
            x=lerp(B,B+fore*79.,v[:,:,None])+unit(B-center)*(np.sin(np.pi*v[:,:,None])*13.-7*v[:,:,None])
            p=stack((u-.5)*(width-15*v),v*82.)
            band=n.add('roll'+str(k)+side,label+('大袖反折' if k==0 else '小袖反折'),p,x,-sign,cloth='tan',flip=sign<0)
            n.join(label+'翻袖接边',sleeve[-1],band[0])
            n.mark('折痕',band[3],'roll')
            if k:
                n.join(label+'反折前',first[:,0],band[:,-1])
                n.join(label+'反折后',first[:,-1],band[:,0])
            else:first=band

    def collar_and_revers(self):
        n,b=self.n,self.b
        collars=[]
        for sign,side,txt in legs:
            if not self.vest:
                (P,X),(Q,Y)=map(self.attachment,self.necks[side])
                neck=np.vstack((X,Y[1:]))
                k=self.neckcols
                tape=np.r_[0,norm(np.diff(P,axis=0)),norm(np.diff(Q,axis=0))].cumsum()
                height=[36.,24.,26.,28.][b.i]
                u,v=grid(k*2,n.steps(height))
                rise_mm=height if self.i!=3 else 18.+19.*(1.-u[0])**5+6.*u[0]**3
                p=stack(tape*(1-.048*v),v*rise_mm-12*(1-u)**3)
                rise=unit(neck*[1.,1.,0.])
                top=neck+rise*3.
                top[:,2]+=rise_mm
                x=lerp(neck,top,v[:,:,None])
                collar=n.add('coatStand'+side,txt+'后领座',p,x,sign,flip=sign<0)
                n.join(txt+'领座前',collar[0,:k+1],self.necks[side][0])
                n.join(txt+'领座后',collar[0,k:],self.necks[side][1])
                collars.append(collar)
                n.pin(collar[-1,k])
                if self.hale or self.quer:
                    # The free collar edge lies over the yoke. One bias cut per half.
                    u,v=grid(k*2,4)
                    p=stack(tape*(.952+(.31 if self.quer else .34)*v)-v*16, v*(52+22*(1-u)**3))
                    r=(51+14*np.sin(np.pi*u[0]))[:,None]
                    bottom=neck+rise*r
                    bottom[:,2]-=2+19*(1-u[0])**6
                    x=lerp(top,bottom,v[:,:,None])+rise*np.sin(v*np.pi)[:,:,None]*7
                    leaf=n.add('coatLeaf'+side,txt+'翻领',p,x,-sign,flip=sign<0)
                    n.pin(leaf[-1,1],leaf[-1,k])
                    if self.hale:
                        for j,normal in enumerate(rise):
                            for step in (1,2):
                                n.detail.setdefault('spacers',[]).append((collar[step,j],collar[0,j],normal,.85*step))
                        # Grade the turn around the stand. A point a quarter
                        # of the way over the roll must already be outside it.
                        for j,normal in enumerate(rise):
                            for step in range(1,len(leaf)):
                                gap=[0.,9.8,20.,31.,42.][step]
                                n.detail.setdefault('spacers',[]).append((leaf[step,j],collar[-1,j],normal,gap))
                    n.join(txt+'翻领折口',collar[-1],leaf[0])
                    if sign<0:n.join('领后拼缝',leaf[:,-1],other[:,-1])
                    else:other=leaf
            if self.hale:continue
            # Peaked facing. Only the roll line attaches to the forepart.
            f=self.front[side]
            start=1
            rows=round((len(f)-1)*(.57 if self.vest else (.35 if self.quer else .60)))
            edge=f[start:rows+1,0]
            P,X=self.attachment(edge)
            wide=38 if self.vest else [72,0,69,63][self.i]
            u,v=grid(n.steps(wide*.78),len(edge)-1)
            arcl=np.r_[0,norm(np.diff(P,axis=0)).cumsum()]
            cut=(.75-(.33 if self.quer else .53)*v+.38*np.sin(np.pi*(v**.66)))*wide
            flare=-(17 if self.vest else 26)*u*(1-v)**2
            p=stack(u*cut,arcl[:,None]+flare)
            # Follow the breadth of the chest away from the break, then roll out.
            _,face=self.attachment(f[start:rows+1])
            x=np.empty((*p.shape[:2],3))
            for i in range(len(edge)):
                arc3=np.r_[0,norm(np.diff(face[i],axis=0)).cumsum()]
                x[i]=stack(*[np.interp((u*cut)[i],arc3,axis) for axis in face[i].T])
            x[:,:,1]-=(14+6*(1-v))*np.sin(np.pi*.67*u)
            x[:,:,2]+=5*u-flare
            x[:,:,0]+=sign*6*u
            trim='port' if self.vest else ['lapel','denim','bark','port'][self.i]
            lapel=n.add('lapel'+side,txt+'驳头面',p,x,-sign,cloth=trim,flip=sign<0)
            n.join(txt+'驳口',edge,lapel[:,0])
            n.pin(lapel[0,-1])
            if self.vest or self.quer or self.i in (0,3):
                # Away from the pressed edge the facing must roll toward
                # the viewer before it lies over its underlying panel.
                for row,ids in enumerate(lapel):
                    lift=np.array([0.,-1.,0.])
                    for col in range(1,len(ids)):
                        face_idx=f[start+row,min(col,f.shape[1]-1)]
                        t=col/(len(ids)-1)
                        h=((5.5+13*np.sin(t*2.3)) if self.i==0 else (3.5+7.5*np.sin(t*2.3)))*(1.-.43*row/(len(lapel)-1))
                        n.detail.setdefault('spacers',[]).append((ids[col],face_idx,lift,h))
                n.pin(lapel[len(lapel)//2,-1])
        if collars:n.join('领座后中',collars[0][:,-1],collars[1][:,-1])
    def evening_skirts(self):
        """Waist straps in front, two mobile tails and a true back vent."""
        n,b=self.n,self.b
        bridge=6
        height=self.bottom
        sides=[]
        for sign,side,txt in legs:
            edges=[self.front[side][-1],self.back[side][-1]]
            (P,F),(Q,B)=map(self.attachment,edges)
            w=length(Q)
            r=n.steps(height-505)
            u,v=grid(self.c,r)
            z=height-v*(height-503-37*u**2)
            turn=1.5*sign*np.sin(u*np.pi)
            angle=u*(np.pi/2-.30*smooth((v-.16)/.84))
            rx=lerp(abs(B[-1,0]),164.,smooth(v/.37))+13*v
            ry=lerp(B[0,1],148.,smooth(v/.37))+16*v
            vent=13*smooth((v-.23)/.77)
            guide=stack(sign*(rx*np.sin(angle)+vent*(1-u)),ry*np.cos(angle)+6+turn,z)
            t=smooth(v/.32)
            X=lerp(B,guide,t[:,:,None])
            X[:,:,2]=z
            endWidth=arc(np.zeros(len(v)),angle[:,-1],rx[:,0],ry[:,0])[:,None]
            width=lerp(w,246.+4*v,smooth(v/.43))
            q=stack(width*u,(height-z)*1.017)
            tail=n.add('tail'+side,txt+'后燕尾',q,X,sign,flip=sign>0)
            n.join(txt+'后腰缝',edges[1],tail[0])
            n.mark('燕尾折线',tail[bridge:,2],'vent')
            sides.append(tail)
            u,v=grid(self.c,bridge)
            track=X[:bridge+1,-1]
            dist=np.r_[0,norm(np.diff(track,axis=0)).cumsum()]
            target=F[None,:,:]+stack(sign*12*u,-13*(1-u),-55.-(height-track[-1,2]-55)*u**1.85)
            x=lerp(F,target,v[:,:,None])
            x+=(track-x[:,-1])[:,None,:]*u[:,:,None]**2
            p=stack(u*(length(P)+12*v),lerp(54*v,dist[:,None],u**1.85))
            waist=n.add('waistFront'+side,txt+'前腰横片',p,x,-sign,flip=sign<0)
            n.join(txt+'前腰缝',edges[0],waist[0])
            n.join(txt+'腰侧接尾',waist[:,-1],tail[:bridge+1,-1])
        n.join('后中开衩止点以上',sides[0][:bridge+1,0],sides[1][:bridge+1,0])
    def long_skirts(self):
        n,b=self.n,self.b
        sides=[]
        height=self.bottom
        r=n.steps(height-402)
        u,v=grid(self.c,r)
        for sign,side,txt in legs:
            for rear in (False,True):
                edge=(self.back if rear else self.front)[side][-1]
                P,B=self.attachment(edge)
                z=height-v*(height-(304+112*u**2 if rear else 417+221*(1-u)**2))
                rx=abs(B[-1,0])+117*v+24*(1-np.exp(-6*v))
                ry=125.+79*v+18*(1.-np.exp(-6*v))
                angle0=0. if rear else .43+.18*v
                t=lerp(angle0,np.pi/2,u)
                vent=16*smooth((v-.26)/.74)*(1-u) if rear else 0.
                wave=10*(v**1.45)*np.sin(u*np.pi*4)*np.sin(u*np.pi)
                Y=(1 if rear else -1)*(ry+wave)*np.cos(t)+21*v
                target=stack(sign*((rx+wave)*np.sin(t)+vent)+12*v*v,Y,z)
                X=lerp(B,target,smooth(v/.19)[:,:,None])
                X[:,:,2]=z
                w=length(P)
                end=arc(np.zeros(len(u)) if rear else angle0[:,0],np.full(len(u),np.pi/2),rx[:,0],ry[:,0])
                width=lerp(w,end[:,None],1.-np.exp(-11*v))+3*v
                p=stack(u*width,(height-z)*1.015)
                label='后' if rear else '前'
                skirt=n.add('skirt'+('Back' if rear else 'Front')+side,txt+label+'摆',p,X,sign if rear else -sign,flip=(sign>0)==rear)
                n.join(txt+label+'腰节',edge,skirt[0])
                if rear:
                    n.join(txt+'摆侧缝',first[:,-1],skirt[:,-1])
                    sides.append(skirt)
                else:first=skirt
        end=round(.26*r)
        n.join('后衩上端',sides[0][:end+1,0],sides[1][:end+1,0])

def coat(b,vest=False):
    i=b.i
    item='vest' if vest else ['tailcoat','jacket','jacket','frock'][i]
    title='尖摆马甲' if vest else ['晚礼燕尾服','翻袖工装夹克','双排扣短夹克','长礼服'][i]
    n=Net(b,item,title,'suiting' if vest else ('denim' if i==1 else 'broadcloth'),
          'berry' if vest else ['navy','denim','ochre','berry'][i],14.)
    n.detail['midpoint_barriers']=True
    if i==3 and not vest:n.detail['orientation_checks']=('coatStand','under')
    if i==1:n.detail['strain_transfer']=True
    if i==1:n.detail['orientation_checks']=('frontYoke','rearYoke','coatLeaf','coatStand','under')
    block=Tailor(n)
    block.body()
    block.collar_and_revers()
    if not vest:
        for sh in legs:block.sleeve(*sh)
        if i==0:block.evening_skirts()
        if i==3:block.long_skirts()
    return true_seams(n.end())
