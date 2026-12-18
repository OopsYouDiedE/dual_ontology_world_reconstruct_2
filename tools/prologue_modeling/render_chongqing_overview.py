#!/usr/bin/env python3
"""
Blender 5.3.0 Headless Full-City 4-View Establishing Renderer
East of Babel / 《东方梦华录》 — Chongqing 10-Segment Vertical City Overview

Imports all 13 primary architectural GLBs + WingedAirship.glb at P0 (-2.5, 21.5, -42.0)
+ 6 hillside context buildings (TimberInn.glb, RedBrickTeal.glb) at their exact Godot
coordinates from levels/prologue_imperial_tower/PrologueChongqingManifest.gd
(converting Godot Y-up (x, y, z) -> Blender Z-up (x, -z, y) and hiding all -colonly colliders),
then renders a 1280x1280 2x2 contact sheet to /tmp/prologue_renders/chongqing_city_overview.png:
  1. Top-Left     (S1_SPAWN_TO_AIRSHIP)    : (0, 1.65, -2.5) -> (-2.5, 21.5, -42.0)
  2. Top-Right    (CHONGQING_AERIAL_ISO)   : (-45, 78, +45)  -> (+75, 16, -34)
  3. Bottom-Left  (S5_KUIXING_TO_S6_BRIDGE): (+24, 13.8, -36)-> (+50, 16.5, -36)
  4. Bottom-Right (S8_AVENUE_TO_TOWER)     : (+88, 20.5, -36)-> (+215, 38.0, -36)

Usage:
  /home/spark/tools/blender --background --python tools/prologue_modeling/render_chongqing_overview.py
  /home/spark/tools/blender --background --python tools/prologue_modeling/render_chongqing_overview.py -- --dry-run
"""

from __future__ import annotations

import argparse
import math
import os
import sys
import time
from pathlib import Path

import bpy
import numpy as np
from mathutils import Euler, Vector

REPO_ROOT = Path("/home/spark/dual_ontology_world_reconstruct_2")
ARCH_DIR = REPO_ROOT / "assets" / "architecture" / "prologue"
DEFAULT_OUTPUT = Path("/tmp/prologue_renders/chongqing_city_overview.png")

