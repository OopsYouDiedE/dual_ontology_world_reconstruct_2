"""
Build Zone 06 of Stormveil Castle (m10_00_00_00) architectural whitebox (v2) in Blender 5.3.0:
  1. 1F Grafted Scion Grand Hall (Central Keep, floor Y=68.0, 2F wraparound gallery Y=76.0,
     P_04_06_warhawk_to_grafted_2f at (-240.0, 82.0, 175.0),
     P_05_06_chapel_to_grafted_2f at (-200.0, 76.0, 155.0))
  2. SW Lift B Reception Corridor (1F Y=68.0) connecting Grafted Scion Hall SW cleanly
     to P_04_06_lift_B_bottom (-253.0, 68.0, 112.0) (Elevator B -> 3F Rampart Tower SE)
  3. West Stonesword Key Room (1F Y=68.0, adjacent west wall of Grafted Hall,
     interactive fog gate + Imp Statue, Misericorde & Iron Whetblade pedestal)
  4. NW Stable / Armory Transition Room (1F Y=68.0) bridging Grafted Scion Hall's north exit
     to P_06_07_stable_to_courtyard (-205.0, 68.0, 195.0)
  5. Side Portrait Room (Chrysalids' Memento / Godfrey Portrait, 1F Y=68.0)
  6. Dining / Kitchen Room (Exile & Dog, 1F Y=68.0) + East Gate Passage descending to
     P_06_10_east_gate_passage (-155.0, 66.0, 132.0)
  7. Ground Floor White Corridor Stonesword Cellar (Y=60.0) directly beneath Grafted Hall
     (Godslayer's Seal & Godskin Prayerbook)

All coordinates are Elden Ring meters (X=East, Y=Up, Z=North).
"""
import os
import sys
import bpy
from mathutils import Vector

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def add_door_frame(col, name, center_er, width, height, depth=1.0, axis="X", mat_key="interactive"):
    """
    Place a clean rectangular doorframe (left jamb, right jamb, lintel) around a doorway.
    center_er: (cx, floor_y, cz) at bottom-center of the opening.
    axis="X": doorway opening spans along X (wall runs E-W, player walks N-S).
    axis="Z": doorway opening spans along Z (wall runs N-S, player walks E-W).
    """
    cx, fy, cz = center_er
    t = 0.35
    if axis.upper() == "X":
        wb.add_box(col, f"{name}_jamb_W", (cx - width * 0.5 - t * 0.5, fy + height * 0.5, cz), (t, height, depth), mat_key=mat_key)
        wb.add_box(col, f"{name}_jamb_E", (cx + width * 0.5 + t * 0.5, fy + height * 0.5, cz), (t, height, depth), mat_key=mat_key)
        wb.add_box(col, f"{name}_lintel", (cx, fy + height + t * 0.5, cz), (width + 2 * t, t, depth), mat_key=mat_key)
    else:
        wb.add_box(col, f"{name}_jamb_S", (cx, fy + height * 0.5, cz - width * 0.5 - t * 0.5), (depth, height, t), mat_key=mat_key)
        wb.add_box(col, f"{name}_jamb_N", (cx, fy + height * 0.5, cz + width * 0.5 + t * 0.5), (depth, height, t), mat_key=mat_key)
        wb.add_box(col, f"{name}_lintel", (cx, fy + height + t * 0.5, cz), (depth, t, width + 2 * t), mat_key=mat_key)


