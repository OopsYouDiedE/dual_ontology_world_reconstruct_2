"""
Zone 07 Builder: Stormveil Castle (m10_00_00_00) — v2 Spec
Main Gate Steep Ballista Avenue, Gateside Side Ramp Branch &
Multi-Tiered Central Exile Courtyard (Training Grounds).

All coordinates in Elden Ring meters: (X=East, Y=Up, Z=North).
"""
import os
import sys
import math
import bpy
from mathutils import Vector

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def _lerp(a, b, t):
    return a + (b - a) * t


def _add_ballista(col, name, pos_er, yaw_deg):
    """Build a readable whitebox heavy ballista emplacement (timber frame + interactive bow/bolt)."""
    x, y, z = pos_er
    # Base carriage & swivel pedestal
    wb.add_box(col, f"{name}_base", (x, y + 0.35, z), (1.8, 0.7, 2.2), mat_key="wood", rot_y_deg=yaw_deg)
    # Tilted rail/trough
    wb.add_box(col, f"{name}_rail", (x, y + 1.05, z), (0.45, 0.35, 2.6), mat_key="wood", rot_y_deg=yaw_deg)
    # Crossbow prod arms (interactive accent so emplacements read clearly)
    wb.add_box(col, f"{name}_arms", (x, y + 1.15, z), (2.6, 0.28, 0.32), mat_key="interactive", rot_y_deg=yaw_deg)
    # Side wheels
    rad = math.radians(yaw_deg)
    rx, rz = math.cos(rad), math.sin(rad)
    for sign, tag in ((-1, "L"), (1, "R")):
        wx = x + rx * 0.95 * sign
        wz = z + rz * 0.95 * sign
        wb.add_box(col, f"{name}_wheel_{tag}", (wx, y + 0.45, wz), (0.2, 0.9, 0.9), mat_key="wood", rot_y_deg=yaw_deg)


def _add_barricade_unit(col, name, pos_er, yaw_deg, length=3.2, height=1.6, with_crates=True):
    """Build a timber/stone tactical barricade unit with angled shield wall and optional crates."""
    x, y, z = pos_er
    wb.add_box(col, f"{name}_wall", (x, y + height * 0.5, z), (length, height, 0.45), mat_key="wood", rot_y_deg=yaw_deg)
    # Low stone footing
    wb.add_box(col, f"{name}_foot", (x, y + 0.25, z), (length + 0.2, 0.5, 0.75), mat_key="wall", rot_y_deg=yaw_deg)
    if with_crates:
        rad = math.radians(yaw_deg)
        nx, nz = -math.sin(rad), math.cos(rad)
        wb.add_box(col, f"{name}_crate1", (x + nx * 0.9, y + 0.45, z + nz * 0.9),
                   (0.9, 0.9, 0.9), mat_key="wood", rot_y_deg=yaw_deg + 12.0)
        wb.add_box(col, f"{name}_crate2", (x + nx * 1.1 + math.cos(rad) * 0.9, y + 0.35, z + nz * 1.1 + math.sin(rad) * 0.9),
                   (0.7, 0.7, 0.7), mat_key="wood", rot_y_deg=yaw_deg - 8.0)


def _add_sniper_platform(col, name, x_min, x_max, z_min, z_max, ground_y, deck_h=3.5, ladder_side="W"):
    """Build a raised wooden sniper platform (+deck_h above ground_y) with posts, railings, and ladder."""
    deck_y = ground_y + deck_h
    cx = 0.5 * (x_min + x_max)
    cz = 0.5 * (z_min + z_max)
    sz = z_max - z_min

    wb.add_floor(col, f"{name}_deck", x_min, x_max, z_min, z_max, deck_y, thickness=0.35, mat_key="wood")

    xs = [x_min + 0.35, x_max - 0.35]
    zs = [z_min + 0.35, cz, z_max - 0.35] if sz > 8.0 else [z_min + 0.35, z_max - 0.35]
    for i, px in enumerate(xs):
        for j, pz in enumerate(zs):
            wb.add_box(col, f"{name}_post_{i}_{j}", (px, ground_y + deck_h * 0.5, pz),
                       (0.35, deck_h, 0.35), mat_key="wood")

    rail_h = 1.15
    rail_t = 0.22
    if ladder_side != "S":
        wb.add_wall_segment(col, f"{name}_rail_S", (x_min, z_min), (x_max, z_min), deck_y, rail_h, rail_t, mat_key="wood")
    if ladder_side != "N":
        wb.add_wall_segment(col, f"{name}_rail_N", (x_min, z_max), (x_max, z_max), deck_y, rail_h, rail_t, mat_key="wood")
    if ladder_side != "W":
        wb.add_wall_segment(col, f"{name}_rail_W", (x_min, z_min), (x_min, z_max), deck_y, rail_h, rail_t, mat_key="wood")
    if ladder_side != "E":
        wb.add_wall_segment(col, f"{name}_rail_E", (x_max, z_min), (x_max, z_max), deck_y, rail_h, rail_t, mat_key="wood")

    if ladder_side == "E":
        wb.add_ladder(col, f"{name}_ladder", (x_max + 0.2, ground_y, cz), deck_h + 0.3, width=0.95, facing_deg=90.0)
    elif ladder_side == "W":
        wb.add_ladder(col, f"{name}_ladder", (x_min - 0.2, ground_y, cz), deck_h + 0.3, width=0.95, facing_deg=90.0)
    elif ladder_side == "N":
        wb.add_ladder(col, f"{name}_ladder", (cx, ground_y, z_max + 0.2), deck_h + 0.3, width=0.95, facing_deg=0.0)
    else:
        wb.add_ladder(col, f"{name}_ladder", (cx, ground_y, z_min - 0.2), deck_h + 0.3, width=0.95, facing_deg=0.0)


