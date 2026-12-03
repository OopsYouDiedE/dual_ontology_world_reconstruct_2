# -*- coding: utf-8 -*-
"""
Notre-Dame de Paris — Master Assembly, Procedural PBR Materials,
Environment & Blender 5.3 Cycles Multi-Camera Renderer.
"""
import os
import sys
import math
import time
import bpy
import bmesh
from mathutils import Vector

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", ".."))
sys.path.insert(0, SCRIPT_DIR)
from module_west_facade import build_west_facade
from module_nave_interior import build_nave_and_interior
from module_transept_spire import build_transept_and_spire
from module_choir_apse_buttresses import build_choir_apse_buttresses


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def set_bsdf_input(bsdf, name, value):
    sock = bsdf.inputs.get(name)
    if sock is not None:
        sock.default_value = value


def make_limestone_mat(name, base_col, dark_col, rough=0.72, bump_str=0.18, noise_scale=1.6):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = noise_scale
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Roughness"].default_value = 0.65

    brick = nt.nodes.new("ShaderNodeTexBrick")
    brick.inputs["Scale"].default_value = 1.8
    brick.inputs["Mortar Size"].default_value = 0.015
    brick.inputs["Mortar Smooth"].default_value = 0.25
    brick.inputs["Color1"].default_value = base_col
    brick.inputs["Color2"].default_value = (base_col[0] * 0.94, base_col[1] * 0.93, base_col[2] * 0.91, 1.0)
    brick.inputs["Mortar"].default_value = dark_col

    mix_col = nt.nodes.new("ShaderNodeMix")
    mix_col.data_type = 'RGBA'
    mix_col.blend_type = 'MIX'
    mix_col.inputs["Factor"].default_value = 0.28



    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = bump_str
    bump.inputs["Distance"].default_value = 0.04

    set_bsdf_input(bsdf, "Roughness", rough)
    set_bsdf_input(bsdf, "IOR", 1.52)

    nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    nt.links.new(tex_coord.outputs["Object"], brick.inputs["Vector"])
    nt.links.new(brick.outputs["Color"], mix_col.inputs["A"])
    nt.links.new(noise.outputs["Color"], mix_col.inputs["B"])
    nt.links.new(mix_col.outputs["Result"], bsdf.inputs["Base Color"])
    nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_metal_mat(name, color, metallic=0.85, rough=0.35, bump_str=0.06):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    set_bsdf_input(bsdf, "Base Color", color)
    set_bsdf_input(bsdf, "Metallic", metallic)
    set_bsdf_input(bsdf, "Roughness", rough)
    if bump_str > 0:
        tc = nt.nodes.new("ShaderNodeTexCoord")
        wave = nt.nodes.new("ShaderNodeTexWave")
        wave.inputs["Scale"].default_value = 3.5
        wave.inputs["Distortion"].default_value = 0.4
        bump = nt.nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = bump_str
        bump.inputs["Distance"].default_value = 0.02
        nt.links.new(tc.outputs["Object"], wave.inputs["Vector"])
        nt.links.new(wave.outputs["Fac"], bump.inputs["Height"])
        nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def make_stained_glass_mat(name, is_rose=True):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    tc = nt.nodes.new("ShaderNodeTexCoord")
    vor = nt.nodes.new("ShaderNodeTexVoronoi")
    vor.inputs["Scale"].default_value = 1.6 if is_rose else 1.1

    ramp = nt.nodes.new("ShaderNodeValToRGB")
    elems = ramp.color_ramp.elements
    if is_rose:
        # Deep Notre-Dame Cobalt Blue, Ruby Crimson, Gold & Emerald
        elems[0].position = 0.0
        elems[0].color = (0.04, 0.14, 0.72, 1.0)
        elems[1].position = 1.0
        elems[1].color = (0.85, 0.58, 0.08, 1.0)
        e1 = elems.new(0.35)
        e1.color = (0.68, 0.05, 0.12, 1.0)
        e2 = elems.new(0.68)
        e2.color = (0.12, 0.42, 0.78, 1.0)
    else:
        # Luminous warm amber, sapphire & pale rose clerestory stained glass
        elems[0].position = 0.0
        elems[0].color = (0.12, 0.28, 0.75, 1.0)
        elems[1].position = 1.0
        elems[1].color = (0.95, 0.78, 0.35, 1.0)
        e1 = elems.new(0.45)
        e1.color = (0.72, 0.18, 0.22, 1.0)
        e2 = elems.new(0.75)
        e2.color = (0.45, 0.68, 0.88, 1.0)

    emit = nt.nodes.new("ShaderNodeEmission")
    emit.inputs["Strength"].default_value = 3.8 if is_rose else 2.8

    transp = nt.nodes.new("ShaderNodeBsdfTransparent")
    mix_sh = nt.nodes.new("ShaderNodeMixShader")
    lp = nt.nodes.new("ShaderNodeLightPath")

    # Camera sees rich glowing stained glass; rays passing through cast colored light
    nt.links.new(tc.outputs["Object"], vor.inputs["Vector"])
    nt.links.new(vor.outputs["Color"], ramp.inputs["Fac"])
    nt.links.new(ramp.outputs["Color"], emit.inputs["Color"])
    nt.links.new(ramp.outputs["Color"], transp.inputs["Color"])
    nt.links.new(lp.outputs["Is Camera Ray"], mix_sh.inputs["Fac"])
    nt.links.new(transp.outputs["BSDF"], mix_sh.inputs[1])
    nt.links.new(emit.outputs["Emission"], mix_sh.inputs[2])
    nt.links.new(mix_sh.outputs["Shader"], out.inputs["Surface"])
    return mat


