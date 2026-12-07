"""
Leyndell Zone 07 Whitebox Builder
Queen's Bedchamber, Elden Throne & 108m Erdtree Entrance Door

Coordinate convention (Elden Ring world meters):
    X = East, Y = Up (elevation), Z = North
    Converted to Blender Z-up via whitebox_kit.er_to_bl(x, y, z) -> (x, z, y).

Exports:
    zones/zone_07.glb
    zones/zone_07.blend
    zones/zone_07_manifest.json
"""
import os
import sys
import json
import math
import bpy
import bmesh
from mathutils import Vector, Matrix

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
if BASE_DIR not in sys.path:
    sys.path.insert(0, BASE_DIR)

import whitebox_kit as wb

def wb_repo_root():
    return os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))


# ---------------------------------------------------------------------------
# Custom architectural bmesh builders (in Elden Ring coordinates)
# ---------------------------------------------------------------------------

def _new_mesh_obj(col, name: str, bm: bmesh.types.BMesh, mat_key: str):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    return wb._link_obj(col, obj, mat_key)


def add_disc_slab(col, name: str, center_xz, top_y: float, radius: float,
                  thickness: float = 0.8, segments: int = 48, mat_key: str = "floor",
                  arc_start_deg: float = 0.0, arc_end_deg: float = 360.0):
    """Create a circular or sectoral horizontal floor slab with exact top surface at `top_y`."""
    cx, cz = float(center_xz[0]), float(center_xz[1])
    y_top = float(top_y)
    y_bot = y_top - float(thickness)
    full_circle = abs(arc_end_deg - arc_start_deg) >= 359.9

    bm = bmesh.new()
    if full_circle:
        top_verts = []
        bot_verts = []
        for i in range(segments):
            ang = 2.0 * math.pi * i / segments
            x = cx + radius * math.cos(ang)
            z = cz + radius * math.sin(ang)
            top_verts.append(bm.verts.new(wb.er_to_bl(x, y_top, z)))
            bot_verts.append(bm.verts.new(wb.er_to_bl(x, y_bot, z)))
        bm.faces.new(top_verts)
        bm.faces.new(list(reversed(bot_verts)))
        for i in range(segments):
            ni = (i + 1) % segments
            bm.faces.new((bot_verts[i], bot_verts[ni], top_verts[ni], top_verts[i]))
    else:
        a0 = math.radians(arc_start_deg)
        a1 = math.radians(arc_end_deg)
        c_top = bm.verts.new(wb.er_to_bl(cx, y_top, cz))
        c_bot = bm.verts.new(wb.er_to_bl(cx, y_bot, cz))
        top_verts = []
        bot_verts = []
        for i in range(segments + 1):
            t = i / segments
            ang = a0 + (a1 - a0) * t
            x = cx + radius * math.cos(ang)
            z = cz + radius * math.sin(ang)
            top_verts.append(bm.verts.new(wb.er_to_bl(x, y_top, z)))
            bot_verts.append(bm.verts.new(wb.er_to_bl(x, y_bot, z)))
        for i in range(segments):
            bm.faces.new((c_top, top_verts[i], top_verts[i + 1]))
            bm.faces.new((c_bot, bot_verts[i + 1], bot_verts[i]))
            bm.faces.new((bot_verts[i], bot_verts[i + 1], top_verts[i + 1], top_verts[i]))
        bm.faces.new((c_bot, bot_verts[0], top_verts[0], c_top))
        bm.faces.new((c_top, top_verts[-1], bot_verts[-1], c_bot))

    return _new_mesh_obj(col, name, bm, mat_key)


def add_ring_wall_arc(col, name: str, center_xz, r_inner: float, r_outer: float,
                      y_bot: float, y_top: float, deg_start: float, deg_end: float,
                      segments: int = 24, mat_key: str = "wall"):
    """Build a solid cylindrical wall arc between deg_start and deg_end (ER atan2(dz, dx) degrees)."""
    cx, cz = float(center_xz[0]), float(center_xz[1])
    a0 = math.radians(deg_start)
    a1 = math.radians(deg_end)
    full = abs(deg_end - deg_start) >= 359.9
    n = max(3, segments)
    count = n if full else n + 1

    bm = bmesh.new()
    ib, it, ob, ot = [], [], [], []
    for i in range(count):
        ang = a0 + (a1 - a0) * (i / n)
        ca, sa = math.cos(ang), math.sin(ang)
        ib.append(bm.verts.new(wb.er_to_bl(cx + r_inner * ca, y_bot, cz + r_inner * sa)))
        it.append(bm.verts.new(wb.er_to_bl(cx + r_inner * ca, y_top, cz + r_inner * sa)))
        ob.append(bm.verts.new(wb.er_to_bl(cx + r_outer * ca, y_bot, cz + r_outer * sa)))
        ot.append(bm.verts.new(wb.er_to_bl(cx + r_outer * ca, y_top, cz + r_outer * sa)))

    for i in range(n):
        ni = (i + 1) % n if full else i + 1
        bm.faces.new((ib[i], it[i], it[ni], ib[ni]))
        bm.faces.new((ob[i], ob[ni], ot[ni], ot[i]))
        bm.faces.new((it[i], ot[i], ot[ni], it[ni]))
        bm.faces.new((ib[i], ib[ni], ob[ni], ob[i]))

    if not full:
        bm.faces.new((ib[0], ob[0], ot[0], it[0]))
        bm.faces.new((ib[-1], it[-1], ot[-1], ob[-1]))

    return _new_mesh_obj(col, name, bm, mat_key)


