"""
Zone 08 Builder — Stormveil Castle (m10_00_00_00) Architectural Whitebox (v2 Verified)
Areas covered:
  1. Liftside Chamber Grace Room (-273.82, 71.57, 240.04), East corridor to
     P_07_08_courtyard_to_liftside (-255.0, 71.6, 240.0), and West exterior balcony
     leading to P_08_10_liftside_cliff_drop (-278.0, 71.6, 248.0).
  2. Elevator A (elevator_A_liftside) at (-270.0, Z=244.0) rising from 1F (Y=71.57)
     to the 2F North Wing Stormcaller Rampart (Y=84.50), connecting South to
     P_04_08_north_rampart_2f (-268.0, 84.5, 226.0) and looping East down stone stairs
     to the Living Jar Terrace / North Courtyard.
  3. Liftside North Courtyard & Living Jar Side Terrace (X=-240..-215, Z=265..295, Y=74.0)
     with broken walls and wooden scaffolding.
  4. Boss Approach Avenue (P_07_08_courtyard_north_road -> Secluded Cell),
     Golden Seed sapling pedestal (-192, 77.5, 286), and Nepheli Loux's Side Room
     (X=-215..-200, Z=276..292, Y=77.5).
  5. Secluded Cell Grace Room (-189.93, 81.87, 313.47) & flush 12.76m West stone
     vestibule/archway directly to Godrick's monumental boss fog gate at
     P_08_09_godrick_fog_gate (-202.71, 81.86, 314.08) at the exact same elevation.

All coordinates are Elden Ring meters: (X=East, Y=Up, Z=North).
"""
import os
import sys

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def build_liftside_chamber(col):
    """1F Liftside Chamber (16m x 14m), East courtyard corridor, and West cliff-drop balcony."""
    y = 71.57
    h = 6.5

    # Main 1F chamber: X=-280..-264 (16m), Z=233..247 (14m)
    # Leaves NE bay open in ceiling for Elevator A shaft at (-270.0, Z=244.0) [X=-272.2..-267.8, Z=241.8..246.2].
    # Door fractions:
    #   E (Z=233..247): Z=240.0 -> frac = 0.500 (to P_07_08_courtyard_to_liftside)
    #   W (Z=233..247): Z=240.0 -> frac = 0.500 (to West balcony & P_08_10_liftside_cliff_drop)
    #   N (X=-280..-264): X=-266.0 -> frac = 14.0/16.0 = 0.875 (East of Elevator A shaft, to North Courtyard)
    #   S (X=-280..-264): solid fortified wall (2F rampart passes overhead at Y=84.50)
    wb.add_room_shell(
        col, "Liftside_Chamber",
        x_min=-280.0, x_max=-264.0,
        z_min=233.0, z_max=247.0,
        floor_y=y, ceiling_h=h, wall_t=0.9,
        doors={
            "E": (4.0, 5.0, 0.500),
            "W": (3.0, 4.2, 0.500),
            "N": (3.2, 4.4, 14.0 / 16.0),
        },
        mat_floor="floor", mat_wall="wall", has_roof=False,
    )

    # Split 1F ceiling slabs around Elevator A shaft opening (X=-272.2..-267.8, Z=241.8..246.2)
    ceil_top = y + h + 0.6
    wb.add_floor(col, "Liftside_Ceil_W", -280.0, -272.2, 233.0, 247.0, ceil_top, thickness=0.6, mat_key="wall")
    wb.add_floor(col, "Liftside_Ceil_S", -272.2, -264.0, 233.0, 241.8, ceil_top, thickness=0.6, mat_key="wall")
    wb.add_floor(col, "Liftside_Ceil_E", -267.8, -264.0, 241.8, 247.0, ceil_top, thickness=0.6, mat_key="wall")
    wb.add_floor(col, "Liftside_Ceil_NStrip", -272.2, -267.8, 246.2, 247.0, ceil_top, thickness=0.6, mat_key="wall")

    # Pitched decorative roof over West half of Liftside Chamber (clear of 2F rampart at X=-272..-264)
    wb.add_pitched_roof(col, "Liftside_Chamber_West_Roof", (-276.0, ceil_top, 240.0), 8.2, 14.6, 3.4, axis="Z", mat_key="roof_deco")

    # Interior corner pilasters
    for idx, (px, pz) in enumerate([(-279.0, 234.0), (-265.0, 234.0), (-279.0, 246.0), (-265.0, 246.0)]):
        wb.add_box(col, f"Liftside_Pilaster_{idx}", (px, y + h * 0.5, pz), (0.9, h, 0.9), mat_key="wall")

    # Foundation massing beneath chamber
    wb.add_box(col, "Liftside_Foundation", (-272.0, y - 5.6, 240.0), (16.4, 10.0, 14.4), mat_key="cliff")

    # Site of Grace: liftside_chamber at (-273.82, 71.57, 240.04)
    wb.add_grace_marker(col, "liftside_chamber", (-273.82, 71.57, 240.04))

    # --- East Corridor to P_07_08_courtyard_to_liftside (-255.0, 71.6, 240.0) ---
    wb.add_room_shell(
        col, "Liftside_East_Corridor",
        x_min=-264.0, x_max=-254.0,
        z_min=237.8, z_max=242.2,
        floor_y=y, ceiling_h=5.2, wall_t=0.7,
        open_sides=("W", "E"),
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )
    # Interactive archway / shortcut gate frame at P_07_08_courtyard_to_liftside
    wb.add_box(col, "Portal_Courtyard_Jamb_N", (-255.0, y + 2.5, 242.2), (0.9, 5.0, 0.9), mat_key="interactive")
    wb.add_box(col, "Portal_Courtyard_Jamb_S", (-255.0, y + 2.5, 237.8), (0.9, 5.0, 0.9), mat_key="interactive")
    wb.add_box(col, "Portal_Courtyard_Lintel", (-255.0, y + 5.2, 240.0), (1.0, 0.8, 5.2), mat_key="interactive")

    # --- West Exterior Balcony & Cliff Drop to Underground (P_08_10_liftside_cliff_drop) ---
    wb.add_floor(col, "Liftside_West_Balcony", -284.0, -280.0, 234.0, 251.0, y, thickness=0.8, mat_key="floor")
    # North-West Cliff Drop terrace covering P_08_10_liftside_cliff_drop (-278.0, 71.6, 248.0)
    wb.add_floor(col, "Liftside_Cliff_Drop_Pad", -284.0, -274.5, 247.0, 251.0, y, thickness=0.8, mat_key="floor")

    # Parapets along West & South balcony edges, leaving cliff drop ledge open to the North/West
    wb.add_battlement_parapet(col, "West_Balcony_Parapet_W", (-283.7, 234.3), (-283.7, 246.5), y, wall_h=1.0, merlon_h=0.6, thickness=0.5)
    wb.add_wall_segment(col, "West_Balcony_Parapet_S", (-283.7, 234.3), (-280.0, 234.3), y, 1.2, thickness=0.5, mat_key="wall")
    wb.add_wall_segment(col, "Cliff_Drop_Curb_E", (-274.7, 247.0), (-274.7, 250.8), y, 1.1, thickness=0.5, mat_key="wall")

    # Visual marker framing the Cliff Drop edge at (-278.0, 71.6, 248.0)
    wb.add_box(col, "Cliff_Drop_Ledge_Marker", (-278.0, y + 0.15, 250.6), (3.8, 0.3, 0.6), mat_key="interactive")
    # Descending cliff massing well below Zone 10 Drop_Ledge_1_Stone (Y=66.0) so it never protrudes
    wb.add_box(col, "Cliff_West_Massing", (-282.0, y - 9.0, 242.5), (8.0, 17.0, 20.0), mat_key="cliff")
    wb.add_box(col, "Cliff_Drop_Step_1", (-278.0, 62.5, 252.5), (4.5, 4.0, 3.0), mat_key="cliff")


