"""
Zone 10 — Stormveil Castle v2:
  - Part A: Ground Floor Underground Depths (Cliffside Drop-down from Liftside Chamber,
    Aristocrat & Giant Rat Hallway, Ulcerated Tree Spirit Cavern & Godwyn's Face Crypt,
    and South-End Return Tunnel + Tall Vertical Ladder Shaft up to 2F Rogier's Chapel Corridor)
  - Part B: East Curtain Wall, Lion Guardian Courtyard & Limgrave Tower Bridge Gate
  - Part C: 1F Crucible Knight West Cliffside Path, Arena Terrace & Octagonal Tower Base
    (Elevator C bottom portal ascending to 3F Rampart Tower SW)

Stormveil Castle (m10_00_00_00) Architectural Whitebox — Blender 5.3.0
All coordinates in Elden Ring meters: (X=East, Y=Up, Z=North).
"""
import os
import sys
import math
import bpy
import bmesh
from mathutils import Vector, Matrix

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def add_arch_span(col, name, center_er, span_w, arch_h, depth, axis="X", mat_key="wall", segments=8):
    """
    Build a whitebox masonry arch/rib spanning along `axis` ('X' or 'Z') with a vaulted underside.
    center_er is the bottom-center of the arch opening (cx, y_spring_bottom, cz).
    """
    cx, by, cz = map(float, center_er)
    half_w = span_w * 0.5
    thick = max(0.8, span_w * 0.12)
    inner_r = half_w
    spring_y = by + max(0.5, arch_h - inner_r)
    if inner_r > arch_h * 0.85:
        ry_in = arch_h * 0.65
        spring_y = by + arch_h - ry_in
    else:
        ry_in = inner_r

    for i in range(segments):
        a0 = math.pi * (i / segments)
        a1 = math.pi * ((i + 1) / segments)
        am = 0.5 * (a0 + a1)
        u_in = math.cos(am) * inner_r
        v_in = math.sin(am) * ry_in
        u_out = math.cos(am) * (inner_r + thick)
        v_out = math.sin(am) * (ry_in + thick)
        um = 0.5 * (u_in + u_out)
        vm = 0.5 * (v_in + v_out)

        du = (math.cos(a1) - math.cos(a0)) * (inner_r + thick * 0.5)
        dv = (math.sin(a1) - math.sin(a0)) * (ry_in + thick * 0.5)
        seg_len = math.hypot(du, dv) + 0.25
        pitch = math.atan2(dv, du)

        mesh = bpy.data.meshes.new(f"{name}_s{i}")
        bm = bmesh.new()
        if axis.upper() == "X":
            bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((seg_len, depth, thick, 1.0)))
            bm.to_mesh(mesh)
            bm.free()
            obj = bpy.data.objects.new(f"{name}_s{i}", mesh)
            obj.location = wb.er_to_bl(cx + um, spring_y + vm, cz)
            obj.rotation_euler = (0.0, -pitch, 0.0)
        else:
            bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((depth, seg_len, thick, 1.0)))
            bm.to_mesh(mesh)
            bm.free()
            obj = bpy.data.objects.new(f"{name}_s{i}", mesh)
            obj.location = wb.er_to_bl(cx, spring_y + vm, cz + um)
            obj.rotation_euler = (pitch, 0.0, 0.0)
        wb._link_obj(col, obj, mat_key)


def build_godwyn_face_monolith(col):
    """
    Sculpted whitebox monolith of Godwyn's colossal face relic (`boss` material)
    and Prince of Death's Pustule altar at East end of the crypt (X=-220, Z=226, Y=22.0).
    Faces West (-X) toward the Ulcerated Tree Spirit cavern.
    """
    cx, fy, cz = -220.0, 22.0, 226.0

    # Stepped altar dais rising toward the East wall
    wb.add_floor(col, "Godwyn_Dais_Step1", -226.5, -215.2, 216.0, 236.0, fy + 0.5, thickness=0.6, mat_key="boss")
    wb.add_floor(col, "Godwyn_Dais_Step2", -224.0, -215.2, 218.5, 233.5, fy + 1.1, thickness=0.7, mat_key="boss")
    wb.add_floor(col, "Godwyn_Dais_Step3", -222.0, -215.2, 220.5, 231.5, fy + 1.8, thickness=0.8, mat_key="boss")

    # Prince of Death's Pustule Altar in front of the visage
    wb.add_box(col, "Pustule_Altar_Plinth", (-224.8, fy + 1.1, cz), (2.2, 1.2, 3.2), mat_key="boss")
    wb.add_cylinder(col, "Pustule_Altar_Bowl", (-224.8, fy + 1.95, cz), 0.75, 0.55, segments=12, mat_key="boss")
    wb.add_cylinder(col, "Pustule_Relic_Marker", (-224.8, fy + 2.55, cz), 0.35, 0.7, segments=10, mat_key="interactive")

    # Main colossal skull / visage monolith mass (tilted slightly back into East wall)
    wb.add_box(col, "Godwyn_Skull_Core", (cx + 1.6, fy + 9.5, cz), (4.8, 15.0, 10.6), mat_key="boss")
    wb.add_box(col, "Godwyn_Cranium_Crown", (cx + 1.0, fy + 15.8, cz), (5.6, 4.2, 12.0), mat_key="boss")
    wb.add_box(col, "Godwyn_Brow_Ridge", (cx - 0.8, fy + 13.4, cz), (2.4, 2.2, 10.4), mat_key="boss")

    # Sculpted cheekbones & hollow eye sockets (facing -X)
    for sign, tag in ((-1, "S"), (1, "N")):
        wb.add_box(col, f"Godwyn_EyeSocket_{tag}", (cx - 0.6, fy + 11.4, cz + sign * 2.7), (1.6, 2.2, 2.6), mat_key="crypt")
        wb.add_box(col, f"Godwyn_Cheek_{tag}", (cx - 0.5, fy + 8.6, cz + sign * 3.8), (2.2, 3.6, 3.2), mat_key="boss")
        wb.add_box(col, f"Godwyn_Mantle_{tag}", (cx + 1.8, fy + 10.5, cz + sign * 6.8), (3.8, 14.5, 2.6),
                   mat_key="boss", rot_y_deg=sign * 18.0)

    # Prominent elongated nose bridge & dark nasal cavity
    wb.add_box(col, "Godwyn_Nose_Bridge", (cx - 1.3, fy + 10.2, cz), (2.2, 4.4, 1.8), mat_key="boss")
    wb.add_box(col, "Godwyn_Nasal_Recess", (cx - 1.1, fy + 7.8, cz), (1.4, 1.3, 1.4), mat_key="crypt")

    # Gaping jaw & dark mouth cavity
    wb.add_box(col, "Godwyn_Mouth_Cavity", (cx - 0.6, fy + 5.2, cz), (2.0, 3.4, 5.0), mat_key="crypt")
    wb.add_box(col, "Godwyn_Jaw_Base", (cx - 0.4, fy + 2.8, cz), (3.4, 2.2, 7.6), mat_key="boss")

    # Gnarled Deathroot tendrils radiating from the base & flanks into the crypt floor/walls
    tendrils = [
        ((-221.0, fy + 3.2, cz - 5.2), (-228.5, fy + 0.4, cz - 10.5), 1.0),
        ((-221.0, fy + 3.2, cz + 5.2), (-228.5, fy + 0.4, cz + 10.5), 1.0),
        ((-219.5, fy + 12.0, cz - 6.5), (-223.5, fy + 16.5, cz - 14.0), 0.9),
        ((-219.5, fy + 12.0, cz + 6.5), (-223.5, fy + 16.5, cz + 14.0), 0.9),
        ((-221.5, fy + 2.0, cz - 2.5), (-227.0, fy + 0.2, cz - 4.0), 0.7),
        ((-221.5, fy + 2.0, cz + 2.5), (-227.0, fy + 0.2, cz + 4.0), 0.7),
    ]
    for idx, (p0, p1, w) in enumerate(tendrils):
        wb.add_ramp(col, f"Godwyn_Deathroot_{idx}", p0, p1, width=w, thickness=w * 0.85, mat_key="crypt")


