"""Blender background job. Read library names only, without appending any objects."""
from collections import Counter
import csv
from pathlib import Path
import re
import sys

import bpy


def inventory(folder):
    # Sort by stem to keep stable source references regardless of host separators.
    for path in sorted(folder.rglob("*.blend"), key=lambda p: p.stem):
        with bpy.data.libraries.load(str(path.resolve()), link=False) as (library, _):
            yield path.stem.split("-")[0], Counter(
                re.sub(r"\.\d{3,}$", "", name).strip() for name in library.meshes
            )


def report(folder, dest):
    if dest.exists():
        raise FileExistsError(dest)
    dest.mkdir(parents=True)
    with Path(__file__).with_name("members.tsv").open(encoding="utf8") as stream:
        specs = list(csv.DictReader(stream, delimiter="\t"))
    with (Path(__file__).parent / "pending" / "members.tsv").open(encoding="utf8") as stream:
        specs.extend(csv.DictReader(stream, delimiter="\t"))
    hits = {s["pattern"]: Counter() for s in specs}
    sources = list(inventory(folder))
    if not sources or len({k for k, _ in sources}) != len(sources):
        raise ValueError("Missing sources or ambiguous archive keys")
    with (dest / "mesh_names.tsv").open("w", encoding="utf8", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(["archive", "name", "blocks", "keyword_candidates"])
        for archive, names in sources:
            for name, count in sorted(names.items()):
                keys = [s["pattern"] for s in specs if s["keyword"] in name]
                for key in keys:
                    hits[key][archive] += count
                writer.writerow([archive, name, count, ",".join(keys)])
    with (dest / "evidence.tsv").open("w", encoding="utf8", newline="") as stream:
        writer = csv.writer(stream, delimiter="\t", lineterminator="\n")
        writer.writerow(["pattern", "blocks", "archives"])
        for key, counts in hits.items():
            writer.writerow([key, sum(counts.values()), ",".join(sorted(counts))])
    print(len(sources), "libraries", sum(sum(c.values()) for _, c in sources), "mesh blocks")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    report(Path(args[0]), Path(args[1]))
