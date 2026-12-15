"""Validate the actual GLB against the per-piece quad and seam archive."""
from collections import defaultdict
from pathlib import Path
import json
import struct
import numpy as np

root=Path(__file__).resolve().parents[2]
path=Path('assets/characters/scholar/DetectiveRig.glb')
work=root/'artifacts/figure_fit'


def read(data):
    n=struct.unpack_from('<I',data,12)[0]
    doc=json.loads(data[20:20+n])
    def array(i):
        a=doc['accessors'][i]
        offset=28+n+doc['bufferViews'][a['bufferView']]['byteOffset']
        count=a['count']
        channels={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        dtype={5126:'<f4',5125:'<u4',5123:'<u2'}[a['componentType']]
        return np.frombuffer(data,dtype,count*channels,offset).reshape(count,channels)
    meshes={}
    for mesh in doc['meshes']:
        primitives={}
        for g in mesh['primitives']:
            key=g.get('extras',{}).get('panel',doc['materials'][g['material']]['name'])
            assert key not in primitives
            primitives[key]=dict(indices=array(g['indices']).ravel(),
                                 **{k:array(i) for k,i in g['attributes'].items()})
        meshes[mesh['name']]=primitives
    return meshes


def stats(points,faces):
    p=points[faces]
    distances=np.linalg.norm(p-np.roll(p,1,axis=1),axis=2)*1000
    areas=np.linalg.norm(np.cross(p[:,2]-p[:,0],p[:,3]-p[:,1]),axis=1)*5e5
    assert np.isfinite(distances).all() and distances.min()>1e-5 and areas.min()>1e-6
    return distances,areas


def verify(layer,meshes):
    archive=json.loads((work/f'panels_{layer}.json').read_text())
    primitives=meshes['Detective'+layer]
    assert {g['name'] for g in archive}=={k for k in primitives if '.' in k}
    pairs=defaultdict(list)
    metrics=defaultdict(list)
    from game_export import skeleton
    _,_,names,binds=skeleton()
    joints=np.linalg.inv(binds.reshape(-1,4,4).transpose(0,2,1))[:,:3,3]
    buttons=0
    for g in archive:
        obj=primitives[g['name']]
        idx=obj['indices'].reshape(-1,6)
        assert len(idx)==len(g['faces'])
        assert np.array_equal(idx[:,[0,2]],idx[:,[3,4]])
        if g['tag'] in ('button','sleeveButton'):
            buttons+=1
            assert len(obj['POSITION'])==9 and len(idx)==4 and not g['stitches']
            for k in ('WEIGHTS_0','JOINTS_0','TEXCOORD_1'):
                assert np.all(obj[k]==obj[k][0])
        # Quad archive starts at the diagonal's opposite endpoint.
        # Reuse face order to compare two independently split UV islands.
        face=idx[:,[2,5,0,1]]
        raw=np.asarray(g['faces'])
        # Each piece is a disk except for its intentional buttonholes.
        edges=np.stack((raw,np.roll(raw,-1,axis=1)),axis=-1).reshape(-1,2)
        directed={tuple(edge) for edge in edges}
        assert len(directed)==len(edges)
        chi=len(g['positions'])-len(np.unique(np.sort(edges,axis=1),axis=0))+len(raw)
        holes={'placket':7 if g['piece']=='shirt' else 2,'cuff':1}.get(g['tag'],0)
        assert chi==1-holes,g['name']
        if g['tag']=='cuff':
            p=obj['POSITION']
            side='Left' if p.mean(0)[0]>0 else 'Right'
            axis=joints[names.index(side+'Hand')]-joints[names.index(side+'ForeArm')]
            depth=(p-p.mean(0))@(axis/np.linalg.norm(axis))
            # Both 28-edge rings, including any subdivision points,
            # lie in planes perpendicular to the controller forearm.
            assert abs(np.ptp(depth)-.037)<1e-6
            for limit in (depth.min(),depth.max()):
                assert np.count_nonzero(abs(depth-limit)<1e-6)>=28
        ids=np.empty(len(g['positions']),dtype=int)
        ids[raw]=face
        attrs=np.hstack([obj[k] for k in ('POSITION','JOINTS_0','WEIGHTS_0','TEXCOORD_1')])
        assert np.allclose(attrs[ids[raw]],attrs[face],atol=1e-6)
        for a,b,k in g['stitches']:
            ends=[a,b] if (a,b) in directed else [b,a]
            pairs[g['piece'],k].append(attrs[ids[ends]])
        if g['tag']=='body' and g['piece']==layer.lower():
            for k,p in [('source',np.asarray(g['positions'])),('game',obj['POSITION'][ids])]:
                metrics[k].append(stats(p,raw))
    assert buttons=={'Coat':17,'Shirt':9}[layer]
    for key,(a,b) in pairs.items():
        assert np.allclose(a,b[::-1],rtol=0,atol=1e-6),key
    print(layer,len(archive),'objects',buttons,'buttons',len(pairs),'seam pairs')
    for k,items in metrics.items():
        d,a=[np.concatenate(q) for q in zip(*items)]
        print(k,'body quads',len(a),'edge mm',np.percentile(d,[10,50,90]).round(2),
              'area mm2',np.percentile(a,[10,50,90]).round(2))


if __name__=='__main__':
    meshes=read((root/path).read_bytes())
    for layer in ('Shirt','Coat'):
        verify(layer,meshes)
