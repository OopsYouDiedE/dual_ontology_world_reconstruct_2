"""Inspect independent meshes in Blender without opening a scene or capturing input."""
import json
from pathlib import Path
from mathutils.bvhtree import BVHTree
from collections import Counter
path=Path(__file__).resolve().parents[2]/'artifacts/figure_fit/formal-trim/scene.json'
meshes=json.loads(path.read_text())
cloth={}
hits=Counter()
for part in meshes:
    name=part['name']
    p,t=part['points'],part['faces']
    tree=BVHTree.FromPolygons([p[i:i+3] for i in range(0,len(p),3)],
                             [t[i:i+3] for i in range(0,len(t),3)],all_triangles=True)
    if name.startswith(('trouser_','shirt_','tailcoat_')):
        cloth[name]=tree
    else:
        for k,bvh in cloth.items():
            count=len(tree.overlap(bvh))
            if count:hits[name,k]+=count
print('trim/cloth contact pairs',sum(hits.values()),hits.most_common(45))

assert not hits, 'New accessory intersects a fitted garment panel'
