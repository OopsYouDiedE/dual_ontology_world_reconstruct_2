"""
Zone 03 — Cliffside Keep Interior & Dark Tower (Stormveil Castle m10_00_00_00, v2 Spec)
Bridges P_02_03_cliffside_grace (-197.8, 30.5, -19.1) to
P_03_04_rampart_tower_south (-260.5, 98.5, 102.0).

Verified Fextralife Ground Floor + SL1-SL3 Dark Tower topology:
  1. P_02_03_cliffside_grace (-197.8, 30.5, -19.1) -> exterior cliffside stairs
     -> narrow exterior stone bridge (Marred Leather Shield) -> L-shaped Hookclaws 1F Hall (Y=38.0).
  2. NE stairwell climbs from 1F Hall (Y=38.0) to SL1 (Y=48.0).
  3. SL1 (Y=48.0) branches two ways:
     (a) West stairwell climbing to SL2 (Y=58.0, locked Rusty Key / Curved Sword Talisman
         dark ambush room with interior stepped drop-down back to SL1 South), AND
     (b) North-end vertical ladder (`interactive` orange) climbing directly from SL1 (Y=48.0)
         up to SL3 (Y=68.0), completely skipping SL2.
  4. SL3 (Y=68.0) features:
     - South exterior Brick Hammer balcony with stepped safe drop-down back to SL1 South, AND
     - North-West exit to exterior stairs + Wine Cellar / Banished Knight staircase tower
       climbing cleanly to P_03_04_rampart_tower_south (-260.5, 98.5, 102.0).

Coordinate convention (Elden Ring meters):
    X = East, Y = Up, Z = North
"""
import os
import sys

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def add_door_frame(col, name, center_er, door_w, door_h, axis="X", mat_key="interactive", ajar_leaf=False):
    """Add an orange interactive door frame (jambs + lintel) without blocking walkability.
    axis='X' means the wall runs along Z (door faces East/West);
    axis='Z' means the wall runs along X (door faces North/South).
    """
    cx, by, cz = map(float, center_er)
    t = 0.28
    depth = 0.95
    if axis.upper() == "X":
        wb.add_box(col, f"{name}_jamb_S", (cx, by + door_h * 0.5, cz - door_w * 0.5),
                   (depth, door_h, t), mat_key=mat_key)
        wb.add_box(col, f"{name}_jamb_N", (cx, by + door_h * 0.5, cz + door_w * 0.5),
                   (depth, door_h, t), mat_key=mat_key)
        wb.add_box(col, f"{name}_lintel", (cx, by + door_h + t * 0.5, cz),
                   (depth, t, door_w + t * 2), mat_key=mat_key)
        if ajar_leaf:
            wb.add_box(col, f"{name}_leaf", (cx + door_w * 0.42, by + door_h * 0.5, cz + door_w * 0.42),
                       (door_w * 0.85, door_h - 0.1, 0.16), mat_key=mat_key, rot_y_deg=15.0)
    else:
        wb.add_box(col, f"{name}_jamb_W", (cx - door_w * 0.5, by + door_h * 0.5, cz),
                   (t, door_h, depth), mat_key=mat_key)
        wb.add_box(col, f"{name}_jamb_E", (cx + door_w * 0.5, by + door_h * 0.5, cz),
                   (t, door_h, depth), mat_key=mat_key)
        wb.add_box(col, f"{name}_lintel", (cx, by + door_h + t * 0.5, cz),
                   (door_w + t * 2, t, depth), mat_key=mat_key)
        if ajar_leaf:
            wb.add_box(col, f"{name}_leaf", (cx + door_w * 0.42, by + door_h * 0.5, cz + door_w * 0.42),
                       (0.16, door_h - 0.1, door_w * 0.85), mat_key=mat_key, rot_y_deg=-15.0)


def add_loot_marker(col, name, pos_er, size=(0.8, 0.6, 0.8), mat_key="interactive"):
    """Small orange interactive pickup/chest marker sitting on top of pos_er."""
    x, y, z = map(float, pos_er)
    wb.add_box(col, name, (x, y + size[1] * 0.5, z), size, mat_key=mat_key)


