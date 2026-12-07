"""
Build Zone 09 of Stormveil Castle (m10_00_00_00) architectural whitebox (v2 spec) in Blender 5.3.0:
  1. Godrick the Grafted Boss Arena (Grace at -232.76, 74.11, 345.13)
     - East-high entry terrace & fog gate aligned to exact FromSoftware coordinate:
       P_08_09_godrick_fog_gate (-202.71, 81.86, 314.08), w=5.0m, h=7.0m (facing West)
     - Authentic terraced/sloping westward descent (Y=81.86 -> 78.0 -> 74.11) with broad
       ceremonial steps, flanking sloped graveyard ramps, mid-terrace plateau, and north
       slope down into the main courtyard
     - 62.29m x 68.0m open-air boss courtyard (X=-265.0..-202.71, Z=308.0..376.0, Y=74.11)
     - 16m gothic stone perimeter walls, ruined colonnades & raised walkways, 26m corner turrets
     - Dragon Carcass plinth (X=-248, Z=348), scattered gravestone clusters, Grace 'godrick'
  2. Grand North Steps (width=12.0m, Z=376..388, Y=74.11 -> 78.5) & Stormveil Throne Room
     - X=-250..-215 (35m W), Z=388..422 (34m L), floor Y=78.5, vaulted nave ceiling Y=96.5 (18m H)
     - Flanking rows of massive nave columns, raised royal throne dais (+1.5m) at (-232.8, 80.0, 416)
  3. North-West Side Passage, Sub-Ladder ('Shabriri Grape' Chamber) & Liurnia Cliff Overlook
     - NW Throne Room doorway -> winding stone cellar staircase (Y=78.5 -> 75.25 -> 72.0)
     - East ladder alcove & vertical sub-ladder (Y=72.0 -> 66.0) descending into the sunken
       Shabriri Grape crypt chamber (X=-234.0..-225.0, Z=423.5..432.0, Y=66.0)
     - Cliffside balcony overlook (Z=429..445, Y=72.0) facing North toward Liurnia of the Lakes
  4. Solid cliff foundation massing underneath Arena, Throne Room, Crypt & Overlook down to Y=30.0
"""
import os
import sys
import math

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def build_corner_turret(col, name: str, cx: float, cz: float, base_y: float, height: float = 26.0):
    """Build a 26m-tall Stormveil gothic corner turret with battlement crown and spire cap."""
    radius = 4.2
    wb.add_cylinder(col, f"{name}_shaft", (cx, base_y + height * 0.5, cz),
                    radius=radius, height=height, segments=16, mat_key="wall")
    wb.add_cylinder(col, f"{name}_band", (cx, base_y + height * 0.55, cz),
                    radius=radius + 0.35, height=0.9, segments=16, mat_key="wall")
    crown_y = base_y + height
    wb.add_cylinder(col, f"{name}_crown", (cx, crown_y - 1.0, cz),
                    radius=radius + 0.65, height=2.2, segments=16, mat_key="wall")
    wb.add_cylinder(col, f"{name}_top_slab", (cx, crown_y + 0.15, cz),
                    radius=radius + 0.4, height=0.3, segments=16, mat_key="roof_walk")
    n_merlons = 12
    merlon_r = radius + 0.35
    for i in range(n_merlons):
        ang = (2.0 * math.pi * i) / n_merlons
        mx = cx + math.cos(ang) * merlon_r
        mz = cz + math.sin(ang) * merlon_r
        wb.add_box(col, f"{name}_merlon_{i}", (mx, crown_y + 0.85, mz),
                   (0.75, 1.1, 1.35), mat_key="wall", rot_y_deg=math.degrees(ang))
    wb.add_pitched_roof(col, f"{name}_spire_A", (cx, crown_y + 0.3, cz),
                        size_x=5.4, size_z=5.4, ridge_h=6.5, axis="Z", mat_key="roof_deco")
    wb.add_pitched_roof(col, f"{name}_spire_B", (cx, crown_y + 0.3, cz),
                        size_x=5.4, size_z=5.4, ridge_h=6.5, axis="X", mat_key="roof_deco")


def build_colonnade_run(col, name: str, x1: float, z1: float, x2: float, z2: float,
                        floor_y: float, wall_h: float, inward_dir_xz,
                        n_bays: int = 7, walkway_y: float = 82.0, walkway_w: float = 3.0):
    """
    Build an interior gothic colonnade arcade and raised walkway/balustrade flush against
    a perimeter wall segment from (x1, z1) to (x2, z2).
    inward_dir_xz: unit vector pointing from the wall INTO the courtyard.
    """
    dx, dz = x2 - x1, z2 - z1
    length = math.hypot(dx, dz)
    if length < 3.0:
        return
    ux, uz = dx / length, dz / length
    ix, iz = inward_dir_xz
    ang_deg = math.degrees(math.atan2(dz, dx))

    # Raised walkway deck cantilevered inward from the perimeter wall
    wcx = 0.5 * (x1 + x2) + ix * (walkway_w * 0.5 + 0.6)
    wcz = 0.5 * (z1 + z2) + iz * (walkway_w * 0.5 + 0.6)
    wb.add_box(col, f"{name}_walkway", (wcx, walkway_y - 0.3, wcz),
               (length, 0.6, walkway_w), mat_key="floor", rot_y_deg=ang_deg)

    # Inner stone balustrade along the courtyard edge of the raised walkway
    bcx = 0.5 * (x1 + x2) + ix * (walkway_w + 0.45)
    bcz = 0.5 * (z1 + z2) + iz * (walkway_w + 0.45)
    wb.add_box(col, f"{name}_balustrade", (bcx, walkway_y + 0.55, bcz),
               (length, 1.1, 0.45), mat_key="wall", rot_y_deg=ang_deg)

    # Upper arcade entablature / lintel beam along the inner colonnade line
    col_offset = walkway_w + 0.35
    lcx = 0.5 * (x1 + x2) + ix * col_offset
    lcz = 0.5 * (z1 + z2) + iz * col_offset
    wb.add_box(col, f"{name}_entablature", (lcx, floor_y + wall_h - 1.0, lcz),
               (length, 2.0, 0.9), mat_key="wall", rot_y_deg=ang_deg)

    # Rhythmic gothic columns supporting both the raised walkway and upper arcade
    bay_len = length / n_bays
    for i in range(n_bays + 1):
        d = i * bay_len
        px = x1 + ux * d + ix * col_offset
        pz = z1 + uz * d + iz * col_offset
        lower_h = walkway_y - floor_y
        wb.add_cylinder(col, f"{name}_pier_lo_{i}", (px, floor_y + lower_h * 0.5, pz),
                        radius=0.55, height=lower_h, segments=12, mat_key="wall")
        upper_h = (floor_y + wall_h - 1.8) - walkway_y
        wb.add_cylinder(col, f"{name}_col_hi_{i}", (px, walkway_y + upper_h * 0.5, pz),
                        radius=0.42, height=upper_h, segments=12, mat_key="wall")