def build_part_a_depths(col):
    """
    Part A — Stormveil Ground Floor Underground Depths (v2 Topology):
    1. Exterior Cliffside Drop-down Ledges from P_08_10_liftside_cliff_drop (-278.0, 71.6, 248.0)
       stepping down Y=71.6 -> 66.0 -> 60.0 -> 54.0 -> 48.0 -> 42.0 -> 36.0 (all drops <= 6.0m).
    2. Aristocrat & Giant Rat Hallway at Y=36.0 (X=-274..-245, Z=235..250) dropping into cavern at Y=22.0.
    3. Ulcerated Tree Spirit Cavern & Godwyn's Face Crypt (X=-265..-215, Z=205..248, Y=22..44).
    4. Rerouted South-End Return Tunnel extending from Cavern South wall (X=-220, Z=205, Y=22.0)
       to (-206.0, Y=32.0, Z=158.0), with a tall vertical return ladder shaft (`interactive` orange ladder)
       climbing straight up to P_05_10_depths_ladder_top (-206.0, 78.0, 158.0) (2F Rogier's Chapel Corridor south end).
    """
    # --- 1. Exterior Cliffside Drop-down Ledges ---
    wb.add_box(col, "Cliff_North_Buttress", (-274.5, 46.0, 256.5), (6.0, 56.0, 12.0), mat_key="cliff")
    wb.add_box(col, "Cliff_Lower_Rockface", (-276.0, 25.0, 246.0), (5.0, 22.0, 22.0), mat_key="cliff")
    wb.add_box(col, "Cliff_West_Outcrop_N", (-287.5, 34.0, 254.0), (5.5, 40.0, 14.0), mat_key="cliff")
    wb.add_box(col, "Cliff_West_Outcrop_S", (-287.0, 28.0, 238.0), (5.0, 32.0, 14.0), mat_key="cliff")
    wb.add_box(col, "Cliff_Castle_Retaining_Wall", (-274.2, 57.0, 244.0), (3.2, 29.0, 15.0), mat_key="wall")

    # Portal entry ledge at P_08_10_liftside_cliff_drop (-278.0, 71.6, 248.0)
    wb.add_floor(col, "Drop_Ledge_0_Portal", -280.5, -275.5, 245.8, 250.5, 71.6, thickness=0.9, mat_key="floor")
    wb.add_wall_segment(col, "Drop_Portal_Parapet_S", (-280.5, 245.8), (-275.5, 245.8), 71.6, 1.1, 0.5, mat_key="wall")

    # Ledge 1: Y=66.0 (drop 5.6m)
    wb.add_floor(col, "Drop_Ledge_1_Stone", -283.5, -277.5, 249.8, 255.8, 66.0, thickness=1.0, mat_key="floor")
    wb.add_box(col, "Drop_Ledge_1_Corbel", (-279.0, 62.5, 252.8), (3.2, 6.0, 4.5), mat_key="wall")

    # Ledge 2: Y=60.0 (drop 6.0m) - wooden scaffolding platform
    wb.add_floor(col, "Drop_Ledge_2_Wood", -284.5, -278.5, 253.8, 259.5, 60.0, thickness=0.45, mat_key="wood")
    for px, pz in ((-284.0, 254.2), (-284.0, 259.0), (-279.0, 254.2), (-279.0, 259.0)):
        wb.add_box(col, f"Scaff2_Post_{int(abs(px))}_{int(pz)}", (px, 56.5, pz), (0.35, 7.0, 0.35), mat_key="wood")
    wb.add_ramp(col, "Scaff2_Brace", (-284.0, 54.0, 258.5), (-279.0, 59.6, 254.5), width=0.28, thickness=0.28, mat_key="wood")

    # Ledge 3: Y=54.0 (drop 6.0m) - crumbling stone arch platform
    wb.add_floor(col, "Drop_Ledge_3_ArchStone", -285.0, -279.0, 247.5, 254.5, 54.0, thickness=1.1, mat_key="floor")
    add_arch_span(col, "Drop_Crumbling_Arch_1", (-282.0, 45.0, 251.0), 5.0, 7.8, 2.2, axis="Z", mat_key="wall", segments=6)

    # Ledge 4: Y=48.0 (drop 6.0m) - wooden scaffolding deck
    wb.add_floor(col, "Drop_Ledge_4_Wood", -284.5, -278.5, 241.0, 248.0, 48.0, thickness=0.45, mat_key="wood")
    for px, pz in ((-284.0, 241.5), (-284.0, 247.5), (-279.0, 241.5), (-279.0, 247.5)):
        wb.add_box(col, f"Scaff4_Post_{int(abs(px))}_{int(pz)}", (px, 44.5, pz), (0.35, 7.0, 0.35), mat_key="wood")
    wb.add_ramp(col, "Scaff4_Brace", (-284.0, 42.0, 242.0), (-279.0, 47.6, 247.0), width=0.28, thickness=0.28, mat_key="wood")

    # Ledge 5: Y=42.0 (drop 6.0m) - ruined stone arch ledge
    wb.add_floor(col, "Drop_Ledge_5_Stone", -283.2, -277.2, 236.0, 242.5, 42.0, thickness=1.0, mat_key="floor")
    add_arch_span(col, "Drop_Crumbling_Arch_2", (-280.2, 35.5, 239.2), 4.8, 5.5, 2.0, axis="Z", mat_key="wall", segments=6)

    # Ledge 6: Y=36.0 (drop 6.0m) - bottom cliffside landing entering the Aristocrat & Giant Rat Hallway
    wb.add_floor(col, "Drop_Ledge_6_Entry", -281.5, -273.5, 237.0, 248.5, 36.0, thickness=1.2, mat_key="crypt")
    wb.add_wall_segment(col, "Drop_Ledge_6_Parapet_W", (-281.5, 237.0), (-281.5, 248.5), 36.0, 1.0, 0.6, mat_key="wall")

    # --- 2. Aristocrat & Giant Rat Hallway (Y=36.0, X=-274..-245, Z=235..250) ---
    wb.add_room_shell(
        col, "Rat_Hallway_West",
        x_min=-274.0, x_max=-265.0, z_min=236.5, z_max=248.5,
        floor_y=36.0, ceiling_h=6.2, wall_t=0.9,
        open_sides=("E",),
        doors={"W": (4.0, 4.8, 0.5)},
        mat_floor="crypt", mat_wall="crypt", has_roof=True,
    )
    wb.add_floor(col, "Rat_Hallway_East_Floor", -265.0, -245.0, 239.0, 248.0, 36.0, thickness=0.8, mat_key="crypt")
    wb.add_floor(col, "Rat_Hallway_East_Ceil", -265.0, -245.0, 239.0, 248.0, 42.8, thickness=0.6, mat_key="crypt")
    wb.add_wall_segment(col, "Rat_Hallway_East_Wall_N", (-265.0, 248.0), (-245.0, 248.0), 36.0, 6.2, 0.9, mat_key="crypt")
    wb.add_wall_segment(col, "Rat_Hallway_Gallery_Parapet", (-265.0, 239.2), (-245.0, 239.2), 36.0, 1.2, 0.6, mat_key="crypt")
    for rx in (-270.0, -264.0, -258.0, -252.0, -246.0):
        add_arch_span(col, f"Rat_Hall_Rib_{int(abs(rx))}", (rx, 36.0, 243.5), 7.6, 5.8, 0.9, axis="Z", mat_key="crypt", segments=6)
        if rx >= -264.0:
            wb.add_box(col, f"Rat_Gallery_Pier_{int(abs(rx))}", (rx, 29.0, 239.3), (1.4, 14.0, 1.4), mat_key="crypt")

    wb.add_box(col, "Rat_Hall_Sarcophagus_1", (-269.5, 36.6, 238.0), (2.4, 1.2, 1.2), mat_key="wall")
    wb.add_box(col, "Rat_Hall_Sarcophagus_2", (-255.0, 36.6, 246.5), (2.6, 1.2, 1.3), mat_key="wall")

    # Safe drop-down ledges from East end of hallway (Y=36.0) into Ulcerated Tree Spirit Cavern (Y=22.0)
    wb.add_floor(col, "Cavern_Drop_Overlook", -245.5, -240.0, 239.0, 246.5, 36.0, thickness=0.9, mat_key="crypt")
    wb.add_floor(col, "Cavern_Drop_Shelf_1", -241.5, -236.0, 234.0, 240.0, 31.2, thickness=1.0, mat_key="crypt")
    wb.add_box(col, "Cavern_Drop_Shelf_1_Pier", (-238.8, 26.5, 237.0), (3.0, 9.0, 3.0), mat_key="crypt")
    wb.add_floor(col, "Cavern_Drop_Shelf_2", -238.0, -232.0, 229.5, 235.0, 26.6, thickness=1.0, mat_key="crypt")
    wb.add_box(col, "Cavern_Drop_Shelf_2_Pier", (-235.0, 24.0, 232.2), (3.2, 4.4, 3.2), mat_key="crypt")

    # --- 3. Ulcerated Tree Spirit Cavern & Godwyn's Face Crypt ---
    # Vast underground vaulted cavern: X=-265..-215 (50m E-W), Z=205..248 (43m N-S), Y=22.0..44.0 (22m H)
    wb.add_floor(col, "Crypt_Cavern_Floor", -265.0, -215.0, 205.0, 248.0, 22.0, thickness=1.2, mat_key="crypt")
    wb.add_floor(col, "Crypt_Cavern_Ceiling", -265.0, -215.0, 205.0, 248.0, 44.8, thickness=1.2, mat_key="crypt")

    # Perimeter cavern walls (22m tall: Y=22..44)
    # South wall now has the arched return-tunnel exit at X=-220.0 (frac = (-220 - -265)/50 = 0.90)
    wb.add_wall_with_door(
        col, "Crypt_Wall_S", (-265.0, 205.0), (-215.0, 205.0),
        y_bottom=22.0, height=22.0, door_w=4.8, door_h=6.0, door_offset_frac=0.90,
        thickness=1.6, mat_key="crypt",
    )
    wb.add_wall_segment(col, "Crypt_Wall_N", (-265.0, 248.0), (-215.0, 248.0), 22.0, 22.0, 1.6, mat_key="crypt")
    wb.add_wall_segment(col, "Crypt_Wall_E", (-215.0, 205.0), (-215.0, 248.0), 22.0, 22.0, 1.6, mat_key="crypt")
    # Solid West wall (old v1 NW shortcut to Liftside Chamber removed)
    wb.add_wall_segment(col, "Crypt_Wall_W", (-265.0, 205.0), (-265.0, 248.0), 22.0, 22.0, 1.6, mat_key="crypt")

    # Muddy pit floor rim & raised perimeter embankments inside cavern
    wb.add_floor(col, "Crypt_Rim_S", -263.5, -226.0, 205.8, 212.0, 22.35, thickness=0.5, mat_key="cliff")
    wb.add_floor(col, "Crypt_Rim_N", -263.5, -226.0, 240.0, 247.2, 22.35, thickness=0.5, mat_key="cliff")
    wb.add_floor(col, "Crypt_Mire_Mound_1", -252.0, -244.0, 218.0, 224.0, 22.25, thickness=0.35, mat_key="cliff")
    wb.add_floor(col, "Crypt_Mire_Mound_2", -238.0, -231.0, 222.0, 228.0, 22.25, thickness=0.35, mat_key="cliff")

    # Vaulted ceiling transverse stone ribs spanning N-S across the cavern
    for vx in (-258.0, -248.0, -238.0, -228.0, -219.0):
        wb.add_box(col, f"Crypt_Vault_Beam_{int(abs(vx))}", (vx, 42.6, 226.5), (1.8, 2.8, 42.0), mat_key="crypt")
        wb.add_box(col, f"Crypt_Pilaster_S_{int(abs(vx))}", (vx, 32.5, 206.4), (2.2, 21.0, 2.2), mat_key="crypt")
        wb.add_box(col, f"Crypt_Pilaster_N_{int(abs(vx))}", (vx, 32.5, 246.6), (2.2, 21.0, 2.2), mat_key="crypt")

    # Broken monumental pillars & fallen column drums around the Tree Spirit arena
    pillars = [
        (-257.0, 215.0, 1.35, 22.0),
        (-245.0, 214.0, 1.35, 9.5),
        (-233.0, 214.0, 1.35, 14.0),
        (-257.0, 236.0, 1.35, 11.0),
        (-246.0, 234.0, 1.25, 6.2),
        (-232.0, 237.0, 1.35, 19.5),
        (-226.0, 216.0, 1.40, 22.0),
        (-226.0, 236.0, 1.40, 22.0),
    ]
    for idx, (px, pz, rad, h) in enumerate(pillars):
        wb.add_cylinder(col, f"Crypt_Pillar_{idx}", (px, 22.0 + h * 0.5, pz), rad, h, segments=12, mat_key="crypt")
        wb.add_box(col, f"Crypt_Pillar_Plinth_{idx}", (px, 22.45, pz), (rad * 2.4, 0.9, rad * 2.4), mat_key="wall")

    wb.add_box(col, "Crypt_Fallen_Column_1", (-244.0, 22.9, 219.5), (4.2, 1.6, 1.6), mat_key="crypt", rot_y_deg=24.0)
    wb.add_box(col, "Crypt_Fallen_Column_2", (-250.0, 22.8, 231.0), (3.6, 1.5, 1.5), mat_key="crypt", rot_y_deg=-35.0)

    # Sculpted Godwyn's Face Monolith & Prince of Death's Pustule Altar
    build_godwyn_face_monolith(col)

    # --- 4. Rerouted South-End Return Tunnel & Tall Vertical Ladder Shaft ---
    # Extends from Crypt South Door (-220.0, 22.0, 205.0) -> South Tunnel -> East Stair Dogleg ->
    # South Stair Ascent -> Ladder Base Chamber (-206.0, 32.0, 158.0) ->
    # Vertical Ladder Shaft straight up to P_05_10_depths_ladder_top (-206.0, 78.0, 158.0)

    # 4a. South Tunnel Segment 1: X=-223.0..-217.0, Z=180.0..205.0, Y=22.0 (open N to cavern, S to corner)
    wb.add_room_shell(
        col, "SouthTunnel_Seg1",
        x_min=-223.0, x_max=-217.0, z_min=180.0, z_max=205.0,
        floor_y=22.0, ceiling_h=6.2, wall_t=0.9,
        open_sides=("N", "S"),
        mat_floor="crypt", mat_wall="crypt", has_roof=True,
    )
    for rz in (201.0, 194.0, 187.0, 181.0):
        add_arch_span(col, f"SouthTunnel_Rib_{int(rz)}", (-220.0, 22.0, rz), 5.2, 5.8, 0.8, axis="X", mat_key="crypt", segments=6)

    # 4b. SW Corner Chamber: X=-223.0..-217.0, Z=174.0..180.0, Y=22.0 (open N and E)
    wb.add_room_shell(
        col, "SouthTunnel_SWCorner",
        x_min=-223.0, x_max=-217.0, z_min=174.0, z_max=180.0,
        floor_y=22.0, ceiling_h=6.2, wall_t=0.9,
        open_sides=("N", "E"),
        mat_floor="crypt", mat_wall="crypt", has_roof=True,
    )

    # 4c. Eastward Stair Passage: X=-217.0..-209.0, Z=174.0..180.0, climbing Y=22.0 -> 26.0
    wb.add_floor(col, "SouthTunnel_EastStair_Subfloor", -217.0, -209.0, 174.0, 180.0, 22.0, thickness=0.8, mat_key="crypt")
    wb.add_floor(col, "SouthTunnel_EastStair_Ceil", -217.0, -209.0, 174.0, 180.0, 32.8, thickness=0.8, mat_key="crypt")
    wb.add_wall_segment(col, "SouthTunnel_EastStair_Wall_N", (-217.0, 180.0), (-209.0, 180.0), 22.0, 10.2, 0.9, mat_key="crypt")
    wb.add_wall_segment(col, "SouthTunnel_EastStair_Wall_S", (-217.0, 174.0), (-209.0, 174.0), 22.0, 10.2, 0.9, mat_key="crypt")
    wb.add_stairs(
        col, "SouthTunnel_Stairs_East",
        (-217.0, 22.0, 177.0), (-209.0, 26.0, 177.0),
        width=5.2, step_h=0.25, mat_key="stairs",
    )

    # 4d. East Corner Landing: X=-209.0..-203.0, Z=174.0..180.0, Y=26.0 (open W and S)
    wb.add_room_shell(
        col, "SouthTunnel_EastCorner",
        x_min=-209.0, x_max=-203.0, z_min=174.0, z_max=180.0,
        floor_y=26.0, ceiling_h=6.2, wall_t=0.9,
        open_sides=("W", "S"),
        mat_floor="crypt", mat_wall="crypt", has_roof=True,
    )

    # 4e. Southward Stair Ascent along X=-206.0: X=-209.0..-203.0, Z=154.5..174.0, Y=26.0 -> 32.0
    wb.add_floor(col, "SouthTunnel_SouthStair_Subfloor", -209.0, -203.0, 154.5, 174.0, 26.0, thickness=0.8, mat_key="crypt")
    wb.add_floor(col, "SouthTunnel_SouthStair_Ceil", -209.0, -203.0, 154.5, 174.0, 38.8, thickness=0.8, mat_key="crypt")
    wb.add_wall_segment(col, "SouthTunnel_SouthStair_Wall_W", (-209.0, 154.5), (-209.0, 174.0), 26.0, 12.2, 0.9, mat_key="crypt")
    wb.add_wall_segment(col, "SouthTunnel_SouthStair_Wall_E", (-203.0, 154.5), (-203.0, 174.0), 26.0, 12.2, 0.9, mat_key="crypt")
    wb.add_stairs(
        col, "SouthTunnel_Stairs_South",
        (-206.0, 26.0, 174.0), (-206.0, 32.0, 154.5),
        width=5.2, step_h=0.25, mat_key="stairs",
    )

    # 4f. Ladder Base Chamber at (-206.0, 32.0, 151.0): X=-211.0..-203.0, Z=148.5..154.5
    wb.add_floor(col, "Depths_LadderBase_Floor", -211.0, -203.0, 148.5, 154.5, 32.0, thickness=0.9, mat_key="crypt")
    wb.add_box(col, "Depths_LadderBase_Foundation", (-207.0, 26.5, 151.5), (8.8, 10.2, 6.8), mat_key="crypt")

    # 4g. Tall Vertical Return Ladder Shaft centered on (-209.0, Z=151.0), rising Y=32.0 -> 78.0 (46.0m climb!)
    # Aligned with Zone 05 Rogier's Chapel NW shaft cutout (X=-210.5..-207.5, Z=149.5..152.5, clear of Grafted Hall Z>=155)
    sx_min, sx_max = -210.5, -207.5  # 3.0m wide E-W
    sz_min, sz_max = 149.5, 152.5    # 3.0m deep N-S
    y_shaft_bot = 32.0
    y_shaft_top = 78.0
    shaft_h = y_shaft_top - y_shaft_bot  # 46.0m

    # West, North, and South shaft walls rise continuously from Y=32.0 to Y=77.4 (Zone 05 continues above Y=78.0)
    wb.add_wall_segment(col, "Depths_LadderShaft_W", (sx_min - 0.3, sz_min - 0.3), (sx_min - 0.3, sz_max + 0.3), y_shaft_bot, shaft_h - 0.6, 0.6, mat_key="wall")
    wb.add_wall_segment(col, "Depths_LadderShaft_S", (sx_min - 0.3, sz_min - 0.3), (sx_max + 0.3, sz_min - 0.3), y_shaft_bot, shaft_h - 0.6, 0.6, mat_key="wall")
    wb.add_wall_segment(col, "Depths_LadderShaft_N", (sx_min - 0.3, sz_max + 0.3), (sx_max + 0.3, sz_max + 0.3), y_shaft_bot, shaft_h - 0.6, 0.6, mat_key="wall")
    # East shaft wall starts above the South-Tunnel bottom entry (Y=37.5 .. 77.4)
    wb.add_wall_segment(col, "Depths_LadderShaft_E_Mid", (sx_max + 0.3, sz_min - 0.3), (sx_max + 0.3, sz_max + 0.3), 37.5, (y_shaft_top - 0.6) - 37.5, 0.6, mat_key="wall")

    # Continuous orange interactive ladder mounted along East inner face (X=-207.65, Z=151.0), climbing Y=32.0 -> 78.0
    wb.add_ladder(col, "Depths_Return_Shortcut", (-207.65, y_shaft_bot, 151.0), height=shaft_h + 0.2, width=1.0, facing_deg=90.0)

    # Top exit landing at P_05_10_depths_ladder_top (-206.0, 78.0, 151.0)
    wb.add_floor(col, "Depths_LadderTop_Landing_Main", sx_max, -203.0, sz_min - 0.5, sz_max + 0.5, y_shaft_top, thickness=0.6, mat_key="floor")


