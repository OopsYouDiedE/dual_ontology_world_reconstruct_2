"""Fit existing clothes over the calibrated neutral pose. Run inside Blender."""
import base64
import gzip
import json
from pathlib import Path

import numpy as np
from mathutils.bvhtree import BVHTree

root=Path(__file__).resolve().parents[2]
studio=root/'docs/design/character_fit'
work=root/'artifacts/figure_fit'
cast=('detective','hale','quer','lucian')


def tree(v,f):
    return BVHTree.FromPolygons(v.tolist(),f.tolist(),all_triangles=True)


def adjacency(v,f):
    # Coincident UV seam copies must receive exactly the same displacement.
    _,indices,remap=np.unique(np.round(v,3),axis=0,return_index=True,return_inverse=True)
    remap=remap.ravel()
    links=remap[f]
    a=links.ravel()
    b=np.roll(links,1,axis=1).ravel()
    a,b=np.r_[a,b],np.r_[b,a]
    counts=np.maximum(1,np.bincount(a,minlength=len(indices)))[:,None]
    def blur(d,n):
        q=d[indices]
        for _ in range(n):
            adj=np.column_stack([np.bincount(a,weights=k[b],minlength=len(q)) for k in q.T])
            q=.36*q+.64*adj/counts
        return q[remap]
    return blur


def clear(v,f,surface,gap):
    blur=adjacency(v,f)
    for n in [6,5,4,3,2,1,0]:
        step=np.zeros_like(v)
        for i,p in enumerate(v):
            hit,normal,_,dist=surface.find_nearest(p)
            if dist>80:continue
            signed=np.dot(p-hit,normal)
            if signed<gap:
                step[i]=np.array(normal)*min(18,gap-signed)
        if not np.any(step):break
        v+=blur(step,n)
    return v


def plugs(f,edges,hits):
    # Recover original polygons across tessellation diagonals. Open the
    # filled ends of tubes at the ankles, waist, wrists and neck only.
    links=[set() for _ in f]
    shared={}
    for i,t in enumerate(f):
        for j in range(3):
            if edges[i] & (1<<j):continue
            a,b=t[j],t[(j+1)%3]
            other=shared.setdefault((min(a,b),max(a,b)),i)
            links[i].add(other)
            links[other].add(i)
    skip=set()
    for start in hits:
        if start in skip:continue
        pending=[start]
        found=set()
        while pending:
            i=pending.pop()
            if i not in found:
                found.add(i)
                pending.extend(links[i]-found)
        if len(found)>8:skip.update(found)
    return sorted(skip)


def refine(v,f,skin):
    # Vertex tests alone miss long edges crossing the skin.
    for _ in range(10):
        hits=np.unique([b for a,b in skin.overlap(tree(v,f))]).astype(int)
        if not len(hits):break
        d=np.zeros_like(v)
        for t in f[hits]:
            sample=v[t].mean(0)
            hit,n,_,dist=skin.find_nearest(sample)
            if dist>15:continue
            move=np.array(n)*max(1,min(4,4-np.dot(sample-hit,n)))
            for j in t:
                if np.linalg.norm(d[j])<np.linalg.norm(move):d[j]=move
        v+=d


def pack(d):
    data=np.rint(d*10).astype('<i2').tobytes()
    return base64.b64encode(gzip.compress(data,compresslevel=9,mtime=0)).decode()


