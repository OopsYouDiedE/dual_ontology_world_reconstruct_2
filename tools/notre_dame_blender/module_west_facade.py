# -*- coding: utf-8 -*-
"""
Notre-Dame de Paris — Module 1: West Facade & Twin Bell Towers
Blender 5.3 compatible procedural architecture module (bpy + bmesh).
"""
import math
import bpy
import bmesh
from mathutils import Vector

X_WEST = -67.0
X_EAST = -55.0
Y_SOUTH = -21.75
Y_S_DIV = -8.06
Y_N_DIV = 6.84
Y_NORTH = 21.75
Y_CENTER = (Y_S_DIV + Y_N_DIV) * 0.5       # -0.61
Y_NORTH_C = (Y_N_DIV + Y_NORTH) * 0.5      # +14.295
Y_SOUTH_C = (Y_SOUTH + Y_S_DIV) * 0.5      # -14.905

ROSE_X = -66.2
ROSE_Y = -0.61
ROSE_Z = 31.5
ROSE_R = 4.8

MAT_MAIN = "Mat_Limestone_Main"
MAT_TRIM = "Mat_Limestone_Trim"
MAT_DARK = "Mat_Limestone_Dark"
MAT_LEAD = "Mat_Lead_Roof"
MAT_OAK = "Mat_Oak_Dark"
MAT_GLASS_ROSE = "Mat_StainedGlass_Rose"
MAT_GLASS_CLER = "Mat_StainedGlass_Clerestory"
MAT_PIPES = "Mat_Organ_Pipes"


