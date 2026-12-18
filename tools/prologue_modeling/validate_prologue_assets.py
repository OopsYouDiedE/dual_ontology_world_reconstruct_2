#!/usr/bin/env python3
"""Automated Contract Validator for Prologue 3D GLB Kits & Audio WAV Assets.

Pure Python 3 (stdlib only: argparse, json, math, os, pathlib, struct, sys, wave).
Repo: /home/spark/dual_ontology_world_reconstruct_2

Validates:
  1. 17 expected GLB kits in assets/architecture/prologue/ (7 new Chongqing kits +
     9 upgraded historical kits + 1 botanical/props kit):
       - File existence & glTF 2.0 binary magic/version/length integrity
       - Per-GLB size < 2.0 MB (2,097,152 bytes) & combined 17-kit size <= 24.0 MB
       - Node count, unique mesh count, total instanced triangle count, material count (flag > 24)
       - Presence of -colonly collider nodes (required for architectural kits)
       - World-space AABB bounds from scene-graph-transformed POSITION accessor min/max
  2. Unexpected / leftover bloat GLB files under assets/architecture/prologue/ (e.g. cloud_review/*.glb)
  3. 7 expected WAV files in assets/audio/prologue/:
       - 3 stereo 44100 Hz 16-bit BGM loops = exact 1,628,308 samples
       - 4 mono 44100 Hz 16-bit airship SFX = exact 167,580 / 264,600 / 441,000 / 352,800 samples

CLI Flags:
  --strict   Exit with code 1 if any kit/WAV is missing or violates contract budgets.
  --json     Output machine-readable JSON report to stdout.
  --repo     Optional path to repo root (default: auto-detected from script location).
"""

from __future__ import annotations

import argparse
import json
import os
import struct
import sys
import wave
from pathlib import Path
from typing import Any

MAX_SINGLE_GLB_BYTES = 2 * 1024 * 1024        # 2,097,152 bytes (2.0 MB)
MAX_TOTAL_GLB_BYTES = int(24.0 * 1024 * 1024) # 25,165,824 bytes (24.0 MB)
MAX_MATERIALS_WARN = 24
MAX_SCENE_DRAW_CALLS = 260
MULTIMESH_PROP_BATCH_DRAW_CALLS = 12

# 13 primary Chongqing V2.1 architectural kits (1 instance each)
PRIMARY_SCENE_KITS: list[str] = [
    "BackAlleyBaokan.glb",
    "SteppedAlleyKit.glb",
    "S2SwitchbackStairs.glb",
    "OverpassBridge.glb",
    "CliffBoardwalk.glb",
    "KuixingPlaza.glb",
    "BaixiangSkybridge.glb",
    "S7CornerTeaPlaza.glb",
    "ArchwayGate.glb",
    "ImperialAvenueKit.glb",
    "PressPavilion.glb",
    "CeremonialBridge.glb",
    "ImperialTower.glb",
]

# Instanced hillside context & hero airship draw-call multipliers
SCENE_INSTANCE_MULTIPLIERS: list[tuple[str, int, str]] = [
    ("TimberInn.glb", 3, "3x TimberInn context"),
    ("RedBrickTeal.glb", 3, "3x RedBrickTeal context"),
    ("WingedAirship.glb", 1, "1x WingedAirship hero"),
]

# (filename, category, require_colonly)
GLB_MANIFEST: list[tuple[str, str, bool]] = [
    # New 7 Chongqing kits
    ("BackAlleyBaokan.glb", "new_chongqing", True),
    ("S2SwitchbackStairs.glb", "new_chongqing", True),
    ("OverpassBridge.glb", "new_chongqing", True),
    ("CliffBoardwalk.glb", "new_chongqing", True),
    ("KuixingPlaza.glb", "new_chongqing", True),
    ("BaixiangSkybridge.glb", "new_chongqing", True),
    ("S7CornerTeaPlaza.glb", "new_chongqing", True),
    # Upgraded 9 historical kits + 1 botanical/props kit
    ("SteppedAlleyKit.glb", "upgraded_historical", True),
    ("TimberInn.glb", "upgraded_historical", True),
    ("RedBrickTeal.glb", "upgraded_historical", True),
    ("ArchwayGate.glb", "upgraded_historical", True),
    ("ImperialAvenueKit.glb", "upgraded_historical", True),
    ("PressPavilion.glb", "upgraded_historical", True),
    ("CeremonialBridge.glb", "upgraded_historical", True),
    ("ImperialTower.glb", "upgraded_historical", True),
    ("WingedAirship.glb", "upgraded_historical", False),
    ("UrbanBotanicalPropsKit.glb", "botanical_props", False),
]

