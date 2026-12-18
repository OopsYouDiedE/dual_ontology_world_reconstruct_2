#!/usr/bin/env python3
"""
Round 3 / Worker 7 (R3-10): Deep glTF 2.0 Binary Geometry & Spatial Clearance Auditor.

Pure Python 3 (stdlib only) direct reader of GLB chunks and binary vertex/index buffers.
Audits all .glb files in assets/architecture/prologue/ for:
  1. Geometry & Draw-Call Hygiene (draw-call primitive batches, material count,
     NaN/Inf vertices, zero-area/degenerate triangles, missing NORMAL/TEXCOORD_0,
     non-unit root node scale).
  2. Chongqing 10-Segment Spatial Clearance & Coordinate Contract Audit
     (S1/S3 overpass clearance, S5/S6 skybridge clearance & overlap volume,
     S7 apron under ArchwayGate, S9 bridge pier abyss depth, S10 ImperialTower
     apex & abyss skirt, WingedAirship propeller nodes).
"""

import glob
import json
import math
import os
import struct
import sys

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
PROLOGUE_DIR = os.path.join(REPO_ROOT, "assets", "architecture", "prologue")

MAX_DRAW_CALLS = 40
MAX_MATERIALS = 20
DEGEN_AREA_EPS = 1e-10

# glTF 2.0 accessor type component counts and struct formats
TYPE_COUNTS = {
    "SCALAR": 1,
    "VEC2": 2,
    "VEC3": 3,
    "VEC4": 4,
    "MAT2": 4,
    "MAT3": 9,
    "MAT4": 16,
}

COMP_FMTS = {
    5120: ("b", 1),  # BYTE
    5121: ("B", 1),  # UNSIGNED_BYTE
    5122: ("h", 2),  # SHORT
    5123: ("H", 2),  # UNSIGNED_SHORT
    5125: ("I", 4),  # UNSIGNED_INT
    5126: ("f", 4),  # FLOAT
}


# ---------------------------------------------------------------------------
# Minimal 4x4 Matrix Math (Column-Major glTF -> Row-Major 4x4 lists)
# ---------------------------------------------------------------------------

def mat4_identity():
    return [
        [1.0, 0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0, 0.0],
        [0.0, 0.0, 1.0, 0.0],
        [0.0, 0.0, 0.0, 1.0],
    ]


def mat4_mul(a, b):
    out = [[0.0] * 4 for _ in range(4)]
    for i in range(4):
        ai0, ai1, ai2, ai3 = a[i]
        for j in range(4):
            out[i][j] = ai0 * b[0][j] + ai1 * b[1][j] + ai2 * b[2][j] + ai3 * b[3][j]
    return out


def mat4_from_trs(t, q, s):
    tx, ty, tz = t
    qx, qy, qz, qw = q
    sx, sy, sz = s
    xx, yy, zz = qx * qx, qy * qy, qz * qz
    xy, xz, yz = qx * qy, qx * qz, qy * qz
    wx, wy, wz = qw * qx, qw * qy, qw * qz
    return [
        [(1.0 - 2.0 * (yy + zz)) * sx, 2.0 * (xy - wz) * sy,         2.0 * (xz + wy) * sz,         tx],
        [2.0 * (xy + wz) * sx,         (1.0 - 2.0 * (xx + zz)) * sy, 2.0 * (yz - wx) * sz,         ty],
        [2.0 * (xz - wy) * sx,         2.0 * (yz + wx) * sy,         (1.0 - 2.0 * (xx + yy)) * sz, tz],
        [0.0,                          0.0,                          0.0,                          1.0],
    ]


def node_local_matrix(node):
    if "matrix" in node:
        m = node["matrix"]  # glTF stores column-major
        return [
            [m[0], m[4], m[8],  m[12]],
            [m[1], m[5], m[9],  m[13]],
            [m[2], m[6], m[10], m[14]],
            [m[3], m[7], m[11], m[15]],
        ]
    t = node.get("translation", [0.0, 0.0, 0.0])
    q = node.get("rotation", [0.0, 0.0, 0.0, 1.0])
    s = node.get("scale", [1.0, 1.0, 1.0])
    return mat4_from_trs(t, q, s)


def transform_pt(m, p):
    x, y, z = p
    return (
        m[0][0] * x + m[0][1] * y + m[0][2] * z + m[0][3],
        m[1][0] * x + m[1][1] * y + m[1][2] * z + m[1][3],
        m[2][0] * x + m[2][1] * y + m[2][2] * z + m[2][3],
    )