def build_dragon_carcass_plinth(col, cx: float, floor_y: float, cz: float):
    """Build the monumental Dragon Carcass plinth & slumped ancient dragon massing at (X=-248, Z=348)."""
    wb.add_box(col, "Dragon_Plinth_Base", (cx, floor_y + 0.45, cz), (10.5, 0.9, 13.0), mat_key="boss")
    wb.add_box(col, "Dragon_Plinth_Upper", (cx, floor_y + 1.15, cz), (8.6, 0.5, 10.8), mat_key="boss")
    top_y = floor_y + 1.4

    wb.add_box(col, "Dragon_Torso", (cx - 0.5, top_y + 1.9, cz + 0.8), (4.6, 3.8, 6.8),
               mat_key="cliff", rot_y_deg=-18.0)
    wb.add_box(col, "Dragon_Wing_West", (cx - 3.2, top_y + 2.4, cz + 1.4), (2.2, 4.4, 7.6),
               mat_key="roof_deco", rot_y_deg=-26.0)
    wb.add_box(col, "Dragon_Wing_East", (cx + 2.4, top_y + 2.1, cz + 1.2), (2.0, 3.8, 6.8),
               mat_key="roof_deco", rot_y_deg=14.0)
    wb.add_box(col, "Dragon_Neck", (cx + 0.8, top_y + 1.2, cz - 3.2), (2.0, 2.0, 3.8),
               mat_key="cliff", rot_y_deg=-30.0)
    wb.add_box(col, "Dragon_Skull", (cx + 2.0, top_y + 0.95, cz - 5.2), (2.2, 1.7, 2.8),
               mat_key="wall", rot_y_deg=-38.0)
    wb.add_box(col, "Dragon_Tail", (cx - 2.2, top_y + 0.7, cz + 5.8), (1.8, 1.4, 5.2),
               mat_key="cliff", rot_y_deg=24.0)


def build_gravestone_clusters(col, floor_y: float, mid_terrace_y: float = 78.0):
    """Place scattered Stormveil arena gravestone clusters away from combat/stair lanes."""
    clusters = [
        ("Graves_SW", -255.0, 329.0, floor_y, [
            (0.0, 0.0, 0.9, 1.9, 0.35, 12),
            (1.6, 1.1, 0.75, 1.4, 0.3, -8),
            (-1.3, 1.8, 1.1, 2.3, 0.4, 22),
            (0.7, -1.7, 0.8, 1.2, 0.3, -18),
        ]),
        ("Graves_NW", -254.0, 364.0, floor_y, [
            (0.0, 0.0, 1.0, 2.2, 0.4, -15),
            (1.8, -0.9, 0.8, 1.5, 0.3, 10),
            (-1.2, -1.6, 0.85, 1.7, 0.35, 5),
        ]),
        ("Graves_NE", -212.0, 363.0, floor_y, [
            (0.0, 0.0, 1.1, 2.4, 0.4, 18),
            (-1.7, 1.0, 0.8, 1.5, 0.3, -12),
            (1.3, -1.4, 0.9, 1.8, 0.35, 30),
            (-0.4, -2.0, 0.7, 1.1, 0.28, -5),
        ]),
        ("Graves_SE_Mid", -214.0, 344.0, floor_y, [
            (0.0, 0.0, 0.95, 2.0, 0.35, -20),
            (1.5, 1.3, 0.75, 1.3, 0.3, 14),
            (-1.4, -1.1, 1.05, 2.2, 0.4, -4),
        ]),
        ("Graves_South", -245.0, 320.0, floor_y, [
            (0.0, 0.0, 1.1, 2.1, 0.4, 6),
            (2.0, 0.6, 0.8, 1.4, 0.3, -14),
            (-1.8, 0.9, 0.85, 1.6, 0.35, 19),
        ]),
        # Gravestones on the south shoulder of the Mid Terrace (Y=78.0)
        ("Graves_MidTerrace_S", -222.5, 310.3, mid_terrace_y, [
            (0.0, 0.0, 0.85, 1.7, 0.32, 8),
            (-1.6, 0.5, 0.75, 1.3, 0.28, -11),
            (1.4, 0.4, 0.9, 1.9, 0.35, 15),
        ]),
    ]
    for cname, ox, oz, base_y, stones in clusters:
        for idx, (dx, dz, w, h, d, rot) in enumerate(stones):
            wb.add_box(col, f"{cname}_{idx}", (ox + dx, base_y + h * 0.5, oz + dz),
                       (w, h, d), mat_key="wall", rot_y_deg=rot)


