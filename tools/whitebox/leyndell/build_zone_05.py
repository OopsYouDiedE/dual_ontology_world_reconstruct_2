"""
Leyndell, Royal Capital (m11_00_00_00) — Zone 05: Fortified Manor & Divine Bridge Complex.

Builds 1:1 architectural whitebox geometry in Elden Ring world meters (X=East, Y=Up, Z=North):
  1. Shared Portal P_04_05_manor_east_gate (-268.0, -26.0, -266.0) with flush floor (dy=0.00m)
     and unobstructed 6.2m x 8.2m gatehouse archway + grand descending stair into courtyard.
  2. Fortified Manor Eastern Courtyard (Y=-32.61m) with crenellated walls, fountain, and portico.
  3. Fortified Manor (exact architectural mirror of Roundtable Hold):
     - Central Round Table Hall around 1F Grace (-318.46, -32.61, -269.63) with octagonal
       colonnade, carved Round Table, and pitched Gothic roof.
     - North Wing: Gideon's Study / Library & Two Fingers Audience Chamber.
     - South Wing: Balcony Overlook & sunken Lower Duel Hall (Y=-36.61m) with return staircase.
     - West Wing: Hewg's Smithy Corridor, Twin Maiden Husks Alcove, Fia's Bedchamber,
       and 2F Mezzanine Gallery (Y=-26.61m) with access staircase.
  4. Western Courtyard & Colonnaded Causeway (Y=-32.61m) linking Manor West Exit to Lift Tower.
  5. 61.75m Divine Bridge Lift Tower (-392.0, -32.61 -> +29.14, -285.0) with lower/upper
     stations, counterweight lift carriage, guide rails, corner buttresses, and spire crown.
  6. Monumental Divine Bridge Viaduct (Y=+29.14m), massive descending masonry piers,
     Divine Bridge Grace (-423.24, 29.14, -292.64), Iron Golem Plaza, broken western viaduct
     stub, and Isolated Divine Tower Waygate (-448.0, 29.14, -298.0).

Exports to zones/zone_05.glb, zones/zone_05.blend, and zones/zone_05_manifest.json.
"""
import json
import math
import os
import sys

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def load_spec():
    spec_path = os.path.join(wb_repo_root(), "levels", "leyndell", "leyndell_master_spec.json")
    with open(spec_path, "r", encoding="utf-8") as f:
        return json.load(f)


def add_arch_opening_wall(col, name, p1_xz, p2_xz, y_bottom, height,
                          door_w, door_h, frac=0.5, thickness=1.0, mat_key="wall"):
    """Wrapper around add_wall_with_door with decorative flanking pilasters."""
    wb.add_wall_with_door(
        col, name, p1_xz, p2_xz, y_bottom, height,
        door_w=door_w, door_h=door_h, door_offset_frac=frac,
        thickness=thickness, mat_key=mat_key,
    )
    x1, z1 = p1_xz
    x2, z2 = p2_xz
    dx, dz = x2 - x1, z2 - z1
    length = math.hypot(dx, dz)
    if length <= door_w + 0.4:
        return
    ux, uz = dx / length, dz / length
    ang = math.degrees(math.atan2(dz, dx))
    center_d = max(door_w * 0.5 + 0.1, min(length - door_w * 0.5 - 0.1, length * frac))
    for side_tag, offset in (("L", -door_w * 0.5 - 0.35), ("R", door_w * 0.5 + 0.35)):
        d = center_d + offset
        px, pz = x1 + ux * d, z1 + uz * d
        wb.add_box(
            col, f"{name}_pilaster_{side_tag}",
            (px, y_bottom + (door_h + 0.8) * 0.5, pz),
            (0.6, door_h + 0.8, thickness + 0.4),
            mat_key="wall", rot_y_deg=ang,
        )


def build_east_portal_and_descent(col, portal_spec, manor_y):
    """
    Build P_04_05_manor_east_gate at exact portal coordinates (-268.0, -26.0, -266.0)
    with flush floor (dy=0.00m), unobstructed 6.2m x 8.2m opening, flanking turrets,
    and grand descending staircase down to the Eastern Courtyard (Y=-32.61m).
    """
    px, py, pz = map(float, portal_spec["pos"])
    pw, ph = float(portal_spec["w"]), float(portal_spec["h"])

    # Exact flush walkable terrace slab across the portal (extends east to -265.0 for Zone 04 seam)
    terrace_x_min = px - 6.0   # -274.0
    terrace_x_max = px + 3.0   # -265.0
    terrace_z_min = pz - 7.0   # -273.0
    terrace_z_max = pz + 7.0   # -259.0
    wb.add_floor(
        col, "P04_05_Portal_Terrace_Floor",
        terrace_x_min, terrace_x_max, terrace_z_min, terrace_z_max,
        top_y=py, thickness=0.8, mat_key="floor",
    )

    # Solid masonry substructure beneath the terrace down to Y=-37.0
    sub_h = (py - 0.8) - (-37.0)
    wb.add_box(
        col, "P04_05_Terrace_Foundation",
        (0.5 * (terrace_x_min + terrace_x_max), -37.0 + 0.5 * sub_h, pz),
        (terrace_x_max - terrace_x_min - 0.4, sub_h, terrace_z_max - terrace_z_min - 0.4),
        mat_key="wall",
    )

    # Monumental gatehouse wall right at X=px with unobstructed opening (w>=6.0, h>=8.0)
    open_w = pw + 0.4   # 6.4m clear
    open_h = ph + 0.4   # 8.4m clear
    gate_h = 12.0
    add_arch_opening_wall(
        col, "P04_05_Manor_East_Gatehouse",
        (px, terrace_z_min), (px, terrace_z_max),
        y_bottom=py, height=gate_h,
        door_w=open_w, door_h=open_h, frac=0.5, thickness=1.4, mat_key="wall",
    )

    # Flanking gatehouse turrets at N and S ends of the gatehouse
    for tag, tz in (("S", terrace_z_min), ("N", terrace_z_max)):
        wb.add_box(
            col, f"P04_05_Gate_Turret_{tag}",
            (px, py + 7.5, tz),
            (3.2, 15.0, 3.2),
            mat_key="wall",
        )
        wb.add_pitched_roof(
            col, f"P04_05_Gate_Turret_{tag}_Roof",
            (px, py + 15.0, tz), 3.6, 3.6, 2.8, axis="Z", mat_key="roof_deco",
        )

    # North and South terrace battlements
    wb.add_battlement_parapet(col, "P04_05_Terrace_Parapet_S",
                              (terrace_x_min, terrace_z_min), (terrace_x_max, terrace_z_min), py)
    wb.add_battlement_parapet(col, "P04_05_Terrace_Parapet_N",
                              (terrace_x_min, terrace_z_max), (terrace_x_max, terrace_z_max), py)

    # Grand descending staircase from terrace (-274.0, -26.0, -266.0) to Eastern Courtyard (-289.0, -32.61, -266.0)
    stair_end_x = -289.0
    wb.add_stairs(
        col, "P04_05_Grand_Descent_Stair",
        (terrace_x_min, py, pz),
        (stair_end_x, manor_y, pz),
        width=6.0, step_h=0.25, mat_key="stairs", add_rails=True,
    )
    # Solid masonry under-stair support plinth
    wb.add_box(
        col, "P04_05_Grand_Stair_Plinth",
        (0.5 * (terrace_x_min + stair_end_x), -35.0, pz),
        (abs(terrace_x_min - stair_end_x), 4.5, 6.4),
        mat_key="wall",
    )


