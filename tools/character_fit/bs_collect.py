"""Verify matched conditions before publishing the BS-Cloth experiment."""
import hashlib,json,sys,re,zipfile,shutil
from pathlib import Path
import numpy as np
root=Path(__file__).resolve().parents[2]
folder=root/'artifacts/figure_fit/lab'/sys.argv[1]
out=root/'docs/design/character_fit/evidence'
names=['light','plain','stiff']
results={}
def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()
def vec(path):
    return np.array([line.split()[1:] for line in path.read_text().splitlines() if line.startswith('v ')],float)
for i,name in enumerate(names):
    p=folder/name
    cfg=(p/'config.yaml').read_text()
    steps=int(re.search('max_steps: (\\d+)',cfg)[1])
    bend=float(re.search('bending_youngs_modulus: (.+)',cfg)[1])
    assert bend==[30000.,500000.,5000000.][i]
    setup=(re.sub('bending_youngs_modulus: .*','',cfg),
           {str(file.relative_to(p)):digest(file) for part in ('models','seam') for file in (p/part).glob('*')},
           digest(p/'ipc_surf/start.obj'))
    if i==0: reference=setup
    assert setup==reference
    r=json.loads((p/'metrics.json').read_text())
    r.update(json.loads((p/'collisions.json').read_text()))
    assert r['body_drift']==0 and r['quad_fallbacks']==0
    r.update(bending_youngs_modulus=bend,steps=steps)
    log=(p/'run.log').read_text(errors='replace')
    residuals={}
    for event in re.finditer(r'BSIPC: (step (\d+)|residue: ([\d.e+-]+))',log):
        if event[2]: cur=int(event[2])
        elif event[3]: residuals[cur]=float(event[3])
    r['last_residual_per_step']=list(residuals.values())
    v=vec(p/'shirt.obj')
    ref=vec(folder/'plain/shirt.obj')
    assert v.shape==ref.shape and np.isfinite(v).all()
    r['display_points']=len(v)
    r['vs_plain_p95_mm']=float(np.percentile(np.linalg.norm(v-ref,axis=1)*1000,95))
    print(name,r)
    results[name]=r
with zipfile.ZipFile(folder/'detective-bs-cloth.zip','w',zipfile.ZIP_DEFLATED) as z:
    for name in names:
        p=folder/name
        for item in ['shirt.obj','config.yaml','layout.json',f'steps/step_{steps}.yaml']:
            z.write(p/item,name+'/'+item)
        for pat in ['models/*','seam/*']:
            for item in p.glob(pat):z.write(item,name+'/'+str(item.relative_to(p)))
    z.writestr('metrics.json',json.dumps(results,indent=2))
(out/'bs-cloth-results.json').write_text(json.dumps(results,indent=2)+'\n')
shutil.copyfile(folder/'mesh.png',out/'bs-cloth-wire.png')
shutil.copyfile(folder/'comparison.png',out/'bs-cloth.png')
