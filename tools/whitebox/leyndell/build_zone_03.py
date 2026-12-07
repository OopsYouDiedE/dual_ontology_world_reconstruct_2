"""
Build Leyndell Zone 03: Lower Capital Slums, Church & Royal Wellhead
Reads leyndell_master_spec.json and uses whitebox_kit.py to construct 1:1 whitebox
geometry in Elden Ring world meters (X=East, Y=Up, Z=North), then exports to:
  - zones/zone_03.glb
  - zones/zone_03.blend
  - zones/zone_03_manifest.json
"""
import os
import sys
import json
import math
import bpy
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.dirname(SCRIPT_DIR)
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def load_spec():
    spec_path = os.path.join(wb_repo_root(), "levels", "leyndell", "leyndell_master_spec.json")
    with open(spec_path, "r", encoding="utf-8") as f:
        return json.load(f)


def build_portal_arch_frame(col, name, center_er, w, h, axis="Z", pier_w=0.9, depth=1.0, lintel_h=0.8):
    """
    Build flanking stone piers + top lintel framing a completely unobstructed (w x h) portal opening.
    axis='Z': passage runs North-South (piers flank along X).
    axis='X': passage runs East-West (piers flank along Z).
    """
    cx, cy, cz = map(float, center_er)
    half_clear = 0.5 * w
    pier_offset = half_clear + 0.5 * pier_w
    if axis.upper() == "Z":
        wb.add_box(col, f"{name}_pier_W", (cx - pier_offset, cy + 0.5 * h, cz), (pier_w, h, depth), mat_key="wall")
        wb.add_box(col, f"{name}_pier_E", (cx + pier_offset, cy + 0.5 * h, cz), (pier_w, h, depth), mat_key="wall")
        wb.add_box(col, f"{name}_lintel", (cx, cy + h + 0.5 * lintel_h, cz), (w + 2.0 * pier_w, lintel_h, depth + 0.2), mat_key="wall")
    else:
        wb.add_box(col, f"{name}_pier_S", (cx, cy + 0.5 * h, cz - pier_offset), (depth, h, pier_w), mat_key="wall")
        wb.add_box(col, f"{name}_pier_N", (cx, cy + 0.5 * h, cz + pier_offset), (depth, h, pier_w), mat_key="wall")
        wb.add_box(col, f"{name}_lintel", (cx, cy + h + 0.5 * lintel_h, cz), (depth + 0.2, lintel_h, w + 2.0 * pier_w), mat_key="wall")