# ---------------------------------------------------------------------------
# Direct GLB Reader & Accessor Decoder
# ---------------------------------------------------------------------------

class GlbAsset:
    def __init__(self, path: str):
        self.path = path
        self.filename = os.path.basename(path)
        self.size_bytes = os.path.getsize(path)
        with open(path, "rb") as f:
            data = f.read()
        magic, version, total_len = struct.unpack_from("<4sII", data, 0)
        if magic != b"glTF" or version != 2:
            raise ValueError(f"{self.filename}: invalid GLB header ({magic}, v{version})")

        offset = 12
        self.gltf = None
        self.bin_data = b""
        while offset < len(data):
            chunk_len, chunk_type = struct.unpack_from("<I4s", data, offset)
            offset += 8
            chunk_bytes = data[offset:offset + chunk_len]
            offset += chunk_len
            if chunk_type == b"JSON":
                self.gltf = json.loads(chunk_bytes.decode("utf-8"))
            elif chunk_type == b"BIN\x00":
                self.bin_data = chunk_bytes

        if self.gltf is None:
            raise ValueError(f"{self.filename}: missing JSON chunk")

        self.nodes = self.gltf.get("nodes", [])
        self.meshes = self.gltf.get("meshes", [])
        self.materials = self.gltf.get("materials", [])
        self.accessors = self.gltf.get("accessors", [])
        self.buffer_views = self.gltf.get("bufferViews", [])
        self.scenes = self.gltf.get("scenes", [])
        self._accessor_cache = {}
        self.node_worlds = self._compute_node_worlds()

    def _compute_node_worlds(self):
        worlds = {}
        root_indices = []
        if self.scenes:
            scene_idx = self.gltf.get("scene", 0)
            root_indices = self.scenes[scene_idx].get("nodes", [])
        else:
            all_children = {c for n in self.nodes for c in n.get("children", [])}
            root_indices = [i for i in range(len(self.nodes)) if i not in all_children]

        self.root_indices = root_indices

        def walk(idx, parent_m):
            m = mat4_mul(parent_m, node_local_matrix(self.nodes[idx]))
            worlds[idx] = m
            for child in self.nodes[idx].get("children", []):
                walk(child, m)

        ident = mat4_identity()
        for r in root_indices:
            walk(r, ident)
        return worlds

    def read_accessor(self, acc_idx: int):
        if acc_idx in self._accessor_cache:
            return self._accessor_cache[acc_idx]
        acc = self.accessors[acc_idx]
        count = acc["count"]
        comp_type = acc["componentType"]
        acc_type = acc["type"]
        n_comp = TYPE_COUNTS[acc_type]
        fmt_char, comp_size = COMP_FMTS[comp_type]

        bv_idx = acc.get("bufferView")
        if bv_idx is None:
            zero = (0.0,) * n_comp if n_comp > 1 else 0
            res = [zero] * count
            self._accessor_cache[acc_idx] = res
            return res

        bv = self.buffer_views[bv_idx]
        base_off = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
        elem_size = n_comp * comp_size
        stride = bv.get("byteStride", elem_size)
        fmt = "<" + (fmt_char * n_comp)

        out = []
        if stride == elem_size and n_comp == 1:
            out = list(struct.unpack_from("<" + fmt_char * count, self.bin_data, base_off))
        else:
            unpack_from = struct.unpack_from
            buf = self.bin_data
            if n_comp == 1:
                for i in range(count):
                    out.append(unpack_from(fmt, buf, base_off + i * stride)[0])
            else:
                for i in range(count):
                    out.append(unpack_from(fmt, buf, base_off + i * stride))
        self._accessor_cache[acc_idx] = out
        return out

    def iter_scene_primitives(self, include_colonly=True, only_colonly=False):
        """Yield (node_idx, node_name, world_mat, prim_dict, is_colonly) for every scene node primitive."""
        for n_idx, world_m in self.node_worlds.items():
            node = self.nodes[n_idx]
            if "mesh" not in node:
                continue
            name = node.get("name", f"Node_{n_idx}")
            is_col = name.endswith("-colonly") or name.endswith("-col")
            if only_colonly and not is_col:
                continue
            if not include_colonly and is_col:
                continue
            mesh = self.meshes[node["mesh"]]
            for prim in mesh.get("primitives", []):
                yield n_idx, name, world_m, prim, is_col

    def get_world_verts_and_bounds(self, offset=(0.0, 0.0, 0.0), include_colonly=True, only_colonly=False):
        """Return (min_xyz, max_xyz, list_of_world_verts) shifted by offset."""
        ox, oy, oz = offset
        mn = [1e18, 1e18, 1e18]
        mx = [-1e18, -1e18, -1e18]
        verts_out = []
        for _n_idx, _name, wm, prim, _is_col in self.iter_scene_primitives(include_colonly=include_colonly, only_colonly=only_colonly):
            pos_acc = prim.get("attributes", {}).get("POSITION")
            if pos_acc is None:
                continue
            raw_verts = self.read_accessor(pos_acc)
            for v in raw_verts:
                wx, wy, wz = transform_pt(wm, v)
                wx += ox
                wy += oy
                wz += oz
                if wx < mn[0]: mn[0] = wx
                if wy < mn[1]: mn[1] = wy
                if wz < mn[2]: mn[2] = wz
                if wx > mx[0]: mx[0] = wx
                if wy > mx[1]: mx[1] = wy
                if wz > mx[2]: mx[2] = wz
                verts_out.append((wx, wy, wz))
        if not verts_out:
            return None, None, []
        return mn, mx, verts_out

    def iter_world_triangles(self, offset=(0.0, 0.0, 0.0), include_colonly=True, only_colonly=False):
        """Yield (v0, v1, v2, node_name, is_col) in world space shifted by offset."""
        ox, oy, oz = offset
        for _n_idx, name, wm, prim, is_col in self.iter_scene_primitives(include_colonly=include_colonly, only_colonly=only_colonly):
            mode = prim.get("mode", 4)
            if mode != 4:
                continue
            pos_acc = prim.get("attributes", {}).get("POSITION")
            if pos_acc is None:
                continue
            raw_verts = self.read_accessor(pos_acc)
            wverts = []
            for v in raw_verts:
                wx, wy, wz = transform_pt(wm, v)
                wverts.append((wx + ox, wy + oy, wz + oz))
            if "indices" in prim:
                idxs = self.read_accessor(prim["indices"])
            else:
                idxs = list(range(len(wverts)))
            for i in range(0, len(idxs) - 2, 3):
                yield wverts[idxs[i]], wverts[idxs[i + 1]], wverts[idxs[i + 2]], name, is_col


