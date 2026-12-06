#!/usr/bin/env python3
"""10-viewpoint visual screenshot capture & audit pipeline for CitadelLevel.

Runs `res://tools/capture/capture_citadel_10views.gd` via `xvfb-run -a`, trying
software Vulkan (Lavapipe) first and falling back to `--rendering-driver opengl3`
(`gl_compatibility` + software Mesa) if Vulkan fails.

Computes per-view luminance, contrast, detail, and color-diversity metrics using
Pillow + NumPy, stitches a labeled 2x5 contact sheet to
`.runtime/citadel_audit/contact_sheet_10.png`, and prints a JSON report.
"""

from __future__ import annotations

import argparse
import json
import math
import os
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUT_DIR = REPO_ROOT / ".runtime" / "citadel_audit"
DEFAULT_SCRIPT = "res://tools/capture/capture_citadel_10views.gd"
LAVAPIPE_ICD = "/usr/share/vulkan/icd.d/lvp_icd.x86_64.json"
CONTACT_SHEET_NAME = "contact_sheet_10.png"

TEMP_AND_VIDEO_EXTS = {
    ".mp4", ".mkv", ".avi", ".ogv", ".webm", ".mov",
    ".tmp", ".temp", ".part", ".yuv", ".raw", ".ppm", ".bmp",
}

VIEW_LABELS: dict[str, str] = {
    "v01_f2_room302_hearth": "F2 Room 302 Hearth",
    "v02_f2_room304_cyan": "F2 Room 304 Cyan & Hale",
    "v03_f2_atrium_overlook": "F2 Atrium Overlook",
    "v04_dark_stairwell_portal": "Dark Stairwell Portal",
    "v05_f1_gatehouse_overhang": "F1 Gatehouse Overhang",
    "v06_f1_liftside_hub": "F1 Liftside Safe Hub",
    "v07_f15_dining_terrace": "F1.5 Dining Terrace",
    "v08_f25_lgap_drop": "F2.5 L-Gap Drop",
    "v09_b1_pipe_maze": "B1 Boiler Pipe Maze",
    "v10_birdseye_cutaway": "Bird's-Eye Cutaway",
}

# Audit thresholds
MIN_MEAN_LUMINANCE = 0.04
MAX_MEAN_LUMINANCE = 0.92
MIN_CONTRAST_STD = 0.045
MIN_DETAIL_SCORE = 0.03
MIN_COLOR_DIVERSITY = 0.14
MAX_SKY_GRAY_FLAT_TOP_RATIO = 0.40


def find_godot_binary(explicit: str | None = None) -> str | None:
    """Resolve the Godot 4.7.2 Linux binary from CLI arg, env vars, or known paths."""
    candidates: list[str] = []
    if explicit:
        candidates.append(explicit)
    for env_key in ("GODOT", "DV_GODOT"):
        val = os.environ.get(env_key)
        if val:
            candidates.append(val)

    home = Path.home()
    candidates.extend([
        str(REPO_ROOT.parent / "software" / "Godot_v4.7.2-stable_mono_linux_x86_64" / "Godot_v4.7.2-stable_mono_linux_x86_64"),
        str(home / ".local/godot-4.7.2-mono/Godot_v4.7.2-stable_mono_linux_x86_64"),
        str(home / ".local/opt/godot/Godot_v4.7.2-stable_mono_linux_x86_64/Godot_v4.7.2-stable_mono_linux_x86_64"),
        "/home/spark/godot_472/Godot_v4.7.2-stable_mono_linux_x86_64/Godot_v4.7.2-stable_mono_linux_x86_64",
        str(home / ".local/godot/Godot_v4.7.2-stable_mono_linux_x86_64/Godot_v4.7.2-stable_mono_linux_x86_64"),
        str(home / ".local/godot/godot"),
        str(home / ".local/bin/godot472"),
        str(home / ".local/bin/godot"),
        str(home / "godot/Godot_v4.7.2-stable_mono_linux_x86_64/Godot_v4.7.2-stable_mono_linux_x86_64"),
        shutil.which("godot") or "",
        shutil.which("godot4") or "",
    ])

    for cand in candidates:
        if cand and Path(cand).is_file():
            return cand
    return None


