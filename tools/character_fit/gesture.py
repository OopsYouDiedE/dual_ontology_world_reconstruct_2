"""Transfer registered joint frames to SOMA and to separate tailored panels.

All operations use x lateral, y downward, d toward the front in atlas pixels.
One fitted endpoint shape is stored on the original mesh. There is no second
body, image impostor or per-view geometry.
"""
from math import sin,cos,atan2,pi
from pathlib import Path
import json
import numpy as np
from action_views import solve,PLATES,score
from soma_fit import smooth,blend

SLEEVE={'Sleeve','Cuff','White cuff','Cream sleeve cuff','Shirt cuff',
        'Rolled jacket sleeve','Rolled lining','Cuff shadow','Tee sleeve','Cotton sleeve','Cuff button'}
PANTS={'Split leg','Pressed trousers','Training shorts','Pinstripe','Turnup','Stocking'}


def unit(a):
    return a/max(1e-10,np.linalg.norm(a))


def axis_angle(a):
    v=np.array([a[2,1]-a[1,2],a[0,2]-a[2,0],a[1,0]-a[0,1]])
    return unit(v),atan2(np.linalg.norm(v),np.trace(a)-1)


def spin(axis,t):
    a,b,c=axis
    K=np.array([[0,-c,b],[c,0,-a],[-b,a,0.]])
    return np.eye(3)+sin(t)*K+(1-cos(t))*(K@K)


def turn(a,b):
    u,v=unit(a),unit(b)
    n=np.cross(u,v)
    return spin(unit(n),atan2(np.linalg.norm(n),u@v))


def frame(direction,normal):
    j=unit(direction)
    i=unit(np.cross(j,normal))
    return np.column_stack((i,j,np.cross(i,j)))


def soften(points,pivot,rotation,amount):
    """A continuously rotating frame keeps the convex elbow from collapsing."""
    axis,angle=axis_angle(rotation)
    d=points-pivot
    cosine=np.cos(angle*amount)[:,None]
    sine=np.sin(angle*amount)[:,None]
    return pivot+cosine*d+sine*np.cross(axis,d)+(1-cosine)*(d@axis)[:,None]*axis


def contact(v):
    return np.linalg.norm(v,axis=-1)