def build_lower_capital_church(col, grace_pos):
    """
    Build Lower Capital Church nave, altar apse, interior gothic colonnade,
    twin shortcut doors (East -> Avenue Balcony loop, South -> Rear Courtyard -> P_03_04),
    pitched roof, buttresses, and Site of Grace beacon at exact grace_pos.
    """
    gx, gy, gz = map(float, grace_pos)  # (-217.94, -64.99, -220.44)
    x_min, x_max = -227.0, -209.0
    z_min, z_max = -229.0, -212.0
    nave_h = 10.5
    wall_t = 0.9

    # Main church floor slab flush at exact Grace elevation (-64.99)
    wb.add_floor(col, "Z03_Church_NaveFloor", x_min, x_max, z_min, z_max, gy, thickness=0.8, mat_key="floor")

    # Walls with 3 doorways:
    # North main entrance (from lower slums courtyard)
    wb.add_wall_with_door(col, "Z03_Church_Wall_N", (x_min, z_max), (x_max, z_max),
                          gy, nave_h, door_w=3.8, door_h=4.8, door_offset_frac=0.5, thickness=wall_t, mat_key="wall")
    # South rear courtyard door (toward P_03_04)
    wb.add_wall_with_door(col, "Z03_Church_Wall_S", (x_min, z_min), (x_max, z_min),
                          gy, nave_h, door_w=3.4, door_h=4.4, door_offset_frac=0.5, thickness=wall_t, mat_key="wall")
    # East twin shortcut door (toward townhouse shortcut loop back up to Avenue Balcony)
    east_frac = (gz - z_min) / (z_max - z_min)
    wb.add_wall_with_door(col, "Z03_Church_Wall_E", (x_max, z_min), (x_max, z_max),
                          gy, nave_h, door_w=2.8, door_h=4.0, door_offset_frac=east_frac, thickness=wall_t, mat_key="wall")
    # West wall opening into the sanctuary apse
    wb.add_wall_with_door(col, "Z03_Church_Wall_W", (x_min, z_min), (x_min, z_max),
                          gy, nave_h, door_w=7.6, door_h=7.2, door_offset_frac=0.5, thickness=wall_t, mat_key="wall")

    # Interactive twin shortcut door frames (visual whitebox markers at East threshold)
    wb.add_box(col, "Z03_Church_ShortcutDoor_E_frameL", (x_max + 0.55, gy + 2.0, gz - 1.55), (0.3, 4.0, 0.3), mat_key="interactive")
    wb.add_box(col, "Z03_Church_ShortcutDoor_E_frameR", (x_max + 0.55, gy + 2.0, gz + 1.55), (0.3, 4.0, 0.3), mat_key="interactive")
    wb.add_box(col, "Z03_Church_ShortcutDoor_E_lintel", (x_max + 0.55, gy + 4.15, gz), (0.35, 0.3, 3.4), mat_key="interactive")

    # West Sanctuary Apse & Altar Dais
    apse_x_min, apse_x_max = -233.0, x_min
    apse_z_min, apse_z_max = -225.0, -216.0
    wb.add_room_shell(col, "Z03_Church_Apse", apse_x_min, apse_x_max, apse_z_min, apse_z_max,
                      gy, 8.2, wall_t=0.8, open_sides=("E",), mat_floor="floor", mat_wall="wall", has_roof=True)
    wb.add_floor(col, "Z03_Church_AltarDais", -232.2, -228.5, -223.0, -218.0, gy + 0.45, thickness=0.45, mat_key="boss")
    wb.add_box(col, "Z03_Church_AltarTable", (-230.8, gy + 1.05, -220.5), (1.4, 1.2, 3.2), mat_key="boss")
    wb.add_stairs(col, "Z03_Church_AltarSteps", (-227.6, gy, -220.5), (-228.5, gy + 0.45, -220.5), width=3.4, step_h=0.225, mat_key="stairs")

    # Interior Nave Gothic Columns (2 rows of 3 piers flanking central Grace aisle)
    for i, cz in enumerate((-225.5, -220.5, -215.5)):
        for side, cx in (("W", -223.2), ("E", -212.8)):
            wb.add_cylinder(col, f"Z03_Church_Col_{side}_{i}", (cx, gy + 0.5 * nave_h, cz), 0.55, nave_h, segments=10, mat_key="wall")
        wb.add_box(col, f"Z03_Church_RoofBeam_{i}", (-218.0, gy + nave_h - 0.3, cz), (17.2, 0.6, 0.5), mat_key="wood")

    # Exterior Masonry Buttresses along North & South walls
    for i, bx in enumerate((-225.5, -221.5, -214.5, -210.5)):
        wb.add_box(col, f"Z03_Church_Buttress_N_{i}", (bx, gy + 4.2, z_max + 0.7), (0.8, 8.4, 1.1), mat_key="wall")
        wb.add_box(col, f"Z03_Church_Buttress_S_{i}", (bx, gy + 4.2, z_min - 0.7), (0.8, 8.4, 1.1), mat_key="wall")

    # Pitched Gothic Nave Roof + Bell-Cote Spire
    wb.add_pitched_roof(col, "Z03_Church_Roof", (-218.0, gy + nave_h, -220.5),
                        size_x=19.2, size_z=18.2, ridge_h=4.6, axis="Z", mat_key="roof_walk")
    wb.add_box(col, "Z03_Church_BellCote", (-218.0, gy + nave_h + 4.6 + 1.1, -214.5), (2.2, 2.2, 1.6), mat_key="roof_deco")

    # Site of Grace Beacon
    wb.add_grace_marker(col, "lower_capital_church", (gx, gy, gz))


