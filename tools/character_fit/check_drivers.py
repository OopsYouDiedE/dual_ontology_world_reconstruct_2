"""Run after check_drivers.cjs. Check the four variants on native quads."""
import sys
from pathlib import Path
import numpy as np
from mathutils.bvhtree import BVHTree

here = Path(__file__).resolve().parent
sys.path.insert(0, str(here))
from soma_fit import source

faces = source()['quads'].tolist()
work = here.parents[1] / 'artifacts/figure_fit'
frames = np.memmap(work / 'drivers.f32', mode='r', dtype='<f4').reshape(4, 3, 17, 4, 18056, 3)
collisions = np.zeros(frames.shape[:4], dtype=int)
print("Order: simplified, LBS, corrected, previous release")
for i, key in enumerate(['detective', 'hale', 'quer', 'lucian']):
    for j, name in enumerate(['wave', 'brace', 'walk']):
        clip = frames[i, j]
        assert np.max(abs(clip[0] - clip[0, 0])) < .000052
        for f, posed in enumerate(clip):
            for variant, v in enumerate(posed):
                tree = BVHTree.FromPolygons(v.tolist(), faces)
                collisions[i, j, f, variant] = sum(
                    1 for a, b in tree.overlap(tree) if a < b and set(faces[a]).isdisjoint(faces[b]))
                if collisions[i, j, f, variant]:
                    a, b = next((a, b) for a, b in tree.overlap(tree)
                                if a < b and set(faces[a]).isdisjoint(faces[b]))
                    print(key, name, f, variant, 'contact at', v[faces[a]].mean(0).round(3))
        neutral = clip[0, 0]
        feet = [clip[-1][:, (neutral[:, 2] < .12) & (neutral[:, 0] * s > 0), 2].min(1)
                for s in (-1, 1)]
        b, c = clip[-1, 1:3]
        assert not np.array_equal(b, c)
        print('Mean distances to C in mm (A, B, previous)',
              np.round(np.linalg.norm(clip[-1, [0, 1, 3]] - c, axis=2).mean(1) * 1000, 2))
        delta = np.linalg.norm(c - b, axis=1) * 1000
        print(key, name, 'intersecting moving samples', (collisions[i, j, 1:] > 0).sum(0),
              'foot height difference mm', np.round(abs(feet[0] - feet[1]) * 1000, 1),
              'correction peak mm', round(float(delta.max()), 2), flush=True)
print("Rounded rest display", collisions[:, 0, 0])
collisions = collisions[:, :, 1:]
print("Samples with intersections by action", (collisions > 0).sum((0, 2)))
print("Affected samples by variant", (collisions > 0).sum((0, 1, 2)), "of", np.prod(collisions.shape[:3]))
assert not collisions[:, :, :, 2].any()
