"""
Zone 05: Rooftop Traversal Network, Claw Talisman Watchtower, Rogier's Chapel (2F),
         NW Depths Vertical Ladder Chamber, 2F Mimic's Veil SE Treasure Room,
         and 2F East Cloister Bridge to Courtyard.
Stormveil Castle (m10_00_00_00) Architectural Whitebox v2 — Blender

Elden Ring coordinates: (X=East, Y=Up, Z=North) in meters.
Positioned cleanly clear of Zone 06 (Grafted Scion Hall X=-238..-192, Z=155..185, Y=68..95.5).
"""
import os
import sys

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import whitebox_kit as wb


def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


BASE_Y_CHAPEL = 68.0
BASE_Y_ROOF = 75.0  # Clears Zone 06 Lift B corridors (Y=68..73.6) cleanly


def add_hollow_keep_base(col, name, x_min, x_max, z_min, z_max, y_bot, y_top, wall_t=1.2, mat_key="wall"):
    """Build 4 solid masonry perimeter walls + corner buttresses supporting a castle roof."""
    h = y_top - y_bot
    if h <= 0.2:
        return
    wb.add_wall_segment(col, f"{name}_W", (x_min, z_min), (x_min, z_max), y_bot, h, wall_t, mat_key)
    wb.add_wall_segment(col, f"{name}_E", (x_max, z_min), (x_max, z_max), y_bot, h, wall_t, mat_key)
    wb.add_wall_segment(col, f"{name}_S", (x_min, z_min), (x_max, z_min), y_bot, h, wall_t, mat_key)
    wb.add_wall_segment(col, f"{name}_N", (x_min, z_max), (x_max, z_max), y_bot, h, wall_t, mat_key)

    cy = 0.5 * (y_bot + y_top)
    for tag, (bx, bz) in (
        ("SW", (x_min, z_min)),
        ("SE", (x_max, z_min)),
        ("NW", (x_min, z_max)),
        ("NE", (x_max, z_max)),
    ):
        wb.add_box(col, f"{name}_buttress_{tag}", (bx, cy, bz), (1.8, h, 1.8), mat_key=mat_key)


def add_gothic_window_wall(col, name, x_fixed, z_start, z_end, y_bot, y_top,
                           n_bays=4, win_w=2.0, sill_h=2.5, win_h=7.2, thickness=1.0, mat_key="wall"):
    """Build a North-South Gothic church wall with tall arched window openings and exterior buttresses."""
    total_len = z_end - z_start
    bay_len = total_len / n_bays
    total_h = y_top - y_bot

    for i in range(n_bays):
        bz0 = z_start + i * bay_len
        bz1 = bz0 + bay_len
        bm = 0.5 * (bz0 + bz1)
        wz0 = bm - 0.5 * win_w
        wz1 = bm + 0.5 * win_w

        wb.add_wall_segment(col, f"{name}_bay{i}_pierS", (x_fixed, bz0), (x_fixed, wz0), y_bot, total_h, thickness, mat_key)
        wb.add_wall_segment(col, f"{name}_bay{i}_pierN", (x_fixed, wz1), (x_fixed, bz1), y_bot, total_h, thickness, mat_key)
        wb.add_wall_segment(col, f"{name}_bay{i}_sill", (x_fixed, wz0), (x_fixed, wz1), y_bot, sill_h, thickness, mat_key)

        arch_base_y = y_bot + sill_h + win_h
        if y_top > arch_base_y + 0.1:
            shoulder_h = 1.0
            shoulder_w = win_w * 0.25
            wb.add_wall_segment(col, f"{name}_bay{i}_archS", (x_fixed, wz0), (x_fixed, wz0 + shoulder_w),
                                arch_base_y - shoulder_h, shoulder_h, thickness, mat_key)
            wb.add_wall_segment(col, f"{name}_bay{i}_archN", (x_fixed, wz1 - shoulder_w), (x_fixed, wz1),
                                arch_base_y - shoulder_h, shoulder_h, thickness, mat_key)
            wb.add_wall_segment(col, f"{name}_bay{i}_lintel", (x_fixed, wz0), (x_fixed, wz1),
                                arch_base_y, y_top - arch_base_y, thickness, mat_key)

    cy = 0.5 * (y_bot + y_top)
    for i in range(n_bays + 1):
        pz = z_start + i * bay_len
        wb.add_box(col, f"{name}_pilaster_{i}", (x_fixed, cy, pz), (1.8, total_h, 1.1), mat_key=mat_key)