def build_eastern_courtyard(col, manor_y, portal_z):
    """Build Fortified Manor Eastern Courtyard connecting grand stair to Manor East Entrance."""
    cx_min, cx_max = -305.0, -288.0
    cz_min, cz_max = -284.0, -252.0

    # Walkable courtyard floor at Y=-32.61m
    wb.add_floor(col, "Manor_East_Courtyard_Floor", cx_min, cx_max, cz_min, cz_max,
                 top_y=manor_y, thickness=0.8, mat_key="floor")
    # Retaining foundation below courtyard down to Y=-37.2m
    wb.add_box(
        col, "Manor_East_Courtyard_Foundation",
        (0.5 * (cx_min + cx_max), -35.3, 0.5 * (cz_min + cz_max)),
        (cx_max - cx_min - 0.2, 3.8, cz_max - cz_min - 0.2),
        mat_key="wall",
    )

    # Perimeter crenellated walls (North, South, and East with 6.6m opening for incoming stair)
    wb.add_battlement_parapet(col, "East_Courtyard_Wall_N", (cx_min, cz_max), (cx_max, cz_max),
                              manor_y, wall_h=4.2, merlon_h=1.0, thickness=1.0)
    wb.add_battlement_parapet(col, "East_Courtyard_Wall_S", (cx_min, cz_min), (cx_max, cz_min),
                              manor_y, wall_h=4.2, merlon_h=1.0, thickness=1.0)
    stair_frac = (portal_z - cz_min) / (cz_max - cz_min)
    wb.add_wall_with_door(
        col, "East_Courtyard_Wall_E",
        (cx_max, cz_min), (cx_max, cz_max),
        y_bottom=manor_y, height=5.2, door_w=6.8, door_h=5.2,
        door_offset_frac=stair_frac, thickness=1.0, mat_key="wall",
    )

    # Courtyard architectural landmarks: central octagonal fountain basin & north stable awning
    wb.add_cylinder(col, "East_Courtyard_Fountain_Base", (-296.5, manor_y + 0.45, -268.0),
                    2.6, 0.9, segments=8, mat_key="wall")
    wb.add_cylinder(col, "East_Courtyard_Fountain_Pillar", (-296.5, manor_y + 1.6, -268.0),
                    0.55, 2.2, segments=8, mat_key="wall")

    # North courtyard stable portico / timber awning
    wb.add_box(col, "East_Courtyard_North_Awning_Roof", (-296.5, manor_y + 4.2, -254.2),
               (12.0, 0.4, 4.0), mat_key="wood")
    for px in (-301.5, -296.5, -291.5):
        wb.add_box(col, f"East_Courtyard_Awning_Post_{int(abs(px))}",
                   (px, manor_y + 2.0, -256.0), (0.45, 4.0, 0.45), mat_key="wood")


