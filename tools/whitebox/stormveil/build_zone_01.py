"""
Zone 01: Castleward Tunnel, Margit's Bridge Arena, and Stormveil Main Gate Approach.
Stormveil Castle (m10_00_00_00) Architectural Whitebox — Blender 5.3.0.

All coordinates are in Elden Ring meters (X=East, Y=Up, Z=North).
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

ZONE_ID = "zone_01"
ZONES_DIR = os.path.join(wb_repo_root(), "assets", "architecture", "stormveil")


def add_arched_tunnel(col, name, center_er, length, width, wall_h, arch_r,
                      wall_t=1.2, yaw_deg=0.0, segments=12, mat_key="wall"):
    """
    Build a barrel-vaulted arched stone tunnel aligned along local X (rotated by yaw_deg).
    center_er is the floor-level center (cx, floor_y, cz) in Elden Ring coordinates.
    """
    cx, fy, cz = map(float, center_er)
    hl = length * 0.5
    hw = width * 0.5

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()

    # Build extruded cross-section profile around the arch (left wall -> vault -> right wall)
    # Local Blender coords: x = along tunnel, y = across width, z = height above floor_y
    inner_pts = [(-hw, 0.0), (-hw, wall_h)]
    outer_pts = [(-(hw + wall_t), 0.0), (-(hw + wall_t), wall_h)]

    for i in range(1, segments):
        ang = math.pi * (1.0 - i / segments)  # pi -> 0 (left to right)
        iy = -math.cos(ang) * hw
        iz = wall_h + math.sin(ang) * arch_r
        oy = -math.cos(ang) * (hw + wall_t)
        oz = wall_h + math.sin(ang) * (arch_r + wall_t)
        inner_pts.append((iy, iz))
        outer_pts.append((oy, oz))

    inner_pts.extend([(hw, wall_h), (hw, 0.0)])
    outer_pts.extend([(hw + wall_t, wall_h), (hw + wall_t, 0.0)])

    n = len(inner_pts)
    # Create ring vertices at x = -hl and x = +hl
    ring_neg_in = [bm.verts.new((-hl, y, z)) for (y, z) in inner_pts]
    ring_neg_out = [bm.verts.new((-hl, y, z)) for (y, z) in outer_pts]
    ring_pos_in = [bm.verts.new((hl, y, z)) for (y, z) in inner_pts]
    ring_pos_out = [bm.verts.new((hl, y, z)) for (y, z) in outer_pts]

    for i in range(n - 1):
        # Inner vault face
        bm.faces.new((ring_neg_in[i], ring_pos_in[i], ring_pos_in[i + 1], ring_neg_in[i + 1]))
        # Outer vault face
        bm.faces.new((ring_neg_out[i], ring_neg_out[i + 1], ring_pos_out[i + 1], ring_pos_out[i]))
        # Front cap (-hl)
        bm.faces.new((ring_neg_out[i], ring_neg_in[i], ring_neg_in[i + 1], ring_neg_out[i + 1]))
        # Back cap (+hl)
        bm.faces.new((ring_pos_in[i], ring_pos_out[i], ring_pos_out[i + 1], ring_pos_in[i + 1]))

    # Bottom wall bases (left & right feet)
    bm.faces.new((ring_neg_out[0], ring_pos_out[0], ring_pos_in[0], ring_neg_in[0]))
    bm.faces.new((ring_neg_in[-1], ring_pos_in[-1], ring_pos_out[-1], ring_neg_out[-1]))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = wb.er_to_bl(cx, fy, cz)
    if yaw_deg != 0.0:
        obj.rotation_euler = (0.0, 0.0, math.radians(yaw_deg))
    return wb._link_obj(col, obj, mat_key)


def add_arch_portal_wall(col, name, center_er, total_w, total_h, open_w, spring_h, arch_r,
                         thickness=3.0, yaw_deg=0.0, segments=10, mat_key="wall"):
    """
    Build a solid rectangular gatehouse wall with a semi-circular arched opening.
    center_er is the floor-level center (cx, floor_y, cz). Wall runs along local Y, thickness along local X.
    """
    cx, fy, cz = map(float, center_er)
    ht = thickness * 0.5
    hw_tot = total_w * 0.5
    hw_open = open_w * 0.5

    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()

    # Left and right solid piers up to total_h
    pier_w = hw_tot - hw_open
    if pier_w > 0.1:
        for sign in (-1.0, 1.0):
            py = sign * (hw_open + pier_w * 0.5)
            mat_p = Matrix.Translation((0.0, py, total_h * 0.5)) @ Matrix.Diagonal((thickness, pier_w, total_h, 1.0))
            bmesh.ops.create_cube(bm, size=1.0, matrix=mat_p)

    # Spandrel blocks above the arch from spring_h to total_h
    pts_arch = []
    for i in range(segments + 1):
        ang = math.pi * (1.0 - i / segments)
        ay = -math.cos(ang) * hw_open
        az = spring_h + math.sin(ang) * arch_r
        pts_arch.append((ay, az))

    for i in range(segments):
        y0, z0 = pts_arch[i]
        y1, z1 = pts_arch[i + 1]
        # Build a clean prism between (y0, z0)-(y1, z1) up to z = total_h
        v0 = bm.verts.new((-ht, y0, z0))
        v1 = bm.verts.new((-ht, y1, z1))
        v2 = bm.verts.new((-ht, y1, total_h))
        v3 = bm.verts.new((-ht, y0, total_h))
        v4 = bm.verts.new((ht, y0, z0))
        v5 = bm.verts.new((ht, y1, z1))
        v6 = bm.verts.new((ht, y1, total_h))
        v7 = bm.verts.new((ht, y0, total_h))
        bm.faces.new((v0, v1, v2, v3))
        bm.faces.new((v5, v4, v7, v6))
        bm.faces.new((v0, v4, v5, v1))
        bm.faces.new((v3, v2, v6, v7))
        if i == 0:
            bm.faces.new((v4, v0, v3, v7))
        if i == segments - 1:
            bm.faces.new((v1, v5, v6, v2))

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = wb.er_to_bl(cx, fy, cz)
    if yaw_deg != 0.0:
        obj.rotation_euler = (0.0, 0.0, math.radians(yaw_deg))
    return wb._link_obj(col, obj, mat_key)


def build_castleward_tunnel(col):
    """
    1. Castleward Tunnel Grace at (36.40, -11.28, 6.65):
    Arched stone tunnel chamber (~18m long x 6m wide x 6m high) with rocky cliff enclosure and Grace marker.
    Oriented along the NE-SW approach axis (yaw = 41 deg).
    """
    gx, gy, gz = 36.40, -11.28, 6.65
    yaw_deg = 41.0
    yaw_rad = math.radians(yaw_deg)
    ux, uz = math.cos(yaw_rad), math.sin(yaw_rad)  # NE direction (+local X)
    rx, rz = -uz, ux                               # NW perpendicular (+local Y)

    # Walkable stone floor slab through the 18m tunnel + short NE/SW aprons (22m total)
    wb.add_box(
        col, "Tunnel_Floor",
        (gx, gy - 0.4, gz),
        (22.0, 0.8, 7.6),
        mat_key="floor",
        rot_y_deg=yaw_deg,
    )
    # Solid cliff foundation below tunnel down to Y=-35
    wb.add_box(
        col, "Tunnel_Foundation_Cliff",
        (gx, 0.5 * (gy - 0.8 + -35.0), gz),
        (26.0, (gy - 0.8) - (-35.0), 16.0),
        mat_key="cliff",
        rot_y_deg=yaw_deg,
    )

    # Main 18m x 6m x 6m arched stone barrel vault (3.0m walls + 3.0m semi-circular arch = 6.0m crown)
    add_arched_tunnel(
        col, "Castleward_Tunnel_Vault",
        (gx, gy, gz),
        length=18.0, width=6.0, wall_h=3.0, arch_r=3.0,
        wall_t=1.2, yaw_deg=yaw_deg, segments=12, mat_key="wall",
    )

    # Structural stone arch ribs inside the tunnel (5 ribs spaced every 4m)
    for idx, d in enumerate((-8.0, -4.0, 0.0, 4.0, 8.0)):
        px, pz = gx + ux * d, gz + uz * d
        add_arched_tunnel(
            col, f"Tunnel_Rib_{idx}",
            (px, gy, pz),
            length=0.7, width=5.6, wall_h=2.9, arch_r=2.8,
            wall_t=0.5, yaw_deg=yaw_deg, segments=10, mat_key="wall",
        )

    # Rocky cliff enclosure wrapping the north/south flanks and roof of the tunnel
    wb.add_box(
        col, "Tunnel_Cliff_Overburden",
        (gx, gy + 10.5, gz),
        (20.0, 7.0, 18.0),
        mat_key="cliff",
        rot_y_deg=yaw_deg,
    )
    for sign, tag in ((-1, "SE"), (1, "NW")):
        ox = rx * 7.8 * sign
        oz = rz * 7.8 * sign
        wb.add_box(
            col, f"Tunnel_Cliff_Flank_{tag}",
            (gx + ox, gy + 5.0, gz + oz),
            (22.0, 18.0, 7.0),
            mat_key="cliff",
            rot_y_deg=yaw_deg,
        )

    # NE entrance stone portal framing
    ne_x, ne_z = gx + ux * 9.3, gz + uz * 9.3
    add_arch_portal_wall(
        col, "Tunnel_NE_Portal",
        (ne_x, gy, ne_z),
        total_w=10.0, total_h=8.5, open_w=6.0, spring_h=3.0, arch_r=3.0,
        thickness=1.4, yaw_deg=yaw_deg, mat_key="wall",
    )

    # Site of Grace: Castleward Tunnel
    wb.add_grace_marker(col, "castleward_tunnel", (gx, gy, gz))


def build_cliffside_road(col):
    """
    2. Ascending cliffside stone road from Castleward Tunnel (36.4, -11.28, 6.65)
    curving southwest to Margit's Fog Gate at (8.0, -3.5, -18.0) with low stone parapets
    and cliff massing below, plus seamless transition onto Margit's Bridge deck at X=8.0, Y=-1.52.
    """
    # Waypoints from tunnel SW mouth (29.6, -11.28, 0.7) curving SW to Fog Gate forecourt
    waypoints = [
        (29.6, -11.28,  0.7),
        (25.2,  -9.60, -3.8),
        (20.6,  -7.60, -9.2),
        (16.2,  -5.50, -14.2),
        (12.2,  -3.50, -18.0),
    ]
    road_w = 7.2

    for i in range(len(waypoints) - 1):
        p0 = waypoints[i]
        p1 = waypoints[i + 1]
        dx, dy, dz = p1[0] - p0[0], p1[1] - p0[1], p1[2] - p0[2]
        horiz = math.hypot(dx, dz)
        ux, uz = dx / horiz, dz / horiz
        # Perpendicular right/left vectors
        rx, rz = -uz, ux
        # Extend segment slightly on both ends to prevent corner wedges on bends
        ext = 0.6
        s_pt = (p0[0] - ux * ext, p0[1] - dy * (ext / horiz), p0[2] - uz * ext)
        e_pt = (p1[0] + ux * ext, p1[1] + dy * (ext / horiz), p1[2] + uz * ext)

        wb.add_ramp(col, f"CliffRoad_Seg_{i}", s_pt, e_pt, width=road_w, thickness=0.9, mat_key="floor")

        # Low stone parapets on both sides of the road
        for sign, tag in ((-1, "Inner"), (1, "Outer")):
            off = (road_w * 0.5 + 0.35) * sign
            ps = (p0[0] + rx * off, p0[1] + 1.15, p0[2] + rz * off)
            pe = (p1[0] + rx * off, p1[1] + 1.15, p1[2] + rz * off)
            wb.add_ramp(col, f"CliffRoad_Parapet_{i}_{tag}", ps, pe, width=0.7, thickness=1.6, mat_key="wall")

        # Cliff massing underneath each road segment extending down to Y=-35
        mx = 0.5 * (p0[0] + p1[0])
        mz = 0.5 * (p0[2] + p1[2])
        top_cliff = min(p0[1], p1[1]) - 0.6
        cliff_h = top_cliff - (-35.0)
        yaw = math.degrees(math.atan2(dz, dx))
        wb.add_box(
            col, f"CliffRoad_SubCliff_{i}",
            (mx, -35.0 + 0.5 * cliff_h, mz),
            (horiz + 2.5, cliff_h, road_w + 5.0),
            mat_key="cliff",
            rot_y_deg=yaw,
        )

        # Towering cliff wall on the NW (inner/right-hand when going SW: -rx, -rz -> check!)
        # Going SW: dx<0, dz<0 -> rx = -uz > 0 (East), rz = ux < 0 (South) => +r is SE (cliff drop), -r is NW (cliff wall)
        nw_x = mx - rx * (road_w * 0.5 + 4.0)
        nw_z = mz - rz * (road_w * 0.5 + 4.0)
        wb.add_box(
            col, f"CliffRoad_NW_CliffWall_{i}",
            (nw_x, 0.5 * (p0[1] + p1[1]) + 7.5, nw_z),
            (horiz + 3.0, 22.0, 7.5),
            mat_key="cliff",
            rot_y_deg=yaw,
        )

    # Fog Gate Forecourt Landing at Y = -3.5 around (8.0..14.0, -3.5, -23.5..-14.0)
    wb.add_floor(col, "FogGate_Forecourt", 8.0, 14.5, -23.5, -14.0, top_y=-3.5, thickness=1.2, mat_key="floor")
    wb.add_box(
        col, "FogGate_Forecourt_Cliff",
        (11.25, 0.5 * (-4.7 + -35.0), -18.75),
        (10.0, (-4.7) - (-35.0), 14.0),
        mat_key="cliff",
    )
    # Low parapets framing the Fog Gate forecourt
    wb.add_wall_segment(col, "FogGate_Parapet_S", (8.0, -23.5), (14.5, -23.5), -3.5, 1.2, 0.7, mat_key="wall")
    wb.add_wall_segment(col, "FogGate_Parapet_N", (8.0, -14.0), (14.5, -14.0), -3.5, 1.2, 0.7, mat_key="wall")

    # Wide stone stairs rising cleanly from the Fog Gate forecourt (X=12.5, Y=-3.5) to Margit's Bridge east deck (X=8.0, Y=-1.52)
    wb.add_stairs(
        col, "FogGate_Bridge_Stairs",
        (12.2, -3.5, -19.2),
        (7.8, -1.52, -19.2),
        width=8.6, step_h=0.25, mat_key="stairs", add_rails=True,
    )

    # Margit's Fog Gate Archway & Translucent Fog Barrier at (8.0, -3.5, -18.0)
    add_arch_portal_wall(
        col, "Margit_FogGate_Arch",
        (8.0, -3.5, -18.0),
        total_w=13.0, total_h=11.5, open_w=7.6, spring_h=5.2, arch_r=3.8,
        thickness=1.8, yaw_deg=0.0, mat_key="wall",
    )
    wb.add_box(
        col, "Margit_FogGate_Curtain",
        (8.0, -3.5 + 4.4, -18.0),
        (0.35, 8.8, 7.4),
        mat_key="fog",
    )


def build_margit_bridge(col):
    """
    3. Margit the Fell Omen Bridge Arena centered around (-26.71, -1.52, -20.32):
    - Stone bridge spanning X=-62 to X=+8 (70m long), Z=-27 to Z=-13 (14m wide), deck at Y=-1.52
    - Broken crenellated parapets with fall-off gaps on north/south edges
    - Massive bridge piers extending down to Y=-35 with under-bridge arches
    - Arched entry gatehouse on the west end (-62, -1.52, -20.32)
    - Grace marker at (-26.71, -1.52, -20.32)
    """
    deck_y = -1.52
    x_min, x_max = -62.0, 8.0
    z_min, z_max = -27.0, -13.0
    z_mid = 0.5 * (z_min + z_max)  # -20.0

    # Main monumental bridge deck slab (2.2m thick stone deck)
    wb.add_floor(col, "Margit_Bridge_Deck", x_min, x_max, z_min, z_max, top_y=deck_y, thickness=2.2, mat_key="boss")
    # Decorative side cornice bands along the full 70m bridge edges
    for z_edge, tag in ((z_min + 0.35, "S"), (z_max - 0.35, "N")):
        wb.add_box(
            col, f"Margit_Bridge_Cornice_{tag}",
            (0.5 * (x_min + x_max), deck_y - 0.5, z_edge),
            (x_max - x_min, 1.0, 0.9),
            mat_key="wall",
        )

    # Broken crenellated parapets with fall-off gaps on North (Z=-13.35) and South (Z=-26.65)
    # Gaps provide authentic Margit arena fall-off hazards (~7-9m wide each)
    north_segments = [
        (-59.0, -45.0),
        (-36.5, -24.5),
        (-16.0,  -4.0),
        (  2.5,   7.5),
    ]
    south_segments = [
        (-59.0, -48.0),
        (-39.0, -28.0),
        (-19.5,  -7.5),
        (  1.0,   7.5),
    ]

    for idx, (xs, xe) in enumerate(north_segments):
        wb.add_battlement_parapet(
            col, f"Margit_Parapet_N_{idx}",
            (xs, z_max - 0.35), (xe, z_max - 0.35),
            floor_y=deck_y, wall_h=1.1, merlon_h=0.85, thickness=0.7,
        )
        # Low broken stone rubble stubs flanking each gap
        if idx < len(north_segments) - 1:
            wb.add_box(col, f"Margit_Rubble_N_{idx}_L", (xe + 0.6, deck_y + 0.25, z_max - 0.35), (1.1, 0.5, 0.7), mat_key="wall")
            nx = north_segments[idx + 1][0]
            wb.add_box(col, f"Margit_Rubble_N_{idx}_R", (nx - 0.6, deck_y + 0.2, z_max - 0.35), (1.0, 0.4, 0.7), mat_key="wall")

    for idx, (xs, xe) in enumerate(south_segments):
        wb.add_battlement_parapet(
            col, f"Margit_Parapet_S_{idx}",
            (xs, z_min + 0.35), (xe, z_min + 0.35),
            floor_y=deck_y, wall_h=1.1, merlon_h=0.85, thickness=0.7,
        )
        if idx < len(south_segments) - 1:
            wb.add_box(col, f"Margit_Rubble_S_{idx}_L", (xe + 0.6, deck_y + 0.25, z_min + 0.35), (1.1, 0.5, 0.7), mat_key="wall")
            nx = south_segments[idx + 1][0]
            wb.add_box(col, f"Margit_Rubble_S_{idx}_R", (nx - 0.6, deck_y + 0.2, z_min + 0.35), (1.0, 0.4, 0.7), mat_key="wall")

    # Massive bridge piers extending down to Y = -35
    pier_xs = [5.0, -11.0, -27.0, -43.0, -59.0]
    pier_top = deck_y - 2.2  # -3.72
    pier_bot = -35.0
    pier_h = pier_top - pier_bot

    for i, px in enumerate(pier_xs):
        # Main vertical pier shaft
        wb.add_box(
            col, f"Margit_Pier_{i}",
            (px, pier_bot + 0.5 * pier_h, z_mid),
            (4.8, pier_h, 13.6),
            mat_key="wall",
        )
        # Stepped buttress footing at base
        wb.add_box(
            col, f"Margit_Pier_{i}_Base",
            (px, pier_bot + 4.5, z_mid),
            (6.4, 9.0, 15.6),
            mat_key="cliff",
        )

    # Under-bridge masonry arch spandrels spanning between adjacent piers
    for i in range(len(pier_xs) - 1):
        mid_x = 0.5 * (pier_xs[i] + pier_xs[i + 1])
        span = abs(pier_xs[i] - pier_xs[i + 1]) - 4.4  # ~11.6m clear span
        add_arch_portal_wall(
            col, f"Margit_Bridge_UnderArch_{i}",
            (mid_x, pier_top - 6.0, z_mid),
            total_w=span + 1.0, total_h=6.2, open_w=span - 0.6, spring_h=0.5, arch_r=4.6,
            thickness=12.4, yaw_deg=90.0, segments=10, mat_key="wall",
        )

    # Arched Entry Gatehouse on the West End (-62, -1.52, -20.32)
    gx, gz = -62.0, -20.32
    # Central arched gatehouse portal (open 8.0m wide x 9.5m tall for clear passage)
    add_arch_portal_wall(
        col, "Margit_West_Gatehouse_Arch",
        (gx, deck_y, gz),
        total_w=15.0, total_h=14.5, open_w=8.0, spring_h=5.5, arch_r=4.0,
        thickness=5.2, yaw_deg=0.0, segments=12, mat_key="wall",
    )
    # Crenellations across the top of the gatehouse bridge (Y = deck_y + 14.5)
    wb.add_battlement_parapet(
        col, "Margit_Gatehouse_Top_E",
        (gx + 2.2, gz - 7.0), (gx + 2.2, gz + 7.0),
        floor_y=deck_y + 14.5, wall_h=1.0, merlon_h=0.9, thickness=0.7,
    )
    wb.add_battlement_parapet(
        col, "Margit_Gatehouse_Top_W",
        (gx - 2.2, gz - 7.0), (gx - 2.2, gz + 7.0),
        floor_y=deck_y + 14.5, wall_h=1.0, merlon_h=0.9, thickness=0.7,
    )

    # Twin massive flanking gatehouse towers (North & South) rising from Y=-35 to Y=18.5
    tower_top = deck_y + 20.0  # ~18.48
    tower_h = tower_top - (-35.0)
    for sign, tag in ((-1, "S"), (1, "N")):
        tz = gz + sign * 9.8
        wb.add_box(
            col, f"Margit_Gatehouse_Tower_{tag}",
            (gx, -35.0 + 0.5 * tower_h, tz),
            (7.6, tower_h, 6.4),
            mat_key="wall",
        )
        # Tower crown battlements
        wb.add_floor(col, f"Margit_Tower_{tag}_Roof", gx - 3.8, gx + 3.8, tz - 3.2, tz + 3.2, top_y=tower_top, thickness=0.5, mat_key="roof_deco")
        wb.add_battlement_parapet(col, f"Margit_Tower_{tag}_BatE", (gx + 3.45, tz - 3.0), (gx + 3.45, tz + 3.0), tower_top, 1.0, 0.9, 0.7)
        wb.add_battlement_parapet(col, f"Margit_Tower_{tag}_BatW", (gx - 3.45, tz - 3.0), (gx - 3.45, tz + 3.0), tower_top, 1.0, 0.9, 0.7)

    # Site of Grace: Margit, the Fell Omen
    wb.add_grace_marker(col, "margit", (-26.71, -1.52, -20.32))


def build_ascending_causeway_and_terrace(col):
    """
    4. Grand Ascending Causeway & Staircase from Margit's west gatehouse (-62, -1.52, -20.32)
       climbing NW up to the Stormveil Main Gate Terrace at (-94.0, 21.54, 19.71):
       - Multi-flight wide stone staircases (width=8.0m)
       - Intermediate landings at Y=5.0, Y=13.0, and Y=21.54
       - Flanking curtain walls & masonry substructures
       - Lower side ledge (Fire Grease / Trina's Lily drop-down grass terrace to the SW at Y=15.0)
    5. Main Gate Outer Terrace from X=-102 to X=-84, Z=8 to Z=26 at top_y=21.54,
       meeting shared portal P_01_02_main_gate_terrace at (-94.0, 21.5, 19.7) cleanly,
       with Grace marker `main_gate` at (-93.97, 21.54, 19.71).
    """
    # --- West Gatehouse Exit Forecourt (Y = -1.52) ---
    wb.add_floor(col, "Causeway_Forecourt", -70.5, -61.5, -25.0, -15.0, top_y=-1.52, thickness=1.5, mat_key="floor")
    wb.add_box(
        col, "Causeway_Forecourt_Sub",
        (-66.0, 0.5 * (-3.02 + -35.0), -20.0),
        (10.0, (-3.02) - (-35.0), 11.0),
        mat_key="wall",
    )
    # Curtain wall on west & south edge of forecourt
    wb.add_battlement_parapet(col, "Causeway_Forecourt_WallS", (-70.5, -24.65), (-62.0, -24.65), -1.52, 1.4, 0.9, 0.8)
    wb.add_wall_segment(col, "Causeway_Forecourt_WallW", (-70.1, -25.0), (-70.1, -15.0), -1.52, 5.5, 1.0, mat_key="wall")

    # --- Flight 1: Y = -1.52 -> Y = 5.0 (width = 8.0m, climbing North) ---
    wb.add_stairs(
        col, "Causeway_Flight_1",
        (-65.5, -1.52, -15.5),
        (-65.5,  5.00,  -5.0),
        width=8.0, step_h=0.25, mat_key="stairs", add_rails=True,
    )
    # Solid masonry base beneath Flight 1
    wb.add_box(
        col, "Causeway_Flight_1_Sub",
        (-65.5, 0.5 * (-2.0 + -35.0), -10.25),
        (9.6, (-2.0) - (-35.0), 11.0),
        mat_key="wall",
    )
    # Flanking curtain walls along Flight 1
    wb.add_wall_segment(col, "Causeway_F1_CurtainW", (-70.2, -15.5), (-70.2, -5.0), -1.52, 11.5, 1.2, mat_key="wall")
    wb.add_wall_segment(col, "Causeway_F1_CurtainE", (-60.8, -15.5), (-60.8, -5.0), -1.52, 9.0, 1.2, mat_key="wall")

    # --- Landing 1: Y = 5.0 (X=-71.0..-60.0, Z=-5.5..4.5) ---
    wb.add_floor(col, "Causeway_Landing_1", -71.0, -60.0, -5.5, 4.5, top_y=5.0, thickness=1.5, mat_key="floor")
    wb.add_box(
        col, "Causeway_Landing_1_Sub",
        (-65.5, 0.5 * (3.5 + -35.0), -0.5),
        (11.6, 3.5 - (-35.0), 10.6),
        mat_key="wall",
    )
    wb.add_wall_segment(col, "Causeway_L1_CurtainW", (-70.5, -5.5), (-70.5, 4.5), 5.0, 7.5, 1.2, mat_key="wall")
    wb.add_battlement_parapet(col, "Causeway_L1_ParapetE", (-60.4, -5.5), (-60.4, 4.5), 5.0, 1.4, 0.9, 0.8)

    # --- Flight 2: Y = 5.0 -> Y = 13.0 (width = 8.0m, climbing North) ---
    wb.add_stairs(
        col, "Causeway_Flight_2",
        (-65.5,  5.00,  4.0),
        (-66.5, 13.00, 16.0),
        width=8.0, step_h=0.25, mat_key="stairs", add_rails=True,
    )
    wb.add_box(
        col, "Causeway_Flight_2_Sub",
        (-66.0, 0.5 * (4.5 + -35.0), 10.0),
        (10.0, 4.5 - (-35.0), 12.5),
        mat_key="wall",
    )
    # Flanking curtain walls along Flight 2
    wb.add_wall_segment(col, "Causeway_F2_CurtainW", (-70.5, 4.0), (-71.5, 15.0), 5.0, 12.5, 1.2, mat_key="wall")
    wb.add_wall_segment(col, "Causeway_F2_CurtainE", (-60.5, 4.0), (-61.5, 16.0), 5.0, 11.0, 1.2, mat_key="wall")

    # --- Landing 2: Y = 13.0 (X=-72.0..-61.0, Z=14.0..24.0) ---
    wb.add_floor(col, "Causeway_Landing_2", -72.0, -61.0, 14.0, 24.0, top_y=13.0, thickness=1.5, mat_key="floor")
    wb.add_box(
        col, "Causeway_Landing_2_Sub",
        (-66.5, 0.5 * (11.5 + -35.0), 19.0),
        (11.6, 11.5 - (-35.0), 10.6),
        mat_key="wall",
    )
    wb.add_battlement_parapet(col, "Causeway_L2_ParapetE", (-61.4, 14.0), (-61.4, 24.0), 13.0, 1.4, 0.9, 0.8)
    wb.add_wall_segment(col, "Causeway_L2_CurtainN", (-72.0, 23.5), (-61.0, 23.5), 13.0, 9.0, 1.2, mat_key="wall")

    # Triumphal Stone Arch framing the entry onto Flight 3 at X=-72.0, Z=18.5
    add_arch_portal_wall(
        col, "Causeway_Upper_Arch",
        (-71.8, 13.0, 18.5),
        total_w=10.6, total_h=11.0, open_w=7.6, spring_h=5.2, arch_r=3.8,
        thickness=1.8, yaw_deg=0.0, mat_key="wall",
    )

    # --- Flight 3: Y = 13.0 -> Y = 21.54 (width = 8.0m, climbing West into Main Gate Outer Terrace) ---
    wb.add_stairs(
        col, "Causeway_Flight_3",
        (-71.5, 13.00, 18.5),
        (-84.5, 21.54, 18.5),
        width=8.0, step_h=0.25, mat_key="stairs", add_rails=True,
    )
    wb.add_box(
        col, "Causeway_Flight_3_Sub",
        (-78.0, 0.5 * (12.5 + -35.0), 18.5),
        (13.5, 12.5 - (-35.0), 10.0),
        mat_key="wall",
    )
    # Flanking curtain walls along Flight 3
    wb.add_wall_segment(col, "Causeway_F3_CurtainN", (-71.5, 23.3), (-84.0, 23.3), 13.0, 13.0, 1.2, mat_key="wall")
    wb.add_wall_segment(col, "Causeway_F3_CurtainS", (-71.5, 13.7), (-84.0, 13.7), 13.0, 11.0, 1.2, mat_key="wall")

    # --- 5. Main Gate Outer Terrace (X=-102..-84, Z=8..26, top_y=21.54) ---
    wb.add_floor(col, "MainGate_Outer_Terrace", -102.0, -84.0, 8.0, 26.0, top_y=21.54, thickness=2.0, mat_key="floor")
    wb.add_box(
        col, "MainGate_Terrace_Substructure",
        (-93.0, 0.5 * (19.54 + -35.0), 17.0),
        (19.0, 19.54 - (-35.0), 19.0),
        mat_key="wall",
    )
    # East edge parapets (leaving Z=14.0..23.0 open for Flight 3 arrival)
    wb.add_battlement_parapet(col, "MainGate_Terrace_ParapetE_S", (-84.35, 8.0), (-84.35, 14.0), 21.54, 1.2, 0.85, 0.7)
    wb.add_battlement_parapet(col, "MainGate_Terrace_ParapetE_N", (-84.35, 23.0), (-84.35, 26.0), 21.54, 1.2, 0.85, 0.7)

    # South edge parapet (leaving SW drop-down opening X=-102..-97.5 clear for the Y=15.0 SW side ledge!)
    wb.add_battlement_parapet(col, "MainGate_Terrace_ParapetS", (-97.5, 8.35), (-84.0, 8.35), 21.54, 1.2, 0.85, 0.7)

    # Framing corner bastions outside the shared portal P_01_02_main_gate_terrace (-94.0, 21.5, 19.7, w=12, h=12)
    # Keep X=-102..84 at Z=26 and X=-102 at Z=13..26 completely clear for clean Zone 02 handoff.
    wb.add_box(
        col, "MainGate_Bastion_SE",
        (-83.0, 0.5 * (28.0 + -35.0), 7.5),
        (4.0, 28.0 - (-35.0), 4.0),
        mat_key="wall",
    )
    wb.add_box(
        col, "MainGate_Bastion_NE",
        (-83.0, 0.5 * (29.0 + -35.0), 26.5),
        (4.0, 29.0 - (-35.0), 4.0),
        mat_key="wall",
    )

    # --- Lower Side Ledge: Fire Grease / Trina's Lily drop-down grass terrace to the SW at Y = 15.0 ---
    wb.add_floor(col, "SW_DropDown_Grass_Terrace", -112.0, -96.0, -4.0, 9.0, top_y=15.0, thickness=1.5, mat_key="cliff")
    wb.add_box(
        col, "SW_DropDown_Terrace_CliffBase",
        (-104.0, 0.5 * (13.5 + -35.0), 2.5),
        (17.5, 13.5 - (-35.0), 14.5),
        mat_key="cliff",
    )
    # Intermediate rocky drop-down step at Y=18.2 on the SW corner of Main Gate Terrace for safe descent
    wb.add_floor(col, "SW_DropDown_MidStep", -102.5, -97.5, 5.5, 8.5, top_y=18.2, thickness=1.2, mat_key="cliff")
    # Ruined low stone parapet remnants on the SW terrace outer edge
    wb.add_wall_segment(col, "SW_Terrace_RuinedWall_S", (-111.5, -3.5), (-102.0, -3.5), 15.0, 1.0, 0.7, mat_key="wall")
    wb.add_wall_segment(col, "SW_Terrace_RuinedWall_W", (-111.5, -3.5), (-111.5, 4.0), 15.0, 1.3, 0.7, mat_key="wall")

    # Supporting cliff massing along the southern/eastern ravine below the causeway
    wb.add_box(
        col, "Causeway_Cliff_Backdrop_W",
        (-82.0, 0.5 * (12.0 + -35.0), -6.0),
        (22.0, 12.0 - (-35.0), 22.0),
        mat_key="cliff",
    )

    # Site of Grace: Stormveil Main Gate
    wb.add_grace_marker(col, "main_gate", (-93.97, 21.54, 19.71))


def main():
    col = wb.reset_scene(ZONE_ID)
    build_castleward_tunnel(col)
    build_cliffside_road(col)
    build_margit_bridge(col)
    build_ascending_causeway_and_terrace(col)

    wb.export_zone(
        ZONE_ID,
        ZONES_DIR,
        portals_verified=["P_01_02_main_gate_terrace"],
        runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "stormveil"),
    )


if __name__ == "__main__":
    main()
