"""Read-only plate measurements vs orthographic geometry. Requires NumPy and Pillow."""
from pathlib import Path
import base64
import gzip
import json
import struct
import numpy as np
from PIL import Image

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'docs/design/character_fit'


def read_buffer(key):
    stream=(OUT/'models'/(key+'.js')).read_text('ascii').split('"')[3]
    data=gzip.decompress(base64.b64decode(stream))
    start=struct.unpack_from('<I',data)[0]+4
    info=json.loads(data[4:start])
    assert info['key']==key
    return info,data,start


def unpack(key):
    info,data,start=read_buffer(key)
    n=info['count']
    pos=np.frombuffer(data,'<i2',n*9,start).reshape(3,n,3)/10000.
    idx=np.frombuffer(data,'<u4',count=info.get('edgeCount',0)*3 or -1,offset=start+(25 if info.get('uv') else 21)*n).reshape(-1,3)
    assert np.isfinite(pos).all() and idx.max()<n
    return pos,idx,info['batches']


def project(rows,cols,v,tris):
    """Boolean occupancy, sampling one point per plate pixel, no generated images."""
    tri=v[tris]
    edges0=tri[:,[0,1,2],:]
    edges1=tri[:,[1,2,0],:]
    lower=np.min(tri[:,:,1],axis=1)
    upper=np.max(tri[:,:,1],axis=1)
    visible=np.zeros((rows,cols),dtype=bool)
    for yi in range(rows):
        y=yi+.5
        active=np.nonzero((lower<=y)&(upper>y))[0]
        if len(active)==0:
            continue
        a=edges0[active].reshape(-1,2)
        b=edges1[active].reshape(-1,2)
        cross=(a[:,1]<=y)!=(b[:,1]<=y)
        a,b=a[cross],b[cross]
        x=a[:,0]+(y-a[:,1])*(b[:,0]-a[:,0])/(b[:,1]-a[:,1])
        x=np.floor(x+.5).astype(int).clip(0,cols).reshape(-1,2)
        # Overlapping intervals count only once, including double-sided panels.
        sums=np.bincount(x.min(axis=1),minlength=cols+1)-np.bincount(x.max(axis=1),minlength=cols+1)
        visible[yi]=np.cumsum(sums)[:cols]>0
    return visible


def enclosed_regions(seen):
    """Use ink as a boundary, so light shirt panels count even on cream paper."""
    h,w=seen.shape
    parent=[0]
    def root(i):
        while parent[i]!=i:
            parent[i]=parent[parent[i]]
            i=parent[i]
        return i
    rows=[]
    for y,ink in enumerate(seen):
        intervals=np.flatnonzero(np.diff(np.r_[True,ink,True])).reshape(-1,2)
        spans=[]
        for x0,x1 in intervals:
            k=len(parent)
            parent.append(k)
            # The original sketch often closes the gap between the feet with
            # a horizontal ground shadow. This is still outside the silhouette.
            if x0==0 or x1==w or y in (0,h-1) or (y>740 and x0<w//2<x1):
                parent[k]=0
            if rows:
                for lo,hi,above in rows[-1]:
                    if lo>=x1:
                        break
                    if hi>x0:
                        a,b=root(k),root(above)
                        parent[max(a,b)]=min(a,b)
            spans.append((x0,x1,k))
        rows.append(spans)
    for y,spans in enumerate(rows):
        for start,end,k in spans:
            if root(k)!=0:
                seen[y,start:end]=True
    return seen


def profile(c,all_layers):
    key=c['key']
    pos,idx,batches=unpack(key)
    with Image.open(OUT/'plates'/(key+'.png')) as plate:
        pixels=np.asarray(plate.convert('RGB'))
    assert pixels.shape==(887,1774,3)
    ppm=1000*(c['foot']-c['top'])/c['height']
    # Core threshold excludes the light paper, including much of its grain.
    # Fill light cloth enclosed by linework. Drawn shadows remain ambiguous.
    half=200
    results={}
    for state in ('1234' if all_layers else '1'):
        subset=np.concatenate([idx[int(k)//3:(int(k)+size)//3] for k,(vis,_,size,*_) in batches.items()
                               if state in vis])
        centre=c['front'][int(state)-1]
        window=pixels[:,centre-half:centre+half]
        bg=window[:12].astype(float).mean(axis=(0,1))
        seen=(np.linalg.norm(window-bg,axis=2)>37)&(window[:,:,1]<218)
        seen[c['foot']+3:]=False
        seen=enclosed_regions(seen)
        v=np.column_stack([half+ppm*pos[0,:,0],c['foot']-ppm*pos[0,:,2]])
        model=project(887,half*2,v,subset)
        sampled=model.any(axis=1)
        start,stop=np.flatnonzero(sampled)[[0,-1]]
        holes=int((~sampled[start:stop]).sum())
        iou=np.logical_and(seen,model).sum()/np.logical_or(seen,model).sum()
        positions=np.flatnonzero(sampled & seen.any(axis=1))
        left=np.argmax(seen[positions],axis=1)-np.argmax(model[positions],axis=1)
        right=np.argmax(seen[positions,::-1],axis=1)-np.argmax(model[positions,::-1],axis=1)
        median=np.median(np.abs(np.concatenate((left,right))))
        results[state]=[round(float(iou)*100,1),round(float(median),1),holes]
        print(key,state,results[state],flush=True)
    return results


def main():
    cast=json.loads((OUT/'atlas.js').read_text('utf8').split('=',1)[1])
    result={c['key']:profile(c,True) for c in cast}
    motion={}
    for person in cast[:4]:
        key=person['key']
        g=read_buffer(key)[0]['gesture']
        motion[key]=[row[1] for row in g['registration']]
    (OUT/'measurements.js').write_text('const MEASUREMENTS = '+json.dumps(result,indent=2)+
                                      '\nconst FIT_MOTION = '+json.dumps(motion,indent=2)+'\n','utf8')
    for row in result.values():
        for iou,error,gaps in row.values():
            assert iou>=65 and error<=20 and gaps==0, (iou,error,gaps)


if __name__=='__main__':
    main()