def build_gateside_side_ramp(col):
    """
    CRITICAL TOPOLOGY FIX (v2):
    Clean 2-flight stone side ramp/branch off the lower Ballista Avenue
    (just past P_02_07_main_gate_inner (-115.0, 22.0, 32.0)) ascending smoothly
    to P_02_07_gateside_to_avenue (-120.6, 30.04, 24.0) so players entering via
    the Main Gate can reach Gateside Chamber cleanly.
    """
    # 1. Lower Junction Apron flush with Ballista Avenue entry apron (Y=22.0)
    wb.add_floor(col, "GatesideBranch_JunctionPad", -125.0, -120.5, 30.5, 35.5, 22.0, thickness=1.2, mat_key="floor")
    wb.add_box(col, "GatesideBranch_JunctionSub", (-122.75, 18.0, 33.0), (5.0, 6.8, 5.4), mat_key="cliff")

    # 2. Flight 1: Lower Stone Ramp + Integrated Stairs climbing West (Y=22.0 -> 26.2)
    #    Horizontal run = 9.5m, rise = 4.2m (~23.8 deg, smooth and walkable)
    wb.add_ramp(col, "GatesideBranch_Flight1_Ramp",
                (-123.5, 22.0, 33.0), (-133.0, 26.2, 33.0),
                width=4.4, thickness=1.0, mat_key="floor")
    wb.add_stairs(col, "GatesideBranch_Flight1_Stairs",
                  (-123.8, 22.0, 33.0), (-132.8, 26.2, 33.0),
                  width=3.6, step_h=0.25, mat_key="stairs", add_rails=True)
    wb.add_box(col, "GatesideBranch_Flight1_Sub", (-128.25, 20.5, 33.0), (10.0, 7.0, 4.6), mat_key="cliff")

    # 3. Mid-Terrace Switchback Landing (Y=26.2)
    wb.add_floor(col, "GatesideBranch_MidLanding", -136.8, -132.0, 27.2, 35.4, 26.2, thickness=1.0, mat_key="floor")
    wb.add_box(col, "GatesideBranch_MidLanding_Sub", (-134.4, 21.0, 31.3), (5.2, 9.4, 8.6), mat_key="cliff")
    # Parapets along outer W and N edges of mid-landing
    wb.add_battlement_parapet(col, "GatesideBranch_MidBat_W", (-136.5, 27.2), (-136.5, 35.4), 26.2, wall_h=1.1, merlon_h=0.7, thickness=0.6)
    wb.add_battlement_parapet(col, "GatesideBranch_MidBat_N", (-136.5, 35.1), (-132.0, 35.1), 26.2, wall_h=1.1, merlon_h=0.7, thickness=0.6)

    # 4. Flight 2: Upper Stone Ramp + Integrated Stairs climbing ESE (Y=26.2 -> 30.04)
    #    From (-132.5, 26.2, 29.8) to (-123.2, 30.04, 26.8): horiz = 9.77m, rise = 3.84m (~21.4 deg)
    wb.add_ramp(col, "GatesideBranch_Flight2_Ramp",
                (-132.5, 26.2, 29.8), (-123.0, 30.04, 26.8),
                width=4.4, thickness=1.0, mat_key="floor")
    wb.add_stairs(col, "GatesideBranch_Flight2_Stairs",
                  (-132.2, 26.2, 29.8), (-123.3, 30.04, 26.8),
                  width=3.6, step_h=0.25, mat_key="stairs", add_rails=True)
    wb.add_box(col, "GatesideBranch_Flight2_Sub", (-127.8, 23.0, 28.3), (10.2, 9.0, 4.6), mat_key="cliff", rot_y_deg=-17.9)

    # 5. Upper Portal Landing flush at exact P_02_07_gateside_to_avenue (-120.6, 30.04, 24.0)
    #    Spans X=-123.8..-117.4, Z=21.8..29.2 at top_y = 30.04 (flush with Gateside North Overlook at Z=22.0)
    wb.add_floor(col, "P_02_07_Gateside_Landing", -123.8, -117.4, 21.8, 29.2, 30.04, thickness=1.0, mat_key="floor")
    # Support piers beneath the upper landing
    for px, pz, tag in ((-123.2, 28.5, "NW"), (-118.0, 28.5, "NE"), (-123.2, 22.5, "SW"), (-118.0, 22.5, "SE")):
        wb.add_box(col, f"GatesideBranch_Pier_{tag}", (px, 25.0, pz), (1.1, 8.2, 1.1), mat_key="wall")

    # 6. Portal Archway Frame right at P_02_07_gateside_to_avenue (-120.6, 30.04, 24.0), w=4.0, h=4.5
    wb.add_wall_with_door(col, "P_02_07_Gateside_Arch", (-123.6, 24.0), (-117.6, 24.0),
                          y_bottom=30.04, height=6.2, door_w=4.0, door_h=4.5,
                          door_offset_frac=0.5, thickness=0.9, mat_key="wall")
    # Flush interactive threshold strip (top surface exactly at Y=30.04)
    wb.add_floor(col, "P_02_07_Gateside_Threshold", -122.5, -118.7, 23.5, 24.5, 30.04, thickness=0.14, mat_key="interactive")
    # Guard parapet on East and North edges of upper landing
    wb.add_wall_segment(col, "GatesideBranch_UpperParapet_E", (-117.6, 24.0), (-117.6, 29.2), 30.04, 1.3, thickness=0.6, mat_key="wall")
    wb.add_wall_segment(col, "GatesideBranch_UpperParapet_N", (-123.2, 29.0), (-117.6, 29.0), 30.04, 1.3, thickness=0.6, mat_key="wall")