def build_p02_03_and_avenue_shortcut(col, portal_p02_03, church_y):
    """
    Build P_02_03_avenue_lower_stair landing (Y=-54.0), main descent stairs into the slums,
    and the multi-story Townhouse Shortcut Loop climbing from Church East Door (Y=-64.99)
    back up to the Avenue Balcony portal landing (Y=-54.0).
    """
    px, py, pz = map(float, portal_p02_03["pos"])  # (-198.0, -54.0, -198.0)
    pw, ph = float(portal_p02_03["w"]), float(portal_p02_03["h"])  # 5.0, 6.0

    # Flush portal landing slab (exact top_y = -54.0)
    wb.add_floor(col, "Z03_Portal_P02_03_Slab", -202.0, -193.0, -202.0, -193.0, py, thickness=0.8, mat_key="floor")
    # Portal framing piers on North edge of landing (clear 5.0m x 6.0m opening centered at X=-198.0)
    build_portal_arch_frame(col, "Z03_Portal_P02_03_Arch", (px, py, -193.5), pw, ph, axis="Z", pier_w=0.9, depth=0.9, lintel_h=0.6)
    wb.add_battlement_parapet(col, "Z03_P02_03_Parapet_E", (-193.2, -202.0), (-193.2, -193.0), py, wall_h=1.1, merlon_h=0.6)

    # --- Main Descent Route: P_02_03 (Y=-54.0) -> Mid Terrace (Y=-60.0) -> Church Courtyard (Y=-64.99) ---
    wb.add_stairs(col, "Z03_Stair_AvenueToMidTerrace", (-202.0, py, -198.0), (-214.0, -60.0, -198.0),
                  width=4.6, step_h=0.25, mat_key="stairs", add_rails=True)
    wb.add_floor(col, "Z03_Slums_MidTerrace", -222.0, -214.0, -204.0, -192.0, -60.0, thickness=0.8, mat_key="floor")
    wb.add_wall_segment(col, "Z03_Slums_MidTerrace_RailW", (-221.8, -204.0), (-221.8, -192.0), -60.0, 1.2, 0.5, mat_key="wall")
    wb.add_stairs(col, "Z03_Stair_MidTerraceToChurch", (-218.0, -60.0, -204.0), (-218.0, church_y, -212.0),
                  width=4.6, step_h=0.25, mat_key="stairs", add_rails=True)

    # --- Shortcut Gate Loop: Church East Door (Y=-64.99) -> Townhouse Switchback -> P_02_03 (Y=-54.0) ---
    wb.add_floor(col, "Z03_Shortcut_AlleyFloor", -209.0, -191.0, -224.0, -216.0, church_y, thickness=0.8, mat_key="floor")
    wb.add_wall_segment(col, "Z03_Shortcut_AlleyWall_S", (-209.0, -224.0), (-191.0, -224.0), church_y, 5.5, 0.8, mat_key="wall")
    wb.add_wall_with_door(col, "Z03_Shortcut_AlleyWall_N", (-209.0, -216.0), (-191.0, -216.0),
                          church_y, 5.5, door_w=3.2, door_h=4.0, door_offset_frac=0.75, thickness=0.8, mat_key="wall")
    # Unlockable iron shortcut gate marker (interactive)
    wb.add_box(col, "Z03_Shortcut_GateMarker_L", (-204.0, church_y + 2.0, -222.2), (0.35, 4.0, 2.8), mat_key="interactive")
    wb.add_box(col, "Z03_Shortcut_GateMarker_R", (-204.0, church_y + 2.0, -218.2), (0.35, 4.0, 2.0), mat_key="interactive")

    # Multi-story Shortcut Townhouse (X: [-202.0, -191.0], Z: [-216.0, -202.0])
    wb.add_floor(col, "Z03_ShortcutHouse_Ground", -202.0, -191.0, -216.0, -202.0, church_y, thickness=0.8, mat_key="floor")
    house_h = (py + 5.0) - church_y
    wb.add_wall_segment(col, "Z03_ShortcutHouse_Wall_E", (-191.0, -216.0), (-191.0, -202.0), church_y, house_h, 0.8, mat_key="wall")
    wb.add_wall_segment(col, "Z03_ShortcutHouse_Wall_W", (-202.0, -216.0), (-202.0, -202.0), church_y, house_h, 0.8, mat_key="wall")
    wb.add_wall_segment(col, "Z03_ShortcutHouse_Wall_N_low", (-202.0, -202.0), (-191.0, -202.0), church_y, py - church_y, 0.8, mat_key="wall")
    wb.add_wall_with_door(col, "Z03_ShortcutHouse_Wall_N_up", (-202.0, -202.0), (-191.0, -202.0),
                          py, 5.0, door_w=3.2, door_h=3.8, door_offset_frac=0.65, thickness=0.8, mat_key="wall")

    # Switchback interior stairs inside Shortcut Townhouse:
    mid_y = -59.5
    wb.add_stairs(col, "Z03_ShortcutHouse_Stair1", (-194.5, church_y, -215.0), (-194.5, mid_y, -206.0),
                  width=3.2, step_h=0.25, mat_key="wood")
    wb.add_floor(col, "Z03_ShortcutHouse_MidLanding", -201.2, -191.8, -206.0, -202.4, mid_y, thickness=0.5, mat_key="wood")
    wb.add_stairs(col, "Z03_ShortcutHouse_Stair2", (-199.2, mid_y, -206.0), (-199.2, py, -214.5),
                  width=3.0, step_h=0.25, mat_key="wood")
    wb.add_floor(col, "Z03_ShortcutHouse_UpperSouth", -201.2, -191.8, -215.6, -214.0, py, thickness=0.45, mat_key="wood")
    wb.add_floor(col, "Z03_ShortcutHouse_UpperGalleryE", -196.6, -191.8, -214.0, -202.0, py, thickness=0.45, mat_key="wood")
    wb.add_pitched_roof(col, "Z03_ShortcutHouse_Roof", (-196.5, py + 5.0, -209.0),
                        size_x=11.8, size_z=14.8, ridge_h=1.0, axis="Z", mat_key="roof_walk")


