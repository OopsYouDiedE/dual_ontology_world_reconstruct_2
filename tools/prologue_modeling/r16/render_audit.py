#!/usr/bin/env python3
"""Multi-camera Blender 5.3.0 audit renderer for East of Babel — Prologue Imperial Tower.

Assembles all 9 architectural GLBs from assets/architecture/prologue_r16/ (plus optional
character rigs) according to the verified 6-segment coordinate contract, configures
a seamless 360-degree peacock-blue sky (#F2D399 -> #3E9EB5 -> #165E7A) with 3D
direction-sampled cumulus clouds (zero zenith seam), dramatic late-afternoon golden sun,
cool shadow fill, 4 warm amber point-light pools (#FFB854), and a billowing procedural
golden cloud-mist sea beneath the Ceremonial Bridge, then renders 6 audit PNGs into
.runtime/prologue_r16_renders/:
  1. cam1_alley_airship.png    — Stepped alley looking up at Winged Airship
  2. cam2_window_ledge.png     — Mid window landing (Que'er's ledge & duo dialogue framing)
  3. cam3_arch_turn_tower.png  — Brick archway framing Imperial Avenue & Imperial Tower
  4. cam4_bridge_tower.png     — Mid Ceremonial Bridge facing Imperial Tower
  5. cam5_avenue_memory.png    — Imperial Avenue midground & MemoryFade side streets
  6. cam6_pavilion_interior.png — Inside Press Pavilion looking out toward Bridge & Tower

Usage:
  blender --background --python tools/prologue_modeling/r16/render_audit.py
  blender --background --python tools/prologue_modeling/r16/render_audit.py -- --samples 16 --width 1280 --height 720
"""

from __future__ import annotations

import argparse
import math
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Vector

REPO_ROOT = Path(__file__).resolve().parents[3]
ARCH_DIR = REPO_ROOT / "assets" / "architecture" / "prologue_r16"
CHAR_DIR = REPO_ROOT / "assets" / "characters" / "scholar"
OUT_DIR = REPO_ROOT / ".runtime" / "prologue_r16_renders"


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

# 4 core point-light pools synchronized with PrologueImperialTower.gd:
# Cozy honey-amber lanterns in Stepped Alley & Archway -> warm brass-gold in Press Pavilion
# -> radiant sunlit gold-ivory braziers at the monumental Imperial Tower gate.
WARM_POINT_LIGHT_POOLS = [
    {"name": "WarmPool_QueerWindow", "pos": (-2.6, 3.9, -20.0), "hex": "#FFA436", "energy": 165.0, "radius": 0.35},
    {"name": "WarmPool_ArchwayLantern", "pos": (2.2, 8.0, -44.0), "hex": "#FFAD42", "energy": 275.0, "radius": 0.45},
    {"name": "WarmPool_PavilionChandelier_W", "pos": (64.0, 9.8, -44.0), "hex": "#FFC163", "energy": 390.0, "radius": 0.65},
    {"name": "WarmPool_PavilionChandelier_E", "pos": (72.0, 9.8, -44.0), "hex": "#FFC163", "energy": 390.0, "radius": 0.65},
    {"name": "WarmPool_TowerBrazier_N", "pos": (146.0, 10.5, -49.0), "hex": "#FFD88A", "energy": 780.0, "radius": 0.75},
    {"name": "WarmPool_TowerBrazier_S", "pos": (146.0, 10.5, -39.0), "hex": "#FFD88A", "energy": 780.0, "radius": 0.75},
]