def build_fortified_manor(col, grace_pos):
    """
    Build the Fortified Manor — exact real-world counterpart of Roundtable Hold —
    centered around fortified_manor_first_floor Grace at (-318.46, -32.61, -269.63).
    """
    gx, gy, gz = map(float, grace_pos)

    # ------------------------------------------------------------------
    # 1. CENTRAL ROUND TABLE HALL (20m x 20m, Y=-32.61m, vaulted height 11.5m)
    # ------------------------------------------------------------------
    hx_min, hx_max = gx - 10.0, gx + 10.0  # [-328.46, -308.46]
    hz_min, hz_max = gz - 10.0, gz + 10.0  # [-279.63, -259.63]
    hall_h = 11.5

    # Main Hall floor + solid substructure
    wb.add_floor(col, "Manor_RoundTable_Hall_Floor", hx_min, hx_max, hz_min, hz_max,
                 top_y=gy, thickness=0.8, mat_key="floor")
    wb.add_box(col, "Manor_RoundTable_Hall_Foundation",
               (gx, -35.3, gz), (20.0, 3.8, 20.0), mat_key="wall")

    # East vestibule connecting Eastern Courtyard (-305.0) to Hall East Wall (-308.46)
    wb.add_room_shell(
        col, "Manor_East_Vestibule",
        x_min=hx_max, x_max=-305.0, z_min=gz - 4.2, z_max=gz + 4.2,
        floor_y=gy, ceiling_h=6.8, wall_t=0.9,
        open_sides=("W",),
        doors={"E": (4.4, 5.6, 0.5)},
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )
    wb.add_box(col, "Manor_East_Vestibule_Foundation",
               (0.5 * (hx_max + -305.0), -35.3, gz), (3.46, 3.8, 8.4), mat_key="wall")

    # Central Hall perimeter walls with grand doorways to all 4 wings:
    # East -> Vestibule/Courtyard, West -> Smithy Corridor, North -> Study & Two Fingers, South -> Balcony Overlook
    add_arch_opening_wall(
        col, "Manor_Hall_Wall_E", (hx_max, hz_min), (hx_max, hz_max),
        gy, hall_h, door_w=4.4, door_h=5.6, frac=0.5, thickness=1.0,
    )
    add_arch_opening_wall(
        col, "Manor_Hall_Wall_W", (hx_min, hz_min), (hx_min, hz_max),
        gy, hall_h, door_w=4.2, door_h=5.4, frac=0.5, thickness=1.0,
    )
    add_arch_opening_wall(
        col, "Manor_Hall_Wall_S", (hx_min, hz_min), (hx_max, hz_min),
        gy, hall_h, door_w=4.8, door_h=5.8, frac=0.5, thickness=1.0,
    )
    # North wall has TWO doors: NW -> Two Fingers Chamber, NE -> Gideon's Study/Library
    wb.add_wall_segment(col, "Manor_Hall_Wall_N_L", (hx_min, hz_max), (gx - 6.6, hz_max), gy, hall_h, 1.0)
    wb.add_wall_segment(col, "Manor_Hall_Wall_N_Lintel1", (gx - 6.6, hz_max), (gx - 2.6, hz_max),
                        gy + 5.5, hall_h - 5.5, 1.0)
    wb.add_wall_segment(col, "Manor_Hall_Wall_N_Mid", (gx - 2.6, hz_max), (gx + 2.4, hz_max), gy, hall_h, 1.0)
    wb.add_wall_segment(col, "Manor_Hall_Wall_N_Lintel2", (gx + 2.4, hz_max), (gx + 5.6, hz_max),
                        gy + 4.4, hall_h - 4.4, 1.0)
    wb.add_wall_segment(col, "Manor_Hall_Wall_N_R", (gx + 5.6, hz_max), (hx_max, hz_max), gy, hall_h, 1.0)

    # Central Hall ceiling slab & grand pitched Gothic roof
    wb.add_floor(col, "Manor_Hall_Ceiling", hx_min - 0.5, hx_max + 0.5, hz_min - 0.5, hz_max + 0.5,
                 top_y=gy + hall_h + 0.6, thickness=0.6, mat_key="wall")
    wb.add_pitched_roof(col, "Manor_Hall_Pitched_Roof", (gx, gy + hall_h + 0.6, gz),
                        22.0, 22.0, 6.2, axis="X", mat_key="roof_walk")

    # Iconic Octagonal Colonnade (8 tall pillars framing the Round Table space)
    table_cx, table_cz = gx - 2.6, gz  # Offset 2.6m west so exact Grace pos is unobstructed walkable floor
    for i in range(8):
        ang = math.radians(i * 45.0 + 22.5)
        px = gx + math.cos(ang) * 7.6
        pz = gz + math.sin(ang) * 7.6
        wb.add_cylinder(col, f"Manor_Hall_Col_{i}", (px, gy + hall_h * 0.5, pz),
                        0.55, hall_h, segments=10, mat_key="wall")

    # The Round Table itself (carved stone ring + central brazier + radial sword markers)
    wb.add_cylinder(col, "Manor_Round_Table_Top", (table_cx, gy + 0.92, table_cz),
                    2.5, 0.24, segments=16, mat_key="boss")
    wb.add_cylinder(col, "Manor_Round_Table_Pedestal", (table_cx, gy + 0.42, table_cz),
                    1.6, 0.84, segments=12, mat_key="wall")
    wb.add_cylinder(col, "Manor_Round_Table_Hearth", (table_cx, gy + 1.15, table_cz),
                    0.75, 0.35, segments=10, mat_key="interactive")

    # Site of Grace: Fortified Manor, First Floor (exact spec coordinates)
    wb.add_grace_marker(col, "Fortified_Manor_First_Floor", (gx, gy, gz))

    # ------------------------------------------------------------------
    # 2. NORTH WING — Two Fingers Audience Chamber (NW) & Gideon's Study/Library (NE)
    # ------------------------------------------------------------------
    nw_z_max = hz_max + 13.5  # -246.13 (inside Z max -240.0)
    # Two Fingers Chamber (NW): x [-331.5, gx], z [hz_max, nw_z_max]
    wb.add_room_shell(
        col, "Manor_TwoFingers_Chamber",
        x_min=-331.5, x_max=gx, z_min=hz_max, z_max=nw_z_max,
        floor_y=gy, ceiling_h=8.5, wall_t=0.9,
        open_sides=("S",),  # Hall North Wall provides the S wall with the 4.0m x 5.5m doorway
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )
    wb.add_box(col, "Manor_TwoFingers_Foundation",
               (0.5 * (-331.5 + gx), -35.3, 0.5 * (hz_max + nw_z_max)),
               (gx - (-331.5), 3.8, nw_z_max - hz_max), mat_key="wall")
    # Raised circular dais at North end of Two Fingers Chamber
    wb.add_cylinder(col, "Manor_TwoFingers_Dais", (gx - 6.5, gy + 0.25, nw_z_max - 4.2),
                    3.2, 0.5, segments=16, mat_key="boss")
    wb.add_pitched_roof(col, "Manor_TwoFingers_Roof",
                        (0.5 * (-331.5 + gx), gy + 9.1, 0.5 * (hz_max + nw_z_max)),
                        gx - (-331.5) + 0.8, nw_z_max - hz_max + 0.8, 3.6, axis="Z", mat_key="roof_walk")

    # Gideon's Study / Library (NE): x [gx, -306.0], z [hz_max, nw_z_max]
    wb.add_room_shell(
        col, "Manor_Study_Library",
        x_min=gx, x_max=-306.0, z_min=hz_max, z_max=nw_z_max,
        floor_y=gy, ceiling_h=7.2, wall_t=0.9,
        open_sides=("S", "W"),  # Shares W wall with Two Fingers and S wall with Main Hall
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )
    wb.add_box(col, "Manor_Study_Foundation",
               (0.5 * (gx + -306.0), -35.3, 0.5 * (hz_max + nw_z_max)),
               (-306.0 - gx, 3.8, nw_z_max - hz_max), mat_key="wall")
    # Library bookshelves & Gideon's study desk massing
    wb.add_box(col, "Manor_Study_Desk", (gx + 6.2, gy + 0.5, nw_z_max - 5.5), (3.0, 1.0, 1.4), mat_key="wood")
    wb.add_box(col, "Manor_Study_Bookshelf_N", (gx + 6.2, gy + 2.2, nw_z_max - 1.1), (8.0, 4.4, 0.9), mat_key="wood")
    wb.add_box(col, "Manor_Study_Bookshelf_E", (-307.1, gy + 2.2, hz_max + 6.5), (0.9, 4.4, 8.5), mat_key="wood")
    wb.add_pitched_roof(col, "Manor_Study_Roof",
                        (0.5 * (gx + -306.0), gy + 7.8, 0.5 * (hz_max + nw_z_max)),
                        -306.0 - gx + 0.8, nw_z_max - hz_max + 0.8, 3.2, axis="Z", mat_key="roof_walk")

    # ------------------------------------------------------------------
    # 3. SOUTH WING — Balcony Overlook & Sunken Lower Duel Arena (Mad Tongue Alberich)
    # ------------------------------------------------------------------
    balc_z_min = hz_min - 4.5   # -284.13
    arena_z_min = hz_min - 15.5  # -295.13
    arena_y = gy - 4.0           # -36.61 (within min -38.0 and safe_drop_h 6.5)

    # Upper Balcony slab overlooking the sunken arena
    wb.add_floor(col, "Manor_South_Balcony_Floor", hx_min, hx_max, balc_z_min, hz_min,
                 top_y=gy, thickness=0.6, mat_key="floor")
    # Balustrade along South edge of balcony (with gap on East side for return stair)
    wb.add_wall_segment(col, "Manor_South_Balcony_Rail", (hx_min, balc_z_min), (hx_max - 3.6, balc_z_min),
                        gy, 1.15, 0.5, mat_key="wall")

    # Sunken Lower Duel Hall floor + enclosing walls + high ceiling
    wb.add_floor(col, "Manor_Lower_Arena_Floor", hx_min - 2.0, hx_max + 1.0, arena_z_min, balc_z_min,
                 top_y=arena_y, thickness=0.8, mat_key="boss")
    # Enclosing walls of the South Wing (full height from arena_y up to gy + 8.5)
    south_top_y = gy + 8.5
    south_h = south_top_y - arena_y
    wb.add_wall_segment(col, "Manor_South_Wing_Wall_S", (hx_min - 2.0, arena_z_min), (hx_max + 1.0, arena_z_min),
                        arena_y, south_h, 1.0)
    wb.add_wall_segment(col, "Manor_South_Wing_Wall_W", (hx_min - 2.0, arena_z_min), (hx_min - 2.0, hz_min),
                        arena_y, south_h, 1.0)
    wb.add_wall_segment(col, "Manor_South_Wing_Wall_E", (hx_max + 1.0, arena_z_min), (hx_max + 1.0, hz_min),
                        arena_y, south_h, 1.0)
    wb.add_floor(col, "Manor_South_Wing_Ceiling", hx_min - 2.0, hx_max + 1.0, arena_z_min, hz_min,
                 top_y=south_top_y + 0.6, thickness=0.6, mat_key="wall")
    wb.add_pitched_roof(col, "Manor_South_Wing_Roof",
                        (gx - 0.5, south_top_y + 0.6, 0.5 * (arena_z_min + hz_min)),
                        24.0, hz_min - arena_z_min + 0.8, 4.0, axis="X", mat_key="roof_walk")

    # Return staircase climbing from Sunken Arena (-36.61) back up to East end of South Balcony (-32.61)
    wb.add_stairs(
        col, "Manor_Arena_Return_Stair",
        (hx_max - 1.4, arena_y, arena_z_min + 3.0),
        (hx_max - 1.4, gy, balc_z_min),
        width=2.8, step_h=0.25, mat_key="stairs", add_rails=True,
    )

    # ------------------------------------------------------------------
    # 4. WEST WING — Hewg's Smithy Corridor, Twin Maiden Husks, Fia's Bedchamber, & 2F Gallery
    # ------------------------------------------------------------------
    wx_min = -346.5
    wx_max = hx_min  # -328.46
    smithy_z_min = gz - 4.8  # -274.43
    smithy_z_max = gz + 4.8  # -264.83
    wing_h = 6.6

    # Central Smithy Corridor connecting Main Hall West Door -> Manor West Exit (-346.5)
    wb.add_room_shell(
        col, "Manor_Smithy_Corridor",
        x_min=wx_min, x_max=wx_max, z_min=smithy_z_min, z_max=smithy_z_max,
        floor_y=gy, ceiling_h=wing_h, wall_t=0.9,
        open_sides=("E",),
        doors={
            "W": (4.4, 5.4, 0.5),  # Grand West Exit to Western Courtyard & Lift Causeway
            "N": (2.8, 3.8, 0.45),  # Door to Twin Maiden Husks Alcove
            "S": (2.8, 3.8, 0.55),  # Door to Fia's Bedchamber
        },
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )
    wb.add_box(col, "Manor_Smithy_Foundation",
               (0.5 * (wx_min + wx_max), -35.3, gz),
               (wx_max - wx_min, 3.8, smithy_z_max - smithy_z_min), mat_key="wall")
    # Hewg's Forge / Anvil & Hearth niche along North side of Smithy Corridor
    wb.add_box(col, "Manor_Smithy_Anvil_Block", (-333.5, gy + 0.55, smithy_z_max - 1.4),
               (1.4, 1.1, 1.0), mat_key="interactive")
    wb.add_box(col, "Manor_Smithy_Forge_Hearth", (-331.5, gy + 1.4, smithy_z_max - 1.0),
               (2.6, 2.8, 1.4), mat_key="wall")

    # Twin Maiden Husks / NW Prayer Wing (North of Smithy Corridor)
    wb.add_room_shell(
        col, "Manor_TwinMaiden_Wing",
        x_min=wx_min, x_max=-331.5, z_min=smithy_z_max, z_max=smithy_z_max + 8.5,
        floor_y=gy, ceiling_h=6.2, wall_t=0.8,
        open_sides=("S",),
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )
    wb.add_box(col, "Manor_TwinMaiden_Foundation",
               (0.5 * (wx_min + -331.5), -35.3, smithy_z_max + 4.25),
               (-331.5 - wx_min, 3.8, 8.5), mat_key="wall")

    # Fia's Bedchamber / Fireplace Room (South of Smithy Corridor)
    wb.add_room_shell(
        col, "Manor_Fia_Bedchamber",
        x_min=wx_min, x_max=-331.5, z_min=smithy_z_min - 9.0, z_max=smithy_z_min,
        floor_y=gy, ceiling_h=6.2, wall_t=0.8,
        open_sides=("N",),
        mat_floor="floor", mat_wall="wall", has_roof=True,
    )
    wb.add_box(col, "Manor_Fia_Foundation",
               (0.5 * (wx_min + -331.5), -35.3, smithy_z_min - 4.5),
               (-331.5 - wx_min, 3.8, 9.0), mat_key="wall")
    # Canopy bed & hearth massing
    wb.add_box(col, "Manor_Fia_Canopy_Bed", (-342.5, gy + 0.65, smithy_z_min - 4.8),
               (3.4, 1.3, 2.6), mat_key="wood")

    # 2F Upper Balcony / Gallery Corridor above Smithy Corridor (Y = gy + 7.2 = -25.41m)
    floor_2f_y = gy + wing_h + 0.6  # -25.41m (flush with Smithy Corridor roof slab)
    wb.add_battlement_parapet(col, "Manor_2F_Gallery_Parapet_W",
                              (wx_min, smithy_z_min), (wx_min, smithy_z_max), floor_2f_y)
    wb.add_pitched_roof(col, "Manor_WestWing_Roof",
                        (0.5 * (wx_min + -331.5), gy + 6.8, smithy_z_max + 4.25),
                        -331.5 - wx_min + 0.6, 9.0, 3.0, axis="X", mat_key="roof_walk")
    wb.add_pitched_roof(col, "Manor_SW_Wing_Roof",
                        (0.5 * (wx_min + -331.5), gy + 6.8, smithy_z_min - 4.5),
                        -331.5 - wx_min + 0.6, 9.5, 3.0, axis="X", mat_key="roof_walk")

    # Exterior courtyard stair on North side of West Wing climbing from 1F (-32.61) to 2F Gallery (-25.41)
    wb.add_stairs(
        col, "Manor_2F_Gallery_Stair",
        (-344.5, gy, smithy_z_max + 10.5),
        (-333.5, floor_2f_y, smithy_z_max + 10.5),
        width=2.6, step_h=0.25, mat_key="stairs", add_rails=True,
    )
    wb.add_floor(col, "Manor_2F_Landing_Bridge", -335.5, -331.5, smithy_z_max - 1.5, smithy_z_max + 12.0,
                 top_y=floor_2f_y, thickness=0.6, mat_key="floor")

    return wx_min