def build_p03_04_rear_courtyard(col, portal_p03_04, church_y):
    """
    Build Lower Capital Church rear cloister courtyard (Y=-64.99) and stone stair climbing
    to P_03_04_lower_church_alley ([-220.0, -58.0, -238.0], w=4.5, h=5.5).
    """
    px, py, pz = map(float, portal_p03_04["pos"])  # (-220.0, -58.0, -238.0)
    pw, ph = float(portal_p03_04["w"]), float(portal_p03_04["h"])  # 4.5, 5.5

    wb.add_floor(col, "Z03_RearCourtyard_Floor", -228.0, -209.0, -235.0, -229.0, church_y, thickness=0.8, mat_key="floor")
    wb.add_wall_segment(col, "Z03_RearCourtyard_Wall_E", (-209.0, -235.0), (-209.0, -229.0), church_y, 7.5, 0.8, mat_key="wall")

    # Broad stone stair climbing Westward along Z=-233.0 from (-210.5, -64.99) to (-225.0, -58.0)
    wb.add_stairs(col, "Z03_Stair_ChurchToP03_04", (-210.5, church_y, -233.0), (-225.0, py, -233.0),
                  width=3.2, step_h=0.25, mat_key="stairs", add_rails=True)

    # Upper corner terrace at exact portal elevation Y=-58.0
    wb.add_floor(col, "Z03_Portal_P03_04_CornerLanding", -228.5, -224.5, -242.0, -231.0, py, thickness=0.8, mat_key="floor")
    # Flush portal landing slab at exact Y=-58.0 covering P_03_04 (-220.0, -58.0, -238.0)
    wb.add_floor(col, "Z03_Portal_P03_04_Slab", -224.5, -215.5, -242.0, -234.6, py, thickness=0.8, mat_key="floor")

    # Unobstructed portal arch frame at south edge (Z=-241.0, clear 4.5m x 5.5m centered at X=-220.0)
    build_portal_arch_frame(col, "Z03_Portal_P03_04_Arch", (px, py, -241.0), pw, ph, axis="Z", pier_w=0.9, depth=0.9, lintel_h=0.7)
    wb.add_battlement_parapet(col, "Z03_P03_04_Parapet_W", (-228.2, -242.0), (-228.2, -231.0), py, wall_h=1.2, merlon_h=0.6)
    wb.add_battlement_parapet(col, "Z03_P03_04_Parapet_E", (-215.8, -242.0), (-215.8, -234.6), py, wall_h=1.2, merlon_h=0.6)


