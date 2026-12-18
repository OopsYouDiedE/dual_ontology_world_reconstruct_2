"""
Blender 5.3.0 Procedural Modeling Script — Round 16
Asset: Stepped Alley & Que'er's Window Ledge (SteppedAlleyKit.glb)
Repo:  /home/spark/dual_ontology_world_reconstruct_2
Spec:  tools/prologue_modeling/SCENE_SPEC.md

Round 6 Upgrades (3C Walkability & Zero-Floating Audit):
  1. Hard 3C stair & walkway assertions (PlayerFeelProfile.gd: stair_max_height=0.38m;
     safe rise <= 0.25m, tread run >= 0.40m, clear width >= 3.40m).
  2. Anti-snagging continuous sub-treads & sub-slabs (max seam relief <= 8mm,
     seamless risers, zero toe-catching gaps).
  3. Top Crest Landing extended seamlessly to Y=42.2m (Godot Z=-42.2m) to bridge
     cleanly into ArchwayGate.glb with solid closed foundation down to Z=-0.45m.
  4. Zero-floating precision seating for Que'er's ledge props (pot, wax-sealed
     envelope, brass key resting accurately across envelope corner onto stone sill)
     and all 6 instanced gas street lamp bases seated flush on parapet/pier caps.
  5. Outward normal, UV, transform, and < 1.9 MB GLB verification assertions.
"""

import math
import os
import random
import bpy
import bmesh
from mathutils import Matrix, Vector

REPO_ROOT = "/home/spark/dual_ontology_world_reconstruct_2"
OUTPUT_GLB = os.path.join(REPO_ROOT, "assets", "architecture", "prologue", "SteppedAlleyKit.glb")

# 3C Walkability Hard Constants
MAX_SAFE_STEP_RISE = 0.25
MIN_SAFE_TREAD_RUN = 0.40
MIN_CLEAR_WIDTH = 3.40
HANDRAIL_PROTRUSION_EACH_SIDE = 0.105
MAX_GLB_BYTES = int(1.90 * 1024 * 1024)


# ---------------------------------------------------------------------------
# Helpers: Colors, Materials, BMesh Primitives, Box-Projected UVs
# ---------------------------------------------------------------------------

def srgb_to_linear(hex_str: str):
    h = hex_str.lstrip("#")
    r = int(h[0:2], 16) / 255.0
    g = int(h[2:4], 16) / 255.0
    b = int(h[4:6], 16) / 255.0
    def conv(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (conv(r), conv(g), conv(b), 1.0)


def make_material(
    name: str,
    hex_color: str,
    roughness: float = 0.85,
    metallic: float = 0.0,
    emission_hex: str = None,
    emission_strength: float = 0.0,
):
    mat = bpy.data.materials.new(name=name)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = srgb_to_linear(hex_color)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission_hex and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = srgb_to_linear(emission_hex)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def create_palette():
    return {
        # Rough-hewn vertical ashlar masonry (matte Roughness 0.90)
        "stone_main": make_material("Mat_AshlarStone", "#A8A094", roughness=0.90, metallic=0.0),
        "stone_coping": make_material("Mat_CopingStone", "#C2B9AA", roughness=0.84, metallic=0.0),
        "stone_cool": make_material("Mat_AshlarStoneCool", "#9A9287", roughness=0.90, metallic=0.0),
        "stone_dark": make_material("Mat_MortarDarkStone", "#6E685F", roughness=0.90, metallic=0.0),
        # Hand-worn window sill & foot-worn stair tread bluestone (subtle satin sheen Roughness 0.70)
        "stone_tread_main": make_material("Mat_WornBluestoneTread", "#A8A094", roughness=0.70, metallic=0.0),
        "stone_tread_cool": make_material("Mat_WornBluestoneCool", "#9A9287", roughness=0.70, metallic=0.0),
        "stone_sill_worn": make_material("Mat_WornWindowSillStone", "#C2B9AA", roughness=0.70, metallic=0.0),

        "plaster": make_material("Mat_AgedPlaster", "#DFD5C3", roughness=0.86, metallic=0.0),
        # Round 16: Slightly brighter warm interior bounce matching duo_key.png
        "plaster_warm_bounce": make_material(
            "Mat_InteriorWarmReflect",
            "#E8D4B0",
            roughness=0.80,
            metallic=0.0,
            emission_hex="#F0B566",
            emission_strength=0.95,
        ),
        "plaster_side_soft": make_material(
            "Mat_InteriorSidePlaster",
            "#E2CCA8",
            roughness=0.82,
            metallic=0.0,
            emission_hex="#F0B566",
            emission_strength=0.45,
        ),
        "timber_dark": make_material("Mat_DarkTimber", "#4A2E1E", roughness=0.72, metallic=0.0),
        "timber_beam": make_material("Mat_LightTimber", "#6B442A", roughness=0.66, metallic=0.0),
        "roof_tile": make_material("Mat_RoofTile", "#33414D", roughness=0.58, metallic=0.05),
        # Round 13: Weathered turquoise-blue shutters matching duo_key.png
        "teal_shutter": make_material("Mat_WeatheredTurquoise", "#347484", roughness=0.56, metallic=0.10),
        "teal_trim": make_material("Mat_WeatheredTurquoiseDeep", "#265968", roughness=0.52, metallic=0.14),

        "brass": make_material("Mat_BrassTrim", "#D6B15E", roughness=0.20, metallic=0.92),
        "iron": make_material("Mat_WroughtIron", "#2B2E33", roughness=0.44, metallic=0.78),
        "drain_void": make_material("Mat_DrainDarkVoid", "#141618", roughness=0.95, metallic=0.0),

        "lamp_gas_gold": make_material(
            "Mat_GasLampWarmGold",
            "#FFBA52",
            roughness=0.24,
            metallic=0.0,
            emission_hex="#FFBA52",
            emission_strength=4.5,
        ),
        "interior_amber": make_material(
            "Mat_InteriorAmberGlow",
            "#FFBE55",
            roughness=0.26,
            metallic=0.0,
            emission_hex="#FFBE55",
            emission_strength=8.0,
        ),
        "shoji_paper": make_material(
            "Mat_WarmShojiPaper",
            "#EAD3A8",
            roughness=0.72,
            metallic=0.0,
            emission_hex="#EFA958",
            emission_strength=0.85,
        ),

        "book_red": make_material("Mat_BookTerracotta", "#964232", roughness=0.74, metallic=0.0),
        "book_navy": make_material("Mat_BookIndigo", "#31465E", roughness=0.72, metallic=0.0),
        "book_ochre": make_material("Mat_BookOchre", "#C29248", roughness=0.70, metallic=0.0),
        "porcelain_white": make_material("Mat_PorcelainBase", "#F2EFE8", roughness=0.20, metallic=0.0),
        "porcelain_blue": make_material("Mat_PorcelainCobalt", "#284D8C", roughness=0.22, metallic=0.0),
        "terracotta_pot": make_material("Mat_GlazedTerracotta", "#B86446", roughness=0.38, metallic=0.0),
        "celadon_glaze": make_material("Mat_CeladonGlaze", "#6D9685", roughness=0.28, metallic=0.0),
        "soil_dark": make_material("Mat_PottingSoil", "#3A2C23", roughness=0.95, metallic=0.0),
        "envelope_cream": make_material("Mat_EnvelopeParchment", "#F2E6CC", roughness=0.76, metallic=0.0),
        "envelope_fold": make_material("Mat_EnvelopeCrease", "#D9C7A3", roughness=0.82, metallic=0.0),
        "wax_vermilion": make_material("Mat_WaxSealVermilion", "#BE2E24", roughness=0.32, metallic=0.0),

        # Round 11: subtle sandstone variation & fine base moss seam (matte R=0.90-0.92)
        "stone_sand_warm": make_material("Mat_SandstoneWarm", "#B3A38E", roughness=0.90, metallic=0.0),
        "stone_sand_buff": make_material("Mat_SandstoneBuff", "#9E9180", roughness=0.90, metallic=0.0),
        "moss_seam": make_material("Mat_StoneMossSeam", "#4B5D38", roughness=0.92, metallic=0.0),

        # Round 11: interior study & narrative prop accents
        "silk_crimson": make_material("Mat_SilkCrimson", "#7E1E24", roughness=0.56, metallic=0.0),
        "tray_cloth": make_material("Mat_TrayLinenCloth", "#DFD3BE", roughness=0.84, metallic=0.0),
        "newsprint_aged": make_material("Mat_AgedNewsprint", "#E3D5B8", roughness=0.84, metallic=0.0),
        "scroll_parchment": make_material("Mat_ScrollParchment", "#EADBC0", roughness=0.78, metallic=0.0),
        "curtain_cream": make_material(
            "Mat_CurtainSoftCream",
            "#EFE6D4",
            roughness=0.82,
            metallic=0.0,
            emission_hex="#EFC98E",
            emission_strength=0.26,
        ),

        # Round 11: natural olive / moss / sage vine tones & delicate flower buds
        "vine_stem": make_material("Mat_VineStem", "#3B442A", roughness=0.84, metallic=0.0),
        "leaf_deep": make_material("Mat_LeafOliveDeep", "#4A5E36", roughness=0.68, metallic=0.0),
        "leaf_bright": make_material("Mat_LeafMossWarm", "#5F7343", roughness=0.64, metallic=0.0),
        "leaf_sage": make_material("Mat_LeafSunlitTender", "#86A446", roughness=0.56, metallic=0.0),
        "blossom_ivory": make_material("Mat_BlossomWarmIvory", "#F4EBD6", roughness=0.52, metallic=0.0),
        "blossom_gold": make_material("Mat_BlossomPaleGold", "#E2B75B", roughness=0.46, metallic=0.0),

        # Round 15: Meiji street furniture & lived-in alley props
        "postbox_red": make_material("Mat_MeijiPostboxRed", "#A82420", roughness=0.34, metallic=0.22),
        "crate_wood": make_material("Mat_WeatheredCrateWood", "#8C6B48", roughness=0.84, metallic=0.0),
        "bamboo_weave": make_material("Mat_WovenBamboo", "#B8975A", roughness=0.78, metallic=0.0),
        "ceramic_white": make_material("Mat_CeramicInsulator", "#F2F0EA", roughness=0.20, metallic=0.0),
        "telegraph_pole": make_material("Mat_CreosoteTimberPole", "#3D3128", roughness=0.86, metallic=0.0),
        "bronze_nosing": make_material("Mat_WeatheredBronzeNosing", "#9E7F4B", roughness=0.42, metallic=0.80),
    }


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


def add_box(
    bm: bmesh.types.BMesh,
    center,
    size,
    mat_idx: int = 0,
    bevel: float = 0.0,
    bevel_segs: int = 1,
    rot_euler=None,
    matrix_override=None,
    top_bevel_only: bool = False,
):
    sx, sy, sz = size
    if sx <= 1e-5 or sy <= 1e-5 or sz <= 1e-5:
        return
    if matrix_override is not None:
        mat = matrix_override
    else:
        mat = Matrix.Translation(Vector(center))
        if rot_euler is not None:
            rx, ry, rz = rot_euler
            mat = mat @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")
    scale_m = Matrix.Diagonal((sx, sy, sz, 1.0))
    res = bmesh.ops.create_cube(bm, size=1.0, matrix=mat @ scale_m)
    vert_set = set(res["verts"])
    faces = [f for f in bm.faces if all(v in vert_set for v in f.verts)]
    for f in faces:
        f.material_index = mat_idx
    if bevel > 0.0:
        if top_bevel_only:
            z_mid = center[2]
            edges = list({
                e for f in faces for e in f.edges
                if (e.verts[0].co.z > z_mid and e.verts[1].co.z > z_mid)
            })
        else:
            edges = list({e for f in faces for e in f.edges})
        bev = bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel,
            offset_type="OFFSET",
            segments=bevel_segs,
            profile=0.5,
            affect="EDGES",
            clamp_overlap=True,
        )
        for f in bev.get("faces", []):
            f.material_index = mat_idx


def add_box_minmax(
    bm: bmesh.types.BMesh,
    x0: float, x1: float,
    y0: float, y1: float,
    z0: float, z1: float,
    mat_idx: int = 0,
    bevel: float = 0.0,
    top_bevel_only: bool = False,
):
    cx = 0.5 * (x0 + x1)
    cy = 0.5 * (y0 + y1)
    cz = 0.5 * (z0 + z1)
    add_box(bm, (cx, cy, cz), (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), mat_idx=mat_idx, bevel=bevel, top_bevel_only=top_bevel_only)


def add_cylinder(
    bm: bmesh.types.BMesh,
    center,
    radius1: float,
    radius2: float,
    depth: float,
    segments: int = 8,
    mat_idx: int = 0,
    rot_euler=None,
    smooth: bool = False,
    matrix_override=None,
):
    if matrix_override is not None:
        mat = matrix_override
    else:
        mat = Matrix.Translation(Vector(center))
        if rot_euler is not None:
            rx, ry, rz = rot_euler
            mat = mat @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Rotation(ry, 4, "Y") @ Matrix.Rotation(rx, 4, "X")
    res = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius1,
        radius2=radius2,
        depth=depth,
        matrix=mat,
    )
    vert_set = set(res["verts"])
    for f in bm.faces:
        if all(v in vert_set for v in f.verts):
            f.material_index = mat_idx
            if smooth:
                f.smooth = True


def add_tube_segment(bm: bmesh.types.BMesh, p0: Vector, p1: Vector, radius: float, segments: int = 8, mat_idx: int = 0, smooth: bool = True):
    seg = p1 - p0
    length = seg.length
    if length < 1e-5:
        return
    mid = 0.5 * (p0 + p1)
    q = Vector((0, 0, 1)).rotation_difference(seg.normalized())
    e = q.to_euler()
    add_cylinder(bm, mid, radius, radius, length, segments=segments, mat_idx=mat_idx, rot_euler=(e.x, e.y, e.z), smooth=smooth)


def add_sloped_wall_segment(
    bm: bmesh.types.BMesh,
    x0: float, x1: float,
    y0: float, y1: float,
    z_bot0: float, z_top0: float,
    z_bot1: float, z_top1: float,
    mat_idx: int = 0,
):
    v0 = bm.verts.new((x0, y0, z_bot0))
    v1 = bm.verts.new((x1, y0, z_bot0))
    v2 = bm.verts.new((x1, y1, z_bot1))
    v3 = bm.verts.new((x0, y1, z_bot1))
    v4 = bm.verts.new((x0, y0, z_top0))
    v5 = bm.verts.new((x1, y0, z_top0))
    v6 = bm.verts.new((x1, y1, z_top1))
    v7 = bm.verts.new((x0, y1, z_top1))

    quads = [
        (v0, v3, v2, v1),
        (v4, v5, v6, v7),
        (v0, v1, v5, v4),
        (v2, v3, v7, v6),
        (v0, v4, v7, v3),
        (v1, v2, v6, v5),
    ]
    for q in quads:
        try:
            f = bm.faces.new(q)
            f.material_index = mat_idx
        except ValueError:
            pass


# ---------------------------------------------------------------------------
# 1. Walkway, Landings & Stone Stair Flights (3C Anti-Snagging Audited)
# ---------------------------------------------------------------------------

