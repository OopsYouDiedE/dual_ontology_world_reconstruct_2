#!/usr/bin/env python3
"""
Round 2 Procedural Blender 5.3.0 modeling script for the Hero Airborne Landmark:
Winged Steam Airship (WingedAirship.glb) — East of Babel Prologue.

Round 2 Upgrades:
1. Envelope: 32-sided deep-pillowed gore envelope with 16 longitudinal ribs,
   midnight-blue (#1E2736) nose cone with brass rivet rings & bow mooring ring,
   and twin brass border moldings flanking both vermilion (#B54334) bands.
2. Scalloped Fan Wings (38m span): Double-layered translucent-feel cambered
   canvas membrane with 7 deep scalloped bays per wing, dark timber/iron radial
   ribs + cross battens, circular brass pivot hub discs with bolt rings at root
   and mid-knuckle, and taut diagonal steel tension rigging cables.
3. Steam Gondola & Propulsion: Sculpted midnight-blue & dark-timber boat keel
   with brass-rimmed glowing portholes (#FFDA93), outboard port/starboard
   4-blade brass propeller nacelles, twin steam exhaust chimneys, and biplane
   double-deck trapezoidal tail stabilizers with interplane struts.

Coordinate convention (Blender, before export_yup=True -> Godot (X, Z, -Y)):
- Centered at origin (0, 0, 0), nose pointing +Y (Godot -Z forward).
- Total length: 42.0 m (Y in [-21.0, +21.0]), total wingspan: 38.0 m (X in [-19.0, +19.0]).
"""

import math
import os
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "../../.."))
OUTPUT_PATH = os.path.join(
    REPO_ROOT, "assets", "architecture", "prologue_r16", "WingedAirship.glb"
)


# ---------------------------------------------------------------------------
# Color & Material Helpers
# ---------------------------------------------------------------------------
def srgb_to_linear(c: float) -> float:
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def hex_to_rgba(hex_str: str, alpha: float = 1.0):
    h = hex_str.lstrip("#")
    r = srgb_to_linear(int(h[0:2], 16) / 255.0)
    g = srgb_to_linear(int(h[2:4], 16) / 255.0)
    b = srgb_to_linear(int(h[4:6], 16) / 255.0)
    return (r, g, b, alpha)