def build_base_env() -> dict[str, str]:
    """Build subprocess environment with .NET paths when available."""
    env = os.environ.copy()
    extra_paths: list[str] = []
    for dotnet_dir in (
        REPO_ROOT.parent / "software" / "dotnet",
        Path.home() / ".dotnet",
    ):
        if dotnet_dir.is_dir():
            extra_paths.append(str(dotnet_dir))
            env.setdefault("DOTNET_ROOT", str(dotnet_dir))
    if extra_paths:
        env["PATH"] = ":".join(extra_paths) + ":" + env.get("PATH", "")
    return env


def cleanup_temp_and_videos(out_dir: Path, remove_pngs: bool = False) -> None:
    """Remove temporary/video files (and optionally stale PNGs) from out_dir."""
    if not out_dir.exists():
        return
    for item in out_dir.iterdir():
        if item.is_dir():
            shutil.rmtree(item, ignore_errors=True)
            continue
        suffix = item.suffix.lower()
        if suffix in TEMP_AND_VIDEO_EXTS or (remove_pngs and suffix == ".png"):
            item.unlink(missing_ok=True)


def list_captured_pngs(out_dir: Path) -> list[Path]:
    """Return sorted captured PNG paths, excluding the generated contact sheet."""
    if not out_dir.exists():
        return []
    return sorted(
        p for p in out_dir.glob("*.png")
        if p.is_file() and p.name != CONTACT_SHEET_NAME
    )


def run_godot_capture(
    godot_bin: str,
    script_res: str,
    out_dir: Path,
    resolution: str,
    timeout_sec: int,
    extra_args: list[str],
    use_opengl3: bool,
) -> tuple[bool, int, str]:
    """Run Godot under xvfb-run with either Lavapipe Vulkan or OpenGL3 fallback."""
    xvfb = shutil.which("xvfb-run")
    if not xvfb:
        return False, -1, "xvfb-run not found in PATH"

    env = build_base_env()
    w_str, h_str = (resolution.split("x", 1) + ["540"])[:2]
    screen_spec = f"-screen 0 {w_str}x{h_str}x24"

    cmd = [
        xvfb,
        "-a",
        "-s",
        screen_spec,
        godot_bin,
        "--path",
        str(REPO_ROOT),
        "--audio-driver",
        "Dummy",
        "--windowed",
        "--resolution",
        resolution,
    ]

    if use_opengl3:
        env["LIBGL_ALWAYS_SOFTWARE"] = "1"
        env.pop("VK_ICD_FILENAMES", None)
        cmd.extend(["--rendering-driver", "opengl3", "--rendering-method", "gl_compatibility"])
    else:
        env["VK_ICD_FILENAMES"] = LAVAPIPE_ICD
        env["MESA_VK_DEVICE_SELECT"] = "llvmpipe"

    cmd.extend(["-s", script_res])
    if extra_args:
        cmd.append("--")
        cmd.extend(extra_args)

    try:
        proc = subprocess.run(
            cmd,
            cwd=str(REPO_ROOT),
            env=env,
            capture_output=True,
            text=True,
            timeout=timeout_sec,
        )
    except subprocess.TimeoutExpired:
        return False, -2, f"Godot capture timed out after {timeout_sec}s"
    except OSError as exc:
        return False, -3, f"Failed to launch Godot: {exc}"

    stderr_tail = (proc.stderr or "").strip()[-400:]
    ok = proc.returncode == 0 and len(list_captured_pngs(out_dir)) > 0
    return ok, proc.returncode, stderr_tail