def build_entry_and_rooftops(col):
    """
    1. Entry Roof Landing from Rampart Tower (P_04_05_roof_jump_east)
       and 4 walkable pitched/terraced castle roofs (Roofs A, B, C, D)
       stepping East and South across jumpable 2.5m-3.0m gaps (clear of Zone 06).
    """
    # --- Entry Landing from Rampart Tower: P_04_05_roof_jump_east (-250.0, 98.5, 145.0), w=5.0, h=5.0 ---
    wb.add_floor(col, "Entry_Rampart_Landing", -250.8, -248.0, 142.0, 148.0, top_y=98.5, thickness=0.8, mat_key="floor")
    add_hollow_keep_base(col, "Entry_Rampart_Support", -250.6, -248.2, 142.2, 147.8, BASE_Y_ROOF, 97.7, wall_t=0.9)
    wb.add_wall_segment(col, "Entry_Parapet_S", (-250.8, 142.0), (-248.0, 142.0), 98.5, 1.2, 0.5, mat_key="wall")
    wb.add_wall_segment(col, "Entry_Parapet_N", (-250.8, 148.0), (-248.0, 148.0), 98.5, 1.2, 0.5, mat_key="wall")
    wb.add_floor(col, "Entry_StepDown_Ledge", -248.2, -246.4, 143.5, 146.5, top_y=96.8, thickness=0.4, mat_key="wood")

    # --- Roof A: X=-248 to -234 (14m), Z=138 to 154 (16m), eave Y=95.0, ridge +2.5m (Y=97.5) ---
    add_hollow_keep_base(col, "RoofA_Building", -248.0, -234.0, 138.0, 154.0, BASE_Y_ROOF, 95.0, wall_t=1.2)
    wb.add_floor(col, "RoofA_EaveDeck", -248.2, -233.8, 137.8, 154.2, top_y=95.0, thickness=0.6, mat_key="roof_walk")
    wb.add_pitched_roof(col, "RoofA_Pitched", (-241.0, 95.0, 146.0), 11.2, 15.6, ridge_h=2.5, axis="Z", mat_key="roof_walk")
    wb.add_floor(col, "RoofA_Gutter_W", -248.2, -246.4, 138.0, 154.0, top_y=95.05, thickness=0.3, mat_key="roof_walk")
    wb.add_floor(col, "RoofA_Gutter_E", -235.6, -233.8, 138.0, 154.0, top_y=95.05, thickness=0.3, mat_key="roof_walk")
    wb.add_box(col, "RoofA_Chimney", (-245.5, 97.5, 152.0), (1.8, 5.0, 1.8), mat_key="wall")
    wb.add_box(col, "RoofA_RidgeCap", (-241.0, 97.6, 146.0), (0.6, 0.3, 15.6), mat_key="roof_deco")

    # --- Roof B: X=-231 to -217.5 (13.5m), Z=133 to 148 (15m), eave Y=91.5, ridge +2.5m (Y=94.0) ---
    add_hollow_keep_base(col, "RoofB_Building", -231.0, -217.5, 133.0, 148.0, BASE_Y_ROOF, 91.5, wall_t=1.2)
    wb.add_floor(col, "RoofB_EaveDeck", -231.0, -217.5, 133.0, 148.0, top_y=91.5, thickness=0.6, mat_key="roof_walk")
    wb.add_pitched_roof(col, "RoofB_Pitched", (-224.25, 91.5, 140.5), 10.6, 13.4, ridge_h=2.5, axis="Z", mat_key="roof_walk")
    wb.add_floor(col, "RoofB_Gutter_W", -231.0, -229.2, 133.0, 148.0, top_y=91.55, thickness=0.3, mat_key="roof_walk")
    wb.add_floor(col, "RoofB_Gutter_E", -219.3, -217.5, 133.0, 148.0, top_y=91.55, thickness=0.3, mat_key="roof_walk")
    wb.add_floor(col, "RoofB_South_JumpLedge", -230.0, -222.0, 131.5, 133.8, top_y=92.2, thickness=0.5, mat_key="roof_walk")
    wb.add_box(col, "RoofB_RidgeCap", (-224.25, 94.1, 140.5), (0.6, 0.3, 13.4), mat_key="roof_deco")

    # --- Roof C (Claw Talisman Approach, South of Roof A): X=-248 to -235, Z=119 to 133, eave Y=92.5 ---
    add_hollow_keep_base(col, "RoofC_Building", -248.0, -235.0, 119.0, 133.0, BASE_Y_ROOF, 92.5, wall_t=1.2)
    wb.add_floor(col, "RoofC_EaveDeck", -248.0, -235.0, 119.0, 133.0, top_y=92.5, thickness=0.6, mat_key="roof_walk")
    wb.add_pitched_roof(col, "RoofC_Pitched", (-241.5, 92.5, 126.0), 10.2, 11.4, ridge_h=2.4, axis="Z", mat_key="roof_walk")
    wb.add_floor(col, "RoofC_Gutter_S", -248.0, -235.0, 119.0, 120.6, top_y=92.55, thickness=0.3, mat_key="roof_walk")
    wb.add_floor(col, "RoofC_Gutter_N", -248.0, -235.0, 131.4, 133.0, top_y=92.55, thickness=0.3, mat_key="roof_walk")
    wb.add_floor(col, "RoofC_Gutter_E", -236.6, -235.0, 119.0, 133.0, top_y=92.55, thickness=0.3, mat_key="roof_walk")
    wb.add_box(col, "RoofC_RidgeCap", (-241.5, 95.0, 126.0), (0.6, 0.3, 11.4), mat_key="roof_deco")
    wb.add_cylinder(col, "RoofC_WestTurret", (-247.5, 94.5, 126.0), 1.3, 6.0, segments=12, mat_key="wall")
    wb.add_box(col, "RoofC_WestTurret_Cap", (-247.5, 97.9, 126.0), (2.2, 1.0, 2.2), mat_key="roof_deco")

    # --- Roof D (South-East Terrace Roof, South of Chapel): X=-213 to -199, Z=113 to 126, eave Y=89.5 ---
    add_hollow_keep_base(col, "RoofD_Building", -213.0, -199.0, 113.0, 126.0, BASE_Y_CHAPEL, 89.5, wall_t=1.2)
    wb.add_floor(col, "RoofD_EaveDeck", -213.0, -199.0, 113.0, 126.0, top_y=89.5, thickness=0.6, mat_key="roof_walk")
    wb.add_pitched_roof(col, "RoofD_Pitched", (-206.0, 89.5, 119.5), 11.2, 10.6, ridge_h=2.2, axis="X", mat_key="roof_walk")
    wb.add_floor(col, "RoofD_Gutter_W", -213.0, -211.2, 113.0, 126.0, top_y=89.55, thickness=0.3, mat_key="roof_walk")
    wb.add_floor(col, "RoofD_Gutter_N", -213.0, -199.0, 124.2, 126.0, top_y=89.55, thickness=0.3, mat_key="roof_walk")
    wb.add_battlement_parapet(col, "RoofD_Parapet_E", (-199.0, 113.0), (-199.0, 126.0), 89.5, wall_h=1.0, merlon_h=0.7)
    wb.add_battlement_parapet(col, "RoofD_Parapet_S", (-213.0, 113.0), (-199.0, 113.0), 89.5, wall_h=1.0, merlon_h=0.7)
    wb.add_box(col, "RoofD_RidgeCap", (-206.0, 91.8, 119.5), (11.2, 0.3, 0.6), mat_key="roof_deco")


