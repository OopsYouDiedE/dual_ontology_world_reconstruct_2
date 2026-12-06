#!/usr/bin/env python3
"""4-Layer Level Complexity & Multi-Day Stranded Retention Benchmark.

Integrates our 10-way research findings + relative calibration against:
  0. Synthetic Bad-Case Baseline ("Flat Hollow Shopping Mall" anti-cheat canary)
  1. Citadel V1 (Single-Zone 36x36m)
  2. Citadel V2 (5-Zone Decoupled / Multi-Day Stranded Edition)

Scoring Formula (Anti-Gaming Bottleneck Geometric Mean):
    S = I_pass * (prod_i s_i^w_i) * (min_i s_i)^lambda,   lambda = 0.35

Layers:
  L1: Graph Topology & Soulslike Loops (MCB long-loop ratio, SCR, sparsity, betweenness)
  L2: Real 3D Physics, Multi-Scale Geometry & Sightlines (hollow-shell rho, fractal D_b,
      instance entropy H_inst, vertical stacking S_v, angle entropy H_theta, inside-outside
      weaving R_io, 3D isovist/foreshadowing, Tarjan SCC soft-lock check)
  L3: Orthogonal Rule Axioms & Anti-Padding (8-12 symmetric axioms, diagnostic loop,
      rule-conflict loophole, BRR <= 0.20, IDM >= 1.5/min, zero RNG validation block)
  L4: Meaningful Multi-Day Stranded Retention (effective stay days >= 3, total optimal
      meaningful stay >= 45 min, asymmetric day/night evolution, 100% permanent shortcuts
      & clue archive retention, zero soft-locks across day x phase states)
"""

from __future__ import annotations

import argparse
import heapq
import json
import math
import os
import shutil
import subprocess
import sys
from collections import defaultdict, deque
from pathlib import Path
from typing import Any

REPO_ROOT = Path(__file__).resolve().parents[2]
EXPORT_SCRIPT = "res://tools/inspect/export_citadel_v2_metrics.gd"
DEFAULT_EXPORT_JSON = REPO_ROOT / ".runtime" / "complexity_benchmark" / "godot_export.json"
PREFERRED_GODOT_BIN = "/home/spark/.local/godot-4.7.2-mono/Godot_v4.7.2-stable_mono_linux.x86_64"


def clamp01(v: float) -> float:
    return max(0.01, min(1.0, v))


def band_score(v: float, lo: float, hi: float, hard_lo: float, hard_hi: float) -> float:
    if lo <= v <= hi:
        return 1.0
    if v < lo:
        if v <= hard_lo:
            return 0.05
        return clamp01(0.05 + 0.95 * (v - hard_lo) / max(1e-6, lo - hard_lo))
    if v >= hard_hi:
        return 0.05
    return clamp01(0.05 + 0.95 * (hard_hi - v) / max(1e-6, hard_hi - hi))


def min_threshold_score(v: float, target: float, floor: float = 0.0) -> float:
    if v >= target:
        return 1.0
    if v <= floor:
        return 0.05
    return clamp01(0.05 + 0.95 * (v - floor) / max(1e-6, target - floor))


def build_synthetic_bad_case() -> dict[str, Any]:
    """Synthetic anti-cheat canary: a flat 5x5 orthogonal shopping mall inside a hollow shell."""
    nodes = []
    edges = []
    for gx in range(5):
        for gz in range(5):
            nid = f"mall_{gx}_{gz}"
            nodes.append({
                "id": nid,
                "zone": "zone_mall",
                "pos": [gx * 10.0, 0.0, gz * 10.0],
                "is_outdoor": False,
                "role": "flat_corridor",
                "rules": [],
            })
            if gx > 0:
                edges.append({"from": f"mall_{gx-1}_{gz}", "to": nid, "kind": "solid", "bidirectional": True, "path_len_m": 10.0, "is_shortcut": False})
            if gz > 0:
                edges.append({"from": f"mall_{gx}_{gz-1}", "to": nid, "kind": "solid", "bidirectional": True, "path_len_m": 10.0, "is_shortcut": False})
    return {
        "name": "Synthetic Anti-Cheat Canary (Flat Hollow Mall)",
        "zones": ["zone_mall"],
        "nodes": nodes,
        "edges": edges,
        "geometry": {
            "collider_count": 40,
            "mesh_count": 120,
            "walkable_area_m2": 2200.0,
            "surface_area_m2": 5200.0,
            "envelope_volume_m3": 36000.0,  # rho = 6600/36000 = 0.183 (< 0.35 hollow!)
            "solidity_rho": 0.183,
            "surf_vol_psi": 4.77,
            "stacking_ratio_sv": 0.0,
            "voxel_counts": {"4m": 320, "1m": 1800, "025m": 4900},
            "mesh_hashes": {"BoxMesh:2.0:4.0:2.0": 115, "BoxMesh:50.0:0.4:50.0": 5},
            "walkable_heights": [0.0] * 25,
        },
        "isovist": {"sample_count": 10, "mean_entropy": 0.85, "foreshadow_rate": 0.05, "max_contrast": 0.15},
        "progression": {"reachable": True, "optimal_time_s": 95.0, "walk_time_s": 115.0, "optimal_dist_m": 190.0, "seals_count": 0},
        "stranded_world": None,
    }


