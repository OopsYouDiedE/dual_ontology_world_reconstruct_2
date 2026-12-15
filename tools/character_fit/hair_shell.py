"""Sculpt a combed volume from front, side and rear silhouettes.

The polar sections follow the scalp.  A recessed return at the temples and
nape forms the roots.  Scattered tips are solid curved sweeps.  Orthographic
projection takes place once in the rest pose, never in the viewer's camera.
"""
from math import sin, cos, pi, sqrt, exp
from random import Random
from pathlib import Path
import json
import numpy as np
from tailor import SIDES, TAU, mix, dense, lerp_curve, shade
from conform import REG, hair_guides

WORK=Path(__file__).resolve().parents[2]/'artifacts/figure_fit'
# Crown and jaw in assembled drawings, corrected for the isolated row's offsets.
# Left/right fringe endpoints, horizontal axis, top, half-width/height registration.
STRIPS={
    'detective':(63,492,285,151,518,544),
    'hale':(584,996,791,161,516,496),
    'quer':(1016,1596,1335,149,495,440),
    'lucian':(1615,2147,1896,140,471,452),
}
# Root path from left to right. Sideburns lie in front of the pinna;
# the lower loop behind the ear is pushed BACK, never into the cheek.
ANGLES=[-180,-148,-127,-114,-104,-94,-85,-78,-72,-67,-61,-54,-48,-38,-29,-20,
          -9,0,11,21,29,38,46,53,61,67,72,78,85,94,104,114,127,148,180]
ROOT={
 'detective':[.795,.81,.744,.65,.582,.551,.536,.52,.535,.452,.409,.37,.332,.297,.284,.276,
              .284,.293,.276,.254,.253,.27,.311,.376,.416,.453,.539,.519,.536,.551,.582,.65,.732,.81,.795],
 'hale':[.786,.796,.729,.65,.587,.542,.532,.55,.579,.525,.433,.325,.266,.24,.234,.235,
         .252,.272,.251,.232,.236,.239,.268,.326,.428,.503,.584,.55,.532,.542,.586,.65,.735,.796,.786],
 'quer':[.978,.945,.906,.868,.811,.709,.593,.554,.557,.524,.47,.422,.438,.47,.484,.465,
         .418,.352,.294,.286,.298,.341,.41,.475,.528,.594,.572,.566,.626,.713,.8,.87,.915,.953,.978],
 'lucian':[.965,.951,.883,.835,.761,.686,.634,.597,.61,.565,.511,.49,.466,.446,.46,.412,
           .321,.269,.253,.261,.266,.296,.362,.422,.499,.577,.611,.584,.599,.669,.764,.848,.914,.95,.965]
}
# y, artist-identified centre volume half-width on left/right, sagittal
# front (fringe), rear (nape), in units of the dressed head's height.
SECTIONS={
 'detective':[(0,.024,.025,.074,-.04),(.04,.191,.137,.275,.217),(.1,.266,.221,.39,.289),
  (.19,.336,.322,.478,.383),(.29,.38,.367,.478,.438),(.38,.39,.384,.422,.472),
  (.48,.356,.367,.341,.46),(.56,.323,.33,.233,.435),(.65,.288,.291,.145,.366),
  (.735,.241,.24,.008,.298),(.82,.207,.193,-.135,.24)],
 'hale':[(0,.022,.022,.04,-.01),(.06,.2,.192,.239,.208),(.14,.274,.278,.346,.312),
  (.24,.327,.326,.397,.388),(.35,.348,.349,.389,.426),(.44,.354,.351,.364,.439),
  (.52,.335,.336,.294,.415),(.60,.314,.321,.158,.394),(.74,.268,.254,.021,.341),(.82,.223,.207,-.13,.288)],
 'quer':[(0,.023,.021,.137,-.08),(.06,.224,.172,.332,.211),(.135,.305,.269,.445,.311),
  (.217,.372,.335,.492,.375),(.34,.445,.411,.506,.432),(.42,.459,.433,.474,.49),
  (.52,.502,.467,.313,.535),(.615,.517,.489,.197,.563),(.7,.491,.469,.097,.523),
  (.805,.418,.397,.019,.483),(.91,.318,.283,-.04,.354),(.994,.211,.17,-.13,.262)],
 'lucian':[(0,.02,.021,.126,-.09),(.06,.182,.166,.315,.229),(.14,.262,.247,.412,.312),
  (.221,.343,.331,.47,.393),(.328,.421,.388,.48,.453),(.442,.436,.435,.417,.477),
  (.523,.463,.476,.343,.519),(.593,.477,.461,.224,.521),(.7,.426,.434,.129,.481),
  (.805,.367,.37,-.005,.438),(.91,.292,.264,-.06,.334),(.99,.172,.192,-.153,.237)]
}