# (filename, channels, sample_rate, sampwidth_bytes, exact_frames)
WAV_MANIFEST: list[tuple[str, int, int, int, int]] = [
    ("prologue_bgm_alley_loop.wav", 2, 44100, 2, 1628308),
    ("prologue_bgm_skybridge_loop.wav", 2, 44100, 2, 1628308),
    ("prologue_bgm_bridge_tower_loop.wav", 2, 44100, 2, 1628308),
    ("airship_whistle_trigger.wav", 1, 44100, 2, 167580),
    ("airship_boiler_chug_loop.wav", 1, 44100, 2, 264600),
    ("airship_propeller_thump_loop.wav", 1, 44100, 2, 441000),
    ("airship_rigging_wind_loop.wav", 1, 44100, 2, 352800),
]


# ---------------------------------------------------------------------------
# 4x4 Matrix Math (pure stdlib, row-major internal representation)
# ---------------------------------------------------------------------------


def mat4_identity() -> list[list[float]]:
    return [
        [1.0, 0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0, 0.0],
        [0.0, 0.0, 1.0, 0.0],
        [0.0, 0.0, 0.0, 1.0],
    ]


def mat4_mul(a: list[list[float]], b: list[list[float]]) -> list[list[float]]:
    out = [[0.0] * 4 for _ in range(4)]
    for i in range(4):
        for j in range(4):
            out[i][j] = (
                a[i][0] * b[0][j]
                + a[i][1] * b[1][j]
                + a[i][2] * b[2][j]
                + a[i][3] * b[3][j]
            )
    return out


def mat4_from_node(node: dict[str, Any]) -> list[list[float]]:
    if "matrix" in node:
        m = node["matrix"]
        # glTF stores column-major 16 floats
        return [
            [m[0], m[4], m[8], m[12]],
            [m[1], m[5], m[9], m[13]],
            [m[2], m[6], m[10], m[14]],
            [m[3], m[7], m[11], m[15]],
        ]
    tx, ty, tz = node.get("translation", [0.0, 0.0, 0.0])
    qx, qy, qz, qw = node.get("rotation", [0.0, 0.0, 0.0, 1.0])
    sx, sy, sz = node.get("scale", [1.0, 1.0, 1.0])

    # Quaternion to 3x3 rotation matrix
    xx, yy, zz = qx * qx, qy * qy, qz * qz
    xy, xz, yz = qx * qy, qx * qz, qy * qz
    wx, wy, wz = qw * qx, qw * qy, qw * qz

    r00 = (1.0 - 2.0 * (yy + zz)) * sx
    r01 = (2.0 * (xy - wz)) * sy
    r02 = (2.0 * (xz + wy)) * sz

    r10 = (2.0 * (xy + wz)) * sx
    r11 = (1.0 - 2.0 * (xx + zz)) * sy
    r12 = (2.0 * (yz - wx)) * sz

    r20 = (2.0 * (xz - wy)) * sx
    r21 = (2.0 * (yz + wx)) * sy
    r22 = (1.0 - 2.0 * (xx + yy)) * sz

    return [
        [r00, r01, r02, tx],
        [r10, r11, r12, ty],
        [r20, r21, r22, tz],
        [0.0, 0.0, 0.0, 1.0],
    ]


def mat4_transform_pt(m: list[list[float]], p: tuple[float, float, float]) -> tuple[float, float, float]:
    x, y, z = p
    return (
        m[0][0] * x + m[0][1] * y + m[0][2] * z + m[0][3],
        m[1][0] * x + m[1][1] * y + m[1][2] * z + m[1][3],
        m[2][0] * x + m[2][1] * y + m[2][2] * z + m[2][3],
    )


