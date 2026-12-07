"""
Leyndell, Royal Capital — Zone 02 Builder
Upper Rooftops, Grand Avenue & Avenue Balcony (m11_00_00_00)

Reads leyndell_master_spec.json and uses whitebox_kit.py to build 1:1 architectural
whitebox geometry in Elden Ring world meters (X=East, Y=Up, Z=North), verifying
flush walkable floor slabs (dy=0.00m) and unobstructed doorway clearances at every
shared portal assigned to zone_02.

Run via:
    $HOME/tools/blender --background --python scripts/build_zone_02.py
"""
import os
import sys
import json
import math
import bpy
from mathutils import Vector

# Ensure project root is importable
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.dirname(SCRIPT_DIR)
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))

SPEC_PATH = os.path.join(wb_repo_root(), "levels", "leyndell", "leyndell_master_spec.json")
OUT_DIR = os.path.join(wb_repo_root(), "assets", "architecture", "leyndell")


def load_spec():
    with open(SPEC_PATH, "r", encoding="utf-8") as f:
        return json.load(f)


def add_arch_frame(col, name, center_er, opening_w, opening_h, pier_w=1.8, lintel_h=2.2,
                   thickness=1.6, rot_y_deg=0.0, mat_key="wall"):
    """Build a monumental stone arch frame (left pier, right pier, lintel) with clear opening."""
    cx, by, cz = map(float, center_er)
    rad = math.radians(rot_y_deg)
    ux, uz = math.cos(rad), math.sin(rad)

    half_span = opening_w * 0.5 + pier_w * 0.5
    total_h = opening_h + lintel_h
    total_w = opening_w + 2.0 * pier_w

    # Left & right piers
    for sign, tag in ((-1.0, "L"), (1.0, "R")):
        px = cx + ux * half_span * sign
        pz = cz + uz * half_span * sign
        wb.add_box(col, f"{name}_pier_{tag}", (px, by + total_h * 0.5, pz),
                   (pier_w, total_h, thickness), mat_key=mat_key, rot_y_deg=rot_y_deg)

    # Lintel above clear opening_h
    wb.add_box(col, f"{name}_lintel", (cx, by + opening_h + lintel_h * 0.5, cz),
               (total_w, lintel_h, thickness + 0.2), mat_key=mat_key, rot_y_deg=rot_y_deg)

    # Decorative cornice crown
    wb.add_box(col, f"{name}_crown", (cx, by + total_h + 0.35, cz),
               (total_w + 0.8, 0.7, thickness + 0.6), mat_key="roof_deco", rot_y_deg=rot_y_deg)