def make_pbr_material(
    name: str,
    base_hex: str,
    roughness: float = 0.65,
    metallic: float = 0.0,
    emission_hex: str | None = None,
    emission_strength: float = 0.0,
    alpha: float = 1.0,
    transmission: float = 0.0,
    specular_ior: float | None = None,
    sheen: float = 0.0,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.15,
):
    mat = bpy.data.materials.new(name=name)
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = hex_to_rgba(base_hex, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic

    if specular_ior is not None and "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular_ior

    if sheen > 0.0 and "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = sheen
        if "Sheen Roughness" in bsdf.inputs:
            bsdf.inputs["Sheen Roughness"].default_value = 0.65

    if coat_weight > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
        if "Coat Roughness" in bsdf.inputs:
            bsdf.inputs["Coat Roughness"].default_value = coat_roughness

    if transmission > 0.0 and "Transmission Weight" in bsdf.inputs:
        bsdf.inputs["Transmission Weight"].default_value = transmission

    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
        mat.use_backface_culling = False

    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = hex_to_rgba(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength

    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def create_materials():
    return {
        "canvas": make_pbr_material(
            "Airship_Canvas_Ivory",
            "#EFE7D4",
            roughness=0.82,
            metallic=0.0,
            specular_ior=0.28,
            sheen=0.25,
        ),
        "canvas_aged": make_pbr_material(
            "Airship_Canvas_Aged",
            "#E3D6BC",
            roughness=0.85,
            metallic=0.0,
            specular_ior=0.25,
            sheen=0.22,
        ),
        "canvas_sunlit": make_pbr_material(
            "Airship_Canvas_Sunlit",
            "#F5EFE0",
            roughness=0.80,
            metallic=0.0,
            specular_ior=0.30,
            sheen=0.25,
        ),
        "wing_silk": make_pbr_material(
            "Airship_Wing_Silk_Translucent",
            "#F2E8D0",
            roughness=0.42,
            metallic=0.0,
            alpha=0.58,
            transmission=0.20,
            specular_ior=0.35,
        ),
        "vermilion": make_pbr_material(
            "Airship_Canvas_Vermilion",
            "#B54334",
            roughness=0.62,
            metallic=0.0,
            specular_ior=0.35,
            sheen=0.15,
        ),
        "midnight": make_pbr_material(
            "Airship_Midnight_Hull",
            "#1E2736",
            roughness=0.26,
            metallic=0.42,
            coat_weight=0.45,
            coat_roughness=0.14,
        ),
        "brass": make_pbr_material(
            "Airship_Brass_Trim",
            "#CBA45C",
            roughness=0.22,
            metallic=0.90,
        ),
        "iron": make_pbr_material(
            "Airship_Bronze_Iron_Ribs",
            "#252A32",
            roughness=0.42,
            metallic=0.78,
        ),
        "timber": make_pbr_material(
            "Airship_Dark_Timber",
            "#4A2E1E",
            roughness=0.58,
            metallic=0.04,
        ),
        "lamp": make_pbr_material(
            "Airship_Amber_Lamp",
            "#FFC05A",
            roughness=0.14,
            metallic=0.0,
            emission_hex="#FFB94E",
            emission_strength=3.4,
        ),
        "nav_red": make_pbr_material(
            "Airship_Nav_Port_Red",
            "#E8453C",
            roughness=0.12,
            metallic=0.0,
            emission_hex="#E8453C",
            emission_strength=5.0,
        ),
        "nav_teal": make_pbr_material(
            "Airship_Nav_Starboard_Teal",
            "#3FD4A8",
            roughness=0.12,
            metallic=0.0,
            emission_hex="#3FD4A8",
            emission_strength=5.0,
        ),
        "lens_glass": make_pbr_material(
            "Airship_Lamp_Glass_Lens",
            "#FFF4DC",
            roughness=0.05,
            metallic=0.0,
            alpha=0.26,
            transmission=0.65,
            specular_ior=0.90,
            coat_weight=1.0,
            coat_roughness=0.04,
        ),
        "dark_bronze": make_pbr_material(
            "Airship_Dark_Bronze",
            "#211C16",
            roughness=0.34,
            metallic=0.84,
        ),
        "bridge_amber": make_pbr_material(
            "Airship_Bridge_Amber_Glass",
            "#F5A83E",
            roughness=0.16,
            metallic=0.0,
            emission_hex="#F29E38",
            emission_strength=2.1,
        ),
    }


# ---------------------------------------------------------------------------
# Geometry & UV Helpers
# ---------------------------------------------------------------------------
def assign_box_uv(bm: bmesh.types.BMesh, scale: float = 0.2):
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


# Shift geometry +0.80m in Z so local origin (0,0,0) aligns with the
# mechanical center of mass between the buoyant envelope and ventral gondola.
PIVOT_Z_OFFSET = 0.80


def finalize_bmesh_object(
    name: str,
    bm: bmesh.types.BMesh,
    materials: list,
    smooth: bool = True,
    sharp_angle_deg: float = 74.0,
):
    # Shift vertices to mechanical center-of-mass pivot (keeping object transform strictly identity)
    bmesh.ops.translate(bm, vec=Vector((0.0, 0.0, PIVOT_Z_OFFSET)), verts=bm.verts)

    # Merge coincident vertices (threshold 0.0005m) & purge degenerate faces / isolated verts
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    degen_faces = [f for f in bm.faces if f.calc_area() < 1e-6]
    if degen_faces:
        bmesh.ops.delete(bm, geom=degen_faces, context="FACES_ONLY")
    loose_verts = [v for v in bm.verts if not v.link_faces]
    if loose_verts:
        bmesh.ops.delete(bm, geom=loose_verts, context="VERTS")

    # Enforce 100% outward-facing normals before edge split
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.normal_update()

    # Audit signed volume & degenerate count
    signed_vol = bm.calc_volume(signed=True)
    rem_degen = sum(1 for f in bm.faces if f.calc_area() < 1e-6)

    # Auto-smooth equivalent in Blender 5.3: split sharp edges (>42 deg) so curved hull/cylinders stay smooth
    # while flat timber/metal frames, caps, and brackets keep razor-sharp shading
    if smooth:
        sharp_rad = math.radians(sharp_angle_deg)
        sharp_edges = []
        for e in bm.edges:
            if len(e.link_faces) == 2:
                ang = e.calc_face_angle(0.0)
                if ang > sharp_rad:
                    sharp_edges.append(e)
        if sharp_edges:
            bmesh.ops.split_edges(bm, edges=sharp_edges)
        bm.normal_update()

    assign_box_uv(bm, scale=0.2)

    # Deduplicate & prune unused material slots
    used_mats = []
    old_to_new = {}
    for idx, mat in enumerate(materials):
        if mat not in used_mats:
            used_mats.append(mat)
        old_to_new[idx] = used_mats.index(mat)

    actually_used = set()
    for f in bm.faces:
        f.material_index = old_to_new[f.material_index]
        actually_used.add(f.material_index)

    compact_mats = []
    compact_remap = {}
    for idx, mat in enumerate(used_mats):
        if idx in actually_used:
            compact_remap[idx] = len(compact_mats)
            compact_mats.append(mat)
    for f in bm.faces:
        f.material_index = compact_remap[f.material_index]

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    for mat in compact_mats:
        mesh.materials.append(mat)

    for poly in mesh.polygons:
        poly.use_smooth = smooth

    obj = bpy.data.objects.new(name, mesh)
    obj["audit_signed_volume"] = round(signed_vol, 3)
    obj["audit_degen_faces"] = rem_degen
    bpy.context.collection.objects.link(obj)
    return obj


def add_cylinder_between(
    bm: bmesh.types.BMesh,
    p0: Vector,
    p1: Vector,
    r0: float,
    r1: float | None = None,
    segments: int = 6,
    mat_index: int = 0,
    cap_ends: bool = True,
):
    if r1 is None:
        r1 = r0
    vec = p1 - p0
    if vec.length < 1e-5:
        return
    z_axis = vec.normalized()
    up = Vector((0.0, 0.0, 1.0)) if abs(z_axis.z) < 0.95 else Vector((1.0, 0.0, 0.0))
    x_axis = up.cross(z_axis).normalized()
    y_axis = z_axis.cross(x_axis).normalized()

    ring0 = []
    ring1 = []
    for i in range(segments):
        ang = 2.0 * math.pi * i / segments
        offset_dir = x_axis * math.cos(ang) + y_axis * math.sin(ang)
        ring0.append(bm.verts.new(p0 + offset_dir * r0))
        ring1.append(bm.verts.new(p1 + offset_dir * r1))

    for i in range(segments):
        ni = (i + 1) % segments
        f = bm.faces.new((ring0[i], ring0[ni], ring1[ni], ring1[i]))
        f.material_index = mat_index

    if cap_ends and r0 > 1e-4:
        f0 = bm.faces.new(tuple(reversed(ring0)))
        f0.material_index = mat_index
    if cap_ends and r1 > 1e-4:
        f1 = bm.faces.new(tuple(ring1))
        f1.material_index = mat_index


def add_tube_polyline(
    bm: bmesh.types.BMesh,
    points: list[Vector],
    radius: float,
    segments: int = 6,
    mat_index: int = 0,
    closed: bool = False,
):
    """Creates a continuous watertight tubular rib/ring with shared vertices (no seam gaps)."""
    n = len(points)
    if n < 2:
        return
    rings = []
    for i, p in enumerate(points):
        if closed:
            t = (points[(i + 1) % n] - points[(i - 1) % n]).normalized()
        elif i == 0:
            t = (points[1] - points[0]).normalized()
        elif i == n - 1:
            t = (points[-1] - points[-2]).normalized()
        else:
            t = (points[i + 1] - points[i - 1]).normalized()
        if t.length < 1e-5:
            t = Vector((0, 1, 0))
        up = Vector((0, 0, 1)) if abs(t.z) < 0.92 else Vector((1, 0, 0))
        x_ax = up.cross(t).normalized()
        y_ax = t.cross(x_ax).normalized()
        ring = []
        for s in range(segments):
            ang = 2.0 * math.pi * s / segments
            ring.append(bm.verts.new(p + (x_ax * math.cos(ang) + y_ax * math.sin(ang)) * radius))
        rings.append(ring)

    seg_count = n if closed else n - 1
    for i in range(seg_count):
        r0 = rings[i]
        r1 = rings[(i + 1) % n]
        for s in range(segments):
            ns = (s + 1) % segments
            f = bm.faces.new((r0[s], r0[ns], r1[ns], r1[s]))
            f.material_index = mat_index

    if not closed:
        bm.faces.new(tuple(reversed(rings[0]))).material_index = mat_index
        bm.faces.new(tuple(rings[-1])).material_index = mat_index


def add_box(
    bm: bmesh.types.BMesh,
    center: Vector,
    size: Vector,
    rot_euler: tuple = (0.0, 0.0, 0.0),
    mat_index: int = 0,
):
    mat_rot = Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    mat_scale = Matrix.Diagonal((size.x, size.y, size.z, 1.0))
    xform = Matrix.Translation(center) @ mat_rot @ mat_scale
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=xform)
    vset = set(res["verts"])
    for f in bm.faces:
        if all(v in vset for v in f.verts):
            f.material_index = mat_index


def add_rivet_stud(bm: bmesh.types.BMesh, center: Vector, normal: Vector, radius: float, height: float, mat_index: int):
    p0 = center - normal.normalized() * (height * 0.25)
    p1 = center + normal.normalized() * height
    add_cylinder_between(bm, p0, p1, radius, radius * 0.72, segments=6, mat_index=mat_index, cap_ends=True)


def add_hub_disc_with_bolts(
    bm: bmesh.types.BMesh,
    center: Vector,
    axis: Vector,
    radius: float,
    thickness: float,
    bolt_count: int = 8,
    mat_brass: int = 2,
    mat_iron: int = 1,
):
    """Circular brass pivot hub disc with recessed iron center & perimeter screw bolts."""
    ax = axis.normalized()
    p0 = center - ax * (thickness * 0.5)
    p1 = center + ax * (thickness * 0.5)
    add_cylinder_between(bm, p0, p1, radius, radius, segments=14, mat_index=mat_brass)
    # Center iron axle cap protruding both sides
    add_cylinder_between(
        bm,
        center - ax * (thickness * 0.72),
        center + ax * (thickness * 0.72),
        radius * 0.36,
        radius * 0.36,
        segments=10,
        mat_index=mat_iron,
    )
    # Perimeter bolt ring on both faces of disc
    up = Vector((0, 0, 1)) if abs(ax.z) < 0.92 else Vector((1, 0, 0))
    u_vec = up.cross(ax).normalized()
    v_vec = ax.cross(u_vec).normalized()
    bolt_r = radius * 0.72
    for i in range(bolt_count):
        ang = 2.0 * math.pi * i / bolt_count
        radial = u_vec * math.cos(ang) + v_vec * math.sin(ang)
        for sign in (-1.0, 1.0):
            b_pos = center + radial * bolt_r + ax * (sign * thickness * 0.50)
            add_rivet_stud(bm, b_pos, ax * sign, radius * 0.085, thickness * 0.16, mat_index=mat_iron)


# ---------------------------------------------------------------------------
# Envelope Profile Function (42.0m total length: Y in [-21.0, +21.0])
# ---------------------------------------------------------------------------
HULL_Y_TAIL = -20.6
HULL_Y_NOSE = 19.0


def hull_radius_at_y(y: float) -> float:
    u = (y - HULL_Y_TAIL) / (HULL_Y_NOSE - HULL_Y_TAIL)
    u = max(0.0, min(1.0, u))
    if u <= 0.0 or u >= 1.0:
        return 0.0
    max_r = 6.2
    if u < 0.60:
        t = u / 0.60
        return max_r * (math.sin(t * math.pi * 0.5) ** 0.78)
    t = (1.0 - u) / 0.40
    return max_r * (math.sin(t * math.pi * 0.5) ** 0.62)


# ---------------------------------------------------------------------------
# 1. Main Ribbed Envelope, Vermilion Bands w/ Brass Borders, Nose Rivets & Mooring Ring
# ---------------------------------------------------------------------------
def build_envelope(mats):
    bm = bmesh.new()
    # 0=canvas, 1=vermilion, 2=midnight, 3=brass, 4=iron, 5=timber
    mat_list = [
        mats["canvas"],
        mats["vermilion"],
        mats["midnight"],
        mats["brass"],
        mats["iron"],
        mats["timber"],
        mats["canvas_aged"],
        mats["canvas_sunlit"],
        mats["dark_bronze"],
    ]

    y_stations = [
        -20.6, -19.8, -18.5, -16.8,
        -16.4, -14.9, -13.4,  # Aft vermilion band: -16.4 .. -13.4
        -11.4, -9.3, -7.2, -5.1, -3.0, -0.9, 1.2, 3.3, 5.4,  # Main ivory body
        7.3, 9.2,             # Forward vermilion band: 5.4 .. 9.2
        10.8, 12.4,           # Forward ivory collar: 9.2 .. 12.4
        14.1, 15.8, 17.3, 18.4, 19.0,  # Midnight metal nose cone: 12.4 .. 19.0
    ]

    n_gores = 16
    n_rad = n_gores * 2  # 32 radial vertices -> alternating rib valleys & pillowed gore crests!
    rings = []

    for y in y_stations:
        r = hull_radius_at_y(y)
        if r < 0.08:
            rings.append([bm.verts.new(Vector((0.0, y, 0.0)))])
            continue
        is_metal_nose = y >= 12.4
        ring = []
        for i in range(n_rad):
            ang = 2.0 * math.pi * i / n_rad
            # Even indices sit on longitudinal rib valleys; odd indices bulge outward as pillowed canvas gores
            if is_metal_nose:
                gore_mult = 1.0
            else:
                gore_mult = 0.986 if (i % 2 == 0) else 1.024
            x = math.cos(ang) * r * gore_mult
            z = math.sin(ang) * r * gore_mult * 0.96
            ring.append(bm.verts.new(Vector((x, y, z))))
        rings.append(ring)

    # Skin envelope with color bands
    for yi in range(len(y_stations) - 1):
        y_mid = 0.5 * (y_stations[yi] + y_stations[yi + 1])
        if y_mid >= 12.4:
            m_idx = 2  # midnight nose cone
        elif 5.4 <= y_mid < 9.2:
            m_idx = 1  # forward vermilion band
        elif -16.4 <= y_mid < -13.4:
            m_idx = 1  # aft vermilion band
        elif y_mid < -18.5:
            m_idx = 2  # midnight tail cap
        else:
            m_idx = 0  # ivory canvas

        r0, r1 = rings[yi], rings[yi + 1]
        if len(r0) == 1 and len(r1) > 1:
            tip = r0[0]
            for i in range(n_rad):
                bm.faces.new((tip, r1[(i + 1) % n_rad], r1[i])).material_index = m_idx
        elif len(r0) > 1 and len(r1) == 1:
            tip = r1[0]
            for i in range(n_rad):
                bm.faces.new((r0[i], r0[(i + 1) % n_rad], tip)).material_index = m_idx
        elif len(r0) > 1 and len(r1) > 1:
            for i in range(n_rad):
                ni = (i + 1) % n_rad
                face_mat = m_idx
                if m_idx == 0:
                    # Staggered 3-tone warm parchment / aged linen panel variation per rib bay & gore
                    gore_idx = i // 2
                    pat = (yi * 3 + gore_idx * 5) % 7
                    if pat in (0, 3):
                        face_mat = 6  # aged warm canvas (#E3D6BC)
                    elif pat == 1:
                        face_mat = 7  # sunlit cream canvas (#F5EFE0)
                    else:
                        face_mat = 0  # primary ivory parchment (#EFE7D4)
                bm.faces.new((r0[i], r0[ni], r1[ni], r1[i])).material_index = face_mat

    # Continuous circumferential structural ribs (strong sculptural relief)
    rib_ys = [
        -18.5, -16.4, -13.4, -11.4, -9.3, -7.2, -5.1, -3.0, -0.9,
        1.2, 3.3, 5.4, 9.2, 12.4, 14.1, 15.8, 17.3,
    ]
    for y in rib_ys:
        r = hull_radius_at_y(y)
        if r < 0.35:
            continue
        is_metal = y >= 12.35
        is_brass_ring = is_metal or (y in (-16.4, -13.4, 5.4, 9.2))
        rib_mat = 3 if is_brass_ring else 4
        tube_r = 0.105 if is_brass_ring else 0.068
        # Follow gore_mult + guaranteed >= 0.035m radial clearance to prevent gore clipping & Z-fighting
        pts = []
        for i in range(n_rad):
            ang = 2.0 * math.pi * i / n_rad
            gm = 1.0 if is_metal else (0.986 if (i % 2 == 0) else 1.024)
            rr = r * gm + 0.035 + tube_r * 0.45
            pts.append(Vector((math.cos(ang) * rr, y, math.sin(ang) * rr * 0.96)))
        add_tube_polyline(bm, pts, radius=tube_r, segments=5, mat_index=rib_mat, closed=True)

        # Twin brass border trim flanking BOTH edges of the vermilion bands (#B54334 + #CBA45C, >= 0.04m radial clearance)
        if y in (-16.4, -13.4, 5.4, 9.2):
            offset_dir = 0.26 if y in (-16.4, 5.4) else -0.26
            y2 = y + offset_dir
            r2 = hull_radius_at_y(y2)
            pts2 = []
            for i in range(n_rad):
                ang = 2.0 * math.pi * i / n_rad
                gm = 0.986 if (i % 2 == 0) else 1.024
                rr2 = r2 * gm + 0.040 + 0.032
                pts2.append(Vector((math.cos(ang) * rr2, y2, math.sin(ang) * rr2 * 0.96)))
            add_tube_polyline(bm, pts2, radius=0.062, segments=5, mat_index=3, closed=True)

    # 16 continuous longitudinal longeron ribs nestled in gore valleys
    long_ys = [
        -19.8, -18.5, -16.4, -13.4, -11.4, -9.3, -7.2, -5.1, -3.0, -0.9,
        1.2, 3.3, 5.4, 9.2, 12.4, 14.1, 15.8, 17.3, 18.4,
    ]
    for k in range(n_gores):
        ang = 2.0 * math.pi * (k * 2) / n_rad
        # Body longeron (iron, -19.8 .. 12.4)
        body_pts = []
        nose_pts = []
        for y in long_ys:
            r = hull_radius_at_y(y) * (1.0 if y >= 12.4 else 0.986) + 0.055
            pt = Vector((math.cos(ang) * r, y, math.sin(ang) * r * 0.96))
            if y <= 12.45:
                body_pts.append(pt)
            if y >= 12.35:
                nose_pts.append(pt)
        add_tube_polyline(bm, body_pts, radius=0.062, segments=5, mat_index=4, closed=False)
        add_tube_polyline(bm, nose_pts, radius=0.088, segments=5, mat_index=3, closed=False)

    # Midnight-blue nose cone layered brass rivet bands (4 stations with raised brass straps & fine rivets)
    for y_riv, n_riv, stud_r, strap_w in (
        (12.85, 32, 0.070, 0.22),
        (14.95, 28, 0.060, 0.18),
        (16.55, 24, 0.055, 0.16),
        (17.90, 18, 0.048, 0.14),
    ):
        r_riv = hull_radius_at_y(y_riv) + 0.02
        # Raised thin brass riveted strap band
        r_band_a = hull_radius_at_y(y_riv - strap_w * 0.5) + 0.045
        r_band_b = hull_radius_at_y(y_riv + strap_w * 0.5) + 0.045
        band_a, band_b = [], []
        for i in range(n_rad):
            ang = 2.0 * math.pi * i / n_rad
            ca, sa = math.cos(ang), math.sin(ang)
            band_a.append(bm.verts.new(Vector((ca * r_band_a, y_riv - strap_w * 0.5, sa * r_band_a * 0.96))))
            band_b.append(bm.verts.new(Vector((ca * r_band_b, y_riv + strap_w * 0.5, sa * r_band_b * 0.96))))
        for i in range(n_rad):
            ni = (i + 1) % n_rad
            bm.faces.new((band_a[i], band_a[ni], band_b[ni], band_b[i])).material_index = 3
        # Fine brass rivet studs seated along the strap band
        for i in range(n_riv):
            ang = 2.0 * math.pi * i / n_riv
            nrm = Vector((math.cos(ang), 0.18, math.sin(ang) * 0.96)).normalized()
            pos = Vector((math.cos(ang) * (r_riv + 0.025), y_riv, math.sin(ang) * (r_riv + 0.025) * 0.96))
            add_rivet_stud(bm, pos, nrm, radius=stud_r, height=0.075, mat_index=3)

    # LZ-series stepped brass bow mooring cone + 4 radial reinforcement ribs + articulated mooring ring (exact Y = +21.0m)
    add_cylinder_between(bm, Vector((0, 18.40, 0)), Vector((0, 19.15, 0)), 0.95, 0.50, segments=14, mat_index=3)
    # Recessed dark-iron docking collar ring
    add_cylinder_between(bm, Vector((0, 19.12, 0)), Vector((0, 19.26, 0)), 0.56, 0.54, segments=14, mat_index=4)
    # Fluted conical brass mooring cup & tapered docking spire to Y = +21.00m
    add_cylinder_between(bm, Vector((0, 19.24, 0)), Vector((0, 19.72, 0)), 0.52, 0.24, segments=14, mat_index=3)
    add_cylinder_between(bm, Vector((0, 19.72, 0)), Vector((0, 21.00, 0)), 0.17, 0.02, segments=10, mat_index=3)
    add_cylinder_between(bm, Vector((0, 20.02, 0)), Vector((0, 20.22, 0)), 0.25, 0.25, segments=10, mat_index=3)
    # 4 radial brass mooring cone fins & bow guy-cable shackles
    for k in range(4):
        ang = k * (math.pi * 0.5)
        ca, sa = math.cos(ang), math.sin(ang)
        add_cylinder_between(
            bm,
            Vector((ca * 0.92, 18.45, sa * 0.92)),
            Vector((ca * 0.24, 19.72, sa * 0.24)),
            0.055,
            0.038,
            segments=5,
            mat_index=3,
        )

    # Heavy articulated bow mooring ring (船艏系泊环) & shackle beneath mooring cone
    ring_center = Vector((0.0, 19.52, -0.80))
    moor_pts = [
        ring_center + Vector((0.0, math.cos(2.0 * math.pi * i / 12) * 0.38, math.sin(2.0 * math.pi * i / 12) * 0.38))
        for i in range(12)
    ]
    add_tube_polyline(bm, moor_pts, radius=0.070, segments=5, mat_index=3, closed=True)
    add_cylinder_between(bm, Vector((0, 19.52, -0.22)), Vector((0, 19.52, -0.46)), 0.09, 0.09, segments=6, mat_index=3)

    # Tail brass finial extending to Y = -21.0 m (exact 42.0m length)
    add_cylinder_between(bm, Vector((0, -20.2, 0)), Vector((0, -21.0, 0)), 0.36, 0.04, segments=10, mat_index=3)

    # Broad segmented Wooden Plank Side Strakes + transverse iron clamp straps & brass rivets (overhead_05.png)
    strake_ys = [-10.8, -8.6, -6.4, -4.2, -2.0, 0.2, 2.4, 4.6, 6.8, 9.0]
    ang_lo = math.radians(-30.0)
    ang_hi = math.radians(-14.0)
    for side in (-1.0, 1.0):
        # Build 2 parallel curved plank bands hugging the lower-mid envelope waist
        for band_i in range(2):
            a0 = ang_lo + band_i * 0.5 * (ang_hi - ang_lo)
            a1 = a0 + 0.46 * (ang_hi - ang_lo)
            in_lo, in_hi, out_lo, out_hi = [], [], [], []
            for y in strake_ys:
                r_in = hull_radius_at_y(y) * 1.024 + 0.04
                r_out = r_in + 0.20
                in_lo.append(bm.verts.new(Vector((side * math.cos(a0) * r_in, y, math.sin(a0) * r_in * 0.96))))
                in_hi.append(bm.verts.new(Vector((side * math.cos(a1) * r_in, y, math.sin(a1) * r_in * 0.96))))
                out_lo.append(bm.verts.new(Vector((side * math.cos(a0) * r_out, y, math.sin(a0) * r_out * 0.96))))
                out_hi.append(bm.verts.new(Vector((side * math.cos(a1) * r_out, y, math.sin(a1) * r_out * 0.96))))
            for si in range(len(strake_ys) - 1):
                if side > 0:
                    bm.faces.new((out_lo[si], out_lo[si + 1], out_hi[si + 1], out_hi[si])).material_index = 5
                    bm.faces.new((in_lo[si], in_hi[si], in_hi[si + 1], in_lo[si + 1])).material_index = 5
                    bm.faces.new((in_lo[si], out_lo[si], out_lo[si + 1], in_lo[si + 1])).material_index = 5
                    bm.faces.new((in_hi[si], in_hi[si + 1], out_hi[si + 1], out_hi[si])).material_index = 5
                else:
                    bm.faces.new((out_lo[si], out_hi[si], out_hi[si + 1], out_lo[si + 1])).material_index = 5
                    bm.faces.new((in_lo[si], in_lo[si + 1], in_hi[si + 1], in_hi[si])).material_index = 5
                    bm.faces.new((in_lo[si], in_lo[si + 1], out_lo[si + 1], out_lo[si])).material_index = 5
                    bm.faces.new((in_hi[si], out_hi[si], out_hi[si + 1], in_hi[si + 1])).material_index = 5
            # Cap fore & aft plank ends
            bm.faces.new((in_lo[0], out_lo[0], out_hi[0], in_hi[0])).material_index = 5
            bm.faces.new((in_lo[-1], in_hi[-1], out_hi[-1], out_lo[-1])).material_index = 5

        # Transverse dark-iron rivet clamp straps across wooden side strakes at each station
        for y in strake_ys[1:-1]:
            r_s = hull_radius_at_y(y) * 1.024 + 0.255
            p_lo = Vector((side * math.cos(ang_lo) * r_s, y, math.sin(ang_lo) * r_s * 0.96))
            p_mid = Vector((side * math.cos(0.5 * (ang_lo + ang_hi)) * r_s, y, math.sin(0.5 * (ang_lo + ang_hi)) * r_s * 0.96))
            p_hi = Vector((side * math.cos(ang_hi) * r_s, y, math.sin(ang_hi) * r_s * 0.96))
            add_tube_polyline(bm, [p_lo, p_mid, p_hi], radius=0.058, segments=5, mat_index=4, closed=False)
            # Brass rivet studs clamping each iron strap
            nrm_s = Vector((side * math.cos(0.5 * (ang_lo + ang_hi)), 0.0, math.sin(0.5 * (ang_lo + ang_hi)))).normalized()
            add_rivet_stud(bm, p_lo.lerp(p_mid, 0.5), nrm_s, radius=0.045, height=0.055, mat_index=3)
            add_rivet_stud(bm, p_mid.lerp(p_hi, 0.5), nrm_s, radius=0.045, height=0.055, mat_index=3)

    # Streamlined dorsal spine fin along upper-aft envelope (Y = -1.2m to -13.0m) with brass leading edge
    spine_ys = [-1.2, -3.2, -5.6, -8.2, -10.6, -13.0]
    spine_heights = [0.05, 0.95, 1.65, 2.05, 2.25, 2.15]
    spine_l_base, spine_r_base = [], []
    spine_l_top, spine_r_top = [], []
    spine_crest_pts = []
    for y_sp, h_sp in zip(spine_ys, spine_heights):
        z_hull = hull_radius_at_y(y_sp) * 0.96
        z_top = z_hull + h_sp
        ht_base = 0.16 if y_sp < -2.0 else 0.08
        ht_top = 0.06
        spine_l_base.append(bm.verts.new(Vector((-ht_base, y_sp, z_hull - 0.15))))
        spine_r_base.append(bm.verts.new(Vector((ht_base, y_sp, z_hull - 0.15))))
        spine_l_top.append(bm.verts.new(Vector((-ht_top, y_sp, z_top))))
        spine_r_top.append(bm.verts.new(Vector((ht_top, y_sp, z_top))))
        spine_crest_pts.append(Vector((0.0, y_sp, z_top + 0.03)))

    for si in range(len(spine_ys) - 1):
        # Left & right fin flanks (canvas) and narrow dorsal ridge cap (brass)
        bm.faces.new((spine_l_base[si], spine_l_base[si + 1], spine_l_top[si + 1], spine_l_top[si])).material_index = 0
        bm.faces.new((spine_r_base[si], spine_r_top[si], spine_r_top[si + 1], spine_r_base[si + 1])).material_index = 0
        bm.faces.new((spine_l_top[si], spine_l_top[si + 1], spine_r_top[si + 1], spine_r_top[si])).material_index = 3
        # Vertical dark-iron structural ribs on dorsal spine fin
        z_h = hull_radius_at_y(spine_ys[si + 1]) * 0.96
        add_cylinder_between(
            bm,
            Vector((0.0, spine_ys[si + 1], z_h - 0.05)),
            Vector((0.0, spine_ys[si + 1], z_h + spine_heights[si + 1])),
            0.065,
            0.05,
            segments=5,
            mat_index=4,
        )
    # Cap aft edge of dorsal spine fin & run brass leading-edge/crest molding
    bm.faces.new((spine_l_base[-1], spine_r_base[-1], spine_r_top[-1], spine_l_top[-1])).material_index = 4
    add_tube_polyline(bm, spine_crest_pts, radius=0.075, segments=6, mat_index=3, closed=False)

    # Slender wind-swept vermilion imperial swallowtail pennant with gold trim (艇尾迎风朱红燕尾细旗)
    mast_base = Vector((0.0, -13.0, hull_radius_at_y(-13.0) * 0.96 + 2.05))
    mast_top = Vector((0.0, -13.35, 7.15))
    add_cylinder_between(bm, mast_base, mast_top, 0.065, 0.042, segments=8, mat_index=3)
    # Brass finial sphere atop flagstaff
    res_fin = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=0.11, matrix=Matrix.Translation(mast_top + Vector((0, 0, 0.06))))
    fin_v = set(res_fin["verts"])
    for f in bm.faces:
        if all(v in fin_v for v in f.verts):
            f.material_index = 3

    # Build undulating swallowtail banner streaming aft from Y = -13.35m to Y = -20.55m (7.2m long)
    n_seg = 10
    flag_len = 7.2
    y_start = -13.35
    z_top_start = 7.06
    z_bot_start = 5.96
    top_l, top_r = [], []
    mid_l, mid_r = [], []
    bot_l, bot_r = [], []
    top_edge_pts, bot_edge_pts = [], []

    for i in range(n_seg + 1):
        t = i / n_seg
        y_f = y_start - t * flag_len
        # Gentle wind wave flutter in X & slight upward lift in Z
        wave_x = math.sin(t * math.pi * 2.15) * (0.34 * (t ** 0.85))
        lift_z = 0.42 * (t ** 1.15) + math.sin(t * math.pi * 1.6) * 0.08 * t
        # Taper gently toward tail tips
        half_h = 0.55 * (1.0 - 0.32 * t)
        z_center = 0.5 * (z_top_start + z_bot_start) + lift_z
        z_t = z_center + half_h
        z_b = z_center - half_h
        # For the last 30% (t >= 0.70), split into upper & lower swallowtail V-notched prongs
        thick = 0.022
        top_l.append(bm.verts.new(Vector((wave_x - thick, y_f, z_t))))
        top_r.append(bm.verts.new(Vector((wave_x + thick, y_f, z_t))))
        mid_l.append(bm.verts.new(Vector((wave_x - thick, y_f, z_center))))
        mid_r.append(bm.verts.new(Vector((wave_x + thick, y_f, z_center))))
        bot_l.append(bm.verts.new(Vector((wave_x - thick, y_f, z_b))))
        bot_r.append(bm.verts.new(Vector((wave_x + thick, y_f, z_b))))
        top_edge_pts.append(Vector((wave_x, y_f, z_t)))
        bot_edge_pts.append(Vector((wave_x, y_f, z_b)))

    notch_idx = 7  # swallowtail V-notch starts at segment 7 (70% down the pennant)
    for i in range(n_seg):
        if i < notch_idx:
            # Solid body (upper half + lower half, both faces vermilion)
            bm.faces.new((top_l[i], top_l[i + 1], mid_l[i + 1], mid_l[i])).material_index = 1
            bm.faces.new((top_r[i], mid_r[i], mid_r[i + 1], top_r[i + 1])).material_index = 1
            bm.faces.new((mid_l[i], mid_l[i + 1], bot_l[i + 1], bot_l[i])).material_index = 1
            bm.faces.new((mid_r[i], bot_r[i], bot_r[i + 1], mid_r[i + 1])).material_index = 1
        else:
            # Swallowtail upper prong & lower prong tapering sharply to points at n_seg
            t_in = (i - notch_idx) / (n_seg - notch_idx)
            t_in_next = (i + 1 - notch_idx) / (n_seg - notch_idx)
            # Upper inner V-edge moves from mid toward top
            u0_l = bm.verts.new(mid_l[i].co.lerp(top_l[i].co, t_in))
            u1_l = bm.verts.new(mid_l[i + 1].co.lerp(top_l[i + 1].co, t_in_next))
            u0_r = bm.verts.new(mid_r[i].co.lerp(top_r[i].co, t_in))
            u1_r = bm.verts.new(mid_r[i + 1].co.lerp(top_r[i + 1].co, t_in_next))
            # Lower inner V-edge moves from mid toward bot
            d0_l = bm.verts.new(mid_l[i].co.lerp(bot_l[i].co, t_in))
            d1_l = bm.verts.new(mid_l[i + 1].co.lerp(bot_l[i + 1].co, t_in_next))
            d0_r = bm.verts.new(mid_r[i].co.lerp(bot_r[i].co, t_in))
            d1_r = bm.verts.new(mid_r[i + 1].co.lerp(bot_r[i + 1].co, t_in_next))

            if i < n_seg - 1:
                bm.faces.new((top_l[i], top_l[i + 1], u1_l, u0_l)).material_index = 1
                bm.faces.new((top_r[i], u0_r, u1_r, top_r[i + 1])).material_index = 1
                bm.faces.new((d0_l, d1_l, bot_l[i + 1], bot_l[i])).material_index = 1
                bm.faces.new((d0_r, bot_r[i], bot_r[i + 1], d1_r)).material_index = 1
            else:
                bm.faces.new((top_l[i], top_l[i + 1], u0_l)).material_index = 1
                bm.faces.new((top_r[i], u0_r, top_r[i + 1])).material_index = 1
                bm.faces.new((d0_l, bot_l[i + 1], bot_l[i])).material_index = 1
                bm.faces.new((d0_r, bot_r[i], bot_r[i + 1])).material_index = 1

    # Gold/brass trim borders along top edge, bottom edge, and swallowtail inner V-notch
    add_tube_polyline(bm, top_edge_pts, radius=0.036, segments=5, mat_index=3, closed=False)
    add_tube_polyline(bm, bot_edge_pts, radius=0.036, segments=5, mat_index=3, closed=False)
    notch_c = 0.5 * (mid_l[notch_idx].co + mid_r[notch_idx].co)
    add_cylinder_between(bm, notch_c, top_edge_pts[-1], 0.028, 0.022, segments=5, mat_index=3)
    add_cylinder_between(bm, notch_c, bot_edge_pts[-1], 0.028, 0.022, segments=5, mat_index=3)

    # LZ 1-style twin outrigger side-mounted brass propellers on streamlined lattice struts (hull flanks at Y = -7.8m)
    for side in (-1.0, 1.0):
        out_x = side * 6.85
        out_y = -7.80
        out_z = -1.75
        r_f = hull_radius_at_y(out_y)
        r_f_fore = hull_radius_at_y(out_y + 1.6)
        r_f_aft = hull_radius_at_y(out_y - 1.6)
        # Streamlined triangular iron/brass lattice outrigger struts from hull flank to bevel-gear pod
        p_gear = Vector((out_x, out_y, out_z))
        p_hull_top = Vector((side * r_f * 0.94, out_y, -0.45))
        p_hull_fore = Vector((side * r_f_fore * 0.92, out_y + 1.6, -2.05))
        p_hull_aft = Vector((side * r_f_aft * 0.92, out_y - 1.6, -2.05))
        p_hull_bot = Vector((side * r_f * 0.80, out_y, -3.25))
        for p_anchor in (p_hull_top, p_hull_fore, p_hull_aft, p_hull_bot):
            add_cylinder_between(bm, p_anchor, p_gear, 0.072, 0.056, segments=5, mat_index=8)
        # Diagonal lattice cross-bracing inside outrigger frame
        add_cylinder_between(bm, p_hull_top.lerp(p_gear, 0.5), p_hull_fore.lerp(p_gear, 0.5), 0.036, 0.036, segments=5, mat_index=3)
        add_cylinder_between(bm, p_hull_top.lerp(p_gear, 0.5), p_hull_aft.lerp(p_gear, 0.5), 0.036, 0.036, segments=5, mat_index=3)
        add_cylinder_between(bm, p_hull_bot.lerp(p_gear, 0.5), p_hull_fore.lerp(p_gear, 0.5), 0.036, 0.036, segments=5, mat_index=3)
        # Brass bevel-gearbox pod + drive shaft
        add_cylinder_between(bm, p_gear + Vector((0, 0.55, 0)), p_gear + Vector((0, -0.58, 0)), 0.24, 0.20, segments=10, mat_index=3)
        add_cylinder_between(bm, p_gear + Vector((0, 0.55, 0)), p_gear + Vector((0, 0.88, 0)), 0.24, 0.04, segments=10, mat_index=3)
        # 4-blade gleaming brass LZ-1 outrigger propeller at aft of bevel-gear pod
        p_prop = p_gear + Vector((0.0, -0.66, 0.0))
        add_cylinder_between(bm, p_prop + Vector((0, 0.08, 0)), p_prop + Vector((0, -0.28, 0)), 0.16, 0.025, segments=8, mat_index=3)
        for k in range(4):
            ang = k * (math.pi * 0.5) + math.pi * 0.25
            b_dir = Vector((math.cos(ang), 0.0, math.sin(ang)))
            add_box(
                bm,
                p_prop + b_dir * 0.68,
                Vector((0.20, 0.04, 1.08)),
                rot_euler=(0.0, ang - math.pi * 0.5, 0.30 * side),
                mat_index=3,
            )

    # Crisp gilded imperial chevron zig-zag trim band around forward bow collar (Y = 10.15m <-> 11.45m)
    chev_pts = []
    for i in range(n_rad):
        ang = 2.0 * math.pi * i / n_rad
        y_c = 11.45 if (i % 2 == 0) else 10.15
        gm = 0.986 if (i % 2 == 0) else 1.024
        rr = hull_radius_at_y(y_c) * gm + 0.055
        chev_pts.append(Vector((math.cos(ang) * rr, y_c, math.sin(ang) * rr * 0.96)))
    add_tube_polyline(bm, chev_pts, radius=0.068, segments=5, mat_index=3, closed=True)

    # Swept gilded flank chevron accents across the forward vermilion band (visible in cam1 & cam4)
    for side in (-1.0, 1.0):
        flank_chev = []
        for ang_deg, y_fc in ((-42.0, 6.2), (-24.0, 8.3), (-6.0, 6.2)):
            ang_r = math.radians(ang_deg)
            rr_f = hull_radius_at_y(y_fc) * 1.024 + 0.062
            flank_chev.append(Vector((side * math.cos(ang_r) * rr_f, y_fc, math.sin(ang_r) * rr_f * 0.96)))
        add_tube_polyline(bm, flank_chev, radius=0.062, segments=5, mat_index=3, closed=False)

    return finalize_bmesh_object("Airship_Envelope", bm, mat_list, smooth=True)


