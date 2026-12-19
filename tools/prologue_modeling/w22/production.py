"""Produce original, editable designs from measured statistics. No identity claims."""
import csv
from pathlib import Path

# Curated exhibition dimensions in metres (frontage, height, depth).
SAMPLES = {
    'Canal': (6,.25,4), 'Terrace': (6,2,5), 'Cliff': (5,4,3),
    'Lotus': (.5,.35,.5), 'Petal': (.16,.08,.16), 'Willow': (4,6,4),
    'Bamboo': (1.5,4,1.5), 'Grass': (.55,.43,.55), 'Camellia': (.35,.42,.35),
    'Pine': (3,5,3), 'TileRoof': (5,1.5,3.6), 'Canopy': (3,.8,1.4),
    'Warehouse': (7,4,5), 'Townhouse': (5,7,4), 'Arcade': (8,7,5),
    'Viaduct': (12,4,3), 'Fence': (2.8,1.2,.22), 'Pier': (4,1.3,3),
    'Stair': (2,1.5,2.6), 'Window': (1.4,1.6,.14), 'Screen': (1.8,1.8,.12),
    'Gate': (2.4,3,.32), 'Lightbox': (1.8,.65,.18), 'Shutter': (1,1.6,.18),
    'Cabinet': (1.4,1.7,.55), 'Chest': (1,.65,.55), 'Settle': (1.7,.94,.62),
    'Desk': (1.3,.8,.68), 'Bookcase': (1.4,1.9,.44), 'Crate': (.93,.76,.66),
    'Flywheel': (1,1,.3), 'CableDrum': (1,1,.75), 'Valve': (.5,.5,.36),
    'Vase': (.33,.53,.33), 'Urn': (.42,.45,.42), 'Kettle': (.29,.28,.29),
    'Barrel': (.62,.94,.62), 'Beacon': (.5,.75,.5), 'Pendant': (.5,.7,.5),
    'Bollard': (.38,.94,.38), 'StreetLamp': (.81,3.6,.81)
}


def propose(group, dims, features):
    w,h,d = dims
    n,flat,wall,spread,a,b,c,e,f = features
    slope = 100-flat-wall
    if group == '地表':
        return 'Cliff' if wall>28 or h>w*.75 else 'Terrace'
    if group == '水面': return 'Canal'
    if group == '玻璃': return 'Window'
    if group == '花瓣': return 'Petal'
    if group == '植被':
        if h<.6: return 'Lotus' if h<w*.54 else 'Grass'
        if h>w*2.5: return 'Bamboo'
        if h<1.4: return 'Camellia'
        return 'Willow' if e>a else 'Pine'
    if group == '发光':
        if w>h*1.8 or d<w*.25: return 'Lightbox'
        if h>w*3: return 'StreetLamp'
        return 'Pendant' if c>max(a,f) else 'Beacon'
    if h<w*.35 and slope>45: return 'TileRoof' if spread>20 else 'Canopy'
    if w>12 or h>5:
        if h<w*.18: return 'Pier' if flat>60 else 'Viaduct'
        if a+10<e: return 'Arcade'
        return 'Warehouse' if h<w*.65 else 'Townhouse'
    if d<w*.19:
        if h<w*.61: return 'Fence'
        if wall>80: return 'Gate' if h>2 else 'Window'
        return 'Screen' if n>300 else 'Shutter'
    if h<w*.43:
        if w>2.2: return 'Stair' if flat>35 else 'Pier'
        return 'Settle' if a<c else 'Desk'
    if wall+flat>78:
        if h>w*1.12: return 'Bookcase' if n>600 else 'Cabinet'
        if d<w*.66: return 'Chest' if h<w*.79 else 'Desk'
        return 'Crate' if n<200 else 'Cabinet'
    if h>2*w: return 'Bollard' if h<1.6 else 'StreetLamp'
    if abs(w-h)<.25*w and spread>26:
        return 'Flywheel' if d<w*.5 else 'CableDrum'
    if w<.55 and c>e+5: return 'Kettle' if h<w else 'Vase'
    if w<.8 and n>1200: return 'Valve'
    if c>max(a,f): return 'Urn' if f<b else 'Barrel'
    return 'Bollard' if h>w else 'Chest'


def params(pattern, dims, seed, features):
    n,flat,wall,spread,*profile = features
    tint = 'b97a4d'
    if pattern in ('Lotus','Petal','Camellia'): tint = 'dc6376'
    if pattern in ('Pine','Willow','Bamboo','Grass'): tint = '518356'
    if pattern in ('Cliff','Terrace','Viaduct','Stair'): tint = '857968'
    if pattern in ('TileRoof','Window','Flywheel','Canal','Urn','Vase','Kettle','Cabinet'): tint = '32757a'
    if pattern in ('Warehouse','Townhouse','Arcade'): tint = 'edd5ab'
    if pattern in ('Gate','Pendant','Lightbox','Canopy'): tint = 'b63727'
    return dict(pattern=pattern,width=dims[0],height=dims[1],depth=dims[2],design_seed=seed,
                rows=min(6,2+spread//12),bays=min(9,2+n.bit_length()//3),
                curve=round(.07+.002*(100-flat-wall),3),tint=tint,
                luminous=pattern in ('Beacon','Pendant','StreetLamp','Lightbox'),
                profile=[max(.15,x/70) for x in profile])


def generate(records):
    with Path(__file__).with_name('features.tsv').open(encoding='utf8') as file:
        source = csv.reader(file,delimiter='\t')
        next(source)
        for r,row in zip(records,source,strict=True):
            if row[0]!=r['id'] or len(row)!=10: raise ValueError(r['id'])
            features = list(map(int,row[1:]))
            dims = [max(.001,x) for x in r['meters']]
            pattern = propose(r['group'],dims,features)
            yield dict(r,status='inferred',params=params(pattern,dims,r['seed'],features))


def samples():
    for i,(pattern,dims) in enumerate(SAMPLES.items()):
        yield dict(id=f'D:{i}',status='authored',group='原型',region='',
                   params=params(pattern,dims,1900+i,[1024,15,30,22,32,39,40,36,25]))


def members():
    with Path(__file__).with_name("members.tsv").open(encoding="utf8") as stream:
        for i, spec in enumerate(csv.DictReader(stream, delimiter="\t")):
            key = spec["pattern"]
            dims = [float(spec[k]) for k in ("width", "height", "depth")]
            fields = params(key, dims, 2800+i, [1024, 15, 30, 22, 32, 39, 40, 36, 25])
            fields.update(bays=4, rows=3, curve=.16,
                          luminous=key in ("HangingLamp", "StoneLight", "WallSconce", "BambooShade"))
            fields["tint"] = {"Garden": "508450", "Roofs": "406077", "Walls": "c9af88",
                              "Openings": "428787", "Spans": "958572"}.get(spec["group"], "ac5635")
            yield dict(id="M:"+key, status="authored", group=spec["group"], region="",
                       params=fields)