def build_grafted_hall(col):
    """
    1. Grafted Scion Grand Hall (Central Keep):
       X = -238 to -192 (46m), Z = 155 to 185 (30m)
       1F floor Y = 68.0, 2F wraparound gallery (W/S/E, 4.5m wide) Y = 76.0, vaulted ceiling Y = 88.0.
       North wall (Z=185.0) opens into the NW Stable / Armory Transition Room (Z=185..195).
       West wall lower (X=-238.0, Z=163.0) opens into the West Stonesword Key Room.
       South wall lower (Z=155.0, X=-231.0) opens into the SW Lift B Reception Corridor.
    """
    x_min, x_max = -238.0, -192.0
    z_min, z_max = 155.0, 185.0
    y_1f = 68.0
    y_2f = 76.0
    y_ceil = 88.0
    wall_t = 1.0

    # --- 1F Arena Floor (split cleanly around the cellar stairwell cutout at X=-196..-192, Z=160.5..171.5) ---
    wb.add_floor(col, "GH_1F_floor_main", x_min, -196.0, z_min, z_max, y_1f, thickness=0.8, mat_key="boss")
    wb.add_floor(col, "GH_1F_floor_east_S", -196.0, x_max, z_min, 160.5, y_1f, thickness=0.8, mat_key="boss")
    wb.add_floor(col, "GH_1F_floor_east_N", -196.0, x_max, 171.5, z_max, y_1f, thickness=0.8, mat_key="boss")

    # Raised central arena dais trim (subtle visual framing of Grafted Scion combat pit)
    wb.add_floor(col, "GH_1F_arena_center_slab", -227.0, -203.0, 172.0, 183.0, y_1f + 0.08, thickness=0.16, mat_key="floor")

    # --- Exterior Perimeter Walls (Y=68.0 to 88.0) ---
    # West Wall (X = -238.0):
    #   Lower 68..82 with doorway to 1F West Stonesword Key Room at Z=163.0 (w=2.8, h=4.0)
    #   Upper 82..88 with portal doorway P_04_06_warhawk_to_grafted_2f at Z=175.0 (w=3.6, h=4.5)
    frac_w_lower = (163.0 - z_min) / (z_max - z_min)  # 8 / 30
    wb.add_wall_with_door(col, "GH_wall_W_lower", (x_min, z_min), (x_min, z_max), y_1f, 82.0 - y_1f,
                          door_w=2.8, door_h=4.0, door_offset_frac=frac_w_lower, thickness=wall_t)
    frac_w_upper = (175.0 - z_min) / (z_max - z_min)  # 20 / 30
    wb.add_wall_with_door(col, "GH_wall_W_upper", (x_min, z_min), (x_min, z_max), 82.0, y_ceil - 82.0,
                          door_w=3.6, door_h=4.5, door_offset_frac=frac_w_upper, thickness=wall_t)
    add_door_frame(col, "P_04_06_warhawk_frame", (x_min, 82.0, 175.0), 3.6, 4.5, depth=1.2, axis="Z")

    # South Wall (Z = 155.0):
    #   Lower 68..76 with doorway to SW Lift B Reception Corridor at X=-231.0 (w=3.6, h=4.5)
    #   Upper 76..88 with portal doorway P_05_06_chapel_to_grafted_2f at X=-200.0 (w=3.6, h=4.5)
    frac_s_lower = (-231.0 - x_min) / (x_max - x_min)  # 7 / 46
    wb.add_wall_with_door(col, "GH_wall_S_lower", (x_min, z_min), (x_max, z_min), y_1f, y_2f - y_1f,
                          door_w=3.6, door_h=4.5, door_offset_frac=frac_s_lower, thickness=wall_t)
    add_door_frame(col, "GH_to_LiftB_frame", (-231.0, y_1f, z_min), 3.6, 4.5, depth=1.2, axis="X")

    frac_s_upper = (-200.0 - x_min) / (x_max - x_min)  # 38 / 46
    wb.add_wall_with_door(col, "GH_wall_S_upper", (x_min, z_min), (x_max, z_min), y_2f, y_ceil - y_2f,
                          door_w=3.6, door_h=4.5, door_offset_frac=frac_s_upper, thickness=wall_t)
    add_door_frame(col, "P_05_06_frame", (-200.0, y_2f, z_min), 3.6, 4.5, depth=1.2, axis="X")
    # Threshold pad extending slightly South to meet Zone 05 cleanly at (-200.0, 76.0, 155.0)
    wb.add_floor(col, "P_05_06_threshold", -202.2, -197.8, 153.8, 155.5, y_2f, thickness=0.6, mat_key="floor")

    # North Wall (Z = 185.0): full height with grand double doorway into NW Stable / Armory Transition Room at X=-215.0
    frac_n = (-215.0 - x_min) / (x_max - x_min)  # 23 / 46 = 0.5
    wb.add_wall_with_door(col, "GH_wall_N", (x_min, z_max), (x_max, z_max), y_1f, y_ceil - y_1f,
                          door_w=4.5, door_h=5.5, door_offset_frac=frac_n, thickness=wall_t)
    add_door_frame(col, "GH_to_Stable_frame", (-215.0, y_1f, z_max), 4.5, 5.5, depth=1.3, axis="X")

    # East Wall (X = -192.0): lower 68..74.5 with doorway to Portrait Room at Z=174.5; upper 74.5..88 solid
    frac_e = (174.5 - z_min) / (z_max - z_min)  # 19.5 / 30
    wb.add_wall_with_door(col, "GH_wall_E_lower", (x_max, z_min), (x_max, z_max), y_1f, 6.5,
                          door_w=3.0, door_h=4.0, door_offset_frac=frac_e, thickness=wall_t)
    wb.add_wall_segment(col, "GH_wall_E_upper", (x_max, z_min), (x_max, z_max), y_1f + 6.5, y_ceil - (y_1f + 6.5), thickness=wall_t)
    add_door_frame(col, "GH_to_Portrait_frame", (x_max, y_1f, 174.5), 3.0, 4.0, depth=1.2, axis="Z")

    # --- 2F Wraparound Gallery Balcony (Y=76.0, 4.5m wide around W/S/E walls) ---
    gal_w = 4.5
    wb.add_floor(col, "GH_2F_gallery_W", x_min, x_min + gal_w, z_min, z_max, y_2f, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "GH_2F_gallery_S", x_min + gal_w, x_max - gal_w, z_min, z_min + gal_w, y_2f, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "GH_2F_gallery_E", x_max - gal_w, x_max, z_min, z_max, y_2f, thickness=0.6, mat_key="floor")

    # 2F Gallery Stone Balustrades / Parapets overlooking central pit (H=1.1m)
    bal_h = 1.1
    bal_t = 0.4
    wb.add_wall_segment(col, "GH_2F_bal_W", (x_min + gal_w, z_min + gal_w), (x_min + gal_w, z_max), y_2f, bal_h, thickness=bal_t)
    wb.add_wall_segment(col, "GH_2F_bal_E", (x_max - gal_w, z_min + gal_w), (x_max - gal_w, z_max), y_2f, bal_h, thickness=bal_t)
    # South gallery inner edge (Z = 159.5) — split for twin staircase top landings at X=-228.5..-225.5 and X=-204.5..-201.5
    wb.add_wall_segment(col, "GH_2F_bal_S_W", (x_min + gal_w, z_min + gal_w), (-228.5, z_min + gal_w), y_2f, bal_h, thickness=bal_t)
    wb.add_wall_segment(col, "GH_2F_bal_S_mid", (-225.5, z_min + gal_w), (-204.5, z_min + gal_w), y_2f, bal_h, thickness=bal_t)
    wb.add_wall_segment(col, "GH_2F_bal_S_E", (-201.5, z_min + gal_w), (x_max - gal_w, z_min + gal_w), y_2f, bal_h, thickness=bal_t)

    # --- West Upper Entry Vestibule & Staircase from P_04_06_warhawk_to_grafted_2f (-240.0, 82.0, 175.0) to 2F Balcony (Y=76.0) ---
    wb.add_floor(col, "GH_W_entry_vestibule_floor", -241.0, x_min, 172.8, 177.2, 82.0, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "GH_W_entry_vestibule_roof", -241.0, x_min, 172.8, 177.2, 87.2, thickness=0.6, mat_key="wall")
    wb.add_wall_segment(col, "GH_W_entry_vestibule_N", (-241.0, 177.2), (x_min, 177.2), 82.0, 4.8, thickness=0.6)
    wb.add_wall_segment(col, "GH_W_entry_vestibule_S", (-241.0, 172.8), (x_min, 172.8), 82.0, 4.8, thickness=0.6)

    # Upper landing inside West wall at Y=82.0 (headroom beneath is 5.4m above Y=76.0)
    wb.add_floor(col, "GH_W_upper_landing", x_min, -234.2, 173.0, 177.0, 82.0, thickness=0.6, mat_key="floor")
    wb.add_box(col, "GH_W_landing_pier_N", (-234.5, 78.7, 176.7), (0.6, 5.4, 0.6), mat_key="wall")
    wb.add_box(col, "GH_W_landing_pier_S", (-234.5, 78.7, 173.3), (0.6, 5.4, 0.6), mat_key="wall")
    wb.add_wall_segment(col, "GH_W_landing_rail_N", (x_min, 177.0), (-234.2, 177.0), 82.0, 1.1, thickness=0.35)
    wb.add_wall_segment(col, "GH_W_landing_rail_E", (-234.2, 173.0), (-234.2, 177.0), 82.0, 1.1, thickness=0.35)
    wb.add_stairs(col, "GH_W_upper_entry_stairs", (-236.1, 82.0, 173.0), (-236.1, y_2f, 163.5),
                  width=3.2, step_h=0.25, mat_key="stairs", add_rails=True)

    # --- Grand Interior Double Staircase (2F Gallery Y=76.0 -> 1F Arena Y=68.0) ---
    wb.add_floor(col, "GH_grand_stair_mid_landing", -219.0, -211.0, 160.0, 164.5, 72.0, thickness=0.6, mat_key="floor")
    for sx in (-218.5, -211.5):
        for sz in (160.5, 164.0):
            wb.add_box(col, f"GH_mid_pier_{int(abs(sx))}_{int(sz)}", (sx, 69.7, sz), (0.9, 3.4, 0.9), mat_key="wall")

    wb.add_floor(col, "GH_grand_stair_top_W", -228.5, -225.5, 159.5, 163.1, y_2f, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "GH_grand_stair_top_E", -204.5, -201.5, 159.5, 163.1, y_2f, thickness=0.6, mat_key="floor")

    wb.add_stairs(col, "GH_grand_stair_upper_W", (-225.5, y_2f, 161.5), (-219.0, 72.0, 161.5),
                  width=3.2, step_h=0.25, mat_key="stairs", add_rails=True)
    wb.add_stairs(col, "GH_grand_stair_upper_E", (-204.5, y_2f, 161.5), (-211.0, 72.0, 161.5),
                  width=3.2, step_h=0.25, mat_key="stairs", add_rails=True)

    wb.add_stairs(col, "GH_grand_stair_lower_center", (-215.0, 72.0, 164.5), (-215.0, y_1f, 171.0),
                  width=6.4, step_h=0.25, mat_key="stairs", add_rails=True)

    # --- Iconic Central Structural Columns, Ceiling Rafters & Hanging Grafted Limbs Massing ---
    col_zs = [160.0, 168.0, 176.0, 183.5]
    col_xs = [x_min + gal_w, x_max - gal_w]  # -233.5 and -196.5
    for idx_z, cz in enumerate(col_zs):
        for side_tag, cx in (("W", col_xs[0]), ("E", col_xs[1])):
            wb.add_cylinder(col, f"GH_col_{side_tag}_{idx_z}", (cx, 0.5 * (y_1f + y_ceil), cz),
                            radius=0.65, height=y_ceil - y_1f, segments=12, mat_key="wall")
            wb.add_box(col, f"GH_col_base_{side_tag}_{idx_z}", (cx, y_1f + 0.5, cz), (1.7, 1.0, 1.7), mat_key="wall")
            wb.add_box(col, f"GH_col_cap_{side_tag}_{idx_z}", (cx, y_ceil - 0.6, cz), (1.8, 1.2, 1.8), mat_key="wall")

        wb.add_box(col, f"GH_rafter_tie_{idx_z}", (-215.0, y_ceil - 1.5, cz), (45.0, 0.7, 0.6), mat_key="wood")
        wb.add_box(col, f"GH_rafter_upper_{idx_z}", (-215.0, y_ceil + 1.5, cz), (36.0, 0.6, 0.5), mat_key="wood")
        wb.add_box(col, f"GH_kingpost_{idx_z}", (-215.0, y_ceil + 2.5, cz), (0.5, 6.0, 0.5), mat_key="wood")

        if idx_z in (1, 2):
            for hx_off, drop_len in ((-6.0, 5.5), (0.0, 7.0), (6.0, 5.5)):
                hx = -215.0 + hx_off
                wb.add_cylinder(col, f"GH_hang_chain_{idx_z}_{int(hx_off)}", (hx, y_ceil - 1.5 - drop_len * 0.5, cz),
                                radius=0.08, height=drop_len, segments=8, mat_key="wood")
                wb.add_box(col, f"GH_hang_cluster_{idx_z}_{int(hx_off)}", (hx, y_ceil - 1.5 - drop_len - 0.9, cz),
                           (1.4, 1.8, 1.4), mat_key="roof_deco")

    for px in (-225.0, -215.0, -205.0):
        wb.add_box(col, f"GH_purlin_{int(abs(px))}", (px, y_ceil - 0.6, 170.0), (0.5, 0.6, 29.0), mat_key="wood")

    # High Vaulted Pitched Roof Enclosure (base at Y=88.0, ridge height 7.5m -> peak Y=95.5)
    wb.add_pitched_roof(col, "GH_vaulted_roof", (-215.0, y_ceil, 170.0), 47.6, 31.6, 7.5, axis="Z", mat_key="roof_deco")


