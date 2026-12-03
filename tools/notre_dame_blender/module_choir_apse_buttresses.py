"""
Notre-Dame de Paris — Module 4:
Choir, Semicircular Apse/Chevet, Double Ambulatory, Radiating Chapels
& Full-Cathedral Flying Buttresses System.

Blender 5.3+ compatible (pure bpy + bmesh, no bpy.ops, no use_auto_smooth).
Global coordinate system: meters, Z-up, right-handed, origin (0, 0, 0) at crossing center floor.
"""

import math
import bpy
import bmesh
from mathutils import Vector


ALLOWED_MATERIALS = (
    "Mat_Limestone_Main",
    "Mat_Limestone_Trim",
    "Mat_Limestone_Dark",
    "Mat_Lead_Roof",
    "Mat_Gold_Gilt",
    "Mat_Oak_Dark",
    "Mat_Marble_White",
    "Mat_Marble_Black",
    "Mat_StainedGlass_Clerestory",
)


# ---------------------------------------------------------------------------
# Core BMesh Geometry Builder (Material-Batched, Zero bpy.ops)
# ---------------------------------------------------------------------------

class CathedralMeshBuilder:
    """Accumulates procedural geometry into one BMesh per material."""

    def __init__(self):
        self.bms = {}

    def get_bm(self, mat_name):
        if mat_name not in ALLOWED_MATERIALS:
            raise ValueError(f"Material '{mat_name}' is not in ALLOWED_MATERIALS.")
        if mat_name not in self.bms:
            self.bms[mat_name] = bmesh.new()
        return self.bms[mat_name]

    def _safe_face(self, bm, verts, smooth=False):
        try:
            f = bm.faces.new(verts)
            f.smooth = smooth
            return f
        except ValueError:
            return None

    def add_tri(self, mat, p0, p1, p2, smooth=False):
        bm = self.get_bm(mat)
        vs = [bm.verts.new(p0), bm.verts.new(p1), bm.verts.new(p2)]
        self._safe_face(bm, vs, smooth=smooth)

    def add_quad(self, mat, p0, p1, p2, p3, smooth=False):
        bm = self.get_bm(mat)
        vs = [bm.verts.new(p0), bm.verts.new(p1), bm.verts.new(p2), bm.verts.new(p3)]
        self._safe_face(bm, vs, smooth=smooth)

    def add_box(self, mat, cx, cy, cz, sx, sy, sz, rot_z=0.0):
        """Axis-aligned or Z-rotated box centered at (cx, cy, cz) with full extents (sx, sy, sz)."""
        bm = self.get_bm(mat)
        hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
        local = [
            Vector((-hx, -hy, -hz)),
            Vector(( hx, -hy, -hz)),
            Vector(( hx,  hy, -hz)),
            Vector((-hx,  hy, -hz)),
            Vector((-hx, -hy,  hz)),
            Vector(( hx, -hy,  hz)),
            Vector(( hx,  hy,  hz)),
            Vector((-hx,  hy,  hz)),
        ]
        c = math.cos(rot_z)
        s = math.sin(rot_z)
        center = Vector((cx, cy, cz))
        vs = []
        for p in local:
            rx = p.x * c - p.y * s
            ry = p.x * s + p.y * c
            vs.append(bm.verts.new(Vector((rx, ry, p.z)) + center))
        faces = [
            (0, 3, 2, 1),
            (4, 5, 6, 7),
            (0, 1, 5, 4),
            (1, 2, 6, 5),
            (2, 3, 7, 6),
            (3, 0, 4, 7),
        ]
        for idx in faces:
            self._safe_face(bm, [vs[i] for i in idx], smooth=False)

    def add_prism(self, mat, cx, cy, z0, z1, r0, r1, segs=12, rot_z=0.0,
                  cap_bottom=True, cap_top=True, smooth=True):
        """Vertical cylinder, frustum, polygonal shaft, or spire cone (r1=0)."""
        if z1 <= z0 or segs < 3:
            return
        bm = self.get_bm(mat)
        bot_vs = []
        for i in range(segs):
            ang = rot_z + 2.0 * math.pi * i / segs
            bot_vs.append(bm.verts.new(Vector((cx + r0 * math.cos(ang), cy + r0 * math.sin(ang), z0))))

        if r1 <= 1e-5:
            apex = bm.verts.new(Vector((cx, cy, z1)))
            for i in range(segs):
                j = (i + 1) % segs
                self._safe_face(bm, [bot_vs[i], bot_vs[j], apex], smooth=smooth)
            if cap_bottom and r0 > 1e-5:
                self._safe_face(bm, list(reversed(bot_vs)), smooth=False)
        else:
            top_vs = []
            for i in range(segs):
                ang = rot_z + 2.0 * math.pi * i / segs
                top_vs.append(bm.verts.new(Vector((cx + r1 * math.cos(ang), cy + r1 * math.sin(ang), z1))))
            for i in range(segs):
                j = (i + 1) % segs
                self._safe_face(bm, [bot_vs[i], bot_vs[j], top_vs[j], top_vs[i]], smooth=smooth)
            if cap_bottom and r0 > 1e-5:
                self._safe_face(bm, list(reversed(bot_vs)), smooth=False)
            if cap_top:
                self._safe_face(bm, top_vs, smooth=False)

    def add_loft(self, mat, rings, cap_start=True, cap_end=True, smooth=False):
        """Loft a sequence of equal-length 3D cross-section rings into a closed tube."""
        if len(rings) < 2:
            return
        n = len(rings[0])
        if n < 3:
            return
        bm = self.get_bm(mat)
        bm_rings = [[bm.verts.new(p) for p in ring] for ring in rings]
        for k in range(len(bm_rings) - 1):
            rA = bm_rings[k]
            rB = bm_rings[k + 1]
            for i in range(n):
                j = (i + 1) % n
                self._safe_face(bm, [rA[i], rA[j], rB[j], rB[i]], smooth=smooth)
        if cap_start:
            self._safe_face(bm, list(reversed(bm_rings[0])), smooth=False)
        if cap_end:
            self._safe_face(bm, bm_rings[-1], smooth=False)

    def add_extruded_poly(self, mat, pts_2d, z0, z1, smooth=False):
        """Extrude a 2D polygon vertically from z0 to z1."""
        n = len(pts_2d)
        if n < 3 or z1 <= z0:
            return
        bm = self.get_bm(mat)
        bot = [bm.verts.new(Vector((x, y, z0))) for (x, y) in pts_2d]
        top = [bm.verts.new(Vector((x, y, z1))) for (x, y) in pts_2d]
        for i in range(n):
            j = (i + 1) % n
            self._safe_face(bm, [bot[i], bot[j], top[j], top[i]], smooth=smooth)
        self._safe_face(bm, list(reversed(bot)), smooth=False)
        self._safe_face(bm, top, smooth=False)

    def add_sweep_rect(self, mat, centerline, width, height, up_hint=Vector((0.0, 0.0, 1.0)),
                       cap_start=True, cap_end=True, smooth=False):
        """Sweep a rectangular section (width x height) along a 3D polyline."""
        if len(centerline) < 2:
            return
        hw, hh = width * 0.5, height * 0.5
        rings = []
        m = len(centerline)
        for i, pt in enumerate(centerline):
            if i == 0:
                t = (centerline[1] - centerline[0])
            elif i == m - 1:
                t = (centerline[-1] - centerline[-2])
            else:
                t = (centerline[i + 1] - centerline[i - 1])
            if t.length < 1e-6:
                t = Vector((1.0, 0.0, 0.0))
            else:
                t.normalize()
            side = t.cross(up_hint)
            if side.length < 1e-5:
                side = t.cross(Vector((0.0, 1.0, 0.0)))
            side.normalize()
            up = side.cross(t).normalized()
            rings.append([
                pt - side * hw - up * hh,
                pt + side * hw - up * hh,
                pt + side * hw + up * hh,
                pt - side * hw + up * hh,
            ])
        self.add_loft(mat, rings, cap_start=cap_start, cap_end=cap_end, smooth=smooth)

    def add_beam(self, mat, p0, p1, width, height):
        self.add_sweep_rect(mat, [Vector(p0), Vector(p1)], width, height)

    def finalize_to_collection(self, get_mat, collection, name_prefix="ND_ChoirApseButtress"):
        """Recalculate normals, convert each material BMesh to a Blender Object, and link."""
        created_objects = []
        for mat_name, bm in self.bms.items():
            if len(bm.faces) == 0:
                bm.free()
                continue
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            mesh_name = f"{name_prefix}_{mat_name}"
            mesh = bpy.data.meshes.new(mesh_name)
            bm.to_mesh(mesh)
            bm.free()
            mesh.update()
            mat = get_mat(mat_name)
            if mat is not None:
                mesh.materials.append(mat)
            obj = bpy.data.objects.new(mesh_name, mesh)
            collection.objects.link(obj)
            created_objects.append(obj)
        self.bms.clear()
        return created_objects


# ---------------------------------------------------------------------------
# Architectural Math & Gothic Component Helpers
# ---------------------------------------------------------------------------

def pointed_arch_points(s_left, s_right, z_spring, z_apex, half_segs=7):
    """Return 2D (s, z) points along a true two-center Gothic pointed arch."""
    w = s_right - s_left
    h = z_apex - z_spring
    if w <= 1e-4 or h <= 1e-4:
        return [(s_left, z_spring), (s_right, z_spring)]
    r = (0.25 * w * w + h * h) / w
    s_center_l = s_left + r
    phi_apex = math.pi - math.atan2(h, r - 0.5 * w)

    pts = []
    # Left half: springing -> apex
    for i in range(half_segs + 1):
        t = i / half_segs
        phi = math.pi + t * (phi_apex - math.pi)
        s = s_center_l + r * math.cos(phi)
        z = z_spring + r * math.sin(phi)
        pts.append((s, z))
    # Right half: apex -> springing (mirrored)
    s_mid = 0.5 * (s_left + s_right)
    for i in range(half_segs - 1, -1, -1):
        s_l, z_l = pts[i]
        pts.append((2.0 * s_mid - s_l, z_l))
    return pts


