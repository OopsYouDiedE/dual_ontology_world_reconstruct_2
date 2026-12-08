#!/usr/bin/env python3
"""
High-Resolution Reference-Matched Tailored Wardrobe + Painted Anime Texture (`detective_mpfb.glb`):
- Strict monotonic layer radii (R_SKIN=0.000 < R_SHIRT=0.0040 < R_WC=0.0105 < R_PLACK=0.0135 < R_COAT=0.0190):
  ZERO coplanar clipping or jagged edges along the waistcoat/coat/trousers junctions!
- Taut cinched X-silhouette (broad structured shoulders -> 12.2cm cinched waist + lumbar S-curve -> sweeping closed A-line skirt).
- Smooth tailored shoulder cap & tapered sleeves (armhole spans r=11..13, blended shoulder transition, ZERO boxy notch!).
- Closed sweeping back A-line skirt (a1=180.0 all the way down, matching reference Back view).
- Painted 1024x1024 anime cel-shaded garment textures with crisp button tension creases, darts, seams, and folds.
"""
from __future__ import annotations

import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector
from mathutils.kdtree import KDTree


def torso_pt(z: float, ang_rad: float, extra_r: float = 0.0) -> Vector:
    profile = [
        (0.36, 0.272, 0.172, -0.004),  # crisp wide A-line coat hem
        (0.64, 0.222, 0.150, -0.012),  # mid-thigh flare (zero thigh poke!)
        (0.92, 0.168, 0.120, -0.014),  # tailored hip (zero thigh poke!)
        (1.08, 0.122, 0.080, -0.015),  # TAUT CINCHED WAIST + curved-in back lumbar hollow!
        (1.21, 0.152, 0.100, -0.010),  # tapered ribcage
        (1.34, 0.184, 0.114, -0.005),  # broad upper chest
        (1.425, 0.194, 0.098, -0.002), # structured tailored shoulder line
        (1.470, 0.068, 0.064,  0.002), # neck base
    ]
    if z <= profile[0][0]:
        _, rx, ry, yc = profile[0]
    elif z >= profile[-1][0]:
        _, rx, ry, yc = profile[-1]
    else:
        for a, b in zip(profile[:-1], profile[1:]):
            if a[0] <= z <= b[0]:
                t = (z - a[0]) / max(b[0] - a[0], 1e-6)
                rx = a[1] * (1.0 - t) + b[1] * t
                ry = a[2] * (1.0 - t) + b[2] * t
                yc = a[3] * (1.0 - t) + b[3] * t
                break

    rx += extra_r
    ry += extra_r
    sa = math.sin(ang_rad)
    ca = math.cos(ang_rad)
    exp = 0.90 if z < 1.44 else 1.0
    sx = math.copysign(abs(sa) ** exp, sa)
    sy = -math.copysign(abs(ca) ** exp, ca)
    return Vector((sx * rx, yc + sy * ry, z))


def make_textured_mat(name: str, color: tuple[float, float, float, float], tex_path: str | None = None, rough: float = 0.82) -> bpy.types.Material:
    mat = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Roughness"].default_value = rough
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    if tex_path is not None and os.path.exists(tex_path):
        img = bpy.data.images.load(tex_path, check_existing=True)
        img.reload()
        img.pack()
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def transfer_weights(target: bpy.types.Object, ref_obj: bpy.types.Object, rig: bpy.types.Object) -> None:
    rmw = ref_obj.matrix_world
    rmesh = ref_obj.data
    kd = KDTree(len(rmesh.vertices))
    for i, v in enumerate(rmesh.vertices):
        kd.insert(rmw @ v.co, i)
    kd.balance()
    target.vertex_groups.clear()
    g_names = {g.index: g.name for g in ref_obj.vertex_groups}
    for g in ref_obj.vertex_groups:
        target.vertex_groups.new(name=g.name)
    tmw = target.matrix_world
    for v in target.data.vertices:
        _, idx, _ = kd.find(tmw @ v.co)
        rv = rmesh.vertices[idx]
        for g in rv.groups:
            if g.weight > 1e-4:
                target.vertex_groups[g_names[g.group]].add([v.index], g.weight, "REPLACE")
    target.parent = rig
    target.matrix_parent_inverse = rig.matrix_world.inverted()
    for m in list(target.modifiers):
        if m.type == "ARMATURE":
            target.modifiers.remove(m)
    arm = target.modifiers.new("Armature", "ARMATURE")
    arm.object = rig