def build_sw_lift_b_corridor(col):
    """
    2. SW Lift B Reception Corridor (1F, Y=68.0):
       Connects Grafted Scion Hall SW doorway (-231.0, 68.0, 155.0) cleanly
       to P_04_06_lift_B_bottom (-253.0, 68.0, 112.0) (Elevator B ascending to 3F Rampart Tower SE).
    """
    fy = 68.0
    ch = 5.0
    wall_t = 0.8
    found_base_y = 54.0
    found_h = (fy - 0.6) - found_base_y

    # --- Segment 1: Southward corridor from Hall SW (X=-233.2..-228.8, Z=132.0..155.0) ---
    wb.add_floor(col, "LiftB_corr1_floor", -233.2, -228.8, 132.0, 155.0, fy, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "LiftB_corr1_ceil", -233.2, -228.8, 132.0, 155.0, fy + ch + 0.6, thickness=0.6, mat_key="wall")
    wb.add_wall_segment(col, "LiftB_corr1_wall_E", (-228.8, 132.0), (-228.8, 155.0), fy, ch, thickness=wall_t)
    wb.add_wall_segment(col, "LiftB_corr1_wall_W", (-233.2, 136.4), (-233.2, 155.0), fy, ch, thickness=wall_t)
    wb.add_wall_segment(col, "LiftB_corr1_wall_S", (-233.2, 132.0), (-228.8, 132.0), fy, ch, thickness=wall_t)
    wb.add_box(col, "LiftB_corr1_found", (-231.0, found_base_y + 0.5 * found_h, 143.5), (4.4, found_h, 23.0), mat_key="wall")

    # --- Segment 2: Westward elbow corridor (X=-255.2..-233.2, Z=132.0..136.4) ---
    wb.add_floor(col, "LiftB_corr2_floor", -255.2, -233.2, 132.0, 136.4, fy, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "LiftB_corr2_ceil", -255.2, -233.2, 132.0, 136.4, fy + ch + 0.6, thickness=0.6, mat_key="wall")
    wb.add_wall_segment(col, "LiftB_corr2_wall_N", (-255.2, 136.4), (-233.2, 136.4), fy, ch, thickness=wall_t)
    wb.add_wall_segment(col, "LiftB_corr2_wall_S", (-250.8, 132.0), (-233.2, 132.0), fy, ch, thickness=wall_t)
    wb.add_wall_segment(col, "LiftB_corr2_wall_W", (-255.2, 132.0), (-255.2, 136.4), fy, ch, thickness=wall_t)
    wb.add_box(col, "LiftB_corr2_found", (-244.2, found_base_y + 0.5 * found_h, 134.2), (22.0, found_h, 4.4), mat_key="wall")

    # --- Segment 3: Southward approach to Lift B (X=-255.2..-250.8, Z=116.0..132.0) ---
    wb.add_floor(col, "LiftB_corr3_floor", -255.2, -250.8, 116.0, 132.0, fy, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "LiftB_corr3_ceil", -255.2, -250.8, 116.0, 132.0, fy + ch + 0.6, thickness=0.6, mat_key="wall")
    wb.add_wall_segment(col, "LiftB_corr3_wall_W", (-255.2, 116.0), (-255.2, 132.0), fy, ch, thickness=wall_t)
    wb.add_wall_segment(col, "LiftB_corr3_wall_E", (-250.8, 116.0), (-250.8, 132.0), fy, ch, thickness=wall_t)
    wb.add_box(col, "LiftB_corr3_found", (-253.0, found_base_y + 0.5 * found_h, 124.0), (4.4, found_h, 16.0), mat_key="wall")

    # --- Segment 4: Lift B Reception Chamber & Elevator Shaft Base at P_04_06_lift_B_bottom (-253.0, 68.0, 112.0) ---
    rx_min, rx_max = -256.0, -250.0
    rz_min, rz_max = 109.0, 116.0
    rch = 5.5

    wb.add_floor(col, "LiftB_chamber_floor", rx_min, rx_max, rz_min, rz_max, fy, thickness=0.6, mat_key="floor")
    wb.add_box(col, "LiftB_chamber_found", (-253.0, found_base_y + 0.5 * found_h, 112.5), (6.0, found_h, 7.0), mat_key="wall")

    # Perimeter walls (open North doorway centered at X=-253.0, w=4.0, h=4.5)
    wb.add_wall_segment(col, "LiftB_chamber_wall_S", (rx_min, rz_min), (rx_max, rz_min), fy, rch, thickness=wall_t)
    wb.add_wall_segment(col, "LiftB_chamber_wall_W", (rx_min, rz_min), (rx_min, rz_max), fy, rch, thickness=wall_t)
    wb.add_wall_segment(col, "LiftB_chamber_wall_E", (rx_max, rz_min), (rx_max, rz_max), fy, rch, thickness=wall_t)
    wb.add_wall_with_door(col, "LiftB_chamber_wall_N", (rx_min, rz_max), (rx_max, rz_max), fy, rch,
                          door_w=4.0, door_h=4.5, door_offset_frac=0.5, thickness=wall_t)
    add_door_frame(col, "P_04_06_lift_B_frame", (-253.0, fy, rz_max), 4.0, 4.5, depth=1.1, axis="X", mat_key="interactive")

    # Ceiling collar around the open vertical shaft (shaft opening X=-255..-251, Z=110..114)
    wb.add_floor(col, "LiftB_ceil_N", rx_min, rx_max, 114.0, rz_max, fy + rch + 0.6, thickness=0.6, mat_key="wall")
    wb.add_floor(col, "LiftB_ceil_S", rx_min, rx_max, rz_min, 110.0, fy + rch + 0.6, thickness=0.6, mat_key="wall")
    wb.add_floor(col, "LiftB_ceil_W", rx_min, -255.0, 110.0, 114.0, fy + rch + 0.6, thickness=0.6, mat_key="wall")
    wb.add_floor(col, "LiftB_ceil_E", -251.0, rx_max, 110.0, 114.0, fy + rch + 0.6, thickness=0.6, mat_key="wall")

    # Interactive Elevator B platform marker (top flush at Y=68.0) & pull lever
    wb.add_floor(col, "LiftB_platform_pad", -254.8, -251.2, 110.2, 113.8, fy, thickness=0.22, mat_key="interactive")
    wb.add_box(col, "LiftB_lever_post", (-250.9, fy + 0.75, 115.2), (0.35, 1.5, 0.35), mat_key="interactive")

    # Corridor interior stone ribs for architectural rhythm
    for cz in (148.0, 140.0):
        wb.add_box(col, f"LiftB_rib_s1_{int(cz)}", (-231.0, fy + ch - 0.25, cz), (4.2, 0.5, 0.5), mat_key="wall")
    for cx in (-239.0, -247.0):
        wb.add_box(col, f"LiftB_rib_s2_{int(abs(cx))}", (cx, fy + ch - 0.25, 134.2), (0.5, 0.5, 4.2), mat_key="wall")
    for cz in (126.0, 120.0):
        wb.add_box(col, f"LiftB_rib_s3_{int(cz)}", (-253.0, fy + ch - 0.25, cz), (4.2, 0.5, 0.5), mat_key="wall")