class BMBuilder:
    def __init__(self, name, get_mat, collection):
        self.name = name
        self.get_mat = get_mat
        self.collection = collection
        self.bm = bmesh.new()
        self.mat_names = []
        self.mat_map = {}

    def mat_idx(self, mat_name):
        idx = self.mat_map.get(mat_name)
        if idx is None:
            idx = len(self.mat_names)
            self.mat_names.append(mat_name)
            self.mat_map[mat_name] = idx
        return idx

    def _face(self, verts, mat_name, smooth=False):
        try:
            f = self.bm.faces.new(verts)
            f.material_index = self.mat_idx(mat_name)
            f.smooth = smooth
            return f
        except ValueError:
            return None

    def add_box(self, x0, x1, y0, y1, z0, z1, mat_name, smooth=False):
        if x0 > x1: x0, x1 = x1, x0
        if y0 > y1: y0, y1 = y1, y0
        if z0 > z1: z0, z1 = z1, z0
        if (x1 - x0) < 1e-5 or (y1 - y0) < 1e-5 or (z1 - z0) < 1e-5:
            return
        v0 = self.bm.verts.new((x0, y0, z0))
        v1 = self.bm.verts.new((x1, y0, z0))
        v2 = self.bm.verts.new((x1, y1, z0))
        v3 = self.bm.verts.new((x0, y1, z0))
        v4 = self.bm.verts.new((x0, y0, z1))
        v5 = self.bm.verts.new((x1, y0, z1))
        v6 = self.bm.verts.new((x1, y1, z1))
        v7 = self.bm.verts.new((x0, y1, z1))
        self._face((v0, v3, v2, v1), mat_name, smooth)
        self._face((v4, v5, v6, v7), mat_name, smooth)
        self._face((v0, v1, v5, v4), mat_name, smooth)
        self._face((v2, v3, v7, v6), mat_name, smooth)
        self._face((v0, v4, v7, v3), mat_name, smooth)
        self._face((v1, v2, v6, v5), mat_name, smooth)

    def add_prism(self, pts_2d, axis, c0, c1, mat_name, smooth=False):
        if len(pts_2d) < 3 or abs(c1 - c0) < 1e-5:
            return
        if c0 > c1: c0, c1 = c1, c0
        def to_3d(u, v, c):
            if axis == 'X': return (c, u, v)
            if axis == 'Y': return (u, c, v)
            return (u, v, c)
        ring0 = [self.bm.verts.new(to_3d(u, v, c0)) for (u, v) in pts_2d]
        ring1 = [self.bm.verts.new(to_3d(u, v, c1)) for (u, v) in pts_2d]
        self._face(list(reversed(ring0)), mat_name, smooth)
        self._face(ring1, mat_name, smooth)
        n = len(pts_2d)
        for i in range(n):
            j = (i + 1) % n
            self._face((ring0[i], ring0[j], ring1[j], ring1[i]), mat_name, smooth)

    def add_cylinder(self, p0, p1, r0, r1, segs, mat_name, cap0=True, cap1=True, smooth=True):
        v0, v1 = Vector(p0), Vector(p1)
        axis = v1 - v0
        length = axis.length
        if length < 1e-5 or segs < 3:
            return
        z_dir = axis / length
        ref = Vector((0.0, 0.0, 1.0)) if abs(z_dir.z) < 0.95 else Vector((1.0, 0.0, 0.0))
        x_dir = ref.cross(z_dir).normalized()
        y_dir = z_dir.cross(x_dir).normalized()
        ring0, ring1 = [], []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            d = x_dir * math.cos(ang) + y_dir * math.sin(ang)
            ring0.append(self.bm.verts.new(v0 + d * max(r0, 1e-4)))
            ring1.append(self.bm.verts.new(v1 + d * max(r1, 1e-4)))
        for i in range(segs):
            j = (i + 1) % segs
            self._face((ring0[i], ring0[j], ring1[j], ring1[i]), mat_name, smooth)
        if cap0 and r0 > 1e-4:
            self._face(list(reversed(ring0)), mat_name, False)
        if cap1 and r1 > 1e-4:
            self._face(ring1, mat_name, False)

    def add_pointed_arch_curve(self, u_c, z_spring, half_w, arch_h, segs_half=8):
        half_w = max(half_w, 0.05)
        arch_h = max(arch_h, 0.05)
        R = (half_w * half_w + arch_h * arch_h) / (2.0 * half_w)
        u_center_l = u_c - half_w + R
        max_ang = math.atan2(arch_h, R - half_w)
        left_pts, right_pts = [], []
        for i in range(segs_half + 1):
            ang = (i / segs_half) * max_ang
            u_l = u_center_l - R * math.cos(ang)
            u_r = (2.0 * u_c) - u_l
            z_p = z_spring + R * math.sin(ang)
            left_pts.append((u_l, z_p))
            right_pts.append((u_r, z_p))
        left_pts[-1] = (u_c, z_spring + arch_h)
        right_pts[-1] = (u_c, z_spring + arch_h)
        return left_pts, right_pts

    def add_pointed_arch_band(self, axis, c0, c1, u_c, z_spring, half_w, arch_h,
                              thick, mat_name, segs_half=8, smooth=False):
        in_l, in_r = self.add_pointed_arch_curve(u_c, z_spring, half_w, arch_h, segs_half)
        out_l, out_r = self.add_pointed_arch_curve(
            u_c, z_spring, half_w + thick, arch_h + thick * 1.15, segs_half
        )
        if c0 > c1: c0, c1 = c1, c0
        def pt3(u, z, c):
            return (c, u, z) if axis == 'X' else (u, c, z)
        for inner, outer in ((in_l, out_l), (in_r, out_r)):
            n = len(inner)
            v_in0 = [self.bm.verts.new(pt3(u, z, c0)) for (u, z) in inner]
            v_in1 = [self.bm.verts.new(pt3(u, z, c1)) for (u, z) in inner]
            v_ou0 = [self.bm.verts.new(pt3(u, z, c0)) for (u, z) in outer]
            v_ou1 = [self.bm.verts.new(pt3(u, z, c1)) for (u, z) in outer]
            for i in range(n - 1):
                self._face((v_in0[i], v_ou0[i], v_ou0[i + 1], v_in0[i + 1]), mat_name, smooth)
                self._face((v_in1[i], v_in1[i + 1], v_ou1[i + 1], v_ou1[i]), mat_name, smooth)
                self._face((v_in0[i], v_in0[i + 1], v_in1[i + 1], v_in1[i]), mat_name, smooth)
                self._face((v_ou0[i], v_ou1[i], v_ou1[i + 1], v_ou0[i + 1]), mat_name, smooth)
            self._face((v_in0[0], v_in1[0], v_ou1[0], v_ou0[0]), mat_name, smooth)
            self._face((v_in0[-1], v_ou0[-1], v_ou1[-1], v_in1[-1]), mat_name, smooth)

    def add_wall_with_pointed_opening(self, axis, c0, c1, u_min, u_max, z_min, z_max,
                                      u_c, open_hw, z_spring, open_ah,
                                      mat_wall, mat_reveal=None, segs_half=8):
        if mat_reveal is None: mat_reveal = mat_wall
        if c0 > c1: c0, c1 = c1, c0
        u_l_jamb = max(u_min + 0.05, u_c - open_hw)
        u_r_jamb = min(u_max - 0.05, u_c + open_hw)
        actual_hw = min(u_c - u_l_jamb, u_r_jamb - u_c)
        z_sp = max(z_min + 0.05, min(z_spring, z_max - 0.2))
        actual_ah = min(open_ah, z_max - z_sp - 0.05)

        def add_slab(u0, u1, z0, z1, m):
            if axis == 'X': self.add_box(c0, c1, u0, u1, z0, z1, m)
            else: self.add_box(u0, u1, c0, c1, z0, z1, m)

        if u_l_jamb > u_min + 1e-4 and z_sp > z_min + 1e-4:
            add_slab(u_min, u_l_jamb, z_min, z_sp, mat_wall)
        if u_max > u_r_jamb + 1e-4 and z_sp > z_min + 1e-4:
            add_slab(u_r_jamb, u_max, z_min, z_sp, mat_wall)

        in_l, in_r = self.add_pointed_arch_curve(u_c, z_sp, actual_hw, actual_ah, segs_half)
        n = len(in_l)
        out_l, out_r = [], []
        for i in range(n):
            t = i / (n - 1)
            if t <= 0.5:
                s = t / 0.5
                out_l.append((u_min, z_sp + s * (z_max - z_sp)))
                out_r.append((u_max, z_sp + s * (z_max - z_sp)))
            else:
                s = (t - 0.5) / 0.5
                out_l.append((u_min + s * (u_c - u_min), z_max))
                out_r.append((u_max - s * (u_max - u_c), z_max))

        def pt3(u, z, c):
            return (c, u, z) if axis == 'X' else (u, c, z)

        for inner, outer in ((in_l, out_l), (in_r, out_r)):
            vi0 = [self.bm.verts.new(pt3(u, z, c0)) for (u, z) in inner]
            vi1 = [self.bm.verts.new(pt3(u, z, c1)) for (u, z) in inner]
            vo0 = [self.bm.verts.new(pt3(u, z, c0)) for (u, z) in outer]
            vo1 = [self.bm.verts.new(pt3(u, z, c1)) for (u, z) in outer]
            for i in range(n - 1):
                self._face((vi0[i], vo0[i], vo0[i + 1], vi0[i + 1]), mat_wall)
                self._face((vi1[i], vi1[i + 1], vo1[i + 1], vo1[i]), mat_wall)
                self._face((vi0[i], vi0[i + 1], vi1[i + 1], vi1[i]), mat_reveal)
                self._face((vo0[i], vo1[i], vo1[i + 1], vo0[i + 1]), mat_wall)
            self._face((vi0[0], vi1[0], vo1[0], vo0[0]), mat_wall)
            self._face((vi0[-1], vo0[-1], vo1[-1], vi1[-1]), mat_wall)

    def add_wall_with_circular_opening_x(self, x0, x1, y_min, y_max, z_min, z_max,
                                         yc, zc, radius, mat_wall, mat_reveal, segs=48):
        if x0 > x1: x0, x1 = x1, x0
        angles = [2.0 * math.pi * i / segs for i in range(segs)]
        for (cy, cz) in ((y_max, z_max), (y_min, z_max), (y_min, z_min), (y_max, z_min)):
            ang = math.atan2(cz - zc, cy - yc) % (2.0 * math.pi)
            if all(abs(ang - a) > 1e-3 for a in angles):
                angles.append(ang)
        angles.sort()
        in0, in1, out0, out1 = [], [], [], []
        for ang in angles:
            dy, dz = math.cos(ang), math.sin(ang)
            iy, iz = yc + radius * dy, zc + radius * dz
            ty = (y_max - yc) / dy if dy > 1e-9 else ((y_min - yc) / dy if dy < -1e-9 else 1e9)
            tz = (z_max - zc) / dz if dz > 1e-9 else ((z_min - zc) / dz if dz < -1e-9 else 1e9)
            t = min(ty, tz)
            oy, oz = yc + t * dy, zc + t * dz
            in0.append(self.bm.verts.new((x0, iy, iz)))
            in1.append(self.bm.verts.new((x1, iy, iz)))
            out0.append(self.bm.verts.new((x0, oy, oz)))
            out1.append(self.bm.verts.new((x1, oy, oz)))
        n = len(angles)
        for i in range(n):
            j = (i + 1) % n
            self._face((in0[i], out0[i], out0[j], in0[j]), mat_wall)
            self._face((in1[i], in1[j], out1[j], out1[i]), mat_wall)
            self._face((in0[i], in0[j], in1[j], in1[i]), mat_reveal)
            self._face((out0[i], out1[i], out1[j], out0[j]), mat_wall)

    def add_balustrade(self, axis, c_mid, u0, u1, z0, height, thick, mat_name, bay_w=0.62):
        if u0 > u1: u0, u1 = u1, u0
        span = u1 - u0
        if span < 0.2: return
        ht = thick * 0.5
        def box_uv(ua, ub, za, zb, t_mult=1.0):
            t = ht * t_mult
            if axis == 'X': self.add_box(c_mid - t, c_mid + t, ua, ub, za, zb, mat_name)
            else: self.add_box(ua, ub, c_mid - t, c_mid + t, za, zb, mat_name)
        plinth_h = min(0.18, height * 0.16)
        rail_h = min(0.16, height * 0.15)
        box_uv(u0, u1, z0, z0 + plinth_h, 1.15)
        box_uv(u0, u1, z0 + height - rail_h, z0 + height, 1.25)
        n_bays = max(1, int(round(span / bay_w)))
        step = span / n_bays
        z_bot, z_top = z0 + plinth_h, z0 + height - rail_h
        mid_h = z_top - z_bot
        for i in range(n_bays + 1):
            u_pos = u0 + i * step
            pw = 0.055 if (i == 0 or i == n_bays or i % 4 == 0) else 0.035
            box_uv(u_pos - pw, u_pos + pw, z_bot, z_top, 0.9)
        for i in range(n_bays):
            ua, ub = u0 + i * step + 0.04, u0 + (i + 1) * step - 0.04
            uc, hw = 0.5 * (ua + ub), 0.5 * (ub - ua)
            if hw > 0.08 and mid_h > 0.25:
                self.add_pointed_arch_band(axis, c_mid - ht * 0.65, c_mid + ht * 0.65,
                                           uc, z_bot + mid_h * 0.42, hw * 0.9, mid_h * 0.48,
                                           0.045, mat_name, segs_half=4)

    def add_statue(self, x, y, z, height, facing_axis='-X', mat_name=MAT_TRIM,
                   has_crown=False, has_wings=False, has_child=False):
        ped_h = height * 0.14
        body_h = height * 0.66
        head_r = height * 0.075
        sh_w = height * 0.14
        self.add_box(x - sh_w * 1.1, x + sh_w * 1.1, y - sh_w * 1.1, y + sh_w * 1.1, z, z + ped_h, mat_name)
        z_b = z + ped_h
        self.add_cylinder((x, y, z_b), (x, y, z_b + body_h * 0.65), sh_w * 0.95, sh_w * 0.78, 8, mat_name, smooth=True)
        self.add_cylinder((x, y, z_b + body_h * 0.62), (x, y, z_b + body_h), sh_w * 0.82, sh_w * 0.92, 8, mat_name, smooth=True)
        z_head = z_b + body_h + head_r * 1.05
        self.add_cylinder((x, y, z_b + body_h), (x, y, z_head + head_r), head_r * 0.85, head_r * 0.75, 8, mat_name, smooth=True)
        if has_crown:
            self.add_cylinder((x, y, z_head + head_r * 0.85), (x, y, z_head + head_r * 1.55), head_r * 0.92, head_r * 1.05, 8, mat_name, smooth=False)
        if has_child:
            dx = -sh_w * 0.65 if facing_axis == '-X' else sh_w * 0.65
            self.add_cylinder((x + dx, y - sh_w * 0.35, z_b + body_h * 0.52),
                              (x + dx, y - sh_w * 0.35, z_b + body_h * 0.88), head_r * 0.65, head_r * 0.55, 6, mat_name, smooth=True)
        if has_wings:
            back_x = x + sh_w * 0.8 if facing_axis == '-X' else x - sh_w * 0.8
            for side in (-1.0, 1.0):
                pts = [(y + side * sh_w * 0.4, z_b + body_h * 0.75),
                       (y + side * sh_w * 2.1, z_b + body_h * 1.32),
                       (y + side * sh_w * 2.4, z_b + body_h * 0.95),
                       (y + side * sh_w * 1.2, z_b + body_h * 0.30)]
                self.add_prism(pts, 'X', back_x - 0.05, back_x + 0.05, mat_name)

    def add_chimera(self, x, y, z, yaw_deg, mat_name=MAT_DARK):
        rad = math.radians(yaw_deg)
        fx, fy = math.cos(rad), math.sin(rad)
        rx, ry = -fy, fx
        def pt(fwd, right, up):
            return (x + fwd * fx + right * rx, y + fwd * fy + right * ry, z + up)
        self.add_box(x - 0.32, x + 0.32, y - 0.32, y + 0.32, z, z + 0.35, MAT_TRIM)
        self.add_cylinder(pt(-0.18, 0.0, 0.35), pt(0.22, 0.0, 0.95), 0.26, 0.20, 7, mat_name, smooth=True)
        self.add_cylinder(pt(0.20, 0.0, 0.92), pt(0.55, 0.0, 1.22), 0.16, 0.13, 6, mat_name, smooth=True)
        for s in (-1.0, 1.0):
            self.add_cylinder(pt(0.05, s * 0.18, 0.78), pt(-0.35, s * 0.42, 1.42), 0.10, 0.04, 5, mat_name, smooth=False)

    def add_pinnacle(self, x, y, z_base, width, height, mat_name=MAT_TRIM):
        hw = width * 0.5
        shaft_h, spire_h = height * 0.42, height * 0.58
        self.add_box(x - hw, x + hw, y - hw, y + hw, z_base, z_base + shaft_h, mat_name)
        self.add_box(x - hw * 1.15, x + hw * 1.15, y - hw * 1.15, y + hw * 1.15, z_base + shaft_h - 0.12, z_base + shaft_h + 0.08, mat_name)
        z_sp = z_base + shaft_h + 0.08
        self.add_cylinder((x, y, z_sp), (x, y, z_sp + spire_h * 0.92), hw * 0.95, 0.05, 8, mat_name, smooth=False)
        self.add_cylinder((x, y, z_sp + spire_h * 0.90), (x, y, z_sp + spire_h), 0.11, 0.03, 6, mat_name, smooth=False)

    def finalize(self):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for m_name in self.mat_names:
            mat = self.get_mat(m_name)
            if mat is not None:
                mesh.materials.append(mat)
        mesh.update()
        obj = bpy.data.objects.new(self.name, mesh)
        self.collection.objects.link(obj)
        return obj