def add_gothic_pier(b, x, y, z0=0.0, z_cap=5.5, radius=0.68, colonnettes=True,
                    z_top_shaft=23.0, rot_z=0.0):
    """Build a Notre-Dame cylindrical Gothic pier with plinth, base, drum, capital, and wall shafts."""
    # Octagonal/square plinth
    b.add_prism("Mat_Limestone_Trim", x, y, z0, z0 + 0.55, radius * 1.48, radius * 1.42,
                segs=8, rot_z=rot_z + math.pi / 8.0, smooth=False)
    # Molded attic base
    b.add_prism("Mat_Limestone_Trim", x, y, z0 + 0.55, z0 + 0.90, radius * 1.32, radius * 1.05,
                segs=16, rot_z=rot_z, smooth=True)
    # Main cylindrical drum
    b.add_prism("Mat_Limestone_Main", x, y, z0 + 0.90, z_cap - 0.85, radius, radius * 0.98,
                segs=16, rot_z=rot_z, smooth=True)
    # Astragal necking + foliated bell capital
    b.add_prism("Mat_Limestone_Trim", x, y, z_cap - 0.85, z_cap - 0.72, radius * 1.06, radius * 1.06,
                segs=16, rot_z=rot_z, smooth=True)
    b.add_prism("Mat_Limestone_Trim", x, y, z_cap - 0.72, z_cap - 0.22, radius * 0.98, radius * 1.32,
                segs=12, rot_z=rot_z, smooth=True)
    # Square/octagonal abacus
    b.add_prism("Mat_Limestone_Trim", x, y, z_cap - 0.22, z_cap + 0.10, radius * 1.44, radius * 1.48,
                segs=8, rot_z=rot_z + math.pi / 8.0, smooth=False)

    # Clustered colonnette shafts rising to vault springing
    if colonnettes and z_top_shaft > z_cap + 0.5:
        for k in range(3):
            ang = rot_z + (k - 1) * 0.45
            cx = x + math.cos(ang) * (radius * 0.75)
            cy = y + math.sin(ang) * (radius * 0.75)
            b.add_prism("Mat_Limestone_Trim", cx, cy, z_cap + 0.10, z_top_shaft,
                        0.12, 0.12, segs=8, smooth=True)
        # Upper shaft capital at vault springing
        b.add_prism("Mat_Limestone_Trim", x, y, z_top_shaft - 0.45, z_top_shaft + 0.15,
                    radius * 0.65, radius * 0.95, segs=8, rot_z=rot_z, smooth=False)


def add_pointed_arch_bay(b, p0, p1, z_base, z_spring, z_apex, z_top, thickness,
                         margin=0.55, fill_lower_wall=False, has_glass=False,
                         tracery_mode="none", mat_wall="Mat_Limestone_Main",
                         mat_trim="Mat_Limestone_Trim", mat_glass="Mat_StainedGlass_Clerestory"):
    """
    Build a masonry wall bay between 2D points p0 and p1 with a pointed Gothic arch opening,
    spandrel wall up to z_top, molded archivolts, and optional tracery + stained glass.
    """
    p0v = Vector((p0[0], p0[1]))
    p1v = Vector((p1[0], p1[1]))
    diff = p1v - p0v
    span = diff.length
    if span < 0.3:
        return
    u = diff / span
    n = Vector((-u.y, u.x))
    ht = thickness * 0.5
    m = min(margin, span * 0.28)
    s_l, s_r = m, span - m

    def pt3(s, d, z):
        xy = p0v + u * s + n * d
        return Vector((xy.x, xy.y, z))

    # Left and right jamb piers from z_base to z_top
    for (sa, sb) in ((0.0, s_l), (s_r, span)):
        if sb - sa > 0.02:
            ring0 = [pt3(sa, -ht, z_base), pt3(sb, -ht, z_base), pt3(sb, ht, z_base), pt3(sa, ht, z_base)]
            ring1 = [pt3(sa, -ht, z_top),  pt3(sb, -ht, z_top),  pt3(sb, ht, z_top),  pt3(sa, ht, z_top)]
            b.add_loft(mat_wall, [ring0, ring1], cap_start=True, cap_end=True, smooth=False)

    # Optional sill wall below window springing
    if fill_lower_wall and z_spring > z_base + 0.05:
        ring0 = [pt3(s_l, -ht, z_base), pt3(s_r, -ht, z_base), pt3(s_r, ht, z_base), pt3(s_l, ht, z_base)]
        ring1 = [pt3(s_l, -ht, z_spring), pt3(s_r, -ht, z_spring), pt3(s_r, ht, z_spring), pt3(s_l, ht, z_spring)]
        b.add_loft(mat_wall, [ring0, ring1], cap_start=True, cap_end=True, smooth=False)
        # Window sill molding
        sill0 = [pt3(s_l, -ht - 0.08, z_spring - 0.16), pt3(s_r, -ht - 0.08, z_spring - 0.16),
                 pt3(s_r,  ht + 0.08, z_spring - 0.16), pt3(s_l,  ht + 0.08, z_spring - 0.16)]
        sill1 = [pt3(s_l, -ht - 0.08, z_spring + 0.02), pt3(s_r, -ht - 0.08, z_spring + 0.02),
                 pt3(s_r,  ht + 0.08, z_spring + 0.02), pt3(s_l,  ht + 0.08, z_spring + 0.02)]
        b.add_loft(mat_trim, [sill0, sill1], cap_start=True, cap_end=True, smooth=False)

    # Arch curve & spandrel wall up to z_top
    arch_pts = pointed_arch_points(s_l, s_r, z_spring, z_apex, half_segs=6)
    for i in range(len(arch_pts) - 1):
        sa, za = arch_pts[i]
        sb, zb = arch_pts[i + 1]
        # Spandrel trapezoid extruded by thickness
        r0 = [pt3(sa, -ht, za), pt3(sb, -ht, zb), pt3(sb, -ht, z_top), pt3(sa, -ht, z_top)]
        r1 = [pt3(sa,  ht, za), pt3(sb,  ht, zb), pt3(sb,  ht, z_top), pt3(sa,  ht, z_top)]
        b.add_loft(mat_wall, [r0, r1], cap_start=True, cap_end=True, smooth=False)

    # Molded archivolt trim following the pointed arch
    arch_centerline = [pt3(s, 0.0, z) for (s, z) in arch_pts]
    b.add_sweep_rect(mat_trim, arch_centerline, thickness + 0.14, 0.24)

    # Upper cornice / stringcourse at z_top
    c0 = [pt3(0.0, -ht - 0.12, z_top - 0.22), pt3(span, -ht - 0.12, z_top - 0.22),
          pt3(span, ht + 0.12, z_top - 0.22), pt3(0.0,  ht + 0.12, z_top - 0.22)]
    c1 = [pt3(0.0, -ht - 0.12, z_top + 0.04), pt3(span, -ht - 0.12, z_top + 0.04),
          pt3(span, ht + 0.12, z_top + 0.04), pt3(0.0,  ht + 0.12, z_top + 0.04)]
    b.add_loft(mat_trim, [c0, c1], cap_start=True, cap_end=True, smooth=False)

    # Stained glass pane inside the pointed arch opening
    if has_glass:
        g_base = z_spring if fill_lower_wall else z_base + 0.3
        # Rectangular lower glass pane
        if z_spring > g_base + 0.05:
            b.add_quad(mat_glass,
                       pt3(s_l, 0.0, g_base), pt3(s_r, 0.0, g_base),
                       pt3(s_r, 0.0, z_spring), pt3(s_l, 0.0, z_spring), smooth=False)
        # Upper pointed arch glass fan
        s_mid = 0.5 * (s_l + s_r)
        p_center = pt3(s_mid, 0.0, z_spring)
        for i in range(len(arch_pts) - 1):
            sa, za = arch_pts[i]
            sb, zb = arch_pts[i + 1]
            b.add_tri(mat_glass, p_center, pt3(sa, 0.0, za), pt3(sb, 0.0, zb), smooth=False)

    # Gothic tracery (mullions, sub-arches, and rose oculus)
    if tracery_mode in ("clerestory", "chapel", "gallery"):
        s_mid = 0.5 * (s_l + s_r)
        w_open = s_r - s_l
        t_base = z_spring if fill_lower_wall else z_base
        if tracery_mode == "clerestory":
            # Central vertical mullion + two sub-lancet mullions
            mull_top = z_spring + (z_apex - z_spring) * 0.58
            for frac in (0.5,):
                sm = s_l + w_open * frac
                b.add_beam(mat_trim, pt3(sm, 0.0, t_base), pt3(sm, 0.0, mull_top), 0.16, 0.24)
            # Twin pointed sub-arches
            for (a0, a1) in ((s_l, s_mid), (s_mid, s_r)):
                sub_pts = pointed_arch_points(a0, a1, z_spring, mull_top + 0.65, half_segs=4)
                b.add_sweep_rect(mat_trim, [pt3(s, 0.0, z) for (s, z) in sub_pts], 0.18, 0.14)
            # Upper rose oculus ring
            r_oc = min(w_open * 0.24, (z_apex - mull_top) * 0.44)
            z_oc = z_apex - r_oc - 0.35
            if r_oc > 0.25:
                oc_segs = 12
                oc_pts = [pt3(s_mid + r_oc * math.cos(2.0 * math.pi * k / oc_segs),
                              0.0,
                              z_oc + r_oc * math.sin(2.0 * math.pi * k / oc_segs))
                          for k in range(oc_segs + 1)]
                b.add_sweep_rect(mat_trim, oc_pts, 0.18, 0.14)
                # Six-spoke rose wheel inside oculus
                for k in range(6):
                    ang = k * math.pi / 3.0
                    p_in = pt3(s_mid, 0.0, z_oc)
                    p_out = pt3(s_mid + r_oc * math.cos(ang), 0.0, z_oc + r_oc * math.sin(ang))
                    b.add_beam(mat_trim, p_in, p_out, 0.10, 0.10)
        elif tracery_mode == "chapel":
            # Single central mullion + twin sub-arches
            sub_top = z_spring + (z_apex - z_spring) * 0.65
            b.add_beam(mat_trim, pt3(s_mid, 0.0, t_base), pt3(s_mid, 0.0, sub_top), 0.14, 0.20)
            for (a0, a1) in ((s_l, s_mid), (s_mid, s_r)):
                sub_pts = pointed_arch_points(a0, a1, z_spring, sub_top, half_segs=4)
                b.add_sweep_rect(mat_trim, [pt3(s, 0.0, z) for (s, z) in sub_pts], 0.16, 0.12)
        elif tracery_mode == "gallery":
            # Notre-Dame tribune gallery: 3 slender colonnettes creating twin/triple sub-arches
            n_sub = 3 if w_open > 3.6 else 2
            sub_w = w_open / n_sub
            sub_spring = z_base + (z_spring - z_base) * 0.72
            sub_apex = z_spring + (z_apex - z_spring) * 0.55
            for k in range(1, n_sub):
                sk = s_l + sub_w * k
                xy = p0v + u * sk
                b.add_prism(mat_trim, xy.x, xy.y, z_base, sub_spring, 0.11, 0.11, segs=8, smooth=True)
                b.add_prism(mat_trim, xy.x, xy.y, sub_spring - 0.15, sub_spring + 0.12,
                            0.12, 0.20, segs=8, smooth=False)
            for k in range(n_sub):
                a0 = s_l + sub_w * k
                a1 = a0 + sub_w
                sub_pts = pointed_arch_points(a0, a1, sub_spring, sub_apex, half_segs=4)
                b.add_sweep_rect(mat_trim, [pt3(s, 0.0, z) for (s, z) in sub_pts], 0.24, 0.18)


