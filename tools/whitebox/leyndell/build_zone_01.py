"""
Leyndell, Royal Capital (m11_00_00_00) — Zone 01: East Capital Rampart & 3-Ring Wall Entrance.
1:1 architectural whitebox builder following leyndell_master_spec.json and whitebox_kit.py.

World coordinate convention (Elden Ring meters):
    X = East, Y = Up (Elevation), Z = North.

Key verified landmarks & anchors:
  - Grace `east_capital_rampart`: (-30.9, 7.96, -80.44)
  - Anchor `east_rampart_outer_entry`: (0.0, 6.0, -27.0)
  - Shared Portal `P_01_02_rampart_rooftop_arch`: (-88.0, -12.0, -128.0) [w=6.0, h=8.0, dy=0.00m]
  - Concentric 3-ring defensive walls: center (60.0, -440.0), R=[260, 420, 600]m, max crest Y=265.0m, 2 moats.
"""

import json
import math
import os
import sys

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.dirname(SCRIPT_DIR)
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


# ---------------------------------------------------------------------------
# Architectural Helper Functions (Elden Ring world coordinates)
# ---------------------------------------------------------------------------

def add_oriented_slab(col, name, p1_xz, p2_xz, width, top_y, thickness=0.8, mat_key="floor"):
    """Create a yaw-rotated horizontal floor/bridge slab from p1_xz to p2_xz with exact top_y."""
    x1, z1 = float(p1_xz[0]), float(p1_xz[1])
    x2, z2 = float(p2_xz[0]), float(p2_xz[1])
    dx, dz = x2 - x1, z2 - z1
    length = math.hypot(dx, dz)
    if length < 0.05:
        return None
    cx, cz = 0.5 * (x1 + x2), 0.5 * (z1 + z2)
    cy = top_y - 0.5 * thickness
    ang = math.degrees(math.atan2(dz, dx))
    return wb.add_box(col, name, (cx, cy, cz), (length, thickness, width), mat_key=mat_key, rot_y_deg=ang)


def add_oriented_mass(col, name, p1_xz, p2_xz, width, y_bottom, y_top, mat_key="wall"):
    """Create a yaw-rotated solid masonry substructure or wall block from y_bottom to y_top."""
    h = y_top - y_bottom
    if h <= 0.05:
        return None
    return add_oriented_slab(col, name, p1_xz, p2_xz, width, top_y=y_top, thickness=h, mat_key=mat_key)


def add_arch_frame(col, name, center_xz, base_y, clear_w, clear_h, depth=1.6,
                   pier_w=1.4, lintel_h=2.2, rot_y_deg=0.0, mat_key="wall", add_corbels=True):
    """
    Build a monumental archway frame centered at center_xz with unobstructed opening (clear_w x clear_h).
    Opening runs along local Z (perpendicular to local X width).
    rot_y_deg=0 means the arch spans along X (left/right piers along X, walk-through along Z).
    """
    cx, cz = float(center_xz[0]), float(center_xz[1])
    rad = math.radians(rot_y_deg)
    ux, uz = math.cos(rad), math.sin(rad)

    half_span = clear_w * 0.5 + pier_w * 0.5
    total_h = clear_h + lintel_h

    # Left and Right piers
    for sign, tag in ((-1.0, "L"), (1.0, "R")):
        px = cx + ux * (sign * half_span)
        pz = cz + uz * (sign * half_span)
        wb.add_box(col, f"{name}_pier_{tag}",
                   (px, base_y + total_h * 0.5, pz),
                   (pier_w, total_h, depth),
                   mat_key=mat_key, rot_y_deg=rot_y_deg)

    # Top lintel / arch spandrel (strictly above base_y + clear_h)
    total_w = clear_w + 2.0 * pier_w
    wb.add_box(col, f"{name}_lintel",
               (cx, base_y + clear_h + lintel_h * 0.5, cz),
               (total_w, lintel_h, depth),
               mat_key=mat_key, rot_y_deg=rot_y_deg)

    # Optional decorative haunch corbels (disabled on shared portals to keep full clear_w x clear_h box 100% unobstructed)
    if add_corbels:
        corbel_w = min(0.7, clear_w * 0.08)
        corbel_h = min(0.8, clear_h * 0.10)
        for sign, tag in ((-1.0, "L"), (1.0, "R")):
            ox = sign * (clear_w * 0.5 - corbel_w * 0.5)
            wb.add_box(col, f"{name}_corbel_{tag}",
                       (cx + ux * ox, base_y + clear_h - corbel_h * 0.5, cz + uz * ox),
                       (corbel_w, corbel_h, depth * 0.9),
                       mat_key="roof_deco", rot_y_deg=rot_y_deg)