def _build_steps_and_floor(get_mat, collection):
    b = BMBuilder("WF_Steps_And_Floor", get_mat, collection)
    b.add_box(-66.8, X_EAST, Y_SOUTH - 0.2, Y_NORTH + 0.2, -0.5, 0.0, MAT_MAIN)
    for i in range(4):
        z0 = -0.5 + i * 0.125
        x0 = -66.8 - (4 - i) * 0.80
        y_pad = 0.2 + (4 - i) * 0.25
        b.add_box(x0, -66.7, Y_SOUTH - y_pad, Y_NORTH + y_pad, z0, z0 + 0.125, MAT_TRIM)
    return b.finalize()


def _build_single_portal(b, y_min, y_max, y_c, z_top, n_orders,
                         outer_hw, outer_spring, outer_arch_h,
                         door_hw, door_h, has_gable=False):
    x_outer = -66.55
    order_depth = 0.45
    x_door = x_outer + n_orders * order_depth
    for i in range(n_orders):
        t = i / max(1, n_orders - 1)
        x0 = x_outer + i * order_depth
        x1 = x0 + order_depth + 0.02
        hw = outer_hw * (1.0 - t) + (door_hw + 0.15) * t
        z_sp = outer_spring * (1.0 - t) + (door_h + 0.35) * t
        ah = outer_arch_h * (1.0 - t) + (door_hw * 1.15) * t
        b.add_wall_with_pointed_opening('X', x0, x1, y_min, y_max, 0.0, z_top,
                                        y_c, hw, z_sp, ah,
                                        MAT_MAIN if i == 0 else MAT_TRIM, MAT_DARK, segs_half=10)
        b.add_pointed_arch_band('X', x0 - 0.10, x0 + 0.06, y_c, z_sp, hw, ah, 0.18, MAT_TRIM, segs_half=10)
        for side in (-1.0, 1.0):
            jy = y_c + side * (hw + 0.05)
            jx = x0 + order_depth * 0.5
            b.add_box(jx - 0.18, jx + 0.18, jy - 0.18, jy + 0.18, 0.0, 1.65, MAT_TRIM)
            b.add_cylinder((jx + 0.12, jy, 1.65), (jx + 0.12, jy, z_sp), 0.085, 0.085, 8, MAT_TRIM, smooth=True)
            if i >= 1:
                b.add_statue(jx - 0.06, jy, 1.70, 2.35, facing_axis='-X', mat_name=MAT_TRIM)

    inner_z_sp = door_h + 0.35
    inner_ah = door_hw * 1.15
    b.add_box(x_door, x_door + 0.65, y_c - door_hw - 0.3, y_c + door_hw + 0.3,
              door_h, inner_z_sp + inner_ah + 0.5, MAT_DARK)
    b.add_box(x_door - 0.18, x_door + 0.12, y_c - door_hw - 0.25, y_c + door_hw + 0.25,
              door_h - 0.15, door_h + 0.45, MAT_TRIM)
    for tier in range(2):
        zt = door_h + 0.75 + tier * 1.05
        tw = door_hw * (0.85 - tier * 0.28)
        b.add_box(x_door - 0.12, x_door + 0.05, y_c - tw, y_c + tw, zt, zt + 0.22, MAT_TRIM)

    b.add_box(x_door + 0.05, x_door + 0.42, y_c - door_hw, y_c - 0.18, 0.0, door_h, MAT_OAK)
    b.add_box(x_door + 0.05, x_door + 0.42, y_c + 0.18, y_c + door_hw, 0.0, door_h, MAT_OAK)
    b.add_box(x_door - 0.22, x_door + 0.42, y_c - 0.26, y_c + 0.26, 0.0, door_h, MAT_TRIM)
    b.add_statue(x_door - 0.28, y_c, 1.55, 2.55, facing_axis='-X', mat_name=MAT_TRIM)
    b.add_pinnacle(x_door - 0.26, y_c, 4.15, 0.48, 0.95, MAT_TRIM)

    if has_gable:
        g_half_w = outer_hw + 0.55
        g_z_base = outer_spring + 1.2
        g_z_apex = z_top - 0.25
        pts = [(y_c - g_half_w, g_z_base), (y_c + g_half_w, g_z_base), (y_c, g_z_apex)]
        b.add_prism(pts, 'X', x_outer - 0.32, x_outer + 0.05, MAT_MAIN)
        for side in (-1.0, 1.0):
            p_start = Vector((x_outer - 0.36, y_c + side * g_half_w, g_z_base))
            p_end = Vector((x_outer - 0.36, y_c, g_z_apex))
            b.add_cylinder(p_start, p_end, 0.16, 0.16, 6, MAT_TRIM, smooth=False)
            for k in range(1, 7):
                pt = p_start.lerp(p_end, k / 7.0)
                b.add_box(pt.x - 0.12, pt.x + 0.12, pt.y - 0.14, pt.y + 0.14, pt.z, pt.z + 0.28, MAT_TRIM)