def build_ballista_avenue(col):
    """
    1. Main Gate Steep Ballista Avenue:
       Runs from P_02_07_main_gate_inner (-115.0, 22.0, 32.0) climbing steeply NW
       to the South Gate of the Central Courtyard (-175.0, 68.0, 195.0).
       4 connected broad stone avenue segments (width=14.0m), wide stepped ramps + stairs,
       3 defensive barricade lines with ballista emplacements, flanking 16m-high fortified
       curtain walls (with an open archway on the lower West flank to Gateside Chamber),
       and an arched inner gatehouse at (-175, 68.0, 195).
    """
    p_start = (-115.0, 22.0, 32.0)
    p_end = (-175.0, 68.0, 195.0)

    dx = p_end[0] - p_start[0]  # -60.0
    dy = p_end[1] - p_start[1]  # +46.0
    dz = p_end[2] - p_start[2]  # +163.0
    horiz_total = math.hypot(dx, dz)  # 173.692m

    ux, uz = dx / horiz_total, dz / horiz_total
    rx, rz = uz, -ux  # (+0.9384, +0.3454)
    heading_deg = math.degrees(math.atan2(dz, dx))      # ~110.21 deg (along avenue)
    across_deg = math.degrees(math.atan2(rz, rx))       # ~20.21 deg (perpendicular across avenue)

    avenue_w = 14.0
    wall_offset = avenue_w * 0.5 + 1.0  # center of 2.2m thick curtain walls at +/- 8.0m
    curtain_h = 16.0

    def pt_at(s_dist, y_elev, lat=0.0):
        return (
            p_start[0] + ux * s_dist + rx * lat,
            y_elev,
            p_start[2] + uz * s_dist + rz * lat,
        )

    # --- Entry Portal Frame at P_02_07_main_gate_inner (-115.0, 22.0, 32.0), w=8.0, h=12.0 ---
    # Level entry apron spanning s = -2.0m to +6.0m with exact top surface at Y=22.0
    apron_c = pt_at(2.0, 22.0 - 0.6)
    wb.add_box(col, "Ave_Entry_Apron", apron_c, (8.0, 1.2, avenue_w), mat_key="floor", rot_y_deg=heading_deg)
    wb.add_box(col, "Ave_Entry_Sub", pt_at(2.0, 17.4), (9.0, 8.0, avenue_w + 4.0), mat_key="cliff", rot_y_deg=heading_deg)

    # Portal wall across s = 0.0 with 8.0m x 12.0m opening
    p_gate_L = (p_start[0] - rx * (wall_offset + 1.0), p_start[2] - rz * (wall_offset + 1.0))
    p_gate_R = (p_start[0] + rx * (wall_offset + 1.0), p_start[2] + rz * (wall_offset + 1.0))
    wb.add_wall_with_door(col, "P_02_07_MainGate_InnerFrame", p_gate_L, p_gate_R,
                          y_bottom=22.0, height=18.0, door_w=8.0, door_h=12.0,
                          door_offset_frac=0.5, thickness=2.4, mat_key="wall")
    wb.add_box(col, "P_02_07_Portcullis", (p_start[0], 22.0 + 11.4, p_start[2]),
               (7.8, 1.0, 0.5), mat_key="interactive", rot_y_deg=across_deg)

    # --- 4 Connected Broad Stone Avenue Segments ---
    seg_s = [0.0, horiz_total * 0.25, horiz_total * 0.50, horiz_total * 0.75, horiz_total]
    seg_y = [22.0, 33.5, 45.0, 56.5, 68.0]
    landing_len = 8.0

    for i in range(4):
        s0 = seg_s[i] + (landing_len * 0.5 if i > 0 else 4.0)
        s1 = seg_s[i + 1] - (landing_len * 0.5 if i < 3 else 4.0)
        y0 = seg_y[i]
        y1 = seg_y[i + 1]

        r_start = pt_at(s0 - 0.8, y0)
        r_end = pt_at(s1 + 0.8, y1)
        wb.add_ramp(col, f"Ave_Seg{i+1}_Ramp", r_start, r_end, width=avenue_w, thickness=1.4, mat_key="floor")

        st_start = pt_at(s0, y0 + 0.05)
        st_end = pt_at(s1, y1 + 0.05)
        wb.add_stairs(col, f"Ave_Seg{i+1}_Stairs", st_start, st_end, width=6.4, step_h=0.35, mat_key="stairs")

        mid_s = 0.5 * (seg_s[i] + seg_s[i + 1])
        mid_y = 0.5 * (y0 + y1)
        sub_h = max(10.0, mid_y - 12.0)
        wb.add_box(col, f"Ave_Seg{i+1}_RetainingBase",
                   pt_at(mid_s, mid_y - 0.5 * sub_h - 1.2),
                   (seg_s[i + 1] - seg_s[i] + 2.0, sub_h, avenue_w + 3.0),
                   mat_key="cliff", rot_y_deg=heading_deg)

        # Flanking 16m-high fortified stone curtain walls (West = -1, East = +1)
        for side_sign, side_tag in ((-1, "W"), (1, "E")):
            for sub in range(2):
                fa = _lerp(seg_s[i], seg_s[i + 1], sub * 0.5)
                fb = _lerp(seg_s[i], seg_s[i + 1], (sub + 1) * 0.5)
                ya = _lerp(y0, y1, sub * 0.5)
                yb = _lerp(y0, y1, (sub + 1) * 0.5)
                p1_xz = (p_start[0] + ux * fa + rx * wall_offset * side_sign,
                         p_start[2] + uz * fa + rz * wall_offset * side_sign)
                p2_xz = (p_start[0] + ux * fb + rx * wall_offset * side_sign,
                         p_start[2] + uz * fb + rz * wall_offset * side_sign)
                w_bot = ya - 3.0
                w_top = yb + curtain_h

                # Leave an arched side-branch opening on the lower West wall (Seg 1, sub 0)
                # so players can walk seamlessly onto the Gateside Chamber side ramp!
                if i == 0 and side_tag == "W" and sub == 0:
                    wb.add_wall_with_door(col, "Ave_Seg1_Curtain_W_0_BranchArch",
                                          p1_xz, p2_xz, y_bottom=22.0, height=w_top - 22.0,
                                          door_w=5.2, door_h=6.0, door_offset_frac=0.18,
                                          thickness=2.2, mat_key="wall")
                else:
                    wb.add_wall_segment(col, f"Ave_Seg{i+1}_Curtain_{side_tag}_{sub}",
                                        p1_xz, p2_xz, w_bot, w_top - w_bot, thickness=2.2, mat_key="wall")

                wb.add_battlement_parapet(col, f"Ave_Seg{i+1}_Bat_{side_tag}_{sub}",
                                          p1_xz, p2_xz, w_top, wall_h=1.1, merlon_h=0.9, thickness=0.9)

                # Exterior buttress (skip on lower West branch opening)
                if not (i == 0 and side_tag == "W" and sub == 0):
                    bm_s = 0.5 * (fa + fb)
                    bx = p_start[0] + ux * bm_s + rx * (wall_offset + 1.3) * side_sign
                    bz = p_start[2] + uz * bm_s + rz * (wall_offset + 1.3) * side_sign
                    wb.add_box(col, f"Ave_Seg{i+1}_Buttress_{side_tag}_{sub}",
                               (bx, 0.5 * (w_bot + w_top - 1.5), bz),
                               (2.4, (w_top - 1.5) - w_bot, 1.8), mat_key="wall", rot_y_deg=heading_deg)

        # Defensive terrace landing + Barricade Line & Ballista Emplacements at ends of Seg 1, 2, 3
        if i < 3:
            land_s = seg_s[i + 1]
            land_y = seg_y[i + 1]
            wb.add_box(col, f"Ave_Terrace_{i+1}", pt_at(land_s, land_y - 0.7),
                       (landing_len + 1.6, 1.4, avenue_w), mat_key="floor", rot_y_deg=heading_deg)

            line_idx = i + 1
            if line_idx == 1:
                _add_barricade_unit(col, "Ave_Bar1_L", pt_at(land_s - 1.5, land_y, -4.2), across_deg, length=3.8, height=1.6)
                _add_barricade_unit(col, "Ave_Bar1_R", pt_at(land_s - 1.5, land_y, +4.2), across_deg, length=3.8, height=1.6)
                _add_ballista(col, "Ave_Ballista_1C", pt_at(land_s + 0.5, land_y, 0.0), across_deg)
            elif line_idx == 2:
                _add_barricade_unit(col, "Ave_Bar2_C", pt_at(land_s - 1.8, land_y, 0.0), across_deg, length=4.4, height=1.7)
                _add_barricade_unit(col, "Ave_Bar2_L", pt_at(land_s + 0.2, land_y, -4.8), across_deg, length=2.8, height=1.5, with_crates=False)
                _add_ballista(col, "Ave_Ballista_2L", pt_at(land_s + 1.2, land_y, -3.5), across_deg)
                _add_ballista(col, "Ave_Ballista_2R", pt_at(land_s + 1.2, land_y, +3.5), across_deg)
            else:
                _add_barricade_unit(col, "Ave_Bar3_L", pt_at(land_s - 2.0, land_y, -3.8), across_deg, length=4.0, height=1.8)
                _add_barricade_unit(col, "Ave_Bar3_R", pt_at(land_s - 2.0, land_y, +3.8), across_deg, length=4.0, height=1.8)
                _add_ballista(col, "Ave_Ballista_3L", pt_at(land_s + 0.8, land_y, -3.6), across_deg)
                _add_ballista(col, "Ave_Ballista_3R", pt_at(land_s + 0.8, land_y, +3.6), across_deg)
                wb.add_box(col, "Ave_Bar3_CmdStand", pt_at(land_s + 2.4, land_y + 0.75, 0.0),
                           (2.4, 1.5, 4.2), mat_key="wood", rot_y_deg=heading_deg)

    # --- Top Approach Landing & Arched Inner Gatehouse at (-175.0, 68.0, 195.0) ---
    gx, gy, gz = p_end
    wb.add_floor(col, "InnerGate_Threshold", gx - 7.5, gx + 7.5, gz - 5.5, gz + 3.0, gy, thickness=1.4, mat_key="floor")

    gate_w = 8.0
    gate_h = 9.0
    tower_w = 5.5
    tower_d = 8.0
    tower_h = 18.0
    for sign, tag in ((-1, "W"), (1, "E")):
        tx = gx + sign * (gate_w * 0.5 + tower_w * 0.5)
        wb.add_box(col, f"InnerGate_Tower_{tag}", (tx, gy + tower_h * 0.5 - 1.0, gz),
                   (tower_w, tower_h + 2.0, tower_d), mat_key="wall")
        t_top = gy + tower_h
        wb.add_battlement_parapet(col, f"InnerGate_Tower_{tag}_BatS",
                                  (tx - tower_w * 0.5, gz - tower_d * 0.5),
                                  (tx + tower_w * 0.5, gz - tower_d * 0.5), t_top)
        wb.add_battlement_parapet(col, f"InnerGate_Tower_{tag}_BatN",
                                  (tx - tower_w * 0.5, gz + tower_d * 0.5),
                                  (tx + tower_w * 0.5, gz + tower_d * 0.5), t_top)

    wb.add_box(col, "InnerGate_UpperGallery", (gx, gy + gate_h + 3.5, gz),
               (gate_w + 1.0, 7.0, 6.5), mat_key="wall")
    for sign, tag in ((-1, "W"), (1, "E")):
        wb.add_box(col, f"InnerGate_ArchShoulder1_{tag}",
                   (gx + sign * (gate_w * 0.5 - 0.6), gy + gate_h - 0.7, gz),
                   (1.2, 1.4, 6.5), mat_key="wall")
        wb.add_box(col, f"InnerGate_ArchShoulder2_{tag}",
                   (gx + sign * (gate_w * 0.5 - 1.4), gy + gate_h - 0.35, gz),
                   (1.0, 0.7, 6.5), mat_key="wall")
    wb.add_box(col, "InnerGate_Portcullis", (gx, gy + gate_h - 0.8, gz),
               (gate_w - 0.4, 1.2, 0.45), mat_key="interactive")
    wb.add_battlement_parapet(col, "InnerGate_Gallery_BatS",
                              (gx - gate_w * 0.5, gz - 3.0), (gx + gate_w * 0.5, gz - 3.0), gy + gate_h + 7.0)
    wb.add_battlement_parapet(col, "InnerGate_Gallery_BatN",
                              (gx - gate_w * 0.5, gz + 3.0), (gx + gate_w * 0.5, gz + 3.0), gy + gate_h + 7.0)


