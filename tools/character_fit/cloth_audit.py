"""Audit the exact packed studio triangles with Blender's BVH. No remeshing or fitting."""
from pathlib import Path
import base64
import csv
import gzip
import json
import struct
import sys
import numpy as np
from mathutils.bvhtree import BVHTree

ROOT = Path(__file__).resolve().parents[2]
DOC = ROOT / 'docs/design/character_fit'
BODY = {'head', 'neck', 'anatomy', 'limbs', 'hands', 'feet'}


def load(key):
    stream = (DOC / 'models' / (key + '.js')).read_text('ascii').split('"')[3]
    data = gzip.decompress(base64.b64decode(stream))
    off = struct.unpack_from('<I', data)[0] + 4
    info = json.loads(data[4:off])
    n, size = info['count'], info['edgeCount']
    assert info['uv'] and info['key'] == key
    rest = np.frombuffer(data, '<i2', 3*n, off).reshape(n, 3) / 10000.
    tri = np.frombuffer(data, '<u4', size*3, off+25*n).reshape(-1, 3)
    delta = np.zeros_like(rest)
    if 'gesture' in info:
        delta[:] = np.frombuffer(data, '<i2', 3*n, off+25*n+13*size).reshape(n, 3) / 10000.
    skin, states, cloth = [], [], {}
    for start, (show, _, length, name, kind) in info['batches'].items():
        faces = tri[int(start)//3:(int(start)+length)//3]
        if name in BODY:
            assert '4' in show and kind in ('portrait', 'helix', 'throat', 'face', 'ear', 'skin')
            skin.extend(faces.tolist())
            states.extend([show] * len(faces))
        elif kind == 'cloth':
            assert '4' not in show
            cloth.setdefault((name, show), []).append(faces)
    assert len(skin) == 18054*2
    names = [name for name, show in cloth]
    pieces = {(name if names.count(name) == 1 else name+'@'+show, show): np.concatenate(v)
              for (name, show), v in cloth.items()}
    return info, rest, delta, skin, states, pieces


def metric(tris):
    # QR of the two edges, with the third row of R omitted. R^T R is
    # the first fundamental form. Work in metres, not pigment UV space.
    a, b, c = tris.transpose(1, 0, 2)
    u, v = b-a, c-a
    area = np.linalg.norm(np.cross(u, v), axis=1)
    s = np.maximum(np.linalg.norm(u, axis=1), 1e-15)
    r = np.zeros((len(a), 2, 2))
    r[:, 0, 0] = s
    r[:, 0, 1] = (u*v).sum(axis=1)/s
    r[:, 1, 1] = area/s
    return area/2, r


def distort(rest, current):
    area, ref = metric(rest)
    valid = area > 1e-12
    _, deformed = metric(current[valid])
    sigma = np.linalg.svd(deformed @ np.linalg.inv(ref[valid]), compute_uv=False)
    assert np.isfinite(sigma).all() and valid.any()
    # Flag BOTH excessive shortening and excessive extension, without
    # cancelling opposite changes in area-preserving shear.
    err = abs(sigma-1).max(axis=1)
    weight = area[valid]/area[valid].sum()
    return round(float(weight[err > .2].sum()*100), 3)


def audit(key):
    info, rest, delta, skin, states, cloth = load(key)
    samples = np.linspace(0, 1, 13) if 'gesture' in info else [0.]
    rows = []
    for t in samples:
        v = rest + t*delta
        coords = v.tolist()
        body = BVHTree.FromPolygons(coords, skin, all_triangles=True)
        trees = {k: BVHTree.FromPolygons(coords, f.tolist(), all_triangles=True)
                 for k, f in cloth.items()}
        row = {'t': round(float(t), 6), 'pieces': {}, 'between': {}}
        for (name, show), tree in trees.items():
            f = cloth[name, show]
            pairs = tree.overlap(body)
            visible = {s: sum(s in states[j] for _, j in pairs) for s in show}
            entry = dict(full=len(pairs), visible=visible, area20=distort(rest[f], v[f]))
            assert name not in row['pieces']
            row['pieces'][name] = entry
            for (other, modes), b in trees.items():
                if other > name and set(modes).intersection(show):
                    count = len(tree.overlap(b))
                    if count:
                        row['between'][name + '/' + other] = count
        rows.append(row)
    return rows


def self_test():
    src = np.array([[[0.,0,0], [1,0,0], [0,1,0]]])
    assert distort(src, src[:, :, [1, 2, 0]] + 7) == 0
    assert distort(src, src * [1, .7, 1]) == 100
    assert distort(src, src * [1.5, 1/1.5, 1]) == 100
    assert distort(src, src * 1.1) == 0


def export_summary(result):
    with (DOC / 'cloth_measurements.csv').open('w', encoding='utf8', newline='') as out:
        csvout = csv.writer(out, lineterminator='\n')
        csvout.writerow(['cast', 'piece', 'states', 'n', 'rest_full_pairs', 'rest_exposed_max',
                         'peak_full_pairs', 'peak_exposed_max', 'peak_area20_pct',
                         'first_peak_step', 'end_area20_pct'])
        for key, rows in result.items():
            for name in sorted(rows[0]['pieces']):
                samples = [r['pieces'][name] for r in rows]
                exposed = [max(s['visible'].values()) for s in samples]
                area = [s['area20'] for s in samples]
                csvout.writerow([key, name, ''.join(samples[0]['visible']), len(rows),
                                 samples[0]['full'], exposed[0], max(s['full'] for s in samples),
                                 max(exposed), max(area), area.index(max(area)), area[-1]])


if __name__ == '__main__':
    self_test()
    cast = json.loads((DOC / 'atlas.js').read_text('utf8').split('=', 1)[1])
    result = {c['key']: audit(c['key']) for c in cast}
    path = ROOT / 'artifacts/figure_fit/cloth_audit.json'
    path.parent.mkdir(exist_ok=True, parents=True)
    path.write_text(json.dumps(result, indent=2)+'\n', 'utf8')
    if '--write' in sys.argv:
        export_summary(result)
    for key, rows in result.items():
        print(key, len(rows), 'samples. Full and visible maximum triangle pairs, peak area %, endpoint %')
        for name in rows[0]['pieces']:
            r = [a['pieces'][name] for a in rows]
            print(name, max(d['full'] for d in r), max(max(d['visible'].values()) for d in r),
                  max(d['area20'] for d in r), r[-1]['area20'])
        print('Co-worn', {k: max(row['between'].get(k, 0) for row in rows)
              for k in sorted(set().union(*(row['between'] for row in rows)))})