# 7 Audit cameras synchronized with PrologueImperialTower.gd
AUDIT_CAMERAS = [
    {
        "filename": "cam1_alley_airship.png",
        "name": "Cam1_AlleyAirship",
        "pos": (0.2, 1.85, -1.2),
        "target": (-0.6, 13.8, -28.0),
        "lens_mm": 23.0,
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
        "pos": (0.85, 6.82, -44.0),
        "target": (175.0, 45.5, -44.0),
        "lens_mm": 25.5,
    },
    {
        "filename": "cam4_bridge_tower.png",
        "name": "Cam4_BridgeTower",
        "pos": (79.0, 9.2, -43.5),
        "target": (175.0, 40.0, -44.0),
        "lens_mm": 20.0,
    },
    {
        "filename": "cam5_avenue_memory.png",
        "name": "Cam5_AvenueMemory",
        "pos": (14.0, 7.8, -43.0),
        "target": (68.0, 10.0, -44.0),
        "lens_mm": 26.0,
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
    parser.add_argument("--no-mouse-capture", action="store_true")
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
    """Concept-art Cerulean/Azure sky (#FCE7B8 -> #58B8DF -> #1E86C8 -> #0E4D92) with
    creamy-gold sunlit cumulus clouds (zero zenith seam), warm golden key sun, and
    crisp azure shadow fill for vibrant Ghibli / Ligne Claire gouache contrast."""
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

    # Tighter elevation range so crisp Cerulean/Azure fills cam1-cam7 sky frames richly under AgX
    elev_range = nt.nodes.new("ShaderNodeMapRange")
    elev_range.clamp = True
    elev_range.inputs["From Min"].default_value = -0.04
    elev_range.inputs["From Max"].default_value = 0.62
    elev_range.inputs["To Min"].default_value = 0.0
    elev_range.inputs["To Max"].default_value = 1.0
    nt.links.new(sep_xyz.outputs["Z"], elev_range.inputs["Value"])

    sky_ramp = nt.nodes.new("ShaderNodeValToRGB")
    sky_ramp.color_ramp.interpolation = "B_SPLINE"
    e_hor = sky_ramp.color_ramp.elements[0]
    e_zenith = sky_ramp.color_ramp.elements[1]
    e_hor.position = 0.0
    e_hor.color = srgb_hex_to_linear("#FCE7B8")      # warm sunlit cream-gold horizon rim
    e_zenith.position = 1.0
    e_zenith.color = srgb_hex_to_linear("#0E4D92")   # deep crisp cobalt-azure zenith
    e_low = sky_ramp.color_ramp.elements.new(0.14)
    e_low.color = srgb_hex_to_linear("#58B8DF")      # luminous clear sky-azure
    e_mid = sky_ramp.color_ramp.elements.new(0.42)
    e_mid.color = srgb_hex_to_linear("#1E86C8")      # iconic Cerulean blue
    nt.links.new(elev_range.outputs["Result"], sky_ramp.inputs["Fac"])

    # Soft sky-mist tint below horizon so aerial views blend cleanly with the sculpted cloud sea
    below_mask = nt.nodes.new("ShaderNodeMapRange")
    below_mask.clamp = True
    below_mask.inputs["From Min"].default_value = -0.18
    below_mask.inputs["From Max"].default_value = -0.01
    below_mask.inputs["To Min"].default_value = 0.0
    below_mask.inputs["To Max"].default_value = 1.0
    nt.links.new(sep_xyz.outputs["Z"], below_mask.inputs["Value"])

    sky_with_ground = nt.nodes.new("ShaderNodeMix")
    sky_with_ground.data_type = "RGBA"
    sky_with_ground.inputs["A"].default_value = srgb_hex_to_linear("#D6E6F0")
    nt.links.new(below_mask.outputs["Result"], sky_with_ground.inputs["Factor"])
    nt.links.new(sky_ramp.outputs["Color"], sky_with_ground.inputs["B"])

    # Creamy-gold sunlit cumulus puffs sampled in 3D direction space (zero zenith seam)
    cloud_mapping = nt.nodes.new("ShaderNodeMapping")
    cloud_mapping.inputs["Scale"].default_value = (1.5, 1.5, 3.8)
    cloud_mapping.inputs["Location"].default_value = (2.1, -1.4, 0.6)
    nt.links.new(ray_dir.outputs["Vector"], cloud_mapping.inputs["Vector"])

    cloud_noise = nt.nodes.new("ShaderNodeTexNoise")
    cloud_noise.noise_dimensions = "3D"
    cloud_noise.inputs["Scale"].default_value = 2.3
    cloud_noise.inputs["Detail"].default_value = 6.5
    cloud_noise.inputs["Roughness"].default_value = 0.54
    cloud_noise.inputs["Distortion"].default_value = 0.24
    nt.links.new(cloud_mapping.outputs["Vector"], cloud_noise.inputs["Vector"])

    cloud_ramp = nt.nodes.new("ShaderNodeValToRGB")
    cloud_ramp.color_ramp.elements[0].position = 0.48
    cloud_ramp.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    cloud_ramp.color_ramp.elements[1].position = 0.74
    cloud_ramp.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    nt.links.new(cloud_noise.outputs["Fac"], cloud_ramp.inputs["Fac"])

    cloud_horizon_mask = nt.nodes.new("ShaderNodeMapRange")
    cloud_horizon_mask.clamp = True
    cloud_horizon_mask.inputs["From Min"].default_value = 0.03
    cloud_horizon_mask.inputs["From Max"].default_value = 0.20
    cloud_horizon_mask.inputs["To Min"].default_value = 0.0
    cloud_horizon_mask.inputs["To Max"].default_value = 0.86
    nt.links.new(sep_xyz.outputs["Z"], cloud_horizon_mask.inputs["Value"])

    cloud_factor = nt.nodes.new("ShaderNodeMath")
    cloud_factor.operation = "MULTIPLY"
    nt.links.new(cloud_ramp.outputs["Color"], cloud_factor.inputs[0])
    nt.links.new(cloud_horizon_mask.outputs["Result"], cloud_factor.inputs[1])

    sky_with_clouds = nt.nodes.new("ShaderNodeMix")
    sky_with_clouds.data_type = "RGBA"
    sky_with_clouds.inputs["B"].default_value = srgb_hex_to_linear("#FFF5DC")  # creamy-gold cumulus
    nt.links.new(cloud_factor.outputs["Value"], sky_with_clouds.inputs["Factor"])
    nt.links.new(sky_with_ground.outputs["Result"], sky_with_clouds.inputs["A"])

    light_path = nt.nodes.new("ShaderNodeLightPath")
    bg_camera = nt.nodes.new("ShaderNodeBackground")
    bg_camera.inputs["Strength"].default_value = 1.18
    nt.links.new(sky_with_clouds.outputs["Result"], bg_camera.inputs["Color"])

    bg_ambient = nt.nodes.new("ShaderNodeBackground")
    bg_ambient.inputs["Color"].default_value = srgb_hex_to_linear("#2A72B8")  # crisp azure shadow fill
    bg_ambient.inputs["Strength"].default_value = 0.44

    mix_shader = nt.nodes.new("ShaderNodeMixShader")
    nt.links.new(light_path.outputs["Is Camera Ray"], mix_shader.inputs["Fac"])
    nt.links.new(bg_ambient.outputs["Background"], mix_shader.inputs[1])
    nt.links.new(bg_camera.outputs["Background"], mix_shader.inputs[2])

    out = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(mix_shader.outputs["Shader"], out.inputs["Surface"])

    sun_data = bpy.data.lights.new("KeySun", type="SUN")
    sun_data.energy = 6.2
    sun_data.color = (1.0, 0.84, 0.56)
    sun_data.angle = math.radians(1.1)
    sun_obj = bpy.data.objects.new("KeySun", sun_data)
    sun_obj.location = (0.0, 0.0, 60.0)
    sun_obj.rotation_euler = Euler((math.radians(55.0), math.radians(12.0), math.radians(-38.0)), "XYZ")
    scene.collection.objects.link(sun_obj)

def setup_warm_point_light_pools() -> None:
    """Place the 4 core point-light pools with Alley-amber -> Tower-gold progression."""
    scene = bpy.context.scene
    for spec in WARM_POINT_LIGHT_POOLS:
        ldata = bpy.data.lights.new(spec["name"], type="POINT")
        ldata.color = srgb_hex_to_linear(spec.get("hex", "#FFB854"))[:3]
        ldata.energy = float(spec["energy"])
        ldata.shadow_soft_size = float(spec["radius"])
        lobj = bpy.data.objects.new(spec["name"], ldata)
        lobj.location = godot_to_blender_pos(*spec["pos"])
        scene.collection.objects.link(lobj)

    # Gentle warm interior window bounce (AREA light) spilling out of Que'er's open window
    # onto Que'er, the Detective, and the stone sill props for Ghibli-like keyframe modeling.
    bounce_data = bpy.data.lights.new("WarmBounce_QueerWindowSill", type="AREA")
    bounce_data.shape = "RECTANGLE"
    bounce_data.size = 1.65
    bounce_data.size_y = 1.25
    bounce_data.color = srgb_hex_to_linear("#FFBE6B")[:3]
    bounce_data.energy = 115.0
    if hasattr(bounce_data, "spread"):
        bounce_data.spread = math.radians(115.0)
    bounce_obj = bpy.data.objects.new("WarmBounce_QueerWindowSill", bounce_data)
    b_pos = godot_to_blender_pos(-1.75, 4.05, -19.8)
    b_target = godot_to_blender_pos(0.45, 3.15, -18.35)
    bounce_obj.location = b_pos
    bounce_obj.rotation_euler = (b_target - b_pos).normalized().to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(bounce_obj)


def _create_gouache_cloud_material(name: str, is_floor: bool = False) -> bpy.types.Material:
    """Pure Emission gouache cloud shader: painterly warm golden-cream sunlit domes
    (sRGB ~1.0, 0.96, 0.88) to cool sky-blue/lavender undersides & shadow flanks
    (sRGB ~0.62, 0.72, 0.84). Uses zero diffuse BSDF so buildings never cast hard
    black shadows onto the cloud sea."""
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    geom = nt.nodes.new("ShaderNodeNewGeometry")
    sep_norm = nt.nodes.new("ShaderNodeSeparateXYZ")
    nt.links.new(geom.outputs["Normal"], sep_norm.inputs["Vector"])

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.noise_dimensions = "3D"
    noise.inputs["Scale"].default_value = 0.014 if is_floor else 0.095
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Roughness"].default_value = 0.56
    noise.inputs["Distortion"].default_value = 0.28
    nt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])

    if is_floor:
        # Seamless 1800m-radius mist sea floor that softly dissolves into the horizon sky
        ramp = nt.nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.interpolation = "B_SPLINE"
        e0 = ramp.color_ramp.elements[0]
        e1 = ramp.color_ramp.elements[1]
        e0.position = 0.26
        e0.color = srgb_hex_to_linear("#B7D0E4")  # cool sky-mist trough matching horizon
        e1.position = 0.74
        e1.color = srgb_hex_to_linear("#F6ECD7")  # warm creamy mist sheet
        e_mid = ramp.color_ramp.elements.new(0.50)
        e_mid.color = srgb_hex_to_linear("#DDE6EE")
        nt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])

        emission = nt.nodes.new("ShaderNodeEmission")
        emission.inputs["Strength"].default_value = 1.02
        nt.links.new(ramp.outputs["Color"], emission.inputs["Color"])

        # Smooth radial fade near outer rim (radius 950m..1760m) -> zero straight horizon seam
        radial_len = nt.nodes.new("ShaderNodeVectorMath")
        radial_len.operation = "LENGTH"
        nt.links.new(tex_coord.outputs["Object"], radial_len.inputs[0])

        edge_t = nt.nodes.new("ShaderNodeMapRange")
        edge_t.clamp = True
        edge_t.interpolation_type = "SMOOTHSTEP"
        edge_t.inputs["From Min"].default_value = 950.0
        edge_t.inputs["From Max"].default_value = 1760.0
        edge_t.inputs["To Min"].default_value = 0.0
        edge_t.inputs["To Max"].default_value = 1.0
        nt.links.new(radial_len.outputs["Value"], edge_t.inputs["Value"])

        edge_alpha = nt.nodes.new("ShaderNodeMath")
        edge_alpha.operation = "SUBTRACT"
        edge_alpha.inputs[0].default_value = 1.0
        nt.links.new(edge_t.outputs["Result"], edge_alpha.inputs[1])

        transparent = nt.nodes.new("ShaderNodeBsdfTransparent")
        mix_shader = nt.nodes.new("ShaderNodeMixShader")
        nt.links.new(edge_alpha.outputs["Value"], mix_shader.inputs["Fac"])
        nt.links.new(transparent.outputs["BSDF"], mix_shader.inputs[1])
        nt.links.new(emission.outputs["Emission"], mix_shader.inputs[2])

        out = nt.nodes.new("ShaderNodeOutputMaterial")
        nt.links.new(mix_shader.outputs["Shader"], out.inputs["Surface"])
        return mat

    # Sculpted cumulus puff: combine Normal.Z + oblique sun-facing dot product + painterly 3D noise
    # so even top-down cam7 views show rich golden-cream crests and cool sky-blue shadow flanks!
    norm_up = nt.nodes.new("ShaderNodeMapRange")
    norm_up.clamp = True
    norm_up.inputs["From Min"].default_value = 0.05
    norm_up.inputs["From Max"].default_value = 0.96
    norm_up.inputs["To Min"].default_value = 0.0
    norm_up.inputs["To Max"].default_value = 1.0
    nt.links.new(sep_norm.outputs["Z"], norm_up.inputs["Value"])

    sun_dot = nt.nodes.new("ShaderNodeVectorMath")
    sun_dot.operation = "DOT_PRODUCT"
    sun_dot.inputs[1].default_value = (0.48, -0.56, 0.67)  # aligned with oblique KeySun
    nt.links.new(geom.outputs["Normal"], sun_dot.inputs[0])

    sun_01 = nt.nodes.new("ShaderNodeMapRange")
    sun_01.clamp = True
    sun_01.inputs["From Min"].default_value = -0.35
    sun_01.inputs["From Max"].default_value = 0.88
    sun_01.inputs["To Min"].default_value = 0.0
    sun_01.inputs["To Max"].default_value = 1.0
    nt.links.new(sun_dot.outputs["Value"], sun_01.inputs["Value"])

    lit_mix = nt.nodes.new("ShaderNodeMix")
    lit_mix.data_type = "FLOAT"
    lit_mix.inputs["Factor"].default_value = 0.55
    nt.links.new(norm_up.outputs["Result"], lit_mix.inputs["A"])
    nt.links.new(sun_01.outputs["Result"], lit_mix.inputs["B"])

    noise_shift = nt.nodes.new("ShaderNodeMapRange")
    noise_shift.clamp = True
    noise_shift.inputs["From Min"].default_value = 0.25
    noise_shift.inputs["From Max"].default_value = 0.75
    noise_shift.inputs["To Min"].default_value = -0.18
    noise_shift.inputs["To Max"].default_value = 0.18
    nt.links.new(noise.outputs["Fac"], noise_shift.inputs["Value"])

    shade_fac = nt.nodes.new("ShaderNodeMath")
    shade_fac.operation = "ADD"
    shade_fac.use_clamp = True
    nt.links.new(lit_mix.outputs["Result"], shade_fac.inputs[0])
    nt.links.new(noise_shift.outputs["Result"], shade_fac.inputs[1])

    # Painterly oil/gouache contrast: cool sky-blue shadow (0.62, 0.72, 0.84) -> warm cream-gold (1.0, 0.96, 0.88)
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "B_SPLINE"
    e0 = ramp.color_ramp.elements[0]
    e1 = ramp.color_ramp.elements[1]
    e0.position = 0.18
    e0.color = srgb_hex_to_linear("#7FA2C9")  # deeper cool sky-azure shadow flank
    e1.position = 0.84
    e1.color = srgb_hex_to_linear("#FFF5E0")  # warm sunlit cream-gold crown (1.0, 0.96, 0.88)
    e_low = ramp.color_ramp.elements.new(0.42)
    e_low.color = srgb_hex_to_linear("#9EB8D6")  # soft cerulean-lavender mid-shadow (0.62, 0.72, 0.84)
    e_hi = ramp.color_ramp.elements.new(0.64)
    e_hi.color = srgb_hex_to_linear("#EDE6DA")  # warm pearl transition
    nt.links.new(shade_fac.outputs["Value"], ramp.inputs["Fac"])

    emission = nt.nodes.new("ShaderNodeEmission")
    emission.inputs["Strength"].default_value = 1.12
    nt.links.new(ramp.outputs["Color"], emission.inputs["Color"])

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    nt.links.new(emission.outputs["Emission"], out.inputs["Surface"])
    return mat