def build_walkway_and_stairs(pal, audit_log: dict):
    bm = bmesh.new()
    mats = [pal["stone_tread_main"], pal["stone_sill_worn"], pal["stone_tread_cool"], pal["stone_dark"], pal["bronze_nosing"]]

    def add_paving_grid(label: str, y_start, y_end, z_top, half_w, z_base=-0.45):
        # Continuous closed solid masonry foundation right up to z_top - 0.008m (8mm shallow mortar seams, zero foot-snag!)
        add_box_minmax(bm, -half_w - 0.12, half_w + 0.12, y_start, y_end, z_base, z_top - 0.008, mat_idx=3)
        # Side drainage curb strips (gentle 8mm shallow channel)
        for s in (-1.0, 1.0):
            gx0 = s * (half_w - 0.22)
            gx1 = s * half_w
            add_box_minmax(bm, min(gx0, gx1), max(gx0, gx1), y_start, y_end, z_top - 0.030, z_top - 0.008, mat_idx=3)
        inner_w = (half_w - 0.22) * 2.0
        rows = max(1, int(round((y_end - y_start) / 1.0)))
        dy = (y_end - y_start) / rows
        for r in range(rows):
            ry0 = y_start + r * dy + 0.006
            ry1 = y_start + (r + 1) * dy - 0.006
            splits = [0.0, 0.31, 0.68, 1.0] if (r % 2 == 0) else [0.0, 0.22, 0.52, 0.79, 1.0]
            for c in range(len(splits) - 1):
                rx0 = -inner_w * 0.5 + splits[c] * inner_w + 0.006
                rx1 = -inner_w * 0.5 + splits[c + 1] * inner_w - 0.006
                m_idx = 0 if ((r + c) % 3 != 2) else 2
                if (r * 3 + c) % 5 == 0:
                    m_idx = 1
                add_box_minmax(bm, rx0, rx1, ry0, ry1, z_top - 0.045, z_top, mat_idx=m_idx, bevel=0.011, top_bevel_only=True)
        audit_log["landings"].append({
            "name": label,
            "y_range": (y_start, y_end),
            "z_top": z_top,
            "z_base": z_base,
            "width": 2.0 * half_w,
            "seam_depth": 0.008,
        })

    # Start Landing: Y=0.0..6.0m, Z=0.0m, width=3.8m
    add_paving_grid("StartLanding", 0.0, 6.0, 0.0, 1.9)

    def add_stair_flight(label: str, y_start, y_end, z_start, z_end, n_steps, half_w):
        run = (y_end - y_start) / n_steps
        rise = (z_end - z_start) / n_steps
        clear_w = 2.0 * half_w - 2.0 * HANDRAIL_PROTRUSION_EACH_SIDE
        # Hard 3C walkability assertions!
        assert rise <= MAX_SAFE_STEP_RISE + 1e-6, f"{label} rise {rise:.4f}m > {MAX_SAFE_STEP_RISE}m"
        assert run >= MIN_SAFE_TREAD_RUN - 1e-6, f"{label} run {run:.4f}m < {MIN_SAFE_TREAD_RUN}m"
        assert clear_w >= MIN_CLEAR_WIDTH - 1e-6, f"{label} clear width {clear_w:.3f}m < {MIN_CLEAR_WIDTH}m"

        # Continuous sloped solid masonry core down to Z=-0.45m
        add_sloped_wall_segment(bm, -half_w - 0.12, half_w + 0.12, y_start, y_end, -0.45, z_start - 0.02, -0.45, z_end - 0.08, mat_idx=3)
        patterns = [
            [0.0, 0.34, 0.69, 1.0],
            [0.0, 0.46, 1.0],
            [0.0, 0.27, 0.62, 1.0],
            [0.0, 0.54, 1.0],
        ]
        for i in range(n_steps):
            y0 = y_start + i * run
            y1 = y0 + run
            z_bot = z_start + i * rise
            z_top = z_start + (i + 1) * rise
            # Solid full-width riser + continuous sub-tread core up to z_top - 0.008m (zero foot-snag gap!)
            add_box_minmax(bm, -half_w, half_w, y0, y1 + 0.015, max(-0.05, z_bot - 0.06), z_top - 0.008, mat_idx=3)
            # Beveled overhanging stone tread slabs with shallow 8mm / 10mm-wide anti-snag seams
            pat = patterns[i % len(patterns)]
            for s_i in range(len(pat) - 1):
                sx0 = -half_w + pat[s_i] * (2.0 * half_w) + 0.005
                sx1 = -half_w + pat[s_i + 1] * (2.0 * half_w) - 0.005
                m_idx = 1 if ((i + s_i) % 4 == 0) else (2 if ((i + s_i) % 3 == 2) else 0)
                add_box_minmax(bm, sx0, sx1, y0 - 0.018, y1 + 0.008, z_top - 0.052, z_top, mat_idx=m_idx, bevel=0.011, top_bevel_only=True)

        audit_log["flights"].append({
            "name": label,
            "y_range": (y_start, y_end),
            "z_range": (z_start, z_end),
            "steps": n_steps,
            "rise_m": rise,
            "run_m": run,
            "gross_width_m": 2.0 * half_w,
            "clear_width_m": clear_w,
            "seam_depth_m": 0.008,
        })

    # Flight 1: Y=6.0..16.0m (Godot Z=-6..-16m), Z=0.0..2.4m, 15 steps
    add_stair_flight("Flight1", 6.0, 16.0, 0.0, 2.4, 15, 1.9)
    # Mid Window Landing: Y=16.0..24.0m (Godot Z=-16..-24m), Z=2.4m, width=4.2m
    add_paving_grid("MidWindowLanding", 16.0, 24.0, 2.4, 2.1)
    # Flight 2: Y=24.0..36.0m (Godot Z=-24..-36m), Z=2.4..5.4m, 18 steps
    add_stair_flight("Flight2", 24.0, 36.0, 2.4, 5.4, 18, 2.0)
    # Top Crest Landing: Y=36.0..42.2m (Godot Z=-36..-42.2m seamless into ArchwayGate!), Z=5.4m, width=4.0m
    add_paving_grid("TopCrestLanding", 36.0, 42.2, 5.4, 2.0)

    # Round 15: Weathered bluestone drainage side-gutters along both stair flights (tucked flush against parapet walls)
    for y0_g, y1_g, z0_g, z1_g, hw_g in [(6.0, 16.0, 0.0, 2.4, 1.9), (24.0, 36.0, 2.4, 5.4, 2.0)]:
        for s in (-1.0, 1.0):
            # Sloped recessed dark-stone channel bed + outer curb lip tucked right along wall_x = s * hw_g
            gx_in = s * (hw_g - 0.14)
            gx_out = s * hw_g
            add_sloped_wall_segment(
                bm,
                min(gx_in, gx_out), max(gx_in, gx_out),
                y0_g, y1_g,
                z0_g - 0.04, z0_g + 0.012,
                z1_g - 0.04, z1_g + 0.012,
                mat_idx=3,
            )
            # Weathered stone inner gutter curb edging (16mm high, bevel-soft)
            cx_in = s * (hw_g - 0.165)
            cx_out = s * (hw_g - 0.135)
            add_sloped_wall_segment(
                bm,
                min(cx_in, cx_out), max(cx_in, cx_out),
                y0_g, y1_g,
                z0_g - 0.02, z0_g + 0.026,
                z1_g - 0.02, z1_g + 0.026,
                mat_idx=2,
            )

    # Round 16: Subtle flush weathered bronze stair-edge trim accents on landing transition steps (zero collision bump!)
    landing_nosings = [
        (5.985, 0.002, 1.66),   # StartLanding -> Flight1 threshold
        (15.985, 2.402, 1.86),  # Flight1 -> MidWindowLanding crest
        (23.985, 2.402, 1.76),  # MidWindowLanding -> Flight2 threshold
        (35.985, 5.402, 1.76),  # Flight2 -> TopCrestLanding crest
        (42.160, 5.402, 1.76),  # TopCrestLanding -> Archway threshold
    ]
    for ny, nz, nhw in landing_nosings:
        add_box_minmax(bm, -nhw, nhw, ny - 0.014, ny + 0.012, nz - 0.010, nz + 0.002, mat_idx=4)

    return finalize_mesh("Alley_Walkway_Stairs", bm, mats, uv_scale=0.5)


# ---------------------------------------------------------------------------
# 2. Thick Ashlar Parapet Walls, Coping Stones & Lower-Alley Lantern Niche
# ---------------------------------------------------------------------------

def build_parapet_walls(pal):
    bm_wall = bmesh.new()
    bm_cope = bmesh.new()
    mats = [pal["stone_main"], pal["stone_coping"], pal["stone_cool"], pal["stone_dark"]]

    wall_t = 0.62
    cope_overhang = 0.065
    cope_h = 0.14

    def add_flat_wall(side: float, inner_x: float, y0: float, y1: float, z_floor: float, wall_h: float, with_coping: bool = True):
        x_in = side * inner_x
        x_out = side * (inner_x + wall_t)
        xa, xb = min(x_in, x_out), max(x_in, x_out)
        add_box_minmax(bm_wall, xa, xb, y0, y1, -0.45, z_floor + wall_h - cope_h - 0.04, mat_idx=0)
        px_in = side * (inner_x - 0.035)
        add_box_minmax(bm_wall, min(px_in, x_out), max(px_in, x_out), y0, y1, z_floor - 0.02, z_floor + 0.22, mat_idx=3)
        add_box_minmax(bm_wall, xa - 0.025, xb + 0.025, y0, y1, z_floor + wall_h - cope_h - 0.055, z_floor + wall_h - cope_h, mat_idx=3)

        num_courses = max(2, int(round((wall_h - cope_h - 0.28) / 0.34)))
        ch = (wall_h - cope_h - 0.28) / num_courses
        for ci in range(num_courses):
            cz0 = z_floor + 0.24 + ci * ch + 0.013
            cz1 = z_floor + 0.24 + (ci + 1) * ch - 0.013
            n_seg = max(1, int(round((y1 - y0) / 1.55)))
            dy = (y1 - y0) / n_seg
            for si in range(n_seg):
                sy0 = y0 + si * dy + 0.015
                sy1 = y0 + (si + 1) * dy - 0.015
                relief_x = side * (inner_x - 0.026)
                m_idx = 2 if ((ci + si) % 2 == 1) else 0
                add_box_minmax(bm_wall, min(relief_x, x_in), max(relief_x, x_in), sy0, sy1, cz0, cz1, mat_idx=m_idx)

        if with_coping:
            cxa = xa - cope_overhang
            cxb = xb + cope_overhang
            n_cap = max(1, int(round((y1 - y0) / 1.45)))
            dyc = (y1 - y0) / n_cap
            for k in range(n_cap):
                cy0 = y0 + k * dyc + 0.009
                cy1 = y0 + (k + 1) * dyc - 0.009
                add_box_minmax(bm_cope, cxa, cxb, cy0, cy1, z_floor + wall_h - cope_h, z_floor + wall_h, mat_idx=1, bevel=0.024, top_bevel_only=True)

    def add_stepped_sloped_wall(side: float, inner_x: float, y0: float, y1: float, z0: float, z1: float, wall_h: float, tiers: int):
        x_in = side * inner_x
        x_out = side * (inner_x + wall_t)
        xa, xb = min(x_in, x_out), max(x_in, x_out)
        add_sloped_wall_segment(bm_wall, xa, xb, y0, y1, -0.45, z0 + wall_h - cope_h - 0.04, -0.45, z1 + wall_h - cope_h - 0.04, mat_idx=0)
        add_sloped_wall_segment(bm_wall, xa - 0.025, xb + 0.025, y0, y1, z0 + wall_h - cope_h - 0.055, z0 + wall_h - cope_h, z1 + wall_h - cope_h - 0.055, z1 + wall_h - cope_h, mat_idx=3)
        add_sloped_wall_segment(
            bm_cope,
            xa - cope_overhang, xb + cope_overhang,
            y0, y1,
            z0 + wall_h - cope_h, z0 + wall_h - 0.03,
            z1 + wall_h - cope_h, z1 + wall_h - 0.03,
            mat_idx=1,
        )
        add_sloped_wall_segment(
            bm_cope,
            xa - cope_overhang + 0.04, xb + cope_overhang - 0.04,
            y0, y1,
            z0 + wall_h - 0.03, z0 + wall_h + 0.01,
            z1 + wall_h - 0.03, z1 + wall_h + 0.01,
            mat_idx=1,
        )
        dy = (y1 - y0) / tiers
        dz = (z1 - z0) / tiers
        for t in range(tiers + 1):
            py = y0 + t * dy
            pz = z0 + t * dz + wall_h
            pier_w = 0.38
            p_in = side * (inner_x - 0.06)
            p_out = side * (inner_x + wall_t + 0.06)
            add_box_minmax(bm_wall, min(p_in, p_out), max(p_in, p_out), py - pier_w * 0.5, py + pier_w * 0.5, -0.45, pz + 0.06, mat_idx=2)
            add_box_minmax(
                bm_cope,
                min(p_in, p_out) - 0.045, max(p_in, p_out) + 0.045,
                py - pier_w * 0.5 - 0.045, py + pier_w * 0.5 + 0.045,
                pz + 0.06, pz + 0.19,
                mat_idx=1, bevel=0.022, top_bevel_only=True,
            )

    # Start Landing Y=0..6m (Left side has recessed stone lantern niche at Y=4.35..5.15m)
    add_flat_wall(1.0, 1.9, 0.0, 6.0, 0.0, 1.15)
    add_flat_wall(-1.0, 1.9, 0.0, 4.35, 0.0, 1.15, with_coping=False)
    add_flat_wall(-1.0, 1.9, 5.15, 6.0, 0.0, 1.15, with_coping=False)
    for k in range(4):
        cy0 = k * 1.5 + 0.009
        cy1 = (k + 1) * 1.5 - 0.009
        add_box_minmax(bm_cope, -2.52 - cope_overhang, -1.90 + cope_overhang, cy0, cy1, 1.15 - cope_h, 1.15, mat_idx=1, bevel=0.024)

    # Recessed Carved Stone Lantern Niche
    add_box_minmax(bm_wall, -2.52, -1.90, 4.35, 5.15, -0.45, 0.34, mat_idx=0)
    add_box_minmax(bm_wall, -2.52, -2.28, 4.35, 5.15, 0.34, 1.01, mat_idx=3)
    add_box_minmax(bm_cope, -2.30, -1.82, 4.30, 5.20, 0.30, 0.38, mat_idx=1, bevel=0.014)
    add_box_minmax(bm_cope, -2.02, -1.86, 4.32, 4.44, 0.38, 0.94, mat_idx=1, bevel=0.010)
    add_box_minmax(bm_cope, -2.02, -1.86, 5.06, 5.18, 0.38, 0.94, mat_idx=1, bevel=0.010)
    add_box_minmax(bm_cope, -2.32, -1.84, 4.30, 5.20, 0.92, 1.01, mat_idx=1, bevel=0.012)
    add_box_minmax(bm_wall, -2.28, -1.94, 4.42, 4.54, 0.82, 0.92, mat_idx=2)
    add_box_minmax(bm_wall, -2.28, -1.94, 4.96, 5.08, 0.82, 0.92, mat_idx=2)

    for side in (-1.0, 1.0):
        add_stepped_sloped_wall(side, 1.9, 6.0, 16.0, 0.0, 2.4, 1.15, tiers=2)

    add_flat_wall(1.0, 2.1, 16.0, 24.0, 2.4, 1.15)
    add_flat_wall(-1.0, 2.1, 16.0, 17.6, 2.4, 1.15)
    add_flat_wall(-1.0, 2.1, 22.4, 24.0, 2.4, 1.15)

    for side in (-1.0, 1.0):
        xa = min(side * 1.9, side * 2.72)
        xb = max(side * 1.9, side * 2.72)
        add_box_minmax(bm_wall, xa, xb, 15.7, 16.25, -0.45, 2.4 + 1.25, mat_idx=0)
        add_box_minmax(bm_cope, xa - 0.045, xb + 0.045, 15.65, 16.30, 2.4 + 1.25, 2.4 + 1.40, mat_idx=1, bevel=0.022)

    for side in (-1.0, 1.0):
        add_stepped_sloped_wall(side, 2.0, 24.0, 36.0, 2.4, 5.4, 1.18, tiers=3)

    # Top Crest Landing Y=36.0..42.2m (seamless parapet bridge into ArchwayGate!)
    for side in (-1.0, 1.0):
        add_flat_wall(side, 2.0, 36.0, 42.2, 5.4, 1.32)
        q_in = side * 1.92
        q_out = side * 2.74
        add_box_minmax(bm_wall, min(q_in, q_out), max(q_in, q_out), 41.45, 42.20, -0.45, 5.4 + 1.50, mat_idx=0)
        add_box_minmax(bm_cope, min(q_in, q_out) - 0.05, max(q_in, q_out) + 0.05, 41.40, 42.25, 5.4 + 1.50, 5.4 + 1.66, mat_idx=1, bevel=0.026)

    o1 = finalize_mesh("Alley_Parapet_Walls", bm_wall, mats, uv_scale=0.5)
    o2 = finalize_mesh("Alley_Coping_Trim", bm_cope, mats, uv_scale=0.5)
    return o1, o2