def build_west_stonesword_room(col):
    """
    3. West Stonesword Key Room (1F, Y=68.0):
       Adjacent to West wall of Grafted Scion Hall: X = -248.0 to -238.0 (10m), Z = 158.0 to 168.0 (10m).
       Ceiling H = 6.0 (Y=74.0, pitched roof peak Y=77.2 — cleanly below 2F Warhawk vestibule at Y=82.0).
       Interactive fog gate & Imp Statue at the Grafted Hall doorway (X=-238.0, Z=163.0).
       Contains Misericorde & Iron Whetblade pedestal inside.
    """
    x_min, x_max = -248.0, -238.0
    z_min, z_max = 158.0, 168.0
    fy = 68.0
    ch = 6.0

    wb.add_room_shell(
        col, "WestStoneswordRoom", x_min, x_max, z_min, z_max, fy, ch,
        wall_t=0.8,
        open_sides=("E",),  # Shared with Grafted Hall West wall (doorway at Z=163.0)
        mat_floor="floor", mat_wall="wall", has_roof=True
    )
    wb.add_pitched_roof(col, "WestStoneswordRoom_roof", (-243.0, fy + ch + 0.6, 163.0), 11.0, 11.0, 2.6, axis="X", mat_key="roof_deco")

    # Foundation massing underneath down to Y=58.0
    wb.add_box(col, "WestStoneswordRoom_found", (-243.0, 62.7, 163.0), (10.0, 9.4, 10.0), mat_key="wall")

    # Interactive Fog Gate Frame & Barrier at Grafted Hall West Wall doorway (X=-238.0, Z=163.0)
    add_door_frame(col, "WestStonesword_FogGate_frame", (x_max, fy, 163.0), 2.8, 4.0, depth=1.2, axis="Z", mat_key="interactive")
    wb.add_box(col, "WestStonesword_FogGate_barrier", (x_max, fy + 2.0, 163.0), (0.24, 3.95, 2.75), mat_key="fog")

    # Imp Statue Pedestal & Key Slot beside the Fog Gate on the Grafted Hall 1F side
    wb.add_box(col, "WestImpStatue_plinth", (-236.9, fy + 0.55, 160.8), (0.8, 1.1, 0.8), mat_key="wall")
    wb.add_cylinder(col, "WestImpStatue_body", (-236.9, fy + 1.55, 160.8), 0.28, 1.0, segments=10, mat_key="wall")
    wb.add_box(col, "WestImpStatue_key_slot", (-236.9, fy + 1.35, 161.18), (0.18, 0.32, 0.18), mat_key="interactive")

    # Misericorde & Iron Whetblade Armory Pedestal on West side of room
    wb.add_box(col, "WestStonesword_dais", (-245.5, fy + 0.25, 163.0), (3.0, 0.5, 4.6), mat_key="wall")
    wb.add_box(col, "WestStonesword_armory_table", (-245.7, fy + 0.95, 163.0), (1.8, 0.9, 3.6), mat_key="wood")
    wb.add_box(col, "WestStonesword_Misericorde_pickup", (-245.7, fy + 1.6, 164.0), (0.45, 0.4, 0.45), mat_key="interactive")
    wb.add_box(col, "WestStonesword_IronWhetblade_pickup", (-245.7, fy + 1.6, 162.0), (0.45, 0.4, 0.45), mat_key="interactive")

    # Flanking weapon racks & storage crates
    wb.add_box(col, "WestStonesword_rack_N", (-242.5, fy + 1.0, 167.1), (4.2, 2.0, 0.8), mat_key="wood")
    wb.add_box(col, "WestStonesword_crates_S", (-242.5, fy + 0.65, 159.1), (3.6, 1.3, 1.4), mat_key="wood")