# ---------------------------------------------------------------------------
# 2. Ventral Steam Gondola, Portholes, Outboard Twin Propellers & Steam Chimneys
# ---------------------------------------------------------------------------
def build_gondola(mats):
    bm = bmesh.new()
    # 0=midnight, 1=brass, 2=iron, 3=lamp, 4=timber
    mat_list = [mats["midnight"], mats["brass"], mats["iron"], mats["lamp"], mats["timber"], mats["lens_glass"], mats["dark_bronze"], mats["bridge_amber"]]

    # Sculpted boat-shaped keel hull (midnight steel lower hull + dark timber upper deckhouse)
    sections = [
        (6.4,  0.55, -4.60, -5.85),
        (5.2,  1.48, -4.75, -6.95),
        (2.5,  1.74, -5.05, -7.58),
        (-1.5, 1.68, -5.00, -7.52),
        (-6.0, 1.44, -4.70, -7.08),
        (-11.0, 1.06, -4.15, -6.28),
        (-15.5, 0.72, -3.20, -5.12),
        (-18.2, 0.38, -2.30, -3.95),
    ]

    rings = []
    for y, hw, zt, zb in sections:
        zm_hi = zt - 0.32 * (zt - zb)
        zm_lo = zb + 0.28 * (zt - zb)
        pts = [
            Vector((0.0, y, zt)),
            Vector((hw * 0.74, y, zt - 0.14)),
            Vector((hw, y, zm_hi)),
            Vector((hw * 0.82, y, zm_lo)),
            Vector((0.0, y, zb)),
            Vector((-hw * 0.82, y, zm_lo)),
            Vector((-hw, y, zm_hi)),
            Vector((-hw * 0.74, y, zt - 0.14)),
        ]
        rings.append([bm.verts.new(p) for p in pts])

    for si in range(len(rings) - 1):
        r0, r1 = rings[si], rings[si + 1]
        for i in range(8):
            ni = (i + 1) % 8
            f = bm.faces.new((r0[i], r0[ni], r1[ni], r1[i]))
            # Upper gunwale planks in dark timber, lower hull in midnight steel
            f.material_index = 4 if i in (0, 1, 6, 7) else 0

    bm.faces.new(tuple(rings[0])).material_index = 0
    bm.faces.new(tuple(reversed(rings[-1]))).material_index = 0

    # Continuous brass keel spine & longitudinal rubbing strakes
    keel_pts = [Vector((0, y, zb - 0.08)) for y, _, _, zb in sections]
    add_tube_polyline(bm, keel_pts, radius=0.14, segments=6, mat_index=1)

    # Transverse ribbed brass keel reinforcement bands with rivets (艇腹龙骨黄铜铆钉加强带)
    def gondola_profile_at_y(yq: float):
        for idx_s in range(len(sections) - 1):
            y0, hw0, zt0, zb0 = sections[idx_s]
            y1, hw1, zt1, zb1 = sections[idx_s + 1]
            if y1 <= yq <= y0:
                f = (y0 - yq) / max(1e-5, (y0 - y1))
                return (
                    hw0 + (hw1 - hw0) * f,
                    zt0 + (zt1 - zt0) * f,
                    zb0 + (zb1 - zb0) * f,
                )
        return sections[-1][1], sections[-1][2], sections[-1][3]

    for y_band in (4.2, 2.2, -1.6, -4.0, -6.6, -9.2, -12.2, -15.0):
        hw_b, zt_b, zb_b = gondola_profile_at_y(y_band)
        zm_hi_b = zt_b - 0.32 * (zt_b - zb_b)
        zm_lo_b = zb_b + 0.28 * (zt_b - zb_b)
        # U-shaped brass strap wrapping lower flanks & belly (+0.05m proud of hull)
        band_pts = [
            Vector((-(hw_b + 0.05), y_band, zm_hi_b)),
            Vector((-(hw_b * 0.84 + 0.05), y_band, zm_lo_b - 0.02)),
            Vector((0.0, y_band, zb_b - 0.06)),
            Vector(((hw_b * 0.84 + 0.05), y_band, zm_lo_b - 0.02)),
            Vector(((hw_b + 0.05), y_band, zm_hi_b)),
        ]
        add_tube_polyline(bm, band_pts, radius=0.062, segments=6, mat_index=1, closed=False)
        # Fine brass rivets seated along the ribbed keel strap
        for p_riv in band_pts[1:-1]:
            nrm_r = Vector((p_riv.x, 0.0, -1.2)).normalized()
            add_rivet_stud(bm, p_riv, nrm_r, radius=0.048, height=0.065, mat_index=1)
    for side in (-1.0, 1.0):
        hi_pts = [Vector((side * (hw + 0.06), y, zt - 0.32 * (zt - zb))) for y, hw, zt, zb in sections]
        lo_pts = [Vector((side * (hw * 0.84 + 0.05), y, zb + 0.28 * (zt - zb))) for y, hw, zt, zb in sections]
        add_tube_polyline(bm, hi_pts, radius=0.085, segments=5, mat_index=1)
        add_tube_polyline(bm, lo_pts, radius=0.065, segments=5, mat_index=1)

    # Suspension struts + crisscross dark-iron tension rigging cables (斜交悬吊钢索)
    strut_ys = [3.5, 0.5, -3.0, -7.0, -11.5]
    for side in (-1.0, 1.0):
        top_pts = []
        bot_pts = []
        for y_strut in strut_ys:
            r_hull = hull_radius_at_y(y_strut)
            p_top = Vector((side * r_hull * 0.44, y_strut, -r_hull * 0.82))
            p_bot = Vector((side * 1.18, y_strut, -4.9 if y_strut > -6.0 else -4.15))
            top_pts.append(p_top)
            bot_pts.append(p_bot)
            add_cylinder_between(bm, p_top, p_bot, 0.085, 0.085, segments=6, mat_index=1)
        # X-braced dark-iron suspension cables between every adjacent bay
        for bi in range(len(strut_ys) - 1):
            add_cylinder_between(bm, top_pts[bi], bot_pts[bi + 1], 0.028, 0.028, segments=5, mat_index=2)
            add_cylinder_between(bm, bot_pts[bi], top_pts[bi + 1], 0.028, 0.028, segments=5, mat_index=2)

    # High-pressure brass steam piping, pressure gauge dials & aft brass relief valves
    for side in (-1.0, 1.0):
        # Twin parallel curved high-pressure brass steam pipes along gondola outer flanks
        pipe_upper = [
            Vector((side * 1.76,  1.2, -5.55)),
            Vector((side * 1.78, -1.5, -5.50)),
            Vector((side * 1.62, -4.6, -5.35)),
            Vector((side * 1.38, -8.0, -4.85)),
            Vector((side * 1.08, -11.5, -4.25)),
            Vector((side * 0.82, -14.8, -3.55)),
        ]
        pipe_lower = [p + Vector((side * 0.03, 0.0, -0.26)) for p in pipe_upper]
        add_tube_polyline(bm, pipe_upper, radius=0.055, segments=6, mat_index=1, closed=False)
        add_tube_polyline(bm, pipe_lower, radius=0.045, segments=6, mat_index=1, closed=False)
        # Iron pipe clamp collars along flanks
        for p_u, p_l in zip(pipe_upper[1:-1], pipe_lower[1:-1]):
            add_cylinder_between(bm, p_u + Vector((0, 0, 0.07)), p_l - Vector((0, 0, 0.07)), 0.068, 0.068, segments=6, mat_index=2)
        # Branch feed pipe from gondola steam conduit into outboard engine nacelle
        add_cylinder_between(bm, Vector((side * 1.62, -4.4, -5.35)), Vector((side * 2.95, -4.5, -5.55)), 0.052, 0.048, segments=6, mat_index=1)

        # Circular brass pressure gauge dials (气压表圆盘) on midship gondola flanks
        for y_g, hw_g, z_g in ((-1.0, 1.74, -5.65), (-3.2, 1.64, -5.52)):
            g_in = Vector((side * (hw_g - 0.02), y_g, z_g))
            g_out = Vector((side * (hw_g + 0.14), y_g, z_g))
            add_cylinder_between(bm, g_in, g_out, 0.24, 0.24, segments=12, mat_index=1)
            add_cylinder_between(bm, g_out - Vector((side * 0.02, 0, 0)), g_out + Vector((side * 0.02, 0, 0)), 0.18, 0.18, segments=12, mat_index=3)
            # Dark-iron gauge indicator needle
            add_box(bm, g_out + Vector((side * 0.03, 0.03, 0.04)), Vector((0.02, 0.13, 0.025)), rot_euler=(0.55, 0.0, 0.0), mat_index=2)

        # Aft brass steam relief valve manifold (尾部铜质排汽阀)
        v_base = Vector((side * 0.78, -14.8, -3.55))
        v_top = v_base + Vector((side * 0.22, -0.15, 0.36))
        add_cylinder_between(bm, v_base, v_top, 0.08, 0.06, segments=8, mat_index=1)
        # Brass relief nozzle & spoked valve wheel ring
        add_cylinder_between(bm, v_top, v_top + Vector((side * 0.26, -0.35, 0.18)), 0.055, 0.085, segments=8, mat_index=1)
        wheel_c = v_top + Vector((side * 0.08, 0.12, 0.08))
        wheel_pts = [
            wheel_c + Vector((0.0, math.cos(2.0 * math.pi * i / 10) * 0.16, math.sin(2.0 * math.pi * i / 10) * 0.16))
            for i in range(10)
        ]
        add_tube_polyline(bm, wheel_pts, radius=0.025, segments=5, mat_index=1, closed=True)

    # Forward glowing amber observation dome + brass meridian ribs
    res_bow = bmesh.ops.create_uvsphere(
        bm,
        u_segments=14,
        v_segments=8,
        radius=1.0,
        matrix=Matrix.Translation(Vector((0.0, 6.25, -5.55))) @ Matrix.Diagonal((1.18, 1.45, 0.95, 1.0)),
    )
    bow_verts = set(res_bow["verts"])
    for f in bm.faces:
        if all(v in bow_verts for v in f.verts):
            f.material_index = 3

    for deg in (-60, -30, 0, 30, 60):
        ang = math.radians(deg)
        pts = [
            Vector((
                math.sin(ang) * math.cos(math.radians(-55 + step * 18)) * 1.22,
                6.25 + math.cos(ang) * math.cos(math.radians(-55 + step * 18)) * 1.49,
                -5.55 + math.sin(math.radians(-55 + step * 18)) * 0.99,
            ))
            for step in range(7)
        ]
        add_tube_polyline(bm, pts, radius=0.055, segments=5, mat_index=1)

    # Midship ventral searchlight: deep dark-iron lamp housing + recessed amber core + curved glass + brass bezel & cross-grille
    # Deep recessed glowing amber emitter seated inside the dark-iron lamp housing (eliminates flat white disc look)
    res_mid = bmesh.ops.create_uvsphere(
        bm,
        u_segments=14,
        v_segments=8,
        radius=1.0,
        matrix=Matrix.Translation(Vector((0.0, 0.4, -7.32))) @ Matrix.Diagonal((0.76, 1.04, 0.34, 1.0)),
    )
    mid_verts = set(res_mid["verts"])
    for f in bm.faces:
        if all(v in mid_verts for v in f.verts):
            f.material_index = 3

    # Deep recessed curved optical glass lens seated inside the brass bezel cavity
    res_lens = bmesh.ops.create_uvsphere(
        bm,
        u_segments=14,
        v_segments=8,
        radius=1.0,
        matrix=Matrix.Translation(Vector((0.0, 0.4, -7.42))) @ Matrix.Diagonal((0.86, 1.16, 0.42, 1.0)),
    )
    lens_verts = set(res_lens["verts"])
    for f in bm.faces:
        if all(v in lens_verts for v in f.verts):
            f.material_index = 5

    # Stepped chamfered outer brass bezel + recessed dark-iron inner barrel wall
    n_bez = 16
    bez_top, bez_mid, bez_bot, bez_in = [], [], [], []
    for i in range(n_bez):
        ang = 2.0 * math.pi * i / n_bez
        ca, sa = math.cos(ang), math.sin(ang)
        bez_top.append(bm.verts.new(Vector((ca * 1.16, 0.4 + sa * 1.50, -7.24))))
        bez_mid.append(bm.verts.new(Vector((ca * 1.08, 0.4 + sa * 1.41, -7.50))))
        bez_bot.append(bm.verts.new(Vector((ca * 0.94, 0.4 + sa * 1.26, -7.74))))
        bez_in.append(bm.verts.new(Vector((ca * 0.84, 0.4 + sa * 1.14, -7.42))))
    for i in range(n_bez):
        ni = (i + 1) % n_bez
        bm.faces.new((bez_top[i], bez_top[ni], bez_mid[ni], bez_mid[i])).material_index = 1
        bm.faces.new((bez_mid[i], bez_mid[ni], bez_bot[ni], bez_bot[i])).material_index = 1
        # Inner recessed dark-iron bezel lip returning up into the glass cavity (creates real 3D recessed shadow!)
        bm.faces.new((bez_bot[i], bez_bot[ni], bez_in[ni], bez_in[i])).material_index = 2
        if i % 2 == 0:
            ang = 2.0 * math.pi * i / n_bez
            p_stud = Vector((math.cos(ang) * 1.12, 0.4 + math.sin(ang) * 1.45, -7.38))
            add_rivet_stud(bm, p_stud, Vector((math.cos(ang), math.sin(ang), -0.42)), radius=0.046, height=0.058, mat_index=1)

    # Outer brass protective cross-grille (bezel + cross-grille + inner concentric guard ring)
    # Longitudinal arched brass grille bar
    g_long = [
        Vector((0.0, 0.4 + math.cos(math.radians(-80 + step * 20)) * 1.26, -7.68 - math.sin(math.radians(10 + step * 20)) * 0.24))
        for step in range(9)
    ]
    # Transverse arched brass grille bar
    g_trans = [
        Vector((math.cos(math.radians(-80 + step * 20)) * 0.94, 0.4, -7.68 - math.sin(math.radians(10 + step * 20)) * 0.24))
        for step in range(9)
    ]
    add_tube_polyline(bm, g_long, radius=0.048, segments=6, mat_index=1, closed=False)
    add_tube_polyline(bm, g_trans, radius=0.048, segments=6, mat_index=1, closed=False)
    # Concentric inner brass protective ring & center boss nut
    inner_ring = [
        Vector((math.cos(2.0 * math.pi * i / 12) * 0.50, 0.4 + math.sin(2.0 * math.pi * i / 12) * 0.66, -7.86))
        for i in range(12)
    ]
    add_tube_polyline(bm, inner_ring, radius=0.038, segments=5, mat_index=1, closed=True)
    add_cylinder_between(bm, Vector((0.0, 0.4, -7.84)), Vector((0.0, 0.4, -7.98)), 0.11, 0.08, segments=8, mat_index=1)

    # Outer convex optical glass dome over forward bow searchlight as well
    res_bow_lens = bmesh.ops.create_uvsphere(
        bm,
        u_segments=14,
        v_segments=8,
        radius=1.0,
        matrix=Matrix.Translation(Vector((0.0, 6.28, -5.55))) @ Matrix.Diagonal((1.21, 1.48, 0.98, 1.0)),
    )
    bl_verts = set(res_bow_lens["verts"])
    for f in bm.faces:
        if all(v in bl_verts for v in f.verts):
            f.material_index = 5

    # Side glowing brass-rimmed portholes & arched observation windows along gondola flanks
    for side in (-1.0, 1.0):
        for idx, y_win in enumerate((3.8, 2.3, 0.8, -0.7, -2.2, -3.8, -5.5, -7.3, -9.2)):
            t_along = max(0.0, min(1.0, (5.0 - y_win) / 16.0))
            hw = 1.72 * (1.0 - 0.35 * t_along)
            z_win = -6.12 + 0.84 * t_along
            if idx < 4:
                # Forward recessed cabin windows: dark-iron reveal shadow box + protruding brass frame + glowing pane
                add_box(bm, Vector((side * (hw - 0.06), y_win, z_win)), Vector((0.16, 0.84, 0.56)), mat_index=3)
                # Recessed dark-iron shadow reveal surround
                add_box(bm, Vector((side * (hw + 0.03), y_win, z_win + 0.31)), Vector((0.14, 0.94, 0.06)), mat_index=2)
                add_box(bm, Vector((side * (hw + 0.03), y_win, z_win - 0.31)), Vector((0.14, 0.94, 0.06)), mat_index=2)
                # Protruding brass outer window frame & vertical mullions
                add_box(bm, Vector((side * (hw + 0.09), y_win, z_win + 0.32)), Vector((0.11, 1.00, 0.08)), mat_index=1)
                add_box(bm, Vector((side * (hw + 0.09), y_win, z_win - 0.32)), Vector((0.11, 1.00, 0.08)), mat_index=1)
                add_box(bm, Vector((side * (hw + 0.09), y_win + 0.46, z_win)), Vector((0.11, 0.08, 0.68)), mat_index=1)
                add_box(bm, Vector((side * (hw + 0.09), y_win - 0.46, z_win)), Vector((0.11, 0.08, 0.68)), mat_index=1)
                for dy in (-0.22, 0.22):
                    add_box(bm, Vector((side * (hw + 0.08), y_win + dy, z_win)), Vector((0.06, 0.05, 0.60)), mat_index=1)
            else:
                # Aft circular portholes with protruding brass ring bezel, recessed dark-iron reveal & deep amber glass
                p_deep = Vector((side * (hw - 0.06), y_win, z_win))
                p_glass = Vector((side * (hw + 0.04), y_win, z_win))
                p_bezel = Vector((side * (hw + 0.13), y_win, z_win))
                # Dark-iron recessed barrel wall (open-ended so it never occludes glass) & recessed glowing amber glass
                add_cylinder_between(bm, p_deep, p_bezel, 0.32, 0.32, segments=12, mat_index=2, cap_ends=False)
                add_cylinder_between(bm, p_deep, p_glass + Vector((side * 0.02, 0, 0)), 0.27, 0.27, segments=12, mat_index=3, cap_ends=True)
                # Protruding circular brass torus-like bezel collar (creates real recessed shadow cavity!)
                ring_pts = [
                    p_bezel + Vector((0.0, math.cos(2.0 * math.pi * i / 12) * 0.32, math.sin(2.0 * math.pi * i / 12) * 0.32))
                    for i in range(12)
                ]
                add_tube_polyline(bm, ring_pts, radius=0.068, segments=6, mat_index=1, closed=True)
                # 4 tiny brass clamping lugs around porthole bezel + fine brass horizontal crossbar
                for k in range(4):
                    ang = k * (math.pi * 0.5) + math.pi * 0.25
                    lug_p = p_bezel + Vector((0.0, math.cos(ang) * 0.37, math.sin(ang) * 0.37))
                    add_cylinder_between(bm, lug_p - Vector((side * 0.05, 0, 0)), lug_p + Vector((side * 0.04, 0, 0)), 0.042, 0.032, segments=5, mat_index=1)
                add_cylinder_between(bm, p_bezel + Vector((0, -0.28, 0)), p_bezel + Vector((0, 0.28, 0)), 0.026, 0.026, segments=5, mat_index=1)

    # Outboard Port & Starboard Brass Propulsion Nacelles + 4-Blade Brass Propellers
    for side in (-1.0, 1.0):
        nac_x = side * 3.15
        nac_y = -4.6
        nac_z = -5.75
        # Outrigger A-frame struts connecting gondola to engine nacelle
        add_cylinder_between(bm, Vector((side * 1.45, -3.5, -5.65)), Vector((nac_x, nac_y + 0.7, nac_z)), 0.10, 0.08, segments=6, mat_index=2)
        add_cylinder_between(bm, Vector((side * 1.40, -5.8, -5.75)), Vector((nac_x, nac_y - 0.7, nac_z)), 0.10, 0.08, segments=6, mat_index=2)
        add_cylinder_between(bm, Vector((side * 1.35, -4.6, -6.75)), Vector((nac_x, nac_y, nac_z - 0.22)), 0.08, 0.07, segments=6, mat_index=1)
        # Streamlined engine pod (midnight steel body + brass nose/tail caps)
        add_cylinder_between(bm, Vector((nac_x, nac_y + 1.15, nac_z)), Vector((nac_x, nac_y + 1.55, nac_z)), 0.42, 0.12, segments=10, mat_index=1)
        add_cylinder_between(bm, Vector((nac_x, nac_y - 1.05, nac_z)), Vector((nac_x, nac_y + 1.15, nac_z)), 0.38, 0.44, segments=10, mat_index=0)
        add_cylinder_between(bm, Vector((nac_x, nac_y - 1.55, nac_z)), Vector((nac_x, nac_y - 1.05, nac_z)), 0.16, 0.38, segments=10, mat_index=1)
        # 4-blade brass-sheathed propeller + bolted brass hub flange + stepped conical spinner + brass guard ring
        p_hub = Vector((nac_x, nac_y - 1.62, nac_z))
        # Stepped hub collar: dark-iron backing flange + brass bolt ring + tapered brass spinner cone
        add_cylinder_between(bm, p_hub + Vector((0, 0.24, 0)), p_hub + Vector((0, 0.06, 0)), 0.30, 0.28, segments=12, mat_index=2)
        add_cylinder_between(bm, p_hub + Vector((0, 0.08, 0)), p_hub + Vector((0, -0.08, 0)), 0.28, 0.24, segments=12, mat_index=1)
        add_cylinder_between(bm, p_hub + Vector((0, -0.08, 0)), p_hub + Vector((0, -0.46, 0)), 0.22, 0.03, segments=12, mat_index=1)
        for k in range(4):
            ang = k * (math.pi * 0.5) + math.pi * 0.25
            b_dir = Vector((math.cos(ang), 0.0, math.sin(ang)))
            t_dir = Vector((-math.sin(ang), 0.0, math.cos(ang)))
            # Brass blade-root clamp socket entering hub
            add_cylinder_between(bm, p_hub + b_dir * 0.14, p_hub + b_dir * 0.42, 0.095, 0.075, segments=6, mat_index=1)
            # Laminated dark-timber blade core
            add_box(
                bm,
                p_hub + b_dir * 0.86,
                Vector((0.26, 0.048, 1.24)),
                rot_euler=(0.0, ang - math.pi * 0.5, 0.32 * side),
                mat_index=4,
            )
            # Gleaming brass tip cap sheathing & leading-edge brass strip on each blade
            add_box(
                bm,
                p_hub + b_dir * 1.40,
                Vector((0.28, 0.056, 0.22)),
                rot_euler=(0.0, ang - math.pi * 0.5, 0.32 * side),
                mat_index=1,
            )
            add_cylinder_between(
                bm,
                p_hub + b_dir * 0.38 + t_dir * (0.125 * side),
                p_hub + b_dir * 1.44 + t_dir * (0.125 * side),
                0.032,
                0.026,
                segments=5,
                mat_index=1,
            )
        # Slender circular brass propeller guard ring (细黄铜保护环) + 4 support struts
        guard_r = 1.58
        guard_pts = [
            p_hub + Vector((math.cos(2.0 * math.pi * i / 16) * guard_r, 0.0, math.sin(2.0 * math.pi * i / 16) * guard_r))
            for i in range(16)
        ]
        add_tube_polyline(bm, guard_pts, radius=0.048, segments=6, mat_index=1, closed=True)
        for k in range(4):
            ang = k * (math.pi * 0.5)
            p_ring = p_hub + Vector((math.cos(ang) * guard_r, 0.0, math.sin(ang) * guard_r))
            p_nac = Vector((nac_x + math.cos(ang) * 0.35, nac_y - 0.85, nac_z + math.sin(ang) * 0.35))
            add_cylinder_between(bm, p_nac, p_ring, 0.035, 0.030, segments=5, mat_index=2)

    # Twin Steam Exhaust Chimneys (烟囱蒸汽排气管) sweeping out & aft from engine room
    for side in (-1.0, 1.0):
        stack_pts = [
            Vector((side * 1.15, -5.2, -5.35)),
            Vector((side * 1.85, -5.8, -4.85)),
            Vector((side * 2.10, -7.2, -4.40)),
            Vector((side * 2.15, -8.8, -4.15)),
        ]
        add_tube_polyline(bm, stack_pts, radius=0.18, segments=8, mat_index=2)
        # Flared brass chimney mouth & mid-pipe brass clamp ring
        add_cylinder_between(bm, stack_pts[-1] - Vector((0, 0.15, 0)), stack_pts[-1] + Vector((0, -0.35, 0.06)), 0.20, 0.28, segments=8, mat_index=1)
        add_cylinder_between(bm, stack_pts[1] - Vector((0, 0.08, 0)), stack_pts[1] + Vector((0, 0.08, 0)), 0.23, 0.23, segments=8, mat_index=1)

    # Aft stern propeller + stepped brass hub + brass-sheathed blades + slender brass guard ring
    prop_center = Vector((0.0, -18.6, -3.15))
    add_cylinder_between(bm, Vector((0.0, -17.8, -3.15)), Vector((0.0, -18.45, -3.15)), 0.34, 0.30, segments=12, mat_index=2)
    add_cylinder_between(bm, Vector((0.0, -18.45, -3.15)), Vector((0.0, -18.72, -3.15)), 0.31, 0.26, segments=12, mat_index=1)
    add_cylinder_between(bm, Vector((0.0, -18.72, -3.15)), Vector((0.0, -19.38, -3.15)), 0.25, 0.03, segments=12, mat_index=1)
    for k in range(4):
        ang = k * (math.pi * 0.5) + math.pi * 0.25
        blade_dir = Vector((math.cos(ang), 0.0, math.sin(ang)))
        t_dir = Vector((-math.sin(ang), 0.0, math.cos(ang)))
        add_cylinder_between(bm, prop_center + blade_dir * 0.16, prop_center + blade_dir * 0.46, 0.105, 0.085, segments=6, mat_index=1)
        add_box(
            bm,
            prop_center + blade_dir * 0.94,
            Vector((0.32, 0.056, 1.38)),
            rot_euler=(0.0, ang - math.pi * 0.5, 0.28),
            mat_index=4,
        )
        add_box(
            bm,
            prop_center + blade_dir * 1.54,
            Vector((0.34, 0.064, 0.24)),
            rot_euler=(0.0, ang - math.pi * 0.5, 0.28),
            mat_index=1,
        )
        add_cylinder_between(
            bm,
            prop_center + blade_dir * 0.42 + t_dir * 0.155,
            prop_center + blade_dir * 1.60 + t_dir * 0.155,
            0.035,
            0.028,
            segments=5,
            mat_index=1,
        )
    aft_guard_r = 1.72
    aft_guard_pts = [
        prop_center + Vector((math.cos(2.0 * math.pi * i / 16) * aft_guard_r, 0.0, math.sin(2.0 * math.pi * i / 16) * aft_guard_r))
        for i in range(16)
    ]
    add_tube_polyline(bm, aft_guard_pts, radius=0.052, segments=6, mat_index=1, closed=True)
    for k in range(4):
        ang = k * (math.pi * 0.5)
        p_ring = prop_center + Vector((math.cos(ang) * aft_guard_r, 0.0, math.sin(ang) * aft_guard_r))
        p_hull = Vector((math.cos(ang) * 0.35, -17.6, -3.15 + math.sin(ang) * 0.35))
        add_cylinder_between(bm, p_hull, p_ring, 0.036, 0.032, segments=5, mat_index=2)

    # Ventral warm-brass louver cooling vents (艇腹黄铜百叶散热格栅, paired flanking keel spine as in overhead_05.png)
    # Two ventral louver banks: forward bay (Y = +3.9..+2.1m) and mid-aft bay (Y = -2.2..-6.4m)
    louver_banks = [
        (3.85, 2.25, 6),   # forward pair
        (-2.25, -4.15, 7), # mid-aft pair 1
        (-4.55, -6.35, 7), # mid-aft pair 2
    ]
    for y_start_v, y_end_v, n_slats in louver_banks:
        y_mid_v = 0.5 * (y_start_v + y_end_v)
        bank_len = abs(y_start_v - y_end_v)
        hw_v, zt_v, zb_v = gondola_profile_at_y(y_mid_v)
        for side in (-1.0, 1.0):
            cx = side * (hw_v * 0.42)
            # Interpolate belly Z at cx between keel bottom (zb_v) and lower chine (zm_lo)
            zm_lo_v = zb_v + 0.28 * (zt_v - zb_v)
            cz = zb_v + 0.42 * (zm_lo_v - zb_v) - 0.03
            roll_tilt = -side * 0.24
            # Recessed dark-iron vent frame tray
            add_box(bm, Vector((cx, y_mid_v, cz + 0.03)), Vector((hw_v * 0.48, bank_len + 0.14, 0.06)), rot_euler=(0.0, roll_tilt, 0.0), mat_index=2)
            # Crisp warm-brass angled louver slats
            for si in range(n_slats):
                f_s = (si + 0.5) / n_slats
                ys = y_start_v + (y_end_v - y_start_v) * f_s
                add_box(
                    bm,
                    Vector((cx, ys, cz - 0.02)),
                    Vector((hw_v * 0.42, (bank_len / n_slats) * 0.52, 0.055)),
                    rot_euler=(0.35, roll_tilt, 0.0),
                    mat_index=1,
                )

    # Delicate lower-stern small 4-blade brass auxiliary propeller tucked under gondola stern tip (overhead_05.png)
    sub_prop = Vector((0.0, -16.85, -4.72))
    add_cylinder_between(bm, Vector((0.0, -16.10, -4.60)), sub_prop + Vector((0, -0.18, -0.02)), 0.12, 0.09, segments=8, mat_index=1)
    add_cylinder_between(bm, sub_prop + Vector((0, -0.16, -0.02)), sub_prop + Vector((0, -0.34, -0.04)), 0.09, 0.02, segments=8, mat_index=1)
    for k in range(4):
        ang = k * (math.pi * 0.5) + math.pi * 0.25
        b_dir = Vector((math.cos(ang), 0.0, math.sin(ang)))
        add_box(
            bm,
            sub_prop + b_dir * 0.34,
            Vector((0.14, 0.028, 0.54)),
            rot_euler=(0.0, ang - math.pi * 0.5, 0.30),
            mat_index=1,
        )

    # Underside Axial Keel Catwalk (龙骨走廊) with diagonal lattice struts linking forward control car & aft engine nacelle
    cw_ys = [4.5, 2.0, -0.5, -3.0, -5.5, -8.0, -10.5, -13.0, -15.2]
    cw_l_deck, cw_r_deck = [], []
    cw_l_rail, cw_r_rail = [], []
    for y_cw in cw_ys:
        hw_c, zt_c, zb_c = gondola_profile_at_y(y_cw)
        half_cw = min(0.78, hw_c * 0.58)
        z_deck = zt_c + 0.18
        z_rail = z_deck + 0.72
        cw_l_deck.append(Vector((-half_cw, y_cw, z_deck)))
        cw_r_deck.append(Vector((half_cw, y_cw, z_deck)))
        cw_l_rail.append(Vector((-half_cw * 1.06, y_cw, z_rail)))
        cw_r_rail.append(Vector((half_cw * 1.06, y_cw, z_rail)))
    # Longitudinal timber catwalk stringers & upper brass handrails
    add_tube_polyline(bm, cw_l_deck, radius=0.065, segments=5, mat_index=4, closed=False)
    add_tube_polyline(bm, cw_r_deck, radius=0.065, segments=5, mat_index=4, closed=False)
    add_tube_polyline(bm, cw_l_rail, radius=0.045, segments=5, mat_index=1, closed=False)
    add_tube_polyline(bm, cw_r_rail, radius=0.045, segments=5, mat_index=1, closed=False)
    # Catwalk timber deck cross-planks & delicate diagonal lattice truss struts per bay
    for ci in range(len(cw_ys) - 1):
        y_mid_c = 0.5 * (cw_ys[ci] + cw_ys[ci + 1])
        p_deck_mid = 0.5 * (cw_l_deck[ci].lerp(cw_l_deck[ci + 1], 0.5) + cw_r_deck[ci].lerp(cw_r_deck[ci + 1], 0.5))
        cw_w = (cw_r_deck[ci] - cw_l_deck[ci]).length
        add_box(bm, p_deck_mid, Vector((cw_w, abs(cw_ys[ci] - cw_ys[ci + 1]) * 0.92, 0.08)), mat_index=4)
        # Diagonal lattice X-struts along both catwalk sides
        for d0, d1, r0, r1 in (
            (cw_l_deck[ci], cw_l_deck[ci + 1], cw_l_rail[ci], cw_l_rail[ci + 1]),
            (cw_r_deck[ci], cw_r_deck[ci + 1], cw_r_rail[ci], cw_r_rail[ci + 1]),
        ):
            add_cylinder_between(bm, d0, r1, 0.032, 0.032, segments=5, mat_index=6)
            add_cylinder_between(bm, r0, d1, 0.032, 0.032, segments=5, mat_index=6)
            add_cylinder_between(bm, d0, r0, 0.036, 0.036, segments=5, mat_index=1)

    # Angled Panoramic Brass-Mullioned Observation Windows on Forward Control Car (前部观景驾驶舱全景斜窗)
    for side in (-1.0, 1.0):
        # Angled prow bay window flanking the forward bridge (Y = +4.6m .. +6.0m)
        p_bay = Vector((side * 1.18, 5.45, -5.62))
        yaw_ang = -side * math.radians(30.0)
        # Soft inviting warm amber recessed panoramic glass pane (Emission 2.1, recessed cleanly behind brass mullions)
        add_box(bm, p_bay - Vector((side * 0.03, 0.0, 0.0)), Vector((0.12, 1.16, 0.60)), rot_euler=(0.0, 0.0, yaw_ang), mat_index=7)
        # Protruding brass sill, lintel, and 3 proud vertical mullions (crisp un-washed silhouette)
        add_box(bm, p_bay + Vector((side * 0.07, 0.0, 0.34)), Vector((0.18, 1.30, 0.075)), rot_euler=(0.0, 0.0, yaw_ang), mat_index=1)
        add_box(bm, p_bay + Vector((side * 0.07, 0.0, -0.34)), Vector((0.20, 1.32, 0.085)), rot_euler=(0.0, 0.0, yaw_ang), mat_index=1)
        for frac_m in (-0.42, 0.0, 0.42):
            off_x = side * 0.09 - math.sin(yaw_ang) * frac_m
            off_y = math.cos(yaw_ang) * frac_m
            add_box(bm, p_bay + Vector((off_x, off_y, 0.0)), Vector((0.09, 0.060, 0.68)), rot_euler=(0.0, 0.0, yaw_ang), mat_index=1)

    return finalize_bmesh_object("Airship_Gondola", bm, mat_list, smooth=True)


