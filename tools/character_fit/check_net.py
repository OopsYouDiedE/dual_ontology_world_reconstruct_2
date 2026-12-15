from pathlib import Path
from collections import Counter
import numpy as np
from mathutils.bvhtree import BVHTree
work=Path(__file__).resolve().parents[2]/'artifacts/figure_fit'
data=np.load(work/'net.npz')
x,t,l=data['x'],data['tri'],data['labels']
s=BVHTree.FromPolygons(x.tolist(),t.tolist(),all_triangles=True)
body=BVHTree.FromPolygons(data['v'].tolist(),data['skin'].tolist(),all_triangles=True)
pairs=[(i,j) for i,j in s.overlap(s) if i<j and not set(t[i]).intersection(t[j])]
print('self',len(pairs),Counter((int(l[i]),int(l[j])) for i,j in pairs))
hits=s.overlap(body)
print('skin',len(hits),Counter(int(l[i]) for i,j in hits))
for a in [hits,pairs]:
    if a:print(Counter(map(tuple,(x[t[np.array(a)[:,0]]].mean(1)/50).round().astype(int).tolist())).most_common(8))

print("pants",len(s.overlap(BVHTree.FromPolygons(data['v'].tolist(),data['pants'].tolist(),all_triangles=True))))