def build_godrick_boss_arena(col):
    """
    Section 1: Godrick the Grafted Boss Arena & East-High Fog Gate Entry.
    - Exact portal P_08_09_godrick_fog_gate at (-202.71, 81.86, 314.08), w=5.0, h=7.0
    - Authentic east-high (Y=81.86) terraced/sloping descent westward into courtyard (Y=74.11)
    - Site of Grace 'godrick' at (-232.76, 74.11, 345.13)
    """
    arena_y = 74.11
    mid_y = 78.0
    portal_x, portal_y, portal_z = -202.71, 81.86, 314.08
    portal_w, portal_h = 5.0, 7.0

    x_min, x_max = -265.0, portal_x  # -265.0 .. -202.71 (62.29m E-W)
    z_min, z_max = 308.0, 376.0      # 308.0 .. 376.0 (68.0m N-S)
    wall_h = 16.0                    # Wall top at Y=90.11 (cleanly encloses Fog Gate top 88.86)
    wall_t = 1.6

    # 1. Main open-air graveyard courtyard floor slab at exact Y=74.11
    wb.add_floor(col, "Boss_Arena_Floor", x_min, x_max, z_min, z_max,
                 top_y=arena_y, thickness=1.2, mat_key="boss")

    # 2. East-High Entry Terrace at exact P_08_09_godrick_fog_gate elevation (Y=81.86)
    # Extends 1.5m east of portal_x (-201.21) as threshold lip for seamless Zone 08 junction
    wb.add_floor(col, "Entry_FogGate_Terrace", -211.0, portal_x + 1.5, z_min, 324.0,
                 top_y=portal_y, thickness=7.8, mat_key="floor")

    # Fog Gate Portal Frame & Veil at (-202.71, 81.86, 314.08), facing East-West (w=5.0 along Z, h=7.0)
    wb.add_box(col, "FogGate_Pier_S", (portal_x, portal_y + portal_h * 0.5, portal_z - 2.9),
               (1.2, portal_h, 0.8), mat_key="wall")
    wb.add_box(col, "FogGate_Pier_N", (portal_x, portal_y + portal_h * 0.5, portal_z + 2.9),
               (1.2, portal_h, 0.8), mat_key="wall")
    wb.add_box(col, "FogGate_Lintel", (portal_x, portal_y + portal_h + 0.5, portal_z),
               (1.2, 1.2, portal_w + 1.6), mat_key="wall")
    wb.add_box(col, "FogGate_Veil_P_08_09", (portal_x, portal_y + portal_h * 0.5, portal_z),
               (0.25, portal_h, portal_w), mat_key="fog")

    # 3. Authentic East-High Terraced & Sloping Westward Descent (Y=81.86 -> 78.0 -> 74.11)
    # 3a. Upper Westward Descent (X=-211.0 -> -219.0, Y=81.86 -> 78.0)
    # Central broad ceremonial steps aligned with the Fog Gate (Z=311.5..318.5, width=7.0m)
    wb.add_stairs(col, "Boss_Upper_West_Stairs",
                  (-211.0, portal_y, 315.0),
                  (-219.0, mid_y, 315.0),
                  width=7.0, step_h=0.25, mat_key="stairs", add_rails=False)
    # Flanking sloped graveyard embankment ramps (North: Z=318.5..324.0, South: Z=308.0..311.5)
    wb.add_ramp(col, "Boss_Upper_West_Ramp_N",
                (-211.0, portal_y, 321.25),
                (-219.0, mid_y, 321.25),
                width=5.5, thickness=4.0, mat_key="boss")
    wb.add_ramp(col, "Boss_Upper_West_Ramp_S",
                (-211.0, portal_y, 309.75),
                (-219.0, mid_y, 309.75),
                width=3.5, thickness=4.0, mat_key="boss")
    # Solid masonry fill under Upper West Stairs
    wb.add_floor(col, "Boss_Upper_West_Fill", -219.0, -211.0, z_min, 324.0,
                 top_y=mid_y - 0.1, thickness=4.0, mat_key="boss")

    # Low stone balustrade parapet along the North overlook edge of the Upper Terrace (Z=324.0)
    wb.add_wall_segment(col, "Entry_Terrace_Parapet_N", (-211.0, 323.7), (portal_x - 0.8, 323.7),
                        portal_y, 1.1, thickness=0.6, mat_key="wall")
    # Retaining wall & sloped cheek along the North edge of the Upper West Descent
    wb.add_ramp(col, "Upper_Descent_Curb_N",
                (-211.0, portal_y + 0.9, 323.7),
                (-219.0, mid_y + 0.9, 323.7),
                width=0.6, thickness=1.8, mat_key="wall")

    # 3b. Mid-Terrace Graveyard Plateau (X=-226.0..-219.0, Z=308.0..326.0, Y=78.0)
    wb.add_floor(col, "Boss_Mid_Terrace", -226.0, -219.0, z_min, 326.0,
                 top_y=mid_y, thickness=4.0, mat_key="boss")

    # 3c. Lower Westward Descent (X=-226.0 -> -234.0, Y=78.0 -> 74.11)
    # Broad ceremonial steps (Z=312.5..319.5, width=7.0m)
    wb.add_stairs(col, "Boss_Lower_West_Stairs",
                  (-226.0, mid_y, 316.0),
                  (-234.0, arena_y, 316.0),
                  width=7.0, step_h=0.25, mat_key="stairs", add_rails=False)
    # Flanking sloped graveyard ramps (North: Z=319.5..326.0, South: Z=308.0..312.5)
    wb.add_ramp(col, "Boss_Lower_West_Ramp_N",
                (-226.0, mid_y, 322.75),
                (-234.0, arena_y, 322.75),
                width=6.5, thickness=1.2, mat_key="boss")
    wb.add_ramp(col, "Boss_Lower_West_Ramp_S",
                (-226.0, mid_y, 310.25),
                (-234.0, arena_y, 310.25),
                width=4.5, thickness=1.2, mat_key="boss")

    # 3d. Northward Sloping Ramp from Mid Terrace into main courtyard (Z=326.0 -> 334.0, Y=78.0 -> 74.11)
    # Lets players cut directly NW toward Godrick Grace (-232.76, 74.11, 345.13)
    wb.add_ramp(col, "Boss_Mid_Terrace_North_Ramp",
                (-222.5, mid_y, 326.0),
                (-222.5, arena_y, 334.0),
                width=7.0, thickness=1.2, mat_key="boss")
    # Sloped triangular-style transition shoulder at NW corner of Mid Terrace
    wb.add_ramp(col, "Boss_Mid_Terrace_NW_Corner_Ramp",
                (-226.0, mid_y, 326.0),
                (-232.5, arena_y, 332.5),
                width=5.2, thickness=1.0, mat_key="boss")

    # 4. Perimeter High Gothic Stone Walls (16m tall: Y=74.11 -> 90.11)
    # West wall (solid)
    wb.add_wall_segment(col, "Arena_Wall_W", (x_min, z_min), (x_min, z_max),
                        arena_y, wall_h, wall_t, mat_key="wall")
    # South wall (solid)
    wb.add_wall_segment(col, "Arena_Wall_S", (x_min, z_min), (x_max, z_min),
                        arena_y, wall_h, wall_t, mat_key="wall")
    # East wall with Fog Gate portal opening at Z=314.08 (Z=311.58..316.58, Y=81.86..88.86)
    z_gate_s = portal_z - portal_w * 0.5  # 311.58
    z_gate_n = portal_z + portal_w * 0.5  # 316.58
    wb.add_wall_segment(col, "Arena_Wall_E_South", (x_max, z_min), (x_max, z_gate_s),
                        arena_y, wall_h, wall_t, mat_key="wall")
    wb.add_wall_segment(col, "Arena_Wall_E_North", (x_max, z_gate_n), (x_max, z_max),
                        arena_y, wall_h, wall_t, mat_key="wall")
    # Masonry below Fog Gate threshold (Y=74.11 -> 81.86) & lintel above (Y=88.86 -> 90.11)
    wb.add_wall_segment(col, "Arena_Wall_E_Portal_Base", (x_max, z_gate_s), (x_max, z_gate_n),
                        arena_y, portal_y - arena_y, wall_t, mat_key="wall")
    wb.add_wall_segment(col, "Arena_Wall_E_Portal_Lintel", (x_max, z_gate_s), (x_max, z_gate_n),
                        portal_y + portal_h, (arena_y + wall_h) - (portal_y + portal_h), wall_t, mat_key="wall")

    # North wall flanking the 14m-wide opening for the Grand North Steps (centered at X=-232.5)
    wb.add_wall_segment(col, "Arena_Wall_N_West", (x_min, z_max), (-239.5, z_max),
                        arena_y, wall_h, wall_t, mat_key="wall")
    wb.add_wall_segment(col, "Arena_Wall_N_East", (-225.5, z_max), (x_max, z_max),
                        arena_y, wall_h, wall_t, mat_key="wall")

    # Crenellated battlement parapets along top of the 16m perimeter walls
    top_y = arena_y + wall_h
    wb.add_battlement_parapet(col, "Arena_Parapet_W", (x_min, z_min + 4.0), (x_min, z_max - 4.0), top_y)
    wb.add_battlement_parapet(col, "Arena_Parapet_E", (x_max, z_gate_n + 1.5), (x_max, z_max - 4.0), top_y)
    wb.add_battlement_parapet(col, "Arena_Parapet_S", (x_min + 4.0, z_min), (x_max - 4.0, z_min), top_y)
    wb.add_battlement_parapet(col, "Arena_Parapet_NW", (x_min + 4.0, z_max), (-240.0, z_max), top_y)
    wb.add_battlement_parapet(col, "Arena_Parapet_NE", (-225.0, z_max), (x_max - 4.0, z_max), top_y)

    # 5. Interior Gothic Colonnades & Raised Walkways (clear of East-High terraced descent)
    build_colonnade_run(col, "Colonnade_W", x_min, z_min + 4.5, x_min, z_max - 4.5,
                        arena_y, wall_h, inward_dir_xz=(1.0, 0.0), n_bays=8, walkway_y=82.0)
    build_colonnade_run(col, "Colonnade_E", x_max, 328.0, x_max, z_max - 4.5,
                        arena_y, wall_h, inward_dir_xz=(-1.0, 0.0), n_bays=5, walkway_y=82.0)
    build_colonnade_run(col, "Colonnade_S", x_min + 4.5, z_min, -236.0, z_min,
                        arena_y, wall_h, inward_dir_xz=(0.0, 1.0), n_bays=4, walkway_y=82.0)
    build_colonnade_run(col, "Colonnade_NW", x_min + 4.5, z_max, -240.5, z_max,
                        arena_y, wall_h, inward_dir_xz=(0.0, -1.0), n_bays=3, walkway_y=82.0)
    build_colonnade_run(col, "Colonnade_NE", -224.5, z_max, x_max - 4.5, z_max,
                        arena_y, wall_h, inward_dir_xz=(0.0, -1.0), n_bays=3, walkway_y=82.0)

    # 6. Towering 26m Corner Turrets
    build_corner_turret(col, "Turret_SW", x_min, z_min, arena_y, height=26.0)
    build_corner_turret(col, "Turret_SE", x_max, z_min, arena_y, height=26.0)
    build_corner_turret(col, "Turret_NW", x_min, z_max, arena_y, height=26.0)
    build_corner_turret(col, "Turret_NE", x_max, z_max, arena_y, height=26.0)

    # 7. Landmark Whitebox Props & Site of Grace
    build_dragon_carcass_plinth(col, -248.0, arena_y, 348.0)
    build_gravestone_clusters(col, arena_y, mid_terrace_y=mid_y)
    wb.add_grace_marker(col, "godrick", (-232.76, 74.11, 345.13))