def build_nw_stable_armory_room(col):
    """
    4. NW Stable / Armory Transition Room (1F, Y=68.0):
       X = -226.0 to -196.0 (30m), Z = 185.0 to 195.0 (10m), floor Y=68.0, ceiling H=7.0.
       Bridges Grafted Scion Hall's north exit (X=-215.0, Z=185.0) cleanly
       to P_06_07_stable_to_courtyard (-205.0, 68.0, 195.0) [w=4.5, h=5.5].
    """
    x_min, x_max = -226.0, -196.0
    z_min, z_max = 185.0, 195.0
    fy = 68.0
    ch = 7.0

    frac_n = (-205.0 - x_min) / (x_max - x_min)  # 21 / 30 = 0.7
    wb.add_room_shell(
        col, "NWStableArmory", x_min, x_max, z_min, z_max, fy, ch,
        wall_t=0.9,
        open_sides=("S",),  # Shared with Grafted Hall North wall (doorway at X=-215.0)
        doors={"N": (4.5, 5.5, frac_n)},
        mat_floor="floor", mat_wall="wall", has_roof=True
    )
    # Flat roof deck at Y=75.6 so Zone 05 2F East Cloister & Courtyard stairs pass cleanly above/beside
    wb.add_floor(col, "NWStableArmory_roof", x_min - 0.3, x_max + 0.3, z_min - 0.3, z_max + 0.3, fy + ch + 0.6, thickness=0.5, mat_key="roof_walk")

    # Portal archway frame & threshold pad at P_06_07_stable_to_courtyard (-205.0, 68.0, 195.0)
    add_door_frame(col, "P_06_07_frame", (-205.0, fy, z_max), 4.5, 5.5, depth=1.3, axis="X", mat_key="interactive")
    wb.add_floor(col, "P_06_07_threshold", -207.8, -202.2, 194.5, 196.5, fy, thickness=0.6, mat_key="floor")

    # West Stable Stalls (timber partitions & troughs, X=-225.2..-219.5)
    for idx, sz in enumerate((187.5, 190.5, 193.5)):
        wb.add_box(col, f"Stable_stall_div_{idx}", (-222.5, fy + 1.0, sz), (5.5, 2.0, 0.3), mat_key="wood")
    wb.add_box(col, "Stable_trough_W", (-224.8, fy + 0.45, 190.0), (1.0, 0.9, 7.5), mat_key="wood")

    # East Armory Racks & Supply Crates (X=-200.5..-196.8)
    wb.add_box(col, "Armory_rack_E", (-197.1, fy + 1.15, 190.0), (0.9, 2.3, 6.8), mat_key="wood")
    wb.add_box(col, "Armory_bench_SE", (-199.5, fy + 0.5, 186.5), (3.4, 1.0, 1.4), mat_key="wood")
    wb.add_box(col, "Armory_crates_NE", (-199.2, fy + 0.7, 193.3), (2.6, 1.4, 1.8), mat_key="wood")

    # Interior Structural Beams & Pillars (keeping clear path from (-215, 185) -> (-205, 195))
    for bx in (-219.0, -210.0, -201.0):
        wb.add_box(col, f"Stable_beam_{int(abs(bx))}", (bx, fy + ch - 0.35, 190.0), (0.55, 0.65, 9.2), mat_key="wood")


def build_portrait_room(col):
    """
    5. Side Portrait Room (Chrysalids' Memento / Godfrey Portrait):
       X = -192 to -176 (16m), Z = 162 to 180 (18m), floor Y = 68.0, ceiling H = 6.5 (Y=74.5)
       West wall shared with Grand Hall East wall (doorway at Z=174.5).
       South wall shared with Dining Room (doorway at X=-184.0).
    """
    x_min, x_max = -192.0, -176.0
    z_min, z_max = 162.0, 180.0
    fy = 68.0
    ch = 6.5

    wb.add_room_shell(
        col, "PortraitRoom", x_min, x_max, z_min, z_max, fy, ch,
        wall_t=0.8,
        open_sides=("W",),  # Shared with Grand Hall East wall
        doors={"S": (3.0, 3.8, 0.5)},  # Centered at X=-184.0 into Dining Room
        mat_floor="floor", mat_wall="wall", has_roof=True
    )
    add_door_frame(col, "Portrait_to_Dining_frame", (-184.0, fy, z_min), 3.0, 3.8, depth=1.0, axis="X")

    # Flat roof deck at Y=75.1 so Zone 05 2F East Cloister Bridge passes cleanly above at Y=78.0
    wb.add_floor(col, "PortraitRoom_roof", x_min - 0.3, x_max + 0.3, z_min - 0.3, z_max + 0.3, fy + ch + 0.6, thickness=0.5, mat_key="roof_walk")

    # Godfrey Portrait Frame on East Wall (X = -176.5, Z = 171.0)
    wb.add_box(col, "Godfrey_Portrait_frame", (-176.55, fy + 3.4, 171.0), (0.25, 4.4, 3.4), mat_key="wood")
    wb.add_box(col, "Godfrey_Portrait_canvas", (-176.72, fy + 3.4, 171.0), (0.12, 3.8, 2.8), mat_key="interactive")

    # Chrysalids' Memento shrouded pile / dais in NE corner
    wb.add_box(col, "Chrysalids_dais", (-180.0, fy + 0.3, 176.5), (4.0, 0.6, 3.6), mat_key="wall")
    wb.add_box(col, "Chrysalids_mound", (-179.8, fy + 1.1, 176.7), (2.4, 1.0, 2.2), mat_key="cliff")
    wb.add_cylinder(col, "Chrysalids_memento_marker", (-180.5, fy + 1.75, 175.8), 0.3, 0.6, segments=10, mat_key="interactive")

    wb.add_box(col, "Portrait_table_N", (-186.5, fy + 0.48, 178.4), (4.5, 0.96, 1.4), mat_key="wood")
    for bz in (167.0, 174.0):
        wb.add_box(col, f"Portrait_beam_{int(bz)}", (-184.0, fy + ch - 0.3, bz), (15.4, 0.5, 0.45), mat_key="wood")