def build_elevator_a_and_north_rampart_2f(col):
    """
    Elevator A (elevator_A_liftside) at (-270.0, Z=244.0) rising from 1F (Y=71.57)
    to 2F North Wing Stormcaller Rampart (Y=84.50), connecting South to
    P_04_08_north_rampart_2f (-268.0, 84.5, 226.0) and East via descending stairs
    back down to Living Jar Terrace (Y=74.0).
    """
    y_1f = 71.57
    y_2f = 84.50
    y_jar = 74.0
    shaft_h_lower = y_2f - y_1f  # 12.93m
    shaft_h_upper = 5.0          # headroom above 2F (84.50 -> 89.50)

    # --- Elevator A Vertical Shaft centered at (-270.0, Z=244.0) ---
    sx_min, sx_max = -272.2, -267.8
    sz_min, sz_max = 241.8, 246.2

    # Lower shaft walls (Y=71.57 .. 84.50): South wall opens into 1F Liftside Chamber
    wb.add_wall_with_door(
        col, "ElevA_Wall_S_Lower",
        (sx_min, sz_min), (sx_max, sz_min),
        y_1f, shaft_h_lower, door_w=3.0, door_h=4.2, door_offset_frac=0.5, thickness=0.5, mat_key="wall",
    )
    wb.add_wall_segment(col, "ElevA_Wall_N_Lower", (sx_min, sz_max), (sx_max, sz_max), y_1f, shaft_h_lower, thickness=0.5, mat_key="wall")
    wb.add_wall_segment(col, "ElevA_Wall_W_Lower", (sx_min, sz_min), (sx_min, sz_max), y_1f, shaft_h_lower, thickness=0.5, mat_key="wall")
    wb.add_wall_segment(col, "ElevA_Wall_E_Lower", (sx_max, sz_min), (sx_max, sz_max), y_1f, shaft_h_lower, thickness=0.5, mat_key="wall")

    # Upper shaft walls (Y=84.50 .. 89.50): South wall opens onto 2F Stormcaller Rampart, East wall opens to stair terrace
    wb.add_wall_with_door(
        col, "ElevA_Wall_S_Upper",
        (sx_min, sz_min), (sx_max, sz_min),
        y_2f, shaft_h_upper, door_w=3.2, door_h=4.2, door_offset_frac=0.5, thickness=0.5, mat_key="wall",
    )
    wb.add_wall_with_door(
        col, "ElevA_Wall_E_Upper",
        (sx_max, sz_min), (sx_max, sz_max),
        y_2f, shaft_h_upper, door_w=3.0, door_h=4.2, door_offset_frac=0.5, thickness=0.5, mat_key="wall",
    )
    wb.add_wall_segment(col, "ElevA_Wall_N_Upper", (sx_min, sz_max), (sx_max, sz_max), y_2f, shaft_h_upper, thickness=0.5, mat_key="wall")
    wb.add_wall_segment(col, "ElevA_Wall_W_Upper", (sx_min, sz_min), (sx_min, sz_max), y_2f, shaft_h_upper, thickness=0.5, mat_key="wall")

    # Shaft roof cap & spire trim
    wb.add_floor(col, "ElevA_Shaft_Roof", sx_min - 0.3, sx_max + 0.3, sz_min - 0.3, sz_max + 0.3, y_2f + shaft_h_upper + 0.6, thickness=0.6, mat_key="roof_deco")
    wb.add_pitched_roof(col, "ElevA_Shaft_Cap", (-270.0, y_2f + shaft_h_upper + 0.6, 244.0), 5.0, 5.0, 2.2, axis="Z", mat_key="roof_deco")

    # Interactive Lift Platform (parked at 1F bottom) + pressure plate + guide rails
    wb.add_box(col, "Elevator_A_Platform", (-270.0, y_1f + 0.2, 244.0), (3.4, 0.4, 3.4), mat_key="interactive")
    wb.add_cylinder(col, "Elevator_A_Button", (-270.0, y_1f + 0.48, 244.0), 0.55, 0.16, segments=12, mat_key="grace")
    for idx, (rx, rz) in enumerate([(-271.7, 242.3), (-268.3, 242.3), (-271.7, 245.7), (-268.3, 245.7)]):
        wb.add_box(col, f"Elevator_A_Rail_{idx}", (rx, 0.5 * (y_1f + y_2f + 3.0), rz), (0.18, (y_2f - y_1f) + 3.0, 0.18), mat_key="interactive")

    # --- 2F North Wing Stormcaller Rampart (Y=84.50) ---
    # Runs South from Elevator A exit (Z=241.8) to P_04_08_north_rampart_2f (-268.0, 84.5, 226.0)
    wb.add_floor(col, "North_Rampart_2F_Deck", -272.0, -264.0, 224.5, 241.8, y_2f, thickness=0.8, mat_key="floor")
    # East terrace beside Elevator A upper exit (connecting to East descending stair loop)
    wb.add_floor(col, "North_Rampart_2F_East_Landing", -267.8, -256.0, 241.8, 248.0, y_2f, thickness=0.8, mat_key="floor")

    # Structural masonry support piers beneath 2F Rampart (between 1F ceiling Y=78.67 and 2F deck underside Y=83.70,
    # plus full-height curtain wall support south of Liftside Chamber Z=224.5..233.0)
    wb.add_box(col, "North_Rampart_2F_Support_OverChamber", (-268.0, 81.18, 237.4), (7.6, 5.04, 8.6), mat_key="wall")
    wb.add_box(col, "North_Rampart_2F_Support_South", (-268.0, 75.5, 228.75), (8.2, 16.4, 8.5), mat_key="wall")
    wb.add_box(col, "North_Rampart_2F_Support_EastPier", (-258.0, 77.6, 246.2), (3.8, 12.2, 2.6), mat_key="wall")

    # Crenellated battlements framing the 2F Stormcaller Rampart
    wb.add_battlement_parapet(col, "Rampart_2F_Parapet_W", (-271.7, 225.0), (-271.7, 241.5), y_2f, wall_h=1.2, merlon_h=0.8, thickness=0.6)
    wb.add_battlement_parapet(col, "Rampart_2F_Parapet_E", (-264.3, 225.0), (-264.3, 241.5), y_2f, wall_h=1.2, merlon_h=0.8, thickness=0.6)
    wb.add_battlement_parapet(col, "Rampart_2F_East_Parapet_S", (-264.0, 242.1), (-256.3, 242.1), y_2f, wall_h=1.2, merlon_h=0.8, thickness=0.6)
    wb.add_battlement_parapet(col, "Rampart_2F_East_Parapet_N", (-267.8, 247.7), (-260.2, 247.7), y_2f, wall_h=1.2, merlon_h=0.8, thickness=0.6)

    # Portal Archway framing P_04_08_north_rampart_2f (-268.0, 84.5, 226.0, w=4.0, h=4.5)
    wb.add_box(col, "Portal_Rampart2F_Jamb_W", (-270.5, y_2f + 2.25, 226.0), (1.0, 4.5, 1.0), mat_key="interactive")
    wb.add_box(col, "Portal_Rampart2F_Jamb_E", (-265.5, y_2f + 2.25, 226.0), (1.0, 4.5, 1.0), mat_key="interactive")
    wb.add_box(col, "Portal_Rampart2F_Lintel", (-268.0, y_2f + 4.9, 226.0), (6.0, 0.8, 1.1), mat_key="interactive")

    # --- Eastern Descending Stair Loop (2F Rampart Y=84.50 -> Mid-Landing Y=78.50 -> Living Jar Terrace Y=74.0) ---
    # Shifted north (Z >= 265.0 at JarLanding) so it never overhangs Zone 07 CY_Floor_West (Z <= 265.0)
    y_mid = 78.50
    # Flight 1: descends North from (-258.0, 84.50, 248.0) to (-258.0, 78.50, 265.0)
    wb.add_stairs(
        col, "Rampart2F_Loop_Stairs_1",
        start_er=(-258.0, y_2f, 248.0),
        end_er=(-258.0, y_mid, 265.0),
        width=3.6, step_h=0.25, mat_key="stairs", add_rails=True,
    )
    # Mid-Landing Turret Turn: X=-260.5..-254.5, Z=265.0..271.0, top_y=78.50
    wb.add_floor(col, "Rampart2F_Loop_MidLanding", -260.5, -254.5, 265.0, 271.0, y_mid, thickness=0.8, mat_key="floor")
    wb.add_box(col, "Rampart2F_Loop_MidPier", (-257.5, 74.6, 268.0), (5.4, 6.2, 5.2), mat_key="wall")
    wb.add_battlement_parapet(col, "Rampart2F_Mid_Parapet_N", (-260.2, 270.7), (-254.8, 270.7), y_mid, wall_h=1.1, merlon_h=0.7, thickness=0.5)
    wb.add_battlement_parapet(col, "Rampart2F_Mid_Parapet_W", (-260.2, 265.2), (-260.2, 270.7), y_mid, wall_h=1.1, merlon_h=0.7, thickness=0.5)

    # Flight 2: descends East from (-254.5, 78.50, 268.0) to (-244.5, 74.0, 268.0)
    wb.add_stairs(
        col, "Rampart2F_Loop_Stairs_2",
        start_er=(-254.5, y_mid, 268.0),
        end_er=(-244.5, y_jar, 268.0),
        width=3.6, step_h=0.25, mat_key="stairs", add_rails=True,
    )
    # South-West Bastion Landing joining flush into Living Jar Terrace (Y=74.0, Z=265.5..272.5)
    wb.add_floor(col, "Rampart2F_Loop_JarLanding", -244.5, -235.5, 265.5, 272.5, y_jar, thickness=0.8, mat_key="floor")
    wb.add_box(col, "Rampart2F_Loop_JarPier", (-240.0, y_jar - 4.0, 269.0), (8.6, 6.4, 6.4), mat_key="cliff")
    wb.add_battlement_parapet(col, "Rampart2F_Jar_Parapet_S", (-244.2, 265.8), (-235.8, 265.8), y_jar, wall_h=1.1, merlon_h=0.7, thickness=0.5)
    wb.add_wall_segment(col, "Rampart2F_Jar_Wall_N", (-244.2, 272.2), (-239.8, 272.2), y_jar, 2.0, thickness=0.6, mat_key="wall")


