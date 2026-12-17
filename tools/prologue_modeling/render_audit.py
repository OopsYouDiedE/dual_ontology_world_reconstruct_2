#!/usr/bin/env python3
"""Multi-camera Blender 5.3.0 audit renderer for East of Babel — Prologue Imperial Tower.

Assembles all 9 architectural GLBs from assets/architecture/prologue/ (plus optional
character rigs) according to the verified 6-segment coordinate contract, configures
a seamless 360-degree peacock-blue sky (#F2D399 -> #3E9EB5 -> #165E7A) with 3D
direction-sampled cumulus clouds (zero zenith seam), dramatic late-afternoon golden sun,
cool shadow fill, 4 warm amber point-light pools (#FFB854), and a billowing procedural
golden cloud-mist sea beneath the Ceremonial Bridge, then renders 6 audit PNGs into
.runtime/prologue_renders/:
  1. cam1_alley_airship.png    — Stepped alley looking up at Winged Airship
  2. cam2_window_ledge.png     — Mid window landing (Que'er's ledge & duo dialogue framing)
  3. cam3_arch_turn_tower.png  — Brick archway framing Imperial Avenue & Imperial Tower
  4. cam4_bridge_tower.png     — Mid Ceremonial Bridge facing Imperial Tower
  5. cam5_avenue_memory.png    — Imperial Avenue midground & MemoryFade side streets
  6. cam6_pavilion_interior.png — Inside Press Pavilion looking out toward Bridge & Tower

Usage:
  /home/spark/tools/blender --background --python tools/prologue_modeling/render_audit.py
  /home/spark/tools/blender --background --python tools/prologue_modeling/render_audit.py -- --samples 16 --width 1280 --height 720
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Vector

REPO_ROOT = Path("/home/spark/dual_ontology_world_reconstruct_2")
ARCH_DIR = REPO_ROOT / "assets" / "architecture" / "prologue"
CHAR_DIR = REPO_ROOT / "assets" / "characters" / "scholar"
OUT_DIR = REPO_ROOT / ".runtime" / "prologue_renders"


def srgb_hex_to_linear(hex_code: str) -> tuple[float, float, float, float]:
    """Convert #RRGGBB sRGB hex color to Blender linear RGBA."""
    hex_code = hex_code.lstrip("#")
    vals = []
    for i in (0, 2, 4):
        c = int(hex_code[i : i + 2], 16) / 255.0
        lin = c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
        vals.append(lin)
    return (vals[0], vals[1], vals[2], 1.0)


def godot_to_blender_pos(gx: float, gy: float, gz: float) -> Vector:
    """Convert Godot (+X right, +Y up, -Z forward) to Blender (+X right, +Y forward, +Z up)."""
    return Vector((gx, -gz, gy))


def godot_to_blender_rot_deg(rx: float, ry: float, rz: float) -> Euler:
    """Convert approximate Godot Euler XYZ degrees to Blender Z-up Euler XYZ radians."""
    return Euler((math.radians(rx), math.radians(-rz), math.radians(ry)), "XYZ")


# Exact 6-segment assembly manifest (Godot coordinates — synchronized with PrologueImperialTower.gd)
ARCHITECTURE_MANIFEST = [
    ("SteppedAlleyKit", ARCH_DIR / "SteppedAlleyKit.glb", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)),
    ("TimberInn_Lower", ARCH_DIR / "TimberInn.glb", (-7.4, 0.0, -12.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)),
    ("TimberInn_Upper", ARCH_DIR / "TimberInn.glb", (-7.4, 2.4, -28.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)),
    ("RedBrickTealBuilding_Lower", ARCH_DIR / "RedBrickTealBuilding.glb", (7.4, 0.0, -14.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)),
    ("RedBrickTealBuilding_Upper", ARCH_DIR / "RedBrickTealBuilding.glb", (7.4, 2.4, -30.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)),
    ("ArchwayGate", ARCH_DIR / "ArchwayGate.glb", (0.0, 5.4, -44.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)),
    ("ImperialAvenueKit", ARCH_DIR / "ImperialAvenueKit.glb", (4.0, 5.4, -44.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)),
    ("PressPavilion", ARCH_DIR / "PressPavilion.glb", (59.0, 6.0, -44.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)),
    ("CeremonialBridge", ARCH_DIR / "CeremonialBridge.glb", (77.0, 6.0, -44.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)),
    ("ImperialTower", ARCH_DIR / "ImperialTower.glb", (175.0, 8.0, -44.0), (0.0, 0.0, 0.0), (1.0, 1.0, 1.0)),
    ("WingedAirship_Hero", ARCH_DIR / "WingedAirship.glb", (-2.0, 27.5, -32.0), (5.0, -24.0, -4.0), (1.0, 1.0, 1.0)),
    ("WingedAirship_Distant", ARCH_DIR / "WingedAirship.glb", (148.0, 68.0, -86.0), (2.0, 35.0, 0.0), (1.45, 1.45, 1.45)),
]

