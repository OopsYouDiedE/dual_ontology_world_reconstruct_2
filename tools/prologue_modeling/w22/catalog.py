"""Build the tracked recipe ledger or materialize an editable selection without WLD files."""
import argparse
from collections import Counter
import csv
import json
import math
from pathlib import Path
import re
import sys

sys.dont_write_bytecode = True
from size_studies import BANDS
import production

LEDGER = Path(__file__).with_name('recipes.jsonl')
PALETTE = {'地表':'746960', '水面':'418994', '植被':'547658', '玻璃':'9ccdd5',
           '发光':'ffc375', '花瓣':'e6a4af', '场景块候选':'68637a'}


def design(group, dims, seed):
    w,h,d = (max(.001,v) for v in dims)
    params = dict(width=w,height=h,depth=d)
    if group in ('小件候选','中件候选','大型候选'):
        matches = []
        for name,(limits,bays,rows,section) in BANDS.items():
            offsets = [abs(2*x-lo-hi)/(hi-lo) for x,lo,hi in zip(dims,limits[::2],limits[1::2])]
            if max(offsets) <= 1.00000001:
                matches.append((sum(t*t for t in offsets),name,bays,rows,section))
        if matches:
            _,name,bays,rows,section = min(matches)
            params.update(recipe=name,bays=bays,rows=rows,section=section,solid=False)
            if name == 'Shelves':
                params.update(stock_seed=seed, stock_density=.67)
            return 'fit',params
    params.update(tint=PALETTE.get(group,'b69574'), form='Block')
    if group in ('植被','花瓣'):
        family = 'bloom' if group == '花瓣' else ('sapling' if h>2 else 'reed' if h>w else 'fern')
        params.update(form='Plant',variant=family+str(seed%3))
    elif group == '发光':
        params.update(form='Glow')
    return 'proxy',params


def compile_rows(source):
    with source.open(encoding='utf-8-sig',newline='') as stream:
        for r in csv.DictReader(stream):
            dims = [float(r[k]) for k in ('水平长边m','高度m','水平短边m')]
            if not all(math.isfinite(x) and x>=0 for x in dims):
                raise ValueError(r['id'])
            seed = int(r['位置序列SHA256'][:7],16)
            status,params = design(r['初筛'],dims,seed)
            yield dict(id=r['id'],region=r['区域'],group=r['初筛'],count=int(r['实例数']),
                       first=r['首见记录'],flags=int(r['flags']),meters=dims,seed=seed,status=status,params=params)


def validate(records):
    seen = set()
    archives = Counter()
    for r in records:
        key = r['id']
        archive = key.split(':')[0]
        if not re.fullmatch('[A-Za-z0-9]+',archive) or key != f'{archive}:{archives[archive]}':
            raise ValueError(key)
        archives[archive] += 1
        seen.add(key)
        if r['first'] not in seen or design(r['group'],r['meters'],r['seed']) != (r['status'],r['params']):
            raise ValueError(key)
    totals = len(archives),len(seen),sum(r['count'] for r in records),len({r['first'] for r in records})
    if totals != (36,28936,2868113,28142):
        raise ValueError(f'incomplete or changed Skywalk snapshot: {totals}')
    print(totals, Counter(r['params'].get('recipe',r['params'].get('form')) for r in records))


