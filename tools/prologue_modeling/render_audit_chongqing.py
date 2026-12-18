#!/usr/bin/env python3
"""
Blender 5.3.0 Headless Multi-Angle Visual Audit Renderer
East of Babel / 《东方梦华录》 — Chongqing Historical Architecture Audit

Renders a 2x2 (1024x1024) 4-panel contact sheet (FRONT / 3/4 ISO / SIDE / TOP)
for any GLB in assets/architecture/prologue/ into /tmp/prologue_renders/<stem>_audit.png.

Features:
  - Rock-solid headless Linux Cycles CPU rendering (16 samples + OpenImageDenoise fallback).
  - Excludes `-colonly` collider meshes from visual renders & camera auto-framing.
  - Warm golden-hour key sun + cool sky fill + subtle cream (#E8DFCE) Ligne Claire backdrop.
  - Pure numpy + bpy.data.images 2x2 stitching with built-in crisp bitmap font labels
    (FRONT, 3/4 ISO, SIDE, TOP) and asset metadata footer (size, triangles, dimensions).

Usage:
  /home/spark/tools/blender --background --python tools/prologue_modeling/render_audit_chongqing.py -- --glb PressPavilion.glb BackAlleyBaokan.glb
  /home/spark/tools/blender --background --python tools/prologue_modeling/render_audit_chongqing.py -- --all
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
from mathutils import Vector

REPO_ROOT = Path("/home/spark/dual_ontology_world_reconstruct_2")
DEFAULT_ARCH_DIR = REPO_ROOT / "assets" / "architecture" / "prologue"
DEFAULT_OUT_DIR = Path("/tmp/prologue_renders")

# ---------------------------------------------------------------------------
# Built-in 5x7 Uppercase/Digit/Symbol Bitmap Font (Zero External Dependencies)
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
    bg=(0.11, 0.12, 0.14, 0.82),
    pad_x: int = 8,
    pad_y: int = 5,
):
    """Draw crisp bitmap text onto a top-down float32 RGBA numpy array."""
    s = text.upper()
    h_img, w_img, _ = canvas.shape
    char_w = 6 * scale
    text_w = max(1, len(s) * char_w - scale)
    text_h = 7 * scale

    bx0 = max(0, x0 - pad_x)
    by0 = max(0, y0 - pad_y)
    bx1 = min(w_img, x0 + text_w + pad_x)
    by1 = min(h_img, y0 + text_h + pad_y)

    if bg is not None and bx1 > bx0 and by1 > by0:
        alpha = bg[3]
        bg_rgb = np.array(bg[:3], dtype=np.float32)
        canvas[by0:by1, bx0:bx1, :3] = (
            canvas[by0:by1, bx0:bx1, :3] * (1.0 - alpha) + bg_rgb * alpha
        )
        canvas[by0:by1, bx0:bx1, 3] = 1.0

    fg_rgb = np.array(fg[:3], dtype=np.float32)
    cx = x0
    for ch in s:
        glyph = FONT_5X7.get(ch, FONT_5X7[" "])
        for row_i, row_bits in enumerate(glyph):
            for col_i, bit in enumerate(row_bits):
                if bit == "1":
                    px0 = cx + col_i * scale
                    py0 = y0 + row_i * scale
                    px1 = min(w_img, px0 + scale)
                    py1 = min(h_img, py0 + scale)
                    if px0 >= 0 and py0 >= 0 and px1 > px0 and py1 > py0:
                        canvas[py0:py1, px0:px1, :3] = fg_rgb
                        canvas[py0:py1, px0:px1, 3] = 1.0
        cx += char_w


# ---------------------------------------------------------------------------
# Scene & Lighting Setup
# ---------------------------------------------------------------------------
def srgb_hex_to_linear(hex_str: str) -> tuple[float, float, float, float]:
    h = hex_str.lstrip("#")
    vals = []
    for i in (0, 2, 4):
        c = int(h[i : i + 2], 16) / 255.0
        vals.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (vals[0], vals[1], vals[2], 1.0)


def setup_render_scene(tile_size: int, samples: int):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    # Headless Linux Cycles CPU (rock-solid without X11/OpenGL display)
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
    scene.view_settings.exposure = 0.0

    # Cream Ligne Claire gouache backdrop (#E8DFCE)
    world = bpy.data.worlds.new("AuditWorld")
    scene.world = world
    world.use_nodes = True
    bg_node = world.node_tree.nodes.get("Background")
    if bg_node:
        bg_node.inputs["Color"].default_value = srgb_hex_to_linear("#E8DFCE")
        bg_node.inputs["Strength"].default_value = 0.72

    # Warm Golden-Hour Key Sun
    def add_sun(name: str, hex_col: str, energy: float, angle_deg: float, rot_deg: tuple[float, float, float]):
        ldata = bpy.data.lights.new(name=name, type="SUN")
        ldata.color = srgb_hex_to_linear(hex_col)[:3]
        ldata.energy = energy
        ldata.angle = math.radians(angle_deg)
        lobj = bpy.data.objects.new(name=name, object_data=ldata)
        bpy.context.collection.objects.link(lobj)
        lobj.rotation_euler = tuple(math.radians(a) for a in rot_deg)
        return lobj

    add_sun("KeySun_GoldenHour", "#FFE0A8", energy=3.4, angle_deg=3.5, rot_deg=(48.0, 12.0, -35.0))
    add_sun("FillSun_CoolSky", "#B2D2EA", energy=1.15, angle_deg=14.0, rot_deg=(62.0, -10.0, 145.0))
    add_sun("BounceSun_WarmLift", "#F4E5CA", energy=0.45, angle_deg=25.0, rot_deg=(115.0, 0.0, -125.0))

    # Audit camera
    cam_data = bpy.data.cameras.new("AuditCamera")
    cam_data.lens = 50.0
    cam_data.sensor_width = 36.0
    cam_data.clip_start = 0.05
    cam_data.clip_end = 5000.0
    cam_obj = bpy.data.objects.new("AuditCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj
    return scene, cam_obj


# ---------------------------------------------------------------------------
# Import, Collider Filtering & Auto-Framing
# ---------------------------------------------------------------------------
def is_collider_obj(obj) -> bool:
    name_low = obj.name.lower()
    return name_low.endswith("-colonly") or "-colonly" in name_low


def import_and_measure_glb(glb_path: Path):
    bpy.ops.import_scene.gltf(filepath=str(glb_path))
    bpy.context.view_layer.update()

    vis_meshes = []
    vis_tris = 0
    col_count = 0

    min_v = Vector((1e9, 1e9, 1e9))
    max_v = Vector((-1e9, -1e9, -1e9))

    for obj in bpy.context.scene.objects:
        if obj.type != "MESH":
            continue
        if is_collider_obj(obj):
            obj.hide_render = True
            obj.hide_viewport = True
            col_count += 1
            continue
        vis_meshes.append(obj)
        obj.data.calc_loop_triangles()
        vis_tris += len(obj.data.loop_triangles)
        mw = obj.matrix_world
        for corner in obj.bound_box:
            wc = mw @ Vector(corner)
            min_v.x = min(min_v.x, wc.x)
            min_v.y = min(min_v.y, wc.y)
            min_v.z = min(min_v.z, wc.z)
            max_v.x = max(max_v.x, wc.x)
            max_v.y = max(max_v.y, wc.y)
            max_v.z = max(max_v.z, wc.z)

    if not vis_meshes:
        min_v = Vector((-1.0, -1.0, 0.0))
        max_v = Vector((1.0, 1.0, 2.0))

    return min_v, max_v, vis_tris, col_count


def aim_and_frame_camera(
    cam_obj,
    min_v: Vector,
    max_v: Vector,
    view_dir: Vector,
    up_hint: Vector = Vector((0.0, 0.0, 1.0)),
    margin: float = 1.18,
):
    center = 0.5 * (min_v + max_v)
    d = view_dir.normalized()

    # Build orthonormal camera basis: +Z points toward camera (Blender camera looks down -Z)
    right = up_hint.cross(d)
    if right.length < 1e-5:
        right = Vector((1.0, 0.0, 0.0))
    else:
        right.normalize()
    up = d.cross(right).normalized()

    # Project all 8 AABB corners onto camera basis to compute exact tight framing
    corners = [
        Vector((x, y, z)) - center
        for x in (min_v.x, max_v.x)
        for y in (min_v.y, max_v.y)
        for z in (min_v.z, max_v.z)
    ]
    half_w = max(abs(c.dot(right)) for c in corners)
    half_h = max(abs(c.dot(up)) for c in corners)
    half_d = max(abs(c.dot(d)) for c in corners)

    fov = 2.0 * math.atan(cam_obj.data.sensor_width / (2.0 * cam_obj.data.lens))
    dist = max(half_w, half_h) / max(math.tan(fov * 0.5), 1e-4) * margin + half_d
    dist = max(dist, 1.0)

    cam_pos = center + d * dist
    cam_obj.location = cam_pos
    look_vec = center - cam_pos
    rot_quat = look_vec.to_track_quat("-Z", "Y")
    # For top-down view, align camera up with North (+Y in Blender)
    if abs(d.z) > 0.95:
        cam_mat = (
            Vector((right.x, up.x, d.x)),
            Vector((right.y, up.y, d.y)),
            Vector((right.z, up.z, d.z)),
        )
        from mathutils import Matrix
        m3 = Matrix((
            (right.x, up.x, d.x),
            (right.y, up.y, d.y),
            (right.z, up.z, d.z),
        ))
        cam_obj.rotation_euler = m3.to_euler("XYZ")
    else:
        cam_obj.rotation_euler = rot_quat.to_euler("XYZ")


# ---------------------------------------------------------------------------
# Rendering & 2x2 Contact Sheet Stitching
# ---------------------------------------------------------------------------
def load_png_topdown(png_path: Path, tile_size: int) -> np.ndarray:
    img = bpy.data.images.load(str(png_path), check_existing=False)
    arr = np.array(img.pixels[:], dtype=np.float32).reshape((tile_size, tile_size, 4))
    bpy.data.images.remove(img)
    return np.flipud(arr)


def save_topdown_png(canvas: np.ndarray, out_path: Path):
    h, w, _ = canvas.shape
    flipped = np.flipud(np.clip(canvas, 0.0, 1.0))
    img = bpy.data.images.new(name="AuditSheetOut", width=w, height=h, alpha=True)
    img.pixels.foreach_set(flipped.ravel())
    img.filepath_raw = str(out_path)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)


def render_glb_audit(glb_path: Path, out_dir: Path, tile_size: int, samples: int) -> dict:
    t0 = time.perf_counter()
    scene, cam_obj = setup_render_scene(tile_size=tile_size, samples=samples)
    min_v, max_v, vis_tris, col_count = import_and_measure_glb(glb_path)

    ext = max_v - min_v  # Blender (X=W, Y=D, Z=H)
    size_bytes = glb_path.stat().st_size
    size_kb = size_bytes / 1024.0
    size_mb = size_kb / 1024.0

    # 4 Views (Blender Z-up: -Y is Godot +Z South front, +X is East side, +Z is Up)
    views = [
        ("FRONT",   Vector((0.0, -1.0, 0.16)),  Vector((0.0, 0.0, 1.0))),
        ("3/4 ISO", Vector((1.0, -1.0, 0.68)),  Vector((0.0, 0.0, 1.0))),
        ("SIDE",    Vector((1.0, 0.0, 0.16)),   Vector((0.0, 0.0, 1.0))),
        ("TOP",     Vector((0.0, -0.02, 1.0)),  Vector((0.0, 1.0, 0.0))),
    ]

    out_dir.mkdir(parents=True, exist_ok=True)
    tiles = []
    tmp_files = []
    for label, vdir, up_hint in views:
        aim_and_frame_camera(cam_obj, min_v, max_v, vdir, up_hint=up_hint)
        tmp_png = out_dir / f"_tmp_{glb_path.stem}_{label.replace('/', '_').replace(' ', '_')}.png"
        scene.render.filepath = str(tmp_png)
        bpy.ops.render.render(write_still=True)
        tiles.append((label, load_png_topdown(tmp_png, tile_size)))
        tmp_files.append(tmp_png)

    # Stitch 2x2 contact sheet (1024x1024 for default tile_size=512)
    full_size = tile_size * 2
    canvas = np.zeros((full_size, full_size, 4), dtype=np.float32)
    positions = [
        (0, 0),
        (tile_size, 0),
        (0, tile_size),
        (tile_size, tile_size),
    ]
    for (label, tile_arr), (ox, oy) in zip(tiles, positions):
        canvas[oy : oy + tile_size, ox : ox + tile_size, :] = tile_arr
        draw_text(canvas, label, ox + 14, oy + 14, scale=2)

    # Crisp 2px dark divider cross between panels
    div_col = np.array([0.16, 0.17, 0.19, 1.0], dtype=np.float32)
    canvas[tile_size - 1 : tile_size + 1, :, :] = div_col
    canvas[:, tile_size - 1 : tile_size + 1, :] = div_col

    # Footer metadata bar with filename, size, triangle count, and dimensions
    footer = (
        f"{glb_path.name} | {size_kb:.1f} KB ({size_mb:.2f} MB) | "
        f"{vis_tris} TRIS | {ext.x:.1f}X{ext.z:.1f}X{ext.y:.1f}M"
    )
    draw_text(canvas, footer, 14, full_size - 24, scale=2, pad_x=10, pad_y=6)

    out_png = out_dir / f"{glb_path.stem}_audit.png"
    save_topdown_png(canvas, out_png)

    for tf in tmp_files:
        try:
            tf.unlink()
        except OSError:
            pass

    elapsed = time.perf_counter() - t0
    return {
        "glb": glb_path.name,
        "out_png": str(out_png),
        "out_bytes": out_png.stat().st_size,
        "vis_tris": vis_tris,
        "col_count": col_count,
        "size_kb": size_kb,
        "elapsed_s": elapsed,
        "std_rgb": float(np.std(canvas[:, :, :3])),
    }


def parse_args():
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description="Chongqing Prologue 4-Panel GLB Visual Audit Renderer")
    parser.add_argument("--glb", nargs="+", help="One or more GLB filenames or paths to render")
    parser.add_argument("--all", action="store_true", help="Render all GLBs in assets/architecture/prologue/")
    parser.add_argument("--arch-dir", type=Path, default=DEFAULT_ARCH_DIR)
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR)
    parser.add_argument("--tile-size", type=int, default=512)
    parser.add_argument("--samples", type=int, default=16)
    return parser.parse_args(argv)


def main():
    args = parse_args()
    targets: list[Path] = []
    if args.all:
        targets = sorted(args.arch_dir.glob("*.glb"))
    elif args.glb:
        for item in args.glb:
            p = Path(item)
            if not p.exists():
                p = args.arch_dir / item
            if not p.exists():
                raise FileNotFoundError(f"GLB not found: {item} (checked {p})")
            targets.append(p)
    else:
        raise SystemExit("Specify --glb <name ...> or --all after '--'")

    t_total = time.perf_counter()
    print("=" * 72)
    print(f"CHONGQING PROLOGUE 4-PANEL AUDIT RENDER ({len(targets)} asset(s), {args.tile_size*2}x{args.tile_size*2}, {args.samples} spp)")
    print("=" * 72)
    for glb_path in targets:
        res = render_glb_audit(glb_path, args.out_dir, args.tile_size, args.samples)
        non_blank = "NON-BLANK" if res["std_rgb"] > 0.01 else "WARNING:LOW-CONTRAST"
        print(
            f"  [DONE] {res['glb']:28s} -> {res['out_png']} "
            f"({res['out_bytes']/1024:.1f} KB | {res['vis_tris']} tris | {res['col_count']} colliders hidden | "
            f"{res['elapsed_s']:.2f}s | {non_blank}, std={res['std_rgb']:.3f})"
        )
    print("=" * 72)
    print(f"TOTAL RENDER TIME: {time.perf_counter() - t_total:.2f}s")
    print("=" * 72)


if __name__ == "__main__":
    main()