def compute_undirected_mcb_lengths(node_ids: list[str], edges: list[dict[str, Any]]) -> list[int]:
    """Compute approximate Minimum Cycle Basis lengths via BFS shortest cycle per non-tree edge."""
    adj: dict[str, set[str]] = defaultdict(set)
    unique_edges: list[tuple[str, str]] = []
    seen_e: set[tuple[str, str]] = set()
    for e in edges:
        u, v = e["from"], e["to"]
        if u == v:
            continue
        key = (u, v) if u < v else (v, u)
        if key not in seen_e:
            seen_e.add(key)
            unique_edges.append(key)
            adj[u].add(v)
            adj[v].add(u)

    # Spanning forest
    parent: dict[str, str] = {}
    tree_edges: set[tuple[str, str]] = set()
    for s in node_ids:
        if s in parent:
            continue
        parent[s] = s
        q = deque([s])
        while q:
            u = q.popleft()
            for v in adj[u]:
                if v not in parent:
                    parent[v] = u
                    key = (u, v) if u < v else (v, u)
                    tree_edges.add(key)
                    q.append(v)

    non_tree = [ek for ek in unique_edges if ek not in tree_edges]
    cycle_lens: list[int] = []
    for u, v in non_tree:
        # Shortest path between u and v without edge (u, v)
        dist = {u: 0}
        q = deque([u])
        found = -1
        while q:
            cur = q.popleft()
            if cur == v:
                found = dist[cur]
                break
            for nxt in adj[cur]:
                if (cur == u and nxt == v) or (cur == v and nxt == u):
                    continue
                if nxt not in dist:
                    dist[nxt] = dist[cur] + 1
                    q.append(nxt)
        if found > 0:
            cycle_lens.append(found + 1)
    return cycle_lens


def compute_betweenness(node_ids: list[str], edges: list[dict[str, Any]]) -> float:
    """Brandes betweenness centrality (normalized) on undirected graph; returns max centrality."""
    adj: dict[str, set[str]] = defaultdict(set)
    for e in edges:
        u, v = e["from"], e["to"]
        if u != v:
            adj[u].add(v)
            adj[v].add(u)
    cb = {n: 0.0 for n in node_ids}
    for s in node_ids:
        stack: list[str] = []
        pred: dict[str, list[str]] = {n: [] for n in node_ids}
        sigma = {n: 0.0 for n in node_ids}
        sigma[s] = 1.0
        dist = {n: -1 for n in node_ids}
        dist[s] = 0
        q = deque([s])
        while q:
            v = q.popleft()
            stack.append(v)
            for w in adj[v]:
                if dist[w] < 0:
                    q.append(w)
                    dist[w] = dist[v] + 1
                if dist[w] == dist[v] + 1:
                    sigma[w] += sigma[v]
                    pred[w].append(v)
        delta = {n: 0.0 for n in node_ids}
        while stack:
            w = stack.pop()
            for v in pred[w]:
                if sigma[w] > 0:
                    delta[v] += (sigma[v] / sigma[w]) * (1.0 + delta[w])
            if w != s:
                cb[w] += delta[w]
    n = len(node_ids)
    norm = float(max(1, (n - 1) * (n - 2)))
    return max((v / norm for v in cb.values()), default=0.0)


def compute_clustering(node_ids: list[str], edges: list[dict[str, Any]]) -> float:
    adj: dict[str, set[str]] = defaultdict(set)
    for e in edges:
        u, v = e["from"], e["to"]
        if u != v:
            adj[u].add(v)
            adj[v].add(u)
    coeffs = []
    for n in node_ids:
        nbrs = list(adj[n])
        k = len(nbrs)
        if k < 2:
            coeffs.append(0.0)
            continue
        links = 0
        for i in range(k):
            for j in range(i + 1, k):
                if nbrs[j] in adj[nbrs[i]]:
                    links += 1
        coeffs.append(2.0 * links / (k * (k - 1)))
    return sum(coeffs) / max(1, len(coeffs))