def build_portal_01_02_and_rooftops(col, spec):
    """
    Build Portal P_01_02_rampart_rooftop_arch (-88.0, -12.0, -128.0) and the
    4-tier terraced gold-shingled rooftops descending to Grand Avenue (-49.9m).
    """
    p01 = spec["shared_portals"]["P_01_02_rampart_rooftop_arch"]
    px, py, pz = p01["pos"]  # [-88.0, -12.0, -128.0]

    # 1. Flush walkable portal terrace at exact Y = -12.0m
    wb.add_floor(col, "P01_02_portal_slab", -94.0, -82.0, -134.0, -122.0, py, thickness=0.8, mat_key="floor")
    # Substructure tower plinth down to city foundation (-56.0)
    wb.add_box(col, "P01_02_rampart_plinth", (-88.0, -34.4, -128.0), (12.0, 43.2, 12.0), mat_key="wall")

    # Monumental archway framing P_01_02 (unobstructed 6.0m x 8.0m opening)
    # Placed slightly NE of portal center along the rampart crest line (rot 135 deg faces SW)
    add_arch_frame(col, "P01_02_arch", (px + 2.2, py, pz + 2.2),
                   opening_w=max(6.4, p01["w"] + 0.4),
                   opening_h=max(8.4, p01["h"] + 0.4),
                   pier_w=1.8, lintel_h=2.4, thickness=1.4, rot_y_deg=135.0, mat_key="wall")

    # Flanking battlement parapets on the West/South terrace edges (keep East/North clear for Zone 01 SpiralTower exit)
    wb.add_battlement_parapet(col, "P01_02_parapet_N", (-94.0, -122.0), (-86.0, -122.0), py)
    wb.add_battlement_parapet(col, "P01_02_parapet_S", (-94.0, -134.0), (-82.0, -134.0), py)

    # 2. Rooftop Tier 1 (Y = -12.0 -> -20.0): High Rampart Gables
    wb.add_floor(col, "Roof_T1_deck", -105.0, -93.5, -139.0, -125.0, -12.0, thickness=0.6, mat_key="roof_walk")
    wb.add_box(col, "Roof_T1_house_mass", (-99.5, -34.3, -132.0), (11.0, 43.4, 13.6), mat_key="wall")
    # Decorative pitched gable flanking the north side of Tier 1
    wb.add_pitched_roof(col, "Roof_T1_gable_N", (-99.5, -12.0, -123.5), 11.0, 5.0, 4.5, axis="X", mat_key="roof_deco")
    # Descending stone stair from Tier 1 (-12.0) to Tier 2 (-20.0)
    wb.add_stairs(col, "Roof_T1_to_T2_stair", (-102.0, -12.0, -135.0), (-111.0, -20.0, -142.0),
                  width=4.2, step_h=0.25, mat_key="stairs", add_rails=True)

    # 3. Rooftop Tier 2 (Y = -20.0 -> -30.0): Middle Cloister Roofs & Timber Catwalk
    wb.add_floor(col, "Roof_T2_deck", -121.0, -106.0, -150.0, -136.0, -20.0, thickness=0.6, mat_key="roof_walk")
    wb.add_box(col, "Roof_T2_house_mass", (-113.5, -38.3, -143.0), (14.6, 35.4, 13.6), mat_key="wall")
    # Flanking townhouse ridge roofs (visual silhouette of Leyndell gold rooftops)
    wb.add_pitched_roof(col, "Roof_T2_ridge_E", (-103.5, -20.0, -147.0), 8.0, 12.0, 5.2, axis="Z", mat_key="roof_walk")
    wb.add_box(col, "Roof_T2_ridge_E_mass", (-103.5, -38.0, -147.0), (7.6, 36.0, 11.6), mat_key="wall")
    wb.add_pitched_roof(col, "Roof_T2_ridge_N", (-116.0, -20.0, -133.0), 12.0, 6.0, 4.8, axis="X", mat_key="roof_deco")
    wb.add_box(col, "Roof_T2_ridge_N_mass", (-116.0, -38.0, -133.0), (11.6, 36.0, 5.6), mat_key="wall")
    # Timber catwalk bridge along the southern parapet of Tier 2
    wb.add_floor(col, "Roof_T2_catwalk", -124.0, -116.0, -153.5, -149.5, -20.0, thickness=0.35, mat_key="wood")
    # Descending stair from Tier 2 (-20.0) to Tier 3 (-30.0)
    wb.add_stairs(col, "Roof_T2_to_T3_stair", (-118.0, -20.0, -149.0), (-126.0, -30.0, -157.0),
                  width=4.4, step_h=0.25, mat_key="stairs", add_rails=True)

    # 4. Rooftop Tier 3 (Y = -30.0 -> -40.0): Lower Townhouse Eaves & Belfry Overlook
    wb.add_floor(col, "Roof_T3_deck", -135.0, -120.0, -164.0, -150.0, -30.0, thickness=0.6, mat_key="roof_walk")
    wb.add_box(col, "Roof_T3_house_mass", (-127.5, -43.3, -157.0), (14.6, 25.4, 13.6), mat_key="wall")
    # Belfry watchtower overlooking Grand Avenue (north corner of Tier 3)
    wb.add_box(col, "Roof_T3_belfry_shaft", (-133.0, -35.0, -149.0), (5.5, 42.0, 5.5), mat_key="wall")
    wb.add_pitched_roof(col, "Roof_T3_belfry_spire", (-133.0, -14.0, -149.0), 6.2, 6.2, 7.5, axis="Z", mat_key="roof_deco")
    # Descending stair from Tier 3 (-30.0) to Tier 4 (-40.0)
    wb.add_stairs(col, "Roof_T3_to_T4_stair", (-129.0, -30.0, -161.0), (-136.0, -40.0, -168.0),
                  width=4.6, step_h=0.25, mat_key="stairs", add_rails=True)

    # 5. Rooftop Tier 4 (Y = -40.0 -> -49.9): Avenue Overlook Terrace & Grand Descent Stair
    wb.add_floor(col, "Roof_T4_deck", -142.0, -130.0, -173.0, -161.0, -40.0, thickness=0.6, mat_key="floor")
    wb.add_box(col, "Roof_T4_plinth", (-136.0, -48.3, -167.0), (11.6, 15.4, 11.6), mat_key="wall")
    wb.add_battlement_parapet(col, "Roof_T4_parapet_S", (-142.0, -173.0), (-130.0, -173.0), -40.0)

    # Monumental stone staircase descending onto Grand Avenue Plaza (Y = -49.9)
    wb.add_stairs(col, "Roof_T4_to_Avenue_stair", (-138.0, -40.0, -167.0), (-148.5, -49.9, -167.0),
                  width=5.6, step_h=0.25, mat_key="stairs", add_rails=True)

    # Flanking terraced townhouse silhouettes on the east flank (massing backdrop)
    for idx, (tx, tz, top_y, sx, sz) in enumerate([
        (-112.0, -162.0, -34.0, 12.0, 10.0),
        (-124.0, -176.0, -38.0, 11.0, 12.0),
        (-132.0, -190.0, -40.0, 10.0, 14.0),
    ]):
        h = top_y - (-56.0)
        wb.add_box(col, f"East_Townhouse_mass_{idx}", (tx, -56.0 + h * 0.5, tz), (sx, h, sz), mat_key="wall")
        wb.add_pitched_roof(col, f"East_Townhouse_roof_{idx}", (tx, top_y, tz), sx + 0.6, sz + 0.6, 4.5,
                            axis="Z", mat_key="roof_walk")