def build_claw_talisman_watchtower(col):
    """
    2. Claw Talisman Watchtower at (-228, 93.5..106.5, 120):
       Isolated 8m x 8m square stone tower beside Roof C & Roof B with
       an exterior orange interactive ladder on North face (Y=93.5 -> Y=106.5).
    """
    cx, cz = -228.0, 120.0
    x_min, x_max = cx - 4.0, cx + 4.0  # -232 to -224
    z_min, z_max = cz - 4.0, cz + 4.0  # 116 to 124
    deck_y = 106.5

    add_hollow_keep_base(col, "Watchtower_Shaft", x_min, x_max, z_min, z_max, BASE_Y_ROOF, deck_y, wall_t=1.0)
    wb.add_floor(col, "Watchtower_Pinnacle_Deck", x_min, x_max, z_min, z_max, top_y=deck_y, thickness=0.8, mat_key="floor")

    wb.add_floor(col, "Watchtower_Ladder_Ledge", cx - 3.6, cx + 3.6, z_max - 0.4, z_max + 0.8, top_y=93.5, thickness=0.6, mat_key="roof_walk")
    for bx in (cx - 2.6, cx, cx + 2.6):
        wb.add_box(col, f"Watchtower_Corbel_{int(abs(bx))}", (bx, 92.4, z_max + 0.4), (0.7, 1.6, 1.0), mat_key="wall")

    wb.add_ladder(col, "Watchtower_Claw", (cx, 93.5, z_max + 0.25), height=13.0, width=1.0, facing_deg=0.0)

    wb.add_battlement_parapet(col, "Watchtower_Parapet_S", (x_min, z_min), (x_max, z_min), deck_y, wall_h=1.1, merlon_h=0.8, thickness=0.65)
    wb.add_battlement_parapet(col, "Watchtower_Parapet_W", (x_min, z_min), (x_min, z_max), deck_y, wall_h=1.1, merlon_h=0.8, thickness=0.65)
    wb.add_battlement_parapet(col, "Watchtower_Parapet_E", (x_max, z_min), (x_max, z_max), deck_y, wall_h=1.1, merlon_h=0.8, thickness=0.65)
    wb.add_battlement_parapet(col, "Watchtower_Parapet_NW", (x_min, z_max), (cx - 0.9, z_max), deck_y, wall_h=1.1, merlon_h=0.8, thickness=0.65)
    wb.add_battlement_parapet(col, "Watchtower_Parapet_NE", (cx + 0.9, z_max), (x_max, z_max), deck_y, wall_h=1.1, merlon_h=0.8, thickness=0.65)

    wb.add_box(col, "Claw_Talisman_Chest", (cx, deck_y + 0.45, cz - 1.8), (1.1, 0.9, 0.7), mat_key="interactive")


