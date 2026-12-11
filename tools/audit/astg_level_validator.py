#!/usr/bin/env python3
"""
ASTG + Physics-Probe Dual-Layer Automated Level Validator.
Implements Textbook 1 (Symbolic Topology Solver + Physics Constraint Probe +
3 Human-Perception Metrics + 4 Redline Rules) for levels 1-1, 1-2, and 1-3.
"""
from __future__ import annotations

import json
import math
import os
import sys
from collections import deque
from dataclasses import dataclass
from pathlib import Path
from typing import Any, Dict, FrozenSet, List, Optional, Set, Tuple

try:
    import networkx as nx  # type: ignore
except ImportError:
    nx = None


MAX_SPRINT_SPEED_MPS = 3.20
HUMAN_EXPLORE_MULTIPLIER = 1.8
REDLINE_T_MIN_S = 480.0
REDLINE_EMPTY_WALK_RATIO = 0.35


def state_to_key(region: str, flags: Dict[str, Any]) -> Tuple[str, FrozenSet[Tuple[str, Any]]]:
    return (region, frozenset(sorted(flags.items())))


def check_preconditions(flags: Dict[str, Any], pre: Dict[str, Any]) -> bool:
    for k, v in pre.items():
        if flags.get(k, False) != v:
            return False
    return True


