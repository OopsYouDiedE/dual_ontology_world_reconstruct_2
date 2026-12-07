"""
Build Zone 04 of Stormveil Castle (m10_00_00_00) architectural whitebox (v2 spec) in Blender 5.3.0:
- Rampart Tower (3F Grace Room at (-260.53, 98.46, 111.92), South entry P_03_04_rampart_tower_south)
- Elevator B (SE Shaft) at (-253.0, Z=112.0): hollow vertical stone shaft 3F (Y=98.46) <-> 1F Grafted Scion Hall SW (P_04_06_lift_B_bottom, Y=68.0)
- Elevator C (SW Octagonal Tower Shaft) at (-269.0, Z=112.0): hollow vertical octagonal shaft 3F (Y=98.46) <-> 1F Crucible Knight West Cliffside (P_04_10_lift_C_bottom, Y=56.0)
- 3F Central Warhawk Rampart running straight North from Rampart Tower:
    * Exterior East roof-jump opening/platform at P_04_05_roof_jump_east (-250.0, 98.5, 145.0)
    * West balcony drop-down ledges descending toward the 2F west cliffside path
    * Mid-Rampart Watchtower (Banished Knight patrol room)
    * East stairs descending to P_04_06_warhawk_to_grafted_2f (-240.0, 82.0, 175.0)
    * North continuation descending cleanly to P_04_08_north_rampart_2f (-268.0, 84.5, 226.0)

Coordinates: Elden Ring meters (X=East, Y=Up, Z=North).
"""
import os
import sys
import math
import bpy
import bmesh

ROOT_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if ROOT_DIR not in sys.path:
    sys.path.insert(0, ROOT_DIR)

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


def _oct_vertices_xz(cx: float, cz: float, apothem: float = 3.5, chamfer: float = 1.3):
    """Return 8 (x, z) vertices of a chamfered octagonal tower in counter-clockwise order."""
    r = apothem
    f = apothem - chamfer
    return [
        (cx + r, cz - f),  # 0: E-S
        (cx + r, cz + f),  # 1: E-N  (edge 0->1 is East face)
        (cx + f, cz + r),  # 2: N-E  (edge 1->2 is NE chamfer)
        (cx - f, cz + r),  # 3: N-W  (edge 2->3 is North face)
        (cx - r, cz + f),  # 4: W-N  (edge 3->4 is NW chamfer)
        (cx - r, cz - f),  # 5: W-S  (edge 4->5 is West face)
        (cx - f, cz - r),  # 6: S-W  (edge 5->6 is SW chamfer)
        (cx + f, cz - r),  # 7: S-E  (edge 6->7 is South face, 7->0 is SE chamfer)
    ]


def _add_polygon_prism(col, name: str, verts_xz, y_bottom: float, y_top: float, mat_key: str = "floor"):
    """Create a solid vertical polygonal prism from y_bottom to y_top (ER coords)."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bot_verts = [bm.verts.new(wb.er_to_bl(x, y_bottom, z)) for (x, z) in verts_xz]
    top_verts = [bm.verts.new(wb.er_to_bl(x, y_top, z)) for (x, z) in verts_xz]
    bm.faces.new(list(reversed(bot_verts)))
    bm.faces.new(top_verts)
    n = len(verts_xz)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((bot_verts[i], bot_verts[j], top_verts[j], top_verts[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    return wb._link_obj(col, obj, mat_key)


def _add_octagonal_spire(col, name: str, verts_xz, cx: float, cz: float, y_base: float, spire_h: float, mat_key: str = "roof_deco"):
    """Create an 8-sided pyramidal roof cap over an octagonal tower."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    base_verts = [bm.verts.new(wb.er_to_bl(x, y_base, z)) for (x, z) in verts_xz]
    apex = bm.verts.new(wb.er_to_bl(cx, y_base + spire_h, cz))
    bm.faces.new(list(reversed(base_verts)))
    n = len(verts_xz)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((base_verts[i], base_verts[j], apex))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    return wb._link_obj(col, obj, mat_key)


