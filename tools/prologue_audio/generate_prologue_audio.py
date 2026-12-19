"""Rebuild the player score and spatial emitters from the Overhead trailer.

Run with Python, NumPy and FFmpeg. No rendered frames or local capture required.
The existing filenames are part of the Godot scene and QA contract.
"""
from __future__ import annotations

import math
import subprocess
import sys
import tempfile
import time
import wave
from pathlib import Path

import numpy as np

SR = 44100
SEED = 1900
BGM_SAMPLES = 1_628_308
REPO_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "assets" / "audio" / "prologue"
CAPTURE = REPO_ROOT / "tools" / "capture"
sys.path.insert(0, str(CAPTURE))
sys.dont_write_bytecode = True  # Keep generated caches out of the Godot resource tree.
from overhead_audio import sound


def trailer_layers():
    with tempfile.TemporaryDirectory() as tmp:
        work = Path(tmp)
        subprocess.run([sys.executable, str(CAPTURE / "mix_open_sky.py"),
                        "--out", tmp, "--audio-only", "--stems"], check=True)
        with np.load(work / "layers.npz") as archive:
            parts = dict(archive)
        sound(work, 6.6, parts)
        with wave.open(str(work / "release.wav"), "rb") as f:
            raw = np.frombuffer(f.readframes(f.getnframes()), "<i2").reshape(-1, 2)
        # Stop before the end card. Preserve the original stereo timing of the strokes.
        parts["pass"] = raw[115200:297600] / 32768.0
        parts["canvas"] = parts["canvas"][144000:240000]
    return {k: resample(v, 48000, SR) for k, v in parts.items()}


def unit(x):
    return x / np.max(np.abs(x))


def fade(x, seconds):
    n = round(seconds * SR)
    ramp = np.sin(np.linspace(0, np.pi / 2, n)) ** 2
    if x.ndim == 2:
        ramp = ramp[:, None]
    x = x.copy()
    x[:n] *= ramp
    x[-n:] *= ramp[::-1]
    return x


def score(parts, zone):
    # Overlap street air across the seam. All zones share the same musical clock.
    air = unit(fade(parts["street"], 0.6))
    bed = np.zeros((BGM_SAMPLES, 2))
    for i in range(5):
        start = round(i * BGM_SAMPLES / 5)
        bed[(start + np.arange(len(air))) % BGM_SAMPLES] += air
    phase = 2 * np.pi * np.arange(BGM_SAMPLES) / BGM_SAMPLES
    # Sustain the release chord in slow, overlapping swells, without its title bell.
    pad = np.zeros_like(bed)
    for i, hz in enumerate((146.83, 220, 293.66)):
        envelope = (0.5 + 0.5 * np.cos(phase * (i + 2) + 2 * i)) ** 2
        for side in (0, 1):
            cycles = round((hz + side * .31) * BGM_SAMPLES / SR)
            pad[:, side] += np.sin(cycles * phase + .12 * np.sin(18 * phase)) * envelope
    bed += (.13, .21, .28)[zone] * pad
    distant = unit(parts["canvas"])
    for at, gain in [(1.1, .85), (9.5, .54), (16.2, .75), (22.4, .5), (31, .78)]:
        start = round(at * SR)
        bed[start:start + len(distant)] += distant * gain * (.56, .88, .72)[zone]
    return fade(bed, .012)


def layers_for_game(parts):
    stroke = unit(parts["canvas"].mean(axis=1))
    wings = np.zeros(10 * SR)
    for at, gain in [(.1, 1), (2.56, .81), (5.02, .93), (7.6, .76)]:
        start = round(at * SR)
        wings[start:start + len(stroke)] += stroke * gain
    engine = parts["engine"][SR:7 * SR].mean(axis=1)
    wake = parts["wake"].mean(axis=1)
    # First gaze plays the actual flyover with the four cloth accents brought forward.
    launch = unit(parts["pass"].mean(axis=1))
    start = round(.6 * SR)
    launch[start:start + len(stroke)] += .68 * stroke
    return [
        ("prologue_bgm_alley_loop.wav", lambda: score(parts, 0), BGM_SAMPLES, 2, -12, True),
        ("prologue_bgm_skybridge_loop.wav", lambda: score(parts, 1), BGM_SAMPLES, 2, -12, True),
        ("prologue_bgm_bridge_tower_loop.wav", lambda: score(parts, 2), BGM_SAMPLES, 2, -12, True),
        ("airship_whistle_trigger.wav", lambda: fade(launch, .22), 167580, 1, -4, False),
        ("airship_boiler_chug_loop.wav", lambda: fade(engine, .45), 264600, 1, -14, True),
        ("airship_propeller_thump_loop.wav", lambda: wings, 441000, 1, -5, True),
        ("airship_rigging_wind_loop.wav", lambda: fade(wake, .4), 352800, 1, -10, True),
    ]