def compute_shortcut_compression(node_ids: list[str], edges: list[dict[str, Any]]) -> float:
    """Mean d_{G\\e}(u,v) / w(e) across shortcut edges."""
    adj: dict[str, list[tuple[str, float, int]]] = defaultdict(list)
    sc_indices: list[int] = []
    for idx, e in enumerate(edges):
        u, v = e["from"], e["to"]
        w = max(1.0, float(e.get("path_len_m", 10.0)))
        adj[u].append((v, w, idx))
        if e.get("bidirectional", True):
            adj[v].append((u, w, idx))
        if e.get("is_shortcut", False):
            sc_indices.append(idx)
    if not sc_indices:
        return 1.0

    ratios = []
    for sc_i in sc_indices:
        e = edges[sc_i]
        u, v = e["from"], e["to"]
        w = max(1.0, float(e.get("path_len_m", 10.0)))
        # Dijkstra without sc_i (and without other shortcuts)
        dist = {u: 0.0}
        pq = [(0.0, u)]
        best = None
        while pq:
            d, cur = heapq.heappop(pq)
            if cur == v:
                best = d
                break
            if d > dist.get(cur, 1e18):
                continue
            for nxt, ew, ei in adj[cur]:
                if ei == sc_i:
                    continue
                nd = d + ew
                if nd < dist.get(nxt, 1e18):
                    dist[nxt] = nd
                    heapq.heappush(pq, (nd, nxt))
        if best is not None:
            ratios.append(best / w)
    return sum(ratios) / max(1, len(ratios))


def tarjan_scc_softlock_free(node_ids: list[str], edges: list[dict[str, Any]]) -> tuple[bool, int]:
    """Check directed reachability: count sink SCCs (only 1 sink SCC allowed, or all nodes reach exit)."""
    adj: dict[str, list[str]] = defaultdict(list)
    for e in edges:
        u, v = e["from"], e["to"]
        adj[u].append(v)
        if e.get("bidirectional", True):
            adj[v].append(u)

    index_counter = [0]
    stack: list[str] = []
    on_stack: set[str] = set()
    indices: dict[str, int] = {}
    lowlink: dict[str, int] = {}
    sccs: list[list[str]] = []

    def strongconnect(v: str) -> None:
        indices[v] = index_counter[0]
        lowlink[v] = index_counter[0]
        index_counter[0] += 1
        stack.append(v)
        on_stack.add(v)
        for w in adj[v]:
            if w not in indices:
                strongconnect(w)
                lowlink[v] = min(lowlink[v], lowlink[w])
            elif w in on_stack:
                lowlink[v] = min(lowlink[v], indices[w])
        if lowlink[v] == indices[v]:
            comp = []
            while True:
                w = stack.pop()
                on_stack.remove(w)
                comp.append(w)
                if w == v:
                    break
            sccs.append(comp)

    sys.setrecursionlimit(max(2000, len(node_ids) * 4))
    for n in node_ids:
        if n not in indices:
            strongconnect(n)

    node_to_scc = {}
    for idx, comp in enumerate(sccs):
        for n in comp:
            node_to_scc[n] = idx
    sink_sccs = 0
    for idx, comp in enumerate(sccs):
        has_out = False
        for n in comp:
            for w in adj[n]:
                if node_to_scc.get(w, idx) != idx:
                    has_out = True
                    break
            if has_out:
                break
        if not has_out:
            sink_sccs += 1
    return (sink_sccs <= 1, sink_sccs)