def add_pantheon_coffered_dome(col, name: str, center_xz, spring_y: float, crown_y: float,
                               inner_r: float, shell_t: float, oculus_r: float,
                               rad_segs: int = 32, ring_segs: int = 12,
                               n_ribs: int = 16, n_coffer_rings: int = 4):
    """
    Build a Pantheon-inspired coffered dome shell with an open central oculus,
    radial meridian ribs, concentric coffer rings, and a molded oculus compression ring.
    Exterior crown reaches exact `crown_y`.
    """
    cx, cz = float(center_xz[0]), float(center_xz[1])
    dome_h_outer = crown_y - spring_y
    outer_r = inner_r + shell_t
    dome_h_inner = max(1.0, dome_h_outer - shell_t * 0.75)

    # Parameter phi from 0 (springing equator) to phi_max (oculus edge)
    sin_oculus = min(0.95, oculus_r / inner_r)
    phi_max = math.acos(sin_oculus)  # cos(phi) = r / R -> at phi_max, cos(phi_max) = oculus_r / inner_r

    # 1. Main dome shell (inner & outer smooth surface with oculus opening)
    bm = bmesh.new()
    in_rings = []
    out_rings = []
    for r_i in range(ring_segs + 1):
        phi = phi_max * (r_i / ring_segs)
        cp, sp = math.cos(phi), math.sin(phi)
        ri = inner_r * cp
        yi = spring_y + dome_h_inner * sp
        # Scale outer radius smoothly to meet oculus ring cleanly at phi_max
        ro = oculus_r + (outer_r - oculus_r) * ((ri - oculus_r) / max(0.01, inner_r - oculus_r))
        yo = spring_y + dome_h_outer * sp
        in_row = []
        out_row = []
        for s_i in range(rad_segs):
            th = 2.0 * math.pi * s_i / rad_segs
            ct, st = math.cos(th), math.sin(th)
            in_row.append(bm.verts.new(wb.er_to_bl(cx + ri * ct, yi, cz + ri * st)))
            out_row.append(bm.verts.new(wb.er_to_bl(cx + ro * ct, yo, cz + ro * st)))
        in_rings.append(in_row)
        out_rings.append(out_row)

    for r_i in range(ring_segs):
        for s_i in range(rad_segs):
            ns = (s_i + 1) % rad_segs
            # Inner surface
            bm.faces.new((in_rings[r_i][s_i], in_rings[r_i][ns], in_rings[r_i + 1][ns], in_rings[r_i + 1][s_i]))
            # Outer surface
            bm.faces.new((out_rings[r_i][s_i], out_rings[r_i + 1][s_i], out_rings[r_i + 1][ns], out_rings[r_i][ns]))

    # Cap base ring and oculus rim
    for s_i in range(rad_segs):
        ns = (s_i + 1) % rad_segs
        bm.faces.new((in_rings[0][s_i], out_rings[0][s_i], out_rings[0][ns], in_rings[0][ns]))
        bm.faces.new((in_rings[-1][s_i], in_rings[-1][ns], out_rings[-1][ns], out_rings[-1][s_i]))

    _new_mesh_obj(col, f"{name}_shell", bm, "roof_deco")

    # 2. Interior Pantheon coffered ceiling ribs (radial meridian ribs + horizontal coffer rings)
    bm_ribs = bmesh.new()
    rib_depth = 0.55
    rib_half_w = 0.28

    # Radial ribs
    for k in range(n_ribs):
        th = 2.0 * math.pi * k / n_ribs
        ct, st = math.cos(th), math.sin(th)
        tx, tz = -st, ct  # tangent unit vector in XZ
        seg_steps = 10
        prev_quad = None
        for j in range(seg_steps + 1):
            phi = phi_max * (j / seg_steps)
            cp, sp = math.cos(phi), math.sin(phi)
            r_out_rib = inner_r * cp + 0.08
            r_in_rib = max(oculus_r, inner_r * cp - rib_depth * cp)
            y_out_rib = spring_y + dome_h_inner * sp + 0.05
            y_in_rib = spring_y + dome_h_inner * sp - rib_depth * sp

            p_ol = wb.er_to_bl(cx + r_out_rib * ct - rib_half_w * tx, y_out_rib, cz + r_out_rib * st - rib_half_w * tz)
            p_or = wb.er_to_bl(cx + r_out_rib * ct + rib_half_w * tx, y_out_rib, cz + r_out_rib * st + rib_half_w * tz)
            p_ir = wb.er_to_bl(cx + r_in_rib * ct + rib_half_w * tx, y_in_rib, cz + r_in_rib * st + rib_half_w * tz)
            p_il = wb.er_to_bl(cx + r_in_rib * ct - rib_half_w * tx, y_in_rib, cz + r_in_rib * st - rib_half_w * tz)
            quad = [bm_ribs.verts.new(p) for p in (p_ol, p_or, p_ir, p_il)]
            if prev_quad is not None:
                for m in range(4):
                    nm = (m + 1) % 4
                    bm_ribs.faces.new((prev_quad[m], prev_quad[nm], quad[nm], quad[m]))
            else:
                bm_ribs.faces.new(quad)
            prev_quad = quad
        bm_ribs.faces.new(list(reversed(prev_quad)))

    # Concentric coffer rings
    for c_i in range(1, n_coffer_rings + 1):
        phi = phi_max * (c_i / (n_coffer_rings + 1))
        cp, sp = math.cos(phi), math.sin(phi)
        r_mid = inner_r * cp
        y_mid = spring_y + dome_h_inner * sp
        ring_half_h = 0.28
        ring_prev = None
        first_quad = None
        for s_i in range(rad_segs):
            th = 2.0 * math.pi * s_i / rad_segs
            ct, st = math.cos(th), math.sin(th)
            r_in = r_mid - rib_depth * 0.85 * cp
            r_out = r_mid + 0.08
            y_lo = y_mid - ring_half_h
            y_hi = y_mid + ring_half_h
            q = [
                bm_ribs.verts.new(wb.er_to_bl(cx + r_out * ct, y_lo, cz + r_out * st)),
                bm_ribs.verts.new(wb.er_to_bl(cx + r_out * ct, y_hi, cz + r_out * st)),
                bm_ribs.verts.new(wb.er_to_bl(cx + r_in * ct, y_hi, cz + r_in * st)),
                bm_ribs.verts.new(wb.er_to_bl(cx + r_in * ct, y_lo, cz + r_in * st)),
            ]
            if ring_prev is not None:
                for m in range(4):
                    nm = (m + 1) % 4
                    bm_ribs.faces.new((ring_prev[m], ring_prev[nm], q[nm], q[m]))
            else:
                first_quad = q
            ring_prev = q
        for m in range(4):
            nm = (m + 1) % 4
            bm_ribs.faces.new((ring_prev[m], ring_prev[nm], first_quad[nm], first_quad[m]))

    _new_mesh_obj(col, f"{name}_coffer_ribs", bm_ribs, "wall")

    # 3. Oculus compression ring lip reaching exact crown_y
    add_ring_wall_arc(
        col, f"{name}_oculus_ring", center_xz,
        r_inner=oculus_r, r_outer=oculus_r + 1.1,
        y_bot=crown_y - 1.1, y_top=crown_y,
        deg_start=0.0, deg_end=360.0, segments=rad_segs, mat_key="roof_deco"
    )