def build_section_1_cliffside_and_bridge(col):
    """1. P_02_03_cliffside_grace (-197.8, 30.5, -19.1) -> Exterior Cliffside Stairs (Y=30.5 -> 38.0)
    -> Narrow Exterior Stone Bridge (Marred Leather Shield) -> 1F Hall East Entrance.
    """
    # Portal P_02_03_cliffside_grace landing terrace (exact portal elevation Y=30.5)
    wb.add_floor(col, "S1_cliffside_grace_terrace", -202.0, -194.0, -23.0, -13.0, 30.5, thickness=0.8)
    wb.add_grace_marker(col, "cliffside", (-197.77, 30.5, -19.06))
    wb.add_battlement_parapet(col, "S1_grace_parapet_E", (-194.2, -22.5), (-194.2, -13.0), 30.5)
    wb.add_wall_segment(col, "S1_grace_cliff_W", (-202.2, -23.0), (-202.2, -13.0), 30.5, 8.5, thickness=1.2, mat_key="cliff")

    # Exterior Cliffside Stairs climbing North from Y=30.5 to Y=38.0 (Z=-13.0 -> +1.0, X=-198.0, w=3.6)
    wb.add_stairs(col, "S1_cliffside_stairs", (-198.0, 30.5, -13.0), (-198.0, 38.0, 1.0),
                  width=3.6, step_h=0.25, mat_key="stairs", add_rails=False)
    wb.add_ramp(col, "S1_stairs_parapet_E", (-195.9, 31.7, -13.0), (-195.9, 39.2, 1.0),
                width=0.6, thickness=1.4, mat_key="wall")
    wb.add_wall_segment(col, "S1_stairs_cliff_W", (-200.2, -13.0), (-200.2, 1.0), 30.0, 9.0, thickness=0.9, mat_key="cliff")

    # Bridge Approach Landing at Y=38.0 (X=-201.0..-195.0, Z=1.0..6.5)
    wb.add_floor(col, "S1_bridge_approach_38", -201.0, -195.0, 1.0, 6.5, 38.0, thickness=0.8)
    wb.add_battlement_parapet(col, "S1_approach_parapet_E", (-195.2, 1.0), (-195.2, 6.5), 38.0)
    wb.add_battlement_parapet(col, "S1_approach_parapet_N", (-201.0, 6.3), (-195.0, 6.3), 38.0)
    wb.add_wall_segment(col, "S1_approach_parapet_S", (-201.0, 1.2), (-199.8, 1.2), 38.0, 1.1, thickness=0.6)

    # Narrow Exterior Stone Bridge (Marred Leather Shield): X=-212.0..-201.0, Z=2.5..5.1 (2.6m wide), Y=38.0
    wb.add_floor(col, "S1_narrow_stone_bridge", -212.0, -201.0, 2.5, 5.1, 38.0, thickness=0.9, mat_key="floor")
    # Low ruined stone curbs along North & South edges of narrow bridge
    wb.add_wall_segment(col, "S1_bridge_curb_N", (-211.8, 5.0), (-201.2, 5.0), 38.0, 0.55, thickness=0.35, mat_key="wall")
    wb.add_wall_segment(col, "S1_bridge_curb_S", (-211.8, 2.6), (-201.2, 2.6), 38.0, 0.55, thickness=0.35, mat_key="wall")
    # Two tall stone bridge piers descending into chasm (leaving dramatic chasm under bridge span)
    wb.add_box(col, "S1_bridge_pier_E", (-203.0, 23.0, 3.8), (2.0, 28.2, 3.0), mat_key="wall")
    wb.add_box(col, "S1_bridge_pier_W", (-210.0, 23.0, 3.8), (2.0, 28.2, 3.0), mat_key="wall")
    # Marred Leather Shield loot marker on the narrow stone bridge
    add_loot_marker(col, "S1_marred_leather_shield_loot", (-206.5, 38.0, 3.8), size=(0.75, 0.55, 0.75))


def build_section_2_hookclaws_1f_hall(col):
    """2. L-Shaped Hookclaws 1F Hall (Y=38.0) + NE Stairwell climbing to SL1 (Y=48.0).
    L-shape footprint:
      - Leg 1 (South Wing): X=-234.0..-212.0, Z=2.0..14.0 (entered from East bridge at Z=3.8)
      - Leg 2 (NE Wing):    X=-224.0..-212.0, Z=14.0..38.0 (houses NE stairwell to SL1)
    """
    y1f = 38.0
    wall_h = 10.0  # meets SL1 floor underside cleanly at Y=48.0

    # L-shaped 1F floor slabs
    wb.add_floor(col, "S2_1F_floor_south_leg", -234.0, -212.0, 2.0, 14.0, y1f, thickness=0.8)
    wb.add_floor(col, "S2_1F_floor_ne_leg", -224.0, -212.0, 14.0, 38.0, y1f, thickness=0.8)

    # Perimeter Walls of L-shaped 1F Hall
    # East wall (X=-212.0, Z=2.0..38.0): entrance doorway from narrow stone bridge at Z=3.8
    wb.add_wall_with_door(col, "S2_1F_wall_E", (-212.0, 2.0), (-212.0, 38.0),
                          y1f, wall_h, door_w=2.6, door_h=3.8,
                          door_offset_frac=(3.8 - 2.0) / (38.0 - 2.0), thickness=0.9)
    # South wall (Z=2.0, X=-234.0..-212.0): doorway into SW Hookclaws storage alcove at X=-228.0
    wb.add_wall_with_door(col, "S2_1F_wall_S", (-234.0, 2.0), (-212.0, 2.0),
                          y1f, wall_h, door_w=3.8, door_h=4.0,
                          door_offset_frac=(-228.0 - (-234.0)) / (-212.0 - (-234.0)), thickness=0.9)
    # West wall of South leg (X=-234.0, Z=2.0..14.0)
    wb.add_wall_segment(col, "S2_1F_wall_W_south", (-234.0, 2.0), (-234.0, 14.0), y1f, wall_h, thickness=0.9)
    # Inner L-corner North wall (Z=14.0, X=-234.0..-224.0)
    wb.add_wall_segment(col, "S2_1F_wall_inner_N", (-234.0, 14.0), (-224.0, 14.0), y1f, wall_h, thickness=0.9)
    # Inner L-corner West wall (X=-224.0, Z=14.0..38.0)
    wb.add_wall_segment(col, "S2_1F_wall_inner_W", (-224.0, 14.0), (-224.0, 38.0), y1f, wall_h, thickness=0.9)
    # North wall of NE leg (Z=38.0, X=-224.0..-212.0)
    wb.add_wall_segment(col, "S2_1F_wall_N", (-224.0, 38.0), (-212.0, 38.0), y1f, wall_h, thickness=0.9)

    # Ceiling & pitched roof over South leg (X=-234..-212, Z=2..14, not under Dark Tower Z=14..46)
    wb.add_floor(col, "S2_1F_south_ceil", -234.0, -212.0, 2.0, 14.0, 47.6, thickness=0.6, mat_key="wall")
    wb.add_pitched_roof(col, "S2_1F_south_roof", (-217.0, 47.6, 8.0), 10.0, 12.0, 3.2, axis="X", mat_key="roof_deco")

    # Hookclaws Side Storage Alcove (X=-233.0..-223.0, Z=-4.0..2.0, Y=38.0, H=5.5)
    wb.add_room_shell(col, "S2_hookclaws_alcove", -233.0, -223.0, -4.0, 2.0, y1f, 5.5,
                      wall_t=0.8, open_sides=("N",), has_roof=True)
    wb.add_box(col, "S2_hookclaws_crate_1", (-231.5, y1f + 0.6, -2.5), (1.4, 1.2, 1.4), mat_key="wood")
    wb.add_box(col, "S2_hookclaws_crate_2", (-230.0, y1f + 0.45, -2.8), (1.0, 0.9, 1.0), mat_key="wood")
    wb.add_box(col, "S2_hookclaws_crate_3", (-224.5, y1f + 0.5, -2.0), (1.2, 1.0, 1.6), mat_key="wood")
    add_loot_marker(col, "S2_hookclaws_loot", (-228.0, y1f, -2.2), size=(0.75, 0.55, 0.75))

    # Interior Stone Columns in 1F Hall
    for idx, (cx, cz) in enumerate([(-220.0, 8.0), (-228.0, 8.0), (-221.0, 17.5)]):
        wb.add_cylinder(col, f"S2_1F_col_{idx}", (cx, y1f + 4.7, cz), 0.6, 9.4, segments=12, mat_key="wall")

    # ---- NE Stairwell climbing from 1F Hall (Y=38.0) to SL1 (Y=48.0) ----
    # Occupies X=-220.0..-212.0, Z=20.0..36.5 (matches exact cutout in SL1 floor!)
    # Flight 1F-A: Northbound along East wall Y=38.0 -> 43.0
    wb.add_stairs(col, "S2_NE_stairs_A", (-214.0, 38.0, 20.0), (-214.0, 43.0, 31.0),
                  width=3.6, step_h=0.25, mat_key="stairs", add_rails=False)
    # Mid-Landing at Y=43.0 (X=-220.0..-212.0, Z=31.0..36.5)
    wb.add_floor(col, "S2_NE_stair_landing_43", -220.0, -212.0, 31.0, 36.5, 43.0, thickness=0.6)
    wb.add_box(col, "S2_NE_stair_support", (-216.0, 40.2, 33.75), (7.6, 4.4, 5.2), mat_key="wall")
    # Flight 1F-B: Southbound climbing Y=43.0 -> 48.0 arriving onto SL1 at (-218.0, 48.0, 20.0)
    wb.add_stairs(col, "S2_NE_stairs_B", (-218.0, 43.0, 31.0), (-218.0, 48.0, 20.0),
                  width=3.6, step_h=0.25, mat_key="stairs", add_rails=False)