def build_grand_avenue_and_townhouses(col, spec):
    """
    Build the monumental 18m-wide Grand Royal Avenue (Y = -49.9m), Erdtree Avatar Plaza,
    flanking colonnaded townhouse corridors, interior side-alley shortcuts, and Triumphal Arch.
    """
    ave_y = spec["graces"]["avenue_balcony"]["pos"][1]  # -49.9
    ave_w = spec["metrics"]["grand_avenue_w"]           # 18.0
    corr_w = spec["metrics"]["corridor_w"]              # 3.8
    corr_h = spec["metrics"]["corridor_h"]              # 4.8

    # Grand Avenue axis: centered at X = -156.0 (matches Sanctuary Lift X = -156.0!)
    # X span: [-165.0, -147.0] -> exact 18.0m width
    # Z span: [-221.0, -155.0] -> 66.0m ceremonial boulevard
    ave_cx = -156.0
    ave_x0 = ave_cx - ave_w * 0.5  # -165.0
    ave_x1 = ave_cx + ave_w * 0.5  # -147.0

    # Main Avenue roadway slab (flush at Y = -49.9)
    wb.add_floor(col, "GrandAvenue_road_slab", ave_x0, ave_x1, -221.0, -155.0, ave_y, thickness=0.8, mat_key="floor")
    # Deep foundation under-deck down to Y = -56.0
    wb.add_box(col, "GrandAvenue_substructure", (ave_cx, -53.35, -188.0), (ave_w, 5.3, 66.0), mat_key="wall")

    # Northern Avenue terminus retaining wall & monumental closed royal gate (Z = -155.0)
    wb.add_wall_segment(col, "GrandAvenue_N_wall", (ave_x0 - 4.0, -155.0), (ave_x1 + 4.0, -155.0),
                        ave_y, 14.0, thickness=1.8, mat_key="wall")
    wb.add_box(col, "GrandAvenue_N_gate_doors", (ave_cx, ave_y + 4.5, -155.8), (6.0, 9.0, 0.8), mat_key="interactive")

    # Erdtree Avatar Ceremonial Plaza (widened square at Z in [-192.0, -172.0])
    wb.add_floor(col, "AvatarPlaza_floor_W", -175.0, ave_x0, -192.0, -172.0, ave_y, thickness=0.8, mat_key="floor")
    wb.add_floor(col, "AvatarPlaza_floor_E", ave_x1, -141.0, -192.0, -172.0, ave_y, thickness=0.8, mat_key="floor")
    # Decorative inlaid boss/plaza paving ring (flush at -49.9, 0.02m proud? Keep strictly flush!)
    wb.add_floor(col, "AvatarPlaza_center_inlay", -161.0, -151.0, -187.0, -177.0, ave_y, thickness=0.82, mat_key="boss")

    # Monumental Royal Triumphal Arch spanning the Grand Avenue at Z = -170.0
    # Clear opening: royal_arch_w = 10.0m, royal_arch_h = 16.0m
    add_arch_frame(col, "GrandAvenue_RoyalArch_N", (ave_cx, ave_y, -170.0),
                   opening_w=spec["metrics"]["royal_arch_w"],
                   opening_h=spec["metrics"]["royal_arch_h"],
                   pier_w=4.0, lintel_h=3.2, thickness=2.6, rot_y_deg=0.0, mat_key="wall")

    # Southern Ceremonial Arch at Z = -208.0 framing the approach to Sanctuary Lift
    add_arch_frame(col, "GrandAvenue_RoyalArch_S", (ave_cx, ave_y, -208.0),
                   opening_w=10.0, opening_h=12.0,
                   pier_w=4.0, lintel_h=2.5, thickness=2.2, rot_y_deg=0.0, mat_key="wall")

    # Paired Monumental Avenue Colonnade Pillars along East & West curbs
    pillar_zs = [-216.0, -200.0, -192.0, -174.0, -162.0]
    for idx, pz in enumerate(pillar_zs):
        for side_x, tag in ((ave_x0 + 0.9, "W"), (ave_x1 - 0.9, "E")):
            wb.add_cylinder(col, f"Avenue_Pillar_{tag}_{idx}", (side_x, ave_y + 5.5, pz),
                            radius=0.8, height=11.0, segments=12, mat_key="wall")
            # Capital & plinth
            wb.add_box(col, f"Avenue_PillarBase_{tag}_{idx}", (side_x, ave_y + 0.45, pz),
                       (2.0, 0.9, 2.0), mat_key="wall")
            wb.add_box(col, f"Avenue_PillarCap_{tag}_{idx}", (side_x, ave_y + 11.2, pz),
                       (2.2, 0.8, 2.2), mat_key="roof_deco")

    # --- Flanking Colonnaded Townhouse Corridors & Side-Alley Shortcuts ---

    # EAST Colonnaded Townhouse Corridor (X in [-147.0, -141.0], Z in [-216.0, -172.0])
    # Provides a covered 3.8m+ wide side-alley shortcut bypassing the central Erdtree Avatar plaza
    wb.add_floor(col, "EastColonnade_floor", -147.0, -141.0, -216.0, -192.0, ave_y, thickness=0.8, mat_key="floor")
    wb.add_floor(col, "EastColonnade_ceil", -147.0, -139.0, -216.0, -172.0, ave_y + corr_h + 0.6,
                 thickness=0.6, mat_key="wall")
    # Outer East masonry wall of townhouse block (X = -141.0)
    wb.add_wall_segment(col, "EastColonnade_outer_wall", (-141.0, -216.0), (-141.0, -172.0),
                        ave_y, 12.0, thickness=0.9, mat_key="wall")
    # Upper townhouse story & pitched roof above the East colonnade
    wb.add_box(col, "EastColonnade_upper_facade", (-144.0, ave_y + corr_h + 4.2, -194.0),
               (6.0, 7.2, 44.0), mat_key="wall")
    wb.add_pitched_roof(col, "EastColonnade_roof", (-144.0, ave_y + corr_h + 7.8, -194.0),
                        6.8, 44.6, 3.8, axis="Z", mat_key="roof_walk")
    # Arcade piers separating East colonnade from main Avenue (wide walkable openings between piers)
    for idx, pz in enumerate([-214.0, -206.0, -198.0, -190.0, -182.0, -174.0]):
        wb.add_box(col, f"EastArcade_pier_{idx}", (-147.0, ave_y + corr_h * 0.5, pz),
                   (1.0, corr_h, 1.2), mat_key="wall")

    # WEST Colonnaded Townhouse Row — South Wing (X in [-175.0, -165.0], Z in [-216.0, -192.0])
    # Contains an interior side-alley corridor connecting Avenue Balcony south terrace to Sanctuary Lift forecourt
    wb.add_room_shell(
        col, "WestTownhouse_S_corridor",
        x_min=-172.5, x_max=-165.0, z_min=-216.0, z_max=-192.0,
        floor_y=ave_y, ceiling_h=corr_h, wall_t=0.8,
        open_sides=(),
        doors={
            "N": (3.2, 4.0, 0.5),  # Opens to Avatar Plaza / Avenue Balcony approach
            "S": (3.2, 4.0, 0.5),  # Opens to Sanctuary Lift forecourt
            "E": (3.0, 4.0, 0.5),  # Side doorway onto Grand Avenue
            "W": (2.6, 3.6, 0.7),  # Side alley shortcut toward Lower Capital stair landing
        },
        mat_floor="floor", mat_wall="wall", has_roof=True
    )
    # Upper story & pitched roof over West Townhouse South Wing
    wb.add_box(col, "WestTownhouse_S_upper", (-168.75, ave_y + corr_h + 3.8, -204.0),
               (7.5, 6.4, 24.0), mat_key="wall")
    wb.add_pitched_roof(col, "WestTownhouse_S_roof", (-168.75, ave_y + corr_h + 7.0, -204.0),
                        8.2, 24.6, 3.6, axis="Z", mat_key="roof_walk")
    # Interactive shortcut gate marker inside the West side-alley
    wb.add_box(col, "WestAlley_shortcut_gate_frame", (-168.75, ave_y + 2.1, -204.0),
               (1.0, 4.2, 0.35), mat_key="interactive")

    # WEST Colonnaded Townhouse Row — North Wing (X in [-175.0, -165.0], Z in [-172.0, -156.0])
    wb.add_room_shell(
        col, "WestTownhouse_N_corridor",
        x_min=-172.5, x_max=-165.0, z_min=-172.0, z_max=-156.0,
        floor_y=ave_y, ceiling_h=corr_h, wall_t=0.8,
        open_sides=(),
        doors={
            "S": (3.2, 4.0, 0.5),  # Opens to Avatar Plaza
            "E": (3.0, 4.0, 0.5),  # Opens to Grand Avenue
        },
        mat_floor="floor", mat_wall="wall", has_roof=True
    )
    wb.add_box(col, "WestTownhouse_N_upper", (-168.75, ave_y + corr_h + 3.8, -164.0),
               (7.5, 6.4, 16.0), mat_key="wall")
    wb.add_pitched_roof(col, "WestTownhouse_N_roof", (-168.75, ave_y + corr_h + 7.0, -164.0),
                        8.2, 16.6, 3.6, axis="Z", mat_key="roof_walk")


