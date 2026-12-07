"""
Zone 02 Whitebox Builder (v2 Spec) for Stormveil Castle (m10_00_00_00):
  1. Stormveil Main Gatehouse (X=-108..-90, Z=22..29.5, Y=21.54..49.5)
     + Main Gate Exterior Terrace & Grace (-93.97, 21.54, 19.71)
     + P_01_02_main_gate_terrace (-94.0, 21.5, 19.7) & P_02_07_main_gate_inner (-115.0, 22.0, 32.0)
  2. Gostoc's Gatehouse Side Room (X=-116..-102, Z=10..22, Y=21.54, H=6.0)
     - Disconnected from Gateside Chamber (solid North wall, no interior stairwell)
     - Opens East to Main Gate terrace and West (broken wall hole) to western cliffside detour
  3. Gateside Chamber Grace Room (-120.63, 30.04, 12.37) at 1F SE (inner/upper side of Main Gate)
     - Open North/NW doorway at P_02_07_gateside_to_avenue (-120.6, 30.04, 24.0)
     - South outer courtyard terrace with vertical climbable ladder (`interactive` orange)
       ascending toward the 2F east ramparts
  4. Western Outer Ruined Wall & Cliffside Catwalk Detour (narrow ledges & wooden plank bridges)
     + dark cliff massing down to Y=-10
  5. Stormveil Cliffside Terrace (-197.77, 30.52, -19.06) + Cliffside Grace & P_02_03_cliffside_grace

Run with:
  $HOME/tools/blender --background --python scripts/build_zone_02.py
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


def build_main_gatehouse(col):
    """
    1. Massive Stormveil Main Gatehouse:
       - Footprint: X=-108..-90, Z=22.0..29.5, base Y=21.54, towering ~28m tall to Y=49.5
       - Positioned north of Z=22.0 so Stormveil Main Gate Grace (-93.97, 21.54, 19.71)
         and P_01_02_main_gate_terrace (-94.0, 21.5, 19.7) sit cleanly on the open terrace.
       - Flanking twin defensive bastions, battlements, buttresses, gothic spires
       - Grand portcullis archway (8.0m W x 12.0m H) with raised orange `interactive` portcullis
       - Inner gate court & sloped approach leading flush to P_02_07_main_gate_inner (-115.0, 22.0, 32.0)
    """
    base_y = 21.54
    top_y = 49.5
    total_h = top_y - base_y  # 27.96m
    arch_w = 8.0
    arch_h = 12.0
    arch_top = base_y + arch_h  # 33.54
    gate_z0 = 22.0
    gate_z1 = 29.5
    gate_zc = 0.5 * (gate_z0 + gate_z1)  # 25.75
    gate_d = gate_z1 - gate_z0           # 7.5m

    # Main Gate exterior terrace (meets P_01_02_main_gate_terrace at (-94.0, 21.5, 19.7) & Grace at (-93.97, 21.54, 19.71))
    wb.add_floor(col, "MainGate_Terrace_Floor", -102.5, -86.0, 11.0, 22.5, base_y, thickness=0.8, mat_key="floor")
    wb.add_battlement_parapet(col, "MainGate_Terrace_Parapet_S", (-102.0, 11.2), (-86.5, 11.2), base_y,
                              wall_h=1.1, merlon_h=0.8, thickness=0.7)

    # Stormveil Main Gate Grace marker (-93.97, 21.54, 19.71)
    wb.add_grace_marker(col, "main_gate", (-93.97, 21.54, 19.71))

    # Gatehouse passage & inner court floor (X=-108..-90, Z=21.5..37.0, top_y=21.54)
    wb.add_floor(col, "Gatehouse_Passage_Floor", -108.5, -90.0, 21.5, 37.0, base_y, thickness=0.8, mat_key="floor")

    # --- East Defensive Bastion (X=-95..-90, Z=22.0..29.5, Y=21.54..49.5) ---
    wb.add_box(col, "Gatehouse_Bastion_East",
               (-92.5, base_y + total_h * 0.5, gate_zc),
               (5.0, total_h, gate_d), mat_key="wall")
    wb.add_box(col, "Gatehouse_Bastion_East_Buttress_S",
               (-90.2, base_y + total_h * 0.45, gate_z0 + 0.4),
               (2.2, total_h * 0.9, 2.0), mat_key="wall")
    wb.add_box(col, "Gatehouse_Bastion_East_Buttress_N",
               (-90.2, base_y + total_h * 0.45, gate_z1 - 0.4),
               (2.2, total_h * 0.9, 2.0), mat_key="wall")
    wb.add_floor(col, "Gatehouse_Bastion_East_Roof", -95.0, -90.0, gate_z0, gate_z1, top_y, thickness=0.6, mat_key="roof_walk")
    wb.add_battlement_parapet(col, "Gatehouse_East_Batt_E", (-90.3, gate_z0), (-90.3, gate_z1), top_y, wall_h=1.3, merlon_h=1.0, thickness=0.7)
    wb.add_battlement_parapet(col, "Gatehouse_East_Batt_S", (-95.0, gate_z0 + 0.3), (-90.0, gate_z0 + 0.3), top_y, wall_h=1.3, merlon_h=1.0, thickness=0.7)
    wb.add_battlement_parapet(col, "Gatehouse_East_Batt_N", (-95.0, gate_z1 - 0.3), (-90.0, gate_z1 - 0.3), top_y, wall_h=1.3, merlon_h=1.0, thickness=0.7)

    # --- West Defensive Bastion (X=-108..-103, Z=22.0..29.5, Y=21.54..49.5) ---
    # Completely north of Gostoc's Side Room (Z=10..22) and east of the inner ramp (X <= -108).
    wb.add_box(col, "Gatehouse_Bastion_West",
               (-105.5, base_y + total_h * 0.5, gate_zc),
               (5.0, total_h, gate_d), mat_key="wall")
    wb.add_box(col, "Gatehouse_Bastion_West_Buttress_N",
               (-107.8, base_y + total_h * 0.45, gate_z1 - 0.4),
               (2.2, total_h * 0.9, 2.0), mat_key="wall")
    wb.add_box(col, "Gatehouse_Bastion_West_Buttress_S",
               (-107.8, base_y + total_h * 0.45, gate_z0 + 0.4),
               (2.2, total_h * 0.9, 2.0), mat_key="wall")
    wb.add_floor(col, "Gatehouse_Bastion_West_Roof", -108.0, -103.0, gate_z0, gate_z1, top_y, thickness=0.6, mat_key="roof_walk")
    wb.add_battlement_parapet(col, "Gatehouse_West_Batt_W", (-107.7, gate_z0), (-107.7, gate_z1), top_y, wall_h=1.3, merlon_h=1.0, thickness=0.7)
    wb.add_battlement_parapet(col, "Gatehouse_West_Batt_S", (-108.0, gate_z0 + 0.3), (-103.0, gate_z0 + 0.3), top_y, wall_h=1.3, merlon_h=1.0, thickness=0.7)
    wb.add_battlement_parapet(col, "Gatehouse_West_Batt_N", (-108.0, gate_z1 - 0.3), (-103.0, gate_z1 - 0.3), top_y, wall_h=1.3, merlon_h=1.0, thickness=0.7)

    # --- Central Gatehouse Bridge Massing Above Grand Archway (X=-103..-95, Z=22.0..29.5, Y=33.54..47.5) ---
    bridge_top = 47.5
    bridge_h = bridge_top - arch_top  # 13.96m
    wb.add_box(col, "Gatehouse_Arch_UpperMass",
               (-99.0, arch_top + bridge_h * 0.5, gate_zc),
               (arch_w, bridge_h, gate_d), mat_key="wall")
    for z_face, tag in ((gate_z0 + 0.6, "S"), (gate_z1 - 0.6, "N")):
        wb.add_box(col, f"Gatehouse_Arch_Corbel_L_{tag}", (-102.3, arch_top - 0.9, z_face), (1.5, 1.8, 1.2), mat_key="wall")
        wb.add_box(col, f"Gatehouse_Arch_Corbel_R_{tag}", (-95.7, arch_top - 0.9, z_face), (1.5, 1.8, 1.2), mat_key="wall")
    wb.add_floor(col, "Gatehouse_Center_Roof", -103.0, -95.0, gate_z0, gate_z1, bridge_top, thickness=0.6, mat_key="roof_walk")
    wb.add_battlement_parapet(col, "Gatehouse_Center_Batt_S", (-103.0, gate_z0 + 0.4), (-95.0, gate_z0 + 0.4), bridge_top, wall_h=1.2, merlon_h=0.9, thickness=0.7)
    wb.add_battlement_parapet(col, "Gatehouse_Center_Batt_N", (-103.0, gate_z1 - 0.4), (-95.0, gate_z1 - 0.4), bridge_top, wall_h=1.2, merlon_h=0.9, thickness=0.7)

    # Decorative gothic spire caps on twin bastions
    wb.add_pitched_roof(col, "Gatehouse_Bastion_East_Spire", (-92.5, top_y, gate_zc), 4.2, 6.2, 4.0, axis="Z", mat_key="roof_deco")
    wb.add_pitched_roof(col, "Gatehouse_Bastion_West_Spire", (-105.5, top_y, gate_zc), 4.2, 6.2, 4.0, axis="Z", mat_key="roof_deco")

    # --- Raised Orange `interactive` Portcullis Gate Bar inside Grand Archway ---
    port_z = gate_zc
    port_bot_y = 29.8
    port_top_y = 33.4
    port_h = port_top_y - port_bot_y
    wb.add_box(col, "Portcullis_BottomBar", (-99.0, port_bot_y + 0.25, port_z), (7.8, 0.5, 0.55), mat_key="interactive")
    wb.add_box(col, "Portcullis_MidBar", (-99.0, port_bot_y + port_h * 0.5, port_z), (7.8, 0.35, 0.45), mat_key="interactive")
    wb.add_box(col, "Portcullis_TopBar", (-99.0, port_top_y - 0.2, port_z), (7.8, 0.4, 0.55), mat_key="interactive")
    for i in range(9):
        bx = -102.5 + i * (7.0 / 8.0)
        wb.add_box(col, f"Portcullis_Bar_{i}", (bx, port_bot_y + port_h * 0.5 - 0.15, port_z),
                   (0.22, port_h + 0.3, 0.25), mat_key="interactive")
    wb.add_box(col, "Portcullis_Guide_W", (-102.85, base_y + arch_h * 0.5, port_z), (0.3, arch_h, 0.6), mat_key="interactive")
    wb.add_box(col, "Portcullis_Guide_E", (-95.15, base_y + arch_h * 0.5, port_z), (0.3, arch_h, 0.6), mat_key="interactive")

    # --- Inner Gatehouse NW Passage leading flush to P_02_07_main_gate_inner (-115.0, 22.0, 32.0) ---
    # Smooth sloped approach west of the West Bastion (X=-108..-113) from Y=21.54 -> 22.0
    wb.add_ramp(col, "Gatehouse_Inner_Approach_Ramp",
                (-107.8, base_y, 33.0), (-113.2, 22.0, 32.0),
                width=7.6, thickness=0.8, mat_key="floor")
    # Level landing pad right at P_02_07_main_gate_inner (-115.0, 22.0, 32.0)
    wb.add_floor(col, "Gatehouse_Inner_Portal_Pad", -119.0, -112.5, 27.5, 36.5, 22.0, thickness=0.8, mat_key="floor")
    # North outer curtain wall flanking the inner court (keeps P_02_07_main_gate_inner completely open)
    wb.add_wall_segment(col, "Gatehouse_Inner_NorthWall", (-112.0, 37.2), (-90.0, 37.2), 21.54, 14.5, thickness=1.4, mat_key="wall")
    wb.add_battlement_parapet(col, "Gatehouse_Inner_NorthBatt", (-112.0, 37.2), (-90.0, 37.2), 36.04, wall_h=1.2, merlon_h=0.9, thickness=1.0)
    wb.add_wall_segment(col, "Gatehouse_Inner_EastWall", (-90.3, 29.5), (-90.3, 37.2), 21.54, 14.5, thickness=1.4, mat_key="wall")


def build_gostoc_side_room(col):
    """
    2. Gostoc's Gatehouse Side Room immediately West of the Main Gate:
       - X=-116..-102, Z=10..22, floor Y=21.54, ceiling H=6.0
       - Doorway on East wall connecting to Main Gate terrace (-94.0, 21.54, 19.71)
       - Iconic broken-wall hole (3.5m W x 4.0m H) on West wall leading outside to
         Summoning Pool & western cliffside detour at (-116, 21.54, 15)
       - CRITICAL v2 TOPOLOGY FIX: North wall is SOLID (completely disconnected from
         Gateside Chamber; no interior stairwell).
    """
    floor_y = 21.54
    ceil_h = 6.0

    # Main shell with ONLY East (Main Gate terrace) and West (broken-wall hole to cliffside) openings
    wb.add_room_shell(
        col, "Gostoc_Room",
        x_min=-116.0, x_max=-102.0,
        z_min=10.0, z_max=22.0,
        floor_y=floor_y, ceiling_h=ceil_h,
        wall_t=0.9,
        doors={
            "E": (3.0, 4.0, 0.42),
            "W": (3.5, 4.0, 0.42),
        },
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )

    # Interior support columns inside Gostoc's room for architectural scale
    wb.add_box(col, "Gostoc_Room_Pillar_SW", (-112.5, floor_y + ceil_h * 0.5, 12.5), (0.9, ceil_h, 0.9), mat_key="wall")
    wb.add_box(col, "Gostoc_Room_Pillar_SE", (-105.5, floor_y + ceil_h * 0.5, 12.5), (0.9, ceil_h, 0.9), mat_key="wall")

    # Jagged broken-masonry rubble around the iconic West wall hole (-116, 21.54, 15)
    wb.add_box(col, "Gostoc_Hole_Rubble_S", (-116.1, floor_y + 0.45, 13.0), (1.2, 0.9, 0.8), mat_key="wall", rot_y_deg=18.0)
    wb.add_box(col, "Gostoc_Hole_Rubble_N", (-116.2, floor_y + 0.55, 17.0), (1.1, 1.1, 0.8), mat_key="wall", rot_y_deg=-22.0)
    wb.add_box(col, "Gostoc_Hole_Rubble_Top", (-116.0, floor_y + 4.15, 15.8), (1.0, 0.6, 1.1), mat_key="wall", rot_y_deg=12.0)
    wb.add_box(col, "Gostoc_Hole_Debris_Out", (-117.6, floor_y + 0.3, 12.5), (1.1, 0.6, 0.9), mat_key="cliff", rot_y_deg=35.0)

    # Exterior apron right outside Gostoc's broken West wall hole + Summoning Pool effigy
    wb.add_floor(col, "SummoningPool_Apron", -121.0, -116.0, 11.0, 19.0, floor_y, thickness=0.7, mat_key="floor")
    wb.add_cylinder(col, "SummoningPool_Effigy", (-118.2, floor_y + 0.9, 17.6), 0.35, 1.8, segments=10, mat_key="interactive")


def build_gateside_chamber(col):
    """
    3. Gateside Chamber Grace Room at 1F SE (-120.63, 30.04, 12.37) — inner/upper side of Main Gate:
       - Completely disconnected from Gostoc's Side Room below (Y=21.54, ~8.5m below).
       - Interior stone chamber (10m x 10m x 5.5m H, floor Y=30.04)
       - Open North/NW vestibule & portal doorway at P_02_07_gateside_to_avenue (-120.6, 30.04, 24.0)
         (4.0m W x 4.5m H) connecting to the Main Gate inner ascending ramp in Zone 07.
       - South outer courtyard terrace (X=-126..-114, Z=-0.5..7.5, Y=30.04) with a vertical climbable
         ladder (`interactive` orange) ascending from Y=30.04 toward the 2F east ramparts (Y=38.5).
       - Grace marker `gateside_chamber` at (-120.63, 30.04, 12.37).
    """
    gx, gy, gz = -120.63, 30.04, 12.37
    x_min, x_max = gx - 5.0, gx + 5.0  # -125.63 .. -115.63
    z_min, z_max = gz - 5.0, gz + 5.0  #    7.37 ..  17.37
    ceil_h = 5.5

    # Gateside Chamber 10m x 10m x 5.5m H with North doorway (to avenue portal) and South doorway (to courtyard)
    wb.add_room_shell(
        col, "Gateside_Chamber",
        x_min=x_min, x_max=x_max,
        z_min=z_min, z_max=z_max,
        floor_y=gy, ceiling_h=ceil_h,
        wall_t=0.9,
        doors={
            "N": (4.0, 4.5, 0.5),
            "S": (3.0, 4.0, 0.5),
        },
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )

    # Battlements around Gateside Chamber roof
    roof_y = gy + ceil_h + 0.6
    wb.add_battlement_parapet(col, "Gateside_Roof_Batt_W", (x_min + 0.3, z_min), (x_min + 0.3, z_max), roof_y, wall_h=1.1, merlon_h=0.8)
    wb.add_battlement_parapet(col, "Gateside_Roof_Batt_E", (x_max - 0.3, z_min), (x_max - 0.3, z_max), roof_y, wall_h=1.1, merlon_h=0.8)

    # Structural stone support piers beneath Gateside Chamber (placed clear of Gostoc's hole & lower cliffside path)
    pier_base_y = 21.5
    pier_h = (gy - 0.6) - pier_base_y  # stops cleanly beneath floor slab
    for px, pz, tag in ((-125.0, 7.6, "SW"), (-116.5, 7.6, "SE"), (-125.0, 17.6, "NW"), (-116.8, 18.4, "NE")):
        wb.add_box(col, f"Gateside_Support_Pier_{tag}",
                   (px, pier_base_y + pier_h * 0.5, pz),
                   (1.4, pier_h, 1.4), mat_key="wall")

    # Grace marker `gateside_chamber` at exact coordinates (-120.63, 30.04, 12.37)
    wb.add_grace_marker(col, "gateside_chamber", (gx, gy, gz))

    # --- North/NW Vestibule & Open Doorway at P_02_07_gateside_to_avenue (-120.6, 30.04, 24.0) ---
    vest_x_min, vest_x_max = -124.6, -116.6  # 8.0m wide, centered at -120.6
    wb.add_floor(col, "Gateside_North_Vestibule_Floor", vest_x_min, vest_x_max, z_max, 26.2, gy, thickness=0.6, mat_key="floor")
    wb.add_wall_segment(col, "Gateside_North_Vestibule_Wall_W", (vest_x_min, z_max), (vest_x_min, 24.0), gy, ceil_h, thickness=0.8, mat_key="wall")
    wb.add_wall_segment(col, "Gateside_North_Vestibule_Wall_E", (vest_x_max, z_max), (vest_x_max, 24.0), gy, ceil_h, thickness=0.8, mat_key="wall")
    # Portal wall at Z=24.0 with open 4.0m W x 4.5m H doorway centered at X=-120.6
    wb.add_wall_with_door(
        col, "P_02_07_Gateside_Avenue_Door",
        (vest_x_min, 24.0), (vest_x_max, 24.0),
        y_bottom=gy, height=ceil_h,
        door_w=4.0, door_h=4.5, door_offset_frac=0.5,
        thickness=0.9, mat_key="wall",
    )
    # Vestibule roof & north parapet
    wb.add_floor(col, "Gateside_North_Vestibule_Roof", vest_x_min, vest_x_max, z_max, 24.4, roof_y, thickness=0.6, mat_key="roof_walk")
    wb.add_battlement_parapet(col, "Gateside_Vestibule_Batt_N", (vest_x_min, 24.1), (vest_x_max, 24.1), roof_y, wall_h=1.1, merlon_h=0.8)
    # Support piers beneath North vestibule (north of Gostoc's room Z=22.0, south of inner passage Z=27.5)
    for px, tag in ((-124.2, "NW"), (-117.0, "NE")):
        wb.add_box(col, f"Gateside_Vestibule_Pier_{tag}",
                   (px, pier_base_y + pier_h * 0.5, 23.8),
                   (1.4, pier_h, 1.4), mat_key="wall")

    # --- South Outer Courtyard Terrace + Vertical Climbable Ladder to 2F East Ramparts ---
    ct_x_min, ct_x_max = -126.0, -114.0
    ct_z_min, ct_z_max = -0.5, z_min  # -0.5 .. 7.37
    wb.add_floor(col, "Gateside_South_Courtyard_Floor", ct_x_min, ct_x_max, ct_z_min, ct_z_max, gy, thickness=0.7, mat_key="floor")
    wb.add_battlement_parapet(col, "Gateside_South_Courtyard_Batt_S", (ct_x_min, ct_z_min + 0.35), (ct_x_max, ct_z_min + 0.35), gy, wall_h=1.1, merlon_h=0.8, thickness=0.7)
    wb.add_battlement_parapet(col, "Gateside_South_Courtyard_Batt_W", (ct_x_min + 0.35, ct_z_min), (ct_x_min + 0.35, ct_z_max), gy, wall_h=1.1, merlon_h=0.8, thickness=0.7)
    # Courtyard south support piers down to cliff foundation
    for px, tag in ((-125.2, "SW"), (-114.8, "SE")):
        wb.add_box(col, f"Gateside_Courtyard_Pier_{tag}",
                   (px, 16.0 + (gy - 0.7 - 16.0) * 0.5, 0.2),
                   (1.5, gy - 0.7 - 16.0, 1.5), mat_key="wall")

    # 2F East Rampart Wall & Upper Rampart Landing (Y=38.5) on East side of the South Courtyard
    rampart_2f_y = 38.5
    rampart_h = rampart_2f_y - gy  # 8.46m climb
    wb.add_wall_segment(col, "Gateside_East_Rampart_Wall", (-114.2, ct_z_min), (-114.2, ct_z_max), gy, rampart_h, thickness=0.9, mat_key="wall")
    wb.add_floor(col, "Gateside_2F_East_Rampart_Deck", -114.6, -108.0, ct_z_min, ct_z_max, rampart_2f_y, thickness=0.7, mat_key="roof_walk")
    wb.add_battlement_parapet(col, "Gateside_2F_Rampart_Batt_S", (-114.6, ct_z_min + 0.35), (-108.0, ct_z_min + 0.35), rampart_2f_y, wall_h=1.2, merlon_h=0.85, thickness=0.7)
    wb.add_battlement_parapet(col, "Gateside_2F_Rampart_Batt_E", (-108.35, ct_z_min), (-108.35, ct_z_max), rampart_2f_y, wall_h=1.2, merlon_h=0.85, thickness=0.7)
    wb.add_battlement_parapet(col, "Gateside_2F_Rampart_Batt_N", (-114.6, ct_z_max - 0.35), (-108.0, ct_z_max - 0.35), rampart_2f_y, wall_h=1.2, merlon_h=0.85, thickness=0.7)
    # Structural wall beneath the 2F East Rampart deck
    wb.add_box(col, "Gateside_2F_Rampart_Sub", (-111.1, 21.5 + (rampart_2f_y - 0.7 - 21.5) * 0.5, 3.4),
               (6.2, rampart_2f_y - 0.7 - 21.5, 7.6), mat_key="wall")

    # Vertical climbable ladder (`interactive` orange) ascending from South Courtyard (Y=30.04) to 2F East Ramparts (Y=38.5)
    wb.add_ladder(col, "Gateside_2F_EastRampart", (-114.8, gy, 3.5), rampart_h + 0.3, width=1.0, facing_deg=90.0)


def build_western_cliffside_detour(col):
    """
    4. Western Outer Ruined Wall & Cliffside Catwalk Detour from Gostoc's west wall hole
       (-116, 21.54, 15) westward and southward along the sheer cliff face:
       - Crumbling masonry ruins & climbable ledge (Ruin Fragments / Smithing Stone [2])
         at X=-135..-118, Z=5..18, Y=22..26
       - Narrow cliffside stone ledges & wooden plank bridges (`wood`) descending slightly
         then ascending along the cliff edge from (-135, 24, 5) -> (-165, 27, -10) -> (-190, 30.52, -19.06)
       - Massive dark `cliff` rock massing beneath the entire western approach down to Y=-10
    """
    # --- 4A. Crumbling Masonry Ruins & Climbable Ledge (X=-135..-118, Z=5..18, Y=22..26) ---
    wb.add_ramp(col, "Ruins_Entry_Ramp", (-119.5, 21.54, 14.5), (-123.0, 22.0, 13.5), width=4.0, thickness=0.6, mat_key="floor")
    wb.add_floor(col, "Ruins_Lower_Terrace", -128.0, -118.0, 7.0, 18.0, 22.0, thickness=0.7, mat_key="floor")
    wb.add_stairs(col, "Ruins_Mid_Stairs", (-126.5, 22.0, 10.5), (-130.0, 24.0, 9.5), width=3.2, step_h=0.25, mat_key="stairs")
    wb.add_floor(col, "Ruins_Mid_Platform", -136.0, -128.0, 4.5, 15.5, 24.0, thickness=0.7, mat_key="floor")

    # Climbable ledge for Ruin Fragments / Smithing Stone [2] (X=-134..-126, Z=12.5..17.5, Y=26.0)
    wb.add_box(col, "Ruins_Climb_Step1", (-128.5, 24.5, 13.5), (2.2, 1.0, 2.0), mat_key="wall")
    wb.add_floor(col, "Ruins_Climbable_Ledge", -134.5, -127.0, 13.0, 17.8, 26.0, thickness=0.8, mat_key="floor")
    wb.add_box(col, "Ruins_Climbable_LootMarker", (-132.0, 26.4, 15.5), (0.6, 0.8, 0.6), mat_key="interactive")

    # Crumbling outer castle masonry walls & broken arches framing the ruins
    wb.add_wall_segment(col, "Ruins_NorthWall_A", (-135.5, 17.8), (-128.0, 17.8), 22.0, 7.5, thickness=1.1, mat_key="wall")
    wb.add_wall_segment(col, "Ruins_NorthWall_B", (-128.0, 17.8), (-125.8, 17.8), 22.0, 4.5, thickness=1.1, mat_key="wall")
    wb.add_wall_segment(col, "Ruins_BrokenWall_W", (-135.5, 11.5), (-135.5, 17.8), 24.0, 5.2, thickness=1.0, mat_key="wall")
    wb.add_box(col, "Ruins_BrokenPillar_1", (-124.0, 22.0 + 2.2, 8.2), (1.3, 4.4, 1.3), mat_key="wall")
    wb.add_box(col, "Ruins_BrokenPillar_2", (-131.0, 24.0 + 1.8, 5.5), (1.2, 3.6, 1.2), mat_key="wall")
    wb.add_box(col, "Ruins_FallenBlock_1", (-129.5, 24.5, 11.2), (1.8, 1.0, 1.4), mat_key="wall", rot_y_deg=24.0)
    wb.add_box(col, "Ruins_FallenBlock_2", (-121.5, 22.4, 9.0), (1.6, 0.8, 1.2), mat_key="wall", rot_y_deg=-15.0)

    # --- 4B. Narrow Cliffside Stone Ledges & Wooden Plank Bridges (`wood`) ---
    # Segment 1: Wooden plank bridge descending slightly from (-135, 24.0, 5.0) to (-145.5, 22.8, 0.5)
    wb.add_ramp(col, "Cliff_WoodBridge_1",
                (-135.0, 24.0, 5.0), (-145.5, 22.8, 0.5),
                width=2.8, thickness=0.35, mat_key="wood")
    for tx, ty, tz, idx in ((-138.5, 23.6, 3.5, 1), (-142.5, 23.1, 1.8, 2)):
        wb.add_box(col, f"Cliff_WoodBridge1_PostL_{idx}", (tx - 0.4, ty - 4.0, tz - 1.1), (0.35, 8.0, 0.35), mat_key="wood")
        wb.add_box(col, f"Cliff_WoodBridge1_PostR_{idx}", (tx + 0.4, ty - 4.0, tz + 1.1), (0.35, 8.0, 0.35), mat_key="wood")

    # Segment 2: Lower cliffside stone ledge around (-148, 22.8, -1.0)
    wb.add_floor(col, "Cliff_StoneLedge_1", -152.0, -144.0, -4.0, 2.5, 22.8, thickness=0.8, mat_key="floor")

    # Segment 3: Ascending wooden plank bridge from (-150.5, 22.8, -2.0) to (-160.5, 25.4, -7.5)
    wb.add_ramp(col, "Cliff_WoodBridge_2",
                (-150.5, 22.8, -2.0), (-160.5, 25.4, -7.5),
                width=2.8, thickness=0.35, mat_key="wood")
    for tx, ty, tz, idx in ((-154.0, 23.7, -3.9, 1), (-158.0, 24.8, -6.1, 2)):
        wb.add_box(col, f"Cliff_WoodBridge2_PostL_{idx}", (tx - 0.5, ty - 4.5, tz - 1.0), (0.35, 9.0, 0.35), mat_key="wood")
        wb.add_box(col, f"Cliff_WoodBridge2_PostR_{idx}", (tx + 0.5, ty - 4.5, tz + 1.0), (0.35, 9.0, 0.35), mat_key="wood")

    # Segment 4: Stone steps up to mid cliffside stone landing at (-165, 27.0, -10.0)
    wb.add_stairs(col, "Cliff_Mid_Stairs",
                  (-160.0, 25.4, -7.2), (-164.0, 27.0, -9.5),
                  width=3.0, step_h=0.25, mat_key="stairs")
    wb.add_floor(col, "Cliff_StoneLedge_Mid", -169.0, -162.0, -13.0, -7.5, 27.0, thickness=0.8, mat_key="floor")

    # Segment 5: Narrow ascending cliffside stone ledge (-168, 27.0, -11.0) -> (-178, 28.6, -14.8)
    wb.add_ramp(col, "Cliff_StoneLedge_Ascent",
                (-168.0, 27.0, -11.0), (-178.0, 28.6, -14.8),
                width=3.2, thickness=0.8, mat_key="floor")

    # Segment 6: Dramatic wooden plank catwalk bridge (-177.5, 28.6, -14.6) -> (-187.5, 30.1, -18.2)
    wb.add_ramp(col, "Cliff_WoodBridge_3",
                (-177.5, 28.6, -14.6), (-187.5, 30.1, -18.2),
                width=2.8, thickness=0.35, mat_key="wood")
    for tx, ty, tz, idx in ((-180.5, 29.0, -15.7, 1), (-184.5, 29.6, -17.1, 2)):
        wb.add_box(col, f"Cliff_WoodBridge3_PostL_{idx}", (tx - 0.4, ty - 5.0, tz - 1.1), (0.35, 10.0, 0.35), mat_key="wood")
        wb.add_box(col, f"Cliff_WoodBridge3_PostR_{idx}", (tx + 0.4, ty - 5.0, tz + 1.1), (0.35, 10.0, 0.35), mat_key="wood")

    # Segment 7: Final stone ramp from (-187.0, 30.1, -18.0) -> (-191.5, 30.52, -19.06)
    wb.add_ramp(col, "Cliff_Final_Approach",
                (-187.0, 30.1, -18.0), (-191.5, 30.52, -19.06),
                width=4.0, thickness=0.8, mat_key="floor")

    # Towering Stormveil outer curtain wall hugging the castle (North) side of the cliffside path
    wb.add_wall_segment(col, "Cliff_CurtainWall_1", (-136.0, 9.0), (-150.0, 2.5), 20.0, 22.0, thickness=2.0, mat_key="wall")
    wb.add_wall_segment(col, "Cliff_CurtainWall_2", (-150.0, 2.5), (-166.0, -6.5), 22.0, 22.0, thickness=2.0, mat_key="wall")
    wb.add_wall_segment(col, "Cliff_CurtainWall_3", (-166.0, -6.5), (-191.0, -14.0), 25.0, 20.0, thickness=2.0, mat_key="wall")
    wb.add_battlement_parapet(col, "Cliff_CurtainBatt_1", (-136.0, 9.0), (-150.0, 2.5), 42.0, wall_h=1.2, merlon_h=0.9, thickness=1.4)
    wb.add_battlement_parapet(col, "Cliff_CurtainBatt_2", (-150.0, 2.5), (-166.0, -6.5), 44.0, wall_h=1.2, merlon_h=0.9, thickness=1.4)
    wb.add_battlement_parapet(col, "Cliff_CurtainBatt_3", (-166.0, -6.5), (-191.0, -14.0), 45.0, wall_h=1.2, merlon_h=0.9, thickness=1.4)

    # --- 4C. Massive Dark `cliff` Rock Massing down to Y=-10 ---
    cliff_bot = -10.0

    def add_cliff_block(name, cx, cz, top_y, sx, sz, rot_deg=0.0):
        h = top_y - cliff_bot
        wb.add_box(col, name, (cx, cliff_bot + h * 0.5, cz), (sx, h, sz), mat_key="cliff", rot_y_deg=rot_deg)

    add_cliff_block("Cliff_Gatehouse_Base", -103.0, 22.0, 20.7, 36.0, 32.0, rot_deg=0.0)
    add_cliff_block("Cliff_Ruins_Main", -127.0, 12.0, 21.3, 22.0, 18.0, rot_deg=-8.0)
    add_cliff_block("Cliff_Ruins_LowerCrag", -132.0, 3.0, 16.0, 16.0, 12.0, rot_deg=-20.0)
    add_cliff_block("Cliff_Courtyard_SouthBase", -118.0, 2.0, 16.5, 18.0, 12.0, rot_deg=0.0)

    add_cliff_block("Cliff_West_Seg1", -144.0, 0.5, 22.0, 18.0, 14.0, rot_deg=-25.0)
    add_cliff_block("Cliff_West_Seg1_Outer", -146.0, -7.0, 13.0, 16.0, 10.0, rot_deg=-28.0)

    add_cliff_block("Cliff_West_Seg2", -159.0, -7.5, 24.8, 20.0, 14.0, rot_deg=-28.0)
    add_cliff_block("Cliff_West_Seg2_Outer", -162.0, -15.5, 15.0, 18.0, 10.0, rot_deg=-30.0)

    add_cliff_block("Cliff_West_Seg3", -174.0, -13.0, 27.2, 20.0, 14.0, rot_deg=-22.0)
    add_cliff_block("Cliff_West_Seg3_Outer", -176.0, -21.5, 17.5, 18.0, 10.0, rot_deg=-22.0)

    add_cliff_block("Cliff_West_Seg4", -187.0, -18.0, 29.3, 16.0, 14.0, rot_deg=-15.0)

    add_cliff_block("Cliff_Terrace_Promontory", -198.0, -19.0, 29.7, 22.0, 20.0, rot_deg=0.0)
    add_cliff_block("Cliff_Terrace_SheerFace_S", -198.0, -28.0, 19.0, 24.0, 10.0, rot_deg=5.0)
    add_cliff_block("Cliff_Terrace_SheerFace_W", -209.0, -19.0, 21.0, 10.0, 22.0, rot_deg=-4.0)


def build_cliffside_terrace(col):
    """
    5. Stormveil Cliffside Terrace at (-197.77, 30.52, -19.06):
       - Stone landing (14m x 12m, floor Y=30.52)
       - Grace marker `cliffside` at (-197.77, 30.52, -19.06)
       - Seamlessly meets shared portal P_02_03_cliffside_grace at (-197.8, 30.5, -19.1)
    """
    cx, cy, cz = -197.77, 30.52, -19.06
    x_min, x_max = cx - 7.0, cx + 7.0   # -204.77 .. -190.77 (14m)
    z_min, z_max = cz - 6.0, cz + 6.0   #  -25.06 ..  -13.06 (12m)

    wb.add_floor(col, "Cliffside_Terrace_Floor", x_min, x_max, z_min, z_max, cy, thickness=0.8, mat_key="floor")

    wb.add_battlement_parapet(col, "Cliffside_Terrace_Parapet_S",
                              (x_min + 0.5, z_min + 0.4), (x_max - 0.5, z_min + 0.4),
                              cy, wall_h=0.9, merlon_h=0.6, thickness=0.6)

    wb.add_wall_segment(col, "Cliffside_Terrace_Wall_NE",
                        (cx + 1.0, z_max - 0.4), (x_max, z_max - 0.4),
                        cy, 8.5, thickness=1.2, mat_key="wall")
    wb.add_box(col, "Cliffside_Portal_Pillar_N", (x_min + 0.8, cy + 3.5, z_max - 0.8), (1.4, 7.0, 1.4), mat_key="wall")
    wb.add_box(col, "Cliffside_Portal_Pillar_S", (x_min + 0.8, cy + 2.2, z_min + 1.0), (1.4, 4.4, 1.4), mat_key="wall")

    wb.add_grace_marker(col, "cliffside", (cx, cy, cz))


def verify_portals():
    """Raycast downward at each Zone 02 portal (offset slightly clear of grace cylinders if needed) to verify ground Y."""
    depsgraph = bpy.context.evaluated_depsgraph_get()
    scene = bpy.context.scene
    checks = [
        ("P_01_02_main_gate_terrace", (-94.0, 21.5, 19.7), (-95.0, 21.54, 19.7)),
        ("P_02_07_main_gate_inner",   (-115.0, 22.0, 32.0), (-115.0, 22.0, 32.0)),
        ("P_02_07_gateside_to_avenue", (-120.6, 30.04, 24.0), (-120.6, 30.04, 24.0)),
        ("P_02_03_cliffside_grace",   (-197.8, 30.5, -19.1), (-199.0, 30.52, -19.1)),
    ]
    print("=== PORTAL GROUND ELEVATION VERIFICATION ===")
    for name, spec_pos, probe_pos in checks:
        px, py, pz = probe_pos
        origin = wb.er_to_bl(px, py + 2.0, pz)
        hit, loc, _norm, _idx, obj, _mat = scene.ray_cast(depsgraph, origin, Vector((0.0, 0.0, -1.0)), distance=10.0)
        if hit:
            ground_y = loc.z  # Blender Z = Elden Ring Y
            delta = ground_y - spec_pos[1]
            # Check headroom (raycast upward from ground_y + 0.2)
            up_hit, up_loc, _, _, up_obj, _ = scene.ray_cast(
                depsgraph, wb.er_to_bl(px, ground_y + 0.2, pz), Vector((0.0, 0.0, 1.0)), distance=20.0
            )
            headroom = (up_loc.z - ground_y) if up_hit else 99.0
            head_str = f"{headroom:.2f}m ({up_obj.name})" if up_hit else "open sky"
            print(f"  [OK] {name}: spec_Y={spec_pos[1]:.2f}, ground_Y={ground_y:.2f} (delta={delta:+.2f}m) on {obj.name} | headroom={head_str}")
        else:
            print(f"  [FAIL] {name}: no walkable floor hit at {probe_pos}")
            raise RuntimeError(f"Portal {name} has no ground floor!")


def main():
    col = wb.reset_scene("zone_02")

    build_main_gatehouse(col)
    build_gostoc_side_room(col)
    build_gateside_chamber(col)
    build_western_cliffside_detour(col)
    build_cliffside_terrace(col)

    bpy.context.view_layer.update()
    verify_portals()

    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "stormveil")
    wb.export_zone(
        "zone_02",
        out_dir,
        portals_verified=[
            "P_01_02_main_gate_terrace",
            "P_02_07_main_gate_inner",
            "P_02_07_gateside_to_avenue",
            "P_02_03_cliffside_grace",
        ],
        runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "stormveil"),
    )


if __name__ == "__main__":
    main()
