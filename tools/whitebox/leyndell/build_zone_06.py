"""
Leyndell Zone 06: Erdtree Roots Ascent & Erdtree Sanctuary
1:1 architectural whitebox builder for Blender 5.3.0.

Reads exact coordinates from leyndell_master_spec.json and uses whitebox_kit.py.
Outputs:
  - zones/zone_06.glb
  - zones/zone_06.blend
  - zones/zone_06_manifest.json
"""
import os
import sys
import json
import math
import bpy
import bmesh
from mathutils import Vector, Matrix

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
PROJECT_DIR = os.path.dirname(SCRIPT_DIR)
if PROJECT_DIR not in sys.path:
    sys.path.insert(0, PROJECT_DIR)

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def add_organic_root_segment(col, name, p1_er, p2_er, width=5.6, thickness=1.6, mat_key="wood"):
    """
    Build a thick, walkable giant Erdtree root branch segment from p1_er to p2_er.
    Includes a flat-topped walkable central spine (exact top surface connecting p1->p2)
    plus rounded/beveled lower-flank bark shoulders so it reads as a massive cylindrical root.
    """
    x1, y1, z1 = map(float, p1_er)
    x2, y2, z2 = map(float, p2_er)
    dx, dy, dz = x2 - x1, y2 - y1, z2 - z1
    horiz = math.hypot(dx, dz)
    length = math.hypot(horiz, dy)
    if length < 0.2:
        return None

    # Central walkable root deck (slightly extended by 0.55m at each end to eliminate joint gaps)
    ux, uy, uz = dx / length, dy / length, dz / length
    pad = 0.55
    s_er = (x1 - ux * pad, y1 - uy * pad, z1 - uz * pad)
    e_er = (x2 + ux * pad, y2 + uy * pad, z2 + uz * pad)
    wb.add_ramp(col, f"{name}_deck", s_er, e_er, width=width, thickness=thickness, mat_key=mat_key)

    # Under-belly rounded keel + lateral bark shoulders (slightly below walkable top so they never snag)
    wb.add_ramp(
        col,
        f"{name}_belly",
        (s_er[0], s_er[1] - 0.55, s_er[2]),
        (e_er[0], e_er[1] - 0.55, e_er[2]),
        width=width * 1.24,
        thickness=thickness * 0.95,
        mat_key=mat_key,
    )
    wb.add_ramp(
        col,
        f"{name}_keel",
        (s_er[0], s_er[1] - thickness * 0.85, s_er[2]),
        (e_er[0], e_er[1] - thickness * 0.85, e_er[2]),
        width=width * 0.72,
        thickness=thickness * 0.9,
        mat_key=mat_key,
    )


def add_root_tendril(col, name, p1_er, p2_er, width=1.8, thickness=1.8, mat_key="wood"):
    """Build a decorative structural secondary root tendril / buttress root."""
    wb.add_ramp(col, name, p1_er, p2_er, width=width, thickness=thickness, mat_key=mat_key)


def add_cathedral_column(col, name, x, z, base_y, height, radius=1.05):
    """Build a monumental Erdtree Sanctuary fluted-style whitebox column with plinth & capital."""
    wb.add_box(col, f"{name}_plinth", (x, base_y + 0.65, z), (radius * 2.5, 1.3, radius * 2.5), mat_key="wall")
    shaft_h = max(1.0, height - 2.6)
    wb.add_cylinder(col, f"{name}_shaft", (x, base_y + 1.3 + 0.5 * shaft_h, z), radius, shaft_h, segments=12, mat_key="wall")
    wb.add_box(col, f"{name}_cap", (x, base_y + height - 0.65, z), (radius * 2.7, 1.3, radius * 2.7), mat_key="roof_deco")


def add_arch_frame(col, name, center_xz, base_y, width, height, depth=1.6, rot_y_deg=0.0, mat_key="wall"):
    """
    Build a freestanding monumental gateway arch centered at center_xz with clear opening (width x height).
    Opening faces perpendicular to the arch span (local Z after rot_y_deg).
    """
    cx, cz = float(center_xz[0]), float(center_xz[1])
    ang = math.radians(rot_y_deg)
    ux, uz = math.cos(ang), math.sin(ang)

    pier_w = 1.8
    lintel_h = 2.2
    half_span = 0.5 * width + 0.5 * pier_w

    for sign, tag in ((-1.0, "L"), (1.0, "R")):
        px = cx + ux * half_span * sign
        pz = cz + uz * half_span * sign
        wb.add_box(
            col,
            f"{name}_pier_{tag}",
            (px, base_y + 0.5 * (height + lintel_h), pz),
            (pier_w, height + lintel_h, depth),
            mat_key=mat_key,
            rot_y_deg=rot_y_deg,
        )

    wb.add_box(
        col,
        f"{name}_lintel",
        (cx, base_y + height + 0.5 * lintel_h, cz),
        (width + 2.0 * pier_w + 0.6, lintel_h, depth + 0.3),
        mat_key="roof_deco",
        rot_y_deg=rot_y_deg,
    )