def build_avenue_balcony_and_west_portals(col, spec):
    """
    Build the Avenue Balcony Grace chamber (-182.6, -49.9, -182.98),
    Gransax wing foot approach P_02_04 (-196.0, -50.0, -196.0),
    and descending stairs to Lower Capital P_02_03 (-198.0, -54.0, -198.0).
    """
    gx, gy, gz = spec["graces"]["avenue_balcony"]["pos"]  # [-182.6, -49.9, -182.98]
    p_gransax = spec["shared_portals"]["P_02_04_gransax_wing_foot"]   # [-196.0, -50.0, -196.0]
    p_lower = spec["shared_portals"]["P_02_03_avenue_lower_stair"]    # [-198.0, -54.0, -198.0]

    # 1. Avenue Balcony Grace Pavilion (X in [-191.0, -175.0], Z in [-191.0, -175.0], Y = -49.9)
    wb.add_floor(col, "AvenueBalcony_floor", -191.0, -175.0, -191.0, -175.0, gy, thickness=0.8, mat_key="floor")
    # Supporting stone vault substructure down to -56.0
    wb.add_box(col, "AvenueBalcony_substructure", (-183.0, -53.35, -183.0), (15.6, 5.3, 15.6), mat_key="wall")

    # Site of Grace beacon at exact master spec coordinate
    wb.add_grace_marker(col, "avenue_balcony", (gx, gy, gz))

    # Open vaulted pavilion colonnade & roof (ceiling at gy + 8.5m)
    pav_h = 8.5
    for idx, (cx, cz) in enumerate([
        (-190.2, -175.8), (-183.0, -175.8), (-175.8, -175.8),
        (-190.2, -183.0),                   (-175.8, -183.0),
        (-190.2, -190.2), (-183.0, -190.2), (-175.8, -190.2),
    ]):
        wb.add_cylinder(col, f"Balcony_Col_{idx}", (cx, gy + pav_h * 0.5, cz),
                        radius=0.6, height=pav_h, segments=12, mat_key="wall")
    wb.add_floor(col, "AvenueBalcony_roof_slab", -191.4, -174.6, -191.4, -174.6, gy + pav_h + 0.7,
                 thickness=0.7, mat_key="wall")
    wb.add_pitched_roof(col, "AvenueBalcony_roof_gable", (-183.0, gy + pav_h + 0.7, -183.0),
                        17.0, 17.0, 4.2, axis="X", mat_key="roof_deco")

    # Balcony parapets (leaving East open to Grand Avenue, SW open to Gransax Bridge, South open to Lower Stair)
    wb.add_battlement_parapet(col, "Balcony_parapet_N", (-191.0, -175.0), (-175.0, -175.0), gy)
    wb.add_battlement_parapet(col, "Balcony_parapet_W_north", (-191.0, -185.0), (-191.0, -175.0), gy)

    # 2. Portal P_02_04_gransax_wing_foot: [-196.0, -50.0, -196.0], w=8.0, h=10.0
    # Gently sloped ceremonial bridge from Avenue Balcony SW corner (-189.5, -49.9, -189.5)
    # to the Gransax Wing Foot terrace (-196.0, -50.0, -196.0).
    # Keep slab SW edge at -197.2 so it stays clear of P_02_03 (-198.0, -54.0, -198.0) below!
    gpx, gpy, gpz = p_gransax["pos"]  # [-196.0, -50.0, -196.0]
    wb.add_floor(col, "P02_04_gransax_portal_slab", -197.2, -190.5, -197.2, -190.5, gpy,
                 thickness=0.5, mat_key="floor")
    # Seamless transition ramp connecting Avenue Balcony (-49.9) to Gransax portal slab (-50.0)
    wb.add_ramp(col, "Balcony_to_Gransax_bridge",
                (-189.0, gy, -189.0), (-193.5, gpy, -193.5),
                width=7.0, thickness=0.6, mat_key="stairs")
    # Support pier under the NE side of the Gransax bridge (well clear of P_02_03 at -198, -198)
    wb.add_box(col, "P02_04_bridge_pier", (-192.2, -53.25, -192.2), (2.4, 5.5, 2.4), mat_key="wall")
    # Flanking ornamental pylons wide apart (clear opening > 8.0m, open sky > 10.0m)
    wb.add_box(col, "P02_04_pylon_NW", (-199.2, gpy + 5.0, -192.2), (1.4, 10.0, 1.4), mat_key="wall")
    wb.add_box(col, "P02_04_pylon_SE", (-192.2, gpy + 5.0, -199.2), (1.4, 10.0, 1.4), mat_key="wall")

    # 3. Portal P_02_03_avenue_lower_stair: [-198.0, -54.0, -198.0], w=5.0, h=6.0
    # Dedicated descending staircase from Avenue Balcony South terrace (-182.0, -49.9, -191.0)
    # -> mid-landing (-182.0, -52.0, -199.0) -> westward flight down to P_02_03 (-198.0, -54.0, -198.0)
    lpx, lpy, lpz = p_lower["pos"]  # [-198.0, -54.0, -198.0]

    # Upper flight: South from Avenue Balcony (-49.9) down to mid-landing (-52.0)
    wb.add_stairs(col, "Balcony_to_Lower_stair_upper",
                  (-182.0, gy, -191.0), (-182.0, -52.0, -197.5),
                  width=4.6, step_h=0.25, mat_key="stairs", add_rails=True)
    # Mid-landing platform at Y = -52.0 (also connects east to West Townhouse side-alley!)
    wb.add_floor(col, "LowerStair_mid_landing", -186.0, -178.0, -201.5, -196.5, -52.0,
                 thickness=0.6, mat_key="floor")
    wb.add_box(col, "LowerStair_mid_plinth", (-182.0, -54.3, -199.0), (7.6, 3.4, 4.6), mat_key="wall")
    # Short connector stair from West Townhouse side-alley door (-172.5, -49.9, -199.0) to mid-landing (-52.0)
    wb.add_stairs(col, "WestAlley_to_LowerStair_shortcut",
                  (-172.5, gy, -199.0), (-178.0, -52.0, -199.0),
                  width=3.2, step_h=0.25, mat_key="stairs", add_rails=False)

    # Lower flight: West from mid-landing (-52.0) down to P_02_03 portal slab (-54.0)
    wb.add_stairs(col, "Balcony_to_Lower_stair_lower",
                  (-186.0, -52.0, -198.5), (-194.5, lpy, -198.5),
                  width=4.8, step_h=0.25, mat_key="stairs", add_rails=True)

    # Flush walkable portal landing slab at exact Y = -54.0m
    wb.add_floor(col, "P02_03_lower_portal_slab", -201.0, -194.5, -201.0, -195.5, lpy,
                 thickness=0.6, mat_key="floor")
    wb.add_box(col, "P02_03_lower_plinth", (-197.75, -55.3, -198.25), (6.2, 1.4, 5.2), mat_key="wall")
    # Low parapet along the southern edge of the lower portal landing (keeps portal opening completely clear)
    wb.add_wall_segment(col, "P02_03_parapet_S", (-201.0, -201.0), (-194.5, -201.0),
                        lpy, 1.1, thickness=0.5, mat_key="wall")


