"""Aggregate shape statistics only. Never export source topology, points or poses."""
import argparse
import csv
import json
import mmap
from pathlib import Path

import numpy as np
from inventory import HEADER, LOD, PAGE, signature


def describe(data, page, base, start, n):
    offset, vertices, indices, *_ = page
    if not n or n % 3 or start+n > indices or base >= vertices:
        raise ValueError('invalid index span')
    # Uniform sample of triangle centroids and face inclinations. Z up.
    ix = np.frombuffer(data, '<u4', n, offset+vertices*24+start*4).reshape(-1, 3)
    points = np.ndarray((vertices-base, 3), '<f4', data, offset+24*base, (24, 4))
    tri = points[ix[::max(1, (len(ix)+4095)//4096)]].astype(float)
    normals = np.cross(tri[:,1]-tri[:,0], tri[:,2]-tri[:,0])
    area = np.linalg.norm(normals, axis=1)
    nz = np.abs(normals[:,2])/np.maximum(area, 1e-15)
    flat, steep = (area[mask].sum()/max(area.sum(), 1e-15) for mask in (nz>.97, nz<.08))
    center = tri.mean(axis=1)
    norm = (center-center.min(axis=0))/np.maximum(np.ptp(center, axis=0), 1e-9)
    radius = np.linalg.norm(norm[:,:2]-.5, axis=1)
    bands = np.minimum(4, (norm[:,2]*5).astype(int))
    widths = [np.percentile(radius[bands==i], 85) if i in bands else 0 for i in range(5)]
    spread = np.std(norm[:,2])
    return [round(float(v)*100) for v in (flat, steep, spread, *widths)]


def scan(folder):
    rows = [json.loads(s) for s in Path(__file__).with_name('recipes.jsonl').read_text('utf8').splitlines()]
    result = []
    for path in sorted(folder.glob('*.wld')):
        with path.open('rb') as f, mmap.mmap(f.fileno(), 0, access=mmap.ACCESS_READ) as data:
            magic, version, count, _, total, _, _, table, length = HEADER.unpack_from(data)
            if magic != b'SKYWLD07' or version != 7 or length != len(data):
                raise ValueError(path)
            shapes = table+total*PAGE.size
            pages = list(PAGE.iter_unpack(data[table:shapes]))
            for i in range(count):
                page, base, start, n, _ = LOD.unpack_from(data, shapes+i*108+8)
                key = f'{path.stem}:{i}'
                r = rows[len(result)]
                digest = signature(data, pages[page], base, start, n)
                if key != r['id'] or int(digest[:7],16) != r['seed']:
                    raise ValueError(key)
                result.append([key,n//3,*describe(data,pages[page],base,start,n)])
        print(path.stem,len(result),flush=True)
    if len(result) != len(rows):
        raise ValueError('missing archives')
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('source', type=Path)
    records = scan(parser.parse_args().source)
    with Path(__file__).with_name('features.tsv').open('w', newline='', encoding='utf8') as file:
        writer = csv.writer(file, delimiter='\t', lineterminator='\n')
        writer.writerow('id triangles flat vertical spread foot lower middle upper crown'.split())
        writer.writerows(records)
