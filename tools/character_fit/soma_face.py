"""Register a complete SOMA-X head to the bald plates in its native mesh.

Only the identity labels are discrete. A smooth displacement field acts on
both sides of each eye, the jaw, and the neck, including hidden mouth faces.
"""
import numpy as np
from conform import REG
from soma_fit import smooth,blend,opposed
from views import targets

# Dressed heights and scalp / eye / tip / mouth / chin marks on assembly.png.
MARKS={
    'detective':(241.5,28,173,236,268,321,8.10,.863),
    'hale':(664,29,165,213,241,310,8.38,.866),
    'quer':(1109,33,175,230,260,311,8.04,.862),
    'lucian':(1541,28,158,211,246,307,8.47,.858)
}
# Distinct apertures, specified relative to the bald head.
# Half pupil separation, half socket width, upper-lid lift, outer-corner lift.
EYES={'detective':(.139,.066,.0178,.003),'hale':(.154,.073,.018,.006),
      'quer':(.157,.076,.026,.011),'lucian':(.158,.077,.0240,.0046)}
GAINS={'detective':(.92,.96,.93),'hale':(1.08,1.02,1.07),
       'quer':(.97,.98,.98),'lucian':(.98,1.,.96)}
SAMPLE=np.linspace(.032,.985,92)


def marks(c):
    if c.key in MARKS:
        cx,top,eye,tip,lip,chin,ratio,portion=MARKS[c.key]
        total=(c.foot-c.top)/ratio
        h=total*portion
        c.portrait_unit=h/(chin-top)
        c.portrait_top=c.top+total-h
        c.portrait_chin=c.top+total
        c.portrait_eye=c.portrait_top+(eye-top)*c.portrait_unit
        c.portrait_width=(100 if c.solid else 96)*c.portrait_unit
        target=(np.array([top,eye,tip,lip,chin])-top)/(chin-top)
    else:
        c.portrait_top=c.top+(.145 if c.key!='elder' else .15)*c.h
        c.portrait_chin=c.chin
        c.portrait_eye=c.eye
        c.portrait_width=c.head*.94
        h=c.chin-c.portrait_top
        target=np.array([0,(c.eye-c.portrait_top)/h,.69,.806,1.])
    c.face_height=h
    c.face_marks=target


def regions(b):
    # Anatomical labels are evaluated ONCE on the common reference mesh,
    # prior to all character deformations. They are only material/fit masks.
    x,h,d=b.data['reference'].T
    ax=np.abs(x)
    pinna=((ax>65)&(h>1584)&(h<1658)&(d<49)&(d>2))
    ear=pinna&(((h-1623)/35)**2+((d-24)/23)**2<1.11)
    neck_line=np.interp(d,[-63,-39,-25,14,36,59,80,94,167],
                        [1612,1588,1572,1565,1559,1536,1523,1513,1510])
    b.ear=ear|ear[b.mirror]
    b.head=(h>neck_line)|b.ear
    b.head|=b.head[b.mirror]
    b.sock=np.isin(np.arange(len(x)),b.data['eyes'])
    b.oral=np.isin(np.arange(len(x)),b.data['mouth'])
    b.head[b.oral|b.sock]=True
    b.cranium=b.head&~(b.ear|b.oral|b.sock)