def build_part_b_east_curtain_and_bridge(col):
    """
    Part B — East Curtain Wall, Lion Guardian Courtyard & Limgrave Tower Bridge Gate:
    5. East Passage from P_06_10_east_gate_passage (-155.0, 66.0, 132.0) descending East
       through defensive terraces & wide stone stairs (Y=66.0 -> 52.0 -> 38.41)
       to the Lion Guardian Courtyard (X=-115..-85, Z=118..142, Y=38.41).
    6. Massive East Gatehouse & Limgrave Tower Bridge Entry at (-61.69, 38.41, 128.97):
       12m wide stone bridge deck X=-85..-40, Z=123..135, Y=38.41,
       Grace marker `limgrave_tower_bridge`, and towering ruined bridge piers.
    """
    # --- 5. East Passage & Defensive Terraces (X=-155..-115) ---
    wb.add_floor(col, "EastPass_Upper_Terrace", -156.0, -148.5, 127.0, 137.0, 66.0, thickness=1.0, mat_key="floor")
    wb.add_box(col, "EastPass_Upper_Foundation", (-152.25, 50.0, 132.0), (7.5, 31.0, 10.0), mat_key="wall")
    wb.add_wall_with_door(
        col, "EastPass_Portal_Arch", (-155.0, 127.0), (-155.0, 137.0),
        y_bottom=66.0, height=8.5, door_w=4.5, door_h=5.5, door_offset_frac=0.5,
        thickness=1.2, mat_key="wall",
    )
    wb.add_battlement_parapet(col, "EastPass_Upper_Parapet_N", (-156.0, 136.6), (-148.5, 136.6), 66.0)
    wb.add_battlement_parapet(col, "EastPass_Upper_Parapet_S", (-156.0, 127.4), (-148.5, 127.4), 66.0)

    wb.add_stairs(
        col, "EastPass_Stairs_Upper",
        (-148.5, 66.0, 132.0), (-134.5, 52.0, 132.0),
        width=6.0, step_h=0.25, mat_key="stairs", add_rails=True,
    )
    wb.add_box(col, "EastPass_Stairs_Upper_Base", (-141.5, 44.5, 132.0), (14.5, 25.0, 7.2), mat_key="wall")

    wb.add_floor(col, "EastPass_Mid_Terrace", -134.5, -126.5, 122.0, 142.0, 52.0, thickness=1.0, mat_key="floor")
    wb.add_box(col, "EastPass_Mid_Foundation", (-130.5, 42.0, 132.0), (8.0, 19.0, 20.0), mat_key="wall")
    wb.add_battlement_parapet(col, "EastPass_Mid_Parapet_N", (-134.5, 141.6), (-126.5, 141.6), 52.0)
    wb.add_battlement_parapet(col, "EastPass_Mid_Parapet_S", (-134.5, 122.4), (-126.5, 122.4), 52.0)
    wb.add_room_shell(
        col, "EastPass_Mid_Guardhouse",
        x_min=-134.0, x_max=-127.0, z_min=122.5, z_max=127.0,
        floor_y=52.0, ceiling_h=4.6, wall_t=0.7,
        doors={"N": (2.4, 3.4, 0.5)},
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )
    wb.add_box(col, "EastPass_Barricade_1", (-128.5, 52.7, 136.5), (0.8, 1.4, 3.6), mat_key="wood", rot_y_deg=12.0)
    wb.add_box(col, "EastPass_Barricade_2", (-129.0, 52.7, 139.2), (0.8, 1.4, 2.2), mat_key="wood", rot_y_deg=-20.0)

    wb.add_stairs(
        col, "EastPass_Stairs_Lower",
        (-126.5, 52.0, 130.0), (-114.5, 38.41, 130.0),
        width=7.0, step_h=0.25, mat_key="stairs", add_rails=True,
    )
    wb.add_box(col, "EastPass_Stairs_Lower_Base", (-120.5, 35.0, 130.0), (12.5, 18.0, 8.2), mat_key="wall")

    # --- 6. Lion Guardian Courtyard (X=-115..-85, Z=118..142, floor Y=38.41) ---
    cy_y = 38.41
    wb.add_floor(col, "Lion_Courtyard_Floor", -115.0, -85.0, 118.0, 142.0, cy_y, thickness=1.2, mat_key="floor")
    wb.add_box(col, "Lion_Courtyard_Substructure", (-100.0, 29.0, 130.0), (31.0, 17.5, 25.0), mat_key="cliff")

    wb.add_wall_segment(col, "EastCurtain_Wall_N", (-115.0, 142.0), (-85.0, 142.0), cy_y, 10.0, 1.6, mat_key="wall")
    wb.add_battlement_parapet(col, "EastCurtain_Parapet_N", (-115.0, 142.4), (-85.0, 142.4), cy_y + 10.0)
    wb.add_wall_segment(col, "EastCurtain_Wall_S", (-115.0, 118.0), (-85.0, 118.0), cy_y, 10.0, 1.6, mat_key="wall")
    wb.add_battlement_parapet(col, "EastCurtain_Parapet_S", (-115.0, 117.6), (-85.0, 117.6), cy_y + 10.0)

    wb.add_wall_segment(col, "Lion_Courtyard_Wall_WN", (-115.0, 134.0), (-115.0, 142.0), cy_y, 13.6, 1.4, mat_key="wall")
    wb.add_wall_segment(col, "Lion_Courtyard_Wall_WS", (-115.0, 118.0), (-115.0, 126.0), cy_y, 13.6, 1.4, mat_key="wall")

    for tz, tag in ((118.0, "SW"), (142.0, "NW")):
        wb.add_cylinder(col, f"EastCurtain_Turret_{tag}", (-115.0, cy_y + 7.5, tz), 3.4, 17.0, segments=14, mat_key="wall")
        wb.add_cylinder(col, f"EastCurtain_TurretRoof_{tag}", (-115.0, cy_y + 16.5, tz), 3.7, 1.2, segments=14, mat_key="roof_deco")

    for bx in (-108.0, -100.0, -92.0):
        wb.add_box(col, f"Courtyard_Buttress_N_{int(abs(bx))}", (bx, cy_y + 4.5, 140.6), (1.8, 9.0, 1.6), mat_key="wall")
        wb.add_box(col, f"Courtyard_Buttress_S_{int(abs(bx))}", (bx, cy_y + 4.5, 119.4), (1.8, 9.0, 1.6), mat_key="wall")

    wb.add_floor(col, "Lion_Arena_Plinth", -103.5, -96.5, 127.0, 133.0, cy_y + 0.35, thickness=0.45, mat_key="boss")
    wb.add_box(col, "Courtyard_Siege_Crates_1", (-107.0, cy_y + 0.8, 122.0), (2.6, 1.6, 1.8), mat_key="wood", rot_y_deg=15.0)
    wb.add_box(col, "Courtyard_Siege_Crates_2", (-93.0, cy_y + 0.7, 137.5), (2.2, 1.4, 1.6), mat_key="wood", rot_y_deg=-18.0)

    # --- 7. Massive East Gatehouse & Limgrave Tower Bridge Entry ---
    for z_min, z_max, tag in ((135.0, 143.5, "N"), (116.5, 125.0, "S")):
        cz_t = 0.5 * (z_min + z_max)
        wb.add_box(col, f"EastGatehouse_Tower_{tag}", (-81.0, 40.5, cz_t), (10.0, 45.0, z_max - z_min), mat_key="wall")
        wb.add_pitched_roof(
            col, f"EastGatehouse_TowerRoof_{tag}",
            (-81.0, 63.0, cz_t), size_x=10.6, size_z=(z_max - z_min) + 0.6,
            ridge_h=4.8, axis="X", mat_key="roof_deco",
        )
        wb.add_battlement_parapet(col, f"EastGatehouse_TowerBat_E_{tag}", (-76.2, z_min), (-76.2, z_max), 63.0)
        wb.add_battlement_parapet(col, f"EastGatehouse_TowerBat_W_{tag}", (-85.8, z_min), (-85.8, z_max), 63.0)

    wb.add_box(col, "EastGatehouse_ArchBridge", (-81.0, cy_y + 16.0, 130.0), (10.0, 8.0, 10.6), mat_key="wall")
    wb.add_battlement_parapet(col, "EastGatehouse_BridgeBat_E", (-76.2, 125.0), (-76.2, 135.0), cy_y + 20.0)
    wb.add_battlement_parapet(col, "EastGatehouse_BridgeBat_W", (-85.8, 125.0), (-85.8, 135.0), cy_y + 20.0)
    wb.add_box(col, "EastGatehouse_Portcullis", (-81.0, cy_y + 10.8, 130.0), (0.6, 2.4, 9.6), mat_key="interactive")

    # Limgrave Tower Bridge Deck (12m wide: Z=123..135, X=-85..-40, Y=38.41)
    wb.add_floor(col, "Limgrave_Bridge_Deck", -85.0, -40.0, 123.0, 135.0, cy_y, thickness=1.5, mat_key="floor")

    wb.add_battlement_parapet(col, "Bridge_Parapet_N1", (-76.0, 134.6), (-63.0, 134.6), cy_y)
    wb.add_battlement_parapet(col, "Bridge_Parapet_N2", (-58.0, 134.6), (-45.0, 134.6), cy_y)
    wb.add_battlement_parapet(col, "Bridge_Parapet_S1", (-76.0, 123.4), (-64.0, 123.4), cy_y)
    wb.add_battlement_parapet(col, "Bridge_Parapet_S2", (-56.0, 123.4), (-41.0, 123.4), cy_y)

    # Site of Grace: limgrave_tower_bridge at (-61.69, 38.41, 128.97)
    wb.add_grace_marker(col, "limgrave_tower_bridge", (-61.69, 38.41, 128.97))

    for px in (-75.0, -64.0, -53.0, -42.0):
        wb.add_box(col, f"Bridge_Viaduct_Pier_{int(abs(px))}", (px, 18.5, 129.0), (3.4, 37.0, 13.4), mat_key="wall")
        if px < -42.0:
            add_arch_span(col, f"Bridge_UnderArch_{int(abs(px))}", (px + 5.5, 29.0, 129.0), 7.6, 8.0, 11.4, axis="X", mat_key="wall", segments=6)

    pylon_specs = [
        ("Pylon_Mid_N", -67.5, 136.4, 18.0),
        ("Pylon_Mid_S", -67.5, 121.6, 14.5),
        ("Pylon_East_N", -47.0, 136.6, 22.5),
        ("Pylon_East_S", -47.0, 121.4, 19.0),
    ]
    for pname, px, pz, ph in pylon_specs:
        wb.add_box(col, f"Bridge_{pname}", (px, cy_y + ph * 0.5 - 1.0, pz), (4.2, ph + 2.0, 3.6), mat_key="wall")
        wb.add_box(col, f"Bridge_{pname}_Crown", (px - 0.5, cy_y + ph + 0.8, pz), (2.4, 2.2, 2.6), mat_key="wall")

    wb.add_box(col, "Bridge_BrokenArch_Stub_N", (-47.0, cy_y + 17.5, 133.2), (3.6, 3.2, 4.4), mat_key="wall")
    wb.add_box(col, "Bridge_BrokenArch_Stub_S", (-47.0, cy_y + 16.0, 124.4), (3.6, 2.8, 3.4), mat_key="wall")


