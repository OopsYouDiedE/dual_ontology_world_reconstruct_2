"""Recreate the separate trouser fittings before layering the other garments."""
import os,sys
os.environ['OPENBLAS_NUM_THREADS']='1'
from body import Body,actors,out,work
from lower import pants
from package import finalize,unpack
from fem import fit,Obstacle
from scene import Scene,views,tile

def run(tag,reuse=False):
    for key in ('detective','hale','lucian'):
        b=Body(key).take()
        n=pants(b)
        d=work/tag/key
        if not reuse:
            fit(n,[Obstacle(b.skin),Obstacle(b.shoes,'shoes',gap=3.)],d,steps=8)
        obs=[Obstacle(b.skin),Obstacle(b.shoes,'shoes','both',3.)]
        x,stats=finalize(n,d,obs,folder=d/'study')
        assert not any(stats['finish'][key] for key in ('skin','shoes','self'))
        assert stats['residual']<.025 and stats['paired_intervals'] and stats['positive_quads']
        sc=Scene(b,d/'preview')
        sc.add(*unpack(b,n.key,d/'study'/'mesh'))
        c=views(476,818,619,1327,[0,45,180,-30])
        c[-1].update(model=False,clay=True,stitches=True,wire=True)
        tile(sc.render(c),4,out/(key+'-pants.png'))

if __name__=='__main__':run(sys.argv[1],'--reuse' in sys.argv)
