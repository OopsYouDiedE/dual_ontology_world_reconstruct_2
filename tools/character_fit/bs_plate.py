"""Evaluate the solver's actual quadratic patches for the comparison plate."""
from pathlib import Path
import json,sys,re,subprocess
import numpy as np
from scipy.interpolate import BSpline
from PIL import Image,ImageDraw,ImageFont
root=Path(__file__).resolve().parents[2]
def basis(n,t):
    return BSpline.design_matrix(t*(n-2),np.r_[0,0,np.arange(n-1),n-2,n-2],2).toarray()
def evaluate(c,y,x):
    return np.einsum('ki,ijl,mj->kml',basis(len(c),y),c,basis(c.shape[1],x),optimize=True)
def array(path):
    return np.array([json.loads(line[2:]) for line in path.read_text().splitlines() if line.startswith('- [')])
def convert(folder,step,output=None,residual=None):
    output=output or folder
    shapes=json.loads((folder/'layout.json').read_text())
    text=(folder/f'steps/step_{step}.yaml').read_text()
    obj=(folder/f'ipc_surf/surf_{step}.obj').read_text().splitlines()
    raw=np.array([r.split()[1:] for r in obj if r.startswith('v ')],float)
    blocks=text.split('    control_nodes:\n')[1:]
    assert len(blocks)==len(shapes)
    linear=[(int(y),int(x)) for x,y in re.findall(r'linear_resolution:\s+x: (\d+)\s+y: (\d+)',(folder/'config.yaml').read_text())]
    vertices=[];tri=[];bits=[];controls=[];strain=[];bends=[];off=0
    for k,((i,h,w),block) in enumerate(zip(shapes,blocks)):
        vals=re.findall(r'^        - ([-+.0-9eE]+)$',block.split('    est_velocity:')[0],re.M)
        p=np.array(vals,float).reshape(h,w,3)
        controls.append(p)
        cy,cx=linear[k]
        check=evaluate(p,np.linspace(0,1,cy),np.linspace(0,1,cx))
        err=np.max(abs(check.reshape(-1,3)-raw[off:off+cy*cx]))
        assert err<.00001,err
        off+=cy*cx
        q=array(folder/f'models/flat{k}.yaml').reshape(h,w,2)
        y,x=[np.linspace(0,1,(m-2)*3+1) for m in (h,w)]
        r=evaluate(p,y,x)
        rest=evaluate(q,y,x)
        for a in (0,1):
            length=lambda z:np.linalg.norm(np.diff(z,axis=a),axis=2)
            strain.extend(abs(length(r)/length(rest)-1).ravel()*100)
        if i in (4,5):
            d=np.diff(r,axis=0)
            d/=np.linalg.norm(d,axis=2,keepdims=True)
            bends.extend(np.degrees(np.arccos(np.clip((d[1:]*d[:-1]).sum(2),-1,1))).ravel())
        g=np.arange(len(vertices),len(vertices)+len(y)*len(x)).reshape(len(y),len(x))
        vertices.extend(r.reshape(-1,3))
        quad=np.stack([g[:-1,:-1],g[:-1,1:],g[1:,1:],g[1:,:-1]],axis=2).reshape(-1,4)
        if i in (3,5,9):quad=quad[:,[0,3,2,1]]
        tri.extend(quad[:,[0,1,2,0,2,3]].reshape(-1,3))
        bits.extend([3,6]*len(quad))
    gaps=[]
    peak={}
    for file in sorted((folder/'seam').glob('*.yaml')):
        i,j=map(int,file.stem[1:].split('_'))
        def at(k,u,v):
            c=controls[k]
            return np.einsum('ri,ijl,rj->rl',basis(len(c),v),c,basis(c.shape[1],u),optimize=True)
        u,v,a,b=array(file).T
        pair=np.linalg.norm(at(i,u,v)-at(j,a,b),axis=1)*1000
        gaps.extend(pair)
        peak[file.stem]=max(pair)
    fallbacks=0
    if residual is None:
        log=(folder/'run.log').read_text(errors='replace')
        if re.search(r'\bnan\b',log,re.I):raise ValueError('nonfinite')
        fallbacks=log.count('reach max iter.')
        residual=float(re.findall(r'residue: ([0-9.e+-]+)',log)[-1])
    np.array(vertices,'<f4').tofile(output/'cloth.xyz')
    np.array(tri,'<u4').tofile(output/'cloth.tri')
    np.array(bits,'u1').tofile(output/'cloth.edges')
    with (output/'shirt.obj').open('w') as out:
        np.savetxt(out,vertices,fmt='v %.9f %.9f %.9f')
        np.savetxt(out,np.array(tri)+1,fmt='f %d %d %d')
    metrics=dict(peak_pair=max(peak,key=peak.get),contact_nodes=off,controls=sum(h*w for _,h,w in shapes),edge_p90_pct=np.percentile(strain,90),seam_p95_mm=np.percentile(gaps,95),
                 max_gap_mm=max(gaps),sleeve_turn_p90_deg=np.percentile(bends,90),
                 quad_fallbacks=fallbacks,last_residue=residual)
    if output==folder:print(folder.name,metrics)
    (output/'metrics.json').write_text(json.dumps(metrics,indent=2))
    return metrics

if __name__=='__main__':
    base=root/'artifacts/figure_fit/lab'/sys.argv[1]
    step=int(sys.argv[2])
    names=sys.argv[3:] or ['light','plain','stiff']
    rows=[convert(base/name,step) for name in names]
    subprocess.run(['node',str(Path(__file__).with_suffix('.cjs')),base,*names],check=True)
    pic=Image.open(base/'plate.png')
    im=Image.new('RGB',(pic.width,pic.height+148),'#f6f1e7')
    im.paste(pic,(0,102))
    pen=ImageDraw.Draw(im)
    for i,(name,row) in enumerate(zip(names,rows)):
        title={'light':'柔软    0.03 MPa','plain':'中等    0.50 MPa','stiff':'硬挺    5.00 MPa'}[name]
        for y,s,txt in [(34,30,title),(77,21,f"袖片纵向转角 P90    {row['sleeve_turn_p90_deg']:.2f}°"),(im.height-24,20,f"缝点间距 P95    {row['seam_p95_mm']:.2f} mm")]:
            pen.text((i*700+350,y),txt,font=ImageFont.truetype('msyh.ttc',s),fill='#203747',anchor='mm')
    im.save(base/'comparison.png')
    wire=im.copy()
    wire.paste(Image.open(base/'wire.png'),(0,102))
    wire.save(base/'mesh.png')
    im.thumbnail((1050,900))
    im.save(base/'preview.png')
