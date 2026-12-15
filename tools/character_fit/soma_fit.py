"""Transport the original, connected SOMA-X body to the A-pose plates.

Everything in this module transforms positions. No index is inserted, cut,
remeshed, or welded. Native eyes/ears/bag/neck labels still denote the very
same vertices, so the UV, corrective fields and skin weights remain usable.
"""
from functools import lru_cache
from pathlib import Path
import numpy as np


@lru_cache(maxsize=1)
def source():
    with np.load(Path(__file__).with_name('soma_mid.npz')) as seed:
        return {name:seed[name] for name in seed.files}


def smooth(t):
    t=np.clip(t,0,1)
    return t*t*(3-2*t)


def blend(a,b,w):
    return a+(b-a)*w[...,None]


def across(t,anchors,target):
    """Smooth near section boundaries without overshooting narrow stations."""
    step=5.
    return sum(f*np.interp(t+d,anchors,target) for d,f in
               [(-step*2,.1),(-step,.2),(0,.4),(step,.2),(step*2,.1)])


def opposed(v,mirror):
    return .5*(v+v[mirror]*np.array([-1,1,1]))


class Body:
    def __init__(self,c):
        self.c=c
        data=self.data=source()
        self.index=list(data['cast']).index(c.key)
        self.f=data['quads'].astype(int)
        self.bones=list(map(str,data['bones']))
        self.joints=list(map(str,data['joints']))
        self.weights=data['weights']
        self.mirror=data['mirror'].astype(int)
        self.original=data['v'][self.index].astype(float)
        self.raw=opposed(self.original,self.mirror)
        self.mark=data['frames'][self.index,0,:,:3,3].astype(float)
        self.mm=c.scale*1000
        self.w=sum(self.weight(k) for k in ('Arm','ForeArm','Hand'))
        self.leg=sum(self.weight(k) for k in ('Leg','Shin','Foot','Toe'))
        self.hand=self.weight('Hand')
        self.foot=self.weight('Foot')+self.weight('Toe')
        from continuity import correct
        self.raw=opposed(correct(self),self.mirror)
        self.anchor={}
        self.neutral,self.guide=self.pose_body()
        self.verts=self.neutral.copy()

    def joint(self,k):
        a=self.mark[self.joints.index('Left'+k)]
        b=self.mark[self.joints.index('Right'+k)]
        return .5*(a+b*[-1,1,1])

    def weight(self,part):
        return self.weights[:,[n.startswith(('Left'+part,'Right'+part)) for n in self.bones]].sum(1)

    def pose_body(self):
        """Follow the long-bone axes, preserving the native cross sections.

        Do not scale an entire shoulder through the arm weights. The two
        frames are blended only in the anatomical transition around the
        clavicle and axilla. Hands and feet each use one affine transform.
        """
        c=self.c
        mm=self.mm
        x,h,d=self.raw.T
        side=np.where(x<0,-1.,1.)
        ax=np.abs(x)
        shoulder,elbow,wrist=[self.joint(k) for k in ('Arm','ForeArm','Hand')]
        hip,knee,ankle=[self.joint(k) for k in ('Leg','Shin','Foot')]
        crown=float(h.max())
        shoulder_y=shoulder[1]
        torso_h=shoulder_y-hip[1]
        # Sole, knee and hip. A shoe allowance raises the bare foot a little.
        foot=c.foot-(8 if c.solid or c.key=='quer' else 5)
        body_stations=[0,ankle[1],knee[1],hip[1],hip[1]+.39*torso_h,
                       hip[1]+.77*torso_h,shoulder_y,crown]
        heights=[foot,foot-34,c.k,c.p,c.mid,c.bust,c.s,c.portrait_top]
        yy=across(h,body_stations,heights)
        torso=(self.w<.075)&(ax<242)
        def percentile(a,level,quantile):
            ids=torso&(abs(h-level)<21)
            assert ids.any()
            return np.percentile(a[ids],quantile)
        seat,waist,chest=body_stations[3:6]
        middle=[seat,waist,chest]
        actual=np.array([percentile(ax,c0,98) for c0 in middle])
        request=np.array([c.seat,c.middle,c.chest])
        # A small local scale around the posed body. Retain pelvic width,
        # clavicular height and native bony landmarks.
        lateral=np.clip(request*mm/actual,.72,1.13)
        actual_depth=np.array([.5*(percentile(d,c0,98)-percentile(d,c0,2)) for c0 in middle])
        requested=np.array([49+.38*(c.seat-60),37+.45*(c.middle-42),44+.35*(c.chest-55)])
        depth=np.clip(requested*mm/actual_depth,.68,1.18)
        anchor=[seat,waist,chest,shoulder_y,shoulder_y+60]
        sx=across(h,anchor,[*lateral,c.shoulder[0]*mm/shoulder[0],.88])
        sd=across(h,anchor,[*depth,.83,.86])
        dz=across(h,anchor,[-3,0,1,-1,0])
        body=np.stack((x*sx/mm,yy,d*sd/mm+dz),axis=-1)
        src=[wrist,elbow,shoulder]
        target=np.array(c.armcurve(1)[::-1])
        # The wrist must survive the shirt cuff with its natural finger curl.
        upper=(shoulder[1]+elbow[1])*.5
        locus=np.interp(h,[p[1] for p in src],[p[0] for p in src])
        mask=(self.w>.95)&(abs(h-upper)<24)
        radius=np.percentile(abs(ax[mask]-locus[mask]),96)
        arm_scale=np.clip(c.bicep*mm/radius,.71,1.13)
        hand_scale=.93 if not c.solid else 1.02
        radial=across(h,[wrist[1]-26,wrist[1]+85,elbow[1],upper,shoulder_y],
                      [hand_scale,arm_scale*.98,arm_scale,arm_scale,.52*arm_scale+.48*sx.max()])
        arm=self.spine(src,target,h,ax,d,side,radial)
        # Repose the hand about the wrist, not the last sleeve section.
        stretch=1.02 if not c.solid else 1.03
        arc=(wrist[1]-h)/mm
        hand=np.stack((side*(c.wrist[0]+(ax-wrist[0])*hand_scale/mm+.213*arc),
                    c.wr+arc*stretch,11+(d-wrist[2])*hand_scale/mm),axis=-1)
        arm=blend(arm,hand,smooth((wrist[1]+20-h)/40))
        # Gentle pronation reveals the thumb in the low A pose. Use a single
        # rotation below the wrist and distribute twist across the forearm.
        twist=.73*smooth((elbow[1]-h)/(elbow[1]-wrist[1]))
        cs,sn=np.cos(twist),np.sin(twist)
        u=np.interp(h,[wrist[1],elbow[1]],target[:2,1])+.213*np.maximum(0,arc)
        z=np.interp(h,[wrist[1],elbow[1]],target[:2,2])
        dx=side*arm[:,0]-u
        dz=arm[:,2]-z
        arm[:,0]=side*(u+cs*dx-sn*dz)
        arm[:,2]=z+sn*dx+cs*dz
        body=blend(body,arm,self.w.astype(float))
        if c.key=='quer':
            # Let the rib cage retain its depth. The original torso-wide
            # depth scale flattened the front, especially below the axilla.
            x0,y0,d0=body.T
            support=smooth((d0-9)/28)*smooth((1-self.w)/.78)
            support*=np.exp(-((np.abs(x0)-27)/23)**2-((y0-c.bust-16)/30)**2)
            body[:,2]+=8.5*support
            body[:,1]-=5.0*support
        # Smooth leg envelopes taper into the hip only above the crotch.
        src=[ankle,knee,hip]
        target=np.array(c.legcurve(1)[::-1])
        thigh=hip[1]-.33*(hip[1]-knee[1])
        calf=knee[1]-.31*(knee[1]-ankle[1])
        def girth(level,goal):
            band=(self.leg>.9)&(abs(h-level)<31)
            radius=.5*np.ptp(np.percentile(ax[band],[2,98]))
            return np.clip(goal*mm/radius,.74,1.12)
        thigh_r=girth(thigh,c.thigh)
        calf_r=girth(calf,c.calf)
        radial=across(h,[ankle[1],calf,knee[1],thigh,hip[1]],
                      [.85,calf_r,.45*thigh_r+.55*calf_r,thigh_r,lateral[0]])
        leg=self.spine(src,target,h,ax,d,side,radial)
        # The plate ankle locates the top of a boot. The anatomical ankle
        # actually sits closer to the ground.
        leg[:,1]=yy
        # Foot length and inclination in the drawing are independent of shin length.
        sole_scale=(.92 if c.solid else .884)
        toes=np.stack((side*(c.ankle[0]+(ax-ankle[0])*sole_scale/mm),
                       foot-h*34/ankle[1],(d-ankle[2])*.84/mm),axis=1)
        leg=blend(leg,toes,smooth((ankle[1]+62-h)/75))
        influence=np.maximum(self.leg,smooth((hip[1]-h)/126))*(1-self.w)
        influence*=smooth((hip[1]+69-h)/125)*smooth(ax/80)
        body=blend(body,leg,influence)
        for s,l in [(1,'Left'),(-1,'Right')]:
            for names,curve in [(('Arm','ForeArm','Hand'),c.armcurve(s)),(('Leg','Shin','Foot'),c.legcurve(s))]:
                for k,(y,u,z) in zip(names,curve):
                    self.anchor[l+k]=np.array([u,foot-34 if k=='Foot' else y,z])
        return body,dict(shoulder=shoulder_y,hip=hip[1],ankle=ankle[1],sole=foot)

    def spine(self,src,target,h,x,d,s,scale):
        frame=np.array(src)
        times=frame[:,1]
        y,u,z=[across(h,times,column) for column in target.T]
        offx=x-across(h,times,frame[:,0])
        offz=d-across(h,times,frame[:,2])
        y+=np.maximum(0,times[0]-h)/self.mm-np.maximum(0,h-times[-1])/self.mm
        return np.stack((s*(u+offx*scale/self.mm),y,z+offz*scale/self.mm),axis=1)
