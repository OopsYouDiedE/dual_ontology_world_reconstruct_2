"""Reproject the shipped triangles, including 0.1 mm export quantisation.

A horizontal plane cuts linear triangle edges. Left/right supports of this
section give the orthographic outline even for triangles invisible edge-on.
Measures head only, without hair, ears or neck. See views.targets for masks.
"""
from pathlib import Path
import argparse
import numpy as np
import json
import base64
import gzip
import struct
from views import targets, PLATES, ANGLES

ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'docs/design/character_fit'
REG=json.loads((OUT/'registration.js').read_text('utf8').split('=',1)[1])


def load_head(directory,key):
    data=gzip.decompress(base64.b64decode((directory/(key+'.js')).read_text('ascii').split('"')[3]))
    start=4+struct.unpack_from('<I',data)[0]
    info=json.loads(data[4:start])
    n=info['count']
    pos=np.frombuffer(data,'<i2',n*3,start).reshape(n,3)*.0001
    tri=np.frombuffer(data,'<u4',count=info.get('edgeCount',0)*3 or -1,offset=start+n*25)
    start,count=next((int(o),batch[2]) for o,batch in info['batches'].items() if batch[-1]=='portrait')
    indices=tri[start:start+count].reshape(-1,3)
    # Use the same scalp and chin origins as the turntable. The lowest
    # vertex in the head slot may belong to the throat behind the chin.
    top=info['points']['Scalp'][2]
    chin=info['points']['Chin'][2]
    axis=info['points']['Scalp'][1]
    assert np.all(np.isfinite(pos)) and .16<top-chin<.2
    assert abs(pos[indices,2].max()-top)<.00006
    v=np.column_stack((pos[:,0],pos[:,1]-axis,top-pos[:,2]))/(top-chin)
    return v,indices


def sections(v,tris,heights,angles):
    edges=np.vstack((tris[:,[0,1]],tris[:,[1,2]],tris[:,[2,0]]))
    a,b=v[edges[:,0]],v[edges[:,1]]
    ca,sa=np.cos(np.radians(angles)),np.sin(np.radians(angles))
    result=[]
    for t in heights:
        active=(a[:,2]<=t)!=(b[:,2]<=t)
        first=a[active]
        diff=b[active]-first
        p=first+diff*((t-first[:,2])/diff[:,2])[:,None]
        q=p[:,0,None]*ca+p[:,1,None]*sa
        result.append([q.min(axis=0),q.max(axis=0)])
    return np.transpose(np.asarray(result),(2,1,0))


def compare(directory,key,details=False):
    f=np.arange(1,200)*.005
    expected=targets(REG[key],f)
    angles=[v['angle'] for v in REG[key]['views']]
    projected=sections(*load_head(directory,key),f,angles)
    stats=[]
    for i,view in enumerate(expected):
        goal=np.array([l[0] for l in view])
        mask=np.array([l[1]>0 for l in view])
        distance=100*(projected[i]-goal)
        diff=np.abs(distance[mask])
        summary={'mae':round(float(diff.mean()),3),'p90':round(float(np.percentile(diff,90)),3),
                 'count':int(diff.size)}
        if details:
            print(key,angles[i], 'MAE %5.2f P90 %5.2f' % (summary['mae'],summary['p90']),
                  'signed error at every tenth of the height in %',
                  np.where(mask,distance,0)[:,19::20].round(1).tolist())
        # Do not fill masked gaps. The overlay distinguishes hidden contours.
        summary['outline']=[[round(float(f[j]),3),*[
            round(float(projected[i,side,j]),5) if mask[side,j] else None
            for side in range(2)]] for j in range(0,len(f),2)]
        stats.append(summary)
    return stats


def main():
    p=argparse.ArgumentParser()
    p.add_argument('--folder',type=Path,default=OUT/'models')
    p.add_argument('--details',action='store_true')
    p.add_argument('--write',action='store_true')
    p.add_argument('--key',choices=PLATES)
    args=p.parse_args()
    result={}
    print('Absolute horizontal outline error, percent of bare head height')
    print('               front  3/4   90  rear3 rear   opp   mean')
    for key in PLATES if not args.key else [args.key]:
        records=compare(args.folder,key,args.details)
        scores=[r['mae'] for r in records]
        print('%-14s'%key, ' '.join('%5.2f'%x for x in scores),' %5.2f'%np.mean(scores))
        result[key]=records
    if args.write:
        assert len(result)==4
        text='const REPROJECTION = '+json.dumps(result,separators=(',',':'))+'\n'
        (OUT/'projection.js').write_text(text,'utf8')

if __name__=='__main__':
    main()