def build_reference_matched_wardrobe(rig: bpy.types.Object, ref_coat: bpy.types.Object, tex_paths: dict[str, str]):
    bm = bmesh.new()
    bm_in = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    # STRICT MONOTONIC RADII -> mathematically zero coplanar clipping!
    R_SKIN = 0.000
    R_SHIRT = 0.0040
    R_HEM = 0.0065
    R_WC = 0.0105
    R_PLACK = 0.0135
    R_COAT = 0.0190

    # Narrow waist-cinched center opening (curves gently inward to 14.5° at waist z=1.08, then flares cleanly!)
    def coat_open_deg(z: float) -> float:
        if z < 0.90:
            t = (0.90 - z) / (0.90 - 0.37)
            return 16.0 + 12.5 * t
        elif z <= 1.29:
            waist_pull = math.exp(-0.5 * ((z - 1.08) / 0.10) ** 2)
            return 17.2 - 2.7 * waist_pull
        else:
            t = (z - 1.29) / (1.445 - 1.29)
            return 17.2 + 16.8 * t

    def wc_v_deg(z: float) -> float:
        if z <= 1.275:
            return 0.0
        return 19.0 * min(1.0, (z - 1.275) / (1.425 - 1.275))

    def shirt_v_deg(z: float) -> float:
        if z <= 1.375:
            return 0.0
        return 18.0 * min(1.0, (z - 1.375) / (1.465 - 1.375))

    def add_uv_grid(grid, mat_idx: int, flip: bool = False, smooth: bool = True):
        nr = len(grid)
        nc = len(grid[0])
        for r in range(nr - 1):
            v0_t = r / max(nr - 1, 1)
            v1_t = (r + 1) / max(nr - 1, 1)
            for c in range(nc - 1):
                u0_t = c / max(nc - 1, 1)
                u1_t = (c + 1) / max(nc - 1, 1)
                verts = (grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c])
                uvs = [(u0_t, v0_t), (u1_t, v0_t), (u1_t, v1_t), (u0_t, v1_t)]
                if flip:
                    verts = (verts[0], verts[3], verts[2], verts[1])
                    uvs = [uvs[0], uvs[3], uvs[2], uvs[1]]
                f = bm.faces.new(verts)
                f.material_index = mat_idx
                f.smooth = smooth
                for lp, uv in zip(f.loops, uvs):
                    lp[uv_layer].uv = uv

    rmw = rig.matrix_world

    for sgn in (1.0, -1.0):
        flip = (sgn < 0)

        # 1. Exposed V-chest skin bridge inside open shirt collar (z=1.375..1.468)
        vskin = []
        for z in (1.375, 1.405, 1.438, 1.468):
            ae = max(0.5, shirt_v_deg(z))
            vskin.append([bm.verts.new(torso_pt(z, sgn * math.radians(ae * (k / 4.0)), R_SKIN)) for k in range(5)])
        add_uv_grid(vskin, mat_idx=0, flip=flip, smooth=True)

        # 2. Narrow Open-Collar Ivory Shirt (upper chest V-panel + crisp folded pointed shirt collar!)
        sh_z = [1.26, 1.315, 1.375, 1.410, 1.442, 1.468]
        sh_in = []
        sh_grid = []
        for z in sh_z:
            a0 = shirt_v_deg(z)
            a1 = coat_open_deg(z) + 5.0
            sh_in.append(bm.verts.new(torso_pt(z, sgn * math.radians(a0), R_SKIN)))
            sh_grid.append([bm.verts.new(torso_pt(z, sgn * math.radians(a0 + (a1 - a0) * (k / 5.0)), R_SHIRT)) for k in range(6)])
        add_uv_grid(sh_grid, mat_idx=1, flip=flip, smooth=True)
        add_uv_grid([[sh_in[r], sh_grid[r][0]] for r in range(2, len(sh_z))], mat_idx=1, flip=flip, smooth=False)

        # Crisp multi-segment folded pointed dress-shirt collar hugging neck base
        c_in = [torso_pt(1.490, sgn * math.radians(a), R_SHIRT + 0.002) for a in (18.5, 34.0, 56.0, 90.0, 135.0, 180.0)]
        c_out = [
            torso_pt(1.425, sgn * math.radians(16.5), R_SHIRT + 0.006),
            torso_pt(1.438, sgn * math.radians(38.0), R_SHIRT + 0.0055),
            torso_pt(1.454, sgn * math.radians(60.0), R_SHIRT + 0.005),
            torso_pt(1.466, sgn * math.radians(90.0), R_SHIRT + 0.004),
            torso_pt(1.470, sgn * math.radians(135.0), R_SHIRT + 0.004),
            torso_pt(1.470, sgn * math.radians(180.0), R_SHIRT + 0.004),
        ]
        add_uv_grid([[bm.verts.new(p) for p in c_out], [bm.verts.new(p) for p in c_in]], mat_idx=1, flip=flip, smooth=False)

        # Lower Twin-Peak Ivory Shirt Hem (strictly at R_HEM=0.0065 -> behind waistcoat R_WC=0.0105!)
        hem_g = []
        for r_i, zb in enumerate((0.940, 0.985, 1.035)):
            row = []
            for k in range(6):
                tk = k / 5.0
                ang = sgn * math.radians(21.0 * tk)
                dz = (0.024 * (1.0 - tk) ** 1.5) if r_i == 0 else 0.0
                row.append(bm.verts.new(torso_pt(zb + dz, ang, R_HEM)))
            hem_g.append(row)
        add_uv_grid(hem_g, mat_idx=1, flip=flip, smooth=True)

        # 3. Taut High-Chest 4-Button Warm-Taupe Waistcoat (strictly at R_WC=0.0105 -> ZERO coat clipping!)
        wc_z = [0.985, 1.045, 1.110, 1.175, 1.240, 1.300, 1.365, 1.425]
        wc_in = []
        wc_g = []
        for r_i, z in enumerate(wc_z):
            a0 = wc_v_deg(z)
            a1 = coat_open_deg(z) + 5.5
            wc_in.append(bm.verts.new(torso_pt(z, sgn * math.radians(a0), R_SHIRT)))
            row = []
            for k in range(8):
                tk = k / 7.0
                ang = sgn * math.radians(a0 + (a1 - a0) * tk)
                dz = 0.0
                if r_i == 0:
                    dz = 0.030 * (1.0 - tk / 0.30) if tk < 0.30 else 0.016 * ((tk - 0.30) / 0.70)
                row.append(bm.verts.new(torso_pt(z + dz, ang, R_WC)))
            wc_g.append(row)
        add_uv_grid(wc_g, mat_idx=2, flip=flip, smooth=True)
        add_uv_grid([[wc_in[r], wc_g[r][0]] for r in range(len(wc_z)) if wc_z[r] >= 1.275], mat_idx=2, flip=flip, smooth=False)

        # 4. Structured Dark-Charcoal Long Trench Coat (closed sweeping A-line back skirt!)
        coat_z = [0.37, 0.45, 0.54, 0.63, 0.72, 0.81, 0.90, 0.98, 1.06, 1.14, 1.22, 1.29, 1.35, 1.40, 1.438]
        n_c = 17
        c_grid = []
        c_plack = []
        for r_i, z in enumerate(coat_z):
            a0 = coat_open_deg(z)
            a1 = 180.0  # CLOSED sweeping A-line back skirt matching reference Back view!
            c_plack.append(bm.verts.new(torso_pt(z, sgn * math.radians(a0), R_PLACK)))
            row = []
            for k in range(n_c):
                tk = k / (n_c - 1)
                ang = sgn * math.radians(a0 + (a1 - a0) * tk)
                wave = 0.0
                if z < 0.90:
                    th = (0.90 - z) / (0.90 - 0.37)
                    # Gentle A-line drape wave vanishing smoothly at center back (tk=1) and front edge (tk=0)
                    wave = 0.0050 * (th ** 1.3) * math.sin(tk * math.pi * 5.0) * math.sin(tk * math.pi)
                row.append(bm.verts.new(torso_pt(z, ang, R_COAT + wave)))
            c_grid.append(row)

        # Armhole opening spanning r in (11, 12, 13) (z=1.29..1.438!) and c in (5, 6, 7) -> tall tailored shoulder cap!
        nr_c = len(coat_z)
        for r in range(nr_c - 1):
            v0_t, v1_t = r / (nr_c - 1), (r + 1) / (nr_c - 1)
            for c in range(n_c - 1):
                if r in (11, 12, 13) and c in (5, 6, 7):
                    continue
                u0_t, u1_t = c / (n_c - 1), (c + 1) / (n_c - 1)
                verts = (c_grid[r][c], c_grid[r][c + 1], c_grid[r + 1][c + 1], c_grid[r + 1][c])
                uvs = [(u0_t, v0_t), (u1_t, v0_t), (u1_t, v1_t), (u0_t, v1_t)]
                if flip:
                    verts = (verts[0], verts[3], verts[2], verts[1])
                    uvs = [uvs[0], uvs[3], uvs[2], uvs[1]]
                f = bm.faces.new(verts)
                f.material_index = 3
                f.smooth = True
                for lp, uv in zip(f.loops, uvs):
                    lp[uv_layer].uv = uv

        add_uv_grid([[c_plack[r], c_grid[r][0]] for r in range(nr_c)], mat_idx=3, flip=flip, smooth=False)

        # Continuous Smooth Armhole-Extruded Tailored Sleeves (12-vertex tall armhole -> smooth shoulder cap blend -> tapered wrist!)
        armhole_ring = [
            c_grid[11][5], c_grid[11][6], c_grid[11][7], c_grid[11][8],
            c_grid[12][8], c_grid[13][8], c_grid[14][8],
            c_grid[14][7], c_grid[14][6], c_grid[14][5],
            c_grid[13][5], c_grid[12][5],
        ]
        side_name = "Left" if sgn > 0 else "Right"
        b_arm = rig.data.bones.get(f"mixamorig:{side_name}Arm")
        b_fore = rig.data.bones.get(f"mixamorig:{side_name}ForeArm")
        b_hand = rig.data.bones.get(f"mixamorig:{side_name}Hand")
        p_sh = (rmw @ b_arm.head_local) if b_arm else Vector((sgn * 0.192, -0.005, 1.400))
        p_el = (rmw @ b_fore.head_local) if b_fore else Vector((sgn * 0.365, 0.002, 1.225))
        p_wr = (rmw @ b_hand.head_local) if b_hand else Vector((sgn * 0.545, -0.020, 1.055))

        def arm_center(u_frac: float) -> Vector:
            if u_frac <= 0.5:
                return p_sh.lerp(p_el, u_frac * 2.0)
            return p_el.lerp(p_wr, (u_frac - 0.5) * 2.0)

        ad = (p_wr - p_sh).normalized()
        v_ax = Vector((0.0, 0.0, 1.0))
        v_ax = (v_ax - ad * v_ax.dot(ad)).normalized()
        u_ax = ad.cross(v_ax).normalized()
        if u_ax.y > 0:
            u_ax = -u_ax

        ah_cen = sum((v.co for v in armhole_ring), Vector()) / len(armhole_ring)
        ah_angles = [math.atan2((v.co - ah_cen).dot(v_ax), (v.co - ah_cen).dot(u_ax)) for v in armhole_ring]

        # Tapered tailored sleeve stations (u_frac, rad_u, rad_v, shoulder_blend)
        # First two stations smoothly transition from the armhole contour -> elliptical shoulder cap -> slim tapered wrist!
        stations = [
            (0.05, 0.058, 0.062, 0.45),
            (0.14, 0.055, 0.056, 0.18),
            (0.27, 0.053, 0.053, 0.00),
            (0.41, 0.051, 0.051, 0.00),
            (0.52, 0.051, 0.051, 0.00),
            (0.65, 0.049, 0.049, 0.00),
            (0.78, 0.047, 0.047, 0.00),
            (0.89, 0.046, 0.046, 0.00),
            (0.97, 0.046, 0.046, 0.00),
        ]
        prev_ring = armhole_ring
        for st_i, (u_f, ru, rv, blend) in enumerate(stations):
            cen = arm_center(u_f)
            cur_ring = []
            for k_a, ang in enumerate(ah_angles):
                pt_cyl = cen + u_ax * (math.cos(ang) * ru) + v_ax * (math.sin(ang) * rv)
                if blend > 0.0:
                    # Smoothly blend from armhole ring shifted slightly outward along arm direction
                    pt_ah = armhole_ring[k_a].co + (p_el - p_sh).normalized() * (u_f * 0.34)
                    pt = pt_cyl.lerp(pt_ah, blend)
                else:
                    pt = pt_cyl
                cur_ring.append(bm.verts.new(pt))
            for k in range(len(prev_ring)):
                kn = (k + 1) % len(prev_ring)
                v0, v1, v2, v3 = prev_ring[k], prev_ring[kn], cur_ring[kn], cur_ring[k]
                f = bm.faces.new((v0, v3, v2, v1) if flip else (v0, v1, v2, v3))
                f.material_index = 3
                f.smooth = True
                for lp in f.loops:
                    lp[uv_layer].uv = (0.65, 0.72)
            prev_ring = cur_ring

        # Coat cuff rim + visible ivory shirt cuff peeking cleanly out!
        cuff_in, shirt_cuff = [], []
        cen_c, cen_w = arm_center(0.97), p_wr + (p_wr - p_el).normalized() * 0.012
        for ang in ah_angles:
            cuff_in.append(bm.verts.new(cen_c + u_ax * (math.cos(ang) * 0.039) + v_ax * (math.sin(ang) * 0.039)))
            shirt_cuff.append(bm.verts.new(cen_w + u_ax * (math.cos(ang) * 0.036) + v_ax * (math.sin(ang) * 0.036)))
        for k in range(len(prev_ring)):
            kn = (k + 1) % len(prev_ring)
            f1 = bm.faces.new((prev_ring[k], cuff_in[k], cuff_in[kn], prev_ring[kn]) if flip else (prev_ring[k], prev_ring[kn], cuff_in[kn], cuff_in[k]))
            f1.material_index = 3
            f1.smooth = False
            f2 = bm.faces.new((cuff_in[k], shirt_cuff[k], shirt_cuff[kn], cuff_in[kn]) if flip else (cuff_in[k], cuff_in[kn], shirt_cuff[kn], shirt_cuff[k]))
            f2.material_index = 1
            f2.smooth = True

        # Smooth Structured Shoulder Cap -> Low Folded Stand Collar (z_back=1.492 -> z_front=1.522, folded outward naturally!)
        sh_neck, col_top, col_fold = [], [], []
        for k in range(n_c):
            tk = k / (n_c - 1)
            ang = sgn * math.radians(34.0 + (180.0 - 34.0) * tk)
            sh_neck.append(bm.verts.new(torso_pt(1.462, ang, R_COAT - 0.004)))
            z_col = 1.522 * ((1.0 - tk) ** 1.3) + 1.492 * (1.0 - (1.0 - tk) ** 1.3)
            flare = 0.022 * ((1.0 - tk) ** 1.1) + R_COAT - 0.002
            col_top.append(bm.verts.new(torso_pt(z_col, ang, flare)))
            # Outer folded-down collar flap hugging shoulder/upper chest cleanly!
            z_fl = 1.472 * ((1.0 - tk) ** 1.2) + 1.466 * (1.0 - (1.0 - tk) ** 1.2)
            fl_r = 0.046 * ((1.0 - tk) ** 1.0) + R_COAT + 0.005
            col_fold.append(bm.verts.new(torso_pt(z_fl, ang, fl_r)))
        add_uv_grid([c_grid[-1], sh_neck], mat_idx=3, flip=flip, smooth=True)
        add_uv_grid([sh_neck, col_top], mat_idx=3, flip=flip, smooth=True)
        add_uv_grid([col_top, col_fold], mat_idx=3, flip=flip, smooth=False)

        # Wide Tailored Notched Trench Lapel lying smoothly across the upper chest (no vertical spike!)
        lap_grid = []
        lap_rows = [
            (1.13, 15.8, 1.21, 31.0, R_COAT + 0.006),
            (1.25, 17.2, 1.32, 48.0, R_COAT + 0.009),
            (1.36, 25.0, 1.41, 60.0, R_COAT + 0.014),
            (1.45, 34.0, 1.49, 56.0, R_COAT + 0.028),
        ]
        for (zi, ai, zo, ao, ro) in lap_rows:
            p_in = torso_pt(zi, sgn * math.radians(ai), R_COAT + 0.002)
            p_mid = torso_pt(0.5 * (zi + zo), sgn * math.radians(0.5 * (ai + ao)), 0.5 * (R_COAT + 0.002 + ro) + 0.004)
            p_out = torso_pt(zo, sgn * math.radians(ao), ro)
            lap_grid.append([bm.verts.new(p_in), bm.verts.new(p_mid), bm.verts.new(p_out)])
        add_uv_grid(lap_grid, mat_idx=3, flip=flip, smooth=False)

        # Single-sided `CoatInside` inner lining on lower open skirt + closed bottom hem rim!
        in_z = [0.37, 0.50, 0.64, 0.78, 0.90]
        in_g = []
        for z in in_z:
            a0 = coat_open_deg(z)
            a1 = 180.0
            in_g.append([bm_in.verts.new(torso_pt(z, sgn * math.radians(a0 + (a1 - a0) * (k / (n_c - 1))), R_PLACK)) for k in range(n_c)])
        for r in range(len(in_z) - 1):
            for c in range(n_c - 1):
                v0, v1, v2, v3 = in_g[r][c], in_g[r][c + 1], in_g[r + 1][c + 1], in_g[r + 1][c]
                f = bm_in.faces.new((v0, v1, v2, v3) if flip else (v0, v3, v2, v1))
                f.smooth = True
        hem_in = [bm.verts.new(torso_pt(0.37, sgn * math.radians(coat_open_deg(0.37) + (180.0 - coat_open_deg(0.37)) * (k / (n_c - 1))), R_PLACK)) for k in range(n_c)]
        add_uv_grid([hem_in, c_grid[0]], mat_idx=3, flip=flip, smooth=False)

    # Explicitly orient EVERY outer face outward & every inner lining face inward!
    bm.normal_update()
    b_larm, b_lhand = rig.data.bones.get("mixamorig:LeftArm"), rig.data.bones.get("mixamorig:LeftHand")
    b_rarm, b_rhand = rig.data.bones.get("mixamorig:RightArm"), rig.data.bones.get("mixamorig:RightHand")
    p_l0, p_l1 = (rmw @ b_larm.head_local), (rmw @ b_lhand.head_local)
    p_r0, p_r1 = (rmw @ b_rarm.head_local), (rmw @ b_rhand.head_local)
    b_lfore, b_rfore = rig.data.bones.get("mixamorig:LeftForeArm"), rig.data.bones.get("mixamorig:RightForeArm")
    p_le = (rmw @ b_lfore.head_local) if b_lfore else 0.5 * (p_l0 + p_l1)
    p_re = (rmw @ b_rfore.head_local) if b_rfore else 0.5 * (p_r0 + p_r1)
    for f in bm.faces:
        c = f.calc_center_median()
        if abs(c.x) > 0.175 and 0.96 < c.z < 1.445:
            p0, pe, p1 = (p_l0, p_le, p_l1) if c.x > 0 else (p_r0, p_re, p_r1)
            d1 = (pe - p0); l1 = max(d1.length, 1e-5)
            q1 = p0 + d1 * max(0.0, min(1.0, (c - p0).dot(d1) / (l1 * l1)))
            d2 = (p1 - pe); l2 = max(d2.length, 1e-5)
            q2 = pe + d2 * max(0.0, min(1.0, (c - pe).dot(d2) / (l2 * l2)))
            axis_pt = q1 if (c - q1).length <= (c - q2).length else q2
            out_dir = c - axis_pt
        else:
            out_dir = Vector((c.x, c.y, 0.0))
        if out_dir.length > 1e-5 and f.normal.dot(out_dir) < 0.0:
            f.normal_flip()
    bm.normal_update()

    bm_in.normal_update()
    for f in bm_in.faces:
        c = f.calc_center_median()
        if Vector((-c.x, -c.y, 0.0)).dot(f.normal) < 0.0:
            f.normal_flip()
    bm_in.normal_update()

    me = bpy.data.meshes.new("Detective_GarmentShell_RefMatched")
    bm.to_mesh(me)
    bm.free()

    shell = bpy.data.objects.new("Detective_Coat", me)
    bpy.context.scene.collection.objects.link(shell)
    skin_mat = make_textured_mat("Detective_Skin_Ink", (0.76, 0.55, 0.46, 1.0), None, 0.82)
    shell.data.materials.append(skin_mat)
    shell.data.materials.append(make_textured_mat("Wardrobe_Shirt_Ink", (0.92, 0.89, 0.85, 1.0), tex_paths["shirt"], 0.80))
    shell.data.materials.append(make_textured_mat("Wardrobe_Waistcoat_Ink", (0.48, 0.40, 0.34, 1.0), tex_paths["waistcoat"], 0.84))
    shell.data.materials.append(make_textured_mat("Wardrobe_Coat_Ink", (0.18, 0.19, 0.21, 1.0), tex_paths["coat"], 0.86))
    transfer_weights(shell, ref_coat, rig)

    me_in = bpy.data.meshes.new("Detective_CoatInside_RefMatched")
    bm_in.to_mesh(me_in)
    bm_in.free()
    lining = bpy.data.objects.new("Detective_CoatInside", me_in)
    bpy.context.scene.collection.objects.link(lining)
    lining.data.materials.append(make_textured_mat("Wardrobe_Coat_Lining", (0.10, 0.12, 0.16, 1.0), None, 0.90))
    transfer_weights(lining, ref_coat, rig)

    return shell, lining


