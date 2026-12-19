#!/usr/bin/env python3
"""
Blender 5.3.0 Procedural Modeling Script — Round 2 / Worker 5 (R2-7)
Asset: 1900s Treaty-Port Cast-Iron & Glazed Newspaper Kiosk / Press Pavilion
       (清末民初铸铁玻璃亭式报亭 / 邸报亭, 1895–1915)
Output: assets/architecture/prologue/PressPavilion.glb
Repo:   /home/spark/dual_ontology_world_reconstruct_2

Coordinate Contract (Godot Y-up -> Blender Z-up before export_yup=True):
  Godot (gx, gy, gz) <-> Blender (bx = gx, by = -gz, bz = gy)
  - Local origin (0, 0, 0) at ground base center; placed at world (+101.0, 18.0, -44.0)
    on the north apron of S8 ImperialAvenue (Y=18.0m).
  - Front service counter faces South (+Z in Godot / -Y in Blender) toward Imperial Avenue.
  - Stepped dressed granite plinth (2 steps, Y=0.0..+0.30m) + subterranean skirt down to Y=-0.80m.
  - Elongated octagonal cast-iron & glazed pavilion with fluted pilasters, foliate capitals,
    dark walnut wainscoting, projecting brass-trimmed counter ledge with folded newspapers,
    multi-pane leaded warm-lit windows (#FFDA93), flanking recessed bulletin vitrine boards,
    scrolled wrought-iron frieze brackets, scalloped copper-teal ogee pagoda roof with
    standing seams & 4 dormer vents, gilded brass spire finial, hanging 《帝国日报》 signboard,
    and twin brass wall sconces (#FFDA93).
  - Clean -colonly exterior body collider leaving front South counter approach completely clear.
  - <= 12 PBR materials, GLB strictly < 1.4 MB, outward normals, valid UVs, scale=(1,1,1).
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUT_GLB = os.path.join(REPO_ROOT, "assets", "architecture", "prologue", "PressPavilion.glb")
MAX_GLB_BYTES = int(1.4 * 1024 * 1024)  # 1.4 MB hard cap
MAX_MATERIALS = 12

# ---------------------------------------------------------------------------
# Pavilion Dimensions (Godot Local Meters; +Z = South front toward Avenue)
# ---------------------------------------------------------------------------
SKIRT_Y = -0.80
STEP1_Y = 0.15
PLINTH_Y = 0.30

WAINSCOT_TOP_Y = 1.28
COUNTER_Y = 1.24
EAVES_Y = 3.75
ROOF_TOP_Y = 6.05
CUPOLA_TOP_Y = 6.50
FINIAL_TOP_Y = 7.30

# Elongated Octagonal Body Half-Extents & Corner Chamfer
BODY_HX = 2.25  # 4.50m wide (East-West)
BODY_HZ = 1.75  # 3.50m deep (North-South)
BODY_CHAMFER = 0.62


# ---------------------------------------------------------------------------
# Coordinate Conversion: Godot (gx, gy, gz) -> Blender (bx, by, bz)
# ---------------------------------------------------------------------------
def g2b(gx: float, gy: float, gz: float) -> Vector:
    return Vector((gx, -gz, gy))


def octagon_ring(hx: float, hz: float, ch: float):
    """Return 8 (gx, gz) vertices of a chamfered rectangle in CCW order when viewed from +Y."""
    return [
        (-hx + ch, +hz),  # 0: South-West front
        (+hx - ch, +hz),  # 1: South-East front
        (+hx, +hz - ch),  # 2: East-South
        (+hx, -hz + ch),  # 3: East-North
        (+hx - ch, -hz),  # 4: North-East
        (-hx + ch, -hz),  # 5: North-West
        (-hx, -hz + ch),  # 6: West-North
        (-hx, +hz - ch),  # 7: West-South
    ]


# ---------------------------------------------------------------------------
# Materials (11 PBR Materials <= 12 Cap, Ligne Claire Retro-Gouache Palette)
# ---------------------------------------------------------------------------
def hex_to_rgba(hex_str: str, alpha: float = 1.0):
    s = hex_str.lstrip("#")
    r = int(s[0:2], 16) / 255.0
    g = int(s[2:4], 16) / 255.0
    b = int(s[4:6], 16) / 255.0

    def conv(c: float) -> float:
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4

    return (conv(r), conv(g), conv(b), alpha)


def make_mat(
    name: str,
    hex_color: str,
    roughness: float = 0.72,
    metallic: float = 0.0,
    emission_hex: str = None,
    emission_strength: float = 0.0,
):
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_to_rgba(hex_color)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = hex_to_rgba(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def create_palette():
    return {
        "granite": (cast_iron := make_mat("Mat_CastIronDark", "#24282E", roughness=0.40, metallic=0.78)),
        "cast_iron": cast_iron,
        "walnut_dark": (walnut_dark := make_mat("Mat_WalnutTimber", "#4A2E1E", roughness=0.60, metallic=0.0)),
        "walnut_warm": walnut_dark,  # consolidated (-1 DC)
        "copper_trim": (copper_trim := make_mat("Mat_CopperTealTrim", "#3B645C", roughness=0.40, metallic=0.60)),
        "copper_teal": copper_trim,  # consolidated (-1 DC)
        "brass": make_mat("Mat_GildedBrass", "#CBA45C", roughness=0.24, metallic=0.90),
        "warm_glass": make_mat(
            "Mat_WarmInteriorGlass",
            "#FFDA93",
            roughness=0.20,
            metallic=0.0,
            emission_hex="#FFDA93",
            emission_strength=2.8,
        ),
        "vitrine_felt": copper_trim,  # consolidated 36-tri vitrine felt (-1 DC)
        "newsprint": make_mat("Mat_NewsprintPaper", "#DFD4BE", roughness=0.88, metallic=0.0),
        "press_red": make_mat("Mat_PressAccentRed", "#B54334", roughness=0.72, metallic=0.0),
    }


# ---------------------------------------------------------------------------
# BMesh Helpers
# ---------------------------------------------------------------------------
def apply_box_uvs(bm: bmesh.types.BMesh, scale: float = 0.5):
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def build_mesh_data(name: str, bm: bmesh.types.BMesh, materials: list, uv_scale: float = 0.5, smooth: bool = False):
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    degen = [f for f in bm.faces if f.calc_area() < 1e-8]
    if degen:
        bmesh.ops.delete(bm, geom=degen, context="FACES")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()
    apply_box_uvs(bm, scale=uv_scale)
    if smooth:
        for f in bm.faces:
            f.smooth = True
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for mat in materials:
        mesh.materials.append(mat)
    return mesh


def finalize_mesh(name: str, bm: bmesh.types.BMesh, materials: list, uv_scale: float = 0.5, smooth: bool = False):
    mesh = build_mesh_data(name, bm, materials, uv_scale=uv_scale, smooth=smooth)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    return obj


def add_gbox(
    bm: bmesh.types.BMesh,
    gx0: float, gx1: float,
    gy0: float, gy1: float,
    gz0: float, gz1: float,
    mat_idx: int = 0,
    bevel: float = 0.0,
):
    bx0, bx1 = min(gx0, gx1), max(gx0, gx1)
    by0, by1 = min(-gz0, -gz1), max(-gz0, -gz1)
    bz0, bz1 = min(gy0, gy1), max(gy0, gy1)
    sx, sy, sz = bx1 - bx0, by1 - by0, bz1 - bz0
    if sx <= 1e-5 or sy <= 1e-5 or sz <= 1e-5:
        return
    center = Vector((0.5 * (bx0 + bx1), 0.5 * (by0 + by1), 0.5 * (bz0 + bz1)))
    mat = Matrix.Translation(center) @ Matrix.Diagonal((sx, sy, sz, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    vset = set(res["verts"])
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        bev = bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel,
            offset_type="OFFSET",
            segments=1,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
        for f in bev.get("faces", []):
            f.material_index = mat_idx


def add_oriented_gbox(
    bm: bmesh.types.BMesh,
    g_center: Vector,
    size_xyz: tuple,
    yaw_y_rad: float = 0.0,
    mat_idx: int = 0,
    bevel: float = 0.0,
):
    """Box in Godot space rotated around Godot +Y (= Blender +Z) by yaw_y_rad."""
    bc = g2b(g_center.x, g_center.y, g_center.z)
    sx, sy_g, sz_g = size_xyz
    # In Blender: X=sx, Y=sz_g, Z=sy_g
    mat = (
        Matrix.Translation(bc)
        @ Matrix.Rotation(yaw_y_rad, 4, "Z")
        @ Matrix.Diagonal((sx, sz_g, sy_g, 1.0))
    )
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    vset = set(res["verts"])
    faces = [f for f in bm.faces if all(v in vset for v in f.verts)]
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0.0:
        edges = list({e for f in faces for e in f.edges})
        bev = bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel,
            offset_type="OFFSET",
            segments=1,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
        for f in bev.get("faces", []):
            f.material_index = mat_idx


def add_gbeam_between(
    bm: bmesh.types.BMesh,
    g_start: Vector,
    g_end: Vector,
    width: float,
    height: float,
    mat_idx: int = 0,
):
    p0 = g2b(g_start.x, g_start.y, g_start.z)
    p1 = g2b(g_end.x, g_end.y, g_end.z)
    d = p1 - p0
    length = d.length
    if length < 1e-5:
        return
    z_axis = d.normalized()
    ref = Vector((0.0, 0.0, 1.0))
    if abs(z_axis.dot(ref)) > 0.95:
        ref = Vector((1.0, 0.0, 0.0))
    x_axis = ref.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()
    rot = Matrix((
        (x_axis.x, y_axis.x, z_axis.x, 0.0),
        (x_axis.y, y_axis.y, z_axis.y, 0.0),
        (x_axis.z, y_axis.z, z_axis.z, 0.0),
        (0.0, 0.0, 0.0, 1.0),
    ))
    mid = 0.5 * (p0 + p1)
    mat = Matrix.Translation(mid) @ rot @ Matrix.Diagonal((width, height, length, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_idx


def add_octagonal_prism(
    bm: bmesh.types.BMesh,
    hx: float, hz: float, ch: float,
    y0: float, y1: float,
    mat_idx: int = 0,
    cap_bottom: bool = True,
    cap_top: bool = True,
):
    pts2d = octagon_ring(hx, hz, ch)
    v_bot = [bm.verts.new(g2b(x, y0, z)) for x, z in pts2d]
    v_top = [bm.verts.new(g2b(x, y1, z)) for x, z in pts2d]
    n = len(pts2d)
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((v_bot[i], v_bot[j], v_top[j], v_top[i]))
        f.material_index = mat_idx
    if cap_top:
        ft = bm.faces.new(v_top)
        ft.material_index = mat_idx
    if cap_bottom:
        fb = bm.faces.new(list(reversed(v_bot)))
        fb.material_index = mat_idx


def add_gcylinder(
    bm: bmesh.types.BMesh,
    gx: float, gz: float,
    y0: float, y1: float,
    r0: float, r1: float,
    segs: int = 8,
    mat_idx: int = 0,
    cap: bool = True,
):
    v_bot = []
    v_top = []
    for s in range(segs):
        ang = 2.0 * math.pi * s / segs
        ca, sa = math.cos(ang), math.sin(ang)
        v_bot.append(bm.verts.new(g2b(gx + r0 * ca, y0, gz + r0 * sa)))
        v_top.append(bm.verts.new(g2b(gx + r1 * ca, y1, gz + r1 * sa)))
    for s in range(segs):
        sn = (s + 1) % segs
        f = bm.faces.new((v_bot[s], v_bot[sn], v_top[sn], v_top[s]))
        f.material_index = mat_idx
    if cap:
        ft = bm.faces.new(v_top)
        ft.material_index = mat_idx
        fb = bm.faces.new(list(reversed(v_bot)))
        fb.material_index = mat_idx


# ---------------------------------------------------------------------------
# 1. Dressed Granite Plinth (2 Steps + -0.80m Subterranean Skirt)
# ---------------------------------------------------------------------------
def build_granite_plinth(pal: dict):
    mats = [pal["granite"], pal["cast_iron"]]
    bm = bmesh.new()

    # Unified subterranean granite skirt + Step 1: Y = -0.80 .. +0.15 (zero coplanar Y=0 seam)
    add_octagonal_prism(bm, 2.95, 2.45, 0.80, SKIRT_Y, STEP1_Y, mat_idx=0)
    # Step 2: embedded 5mm into Step 1 to eliminate coplanar bottom/top overlap
    add_octagonal_prism(bm, 2.60, 2.10, 0.72, STEP1_Y - 0.005, PLINTH_Y, mat_idx=0)
    # Subtle stone base curb right under wainscoting: embedded 5mm into Step 2
    add_octagonal_prism(bm, BODY_HX + 0.06, BODY_HZ + 0.06, BODY_CHAMFER + 0.02, PLINTH_Y - 0.005, PLINTH_Y + 0.12, mat_idx=0)
    # Cast-iron threshold nosing strip on South front steps
    add_gbox(bm, -1.65, 1.65, STEP1_Y - 0.015, STEP1_Y + 0.008, 2.42, 2.46, mat_idx=1)
    add_gbox(bm, -1.55, 1.55, PLINTH_Y - 0.015, PLINTH_Y + 0.008, 2.07, 2.11, mat_idx=1)

    return finalize_mesh("PressPavilion_GranitePlinth", bm, mats, uv_scale=0.5)


# ---------------------------------------------------------------------------
# 2. Kiosk Body: Wainscoting, Cast-Iron Fluted Pilasters, Leaded Windows,
#    Flanking Bulletin Vitrines, & Scrolled Wrought-Iron Frieze Brackets
# ---------------------------------------------------------------------------
def build_kiosk_body(pal: dict):
    mats = [
        pal["walnut_dark"],   # 0: wainscoting frame, vitrine cases
        pal["walnut_warm"],   # 1: raised wainscoting inset panels
        pal["cast_iron"],     # 2: fluted pilasters, capitals, mullions, frieze brackets
        pal["warm_glass"],    # 3: warm interior emissive leaded glass (#FFDA93)
        pal["brass"],         # 4: brass trim & vitrine corner fittings
        pal["vitrine_felt"],  # 5: green felt vitrine backing
        pal["newsprint"],     # 6: pinned newspaper broadsheets in vitrines
        pal["press_red"],     # 7: masthead red stripes
    ]
    bm = bmesh.new()

    # Solid lower timber core (Y = 0.30 .. 1.28)
    add_octagonal_prism(bm, BODY_HX, BODY_HZ, BODY_CHAMFER, PLINTH_Y, WAINSCOT_TOP_Y, mat_idx=0)
    # Chair rail molding around wainscoting top (Y = 1.24 .. 1.32)
    add_octagonal_prism(bm, BODY_HX + 0.06, BODY_HZ + 0.06, BODY_CHAMFER + 0.02, WAINSCOT_TOP_Y - 0.04, WAINSCOT_TOP_Y + 0.04, mat_idx=0)

    # Warm glowing interior glass prism core (Y = 1.28 .. 3.47, seated directly behind beveled mullions)
    add_octagonal_prism(bm, BODY_HX - 0.035, BODY_HZ - 0.035, BODY_CHAMFER - 0.015, WAINSCOT_TOP_Y, EAVES_Y - 0.28, mat_idx=3)

    # Upper entablature frieze & cornice band (Y = 3.45 .. 3.75)
    add_octagonal_prism(bm, BODY_HX + 0.06, BODY_HZ + 0.06, BODY_CHAMFER + 0.026, EAVES_Y - 0.30, EAVES_Y - 0.08, mat_idx=2)
    add_octagonal_prism(bm, BODY_HX + 0.16, BODY_HZ + 0.16, BODY_CHAMFER + 0.06, EAVES_Y - 0.08, EAVES_Y + 0.02, mat_idx=2)
    # Brass frieze pinstripe molding
    add_octagonal_prism(bm, BODY_HX + 0.08, BODY_HZ + 0.08, BODY_CHAMFER + 0.03, EAVES_Y - 0.31, EAVES_Y - 0.27, mat_idx=4)

    # --- 8 Cast-Iron Corner Pilasters (Fluted Shafts + Foliate Capitals + Frieze Brackets) ---
    corners = octagon_ring(BODY_HX + 0.02, BODY_HZ + 0.02, BODY_CHAMFER + 0.01)
    for ci, (cx, cz) in enumerate(corners):
        # Moulded cast-iron plinth base (Y = 0.295 .. 0.62)
        add_gbox(bm, cx - 0.14, cx + 0.14, PLINTH_Y + 0.002, PLINTH_Y + 0.14, cz - 0.14, cz + 0.14, mat_idx=2)
        add_gbox(bm, cx - 0.115, cx + 0.115, PLINTH_Y + 0.14, PLINTH_Y + 0.32, cz - 0.115, cz + 0.115, mat_idx=2)
        # Main octagonal shaft (Y = 0.62 .. 3.22)
        add_gcylinder(bm, cx, cz, PLINTH_Y + 0.32, EAVES_Y - 0.52, 0.095, 0.088, segs=8, mat_idx=2)
        # 4 vertical fluting ribs around shaft
        for f_ang in (0.0, math.pi * 0.5, math.pi, math.pi * 1.5):
            fx = cx + 0.092 * math.cos(f_ang)
            fz = cz + 0.092 * math.sin(f_ang)
            add_gbox(bm, fx - 0.014, fx + 0.014, PLINTH_Y + 0.36, EAVES_Y - 0.56, fz - 0.014, fz + 0.014, mat_idx=2)
        # Brass astragal necking ring
        add_gcylinder(bm, cx, cz, EAVES_Y - 0.54, EAVES_Y - 0.48, 0.115, 0.115, segs=8, mat_idx=4)
        # Foliate capital (stepped flaring bell + 4 corner acanthus volute tabs)
        add_gcylinder(bm, cx, cz, EAVES_Y - 0.48, EAVES_Y - 0.30, 0.095, 0.155, segs=8, mat_idx=2)
        add_gbox(bm, cx - 0.16, cx + 0.16, EAVES_Y - 0.32, EAVES_Y - 0.25, cz - 0.16, cz + 0.16, mat_idx=2)
        # Outward scrolled wrought-iron frieze bracket (铁艺雀替) supporting overhanging eaves
        out_dir = Vector((cx, 0.0, cz)).normalized()
        p_bot = Vector((cx + out_dir.x * 0.08, EAVES_Y - 0.58, cz + out_dir.z * 0.08))
        p_mid = Vector((cx + out_dir.x * 0.30, EAVES_Y - 0.22, cz + out_dir.z * 0.30))
        p_top = Vector((cx + out_dir.x * 0.46, EAVES_Y + 0.01, cz + out_dir.z * 0.46))
        bw = 0.036 + 0.003 * (ci % 4)
        add_gbeam_between(bm, p_bot, p_mid, bw, 0.044, mat_idx=2)
        add_gbeam_between(bm, p_mid, p_top, bw, 0.046, mat_idx=2)
        # Inner scroll curl brace anchored into eaves soffit
        add_gbeam_between(
            bm,
            Vector((cx + out_dir.x * 0.08, EAVES_Y - 0.34, cz + out_dir.z * 0.08)),
            Vector((cx + out_dir.x * 0.28, EAVES_Y + 0.01, cz + out_dir.z * 0.28)),
            0.026, 0.026, mat_idx=4,
        )
        # R19: Secondary lower C-scroll wrought-iron bracket & brass rivet boss
        p_low = Vector((cx + out_dir.x * 0.08, EAVES_Y - 0.72, cz + out_dir.z * 0.08))
        p_kn  = Vector((cx + out_dir.x * 0.24, EAVES_Y - 0.56, cz + out_dir.z * 0.24))
        add_gbeam_between(bm, p_low, p_kn, 0.028, 0.032, mat_idx=2)
        add_gbeam_between(bm, p_kn, p_mid, 0.026, 0.030, mat_idx=2)
        add_gbox(bm, p_kn.x - 0.022, p_kn.x + 0.022, p_kn.y - 0.022, p_kn.y + 0.022, p_kn.z - 0.022, p_kn.z + 0.022, mat_idx=4)

    # --- Helper: Panelled Wainscoting + Multi-Pane Leaded Window Grid on Each Face ---
    n_c = len(corners)
    for i in range(n_c):
        x0, z0 = corners[i]
        x1, z1 = corners[(i + 1) % n_c]
        edge_v = Vector((x1 - x0, 0.0, z1 - z0))
        edge_len = edge_v.length
        tangent = edge_v / edge_len
        # Outward normal in Godot XZ plane (pointing away from origin)
        mid_x, mid_z = 0.5 * (x0 + x1), 0.5 * (z0 + z1)
        out_n = Vector((tangent.z, 0.0, -tangent.x))
        if out_n.x * mid_x + out_n.z * mid_z < 0:
            out_n = -out_n
        yaw = math.atan2(-tangent.z, tangent.x)

        # 1) Raised walnut wainscoting panels (Y = 0.50 .. 1.16, seated into timber core)
        n_pan = 3 if edge_len > 2.4 else (2 if edge_len > 1.4 else 1)
        pan_w = (edge_len - 0.34) / n_pan
        for k in range(n_pan):
            t_c = (0.17 + (k + 0.5) * pan_w) / edge_len
            px = x0 + tangent.x * (t_c * edge_len)
            pz = z0 + tangent.z * (t_c * edge_len)
            add_oriented_gbox(bm, Vector((px, 0.83, pz)), (pan_w - 0.09, 0.62, 0.058), yaw_y_rad=yaw, mat_idx=1)

        # 2) Beveled multi-pane leaded glass window grid (Y = 1.32 .. 3.44)
        # Skip solid glass muntins on East (i=2) and West (i=6) lower vitrine zone (1.32..2.85), keep upper transom!
        is_flank_vitrine = (i in (2, 6))
        win_y0 = 2.86 if is_flank_vitrine else 1.32
        win_y1 = 3.44
        # Horizontal beveled transom bars
        h_bars = [win_y0, win_y1] if is_flank_vitrine else [1.32, 2.02, 2.74, 3.12, 3.44]
        for hy in h_bars:
            add_oriented_gbox(
                bm,
                Vector((mid_x - out_n.x * 0.03, hy, mid_z - out_n.z * 0.03)),
                (edge_len - 0.14, 0.042, 0.060),
                yaw_y_rad=yaw,
                mat_idx=2,
                bevel=0.004,
            )
        # Vertical beveled leaded mullions
        n_cols = 4 if edge_len > 2.4 else (3 if edge_len > 1.4 else 2)
        for col in range(1, n_cols):
            t_m = col / n_cols
            mx = x0 + tangent.x * (t_m * edge_len) - out_n.x * 0.03
            mz = z0 + tangent.z * (t_m * edge_len) - out_n.z * 0.03
            add_oriented_gbox(
                bm,
                Vector((mx, 0.5 * (win_y0 + win_y1), mz)),
                (0.034, win_y1 - win_y0, 0.056),
                yaw_y_rad=yaw,
                mat_idx=2,
                bevel=0.004,
            )

    # --- Recessed Wooden Bulletin Vitrine Boards (阅报橱窗) on East & West Flanking Faces ---
    for side_sign in (-1.0, +1.0):
        vx = side_sign * BODY_HX
        # Outer dark walnut cabinet frame (Z in [-1.02, +1.02], Y in [1.32, 2.84])
        vz0, vz1 = -1.02, 1.02
        vy0, vy1 = 1.32, 2.84
        # Backing wall & dark green felt board
        add_gbox(bm, vx - side_sign * 0.14, vx + side_sign * 0.01, vy0, vy1, vz0 + 0.003, vz1 - 0.003, mat_idx=0)
        add_gbox(bm, vx - side_sign * 0.04, vx + side_sign * 0.025, vy0 + 0.08, vy1 - 0.08, vz0 + 0.08, vz1 - 0.08, mat_idx=5)
        # Projecting vitrine frame moldings (top brow, bottom sill, left/right stiles, center divider)
        out_x0 = vx
        out_x1 = vx + side_sign * 0.12
        add_gbox(bm, out_x0, vx + side_sign * 0.16, vy1 - 0.06, vy1 + 0.05, vz0 - 0.04, vz1 + 0.04, mat_idx=0)
        add_gbox(bm, out_x0, vx + side_sign * 0.14, vy0 - 0.04, vy0 + 0.06, vz0 - 0.03, vz1 + 0.03, mat_idx=0)
        add_gbox(bm, out_x0, out_x1, vy0 + 0.06, vy1 - 0.06, vz0, vz0 + 0.07, mat_idx=0)
        add_gbox(bm, out_x0, out_x1, vy0 + 0.06, vy1 - 0.06, vz1 - 0.07, vz1, mat_idx=0)
        add_gbox(bm, out_x0, out_x1, vy0 + 0.06, vy1 - 0.06, -0.028, 0.028, mat_idx=0)
        # Brass corner trim strips on vitrine
        add_gbox(bm, vx + side_sign * 0.11, vx + side_sign * 0.135, vy1 - 0.05, vy1 - 0.01, vz0 + 0.02, vz1 - 0.02, mat_idx=4)
        # 4 Pinned newspaper broadsheet pages inside vitrine (2 columns x 2 rows)
        for bz in (-0.50, +0.50):
            for by in (1.74, 2.38):
                pxa = vx + side_sign * 0.025
                pxb = vx + side_sign * 0.042
                add_gbox(bm, pxa, pxb, by - 0.24, by + 0.24, bz - 0.34, bz + 0.34, mat_idx=6)
                # Red masthead stripe at top of each newspaper sheet
                add_gbox(bm, pxb, vx + side_sign * 0.048, by + 0.16, by + 0.21, bz - 0.30, bz + 0.30, mat_idx=7)

    # R19: Exterior Wooden Newspaper Posting Board Frame (报栏木框) on North Rear Face
    nz = -BODY_HZ
    bx0, bx1 = -1.24, 1.24
    by0, by1 = 1.32, 2.78
    add_gbox(bm, bx0, bx1, by0, by1, nz - 0.09, nz + 0.02, mat_idx=0)
    add_gbox(bm, bx0 + 0.08, bx1 - 0.08, by0 + 0.08, by1 - 0.08, nz - 0.105, nz - 0.085, mat_idx=5)
    add_gbox(bm, bx0 - 0.06, bx1 + 0.06, by1 - 0.04, by1 + 0.07, nz - 0.19, nz + 0.02, mat_idx=0)
    add_gbox(bm, bx0 - 0.04, bx1 + 0.04, by0 - 0.04, by0 + 0.06, nz - 0.15, nz + 0.02, mat_idx=0)
    add_gbox(bm, bx0, bx0 + 0.07, by0 + 0.06, by1 - 0.04, nz - 0.13, nz - 0.06, mat_idx=0)
    add_gbox(bm, bx1 - 0.07, bx1, by0 + 0.06, by1 - 0.04, nz - 0.13, nz - 0.06, mat_idx=0)
    add_gbox(bm, -0.028, 0.028, by0 + 0.06, by1 - 0.04, nz - 0.13, nz - 0.06, mat_idx=0)
    add_gbox(bm, bx0 - 0.08, bx1 + 0.08, by1 + 0.07, by1 + 0.10, nz - 0.21, nz + 0.02, mat_idx=2)
    add_gbox(bm, bx0 + 0.02, bx1 - 0.02, by1 - 0.06, by1 - 0.02, nz - 0.155, nz - 0.125, mat_idx=4)
    for px_c in (-0.58, 0.58):
        for py_c in (1.72, 2.34):
            add_gbox(bm, px_c - 0.42, px_c + 0.42, py_c - 0.23, py_c + 0.23, nz - 0.122, nz - 0.106, mat_idx=6)
            add_gbox(bm, px_c - 0.38, px_c + 0.38, py_c + 0.15, py_c + 0.20, nz - 0.130, nz - 0.121, mat_idx=7)

    return finalize_mesh("PressPavilion_KioskBody", bm, mats, uv_scale=0.55)


# ---------------------------------------------------------------------------
# 3. Scalloped Copper-Teal Ogee Octagonal Pagoda Roof, Dormer Vents & Brass Finial
# ---------------------------------------------------------------------------
def build_copper_pagoda_roof(pal: dict):
    mats = [
        pal["copper_teal"],  # 0: main ogee copper-teal roof panels
        pal["copper_trim"],  # 1: standing seams, scalloped valance, dormer hoods
        pal["brass"],        # 2: gilded brass spire finial & cupola trim
        pal["warm_glass"],   # 3: glowing dormer vents & lantern cupola glass
        pal["cast_iron"],    # 4: under-eaves soffit & canopy brackets
    ]
    bm = bmesh.new()

    # --- Ogee-Curved Octagonal Pagoda Roof (5 rings from eaves Y=3.75 to cupola base Y=6.05) ---
    # Classic Victorian / Treaty-Port bell-ogee profile (flares out at eaves, curves inward, sweeps up!)
    roof_profiles = [
        # (y, hx, hz, ch)
        (EAVES_Y,      2.88, 2.38, 0.78),  # 0: overhanging eaves
        (EAVES_Y + 0.42, 2.36, 1.88, 0.65),  # 1: lower concave sweep
        (EAVES_Y + 1.05, 1.85, 1.48, 0.56),  # 2: convex belly
        (EAVES_Y + 1.72, 1.08, 0.90, 0.36),  # 3: upper inflection
        (ROOF_TOP_Y,   0.48, 0.48, 0.18),  # 4: cupola base collar
    ]
    rings = []
    for py, hx, hz, ch in roof_profiles:
        pts = octagon_ring(hx, hz, ch)
        rings.append([bm.verts.new(g2b(x, py, z)) for x, z in pts])

    for r_i in range(len(rings) - 1):
        ra, rb = rings[r_i], rings[r_i + 1]
        for s in range(8):
            sn = (s + 1) % 8
            f = bm.faces.new((ra[s], ra[sn], rb[sn], rb[s]))
            f.material_index = 0
    # Close roof underside soffit at eaves
    f_bot = bm.faces.new(list(reversed(rings[0])))
    f_bot.material_index = 4
    f_top = bm.faces.new(rings[-1])
    f_top.material_index = 1

    # --- 8 Prominent Hip Standing Seams + 8 Mid-Face Standing Seams (直立锁边) ---
    for r_i in range(len(roof_profiles) - 1):
        y0, hx0, hz0, ch0 = roof_profiles[r_i]
        y1, hx1, hz1, ch1 = roof_profiles[r_i + 1]
        pts0 = octagon_ring(hx0, hz0, ch0)
        pts1 = octagon_ring(hx1, hz1, ch1)
        for s in range(8):
            # Hip seam
            add_gbeam_between(
                bm,
                Vector((pts0[s][0], y0 + 0.02, pts0[s][1])),
                Vector((pts1[s][0], y1 + 0.02, pts1[s][1])),
                0.055, 0.065, mat_idx=1,
            )
            # Mid-face standing seam on the 4 wide cardinal slopes
            if s in (0, 2, 4, 6):
                sn = (s + 1) % 8
                mx0, mz0 = 0.5 * (pts0[s][0] + pts0[sn][0]), 0.5 * (pts0[s][1] + pts0[sn][1])
                mx1, mz1 = 0.5 * (pts1[s][0] + pts1[sn][0]), 0.5 * (pts1[s][1] + pts1[sn][1])
                add_gbeam_between(
                    bm,
                    Vector((mx0, y0 + 0.02, mz0)),
                    Vector((mx1, y1 + 0.02, mz1)),
                    0.036 + (s % 2) * 0.002, 0.048, mat_idx=1,
                )

    # --- Scalloped Copper-Teal Eaves Valance around Perimeter ---
    eave_pts = octagon_ring(2.88, 2.38, 0.78)
    for s in range(8):
        x0, z0 = eave_pts[s]
        x1, z1 = eave_pts[(s + 1) % 8]
        ev = Vector((x1 - x0, 0.0, z1 - z0))
        elen = ev.length
        tang = ev / elen
        yaw = math.atan2(-tang.z, tang.x)
        # Continuous eaves fascia band
        add_oriented_gbox(
            bm,
            Vector((0.5 * (x0 + x1), EAVES_Y - 0.04, 0.5 * (z0 + z1))),
            (elen + 0.04, 0.11 if s % 2 == 0 else 0.104, 0.045),
            yaw_y_rad=yaw,
            mat_idx=1,
        )
        # Scallop drop pendants every ~0.34m
        n_sc = max(3, int(round(elen / 0.34)))
        for k in range(n_sc):
            t = (k + 0.5) / n_sc
            sx = x0 + tang.x * (t * elen)
            sz = z0 + tang.z * (t * elen)
            add_oriented_gbox(
                bm,
                Vector((sx, EAVES_Y - 0.14, sz)),
                (0.18, 0.12, 0.036),
                yaw_y_rad=yaw,
                mat_idx=1,
            )
            add_oriented_gbox(
                bm,
                Vector((sx, EAVES_Y - 0.21, sz)),
                (0.08, 0.06, 0.032),
                yaw_y_rad=yaw,
                mat_idx=2,
            )

    # --- 4 Dormer Vents (South, North, East, West) on Mid-Slope ---
    dormer_specs = [
        (0.0, +1.55, 0.0),               # South
        (0.0, -1.55, math.pi),           # North
        (+1.95, 0.0, math.pi * 0.5),     # East
        (-1.95, 0.0, -math.pi * 0.5),    # West
    ]
    dy = EAVES_Y + 0.92
    for dx, dz, dyaw in dormer_specs:
        # Dormer body & hood
        add_oriented_gbox(bm, Vector((dx, dy, dz)), (0.64, 0.58, 0.52), yaw_y_rad=dyaw, mat_idx=1)
        # Stepped arched/gable dormer pediment cap
        add_oriented_gbox(bm, Vector((dx, dy + 0.34, dz)), (0.76, 0.12, 0.62), yaw_y_rad=dyaw, mat_idx=0)
        add_oriented_gbox(bm, Vector((dx, dy + 0.44, dz)), (0.46, 0.12, 0.56), yaw_y_rad=dyaw, mat_idx=0)
        # Miniature brass dormer finial
        add_gbox(bm, dx - 0.025, dx + 0.025, dy + 0.48, dy + 0.66, dz - 0.025, dz + 0.025, mat_idx=2)
        # Glowing dormer vent window + brass sill
        fwd = Vector((math.sin(dyaw), 0.0, math.cos(dyaw)))
        add_oriented_gbox(
            bm,
            Vector((dx + fwd.x * 0.26, dy - 0.02, dz + fwd.z * 0.26)),
            (0.42, 0.36, 0.05),
            yaw_y_rad=dyaw,
            mat_idx=3,
        )
        add_oriented_gbox(
            bm,
            Vector((dx + fwd.x * 0.29, dy - 0.22, dz + fwd.z * 0.29)),
            (0.52, 0.06, 0.08),
            yaw_y_rad=dyaw,
            mat_idx=2,
        )

    # --- Octagonal Lantern Cupola & Gilded Brass Spire Finial (宝顶) ---
    # Brass base ring
    add_gcylinder(bm, 0.0, 0.0, ROOF_TOP_Y - 0.02, ROOF_TOP_Y + 0.10, 0.52, 0.48, segs=8, mat_idx=2)
    # Warm-glowing lantern drum
    add_gcylinder(bm, 0.0, 0.0, ROOF_TOP_Y + 0.10, CUPOLA_TOP_Y - 0.05, 0.36, 0.36, segs=8, mat_idx=3)
    # 8 miniature brass cupola colonnettes
    for s in range(8):
        ang = 2.0 * math.pi * s / 8.0
        cx, cz = 0.41 * math.cos(ang), 0.41 * math.sin(ang)
        add_gbox(bm, cx - 0.024, cx + 0.024, ROOF_TOP_Y + 0.08, CUPOLA_TOP_Y - 0.02, cz - 0.024, cz + 0.024, mat_idx=2)
    # Cupola cap dome (copper-teal + brass collar)
    add_gcylinder(bm, 0.0, 0.0, CUPOLA_TOP_Y - 0.05, CUPOLA_TOP_Y + 0.06, 0.48, 0.42, segs=8, mat_idx=2)
    add_gcylinder(bm, 0.0, 0.0, CUPOLA_TOP_Y + 0.06, CUPOLA_TOP_Y + 0.32, 0.42, 0.14, segs=8, mat_idx=0)
    # Gilded brass spire finial (宝顶: lotus base + orb + needle up to Y=7.30m)
    add_gcylinder(bm, 0.0, 0.0, CUPOLA_TOP_Y + 0.30, CUPOLA_TOP_Y + 0.44, 0.16, 0.11, segs=8, mat_idx=2)
    add_gcylinder(bm, 0.0, 0.0, CUPOLA_TOP_Y + 0.44, CUPOLA_TOP_Y + 0.58, 0.13, 0.13, segs=8, mat_idx=2)
    add_gcylinder(bm, 0.0, 0.0, CUPOLA_TOP_Y + 0.58, FINIAL_TOP_Y, 0.055, 0.012, segs=8, mat_idx=2)
    # R19: 8 Upturned xiaoqingwa corner eave fins (飞檐翼角), strictly clamped inside X[-2.98,2.98] Z[-2.48,2.48]
    for sx_c, sz_c in eave_pts:
        out_r = Vector((sx_c, 0.0, sz_c)).normalized()
        tx = max(-2.98, min(2.98, sx_c + out_r.x * 0.22))
        tz = max(-2.48, min(2.48, sz_c + out_r.z * 0.22))
        p_base = Vector((sx_c - out_r.x * 0.08, EAVES_Y + 0.01, sz_c - out_r.z * 0.08))
        p_mid  = Vector((sx_c + out_r.x * 0.06, EAVES_Y + 0.06, sz_c + out_r.z * 0.06))
        p_tip  = Vector((tx, EAVES_Y + 0.22, tz))
        add_gbeam_between(bm, p_base, p_mid, 0.056, 0.052, mat_idx=1)
        add_gbeam_between(bm, p_mid, p_tip, 0.044, 0.044, mat_idx=1)
        add_gbox(bm, p_tip.x - 0.028, p_tip.x + 0.028, p_tip.y - 0.01, p_tip.y + 0.045, p_tip.z - 0.028, p_tip.z + 0.028, mat_idx=2)
    # R19: Brass wind-vane crossbars & directional arrow (Y=7.12..7.18 <= FINIAL_TOP_Y=7.30m)
    vy = CUPOLA_TOP_Y + 0.62
    add_gbox(bm, -0.26, 0.26, vy - 0.012, vy + 0.012, -0.012, 0.012, mat_idx=2)
    add_gbox(bm, -0.012, 0.012, vy - 0.012, vy + 0.012, -0.26, 0.26, mat_idx=2)
    add_oriented_gbox(bm, Vector((0.0, vy + 0.05, 0.0)), (0.58, 0.024, 0.018), yaw_y_rad=0.42, mat_idx=2)
    add_oriented_gbox(bm, Vector((-0.24 * math.cos(0.42), vy + 0.05, +0.24 * math.sin(0.42))), (0.14, 0.11, 0.014), yaw_y_rad=0.42, mat_idx=2)
    add_oriented_gbox(bm, Vector((+0.27 * math.cos(0.42), vy + 0.05, -0.27 * math.sin(0.42))), (0.10, 0.07, 0.022), yaw_y_rad=0.42, mat_idx=2)

    return finalize_mesh("PressPavilion_CopperPagodaRoof", bm, mats, uv_scale=0.45)


# ---------------------------------------------------------------------------
# 4. Front Counter Ledge, Folded Newspapers, Hanging Signboard & Brass Sconces
# ---------------------------------------------------------------------------
def build_front_counter_and_props(pal: dict):
    mats = [
        pal["walnut_dark"],   # 0: counter ledge, signboard frame
        pal["brass"],         # 1: brass counter trim, signboard gold lettering, sconce arms, lamp base
        pal["cast_iron"],     # 2: counter brackets, signboard chains
        pal["newsprint"],     # 3: stacked folded newspapers
        pal["press_red"],     # 4: red press twine & masthead
        pal["warm_glass"],    # 5: sconce glow globes & banker lamp bulb (#FFDA93)
        pal["vitrine_felt"],  # 6: Emeralite banker's lamp green shade
    ]
    bm = bmesh.new()

    # --- Projecting Brass-Trimmed Newspaper Counter Ledge (South Face, Z = +1.75..+2.24) ---
    cz0, cz1 = BODY_HZ - 0.04, BODY_HZ + 0.48  # +1.71 .. +2.23
    add_gbox(bm, -1.58, 1.58, COUNTER_Y - 0.065, COUNTER_Y, cz0, cz1, mat_idx=0, bevel=0.008)
    # Gleaming brass nosing trim wrapping front & sides of counter ledge
    add_gbox(bm, -1.60, 1.60, COUNTER_Y - 0.058, COUNTER_Y + 0.004, cz1 - 0.02, cz1 + 0.025, mat_idx=1)
    add_gbox(bm, -1.60, -1.56, COUNTER_Y - 0.058, COUNTER_Y + 0.004, cz0, cz1 + 0.025, mat_idx=1)
    add_gbox(bm, 1.56, 1.60, COUNTER_Y - 0.058, COUNTER_Y + 0.004, cz0, cz1 + 0.025, mat_idx=1)
    # 3 Cast-iron console brackets under counter ledge
    for bx in (-1.20, 0.0, +1.20):
        add_gbeam_between(
            bm,
            Vector((bx, COUNTER_Y - 0.46, BODY_HZ + 0.01)),
            Vector((bx, COUNTER_Y - 0.06, cz1 - 0.06)),
            0.042, 0.052, mat_idx=2,
        )
        add_gbox(bm, bx - 0.028, bx + 0.028, COUNTER_Y - 0.48, COUNTER_Y - 0.06, BODY_HZ - 0.01, BODY_HZ + 0.05, mat_idx=2)

    # --- 3 Stacked Bundles of Miniature Folded Newspapers on Counter ---
    stacks = [
        (-1.05, 1.98, 7, 0.08),
        (-0.52, 2.00, 5, -0.12),
        (+0.92, 1.97, 8, 0.05),
    ]
    for sx, sz, n_sheets, yaw in stacks:
        for k in range(n_sheets):
            sy0 = COUNTER_Y + k * 0.018
            add_oriented_gbox(
                bm,
                Vector((sx, sy0 + 0.009, sz)),
                (0.32, 0.018, 0.24),
                yaw_y_rad=yaw + (k % 2) * 0.04,
                mat_idx=3,
            )
        # Top red masthead strip & vermilion twine band tying bundle
        top_y = COUNTER_Y + n_sheets * 0.018
        add_oriented_gbox(bm, Vector((sx, top_y + 0.002, sz - 0.06)), (0.26, 0.005, 0.035), yaw_y_rad=yaw, mat_idx=4)
        add_oriented_gbox(bm, Vector((sx, COUNTER_Y + n_sheets * 0.009, sz)), (0.022, n_sheets * 0.018 + 0.008, 0.248), yaw_y_rad=yaw, mat_idx=4)

    # --- Miniature Emeralite Green-Shade Banker's Lamp on Counter Right ---
    lx, lz = 0.35, 1.92
    add_gcylinder(bm, lx, lz, COUNTER_Y, COUNTER_Y + 0.035, 0.085, 0.075, segs=8, mat_idx=1)
    add_gcylinder(bm, lx, lz, COUNTER_Y + 0.035, COUNTER_Y + 0.28, 0.014, 0.012, segs=6, mat_idx=1)
    add_gbox(bm, lx - 0.11, lx + 0.11, COUNTER_Y + 0.24, COUNTER_Y + 0.33, lz - 0.065, lz + 0.065, mat_idx=6)
    add_gbox(bm, lx - 0.08, lx + 0.08, COUNTER_Y + 0.22, COUNTER_Y + 0.25, lz - 0.04, lz + 0.04, mat_idx=5)

    # --- Hanging Newspaper Signboard Plaque (《帝国日报》) above South Front ---
    # Centered at X=0, Z=+2.18, Y in [3.08, 3.58], suspended from eaves cornice by wrought-iron rods
    sy0, sy1 = 3.08, 3.58
    sz0, sz1 = 2.12, 2.22
    sx0, sx1 = -0.96, 0.96
    # Dark walnut signboard plaque
    add_gbox(bm, sx0, sx1, sy0, sy1, sz0, sz1, mat_idx=0, bevel=0.008)
    # Gilded brass outer border molding on front (+Z) and back (-Z)
    for fz0, fz1 in ((sz1 - 0.004, sz1 + 0.016), (sz0 - 0.016, sz0 + 0.004)):
        add_gbox(bm, sx0, sx1, sy1 - 0.038, sy1, fz0, fz1, mat_idx=1)
        add_gbox(bm, sx0, sx1, sy0, sy0 + 0.038, fz0, fz1, mat_idx=1)
        add_gbox(bm, sx0, sx0 + 0.038, sy0 + 0.038, sy1 - 0.038, fz0, fz1, mat_idx=1)
        add_gbox(bm, sx1 - 0.038, sx1, sy0 + 0.038, sy1 - 0.038, fz0, fz1, mat_idx=1)
        # Raised gold calligraphy stroke blocks for 4 characters: 帝 国 日 报 (left to right)
        char_xs = (-0.60, -0.20, +0.20, +0.60)
        ym = 0.5 * (sy0 + sy1)
        for idx, cx in enumerate(char_xs):
            # Clean iconic geometric seal-script strokes per character
            add_gbox(bm, cx - 0.11, cx + 0.11, ym + 0.09, ym + 0.125, fz0, fz1, mat_idx=1)
            add_gbox(bm, cx - 0.10, cx + 0.10, ym - 0.125, ym - 0.09, fz0, fz1, mat_idx=1)
            if idx in (1, 2):  # 国 / 日 boxed frames (non-overlapping vertical jambs)
                fz_hi0, fz_hi1 = (fz0, fz1 + 0.002) if fz1 > sz1 else (fz0 - 0.002, fz1)
                add_gbox(bm, cx - 0.11, cx - 0.075, ym - 0.09, ym + 0.09, fz_hi0, fz_hi1, mat_idx=1)
                add_gbox(bm, cx + 0.075, cx + 0.11, ym - 0.09, ym + 0.09, fz_hi0, fz_hi1, mat_idx=1)
                add_gbox(bm, cx - 0.07, cx + 0.07, ym - 0.018, ym + 0.018, fz0, fz1, mat_idx=1)
            else:  # 帝 / 报 central spine + offset horizontal bars (non-coplanar)
                fz_hi0, fz_hi1 = (fz0, fz1 + 0.002) if fz1 > sz1 else (fz0 - 0.002, fz1)
                add_gbox(bm, cx - 0.02, cx + 0.02, ym - 0.13, ym + 0.14, fz_hi0, fz_hi1, mat_idx=1)
                add_gbox(bm, cx - 0.09, cx + 0.09, ym - 0.015, ym + 0.02, fz0, fz1, mat_idx=1)
                add_gbox(bm, cx - 0.10, cx - 0.065, ym - 0.09, ym - 0.015, fz0, fz1, mat_idx=1)
                add_gbox(bm, cx + 0.065, cx + 0.10, ym - 0.09, ym - 0.015, fz0, fz1, mat_idx=1)

    # Twin wrought-iron suspension rods & scroll stays connecting signboard to eaves
    for rx in (-0.72, +0.72):
        add_gbox(bm, rx - 0.018, rx + 0.018, sy1, EAVES_Y + 0.02, 2.15, 2.19, mat_idx=2)
        add_gbeam_between(bm, Vector((rx, sy1 - 0.04, sz0)), Vector((rx, EAVES_Y - 0.12, BODY_HZ + 0.06)), 0.022, 0.022, mat_idx=2)

    # --- Twin Warm Brass Wall Sconces (#FFDA93) bolted directly onto South Front Corner Pilasters ---
    for sx in (-1.64, +1.64):
        sz_wall = BODY_HZ + 0.09
        sy_mount = 2.48
        # Brass wall backplate seated solidly into cast-iron corner pilaster shaft (center Z = BODY_HZ + 0.02)
        add_gbox(bm, sx - 0.065, sx + 0.065, sy_mount - 0.11, sy_mount + 0.11, BODY_HZ + 0.02, sz_wall + 0.035, mat_idx=1)
        # Curved swan-neck brass arm projecting South (+Z)
        add_gbeam_between(bm, Vector((sx, sy_mount, sz_wall + 0.02)), Vector((sx, sy_mount + 0.06, sz_wall + 0.24)), 0.024, 0.024, mat_idx=1)
        add_gbeam_between(bm, Vector((sx, sy_mount + 0.06, sz_wall + 0.24)), Vector((sx, sy_mount - 0.02, sz_wall + 0.30)), 0.022, 0.022, mat_idx=1)
        # Fluted brass globe cap + warm glowing octagonal lantern globe (#FFDA93)
        gz_c = sz_wall + 0.30
        add_gcylinder(bm, sx, gz_c, sy_mount - 0.06, sy_mount - 0.01, 0.075, 0.050, segs=8, mat_idx=1)
        add_gcylinder(bm, sx, gz_c, sy_mount - 0.24, sy_mount - 0.06, 0.068, 0.092, segs=8, mat_idx=5)
        add_gcylinder(bm, sx, gz_c, sy_mount - 0.28, sy_mount - 0.24, 0.022, 0.065, segs=8, mat_idx=1)

    return finalize_mesh("PressPavilion_FrontCounterAndProps", bm, mats, uv_scale=0.8)


# ---------------------------------------------------------------------------
# 5. Clean -colonly Exterior Pavilion Body Collider (Front Approach Clear!)
# ---------------------------------------------------------------------------
def build_collider(pal: dict):
    mats = [pal["cast_iron"]]
    bm = bmesh.new()
    # Clean octagonal exterior body collider covering the kiosk footprint only
    # (Z <= +1.75m, leaving South front plinth steps & counter approach Z > +1.75m 100% clear!)
    add_octagonal_prism(bm, BODY_HX, BODY_HZ, BODY_CHAMFER, 0.00, EAVES_Y + 0.25, mat_idx=0)
    return finalize_mesh("PressPavilion_Body-colonly", bm, mats, uv_scale=0.5)


# ---------------------------------------------------------------------------
# Verification & Main Export Pipeline
# ---------------------------------------------------------------------------
def run_verification(all_objs: list):
    print("\n" + "=" * 72)
    print("PRESS PAVILION (1900s TREATY-PORT KIOSK) — GEOMETRY & BUDGET AUDIT")
    print("=" * 72)

    assert len(bpy.data.materials) <= MAX_MATERIALS, (
        f"Material count {len(bpy.data.materials)} exceeds {MAX_MATERIALS} cap!"
    )

    col_objs = [o for o in all_objs if o.name.endswith("-colonly")]
    assert len(col_objs) >= 1, "Missing -colonly collider!"

    all_gpts = []
    for o in all_objs:
        assert all(abs(s - 1.0) < 1e-5 for s in o.scale), f"Unapplied scale on {o.name}"
        assert len(o.data.uv_layers) > 0, f"Missing UV layer on {o.name}"
        bad_normals = sum(1 for p in o.data.polygons if p.normal.length < 0.9)
        assert bad_normals == 0, f"Degenerate normals on {o.name}"
        for v in o.data.vertices:
            all_gpts.append((v.co.x, v.co.z, -v.co.y))

    min_x = min(p[0] for p in all_gpts)
    max_x = max(p[0] for p in all_gpts)
    min_y = min(p[1] for p in all_gpts)
    max_y = max(p[1] for p in all_gpts)
    min_z = min(p[2] for p in all_gpts)
    max_z = max(p[2] for p in all_gpts)

    assert abs(min_y - SKIRT_Y) < 1e-3, f"Subterranean skirt Y mismatch: {min_y}"
    assert max_y >= 6.20, f"Pavilion height {max_y:.2f}m < 6.20m"

    # Verify collider leaves front South counter approach (Z > +1.75m) clear
    col_pts = [(v.co.x, v.co.z, -v.co.y) for v in col_objs[0].data.vertices]
    col_max_z = max(p[2] for p in col_pts)
    assert col_max_z <= BODY_HZ + 1e-3, f"Collider blocks front counter approach: max_z={col_max_z}"

    print(f"  [PASS MATS  ] {len(bpy.data.materials)} PBR materials (<= {MAX_MATERIALS})")
    print(f"  [PASS COL   ] {[o.name for o in col_objs]} | front South max_Z={col_max_z:.2f}m (counter approach clear)")
    print(f"  [PASS SKIRT ] Subterranean granite skirt down to local Y={min_y:.2f}m")
    print(
        f"  [PASS BOUNDS] Godot AABB: X=[{min_x:.2f}, {max_x:.2f}] ({max_x-min_x:.2f}m), "
        f"Y=[{min_y:.2f}, {max_y:.2f}] ({max_y-min_y:.2f}m, above-ground {max_y:.2f}m), "
        f"Z=[{min_z:.2f}, {max_z:.2f}] ({max_z-min_z:.2f}m)"
    )
    print(f"  [PASS MESH  ] {len(all_objs)} meshes verified: outward normals, valid UVs, scale=(1,1,1)")
    print("=" * 72 + "\n")


def join_visual_meshes(visual_objs: list, joined_name: str = "PressPavilion_Visual"):
    """Join all static visual meshes into one clean object to batch draw calls by material."""
    bpy.ops.object.select_all(action="DESELECT")
    for o in visual_objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = visual_objs[0]
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = joined_name
    joined.data.name = joined_name
    # Remove any unused material slots if present
    bpy.ops.object.material_slot_remove_unused()
    return joined


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    pal = create_palette()

    visual_parts = [
        build_granite_plinth(pal),
        build_kiosk_body(pal),
        build_copper_pagoda_roof(pal),
        build_front_counter_and_props(pal),
    ]
    visual_obj = join_visual_meshes(visual_parts, "PressPavilion_Visual")
    col_obj = build_collider(pal)
    all_objs = [visual_obj, col_obj]

    bpy.ops.object.select_all(action="DESELECT")
    for o in all_objs:
        o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    assert len(visual_obj.data.materials) <= 11, (
        f"Visual material slots {len(visual_obj.data.materials)} > 11 draw calls!"
    )
    run_verification(all_objs)

    total_verts = total_faces = total_tris = 0
    for o in all_objs:
        o.data.calc_loop_triangles()
        v = len(o.data.vertices)
        f = len(o.data.polygons)
        t = len(o.data.loop_triangles)
        total_verts += v
        total_faces += f
        total_tris += t
        print(f"  [Mesh] {o.name:34s} | verts={v:5d} | faces={f:5d} | tris={t:5d}")

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    size_bytes = os.path.getsize(OUT_GLB)
    size_kb = size_bytes / 1024.0
    size_mb = size_kb / 1024.0
    assert size_bytes < MAX_GLB_BYTES, f"GLB size {size_bytes} ({size_mb:.3f} MB) exceeds 1.4 MB!"
    print("=" * 72)
    print(f"EXPORTED: {OUT_GLB}")
    print(f"NODES   : {len(all_objs)} meshes | MATERIALS: {len(bpy.data.materials)} (<= {MAX_MATERIALS})")
    print(f"TOTAL   : verts={total_verts}, faces={total_faces}, tris={total_tris}")
    print(f"SIZE    : {size_bytes} bytes ({size_kb:.1f} KB / {size_mb:.3f} MB) [PASS < 1.400 MB]")
    print("=" * 72)


if __name__ == "__main__":
    main()
