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

def paint(net):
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
            u,v=np.array(coords).T
            return np.stack([map_coordinates(q,[v*(h-1),u*(w-1)],order=1,mode='nearest') for q in p.transpose(2,0,1)],axis=1)
        def fold(coords,weight=50):
            q=path(coords)
            for i in range(len(q)-1):
                stroke(q[i:i+2],128-weight*(1-i/(len(q)+1)),2.3*(1-i/(len(q)+1)))
        def wedge(coords,value=103):
            cv2.fillPoly(im,[np.int32(path(coords))],value,lineType=cv2.LINE_AA)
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
        if name.startswith(('frontLeg','rearLeg')):
            fold([(.48,.02),(.49,.35),(.45,.59)],32)
            fold([(.45,.63),(.48,.71),(.48,.96)],38)
            fold([(.02,.49),(.27,.52),(.45,.51)],52)
            wedge([(.99,.52),(.72,.56),(.54,.56),(.78,.57)],94)
            dry(p[round(h*.52)],74,15)
            dry(p[-2],100,7)
        if 'sleeve' in name:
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