def build_dining_kitchen_and_east_passage(col):
    """
    6. Dining / Kitchen Room (Exile & Dog):
       X = -192 to -168 (24m), Z = 138 to 162 (24m), floor Y = 68.0, ceiling H = 6.5 (Y=74.5)
       Includes long banquet table, fireplace alcove, and East passage descending to
       P_06_10_east_gate_passage at (-155.0, 66.0, 132.0).
    """
    x_min, x_max = -192.0, -168.0
    z_min, z_max = 138.0, 162.0
    fy = 68.0
    ch = 6.5

    wb.add_floor(col, "Dining_floor", x_min, x_max, z_min, z_max, fy, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "Dining_ceil", x_min, x_max, z_min, z_max, fy + ch + 0.6, thickness=0.6, mat_key="wall")
    # Flat roof deck at Y=75.1 so Zone 05 2F East Cloister Bridge passes cleanly above at Y=78.0
    wb.add_floor(col, "Dining_roof", x_min - 0.3, x_max + 0.3, z_min - 0.3, z_max + 0.3, fy + ch + 0.6, thickness=0.5, mat_key="roof_walk")

    # Walls
    wb.add_wall_segment(col, "Dining_wall_N_E", (-176.0, z_max), (x_max, z_max), fy, ch, thickness=0.8)
    wb.add_wall_segment(col, "Dining_wall_W_S", (x_min, z_min), (x_min, 155.0), fy, ch, thickness=0.8)
    frac_e = (142.0 - z_min) / (z_max - z_min)  # 4 / 24
    wb.add_wall_with_door(col, "Dining_wall_E", (x_max, z_min), (x_max, z_max), fy, ch,
                          door_w=4.2, door_h=4.8, door_offset_frac=frac_e, thickness=0.8)
    add_door_frame(col, "Dining_to_EastPassage_frame", (x_max, fy, 142.0), 4.2, 4.8, depth=1.0, axis="Z")

    # South wall with Fireplace Alcove cutout at X=-182..-174
    wb.add_wall_segment(col, "Dining_wall_S_W", (x_min, z_min), (-182.0, z_min), fy, ch, thickness=0.8)
    wb.add_wall_segment(col, "Dining_wall_S_E", (-174.0, z_min), (x_max, z_min), fy, ch, thickness=0.8)
    wb.add_wall_segment(col, "Dining_wall_S_hearth_lintel", (-182.0, z_min), (-174.0, z_min), fy + 3.2, ch - 3.2, thickness=0.8)

    wb.add_floor(col, "Dining_hearth_floor", -182.0, -174.0, 135.4, z_min, fy + 0.15, thickness=0.75, mat_key="wall")
    wb.add_wall_segment(col, "Dining_hearth_back", (-182.0, 135.4), (-174.0, 135.4), fy, ch, thickness=0.8)
    wb.add_wall_segment(col, "Dining_hearth_W", (-182.0, 135.4), (-182.0, z_min), fy, ch, thickness=0.8)
    wb.add_wall_segment(col, "Dining_hearth_E", (-174.0, 135.4), (-174.0, z_min), fy, ch, thickness=0.8)
    wb.add_box(col, "Dining_hearth_mantel", (-178.0, fy + 3.1, 138.2), (8.4, 0.45, 0.9), mat_key="wall")
    wb.add_box(col, "Dining_chimney_stack", (-169.5, fy + ch + 3.5, 150.0), (2.4, 7.0, 4.6), mat_key="wall")

    # Long Banquet Table & Benches
    wb.add_box(col, "Dining_banquet_table", (-180.0, fy + 0.48, 150.5), (12.5, 0.96, 2.6), mat_key="wood")
    wb.add_box(col, "Dining_bench_N", (-180.0, fy + 0.28, 152.5), (11.5, 0.56, 0.65), mat_key="wood")
    wb.add_box(col, "Dining_bench_S", (-180.0, fy + 0.28, 148.5), (11.5, 0.56, 0.65), mat_key="wood")

    # Kitchen Butcher Counters & Storage Crates along West Wall
    wb.add_box(col, "Kitchen_counter_W", (-190.6, fy + 0.5, 146.5), (1.8, 1.0, 8.0), mat_key="wood")
    wb.add_box(col, "Kitchen_butcher_block", (-187.5, fy + 0.5, 144.0), (1.8, 1.0, 1.8), mat_key="wood")
    wb.add_box(col, "Kitchen_crates_NW", (-190.2, fy + 0.65, 156.5), (2.2, 1.3, 3.2), mat_key="wood")

    # Interior Structural Pillars & Ceiling Beams
    for px in (-184.0, -176.0):
        for pz in (144.5, 156.0):
            wb.add_box(col, f"Dining_pillar_{int(abs(px))}_{int(pz)}", (px, fy + ch * 0.5, pz), (0.85, ch, 0.85), mat_key="wall")
        wb.add_box(col, f"Dining_beam_{int(abs(px))}", (px, fy + ch - 0.3, 150.0), (0.55, 0.6, 23.2), mat_key="wood")

    # --- East Gate Passage descending from Dining Room (X=-168, Y=68, Z=142) to P_06_10_east_gate_passage (-155.0, 66.0, 132.0) ---
    wb.add_floor(col, "EastPass_seg1_floor", -168.0, -161.0, 139.75, 144.25, 68.0, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "EastPass_seg1_ceil", -168.0, -161.0, 139.75, 144.25, 74.1, thickness=0.6, mat_key="wall")
    wb.add_wall_segment(col, "EastPass_seg1_wall_N", (-168.0, 144.25), (-161.0, 144.25), 68.0, 5.5, thickness=0.8)
    wb.add_wall_segment(col, "EastPass_seg1_wall_S", (-168.0, 139.75), (-161.0, 139.75), 68.0, 5.5, thickness=0.8)

    wb.add_stairs(col, "EastPass_stairs", (-161.0, 68.0, 142.0), (-155.0, 66.0, 142.0),
                  width=4.5, step_h=0.25, mat_key="stairs", add_rails=False)
    wb.add_wall_segment(col, "EastPass_stairs_wall_N", (-161.0, 144.25), (-152.75, 144.25), 66.0, 7.5, thickness=0.8)
    wb.add_wall_segment(col, "EastPass_stairs_wall_S", (-161.0, 139.75), (-157.25, 139.75), 66.0, 7.5, thickness=0.8)
    wb.add_floor(col, "EastPass_stairs_ceil", -161.0, -152.75, 139.75, 144.25, 74.1, thickness=0.6, mat_key="wall")

    wb.add_floor(col, "EastPass_seg3_floor", -157.25, -152.75, 131.5, 144.25, 66.0, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "EastPass_seg3_ceil", -157.25, -152.75, 131.5, 139.75, 72.1, thickness=0.6, mat_key="wall")
    wb.add_wall_segment(col, "EastPass_seg3_wall_W", (-157.25, 131.5), (-157.25, 139.75), 66.0, 5.5, thickness=0.8)
    wb.add_wall_segment(col, "EastPass_seg3_wall_E", (-152.75, 131.5), (-152.75, 144.25), 66.0, 7.5, thickness=0.8)

    add_door_frame(col, "P_06_10_frame", (-155.0, 66.0, 132.0), 4.5, 5.5, depth=1.2, axis="X")