# ---------------------------------------------------------------------------
# 1. Per-GLB Geometry & Draw-Call Hygiene Audit
# ---------------------------------------------------------------------------

def audit_hygiene(asset: GlbAsset):
    draw_calls = 0
    col_draw_calls = 0
    vis_tris = 0
    col_tris = 0
    nan_inf_verts = 0
    degen_tris = 0
    missing_normal_prims = 0
    missing_uv_prims = 0
    non_unit_roots = []

    # Check root node scales
    for r_idx in asset.root_indices:
        node = asset.nodes[r_idx]
        name = node.get("name", f"Root_{r_idx}")
        if "scale" in node:
            s = node["scale"]
            if any(abs(c - 1.0) > 1e-4 for c in s):
                non_unit_roots.append((name, s))
        elif "matrix" in node:
            m = node_local_matrix(node)
            sx = math.sqrt(m[0][0]**2 + m[1][0]**2 + m[2][0]**2)
            sy = math.sqrt(m[0][1]**2 + m[1][1]**2 + m[2][1]**2)
            sz = math.sqrt(m[0][2]**2 + m[1][2]**2 + m[2][2]**2)
            if any(abs(c - 1.0) > 1e-4 for c in (sx, sy, sz)):
                non_unit_roots.append((name, [round(sx, 4), round(sy, 4), round(sz, 4)]))

    # Cache per-mesh-primitive checks so instanced meshes aren't re-decoded redundantly
    prim_stats_cache = {}
    for n_idx, name, wm, prim, is_col in asset.iter_scene_primitives(include_colonly=True):
        if is_col:
            col_draw_calls += 1
        else:
            draw_calls += 1

        attrs = prim.get("attributes", {})
        if not is_col:
            if "NORMAL" not in attrs:
                missing_normal_prims += 1
            if "TEXCOORD_0" not in attrs:
                missing_uv_prims += 1

        mesh_idx = asset.nodes[n_idx]["mesh"]
        p_key = (mesh_idx, attrs.get("POSITION"), prim.get("indices"))
        if p_key not in prim_stats_cache:
            pos_acc = attrs.get("POSITION")
            p_nan = 0
            p_tris = 0
            p_degen = 0
            if pos_acc is not None:
                verts = asset.read_accessor(pos_acc)
                for vx, vy, vz in verts:
                    if not (math.isfinite(vx) and math.isfinite(vy) and math.isfinite(vz)):
                        p_nan += 1
                mode = prim.get("mode", 4)
                if mode == 4:
                    if "indices" in prim:
                        idxs = asset.read_accessor(prim["indices"])
                    else:
                        idxs = list(range(len(verts)))
                    p_tris = len(idxs) // 3
                    for i in range(0, p_tris * 3, 3):
                        a = verts[idxs[i]]
                        b = verts[idxs[i + 1]]
                        c = verts[idxs[i + 2]]
                        abx, aby, abz = b[0] - a[0], b[1] - a[1], b[2] - a[2]
                        acx, acy, acz = c[0] - a[0], c[1] - a[1], c[2] - a[2]
                        cx = aby * acz - abz * acy
                        cy = abz * acx - abx * acz
                        cz = abx * acy - aby * acx
                        area2 = cx * cx + cy * cy + cz * cz
                        if area2 < (2.0 * DEGEN_AREA_EPS) ** 2:
                            p_degen += 1
            prim_stats_cache[p_key] = (p_nan, p_tris, p_degen)

        p_nan, p_tris, p_degen = prim_stats_cache[p_key]
        nan_inf_verts += p_nan
        if is_col:
            col_tris += p_tris
        else:
            vis_tris += p_tris
            degen_tris += p_degen

    mat_count = len(asset.materials)
    flags = []
    if draw_calls > MAX_DRAW_CALLS:
        flags.append(f"DRAW_CALLS({draw_calls}>{MAX_DRAW_CALLS})")
    if mat_count > MAX_MATERIALS:
        flags.append(f"MAT_BLOAT({mat_count}>{MAX_MATERIALS})")
    if nan_inf_verts > 0:
        flags.append(f"NAN_INF({nan_inf_verts})")
    if degen_tris > 0:
        flags.append(f"DEGEN_TRIS({degen_tris})")
    if missing_normal_prims > 0:
        flags.append(f"NO_NORMAL({missing_normal_prims})")
    if missing_uv_prims > 0:
        flags.append(f"NO_UV({missing_uv_prims})")
    if non_unit_roots:
        flags.append(f"NON_UNIT_SCALE({len(non_unit_roots)})")

    return {
        "file": asset.filename,
        "size_kb": asset.size_bytes / 1024.0,
        "size_mb": asset.size_bytes / (1024.0 * 1024.0),
        "draw_calls": draw_calls,
        "col_prims": col_draw_calls,
        "materials": mat_count,
        "vis_tris": vis_tris,
        "col_tris": col_tris,
        "nan_inf": nan_inf_verts,
        "degen_tris": degen_tris,
        "no_normal": missing_normal_prims,
        "no_uv": missing_uv_prims,
        "non_unit_roots": non_unit_roots,
        "flags": flags,
    }