def resample(audio, source_rate, target_rate):
    channels = 1 if audio.ndim == 1 else audio.shape[1]
    result = subprocess.run(
        ["ffmpeg", "-v", "error", "-f", "f32le", "-ar", str(source_rate),
         "-ac", str(channels), "-i", "pipe:0", "-ar", str(target_rate),
         "-f", "f32le", "pipe:1"],
        input=audio.astype("<f4").tobytes(), stdout=subprocess.PIPE, check=True)
    return np.frombuffer(result.stdout, "<f4").reshape(-1, channels).astype(float)


def compute_true_peak_dbtp(audio: np.ndarray) -> float:
    """Compute 4x oversampled True Peak in dBTP."""
    peak = float(np.max(np.abs(resample(audio, SR, 4 * SR))))
    return 20.0 * math.log10(max(peak, 1e-12))


def soft_limit_and_normalize(
    audio: np.ndarray,
    target_dbtp: float,
    margin_db: float = 0.15,
) -> np.ndarray:
    """Remove DC, apply transparent soft-knee limiter, and normalize below target_dbtp."""
    if audio.ndim == 1:
        x = audio - np.mean(audio)
    else:
        x = audio - np.mean(audio, axis=0, keepdims=True)

    peak_raw = float(np.max(np.abs(x)))
    if peak_raw > 1e-12:
        x = x / peak_raw
    x = np.tanh(x * 1.15) / math.tanh(1.15)

    cur_dbtp = compute_true_peak_dbtp(x)
    desired_dbtp = target_dbtp - margin_db
    gain = 10.0 ** ((desired_dbtp - cur_dbtp) / 20.0)
    return x * gain


def write_wav_16bit_tpdf(
    path: Path,
    audio: np.ndarray,
    rng: np.random.Generator,
) -> dict[str, float | int]:
    """Apply TPDF dither, quantize to 16-bit PCM, write WAV, and return verification stats."""
    path.parent.mkdir(parents=True, exist_ok=True)
    x = np.asarray(audio, dtype=np.float64)
    n_channels = 1 if x.ndim == 1 else x.shape[1]

    u1 = rng.uniform(0.0, 1.0, size=x.shape)
    u2 = rng.uniform(0.0, 1.0, size=x.shape)
    dither = (u1 - u2) / 32768.0
    x_dithered = np.clip(x + dither, -1.0, 1.0)
    pcm = np.round(x_dithered * 32767.0).astype(np.int16)

    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(n_channels)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(pcm.tobytes())

    decoded = pcm.astype(np.float64) / 32768.0
    rms = float(np.sqrt(np.mean(decoded ** 2)))
    peak_dbtp = compute_true_peak_dbtp(decoded)
    if n_channels == 1:
        boundary_delta = float(abs(decoded[-1] - decoded[0]))
    else:
        boundary_delta = float(np.max(np.abs(decoded[-1] - decoded[0])))
    return {
        "samples": int(pcm.shape[0]),
        "channels": n_channels,
        "rms": rms,
        "peak_dbtp": peak_dbtp,
        "boundary_delta": boundary_delta,
    }


def main() -> None:
    t0 = time.perf_counter()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    print(f"Generating 7 prologue audio assets into {OUT_DIR} (seed={SEED})...")

    for idx, (filename, gen_fn, exp_samples, exp_ch, target_dbtp, is_loop) in enumerate(layers_for_game(trailer_layers()), start=1):
        t_start = time.perf_counter()
        audio = soft_limit_and_normalize(gen_fn(), target_dbtp)
        dither_rng = np.random.default_rng(SEED + 100 + idx)
        out_path = OUT_DIR / filename
        stats = write_wav_16bit_tpdf(out_path, audio, dither_rng)
        elapsed = time.perf_counter() - t_start

        assert stats["samples"] == exp_samples, f"{filename}: expected {exp_samples}, got {stats['samples']}"
        assert stats["channels"] == exp_ch, f"{filename}: expected {exp_ch}ch, got {stats['channels']}ch"
        assert stats["rms"] > 1e-4, f"{filename}: near-zero RMS {stats['rms']}"
        assert stats["peak_dbtp"] <= target_dbtp, (
            f"{filename}: peak {stats['peak_dbtp']:.2f} dBTP exceeds target {target_dbtp:.2f} dBTP"
        )
        if is_loop:
            assert stats["boundary_delta"] < 0.01, (
                f"{filename}: loop boundary delta {stats['boundary_delta']:.6f} >= 0.01"
            )

        rms_db = 20.0 * math.log10(max(stats["rms"], 1e-12))
        print(
            f"  [{idx}/7] {filename:<36s} | {stats['channels']}ch | {stats['samples']:>9d} smp "
            f"| RMS {rms_db:6.2f} dBFS | Peak {stats['peak_dbtp']:6.2f} dBTP (<= {target_dbtp:5.1f}) "
            f"| Seam {stats['boundary_delta']:.6f} | {elapsed:.2f}s"
        )

    total = time.perf_counter() - t0
    print(f"All 7 WAV files generated and verified in {total:.2f}s.")


if __name__ == "__main__":
    main()