def evaluate_level(data: dict[str, Any]) -> dict[str, Any]:
    nodes: list[dict[str, Any]] = data["nodes"]
    edges: list[dict[str, Any]] = data["edges"]
    geom: dict[str, Any] = data["geometry"]
    iso: dict[str, Any] = data["isovist"]
    prog: dict[str, Any] = data["progression"]
    sw: dict[str, Any] | None = data.get("stranded_world")

    node_ids = [n["id"] for n in nodes]
    node_map = {n["id"]: n for n in nodes}

    # --- LAYER 1: Graph Topology & Soulslike Loops ---
    mcb = compute_undirected_mcb_lengths(node_ids, edges)
    median_l = sorted(mcb)[len(mcb) // 2] if mcb else 0
    r6 = sum(1 for l in mcb if l >= 6) / max(1, len(mcb))
    scr = compute_shortcut_compression(node_ids, edges)
    avg_deg = (2.0 * len(edges)) / max(1, len(nodes))
    clust = compute_clustering(node_ids, edges)
    b_max = compute_betweenness(node_ids, edges)

    s1_mcb = min_threshold_score(r6, 0.65, 0.15)
    s1_scr = min_threshold_score(scr, 2.5, 1.0)
    s1_deg = band_score(avg_deg, 2.1, 2.9, 1.4, 3.6)
    s1_clust = 1.0 if clust <= 0.12 else band_score(clust, 0.0, 0.12, -0.1, 0.35)
    s1_hub = band_score(b_max, 0.25, 0.65, 0.08, 0.90)
    s1 = (s1_mcb * s1_scr * s1_deg * s1_clust * s1_hub) ** 0.2

    # --- LAYER 2: Real 3D Physics, Anti-Hollow-Shell, Verticality & Sightlines ---
    rho = float(geom.get("solidity_rho", 0.0))
    sv = float(geom.get("stacking_ratio_sv", 0.0))
    vc = geom.get("voxel_counts", {"4m": 1, "1m": 1, "025m": 1})
    n4, n1, n025 = max(1, vc["4m"]), max(1, vc["1m"]), max(1, vc["025m"])
    # Box-counting fractal dimension slope over s in {4.0, 1.0, 0.25}
    xs = [math.log(4.0), math.log(1.0), math.log(0.25)]
    ys = [math.log(n4), math.log(n1), math.log(n025)]
    mx, my = sum(xs) / 3.0, sum(ys) / 3.0
    d_b = -sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / max(1e-6, sum((x - mx) ** 2 for x in xs))

    # Mesh instance entropy
    mh: dict[str, int] = geom.get("mesh_hashes", {})
    tot_m = sum(mh.values())
    if len(mh) > 1 and tot_m > 0:
        h_inst = -sum((c / tot_m) * math.log(c / tot_m) for c in mh.values() if c > 0) / math.log(len(mh))
        p_max = max(mh.values()) / tot_m
    else:
        h_inst, p_max = 0.0, 1.0

    # Path angle entropy (12 bins of 15 deg) + inside-outside transitions
    angle_weights = [0.0] * 12
    io_transitions = 0
    total_edge_m = 0.0
    for e in edges:
        u = node_map.get(e["from"])
        v = node_map.get(e["to"])
        if not u or not v:
            continue
        dx = v["pos"][0] - u["pos"][0]
        dz = v["pos"][2] - u["pos"][2]
        plen = max(1.0, float(e.get("path_len_m", 10.0)))
        total_edge_m += plen
        if abs(dx) + abs(dz) > 0.2:
            ang = math.atan2(dz, dx) % math.pi
            b = min(11, int(ang / (math.pi / 12.0)))
            angle_weights[b] += plen
        if bool(u.get("is_outdoor")) != bool(v.get("is_outdoor")):
            io_transitions += 1
    aw_sum = sum(angle_weights)
    h_theta = (
        -sum((w / aw_sum) * math.log(w / aw_sum) for w in angle_weights if w > 0) / math.log(12.0)
        if aw_sum > 0 else 0.0
    )
    r_io = (100.0 * io_transitions) / max(1.0, total_edge_m)

    # Elevation std
    heights = [float(n["pos"][1]) for n in nodes]
    mean_y = sum(heights) / max(1, len(heights))
    sigma_y = math.sqrt(sum((y - mean_y) ** 2 for y in heights) / max(1, len(heights)))

    # 3D Isovist / Foreshadowing + Tarjan SCC
    iso_ent = float(iso.get("mean_entropy", 0.0))
    foreshadow = float(iso.get("foreshadow_rate", 0.0))
    scc_ok, sink_sccs = tarjan_scc_softlock_free(node_ids, edges)

    # Note: for multi-zone decoupled worlds, check per-zone solidity (excluding pure open-air sky envelope)
    zone_stats = geom.get("zone_stats", {})
    interior_rhos = [
        float(zs["solidity_rho"])
        for zn, zs in zone_stats.items()
        if "exterior" not in zn and float(zs.get("envelope_volume_m3", 0.0)) > 10.0
    ]
    eff_rho = (sum(interior_rhos) / len(interior_rhos)) if interior_rhos else rho

    hollow_shell_fail = eff_rho < 0.22 and p_max > 0.85
    s2_rho = min_threshold_score(eff_rho, 0.35, 0.12)
    s2_sv = band_score(sv, 0.20, 0.75, 0.02, 0.98)
    s2_ang = band_score(h_theta, 0.45, 0.90, 0.20, 1.0)
    s2_io = band_score(r_io, 0.35, 4.5, 0.0, 10.0)
    s2_y = min_threshold_score(sigma_y, 2.5, 0.2)
    s2_inst = min_threshold_score(h_inst, 0.50, 0.10)
    s2_iso = min_threshold_score(iso_ent, 1.50, 0.60)
    s2 = (s2_rho * s2_sv * s2_ang * s2_io * s2_y * s2_inst * s2_iso) ** (1.0 / 7.0)

    # --- LAYER 3: Orthogonal Rule Axioms & Anti-Padding ---
    if sw is not None:
        axiom_count = int(sw.get("orthogonal_axiom_count", 0))
        sym_ratio = float(sw.get("enemy_player_symmetry_ratio", 0.0))
        diag_chains = int(sw.get("diagnostic_chain_count", 0))
        loopholes = int(sw.get("rule_conflict_loophole_count", 0))
        brr = float(sw.get("backtracking_redundancy_ratio", 1.0))
        idm = float(sw.get("info_density_per_min", 0.0))
        max_dry_s = float(sw.get("max_zero_info_stretch_s", 999.0))
        rng_blocks = int(sw.get("rng_validation_blockers", 1))
        tool_integrations = int(sw.get("godot_tool_systems_wired", 0))
    else:
        axiom_count = 0
        sym_ratio = 0.0
        diag_chains = 0
        loopholes = 0
        brr = 0.32
        idm = 0.7
        max_dry_s = 75.0
        rng_blocks = 0
        tool_integrations = 0

    s3_ax = band_score(axiom_count, 8, 12, 2, 25)
    s3_sym = min_threshold_score(sym_ratio, 0.70, 0.10)
    s3_diag = min_threshold_score(diag_chains, 6, 0)
    s3_loop = min_threshold_score(loopholes, 2, 0)
    s3_brr = 1.0 if brr <= 0.20 else band_score(brr, 0.0, 0.20, -0.1, 0.60)
    s3_idm = min_threshold_score(idm, 1.5, 0.3)
    s3_dry = 1.0 if max_dry_s <= 45.0 else band_score(max_dry_s, 0.0, 45.0, -10.0, 120.0)
    s3 = (s3_ax * s3_sym * s3_diag * s3_loop * s3_brr * s3_idm * s3_dry) ** (1.0 / 7.0)

    # --- LAYER 4: Meaningful Multi-Day Stranded Retention ---
    if sw is not None:
        stay_days = int(sw.get("effective_stay_days", 1))
        total_opt_min = float(sw.get("total_optimal_stay_min", prog.get("optimal_time_s", 0.0) / 60.0))
        perm_shortcut_ret = float(sw.get("permanent_shortcut_retention", 0.0))
        clue_archive = bool(sw.get("auto_clue_archive_enabled", False))
        asym_day_night = bool(sw.get("asymmetric_day_night_loop", False))
        multiday_softlock_free = bool(sw.get("multiday_state_softlock_free", False))
    else:
        stay_days = 1
        total_opt_min = float(prog.get("optimal_time_s", 0.0)) / 60.0
        perm_shortcut_ret = 0.0
        clue_archive = False
        asym_day_night = False
        multiday_softlock_free = scc_ok

    s4_days = min_threshold_score(stay_days, 4, 1)
    s4_time = min_threshold_score(total_opt_min, 45.0, 10.0)
    s4_perm = min_threshold_score(perm_shortcut_ret, 1.0, 0.0)
    s4_ux = 1.0 if (clue_archive and asym_day_night) else (0.45 if (clue_archive or asym_day_night) else 0.10)
    s4 = (s4_days * s4_time * s4_perm * s4_ux) ** 0.25

    # --- Hard Gate & Anti-Gaming Bottleneck Geometric Mean ---
    hard_errors: list[str] = []
    if not prog.get("reachable", False):
        hard_errors.append("EXIT_UNREACHABLE")
    if not scc_ok:
        hard_errors.append(f"DIRECTED_SOFTLOCK_SINKS={sink_sccs}")
    if hollow_shell_fail:
        hard_errors.append(f"HOLLOW_SHELL_DETECTED(rho={eff_rho:.3f},p_max={p_max:.2f})")
    if rng_blocks > 0:
        hard_errors.append(f"RNG_BLOCKS_RULE_VALIDATION={rng_blocks}")
    if not multiday_softlock_free:
        hard_errors.append("MULTIDAY_STATE_SOFTLOCK")

    i_pass = 1.0 if not hard_errors else 0.0
    weights = (0.20, 0.25, 0.30, 0.25)
    scores = (s1, s2, s3, s4)
    geo_mean = (scores[0] ** weights[0]) * (scores[1] ** weights[1]) * (scores[2] ** weights[2]) * (scores[3] ** weights[3])
    min_s = min(scores)
    lam = 0.35
    final_s = i_pass * geo_mean * (min_s ** lam)

    return {
        "name": data["name"],
        "pass": i_pass > 0.5,
        "S": round(final_s, 4),
        "min_layer": round(min_s, 4),
        "layers": {
            "L1_topology": round(s1, 3),
            "L2_3d_geometry": round(s2, 3),
            "L3_rule_axioms": round(s3, 3),
            "L4_multiday_stay": round(s4, 3),
        },
        "metrics": {
            "nodes": len(nodes),
            "edges": len(edges),
            "mcb_median_len": median_l,
            "mcb_long_loop_r6": round(r6, 3),
            "shortcut_compression_scr": round(scr, 2),
            "avg_degree": round(avg_deg, 2),
            "clustering_c": round(clust, 3),
            "hub_betweenness": round(b_max, 3),
            "colliders": geom.get("collider_count", 0),
            "solidity_rho": round(eff_rho, 3),
            "fractal_db": round(d_b, 3),
            "instance_entropy": round(h_inst, 3),
            "stacking_sv": round(sv, 3),
            "angle_entropy_h_theta": round(h_theta, 3),
            "io_weaving_per_100m": round(r_io, 2),
            "elevation_std_m": round(sigma_y, 2),
            "isovist_entropy": round(iso_ent, 3),
            "foreshadow_rate": round(foreshadow, 3),
            "axioms": axiom_count,
            "symmetry_ratio": round(sym_ratio, 2),
            "diagnostic_chains": diag_chains,
            "loopholes": loopholes,
            "brr": round(brr, 3),
            "idm_per_min": round(idm, 2),
            "max_zero_info_s": round(max_dry_s, 1),
            "stay_days": stay_days,
            "total_opt_min": round(total_opt_min, 2),
            "godot_tools_wired": tool_integrations,
        },
        "hard_errors": hard_errors,
    }


def run_godot_export(out_json: Path) -> None:
    godot = PREFERRED_GODOT_BIN if Path(PREFERRED_GODOT_BIN).is_file() else shutil.which("godot")
    if not godot:
        raise RuntimeError("Godot 4.7.2 binary not found.")
    env = os.environ.copy()
    dotnet_dir = REPO_ROOT.parent / "software" / "dotnet"
    if dotnet_dir.is_dir():
        env["DOTNET_ROOT"] = str(dotnet_dir)
        env["PATH"] = f"{dotnet_dir}:{env.get('PATH', '')}"
    cmd = [
        godot, "--headless", "--path", str(REPO_ROOT),
        "--script", EXPORT_SCRIPT,
        "--", f"--out={out_json}",
    ]
    res = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=180)
    if res.returncode != 0:
        raise RuntimeError(f"Godot export failed ({res.returncode}):\n{res.stdout}\n{res.stderr}")


def main() -> int:
    ap = argparse.ArgumentParser(description="4-Layer Level Complexity & Multi-Day Retention Benchmark")
    ap.add_argument("--skip-export", action="store_true", help="Reuse existing godot_export.json")
    ap.add_argument("--json-out", type=str, default="", help="Optional path to save benchmark JSON report")
    args = ap.parse_args()

    if not args.skip_export:
        run_godot_export(DEFAULT_EXPORT_JSON)

    raw = json.loads(DEFAULT_EXPORT_JSON.read_text(encoding="utf-8"))
    results = [
        evaluate_level(build_synthetic_bad_case()),
        evaluate_level(raw["v1"]),
        evaluate_level(raw["v2"]),
    ]

    report = {"formula": "S = I_pass * prod(s_i^w_i) * min(s_i)^0.35", "results": results}
    if args.json_out:
        Path(args.json_out).write_text(json.dumps(report, indent=2, ensure_ascii=False), encoding="utf-8")

    print(json.dumps(report, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