def build_rampart_tower(col):
    """
    1. Rampart Tower (3F Grace Room) centered around (-260.53, 98.46, 111.92):
       - Footprint: X=-265.5..-256.5 (9m wide), Z=102.0..118.0 (16m deep)
         Sits cleanly between Elevator C (West, center X=-269.0) and Elevator B (East, center X=-253.0).
       - Doorways:
           * South: P_03_04_rampart_tower_south (-260.5, 98.5, 102.0) -> frac = 5.0/9.0 = 0.5556
           * North: 3F Central Warhawk Rampart (X=-260.5, Z=118.0) -> frac = 0.5556
           * East:  Elevator B SE Shaft (Z=112.0) -> frac = (112-102)/16 = 0.625
           * West:  Elevator C SW Octagonal Shaft (Z=112.0) -> frac = 0.625
       - Foundation massing strictly inside X=-265.5..-256.5 so both shafts stay 100% hollow.
    """
    x_min, x_max = -265.5, -256.5
    z_min, z_max = 102.0, 118.0
    cx = 0.5 * (x_min + x_max)  # -261.0
    cz = 0.5 * (z_min + z_max)  # 110.0
    floor_y = 98.46
    ceil_h = 7.0
    base_y = 56.0

    # Solid foundation core strictly beneath Grace Room footprint (clear of both elevator shafts)
    found_top = floor_y - 0.6
    found_h = found_top - base_y
    wb.add_box(
        col,
        "RT_foundation_core",
        (cx, base_y + 0.5 * found_h, cz),
        (x_max - x_min, found_h, z_max - z_min),
        mat_key="wall",
    )

    # 4 corner buttress piers at Z=102.0 and Z=118.0 (well clear of Z=108.5..115.5 shafts)
    pier_h = 107.5 - base_y
    corners = [
        ("SW", x_min + 0.2, z_min + 0.2),
        ("SE", x_max - 0.2, z_min + 0.2),
        ("NW", x_min + 0.2, z_max - 0.2),
        ("NE", x_max - 0.2, z_max - 0.2),
    ]
    for tag, px, pz in corners:
        wb.add_box(
            col,
            f"RT_corner_pier_{tag}",
            (px, base_y + 0.5 * pier_h, pz),
            (2.2, pier_h, 2.2),
            mat_key="wall",
            rot_y_deg=45.0,
        )

    # Grace Room shell (Y=98.46, H=7.0)
    wb.add_room_shell(
        col,
        "RT_grace_room",
        x_min,
        x_max,
        z_min,
        z_max,
        floor_y,
        ceil_h,
        wall_t=1.0,
        doors={
            "S": (4.0, 5.0, 5.0 / 9.0),
            "N": (4.0, 5.0, 5.0 / 9.0),
            "E": (3.4, 4.5, 10.0 / 16.0),
            "W": (3.4, 4.5, 10.0 / 16.0),
        },
        mat_floor="floor",
        mat_wall="wall",
        has_roof=True,
    )

    # South entry portal threshold at exact Y=98.5 for P_03_04_rampart_tower_south (-260.5, 98.5, 102.0)
    wb.add_floor(col, "P_03_04_south_threshold", -262.6, -258.4, 101.2, 102.6, 98.50, thickness=0.6, mat_key="floor")

    # Interior structural columns (kept clear of Grace and E/W elevator sightlines at Z=112.0)
    col_positions = [
        ("SW", -264.0, 105.5),
        ("SE", -258.0, 105.5),
        ("NW", -264.0, 115.8),
        ("NE", -258.0, 115.8),
    ]
    for tag, px, pz in col_positions:
        wb.add_box(
            col,
            f"RT_inner_col_{tag}",
            (px, floor_y + 0.5 * ceil_h, pz),
            (0.95, ceil_h, 0.95),
            mat_key="wall",
        )

    # Site of Grace marker at exact spec coordinate
    wb.add_grace_marker(col, "rampart_tower", (-260.53, 98.46, 111.92))

    # Upper story parapet ring at Y=106.06
    parapet_y = floor_y + ceil_h + 0.6  # 106.06
    wb.add_battlement_parapet(col, "RT_parapet_S", (x_min, z_min + 0.35), (x_max, z_min + 0.35), parapet_y, wall_h=1.4, merlon_h=1.0, thickness=0.7)
    wb.add_battlement_parapet(col, "RT_parapet_N", (x_min, z_max - 0.35), (x_max, z_max - 0.35), parapet_y, wall_h=1.4, merlon_h=1.0, thickness=0.7)
    wb.add_battlement_parapet(col, "RT_parapet_W", (x_min + 0.35, z_min), (x_min + 0.35, z_max), parapet_y, wall_h=1.4, merlon_h=1.0, thickness=0.7)
    wb.add_battlement_parapet(col, "RT_parapet_E", (x_max - 0.35, z_min), (x_max - 0.35, z_max), parapet_y, wall_h=1.4, merlon_h=1.0, thickness=0.7)

    # Upper belfry story (Y=106.06..111.0) & pitched gothic roof cap (Y=111.0..118.0)
    belfry_h = 4.94
    wb.add_box(
        col,
        "RT_upper_belfry",
        (cx, parapet_y + 0.5 * belfry_h, cz),
        (7.8, belfry_h, 13.8),
        mat_key="wall",
    )
    wb.add_pitched_roof(col, "RT_roof_main_Z", (cx, 111.0, cz), 8.6, 14.6, 7.0, axis="Z", mat_key="roof_deco")
    wb.add_pitched_roof(col, "RT_roof_cross_X", (cx, 111.0, cz), 8.6, 10.0, 5.8, axis="X", mat_key="roof_deco")

    for tag, px, pz in corners:
        wb.add_box(
            col,
            f"RT_pinnacle_{tag}",
            (px, 109.2, pz),
            (1.8, 3.4, 1.8),
            mat_key="roof_deco",
            rot_y_deg=45.0,
        )


