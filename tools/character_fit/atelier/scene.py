"""Fabric pigment, assembly and proof camera. Input units are millimetres."""
import hashlib, json, subprocess
from pathlib import Path
from PIL import Image, ImageDraw
import numpy as np
from body import work,root,out,names,stack,norm,unit
from net import boundary,half_edges,quads
from paper import layout

colors=dict(umber='57403a',umberDark='3c2c2c',stocking='3d3032',cream='f0d9b3',ivory='f8e6c6',
            navy='45465c',night='29283a',smoke='705e55',tan='b89774',russet='9a4129',wine='792e33',
            berry='663545',plum='50323c',port='422633',denim='465775',bib='343348',sepia='874c32',
            ochre='96723e',bark='694b2f',bronze='b58247',brass='e5bb75',leather='59392b',horn='372729',
            ecru='d8be9a',ink='2c2228',gold='d9a961',lapel='343247',jet='221e26',paper='ffeac5',
            oat='e8cba1',pewter='9a8667',aubergine='402737',auburn='654031',sand='ca9d68')

def paint(net,grain=True):
    import cv2
    w,h,chart,_=layout(net)
    scale=min(2000/w,2512/h)
    xy=chart*scale+24
    seed=int(hashlib.sha1((net.body.key+net.key).encode()).hexdigest()[:8],16)
    rng=np.random.default_rng(seed)
    im=np.zeros((2560,2048),np.uint8)+128
    def stroke(p,value,t=1):
        cv2.polylines(im,[np.int32(p*16)],False,int(value),max(1,round(t*scale)),cv2.LINE_AA,4)
    def dry(p,amount=60,radius=9):
        for a in rng.choice(len(p)-1,amount):
            r=rng.random()
            q=p[a]*(1-r)+p[a+1]*r
            q+=rng.normal(0,radius*scale,2)
            stroke(np.array([q,q+rng.uniform([2,-13],[6,1])*scale]),rng.integers(143,183),rng.uniform(.35,1.15))
    for panel in net.panels.values():
        p=xy[panel.g]
        h,w=panel.g.shape
        name=panel.key
        def path(coords):
            from scipy.ndimage import map_coordinates
            u,v=np.asarray(coords,float).T
            if name.endswith('R') and name.startswith(('frontLeg','rearLeg','sleeve','under')):
                # Keep the knee and elbow landmarks but vary the load direction.
                v=v+.044*np.sin(v*np.pi)*np.cos((2*u+.34)*np.pi)
                u=u+.057*np.sin(u*np.pi)*np.sin(v*13.-.7)
            return np.stack([map_coordinates(q,[v*(h-1),u*(w-1)],order=1,mode='nearest') for q in p.transpose(2,0,1)],axis=1)
        def fold(coords,weight=50):
            q=path(coords)
            for i in range(len(q)-1):
                stroke(q[i:i+2],128-weight*(1-i/(len(q)+1)),2.3*(1-i/(len(q)+1)))
        def wedge(coords,value=103):
            cv2.fillPoly(im,[np.int32(path(coords))],value,lineType=cv2.LINE_AA)
        def nib(coords,weight=74,size=2.,bright=False):
            q=path(coords)
            v=128+(1 if bright else -1)*weight
            for j in range(len(q)-1):
                t=1.-j/(len(q)-.4)
                stroke(q[j:j+2],128+(v-128)*(.5+.5*t),size*(.28+.72*t))
        def dust(coords,count=140,width=7,gain=1.):
            q=path(coords)
            for _ in range(count):
                j=rng.integers(0,len(q)-1)
                r=rng.uniform()
                o=q[j]*(1-r)+q[j+1]*r+rng.normal(0,width*scale,2)
                l=rng.uniform(.6,8.5)
                end=o+np.array([.4,-1])*l*scale
                stroke(np.array([o,end]),128.+rng.uniform(18.,78.)*gain,rng.uniform(.46,1.7))
        def welt(coords):
            nib(coords,72,2.1)
            q=path(coords)+np.array([0.,1.7*scale])
            stroke(q,159,.92)
        def stitches(coords,width=1.25,pitch=5.,color=177):
            q=path(coords)
            s=np.r_[0,norm(np.diff(q,axis=0)).cumsum()]
            t=np.arange(0,s[-1],pitch*scale)
            line=np.stack([np.interp(t,s,a) for a in q.T],1)
            for l,r in zip(line,line[1:]):stroke(np.stack((l,l*.33+r*.67)),color,width)
        short=net.key in ('shorts','tee')
        heavy=net.key in ('overalls','jacket','frock','tailcoat','cape')
        if name.startswith(('gore','skirtFront','skirtBack','tail')):
            left=.13 if name.endswith(('L','0','3')) else .20
            wedge([(.0,.01),(left,.03),(.075,.32),(.03,.79),(.035,1.),(.00,1.)],86)
            nib([(left,.005),(.122,.14),(.11,.26),(.06,.57)],63,2.18)
            nib([(.79,.02),(.885,.27),(.91,.5)],43,2.)
            nib([(.665,.96),(.595,.72),(.60,.54)],25,1.8,True)
            wedge([(.95,.994),(.83,.892),(.81,.71),(.96,.93)],111)
            welt([(.01,.982),(.45,.982),(.96,.982)])
            if net.key=='frock':
                strength=1.3 if name.endswith('R') and 'Front' in name else .64
                dust([(.155,.96),(.30,.88),(.16,.70)],570,18,strength)
                dust([(.06,.94),(.27,.99),(.75,.97)],280,11,strength)
            if net.key=='skirt':
                dust([(.015,.32),(.028,.63),(.06,.99)],87,7,.34)
                nib([(.40,0),(.38,.045),(.36,.13)],60,1.6)
        if name.startswith(('frontLeg','rearLeg')):
            if short:
                welt([(.02,.945),(.5,.954),(.98,.944)])
                nib([(.005,.6),(.14,.62),(.28,.74)],35,1.4)
            else:
                # Distinct front press line and diagonal stress strokes at the knee.
                knee=.52 if net.key=='overalls' else .55
                if name.startswith('front'):
                    nib([(.53,.04),(.50,.22),(.50,.43),(.52,knee-.025)],56,1.84)
                    nib([(.51,.61),(.53,.74),(.55,.88)],43,1.7)
                    nib([(.92,.024),(.78,.079),(.72,.12)],67,2.5)
                    stitches([(.91,.02),(.79,.08),(.71,.12)],1.,4.,144)
                nib([(.13,.605),(.32,.575),(.61,.54),(.78,.55)],61,2.65)
                nib([(.83,.922),(.57,.898),(.29,.86)],60,2.35)
                wedge([(.05,.983),(.54,.95),(.64,.92),(.28,.94)],74)
                nib([(.65,.92),(.90,.94),(.98,.98)],70,2.5)
                nib([(.57,.955),(.38,.97),(.24,.978)],40,2.4,True)
                if net.key=='overalls':
                    wedge([(.11,.49),(.19,.6),(.48,.61),(.26,.59)],99)
                    wedge([(.06,.97),(.1,.85),(.72,.81),(.36,.86),(.65,.92)],92)
                    nib([(.55,.808),(.24,.82),(.04,.86)],68,2.45)
                    dust([(.78,.47),(.41,.52),(.25,.61)],235 if name.endswith('L') else 110,22,.92)
                    dust([(.87,.86),(.45,.94),(.08,.96)],192 if name.endswith('R') else 162,24,.91)
                    stitches([(.94,.02),(.945,.33),(.93,.68),(.96,.979)],1.,6.,165)
        if name.startswith(('frontYoke','rearYoke')):
            if name=='frontYokeR':
                wedge([(.29,.005),(.93,.01),(.82,.26),(.62,.23),(.70,.31),(.48,.24)],195)
                dust([(.48,.20),(.83,.18),(.68,.31)],460,17,1.22)
            welt([(.005,.96),(.55,.96),(.985,.96)])
            stitches([(.01,.925),(.48,.925),(.98,.925)],1.,5.,178)
        if name.startswith(('frontL','frontR','rearL','rearR')) and not name.startswith(('frontLeg','rearLeg')):
            if net.key in ('shirt','blouse','tank'):
                nib([(.98,.36),(.81,.41),(.70,.49),(.56,.54)],58,1.92)
                nib([(.77,.95),(.80,.78),(.73,.65)],44,2.3)
                nib([(.10,.18),(.10,.54),(.1,.94)],39,1.45)
                wedge([(.46,.90),(.65,.76),(.59,.86),(.57,.92)],104)
            else:
                welt([(.067,.13),(.07,.51),(.065,.98)])
                nib([(.985,.42),(.86,.5),(.66,.55),(.55,.6)],73,2.45)
                nib([(.90,.69),(.80,.72),(.71,.79)],51,1.9)
                nib([(.31,.94),(.34,.74),(.41,.66)],62,2.2)
                nib([(.02,.96),(.29,.93),(.47,.936)],37,2.)
                if heavy:
                    dust([(.45,.055),(.75,.063),(.93,.11)],148,11,.83)
                    dust([(.05,.72),(.06,.94),(.31,.96)],93,12,.52)
                if net.key=='jacket' and net.body.i==1:
                    stitches([(.12,.01),(.119,.39),(.12,.93)],1.15,5.,184)
                    welt([(.3,.89),(.55,.85),(.7,.82)])
        if name.startswith(('sleeve','under')):
            if short or net.body.i==1:
                nib([(.035,.77),(.42,.66),(.67,.68)],52,1.8)
                welt([(.02,.94),(.52,.94),(.98,.94)])
            else:
                nib([(.88,.62),(.66,.586),(.33,.57),(.23,.55)],55,2.8)
                nib([(.21,.59),(.42,.563),(.65,.546)],33,1.86,True)
                nib([(.07,.96),(.21,.85),(.30,.78)],53,1.9)
                nib([(.97,.84),(.71,.87),(.57,.91)],54,1.56)
                welt([(.025,.98),(.425,.98),(.975,.98)])
                if net.key in ('blouse','shirt'):
                    for t in [.16,.33,.53,.79]:
                        nib([(t,1.),(t+.06,.93),(t+.05,.83)],64,2.34)
                if heavy:dust([(.21,.55),(.35,.50),(.62,.52)],116,15,.76)
            if heavy:
                dust([(.42,.06),(.57,.04),(.71,.09)],240 if net.key=='jacket' else 118,16,.93)
        if name.startswith(('cuff','roll','turn')):
            welt([(.02,.83),(.48,.80),(.96,.83)])
            nib([(.14,.06),(.36,.31),(.52,.38)],60,2.4)
            nib([(.95,.12),(.79,.48),(.77,.81)],51,2.05)
            dust([(.07,.91),(.60,.91),(.84,.88)],105,9,.83)
            if name.startswith(('roll','turn')):
                wedge([(.73,0),(.53,.36),(.36,.58),(.39,.65),(.63,.43)],69)
                stitches([(.03,.25),(.42,.23),(.87,.19)],1.,5.,184)
        if name.startswith(('coatLeaf','lapel','leaf','coatStand')):
            welt([(.92,.01),(.94,.23),(.9,.58),(.93,.98)])
            nib([(.04,.002),(.26,.30),(.15,.48)],32,2.3,True)
            nib([(.11,.89),(.25,.79),(.28,.56)],48,1.74)
        if name.startswith('cape'):
            wedge([(.75,.08),(.72,.46),(.85,.98),(.99,.99),(.87,.85)],95)
            nib([(.76,.10),(.76,.44),(.84,.79),(.92,.94)],48,2.4)
            nib([(.24,.21),(.27,.58),(.17,.92)],31,2.4,True)
            dust([(.14,.75),(.25,.86),(.34,.92)],185 if name.endswith('L') else 145,22,.84)
            stitches([(.025,.91),(.42,.91),(.98,.91)],1.,5.,173)
        if name in ('bib','bibPocket'):
            for y in (.045,.96):
                stitches([(.065,y),(.50,y),(.935,y)],1.25,5.,196)
            for t in (.065,.935):
                stitches([(t,.045),(t,.58),(t,.96)],1.25,5.,196)
            if name=='bibPocket':
                welt([(.47,.025),(.47,.48),(.47,.965)])
                stitches([(.50,.03),(.50,.48),(.50,.95)],1.,4.,182)
            else:
                nib([(.04,.72),(.18,.81),(.36,.84)],58,2.)
                nib([(.97,.92),(.78,.87),(.68,.88)],72,2.18)
        if name=='overstep':
            wedge([(.03,.02),(.81,.04),(.975,.18),(.91,.236),(.72,.18)],81)
            welt([(.02,.01),(.70,.14),(.91,.19),(.977,.21)])
            welt([(.93,.07),(.93,.64),(.93,.97)])
            nib([(.89,.67),(.71,.7),(.43,.708)],51,1.8)
        if name=='wrap' or name.startswith('stream'):
            wedge([(.005,.34),(.16,.64),(.42,.60),(.77,.15),(.47,.48),(.16,.54)],58)
            nib([(.07,.73),(.25,.83),(.51,.64),(.74,.23),(.97,.14)],68,2.5)
            nib([(.02,.22),(.39,.26),(.52,.16)],39,2.,True)
            nib([(.985,.77),(.88,.55),(.80,.40)],54,1.98)
            welt([(.013,.92),(.22,.93),(.72,.915),(.986,.93)])
        if name.startswith(('fall','bow','knot','wipe','blade')):
            if name.startswith('bow'):
                wedge([(.02,.35),(.52,.20),(.97,.4),(.42,.29)],71)
                nib([(.01,.41),(.45,.31),(.77,.185)],79,2.75)
                nib([(.025,.61),(.44,.72),(.82,.93)],67,2.5)
                nib([(.22,.53),(.63,.64),(.88,.69)],71,2.8,True)
                welt([(.9,.04),(.91,.55),(.9,.96)])
            else:
                wedge([(.27,.02),(.49,.54),(.31,.82),(.36,.47)],72)
                nib([(.22,.03),(.37,.38),(.33,.58),(.36,.76)],65,2.5)
                nib([(.81,.975),(.64,.74),(.74,.34)],61,2.25)
                nib([(.22,.96),(.295,.69),(.11,.49)],38,2.,True)
                if name!='wipe0':welt([(.02,.93),(.65,.94),(.98,.94)])
        if name.startswith('spat'):
            welt([(.94,.03),(.94,.48),(.93,.98)])
            welt([(.02,.93),(.44,.93),(.97,.93)])
            nib([(.07,.38),(.27,.475),(.49,.49)],71,1.78)
            nib([(.945,.57),(.66,.55),(.61,.60)],63,1.89)
            stitches([(.91,.02),(.90,.58),(.91,.95)],.83,3.5,93)
        if name.startswith('gore'):
            # Dry hem, pen darts and angled slashes follow the grain of each gore.
            dry(p[-2],120,7)
            stroke(p[-2],88,1.25)
            stroke(p[-2]+[0,2*scale],151,.75)
            sm=rng.uniform(.12,.26)
            wedge([(.01,0),(.14,0),(.035,sm),(.09,.42)],106)
            fold([(.045,.01),(.076,sm*.5),(.041,sm*1.5)],49)
            if name not in ('gore1','gore4'):
                fold([(.92,0),(.78,.07),(.75,.22)],57)
                wedge([(.99,.33),(.88,.92),(.93,1),(.99,1)],99)
        if name.startswith('sock'):
            for j in range(1,w):
                stroke(p[:4,j],97,.8)
            stroke(p[3],84,1.8)
        if name.startswith(('frontLeg','rearLeg')) and not short:
            fold([(.48,.02),(.49,.35),(.45,.59)],32)
            fold([(.45,.63),(.48,.71),(.48,.96)],38)
            fold([(.02,.49),(.27,.52),(.45,.51)],52)
            wedge([(.99,.52),(.72,.56),(.54,.56),(.78,.57)],94)
            dry(p[round(h*.52)],74,15)
            dry(p[-2],100,7)
        if 'sleeve' in name and not short:
            fold([(.06,.46),(.48,.53),(.92,.52)])
            fold([(.08,.68),(.39,.62),(.55,.63)])
            wedge([(.04,.5),(.43,.53),(.58,.56),(.23,.54)],89)
            dry(p[h//2],45,11)
        if name.startswith(('tail','skirt','cape')):
            dry(p[-2],160,12)
            stroke(p[-2],98,1.3)
        stroke(xy[boundary(panel.g)],76,1.35)
    for s in net.joins:
        if s.kind=='snap':continue
        for ids in (s.a,s.b):stroke(xy[ids],128 if s.kind=='cut' else 75,1.45)
    for name,ids,kind in net.marks:
        if kind not in ('grain','buttons'):
            stroke(xy[ids],78,1.35)
    if not grain:return im,np.round(xy*[65535/2047,65535/2559]).astype('<u2')
    grain=rng.normal(0,4.6 if net.fabric in ('twill','denim') else 2.65,im.shape).astype(np.float32)
    im=np.clip(im+grain,0,255).astype('u1')
    return im,np.round(xy*[65535/2047,65535/2559]).astype('<u2')

class Scene:
    def __init__(self,body,d):
        self.body=body
        self.d=Path(d)
        self.d.mkdir(parents=True,exist_ok=True)
        self.parts=[]
        self.nets={}
        self.images={}
    def mesh(self,key,name,p,t,col,role='trim',uv=None,bits=None,atlas=None):
        data=dict(name=name,group=key,hex=colors.get(col,col),role=role,
                  points=(p*.001).astype('<f4'),faces=np.asarray(t,'<u4'),tex=uv,atlas=atlas,
                  bits=np.zeros(len(t),'u1') if bits is None else np.asarray(bits,'u1'))
        self.parts.append(data)
    def add(self,n,x,ink=True):
        self.nets[n.key]=(n,x)
        atlas=None
        if ink:
            im,uv=paint(n)
            atlas=n.key+'.atlas'
            im.tofile(self.d/atlas)
            self.images[atlas]=im
        # Emit the original per-cut indexing so UV seam copies remain independent.
        stitches={e for j in n.joins if j.kind not in ('snap','cut') for path in (j.a,j.b) for e in half_edges(path)}
        for panel in n.panels.values():
            g=panel.g
            q=quads(g)[:,::panel.sign]
            t=q[:,[0,1,2,0,2,3]].reshape(-1,3)
            bits=np.tile(np.array([3,6],'u1'),len(q))
            for j in range(3):
                mask=[tuple(sorted(e)) in stitches for e in t[:,[j,(j+1)%3]]]
                bits[mask]|=8<<j
            ids=g.ravel()
            self.mesh(n.key,panel.key,x[ids],t-g.min(),panel.cloth,'net',uv[ids] if ink else None,bits,atlas)
    def render(self,views):
        def json_part(p):
            return {k:v.ravel().tolist() if isinstance(v,np.ndarray) else v for k,v in p.items()}
        doc=dict(key=self.body.key,parts=list(map(json_part,self.parts)),views=views)
        f=self.d/'preview.json'
        f.write_text(json.dumps(doc,separators=(',',':')))
        subprocess.run(['node',Path(__file__).with_name('print.cjs'),f],cwd=root,check=True)
        return [Image.open(self.d/(v['name']+'.png')).convert('RGB') for v in views]

def views(width,height,z,span,angles,**kwargs):
    return [dict(name='cam'+str(i),w=width,h=height,center=z/1000,span=span/1000,yaw=y,**kwargs) for i,y in enumerate(angles)]

def tile(pics,cols,file):
    w,h=pics[0].size
    sheet=Image.new('RGB',(w*cols,h*((len(pics)+cols-1)//cols)),(249,229,200))
    for i,im in enumerate(pics):
        sheet.paste(im,(i%cols*w,i//cols*h))
    sheet.save(file)