# ---------------------------------------------------------------------------
# 3. Symmetrical Double-Layered Scalloped Fan Wings (38m span) + Brass Hubs + Rigging
# ---------------------------------------------------------------------------
def build_wings(mats):
    bm = bmesh.new()
    # 0=wing_silk, 1=iron, 2=brass, 3=timber, 4=canvas
    mat_list = [mats["wing_silk"], mats["iron"], mats["brass"], mats["timber"], mats["wing_silk"], mats["nav_red"], mats["nav_teal"]]

    # 8 radial rib stations from wing root (X=5.4m) to wingtip (X=19.0m) -> 7 deep scalloped bays per wing
    rib_specs = [
        # (x_le, y_le, z_le,   x_te, y_te, z_te)
        (5.4,   3.2, -1.65,    5.4,  -3.7, -2.08),
        (7.3,   3.0, -1.35,    7.2,  -4.4, -1.80),
        (9.3,   2.75, -1.02,   9.1,  -4.95, -1.50),
        (11.3,  2.45, -0.68,  11.1,  -5.10, -1.18),
        (13.2,  2.05, -0.35,  13.1,  -4.80, -0.85),  # Mid-wing articulated brass knuckle
        (15.2,  1.50, -0.04,  15.1,  -4.15, -0.52),
        (17.1,  0.85,  0.24,  17.2,  -3.10, -0.20),
        (18.92, 0.12,  0.48,  18.92, -1.15,  0.22),  # Exact ~38.0m span including tip finials
    ]

    canvas_thick = 0.055

    for side in (-1.0, 1.0):
        # 1) Leading-edge open triangular truss spar
        for i in range(len(rib_specs) - 1):
            x0, y0, z0 = rib_specs[i][0] * side, rib_specs[i][1], rib_specs[i][2]
            x1, y1, z1 = rib_specs[i + 1][0] * side, rib_specs[i + 1][1], rib_specs[i + 1][2]
            taper = 1.0 - 0.48 * (i / (len(rib_specs) - 1))
            truss_h = 0.54 * taper
            truss_d = 0.48 * taper

            p0_top = Vector((x0, y0, z0 + truss_h))
            p1_top = Vector((x1, y1, z1 + truss_h * 0.90))
            p0_bot = Vector((x0, y0, z0 - truss_h * 0.35))
            p1_bot = Vector((x1, y1, z1 - truss_h * 0.32))
            p0_aft = Vector((x0, y0 - truss_d, z0 + truss_h * 0.35))
            p1_aft = Vector((x1, y1 - truss_d * 0.90, z1 + truss_h * 0.30))

            r_chord = 0.09 * taper + 0.028
            add_cylinder_between(bm, p0_top, p1_top, r_chord, r_chord * 0.92, segments=6, mat_index=1)
            add_cylinder_between(bm, p0_bot, p1_bot, r_chord, r_chord * 0.92, segments=6, mat_index=1)
            add_cylinder_between(bm, p0_aft, p1_aft, r_chord * 0.85, r_chord * 0.80, segments=6, mat_index=1)

            for sub in range(2):
                f0, f1 = sub / 2.0, (sub + 1) / 2.0
                a_top, b_top = p0_top.lerp(p1_top, f0), p0_top.lerp(p1_top, f1)
                a_bot, b_bot = p0_bot.lerp(p1_bot, f0), p0_bot.lerp(p1_bot, f1)
                a_aft, b_aft = p0_aft.lerp(p1_aft, f0), p0_aft.lerp(p1_aft, f1)
                add_cylinder_between(bm, a_top, b_bot, 0.038, 0.038, segments=5, mat_index=1)
                add_cylinder_between(bm, a_bot, b_aft, 0.035, 0.035, segments=5, mat_index=1)
                add_cylinder_between(bm, a_top, a_bot, 0.042, 0.042, segments=5, mat_index=2)

        # Wingtip navigation beacon lantern (Left/Port: Red #E8453C, Right/Starboard: Teal #3FD4A8, Emission 5.0)
        tip_base = Vector((18.88 * side, 0.14, 0.50))
        tip_out = Vector((19.04 * side, 0.14, 0.52))
        # Brass mounting socket & protective cap
        add_cylinder_between(bm, tip_base - Vector((0.18 * side, 0, 0)), tip_base + Vector((0.04 * side, 0, 0)), 0.16, 0.18, segments=10, mat_index=2)
        res_nav = bmesh.ops.create_uvsphere(
            bm,
            u_segments=10,
            v_segments=6,
            radius=0.17,
            matrix=Matrix.Translation(tip_out) @ Matrix.Diagonal((1.15, 1.35, 1.0, 1.0)),
        )
        nav_mat_idx = 5 if side < 0.0 else 6
        nav_verts = set(res_nav["verts"])
        for f in bm.faces:
            if all(v in nav_verts for v in f.verts):
                f.material_index = nav_mat_idx

        # 2) Circular brass pivot hub discs with bolt rings at wing root & mid-wing knuckle
        add_hub_disc_with_bolts(
            bm,
            center=Vector((5.45 * side, 3.20, -1.58)),
            axis=Vector((0.0, 1.0, 0.0)),
            radius=0.72,
            thickness=0.46,
            bolt_count=8,
            mat_brass=2,
            mat_iron=1,
        )
        # Iconic overhead_05.png Wing Pivot Hub: prominent horizontal golden brass circular ring (Z-axis, facing down/up)
        # with dark-iron outer bezel rim and dark-iron center axle eye so radial ribs fan out cleanly from it!
        hub_c = Vector((12.85 * side, 2.15, -0.32))
        hub_ax = Vector((0.0, 0.0, 1.0))
        # Outer dark-iron retaining ring (enlarged & thickened for crisp cam1 upward & cam4 side visibility)
        add_cylinder_between(bm, hub_c - hub_ax * 0.26, hub_c + hub_ax * 0.26, 1.12, 1.12, segments=18, mat_index=1)
        # Gleaming brass equatorial rim collar around outer perimeter (catches strong sunlight in cam4 side view)
        add_cylinder_between(bm, hub_c - hub_ax * 0.14, hub_c + hub_ax * 0.14, 1.17, 1.17, segments=18, mat_index=2)
        # Broad gleaming golden brass pivot ring face (double-sided, proud above/below outer rim)
        add_cylinder_between(bm, hub_c - hub_ax * 0.32, hub_c + hub_ax * 0.32, 0.96, 0.96, segments=18, mat_index=2)
        # Dark-iron center pivot eye / axle cap + small central brass lock-bolt (double-sided)
        add_cylinder_between(bm, hub_c - hub_ax * 0.39, hub_c + hub_ax * 0.39, 0.44, 0.44, segments=14, mat_index=1)
        add_cylinder_between(bm, hub_c - hub_ax * 0.43, hub_c + hub_ax * 0.43, 0.15, 0.15, segments=10, mat_index=2)
        # Radial fan spokes radiating directly from the golden circular pivot hub to the 5 central scalloped rib tips!
        for rib_i in (2, 3, 4, 5, 6):
            _, _, _, xt, yt, zt = rib_specs[rib_i]
            p_te = Vector((xt * side, yt, zt))
            dir_out = (p_te - hub_c).normalized()
            p_start = hub_c + dir_out * 0.92
            p_mid_r = p_start.lerp(p_te, 0.45) + Vector((0.0, 0.0, 0.18))
            add_tube_polyline(bm, [p_start, p_mid_r, p_te], radius=0.068, segments=5, mat_index=1)

        # 3) Diagonal steel tension rigging cables (斜拉钢索张力线)
        # Upper guy wires from upper hull ribs out to mid-spar & knuckle
        add_cylinder_between(bm, Vector((5.1 * side, 2.8, 2.9)), Vector((10.2 * side, 2.6, -0.75)), 0.032, 0.032, segments=5, mat_index=1)
        add_cylinder_between(bm, Vector((5.1 * side, 2.2, 3.2)), Vector((13.2 * side, 2.05, -0.15)), 0.030, 0.030, segments=5, mat_index=1)
        add_cylinder_between(bm, Vector((4.8 * side, -1.2, 2.9)), Vector((11.1 * side, -1.6, -0.85)), 0.028, 0.028, segments=5, mat_index=1)
        # Lower tension wires & rigid support struts from hull belly / gondola flank to wing spar
        add_cylinder_between(bm, Vector((4.2 * side, 2.3, -4.3)), Vector((8.3 * side, 2.85, -1.20)), 0.10, 0.085, segments=6, mat_index=1)
        add_cylinder_between(bm, Vector((4.2 * side, -1.5, -4.2)), Vector((8.0 * side, -1.2, -1.55)), 0.09, 0.08, segments=6, mat_index=1)
        add_cylinder_between(bm, Vector((1.7 * side, 2.0, -5.5)), Vector((13.2 * side, 2.05, -0.35)), 0.032, 0.032, segments=5, mat_index=1)
        add_cylinder_between(bm, Vector((1.6 * side, -1.5, -5.5)), Vector((11.1 * side, -2.0, -1.05)), 0.028, 0.028, segments=5, mat_index=1)
        add_cylinder_between(bm, Vector((5.45 * side, 3.2, -1.65)), Vector((15.2 * side, 1.50, -0.04)), 0.028, 0.028, segments=5, mat_index=2)

        # 4) Sculpted dark timber/iron radial wing ribs (proud underneath for dramatic upward silhouette)
        mid_rib_pts = []
        for i, (xl, yl, zl, xt, yt, zt) in enumerate(rib_specs):
            p_le = Vector((xl * side, yl, zl))
            p_te = Vector((xt * side, yt, zt))
            p_mid = p_le.lerp(p_te, 0.45) + Vector((0.0, 0.0, 0.26))
            mid_rib_pts.append(p_mid)
            r_rib = 0.095 if i in (0, 4, 7) else 0.068
            # Timber core rib + dark iron lower keel rib
            add_tube_polyline(bm, [p_le, p_mid, p_te], radius=r_rib, segments=6, mat_index=3 if i % 2 == 1 else 1)
            # Brass ferrule tip finial
            dir_tip = (p_te - p_mid).normalized()
            add_cylinder_between(bm, p_te, p_te + dir_tip * 0.28, 0.055, 0.014, segments=5, mat_index=2)

        # Spanwise dark iron cross-batten linking mid-ribs (strong architectural lattice from below)
        add_tube_polyline(bm, mid_rib_pts, radius=0.045, segments=5, mat_index=1)

        # 5) Double-layered cambered scalloped wing membranes
        #    Layer A: Main translucent-silk scalloped fan membrane (7 bays)
        #    Layer B: Recessed upper-chord secondary feathered flap layer (adds crisp depth & double-layer silhouette)
        n_u = 4
        n_v = 3
        for bi in range(len(rib_specs) - 1):
            xl0, yl0, zl0, xt0, yt0, zt0 = rib_specs[bi]
            xl1, yl1, zl1, xt1, yt1, zt1 = rib_specs[bi + 1]
            le0, te0 = Vector((xl0 * side, yl0, zl0)), Vector((xt0 * side, yt0, zt0))
            le1, te1 = Vector((xl1 * side, yl1, zl1)), Vector((xt1 * side, yt1, zt1))

            # --- Primary Scalloped Membrane ---
            top_grid, bot_grid = [], []
            for iu in range(n_u + 1):
                u = iu / n_u
                p_le = le0.lerp(le1, u)
                p_te_lin = te0.lerp(te1, u)
                # Deeper wave scallop cutout matching overhead_01.png
                scallop_depth = 1.25 if bi < 5 else 0.72
                scallop_y = math.sin(u * math.pi) * scallop_depth
                p_te = p_te_lin + Vector((0.0, scallop_y, 0.10 * math.sin(u * math.pi)))

                col_t, col_b = [], []
                for iv in range(n_v + 1):
                    v = iv / n_v
                    p = p_le.lerp(p_te, v)
                    camber = math.sin(v * math.pi) * (0.30 + 0.12 * math.sin(u * math.pi))
                    p.z += camber
                    col_t.append(bm.verts.new(p + Vector((0, 0, canvas_thick * 0.5))))
                    col_b.append(bm.verts.new(p - Vector((0, 0, canvas_thick * 0.5))))
                top_grid.append(col_t)
                bot_grid.append(col_b)

            for iu in range(n_u):
                for iv in range(n_v):
                    bm.faces.new((
                        top_grid[iu][iv], top_grid[iu + 1][iv],
                        top_grid[iu + 1][iv + 1], top_grid[iu][iv + 1],
                    )).material_index = 0
                    bm.faces.new((
                        bot_grid[iu][iv], bot_grid[iu][iv + 1],
                        bot_grid[iu + 1][iv + 1], bot_grid[iu + 1][iv],
                    )).material_index = 0

            # Close perimeter of wing bay (trailing edge, leading edge, and side seams) for watertight manifold normals
            for iu in range(n_u):
                bm.faces.new((
                    top_grid[iu][n_v], top_grid[iu + 1][n_v],
                    bot_grid[iu + 1][n_v], bot_grid[iu][n_v],
                )).material_index = 1
                bm.faces.new((
                    top_grid[iu + 1][0], top_grid[iu][0],
                    bot_grid[iu][0], bot_grid[iu + 1][0],
                )).material_index = 1
            for iv in range(n_v):
                bm.faces.new((
                    top_grid[0][iv], top_grid[0][iv + 1],
                    bot_grid[0][iv + 1], bot_grid[0][iv],
                )).material_index = 1
                bm.faces.new((
                    top_grid[n_u][iv + 1], top_grid[n_u][iv],
                    bot_grid[n_u][iv], bot_grid[n_u][iv + 1],
                )).material_index = 1

            # --- Secondary Upper-Deck Overlapping Scalloped Layer (forward 48% chord, +0.26m above) ---
            sub_t, sub_b = [], []
            for iu in range(n_u + 1):
                u = iu / n_u
                p_le = le0.lerp(le1, u) + Vector((0.0, 0.0, 0.24))
                p_mid_te = le0.lerp(te0, 0.48).lerp(le1.lerp(te1, 0.48), u)
                p_mid_te += Vector((0.0, math.sin(u * math.pi) * 0.48, 0.26))
                col_t, col_b = [], []
                for iv in range(3):
                    v = iv / 2.0
                    p = p_le.lerp(p_mid_te, v)
                    p.z += math.sin(v * math.pi) * 0.14
                    col_t.append(bm.verts.new(p + Vector((0, 0, 0.025))))
                    col_b.append(bm.verts.new(p - Vector((0, 0, 0.025))))
                sub_t.append(col_t)
                sub_b.append(col_b)

            # Continuous tubular dark-iron piping bead tracing the primary scalloped trailing edge (clean silhouette!)
            te_curve_pts = [0.5 * (top_grid[iu][n_v].co + bot_grid[iu][n_v].co) for iu in range(n_u + 1)]
            add_tube_polyline(bm, te_curve_pts, radius=0.036, segments=5, mat_index=1, closed=False)

            for iu in range(n_u):
                for iv in range(2):
                    bm.faces.new((
                        sub_t[iu][iv], sub_t[iu + 1][iv],
                        sub_t[iu + 1][iv + 1], sub_t[iu][iv + 1],
                    )).material_index = 4
                    bm.faces.new((
                        sub_b[iu][iv], sub_b[iu][iv + 1],
                        sub_b[iu + 1][iv + 1], sub_b[iu + 1][iv],
                    )).material_index = 4
            # Seal upper overlapping flap perimeter cleanly (trailing, leading, and side edges)
            for iu in range(n_u):
                bm.faces.new((sub_t[iu][2], sub_t[iu + 1][2], sub_b[iu + 1][2], sub_b[iu][2])).material_index = 1
                bm.faces.new((sub_t[iu + 1][0], sub_t[iu][0], sub_b[iu][0], sub_b[iu + 1][0])).material_index = 1
            for iv in range(2):
                bm.faces.new((sub_t[0][iv], sub_t[0][iv + 1], sub_b[0][iv + 1], sub_b[0][iv])).material_index = 1
                bm.faces.new((sub_t[n_u][iv + 1], sub_t[n_u][iv], sub_b[n_u][iv], sub_b[n_u][iv + 1])).material_index = 1

    return finalize_bmesh_object("Airship_Wings", bm, mat_list, smooth=True)