def build_living_jar_terrace(col):
    """Liftside North Courtyard connecting East to Living Jar Side Terrace (X=-240..-215, Z=265..295, Y=74.0)."""
    y_court = 71.57
    y_jar = 74.0

    # --- Liftside Chamber's North Courtyard (X=-274..-248, Z=247..276, Y=71.57) ---
    wb.add_floor(col, "Liftside_North_Courtyard", -274.0, -248.0, 247.0, 276.0, y_court, thickness=0.8, mat_key="floor")
    wb.add_battlement_parapet(col, "North_Courtyard_Parapet_W", (-273.7, 247.0), (-273.7, 275.7), y_court)
    wb.add_battlement_parapet(col, "North_Courtyard_Parapet_N", (-273.7, 275.7), (-248.3, 275.7), y_court)
    wb.add_wall_segment(col, "North_Courtyard_Wall_S", (-264.0, 247.3), (-248.0, 247.3), y_court, 3.2, thickness=0.8, mat_key="wall")

    # Wide stone stairs rising East from North Courtyard (Y=71.57) up to Living Jar Terrace (Y=74.0)
    wb.add_stairs(col, "Courtyard_to_JarTerrace_Stairs", (-248.0, y_court, 270.0), (-240.0, y_jar, 270.0), width=7.0, step_h=0.25, mat_key="stairs", add_rails=True)
    # Fill retaining wall/apron north & south of the stair run
    wb.add_wall_segment(col, "Jar_Approach_Wall_N", (-248.0, 274.2), (-240.0, 274.2), y_court, 4.2, thickness=0.8, mat_key="wall")
    wb.add_wall_segment(col, "Jar_Approach_Wall_S", (-248.0, 265.8), (-240.0, 265.8), y_court, 3.6, thickness=0.8, mat_key="wall")

    # --- Living Jar Side Terrace (X=-240..-215, Z=265..295, Y=74.0) ---
    wb.add_floor(col, "Living_Jar_Terrace_Floor", -240.0, -215.0, 265.0, 295.0, y_jar, thickness=0.8, mat_key="floor")
    wb.add_box(col, "Living_Jar_Terrace_Base", (-227.5, y_jar - 5.8, 280.0), (25.4, 10.0, 30.4), mat_key="cliff")

    # Broken perimeter walls (ruined segments with gaps & stepped heights)
    # North ruined wall (Z=295)
    wb.add_wall_segment(col, "Jar_Broken_Wall_N1", (-240.0, 294.7), (-231.0, 294.7), y_jar, 3.8, thickness=0.8, mat_key="wall")
    wb.add_wall_segment(col, "Jar_Broken_Wall_N2", (-228.5, 294.7), (-222.0, 294.7), y_jar, 2.2, thickness=0.8, mat_key="wall")
    wb.add_wall_segment(col, "Jar_Broken_Wall_N3", (-220.0, 294.7), (-215.0, 294.7), y_jar, 4.2, thickness=0.8, mat_key="wall")
    # West ruined wall (X=-240, north of stair opening Z=274..295)
    wb.add_wall_segment(col, "Jar_Broken_Wall_W1", (-239.7, 274.2), (-239.7, 283.0), y_jar, 3.0, thickness=0.8, mat_key="wall")
    wb.add_wall_segment(col, "Jar_Broken_Wall_W2", (-239.7, 286.0), (-239.7, 294.7), y_jar, 1.8, thickness=0.8, mat_key="wall")
    # South ruined wall (Z=265) — leave X=-240..-235.5 open for 2F Rampart stair loop entry!
    wb.add_wall_segment(col, "Jar_Broken_Wall_S1", (-235.5, 265.3), (-229.0, 265.3), y_jar, 2.6, thickness=0.8, mat_key="wall")
    wb.add_wall_segment(col, "Jar_Broken_Wall_S2", (-225.5, 265.3), (-215.0, 265.3), y_jar, 1.6, thickness=0.8, mat_key="wall")
    # Interior ruined partition wall for cover/encounter framing
    wb.add_wall_segment(col, "Jar_Interior_Ruin_Wall", (-228.0, 276.0), (-228.0, 286.0), y_jar, 2.8, thickness=0.7, mat_key="wall")

    # Wooden Scaffolding (multi-tier platforms, posts, and plank ramp)
    # Tier 1 scaffolding platform along North-West corner (X=-238..-230, Z=285..293, Y=76.8)
    wb.add_floor(col, "Jar_Scaffold_Deck_1", -238.5, -230.0, 285.0, 293.5, y_jar + 2.8, thickness=0.25, mat_key="wood")
    for idx, (px, pz) in enumerate([(-238.2, 285.3), (-230.3, 285.3), (-238.2, 293.2), (-230.3, 293.2)]):
        wb.add_box(col, f"Jar_Scaffold_Post1_{idx}", (px, y_jar + 2.0, pz), (0.28, 4.0, 0.28), mat_key="wood")
    # Ramp up to Tier 1 scaffolding
    wb.add_ramp(col, "Jar_Scaffold_Ramp_1", (-234.0, y_jar, 279.0), (-234.0, y_jar + 2.8, 285.0), width=2.2, thickness=0.22, mat_key="wood")

    # Tier 2 wooden scaffolding along East wall (against Nepheli's Room West wall X=-215, Z=277..291, Y=77.5)
    wb.add_floor(col, "Jar_Scaffold_Deck_2", -219.5, -215.5, 277.0, 291.0, y_jar + 3.5, thickness=0.25, mat_key="wood")
    for idx, (px, pz) in enumerate([(-219.2, 277.3), (-215.8, 277.3), (-219.2, 284.0), (-215.8, 284.0), (-219.2, 290.7), (-215.8, 290.7)]):
        wb.add_box(col, f"Jar_Scaffold_Post2_{idx}", (px, y_jar + 2.2, pz), (0.28, 4.4, 0.28), mat_key="wood")
    wb.add_ramp(col, "Jar_Scaffold_Ramp_2", (-224.5, y_jar, 284.0), (-219.5, y_jar + 3.5, 284.0), width=2.4, thickness=0.22, mat_key="wood")

    # Landmark Living Jar whitebox massing (1 large + 4 smaller cylinders)
    wb.add_cylinder(col, "Living_Jar_Large", (-224.0, y_jar + 1.35, 289.5), 1.25, 2.7, segments=14, mat_key="interactive")
    for idx, (jx, jz, jr, jh) in enumerate([
        (-226.2, 288.2, 0.55, 1.2),
        (-221.8, 288.5, 0.60, 1.3),
        (-223.5, 273.0, 0.65, 1.4),
        (-233.0, 272.5, 0.55, 1.2),
    ]):
        wb.add_cylinder(col, f"Living_Jar_Small_{idx}", (jx, y_jar + jh * 0.5, jz), jr, jh, segments=12, mat_key="interactive")

    # South-East passage connecting Living Jar Terrace (X=-215, Y=74.0) to Boss Approach Avenue Lower Landing (X=-196, Y=73.0)
    wb.add_ramp(col, "JarTerrace_to_Avenue_Walkway", (-215.0, y_jar, 269.0), (-196.0, 73.0, 269.0), width=5.6, thickness=0.6, mat_key="stairs")
    wb.add_wall_segment(col, "Jar_Avenue_Link_Wall_S", (-215.0, 266.0), (-196.0, 266.0), 72.8, 2.0, thickness=0.7, mat_key="wall")
    wb.add_wall_segment(col, "Jar_Avenue_Link_Wall_N", (-215.0, 272.2), (-196.0, 272.2), 72.8, 2.4, thickness=0.7, mat_key="wall")


