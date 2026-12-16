"""Replay identical material, topology and solver input with an exact support null space."""
from pathlib import Path
import os,shutil,sys,re,subprocess,json
os.environ['OPENBLAS_NUM_THREADS']='1'
from fem import controls,exe,work,norm,np

def summary(d,steps):
    cfg=(d/'config.yaml').read_text()
    ids=[]
    start=np.load(d/'placement.npz')['start']
    base=0
    for q in cfg.split('  - resolution:')[1:]:
        sx,sy=map(int,re.findall(r': (\d+)',q)[:2])
        if 'fixed_nodes:' in q:
            ids.extend(base+np.array(json.loads(q.split('fixed_nodes: ')[1].splitlines()[0])))
        base+=sx*sy
    assert base==len(start)
    log=(d/'run.log').read_text(errors='replace')
    drift=[]
    for j in range(1,steps+1):
        drift.append(float(norm(controls(d,j)[ids]-start[ids]).max()))
    return dict(anchors=len(ids),steps=steps,peak_mm=round(max(drift),7),
                per_step_mm=[round(q,7) for q in drift],
                ls_limits=log.count('Line search: reached max iterations'),
                ccd_limits=log.count('CCD max iterations reached'),
                pre_ccd=log.count('intersect [pre-LS CCD]'),
                residual=float(re.findall(r'residue: ([0-9.e+-]+)',log)[-1]))
def compare(old,new):
    new.mkdir(exist_ok=False,parents=True)
    for f in ['placement.npz','config.yaml']:shutil.copyfile(old/f,new/f)
    for f in ['models','seam']:shutil.copytree(old/f,new/f)
    steps=int(re.search('max_steps: ([0-9]+)',(old/'config.yaml').read_text())[1])
    print(old.name,summary(old,steps),flush=True)
    with (new/'run.log').open('wb') as log:
        subprocess.run([exe.with_name('atelierFixed.exe')],cwd=new,check=True,stdout=log,stderr=subprocess.STDOUT,timeout=1200)
    result=dict(case=old.name,baseline=summary(old,steps),locked=summary(new,steps))
    print(result['locked'],flush=True)
    (new/'comparison.json').write_text(json.dumps(result,indent=2)+'\n')
    assert result['locked']['peak_mm']<.001
if __name__=='__main__':
    for key in sys.argv[2:]:compare(work/key,work/sys.argv[1]/key)