def build_central_courtyard(col):
    """
    2. Central Exile Courtyard (Training Grounds) — v2 Multi-Tiered Terraced Plaza:
       Spans X=-255 to X=-165 (90m E-W), Z=195 to Z=265 (70m N-S),
       graded authentically from South-Low (Y=68.0) to North-High (Y=73.0) across
       3 stepped defensive terraces plus West Upper Flank Terrace (Y=71.6):
         - Tier 1 (South Lower Plaza, Y=68.0): Z=194.2..222.0
         - Tier 2 (Central Training Plaza, Y=70.0): Z=222.0..246.0
         - Tier 3 (North Upper Defensive Terrace, Y=73.0): Z=246.0..265.8
         - West Flank Terrace (Y=71.6): X=-255.8..-225.0, Z=195.0..265.0
       Includes:
         - 3 stepped defensive barricade lines with flamethrowers & 5 courtyard ballista emplacements
         - Central breakable glowing statue monument (interactive)
         - Raised wooden sniper platforms on West & East flanks (+3.5m with ladders)
         - NW Side Omen & Hound alcove (X=-245..-225, Z=248..265)
         - NE Prophecy Painting Chamber building cluster (main hall, cloister vestibule,
           NE corner watchtower, east annex wing)
         - Exact flush portals:
             P_06_07_stable_to_courtyard (-205.0, 68.0, 195.0)
             P_05_07_chapel_to_courtyard (-195.0, 70.0, 198.0)
             P_07_08_courtyard_to_liftside (-255.0, 71.6, 240.0)
             P_07_08_courtyard_north_road (-190.0, 73.0, 265.0)
    """
    # =========================================================================
    # A. 3 STEPPED DEFENSIVE TERRACE FLOORS (SOUTH Y=68 -> MID Y=70 -> NORTH Y=73)
    #    + WEST UPPER FLANK TERRACE (Y=71.6)
    # =========================================================================
    # Massive cliff/masonry substructure foundation beneath courtyard
    wb.add_box(col, "CY_Foundation_Main", (-210.0, 60.0, 230.0), (94.0, 14.0, 74.0), mat_key="cliff")

    # --- TIER 1: South Lower Plaza (Y=68.0), X=-225..-165, Z=194.2..222.0 ---
    wb.add_floor(col, "CY_Floor_Tier1_South", -225.0, -165.0, 194.2, 222.0, 68.0, thickness=1.4, mat_key="floor")

    # --- TIER 2: Central Training Plaza (Y=70.0), X=-225..-165, Z=222.0..246.0 ---
    wb.add_floor(col, "CY_Floor_Tier2_Mid", -225.0, -165.0, 222.0, 246.0, 70.0, thickness=1.4, mat_key="floor")
    # Two broad ceremonial step flights climbing Tier 1 (Y=68.0) -> Tier 2 (Y=70.0)
    wb.add_stairs(col, "CY_Stairs_T1ToT2_W", (-213.0, 68.0, 217.2), (-213.0, 70.0, 222.2), width=12.0, step_h=0.25, mat_key="stairs")
    wb.add_stairs(col, "CY_Stairs_T1ToT2_E", (-182.0, 68.0, 217.2), (-182.0, 70.0, 222.2), width=12.0, step_h=0.25, mat_key="stairs")
    # Stepped defensive retaining curbs along Z=222.0 between stair flights
    wb.add_wall_segment(col, "CY_T1T2_Retaining_W", (-225.0, 222.0), (-219.0, 222.0), 68.0, 2.3, thickness=0.9, mat_key="wall")
    wb.add_wall_segment(col, "CY_T1T2_Retaining_C", (-207.0, 222.0), (-188.0, 222.0), 68.0, 2.3, thickness=0.9, mat_key="wall")
    wb.add_wall_segment(col, "CY_T1T2_Retaining_E", (-176.0, 222.0), (-165.0, 222.0), 68.0, 2.3, thickness=0.9, mat_key="wall")
    # Low stone breastwork parapet on central Tier 2 terrace lip
    wb.add_battlement_parapet(col, "CY_T2_LipParapet_C", (-206.5, 222.4), (-188.5, 222.4), 70.0, wall_h=0.9, merlon_h=0.5, thickness=0.6)

    # --- TIER 3: North Upper Defensive Terrace (Y=73.0), X=-225..-165, Z=246.0..265.8 ---
    wb.add_floor(col, "CY_Floor_Tier3_North", -225.0, -165.0, 246.0, 265.8, 73.0, thickness=1.4, mat_key="floor")
    # Grand North Ceremonial Staircase: Tier 2 (Y=70.0) -> Tier 3 (Y=73.0) aligned to P_07_08_courtyard_north_road (-190.0)
    wb.add_stairs(col, "CY_GrandNorth_Staircase", (-190.0, 70.0, 238.5), (-190.0, 73.0, 246.2),
                  width=11.0, step_h=0.25, mat_key="stairs", add_rails=True)
    # West Flank Staircase: Tier 2 (Y=70.0) -> Tier 3 (Y=73.0)
    wb.add_stairs(col, "CY_Stairs_T2ToT3_W", (-214.0, 70.0, 239.0), (-214.0, 73.0, 246.2),
                  width=7.0, step_h=0.25, mat_key="stairs", add_rails=True)
    # Retaining walls along Z=246.0 separating Tier 2 and Tier 3
    wb.add_wall_segment(col, "CY_T2T3_Retaining_W", (-225.0, 246.0), (-217.5, 246.0), 70.0, 3.2, thickness=1.0, mat_key="wall")
    wb.add_wall_segment(col, "CY_T2T3_Retaining_C", (-210.5, 246.0), (-195.5, 246.0), 70.0, 3.2, thickness=1.0, mat_key="wall")
    wb.add_wall_segment(col, "CY_T2T3_Retaining_E", (-184.5, 246.0), (-165.0, 246.0), 70.0, 3.2, thickness=1.0, mat_key="wall")
    # Defensive breastwork along Tier 3 terrace lip overlooking Tier 2
    wb.add_battlement_parapet(col, "CY_T3_LipParapet_C", (-210.0, 246.4), (-196.0, 246.4), 73.0, wall_h=0.9, merlon_h=0.6, thickness=0.6)
    wb.add_battlement_parapet(col, "CY_T3_LipParapet_E", (-184.0, 246.4), (-166.0, 246.4), 73.0, wall_h=0.9, merlon_h=0.6, thickness=0.6)
    # Ceremonial flanking pillars at base & top of the Grand North Staircase
    for px in (-196.0, -184.0):
        wb.add_box(col, f"CY_NorthStair_PillarBase_{int(abs(px))}", (px, 72.5, 238.5), (1.6, 5.0, 1.6), mat_key="wall")
        wb.add_box(col, f"CY_NorthStair_PillarTop_{int(abs(px))}", (px, 76.0, 246.2), (1.8, 6.0, 1.8), mat_key="wall")

    # --- WEST UPPER FLANK TERRACE (Y=71.6), X=-255.8..-225.0, Z=195.0..265.0 ---
    wb.add_floor(col, "CY_Floor_West", -255.8, -225.0, 195.0, 265.0, 71.6, thickness=1.4, mat_key="floor")
    # Retaining wall along X=-225.0 segmented cleanly around 3 stair openings
    wb.add_wall_segment(col, "CY_WestRetaining_1", (-225.0, 195.0), (-225.0, 204.5), 68.0, 3.8, thickness=0.9, mat_key="wall")
    wb.add_wall_segment(col, "CY_WestRetaining_2", (-225.0, 213.5), (-225.0, 228.0), 68.0, 3.8, thickness=0.9, mat_key="wall")
    wb.add_wall_segment(col, "CY_WestRetaining_3", (-225.0, 236.0), (-225.0, 257.0), 70.0, 3.2, thickness=0.9, mat_key="wall")
    wb.add_wall_segment(col, "CY_WestRetaining_4", (-225.0, 262.0), (-225.0, 265.0), 71.6, 1.6, thickness=0.9, mat_key="wall")
    # Stairways linking West Terrace (Y=71.6) to Tiers 1, 2, and 3
    wb.add_stairs(col, "CY_Stairs_T1ToWest", (-218.0, 68.0, 209.0), (-225.2, 71.6, 209.0), width=9.0, step_h=0.25, mat_key="stairs", add_rails=True)
    wb.add_stairs(col, "CY_Stairs_T2ToWest", (-220.5, 70.0, 232.0), (-225.2, 71.6, 232.0), width=8.0, step_h=0.25, mat_key="stairs")
    wb.add_stairs(col, "CY_Stairs_WestToT3", (-228.5, 71.6, 259.5), (-224.8, 73.0, 259.5), width=5.0, step_h=0.25, mat_key="stairs")

    # =========================================================================
    # B. EXACT PORTAL CONNECTIONS & FORTIFIED PERIMETER WALLS
    # =========================================================================
    wall_t = 1.6

    # --- SOUTH WALL (Z=195.0, X=-255..-165) ---
    wb.add_wall_segment(col, "CY_Wall_S_West", (-255.0, 195.0), (-225.0, 195.0), 71.6, 10.0, wall_t, mat_key="wall")
    wb.add_battlement_parapet(col, "CY_Bat_S_West", (-255.0, 195.0), (-225.0, 195.0), 81.6, wall_h=1.2, merlon_h=0.9, thickness=0.8)

    # P_06_07_stable_to_courtyard (-205.0, 68.0, 195.0), w=4.5, h=5.5
    # Wall spans X=-225 to X=-183 (42m). Door center X=-205 -> offset = 20/42
    wb.add_wall_with_door(col, "CY_Wall_S_StableDoor", (-225.0, 195.0), (-183.0, 195.0),
                          y_bottom=68.0, height=11.0, door_w=4.5, door_h=5.5,
                          door_offset_frac=20.0 / 42.0, thickness=wall_t, mat_key="wall")
    wb.add_battlement_parapet(col, "CY_Bat_S_Mid", (-225.0, 195.0), (-183.0, 195.0), 79.0, wall_h=1.2, merlon_h=0.9, thickness=0.8)
    # Flush threshold strip (top surface exactly at Y=68.0)
    wb.add_floor(col, "P_06_07_Stable_Threshold", -207.2, -202.8, 194.2, 195.8, 68.0, thickness=0.14, mat_key="interactive")

    wb.add_wall_segment(col, "CY_Wall_S_EastCorner", (-169.0, 195.0), (-165.0, 195.0), 68.0, 11.0, wall_t, mat_key="wall")
    wb.add_battlement_parapet(col, "CY_Bat_S_EastCorner", (-169.0, 195.0), (-165.0, 195.0), 79.0, wall_h=1.2, merlon_h=0.9, thickness=0.8)

    # --- P_05_07_chapel_to_courtyard (-195.0, 70.0, 198.0), w=4.0, h=4.5 ---
    wb.add_floor(col, "P_05_07_ChapelLanding", -199.0, -191.0, 195.5, 201.0, 70.0, thickness=2.0, mat_key="floor")
    wb.add_wall_with_door(col, "P_05_07_ChapelArch", (-199.0, 198.0), (-191.0, 198.0),
                          y_bottom=70.0, height=6.5, door_w=4.0, door_h=4.5,
                          door_offset_frac=0.5, thickness=1.0, mat_key="wall")
    # Flush threshold strip (top surface exactly at Y=70.0)
    wb.add_floor(col, "P_05_07_Chapel_Threshold", -196.9, -193.1, 197.4, 198.6, 70.0, thickness=0.14, mat_key="interactive")
    wb.add_stairs(col, "P_05_07_ChapelStairs", (-195.0, 70.0, 201.0), (-195.0, 68.0, 206.0),
                  width=4.6, step_h=0.25, mat_key="stairs", add_rails=True)

    # --- EAST WALL (X=-165.0, Z=195..265) with doors to NE Prophecy Painting Building Cluster ---
    # Segment 1: South Curtain (Z=195..238)
    wb.add_wall_segment(col, "CY_Wall_E_South", (-165.0, 195.0), (-165.0, 238.0), 68.0, 11.0, wall_t, mat_key="wall")
    wb.add_battlement_parapet(col, "CY_Bat_E_South", (-165.0, 195.0), (-165.0, 238.0), 79.0, wall_h=1.2, merlon_h=0.9, thickness=0.8)
    wb.add_floor(col, "CY_EastWallWalk", -167.2, -165.0, 195.0, 238.0, 79.0, thickness=0.6, mat_key="floor")
    # Segment 2: Cloister Vestibule Doorway (Z=238..247, Tier 2 Y=70.0)
    wb.add_wall_with_door(col, "CY_Wall_E_VestibuleDoor", (-165.0, 238.0), (-165.0, 247.0),
                          y_bottom=70.0, height=9.0, door_w=3.2, door_h=4.2,
                          door_offset_frac=0.5, thickness=wall_t, mat_key="wall")
    wb.add_battlement_parapet(col, "CY_Bat_E_Vestibule", (-165.0, 238.0), (-165.0, 247.0), 79.0, wall_h=1.2, merlon_h=0.9, thickness=0.8)
    # Segment 3: Prophecy Painting Hall Doorway (Z=247..258, Tier 3 Y=73.0)
    wb.add_wall_with_door(col, "CY_Wall_E_ProphecyDoor", (-165.0, 247.0), (-165.0, 258.0),
                          y_bottom=73.0, height=8.0, door_w=3.2, door_h=4.2,
                          door_offset_frac=0.5, thickness=wall_t, mat_key="wall")
    wb.add_battlement_parapet(col, "CY_Bat_E_Prophecy", (-165.0, 247.0), (-165.0, 258.0), 81.0, wall_h=1.2, merlon_h=0.9, thickness=0.8)
    # Segment 4: NE Corner Watchtower West Face (Z=258..265, Y=73.0..88.0)
    wb.add_wall_segment(col, "CY_Wall_E_NETower", (-165.0, 258.0), (-165.0, 265.0), 73.0, 15.0, wall_t, mat_key="wall")
    # Exterior masonry buttresses along South-East wall
    for bz in (205.0, 218.0, 231.0):
        wb.add_box(col, f"CY_EastButtress_{int(bz)}", (-163.5, 73.5, bz), (1.8, 11.0, 1.8), mat_key="wall")

    # --- WEST WALL (X=-255.0, Z=195..265) with P_07_08_courtyard_to_liftside (-255.0, 71.6, 240.0) ---
    wb.add_wall_with_door(col, "CY_Wall_W_LiftsidePortal", (-255.0, 195.0), (-255.0, 265.0),
                          y_bottom=71.6, height=11.0, door_w=4.0, door_h=5.0,
                          door_offset_frac=45.0 / 70.0, thickness=wall_t, mat_key="wall")
    wb.add_battlement_parapet(col, "CY_Bat_W", (-255.0, 195.0), (-255.0, 265.0), 82.6, wall_h=1.2, merlon_h=0.9, thickness=0.8)
    wb.add_room_shell(col, "P_07_08_LiftsideCorridor", -255.5, -248.0, 237.8, 242.2,
                      floor_y=71.6, ceiling_h=5.0, wall_t=0.7, open_sides=("W", "E"),
                      mat_floor="floor", mat_wall="wall", has_roof=True)
    # Flush threshold strip (top surface exactly at Y=71.6)
    wb.add_floor(col, "P_07_08_Liftside_Threshold", -255.6, -254.4, 238.1, 241.9, 71.6, thickness=0.14, mat_key="interactive")

    # --- NORTH WALL (Z=265.0, X=-255..-165) with P_07_08_courtyard_north_road (-190.0, 73.0, 265.0) ---
    # West segment (X=-255..-225, floor Y=71.6)
    wb.add_wall_segment(col, "CY_Wall_N_West", (-255.0, 265.0), (-225.0, 265.0), 71.6, 12.4, thickness=2.0, mat_key="wall")
    # East segment (X=-225..-165, 60m, floor Y=73.0; portal at X=-190 -> offset = 35/60, w=8.0, h=8.0)
    wb.add_wall_with_door(col, "CY_Wall_N_NorthRoad", (-225.0, 265.0), (-165.0, 265.0),
                          y_bottom=73.0, height=11.0, door_w=8.0, door_h=8.0,
                          door_offset_frac=35.0 / 60.0, thickness=2.0, mat_key="wall")
    wb.add_battlement_parapet(col, "CY_Bat_N", (-255.0, 265.0), (-165.0, 265.0), 84.0, wall_h=1.2, merlon_h=0.9, thickness=0.9)
    for px in (-195.0, -185.0):
        wb.add_box(col, f"P_07_08_NorthGate_Pier_{int(abs(px))}", (px, 79.0, 265.0), (2.4, 12.0, 3.2), mat_key="wall")
    # Flush threshold strip (top surface exactly at Y=73.0)
    wb.add_floor(col, "P_07_08_NorthRoad_Threshold", -193.9, -186.1, 264.2, 265.8, 73.0, thickness=0.14, mat_key="interactive")

    # =========================================================================
    # C. 3 STEPPED DEFENSIVE BARRICADE LINES & COURTYARD BALLISTA EMPLACEMENTS
    # =========================================================================
    # --- Defensive Line 1 (Tier 1, South Plaza Y=68.0) ---
    _add_barricade_unit(col, "CY_Bar_T1_SE1", (-178.0, 68.0, 209.0), 15.0, length=4.2, height=1.7)
    _add_barricade_unit(col, "CY_Bar_T1_SE2", (-173.0, 68.0, 212.0), -25.0, length=3.4, height=1.6)
    wb.add_box(col, "CY_Bar_T1_SE_Flame", (-176.0, 68.7, 211.5), (1.1, 1.4, 1.1), mat_key="interactive", rot_y_deg=15.0)

    _add_barricade_unit(col, "CY_Bar_T1_SC1", (-195.0, 68.0, 212.0), 5.0, length=4.5, height=1.7)
    _add_barricade_unit(col, "CY_Bar_T1_SC2", (-203.0, 68.0, 214.0), -18.0, length=3.8, height=1.6)
    wb.add_box(col, "CY_Bar_T1_SC_Flame", (-198.5, 68.7, 214.2), (1.1, 1.4, 1.1), mat_key="interactive")
    # Tier 1 Courtyard Ballista covering Inner Gatehouse choke
    _add_ballista(col, "CY_Ballista_T1_SC", (-187.0, 68.0, 214.0), -8.0)

    # --- Defensive Line 2 (Tier 2, Central Training Plaza Y=70.0) ---
    _add_barricade_unit(col, "CY_Bar_T2_ME1", (-180.0, 70.0, 232.0), -10.0, length=4.6, height=1.7)
    _add_barricade_unit(col, "CY_Bar_T2_ME2", (-174.5, 70.0, 235.5), 28.0, length=3.2, height=1.6)
    _add_barricade_unit(col, "CY_Bar_T2_MW1", (-215.0, 70.0, 233.0), 22.0, length=4.0, height=1.7)
    wb.add_box(col, "CY_Bar_T2_MW_Flame", (-214.0, 70.7, 235.0), (1.0, 1.4, 1.0), mat_key="interactive", rot_y_deg=22.0)
    # Tier 2 Twin Courtyard Ballistas flanking the central statue
    _add_ballista(col, "CY_Ballista_T2_East", (-184.5, 70.0, 235.5), -12.0)
    _add_ballista(col, "CY_Ballista_T2_West", (-208.5, 70.0, 236.5), 14.0)

    # --- Defensive Line 3 (Tier 3, North Upper Defensive Terrace Y=73.0) ---
    _add_barricade_unit(col, "CY_Bar_T3_NW1", (-204.5, 73.0, 251.5), 16.0, length=4.4, height=1.7)
    _add_barricade_unit(col, "CY_Bar_T3_NW2", (-214.0, 73.0, 254.0), -12.0, length=3.8, height=1.6)
    wb.add_box(col, "CY_Bar_T3_NW_Flame", (-209.0, 73.7, 253.5), (1.1, 1.4, 1.1), mat_key="interactive")

    _add_barricade_unit(col, "CY_Bar_T3_NE1", (-177.5, 73.0, 251.5), -16.0, length=4.4, height=1.7)
    _add_barricade_unit(col, "CY_Bar_T3_NE2", (-171.0, 73.0, 256.5), 25.0, length=3.4, height=1.6)
    # Tier 3 Elevated Heavy Ballistas commanding the entire terraced plaza
    _add_ballista(col, "CY_Ballista_T3_West", (-201.5, 73.0, 256.0), 15.0)
    _add_ballista(col, "CY_Ballista_T3_East", (-178.5, 73.0, 256.0), -15.0)

    # --- West Terrace Patrol Barricades (Y=71.6) ---
    _add_barricade_unit(col, "CY_Bar_WT1", (-237.0, 71.6, 224.0), -15.0, length=4.2, height=1.6)
    _add_barricade_unit(col, "CY_Bar_WT2", (-233.0, 71.6, 233.0), 25.0, length=3.5, height=1.6)

    # =========================================================================
    # D. CENTRAL BREAKABLE GLOWING STATUE MONUMENT (TIER 2, Y=70.0)
    # =========================================================================
    sx, sy, sz = -198.0, 70.0, 231.0
    wb.add_box(col, "CY_Statue_Plinth1", (sx, sy + 0.35, sz), (5.6, 0.7, 5.6), mat_key="wall")
    wb.add_box(col, "CY_Statue_Plinth2", (sx, sy + 1.0, sz), (4.0, 0.6, 4.0), mat_key="wall")
    wb.add_cylinder(col, "CY_Statue_CoreStone", (sx, sy + 3.0, sz), 1.35, 3.4, segments=8, mat_key="wall")
    wb.add_cylinder(col, "CY_Statue_GlowCore", (sx, sy + 3.2, sz), 0.9, 3.8, segments=8, mat_key="interactive")
    wb.add_box(col, "CY_Statue_FissureA", (sx, sy + 2.8, sz), (2.9, 2.2, 0.35), mat_key="interactive", rot_y_deg=35.0)
    wb.add_box(col, "CY_Statue_FissureB", (sx, sy + 2.8, sz), (2.9, 2.2, 0.35), mat_key="interactive", rot_y_deg=-55.0)

    # =========================================================================
    # E. RAISED WOODEN SNIPER PLATFORMS ON WEST & EAST FLANKS (+3.5m + LADDERS)
    # =========================================================================
    _add_sniper_platform(col, "CY_SniperPlat_West", -253.0, -246.0, 206.0, 222.0, ground_y=71.6, deck_h=3.5, ladder_side="E")
    _add_sniper_platform(col, "CY_SniperPlat_EastS", -171.5, -166.5, 205.0, 217.0, ground_y=68.0, deck_h=3.5, ladder_side="W")
    _add_sniper_platform(col, "CY_SniperPlat_EastMid", -171.5, -166.5, 225.0, 235.0, ground_y=70.0, deck_h=3.5, ladder_side="W")

    # =========================================================================
    # F. SIDE OMEN & HOUND ALCOVE ON NW CORNER (X=-245..-225, Z=248..265)
    # =========================================================================
    wb.add_wall_with_door(col, "CY_OmenAlcove_WallS", (-245.0, 248.0), (-225.0, 248.0),
                          y_bottom=71.6, height=6.5, door_w=6.0, door_h=5.0,
                          door_offset_frac=0.55, thickness=1.1, mat_key="wall")
    wb.add_wall_with_door(col, "CY_OmenAlcove_WallW", (-245.0, 248.0), (-245.0, 265.0),
                          y_bottom=71.6, height=6.5, door_w=4.5, door_h=4.5,
                          door_offset_frac=0.45, thickness=1.1, mat_key="wall")
    _add_barricade_unit(col, "CY_OmenAlcove_Pen", (-232.0, 71.6, 256.0), 40.0, length=3.6, height=1.5)
    wb.add_box(col, "CY_OmenAlcove_LootMarker", (-241.5, 72.1, 261.5), (1.0, 1.0, 1.0), mat_key="interactive")

    # =========================================================================
    # G. NE PROPHECY PAINTING CHAMBER BUILDING CLUSTER (X=-165..-148, Z=238..265)
    # =========================================================================
    # Substructure beneath NE building cluster
    wb.add_box(col, "NE_Cluster_Foundation", (-156.5, 64.0, 251.5), (18.0, 12.0, 28.0), mat_key="cliff")

    # 1. Main Prophecy Painting Chamber (X=-165..-153, Z=247..258, Tier 3 floor Y=73.0)
    #    West wall is CY_Wall_E_ProphecyDoor (3.2m x 4.2m doorway). South wall has doorway to vestibule.
    wb.add_room_shell(col, "CY_ProphecyChamber", -165.0, -153.0, 247.0, 258.0,
                      floor_y=73.0, ceiling_h=6.0, wall_t=1.0, open_sides=("W",),
                      doors={"S": (3.0, 4.0, 0.45)},
                      mat_floor="floor", mat_wall="wall", has_roof=True)
    wb.add_pitched_roof(col, "CY_ProphecyChamber_Roof", (-159.0, 79.6, 252.5),
                        size_x=13.2, size_z=12.2, ridge_h=3.8, axis="X", mat_key="roof_deco")
    # Interior Prophecy Painting Easel & glowing interactive canvas
    wb.add_box(col, "Prophecy_EaselStand", (-155.2, 74.1, 252.5), (0.6, 2.2, 1.8), mat_key="wood")
    wb.add_box(col, "Prophecy_PaintingCanvas", (-155.55, 74.5, 252.5), (0.18, 1.8, 1.4), mat_key="interactive")
    for pz in (249.5, 255.5):
        wb.add_box(col, f"Prophecy_Pillar_{int(pz)}", (-160.5, 76.0, pz), (0.8, 6.0, 0.8), mat_key="wall")
    wb.add_box(col, "Prophecy_Table", (-158.0, 73.5, 249.2), (2.4, 1.0, 1.0), mat_key="wood")

    # 2. South Covered Cloister Vestibule (X=-165..-156, Z=238..247, Tier 2 floor Y=70.0)
    #    Connects Tier 2 (Y=70.0) up into the Prophecy Painting Chamber (Y=73.0) via interior steps
    wb.add_room_shell(col, "NE_Cloister_Vestibule", -165.0, -156.0, 238.0, 247.0,
                      floor_y=70.0, ceiling_h=5.5, wall_t=0.9, open_sides=("W", "N"),
                      mat_floor="floor", mat_wall="wall", has_roof=True)
    wb.add_pitched_roof(col, "NE_Cloister_Roof", (-160.5, 76.1, 242.5),
                        size_x=10.0, size_z=9.8, ridge_h=2.8, axis="Z", mat_key="roof_deco")
    wb.add_stairs(col, "NE_Cloister_StairsToProphecy", (-159.6, 70.0, 241.0), (-159.6, 73.0, 247.0),
                  width=3.2, step_h=0.25, mat_key="stairs", add_rails=False)

    # 3. NE Corner Watchtower / Turret (X=-165..-157, Z=258..265, Y=73.0..88.0)
    wb.add_room_shell(col, "NE_Corner_Watchtower", -165.0, -157.0, 258.0, 265.0,
                      floor_y=73.0, ceiling_h=15.0, wall_t=1.1, open_sides=("W",),
                      mat_floor="floor", mat_wall="wall", has_roof=True)
    wb.add_battlement_parapet(col, "NE_Tower_BatN", (-165.0, 264.8), (-157.0, 264.8), 88.6, wall_h=1.1, merlon_h=0.9, thickness=0.8)
    wb.add_battlement_parapet(col, "NE_Tower_BatE", (-157.2, 258.0), (-157.2, 265.0), 88.6, wall_h=1.1, merlon_h=0.9, thickness=0.8)
    wb.add_pitched_roof(col, "NE_Tower_Spire", (-161.0, 89.2, 261.5),
                        size_x=7.2, size_z=6.2, ridge_h=4.5, axis="X", mat_key="roof_deco")

    # 4. East Annex Wing off Prophecy Chamber (X=-153..-148, Z=249..256, Y=73.0)
    wb.add_room_shell(col, "NE_Prophecy_EastAnnex", -153.0, -148.0, 249.0, 256.0,
                      floor_y=73.0, ceiling_h=4.8, wall_t=0.8, open_sides=("W",),
                      mat_floor="floor", mat_wall="wall", has_roof=True)
    wb.add_pitched_roof(col, "NE_Prophecy_EastAnnex_Roof", (-150.5, 78.4, 252.5),
                        size_x=5.8, size_z=7.8, ridge_h=2.2, axis="X", mat_key="roof_deco")
    for bz in (249.5, 255.5):
        wb.add_box(col, f"NE_Annex_Buttress_{int(bz)}", (-147.6, 75.5, bz), (1.0, 5.5, 1.0), mat_key="wall")


