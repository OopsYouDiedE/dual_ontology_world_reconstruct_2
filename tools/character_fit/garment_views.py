"""Measure costume stations on the original plates and the empty garments.

Run with desktop Python (Pillow + NumPy). The 3D build reads the small, checked
in registration, so Blender itself does not need Pillow. All image access is
read-only. A guide just specifies which edge to follow in the presence of
arms, hands, hair, occlusion or a second person on the same sheet.
"""
from pathlib import Path
import json
import numpy as np

BASE=Path(__file__).resolve().parents[2]/'docs/design/character_fit'
# Front y, front and back half widths, left and right bounds in the side
# drawing, row on the isolated garment, approximate half width there.
# Empty garment coordinates are pixels in a 1254-square 3x3 sheet.
SECTIONS={
 'detective':('Overcoat',209,627,.73,[
  (178,90,85,218,308,55,66),(228,76,73,198,310,92,54),
  (283,70,68,190,308,130,49),(320,67,64,190,308,154,49),
  (390,81,77,187,314,206,55),(448,86,84,184,319,246,59),
  (516,92,91,182,323,289,64),(590,98,95,180,330,342,70),
  (647,101,99,179,332,390,75)]),
 'hale':('Jacket',209,626,1.32,[
  (187,116,108,994,1130,91,83),(220,102,105,984,1125,134,72),
  (264,90,96,971,1123,198,68),(317,91,91,968,1118,267,68),
  (353,99,94,970,1121,310,82),(382,107,101,968,1125,347,98)]),
 'quer':('Cropped jacket',209,627,1.37,[
  (170,72,67,203,260,76,101),(201,60,57,181,267,121,83),
  (233,57,55,176,264,157,76),(269,43,41,180,256,215,64),
  (291,47,41,178,254,252,65)]),
 'lucian':('Cutaway skirt',209,626,.64,[
  (207,79,78,992,1114,66,50),(268,67,64,984,1103,101,42),
  (302,67,61,986,1119,122,43),(375,85,79,981,1128,167,55),
  (427,92,90,984,1131,201,59),(503,110,104,983,1141,247,66),
  (563,129,112,982,1145,300,77),(617,142,121,986,1150,346,88)]),
 'quer.legs':('Split leg',209,0,1.057,[
  (325,49,51,184,254,468,52),(381,78,73,178,265,527,79),
  (431,84,80,174,275,578,89),(514,103,98,163,299,652,111),
  (591,131,114,154,321,744,139),(638,146,128,146,331,786,157)]),
 'hale.legs':('Pressed trousers',1045,209,.66,[
  (431,100,101,965,1110,196,66),(512,110,106,959,1106,247,72),
  (574,118,114,962,1105,283,76),(641,130,125,971,1102,326,82),
  (715,128,123,989,1108,372,81)])
}


def edge(im,y,x,sign,radius):
    y,x=round(y),round(x)
    y=np.clip(y,3,len(im)-4)
    row=np.sum(im[y-3:y+4],axis=0)>=4
    if sign<0:
        candidates=np.flatnonzero(row[1:]&~row[:-1])+1
    else:
        candidates=np.flatnonzero(~row[1:]&row[:-1])
    candidates=candidates[np.abs(candidates-x)<=radius]
    return int(candidates[np.argmin(abs(candidates-x))]) if len(candidates) else None


def width(im,y,cx,guide):
    a=edge(im,y,cx-guide,-1,9)
    b=edge(im,y,cx+guide,1,9)
    if a is not None and b is not None: return (b-a)*.5
    if a is not None:return float(cx-a)
    if b is not None:return float(b-cx)


