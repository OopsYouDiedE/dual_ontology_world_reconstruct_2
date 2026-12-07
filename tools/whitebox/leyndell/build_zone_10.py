"""
Subterranean Shunning-Grounds Zone 10 Whitebox Builder (m35_00_00_00):
- ~240m Deep Forsaken Depths Well (St. Patrick's Well Double-Helix dual staircases + central shortcut elevator)
- Forsaken Depths Vestibule & Descending Crypt Gallery
- Cathedral of the Forsaken (Mohg, the Omen boss nave, vaulted ceiling, altar dais & hidden passage)
- 110.05m Frenzied Flame Coffin & Rafter Parkour Shaft
- Frenzied Flame Proscription Sanctuary & Glowing Three Fingers Seal Door

Coordinate convention (Elden Ring meters):
  X = East, Y = Up/Elevation, Z = North
Converted via whitebox_kit.er_to_bl(x, y, z) -> Blender (x, z, y).
"""
import os
import sys
import json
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


def get_custom_mat(key: str, rgba, roughness=0.7, emission_rgba=None, emission_strength=0.0):
    """Create or retrieve a custom whitebox material (e.g., glowing Frenzied Flame seal)."""
    if key in wb._MAT_CACHE:
        return wb._MAT_CACHE[key]
    mat = bpy.data.materials.new(name=f"WB_{key}")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        bsdf.inputs["Base Color"].default_value = rgba
        bsdf.inputs["Roughness"].default_value = roughness
        if emission_rgba is not None and emission_strength > 0.0:
            bsdf.inputs["Emission Color"].default_value = emission_rgba
            bsdf.inputs["Emission Strength"].default_value = emission_strength
    mat.diffuse_color = rgba
    wb._MAT_CACHE[key] = mat
    return mat