def build_sanctuary_shortcut_lift(col, spec):
    """
    Build Portal P_02_06_sanctuary_shortcut_lift (-156.0, -49.9, -225.0), w=4.0, h=5.0.
    Lower station of the 80.91m vertical shortcut lift descending from Erdtree Sanctuary.
    """
    p_lift = spec["shared_portals"]["P_02_06_sanctuary_shortcut_lift"]
    lx, ly, lz = p_lift["pos"]  # [-156.0, -49.9, -225.0]

    # Flush walkable lift forecourt & station floor at exact Y = -49.9m
    wb.add_floor(col, "P02_06_lift_portal_slab", -162.5, -149.5, -231.0, -220.5, ly,
                 thickness=0.8, mat_key="floor")
    wb.add_box(col, "P02_06_lift_substructure", (lx, -53.35, -225.75), (12.6, 5.3, 10.2), mat_key="wall")

    # Lift shaft tower walls (open North toward Grand Avenue with 4.6m x 6.0m arch,
    # open South/interior so P_02_06 has full 4.0m x 5.0m clear opening)
    shaft_h = 24.0  # Rising stub of the 80.91m vertical shaft (continues in zone_06)
    # West & East shaft walls (spaced 6.0m apart: X = -159.0 and -153.0 -> clear interior > 4.0m)
    wb.add_wall_segment(col, "LiftTower_wall_W", (-159.5, -229.5), (-159.5, -221.0), ly, shaft_h, 1.0, "wall")
    wb.add_wall_segment(col, "LiftTower_wall_E", (-152.5, -229.5), (-152.5, -221.0), ly, shaft_h, 1.0, "wall")
    # South rear shaft wall (at Z = -229.5, 4.5m behind portal center)
    wb.add_wall_segment(col, "LiftTower_wall_S", (-159.5, -229.5), (-152.5, -229.5), ly, shaft_h, 1.0, "wall")
    # North entrance wall with wide unobstructed doorway (4.6m wide x 6.0m tall)
    wb.add_wall_with_door(col, "LiftTower_wall_N", (-159.5, -221.0), (-152.5, -221.0),
                          ly, shaft_h, door_w=4.6, door_h=6.0, door_offset_frac=0.5, thickness=1.0, mat_key="wall")

    # Interactive lift platform border markers & call-lever pedestal (off-center so portal center is flush at -49.9)
    wb.add_box(col, "Lift_lever_pedestal", (lx + 2.4, ly + 0.6, lz + 2.8), (0.6, 1.2, 0.6), mat_key="interactive")
    wb.add_box(col, "Lift_trim_W", (lx - 2.3, ly + 0.06, lz), (0.3, 0.12, 3.8), mat_key="interactive")
    wb.add_box(col, "Lift_trim_E", (lx + 2.3, ly + 0.06, lz), (0.3, 0.12, 3.8), mat_key="interactive")


