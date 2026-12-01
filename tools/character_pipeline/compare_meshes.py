"""Compare character GLB meshes side by side (read-only).

Usage:
    python -I tools/character_pipeline/compare_meshes.py A.glb B.glb [C.glb ...] [--out DIR]

Writes report.md and report.json (default: .runtime/mesh_compare/).
Skinned vertices are posed with the rest skeleton, so heights are in metres as Godot sees them.
"""
from __future__ import annotations

import argparse
import json
import struct
from collections import Counter, defaultdict
from pathlib import Path

import numpy as np

ROOT = Path(__file__).resolve().parents[2]
COMPONENTS = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


class Glb:
    def __init__(self, path: Path):
        data = path.read_bytes()
        json_len = struct.unpack_from("<I", data, 12)[0]
        self.j = json.loads(data[20:20 + json_len])
        offset = 20 + json_len
        self.bin = data[offset + 8:] if len(data) > offset else b""
        self.path = path
        self.size = len(data)

    def accessor(self, index: int) -> np.ndarray:
        acc = self.j["accessors"][index]
        dtype = np.dtype(COMPONENTS[acc["componentType"]])
        width = WIDTH[acc["type"]]
        if "bufferView" in acc:
            out = self._dense(acc, dtype, width)
        else:
            out = np.zeros((acc["count"], width), dtype=dtype)
        if "sparse" in acc:  # morph targets are often stored as sparse deltas
            sp = acc["sparse"]
            idx = self._dense({**sp["indices"], "count": sp["count"]}, np.dtype(COMPONENTS[sp["indices"]["componentType"]]), 1)[:, 0]
            out = out.copy()
            out[idx] = self._dense({**sp["values"], "count": sp["count"]}, dtype, width)
        if acc.get("normalized") and dtype.kind in "iu":
            out = out.astype(np.float32) / np.iinfo(dtype).max
        return out if width > 1 else out[:, 0]

    def _dense(self, acc: dict, dtype: np.dtype, width: int) -> np.ndarray:
        view = self.j["bufferViews"][acc["bufferView"]]
        start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
        stride = view.get("byteStride", 0) or dtype.itemsize * width
        raw = np.frombuffer(self.bin, dtype=np.uint8, count=stride * (acc["count"] - 1) + dtype.itemsize * width, offset=start)
        rows = np.lib.stride_tricks.as_strided(raw, shape=(acc["count"], dtype.itemsize * width), strides=(stride, 1))
        return np.ascontiguousarray(rows).view(dtype).reshape(acc["count"], width)

    def image_size(self, image: dict) -> tuple[int, int] | None:
        if "bufferView" not in image:
            return None
        view = self.j["bufferViews"][image["bufferView"]]
        head = self.bin[view.get("byteOffset", 0):view.get("byteOffset", 0) + 32]
        if head[:8] == b"\x89PNG\r\n\x1a\n":
            return struct.unpack(">II", head[16:24])
        if head[:2] == b"\xff\xd8":  # JPEG: walk segments for SOF
            blob = self.bin[view.get("byteOffset", 0):view.get("byteOffset", 0) + view["byteLength"]]
            i = 2
            while i < len(blob) - 9:
                if blob[i] != 0xFF:
                    i += 1
                    continue
                marker, length = blob[i + 1], struct.unpack(">H", blob[i + 2:i + 4])[0]
                if marker in (0xC0, 0xC1, 0xC2):
                    h, w = struct.unpack(">HH", blob[i + 5:i + 9])
                    return w, h
                i += 2 + length
        return None


def local_matrix(node: dict) -> np.ndarray:
    if "matrix" in node:
        return np.array(node["matrix"], dtype=np.float64).reshape(4, 4).T
    t = np.array(node.get("translation", [0, 0, 0]), dtype=np.float64)
    x, y, z, w = node.get("rotation", [0, 0, 0, 1])
    s = np.array(node.get("scale", [1, 1, 1]), dtype=np.float64)
    r = np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
        [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
        [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)],
    ])
    m = np.eye(4)
    m[:3, :3] = r * s
    m[:3, 3] = t
    return m


