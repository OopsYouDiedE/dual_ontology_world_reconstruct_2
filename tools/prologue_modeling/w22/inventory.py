"""Read-only SKYWLD07 inventory. Requires numpy; writes metadata, never mesh data."""
import argparse
import csv
import hashlib
import mmap
from pathlib import Path
import struct

import numpy as np

HEADER = struct.Struct('<8s6I2Q')
PAGE = struct.Struct('<Q4I')
LOD = struct.Struct('<4If')
ITEM = np.dtype([('shape','<u4'), ('center','<f4',3), ('half','<f4',3), ('pose','<f4',12)])
MASK = 'cutout water glass foliage petals land emissive fine exclude instanced'.split()


def bucket(flags, size):
    for bit, name in [(256,'排除标记'), (32,'地表'), (2,'水面'), (16,'花瓣'), (8,'植被'), (4,'玻璃'), (64,'发光')]:
        if flags & bit:
            return name
    if size is None:
        return '无实例'
    return '小件候选' if size <= 1.2 else '中件候选' if size <= 4 else '大型候选' if size <= 12 else '场景块候选'


def signature(data, page, base, start, n):
    # Compare ordered indexed geometry, independent of page offsets and materials.
    off, nv, ni, _, _ = page
    idx = np.frombuffer(data, '<u4', n, off + nv*24 + start*4)
    if not n or int(idx.max()) + base >= nv:
        raise ValueError('invalid vertex reference')
    points = np.ndarray((nv-base, 3), '<f4', data, off+24*base, (24, 4))
    digest = hashlib.sha256()
    for k in range(0, n, 196608):
        digest.update(points[idx[k:k+196608]])
    return digest.hexdigest()


def scan(path, region, writer, seen, groups):
    with path.open('rb') as src, mmap.mmap(src.fileno(), 0, access=mmap.ACCESS_READ) as data:
        magic, version, ns, count, npages, mats, _, table, length = HEADER.unpack_from(data)
        if (magic, version) != (b'SKYWLD07', 7) or length != len(data) or length != table+npages*24+ns*108+count*76:
            raise ValueError(f'invalid header {path}')
        pages = list(PAGE.iter_unpack(data[table:table+npages*24]))
        if any(off < 48 or off+nv*24+ni*4 > table for off,nv,ni,_,_ in pages):
            raise ValueError('invalid page range')
        shapes = table+24*npages
        items = np.frombuffer(data, ITEM, count, shapes+ns*108).copy()
        if (items['shape'] >= ns).any() or not np.isfinite(items['half']).all() or (items['half'] < 0).any():
            raise ValueError('invalid item')
        hits = np.bincount(items['shape'], minlength=ns)
        sizes = 2*items['half'][np.argsort(items['shape'])]
        cursor = 0
        unique = 0
        for i, number in enumerate(hits):
            pos = shapes + i*108
            flags, span = struct.unpack_from('<If', data, pos)
            levels = list(LOD.iter_unpack(data[pos+8:pos+108]))
            for page,base,start,n,_ in levels:
                if page >= npages or base >= pages[page][1] or start+n > pages[page][2] or n%3:
                    raise ValueError(f'invalid LOD {path}:{i}')
            page, base, start, n, _ = levels[0]
            key = f'{path.stem}:{i}'
            sig = signature(data, pages[page], base, start, n) if n else key
            first = seen.setdefault(sig, key)
            unique += first == key
            extent = sizes[cursor:cursor+number]
            size = float(np.median(extent.max(axis=1))) if number else None
            # Skywalk is Z-up. Sort the footprint axes for a rotation-tolerant
            # envelope, not an oriented box or a semantic classification.
            dimensions = ['', '', '']
            if number:
                xy = np.sort(extent[:, :2], axis=1)
                dimensions = [round(float(np.median(axis)), 4) for axis in (xy[:,1], extent[:,2], xy[:,0])]
            cursor += number
            group = bucket(flags, size)
            counts = groups.setdefault(group,[0,0,0])
            counts[0] += 1
            counts[1] += int(number)
            counts[2] += first == key
            writer.writerow([key,region,number,group,'' if size is None else round(size,4),round(span,4),flags,
                             '|'.join(name for j,name in enumerate(MASK) if flags & (1<<j)),
                             *(level[3]//3 for level in levels),first,sig,*dimensions])
        return [path.stem,region,ns,count,npages,mats,unique,ns-unique]


def run(source, output):
    sites = {}
    for filename in ['navigation.tsv','bridges.tsv']:
        for line in (source/filename).read_text(encoding='utf-8-sig').splitlines():
            fields = line.split('\t')
            if fields[0]=='S':
                sites[fields[1]] = fields[2]
    output.mkdir(parents=True,exist_ok=True)
    if output.resolve().is_relative_to((Path(__file__).resolve().parents[3]/"artifacts").resolve()):
        (output/".gdignore").touch()  # CSV reports are not Godot translation resources.
    groups, seen, rows = {}, {}, []
    paths = sorted(source.glob('*.wld'))
    if not paths:
        raise ValueError('no world files')
    with (output/'shapes.csv').open('w',encoding='utf-8-sig',newline='') as out:
        writer = csv.writer(out)
        writer.writerow(['id','区域','实例数','初筛','最长边中位数m','span','flags','标记',
                         'LOD0','LOD1','LOD2','LOD3','LOD4','首见记录','位置序列SHA256','水平长边m','高度m','水平短边m'])
        for path in paths:
            rows.append(scan(path,sites.get(path.stem,'—'),writer,seen,groups))
            print(rows[-1],flush=True)
    totals = [sum(values) for values in list(zip(*rows))[2:]]
    with (output/'inventory.md').open('w',encoding='utf8') as out:
        print('# SKYWLD07 几何普查\n\n逐条校验五级索引范围，按 LOD0 索引顺序比较三角形位置字节。忽略材质与法线，不消除平移或顶点重排；相同指纹不保证同一道具。首见按文件名字典序。仅统计 WLD 主表，不含运行时增补。\n',file=out)
        print('初筛优先级：排除、地表、水面、花瓣、植被、玻璃、发光，然后按实例包围盒最长边中位数以 1.2 / 4 / 12 m 分档。分档不是物品名称、年代或授权结论。\n',file=out)
        for section in [[['初筛','记录数','实例数','首见'], *[[k,*v] for k,v in sorted(groups.items())]],
                        [['文件','区域','记录数','实例数','页数','材质','首见','重复'],*rows,['合计','—',*totals]]]:
            for row in [section[0],['---']*len(section[0]),*section[1:]]:
                print('| '+' | '.join(map(str,row))+' |',file=out)
            print(file=out)
    with (output/'shapes.csv').open(encoding='utf-8-sig',newline='') as table:
        records = csv.DictReader(table)
        shortlist = [r for r in records if r['初筛'] in ('小件候选','中件候选','大型候选') and int(r['实例数'])]
        shortlist.sort(key=lambda r: (-int(r['实例数']), r['id']))
        with (output/'review.csv').open('w',encoding='utf-8-sig',newline='') as queue:
            review = csv.DictWriter(queue,fieldnames=records.fieldnames)
            review.writeheader()
            review.writerows(shortlist)
    print(totals)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('data', type=Path)
    parser.add_argument('--output',type=Path,default=Path('artifacts/hillside'))
    args = parser.parse_args()
    run(args.data,args.output)