def build_elevator_B_se_shaft(col):
    """
    2a. Elevator B (SE Shaft) at (-253.0, Z=112.0):
        - Vertical hollow stone shaft descending from 3F (Y=98.46) down to
          P_04_06_lift_B_bottom (-253.0, 68.0, 112.0) (1F Grafted Scion Hall SW).
        - Footprint: X=-256.5..-249.5 (7m), Z=108.5..115.5 (7m).
        - Doorways:
            * Top (Y=98.46): West doorway shared with Rampart Tower East wall at X=-256.5, Z=112.0.
            * Bottom (Y=68.0): East doorway (4.0m x 4.5m) opening toward 1F Grafted Scion Hall SW.
        - Interactive orange elevator platform, pressure plate, guide rails, and call levers.
    """
    lx_min, lx_max = -256.5, -249.5
    lz_min, lz_max = 108.5, 115.5
    lcx, lcz = -253.0, 112.0
    y_bot = 68.0
    y_top = 98.46
    base_y = 56.0
    shaft_h = y_top - y_bot  # 30.46m
    top_room_h = 6.0

    # Bottom floor slab at exact Y=68.0 & sub-foundation
    wb.add_floor(col, "ElevB_bottom_floor", lx_min, lx_max, lz_min, lz_max, y_bot, thickness=0.6, mat_key="floor")
    sub_h = (y_bot - 0.6) - base_y
    wb.add_box(col, "ElevB_foundation", (lcx, base_y + 0.5 * sub_h, lcz), (7.2, sub_h, 7.2), mat_key="wall")

    # Lower hollow shaft walls (Y=68.0 to Y=98.46)
    # East wall has bottom doorway opening (4.0m x 4.5m) at Y=68.0 toward Zone 06 Grafted Scion Hall SW
    wb.add_wall_with_door(
        col,
        "ElevB_shaft_wall_E",
        (lx_max, lz_min),
        (lx_max, lz_max),
        y_bot,
        shaft_h,
        door_w=4.0,
        door_h=4.5,
        door_offset_frac=0.5,
        thickness=0.8,
        mat_key="wall",
    )
    wb.add_wall_segment(col, "ElevB_shaft_wall_W", (lx_min, lz_min), (lx_min, lz_max), y_bot, shaft_h, 0.8, mat_key="wall")
    wb.add_wall_segment(col, "ElevB_shaft_wall_S", (lx_min, lz_min), (lx_max, lz_min), y_bot, shaft_h, 0.8, mat_key="wall")
    wb.add_wall_segment(col, "ElevB_shaft_wall_N", (lx_min, lz_max), (lx_max, lz_max), y_bot, shaft_h, 0.8, mat_key="wall")

    # Bottom exit vestibule extending East (X=-249.5..-246.5) at exact Y=68.0
    wb.add_room_shell(
        col,
        "ElevB_bottom_vestibule",
        lx_max,
        lx_max + 3.0,
        lcz - 2.5,
        lcz + 2.5,
        y_bot,
        4.8,
        wall_t=0.7,
        open_sides=("W", "E"),
        mat_floor="floor",
        mat_wall="wall",
        has_roof=True,
    )
    wb.add_box(col, "ElevB_vestibule_found", (lx_max + 1.5, base_y + 0.5 * sub_h, lcz), (3.0, sub_h, 5.0), mat_key="wall")

    # Top lift chamber walls (Y=98.46..104.46); West wall is shared with Rampart Tower East wall (already has doorway)
    wb.add_wall_segment(col, "ElevB_top_wall_E", (lx_max, lz_min), (lx_max, lz_max), y_top, top_room_h, 0.8, mat_key="wall")
    wb.add_wall_segment(col, "ElevB_top_wall_S", (lx_min, lz_min), (lx_max, lz_min), y_top, top_room_h, 0.8, mat_key="wall")
    wb.add_wall_segment(col, "ElevB_top_wall_N", (lx_min, lz_max), (lx_max, lz_max), y_top, top_room_h, 0.8, mat_key="wall")

    # Top roof slab & gothic cap
    wb.add_floor(col, "ElevB_top_ceil", lx_min, lx_max + 0.2, lz_min - 0.2, lz_max + 0.2, y_top + top_room_h + 0.6, thickness=0.6, mat_key="wall")
    wb.add_pitched_roof(col, "ElevB_top_roof", (lcx, y_top + top_room_h + 0.6, lcz), 7.2, 7.2, 3.8, axis="X", mat_key="roof_deco")

    # Interactive orange elevator platform at 3F landing (Y=98.46) + center pressure button
    wb.add_floor(col, "ElevB_platform", lx_min + 0.75, lx_max - 0.75, lz_min + 0.75, lz_max - 0.75, y_top, thickness=0.45, mat_key="interactive")
    wb.add_box(col, "ElevB_pressure_plate", (lcx, y_top + 0.08, lcz), (0.95, 0.16, 0.95), mat_key="interactive")

    # Vertical guide rails spanning full shaft (Y=68.0..103.5)
    rail_h = 103.5 - y_bot
    wb.add_box(col, "ElevB_guide_rail_N", (lcx, y_bot + 0.5 * rail_h, lz_max - 0.55), (0.35, rail_h, 0.25), mat_key="interactive")
    wb.add_box(col, "ElevB_guide_rail_S", (lcx, y_bot + 0.5 * rail_h, lz_min + 0.55), (0.35, rail_h, 0.25), mat_key="interactive")

    # Call levers at 3F (inside Grace Room beside East door) and 1F (outside bottom East door)
    wb.add_box(col, "ElevB_call_lever_top", (lx_min - 0.8, y_top + 0.6, lcz - 2.1), (0.45, 1.2, 0.45), mat_key="interactive")
    wb.add_box(col, "ElevB_call_lever_bot", (lx_max + 1.0, y_bot + 0.6, lcz - 2.1), (0.45, 1.2, 0.45), mat_key="interactive")