def _build_portals_and_buttresses(get_mat, collection):
    b = BMBuilder("WF_Portals_And_Buttresses", get_mat, collection)
    # Four vertical stepped buttresses (0 -> 45 m) with lower niches
    buttress_ys = [
        (Y_SOUTH, Y_SOUTH + 2.2),
        (Y_S_DIV - 1.15, Y_S_DIV + 1.15),
        (Y_N_DIV - 1.15, Y_N_DIV + 1.15),
        (Y_NORTH - 2.2, Y_NORTH),
    ]
    for (ya, yb) in buttress_ys:
        yc = 0.5 * (ya + yb)
        b.add_box(X_WEST, -63.5, ya, yb, 0.0, 20.0, MAT_MAIN)
        b.add_box(X_WEST + 0.35, -63.5, ya + 0.05, yb - 0.05, 20.0, 39.5, MAT_MAIN)
        b.add_box(X_WEST + 0.65, -63.8, ya + 0.12, yb - 0.12, 39.5, 45.0, MAT_MAIN)
        # Statue niche at Z = 4.0 -> 9.0
        b.add_box(X_WEST - 0.15, X_WEST + 0.55, yc - 0.65, yc + 0.65, 3.6, 4.1, MAT_TRIM)
        b.add_statue(X_WEST + 0.10, yc, 4.1, 3.2, facing_axis='-X', mat_name=MAT_TRIM)
        b.add_pinnacle(X_WEST + 0.10, yc, 7.6, 0.95, 2.2, MAT_TRIM)

    # Three asymmetric portals:
    # 1. Central Portal of the Last Judgment (6 orders, highest, ~16m apex, no gable)
    _build_single_portal(b, Y_S_DIV + 1.15, Y_N_DIV - 1.15, Y_CENTER, 19.8,
                         n_orders=6, outer_hw=5.3, outer_spring=6.5, outer_arch_h=9.5,
                         door_hw=2.45, door_h=5.2, has_gable=False)
    # 2. North Portal of the Virgin (with acute triangular gable)
    _build_single_portal(b, Y_N_DIV + 1.15, Y_NORTH - 2.2, Y_NORTH_C, 19.8,
                         n_orders=5, outer_hw=4.4, outer_spring=6.0, outer_arch_h=7.8,
                         door_hw=2.0, door_h=4.6, has_gable=True)
    # 3. South Portal of St. Anne (slightly taller arch, no gable)
    _build_single_portal(b, Y_SOUTH + 2.2, Y_S_DIV - 1.15, Y_SOUTH_C, 19.8,
                         n_orders=5, outer_hw=4.1, outer_spring=6.3, outer_arch_h=8.0,
                         door_hw=1.95, door_h=4.6, has_gable=False)

    # Side walls of tower bases connecting West Facade to Nave at X = -55.0
    for (ya, yb) in ((Y_SOUTH, Y_SOUTH + 2.0), (Y_NORTH - 2.0, Y_NORTH)):
        b.add_box(-64.5, X_EAST, ya, yb, 0.0, 45.0, MAT_MAIN)
    # Inner tower piers separating nave from side bays (open vaulted passage inside)
    for px in (-63.5, -55.0):
        for py in (-6.5, 6.5):
            b.add_box(px - 1.1, px + 1.1, py - 1.1, py + 1.1, 0.0, 34.5, MAT_MAIN)
    # Vaulted ceiling over western narthex bays (X = -65 to -55, Z = 33.0 -> 34.5)
    b.add_box(-65.0, X_EAST, -7.0, 7.0, 33.2, 34.5, MAT_MAIN)
    # Steep lead roof behind central facade connecting to nave roof
    for s in (-1.0, 1.0):
        pts = [(0.0, 43.5), (s * 7.2, 34.5), (s * 6.8, 34.5), (0.0, 43.1)]
        b.add_prism(pts, 'X', -63.5, X_EAST, MAT_LEAD)
    return b.finalize()