def build_material_library():
    mats = {}
    mats["Mat_Limestone_Main"] = make_limestone_mat(
        "Mat_Limestone_Main", (0.77, 0.70, 0.56, 1.0), (0.48, 0.42, 0.34, 1.0), rough=0.74, bump_str=0.16, noise_scale=1.5
    )
    mats["Mat_Limestone_Trim"] = make_limestone_mat(
        "Mat_Limestone_Trim", (0.84, 0.78, 0.65, 1.0), (0.56, 0.50, 0.40, 1.0), rough=0.66, bump_str=0.12, noise_scale=2.2
    )
    mats["Mat_Limestone_Dark"] = make_limestone_mat(
        "Mat_Limestone_Dark", (0.40, 0.37, 0.32, 1.0), (0.24, 0.22, 0.19, 1.0), rough=0.82, bump_str=0.22, noise_scale=2.0
    )
    mats["Mat_Lead_Roof"] = make_metal_mat("Mat_Lead_Roof", (0.28, 0.34, 0.40, 1.0), metallic=0.68, rough=0.42, bump_str=0.08)
    mats["Mat_Bronze_Patina"] = make_metal_mat("Mat_Bronze_Patina", (0.20, 0.44, 0.36, 1.0), metallic=0.75, rough=0.38, bump_str=0.04)
    mats["Mat_Bronze_Altar"] = make_metal_mat("Mat_Bronze_Altar", (0.14, 0.10, 0.065, 1.0), metallic=0.88, rough=0.26, bump_str=0.02)
    mats["Mat_Gold_Gilt"] = make_metal_mat("Mat_Gold_Gilt", (0.96, 0.77, 0.28, 1.0), metallic=1.0, rough=0.18, bump_str=0.0)
    mats["Mat_Organ_Pipes"] = make_metal_mat("Mat_Organ_Pipes", (0.74, 0.76, 0.78, 1.0), metallic=0.94, rough=0.24, bump_str=0.0)
    mats["Mat_Oak_Dark"] = make_limestone_mat("Mat_Oak_Dark", (0.14, 0.08, 0.04, 1.0), (0.08, 0.045, 0.02, 1.0), rough=0.48, bump_str=0.08, noise_scale=4.0)
    mats["Mat_Marble_White"] = make_metal_mat("Mat_Marble_White", (0.86, 0.84, 0.79, 1.0), metallic=0.0, rough=0.22, bump_str=0.01)
    mats["Mat_Marble_Black"] = make_metal_mat("Mat_Marble_Black", (0.09, 0.095, 0.11, 1.0), metallic=0.0, rough=0.20, bump_str=0.01)
    mats["Mat_StainedGlass_Rose"] = make_stained_glass_mat("Mat_StainedGlass_Rose", is_rose=True)
    mats["Mat_StainedGlass_Clerestory"] = make_stained_glass_mat("Mat_StainedGlass_Clerestory", is_rose=False)

    # Environment materials
    mats["Mat_Plaza"] = make_limestone_mat("Mat_Plaza", (0.58, 0.56, 0.52, 1.0), (0.38, 0.36, 0.34, 1.0), rough=0.82, bump_str=0.12, noise_scale=0.6)
    mats["Mat_Garden"] = make_metal_mat("Mat_Garden", (0.18, 0.30, 0.14, 1.0), metallic=0.0, rough=0.92, bump_str=0.15)
    mats["Mat_Seine_Water"] = make_metal_mat("Mat_Seine_Water", (0.08, 0.16, 0.22, 1.0), metallic=0.05, rough=0.08, bump_str=0.04)

    def get_mat(name):
        return mats.get(name, mats["Mat_Limestone_Main"])

    return get_mat