def measure(c,body,profile=True):
    """Normalized native space with +d forward. Preserve all asymmetry in
    the artwork but center the rest mesh exactly on the body's sagittal plane.
    """
    v=body.raw
    x,h,d=v.T
    head_height=h.max()-h[51]
    root_depth=.5*(d[17]+d[5])
    x=x/head_height
    y=(h.max()-h)/head_height
    d=(d-root_depth)/head_height
    e=.5*(y[5032]+y[5138])
    seam=.5*(y[12]+y[4551])
    times=[0,e,y[4512],seam,1.,1.31]
    end=[*c.face_marks,1.31]
    # Fade vertical changes out before the concha. No pinching where the
    # inner bag, eye socket, and lips lie on the same horizontal section.
    dy=np.interp(y,times,np.subtract(end,times))
    y+=dy*(.44+.56*smooth((d+.07)/.26))
    fwd=smooth((d+.02)/.30)
    sx,sd,sj=GAINS.get(c.key,(c.portrait_width/c.face_height/.338,1.,1.))
    x*=sx+(sj-sx)*smooth((y-.565)/.23)
    d*=sd
    # Compensate for the longer lower face drawn in oblique views. Posterior
    # landmarks are protected from anterior corrections by a smooth falloff.
    if profile and c.key in REG:
        goal=targets(REG[c.key],c.face_marks[1:])[2][0][0]
        pins=[40,4512,4518,4526]
        times=np.r_[0,.305,y[pins],1.13]
        residual=-goal-d[pins]
        residual[-1]=-(targets(REG[c.key],np.array([.956]))[2][0][0][0])-d[pins[-1]]
        val=np.r_[0.,0.,np.clip(residual,-.091,.069),0.]
        residual=sum(np.interp(y+t,times,val) for t in np.linspace(-.044,.044,9))/9
        d+=fwd*(.72*np.exp(-(x/.135)**2)+.28)*residual*.73
    # Slightly flatten the upper and lower lids while retaining orbit depth.
    width,half,lift,bias=EYES.get(c.key,(.143,.063,.022,.004))
    old=abs(x[5032])
    gaze=.5*(y[5032]+y[5138])
    u=np.abs(x)-old
    orbit=np.exp(-((u/.115)**4+((y-gaze)/.068)**4))*smooth((d-.08)/.15)
    shift=(width-old)+(np.clip(half/.052-1.,-.05,.29))*u
    x+=np.sign(x)*orbit*shift
    y+=orbit*((c.face_marks[1]-gaze)+(.5*(y[5138]+y[5032])-y)*(1-np.clip(lift/.022,.70,1.22))-bias*u/.07)
    return np.stack((x,y,d),1)


def field(q):
    """Broad symmetric basis. Independent front, temple, rear coefficients.

    The displacement gradient is shared by neighbouring loops. Interior
    landmarks never move independently from the surface over them.
    """
    x,f,d=q.T
    h=np.linspace(.04,1.,15)
    t=np.exp(-((f[:,None]-h)/.092)**2)
    t/=np.maximum(t.sum(1)[:,None],1.)
    w=smooth((d+.16)/.5)
    nose=np.exp(-(x/.096)**2)*smooth((d-.02)/.25)
    rear=smooth(-d/.36)
    lateral=np.stack((x/.29,x/.29*(w-.35)),axis=-1)
    sagittal=np.stack((w*(1-nose),nose,rear,(1-w)*(1-rear)),axis=-1)
    return [(t[:,:,None]*a[:,None,:]).reshape(len(x),-1) for a in (lateral,sagittal)]


def sections(b,q):
    edges=np.concatenate([b.f[:,[j,(j+1)%4]] for j in range(4)])
    edges=edges[b.cranium[edges].all(1)]
    edges=np.unique(np.sort(edges,axis=1),axis=0)
    ids=[]
    spans=[]
    y=q[:,1]
    for t in SAMPLE:
        e=edges[(y[edges[:,0]]>t)!=(y[edges[:,1]]>t)]
        if not len(e):
            continue
        u,v=e.T
        ids.append(t)
        spans.append((u,v,((t-y[u])/(y[v]-y[u]))[:,None]))
    return np.array(ids),spans