def build_elevator_C_sw_octagonal_shaft(col):
    """
    2b. Elevator C (SW Octagonal Tower Shaft) at (-269.0, Z=112.0):
        - Vertical hollow octagonal shaft descending from 3F (Y=98.46) down to
          P_04_10_lift_C_bottom (-269.0, 56.0, 112.0) (1F Crucible Knight West Cliffside).
        - Octagon apothem = 3.5m, chamfer = 1.3m (cardinal faces 4.4m wide, diagonals 1.84m).
        - Doorways:
            * Top (Y=98.46): East face (X=-265.5) shared with Rampart Tower West wall doorway.
            * Bottom (Y=56.0): West face (X=-272.5) doorway (4.0m x 4.5m) opening to West Cliffside.
        - Interactive orange octagonal elevator platform, pressure plate, guide rails, and call levers.
    """
    lcx, lcz = -269.0, 112.0
    apothem = 3.5
    chamfer = 1.3
    y_bot = 56.0
    y_top = 98.46
    base_y = 48.0
    shaft_h = y_top - y_bot  # 42.46m
    top_room_h = 6.0

    verts = _oct_vertices_xz(lcx, lcz, apothem=apothem, chamfer=chamfer)
    inner_verts = _oct_vertices_xz(lcx, lcz, apothem=apothem - 0.75, chamfer=chamfer - 0.2)
    roof_verts = _oct_vertices_xz(lcx, lcz, apothem=apothem + 0.35, chamfer=chamfer + 0.1)

    # Bottom octagonal floor slab at exact Y=56.0 & octagonal foundation down to Y=48.0
    _add_polygon_prism(col, "ElevC_bottom_floor", verts, y_bot - 0.6, y_bot, mat_key="floor")
    _add_polygon_prism(col, "ElevC_foundation", verts, base_y, y_bot - 0.6, mat_key="wall")

    # Lower hollow octagonal shaft walls (Y=56.0 to Y=98.46)
    # Face index 4 (v4 -> v5) is the West face (X=-272.5) -> doorway at Y=56.0 (4.0m x 4.5m)
    face_names = ["E", "NE", "N", "NW", "W", "SW", "S", "SE"]
    for i in range(8):
        p1 = verts[i]
        p2 = verts[(i + 1) % 8]
        fname = face_names[i]
        if fname == "W":
            wb.add_wall_with_door(
                col,
                f"ElevC_shaft_wall_{fname}",
                p1,
                p2,
                y_bot,
                shaft_h,
                door_w=4.0,
                door_h=4.5,
                door_offset_frac=0.5,
                thickness=0.8,
                mat_key="wall",
            )
        else:
            wb.add_wall_segment(col, f"ElevC_shaft_wall_{fname}", p1, p2, y_bot, shaft_h, 0.8, mat_key="wall")

    # Bottom West cliffside exit landing at exact Y=56.0 (X=-275.5..-272.5, Z=109.6..114.4)
    wb.add_floor(col, "ElevC_bottom_cliff_landing", lcx - apothem - 3.0, lcx - apothem, lcz - 2.4, lcz + 2.4, y_bot, thickness=0.6, mat_key="floor")
    sub_c_h = (y_bot - 0.6) - base_y
    wb.add_box(col, "ElevC_bottom_cliff_found", (lcx - apothem - 1.5, base_y + 0.5 * sub_c_h, lcz), (3.0, sub_c_h, 4.8), mat_key="wall")

    # Top octagonal chamber walls (Y=98.46..104.46); East face is shared with Rampart Tower West wall doorway
    for i in range(8):
        fname = face_names[i]
        if fname == "E":
            continue
        p1 = verts[i]
        p2 = verts[(i + 1) % 8]
        wb.add_wall_segment(col, f"ElevC_top_wall_{fname}", p1, p2, y_top, top_room_h, 0.8, mat_key="wall")

    # Octagonal ceiling slab & conical spire roof cap
    ceil_top = y_top + top_room_h + 0.6
    _add_polygon_prism(col, "ElevC_top_ceil", roof_verts, y_top + top_room_h, ceil_top, mat_key="wall")
    _add_octagonal_spire(col, "ElevC_top_spire", roof_verts, lcx, lcz, ceil_top, spire_h=5.2, mat_key="roof_deco")

    # Interactive orange octagonal elevator platform at 3F landing (Y=98.46) + center pressure plate
    _add_polygon_prism(col, "ElevC_platform", inner_verts, y_top - 0.45, y_top, mat_key="interactive")
    wb.add_box(col, "ElevC_pressure_plate", (lcx, y_top + 0.08, lcz), (0.95, 0.16, 0.95), mat_key="interactive")

    # Vertical guide rails spanning full octagonal shaft (Y=56.0..103.5)
    rail_h = 103.5 - y_bot
    wb.add_box(col, "ElevC_guide_rail_N", (lcx, y_bot + 0.5 * rail_h, lcz + apothem - 0.55), (0.35, rail_h, 0.25), mat_key="interactive")
    wb.add_box(col, "ElevC_guide_rail_S", (lcx, y_bot + 0.5 * rail_h, lcz - apothem + 0.55), (0.35, rail_h, 0.25), mat_key="interactive")

    # Call levers at 3F (inside Grace Room beside West door) and 1F (outside bottom West door)
    wb.add_box(col, "ElevC_call_lever_top", (lcx + apothem + 0.8, y_top + 0.6, lcz - 2.1), (0.45, 1.2, 0.45), mat_key="interactive")
    wb.add_box(col, "ElevC_call_lever_bot", (lcx - apothem - 1.0, y_bot + 0.6, lcz - 2.1), (0.45, 1.2, 0.45), mat_key="interactive")


