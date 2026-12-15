"""Independent draped panels, matched stitch lines and a local strain projection."""
import json
import bpy
import numpy as np


def attr(me,name,domain,kind,values):
    a=me.attributes.get(name) or me.attributes.new(name,kind,domain)
    dtype={'FLOAT':'f','BOOLEAN':bool,'INT':'i'}[kind]
    a.data.foreach_set('value',np.asarray(values,dtype=dtype))


def stitch(ob,me,xyz,faces,panels,darts):
    # Each corner has an independent ID until its own pattern piece is built.
    # First connect only edges internal to that piece. The two sides of the
    # underarm cut of a one-piece sleeve also remain separate at this stage.
    links={}
    ids=np.asarray(faces,dtype=int).ravel()
    parent=list(range(len(ids)))
    def root(a):
        while parent[a]!=a:
            parent[a]=parent[parent[a]]
            a=parent[a]
        return a
    def connect(a,b):
        assert ids[a]==ids[b]
        parent[root(a)]=root(b)
    for i,f in enumerate(faces):
        for j,a in enumerate(f):
            b=f[(j+1)%4]
            edge=tuple(sorted((a,b)))
            links.setdefault(edge,[]).append((4*i+j,4*i+(j+1)%4))
    joins={}
    for edge,sides in links.items():
        assert len(sides)<=2
        if len(sides)==1:continue
        (a,b),(c,d)=sides
        if panels[a//4]!=panels[c//4] or edge in darts:
            joins[edge]=(a,b,c,d)
        else:
            connect(a,d)
            connect(b,c)
    _,first,loops=np.unique([root(i) for i in range(len(ids))],return_index=True,return_inverse=True)
    cut=bpy.data.meshes.new('Cut | '+ob.name)
    cut.from_pydata(xyz[ids[first]].tolist(),[],loops.reshape(-1,4).tolist())
    cut.update()
    ordered=sorted(set(panels))
    labels=[ordered.index(k)+1 for k in panels]
    attr(cut,'cut_id','FACE','INT',labels)
    attr(cut,'assembled_vertex','POINT','INT',ids[first])
    stitch_id={}
    for number,(a,b,c,d) in enumerate(joins.values(),1):
        for u,v in [(a,b),(c,d)]:
            key=tuple(sorted((loops[u],loops[v])))
            assert key not in stitch_id
            stitch_id[key]=number
        connect(a,d)
        connect(b,c)
    # Paired boundary edges are the only way a sleeve, yoke or leg can join.
    # Preserve the original index order used by the skinning and UV fields.
    roots,first_final,inverse=np.unique([root(i) for i in range(len(ids))],
                                        return_index=True,return_inverse=True)
    assert len(roots)==len(xyz),(ob.name,len(roots),len(xyz))
    assembled=ids[first_final][inverse]
    assert np.array_equal(assembled,ids)
    final=np.empty_like(xyz)
    final[ids[first_final]]=np.asarray([v.co[:] for v in cut.vertices])[loops[first_final]]
    me.from_pydata(final.tolist(),[],assembled.reshape(-1,4).tolist())
    me.update()
    attr(cut,'stitch_pair','EDGE','INT',[stitch_id.get(tuple(sorted(e.vertices)),0) for e in cut.edges])
    for e in me.edges:e.use_seam=tuple(sorted(e.vertices)) in joins
    attr(me,'cut_id','FACE','INT',labels)
    ob['cut_mesh']=cut
    ob['cut_names']=json.dumps(ordered)
    ob['stitch_count']=len(joins)


def measure(c,ob):
    me=ob.data
    v=np.array([x.co[:] for x in me.vertices])
    edges=np.array([e.vertices[:] for e in me.edges])
    seam=np.array([e.use_seam for e in me.edges])
    cloth=ob['panel']
    knit=cloth in ('Tank top','Tucked vest','Cotton jersey','Training shorts')
    ob['fabric']='jersey' if knit else 'woven'
    # Keep the final assembled positions after vest clearance. The tucked
    # daywear variant has the same cuts but a different rest surface.
    if cloth=='Tucked vest':ob['cut_mesh']=ob['cut_mesh'].copy()
    cut=ob['cut_mesh']
    index=np.empty(len(cut.vertices),'i')
    cut.attributes['assembled_vertex'].data.foreach_get('value',index)
    cut.vertices.foreach_set('co',v[index].astype('f').ravel())
    length=np.linalg.norm(v[edges[:,0]]-v[edges[:,1]],axis=1)
    band=np.zeros(len(v),bool)
    band[edges[seam].ravel()]=True
    flex=np.where(seam,4.,np.where(band[edges].any(axis=1),1.8,1.))
    attr(me,'rest_m','EDGE','FLOAT',length)
    attr(me,'bend_factor','EDGE','FLOAT',flex)
    attr(me,'strain_limit','EDGE','FLOAT',np.where(seam,.095 if knit else .035,.22 if knit else .09))
    # The source cuts remain directly inspectable in a disabled collection.
    library=bpy.data.collections.get('Unsewn panels')
    if not library:
        library=bpy.data.collections.new('Unsewn panels')
        bpy.context.scene.collection.children.link(library)
        library.hide_render=True
        library.hide_viewport=True
    item=bpy.data.objects.new('Cut | '+ob.name,cut)
    item.hide_render=True
    item['cut_names']=ob['cut_names']
    item['assembled']=ob.name
    library.objects.link(item)


def read_field(me,key):
    array=np.empty(len(me.edges),'f')
    me.attributes[key].data.foreach_get('value',array)
    return array


def project(ob,rest,pose):
    """Project stretch and bending constraints in drawing units for a fitted pose."""
    me=ob.data
    edges=np.array([e.vertices[:] for e in me.edges])
    f=np.array([p.vertices[:] for p in me.polygons])
    limit=read_field(me,'strain_limit')
    bend=read_field(me,'bend_factor')
    # Opposite vertices across a stitch resist a hinge folding flat. Include
    # a weaker strip one row away and panel diagonals for in-plane shear.
    opposite={}
    for face in f.tolist():
        for i,a in enumerate(face):
            b=face[(i+1)%4]
            opposite.setdefault(tuple(sorted((a,b))),[]).append(face[(i+2)%4])
    bridge=[]
    stiffness=[]
    for edge,k in zip(edges,bend):
        pair=opposite[tuple(sorted(edge))]
        if len(pair)==2:
            bridge.append(pair)
            stiffness.append(.11*k)
    knit=ob['fabric']=='jersey'
    axial=np.where(bend==4,1.,.47)
    bars=np.concatenate([edges,f[:,[0,2]],f[:,[1,3]],bridge])
    a,b=bars.T
    length=np.linalg.norm(rest[a]-rest[b],axis=1)
    allowance=np.r_[limit,np.full(len(f)*2,.26 if knit else .135),np.zeros(len(bridge))]
    strength=np.r_[axial,np.full(len(f)*2,.24),stiffness]
    count=np.bincount(bars.ravel(),np.repeat(strength,2))
    q=pose.copy()
    for _ in range(46):
        d=q[b]-q[a]
        size=np.maximum(np.linalg.norm(d,axis=1),1e-8)
        error=size-length
        force=error-np.clip(error,-length*allowance,length*allowance)
        change=d*(force*strength/size)[:,None]
        delta=np.column_stack([np.bincount(a,g,minlength=len(q))-np.bincount(b,g,minlength=len(q)) for g in change.T])
        q+=.86*delta/count[:,None]+.013*(pose-q)
    # Tighten stitch lengths after the softer area solve. Spread corrections
    # into adjacent cloth, otherwise a hard seam wrinkles the very next row.
    pinned=np.flatnonzero(bend==4)
    i,j=edges[pinned].T
    degree=np.maximum(1,np.bincount(np.r_[i,j],minlength=len(q)))
    size0=length[pinned]
    low=size0*(1-limit[pinned]*.80)
    high=size0*(1+limit[pinned]*.80)
    for _ in range(450):
        d=q[j]-q[i]
        size=np.maximum(1e-8,np.linalg.norm(d,axis=1))
        step=d*((size-np.clip(size,low,high))/size)[:,None]
        q+=.81*np.column_stack([np.bincount(i,g,minlength=len(q))-np.bincount(j,g,minlength=len(q)) for g in step.T])/degree[:,None]
    a,b=np.concatenate([edges,edges[:,::-1]]).T
    valence=np.bincount(a)
    extra=q-pose
    free=np.ones(len(q))
    free[edges[pinned].ravel()]=0
    for _ in range(19):
        avg=np.column_stack([np.bincount(a,g[b]) for g in extra.T])/valence[:,None]
        extra+=.84*free[:,None]*(avg-extra)
    # A seam target cannot take precedence over keeping a valid embedded
    # surface. Backtrack locally at folds and on the inner waistcoat.
    if ob['panel']=='Shirt' and ob['piece'] in ('Bloused shirt','Shirtsleeves'):
        w=np.array([v.value for v in me.attributes['sleeve_side'].data])
        extra*=np.minimum(1,np.abs(w[:,None])*3.6)
    unbounded=collision_limit(ob,rest,pose,extra,edges,f)
    return tension(unbounded,edges[pinned],rest,limit[pinned]*.92)


def tension(q,edges,rest,limits):
    # Smooth monotone spatial corrections. Neighbouring points inside the
    # same short fold are moved together, not pulled past one another.
    q=q.copy()
    a,b=edges.T
    initial=np.linalg.norm(rest[a]-rest[b],axis=1)
    for _ in range(150):
        d=q[b]-q[a]
        lengths=np.linalg.norm(d,axis=1)
        error=lengths/initial-1-limits
        if error.max()<.0003:break
        use=np.argsort(error)[::-1]
        for k in use[:24]:
            if error[k]<=.0002:break
            u=q[a[k]]
            v=q[b[k]]
            center=.5*(u+v)
            direction=v-u
            size=np.linalg.norm(direction)
            if size<=initial[k]*(1+limits[k]):continue
            direction/=size
            delta=q-center
            r2=max(size*.97,5.)**2
            dist=np.einsum('ij,ij->i',delta,delta)/r2
            influence=np.exp(-dist)
            amount=min(.43,1.25*(1-initial[k]*(1+.96*limits[k])/size))
            q-=(amount*influence*(delta@direction))[:,None]*direction
    return q


def collision_limit(ob,rest,goal,delta,edges,faces):
    from mathutils.bvhtree import BVHTree
    adjacency=[set(face) for face in faces]
    raw=faces.tolist()
    weight=np.ones(len(rest))
    a,b=np.concatenate([edges,edges[:,::-1]]).T
    for trial in range(10):
        q=goal+weight[:,None]*delta
        bad=set()
        for t in np.linspace(1,1/12,12):
            v=(rest+t*(q-rest))*.002
            tree=BVHTree.FromPolygons(v.tolist(),raw)
            for i,j in tree.overlap(tree):
                if i<j and adjacency[i].isdisjoint(adjacency[j]):
                    bad.update(adjacency[i])
                    bad.update(adjacency[j])
        if not bad:
            ob['limited_points']=int((weight<1.).sum())
            return q
        idx=list(bad)
        weight[idx]*=.33 if trial<3 else 0.
        for _ in range(7):
            np.minimum.at(weight,a,weight[b]+.17)
    raise ValueError(('Cloth self intersection',ob.name,len(bad)))