# ---------------------------------------------------------------------------
# 2. Spatial Clearance & Coordinate Contract Helpers
# ---------------------------------------------------------------------------

def tri_intersects_box_2d_xz(v0, v1, v2, x0, x1, z0, z1):
    min_x = min(v0[0], v1[0], v2[0])
    max_x = max(v0[0], v1[0], v2[0])
    min_z = min(v0[2], v1[2], v2[2])
    max_z = max(v0[2], v1[2], v2[2])
    return not (max_x < x0 or min_x > x1 or max_z < z0 or min_z > z1)


def tri_intersects_box_3d(v0, v1, v2, x0, x1, y0, y1, z0, z1):
    if not tri_intersects_box_2d_xz(v0, v1, v2, x0, x1, z0, z1):
        return False
    min_y = min(v0[1], v1[1], v2[1])
    max_y = max(v0[1], v1[1], v2[1])
    return not (max_y < y0 or min_y > y1)


def sample_y_range_in_xz(asset: GlbAsset, x0, x1, z0, z1, offset=(0.0, 0.0, 0.0), only_colonly=False, include_colonly=True, y_filter=None):
    """Return (min_y, max_y, count) of vertices/triangles overlapping XZ box."""
    min_y = 1e18
    max_y = -1e18
    hits = 0
    for v0, v1, v2, _name, _is_col in asset.iter_world_triangles(offset=offset, include_colonly=include_colonly, only_colonly=only_colonly):
        if not tri_intersects_box_2d_xz(v0, v1, v2, x0, x1, z0, z1):
            continue
        ys = [v0[1], v1[1], v2[1]]
        if y_filter is not None:
            ys = [y for y in ys if y_filter[0] <= y <= y_filter[1]]
            if not ys:
                continue
        min_y = min(min_y, min(ys))
        max_y = max(max_y, max(ys))
        hits += 1
    if hits == 0:
        return None, None, 0
    return min_y, max_y, hits