def add_rib_curve(b, p_start, p_end, z_apex, mat="Mat_Limestone_Trim",
                  width=0.28, height=0.34, segs=10):
    """Add a Gothic stone vault rib curving from p_start to p_end reaching z_apex at midpoint."""
    ps = Vector(p_start)
    pe = Vector(p_end)
    z0 = ps.z
    z1 = pe.z
    pts = []
    for i in range(segs + 1):
        t = i / segs
        xy = ps.lerp(pe, t)
        # Smooth pointed parabolic/sinusoidal rise
        z_lin = z0 * (1.0 - t) + z1 * t
        bump = (z_apex - 0.5 * (z0 + z1)) * math.sin(math.pi * t) ** 0.85
        pts.append(Vector((xy.x, xy.y, z_lin + max(0.0, bump))))
    b.add_sweep_rect(mat, pts, width, height)


def add_quad_vault_bay(b, c00, c10, c11, c01, z_spring, z_apex, rib_w=0.24, rib_h=0.28):
    """Build a quadripartite rib vault (aisles/ambulatory) over 4 corner 2D points."""
    p00 = Vector((c00[0], c00[1], z_spring))
    p10 = Vector((c10[0], c10[1], z_spring))
    p11 = Vector((c11[0], c11[1], z_spring))
    p01 = Vector((c01[0], c01[1], z_spring))
    center_xy = (p00 + p10 + p11 + p01) * 0.25
    apex = Vector((center_xy.x, center_xy.y, z_apex))

    # Diagonal & perimeter ribs
    add_rib_curve(b, p00, p11, z_apex, width=rib_w, height=rib_h, segs=8)
    add_rib_curve(b, p10, p01, z_apex, width=rib_w, height=rib_h, segs=8)
    z_edge = z_spring + (z_apex - z_spring) * 0.88
    add_rib_curve(b, p00, p10, z_edge, width=rib_w * 0.85, height=rib_h * 0.85, segs=6)
    add_rib_curve(b, p10, p11, z_edge, width=rib_w * 0.85, height=rib_h * 0.85, segs=6)
    add_rib_curve(b, p11, p01, z_edge, width=rib_w * 0.85, height=rib_h * 0.85, segs=6)
    add_rib_curve(b, p01, p00, z_edge, width=rib_w * 0.85, height=rib_h * 0.85, segs=6)

    # Vault webbing (4 curved severies meeting at keystone)
    corners = [p00, p10, p11, p01]
    for i in range(4):
        pa = corners[i]
        pb = corners[(i + 1) % 4]
        pm = (pa + pb) * 0.5
        pm_hi = Vector((pm.x, pm.y, z_edge))
        # Subdivided severy triangles for gentle curvature
        pa_mid = pa.lerp(apex, 0.5)
        pa_mid.z = z_spring + (z_apex - z_spring) * 0.72
        pb_mid = pb.lerp(apex, 0.5)
        pb_mid.z = z_spring + (z_apex - z_spring) * 0.72
        b.add_tri("Mat_Limestone_Main", pa, pm_hi, pa_mid, smooth=True)
        b.add_tri("Mat_Limestone_Main", pm_hi, pb, pb_mid, smooth=True)
        b.add_quad("Mat_Limestone_Main", pa_mid, pm_hi, pb_mid, apex, smooth=True)

    # Keystone boss
    b.add_prism("Mat_Limestone_Trim", apex.x, apex.y, apex.z - 0.22, apex.z + 0.12,
                0.30, 0.22, segs=8, smooth=False)


def add_pinnacle(b, cx, cy, z_base, z_tip, radius=0.92, rot_z=0.0):
    """Build a tall Gothic octagonal pinnacle with corner gablets, crocketed spire, and finial."""
    total_h = z_tip - z_base
    if total_h < 1.5:
        return
    z_shaft_top = z_base + total_h * 0.42
    z_spire_base = z_shaft_top + 0.35

    # Plinth & molded base
    b.add_prism("Mat_Limestone_Trim", cx, cy, z_base, z_base + 0.45,
                radius * 1.15, radius * 1.02, segs=8, rot_z=rot_z, smooth=False)
    # Octagonal pinnacle body
    b.add_prism("Mat_Limestone_Main", cx, cy, z_base + 0.45, z_shaft_top,
                radius * 0.96, radius * 0.92, segs=8, rot_z=rot_z, smooth=False)
    # 4 decorative corner gablets / tabernacle hoods
    for k in range(4):
        ang = rot_z + k * math.pi * 0.5
        gx = cx + math.cos(ang) * radius * 0.72
        gy = cy + math.sin(ang) * radius * 0.72
        b.add_prism("Mat_Limestone_Trim", gx, gy, z_shaft_top - 0.5, z_shaft_top + 0.85,
                    radius * 0.34, 0.0, segs=4, rot_z=ang, smooth=False)
    # Cornice ring
    b.add_prism("Mat_Limestone_Trim", cx, cy, z_shaft_top, z_spire_base,
                radius * 1.06, radius * 0.90, segs=8, rot_z=rot_z, smooth=False)
    # Tall octagonal spire cone
    b.add_prism("Mat_Limestone_Trim", cx, cy, z_spire_base, z_tip - 0.55,
                radius * 0.86, 0.08, segs=8, rot_z=rot_z, smooth=False)
    # Crockets along 4 cardinal ridges of the spire
    spire_h = (z_tip - 0.55) - z_spire_base
    n_crockets = max(3, int(spire_h / 0.85))
    for i in range(1, n_crockets):
        frac = i / n_crockets
        zc = z_spire_base + spire_h * frac
        rc = radius * 0.86 * (1.0 - frac) + 0.12
        for k in range(4):
            ang = rot_z + k * math.pi * 0.5
            b.add_box("Mat_Limestone_Trim",
                      cx + math.cos(ang) * rc, cy + math.sin(ang) * rc, zc,
                      0.18, 0.18, 0.22, rot_z=ang)
    # Foliated finial at apex
    b.add_prism("Mat_Limestone_Trim", cx, cy, z_tip - 0.55, z_tip,
                0.22, 0.0, segs=8, rot_z=rot_z, smooth=False)


def add_gargoyle_spout(b, p_wall, dir_xy, z_level, length=1.85):
    """Build a protruding Gothic stone gargoyle rainwater spout projecting outward along dir_xy."""
    d = Vector((dir_xy[0], dir_xy[1])).normalized()
    n = Vector((-d.y, d.x))
    pw = Vector((p_wall[0], p_wall[1], z_level))

    # Molded corbel bracket underneath
    p_corb = pw + Vector((d.x * 0.45, d.y * 0.45, -0.35))
    b.add_beam("Mat_Limestone_Dark", pw + Vector((0.0, 0.0, -0.65)), p_corb, 0.34, 0.36)

    # Tapered sculptural gargoyle body & projecting drainage trough
    segs = 5
    rings = []
    for i in range(segs + 1):
        t = i / segs
        dist = t * length
        w = 0.24 * (1.0 - 0.45 * t)
        h_top = 0.18 * (1.0 - 0.35 * t)
        h_bot = 0.22 * (1.0 - 0.50 * t)
        droop = -0.14 * (t ** 1.6)
        c = pw + Vector((d.x * dist, d.y * dist, droop))
        sn = Vector((n.x * w, n.y * w, 0.0))
        rings.append([
            c - sn + Vector((0.0, 0.0, -h_bot)),
            c + sn + Vector((0.0, 0.0, -h_bot)),
            c + sn + Vector((0.0, 0.0,  h_top)),
            c - sn + Vector((0.0, 0.0,  h_top)),
        ])
    b.add_loft("Mat_Limestone_Dark", rings, cap_start=True, cap_end=True, smooth=False)
    # Wing / head crest accent near tip
    p_head = pw + Vector((d.x * (length * 0.78), d.y * (length * 0.78), 0.14))
    b.add_box("Mat_Limestone_Dark", p_head.x, p_head.y, p_head.z, 0.36, 0.44, 0.24,
              rot_z=math.atan2(d.y, d.x))