def link_custom_mesh(col, name: str, bm: bmesh.types.BMesh, mat_key="wall", custom_mat=None):
    """Finalize a bmesh into a Blender mesh object in world space and link to collection."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    mat = custom_mat if custom_mat is not None else wb.get_mat(mat_key)
    obj.data.materials.append(mat)
    return obj


def add_er_box_to_bm(bm, center_er, size_er, rot_y_rad=0.0):
    """Append a yaw-rotated box in Elden Ring coords directly into an existing bmesh."""
    sx, sy, sz = map(float, size_er)
    mat_loc = (
        Matrix.Translation(wb.er_to_bl(*center_er))
        @ Matrix.Rotation(rot_y_rad, 4, 'Z')
        @ Matrix.Diagonal((sx, sz, sy, 1.0))
    )
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat_loc)


def add_er_quad_prism(bm, p0_xz, p1_xz, p2_xz, p3_xz, y_bot, y_top):
    """Add a vertical prism with quad base (p0,p1,p2,p3) from y_bot to y_top in ER coords."""
    b_verts = [bm.verts.new(wb.er_to_bl(x, y_bot, z)) for (x, z) in (p0_xz, p1_xz, p2_xz, p3_xz)]
    t_verts = [bm.verts.new(wb.er_to_bl(x, y_top, z)) for (x, z) in (p0_xz, p1_xz, p2_xz, p3_xz)]
    bm.faces.new((b_verts[0], b_verts[3], b_verts[2], b_verts[1]))  # bottom
    bm.faces.new((t_verts[0], t_verts[1], t_verts[2], t_verts[3]))  # top
    for i in range(4):
        j = (i + 1) % 4
        bm.faces.new((b_verts[i], b_verts[j], t_verts[j], t_verts[i]))


def angle_diff_deg(a, b):
    """Shortest signed angular difference (a - b) in degrees within [-180, 180]."""
    d = (a - b + 180.0) % 360.0 - 180.0
    return d


def build_cylindrical_shaft_shell(
    col, name: str, center_xz, r_in, r_out, y_bot, y_top,
    segments=36, openings=None, mat_key="wall"
):
    """
    Build a thick-walled hollow cylindrical shaft with clean vertical doorway cutouts.
    openings: list of dicts {angle_deg, arc_half_deg, y_min, y_max}
    """
    cx, cz = center_xz
    openings = openings or []
    bm = bmesh.new()

    # Collect sorted vertical band boundaries
    y_cuts = {float(y_bot), float(y_top)}
    for op in openings:
        y_cuts.add(max(float(y_bot), float(op["y_min"])))
        y_cuts.add(min(float(y_top), float(op["y_max"])))
    y_levels = sorted(y_cuts)

    d_ang = 360.0 / segments
    for k in range(len(y_levels) - 1):
        yb, yt = y_levels[k], y_levels[k + 1]
        if yt - yb < 0.05:
            continue
        ymid = 0.5 * (yb + yt)
        for i in range(segments):
            a0 = i * d_ang
            a1 = (i + 1) * d_ang
            amid = 0.5 * (a0 + a1)
            skip = False
            for op in openings:
                if op["y_min"] <= ymid <= op["y_max"]:
                    if abs(angle_diff_deg(amid, op["angle_deg"])) <= op["arc_half_deg"]:
                        skip = True
                        break
            if skip:
                continue
            r0, r1 = math.radians(a0), math.radians(a1)
            p0 = (cx + r_in * math.cos(r0), cz + r_in * math.sin(r0))
            p1 = (cx + r_out * math.cos(r0), cz + r_out * math.sin(r0))
            p2 = (cx + r_out * math.cos(r1), cz + r_out * math.sin(r1))
            p3 = (cx + r_in * math.cos(r1), cz + r_in * math.sin(r1))
            add_er_quad_prism(bm, p0, p1, p2, p3, yb, yt)

    return link_custom_mesh(col, name, bm, mat_key=mat_key)


def build_annular_ring(col, name: str, center_xz, r_in, r_out, top_y, thickness=0.8, segments=36, mat_key="floor"):
    """Build a flat walkable annular ring whose TOP surface is exactly at top_y."""
    cx, cz = center_xz
    bm = bmesh.new()
    y_bot = top_y - thickness
    d_ang = 2.0 * math.pi / segments
    for i in range(segments):
        r0 = i * d_ang
        r1 = (i + 1) * d_ang
        p0 = (cx + r_in * math.cos(r0), cz + r_in * math.sin(r0))
        p1 = (cx + r_out * math.cos(r0), cz + r_out * math.sin(r0))
        p2 = (cx + r_out * math.cos(r1), cz + r_out * math.sin(r1))
        p3 = (cx + r_in * math.cos(r1), cz + r_in * math.sin(r1))
        add_er_quad_prism(bm, p0, p1, p2, p3, y_bot, top_y)
    return link_custom_mesh(col, name, bm, mat_key=mat_key)


# =============================================================================
# 1. ~240m DEEP FORSAKEN DEPTHS WELL (ST. PATRICK'S WELL DOUBLE-HELIX)
# =============================================================================
def build_forsaken_depths_well(col, spec):
    well = spec["verified_smithbox_landmarks"]["forsaken_depths_well"]
    portal = spec["shared_portals"]["P_08_10_forsaken_well_upper_entry"]
    grace_fd = spec["graces"]["forsaken_depths"]["pos"]

    cx, cz = well["shaft_center_xz"]          # (-62.0, -158.0)
    r_in = well["shaft_inner_diameter_m"] * 0.5  # 12.0m
    r_out = r_in + 2.2                        # 14.2m
    stair_w = well["helix_stair_width_m"]     # 3.6m
    r_stair_in = r_in - stair_w               # 8.4m
    r_arcade_in = r_stair_in - 0.55           # 7.85m
    turns = well["helix_turns"]               # 6

    y_top = well["top_y"]                     # -102.0
    y_grace = well["forsaken_depths_grace_y"] # -279.01
    y_sump = well["shaft_sump_y"]             # -342.0  (total depth = 240.0m)
    y_cap = y_top + 8.0                       # -94.0 (headroom above portal h=6.0m -> -96.0)

    # Bearing to Forsaken Depths Grace from shaft center
    fd_ang_deg = math.degrees(math.atan2(grace_fd[2] - cz, grace_fd[0] - cx))  # ~21.27 deg

    # Outer cylindrical shaft (full 240m depth + 8m upper crown), with exact cutouts:
    # 1) Portal P_08_10 on West rim (180 deg, w=5.0m -> half-arc ~13.5 deg, use 16 deg for clean clearance)
    # 2) Forsaken Depths Vestibule exit on ENE rim (~21.27 deg, w=6.0m -> half-arc 18 deg, h=8.0m)
    openings = [
        {"angle_deg": 180.0, "arc_half_deg": 16.0, "y_min": y_top, "y_max": y_top + portal["h"] + 0.5},
        {"angle_deg": fd_ang_deg, "arc_half_deg": 18.0, "y_min": y_grace, "y_max": y_grace + 8.0},
    ]
    build_cylindrical_shaft_shell(
        col, "Well_Outer_Shaft_240m", (cx, cz), r_in, r_out,
        y_sump - 2.0, y_cap, segments=36, openings=openings, mat_key="wall"
    )

    # Upper well crown ceiling cap with central oculus opening
    build_annular_ring(col, "Well_Crown_Cap", (cx, cz), 5.0, r_out, y_cap + 1.2, thickness=1.2, segments=36, mat_key="crypt")

    # Sump bottom floor at Y = -342.0 (completing the 240.0m total architectural well depth)
    wb.add_cylinder(col, "Well_Sump_Floor", (cx, y_sump - 1.0, cz), r_out, 2.0, segments=36, mat_key="crypt")

    # Inner St. Patrick's Well arcade (pier-and-spandrel open cylinder at R=7.85..8.40)
    # Leaves arched viewing bays into the central void and clear portals at top & bottom bridges
    bm_arc = bmesh.new()
    n_bays = 18
    d_bay = 2.0 * math.pi / n_bays
    # Vertical piers every 20 degrees from sump to crown, skipping top/bottom bridge alignments
    for i in range(n_bays):
        ang_deg = i * (360.0 / n_bays)
        # Keep East/West top bridge and ENE bottom bridge completely unobstructed
        ang_rad = math.radians(ang_deg)
        p_w_rad = math.radians(3.5)
        r0, r1 = ang_rad - p_w_rad, ang_rad + p_w_rad
        p0 = (cx + r_arcade_in * math.cos(r0), cz + r_arcade_in * math.sin(r0))
        p1 = (cx + r_stair_in * math.cos(r0), cz + r_stair_in * math.sin(r0))
        p2 = (cx + r_stair_in * math.cos(r1), cz + r_stair_in * math.sin(r1))
        p3 = (cx + r_arcade_in * math.cos(r1), cz + r_arcade_in * math.sin(r1))

        # Split pier if it overlaps top bridge (0/180 deg) or bottom bridge (fd_ang_deg / fd_ang_deg+180)
        in_top_bridge = (abs(angle_diff_deg(ang_deg, 180.0)) < 18.0) or (abs(angle_diff_deg(ang_deg, 0.0)) < 18.0)
        in_bot_bridge = (abs(angle_diff_deg(ang_deg, fd_ang_deg)) < 18.0) or (abs(angle_diff_deg(ang_deg, fd_ang_deg + 180.0)) < 18.0)

        y_segments = [(y_sump, y_cap)]
        if in_top_bridge:
            y_segments = [(y_sump, y_top - 0.5)]
        if in_bot_bridge:
            new_segs = []
            for a, b in y_segments:
                if a < y_grace and b > y_grace + 7.5:
                    new_segs.append((a, y_grace - 0.5))
                    new_segs.append((y_grace + 7.5, b))
                else:
                    new_segs.append((a, b))
            y_segments = new_segs
        for ya, yb in y_segments:
            if yb - ya > 1.0:
                add_er_quad_prism(bm_arc, p0, p1, p2, p3, ya, yb)

    # Horizontal arcade spandrel rings every 14.75m (matching half-turn helix rhythm)
    n_rings = 14
    for r_idx in range(n_rings):
        yr = y_top - 14.75 * (r_idx + 1)
        if yr < y_sump + 4.0:
            break
        if abs(yr - (y_grace + 3.0)) < 4.5:
            continue
        for i in range(n_bays):
            r0 = i * d_bay
            r1 = (i + 1) * d_bay
            p0 = (cx + r_arcade_in * math.cos(r0), cz + r_arcade_in * math.sin(r0))
            p1 = (cx + r_stair_in * math.cos(r0), cz + r_stair_in * math.sin(r0))
            p2 = (cx + r_stair_in * math.cos(r1), cz + r_stair_in * math.sin(r1))
            p3 = (cx + r_arcade_in * math.cos(r1), cz + r_arcade_in * math.sin(r1))
            add_er_quad_prism(bm_arc, p0, p1, p2, p3, yr - 0.6, yr + 0.6)
    link_custom_mesh(col, "Well_Inner_Arcade", bm_arc, mat_key="wall")

    # -------------------------------------------------------------------------
    # DOUBLE-HELIX INTERLEAVED NON-CROSSING STAIRCASES (Helix A & Helix B)
    # 6 full turns from Y = -102.0 down to Y = -279.01 (177.01m drop)
    # Helix A starts at 180 deg (West portal P_08_10), Helix B starts at 0 deg (East).
    # At every azimuth they are separated vertically by 177.01 / 12 = 14.75m!
    # -------------------------------------------------------------------------
    steps_per_turn = 36  # 10 deg per step wedge -> 216 steps per helix, crisp & fast
    total_steps = turns * steps_per_turn
    dy_step = (y_grace - y_top) / total_steps  # negative (~ -0.8195m per 10-deg flight step)
    d_theta = (2.0 * math.pi) / steps_per_turn

    for helix_name, start_deg, mat_k in (
        ("Well_Helix_Stair_A", 180.0, "stairs"),
        ("Well_Helix_Stair_B", 0.0, "stairs"),
    ):
        bm_h = bmesh.new()
        theta0 = math.radians(start_deg)
        for s in range(total_steps):
            t0 = theta0 + s * d_theta
            t1 = theta0 + (s + 1) * d_theta + 0.008  # slight overlap for watertightness
            y_step_top = y_top + (s + 1) * dy_step
            y_step_bot = y_step_top - 1.15
            p0 = (cx + r_stair_in * math.cos(t0), cz + r_stair_in * math.sin(t0))
            p1 = (cx + r_in * math.cos(t0), cz + r_in * math.sin(t0))
            p2 = (cx + r_in * math.cos(t1), cz + r_in * math.sin(t1))
            p3 = (cx + r_stair_in * math.cos(t1), cz + r_stair_in * math.sin(t1))
            add_er_quad_prism(bm_h, p0, p1, p2, p3, y_step_bot, y_step_top)
        link_custom_mesh(col, helix_name, bm_h, mat_key=mat_k)

    # Ruined / broken lower helix stubs descending ~18m below Y=-279.01 toward the -342m sump
    bm_ruin = bmesh.new()
    for start_deg in (180.0, 0.0):
        theta0 = math.radians(start_deg)
        for s in range(22):
            t0 = theta0 + s * d_theta
            t1 = theta0 + (s + 1) * d_theta
            y_step_top = y_grace - 3.5 + (s + 1) * dy_step
            p0 = (cx + (r_stair_in + 0.5) * math.cos(t0), cz + (r_stair_in + 0.5) * math.sin(t0))
            p1 = (cx + r_in * math.cos(t0), cz + r_in * math.sin(t0))
            p2 = (cx + r_in * math.cos(t1), cz + r_in * math.sin(t1))
            p3 = (cx + (r_stair_in + 0.5) * math.cos(t1), cz + (r_stair_in + 0.5) * math.sin(t1))
            add_er_quad_prism(bm_ruin, p0, p1, p2, p3, y_step_top - 0.9, y_step_top)
    link_custom_mesh(col, "Well_Lower_Ruined_Helix_Stubs", bm_ruin, mat_key="crypt")

    # -------------------------------------------------------------------------
    # PORTAL P_08_10 UPPER ENTRY LANDING (EXACT Y = -102.00m, dy = 0.00m)
    # -------------------------------------------------------------------------
    px, py, pz = portal["pos"]  # [-74.0, -102.0, -158.0]
    pw, ph = portal["w"], portal["h"]  # 5.0m x 6.0m
    # Flush walkable portal threshold slab extending through doorway & connecting to Helix A + Central Bridge
    wb.add_floor(col, "Portal_P_08_10_Floor_Slab", px - 3.5, px + 4.5, pz - 3.6, pz + 3.6, py, thickness=0.8, mat_key="floor")
    # Portal stone frame jambs & lintel outside the cylinder for crisp visual gateway
    wb.add_box(col, "Portal_P_08_10_Jamb_N", (px - 1.5, py + ph * 0.5, pz + pw * 0.5 + 0.6), (2.2, ph, 1.2), mat_key="wall")
    wb.add_box(col, "Portal_P_08_10_Jamb_S", (px - 1.5, py + ph * 0.5, pz - pw * 0.5 - 0.6), (2.2, ph, 1.2), mat_key="wall")
    wb.add_box(col, "Portal_P_08_10_Lintel", (px - 1.5, py + ph + 0.7, pz), (2.2, 1.4, pw + 2.4), mat_key="wall")

    # Upper East-West bridge spanning from P_08_10 (West, Helix A) -> Central Lift -> East (Helix B)
    wb.add_floor(col, "Well_Upper_Lift_Bridge", cx - r_in, cx + r_in, cz - 2.3, cz + 2.3, y_top, thickness=0.7, mat_key="floor")
    # Side parapets on upper bridge (outside central lift cage)
    for sign, tag in ((-1, "S"), (1, "N")):
        wb.add_box(col, f"Well_Upper_Bridge_Rail_W_{tag}", (cx - 6.8, y_top + 0.6, cz + sign * 2.15), (7.0, 1.2, 0.35), mat_key="wall")
        wb.add_box(col, f"Well_Upper_Bridge_Rail_E_{tag}", (cx + 6.8, y_top + 0.6, cz + sign * 2.15), (7.0, 1.2, 0.35), mat_key="wall")

    # -------------------------------------------------------------------------
    # CENTRAL VERTICAL SHORTCUT ELEVATOR SHAFT (Y = -102.0 <-> -279.01, piers to -342.0)
    # -------------------------------------------------------------------------
    lift_r = 2.6
    # 4 vertical corner guide piers running full 240m height
    bm_lift = bmesh.new()
    for sx_s in (-1, 1):
        for sz_s in (-1, 1):
            add_er_box_to_bm(
                bm_lift,
                (cx + sx_s * lift_r, 0.5 * (y_sump + y_cap), cz + sz_s * lift_r),
                (0.75, y_cap - y_sump, 0.75)
            )
    # Cross-bracing rings every 18m along the central elevator shaft
    y_brace = y_sump + 10.0
    while y_brace < y_cap - 6.0:
        if abs(y_brace - (y_top + 2.5)) > 4.0 and abs(y_brace - (y_grace + 2.5)) > 4.0:
            add_er_box_to_bm(bm_lift, (cx, y_brace, cz + lift_r), (lift_r * 2.0, 0.5, 0.4))
            add_er_box_to_bm(bm_lift, (cx, y_brace, cz - lift_r), (lift_r * 2.0, 0.5, 0.4))
            add_er_box_to_bm(bm_lift, (cx + lift_r, y_brace, cz), (0.4, 0.5, lift_r * 2.0))
            add_er_box_to_bm(bm_lift, (cx - lift_r, y_brace, cz), (0.4, 0.5, lift_r * 2.0))
        y_brace += 18.0
    link_custom_mesh(col, "Well_Central_Lift_Tower", bm_lift, mat_key="wall")

    # Interactive elevator platforms (at top station Y=-102.0 and bottom station Y=-279.01)
    wb.add_box(col, "Well_Lift_Platform_Top", (cx, y_top - 0.3, cz), (4.6, 0.6, 4.6), mat_key="interactive")
    wb.add_box(col, "Well_Lift_Platform_Bottom", (cx, y_grace - 0.3, cz), (4.6, 0.6, 4.6), mat_key="interactive")
    # Pressure-plate trigger button in center of elevator
    wb.add_cylinder(col, "Well_Lift_Trigger_Top", (cx, y_top + 0.12, cz), 0.7, 0.24, segments=12, mat_key="interactive")
    wb.add_cylinder(col, "Well_Lift_Trigger_Bot", (cx, y_grace + 0.12, cz), 0.7, 0.24, segments=12, mat_key="interactive")

    # -------------------------------------------------------------------------
    # BOTTOM LANDING RING AT FORSAKEN DEPTHS LEVEL (Y = -279.01m)
    # -------------------------------------------------------------------------
    build_annular_ring(col, "Well_Bottom_Landing_Ring", (cx, cz), r_stair_in - 0.4, r_in + 0.5, y_grace, thickness=1.0, segments=36, mat_key="floor")

    # Radial lower bridge from Central Lift (-62, -279.01, -158) directly toward Forsaken Depths Grace (-51.52, -279.01, -153.92)
    fd_rad = math.radians(fd_ang_deg)
    ux, uz = math.cos(fd_rad), math.sin(fd_rad)
    # Bridge spans from central lift (-lift_r) out to r_in + 2.0 along fd_ang_deg
    b_start = (cx, cz)
    b_end = (cx + ux * (r_in + 2.0), cz + uz * (r_in + 2.0))
    bm_lbr = bmesh.new()
    bx_mid = 0.5 * (b_start[0] + b_end[0])
    bz_mid = 0.5 * (b_start[1] + b_end[1])
    b_len = math.hypot(b_end[0] - b_start[0], b_end[1] - b_start[1])
    add_er_box_to_bm(bm_lbr, (bx_mid, y_grace - 0.45, bz_mid), (b_len, 0.9, 4.8), rot_y_rad=fd_rad)
    link_custom_mesh(col, "Well_Lower_Lift_Bridge", bm_lbr, mat_key="floor")

    return fd_ang_deg


# =============================================================================
# 2. FORSAKEN DEPTHS VESTIBULE & DESCENDING CRYPT GALLERY -> CATHEDRAL
# =============================================================================
def build_forsaken_depths_and_gallery(col, spec):
    grace_fd = spec["graces"]["forsaken_depths"]["pos"]             # [-51.52, -279.01, -153.92]
    grace_cat = spec["graces"]["cathedral_of_the_forsaken"]["pos"]  # [73.327, -298.487, -81.231]

    fx, fy, fz = grace_fd
    cx, cy, cz = grace_cat

    # Vector from Forsaken Depths Grace to Cathedral Grace
    dx, dz = cx - fx, cz - fz
    total_dist = math.hypot(dx, dz)  # ~144.46m
    ux, uz = dx / total_dist, dz / total_dist
    rx, rz = -uz, ux  # left perpendicular
    ang_rad = math.atan2(dz, dx)
    ang_deg = math.degrees(ang_rad)

    def pt_at(s, lat=0.0):
        return (fx + ux * s + rx * lat, fz + uz * s + rz * lat)

    # Forsaken Depths Vestibule Chamber around Grace (-51.52, -279.01, -153.92)
    # Spans s = -4.0m (connects flush to well bottom ring) to s = +14.0m, width = 14.0m, ceiling = 10.0m
    bm_vest_fl = bmesh.new()
    v_mid = pt_at(5.0)
    add_er_box_to_bm(bm_vest_fl, (v_mid[0], fy - 0.5, v_mid[1]), (18.5, 1.0, 14.0), rot_y_rad=ang_rad)
    link_custom_mesh(col, "Forsaken_Depths_Vestibule_Floor", bm_vest_fl, mat_key="floor")

    bm_vest_w = bmesh.new()
    # Side walls & ceiling of vestibule
    for side in (-1, 1):
        p_sw = pt_at(5.0, side * 6.8)
        add_er_box_to_bm(bm_vest_w, (p_sw[0], fy + 5.0, p_sw[1]), (18.5, 10.0, 1.0), rot_y_rad=ang_rad)
        # Decorative gothic pilasters inside vestibule
        for ps in (-1.0, 5.0, 11.0):
            pp = pt_at(ps, side * 5.8)
            add_er_box_to_bm(bm_vest_w, (pp[0], fy + 4.8, pp[1]), (1.1, 9.6, 1.1), rot_y_rad=ang_rad)
    # Ceiling slab
    add_er_box_to_bm(bm_vest_w, (v_mid[0], fy + 10.4, v_mid[1]), (18.5, 1.0, 14.6), rot_y_rad=ang_rad)
    # East wall of vestibule with 6.0m wide x 7.0m tall doorway into crypt gallery
    for side in (-1, 1):
        p_j = pt_at(14.0, side * 5.0)
        add_er_box_to_bm(bm_vest_w, (p_j[0], fy + 5.0, p_j[1]), (1.2, 10.0, 4.0), rot_y_rad=ang_rad)
    p_l = pt_at(14.0, 0.0)
    add_er_box_to_bm(bm_vest_w, (p_l[0], fy + 8.5, p_l[1]), (1.2, 3.0, 6.2), rot_y_rad=ang_rad)
    link_custom_mesh(col, "Forsaken_Depths_Vestibule_Walls", bm_vest_w, mat_key="wall")

    # Place Forsaken Depths Site of Grace Marker
    wb.add_grace_marker(col, "Forsaken_Depths", grace_fd)

    # -------------------------------------------------------------------------
    # 3-STAGE DESCENDING VAULTED CRYPT GALLERY (s = 14m -> s = 122m)
    # Drops cleanly from fy (-279.01) to cy (-298.487) in 3 stair flights + 2 pillared ossuary halls
    # Note: Cathedral Narthex starts at s = 122m (22.46m WSW of Cathedral Grace)
    # -------------------------------------------------------------------------
    y1 = -285.50
    y2 = -292.00
    y3 = cy  # -298.487

    segments = [
        # (kind, s0, s1, y_start, y_end, half_w, ceil_h)
        ("stair", 14.0, 32.0, fy, y1, 3.4, 8.5),
        ("hall",  32.0, 54.0, y1, y1, 6.2, 10.0),
        ("stair", 54.0, 72.0, y1, y2, 3.4, 8.5),
        ("hall",  72.0, 96.0, y2, y2, 6.2, 10.0),
        ("stair", 96.0, 122.0, y2, y3, 4.2, 9.5),
    ]

    bm_gal_walls = bmesh.new()
    bm_gal_floors = bmesh.new()

    for idx, (kind, s0, s1, ya, yb, hw, ch) in enumerate(segments):
        smid = 0.5 * (s0 + s1)
        slen = s1 - s0
        pmid = pt_at(smid)
        if kind == "stair":
            p_start = pt_at(s0)
            p_end = pt_at(s1)
            wb.add_stairs(
                col, f"Crypt_Gallery_Stair_{idx}",
                (p_start[0], ya, p_start[1]),
                (p_end[0], yb, p_end[1]),
                width=hw * 2.0, step_h=0.25, mat_key="stairs", add_rails=False
            )
            # Enclosing tunnel walls & stepped ceiling following stair slope
            n_sub = 4
            for k in range(n_sub):
                sa = s0 + (slen * k) / n_sub
                sb = s0 + (slen * (k + 1)) / n_sub
                yk = ya + (yb - ya) * ((k + 0.5) / n_sub)
                pm = pt_at(0.5 * (sa + sb))
                seg_l = (sb - sa) + 0.4
                for side in (-1, 1):
                    pw = pt_at(0.5 * (sa + sb), side * (hw + 0.55))
                    add_er_box_to_bm(bm_gal_walls, (pw[0], yk + ch * 0.5 - 1.0, pw[1]), (seg_l, ch + 2.0, 1.0), rot_y_rad=ang_rad)
                add_er_box_to_bm(bm_gal_walls, (pm[0], yk + ch + 0.4, pm[1]), (seg_l, 0.9, hw * 2.0 + 2.2), rot_y_rad=ang_rad)
        else:
            # Flat pillared ossuary landing hall
            add_er_box_to_bm(bm_gal_floors, (pmid[0], ya - 0.5, pmid[1]), (slen + 0.8, 1.0, hw * 2.0 + 0.6), rot_y_rad=ang_rad)
            for side in (-1, 1):
                pw = pt_at(smid, side * (hw + 0.55))
                add_er_box_to_bm(bm_gal_walls, (pw[0], ya + ch * 0.5, pw[1]), (slen + 0.8, ch, 1.0), rot_y_rad=ang_rad)
                # Flanking crypt columns
                for ps in (s0 + 5.0, smid, s1 - 5.0):
                    pp = pt_at(ps, side * (hw - 1.6))
                    add_er_box_to_bm(bm_gal_walls, (pp[0], ya + ch * 0.5, pp[1]), (1.1, ch, 1.1), rot_y_rad=ang_rad)
            # Ceiling slab
            add_er_box_to_bm(bm_gal_walls, (pmid[0], ya + ch + 0.45, pmid[1]), (slen + 0.8, 0.9, hw * 2.0 + 2.2), rot_y_rad=ang_rad)
            # Transverse arch beams at hall entry & exit
            for end_s in (s0, s1):
                for side in (-1, 1):
                    pj = pt_at(end_s, side * (hw - 1.1))
                    add_er_box_to_bm(bm_gal_walls, (pj[0], ya + ch * 0.5, pj[1]), (1.1, ch, 2.2), rot_y_rad=ang_rad)

    link_custom_mesh(col, "Crypt_Gallery_Hall_Floors", bm_gal_floors, mat_key="floor")
    link_custom_mesh(col, "Crypt_Gallery_Enclosure", bm_gal_walls, mat_key="wall")

    # Small connector landing from s=122m into Cathedral Narthex (ensuring exact flush Y=-298.487)
    p_conn = pt_at(123.5)
    bm_conn = bmesh.new()
    add_er_box_to_bm(bm_conn, (p_conn[0], cy - 0.5, p_conn[1]), (6.0, 1.0, 10.0), rot_y_rad=ang_rad)
    link_custom_mesh(col, "Crypt_To_Cathedral_Threshold", bm_conn, mat_key="boss")


# =============================================================================
# 3. CATHEDRAL OF THE FORSAKEN (MOHG, THE OMEN BOSS ARENA + HIDDEN ALTAR)
# =============================================================================
def build_cathedral_of_the_forsaken(col, spec):
    grace_cat = spec["graces"]["cathedral_of_the_forsaken"]["pos"]  # [73.327, -298.487, -81.231]
    shaft = spec["verified_smithbox_landmarks"]["frenzied_flame_parkour_shaft"]
    scx, scz = shaft["shaft_center_xz"]                             # [112.0, -68.0]
    shaft_r_in = shaft["shaft_diameter_m"] * 0.5                    # 11.0m

    gx, gy, gz = grace_cat
    # Orient cathedral main axis straight toward the Frenzied Flame Shaft center!
    dx, dz = scx - gx, scz - gz
    dist_to_shaft = math.hypot(dx, dz)  # ~40.87m
    ux, uz = dx / dist_to_shaft, dz / dist_to_shaft
    rx, rz = -uz, ux
    ang_rad = math.atan2(dz, dx)  # ~18.89 deg

    def cpt(s, lat=0.0):
        return (gx + ux * s + rx * lat, gz + uz * s + rz * lat)

    # Cathedral spans s = -22.0m (WSW Fog Gate Narthex) to s = +22.0m (ENE Apse behind Altar)
    # Total length = 44m, width = 26m (half_w = 13.0m), nave vault crown = 22.0m above floor
    s_min, s_max = -22.0, 22.0
    s_mid = 0.5 * (s_min + s_max)
    nave_len = s_max - s_min
    half_w = 13.0
    wall_h = 15.0
    vault_h = 22.0

    # Main Boss Arena Floor (walkable top surface EXACTLY at gy = -298.487)
    bm_floor = bmesh.new()
    p_mid = cpt(s_mid)
    add_er_box_to_bm(bm_floor, (p_mid[0], gy - 0.6, p_mid[1]), (nave_len + 2.0, 1.2, half_w * 2.0 + 1.0), rot_y_rad=ang_rad)
    link_custom_mesh(col, "Cathedral_Nave_Floor", bm_floor, mat_key="boss")

    # Monumental Cathedral Enclosure: Side Walls, Buttresses, Colonnade Piers, Ribbed Pointed Vault
    bm_cat = bmesh.new()
    # Left & Right Nave Outer Walls
    for side in (-1, 1):
        pw = cpt(s_mid, side * (half_w + 0.7))
        add_er_box_to_bm(bm_cat, (pw[0], gy + wall_h * 0.5, pw[1]), (nave_len + 1.4, wall_h, 1.4), rot_y_rad=ang_rad)

    # WSW Entry Wall (s = -22.0) with monumental Boss Fog Gate opening (w=8.0m, h=10.0m)
    for side in (-1, 1):
        pj = cpt(s_min, side * 8.5)
        add_er_box_to_bm(bm_cat, (pj[0], gy + wall_h * 0.5, pj[1]), (1.6, wall_h, 9.2), rot_y_rad=ang_rad)
    pl_w = cpt(s_min, 0.0)
    add_er_box_to_bm(bm_cat, (pl_w[0], gy + 10.0 + (vault_h - 10.0) * 0.5, pl_w[1]), (1.6, vault_h - 10.0, 26.0), rot_y_rad=ang_rad)

    # ENE Apse Wall (s = +22.0) with HIDDEN PASSAGE opening behind the altar (w=4.4m, h=5.5m)
    for side in (-1, 1):
        pj = cpt(s_max, side * 7.6)
        add_er_box_to_bm(bm_cat, (pj[0], gy + wall_h * 0.5, pj[1]), (1.6, wall_h, 11.0), rot_y_rad=ang_rad)
    pl_e = cpt(s_max, 0.0)
    add_er_box_to_bm(bm_cat, (pl_e[0], gy + 5.5 + (vault_h - 5.5) * 0.5, pl_e[1]), (1.6, vault_h - 5.5, 26.0), rot_y_rad=ang_rad)

    # Twin Monumental Gothic Colonnades (6 pairs of tall piers + overhead arcade beams)
    bay_s_list = [-16.0, -9.5, -3.0, 3.5, 10.0, 16.5]
    for bs in bay_s_list:
        for side in (-1, 1):
            # Inner nave pier at lat = +-8.2m
            pp = cpt(bs, side * 8.2)
            add_er_box_to_bm(bm_cat, (pp[0], gy + wall_h * 0.5, pp[1]), (1.8, wall_h, 1.8), rot_y_rad=ang_rad)
            # Pier plinth
            add_er_box_to_bm(bm_cat, (pp[0], gy + 0.6, pp[1]), (2.4, 1.2, 2.4), rot_y_rad=ang_rad)
            # Outer wall buttress pilaster
            pb = cpt(bs, side * (half_w - 0.5))
            add_er_box_to_bm(bm_cat, (pb[0], gy + wall_h * 0.5, pb[1]), (1.4, wall_h, 1.4), rot_y_rad=ang_rad)

        # Transverse pitched vault ribs spanning across the nave at each bay
        for side in (-1, 1):
            # Sloped rib from (lat = side*13, y = gy + wall_h) up to (lat = 0, y = gy + vault_h)
            lat0, y0 = side * half_w, gy + wall_h
            lat1, y1 = 0.0, gy + vault_h
            n_rib = 4
            for k in range(n_rib):
                f0, f1 = k / n_rib, (k + 1) / n_rib
                la, lb = lat0 + (lat1 - lat0) * f0, lat0 + (lat1 - lat0) * f1
                ya_r, yb_r = y0 + (y1 - y0) * f0, y0 + (y1 - y0) * f1
                pr = cpt(bs, 0.5 * (la + lb))
                add_er_box_to_bm(bm_cat, (pr[0], 0.5 * (ya_r + yb_r), pr[1]), (1.1, abs(yb_r - ya_r) + 0.8, abs(lb - la) + 0.6), rot_y_rad=ang_rad)

    # Vaulted Pitched Cathedral Roof Shell (stepped gothic vault panels)
    n_roof_strips = 6
    for side in (-1, 1):
        for k in range(n_roof_strips):
            f = (k + 0.5) / n_roof_strips
            lat = side * half_w * (1.0 - f)
            yr = gy + wall_h + (vault_h - wall_h) * f + 0.5
            pr = cpt(s_mid, lat)
            strip_w = (half_w / n_roof_strips) + 0.7
            add_er_box_to_bm(bm_cat, (pr[0], yr, pr[1]), (nave_len + 2.0, 1.1, strip_w), rot_y_rad=ang_rad)

    link_custom_mesh(col, "Cathedral_Vaulted_Structure", bm_cat, mat_key="wall")

    # Boss Fog Gate membrane at WSW entrance (s = -21.8m)
    bm_fog = bmesh.new()
    pf = cpt(-21.8, 0.0)
    add_er_box_to_bm(bm_fog, (pf[0], gy + 5.0, pf[1]), (0.35, 9.8, 7.8), rot_y_rad=ang_rad)
    link_custom_mesh(col, "Cathedral_Mohg_Fog_Gate", bm_fog, mat_key="fog")

    # Monumental Altar Dais & Sliding Altar (at ENE apse, s = +13.5..+20.5)
    # Dais rises gently via 3 steps (+0.9m) on the sides, leaving a clean open path behind the slid-aside altar!
    bm_dais = bmesh.new()
    # Stepped dais platform (flanking + front steps, with center notch so hidden passage is flush & walkable)
    for step_i, (s_st, h_st, w_st) in enumerate([(13.8, 0.3, 12.0), (14.6, 0.6, 11.2), (17.2, 0.9, 10.4)]):
        p_st = cpt(s_st, 0.0)
        len_st = 4.6 if step_i == 2 else 0.9
        add_er_box_to_bm(bm_dais, (p_st[0], gy + h_st * 0.5, p_st[1]), (len_st, h_st, w_st), rot_y_rad=ang_rad)
    # Stone sarcophagus / altar block slid slightly to the North (+3.4m lateral) to reveal the hidden passage!
    p_altar = cpt(18.0, 3.4)
    add_er_box_to_bm(bm_dais, (p_altar[0], gy + 0.9 + 1.1, p_altar[1]), (2.6, 2.2, 3.6), rot_y_rad=ang_rad)
    # Ornate Mohg throne / chest plinth on South side of dais
    p_chest = cpt(18.0, -3.4)
    add_er_box_to_bm(bm_dais, (p_chest[0], gy + 0.9 + 0.6, p_chest[1]), (1.6, 1.2, 2.2), rot_y_rad=ang_rad)
    link_custom_mesh(col, "Cathedral_Altar_Dais", bm_dais, mat_key="boss")

    # Interactive sliding-altar mechanism highlight (orange marker beside secret opening)
    bm_trig = bmesh.new()
    p_tr = cpt(20.6, 2.4)
    add_er_box_to_bm(bm_trig, (p_tr[0], gy + 1.5, p_tr[1]), (0.8, 2.6, 1.2), rot_y_rad=ang_rad)
    link_custom_mesh(col, "Cathedral_Hidden_Altar_Mechanism", bm_trig, mat_key="interactive")

    # Place Cathedral of the Forsaken Site of Grace Marker
    wb.add_grace_marker(col, "Cathedral_of_the_Forsaken", grace_cat)

    # -------------------------------------------------------------------------
    # HIDDEN DESCENDING PASSAGE BEHIND ALTAR -> FRENZIED FLAME SHAFT RIM
    # Runs from s = +20.0m (behind altar) to s = dist_to_shaft - shaft_r_in + 1.5 (~31.4m)
    # -------------------------------------------------------------------------
    s_pass_end = dist_to_shaft - shaft_r_in + 1.2  # ~31.07m (juts cleanly into shaft opening)
    s_pass_mid = 0.5 * (20.0 + s_pass_end)
    pass_len = s_pass_end - 20.0

    bm_hp_fl = bmesh.new()
    p_hp = cpt(s_pass_mid, 0.0)
    add_er_box_to_bm(bm_hp_fl, (p_hp[0], gy - 0.5, p_hp[1]), (pass_len + 1.0, 1.0, 4.6), rot_y_rad=ang_rad)
    link_custom_mesh(col, "Hidden_Altar_Passage_Floor", bm_hp_fl, mat_key="floor")

    bm_hp_w = bmesh.new()
    for side in (-1, 1):
        pw = cpt(s_pass_mid, side * 2.7)
        add_er_box_to_bm(bm_hp_w, (pw[0], gy + 2.8, pw[1]), (pass_len, 5.6, 0.9), rot_y_rad=ang_rad)
    add_er_box_to_bm(bm_hp_w, (p_hp[0], gy + 5.9, p_hp[1]), (pass_len, 0.8, 6.2), rot_y_rad=ang_rad)
    link_custom_mesh(col, "Hidden_Altar_Passage_Walls", bm_hp_w, mat_key="crypt")

    return ang_rad


# =============================================================================
# 4. 110m FRENZIED FLAME COFFIN PARKOUR SHAFT & PROSCRIPTION + THREE FINGERS SEAL
# =============================================================================
def build_frenzied_flame_shaft_and_proscription(col, spec):
    shaft = spec["verified_smithbox_landmarks"]["frenzied_flame_parkour_shaft"]
    grace_cat = spec["graces"]["cathedral_of_the_forsaken"]["pos"]    # [73.327, -298.487, -81.231]
    grace_ff = spec["graces"]["frenzied_flame_proscription"]["pos"]   # [125.644, -408.535, -61.213]

    scx, scz = shaft["shaft_center_xz"]       # [112.0, -68.0]
    r_in = shaft["shaft_diameter_m"] * 0.5    # 11.0m
    r_out = r_in + 2.0                        # 13.0m
    y_top = shaft["top_y"]                    # -298.487
    y_bot = shaft["bottom_y"]                 # -408.535 (110.048m drop!)
    n_tiers = shaft["coffin_ledge_tiers"]     # 16

    # Exact azimuths for top entry (from Cathedral) and bottom exit (to Frenzied Flame Proscription)
    entry_ang_deg = math.degrees(math.atan2(grace_cat[2] - scz, grace_cat[0] - scx))  # ~ -161.11 deg (WSW)
    exit_ang_deg = math.degrees(math.atan2(grace_ff[2] - scz, grace_ff[0] - scx))     # ~ +26.45 deg (ENE)

    openings = [
        {"angle_deg": entry_ang_deg, "arc_half_deg": 16.0, "y_min": y_top, "y_max": y_top + 6.5},
        {"angle_deg": exit_ang_deg, "arc_half_deg": 20.0, "y_min": y_bot, "y_max": y_bot + 8.5},
    ]

    # Monumental 110m vertical stone abyss cylinder
    build_cylindrical_shaft_shell(
        col, "Frenzied_Shaft_Outer_Wall_110m", (scx, scz), r_in, r_out,
        y_bot - 1.5, y_top + 14.0, segments=32, openings=openings, mat_key="crypt"
    )
    # Cavernous dome ceiling cap at top of shaft
    wb.add_cylinder(col, "Frenzied_Shaft_Ceiling_Cap", (scx, y_top + 14.8, scz), r_out, 1.6, segments=32, mat_key="crypt")

    # Bottom walkable floor of the shaft (EXACT Y = -408.535)
    wb.add_cylinder(col, "Frenzied_Shaft_Bottom_Floor", (scx, y_bot - 0.75, scz), r_out, 1.5, segments=32, mat_key="floor")

    # Top entry balcony jutting 3.6m into the abyss at Y = -298.487
    entry_rad = math.radians(entry_ang_deg)
    bm_balc = bmesh.new()
    bx = scx + (r_in - 1.5) * math.cos(entry_rad)
    bz = scz + (r_in - 1.5) * math.sin(entry_rad)
    add_er_box_to_bm(bm_balc, (bx, y_top - 0.4, bz), (4.2, 0.8, 4.4), rot_y_rad=entry_rad)
    link_custom_mesh(col, "Frenzied_Shaft_Top_Balcony", bm_balc, mat_key="floor")

    # -------------------------------------------------------------------------
    # 16 STAGGERED PROTRUDING STONE COFFIN LEDGES + WOODEN CROSS-BEAMS
    # Spiral descending from Y = -303.5 down to Y = -396.5 (avg step ~5.8m,
    # interspersed with wooden rafters so every parkour drop is <= 5.5m)
    # -------------------------------------------------------------------------
    bm_coffins = bmesh.new()
    bm_beams = bmesh.new()

    # Start right below entry balcony and spiral 2.25 full turns down to the bottom
    y_first_coffin = y_top - 4.8
    y_last_coffin = y_bot + 12.5
    dy_coffin = (y_last_coffin - y_first_coffin) / (n_tiers - 1)  # ~ -6.18m

    for i in range(n_tiers):
        # Spiral angle progressing 48 deg per tier (creates clear staggered jumpable arcs)
        ang = entry_rad + math.radians(28.0 + i * 48.0)
        yc = y_first_coffin + i * dy_coffin
        # Protruding stone coffin jutting 4.2m inward from shaft wall (R = 7.2..11.4m)
        r_mid = r_in - 1.9
        cx_c = scx + r_mid * math.cos(ang)
        cz_c = scz + r_mid * math.sin(ang)
        # Main coffin body
        add_er_box_to_bm(bm_coffins, (cx_c, yc - 0.45, cz_c), (4.2, 0.9, 1.9), rot_y_rad=ang)
        # Raised stone coffin lid lip (subtle architectural silhouette, walkable top at yc)
        add_er_box_to_bm(bm_coffins, (cx_c, yc - 0.1, cz_c), (3.8, 0.2, 1.5), rot_y_rad=ang)
        # Supporting stone corbel bracket underneath
        r_corb = r_in - 0.9
        add_er_box_to_bm(
            bm_coffins,
            (scx + r_corb * math.cos(ang), yc - 1.35, scz + r_corb * math.sin(ang)),
            (2.0, 1.0, 1.1),
            rot_y_rad=ang
        )

        # Every 2nd tier, place a massive wooden rafter beam spanning a chord across the shaft
        # at half-step elevation (yc - 3.0m) for safe intermediate landings!
        if i % 2 == 0 and i < n_tiers - 1:
            yb_beam = yc - 3.1
            b_ang = ang + math.radians(24.0)
            # Chord offset slightly off-center (3.5m from center) so it crosses under the coffin spiral
            chord_off = 3.5
            bx_c = scx + chord_off * math.cos(b_ang)
            bz_c = scz + chord_off * math.sin(b_ang)
            chord_len = 2.0 * math.sqrt(max(1.0, r_in * r_in - chord_off * chord_off)) + 0.8
            add_er_box_to_bm(bm_beams, (bx_c, yb_beam - 0.35, bz_c), (1.3, 0.7, chord_len), rot_y_rad=b_ang)
            # Secondary cross-plank brace
            if i % 4 == 0:
                add_er_box_to_bm(bm_beams, (scx, yb_beam - 0.35, scz), (1.1, 0.65, r_in * 2.0 + 0.4), rot_y_rad=b_ang + math.pi * 0.5)

    # Also add a lower ruined collapsible-floor ring at Y = y_bot + 7.5m with central breakaway drop hole
    build_annular_ring(col, "Frenzied_Shaft_Collapsible_Floor_Ring", (scx, scz), 4.8, r_in + 0.2, y_bot + 7.5, thickness=0.7, segments=24, mat_key="boss")
    # Stepped debris ledge at Y = y_bot + 3.8m so player drops cleanly onto y_bot without fall damage
    add_er_box_to_bm(bm_coffins, (scx + 3.5 * math.cos(math.radians(exit_ang_deg)), y_bot + 3.8 - 0.4, scz + 3.5 * math.sin(math.radians(exit_ang_deg))), (3.6, 0.8, 3.6), rot_y_rad=math.radians(exit_ang_deg))

    link_custom_mesh(col, "Frenzied_Shaft_Stone_Coffins", bm_coffins, mat_key="boss")
    link_custom_mesh(col, "Frenzied_Shaft_Wooden_Beams", bm_beams, mat_key="wood")

    # -------------------------------------------------------------------------
    # FRENZIED FLAME PROSCRIPTION SANCTUARY & GLOWING THREE FINGERS SEAL DOOR
    # Oriented from shaft center (112, -68) through Grace (125.644, -408.535, -61.213)
    # -------------------------------------------------------------------------
    exit_rad = math.radians(exit_ang_deg)
    ux, uz = math.cos(exit_rad), math.sin(exit_rad)
    rx, rz = -uz, ux

    def fpt(s, lat=0.0):
        return (scx + ux * s + rx * lat, scz + uz * s + rz * lat)

    # Chamber spans s = 10.0m (overlaps shaft rim) to s = 33.5m (Three Fingers Seal Door wall)
    # Grace sits at s = 15.24m (125.644, -408.535, -61.213)
    s_c0, s_c1 = 10.0, 33.5
    s_cmid = 0.5 * (s_c0 + s_c1)
    c_len = s_c1 - s_c0
    c_hw = 7.8
    c_h = 13.5

    bm_ff_fl = bmesh.new()
    p_cm = fpt(s_cmid, 0.0)
    add_er_box_to_bm(bm_ff_fl, (p_cm[0], y_bot - 0.6, p_cm[1]), (c_len + 1.5, 1.2, c_hw * 2.0 + 1.0), rot_y_rad=exit_rad)
    link_custom_mesh(col, "Frenzied_Proscription_Floor", bm_ff_fl, mat_key="floor")

    bm_ff_w = bmesh.new()
    for side in (-1, 1):
        pw = fpt(s_cmid, side * (c_hw + 0.6))
        add_er_box_to_bm(bm_ff_w, (pw[0], y_bot + c_h * 0.5, pw[1]), (c_len + 1.0, c_h, 1.2), rot_y_rad=exit_rad)
        # Charred gothic columns along sanctuary flanks
        for ps in (14.0, 19.5, 25.0, 30.0):
            pp = fpt(ps, side * (c_hw - 1.5))
            add_er_box_to_bm(bm_ff_w, (pp[0], y_bot + c_h * 0.5, pp[1]), (1.3, c_h, 1.3), rot_y_rad=exit_rad)
    # Ceiling & far end wall behind Three Fingers Seal Door
    add_er_box_to_bm(bm_ff_w, (p_cm[0], y_bot + c_h + 0.6, p_cm[1]), (c_len + 1.5, 1.2, c_hw * 2.0 + 2.4), rot_y_rad=exit_rad)
    p_end = fpt(s_c1 + 0.6, 0.0)
    add_er_box_to_bm(bm_ff_w, (p_end[0], y_bot + c_h * 0.5, p_end[1]), (1.6, c_h, c_hw * 2.0 + 2.0), rot_y_rad=exit_rad)
    link_custom_mesh(col, "Frenzied_Proscription_Enclosure", bm_ff_w, mat_key="crypt")

    # Place Frenzied Flame Proscription Site of Grace Marker
    wb.add_grace_marker(col, "Frenzied_Flame_Proscription", grace_ff)

    # -------------------------------------------------------------------------
    # GLOWING THREE FINGERS SEAL DOOR (at s = 32.0m, monumental seared stone doorway)
    # -------------------------------------------------------------------------
    bm_door_frame = bmesh.new()
    # Stepped approach threshold
    p_th = fpt(30.5, 0.0)
    add_er_box_to_bm(bm_door_frame, (p_th[0], y_bot + 0.2, p_th[1]), (3.0, 0.4, 8.0), rot_y_rad=exit_rad)
    # Monumental dark scorched stone doorframe jambs & lintel
    for side in (-1, 1):
        pj = fpt(32.2, side * 3.4)
        add_er_box_to_bm(bm_door_frame, (pj[0], y_bot + 4.8, pj[1]), (2.0, 9.6, 1.6), rot_y_rad=exit_rad)
    pl_d = fpt(32.2, 0.0)
    add_er_box_to_bm(bm_door_frame, (pl_d[0], y_bot + 9.4, pl_d[1]), (2.2, 1.8, 8.6), rot_y_rad=exit_rad)
    # Recessed dark charred stone door slab
    p_slab = fpt(32.6, 0.0)
    add_er_box_to_bm(bm_door_frame, (p_slab[0], y_bot + 4.4, p_slab[1]), (0.8, 8.6, 5.4), rot_y_rad=exit_rad)
    link_custom_mesh(col, "Three_Fingers_Seal_Door_Frame", bm_door_frame, mat_key="roof_deco")

    # Glowing Frenzied Flame emissive core & three seared vertical brand fissures
    frenzied_mat = get_custom_mat(
        "frenzied_seal",
        rgba=(1.0, 0.42, 0.06, 1.0),
        roughness=0.15,
        emission_rgba=(1.0, 0.38, 0.04, 1.0),
        emission_strength=6.0,
    )
    bm_glow = bmesh.new()
    # Glowing inner seam halo around door
    for side in (-1, 1):
        ps_g = fpt(32.15, side * 2.55)
        add_er_box_to_bm(bm_glow, (ps_g[0], y_bot + 4.4, ps_g[1]), (0.25, 8.2, 0.22), rot_y_rad=exit_rad)
    p_top_g = fpt(32.15, 0.0)
    add_er_box_to_bm(bm_glow, (p_top_g[0], y_bot + 8.45, p_top_g[1]), (0.25, 0.22, 5.2), rot_y_rad=exit_rad)
    # Three iconic seared vertical Frenzied Flame finger-brand fissures across the door face
    for lat_f, h_f, y_off in ((-1.15, 5.6, 4.3), (0.0, 6.8, 4.7), (1.15, 5.4, 4.2)):
        pf_g = fpt(32.10, lat_f)
        add_er_box_to_bm(bm_glow, (pf_g[0], y_bot + y_off, pf_g[1]), (0.28, h_f, 0.42), rot_y_rad=exit_rad)
    # Glowing base sigil bar
    p_base_g = fpt(32.10, 0.0)
    add_er_box_to_bm(bm_glow, (p_base_g[0], y_bot + 1.4, p_base_g[1]), (0.28, 0.55, 3.2), rot_y_rad=exit_rad)
    link_custom_mesh(col, "Three_Fingers_Seal_Door_Glow", bm_glow, custom_mat=frenzied_mat)


# =============================================================================
# 5. GEOMETRIC PORTAL & GRACE VERIFICATION
# =============================================================================
def verify_portals_and_graces(spec):
    """Verify exact portal floor elevation (dy=0.00m) and unobstructed doorway opening."""
    bpy.context.view_layer.update()
    portal_id = "P_08_10_forsaken_well_upper_entry"
    portal = spec["shared_portals"][portal_id]
    px, py, pz = portal["pos"]
    pw, ph = portal["w"], portal["h"]

    # Check floor slab exists at exact py
    floor_obj = bpy.data.objects.get("Portal_P_08_10_Floor_Slab")
    assert floor_obj is not None, "Missing Portal_P_08_10_Floor_Slab"
    world_zs = [(floor_obj.matrix_world @ Vector(c)).z for c in floor_obj.bound_box]  # Blender Z = ER Y
    top_y = max(world_zs)
    dy = abs(top_y - py)
    assert dy < 1e-4, f"Portal floor elevation mismatch: top_y={top_y}, expected={py}, dy={dy}"

    # Raycast / bbox clearance check through doorway opening at (px, py + 0.5..ph-0.5, pz)
    # Ensure Well_Outer_Shaft_240m does not have any polygon intersecting the doorway opening
    shaft_obj = bpy.data.objects.get("Well_Outer_Shaft_240m")
    assert shaft_obj is not None, "Missing Well_Outer_Shaft_240m"
    blocked = False
    for poly in shaft_obj.data.polygons:
        c = shaft_obj.matrix_world @ poly.center
        # Convert Blender (bx, by, bz) -> ER (bx, bz, by)
        ex, ey, ez = c.x, c.z, c.y
        if (px - 2.5 <= ex <= px + 2.5) and (py + 0.2 <= ey <= py + ph - 0.2) and (pz - pw * 0.45 <= ez <= pz + pw * 0.45):
            blocked = True
            break
    assert not blocked, f"Portal {portal_id} doorway is obstructed by Well_Outer_Shaft_240m!"

    print(f"[VERIFY OK] Portal {portal_id} @ {portal['pos']}: floor top_y={top_y:.3f} (dy={dy:.4f}m), doorway {pw}x{ph}m CLEAR.")
    return [
        {
            "id": portal_id,
            "pos": portal["pos"],
            "w": pw,
            "h": ph,
            "floor_top_y": round(top_y, 3),
            "dy_m": round(dy, 4),
            "doorway_clear": True,
        }
    ]


def main():
    spec_path = os.path.join(wb_repo_root(), "levels", "leyndell", "leyndell_master_spec.json")
    with open(spec_path, "r") as f:
        spec = json.load(f)

    col = wb.reset_scene("zone_10_forsaken_depths")

    build_forsaken_depths_well(col, spec)
    build_forsaken_depths_and_gallery(col, spec)
    build_cathedral_of_the_forsaken(col, spec)
    build_frenzied_flame_shaft_and_proscription(col, spec)

    portals_verified = verify_portals_and_graces(spec)

    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "leyndell")
    wb.export_zone("zone_10", out_dir, portals_verified=portals_verified, runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "leyndell"))


if __name__ == "__main__":
    main()