def build_boss_approach_avenue(col):
    """Boss Approach Avenue (12m W terraced road Y=73.0 -> 77.5 -> 81.87), Golden Seed & Nepheli's Room."""
    y_low = 73.0
    y_mid = 77.5
    y_high = 81.87

    # --- Terraced 12m-Wide Stone Road (X=-196..-184, Z=263..308) ---
    # 1. Lower Landing at P_07_08_courtyard_north_road (-190.0, 73.0, 265.0)
    wb.add_floor(col, "Avenue_Lower_Landing", -196.0, -184.0, 263.0, 271.0, y_low, thickness=0.8, mat_key="floor")

    # 2. Lower Grand Stairs: Z=271 -> Z=281 (Y=73.0 -> 77.5)
    wb.add_stairs(col, "Avenue_Stairs_Lower", (-190.0, y_low, 271.0), (-190.0, y_mid, 281.0), width=12.0, step_h=0.25, mat_key="stairs", add_rails=True)

    # 3. Mid-Terrace (Golden Seed & Troll Post): Z=281 -> Z=295 (Y=77.5)
    wb.add_floor(col, "Avenue_Mid_Terrace", -196.0, -184.0, 281.0, 295.0, y_mid, thickness=0.8, mat_key="floor")
    # West apron connecting Mid-Terrace to Nepheli Loux's Room East door (X=-200, Z=284)
    wb.add_floor(col, "Avenue_Nepheli_Apron", -200.0, -196.0, 279.0, 290.0, y_mid, thickness=0.8, mat_key="floor")

    # 4. Upper Grand Stairs: Z=295 -> Z=305 (Y=77.5 -> 81.87)
    wb.add_stairs(col, "Avenue_Stairs_Upper", (-190.0, y_mid, 295.0), (-190.0, y_high, 305.0), width=12.0, step_h=0.25, mat_key="stairs", add_rails=True)

    # 5. Upper Forecourt Landing leading into Secluded Cell South door (Z=305..308, Y=81.87)
    wb.add_floor(col, "Avenue_Upper_Landing", -196.0, -184.0, 305.0, 308.5, y_high, thickness=0.8, mat_key="floor")

    # Retaining foundation massing under avenue
    wb.add_box(col, "Avenue_Foundation_Mid", (-190.0, y_mid - 6.0, 288.0), (12.4, 10.4, 14.4), mat_key="cliff")
    wb.add_box(col, "Avenue_Foundation_High", (-190.0, y_high - 7.0, 306.5), (12.4, 12.4, 4.0), mat_key="cliff")

    # --- Flanking Stone Colonnade & Ruined Archways ---
    col_specs = [
        (266.0, y_low, True, True),
        (271.0, y_low, True, True),
        (281.5, y_mid, False, True),   # West side open to Nepheli's Room apron
        (287.5, y_mid, False, True),
        (294.5, y_mid, True, True),
        (305.5, y_high, True, True),
    ]
    for idx, (cz, cy, has_w, has_e) in enumerate(col_specs):
        col_h = 6.2
        if has_w:
            wb.add_cylinder(col, f"Avenue_Col_W_{idx}", (-195.4, cy + col_h * 0.5, cz), 0.55, col_h, segments=12, mat_key="wall")
        if has_e:
            wb.add_cylinder(col, f"Avenue_Col_E_{idx}", (-184.6, cy + col_h * 0.5, cz), 0.55, col_h, segments=12, mat_key="wall")

    # East colonnade entablature / broken lintels & retaining parapet
    wb.add_wall_segment(col, "Avenue_East_Parapet_Low", (-183.8, 263.0), (-183.8, 271.0), y_low, 1.5, thickness=0.7, mat_key="wall")
    wb.add_wall_segment(col, "Avenue_East_Parapet_Mid", (-183.8, 281.0), (-183.8, 295.0), y_mid, 1.5, thickness=0.7, mat_key="wall")
    wb.add_wall_segment(col, "Avenue_East_Lintel_Mid", (-184.6, 281.0), (-184.6, 295.0), y_mid + 6.0, 0.9, thickness=1.1, mat_key="wall")
    wb.add_wall_segment(col, "Avenue_West_Parapet_High", (-196.2, 290.0), (-196.2, 295.0), y_mid, 1.6, thickness=0.7, mat_key="wall")

    # Ruined Archway #1 (South Entry Arch at P_07_08_courtyard_north_road, Z=265.0)
    wb.add_box(col, "Avenue_Entry_Arch_Pier_W", (-195.2, y_low + 4.2, 265.0), (1.6, 8.4, 1.8), mat_key="wall")
    wb.add_box(col, "Avenue_Entry_Arch_Pier_E", (-184.8, y_low + 4.2, 265.0), (1.6, 8.4, 1.8), mat_key="wall")
    wb.add_box(col, "Avenue_Entry_Arch_Lintel", (-190.0, y_low + 8.6, 265.0), (12.4, 1.4, 1.8), mat_key="wall")

    # Ruined Archway #2 (Mid-Terrace Troll Post Arch at Z=294.5 — partially collapsed on East side)
    wb.add_box(col, "Avenue_Mid_Arch_Pier_W", (-195.2, y_mid + 4.0, 294.5), (1.6, 8.0, 1.8), mat_key="wall")
    wb.add_box(col, "Avenue_Mid_Arch_Pier_E", (-184.8, y_mid + 3.4, 294.5), (1.6, 6.8, 1.8), mat_key="wall")
    wb.add_box(col, "Avenue_Mid_Arch_Lintel_W", (-192.5, y_mid + 8.2, 294.5), (6.6, 1.2, 1.6), mat_key="wall")

    # --- Golden Seed Glowing Sapling Pedestal at (-192.0, 77.5, 286.0) ---
    wb.add_cylinder(col, "Golden_Seed_Planter", (-192.0, y_mid + 0.35, 286.0), 1.45, 0.7, segments=8, mat_key="boss")
    wb.add_grace_marker(col, "golden_seed_sapling", (-192.0, y_mid + 0.7, 286.0))
    wb.add_box(col, "Golden_Seed_Canopy", (-192.0, y_mid + 4.2, 286.0), (1.8, 1.1, 1.8), mat_key="grace", rot_y_deg=45.0)

    # --- Nepheli Loux's Side Room (X=-215..-200, Z=276..292, floor Y=77.5, ceiling H=6.0) ---
    wb.add_room_shell(
        col, "Nepheli_Room",
        x_min=-215.0, x_max=-200.0,
        z_min=276.0, z_max=292.0,
        floor_y=y_mid, ceiling_h=6.0, wall_t=0.85,
        doors={"E": (3.4, 4.4, 0.5)},
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )
    wb.add_pitched_roof(col, "Nepheli_Room_Roof", (-207.5, y_mid + 6.6, 284.0), 15.6, 16.6, 3.8, axis="Z", mat_key="roof_walk")
    # Interior pillars & small table block
    for idx, (px, pz) in enumerate([(-211.0, 280.0), (-204.0, 280.0), (-211.0, 288.0), (-204.0, 288.0)]):
        wb.add_cylinder(col, f"Nepheli_Pillar_{idx}", (px, y_mid + 3.0, pz), 0.45, 6.0, segments=10, mat_key="wall")
    wb.add_box(col, "Nepheli_Room_Table", (-211.5, y_mid + 0.5, 284.0), (2.0, 1.0, 3.6), mat_key="wood")