# Duo window-ledge dialogue staging (synchronized with PrologueImperialTower.gd)
CHARACTER_MANIFEST = [
    ("DetectiveRig", CHAR_DIR / "DetectiveRig.glb", (0.65, 2.4, -18.35), (0.0, -42.0, 0.0), (1.0, 1.0, 1.0)),
    ("QuerRig", CHAR_DIR / "QuerRig.glb", (-1.25, 2.4, -19.15), (0.0, 110.0, 0.0), (1.0, 1.0, 1.0)),
]

# 4 core warm amber point-light pools (#FFB854) synchronized with PrologueImperialTower.gd
WARM_POINT_LIGHT_POOLS = [
    {"name": "WarmPool_QueerWindow", "pos": (-2.6, 3.9, -20.0), "energy": 140.0, "radius": 0.35},
    {"name": "WarmPool_ArchwayLantern", "pos": (2.2, 8.0, -44.0), "energy": 240.0, "radius": 0.45},
    {"name": "WarmPool_PavilionChandelier_W", "pos": (64.0, 9.8, -44.0), "energy": 380.0, "radius": 0.65},
    {"name": "WarmPool_PavilionChandelier_E", "pos": (72.0, 9.8, -44.0), "energy": 380.0, "radius": 0.65},
    {"name": "WarmPool_TowerBrazier_N", "pos": (146.0, 10.5, -49.0), "energy": 720.0, "radius": 0.75},
    {"name": "WarmPool_TowerBrazier_S", "pos": (146.0, 10.5, -39.0), "energy": 720.0, "radius": 0.75},
]

# 7 Audit cameras synchronized with PrologueImperialTower.gd
AUDIT_CAMERAS = [
    {
        "filename": "cam1_alley_airship.png",
        "name": "Cam1_AlleyAirship",
        "pos": (0.0, 1.8, -2.5),
        "target": (-0.5, 14.5, -28.0),
        "lens_mm": 24.0,
    },
    {
        "filename": "cam2_window_ledge.png",
        "name": "Cam2_WindowLedge",
        "pos": (1.55, 3.85, -16.8),
        "target": (-1.9, 3.45, -20.0),
        "lens_mm": 35.0,
    },
    {
        "filename": "cam3_arch_turn_tower.png",
        "name": "Cam3_ArchTurnTower",
        "pos": (1.1, 7.0, -44.0),
        "target": (175.0, 40.0, -44.0),
        "lens_mm": 26.0,
    },
    {
        "filename": "cam4_bridge_tower.png",
        "name": "Cam4_BridgeTower",
        "pos": (79.0, 9.2, -43.5),
        "target": (175.0, 38.5, -44.0),
        "lens_mm": 20.5,
    },
    {
        "filename": "cam5_avenue_memory.png",
        "name": "Cam5_AvenueMemory",
        "pos": (14.0, 7.8, -43.0),
        "target": (68.0, 10.0, -44.0),
        "lens_mm": 28.0,
    },
    {
        "filename": "cam6_pavilion_interior.png",
        "name": "Cam6_PavilionInterior",
        "pos": (61.5, 7.8, -44.0),
        "target": (125.0, 16.0, -44.0),
        "lens_mm": 28.0,
    },
    {
        "filename": "cam7_aerial_spine.png",
        "name": "Cam7_AerialSpine",
        "pos": (-62.0, 64.0, -148.0),
        "target": (86.0, 32.0, -42.0),
        "lens_mm": 21.0,
    },
]


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Render 6 prologue audit views in Blender.")
    parser.add_argument("--engine", choices=["AUTO", "CYCLES", "EEVEE"], default="AUTO")
    parser.add_argument("--samples", type=int, default=16)
    parser.add_argument("--width", type=int, default=1280)
    parser.add_argument("--height", type=int, default=720)
    parser.add_argument("--include-characters", action="store_true", help="Also import DetectiveRig & QuerRig")
    parser.add_argument("--dry-run", action="store_true", help="Assemble scene and exit without rendering")
    return parser.parse_args(argv)


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def configure_render_engine(engine_pref: str, samples: int, width: int, height: int) -> str:
    scene = bpy.context.scene
    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"

    chosen = "CYCLES"
    if engine_pref == "EEVEE":
        for candidate in ("BLENDER_EEVEE_NEXT", "BLENDER_EEVEE"):
            try:
                scene.render.engine = candidate
                chosen = candidate
                break
            except TypeError:
                continue
        else:
            chosen = "CYCLES"
    else:
        chosen = "CYCLES"

    scene.render.engine = chosen
    if chosen == "CYCLES":
        scene.cycles.device = "CPU"
        scene.cycles.samples = max(1, samples)
        scene.cycles.use_adaptive_sampling = True
        scene.cycles.adaptive_threshold = 0.05
        scene.cycles.max_bounces = 4
        scene.cycles.diffuse_bounces = 2
        scene.cycles.glossy_bounces = 2
        scene.cycles.transmission_bounces = 2
        scene.cycles.transparent_max_bounces = 6
        if hasattr(scene.cycles, "use_denoising"):
            scene.cycles.use_denoising = True
    else:
        if hasattr(scene.eevee, "taa_render_samples"):
            scene.eevee.taa_render_samples = max(1, samples)

    try:
        scene.view_settings.view_transform = "AgX"
    except TypeError:
        scene.view_settings.view_transform = "Filmic"
    scene.view_settings.exposure = 0.15
    return chosen