def build_white_corridor_cellar(col):
    """
    7. Ground Floor White Corridor Stonesword Cellar (Y=60.0):
       Directly beneath Grafted Hall & East wing:
       - Main East Vaulted Cellar: X = -196 to -170 (26m), Z = 140 to 166 (26m), floor Y = 60.0, H = 6.5
       - Ground Floor White Corridor extension running West directly beneath Grafted Hall:
         X = -216 to -196 (20m), Z = 156 to 164 (8m), floor Y = 60.0, H = 6.0
       Accessible via stone staircase descending from Grafted Hall 1F (Y=68.0 -> 60.0)
       with Imp Statue & fog gate marker, housing Godslayer's Seal & Godskin Prayerbook.
    """
    x_min, x_max = -196.0, -170.0
    z_min, z_max = 140.0, 166.0
    fy = 60.0
    ch = 6.5

    # --- Main East Cellar ---
    wb.add_floor(col, "Cellar_floor", x_min, x_max, z_min, z_max, fy, thickness=0.8, mat_key="crypt")

    # Ceiling split cleanly around stairwell cutout (X=-196..-192, Z=160.5..166.0)
    wb.add_floor(col, "Cellar_ceil_main_E", -192.0, x_max, z_min, z_max, fy + ch + 0.6, thickness=0.6, mat_key="wall")
    wb.add_floor(col, "Cellar_ceil_W_S", x_min, -192.0, z_min, 160.5, fy + ch + 0.6, thickness=0.6, mat_key="wall")

    # Outer Perimeter Walls (West wall opens at Z=156..164 into the Ground Floor White Corridor)
    wb.add_wall_segment(col, "Cellar_wall_S", (x_min, z_min), (x_max, z_min), fy, ch, thickness=0.9, mat_key="crypt")
    wb.add_wall_segment(col, "Cellar_wall_E", (x_max, z_min), (x_max, z_max), fy, ch, thickness=0.9, mat_key="crypt")
    wb.add_wall_segment(col, "Cellar_wall_W_S", (x_min, z_min), (x_min, 156.0), fy, ch, thickness=0.9, mat_key="crypt")
    wb.add_wall_segment(col, "Cellar_wall_W_N", (x_min, 164.0), (x_min, z_max), fy, ch, thickness=0.9, mat_key="crypt")
    wb.add_wall_segment(col, "Cellar_wall_N_E", (-192.0, z_max), (x_max, z_max), fy, ch, thickness=0.9, mat_key="crypt")

    # --- Ground Floor White Corridor beneath Grafted Hall (X=-216..-196, Z=156..164, Y=60.0) ---
    wc_x_min, wc_x_max = -216.0, x_min
    wc_z_min, wc_z_max = 156.0, 164.0
    wc_ch = 6.0
    wb.add_floor(col, "WhiteCorridor_floor", wc_x_min, wc_x_max, wc_z_min, wc_z_max, fy, thickness=0.8, mat_key="floor")
    wb.add_floor(col, "WhiteCorridor_ceil", wc_x_min, wc_x_max, wc_z_min, wc_z_max, fy + wc_ch + 0.6, thickness=0.6, mat_key="wall")
    wb.add_wall_segment(col, "WhiteCorridor_wall_N", (wc_x_min, wc_z_max), (wc_x_max, wc_z_max), fy, wc_ch, thickness=0.8, mat_key="wall")
    wb.add_wall_segment(col, "WhiteCorridor_wall_S", (wc_x_min, wc_z_min), (wc_x_max, wc_z_min), fy, wc_ch, thickness=0.8, mat_key="wall")
    wb.add_wall_segment(col, "WhiteCorridor_wall_W", (wc_x_min, wc_z_min), (wc_x_min, wc_z_max), fy, wc_ch, thickness=0.8, mat_key="wall")

    # White Corridor arched ribs & colonnade pilasters
    for wx in (-211.0, -205.0, -199.0):
        wb.add_box(col, f"WhiteCorridor_rib_{int(abs(wx))}", (wx, fy + wc_ch - 0.3, 160.0), (0.6, 0.6, 7.6), mat_key="wall")

    # --- Descending Stone Staircase from Grafted Hall 1F (Y=68.0 -> 60.0) ---
    wb.add_stairs(col, "Cellar_entry_stairs", (-194.0, 68.0, 171.0), (-194.0, fy, 159.0),
                  width=3.2, step_h=0.25, mat_key="stairs", add_rails=False)

    # Underground Stairwell Shaft Walls (Z=166..171.5, Y=60..68)
    wb.add_wall_segment(col, "Cellar_shaft_W", (-196.0, 166.0), (-196.0, 171.5), fy, 8.0, thickness=0.6, mat_key="crypt")
    wb.add_wall_segment(col, "Cellar_shaft_E", (-192.0, 166.0), (-192.0, 171.5), fy, 8.0, thickness=0.6, mat_key="crypt")
    wb.add_wall_segment(col, "Cellar_shaft_N", (-196.0, 171.5), (-192.0, 171.5), fy, 8.0, thickness=0.6, mat_key="crypt")

    # 1F Guardrail around stairwell cutout (open on North at Z=171.5 for entry)
    wb.add_wall_segment(col, "Cellar_1F_rail_W", (-196.0, 160.5), (-196.0, 171.5), 68.0, 1.1, thickness=0.35, mat_key="wall")
    wb.add_wall_segment(col, "Cellar_1F_rail_S", (-196.0, 160.5), (-192.0, 160.5), 68.0, 1.1, thickness=0.35, mat_key="wall")

    # --- Stonesword Key Fog Gate Vestibule & Imp Statue (sealing the White Corridor treasure chamber) ---
    wb.add_wall_with_door(col, "WhiteCorridor_fog_wall", (x_min, wc_z_min), (x_min, wc_z_max), fy, wc_ch,
                          door_w=2.8, door_h=3.8, door_offset_frac=0.5, thickness=0.7, mat_key="crypt")
    add_door_frame(col, "Cellar_FogGate_frame", (x_min, fy, 160.0), 2.8, 3.8, depth=0.9, axis="Z", mat_key="interactive")
    wb.add_box(col, "Cellar_FogGate_barrier", (x_min, fy + 1.9, 160.0), (0.22, 3.75, 2.75), mat_key="fog")

    # Imp Statue Pedestal & Key Slot beside the Fog Gate on the stair landing
    wb.add_box(col, "Cellar_ImpStatue_plinth", (-194.9, fy + 0.55, 157.8), (0.8, 1.1, 0.8), mat_key="wall")
    wb.add_cylinder(col, "Cellar_ImpStatue_body", (-194.9, fy + 1.55, 157.8), 0.28, 1.0, segments=10, mat_key="wall")
    wb.add_box(col, "Cellar_ImpStatue_key_slot", (-194.9, fy + 1.35, 158.18), (0.18, 0.32, 0.18), mat_key="interactive")

    # Godslayer's Seal & Godskin Prayerbook Treasure Chests at West end of White Corridor
    wb.add_box(col, "WhiteCorridor_altar_dais", (-213.5, fy + 0.3, 160.0), (3.2, 0.6, 5.6), mat_key="wall")
    wb.add_box(col, "Cellar_GodslayersSeal_chest", (-213.8, fy + 1.0, 161.4), (1.3, 0.85, 1.8), mat_key="wood")
    wb.add_box(col, "Cellar_GodslayersSeal_pickup", (-213.8, fy + 1.6, 161.4), (0.45, 0.4, 0.45), mat_key="interactive")

    wb.add_box(col, "Cellar_GodskinPrayerbook_chest", (-213.8, fy + 1.0, 158.6), (1.3, 0.85, 1.8), mat_key="wood")
    wb.add_box(col, "Cellar_GodskinPrayerbook_pickup", (-213.8, fy + 1.6, 158.6), (0.45, 0.4, 0.45), mat_key="interactive")

    # --- East Cellar Vaulted Columns & Storage Massing ---
    for cx in (-186.0, -176.5):
        for cz in (146.5, 155.5, 161.5):
            wb.add_box(col, f"Cellar_col_{int(abs(cx))}_{int(cz)}", (cx, fy + ch * 0.5, cz), (1.1, ch, 1.1), mat_key="crypt")
            wb.add_box(col, f"Cellar_col_cap_{int(abs(cx))}_{int(cz)}", (cx, fy + ch - 0.35, cz), (1.5, 0.7, 1.5), mat_key="wall")

    for cz in (146.5, 155.5, 161.5):
        wb.add_box(col, f"Cellar_rib_{int(cz)}", (-181.0, fy + ch - 0.3, cz), (21.0, 0.5, 0.6), mat_key="wall")

    wb.add_box(col, "Cellar_rack_N", (-181.0, fy + 1.1, 164.8), (6.0, 2.2, 0.9), mat_key="wood")
    wb.add_box(col, "Cellar_crates_SW", (-193.0, fy + 0.7, 142.5), (3.5, 1.4, 2.8), mat_key="wood")