def measure(k,c):
    from PIL import Image
    name,fx,rx,ratio,rows=SECTIONS[k]
    key=c['key']
    def mask(path):
        rgb=np.asarray(Image.open(BASE/path).convert('RGB'))
        return (rgb[:,:,1]<183)&(rgb[:,:,0]<210)
    front=mask('plates/'+key+'.png')
    pair=mask('plates/turn_'+c['pair']+'.png')
    flat=mask('studies/'+key+'_wardrobe.png')
    cx,bx,head,foot=c['side']
    scale=(foot-head)/(c['foot']-c['top'])
    samples=[]
    for y,fw,bw,a,b,q,m in rows:
        sy=head+(y-c['top'])*scale
        f=width(front,y,c['front'][0],fw)
        back=width(pair,sy,bx,bw)
        left=edge(pair,sy,a,-1,9)
        right=edge(pair,sy,b,1,9)
        main=width(flat,q,fx,m)
        rear=width(flat,q,rx,m) if rx else None
        # A drawn sleeve can cover the bodice. Retain that manually marked
        # contour at lower confidence rather than fitting the sleeve twice.
        items=[(fw if f is None else f,1.8 if f is None else 3.6),
               ((back if back is not None else bw)/scale,.85 if back is None else 2.1)]
        for w in (main,rear):
            if w is not None:items.append((w/ratio,.78))
        half=sum(np.clip(v,fw-9,fw+9)*w for v,w in items)/sum(w for v,w in items)
        depth=((right or b)-(left or a))/(2*scale)
        samples.append(dict(y=y,half=round(float(half),3),depth=round(depth,3),row=round(sy,1),
                 observed=[f,back,left,right,main,rear],emptyRow=q))
    return dict(panel=name,samples=samples)


def read():
    return json.loads((BASE/'seams.js').read_text('utf8').split('=',1)[1])


def fit_character(c):
    """Limited, low-frequency section corrections shared by the panel and trim."""
    if c.key not in SECTIONS:return
    from soma_fit import across,smooth
    registered=read()
    c.finished={}
    for key in (c.key,c.key+'.legs'):
        if key not in registered:continue
        spec=registered[key]
        panel=spec['panel']
        blocks=[ob for ob in c.parts if ob['panel']==panel]
        def coords(ob):
            v=np.empty((len(ob.data.vertices),3),dtype='f')
            ob.data.vertices.foreach_get('co',v.ravel())
            return v[:,[0,2,1]].astype(float)/c.scale*[1,-1,-1]+[0,c.foot,0]
        base=np.concatenate([coords(ob) for ob in blocks])
        def stations(v):
            x,y,z=v.T
            result=[]
            for rec in spec['samples']:
                t=rec['y']
                band=abs(y-t)<max(10,np.min(abs(y-t))+3)
                result.append([t,np.max(abs(x[band])),np.ptp(z[band])*.5,rec['half'],rec['depth']])
            return np.array(result)
        vals=stations(base)
        ys=vals[:,0]
        delta=vals[:,3:]/vals[:,1:3]-1.
        limit=np.array([.085,.155])
        # Regularize differences between adjacent stations at seams.
        lap=np.diff(np.eye(len(ys)),axis=0)
        delta=np.linalg.solve(np.eye(len(ys))+.43*lap.T@lap,np.clip(delta,-limit,limit))
        sleeve={'Sleeve','Rolled jacket sleeve','Rolled lining','Cuff','Cuff shadow'}
        for ob in c.parts:
            if ob['piece']!=blocks[0]['piece']:continue
            if '.legs' in key and ob['panel'] not in (panel, 'Turnup', 'Pinstripe'):continue
            if ob['panel'] in sleeve:continue
            v=coords(ob)
            x,y,d=v.T
            if np.mean(np.abs(x))>c.elbow[0] and np.mean(y)>c.e:continue
            weight=smooth((y-ys[0]+38)/53)
            topcoat=c.key=='detective' and panel=='Overcoat'
            if topcoat:weight*=.84
            x*=1+weight*across(y,ys,delta[:,0])
            d*=1+weight*across(y,ys,delta[:,1])
            pos=((v[:,[0,2,1]]-[0,0,c.foot])*[1,-1,-1]*c.scale).astype('f')
            ob.data.vertices.foreach_set('co',pos.ravel())
            ob.data.update()
        after=stations(np.concatenate([coords(ob) for ob in blocks]))
        detail={'before':vals[:,1:3].round(3).tolist(),'fitted':after[:,1:3].round(3).tolist(),
                'target':vals[:,3:].round(3).tolist(),'rows':ys.tolist()}
        c.finished[panel]=detail


if __name__=='__main__':
    cast=json.loads((BASE/'atlas.js').read_text('utf8').split('=',1)[1])
    people={c['key']:c for c in cast}
    result={k:measure(k,people[k.split('.')[0]]) for k in SECTIONS}
    for k,s in result.items():
        print(k,len(s['samples']),[sum(x is not None for x in r['observed']) for r in s['samples']])
    (BASE/'seams.js').write_text('const Seams = '+json.dumps(result,ensure_ascii=False,indent=1)+'\n','utf8')