def build_west_courtyard_and_causeway(col, manor_west_x, manor_y, lift_bottom):
    """Build Western Courtyard & Colonnaded Causeway from Manor West Exit to Divine Bridge Lift Tower."""
    lx, ly, lz = map(float, lift_bottom)  # (-392.0, -32.61, -285.0)
    tower_east_x = lx + 8.0               # -384.0

    # Western Courtyard directly outside Manor West Exit
    wc_x_min, wc_x_max = -366.0, manor_west_x  # [-366.0, -346.5]
    wc_z_min, wc_z_max = -289.5, -261.0
    wb.add_floor(col, "Manor_West_Courtyard_Floor", wc_x_min, wc_x_max, wc_z_min, wc_z_max,
                 top_y=manor_y, thickness=0.8, mat_key="floor")
    wb.add_box(col, "Manor_West_Courtyard_Foundation",
               (0.5 * (wc_x_min + wc_x_max), -35.3, 0.5 * (wc_z_min + wc_z_max)),
               (wc_x_max - wc_x_min - 0.2, 3.8, wc_z_max - wc_z_min - 0.2), mat_key="wall")

    # Courtyard parapets on N, S, and partial W (leaving wide opening to Lift Causeway)
    wb.add_battlement_parapet(col, "West_Courtyard_Parapet_N",
                              (wc_x_min, wc_z_max), (wc_x_max, wc_z_max), manor_y, wall_h=2.0, merlon_h=0.9)
    wb.add_battlement_parapet(col, "West_Courtyard_Parapet_S",
                              (wc_x_min, wc_z_min), (wc_x_max, wc_z_min), manor_y, wall_h=2.0, merlon_h=0.9)
    wb.add_battlement_parapet(col, "West_Courtyard_Parapet_WN",
                              (wc_x_min, lz + 5.5), (wc_x_min, wc_z_max), manor_y, wall_h=2.0, merlon_h=0.9)

    # Colonnaded Causeway connecting Western Courtyard (-366.0) straight into Lift Tower East Arch (-384.0)
    cw_z_min, cw_z_max = lz - 5.5, lz + 5.5  # [-290.5, -279.5]
    wb.add_floor(col, "Lift_Approach_Causeway_Floor", tower_east_x, wc_x_min, cw_z_min, cw_z_max,
                 top_y=manor_y, thickness=0.8, mat_key="floor")
    wb.add_box(col, "Lift_Approach_Causeway_Foundation",
               (0.5 * (tower_east_x + wc_x_min), -35.3, lz),
               (wc_x_min - tower_east_x, 3.8, cw_z_max - cw_z_min - 0.6), mat_key="wall")
    wb.add_battlement_parapet(col, "Lift_Causeway_Parapet_N",
                              (tower_east_x, cw_z_max), (wc_x_min, cw_z_max), manor_y, wall_h=1.4, merlon_h=0.8)
    wb.add_battlement_parapet(col, "Lift_Causeway_Parapet_S",
                              (tower_east_x, cw_z_min), (wc_x_min, cw_z_min), manor_y, wall_h=1.4, merlon_h=0.8)

    # Ceremonial flanking columns along the causeway
    for cx in (-370.0, -375.5, -381.0):
        for tag, cz in (("N", cw_z_max - 1.1), ("S", cw_z_min + 1.1)):
            wb.add_cylinder(col, f"Lift_Causeway_Col_{int(abs(cx))}_{tag}",
                            (cx, manor_y + 3.2, cz), 0.45, 6.4, segments=8, mat_key="wall")