def verify_portal_elevations():
    """Raycast downward at each Zone 06 portal (x, z) from y+1.5m to verify exact walkable ground Y."""
    portals = {
        "P_04_06_lift_B_bottom":         (-253.0, 68.0, 112.0),
        "P_04_06_warhawk_to_grafted_2f": (-240.0, 82.0, 175.0),
        "P_05_06_chapel_to_grafted_2f":  (-200.0, 76.0, 155.0),
        "P_06_07_stable_to_courtyard":   (-205.0, 68.0, 195.0),
        "P_06_10_east_gate_passage":     (-155.0, 66.0, 132.0),
    }
    depsgraph = bpy.context.evaluated_depsgraph_get()
    all_ok = True
    for name, (px, expected_y, pz) in portals.items():
        # Blender coords: (x, z, y)
        origin = Vector((px, pz, expected_y + 1.5))
        direction = Vector((0.0, 0.0, -1.0))
        hit, loc, _norm, _idx, obj, _mat = bpy.context.scene.ray_cast(depsgraph, origin, direction, distance=4.0)
        if hit and abs(loc.z - expected_y) < 0.05:
            print(f"[PORTAL OK] {name}: expected Y={expected_y:.2f}, hit Y={loc.z:.2f} on {obj.name}")
        else:
            all_ok = False
            hit_str = f"Y={loc.z:.2f} on {obj.name}" if hit else "NO HIT"
            print(f"[PORTAL MISMATCH] {name}: expected Y={expected_y:.2f}, got {hit_str}")
    if not all_ok:
        raise RuntimeError("One or more Zone 06 portals failed ground elevation verification!")


def main():
    col = wb.reset_scene("zone_06_grafted_hall")
    build_grafted_hall(col)
    build_sw_lift_b_corridor(col)
    build_west_stonesword_room(col)
    build_nw_stable_armory_room(col)
    build_portrait_room(col)
    build_dining_kitchen_and_east_passage(col)
    build_white_corridor_cellar(col)

    bpy.context.view_layer.update()
    verify_portal_elevations()

    wb.export_zone(
        "zone_06",
        os.path.join(wb_repo_root(), "assets", "architecture", "stormveil"),
        portals_verified=[
            "P_04_06_lift_B_bottom",
            "P_04_06_warhawk_to_grafted_2f",
            "P_05_06_chapel_to_grafted_2f",
            "P_06_07_stable_to_courtyard",
            "P_06_10_east_gate_passage",
        ],
        runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "stormveil"),
    )


if __name__ == "__main__":
    main()