def project(c,b,q,active=range(6),ridge_weight=.56):
    """Robust orthographic support solve in a shared, low-frequency basis."""
    if c.key not in REG:
        return q
    plate=REG[c.key]
    f,cut=sections(b,q)
    obs=targets(plate,f)
    angles=np.radians([v['angle'] for v in plate['views']])
    rot=np.array([np.cos(angles),-np.sin(angles)])
    wts=[w if i in active else 0. for i,w in enumerate([1.,.45,1.2,.14,.21,.40])]
    exp_x,exp_d=field(q)
    base=q.copy()
    total=np.zeros(exp_x.shape[1]+exp_d.shape[1])
    pts=np.array([40,4512,4518,4526])
    n=exp_x.shape[1]
    for _ in range(4):
        a,beta,weight=[],[],[]
        for j,(i0,i1,t) in enumerate(cut):
            slice0=q[i0]*(1-t)+q[i1]*t
            p=slice0[:,[0,2]]@rot
            for direction,num in enumerate([p.argmin(axis=0),p.argmax(axis=0)]):
                for k,r in enumerate(num):
                    target,confidence=obs[k][direction]
                    wt=wts[k]*confidence[j]
                    if not wt or (k in (3,4) and f[j]>.47):
                        continue
                    # The posterior edge of the jaw meets the neck. Never
                    # pull it away from the original neck to fit an occlusion.
                    if k==2 and direction==1 and f[j]>.59:
                        continue
                    error=target[j]-p[r,k]
                    ix,iy=i0[r],i1[r]
                    part=t[r,0]
                    xx=exp_x[ix]*(1-part)+exp_x[iy]*part
                    dd=exp_d[ix]*(1-part)+exp_d[iy]*part
                    a.append(np.concatenate((rot[0,k]*xx,rot[1,k]*dd)))
                    beta.append(error)
                    weight.append(wt/np.sqrt(1+(error/.031)**2))
        # Close the weakly observable gap over the ears with the width
        # measured between the painted face contours on the identity study.
        mask=b.cranium&(q[:,1]>.409)&(q[:,1]<.76)
        xx,yy,dd=q.T
        for k in np.linspace(.44,.73,17):
            band=mask&(abs(yy-k)<.023)&(xx>0)
            if not band.any():
                continue
            idx=np.argmax(np.where(band,xx,-1))
            dx=np.interp(k,[.44,.55,.66,.73],FACE_WIDTH[c.key])-xx[idx]
            a.append(np.r_[exp_x[idx],np.zeros(len(total)-n)])
            beta.append(dx)
            weight.append(.84)
        # Eye positions are constrained by the frontal drawing independently
        # of the upper cranium. De-emphasise the mouth expression.
        for idx in [5032,5138]:
            a.append(np.r_[exp_x[idx],np.zeros(len(total)-n)])
            beta.append(EYES[c.key][0]-q[idx,0])
            weight.append(8.)
        mat=np.asarray(a)
        w=np.asarray(weight)
        gram=(mat.T*w)@mat
        ridge=np.eye(len(total))*ridge_weight
        rhs=mat.T@(w*np.asarray(beta))-ridge@total
        step=np.linalg.solve(gram+ridge,rhs)
        total=np.clip(total+.68*step,-.058,.058)
        # No freedom to create single-vertex creases or invert polar caps.
        q[:,0]=base[:,0]+exp_x@total[:n]
        q[:,2]=base[:,2]+exp_d@total[n:]
    return q


FACE_WIDTH={
 'detective':[.298,.287,.26,.244],
 'hale':[.35,.335,.322,.317],
 'quer':[.331,.32,.3,.278],
 'lucian':[.319,.308,.287,.277]
}

DEFAULT_RIDGE=.028