def build_section_3_dark_tower_sl1_sl2_sl3(col):
    """3. Dark Tower (X=-238.0..-212.0, Z=14.0..46.0) with SL1 (Y=48.0), SL2 (Y=58.0), SL3 (Y=68.0):
      - SL1 (Y=48.0): reached via NE stairwell from 1F; has:
        (a) West stairwell climbing to SL2 (Y=58.0, locked Rusty Key / Curved Sword Talisman
            dark ambush room with interior stepped drop-down back to SL1 South), AND
        (b) North-end vertical ladder (`interactive` orange) climbing directly from SL1 (Y=48.0)
            to SL3 (Y=68.0), skipping SL2!
      - SL3 (Y=68.0): South exterior Brick Hammer balcony (with safe stepped drop-down back
        to SL1 South) + NW exit toward Wine Cellar / Banished Knight staircase tower.
    """
    x_min, x_max = -238.0, -212.0
    z_min, z_max = 14.0, 46.0
    y_sl1, y_sl2, y_sl3, y_roof = 48.0, 58.0, 68.0, 76.0

    # =========================================================================
    # A. SL1 (Y = 48.0) — Main Floor (with NE 1F stairwell cutout X=-220..-212, Z=20..36.5)
    # =========================================================================
    wb.add_floor(col, "S3_SL1_floor_W", x_min, -220.0, z_min, z_max, y_sl1, thickness=0.6)
    wb.add_floor(col, "S3_SL1_floor_SE", -220.0, x_max, z_min, 20.0, y_sl1, thickness=0.6)
    wb.add_floor(col, "S3_SL1_floor_NE", -220.0, x_max, 36.5, z_max, y_sl1, thickness=0.6)

    # Balustrades guarding NE 1F stairwell opening on SL1
    wb.add_wall_segment(col, "S3_SL1_ne_rail_W", (-220.2, 20.0), (-220.2, 36.5), y_sl1, 1.1, thickness=0.35)
    wb.add_wall_segment(col, "S3_SL1_ne_rail_N", (-220.0, 36.7), (x_max, 36.7), y_sl1, 1.1, thickness=0.35)
    wb.add_wall_segment(col, "S3_SL1_ne_rail_SE", (-216.0, 19.8), (x_max, 19.8), y_sl1, 1.1, thickness=0.35)

    # ---- Branch (a): West Stairwell climbing SL1 (Y=48.0) -> SL2 (Y=58.0) ----
    # Occupies X=-238.0..-230.0, Z=21.0..36.5 (matches exact cutout in SL2 floor)
    wb.add_stairs(col, "S3_SL1_to_SL2_stairs_A", (-236.0, y_sl1, 21.0), (-236.0, 53.0, 32.0),
                  width=3.4, step_h=0.25, mat_key="stairs", add_rails=False)
    wb.add_floor(col, "S3_SL1_to_SL2_landing_53", -238.0, -230.0, 32.0, 36.5, 53.0, thickness=0.6)
    wb.add_box(col, "S3_SL1_to_SL2_support", (-234.0, 50.2, 34.25), (7.6, 4.4, 4.2), mat_key="wall")
    wb.add_stairs(col, "S3_SL1_to_SL2_stairs_B", (-232.0, 53.0, 32.0), (-232.0, y_sl2, 21.0),
                  width=3.4, step_h=0.25, mat_key="stairs", add_rails=False)

    # =========================================================================
    # B. SL2 (Y = 58.0) — Locked Rusty Key / Curved Sword Talisman Dark Ambush Room
    #    Spans Z=14.0..38.0 ONLY (stops short of Z=38..46 North Ladder Shaft!)
    # =========================================================================
    # 5 non-overlapping floor slabs leaving:
    #   - West stairwell cutout: X=-238.0..-230.0, Z=21.0..36.5
    #   - Interior drop-down cutout to SL1 South: X=-225.0..-220.5, Z=14.5..19.0
    wb.add_floor(col, "S3_SL2_floor_SW_vestibule", x_min, -225.0, z_min, 21.0, y_sl2, thickness=0.6)
    wb.add_floor(col, "S3_SL2_floor_NW_cap", x_min, -230.0, 36.5, 38.0, y_sl2, thickness=0.6)
    wb.add_floor(col, "S3_SL2_floor_mid_W", -230.0, -225.0, 21.0, 38.0, y_sl2, thickness=0.6)
    wb.add_floor(col, "S3_SL2_floor_mid_N_drop", -225.0, -220.5, 19.0, 38.0, y_sl2, thickness=0.6)
    wb.add_floor(col, "S3_SL2_floor_E_ambush", -220.5, x_max, z_min, 38.0, y_sl2, thickness=0.6)

    # Balustrades around SL2 West stairwell cutout
    wb.add_wall_segment(col, "S3_SL2_w_rail_E", (-229.8, 21.0), (-229.8, 36.5), y_sl2, 1.1, thickness=0.35)
    wb.add_wall_segment(col, "S3_SL2_w_rail_N", (x_min, 36.7), (-230.0, 36.7), y_sl2, 1.1, thickness=0.35)
    wb.add_wall_segment(col, "S3_SL2_w_rail_SW", (x_min, 20.8), (-234.0, 20.8), y_sl2, 1.1, thickness=0.35)

    # Interior partition wall at X=-226.0 separating SL2 West Vestibule from Dark Ambush Room
    wb.add_wall_with_door(col, "S3_SL2_ambush_wall_W", (-226.0, z_min), (-226.0, 38.0),
                          y_sl2, 10.0, door_w=2.6, door_h=3.6,
                          door_offset_frac=(23.5 - z_min) / (38.0 - z_min), thickness=0.8)
    add_door_frame(col, "S3_SL2_ambush_door", (-226.0, y_sl2, 23.5), 2.6, 3.6, axis="X",
                   mat_key="interactive", ajar_leaf=True)

    # Interior Drop-Down Shaft from SL2 Dark Ambush Room (Y=58.0) back to SL1 South (Y=48.0)
    # Cutout at X=-225.0..-220.5, Z=14.5..19.0; intermediate wooden ledge at Y=53.0 (5.0m + 5.0m safe drop!)
    wb.add_wall_segment(col, "S3_SL2_drop_sill_E", (-220.5, 14.5), (-220.5, 19.0), y_sl2, 0.85, thickness=0.35, mat_key="interactive")
    wb.add_wall_segment(col, "S3_SL2_drop_guard_N", (-225.0, 19.0), (-220.5, 19.0), y_sl2, 1.0, thickness=0.35)
    wb.add_floor(col, "S3_SL2_drop_mid_ledge_53", -225.0, -222.6, 14.6, 18.8, 53.0, thickness=0.45, mat_key="wood")
    wb.add_box(col, "S3_SL2_drop_beam", (-223.8, 52.4, 16.7), (2.2, 0.45, 0.4), mat_key="wood")

    # SL2 Dark Ambush Room Props: Rusty Key, Curved Sword Talisman chest, Banished Knight pillars & crates
    add_loot_marker(col, "S3_SL2_curved_sword_talisman_chest", (-214.5, y_sl2, 31.5), size=(1.5, 0.95, 0.9))
    add_loot_marker(col, "S3_SL2_rusty_key_pickup", (-214.5, y_sl2, 35.0), size=(0.65, 0.55, 0.65))
    wb.add_box(col, "S3_SL2_ambush_pillar_1", (-218.5, y_sl2 + 4.7, 22.0), (1.1, 9.4, 1.1), mat_key="wall")
    wb.add_box(col, "S3_SL2_ambush_pillar_2", (-218.5, y_sl2 + 4.7, 29.0), (1.1, 9.4, 1.1), mat_key="wall")
    wb.add_box(col, "S3_SL2_crate_1", (-213.5, y_sl2 + 0.6, 17.0), (1.5, 1.2, 2.2), mat_key="wood")
    wb.add_box(col, "S3_SL2_crate_2", (-213.5, y_sl2 + 0.5, 21.5), (1.3, 1.0, 1.4), mat_key="wood")

    # =========================================================================
    # C. Branch (b): North-End Vertical Ladder Shaft (SL1 Y=48.0 -> SL3 Y=68.0, SKIPPING SL2!)
    # =========================================================================
    # Partition wall at Z=38.0 across full tower width (X=-238..-212):
    #   - SL1 (Y=48..58): Locked Rusty Key doorway at X=-225.0 entering North Ladder Shaft
    #   - SL2 (Y=58..68): 100% SOLID WALL (ladder shaft completely skips SL2!)
    #   - SL3 (Y=68..76): Wide doorway at X=-225.0 exiting ladder landing into SL3 Hall
    wb.add_wall_with_door(col, "S3_north_shaft_wall_S_SL1", (x_min, 38.0), (x_max, 38.0),
                          y_sl1, 10.0, door_w=2.6, door_h=3.6,
                          door_offset_frac=(-225.0 - x_min) / (x_max - x_min), thickness=0.9)
    add_door_frame(col, "S3_SL1_rusty_key_ladder_door", (-225.0, y_sl1, 38.0), 2.6, 3.6, axis="Z",
                   mat_key="interactive", ajar_leaf=True)
    wb.add_wall_segment(col, "S3_north_shaft_wall_S_SL2_SOLID", (x_min, 38.0), (x_max, 38.0),
                        y_sl2, 10.0, thickness=0.9)
    wb.add_wall_with_door(col, "S3_north_shaft_wall_S_SL3", (x_min, 38.0), (x_max, 38.0),
                          y_sl3, 8.0, door_w=3.6, door_h=4.4,
                          door_offset_frac=(-225.0 - x_min) / (x_max - x_min), thickness=0.9)

    # Interior West & East stone walls enclosing the 10m x 8m North Ladder Shaft (X=-230..-220, Z=38..46)
    wb.add_wall_segment(col, "S3_north_shaft_wall_W", (-230.0, 38.0), (-230.0, z_max), y_sl1, 20.0, thickness=0.8)
    wb.add_wall_segment(col, "S3_north_shaft_wall_E", (-220.0, 38.0), (-220.0, z_max), y_sl1, 20.0, thickness=0.8)

    # Tall Vertical Interactive Orange Ladder climbing directly from SL1 (Y=48.0) to SL3 (Y=68.0) (+20.0m!)
    wb.add_ladder(col, "S3_SL1_to_SL3_north_vertical", (-225.0, y_sl1, 45.3), height=20.0, width=1.2, facing_deg=0.0)

    # =========================================================================
    # D. SL3 (Y = 68.0) — Upper Dark Tower Floor, Roof, Brick Hammer Balcony & Safe Drop to SL1
    # =========================================================================
    # 3 non-overlapping SL3 floor slabs leaving ladder hatch cutout at X=-226.4..-223.6, Z=43.8..46.0
    wb.add_floor(col, "S3_SL3_floor_main_S", x_min, x_max, z_min, 43.8, y_sl3, thickness=0.6)
    wb.add_floor(col, "S3_SL3_floor_NW", x_min, -226.4, 43.8, z_max, y_sl3, thickness=0.6)
    wb.add_floor(col, "S3_SL3_floor_NE", -223.6, x_max, 43.8, z_max, y_sl3, thickness=0.6)

    # Low safety guardrails flanking the SL3 ladder hatch
    wb.add_wall_segment(col, "S3_SL3_hatch_rail_W", (-226.5, 43.8), (-226.5, 45.8), y_sl3, 1.0, thickness=0.3, mat_key="interactive")
    wb.add_wall_segment(col, "S3_SL3_hatch_rail_E", (-223.5, 43.8), (-223.5, 45.8), y_sl3, 1.0, thickness=0.3, mat_key="interactive")

    # Dark Tower Outer Perimeter Walls (Y=48.0 to Y=76.0, total H=28.0m)
    # West wall (X=-238.0): solid from SL1 to Roof
    wb.add_wall_segment(col, "S3_tower_wall_W", (x_min, z_min), (x_min, z_max), y_sl1, y_roof - y_sl1, thickness=0.95)
    # East wall (X=-212.0): solid from SL1 to Roof
    wb.add_wall_segment(col, "S3_tower_wall_E", (x_max, z_min), (x_max, z_max), y_sl1, y_roof - y_sl1, thickness=0.95)
    # North wall (Z=46.0): solid Y=48..68; at SL3 (Y=68..76) NW exit doorway at X=-234.0 toward Wine Cellar route
    wb.add_wall_segment(col, "S3_tower_wall_N_low", (x_min, z_max), (x_max, z_max), y_sl1, 20.0, thickness=0.95)
    wb.add_wall_with_door(col, "S3_tower_wall_N_SL3", (x_min, z_max), (x_max, z_max),
                          y_sl3, y_roof - y_sl3, door_w=3.4, door_h=4.4,
                          door_offset_frac=(-234.0 - x_min) / (x_max - x_min), thickness=0.95)
    # South wall (Z=14.0):
    #   - SL1 (Y=48..58): return doorway at X=-224.0 from stepped Brick Hammer safe drop-down
    #   - SL2 (Y=58..68): solid wall
    #   - SL3 (Y=68..76): doorway at X=-231.0 onto South Exterior Brick Hammer Balcony
    wb.add_wall_with_door(col, "S3_tower_wall_S_SL1", (x_min, z_min), (x_max, z_min),
                          y_sl1, 10.0, door_w=2.6, door_h=3.8,
                          door_offset_frac=(-224.0 - x_min) / (x_max - x_min), thickness=0.95)
    wb.add_wall_segment(col, "S3_tower_wall_S_SL2", (x_min, z_min), (x_max, z_min),
                        y_sl2, 10.0, thickness=0.95)
    wb.add_wall_with_door(col, "S3_tower_wall_S_SL3", (x_min, z_min), (x_max, z_min),
                          y_sl3, y_roof - y_sl3, door_w=3.2, door_h=4.2,
                          door_offset_frac=(-231.0 - x_min) / (x_max - x_min), thickness=0.95)

    # Dark Tower Ceiling & Walkable Pitched Roof at Y=76.0
    wb.add_floor(col, "S3_tower_roof_slab", x_min, x_max, z_min, z_max, y_roof, thickness=0.7, mat_key="wall")
    wb.add_pitched_roof(col, "S3_tower_pitched_roof", (-225.0, y_roof, 30.0), 26.4, 32.4, 6.2, axis="Z", mat_key="roof_walk")

    # ---- South Exterior Brick Hammer Balcony (Y=68.0) + Stepped Safe Drop-Down back to SL1 (Y=48.0) ----
    wb.add_floor(col, "S3_brick_hammer_balcony_68", -236.0, -226.0, 8.0, 14.0, y_sl3, thickness=0.8)
    wb.add_battlement_parapet(col, "S3_bh_parapet_W", (-235.8, 8.0), (-235.8, 14.0), y_sl3)
    wb.add_battlement_parapet(col, "S3_bh_parapet_E", (-226.2, 8.0), (-226.2, 14.0), y_sl3)
    # South parapet leaves SW drop-off gap at X=-236..-233 open for stepping down to Ledge 1
    wb.add_wall_segment(col, "S3_bh_parapet_S", (-232.8, 8.2), (-226.0, 8.2), y_sl3, 1.1, thickness=0.55)
    add_loot_marker(col, "S3_brick_hammer_loot", (-231.0, y_sl3, 10.2), size=(0.9, 0.6, 0.9))
    # Corbel brackets supporting Brick Hammer Balcony
    wb.add_box(col, "S3_bh_corbel_W", (-234.8, 65.5, 11.5), (1.2, 3.8, 4.6), mat_key="wall")
    wb.add_box(col, "S3_bh_corbel_E", (-227.2, 65.5, 11.5), (1.2, 3.8, 4.6), mat_key="wall")

    # Stepped Safe Drop-Down Cascade (every drop <= 5.5m < safe_drop_h=6.5m!):
    #   68.0 -> 62.5 (-5.5m) -> 57.5 (-5.0m) -> 52.5 (-5.0m) -> 48.0 (-4.5m, SL1 South return balcony)
    wb.add_floor(col, "S3_drop_ledge_1_625", -237.5, -233.0, 4.5, 8.2, 62.5, thickness=0.45, mat_key="wood")
    wb.add_box(col, "S3_drop_1_post_W", (-237.2, 55.0, 4.8), (0.35, 15.0, 0.35), mat_key="wood")
    wb.add_box(col, "S3_drop_1_post_E", (-233.3, 55.0, 4.8), (0.35, 15.0, 0.35), mat_key="wood")

    wb.add_floor(col, "S3_drop_ledge_2_575", -233.0, -227.5, 4.5, 8.2, 57.5, thickness=0.5, mat_key="floor")
    wb.add_box(col, "S3_drop_2_pier", (-230.25, 52.5, 6.35), (5.0, 9.6, 3.4), mat_key="wall")

    wb.add_floor(col, "S3_drop_ledge_3_525", -227.5, -222.0, 4.5, 8.5, 52.5, thickness=0.45, mat_key="wood")
    wb.add_box(col, "S3_drop_3_post_1", (-227.2, 50.0, 4.8), (0.35, 5.0, 0.35), mat_key="wood")
    wb.add_box(col, "S3_drop_3_post_2", (-222.3, 50.0, 4.8), (0.35, 5.0, 0.35), mat_key="wood")

    # SL1 South Exterior Return Balcony at Y=48.0 feeding directly into SL1 South doorway (X=-224.0, Z=14.0)
    wb.add_floor(col, "S3_SL1_return_balcony_48", -226.5, -221.5, 8.5, 14.0, y_sl1, thickness=0.6)
    wb.add_wall_segment(col, "S3_SL1_return_rail_W", (-226.3, 8.5), (-226.3, 14.0), y_sl1, 1.0, thickness=0.4)
    wb.add_wall_segment(col, "S3_SL1_return_rail_E", (-221.7, 8.5), (-221.7, 14.0), y_sl1, 1.0, thickness=0.4)