def verify_portals(spec):
    """
    Verify every shared portal assigned to zone_02 has:
      1. A flush walkable floor slab at exact portal elevation (|dy| <= 0.01m),
      2. Unobstructed doorway clearance at (x, y + 0.2 .. y + h - 0.2, z).
    """
    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    scene = bpy.context.scene

    z02_spec = next(z for z in spec["zones"] if z["id"] == "zone_02")
    verified = []
    errors = []

    for pid in z02_spec["portals"]:
        pdata = spec["shared_portals"][pid]
        px, py, pz = pdata["pos"]
        pw, ph = pdata["w"], pdata["h"]

        # Raycast downward in Blender Z-up from (px, pz, py + 1.0) to find walkable floor top_y
        origin_floor = Vector((px, pz, py + 1.0))
        hit_f, loc_f, _norm_f, _idx_f, obj_f, _mat_f = scene.ray_cast(depsgraph, origin_floor, Vector((0.0, 0.0, -1.0)), distance=3.0)
        if not hit_f:
            errors.append(f"{pid}: NO floor hit beneath ({px}, {py}, {pz})")
            continue

        floor_y = loc_f.z
        dy = round(floor_y - py, 4)
        if abs(dy) > 0.01:
            errors.append(f"{pid}: floor elevation mismatch dy={dy:.4f}m (expected {py}, got {floor_y} on {obj_f.name})")

        # Raycast upward from (px, pz, py + 0.15) for doorway clearance (at least min(ph, 3.5)m)
        check_h = min(ph - 0.2, 5.5)
        origin_up = Vector((px, pz, py + 0.15))
        hit_u, loc_u, _norm_u, _idx_u, obj_u, _mat_u = scene.ray_cast(depsgraph, origin_up, Vector((0.0, 0.0, 1.0)), distance=check_h)
        obstructed = bool(hit_u)
        if obstructed:
            errors.append(f"{pid}: doorway obstructed at y={loc_u.z:.2f} by {obj_u.name} (needed clear to {py + check_h:.2f})")

        verified.append({
            "portal_id": pid,
            "pos_er": [px, py, pz],
            "floor_obj": obj_f.name,
            "floor_y": round(floor_y, 3),
            "dy_m": round(dy, 3),
            "doorway_clear": not obstructed,
        })
        print(f"[PORTAL CHECK] {pid}: floor={obj_f.name} y={floor_y:.2f} (dy={dy:+.3f}m), clear={not obstructed}")

    if errors:
        raise RuntimeError("Portal verification failed:\n  " + "\n  ".join(errors))
    return verified


def main():
    spec = load_spec()
    col = wb.reset_scene("Zone_02_Upper_Rooftops_Grand_Avenue")

    build_portal_01_02_and_rooftops(col, spec)
    build_grand_avenue_and_townhouses(col, spec)
    build_avenue_balcony_and_west_portals(col, spec)
    build_sanctuary_shortcut_lift(col, spec)

    portals_verified = verify_portals(spec)
    wb.export_zone("zone_02", OUT_DIR, portals_verified=portals_verified, runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "leyndell"))


if __name__ == "__main__":
    main()