def fmt_bb(mn, mx):
    if mn is None:
        return "EMPTY"
    return f"X[{mn[0]:.2f}, {mx[0]:.2f}] Y[{mn[1]:.2f}, {mx[1]:.2f}] Z[{mn[2]:.2f}, {mx[2]:.2f}]"


def run_spatial_audit(assets_by_name: dict):
    print("\n" + "=" * 108)
    print("2. CHONGQING 10-SEGMENT SPATIAL CLEARANCE & COORDINATE CONTRACT AUDIT")
    print("=" * 108)
    issues = []

    # 2A. World-baked kits endpoint & bounding box summary
    print("\n[A] World-Baked Kit Bounding Boxes (Visual + Collider):")
    for kname in ["SteppedAlleyKit.glb", "CliffBoardwalk.glb", "KuixingPlaza.glb", "BaixiangSkybridge.glb"]:
        if kname not in assets_by_name:
            issues.append(f"MISSING_KIT: {kname} not found!")
            print(f"  [FAIL] {kname}: NOT FOUND")
            continue
        a = assets_by_name[kname]
        mn_all, mx_all, _ = a.get_world_verts_and_bounds(include_colonly=True)
        mn_col, mx_col, _ = a.get_world_verts_and_bounds(only_colonly=True)
        print(f"  {kname:24s} | ALL: {fmt_bb(mn_all, mx_all)}")
        print(f"  {'':24s} | COL: {fmt_bb(mn_col, mx_col)}")

    # 2B. S3 OverpassBridge vs S1 SteppedAlleyKit vertical clearance (>= 5.33m at X=0, Z=-8)
    print("\n[B] S3 (OverpassBridge @ (+1, 6.9, -8)) vs S1 (SteppedAlleyKit @ X=0, Z=-8) Clearance (>= 5.33m):")
    s1 = assets_by_name.get("SteppedAlleyKit.glb")
    s3 = assets_by_name.get("OverpassBridge.glb")
    if s1 and s3:
        _, s1_top_y, s1_hits = sample_y_range_in_xz(s1, -1.6, 1.6, -8.5, -7.5, only_colonly=True)
        if s1_top_y is None:
            _, s1_top_y, s1_hits = sample_y_range_in_xz(s1, -1.6, 1.6, -8.5, -7.5, include_colonly=True, y_filter=(-0.5, 2.5))
        s3_mn_raw, s3_mx_raw, _ = s3.get_world_verts_and_bounds(include_colonly=True)
        # Check if OverpassBridge is local-centered (around 0,0,0) or already world-baked (around +1, 6.9, -8)
        s3_is_world_baked = (s3_mn_raw is not None and s3_mn_raw[2] < -4.0 and s3_mx_raw[1] > 5.0)
        s3_offset = (0.0, 0.0, 0.0) if s3_is_world_baked else (1.0, 6.9, -8.0)
        s3_min_y, s3_max_y, s3_hits = sample_y_range_in_xz(s3, -2.0, 2.0, -10.5, -5.5, offset=s3_offset, include_colonly=True)
        mode_str = "WORLD-BAKED (offset 0)" if s3_is_world_baked else "LOCAL + (+1, 6.9, -8)"
        print(f"  S3 raw bounds : {fmt_bb(s3_mn_raw, s3_mx_raw)} -> evaluated as {mode_str}")
        if s1_top_y is not None and s3_min_y is not None:
            clr = s3_min_y - s1_top_y
            status = "PASS" if clr >= 5.33 else "FAIL"
            print(f"  S1 top @ (0, -8) = {s1_top_y:.3f}m | S3 underside = {s3_min_y:.3f}m | clearance = {clr:.3f}m [{status} >= 5.33m]")
            if clr < 5.33:
                issues.append(f"S3_S1_CLEARANCE: {clr:.3f}m < 5.33m (S1 top={s1_top_y:.3f}, S3 bot={s3_min_y:.3f})")
        else:
            issues.append(f"S3_S1_SAMPLE_EMPTY: s1_hits={s1_hits}, s3_hits={s3_hits}")
            print(f"  [WARN] Could not sample overlap zone (s1_hits={s1_hits}, s3_hits={s3_hits})")

    # 2C. S6 BaixiangSkybridge vs S5 KuixingPlaza Leg 2 (X[33,39], Y[12.001,16.0], Z[-34,-24])
    print("\n[C] S6 (BaixiangSkybridge) vs S5 (KuixingPlaza Leg 2) Clearance (>= 4.00m) & Overlap Volume:")
    s5 = assets_by_name.get("KuixingPlaza.glb")
    s6 = assets_by_name.get("BaixiangSkybridge.glb")
    if s5 and s6:
        s5_min_y, s5_max_y, s5_hits = sample_y_range_in_xz(s5, 33.0, 39.0, -34.0, -24.0, only_colonly=True)
        s5_vis_min, s5_vis_max, _ = sample_y_range_in_xz(s5, 33.0, 39.0, -34.0, -24.0, include_colonly=False)
        s6_min_y, s6_max_y, s6_hits = sample_y_range_in_xz(s6, 33.0, 39.0, -34.0, -24.0, include_colonly=True)

        # Count triangles intersecting the forbidden clearance volume X[33,39], Y[12.001,16.0], Z[-34,-24]
        s5_overlap_tris = sum(
            1 for v0, v1, v2, _n, _c in s5.iter_world_triangles(include_colonly=True)
            if tri_intersects_box_3d(v0, v1, v2, 33.0, 39.0, 12.001, 16.0, -34.0, -24.0)
        )
        s6_overlap_tris = sum(
            1 for v0, v1, v2, _n, _c in s6.iter_world_triangles(include_colonly=True)
            if tri_intersects_box_3d(v0, v1, v2, 33.0, 39.0, 12.001, 16.0, -34.0, -24.0)
        )

        # Also check S6 skybridge main deck underside in its actual corridor X[50,58], Z[-56,-24]
        s6_deck_min, s6_deck_max, _ = sample_y_range_in_xz(s6, 50.0, 58.0, -56.0, -24.0, only_colonly=True)
        print(f"  S5 Leg 2 (X[33,39], Z[-34,-24]): col Y=[{s5_min_y}, {s5_max_y}] | vis Y=[{s5_vis_min}, {s5_vis_max}]")
        print(f"  S6 over X[33,39], Z[-34,-24]   : all Y=[{s6_min_y}, {s6_max_y}] (hits={s6_hits}) | S6 deck col Y=[{s6_deck_min}, {s6_deck_max}]")
        print(f"  Forbidden box X[33,39] Y[12.001,16.0] Z[-34,-24]: S5_overlap_tris={s5_overlap_tris}, S6_overlap_tris={s6_overlap_tris}")
        if s5_overlap_tris > 0:
            issues.append(f"S5_CLEARANCE_BOX_OVERLAP: {s5_overlap_tris} tris in X[33,39] Y[12.001,16.0] Z[-34,-24]")
        if s6_overlap_tris > 0:
            issues.append(f"S6_CLEARANCE_BOX_OVERLAP: {s6_overlap_tris} tris in X[33,39] Y[12.001,16.0] Z[-34,-24]")
        if s6_deck_min is not None and s5_max_y is not None:
            clr_s6 = (s6_min_y if s6_min_y is not None else s6_deck_min) - 12.0
            status = "PASS" if clr_s6 >= 4.00 else "WARN"
            print(f"  Vertical clearance above Y=12.0m = {clr_s6:.3f}m [{status} >= 4.00m]")
            if clr_s6 < 4.00:
                issues.append(f"S6_S5_CLEARANCE: {clr_s6:.3f}m < 4.00m")

    # 2D. S7 CornerTeaPlaza placed at (+54, 16.8, -56): flat apron Y=18.000m under ArchwayGate (+82, 18.0, -44)
    print("\n[D] S7 (S7CornerTeaPlaza @ (+54, 16.8, -56)) Flat Apron Y=18.000m under ArchwayGate (+82, 18.0, -44):")
    s7 = assets_by_name.get("S7CornerTeaPlaza.glb")
    if s7:
        s7_mn_raw, s7_mx_raw, _ = s7.get_world_verts_and_bounds(include_colonly=True)
        s7_is_world_baked = (s7_mn_raw is not None and s7_mn_raw[0] > 40.0 and s7_mx_raw[2] < -20.0)
        s7_off = (0.0, 0.0, 0.0) if s7_is_world_baked else (54.0, 16.8, -56.0)
        s7_mn_w, s7_mx_w, _ = s7.get_world_verts_and_bounds(offset=s7_off, include_colonly=True)
        _, ap_col_y, ap_col_hits = sample_y_range_in_xz(s7, 80.0, 84.0, -46.0, -42.0, offset=s7_off, only_colonly=True, y_filter=(16.5, 18.5))
        _, ap_vis_y, ap_vis_hits = sample_y_range_in_xz(s7, 80.0, 84.0, -46.0, -42.0, offset=s7_off, include_colonly=False, y_filter=(16.5, 18.5))
        mode_str = "WORLD-BAKED" if s7_is_world_baked else "LOCAL + (+54, 16.8, -56)"
        print(f"  S7 raw bounds   : {fmt_bb(s7_mn_raw, s7_mx_raw)} -> {mode_str}")
        print(f"  S7 world bounds : {fmt_bb(s7_mn_w, s7_mx_w)}")
        ap_y = ap_col_y if ap_col_y is not None else ap_vis_y
        if ap_y is not None and abs(ap_y - 18.0) <= 0.02:
            print(f"  Apron @ (+82, -44): col_top={ap_col_y} (hits={ap_col_hits}), vis_top={ap_vis_y} (hits={ap_vis_hits}) [PASS == 18.000m]")
        else:
            issues.append(f"S7_APRON_MISMATCH: col_top={ap_col_y}, vis_top={ap_vis_y} (expected 18.000m @ (+82,-44))")
            print(f"  [FAIL] Apron @ (+82, -44): col_top={ap_col_y} (hits={ap_col_hits}), vis_top={ap_vis_y} (hits={ap_vis_hits}) (expected 18.000m)")
    else:
        issues.append("MISSING_KIT: S7CornerTeaPlaza.glb")

    # 2E. S9 CeremonialBridge placed at (+120, 18.0, -36): piers reach world Y <= -14.0m
    print("\n[E] S9 (CeremonialBridge @ (+120, 18.0, -36)) Abyss Piers (world Y <= -14.0m):")
    s9 = assets_by_name.get("CeremonialBridge.glb")
    if s9:
        s9_mn_raw, s9_mx_raw, _ = s9.get_world_verts_and_bounds(include_colonly=True)
        s9_is_world_baked = (s9_mn_raw is not None and s9_mn_raw[0] > 90.0)
        s9_off = (0.0, 0.0, 0.0) if s9_is_world_baked else (120.0, 18.0, -36.0)
        s9_mn_w, s9_mx_w, _ = s9.get_world_verts_and_bounds(offset=s9_off, include_colonly=True)
        mode_str = "WORLD-BAKED" if s9_is_world_baked else "LOCAL + (+120, 18.0, -36)"
        status = "PASS" if s9_mn_w[1] <= -14.0 + 1e-3 else "FAIL"
        print(f"  S9 raw bounds   : {fmt_bb(s9_mn_raw, s9_mx_raw)} -> {mode_str}")
        print(f"  S9 world minY   : {s9_mn_w[1]:.3f}m [{status} <= -14.000m]")
        if status != "PASS":
            issues.append(f"S9_PIER_DEPTH: world minY={s9_mn_w[1]:.3f}m > -14.0m")

    # 2F. S10 ImperialTower placed at (+232, 21.2, -36): spire apex ~121.2m, podium skirt <= +7.2m
    print("\n[F] S10 (ImperialTower @ (+232, 21.2, -36)) Apex (~121.2m) & Podium Skirt (<= +7.2m):")
    s10 = assets_by_name.get("ImperialTower.glb")
    if s10:
        s10_mn_raw, s10_mx_raw, _ = s10.get_world_verts_and_bounds(include_colonly=True)
        s10_off = (232.0, 21.2, -36.0)
        s10_mn_w, s10_mx_w, _ = s10.get_world_verts_and_bounds(offset=s10_off, include_colonly=True)
        apex_ok = abs(s10_mx_w[1] - 121.2) <= 0.5
        skirt_ok = s10_mn_w[1] <= 7.2 + 1e-3
        print(f"  S10 raw bounds  : {fmt_bb(s10_mn_raw, s10_mx_raw)}")
        print(f"  S10 world Y     : min={s10_mn_w[1]:.3f}m [{'PASS' if skirt_ok else 'FAIL'} <= 7.2m] | max={s10_mx_w[1]:.3f}m [{'PASS' if apex_ok else 'FAIL'} ~121.2m]")
        if not apex_ok:
            issues.append(f"S10_APEX: world maxY={s10_mx_w[1]:.3f}m (expected ~121.2m)")
        if not skirt_ok:
            issues.append(f"S10_SKIRT: world minY={s10_mn_w[1]:.3f}m > 7.2m")

    # 2G. WingedAirship propeller nodes
    print("\n[G] WingedAirship.glb Propeller Nodes:")
    air = assets_by_name.get("WingedAirship.glb")
    if air:
        node_names = [n.get("name", "") for n in air.nodes]
        has_port = "Propeller_Port" in node_names
        has_stbd = "Propeller_Starboard" in node_names
        status = "PASS" if (has_port and has_stbd) else "FAIL"
        print(f"  Propeller_Port={has_port} | Propeller_Starboard={has_stbd} [{status}]")
        if not (has_port and has_stbd):
            prop_like = [n for n in node_names if "prop" in n.lower()]
            issues.append(f"AIRSHIP_PROPS: Port={has_port}, Starboard={has_stbd} (found={prop_like})")
    else:
        issues.append("MISSING_KIT: WingedAirship.glb")

    return issues


