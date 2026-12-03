"""Deterministic geometry/UV/rig checks for the detective wardrobe bake."""

from pathlib import Path
import sys
from hashlib import sha256
from tempfile import TemporaryDirectory

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/character_pipeline"))
from bake_detective_coat import COAT, REMOVED, SOURCE_SHA, Glb, bake
from stage_wardrobe_atlas import load_baseline


def main():
    source = ROOT / "assets/characters/heroes/detective.glb"
    runtime = ROOT / ".runtime"
    runtime.mkdir(exist_ok=True)
    with TemporaryDirectory(dir=runtime) as directory:
        if sha256(source.read_bytes()).hexdigest() != SOURCE_SHA:
            source = Path(directory) / "detective.glb"
            source.write_bytes(load_baseline("detective"))
        dest = Path(directory) / "coat.glb"
        report = Path(directory) / "coat.npz"
        bake(source, dest, report)
        old, new = Glb(source), Glb(dest)
        for key in ("nodes", "skins", "animations", "scenes"):
            assert new.j[key] == old.j[key], f"Production {key} changed"
        original = old.j["meshes"][0]["primitives"]
        converted = new.j["meshes"][0]["primitives"]
        assert converted[0]["attributes"] == original[0]["attributes"]
        assert converted[1 : len(original)] == original[1:]
        assert sum(b - a for a, b in REMOVED) >= COAT[1] - COAT[0]
        assert len(converted) == len(original) + 3
        positions = new.accessor(converted[-1]["attributes"]["POSITION"])
        weights = new.accessor(converted[-1]["attributes"]["WEIGHTS_0"])
        joints = new.accessor(converted[-1]["attributes"]["JOINTS_0"])
        assert np.isfinite(positions).all() and (weights >= 0).all()
        np.testing.assert_allclose(weights.sum(axis=1), 1, atol=1e-6)
        assert joints.max() < len(old.j["skins"][0]["joints"])
        with np.load(report) as mesh:
            stitched = mesh["positions"][mesh["indices"]]
            triangles_uv = mesh["uv"][mesh["uv_indices"]]
            area_3d = np.linalg.norm(
                np.cross(
                    stitched[:, 1] - stitched[:, 0], stitched[:, 2] - stitched[:, 0]
                ),
                axis=1,
            )
            a = triangles_uv[:, 1] - triangles_uv[:, 0]
            b = triangles_uv[:, 2] - triangles_uv[:, 0]
            assert (area_3d > 1e-8).all()
            assert (abs(a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]) > 1e-8).all()
            assert (triangles_uv > 0).all() and (triangles_uv < 1).all()
            assert set(range(14)).issubset(mesh["charts"])
            # UV splits preserve geometry exactly, including both sides of the sewn armhole.
            np.testing.assert_array_equal(
                positions[mesh["uv_indices"]], stitched.astype("f")
            )
        materials = new.j["materials"]
        for part in converted[-3:-1]:
            color = materials[part["material"]]["pbrMetallicRoughness"][
                "baseColorTexture"
            ]
            image = new.j["images"][new.j["textures"][color["index"]]["source"]]
            assert image["name"] == "Wardrobe_Slate_Wool_Atlas"
            assert image["mimeType"] == "image/png"
    print("Detective wardrobe geometry, UV, original clips and skin verified")


if __name__ == "__main__":
    main()
