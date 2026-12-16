"""Build the game's offline scene typefaces with fontTools 4.69.1 and the local press masters."""
from pathlib import Path
import math
import shutil

from fontTools import subset
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / 'docs/newspaper/fonts'
OUT = ROOT / 'assets/typography'
OUT.mkdir(exist_ok=True)
SOURCES = {
    'ShopBrush': ('zh/MaShanZheng-Regular.ttf', 'mashanzheng'),
    'StreetKai': ('zh/LXGWWenKai-Regular.ttf', 'lxgwwenkai'),
    'NoticeFang': ('zh/ZhuqueFangsong-Regular.ttf', 'zhuque'),
    'StationRoman': ('en/OldStandard-Bold.ttf', 'oldstandardtt'),
    'InterfaceSans': ('zh/NotoSansSC-Variable.ttf', 'notosanssc'),
}


def add_signs(font):
    # Missing symbols cannot depend on a platform emoji font. Draw outlines in em units.
    unit = font['head'].unitsPerEm
    for char in '↻▸↶✗':
        if ord(char) in font.getBestCmap():
            continue
        pen = TTGlyphPen(None)
        def polygon(points):
            for i,(x,y) in enumerate(points):
                (pen.moveTo if i==0 else pen.lineTo)((round(x*unit),round(y*unit)))
            pen.closePath()
        if char=='▸':
            polygon([(0.30,0.12),(0.74,0.39),(0.30,0.66)])
        elif char=='✗':
            polygon([(.17,.65),(.24,.72),(.5,.46),(.76,.72),(.83,.65),(.57,.39),
                     (.83,.13),(.76,.06),(.5,.32),(.24,.06),(.17,.13),(.43,.39)])
        else:
            def at(r,angle):
                a=math.radians(angle)
                return (.5+r*math.cos(a),.39+r*math.sin(a))
            if char=='↻':
                polygon([at(.374,a) for a in range(35,321,5)]+
                        [at(.286,a) for a in range(320,34,-5)])
                polygon([(.59,.54),(.86,.44),(.86,.74)])
            else:
                polygon([at(.376,a) for a in range(-40,161,5)]+
                        [at(.288,a) for a in range(160,-41,-5)])
                polygon([(.06,.72),(.11,.40),(.37,.58)])
        name=f'uni{ord(char):04X}'
        # Load the original advances before extending the glyph order.
        metrics=font['hmtx'].metrics
        vertical=font['vmtx'].metrics if 'vmtx' in font else None
        font['glyf'][name]=pen.glyph()
        font['glyf'][name].recalcBounds(font['glyf'])
        metrics[name]=(unit,font['glyf'][name].xMin)
        if vertical is not None:
            vertical[name]=(unit,0)
        for table in font['cmap'].tables:
            if table.isUnicode() and table.format in (4,12):
                table.cmap[ord(char)]=name


# The writing face is kept whole. Only the UI face is subset for the runtime.
needed = set(''.join(chr(i) for i in range(32,127)))
for folder in ('framework','levels','interactables','gameplay','world','docs/newspaper/proofs','docs/newspaper/charter_1912'):
    for file in sorted((ROOT/folder).rglob('*')):
        if file.suffix in ('.gd','.tscn','.json','.tres'):
            needed.update(file.read_text(encoding='utf-8'))
needed = {ord(ch) for ch in needed if ord(ch)>=32}
needed.update(ord(bytes([a,b]).decode('gb2312')) for a in range(161,248)
              for b in range(161,255) if bytes([a,b]).decode('gb2312','ignore'))
for name,(path,license_name) in SOURCES.items():
    font=TTFont(SRC/path,recalcTimestamp=False)
    if name=='InterfaceSans':
        opt=subset.Options()
        opt.name_IDs=['*']
        task=subset.Subsetter(options=opt)
        task.populate(unicodes=sorted(needed))
        task.subset(font)
        instantiateVariableFont(font,{'wght':480},inplace=True)
    if name in ('StreetKai','InterfaceSans'):
        add_signs(font)
    names=font['name']
    for i in (1,2,3,4,6,16,17,18,21,22,25):
        names.removeNames(nameID=i)
    for idx,value in {1:name,2:'Regular',3:name+'-1',4:name,6:name}.items():
        names.setName(value,idx,3,1,0x409)
    font.save(OUT/(name+'.ttf'))
    shutil.copyfile(SRC/'licenses'/(license_name+'.txt'),OUT/(name+'-OFL.txt'))
    print(name,len(font.getBestCmap()),flush=True)