def world_matrices(j: dict) -> tuple[dict[int, np.ndarray], dict[int, int]]:
    parent = {c: i for i, n in enumerate(j["nodes"]) for c in n.get("children", [])}
    cache: dict[int, np.ndarray] = {}

    def world(i: int) -> np.ndarray:
        if i not in cache:
            cache[i] = (world(parent[i]) if i in parent else np.eye(4)) @ local_matrix(j["nodes"][i])
        return cache[i]

    for i in range(len(j["nodes"])):
        world(i)
    return cache, parent


def edge_stats(tris: np.ndarray, pos: np.ndarray) -> dict:
    """Topology on welded positions (UV seams split glTF vertices, so weld first)."""
    _, weld = np.unique(np.round(pos, 5), axis=0, return_inverse=True)
    weld = weld.reshape(-1)
    t = weld[tris]
    degenerate = int(np.sum((t[:, 0] == t[:, 1]) | (t[:, 1] == t[:, 2]) | (t[:, 0] == t[:, 2])))
    edges = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), axis=1)
    _, counts = np.unique(edges, axis=0, return_counts=True)
    # connected components on welded graph
    parent = np.arange(weld.max() + 1)

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for a, b in edges:
        ra, rb = find(a), find(b)
        if ra != rb:
            parent[ra] = rb
    used = np.unique(t)
    islands = len({find(v) for v in used})
    a, b, c = pos[tris[:, 0]], pos[tris[:, 1]], pos[tris[:, 2]]
    area = 0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1)
    lengths = np.stack([np.linalg.norm(b - a, axis=1), np.linalg.norm(c - b, axis=1), np.linalg.norm(a - c, axis=1)], 1)
    sliver = int(np.sum(lengths.max(1) / np.maximum(2 * area / np.maximum(lengths.max(1), 1e-12), 1e-12) > 20))
    return {
        "welded_vertices": int(used.size),
        "uv_seam_split_ratio": round(len(pos) / max(used.size, 1), 2),
        "open_edges": int(np.sum(counts == 1)),
        "non_manifold_edges": int(np.sum(counts > 2)),
        "degenerate_tris": degenerate,
        "sliver_tris(aspect>20)": sliver,
        "islands": islands,
        "surface_m2": round(float(area.sum()), 4),
    }