def setup_world_and_sun() -> None:
    """Seamless 360-degree peacock-blue sky (#F2D399 -> #3E9EB5 -> #165E7A) with 3D
    direction-sampled cumulus clouds (zero zenith seam) and dramatic golden sun."""
    scene = bpy.context.scene
    world = bpy.data.worlds.new("PrologueWorld")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    ray_dir = nt.nodes.new("ShaderNodeVectorMath")
    ray_dir.operation = "SCALE"
    ray_dir.inputs["Scale"].default_value = -1.0
    nt.links.new(geom.outputs["Incoming"], ray_dir.inputs[0])

    sep_xyz = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(ray_dir.outputs["Vector"], sep_xyz.inputs["Vector"])

    elev_range = nt.nodes.new("ShaderNodeMapRange")
    elev_range.clamp = True
    elev_range.inputs["From Min"].default_value = -0.02
    elev_range.inputs["From Max"].default_value = 0.85
    elev_range.inputs["To Min"].default_value = 0.0
    elev_range.inputs["To Max"].default_value = 1.0
    nt.links.new(sep_xyz.outputs["Z"], elev_range.inputs["Value"])

    sky_ramp = nt.nodes.new("ShaderNodeValToRGB")
    sky_ramp.color_ramp.interpolation = "B_SPLINE"
    e_hor = sky_ramp.color_ramp.elements[0]
    e_zenith = sky_ramp.color_ramp.elements[1]
    e_hor.position = 0.0
    e_hor.color = srgb_hex_to_linear("#F2D399")
    e_zenith.position = 1.0
    e_zenith.color = srgb_hex_to_linear("#165E7A")
    e_mid = sky_ramp.color_ramp.elements.new(0.36)
    e_mid.color = srgb_hex_to_linear("#3E9EB5")
    nt.links.new(elev_range.outputs["Result"], sky_ramp.inputs["Fac"])

    cloud_mapping = nt.nodes.new("ShaderNodeMapping")
    cloud_mapping.inputs["Scale"].default_value = (1.6, 1.6, 4.2)
    cloud_mapping.inputs["Location"].default_value = (2.3, -1.5, 0.7)
    nt.links.new(ray_dir.outputs["Vector"], cloud_mapping.inputs["Vector"])

    cloud_noise = nt.nodes.new("ShaderNodeTexNoise")
    cloud_noise.noise_dimensions = "3D"
    cloud_noise.inputs["Scale"].default_value = 2.4
    cloud_noise.inputs["Detail"].default_value = 6.5
    cloud_noise.inputs["Roughness"].default_value = 0.56
    cloud_noise.inputs["Distortion"].default_value = 0.22
    nt.links.new(cloud_mapping.outputs["Vector"], cloud_noise.inputs["Vector"])

    cloud_ramp = nt.nodes.new("ShaderNodeValToRGB")
    cloud_ramp.color_ramp.elements[0].position = 0.50
    cloud_ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    cloud_ramp.color_ramp.elements[1].position = 0.78
    cloud_ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    nt.links.new(cloud_noise.outputs["Fac"], cloud_ramp.inputs["Fac"])

    cloud_horizon_mask = nt.nodes.new("ShaderNodeMapRange")
    cloud_horizon_mask.clamp = True
    cloud_horizon_mask.inputs["From Min"].default_value = 0.02
    cloud_horizon_mask.inputs["From Max"].default_value = 0.24
    cloud_horizon_mask.inputs["To Min"].default_value = 0.0
    cloud_horizon_mask.inputs["To Max"].default_value = 0.72
    nt.links.new(sep_xyz.outputs["Z"], cloud_horizon_mask.inputs["Value"])

    cloud_factor = nt.nodes.new("ShaderNodeMath")
    cloud_factor.operation = "MULTIPLY"
    nt.links.new(cloud_ramp.outputs["Color"], cloud_factor.inputs[0])
    nt.links.new(cloud_horizon_mask.outputs["Result"], cloud_factor.inputs[1])

    sky_with_clouds = nt.nodes.new("ShaderNodeMix")
    sky_with_clouds.data_type = "RGBA"
    sky_with_clouds.inputs["B"].default_value = srgb_hex_to_linear("#FFF6E3")
    nt.links.new(cloud_factor.outputs["Value"], sky_with_clouds.inputs["Factor"])
    nt.links.new(sky_ramp.outputs["Color"], sky_with_clouds.inputs["A"])

    light_path = nt.nodes.new("ShaderNodeLightPath")
    bg_camera = nt.nodes.new("ShaderNodeBackground")
    bg_camera.inputs["Strength"].default_value = 1.38
    nt.links.new(sky_with_clouds.outputs["Result"], bg_camera.inputs["Color"])

    bg_ambient = nt.nodes.new("ShaderNodeBackground")
    bg_ambient.inputs["Color"].default_value = srgb_hex_to_linear("#3D6E8A")
    bg_ambient.inputs["Strength"].default_value = 0.38

    mix_shader = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(light_path.outputs["Is Camera Ray"], mix_shader.inputs["Fac"])
    nt.links.new(bg_ambient.outputs["Background"], mix_shader.inputs[1])
    nt.links.new(bg_camera.outputs["Background"], mix_shader.inputs[2])

    out = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(mix_shader.outputs["Shader"], out.inputs["Surface"])

    sun_data = bpy.data.lights.new("KeySun", type="SUN")
    sun_data.energy = 5.5
    sun_data.color = (1.0, 0.85, 0.62)
    sun_data.angle = math.radians(1.2)
    sun_obj = bpy.data.objects.new("KeySun", sun_data)
    sun_obj.location = (0.0, 0.0, 60.0)
    sun_obj.rotation_euler = Euler((math.radians(55.0), math.radians(12.0), math.radians(-38.0)), "XYZ")
    scene.collection.objects.link(sun_obj)