def build_warhawk_rampart_and_west_ledges(col):
    """
    3. 3F Central Warhawk Rampart (straight curtain wall running North from Rampart Tower):
       - Straight elevated deck from Z=118.0 to Z=172.0, X=-266.0..-255.0 (11m wide, centered at X=-260.5),
         at Y=98.46, solid curtain wall massing down to Y=65.0.
       - Stormhawk ambush perches & explosive barrel clusters.
       - Exterior East roof-jump opening/stair platform at P_04_05_roof_jump_east (-250.0, 98.5, 145.0).
       - West balcony & stepped drop-down ledges (5.5m per drop, < 6.5m safe_drop_h) descending toward
         the 2F west cliffside path (Y=98.46 -> 93.0 -> 87.5 -> 82.0).
    """
    floor_y = 98.46
    base_y = 65.0
    mass_h = (floor_y - 0.6) - base_y

    # Straight main Warhawk Rampart deck (Z=118.0..172.0, X=-266.0..-255.0)
    wb.add_floor(col, "WarhawkRampart_deck", -266.0, -255.0, 118.0, 172.0, floor_y, thickness=0.6, mat_key="floor")
    wb.add_box(col, "WarhawkRampart_mass", (-260.5, base_y + 0.5 * mass_h, 145.0), (11.0, mass_h, 54.0), mat_key="wall")

    # External buttress ribs along West and East curtain wall faces
    for idx, bz in enumerate((126.0, 138.0, 150.0, 162.0)):
        wb.add_box(col, f"WarhawkRampart_buttress_W_{idx}", (-266.8, base_y + 0.5 * (mass_h + 1.0), bz), (1.8, mass_h + 1.0, 2.2), mat_key="wall")
        wb.add_box(col, f"WarhawkRampart_buttress_E_{idx}", (-254.2, base_y + 0.5 * (mass_h - 1.5), bz), (1.6, mass_h - 1.5, 2.0), mat_key="wall")

    # Crenellated battlements on West edge (4m opening at Z=154.0..158.0 for West balcony drop-down)
    wb.add_battlement_parapet(col, "WarhawkRampart_parapet_W_south", (-265.65, 118.0), (-265.65, 154.0), floor_y, wall_h=1.2, merlon_h=0.9, thickness=0.7)
    wb.add_battlement_parapet(col, "WarhawkRampart_parapet_W_north", (-265.65, 158.0), (-265.65, 172.0), floor_y, wall_h=1.2, merlon_h=0.9, thickness=0.7)

    # Crenellated battlements on East edge (5m opening at Z=142.5..147.5 for P_04_05_roof_jump_east)
    wb.add_battlement_parapet(col, "WarhawkRampart_parapet_E_south", (-255.35, 118.0), (-255.35, 142.5), floor_y, wall_h=1.2, merlon_h=0.9, thickness=0.7)
    wb.add_battlement_parapet(col, "WarhawkRampart_parapet_E_north", (-255.35, 147.5), (-255.35, 172.0), floor_y, wall_h=1.2, merlon_h=0.9, thickness=0.7)

    # Exterior East roof-jump opening/platform at P_04_05_roof_jump_east (-250.0, 98.5, 145.0)
    wb.add_floor(col, "RoofJump_east_platform", -255.0, -249.2, 142.5, 147.5, 98.50, thickness=0.6, mat_key="roof_walk")
    wb.add_floor(col, "RoofJump_wood_lip", -250.6, -249.2, 143.0, 147.0, 98.50, thickness=0.22, mat_key="wood")
    for tag, cz in (("S", 143.2), ("N", 146.8)):
        wb.add_box(col, f"RoofJump_corbel_{tag}", (-252.4, floor_y - 1.5, cz), (4.8, 2.4, 0.9), mat_key="wall")
        wb.add_box(col, f"RoofJump_pier_{tag}", (-255.0, floor_y + 1.0, cz), (0.9, 2.0, 0.9), mat_key="wall")

    # (b) West balcony & drop-down ledges toward the 2F west cliffside path
    # Cantilevered West balcony at Y=98.46 (X=-270.0..-266.0, Z=153.5..159.0)
    wb.add_floor(col, "WestBalcony_deck", -270.0, -266.0, 153.5, 159.0, floor_y, thickness=0.6, mat_key="floor")
    wb.add_wall_segment(col, "WestBalcony_rail_S", (-270.0, 153.75), (-266.0, 153.75), floor_y, 1.1, 0.5, mat_key="wall")
    wb.add_wall_segment(col, "WestBalcony_rail_W", (-269.75, 153.5), (-269.75, 157.0), floor_y, 0.75, 0.5, mat_key="wall")  # broken low jump parapet
    for tag, cz in (("S", 154.2), ("N", 158.3)):
        wb.add_box(col, f"WestBalcony_corbel_{tag}", (-268.0, floor_y - 1.6, cz), (4.0, 2.6, 0.9), mat_key="wall")

    # Stepped drop-down ledges along the West cliffside (each drop <= 5.5m < 6.5m safe_drop_h)
    ledges = [
        ("WestDrop_ledge1", -273.5, -269.2, 158.5, 163.5, 93.0, "floor"),
        ("WestDrop_ledge2", -275.0, -270.2, 163.5, 169.5, 87.5, "wood"),
        ("WestDrop_ledge3_2f", -275.8, -270.2, 169.5, 176.5, 82.0, "floor"),
    ]
    for name, x0, x1, z0, z1, ly, mkey in ledges:
        wb.add_floor(col, name, x0, x1, z0, z1, ly, thickness=0.6, mat_key=mkey)
        lh = (ly - 0.6) - base_y
        wb.add_box(col, f"{name}_support", (0.5 * (x0 + x1), base_y + 0.5 * lh, 0.5 * (z0 + z1)), (x1 - x0 - 0.3, lh, z1 - z0 - 0.3), mat_key="cliff")
    # Low cliffside lip on lowest 2F landing
    wb.add_wall_segment(col, "WestDrop_ledge3_lip_W", (-275.5, 169.5), (-275.5, 174.0), 82.0, 0.8, 0.5, mat_key="wall")

    # Stormhawk ambush perches (raised wooden roosts)
    perches = [
        ("perch_1", -263.8, 129.0, 3.0, 2.4, 1.8),
        ("perch_2", -257.2, 151.0, 3.0, 2.4, 1.8),
        ("perch_3", -263.8, 164.0, 3.2, 2.6, 2.0),
    ]
    for tag, px, pz, sx, sz, ph in perches:
        wb.add_box(col, f"Stormhawk_{tag}_base", (px, floor_y + 0.5 * ph, pz), (sx, ph, sz), mat_key="wood")
        wb.add_box(col, f"Stormhawk_{tag}_roost", (px, floor_y + ph + 0.15, pz), (sx + 0.3, 0.3, sz + 0.3), mat_key="wood")

    # Explosive barrel clusters on low wooden pallets along the rampart
    barrel_clusters = [
        ("cluster_1", -258.8, 132.0),
        ("cluster_2", -261.5, 148.5),
        ("cluster_3", -258.2, 162.5),
    ]
    for tag, cx, cz in barrel_clusters:
        wb.add_floor(col, f"Barrel_{tag}_pallet", cx - 1.3, cx + 1.3, cz - 1.3, cz + 1.3, floor_y + 0.18, thickness=0.18, mat_key="wood")
        offsets = [(-0.45, -0.4), (0.45, -0.35), (0.0, 0.45)]
        for i, (ox, oz) in enumerate(offsets):
            wb.add_cylinder(
                col,
                f"Barrel_{tag}_{i}",
                (cx + ox, floor_y + 0.18 + 0.48, cz + oz),
                radius=0.36,
                height=0.96,
                segments=10,
                mat_key="interactive",
            )