def add_curved_wall_arc(col, name, center_xz, radius, deg_start, deg_end, segments,
                        y_base, crest_y, thickness, gap_deg_range=None,
                        add_crenels=True, add_buttresses=True, mat_key="wall"):
    """Build a concentric curved fortress wall arc around center_xz."""
    cx, cz = float(center_xz[0]), float(center_xz[1])
    height = crest_y - y_base
    step = (deg_end - deg_start) / float(segments)

    for i in range(segments):
        a0 = deg_start + i * step
        a1 = a0 + step
        amid = 0.5 * (a0 + a1)
        if gap_deg_range is not None:
            g0, g1 = gap_deg_range
            if g0 <= amid <= g1:
                continue

        r0, r1 = math.radians(a0), math.radians(a1)
        p1 = (cx + radius * math.cos(r0), cz + radius * math.sin(r0))
        p2 = (cx + radius * math.cos(r1), cz + radius * math.sin(r1))
        wb.add_wall_segment(col, f"{name}_seg_{i:02d}", p1, p2, y_base, height, thickness=thickness, mat_key=mat_key)

        # Battlement merlons along the top crest
        if add_crenels:
            wb.add_battlement_parapet(col, f"{name}_parapet_{i:02d}", p1, p2,
                                      floor_y=crest_y, wall_h=1.4, merlon_h=1.2, thickness=min(1.6, thickness * 0.35))

        # Periodic heavy fortress buttress piers
        if add_buttresses and (i % 2 == 0):
            rmid = math.radians(amid)
            bx = cx + (radius + thickness * 0.35) * math.cos(rmid)
            bz = cz + (radius + thickness * 0.35) * math.sin(rmid)
            wb.add_box(col, f"{name}_buttress_{i:02d}",
                       (bx, y_base + height * 0.5, bz),
                       (thickness * 0.9, height + 3.0, thickness * 0.9),
                       mat_key="wall", rot_y_deg=amid)


def point_along(p1, p2, frac):
    return (p1[0] + (p2[0] - p1[0]) * frac, p1[1] + (p2[1] - p1[1]) * frac)


# ---------------------------------------------------------------------------
# Main Zone 01 Builder
# ---------------------------------------------------------------------------