def build_section_4_nw_ascent_and_wine_cellar_tower(col):
    """4. North-West Ascending Route from SL3 (Y=68.0) -> Exterior Stairs (Y=68 -> 80)
    -> Wine Cellar / Banished Knight Staircase Tower (Y=80 -> 90 -> 98.5)
    -> P_03_04_rampart_tower_south (-260.5, 98.5, 102.0).
    """
    # ---- Stage 4A: SL3 NW Exit Corridor & Silver-Pickled Fowl Foot Nook (Y=68.0) ----
    wb.add_floor(col, "S4_nw_corr_floor", -236.5, -231.5, 46.0, 54.0, 68.0, thickness=0.6)
    wb.add_floor(col, "S4_nw_corr_ceil", -236.5, -231.5, 46.0, 54.0, 73.6, thickness=0.6, mat_key="wall")
    wb.add_wall_segment(col, "S4_nw_corr_wall_W", (-236.5, 46.0), (-236.5, 54.0), 68.0, 5.6, thickness=0.8)
    wb.add_wall_with_door(col, "S4_nw_corr_wall_E", (-231.5, 46.0), (-231.5, 54.0),
                          68.0, 5.6, door_w=2.8, door_h=3.8, door_offset_frac=0.5, thickness=0.8)
    wb.add_wall_with_door(col, "S4_nw_corr_exit_N", (-236.5, 54.0), (-231.5, 54.0),
                          68.0, 5.6, door_w=3.2, door_h=4.2, door_offset_frac=0.5, thickness=0.8)
    # Silver-Pickled Fowl Foot side nook
    wb.add_room_shell(col, "S4_fowl_foot_nook", -231.5, -228.0, 48.0, 52.0, 68.0, 4.6,
                      wall_t=0.7, open_sides=("W",), has_roof=True)
    add_loot_marker(col, "S4_silver_fowl_foot_loot", (-229.5, 68.0, 50.0), size=(0.6, 0.5, 0.6))

    # Exterior Landing at Y=68.0 (X=-238.0..-231.5, Z=54.0..58.0)
    wb.add_floor(col, "S4_ext_exit_68", -238.0, -231.5, 54.0, 58.0, 68.0, thickness=0.8)
    wb.add_battlement_parapet(col, "S4_ext_68_parapet_E", (-231.7, 54.0), (-231.7, 58.0), 68.0)
    wb.add_wall_segment(col, "S4_ext_68_wall_W", (-237.8, 54.0), (-237.8, 58.0), 68.0, 1.8, thickness=0.7)

    # Exterior Flight 4A-1: Y=68.0 -> 74.0 (Z=58.0 -> 69.0, X=-236.0, w=4.0)
    wb.add_stairs(col, "S4_ext_stairs_4A1", (-236.0, 68.0, 58.0), (-236.0, 74.0, 69.0),
                  width=4.0, step_h=0.25, mat_key="stairs", add_rails=False)
    wb.add_ramp(col, "S4_ext_4A1_parapet_E", (-233.7, 69.2, 58.0), (-233.7, 75.2, 69.0),
                width=0.6, thickness=1.4, mat_key="wall")
    wb.add_ramp(col, "S4_ext_4A1_parapet_W", (-238.3, 69.2, 58.0), (-238.3, 75.2, 69.0),
                width=0.6, thickness=1.4, mat_key="wall")

    # Mid-Exterior Landing at Y=74.0 (X=-248.0..-234.0, Z=69.0..73.0) + East Mushroom Ledge
    wb.add_floor(col, "S4_ext_mid_74", -248.0, -234.0, 69.0, 73.0, 74.0, thickness=0.8)
    wb.add_wall_segment(col, "S4_ext_mid_parapet_S", (-248.0, 69.2), (-238.0, 69.2), 74.0, 1.2, thickness=0.6)
    wb.add_wall_segment(col, "S4_ext_mid_parapet_W", (-247.8, 69.0), (-247.8, 73.0), 74.0, 1.2, thickness=0.6)
    wb.add_wall_segment(col, "S4_ext_mid_parapet_N", (-244.0, 72.8), (-234.0, 72.8), 74.0, 1.2, thickness=0.6)

    wb.add_floor(col, "S4_mushroom_ledge_74", -234.0, -229.0, 69.5, 73.0, 74.0, thickness=0.8)
    wb.add_wall_segment(col, "S4_mushroom_parapet_E", (-229.2, 69.5), (-229.2, 73.0), 74.0, 1.0, thickness=0.5)
    wb.add_wall_segment(col, "S4_mushroom_parapet_N", (-234.0, 72.8), (-229.0, 72.8), 74.0, 1.0, thickness=0.5)
    wb.add_wall_segment(col, "S4_mushroom_parapet_S", (-234.0, 69.7), (-229.0, 69.7), 74.0, 1.0, thickness=0.5)
    add_loot_marker(col, "S4_mushroom_loot", (-230.5, 74.0, 71.2), size=(0.55, 0.45, 0.55))

    # Exterior Flight 4A-2: Y=74.0 -> 80.0 (Z=73.0 -> 83.0, X=-246.0, w=4.0)
    wb.add_stairs(col, "S4_ext_stairs_4A2", (-246.0, 74.0, 73.0), (-246.0, 80.0, 83.0),
                  width=4.0, step_h=0.25, mat_key="stairs", add_rails=False)
    wb.add_ramp(col, "S4_ext_4A2_parapet_E", (-243.8, 75.2, 73.0), (-243.8, 81.2, 83.0),
                width=0.6, thickness=1.4, mat_key="wall")
    wb.add_ramp(col, "S4_ext_4A2_parapet_W", (-248.2, 75.2, 73.0), (-248.2, 81.2, 83.0),
                width=0.6, thickness=1.4, mat_key="wall")

    # ---- Stage 4B: Wine Cellar / Banished Knight Staircase Tower (Y=80.0 -> 98.5) ----
    # Tower footprint: X=-264.0..-242.0, Z=83.0..97.0, Y=80.0..105.6
    tower_h = 25.0
    wb.add_floor(col, "S4_wine_cellar_floor_80", -264.0, -242.0, 83.0, 97.0, 80.0, thickness=0.8)

    # Tower Perimeter Walls
    wb.add_wall_with_door(col, "S4_tower_wall_S", (-264.0, 83.0), (-242.0, 83.0),
                          80.0, tower_h, door_w=3.8, door_h=4.6,
                          door_offset_frac=(-246.0 - (-264.0)) / (-242.0 - (-264.0)), thickness=0.9)
    wb.add_wall_segment(col, "S4_tower_wall_E", (-242.0, 83.0), (-242.0, 97.0), 80.0, tower_h, thickness=0.9)
    wb.add_wall_segment(col, "S4_tower_wall_W", (-264.0, 83.0), (-264.0, 97.0), 80.0, tower_h, thickness=0.9)
    wb.add_wall_segment(col, "S4_tower_wall_N_low", (-264.0, 97.0), (-242.0, 97.0), 80.0, 15.0, thickness=0.9)
    wb.add_wall_with_door(col, "S4_tower_wall_N_high", (-264.0, 97.0), (-242.0, 97.0),
                          95.0, 10.0, door_w=4.2, door_h=6.5,
                          door_offset_frac=(-260.5 - (-264.0)) / (-242.0 - (-264.0)), thickness=0.9)

    # Tower Roof & Battlements at Y=105.6
    wb.add_floor(col, "S4_tower_roof_105", -264.0, -242.0, 83.0, 97.0, 105.6, thickness=0.8, mat_key="roof_walk")
    wb.add_battlement_parapet(col, "S4_tower_parapet_S", (-264.0, 83.0), (-242.0, 83.0), 105.6)
    wb.add_battlement_parapet(col, "S4_tower_parapet_E", (-242.0, 83.0), (-242.0, 97.0), 105.6)
    wb.add_battlement_parapet(col, "S4_tower_parapet_W", (-264.0, 83.0), (-264.0, 97.0), 105.6)
    wb.add_battlement_parapet(col, "S4_tower_parapet_N", (-264.0, 97.0), (-242.0, 97.0), 105.6)

    # Wine Cellar Props (barrels & wine racks on Y=80.0 floor)
    for i, bz in enumerate([86.0, 88.5, 91.0, 93.5]):
        wb.add_cylinder(col, f"S4_wine_barrel_{i}", (-243.5, 80.7, bz), 0.55, 1.4, segments=10, mat_key="wood")
    wb.add_box(col, "S4_wine_rack_N", (-254.0, 81.2, 95.6), (8.0, 2.4, 1.2), mat_key="wood")

    # Switchback Staircase ascending inside Wine Cellar / Banished Knight Tower (Y=80.0 -> 95.0)
    wb.add_stairs(col, "S4_tower_stairs_1", (-249.0, 80.0, 85.5), (-259.0, 85.0, 85.5),
                  width=3.6, step_h=0.25, mat_key="stairs", add_rails=False)
    wb.add_floor(col, "S4_tower_landing_85", -263.5, -259.0, 83.7, 91.5, 85.0, thickness=0.6)
    wb.add_stairs(col, "S4_tower_stairs_2", (-259.0, 85.0, 89.5), (-249.0, 90.0, 89.5),
                  width=3.6, step_h=0.25, mat_key="stairs", add_rails=False)

    wb.add_floor(col, "S4_tower_landing_90", -249.0, -242.0, 83.0, 97.0, 90.0, thickness=0.6)
    wb.add_wall_segment(col, "S4_landing_90_rail", (-249.2, 83.5), (-249.2, 87.5), 90.0, 1.1, thickness=0.35)

    wb.add_stairs(col, "S4_tower_stairs_3", (-249.0, 90.0, 94.0), (-258.5, 95.0, 94.0),
                  width=3.6, step_h=0.25, mat_key="stairs", add_rails=False)
    wb.add_floor(col, "S4_tower_landing_95", -263.5, -258.5, 92.2, 96.0, 95.0, thickness=0.6)

    # Final Stairwell Vestibule climbing cleanly to P_03_04_rampart_tower_south (-260.5, 98.5, 102.0)
    wb.add_stairs(col, "S4_portal_stairs_final", (-260.5, 95.0, 95.5), (-260.5, 98.5, 100.5),
                  width=4.0, step_h=0.25, mat_key="stairs", add_rails=False)
    # Exact Portal Threshold Floor at Y=98.5 (Z=100.5..102.0)
    wb.add_floor(col, "S4_portal_threshold_985", -263.5, -257.5, 100.5, 102.0, 98.5, thickness=0.8)

    # Vestibule Enclosure & Portal Door Frame at (-260.5, 98.5, 102.0), w=4.0, h=5.0
    wb.add_wall_segment(col, "S4_vestibule_wall_W", (-263.5, 97.0), (-263.5, 102.0), 95.0, 10.0, thickness=0.8)
    wb.add_wall_segment(col, "S4_vestibule_wall_E", (-257.5, 97.0), (-257.5, 102.0), 95.0, 10.0, thickness=0.8)
    wb.add_floor(col, "S4_vestibule_roof", -263.5, -257.5, 97.0, 102.0, 105.2, thickness=0.7, mat_key="roof_walk")
    wb.add_wall_with_door(col, "S4_portal_wall_N", (-263.5, 102.0), (-257.5, 102.0),
                          98.5, 6.5, door_w=4.0, door_h=5.0, door_offset_frac=0.5, thickness=0.8)
    add_door_frame(col, "P_03_04_rampart_tower_south_frame", (-260.5, 98.5, 102.0), 4.0, 5.0,
                   axis="Z", mat_key="interactive", ajar_leaf=False)


