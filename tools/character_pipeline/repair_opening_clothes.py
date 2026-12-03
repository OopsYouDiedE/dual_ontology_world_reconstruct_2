"""Bake localized outfit fitting for the four audited production heroes.

    python tools/character_pipeline/repair_opening_clothes.py ORIGINAL.glb OUTPUT.glb

Requires NumPy and SciPy. The original is read-only; use an output under .runtime/.
"""
from __future__ import annotations

import argparse
from hashlib import sha256
import json
from pathlib import Path
import struct

import numpy as np

from compare_meshes import Glb, world_matrices


# This is an asset-specific fitting pass: the Blender export combined all outfit pieces
# into one primitive. These half-open triangle ranges identify the audited shell pieces.
RECIPES = {
    "detective": ("34ab0327e3981f3c743fe30c02b498716dfbeecd35dee7cb27a82a5a9a721509", (5566, 10562)),
    "hale": ("6f2abb1d366ddb35f1fe0d976570560142c40910185102d8054843db0f9f75f6", (3190, 8048)),
}
# Second pass starts from the shipped GLBs, preserving the earlier opening fit.
CAST_RECIPES = {
    "detective": ("d5028b716ad1d4259f7ca03cd8903990d883fb88b5769454b9571ab39df7099d", (5566, 10562)),
    "hale": ("ae63cecb01c6b269ea7424469c026925555a2859ae8aa6c9e35a6d0a1d04f5e9", (3190, 8048)),
    "quer": ("4d755c15a33ba54daf76e1ec583b9d3f6e2d8e3cf22323b7c2e5e30c155c3af8", (9041, 13715)),
    "lucian": ("9fd475691fd7588a2651a2c2c954e1a7a2bcc6ca12e572f6798b6d1b0dd00327", (2658, 6018)),
}
HALE_BIB = (9346, 13107)
HALE_ARMS = (
    ("Right", (15122, 16329), (-0.277, 1.147, 0.034)),
    ("Left", (16329, 17542), (0.271, 1.143, 0.034)),
)


