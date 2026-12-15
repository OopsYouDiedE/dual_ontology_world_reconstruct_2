"""Select by layer collisions, then original mesh edge strain, then self-intersections."""
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import sys,shutil,json,subprocess,re
import numpy as np
root=Path(__file__).resolve().parents[2]
out=root/'docs/design/character_fit/evidence'
tag,key=sys.argv[1:3]
base=root/'artifacts/figure_fit/lab'/tag
results={}
cases=['light','plain','stiff']
for case in cases:
    d=base/key/case
    stats=json.loads((d/'solver.json').read_text())
    stats.update(json.loads((d/(key+'-metrics.json')).read_text()))
    normalized=re.sub('bending_youngs_modulus: .*','',(d/'config.yaml').read_text())
    inputs=(normalized,{p.relative_to(d):p.read_bytes() for sub in ['models','seam'] for p in (d/sub).iterdir()})
    if case=='light':ref=inputs
    assert inputs==ref
    stats['pre_ls_intersection_warning']='intersect [pre-LS CCD]' in (d/'run.log').read_text(errors='replace')
    assert stats['steps']==6 and stats['residual']<.025
    results[case]=stats

def rank(k):
    r=results[k]
    return (sum(r.get(field,0) for field in ('body','shirt','trouser','shirt_skin','shirt_trouser')),
            r['edge_p90_pct'],r['nonadjacent_pairs'])

best=min(cases,key=rank)
print(key,best,results[best])
folder=base/key/best
if key=='trouser':
    initial=base/'initial'
    initial.mkdir(exist_ok=True)
    for part in ('trouser','shirt'):
        name=part+'.xyz'
        if not (initial/name).exists():shutil.copyfile(base/name,initial/name)
        shutil.copyfile(folder/name,base/name)
    (base/'selected.json').write_text(json.dumps(dict(trouser=best)))
else:
    assert (base/'trouser.xyz').read_bytes()==(base/'trouser'/json.loads((base/'selected.json').read_text())['trouser']/'trouser.xyz').read_bytes()

height=718 if key=='trouser' else 824
plate=Image.new('RGB',(1560,height+152),'#f4eee3')
draw=ImageDraw.Draw(plate)
for i,case in enumerate(cases):
    d=base/key/case
    subprocess.run(['node',str(Path(__file__).with_name('formal_render.cjs')),tag,key,case],check=True)
    img=Image.open(d/(key+'.png'))
    stats=results[case]
    y=300 if key=='trouser' else 18
    plate.paste(img.crop((0,y,520,y+height)),(520*i,76))
    for row,title in [(38,['柔软','中等','硬挺'][i]+f"    {stats['bend_pa']/1e6:g} MPa"+('    /    选用' if best==case else '')),
                      (height+112,f"边长变化 P90  {stats['edge_p90_pct']:.2f}%     衬衫相交  {stats['shirt']} 对")]:
        draw.text((520*i+260,row),title,anchor='mm',font=ImageFont.truetype('msyh.ttc',22),fill='#176c5d' if best==case else '#263849')
stem='formal-'+key
plate.save(out/(stem+'-compare.png'))
shutil.copyfile(folder/(key+'.png'),out/(stem+'.png'))
(out/(stem+'.json')).write_text(json.dumps(dict(selected=best,results=results),indent=2)+'\n')

# OBJ positions retain the zero-based JSON order within each garment, with original quad loops.
with (out/(stem+'.obj')).open('w',encoding='ascii') as obj:
    obj.write('# metres, Z up, front -Y. Separate garment pieces.\n')
    off=1
    for part in (['trouser','shirt'] if key=='trouser' else ['trouser','shirt','tailcoat']):
        src=folder if (folder/(part+'.xyz')).exists() else base
        p=np.fromfile(src/(part+'.xyz'),'<f4').reshape(-1,3)
        f=np.fromfile(src/(part+'.tri'),'<u4').reshape(-1,6)
        assert np.isfinite(p).all() and f.max()<len(p)
        assert np.array_equal(f[:,[0,2]],f[:,[3,4]])
        np.savetxt(obj,p,fmt='v %.8f %.8f %.8f')
        names=['shirt']*len(f) if part=='shirt' else json.loads((base/(part+'.parts')).read_text())[::2]
        assert len(names)==len(f)
        last=None
        for name,face in zip(names,f[:,[0,1,2,5]]+off):
            if last!=name:obj.write('o '+part+'_'+name+'\n')
            last=name
            obj.write('f %d %d %d %d\n'%tuple(face))
        off+=len(p)
