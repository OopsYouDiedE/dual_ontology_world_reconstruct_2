#!/usr/bin/env python3
"""
Procedural Blender 5.3.0 modeling script for:
  assets/architecture/prologue/WingedAirship.glb

1900s Rigid-Hull Steam-Powered Imperial Winged Airship
(齐柏林硬式骨架 x 民国蒸汽推进飞艇, 1900-1914)

Orientation & Origin Contract (Blender -> Godot via export_yup=True):
  - Blender (X, Y, Z) maps to Godot (X, Z, -Y).
  - Local origin (0, 0, 0) sits at mechanical center of mass between buoyant
    envelope and ventral steam gondola.
  - Nose points along Blender +Y => Godot -Z forward (matches
    PrologueAirshipFlightController.gd Basis.looking_at()).
  - Total length: ~30.4m, envelope diameter: 7.50m, wingspan: ~24.4m.
  - Separate hub-centered child propeller nodes:
      * Propeller_Port       (local origin at port nacelle hub, spins around Godot local Z)
      * Propeller_Starboard  (local origin at starboard nacelle hub, spins around Godot local Z)
  - Budget: <= 12 PBR materials, GLB strictly < 1.6 MB, zero inverted normals.
"""

import math
import os
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_PATH = os.path.join(
    REPO_ROOT, "assets", "architecture", "prologue", "WingedAirship.glb"
)
MAX_GLB_BYTES = 1_600_000  # Strict < 1.6 MB

# Envelope & Hull Layout (Blender coordinates: +X starboard, +Y nose/forward, +Z up)
ENV_CENTER_Z = 1.45     # Envelope centerline Z (Godot Y = +1.45m)
ENV_RADIUS = 3.75       # Envelope diameter = 7.50m
ENV_NOSE_Y = 14.55      # Envelope nose tip (+brass mooring cap to +15.20m)
ENV_STERN_Y = -14.35    # Envelope stern tip (+rudder to -15.20m)
ENV_SIDES = 20          # 20-sided faceted Zeppelin longitudinal girder hull

# Outrigger Propeller Hub Centers (Blender coords; clear of gondola, wings & hull)
PROP_HUB_X = 3.85
PROP_HUB_Y = 0.20       # Forward tractor mount on outrigger nacelles
PROP_HUB_Z = -3.05


# ---------------------------------------------------------------------------
# Color & Material Helpers (11 PBR Materials <= 12 Budget)
# ---------------------------------------------------------------------------

def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_rgba(hex_str: str) -> tuple[float, float, float, float]:
    h = hex_str.lstrip("#")
    return (
        srgb_to_linear(int(h[0:2], 16) / 255.0),
        srgb_to_linear(int(h[2:4], 16) / 255.0),
        srgb_to_linear(int(h[4:6], 16) / 255.0),
        1.0,
    )


def make_pbr_material(
    name: str,
    base_hex: str,
    roughness: float = 0.72,
    metallic: float = 0.0,
    emission_hex: str | None = None,
    emission_strength: float = 0.0,
) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = hex_to_rgba(base_hex)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = hex_to_rgba(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def create_palette() -> tuple[list[bpy.types.Material], dict[str, int]]:
    specs = [
        ("linen",       "Airship_Linen_Ivory",       "#EFE7D4", 0.82, 0.00, None, 0.0),
        ("crimson",     "Airship_Crimson_Imperial",  "#B54334", 0.60, 0.00, None, 0.0),
        ("brass",       "Airship_Brass_Trim",        "#CBA45C", 0.22, 0.90, None, 0.0),
        ("mahogany",    "Airship_Mahogany_Wood",     "#4A2E1E", 0.52, 0.02, None, 0.0),
        ("iron",        "Airship_Wrought_Iron",      "#2B2E33", 0.44, 0.78, None, 0.0),
        ("glow",        "Airship_Bridge_Glow",       "#FFDA93", 0.18, 0.00, "#FFDA93", 3.2),
        ("nav_red",     "Airship_Nav_Port_Red",      "#E8453C", 0.14, 0.00, "#E8453C", 4.5),
        ("nav_teal",    "Airship_Nav_Stbd_Teal",     "#3FD4A8", 0.14, 0.00, "#3FD4A8", 4.5),
    ]
    assert len(specs) <= 12
    mats = []
    idx = {}
    for i, (key, mname, hex_c, rough, met, em_hex, em_str) in enumerate(specs):
        mats.append(make_pbr_material(mname, hex_c, rough, met, em_hex, em_str))
        idx[key] = i
    # Alias secondary materials onto primary PBR slots (-3 DC live)
    idx["linen_aged"] = idx["linen"]
    idx["midnight"] = idx["iron"]
    idx["copper"] = idx["brass"]
    return mats, idx


# ---------------------------------------------------------------------------
# Envelope Profile & BMesh Helpers (Blender coordinates)
# ---------------------------------------------------------------------------

def env_radius_at_y(y: float) -> float:
    """Authentic Zeppelin/Schutte-Lanz rigid-hull radius profile along Blender Y."""
    if y >= ENV_NOSE_Y or y <= ENV_STERN_Y:
        return 0.0
    if y > 6.5:
        # Smooth ogival nose (y = 6.5 .. 14.55)
        u = (y - 6.5) / (ENV_NOSE_Y - 6.5)
        return ENV_RADIUS * math.sqrt(max(0.0, 1.0 - (u ** 1.85)))
    if y >= -4.2:
        # Parallel cylindrical midship gas-cell bays (D = 7.50m)
        return ENV_RADIUS
    # Parabolic-conical stern taper (y = -4.2 .. -14.35)
    u = (-4.2 - y) / (-4.2 - ENV_STERN_Y)
    return ENV_RADIUS * max(0.0, (1.0 - (u ** 1.48))) ** 0.72


def apply_box_uv(bm: bmesh.types.BMesh, scale: float = 0.25) -> None:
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


def finalize_mesh_obj(
    name: str,
    bm: bmesh.types.BMesh,
    materials: list[bpy.types.Material],
    location: tuple[float, float, float] = (0.0, 0.0, 0.0),
    uv_scale: float = 0.25,
    merge_dist: float = 0.0005,
) -> bpy.types.Object:
    if merge_dist > 0.0:
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=merge_dist)
        bmesh.ops.dissolve_degenerate(bm, dist=merge_dist, edges=list(bm.edges))
    degen = [f for f in bm.faces if f.calc_area() < 1e-7]
    if degen:
        bmesh.ops.delete(bm, geom=degen, context="FACES")

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    apply_box_uv(bm, scale=uv_scale)

    used_indices = sorted(
        {f.material_index for f in bm.faces if 0 <= f.material_index < len(materials)}
    )
    remap = {old_idx: new_idx for new_idx, old_idx in enumerate(used_indices)}
    for f in bm.faces:
        f.material_index = remap.get(f.material_index, 0)

    # Signed volume check to guarantee outward normals
    signed_vol = bm.calc_volume(signed=True)
    if signed_vol < 0.0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
        signed_vol = bm.calc_volume(signed=True)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    for old_idx in used_indices:
        mesh.materials.append(materials[old_idx])

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    obj["audit_signed_volume"] = signed_vol
    return obj