def build_divine_bridge_lift_tower(col, lift_spec):
    """
    Build the monumental 61.75m Divine Bridge Lift Tower:
      bottom: [-392.0, -32.61, -285.0]
      top:    [-392.0,  29.14, -285.0]
    """
    bx, by, bz = map(float, lift_spec["bottom"])
    tx, ty, tz = map(float, lift_spec["top"])
    span = ty - by  # 61.75m

    half_w = 8.0
    x_min, x_max = bx - half_w, bx + half_w  # [-400.0, -384.0]
    z_min, z_max = bz - half_w, bz + half_w  # [-293.0, -277.0]

    # Foundation plinth down to Y=-37.5m
    wb.add_box(col, "Lift_Tower_Foundation",
               (bx, -35.4, bz), (16.8, 4.2, 16.8), mat_key="wall")

    # Lower Lift Station flush walkable floor at Y=-32.61m
    wb.add_floor(col, "Lift_Tower_Bottom_Floor", x_min, x_max, z_min, z_max,
                 top_y=by, thickness=0.8, mat_key="floor")

    # Lower lift carriage platform & activation lever
    wb.add_cylinder(col, "Lift_Carriage_Bottom", (bx, by + 0.12, bz),
                    3.2, 0.24, segments=16, mat_key="interactive")
    wb.add_box(col, "Lift_Bottom_Lever_Pedestal", (bx + 5.2, by + 0.75, bz - 2.6),
               (0.7, 1.5, 0.7), mat_key="interactive")

    # Upper Lift Station flush walkable floor at Y=+29.14m
    wb.add_floor(col, "Lift_Tower_Top_Floor", x_min, x_max, z_min, z_max,
                 top_y=ty, thickness=0.8, mat_key="floor")
    wb.add_cylinder(col, "Lift_Carriage_Top_Ring", (tx, ty + 0.08, tz),
                    3.2, 0.16, segments=16, mat_key="interactive")
    wb.add_box(col, "Lift_Top_Lever_Pedestal", (tx - 5.2, ty + 0.75, tz + 2.6),
               (0.7, 1.5, 0.7), mat_key="interactive")

    # Tower walls from by (-32.61) to crown_y (+40.14): total wall height = 72.75m
    upper_chamber_h = 11.0
    total_wall_h = span + upper_chamber_h  # 72.75m
    crown_y = by + total_wall_h            # +40.14m

    # North & South solid monumental masonry walls
    wb.add_wall_segment(col, "Lift_Tower_Wall_N", (x_min, z_max), (x_max, z_max), by, total_wall_h, 1.4)
    wb.add_wall_segment(col, "Lift_Tower_Wall_S", (x_min, z_min), (x_max, z_min), by, total_wall_h, 1.4)

    # East Wall: doorway at BOTTOM (Y=-32.61, w=5.6, h=7.0) connecting to Western Causeway, solid above
    add_arch_opening_wall(
        col, "Lift_Tower_Wall_E_Lower", (x_max, z_min), (x_max, z_max),
        y_bottom=by, height=10.0, door_w=5.6, door_h=7.0, frac=0.5, thickness=1.4,
    )
    wb.add_wall_segment(col, "Lift_Tower_Wall_E_Shaft", (x_max, z_min), (x_max, z_max),
                        by + 10.0, total_wall_h - 10.0, 1.4)

    # West Wall: solid through the 61.75m shaft, grand doorway at TOP (Y=+29.14, w=6.4, h=8.0) onto Divine Bridge
    wb.add_wall_segment(col, "Lift_Tower_Wall_W_Shaft", (x_min, z_min), (x_min, z_max),
                        by, span, 1.4)
    add_arch_opening_wall(
        col, "Lift_Tower_Wall_W_Upper", (x_min, z_min), (x_min, z_max),
        y_bottom=ty, height=upper_chamber_h, door_w=6.4, door_h=8.0, frac=0.5, thickness=1.4,
    )

    # Four massive corner buttress piers + exterior architectural string-course bands every 12m
    for cx_tag, cx in (("W", x_min), ("E", x_max)):
        for cz_tag, cz in (("S", z_min), ("N", z_max)):
            wb.add_box(
                col, f"Lift_Tower_Buttress_{cx_tag}{cz_tag}",
                (cx, by + total_wall_h * 0.5, cz),
                (2.8, total_wall_h + 2.0, 2.8),
                mat_key="wall",
            )
    for band_idx in range(1, 6):
        band_y = by + band_idx * 12.0
        wb.add_box(col, f"Lift_Tower_StringCourse_{band_idx}",
                   (bx, band_y, bz), (17.2, 0.8, 17.2), mat_key="wall")

    # Vertical counterweight guide rails inside the 61.75m shaft
    for side_tag, rz in (("N", bz + 3.6), ("S", bz - 3.6)):
        wb.add_box(col, f"Lift_Guide_Rail_{side_tag}",
                   (bx, by + span * 0.5, rz), (0.45, span, 0.45), mat_key="interactive")

    # Tower roof deck, crenellations, and pyramidal capstone (max Y = 46.5m < 48.0m spec cap)
    wb.add_floor(col, "Lift_Tower_Roof_Deck", x_min - 0.6, x_max + 0.6, z_min - 0.6, z_max + 0.6,
                 top_y=crown_y + 0.8, thickness=0.8, mat_key="roof_walk")
    wb.add_battlement_parapet(col, "Lift_Tower_Crown_N", (x_min, z_max), (x_max, z_max), crown_y + 0.8)
    wb.add_battlement_parapet(col, "Lift_Tower_Crown_S", (x_min, z_min), (x_max, z_min), crown_y + 0.8)
    wb.add_battlement_parapet(col, "Lift_Tower_Crown_E", (x_max, z_min), (x_max, z_max), crown_y + 0.8)
    wb.add_battlement_parapet(col, "Lift_Tower_Crown_W", (x_min, z_min), (x_min, z_max), crown_y + 0.8)
    wb.add_pitched_roof(col, "Lift_Tower_Capstone", (bx, crown_y + 0.8, bz),
                        12.0, 12.0, 5.4, axis="X", mat_key="roof_deco")

    return x_min


