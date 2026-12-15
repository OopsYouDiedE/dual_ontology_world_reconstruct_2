"""Measure reference views without modifying the artwork. Run before build.py."""
from pathlib import Path
import json
import numpy as np
from PIL import Image
from views import scan

OUT=Path(__file__).resolve().parents[2]/'docs/design/character_fit'
# Mid-sagittal origin, vertex, eye, nose, mouth, chin in each profile.
# Rear and hair scales use the corresponding frontal head height. The nape
# is not a chin. All coordinates in original plate pixels, y positive down.
VIEWS={
 'detective':{'side':[770,25,150,193,221,267],'rear':[1268,25,251],
              'lockSide':[766,369,285],'lockRear':[1269,368,291],
              'front':[241.5,28,321],'dressed':[248,430,784]},
 'hale':{'side':[765,29,141,175,203,265],'rear':[1249,27,238],
         'lockSide':[770,364,272],'lockRear':[1249,360,276],
         'front':[664,29,310],'dressed':[668,432,776]},
 'quer':{'side':[766,30,148,182,205,251],'rear':[1256,29,226],
         'lockSide':[764,351,256],'lockRear':[1257,347,263],
         'front':[1109,33,311],'dressed':[1112,437,774]},
 'lucian':{'side':[767,33,127,161,187,238],'rear':[1258,33,205],
           'lockSide':[762,360,251],'lockRear':[1255,359,250],
           'front':[1541,28,307],'dressed':[1549,422,766]}
}

def sample(a,label,loc):
    is_back=label.endswith('Rear') or label=='rear'
    hair=label.startswith('lock')
    l,r=(1016,1514) if is_back else (521,1008)
    _,start,*_=loc
    stop=loc[-1] if label=='side' else int(start+loc[-1]*(1 if hair else .79))
    rows=[]
    for y in range(start,stop+1):
        ink=a[y,l:r,1] < (104 if hair else 129)
        if not hair:
            ink|=a[y,l:r,0]<193
        pos=np.flatnonzero(ink)+l
        if len(pos)>=2:
            rows.append([y,int(pos[0]),int(pos[-1])])
    assert len(rows)>(stop-start)*.75
    # Retain every third scanline plus the end points and feature rows.
    return [row for i,row in enumerate(rows) if i%3==0 or row[0] in loc[1:] or i==len(rows)-1]

def main():
    result={}
    for key,loc in VIEWS.items():
        with Image.open(OUT/'studies'/(key+'_head.png')) as im:
            assert im.size==(1536,1024)
            a=np.asarray(im.convert('RGB'))
        profiles={view:sample(a,view,loc[view]) for view in ('side','rear','lockSide','lockRear')}
        with Image.open(OUT/'studies'/(key+'_six.png')) as im:
            assert im.size==(1536,1024)
            head=scan(key,np.asarray(im.convert('RGB')))
        result[key]={'anchors':loc,**profiles,**head}
        print(key,{k:len(t) for k,t in profiles.items()})
    (OUT/'registration.js').write_text('const REGISTRATION = '+json.dumps(result,separators=(',',':'))+'\n','utf8')

if __name__=='__main__':
    main()