def scene(records):
    base = 'res://levels/prologue_imperial_tower/'
    lines = ['[gd_scene format=3]','',
             '[ext_resource type="Script" path="res://world/structure/LevelStructure3D.gd" id="root"]']
    for status,name in [('fit','PeriodPiece'),('proxy','EnvelopePiece'),('inferred','WorkshopPiece'),('authored','WorkshopPiece')]:
        if any(r['status']==status for r in records):
            lines.append(f'[ext_resource type="PackedScene" path="{base}{name}.tscn" id="{status}"]')
    root_name = 'MemberLibrary' if all(r['id'].startswith('M:') for r in records) else 'ShapeStudies'
    lines += ['', f'[node name="{root_name}" type="Node3D"]','script = ExtResource("root")',
              'editor_grid = 0.01','editor_magnet = 0.0']
    x = 0
    for r in records:
        p = r['params']
        name = r['id'].replace(':','_')
        style = p.get('pattern') or p.get('recipe') or 'Proxy'+p['form']
        node = name if r['id'].startswith('M:') else f'{name}_{style}'
        lines += ['',f'[node name="S{node}" parent="." instance=ExtResource("{r["status"]}")]',
                  f'position = Vector3({x+p["width"]/2:.5f}, 0, 0)',f'metadata/source_id = "{r["id"]}"',
                  f'metadata/design_status = "{r["status"]}"']
        x += p['width']+1
        for key,value in p.items():
            if key == 'profile':
                literal = 'PackedFloat32Array('+', '.join(map(str,value))+')'
            elif key == 'tint':
                literal = 'Color('+', '.join(str(int(value[i:i+2],16)/255) for i in (0,2,4))+', 1)'
            else:
                literal = json.dumps(value)
            lines.append(f'{key} = {literal}')
    return '\n'.join(lines)+'\n'


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group()
    action.add_argument('--build',type=Path,help='recompile ledger from shapes.csv')
    parser.add_argument('--ids',nargs='+')
    for option in ('archive','region','group','style'):
        parser.add_argument('--'+option)
    parser.add_argument('--offset',type=int,default=0)
    parser.add_argument('--limit',type=int,default=12)
    action.add_argument('--out',type=Path)
    action.add_argument('--pages',type=Path,help='export all matches to a new directory, 128 per page')
    parser.add_argument('--mode',choices=['survey','production','library','members'],default='survey')
    args = parser.parse_args()
    if args.build:
        records = list(compile_rows(args.build))
        validate(records)
        with LEDGER.open('w',encoding='utf8',newline='\n') as stream:
            for r in records:
                print(json.dumps(r,ensure_ascii=False,separators=(',',':')),file=stream)
        return
    records = [json.loads(line) for line in LEDGER.read_text(encoding='utf8').splitlines()]
    validate(records)
    if args.mode == 'production':
        records = list(production.generate(records))
        print('Inferred:',Counter(r['params']['pattern'] for r in records))
    elif args.mode == 'library':
        records = list(production.samples())
    elif args.mode == 'members':
        records = list(production.members())
    if args.ids:
        index = {r['id']:r for r in records}
        if set(args.ids)-index.keys() or len(set(args.ids))!=len(args.ids):
            parser.error('unknown or duplicate ID')
        records = [index[i] for i in args.ids]
    matches = [r for r in records if (not args.archive or r['id'].split(':')[0]==args.archive)
               and (not args.region or args.region==r['region']) and (not args.group or args.group==r['group'])
               and (not args.style or args.style in (r['status'],r['params'].get('recipe'),r['params'].get('form'),r['params'].get('pattern')))]
    if args.pages:
        if not matches or args.pages.exists() or args.offset or args.limit != 12:
            parser.error('choose a new directory, nonempty selection and no pagination flags')
        args.pages.mkdir(parents=True)
        for start in range(0,len(matches),128):
            path = args.pages / f'Studies_{start//128:03}.tscn'
            path.write_text(scene(matches[start:start+128]),encoding='utf8',newline='\n')
        print(len(matches),'records exported')
        return
    if not 1<=args.limit<=128 or args.offset<0:
        parser.error('limit 1..128, offset >= 0')
    page = matches[args.offset:args.offset+args.limit]
    if not page:
        parser.error('empty selection')
    print(len(matches),'matches;',len(page),'selected')
    for r in page:
        print(r['id'],r['region'],r['group'],r['status'],r['params'])
    if args.out:
        if args.out.suffix!='.tscn' or args.out.exists():
            parser.error('choose a new .tscn; authored scenes are never overwritten')
        with args.out.open('x',encoding='utf8',newline='\n') as target:
            target.write(scene(page))


if __name__ == '__main__':
    main()
