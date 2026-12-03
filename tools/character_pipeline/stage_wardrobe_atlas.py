"""Place newly baked wardrobe atlas textures next to a release GLB.

The original embedded textures stay byte-identical. Put output in a staging tree
before replacing any formal asset; the former embedded atlas blob is retained so
existing buffer offsets, skeleton and accessor data stay byte-identical.
"""

from __future__ import annotations

import argparse
import json
from pathlib import Path
import struct
import subprocess

from compare_meshes import Glb

ROOT = Path(__file__).resolve().parents[2]
SOURCE_REV = "12efe4c77645def33ac89244b6b3fae88e918a4f"  # The audited formal rigs and pre-retopology outfits.
HEROES = ("detective", "hale", "quer", "lucian")


def load_baseline(hero: str) -> bytes:
    if hero not in HEROES:
        raise ValueError(f"Unknown opening cast member: {hero}")
    return subprocess.check_output(
        ["git", "show", f"{SOURCE_REV}:assets/characters/heroes/{hero}.glb"], cwd=ROOT
    )


def place(source: Path, candidate: Path, target_dir: Path) -> Path:
    if not target_dir.resolve().is_relative_to(ROOT / ".runtime"):
        raise ValueError("Pack candidates into .runtime/ for review.")
    original = Glb(source)
    baked = Glb(candidate)
    name = source.stem
    target = target_dir / source.name
    if target.resolve() in {source.resolve(), candidate.resolve()}:
        raise ValueError("Prepare output outside the source directory.")
    if name not in HEROES:
        raise ValueError(f"Unknown opening cast member: {name}")
    for key in ("nodes", "skins", "animations", "scenes"):
        if baked.j[key] != original.j[key]:
            raise ValueError(f"The candidate changed production {key}.")
    if baked.bin[: len(original.bin)] != original.bin:
        raise ValueError("The binary payload of the audited source changed.")
    old_images = original.j.get("images", [])
    if baked.j["images"][: len(old_images)] != old_images:
        raise ValueError("The candidate changed textures outside the clothing bake.")
    atlas_dir = target_dir / "wardrobe"
    atlas_dir.mkdir(parents=True, exist_ok=True)
    kind_to_ext = {"image/png": "png", "image/jpeg": "jpg"}
    for i in range(len(old_images), len(baked.j["images"])):
        image = baked.j["images"][i]
        if "bufferView" not in image or image.get("mimeType") not in kind_to_ext:
            raise ValueError("Expected a baked PNG or JPEG atlas.")
        ext = kind_to_ext[image.pop("mimeType")]
        filename = f"{name}_atlas_{i - len(old_images) + 1}.{ext}"
        view = baked.j["bufferViews"][image.pop("bufferView")]
        offset = view.get("byteOffset", 0)
        data = baked.bin[offset : offset + view["byteLength"]]
        (atlas_dir / filename).write_bytes(data)
        image["uri"] = f"wardrobe/{filename}"
    if len(old_images) == len(baked.j["images"]):
        raise ValueError("No new wardrobe texture in the candidate.")
    doc = json.dumps(baked.j, ensure_ascii=True, separators=(",", ":")).encode()
    doc += b" " * (-len(doc) % 4)
    data = baked.bin
    target.write_bytes(
        struct.pack(
            "<4sIIII", b"glTF", 2, 28 + len(doc) + len(data), len(doc), 0x4E4F534A
        )
        + doc
        + struct.pack("<II", len(data), 0x004E4942)
        + data
    )
    return target


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(required=True, dest="mode")
    baseline = modes.add_parser("baseline", help="extract the audited source GLBs")
    baseline.add_argument("directory", type=Path)
    pack = modes.add_parser("pack", help="stage a candidate and its new atlases")
    pack.add_argument("source", type=Path)
    pack.add_argument("candidate", type=Path)
    pack.add_argument("target_dir", type=Path)
    args = parser.parse_args()
    if args.mode == "baseline":
        directory = args.directory.resolve()
        if not directory.is_relative_to(ROOT / ".runtime"):
            parser.error("Extract the baseline into .runtime/.")
        directory.mkdir(parents=True, exist_ok=True)
        for hero in HEROES:
            path = directory / f"{hero}.glb"
            path.write_bytes(load_baseline(hero))
            print(path)
    else:
        print(place(args.source, args.candidate, args.target_dir))