def inspect_png(path: Path) -> dict[str, Any]:
    """Compute luminance, contrast, detail, dynamic range, and color diversity metrics."""
    with Image.open(path) as raw:
        im = raw.convert("RGB")
        width, height = im.size
        arr = np.asarray(im, dtype=np.float64) / 255.0

    # Rec. 709 luminance
    lum = 0.2126 * arr[..., 0] + 0.7152 * arr[..., 1] + 0.0722 * arr[..., 2]
    mean_luminance = float(lum.mean())
    contrast_std = float(lum.std())
    p05, p95 = np.percentile(lum, [5.0, 95.0])
    dynamic_range = float(p95 - p05)

    # Architectural detail score via Sobel-like gradient magnitude on luminance
    gx = np.abs(np.diff(lum, axis=1, prepend=lum[:, :1]))
    gy = np.abs(np.diff(lum, axis=0, prepend=lum[:1, :]))
    grad_mag = np.sqrt(gx * gx + gy * gy)
    detail_score = float(np.clip(grad_mag.mean() * 8.0, 0.0, 1.0))
    edge_density = float((grad_mag > 0.04).mean())

    # Flat gray sky leak detector in top 15% strip (skipped as an error for exterior birdseye)
    top_h = max(2, int(round(height * 0.15)))
    top_rgb = arr[:top_h, :, :]
    top_lum = lum[:top_h, :]
    chroma = top_rgb.max(axis=-1) - top_rgb.min(axis=-1)
    is_gray = (chroma < 0.08) & (top_lum >= 0.28) & (top_lum <= 0.88)
    top_grad = gx[:top_h, :] + gy[:top_h, :]
    sky_gray_flat_top_ratio = float((is_gray & (top_grad < 0.025)).mean())

    # Color diversity: normalized Shannon entropy over 6x6x6 RGB histogram (216 bins)
    q = np.clip((arr * 6.0).astype(np.int32), 0, 5)
    bins = (q[..., 0] * 36 + q[..., 1] * 6 + q[..., 2]).ravel()
    counts = np.bincount(bins, minlength=216).astype(np.float64)
    probs = counts / max(counts.sum(), 1.0)
    nz = probs[probs > 0.0]
    entropy = float(-np.sum(nz * np.log2(nz)))
    color_diversity = entropy / math.log2(216.0)

    stem = path.stem
    is_exterior_overview = "birdseye" in stem or "cutaway" in stem

    issues: list[str] = []
    if mean_luminance < MIN_MEAN_LUMINANCE:
        issues.append("too_dark")
    elif mean_luminance > MAX_MEAN_LUMINANCE:
        issues.append("overexposed")
    if contrast_std < MIN_CONTRAST_STD:
        issues.append("low_contrast")
    if detail_score < MIN_DETAIL_SCORE:
        issues.append("low_detail")
    if color_diversity < MIN_COLOR_DIVERSITY:
        issues.append("low_color_diversity")
    if (not is_exterior_overview) and sky_gray_flat_top_ratio >= MAX_SKY_GRAY_FLAT_TOP_RATIO:
        issues.append("sky_gray_leak")

    return {
        "name": path.name,
        "label": VIEW_LABELS.get(stem, stem),
        "width": width,
        "height": height,
        "mean_luminance": round(mean_luminance, 4),
        "contrast_std": round(contrast_std, 4),
        "dynamic_range": round(dynamic_range, 4),
        "detail_score": round(detail_score, 4),
        "edge_density": round(edge_density, 4),
        "color_diversity": round(color_diversity, 4),
        "sky_gray_flat_top_ratio": round(sky_gray_flat_top_ratio, 4),
        "ok": len(issues) == 0,
        "issues": issues,
    }


def load_font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont | ImageFont.ImageFont:
    """Load a crisp TrueType font if available, falling back to Pillow default."""
    font_candidates = (
        [
            "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
            "/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf",
        ]
        if bold
        else [
            "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
            "/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
        ]
    )
    for fp in font_candidates:
        if os.path.isfile(fp):
            try:
                return ImageFont.truetype(fp, size=size)
            except OSError:
                pass
    return ImageFont.load_default()