def build_zone_01():
    spec_path = os.path.join(wb_repo_root(), "levels", "leyndell", "leyndell_master_spec.json")
    with open(spec_path, "r") as f:
        spec = json.load(f)

    grace_pos = spec["graces"]["east_capital_rampart"]["pos"]         # [-30.9, 7.96, -80.44]
    outer_entry_pos = spec["extra_anchor_points"]["east_rampart_outer_entry"]["pos"]  # [0.0, 6.0, -27.0]
    portal_spec = spec["shared_portals"]["P_01_02_rampart_rooftop_arch"]
    portal_pos = portal_spec["pos"]                                   # [-88.0, -12.0, -128.0]
    portal_w = float(portal_spec["w"])                                # 6.0
    portal_h = float(portal_spec["h"])                                # 8.0

    wall_spec = spec["verified_smithbox_landmarks"]["concentric_fortress_walls"]
    wall_center = wall_spec["approx_center_xz"]                       # [60.0, -440.0]
    r_inner, r_mid, r_outer = wall_spec["ring_radii_m"]               # [260.0, 420.0, 600.0]
    outer_crest_y = float(wall_spec["max_defensive_wall_height_m"])   # 265.0

    col = wb.reset_scene("zone_01_east_capital_rampart")

    # =========================================================================
    # 1. CONCENTRIC 3-RING DEFENSIVE WALL BACKDROP & TWO MOATS
    # =========================================================================
    # Outer Ring (Ring 3, R=600m) colossal backdrop arc rising to exact Y=265.0m
    # Sector 92 deg to 106 deg puts the wall squarely north of Zone 01 (X in [-105, 39], Z ~ 136..160)
    add_curved_wall_arc(
        col, "Ring3_OuterWall",
        center_xz=wall_center, radius=r_outer,
        deg_start=92.0, deg_end=106.0, segments=7,
        y_base=-24.0, crest_y=outer_crest_y - 2.6,  # +2.6m parapet/merlons reaches exact ~265.0m crest
        thickness=16.0, add_crenels=True, add_buttresses=True, mat_key="wall"
    )
    # Two colossal watchtower bastions on Ring 3 framing the northern skyline
    for idx, deg in enumerate((95.0, 103.0)):
        rad = math.radians(deg)
        tx = wall_center[0] + r_outer * math.cos(rad)
        tz = wall_center[1] + r_outer * math.sin(rad)
        wb.add_box(col, f"Ring3_ColossalBastion_{idx}",
                   (tx, 0.5 * (-24.0 + outer_crest_y), tz),
                   (22.0, outer_crest_y + 24.0, 22.0),
                   mat_key="wall", rot_y_deg=deg)
        wb.add_box(col, f"Ring3_ColossalCrown_{idx}",
                   (tx, outer_crest_y - 2.0, tz),
                   (25.0, 4.0, 25.0),
                   mat_key="roof_deco", rot_y_deg=deg)

    # Middle Ring (Ring 2, R=420m) passing right through Northern Gatehouse (0.0, 6.0, -27.0 -> deg=98.26)
    add_curved_wall_arc(
        col, "Ring2_MiddleWall",
        center_xz=wall_center, radius=r_mid,
        deg_start=88.0, deg_end=114.0, segments=13,
        y_base=-24.0, crest_y=24.0,
        thickness=7.0, gap_deg_range=(96.2, 100.3),
        add_crenels=True, add_buttresses=True, mat_key="wall"
    )

    # Outer Moat (Moat 2, between Ring 2 and Ring 3) & Inner Moat (Moat 1, between Inner Rampart & Ring 2)
    wb.add_floor(col, "Moat2_OuterBasin", -95.0, 35.0, -15.0, 125.0, top_y=-24.0, thickness=1.5, mat_key="crypt")
    wb.add_floor(col, "Moat1_InnerChannel", -95.0, 20.0, -95.0, -35.0, top_y=-26.0, thickness=1.5, mat_key="crypt")

    # =========================================================================
    # 2. NORTHERN OUTER APPROACH GATEHOUSE (east_rampart_outer_entry = [0, 6, -27])
    # =========================================================================
    ex, ey, ez = outer_entry_pos  # (0.0, 6.0, -27.0)

    # Approach Viaduct Bridge spanning Outer Moat from (9.0, 6.0, -6.0) to (0.0, 6.0, -27.0)
    viaduct_p1 = (9.0, -6.0)
    viaduct_p2 = (ex, ez)
    add_oriented_slab(col, "OuterViaduct_Deck", viaduct_p1, viaduct_p2, width=10.0, top_y=ey, thickness=1.2, mat_key="floor")
    # Viaduct support piers descending to Moat 2 floor (-24.0m)
    for idx, frac in enumerate((0.15, 0.50, 0.85)):
        px, pz = point_along(viaduct_p1, viaduct_p2, frac)
        wb.add_box(col, f"OuterViaduct_Pier_{idx}", (px, 0.5 * (-24.0 + ey - 1.2), pz),
                   (3.2, (ey - 1.2) - (-24.0), 9.6), mat_key="wall", rot_y_deg=66.8)
    # Viaduct side battlements
    vdx, vdz = viaduct_p2[0] - viaduct_p1[0], viaduct_p2[1] - viaduct_p1[1]
    vlen = math.hypot(vdx, vdz)
    vrx, vrz = -vdz / vlen, vdx / vlen
    for sign, tag in ((-1.0, "W"), (1.0, "E")):
        off = 4.65 * sign
        wb.add_battlement_parapet(
            col, f"OuterViaduct_Parapet_{tag}",
            (viaduct_p1[0] + vrx * off, viaduct_p1[1] + vrz * off),
            (viaduct_p2[0] + vrx * off, viaduct_p2[1] + vrz * off),
            floor_y=ey, wall_h=1.2, merlon_h=0.9, thickness=0.7
        )

    # Gatehouse Entry Terrace Plaza centered at (0.0, 6.0, -27.0)
    wb.add_floor(col, "Gatehouse_Plaza_Floor", ex - 10.0, ex + 10.0, ez - 9.0, ez + 8.0, top_y=ey, thickness=1.0, mat_key="floor")
    wb.add_box(col, "Gatehouse_Plaza_Foundation",
               (ex, 0.5 * (-24.0 + ey - 1.0), ez - 0.5),
               (20.0, (ey - 1.0) - (-24.0), 17.0), mat_key="wall")

    # Monumental Royal Gatehouse Archway (w=10.0m, h=16.0m per spec metrics)
    add_arch_frame(col, "Gatehouse_RoyalArch", (ex, ez + 4.0), base_y=ey,
                   clear_w=10.0, clear_h=16.0, depth=3.2, pier_w=2.5, lintel_h=4.5,
                   rot_y_deg=-8.0, mat_key="wall")

    # Twin Fortified Barbican Towers flanking the Gatehouse
    for sign, tag in ((-1.0, "W"), (1.0, "E")):
        tx = ex + sign * 11.5
        tz = ez + sign * 1.5
        wb.add_box(col, f"Gatehouse_Barbican_{tag}",
                   (tx, 0.5 * (-24.0 + 38.0), tz),
                   (9.0, 62.0, 9.0), mat_key="wall")
        wb.add_pitched_roof(col, f"Gatehouse_BarbicanRoof_{tag}",
                            (tx, 38.0, tz), 9.6, 9.6, ridge_h=6.5, axis="Z", mat_key="roof_deco")

    # =========================================================================
    # 3. COVERED APPROACH GALLERY, ASCENT STAIRCASE & ARCHED CLOISTER
    #    Connects Gatehouse (0.0, 6.0, -27.0) -> East Capital Rampart (-30.9, 7.96, -80.44)
    # =========================================================================
    gx, gy, gz = grace_pos  # (-30.9, 7.96, -80.44)
    p_start = (ex, ez)
    p_grace = (gx, gz)
    adx, adz = gx - ex, gz - ez
    alen = math.hypot(adx, adz)  # ~61.73m
    aux, auz = adx / alen, adz / alen
    arx, arz = -auz, aux  # Right perpendicular (toward NW / outer side)
    ang_approach = math.degrees(math.atan2(adz, adx))

    # Breakpoint distances along approach axis:
    # s = 0..18m : Level Covered Gatehouse Gallery (Y = 6.0m)
    # s = 18..30m: Monumental Ascent Staircase (Y = 6.0m -> 7.96m)
    # s = 30..53m: East Rampart Arched Cloister Gallery (Y = 7.96m)
    # s = 53..62m: Merges seamlessly into East Capital Rampart Bastion (Y = 7.96m)
    s1_p0 = (ex + aux * 4.0, ez + auz * 4.0)
    s1_p1 = (ex + aux * 18.0, ez + auz * 18.0)
    s2_p1 = (ex + aux * 30.0, ez + auz * 30.0)
    s3_p1 = (ex + aux * 54.0, ez + auz * 54.0)

    # Segment 3A: Covered Gatehouse Gallery (Y = 6.0m)
    add_oriented_slab(col, "ApproachGallery_Floor", s1_p0, s1_p1, width=9.6, top_y=ey, thickness=0.8, mat_key="floor")
    add_oriented_mass(col, "ApproachGallery_Base", s1_p0, s1_p1, width=9.2, y_bottom=-26.0, y_top=ey - 0.8, mat_key="wall")
    # Vaulted ceiling & colonnade piers along Segment 3A
    add_oriented_slab(col, "ApproachGallery_Roof", s1_p0, s1_p1, width=10.2, top_y=ey + 8.6, thickness=1.0, mat_key="roof_walk")
    for idx, frac in enumerate((0.1, 0.37, 0.63, 0.9)):
        px, pz = point_along(s1_p0, s1_p1, frac)
        for sign, tag in ((-1.0, "SE"), (1.0, "NW")):
            ox, oz = arx * (4.2 * sign), arz * (4.2 * sign)
            wb.add_box(col, f"ApproachGallery_Pier_{idx}_{tag}",
                       (px + ox, ey + 3.8, pz + oz),
                       (1.2, 7.6, 1.2), mat_key="wall", rot_y_deg=ang_approach)
    # Low balustrades between piers
    for sign, tag in ((-1.0, "SE"), (1.0, "NW")):
        off = 4.35 * sign
        wb.add_wall_segment(col, f"ApproachGallery_Balustrade_{tag}",
                            (s1_p0[0] + arx * off, s1_p0[1] + arz * off),
                            (s1_p1[0] + arx * off, s1_p1[1] + arz * off),
                            ey, 1.15, thickness=0.55, mat_key="wall")

    # Segment 3B: Ceremonial Ascent Staircase (Y = 6.0m -> 7.96m)
    wb.add_stairs(col, "Approach_GrandStair",
                  (s1_p1[0], ey, s1_p1[1]),
                  (s2_p1[0], gy, s2_p1[1]),
                  width=8.6, step_h=0.245, mat_key="stairs", add_rails=True)
    add_oriented_mass(col, "Approach_GrandStair_Base", s1_p1, s2_p1, width=9.2, y_bottom=-26.0, y_top=ey - 0.2, mat_key="wall")

    # Segment 3C: East Rampart Arched Cloister Gallery (Y = 7.96m)
    add_oriented_slab(col, "RampartCloister_Floor", s2_p1, s3_p1, width=10.0, top_y=gy, thickness=0.8, mat_key="floor")
    add_oriented_mass(col, "RampartCloister_Base", s2_p1, s3_p1, width=9.6, y_bottom=-26.0, y_top=gy - 0.8, mat_key="wall")
    # Arched colonnade bays & upper gallery cornice along Cloister
    for idx in range(5):
        frac = (idx + 0.5) / 5.0
        px, pz = point_along(s2_p1, s3_p1, frac)
        add_arch_frame(col, f"RampartCloister_Arch_{idx}", (px, pz), base_y=gy,
                       clear_w=7.6, clear_h=7.2, depth=1.1, pier_w=1.2, lintel_h=1.6,
                       rot_y_deg=ang_approach + 90.0, mat_key="wall")
    # Roof over cloister & crenellated battlements on NW outer side
    add_oriented_slab(col, "RampartCloister_Roof", s2_p1, s3_p1, width=10.4, top_y=gy + 9.4, thickness=0.8, mat_key="roof_walk")
    for sign, tag in ((-1.0, "SE"), (1.0, "NW")):
        off = 4.65 * sign
        p_a = (s2_p1[0] + arx * off, s2_p1[1] + arz * off)
        p_b = (s3_p1[0] + arx * off, s3_p1[1] + arz * off)
        if sign > 0:  # NW outer defensive flank
            wb.add_battlement_parapet(col, f"RampartCloister_Battlement_{tag}", p_a, p_b,
                                      floor_y=gy + 9.4, wall_h=1.3, merlon_h=1.0, thickness=0.7)
            wb.add_wall_segment(col, f"RampartCloister_OuterWall_{tag}", p_a, p_b, gy, 3.2, thickness=0.7, mat_key="wall")
        else:         # SE city-overlook balustrade
            wb.add_wall_segment(col, f"RampartCloister_OverlookRail_{tag}", p_a, p_b, gy, 1.15, thickness=0.55, mat_key="wall")

    # =========================================================================
    # 4. EAST CAPITAL RAMPART BASTION & GRACE HALL ([-30.9, 7.96, -80.44])
    # =========================================================================
    # Main walkable bastion floor slab at exact Y = 7.96m
    wb.add_floor(col, "EastRampart_Bastion_Floor", gx - 10.5, gx + 10.5, gz - 10.0, gz + 10.5,
                 top_y=gy, thickness=0.9, mat_key="floor")
    wb.add_box(col, "EastRampart_Bastion_Mass",
               (gx, 0.5 * (-28.0 + gy - 0.9), gz + 0.25),
               (21.0, (gy - 0.9) - (-28.0), 20.5), mat_key="wall")

    # Exact Site of Grace pedestal & golden beacon at [-30.9, 7.96, -80.44]
    wb.add_cylinder(col, "Grace_east_capital_rampart_plinth", (gx, gy - 0.05, gz), 2.2, 0.14, segments=16, mat_key="boss")
    wb.add_grace_marker(col, "east_capital_rampart", (gx, gy, gz))

    # Vaulted Grace Hall Pavilion (4 corner piers + vaulted canopy + pitched golden spire)
    # Open on NE (from cloister), SW (to Oracle Envoy Promenade), and SE (city overlook)
    pier_offsets = [(-7.5, -7.5), (7.5, -7.5), (-7.5, 7.5), (7.5, 7.5)]
    for idx, (ox, oz) in enumerate(pier_offsets):
        wb.add_box(col, f"EastRampart_PavilionPier_{idx}",
                   (gx + ox, gy + 5.0, gz + oz), (2.2, 10.0, 2.2), mat_key="wall")
    # Arch lintels connecting the 4 piers (high clearance = 8.2m)
    wb.add_wall_segment(col, "EastRampart_Lintel_N", (gx - 7.5, gz + 7.5), (gx + 7.5, gz + 7.5), gy + 8.2, 2.2, thickness=1.8, mat_key="wall")
    wb.add_wall_segment(col, "EastRampart_Lintel_S", (gx - 7.5, gz - 7.5), (gx + 7.5, gz - 7.5), gy + 8.2, 2.2, thickness=1.8, mat_key="wall")
    wb.add_wall_segment(col, "EastRampart_Lintel_W", (gx - 7.5, gz - 7.5), (gx - 7.5, gz + 7.5), gy + 8.2, 2.2, thickness=1.8, mat_key="wall")
    wb.add_wall_segment(col, "EastRampart_Lintel_E", (gx + 7.5, gz - 7.5), (gx + 7.5, gz + 7.5), gy + 8.2, 2.2, thickness=1.8, mat_key="wall")
    wb.add_floor(col, "EastRampart_Pavilion_Ceiling", gx - 8.8, gx + 8.8, gz - 8.8, gz + 8.8,
                 top_y=gy + 11.0, thickness=0.8, mat_key="roof_walk")
    wb.add_pitched_roof(col, "EastRampart_Pavilion_Roof", (gx, gy + 11.0, gz), 17.6, 17.6, ridge_h=7.5, axis="Z", mat_key="roof_deco")

    # Outer NW defensive battlements & SE panoramic overlook balcony rail
    wb.add_battlement_parapet(col, "EastRampart_OuterParapet_NW", (gx - 10.2, gz + 10.2), (gx - 10.2, gz - 2.0),
                              floor_y=gy, wall_h=1.3, merlon_h=1.0, thickness=0.8)
    wb.add_wall_segment(col, "EastRampart_OverlookBalcony_SE", (gx + 10.0, gz - 9.6), (gx - 2.0, gz - 9.6),
                        gy, 1.1, thickness=0.6, mat_key="wall")
    wb.add_wall_segment(col, "EastRampart_OverlookBalcony_E", (gx + 10.0, gz + 2.0), (gx + 10.0, gz - 9.6),
                        gy, 1.1, thickness=0.6, mat_key="wall")

    # =========================================================================
    # 5. ORACLE ENVOY PROMENADE & INNER DEFENSIVE WALL BATTLEMENTS
    #    Runs SW from East Capital Rampart (-36.0, 7.96, -85.0) -> Mid-Bastion (-65.5, 3.0, -109.0)
    # =========================================================================
    prom_start = (-36.0, -85.0)
    prom_step_start = (-52.0, -98.0)
    prom_step_end = (-62.0, -106.0)
    prom_mid_y = 3.0

    pdx, pdz = prom_step_start[0] - prom_start[0], prom_step_start[1] - prom_start[1]
    plen = math.hypot(pdx, pdz)
    pux, puz = pdx / plen, pdz / plen
    prx, prz = -puz, pux  # Right perp = NW (outer defensive side); -Right = SE (city overlook side)
    ang_prom = math.degrees(math.atan2(pdz, pdx))

    # 5A. Upper Oracle Envoy Promenade (Y = 7.96m)
    add_oriented_slab(col, "OraclePromenade_UpperFloor", prom_start, prom_step_start, width=8.6, top_y=gy, thickness=0.8, mat_key="floor")
    add_oriented_mass(col, "OraclePromenade_InnerWallCurtain", prom_start, prom_step_start, width=8.2, y_bottom=-28.0, y_top=gy - 0.8, mat_key="wall")

    # NW (outer) tall crenellated defensive battlements
    off_nw = 4.0
    wb.add_battlement_parapet(
        col, "OraclePromenade_Battlement_NW",
        (prom_start[0] + prx * off_nw, prom_start[1] + prz * off_nw),
        (prom_step_start[0] + prx * off_nw, prom_step_start[1] + prz * off_nw),
        floor_y=gy, wall_h=1.4, merlon_h=1.0, thickness=0.75
    )
    # SE (city-facing) low parapet + 3 Oracle Envoy overlook turrets/pedestals
    off_se = -4.0
    wb.add_wall_segment(
        col, "OraclePromenade_Parapet_SE",
        (prom_start[0] + prx * off_se, prom_start[1] + prz * off_se),
        (prom_step_start[0] + prx * off_se, prom_step_start[1] + prz * off_se),
        gy, 1.05, thickness=0.55, mat_key="wall"
    )
    for idx, frac in enumerate((0.2, 0.5, 0.8)):
        px, pz = point_along(prom_start, prom_step_start, frac)
        # Projecting SE turret alcove
        tx, tz = px + prx * (-4.8), pz + prz * (-4.8)
        wb.add_cylinder(col, f"OraclePromenade_EnvoyAlcove_{idx}", (tx, 0.5 * (-28.0 + gy), tz),
                        1.8, gy - (-28.0), segments=12, mat_key="wall")
        wb.add_cylinder(col, f"OraclePromenade_EnvoyFloor_{idx}", (tx, gy - 0.15, tz),
                        1.75, 0.3, segments=12, mat_key="floor")
        # Outer NW buttress pier
        bx, bz = px + prx * 4.7, pz + prz * 4.7
        wb.add_box(col, f"OraclePromenade_Buttress_{idx}", (bx, 0.5 * (-28.0 + gy + 1.5), bz),
                   (2.0, (gy + 1.5) - (-28.0), 2.0), mat_key="wall", rot_y_deg=ang_prom)

    # 5B. Promenade Stepped Descent Staircase (Y = 7.96m -> 3.0m)
    wb.add_stairs(col, "OraclePromenade_DescentStair",
                  (prom_step_start[0], gy, prom_step_start[1]),
                  (prom_step_end[0], prom_mid_y, prom_step_end[1]),
                  width=7.2, step_h=0.25, mat_key="stairs", add_rails=True)
    add_oriented_mass(col, "OraclePromenade_StairBase", prom_step_start, prom_step_end,
                      width=8.0, y_bottom=-28.0, y_top=prom_mid_y - 0.2, mat_key="wall")

    # 5C. Mid-Promenade Bastion & Giant Envoy Terrace (Y = 3.0m)
    # Spans x in [-69.5, -58.5], z in [-115.5, -102.5] -> connects flush to Spiral Tower East entry at x = -67.5
    wb.add_floor(col, "MidBastion_Floor", -69.5, -58.5, -115.5, -102.5, top_y=prom_mid_y, thickness=0.9, mat_key="floor")
    wb.add_box(col, "MidBastion_Mass", (-64.0, 0.5 * (-28.0 + prom_mid_y - 0.9), -109.0),
               (11.0, (prom_mid_y - 0.9) - (-28.0), 13.0), mat_key="wall")
    # Giant Oracle Envoy circular ceremonial dais
    wb.add_cylinder(col, "MidBastion_GiantEnvoyDais", (-64.0, prom_mid_y + 0.12, -108.5), 2.4, 0.24, segments=16, mat_key="boss")
    # Crenellated outer battlements along N and SE edges of Mid-Bastion
    wb.add_battlement_parapet(col, "MidBastion_Parapet_N", (-67.5, -102.8), (-58.8, -102.8),
                              floor_y=prom_mid_y, wall_h=1.3, merlon_h=0.95, thickness=0.7)
    wb.add_wall_segment(col, "MidBastion_Parapet_S", (-67.5, -115.2), (-58.8, -115.2),
                        prom_mid_y, 1.1, thickness=0.6, mat_key="wall")

    # =========================================================================
    # 6. SPIRAL STONE DESCENT TOWER (Interior Lift + 3-Flight Wrap-Around Stair)
    #    Center: (-76.0, *, -118.0), descends Y = 3.0m -> Y = -12.0m
    # =========================================================================
    tx_min, tx_max = -85.5, -66.5   # 19.0m exterior width
    tz_min, tz_max = -127.5, -108.5 # 19.0m exterior depth
    ix_min, ix_max = -84.2, -67.8   # 16.4m interior width
    iz_min, iz_max = -126.2, -109.8 # 16.4m interior depth
    tower_base_y = -12.0            # Exact match to portal P_01_02 elevation!
    tower_top_y = 18.0
    wall_t = 1.3

    # Solid foundation plinth below lower chamber
    wb.add_box(col, "SpiralTower_Foundation",
               (-76.0, 0.5 * (-28.0 + tower_base_y - 0.8), -118.0),
               (19.0, (tower_base_y - 0.8) - (-28.0), 19.0), mat_key="wall")

    # Lower Chamber Walkable Floor (exact top_y = -12.0m)
    wb.add_floor(col, "SpiralTower_LowerFloor", tx_min, tx_max, tz_min, tz_max,
                 top_y=tower_base_y, thickness=0.8, mat_key="floor")

    # Tower Exterior Walls:
    # North Wall (solid)
    wb.add_wall_segment(col, "SpiralTower_Wall_N", (tx_min, tz_max - wall_t * 0.5), (tx_max, tz_max - wall_t * 0.5),
                        tower_base_y, tower_top_y - tower_base_y, thickness=wall_t, mat_key="wall")
    # East Wall: solid below Y=3.0m; upper entry doorway (w=4.6m, h=6.0m) at Y=3.0m connecting Mid-Bastion
    wb.add_wall_segment(col, "SpiralTower_Wall_E_Lower", (tx_max - wall_t * 0.5, tz_min), (tx_max - wall_t * 0.5, tz_max),
                        tower_base_y, prom_mid_y - tower_base_y, thickness=wall_t, mat_key="wall")
    wb.add_wall_with_door(col, "SpiralTower_Wall_E_Upper",
                          (tx_max - wall_t * 0.5, tz_min), (tx_max - wall_t * 0.5, tz_max),
                          y_bottom=prom_mid_y, height=tower_top_y - prom_mid_y,
                          door_w=4.8, door_h=6.0, door_offset_frac=0.76, thickness=wall_t, mat_key="wall")
    # West Wall: open wide exit archway in SW corner (z in [-127.5, -120.5], y in [-12.0, -3.6])
    wb.add_wall_segment(col, "SpiralTower_Wall_W_North", (tx_min + wall_t * 0.5, -120.5), (tx_min + wall_t * 0.5, tz_max),
                        tower_base_y, tower_top_y - tower_base_y, thickness=wall_t, mat_key="wall")
    wb.add_wall_segment(col, "SpiralTower_Wall_W_Lintel", (tx_min + wall_t * 0.5, tz_min), (tx_min + wall_t * 0.5, -120.5),
                        -3.6, tower_top_y - (-3.6), thickness=wall_t, mat_key="wall")
    # South Wall: open wide exit archway in SW corner (x in [-85.5, -79.0], y in [-12.0, -3.6])
    wb.add_wall_segment(col, "SpiralTower_Wall_S_East", (-79.0, tz_min + wall_t * 0.5), (tx_max, tz_min + wall_t * 0.5),
                        tower_base_y, tower_top_y - tower_base_y, thickness=wall_t, mat_key="wall")
    wb.add_wall_segment(col, "SpiralTower_Wall_S_Lintel", (tx_min, tz_min + wall_t * 0.5), (-79.0, tz_min + wall_t * 0.5),
                        -3.6, tower_top_y - (-3.6), thickness=wall_t, mat_key="wall")

    # Tower Roof, Battlements & Spire Cap
    wb.add_floor(col, "SpiralTower_RoofDeck", tx_min - 0.4, tx_max + 0.4, tz_min - 0.4, tz_max + 0.4,
                 top_y=tower_top_y + 0.8, thickness=0.8, mat_key="roof_walk")
    wb.add_battlement_parapet(col, "SpiralTower_Parapet_N", (tx_min, tz_max), (tx_max, tz_max), tower_top_y + 0.8)
    wb.add_battlement_parapet(col, "SpiralTower_Parapet_S", (tx_min, tz_min), (tx_max, tz_min), tower_top_y + 0.8)
    wb.add_battlement_parapet(col, "SpiralTower_Parapet_W", (tx_min, tz_min), (tx_min, tz_max), tower_top_y + 0.8)
    wb.add_battlement_parapet(col, "SpiralTower_Parapet_E", (tx_max, tz_min), (tx_max, tz_max), tower_top_y + 0.8)
    wb.add_pitched_roof(col, "SpiralTower_SpireCap", (-76.0, tower_top_y + 0.8, -118.0),
                        14.0, 14.0, ridge_h=8.0, axis="Z", mat_key="roof_deco")

    # Central Interior Counterweight Lift Shaft (X in [-78.0, -74.0], Z in [-120.0, -116.0])
    lift_cx, lift_cz = -76.0, -118.0
    for dx_s, dz_s, tag in ((-1.9, -1.9, "SW"), (1.9, -1.9, "SE"), (-1.9, 1.9, "NW"), (1.9, 1.9, "NE")):
        wb.add_box(col, f"SpiralTower_LiftColumn_{tag}",
                   (lift_cx + dx_s, 0.5 * (tower_base_y + tower_top_y), lift_cz + dz_s),
                   (0.55, tower_top_y - tower_base_y, 0.55), mat_key="wall")
    # Lift platform docked flush at lower level (-12.0m) + interactive counterweight visual cue
    wb.add_floor(col, "SpiralTower_LiftPlatform_Lower",
                 lift_cx - 1.65, lift_cx + 1.65, lift_cz - 1.65, lift_cz + 1.65,
                 top_y=tower_base_y + 0.08, thickness=0.35, mat_key="interactive")
    # Upper lift access bridge from NE upper landing (Y = 3.0m)
    wb.add_floor(col, "SpiralTower_LiftUpperBridge",
                 lift_cx + 1.8, -67.8, lift_cz - 1.5, lift_cz + 1.5,
                 top_y=prom_mid_y, thickness=0.5, mat_key="floor")
    wb.add_box(col, "SpiralTower_LiftMechanismTop",
               (lift_cx, tower_top_y - 1.2, lift_cz), (4.2, 1.0, 4.2), mat_key="interactive")

    # Interior 3-Flight Wrap-Around Stone Staircase (Y = 3.0m -> -12.0m)
    # Upper Entry Landing (NE corner, top_y = 3.0m) — flush with Mid-Bastion East doorway!
    wb.add_floor(col, "SpiralTower_Landing_UpperNE", -73.0, -67.8, -116.5, -109.8,
                 top_y=prom_mid_y, thickness=0.6, mat_key="floor")
    # Flight 1 along North wall (E -> W: Y = 3.0 -> -2.0)
    wb.add_stairs(col, "SpiralTower_Stair_Flight1",
                  (-73.0, prom_mid_y, -111.7), (-80.8, -2.0, -111.7),
                  width=3.2, step_h=0.25, mat_key="stairs", add_rails=True)
    # Mid-Landing 1 (NW corner, top_y = -2.0m)
    wb.add_floor(col, "SpiralTower_Landing_MidNW", ix_min, -80.8, -114.5, -109.8,
                 top_y=-2.0, thickness=0.6, mat_key="floor")
    # Flight 2 along West wall (N -> S: Y = -2.0 -> -7.0)
    wb.add_stairs(col, "SpiralTower_Stair_Flight2",
                  (-82.5, -2.0, -114.5), (-82.5, -7.0, -121.8),
                  width=3.2, step_h=0.25, mat_key="stairs", add_rails=True)
    # Mid-Landing 2 (SW interior alcove, top_y = -7.0m — 5.0m headroom above lower floor)
    wb.add_floor(col, "SpiralTower_Landing_MidSW", ix_min, -80.4, -126.2, -121.8,
                 top_y=-7.0, thickness=0.6, mat_key="floor")
    # Flight 3 along South wall (W -> E: Y = -7.0 -> -12.0)
    wb.add_stairs(col, "SpiralTower_Stair_Flight3",
                  (-80.4, -7.0, -124.2), (-72.6, tower_base_y, -124.2),
                  width=3.2, step_h=0.25, mat_key="stairs", add_rails=True)

    # =========================================================================
    # 7. SHARED PORTAL: P_01_02_rampart_rooftop_arch ([-88.0, -12.0, -128.0])
    #    Flush walkable floor slab at exact dy=0.00m (top_y = -12.0m)
    #    Unobstructed doorway/archway opening (w >= 6.0m, h >= 8.0m)
    # =========================================================================
    px, py, pz = portal_pos  # (-88.0, -12.0, -128.0)

    # Flush Portal Walkable Terrace Slab connecting Spiral Tower SW exit through portal to Zone 02
    wb.add_floor(col, "Portal_P_01_02_WalkableFloor",
                 px - 6.5, -79.0, pz - 6.5, -120.5,
                 top_y=py, thickness=0.8, mat_key="floor")
    # Solid masonry support pier beneath Portal Terrace down to -28.0m
    wb.add_box(col, "Portal_P_01_02_SupportMass",
               (0.5 * ((px - 6.5) + (-79.0)), 0.5 * (-28.0 + py - 0.8), 0.5 * ((pz - 6.5) + (-120.5))),
               ((-79.0) - (px - 6.5), (py - 0.8) - (-28.0), (-120.5) - (pz - 6.5)),
               mat_key="wall")

    # Monumental Portal Archway centered exactly at (-88.0, -12.0, -128.0)
    # Oriented perpendicular to the SW travel vector (-45 deg -> rot_y_deg = -45.0 so piers sit NW/SE
    # and the clear walk-through runs unobstructed NE <-> SW).
    add_arch_frame(col, "Portal_P_01_02_Arch",
                   center_xz=(px, pz), base_y=py,
                   clear_w=portal_w + 0.4,   # 6.4m clear width (>= 6.0m spec)
                   clear_h=portal_h + 0.2,   # 8.2m clear height (>= 8.0m spec)
                   depth=1.8, pier_w=1.6, lintel_h=2.4,
                   rot_y_deg=-45.0, mat_key="wall", add_corbels=False)

    # Flanking low parapet wings along the portal terrace sides (outside the 6.4m clear opening)
    wb.add_wall_segment(col, "Portal_P_01_02_WingRail_NW", (-94.2, -124.5), (-85.5, -120.8),
                        py, 1.15, thickness=0.6, mat_key="wall")
    wb.add_wall_segment(col, "Portal_P_01_02_WingRail_SE", (-84.5, -134.2), (-79.2, -127.5),
                        py, 1.15, thickness=0.6, mat_key="wall")

    # =========================================================================
    # 8. EXPORT ZONE 01 (.glb, .blend, _manifest.json)
    # =========================================================================
    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "leyndell")
    portals_verified = [
        {
            "id": "P_01_02_rampart_rooftop_arch",
            "pos": portal_pos,
            "w": portal_w,
            "h": portal_h,
            "floor_top_y": py,
            "dy": 0.0,
            "clear_w": portal_w + 0.4,
            "clear_h": portal_h + 0.2,
            "unobstructed": True,
        }
    ]
    manifest = wb.export_zone("zone_01", out_dir, portals_verified=portals_verified, runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "leyndell"))
    print(f"[ZONE 01 VERIFIED] Grace east_capital_rampart at {grace_pos}, Portal P_01_02 at {portal_pos} (dy=0.00m)")
    return manifest


if __name__ == "__main__":
    build_zone_01()