# ---------------------------------------------------------------------------
# GLB Parser & Validator
# ---------------------------------------------------------------------------


def inspect_glb(filepath: Path, category: str, require_colonly: bool) -> dict[str, Any]:
    result: dict[str, Any] = {
        "file": filepath.name,
        "category": category,
        "require_colonly": require_colonly,
        "exists": filepath.is_file(),
        "valid_glb": False,
        "size_bytes": 0,
        "size_mb": 0.0,
        "nodes": 0,
        "unique_meshes": 0,
        "unique_triangles": 0,
        "instanced_triangles": 0,
        "draw_calls": 0,
        "materials": 0,
        "colonly_nodes": [],
        "aabb_min": None,
        "aabb_max": None,
        "status": "FAIL",
        "errors": [],
        "warnings": [],
    }

    if not result["exists"]:
        result["errors"].append("File missing")
        result["status"] = "MISSING"
        return result

    raw = filepath.read_bytes()
    size = len(raw)
    result["size_bytes"] = size
    result["size_mb"] = round(size / (1024.0 * 1024.0), 3)

    if size < 20:
        result["errors"].append("File too small to be a valid GLB")
        return result

    magic, version, declared_len = struct.unpack_from("<4sII", raw, 0)
    if magic != b"glTF" or version != 2:
        result["errors"].append(f"Invalid glTF header: magic={magic!r}, version={version}")
        return result
    if declared_len != size:
        result["errors"].append(f"GLB length mismatch: header={declared_len}, actual={size}")
        return result

    chunk_len, chunk_type = struct.unpack_from("<I4s", raw, 12)
    if chunk_type != b"JSON" or 20 + chunk_len > size:
        result["errors"].append(f"Invalid JSON chunk: type={chunk_type!r}, len={chunk_len}")
        return result

    try:
        gltf = json.loads(raw[20 : 20 + chunk_len].decode("utf-8"))
    except Exception as exc:
        result["errors"].append(f"Failed to parse JSON chunk: {exc}")
        return result

    result["valid_glb"] = True

    nodes = gltf.get("nodes", [])
    meshes = gltf.get("meshes", [])
    materials = gltf.get("materials", [])
    accessors = gltf.get("accessors", [])

    result["nodes"] = len(nodes)
    result["unique_meshes"] = len(meshes)
    result["materials"] = len(materials)

    # Precompute per-mesh triangle counts, primitive counts (draw calls), and local POSITION AABBs
    mesh_tris: list[int] = []
    mesh_prims: list[int] = []
    mesh_aabbs: list[tuple[list[float], list[float]] | None] = []
    for mesh in meshes:
        tris = 0
        m_min = [float("inf")] * 3
        m_max = [float("-inf")] * 3
        has_pos = False
        for prim in mesh.get("primitives", []):
            mode = prim.get("mode", 4)
            if mode == 4:  # TRIANGLES
                if "indices" in prim:
                    cnt = accessors[prim["indices"]].get("count", 0)
                    tris += cnt // 3
                elif "POSITION" in prim.get("attributes", {}):
                    cnt = accessors[prim["attributes"]["POSITION"]].get("count", 0)
                    tris += cnt // 3
            pos_idx = prim.get("attributes", {}).get("POSITION")
            if pos_idx is not None:
                acc = accessors[pos_idx]
                amin, amax = acc.get("min"), acc.get("max")
                if amin and amax and len(amin) == 3 and len(amax) == 3:
                    has_pos = True
                    for i in range(3):
                        m_min[i] = min(m_min[i], float(amin[i]))
                        m_max[i] = max(m_max[i], float(amax[i]))
        mesh_tris.append(tris)
        mesh_prims.append(len(mesh.get("primitives", [])))
        mesh_aabbs.append((m_min, m_max) if has_pos else None)

    result["unique_triangles"] = sum(mesh_tris)

    # Traverse scene graph for world AABBs, instanced triangle counts, and -colonly nodes
    scenes = gltf.get("scenes", [])
    scene_idx = gltf.get("scene", 0)
    if scenes and 0 <= scene_idx < len(scenes):
        root_indices = scenes[scene_idx].get("nodes", [])
    else:
        child_set = {c for n in nodes for c in n.get("children", [])}
        root_indices = [i for i in range(len(nodes)) if i not in child_set]

    w_min = [float("inf")] * 3
    w_max = [float("-inf")] * 3
    has_world_aabb = False
    inst_tris = 0
    visual_draw_calls = 0
    colonly_nodes: list[str] = []

    def walk(node_idx: int, parent_m: list[list[float]], inherited_colonly: bool) -> None:
        nonlocal has_world_aabb, inst_tris, visual_draw_calls
        node = nodes[node_idx]
        world_m = mat4_mul(parent_m, mat4_from_node(node))
        name = node.get("name", "")
        is_colonly = inherited_colonly or name.lower().endswith("-colonly")
        if name.lower().endswith("-colonly"):
            colonly_nodes.append(name)
        if "mesh" in node:
            mi = node["mesh"]
            inst_tris += mesh_tris[mi]
            if not is_colonly:
                visual_draw_calls += mesh_prims[mi]
            aabb = mesh_aabbs[mi]
            if aabb is not None:
                has_world_aabb = True
                lo, hi = aabb
                for cx in (lo[0], hi[0]):
                    for cy in (lo[1], hi[1]):
                        for cz in (lo[2], hi[2]):
                            px, py, pz = mat4_transform_pt(world_m, (cx, cy, cz))
                            w_min[0], w_max[0] = min(w_min[0], px), max(w_max[0], px)
                            w_min[1], w_max[1] = min(w_min[1], py), max(w_max[1], py)
                            w_min[2], w_max[2] = min(w_min[2], pz), max(w_max[2], pz)
        for child_idx in node.get("children", []):
            walk(child_idx, world_m, is_colonly)

    for r_idx in root_indices:
        walk(r_idx, mat4_identity(), False)

    result["instanced_triangles"] = inst_tris
    result["draw_calls"] = visual_draw_calls
    result["colonly_nodes"] = colonly_nodes
    if has_world_aabb:
        result["aabb_min"] = [round(v, 3) for v in w_min]
        result["aabb_max"] = [round(v, 3) for v in w_max]

    # Budget & contract checks
    if size >= MAX_SINGLE_GLB_BYTES:
        result["errors"].append(f"Size {result['size_mb']:.3f} MB >= 2.000 MB budget")
    if len(materials) > MAX_MATERIALS_WARN:
        result["warnings"].append(f"Material count {len(materials)} > {MAX_MATERIALS_WARN}")
    if require_colonly and len(colonly_nodes) == 0:
        result["warnings"].append("Missing -colonly collider node")

    if result["errors"]:
        result["status"] = "FAIL"
    elif result["warnings"]:
        result["status"] = "WARN"
    else:
        result["status"] = "PASS"
    return result