def verify_portal_ground_elevations():
    """Raycast vertically downward at all 6 v2 Zone 07 portals and confirm exact flush grounding."""
    expected_portals = {
        "P_02_07_main_gate_inner":       (-115.0, 22.00,  32.0),
        "P_02_07_gateside_to_avenue":    (-120.6, 30.04,  24.0),
        "P_05_07_chapel_to_courtyard":   (-195.0, 70.00, 198.0),
        "P_06_07_stable_to_courtyard":   (-205.0, 68.00, 195.0),
        "P_07_08_courtyard_to_liftside": (-255.0, 71.60, 240.0),
        "P_07_08_courtyard_north_road":  (-190.0, 73.00, 265.0),
    }
    depsgraph = bpy.context.evaluated_depsgraph_get()
    all_ok = True
    print("\n=== ZONE 07 PORTAL GROUND ELEVATION VERIFICATION ===")
    for pid, (ex, ey, ez) in expected_portals.items():
        # Blender coords: (X=ER_x, Y=ER_z, Z=ER_y)
        origin = Vector((ex, ez, ey + 1.5))
        direction = Vector((0.0, 0.0, -1.0))
        hit, loc, _norm, _idx, obj, _mat = bpy.context.scene.ray_cast(depsgraph, origin, direction, distance=6.0)
        if not hit:
            print(f"[FAIL] {pid}: NO GROUND HIT at ER ({ex}, {ey}, {ez})")
            all_ok = False
        else:
            hit_y = loc.z
            err = abs(hit_y - ey)
            status = "OK" if err <= 0.015 else "FAIL"
            if status != "OK":
                all_ok = False
            print(f"[{status}] {pid:32s} target Y={ey:6.2f} | hit Y={hit_y:6.2f} | err={err:.4f}m | obj={obj.name}")
    if not all_ok:
        raise RuntimeError("Zone 07 portal ground elevation verification FAILED!")
    print("=== ALL 6 PORTALS VERIFIED FLUSH ===\n")


def main():
    col = wb.reset_scene("zone_07")
    build_ballista_avenue(col)
    build_gateside_side_ramp(col)
    build_central_courtyard(col)

    verify_portal_ground_elevations()

    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "stormveil")
    portals_verified = [
        "P_02_07_main_gate_inner",
        "P_02_07_gateside_to_avenue",
        "P_05_07_chapel_to_courtyard",
        "P_06_07_stable_to_courtyard",
        "P_07_08_courtyard_to_liftside",
        "P_07_08_courtyard_north_road",
    ]
    wb.export_zone("zone_07", out_dir, portals_verified=portals_verified, runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "stormveil"))


if __name__ == "__main__":
    main()