def build_environment(get_mat, col):
    def make_box_obj(name, loc, scale, mat_name):
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1.0)
        for v in bm.verts:
            v.co.x = v.co.x * scale[0] + loc[0]
            v.co.y = v.co.y * scale[1] + loc[1]
            v.co.z = v.co.z * scale[2] + loc[2]
        mesh = bpy.data.meshes.new(name)
        bm.to_mesh(mesh)
        bm.free()
        mesh.materials.append(get_mat(mat_name))
        obj = bpy.data.objects.new(name, mesh)
        col.objects.link(obj)
        return obj

    # Parvis de Notre-Dame & Ile de la Cite stone terrace (Z = -0.5 m)
    make_box_obj("Env_Parvis_Plaza", (-15.0, 5.0, -1.5), (260.0, 120.0, 2.0), "Mat_Plaza")
    # Square Jean-XXIII garden lawn east & south of apse
    make_box_obj("Env_Garden_East", (70.0, 0.0, -0.45), (56.0, 58.0, 0.16), "Mat_Garden")
    # Seine embankment stone quay wall & river water on South side (Y < -52 m)
    make_box_obj("Env_Quay_Parapet", (-15.0, -54.0, -0.1), (260.0, 1.6, 1.2), "Mat_Limestone_Dark")
    make_box_obj("Env_Seine_River", (-15.0, -120.0, -3.2), (380.0, 130.0, 0.5), "Mat_Seine_Water")


def setup_world_and_lighting(col):
    # Physical Nishita Sky (Golden Paris afternoon sun from Southwest)
    world = bpy.data.worlds.new("Paris_Golden_Sky")
    bpy.context.scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = 'MULTIPLE_SCATTERING'
    sky.sun_disc = True
    sky.sun_elevation = math.radians(24.0)
    sky.sun_rotation = math.radians(132.0)  # Illuminates West Facade & South Buttresses dramatically
    sky.altitude = 35.0
    sky.air_density = 1.15
    if hasattr(sky, 'aerosol_density'): sky.aerosol_density = 1.2
    bg.inputs["Strength"].default_value = 0.65
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Warm interior architectural uplights inside Nave, Crossing & Choir so interior vaults glow richly
    interior_lights = [
        ("Int_Light_Nave1", (-44.0, 0.0, 12.0), 18000.0, 3.0, (1.0, 0.90, 0.74)),
        ("Int_Light_Nave2", (-30.0, 0.0, 14.0), 22000.0, 3.5, (1.0, 0.91, 0.76)),
        ("Int_Light_Nave3", (-16.0, 0.0, 14.0), 22000.0, 3.5, (1.0, 0.91, 0.76)),
        ("Int_Light_Crossing", (0.0, 0.0, 15.0), 34000.0, 4.0, (1.0, 0.93, 0.80)),
        ("Int_Light_Choir", (18.0, 0.0, 14.0), 24000.0, 3.5, (1.0, 0.90, 0.74)),
        ("Int_Light_Apse", (33.0, 0.0, 13.0), 22000.0, 3.0, (1.0, 0.88, 0.70)),
        ("Int_Light_AltarAccent", (0.0, 0.0, 6.0), 5500.0, 1.5, (1.0, 0.86, 0.65)),
    ]
    for name, loc, power, rad, col_rgb in interior_lights:
        ldata = bpy.data.lights.new(name=name, type='POINT')
        ldata.energy = power
        ldata.shadow_soft_size = rad
        ldata.color = col_rgb
        lobj = bpy.data.objects.new(name=name, object_data=ldata)
        lobj.location = loc
        col.objects.link(lobj)


def create_camera(name, loc, target, lens, col, clip_end=600.0):
    cdata = bpy.data.cameras.new(name)
    cdata.lens = lens
    cdata.clip_start = 0.2
    cdata.clip_end = clip_end
    cobj = bpy.data.objects.new(name, cdata)
    cobj.location = Vector(loc)
    direction = Vector(target) - Vector(loc)
    cobj.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    col.objects.link(cobj)
    return cobj


