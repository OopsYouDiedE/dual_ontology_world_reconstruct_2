"""Reproduce the skirt and stocking isolation test, independent of the later ensemble."""
import os, sys, json
os.environ['OPENBLAS_NUM_THREADS']='1'
from body import Body, work, out, np, merge
from lower import skirt,stockings
from fem import fit,Obstacle,exe
from paper import draw
from scene import Scene,views,tile
from audit import watertest
from hashlib import sha256

def run(paths,solve):
    b=Body('quer').take()
    obs=[Obstacle(b.skin)]
    scene=Scene(b,work/'renders'/'quer')
    report={'solver':exe.name,'sha256':sha256(exe.read_bytes()).hexdigest()}
    for n,d,steps in zip([stockings(b),skirt(b)],paths,[10,12]):
        draw(n)
        if solve:fit(n,obs,d,steps)
        data=np.load(d/'placement.npz')
        assert np.array_equal(n.flat,data['flat']) and np.allclose(n.guide,data['guide'])
        x=np.load(d/'sewn.npy')
        stats=json.loads((d/'result.json').read_text())
        assert stats['steps']==steps and stats['residual']<.025 and not stats['ccd_limits']
        stats['check']=watertest(n,x,obs)
        for key in ('self',*[o.label for o in obs]):
            assert stats['check'][key]==0,key
        report[n.key]=stats
        obs.append(Obstacle(merge(x,n.tri),n.key))
        scene.add(n,x)
    c=views(608,969,549,1175,[0,46,180])
    c[-1].update(clay=True,wire=True,stitches=True,model=False)
    tile(scene.render(c),3,out/'quer-foundation.png')
    (out/'pilot.json').write_text(json.dumps(report,indent=2)+'\n')

if __name__=='__main__':
    if len(sys.argv)==3:
        run([work/s for s in sys.argv[1:]],False)
    else:
        run([work/sys.argv[1]/s for s in ('stockings','skirt')],True)