def add_box(
    bm: bmesh.types.BMesh,
    center: tuple[float, float, float],
    size: tuple[float, float, float],
    mat_idx: int,
    euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> None:
    mat_scale = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    mat_rot = (
        Matrix.Rotation(euler[2], 4, "Z")
        @ Matrix.Rotation(euler[1], 4, "Y")
        @ Matrix.Rotation(euler[0], 4, "X")
    )
    xform = Matrix.Translation(Vector(center)) @ mat_rot @ mat_scale
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=xform)
    verts = set(res["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_cylinder(
    bm: bmesh.types.BMesh,
    center: tuple[float, float, float],
    r1: float,
    r2: float,
    depth: float,
    segments: int,
    mat_idx: int,
    euler: tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> None:
    mat_rot = (
        Matrix.Rotation(euler[2], 4, "Z")
        @ Matrix.Rotation(euler[1], 4, "Y")
        @ Matrix.Rotation(euler[0], 4, "X")
    )
    xform = Matrix.Translation(Vector(center)) @ mat_rot
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=r1,
        radius2=r2,
        depth=depth,
        matrix=xform,
    )
    verts = set(res["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_tube(
    bm: bmesh.types.BMesh,
    p0: tuple[float, float, float],
    p1: tuple[float, float, float],
    r1: float,
    r2: float | None = None,
    segments: int = 8,
    mat_idx: int = 0,
) -> None:
    v0 = Vector(p0)
    v1 = Vector(p1)
    delta = v1 - v0
    length = delta.length
    if length < 1e-5:
        return
    mid = (v0 + v1) * 0.5
    quat = Vector((0.0, 0.0, 1.0)).rotation_difference(delta.normalized())
    xform = Matrix.Translation(mid) @ quat.to_matrix().to_4x4()
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=r1,
        radius2=r1 if r2 is None else r2,
        depth=length,
        matrix=xform,
    )
    verts = set(res["verts"])
    for f in bm.faces:
        if all(v in verts for v in f.verts):
            f.material_index = mat_idx


def add_lofted_solid(
    bm: bmesh.types.BMesh,
    rings: list[list[Vector]],
    mat_idx: int,
    cap_start: bool = True,
    cap_end: bool = True,
) -> None:
    """Create a closed lofted mesh from a list of equal-length vertex rings."""
    n_seg = len(rings[0])
    v_rings = [[bm.verts.new(p) for p in ring] for ring in rings]
    for r in range(len(v_rings) - 1):
        ra = v_rings[r]
        rb = v_rings[r + 1]
        for s in range(n_seg):
            sn = (s + 1) % n_seg
            try:
                f = bm.faces.new((ra[s], ra[sn], rb[sn], rb[s]))
                f.material_index = mat_idx
            except ValueError:
                pass
    if cap_start:
        try:
            f = bm.faces.new(list(reversed(v_rings[0])))
            f.material_index = mat_idx
        except ValueError:
            pass
    if cap_end:
        try:
            f = bm.faces.new(v_rings[-1])
            f.material_index = mat_idx
        except ValueError:
            pass


# ---------------------------------------------------------------------------
# 1. Rigid Zeppelin/Schutte-Lanz Envelope, Brass Nose Cap & Ventral Keel
# ---------------------------------------------------------------------------

def build_rigid_envelope(bm: bmesh.types.BMesh, m: dict[str, int]) -> None:
    # 20-sided hull with alternating girder ridges & subtly scalloped doped-linen bays (40 circumferential verts)
    n_circ = ENV_SIDES * 2  # 40 verts: even = girder ridge, odd = scalloped bay center
    y_stations = [
        -14.20, -13.20, -11.80, -10.20, -8.50, -6.60, -4.40,
        -2.20, 0.00, 2.20, 4.40, 6.50, 8.40, 10.20, 11.80, 13.10, 14.05,
    ]
    v_rings = []
    for y in y_stations:
        r_base = env_radius_at_y(y)
        ring = []
        for k in range(n_circ):
            ang = 2.0 * math.pi * (k / n_circ)
            # Even indices sit on rigid longitudinal girder ridges; odd indices scallop inward 2.6%
            scallop = 1.0 if (k % 2 == 0) else 0.974
            r = r_base * scallop
            x = r * math.cos(ang)
            z = ENV_CENTER_Z + r * math.sin(ang)
            ring.append(bm.verts.new(Vector((x, y, z))))
        v_rings.append(ring)

    # Stern & nose apex caps
    v_stern = bm.verts.new(Vector((0.0, ENV_STERN_Y, ENV_CENTER_Z)))
    v_nose = bm.verts.new(Vector((0.0, ENV_NOSE_Y, ENV_CENTER_Z)))

    # Connect rings with imperial livery assignment:
    # - Crimson imperial belly stripe & fore/aft decorative bands
    # - Brass border trim flanking bands
    # - Alternating ivory & aged linen panels
    for ri in range(len(y_stations) - 1):
        ya, yb = y_stations[ri], y_stations[ri + 1]
        ym = 0.5 * (ya + yb)
        ra = v_rings[ri]
        rb = v_rings[ri + 1]
        for k in range(n_circ):
            kn = (k + 1) % n_circ
            ang_mid = 2.0 * math.pi * ((k + 0.5) / n_circ)
            sin_a = math.sin(ang_mid)

            # Determine panel material
            if ym > 12.9 or ym < -12.9:
                mat = m["midnight"]
            elif (10.1 < ym < 11.9) or (-10.3 < ym < -8.4):
                mat = m["crimson"]
            elif sin_a < -0.42 and -8.5 <= ym <= 10.2:
                # Imperial crimson belly stripe along lower hull
                mat = m["crimson"]
            elif -0.52 <= sin_a <= -0.34 and -8.5 <= ym <= 10.2:
                # Gold/brass imperial trim border flanking belly stripe
                mat = m["brass"]
            else:
                mat = m["linen"] if ((k // 2 + ri) % 2 == 0) else m["linen_aged"]

            f = bm.faces.new((ra[k], rb[k], rb[kn], ra[kn]))
            f.material_index = mat

    # Cap stern & nose cones
    for k in range(n_circ):
        kn = (k + 1) % n_circ
        f_s = bm.faces.new((v_stern, v_rings[0][k], v_rings[0][kn]))
        f_s.material_index = m["midnight"]
        f_n = bm.faces.new((v_nose, v_rings[-1][kn], v_rings[-1][k]))
        f_n.material_index = m["brass"]

    # Raised brass & iron transverse girder ring frames along hull
    for y_ring, mat_r, thick in (
        (14.05, m["brass"], 0.085),
        (11.80, m["brass"], 0.075),
        (10.20, m["brass"], 0.075),
        (6.50,  m["iron"],  0.055),
        (2.20,  m["iron"],  0.055),
        (-2.20, m["iron"],  0.055),
        (-4.40, m["iron"],  0.055),
        (-8.50, m["brass"], 0.075),
        (-10.20, m["brass"], 0.075),
        (-13.20, m["brass"], 0.065),
    ):
        r_ring = env_radius_at_y(y_ring) + 0.035
        for s in range(ENV_SIDES):
            a0 = 2.0 * math.pi * (s / ENV_SIDES)
            a1 = 2.0 * math.pi * ((s + 1) / ENV_SIDES)
            y_seg = y_ring + (0.002 if s % 2 == 0 else -0.002)
            p0 = (r_ring * math.cos(a0), y_seg, ENV_CENTER_Z + r_ring * math.sin(a0))
            p1 = (r_ring * math.cos(a1), y_seg, ENV_CENTER_Z + r_ring * math.sin(a1))
            add_tube(bm, p0, p1, thick, thick, segments=5, mat_idx=mat_r)

    # Raised longitudinal girder ribs (8 primary external meridian ribs for crisp Ligne Claire read)
    for s in range(0, ENV_SIDES, 2):
        ang = 2.0 * math.pi * (s / ENV_SIDES)
        ca, sa = math.cos(ang), math.sin(ang)
        for ri in range(1, len(y_stations) - 2):
            ya, yb = y_stations[ri], y_stations[ri + 1]
            ra_r = env_radius_at_y(ya) + 0.028
            rb_r = env_radius_at_y(yb) + 0.028
            p0 = (ra_r * ca, ya, ENV_CENTER_Z + ra_r * sa)
            p1 = (rb_r * ca, yb, ENV_CENTER_Z + rb_r * sa)
            add_tube(bm, p0, p1, 0.038, 0.038, segments=4, mat_idx=m["iron"])

    # Brass Nose-Cone Mooring Cap & Bow Mooring Pin (extends nose cleanly to y = +15.20m)
    add_cylinder(
        bm, (0.0, 14.48, ENV_CENTER_Z),
        r1=1.22, r2=0.22, depth=0.88, segments=16, mat_idx=m["brass"],
        euler=(math.pi * 0.5, 0.0, 0.0),
    )
    add_cylinder(
        bm, (0.0, 14.98, ENV_CENTER_Z),
        r1=0.22, r2=0.06, depth=0.36, segments=12, mat_idx=m["brass"],
        euler=(math.pi * 0.5, 0.0, 0.0),
    )
    # Bow mooring eye collar at y = +15.16m
    add_cylinder(
        bm, (0.0, 15.16, ENV_CENTER_Z),
        r1=0.14, r2=0.14, depth=0.08, segments=10, mat_idx=m["brass"],
        euler=(0.0, math.pi * 0.5, 0.0),
    )

    # Ventral Structural Keel (triangular Lebaudy/Zeppelin corridor spine underneath envelope)
    keel_ys = [-10.8, -8.0, -4.4, 0.0, 4.4, 8.0, 10.8]
    keel_rings = []
    for y in keel_ys:
        r_e = env_radius_at_y(y)
        z_top = ENV_CENTER_Z - r_e + 0.25
        taper = 1.0 if abs(y) <= 6.5 else max(0.38, 1.0 - (abs(y) - 6.5) / 5.5)
        hw = 0.72 * taper
        h_k = 0.78 * taper
        # Inverted triangular/trapezoidal structural keel cross-section
        keel_rings.append([
            Vector((-hw, y, z_top)),
            Vector((hw, y, z_top)),
            Vector((hw * 0.42, y, z_top - h_k)),
            Vector((-hw * 0.42, y, z_top - h_k)),
        ])
    add_lofted_solid(bm, keel_rings, m["midnight"], cap_start=True, cap_end=True)

    # Brass lower keel spine rail & diagonal truss ribs
    for i in range(len(keel_ys) - 1):
        ya, yb = keel_ys[i], keel_ys[i + 1]
        za = ENV_CENTER_Z - env_radius_at_y(ya) - 0.52 * (1.0 if abs(ya) <= 6.5 else max(0.38, 1.0 - (abs(ya) - 6.5) / 5.5)) + 0.25
        zb = ENV_CENTER_Z - env_radius_at_y(yb) - 0.52 * (1.0 if abs(yb) <= 6.5 else max(0.38, 1.0 - (abs(yb) - 6.5) / 5.5)) + 0.25
        add_tube(bm, (0.0, ya, za - 0.06), (0.0, yb, zb - 0.06), 0.065, 0.065, segments=6, mat_idx=m["brass"])


# ---------------------------------------------------------------------------
# 2. Cruciform / Biplane Tail Stabilizer Fins + Articulated Rudders & Elevators
# ---------------------------------------------------------------------------

def add_fin_panel(
    bm: bmesh.types.BMesh,
    p_root_le: Vector,
    p_root_te: Vector,
    p_tip_le: Vector,
    p_tip_te: Vector,
    normal_dir: Vector,
    half_thick: float,
    mat_panel: int,
    mat_edge: int,
    n_ribs: int = 3,
) -> None:
    n = normal_dir.normalized() * half_thick
    # Build closed cambered wedge panel (leading edge thicker than trailing edge)
    n_te = normal_dir.normalized() * (half_thick * 0.35)
    v_a0 = bm.verts.new(p_root_le + n)
    v_a1 = bm.verts.new(p_root_te + n_te)
    v_a2 = bm.verts.new(p_tip_te + n_te)
    v_a3 = bm.verts.new(p_tip_le + n)

    v_b0 = bm.verts.new(p_root_le - n)
    v_b1 = bm.verts.new(p_root_te - n_te)
    v_b2 = bm.verts.new(p_tip_te - n_te)
    v_b3 = bm.verts.new(p_tip_le - n)

    quads = [
        (v_a0, v_a1, v_a2, v_a3),
        (v_b3, v_b2, v_b1, v_b0),
        (v_a0, v_a3, v_b3, v_b0),  # LE
        (v_a1, v_b1, v_b2, v_a2),  # TE
        (v_a3, v_a2, v_b2, v_b3),  # Tip
        (v_a0, v_b0, v_b1, v_a1),  # Root
    ]
    for q in quads:
        f = bm.faces.new(q)
        f.material_index = mat_panel

    # Brass/iron leading edge & tip border frame
    add_tube(bm, tuple(p_root_le), tuple(p_tip_le), half_thick * 1.15, half_thick * 0.95, 6, mat_edge)
    add_tube(bm, tuple(p_tip_le), tuple(p_tip_te), half_thick * 0.85, half_thick * 0.55, 5, mat_edge)

    # Chordwise stiffening ribs
    for k in range(1, n_ribs + 1):
        t = k / (n_ribs + 1)
        r_le = p_root_le.lerp(p_tip_le, t)
        r_te = p_root_te.lerp(p_tip_te, t)
        add_tube(bm, tuple(r_le), tuple(r_te), half_thick * 0.85, half_thick * 0.45, 5, mat_edge)


def build_tail_assembly(bm: bmesh.types.BMesh, m: dict[str, int]) -> None:
    ez = ENV_CENTER_Z

    # 1. Dorsal & Ventral Vertical Stabilizer Fins (linen) + Articulated Crimson Rudder Flaps
    # Dorsal fin
    add_fin_panel(
        bm,
        Vector((0.0, -9.2, ez + 1.6)),
        Vector((0.0, -13.6, ez + 0.6)),
        Vector((0.0, -11.4, ez + 4.35)),
        Vector((0.0, -13.6, ez + 4.05)),
        Vector((1.0, 0.0, 0.0)), 0.085, m["linen"], m["brass"], n_ribs=3,
    )
    # Articulated Dorsal Crimson Rudder Flap (hinged at y = -13.75 .. -15.20)
    add_fin_panel(
        bm,
        Vector((0.0, -13.78, ez + 0.65)),
        Vector((0.0, -15.20, ez + 0.85)),
        Vector((0.0, -13.78, ez + 4.00)),
        Vector((0.0, -15.10, ez + 3.70)),
        Vector((1.0, 0.0, 0.0)), 0.065, m["crimson"], m["brass"], n_ribs=2,
    )
    # Ventral fin
    add_fin_panel(
        bm,
        Vector((0.0, -9.4, ez - 1.6)),
        Vector((0.0, -13.6, ez - 0.6)),
        Vector((0.0, -11.6, ez - 3.75)),
        Vector((0.0, -13.6, ez - 3.45)),
        Vector((1.0, 0.0, 0.0)), 0.080, m["linen"], m["brass"], n_ribs=2,
    )
    # Articulated Ventral Crimson Rudder Flap
    add_fin_panel(
        bm,
        Vector((0.0, -13.78, ez - 0.65)),
        Vector((0.0, -15.15, ez - 0.85)),
        Vector((0.0, -13.78, ez - 3.40)),
        Vector((0.0, -15.05, ez - 3.15)),
        Vector((1.0, 0.0, 0.0)), 0.060, m["crimson"], m["brass"], n_ribs=2,
    )
    # Rudder hinge pintle knuckles
    for zh in (ez + 1.4, ez + 2.7, ez + 3.7, ez - 1.4, ez - 2.8):
        add_cylinder(bm, (0.0, -13.68, zh), 0.085, 0.085, 0.22, 6, m["brass"])

    # 2. Port & Starboard Horizontal Stabilizers + Articulated Crimson Elevator Flaps + Biplane Upper Vanes
    for side in (-1.0, 1.0):
        # Main horizontal stabilizer plane
        add_fin_panel(
            bm,
            Vector((side * 1.4, -9.3, ez)),
            Vector((side * 0.6, -13.6, ez)),
            Vector((side * 5.6, -11.4, ez)),
            Vector((side * 5.3, -13.6, ez)),
            Vector((0.0, 0.0, 1.0)), 0.085, m["linen"], m["brass"], n_ribs=3,
        )
        # Articulated Crimson Elevator Flap
        add_fin_panel(
            bm,
            Vector((side * 0.8, -13.78, ez)),
            Vector((side * 1.0, -14.95, ez)),
            Vector((side * 5.2, -13.78, ez)),
            Vector((side * 4.9, -14.85, ez)),
            Vector((0.0, 0.0, 1.0)), 0.060, m["crimson"], m["brass"], n_ribs=2,
        )
        # Secondary upper biplane tail stabilizer vane (classic 1900s box-kite/Zeppelin biplane tail)
        add_fin_panel(
            bm,
            Vector((side * 1.6, -11.2, ez + 1.85)),
            Vector((side * 1.6, -13.2, ez + 1.85)),
            Vector((side * 4.8, -11.8, ez + 1.85)),
            Vector((side * 4.6, -13.2, ez + 1.85)),
            Vector((0.0, 0.0, 1.0)), 0.055, m["linen_aged"], m["iron"], n_ribs=2,
        )
        # Interplane vertical struts between main horizontal fin & upper biplane vane
        for sx_st in (2.4, 4.4):
            add_tube(bm, (side * sx_st, -12.3, ez), (side * sx_st, -12.4, ez + 1.85), 0.042, 0.042, 6, m["iron"])

        # Diagonal tension bracing struts tying tail fins to aft hull & vertical fins
        add_tube(bm, (side * 3.8, -12.5, ez), (0.0, -12.5, ez + 3.4), 0.028, 0.028, 5, m["iron"])
        add_tube(bm, (side * 3.8, -12.5, ez), (0.0, -12.5, ez - 3.0), 0.028, 0.028, 5, m["iron"])
        add_tube(bm, (side * 4.2, -11.6, ez), (side * 2.1, -8.5, ez + 0.8), 0.026, 0.026, 5, m["iron"])


# ---------------------------------------------------------------------------
# 3. Twin Swept Ornithopter / Aero-Foil Side Stabilizer Wings
# ---------------------------------------------------------------------------

def build_side_wings(bm: bmesh.types.BMesh, m: dict[str, int]) -> None:
    """
    Signature 'Winged Airship' swept aero-foil side stabilizer wings (span ~24.4m):
      - Riveted brass leading edges
      - Cambered fabric-ribbed chord panels with 8 scalloped bays per wing
      - Lower aero-foil stub wing + streamlined interplane struts + X wire bracing
    """
    n_bays = 8
    x_root = 3.25
    x_tip = 12.20

    for side in (-1.0, 1.0):
        # Define wing station curves along span u in [0..1]
        def wing_le(u: float) -> Vector:
            x = side * (x_root + (x_tip - x_root) * u)
            y = 2.85 - 2.35 * (u ** 1.15)       # Graceful aft sweep
            z = 0.55 + 0.95 * u - 0.12 * (u ** 2)  # Gentle dihedral + arch
            return Vector((x, y, z))

        def wing_te(u: float) -> Vector:
            x = side * (x_root + (x_tip - x_root) * u)
            chord = 3.90 * (1.0 - 0.44 * (u ** 1.1))
            le = wing_le(u)
            return Vector((x, le.y - chord, le.z - 0.14))

        # Build 8 cambered fabric-ribbed bays with subtle trailing-edge scallop
        for b in range(n_bays):
            u0 = b / n_bays
            u1 = (b + 1) / n_bays
            um = 0.5 * (u0 + u1)

            le0, le1, lem = wing_le(u0), wing_le(u1), wing_le(um)
            te0, te1 = wing_te(u0), wing_te(u1)
            # Trailing-edge ornithopter scallop pulls mid-bay TE forward by 0.22m
            tem = wing_te(um) + Vector((0.0, 0.22, 0.04))

            # Camber mid-chord crest (upper airfoil arch)
            mid0 = le0.lerp(te0, 0.42) + Vector((0.0, 0.0, 0.22))
            mid1 = le1.lerp(te1, 0.42) + Vector((0.0, 0.0, 0.22))
            midm = lem.lerp(tem, 0.42) + Vector((0.0, 0.0, 0.18))

            mat_bay = m["crimson"] if b >= n_bays - 2 else (m["linen"] if b % 2 == 0 else m["linen_aged"])
            thick = Vector((0.0, 0.0, 0.042))

            # Two sub-bays (u0..um and um..u1) for crisp scalloped TE silhouette
            for (pa_le, pa_m, pa_te, pb_le, pb_m, pb_te) in (
                (le0, mid0, te0, lem, midm, tem),
                (lem, midm, tem, le1, mid1, te1),
            ):
                # Upper & lower cambered airfoil skin
                vt = [bm.verts.new(p + thick) for p in (pa_le, pa_m, pa_te, pb_te, pb_m, pb_le)]
                vb = [bm.verts.new(p - thick) for p in (pa_le, pa_m, pa_te, pb_te, pb_m, pb_le)]
                for q in (
                    (vt[0], vt[1], vt[4], vt[5]),
                    (vt[1], vt[2], vt[3], vt[4]),
                    (vb[5], vb[4], vb[1], vb[0]),
                    (vb[4], vb[3], vb[2], vb[1]),
                    (vt[2], vb[2], vb[3], vt[3]),  # TE closure
                ):
                    try:
                        f = bm.faces.new(q)
                        f.material_index = mat_bay
                    except ValueError:
                        pass

            # Riveted brass leading-edge spar segment
            add_tube(bm, tuple(le0), tuple(le1), 0.115 * (1.0 - 0.35 * u0), 0.115 * (1.0 - 0.35 * u1), 8, m["brass"])
            # Mid-chord internal wooden spar
            add_tube(bm, tuple(mid0), tuple(mid1), 0.055, 0.055, 6, m["mahogany"])

        # 9 raised chordwise mahogany/brass wing ribs (including root & tip)
        for b in range(n_bays + 1):
            u = b / n_bays
            le = wing_le(u)
            te = wing_te(u)
            mid = le.lerp(te, 0.42) + Vector((0.0, 0.0, 0.22))
            mat_rib = m["brass"] if b in (0, n_bays) else m["mahogany"]
            add_tube(bm, tuple(le), tuple(mid), 0.055, 0.050, 6, mat_rib)
            add_tube(bm, tuple(mid), tuple(te), 0.050, 0.032, 6, mat_rib)

        # Navigation lamp on each wingtip (Port = Red, Starboard = Teal)
        tip_p = wing_le(1.0)
        add_cylinder(bm, (tip_p.x + side * 0.14, tip_p.y, tip_p.z), 0.09, 0.07, 0.22, 8, m["brass"], (math.pi * 0.5, 0.0, 0.0))
        add_cylinder(
            bm, (tip_p.x + side * 0.16, tip_p.y + 0.12, tip_p.z),
            0.065, 0.055, 0.12, 8, m["nav_red"] if side < 0 else m["nav_teal"],
            (math.pi * 0.5, 0.0, 0.0),
        )

        # Secondary lower aero-foil stabilizer stub wing (X = ±3.1 .. ±7.6m, Z = -0.78m)
        l_le0 = Vector((side * 3.10, 1.90, -0.82))
        l_te0 = Vector((side * 3.10, -0.20, -0.92))
        l_le1 = Vector((side * 7.60, 0.90, -0.45))
        l_te1 = Vector((side * 7.60, -0.80, -0.55))
        add_fin_panel(bm, l_le0, l_te0, l_le1, l_te1, Vector((0.0, 0.0, 1.0)), 0.065, m["linen_aged"], m["brass"], n_ribs=3)

        # Streamlined vertical interplane struts + diagonal X steel wire bracing
        for u_st in (0.22, 0.48):
            x_st = side * (x_root + (x_tip - x_root) * u_st)
            t_low = (abs(x_st) - 3.10) / (7.60 - 3.10)
            p_top_f = wing_le(u_st)
            p_top_a = wing_le(u_st).lerp(wing_te(u_st), 0.65)
            p_bot_f = l_le0.lerp(l_le1, t_low)
            p_bot_a = l_te0.lerp(l_te1, t_low)
            add_tube(bm, tuple(p_bot_f), tuple(p_top_f), 0.048, 0.048, 6, m["mahogany"])
            add_tube(bm, tuple(p_bot_a), tuple(p_top_a), 0.044, 0.044, 6, m["mahogany"])

        # Interplane X-bracing wires + upper hull flying wires + lower keel landing wires
        u_a, u_b = 0.22, 0.48
        add_tube(bm, tuple(wing_le(u_a)), tuple(l_le1), 0.018, 0.018, 4, m["iron"])
        add_tube(bm, tuple(wing_le(u_b)), tuple(l_le0.lerp(l_le1, 0.42)), 0.018, 0.018, 4, m["iron"])
        # Upper hull cabane wires to wing mid/outer span
        add_tube(bm, (side * 2.9, 1.2, ENV_CENTER_Z + 2.4), tuple(wing_le(0.55)), 0.020, 0.020, 4, m["iron"])
        add_tube(bm, (side * 2.9, 0.0, ENV_CENTER_Z + 2.4), tuple(wing_le(0.82)), 0.018, 0.018, 4, m["iron"])
        # Lower keel landing struts to lower stub wing
        add_tube(bm, (side * 0.55, 1.4, -2.55), tuple(l_le0.lerp(l_le1, 0.55)), 0.036, 0.036, 6, m["iron"])
        add_tube(bm, (side * 0.55, -0.4, -2.55), tuple(l_te0.lerp(l_te1, 0.55)), 0.034, 0.034, 6, m["iron"])


# ---------------------------------------------------------------------------
# 4. Suspended Steam Gondola, Boiler Funnels, Whistle, Balcony & Nacelles
# ---------------------------------------------------------------------------

def build_steam_gondola_and_nacelles(bm: bmesh.types.BMesh, m: dict[str, int]) -> None:
    """
    Mahogany-and-brass boat-shaped control gondola suspended beneath the keel:
      - Arched brass-mullioned bridge windows (#FFDA93 glow)
      - Twin vertical copper steam boiler funnels with brass pressure domes
      - Brass steam whistle pipe forward of boiler funnels
      - Aft observation balcony with brass stanchion railings
      - Diagonal steel suspension rigging cables to ventral keel
      - Port & starboard outrigger steel engine nacelles (hubs at ±3.85, +0.20, -3.05)
    """
    # 1. Boat-shaped mahogany hull with midnight-blue lower bilge (y = -5.2 .. +5.4, z = -4.25 .. -2.55)
    hull_stations = [
        (-5.20, 0.45, -3.55, -2.85),  # Aft balcony stern
        (-3.60, 1.10, -4.05, -2.65),  # Aft bulkhead
        (-1.40, 1.28, -4.25, -2.55),  # Boiler room mid-aft
        ( 1.40, 1.28, -4.25, -2.55),  # Mid cabin
        ( 3.60, 1.05, -4.00, -2.60),  # Forward bridge
        ( 5.40, 0.18, -3.45, -2.75),  # Sharp boat bow stem
    ]
    lower_rings = []
    upper_rings = []
    for y, hw, zb, zt in hull_stations:
        zm = 0.5 * (zb + zt) - 0.12
        lower_rings.append([
            Vector((-hw * 0.45, y, zb)),
            Vector(( hw * 0.45, y, zb)),
            Vector(( hw * 0.96, y, zm)),
            Vector((-hw * 0.96, y, zm)),
        ])
        upper_rings.append([
            Vector((-hw * 0.96, y, zm)),
            Vector(( hw * 0.96, y, zm)),
            Vector(( hw * 0.90, y, zt)),
            Vector((-hw * 0.90, y, zt)),
        ])
    add_lofted_solid(bm, lower_rings, m["midnight"], cap_start=True, cap_end=True)
    add_lofted_solid(bm, upper_rings, m["mahogany"], cap_start=True, cap_end=True)

    # Brass rub-rails along both gondola gunwales
    for side in (-1.0, 1.0):
        for i in range(len(hull_stations) - 1):
            ya, hwa, _, zta = hull_stations[i]
            yb, hwb, _, ztb = hull_stations[i + 1]
            add_tube(bm, (side * hwa * 0.94, ya, zta - 0.04), (side * hwb * 0.94, yb, ztb - 0.04), 0.045, 0.045, 6, m["brass"])


    # Round 19: Riveted brass transverse hull frame ribs & keel saddle straps
    for y_rib, hw, zb, zt in hull_stations[1:-1]:
        zm = 0.5 * (zb + zt) - 0.12
        for side in (-1.0, 1.0):
            p_keel = (side * hw * 0.46, y_rib, zb - 0.015)
            p_chine = (side * (hw * 0.98 + 0.018), y_rib, zm)
            p_gunwale = (side * (hw * 0.92 + 0.018), y_rib, zt - 0.02)
            add_tube(bm, p_keel, p_chine, 0.026, 0.028, 4, m["brass"])
            add_tube(bm, p_chine, p_gunwale, 0.028, 0.024, 4, m["brass"])
            add_box(bm, (p_chine[0], y_rib, zm), (0.048, 0.075, 0.075), m["brass"])
        add_tube(bm, (-hw * 0.46, y_rib, zb - 0.015), (hw * 0.46, y_rib, zb - 0.015), 0.026, 0.026, 4, m["brass"])
    # 2. Forward Wheelhouse / Bridge Superstructure with Arched Brass-Mullioned Glowing Windows
    # Cabin box (y = -3.4 .. +4.3, z = -2.60 .. -1.82)
    add_box(bm, (0.0, 0.45, -2.22), (1.72, 7.60, 0.78), m["mahogany"])
    # Curved mahogany & brass cabin roof cap
    add_box(bm, (0.0, 0.45, -1.78), (1.88, 7.85, 0.12), m["midnight"])
    add_box(bm, (0.0, 0.45, -1.70), (1.92, 7.90, 0.04), m["brass"])

    # Forward bay-window nose at y = +4.25 .. +4.75 (3 wrap-around glowing arched bridge panes)
    for ang_deg in (-38.0, 0.0, 38.0):
        ang = math.radians(ang_deg)
        wx = math.sin(ang) * 0.72
        wy = 4.18 + math.cos(ang) * 0.34
        # Glowing window pane + arched top + brass mullion frame
        add_box(bm, (wx, wy, -2.18), (0.44, 0.08, 0.46), m["glow"], (0.0, 0.0, -ang))
        add_cylinder(bm, (wx, wy, -1.95), 0.22, 0.22, 0.08, 8, m["glow"], (math.pi * 0.5, 0.0, -ang))
        # Brass vertical mullions flanking pane
        for dm in (-0.23, 0.23):
            mx = wx + math.cos(ang) * dm
            my = wy - math.sin(ang) * dm
            add_box(bm, (mx, my, -2.15), (0.045, 0.10, 0.56), m["brass"], (0.0, 0.0, -ang))

    # 5 Arched Brass-Mullioned Cabin Windows along each flank (port & starboard)
    for side in (-1.0, 1.0):
        for wy in (3.15, 1.95, 0.75, -0.45, -1.65):
            wx = side * 0.87
            # Glowing arched window recess (staggered X thickness to prevent coplanar z-fighting)
            add_box(bm, (wx, wy, -2.22), (0.06, 0.56, 0.40), m["glow"])
            add_cylinder(bm, (wx, wy, -2.02), 0.28, 0.28, 0.054, 8, m["glow"], (0.0, math.pi * 0.5, 0.0))
            # Brass sill, lintel & central mullion bar
            add_box(bm, (wx + side * 0.022, wy, -2.44), (0.08, 0.66, 0.05), m["brass"])
            add_box(bm, (wx + side * 0.024, wy, -2.14), (0.068, 0.04, 0.54), m["brass"])
            add_box(bm, (wx + side * 0.018, wy - 0.30, -2.16), (0.072, 0.05, 0.52), m["brass"])
            add_box(bm, (wx + side * 0.018, wy + 0.30, -2.16), (0.072, 0.05, 0.52), m["brass"])

    # 3. Twin Vertical Copper Steam Boiler Funnels (Chimney Stacks) with Brass Pressure Domes
    # Mounted port/starboard outside the narrow keel at x = ±1.08, y = -1.65 so they rise cleanly past keel!
    for side in (-1.0, 1.0):
        fx, fy = side * 1.08, -1.65
        # Boiler manifold elbow emerging from engine room flank
        add_tube(bm, (side * 0.75, fy, -2.35), (fx, fy, -2.25), 0.22, 0.20, 10, m["copper"])
        # Brass pressure dome at base of stack
        add_cylinder(bm, (fx, fy, -2.12), 0.26, 0.22, 0.28, 12, m["brass"])
        add_cylinder(bm, (fx, fy, -1.94), 0.22, 0.14, 0.12, 12, m["brass"])
        # Vertical copper steam boiler funnel stack (rises to Z = +0.25m, angled slightly outboard to clear hull)
        add_tube(bm, (fx, fy, -1.92), (fx + side * 0.28, fy - 0.15, 0.15), 0.165, 0.150, 12, m["copper"])
        # Riveted brass collar bands & flared dark-iron crown rim
        add_cylinder(bm, (fx + side * 0.14, fy - 0.07, -0.88), 0.18, 0.18, 0.07, 10, m["brass"])
        add_cylinder(bm, (fx + side * 0.28, fy - 0.15, 0.18), 0.16, 0.22, 0.14, 12, m["iron"])

        # Round 19: Twin additional riveted brass collar bands & diagonal sway brace
        for frac, r_col in ((0.28, 0.186), (0.76, 0.172)):
            bx = fx + side * 0.28 * frac
            by = fy - 0.15 * frac
            bz = -1.92 + 2.07 * frac
            add_cylinder(bm, (bx, by, bz), r_col, r_col, 0.06, 8, m["brass"])
        add_tube(bm, (side * 0.88, fy, -1.76), (fx + side * 0.19, fy - 0.10, -0.52), 0.022, 0.022, 4, m["iron"])
    # 4. Brass Steam Whistle Pipe mounted forward of the boiler funnels (x = +0.96, y = -0.35)
    wx_w, wy_w = 0.96, -0.35
    add_tube(bm, (0.72, wy_w, -2.18), (wx_w, wy_w, -2.10), 0.055, 0.055, 8, m["brass"])
    add_cylinder(bm, (wx_w, wy_w, -1.62), 0.075, 0.075, 0.88, 10, m["brass"])
    add_cylinder(bm, (wx_w, wy_w, -1.14), 0.095, 0.035, 0.14, 10, m["brass"])
    # Secondary chime pipe beside main whistle
    add_cylinder(bm, (wx_w + 0.11, wy_w, -1.72), 0.052, 0.052, 0.62, 8, m["brass"])

    # 5. Aft Observation Balcony (y = -3.40 .. -5.20) with Brass Stanchion Railings & Warm Lantern
    # Balcony floor deck & curved brass railing
    add_box(bm, (0.0, -4.30, -2.72), (1.65, 1.75, 0.10), m["mahogany"])
    rail_pts = [
        (-0.82, -3.45, -1.92),
        (-0.78, -4.35, -1.92),
        (-0.46, -5.12, -1.92),
        ( 0.00, -5.22, -1.92),
        ( 0.46, -5.12, -1.92),
        ( 0.78, -4.35, -1.92),
        ( 0.82, -3.45, -1.92),
    ]
    for i in range(len(rail_pts) - 1):
        p0, p1 = rail_pts[i], rail_pts[i + 1]
        add_tube(bm, p0, p1, 0.028, 0.028, 6, m["brass"])
        add_tube(bm, (p0[0], p0[1], p0[2] - 0.36), (p1[0], p1[1], p1[2] - 0.36), 0.020, 0.020, 5, m["brass"])
    for px, py, pz in rail_pts:
        add_tube(bm, (px, py, -2.70), (px, py, pz + 0.04), 0.026, 0.026, 6, m["brass"])
    # Warm glowing stern brass lantern on balcony aft post
    add_cylinder(bm, (0.0, -5.24, -1.70), 0.11, 0.11, 0.24, 8, m["glow"])
    add_cylinder(bm, (0.0, -5.24, -1.55), 0.14, 0.03, 0.10, 8, m["brass"])

    # 6. Diagonal Steel Suspension Rigging Cables from Gondola to Ventral Keel
    for side in (-1.0, 1.0):
        for y_g, y_k in ((3.4, 5.2), (1.8, 3.0), (0.0, 0.0), (-1.8, -3.0), (-3.4, -5.2), (-4.6, -7.0)):
            z_k = ENV_CENTER_Z - env_radius_at_y(y_k) - 0.20
            add_tube(bm, (side * 0.92, y_g, -2.55), (side * 0.42, y_k, z_k), 0.024, 0.024, 5, m["iron"])

    # Round 19: Taut opposing X-braced keel guy-wires, brass turnbuckles & flank envelope wires
    for side in (-1.0, 1.0):
        stations_g = ((3.4, 5.2), (1.8, 3.0), (0.0, 0.0), (-1.8, -3.0), (-3.4, -5.2))
        for i in range(len(stations_g) - 1):
            y_g0, y_k0 = stations_g[i]
            y_g1, y_k1 = stations_g[i + 1]
            z_k1 = ENV_CENTER_Z - env_radius_at_y(y_k1) - 0.20
            p0 = (side * 0.92, y_g0, -2.55)
            p1 = (side * 0.42, y_k1, z_k1)
            add_tube(bm, p0, p1, 0.015, 0.015, 4, m["iron"])
            mid = ((p0[0] + p1[0]) * 0.5, (p0[1] + p1[1]) * 0.5, (p0[2] + p1[2]) * 0.5)
            add_cylinder(bm, mid, 0.030, 0.030, 0.14, 5, m["brass"])
        ang_env = math.radians(-50.0)
        for y_gw in (-3.2, 0.0, 3.2):
            r_e = env_radius_at_y(y_gw) + 0.02
            p_env = (side * r_e * math.cos(ang_env), y_gw, ENV_CENTER_Z + r_e * math.sin(ang_env))
            p_gon = (side * 1.18, y_gw, -2.62)
            add_tube(bm, p_gon, p_env, 0.016, 0.016, 4, m["iron"])
            mid = ((p_gon[0] + p_env[0]) * 0.5, y_gw, (p_gon[2] + p_env[2]) * 0.5)
            add_cylinder(bm, mid, 0.028, 0.028, 0.12, 5, m["brass"])
    # 7. Outrigger Steel Engine Nacelles (Port & Starboard, hub at x=±3.85, y=+0.20, z=-3.05)
    for side in (-1.0, 1.0):
        nx, ny, nz = side * PROP_HUB_X, PROP_HUB_Y - 1.15, PROP_HUB_Z
        # Torpedo-shaped riveted midnight-steel engine nacelle housing
        nac_ys = [ny - 1.35, ny - 0.85, ny, ny + 0.70, ny + 1.05]
        nac_rs = [0.12, 0.40, 0.48, 0.42, 0.22]
        nac_rings = []
        for y_n, r_n in zip(nac_ys, nac_rs):
            nac_rings.append([
                Vector((nx + r_n * math.cos(2.0 * math.pi * k / 10), y_n, nz + r_n * math.sin(2.0 * math.pi * k / 10)))
                for k in range(10)
            ])
        add_lofted_solid(bm, nac_rings, m["midnight"], cap_start=True, cap_end=True)
        # Brass cowling ring & exhaust pipe on nacelle
        add_cylinder(bm, (nx, ny + 0.72, nz), 0.45, 0.45, 0.14, 12, m["brass"], (math.pi * 0.5, 0.0, 0.0))
        add_tube(bm, (nx + side * 0.35, ny - 0.2, nz + 0.2), (nx + side * 0.42, ny - 1.25, nz + 0.42), 0.065, 0.055, 6, m["copper"])

        # Triangulated outrigger steel truss connecting nacelle to gondola & ventral keel
        add_tube(bm, (side * 1.15, ny + 0.55, -2.85), (nx, ny + 0.45, nz), 0.068, 0.068, 6, m["iron"])
        add_tube(bm, (side * 1.15, ny - 0.65, -2.85), (nx, ny - 0.55, nz), 0.068, 0.068, 6, m["iron"])
        add_tube(bm, (side * 1.00, ny + 0.20, -3.95), (nx, ny + 0.10, nz - 0.22), 0.058, 0.058, 6, m["iron"])
        add_tube(bm, (side * 1.00, ny - 0.55, -3.95), (nx, ny - 0.45, nz - 0.22), 0.058, 0.058, 6, m["iron"])
        # Upper diagonal tension strut from nacelle to lower stub wing root
        add_tube(bm, (nx, ny + 0.10, nz + 0.35), (side * 3.55, 0.45, -0.82), 0.044, 0.044, 6, m["iron"])


# ---------------------------------------------------------------------------
# 5. Separately-Named Hub-Centered 4-Blade Wood Propellers
# ---------------------------------------------------------------------------

def build_propeller_object(
    name: str,
    hub_location: tuple[float, float, float],
    materials: list[bpy.types.Material],
    m: dict[str, int],
    handedness: float = 1.0,
) -> bpy.types.Object:
    """
    Build a 4-blade laminated wood propeller centered at local (0, 0, 0):
      - Shaft along Blender Y => Godot local Z so PrologueAirshipFlightController.gd
        `prop.rotate_z(delta * rad_s)` spins the blades cleanly around the hub center!
      - 4 twisted airfoil mahogany blades with gleaming brass leading-edge tip sheathing.
    """
    bm = bmesh.new()

    # Brass aerodynamic nose spinner cone (+Y forward) & bolted central hub
    add_cylinder(bm, (0.0, 0.16, 0.0), 0.21, 0.04, 0.34, 12, m["brass"], (math.pi * 0.5, 0.0, 0.0))
    add_cylinder(bm, (0.0, -0.06, 0.0), 0.22, 0.22, 0.16, 12, m["brass"], (math.pi * 0.5, 0.0, 0.0))

    # 4 sculpted twisted wood blades sweeping in Blender X-Z plane (Godot X-Y plane)
    blade_len = 1.48  # Diameter = 2.96m
    for k in range(4):
        ang = k * (math.pi * 0.5)
        ca, sa = math.cos(ang), math.sin(ang)
        # Radial unit vector in X-Z plane & tangential unit vector in X-Z plane
        r_vec = Vector((ca, 0.0, sa))
        t_vec = Vector((-sa, 0.0, ca))
        y_vec = Vector((0.0, 1.0, 0.0))

        # 5 spanwise airfoil stations from hub root (r=0.18) to tip (r=1.48)
        stations = [
            (0.18, 0.11, 0.055, 0.48),  # (radius, half_chord, half_thick, pitch_rad)
            (0.50, 0.17, 0.042, 0.38),
            (0.92, 0.20, 0.030, 0.28),
            (1.28, 0.16, 0.020, 0.20),
            (blade_len, 0.07, 0.010, 0.16),
        ]
        blade_rings = []
        for rad, hc, ht, pitch in stations:
            p_angle = pitch * handedness
            # Local chord axis & thickness axis rotated by aerodynamic blade pitch
            c_dir = t_vec * math.cos(p_angle) + y_vec * math.sin(p_angle)
            n_dir = -t_vec * math.sin(p_angle) + y_vec * math.cos(p_angle)
            center = r_vec * rad
            blade_rings.append([
                center + c_dir * hc,
                center + n_dir * ht,
                center - c_dir * hc,
                center - n_dir * ht,
            ])

        # Unified brushed brass propeller blades (saves 1 DC per spinning propeller node)
        add_lofted_solid(bm, blade_rings, m["brass"], cap_start=True, cap_end=True)

    return finalize_mesh_obj(name, bm, materials, location=hub_location, uv_scale=1.0)


# ---------------------------------------------------------------------------
# Main Build, Audit & Export
# ---------------------------------------------------------------------------

def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def main() -> None:
    clear_scene()
    all_mats, m = create_palette()

    # Build unified main airship body (hull + keel + tail + wings + gondola + nacelles)
    # Note: Do NOT put 'prop', 'rotor', or 'fan' in main body name!
    bm_body = bmesh.new()
    build_rigid_envelope(bm_body, m)
    build_tail_assembly(bm_body, m)
    build_side_wings(bm_body, m)
    build_steam_gondola_and_nacelles(bm_body, m)
    obj_body = finalize_mesh_obj("WingedAirship", bm_body, all_mats, location=(0.0, 0.0, 0.0), uv_scale=0.25)

    # Build separate hub-centered spinning 4-blade propellers as children of WingedAirship
    obj_prop_port = build_propeller_object(
        "Propeller_Port",
        (-PROP_HUB_X, PROP_HUB_Y, PROP_HUB_Z),
        all_mats, m, handedness=1.0,
    )
    obj_prop_stbd = build_propeller_object(
        "Propeller_Starboard",
        (PROP_HUB_X, PROP_HUB_Y, PROP_HUB_Z),
        all_mats, m, handedness=-1.0,
    )

    obj_prop_port.parent = obj_body
    obj_prop_stbd.parent = obj_body

    all_objs = [obj_body, obj_prop_port, obj_prop_stbd]

    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    # Comprehensive Audit (in Godot Y-up coordinates: gx=bx, gy=bz, gz=-by)
    total_verts = 0
    total_faces = 0
    total_tris = 0
    min_g = Vector((1e9, 1e9, 1e9))
    max_g = Vector((-1e9, -1e9, -1e9))
    used_mats = set()

    for obj in all_objs:
        me = obj.data
        me.calc_loop_triangles()
        total_verts += len(me.vertices)
        total_faces += len(me.polygons)
        total_tris += len(me.loop_triangles)
        for mat in me.materials:
            used_mats.add(mat.name)
        for v in me.vertices:
            w = obj.matrix_world @ v.co
            gx, gy, gz = w.x, w.z, -w.y
            min_g.x = min(min_g.x, gx)
            min_g.y = min(min_g.y, gy)
            min_g.z = min(min_g.z, gz)
            max_g.x = max(max_g.x, gx)
            max_g.y = max(max_g.y, gy)
            max_g.z = max(max_g.z, gz)

    size_bytes = os.path.getsize(OUTPUT_PATH)
    assert size_bytes < MAX_GLB_BYTES, f"GLB exceeds 1.6 MB: {size_bytes} bytes"
    assert len(used_mats) <= 12, f"Material count {len(used_mats)} exceeds <= 12 budget"
    for obj in all_objs:
        assert obj["audit_signed_volume"] > 0.0, f"Inverted normals detected on {obj.name}!"

    dims_g = max_g - min_g
    print("=== WINGED_AIRSHIP_R2_10_REPORT ===")
    print(f"OUTPUT: {OUTPUT_PATH}")
    print(f"SIZE_BYTES: {size_bytes:,} ({size_bytes / 1024.0:.2f} KB / {size_bytes / (1024.0 * 1024.0):.4f} MB)")
    print(f"TOTAL_VERTS/FACES/TRIS: {total_verts:,} / {total_faces:,} / {total_tris:,}")
    print(f"MATERIALS: {len(used_mats)} (<= 12 budget PASS)")
    print(f"NOSE_AXIS_GODOT: -Z forward (nose at Z={min_g.z:.3f}m, stern at Z={max_g.z:.3f}m)")
    print(f"GODOT_LOCAL_BBOX: min=({min_g.x:.3f}, {min_g.y:.3f}, {min_g.z:.3f}) max=({max_g.x:.3f}, {max_g.y:.3f}, {max_g.z:.3f}) dims=({dims_g.x:.2f}m W x {dims_g.y:.2f}m H x {dims_g.z:.2f}m L)")
    for obj in all_objs:
        loc_g = (obj.location.x, obj.location.z, -obj.location.y)
        me = obj.data
        print(
            f"  NODE {obj.name:22s} parent={obj.parent.name if obj.parent else 'None':14s} "
            f"godot_origin=({loc_g[0]:+.2f},{loc_g[1]:+.2f},{loc_g[2]:+.2f}) "
            f"tris={len(me.loop_triangles):5d} vol={obj['audit_signed_volume']:+.2f}m^3 mats={len(me.materials):2d}"
        )
    print("===================================")


if __name__ == "__main__":
    main()