def build_lower_slums_and_townhouses(col, church_y, well_top_y):
    """
    Build the sunken Lower Capital slum alleys, drainage canal with arch footbridges,
    stepped multi-story townhouse blocks with walkable interior arcades and balconies,
    and two routes up to the Royal Wellhead Courtyard (north stair + east canal ladder).
    """
    # --- Main Lower Slum Street & West Quay (Y=-64.99) ---
    wb.add_floor(col, "Z03_Slums_ChurchNorthPlaza", -227.0, -208.0, -212.0, -204.0, church_y, thickness=0.8, mat_key="floor")
    wb.add_floor(col, "Z03_Slums_WestQuay", -226.0, -208.0, -204.0, -166.0, church_y, thickness=0.8, mat_key="floor")

    # --- Sunken Drainage Canal (Y=-67.5) & East Quay (Y=-64.99) ---
    canal_y = -67.5
    wb.add_floor(col, "Z03_Slums_CanalBed", -208.0, -201.0, -194.0, -166.0, canal_y, thickness=0.8, mat_key="crypt")
    wb.add_wall_segment(col, "Z03_Slums_CanalWall_W", (-208.0, -194.0), (-208.0, -166.0), canal_y, church_y - canal_y, 0.5, mat_key="wall")
    wb.add_wall_segment(col, "Z03_Slums_CanalWall_E", (-201.0, -194.0), (-201.0, -166.0), canal_y, church_y - canal_y, 0.5, mat_key="wall")

    # East Quay Alley (Y=-64.99)
    wb.add_floor(col, "Z03_Slums_EastQuay", -201.0, -193.5, -194.0, -166.0, church_y, thickness=0.8, mat_key="floor")
    wb.add_wall_segment(col, "Z03_Slums_EastRetainingWall", (-193.5, -194.0), (-193.5, -166.0), church_y, well_top_y - church_y, 0.8, mat_key="wall")

    # Two Stone Footbridges across the Canal (at Z=-186.0 and Z=-172.0, flush at Y=-64.99)
    for idx, bz in enumerate((-186.0, -172.0)):
        wb.add_floor(col, f"Z03_Slums_CanalBridge_{idx}", -208.5, -200.5, bz - 2.0, bz + 2.0, church_y, thickness=0.5, mat_key="stairs")
        wb.add_wall_segment(col, f"Z03_Slums_BridgeRail_S_{idx}", (-208.2, bz - 1.9), (-200.8, bz - 1.9), church_y, 0.9, 0.35, mat_key="wall")
        wb.add_wall_segment(col, f"Z03_Slums_BridgeRail_N_{idx}", (-208.2, bz + 1.9), (-200.8, bz + 1.9), church_y, 0.9, 0.35, mat_key="wall")

    # Shortcut Ladder on East Quay climbing up to Wellhead Approach Alley (Y=-64.99 -> Y=-56.0)
    wb.add_ladder(col, "Z03_Slums_WellShortcut", (-194.0, church_y, -176.0), (well_top_y - church_y) + 0.5, width=1.0, facing_deg=90.0)

    # --- Multi-Story West Tenement Row (X: [-242.0, -226.0], Z: [-214.0, -170.0]) ---
    wb.add_floor(col, "Z03_WestTenement_ArcadeFloor", -234.0, -226.0, -214.0, -170.0, church_y, thickness=0.8, mat_key="floor")
    wb.add_wall_segment(col, "Z03_WestTenement_BackWall", (-234.0, -214.0), (-234.0, -170.0), church_y, 12.0, 0.9, mat_key="wall")

    townhouses = [
        ("TH_South", -212.0, -199.0, 10.2, 2.8),
        ("TH_Mid",   -198.0, -185.0, 11.4, 3.0),
        ("TH_North", -184.0, -171.0, 9.8,  2.6),
    ]
    for tag, z0, z1, h, ridge in townhouses:
        wb.add_wall_with_door(col, f"Z03_{tag}_FrontWall", (-226.0, z0), (-226.0, z1),
                              church_y, h, door_w=3.2, door_h=3.8, door_offset_frac=0.5, thickness=0.7, mat_key="wall")
        wb.add_wall_with_door(col, f"Z03_{tag}_PartyS", (-234.0, z0), (-226.0, z0),
                              church_y, h, door_w=2.4, door_h=3.4, door_offset_frac=0.5, thickness=0.6, mat_key="wall")
        wb.add_floor(col, f"Z03_{tag}_SecondFloor", -233.5, -226.5, z0 + 0.4, z1 - 0.4, church_y + 5.0, thickness=0.4, mat_key="wood")
        wb.add_floor(col, f"Z03_{tag}_Balcony", -226.0, -223.8, z0 + 1.5, z1 - 1.5, church_y + 5.0, thickness=0.35, mat_key="wood")
        wb.add_wall_segment(col, f"Z03_{tag}_BalconyRail", (-223.9, z0 + 1.5), (-223.9, z1 - 1.5), church_y + 5.0, 1.0, 0.25, mat_key="wood")
        wb.add_box(col, f"Z03_{tag}_RearMass", (-238.0, church_y + 0.5 * (h + 1.5), 0.5 * (z0 + z1)),
                   (8.0, h + 1.5, (z1 - z0) - 0.6), mat_key="wall")
        wb.add_pitched_roof(col, f"Z03_{tag}_Roof", (-234.0, church_y + h, 0.5 * (z0 + z1)),
                            size_x=16.8, size_z=(z1 - z0) + 0.4, ridge_h=ridge, axis="Z", mat_key="roof_walk")

    # Interior wooden stair inside TH_South connecting ground arcade (-64.99) up to 2nd floor (-59.99)
    wb.add_stairs(col, "Z03_WestTenement_StairUp", (-231.5, church_y, -210.5), (-231.5, church_y + 5.0, -201.5),
                  width=2.2, step_h=0.25, mat_key="wood")

    # --- North Slum Block & Stepped Alley Ascent to Royal Wellhead Courtyard (Y=-64.99 -> Y=-56.0) ---
    wb.add_floor(col, "Z03_NorthSlums_Plaza", -226.0, -206.0, -166.0, -156.0, church_y, thickness=0.8, mat_key="floor")
    wb.add_box(col, "Z03_NorthSlums_TenementW", (-234.0, church_y + 6.5, -160.0), (14.0, 13.0, 10.0), mat_key="wall")
    wb.add_pitched_roof(col, "Z03_NorthSlums_RoofW", (-234.0, church_y + 13.0, -160.0), 14.6, 10.6, 2.6, axis="X", mat_key="roof_walk")
    wb.add_wall_segment(col, "Z03_NorthSlums_PerimeterN", (-226.0, -155.5), (-196.0, -155.5), church_y, 12.0, 1.0, mat_key="wall")

    # Two-flight stone alley stair climbing from North Slums Plaza (Y=-64.99) up to Wellhead Courtyard (Y=-56.0)
    well_mid_y = -60.5
    wb.add_stairs(col, "Z03_Stair_SlumsToWell_F1", (-214.0, church_y, -163.5), (-205.0, well_mid_y, -163.5),
                  width=3.2, step_h=0.25, mat_key="stairs", add_rails=True)
    wb.add_floor(col, "Z03_SlumsToWell_MidLanding", -206.0, -200.0, -165.5, -157.5, well_mid_y, thickness=0.8, mat_key="floor")
    wb.add_stairs(col, "Z03_Stair_SlumsToWell_F2", (-201.2, well_mid_y, -159.5), (-195.8, well_top_y, -159.5),
                  width=3.2, step_h=0.25, mat_key="stairs", add_rails=True)