def build_nw_depths_ladder_chamber(col, x_min, z_max, floor_y, loft_y):
    """
    4. North-West Vertical Ladder Chamber at P_05_10_depths_ladder_top (-206.0, 78.0, 151.0):
       Aligned with Zone 10's 46m vertical ladder shaft (X=-210.5..-207.5, Z=149.5..152.5),
       completely South of Grafted Scion Hall (Z=155..185).
    """
    shaft_x0, shaft_x1 = -210.5, -207.5
    shaft_z0, shaft_z1 = 149.5, 152.5
    chamber_x_east = -202.5
    chamber_z_south = 148.0
    ceil_y = loft_y - 0.6  # 83.4m

    # Partitioned NW floor slabs around the 3.0m x 3.0m open vertical shaft (top_y = 78.0)
    wb.add_floor(col, "LadderChamber_Floor_W", x_min, shaft_x0, chamber_z_south, z_max, top_y=floor_y, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "LadderChamber_Floor_S", shaft_x0, shaft_x1, chamber_z_south, shaft_z0, top_y=floor_y, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "LadderChamber_Floor_N", shaft_x0, shaft_x1, shaft_z1, z_max, top_y=floor_y, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "LadderChamber_Floor_E_Landing", shaft_x1, chamber_x_east, chamber_z_south, z_max, top_y=floor_y, thickness=0.6, mat_key="floor")

    # Protective stone curbs on W, S, N rims (East edge open for ladder exit at P_05_10)
    curb_h, curb_t = 0.9, 0.35
    wb.add_wall_segment(col, "DepthsShaft_Curb_W", (shaft_x0 - 0.18, shaft_z0 - 0.2), (shaft_x0 - 0.18, shaft_z1 + 0.2), floor_y, curb_h, curb_t, mat_key="wall")
    wb.add_wall_segment(col, "DepthsShaft_Curb_S", (shaft_x0 - 0.2, shaft_z0 - 0.18), (shaft_x1 + 0.15, shaft_z0 - 0.18), floor_y, curb_h, curb_t, mat_key="wall")
    wb.add_wall_segment(col, "DepthsShaft_Curb_N", (shaft_x0 - 0.2, shaft_z1 + 0.18), (shaft_x1 + 0.15, shaft_z1 + 0.18), floor_y, curb_h, curb_t, mat_key="wall")

    # Partition walls (Y=78.0..83.4) with South archway opening into Rogier's Chapel nave
    wall_h = ceil_y - floor_y
    wb.add_wall_segment(col, "LadderChamber_Part_E", (chamber_x_east, chamber_z_south), (chamber_x_east, z_max - 0.5), floor_y, wall_h, 0.5, mat_key="wall")
    part_len = chamber_x_east - x_min  # 13.0m
    door_frac = (-205.5 - x_min) / part_len
    wb.add_wall_with_door(col, "LadderChamber_Part_S", (x_min, chamber_z_south), (chamber_x_east, chamber_z_south),
                          y_bottom=floor_y, height=wall_h, door_w=3.4, door_h=4.2,
                          door_offset_frac=door_frac, thickness=0.6, mat_key="wall")