def build_section_5_cliff_and_keep_foundations(col):
    """5. Support cliff massing & keep foundations beneath all structures so nothing floats."""
    # Cliff massing beneath Section 1 (Grace terrace, cliffside stairs, bridge approach)
    wb.add_box(col, "S5_cliff_base_grace", (-198.0, 14.5, -18.0), (10.0, 30.0, 12.0), mat_key="cliff")
    wb.add_box(col, "S5_cliff_base_stairs", (-198.0, 17.0, -5.0), (9.0, 34.0, 18.0), mat_key="cliff")
    wb.add_box(col, "S5_cliff_base_approach", (-198.0, 18.5, 3.8), (8.0, 37.0, 7.0), mat_key="cliff")
    # Deep chasm floor under the narrow stone bridge
    wb.add_box(col, "S5_bridge_chasm_floor", (-206.5, 4.5, 3.8), (13.0, 9.0, 10.0), mat_key="cliff")

    # Keep masonry plinth & cliff beneath L-shaped 1F Hall + Hookclaws Alcove (Y=0..37.2)
    wb.add_box(col, "S5_keep_plinth_1F_south", (-223.0, 26.0, 8.0), (22.8, 22.4, 12.8), mat_key="wall")
    wb.add_box(col, "S5_keep_plinth_1F_ne", (-218.0, 26.0, 26.0), (12.8, 22.4, 24.8), mat_key="wall")
    wb.add_box(col, "S5_keep_plinth_alcove", (-228.0, 26.0, -1.0), (10.6, 22.4, 6.6), mat_key="wall")
    wb.add_box(col, "S5_cliff_under_1F", (-223.0, 7.5, 16.0), (28.0, 15.0, 44.0), mat_key="cliff")

    # Keep masonry plinth beneath Dark Tower West/North footprint outside 1F L-shape
    # (X=-238.5..-224.0, Z=14.0..46.0 up to SL1 underside Y=47.4, plus NE Z=38..46 up to Y=47.4)
    wb.add_box(col, "S5_tower_plinth_W", (-231.25, 31.2, 30.0), (14.5, 32.4, 32.4), mat_key="wall")
    wb.add_box(col, "S5_tower_plinth_NE_shaft", (-218.0, 31.2, 42.0), (12.6, 32.4, 8.4), mat_key="wall")
    wb.add_box(col, "S5_cliff_under_tower", (-231.0, 7.5, 30.0), (20.0, 15.0, 36.0), mat_key="cliff")

    # Support masonry & cliff under NW Exterior Stairs & Mushroom Ledge (X=-249..-229, Z=46..83)
    wb.add_box(col, "S5_nw_ext_plinth", (-238.5, 43.0, 64.0), (19.5, 48.0, 36.0), mat_key="wall")
    wb.add_box(col, "S5_cliff_under_nw_ext", (-238.5, 9.5, 64.0), (22.0, 19.0, 38.0), mat_key="cliff")

    # Support masonry & cliff under Wine Cellar / Staircase Tower & Portal Vestibule (X=-264.5..-242, Z=83..102)
    wb.add_box(col, "S5_wine_tower_foundation", (-253.0, 49.6, 92.5), (23.0, 59.2, 19.5), mat_key="wall")
    wb.add_box(col, "S5_cliff_under_wine_tower", (-253.0, 10.0, 92.5), (26.0, 20.0, 22.0), mat_key="cliff")


def build_zone_03():
    col = wb.reset_scene("zone_03")
    build_section_1_cliffside_and_bridge(col)
    build_section_2_hookclaws_1f_hall(col)
    build_section_3_dark_tower_sl1_sl2_sl3(col)
    build_section_4_nw_ascent_and_wine_cellar_tower(col)
    build_section_5_cliff_and_keep_foundations(col)

    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "stormveil")
    wb.export_zone(
        "zone_03",
        out_dir,
        portals_verified=["P_02_03_cliffside_grace", "P_03_04_rampart_tower_south"],
        runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "stormveil"),
    )


if __name__ == "__main__":
    build_zone_03()
