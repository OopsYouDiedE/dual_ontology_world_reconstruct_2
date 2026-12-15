"""Publish measured contours, comparison renders and trial data for methods.html.

Run after compare_geometry, video_probe and the Blender checks. Every clay
tile is rasterized from the EXACT surface used for scoring. The six-view
drawings are loaded separately in the browser. No RGB from the plates is
used to generate these tiles.
"""
import json
from pathlib import Path
import shutil

import numpy as np
import torch
import nvdiffrast.torch as dr
from PIL import Image

from compare_geometry import WORK, OUT, TEST, REG, contours, cameras, targets, score, Y


ORDER = ('weak', 'stable', 'firm', 'pair', 'front', 'prior', 'hull',
         'relative', 'fusion', 'implicit', 'gaussians')
COLUMNS = (0, *TEST)
SIZE = 360
DENSITY = 2
SCALE = 10000
PATH = OUT / 'evidence'


def read(name):
    return json.loads((WORK / (name + '.json')).read_text('utf8'))


def cuda(x, dtype=torch.float32):
    return torch.as_tensor(np.ascontiguousarray(x), device='cuda', dtype=dtype)


def clay(ctx, mesh, angles):
    """Project normalized skull coordinates. +y points down, +depth forward."""
    v, f = mesh
    a, b, c = v[f].transpose(1, 0, 2)
    normals = np.cross(b-a, c-a)
    if np.sum(normals * (a - [0, .46, 0])) < 0:
        normals *= -1
    n = np.zeros_like(v)
    for corner in f.T:
        np.add.at(n, corner, normals)
    n /= np.maximum(1e-9, np.linalg.norm(n, axis=1, keepdims=True))
    tri = cuda(f, torch.int32)
    x, y, z = v.T
    row = []
    for co, si in zip(np.cos(np.radians(angles)), np.sin(np.radians(angles))):
        q = np.column_stack(((x*co-z*si)*1.6, .864-y*1.6,
                             -(x*si+z*co)*.8, np.ones(len(v))))
        raster, _ = dr.rasterize(ctx, cuda(q[None]), tri, (SIZE*DENSITY,)*2)
        nx, ny, nz = n.T
        orientation = np.column_stack((nx*co-nz*si, ny, nx*si+nz*co))
        lit, _ = dr.interpolate(cuda(orientation[None]), raster, tri)
        lit = torch.nn.functional.normalize(lit, dim=-1)
        shade = (lit @ cuda([-.47, -.57, .675])).clamp(-.5, 1.)
        ambient = lit[..., 2].clamp(0., 1.) * 16.
        tone = cuda([121, 113, 103]) + (shade*93. + ambient)[..., None]
        pixels = torch.where(raster[..., 3:] > 0, tone, cuda([239, 232, 215]))
        rgb = pixels[0].flip(0).round().byte().cpu().numpy()
        row.append(Image.fromarray(rgb).resize((SIZE, SIZE), Image.Resampling.LANCZOS))
    return row


def checked(mesh, key, saved):
    measured = score(key, mesh)
    assert saved == measured, (key, saved, measured)
    prediction = contours(mesh, cameras(key, range(6)))
    visible = np.asarray(targets(REG[key], Y))[:, :, 1] > 0
    tracks = []
    for i in COLUMNS:
        row = prediction[i].copy()
        row[~visible[i]] = np.nan
        tracks.append([[round(x*SCALE) if np.isfinite(x) else None for x in side] for side in row])
    return tracks


def validate_bodies(samples):
    checks = ['nonManifold', 'badWinding', 'degenerate', 'selfIntersections',
              'nonQuads', 'invertedEdges']
    flat = [item for cases in samples.values() for item in cases]
    assert len({(p['vertices'], p['faces']) for p in flat}) == 1
    maxima = {field: max(p[field] for p in flat) for field in checks}
    assert not any(maxima.values()), maxima
    return dict(count=len(flat), characters=len(samples), vertices=flat[0]['vertices'],
                faces=flat[0]['faces'], maxErrors=maxima)


def main():
    PATH.mkdir(exist_ok=True)
    ctx = dr.RasterizeCudaContext()
    geometry = {name: read('geo-'+name) for name in ORDER}
    video = read('video')
    assert set(video['values']) == set(REG)
    registration = json.loads(Path(__file__).with_name('motion_cameras.json').read_text('utf8'))
    lines = {}
    for key in REG:
        print('Comparing', key, flush=True)
        sheet = Image.new('RGB', (SIZE*len(COLUMNS), SIZE*len(ORDER)))
        lines[key] = {}
        for index, name in enumerate(ORDER):
            with np.load(WORK / f'{key}-{name}.npz') as data:
                mesh = data['v'], data['f']
            lines[key][name] = checked(mesh, key, geometry[name]['values'][key])
            for col, tile in enumerate(clay(ctx, mesh, cameras(key, COLUMNS))):
                sheet.paste(tile, (SIZE*col, SIZE*index))
        sheet.save(PATH / (key+'-shapes.webp'), quality=94, method=5)
        movie = key+'-video.png'
        with Image.open(WORK / movie) as montage:
            w, h = video['resolution']
            assert montage.size == (6*w, h*len(video['angles']))
        shutil.copyfile(WORK / movie, PATH / movie)
    evidence = dict(geometry=geometry, rows=ORDER, columns=COLUMNS,
                    y=np.rint(Y*SCALE).astype(int).tolist(), scale=SCALE, lines=lines,
                    video=video, body=validate_bodies(read('native')['final']),
                    strength={k: validate_bodies(v) for k, v in read('regularity').items()},
                    sfm=read('sfm'), priors=read('priors'), folds=read('folds'), poses=read('poses'),
                    refinement={k: p['comparison'] for k, p in registration.items()})
    (OUT / 'results.js').write_text('const EVIDENCE = ' + json.dumps(
        evidence, separators=(',', ':'), allow_nan=False) + '\n', 'utf8')
    print('Published', len(ORDER)*len(COLUMNS)*len(REG), 'mesh projections')


if __name__ == '__main__':
    main()