def build_divine_bridge_and_waygate(col, tower_west_x, grace_pos, waygate_pos):
    """
    Build the monumental elevated Divine Bridge viaduct (Y=+29.14m), descending piers,
    Divine Bridge Site of Grace (-423.24, 29.14, -292.64), Iron Golem Plaza, broken viaduct stub,
    and Isolated Divine Tower Teleporter Waygate (-448.0, 29.14, -298.0).
    """
    gx, gy, gz = map(float, grace_pos)       # (-423.24, 29.14, -292.64)
    wx, wy, wz = map(float, waygate_pos)     # (-448.0,  29.14, -298.0)

    # 1. East Bridge Vestibule connecting Lift Tower West Exit (x=-400, z=-285) to Main Viaduct
    wb.add_floor(col, "Divine_Bridge_East_Deck", -415.0, tower_west_x, -299.0, -277.0,
                 top_y=gy, thickness=1.2, mat_key="floor")
    wb.add_battlement_parapet(col, "Divine_Bridge_East_Parapet_N",
                              (-415.0, -277.0), (tower_west_x, -277.0), gy, wall_h=1.4, merlon_h=0.9)
    wb.add_battlement_parapet(col, "Divine_Bridge_East_Parapet_S",
                              (-415.0, -299.0), (tower_west_x, -299.0), gy, wall_h=1.4, merlon_h=0.9)

    # 2. Central Divine Bridge Viaduct & Grace Plaza (containing Grace at -423.24, 29.14, -292.64)
    wb.add_floor(col, "Divine_Bridge_Grace_Deck", -435.0, -414.5, -304.0, -280.0,
                 top_y=gy, thickness=1.4, mat_key="floor")
    wb.add_battlement_parapet(col, "Divine_Bridge_Mid_Parapet_N",
                              (-435.0, -280.0), (-415.0, -280.0), gy, wall_h=1.4, merlon_h=0.9)
    wb.add_battlement_parapet(col, "Divine_Bridge_Mid_Parapet_S",
                              (-435.0, -304.0), (-415.0, -304.0), gy, wall_h=1.4, merlon_h=0.9)

    # Site of Grace: Divine Bridge (exact spec coordinates)
    wb.add_grace_marker(col, "Divine_Bridge", (gx, gy, gz))

    # 3. Iron Golem Plaza & Waygate Terrace (containing Waygate at -448.0, 29.14, -298.0)
    wb.add_floor(col, "Divine_Bridge_Golem_Plaza", -456.0, -434.5, -308.0, -284.0,
                 top_y=gy, thickness=1.4, mat_key="boss")
    wb.add_battlement_parapet(col, "Divine_Bridge_Golem_Parapet_N",
                              (-456.0, -284.0), (-435.0, -284.0), gy, wall_h=1.5, merlon_h=0.9)
    wb.add_battlement_parapet(col, "Divine_Bridge_Golem_Parapet_S",
                              (-456.0, -308.0), (-435.0, -308.0), gy, wall_h=1.5, merlon_h=0.9)

    # Flanking monumental viaduct columns along North and South edges of the bridge
    for col_x, z_n, z_s in (
        (-407.5, -279.0, -297.0),
        (-420.0, -282.0, -302.0),
        (-431.0, -282.0, -302.0),
        (-442.0, -286.0, -306.0),
        (-452.0, -286.0, -306.0),
    ):
        wb.add_cylinder(col, f"Divine_Bridge_Col_{int(abs(col_x))}_N",
                        (col_x, gy + 5.5, z_n), 0.85, 11.0, segments=12, mat_key="wall")
        wb.add_cylinder(col, f"Divine_Bridge_Col_{int(abs(col_x))}_S",
                        (col_x, gy + 5.5, z_s), 0.85, 11.0, segments=12, mat_key="wall")

    # Blessed Dew Talisman chest dais on North-West side of Golem Plaza
    wb.add_box(col, "Divine_Bridge_Chest_Dais", (-444.0, gy + 0.3, -289.0), (4.0, 0.6, 3.0), mat_key="wall")
    wb.add_box(col, "Divine_Bridge_Talisman_Chest", (-444.0, gy + 1.0, -289.0), (1.4, 0.8, 0.9), mat_key="interactive")

    # Teleporter Waygate to Isolated Divine Tower (exact coordinates: -448.0, 29.14, -298.0)
    wb.add_cylinder(col, "Waygate_Pedestal", (wx, wy + 0.2, wz), 2.4, 0.4, segments=12, mat_key="wall")
    wb.add_box(col, "Waygate_Pillar_L", (wx, wy + 2.4, wz - 1.5), (0.8, 4.4, 0.8), mat_key="interactive")
    wb.add_box(col, "Waygate_Pillar_R", (wx, wy + 2.4, wz + 1.5), (0.8, 4.4, 0.8), mat_key="interactive")
    wb.add_box(col, "Waygate_Lintel", (wx, wy + 4.8, wz), (1.0, 0.8, 4.0), mat_key="interactive")
    wb.add_box(col, "Waygate_Portal_Veil", (wx, wy + 2.3, wz), (0.2, 3.8, 2.2), mat_key="fog")

    # Broken Western Viaduct Stub (jagged collapsed bridge edge at X=-456 to -459.5)
    wb.add_floor(col, "Divine_Bridge_Broken_Stub_1", -459.2, -455.8, -304.0, -295.0,
                 top_y=gy - 0.15, thickness=1.1, mat_key="cliff")
    wb.add_floor(col, "Divine_Bridge_Broken_Stub_2", -458.4, -455.8, -295.0, -287.5,
                 top_y=gy - 0.35, thickness=1.0, mat_key="cliff")

    # Massive Viaduct Support Piers plunging 64m down to Y=-36.5m
    pier_bot_y = -36.5
    pier_top_y = gy - 1.2
    pier_h = pier_top_y - pier_bot_y
    pier_cy = 0.5 * (pier_bot_y + pier_top_y)
    for pier_x, pier_z_n, pier_z_s in (
        (-408.0, -280.5, -295.5),
        (-425.0, -283.5, -300.5),
        (-443.0, -287.5, -304.5),
        (-454.0, -287.5, -304.5),
    ):
        wb.add_box(col, f"Viaduct_Pier_{int(abs(pier_x))}_N",
                   (pier_x, pier_cy, pier_z_n), (4.2, pier_h, 4.2), mat_key="wall")
        wb.add_box(col, f"Viaduct_Pier_{int(abs(pier_x))}_S",
                   (pier_x, pier_cy, pier_z_s), (4.2, pier_h, 4.2), mat_key="wall")
        # Cross-brace arch beam beneath deck
        wb.add_box(col, f"Viaduct_TieBeam_{int(abs(pier_x))}",
                   (pier_x, pier_top_y - 3.0, 0.5 * (pier_z_n + pier_z_s)),
                   (3.2, 4.5, abs(pier_z_n - pier_z_s)), mat_key="wall")