def join(b,active=range(6),ridge_weight=None):
    c=b.c
    regions(b)
    prior=measure(c,b,profile=2 in active)
    q=project(c,b,prior.copy(),active,DEFAULT_RIDGE if ridge_weight is None else ridge_weight)
    if c.key in MARKS:
        # Temper only the residual from silhouette registration. Restore the
        # native transition around the zygoma, occiput and mandible without
        # moving the eye anchors, tip of the nose or the neck column.
        x,y,z=prior.T
        side=smooth((abs(x)-.12)/.15)
        cheek=smooth((y-.39)/.23)*smooth((1.015-y)/.126)
        pull=.052+.17*side*cheek+.13*smooth((-z-.01)/.24)*smooth((y-.31)/.23)
        pull*=smooth((y-.08)/.29)*(1.-smooth((z-.16)/.09)*smooth((.23-abs(x))/.07))
        q=blend(q,prior,pull)
        # A forward-scooping profile in the broad-jawed study overstated
        # the chin projection. Ease the pad back relative to the lips.
        if c.key=='hale':
            q[:,2]-=.030*smooth((q[:,1]-.785)/.165)*smooth((q[:,2]-.176)/.208)
        elif c.key=='lucian':
            q[:,2]-=.009*smooth((q[:,1]-.786)/.147)*smooth((q[:,2]-.161)/.182)
    if c.key=='detective':
        # Register the outer helix to the frontal drawing without letting
        # the ear participate in the free cranial support solve. Use a
        # smooth neighbourhood through the root to preserve connectivity.
        x,y,z=q.T
        near=smooth((np.abs(x)-.245)/.087)*smooth((.048-z)/.051)*smooth((z+.244)/.073)
        near*=smooth((y-.353)/.093)*smooth((.782-y)/.093)
        pinna=smooth((np.abs(b.data['reference'][:,0])-74.)/13)*smooth((y-.402)/.072)
        # Round the lower lobe and leave the root attached to the temple.
        change=.021*smooth((y-.402)/.096)+.025*smooth((y-.535)/.155)
        q[:,0]+=np.sign(x)*change*near
        q[:,0]-=np.sign(x)*.016*near*pinna*smooth((.534-y)/.062)
        q[:,1]-=.011*near*pinna*(1-smooth((y-.49)/.063))
        q[:,1]+=(.585-y)*.112*near
        # Across the bottom of the mandible the drawing retains a short
        # horizontal plane. Distribute that corner through the chin pad.
        chin=smooth((y-.88)/.114)*smooth((z-.119)/.124)*smooth((.148-abs(x))/.058)
        q[:,1]+=chin*(.010*smooth(abs(x)/.059)-.006*smooth((y-.981)/.045))
    elif c.key in MARKS:
        # Keep the helix out from behind the cheek in the frontal studies.
        # A tapered lateral offset is applied through the pinna root, with
        # the ear canal and the posterior vault outside its support.
        x,y,z=q.T
        root,dx,dy,pivot={'hale':(.285,.053,.030,.584),
                          'quer':(.267,.030,.011,.613),
                          'lucian':(.249,.038,.022,.572)}[c.key]
        factor=smooth((abs(x)-root)/.064)*smooth((.05-z)/.068)*smooth((z+.274)/.098)
        factor*=smooth((y-.326)/.104)*smooth((.786-y)/.113)
        lower=smooth((y-.377)/.199)
        taper=1.-.86*smooth((y-.568)/.144)
        q[:,0]+=np.sign(x)*dx*(.05+.95*lower)*factor*taper
        q[:,1]+=factor*(dy+.081*(pivot-y))
    from pinna import carve
    carve(b,q)
    # The original column of neck quads is never rebuilt. Normalize its
    # width and depth about its centreline, then fade to the clavicles.
    x,h,d=b.raw.T
    height=c.face_height
    upper=h.max()-h[51]
    t=(h.max()-h)/upper
    ref=b.data['reference']
    raw_neck=(abs(t-1.026)<.06)&(np.abs(x)<90)&(d<74)
    half=np.percentile(abs(x[raw_neck]),97)
    front,back=np.percentile(d[raw_neck],[97,3])
    dw=np.clip((c.neck+2)*b.mm/half,.56,1.15)
    rd=np.clip((c.neck*1.12+3)*b.mm/(.5*(front-back)),.59,1.14)
    nx=x*dw/b.mm
    nd=(d-.5*(front+back))*rd/b.mm+c.shift-3
    ny=np.interp(h,[b.guide['shoulder'],h[51],h.max()],[c.s,c.portrait_chin,c.portrait_top])
    throat=np.stack((nx,ny,nd),axis=1)
    # A broad transition spreads the change in scale over the nuchal line
    # and the sternocleidomastoid. It preserves the original jaw underside.
    ascend=smooth((h-b.guide['shoulder']-7)/(max(51,h[51]-b.guide['shoulder'])+6))
    ascend*=smooth((157-np.abs(x))/75.)
    front_w=smooth((d-54.)/45.)
    use_head=smooth((1.153-t+front_w*.064)/.318)
    use_head*=smooth((h-b.guide['shoulder']-4)/62)
    body=blend(b.neutral,throat,ascend)
    face=q*height+np.array([0,c.portrait_top,c.shift])
    b.verts=opposed(blend(body,face,use_head),b.mirror)
    from continuity import axilla
    axilla(b)
    b.local=(b.verts-np.array([0,c.portrait_top,c.shift]))/height
    # A measured support curve used by the hairstyle and frame, not a mesh.
    levels=np.linspace(0,.96,70)
    x,y,d=b.verts.T
    guide=[]
    for k in levels:
        keep=b.cranium&(abs(y-(c.portrait_top+k*height))<height*.026)
        if not keep.any():
            continue
        fw,back=d[keep].max(),d[keep].min()
        guide.append((c.portrait_top+k*height,abs(x[keep]).max(),(fw-back)*.5,0,.5*(fw+back)-c.shift))
    c.section_rows=np.asarray(guide)
    return b