# ---------------------------------------------------------------------------
# WAV Validator
# ---------------------------------------------------------------------------


def inspect_wav(
    filepath: Path,
    exp_ch: int,
    exp_rate: int,
    exp_width: int,
    exp_frames: int,
) -> dict[str, Any]:
    res: dict[str, Any] = {
        "file": filepath.name,
        "exists": filepath.is_file(),
        "size_bytes": 0,
        "channels": 0,
        "sample_rate": 0,
        "sample_width_bits": 0,
        "frames": 0,
        "expected_frames": exp_frames,
        "duration_sec": 0.0,
        "status": "FAIL",
        "errors": [],
    }
    if not res["exists"]:
        res["errors"].append("File missing")
        res["status"] = "MISSING"
        return res

    res["size_bytes"] = filepath.stat().st_size
    try:
        with wave.open(str(filepath), "rb") as wf:
            ch = wf.getnchannels()
            sw = wf.getsampwidth()
            sr = wf.getframerate()
            nf = wf.getnframes()
    except Exception as exc:
        res["errors"].append(f"WAV read error: {exc}")
        return res

    res["channels"] = ch
    res["sample_rate"] = sr
    res["sample_width_bits"] = sw * 8
    res["frames"] = nf
    res["duration_sec"] = round(nf / sr, 4) if sr > 0 else 0.0

    if ch != exp_ch:
        res["errors"].append(f"Channels {ch} != expected {exp_ch}")
    if sr != exp_rate:
        res["errors"].append(f"Sample rate {sr} != expected {exp_rate}")
    if sw != exp_width:
        res["errors"].append(f"Bit depth {sw * 8}-bit != expected {exp_width * 8}-bit")
    if nf != exp_frames:
        res["errors"].append(f"Frames {nf:,} != expected {exp_frames:,}")

    res["status"] = "PASS" if not res["errors"] else "FAIL"
    return res