def setup_warm_point_light_pools() -> None:
    """Place the 4 core warm amber point-light pools (#FFB854) matching PrologueImperialTower.gd."""
    scene = bpy.context.scene
    warm_rgb = srgb_hex_to_linear("#FFB854")[:3]
    for spec in WARM_POINT_LIGHT_POOLS:
        ldata = bpy.data.lights.new(spec["name"], type="POINT")
        ldata.color = warm_rgb
        ldata.energy = float(spec["energy"])
        ldata.shadow_soft_size = float(spec["radius"])
        lobj = bpy.data.objects.new(spec["name"], ldata)
        lobj.location = godot_to_blender_pos(*spec["pos"])
        scene.collection.objects.link(lobj)


def build_mist_sea_planes() -> None:
    """Two-layer luminous cloud-mist blanket at Godot Y = -9.5m and Y = -13.5m
    (Blender Z = -9.5 and -13.5) to softly submerge deep pier/foundation bottoms.

    Uses pure Emission + Transparent BSDF (no diffuse component) with Cycles
    visible_shadow = False so buildings never cast hard black shadows onto the
    cloud sea, while large-scale procedural noise creates soft sunlit wisps on
    the upper layer over a thicker golden-cream mist blanket below.
    """
    layers = [
        {
            "name": "MistSea_Lower",
            "gy": -13.5,
            "crest_hex": "#FDF3DC",
            "trough_hex": "#E6DFCE",
            "alpha_min": 0.86,
            "alpha_max": 0.98,
            "emission": 1.04,
            "noise_scale": 4.5,
            "noise_detail": 6.0,
            "noise_distortion": 0.35,
            "ramp_lo": 0.18,
            "ramp_hi": 0.78,
            "offset": (0.8, -0.6, 0.0),
            "scale_xy": (960.0, 800.0),
            "fade_start": 0.32,
            "fade_end": 0.49,
        },
        {
            "name": "MistSea_Upper",
            "gy": -9.5,
            "crest_hex": "#FFF9EB",
            "trough_hex": "#F3E7CC",
            "alpha_min": 0.0,
            "alpha_max": 0.56,
            "emission": 1.12,
            "noise_scale": 7.5,
            "noise_detail": 7.0,
            "noise_distortion": 0.42,
            "ramp_lo": 0.34,
            "ramp_hi": 0.76,
            "offset": (-2.1, 2.7, 0.6),
            "scale_xy": (880.0, 720.0),
            "fade_start": 0.30,
            "fade_end": 0.49,
        },
    ]

    for layer in layers:
        bpy.ops.mesh.primitive_plane_add(size=1.0, location=godot_to_blender_pos(105.0, layer["gy"], -44.0))
        plane = bpy.context.active_object
        plane.name = layer["name"]
        plane.scale = (layer["scale_xy"][0], layer["scale_xy"][1], 1.0)
        # Never cast or interact with shadow rays in Cycles
        if hasattr(plane, "visible_shadow"):
            plane.visible_shadow = False

        mat = bpy.data.materials.new(layer["name"] + "_Mat")
        if mat.node_tree is None:
            mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()

        tex_coord = nt.nodes.new("ShaderNodeTexCoord")
        mapping = nt.nodes.new("ShaderNodeMapping")
        mapping.inputs["Location"].default_value = layer["offset"]
        nt.links.new(tex_coord.outputs["Generated"], mapping.inputs["Vector"])

        noise = nt.nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = float(layer["noise_scale"])
        noise.inputs["Detail"].default_value = float(layer["noise_detail"])
        noise.inputs["Roughness"].default_value = 0.57
        noise.inputs["Distortion"].default_value = float(layer["noise_distortion"])
        nt.links.new(mapping.outputs["Vector"], noise.inputs["Vector"])

        # Safe radial edge falloff: map [fade_start..fade_end] -> [0..1] clamped, then 1 - x
        # (avoids Blender MapRange clamp bug when To Min > To Max)
        center_vec = nt.nodes.new("ShaderNodeVectorMath")
        center_vec.operation = "SUBTRACT"
        center_vec.inputs[1].default_value = (0.5, 0.5, 0.0)
        nt.links.new(tex_coord.outputs["Generated"], center_vec.inputs[0])

        radial_len = nt.nodes.new("ShaderNodeVectorMath")
        radial_len.operation = "LENGTH"
        nt.links.new(center_vec.outputs["Vector"], radial_len.inputs[0])

        edge_t = nt.nodes.new("ShaderNodeMapRange")
        edge_t.clamp = True
        edge_t.inputs["From Min"].default_value = float(layer["fade_start"])
        edge_t.inputs["From Max"].default_value = float(layer["fade_end"])
        edge_t.inputs["To Min"].default_value = 0.0
        edge_t.inputs["To Max"].default_value = 1.0
        nt.links.new(radial_len.outputs["Value"], edge_t.inputs["Value"])

        edge_fade = nt.nodes.new("ShaderNodeMath")
        edge_fade.operation = "SUBTRACT"
        edge_fade.inputs[0].default_value = 1.0
        nt.links.new(edge_t.outputs["Result"], edge_fade.inputs[1])

        # Procedural cloud density mapped cleanly into [alpha_min, alpha_max]
        density_map = nt.nodes.new("ShaderNodeMapRange")
        density_map.clamp = True
        density_map.interpolation_type = "SMOOTHSTEP"
        density_map.inputs["From Min"].default_value = float(layer["ramp_lo"])
        density_map.inputs["From Max"].default_value = float(layer["ramp_hi"])
        density_map.inputs["To Min"].default_value = float(layer["alpha_min"])
        density_map.inputs["To Max"].default_value = float(layer["alpha_max"])
        nt.links.new(noise.outputs["Fac"], density_map.inputs["Value"])

        alpha_final = nt.nodes.new("ShaderNodeMath")
        alpha_final.operation = "MULTIPLY"
        nt.links.new(density_map.outputs["Result"], alpha_final.inputs[0])
        nt.links.new(edge_fade.outputs["Value"], alpha_final.inputs[1])

        # Warm sunlit crest vs. soft misty-cream trough color modulation (zero hard shadows)
        color_ramp = nt.nodes.new("ShaderNodeValToRGB")
        color_ramp.color_ramp.interpolation = "B_SPLINE"
        color_ramp.color_ramp.elements[0].position = 0.30
        color_ramp.color_ramp.elements[0].color = srgb_hex_to_linear(layer["trough_hex"])
        color_ramp.color_ramp.elements[1].position = 0.72
        color_ramp.color_ramp.elements[1].color = srgb_hex_to_linear(layer["crest_hex"])
        nt.links.new(noise.outputs["Fac"], color_ramp.inputs["Fac"])

        transparent = nt.nodes.new("ShaderNodeBsdfTransparent")
        emission = nt.nodes.new("ShaderNodeEmission")
        emission.inputs["Strength"].default_value = float(layer["emission"])
        nt.links.new(color_ramp.outputs["Color"], emission.inputs["Color"])

        mix_shader = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(alpha_final.outputs["Value"], mix_shader.inputs["Fac"])
        nt.links.new(transparent.outputs["BSDF"], mix_shader.inputs[1])
        nt.links.new(emission.outputs["Emission"], mix_shader.inputs[2])

        out = nt.nodes.new("ShaderNodeOutputMaterial")
        nt.links.new(mix_shader.outputs["Shader"], out.inputs["Surface"])
        plane.data.materials.append(mat)