# ---------------------------------------------------------------------------
# Exact Manifest Placements (mirrored from PrologueChongqingManifest.gd)
# Coordinates are Godot Y-up (X right, Y up, Z south/back), rotations in degrees
# ---------------------------------------------------------------------------
PRIMARY_KITS: list[tuple[str, str, tuple[float, float, float], tuple[float, float, float]]] = [
    ("BackAlleyBaokan", "BackAlleyBaokan.glb", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    ("SteppedAlleyKit", "SteppedAlleyKit.glb", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    ("S2SwitchbackStairs", "S2SwitchbackStairs.glb", (0.0, 3.0, -26.0), (0.0, 0.0, 0.0)),
    ("OverpassBridge", "OverpassBridge.glb", (1.0, 6.9, -8.0), (0.0, 0.0, 0.0)),
    ("CliffBoardwalk", "CliffBoardwalk.glb", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    ("KuixingPlaza", "KuixingPlaza.glb", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    ("BaixiangSkybridge", "BaixiangSkybridge.glb", (0.0, 0.0, 0.0), (0.0, 0.0, 0.0)),
    ("S7CornerTeaPlaza", "S7CornerTeaPlaza.glb", (54.0, 16.8, -56.0), (0.0, 0.0, 0.0)),
    ("ArchwayGate", "ArchwayGate.glb", (82.0, 18.0, -44.0), (0.0, 0.0, 0.0)),
    ("ImperialAvenueKit", "ImperialAvenueKit.glb", (82.0, 18.0, -36.0), (0.0, 0.0, 0.0)),
    ("PressPavilion", "PressPavilion.glb", (101.0, 18.0, -44.0), (0.0, 0.0, 0.0)),
    ("CeremonialBridge", "CeremonialBridge.glb", (120.0, 18.0, -36.0), (0.0, 0.0, 0.0)),
    ("ImperialTower", "ImperialTower.glb", (232.0, 21.2, -36.0), (0.0, 0.0, 0.0)),
    # Hero Steam Airship hovering at P0 in the open sky corridor
    ("WingedAirship_Hero", "WingedAirship.glb", (-2.5, 21.5, -42.0), (0.0, -52.0, 0.0)),
]

CONTEXT_BUILDINGS: list[tuple[str, str, tuple[float, float, float], tuple[float, float, float]]] = [
    ("TimberInn_S1_West", "TimberInn.glb", (-12.8, 0.0, -0.5), (0.0, 90.0, 0.0)),
    ("RedBrickTeal_S1_East", "RedBrickTeal.glb", (8.4, 0.0, -17.5), (0.0, 0.0, 0.0)),
    ("TimberInn_S2_WestTerrace", "TimberInn.glb", (-21.5, 4.8, -17.5), (0.0, 90.0, 0.0)),
    ("RedBrickTeal_S2_NorthHill", "RedBrickTeal.glb", (-8.0, 3.6, -35.5), (0.0, 0.0, 0.0)),
    ("RedBrickTeal_S5_NorthBackdrop", "RedBrickTeal.glb", (26.0, 12.0, -54.2), (0.0, 0.0, 0.0)),
    ("TimberInn_S7_NorthHill", "TimberInn.glb", (68.0, 17.2, -65.5), (0.0, 0.0, 0.0)),
]

# 4 Establishing Camera Views: (label, godot_eye, godot_target, lens_mm)
CAMERA_VIEWS: list[tuple[str, tuple[float, float, float], tuple[float, float, float], float]] = [
    ("S1_SPAWN_TO_AIRSHIP", (0.0, 1.65, -2.5), (-2.5, 21.5, -42.0), 22.0),
    ("CHONGQING_AERIAL_ISO", (-45.0, 78.0, 45.0), (75.0, 16.0, -34.0), 28.0),
    ("S5_KUIXING_TO_S6_BRIDGE", (24.0, 13.8, -36.0), (50.0, 16.5, -36.0), 26.0),
    ("S8_AVENUE_TO_TOWER", (88.0, 20.5, -36.0), (215.0, 38.0, -36.0), 28.0),
]

# ---------------------------------------------------------------------------
# Built-in 5x7 Bitmap Font (zero external dependencies)
# ---------------------------------------------------------------------------
FONT_5X7: dict[str, list[str]] = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01111", "10000", "10000", "10000", "10000", "10000", "01111"],
    "D": ["11110", "10001", "10001", "10001", "10001", "10001", "11110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01111", "10000", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "J": ["00111", "00010", "00010", "00010", "10010", "10010", "01100"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10001", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "W": ["10001", "10001", "10001", "10001", "10101", "11011", "10001"],
    "X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
    "0": ["01110", "10011", "10101", "10101", "11001", "10001", "01110"],
    "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    "2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
    "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    "6": ["01110", "10000", "11110", "10001", "10001", "10001", "01110"],
    "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    "9": ["01110", "10001", "10001", "01111", "00001", "00001", "01110"],
    " ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
    ".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
    ",": ["00000", "00000", "00000", "00000", "00110", "00100", "01000"],
    ":": ["00000", "00100", "00100", "00000", "00100", "00100", "00000"],
    "/": ["00001", "00010", "00010", "00100", "01000", "01000", "10000"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    "_": ["00000", "00000", "00000", "00000", "00000", "00000", "11111"],
    "|": ["00100", "00100", "00100", "00100", "00100", "00100", "00100"],
    "(": ["00010", "00100", "01000", "01000", "01000", "00100", "00010"],
    ")": ["01000", "00100", "00010", "00010", "00010", "00100", "01000"],
}


def draw_text(
    canvas: np.ndarray,
    text: str,
    x0: int,
    y0: int,
    scale: int = 2,
    fg=(0.98, 0.95, 0.88, 1.0),
    bg=(0.10, 0.12, 0.15, 0.84),
    pad_x: int = 8,
    pad_y: int = 5,
):
    s = text.upper()
    h_img, w_img, _ = canvas.shape
    char_w = 6 * scale
    text_w = max(1, len(s) * char_w - scale)
    text_h = 7 * scale
    bx0, by0 = max(0, x0 - pad_x), max(0, y0 - pad_y)
    bx1, by1 = min(w_img, x0 + text_w + pad_x), min(h_img, y0 + text_h + pad_y)

    if bg is not None and bx1 > bx0 and by1 > by0:
        alpha = bg[3]
        bg_rgb = np.array(bg[:3], dtype=np.float32)
        canvas[by0:by1, bx0:bx1, :3] = canvas[by0:by1, bx0:bx1, :3] * (1.0 - alpha) + bg_rgb * alpha
        canvas[by0:by1, bx0:bx1, 3] = 1.0

    fg_rgb = np.array(fg[:3], dtype=np.float32)
    cx = x0
    for ch in s:
        glyph = FONT_5X7.get(ch, FONT_5X7[" "])
        for row_i, row_bits in enumerate(glyph):
            for col_i, bit in enumerate(row_bits):
                if bit == "1":
                    px0, py0 = cx + col_i * scale, y0 + row_i * scale
                    px1, py1 = min(w_img, px0 + scale), min(h_img, py0 + scale)
                    if px0 >= 0 and py0 >= 0 and px1 > px0 and py1 > py0:
                        canvas[py0:py1, px0:px1, :3] = fg_rgb
                        canvas[py0:py1, px0:px1, 3] = 1.0
        cx += char_w


def g2b(pt: tuple[float, float, float]) -> Vector:
    """Convert Godot Y-up (x, y, z) to Blender Z-up (x, -z, y)."""
    gx, gy, gz = pt
    return Vector((gx, -gz, gy))


def srgb_hex_to_linear(hex_str: str) -> tuple[float, float, float, float]:
    h = hex_str.lstrip("#")
    vals = []
    for i in (0, 2, 4):
        c = int(h[i : i + 2], 16) / 255.0
        vals.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (vals[0], vals[1], vals[2], 1.0)


def is_collider_obj(obj) -> bool:
    n = obj.name.lower()
    return n.endswith("-colonly") or "-colonly" in n


# ---------------------------------------------------------------------------
# Scene, Golden-Hour 16:30 Lighting & Mist Sea Setup
# ---------------------------------------------------------------------------
def setup_scene(tile_size: int, samples: int):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 2
    scene.cycles.transmission_bounces = 2
    scene.cycles.transparent_max_bounces = 4
    try:
        scene.cycles.use_denoising = True
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        scene.cycles.use_denoising = False

    scene.render.resolution_x = tile_size
    scene.render.resolution_y = tile_size
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.film_transparent = False

    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "None"
    except Exception:
        scene.view_settings.view_transform = "Standard"
    scene.view_settings.exposure = 0.10

    # Peacock-blue / warm 16:30 golden horizon sky dome
    world = bpy.data.worlds.new("ChongqingGoldenHourWorld")
    scene.world = world
    nt = world.node_tree
    if nt is None:
        world.use_nodes = True
        nt = world.node_tree
    bg_node = nt.nodes.get("Background")
    if bg_node:
        bg_node.inputs["Color"].default_value = srgb_hex_to_linear("#9CC5DA")
        bg_node.inputs["Strength"].default_value = 0.78

    def add_sun(name: str, hex_col: str, energy: float, angle_deg: float, rot_deg: tuple[float, float, float]):
        ldata = bpy.data.lights.new(name=name, type="SUN")
        ldata.color = srgb_hex_to_linear(hex_col)[:3]
        ldata.energy = energy
        ldata.angle = math.radians(angle_deg)
        lobj = bpy.data.objects.new(name=name, object_data=ldata)
        bpy.context.collection.objects.link(lobj)
        lobj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        return lobj

    # Golden-hour 16:30 low warm key sun + cool peacock sky fill + golden mist bounce
    add_sun("KeySun_1630", "#FFD494", energy=3.8, angle_deg=2.8, rot_deg=(64.0, 8.0, -32.0))
    add_sun("FillSun_PeacockSky", "#9DC6E0", energy=1.15, angle_deg=18.0, rot_deg=(52.0, -12.0, 145.0))
    add_sun("MistBounce_Warm", "#F2DFC0", energy=0.45, angle_deg=30.0, rot_deg=(125.0, 0.0, -110.0))

    # Golden valley mist-sea floor plane at Godot Y = -14.0m (Blender Z = -14.0m)
    bpy.ops.mesh.primitive_plane_add(size=900.0, location=(100.0, 36.0, -14.0))
    mist_obj = bpy.context.active_object
    mist_obj.name = "ValleyMistSeaPlane"
    mist_mat = bpy.data.materials.new("Mat_GoldenMistSea")
    bsdf = mist_mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = srgb_hex_to_linear("#E9DFC9")
    bsdf.inputs["Roughness"].default_value = 0.95
    bsdf.inputs["Emission Color"].default_value = srgb_hex_to_linear("#F2E4C6")
    bsdf.inputs["Emission Strength"].default_value = 0.25
    mist_obj.data.materials.append(mist_mat)

    # Procedural S10 Ceremonial Forecourt deck connecting CeremonialBridge (X=172) -> ImperialTower (X=218)
    fore_mat = bpy.data.materials.new("Mat_S10ForecourtGranite")
    fbsdf = fore_mat.node_tree.nodes.get("Principled BSDF")
    fbsdf.inputs["Base Color"].default_value = srgb_hex_to_linear("#A39C90")
    fbsdf.inputs["Roughness"].default_value = 0.84
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(195.0, 36.0, 13.5))
    fc = bpy.context.active_object
    fc.name = "S10_ForecourtDeck"
    fc.scale = (46.0, 24.0, 14.6)
    fc.data.materials.append(fore_mat)

    # Camera
    cam_data = bpy.data.cameras.new("OverviewCamera")
    cam_data.sensor_width = 36.0
    cam_data.clip_start = 0.1
    cam_data.clip_end = 2000.0
    cam_obj = bpy.data.objects.new("OverviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj
    return scene, cam_obj


# ---------------------------------------------------------------------------
# GLB Import with Retry Guard & Context Building Instancing
# ---------------------------------------------------------------------------
def import_glb_with_retry(glb_path: Path) -> list[bpy.types.Object]:
    """Import a GLB with a single 3-second retry in case another worker is mid-write."""
    for attempt in range(2):
        before = set(bpy.data.objects)
        try:
            bpy.ops.import_scene.gltf(filepath=str(glb_path))
            after = set(bpy.data.objects)
            return list(after - before)
        except Exception as exc:
            if attempt == 0:
                print(f"  [RETRY] {glb_path.name} import failed ({exc}); retrying in 3s...")
                time.sleep(3.0)
            else:
                raise
    return []


def place_kit_instance(
    name: str,
    imported_objs: list[bpy.types.Object],
    godot_pos: tuple[float, float, float],
    godot_rot_deg: tuple[float, float, float],
    duplicate: bool = False,
) -> tuple[int, int]:
    """Parent imported (or duplicated) GLB root objects under a world-placed Empty."""
    root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(root)
    root.location = g2b(godot_pos)
    rx, ry, rz = godot_rot_deg
    root.rotation_euler = Euler((math.radians(rx), math.radians(-rz), math.radians(ry)), "XYZ")

    if duplicate:
        obj_map: dict[bpy.types.Object, bpy.types.Object] = {}
        for src in imported_objs:
            dup = src.copy()
            bpy.context.collection.objects.link(dup)
            obj_map[src] = dup
        for src, dup in obj_map.items():
            if src.parent in obj_map:
                dup.parent = obj_map[src.parent]
            else:
                dup.parent = root
        objs = list(obj_map.values())
    else:
        obj_set = set(imported_objs)
        for o in imported_objs:
            if o.parent is None or o.parent not in obj_set:
                o.parent = root
        objs = imported_objs

    vis_tris = 0
    col_hidden = 0
    for o in objs:
        if o.type != "MESH":
            continue
        if is_collider_obj(o):
            o.hide_render = True
            o.hide_viewport = True
            col_hidden += 1
        else:
            o.data.calc_loop_triangles()
            vis_tris += len(o.data.loop_triangles)
    return vis_tris, col_hidden


def assemble_city() -> tuple[int, int, int]:
    total_kits = 0
    total_tris = 0
    total_cols = 0

    # 1. Primary 13 kits + WingedAirship at P0
    for name, filename, pos, rot in PRIMARY_KITS:
        glb_path = ARCH_DIR / filename
        if not glb_path.exists():
            print(f"  [WARN] Missing GLB: {glb_path}")
            continue
        objs = import_glb_with_retry(glb_path)
        tris, cols = place_kit_instance(name, objs, pos, rot, duplicate=False)
        total_kits += 1
        total_tris += tris
        total_cols += cols
        print(f"  [LOAD] {name:28s} ({filename:24s}) | tris={tris:6d} | cols_hidden={cols}")

    # 2. 6 Hillside Context Buildings (import each unique GLB once, duplicate instances)
    context_cache: dict[str, list[bpy.types.Object]] = {}
    for name, filename, pos, rot in CONTEXT_BUILDINGS:
        glb_path = ARCH_DIR / filename
        if not glb_path.exists():
            print(f"  [WARN] Missing Context GLB: {glb_path}")
            continue
        if filename not in context_cache:
            objs = import_glb_with_retry(glb_path)
            context_cache[filename] = objs
            tris, cols = place_kit_instance(name, objs, pos, rot, duplicate=False)
        else:
            tris, cols = place_kit_instance(name, context_cache[filename], pos, rot, duplicate=True)
        total_kits += 1
        total_tris += tris
        total_cols += cols
        print(f"  [CTX ] {name:28s} ({filename:24s}) | tris={tris:6d} | cols_hidden={cols}")

    bpy.context.view_layer.update()
    return total_kits, total_tris, total_cols


def aim_camera(cam_obj, godot_eye: tuple[float, float, float], godot_target: tuple[float, float, float], lens_mm: float):
    eye_b = g2b(godot_eye)
    tgt_b = g2b(godot_target)
    cam_obj.location = eye_b
    direction = tgt_b - eye_b
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    cam_obj.data.lens = lens_mm


def load_png_topdown(path: Path) -> np.ndarray:
    img = bpy.data.images.load(str(path), check_existing=False)
    w, h = img.size[0], img.size[1]
    arr = np.array(img.pixels[:], dtype=np.float32).reshape((h, w, 4))
    bpy.data.images.remove(img)
    return np.flipud(arr)


def save_png_topdown(arr: np.ndarray, path: Path):
    h, w, _ = arr.shape
    path.parent.mkdir(parents=True, exist_ok=True)
    img = bpy.data.images.new(name=path.stem, width=w, height=h, alpha=True)
    img.pixels.foreach_set(np.flipud(arr).ravel())
    img.filepath_raw = str(path)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser(description="Render 4-view Chongqing full-city overview contact sheet.")
    p.add_argument("--output", type=Path, default=DEFAULT_OUTPUT)
    p.add_argument("--tile-size", type=int, default=640, help="Per-panel resolution (2x2 -> 1280x1280)")
    p.add_argument("--samples", type=int, default=16, help="Cycles CPU samples per panel")
    p.add_argument("--dry-run", action="store_true", help="Verify GLB presence and exit without rendering")
    return p.parse_args(argv)


def main():
    args = parse_args()
    t0 = time.perf_counter()

    if args.dry_run:
        missing = []
        for name, fn, _, _ in PRIMARY_KITS + CONTEXT_BUILDINGS:
            p = ARCH_DIR / fn
            if not p.exists():
                missing.append(fn)
        print(f"DRY_RUN: primary={len(PRIMARY_KITS)} context={len(CONTEXT_BUILDINGS)} missing={missing}")
        return

    print("=" * 78)
    print(f"CHONGQING FULL-CITY 4-VIEW OVERVIEW ({args.tile_size*2}x{args.tile_size*2}, {args.samples} spp, AgX 16:30)")
    print("=" * 78)

    scene, cam_obj = setup_scene(args.tile_size, args.samples)
    total_kits, total_tris, total_cols = assemble_city()
    print(f"ASSEMBLED: {total_kits} placements | {total_tris:,} visual tris | {total_cols} colliders hidden")

    tile = args.tile_size
    canvas = np.zeros((tile * 2, tile * 2, 4), dtype=np.float32)
    canvas[:, :, 3] = 1.0

    tmp_dir = args.output.parent
    tmp_dir.mkdir(parents=True, exist_ok=True)
    offsets = [(0, 0), (0, tile), (tile, 0), (tile, tile)]

    for (label, eye, target, lens), (ry, rx) in zip(CAMERA_VIEWS, offsets):
        aim_camera(cam_obj, eye, target, lens)
        tmp_png = tmp_dir / f"_tmp_overview_{label}.png"
        scene.render.filepath = str(tmp_png)
        bpy.ops.render.render(write_still=True)
        panel = load_png_topdown(tmp_png)
        draw_text(panel, label, 14, 14, scale=2)
        canvas[ry : ry + tile, rx : rx + tile] = panel
        try:
            tmp_png.unlink()
        except OSError:
            pass

    # Subtle 2px divider lines between quadrants
    div_col = np.array([0.14, 0.14, 0.16, 1.0], dtype=np.float32)
    canvas[tile - 1 : tile + 1, :, :] = div_col
    canvas[:, tile - 1 : tile + 1, :] = div_col

    footer = f"CHONGQING 10-SEGMENT CITY | {total_kits} KITS | {total_tris} TRIS | 16:30 AGX"
    draw_text(canvas, footer, 16, tile * 2 - 26, scale=2)

    save_png_topdown(canvas, args.output)
    elapsed = time.perf_counter() - t0
    size_kb = args.output.stat().st_size / 1024.0
    std_val = float(np.std(canvas[:, :, :3]))
    print("=" * 78)
    print(f"SAVED: {args.output} ({size_kb:.1f} KB | {tile*2}x{tile*2} | std={std_val:.3f} | {elapsed:.2f}s)")
    print("=" * 78)


if __name__ == "__main__":
    main()