def analyse(path: Path) -> dict:
    g = Glb(path)
    j = g.j
    worlds, parents = world_matrices(j)
    skins = j.get("skins", [])
    joint_names = {}
    head_set: set[int] = set()
    skin_mats = []
    for skin in skins:
        inv = g.accessor(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1) if "inverseBindMatrices" in skin else np.tile(np.eye(4), (len(skin["joints"]), 1, 1))
        skin_mats.append(np.stack([worlds[n] @ inv[k] for k, n in enumerate(skin["joints"])]))
        for n in skin["joints"]:
            joint_names[n] = j["nodes"][n].get("name", str(n))
        head = next((n for n in skin["joints"] if joint_names[n].lower().split(":")[-1] in ("head", "head_01")), None)
        if head is not None:
            stack = [head]
            while stack:
                cur = stack.pop()
                head_set.add(cur)
                stack.extend(j["nodes"][cur].get("children", []))

    mesh_nodes = [(i, n) for i, n in enumerate(j["nodes"]) if "mesh" in n]
    parts, all_pos, head_pos, body_pos = [], [], [], []
    tri_total = vert_total = 0
    head_tris = 0
    max_influences = 0
    for node_index, node in mesh_nodes:
        mesh = j["meshes"][node["mesh"]]
        names = mesh.get("extras", {}).get("targetNames", [])
        for prim in mesh["primitives"]:
            attrs = prim["attributes"]
            pos = g.accessor(attrs["POSITION"]).astype(np.float64)
            tris = g.accessor(prim["indices"]).reshape(-1, 3) if "indices" in prim else np.arange(len(pos)).reshape(-1, 3)
            dominant = None
            if "skin" in node and "JOINTS_0" in attrs:
                joints = g.accessor(attrs["JOINTS_0"]).astype(int)
                weights = g.accessor(attrs["WEIGHTS_0"]).astype(np.float64)
                max_influences = max(max_influences, int(np.max(np.sum(weights > 1e-3, axis=1))))
                mats = skin_mats[node["skin"]]
                homo = np.c_[pos, np.ones(len(pos))]
                posed = np.zeros((len(pos), 3))
                for k in range(4):
                    posed += weights[:, k:k + 1] * np.einsum("nij,nj->ni", mats[joints[:, k]], homo)[:, :3]
                pos_w = posed
                skin_joints = skins[node["skin"]]["joints"]
                dominant = np.array([skin_joints[jt] for jt in joints[np.arange(len(joints)), np.argmax(weights, 1)]])
            else:
                pos_w = (worlds[node_index] @ np.c_[pos, np.ones(len(pos))].T).T[:, :3]
            all_pos.append(pos_w)
            in_head = np.isin(dominant, list(head_set)) if dominant is not None else np.zeros(len(pos), bool)
            head_pos.append(pos_w[in_head])
            head_tris += int(np.sum(in_head[tris].all(axis=1)))
            mat = j["materials"][prim["material"]] if "material" in prim else {}
            topo = edge_stats(tris, pos_w)
            parts.append({
                "part": mesh.get("name", node.get("name")),
                "tris": int(len(tris)),
                "verts": int(len(pos)),
                "material": mat.get("name"),
                "alpha": mat.get("alphaMode", "OPAQUE"),
                "double_sided": bool(mat.get("doubleSided", False)),
                "attributes": sorted(attrs),
                "morph_targets": len(prim.get("targets", [])),
                "morph_names": names,
                "height_range_m": [round(float(pos_w[:, 1].min()), 3), round(float(pos_w[:, 1].max()), 3)],
                **topo,
            })
            tri_total += len(tris)
            vert_total += len(pos)
    pts = np.concatenate(all_pos)
    lo, hi = pts.min(0), pts.max(0)
    heads = np.concatenate(head_pos) if head_pos else np.zeros((0, 3))
    head_h = float(heads[:, 1].max() - heads[:, 1].min()) if len(heads) else None
    images = [{"name": im.get("name"), "size": g.image_size(im)} for im in j.get("images", [])]
    morphs = sorted({n for p in parts for n in p["morph_names"]})
    return {
        "file": str(path.relative_to(ROOT) if path.is_relative_to(ROOT) else path),
        "file_mb": round(g.size / 1e6, 2),
        "parts": parts,
        "tris": tri_total,
        "verts": vert_total,
        "bbox_m": {"height": round(float(hi[1] - lo[1]), 3), "width_x": round(float(hi[0] - lo[0]), 3), "depth_z": round(float(hi[2] - lo[2]), 3)},
        "head_region_height_m": round(head_h, 3) if head_h else None,
        "heads_tall(est.)": round(float(hi[1] - lo[1]) / head_h, 2) if head_h else None,
        "head_region_tris": head_tris,
        "head_tri_share": round(head_tris / max(tri_total, 1), 3),
        "joints": len(joint_names),
        "joint_names": sorted(joint_names.values()),
        "max_influences_per_vertex": max_influences,
        "materials": [{"name": m.get("name"), "alpha": m.get("alphaMode", "OPAQUE")} for m in j.get("materials", [])],
        "images": images,
        "morph_target_names": morphs,
        "separate_face_parts": [p["part"] for p in parts if any(k in (p["part"] or "").lower() for k in ("eye", "teeth", "tongue", "brow", "lash"))],
        "animations": [a.get("name") for a in j.get("animations", [])],
    }


