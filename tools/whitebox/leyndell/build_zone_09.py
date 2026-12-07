"""
Build Subterranean Shunning-Grounds Zone 09:
Leyndell Catacombs 3-Tier Recursive Loop & Flooded Lobster Basin (m35_00_00_00).

Reads `levels/leyndell/leyndell_master_spec.json` and uses `tools/whitebox/whitebox_kit.py`
and builds 1:1 architectural whitebox geometry using `whitebox_kit.py`, then exports:
  - zones/zone_09.glb
  - zones/zone_09.blend
  - zones/zone_09_manifest.json

Run with:
  $HOME/tools/blender --background --python scripts/build_zone_09.py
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

import whitebox_kit as wk

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


# ---------------------------------------------------------------------------
# Helpers for architectural details & open-shaft floor/ceiling cutouts
# ---------------------------------------------------------------------------

def add_floor_with_hole(col, name: str, x_min, x_max, z_min, z_max, top_y,
                        hole_x_min, hole_x_max, hole_z_min, hole_z_max,
                        thickness=0.6, mat_key="floor"):
    """Build a horizontal slab with a clean rectangular opening (for drop shafts / stairs)."""
    hx0 = max(x_min, hole_x_min)
    hx1 = min(x_max, hole_x_max)
    hz0 = max(z_min, hole_z_min)
    hz1 = min(z_max, hole_z_max)

    if hx0 >= hx1 or hz0 >= hz1:
        wk.add_floor(col, name, x_min, x_max, z_min, z_max, top_y, thickness=thickness, mat_key=mat_key)
        return

    # West strip (full Z)
    if hx0 - x_min > 0.05:
        wk.add_floor(col, f"{name}_W", x_min, hx0, z_min, z_max, top_y, thickness=thickness, mat_key=mat_key)
    # East strip (full Z)
    if x_max - hx1 > 0.05:
        wk.add_floor(col, f"{name}_E", hx1, x_max, z_min, z_max, top_y, thickness=thickness, mat_key=mat_key)
    # South strip (between hx0 and hx1)
    if hz0 - z_min > 0.05:
        wk.add_floor(col, f"{name}_S", hx0, hx1, z_min, hz0, top_y, thickness=thickness, mat_key=mat_key)
    # North strip (between hx0 and hx1)
    if z_max - hz1 > 0.05:
        wk.add_floor(col, f"{name}_N", hx0, hx1, hz1, z_max, top_y, thickness=thickness, mat_key=mat_key)


def add_arch_rib(col, name: str, x1, x2, z_pos, spring_y, crown_y, rib_t=0.7, mat_key="wall"):
    """Build a segmented catacomb arch rib spanning X1..X2 at Z=z_pos from spring_y up to crown_y."""
    span = abs(x2 - x1)
    cx = 0.5 * (x1 + x2)
    # Left & right haunch blocks + keystone lintel
    haunch_w = span * 0.28
    mid_y = 0.5 * (spring_y + crown_y)
    haunch_h = max(0.5, crown_y - spring_y)

    # Angled haunch voussoirs
    wk.add_ramp(col, f"{name}_haunch_L",
                (x1, spring_y + 0.4, z_pos),
                (cx - span * 0.14, crown_y, z_pos),
                width=rib_t, thickness=0.7, mat_key=mat_key)
    wk.add_ramp(col, f"{name}_haunch_R",
                (x2, spring_y + 0.4, z_pos),
                (cx + span * 0.14, crown_y, z_pos),
                width=rib_t, thickness=0.7, mat_key=mat_key)
    # Keystone crown beam
    wk.add_box(col, f"{name}_keystone",
               (cx, crown_y - 0.35, z_pos),
               (span * 0.32, 0.75, rib_t),
               mat_key=mat_key)


def add_door_frame(col, name: str, center_er, width, height, axis="Z", mat_key="interactive"):
    """Add architectural jambs & lintel trim around a doorway (without obstructing the opening)."""
    cx, by, cz = center_er
    jamb_t = 0.35
    depth = 1.0
    if axis.upper() == "Z":
        # Opening faces N/S, jambs on West/East
        wk.add_box(col, f"{name}_jamb_L", (cx - width * 0.5 - jamb_t * 0.5, by + height * 0.5, cz),
                   (jamb_t, height, depth), mat_key=mat_key)
        wk.add_box(col, f"{name}_jamb_R", (cx + width * 0.5 + jamb_t * 0.5, by + height * 0.5, cz),
                   (jamb_t, height, depth), mat_key=mat_key)
        wk.add_box(col, f"{name}_lintel", (cx, by + height + jamb_t * 0.5, cz),
                   (width + jamb_t * 2.0, jamb_t, depth), mat_key=mat_key)
    else:
        # Opening faces E/W, jambs on South/North
        wk.add_box(col, f"{name}_jamb_L", (cx, by + height * 0.5, cz - width * 0.5 - jamb_t * 0.5),
                   (depth, height, jamb_t), mat_key=mat_key)
        wk.add_box(col, f"{name}_jamb_R", (cx, by + height * 0.5, cz + width * 0.5 + jamb_t * 0.5),
                   (depth, height, jamb_t), mat_key=mat_key)
        wk.add_box(col, f"{name}_lintel", (cx, by + height + jamb_t * 0.5, cz),
                   (depth, jamb_t, width + jamb_t * 2.0), mat_key=mat_key)


def add_fire_pillar(col, name: str, center_xz, floor_y, pillar_h=3.6):
    """Build an iconic Elden Ring catacomb imp flame-spitting pillar."""
    cx, cz = center_xz
    # Stepped stone plinth
    wk.add_box(col, f"{name}_plinth", (cx, floor_y + 0.3, cz), (1.8, 0.6, 1.8), mat_key="crypt")
    # Main obelisk shaft
    wk.add_box(col, f"{name}_shaft", (cx, floor_y + 0.6 + pillar_h * 0.5, cz), (1.1, pillar_h, 1.1), mat_key="interactive")
    # Imp nozzle crown
    wk.add_box(col, f"{name}_crown", (cx, floor_y + 0.6 + pillar_h + 0.35, cz), (1.4, 0.7, 1.4), mat_key="wall")
    # Glowing flame-emitter ring
    wk.add_cylinder(col, f"{name}_nozzle", (cx, floor_y + 0.6 + pillar_h - 0.4, cz), 0.72, 0.35, segments=8, mat_key="grace")


def add_sarcophagus(col, name: str, center_xz, floor_y, rot_y_deg=0.0, tilted=False):
    """Build a stone catacomb sarcophagus / ossuary tomb."""
    cx, cz = center_xz
    wk.add_box(col, f"{name}_base", (cx, floor_y + 0.45, cz), (1.2, 0.9, 2.4), mat_key="crypt", rot_y_deg=rot_y_deg)
    lid_offset_x = 0.25 if tilted else 0.0
    lid_rot = rot_y_deg + (14.0 if tilted else 0.0)
    wk.add_box(col, f"{name}_lid", (cx + lid_offset_x, floor_y + 1.0, cz), (1.3, 0.22, 2.5), mat_key="wall", rot_y_deg=lid_rot)


# ---------------------------------------------------------------------------
# Section 1: Flooded Lobster Basin & Shared Portal P_08_09_pipe_maze_basin_drop
# ---------------------------------------------------------------------------

def build_flooded_basin(col, portal_pos, portal_w, portal_h, grace_pos):
    """
    Build the Flooded Lobster Basin sump at Y=-142.0m with flush portal landing
    at P_08_09_pipe_maze_basin_drop (-142.0, -142.0, -212.0) and descending stairs
    to Leyndell Catacombs Grace entrance (-137.408, -143.745, -240.974).
    """
    px, py, pz = portal_pos  # (-142.0, -142.0, -212.0)
    gx, gy, gz = grace_pos   # (-137.408, -143.745, -240.974)

    basin_y = py  # -142.00m (exact dy=0.00m flush with portal!)
    ceil_h = 7.0  # Ceiling bottom at -135.0m (clears portal height h=6.0m at -136.0m)

    bx0, bx1 = -164.0, -118.0
    bz0, bz1 = -232.0, -206.0

    # 1. Flush walkable basin floor slab covering portal (-142.0, -212.0) and entire sump
    wk.add_floor(col, "Basin_Main_Floor", bx0, bx1, bz0, bz1, basin_y, thickness=0.8, mat_key="floor")

    # Subtle raised dry stone walkways along the West/East perimeter of the flooded sump
    wk.add_floor(col, "Basin_Walkway_W", bx0, bx0 + 4.0, bz0 + 1.0, bz1 - 1.0, basin_y + 0.35, thickness=0.4, mat_key="crypt")
    wk.add_floor(col, "Basin_Walkway_E", bx1 - 4.0, bx1, bz0 + 1.0, bz1 - 1.0, basin_y + 0.35, thickness=0.4, mat_key="crypt")

    # 2. Basin ceiling vault slab (bottom at basin_y + ceil_h = -135.0m)
    wk.add_floor(col, "Basin_Ceiling_Vault", bx0, bx1, bz0, bz1, basin_y + ceil_h + 0.6, thickness=0.6, mat_key="wall")

    # 3. Perimeter walls
    # North wall at Z=-206.0 with unobstructed portal opening centered at X=px (-142.0), w=portal_w (5.5m), h=portal_h (6.0m)
    north_frac = (px - bx0) / (bx1 - bx0)
    wk.add_wall_with_door(col, "Basin_Wall_N_Portal", (bx0, bz1), (bx1, bz1),
                          basin_y, ceil_h, door_w=portal_w, door_h=portal_h,
                          door_offset_frac=north_frac, thickness=1.0, mat_key="wall")

    # Culvert outfall frame around portal opening (at Z=-206.0, keeping [-144.75..-139.25] x [-142..-136] 100% clear)
    add_door_frame(col, "Portal_P08_09_Culvert_Frame", (px, basin_y, bz1), portal_w, portal_h, axis="Z", mat_key="interactive")

    # Culvert channel side guide walls leading from Z=-206.0 to Z=-212.0 (spaced outside portal_w=5.5m)
    guide_half_w = portal_w * 0.5 + 0.5  # 3.25m from center -> 6.5m clear width
    wk.add_wall_segment(col, "Portal_Culvert_Guide_W", (px - guide_half_w, pz), (px - guide_half_w, bz1),
                        basin_y, portal_h, thickness=0.7, mat_key="crypt")
    wk.add_wall_segment(col, "Portal_Culvert_Guide_E", (px + guide_half_w, pz), (px + guide_half_w, bz1),
                        basin_y, portal_h, thickness=0.7, mat_key="crypt")
    # Overhead culvert soffit beam at Y = basin_y + portal_h + 0.4 (completely above portal_h=6.0m)
    wk.add_box(col, "Portal_Culvert_Soffit",
               (px, basin_y + portal_h + 0.45, 0.5 * (pz + bz1)),
               (portal_w + 2.0, 0.9, abs(bz1 - pz)), mat_key="crypt")

    # West & East retaining walls with blind drainage alcoves
    wk.add_wall_segment(col, "Basin_Wall_W", (bx0, bz0), (bx0, bz1), basin_y, ceil_h, thickness=1.0, mat_key="wall")
    wk.add_wall_segment(col, "Basin_Wall_E", (bx1, bz0), (bx1, bz1), basin_y, ceil_h, thickness=1.0, mat_key="wall")

    # South wall at Z=-232.0 with grand catacomb entrance doorway centered at X=gx (-137.408)
    south_frac = (gx - bx0) / (bx1 - bx0)
    wk.add_wall_with_door(col, "Basin_Wall_S_CatacombEntry", (bx0, bz0), (bx1, bz0),
                          basin_y, ceil_h, door_w=4.2, door_h=4.6,
                          door_offset_frac=south_frac, thickness=1.0, mat_key="wall")
    add_door_frame(col, "Catacomb_Entrance_PortalFrame", (gx, basin_y, bz0), 4.2, 4.6, axis="Z", mat_key="interactive")

    # 4. Structural cistern piers (positioned well outside the portal & central sightline)
    pier_xs = [-154.0, -128.0]
    pier_zs = [-225.0, -217.0, -210.0]
    for i, x in enumerate(pier_xs):
        for j, z in enumerate(pier_zs):
            wk.add_box(col, f"Basin_Pier_{i}_{j}", (x, basin_y + ceil_h * 0.5, z),
                       (1.8, ceil_h, 1.8), mat_key="crypt")
        # Longitudinal vault beam connecting piers
        wk.add_box(col, f"Basin_VaultBeam_{i}", (x, basin_y + ceil_h - 0.5, -218.0),
                   (1.2, 1.0, 22.0), mat_key="wall")

    # Transverse vault ribs across the basin
    for j, z in enumerate(pier_zs):
        add_arch_rib(col, f"Basin_ArchRib_{j}", -154.0, -128.0, z,
                     basin_y + ceil_h - 2.2, basin_y + ceil_h - 0.3, rib_t=0.9, mat_key="wall")

    # Sunken debris / lobster ambush island mounds in the West & East basin
    wk.add_box(col, "Basin_Debris_Mound_W", (-157.0, basin_y + 0.5, -221.0), (4.5, 1.0, 5.0), mat_key="cliff")
    wk.add_box(col, "Basin_Debris_Mound_E", (-123.5, basin_y + 0.4, -223.0), (3.8, 0.8, 4.2), mat_key="cliff")

    # 5. Descending Catacomb Entrance Stairway: Z=-232.0 (Y=-142.0) -> Z=-237.0 (Y=-143.745)
    stair_w = 4.2
    wk.add_stairs(col, "Basin_To_Catacombs_Stairs",
                  (gx, basin_y, -232.0),
                  (gx, gy, -237.0),
                  width=stair_w, step_h=0.25, mat_key="stairs", add_rails=False)
    # Enclose the short entry stair corridor (X = gx +/- 2.6, Z = -237 to -232)
    wk.add_wall_segment(col, "EntryCorridor_Wall_W", (gx - 2.5, -237.0), (gx - 2.5, -232.0),
                        gy, 7.2, thickness=0.8, mat_key="wall")
    wk.add_wall_segment(col, "EntryCorridor_Wall_E", (gx + 2.5, -237.0), (gx + 2.5, -232.0),
                        gy, 7.2, thickness=0.8, mat_key="wall")
    wk.add_floor(col, "EntryCorridor_Ceil", gx - 2.9, gx + 2.9, -237.0, -232.0,
                 basin_y + 5.6, thickness=0.6, mat_key="wall")


# ---------------------------------------------------------------------------
# Section 2: 3-Tier Vertically Stacked Recursive Illusion Dungeon
# ---------------------------------------------------------------------------

def build_recursive_tier(col, tier_idx: int, floor_y: float, grace_pos):
    """
    Build one complete tier of the Leyndell Catacombs 3-tier recursive illusion loop:
      - Tier 1: Y = -143.745m (Entrance, Grace, Boss Antechamber link, SE Drop Shaft down)
      - Tier 2: Y = -153.745m (Identical twin halls, SE Drop landing, SW Drop Shaft down, Fire-Pillar lift)
      - Tier 3: Y = -163.745m (Deepest identical twin halls, SW Drop landing, Illusory wall -> Lever Room)
    """
    tag = f"T{tier_idx}"
    ceil_h = 8.0
    gx, _, gz = grace_pos  # (-137.408, -143.745, -240.974)

    # ---- 2A. Vestibule (X: -142.5..-132.5, Z: -245.0..-237.0) ----
    vx0, vx1 = -142.5, -132.5
    vz0, vz1 = -245.0, -237.0

    # Vestibule floor & ceiling
    wk.add_floor(col, f"{tag}_Vestibule_Floor", vx0, vx1, vz0, vz1, floor_y, thickness=0.6, mat_key="floor")
    wk.add_floor(col, f"{tag}_Vestibule_Ceil", vx0, vx1, vz0, vz1, floor_y + ceil_h + 0.6, thickness=0.6, mat_key="wall")

    # North wall: open door on Tier 1 (from Flooded Basin stairs); sealed masonry bulkhead on Tiers 2 & 3!
    if tier_idx == 1:
        n_frac = (gx - vx0) / (vx1 - vx0)
        wk.add_wall_with_door(col, f"{tag}_Vestibule_Wall_N", (vx0, vz1), (vx1, vz1),
                              floor_y, ceil_h, door_w=4.2, door_h=4.6, door_offset_frac=n_frac, thickness=0.8)
    else:
        wk.add_wall_segment(col, f"{tag}_Vestibule_Wall_N_Sealed", (vx0, vz1), (vx1, vz1),
                            floor_y, ceil_h, thickness=0.8, mat_key="wall")
        # Subtle visual clue: blind archway relief on sealed north wall
        add_door_frame(col, f"{tag}_Vestibule_BlindArch_N", (gx, floor_y, vz1 - 0.2), 3.6, 4.2, axis="Z", mat_key="crypt")

    # South wall: doorway into Twin Arched Crypt Hall A
    wk.add_wall_with_door(col, f"{tag}_Vestibule_Wall_S", (vx0, vz0), (vx1, vz0),
                          floor_y, ceil_h, door_w=3.8, door_h=4.4, door_offset_frac=0.5, thickness=0.8)
    add_door_frame(col, f"{tag}_Vestibule_DoorFrame_S", (-137.5, floor_y, vz0), 3.8, 4.4, axis="Z", mat_key="crypt")

    # West wall: on Tier 1 open doorway to Lever Return Shortcut shaft; solid on Tiers 2 & 3
    if tier_idx == 1:
        wk.add_wall_with_door(col, f"{tag}_Vestibule_Wall_W", (vx0, vz0), (vx0, vz1),
                              floor_y, ceil_h, door_w=2.8, door_h=3.8, door_offset_frac=0.5, thickness=0.8)
    else:
        wk.add_wall_segment(col, f"{tag}_Vestibule_Wall_W", (vx0, vz0), (vx0, vz1),
                            floor_y, ceil_h, thickness=0.8, mat_key="wall")

    # East wall: on Tier 1 opens to Boss Door Antechamber; on Tier 3 has illusory alcove; solid on Tier 2
    if tier_idx == 1:
        wk.add_wall_with_door(col, f"{tag}_Vestibule_Wall_E_BossLink", (vx1, vz0), (vx1, vz1),
                              floor_y, ceil_h, door_w=4.0, door_h=4.8, door_offset_frac=0.5, thickness=0.8)
    elif tier_idx == 3:
        wk.add_wall_with_door(col, f"{tag}_Vestibule_Wall_E_Illusory", (vx1, vz0), (vx1, vz1),
                              floor_y, ceil_h, door_w=2.8, door_h=3.8, door_offset_frac=0.5, thickness=0.8)
        # Illusory wall slab (fog material) + secret treasure alcove
        wk.add_box(col, f"{tag}_Illusory_Wall_Vestibule_E", (vx1 + 0.1, floor_y + 1.9, -241.0),
                   (0.3, 3.8, 2.8), mat_key="fog")
        wk.add_room_shell(col, f"{tag}_Secret_Alcove_E", vx1, vx1 + 5.0, -244.0, -238.0,
                          floor_y, 4.5, wall_t=0.6, open_sides=("W",), mat_floor="crypt", mat_wall="wall")
        wk.add_box(col, f"{tag}_Secret_Chest", (vx1 + 3.6, floor_y + 0.5, -241.0), (1.0, 1.0, 1.6), mat_key="interactive")
    else:
        wk.add_wall_segment(col, f"{tag}_Vestibule_Wall_E", (vx1, vz0), (vx1, vz1),
                            floor_y, ceil_h, thickness=0.8, mat_key="wall")

    # Site of Grace on Tier 1 exact spec coordinates; subtle clue sarcophagus on Tiers 2 & 3 (offset from center)
    if tier_idx == 1:
        wk.add_grace_marker(col, "Leyndell_Catacombs", grace_pos)
    elif tier_idx == 2:
        add_sarcophagus(col, f"{tag}_Vestibule_ClueTomb", (-134.5, -242.8), floor_y, rot_y_deg=0.0, tilted=True)
    else:
        add_sarcophagus(col, f"{tag}_Vestibule_ClueTomb", (-134.5, -242.8), floor_y, rot_y_deg=18.0, tilted=True)

    # ---- 2B. Twin Arched Crypt Hall A — North Hall (X: -148.0..-127.0, Z: -261.0..-245.0) ----
    hx0, hx1 = -148.0, -127.0
    ha_z0, ha_z1 = -261.0, -245.0

    wk.add_floor(col, f"{tag}_HallA_Floor", hx0, hx1, ha_z0, ha_z1, floor_y, thickness=0.6, mat_key="floor")
    wk.add_floor(col, f"{tag}_HallA_Ceil", hx0, hx1, ha_z0, ha_z1, floor_y + ceil_h + 0.6, thickness=0.6, mat_key="wall")

    # North wall (connects to Vestibule centered at X=-137.5)
    wk.add_wall_with_door(col, f"{tag}_HallA_Wall_N", (hx0, ha_z1), (hx1, ha_z1),
                          floor_y, ceil_h, door_w=3.8, door_h=4.4, door_offset_frac=0.5, thickness=0.8)
    # South wall (connects to Hall B centered at X=-137.5)
    wk.add_wall_with_door(col, f"{tag}_HallA_Wall_S", (hx0, ha_z0), (hx1, ha_z0),
                          floor_y, ceil_h, door_w=4.4, door_h=5.0, door_offset_frac=0.5, thickness=0.8)
    add_door_frame(col, f"{tag}_HallA_HallB_Arch", (-137.5, floor_y, ha_z0), 4.4, 5.0, axis="Z", mat_key="crypt")

    # West wall: doorway to Fire-Pillar Corridor north cross-passage (centered at Z=-253.0)
    wk.add_wall_with_door(col, f"{tag}_HallA_Wall_W", (hx0, ha_z0), (hx0, ha_z1),
                          floor_y, ceil_h, door_w=3.4, door_h=4.2, door_offset_frac=0.5, thickness=0.8)
    # East wall: doorway to Looping Stairwell landing on Tiers 1 & 2, solid with niche on Tier 3
    if tier_idx in (1, 2):
        # Upper doorway to stairwell on Tier 1/2 (near south end of Hall A, Z=-257.0)
        e_frac = (-257.0 - ha_z0) / (ha_z1 - ha_z0)
        wk.add_wall_with_door(col, f"{tag}_HallA_Wall_E", (hx1, ha_z0), (hx1, ha_z1),
                              floor_y, ceil_h, door_w=3.0, door_h=4.0, door_offset_frac=e_frac, thickness=0.8)
    else:
        wk.add_wall_segment(col, f"{tag}_HallA_Wall_E", (hx1, ha_z0), (hx1, ha_z1),
                            floor_y, ceil_h, thickness=0.8, mat_key="wall")

    # Twin Arched Colonnades in Hall A (2 rows of 3 piers + transverse arch ribs)
    for px_col, side in ((-143.0, "W"), (-132.0, "E")):
        for idx_z, pz_col in enumerate((-248.5, -253.0, -257.5)):
            wk.add_box(col, f"{tag}_HallA_Pier_{side}_{idx_z}",
                       (px_col, floor_y + ceil_h * 0.5, pz_col),
                       (1.1, ceil_h, 1.1), mat_key="crypt")
        # Longitudinal arcade entablature beam
        wk.add_box(col, f"{tag}_HallA_ArcadeBeam_{side}",
                   (px_col, floor_y + ceil_h - 1.2, -253.0),
                   (0.9, 1.0, 14.5), mat_key="wall")

    for idx_z, pz_col in enumerate((-248.5, -253.0, -257.5)):
        add_arch_rib(col, f"{tag}_HallA_ArchRib_{idx_z}", -143.0, -132.0, pz_col,
                     floor_y + ceil_h - 2.4, floor_y + ceil_h - 0.3, rib_t=0.8, mat_key="wall")

    # Central Hall A Altar / Recursive Landmark (subtle variation per tier!)
    wk.add_box(col, f"{tag}_HallA_AltarPlinth", (-137.5, floor_y + 0.55, -253.0),
               (2.8, 1.1, 2.2), mat_key="crypt")
    if tier_idx == 1:
        wk.add_box(col, f"{tag}_HallA_AltarStatue", (-137.5, floor_y + 2.0, -253.0),
                   (0.9, 1.8, 0.9), mat_key="wall")
    elif tier_idx == 2:
        # Subtle difference: fallen statue / omen effigy shifted
        wk.add_box(col, f"{tag}_HallA_AltarStatue_Fallen", (-137.5, floor_y + 1.35, -253.0),
                   (1.6, 0.6, 0.9), mat_key="interactive", rot_y_deg=25.0)
    else:
        # Tier 3: glowing omen blood-ritual brazier clue
        wk.add_cylinder(col, f"{tag}_HallA_AltarBrazier", (-137.5, floor_y + 1.5, -253.0),
                        0.65, 0.9, segments=10, mat_key="interactive")

    # Wall crypt ossuary niches along side aisles
    add_sarcophagus(col, f"{tag}_HallA_Tomb_NW", (-146.2, -248.0), floor_y)
    add_sarcophagus(col, f"{tag}_HallA_Tomb_NE", (-128.8, -248.0), floor_y)

    # ---- 2C. Twin Arched Crypt Hall B — South Hall (X: -148.0..-127.0, Z: -277.0..-261.0) ----
    hb_z0, hb_z1 = -277.0, -261.0

    # Define vertical drop-down shaft holes between identical tiers!
    # SE Drop Shaft (Tier 1 floor -> Tier 2 ceiling): X=-131.5..-127.5, Z=-276.0..-272.0
    # SW Drop Shaft (Tier 2 floor -> Tier 3 ceiling): X=-147.5..-143.5, Z=-276.0..-272.0
    se_hole = (-131.5, -127.5, -276.0, -272.0)
    sw_hole = (-147.5, -143.5, -276.0, -272.0)

    # Floor of Hall B (with hole on Tier 1 SE and Tier 2 SW)
    if tier_idx == 1:
        add_floor_with_hole(col, f"{tag}_HallB_Floor", hx0, hx1, hb_z0, hb_z1, floor_y, *se_hole, mat_key="floor")
    elif tier_idx == 2:
        add_floor_with_hole(col, f"{tag}_HallB_Floor", hx0, hx1, hb_z0, hb_z1, floor_y, *sw_hole, mat_key="floor")
    else:
        wk.add_floor(col, f"{tag}_HallB_Floor", hx0, hx1, hb_z0, hb_z1, floor_y, thickness=0.6, mat_key="floor")

    # Ceiling of Hall B (with matching hole on Tier 2 SE and Tier 3 SW so shafts are 100% open!)
    if tier_idx == 2:
        add_floor_with_hole(col, f"{tag}_HallB_Ceil", hx0, hx1, hb_z0, hb_z1, floor_y + ceil_h + 0.6, *se_hole, mat_key="wall")
    elif tier_idx == 3:
        add_floor_with_hole(col, f"{tag}_HallB_Ceil", hx0, hx1, hb_z0, hb_z1, floor_y + ceil_h + 0.6, *sw_hole, mat_key="wall")
    else:
        wk.add_floor(col, f"{tag}_HallB_Ceil", hx0, hx1, hb_z0, hb_z1, floor_y + ceil_h + 0.6, thickness=0.6, mat_key="wall")

    # South wall of Hall B (solid on Tiers 1 & 2; open hidden drainage tunnel on Tier 3)
    if tier_idx == 3:
        wk.add_wall_with_door(col, f"{tag}_HallB_Wall_S_SecretDrain", (hx0, hb_z0), (hx1, hb_z0),
                              floor_y, ceil_h, door_w=3.2, door_h=3.8, door_offset_frac=0.5, thickness=0.8)
    else:
        wk.add_wall_segment(col, f"{tag}_HallB_Wall_S", (hx0, hb_z0), (hx1, hb_z0),
                            floor_y, ceil_h, thickness=0.8, mat_key="wall")

    # West wall of Hall B: doorway to Fire-Pillar Corridor south cross-passage (centered at Z=-269.0)
    w_frac_b = (-269.0 - hb_z0) / (hb_z1 - hb_z0)
    wk.add_wall_with_door(col, f"{tag}_HallB_Wall_W", (hx0, hb_z0), (hx0, hb_z1),
                          floor_y, ceil_h, door_w=3.4, door_h=4.2, door_offset_frac=w_frac_b, thickness=0.8)

    # East wall of Hall B: doorway to Looping Stairwell arrival on Tiers 2 & 3 (centered at Z=-269.0)
    if tier_idx in (2, 3):
        wk.add_wall_with_door(col, f"{tag}_HallB_Wall_E", (hx1, hb_z0), (hx1, hb_z1),
                              floor_y, ceil_h, door_w=3.0, door_h=4.0, door_offset_frac=w_frac_b, thickness=0.8)
    else:
        wk.add_wall_segment(col, f"{tag}_HallB_Wall_E", (hx1, hb_z0), (hx1, hb_z1),
                            floor_y, ceil_h, thickness=0.8, mat_key="wall")

    # Twin Arched Colonnades in Hall B (mirroring Hall A!)
    for px_col, side in ((-143.0, "W"), (-132.0, "E")):
        for idx_z, pz_col in enumerate((-264.5, -269.0, -273.5)):
            wk.add_box(col, f"{tag}_HallB_Pier_{side}_{idx_z}",
                       (px_col, floor_y + ceil_h * 0.5, pz_col),
                       (1.1, ceil_h, 1.1), mat_key="crypt")
        wk.add_box(col, f"{tag}_HallB_ArcadeBeam_{side}",
                   (px_col, floor_y + ceil_h - 1.2, -269.0),
                   (0.9, 1.0, 14.5), mat_key="wall")

    for idx_z, pz_col in enumerate((-264.5, -269.0, -273.5)):
        add_arch_rib(col, f"{tag}_HallB_ArchRib_{idx_z}", -143.0, -132.0, pz_col,
                     floor_y + ceil_h - 2.4, floor_y + ceil_h - 0.3, rib_t=0.8, mat_key="wall")

    # Central sunken burial grate border in Hall B
    wk.add_box(col, f"{tag}_HallB_CenterRim_W", (-139.8, floor_y + 0.25, -269.0), (0.4, 0.5, 4.4), mat_key="crypt")
    wk.add_box(col, f"{tag}_HallB_CenterRim_E", (-135.2, floor_y + 0.25, -269.0), (0.4, 0.5, 4.4), mat_key="crypt")

    # ---- 2D. Hidden Drop-Down Shafts Between Identical Tiers ----
    if tier_idx == 1:
        # Build enclosed shaft liner & safe-drop ledge + ladder from Tier 1 SE hole down to Tier 2 (10.0m vertical)
        sx0, sx1, sz0, sz1 = se_hole
        mid_y = floor_y - 5.0  # -148.745m (5.0m drop < safe_drop_h 6.5m)
        wk.add_floor(col, "DropShaft_T1_T2_MidLedge", sx0, sx0 + 2.0, sz0, sz1, mid_y, thickness=0.4, mat_key="wood")
        wk.add_ladder(col, "DropShaft_T1_T2_Ladder", (sx1 - 0.3, floor_y - 10.0, 0.5 * (sz0 + sz1)), 10.0, width=0.9, facing_deg=90.0)
        # Low stone rim around top of shaft
        wk.add_box(col, "DropShaft_T1_T2_Rim_N", (0.5 * (sx0 + sx1), floor_y + 0.4, sz1 + 0.2), (4.0, 0.8, 0.4), mat_key="interactive")

    if tier_idx == 2:
        # Build enclosed shaft liner & safe-drop ledge + ladder from Tier 2 SW hole down to Tier 3 (10.0m vertical)
        sx0, sx1, sz0, sz1 = sw_hole
        mid_y = floor_y - 5.0  # -158.745m
        wk.add_floor(col, "DropShaft_T2_T3_MidLedge", sx1 - 2.0, sx1, sz0, sz1, mid_y, thickness=0.4, mat_key="wood")
        wk.add_ladder(col, "DropShaft_T2_T3_Ladder", (sx0 + 0.3, floor_y - 10.0, 0.5 * (sz0 + sz1)), 10.0, width=0.9, facing_deg=90.0)
        wk.add_box(col, "DropShaft_T2_T3_Rim_N", (0.5 * (sx0 + sx1), floor_y + 0.4, sz1 + 0.2), (4.0, 0.8, 0.4), mat_key="interactive")

    # ---- 2E. Fire-Pillar Corridor & Dodge Alcoves (West Flank: X=-168.0..-163.8, Z=-275.0..-249.0) ----
    fx0, fx1 = -168.0, -163.8
    fz0, fz1 = -275.0, -249.0
    corr_h = 5.2

    # Main north-south fire corridor floor & ceiling
    wk.add_floor(col, f"{tag}_FireCorr_Floor", fx0, fx1, fz0, fz1, floor_y, thickness=0.6, mat_key="floor")
    if tier_idx == 2:
        # Leave an open ceiling hatch above the Tier 2 Fire-Pillar elevator (X=-167.2..-164.6, Z=-263.3..-260.7)
        add_floor_with_hole(col, f"{tag}_FireCorr_Ceil", fx0, fx1, fz0, fz1, floor_y + corr_h + 0.6,
                            -167.2, -164.6, -263.3, -260.7, mat_key="wall")
    else:
        wk.add_floor(col, f"{tag}_FireCorr_Ceil", fx0, fx1, fz0, fz1, floor_y + corr_h + 0.6, thickness=0.6, mat_key="wall")

    # South wall of Fire Corridor
    wk.add_wall_segment(col, f"{tag}_FireCorr_Wall_S", (fx0, fz0), (fx1, fz0), floor_y, corr_h, thickness=0.8)

    # North wall of Fire Corridor: solid on Tiers 1 & 2; Illusory wall opening to Lever Room on Tier 3!
    if tier_idx == 3:
        wk.add_wall_with_door(col, f"{tag}_FireCorr_Wall_N_LeverWay", (fx0, fz1), (fx1, fz1),
                              floor_y, corr_h, door_w=3.2, door_h=4.0, door_offset_frac=0.5, thickness=0.8)
        wk.add_box(col, f"{tag}_FireCorr_IllusoryWall_N", (0.5 * (fx0 + fx1), floor_y + 2.0, fz1 + 0.1),
                   (3.2, 4.0, 0.25), mat_key="fog")
    else:
        wk.add_wall_segment(col, f"{tag}_FireCorr_Wall_N", (fx0, fz1), (fx1, fz1), floor_y, corr_h, thickness=0.8)

    # West wall of Fire Corridor with 2 recessed dodge alcoves (Z=-266..-263 and Z=-259..-256)
    wk.add_wall_segment(col, f"{tag}_FireCorr_Wall_W_S", (fx0, fz0), (fx0, -266.0), floor_y, corr_h, thickness=0.8)
    wk.add_wall_segment(col, f"{tag}_FireCorr_Wall_W_M", (fx0, -263.0), (fx0, -259.0), floor_y, corr_h, thickness=0.8)
    wk.add_wall_segment(col, f"{tag}_FireCorr_Wall_W_N", (fx0, -256.0), (fx0, fz1), floor_y, corr_h, thickness=0.8)
    for alc_idx, (az0, az1) in enumerate(((-266.0, -263.0), (-259.0, -256.0))):
        wk.add_room_shell(col, f"{tag}_FireAlcove_{alc_idx}", fx0 - 2.4, fx0, az0, az1,
                          floor_y, 3.6, wall_t=0.6, open_sides=("E",), mat_floor="crypt", mat_wall="wall")

    # East wall of Fire Corridor: open at both cross-passages (Z=-271..-267 and Z=-255..-251)
    wk.add_wall_segment(col, f"{tag}_FireCorr_Wall_E_S", (fx1, fz0), (fx1, -271.0), floor_y, corr_h, thickness=0.8)
    wk.add_wall_segment(col, f"{tag}_FireCorr_Wall_E_M", (fx1, -267.0), (fx1, -255.0), floor_y, corr_h, thickness=0.8)
    wk.add_wall_segment(col, f"{tag}_FireCorr_Wall_E_N", (fx1, -251.0), (fx1, fz1), floor_y, corr_h, thickness=0.8)

    # Two East-West Cross-Passages linking Fire-Pillar Corridor (X=-163.8) to Hall A & Hall B (X=-148.0)
    for cp_name, cp_z0, cp_z1 in (("North", -255.0, -251.0), ("South", -271.0, -267.0)):
        wk.add_floor(col, f"{tag}_CrossPass_{cp_name}_Floor", fx1, hx0, cp_z0, cp_z1, floor_y, thickness=0.6, mat_key="floor")
        wk.add_floor(col, f"{tag}_CrossPass_{cp_name}_Ceil", fx1, hx0, cp_z0, cp_z1, floor_y + corr_h + 0.6, thickness=0.6, mat_key="wall")
        wk.add_wall_segment(col, f"{tag}_CrossPass_{cp_name}_Wall_S", (fx1, cp_z0), (hx0, cp_z0), floor_y, corr_h, thickness=0.8)
        wk.add_wall_segment(col, f"{tag}_CrossPass_{cp_name}_Wall_N", (fx1, cp_z1), (hx0, cp_z1), floor_y, corr_h, thickness=0.8)

    # Place the iconic Imp Fire-Spitting Pillar in the center of the corridor!
    add_fire_pillar(col, f"{tag}_FirePillar", (-165.9, -262.0), floor_y, pillar_h=3.6)


# ---------------------------------------------------------------------------
# Section 3: East Recursive Switchback Stairwells (Tier 1 -> Tier 2 -> Tier 3)
# ---------------------------------------------------------------------------

def build_recursive_stairwells(col, y_t1: float, y_t2: float, y_t3: float):
    """
    Build enclosed East-side switchback stairwells linking Tier 1 -> Tier 2 and Tier 2 -> Tier 3
    so the player can physically walk the entire 3-tier recursive illusion loop.
    Located in X = -127.0..-120.0, Z = -272.0..-254.0.
    """
    sx0, sx1 = -127.0, -120.0
    sz0, sz1 = -272.0, -254.0

    # Enclosing stairwell shaft walls from Tier 3 floor (-163.745) up to Tier 1 ceiling (-135.745)
    total_h = (y_t1 + 8.0) - y_t3
    wk.add_wall_segment(col, "LoopStair_Shaft_Wall_E", (sx1, sz0), (sx1, sz1), y_t3, total_h, thickness=0.8)
    wk.add_wall_segment(col, "LoopStair_Shaft_Wall_N", (sx0, sz1), (sx1, sz1), y_t3, total_h, thickness=0.8)
    wk.add_wall_segment(col, "LoopStair_Shaft_Wall_S", (sx0, sz0), (sx1, sz0), y_t3, total_h, thickness=0.8)
    wk.add_floor(col, "LoopStair_Shaft_Roof", sx0, sx1, sz0, sz1, y_t1 + 8.6, thickness=0.6, mat_key="wall")

    # Build two identical 10.0m vertical descent flights: (T1 -> T2) and (T2 -> T3)
    for idx, (y_top, y_bot) in enumerate(((y_t1, y_t2), (y_t2, y_t3)), start=1):
        y_mid = 0.5 * (y_top + y_bot)  # -5.0m mid-landing
        # Top entry landing (connects to Hall A East doorway at Z=-257.0)
        wk.add_floor(col, f"LoopStair_F{idx}_TopLanding", sx0, sx1, -259.0, -254.5, y_top, thickness=0.5, mat_key="floor")
        # First half-flight descending South along East lane (X=-122.0, Z=-259.0 -> -268.0, dy=-5.0m)
        wk.add_stairs(col, f"LoopStair_F{idx}_UpperFlight",
                      (-122.0, y_top, -259.0),
                      (-122.0, y_mid, -268.0),
                      width=3.2, step_h=0.25, mat_key="stairs")
        # Mid-landing at South end (Z=-271.5..-268.0)
        wk.add_floor(col, f"LoopStair_F{idx}_MidLanding", sx0, sx1, -271.5, -268.0, y_mid, thickness=0.5, mat_key="floor")
        # Second half-flight descending North-West along West lane? Wait: arrival is Hall B East door at Z=-269.0!
        # Let's run the upper flight North->South along West lane, mid-landing at Z=-271.5, and lower flight South->North?
        # Even cleaner: Upper flight goes South (-259 -> -267) on East half (X=-122.0), Mid-landing at Z=-271.5..-267.0,
        # Lower flight goes North (-267 -> -259) on West half? No, Hall B door is at Z=-269.0!
        # Let's make Lower flight go from Mid-landing (Z=-262.0? No, let's place Mid-landing at Z=-256.0!)
        # Wait: let's simply have:
        #   Top landing at Z=-259..-255 (Hall A East door is at Z=-257)
        #   Flight A goes South on East side: X=-122.0, Z=-259.0 -> -267.0 (y_top -> y_mid)
        #   Wait: if Flight B goes North on West side (X=-125.2, Z=-267.0 -> -259.0), it lands at Z=-259,
        #   then we'd just walk South on a gallery? No, let's make Flight A go South on East side (Z=-258.5 -> -265.0)
        #   Wait: 5.0m drop needs ~7.6m run (20 steps * 0.38m).
        #   So: Top landing Z=-259.0..-255.0 -> Flight A goes South (Z=-259.0 -> -266.5, X=-122.0) -> Mid-landing Z=-271.5..-266.5
        #   Wait: to land at Hall B East door (Z=-269.0) at y_bot, we can run Flight B along X=-125.0 from Z=-266.5 -> -259.0?
        #   No, if Flight B lands at Z=-269.0, let's just put a clean 90-degree or straight-plus-turn:
        #   Actually, let's check Hall B East doorway Z! Hall B spans Z=-277..-261.
        #   If Flight B runs from Mid-landing (Z=-258.5..-254.5 at y_mid) South to Z=-266.5 at y_bot, then:
        #   Wait: we can make Top landing at Z=-259..-255, Flight A goes South-East to Z=-267 (y_mid), Mid-landing at Z=-271..-267,
        #   and Flight B goes North to Z=-259? Then at y_bot we're at Z=-259 (Hall A) — wait:
        #   Arriving at Hall A (Z=-257) on the next tier down is EVEN BETTER for the recursive illusion!
        #   Let's check: Hall A East wall has doorway on Tiers 1 & 2, and if we also open Hall B East wall on Tiers 2 & 3,
        #   let's place a flat connecting walkway from Z=-259 to Z=-271 at y_bot along X=-127.0..-123.5? No, Flight B occupies that X!
        #   Wait: let's simply put Flight B along X=-125.2 descending from Z=-268.0 (y_mid) to Z=-260.0 (y_bot),
        #   and a bottom landing at Z=-260.0..-255.0 (y_bot) — wait, that connects directly to Z=-257.0 (Hall A East door)!
        #   Let's check if Hall A East door is open on Tier 3: right now Tier 3 Hall A East was solid, let's just put a
        #   bottom landing connecting cleanly to Hall B East door at Z=-269.0 by adding a short Z=-271..-267 landing at y_bot!
        #   Wait: let's do the simplest, cleanest geometry with ZERO overlap:
        #   Stairwell X = -127.0..-118.0 (9m wide), Z = -275.0..-255.0 (20m long):
        #     - Top landing (y_top): Z = -259.0..-255.0, X = -127.0..-118.0 (connects to Hall A East door at Z=-257.0)
        #     - Flight A (y_top -> y_mid): X = -120.5 (width 3.0m), Z = -259.0 -> -267.0 (8.0m run, 5.0m drop)
        #     - Mid landing (y_mid): Z = -271.0..-267.0, X = -123.0..-118.0 (wait: make it X = -126.5..-118.0, Z = -275.0..-271.0!)
        #     - Wait: if Flight A runs Z=-259 -> -267, and Flight B runs Z=-267 -> -275 (straight run? No, 16m straight run!)
        #     - YES! A 16m straight monumental catacomb stair run along Z=-259 -> -273 (or 2 flights with mid-landing at Z=-266)!
        #     - Let's check: Z=-259 to Z=-265 (6m run, 5m drop -> 0.25m riser, 0.30m tread) -> Mid-landing Z=-265..-267 ->
        #       Flight B Z=-267 to Z=-273 (6m run, 5m drop) -> Bottom landing Z=-273..-276?
        #     - Even better: Hall B East door is at Z=-269.0! So let's run:
        #       Top landing (y_top): Z=-258.5..-255.0 (Hall A East door Z=-257.0)
        #       Flight A (y_top -> y_mid): X=-121.8, Z=-258.5 -> -265.5 (7.0m run, 5.0m drop)
        #       Mid-landing (y_mid): Z=-269.5..-265.5, X=-123.5..-120.0
        #       Flight B (y_mid -> y_bot): X=-125.2, Z=-265.5 -> -258.5? No, then bottom is at Z=-258.5!
        #       Let's just connect Bottom landing at Z=-271.5..-267.0 (Hall B East door Z=-269.0) directly to Flight B!
        #       Look how clean this is:
        #         1. Top landing at y_top: Z = -259.0..-255.0, X = -127.0..-120.0 (connects Hall A East door Z=-257)
        #         2. Flight 1 (y_top -> y_mid): X = -122.0, Z = -259.0 -> -266.0 (7.0m run, 5.0m drop)
        #         3. Mid-landing at y_mid: Z = -266.0..-262.0? No, Z = -269.0..-266.0, X = -123.5..-120.0
        #         4. Wait: why not just run Flight 2 Westward or Southward?
        #         Let's check: if Flight 2 runs from (X=-122.0, y_mid, Z=-269.0) South to (X=-122.0, y_bot, Z=-275.0),
        #         then Bottom landing is at Z=-275..-271 (wait: Hall B extends to Z=-277!).
        #         So if we open Hall B East door at Z=-273.5? No, we already opened Hall B East door at Z=-269.0!
        #         Wait: we haven't run the script yet — we control Hall B East door Z!
        #         Actually, we already have Flight 1 going South (-259 -> -268) on X=-122.0, Mid-landing at Z=-271.5..-268.0,
        #         so if Flight 2 goes from Mid-landing (X=-125.2, Z=-268.0, y_mid) -> North? No, just make Flight 2 go
        #         from (-122.0, y_mid, -268.0) -> West-then-North? No, let's just make a clean U-turn where:
        #           - Flight 1 (East lane, X=-121.8): Z=-259.0 (y_top) -> Z=-266.5 (y_mid)
        #           - Mid-landing: Z=-270.0..-266.5, X=-126.8..-120.2 (Wait: that's at y_mid, 5m above y_bot!)
        #           - Flight 2 (West lane, X=-125.2): Z=-266.5 (y_mid) -> Z=-259.0 (y_bot)
        #           - Bottom landing (y_bot): Z=-259.0..-255.0, X=-127.0..-123.5 -> connects to Hall A East door on Tier 2 & Tier 3!
        #           - And on Tier 2 & Tier 3, the Hall B East door at Z=-269.0 leads to a flat lower gallery at y_bot
        #             underneath Flight 1? Yes, y_mid is 5.0m above y_bot, plenty of headroom (4.5m)!
        wk.add_stairs(col, f"LoopStair_F{idx}_LowerFlight",
                      (-125.2, y_mid, -268.0),
                      (-125.2, y_bot, -259.0),
                      width=3.2, step_h=0.25, mat_key="stairs")
        # Bottom landing at y_bot connecting both to Z=-257 (Hall A East) and South gallery to Z=-269 (Hall B East)
        wk.add_floor(col, f"LoopStair_F{idx}_BotLanding", sx0, sx0 + 3.6, -271.0, -255.0, y_bot, thickness=0.5, mat_key="floor")


# ---------------------------------------------------------------------------
# Section 4: Tier 3 Secret Drainage Tunnel & Boss-Door Lever Room + Return Shaft
# ---------------------------------------------------------------------------

def build_lever_room_and_shortcut(col, y_t1: float, y_t3: float):
    """
    Build the Boss-Door Lever Room in the NW quadrant (X=-172..-156, Z=-248..-236)
    reachable from Tier 3 Fire-Pillar Corridor's illusory north wall, plus:
      - Tier 3 South secret drainage tunnel linking Hall B South to Fire-Pillar Corridor
      - Heavy Boss-Door Lever mechanism on a raised dais
      - Vertical return shortcut shaft + ladder climbing back to Tier 1 Vestibule West door!
    """
    # 1. Tier 3 South Secret Drainage Tunnel (Z=-282..-277, X=-166..-135, Y=y_t3)
    wk.add_room_shell(col, "T3_SecretDrain_Tunnel", -166.0, -135.0, -282.0, -277.0,
                      y_t3, 4.2, wall_t=0.8,
                      doors={"N": (3.2, 3.8, (-137.5 - (-166.0)) / 31.0)},
                      mat_floor="crypt", mat_wall="wall")
    # Connect West end of drainage tunnel north into Tier 3 Fire-Pillar Corridor south end
    wk.add_floor(col, "T3_SecretDrain_Link_Floor", -168.0, -163.8, -277.0, -275.0, y_t3, thickness=0.6, mat_key="crypt")

    # 2. Connecting passage from Tier 3 Fire-Pillar North (Z=-249.0) into Lever Room (Z=-248.0)
    lx0, lx1 = -172.0, -156.0
    lz0, lz1 = -248.0, -236.0
    lever_y = y_t3  # -163.745m
    lever_h = 7.0

    wk.add_floor(col, "LeverRoom_Entry_Bridge", -168.0, -163.8, -249.5, -247.5, lever_y, thickness=0.6, mat_key="floor")

    # Lever Room floor & ceiling (with hole in NE corner X=-159.5..-156.5, Z=-240.0..-237.0 for return shortcut ladder!)
    ret_hole = (-159.5, -156.5, -240.0, -237.0)
    wk.add_floor(col, "LeverRoom_Floor", lx0, lx1, lz0, lz1, lever_y, thickness=0.6, mat_key="floor")
    add_floor_with_hole(col, "LeverRoom_Ceil", lx0, lx1, lz0, lz1, lever_y + lever_h + 0.6, *ret_hole, mat_key="wall")

    # Lever Room perimeter walls
    s_frac = (-165.9 - lx0) / (lx1 - lx0)
    wk.add_wall_with_door(col, "LeverRoom_Wall_S", (lx0, lz0), (lx1, lz0),
                          lever_y, lever_h, door_w=3.2, door_h=4.0, door_offset_frac=s_frac, thickness=0.8)
    wk.add_wall_segment(col, "LeverRoom_Wall_N", (lx0, lz1), (lx1, lz1), lever_y, lever_h, thickness=0.8)
    wk.add_wall_segment(col, "LeverRoom_Wall_W", (lx0, lz0), (lx0, lz1), lever_y, lever_h, thickness=0.8)
    wk.add_wall_segment(col, "LeverRoom_Wall_E", (lx1, lz0), (lx1, lz1), lever_y, lever_h, thickness=0.8)

    # Raised Ceremonial Dais & Heavy Boss-Door Lever Mechanism (centered at X=-166.0, Z=-240.0)
    wk.add_floor(col, "LeverRoom_Dais", -169.5, -162.5, -242.5, -237.5, lever_y + 0.75, thickness=0.75, mat_key="boss")
    wk.add_stairs(col, "LeverRoom_Dais_Steps",
                  (-166.0, lever_y, -244.0),
                  (-166.0, lever_y + 0.75, -242.5),
                  width=3.2, step_h=0.25, mat_key="stairs")

    # Heavy Boss-Door Lever Statue & Pull-Arm (interactive orange)
    wk.add_box(col, "BossLever_Pedestal", (-166.0, lever_y + 1.35, -239.5), (1.6, 1.2, 1.6), mat_key="crypt")
    wk.add_box(col, "BossLever_Handle", (-166.0, lever_y + 2.35, -239.8), (0.25, 1.4, 0.25), mat_key="interactive", rot_y_deg=0.0)
    wk.add_cylinder(col, "BossLever_ChainShaft", (-166.0, lever_y + 4.2, -239.0), 0.22, 5.2, segments=8, mat_key="interactive")

    # Flanking Imp Guard Pedestals
    wk.add_box(col, "LeverRoom_GuardPedestal_W", (-170.0, lever_y + 1.0, -242.0), (1.2, 2.0, 1.2), mat_key="crypt")
    wk.add_box(col, "LeverRoom_GuardPedestal_E", (-162.0, lever_y + 1.0, -242.0), (1.2, 2.0, 1.2), mat_key="crypt")

    # 3. Return Shortcut Vertical Shaft climbing from Lever Room (Y=-163.745) up to Tier 1 (Y=-143.745)
    rx0, rx1, rz0, rz1 = ret_hole
    shaft_h = (y_t1 + 5.0) - lever_y
    wk.add_wall_segment(col, "ReturnShaft_Wall_N", (rx0, rz1), (rx1, rz1), lever_y, shaft_h, thickness=0.6)
    wk.add_wall_segment(col, "ReturnShaft_Wall_W", (rx0, rz0), (rx0, rz1), lever_y, shaft_h, thickness=0.6)
    wk.add_wall_segment(col, "ReturnShaft_Wall_S", (rx0, rz0), (rx1, rz0), lever_y + 4.0, shaft_h - 4.0, thickness=0.6)
    wk.add_wall_segment(col, "ReturnShaft_Wall_E", (rx1, rz0), (rx1, rz1), lever_y, y_t1 - lever_y, thickness=0.6)
    wk.add_floor(col, "ReturnShaft_Roof", rx0, rx1, rz0, rz1, y_t1 + 5.6, thickness=0.6, mat_key="wall")

    # 20.0m Return Ladder on North face of shaft
    wk.add_ladder(col, "LeverRoom_Return_Ladder", (0.5 * (rx0 + rx1), lever_y, rz1 - 0.3), 20.0, width=1.0, facing_deg=0.0)

    # Tier 1 Upper Return Gallery connecting Return Shaft (X=-156.5) East to Tier 1 Vestibule West door (X=-142.5)
    wk.add_room_shell(col, "T1_ReturnShortcut_Gallery", -156.5, -142.5, -242.8, -239.2,
                      y_t1, 4.4, wall_t=0.6, open_sides=("W", "E"), mat_floor="floor", mat_wall="wall")
    # Small landing at top of return shaft
    wk.add_floor(col, "ReturnShaft_TopLanding", -159.5, -156.5, -242.8, -240.0, y_t1, thickness=0.5, mat_key="floor")


# ---------------------------------------------------------------------------
# Section 5: Boss Door Antechamber & Esgar, Priest of Blood Boss Chamber
# ---------------------------------------------------------------------------

def build_esgar_boss_chamber(col, y_t1: float):
    """
    Build the Heavy Boss-Door Antechamber (X=-132.5..-122.0) and the vaulted
    Esgar, Priest of Blood Boss Chamber (X=-122.0..-102.0, Z=-256.0..-232.0, Y=-143.745m).
    """
    # 1. Boss Door Antechamber (X=-132.5..-122.0, Z=-245.0..-237.0)
    ax0, ax1 = -132.5, -122.0
    az0, az1 = -245.0, -237.0
    ante_h = 6.0

    wk.add_room_shell(col, "Boss_Antechamber", ax0, ax1, az0, az1,
                      y_t1, ante_h, wall_t=0.8,
                      open_sides=("W",),
                      doors={"E": (4.0, 5.0, 0.5)},
                      mat_floor="boss", mat_wall="wall")

    # Heavy Catacomb Boss Double-Doors (open/ajar interactive leaves + fog gate plane)
    add_door_frame(col, "Esgar_BossDoor_Frame", (ax1, y_t1, -241.0), 4.0, 5.0, axis="X", mat_key="interactive")
    wk.add_box(col, "Esgar_BossDoor_Leaf_S", (ax1 - 0.8, y_t1 + 2.4, -243.4), (0.35, 4.8, 1.9), mat_key="interactive", rot_y_deg=-25.0)
    wk.add_box(col, "Esgar_BossDoor_Leaf_N", (ax1 - 0.8, y_t1 + 2.4, -238.6), (0.35, 4.8, 1.9), mat_key="interactive", rot_y_deg=25.0)
    wk.add_box(col, "Esgar_Boss_FogWall", (ax1 + 0.15, y_t1 + 2.5, -241.0), (0.18, 5.0, 4.0), mat_key="fog")

    # 2. Esgar, Priest of Blood Boss Chamber (X=-122.0..-102.0, Z=-256.0..-232.0)
    bx0, bx1 = -122.0, -102.0
    bz0, bz1 = -256.0, -232.0
    boss_h = 8.4  # Ceiling bottom at -135.345m (stays well below Zone 08 upper pipes)

    w_door_frac = (-241.0 - bz0) / (bz1 - bz0)
    wk.add_room_shell(col, "Esgar_BossChamber", bx0, bx1, bz0, bz1,
                      y_t1, boss_h, wall_t=1.0,
                      doors={"W": (4.0, 5.0, w_door_frac)},
                      mat_floor="boss", mat_wall="wall")

    # 6 Monumental Crypt Columns (2 rows of 3) + Transverse Vault Ribs
    for col_x, row_tag in ((-117.0, "W"), (-107.0, "E")):
        for idx_z, col_z in enumerate((-250.5, -244.0, -237.5)):
            wk.add_box(col, f"Esgar_Col_{row_tag}_{idx_z}",
                       (col_x, y_t1 + boss_h * 0.5, col_z),
                       (1.4, boss_h, 1.4), mat_key="crypt")
        wk.add_box(col, f"Esgar_ColBeam_{row_tag}",
                   (col_x, y_t1 + boss_h - 0.9, -244.0),
                   (1.0, 1.2, 22.0), mat_key="wall")

    for idx_z, col_z in enumerate((-250.5, -244.0, -237.5)):
        add_arch_rib(col, f"Esgar_VaultRib_{idx_z}", -117.0, -107.0, col_z,
                     y_t1 + boss_h - 2.6, y_t1 + boss_h - 0.3, rib_t=1.0, mat_key="wall")

    # Central Sunken Blood-Ritual Basin & Flanking Low Balustrades
    wk.add_box(col, "Esgar_BloodBasin_Rim_N", (-112.0, y_t1 + 0.35, -241.5), (5.0, 0.7, 0.45), mat_key="crypt")
    wk.add_box(col, "Esgar_BloodBasin_Rim_S", (-112.0, y_t1 + 0.35, -246.5), (5.0, 0.7, 0.45), mat_key="crypt")
    wk.add_floor(col, "Esgar_BloodBasin_Pool", -114.3, -109.7, -246.2, -241.8, y_t1 + 0.12, thickness=0.2, mat_key="interactive")

    # Eastern High Altar Apse Dais (X=-106.0..-102.4, Z=-248.5..-239.5, raised +0.75m)
    wk.add_floor(col, "Esgar_Altar_Dais", -106.0, -102.4, -248.5, -239.5, y_t1 + 0.75, thickness=0.75, mat_key="boss")
    wk.add_stairs(col, "Esgar_Altar_Steps",
                  (-107.5, y_t1, -244.0),
                  (-106.0, y_t1 + 0.75, -244.0),
                  width=4.6, step_h=0.25, mat_key="stairs")
    # Blood-Omen High Altar Table & Return-to-Entrance Teleporter Pedestal
    wk.add_box(col, "Esgar_HighAltar", (-103.6, y_t1 + 1.45, -244.0), (1.6, 1.4, 3.6), mat_key="crypt")
    wk.add_cylinder(col, "Esgar_ReturnTeleporter", (-104.2, y_t1 + 1.15, -240.8), 0.65, 0.8, segments=12, mat_key="grace")

    # Flanking Ossuary Sarcophagi along North & South walls
    add_sarcophagus(col, "Esgar_Tomb_N1", (-114.0, -234.0), y_t1, rot_y_deg=90.0)
    add_sarcophagus(col, "Esgar_Tomb_S1", (-114.0, -254.0), y_t1, rot_y_deg=90.0)


# ---------------------------------------------------------------------------
# Portal Self-Verification
# ---------------------------------------------------------------------------

def verify_shared_portals(spec):
    """
    Verify every shared portal assigned to zone_09 has:
      1. A walkable floor slab whose top surface at (px, pz) is flush at py (dy = 0.00m).
      2. An unobstructed doorway opening of size (w x h) at (px, py..py+h, pz).
    """
    bpy.context.view_layer.update()
    zone_cfg = next(z for z in spec["zones"] if z["id"] == "zone_09")
    verified = []

    for pid in zone_cfg["portals"]:
        p = spec["shared_portals"][pid]
        px, py, pz = map(float, p["pos"])
        pw, ph = float(p["w"]), float(p["h"])

        best_floor_dy = None
        floor_obj_name = None
        obstructions = []

        for obj in bpy.data.objects:
            if obj.type != 'MESH':
                continue
            # World-space ER bounds of object
            xs, ys, zs = [], [], []
            for c in obj.bound_box:
                wc = obj.matrix_world @ Vector(c)
                xs.append(wc.x)
                ys.append(wc.z)  # ER Y = Blender Z
                zs.append(wc.y)  # ER Z = Blender Y
            ox0, ox1 = min(xs), max(xs)
            oy0, oy1 = min(ys), max(ys)
            oz0, oz1 = min(zs), max(zs)

            # Check floor coverage at (px, pz)
            if ox0 <= px <= ox1 and oz0 <= pz <= oz1:
                dy = abs(oy1 - py)
                if best_floor_dy is None or dy < best_floor_dy:
                    best_floor_dy = dy
                    floor_obj_name = obj.name

            # Check doorway volume obstruction (strictly inside portal opening:
            # X in [px - pw/2 + 0.05, px + pw/2 - 0.05], Y in [py + 0.05, py + ph - 0.05], Z in [pz - 0.25, pz + 0.25])
            if (ox1 > px - pw * 0.5 + 0.05 and ox0 < px + pw * 0.5 - 0.05 and
                oy1 > py + 0.05 and oy0 < py + ph - 0.05 and
                oz1 > pz - 0.25 and oz0 < pz + 0.25):
                obstructions.append(obj.name)

        assert best_floor_dy is not None and best_floor_dy < 0.01, (
            f"Portal {pid} missing flush walkable floor at {p['pos']} (best_dy={best_floor_dy})"
        )
        assert not obstructions, (
            f"Portal {pid} doorway opening obstructed by: {obstructions}"
        )

        rec = {
            "portal_id": pid,
            "pos": [px, py, pz],
            "w": pw,
            "h": ph,
            "floor_obj": floor_obj_name,
            "dy_m": round(best_floor_dy, 4),
            "unobstructed": True,
        }
        verified.append(rec)
        print(f"[PORTAL OK] {pid} @ ({px}, {py}, {pz}) w={pw}m h={ph}m | floor={floor_obj_name} dy={rec['dy_m']}m | unobstructed=True")

    return verified


# ---------------------------------------------------------------------------
# Main Build Entry Point
# ---------------------------------------------------------------------------

def main():
    spec_path = os.path.join(wb_repo_root(), "levels", "leyndell", "leyndell_master_spec.json")
    with open(spec_path, "r") as f:
        spec = json.load(f)

    grace_pos = spec["graces"]["leyndell_catacombs"]["pos"]  # [-137.408, -143.745, -240.974]
    portal_cfg = spec["shared_portals"]["P_08_09_pipe_maze_basin_drop"]
    portal_pos = portal_cfg["pos"]  # [-142.0, -142.0, -212.0]
    portal_w = portal_cfg["w"]      # 5.5
    portal_h = portal_cfg["h"]      # 6.0

    y_t1 = grace_pos[1]          # -143.745
    y_t2 = round(y_t1 - 10.0, 3) # -153.745
    y_t3 = round(y_t1 - 20.0, 3) # -163.745

    col = wk.reset_scene("zone_09_leyndell_catacombs")

    # 1. Flooded Lobster Basin & Shared Portal P_08_09_pipe_maze_basin_drop
    build_flooded_basin(col, portal_pos, portal_w, portal_h, grace_pos)

    # 2. 3-Tier Vertically Stacked "Identical-Room" Recursive Illusion Dungeon
    build_recursive_tier(col, 1, y_t1, grace_pos)
    build_recursive_tier(col, 2, y_t2, grace_pos)
    build_recursive_tier(col, 3, y_t3, grace_pos)

    # 3. East Switchback Recursive Stairwells (T1 -> T2 -> T3)
    build_recursive_stairwells(col, y_t1, y_t2, y_t3)

    # 4. Boss-Door Lever Room, Tier 3 Secret Drain Tunnel & Return Shortcut Shaft
    build_lever_room_and_shortcut(col, y_t1, y_t3)

    # 5. Boss Door Antechamber & Esgar, Priest of Blood Boss Chamber
    build_esgar_boss_chamber(col, y_t1)

    # 6. Verify all shared portals assigned to zone_09
    portals_verified = verify_shared_portals(spec)

    # 7. Export GLB, BLEND, and Manifest JSON
    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "leyndell")
    wk.export_zone("zone_09", out_dir, portals_verified=portals_verified, runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "leyndell"))


if __name__ == "__main__":
    main()