def build_royal_wellhead_and_shaft(col, well_spec, portal_p03_08, p02_03_y):
    """
    Build the Wellhead Approach Alley from P_02_03 (Y=-54.0 -> Y=-56.0),
    the Royal Wellhead Courtyard (Y=-56.0) with open 4.4m x 4.4m shaft cutout,
    masonry well curb & timber canopy, 27.55m deep hollow masonry shaft with
    vertical ladder (interactive), and the bottom cistern landing flush at
    P_03_08_royal_wellhead_shaft ([-187.5, -83.55, -160.0], w=4.0, h=4.0).
    """
    wx, top_y, wz = map(float, well_spec["top"])        # (-187.5, -56.0, -160.0)
    bx, bot_y, bz = map(float, portal_p03_08["pos"])    # (-187.5, -83.55, -160.0)
    pw, ph = float(portal_p03_08["w"]), float(portal_p03_08["h"])  # 4.0, 4.0

    # Approach from P_02_03 landing (Y=-54.0) north down to Wellhead Plaza (Y=-56.0)
    wb.add_stairs(col, "Z03_Stair_P02_03_ToWellAlley", (-195.5, p02_03_y, -193.0), (-195.5, top_y, -187.0),
                  width=4.2, step_h=0.25, mat_key="stairs")
    wb.add_floor(col, "Z03_Well_ApproachAlley", -193.5, -184.0, -187.0, -168.0, top_y, thickness=0.8, mat_key="floor")
    wb.add_floor(col, "Z03_Well_ApproachElbow", -197.6, -193.5, -187.5, -182.0, top_y, thickness=0.8, mat_key="floor")
    wb.add_box(col, "Z03_Well_EastTenementBlock", (-179.0, top_y + 2.4, -171.5), (8.5, 4.8, 6.5), mat_key="wall")
    wb.add_wall_with_door(col, "Z03_Well_ApproachParapetW", (-193.5, -182.0), (-193.5, -168.0),
                          top_y, 1.2, door_w=1.8, door_h=1.2, door_offset_frac=0.43, thickness=0.5, mat_key="wall")

    # Royal Wellhead Courtyard (Y=-56.0) with 4.4m x 4.4m OPEN SHAFT CUTOUT
    hole_half = 2.2
    x0, x1 = -196.0, -178.0
    z0, z1 = -168.0, -152.0
    hx0, hx1 = wx - hole_half, wx + hole_half  # -189.7, -185.3
    hz0, hz1 = wz - hole_half, wz + hole_half  # -162.2, -157.8

    wb.add_floor(col, "Z03_WellPlaza_FloorW", x0, hx0, z0, z1, top_y, thickness=0.8, mat_key="floor")
    wb.add_floor(col, "Z03_WellPlaza_FloorE", hx1, x1, z0, z1, top_y, thickness=0.8, mat_key="floor")
    wb.add_floor(col, "Z03_WellPlaza_FloorS", hx0, hx1, z0, hz0, top_y, thickness=0.8, mat_key="floor")
    wb.add_floor(col, "Z03_WellPlaza_FloorN", hx0, hx1, hz1, z1, top_y, thickness=0.8, mat_key="floor")

    wb.add_wall_segment(col, "Z03_WellPlaza_WallN", (x0, z1), (x1, z1), top_y, 5.5, 0.9, mat_key="wall")
    wb.add_wall_segment(col, "Z03_WellPlaza_WallE", (x1, z0), (x1, z1), top_y, 5.5, 0.9, mat_key="wall")

    # Wellhead Stone Curb (1.0m tall parapet with 1.8m ladder entry gap on West side)
    curb_h = 1.0
    wb.add_wall_segment(col, "Z03_WellCurb_N", (hx0 - 0.4, hz1 + 0.3), (hx1 + 0.4, hz1 + 0.3), top_y, curb_h, 0.6, mat_key="boss")
    wb.add_wall_segment(col, "Z03_WellCurb_S", (hx0 - 0.4, hz0 - 0.3), (hx1 + 0.4, hz0 - 0.3), top_y, curb_h, 0.6, mat_key="boss")
    wb.add_wall_segment(col, "Z03_WellCurb_E", (hx1 + 0.3, hz0 - 0.4), (hx1 + 0.3, hz1 + 0.4), top_y, curb_h, 0.6, mat_key="boss")
    wb.add_wall_with_door(col, "Z03_WellCurb_W", (hx0 - 0.3, hz0 - 0.4), (hx0 - 0.3, hz1 + 0.4),
                          top_y, curb_h, door_w=1.8, door_h=curb_h, door_offset_frac=0.5, thickness=0.6, mat_key="boss")

    # Wellhead Pavilion Pillars & Pitched Canopy
    for tag, px, pz in (("NW", hx0 - 0.4, hz1 + 0.4), ("NE", hx1 + 0.4, hz1 + 0.4),
                        ("SW", hx0 - 0.4, hz0 - 0.4), ("SE", hx1 + 0.4, hz0 - 0.4)):
        wb.add_cylinder(col, f"Z03_WellCanopy_Pillar_{tag}", (px, top_y + 2.0, pz), 0.32, 4.0, segments=8, mat_key="wall")
    wb.add_box(col, "Z03_WellCanopy_WinchBeam", (wx, top_y + 3.4, wz), (0.35, 0.35, 5.4), mat_key="wood")
    wb.add_pitched_roof(col, "Z03_WellCanopy_Roof", (wx, top_y + 4.0, wz), 6.2, 6.2, 1.8, axis="Z", mat_key="roof_deco")

    # 27.55m Vertical Hollow Masonry Well Shaft (Y = -83.55 to -56.0)
    shaft_h = top_y - bot_y  # 27.55m
    shaft_t = 0.8
    wb.add_wall_segment(col, "Z03_WellShaft_WallN", (hx0 - 0.4, hz1 + 0.4), (hx1 + 0.4, hz1 + 0.4), bot_y, shaft_h, shaft_t, mat_key="crypt")
    wb.add_wall_segment(col, "Z03_WellShaft_WallS", (hx0 - 0.4, hz0 - 0.4), (hx1 + 0.4, hz0 - 0.4), bot_y, shaft_h, shaft_t, mat_key="crypt")
    wb.add_wall_segment(col, "Z03_WellShaft_WallW", (hx0 - 0.4, hz0 - 0.4), (hx0 - 0.4, hz1 + 0.4), bot_y, shaft_h, shaft_t, mat_key="crypt")
    wb.add_wall_with_door(col, "Z03_WellShaft_WallE", (hx1 + 0.4, hz0 - 0.4), (hx1 + 0.4, hz1 + 0.4),
                          bot_y, shaft_h, door_w=pw, door_h=ph, door_offset_frac=0.5, thickness=shaft_t, mat_key="crypt")

    # Structural masonry ring ribs every 5m down the shaft
    for i, ry in enumerate((-61.0, -66.0, -71.0, -76.0)):
        wb.add_box(col, f"Z03_WellShaft_RibN_{i}", (wx, ry, hz1 + 0.05), (4.2, 0.35, 0.25), mat_key="wall")
        wb.add_box(col, f"Z03_WellShaft_RibS_{i}", (wx, ry, hz0 - 0.05), (4.2, 0.35, 0.25), mat_key="wall")

    # Continuous Vertical Well Ladder (interactive) mounted along West inner wall
    wb.add_ladder(col, "Z03_WellShaft_Main", (hx0 + 0.2, bot_y, wz), shaft_h + 0.6, width=0.95, facing_deg=90.0)

    # Portal P_03_08_royal_wellhead_shaft Bottom Cistern Landing (exact top_y = -83.55, bottom = -84.00)
    wb.add_floor(col, "Z03_Portal_P03_08_Slab", hx0 - 0.6, hx1 + 2.6, hz0 - 0.6, hz1 + 0.6, bot_y, thickness=0.45, mat_key="floor")
    wb.add_wall_segment(col, "Z03_WellCistern_MouthN", (hx1 + 0.4, wz + 0.5 * pw + 0.4), (hx1 + 2.6, wz + 0.5 * pw + 0.4), bot_y, ph + 0.6, 0.8, mat_key="crypt")
    wb.add_wall_segment(col, "Z03_WellCistern_MouthS", (hx1 + 0.4, wz - 0.5 * pw - 0.4), (hx1 + 2.6, wz - 0.5 * pw - 0.4), bot_y, ph + 0.6, 0.8, mat_key="crypt")
    wb.add_floor(col, "Z03_WellCistern_MouthCeil", hx1 + 0.4, hx1 + 2.6, wz - 0.5 * pw - 0.8, wz + 0.5 * pw + 0.8, bot_y + ph + 0.6, thickness=0.6, mat_key="crypt")