def render(reports: list[dict]) -> str:
    names = [Path(r["file"]).stem for r in reports]
    rows = [
        ("文件大小 MB", "file_mb"), ("三角面", "tris"), ("顶点（glTF）", "verts"), ("网格部件数", lambda r: len(r["parts"])),
        ("身高 m（静止姿势）", lambda r: r["bbox_m"]["height"]), ("宽 / 深 m", lambda r: f'{r["bbox_m"]["width_x"]} / {r["bbox_m"]["depth_z"]}'),
        ("头部区域高 m（估）", "head_region_height_m"), ("头身比（估，含发帽）", "heads_tall(est.)"),
        ("头部三角面 / 占比", lambda r: f'{r["head_region_tris"]} / {r["head_tri_share"]:.0%}'),
        ("骨骼数", "joints"), ("单顶点最大骨骼影响", "max_influences_per_vertex"),
        ("材质（半透明数）", lambda r: f'{len(r["materials"])}（{sum(m["alpha"] == "BLEND" for m in r["materials"])}）'),
        ("贴图", lambda r: "<br>".join(f'{i["name"]} {i["size"][0]}×{i["size"][1]}' if i["size"] else str(i["name"]) for i in r["images"])),
        ("表情形态键数", lambda r: len(r["morph_target_names"])),
        ("独立五官部件", lambda r: "、".join(r["separate_face_parts"]) or "无"),
        ("开放边（合计）", lambda r: sum(p["open_edges"] for p in r["parts"])),
        ("非流形边（合计）", lambda r: sum(p["non_manifold_edges"] for p in r["parts"])),
        ("退化三角面（合计）", lambda r: sum(p["degenerate_tris"] for p in r["parts"])),
        ("细长三角面（合计）", lambda r: sum(p["sliver_tris(aspect>20)"] for p in r["parts"])),
        ("网格岛数（合计）", lambda r: sum(p["islands"] for p in r["parts"])),
        ("动画片段", lambda r: len(r["animations"])),
    ]
    out = ["# 角色网格对比", "", "| 指标 | " + " | ".join(names) + " |", "|---" * (len(names) + 1) + "|"]
    for label, key in rows:
        vals = [key(r) if callable(key) else r.get(key) for r in reports]
        out.append(f"| {label} | " + " | ".join("—" if v is None else str(v) for v in vals) + " |")
    if len(reports) >= 2:
        a, b = (set(r["joint_names"]) for r in reports[:2])
        out += ["", f"## 骨骼名对照（{names[0]} vs {names[1]}）", "",
                f"- 共有 {len(a & b)} 根；仅 {names[0]} 有 {len(a - b)} 根；仅 {names[1]} 有 {len(b - a)} 根",
                f"- 仅 {names[0]}：{', '.join(sorted(a - b)) or '无'}",
                f"- 仅 {names[1]}：{', '.join(sorted(b - a)) or '无'}"]
    for name, r in zip(names, reports):
        out += ["", f"## {name} 分部件", "", "| 部件 | 三角面 | 顶点 | 材质 | 透明 | 形态键 | 开放边 | 非流形边 | 岛 | 高度范围 m |", "|---|---|---|---|---|---|---|---|---|---|"]
        for p in r["parts"]:
            out.append(f'| {p["part"]} | {p["tris"]} | {p["verts"]} | {p["material"]} | {p["alpha"]} | {p["morph_targets"]} | {p["open_edges"]} | {p["non_manifold_edges"]} | {p["islands"]} | {p["height_range_m"]} |')
        if r["morph_target_names"]:
            out += ["", f"形态键：{', '.join(r['morph_target_names'])}"]
    out += ["", "注：头部区域 = 主权重落在 head 骨及其子骨上的顶点，含头发/帽子，故头身比为粗估，不等于 6.5 头身验收口径（颏底到裸颅顶）。",
            "开放边按焊接后的位置统计；衣服开口、袖口、眼球等独立部件本来就会有开放边。"]
    return "\n".join(out) + "\n"


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("glb", nargs="+", type=Path)
    parser.add_argument("--out", type=Path, default=ROOT / ".runtime" / "mesh_compare")
    args = parser.parse_args()
    reports = [analyse(p.resolve()) for p in args.glb]
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / "report.json").write_text(json.dumps(reports, ensure_ascii=False, indent=1), encoding="utf-8")
    md = render(reports)
    (args.out / "report.md").write_text(md, encoding="utf-8")
    print(md)


if __name__ == "__main__":
    main()