def _build_gallery_of_kings(get_mat, collection):
    b = BMBuilder("WF_Gallery_Of_Kings", get_mat, collection)
    # Continuous horizontal cornice at Z = 19.8 -> 20.4 & Z = 24.1 -> 24.6
    b.add_box(X_WEST - 0.45, -63.5, Y_SOUTH - 0.25, Y_NORTH + 0.25, 19.75, 20.35, MAT_TRIM)
    b.add_box(X_WEST - 0.35, -63.5, Y_SOUTH - 0.20, Y_NORTH + 0.20, 24.05, 24.60, MAT_TRIM)
    # Backing wall for niches
    b.add_box(-65.8, -63.5, Y_SOUTH + 0.2, Y_NORTH - 0.2, 20.35, 24.05, MAT_DARK)

    # 28 Kings of Judah across full 43.5 m width
    n_kings = 28
    y_start = Y_SOUTH + 0.85
    y_end = Y_NORTH - 0.85
    step = (y_end - y_start) / n_kings
    for i in range(n_kings):
        yc = y_start + (i + 0.5) * step
        # Dividing colonnette
        yl = y_start + i * step
        b.add_cylinder((X_WEST - 0.10, yl, 20.35), (X_WEST - 0.10, yl, 23.35), 0.125, 0.125, 8, MAT_TRIM)
        # Trefoil pointed canopy arch
        b.add_pointed_arch_band('X', X_WEST - 0.25, X_WEST + 0.10, yc, 23.25, step * 0.46, 0.72, 0.14, MAT_TRIM, segs_half=5)
        # King statue (3.5 m tall)
        b.add_statue(X_WEST + 0.05, yc, 20.35, 3.35, facing_axis='-X', mat_name=MAT_TRIM, has_crown=True)
    b.add_cylinder((X_WEST - 0.10, y_end, 20.35), (X_WEST - 0.10, y_end, 23.35), 0.125, 0.125, 8, MAT_TRIM)

    # Gallery of the Virgin pierced balustrade at Z = 24.6 -> 25.85
    b.add_balustrade('X', X_WEST - 0.15, Y_SOUTH + 0.2, Y_NORTH - 0.2, 24.60, 1.25, 0.32, MAT_TRIM, bay_w=0.65)
    return b.finalize()