def build_mid_watchtower_and_descents(col):
    """
    4. Mid-Rampart Watchtower & Descents:
       - Watchtower: X=-270.0..-252.0, Z=172.0..188.0 (Banished Knight patrol room), floor Y=98.46, H=7.0.
       - (a) East descending staircase to P_04_06_warhawk_to_grafted_2f (-240.0, 82.0, 175.0).
       - (c) North continuation descending cleanly from Y=98.46 down to Y=84.50 at
             P_04_08_north_rampart_2f (-268.0, 84.5, 226.0) (connecting to Zone 08's 2F North Wing Rampart).
    """
    floor_y = 98.46
    ceil_h = 7.0
    base_y = 65.0
    wx_min, wx_max = -270.0, -252.0
    wz_min, wz_max = 172.0, 188.0
    wcx = 0.5 * (wx_min + wx_max)  # -261.0
    wcz = 0.5 * (wz_min + wz_max)  # 180.0

    # Watchtower solid foundation down to Y=65.0
    w_found_h = (floor_y - 0.6) - base_y
    wb.add_box(col, "Watchtower_foundation", (wcx, base_y + 0.5 * w_found_h, wcz), (18.0, w_found_h, 16.0), mat_key="wall")

    # Watchtower Banished Knight Patrol Room shell
    # South & North doorways aligned to X=-260.5 -> frac = (-260.5 - -270)/18 = 9.5/18 = 0.5278
    # East doorway at Z=185.0 -> frac = (185 - 172)/16 = 0.8125
    wb.add_room_shell(
        col,
        "Watchtower_room",
        wx_min,
        wx_max,
        wz_min,
        wz_max,
        floor_y,
        ceil_h,
        wall_t=1.0,
        doors={
            "S": (4.0, 5.0, 9.5 / 18.0),
            "N": (4.0, 5.0, 9.5 / 18.0),
            "E": (3.6, 4.5, 0.8125),
        },
        mat_floor="floor",
        mat_wall="wall",
        has_roof=True,
    )

    for tag, px, pz in (("NW", -266.0, 184.0), ("SW", -266.0, 176.0), ("NE", -256.0, 184.0), ("SE", -256.0, 176.0)):
        wb.add_box(col, f"Watchtower_pillar_{tag}", (px, floor_y + 0.5 * ceil_h, pz), (1.0, ceil_h, 1.0), mat_key="wall")
    wb.add_box(col, "Watchtower_hearth_W", (-268.6, floor_y + 1.8, 180.0), (1.4, 3.6, 4.2), mat_key="wall")

    wt_top = floor_y + ceil_h + 0.6  # 106.06
    wb.add_battlement_parapet(col, "Watchtower_parapet_S", (wx_min, wz_min + 0.35), (wx_max, wz_min + 0.35), wt_top, wall_h=1.2, merlon_h=0.9, thickness=0.7)
    wb.add_battlement_parapet(col, "Watchtower_parapet_N", (wx_min, wz_max - 0.35), (wx_max, wz_max - 0.35), wt_top, wall_h=1.2, merlon_h=0.9, thickness=0.7)
    wb.add_battlement_parapet(col, "Watchtower_parapet_W", (wx_min + 0.35, wz_min), (wx_min + 0.35, wz_max), wt_top, wall_h=1.2, merlon_h=0.9, thickness=0.7)
    wb.add_battlement_parapet(col, "Watchtower_parapet_E", (wx_max - 0.35, wz_min), (wx_max - 0.35, wz_max), wt_top, wall_h=1.2, merlon_h=0.9, thickness=0.7)
    wb.add_pitched_roof(col, "Watchtower_roof", (wcx, wt_top + 0.4, wcz), 16.0, 14.0, 6.8, axis="Z", mat_key="roof_deco")

    # --- (a) East/Down Staircase to P_04_06_warhawk_to_grafted_2f (-240.0, 82.0, 175.0) ---
    wb.add_floor(col, "GraftedStair_top_landing", -252.0, -248.4, 183.0, 187.0, floor_y, thickness=0.6, mat_key="floor")
    wb.add_wall_segment(col, "GraftedStair_top_rail_N", (-252.0, 187.0), (-248.4, 187.0), floor_y, 1.3, 0.5, mat_key="wall")
    wb.add_wall_segment(col, "GraftedStair_top_rail_E", (-248.4, 183.0), (-248.4, 187.0), floor_y, 1.3, 0.5, mat_key="wall")
    wb.add_box(col, "GraftedStair_top_pier", (-250.2, base_y + 0.5 * w_found_h, 185.0), (3.4, w_found_h, 3.8), mat_key="wall")

    mid_y = 89.5
    wb.add_stairs(
        col,
        "GraftedStair_flight1",
        (-250.2, floor_y, 183.0),
        (-250.2, mid_y, 172.0),
        width=3.4,
        step_h=0.25,
        mat_key="stairs",
        add_rails=True,
    )

    wb.add_floor(col, "GraftedStair_mid_landing", -252.0, -248.4, 168.5, 172.0, mid_y, thickness=0.6, mat_key="floor")
    wb.add_wall_segment(col, "GraftedStair_mid_rail_S", (-252.0, 168.5), (-248.4, 168.5), mid_y, 1.3, 0.5, mat_key="wall")
    mid_pier_h = (mid_y - 0.6) - base_y
    wb.add_box(col, "GraftedStair_mid_pier", (-250.2, base_y + 0.5 * mid_pier_h, 170.25), (3.4, mid_pier_h, 3.4), mat_key="wall")

    grafted_y = 82.0
    wb.add_stairs(
        col,
        "GraftedStair_flight2",
        (-248.4, mid_y, 170.3),
        (-240.5, grafted_y, 175.0),
        width=3.6,
        step_h=0.25,
        mat_key="stairs",
        add_rails=True,
    )

    wb.add_floor(col, "GraftedPortal_landing", -241.0, -238.0, 172.8, 177.2, grafted_y, thickness=0.6, mat_key="floor")
    g_pier_h = (grafted_y - 0.6) - base_y
    wb.add_box(col, "GraftedPortal_foundation", (-239.5, base_y + 0.5 * g_pier_h, 175.0), (3.0, g_pier_h, 4.4), mat_key="wall")
    wb.add_wall_with_door(
        col,
        "P_04_06_warhawk_to_grafted_2f_arch",
        (-240.0, 172.5),
        (-240.0, 177.5),
        grafted_y,
        5.8,
        door_w=3.6,
        door_h=4.5,
        door_offset_frac=0.5,
        thickness=0.9,
        mat_key="wall",
    )

    # --- (c) North Rampart Continuation descending cleanly to P_04_08_north_rampart_2f (-268.0, 84.5, 226.0) ---
    # Upper North Rampart Deck (Z=188.0..195.0, X=-266.0..-255.0, Y=98.46)
    wb.add_floor(col, "NorthRampart_upper_deck", -266.0, -255.0, 188.0, 195.0, floor_y, thickness=0.6, mat_key="floor")
    wb.add_box(col, "NorthRampart_upper_mass", (-260.5, base_y + 0.5 * w_found_h, 191.5), (11.0, w_found_h, 7.0), mat_key="wall")
    wb.add_battlement_parapet(col, "NorthRampart_parapet_W1", (-265.65, 188.0), (-265.65, 195.0), floor_y, wall_h=1.2, merlon_h=0.9, thickness=0.7)
    wb.add_battlement_parapet(col, "NorthRampart_parapet_E1", (-255.35, 188.0), (-255.35, 195.0), floor_y, wall_h=1.2, merlon_h=0.9, thickness=0.7)

    # Flight 1: Wide stone steps going North from Y=98.46 down to Y=91.5 (Z=195.0..208.0)
    bastion_y = 91.5
    wb.add_stairs(
        col,
        "NorthDescent_flight1_steps",
        (-260.5, floor_y, 195.0),
        (-260.5, bastion_y, 208.0),
        width=6.0,
        step_h=0.25,
        mat_key="stairs",
        add_rails=True,
    )
    sub1_h = (bastion_y - 0.6) - base_y
    wb.add_box(col, "NorthDescent_flight1_mass", (-260.5, base_y + 0.5 * sub1_h, 201.5), (11.0, sub1_h, 13.0), mat_key="wall")
    wb.add_ramp(col, "NorthRampart_parapet_W_slope", (-265.65, floor_y + 1.4, 195.0), (-265.65, bastion_y + 1.4, 208.0), width=0.8, thickness=2.2, mat_key="wall")
    wb.add_ramp(col, "NorthRampart_parapet_E_slope", (-255.35, floor_y + 1.4, 195.0), (-255.35, bastion_y + 1.4, 208.0), width=0.8, thickness=2.2, mat_key="wall")

    # Mid Bastion Terrace (Z=208.0..214.0, X=-270.6..-255.0, Y=91.5) shifting cleanly West to X=-268.0
    wb.add_floor(col, "NorthBastion_terrace_deck", -270.6, -255.0, 208.0, 214.0, bastion_y, thickness=0.6, mat_key="floor")
    wb.add_box(col, "NorthBastion_terrace_mass", (-262.8, base_y + 0.5 * sub1_h, 211.0), (15.6, sub1_h, 6.0), mat_key="wall")
    wb.add_battlement_parapet(col, "NorthBastion_parapet_E", (-255.35, 208.0), (-255.35, 214.0), bastion_y, wall_h=1.2, merlon_h=0.9, thickness=0.7)
    wb.add_battlement_parapet(col, "NorthBastion_parapet_N_east", (-265.4, 213.65), (-255.0, 213.65), bastion_y, wall_h=1.2, merlon_h=0.9, thickness=0.7)
    wb.add_battlement_parapet(col, "NorthBastion_parapet_W", (-270.25, 208.0), (-270.25, 214.0), bastion_y, wall_h=1.2, merlon_h=0.9, thickness=0.7)
    wb.add_battlement_parapet(col, "NorthBastion_parapet_S_west", (-270.6, 208.35), (-266.0, 208.35), bastion_y, wall_h=1.2, merlon_h=0.9, thickness=0.7)

    # Flight 2: Straight stone steps going North along X=-268.0 from Y=91.5 down to Y=84.5 (Z=214.0..224.0)
    exit_y = 84.5
    wb.add_stairs(
        col,
        "NorthDescent_flight2_steps",
        (-268.0, bastion_y, 214.0),
        (-268.0, exit_y, 224.0),
        width=4.4,
        step_h=0.25,
        mat_key="stairs",
        add_rails=True,
    )
    sub2_h = (exit_y - 0.6) - base_y
    wb.add_box(col, "NorthDescent_flight2_mass", (-268.0, base_y + 0.5 * sub2_h, 219.0), (5.2, sub2_h, 10.0), mat_key="wall")

    # Portal Exit Landing & Gateway at P_04_08_north_rampart_2f (-268.0, 84.5, 226.0)
    wb.add_floor(col, "NorthExit_portal_landing", -270.6, -265.4, 223.8, 228.0, exit_y, thickness=0.6, mat_key="floor")
    wb.add_box(col, "NorthExit_portal_foundation", (-268.0, base_y + 0.5 * sub2_h, 225.9), (5.4, sub2_h, 4.4), mat_key="wall")
    wb.add_wall_with_door(
        col,
        "P_04_08_north_rampart_2f_gate",
        (-270.6, 226.0),
        (-265.4, 226.0),
        exit_y,
        6.0,
        door_w=4.0,
        door_h=4.5,
        door_offset_frac=0.5,
        thickness=0.9,
        mat_key="wall",
    )


def main():
    col = wb.reset_scene("zone_04")
    build_rampart_tower(col)
    build_elevator_B_se_shaft(col)
    build_elevator_C_sw_octagonal_shaft(col)
    build_warhawk_rampart_and_west_ledges(col)
    build_mid_watchtower_and_descents(col)

    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "stormveil")
    wb.export_zone(
        "zone_04",
        out_dir,
        portals_verified=[
            "P_03_04_rampart_tower_south",
            "P_04_05_roof_jump_east",
            "P_04_06_lift_B_bottom",
            "P_04_10_lift_C_bottom",
            "P_04_06_warhawk_to_grafted_2f",
            "P_04_08_north_rampart_2f",
        ],
        runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "stormveil"),
    )


if __name__ == "__main__":
    main()