def add_pointed_erdtree_archway(col, name: str, center_xz, axis_ux: float, axis_uz: float,
                                base_y: float, crown_y: float, inner_w: float,
                                pier_w: float, depth: float):
    """
    Build the monumental 108m tall Erdtree Entrance Door archway (base_y=65.0 -> crown_y=173.0)
    with massive fluted Erdtree trunk piers, pointed gothic arch crown, and criss-crossing
    Radagon thorns in the upper opening (leaving the lower 14m walkthrough open).
    """
    cx, cz = float(center_xz[0]), float(center_xz[1])
    # Right vector perpendicular to forward axis (axis_ux, axis_uz)
    rx, rz = -axis_uz, axis_ux
    yaw_deg = math.degrees(math.atan2(axis_uz, axis_ux))

    total_h = crown_y - base_y  # 108.0m
    half_w = inner_w * 0.5      # 16.0m
    jamb_h = total_h * 0.58     # ~62.6m straight jambs before pointed arch springs
    arch_h = total_h - jamb_h   # ~45.4m pointed arch rise to exact crown_y = 173.0

    def local_to_er(fwd: float, right: float, y: float):
        return (cx + axis_ux * fwd + rx * right, y, cz + axis_uz * fwd + rz * right)

    # 1. Flanking monumental Erdtree trunk piers (left & right)
    for sign, tag in ((-1.0, "L"), (1.0, "R")):
        pier_center_r = sign * (half_w + pier_w * 0.5)
        p_er = local_to_er(0.0, pier_center_r, base_y + total_h * 0.52)
        wb.add_box(col, f"{name}_pier_{tag}", p_er, (depth, total_h * 1.04, pier_w),
                   mat_key="wall", rot_y_deg=yaw_deg)

        # Stepped outer Erdtree bark buttresses flaring outward at the base
        for b_idx, (bw_off, bh, bd) in enumerate(((pier_w * 0.55, total_h * 0.78, depth * 1.35),
                                                   (pier_w * 0.95, total_h * 0.45, depth * 1.65))):
            b_er = local_to_er(0.0, sign * (half_w + pier_w * 0.5 + bw_off), base_y + bh * 0.5)
            wb.add_box(col, f"{name}_buttress_{tag}_{b_idx}", b_er, (bd, bh, pier_w * 0.55),
                       mat_key="cliff", rot_y_deg=yaw_deg)

        # Tall vertical golden-wood trunk ribs along the inner jambs
        for rib_f in (-depth * 0.36, 0.0, depth * 0.36):
            rib_er = local_to_er(rib_f, sign * (half_w + 0.5), base_y + jamb_h * 0.5)
            wb.add_cylinder(col, f"{name}_jamb_rib_{tag}_{rib_f:.1f}", rib_er, 0.85, jamb_h,
                            segments=10, mat_key="wood")

    # 2. Pointed monumental arch voussoir shell (exact inner apex at crown_y = 173.0)
    bm = bmesh.new()
    arch_segs = 14
    outer_extra_h = 5.0  # Exterior Erdtree trunk crest reaches Y = 178.0 (within spec max 180.0)
    outer_half_w = half_w + pier_w
    half_d = depth * 0.5

    for sign in (-1.0, 1.0):
        # Build one side of the pointed arch from springing (t=0) to apex (t=1)
        prev_ring = None
        for i in range(arch_segs + 1):
            t = i / arch_segs
            # Smooth Gothic pointed curve: r goes from half_w to 0, y goes from base_y+jamb_h to crown_y
            # Using circular-like ease: r = half_w * cos(t * pi/2), y = base_y + jamb_h + arch_h * sin(t * pi/2)
            # Slightly sharper pointed profile: r = half_w * (1 - t)^1.25, y = base_y + jamb_h + arch_h * sin(t * pi/2)
            r_in = sign * half_w * ((1.0 - t) ** 1.15)
            y_in = base_y + jamb_h + arch_h * math.sin(t * math.pi * 0.5)

            r_out = sign * (outer_half_w * (1.0 - 0.82 * t))
            y_out = base_y + jamb_h + (arch_h + outer_extra_h) * math.sin(t * math.pi * 0.5) + 3.0 * (1.0 - t)

            pts = [
                wb.er_to_bl(*local_to_er(-half_d, r_in, y_in)),
                wb.er_to_bl(*local_to_er( half_d, r_in, y_in)),
                wb.er_to_bl(*local_to_er( half_d, r_out, y_out)),
                wb.er_to_bl(*local_to_er(-half_d, r_out, y_out)),
            ]
            ring = [bm.verts.new(p) for p in pts]
            if prev_ring is not None:
                for m in range(4):
                    nm = (m + 1) % 4
                    bm.faces.new((prev_ring[m], prev_ring[nm], ring[nm], ring[m]))
            else:
                bm.faces.new(ring)
            prev_ring = ring
        bm.faces.new(list(reversed(prev_ring)))

    _new_mesh_obj(col, f"{name}_pointed_arch", bm, "wall")

    # 3. Monumental Erdtree trunk upper lintel / bark canopy framing the crown (up to Y=178.0)
    crown_block_er = local_to_er(0.0, 0.0, crown_y + 2.5)
    wb.add_box(col, f"{name}_crown_keystone", crown_block_er, (depth * 1.1, 5.0, 14.0),
               mat_key="wood", rot_y_deg=yaw_deg)

    # 4. Impenetrable Radagon Thorns lattice across the upper archway (Y = 80.0 -> 168.0)
    #    Lower 15m (Y = 65.0 -> 80.0) stays cleanly open for walkable access into the interior threshold!
    bm_thorns = bmesh.new()
    thorn_tiers = [
        (-15.5, 84.0,  15.5, 114.0, 1.15),
        ( 15.5, 84.0, -15.5, 114.0, 1.15),
        (-15.5, 106.0, 14.5, 138.0, 1.05),
        ( 15.5, 106.0,-14.5, 138.0, 1.05),
        (-13.0, 128.0,  9.5, 156.0, 0.95),
        ( 13.0, 128.0, -9.5, 156.0, 0.95),
        ( -8.0, 146.0,  4.0, 168.0, 0.80),
        (  8.0, 146.0, -4.0, 168.0, 0.80),
    ]
    for r1, y1, r2, y2, thick in thorn_tiers:
        p1 = wb.er_to_bl(*local_to_er(0.0, r1, y1))
        p2 = wb.er_to_bl(*local_to_er(0.0, r2, y2))
        v = p2 - p1
        length = v.length
        mid = 0.5 * (p1 + p2)
        rot_quat = Vector((1, 0, 0)).rotation_difference(v.normalized())
        mat = Matrix.Translation(mid) @ rot_quat.to_matrix().to_4x4() @ Matrix.Diagonal((length, thick, thick, 1.0))
        bmesh.ops.create_cube(bm_thorns, size=1.0, matrix=mat)

    _new_mesh_obj(col, f"{name}_radagon_thorns", bm_thorns, "wood")

    # 5. Glowing golden light veil recessed inside the Erdtree entrance (behind the doorway plane)
    veil_er = local_to_er(depth * 0.42, 0.0, base_y + 52.0)
    wb.add_box(col, f"{name}_golden_light_veil", veil_er, (0.6, 86.0, inner_w * 0.72),
               mat_key="fog", rot_y_deg=yaw_deg)