def build_contact_sheet(
    png_paths: list[Path],
    metrics: list[dict[str, Any]],
    out_path: Path,
    renderer: str,
    overall_ok: bool,
    cols: int = 5,
) -> Path:
    """Stitch captured views into a labeled 2x5 contact sheet PNG."""
    n = len(png_paths)
    cols = max(1, min(cols, max(1, n)))
    rows = max(2, math.ceil(n / cols)) if n >= 6 else math.ceil(n / cols)

    tile_w, tile_h = 480, 270
    label_h = 48
    pad = 12
    banner_h = 46

    sheet_w = pad + cols * (tile_w + pad)
    sheet_h = banner_h + pad + rows * (tile_h + label_h + pad)

    canvas = Image.new("RGB", (sheet_w, sheet_h), (18, 20, 24))
    draw = ImageDraw.Draw(canvas)
    font_title = load_font(18, bold=True)
    font_label = load_font(13, bold=True)
    font_meta = load_font(11, bold=False)

    banner_bg = (24, 56, 40) if overall_ok else (76, 28, 28)
    draw.rectangle([(0, 0), (sheet_w, banner_h)], fill=banner_bg)
    status_str = "PASS" if overall_ok else "FAIL"
    banner_text = (
        f"Citadel 10-View Visual Audit ({rows}x{cols})  |  "
        f"{n} views  |  renderer: {renderer}  |  {status_str}"
    )
    draw.text((pad, 13), banner_text, fill=(244, 246, 250), font=font_title)

    for idx, (png_path, m) in enumerate(zip(png_paths, metrics)):
        r = idx // cols
        c = idx % cols
        x0 = pad + c * (tile_w + pad)
        y0 = banner_h + pad + r * (tile_h + label_h + pad)

        hdr_bg = (30, 36, 44) if m["ok"] else (68, 30, 32)
        draw.rectangle([(x0, y0), (x0 + tile_w, y0 + label_h)], fill=hdr_bg)

        badge = "OK" if m["ok"] else "WARN"
        badge_color = (110, 232, 148) if m["ok"] else (255, 118, 118)
        title_str = f"{idx + 1:02d}. {m['label']}"
        draw.text((x0 + 8, y0 + 5), title_str[:42], fill=(242, 244, 248), font=font_label)
        draw.text((x0 + tile_w - 48, y0 + 5), badge, fill=badge_color, font=font_label)

        meta_line = (
            f"L:{m['mean_luminance']:.2f}  C:{m['contrast_std']:.2f}  "
            f"Det:{m['detail_score']:.2f}  Edge:{m['edge_density'] * 100:.0f}%  "
            f"Div:{m['color_diversity']:.2f}"
        )
        if m["issues"]:
            meta_line += f"  [{','.join(m['issues'])}]"
        draw.text((x0 + 8, y0 + 26), meta_line[:64], fill=(196, 204, 214), font=font_meta)

        with Image.open(png_path) as raw:
            thumb = raw.convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
        canvas.paste(thumb, (x0, y0 + label_h))

        border_color = (62, 72, 86) if m["ok"] else (212, 78, 78)
        draw.rectangle(
            [(x0, y0), (x0 + tile_w - 1, y0 + label_h + tile_h - 1)],
            outline=border_color,
            width=1,
        )

    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, format="PNG", optimize=True)
    return out_path


