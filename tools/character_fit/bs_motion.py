"""Drive BS-Cloth using calibrated SOMA-X poses, starting with a relaxed A pose."""
import sys,shutil,subprocess,re,time,os
from pathlib import Path
import numpy as np
from detective_net import work,v
from scipy.spatial import cKDTree
lab=work/'lab'
exe=lab/'bscloth/B-Spline-IPC/dll/garment.exe'
tag,name=sys.argv[1:3]
assert tag.isalnum() and name in ['wave','brace','signature','walk']
seed=os.environ.get('BS_SEED','bs07')
assert seed.isalnum()
source=lab/seed/'plain'
folder=lab/tag/name
folder.mkdir(parents=True,exist_ok=False)
for k in ['models','seam']:shutil.copytree(source/k,folder/k)
shutil.copy(source/'layout.json',folder)
frames=folder/'models/poses'
frames.mkdir()
n=int(sys.argv[3]) if len(sys.argv)>3 else 10
duration=float(sys.argv[4]) if len(sys.argv)>4 else .25
assert 0<duration<=3
assert n>=10 and n%10==0
subprocess.run(['node',Path(__file__).with_suffix('.cjs'),folder,name,str(n)],check=True)
lines=(source/'models/body.obj').read_text().splitlines()
ref=np.array([r.split()[1:] for r in lines if r.startswith('v ')],float)
faces='\n'.join(r for r in lines if r.startswith('f '))+'\n'
dist,idx=cKDTree(v).query(ref*1000)
assert max(dist)<.001
for j in range(n+1):
    delta=np.fromfile(folder/f'{j}.bin','<f4').reshape(-1,3)
    with (frames/f'{j}.obj').open('w') as out:
        np.savetxt(out,ref+delta[idx],fmt='v %.9f %.9f %.9f')
        out.write(faces)
blocks=(source/'steps/step_6.yaml').read_text().split('    control_nodes:\n')[1:]
assert len(blocks)==12
for k,b in enumerate(blocks):
    a=np.array(re.findall(r'^        - ([-+.0-9eE]+)$',b.split('    est_velocity:')[0],re.M),float).reshape(-1,3)
    np.savetxt(folder/f'models/start{k}.yaml',a,fmt='- [%.12f, %.12f, %.12f]')
cfg=(source/'config.yaml').read_text().replace('max_steps: 6',f'max_steps: {n+1}').replace('timestep: 0.008',f'timestep: {duration/n:.12f}').replace('fixed_trig_meshes:\n  - name: body',f'''animated_meshes:
  directory: poses
  pattern: "@"
  length: {n+1}
  diff: 0.0001
  stiffness: 5000.0
  transformations: []''')
assert 'animated_meshes:' in cfg and 'fixed_trig_meshes:' not in cfg
assert f'max_steps: {n+1}\n' in cfg and 'timestep: 0.008\n' not in cfg
(folder/'config.yaml').write_text(cfg)
with (folder/'run.log').open('wb') as out:
    with subprocess.Popen([exe],cwd=folder,stdout=out,stderr=subprocess.STDOUT) as proc:
        start=time.monotonic()
        while proc.poll() is None:
            time.sleep(1)
            with (folder/'run.log').open('rb') as log:
                if b'type_error' in log.read(65536) or time.monotonic()-start>max(1600,40*n):
                    proc.kill()
                    raise RuntimeError('Invalid config or timeout')
        assert proc.returncode==0 and (folder/f'ipc_surf/surf_{n+1}.obj').exists()
