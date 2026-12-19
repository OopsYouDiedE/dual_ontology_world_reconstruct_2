"""Fit editable design studies to aggregate envelopes, never to source vertices."""
import argparse
import csv
from pathlib import Path
from statistics import quantiles

# Horizontal long side, height, horizontal short side; then bays, rows and stock thickness.
# These are target design constraints, not an automatic object recognizer.
BANDS = {
    'GableRoof': ((2.5,6,.68,2.1,1.8,5.5), 14,4,.085),
    'Colonnade': ((2.5,6,2.3,4,.17,.55), 2,1,.2),
    'Shelves': ((.79,3.6,1.4,2.9,.25,.76), 4,4,.069),
    'Lattice': ((.6,2.8,.6,2,.055,.22), 6,6,.064),
    'Awning': ((1.6,4.5,.35,1.1,.76,1.62), 9,3,.074),
    'Counter': ((1.1,3.7,.75,1.27,.45,.97), 5,3,.067),
    'Bench': ((1.1,2.9,.72,1.15,.32,.85), 5,3,.052),
    'PackingCase': ((.4,1.4,.28,1.05,.25,.9), 6,2,.051),
    'Signboard': ((.75,3,.28,.87,.05,.24), 4,2,.039),
}


def fit(records, bands):
    found = {}
    for record in records:
        dims = [float(record[k]) for k in ('水平长边m','高度m','水平短边m')]
        if all(lo <= v <= hi for v,lo,hi in zip(dims,bands[::2],bands[1::2])):
            found.setdefault(record['位置序列SHA256'],dims)
    if len(found) < 6:
        raise ValueError(f'not enough samples for {bands}')
    axes = [quantiles(axis,n=4,method='inclusive') for axis in zip(*found.values())]
    return len(found), list(zip(*axes))


def generate(review, target):
    with review.open(encoding='utf-8-sig',newline='') as source:
        records = list(csv.DictReader(source))
    text = '''[gd_scene format=3]

[ext_resource type="Script" path="res://world/structure/LevelStructure3D.gd" id="root"]
[ext_resource type="PackedScene" path="res://levels/prologue_imperial_tower/PeriodPiece.tscn" id="piece"]

[node name="SizeStudies" type="Node3D"]
script = ExtResource("root")
editor_grid = 0.05
'''
    z = -10.0
    for family,(bands,bays,rows,section) in BANDS.items():
        count, variants = fit(records,bands)
        print(family,count, variants)
        text += f'\n[node name="{family}" type="Node3D" parent="."]\nposition = Vector3(0, 0, {z:.2f})\nmetadata/sample_count = {count}\n'
        for i,(w,h,d) in enumerate(variants):
            text += f'''
[node name="{family}_P{(i+1)*25}" parent="{family}" instance=ExtResource("piece")]
position = Vector3({(i-1)*6.6:.2f}, 0, 0)
recipe = "{family}"
width = {w:.2f}
height = {h:.2f}
depth = {d:.2f}
section = {section}
bays = {bays}
rows = {rows}
'''
            if family in ('GableRoof','Awning','Lattice'):
                text += 'infill = Color(0.23, 0.48, 0.49, 1)\n'
            if family == 'Shelves':
                text += f'stock_density = 0.67\nstock_seed = {1900+i}\n'
        z += bands[5] + 1.3
    target.write_text(text,encoding='utf8',newline='\n')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('review', type=Path)
    parser.add_argument('target',type=Path)
    args = parser.parse_args()
    if args.target.suffix != '.tscn' or args.target.exists():
        parser.error('supply a new .tscn path, not an existing authored scene')
    generate(args.review,args.target)
