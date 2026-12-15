"""Split the exact fitted triangles at stitch edges and chart their boundaries."""
from pathlib import Path
import json
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.sparse.linalg import spsolve

root=Path(__file__).resolve().parents[2]
studio=root/'docs/design/character_fit'
work=root/'artifacts/figure_fit'
actors=['detective','hale','quer','lucian']


def read(key,layer):
    path=work/f'cut_{key}_{layer}'
    meta=json.loads(path.with_suffix('.json').read_text())
    def arr(name,fmt):
        return np.fromfile(path.with_suffix('.'+name),fmt)
    return meta,arr('xyz','<f4').reshape(-1,3).astype(float),arr('tri','<u4').reshape(-1,3),arr('edges','u1')


def flatten(p,f,outline):
    # Least-squares conformal map. Fix two distant points on the cut boundary.
    a,b,c=p[f].transpose(1,0,2)
    u=b-a
    length=np.maximum(1e-9,np.linalg.norm(u,axis=1))
    x=np.sum(u*(c-a),axis=1)/length
    y=np.linalg.norm(np.cross(u,c-a),axis=1)/length
    w=np.column_stack((x-length+1j*y,-x-1j*y,length))/np.sqrt(np.maximum(length*y,1e-7))[:,None]
    mat=coo_matrix((w.ravel(),(np.repeat(np.arange(len(f)),3),f.ravel())),shape=(len(f),len(p))).tocsr()
    gram=mat.conj().T@mat
    def far(i):return outline[np.argmax(np.linalg.norm(p[outline]-p[i],axis=1))]
    s=far(outline[0])
    t=far(s)
    live=np.setdiff1d(np.arange(len(p)),[s,t])
    z=np.zeros(len(p),complex)
    z[t]=1
    z[live]=spsolve(gram[live,:][:,live],-gram[live,t].toarray().ravel())
    # Orient along gravity, and normalize by total surface area.
    axis=np.dot(z-z.mean(),-p[:,2]+p[:,2].mean())
    z*=1j*np.conj(axis)/max(1e-12,abs(axis))
    area=lambda v:np.linalg.norm(np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]),axis=1)
    flat=np.column_stack((z.real,z.imag,z.real*0))
    scale=np.sqrt(area(p).sum()/area(flat).sum())
    q=flat[:,:2]*scale
    assert np.isfinite(q).all()
    return q-q.min(0)


def split(p,tri,bits,*,topology=False):
    # Non-stitch sides connect corners inside a pattern piece. Stitch sides
    # are duplicated, even when both sides belong to the same sleeve.
    links={}
    ids=tri.ravel()
    for i,face in enumerate(tri.tolist()):
        for j,u in enumerate(face):
            v=face[(j+1)%3]
            links.setdefault((min(u,v),max(u,v)),[]).append((3*i+j,3*i+(j+1)%3,bool(bits[i]&(8<<j))))
    joins=[]
    boundaries=[]
    for edge,sides in links.items():
        assert len(sides)<=2,(edge,sides)
        if len(sides)==2 and not any(q[2] for q in sides):
            (a,b,_),(c,d,_)=sides
            if ids[a]!=ids[d]:c,d=d,c
            joins.extend([(a,d),(b,c)])
        else:
            boundaries.append(sides)
    def components(pairs,n):
        rows,cols=np.array(pairs).T
        return connected_components(coo_matrix((np.ones(len(rows)),(rows,cols)),shape=(n,n)),directed=False)[1]
    split_id=components(joins,len(ids))
    f=split_id.reshape(-1,3)
    source=ids[np.unique(split_id,return_index=True)[1]]
    xyz=p[source]*1000
    pieces=components([(a//3,b//3) for a,b in joins],len(f))
    parts=[]
    stitch=0
    edges=[[] for _ in range(pieces.max()+1)]
    for sides in boundaries:
        if len(sides)==2:stitch+=1
        for a,b,_ in sides:
            edges[pieces[a//3]].append([split_id[a],split_id[b],stitch if len(sides)==2 else 0])
    if topology:
        return f,source,pieces,edges
    for i,outline in enumerate(edges):
        if not outline:continue
        verts,faces=np.unique(f[pieces==i],return_inverse=True)
        ps=xyz[verts]
        faces=faces.reshape(-1,3)
        local=np.array(outline)
        border,lines=np.unique(local[:,:2],return_inverse=True)
        xy=flatten(ps,faces,np.searchsorted(verts,border))
        parts.append(dict(xy=xy[np.searchsorted(verts,border)].round(2).tolist(),
                          edges=np.column_stack((lines.reshape(-1,2),local[:,2])).tolist(),
                          center=np.rint(ps.mean(0)).astype(int).tolist()))
    return parts


def chart(key,layer):
    meta,p,faces,bits=read(key,layer)
    original=np.arange(len(p))
    for i in meta['duplicates']:original[i]=original[i-1]
    groups={}
    for g in meta['batches']:
        addition=g.get('part') in ('placket','underlap','cuff','facing')
        if g['kind']!='cloth' and not addition:continue
        name=g['piece']
        if name in ('spats','towel','scarf','cravat','cape'):continue
        start=g['offset']//3
        ix=np.arange(start,start+g['count']//3)
        if addition or name=='skirt' or (bits[ix]>7).any():
            groups.setdefault(name,[]).extend(ix)
    result={}
    for name,ix in groups.items():
        parts=split(p,original[faces[ix]],bits[ix])
        print(key,name,len(parts),[part['center'] for part in parts],flush=True)
        result[name]=parts
    return result


if __name__=='__main__':
    result={key:{**chart(key,'Coat'),**chart(key,'Training')} for key in actors}
    (studio/'models/cuts.js').write_text('const cutAtlas='+json.dumps(result,separators=(',',':'))+'\n',encoding='utf8')