def add_eaves_parapet_segment(b, p0, p1, z_base=33.8, height=1.55):
    """Build an openwork Gothic eaves balustrade/parapet between 2D points p0 and p1."""
    p0v = Vector((p0[0], p0[1]))
    p1v = Vector((p1[0], p1[1]))
    diff = p1v - p0v
    span = diff.length
    if span < 0.2:
        return
    u = diff / span
    ang = math.atan2(u.y, u.x)
    mid = (p0v + p1v) * 0.5

    # Bottom cornice sill & top coping rail
    b.add_box("Mat_Limestone_Trim", mid.x, mid.y, z_base + 0.14, span, 0.42, 0.28, rot_z=ang)
    b.add_box("Mat_Limestone_Trim", mid.x, mid.y, z_base + height - 0.10, span, 0.34, 0.20, rot_z=ang)

    # Openwork vertical mullions / pierced quatrefoil-style balusters
    spacing = 0.55
    n_bars = max(2, int(span / spacing))
    bar_h = height - 0.44
    z_mid = z_base + 0.28 + bar_h * 0.5
    for i in range(n_bars + 1):
        t = i / n_bars
        pos = p0v.lerp(p1v, t)
        b.add_box("Mat_Limestone_Trim", pos.x, pos.y, z_mid, 0.11, 0.20, bar_h, rot_z=ang)
        if i < n_bars:
            # Small Gothic trefoil archlet bar near top of each opening
            pos_mid = p0v.lerp(p1v, (i + 0.5) / n_bars)
            b.add_box("Mat_Limestone_Trim", pos_mid.x, pos_mid.y, z_base + height - 0.36,
                      span / n_bars * 0.82, 0.14, 0.14, rot_z=ang)


# ---------------------------------------------------------------------------
# Part 1A: Choir Straight Section (X in [7.0, 31.0], 4 bays x 6.0 m)
# ---------------------------------------------------------------------------

def build_choir_straight(b):
    """Build the 4-bay straight Choir (X = 7..31 m): 3-story elevation, double aisles, chapels, vaults."""
    bay_xs = [7.0, 13.0, 19.0, 25.0, 31.0]
    y_main = 6.5
    y_inner = 12.4
    y_outer = 18.3
    y_chapel = 22.0

    # 1. Main arcade piers (Y = +/-6.5), inner aisle piers (Y = +/-12.4), outer aisle piers (Y = +/-18.3)
    for x in bay_xs:
        for side in (-1, 1):
            # Main arcade pier (respond at X=7.0, full drum at 13, 19, 25, 31)
            r_main = 0.62 if x == 7.0 else 0.72
            add_gothic_pier(b, x, side * y_main, z0=0.0, z_cap=5.6, radius=r_main,
                            colonnettes=True, z_top_shaft=22.5,
                            rot_z=math.pi * 0.5 if side < 0 else -math.pi * 0.5)
            # Inner aisle pier (Y = +/-12.4)
            add_gothic_pier(b, x, side * y_inner, z0=0.0, z_cap=5.4, radius=0.52,
                            colonnettes=False, z_top_shaft=10.5)
            # Outer aisle pier (Y = +/-18.3)
            add_gothic_pier(b, x, side * y_outer, z0=0.0, z_cap=5.4, radius=0.46,
                            colonnettes=False, z_top_shaft=10.5)
            # Chapel partition wall from Y = +/-18.3 to +/-22.0
            b.add_box("Mat_Limestone_Main", x, side * 0.5 * (y_outer + y_chapel), 5.25,
                      0.55, y_chapel - y_outer, 10.5)

    # 2. Per-bay elevations (ground arcade, tribune gallery, clerestory, aisles, chapels)
    for i in range(len(bay_xs) - 1):
        x0, x1 = bay_xs[i], bay_xs[i + 1]
        xm = 0.5 * (x0 + x1)
        for side in (-1, 1):
            ym = side * y_main
            yi = side * y_inner
            yo = side * y_outer
            yc = side * y_chapel

            # (a) Main Ground Arcade (Z = 0 -> 10.5, spandrel to 11.2)
            add_pointed_arch_bay(
                b, (x0, ym), (x1, ym),
                z_base=0.0, z_spring=5.6, z_apex=10.5, z_top=11.2,
                thickness=0.95, margin=0.68, fill_lower_wall=False,
                has_glass=False, tracery_mode="none"
            )

            # (b) Tribune Gallery (Z = 11.2 -> 19.2, cornice to 20.0)
            add_pointed_arch_bay(
                b, (x0, ym), (x1, ym),
                z_base=11.2, z_spring=15.0, z_apex=19.2, z_top=20.0,
                thickness=0.88, margin=0.62, fill_lower_wall=False,
                has_glass=False, tracery_mode="gallery"
            )

            # (c) Clerestory (Z = 20.0 -> 32.0, wall head to 34.5)
            add_pointed_arch_bay(
                b, (x0, ym), (x1, ym),
                z_base=20.0, z_spring=26.2, z_apex=32.0, z_top=34.5,
                thickness=0.82, margin=0.58, fill_lower_wall=False,
                has_glass=True, tracery_mode="clerestory"
            )

            # (d) Eaves openwork parapet at Z = 33.8 -> 35.35
            add_eaves_parapet_segment(b, (x0, side * 6.72), (x1, side * 6.72),
                                      z_base=33.8, height=1.55)

            # (e) Inner Aisle & Outer Aisle Quadripartite Rib Vaults (Z = 10.5)
            add_quad_vault_bay(b, (x0, ym), (x1, ym), (x1, yi), (x0, yi),
                               z_spring=5.6, z_apex=10.5)
            add_quad_vault_bay(b, (x0, yi), (x1, yi), (x1, yo), (x0, yo),
                               z_spring=5.6, z_apex=10.5)

            # (f) Gallery Floor Slab (over inner aisle, Z = 10.7..11.2)
            b.add_box("Mat_Limestone_Main", xm, side * 0.5 * (y_main + y_inner), 10.95,
                      x1 - x0, y_inner - y_main, 0.50)

            # (g) Gallery Outer Wall at Y = +/-12.4 (Z = 11.2 -> 19.2) with arched windows
            add_pointed_arch_bay(
                b, (x0, yi), (x1, yi),
                z_base=11.2, z_spring=15.4, z_apex=18.6, z_top=19.2,
                thickness=0.72, margin=0.80, fill_lower_wall=True,
                has_glass=True, tracery_mode="chapel"
            )

            # (h) Sloped Lead Lean-to Roof over Gallery (Y = +/-6.8 -> +/-12.7, Z = 20.4 -> 19.0)
            p_in0 = Vector((x0, side * 6.75, 20.4))
            p_in1 = Vector((x1, side * 6.75, 20.4))
            p_out1 = Vector((x1, side * 12.75, 19.0))
            p_out0 = Vector((x0, side * 12.75, 19.0))
            if side > 0:
                b.add_quad("Mat_Lead_Roof", p_in0, p_in1, p_out1, p_out0, smooth=False)
            else:
                b.add_quad("Mat_Lead_Roof", p_in1, p_in0, p_out0, p_out1, smooth=False)

            # (i) Outer Chapel Wall at Y = +/-22.0 (Z = 0 -> 10.5) with stained glass window
            add_pointed_arch_bay(
                b, (x0, yc), (x1, yc),
                z_base=0.0, z_spring=4.8, z_apex=9.8, z_top=10.6,
                thickness=0.75, margin=0.85, fill_lower_wall=True,
                has_glass=True, tracery_mode="chapel"
            )
            # Chapel vault + outer aisle/chapel lean-to lead roof (Y = +/-12.5 -> +/-22.3, Z = 12.4 -> 10.5)
            add_quad_vault_bay(b, (x0, yo), (x1, yo), (x1, yc), (x0, yc),
                               z_spring=5.4, z_apex=10.2, rib_w=0.18, rib_h=0.22)
            r_in0 = Vector((x0, side * 12.45, 12.4))
            r_in1 = Vector((x1, side * 12.45, 12.4))
            r_out1 = Vector((x1, side * 22.35, 10.5))
            r_out0 = Vector((x0, side * 22.35, 10.5))
            if side > 0:
                b.add_quad("Mat_Lead_Roof", r_in0, r_in1, r_out1, r_out0, smooth=False)
            else:
                b.add_quad("Mat_Lead_Roof", r_in1, r_in0, r_out0, r_out1, smooth=False)

    # 3. High Choir Sexpartite Rib Vaults (2 double-bays: [7..19] and [19..31], apex Z = 33.0)
    z_sp = 22.5
    z_ap = 33.0
    for (xa, xm, xb) in ((7.0, 13.0, 19.0), (19.0, 25.0, 31.0)):
        boss = Vector((xm, 0.0, z_ap))
        # Diagonal ribs across full double-bay
        add_rib_curve(b, (xa, -y_main, z_sp), (xb,  y_main, z_sp), z_ap, width=0.34, height=0.40, segs=12)
        add_rib_curve(b, (xa,  y_main, z_sp), (xb, -y_main, z_sp), z_ap, width=0.34, height=0.40, segs=12)
        # Intermediate transverse rib passing through central boss (sexpartite signature)
        add_rib_curve(b, (xm, -y_main, z_sp), (xm,  y_main, z_sp), z_ap, width=0.28, height=0.34, segs=10)
        # Main transverse ribs at bay boundaries
        add_rib_curve(b, (xa, -y_main, z_sp), (xa,  y_main, z_sp), z_ap - 0.5, width=0.36, height=0.42, segs=10)
        add_rib_curve(b, (xb, -y_main, z_sp), (xb,  y_main, z_sp), z_ap - 0.5, width=0.36, height=0.42, segs=10)
        # Central longitudinal ridge rib
        b.add_beam("Mat_Limestone_Trim", (xa, 0.0, z_ap - 0.5), (xm, 0.0, z_ap), 0.24, 0.26)
        b.add_beam("Mat_Limestone_Trim", (xm, 0.0, z_ap), (xb, 0.0, z_ap - 0.5), 0.24, 0.26)
        # Vault boss medallion
        b.add_prism("Mat_Limestone_Trim", boss.x, boss.y, boss.z - 0.28, boss.z + 0.15,
                    0.46, 0.36, segs=8, smooth=False)

        # Six curved vault severies (webbing)
        p_wa = Vector((xa, 0.0, z_ap - 0.5))
        p_wb = Vector((xb, 0.0, z_ap - 0.5))
        for side in (-1, 1):
            ys = side * y_main
            c_a = Vector((xa, ys, z_sp))
            c_m = Vector((xm, ys, z_sp))
            c_b = Vector((xb, ys, z_sp))
            # Wall arch midpoints above clerestory
            w_am = Vector((0.5 * (xa + xm), ys, 31.8))
            w_mb = Vector((0.5 * (xm + xb), ys, 31.8))
            # Left & right lateral severies + end severies
            b.add_quad("Mat_Limestone_Main", c_a, w_am, boss, p_wa, smooth=True)
            b.add_tri("Mat_Limestone_Main", w_am, c_m, boss, smooth=True)
            b.add_tri("Mat_Limestone_Main", c_a, c_m, w_am, smooth=True)
            b.add_tri("Mat_Limestone_Main", c_m, c_b, w_mb, smooth=True)
            b.add_quad("Mat_Limestone_Main", c_m, w_mb, p_wb, boss, smooth=True)
            b.add_tri("Mat_Limestone_Main", w_mb, c_b, p_wb, smooth=True)