def build_part_c_crucible_knight_cliffside(col):
    """
    Part C — 1F Crucible Knight West Cliffside Platform (Y=56.0, X=-286..-266, Z=105..175):
    - Octagonal Tower Base at P_04_10_lift_C_bottom (-269.0, 56.0, 112.0) housing Elevator C
      ascending to 3F Rampart Tower SW, with North doorway (w=4.0, h=4.5) opening onto the cliffside path.
    - Narrow western exterior cliffside path running North from Z=116 to Z=136 at Y=56.0.
    - Crucible Knight Arena Terrace (X=-286..-270, Z=136..158, Y=56.0) with combat dais, ruined pillars,
      and sheer western cliffside overlook.
    - Northern cliffside approach ledge (X=-283..-272, Z=158..175, Y=56.0) backed by Stormveil cliff masonry.
    """
    fy = 56.0

    # --- 1. Octagonal Tower Base & Elevator C Bottom Portal at (-269.0, 56.0, 112.0) ---
    tx, tz = -269.0, 112.0
    oct_r = 5.0  # circumradius so flat face apothem ~ 4.62m (flat face width ~ 3.83m -> use r=5.4 for apothem 5.0m, face width 4.13m)
    oct_r = 5.4
    tower_h = 12.0  # lower drum from Y=56.0 to Y=68.0 meeting Zone 04 Elevator C shaft above

    # Solid octagonal tower floor slab flush at Y=56.0 (covers P_04_10_lift_C_bottom exactly)
    wb.add_floor(col, "Crucible_OctTower_Floor", tx - 5.2, tx + 5.2, tz - 5.2, tz + 5.2, fy, thickness=1.0, mat_key="floor")
    # Substructure rock/masonry plinth down to Y=32.0
    wb.add_cylinder(col, "Crucible_OctTower_BasePlinth", (tx, 43.5, tz), oct_r + 0.3, 23.0, segments=8, mat_key="wall")

    # 8-sided octagonal walls around (tx, tz), with North face (angle 67.5..112.5 deg) cut for the 4.0m x 4.5m doorway
    verts = []
    for i in range(8):
        ang = math.radians(22.5 + i * 45.0)
        verts.append((tx + oct_r * math.cos(ang), tz + oct_r * math.sin(ang)))
    for i in range(8):
        p1 = verts[i]
        p2 = verts[(i + 1) % 8]
        # Face i=1 runs from 67.5 deg to 112.5 deg -> North face centered at X=-269.0, Z=117.0
        if i == 1:
            wb.add_wall_with_door(
                col, "Crucible_OctTower_Wall_N_Portal", p1, p2,
                y_bottom=fy, height=tower_h, door_w=4.0, door_h=4.5, door_offset_frac=0.5,
                thickness=0.9, mat_key="wall",
            )
        else:
            wb.add_wall_segment(
                col, f"Crucible_OctTower_Wall_{i}", p1, p2,
                y_bottom=fy, height=tower_h, thickness=0.9, mat_key="wall",
            )

    # Elevator C interactive base platform pad (flush at Y=56.0), call lever, and lower guide rails
    wb.add_floor(col, "Lift_C_Bottom_Pad", tx - 1.9, tx + 1.9, tz - 1.9, tz + 1.9, fy, thickness=0.35, mat_key="interactive")
    wb.add_box(col, "Lift_C_GuideRail_E", (tx + 2.3, fy + 6.0, tz), (0.28, 12.0, 0.35), mat_key="interactive")
    wb.add_box(col, "Lift_C_GuideRail_W", (tx - 2.3, fy + 6.0, tz), (0.28, 12.0, 0.35), mat_key="interactive")
    wb.add_box(col, "Lift_C_CallLever", (tx - 2.6, fy + 0.65, tz + 4.0), (0.45, 1.3, 0.45), mat_key="interactive")

    # South cliffside apron ledge wrapping South end of the tower (Z=105.0..108.0)
    wb.add_floor(col, "Crucible_South_Apron", -274.5, -266.0, 105.0, 108.5, fy, thickness=1.0, mat_key="floor")
    wb.add_box(col, "Crucible_South_CliffBase", (-270.25, 43.0, 106.5), (9.0, 24.0, 5.0), mat_key="cliff")
    wb.add_wall_segment(col, "Crucible_South_Parapet", (-274.5, 105.2), (-266.0, 105.2), fy, 1.0, 0.6, mat_key="wall")

    # --- 2. Narrow Western Exterior Cliffside Path (Z=116.5..136.0, Y=56.0) ---
    # Transitions from Octagonal Tower North doorway (X=-269, Z=117) slightly West onto the narrow cliff ledge
    wb.add_floor(col, "Crucible_Path_South_1", -274.0, -266.5, 116.5, 124.0, fy, thickness=1.0, mat_key="floor")
    wb.add_floor(col, "Crucible_Path_South_2", -279.0, -271.0, 123.5, 136.5, fy, thickness=1.0, mat_key="floor")
    # Cliff rock massing supporting the narrow south path
    wb.add_box(col, "Crucible_Path_South_Cliff1", (-270.5, 43.0, 120.0), (8.5, 24.0, 8.5), mat_key="cliff")
    wb.add_box(col, "Crucible_Path_South_Cliff2", (-275.5, 43.0, 130.0), (9.0, 24.0, 13.5), mat_key="cliff")
    # Castle retaining wall backing the East side of the south path (X=-266.0..-270.5)
    wb.add_box(col, "Crucible_East_Retaining_S", (-268.0, 62.0, 128.5), (4.5, 30.0, 15.0), mat_key="wall")
    # Low crumbling stone parapet stubs along West drop-off
    wb.add_wall_segment(col, "Crucible_Path_Parapet_W1", (-274.0, 117.5), (-274.0, 122.5), fy, 0.9, 0.55, mat_key="wall")
    wb.add_wall_segment(col, "Crucible_Path_Parapet_W2", (-278.8, 125.0), (-278.8, 131.5), fy, 0.85, 0.55, mat_key="wall")

    # --- 3. Crucible Knight Arena Terrace (X=-286.0..-270.0, Z=136.0..158.0, Y=56.0) ---
    wb.add_floor(col, "Crucible_Arena_Floor", -286.0, -270.0, 136.0, 158.0, fy, thickness=1.2, mat_key="floor")
    # Slightly raised monumental combat paving inset (`boss` material)
    wb.add_floor(col, "Crucible_Arena_CombatSlab", -283.5, -272.0, 139.0, 155.0, fy + 0.08, thickness=0.25, mat_key="boss")
    # Massive cliff promontory rock massing under the arena terrace down to Y=28.0
    wb.add_box(col, "Crucible_Arena_CliffMass", (-278.0, 41.0, 147.0), (17.0, 28.0, 23.0), mat_key="cliff")
    wb.add_box(col, "Crucible_Arena_EastCurtain", (-268.0, 56.0, 147.0), (4.2, 42.0, 24.0), mat_key="wall")

    # Ruined parapet & broken stone columns framing the Western cliffside edge (X=-285.6)
    wb.add_battlement_parapet(col, "Crucible_Arena_Parapet_SW", (-285.6, 136.2), (-285.6, 143.0), fy, wall_h=1.0, merlon_h=0.7)
    wb.add_battlement_parapet(col, "Crucible_Arena_Parapet_NW", (-285.6, 151.0), (-285.6, 157.8), fy, wall_h=1.0, merlon_h=0.7)
    wb.add_wall_segment(col, "Crucible_Arena_Parapet_S", (-285.6, 136.2), (-279.0, 136.2), fy, 1.0, 0.6, mat_key="wall")
    wb.add_wall_segment(col, "Crucible_Arena_Parapet_N", (-285.6, 157.8), (-282.5, 157.8), fy, 1.0, 0.6, mat_key="wall")

    # Atmospheric ruined columns & fallen masonry cover on the terrace
    wb.add_cylinder(col, "Crucible_Arena_Col_1", (-283.8, fy + 2.6, 141.5), 0.75, 5.2, segments=10, mat_key="wall")
    wb.add_cylinder(col, "Crucible_Arena_Col_2", (-283.8, fy + 1.8, 152.5), 0.75, 3.6, segments=10, mat_key="wall")
    wb.add_box(col, "Crucible_Arena_FallenBlock", (-276.5, fy + 0.6, 144.0), (2.2, 1.2, 1.4), mat_key="wall", rot_y_deg=28.0)

    # --- 4. Northern Cliffside Approach Path (X=-283.0..-272.0, Z=158.0..175.0, Y=56.0) ---
    wb.add_floor(col, "Crucible_Path_North_1", -283.0, -273.5, 158.0, 168.0, fy, thickness=1.0, mat_key="floor")
    wb.add_floor(col, "Crucible_Path_North_2", -281.5, -274.5, 168.0, 175.0, fy, thickness=1.0, mat_key="floor")
    wb.add_box(col, "Crucible_Path_North_Cliff", (-278.5, 43.0, 166.5), (10.5, 24.0, 18.0), mat_key="cliff")
    wb.add_box(col, "Crucible_East_Retaining_N", (-270.0, 60.0, 166.5), (7.5, 36.0, 17.5), mat_key="cliff")
    # Crumbling outer cliff curb along West edge
    wb.add_wall_segment(col, "Crucible_Path_North_Parapet", (-282.6, 159.0), (-281.4, 174.5), fy, 0.8, 0.5, mat_key="wall")


def main():
    col = wb.reset_scene("zone_10")
    build_part_a_depths(col)
    build_part_b_east_curtain_and_bridge(col)
    build_part_c_crucible_knight_cliffside(col)

    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "stormveil")
    wb.export_zone(
        "zone_10",
        out_dir,
        portals_verified=[
            "P_04_10_lift_C_bottom",
            "P_05_10_depths_ladder_top",
            "P_06_10_east_gate_passage",
            "P_08_10_liftside_cliff_drop",
        ],
        runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "stormveil"),
    )


if __name__ == "__main__":
    main()
