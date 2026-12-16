"""Run BS-Cloth in a new folder; never let the solver clean an existing case."""
from pathlib import Path
import subprocess,sys,shutil,os
lab=Path(__file__).resolve().parents[2]/'artifacts/figure_fit/lab'
seed=lab/'bs07/plain'
def prepare(key):
    if not key.isalnum():raise ValueError(key)
    dst=lab/'clothTrial'/key
    dst.mkdir(parents=True,exist_ok=False)
    for name in ['models','seam']:shutil.copytree(seed/name,dst/name)
    for name in ['layout.json','config.yaml']:shutil.copy(seed/name,dst/name)
    return dst
if __name__=='__main__':
    dst=prepare(sys.argv[1])
    exe=lab/'bscloth/B-Spline-IPC/dll/localSeams.exe'
    with (dst/'run.log').open('w') as f:
        subprocess.run([exe],cwd=dst,stdout=f,stderr=subprocess.STDOUT,check=True,
                       env=dict(os.environ,OPENBLAS_NUM_THREADS='1'),timeout=480)
    from bs_plate import convert
    convert(dst,6)