# ---------------------------------------------------------------------------
# Part 1B: Semicircular Apse / Chevet (Center X=31.0, Y=0.0, theta in [-90, +90])
# ---------------------------------------------------------------------------

def build_apse_chevet(b):
    """
    Build the Semicircular Apse / Chevet centered at (31.0, 0.0), East +X:
    - 6-segment polygonal inner arcade, gallery & clerestory (R1 = 6.5 m, H = 33.0 m)
      with radial umbrella rib vault.
    - Inner ambulatory (R2 = 12.4 m, H = 10.5 m) + gallery (H = 19.2 m).
    - Outer ambulatory & radiating chapels (R3 = 18.3 m -> R4 = 23.5 m, H = 10.5 m)
      with pointed stained glass windows & conical lead roofs.
    """
    cx, cy = 31.0, 0.0
    r1 = 6.5
    r2 = 12.4
    r3 = 18.3
    r4 = 23.5

    # Pier angles aligned with radial buttresses (-72, -36, 0, +36, +72) and straight choir (+/-90)
    inner_degs = [-90.0, -72.0, -36.0, 0.0, 36.0, 72.0, 90.0]
    inner_rads = [math.radians(d) for d in inner_degs]

    def polar(r, ang):
        return (cx + r * math.cos(ang), cy + r * math.sin(ang))

    # 1. Inner Apse Piers (skip +/-90 since choir straight section already placed piers at (31, +/-6.5))
    for ang in inner_rads[1:-1]:
        px, py = polar(r1, ang)
        add_gothic_pier(b, px, py, z0=0.0, z_cap=5.6, radius=0.66,
                        colonnettes=True, z_top_shaft=22.5, rot_z=ang + math.pi)

    # 2. Inner Apse 3-Story Elevation + Radial Umbrella Vault + Eaves Parapet
    apse_boss = Vector((cx, cy, 33.0))
    b.add_prism("Mat_Limestone_Trim", cx, cy, 32.72, 33.18, 0.55, 0.42, segs=12, smooth=False)

    for i in range(len(inner_rads) - 1):
        a0, a1 = inner_rads[i], inner_rads[i + 1]
        am = 0.5 * (a0 + a1)
        p0 = polar(r1, a0)
        p1 = polar(r1, a1)

        # Ground arcade (Z = 0 -> 10.5, spandrel to 11.2)
        add_pointed_arch_bay(
            b, p0, p1, z_base=0.0, z_spring=5.6, z_apex=10.5, z_top=11.2,
            thickness=0.90, margin=0.42, fill_lower_wall=False,
            has_glass=False, tracery_mode="none"
        )
        # Tribune gallery (Z = 11.2 -> 19.2, cornice to 20.0)
        add_pointed_arch_bay(
            b, p0, p1, z_base=11.2, z_spring=15.0, z_apex=19.2, z_top=20.0,
            thickness=0.84, margin=0.38, fill_lower_wall=False,
            has_glass=False, tracery_mode="gallery"
        )
        # Clerestory (Z = 20.0 -> 32.0, wall head to 34.5)
        add_pointed_arch_bay(
            b, p0, p1, z_base=20.0, z_spring=26.2, z_apex=32.0, z_top=34.5,
            thickness=0.78, margin=0.36, fill_lower_wall=False,
            has_glass=True, tracery_mode="clerestory"
        )
        # Eaves parapet wrapping around apse
        add_eaves_parapet_segment(b, polar(r1 + 0.22, a0), polar(r1 + 0.22, a1),
                                  z_base=33.8, height=1.55)

        # Radial umbrella vault rib from pier a0 to central boss (and final pier)
        add_rib_curve(b, (p0[0], p0[1], 22.5), apse_boss, 33.0, width=0.30, height=0.36, segs=10)
        if i == len(inner_rads) - 2:
            add_rib_curve(b, (p1[0], p1[1], 22.5), apse_boss, 33.0, width=0.30, height=0.36, segs=10)

        # Umbrella vault severy webbing
        q0 = Vector((p0[0], p0[1], 22.5))
        q1 = Vector((p1[0], p1[1], 22.5))
        pm_xy = polar(r1, am)
        q_wall = Vector((pm_xy[0], pm_xy[1], 32.0))
        q0_mid = q0.lerp(apse_boss, 0.52)
        q0_mid.z = 29.8
        q1_mid = q1.lerp(apse_boss, 0.52)
        q1_mid.z = 29.8
        b.add_tri("Mat_Limestone_Main", q0, q_wall, q0_mid, smooth=True)
        b.add_tri("Mat_Limestone_Main", q_wall, q1, q1_mid, smooth=True)
        b.add_quad("Mat_Limestone_Main", q0_mid, q_wall, q1_mid, apse_boss, smooth=True)

    # 3. Inner Ambulatory (R2 = 12.4 m) & Gallery (Z = 11.2 -> 19.2 m)
    # Use 10 even radial bays (18 deg each) around R2 for authentic Gothic ambulatory rhythm
    amb_segs = 10
    amb_rads = [math.radians(-90.0 + 180.0 * k / amb_segs) for k in range(amb_segs + 1)]
    for ang in amb_rads[1:-1]:
        px, py = polar(r2, ang)
        add_gothic_pier(b, px, py, z0=0.0, z_cap=5.4, radius=0.50,
                        colonnettes=False, z_top_shaft=10.5)

    for i in range(amb_segs):
        a0, a1 = amb_rads[i], amb_rads[i + 1]
        p_in0, p_in1 = polar(r1, a0), polar(r1, a1)
        p_out0, p_out1 = polar(r2, a0), polar(r2, a1)

        # Inner ambulatory quadripartite vault (Z = 10.5)
        add_quad_vault_bay(b, p_in0, p_in1, p_out1, p_out0, z_spring=5.6, z_apex=10.5)

        # Gallery floor slab segment (Z = 10.7..11.2)
        b.add_extruded_poly("Mat_Limestone_Main", [p_in0, p_in1, p_out1, p_out0], 10.70, 11.20)

        # Gallery outer wall at R2 (Z = 11.2 -> 19.2) with stained glass window
        add_pointed_arch_bay(
            b, p_out0, p_out1, z_base=11.2, z_spring=15.4, z_apex=18.5, z_top=19.2,
            thickness=0.68, margin=0.45, fill_lower_wall=True,
            has_glass=True, tracery_mode="chapel"
        )

        # Conical lead lean-to roof over apse gallery (R1+0.25 -> R2+0.35, Z = 20.4 -> 19.0)
        g_in0 = Vector((*polar(r1 + 0.25, a0), 20.4))
        g_in1 = Vector((*polar(r1 + 0.25, a1), 20.4))
        g_out1 = Vector((*polar(r2 + 0.35, a1), 19.0))
        g_out0 = Vector((*polar(r2 + 0.35, a0), 19.0))
        b.add_quad("Mat_Lead_Roof", g_in0, g_in1, g_out1, g_out0, smooth=False)

    # 4. Outer Ambulatory (R3 = 18.3 m) & Radiating Chapels (R3 -> R4 = 23.5 m)
    for ang in amb_rads[1:-1]:
        px, py = polar(r3, ang)
        add_gothic_pier(b, px, py, z0=0.0, z_cap=5.4, radius=0.45,
                        colonnettes=False, z_top_shaft=10.5)

    for i in range(amb_segs):
        a0, a1 = amb_rads[i], amb_rads[i + 1]
        p_m0, p_m1 = polar(r2, a0), polar(r2, a1)
        p_o0, p_o1 = polar(r3, a0), polar(r3, a1)

        # Outer ambulatory vault (Z = 10.5)
        add_quad_vault_bay(b, p_m0, p_m1, p_o1, p_o0, z_spring=5.5, z_apex=10.5)

        # Lean-to lead roof over outer ambulatory (R2+0.1 -> R3+0.2, Z = 12.4 -> 10.6)
        oa0 = Vector((*polar(r2 + 0.1, a0), 12.4))
        oa1 = Vector((*polar(r2 + 0.1, a1), 12.4))
        ob1 = Vector((*polar(r3 + 0.2, a1), 10.6))
        ob0 = Vector((*polar(r3 + 0.2, a0), 10.6))
        b.add_quad("Mat_Lead_Roof", oa0, oa1, ob1, ob0, smooth=False)

    # 5 main + 2 transition radiating chapels tucked between the radial buttresses
    chapel_spans_deg = [
        (-88.0, -72.0),
        (-72.0, -36.0),
        (-36.0,   0.0),
        (  0.0,  36.0),
        ( 36.0,  72.0),
        ( 72.0,  88.0),
    ]
    for (d0, d1) in chapel_spans_deg:
        a0, a1 = math.radians(d0), math.radians(d1)
        am = 0.5 * (a0 + a1)

        # Polygonal chapel perimeter (3 facets on wide chapels, 2 on transition chapels)
        n_facets = 3 if (d1 - d0) >= 30.0 else 2
        # Inset slightly from buttress centerlines so chapel walls meet buttresses cleanly
        inset = math.radians(2.8)
        ca0, ca1 = a0 + inset, a1 - inset
        # Radial side walls from R3 to R4-1.2
        r_shoulder = r4 - 1.2
        s_in0, s_out0 = polar(r3, ca0), polar(r_shoulder, ca0)
        s_in1, s_out1 = polar(r3, ca1), polar(r_shoulder, ca1)

        # Build side partition walls
        for (wa, wb) in ((s_in0, s_out0), (s_in1, s_out1)):
            mid_w = (0.5 * (wa[0] + wb[0]), 0.5 * (wa[1] + wb[1]))
            l_w = math.hypot(wb[0] - wa[0], wb[1] - wa[1])
            ang_w = math.atan2(wb[1] - wa[1], wb[0] - wa[0])
            b.add_box("Mat_Limestone_Main", mid_w[0], mid_w[1], 5.25, l_w, 0.55, 10.5, rot_z=ang_w)

        # Outer polygonal chapel facade with pointed stained glass windows
        poly_pts = [s_out0]
        for k in range(1, n_facets):
            ak = ca0 + (ca1 - ca0) * (k / n_facets)
            poly_pts.append(polar(r4, ak))
        poly_pts.append(s_out1)

        for k in range(len(poly_pts) - 1):
            add_pointed_arch_bay(
                b, poly_pts[k], poly_pts[k + 1],
                z_base=0.0, z_spring=4.6, z_apex=9.7, z_top=10.5,
                thickness=0.68, margin=0.42, fill_lower_wall=True,
                has_glass=True, tracery_mode="chapel"
            )

        # Chapel interior radial vault ribs & conical lead roof (Z = 10.5 -> 14.6 m)
        chap_cx, chap_cy = polar(0.5 * (r3 + r4 - 0.6), am)
        roof_apex = Vector((chap_cx, chap_cy, 14.6))
        vault_apex = Vector((chap_cx, chap_cy, 10.2))
        eave_pts = [polar(r3, ca0)] + poly_pts + [polar(r3, ca1)]

        for k in range(len(eave_pts) - 1):
            ep0 = Vector((eave_pts[k][0], eave_pts[k][1], 10.5))
            ep1 = Vector((eave_pts[k + 1][0], eave_pts[k + 1][1], 10.5))
            # Conical lead roof facet
            b.add_tri("Mat_Lead_Roof", ep0, ep1, roof_apex, smooth=False)
            # Chapel vault severy
            vp0 = Vector((ep0.x, ep0.y, 6.2))
            vp1 = Vector((ep1.x, ep1.y, 6.2))
            b.add_tri("Mat_Limestone_Main", vp0, vp1, vault_apex, smooth=True)
            add_rib_curve(b, vp0, vault_apex, 10.2, width=0.16, height=0.20, segs=6)

        # Small lead/gilt finial atop each radiating chapel conical roof
        b.add_prism("Mat_Lead_Roof", chap_cx, chap_cy, 14.5, 15.6, 0.14, 0.02, segs=6, smooth=False)
        b.add_prism("Mat_Gold_Gilt", chap_cx, chap_cy, 15.4, 15.85, 0.12, 0.0, segs=6, smooth=False)