def build_throne_room_and_steps(col):
    """Section 2: Grand North Steps (Z=376..388) & Stormveil Throne Room (X=-250..-215, Z=388..422)."""
    arena_y = 74.11
    throne_y = 78.5
    ceil_h = 18.0  # Ceiling at Y=96.5
    x_min, x_max = -250.0, -215.0
    z_min, z_max = 388.0, 422.0
    center_x = 0.5 * (x_min + x_max)  # -232.5
    wall_t = 1.6

    # Broad ceremonial staircase (width=12.0m) from Z=376 (Y=74.11) to Z=388 (Y=78.5)
    wb.add_stairs(col, "Grand_North_Steps",
                  (center_x, arena_y, 376.0),
                  (center_x, throne_y, 388.0),
                  width=12.0, step_h=0.25, mat_key="stairs", add_rails=True)

    # Flanking monumental entrance wing walls & portico pillars along the Grand North Steps
    for side, sx in (("W", center_x - 7.0), ("E", center_x + 7.0)):
        wb.add_box(col, f"Grand_Steps_WingWall_{side}", (sx, arena_y + 4.5, 382.0),
                   (1.6, 9.0, 12.0), mat_key="wall")
        wb.add_cylinder(col, f"Grand_Steps_Pillar_S_{side}", (sx, arena_y + 7.5, 376.5),
                        radius=1.2, height=15.0, segments=14, mat_key="wall")

    # Throne Room main nave floor (Y=78.5)
    wb.add_floor(col, "ThroneRoom_Floor", x_min, x_max, z_min, z_max,
                 top_y=throne_y, thickness=1.2, mat_key="floor")

    # Throne Room perimeter walls (Y=78.5 -> 96.5, height=18.0m)
    wb.add_wall_with_door(col, "ThroneRoom_Wall_S", (x_min, z_min), (x_max, z_min),
                          throne_y, ceil_h, door_w=10.0, door_h=11.0,
                          door_offset_frac=0.5, thickness=wall_t, mat_key="wall")
    wb.add_wall_segment(col, "ThroneRoom_Wall_N", (x_min, z_max), (x_max, z_max),
                        throne_y, ceil_h, wall_t, mat_key="wall")
    wb.add_wall_segment(col, "ThroneRoom_Wall_E", (x_max, z_min), (x_max, z_max),
                        throne_y, ceil_h, wall_t, mat_key="wall")
    # West wall with NW doorway at Z=415.0 leading to Side Passage, Shabriri Grape Chamber & Liurnia Exit
    nw_door_frac = (415.0 - z_min) / (z_max - z_min)
    wb.add_wall_with_door(col, "ThroneRoom_Wall_W", (x_min, z_min), (x_min, z_max),
                          throne_y, ceil_h, door_w=3.6, door_h=5.0,
                          door_offset_frac=nw_door_frac, thickness=wall_t, mat_key="wall")
    wb.add_box(col, "ThroneRoom_NW_Door_Frame_S", (x_min - 0.1, throne_y + 2.5, 413.1),
               (1.9, 5.0, 0.35), mat_key="interactive")
    wb.add_box(col, "ThroneRoom_NW_Door_Frame_N", (x_min - 0.1, throne_y + 2.5, 416.9),
               (1.9, 5.0, 0.35), mat_key="interactive")
    wb.add_box(col, "ThroneRoom_NW_Door_Frame_Top", (x_min - 0.1, throne_y + 5.15, 415.0),
               (1.9, 0.35, 4.1), mat_key="interactive")

    # Tall vaulted nave ceiling (Y=96.5) + transverse gothic vault ribs + exterior pitched roof
    wb.add_floor(col, "ThroneRoom_Ceiling_Slab", x_min - 0.6, x_max + 0.6, z_min - 0.6, z_max + 0.6,
                 top_y=throne_y + ceil_h + 0.8, thickness=0.8, mat_key="wall")
    col_zs = [393.0, 399.5, 406.0, 412.5]
    for idx, cz in enumerate(col_zs):
        wb.add_box(col, f"ThroneRoom_VaultRib_{idx}", (center_x, throne_y + ceil_h - 0.6, cz),
                   (x_max - x_min - 1.6, 1.2, 1.2), mat_key="wall")
        wb.add_box(col, f"ThroneRoom_Buttress_E_{idx}", (x_max + 1.4, throne_y + 8.0, cz),
                   (1.8, 16.0, 1.6), mat_key="wall")
        if cz < 411.0:
            wb.add_box(col, f"ThroneRoom_Buttress_W_{idx}", (x_min - 1.4, throne_y + 8.0, cz),
                       (1.8, 16.0, 1.6), mat_key="wall")

    wb.add_pitched_roof(col, "ThroneRoom_Pitched_Roof",
                        (center_x, throne_y + ceil_h + 0.8, 0.5 * (z_min + z_max)),
                        size_x=(x_max - x_min) + 2.0,
                        size_z=(z_max - z_min) + 2.0,
                        ridge_h=9.0, axis="Z", mat_key="roof_deco")

    # Flanking rows of massive nave columns
    for side, col_x in (("W", -241.5), ("E", -223.5)):
        for idx, cz in enumerate(col_zs):
            wb.add_box(col, f"Throne_Col_{side}_{idx}_Base", (col_x, throne_y + 0.6, cz),
                       (2.8, 1.2, 2.8), mat_key="wall")
            wb.add_cylinder(col, f"Throne_Col_{side}_{idx}_Shaft",
                            (col_x, throne_y + ceil_h * 0.5, cz),
                            radius=1.15, height=ceil_h, segments=16, mat_key="wall")
            wb.add_box(col, f"Throne_Col_{side}_{idx}_Cap", (col_x, throne_y + ceil_h - 0.75, cz),
                       (2.9, 1.5, 2.9), mat_key="wall")

    # Raised royal throne dais (+1.5m -> Y=80.0) at North end (X=-232.8, Z=416)
    dais_y = throne_y + 1.5  # 80.0
    throne_cx = -232.8
    wb.add_floor(col, "Royal_Throne_Dais", throne_cx - 6.5, throne_cx + 6.5, 412.5, 421.2,
                 top_y=dais_y, thickness=1.6, mat_key="boss")
    wb.add_stairs(col, "Royal_Dais_Steps",
                  (throne_cx, throne_y, 409.5),
                  (throne_cx, dais_y, 412.5),
                  width=9.0, step_h=0.25, mat_key="stairs", add_rails=False)

    wb.add_box(col, "Royal_Throne_Seat", (throne_cx, dais_y + 0.6, 417.0),
               (2.6, 1.2, 2.0), mat_key="boss")
    wb.add_box(col, "Royal_Throne_Back", (throne_cx, dais_y + 2.6, 418.1),
               (2.8, 5.2, 0.7), mat_key="wall")
    wb.add_box(col, "Royal_Throne_Arm_W", (throne_cx - 1.35, dais_y + 1.15, 417.0),
               (0.45, 1.3, 2.1), mat_key="wall")
    wb.add_box(col, "Royal_Throne_Arm_E", (throne_cx + 1.35, dais_y + 1.15, 417.0),
               (0.45, 1.3, 2.1), mat_key="wall")
    for side, bx in (("W", throne_cx - 4.8), ("E", throne_cx + 4.8)):
        wb.add_cylinder(col, f"Royal_Dais_Pillar_{side}", (bx, dais_y + 2.2, 415.5),
                        radius=0.55, height=4.4, segments=12, mat_key="wall")