# ---------------------------------------------------------------------------
# Bloat / Unexpected File Scan
# ---------------------------------------------------------------------------


def find_unexpected_glbs(arch_dir: Path, expected_names: set[str]) -> list[dict[str, Any]]:
    unexpected: list[dict[str, Any]] = []
    if not arch_dir.is_dir():
        return unexpected
    for p in sorted(arch_dir.rglob("*.glb")):
        rel = p.relative_to(arch_dir).as_posix()
        if rel not in expected_names:
            sz = p.stat().st_size
            unexpected.append({
                "rel_path": rel,
                "size_bytes": sz,
                "size_mb": round(sz / (1024.0 * 1024.0), 3),
            })
    return unexpected


# ---------------------------------------------------------------------------
# Main Runner & Reporting
# ---------------------------------------------------------------------------


def run_validation(repo_root: Path) -> dict[str, Any]:
    arch_dir = repo_root / "assets" / "architecture" / "prologue"
    audio_dir = repo_root / "assets" / "audio" / "prologue"

    glb_results = [
        inspect_glb(arch_dir / fname, cat, req_col)
        for (fname, cat, req_col) in GLB_MANIFEST
    ]
    wav_results = [
        inspect_wav(audio_dir / fname, ch, sr, sw, nf)
        for (fname, ch, sr, sw, nf) in WAV_MANIFEST
    ]

    expected_set = {fname for fname, _, _ in GLB_MANIFEST}
    unexpected_glbs = find_unexpected_glbs(arch_dir, expected_set)

    total_glb_bytes = sum(r["size_bytes"] for r in glb_results)
    total_glb_mb = round(total_glb_bytes / (1024.0 * 1024.0), 3)
    unexpected_bytes = sum(u["size_bytes"] for u in unexpected_glbs)

    strict_violations: list[str] = []
    for r in glb_results:
        if r["status"] in ("MISSING", "FAIL"):
            strict_violations.append(f"GLB {r['file']}: {', '.join(r['errors'])}")
        elif r["require_colonly"] and len(r["colonly_nodes"]) == 0:
            strict_violations.append(f"GLB {r['file']}: Missing -colonly collider")
        if r["materials"] > MAX_MATERIALS_WARN:
            strict_violations.append(f"GLB {r['file']}: Materials {r['materials']} > {MAX_MATERIALS_WARN}")
    if total_glb_bytes > MAX_TOTAL_GLB_BYTES:
        strict_violations.append(f"Combined 17-kit GLB size {total_glb_mb:.3f} MB > 24.000 MB")
    for w in wav_results:
        if w["status"] != "PASS":
            strict_violations.append(f"WAV {w['file']}: {', '.join(w['errors'])}")

    # Scene Draw-Call Budget Rollup (excluding -colonly colliders)
    glb_by_name = {r["file"]: r for r in glb_results}
    primary_breakdown: list[dict[str, Any]] = []
    primary_dc_total = 0
    for fname in PRIMARY_SCENE_KITS:
        dc = glb_by_name[fname]["draw_calls"] if fname in glb_by_name else 0
        primary_dc_total += dc
        primary_breakdown.append({"file": fname, "instances": 1, "unit_dc": dc, "total_dc": dc})

    instanced_breakdown: list[dict[str, Any]] = []
    instanced_dc_total = 0
    for fname, count, label in SCENE_INSTANCE_MULTIPLIERS:
        unit_dc = glb_by_name[fname]["draw_calls"] if fname in glb_by_name else 0
        tot_dc = unit_dc * count
        instanced_dc_total += tot_dc
        instanced_breakdown.append({
            "file": fname,
            "label": label,
            "instances": count,
            "unit_dc": unit_dc,
            "total_dc": tot_dc,
        })

    scene_total_dc = primary_dc_total + instanced_dc_total + MULTIMESH_PROP_BATCH_DRAW_CALLS
    within_dc_budget = scene_total_dc <= MAX_SCENE_DRAW_CALLS
    if not within_dc_budget:
        strict_violations.append(
            f"Scene draw-call rollup {scene_total_dc} > {MAX_SCENE_DRAW_CALLS} budget"
        )

    draw_call_rollup = {
        "primary_kits_count": len(PRIMARY_SCENE_KITS),
        "primary_kits_dc": primary_dc_total,
        "primary_breakdown": primary_breakdown,
        "instanced_breakdown": instanced_breakdown,
        "instanced_dc": instanced_dc_total,
        "multimesh_prop_batches_dc": MULTIMESH_PROP_BATCH_DRAW_CALLS,
        "total_scene_draw_calls": scene_total_dc,
        "budget_max_draw_calls": MAX_SCENE_DRAW_CALLS,
        "within_budget": within_dc_budget,
    }

    return {
        "repo_root": str(repo_root),
        "glb_summary": {
            "expected_count": len(GLB_MANIFEST),
            "present_count": sum(1 for r in glb_results if r["exists"]),
            "pass_count": sum(1 for r in glb_results if r["status"] == "PASS"),
            "warn_count": sum(1 for r in glb_results if r["status"] == "WARN"),
            "fail_count": sum(1 for r in glb_results if r["status"] in ("FAIL", "MISSING")),
            "total_size_bytes": total_glb_bytes,
            "total_size_mb": total_glb_mb,
            "budget_max_mb": 24.0,
            "within_total_budget": total_glb_bytes <= MAX_TOTAL_GLB_BYTES,
        },
        "glbs": glb_results,
        "unexpected_glbs": unexpected_glbs,
        "unexpected_total_mb": round(unexpected_bytes / (1024.0 * 1024.0), 3),
        "wav_summary": {
            "expected_count": len(WAV_MANIFEST),
            "pass_count": sum(1 for w in wav_results if w["status"] == "PASS"),
            "fail_count": sum(1 for w in wav_results if w["status"] != "PASS"),
        },
        "wavs": wav_results,
        "draw_call_rollup": draw_call_rollup,
        "strict_pass": len(strict_violations) == 0,
        "strict_violations": strict_violations,
    }