def ramp(a):
    t=min(1.,max(0.,a))
    return t*t*(3-2*t)


class Coiffure:
    def __init__(self,c,apex,bottom,profile):
        self.c=c
        self.key=k=c.key
        self.size=bottom-apex
        self.apex=apex
        self.profile=profile
        self.long=k in ('quer','lucian')
        self.crew=k=='hale'
        self.ink={'detective':'29201e','hale':'28211f','quer':'281e19','lucian':'4b3022'}[k]
        self.roots=dense(list(zip(ANGLES,ROOT[k])),4)
        self.outline=dense(SECTIONS[k],5)
        self.measured=hair_guides(c,1)
        self.rng=Random(421+len(k))
        self.rear=REG[k]['anchors']['lockRear']
        self.side=REG[k]['anchors']['lockSide']

    def sample(self,a,t):
        k=self.key
        ca,sa=cos(a),sin(a)
        # Uniform sampling in arc length across the shallow part at the vertex.
        angle=((a+pi)%TAU-pi)*180/pi
        h,=lerp_curve(self.roots,angle)
        s=.008+.992*t
        v=h*(s-.137*sin(pi*s))
        left,right,front,rear=lerp_curve(self.outline,v)
        fw,bw,rl,rr=lerp_curve(self.measured,v)
        w=right if sa>0 else left
        obs=rl if sa>0 else rr
        # Reject outlying spikes and the measurements of the face opening.
        w+=.48*min(.018,max(-.018,obs-w))
        rear+=.5*min(.022,max(-.022,bw-rear))
        if v<.33:
            front+=.36*min(.034,max(-.034,fw-front))
        front-=({'detective':.06,'hale':.029,'quer':.028,'lucian':.031}[k]
                *exp(-((v-.223)/.154)**2))
        off=.5*(front-rear)
        d=off+ca*(front+rear)*.5
        x=w*sa
        # The roots wrap around the ears instead of flattening against them.
        fall=ramp((v-.555)/.297)
        if self.long:
            d-=fall*.097*sa*sa
            x+=sa*fall*.025
        else:
            d-=fall*.072*sa*sa
        # A distinct spiral part for each style, with carved channels and
        # much broader ridges than the individual highlight lines.
        crest=(.0035 if self.crew else .017 if self.long else .01)
        phase=(17 if self.crew else 11 if self.long else 9)*a+1.9*sin(v*10+a*2)+4.8*v
        ridges=crest*(.79*sin(phase)+.265*sin(phase*2-.54)+.23*cos(19*a+v*16))
        lift=ramp(t/.19)
        x+=(ridges*sa+(.018 if k=='lucian' else -.023 if not self.crew else 0)*exp(-(v/.28)**2))*lift
        d+=ridges*ca*lift
        if self.crew:
            x+=.003*sin(a*49+v*22)*sa
            d+=.003*sin(a*49+v*22)*ca
        # Roll under at the part and down onto the temple.  The rear half
        # uses its own measured radius, so the same roll cannot repeat there.
        turn=ramp((t-.735)/.265)
        if ca>0:
            d-=(.065 if self.crew else .135)*turn*ca**2
            x*=1-turn*(.039 if self.crew else .093)*ca**.5
        else:
            d+=turn*.047*ca**2
        # Enforce radial clearance over the *fitted* head. Use a single
        # radial test, not independent clamps on x and depth.
        y=self.apex+v*self.size
        if y>self.c.portrait_top and v<.802:
            w,r,_,m=lerp_curve(self.profile,y)
            w,r,m=[value/self.size for value in (w,r,m)]
            slack=.008 if self.crew else .015
            rad=sqrt((x/(w+slack))**2+((d-m)/(r+slack))**2)
            if .01<rad<1:
                strength=ramp((v-.085)/.089)
                q=mix(1,1/rad,strength)
                x*=q
                d=m+q*(d-m)
        return x,v,d

    def point(self,u):
        x,y,d=u
        return x*self.size,self.apex+y*self.size,self.c.shift+d*self.size

    def cap(self):
        cols,levels=144,50
        azimuth=[(j/cols-.5)*TAU for j in range(cols)]
        patches=[[self.sample(a,i/levels) for a in azimuth] for i in range(levels+1)]
        # Minimise small jagged steps at silhouette transitions between views.
        arr=np.array(patches)
        for _ in range(2):
            arr[1:-1]+=.18*(arr[2:]+arr[:-2]-2*arr[1:-1])
        patches=arr.tolist()
        for step in (.25,.65,1.):
            row=[]
            for a,(x,y,d) in zip(azimuth,arr[-1]):
                recess=.136 if self.long else .064
                row.append((x-step*recess*sin(a),y+.008*sin(step*pi)-.038*step**2,
                            d-step*recess*cos(a)))
            patches.append(row)
        rows=[[self.point(p) for p in row] for row in patches]
        mesh=self.c.grid('Combed crown',self.ink,rows,True,False)
        mesh['drawing']='crown'
        self.c.crown_rows=len(rows)
        # Supply measured geometry to the material baker in the same units
        # as the four projection cameras.  This file is disposable.
        WORK.mkdir(parents=True,exist_ok=True)
        (WORK/(self.key+'.locks.json')).write_text(json.dumps(dict(
                key=self.key,points=np.round(patches,6).tolist(),front=STRIPS[self.key],
                side=self.side,back=self.rear,base=self.ink),separators=(',',':')),'utf8')
        center=np.mean(arr[0],axis=0)
        top=self.point((center[0],-.0005,center[2]))
        self.c.mesh('Whorl',self.ink,[top,*rows[0]],
                    [(0,i+1,(i+1)%cols+1) for i in range(cols)])

    def lock(self,control,normal=(0,0,1),shine=True):
        """One flattened blade following a hand-traced 3D arc, with a sharp tip.

        Project the desired outward direction onto the moving normal plane.
        Unlike a ring loft, the widest part can turn through a full curl.
        """
        path=np.asarray(dense(control,5))
        tang=np.gradient(path[:,:3],axis=0)
        norm=lambda a:a/np.maximum(np.linalg.norm(a,axis=1,keepdims=True),1.e-8)
        t=norm(tang)
        out=np.tile(normal,(len(path),1)).astype(float)
        w=norm(np.cross(t,out))
        for j in range(1,len(w)):
            if w[j]@w[j-1]<0:w[j]*=-1
        v=norm(np.cross(w,t))
        r=np.maximum(.00065,path[:,3:4])
        anchors=path[:,:3]
        rows=[]
        for i,p in enumerate(anchors):
            row=[]
            for j in range(8):
                a=j*TAU/8
                q=p+r[i,0]*(sin(a)*w[i]+.59*cos(a)*v[i])
                row.append(self.point(q))
            rows.append(row)
        self.c.grid('Swept lock',self.ink,rows,True,True)
        if not shine or r.max()<.014:return
        # Sparse, tapered highlights rotate with the lock. Never an alpha quad.
        pts=[]
        for j in range(1,len(path)-2,2):
            q=anchors[j]+r[j,0]*(.57*v[j]-.19*w[j])
            pts.append((*self.point(q),.045+min(.55,r[j,0]*7)*sin(pi*j/len(path))**2))
        if len(pts)>2:
            self.c.line('Dry highlight','a46f43' if self.key=='lucian' else '694837',pts,n=4,sub=1)

    def curls(self):
        # Sweeping forelock on the part, asymmetric split tips traced from
        # the front and the isolated side studies. Controls are in head lengths.
        poet=self.key=='lucian'
        if poet:
            self.lock([(.09,.16,.32,.045),(.054,.063,.352,.054),(-.089,.1,.432,.053),
                       (-.135,.226,.459,.037),(-.101,.344,.443,.016),(-.126,.413,.412,.008),(-.198,.425,.375,.0008)])
            self.lock([(.19,.24,.331,.032),(.275,.291,.391,.034),(.24,.41,.359,.028),
                       (.268,.486,.304,.012),(.325,.522,.234,.001)])
        else:
            self.lock([(.025,.232,.39,.041),(-.069,.329,.456,.035),(-.161,.441,.418,.016),
                       (-.231,.478,.351,.008),(-.275,.465,.304,.0008)])
            self.lock([(-.013,.25,.403,.018),(-.062,.413,.411,.012),(-.126,.493,.36,.006),
                       (-.199,.48,.31,.001)],shine=False)
        def turn(s,pts,plane,fade=0.):
            factor=(.9 if poet else 1.)*(1.0 if s==-1 else .966)
            self.lock([(s*x*factor,y+fade*sin(j*1.55),d,r) for j,(x,y,d,r) in enumerate(pts)],
                      (plane[0]*s,0,plane[1]))
        for s in SIDES:
            # Each profile alternates concave and convex sections at a
            # different phase. Front edge leaves the ear and jaw readable.
            f=.021 if s==1 else -.013
            turn(s,[(.218,.184,.309,.031),(.35,.292,.26,.049),(.451,.357,.168,.031),
                    (.532,.334,.115,.014),(.53,.28,.086,.005),(.486,.264,.068,.001)],(.23,1),f)
            turn(s,[(.255,.286,.259,.058),(.316,.405,.292,.062),(.452,.486,.226,.065),
                    (.559,.52,.147,.031),(.626,.609,.102,.013),(.602,.69,.074,.006),(.554,.706,.053,.001)],(.54,1),-f)
            turn(s,[(.365,.425,.152,.035),(.445,.517,.126,.069),(.524,.595,.077,.054),
                    (.513,.695,.021,.043),(.453,.757,.048,.018),(.467,.79,.06,.001)],(.64,1),f*1.32)
            turn(s,[(.362,.54,.104,.051),(.391,.601,.11,.04),(.386,.675,.076,.031),
                    (.325,.731,.023,.014),(.315,.787,.051,.007),(.341,.811,.063,.001)],(.58,1),f)
            turn(s,[(.277,.435,.166,.023),(.295,.52,.152,.025),(.305,.621,.125,.013),
                    (.271,.68,.096,.004),(.244,.662,.121,.001)],(.78,1),f*.52)
            turn(s,[(.286,.716,-.184,.049),(.357,.793,-.133,.062),(.35,.867,-.113,.047),
                    (.383,.917,-.132,.024),(.444,.912,-.165,.009),(.459,.86,-.17,.001)],(.66,1),f)
            turn(s,[(.195,.796,-.204,.06),(.228,.899,-.179,.073),(.282,.948,-.156,.031),
                    (.349,.931,-.198,.013),(.351,.886,-.221,.001)],(.79,1),-f)
            # Bent side curls above and behind the ear. The open centre of
            # the lower wave encloses the mastoid, not the neck silhouette.
            turn(s,[(.386,.342,.18,.047),(.458,.401,.085,.072),(.486,.424,-.057,.065),
                    (.467,.486,-.174,.058),(.453,.594,-.222,.06),(.448,.688,-.173,.036),
                    (.412,.716,-.08,.014),(.393,.688,-.037,.001)],(1,.1),f)
            turn(s,[(.35,.54,-.24,.063),(.435,.657,-.175,.091),(.404,.743,-.089,.052),
                    (.36,.771,-.02,.024),(.326,.744,.006,.001)],(1,.18),f)
            turn(s,[(.282,.625,-.275,.09),(.341,.759,-.187,.085),(.31,.826,-.081,.045),
                    (.266,.841,-.048,.024),(.254,.891,-.061,.003)],(1,.2),-f)
            # Fine contour arcs, one leaf turns up while its neighbour falls.
            turn(s,[(.34,.345,.124,.012),(.482,.424,.182,.009),(.568,.44,.159,.006),
                    (.61,.389,.146,.003),(.589,.352,.132,.0007)],(.32,1),-f*1.7)
            turn(s,[(.427,.544,-.037,.016),(.552,.604,-.071,.016),(.634,.646,-.111,.008),
                    (.665,.621,-.168,.004),(.641,.571,-.182,.0005)],(.12,1),f*1.8)
            turn(s,[(.334,.765,-.221,.011),(.418,.807,-.151,.012),(.469,.774,-.128,.008),
                    (.482,.734,-.116,.0006)],(.55,1),-f)
        # Asymmetric nape, different lengths and split directions. Make a
        # recessed solid underlayer so there is no "window" through the bob.
        self.c.loft('Roots',self.ink,[(self.apex+y*self.size,w*self.size,h*self.size,0,self.c.shift+d*self.size)
          for y,w,h,d in [(.528,.323,.184,-.224),(.662,.394,.196,-.228),
                           (.795,.361,.182,-.201),(.879,.285,.141,-.18),(.966,.182,.102,-.186)]],n=40,sub=3)
        for j in range(13):
            a=pi-1.35+j*.225
            s=1 if j%3==0 else -1
            f=self.rng.uniform(-.032,.032)
            pts=[]
            for h,w,d,rad,shift in [(.405,.376,.424,.047,0),(.562,.475,.537,.076,.092),
                         (.694,.464,.535,.072,.181),(.78,.405,.481,.072,.09),
                         (.854,.357,.425,.055,-.078),(.932,.266,.354,.038,-.103),
                         (.97,.255,.334,.023,.045),(.981,.29,.331,.012,.223),(.942,.304,.337,.001,.31)]:
                b=a+shift*s
                y=h-(.092 if not poet else .072)*abs(sin(a))**2+f
                pts.append((sin(b)*w,y,cos(b)*d-.014,rad))
            self.lock(pts,(sin(a),0,cos(a)),j%3!=0)
        for s in SIDES:
            turn(s,[(.234,.429,-.349,.029),(.293,.485,-.424,.05),(.314,.506,-.498,.033),
                 (.312,.472,-.584,.019),(.312,.393,-.598,.007),(.278,.366,-.561,.001)],(1,-.35),f)
            turn(s,[(.184,.51,-.355,.051),(.234,.572,-.496,.048),(.227,.587,-.557,.036),
                 (.235,.676,-.654,.021),(.228,.719,-.598,.008),(.194,.688,-.561,.001)],(1,-.18),-f)

    def locks(self):
        if self.long:
            self.curls()
            return
        rng=self.rng
        if self.crew:
            # Short clumps vary in length, rake, and height. They break the
            # silhouette on top and at both temples, not a repeated sawtooth.
            for i in range(70):
                a=i*2.4
                t=rng.uniform(.14,.79)
                x,y,d=self.sample(a,t)
                q=rng.uniform(.018,.059)
                u=rng.uniform(-.03,.017)
                ca,sa=cos(a),sin(a)
                self.lock([(x-.011*sa,y+.013,d-.014*ca,.011),(x,y,d,.022),
                          (x+.021*sa+u,y-q,d+.024*ca-.013,.001)],(sa,.12,ca),False)
            for i in range(24):
                a=rng.uniform(-1.31,1.31)
                x,y,d=self.sample(a,.982)
                self.lock([(x-.01,y-.045,d+.008,.008),(x,y,d+.009,.014),
                      (x+rng.uniform(-.021,.012),y+rng.uniform(.002,.026),d-.007,.0008)],
                      (sin(a),0,cos(a)),False)
        else:
            # Tuck the sweep into the skull cap. The former wide curl was
            # suspended in front of the temple on the three-quarter view.
            self.lock([(.142,.219,.311,.012),(.093,.068,.234,.019),(-.057,.053,.209,.023),
                       (-.219,.138,.214,.024),(-.327,.248,.187,.020),(-.363,.312,.164,.009),
                       (-.341,.342,.181,.001)])
            self.lock([(-.128,.125,.238,.016),(-.235,.172,.201,.024),(-.321,.258,.18,.016),
                       (-.39,.278,.125,.008),(-.407,.228,.143,.001)])
            self.lock([(.167,.188,.245,.012),(.182,.09,.195,.021),(.242,.139,.219,.017),
                       (.318,.24,.139,.018),(.341,.279,.075,.001)])
            # Parting follows the measured scalp, from the crown down to
            # the hairline. Alternate tiny skin and umber strokes at its lip.
            pl=[]
            for i in range(19):
                t=i/18
                a=.98-.537*t
                x,y,d=self.sample(a,.364+.592*t)
                pl.append((*self.point((x+.006*sin(a),y,d+.008*cos(a))),
                           .032+.42*sin(pi*t)**.71))
            self.c.line('Parting','efbc87',pl,n=6,sub=2)
        for s in SIDES:
            if self.crew:
                self.lock([(s*.31,.403,.14,.023),(s*.317,.507,.129,.026),
                     (s*.305,.592,.081,.012),(s*.284,.623,.079,.001)],(s,0,.43))
            else:
                self.lock([(s*.294,.355,.128,.021),(s*.285,.438,.104,.016),
                     (s*.269,.509,.061,.008),(s*.279,.54,.034,.001)],(s,0,.5))
            for j in range(4):
                a=s*(1.98+.29*j)
                pts=[(*self.sample(a,u),rad) for u,rad in [(.83,.017),(.953,.023),(.98,.015)]]
                x,y,d,r=pts[-1]
                pts.append((x-s*.023,y+rng.uniform(.052,.083),d-.017,.001))
                self.lock(pts,(sin(a),0,cos(a)),False)

    def build(self):
        self.c.show('1234','Hair')
        self.c.hair=self.ink
        self.cap()
        self.locks()


def lay_fringe(c,apex,bottom,profile):
    Coiffure(c,apex,bottom,profile).build()