# ---------------------------------------------------------------------------
# Part 1C: 55-deg Steep Lead Roof over Choir & Apse + Ridge Cresting
# ---------------------------------------------------------------------------

def build_choir_apse_roof(b):
    """Build 55-deg steep lead roof (Z = 34.5 -> 43.5 m), apse half-cone, and ridge cresting."""
    x0, x1 = 7.0, 31.0
    half_w = 6.72
    z_eave = 34.5
    z_ridge = 43.5

    # Straight choir roof slopes (North & South)
    b.add_quad("Mat_Lead_Roof",
               Vector((x0,  half_w, z_eave)), Vector((x1,  half_w, z_eave)),
               Vector((x1,  0.0,    z_ridge)), Vector((x0,  0.0,    z_ridge)), smooth=False)
    b.add_quad("Mat_Lead_Roof",
               Vector((x1, -half_w, z_eave)), Vector((x0, -half_w, z_eave)),
               Vector((x0,  0.0,    z_ridge)), Vector((x1,  0.0,    z_ridge)), smooth=False)

    # Standing-seam lead ribs along choir roof slopes
    for k in range(13):
        xr = x0 + (x1 - x0) * (k / 12.0)
        for side in (-1, 1):
            b.add_beam("Mat_Lead_Roof",
                       (xr, side * half_w, z_eave + 0.05),
                       (xr, 0.0, z_ridge + 0.05), 0.10, 0.12)

    # Semicircular apse half-cone lead roof centered at (31.0, 0.0)
    cx, cy = 31.0, 0.0
    apex = Vector((cx, cy, z_ridge))
    cone_segs = 12
    for i in range(cone_segs):
        a0 = math.radians(-90.0 + 180.0 * i / cone_segs)
        a1 = math.radians(-90.0 + 180.0 * (i + 1) / cone_segs)
        p0 = Vector((cx + half_w * math.cos(a0), cy + half_w * math.sin(a0), z_eave))
        p1 = Vector((cx + half_w * math.cos(a1), cy + half_w * math.sin(a1), z_eave))
        b.add_tri("Mat_Lead_Roof", p0, p1, apex, smooth=False)
        # Standing-seam hip rib
        b.add_beam("Mat_Lead_Roof", p0 + Vector((0.0, 0.0, 0.04)),
                   apex + Vector((0.0, 0.0, 0.04)), 0.10, 0.12)

    # Ornate lead ridge cresting along X in [7.0, 31.0]
    b.add_box("Mat_Lead_Roof", 0.5 * (x0 + x1), 0.0, z_ridge + 0.18, x1 - x0, 0.24, 0.36)
    b.add_box("Mat_Lead_Roof", 0.5 * (x0 + x1), 0.0, z_ridge + 0.85, x1 - x0, 0.10, 0.12)
    n_fleur = 30
    for i in range(n_fleur + 1):
        xf = x0 + (x1 - x0) * (i / n_fleur)
        b.add_box("Mat_Lead_Roof", xf, 0.0, z_ridge + 0.68, 0.10, 0.10, 0.85)
        b.add_prism("Mat_Lead_Roof", xf, 0.0, z_ridge + 1.05, z_ridge + 1.55,
                    0.16, 0.0, segs=4, rot_z=math.pi * 0.25, smooth=False)

    # East apse apex ornate gilded finial spire
    b.add_prism("Mat_Lead_Roof", cx, cy, z_ridge, z_ridge + 2.2, 0.24, 0.08, segs=8, smooth=False)
    b.add_prism("Mat_Gold_Gilt", cx, cy, z_ridge + 2.2, z_ridge + 3.4, 0.14, 0.02, segs=8, smooth=False)
    b.add_box("Mat_Gold_Gilt", cx, cy, z_ridge + 2.9, 0.10, 0.90, 0.12)
    b.add_box("Mat_Gold_Gilt", cx, cy, z_ridge + 2.9, 0.90, 0.10, 0.12)


# ---------------------------------------------------------------------------
# Part 1D: Interior Checkerboard Floor, Choir Stalls, Screen, High Altar & Golden Cross
# ---------------------------------------------------------------------------

