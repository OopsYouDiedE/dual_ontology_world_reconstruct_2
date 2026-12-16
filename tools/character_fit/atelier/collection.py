"""Assemble the fitted wardrobe and verify all contacts, including non-adjacent layers."""
from order import *
from strain import Material,relax
import shutil

def sequence(b,active=False):
    return ['shorts','tee'] if active else order[b.key]

def path(b,k):
    if k in ['shorts','tee']:return work/'lockactive'/b.key/'product'
    if k in inside_clothes(b):return foundation(b)
    return work/'tailored'/b.key

def surrounds(b):
    return [Obstacle(b.skin),Obstacle(b.shoes,'shoes','both'),
            Obstacle(merge(b.v,b.faces('hair')),'hair','both')]

def neighbor(q,v):
    return Obstacle(merge(v,q.tri),q.key,'both')

def verify(n,x,obs):
    m=watertest(n,x,obs)
    hits=[m[o.label] for o in obs]+[m['self']]
    assert not any(hits),(n.body.key,n.key,m)
    assert m['seam_mm'][-1]==0 and m['min_double_area']>0
    assert all(len(j.a)==len(j.b) for j in n.joins)
    assert all(orient2(n.flat[p.g]).min()>.05 for p in n.panels.values())
    return m

def current(b,items,folder):
    return {k:unpack(b,k,folder/'mesh') for k in items}

def read_pair(b,k,folder):
    key=b.key+'-'+k
    n,x=unpack(b,k,folder/'mesh')
    row=json.loads((folder/(key+'.json')).read_text(encoding='utf8'))
    assert row['pre_ccd']==row['ls_limits']==row['ccd_limits']==0
    assert row['positive_quads'] and row['paired_intervals']
    assert 0<=row['residual']<.025 and row['fixed_error_mm'][-1]<.001
    if 'relax' in row:
        x=np.load(folder/'mesh'/(key+'.npz'),allow_pickle=False)['draped']
        row.pop('relax')
        row['finish']=row.pop('before_relax')
    return n,x,row

def checkpoint(b,batch,folder,verbose=False):
    items=sequence(b,batch)
    catalog=current(b,items,folder)
    shared=surrounds(b)
    for k,(n,x) in catalog.items():
        obs=shared+[neighbor(q,v) for j,(q,v) in catalog.items() if j!=k]
        m=verify(n,x,obs)
        fmt=b.key+'-'+k
        with np.load(folder/'mesh'/(fmt+'.npz')) as data:
            initial=data['draped']
            assert np.array_equal(x[n.freezes],initial[n.freezes])
            assert np.array_equal(data['quads'],n.quad)
        solver=json.loads((folder/(fmt+'.json')).read_text(encoding='utf8'))
        assert solver['finish']==m
        mat=Material(n,initial)
        assert solver['relax']['initial']==mat.stat(mat.ref)
        assert np.allclose((n.mean@x)[n.group],x,atol=1.e-6)
        state=mat.stat((n.mean@x))
        assert state['rev']==0 and np.allclose(state['principal_pct'],solver['relax']['result']['principal_pct'],atol=.001)
        if verbose:print(fmt,'verified',m['edge_pct'],flush=True)
    return catalog

def assemble(b,batch,folder,source=None):
    items=sequence(b,batch)
    registry={k:read_pair(b,k,source or path(b,k)) for k in items}
    folder.mkdir(parents=True,exist_ok=True)
    common=surrounds(b)
    allmesh={k:neighbor(n,x) for k,(n,x,row) in registry.items()}
    for k,(n,x,row) in registry.items():
        obs=common+[ob for j,ob in allmesh.items() if j!=k]
        m=verify(n,x,obs)
        print('relax',b.key,k,m['edge_pct'],flush=True)
        mat=Material(n,x)
        y,record=relax(mat,obs)
        final=verify(n,y,obs)
        assert not record['result']['rev']
        print('  edges',final['edge_pct'],'principal',record['result']['principal_pct'],'moves',record['mm'],flush=True)
        allmesh[k]=neighbor(n,y)
        key=b.key+'-'+k
        # Keep the unmodified transfer in the archive alongside the final position.
        input_file=(source or path(b,k))/'mesh'/(key+'.npz')
        target=folder/'mesh'/(key+'.npz')
        target.parent.mkdir(parents=True,exist_ok=True)
        with np.load(input_file,allow_pickle=False) as data:
            data=dict(data)
        data.update(draped=x,xyz=y)
        np.savez_compressed(target,**data)
        row['relax']=record
        row['before_relax']=row['finish']
        row['finish']=final
        (folder/(key+'.json')).write_text(json.dumps(row,indent=2,ensure_ascii=False)+'\n',encoding='utf8')
        shutil.copyfile((source or path(b,k))/(key+'-flat.png'),folder/(key+'-flat.png'))
    return checkpoint(b,batch,folder)

def publish(b,batch,folder):
    items=sequence(b,batch)
    checkpoint(b,batch,folder)
    destination=out/'wardrobe'
    for k in items:
        label=b.key+'-'+k
        for name in [label+'-flat.png',label+'.json','mesh/'+label+'.npz']:
            (destination/name).parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(folder/name,destination/name)
    checkpoint(b,batch,destination,True)

if __name__=='__main__':
    tag,action,*keys=sys.argv[1:]
    for name in keys or actors:
        key,_,variant=name.partition('/')
        b=Body(key).take()
        for batch in [True,False]:
            if variant and (variant=='active')!=batch:continue
            folder=work/tag
            if action in ('fit','repeat'):assemble(b,batch,folder,None if action=='fit' else out/'wardrobe')
            elif action=='check':checkpoint(b,batch,out/'wardrobe',True)
            elif action=='publish':publish(b,batch,folder)
            else:raise ValueError(action)