def build_side_passage_and_liurnia_exit(col):
    """
    Section 3: NW Throne Room doorway -> winding stone cellar staircase (Y=78.5 -> 72.0)
    -> East ladder alcove & vertical sub-ladder (Y=72.0 -> 66.0) into Shabriri Grape crypt chamber
    -> iconic cliffside balcony overlook (Z=429..445, Y=72.0) facing Liurnia of the Lakes.
    """
    y_top = 78.5
    y_mid = 75.25
    y_bot = 72.0
    y_crypt = 66.0
    wall_t = 0.8

    # 1. Upper Vestibule just outside Throne Room NW doorway (X=-256..-250, Z=412..418, Y=78.5)
    wb.add_room_shell(col, "Cellar_Vestibule_Top", -256.0, -250.0, 412.0, 418.0,
                      floor_y=y_top, ceiling_h=5.5, wall_t=wall_t,
                      open_sides=("E", "N"), mat_floor="floor", mat_wall="wall", has_roof=True)

    # 2. Flight 1 descending North: (-253.0, 78.5, 418.0) -> (-253.0, 75.25, 424.5)
    wb.add_stairs(col, "Cellar_Stairs_Flight1",
                  (-253.0, y_top, 418.0),
                  (-253.0, y_mid, 424.5),
                  width=4.0, step_h=0.25, mat_key="stairs", add_rails=False)
    wb.add_wall_segment(col, "Cellar_F1_Wall_W", (-255.4, 418.0), (-255.4, 424.5),
                        y_mid - 0.5, (y_top + 5.5) - (y_mid - 0.5), wall_t, mat_key="wall")
    wb.add_wall_segment(col, "Cellar_F1_Wall_E", (-250.6, 418.0), (-250.6, 424.5),
                        y_mid - 0.5, (y_top + 5.5) - (y_mid - 0.5), wall_t, mat_key="wall")
    wb.add_floor(col, "Cellar_F1_Ceil", -255.8, -250.2, 418.0, 424.5,
                 top_y=y_top + 6.1, thickness=0.6, mat_key="wall")

    # 3. Mid Cellar Landing turning East (X=-255.8..-247.5, Z=424.5..429.0, Y=75.25)
    wb.add_room_shell(col, "Cellar_Mid_Landing", -255.8, -247.5, 424.5, 429.0,
                      floor_y=y_mid, ceiling_h=5.5, wall_t=wall_t,
                      open_sides=("S", "E"), mat_floor="crypt", mat_wall="wall", has_roof=True)
    wb.add_wall_segment(col, "Cellar_Mid_Wall_S_East", (-250.6, 424.5), (-247.5, 424.5),
                        y_mid, 5.5, wall_t, mat_key="wall")

    # 4. Flight 2 descending East: (-247.5, 75.25, 426.75) -> (-240.5, 72.0, 426.75)
    wb.add_stairs(col, "Cellar_Stairs_Flight2",
                  (-247.5, y_mid, 426.75),
                  (-240.5, y_bot, 426.75),
                  width=3.8, step_h=0.25, mat_key="stairs", add_rails=False)
    wb.add_wall_segment(col, "Cellar_F2_Wall_S", (-247.5, 424.5), (-240.5, 424.5),
                        y_bot - 0.5, (y_mid + 5.5) - (y_bot - 0.5), wall_t, mat_key="wall")
    wb.add_wall_segment(col, "Cellar_F2_Wall_N", (-247.5, 429.0), (-240.5, 429.0),
                        y_bot - 0.5, (y_mid + 5.5) - (y_bot - 0.5), wall_t, mat_key="wall")
    wb.add_floor(col, "Cellar_F2_Ceil", -247.5, -240.5, 424.1, 429.4,
                 top_y=y_mid + 6.1, thickness=0.6, mat_key="wall")

    # 5. Lower Cellar Exit Chamber (X=-240.5..-234.0, Z=424.5..429.0, Y=72.0)
    # Opens West to Flight 2, North to Liurnia Overlook, and East to Shabriri Grape Sub-Ladder Alcove
    wb.add_room_shell(col, "Cellar_Exit_Chamber", -240.5, -234.0, 424.5, 429.0,
                      floor_y=y_bot, ceiling_h=5.8, wall_t=wall_t,
                      open_sides=("W",),
                      doors={"N": (4.4, 5.0, 0.5), "E": (2.8, 4.2, 0.5)},
                      mat_floor="crypt", mat_wall="wall", has_roof=True)

    # 5b. Sub-Ladder Alcove (Y=72.0) & Sunken 'Shabriri Grape' Crypt Chamber (Y=66.0)
    # Upper alcove landing (X=-234.0..-231.2, Z=424.5..429.0, Y=72.0) with open ladder hatch
    # at X=-231.2..-228.5, Z=424.5..429.0
    wb.add_floor(col, "Shabriri_Ladder_Alcove_Floor", -234.0, -231.2, 424.5, 429.0,
                 top_y=y_bot, thickness=0.6, mat_key="crypt")
    wb.add_floor(col, "Shabriri_Ladder_Alcove_Ceil", -234.0, -228.1, 424.1, 429.4,
                 top_y=y_bot + 6.0, thickness=0.6, mat_key="wall")
    wb.add_wall_segment(col, "Shabriri_Alcove_Wall_S", (-234.0, 424.5), (-228.5, 424.5),
                        y_bot, 5.4, wall_t, mat_key="wall")
    wb.add_wall_segment(col, "Shabriri_Alcove_Wall_N", (-234.0, 429.0), (-228.5, 429.0),
                        y_bot, 5.4, wall_t, mat_key="wall")
    wb.add_wall_segment(col, "Shabriri_Alcove_Wall_E", (-228.5, 424.5), (-228.5, 429.0),
                        y_bot, 5.4, wall_t, mat_key="wall")

    # Vertical Sub-Ladder descending 6.0m from Y=72.0 down to Y=66.0 (mounted on East shaft wall)
    wb.add_ladder(col, "Shabriri_Grape_SubLadder", (-228.95, y_crypt, 426.75),
                  height=(y_bot - y_crypt) + 0.4, width=1.0, facing_deg=90.0)
    wb.add_box(col, "Shabriri_Ladder_Post_S", (-229.1, y_bot + 0.65, 426.15), (0.25, 1.3, 0.25), mat_key="interactive")
    wb.add_box(col, "Shabriri_Ladder_Post_N", (-229.1, y_bot + 0.65, 427.35), (0.25, 1.3, 0.25), mat_key="interactive")

    # Sunken 'Shabriri Grape' Crypt Chamber (X=-234.0..-224.5, Z=423.5..432.0, floor_y=66.0, ceil_h=4.2)
    crypt_h = 4.2  # Ceiling underside at 70.2, slab top at 70.8 (strictly below Overlook bottom 70.8)
    wb.add_floor(col, "Shabriri_Crypt_Floor", -234.0, -224.5, 423.5, 432.0,
                 top_y=y_crypt, thickness=0.6, mat_key="crypt")
    # Perimeter walls of the sunken crypt chamber
    wb.add_wall_segment(col, "Shabriri_Crypt_Wall_W", (-234.0, 423.5), (-234.0, 432.0),
                        y_crypt, crypt_h + 1.8, wall_t, mat_key="wall")
    wb.add_wall_segment(col, "Shabriri_Crypt_Wall_E", (-224.5, 423.5), (-224.5, 432.0),
                        y_crypt, crypt_h, wall_t, mat_key="wall")
    wb.add_wall_segment(col, "Shabriri_Crypt_Wall_S", (-234.0, 423.5), (-224.5, 423.5),
                        y_crypt, crypt_h, wall_t, mat_key="wall")
    wb.add_wall_segment(col, "Shabriri_Crypt_Wall_N", (-234.0, 432.0), (-224.5, 432.0),
                        y_crypt, crypt_h, wall_t, mat_key="wall")
    # Split crypt ceiling slabs leaving the ladder hatch (X=-231.2..-228.5, Z=424.5..429.0) open
    wb.add_floor(col, "Shabriri_Crypt_Ceil_W", -234.0, -231.2, 423.5, 432.0,
                 top_y=y_crypt + crypt_h + 0.6, thickness=0.6, mat_key="wall")
    wb.add_floor(col, "Shabriri_Crypt_Ceil_E", -228.5, -224.5, 423.5, 432.0,
                 top_y=y_crypt + crypt_h + 0.6, thickness=0.6, mat_key="wall")
    wb.add_floor(col, "Shabriri_Crypt_Ceil_N", -231.2, -228.5, 429.0, 432.0,
                 top_y=y_crypt + crypt_h + 0.6, thickness=0.6, mat_key="wall")
    # Shabriri Grape spectral shrine / item plinth inside the east half of the crypt
    wb.add_box(col, "Shabriri_Grape_Plinth", (-226.4, y_crypt + 0.45, 427.8),
               (1.6, 0.9, 2.2), mat_key="boss")
    wb.add_cylinder(col, "Shabriri_Grape_Marker", (-226.4, y_crypt + 1.15, 427.8),
                    radius=0.28, height=0.5, segments=10, mat_key="grace")
    for idx, (px, pz) in enumerate(((-231.8, 425.2), (-231.8, 430.2), (-226.2, 425.2), (-226.2, 430.2))):
        wb.add_cylinder(col, f"Shabriri_Crypt_Pillar_{idx}", (px, y_crypt + crypt_h * 0.5, pz),
                        radius=0.35, height=crypt_h, segments=10, mat_key="wall")

    # 6. Iconic Cliffside Balcony Overlook (Z=429..445, Y=72.0) gazing North toward Liurnia
    # Broad main overlook terrace (Z=429..438)
    wb.add_floor(col, "Liurnia_Overlook_Main", -248.0, -220.0, 429.0, 438.0,
                 top_y=y_bot, thickness=1.2, mat_key="floor")
    # Projecting scenic balcony prow (Z=438..445)
    wb.add_floor(col, "Liurnia_Overlook_Prow", -241.0, -227.0, 438.0, 445.0,
                 top_y=y_bot, thickness=1.2, mat_key="boss")

    # Low stone balustrades / parapets along the cliffside edges (preserving open vista)
    rail_h = 1.1
    rail_t = 0.55
    wb.add_wall_segment(col, "Overlook_Rail_W", (-248.0, 429.0), (-248.0, 438.0),
                        y_bot, rail_h, rail_t, mat_key="wall")
    wb.add_wall_segment(col, "Overlook_Rail_NW_Step", (-248.0, 438.0), (-241.0, 438.0),
                        y_bot, rail_h, rail_t, mat_key="wall")
    wb.add_wall_segment(col, "Overlook_Rail_E", (-220.0, 429.0), (-220.0, 438.0),
                        y_bot, rail_h, rail_t, mat_key="wall")
    wb.add_wall_segment(col, "Overlook_Rail_NE_Step", (-227.0, 438.0), (-220.0, 438.0),
                        y_bot, rail_h, rail_t, mat_key="wall")
    wb.add_wall_segment(col, "Overlook_Prow_Rail_W", (-241.0, 438.0), (-241.0, 445.0),
                        y_bot, rail_h, rail_t, mat_key="wall")
    wb.add_wall_segment(col, "Overlook_Prow_Rail_E", (-227.0, 438.0), (-227.0, 445.0),
                        y_bot, rail_h, rail_t, mat_key="wall")
    wb.add_wall_segment(col, "Overlook_Prow_Rail_N", (-241.0, 445.0), (-227.0, 445.0),
                        y_bot, rail_h, rail_t, mat_key="wall")

    for tag, px, pz in (
        ("Prow_W", -240.7, 444.7),
        ("Prow_E", -227.3, 444.7),
        ("Terrace_W", -247.7, 437.7),
        ("Terrace_E", -220.3, 437.7),
    ):
        wb.add_cylinder(col, f"Overlook_Pillar_{tag}", (px, y_bot + 1.6, pz),
                        radius=0.6, height=3.2, segments=10, mat_key="wall")