def configure_cycles(scene, width=1080, height=810, samples=28):
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.use_denoising = True
    scene.cycles.denoiser = 'OPENIMAGEDENOISE'
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 2
    scene.cycles.transmission_bounces = 4
    scene.cycles.transparent_max_bounces = 6

    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGB'

    scene.view_settings.view_transform = 'AgX'
    try:
        scene.view_settings.look = 'AgX - Punchy'
    except Exception:
        scene.view_settings.look = 'None'
    scene.view_settings.exposure = 0.0


def main():
    t0 = time.time()
    clear_scene()
    scene = bpy.context.scene
    root_col = scene.collection
    get_mat = build_material_library()

    print("[1/5] Building Module 1: West Facade & Twin Bell Towers...")
    c1 = bpy.data.collections.new("01_West_Facade_Towers")
    root_col.children.link(c1)
    build_west_facade(get_mat, c1)

    print("[2/5] Building Module 2: Nave, Double Aisles, Interior & Sexpartite Vaults...")
    c2 = bpy.data.collections.new("02_Nave_Interior_Vaults")
    root_col.children.link(c2)
    build_nave_and_interior(get_mat, c2)

    print("[3/5] Building Module 3: Transept, 13.1m Rose Windows & 96m Viollet-le-Duc Spire...")
    c3 = bpy.data.collections.new("03_Transept_Spire")
    root_col.children.link(c3)
    build_transept_and_spire(get_mat, c3)

    print("[4/5] Building Module 4: Choir, Semicircular Apse & Flying Buttresses...")
    c4 = bpy.data.collections.new("04_Choir_Apse_Buttresses")
    root_col.children.link(c4)
    build_choir_apse_buttresses(get_mat, c4)

    print("[5/5] Building Environment, Lighting & Cameras...")
    c_env = bpy.data.collections.new("05_Environment_Lighting")
    root_col.children.link(c_env)
    build_environment(get_mat, c_env)
    setup_world_and_lighting(c_env)

    # Stats
    total_objs = len([o for o in bpy.data.objects if o.type == 'MESH'])
    total_verts = sum(len(o.data.vertices) for o in bpy.data.objects if o.type == 'MESH')
    total_polys = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == 'MESH')
    print(f"Assembly Complete in {time.time() - t0:.1f}s: {total_objs} mesh objects, {total_verts:,} verts, {total_polys:,} faces.")

    # Save assembled .blend in /tmp
    out_root = os.path.join(REPO_ROOT, ".runtime", "notre_dame_blender")
    os.makedirs(out_root, exist_ok=True)
    blend_path = os.path.join(out_root, "notre_dame_de_paris_full.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend_path)
    print(f"Saved assembled Blender 5.3 scene to {blend_path}")

    # Define 5 hero exterior + interior cameras
    cameras = [
        ("01_exterior_west_facade_hero", (-134.0, -78.0, 28.0), (-22.0, 0.0, 31.0), 34.0, 0.0),
        ("02_exterior_east_chevet_buttresses", (96.0, -74.0, 26.0), (16.0, 0.0, 27.0), 34.0, 0.0),
        ("03_exterior_aerial_overview", (-102.0, -106.0, 102.0), (-8.0, 0.0, 24.0), 30.0, 0.0),
        ("04_interior_nave_looking_east", (-47.0, 0.0, 4.2), (16.0, 0.0, 15.0), 22.0, 0.65),
        ("05_interior_crossing_rose_organ", (18.5, -5.2, 4.8), (-22.0, 4.5, 16.5), 21.0, 0.65),
    ]

    configure_cycles(scene, width=1080, height=810, samples=28)
    out_dir = os.path.join(out_root, "renders")
    os.makedirs(out_dir, exist_ok=True)

    for cname, loc, tgt, lens, exp in cameras:
        cam = create_camera(cname, loc, tgt, lens, c_env)
        scene.camera = cam
        scene.view_settings.exposure = exp
        out_file = os.path.join(out_dir, f"{cname}.png")
        if os.path.exists(out_file) and os.path.getsize(out_file) > 50000:
            print(f"  -> Skipping already rendered {cname}")
            continue
        scene.render.filepath = out_file
        tr = time.time()
        print(f"Rendering {cname} ...")
        bpy.ops.render.render(write_still=True)
        print(f"  -> Done in {time.time() - tr:.1f}s: {out_file}")

    print(f"ALL RENDERS COMPLETE in {time.time() - t0:.1f}s!")


if __name__ == "__main__":
    main()