def build_choir_interior_furnishings(b):
    """Build marble checkerboard floor, dark oak choir stalls, carved screen, altar & golden cross."""
    # 1. Black & White Marble Checkerboard Floor (Z = 0.0 m)
    tile = 1.5
    # Straight choir area: X in [7.0, 31.0], Y in [-22.0, 22.0]
    nx = int(round((31.0 - 7.0) / tile))
    ny = int(round(44.0 / tile))
    dx = (31.0 - 7.0) / nx
    dy = 44.0 / ny
    for ix in range(nx):
        xa = 7.0 + ix * dx
        xb = xa + dx
        for iy in range(ny):
            ya = -22.0 + iy * dy
            yb = ya + dy
            mat = "Mat_Marble_White" if (ix + iy) % 2 == 0 else "Mat_Marble_Black"
            b.add_quad(mat, Vector((xa, ya, 0.0)), Vector((xb, ya, 0.0)),
                       Vector((xb, yb, 0.0)), Vector((xa, yb, 0.0)), smooth=False)

    # Semicircular apse/chevet checkerboard floor (center (31.0, 0.0), X >= 31.0, R <= 23.2)
    cx, cy = 31.0, 0.0
    r_max = 23.2
    nx_a = int(math.ceil(r_max / tile))
    ny_a = int(math.ceil(2.0 * r_max / tile))
    for ix in range(nx_a):
        xa = cx + ix * tile
        xb = xa + tile
        xc = 0.5 * (xa + xb)
        for iy in range(ny_a):
            ya = -r_max + iy * tile
            yb = ya + tile
            yc = 0.5 * (ya + yb)
            if math.hypot(xc - cx, yc - cy) <= r_max - 0.35:
                mat = "Mat_Marble_White" if (ix + iy) % 2 == 0 else "Mat_Marble_Black"
                b.add_quad(mat, Vector((xa, ya, 0.0)), Vector((xb, ya, 0.0)),
                           Vector((xb, yb, 0.0)), Vector((xa, yb, 0.0)), smooth=False)

    # 2. Dark Oak Choir Stalls (X in [9.0, 26.5]) & Carved Stone Choir Screen (Y = +/-6.1)
    x_s0, x_s1 = 9.0, 26.5
    stall_len = x_s1 - x_s0
    stall_xm = 0.5 * (x_s0 + x_s1)
    n_seats = 22
    seat_w = stall_len / n_seats

    for side in (-1, 1):
        # Stepped oak floor platform under stalls
        b.add_box("Mat_Oak_Dark", stall_xm, side * 5.25, 0.14, stall_len, 1.90, 0.28)
        # Lower subsellia (front prayer desk + bench)
        b.add_box("Mat_Oak_Dark", stall_xm, side * 4.45, 0.58, stall_len, 0.36, 0.88)
        b.add_box("Mat_Oak_Dark", stall_xm, side * 4.90, 0.44, stall_len, 0.42, 0.14)
        # Upper choir stalls bench & armrests
        b.add_box("Mat_Oak_Dark", stall_xm, side * 5.45, 0.62, stall_len, 0.55, 0.20)
        # High paneled oak wainscoting back
        b.add_box("Mat_Oak_Dark", stall_xm, side * 5.82, 2.05, stall_len, 0.16, 3.60)
        # Overhanging Gothic oak canopy & cornice
        b.add_box("Mat_Oak_Dark", stall_xm, side * 5.45, 3.92, stall_len + 0.15, 0.92, 0.24)
        # Individual stall dividers & vertical canopy ribs
        for k in range(n_seats + 1):
            xk = x_s0 + k * seat_w
            b.add_box("Mat_Oak_Dark", xk, side * 5.42, 0.92, 0.08, 0.62, 0.72)
            b.add_box("Mat_Oak_Dark", xk, side * 5.74, 2.35, 0.09, 0.14, 3.00)
            # Small Gothic oak pinnacle along canopy crest
            b.add_prism("Mat_Oak_Dark", xk, side * 5.05, 4.04, 4.65, 0.09, 0.0, segs=4, smooth=False)

        # Carved Stone Choir Screen (Cloture du Choeur) behind stalls at Y = +/-6.15
        b.add_box("Mat_Limestone_Main", stall_xm, side * 6.15, 1.55, stall_len + 0.6, 0.38, 3.10)
        b.add_box("Mat_Limestone_Trim", stall_xm, side * 6.15, 3.18, stall_len + 0.7, 0.52, 0.24)
        # Sculpted relief niches along outer ambulatory side of the screen
        n_niches = 12
        nw = stall_len / n_niches
        for k in range(n_niches + 1):
            xk = x_s0 + k * nw
            b.add_box("Mat_Limestone_Trim", xk, side * 6.36, 1.95, 0.16, 0.18, 2.20)

    # 3. Sanctuary Steps, High Altar, Pieta Pedestal & Iconic Golden Cross at (35.0, 0.0, 0.0)
    ax, ay = 35.0, 0.0
    # 4 broad polygonal marble sanctuary steps rising Z = 0.0 -> 0.80 m
    for step in range(4):
        z0 = step * 0.20
        z1 = z0 + 0.20
        r_step = 4.6 - step * 0.45
        mat_s = "Mat_Marble_White" if step % 2 == 0 else "Mat_Marble_Black"
        b.add_prism(mat_s, ax - 0.6, ay, z0, z1, r_step, r_step, segs=12, smooth=False)

    # High Altar table (west of Pieta at X = 32.8, Z = 0.80 -> 1.92)
    b.add_box("Mat_Marble_White", 32.8, 0.0, 1.32, 1.45, 3.20, 1.04)
    b.add_box("Mat_Marble_Black", 32.8, 0.0, 1.88, 1.62, 3.42, 0.12)
    b.add_box("Mat_Gold_Gilt", 32.05, 0.0, 1.32, 0.08, 2.70, 0.72)

    # Pieta Pedestal & Vow of Louis XIII marble plinth at (35.0, 0.0)
    b.add_box("Mat_Marble_Black", ax, ay, 1.15, 1.90, 2.80, 0.70)
    b.add_box("Mat_Marble_White", ax, ay, 1.95, 1.55, 2.35, 0.90)
    b.add_box("Mat_Limestone_Trim", ax, ay, 2.48, 1.72, 2.55, 0.18)
    # Stylized sculpted Pieta figure silhouette on pedestal (Z = 2.57 -> 4.35)
    b.add_prism("Mat_Marble_White", ax, ay, 2.57, 3.85, 0.62, 0.36, segs=10, smooth=True)
    b.add_prism("Mat_Marble_White", ax, ay, 3.85, 4.32, 0.24, 0.16, segs=10, smooth=True)
    b.add_box("Mat_Marble_White", ax - 0.20, ay, 3.15, 0.52, 1.35, 0.38)
    # Flanking kneeling royal statue plinths (Louis XIII & Louis XIV)
    for side in (-1, 1):
        b.add_box("Mat_Marble_White", ax - 0.55, side * 2.15, 1.45, 0.85, 0.85, 1.30)
        b.add_prism("Mat_Limestone_Trim", ax - 0.55, side * 2.15, 2.10, 3.45,
                    0.34, 0.22, segs=8, smooth=True)

    # Iconic Golden Cross (Croix de Marc Couturier) rising ~5.5 m behind the Pieta
    gx = ax + 0.95
    z_cross_base = 0.80
    cross_h = 5.50
    # Gilded stepped base
    b.add_box("Mat_Gold_Gilt", gx, ay, z_cross_base + 0.22, 0.72, 0.72, 0.44)
    # Tall vertical golden shaft (Z = 0.80 -> 6.30 m)
    b.add_box("Mat_Gold_Gilt", gx, ay, z_cross_base + cross_h * 0.5, 0.22, 0.28, cross_h)
    # Horizontal golden crossbar (at ~75% height, span 3.1 m)
    z_bar = z_cross_base + cross_h * 0.74
    b.add_box("Mat_Gold_Gilt", gx, ay, z_bar, 0.22, 3.10, 0.28)
    # Gleaming central intersection halo/bevel
    b.add_box("Mat_Gold_Gilt", gx, ay, z_bar, 0.28, 0.44, 0.44)


# ---------------------------------------------------------------------------
# Part 2A: Chevet Radial 15 m Single-Span Flying Buttresses
# ---------------------------------------------------------------------------

def add_single_span_chevet_buttress(b, cx, cy, theta_rad):
    """
    Build one iconic 15 m single-span Chevet flying buttress along radial angle theta_rad:
    - Massive stepped stone buttress pier at R = 23.0 m (2.2 x 3.5 m, Z = 0 -> 28.0 m)
    - Tall octagonal pinnacle (Z = 28.0 -> 36.5 m) + outward gargoyle spout
    - Sweeping single-span flying arch from (R=22.0, Z=22.0) to (R=6.8, Z=32.0)
    - Slender secondary lower bracing arch & openwork stone colonnettes underneath.
    """
    d = Vector((math.cos(theta_rad), math.sin(theta_rad)))

    def rad_pt(r, z):
        return Vector((cx + d.x * r, cy + d.y * r, z))

    # 1. Massive Stepped Stone Buttress Pier at R = 23.0 m (depth 3.5 m radial, width 2.2 m tang.)
    pier_steps = [
        (0.0,  11.0, 3.70, 2.40, 23.05),
        (11.0, 20.5, 3.50, 2.20, 23.00),
        (20.5, 28.0, 3.10, 1.95, 22.90),
    ]
    for (z0, z1, r_dep, t_wid, r_mid) in pier_steps:
        pm = rad_pt(r_mid, 0.5 * (z0 + z1))
        b.add_box("Mat_Limestone_Main", pm.x, pm.y, pm.z, r_dep, t_wid, z1 - z0, rot_z=theta_rad)
        # Weathered dripstone setback molding at top of each tier
        pt = rad_pt(r_mid, z1 - 0.14)
        b.add_box("Mat_Limestone_Trim", pt.x, pt.y, pt.z, r_dep + 0.26, t_wid + 0.24, 0.28, rot_z=theta_rad)

    # Tall Octagonal Pinnacle atop outer pier (Z = 28.0 -> 36.5 m)
    p_pin = rad_pt(22.90, 28.0)
    add_pinnacle(b, p_pin.x, p_pin.y, 28.0, 36.5, radius=1.02, rot_z=theta_rad)

    # Protruding Gargoyle water spout on outer face of pier (R = 24.45, Z = 27.1)
    add_gargoyle_spout(b, (cx + d.x * 24.40, cy + d.y * 24.40), (d.x, d.y), z_level=27.1, length=2.0)

    # Clerestory wall abutment pilaster at R = 6.95 m (Z = 20.0 -> 34.0)
    p_abut = rad_pt(6.95, 27.0)
    b.add_box("Mat_Limestone_Main", p_abut.x, p_abut.y, p_abut.z, 0.90, 0.95, 14.0, rot_z=theta_rad)

    # 2. Iconic 15 m Single-Span Great Flying Arch (R = 22.0, Z = 22.0 -> R = 6.8, Z = 32.0)
    r_outer, z_outer = 22.0, 22.0
    r_inner, z_inner = 6.8, 32.0
    segs = 18

    # Primary curved stone arch voussoir ring (graceful upward camber)
    arch_pts = []
    coping_pts = []
    sub_arch_pts = []
    for i in range(segs + 1):
        t = i / segs
        r = r_outer * (1.0 - t) + r_inner * t
        # Linear ramp + Gothic parabolic/circular arch camber
        z_ramp = z_outer * (1.0 - t) + z_inner * t
        camber = 2.15 * math.sin(math.pi * t) ** 0.9
        z_arch = z_ramp + camber
        arch_pts.append(rad_pt(r, z_arch))

        # Sloped rainwater coping channel along top of flyer (straight/gently curved tangent)
        z_cope = (z_outer + 2.35) * (1.0 - t) + (z_inner + 1.05) * t + 0.35 * math.sin(math.pi * t)
        coping_pts.append(rad_pt(r, max(z_cope, z_arch + 0.55)))

        # Slender secondary bracing arch underneath
        z_sub = (z_outer - 1.55) * (1.0 - t) + (z_inner - 2.30) * t + 2.45 * math.sin(math.pi * t) ** 0.92
        sub_arch_pts.append(rad_pt(r, z_sub))

    b.add_sweep_rect("Mat_Limestone_Main", arch_pts, 0.76, 0.95)
    b.add_sweep_rect("Mat_Limestone_Trim", coping_pts, 0.88, 0.32)
    b.add_sweep_rect("Mat_Limestone_Trim", sub_arch_pts, 0.46, 0.52)

    # Spandrel masonry webbing between primary arch and top coping channel
    for i in range(segs):
        p_a0, p_a1 = arch_pts[i], arch_pts[i + 1]
        p_c0, p_c1 = coping_pts[i], coping_pts[i + 1]
        n_tang = Vector((-d.y, d.x, 0.0)) * 0.28
        r0 = [p_a0 - n_tang, p_a1 - n_tang, p_c1 - n_tang, p_c0 - n_tang]
        r1 = [p_a0 + n_tang, p_a1 + n_tang, p_c1 + n_tang, p_c0 + n_tang]
        b.add_loft("Mat_Limestone_Main", [r0, r1], cap_start=True, cap_end=True, smooth=False)

    # Lightweight vertical Gothic colonnettes bracing the gap between main arch & secondary arch
    for i in range(2, segs - 1, 2):
        pa = arch_pts[i]
        ps = sub_arch_pts[i]
        if pa.z - ps.z > 0.35:
            b.add_prism("Mat_Limestone_Trim", pa.x, pa.y, ps.z, pa.z, 0.14, 0.14, segs=8, smooth=True)