def build_cliff_foundation(col):
    """Section 4: Solid stepped cliff foundation massing underneath Arena, Throne Room, Crypt & Overlook down to Y=30.0."""
    # Upper masonry/rock plinth under Boss Arena (Y=60 -> 72.9)
    wb.add_floor(col, "Cliff_Arena_Upper", -268.0, -200.0, 305.0, 378.0,
                 top_y=72.9, thickness=12.9, mat_key="cliff")
    # Mid cliff tier under Boss Arena & Grand Steps (Y=45 -> 60)
    wb.add_floor(col, "Cliff_Arena_Mid", -273.0, -196.0, 302.0, 389.0,
                 top_y=60.0, thickness=15.0, mat_key="cliff")
    # Broad base cliff massing under entire complex down to Y=30.0 (Y=30 -> 45)
    wb.add_floor(col, "Cliff_Base_South", -278.0, -192.0, 299.0, 392.0,
                 top_y=45.0, thickness=15.0, mat_key="cliff")

    # Upper foundation under Grand Steps & Throne Room (Y=60 -> 77.3, staying east of cellar Flight 1 X=-250)
    wb.add_floor(col, "Cliff_Throne_Upper", -250.5, -213.0, 378.0, 423.0,
                 top_y=77.3, thickness=17.3, mat_key="cliff")
    # Support rock under Cellar, Shabriri Grape Crypt (floor Y=66.0) & Liurnia Overlook
    # Stays strictly below Y=65.2 so neither cellar stairs nor the sunken crypt ever clip
    wb.add_floor(col, "Cliff_Cellar_Overlook_Upper", -258.0, -218.0, 412.0, 446.5,
                 top_y=65.2, thickness=5.2, mat_key="cliff")
    # Mid cliff tier under Throne Room & Overlook (Y=45 -> 60)
    wb.add_floor(col, "Cliff_North_Mid", -264.0, -208.0, 388.0, 450.0,
                 top_y=60.0, thickness=15.0, mat_key="cliff")
    # Deep base cliff tier under Throne Room & Lake-Facing Overlook down to Y=30.0 (Y=30 -> 45)
    wb.add_floor(col, "Cliff_North_Base", -270.0, -202.0, 390.0, 455.0,
                 top_y=45.0, thickness=15.0, mat_key="cliff")


def main():
    col = wb.reset_scene("zone_09")
    build_godrick_boss_arena(col)
    build_throne_room_and_steps(col)
    build_side_passage_and_liurnia_exit(col)
    build_cliff_foundation(col)

    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "stormveil")
    wb.export_zone(
        "zone_09",
        out_dir,
        portals_verified=["P_08_09_godrick_fog_gate"],
        runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "stormveil"),
    )


if __name__ == "__main__":
    main()