# ---------------------------------------------------------------------------
# 4. Biplane Double-Deck Tail Stabilizers & Vertical Rudders
# ---------------------------------------------------------------------------
def add_trapezoid_fin(
    bm: bmesh.types.BMesh,
    p_root_le: Vector,
    p_root_te: Vector,
    p_tip_le: Vector,
    p_tip_te: Vector,
    normal_dir: Vector,
    half_thick: float = 0.11,
    mat_canvas: int = 0,
    mat_frame: int = 1,
    mat_brass: int = 2,
):
    n = normal_dir.normalized()
    t0 = bm.verts.new(p_root_le + n * half_thick)
    t1 = bm.verts.new(p_root_te + n * half_thick * 0.6)
    t2 = bm.verts.new(p_tip_te + n * half_thick * 0.45)
    t3 = bm.verts.new(p_tip_le + n * half_thick * 0.7)

    b0 = bm.verts.new(p_root_le - n * half_thick)
    b1 = bm.verts.new(p_root_te - n * half_thick * 0.6)
    b2 = bm.verts.new(p_tip_te - n * half_thick * 0.45)
    b3 = bm.verts.new(p_tip_le - n * half_thick * 0.7)

    bm.faces.new((t0, t1, t2, t3)).material_index = mat_canvas
    bm.faces.new((b0, b3, b2, b1)).material_index = mat_canvas
    for a0, a1, c1, c0 in ((t0, t3, b3, b0), (t3, t2, b2, b3), (t2, t1, b1, b2), (t1, t0, b0, b1)):
        bm.faces.new((a0, a1, c1, c0)).material_index = mat_frame

    # Gleaming brass edge-binding around leading edge, tip, and trailing edge (crisp cam4/cam7 rear-quarter highlights)
    add_cylinder_between(bm, p_root_le, p_tip_le, 0.105, 0.078, segments=6, mat_index=mat_brass)
    add_cylinder_between(bm, p_tip_le, p_tip_te, 0.078, 0.060, segments=6, mat_index=mat_brass)
    add_cylinder_between(bm, p_root_te, p_tip_te, 0.070, 0.060, segments=6, mat_index=mat_brass)
    # Clean rounded brass corner ferrules sealing leading/trailing fin tips (zero jagged corners)
    for p_corner in (p_tip_le, p_tip_te):
        res_c = bmesh.ops.create_uvsphere(bm, u_segments=6, v_segments=4, radius=0.072, matrix=Matrix.Translation(p_corner))
        cv = set(res_c["verts"])
        for f in bm.faces:
            if all(v in cv for v in f.verts):
                f.material_index = mat_brass
    for frac in (0.33, 0.66):
        add_cylinder_between(bm, p_root_le.lerp(p_tip_le, frac), p_root_te.lerp(p_tip_te, frac), 0.05, 0.04, segments=5, mat_index=mat_frame)