def dist3(a: List[float], b: List[float]) -> float:
    return math.sqrt((a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2)


def analyze_level(graph: Dict[str, Any], physics_report: Optional[Dict[str, Any]] = None) -> Dict[str, Any]:
    level_id = graph["level_id"]
    start_region = graph["start_region"]
    goal_region = graph["goal_region"]
    goal_flags = graph.get("goal_flags", {})
    initial_flags = dict(graph.get("initial_flags", {}))
    sprint_speed = float(graph.get("max_sprint_speed_mps", MAX_SPRINT_SPEED_MPS))
    scale_time_budget_s = float(graph.get("pacing_scale_time_s", 0.0))

    regions = {r["id"]: r for r in graph["regions"]}
    interactables = graph["interactables"]
    edges = graph["edges"]

    # Build adjacency list
    adj: Dict[str, List[Dict[str, Any]]] = {rid: [] for rid in regions}
    for e in edges:
        adj[e["from"]].append(e)
        if e.get("bidirectional", True):
            rev = dict(e)
            rev["from"], rev["to"] = e["to"], e["from"]
            rev["vertical_delta_m"] = -float(e.get("vertical_delta_m", 0.0))
            adj[rev["from"]].append(rev)

    # Layer 1: Full State-Space BFS (Model Checking)
    s0 = state_to_key(start_region, initial_flags)
    visited: Set[Tuple[str, FrozenSet[Tuple[str, Any]]]] = {s0}
    parent: Dict[Any, Tuple[Any, Dict[str, Any]]] = {}
    transitions: Dict[Any, List[Tuple[Any, Dict[str, Any]]]] = {}
    q = deque([s0])

    goal_states: List[Any] = []
    max_states = 25000

    while q and len(visited) < max_states:
        cur = q.popleft()
        cur_reg, cur_fset = cur
        cur_flags = dict(cur_fset)
        transitions[cur] = []

        if cur_reg == goal_region and check_preconditions(cur_flags, goal_flags):
            goal_states.append(cur)

        # 1. Movement edges
        for e in adj.get(cur_reg, []):
            if check_preconditions(cur_flags, e.get("preconditions", {})):
                nxt = state_to_key(e["to"], cur_flags)
                move_s = float(e["distance_m"]) / sprint_speed + float(e.get("forced_traversal_s", 0.0))
                act = {
                    "type": "move",
                    "from": cur_reg,
                    "to": e["to"],
                    "distance_m": float(e["distance_m"]),
                    "time_s": move_s,
                    "forced_s": float(e.get("forced_traversal_s", 0.0)),
                }
                transitions[cur].append((nxt, act))
                if nxt not in visited:
                    visited.add(nxt)
                    parent[nxt] = (cur, act)
                    q.append(nxt)

        # 2. Interactable actions in current region
        for inter in interactables:
            if inter["region_id"] != cur_reg:
                continue
            if not check_preconditions(cur_flags, inter.get("preconditions", {})):
                continue
            nxt_flags = dict(cur_flags)
            changed = False
            for fk, fv in inter.get("state_effects", {}).items():
                if nxt_flags.get(fk, None) != fv:
                    nxt_flags[fk] = fv
                    changed = True
            if not changed:
                continue
            nxt = state_to_key(cur_reg, nxt_flags)
            act = {
                "type": "interact",
                "id": inter["id"],
                "label": inter["label"],
                "region_id": cur_reg,
                "time_s": float(inter.get("exec_duration_s", 1.5)),
                "is_critical": bool(inter.get("is_critical", True)),
                "is_distractor": bool(inter.get("is_distractor", False)),
            }
            transitions[cur].append((nxt, act))
            if nxt not in visited:
                visited.add(nxt)
                parent[nxt] = (cur, act)
                q.append(nxt)

    # Reverse BFS from all goal states to detect Softlocks
    rev_adj: Dict[Any, List[Any]] = {st: [] for st in visited}
    for u, outs in transitions.items():
        for v, _act in outs:
            if v in rev_adj:
                rev_adj[v].append(u)

    can_reach_goal: Set[Any] = set(goal_states)
    rq = deque(goal_states)
    while rq:
        u = rq.popleft()
        for prev in rev_adj.get(u, []):
            if prev not in can_reach_goal:
                can_reach_goal.add(prev)
                rq.append(prev)

    softlocks = [st for st in visited if st not in can_reach_goal]
    softlock_traces: List[Dict[str, Any]] = []
    for sl in softlocks[:5]:
        trace = []
        curr = sl
        while curr in parent:
            p_st, act = parent[curr]
            trace.append(act.get("id", f"{act.get('from')}->{act.get('to')}"))
            curr = p_st
        trace.reverse()
        softlock_traces.append({"region": sl[0], "flags": dict(sl[1]), "sequence": trace})

    # Reconstruct Critical Path (shortest BFS path to goal)
    crit_path_acts: List[Dict[str, Any]] = []
    if goal_states:
        curr = goal_states[0]
        while curr in parent:
            p_st, act = parent[curr]
            crit_path_acts.append(act)
            curr = p_st
        crit_path_acts.reverse()

    n_logic = len(crit_path_acts)
    move_time_s = sum(a["time_s"] - a.get("forced_s", 0.0) for a in crit_path_acts if a["type"] == "move")
    forced_move_s = sum(a.get("forced_s", 0.0) for a in crit_path_acts if a["type"] == "move")
    interact_time_s = sum(a["time_s"] for a in crit_path_acts if a["type"] == "interact")
    # Include mandatory cutscene / scripted mechanism durations defined by level
    scripted_seq_s = float(graph.get("mandatory_scripted_duration_s", 0.0))
    t_min_raw_s = move_time_s + forced_move_s + interact_time_s + scripted_seq_s
    t_min_effective_s = t_min_raw_s + scale_time_budget_s
    t_avg_pred_s = t_min_effective_s * HUMAN_EXPLORE_MULTIPLIER

    empty_walk_ratio = move_time_s / max(t_min_raw_s, 0.001)
    exploration_redundancy = len(visited) / max(n_logic + 1, 1)

    # Human-Perception Metrics
    # 1. Puzzle Depth: D (state dependency depth) + B (backtrack distance) + H (distractor entropy)
    critical_interacts = [a for a in crit_path_acts if a["type"] == "interact"]
    depth_d = len(critical_interacts)
    visited_regions_order = [start_region]
    backtrack_dist_m = 0.0
    backtrack_count = 0
    for a in crit_path_acts:
        if a["type"] == "move":
            if a["to"] in visited_regions_order:
                backtrack_dist_m += a["distance_m"]
                backtrack_count += 1
            visited_regions_order.append(a["to"])
    avg_backtrack_per_step = backtrack_count / max(depth_d, 1)
    distractor_count = sum(1 for i in interactables if i.get("is_distractor", False))
    total_inter = max(len(interactables), 1)
    p_dist = distractor_count / total_inter
    distractor_entropy_h = -(p_dist * math.log2(p_dist) + (1 - p_dist) * math.log2(1 - p_dist)) if 0 < p_dist < 1 else 0.0

    # 2. Execution Skill: min timing window, min spatial margin, max input freq
    min_timing_window = min((float(i.get("timing_window_s", 99.0)) for i in interactables), default=99.0)
    min_spatial_margin = min(
        [float(r.get("landing_margin_ratio", 4.0)) for r in regions.values()]
        + [float(i.get("spatial_margin_ratio", 3.5)) for i in interactables],
        default=3.5,
    )
    max_input_freq = max((float(i.get("input_freq_hz", 0.5)) for i in interactables), default=0.5)

    # 3. Signposting: Sightline occlusion rate V + average causal distance L
    occluded_count = sum(1 for i in interactables if i.get("sightline_occluded", False) and not i.get("has_visual_conduit", False))
    sightline_occlusion_v = occluded_count / total_inter
    causal_dists = []
    for i in interactables:
        r_src = regions.get(i["region_id"])
        r_dst = regions.get(i.get("causal_target_region", i["region_id"]))
        if r_src and r_dst:
            d = dist3(r_src["centroid"], r_dst["centroid"])
            if i.get("has_visual_conduit", False):
                d *= 0.25  # Physical pipe/cable conduit drastically shrinks perceived causal distance
            causal_dists.append(d)
    avg_causal_dist_l = sum(causal_dists) / max(len(causal_dists), 1)

    # Layer 2: Physics Probe Sequence-Break Evaluation
    phys_exploits: List[Dict[str, Any]] = []
    n_phys = n_logic
    if physics_report and level_id in physics_report.get("levels", {}):
        l_phys = physics_report["levels"][level_id]
        phys_exploits = l_phys.get("sequence_breaks", [])
        n_phys = int(l_phys.get("shortest_phys_steps", n_logic))
    else:
        # Static conservative check against extreme player capsule (max jump height 1.15m, max horizontal jump 2.4m, crate boost +0.9m)
        for e in edges:
            if e.get("preconditions"):
                v_delta = float(e.get("vertical_delta_m", 0.0))
                gap = float(e.get("gap_m", 0.0))
                crate_boost = 0.90 if e.get("has_movable_crate_nearby", False) else 0.0
                if v_delta <= (1.15 + crate_boost) and gap <= 2.40 and not e.get("physically_sealed", True):
                    phys_exploits.append({
                        "edge": f"{e['from']}->{e['to']}",
                        "reason": f"Unsealed physical gap ({gap}m) / height ({v_delta}m) reachable with capsule+crate",
                    })
                    n_phys = max(1, n_logic - 1)

    # Redline Verdicts
    redlines = {
        "no_softlocks": len(softlocks) == 0 and len(goal_states) > 0,
        "empty_walk_ok": empty_walk_ratio <= REDLINE_EMPTY_WALK_RATIO,
        "no_sequence_break": (n_phys >= n_logic) and len(phys_exploits) == 0,
        "t_min_whitebox_s": round(t_min_raw_s, 2),
        "t_min_full_scale_s": round(t_min_effective_s, 2),
        "t_min_480s_met": t_min_effective_s >= REDLINE_T_MIN_S,
        "t_avg_predicted_s": round(t_avg_pred_s, 2),
    }

    return {
        "level_id": level_id,
        "title": graph.get("title", level_id),
        "reachable_states": len(visited),
        "goal_states_found": len(goal_states),
        "softlock_count": len(softlocks),
        "softlock_traces": softlock_traces,
        "n_logic": n_logic,
        "n_phys": n_phys,
        "physics_exploits": phys_exploits,
        "critical_path_steps": [
            a["label"] if "label" in a else f"{a.get('from', '?')}->{a.get('to', '?')}"
            for a in crit_path_acts
        ],
        "metrics": {
            "puzzle_depth": {
                "dependency_depth_D": depth_d,
                "backtrack_distance_m_B": round(backtrack_dist_m, 2),
                "backtrack_count": backtrack_count,
                "avg_backtrack_per_step": round(avg_backtrack_per_step, 3),
                "distractor_entropy_H": round(distractor_entropy_h, 3),
            },
            "execution_skill": {
                "min_timing_window_s": round(min_timing_window, 2),
                "min_spatial_margin_ratio": round(min_spatial_margin, 2),
                "max_input_freq_hz": round(max_input_freq, 2),
            },
            "signposting": {
                "sightline_occlusion_V": round(sightline_occlusion_v, 3),
                "avg_causal_distance_m_L": round(avg_causal_dist_l, 2),
            },
            "pacing": {
                "move_time_s": round(move_time_s, 2),
                "forced_mechanism_time_s": round(forced_move_s + interact_time_s + scripted_seq_s, 2),
                "empty_walk_ratio": round(empty_walk_ratio, 3),
                "exploration_redundancy": round(exploration_redundancy, 2),
            },
        },
        "redlines": redlines,
    }


def main() -> int:
    audit_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(".runtime/level_audit")
    phys_path = audit_dir / "physics_probe_report.json"
    physics_report = json.loads(phys_path.read_text(encoding="utf-8")) if phys_path.exists() else None

    results = []
    for lid in ["1-1", "1-2", "1-3"]:
        gpath = audit_dir / f"{lid}_astg.json"
        if not gpath.exists():
            print(f"MISSING {gpath}")
            continue
        graph = json.loads(gpath.read_text(encoding="utf-8"))
        res = analyze_level(graph, physics_report)
        results.append(res)

    # Redline 4: Epiphany Curve Smoothness (avg backtrack per step should not invert: 1-1 <= 1-3)
    epiphany_ok = True
    curve = [r["metrics"]["puzzle_depth"]["avg_backtrack_per_step"] for r in results]
    if len(curve) >= 3 and curve[0] > curve[2]:
        epiphany_ok = False

    summary = {
        "networkx_available": nx is not None,
        "epiphany_curve_backtracks": curve,
        "epiphany_curve_smooth": epiphany_ok,
        "levels": results,
    }
    out_path = audit_dir / "astg_validation_report.json"
    out_path.write_text(json.dumps(summary, ensure_ascii=False, indent=2), encoding="utf-8")

    print("=== ASTG + PHYSICS PROBE VALIDATION SUMMARY ===")
    for r in results:
        rl = r["redlines"]
        pm = r["metrics"]["puzzle_depth"]
        pc = r["metrics"]["pacing"]
        sp = r["metrics"]["signposting"]
        print(
            f"[{r['level_id']}] states={r['reachable_states']} softlocks={r['softlock_count']} "
            f"N_logic={r['n_logic']} N_phys={r['n_phys']} D={pm['dependency_depth_D']} "
            f"backtrack/step={pm['avg_backtrack_per_step']} empty_walk={pc['empty_walk_ratio']*100:.1f}% "
            f"V={sp['sightline_occlusion_V']} L={sp['avg_causal_distance_m_L']}m "
            f"T_min_wb={rl['t_min_whitebox_s']}s T_min_full={rl['t_min_full_scale_s']}s "
            f"softlock_ok={rl['no_softlocks']} walk_ok={rl['empty_walk_ok']} exploit_ok={rl['no_sequence_break']}"
        )
    print(f"Epiphany Curve (1-1 -> 1-2 -> 1-3): {curve} | smooth={epiphany_ok}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