def verify_portals_and_grace(spec):
    """
    Programmatically verify:
      1. Every shared portal assigned to zone_03 has a flush walkable floor slab (dy = 0.00m).
      2. Zero mesh obstructions inside the portal doorway clear space above the slab.
      3. Clear open vertical drop down the Royal Wellhead shaft center (-187.5, -160.0).
      4. Lower Capital Church Grace sits flush on its floor slab at Y = -64.99.
    """
    bpy.context.view_layer.update()
    zone_03 = next(z for z in spec["zones"] if z["id"] == "zone_03")
    portals_verified = []

    def get_er_aabb(obj):
        xs, ys, zs = [], [], []
        for corner in obj.bound_box:
            wc = obj.matrix_world @ Vector(corner)
            xs.append(wc.x); ys.append(wc.z); zs.append(wc.y)
        return (min(xs), max(xs), min(ys), max(ys), min(zs), max(zs))

    mesh_aabbs = [(obj.name, get_er_aabb(obj)) for obj in bpy.data.objects if obj.type == "MESH"]

    def find_supporting_floor_dy(target_er):
        tx, ty, tz = map(float, target_er)
        best_dy, best_obj = None, None
        for name, (x0, x1, y0, y1, z0, z1) in mesh_aabbs:
            if x0 - 0.05 <= tx <= x1 + 0.05 and z0 - 0.05 <= tz <= z1 + 0.05:
                dy = y1 - ty
                if best_dy is None or abs(dy) < abs(best_dy):
                    best_dy, best_obj = dy, name
        return best_obj, best_dy

    for pid in zone_03["portals"]:
        p = spec["shared_portals"][pid]
        tx, ty, tz = map(float, p["pos"])
        obj_name, dy = find_supporting_floor_dy(p["pos"])
        assert obj_name is not None and abs(dy) < 0.005, (
            f"Portal {pid} at {p['pos']} failed flush slab check: obj={obj_name}, dy={dy}"
        )
        # Check center column (ty + 0.1 .. ty + h - 0.1) is completely unobstructed
        ph = float(p["h"])
        for name, (x0, x1, y0, y1, z0, z1) in mesh_aabbs:
            if x0 < tx < x1 and z0 < tz < z1 and y0 < (ty + ph - 0.1) and y1 > (ty + 0.1):
                raise AssertionError(f"Portal {pid} doorway obstructed by {name}!")

        dy_clean = 0.0 if abs(dy) < 1e-6 else round(dy, 4)
        portals_verified.append({
            "id": pid,
            "pos": p["pos"],
            "w": p["w"],
            "h": p["h"],
            "slab_object": obj_name,
            "dy_m": dy_clean,
            "status": "FLUSH_OK"
        })
        print(f"[PORTAL CHECK OK] {pid} -> {obj_name}, dy={dy_clean:+.4f}m, opening={p['w']}m x {p['h']}m (unobstructed)")

    # Verify Royal Wellhead vertical shaft center (-187.5, -160.0) is open from -83.45 to -55.9
    wx, top_y, wz = map(float, spec["elevators_and_vertical_shortcuts"]["well_drop_to_shunning_grounds"]["top"])
    bot_y = float(spec["elevators_and_vertical_shortcuts"]["well_drop_to_shunning_grounds"]["bottom"][1])
    for name, (x0, x1, y0, y1, z0, z1) in mesh_aabbs:
        if x0 < wx < x1 and z0 < wz < z1 and y0 < (top_y - 0.1) and y1 > (bot_y + 0.1):
            raise AssertionError(f"Royal Wellhead shaft obstructed by {name}!")
    print(f"[WELL SHAFT CHECK OK] Open vertical drop at ({wx}, {wz}) from Y={top_y} to Y={bot_y}")

    # Verify Grace floor
    g = spec["graces"]["lower_capital_church"]
    g_obj, g_dy = find_supporting_floor_dy(g["pos"])
    assert g_obj is not None and abs(g_dy) < 0.005, f"Grace failed floor check: {g_obj}, dy={g_dy}"
    print(f"[GRACE CHECK OK] lower_capital_church -> {g_obj}, dy={0.0 if abs(g_dy) < 1e-6 else round(g_dy, 4):+.4f}m")

    return portals_verified