class Gesture:
    def __init__(self,c,views=range(4),free=True):
        self.c=c
        self.a,self.b,self.report=solve(c,views,free)
        a,b=self.a,self.b
        self.torso=turn(a['thorax']-a['hip'],b['thorax']-b['hip'])
        # Absorb the translation between the forward lean and a level gaze
        # in the spine. Never bend the face or the separate hair assembly.
        self.head=spin((1,0,0),{'detective':.07,'hale':-.024,'quer':0,'lucian':-.016}[c.key])
        base=np.array([0.,c.portrait_chin,c.shift])
        self.balance=self.skull(base)-((base-a['hip'])@self.torso.T+b['hip'])
        self.sides={}
        for side,s in [('L',1),('R',-1)]:
            for arm,keys in [(True,('shoulder','elbow','wrist','tip')),(False,('hip','knee','ankle'))]:
                src=[a[side+k] for k in keys]
                dst=[b[side+k] for k in keys]
                R1,R2=[turn(src[j+1]-src[j],dst[j+1]-dst[j]) for j in [0,1]]
                if arm:
                    R3=turn(src[3]-src[2],dst[3]-dst[2])
                    palm=np.array([-s*.74,.12,-.67])
                    if c.key=='hale' or (c.key=='lucian' and s<0):
                        normal=[0,-1,.06] if c.solid else [0,0,-1]
                        R3=frame(dst[3]-dst[2],normal)@frame(src[3]-src[2],palm).T
                        # Distribute pronation between lower arm and hand.
                        r=unit(dst[2]-dst[1])
                        u,v=[unit(n-r*(n@r)) for n in (R2@palm,R3@palm)]
                        torsion=atan2(np.cross(u,v)@r,u@v)
                    else:
                        torsion=0.
                else:
                    R3=spin([1,0,0],(.235 if s>0 else -.66) if c.key=='quer' else 0.)
                    torsion=0.
                self.sides[s,arm]=(src,dst,R1,R2,R3,torsion)
        # Ground both soles. Keep the raised foot on its own step.
        for side,s in [('L',1),('R',-1)]:
            src,dst,R1,R2,R3,_=self.sides[s,False]
            if c.key=='detective' and s==1:
                continue
            sole=c.foot-max((R3@np.array([0,40,d]))[1] for d in (-28,82))
            dst[2][1]=sole
            self.sides[s,False]=(src,dst,R1,turn(src[2]-src[1],dst[2]-dst[1]),R3,0.)
        actual=dict(b)
        actual['thorax']=self.trunk(a['thorax'][None])[0]
        self.report['joints']={k:v.round(4).tolist() for k,v in actual.items()}
        # Optional second pass. Camera updates never feed back into the
        # vertex deformation and are only valid for their exact joint fit.
        lenses=Path(__file__).with_name('motion_cameras.json')
        if free and tuple(views)==(0,1,2,3) and lenses.exists():
            adjustment=json.loads(lenses.read_text('utf8'))[c.key]
            if np.allclose(adjustment['anchor'],self.report['cameras'],atol=.0001):
                self.report['jointCameras']=self.report['cameras']
                self.report['cameras']=adjustment['cameras']
                self.report['registration']=adjustment['comparison']
        self.report.update(score(self.report,actual,c.key))
        self.report['name']={'hale':'承托','detective':'跨阶','quer':'快步','lucian':'抚胸'}[c.key]
        self.report['scale']=c.scale
        self.report['foot']=c.foot
        self.report['top']=c.top

    def trunk(self,p):
        q=(p-self.a['hip'])@self.torso.T+self.b['hip']
        # Carry head translation down the upper spine, through the collar
        # and across the clavicles. Preserve the fitted shoulder end points.
        x,y,d=p.T
        f=smooth((self.c.s+108-y)/157)*smooth((self.c.shoulder[0]+47-abs(x))/71)
        q+=f[:,None]*self.balance
        return blend(p,q,smooth((self.c.p+9-y)/123))

    def skull(self,p):
        return (p-self.a['crown'])@self.head.T+self.b['crown']

    def limb(self,p,s,arm,rigid=False):
        a,b,r1,r2,r3,spin_angle=self.sides[s,arm]
        if rigid:
            return (p-a[2])@r3.T+b[2]
        # Width of each blend zone follows the bending radius. Ends match
        # the fitted frames exactly, even when a sleeve spans the joint.
        c=self.c
        u=(p-a[1])@unit(a[2]-a[0])
        radius=(50 if c.solid else 42) if arm else 62
        f=smooth((u+radius)/(2*radius))
        q=soften((p-a[1])@r1.T+b[1],b[1],r2@r1.T,f)
        q+=(b[0]-b[1]-r1@(a[0]-a[1]))*np.clip(-u/np.linalg.norm(a[0]-a[1]),0,1)[:,None]
        q+=(b[2]-b[1]-r2@(a[2]-a[1]))*np.clip(u/np.linalg.norm(a[2]-a[1]),0,1)[:,None]
        if not arm:
            return blend(q,(p-a[2])@r3.T+b[2],smooth((p[:,1]-a[2][1]+55)/61))
        if spin_angle:
            w=smooth((u-4)/(np.linalg.norm(a[2]-a[1])-13))
            r=spin(unit(b[2]-b[1]),spin_angle)
            q=soften(q,b[2],r,w)
            r2=r@r2
        v=p[:,1]-a[2][1]
        hand=soften(q,b[2],r3@r2.T,smooth((v+24)/43))
        return blend(hand,(p-a[2])@r3.T+b[2],smooth((v+2)/25))

    def crease_relief(self,p,out):
        """Preserve the axillary fold and release the front of the flexed hip.

        Pressure is shared between the inner arm and chest wall. Diffuse
        through face neighbours only, never across the gap between surfaces.
        """
        from continuity import diffuse
        b,c=self.c.body,self.c
        x,y,d=p.T
        ax=np.abs(x)
        armpit=np.array([c.shoulder[0]-(0 if c.solid else 5),c.s+50,-3])
        distance=np.linalg.norm((np.column_stack((ax,y,d))-armpit)/[44,58,55],axis=1)
        weight=smooth((1.39-distance)/.96)
        room={'detective':(8,3),'hale':(12,11),'lucian':(10,3),'quer':(2,2)}[c.key]
        shift=(smooth((b.w-.35)/.56)-.54)*np.where(x>0,room[0],room[1])
        out[:,0]+=np.sign(x)*weight*shift
        diffuse(out,b.f,weight*.56,13)
        if c.key=='detective':
            hip=np.sqrt(((x-35)/58)**2+((y-c.p-26)/89)**2+((d-25)/70)**2)
            contact=smooth((1.37-hip)/.93)
            reach=smooth((y-c.p+20)/113)
            out[:,2]+=contact*(reach-.26)*14
            diffuse(out,b.f,contact*.61,12)
        return out

    def apply(self,ob,p,leg_side=None):
        c=self.c
        name,article=ob['panel'],ob['article']
        x,y,d=p.T
        side=leg_side or (1 if x.mean()>=0 else -1)
        out=self.trunk(p)
        if ob.get('anatomy'):
            b=c.body
            out=blend(out,self.skull(p),smooth((c.s-2-y)/max(18,c.s-c.portrait_chin-5)))
            for s in (1,-1):
                arm=np.minimum(1,b.w.astype(float)*1.04)*(s*x>0)
                leg=np.maximum(b.leg.astype(float),smooth((y-c.p+11)/67))*(1-b.w)
                inner=24-20*smooth((y-c.p-23)/47) if c.key=='detective' and s==1 else 24
                leg*=smooth((y-c.p+44)/74)*smooth(s*x/inner)
                for is_arm,w in [(False,leg),(True,arm)]:
                    mask=w>0
                    out[mask]=blend(out[mask],self.limb(p[mask],s,is_arm),w[mask])
            return self.crease_relief(p,out)
        if article in ('head','glasses','hair','eyes','muscles','lids'):
            return self.skull(p)
        if article in ('shoes','spats'):
            if name in ('Boot quarter','Welt','Spat','Spat apron') or (name=='Lace' and y.mean()<c.foot-54):
                return self.limb(p,side,False)
            return self.limb(p,side,False,True)
        if name in PANTS:
            if leg_side is None and ob in getattr(c,'leg_panels',{}):
                # The common centre seam follows the trunk. Transfer each
                # leg separately only after the continuous pattern forks.
                for sign in (-1,1):
                    mask=c.leg_panels[ob]==sign
                    out[mask]=self.apply(ob,p[mask],sign)
                if c.key in ('detective','quer'):
                    # Distribute leg rotation through the fork as a sheet.
                    # Only adjacent pattern points participate, even where
                    # the two legs pass very close to one another.
                    from clearance import relax
                    f=np.array([face.vertices[:] for face in ob.data.polygons])
                    belt=smooth((89-np.abs(y-c.p-21))/54)*smooth((78-np.abs(x-15))/47)
                    out=p+relax(out-p,f,.78*belt,14)
                    # Take up the excess length above the leading thigh.
                    # The short cut has fewer rows available to absorb it.
                    fork=smooth((116-abs(y-c.p-25))/63)*smooth((80-abs(x-15))/39)
                    high=c.key=='detective'
                    if high:
                        ease=.335 if name=='Training shorts' else .235
                        out+=(ease*fork)[:,None]*(p-out)
                    relax(out,f,.78*fork,33 if high else 9)
                return out
            q=self.limb(p,side,False)
            # A standing two-leg pattern transitions gradually to independent
            # pant legs. Keep the joined central seam at the crotch together.
            f=smooth((y-c.p+29)/98)*smooth((np.abs(x)+np.maximum(0,y-c.p-41))/38)
            if c.key=='detective' and side==1:
                f=smooth((y-c.p+61)/163)*smooth((x+np.maximum(0,y-c.p-39))/26)
            if c.key=='quer' and name=='Split leg':
                f=smooth((y-c.p+48)/134)*smooth((np.abs(x)+np.maximum(0,y-c.p-34))/25)
                # Hanging cloth does not rotate like a solid cylinder around
                # a knee. Feed the trailing folds towards the inseam. The
                # outside pleat still clears the forward knee and rear calf.
                fall=smooth((y-c.p-5)/229)
                inner=smooth((30-side*d)/100)
                fullness=smooth((y-c.p+1)/160)
                pleat=np.sin(.089*x+side*(.024*(y-c.p)+.018*d))
                q[:,2]-=side*inner*fullness*(28+17*fall)
                q[:,2]+=fullness*(6*pleat+2.1*np.sin(.19*x)-5)
                # Let the cloth lag behind the advancing thigh. The opposite
                # flare hangs closer to its ankle, freeing the back heel.
                if side>0:
                    q[:,2]-=fall*(15+12*(1-inner))
                    q[:,0]+=fall*(9+24*smooth((x-38)/104))
                    # Fabric must still rise over the forward patella. The
                    # diagonal pull is strongest on the inner front gore.
                    knee=np.exp(-((y-c.k-10)/87)**2)*smooth((d+6)/47)
                    q[:,2]+=27*knee*smooth((120-x)/74)
                    q[:,0]-=12*knee*smooth((114-x)/79)
                else:
                    q[:,0]+=fall*9
                    q[:,2]-=13*fall*smooth((8-d)/44)*smooth((117+x)/65)
                q[:,0]+=side*fall*(7+4*np.cos(.063*d+.031*y))
                q[:,1]+=fall*(6*np.sin(.087*x+side)-13*inner+15+6*side)
            return blend(out,q,f)
        if name in SLEEVE or (name in ('Button','Face') and abs(x.mean())>c.elbow[0] and y.mean()>c.e):
            q=self.limb(p,side,True)
            w=smooth((y-c.s+13)/49)
            if name in ('Rolled lining','Cuff shadow'):
                # Compress the inside of the elbow and rotate the return as one cuff.
                a,b,r1,r2,_,_=self.sides[side,True]
                q=soften((p-a[1])@r1.T+b[1],b[1],r2@r1.T,np.full_like(x,.52))
                w=np.ones_like(x)
            return blend(out,q,w)
        sewn=getattr(c,'sewn',{}).get(ob)
        if sewn is not None:
            for sign in (-1,1):
                mask=sign*sewn>0
                if mask.any():
                    out[mask]=blend(out[mask],self.limb(p[mask],sign,True),sign*sewn[mask])
            if c.key in ('hale','lucian') and np.any(sewn):
                # Ease the inside of the bent sleeve, away from the flank.
                # Keep both the sewn ring and the cuff attached.
                side=np.sign(x)
                spread=21 if c.key=='hale' else 10*(x>0)
                w=smooth((y-c.s-13)/32)*smooth((c.e+22-y)/53)
                w*=smooth((c.shoulder[0]+50-abs(x))/38)
                out[:,0]+=side*spread*w*np.abs(sewn)
                if c.key=='hale':
                    # Keep the rolled cuff in place. Release pressure on
                    # the side body where the elbow contacts the jacket.
                    close=np.exp(-((y-c.e+6)/33)**2)*smooth((abs(x)-54)/27)
                    out[:,0]-=side*close*6.5*(1-abs(sewn))
        if c.key=='detective' and article=='coat':
            # The leading thigh lifts the left front gore, not the back vent.
            # A crease starts near the bottom button and travels to the knee.
            front=smooth((d+3)/39)
            high=front*smooth((x+26)/35)
            fall=smooth((y-352)/296)
            knee=self.b['Lknee']
            # Walk the panel up the slope of the thigh, over the kneecap
            # and just past the patella. Back panels remain under gravity.
            seam=np.array([348,386,432,502,573,625,665])
            ry=np.interp(y,seam,[345,357,366,378,396,424,457])
            rz=np.interp(y,seam,[66,102,145,187,214,228,226])
            high*=smooth((y-337)/50)
            out[:,1]=out[:,1]*(1-high)+high*(ry+4*np.cos(.085*x)+.09*(x-knee[0]))
            out[:,2]+=high*(rz-64+7*np.sin(.083*y+.058*x))
            out[:,2]+=front*(1-high)*smooth((y-314)/114)*23
            out[:,2]-=smooth((-d-11)/43)*fall*24
            # Separate the two free edges below the final button.
            out[:,0]+=fall*front*np.where(x>=0,13,-19)*np.exp(-(x/48)**2)
        if c.key=='quer' and name.startswith('Scarf tail'):
            # Maintained row order of the woven strip gives an arc length
            # coordinate, so the taper stays sharp even at the free corner.
            t=np.repeat(np.linspace(0.,1.,len(p)//5),5)
            upper=name.endswith('1')
            out[:,0]-=(1 if upper else 2)*t*t
            out[:,1]-=t*(42 if upper else 29)+13*np.sin(2.65*np.pi*t)*t
            out[:,1]+=6*np.sin(2*np.pi*t)
            out[:,2]-=(58 if upper else 61)*t**2
            out[:,2]+=20*np.sin(np.pi*t)
        if c.key=='lucian' and article=='cape':
            f=smooth((-x+18)/120)*smooth((y-c.s+18)/88)
            out[:,1]-=27*f
            out[:,2]+=22*f
        if c.key=='hale' and article=='towel':
            out[:,2]+=12*smooth((y-371)/132)
        if c.key=='hale' and name in ('Cotton jersey','Tank top','Bib strap'):
            # The shoulder blades travel back as the hands turn upwards.
            # Carry the binding and loose straps with that motion.
            anchor=smooth((c.s+26-y)/54)*smooth((-d+9)/35)
            out[:,2]-=anchor*14.
            out[:,1]-=anchor*5.
        return out

    def add_key(self,ob):
        me=ob.data
        v=np.empty((len(me.vertices),3),'f')
        me.vertices.foreach_get('co',v.ravel())
        p=(v.astype(float)/self.c.scale)[:,[0,2,1]]*[1,-1,-1]+[0,self.c.foot,0]
        result=self.apply(ob,p)
        if ob.get('stitch_count'):
            from pattern import project
            result=project(ob,p,result)
        assert np.isfinite(result).all()
        q=((result[:,[0,2,1]]-[0,0,self.c.foot])*[1,-1,-1]*self.c.scale).astype('f')
        if me.shape_keys is None:
            ob.shape_key_add(name='Basis')
        k=ob.shape_key_add(name='Gesture')
        k.data.foreach_set('co',q.ravel())
        driver=k.driver_add('value').driver
        driver.type='AVERAGE'
        var=driver.variables.new()
        var.type='SINGLE_PROP'
        var.name='amount'
        var.targets[0].id=self.c.handle
        var.targets[0].data_path='["Gesture"]'


def install(c):
    if c.key not in PLATES:
        return
    c.handle['Gesture']=0.
    c.handle.id_properties_ui('Gesture').update(min=0.,max=1.,description='Registered pose endpoint')
    c.gesture=Gesture(c)
    for ob in c.parts:
        c.gesture.add_key(ob)
    print('Pose',c.key,c.gesture.report['before'],c.gesture.report['after'])