def main() -> int:
    ap = argparse.ArgumentParser(
        description="Run Citadel 10-viewpoint Godot capture, compute PIL metrics, and stitch 2x5 contact sheet."
    )
    ap.add_argument("--godot", type=str, default=None, help="Path to Godot 4.7.2 Linux binary")
    ap.add_argument("--script", type=str, default=DEFAULT_SCRIPT, help="Godot capture script res:// path")
    ap.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR, help="Screenshot output directory")
    ap.add_argument("--resolution", type=str, default="960x540", help="Capture viewport resolution WxH")
    ap.add_argument("--seed", type=int, default=1900, help="CitadelLevel run_seed")
    ap.add_argument("--timeout", type=int, default=240, help="Per-attempt Godot timeout in seconds")
    ap.add_argument("--skip-capture", action="store_true", help="Inspect existing PNGs without running Godot")
    ap.add_argument("--min-views", type=int, default=10, help="Minimum expected PNG views for ok=true")
    ap.add_argument("--cols", type=int, default=5, help="Contact sheet columns (default 5 -> 2x5 for 10 views)")
    args, extra_args = ap.parse_known_args()
    if extra_args and extra_args[0] == "--":
        extra_args = extra_args[1:]

    out_dir: Path = args.out_dir
    out_dir.mkdir(parents=True, exist_ok=True)

    capture_args = [f"--out={out_dir}", f"--seed={args.seed}", *extra_args]
    errors: list[str] = []
    renderer = "skipped"

    try:
        if not args.skip_capture:
            cleanup_temp_and_videos(out_dir, remove_pngs=True)
            godot_bin = find_godot_binary(args.godot)
            if not godot_bin:
                errors.append("Godot binary not found (set --godot or GODOT env var)")
                renderer = "failed"
            else:
                # 1. Try software Vulkan via Lavapipe
                ok_vk, rc_vk, err_vk = run_godot_capture(
                    godot_bin=godot_bin,
                    script_res=args.script,
                    out_dir=out_dir,
                    resolution=args.resolution,
                    timeout_sec=args.timeout,
                    extra_args=capture_args,
                    use_opengl3=False,
                )
                if ok_vk:
                    renderer = "vulkan_lavapipe"
                else:
                    cleanup_temp_and_videos(out_dir, remove_pngs=True)
                    ok_gl, rc_gl, err_gl = run_godot_capture(
                        godot_bin=godot_bin,
                        script_res=args.script,
                        out_dir=out_dir,
                        resolution=args.resolution,
                        timeout_sec=args.timeout,
                        extra_args=capture_args,
                        use_opengl3=True,
                    )
                    if ok_gl:
                        renderer = "opengl3_fallback"
                    else:
                        renderer = "failed"
                        errors.append(f"vulkan_lavapipe failed (rc={rc_vk}): {err_vk}")
                        errors.append(f"opengl3_fallback failed (rc={rc_gl}): {err_gl}")

        png_paths = list_captured_pngs(out_dir)
        views = [inspect_png(p) for p in png_paths]
        failed_views = [v["name"] for v in views if not v["ok"]]

        if len(views) < args.min_views:
            errors.append(f"captured {len(views)} view(s), expected at least {args.min_views}")

        overall_ok = (len(errors) == 0) and (len(failed_views) == 0) and (len(views) >= args.min_views)

        contact_sheet_rel: str | None = None
        if png_paths:
            sheet_path = build_contact_sheet(
                png_paths=png_paths,
                metrics=views,
                out_path=out_dir / CONTACT_SHEET_NAME,
                renderer=renderer,
                overall_ok=overall_ok,
                cols=args.cols,
            )
            try:
                contact_sheet_rel = str(sheet_path.relative_to(REPO_ROOT))
            except ValueError:
                contact_sheet_rel = str(sheet_path)

        report: dict[str, Any] = {
            "ok": overall_ok,
            "renderer": renderer,
            "view_count": len(views),
            "failed_views": failed_views,
            "contact_sheet": contact_sheet_rel,
            "views": views,
        }
        if errors:
            report["errors"] = errors

        print(json.dumps(report, separators=(",", ":")))
        return 0 if overall_ok else 1
    finally:
        cleanup_temp_and_videos(out_dir, remove_pngs=False)


if __name__ == "__main__":
    sys.exit(main())