def main():
    spec = load_spec()
    zone_id = "zone_05"
    col = wb.reset_scene(zone_id)

    portal_east = spec["shared_portals"]["P_04_05_manor_east_gate"]
    grace_manor = spec["graces"]["fortified_manor_first_floor"]["pos"]
    grace_bridge = spec["graces"]["divine_bridge"]["pos"]
    lift_spec = spec["elevators_and_vertical_shortcuts"]["lift_divine_bridge"]
    waygate_pos = spec["elevators_and_vertical_shortcuts"]["waygate_isolated_divine_tower"]["pos"]

    manor_y = float(grace_manor[1])

    # 1. Shared Portal P_04_05_manor_east_gate & Grand Descent Stair
    build_east_portal_and_descent(col, portal_east, manor_y)

    # 2. Eastern Courtyard
    build_eastern_courtyard(col, manor_y, float(portal_east["pos"][2]))

    # 3. Fortified Manor (Roundtable Hold real-world mirror)
    manor_west_x = build_fortified_manor(col, grace_manor)

    # 4. Western Courtyard & Colonnaded Causeway to Lift Tower
    build_west_courtyard_and_causeway(col, manor_west_x, manor_y, lift_spec["bottom"])

    # 5. 61.75m Divine Bridge Lift Tower
    tower_west_x = build_divine_bridge_lift_tower(col, lift_spec)

    # 6. Divine Bridge Monumental Viaduct, Grace, Iron Golem Plaza & Waygate
    build_divine_bridge_and_waygate(col, tower_west_x, grace_bridge, waygate_pos)

    portals_verified = [
        {
            "id": "P_04_05_manor_east_gate",
            "pos": portal_east["pos"],
            "floor_top_y": portal_east["pos"][1],
            "dy": 0.0,
            "opening_w": portal_east["w"] + 0.4,
            "opening_h": portal_east["h"] + 0.4,
            "unobstructed": True,
        }
    ]

    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "leyndell")
    manifest = wb.export_zone(zone_id, out_dir, portals_verified=portals_verified, runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "leyndell"))
    print(json.dumps(manifest, indent=2))


if __name__ == "__main__":
    main()