# ---------------------------------------------------------------------------
# Zone 07 Master Assembly
# ---------------------------------------------------------------------------

def build_zone_07():
    spec_path = os.path.join(wb_repo_root(), "levels", "leyndell", "leyndell_master_spec.json")
    with open(spec_path, "r") as f:
        spec = json.load(f)

    # Read authoritative coordinates from leyndell_master_spec.json
    qb_pos = spec["graces"]["queens_bedchamber"]["pos"]            # [-57.48, 47.51, -304.18]
    et_pos = spec["graces"]["elden_throne"]["pos"]                 # [34.66, 64.98, -412.74]
    mid_pos = spec["extra_anchor_points"]["bedchamber_to_throne_grand_stair"]["pos"]  # [-9.33, 56.23, -355.47]
    door_in_pos = spec["extra_anchor_points"]["erdtree_door_interior_threshold"]["pos"]  # [84.16, 79.06, -477.32]
    portal_spec = spec["shared_portals"]["P_06_07_sanctuary_east_root_bridge"]
    p_pos = portal_spec["pos"]                                     # [-98.0, 38.5, -345.0]
    p_w = float(portal_spec["w"])                                  # 6.0
    p_h = float(portal_spec["h"])                                  # 8.0

    dome_spec = spec["verified_smithbox_landmarks"]["queens_bedchamber_dome"]
    dome_r = float(dome_spec["interior_dome_radius_m"])            # 16.0
    oculus_r = float(dome_spec["oculus_diameter_m"]) * 0.5         # 2.8
    dome_crown_y = float(dome_spec["dome_crown_y"])                # 67.5 (60.0m above city road Y=7.5)

    door_spec = spec["verified_smithbox_landmarks"]["erdtree_entrance_door"]
    door_base_y = float(door_spec["base_y"])                       # 65.0
    door_crown_y = float(door_spec["crown_y"])                     # 173.0 (108.0m tall)
    door_w = float(door_spec["archway_width_m"])                   # 32.0

    col = wb.reset_scene("zone_07")

    # =========================================================================
    # 1. SHARED PORTAL P_06_07_sanctuary_east_root_bridge & ASCENT TO BEDCHAMBER
    # =========================================================================
    px, py, pz = map(float, p_pos)
    qbx, qby, qbz = map(float, qb_pos)

    dx_pq = qbx - px
    dz_pq = qbz - pz
    dist_pq = math.hypot(dx_pq, dz_pq)  # ~57.52m
    ux_pq, uz_pq = dx_pq / dist_pq, dz_pq / dist_pq
    rx_pq, rz_pq = -uz_pq, ux_pq
    yaw_pq_deg = math.degrees(math.atan2(dz_pq, dx_pq))  # ~+45.2 deg

    # Flush walkable portal floor slab at EXACT Y = 38.50 (dy = 0.00m)
    portal_slab_t = 0.8
    wb.add_box(
        col, "P_06_07_portal_floor_slab",
        (px + ux_pq * 2.5, py - portal_slab_t * 0.5, pz + uz_pq * 2.5),
        (11.0, portal_slab_t, 9.6),
        mat_key="floor", rot_y_deg=yaw_pq_deg
    )

    # Unobstructed portal archway frame right at (-98.0, 38.50, -345.0)
    clear_w = p_w + 0.4   # 6.4m >= 6.0m
    clear_h = p_h + 0.4   # 8.4m >= 8.0m
    pier_t = 1.6
    for sign, tag in ((-1.0, "L"), (1.0, "R")):
        wb.add_box(
            col, f"P_06_07_arch_pier_{tag}",
            (px + rx_pq * sign * (clear_w * 0.5 + pier_t * 0.5),
             py + (clear_h + 2.0) * 0.5,
             pz + rz_pq * sign * (clear_w * 0.5 + pier_t * 0.5)),
            (1.8, clear_h + 2.0, pier_t),
            mat_key="wall", rot_y_deg=yaw_pq_deg
        )
    wb.add_box(
        col, "P_06_07_arch_lintel",
        (px, py + clear_h + 1.0, pz),
        (1.8, 2.0, clear_w + 2.0 * pier_t),
        mat_key="wall", rot_y_deg=yaw_pq_deg
    )

    # Ascending ceremonial root-bridge stair from portal landing (d=7.5m) up to QB outer terrace (d=37.0m)
    stair_pq_start = (px + ux_pq * 7.5, py, pz + uz_pq * 7.5)
    stair_pq_end = (px + ux_pq * 37.0, qby, pz + uz_pq * 37.0)
    wb.add_stairs(col, "Portal_to_Bedchamber_Stair", stair_pq_start, stair_pq_end,
                  width=7.0, step_h=0.25, mat_key="stairs", add_rails=True)

    # Organic giant Erdtree root support beams under the portal bridge
    for sign, tag in ((-1.0, "L"), (1.0, "R")):
        r_start = (px + ux_pq * 4.0 + rx_pq * sign * 3.8, py - 1.2, pz + uz_pq * 4.0 + rz_pq * sign * 3.8)
        r_end = (px + ux_pq * 39.0 + rx_pq * sign * 3.8, qby - 1.2, pz + uz_pq * 39.0 + rz_pq * sign * 3.8)
        wb.add_ramp(col, f"Portal_Root_Support_{tag}", r_start, r_end, width=1.6, thickness=1.8, mat_key="wood")

    # Outer SW terrace / entry vestibule slab at exact Y = 47.51 connecting stair top into Bedchamber rotunda
    vest_cx = px + ux_pq * 40.0
    vest_cz = pz + uz_pq * 40.0
    wb.add_box(
        col, "Bedchamber_SW_Terrace_Floor",
        (vest_cx, qby - 0.4, vest_cz),
        (9.0, 0.8, 10.0),
        mat_key="floor", rot_y_deg=yaw_pq_deg
    )
    # Flanking balustrades on SW terrace
    for sign, tag in ((-1.0, "L"), (1.0, "R")):
        wb.add_box(
            col, f"Bedchamber_SW_Balustrade_{tag}",
            (vest_cx + rx_pq * sign * 4.6, qby + 0.7, vest_cz + rz_pq * sign * 4.6),
            (7.5, 1.4, 0.6),
            mat_key="wall", rot_y_deg=yaw_pq_deg
        )

    # =========================================================================
    # 2. QUEEN'S BEDCHAMBER (Pantheon Circular Domed Rotunda, Crown Y=67.5)
    # =========================================================================
    # Circular rotunda floor (exact top at Y = 47.51)
    add_disc_slab(col, "Queens_Bedchamber_Floor", (qbx, qbz), top_y=qby,
                  radius=dome_r + 2.6, thickness=1.2, segments=48, mat_key="floor")

    # Foundation plinth drum beneath the bedchamber
    add_ring_wall_arc(col, "Queens_Bedchamber_Substructure", (qbx, qbz),
                      r_inner=dome_r - 1.0, r_outer=dome_r + 2.8,
                      y_bot=38.0, y_top=qby - 1.2, deg_start=0.0, deg_end=360.0,
                      segments=32, mat_key="cliff")

    # Compute exact angular openings in the circular drum wall:
    # - SW entrance from Portal: angle = atan2(-uz_pq, -ux_pq) ~= -134.8 deg
    # - SE grand exit toward Grand Stair / Elden Throne:
    mx, my, mz = map(float, mid_pos)
    dx_qm = mx - qbx
    dz_qm = mz - qbz
    dist_qm = math.hypot(dx_qm, dz_qm)
    ux_qm, uz_qm = dx_qm / dist_qm, dz_qm / dist_qm
    rx_qm, rz_qm = -uz_qm, ux_qm
    ang_se_deg = math.degrees(math.atan2(dz_qm, dx_qm))       # ~-46.8 deg
    ang_sw_deg = math.degrees(math.atan2(-uz_pq, -ux_pq))     # ~-134.8 deg
    ang_nw_deg = ang_se_deg + 180.0                           # ~+133.2 deg (flanking corridor W/NW)
    ang_ne_deg = ang_sw_deg + 180.0                           # ~+45.2 deg  (flanking corridor E/NE)

    spring_y = 55.5  # Drum rises from 47.51 to 55.5 (~8.0m); dome rises 12.0m to exact Y = 67.50
    drum_outer_r = dome_r + 1.8

    # Define 4 arched openings (center_deg, half_span_deg, arch_top_y)
    openings = sorted([
        (ang_sw_deg, 13.0, qby + 6.8),  # SW entrance (~7.2m wide, 6.8m high)
        (ang_se_deg, 15.0, qby + 7.2),  # SE grand stair exit (~8.4m wide, 7.2m high)
        (ang_ne_deg, 10.5, qby + 6.0),  # NE flanking corridor arch
        (ang_nw_deg, 10.5, qby + 6.0),  # NW flanking corridor arch
    ], key=lambda item: item[0])

    # Build solid drum wall piers between consecutive openings + lintels above openings
    for idx, (c_deg, h_span, arch_top_y) in enumerate(openings):
        # Lintel arc over opening up to spring_y
        add_ring_wall_arc(
            col, f"Bedchamber_Drum_Lintel_{idx}", (qbx, qbz),
            r_inner=dome_r, r_outer=drum_outer_r,
            y_bot=arch_top_y, y_top=spring_y,
            deg_start=c_deg - h_span, deg_end=c_deg + h_span,
            segments=8, mat_key="wall"
        )
        # Solid drum pier from end of this opening to start of next opening
        next_c, next_h, _ = openings[(idx + 1) % len(openings)]
        seg_start = c_deg + h_span
        seg_end = next_c - next_h
        if seg_end < seg_start:
            seg_end += 360.0
        add_ring_wall_arc(
            col, f"Bedchamber_Drum_Pier_{idx}", (qbx, qbz),
            r_inner=dome_r, r_outer=drum_outer_r,
            y_bot=qby, y_top=spring_y,
            deg_start=seg_start, deg_end=seg_end,
            segments=12, mat_key="wall"
        )

    # Interior Corinthian-style perimeter columns around the rotunda
    n_cols = 16
    for i in range(n_cols):
        ang_deg = -180.0 + i * (360.0 / n_cols)
        # Skip columns that would block any of the 4 openings
        blocked = False
        for c_deg, h_span, _ in openings:
            diff = abs(((ang_deg - c_deg + 180.0) % 360.0) - 180.0)
            if diff < h_span + 3.0:
                blocked = True
                break
        if blocked:
            continue
        rad = math.radians(ang_deg)
        col_r = dome_r - 1.1
        wb.add_cylinder(
            col, f"Bedchamber_Col_{i}",
            (qbx + col_r * math.cos(rad), qby + (spring_y - qby) * 0.5, qbz + col_r * math.sin(rad)),
            radius=0.55, height=(spring_y - qby), segments=12, mat_key="boss"
        )

    # Cornice ring at dome springing line
    add_ring_wall_arc(
        col, "Bedchamber_Cornice_Ring", (qbx, qbz),
        r_inner=dome_r - 0.9, r_outer=drum_outer_r + 0.5,
        y_bot=spring_y - 0.7, y_top=spring_y + 0.3,
        deg_start=0.0, deg_end=360.0, segments=48, mat_key="boss"
    )

    # Pantheon coffered dome with open central oculus (crown at exact Y = 67.50)
    add_pantheon_coffered_dome(
        col, "Queens_Bedchamber_Dome", (qbx, qbz),
        spring_y=spring_y, crown_y=dome_crown_y,
        inner_r=dome_r, shell_t=1.2, oculus_r=oculus_r,
        rad_segs=32, ring_segs=12, n_ribs=16, n_coffer_rings=4
    )

    # Monumental Stone Bed Plinth (Marika's stone bed) on the North side of the rotunda,
    # offset clear of the Grace at (-57.48, 47.51, -304.18)
    bed_cx, bed_cz = qbx + 0.5, qbz + 8.8
    # 2-tier stepped marble dais
    wb.add_box(col, "Queens_Bed_Dais_Step1", (bed_cx, qby + 0.20, bed_cz), (9.6, 0.40, 7.6), mat_key="boss")
    wb.add_box(col, "Queens_Bed_Dais_Step2", (bed_cx, qby + 0.55, bed_cz), (8.2, 0.30, 6.2), mat_key="boss")
    # Monumental carved stone bed slab & headboard
    wb.add_box(col, "Queens_Bed_Stone_Plinth", (bed_cx, qby + 1.35, bed_cz), (6.4, 1.30, 4.6), mat_key="floor")
    wb.add_box(col, "Queens_Bed_Headboard", (bed_cx, qby + 3.20, bed_cz + 2.0), (6.8, 3.60, 0.75), mat_key="wall")
    # Four corner stone canopy posts framing the bed
    for sx in (-3.2, 3.2):
        for sz in (-2.2, 2.2):
            wb.add_cylinder(col, f"Queens_Bed_Post_{sx:.0f}_{sz:.0f}",
                            (bed_cx + sx, qby + 3.8, bed_cz + sz), 0.32, 6.2, segments=10, mat_key="boss")

    # Flanking arched side corridors (NE and NW wings extending off the circular drum)
    for tag, ang_deg in (("NE", ang_ne_deg), ("NW", ang_nw_deg)):
        rad = math.radians(ang_deg)
        ux, uz = math.cos(rad), math.sin(rad)
        rx, rz = -uz, ux
        corr_len = 16.0
        corr_w = 6.2
        corr_h = 6.4
        c_mid_r = dome_r + 1.0 + corr_len * 0.5
        ccx, ccz = qbx + ux * c_mid_r, qbz + uz * c_mid_r
        # Floor & vaulted ceiling slab
        wb.add_box(col, f"Bedchamber_Corridor_{tag}_Floor", (ccx, qby - 0.4, ccz),
                   (corr_len, 0.8, corr_w + 1.4), mat_key="floor", rot_y_deg=ang_deg)
        wb.add_box(col, f"Bedchamber_Corridor_{tag}_Roof", (ccx, qby + corr_h + 0.4, ccz),
                   (corr_len, 0.8, corr_w + 1.4), mat_key="roof_deco", rot_y_deg=ang_deg)
        # Arched side walls (colonaded piers + overhead frieze)
        for sign, stag in ((-1.0, "L"), (1.0, "R")):
            wb.add_box(col, f"Bedchamber_Corridor_{tag}_Frieze_{stag}",
                       (ccx + rx * sign * (corr_w * 0.5 + 0.4), qby + corr_h - 0.8, ccz + rz * sign * (corr_w * 0.5 + 0.4)),
                       (corr_len, 1.6, 0.8), mat_key="wall", rot_y_deg=ang_deg)
            for p_i in range(4):
                d = dome_r + 2.5 + p_i * 4.2
                wb.add_cylinder(col, f"Bedchamber_Corridor_{tag}_Pier_{stag}_{p_i}",
                                (qbx + ux * d + rx * sign * (corr_w * 0.5 + 0.4),
                                 qby + (corr_h - 1.4) * 0.5,
                                 qbz + uz * d + rz * sign * (corr_w * 0.5 + 0.4)),
                                0.5, corr_h - 1.4, segments=10, mat_key="wall")
        # End apse wall with recessed tall window slit
        end_r = dome_r + 1.0 + corr_len
        wb.add_box(col, f"Bedchamber_Corridor_{tag}_EndWall",
                   (qbx + ux * end_r, qby + corr_h * 0.5, qbz + uz * end_r),
                   (0.9, corr_h, corr_w + 1.4), mat_key="wall", rot_y_deg=ang_deg)

    # Site of Grace: Queen's Bedchamber
    wb.add_grace_marker(col, "Queens_Bedchamber", qb_pos)

    # =========================================================================
    # 3. GRAND ASCENDING ROYAL STAIRWAY (Queen's Bedchamber -> Mid -> Elden Throne)
    # =========================================================================
    # SE exit porch at Y = 47.51 connecting Bedchamber drum to lower grand flight
    porch_r = dome_r + 4.5
    wb.add_box(
        col, "Bedchamber_SE_Porch_Floor",
        (qbx + ux_qm * porch_r, qby - 0.4, qbz + uz_qm * porch_r),
        (9.0, 0.8, 15.0),
        mat_key="floor", rot_y_deg=ang_se_deg
    )

    # Lower Grand Flight: from d=23.0m (Y=47.51) to d=61.0m (Y=56.23) along QB -> MID
    low_start = (qbx + ux_qm * 23.0, qby, qbz + uz_qm * 23.0)
    low_end = (qbx + ux_qm * 61.0, my, qbz + uz_qm * 61.0)
    wb.add_stairs(col, "Grand_Royal_Stair_Lower", low_start, low_end,
                  width=13.0, step_h=0.25, mat_key="stairs", add_rails=True)

    # Colonnade pillars flanking the lower grand stair
    for i in range(6):
        t = (i + 0.5) / 6.0
        d = 23.0 + t * 38.0
        y_col_base = qby + t * (my - qby)
        for sign, tag in ((-1.0, "L"), (1.0, "R")):
            wb.add_cylinder(
                col, f"Grand_Stair_Lower_Col_{tag}_{i}",
                (qbx + ux_qm * d + rx_qm * sign * 7.6, y_col_base + 5.0, qbz + uz_qm * d + rz_qm * sign * 7.6),
                0.75, 10.0, segments=12, mat_key="boss"
            )

    # Mid-Landing Ceremonial Plaza at exact anchor bedchamber_to_throne_grand_stair (-9.33, 56.23, -355.47)
    etx, ety, etz = map(float, et_pos)
    dx_me = etx - mx
    dz_me = etz - mz
    dist_me = math.hypot(dx_me, dz_me)  # ~72.21m
    ux_me, uz_me = dx_me / dist_me, dz_me / dist_me
    rx_me, rz_me = -uz_me, ux_me
    ang_me_deg = math.degrees(math.atan2(dz_me, dx_me))  # ~-52.47 deg
    ang_mid_deg = 0.5 * (ang_se_deg + ang_me_deg)

    wb.add_box(
        col, "Grand_Stair_Mid_Landing",
        (mx, my - 0.5, mz),
        (19.0, 1.0, 19.0),
        mat_key="floor", rot_y_deg=ang_mid_deg
    )
    # Triumphal arch & twin viewing pavilions flanking the mid-landing
    for sign, tag in ((-1.0, "L"), (1.0, "R")):
        wb.add_box(
            col, f"Mid_Landing_Pier_{tag}",
            (mx + rx_me * sign * 8.2, my + 6.5, mz + rz_me * sign * 8.2),
            (3.2, 13.0, 2.6),
            mat_key="wall", rot_y_deg=ang_mid_deg
        )
    wb.add_box(
        col, "Mid_Landing_Arch_Lintel",
        (mx, my + 12.2, mz),
        (3.2, 2.4, 19.0),
        mat_key="wall", rot_y_deg=ang_mid_deg
    )

    # Upper Grand Flight: from mid-landing SE edge (d=9.0m from MID) to Elden Throne NW arena rim (d=40.0m from MID)
    # Note: dist_me = 72.21m, Elden Throne circular plaza radius = 34.0m -> rim is at d = 72.21 - 34.0 = 38.21m!
    up_start = (mx + ux_me * 8.5, my, mz + uz_me * 8.5)
    up_end = (mx + ux_me * 39.0, ety, mz + uz_me * 39.0)
    wb.add_stairs(col, "Grand_Royal_Stair_Upper", up_start, up_end,
                  width=14.0, step_h=0.25, mat_key="stairs", add_rails=True)

    # Colonnade pillars flanking the upper grand stair
    for i in range(5):
        t = (i + 0.5) / 5.0
        d = 8.5 + t * 30.5
        y_col_base = my + t * (ety - my)
        for sign, tag in ((-1.0, "L"), (1.0, "R")):
            wb.add_cylinder(
                col, f"Grand_Stair_Upper_Col_{tag}_{i}",
                (mx + ux_me * d + rx_me * sign * 8.2, y_col_base + 5.5, mz + uz_me * d + rz_me * sign * 8.2),
                0.85, 11.0, segments=12, mat_key="boss"
            )

    # Boss Fog Gate Arch at the top of the Upper Grand Stair entering Elden Throne arena
    fog_d = 38.5
    fx, fz = mx + ux_me * fog_d, mz + uz_me * fog_d
    wb.add_box(col, "Elden_Throne_Fog_Gate", (fx, ety + 4.5, fz), (0.5, 9.0, 12.0),
               mat_key="fog", rot_y_deg=ang_me_deg)
    for sign, tag in ((-1.0, "L"), (1.0, "R")):
        wb.add_box(col, f"Elden_Throne_Entry_Pier_{tag}",
                   (fx + rx_me * sign * 7.2, ety + 6.0, fz + rz_me * sign * 7.2),
                   (2.8, 12.0, 2.4), mat_key="wall", rot_y_deg=ang_me_deg)
    wb.add_box(col, "Elden_Throne_Entry_Lintel", (fx, ety + 11.2, fz), (2.8, 2.2, 16.8),
               mat_key="wall", rot_y_deg=ang_me_deg)

    # =========================================================================
    # 4. ELDEN THRONE / MORGOTT BOSS PLAZA (Semircircular Amphitheater, Y=64.98)
    # =========================================================================
    # Axis from Elden Throne to Erdtree Entrance Door Interior Threshold
    dix, diy, diz = map(float, door_in_pos)
    dx_ed = dix - etx
    dz_ed = diz - etz
    dist_ed = math.hypot(dx_ed, dz_ed)  # ~81.37m
    ux_ed, uz_ed = dx_ed / dist_ed, dz_ed / dist_ed
    rx_ed, rz_ed = -uz_ed, ux_ed
    ang_ed_deg = math.degrees(math.atan2(dz_ed, dx_ed))  # ~-52.53 deg

    arena_r = 34.0
    # Main circular/semicircular boss arena floor at exact Y = 64.98
    add_disc_slab(col, "Elden_Throne_Arena_Floor", (etx, etz), top_y=ety,
                  radius=arena_r, thickness=1.8, segments=64, mat_key="boss")

    # Massive cliff/masonry substructure beneath the Elden Throne plateau
    add_disc_slab(col, "Elden_Throne_Plateau_Base", (etx, etz), top_y=ety - 1.8,
                  radius=arena_r + 2.5, thickness=16.0, segments=48, mat_key="cliff")

    # Sweeping semicircular amphitheater parapet & colonnade along the NE and SW arcs
    # (leaving wide open entrances at NW for the Grand Stair and SE for the Erdtree Door!)
    for tag, a_start, a_end in (
        ("NE_Arc", ang_ed_deg + 32.0, ang_ed_deg + 148.0),
        ("SW_Arc", ang_ed_deg - 148.0, ang_ed_deg - 32.0),
    ):
        # Stepped amphitheater rim seating / balustrade
        add_ring_wall_arc(
            col, f"Elden_Throne_Rim_Step_{tag}", (etx, etz),
            r_inner=arena_r - 2.4, r_outer=arena_r + 0.4,
            y_bot=ety, y_top=ety + 0.9,
            deg_start=a_start, deg_end=a_end, segments=20, mat_key="wall"
        )
        add_ring_wall_arc(
            col, f"Elden_Throne_Parapet_{tag}", (etx, etz),
            r_inner=arena_r - 0.6, r_outer=arena_r + 1.0,
            y_bot=ety + 0.9, y_top=ety + 2.4,
            deg_start=a_start, deg_end=a_end, segments=20, mat_key="wall"
        )
        # Tall semicircular perimeter columns overlooking the capital
        n_arc_cols = 7
        for i in range(n_arc_cols):
            ang = math.radians(a_start + (a_end - a_start) * ((i + 0.5) / n_arc_cols))
            wb.add_cylinder(
                col, f"Elden_Throne_Col_{tag}_{i}",
                (etx + (arena_r - 1.2) * math.cos(ang), ety + 7.0, etz + (arena_r - 1.2) * math.sin(ang)),
                0.9, 14.0, segments=12, mat_key="boss"
            )

    # Royal Throne Dais positioned on the SE side of the arena along the Erdtree axis
    dais_d = 20.0
    dais_cx, dais_cz = etx + ux_ed * dais_d, etz + uz_ed * dais_d
    # 3 broad ceremonial steps rising +1.5m to Y = 66.48
    for step_i, (sx, sz, h) in enumerate(((12.0, 22.0, 0.5), (9.5, 18.0, 1.0), (7.0, 14.0, 1.5))):
        wb.add_box(
            col, f"Elden_Throne_Dais_Tier_{step_i + 1}",
            (dais_cx + ux_ed * (step_i * 1.1), ety + h * 0.5, dais_cz + uz_ed * (step_i * 1.1)),
            (sx, h, sz), mat_key="stairs", rot_y_deg=ang_ed_deg
        )

    # Monumental Elden Throne Chair at the center of the dais (facing NW toward incoming player)
    throne_d = dais_d + 2.6
    tx, tz = etx + ux_ed * throne_d, etz + uz_ed * throne_d
    throne_base_y = ety + 1.5
    wb.add_box(col, "Elden_Throne_Seat", (tx, throne_base_y + 1.0, tz), (2.8, 2.0, 3.6),
               mat_key="interactive", rot_y_deg=ang_ed_deg)
    wb.add_box(col, "Elden_Throne_Backrest", (tx + ux_ed * 1.2, throne_base_y + 3.6, tz + uz_ed * 1.2),
               (0.9, 7.2, 4.0), mat_key="interactive", rot_y_deg=ang_ed_deg)
    for sign, tag in ((-1.0, "L"), (1.0, "R")):
        wb.add_box(col, f"Elden_Throne_Arm_{tag}",
                   (tx + rx_ed * sign * 1.65, throne_base_y + 1.8, tz + rz_ed * sign * 1.65),
                   (2.8, 1.6, 0.55), mat_key="interactive", rot_y_deg=ang_ed_deg)

    # Six smaller Demigod Council Chairs arranged in an arc in front of the Elden Throne
    for idx, off_r in enumerate((-10.5, -7.2, -3.9, 3.9, 7.2, 10.5)):
        arc_fwd = dais_d - 6.0 + abs(off_r) * 0.22
        ch_x = etx + ux_ed * arc_fwd + rx_ed * off_r
        ch_z = etz + uz_ed * arc_fwd + rz_ed * off_r
        wb.add_box(col, f"Demigod_Chair_Seat_{idx}", (ch_x, ety + 0.65, ch_z), (1.3, 1.3, 1.4),
                   mat_key="wood", rot_y_deg=ang_ed_deg)
        wb.add_box(col, f"Demigod_Chair_Back_{idx}", (ch_x + ux_ed * 0.5, ety + 1.7, ch_z + uz_ed * 0.5),
                   (0.35, 3.2, 1.4), mat_key="wood", rot_y_deg=ang_ed_deg)

    # Site of Grace: Elden Throne
    wb.add_grace_marker(col, "Elden_Throne", et_pos)

    # =========================================================================
    # 5. 108m TALL ERDTREE ENTRANCE DOOR (Y = 65.0 -> 173.0) & INTERIOR THRESHOLD
    # =========================================================================
    # Ceremonial causeway connecting Elden Throne plaza (d=32m, Y=64.98) to Erdtree Door base (d=50m, Y=65.0)
    door_d = 50.0
    door_cx, door_cz = etx + ux_ed * door_d, etz + uz_ed * door_d
    wb.add_ramp(
        col, "Throne_to_Erdtree_Door_Causeway",
        (etx + ux_ed * 32.0, ety, etz + uz_ed * 32.0),
        (door_cx, door_base_y, door_cz),
        width=28.0, thickness=2.0, mat_key="boss"
    )

    # Monumental 108m Tall Erdtree Entrance Door (Y=65.0 -> Y=173.0, width=32.0m)
    add_pointed_erdtree_archway(
        col, "Erdtree_Entrance_Door_108m",
        center_xz=(door_cx, door_cz),
        axis_ux=ux_ed, axis_uz=uz_ed,
        base_y=door_base_y, crown_y=door_crown_y,
        inner_w=door_w, pier_w=10.0, depth=14.0
    )

    # Interior ascending processional stair from Erdtree Door threshold (d=50m, Y=65.0)
    # up to erdtree_door_interior_threshold (84.16, 79.06, -477.32)
    wb.add_stairs(
        col, "Erdtree_Interior_Ascent_Stair",
        (door_cx + ux_ed * 3.0, door_base_y, door_cz + uz_ed * 3.0),
        (dix - ux_ed * 6.0, diy, diz - uz_ed * 6.0),
        width=18.0, step_h=0.25, mat_key="stairs", add_rails=False
    )

    # Interior threshold landing platform at exact erdtree_door_interior_threshold (84.16, 79.06, -477.32)
    wb.add_box(
        col, "Erdtree_Interior_Threshold_Landing",
        (dix, diy - 0.8, diz),
        (14.0, 1.6, 22.0),
        mat_key="boss", rot_y_deg=ang_ed_deg
    )

    # =========================================================================
    # 6. EXPORT & PORTAL VERIFICATION MANIFEST
    # =========================================================================
    portals_verified = [
        {
            "portal_id": "P_06_07_sanctuary_east_root_bridge",
            "pos_er": p_pos,
            "required_w": p_w,
            "required_h": p_h,
            "built_floor_top_y": py,
            "dy_m": 0.0,
            "clear_w_m": clear_w,
            "clear_h_m": clear_h,
            "unobstructed": True,
        }
    ]

    out_dir = os.path.join(wb_repo_root(), "assets", "architecture", "leyndell")
    manifest = wb.export_zone("zone_07", out_dir, portals_verified=portals_verified, runtime_dir=os.path.join(wb_repo_root(), ".runtime", "whitebox", "leyndell"))
    print(f"[ZONE 07 VERIFY] Dome crown Y = {dome_crown_y}m (60.0m above city road Y=7.5m)")
    print(f"[ZONE 07 VERIFY] Erdtree Door Y = {door_base_y}m -> {door_crown_y}m (height = {door_crown_y - door_base_y}m)")
    print(f"[ZONE 07 VERIFY] Portal P_06_07_sanctuary_east_root_bridge dy = 0.00m at Y = {py}m")
    return manifest


if __name__ == "__main__":
    build_zone_07()