def build_tail(mats):
    bm = bmesh.new()
    # 0=canvas, 1=iron, 2=brass, 3=vermilion
    mat_list = [mats["canvas"], mats["iron"], mats["brass"], mats["vermilion"]]

    # Biplane Double-Deck Horizontal Stabilizers (尾舵双层安定面) + interplane struts & X-bracing
    for side in (-1.0, 1.0):
        # Upper horizontal stabilizer deck
        add_trapezoid_fin(
            bm,
            p_root_le=Vector((1.7 * side, -13.2, 0.85)),
            p_root_te=Vector((0.8 * side, -19.2, 0.65)),
            p_tip_le=Vector((8.0 * side, -15.5, 0.85)),
            p_tip_te=Vector((7.5 * side, -19.0, 0.70)),
            normal_dir=Vector((0, 0, 1)),
            half_thick=0.11,
            mat_canvas=0,
            mat_frame=1,
            mat_brass=2,
        )
        # Lower horizontal stabilizer deck
        add_trapezoid_fin(
            bm,
            p_root_le=Vector((1.7 * side, -13.6, -1.05)),
            p_root_te=Vector((0.8 * side, -19.2, -0.95)),
            p_tip_le=Vector((7.6 * side, -15.8, -1.05)),
            p_tip_te=Vector((7.1 * side, -19.0, -0.95)),
            normal_dir=Vector((0, 0, 1)),
            half_thick=0.10,
            mat_canvas=0,
            mat_frame=1,
            mat_brass=2,
        )
        # Vertical interplane struts & diagonal X-wires between upper & lower tail decks
        for x_st, y_st in ((4.2 * side, -16.2), (6.8 * side, -16.8), (6.6 * side, -18.6)):
            add_cylinder_between(bm, Vector((x_st, y_st, -1.05)), Vector((x_st, y_st, 0.85)), 0.055, 0.055, segments=5, mat_index=2)
        add_cylinder_between(bm, Vector((4.2 * side, -16.2, -1.0)), Vector((6.8 * side, -16.8, 0.80)), 0.025, 0.025, segments=5, mat_index=1)
        add_cylinder_between(bm, Vector((4.2 * side, -16.2, 0.80)), Vector((6.8 * side, -16.8, -1.0)), 0.025, 0.025, segments=5, mat_index=1)
        # Hull-to-lower-deck diagonal brace
        add_cylinder_between(bm, Vector((1.3 * side, -15.6, -2.9)), Vector((5.0 * side, -17.0, -1.05)), 0.065, 0.055, segments=5, mat_index=1)

    # Dorsal vertical stabilizer + hinged vermilion rudder
    add_trapezoid_fin(
        bm,
        p_root_le=Vector((0, -12.6, 2.2)),
        p_root_te=Vector((0, -18.8, 1.1)),
        p_tip_le=Vector((0, -15.4, 6.2)),
        p_tip_te=Vector((0, -18.6, 5.8)),
        normal_dir=Vector((1, 0, 0)),
        half_thick=0.13,
        mat_canvas=0,
        mat_frame=1,
        mat_brass=2,
    )
    add_trapezoid_fin(
        bm,
        p_root_le=Vector((0, -18.9, 1.2)),
        p_root_te=Vector((0, -20.5, 1.4)),
        p_tip_le=Vector((0, -18.7, 5.7)),
        p_tip_te=Vector((0, -20.3, 5.3)),
        normal_dir=Vector((1, 0, 0)),
        half_thick=0.09,
        mat_canvas=3,
        mat_frame=1,
        mat_brass=2,
    )

    # Ventral vertical keel stabilizer + vermilion lower rudder
    add_trapezoid_fin(
        bm,
        p_root_le=Vector((0, -13.6, -2.2)),
        p_root_te=Vector((0, -19.0, -1.1)),
        p_tip_le=Vector((0, -15.8, -5.2)),
        p_tip_te=Vector((0, -18.8, -4.8)),
        normal_dir=Vector((1, 0, 0)),
        half_thick=0.11,
        mat_canvas=0,
        mat_frame=1,
        mat_brass=2,
    )
    add_trapezoid_fin(
        bm,
        p_root_le=Vector((0, -19.1, -1.2)),
        p_root_te=Vector((0, -20.4, -1.4)),
        p_tip_le=Vector((0, -18.9, -4.7)),
        p_tip_te=Vector((0, -20.2, -4.3)),
        normal_dir=Vector((1, 0, 0)),
        half_thick=0.08,
        mat_canvas=3,
        mat_frame=1,
        mat_brass=2,
    )

    # Wire-braced cruciform tail stabilizer tension cage (cruciform X-wires linking vertical & horizontal fins)
    for side in (-1.0, 1.0):
        # Upper diagonal guy wires: dorsal fin mid/tip <-> upper horizontal stabilizer
        add_cylinder_between(bm, Vector((0.0, -15.8, 5.4)), Vector((6.4 * side, -16.2, 0.90)), 0.026, 0.026, segments=5, mat_index=1)
        add_cylinder_between(bm, Vector((0.0, -18.2, 5.1)), Vector((6.2 * side, -18.4, 0.78)), 0.024, 0.024, segments=5, mat_index=1)
        # Lower diagonal guy wires: ventral fin mid/tip <-> lower horizontal stabilizer
        add_cylinder_between(bm, Vector((0.0, -16.2, -4.6)), Vector((6.0 * side, -16.4, -1.08)), 0.026, 0.026, segments=5, mat_index=1)
        add_cylinder_between(bm, Vector((0.0, -18.4, -4.3)), Vector((5.8 * side, -18.5, -0.98)), 0.024, 0.024, segments=5, mat_index=1)

    # Articulated brass rudder hinge clevises & pintle pins along dorsal/ventral rudders
    for z_hinge in (1.9, 3.5, 5.1, -2.0, -3.8):
        add_cylinder_between(bm, Vector((0, -18.85, z_hinge - 0.22)), Vector((0, -18.85, z_hinge + 0.22)), 0.13, 0.13, segments=8, mat_index=2)
        # Twin clevis strap arms gripping fin & rudder
        add_box(bm, Vector((0, -18.62, z_hinge)), Vector((0.26, 0.44, 0.12)), mat_index=2)
        add_box(bm, Vector((0, -19.08, z_hinge)), Vector((0.22, 0.36, 0.10)), mat_index=2)

    return finalize_bmesh_object("Airship_Tail", bm, mat_list, smooth=True)