def prepare(key):
    file=work/('dress_'+key)
    p=np.fromfile(file.with_suffix('.bin'),'<f4').reshape(-1,3).astype(float)*1000
    source=json.loads(file.with_suffix('.json').read_text())
    faces={k:np.array(a).reshape(-1,3) for k,a in source['pieces'].items()}
    surface=tree(p,faces.pop('body'))
    result=np.zeros_like(p)
    loose=np.zeros_like(p)
    pressed=np.zeros_like(p)
    omit=[]
    for name,tri in faces.items():
        ids,local=np.unique(tri,return_inverse=True)
        f=local.reshape(-1,3)
        x=p[ids].copy()
        links=np.array(source['triangles'][name])
        gap={'tee':6,'shorts':6,'shirt':6,'vest':12 if key=='lucian' else 5,
             'overalls':12,'jacket':14 if key=='hale' else 19,'coat':19,'pants':9,'culottes':10,'belt':17,
             'stockings':4,'spats':10,'shoes':5,'towel':18,'tie':12,'scarf':24,
             'cape':24,'cravat':15}[name]
        top=name=='shirt' or (key=='hale' and name=='vest')
        if key=='hale' and name=='vest':
            x[:,2]-=np.clip((1220-x[:,2])/100,0,1)*52
        if name in ('pants','culottes'):
            # Raise the waistband clear of the tucked front and side seams.
            w=np.clip((x[:,2]-np.max(x[:,2])+85)/55,0,1)
            x[:,:2]*=1+w[:,None]*.048
        if key=='lucian' and name=='shirt':
            # Keep the collar below the jaw, including its narrow front stitch.
            x[:,2]-=np.clip((x[:,2]-1530)/100,0,1)*51
        if key=='detective' and name=='coat':
            x[:,1]-=19*np.clip((142-np.abs(x[:,0]))/100,0,1)*np.clip(-x[:,1]/80,0,1)*np.clip((1440-x[:,2])/100,0,1)*np.clip((x[:,2]-900)/230,0,1)
        before=surface.overlap(tree(x,f))
        caps=plugs(f,links[:,1],{b for a,b in before})
        omit.extend(links[caps,0].tolist())
        f=np.delete(f,caps,axis=0)
        clear(x,f,surface,gap)
        refine(x,f,surface)
        # Recheck after rounding to the published 0.1 mm displacement grid.
        x=p[ids]+np.round(x-p[ids],1)
        refine(x,f,surface)
        result[ids]=x-p[ids]
        if top:
            # Shirts were originally modelled only as far as the trouser waist.
            # Relax the hem before tucking, keeping wrists and shoulders fixed.
            hem={'detective':1086,'quer':1059,'hale':1066,'lucian':1207}[key]
            length={'detective':125,'quer':114,'hale':95,'lucian':159}[key]
            w=np.clip((hem+148-p[ids,2])/148,0,1)*np.clip((217-np.abs(p[ids,0]))/57,0,1)
            q=x.copy()
            q[:,2]-=w*length
            q[:,:2]*=1+w[:,None]*.19
            clear(q,f,surface,6)
            refine(q,f,surface)
            print('loose',name,len(surface.overlap(tree(q,f))),flush=True)
            loose[ids]=q-x
        if top or name=='tie':
            # Ease in the shirt under sleeves and lapels. Leave collar points
            # and cuff edges free and avoid drawing the cloth into the armpit.
            q=x.copy()
            d=np.zeros_like(x)
            for j,v in enumerate(x):
                hit,n,_,dist=surface.find_nearest(v)
                if dist>65:continue
                weight=np.clip((dist-5)/max(.1,dist),0,1)
                d[j]=(np.array(hit)-v)*weight
            q+=adjacency(x,f)(d,2)*.93
            clear(q,f,surface,4 if top else 8)
            refine(q,f,surface)
            print('pressed',name,len(surface.overlap(tree(q,f))),flush=True)
            pressed[ids]=q-x
            if name=='shirt':
                w=np.clip((hem+108-p[ids,2])/90,0,1)*np.clip((220-np.abs(p[ids,0]))/40,0,1)
                tucked=x+w[:,None]*(q-x)
                clear(tucked,f,surface,3)
                refine(tucked,f,surface)
                result[ids]=tucked-p[ids]
                loose[ids]+=x-tucked
                pressed[ids]+=x-tucked
        print(key,name,len(before),'->',len(surface.overlap(tree(x,f))),'caps',len(caps),flush=True)
    data=dict(base=pack(result),loose=pack(loose),pressed=pack(pressed),omit=sorted(omit))
    if key=='quer':
        data['feet']=sock_feet(p[np.unique(source['pieces']['body'])],surface)
    return data


def sock_feet(body,surface):
    # The old calf tubes ended inside the boots. Extend them around the heel
    # and toes with a separate knit shell for the barefoot step.
    import bmesh
    positions=[]
    indices=[]
    for sign in (-1,1):
        foot=body[(body[:,2]<148)&(body[:,0]*sign>0)].copy()
        for bottom,top in ((0,85),(62,148)):
            q=foot[(foot[:,2]>=bottom)&(foot[:,2]<=top)]
            bm=bmesh.new()
            for pt in q:
                for axis in (0,1,2):
                    for side in (-1,1):
                        p=pt.copy()
                        p[axis]+=side*(4 if axis!=2 else 2)
                        bm.verts.new(p)
            bmesh.ops.convex_hull(bm,input=list(bm.verts))
            active=[face for face in bm.faces if not (
                (bottom and face.normal.z<-.75 and face.calc_center_median().z<74) or
                (face.normal.z>.8 and face.calc_center_median().z>top-10))]
            bmesh.ops.triangulate(bm,faces=active)
            used={}
            for face in bm.faces:
                h=face.calc_center_median().z
                if (bottom and face.normal.z<-.75 and h<74) or (face.normal.z>.8 and h>top-10):continue
                for vert in face.verts:
                    if vert not in used:
                        used[vert]=len(positions)
                        positions.append(list(vert.co))
                    indices.append(used[vert])
            bm.free()
    v=np.array(positions)
    f=np.array(indices).reshape(-1,3)
    clear(v,f,surface,2.5)
    refine(v,f,surface)
    return dict(v=np.rint(v.ravel()*10).astype(int).tolist(),tri=indices)


records={key:prepare(key) for key in cast}
(studio/'models/dress_clearance.js').write_text(
    '// Generated by dress_clearance.py. Gzip int16, tenth millimetres.\n'
    'const dressClearance='+json.dumps(records,separators=(',',':'))+'\n'
    "if(typeof module!=='undefined')module.exports=dressClearance\n",encoding='utf8')
