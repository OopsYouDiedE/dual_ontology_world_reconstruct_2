"""Build renamed OFL subsets for the gallery and Godot. Requires fontTools 4.69.1."""
import json
import shutil
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[3]
FONT = HERE.parents[1] / "fonts"
ASSETS = ROOT / "assets/newspaper/proofs"
TYPE = HERE / "type"
ASSETS.mkdir(parents=True, exist_ok=True)
TYPE.mkdir(exist_ok=True)
sources = [
    HERE / "copy.js", HERE / "plates.js", HERE / "index.html", FONT / "letterpress_ink.js",
    ROOT / "assets/newspaper/charter_1912/reading.json",
    ROOT / "framework/documents/NewspaperCatalog.gd",
    ROOT / "framework/ui/NewspaperReaderOverlay.gd",
    ROOT / "levels/sandbox/test_print_inspection/test_print_inspection.gd",
]
text = "".join(p.read_text(encoding="utf-8") for p in sources)
chars = {c for c in text if ord(c) >= 32} | set(map(chr, range(32, 127)))

def make(name, source, wanted, required=False):
    font = TTFont(FONT / source, recalcTimestamp=False)
    keep = {c for c in wanted if ord(c) in font.getBestCmap()}
    if required and keep != wanted:
        raise ValueError(name + " missing " + "".join(sorted(wanted - keep)))
    opts = subset.Options()
    opts.name_IDs = ["*"]
    opts.name_languages = ["*"]
    opts.layout_features += ["vert", "vrt2"]
    worker = subset.Subsetter(options=opts)
    worker.populate(text="".join(sorted(keep)))
    worker.subset(font)
    names = font["name"]
    for i in [1, 2, 3, 4, 6, 16, 17, 18, 21, 22, 25]:
        names.removeNames(nameID=i)
    for i, s in {1:name, 2:"Regular", 3:name+"-1", 4:name, 6:name}.items():
        names.setName(s, i, 3, 1, 0x409)
    if name == "PressReader":
        font.save(ASSETS / (name + ".ttf"))
    else:
        font.flavor = "woff"
        font.save(TYPE / (name + ".woff"))
    print(name, len(keep))
    return "".join(sorted(keep))

# Heavy Song for the Chinese railway cover, including generated issue dates.
make("PressTitle", "zh/NotoSerifSC-Variable.ttf", set("鐵道與山水遊覽報十圓可西湖否春季特大號第期0123456789〇一二三四五六七八九年月日"), True)
make("PressReader", "zh/NotoSerifSC-Regular.ttf", chars, True)
shutil.copyfile(FONT / "licenses/notoserifsc.txt", ASSETS / "OFL.txt")
# Display faces only need composed headings. Dynamic text defaults to the full reading face.
display = chars.intersection((HERE / "plates.js").read_text(encoding="utf-8") + "".join(map(chr, range(32, 127))))
faces = {}
for name, file in (
    ("Brush", "ja/YujiBoku-Regular.ttf"), ("Kai", "zh/LXGWWenKai-Regular.ttf"),
    ("Sans", "zh/NotoSansSC-Variable.ttf"), ("Fang", "zh/ZhuqueFangsong-Regular.ttf"),
    ("Roman", "en/OldStandard-Regular.ttf"), ("RomanBold", "en/OldStandard-Bold.ttf"),
    ("Black", "en/UnifrakturMaguntia-Book.ttf"),
):
    faces[name] = make("Press" + name, file, display)
(TYPE / "coverage.js").write_text("const pressCoverage = " + json.dumps(faces, ensure_ascii=False)
                                 + ";\n", encoding="utf-8", newline="\n")
