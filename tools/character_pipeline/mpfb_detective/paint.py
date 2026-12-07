"""Texture painter for the MPFB detective (system Python: numpy + Pillow, run with `python -I`).

Blender writes a job file (JSON) plus per-mesh UV layouts (.npz) and calls:
    python -I tools/character_pipeline/mpfb_detective/paint.py JOB.json
Each job paints one PNG. Kinds:
  garment : fill every UV face with its part colour, weave noise, darker seam lines along UV island borders
  boots   : MakeHuman shoes03 diffuse re-dyed to umber leather + painted shaft/laces faces
  skin    : MakeHuman young skin re-graded to a pale porcelain toon skin
  eye     : semi-realistic anime iris/sclera (anime_eye_texture.paint_anime_eye)
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent))
from anime_eye_texture import paint_anime_eye  # noqa: E402


def _faces(npz):
    data = np.load(npz)
    uv, offsets, parts = data["uv"], data["offsets"], data["parts"]
    seams = data["seams"] if "seams" in data else np.zeros((0, 4))
    polys = [uv[offsets[i]:offsets[i + 1]] for i in range(len(offsets) - 1)]
    return polys, parts, seams


def _px(poly, size):
    return [(float(u) * size, (1.0 - float(v)) * size) for u, v in poly]


def _weave(size, kind, seed):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    grain = rng.normal(0, 1, (size, size)).astype(np.float32)
    grain = np.asarray(Image.fromarray(((grain * 18) + 128).clip(0, 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(1.1)), np.float32) / 128.0 - 1.0
    if kind == "twill":
        pattern = 0.5 * np.sin((x + y) * (2 * np.pi / 5.0)) + 0.25 * np.sin((x - 2 * y) * (2 * np.pi / 37.0))
    elif kind == "oxford":
        pattern = 0.4 * np.sin(x * (2 * np.pi / 3.0)) * np.sin(y * (2 * np.pi / 3.0))
    elif kind == "leather":
        blot = rng.normal(0, 1, (size // 8, size // 8)).astype(np.float32)
        blot = np.asarray(Image.fromarray(((blot * 40) + 128).clip(0, 255).astype(np.uint8)).resize(
            (size, size), Image.BICUBIC).filter(ImageFilter.GaussianBlur(6)), np.float32) / 128.0 - 1.0
        pattern = 1.6 * blot
    else:
        pattern = np.zeros_like(x)
    return pattern, grain


def garment(job):
    size = job["size"]
    polys, parts, seams = _faces(job["npz"])
    palette = {int(k): tuple(v) for k, v in job["palette"].items()}
    base = Image.new("RGB", (size, size), tuple(palette.get(0, (128, 128, 128))))
    draw = ImageDraw.Draw(base)
    # Dilate each island by drawing thick outlines first, then the fills (no seam bleeding in mips).
    for poly, part in zip(polys, parts):
        col = palette.get(int(part), palette.get(0))
        pts = _px(poly, size)
        draw.line(pts + [pts[0]], fill=col, width=6)
    for poly, part in zip(polys, parts):
        col = palette.get(int(part), palette.get(0))
        draw.polygon(_px(poly, size), fill=col)
    img = np.asarray(base, np.float32)
    pattern, grain = _weave(size, job.get("weave", "twill"), job.get("seed", 3))
    amp = job.get("weave_amp", 0.035)
    img *= (1.0 + amp * pattern + job.get("grain_amp", 0.03) * grain)[..., None]
    out = Image.fromarray(img.clip(0, 255).astype(np.uint8))
    if len(seams) and job.get("seam_darken", 0.0) > 0:
        mask = Image.new("L", (size, size), 0)
        md = ImageDraw.Draw(mask)
        for u0, v0, u1, v1 in seams:
            md.line([(u0 * size, (1 - v0) * size), (u1 * size, (1 - v1) * size)], fill=255,
                    width=job.get("seam_width", 3))
        mask = np.asarray(mask.filter(ImageFilter.GaussianBlur(0.8)), np.float32) / 255.0
        arr = np.asarray(out, np.float32) * (1.0 - job["seam_darken"] * mask[..., None])
        out = Image.fromarray(arr.clip(0, 255).astype(np.uint8))
    out.save(job["out"])


def boots(job):
    src = Image.open(job["src"]).convert("RGB").resize((job["size"], job["size"]), Image.LANCZOS)
    arr = np.asarray(src, np.float32) / 255.0
    lum = arr @ np.array([0.299, 0.587, 0.114], np.float32)
    detail = lum / max(float(np.median(lum[lum > 0.02])), 1e-3)
    leather = np.array(job["leather"], np.float32)
    dyed = leather[None, None, :] * np.clip(0.55 + 0.55 * detail, 0.35, 2.2)[..., None]
    out = Image.fromarray(dyed.clip(0, 255).astype(np.uint8))
    draw = ImageDraw.Draw(out)
    polys, parts, _ = _faces(job["npz"])
    pal = {int(k): tuple(v) for k, v in job["palette"].items()}
    for poly, part in zip(polys, parts):
        if int(part) in pal:
            pts = _px(poly, job["size"])
            draw.line(pts + [pts[0]], fill=pal[int(part)], width=5)
            draw.polygon(pts, fill=pal[int(part)])
    arr = np.asarray(out, np.float32)
    pattern, grain = _weave(job["size"], "leather", 11)
    arr *= (1.0 + 0.05 * pattern + 0.02 * grain)[..., None]
    Image.fromarray(arr.clip(0, 255).astype(np.uint8)).save(job["out"])


def skin(job):
    src = Image.open(job["src"]).convert("RGB")
    size = job.get("size", 2048)
    src = src.resize((size, size), Image.LANCZOS)
    arr = np.asarray(src, np.float32) / 255.0
    lum = arr @ np.array([0.299, 0.587, 0.114], np.float32)
    broad = np.asarray(Image.fromarray((lum * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(24)),
                       np.float32) / 255.0
    detail = np.clip(lum / np.maximum(broad, 1e-3), 0.6, 1.4) ** 0.55
    target = np.array(job["tone"], np.float32) / 255.0
    # keep the original hue in strongly coloured features (lips), porcelain everywhere else
    chroma = arr - lum[..., None]
    graded = target[None, None, :] * detail[..., None] + chroma * job.get("keep_chroma", 0.55)
    img = Image.fromarray((graded.clip(0, 1) * 255).astype(np.uint8))
    img = img.filter(ImageFilter.GaussianBlur(job.get("soften", 1.6)))
    img.save(job["out"])


def eye(job):
    paint_anime_eye(job["out"], [dict(i) for i in job["irises"]], size=job.get("size", 1024),
                    palette={k: tuple(v) for k, v in job.get("palette", {}).items()})


def iris(job):
    """Iris disc texture for the anime eye mesh: the disc UV is the unit circle of the square."""
    paint_anime_eye(job["out"], [{"center": (0.5, 0.5), "radius": 0.485, "up": (0, 1), "right": (1, 0)}],
                    size=job.get("size", 512), palette={k: tuple(v) for k, v in job.get("palette", {}).items()},
                    catchlights=False)


def sclera(job):
    """Eye white: soft cool shadow cast by the upper lid (planar UV, v up), white below."""
    size = job.get("size", 256)
    v = 1.0 - (np.arange(size, dtype=np.float64) + 0.5) / size
    t = np.clip((v - job.get("shadow_from", 0.52)) / job.get("shadow_span", 0.22), 0.0, 1.0)
    t = t * t * (3 - 2 * t)
    white, shade = np.array(job["white"], float), np.array(job["shadow"], float)
    col = white[None, :] * (1 - t[:, None]) + shade[None, :] * t[:, None]
    img = np.broadcast_to(col[:, None, :], (size, size, 3))
    Image.fromarray(img.clip(0, 255).astype(np.uint8)).save(job["out"])


def main():
    jobs = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
    for job in jobs:
        {"garment": garment, "boots": boots, "skin": skin, "eye": eye, "iris": iris,
         "sclera": sclera}[job["kind"]](job)
        print("painted", job["out"])


if __name__ == "__main__":
    main()
