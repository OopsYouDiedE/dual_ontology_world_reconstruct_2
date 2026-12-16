"""Jersey over separate active shorts, in the same measured poses."""
from locked import *

def active(b,d,mode='solve'):
    skin=Obstacle(b.skin)
    first=d/'shorts'
    second=d/('tee-collar' if b.i in (1,2) else 'tee-cut')
    s=pants(b,True)
    x=calculate(s,[skin],first,steps=7,dt=.005,extra=1.35)
    obs=[skin,Wrap(s,x)]
    n=inside(b,True)
    n.detail['midpoint_barriers']=True
    y=calculate(n,obs,second,steps=7,dt=.005,extra=1.5,spacing=30 if b.i==3 else 28)
    folder=out/'wardrobe' if mode=='publish' else d/'product'
    folder.mkdir(exist_ok=True,parents=True)
    deposit(s,x,first,[skin],folder)
    deposit(n,y,second,obs,folder)
    sc=Scene(b,d/'view')
    sc.add(s,x)
    sc.add(n,y)
    c=views(495,902,[881,912,820,928][b.i],[1880,1910,1740,1950][b.i],[0,42,180,-37])
    c[-1].update(clay=True,wire=True,stitches=True,model=False)
    tile(sc.render(c),4,folder/(b.key+'-active.png'))

if __name__=='__main__':
    tag,mode,*keys=sys.argv[1:]
    for key in keys or actors:
        try:
            active(Body(key).take(),work/tag/key,mode)
        except Exception:
            traceback.print_exc()
            if len(keys)==1:raise
