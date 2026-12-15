"""One set of split corner indices for the editable panels and the game."""
from collections import Counter
import json
import numpy as np
from cut_chart import split,work
from detective_fit import HARDWARE

GARMENTS=('coat','shirt')


def polygons(f,bits):
    # Recover quad perimeters from tessellation diagonals, including
    # the opposite diagonal used on some crotch faces.
    boundary={}
    for face,mask in zip(f.tolist(),bits.tolist()):
        for i,a in enumerate(face):
            if mask & (1<<i):
                continue
            b=face[(i+1)%3]
            edge=tuple(sorted((a,b)))
            c=face[(i+2)%3]
            if edge in boundary:
                u,v,d=boundary.pop(edge)
                assert (a,b)==(v,u)
                assert len({a,b,c,d})==4
                yield [u,c,v,d]
            else:
                boundary[edge]=(a,b,c)
    assert not boundary,'Unpaired tessellation diagonal'


def panels(groups,copies,bits,xyz,uv,layer):
    # Compute cuts before material batching. Matching stitch vertices can
    # coincide in space, but never share IDs. Keep the original UV splits.
    chunks={}
    archive=[]
    buttons=0
    poses={}
    if layer in ('Shirt','Coat'):
        for key in (['raised','open'] if layer=='Shirt' else ['raised']):
            raw=np.fromfile(work/f'cut_detective_{layer}.{key}','<f4').reshape(-1,3)
            poses[key]=raw[:,[0,2,1]]*[1,1,-1]
            assert raw.shape==xyz.shape
    for piece in GARMENTS:
        entries=[(g,idx) for g,idx in groups if g['piece']==piece and g['kind']!='line']
        if not entries:
            continue
        indices=np.concatenate([idx for g,idx in entries])
        masks=np.concatenate([bits[g['offset']//3:g['offset']//3+len(idx)] for g,idx in entries])
        f,source,labels,edges=split(xyz,copies[indices],masks,topology=True)
        tags=np.empty(len(f),dtype=object)
        start=0
        for g,idx in entries:
            stop=start+len(idx)
            section=labels[start:stop]
            tags[start:stop]=g.get('part',g.get('neckline','body'))
            chunks[g['offset']]=[(p,idx[section==p],f[start:stop][section==p]) for p in np.unique(section)]
            start=stop
        paired=Counter()
        for i,border in enumerate(edges):
            rows=labels==i
            ids,local=np.unique(f[rows],return_inverse=True)
            local=local.reshape(-1,3)
            quad=list(polygons(local,masks[rows]))
            assert len(quad)*2==len(local)
            tag=tags[rows][0]
            if tag in HARDWARE:
                assert len(quad)==4 and len(ids)==9 and not any(k for _,_,k in border)
                buttons+=1
            stitches=[]
            for a,b,k in border:
                if k:
                    paired[k]+=1
                    stitches.append([int(np.searchsorted(ids,a)),int(np.searchsorted(ids,b)),int(k)])
            _,first=np.unique(f[rows],return_index=True)
            archive.append(dict(name=f'{piece}.{i+1:02d}.{tag}',tag=tag,piece=piece,
                positions=xyz[source[ids]].round(7).tolist(),faces=quad,stitches=stitches,
                poses={k:p[source[ids]].round(7).tolist() for k,p in poses.items()
                       if piece==layer.lower() and np.max(np.abs(p[source[ids]]-xyz[source[ids]]))>1e-6},
                uv=uv[indices[rows].ravel()[first]].round(6).tolist()))
        assert all(n==2 for n in paired.values())
    assert buttons=={'Coat':17,'Shirt':9,'Training':0}[layer]
    (work/f'panels_{layer}.json').write_text(json.dumps(archive,separators=(',',':')))
    return chunks