def ramp(start: float, end: float, value: np.ndarray) -> np.ndarray:
    t = np.clip((value - start) / (end - start), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


class Outfit:
    def __init__(self, glb: Glb, coat: tuple[int, int]):
        self.primitive = glb.j["meshes"][0]["primitives"][0]
        attrs = self.primitive["attributes"]
        self.rest = glb.accessor(attrs["POSITION"])
        self.positions = self.rest.copy()
        self.triangles = glb.accessor(self.primitive["indices"]).reshape(-1, 3)
        self.joints = glb.accessor(attrs["JOINTS_0"]).copy()
        self.weights = glb.accessor(attrs["WEIGHTS_0"]).copy()
        nodes = glb.j["skins"][0]["joints"]
        worlds, _ = world_matrices(glb.j)
        self.joint = {glb.j["nodes"][n]["name"].split(":")[-1]: i for i, n in enumerate(nodes)}
        self.pivots = np.array([worlds[n][:3, 3] for n in nodes])
        self.original = np.zeros((len(self.rest), len(nodes)))
        np.add.at(self.original, (np.arange(len(self.rest))[:, None], self.joints), self.weights)
        self.edited = self.original.copy()
        self.coat = self.part(coat)

    def part(self, bounds: tuple[int, int]) -> np.ndarray:
        return np.unique(self.triangles[slice(*bounds)])

    def blend(self, ids: np.ndarray, weight: np.ndarray, target: np.ndarray) -> None:
        w = weight[:, None]
        self.edited[ids] = (1 - w) * self.edited[ids] + w * target

    def fit_detective(self) -> None:
        # Use the adjacent leg at either side of the skirt. Leave the center and waist
        # bridged and ease the last rows toward the knee; exclude the sleeve panels.
        ids = self.coat
        x, y, _ = self.rest[ids].T
        blend = 0.90 * (1 - ramp(0.67, 0.96, y)) * ramp(0.035, 0.10, abs(x))
        blend *= 1 - ramp(0.187, 0.218, abs(x)) * ramp(0.77, 0.83, y)
        knee = 0.22 * (1 - ramp(0.498, 0.60, y))
        weights = np.zeros_like(self.edited[ids])
        for side, mask in (("Right", x < 0), ("Left", x >= 0)):
            weights[mask, self.joint[side + "UpLeg"]] = 1 - knee[mask]
            weights[mask, self.joint[side + "Leg"]] = knee[mask]
        self.blend(ids, blend, weights)

    def fit_hale(self) -> None:
        from scipy.spatial import cKDTree

        self._fit_hale_bib()
        for side, bounds, opening in HALE_ARMS:
            sleeve, skin = self.coat, self.part(bounds)
            upper, elbow = (self.joint[side + suffix] for suffix in ("Arm", "ForeArm"))
            a, b = self.pivots[[upper, elbow]]
            axis = (b - a) / np.linalg.norm(b - a)
            p = self.rest[sleeve] - b
            along = p @ axis
            radius = np.linalg.norm(p - along[:, None] * axis, axis=1)
            side_x = self.rest[sleeve, 0] * (1 if side == "Left" else -1)
            blend = ramp(-0.153, -0.038, along) * (1 - ramp(0.075, 0.115, radius)) * ramp(0.17, 0.224, side_x)
            # Match the roll to the underlying arm's axial weight distribution. Averaging
            # a ring avoids copying UV seams or irregular triangulation into the cuff.
            axial_skin = (self.rest[skin] - b) @ axis
            dist, nearest = cKDTree(axial_skin[:, None]).query(along[:, None], k=16)
            w = 1 / (dist + 0.002) ** 2
            fore = (w * self.original[skin[nearest], elbow]).sum(1) / w.sum(1)
            weights = np.zeros_like(self.edited[sleeve])
            weights[:, elbow], weights[:, upper] = fore, 1 - fore
            self.blend(sleeve, blend, weights)

            # Tuck only the overlap beneath the roll, tapering to zero into the bare arm.
            delta = self.rest[skin] - opening
            axial = delta @ axis
            radial = delta - axial[:, None] * axis
            radius = np.linalg.norm(radial, axis=1)
            inset = (1 - ramp(-0.009, 0.012, axial)) * np.minimum(radius * 0.32, 0.005)
            self.positions[skin] -= radial * (inset / np.maximum(radius, 0.005))[:, None]

    def _fit_hale_bib(self) -> None:
        # Keep the waist anchored and share the bend with the adjacent jacket above it.
        ids = self.part(HALE_BIB)
        x, y, z = self.rest[ids].T
        names = ("Hips", "Spine", "Spine1", "Spine2", "Neck")
        anchors = (1.010, 1.078, 1.205, 1.343, 1.490)
        spine = np.array([self.joint[name] for name in names])
        along = np.interp(y, anchors, np.arange(len(spine)))
        lower = along.astype(int)
        upper = np.minimum(lower + 1, len(spine) - 1)
        weights = np.zeros_like(self.edited[ids])
        np.add.at(weights, (np.arange(len(ids)), spine[lower]), 1 - (along - lower))
        np.add.at(weights, (np.arange(len(ids)), spine[upper]), along - lower)
        self.blend(ids, 0.52 * ramp(1.01, 1.11, y), weights)

        # Give the side panels under the lapels clearance; leave the central neckline and
        # the trousers at their authored positions. Maximum inset is 13 mm diagonally.
        covered = ramp(0.064, 0.127, abs(x)) * ramp(0.99, 1.06, y)
        self.positions[ids, 0] -= np.sign(x) * covered * 0.0104
        self.positions[ids, 2] -= covered * ramp(0.045, 0.129, z) * 0.0078

    def tuck_axis(self, ids, start, end, fade, amount) -> None:
        """Inset an inner layer radially around the limb, with the opening held in place."""
        a, b = (self.pivots[self.joint[name]] for name in (start, end))
        axis = (b - a) / np.linalg.norm(b - a)
        p = self.rest[ids] - a
        axial = p @ axis
        radial = p - axial[:, None] * axis
        radius = np.linalg.norm(radial, axis=1)
        inset = np.minimum(radius * 0.3, amount) * fade
        self.positions[ids] -= radial * (inset / np.maximum(radius, 1e-8))[:, None]

    def fit_cast(self, hero: str) -> None:
        if hero == "detective":
            # Vest sides sit behind the exposed central button line and high collar.
            ids = self.part((12131, 13729))
            self.tuck_torso(ids, sides=(0.042, 0.087), lower=0.90, upper=1.42, inset_x=0.012, inset_z=0.0)
        elif hero == "hale":
            # Keep the existing sleeve/forearm treatment, and finish the bib below the lapels.
            self.tuck_torso(self.part(HALE_BIB), sides=(0.035, 0.087), lower=0.94, upper=1.45,
                            inset_x=0.006, inset_z=0.014)
        elif hero == "quer":
            for side, sleeve, stocking in (("Right", (0, 569), (1618, 3144)), ("Left", (3144, 3695), (15753, 17231))):
                ids = self.part(sleeve)
                self.tuck_axis(ids, side + "ForeArm", side + "Hand", ramp(0.752, 0.82, self.rest[ids, 1]), 0.008)
                ids = self.part(stocking)
                self.tuck_axis(ids, side + "UpLeg", side + "Leg", ramp(0.380, 0.490, self.rest[ids, 1]), 0.008)
        elif hero == "lucian":
            # Recess the covered belt sides, preserving the front buckle and coat contours.
            ids = self.part((9434, 10553))
            x, y, z = self.rest[ids].T
            mask = (1 - ramp(0.075, 0.135, z)) * ramp(0.041, 0.100, abs(x))
            self.positions[ids, 0] -= np.sign(x) * mask * 0.011
            self.positions[ids, 2] += mask * (1 - ramp(-0.065, 0.01, z)) * 0.004
            shell = np.union1d(self.coat, self.part((16131, 18121)))
            self.follow_legs(shell, center=0.0, edges=(0.065, 0.125), height=(0.58, 0.93), strength=0.62)

    def tuck_torso(self, ids, *, sides, lower, upper, inset_x, inset_z) -> None:
        x, y, z = self.rest[ids].T
        mask = ramp(*sides, abs(x)) * ramp(lower, lower + 0.075, y) * (1 - ramp(upper, upper + 0.060, y))
        self.positions[ids, 0] -= np.sign(x) * mask * inset_x
        self.positions[ids, 2] -= mask * ramp(0.042, 0.090, z) * inset_z

    def follow_legs(self, ids, center, edges, height, strength) -> None:
        # Keep the upper garment pinned. Use the same leg influences as the layer beneath the hem.
        x, y, _ = self.rest[ids].T
        side = x - center
        blend = strength * ramp(*edges, abs(side)) * (1 - ramp(*height, y))
        target = np.zeros_like(self.edited[ids])
        for name, mask in (("Left", side >= 0), ("Right", side < 0)):
            knee_y = self.pivots[self.joint[name + "Leg"], 1]
            knee = 0.27 * (1 - ramp(knee_y, knee_y + 0.13, y[mask]))
            target[mask, self.joint[name + "UpLeg"]] = 1 - knee
            target[mask, self.joint[name + "Leg"]] = knee
        self.blend(ids, blend, target)

    def finish(self) -> None:
        changed = np.max(abs(self.edited - self.original), axis=1) > 1e-7
        weights = self.edited[changed]
        joints = np.argsort(-weights, axis=1, kind="stable")[:, :4]
        weights = np.take_along_axis(weights, joints, 1)
        self.joints[changed] = joints
        self.weights[changed] = weights / weights.sum(axis=1, keepdims=True)


def replace_accessor(glb: Glb, binary: bytearray, index: int, values: np.ndarray) -> None:
    a = glb.j["accessors"][index]
    v = glb.j["bufferViews"][a["bufferView"]]
    if "sparse" in a or "byteStride" in v or a.get("byteOffset", 0) or values.nbytes != v["byteLength"]:
        raise ValueError("Expected a dedicated, tightly packed clothing accessor")
    offset = v.get("byteOffset", 0)
    binary[offset:offset + values.nbytes] = values.tobytes()
    for field, reduce in (("min", np.min), ("max", np.max)):
        if field in a:
            a[field] = reduce(values, axis=0).tolist()


def repair(source: Path, output: Path) -> None:
    digest = sha256(source.read_bytes()).hexdigest()
    match = next(((hero, bounds, cast) for recipes, cast in ((RECIPES, False), (CAST_RECIPES, True))
                  for hero, (expected, bounds) in recipes.items() if digest == expected), None)
    if match is None:
        raise ValueError(f"Unaudited base export: {source} ({digest}). Recheck the garment ranges before fitting.")
    glb = Glb(source)
    hero, bounds, cast = match
    outfit = Outfit(glb, bounds)
    if cast:
        outfit.fit_cast(hero)
    elif hero == "detective":
        outfit.fit_detective()
    else:
        outfit.fit_hale()
    outfit.finish()

    # Patch the three cloth accessors in place in a *copy* of the GLB. A Blender round-trip
    # would also rewrite the skeleton, clips, face morphs, embedded textures, and vertex IDs.
    attrs = outfit.primitive["attributes"]
    binary = bytearray(glb.bin)
    if np.any(outfit.positions != outfit.rest):
        replace_accessor(glb, binary, attrs["POSITION"], outfit.positions)
    replace_accessor(glb, binary, attrs["JOINTS_0"], outfit.joints)
    replace_accessor(glb, binary, attrs["WEIGHTS_0"], outfit.weights)
    metadata = json.dumps(glb.j, separators=(",", ":"), ensure_ascii=True).encode("ascii")
    metadata += b" " * (-len(metadata) % 4)
    with output.open("xb") as handle:
        handle.write(struct.pack("<4sIIII", b"glTF", 2, 28 + len(metadata) + len(binary), len(metadata), 0x4E4F534A))
        handle.write(metadata)
        handle.write(struct.pack("<II", len(binary), 0x004E4942))
        handle.write(binary)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    repair(args.source, args.output)


if __name__ == "__main__":
    main()
