"""Batch-build W22 procedural families and original hillside street fittings for Godot."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import tempfile
import sys

# Repository layout forbids __pycache__ under tools.
sys.dont_write_bytecode = True

from w22_grove import trunk, types
from w22_mesh import Work, X, Y, cos, sin, tau, add, mul

ROOT = Path(__file__).resolve().parents[3]
PALETTE = dict(twig='6c4431', fern='47845a', jade='26796e', bay='3f7054', lime='99bc56',
               deep='26444a', vein='b4ba66', ochre='df8a32', reed='b4ae66', coral='ed6d60',
               pearl='fff0da', pollen='ffcd50', bark='81523d', iron='344157', gold='cb8a3b',
               wood='a95e3a', glaze='488e99', straw='c5955b', soil='533933')


def fittings(w):
    # Z up in the generator; all placements in metres.
    for i, length in enumerate((1.25, 1.85, 2.45)):
        g = w.prototype(f'bench{i}')
        for j in range(5):
            g.box('wood', (0, (j-2)*.093, .435), (length, .083, .044), .006)
        for sign in (-1, 1):
            x = sign*(length/2-.16)
            g.bar('iron', (x,-.217,.39), (x,.217,.39), .057, .05, .006)
            for side in (-1, 1):
                g.rod('iron', (x,side*.21,0), (x,side*.16,.39), .023, 8, .031)
            g.bar('iron', (x,.222,.385), (x,.324,.92), .04, .047, .005)
        for j in range(3):
            g.box('wood', (0,.236+j*.021,.643+j*.11), (length,.038,.093), .008)

    for i, radius in enumerate((.22, .34, .48)):
        g = w.prototype(f'planter{i}')
        h = .24 + radius*.49
        g.rod('glaze', (0,0,0), (0,0,h), radius*.68, 24, radius)
        g.rod('soil', (0,0,h-.009), (0,0,h+.003), radius*.96, 24)
        for z, r in ((.032,.68+.032*.32/h), (h-.051,1-.051*.32/h), (h,1)):
            g.hoop('gold' if z != h else 'glaze', (0,0,z), radius*r, .012, 24, 6, X, Y)
        for j in range(11):
            a = j*tau/11
            g.oval('pearl', ((radius*(1-.085*.32/h))*cos(a),(radius*(1-.085*.32/h))*sin(a),h-.085), (.016,.016,.032))

    for i, height in enumerate((.38, .58, .82)):
        g = w.prototype(f'cargo{i}')
        for j in range(6):
            g.box('wood', ((j-2.5)*.125,0,height/2), (.121,.52,height), .006)
        for x in (-.26, .26):
            for y in (-.268, .268):
                g.box('iron', (x,y,height/2), (.058,.019,height), .003)
                for z in (.04, height-.04):
                    g.rod('gold', (x,y,z), (x,y*1.05,z), .012, 8)
            g.box('iron', (x,0,height+.008), (.058,.554,.016), .003)

    for i in range(3):
        g = w.prototype(f'sapling{i}')
        h = 1.45 + .22*i
        trunk(g, [(0,0,0,.083),(.05,0,.45,.06),(-.07,.08,h*.73,.041),(0,0,h,.019)], n=9, div=3)
        for j in range(5):
            a = 2.4*j+i
            p = (-.07,.08,h*.73) if j < 3 else (0,0,h)
            tip = add(p, (.36*cos(a),.36*sin(a),.31))
            g.rod('twig', p, tip, .021, 7, .007)
            crown = w.prototypes['crown'+str(j)]
            offset = g.verts(add(tip,mul(v,.64)) for v in crown.v)
            for face, mat, soft in zip(crown.f, crown.m, crown.s):
                g.face([offset+k for k in face],mat,soft)


def recipes(seed):
    w = Work()
    types(w, seed)
    fittings(w)
    for key, mesh in w.prototypes.items():
        if not mesh.f or set(mesh.m).difference(PALETTE):
            raise ValueError(key)
        yield dict(key=key, vertices=[(x,z,-y) for x,y,z in mesh.v],
                   faces=mesh.f, colors=[PALETTE[m] for m in mesh.m], smooth=mesh.s)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--seed', type=int, default=190012)
    parser.add_argument('--godot', default=os.environ.get('GODOT_BIN','godot'))
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as tmp:
        source = Path(tmp)/'recipes.json'
        source.write_text(json.dumps(list(recipes(args.seed))), encoding='utf8')
        subprocess.run([args.godot, '--headless', '--path', str(ROOT), '-s',
                        'res://tools/prologue_modeling/w22/bake.gd', '--', '--no-mouse-capture',
                        '--no-rule-save', str(source)], check=True)
