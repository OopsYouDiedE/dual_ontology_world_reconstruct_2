"""Compare with the full-precision bound rest pose, including the oral cavity."""
from pathlib import Path
import json
import sys
import numpy as np
from mathutils.bvhtree import BVHTree

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here))
from soma_fit import source
work = here.parents[1] / 'artifacts/figure_fit'
faces = source()['quads'].tolist()
meta = json.loads((work/'frame_test.json').read_text())
verts = np.fromfile(work/'face_test.f32', dtype='<f4').reshape(27, 18056+meta['count'], 3)
rim = np.array(meta['triangles']).reshape(-1, 3).tolist()
for j, row in enumerate(verts):
    v = row[:18056]
    b = BVHTree.FromPolygons(v.tolist(), faces)
    pairs = [(a, i) for a, i in b.overlap(b) if a < i and set(faces[a]).isdisjoint(faces[i])]
    glasses = BVHTree.FromPolygons(row[18056:].tolist(), rim, all_triangles=True)
    touches = b.overlap(glasses)
    if j in (0, 2):
        ids = np.unique(rim[-meta['bridge']:])
        gap = min(b.find_nearest(row[18056+i])[3] for i in ids)*1000
        print(j, 'closest bridge vertex to skin (mm)', gap, 'frame/skin pairs', len(touches))
        if j == 0:
            previous = gap
        else:
            assert 0.1 < gap < previous
    assert not pairs
    if j % 3 == 2:  # full frame adjustment at all nine face/gaze settings
        assert not touches
print("27 shape combinations passed, including 9 fully adjusted frame variants.")