def build_chevet_flying_buttresses(b):
    """Build all radial single-span flying buttresses around the Chevet (center 31.0, 0.0)."""
    cx, cy = 31.0, 0.0
    angles_deg = (-88.0, -72.0, -36.0, 0.0, 36.0, 72.0, 88.0)
    for deg in angles_deg:
        add_single_span_chevet_buttress(b, cx, cy, math.radians(deg))


# ---------------------------------------------------------------------------
# Part 2B: Choir & Nave Double-Tier Flying Buttresses + Nave Eaves Parapet
# ---------------------------------------------------------------------------

def add_double_tier_buttress(b, x, side):
    """
    Build one double-tier Gothic flying buttress at X on North (side=+1) or South (side=-1):
    - Outer stepped buttress pier at Y = side * 23.0 m (pinnacle to Z = 36.0 m + gargoyle spout)
    - Intermediate vertical pier at Y = side * 13.5 m (pinnacle to Z = 31.5 m)
    - Lower curved stone flyer hitting clerestory wall at Z = 24.5 m
    - Upper curved stone flyer hitting clerestory wall at Z = 31.8 m.
    """
    y_out = side * 23.0
    y_mid = side * 13.5
    y_wall = side * 6.8

    # 1. Outer Stepped Buttress Pier at Y = side * 23.0 m (X width ~2.0, Y depth ~3.2)
    outer_steps = [
        (0.0,  11.0, 2.25, 3.45, 23.05),
        (11.0, 20.5, 2.05, 3.20, 23.00),
        (20.5, 28.0, 1.85, 2.85, 22.90),
    ]
    for (z0, z1, sx, sy, y_abs) in outer_steps:
        b.add_box("Mat_Limestone_Main", x, side * y_abs, 0.5 * (z0 + z1), sx, sy, z1 - z0)
        b.add_box("Mat_Limestone_Trim", x, side * y_abs, z1 - 0.14, sx + 0.24, sy + 0.24, 0.28)

    # Tall Octagonal Pinnacle on outer pier (Z = 28.0 -> 36.0 m)
    add_pinnacle(b, x, side * 22.90, 28.0, 36.0, radius=0.94, rot_z=0.0)

    # Outward Gargoyle water spout at Z = 26.8 m
    add_gargoyle_spout(b, (x, side * 24.30), (0.0, float(side)), z_level=26.8, length=1.90)

    # 2. Intermediate Transition Pier at Y = side * 13.5 m (Z = 10.5 -> 27.5 m + pinnacle to 31.5 m)
    b.add_box("Mat_Limestone_Main", x, y_mid, 19.0, 1.25, 1.65, 17.0)
    b.add_box("Mat_Limestone_Trim", x, y_mid, 19.4, 1.45, 1.85, 0.26)
    b.add_box("Mat_Limestone_Trim", x, y_mid, 27.4, 1.45, 1.85, 0.28)
    add_pinnacle(b, x, y_mid, 27.5, 31.5, radius=0.62, rot_z=math.pi / 8.0)

    # Clerestory wall abutment pilaster at Y = side * 6.95
    b.add_box("Mat_Limestone_Main", x, side * 6.95, 27.2, 0.90, 0.78, 13.6)

    # 3. Helper for a two-bay curved flyer (outer -> mid -> clerestory wall)
    def add_flyer_tier(z_outer, z_mid, z_wall, arch_h, cope_off, add_colonnettes=False):
        spans = [
            (side * 21.9, z_outer, side * 14.2, z_mid,   1.35),
            (side * 12.8, z_mid + 0.4, y_wall,  z_wall,  1.05),
        ]
        for (ya, za, yb, zb, camber) in spans:
            segs = 10
            arch_pts = []
            cope_pts = []
            for i in range(segs + 1):
                t = i / segs
                yy = ya * (1.0 - t) + yb * t
                zz = za * (1.0 - t) + zb * t + camber * math.sin(math.pi * t) ** 0.9
                arch_pts.append(Vector((x, yy, zz)))
                zc = (za + cope_off) * (1.0 - t) + (zb + 0.65) * t + 0.22 * math.sin(math.pi * t)
                cope_pts.append(Vector((x, yy, max(zc, zz + 0.42))))

            b.add_sweep_rect("Mat_Limestone_Main", arch_pts, 0.68, arch_h)
            b.add_sweep_rect("Mat_Limestone_Trim", cope_pts, 0.80, 0.26)

            # Spandrel infill between arch and coping channel
            for i in range(segs):
                a0, a1 = arch_pts[i], arch_pts[i + 1]
                c0, c1 = cope_pts[i], cope_pts[i + 1]
                dx_off = Vector((0.24, 0.0, 0.0))
                r0 = [a0 - dx_off, a1 - dx_off, c1 - dx_off, c0 - dx_off]
                r1 = [a0 + dx_off, a1 + dx_off, c1 + dx_off, c0 + dx_off]
                b.add_loft("Mat_Limestone_Main", [r0, r1], cap_start=True, cap_end=True, smooth=False)

            if add_colonnettes:
                for i in (3, 5, 7):
                    pa = arch_pts[i]
                    b.add_prism("Mat_Limestone_Trim", x, pa.y, pa.z - 2.2, pa.z - 0.2,
                                0.12, 0.12, segs=8, smooth=True)

    # Lower flyer hitting clerestory at Z = 24.5 m
    add_flyer_tier(z_outer=17.4, z_mid=21.6, z_wall=24.5, arch_h=0.78, cope_off=1.45,
                   add_colonnettes=False)
    # Upper flyer hitting clerestory at Z = 31.8 m
    add_flyer_tier(z_outer=23.8, z_mid=28.2, z_wall=31.8, arch_h=0.84, cope_off=1.55,
                   add_colonnettes=True)


def build_choir_and_nave_buttresses(b):
    """Build all double-tier flying buttresses for Choir & Nave + Nave eaves parapet."""
    choir_xs = (13.0, 19.0, 25.0, 31.0)
    nave_xs = (-13.0, -19.0, -25.0, -31.0, -37.0, -43.0, -49.0)

    for x in choir_xs + nave_xs:
        for side in (-1, 1):
            add_double_tier_buttress(b, x, side)

    # Continuous openwork eaves parapet along Nave north & south sides (X = -49 -> -7)
    nave_parapet_xs = (-49.0, -43.0, -37.0, -31.0, -25.0, -19.0, -13.0, -7.0)
    for i in range(len(nave_parapet_xs) - 1):
        x0, x1 = nave_parapet_xs[i], nave_parapet_xs[i + 1]
        for side in (-1, 1):
            add_eaves_parapet_segment(b, (x0, side * 6.72), (x1, side * 6.72),
                                      z_base=33.8, height=1.55)


# ---------------------------------------------------------------------------
# Public Module Entry Point
# ---------------------------------------------------------------------------

def build_choir_apse_buttresses(get_mat, collection):
    """
    Build Notre-Dame Module 4:
    Choir, Semicircular Apse/Chevet, Double Ambulatory, Radiating Chapels,
    Choir Furnishings, Lead Roof, and Full-Cathedral Flying Buttresses System.

    Args:
        get_mat: Callable(mat_name: str) -> bpy.types.Material
        collection: bpy.types.Collection to link created material-batched objects into.

    Returns:
        list[bpy.types.Object]: Created Blender mesh objects grouped by material.
    """
    builder = CathedralMeshBuilder()

    # Part 1: Choir straight section, Semicircular Apse/Chevet, Roof & Interior
    build_choir_straight(builder)
    build_apse_chevet(builder)
    build_choir_apse_roof(builder)
    build_choir_interior_furnishings(builder)

    # Part 2: Full-Cathedral Flying Buttresses (Chevet radial + Choir & Nave double-tier)
    build_chevet_flying_buttresses(builder)
    build_choir_and_nave_buttresses(builder)

    return builder.finalize_to_collection(get_mat, collection, name_prefix="ND_ChoirApseButtresses")


# ---------------------------------------------------------------------------
# Optional Standalone Execution Test Harness (for direct Blender Run Script)
# ---------------------------------------------------------------------------

if __name__ == "__main__":
    def _fallback_get_mat(name):
        mat = bpy.data.materials.get(name)
        if mat is None:
            mat = bpy.data.materials.new(name=name)
            mat.use_nodes = True
            bsdf = mat.node_tree.nodes.get("Principled BSDF")
            if bsdf is not None:
                palette = {
                    "Mat_Limestone_Main":          (0.76, 0.72, 0.64, 1.0),
                    "Mat_Limestone_Trim":          (0.84, 0.80, 0.72, 1.0),
                    "Mat_Limestone_Dark":          (0.46, 0.44, 0.40, 1.0),
                    "Mat_Lead_Roof":               (0.24, 0.27, 0.30, 1.0),
                    "Mat_Gold_Gilt":               (0.95, 0.76, 0.22, 1.0),
                    "Mat_Oak_Dark":                (0.16, 0.09, 0.05, 1.0),
                    "Mat_Marble_White":            (0.92, 0.91, 0.88, 1.0),
                    "Mat_Marble_Black":            (0.08, 0.08, 0.09, 1.0),
                    "Mat_StainedGlass_Clerestory": (0.14, 0.22, 0.58, 1.0),
                }
                bsdf.inputs["Base Color"].default_value = palette.get(name, (0.7, 0.7, 0.7, 1.0))
                if name == "Mat_Gold_Gilt":
                    bsdf.inputs["Metallic"].default_value = 1.0
                    bsdf.inputs["Roughness"].default_value = 0.22
                elif name == "Mat_Lead_Roof":
                    bsdf.inputs["Metallic"].default_value = 0.75
                    bsdf.inputs["Roughness"].default_value = 0.45
        return mat

    col_name = "NotreDame_Module4_ChoirApseButtresses"
    col = bpy.data.collections.get(col_name)
    if col is None:
        col = bpy.data.collections.new(col_name)
        bpy.context.scene.collection.children.link(col)
    build_choir_apse_buttresses(_fallback_get_mat, col)