# ---------------------------------------------------------------------------
# Main Build & Export Pipeline
# ---------------------------------------------------------------------------
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def main():
    clear_scene()
    mats = create_materials()

    objs = [
        build_envelope(mats),
        build_gondola(mats),
        build_wings(mats),
        build_tail(mats),
    ]

    total_verts = 0
    total_faces = 0
    total_tris = 0
    bb_min = Vector((1e9, 1e9, 1e9))
    bb_max = Vector((-1e9, -1e9, -1e9))

    audit_lines = []
    for obj in objs:
        obj.location = (0.0, 0.0, 0.0)
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        audit_lines.append(
            f"  Audit [{obj.name:16s}]: signed_vol={obj['audit_signed_volume']:+.2f} m^3 | degen_faces={obj['audit_degen_faces']} | uv_layers={len(obj.data.uv_layers)}"
        )

    # Join all parts into a single unified WingedAirship mesh to minimize Godot draw calls (1 node, 10 primitives)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    hero_obj = bpy.context.view_layer.objects.active
    hero_obj.name = "WingedAirship"
    hero_obj.data.name = "WingedAirship_Mesh"

    # Prune any unused material slots on joined mesh & purge orphan data-blocks
    used_slot_indices = {p.material_index for p in hero_obj.data.polygons}
    for slot_idx in reversed(range(len(hero_obj.data.materials))):
        if slot_idx not in used_slot_indices:
            hero_obj.data.materials.pop(index=slot_idx)

    mesh = hero_obj.data
    total_verts = len(mesh.vertices)
    total_faces = len(mesh.polygons)
    for p in mesh.polygons:
        total_tris += max(1, len(p.vertices) - 2)
    for v in mesh.vertices:
        for axis in range(3):
            bb_min[axis] = min(bb_min[axis], v.co[axis])
            bb_max[axis] = max(bb_max[axis], v.co[axis])

    os.makedirs(os.path.dirname(OUTPUT_PATH), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_PATH,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    size_bytes = os.path.getsize(OUTPUT_PATH)
    dims = bb_max - bb_min
    print("=== WingedAirship.glb ROUND 16 EXPORT COMPLETE ===")
    for line in audit_lines:
        print(line)
    print(f"Unified Node: {hero_obj.name} | Materials: {len(mesh.materials)} | UV Layers: {len(mesh.uv_layers)}")
    print(f"Pivot Offset: Z +{PIVOT_Z_OFFSET:.2f}m applied to geometry (Origin at envelope-gondola mechanical COM)")
    print(f"Output Path : {OUTPUT_PATH}")
    print(f"File Size   : {size_bytes:,} bytes ({size_bytes / 1024.0:.1f} KB / {size_bytes / (1024.0 * 1024.0):.2f} MB)")
    print(f"Vertices    : {total_verts:,}")
    print(f"Faces (Poly): {total_faces:,}")
    print(f"Triangles   : {total_tris:,}")
    print(f"BBox (X×Y×Z): {dims.x:.2f}m × {dims.y:.2f}m × {dims.z:.2f}m")
    print(f"X range     : [{bb_min.x:.2f}, {bb_max.x:.2f}]")
    print(f"Y range     : [{bb_min.y:.2f}, {bb_max.y:.2f}]")
    print(f"Z range     : [{bb_min.z:.2f}, {bb_max.z:.2f}]")


if __name__ == "__main__":
    main()