def _sculpt_cumulus_puff(
    name: str,
    bx: float,
    by: float,
    bz: float,
    rx: float,
    ry: float,
    rz: float,
    seed: float,
    mat: bpy.types.Material,
) -> bpy.types.Object:
    """Build a single smooth, organically billowing flattened cumulus puff in Blender coords."""
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=1.0, location=(bx, by, bz))
    obj = bpy.context.active_object
    obj.name = name

    mesh = obj.data
    for v in mesh.vertices:
        nx, ny, nz = v.co.x, v.co.y, v.co.z
        lobe = (
            0.16 * math.sin(nx * 3.1 + seed) * math.cos(ny * 2.7 - seed * 0.7)
            + 0.10 * math.sin((nx + ny) * 4.3 + seed * 1.3) * math.cos(nz * 3.2 + seed)
            + 0.06 * math.cos(nx * 5.7 - ny * 4.9 + seed * 2.1)
        )
        z_shape = nz * 0.56 if nz < 0.0 else nz * (1.0 + max(0.0, lobe) * 0.95)
        r_boost = 1.0 + lobe * (0.88 if nz >= -0.15 else 0.35)
        v.co.x = nx * rx * r_boost
        v.co.y = ny * ry * r_boost
        v.co.z = z_shape * rz

    mesh.update()
    for poly in mesh.polygons:
        poly.use_smooth = True

    if hasattr(obj, "visible_shadow"):
        obj.visible_shadow = False
    obj.data.materials.append(mat)
    return obj