def main():
    spec = load_spec()
    col = wb.reset_scene("Leyndell_Zone_03")

    grace_pos = spec["graces"]["lower_capital_church"]["pos"]
    church_y = float(grace_pos[1])  # -64.99
    portal_p02_03 = spec["shared_portals"]["P_02_03_avenue_lower_stair"]
    portal_p03_04 = spec["shared_portals"]["P_03_04_lower_church_alley"]
    portal_p03_08 = spec["shared_portals"]["P_03_08_royal_wellhead_shaft"]
    well_spec = spec["elevators_and_vertical_shortcuts"]["well_drop_to_shunning_grounds"]
    well_top_y = float(well_spec["top"][1])  # -56.0

    # 1. Lower Capital Church & Grace
    build_lower_capital_church(col, grace_pos)

    # 2. P_02_03 Avenue Balcony descent & Townhouse Shortcut Gate Loop
    build_p02_03_and_avenue_shortcut(col, portal_p02_03, church_y)

    # 3. Rear Courtyard & P_03_04 climb to Gransax Underbelly
    build_p03_04_rear_courtyard(col, portal_p03_04, church_y)

    # 4. Lower Slum Alleys, Sunken Canal & Multi-Story Townhouse Corridors
    build_lower_slums_and_townhouses(col, church_y, well_top_y)

    # 5. Royal Wellhead Courtyard, 27.55m Hollow Shaft & P_03_08 Bottom Landing
    build_royal_wellhead_and_shaft(col, well_spec, portal_p03_08, float(portal_p02_03["pos"][1]))

    # 6. Automated Portal, Well Shaft & Grace Verification
    portals_verified = verify_portals_and_grace(spec)

    # 7. Export GLB, BLEND, and Manifest JSON
    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "leyndell")
    wb.export_zone("zone_03", out_dir, portals_verified=portals_verified, runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "leyndell"))


if __name__ == "__main__":
    main()
