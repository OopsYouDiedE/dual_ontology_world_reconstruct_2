"""Blender background audit of neutral and interpolated SOMA-X surfaces.

Keep the n-gon test in Blender, before splitting UVs for the browser. The
metric counts pairs of nonadjacent body faces, not cloth contacts.
"""
import sys
from pathlib import Path
import argparse
import json

import numpy as np
import bpy

HERE=Path(__file__).resolve().parent
ROOT=HERE.parents[1]
sys.path.insert(0,str(HERE))
from figure import Figure
from soma_fit import Body
from soma_face import join,marks,REG
from gesture import Gesture
from mesh_check import inspect


def assess(m,active,ridge,frames):
    c=Figure(m)
    marks(c)
    b=c.body=join(Body(c),active,ridge)
    ob=c.mesh('SOMA-X',c.skin,b.verts,b.f.tolist())
    ob['article']='anatomy'
    ob['anatomy']=True
    p=b.verts
    q=Gesture(c).apply(ob,p) if frames>1 else p
    reports=[]
    for t in np.linspace(0,1,frames):
        x=p+(q-p)*t
        coord=((x[:,[0,2,1]]-[0,0,c.foot])*[1,-1,-1]*c.scale).astype('f')
        ob.data.vertices.foreach_set('co',coord.ravel())
        ob.data.update()
        report=inspect(ob.data)
        report['fraction']=round(float(t),5)
        reports.append(report)
    return reports


def main():
    p=argparse.ArgumentParser()
    p.add_argument('--frames',type=int,default=9)
    p.add_argument('--production',action='store_true')
    p.add_argument('--weights',nargs='+',type=float,default=[.028,.56,2.8])
    args=p.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    cast=json.loads((ROOT/'docs/design/character_fit/atlas.js').read_text('utf8').split('=',1)[1])
    results={}
    trials=[('final',range(6),None)] if args.production else [
        (str(w),(0,1,2,4),w) for w in args.weights]
    for index,active,ridge in trials:
        results[index]={}
        for m in cast:
            pose=m['key'] in REG
            if not args.production and not pose:
                continue
            reports=assess(m,active,ridge,args.frames if pose else 1)
            results[index][m['key']]=reports
            print('Audit',m['key'],index,'maxima',
                  {k:max(r[k] for r in reports) for k in ('selfIntersections','invertedEdges','nonManifold','p99Angle')},flush=True)
    name='native.json' if args.production else 'regularity.json'
    target=ROOT/'artifacts/figure_fit'/name
    target.parent.mkdir(exist_ok=True,parents=True)
    target.write_text(json.dumps(results,indent=1),'utf8')
    if args.production:
        for key,records in results['final'].items():
            for r in records:
                assert r['vertices']==18056 and r['faces']==18054 and r['euler']==2
                assert not any(r[s] for s in ('selfIntersections','invertedEdges','nonManifold',
                               'nonQuads','degenerate','badWinding')),(key,r)


if __name__=='__main__':
    main()