def build_mist_sea_planes() -> None:
    """Sculpted Ghibli-style low cloud sea (44 overlapping cumulus puffs) over an
    1800m-radius horizon-blended mist floor at Blender Z = -14.5. Fully cradles all
    bridge piers, tower base, and foreground MemoryFade side-street columns while
    keeping all cloud crowns safely below cam1-cam6 ground corridors."""
    floor_mat = _create_gouache_cloud_material("MistSea_Floor_Mat", is_floor=True)
    puff_mat = _create_gouache_cloud_material("MistSea_Cumulus_Mat", is_floor=False)

    # 1. 1800m-radius circular mist sea floor at Blender Z = -14.5 (softly fades into horizon sky)
    bpy.ops.mesh.primitive_circle_add(
        vertices=96,
        radius=1800.0,
        fill_type="NGON",
        location=(90.0, 40.0, -14.5),
    )
    floor = bpy.context.active_object
    floor.name = "MistSea_OpaqueFloor"
    if hasattr(floor, "visible_shadow"):
        floor.visible_shadow = False
    floor.data.materials.append(floor_mat)

    # 2. 44 overlapping sculpted cumulus cloud puffs (Blender X, Y, Z, rx, ry, rz, seed)
    cloud_specs = [
        # --- Under & flanking Stepped Alley / Archway (X: -55..35, Y: -45..95) ---
        (-48.0, -32.0, -14.0, 32.0, 26.0, 7.2, 1.1),
        (-34.0,  18.0, -14.2, 28.0, 24.0, 6.8, 2.3),
        (-42.0,  72.0, -13.5, 34.0, 28.0, 7.5, 3.7),
        (-16.0, -38.0, -14.5, 28.0, 22.0, 6.5, 4.4),
        ( -6.0,  -4.0, -14.8, 22.0, 20.0, 6.2, 5.2),
        (-18.0,  46.0, -14.0, 26.0, 24.0, 6.6, 6.1),
        (  8.0,  86.0, -13.2, 32.0, 26.0, 7.4, 7.3),
        ( 22.0, -18.0, -14.2, 26.0, 24.0, 6.8, 8.5),
        # --- Under & flanking Imperial Avenue / Press Pavilion (X: 25..95, Y: -50..125) ---
        ( 34.0,  16.0, -14.4, 24.0, 22.0, 6.4, 9.2),
        ( 42.0,  68.0, -13.8, 28.0, 24.0, 6.8, 10.4),
        ( 52.0, 114.0, -12.8, 36.0, 30.0, 7.8, 11.6),
        ( 60.0, -36.0, -13.6, 32.0, 28.0, 7.4, 12.1),
        ( 66.0,  34.0, -14.2, 25.0, 22.0, 6.6, 13.3),
        ( 78.0,  84.0, -13.4, 30.0, 26.0, 7.2, 14.5),
        ( 86.0,  -8.0, -14.0, 28.0, 24.0, 7.0, 15.7),
        # --- Cradling Ceremonial Bridge piers (X: 85..145, Y: -55..135) ---
        ( 96.0,  44.0, -13.8, 26.0, 22.0, 6.8, 16.2),
        (104.0,  14.0, -13.6, 28.0, 24.0, 7.0, 17.4),
        (110.0,  76.0, -13.4, 30.0, 26.0, 7.2, 18.6),
        (114.0, 124.0, -12.5, 38.0, 32.0, 8.0, 19.8),
        (118.0, -44.0, -13.2, 34.0, 28.0, 7.6, 20.3),
        (124.0,  42.0, -13.6, 26.0, 24.0, 6.8, 21.5),
        (136.0,   4.0, -13.4, 30.0, 26.0, 7.2, 22.7),
        (142.0,  88.0, -13.0, 34.0, 28.0, 7.6, 23.9),
        # --- Surrounding Imperial Tower base & outer horizon rim (X: 150..238, Y: -55..135) ---
        (158.0, -34.0, -13.0, 36.0, 30.0, 7.8, 24.4),
        (162.0,  28.0, -13.4, 28.0, 24.0, 7.2, 25.6),
        (168.0,  64.0, -13.2, 30.0, 26.0, 7.4, 26.8),
        (178.0, 118.0, -12.4, 40.0, 32.0, 8.2, 27.1),
        (192.0,  -8.0, -12.8, 34.0, 28.0, 7.8, 28.3),
        (198.0,  46.0, -13.0, 32.0, 28.0, 7.6, 29.5),
        (214.0,  94.0, -12.2, 38.0, 32.0, 8.2, 30.7),
        (224.0, -42.0, -12.6, 40.0, 32.0, 8.0, 31.9),
        (232.0,  24.0, -12.4, 38.0, 34.0, 8.2, 32.5),
        # --- Round 14 Foreground Avenue North (wrapping cam7 foreground MemoryFade columns) ---
        ( 14.0,  62.0, -10.2, 22.0, 20.0, 6.8, 33.4),
        ( 28.0,  72.0,  -9.6, 24.0, 22.0, 7.2, 34.7),
        ( 46.0,  66.0,  -9.8, 23.0, 20.0, 7.0, 35.9),
        ( 58.0,  74.0,  -9.4, 25.0, 22.0, 7.2, 36.8),
        ( 22.0,  86.0,  -9.2, 26.0, 22.0, 7.4, 37.5),
        ( 48.0,  88.0,  -9.0, 28.0, 24.0, 7.6, 38.6),
        # --- Round 14 Avenue South / Forefront (X: 0..65, Y: -65..-25, Z: -7.5..-11.5) ---
        (  6.0, -56.0, -10.8, 26.0, 22.0, 7.0, 39.2),
        ( 20.0, -34.0,  -9.8, 24.0, 22.0, 6.8, 40.5),
        ( 34.0, -58.0,  -9.2, 28.0, 24.0, 7.2, 41.3),
        ( 44.0, -32.0, -10.4, 24.0, 22.0, 6.8, 42.7),
        ( 54.0, -52.0,  -8.8, 28.0, 24.0, 7.4, 43.9),
        ( 64.0, -36.0,  -9.6, 26.0, 22.0, 7.0, 44.6),
    ]

    for idx, (bx, by, bz, rx, ry, rz, seed) in enumerate(cloud_specs, start=1):
        _sculpt_cumulus_puff(f"MistSea_Cumulus_{idx:02d}", bx, by, bz, rx, ry, rz, seed, puff_mat)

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
    cam_data.clip_end = 3500.0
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