def build_zone_06():
    spec_path = os.path.join(wb_repo_root(), "levels", "leyndell", "leyndell_master_spec.json")
    with open(spec_path, "r") as f:
        spec = json.load(f)

    grace_pos = spec["graces"]["erdtree_sanctuary"]["pos"]  # [-131.96, 31.01, -390.2]
    south_terrace = spec["extra_anchor_points"]["erdtree_sanctuary_south_terrace"]["pos"]  # [-132.21, 29.91, -424.25]
    fog_anchor = spec["extra_anchor_points"]["erdtree_sanctuary_fog_anchor"]["pos"]        # [-131.92, 29.92, -424.38]

    p_roots_base = spec["shared_portals"]["P_04_06_erdtree_roots_base"]         # [-210.0, -11.94, -278.0], w=7, h=9
    p_lift_bot   = spec["shared_portals"]["P_02_06_sanctuary_shortcut_lift"]    # [-156.0, -49.9, -225.0],  w=4, h=5
    p_east_root  = spec["shared_portals"]["P_06_07_sanctuary_east_root_bridge"] # [-98.0, 38.5, -345.0],    w=6, h=8

    col = wb.reset_scene("zone_06_erdtree_sanctuary")
    portals_verified = []

    # =========================================================================
    # 1. PORTAL P_04_06_erdtree_roots_base & ASCENDING GIANT ERDTREE ROOTS (+41.85m)
    # =========================================================================
    rx0, ry0, rz0 = p_roots_base["pos"]  # (-210.0, -11.94, -278.0)

    # Flush walkable portal landing slab at exact dy = 0.00m
    wb.add_floor(
        col,
        "P_04_06_RootsBase_Slab",
        rx0 - 5.5, rx0 + 5.5,
        rz0 - 5.5, rz0 + 5.5,
        top_y=ry0,
        thickness=1.2,
        mat_key="floor",
    )
    wb.add_box(col, "RootsBase_Bastion_Support", (rx0, ry0 - 6.6, rz0), (11.5, 11.0, 11.5), mat_key="wall")
    # Framing monumental arch on the NW edge facing West Capital Rampart (unobstructed w=7.6m, h=9.6m)
    add_arch_frame(
        col,
        "P_04_06_GatewayArch",
        (rx0 - 3.6, rz0 + 3.6),
        base_y=ry0,
        width=max(7.6, p_roots_base["w"] + 0.6),
        height=max(9.6, p_roots_base["h"] + 0.6),
        depth=1.8,
        rot_y_deg=45.0,
        mat_key="wall",
    )
    portals_verified.append({
        "portal_id": "P_04_06_erdtree_roots_base",
        "pos": p_roots_base["pos"],
        "slab_top_y": ry0,
        "dy_m": 0.0,
        "opening_w": 7.6,
        "opening_h": 9.6,
        "status": "FLUSH_UNOBSTRUCTED",
    })

    # Main ascending colossal Erdtree root waypoints from (-210, -11.94, -278) -> (-132.21, 29.91, -424.25)
    root_waypoints = [
        (rx0, ry0, rz0),                                          # W0: Base portal (-210.0, -11.94, -278.0)
        (-196.0, -4.50, -306.0),                                  # W1: Lower SE bend (+7.44m)
        (-182.0,  3.50, -334.0),                                  # W2: Mid-lower Guardian fork (+8.00m)
        (-174.0, 12.00, -364.0),                                  # W3: Mid-upper root plateau (+8.50m)
        (-158.0, 21.00, -396.0),                                  # W4: Upper sweeping bend (+9.00m)
        (-142.0, 27.00, -418.0),                                  # W5: Final crest approaching Sanctuary (+6.00m)
        (south_terrace[0], south_terrace[1], south_terrace[2]),   # W6: Exact South Terrace (-132.21, 29.91, -424.25)
    ]

    for i in range(len(root_waypoints) - 1):
        w_start = root_waypoints[i]
        w_end = root_waypoints[i + 1]
        seg_width = 6.2 if i in (0, 2, 5) else 5.8
        add_organic_root_segment(col, f"ErdtreeRoot_Main_{i:02d}", w_start, w_end, width=seg_width, thickness=1.8, mat_key="wood")

    # Intermediate root knot platforms at major bends for smooth player footing & silhouette
    for idx in (1, 2, 3, 4, 5):
        wx, wy, wz = root_waypoints[idx]
        wb.add_cylinder(col, f"ErdtreeRoot_Knot_{idx:02d}", (wx, wy - 0.88, wz), radius=3.5, height=1.7, segments=12, mat_key="wood")

    # Secondary side-branch loop (iconic optional root spur with lookout ledge)
    add_organic_root_segment(col, "ErdtreeRoot_SpurA_01", (-182.0, 3.50, -334.0), (-190.0, 7.80, -350.0), width=3.4, thickness=1.3, mat_key="wood")
    wb.add_cylinder(col, "ErdtreeRoot_SpurA_Lookout", (-190.0, 7.12, -350.0), radius=3.0, height=1.3, segments=10, mat_key="wood")
    add_organic_root_segment(col, "ErdtreeRoot_SpurA_02", (-190.0, 7.80, -350.0), (-174.0, 12.00, -364.0), width=3.4, thickness=1.3, mat_key="wood")

    # Massive descending structural buttress roots anchoring the giant ascent into Leyndell below
    buttress_roots = [
        ((-196.0, -5.5, -306.0), (-208.0, -28.0, -314.0), 2.8),
        ((-182.0,  2.5, -334.0), (-166.0, -24.0, -332.0), 3.0),
        ((-174.0, 11.0, -364.0), (-192.0, -18.0, -370.0), 3.2),
        ((-158.0, 20.0, -396.0), (-142.0, -10.0, -398.0), 3.2),
        ((-142.0, 26.0, -418.0), (-154.0,  -4.0, -428.0), 2.8),
    ]
    for i, (p1, p2, w) in enumerate(buttress_roots):
        add_root_tendril(col, f"ErdtreeRoot_Buttress_{i:02d}", p1, p2, width=w, thickness=w, mat_key="wood")

    # Dramatic overhead arching root boughs (high clearance >= 8.5m above walkable deck)
    overhead_boughs = [
        ((-190.0, -2.0, -320.0), (-178.0, 15.0, -332.0), 1.8),
        ((-178.0, 15.0, -332.0), (-168.0, 10.0, -346.0), 1.8),
        ((-166.0, 14.0, -378.0), (-156.0, 32.0, -392.0), 2.0),
        ((-156.0, 32.0, -392.0), (-146.0, 26.0, -406.0), 2.0),
    ]
    for i, (p1, p2, w) in enumerate(overhead_boughs):
        add_root_tendril(col, f"ErdtreeRoot_OverheadBough_{i:02d}", p1, p2, width=w, thickness=w, mat_key="wood")

    # Broken sandstone terrace piers pierced by the ascending roots
    wb.add_box(col, "RootPier_Ruin_01", (-184.0, -9.0, -334.0), (8.0, 22.0, 8.0), mat_key="wall")
    wb.add_box(col, "RootPier_Ruin_02", (-162.0, 4.0, -394.0), (9.0, 30.0, 9.0), mat_key="wall")

    # =========================================================================
    # 2. ERDTREE SANCTUARY SOUTH ENTRY TERRACE & CEREMONIAL THRESHOLD
    # =========================================================================
    st_x, st_y, st_z = south_terrace  # (-132.21, 29.91, -424.25)
    arena_y = grace_pos[1]            # 31.01

    # Forecourt slab flush at exact south_terrace Y = 29.91
    wb.add_floor(
        col,
        "Sanctuary_SouthTerrace_Floor",
        -144.0, -120.0,
        -429.0, -417.0,
        top_y=st_y,
        thickness=1.2,
        mat_key="floor",
    )
    wb.add_box(col, "Sanctuary_SouthTerrace_Podium", (-132.0, st_y - 11.2, -423.0), (24.0, 20.0, 12.0), mat_key="cliff")

    # Parapets along East & South-East edges (leaving West & SW open for the arriving Erdtree Root!)
    wb.add_battlement_parapet(col, "SouthTerrace_Parapet_E", (-120.4, -428.6), (-120.4, -417.4), st_y, wall_h=1.1, merlon_h=0.6)
    wb.add_battlement_parapet(col, "SouthTerrace_Parapet_SE", (-130.0, -428.6), (-120.4, -428.6), st_y, wall_h=1.1, merlon_h=0.6)

    # Fog gate anchor marker braziers (non-blocking flanking pillars at fog_anchor z=-424.38)
    fx, fy, fz = fog_anchor
    wb.add_cylinder(col, "Sanctuary_FogAnchor_Brazier_L", (fx - 4.8, st_y + 1.0, fz + 2.0), 0.55, 2.0, segments=10, mat_key="fog")
    wb.add_cylinder(col, "Sanctuary_FogAnchor_Brazier_R", (fx + 4.8, st_y + 1.0, fz + 2.0), 0.55, 2.0, segments=10, mat_key="fog")

    # Ceremonial stone steps rising from South Terrace (29.91) to Cathedral Nave (31.01)
    wb.add_stairs(
        col,
        "Sanctuary_SouthEntry_Stairs",
        (-132.0, st_y, -417.2),
        (-132.0, arena_y, -413.0),
        width=10.0,
        step_h=0.22,
        mat_key="stairs",
        add_rails=True,
    )

    # =========================================================================
    # 3. GRAND ERDTREE SANCTUARY CATHEDRAL HALL (GODFREY GOLDEN SHADE ARENA)
    # =========================================================================
    cat_xmin, cat_xmax = -152.0, -112.0  # 40m wide (center X = -132.0)
    cat_zmin, cat_zmax = -413.0, -367.0  # 46m long (center Z = -390.0)
    balc_y = p_east_root["pos"][1]       # 38.50 (2F wraparound balcony elevation, flush with east root bridge!)
    cat_wall_h = 21.0                    # Cathedral eaves at Y = 52.01
    wall_t = 1.2

    # Main Boss Arena Floor flush at exact Grace Y = 31.01
    wb.add_floor(
        col,
        "Sanctuary_Arena_Floor",
        cat_xmin, cat_xmax,
        cat_zmin, cat_zmax,
        top_y=arena_y,
        thickness=1.4,
        mat_key="boss",
    )
    wb.add_box(col, "Sanctuary_Foundation_Podium", (-132.0, arena_y - 16.4, -390.0), (41.0, 30.0, 47.0), mat_key="cliff")

    # Site of Grace: Erdtree Sanctuary [-131.96, 31.01, -390.2]
    wb.add_grace_marker(col, "erdtree_sanctuary", grace_pos)

    # --- Cathedral Outer Walls (with clean ground-floor and 2F balcony openings) ---
    wb.add_wall_with_door(
        col,
        "Sanctuary_Wall_S",
        (cat_xmin, cat_zmin),
        (cat_xmax, cat_zmin),
        y_bottom=arena_y,
        height=cat_wall_h,
        door_w=10.0,
        door_h=14.0,
        door_offset_frac=0.5,
        thickness=wall_t,
        mat_key="wall",
    )

    wb.add_wall_with_door(
        col,
        "Sanctuary_Wall_W",
        (cat_xmin, cat_zmin),
        (cat_xmin, cat_zmax),
        y_bottom=arena_y,
        height=cat_wall_h,
        door_w=6.4,
        door_h=9.0,
        door_offset_frac=0.5,
        thickness=wall_t,
        mat_key="wall",
    )

    lower_h = balc_y - arena_y
    wb.add_wall_with_door(
        col,
        "Sanctuary_Wall_E_Lower",
        (cat_xmax, cat_zmin),
        (cat_xmax, cat_zmax),
        y_bottom=arena_y,
        height=lower_h,
        door_w=6.4,
        door_h=lower_h - 0.1,
        door_offset_frac=0.5,
        thickness=wall_t,
        mat_key="wall",
    )
    upper_h = cat_wall_h - lower_h
    wb.add_wall_with_door(
        col,
        "Sanctuary_Wall_E_Upper",
        (cat_xmax, cat_zmin),
        (cat_xmax, cat_zmax),
        y_bottom=balc_y,
        height=upper_h,
        door_w=6.4,
        door_h=8.5,
        door_offset_frac=0.87,
        thickness=wall_t,
        mat_key="wall",
    )

    wb.add_wall_segment(
        col,
        "Sanctuary_Wall_N_Lower",
        (cat_xmin, cat_zmax),
        (cat_xmax, cat_zmax),
        y_bottom=arena_y,
        height=lower_h,
        thickness=wall_t,
        mat_key="wall",
    )
    wb.add_wall_with_door(
        col,
        "Sanctuary_Wall_N_Upper",
        (cat_xmin, cat_zmax),
        (cat_xmax, cat_zmax),
        y_bottom=balc_y,
        height=upper_h,
        door_w=6.4,
        door_h=8.5,
        door_offset_frac=0.85,
        thickness=wall_t,
        mat_key="wall",
    )

    # Ceremonial North Sanctuary Apse / Dais inside the arena
    wb.add_floor(col, "Sanctuary_AltarDais_Step1", -139.0, -125.0, -372.5, -367.6, top_y=arena_y + 0.45, thickness=0.5, mat_key="boss")
    wb.add_floor(col, "Sanctuary_AltarDais_Step2", -137.0, -127.0, -371.0, -367.6, top_y=arena_y + 0.90, thickness=0.5, mat_key="boss")
    wb.add_box(col, "Sanctuary_GoldenAltar_Relief", (-132.0, arena_y + 3.8, -368.0), (5.5, 5.8, 1.2), mat_key="roof_deco")

    # --- Grand Nave Colonnade (Two rows of 6 monumental columns) ---
    col_z_positions = [-408.0, -400.0, -392.0, -384.0, -376.0, -369.5]
    for idx, cz in enumerate(col_z_positions):
        add_cathedral_column(col, f"NaveCol_W_{idx:02d}", -143.0, cz, arena_y, cat_wall_h - 0.5, radius=1.05)
        add_cathedral_column(col, f"NaveCol_E_{idx:02d}", -121.0, cz, arena_y, cat_wall_h - 0.5, radius=1.05)

    # Exterior flying buttresses along West & East sanctuary walls
    for idx, cz in enumerate([-406.0, -398.0, -382.0, -374.0]):
        wb.add_box(col, f"Buttress_W_{idx:02d}", (cat_xmin - 2.2, arena_y + 8.5, cz), (3.2, 17.0, 1.6), mat_key="wall")
        wb.add_box(col, f"Buttress_E_{idx:02d}", (cat_xmax + 2.2, arena_y + 8.5, cz), (3.2, 17.0, 1.6), mat_key="wall")

    # Vaulted Pitched Cathedral Roof (eave at Y = 51.8, ridge +9.5m -> peak Y = 61.3m)
    wb.add_pitched_roof(
        col,
        "Sanctuary_Cathedral_Roof",
        center_er=(-132.0, arena_y + cat_wall_h - 0.2, -390.0),
        size_x=43.0,
        size_z=49.0,
        ridge_h=9.5,
        axis="Z",
        mat_key="roof_deco",
    )

    # =========================================================================
    # 4. SECOND-FLOOR WRAPAROUND BALCONY CORRIDORS (Y = 38.50m) & WOODEN RAFTERS
    # =========================================================================
    wb.add_floor(col, "Sanctuary_2F_Balcony_E", -120.5, -112.6, -412.4, -367.6, top_y=balc_y, thickness=0.7, mat_key="floor")
    wb.add_floor(col, "Sanctuary_2F_Balcony_W", -151.4, -143.5, -412.4, -367.6, top_y=balc_y, thickness=0.7, mat_key="floor")
    wb.add_floor(col, "Sanctuary_2F_Balcony_S", -143.5, -120.5, -412.4, -405.5, top_y=balc_y, thickness=0.7, mat_key="floor")
    wb.add_floor(col, "Sanctuary_2F_Balcony_N", -143.5, -120.5, -374.5, -367.6, top_y=balc_y, thickness=0.7, mat_key="floor")

    wb.add_wall_segment(col, "Balcony_Rail_E", (-120.3, -405.5), (-120.3, -374.5), balc_y, 1.15, 0.45, mat_key="wall")
    wb.add_wall_segment(col, "Balcony_Rail_W", (-143.7, -405.5), (-143.7, -374.5), balc_y, 1.15, 0.45, mat_key="wall")
    wb.add_wall_segment(col, "Balcony_Rail_S", (-143.5, -405.7), (-120.5, -405.7), balc_y, 1.15, 0.45, mat_key="wall")
    wb.add_wall_segment(col, "Balcony_Rail_N", (-143.5, -374.3), (-120.5, -374.3), balc_y, 1.15, 0.45, mat_key="wall")

    # Iconic Wooden Ceiling Rafters & Hanging Prayerbook Beam (Y = 44.50m)
    rafter_y = balc_y + 6.0  # 44.50m
    for idx, rz in enumerate([-402.0, -394.0, -386.0, -378.0]):
        wb.add_box(col, f"Sanctuary_WoodRafter_EW_{idx:02d}", (-132.0, rafter_y - 0.35, rz), (24.0, 0.7, 0.9), mat_key="wood")
    wb.add_box(col, "Sanctuary_WoodRafter_Spine", (-132.0, rafter_y - 0.35, -390.0), (1.4, 0.7, 26.0), mat_key="wood")
    wb.add_ladder(col, "Sanctuary_Rafter_Access", (-144.2, balc_y, -394.0), height=6.0, width=1.0, facing_deg=90.0)

    # =========================================================================
    # 5. EAST EXTERIOR TERRACE, EASTERN ROOT-BRANCH CLIMB TO 2F & P_06_07 BRIDGE
    # =========================================================================
    wb.add_floor(col, "Sanctuary_EastTerrace_Floor", -112.0, -98.0, -402.0, -378.0, top_y=arena_y, thickness=1.0, mat_key="floor")
    wb.add_box(col, "Sanctuary_EastTerrace_Support", (-105.0, arena_y - 11.0, -390.0), (14.0, 20.0, 24.0), mat_key="cliff")
    wb.add_battlement_parapet(col, "EastTerrace_Parapet_S", (-111.5, -401.6), (-98.4, -401.6), arena_y, wall_h=1.1, merlon_h=0.6)
    wb.add_battlement_parapet(col, "EastTerrace_Parapet_E", (-98.4, -401.6), (-98.4, -378.4), arena_y, wall_h=1.1, merlon_h=0.6)

    # Eastern Giant Root-Branch climbing from East Terrace (Y=31.01) up to 2F Sanctuary Balcony (Y=38.50)
    add_organic_root_segment(
        col,
        "EastRootClimb_Seg01",
        (-103.5, arena_y, -395.5),
        (-101.5, 34.80, -384.0),
        width=4.4,
        thickness=1.4,
        mat_key="wood",
    )
    add_organic_root_segment(
        col,
        "EastRootClimb_Seg02",
        (-101.5, 34.80, -384.0),
        (-105.0, balc_y, -373.0),
        width=4.4,
        thickness=1.4,
        mat_key="wood",
    )
    add_root_tendril(col, "EastRootClimb_Anchor", (-101.5, 33.8, -384.0), (-92.0, 12.0, -382.0), width=2.2, thickness=2.2, mat_key="wood")

    # East 2F Upper Root Landing outside the 2F East & North Sanctuary Archways (flush at Y = 38.50)
    wb.add_floor(col, "Sanctuary_2F_EastRootLanding", -122.0, -101.0, -376.5, -362.0, top_y=balc_y, thickness=0.9, mat_key="floor")
    wb.add_box(col, "Sanctuary_2F_EastLanding_Pier", (-106.0, balc_y - 12.9, -369.0), (8.0, 24.0, 10.0), mat_key="wall")

    # Upper Root Walkway & Balustrade Bridge from 2F East Root Landing -> P_06_07_sanctuary_east_root_bridge
    px7, py7, pz7 = p_east_root["pos"]  # (-98.0, 38.5, -345.0)
    # Organic giant root cradle sits 0.08m beneath the flush stone walk deck (zero z-fighting)
    add_organic_root_segment(
        col,
        "Sanctuary_EastRootBridge_Main",
        (-108.0, balc_y - 0.08, -364.0),
        (px7, py7 - 0.08, pz7),
        width=6.6,
        thickness=1.5,
        mat_key="wood",
    )
    wb.add_ramp(col, "EastRootBridge_WalkDeck", (-108.0, balc_y, -364.0), (px7, py7, pz7), width=5.4, thickness=0.6, mat_key="floor")
    wb.add_wall_segment(col, "EastRootBridge_Rail_W", (-110.8, -363.2), (px7 - 3.0, pz7 - 1.2), balc_y, 1.15, 0.5, mat_key="wall")
    wb.add_wall_segment(col, "EastRootBridge_Rail_E", (-105.2, -364.8), (px7 + 3.0, pz7 + 1.2), balc_y, 1.15, 0.5, mat_key="wall")

    # Flush walkable portal landing slab for P_06_07_sanctuary_east_root_bridge at exact dy = 0.00m
    wb.add_floor(
        col,
        "P_06_07_EastRootBridge_Slab",
        px7 - 6.0, px7 + 6.0,
        pz7 - 6.0, pz7 + 6.0,
        top_y=py7,
        thickness=1.2,
        mat_key="floor",
    )
    wb.add_box(col, "P_06_07_Portal_SupportPier", (px7, py7 - 11.2, pz7), (10.0, 20.0, 10.0), mat_key="wall")
    # Framing monumental arch on the NE edge facing Queen's Bedchamber (unobstructed w=6.6m, h=8.6m)
    add_arch_frame(
        col,
        "P_06_07_GatewayArch",
        (px7 + 3.4, pz7 + 3.4),
        base_y=py7,
        width=max(6.6, p_east_root["w"] + 0.6),
        height=max(8.6, p_east_root["h"] + 0.6),
        depth=1.6,
        rot_y_deg=-45.0,
        mat_key="wall",
    )
    portals_verified.append({
        "portal_id": "P_06_07_sanctuary_east_root_bridge",
        "pos": p_east_root["pos"],
        "slab_top_y": py7,
        "dy_m": 0.0,
        "opening_w": 6.6,
        "opening_h": 8.6,
        "status": "FLUSH_UNOBSTRUCTED",
    })

    # =========================================================================
    # 6. WEST TERRACE, ELEVATED VIADUCT & 80.91m SANCTUARY SHORTCUT LIFT TOWER
    #    (Connecting Erdtree Sanctuary Y=31.01 <-> P_02_06_sanctuary_shortcut_lift Y=-49.9)
    # =========================================================================
    lx, ly_bot, lz = p_lift_bot["pos"]  # (-156.0, -49.9, -225.0)
    ly_top = arena_y                    # 31.01 (80.91m vertical travel)

    wb.add_floor(col, "Sanctuary_WestTerrace_Floor", -163.0, -152.0, -398.0, -376.0, top_y=ly_top, thickness=1.0, mat_key="floor")
    wb.add_box(col, "Sanctuary_WestTerrace_Support", (-157.5, ly_top - 11.0, -387.0), (11.0, 20.0, 22.0), mat_key="cliff")
    wb.add_battlement_parapet(col, "WestTerrace_Parapet_S", (-162.6, -397.6), (-152.4, -397.6), ly_top, wall_h=1.1, merlon_h=0.6)
    wb.add_battlement_parapet(col, "WestTerrace_Parapet_W", (-162.6, -397.6), (-162.6, -376.4), ly_top, wall_h=1.1, merlon_h=0.6)

    # Elevated Stone Viaduct running North from West Terrace (-376) to Upper Lift Tower (-231)
    wb.add_floor(col, "Sanctuary_LiftViaduct_Deck", lx - 3.2, lx + 3.2, -376.0, lz - 6.0, top_y=ly_top, thickness=1.2, mat_key="floor")
    wb.add_battlement_parapet(col, "LiftViaduct_Parapet_W", (lx - 3.0, -376.0), (lx - 3.0, lz - 6.0), ly_top, wall_h=1.1, merlon_h=0.6)
    wb.add_battlement_parapet(col, "LiftViaduct_Parapet_E", (lx + 3.0, -376.0), (lx + 3.0, lz - 6.0), ly_top, wall_h=1.1, merlon_h=0.6)

    for idx, vz in enumerate(range(-364, -236, 24)):
        wb.add_box(col, f"LiftViaduct_Pier_{idx:02d}", (lx, ly_top - 22.0, vz), (4.2, 42.0, 4.2), mat_key="wall")

    # --- 80.91m Shortcut Lift Tower centered at (-156.0, Z=-225.0) ---
    tower_half = 6.0
    t_xmin, t_xmax = lx - tower_half, lx + tower_half
    t_zmin, t_zmax = lz - tower_half, lz + tower_half

    # Upper Lift Pavilion (includes single flush floor slab at top_y = ly_top)
    wb.add_room_shell(
        col,
        "LiftTower_Upper_Pavilion",
        t_xmin, t_xmax, t_zmin, t_zmax,
        floor_y=ly_top,
        ceiling_h=7.5,
        wall_t=0.9,
        open_sides=(),
        doors={"S": (5.2, 6.0, 0.5)},
        mat_floor="floor",
        mat_wall="wall",
        has_roof=True,
    )
    wb.add_box(col, "LiftTower_Upper_Platform", (lx, ly_top + 0.12, lz), (3.8, 0.24, 3.8), mat_key="interactive")
    wb.add_pitched_roof(col, "LiftTower_SpireRoof", (lx, ly_top + 8.1, lz), 12.6, 12.6, ridge_h=4.5, axis="Z", mat_key="roof_deco")

    # Vertical Lift Shaft (hollow 4-wall masonry shaft from Y = -49.9 + 5.8 up to Y = 30.4)
    shaft_y_bot = ly_bot + 5.8
    shaft_h = (ly_top - 0.6) - shaft_y_bot
    wb.add_wall_segment(col, "LiftShaft_Wall_N", (t_xmin, t_zmax), (t_xmax, t_zmax), shaft_y_bot, shaft_h, 1.0, mat_key="wall")
    wb.add_wall_segment(col, "LiftShaft_Wall_S", (t_xmin, t_zmin), (t_xmax, t_zmin), shaft_y_bot, shaft_h, 1.0, mat_key="wall")
    wb.add_wall_segment(col, "LiftShaft_Wall_W", (t_xmin, t_zmin), (t_xmin, t_zmax), shaft_y_bot, shaft_h, 1.0, mat_key="wall")
    wb.add_wall_segment(col, "LiftShaft_Wall_E", (t_xmax, t_zmin), (t_xmax, t_zmax), shaft_y_bot, shaft_h, 1.0, mat_key="wall")
    for sx, sz, tag in ((lx - 2.1, lz - 2.1, "SW"), (lx + 2.1, lz - 2.1, "SE"), (lx - 2.1, lz + 2.1, "NW"), (lx + 2.1, lz + 2.1, "NE")):
        wb.add_box(col, f"LiftShaft_GuideRail_{tag}", (sx, 0.5 * (ly_bot + ly_top), sz), (0.35, ly_top - ly_bot, 0.35), mat_key="interactive")

    # Bottom Lift Station at P_02_06_sanctuary_shortcut_lift (-156.0, -49.9, -225.0)
    wb.add_floor(
        col,
        "P_02_06_ShortcutLift_Slab",
        t_xmin, t_xmax,
        t_zmin, t_zmax,
        top_y=ly_bot,
        thickness=1.2,
        mat_key="floor",
    )
    door_w_lift = max(4.4, p_lift_bot["w"] + 0.4)
    door_h_lift = max(5.4, p_lift_bot["h"] + 0.4)
    wb.add_wall_with_door(col, "LiftBottom_Wall_N", (t_xmin, t_zmax), (t_xmax, t_zmax), ly_bot, 5.8, door_w_lift, door_h_lift, 0.5, 1.0, mat_key="wall")
    wb.add_wall_with_door(col, "LiftBottom_Wall_W", (t_xmin, t_zmin), (t_xmin, t_zmax), ly_bot, 5.8, door_w_lift, door_h_lift, 0.5, 1.0, mat_key="wall")
    wb.add_wall_with_door(col, "LiftBottom_Wall_S", (t_xmin, t_zmin), (t_xmax, t_zmin), ly_bot, 5.8, door_w_lift, door_h_lift, 0.5, 1.0, mat_key="wall")
    wb.add_wall_segment(col, "LiftBottom_Wall_E", (t_xmax, t_zmin), (t_xmax, t_zmax), ly_bot, 5.8, 1.0, mat_key="wall")
    wb.add_box(col, "LiftTower_Bottom_PressurePlate", (lx, ly_bot + 0.08, lz), (3.4, 0.16, 3.4), mat_key="interactive")

    portals_verified.append({
        "portal_id": "P_02_06_sanctuary_shortcut_lift",
        "pos": p_lift_bot["pos"],
        "slab_top_y": ly_bot,
        "dy_m": 0.0,
        "opening_w": door_w_lift,
        "opening_h": door_h_lift,
        "status": "FLUSH_UNOBSTRUCTED",
    })

    # =========================================================================
    # 7. EXPORT ZONE 06 (.glb, .blend, _manifest.json)
    # =========================================================================
    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "leyndell")
    manifest = wb.export_zone("zone_06", out_dir, portals_verified=portals_verified, runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "leyndell"))
    print(f"[ZONE 06 DONE] Grace erdtree_sanctuary={grace_pos}, portals={len(portals_verified)}")
    return manifest


if __name__ == "__main__":
    build_zone_06()