def _build_rose_window_level(get_mat, collection):
    b = BMBuilder("WF_Rose_Window_Level", get_mat, collection)
    z0, z1 = 24.6, 39.5

    # Central bay wall with TRUE circular opening for 9.6 m West Rose Window (open to interior!)
    b.add_wall_with_circular_opening_x(
        -66.55, -65.25, Y_S_DIV + 1.15, Y_N_DIV - 1.15, z0, z1,
        ROSE_Y, ROSE_Z, ROSE_R, MAT_MAIN, MAT_DARK, segs=48
    )

    # Outer moulded stone surround rings for the West Rose Window
    for dr, x0, x1 in ((0.45, -66.75, -66.15), (0.20, -66.65, -65.20)):
        segs = 48
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            p0 = (0.5 * (x0 + x1), ROSE_Y + (ROSE_R + dr * 0.5) * math.cos(a0), ROSE_Z + (ROSE_R + dr * 0.5) * math.sin(a0))
            p1 = (0.5 * (x0 + x1), ROSE_Y + (ROSE_R + dr * 0.5) * math.cos(a1), ROSE_Z + (ROSE_R + dr * 0.5) * math.sin(a1))
            b.add_cylinder(p0, p1, dr * 0.5, dr * 0.5, 6, MAT_TRIM, smooth=False)

    # 12/24 Radial Gothic Stone Tracery (authentic 3 concentric tiers)
    r_hub = 0.72
    r_mid = 2.35
    r_out = ROSE_R - 0.12
    # Central hub ring & inner/outer concentric rings
    for r_ring, thick in ((r_hub, 0.14), (r_mid, 0.16), (r_out, 0.18)):
        segs = 36
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            b.add_cylinder((ROSE_X, ROSE_Y + r_ring * math.cos(a0), ROSE_Z + r_ring * math.sin(a0)),
                           (ROSE_X, ROSE_Y + r_ring * math.cos(a1), ROSE_Z + r_ring * math.sin(a1)),
                           thick, thick, 6, MAT_TRIM, smooth=False)
    # 12 inner spokes (30 deg)
    for i in range(12):
        ang = 2.0 * math.pi * i / 12.0
        b.add_cylinder((ROSE_X, ROSE_Y + r_hub * math.cos(ang), ROSE_Z + r_hub * math.sin(ang)),
                       (ROSE_X, ROSE_Y + r_mid * math.cos(ang), ROSE_Z + r_mid * math.sin(ang)),
                       0.09, 0.11, 6, MAT_TRIM, smooth=True)
    # 24 outer spokes (15 deg) + trefoil cusps
    for i in range(24):
        ang = 2.0 * math.pi * i / 24.0
        b.add_cylinder((ROSE_X, ROSE_Y + r_mid * math.cos(ang), ROSE_Z + r_mid * math.sin(ang)),
                       (ROSE_X, ROSE_Y + r_out * math.cos(ang), ROSE_Z + r_out * math.sin(ang)),
                       0.075, 0.09, 6, MAT_TRIM, smooth=True)

    # Translucent stained glass disc (thin, open to both exterior and interior light!)
    segs = 36
    vc_f = b.bm.verts.new((ROSE_X - 0.03, ROSE_Y, ROSE_Z))
    vc_b = b.bm.verts.new((ROSE_X + 0.03, ROSE_Y, ROSE_Z))
    ring_f = [b.bm.verts.new((ROSE_X - 0.03, ROSE_Y + (ROSE_R - 0.05) * math.cos(2 * math.pi * i / segs),
                              ROSE_Z + (ROSE_R - 0.05) * math.sin(2 * math.pi * i / segs))) for i in range(segs)]
    ring_b = [b.bm.verts.new((ROSE_X + 0.03, ROSE_Y + (ROSE_R - 0.05) * math.cos(2 * math.pi * i / segs),
                              ROSE_Z + (ROSE_R - 0.05) * math.sin(2 * math.pi * i / segs))) for i in range(segs)]
    for i in range(segs):
        j = (i + 1) % segs
        b._face((vc_f, ring_f[i], ring_f[j]), MAT_GLASS_ROSE)
        b._face((vc_b, ring_b[j], ring_b[i]), MAT_GLASS_ROSE)

    # Virgin & Child + two flanking angels in front of the Rose Window
    b.add_statue(X_WEST - 0.05, ROSE_Y, 24.8, 3.8, facing_axis='-X', mat_name=MAT_TRIM, has_child=True)
    b.add_statue(X_WEST - 0.05, ROSE_Y - 1.55, 24.8, 3.2, facing_axis='-X', mat_name=MAT_TRIM, has_wings=True)
    b.add_statue(X_WEST - 0.05, ROSE_Y + 1.55, 24.8, 3.2, facing_axis='-X', mat_name=MAT_TRIM, has_wings=True)

    # Flanking North & South Bays: tall twin pointed lancet windows + oculus under great pointed arch
    for (ya, yb, yc) in ((Y_N_DIV + 1.15, Y_NORTH - 2.2, Y_NORTH_C), (Y_SOUTH + 2.2, Y_S_DIV - 1.15, Y_SOUTH_C)):
        b.add_wall_with_pointed_opening('X', -66.45, -65.25, ya, yb, z0, z1,
                                        yc, 3.8, 31.5, 6.2, MAT_MAIN, MAT_DARK, segs_half=10)
        b.add_pointed_arch_band('X', -66.65, -66.35, yc, 31.5, 3.8, 6.2, 0.35, MAT_TRIM, segs_half=10)
        # Central mullion & twin lancets
        b.add_box(-66.0, -65.4, yc - 0.22, yc + 0.22, z0, 34.0, MAT_TRIM)
        for s in (-1.0, 1.0):
            ly = yc + s * 1.85
            b.add_pointed_arch_band('X', -66.15, -65.45, ly, 31.0, 1.55, 2.8, 0.22, MAT_TRIM, segs_half=6)
            b.add_box(-65.80, -65.72, ly - 1.50, ly + 1.50, z0 + 0.4, 33.4, MAT_GLASS_CLER)
        # Upper oculus ring
        oc_z, oc_r = 35.3, 1.25
        for i in range(16):
            a0, a1 = 2 * math.pi * i / 16, 2 * math.pi * (i + 1) / 16
            b.add_cylinder((-65.8, yc + oc_r * math.cos(a0), oc_z + oc_r * math.sin(a0)),
                           (-65.8, yc + oc_r * math.cos(a1), oc_z + oc_r * math.sin(a1)),
                           0.14, 0.14, 6, MAT_TRIM, smooth=False)
        b.add_box(-65.80, -65.72, yc - oc_r, yc + oc_r, oc_z - oc_r, oc_z + oc_r, MAT_GLASS_CLER)

    return b.finalize()