def import_glb_at(
    name: str,
    filepath: Path,
    g_pos: tuple[float, float, float],
    g_rot: tuple[float, float, float],
    g_scale: tuple[float, float, float],
) -> bool:
    if not filepath.is_file():
        print(f"[render_audit] Pending GLB (skipped): {filepath}")
        return False

    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(filepath))
    imported = [obj for obj in bpy.data.objects if obj not in before]
    if not imported:
        print(f"[render_audit] Warning: GLB imported 0 objects: {filepath}")
        return False

    anchor = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(anchor)
    anchor.location = godot_to_blender_pos(*g_pos)
    anchor.rotation_euler = godot_to_blender_rot_deg(*g_rot)
    anchor.scale = Vector(g_scale)

    imported_set = set(imported)
    for obj in imported:
        if obj.parent is None or obj.parent not in imported_set:
            obj.parent = anchor

    print(f"[render_audit] Placed {name} <- {filepath.name} at Godot {g_pos}")
    return True


def create_aimed_camera(spec: dict) -> bpy.types.Object:
    cam_data = bpy.data.cameras.new(spec["name"])
    cam_data.lens = float(spec["lens_mm"])
    cam_data.clip_start = 0.1
    cam_data.clip_end = 1000.0
    cam_obj = bpy.data.objects.new(spec["name"], cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)

    pos = godot_to_blender_pos(*spec["pos"])
    target = godot_to_blender_pos(*spec["target"])
    cam_obj.location = pos
    direction = (target - pos).normalized()
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    return cam_obj


