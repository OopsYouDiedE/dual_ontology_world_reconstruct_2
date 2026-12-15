"""Check exported OBJ faces and indexed stitch paths independently of the drafter."""
import json
import sys
from pathlib import Path
import numpy as np

root = Path(__file__).resolve().parents[2]/'docs/design/character_fit/evidence'


def check(key):
    base = root/f'detective-{key}-net'
    data = json.loads(base.with_suffix('.json').read_text(encoding='utf8'))
    vertices, parts, edges = [], {}, set()
    for row in base.with_suffix('.obj').read_text().splitlines():
        tag,*vals = row.split()
        if tag=='v':
            vertices.append([float(vals[0])*1000,-float(vals[1])*1000])
        if tag=='o':
            name = vals[0]
            assert name not in parts
            parts[name] = []
        if tag=='f':
            q = [int(i)-1 for i in vals]
            assert len(set(q))==len(q)==4
            parts[name].append(q)
            edges.update(tuple(sorted(e)) for e in zip(q,q[1:]+q[:1]))
    p = np.array(vertices)
    assert np.allclose(p,data['points'],atol=.00001,rtol=0)
    boxes = {}
    for name,faces in parts.items():
        q = p[faces]
        d = np.roll(q,-1,axis=1)-q
        assert np.all(np.linalg.det(np.stack([d,np.roll(d,-1,axis=1)],axis=-1))<0),name
        lo,hi = q.min((0,1)),q.max((0,1))
        for other,(a,b) in boxes.items():
            assert (hi<a).any() or (lo>b).any(), (name,other)
        boxes[name] = lo,hi
    def length(ids):
        assert len(ids)==len(set(ids))>1
        assert all(tuple(sorted(e)) in edges for e in zip(ids,ids[1:]))
        return np.linalg.norm(np.diff(p[ids],axis=0),axis=1)
    for m in data['marks']:
        length(m['ids'])
    for s in data['seams']:
        a,b = length(s['a']),length(s['b'])
        assert len(a)==len(b)==s['edges']
        assert abs(a.sum()-b.sum())<.05,s['name']
        assert np.allclose([a.sum(),b.sum()],s['mm'],atol=.001,rtol=0)
        print(s['name'],len(a),round(a.sum(),2),round(max(abs(a-b)),3))
    print(key,len(parts),'panels',sum(map(len,parts.values())),'quads',len(data['seams']),'pairs')


if __name__=='__main__':
    for key in sys.argv[1:] or ['trouser','tailcoat']:
        check(key)