def _build_grand_gallery(get_mat, collection):
    b = BMBuilder("WF_Grand_Gallery", get_mat, collection)
    # Lower cornice at Z = 39.5 and upper cornice / Gallery of Chimeras at Z = 45.0
    b.add_box(X_WEST - 0.45, -63.5, Y_SOUTH - 0.30, Y_NORTH + 0.30, 39.15, 39.65, MAT_TRIM)
    b.add_box(X_WEST - 0.55, -63.2, Y_SOUTH - 0.35, Y_NORTH + 0.35, 44.55, 45.10, MAT_TRIM)

    # Slender 5.1 m openwork colonnade across full 43.5 m west front (26 arches)
    n_bays = 26
    y0, y1 = Y_SOUTH + 0.5, Y_NORTH - 0.5
    step = (y1 - y0) / n_bays
    x_col = X_WEST + 0.15
    for i in range(n_bays + 1):
        yp = y0 + i * step
        b.add_cylinder((x_col, yp, 39.65), (x_col, yp, 43.55), 0.10, 0.10, 8, MAT_TRIM)
        b.add_cylinder((x_col, yp, 43.45), (x_col, yp, 43.78), 0.11, 0.18, 8, MAT_TRIM, smooth=False)
    for i in range(n_bays):
        yc = y0 + (i + 0.5) * step
        b.add_pointed_arch_band('X', x_col - 0.15, x_col + 0.18, yc, 43.65, step * 0.47, 0.85, 0.14, MAT_TRIM, segs_half=5)

    # Openwork colonnade continuing along North & South flanks of the towers (X = -67 to -55)
    for y_side in (Y_SOUTH + 0.25, Y_NORTH - 0.25):
        b.add_box(X_WEST, X_EAST, y_side - 0.4, y_side + 0.4, 39.15, 39.65, MAT_TRIM)
        b.add_box(X_WEST, X_EAST, y_side - 0.45, y_side + 0.45, 44.55, 45.10, MAT_TRIM)
        for i in range(9):
            xp = X_WEST + 0.5 + i * 1.38
            b.add_cylinder((xp, y_side, 39.65), (xp, y_side, 43.65), 0.10, 0.10, 8, MAT_TRIM)
            if i < 8:
                b.add_pointed_arch_band('Y', y_side - 0.16, y_side + 0.16, xp + 0.69, 43.65, 0.62, 0.82, 0.14, MAT_TRIM, segs_half=4)

    # Gallery of Chimeras parapet balustrade (Z = 45.1 -> 46.55) + corner chimeras
    b.add_balustrade('X', X_WEST - 0.25, Y_SOUTH - 0.1, Y_NORTH + 0.1, 45.10, 1.45, 0.35, MAT_TRIM, bay_w=0.68)
    for yc in (Y_SOUTH, Y_S_DIV, Y_N_DIV, Y_NORTH):
        b.add_chimera(X_WEST - 0.45, yc, 46.55, 180.0, MAT_DARK)
    return b.finalize()