def main():
    glb_paths = sorted(glob.glob(os.path.join(PROLOGUE_DIR, "*.glb")))
    if not glb_paths:
        print(f"ERROR: No .glb files found in {PROLOGUE_DIR}")
        sys.exit(1)

    print("=" * 108)
    print(f"1. GLB GEOMETRY & DRAW-CALL HYGIENE AUDIT ({len(glb_paths)} files in assets/architecture/prologue/)")
    print("=" * 108)
    hdr = f"{'File':28s} {'Size(KB)':>8s} {'DC':>4s} {'Col':>3s} {'Mat':>3s} {'VisTris':>8s} {'NaN':>4s} {'Deg':>5s} {'NoN':>3s} {'NoU':>3s}  Flags"
    print(hdr)
    print("-" * 108)

    assets_by_name = {}
    hygiene_warnings = []
    total_size_kb = 0.0
    total_vis_tris = 0

    for p in glb_paths:
        asset = GlbAsset(p)
        assets_by_name[asset.filename] = asset
        r = audit_hygiene(asset)
        total_size_kb += r["size_kb"]
        total_vis_tris += r["vis_tris"]
        flag_str = ", ".join(r["flags"]) if r["flags"] else "OK"
        if r["flags"]:
            hygiene_warnings.append((r["file"], r["flags"]))
        print(
            f"{r['file']:28s} {r['size_kb']:8.1f} {r['draw_calls']:4d} {r['col_prims']:3d} "
            f"{r['materials']:3d} {r['vis_tris']:8d} {r['nan_inf']:4d} {r['degen_tris']:5d} "
            f"{r['no_normal']:3d} {r['no_uv']:3d}  {flag_str}"
        )

    print("-" * 108)
    print(f"TOTAL: {len(glb_paths)} GLBs | {total_size_kb/1024.0:.2f} MB | {total_vis_tris:,} visual tris")

    spatial_issues = run_spatial_audit(assets_by_name)

    print("\n" + "=" * 108)
    print("3. CONSOLIDATED WARNINGS & DEFECTS FOR ROUND 4")
    print("=" * 108)
    if not hygiene_warnings and not spatial_issues:
        print("  ALL CHECKS PASSED WITH ZERO WARNINGS OR DEFECTS!")
    else:
        for fname, fl in hygiene_warnings:
            print(f"  [HYGIENE] {fname:28s}: {', '.join(fl)}")
        for si in spatial_issues:
            print(f"  [SPATIAL] {si}")
    print("=" * 108)


if __name__ == "__main__":
    main()