def main() -> int:
    args = parse_args()
    clear_scene()
    engine = configure_render_engine(args.engine, args.samples, args.width, args.height)
    setup_world_and_sun()
    setup_warm_point_light_pools()
    build_mist_sea_planes()

    loaded = 0
    skipped = 0
    for name, path, pos, rot, scale in ARCHITECTURE_MANIFEST:
        if import_glb_at(name, path, pos, rot, scale):
            loaded += 1
        else:
            skipped += 1

    if args.include_characters:
        for name, path, pos, rot, scale in CHARACTER_MANIFEST:
            if import_glb_at(name, path, pos, rot, scale):
                loaded += 1
            else:
                skipped += 1

    print(f"[render_audit] Engine={engine}, loaded={loaded}, skipped={skipped}, warm_lights={len(WARM_POINT_LIGHT_POOLS)}")

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    cameras = [create_aimed_camera(spec) for spec in AUDIT_CAMERAS]

    if args.dry_run:
        print(f"[render_audit] Dry-run complete ({len(cameras)} cameras staged).")
        return 0

    scene = bpy.context.scene
    for spec, cam_obj in zip(AUDIT_CAMERAS, cameras):
        scene.camera = cam_obj
        out_path = OUT_DIR / spec["filename"]
        scene.render.filepath = str(out_path)
        bpy.ops.render.render(write_still=True)
        print(f"[render_audit] Rendered {out_path}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