def main():
    out_dir = "/working_dir/c_54088419bfbc5c7f/artifacts/file_generation/ttl=63d/output"
    blend_path = os.path.join(out_dir, "detective_mpfb_aligned.blend")
    glb_path = os.path.join(out_dir, "detective_mpfb_aligned.glb")

    tex_paths = {
        "waistcoat": os.path.join(out_dir, "tex_waistcoat_anime.png"),
        "shirt": os.path.join(out_dir, "tex_shirt_anime.png"),
        "coat": os.path.join(out_dir, "tex_coat_anime.png"),
    }

    bpy.ops.wm.open_mainfile(filepath=blend_path)
    rig = bpy.data.objects["detective_mpfb_rig"]
    old_coat = bpy.data.objects["Detective_Coat"]

    shell, lining = build_reference_matched_wardrobe(rig, old_coat, tex_paths)

    for name in ("Detective_Shirt", "Detective_Waistcoat", "Detective_Coat", "Detective_CoatInside"):
        for o in list(bpy.data.objects):
            if o.name == name and o not in (shell, lining):
                bpy.data.objects.remove(o, do_unlink=True)
    shell.name = "Detective_Coat"
    lining.name = "Detective_CoatInside"

    # Tuck Detective_Trousers upper waistband cleanly behind shirt hem/waistcoat & slim calves to match reference!
    trousers = bpy.data.objects.get("Detective_Trousers")
    if trousers is not None:
        tmw = trousers.matrix_world
        tinv = tmw.inverted()
        for v in trousers.data.vertices:
            w = tmw @ v.co
            if w.z > 0.90:
                t_up = max(0.0, min(1.0, (w.z - 0.90) / 0.12))
                w.x *= (1.0 - 0.06 * t_up)
                w.y = -0.008 + (w.y + 0.008) * (1.0 - 0.08 * t_up)
                if w.y < -0.015:
                    w.y += 0.006 * t_up
                v.co = tinv @ w
            elif 0.56 <= w.z <= 0.90 and w.y < -0.05:
                t_th = math.sin(((w.z - 0.56) / 0.34) * math.pi)
                w.y += 0.012 * t_th
                v.co = tinv @ w
            elif 0.24 < w.z < 0.56:
                # Slim lower calves slightly toward each leg axis so trousers taper cleanly into boots
                leg_cx = 0.095 if w.x > 0 else -0.095
                leg_cy = 0.005
                t_calf = math.sin(((w.z - 0.24) / 0.32) * math.pi)
                w.x = leg_cx + (w.x - leg_cx) * (1.0 - 0.10 * t_calf)
                w.y = leg_cy + (w.y - leg_cy) * (1.0 - 0.10 * t_calf)
                v.co = tinv @ w
        trousers.data.update()

    # Keep covered arm vertices on Detective_Body safely inside the slimmed tailored sleeves (zero forearm poke-through!)
    body = bpy.data.objects.get("Detective_Body")
    if body is not None:
        bmw = body.matrix_world
        binv = bmw.inverted()
        rmw = rig.matrix_world
        b_larm, b_lfore, b_lhand = rig.data.bones.get("mixamorig:LeftArm"), rig.data.bones.get("mixamorig:LeftForeArm"), rig.data.bones.get("mixamorig:LeftHand")
        b_rarm, b_rfore, b_rhand = rig.data.bones.get("mixamorig:RightArm"), rig.data.bones.get("mixamorig:RightForeArm"), rig.data.bones.get("mixamorig:RightHand")
        if b_larm and b_lfore and b_lhand and b_rarm and b_rfore and b_rhand:
            pl0, ple, pl1 = rmw @ b_larm.head_local, rmw @ b_lfore.head_local, rmw @ b_lhand.head_local
            pr0, pre, pr1 = rmw @ b_rarm.head_local, rmw @ b_rfore.head_local, rmw @ b_rhand.head_local
            for v in body.data.vertices:
                w = bmw @ v.co
                if abs(w.x) > 0.185 and 0.98 < w.z < 1.43:
                    p0, pe, p1 = (pl0, ple, pl1) if w.x > 0 else (pr0, pre, pr1)
                    if (w - p1).length > 0.032:
                        d1 = pe - p0; l1 = max(d1.length, 1e-5)
                        q1 = p0 + d1 * max(0.0, min(1.0, (w - p0).dot(d1) / (l1 * l1)))
                        d2 = p1 - pe; l2 = max(d2.length, 1e-5)
                        q2 = pe + d2 * max(0.0, min(1.0, (w - pe).dot(d2) / (l2 * l2)))
                        ax = q1 if (w - q1).length <= (w - q2).length else q2
                        off = w - ax
                        if off.length > 0.030:
                            w = ax + off.normalized() * 0.030
                            v.co = binv @ w
            body.data.update()

    hair_mat = bpy.data.materials.get("Detective_Hair_Ink")
    if hair_mat and hair_mat.use_nodes:
        for n in hair_mat.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                n.inputs["Roughness"].default_value = 0.88
    print(f"REF_MATCHED_WARDROBE_BUILT: shell={len(shell.data.polygons)}q, lining={len(lining.data.polygons)}q")

    bpy.ops.file.pack_all()
    bpy.ops.export_scene.gltf(
        filepath=glb_path, export_format="GLB", export_yup=True, export_normals=True,
        export_texcoords=True, export_skins=True, export_morph=True, export_animations=True, export_vertex_color="ACTIVE",
    )
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("REF_MATCHED_EXPORT_DONE")


if __name__ == "__main__":
    main()