def _build_twin_towers(get_mat, collection):
    b = BMBuilder("WF_Twin_Bell_Towers", get_mat, collection)
    z0, z1 = 45.0, 69.0
    tower_defs = [
        ("North", Y_N_DIV, Y_NORTH),   # 14.91 m wide
        ("South", Y_SOUTH, Y_S_DIV),   # 13.69 m wide
    ]
    wall_t = 1.65
    for _, y0, y1 in tower_defs:
        x0, x1 = X_WEST + 0.6, X_EAST
        w_y = y1 - y0
        w_x = x1 - x0
        # 4 corner stepped buttress piers rising to Z = 69.0
        bw = 2.1
        for bx0, bx1 in ((x0 - 0.35, x0 + bw), (x1 - bw, x1 + 0.35)):
            for by0, by1 in ((y0 - 0.35, y0 + bw), (y1 - bw, y1 + 0.35)):
                b.add_box(bx0, bx1, by0, by1, z0, z1, MAT_MAIN)
                # Corner spirelet / pinnacle at Z = 69.0
                b.add_pinnacle(0.5 * (bx0 + bx1), 0.5 * (by0 + by1), z1, 1.4, 3.2, MAT_TRIM)

        # West & East faces: 2 tall twin louvered lancet windows per face
        for fx0, fx1 in ((x0, x0 + wall_t), (x1 - wall_t, x1)):
            inner_y0, inner_y1 = y0 + bw, y1 - bw
            ymid = 0.5 * (inner_y0 + inner_y1)
            b.add_box(fx0, fx1, ymid - 0.65, ymid + 0.65, z0, z1, MAT_MAIN)
            for (la, lb) in ((inner_y0, ymid - 0.65), (ymid + 0.65, inner_y1)):
                lc = 0.5 * (la + lb)
                hw = 0.5 * (lb - la) - 0.20
                b.add_wall_with_pointed_opening('X', fx0, fx1, la, lb, z0, z1,
                                                lc, hw, 61.5, 5.2, MAT_MAIN, MAT_DARK, segs_half=8)
                b.add_pointed_arch_band('X', fx0 - 0.18, fx1 + 0.18, lc, 61.5, hw, 5.2, 0.28, MAT_TRIM, segs_half=8)
                # Louver slats (abat-sons)
                for iz in range(18):
                    zl = 47.0 + iz * 0.85
                    b.add_box(fx0 + 0.35, fx1 - 0.35, lc - hw + 0.08, lc + hw - 0.08, zl, zl + 0.14, MAT_OAK)

        # North & South faces: 2 tall twin louvered lancet windows per face
        for fy0, fy1 in ((y0, y0 + wall_t), (y1 - wall_t, y1)):
            inner_x0, inner_x1 = x0 + bw, x1 - bw
            xmid = 0.5 * (inner_x0 + inner_x1)
            b.add_box(xmid - 0.60, xmid + 0.60, fy0, fy1, z0, z1, MAT_MAIN)
            for (la, lb) in ((inner_x0, xmid - 0.60), (xmid + 0.60, inner_x1)):
                lc = 0.5 * (la + lb)
                hw = 0.5 * (lb - la) - 0.18
                b.add_wall_with_pointed_opening('Y', fy0, fy1, la, lb, z0, z1,
                                                lc, hw, 61.5, 5.2, MAT_MAIN, MAT_DARK, segs_half=8)
                b.add_pointed_arch_band('Y', fy0 - 0.18, fy1 + 0.18, lc, 61.5, hw, 5.2, 0.28, MAT_TRIM, segs_half=8)
                for iz in range(18):
                    zl = 47.0 + iz * 0.85
                    b.add_box(lc - hw + 0.08, lc + hw - 0.08, fy0 + 0.35, fy1 - 0.35, zl, zl + 0.14, MAT_OAK)

        # Top cornice & flat lead terrace roof at Z = 69.0 m + pierced parapet balustrade
        b.add_box(x0 - 0.5, x1 + 0.5, y0 - 0.5, y1 + 0.5, z1 - 0.6, z1 + 0.15, MAT_TRIM)
        b.add_box(x0 + 0.3, x1 - 0.3, y0 + 0.3, y1 - 0.3, z1 - 0.3, z1 + 0.25, MAT_LEAD)
        b.add_balustrade('X', x0 - 0.25, y0, y1, z1 + 0.15, 1.55, 0.32, MAT_TRIM, bay_w=0.72)
        b.add_balustrade('X', x1 + 0.25, y0, y1, z1 + 0.15, 1.55, 0.32, MAT_TRIM, bay_w=0.72)
        b.add_balustrade('Y', y0 - 0.25, x0, x1, z1 + 0.15, 1.55, 0.32, MAT_TRIM, bay_w=0.72)
        b.add_balustrade('Y', y1 + 0.25, x0, x1, z1 + 0.15, 1.55, 0.32, MAT_TRIM, bay_w=0.72)

    return b.finalize()


def _build_grand_organ(get_mat, collection):
    b = BMBuilder("WF_Interior_Grand_Organ", get_mat, collection)
    # Stone organ tribune loft at X = -65.2 -> -60.8, Z = 10.8 -> 11.5 m
    b.add_box(-65.5, -60.5, -6.4, 6.4, 10.6, 11.5, MAT_TRIM)
    b.add_balustrade('X', -60.6, -6.2, 6.2, 11.5, 1.15, 0.25, MAT_TRIM, bay_w=0.65)

    # Dark oak Grand Organ buffet case (width 10 m, height 12 m, facing East +X)
    ox = -64.5
    b.add_box(ox - 0.9, ox + 0.9, -5.0, 5.0, 11.5, 15.0, MAT_OAK)
    # 5 gothic pipe towers (tallest at center & outer flanks)
    tower_specs = [
        (-4.2, 1.4, 24.0),
        (-2.1, 1.2, 21.5),
        ( 0.0, 1.8, 25.2),
        ( 2.1, 1.2, 21.5),
        ( 4.2, 1.4, 24.0),
    ]
    for ty, tw, tz_top in tower_specs:
        b.add_box(ox - 0.8, ox + 1.05, ty - tw * 0.5, ty + tw * 0.5, 14.8, tz_top, MAT_OAK)
        b.add_box(ox - 0.8, ox + 1.25, ty - tw * 0.58, ty + tw * 0.58, tz_top - 0.5, tz_top + 0.35, MAT_OAK)
        # Array of gleaming pewter organ pipes on East (+X) face
        n_pipes = 7 if tw > 1.5 else 5
        for p in range(n_pipes):
            py = ty - tw * 0.38 + (p / max(1, n_pipes - 1)) * (tw * 0.76)
            ph = (tz_top - 15.2) * (0.82 + 0.18 * (1.0 - abs(2.0 * p / max(1, n_pipes - 1) - 1.0)))
            b.add_cylinder((ox + 1.12, py, 15.1), (ox + 1.12, py, 15.1 + ph), 0.075, 0.075, 8, MAT_PIPES, smooth=True)
    return b.finalize()


def build_west_facade(get_mat, collection):
    objs = []
    objs.append(_build_steps_and_floor(get_mat, collection))
    objs.append(_build_portals_and_buttresses(get_mat, collection))
    objs.append(_build_gallery_of_kings(get_mat, collection))
    objs.append(_build_rose_window_level(get_mat, collection))
    objs.append(_build_grand_gallery(get_mat, collection))
    objs.append(_build_twin_towers(get_mat, collection))
    objs.append(_build_grand_organ(get_mat, collection))
    return objs