def build_secluded_cell_and_fog_gate(col):
    """
    Secluded Cell Grace Room (-189.93, 81.87, 313.47) & flush West stone vestibule/archway
    leading 12.76m due West at exact same elevation (Y=81.86, zero steps) to
    Godrick's monumental Fog Gate at P_08_09_godrick_fog_gate (-202.71, 81.86, 314.08).
    """
    y_cell = 81.87
    h_cell = 5.5
    y_fog = 81.86
    gate_cx = -202.71
    gate_cz = 314.08

    # --- Secluded Cell Grace Room: X=-195..-185 (10m), Z=308..319 (11m), Y=81.87, H=5.5 ---
    # South wall (X=-195..-185): door at X=-190 -> frac = 0.5
    # West wall (Z=308..319): door aligned with Fog Gate Z=314.08 -> frac = (314.08 - 308.0) / 11.0
    wb.add_room_shell(
        col, "Secluded_Cell",
        x_min=-195.0, x_max=-185.0,
        z_min=308.0, z_max=319.0,
        floor_y=y_cell, ceiling_h=h_cell, wall_t=0.85,
        doors={
            "S": (3.4, 4.2, 0.5),
            "W": (4.2, 4.8, (gate_cz - 308.0) / 11.0),
        },
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )
    wb.add_pitched_roof(col, "Secluded_Cell_Roof", (-190.0, y_cell + h_cell + 0.6, 313.5), 10.6, 11.6, 3.2, axis="X", mat_key="roof_deco")
    wb.add_box(col, "Secluded_Cell_Foundation", (-190.0, y_cell - 5.5, 313.5), (10.4, 9.8, 11.4), mat_key="cliff")

    # Site of Grace: secluded_cell at (-189.93, 81.87, 313.47)
    wb.add_grace_marker(col, "secluded_cell", (-189.93, 81.87, 313.47))

    # --- Flush Stone Vestibule / Archway due West from Secluded Cell (X=-195.0) to Godrick Fog Gate (X=-202.71) ---
    # Exact same elevation (Y=81.86, zero steps down!)
    vest_z_min = gate_cz - 3.2  # 310.88
    vest_z_max = gate_cz + 3.2  # 317.28
    vest_h = 7.2
    wb.add_room_shell(
        col, "Godrick_Fog_Vestibule",
        x_min=gate_cx, x_max=-195.0,
        z_min=vest_z_min, z_max=vest_z_max,
        floor_y=y_fog, ceiling_h=vest_h, wall_t=0.8,
        open_sides=("E", "W"),
        mat_floor="boss", mat_wall="wall", has_roof=True,
    )
    wb.add_pitched_roof(
        col, "Godrick_Fog_Vestibule_Roof",
        (0.5 * (gate_cx - 195.0), y_fog + vest_h + 0.6, gate_cz),
        abs(-195.0 - gate_cx) + 0.6, 7.2, 2.4, axis="X", mat_key="roof_deco",
    )

    # Interior vaulted stone archway ribs along the flush vestibule
    for idx, rx in enumerate([-196.8, -199.6]):
        wb.add_box(col, f"Vestibule_Rib_S_{idx}", (rx, y_fog + vest_h * 0.5, vest_z_min + 0.45), (0.65, vest_h, 0.55), mat_key="wall")
        wb.add_box(col, f"Vestibule_Rib_N_{idx}", (rx, y_fog + vest_h * 0.5, vest_z_max - 0.45), (0.65, vest_h, 0.55), mat_key="wall")
        wb.add_box(col, f"Vestibule_Rib_Top_{idx}", (rx, y_fog + vest_h - 0.35, gate_cz), (0.65, 0.7, 6.2), mat_key="wall")

    # Flush boss threshold apron immediately West of the Fog Gate at exact Y=81.86
    wb.add_floor(col, "Godrick_Fog_Threshold", gate_cx - 2.8, gate_cx + 0.2, vest_z_min, vest_z_max, y_fog, thickness=0.9, mat_key="boss")
    wb.add_box(col, "Godrick_Fog_Vestibule_Foundation", (0.5 * (gate_cx - 2.8 - 195.0), y_fog - 6.0, gate_cz), (11.0, 10.4, 7.6), mat_key="cliff")

    # --- Monumental Boss Fog Gate at P_08_09_godrick_fog_gate (-202.71, 81.86, 314.08) ---
    # Oriented North-South (perpendicular to the due-West approach along -X)
    # Clear portal opening: 5.0m W (Z=311.58..316.58) x 7.0m H (Y=81.86..88.86)
    wb.add_box(
        col, "Godrick_Boss_Fog_Slab",
        (gate_cx, y_fog + 3.5, gate_cz),
        (0.45, 7.0, 5.0),
        mat_key="fog",
    )
    wb.add_box(
        col, "Godrick_Fog_Arch_Pier_S",
        (gate_cx, y_fog + 4.4, gate_cz - 3.3),
        (2.0, 8.8, 1.6),
        mat_key="interactive",
    )
    wb.add_box(
        col, "Godrick_Fog_Arch_Pier_N",
        (gate_cx, y_fog + 4.4, gate_cz + 3.3),
        (2.0, 8.8, 1.6),
        mat_key="interactive",
    )
    wb.add_box(
        col, "Godrick_Fog_Arch_Lintel",
        (gate_cx, y_fog + 7.9, gate_cz),
        (2.2, 1.8, 8.4),
        mat_key="interactive",
    )
    wb.add_box(
        col, "Godrick_Fog_Arch_Crown",
        (gate_cx, y_fog + 9.4, gate_cz),
        (1.6, 1.2, 6.4),
        mat_key="boss",
    )


def main():
    col = wb.reset_scene("zone_08")
    build_liftside_chamber(col)
    build_elevator_a_and_north_rampart_2f(col)
    build_living_jar_terrace(col)
    build_boss_approach_avenue(col)
    build_secluded_cell_and_fog_gate(col)

    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "stormveil")
    portals = [
        "P_04_08_north_rampart_2f",
        "P_07_08_courtyard_to_liftside",
        "P_07_08_courtyard_north_road",
        "P_08_09_godrick_fog_gate",
        "P_08_10_liftside_cliff_drop",
    ]
    wb.export_zone("zone_08", out_dir, portals_verified=portals, runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "stormveil"))


if __name__ == "__main__":
    main()
