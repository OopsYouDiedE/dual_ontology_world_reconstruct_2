#!/usr/bin/env python3
"""
Bespoke Tailored Anime Detective Wardrobe (`detective_mpfb.glb`):
Designed for a slender, graceful, handsome young detective silhouette (NOT a shrink-wrapped tube):
- Graceful X-silhouette: structured tailored shoulders (19.4cm) -> slender chest (17.4cm) ->
  tautly cinched wasp-waist (11.2cm, hollow lumbar back) -> crisp pleated A-line skirt (28.4cm hem).
- Higher-resolution sculpted cloth (25 azimuth x 18 vertical rows per coat half) with:
  * Real 3D vertical A-line wool drape flutes below the cinched waist (4 crisp flutes per side).
  * Subtle 3D diagonal waist-cinch tension folds at the side/back waist.
  * Architectural upturned trench collar framing the slender neck + crisp wide notched lapels.
  * Tall, sharp pointed ivory shirt collar + 3D pleated lower shirt hem peeking under elongated
    twin-point 4-button waistcoat.
  * Smooth tailored shoulder caps -> slim tapered sleeves with gentle 3D elbow folds + 3D raised cuff bands.
- Strict monotonic layer radii (R_SKIN=0.000 < R_SHIRT=0.0038 < R_HEM=0.0062 < R_WC=0.0095 < R_PLACK=0.0130 < R_COAT=0.0190)
  guaranteeing zero coplanar clipping.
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
    # Slender, graceful youth proportions with crisp shoulder poise, taut cinched waist, and sweeping A-line hem
    profile = [
        (0.40, 0.244, 0.154, -0.004),  # exact overlay-matched A-line coat hem (below knee!)
        (0.68, 0.208, 0.140, -0.010),  # sleek mid-thigh taper
        (0.94, 0.162, 0.114, -0.013),  # tailored hip break
        (1.08, 0.124, 0.080, -0.015),  # graceful tailored youth waist cinch + lumbar S-curve!
        (1.21, 0.142, 0.088, -0.011),  # lean tapered ribcage
        (1.34, 0.174, 0.102, -0.005),  # slender graceful upper chest
        (1.425, 0.194, 0.094, -0.002), # crisp structured tailored shoulder line
        (1.470, 0.064, 0.060,  0.002), # slender neck base
    ]
    if z <= profile[0][0]:
        _, rx, ry, yc = profile[0]
    elif z >= profile[-1][0]:
        _, rx, ry, yc = profile[-1]
    else:
        for a, b in zip(profile[:-1], profile[1:]):
            if a[0] <= z <= b[0]:
                t = (z - a[0]) / max(b[0] - a[0], 1e-6)
                # Smoothstep blend between waist and hip/chest for natural tailored curve
                ts = t * t * (3.0 - 2.0 * t)
                rx = a[1] * (1.0 - ts) + b[1] * ts
                ry = a[2] * (1.0 - ts) + b[2] * ts
                yc = a[3] * (1.0 - ts) + b[3] * ts
                break

    rx += extra_r
    ry += extra_r
    sa = math.sin(ang_rad)
    ca = math.cos(ang_rad)
    # Slightly squarer tailored shoulder/chest cross-section, sleek oval waist
    exp = 0.88 if (1.28 < z < 1.44) else (0.94 if z < 1.44 else 1.0)
    sx = math.copysign(abs(sa) ** exp, sa)
    sy = -math.copysign(abs(ca) ** exp, ca)
    return Vector((sx * rx, yc + sy * ry, z))


def make_textured_mat(
    name: str,
    color: tuple[float, float, float, float],
    tex_path: str | None = None,
    rough: float = 0.82,
    normal_path: str | None = None,
    orm_path: str | None = None,
) -> bpy.types.Material:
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
    if normal_path is not None and os.path.exists(normal_path):
        nimg = bpy.data.images.load(normal_path, check_existing=True)
        nimg.reload()
        nimg.colorspace_settings.name = "Non-Color"
        nimg.pack()
        ntex = nt.nodes.new("ShaderNodeTexImage")
        ntex.image = nimg
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = 0.85
        nt.links.new(ntex.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])
    if orm_path is not None and os.path.exists(orm_path):
        oimg = bpy.data.images.load(orm_path, check_existing=True)
        oimg.reload()
        oimg.colorspace_settings.name = "Non-Color"
        oimg.pack()
        otex = nt.nodes.new("ShaderNodeTexImage")
        otex.image = oimg
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(otex.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], bsdf.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], bsdf.inputs["Metallic"])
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

    # Strict monotonic layer radii -> mathematically zero coplanar clipping
    R_SKIN = 0.000
    R_SHIRT = 0.0038
    R_HEM = 0.0062
    R_WC = 0.0098
    R_PLACK = 0.0132
    R_COAT = 0.0190

    # Waist-cinched coat opening: curves smoothly inward to 13.5° at waist (z=1.08), then sweeps open cleanly!
    def coat_open_deg(z: float) -> float:
        if z < 0.94:
            t = (0.94 - z) / (0.94 - 0.40)
            return 15.2 + 13.8 * (t ** 0.92)
        elif z <= 1.29:
            waist_pull = math.exp(-0.5 * ((z - 1.08) / 0.095) ** 2)
            return 17.0 - 3.5 * waist_pull
        else:
            t = (z - 1.29) / (1.445 - 1.29)
            return 17.0 + 17.0 * t

    def wc_v_deg(z: float) -> float:
        if z <= 1.275:
            return 0.0
        return 18.5 * min(1.0, (z - 1.275) / (1.425 - 1.275))

    def shirt_v_deg(z: float) -> float:
        if z <= 1.375:
            return 0.0
        return 17.5 * min(1.0, (z - 1.375) / (1.465 - 1.375))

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

        # 2. Crisp Open-Collar Ivory Shirt + Standing/Folded Pointed Dress Collar
        sh_z = [1.26, 1.315, 1.375, 1.410, 1.442, 1.468]
        sh_in = []
        sh_grid = []
        for z in sh_z:
            a0 = shirt_v_deg(z)
            a1 = coat_open_deg(z) + 5.5
            sh_in.append(bm.verts.new(torso_pt(z, sgn * math.radians(a0), R_SKIN)))
            sh_grid.append([bm.verts.new(torso_pt(z, sgn * math.radians(a0 + (a1 - a0) * (k / 5.0)), R_SHIRT)) for k in range(6)])
        add_uv_grid(sh_grid, mat_idx=1, flip=flip, smooth=True)
        add_uv_grid([[sh_in[r], sh_grid[r][0]] for r in range(2, len(sh_z))], mat_idx=1, flip=flip, smooth=False)

        # Taller, crisper standing-and-folded pointed ivory shirt collar framing neck cleanly
        c_in = [torso_pt(1.498, sgn * math.radians(a), R_SHIRT + 0.002) for a in (17.5, 32.0, 54.0, 90.0, 135.0, 180.0)]
        c_out = [
            torso_pt(1.422, sgn * math.radians(15.0), R_SHIRT + 0.0075),
            torso_pt(1.438, sgn * math.radians(36.0), R_SHIRT + 0.0065),
            torso_pt(1.456, sgn * math.radians(58.0), R_SHIRT + 0.0055),
            torso_pt(1.468, sgn * math.radians(90.0), R_SHIRT + 0.0045),
            torso_pt(1.472, sgn * math.radians(135.0), R_SHIRT + 0.0045),
            torso_pt(1.472, sgn * math.radians(180.0), R_SHIRT + 0.0045),
        ]
        add_uv_grid([[bm.verts.new(p) for p in c_out], [bm.verts.new(p) for p in c_in]], mat_idx=1, flip=flip, smooth=False)

        # Lower Sculpted 3D Pleated Ivory Shirt Hem peeking cleanly below waistcoat twin-points!
        hem_g = []
        for r_i, zb in enumerate((0.935, 0.985, 1.035)):
            row = []
            for k in range(8):
                tk = k / 7.0
                ang = sgn * math.radians(20.5 * tk)
                dz = (0.028 * (1.0 - tk) ** 1.4) if r_i == 0 else 0.0
                pleat = 0.0022 * math.sin(tk * math.pi * 3.0) * (1.0 - r_i * 0.45)
                row.append(bm.verts.new(torso_pt(zb + dz, ang, R_HEM + pleat)))
            hem_g.append(row)
        add_uv_grid(hem_g, mat_idx=1, flip=flip, smooth=True)

        # 3. Slender Taut 4-Button Warm-Taupe Waistcoat with Elongated Twin-Point Hem!
        wc_z = [0.968, 1.030, 1.085, 1.150, 1.215, 1.280, 1.350, 1.425]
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
                    # Crisp elongated twin-point front hem + deep center inverted-V notch!
                    dz = 0.044 * (1.0 - tk / 0.34) if tk < 0.34 else 0.022 * ((tk - 0.34) / 0.66)
                # Subtle 3D tension ripple near center button placket at waist
                tension = 0.0014 * math.sin((z - 1.02) * 58.0) * max(0.0, 1.0 - tk * 2.5) if (1.02 < z < 1.26) else 0.0
                row.append(bm.verts.new(torso_pt(z + dz, ang, R_WC + tension)))
            wc_g.append(row)
        add_uv_grid(wc_g, mat_idx=2, flip=flip, smooth=True)
        add_uv_grid([[wc_in[r], wc_g[r][0]] for r in range(len(wc_z)) if wc_z[r] >= 1.275], mat_idx=2, flip=flip, smooth=False)

        # 4. Higher-Resolution Bespoke Charcoal Trench Coat (18 vertical x 25 azimuth quads -> real 3D drape flutes!)
        coat_z = [0.40, 0.46, 0.53, 0.60, 0.68, 0.75, 0.83, 0.91, 0.98, 1.04, 1.08, 1.13, 1.19, 1.25, 1.30, 1.35, 1.40, 1.438]
        n_c = 25
        c_grid = []
        c_plack = []
        for r_i, z in enumerate(coat_z):
            a0 = coat_open_deg(z)
            a1 = 180.0
            c_plack.append(bm.verts.new(torso_pt(z, sgn * math.radians(a0), R_PLACK)))
            row = []
            for k in range(n_c):
                tk = k / (n_c - 1)
                ang = sgn * math.radians(a0 + (a1 - a0) * tk)
                # (a) Real 3D vertical A-line wool drape flutes below the cinched waist (z < 1.02)!
                flute = 0.0
                if z < 1.02:
                    th = (1.02 - z) / (1.02 - 0.40)
                    # 4 crisp sculpted flutes per side (vanishing cleanly at front placket tk=0 and center back tk=1)
                    envelope = math.sin(tk * math.pi) ** 0.75
                    flute = 0.0115 * (th ** 1.35) * envelope * (
                        0.65 * math.sin(tk * math.pi * 6.0) + 0.35 * math.cos(tk * math.pi * 10.0)
                    )
                # (b) Subtle 3D diagonal waist-cinch tension folds at side/back waist (z in [1.01, 1.17])!
                waist_fold = 0.0
                if 1.01 < z < 1.17 and 0.25 < tk < 0.92:
                    tw = math.exp(-0.5 * ((z - 1.08) / 0.042) ** 2)
                    waist_fold = 0.0032 * tw * math.sin((z - 1.08) * 75.0 + tk * 5.0) * math.sin((tk - 0.25) / 0.67 * math.pi)
                row.append(bm.verts.new(torso_pt(z, ang, R_COAT + flute + waist_fold)))
            c_grid.append(row)

        # Armhole opening spanning r in (14, 15, 16) (z=1.30..1.438) and c in (8, 9, 10, 11) (smooth tall tailored armhole!)
        nr_c = len(coat_z)
        for r in range(nr_c - 1):
            v0_t, v1_t = r / (nr_c - 1), (r + 1) / (nr_c - 1)
            for c in range(n_c - 1):
                if r in (14, 15, 16) and c in (8, 9, 10, 11):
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

        # Continuous Smooth Armhole-Extruded Tailored Sleeves (14-vertex armhole -> slim taper + gentle elbow creases + 3D raised cuff tab!)
        armhole_ring = [
            c_grid[14][8], c_grid[14][9], c_grid[14][10], c_grid[14][11], c_grid[14][12],
            c_grid[15][12], c_grid[16][12], c_grid[17][12],
            c_grid[17][11], c_grid[17][10], c_grid[17][9], c_grid[17][8],
            c_grid[16][8], c_grid[15][8],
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

        # Slim tailored sleeve with gentle 3D elbow drape & raised cuff band at u=0.88..0.93!
        stations = [
            (0.05, 0.056, 0.060, 0.45, 0.000),
            (0.14, 0.053, 0.054, 0.16, 0.000),
            (0.28, 0.050, 0.050, 0.00, 0.000),
            (0.42, 0.049, 0.049, 0.00, 0.0025),  # gentle elbow crease 1
            (0.50, 0.048, 0.048, 0.00, -0.0020), # elbow inner fold
            (0.58, 0.049, 0.049, 0.00, 0.0022),  # gentle elbow crease 2
            (0.72, 0.046, 0.046, 0.00, 0.000),
            (0.84, 0.044, 0.044, 0.00, 0.000),
            (0.88, 0.0475, 0.0475, 0.00, 0.000), # 3D raised cuff strap band start!
            (0.93, 0.0475, 0.0475, 0.00, 0.000), # 3D raised cuff strap band end!
            (0.97, 0.0445, 0.0445, 0.00, 0.000), # crisp wrist cuff edge
        ]
        prev_ring = armhole_ring
        for st_i, (u_f, ru, rv, blend, crease) in enumerate(stations):
            cen = arm_center(u_f)
            cur_ring = []
            for k_a, ang in enumerate(ah_angles):
                dr = crease * math.sin(ang * 2.0 + u_f * 8.0) if crease != 0.0 else 0.0
                pt_cyl = cen + u_ax * (math.cos(ang) * (ru + dr)) + v_ax * (math.sin(ang) * (rv + dr))
                if blend > 0.0:
                    pt_ah = armhole_ring[k_a].co + (p_el - p_sh).normalized() * (u_f * 0.34)
                    pt = pt_cyl.lerp(pt_ah, blend)
                else:
                    pt = pt_cyl
                cur_ring.append(bm.verts.new(pt))
            n_ar = len(prev_ring)
            v_prev = 0.0 if st_i == 0 else stations[st_i - 1][0]
            v_cur = u_f
            for k in range(n_ar):
                kn = (k + 1) % n_ar
                u0_s = k / n_ar
                u1_s = (k + 1) / n_ar
                v0, v1, v2, v3 = prev_ring[k], prev_ring[kn], cur_ring[kn], cur_ring[k]
                uvs_s = [(u0_s, v_prev), (u1_s, v_prev), (u1_s, v_cur), (u0_s, v_cur)]
                if flip:
                    verts_s = (v0, v3, v2, v1)
                    uvs_s = [uvs_s[0], uvs_s[3], uvs_s[2], uvs_s[1]]
                else:
                    verts_s = (v0, v1, v2, v3)
                f = bm.faces.new(verts_s)
                f.material_index = 4
                f.smooth = True
                for lp, uv_val in zip(f.loops, uvs_s):
                    lp[uv_layer].uv = uv_val
            prev_ring = cur_ring

        # Coat cuff rim + crisp ivory shirt cuff peeking cleanly out!
        cuff_in, shirt_cuff = [], []
        cen_c, cen_w = arm_center(0.97), p_wr + (p_wr - p_el).normalized() * 0.016
        for ang in ah_angles:
            cuff_in.append(bm.verts.new(cen_c + u_ax * (math.cos(ang) * 0.038) + v_ax * (math.sin(ang) * 0.038)))
            shirt_cuff.append(bm.verts.new(cen_w + u_ax * (math.cos(ang) * 0.036) + v_ax * (math.sin(ang) * 0.036)))
        for k in range(len(prev_ring)):
            kn = (k + 1) % len(prev_ring)
            f1 = bm.faces.new((prev_ring[k], cuff_in[k], cuff_in[kn], prev_ring[kn]) if flip else (prev_ring[k], prev_ring[kn], cuff_in[kn], cuff_in[k]))
            f1.material_index = 3
            f1.smooth = False
            f2 = bm.faces.new((cuff_in[k], shirt_cuff[k], shirt_cuff[kn], cuff_in[kn]) if flip else (cuff_in[k], cuff_in[kn], shirt_cuff[kn], shirt_cuff[k]))
            f2.material_index = 1
            f2.smooth = True

        # Architectural Upturned Trench Collar (low at back z=1.494, rising sharply to handsome crisp collar tips at z=1.536!)
        sh_neck, col_top, col_fold = [], [], []
        for k in range(n_c):
            tk = k / (n_c - 1)
            ang = sgn * math.radians(33.0 + (180.0 - 33.0) * tk)
            sh_neck.append(bm.verts.new(torso_pt(1.464, ang, R_COAT - 0.004)))
            # Crisp high stand collar framing jawline cleanly from front/side, low at back exposing slender neck
            z_col = 1.550 * ((1.0 - tk) ** 1.35) + 1.496 * (1.0 - (1.0 - tk) ** 1.35)
            flare = 0.026 * ((1.0 - tk) ** 1.1) + R_COAT - 0.001
            col_top.append(bm.verts.new(torso_pt(z_col, ang, flare)))
            # Clean folded outer collar leaf hugging upper shoulders/back
            z_fl = 1.492 * ((1.0 - tk) ** 1.2) + 1.468 * (1.0 - (1.0 - tk) ** 1.2)
            fl_r = 0.048 * ((1.0 - tk) ** 1.0) + R_COAT + 0.005
            col_fold.append(bm.verts.new(torso_pt(z_fl, ang, fl_r)))
        add_uv_grid([c_grid[-1], sh_neck], mat_idx=3, flip=flip, smooth=True)
        add_uv_grid([sh_neck, col_top], mat_idx=3, flip=flip, smooth=True)
        add_uv_grid([col_top, col_fold], mat_idx=3, flip=flip, smooth=False)

        # Sharp Wide Notched Trench Lapels lying flat & crisp across the upper chest!
        lap_grid = []
        lap_rows = [
            (1.10, 14.2, 1.19, 30.0, R_COAT + 0.007),
            (1.24, 16.8, 1.32, 50.0, R_COAT + 0.010),
            (1.36, 25.0, 1.42, 64.0, R_COAT + 0.015),
            (1.45, 33.0, 1.51, 56.0, R_COAT + 0.032),
        ]
        for (zi, ai, zo, ao, ro) in lap_rows:
            p_in = torso_pt(zi, sgn * math.radians(ai), R_COAT + 0.002)
            p_mid = torso_pt(0.5 * (zi + zo), sgn * math.radians(0.5 * (ai + ao)), 0.5 * (R_COAT + 0.002 + ro) + 0.004)
            p_out = torso_pt(zo, sgn * math.radians(ao), ro)
            lap_grid.append([bm.verts.new(p_in), bm.verts.new(p_mid), bm.verts.new(p_out)])
        add_uv_grid(lap_grid, mat_idx=3, flip=flip, smooth=False)

        # Single-sided `CoatInside` inner lining on lower open skirt + closed bottom hem rim matching 3D flutes!
        in_z = [0.40, 0.46, 0.53, 0.60, 0.68, 0.75, 0.83, 0.91, 0.98]
        in_g = []
        for z in in_z:
            a0 = coat_open_deg(z)
            a1 = 180.0
            row_in = []
            for k in range(n_c):
                tk = k / (n_c - 1)
                ang = sgn * math.radians(a0 + (a1 - a0) * tk)
                th = max(0.0, (1.02 - z) / (1.02 - 0.40))
                envelope = math.sin(tk * math.pi) ** 0.75
                flute = 0.0115 * (th ** 1.35) * envelope * (
                    0.65 * math.sin(tk * math.pi * 6.0) + 0.35 * math.cos(tk * math.pi * 10.0)
                )
                row_in.append(bm_in.verts.new(torso_pt(z, ang, R_PLACK - 0.0025 + flute)))
            in_g.append(row_in)
        for r in range(len(in_z) - 1):
            for c in range(n_c - 1):
                v0, v1, v2, v3 = in_g[r][c], in_g[r][c + 1], in_g[r + 1][c + 1], in_g[r + 1][c]
                f = bm_in.faces.new((v0, v1, v2, v3) if flip else (v0, v3, v2, v1))
                f.smooth = True

        hem_in = []
        for k in range(n_c):
            tk = k / (n_c - 1)
            ang = sgn * math.radians(coat_open_deg(0.40) + (180.0 - coat_open_deg(0.40)) * tk)
            envelope = math.sin(tk * math.pi) ** 0.75
            flute = 0.0115 * envelope * (0.65 * math.sin(tk * math.pi * 6.0) + 0.35 * math.cos(tk * math.pi * 10.0))
            hem_in.append(bm.verts.new(torso_pt(0.40, ang, R_PLACK + flute)))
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
    out_d = os.path.dirname(tex_paths["coat"])
    shell.data.materials.append(make_textured_mat(
        "Wardrobe_Shirt_Ink", (0.92, 0.89, 0.85, 1.0), tex_paths["shirt"], 0.68,
        os.path.join(out_d, "tex_shirt_normal.png"), os.path.join(out_d, "tex_shirt_orm.png"),
    ))
    shell.data.materials.append(make_textured_mat(
        "Wardrobe_Waistcoat_Ink", (0.48, 0.40, 0.34, 1.0), tex_paths["waistcoat"], 0.76,
        os.path.join(out_d, "tex_waistcoat_normal.png"), os.path.join(out_d, "tex_waistcoat_orm.png"),
    ))
    shell.data.materials.append(make_textured_mat(
        "Wardrobe_Coat_Ink", (0.20, 0.21, 0.23, 1.0), tex_paths["coat"], 0.90,
        os.path.join(out_d, "tex_coat_normal.png"), os.path.join(out_d, "tex_coat_orm.png"),
    ))
    shell.data.materials.append(make_textured_mat(
        "Wardrobe_Sleeve_Ink", (0.20, 0.21, 0.23, 1.0), os.path.join(out_d, "tex_sleeve_anime.png"), 0.88,
        os.path.join(out_d, "tex_coat_normal.png"), os.path.join(out_d, "tex_coat_orm.png"),
    ))
    transfer_weights(shell, ref_coat, rig)

    me_in = bpy.data.meshes.new("Detective_CoatInside_RefMatched")
    bm_in.to_mesh(me_in)
    bm_in.free()
    lining = bpy.data.objects.new("Detective_CoatInside", me_in)
    bpy.context.scene.collection.objects.link(lining)
    lining.data.materials.append(make_textured_mat("Wardrobe_Coat_Lining", (0.09, 0.10, 0.13, 1.0), None, 0.90))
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

    # Keep Detective_Trousers sleek & tucked cleanly inside the wasp-waist and A-line coat flutes!
    trousers = bpy.data.objects.get("Detective_Trousers")
    if trousers is not None:
        tmw = trousers.matrix_world
        tinv = tmw.inverted()
        for v in trousers.data.vertices:
            w = tmw @ v.co
            if w.z > 0.90:
                t_up = max(0.0, min(1.0, (w.z - 0.90) / 0.14))
                w.x *= (1.0 - 0.08 * t_up)
                w.y = -0.010 + (w.y + 0.010) * (1.0 - 0.10 * t_up)
                v.co = tinv @ w
        trousers.data.update()

    make_textured_mat(
        "Wardrobe_Trousers_Ink", (0.12, 0.125, 0.14, 1.0), os.path.join(out_dir, "tex_trousers_anime.png"), 0.78,
        os.path.join(out_dir, "tex_trousers_normal.png"), os.path.join(out_dir, "tex_trousers_orm.png"),
    )

    # Ensure facial features read crisply even at 4m full-body distance:
    # (1) Slightly deepen NoseLine contrast so nose reads cleanly from far away
    nose_mat = bpy.data.materials.get("Detective_NoseLine_Mat")
    if nose_mat and nose_mat.use_nodes:
        for n in nose_mat.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                n.inputs["Base Color"].default_value = (0.18, 0.09, 0.08, 1.0)
    # (2) Build crisp subtle anime mouth line (Detective_MouthLine) weighted to Head so mouth never disappears!
    old_m = bpy.data.objects.get("Detective_MouthLine")
    if old_m:
        bpy.data.objects.remove(old_m, do_unlink=True)
    nose_obj = bpy.data.objects.get("Detective_NoseLine")
    if nose_obj is not None:
        nmw = nose_obj.matrix_world
        nzs = [(nmw @ v.co).z for v in nose_obj.data.vertices]
        nys = [(nmw @ v.co).y for v in nose_obj.data.vertices]
        z_mouth = min(nzs) - 0.022
        y_mouth = min(nys) + 0.004
        bm_m = bmesh.new()
        xs = [-0.017, -0.009, 0.0, 0.009, 0.017]
        top_v, bot_v = [], []
        for x in xs:
            dz_c = 0.0012 * ((x / 0.017) ** 2)
            dy_c = 0.0055 * ((x / 0.017) ** 2)
            top_v.append(bm_m.verts.new(Vector((x, y_mouth + dy_c, z_mouth + dz_c + 0.0014))))
            bot_v.append(bm_m.verts.new(Vector((x, y_mouth + dy_c, z_mouth + dz_c - 0.0014))))
        for k in range(len(xs) - 1):
            f = bm_m.faces.new((bot_v[k], bot_v[k + 1], top_v[k + 1], top_v[k]))
            f.smooth = True
        me_m = bpy.data.meshes.new("Detective_MouthLine_Mesh")
        bm_m.to_mesh(me_m)
        bm_m.free()
        mouth_obj = bpy.data.objects.new("Detective_MouthLine", me_m)
        bpy.context.scene.collection.objects.link(mouth_obj)
        mouth_obj.data.materials.append(make_textured_mat("Detective_MouthLine_Mat", (0.24, 0.11, 0.10, 1.0), None, 0.80))
        vg = mouth_obj.vertex_groups.new(name="mixamorig:Head")
        vg.add([v.index for v in mouth_obj.data.vertices], 1.0, "REPLACE")
        mouth_obj.parent = rig
        mouth_obj.matrix_parent_inverse = rig.matrix_world.inverted()
        arm_m = mouth_obj.modifiers.new("Armature", "ARMATURE")
        arm_m.object = rig
    # (3) Gently lift any bangs tips blocking the irises so eyes & glasses shine clearly from full-body distance!
    hair_obj = bpy.data.objects.get("Detective_Hair")
    if hair_obj is not None:
        hmw = hair_obj.matrix_world
        hinv = hmw.inverted()
        for v in hair_obj.data.vertices:
            w = hmw @ v.co
            if abs(w.x) < 0.052 and w.y < -0.065 and 1.545 < w.z < 1.615:
                w.z += 0.009 * (1.0 - abs(w.x) / 0.052)
                v.co = hinv @ w
        hair_obj.data.update()
    make_textured_mat(
        "Wardrobe_Boots_Ink", (0.11, 0.068, 0.048, 1.0), None, 0.42,
        os.path.join(out_dir, "tex_boots_normal.png"), os.path.join(out_dir, "tex_boots_orm.png"),
    )
    hair_mat = bpy.data.materials.get("Detective_Hair_Ink")
    if hair_mat and hair_mat.use_nodes:
        for n in hair_mat.node_tree.nodes:
            if n.type == "BSDF_PRINCIPLED":
                n.inputs["Roughness"].default_value = 0.90

    print(f"BESPOKE_TAILORED_WARDROBE_BUILT: shell={len(shell.data.polygons)}q, lining={len(lining.data.polygons)}q")

    bpy.ops.file.pack_all()
    bpy.ops.export_scene.gltf(
        filepath=glb_path, export_format="GLB", export_yup=True, export_normals=True,
        export_texcoords=True, export_skins=True, export_morph=True, export_animations=True, export_vertex_color="ACTIVE",
    )
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print("BESPOKE_EXPORT_DONE")


if __name__ == "__main__":
    main()