def build_mimics_veil_se_room(col, x_chapel_east, floor_y):
    """
    5. 2F Mimic's Veil SE Treasure Room & Overlook Balcony:
       X=-193.0..-181.0, Z=125.0..137.0 (cleanly South of Zone 06 Dining Z=138..162), floor Y=78.0.
    """
    rx0, rx1 = x_chapel_east, -181.0
    rz0, rz1 = 125.0, 137.0
    ceil_h = 7.5
    roof_y = floor_y + ceil_h + 0.6  # 86.1

    add_hollow_keep_base(col, "MimicsVeil_Foundation", rx0, rx1, rz0, rz1, BASE_Y_CHAPEL, floor_y - 0.6, wall_t=1.0)

    wb.add_room_shell(
        col, "MimicsVeil_Room",
        rx0, rx1, rz0, rz1,
        floor_y=floor_y, ceiling_h=ceil_h, wall_t=0.9,
        open_sides=("W",),
        doors={"E": (3.0, 4.2, 0.5)},
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )

    wb.add_battlement_parapet(col, "MimicsVeil_RoofParapet_E", (rx1, rz0), (rx1, rz1), roof_y, wall_h=0.9, merlon_h=0.6, thickness=0.6)
    wb.add_battlement_parapet(col, "MimicsVeil_RoofParapet_S", (rx0, rz0), (rx1, rz0), roof_y, wall_h=0.9, merlon_h=0.6, thickness=0.6)
    wb.add_battlement_parapet(col, "MimicsVeil_RoofParapet_N", (rx0, rz1), (rx1, rz1), roof_y, wall_h=0.9, merlon_h=0.6, thickness=0.6)

    for tag, (px, pz) in (
        ("NW", (-190.0, 134.5)), ("NE", (-183.5, 134.5)),
        ("SW", (-190.0, 127.5)), ("SE", (-183.5, 127.5)),
    ):
        wb.add_cylinder(col, f"MimicsVeil_Pillar_{tag}", (px, floor_y + 0.5 * ceil_h, pz),
                        radius=0.45, height=ceil_h, segments=12, mat_key="wall")
        wb.add_box(col, f"MimicsVeil_PillarBase_{tag}", (px, floor_y + 0.3, pz), (1.2, 0.6, 1.2), mat_key="wall")

    wb.add_floor(col, "MimicsVeil_Chest_Dais", -189.0, -185.0, 126.0, 129.0, top_y=floor_y + 0.35, thickness=0.35, mat_key="boss")
    wb.add_box(col, "Mimics_Veil_Chest", (-187.0, floor_y + 0.80, 127.4), (1.3, 0.9, 0.8), mat_key="interactive")
    wb.add_box(col, "MimicsVeil_North_Table", (-187.0, floor_y + 0.55, 135.2), (3.8, 1.1, 1.2), mat_key="wood")

    bx0, bx1 = rx1, -176.5
    wb.add_floor(col, "MimicsVeil_Overlook_Balcony", bx0, bx1, rz0, rz1, top_y=floor_y, thickness=0.6, mat_key="floor")
    pier_h = (floor_y - 0.6) - BASE_Y_CHAPEL
    for idx, pz in enumerate((126.0, 131.0, 136.0)):
        wb.add_box(col, f"MimicsVeil_Balcony_Pier_{idx}", (bx1 + 0.7, BASE_Y_CHAPEL + 0.5 * pier_h, pz),
                   (1.4, pier_h, 1.4), mat_key="wall")
        wb.add_box(col, f"MimicsVeil_Balcony_Corbel_{idx}", (0.5 * (bx0 + bx1), floor_y - 1.2, pz),
                   (bx1 - bx0, 1.2, 1.0), mat_key="wall")
    wb.add_battlement_parapet(col, "MimicsVeil_Balcony_Parapet_E", (bx1, rz0), (bx1, rz1), floor_y, wall_h=1.0, merlon_h=0.5, thickness=0.55)
    wb.add_battlement_parapet(col, "MimicsVeil_Balcony_Parapet_S", (bx0, rz0), (bx1, rz0), floor_y, wall_h=1.0, merlon_h=0.5, thickness=0.55)
    wb.add_battlement_parapet(col, "MimicsVeil_Balcony_Parapet_N", (bx0, rz1), (bx1, rz1), floor_y, wall_h=1.0, merlon_h=0.5, thickness=0.55)