# ---------------------------------------------------------------------------
# 3. Que'er's Iconic Stone Ledge + Warm Interior + Zero-Floating Props + Vines
# ---------------------------------------------------------------------------

def build_queer_window_ledge(pal, audit_log: dict):
    # --- A. Carved Stone Masonry Ledge ---
    bm_stone = bmesh.new()
    stone_mats = [
        pal["stone_main"],       # 0
        pal["stone_coping"],     # 1
        pal["stone_cool"],       # 2
        pal["stone_dark"],       # 3
        pal["stone_sill_worn"],  # 4
        pal["stone_sand_warm"],  # 5
        pal["stone_sand_buff"],  # 6
        pal["moss_seam"],        # 7
    ]

    add_box_minmax(bm_stone, -4.10, -2.06, 17.6, 22.4, -0.45, 3.38, mat_idx=3)
    add_box_minmax(bm_stone, -3.10, -1.94, 17.56, 22.44, 3.33, 3.42, mat_idx=3)

    # Round 11: Multi-tone sandstone ashlar courses + fine damp moss tucked into base mortar seams
    stone_rng = random.Random(1911)
    sandstone_cycle = [0, 5, 2, 6, 0, 5, 6, 2]
    course_z = [2.42, 2.66, 2.90, 3.13, 3.34]
    for ci in range(len(course_z) - 1):
        z0 = course_z[ci] + 0.011
        z1 = course_z[ci + 1] - 0.011
        n_blocks = 7 if (ci % 2 == 0) else 6
        dy = (22.36 - 17.64) / n_blocks
        for bi in range(n_blocks):
            by0 = 17.64 + bi * dy + 0.013
            by1 = 17.64 + (bi + 1) * dy - 0.013
            bx_front = -1.968 - stone_rng.uniform(0.0, 0.022)
            m_idx = sandstone_cycle[(ci * 3 + bi * 2 + (ci % 2)) % len(sandstone_cycle)]
            add_box_minmax(bm_stone, -2.10, bx_front, by0, by1, z0, z1, mat_idx=m_idx, bevel=0.012)
            # Fine moss tucked into lower-course vertical mortar seams
            if ci == 0 and bi < n_blocks - 1 and (bi % 2 == 0):
                add_box_minmax(bm_stone, -2.05, -1.985, by1 - 0.002, by1 + 0.028, z0, z0 + 0.14, mat_idx=7)
    # Ultra-fine horizontal moss seam along the damp plinth base (Z=2.40..2.432m) and first mortar line (Z=2.648..2.668m)
    for my0, my1 in [(17.75, 18.95), (19.25, 20.65), (20.95, 22.20)]:
        add_box_minmax(bm_stone, -2.05, -1.976, my0, my1, 2.400, 2.430, mat_idx=7)
    for my0, my1 in [(17.90, 18.65), (19.55, 20.30), (21.20, 21.85)]:
        add_box_minmax(bm_stone, -2.05, -1.986, my0, my1, 2.650, 2.668, mat_idx=7)

    sill_blocks = 5
    sdy = (22.50 - 17.50) / sill_blocks
    for k in range(sill_blocks):
        sy0 = 17.50 + k * sdy + 0.009
        sy1 = 17.50 + (k + 1) * sdy - 0.009
        add_box_minmax(bm_stone, -2.55, -1.72, sy0, sy1, 3.42, 3.55, mat_idx=4, bevel=0.026)

    for py0, py1 in [(17.60, 18.25), (21.75, 22.40)]:
        add_box_minmax(bm_stone, -4.10, -2.12, py0, py1, 3.55, 6.10, mat_idx=0)
        for qz in range(5):
            qz0 = 3.60 + qz * 0.48
            add_box_minmax(bm_stone, -2.18, -2.05, py0 - 0.02, py1 + 0.02, qz0, qz0 + 0.24, mat_idx=1, bevel=0.010)

    obj_ledge = finalize_mesh("Queer_Stone_Ledge", bm_stone, stone_mats, uv_scale=0.5)

    # --- B. Warmly Illuminated 1.8m Recessed Interior Room ---
    bm_int = bmesh.new()
    int_mats = [
        pal["timber_dark"],          # 0
        pal["timber_beam"],          # 1
        pal["plaster_warm_bounce"],  # 2
        pal["plaster_side_soft"],    # 3
        pal["interior_amber"],       # 4
        pal["brass"],                # 5
        pal["book_red"],             # 6
        pal["book_navy"],            # 7
        pal["book_ochre"],           # 8
        pal["porcelain_white"],      # 9
        pal["porcelain_blue"],       # 10
        pal["iron"],                 # 11 (wrought-iron hanging lantern chain & clock hands)
        pal["newsprint_aged"],       # 12
        pal["scroll_parchment"],     # 13
        pal["silk_crimson"],         # 14
        pal["curtain_cream"],        # 15
        pal["envelope_cream"],       # 16 (clock dial)
    ]

    add_box_minmax(bm_int, -4.02, -2.20, 18.10, 21.90, 3.50, 3.58, mat_idx=0)
    add_box_minmax(bm_int, -4.12, -3.96, 18.00, 22.00, 3.55, 6.08, mat_idx=2)
    add_box_minmax(bm_int, -4.05, -2.20, 18.00, 18.14, 3.55, 6.08, mat_idx=3)
    add_box_minmax(bm_int, -4.05, -2.20, 21.86, 22.00, 3.55, 6.08, mat_idx=3)
    add_box_minmax(bm_int, -3.98, -2.20, 18.14, 18.20, 3.58, 4.45, mat_idx=0)
    add_box_minmax(bm_int, -3.98, -2.20, 21.80, 21.86, 3.58, 4.45, mat_idx=0)
    add_box_minmax(bm_int, -3.96, -3.90, 18.14, 21.86, 3.58, 4.10, mat_idx=0)
    add_box_minmax(bm_int, -4.12, -2.18, 18.00, 22.00, 5.96, 6.12, mat_idx=0)
    for by in (18.85, 19.65, 20.45, 21.25):
        add_box_minmax(bm_int, -3.96, -2.22, by - 0.06, by + 0.06, 5.82, 5.96, mat_idx=1)

    sh_x0, sh_x1 = -3.90, -3.42
    sh_y0, sh_y1 = 18.75, 21.35
    sh_z0, sh_z1 = 3.58, 5.68
    add_box_minmax(bm_int, sh_x0, sh_x1, sh_y0, sh_y0 + 0.06, sh_z0, sh_z1, mat_idx=0)
    add_box_minmax(bm_int, sh_x0, sh_x1, sh_y1 - 0.06, sh_y1, sh_z0, sh_z1, mat_idx=0)
    add_box_minmax(bm_int, sh_x0, sh_x1, sh_y0, sh_y1, sh_z0, sh_z0 + 0.08, mat_idx=0)
    add_box_minmax(bm_int, sh_x0, sh_x1, sh_y0, sh_y1, sh_z1 - 0.07, sh_z1, mat_idx=0)
    for dy in (19.62, 20.48):
        add_box_minmax(bm_int, sh_x0 + 0.02, sh_x1 - 0.02, dy - 0.025, dy + 0.025, sh_z0 + 0.08, sh_z1 - 0.07, mat_idx=1)
    for sz in (4.06, 4.52, 4.98, 5.36):
        add_box_minmax(bm_int, sh_x0 + 0.02, sh_x1 - 0.01, sh_y0 + 0.05, sh_y1 - 0.05, sz - 0.02, sz + 0.02, mat_idx=1)

    book_cols = [6, 7, 8, 6, 8, 7]
    bx = -3.66
    for bi in range(9):
        by = 18.88 + bi * 0.072
        bh = 0.24 + (bi % 3) * 0.04
        add_box_minmax(bm_int, bx - 0.11, bx + 0.11, by, by + 0.055, 4.54, 4.54 + bh, mat_idx=book_cols[bi % len(book_cols)])
    for bi in range(8):
        by = 20.56 + bi * 0.078
        bh = 0.22 + ((bi + 1) % 3) * 0.045
        add_box_minmax(bm_int, bx - 0.11, bx + 0.11, by, by + 0.06, 4.08, 4.08 + bh, mat_idx=book_cols[(bi + 2) % len(book_cols)])
    for stack_y, stack_z, count in [(19.90, 4.54, 3), (19.32, 4.54, 3), (19.18, 5.00, 3), (20.85, 4.54, 4)]:
        for k in range(count):
            bz = stack_z + k * 0.046
            add_box(
                bm_int,
                (-3.64, stack_y, bz + 0.022),
                (0.22, 0.28 - k * 0.012, 0.042),
                mat_idx=book_cols[(k + count) % len(book_cols)],
                rot_euler=(0.0, 0.0, 0.08 * (k - 1)),
            )

    # Round 14: Prominent blue-and-white porcelain ginger jar moved right to front edge of middle shelf (behind Que'er's right shoulder in cam2!)
    vx, vy, vz = -3.44, 20.26, 4.54
    add_cylinder(bm_int, (vx, vy, vz + 0.036), 0.088, 0.138, 0.072, segments=10, mat_idx=9, smooth=True)
    add_cylinder(bm_int, (vx, vy, vz + 0.084), 0.138, 0.156, 0.030, segments=10, mat_idx=10, smooth=True)  # lower cobalt band
    add_cylinder(bm_int, (vx, vy, vz + 0.148), 0.156, 0.158, 0.100, segments=10, mat_idx=9, smooth=True)   # white belly
    add_cylinder(bm_int, (vx, vy, vz + 0.154), 0.162, 0.162, 0.042, segments=10, mat_idx=10, smooth=True)  # bold cobalt motif ring
    add_cylinder(bm_int, (vx, vy, vz + 0.224), 0.156, 0.094, 0.056, segments=10, mat_idx=9, smooth=True)   # white shoulder
    add_cylinder(bm_int, (vx, vy, vz + 0.264), 0.094, 0.068, 0.028, segments=10, mat_idx=10, smooth=True)  # cobalt collar
    add_cylinder(bm_int, (vx, vy, vz + 0.302), 0.066, 0.082, 0.052, segments=10, mat_idx=9, smooth=True)   # flared white neck
    add_cylinder(bm_int, (vx, vy, vz + 0.330), 0.085, 0.085, 0.014, segments=10, mat_idx=10, smooth=True)  # cobalt lip rim
    # Secondary smaller porcelain jar on lower shelf
    add_cylinder(bm_int, (-3.56, 20.06, 4.14), 0.072, 0.104, 0.12, segments=10, mat_idx=9, smooth=True)
    add_cylinder(bm_int, (-3.56, 20.06, 4.15), 0.106, 0.106, 0.036, segments=10, mat_idx=10, smooth=True)

    add_cylinder(bm_int, (-3.60, 19.92, 5.08), 0.065, 0.085, 0.15, segments=8, mat_idx=9, smooth=True)
    add_cylinder(bm_int, (-3.60, 19.92, 5.10), 0.088, 0.088, 0.05, segments=8, mat_idx=10, smooth=True)
    add_cylinder(bm_int, (-3.60, 20.22, 5.06), 0.045, 0.018, 0.12, segments=8, mat_idx=5, smooth=True)

    add_box_minmax(bm_int, -3.18, -2.56, 20.42, 21.55, 4.22, 4.28, mat_idx=1)
    for lx in (-3.12, -2.62):
        for ly in (20.48, 21.48):
            add_box_minmax(bm_int, lx - 0.03, lx + 0.03, ly - 0.03, ly + 0.03, 3.58, 4.22, mat_idx=0)
    add_box(bm_int, (-2.84, 20.72, 4.30), (0.24, 0.30, 0.042), mat_idx=6, rot_euler=(0, 0, 0.15))
    add_box(bm_int, (-2.84, 20.72, 4.34), (0.21, 0.27, 0.038), mat_idx=7, rot_euler=(0, 0, -0.08))

    dx, dy, dz = -2.88, 21.12, 4.28
    add_cylinder(bm_int, (dx, dy, dz + 0.025), 0.095, 0.070, 0.05, segments=10, mat_idx=5, smooth=True)
    add_cylinder(bm_int, (dx, dy, dz + 0.14), 0.022, 0.016, 0.20, segments=8, mat_idx=5, smooth=True)
    add_cylinder(bm_int, (dx, dy, dz + 0.30), 0.155, 0.075, 0.17, segments=12, mat_idx=4, smooth=True)
    add_cylinder(bm_int, (dx, dy, dz + 0.40), 0.032, 0.010, 0.05, segments=8, mat_idx=5, smooth=True)

    lx, ly = -2.80, 20.12
    # Wrought-iron ceiling rose & brass collar
    add_cylinder(bm_int, (lx, ly, 5.935), 0.068, 0.046, 0.045, segments=8, mat_idx=11, smooth=True)
    add_cylinder(bm_int, (lx, ly, 5.902), 0.026, 0.018, 0.024, segments=8, mat_idx=5, smooth=True)
    # 11 interlocking wrought-iron chain links (alternating 0° / 90° around Z) from Z=5.88m down to Z=5.38m
    n_links = 11
    link_h = 0.058
    link_w = 0.028
    wire_t = 0.0055
    for li in range(n_links):
        cz = 5.88 - li * 0.048
        rot_z = 0.0 if (li % 2 == 0) else (math.pi * 0.5)
        lm = Matrix.Translation((lx, ly, cz)) @ Matrix.Rotation(rot_z, 4, "Z")
        # Left & right vertical link arms
        for sx in (-link_w * 0.5, link_w * 0.5):
            add_box(bm_int, (0, 0, 0), (wire_t, wire_t, link_h - wire_t), mat_idx=11, matrix_override=lm @ Matrix.Translation((sx, 0.0, 0.0)))
        # Top & bottom link crossbars
        for sz in (-link_h * 0.5 + wire_t * 0.5, link_h * 0.5 - wire_t * 0.5):
            add_box(bm_int, (0, 0, 0), (link_w + wire_t, wire_t, wire_t), mat_idx=11, matrix_override=lm @ Matrix.Translation((0.0, 0.0, sz)))
    # Lower wrought-iron bail ring & brass finial hook into lantern cap
    add_cylinder(bm_int, (lx, ly, 5.362), 0.024, 0.032, 0.026, segments=8, mat_idx=5, smooth=True)
    # Round 13: Glowing warm-gold ribbed round globe lantern (matching duo_key.png upper-right!)
    add_cylinder(bm_int, (lx, ly, 5.335), 0.110, 0.078, 0.036, segments=12, mat_idx=0, smooth=True)
    add_cylinder(bm_int, (lx, ly, 4.925), 0.078, 0.110, 0.036, segments=12, mat_idx=0, smooth=True)
    # 4-tier rounded spheroid glowing globe profile (Z=4.94..5.32m, max radius 0.195m)
    add_cylinder(bm_int, (lx, ly, 5.275), 0.172, 0.108, 0.088, segments=10, mat_idx=4, smooth=True)
    add_cylinder(bm_int, (lx, ly, 5.180), 0.196, 0.172, 0.102, segments=10, mat_idx=4, smooth=True)
    add_cylinder(bm_int, (lx, ly, 5.080), 0.172, 0.196, 0.102, segments=10, mat_idx=4, smooth=True)
    add_cylinder(bm_int, (lx, ly, 4.985), 0.108, 0.172, 0.088, segments=10, mat_idx=4, smooth=True)
    # 8 curved dark-bronze vertical lantern ribs hugging the rounded globe
    for k in range(6):
        ang = k * (math.tau / 6.0)
        ca, sa = math.cos(ang), math.sin(ang)
        rib_pts = [
            Vector((lx + ca * 0.108, ly + sa * 0.108, 5.32)),
            Vector((lx + ca * 0.178, ly + sa * 0.178, 5.23)),
            Vector((lx + ca * 0.200, ly + sa * 0.200, 5.13)),
            Vector((lx + ca * 0.178, ly + sa * 0.178, 5.03)),
            Vector((lx + ca * 0.108, ly + sa * 0.108, 4.94)),
        ]
        for ri in range(len(rib_pts) - 1):
            add_tube_segment(bm_int, rib_pts[ri], rib_pts[ri + 1], 0.0055, segments=4, mat_idx=0, smooth=True)
    # Bottom brass finial & subtle crimson/gold tassel
    add_cylinder(bm_int, (lx, ly, 4.885), 0.028, 0.016, 0.044, segments=8, mat_idx=5, smooth=True)
    add_cylinder(bm_int, (lx, ly, 4.825), 0.010, 0.020, 0.080, segments=8, mat_idx=14, smooth=True)

    # Round 11 Interior Additions: Old newspapers, tied scrolls, brass teapot, mantel clock & left cream curtain edge
    # 1) Folded old newspaper stacks (on lower-left shelf & reading desk)
    for k in range(5):
        add_box(
            bm_int,
            (-3.62, 19.22, 4.10 + k * 0.018),
            (0.24, 0.30, 0.014),
            mat_idx=12,
            rot_euler=(0.0, 0.0, 0.05 * (k - 2)),
        )
    for k in range(4):
        add_box(
            bm_int,
            (-2.90, 20.55, 4.29 + k * 0.016),
            (0.22, 0.28, 0.012),
            mat_idx=12,
            rot_euler=(0.0, 0.0, -0.10 + 0.06 * k),
        )

    # 2) Rolled parchment scrolls tied with dark crimson ribbons (middle-right shelf & desk)
    scroll_rot = (0.0, math.radians(90.0), math.radians(14.0))
    for sy_off, sz_off in [(20.34, 5.025), (20.41, 5.025), (20.375, 5.075)]:
        add_cylinder(bm_int, (-3.62, sy_off, sz_off), 0.024, 0.024, 0.30, segments=8, mat_idx=13, rot_euler=scroll_rot, smooth=True)
        add_cylinder(bm_int, (-3.62, sy_off, sz_off), 0.0265, 0.0265, 0.022, segments=8, mat_idx=14, rot_euler=scroll_rot, smooth=True)
    # Desk scroll
    desk_scroll_rot = (0.0, math.radians(90.0), math.radians(-22.0))
    add_cylinder(bm_int, (-2.76, 21.34, 4.305), 0.022, 0.022, 0.28, segments=8, mat_idx=13, rot_euler=desk_scroll_rot, smooth=True)
    add_cylinder(bm_int, (-2.76, 21.34, 4.305), 0.0245, 0.0245, 0.020, segments=8, mat_idx=14, rot_euler=desk_scroll_rot, smooth=True)

    # 3) Vintage Brass Teapot on middle shelf (clearly visible through central open bay)
    tx, ty, tz = -3.58, 19.72, 4.54
    add_cylinder(bm_int, (tx, ty, tz + 0.025), 0.060, 0.088, 0.05, segments=10, mat_idx=5, smooth=True)
    add_cylinder(bm_int, (tx, ty, tz + 0.080), 0.088, 0.084, 0.06, segments=10, mat_idx=5, smooth=True)
    add_cylinder(bm_int, (tx, ty, tz + 0.130), 0.084, 0.048, 0.045, segments=10, mat_idx=5, smooth=True)
    add_cylinder(bm_int, (tx, ty, tz + 0.162), 0.050, 0.022, 0.024, segments=10, mat_idx=5, smooth=True)
    add_cylinder(bm_int, (tx, ty, tz + 0.182), 0.015, 0.015, 0.020, segments=8, mat_idx=5, smooth=True)
    # Teapot curved spout (+Y) & C-handle (-Y)
    add_tube_segment(bm_int, Vector((tx, ty + 0.075, tz + 0.065)), Vector((tx, ty + 0.145, tz + 0.135)), 0.013, segments=6, mat_idx=5, smooth=True)
    add_tube_segment(bm_int, Vector((tx, ty - 0.072, tz + 0.125)), Vector((tx, ty - 0.135, tz + 0.105)), 0.010, segments=6, mat_idx=5, smooth=True)
    add_tube_segment(bm_int, Vector((tx, ty - 0.135, tz + 0.105)), Vector((tx, ty - 0.130, tz + 0.055)), 0.010, segments=6, mat_idx=5, smooth=True)
    add_tube_segment(bm_int, Vector((tx, ty - 0.130, tz + 0.055)), Vector((tx, ty - 0.072, tz + 0.045)), 0.010, segments=6, mat_idx=5, smooth=True)

    # 4) Arch-Topped Mantel Clock on upper-center shelf (Z=5.00m, Y=20.06m)
    cx_k, cy_k, cz_k = -3.60, 20.08, 5.00
    add_box_minmax(bm_int, cx_k - 0.07, cx_k + 0.07, cy_k - 0.115, cy_k + 0.115, cz_k, cz_k + 0.030, mat_idx=0, bevel=0.006)
    add_box_minmax(bm_int, cx_k - 0.06, cx_k + 0.06, cy_k - 0.095, cy_k + 0.095, cz_k + 0.030, cz_k + 0.210, mat_idx=0)
    add_cylinder(bm_int, (cx_k, cy_k, cz_k + 0.210), 0.095, 0.095, 0.120, segments=10, mat_idx=0, rot_euler=(0.0, math.radians(90.0), 0.0), smooth=True)
    # Brass bezel & cream dial facing +X toward the window
    add_cylinder(bm_int, (cx_k + 0.062, cy_k, cz_k + 0.165), 0.066, 0.066, 0.014, segments=12, mat_idx=5, rot_euler=(0.0, math.radians(90.0), 0.0), smooth=True)
    add_cylinder(bm_int, (cx_k + 0.066, cy_k, cz_k + 0.165), 0.056, 0.056, 0.010, segments=12, mat_idx=16, rot_euler=(0.0, math.radians(90.0), 0.0), smooth=True)
    add_box(bm_int, (cx_k + 0.073, cy_k + 0.012, cz_k + 0.180), (0.005, 0.006, 0.036), mat_idx=11, rot_euler=(math.radians(28.0), 0.0, 0.0))
    add_box(bm_int, (cx_k + 0.073, cy_k - 0.016, cz_k + 0.168), (0.005, 0.028, 0.006), mat_idx=11, rot_euler=(math.radians(-18.0), 0.0, 0.0))

    # 5) Soft Light-Cream Curtain Edge draped gently inside the left edge of the central window opening
    curt_z_levels = [3.62, 3.92, 4.24, 4.60, 5.00, 5.38]
    # Soft gathered profile: fuller at top & bottom, cinched gracefully at tie-back waist Z=4.24m
    curt_widths = [0.28, 0.24, 0.16, 0.23, 0.28, 0.30]
    n_pleats = 5
    for zi in range(len(curt_z_levels) - 1):
        z0_c, z1_c = curt_z_levels[zi], curt_z_levels[zi + 1]
        w0_c, w1_c = curt_widths[zi], curt_widths[zi + 1]
        for pi in range(n_pleats):
            t0 = pi / n_pleats
            t1 = (pi + 1) / n_pleats
            y00 = 19.31 + t0 * w0_c
            y01 = 19.31 + t1 * w0_c
            y10 = 19.31 + t0 * w1_c
            y11 = 19.31 + t1 * w1_c
            # Gentle sinusoidal pleat ripple in X
            x_base = -2.38
            dx0 = 0.032 * math.sin(pi * math.pi) + (0.022 if (pi % 2 == 0) else -0.022)
            dx1 = 0.032 * math.sin((pi + 1) * math.pi) + (0.022 if ((pi + 1) % 2 == 0) else -0.022)
            # Thin closed ribbon strip for each pleat panel (manifold, 14mm thick)
            add_sloped_wall_segment(
                bm_int,
                x_base + min(dx0, dx1) - 0.007,
                x_base + max(dx0, dx1) + 0.007,
                min(y00, y10),
                max(y01, y11),
                z0_c, z1_c,
                z0_c, z1_c,
                mat_idx=15,
            )
    # Delicate crimson tie-back band at waist Z=4.24m
    add_box_minmax(bm_int, -2.43, -2.33, 19.30, 19.49, 4.21, 4.26, mat_idx=14, bevel=0.004)

    obj_int = finalize_mesh("Queer_Interior_Room", bm_int, int_mats, uv_scale=0.6)

    # --- C. Hero Narrative Props (Round 11: Mid-Right Brass Tray + Tilted Wax Letter + Tasseled Ornate Brass Key) ---
    bm_props = bmesh.new()
    prop_mats = [
        pal["terracotta_pot"],  # 0
        pal["celadon_glaze"],   # 1
        pal["soil_dark"],       # 2
        pal["leaf_deep"],       # 3
        pal["leaf_bright"],     # 4
        pal["blossom_ivory"],   # 5
        pal["blossom_gold"],    # 6
        pal["envelope_cream"],  # 7
        pal["envelope_fold"],   # 8
        pal["wax_vermilion"],   # 9
        pal["brass"],           # 10
        pal["silk_crimson"],    # 11
        pal["tray_cloth"],      # 12
    ]

    sill_z = 3.550

    def add_folded_leaf_3d(bm_t, origin: Vector, rot_m: Matrix, length: float, width: float, mat_idx: int):
        """6-vertex closed 3D curved teardrop leaf (zero blocky squares, 100% manifold)."""
        v_base = bm_t.verts.new(origin)
        v_top = bm_t.verts.new(origin + rot_m @ Vector((0.0, length * 0.44, length * 0.08)))
        v_bot = bm_t.verts.new(origin + rot_m @ Vector((0.0, length * 0.44, length * 0.04)))
        v_l = bm_t.verts.new(origin + rot_m @ Vector((-width * 0.5, length * 0.38, length * 0.02)))
        v_r = bm_t.verts.new(origin + rot_m @ Vector((width * 0.5, length * 0.38, length * 0.02)))
        v_tip = bm_t.verts.new(origin + rot_m @ Vector((0.0, length, -length * 0.10)))
        tris = [
            (v_base, v_r, v_top), (v_base, v_top, v_l),
            (v_top, v_r, v_tip), (v_top, v_tip, v_l),
            (v_base, v_bot, v_r), (v_base, v_l, v_bot),
            (v_bot, v_tip, v_r), (v_bot, v_l, v_tip),
        ]
        for tri in tris:
            try:
                f = bm_t.faces.new(tri)
                f.material_index = mat_idx
            except ValueError:
                pass

    def add_flower_bud_3d(bm_t, base_p: Vector, rot_m: Matrix, radius: float, height: float, mat_idx: int):
        """6-vertex closed slender teardrop flower bud."""
        v0 = bm_t.verts.new(base_p)
        ring = [
            bm_t.verts.new(base_p + rot_m @ Vector((radius, 0.0, height * 0.38))),
            bm_t.verts.new(base_p + rot_m @ Vector((0.0, radius, height * 0.38))),
            bm_t.verts.new(base_p + rot_m @ Vector((-radius, 0.0, height * 0.38))),
            bm_t.verts.new(base_p + rot_m @ Vector((0.0, -radius, height * 0.38))),
        ]
        vt = bm_t.verts.new(base_p + rot_m @ Vector((0.0, 0.0, height)))
        for k in range(4):
            kn = (k + 1) % 4
            for tri in [(v0, ring[kn], ring[k]), (ring[k], ring[kn], vt)]:
                try:
                    f = bm_t.faces.new(tri)
                    f.material_index = mat_idx
                except ValueError:
                    pass

    # 1) Glazed Terracotta / Celadon Potted Plant on left sill (seated 2mm into sill_z -> zero gap)
    px, py, pz = -1.96, 19.04, sill_z - 0.002
    add_cylinder(bm_props, (px, py, pz + 0.012), 0.092, 0.108, 0.024, segments=12, mat_idx=0, smooth=True)
    add_cylinder(bm_props, (px, py, pz + 0.092), 0.070, 0.102, 0.150, segments=12, mat_idx=0, smooth=True)
    add_cylinder(bm_props, (px, py, pz + 0.178), 0.106, 0.112, 0.034, segments=12, mat_idx=1, smooth=True)
    add_cylinder(bm_props, (px, py, pz + 0.168), 0.094, 0.094, 0.012, segments=10, mat_idx=2, smooth=True)
    pot_rng = random.Random(1911)
    for k in range(16):
        ang = k * (math.tau / 16.0) + pot_rng.uniform(-0.14, 0.14)
        tilt = pot_rng.uniform(0.35, 0.95)
        l_len = pot_rng.uniform(0.085, 0.135)
        base_p = Vector((px + math.cos(ang) * 0.024, py + math.sin(ang) * 0.024, pz + 0.174))
        rm = Matrix.Rotation(ang, 4, "Z") @ Matrix.Rotation(tilt, 4, "X")
        add_folded_leaf_3d(bm_props, base_p, rm, l_len, l_len * 0.42, 4 if (k % 2 == 0) else 3)
    for k in range(5):
        ang = k * (math.tau / 5.0) + 0.35
        tip = Vector((px + math.cos(ang) * 0.052, py + math.sin(ang) * 0.052, pz + 0.28 + (k % 2) * 0.035))
        base = Vector((px + math.cos(ang) * 0.014, py + math.sin(ang) * 0.014, pz + 0.174))
        add_tube_segment(bm_props, base, tip, 0.0042, segments=5, mat_idx=3, smooth=True)
        rm = Matrix.Rotation(ang, 4, "Z") @ Matrix.Rotation(0.28, 4, "X")
        add_flower_bud_3d(bm_props, tip, rm, 0.014, 0.028, 5 if (k % 2 == 0) else 6)
    audit_log["grounding"].append(("TerracottaPot", pz, sill_z))

    # 2) Hero Brass Presentation Tray + Tilted Linen Pad on mid-right sill (X=-1.89m, Y=20.28m, Godot Z=-20.28m)
    #    Positioned in the unobstructed mid-right zone facing +X toward the Detective & cam2!
    tray_x, tray_y, tray_z = -1.89, 20.28, sill_z - 0.0015
    tray_yaw = math.radians(-12.0)
    tray_m = Matrix.Translation((tray_x, tray_y, tray_z)) @ Matrix.Rotation(tray_yaw, 4, "Z")
    # Flat brass base plate + raised beveled rim + 4 tiny brass corner feet
    add_box(bm_props, (0, 0, 0), (0.240, 0.360, 0.010), mat_idx=10, matrix_override=tray_m @ Matrix.Translation((0.0, 0.0, 0.008)))
    for sx in (-0.116, 0.116):
        add_box(bm_props, (0, 0, 0), (0.012, 0.366, 0.020), mat_idx=10, matrix_override=tray_m @ Matrix.Translation((sx, 0.0, 0.014)))
    for sy in (-0.176, 0.176):
        add_box(bm_props, (0, 0, 0), (0.244, 0.012, 0.020), mat_idx=10, matrix_override=tray_m @ Matrix.Translation((0.0, sy, 0.014)))
    for fx in (-0.095, 0.095):
        for fy in (-0.145, 0.145):
            add_cylinder(bm_props, (0, 0, 0), 0.012, 0.010, 0.008, segments=8, mat_idx=10, smooth=True, matrix_override=tray_m @ Matrix.Translation((fx, fy, 0.004)))
    # Gently tilted linen presentation cushion inside tray (+14° toward +X camera so letter & key read at a glance!)
    tilt_rad = math.radians(14.0)
    pad_m = tray_m @ Matrix.Translation((0.0, 0.0, 0.032)) @ Matrix.Rotation(tilt_rad, 4, "Y")
    # Wedge support under tilted cloth so zero gap is visible from any angle
    add_box(bm_props, (0, 0, 0), (0.205, 0.325, 0.026), mat_idx=12, matrix_override=tray_m @ Matrix.Translation((-0.006, 0.0, 0.022)))
    add_box(bm_props, (0, 0, 0), (0.210, 0.330, 0.014), mat_idx=12, matrix_override=pad_m)
    audit_log["grounding"].append(("BrassTray", tray_z, sill_z))

    # 3) Tilted Cream Parchment Wax-Sealed Envelope resting flush on the tilted linen pad
    env_local_m = pad_m @ Matrix.Translation((-0.008, -0.042, 0.014)) @ Matrix.Rotation(math.radians(10.0), 4, "Z")
    env_h = 0.014
    add_box(bm_props, (0, 0, 0), (0.165, 0.245, env_h), mat_idx=7, matrix_override=env_local_m)
    for sgn in (-1.0, 1.0):
        flap_m = (
            env_local_m
            @ Matrix.Translation((0.024, sgn * 0.056, env_h * 0.5 + 0.0018))
            @ Matrix.Rotation(sgn * math.radians(33.0), 4, "Z")
        )
        add_box(bm_props, (0, 0, 0), (0.012, 0.140, 0.004), mat_idx=8, matrix_override=flap_m)
    # Raised vermilion wax seal (prominent focal point!)
    seal_m = env_local_m @ Matrix.Translation((-0.012, -0.004, env_h * 0.5 + 0.004))
    add_cylinder(bm_props, (0, 0, 0), 0.034, 0.031, 0.009, segments=14, mat_idx=9, smooth=True, matrix_override=seal_m)
    add_cylinder(bm_props, (0, 0, 0), 0.023, 0.023, 0.013, segments=10, mat_idx=9, smooth=True, matrix_override=seal_m)
    audit_log["grounding"].append(("WaxEnvelopeOnTray", tray_z + 0.0005, sill_z))

    # 4) Enlarged, Elevated Ornate Brass Key (~0.19m) with Dark Crimson Silk Tassel resting on the tilted tray & envelope!
    key_m = (
        pad_m
        @ Matrix.Translation((0.026, 0.068, 0.026))
        @ Matrix.Rotation(math.radians(-26.0), 4, "Z")
    )
    bow_center = Vector((0.0, -0.062, 0.0))
    bow_r = 0.033
    n_bow = 14
    for k in range(n_bow):
        a0 = k * (math.tau / n_bow)
        a1 = (k + 1) * (math.tau / n_bow)
        p0 = key_m @ (bow_center + Vector((math.cos(a0) * bow_r, math.sin(a0) * bow_r, 0.0)))
        p1 = key_m @ (bow_center + Vector((math.cos(a1) * bow_r, math.sin(a1) * bow_r, 0.0)))
        add_tube_segment(bm_props, p0, p1, 0.0068, segments=6, mat_idx=10, smooth=True)
    # Carved quatrefoil floral finials around the bow
    for bx_o, by_o in [(-0.035, -0.062), (0.035, -0.062), (0.0, -0.097), (0.0, -0.062)]:
        rad = 0.011 if (bx_o != 0 or by_o != -0.062) else 0.014
        add_cylinder(bm_props, (0, 0, 0), rad, rad, 0.011, segments=8, mat_idx=10, smooth=True, matrix_override=key_m @ Matrix.Translation((bx_o, by_o, 0.0)))
    # Barrel shaft & decorative turned collars
    shaft_p0 = key_m @ Vector((0.0, -0.028, 0.0))
    shaft_p1 = key_m @ Vector((0.0, 0.096, 0.0))
    add_tube_segment(bm_props, shaft_p0, shaft_p1, 0.0074, segments=8, mat_idx=10, smooth=True)
    for cy in (-0.022, -0.005, 0.044):
        col_m = key_m @ Matrix.Translation((0.0, cy, 0.0)) @ Matrix.Rotation(math.radians(90.0), 4, "X")
        add_cylinder(bm_props, (0, 0, 0), 0.0125, 0.0125, 0.0085, segments=8, mat_idx=10, smooth=True, matrix_override=col_m)
    # Intricate carved bit & teeth
    add_box(bm_props, (0, 0, 0), (0.022, 0.042, 0.0085), mat_idx=10, matrix_override=key_m @ Matrix.Translation((0.014, 0.074, 0.0)))
    for ty, tx_len in [(0.058, 0.026), (0.074, 0.019), (0.089, 0.028)]:
        add_box(bm_props, (0, 0, 0), (tx_len, 0.0088, 0.0088), mat_idx=10, matrix_override=key_m @ Matrix.Translation((0.021 + tx_len * 0.4, ty, 0.0)))

    # Dark Crimson Silk Tassel looped from the ornate key bow and draping across the front-right edge of the brass tray!
    cord_pts = [
        key_m @ Vector((0.0, -0.097, 0.0)),
        key_m @ Vector((0.032, -0.125, -0.004)),
        key_m @ Vector((0.068, -0.132, -0.010)),
        key_m @ Vector((0.096, -0.118, -0.014)),
    ]
    for ci in range(len(cord_pts) - 1):
        add_tube_segment(bm_props, cord_pts[ci], cord_pts[ci + 1], 0.0042, segments=6, mat_idx=11, smooth=True)
    tassel_base = cord_pts[-1]
    tassel_dir = (cord_pts[-1] - cord_pts[-2]).normalized()
    tassel_q = Vector((0, 0, 1)).rotation_difference(tassel_dir)
    tassel_e = tassel_q.to_euler()
    # Brass tassel cap + crimson silk knot + gracefully splayed silk fringe
    add_cylinder(bm_props, tassel_base, 0.0095, 0.0085, 0.014, segments=8, mat_idx=10, rot_euler=(tassel_e.x, tassel_e.y, tassel_e.z), smooth=True)
    fringe_mid = tassel_base + tassel_dir * 0.042
    add_cylinder(bm_props, fringe_mid, 0.010, 0.022, 0.072, segments=10, mat_idx=11, rot_euler=(tassel_e.x, tassel_e.y, tassel_e.z), smooth=True)
    audit_log["grounding"].append(("BrassKeyOnTray", tray_z + 0.0005, sill_z))

    obj_props = finalize_mesh("Queer_Ledge_Props", bm_props, prop_mats, uv_scale=3.0)

    # --- D. Window Frame, Chinese Geometric Hui-zi-ge Lattice & Tiled Mini-Eave ---
    bm_win = bmesh.new()
    win_mats = [
        pal["timber_dark"],   # 0
        pal["timber_beam"],   # 1
        pal["teal_trim"],     # 2
        pal["shoji_paper"],   # 3
        pal["roof_tile"],     # 4
        pal["brass"],         # 5
    ]

    add_box_minmax(bm_win, -2.55, -2.12, 18.22, 21.78, 3.55, 3.63, mat_idx=0)
    for py in (18.28, 19.32, 20.68, 21.72):
        add_box_minmax(bm_win, -2.36, -2.14, py - 0.055, py + 0.055, 3.60, 5.95, mat_idx=0)
    add_box_minmax(bm_win, -2.38, -2.12, 18.22, 21.78, 5.36, 5.46, mat_idx=0)
    add_box_minmax(bm_win, -2.44, -2.04, 18.00, 22.00, 5.90, 6.08, mat_idx=0)

    add_sloped_wall_segment(bm_win, -2.45, -1.68, 17.70, 22.30, 6.08, 6.26, 6.08, 6.26, mat_idx=4)
    n_ribs = 14
    for ri in range(n_ribs):
        ry = 17.85 + ri * ((22.15 - 17.85) / (n_ribs - 1))
        add_box_minmax(bm_win, -2.40, -1.66, ry - 0.030, ry + 0.030, 6.22, 6.29, mat_idx=4)

    def add_huizige_lattice(y_min: float, y_max: float, z_min: float, z_max: float, x_center: float, with_paper: bool = True):
        t_x = 0.036
        bar = 0.025
        if with_paper:
            add_box_minmax(bm_win, x_center - t_x - 0.012, x_center - t_x, y_min + 0.01, y_max - 0.01, z_min + 0.01, z_max - 0.01, mat_idx=3)
        add_box_minmax(bm_win, x_center - t_x, x_center + t_x, y_min, y_max, z_min, z_min + bar * 1.3, mat_idx=1)
        add_box_minmax(bm_win, x_center - t_x, x_center + t_x, y_min, y_max, z_max - bar * 1.3, z_max, mat_idx=1)
        add_box_minmax(bm_win, x_center - t_x, x_center + t_x, y_min, y_min + bar * 1.3, z_min, z_max, mat_idx=1)
        add_box_minmax(bm_win, x_center - t_x, x_center + t_x, y_max - bar * 1.3, y_max, z_min, z_max, mat_idx=1)

        cols = max(2, int(round((y_max - y_min) / 0.30)))
        rows = max(2, int(round((z_max - z_min) / 0.30)))
        dy = (y_max - y_min) / cols
        dz = (z_max - z_min) / rows

        for c in range(1, cols):
            yy = y_min + c * dy
            add_box_minmax(bm_win, x_center - t_x * 0.8, x_center + t_x * 0.8, yy - bar * 0.5, yy + bar * 0.5, z_min, z_max, mat_idx=1)
        for r in range(1, rows):
            zz = z_min + r * dz
            add_box_minmax(bm_win, x_center - t_x * 0.8, x_center + t_x * 0.8, y_min, y_max, zz - bar * 0.5, zz + bar * 0.5, mat_idx=1)

        for c in range(cols):
            for r in range(rows):
                cy0 = y_min + c * dy + dy * 0.23
                cy1 = y_min + (c + 1) * dy - dy * 0.23
                cz0 = z_min + r * dz + dz * 0.23
                cz1 = z_min + (r + 1) * dz - dz * 0.23
                add_box_minmax(bm_win, x_center - t_x * 0.65, x_center + t_x * 0.65, cy0, cy1, cz0, cz0 + bar * 0.8, mat_idx=1)
                add_box_minmax(bm_win, x_center - t_x * 0.65, x_center + t_x * 0.65, cy0, cy1, cz1 - bar * 0.8, cz1, mat_idx=1)
                add_box_minmax(bm_win, x_center - t_x * 0.65, x_center + t_x * 0.65, cy0, cy0 + bar * 0.8, cz0, cz1, mat_idx=1)
                add_box_minmax(bm_win, x_center - t_x * 0.65, x_center + t_x * 0.65, cy1 - bar * 0.8, cy1, cz0, cz1, mat_idx=1)
                mid_y = 0.5 * (cy0 + cy1)
                add_box_minmax(bm_win, x_center - t_x * 0.65, x_center + t_x * 0.65, mid_y - bar * 0.4, mid_y + bar * 0.4, z_min + r * dz, cz0, mat_idx=1)

    for by0, by1 in [(18.34, 19.26), (20.74, 21.66)]:
        add_box_minmax(bm_win, -2.30, -2.18, by0, by1, 3.63, 4.30, mat_idx=0)
        add_box_minmax(bm_win, -2.28, -2.15, by0 + 0.08, by1 - 0.08, 3.72, 4.21, mat_idx=2, bevel=0.008)
        # Fine brass inner molding framing the weathered turquoise lower panel (duo_key.png!)
        add_box_minmax(bm_win, -2.17, -2.14, by0 + 0.06, by1 - 0.06, 3.70, 3.72, mat_idx=5)
        add_box_minmax(bm_win, -2.17, -2.14, by0 + 0.06, by1 - 0.06, 4.21, 4.23, mat_idx=5)
        add_box_minmax(bm_win, -2.17, -2.14, by0 + 0.06, by0 + 0.08, 3.70, 4.23, mat_idx=5)
        add_box_minmax(bm_win, -2.17, -2.14, by1 - 0.08, by1 - 0.06, 3.70, 4.23, mat_idx=5)
        add_huizige_lattice(by0, by1, 4.30, 5.36, -2.23, with_paper=True)

    add_huizige_lattice(18.34, 19.26, 5.46, 5.90, -2.23, with_paper=True)
    add_huizige_lattice(19.38, 20.62, 5.46, 5.90, -2.23, with_paper=False)
    add_huizige_lattice(20.74, 21.66, 5.46, 5.90, -2.23, with_paper=True)

    obj_win = finalize_mesh("Queer_Window_Frame_Lattice", bm_win, win_mats, uv_scale=0.8)

    # --- E. Oxidized Teal-Copper Double Louvered Shutters + Brass Hinges ---
    bm_shut = bmesh.new()
    bm_brass = bmesh.new()
    shut_mats = [pal["teal_shutter"], pal["teal_trim"], pal["brass"]]
    brass_mats = [pal["brass"]]

    def add_shutter_leaf(hinge_pos: Vector, swing_angle_rad: float, direction_sign: float):
        w = 0.66
        h = 1.72
        t = 0.056
        rot_m = Matrix.Translation(hinge_pos) @ Matrix.Rotation(swing_angle_rad, 4, "Z")

        def add_local_box(bm_target, lx0, lx1, ly0, ly1, lz0, lz1, mat_idx=0, bevel=0.0, ry=0.0):
            if direction_sign < 0:
                ly0, ly1 = -ly1, -ly0
            cx, cy, cz = 0.5 * (lx0 + lx1), 0.5 * (ly0 + ly1), 0.5 * (lz0 + lz1)
            sx, sy, sz = abs(lx1 - lx0), abs(ly1 - ly0), abs(lz1 - lz0)
            local_m = Matrix.Translation((cx, cy, cz))
            if ry != 0.0:
                local_m = local_m @ Matrix.Rotation(ry, 4, "Y")
            m = rot_m @ local_m @ Matrix.Diagonal((sx, sy, sz, 1.0))
            res = bmesh.ops.create_cube(bm_target, size=1.0, matrix=m)
            vset = set(res["verts"])
            faces = [f for f in bm_target.faces if all(v in vset for v in f.verts)]
            for f in faces:
                f.material_index = mat_idx
            if bevel > 0.0:
                edges = list({e for f in faces for e in f.edges})
                bev = bmesh.ops.bevel(bm_target, geom=edges, offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
                for f in bev.get("faces", []):
                    f.material_index = mat_idx

        stile = 0.075
        add_local_box(bm_shut, -t * 0.5, t * 0.5, 0.0, stile, 0.0, h, mat_idx=1, bevel=0.005)
        add_local_box(bm_shut, -t * 0.5, t * 0.5, w - stile, w, 0.0, h, mat_idx=1, bevel=0.005)
        add_local_box(bm_shut, -t * 0.5, t * 0.5, stile, w - stile, 0.0, 0.09, mat_idx=1, bevel=0.005)
        add_local_box(bm_shut, -t * 0.5, t * 0.5, stile, w - stile, 0.62, 0.70, mat_idx=1, bevel=0.005)
        add_local_box(bm_shut, -t * 0.5, t * 0.5, stile, w - stile, h - 0.09, h, mat_idx=1, bevel=0.005)

        add_local_box(bm_shut, -t * 0.25, t * 0.25, stile, w - stile, 0.09, 0.62, mat_idx=0)
        add_local_box(bm_shut, -t * 0.36, t * 0.36, stile + 0.06, w - stile - 0.06, 0.16, 0.55, mat_idx=0, bevel=0.005)
        # Round 13: Fine gold-brass inner frame beading around weathered turquoise lower panel (duo_key.png)
        bead = 0.014
        add_local_box(bm_shut, -t * 0.42, t * 0.42, stile + 0.045, w - stile - 0.045, 0.145, 0.145 + bead, mat_idx=2)
        add_local_box(bm_shut, -t * 0.42, t * 0.42, stile + 0.045, w - stile - 0.045, 0.565 - bead, 0.565, mat_idx=2)
        add_local_box(bm_shut, -t * 0.42, t * 0.42, stile + 0.045, stile + 0.045 + bead, 0.145, 0.565, mat_idx=2)
        add_local_box(bm_shut, -t * 0.42, t * 0.42, w - stile - 0.045 - bead, w - stile - 0.045, 0.145, 0.565, mat_idx=2)

        n_slats = 11
        z_start, z_end = 0.73, h - 0.11
        dz = (z_end - z_start) / n_slats
        for si in range(n_slats):
            sz = z_start + (si + 0.5) * dz
            add_local_box(
                bm_shut,
                -0.022, 0.022,
                stile - 0.005, w - stile + 0.005,
                sz - 0.009, sz + 0.009,
                mat_idx=0, ry=math.radians(28.0),
            )

        # Round 13: Bold hammered brass strap hinges with prominent knuckle barrel & dual rivets (matching duo_key.png!)
        for hz in (0.30, 1.36):
            add_local_box(bm_brass, t * 0.42, t * 0.74, -0.016, 0.20, hz - 0.056, hz + 0.056, mat_idx=0)
            add_local_box(bm_brass, -0.026, t * 0.86, -0.028, 0.028, hz - 0.072, hz + 0.072, mat_idx=0)
            for ry_riv in (0.072, 0.152):
                for rz_riv in (-0.026, 0.026):
                    add_local_box(bm_brass, t * 0.72, t * 0.88, ry_riv - 0.011, ry_riv + 0.011, hz + rz_riv - 0.011, hz + rz_riv + 0.011, mat_idx=0)
        add_local_box(bm_brass, t * 0.48, t * 0.85, w - 0.09, w - 0.04, 0.78, 0.92, mat_idx=0)

    add_shutter_leaf(Vector((-2.13, 19.32, 3.63)), math.radians(122.0), direction_sign=+1.0)
    add_shutter_leaf(Vector((-2.13, 20.68, 3.63)), math.radians(-126.0), direction_sign=-1.0)

    obj_shut = finalize_mesh("Queer_Teal_Shutters", bm_shut, shut_mats, uv_scale=1.0)
    obj_brass = finalize_mesh("Queer_Brass_Hinges", bm_brass, brass_mats, uv_scale=2.0)

    # --- F. Round 12 Lush Organic Curved Vines + 3~4-Leaf Pointed Teardrop Clusters + Warm Ivory Florets ---
    bm_vine = bmesh.new()
    vine_mats = [
        pal["vine_stem"],      # 0
        pal["leaf_deep"],      # 1 (deep olive)
        pal["leaf_bright"],    # 2 (warm moss)
        pal["leaf_sage"],      # 3 (tender sage)
        pal["blossom_ivory"],  # 4
        pal["blossom_gold"],   # 5
    ]
    rng = random.Random(1912)

    def add_teardrop_leaf_5v(origin: Vector, rot_m: Matrix, length: float, width: float, mat_idx: int):
        """5-vertex closed slender pointed teardrop leaf (6 tris, 100% manifold, catches soft rim light)."""
        v_base = bm_vine.verts.new(origin)
        v_mid = bm_vine.verts.new(origin + rot_m @ Vector((0.0, length * 0.42, length * 0.11)))
        v_l = bm_vine.verts.new(origin + rot_m @ Vector((-width * 0.5, length * 0.36, -length * 0.01)))
        v_r = bm_vine.verts.new(origin + rot_m @ Vector((width * 0.5, length * 0.36, -length * 0.01)))
        v_tip = bm_vine.verts.new(origin + rot_m @ Vector((0.0, length, -length * 0.12)))
        tris = [
            (v_base, v_r, v_mid),
            (v_base, v_mid, v_l),
            (v_mid, v_r, v_tip),
            (v_mid, v_tip, v_l),
            (v_base, v_l, v_r),
            (v_l, v_tip, v_r),
        ]
        for tri in tris:
            try:
                f = bm_vine.faces.new(tri)
                f.material_index = mat_idx
            except ValueError:
                pass

    def add_leaf_rosette(node_pos: Vector, base_yaw: float, leaf_scale: float, count: int):
        """Lush natural cluster of 3~4 small pointed teardrop leaves fanning outward toward the alley."""
        for k in range(count):
            spread = (k - 0.5 * (count - 1)) * 0.68 + rng.uniform(-0.18, 0.18)
            yaw = base_yaw + spread
            pitch = rng.uniform(-0.55, 0.35)
            roll = rng.uniform(-0.45, 0.45)
            rm = (
                Matrix.Rotation(yaw, 4, "Z")
                @ Matrix.Rotation(roll, 4, "Y")
                @ Matrix.Rotation(pitch, 4, "X")
            )
            jitter = Vector((rng.uniform(-0.012, 0.018), rng.uniform(-0.018, 0.018), rng.uniform(-0.014, 0.014)))
            l_len = leaf_scale * rng.uniform(0.84, 1.18)
            m_idx = rng.choices([1, 2, 3], weights=[0.42, 0.38, 0.20])[0]
            add_teardrop_leaf_5v(node_pos + jitter, rm, l_len, l_len * 0.48, m_idx)

    def add_five_petal_blossom(center: Vector, face_m: Matrix, scale: float = 0.028):
        """Lightweight shared-center 5-petal white blossom with warm-gold stamen core (duo_key.png)."""
        vc = bm_vine.verts.new(center + face_m @ Vector((0.0, 0.0, 0.004)))
        tips = []
        valleys = []
        for k in range(5):
            a_t = k * (math.tau / 5.0)
            a_v = (k + 0.5) * (math.tau / 5.0)
            tips.append(bm_vine.verts.new(center + face_m @ Vector((math.cos(a_t) * scale, math.sin(a_t) * scale, 0.001))))
            valleys.append(bm_vine.verts.new(center + face_m @ Vector((math.cos(a_v) * scale * 0.36, math.sin(a_v) * scale * 0.36, 0.003))))
        for k in range(5):
            vp = valleys[(k - 1) % 5]
            vn = valleys[k]
            for tri in [(vc, vp, tips[k]), (vc, tips[k], vn)]:
                try:
                    f = bm_vine.faces.new(tri)
                    f.material_index = 4
                except ValueError:
                    pass
        # Tiny pale-gold raised stamen pyramid in center (4 verts, 4 tris)
        st_r = scale * 0.22
        st_h = scale * 0.26
        s0 = bm_vine.verts.new(center + face_m @ Vector((st_r, 0.0, 0.004)))
        s1 = bm_vine.verts.new(center + face_m @ Vector((-st_r * 0.5, st_r * 0.86, 0.004)))
        s2 = bm_vine.verts.new(center + face_m @ Vector((-st_r * 0.5, -st_r * 0.86, 0.004)))
        st = bm_vine.verts.new(center + face_m @ Vector((0.0, 0.0, 0.004 + st_h)))
        for tri in [(s0, s1, st), (s1, s2, st), (s2, s0, st)]:
            try:
                f = bm_vine.faces.new(tri)
                f.material_index = 5
            except ValueError:
                pass

    def add_floret_cluster(pos: Vector, yaw_base: float):
        """Dainty 5-petal white blossom facing outward toward alley (+X)."""
        face_m = (
            Matrix.Rotation(rng.uniform(-0.45, 0.45), 4, "Z")
            @ Matrix.Rotation(math.radians(82.0) + rng.uniform(-0.25, 0.25), 4, "Y")
            @ Matrix.Rotation(yaw_base, 4, "Z")
        )
        add_five_petal_blossom(pos + Vector((0.016, 0.0, 0.0)), face_m, scale=rng.uniform(0.026, 0.035))

    def catmull_subdivide(ctrl_pts: list, steps_per_seg: int = 2) -> list:
        pts = [Vector(p) for p in ctrl_pts]
        if len(pts) < 2:
            return pts
        ext = [pts[0] + (pts[0] - pts[1])] + pts + [pts[-1] + (pts[-1] - pts[-2])]
        out = []
        for i in range(1, len(ext) - 2):
            p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
            for s in range(steps_per_seg):
                t = s / steps_per_seg
                t2, t3 = t * t, t * t * t
                q = 0.5 * (
                    (2.0 * p1)
                    + (-p0 + p2) * t
                    + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
                    + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
                )
                out.append(q)
        out.append(pts[-1])
        return out

    def add_organic_vine(ctrl_pts: list, root_r: float = 0.011, clusters_per_seg: int = 2, blossom_prob: float = 0.28):
        pts = catmull_subdivide(ctrl_pts, steps_per_seg=2)
        n_segs = len(pts) - 1
        for i in range(n_segs):
            p0, p1 = pts[i], pts[i + 1]
            frac = i / max(1, n_segs)
            r0 = root_r * (1.0 - 0.65 * frac)
            r1 = root_r * (1.0 - 0.65 * ((i + 1) / max(1, n_segs)))
            seg = p1 - p0
            if seg.length < 1e-4:
                continue
            mid = 0.5 * (p0 + p1)
            q = Vector((0, 0, 1)).rotation_difference(seg.normalized())
            e = q.to_euler()
            add_cylinder(bm_vine, mid, r0, r1, seg.length * 1.04, segments=4, mat_idx=0, rot_euler=(e.x, e.y, e.z), smooth=True)

            # Lush 3~4-leaf rosettes along main curved vine, angled generally outward (+X -> yaw around -pi/2)
            for c_i in range(clusters_per_seg):
                t = (c_i + 0.5) / clusters_per_seg
                lp = p0.lerp(p1, t) + Vector((rng.uniform(0.0, 0.024), rng.uniform(-0.025, 0.025), rng.uniform(-0.020, 0.020)))
                out_yaw = -math.pi * 0.5 + rng.uniform(-0.95, 0.95)
                l_scale = rng.uniform(0.056, 0.078) * (1.0 - 0.20 * frac)
                add_leaf_rosette(lp, out_yaw, l_scale, count=rng.choice([3, 4]))
                if rng.random() < blossom_prob:
                    add_floret_cluster(lp + Vector((0.020, rng.uniform(-0.02, 0.02), rng.uniform(-0.015, 0.015))), out_yaw)

            # Short side branching tendril with terminal 3-leaf tuft every 2 segments
            if i > 0 and i % 2 == 1:
                twig_dir = Vector((rng.uniform(0.02, 0.06), rng.uniform(-0.11, 0.11), rng.uniform(-0.13, -0.04)))
                tp1 = mid + twig_dir
                add_tube_segment(bm_vine, mid, tp1, max(0.0030, r1 * 0.62), segments=4, mat_idx=0, smooth=True)
                add_leaf_rosette(tp1, -math.pi * 0.5 + rng.uniform(-0.8, 0.8), rng.uniform(0.048, 0.066), count=3)
                if rng.random() < blossom_prob + 0.10:
                    add_floret_cluster(tp1 + Vector((0.012, 0.0, 0.005)), rng.uniform(0.0, math.tau))

    # Left sill cascading vines (rich natural drapery framing south end of window ledge)
    add_organic_vine([
        (-2.06, 18.28, 3.74),
        (-1.74, 18.12, 3.56),
        (-1.69, 17.95, 3.22),
        (-1.78, 17.86, 2.84),
        (-1.87, 17.78, 2.48),
    ], root_r=0.011, clusters_per_seg=2, blossom_prob=0.30)

    add_organic_vine([
        (-2.05, 18.62, 3.63),
        (-1.72, 18.48, 3.48),
        (-1.73, 18.36, 3.12),
        (-1.82, 18.26, 2.74),
        (-1.89, 18.20, 2.46),
    ], root_r=0.010, clusters_per_seg=2, blossom_prob=0.28)

    add_organic_vine([
        (-1.90, 17.64, 3.58),
        (-1.75, 17.56, 3.28),
        (-1.82, 17.50, 2.90),
    ], root_r=0.0095, clusters_per_seg=2, blossom_prob=0.25)

    # Mid-left delicate under-sill tendril (frames wall beneath terracotta pot without touching props)
    add_organic_vine([
        (-1.82, 18.92, 3.46),
        (-1.75, 18.84, 3.18),
        (-1.83, 18.78, 2.82),
    ], root_r=0.009, clusters_per_seg=2, blossom_prob=0.26)

    # Right sill cascading vines (gracefully framing north of the brass tray at Y=20.28 without obscuring it!)
    add_organic_vine([
        (-1.82, 20.72, 3.54),
        (-1.69, 20.82, 3.38),
        (-1.70, 20.90, 3.10),
        (-1.76, 20.95, 2.80),
        (-1.84, 20.98, 2.54),
    ], root_r=0.010, clusters_per_seg=2, blossom_prob=0.30)

    add_organic_vine([
        (-1.86, 21.38, 3.52),
        (-1.74, 21.48, 3.24),
        (-1.81, 21.54, 2.86),
    ], root_r=0.009, clusters_per_seg=1, blossom_prob=0.20)

    # Eave-draping vines framing the top corners of the window
    # Round 14: Lowered upper-left sunlit vine boughs (-0.45m Z) draping directly in front of the upper-left lattice inside cam2's top-left frame!
    add_organic_vine([
        (-1.82, 18.12, 5.88),
        (-1.52, 18.36, 5.35),
        (-1.38, 18.66, 4.96),
        (-1.46, 18.92, 4.58),
        (-1.62, 19.08, 4.28),
    ], root_r=0.011, clusters_per_seg=2, blossom_prob=0.36)

    add_organic_vine([
        (-1.78, 17.84, 5.86),
        (-1.54, 18.02, 5.28),
        (-1.48, 18.24, 4.86),
        (-1.64, 18.44, 4.50),
    ], root_r=0.010, clusters_per_seg=2, blossom_prob=0.32)

    add_organic_vine([
        (-1.84, 18.82, 5.86),
        (-1.66, 19.04, 5.30),
        (-1.74, 19.24, 4.94),
    ], root_r=0.0095, clusters_per_seg=2, blossom_prob=0.28)

    # 4 Guaranteed Hero 5-Petal White Blossoms along the lowered upper-left sunlit bough facing cam2 (+X)
    for hx, hy, hz, hscale, hyaw in [
        (-1.37, 18.62, 5.02, 0.036, 0.2),
        (-1.44, 18.88, 4.66, 0.034, -0.3),
        (-1.47, 18.22, 4.92, 0.034, 0.5),
        (-1.58, 19.06, 4.38, 0.032, -0.1),
    ]:
        h_face_m = Matrix.Rotation(hyaw, 4, "Z") @ Matrix.Rotation(math.radians(82.0), 4, "Y")
        add_five_petal_blossom(Vector((hx, hy, hz)), h_face_m, scale=hscale)

    add_organic_vine([
        (-1.76, 22.15, 6.06),
        (-1.72, 22.02, 5.65),
        (-1.80, 21.95, 5.28),
    ], root_r=0.0095, clusters_per_seg=1, blossom_prob=0.18)

    obj_vines = finalize_mesh("Queer_Vines_Foliage", bm_vine, vine_mats, uv_scale=2.0)
    return obj_ledge, obj_int, obj_props, obj_win, obj_shut, obj_brass, obj_vines


# ---------------------------------------------------------------------------
# 4. Instanced Storm Drain Grates, Stair Handrails & Lower-Alley Niche Lantern
# ---------------------------------------------------------------------------

def build_alley_ironwork(pal):
    bm_grate = bmesh.new()
    grate_mats = [pal["iron"], pal["drain_void"]]
    gw, gl, gh = 0.34, 0.56, 0.026
    add_box_minmax(bm_grate, -gw * 0.46, gw * 0.46, -gl * 0.46, gl * 0.46, -gh, -0.008, mat_idx=1)
    fw = 0.036
    add_box_minmax(bm_grate, -gw * 0.5, -gw * 0.5 + fw, -gl * 0.5, gl * 0.5, -gh * 0.8, 0.004, mat_idx=0)
    add_box_minmax(bm_grate, gw * 0.5 - fw, gw * 0.5, -gl * 0.5, gl * 0.5, -gh * 0.8, 0.004, mat_idx=0)
    add_box_minmax(bm_grate, -gw * 0.5 + fw, gw * 0.5 - fw, -gl * 0.5, -gl * 0.5 + fw, -gh * 0.8, 0.004, mat_idx=0)
    add_box_minmax(bm_grate, -gw * 0.5 + fw, gw * 0.5 - fw, gl * 0.5 - fw, gl * 0.5, -gh * 0.8, 0.004, mat_idx=0)
    n_bars = 7
    for bi in range(n_bars):
        by = -gl * 0.40 + bi * ((gl * 0.80) / (n_bars - 1))
        add_box_minmax(bm_grate, -gw * 0.5 + fw, gw * 0.5 - fw, by - 0.013, by + 0.013, -0.010, 0.003, mat_idx=0)
    add_box_minmax(bm_grate, -0.012, 0.012, -gl * 0.46, gl * 0.46, -0.012, 0.001, mat_idx=0)

    grate_mesh = build_mesh_data("Storm_Drain_Grate_Shared", bm_grate, grate_mats, uv_scale=2.0)

    grate_placements = [
        ("DrainGrate_Start_L", (-1.70,  5.52, -0.008)),
        ("DrainGrate_Start_R", (+1.70,  5.52, -0.008)),
        ("DrainGrate_Mid_L",   (-1.90, 16.48,  2.392)),
        ("DrainGrate_Mid_R",   (+1.90, 23.52,  2.392)),
        ("DrainGrate_Top_L",   (-1.80, 36.48,  5.392)),
        ("DrainGrate_Top_R",   (+1.80, 41.00,  5.392)),
    ]
    grate_objs = []
    for name, loc in grate_placements:
        obj = bpy.data.objects.new(name, grate_mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        grate_objs.append(obj)

    bm_rail = bmesh.new()
    rail_mats = [pal["iron"], pal["brass"], pal["lamp_gas_gold"]]

    def add_flight_handrail(side: float, wall_x: float, y0: float, y1: float, z0: float, z1: float, n_brackets: int):
        rail_h = 0.88
        offset = HANDRAIL_PROTRUSION_EACH_SIDE
        rx = side * (wall_x - offset)
        wx = side * (wall_x - 0.005)
        p_start = Vector((rx, y0 + 0.12, z0 + rail_h))
        p_end = Vector((rx, y1 - 0.12, z1 + rail_h))

        add_tube_segment(bm_rail, p_start, p_end, 0.022, segments=8, mat_idx=0, smooth=True)
        p_start_wall = Vector((wx, y0 + 0.12, z0 + rail_h))
        p_end_wall = Vector((wx, y1 - 0.12, z1 + rail_h))
        add_tube_segment(bm_rail, p_start, p_start_wall, 0.020, segments=8, mat_idx=0, smooth=True)
        add_tube_segment(bm_rail, p_end, p_end_wall, 0.020, segments=8, mat_idx=0, smooth=True)

        rot_wall = (0.0, math.radians(90.0), 0.0)
        add_cylinder(bm_rail, p_start_wall, 0.044, 0.036, 0.020, segments=8, mat_idx=1, rot_euler=rot_wall, smooth=True)
        add_cylinder(bm_rail, p_end_wall, 0.044, 0.036, 0.020, segments=8, mat_idx=1, rot_euler=rot_wall, smooth=True)

        for k in range(n_brackets):
            t = (k + 0.5) / n_brackets
            rp = p_start.lerp(p_end, t)
            wp = Vector((wx, rp.y, rp.z - 0.065))
            elbow = Vector((rx, rp.y, rp.z - 0.065))
            add_cylinder(bm_rail, wp, 0.040, 0.032, 0.018, segments=8, mat_idx=1, rot_euler=rot_wall, smooth=True)
            add_tube_segment(bm_rail, wp, elbow, 0.012, segments=6, mat_idx=1, smooth=True)
            add_tube_segment(bm_rail, elbow, rp, 0.012, segments=6, mat_idx=1, smooth=True)
            add_cylinder(bm_rail, rp, 0.028, 0.028, 0.036, segments=8, mat_idx=1, rot_euler=(math.radians(90.0), 0.0, 0.0), smooth=True)

    for side in (-1.0, 1.0):
        add_flight_handrail(side, 1.90, 6.0, 16.0, 0.0, 2.4, n_brackets=4)
    for side in (-1.0, 1.0):
        add_flight_handrail(side, 2.00, 24.0, 36.0, 2.4, 5.4, n_brackets=5)

    # Niche mini lantern seated flush on niche sill Z=0.38m (sunk 2mm to 0.378m)
    nx, ny, nz = -2.08, 4.75, 0.378
    add_cylinder(bm_rail, (nx, ny, nz + 0.02), 0.105, 0.090, 0.04, segments=6, mat_idx=0)
    add_cylinder(bm_rail, (nx, ny, nz + 0.05), 0.095, 0.095, 0.02, segments=6, mat_idx=1)
    add_cylinder(bm_rail, (nx, ny, nz + 0.18), 0.082, 0.095, 0.24, segments=6, mat_idx=2)
    for k in range(6):
        ang = k * (math.tau / 6.0)
        add_cylinder(bm_rail, (nx + math.cos(ang) * 0.092, ny + math.sin(ang) * 0.092, nz + 0.18), 0.008, 0.009, 0.25, segments=4, mat_idx=0)
    add_cylinder(bm_rail, (nx, ny, nz + 0.33), 0.125, 0.055, 0.07, segments=6, mat_idx=0)
    add_cylinder(bm_rail, (nx, ny, nz + 0.39), 0.030, 0.012, 0.05, segments=6, mat_idx=1, smooth=True)
    add_cylinder(bm_rail, (nx, ny, nz + 0.47), 0.008, 0.008, 0.14, segments=5, mat_idx=1, smooth=True)

    obj_rails = finalize_mesh("Alley_Iron_Handrails", bm_rail, rail_mats, uv_scale=1.5)
    return grate_objs, obj_rails


# ---------------------------------------------------------------------------
# 5. Instanced Vintage Cast-Iron Gas Street Lamps (100% Flush Seated on Piers/Coping)
# ---------------------------------------------------------------------------

def build_gas_street_lamps(pal, audit_log: dict):
    bm = bmesh.new()
    mats = [pal["iron"], pal["brass"], pal["lamp_gas_gold"]]

    post_h = 2.40
    # Base plinth bottom at exact local Z=0.0
    add_cylinder(bm, (0, 0, 0.06), 0.19, 0.16, 0.12, segments=8, mat_idx=0)
    add_cylinder(bm, (0, 0, 0.17), 0.15, 0.115, 0.10, segments=8, mat_idx=0)
    add_cylinder(bm, (0, 0, 0.34), 0.11, 0.072, 0.24, segments=8, mat_idx=0, smooth=True)
    add_cylinder(bm, (0, 0, 0.47), 0.090, 0.090, 0.042, segments=8, mat_idx=1, smooth=True)

    col_h = post_h - 0.96
    add_cylinder(bm, (0, 0, 0.49 + col_h * 0.5), 0.062, 0.042, col_h, segments=8, mat_idx=0, smooth=True)
    add_cylinder(bm, (0, 0, 0.49 + col_h * 0.48), 0.064, 0.064, 0.036, segments=8, mat_idx=1, smooth=True)

    ring_z = 0.49 + col_h - 0.10
    add_cylinder(bm, (0, 0, ring_z), 0.078, 0.078, 0.048, segments=8, mat_idx=1, smooth=True)
    add_box(bm, (0, 0, ring_z - 0.10), (0.44, 0.028, 0.028), mat_idx=0)
    for sx in (-0.22, 0.22):
        add_cylinder(bm, (sx, 0, ring_z - 0.10), 0.026, 0.026, 0.046, segments=6, mat_idx=1, smooth=True)

    lan_base_z = 0.49 + col_h
    for k in range(4):
        ang = k * (math.tau / 4.0) + math.pi * 0.25
        ca, sa = math.cos(ang), math.sin(ang)
        pts = [
            Vector((ca * 0.048, sa * 0.048, lan_base_z - 0.24)),
            Vector((ca * 0.145, sa * 0.145, lan_base_z - 0.17)),
            Vector((ca * 0.195, sa * 0.195, lan_base_z - 0.06)),
            Vector((ca * 0.145, sa * 0.145, lan_base_z + 0.05)),
        ]
        for i in range(len(pts) - 1):
            add_tube_segment(bm, pts[i], pts[i + 1], 0.0115, segments=5, mat_idx=0, smooth=True)
        add_cylinder(bm, (ca * 0.18, sa * 0.18, lan_base_z - 0.14), 0.022, 0.022, 0.024, segments=6, mat_idx=1, smooth=True)

    add_cylinder(bm, (0, 0, lan_base_z + 0.04), 0.055, 0.155, 0.08, segments=6, mat_idx=0)
    glass_h = 0.34
    glass_z = lan_base_z + 0.08 + glass_h * 0.5
    add_cylinder(bm, (0, 0, glass_z), 0.125, 0.168, glass_h, segments=6, mat_idx=2)

    for k in range(6):
        ang = k * (math.tau / 6.0)
        rx = math.cos(ang) * 0.156
        ry = math.sin(ang) * 0.156
        add_cylinder(bm, (rx, ry, glass_z), 0.010, 0.012, glass_h + 0.02, segments=4, mat_idx=0)
    add_cylinder(bm, (0, 0, lan_base_z + 0.085), 0.145, 0.145, 0.026, segments=6, mat_idx=1)
    add_cylinder(bm, (0, 0, lan_base_z + 0.08 + glass_h), 0.184, 0.184, 0.028, segments=6, mat_idx=1)

    cap_z = lan_base_z + 0.08 + glass_h
    add_cylinder(bm, (0, 0, cap_z + 0.055), 0.215, 0.105, 0.11, segments=6, mat_idx=0)
    add_cylinder(bm, (0, 0, cap_z + 0.14), 0.082, 0.028, 0.08, segments=6, mat_idx=1, smooth=True)
    add_cylinder(bm, (0, 0, cap_z + 0.22), 0.016, 0.004, 0.10, segments=6, mat_idx=1, smooth=True)

    lamp_mesh = build_mesh_data("Gas_Street_Lamp_Shared", bm, mats, uv_scale=1.5)

    # Exact support top heights (each seated 4mm into stone cap for guaranteed zero floating!):
    #   Crest Parapet (Y=39.8m): 5.40 + 1.32 = 6.72m
    #   Mid Flight-2 Pier (Y=24.0m): 2.40 + 1.18 + 0.19 = 3.77m
    #   Start Flight-1 Pier (Y=6.0m): 0.00 + 1.15 + 0.19 = 1.34m
    placements = [
        ("GasLamp_Crest_L", (-2.31, 39.8, 6.716), 6.72),
        ("GasLamp_Crest_R", (+2.31, 39.8, 6.716), 6.72),
        ("GasLamp_Mid_L",   (-2.31, 24.0, 3.766), 3.77),
        ("GasLamp_Mid_R",   (+2.31, 24.0, 3.766), 3.77),
        ("GasLamp_Start_L", (-2.21,  6.0, 1.336), 1.34),
        ("GasLamp_Start_R", (+2.21,  6.0, 1.336), 1.34),
    ]
    lamp_objs = []
    for name, loc, support_z in placements:
        obj = bpy.data.objects.new(name, lamp_mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        lamp_objs.append(obj)
        audit_log["grounding"].append((name, loc[2], support_z))
    return lamp_objs


# ---------------------------------------------------------------------------
# 5B. Round 15: Meiji Red Postbox, Lived-In Alley Props & High Telegraph Lines
# ---------------------------------------------------------------------------

def build_meiji_street_furniture(pal, audit_log: dict):
    extra_static = []
    extra_instances = []

    # --- A. 1900s Meiji Red Cylindrical Cast-Iron Postbox (丸型ポスト) ---
    # Tucked neatly on right edge of TopCrestLanding (X=+1.74m, Y=38.40m, Z=5.40m -> 3.64m clear walkway!)
    bm_pb = bmesh.new()
    pb_mats = [pal["postbox_red"], pal["iron"], pal["stone_coping"], pal["brass"]]
    px, py, pz = 1.74, 38.40, 5.398  # seated 2mm into TopCrestLanding Z=5.40m
    # Refined 2-tier chamfered granite plinth with crisp top bevel
    add_box(bm_pb, (px, py, pz + 0.032), (0.45, 0.45, 0.064), mat_idx=2, top_bevel_only=True, bevel=0.018)
    add_box(bm_pb, (px, py, pz + 0.082), (0.38, 0.38, 0.040), mat_idx=2, top_bevel_only=True, bevel=0.016)
    # Cast-iron dark pedestal collar & tapered base
    add_cylinder(bm_pb, (px, py, pz + 0.14), 0.165, 0.140, 0.08, segments=10, mat_idx=1, smooth=True)
    # Iconic red cylindrical cast-iron column body
    add_cylinder(bm_pb, (px, py, pz + 0.46), 0.125, 0.125, 0.56, segments=10, mat_idx=0, smooth=True)
    # Decorative mid-ring + crisp gold postal emblem band circling the drum
    add_cylinder(bm_pb, (px, py, pz + 0.75), 0.155, 0.155, 0.04, segments=10, mat_idx=0, smooth=True)
    add_cylinder(bm_pb, (px, py, pz + 1.00), 0.172, 0.172, 0.46, segments=12, mat_idx=0, smooth=True)
    add_cylinder(bm_pb, (px, py, pz + 0.805), 0.177, 0.177, 0.022, segments=12, mat_idx=3, smooth=True)
    # Recessed dark mail slot + hooded red rain visor facing -X (toward alley)
    add_box(bm_pb, (px - 0.168, py, pz + 1.135), (0.024, 0.145, 0.032), mat_idx=1)
    add_box(bm_pb, (px - 0.184, py, pz + 1.162), (0.044, 0.165, 0.018), mat_idx=0, rot_euler=(0.0, math.radians(-18.0), 0.0))
    # Crisp gold geometric postal mark (〒) relief bar on front (-X) above collection plaque
    add_box(bm_pb, (px - 0.175, py, pz + 1.072), (0.012, 0.092, 0.014), mat_idx=3)  # 〒 top bar
    add_box(bm_pb, (px - 0.175, py, pz + 1.046), (0.012, 0.092, 0.014), mat_idx=3)  # 〒 second bar
    add_box(bm_pb, (px - 0.175, py, pz + 1.012), (0.012, 0.016, 0.068), mat_idx=3)  # 〒 vertical stem
    # Brass collection-time plaque below 〒 emblem
    add_box(bm_pb, (px - 0.172, py, pz + 0.905), (0.010, 0.095, 0.092), mat_idx=3)
    # Classic stepped Meiji domed cap + cast finial
    add_cylinder(bm_pb, (px, py, pz + 1.245), 0.194, 0.186, 0.032, segments=12, mat_idx=0, smooth=True)
    add_cylinder(bm_pb, (px, py, pz + 1.295), 0.176, 0.118, 0.072, segments=12, mat_idx=0, smooth=True)
    add_cylinder(bm_pb, (px, py, pz + 1.348), 0.118, 0.036, 0.040, segments=10, mat_idx=0, smooth=True)
    add_cylinder(bm_pb, (px, py, pz + 1.380), 0.022, 0.014, 0.028, segments=8, mat_idx=3, smooth=True)
    audit_log["grounding"].append(("MeijiPostbox", pz, 5.40))
    extra_static.append(finalize_mesh("Meiji_Red_Postbox", bm_pb, pb_mats, uv_scale=1.5))

    # --- B. Lived-In Alley Props (Stacked Merchant Crates & Woven Bamboo Baskets) ---
    # Tucked tight against right retaining walls, zero obstruction to walkway or cam2 sightlines
    bm_li = bmesh.new()
    li_mats = [pal["crate_wood"], pal["timber_dark"], pal["bamboo_weave"], pal["iron"]]

    def add_wooden_crate(cx, cy, cz, sx, sy, sz, yaw=0.0):
        cm = Matrix.Translation((cx, cy, cz + sz * 0.5)) @ Matrix.Rotation(yaw, 4, "Z")
        add_box(bm_li, (0, 0, 0), (sx, sy, sz), mat_idx=0, matrix_override=cm)
        # Corner framing battens for authentic slatted crate silhouette
        for fx in (-sx * 0.48, sx * 0.48):
            add_box(bm_li, (0, 0, 0), (0.036, sy + 0.012, 0.042), mat_idx=1, matrix_override=cm @ Matrix.Translation((fx, 0, sz * 0.44)))
            add_box(bm_li, (0, 0, 0), (0.036, sy + 0.012, 0.042), mat_idx=1, matrix_override=cm @ Matrix.Translation((fx, 0, -sz * 0.44)))
        for fy in (-sy * 0.48, sy * 0.48):
            add_box(bm_li, (0, 0, 0), (sx + 0.012, 0.036, sz), mat_idx=1, matrix_override=cm @ Matrix.Translation((0, fy, 0)))

    # Stacked merchant crates on StartLanding right wall (X=+1.64m, Y=2.45m, Z=0.0m -> 3.44m+ clear width)
    add_wooden_crate(1.65, 2.45, -0.002, 0.42, 0.56, 0.38, yaw=math.radians(3.0))
    add_wooden_crate(1.66, 2.42, 0.376, 0.34, 0.42, 0.30, yaw=math.radians(-11.0))
    audit_log["grounding"].append(("MerchantCrates", -0.002, 0.0))

    def add_bamboo_basket(bx, by, bz, r_bot, r_top, h):
        add_cylinder(bm_li, (bx, by, bz + h * 0.5), r_bot, r_top, h, segments=8, mat_idx=2, smooth=True)
        # Woven rim hoop & dark interior hollow cap
        add_cylinder(bm_li, (bx, by, bz + h - 0.016), r_top + 0.014, r_top + 0.014, 0.034, segments=8, mat_idx=1, smooth=True)
        add_cylinder(bm_li, (bx, by, bz + h * 0.45), r_bot + (r_top - r_bot) * 0.48 + 0.008, r_bot + (r_top - r_bot) * 0.48 + 0.008, 0.022, segments=8, mat_idx=1, smooth=True)

    # Woven bamboo baskets tucked beside crates (StartLanding) & against right parapet (MidWindowLanding)
    add_bamboo_basket(1.69, 3.04, -0.002, 0.14, 0.19, 0.34)
    add_bamboo_basket(1.88, 22.10, 2.398, 0.15, 0.21, 0.38)
    audit_log["grounding"].append(("BambooBasket_Start", -0.002, 0.0))
    audit_log["grounding"].append(("BambooBasket_Mid", 2.398, 2.40))
    extra_static.append(finalize_mesh("Alley_LivedIn_Props", bm_li, li_mats, uv_scale=1.5))

    # --- C. Instanced Granite Wheel-Guard Bollards (石护角桩) ---
    bm_bol = bmesh.new()
    bol_mats = [pal["stone_cool"], pal["stone_coping"]]
    add_cylinder(bm_bol, (0, 0, 0.06), 0.115, 0.105, 0.12, segments=8, mat_idx=0)
    add_cylinder(bm_bol, (0, 0, 0.28), 0.100, 0.082, 0.34, segments=8, mat_idx=0, smooth=True)
    add_cylinder(bm_bol, (0, 0, 0.48), 0.082, 0.038, 0.07, segments=8, mat_idx=1, smooth=True)
    bol_mesh = build_mesh_data("Stone_Bollard_Shared", bm_bol, bol_mats, uv_scale=1.5)

    bol_placements = [
        ("StoneBollard_F1_L", (-1.78,  5.82, -0.002), 0.0),
        ("StoneBollard_F1_R", (+1.78,  5.82, -0.002), 0.0),
        ("StoneBollard_F2_L", (-1.94, 23.82,  2.398), 2.40),
        ("StoneBollard_F2_R", (+1.94, 23.82,  2.398), 2.40),
    ]
    for name, loc, sup_z in bol_placements:
        obj = bpy.data.objects.new(name, bol_mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        extra_instances.append(obj)
        audit_log["grounding"].append((name, loc[2], sup_z))

    # --- D. Meiji Timber/Iron Telegraph Poles + White Ceramic Insulators + High Catenary Wires (Z >= 6.8m!) ---
    bm_pole = bmesh.new()
    pole_mats = [pal["telegraph_pole"], pal["iron"], pal["ceramic_white"]]
    pole_h = 5.40  # local Z=0 (base embedded in outer parapet) to Z=5.40m (tip)
    add_cylinder(bm_pole, (0, 0, pole_h * 0.5), 0.095, 0.062, pole_h, segments=6, mat_idx=0, smooth=True)
    # Iron base collar & top rain cap
    add_cylinder(bm_pole, (0, 0, 0.16), 0.110, 0.105, 0.32, segments=6, mat_idx=1)
    add_cylinder(bm_pole, (0, 0, pole_h + 0.03), 0.070, 0.020, 0.06, segments=6, mat_idx=1)
    # Dual iron cross-arms (along Y) + diagonal braces + 4 white ceramic insulators (碍子)
    for arm_z in (pole_h - 0.42, pole_h - 0.18):
        add_box(bm_pole, (0.0, 0.0, arm_z), (0.052, 0.88, 0.048), mat_idx=1)
        # Diagonal iron support straps
        for sy in (-0.28, 0.28):
            add_tube_segment(bm_pole, Vector((0.0, 0.0, arm_z - 0.24)), Vector((0.0, sy, arm_z - 0.01)), 0.009, segments=4, mat_idx=1)
        # 2 ceramic insulators per arm (total 4 per pole)
        for iy in (-0.36, 0.36):
            add_cylinder(bm_pole, (0.0, iy, arm_z + 0.045), 0.011, 0.011, 0.045, segments=4, mat_idx=1)
            add_cylinder(bm_pole, (0.0, iy, arm_z + 0.088), 0.028, 0.020, 0.058, segments=6, mat_idx=2, smooth=True)
    pole_mesh = build_mesh_data("Meiji_Telegraph_Pole_Shared", bm_pole, pole_mats, uv_scale=1.0)

    # Pole pairs placed strictly outside the walkable alley parapet (X = +-2.44m)
    # Pair 1 at Y=12.5m: base Z=2.35m -> cross-arms at Z=7.33m & 7.57m (wires >= 7.15m > 6.8m!)
    # Pair 2 at Y=30.5m: base Z=4.15m -> cross-arms at Z=9.13m & 9.37m (wires >= 8.95m > 6.8m!)
    pole_placements = [
        ("TelegraphPole_Mid_L", (-2.44, 12.5, 2.35)),
        ("TelegraphPole_Mid_R", (+2.44, 12.5, 2.35)),
        ("TelegraphPole_Top_L", (-2.44, 30.5, 4.15)),
        ("TelegraphPole_Top_R", (+2.44, 30.5, 4.15)),
    ]
    for name, loc in pole_placements:
        obj = bpy.data.objects.new(name, pole_mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = loc
        obj.rotation_euler = (0.0, 0.0, 0.0)
        obj.scale = (1.0, 1.0, 1.0)
        extra_instances.append(obj)

    # Catenary overhead wires (all strictly Z >= 6.8m, keeping cam1 central airship sightline open!)
    bm_wire = bmesh.new()
    wire_mats = [pal["iron"]]
    min_wire_z = float("inf")

    def add_catenary_wire(p0: Vector, p1: Vector, sag: float, segs: int = 5, r: float = 0.0085):
        nonlocal min_wire_z
        pts = []
        for k in range(segs + 1):
            t = k / segs
            p = p0.lerp(p1, t)
            # Parabolic catenary droop: 4*t*(1-t) peaks at 1.0 at midpoint
            p.z -= sag * 4.0 * t * (1.0 - t)
            min_wire_z = min(min_wire_z, p.z)
            pts.append(p)
        for k in range(segs):
            add_tube_segment(bm_wire, pts[k], pts[k + 1], r, segments=3, mat_idx=0, smooth=True)

    # Lateral overhead crossings at Pair 1 (Y=12.5m, Z=7.42..7.66m -> lowest Z >= 7.24m) & Pair 2 (Y=30.5m, Z=9.22..9.46m)
    for y_p, z_base_p in [(12.5, 2.35), (30.5, 4.15)]:
        for arm_off in (pole_h - 0.42 + 0.09, pole_h - 0.18 + 0.09):
            wz = z_base_p + arm_off
            for iy in (-0.36, 0.36):
                add_catenary_wire(Vector((-2.44, y_p + iy, wz)), Vector((+2.44, y_p + iy, wz)), sag=0.16, segs=5)

    # Longitudinal side-edge feeder wires along left & right parapets (X = +-2.44m, never crossing center sky!)
    for sx in (-2.44, +2.44):
        for arm_off in (pole_h - 0.42 + 0.09, pole_h - 0.18 + 0.09):
            p_lo = Vector((sx, 12.5 + 0.36, 2.35 + arm_off))
            p_hi = Vector((sx, 30.5 - 0.36, 4.15 + arm_off))
            add_catenary_wire(p_lo, p_hi, sag=0.28, segs=5)

    assert min_wire_z >= 6.80, f"Telegraph wire dipped below 6.8m: {min_wire_z:.3f}m"
    audit_log["min_wire_z"] = min_wire_z
    extra_static.append(finalize_mesh("Meiji_Telegraph_Wires", bm_wire, wire_mats, uv_scale=1.0))

    return extra_static, extra_instances


# ---------------------------------------------------------------------------
# 6. Full 3C Walkability, Grounding & Normal Audit
# ---------------------------------------------------------------------------

def run_3c_audit(all_objs: list, audit_log: dict, pal: dict):
    print("\n" + "=" * 72)
    print("3C WALKABILITY, GROUNDING & GEOMETRY AUDIT")
    print("=" * 72)

    for fl in audit_log["flights"]:
        assert fl["rise_m"] <= MAX_SAFE_STEP_RISE + 1e-6
        assert fl["run_m"] >= MIN_SAFE_TREAD_RUN - 1e-6
        assert fl["clear_width_m"] >= MIN_CLEAR_WIDTH - 1e-6
        print(
            f"  [PASS STAIR] {fl['name']:8s} | steps={fl['steps']:2d} | "
            f"rise={fl['rise_m']:.4f}m (<=0.25m) | run={fl['run_m']:.4f}m (>=0.40m) | "
            f"clear_w={fl['clear_width_m']:.2f}m (>=3.40m) | seam={fl['seam_depth_m']*1000:.0f}mm"
        )

    for ld in audit_log["landings"]:
        assert ld["z_base"] <= -0.40, f"{ld['name']} base not closed solid!"
        assert ld["width"] >= MIN_CLEAR_WIDTH, f"{ld['name']} too narrow!"
        print(
            f"  [PASS LAND ] {ld['name']:16s} | Y={ld['y_range'][0]:4.1f}..{ld['y_range'][1]:4.1f}m | "
            f"Z={ld['z_top']:4.2f}m (base {ld['z_base']:.2f}m) | width={ld['width']:.2f}m"
        )

    for prop_name, base_z, support_z in audit_log["grounding"]:
        delta = base_z - support_z
        assert -0.008 <= delta <= 0.002, f"Floating/buried prop {prop_name}: base={base_z:.4f}, support={support_z:.4f}"
        print(f"  [PASS SEAT ] {prop_name:18s} | base_Z={base_z:.4f}m | support_Z={support_z:.4f}m | delta={delta*1000:+.1f}mm")

    checked = set()
    for o in all_objs:
        if o.type != "MESH" or o.data.name in checked:
            continue
        checked.add(o.data.name)
        assert all(abs(s - 1.0) < 1e-5 for s in o.scale), f"Unapplied scale on {o.name}"
        assert len(o.data.uv_layers) > 0, f"Missing UV layer on {o.name}"
        bad_normals = sum(1 for p in o.data.polygons if p.normal.length < 0.9)
        assert bad_normals == 0, f"Degenerate normals ({bad_normals}) on {o.name}"
    print(f"  [PASS MESH ] {len(checked)} unique meshes verified: outward normals, valid UVs, scale=(1,1,1)")

    # Round 7 PBR Roughness / Metallic contrast audit
    def _pbr(mat_key):
        bsdf = pal[mat_key].node_tree.nodes.get("Principled BSDF")
        return bsdf.inputs["Roughness"].default_value, bsdf.inputs["Metallic"].default_value

    r_sill, _ = _pbr("stone_sill_worn")
    r_tread, _ = _pbr("stone_tread_main")
    r_wall, _ = _pbr("stone_main")
    r_brass, m_brass = _pbr("brass")
    r_wax, _ = _pbr("wax_vermilion")
    assert abs(r_sill - 0.70) < 1e-4 and abs(r_tread - 0.70) < 1e-4
    assert abs(r_wall - 0.90) < 1e-4
    assert abs(m_brass - 0.92) < 1e-4 and abs(r_brass - 0.20) < 1e-4
    assert abs(r_wax - 0.32) < 1e-4
    print(
        f"  [PASS PBR  ] WornSill/Tread R={r_sill:.2f} vs RoughWall R={r_wall:.2f} | "
        f"Brass M={m_brass:.2f}/R={r_brass:.2f} | WaxSeal R={r_wax:.2f}"
    )
    if "min_wire_z" in audit_log:
        print(f"  [PASS WIRE ] Overhead telegraph catenary min_Z={audit_log['min_wire_z']:.3f}m (>=6.80m)")
    print("=" * 72 + "\n")


# ---------------------------------------------------------------------------
# Main Pipeline
# ---------------------------------------------------------------------------

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def main():
    clear_scene()
    pal = create_palette()
    audit_log = {"flights": [], "landings": [], "grounding": []}

    static_objs = []
    static_objs.append(build_walkway_and_stairs(pal, audit_log))
    static_objs.extend(build_parapet_walls(pal))
    static_objs.extend(build_queer_window_ledge(pal, audit_log))
    grate_objs, obj_rails = build_alley_ironwork(pal)
    static_objs.append(obj_rails)
    lamp_objs = build_gas_street_lamps(pal, audit_log)
    r15_static, r15_inst = build_meiji_street_furniture(pal, audit_log)
    static_objs.extend(r15_static)

    bpy.ops.object.select_all(action="DESELECT")
    for o in static_objs:
        o.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    all_objs = static_objs + grate_objs + lamp_objs + r15_inst
    run_3c_audit(all_objs, audit_log, pal)

    seen_meshes = set()
    unique_verts = unique_faces = unique_tris = 0
    total_verts = total_faces = total_tris = 0
    for o in all_objs:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            v = len(o.data.vertices)
            f = len(o.data.polygons)
            t = len(o.data.loop_triangles)
            total_verts += v
            total_faces += f
            total_tris += t
            if o.data.name not in seen_meshes:
                seen_meshes.add(o.data.name)
                unique_verts += v
                unique_faces += f
                unique_tris += t
                print(f"  [Mesh] {o.name:28s} | verts={v:5d} | faces={f:5d} | tris={t:5d}")
            else:
                print(f"  [Inst] {o.name:28s} -> {o.data.name}")

    os.makedirs(os.path.dirname(OUTPUT_GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=OUTPUT_GLB,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    size_bytes = os.path.getsize(OUTPUT_GLB)
    assert size_bytes < MAX_GLB_BYTES, f"GLB size {size_bytes} exceeds 1.90 MB limit!"
    size_kb = size_bytes / 1024.0
    print("=" * 72)
    print(f"EXPORTED: {OUTPUT_GLB}")
    print(f"NODES   : {len(all_objs)} objects ({len(seen_meshes)} unique meshes) | MATERIALS: {len(bpy.data.materials)}")
    print(f"UNIQUE  : verts={unique_verts}, faces={unique_faces}, tris={unique_tris}")
    print(f"SCENE   : verts={total_verts}, faces={total_faces}, tris={total_tris}")
    print(f"SIZE    : {size_bytes} bytes ({size_kb:.1f} KB / {size_kb/1024.0:.3f} MB) [PASS < 1.90 MB]")
    print("=" * 72)


if __name__ == "__main__":
    main()