def print_human_report(report: dict[str, Any]) -> None:
    print("=== Prologue 3D GLB Asset Contract Validation (17-Kit Manifest) ===")
    header = (
        f"{'Kit File':<28} {'Status':<7} {'Size(MB)':>8} {'Nodes':>5} {'Mesh':>4} "
        f"{'DC':>4} {'InstTris':>9} {'Mats':>4} {'Col':>3}  {'World AABB (X / Y / Z)'}"
    )
    print(header)
    print("-" * len(header))
    for r in report["glbs"]:
        if r["aabb_min"] and r["aabb_max"]:
            lo, hi = r["aabb_min"], r["aabb_max"]
            aabb_s = f"X[{lo[0]:.1f},{hi[0]:.1f}] Y[{lo[1]:.1f},{hi[1]:.1f}] Z[{lo[2]:.1f},{hi[2]:.1f}]"
        else:
            aabb_s = "N/A"
        col_s = str(len(r["colonly_nodes"])) if r["colonly_nodes"] else ("0!" if r["require_colonly"] else "-")
        print(
            f"{r['file']:<28} {r['status']:<7} {r['size_mb']:>8.3f} {r['nodes']:>5} "
            f"{r['unique_meshes']:>4} {r['draw_calls']:>4} {r['instanced_triangles']:>9,} {r['materials']:>4} {col_s:>3}  {aabb_s}"
        )
        for msg in r["errors"]:
            print(f"    [ERROR] {msg}")
        for msg in r["warnings"]:
            print(f"    [WARN ] {msg}")

    gs = report["glb_summary"]
    print("-" * len(header))
    print(
        f"GLB Totals: {gs['present_count']}/{gs['expected_count']} present | "
        f"PASS={gs['pass_count']} WARN={gs['warn_count']} FAIL={gs['fail_count']} | "
        f"Combined Size: {gs['total_size_mb']:.3f} MB / {gs['budget_max_mb']:.1f} MB "
        f"({'OK' if gs['within_total_budget'] else 'OVER BUDGET'})"
    )

    if report["unexpected_glbs"]:
        print(f"\n=== Unexpected / Leftover Bloat GLBs ({len(report['unexpected_glbs'])} files, {report['unexpected_total_mb']:.3f} MB) ===")
        for u in report["unexpected_glbs"]:
            print(f"  [BLOAT] {u['rel_path']:<42} {u['size_mb']:>7.3f} MB ({u['size_bytes']:,} bytes)")

    print("\n=== Prologue Audio WAV Contract Validation (7-File Manifest) ===")
    wh = f"{'WAV File':<36} {'Status':<7} {'Ch':>2} {'Rate':>6} {'Bits':>4} {'Frames':>10} {'Expected':>10} {'Dur(s)':>7}"
    print(wh)
    print("-" * len(wh))
    for w in report["wavs"]:
        print(
            f"{w['file']:<36} {w['status']:<7} {w['channels']:>2} {w['sample_rate']:>6} "
            f"{w['sample_width_bits']:>4} {w['frames']:>10,} {w['expected_frames']:>10,} {w['duration_sec']:>7.2f}"
        )
        for msg in w["errors"]:
            print(f"    [ERROR] {msg}")

    ws = report["wav_summary"]
    print("-" * len(wh))
    print(f"WAV Totals: {ws['pass_count']}/{ws['expected_count']} PASS | FAIL={ws['fail_count']}")
    dc = report["draw_call_rollup"]
    print(f"\n=== Scene Draw-Call Budget Rollup (Chongqing V2.1, excl. -colonly) ===")
    print(f"  Primary Kits ({dc['primary_kits_count']} kits x 1)        : {dc['primary_kits_dc']:>4} DC")
    for item in dc["primary_breakdown"]:
        print(f"    - {item['file']:<28} : {item['total_dc']:>4} DC")
    for item in dc["instanced_breakdown"]:
        print(
            f"  {item['label']:<32} : {item['total_dc']:>4} DC "
            f"({item['instances']} x {item['unit_dc']} DC)"
        )
    print(f"  MultiMesh Prop Batches (12x)     : {dc['multimesh_prop_batches_dc']:>4} DC")
    print("-" * 58)
    dc_state = "PASS" if dc["within_budget"] else "OVER BUDGET"
    print(
        f"  Scene Draw-Call Total            : {dc['total_scene_draw_calls']:>4} / "
        f"{dc['budget_max_draw_calls']} DC ({dc_state})"
    )

    n_viol = len(report["strict_violations"])
    status_str = "PASS" if report["strict_pass"] else f"FAIL ({n_viol} violations)"
    print(f"\nStrict Contract Status: {status_str}")
    for v in report["strict_violations"]:
        print(f"  [VIOLATION] {v}")


def main() -> int:
    parser = argparse.ArgumentParser(description="Validate Prologue GLB & WAV asset contracts.")
    parser.add_argument("--strict", action="store_true", help="Exit non-zero if any contract check fails.")
    parser.add_argument("--json", action="store_true", help="Output machine-readable JSON report.")
    parser.add_argument("--repo", type=Path, default=None, help="Path to repo root.")
    args = parser.parse_args()

    repo_root = args.repo.resolve() if args.repo else Path(__file__).resolve().parents[2]
    report = run_validation(repo_root)

    if args.json:
        print(json.dumps(report, indent=2))
    else:
        print_human_report(report)

    if args.strict and not report["strict_pass"]:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