def build_rogiers_chapel(col):
    """
    3. Rogier's Chapel (Stormveil Church, 2F):
       X=-215.5 to -193.0 (22.5m), Z=128.0 to 154.5 (26.5m), floor Y=78.0, roof eave Y=91.0.
       Completely South of Grafted Scion Hall (Z=155..185):
       - North wall (Z=154.5) links to P_05_06_chapel_to_grafted_2f (-200.0, 76.0, 155.0)
       - NW shaft chamber links to P_05_10_depths_ladder_top (-206.0, 78.0, 151.0)
       - SE doorway links to Mimic's Veil SE Room (Z=125..137)
       - NE doorway links onto 2F East Cloister Bridge (X=-191.5..-185.0, Z=138..187.5, Y=78.0)
         and descends to P_05_07_chapel_to_courtyard (-195.0, 70.0, 198.0).
    """
    x_min, x_max = -215.5, -193.0
    z_min, z_max = 128.0, 154.5
    floor_y = 78.0
    eave_y = 91.0
    loft_y = 84.0

    # Foundation skirt walls down to BASE_Y_CHAPEL (68.0)
    wb.add_wall_segment(col, "Chapel_Foundation_W", (x_min, z_min), (x_min, z_max), BASE_Y_CHAPEL, (floor_y - 0.6) - BASE_Y_CHAPEL, 1.2, "wall")
    wb.add_wall_segment(col, "Chapel_Foundation_E", (x_max, z_min), (x_max, z_max), BASE_Y_CHAPEL, (floor_y - 0.6) - BASE_Y_CHAPEL, 1.2, "wall")
    wb.add_wall_segment(col, "Chapel_Foundation_S", (x_min, z_min), (x_max, z_min), BASE_Y_CHAPEL, (floor_y - 0.6) - BASE_Y_CHAPEL, 1.2, "wall")
    wb.add_wall_segment(col, "Chapel_Foundation_N", (x_min, z_max), (x_max, z_max), BASE_Y_CHAPEL, 75.4 - BASE_Y_CHAPEL, 1.2, "wall")

    # NW Vertical Ladder Chamber (Z=148..154.5, X=-215.5..-202.5)
    build_nw_depths_ladder_chamber(col, x_min, z_max, floor_y, loft_y)

    # Interior Nave Floor Slabs (Y=78.0) partitioned around North-East Grafted-Hall stairwell cutout (X=-202.5..-197.5, Z=150.5..154.5)
    wb.add_floor(col, "Chapel_Floor_Main", x_min, x_max, z_min, 148.0, top_y=floor_y, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "Chapel_Floor_N_Gap", -202.5, -197.5, 148.0, 150.5, top_y=floor_y, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "Chapel_Floor_NE", -197.5, x_max, 148.0, z_max, top_y=floor_y, thickness=0.6, mat_key="floor")

    # West wall: 4 Gothic window bays
    add_gothic_window_wall(col, "Chapel_Wall_W", x_min, z_min, z_max, floor_y, eave_y,
                           n_bays=4, win_w=2.0, sill_h=2.4, win_h=7.2, thickness=1.0)
    # East wall: South section (Z=128..137) opens to MimicsVeil; North section (Z=137..154.5) opens to 2F East Cloister at Z=142.0
    wb.add_wall_with_door(col, "Chapel_Wall_E_SE", (x_max, z_min), (x_max, 137.0),
                          y_bottom=floor_y, height=(eave_y - floor_y),
                          door_w=3.2, door_h=4.5, door_offset_frac=0.5, thickness=1.0)
    cloister_door_frac = (142.0 - 137.0) / (z_max - 137.0)
    wb.add_wall_with_door(col, "Chapel_Wall_E_NE", (x_max, 137.0), (x_max, z_max),
                          y_bottom=floor_y, height=(eave_y - floor_y),
                          door_w=3.6, door_h=4.8, door_offset_frac=cloister_door_frac, thickness=1.0)

    # South wall (solid Gothic gable wall)
    wb.add_wall_segment(col, "Chapel_Wall_S", (x_min, z_min), (x_max, z_min), floor_y, eave_y - floor_y, 1.0, "wall")

    # North wall (Z=154.5) with doorway for P_05_06_chapel_to_grafted_2f at X=-200.0, Y=76.0 (w=3.6, h=4.5)
    north_door_frac = (-200.0 - x_min) / (x_max - x_min)
    wb.add_wall_with_door(col, "Chapel_Wall_N", (x_min, z_max), (x_max, z_max),
                          y_bottom=76.0, height=(eave_y - 76.0),
                          door_w=3.6, door_h=4.5, door_offset_frac=north_door_frac, thickness=1.0)

    # 2F Mimic's Veil SE Treasure Room & Overlook Balcony
    build_mimics_veil_se_room(col, x_max, floor_y)

    # Interior Colonnade Pillars
    for idx, cz in enumerate((132.5, 138.0, 143.5, 149.0)):
        for side_tag, cx in (("W", -209.5), ("E", -199.5)):
            wb.add_cylinder(col, f"Chapel_Pillar_{side_tag}_{idx}", (cx, floor_y + 6.5, cz),
                            radius=0.5, height=13.0, segments=12, mat_key="wall")
            wb.add_box(col, f"Chapel_PillarBase_{side_tag}_{idx}", (cx, floor_y + 0.35, cz), (1.4, 0.7, 1.4), mat_key="wall")
            wb.add_box(col, f"Chapel_PillarCap_{side_tag}_{idx}", (cx, eave_y - 0.35, cz), (1.4, 0.7, 1.4), mat_key="wall")
        wb.add_box(col, f"Chapel_VaultRib_{idx}", (-204.5, eave_y - 0.5, cz), (10.5, 0.8, 0.7), mat_key="wall")

    # Altar Dais along South-Center Sanctuary
    wb.add_floor(col, "Chapel_Altar_Dais_1", -212.0, -201.0, 129.0, 134.5, top_y=floor_y + 0.45, thickness=0.45, mat_key="boss")
    wb.add_box(col, "Chapel_Altar_Table", (-206.5, floor_y + 1.1, 130.8), (3.4, 1.2, 1.4), mat_key="boss")

    # Exterior Walkable Roof Deck (Y=91.0) + West Approach Deck meeting Roof B
    wb.add_floor(col, "Chapel_West_Approach_Deck", -218.5, x_min, 136.0, 146.0, top_y=eave_y, thickness=0.7, mat_key="roof_walk")
    wb.add_box(col, "Chapel_West_Approach_Pier", (-217.0, 0.5 * (BASE_Y_ROOF + eave_y - 0.7), 141.0),
               (2.6, eave_y - 0.7 - BASE_Y_ROOF, 8.0), mat_key="wall")

    # Chapel Roof Deck (Y=91.0) with open drop-down breach (X=-213.5..-207.5, Z=130.5..137.5)
    wb.add_floor(col, "Chapel_Roof_Deck_S", x_min, x_max, z_min, 130.5, top_y=eave_y, thickness=0.6, mat_key="roof_walk")
    wb.add_floor(col, "Chapel_Roof_Deck_W_Strip", x_min, -213.5, 130.5, 137.5, top_y=eave_y, thickness=0.6, mat_key="roof_walk")
    wb.add_floor(col, "Chapel_Roof_Deck_E_Mid", -207.5, x_max, 130.5, 137.5, top_y=eave_y, thickness=0.6, mat_key="roof_walk")
    wb.add_floor(col, "Chapel_Roof_Deck_N", x_min, x_max, 137.5, z_max, top_y=eave_y, thickness=0.6, mat_key="roof_walk")

    wb.add_pitched_roof(col, "Chapel_Nave_PitchedRoof", (-204.25, eave_y, 146.0), 15.0, 16.6, ridge_h=4.2, axis="Z", mat_key="roof_walk")
    wb.add_battlement_parapet(col, "Chapel_Roof_Parapet_E", (x_max, z_min), (x_max, z_max), eave_y, wall_h=0.9, merlon_h=0.6)
    wb.add_battlement_parapet(col, "Chapel_Roof_Parapet_N", (x_min, z_max), (x_max, z_max), eave_y, wall_h=0.9, merlon_h=0.6)

    # Drop-Down Balcony (Y=87.5) & Interior Loft (Y=84.0) descending into Nave (Y=78.0)
    wb.add_floor(col, "Chapel_DropDown_Balcony", -214.0, -209.5, 130.5, 134.5, top_y=87.5, thickness=0.5, mat_key="wood")
    wb.add_wall_segment(col, "Chapel_DropDown_Rail_E", (-209.5, 130.5), (-209.5, 134.5), 87.5, 0.9, 0.3, mat_key="wood")
    wb.add_floor(col, "Chapel_Interior_Loft", -214.4, -206.2, 129.0, 138.0, top_y=loft_y, thickness=0.6, mat_key="floor")
    wb.add_wall_segment(col, "Chapel_Loft_Balustrade_E", (-206.2, 129.0), (-206.2, 138.0), loft_y, 1.0, 0.4, mat_key="wall")
    wb.add_stairs(col, "Chapel_Loft_Stairs", (-212.2, loft_y, 138.0), (-212.2, floor_y, 146.0),
                  width=2.8, step_h=0.25, mat_key="stairs", add_rails=True)

    # --- North Exit Stairwell descending to P_05_06_chapel_to_grafted_2f (-200.0, 76.0, 155.0) ---
    wb.add_stairs(col, "Chapel_SW_Grafted_Stairs", (-200.0, floor_y, 149.5), (-200.0, 76.0, 154.0),
                  width=3.6, step_h=0.25, mat_key="stairs", add_rails=True)
    wb.add_floor(col, "Portal_P05_06_Threshold", -202.2, -197.8, 153.6, 155.8, top_y=76.0, thickness=0.6, mat_key="floor")
    wb.add_box(col, "Portal_P05_06_Support", (-200.0, 0.5 * (BASE_Y_CHAPEL + 75.4), 154.5),
               (4.4, 75.4 - BASE_Y_CHAPEL, 2.0), mat_key="wall")

    # --- 2F East Cloister Bridge (X=-191.5..-185.0, Z=138.5..187.5, Y=78.0) ---
    # Runs cleanly East of Grafted Hall (X=-192.0) and 2.3m above Zone 06 Dining/Portrait flat roofs (Y=75.1)
    wb.add_floor(col, "EastCloister_EntryPad", -193.0, -185.0, 139.0, 145.0, top_y=floor_y, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "EastCloister_Bridge_Deck", -191.5, -185.0, 145.0, 187.5, top_y=floor_y, thickness=0.6, mat_key="floor")
    wb.add_wall_segment(col, "EastCloister_Wall_W", (-191.2, 145.0), (-191.2, 187.5), floor_y, 4.8, 0.5, "wall")
    wb.add_wall_segment(col, "EastCloister_Wall_E", (-185.3, 139.0), (-185.3, 187.5), floor_y, 4.8, 0.5, "wall")
    wb.add_floor(col, "EastCloister_Roof", -191.5, -185.0, 139.0, 187.5, top_y=floor_y + 5.2, thickness=0.5, mat_key="roof_deco")
    # Support piers East of PortraitRoom (X=-176) or North of PortraitRoom (Z=182..186)
    wb.add_box(col, "EastCloister_Pier_N", (-188.25, 0.5 * (BASE_Y_CHAPEL + floor_y - 0.6), 184.5),
               (4.5, (floor_y - 0.6) - BASE_Y_CHAPEL, 3.2), mat_key="wall")

    # --- Courtyard Exit Staircase descending cleanly to P_05_07_chapel_to_courtyard (-195.0, 70.0, 198.0) ---
    wb.add_stairs(col, "Chapel_North_Courtyard_Stairs", (-188.5, floor_y, 187.5), (-195.0, 70.0, 197.5),
                  width=4.0, step_h=0.25, mat_key="stairs", add_rails=True)
    wb.add_floor(col, "Portal_P05_07_Courtyard_Landing", -198.0, -192.0, 197.0, 200.8, top_y=70.0, thickness=0.8, mat_key="floor")
    wb.add_box(col, "Portal_P05_07_Support", (-195.0, 0.5 * (BASE_Y_CHAPEL + 69.2), 198.9),
               (6.0, 69.2 - BASE_Y_CHAPEL, 3.6), mat_key="wall")
    wb.add_box(col, "Portal_P05_07_Pier_W", (-197.6, 72.5, 198.0), (1.2, 5.0, 1.4), mat_key="wall")
    wb.add_box(col, "Portal_P05_07_Pier_E", (-192.4, 72.5, 198.0), (1.2, 5.0, 1.4), mat_key="wall")
    wb.add_box(col, "Portal_P05_07_Lintel", (-195.0, 75.1, 198.0), (6.4, 0.9, 1.4), mat_key="wall")


def main():
    col = wb.reset_scene("zone_05_rooftops_chapel")
    build_entry_and_rooftops(col)
    build_claw_talisman_watchtower(col)
    build_rogiers_chapel(col)

    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "stormveil")
    wb.export_zone(
        "zone_05",
        out_dir,
        portals_verified=[
            "P_04_05_roof_jump_east",
            "P_05_06_chapel_to_grafted_2f",
            "P_05_07_chapel_to_courtyard",
            "P_05_10_depths_ladder_top",
        ],
        runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "stormveil"),
    )


if __name__ == "__main__":
    main()
