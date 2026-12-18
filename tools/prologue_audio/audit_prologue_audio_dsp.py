#!/usr/bin/env python3
"""Deep DSP & mastering audit for all 7 Prologue audio WAV assets.

Pure Python 3 + stdlib (wave, json, argparse, math) + numpy.
Audits:
  - Peak dBFS, RMS dBFS, Crest Factor (dB), DC offset, clipped samples (>= 0.999)
  - Loop-seam delta (|last - first| <= 0.002) for all 6 looping assets
  - BGM limiter ceiling check (<= -3.8 dBFS)
  - Worst-case combined mix peak (equal-power BGM crossfade + whistle + boiler + propeller + wind)
"""

from __future__ import annotations

import argparse
import json
import math
import os
import sys
import wave
from dataclasses import asdict, dataclass

import numpy as np

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AUDIO_DIR = os.path.join(REPO_ROOT, "assets", "audio", "prologue")

ASSET_SPECS = [
    # (filename, kind, expected_channels, expected_frames, is_loop)
    ("prologue_bgm_alley_loop.wav",        "BGM", 2, 1_628_308, True),
    ("prologue_bgm_skybridge_loop.wav",    "BGM", 2, 1_628_308, True),
    ("prologue_bgm_bridge_tower_loop.wav", "BGM", 2, 1_628_308, True),
    ("airship_whistle_trigger.wav",        "SFX", 1,   167_580, False),
    ("airship_boiler_chug_loop.wav",       "SFX", 1,   264_600, True),
    ("airship_propeller_thump_loop.wav",   "SFX", 1,   441_000, True),
    ("airship_rigging_wind_loop.wav",      "SFX", 1,   352_800, True),
]

DC_OFFSET_LIMIT = 0.002
CLIP_THRESHOLD = 0.999
SEAM_DELTA_LIMIT = 0.002
BGM_PEAK_CEILING_DBFS = -3.8


def lin_to_dbfs(val: float) -> float:
    if val <= 1e-12:
        return -120.0
    return 20.0 * math.log10(val)


def load_wav_float(path: str) -> tuple[np.ndarray, int, int, int]:
    """Load 16-bit PCM WAV as float64 array of shape (n_frames, n_channels) in [-1.0, 1.0]."""
    with wave.open(path, "rb") as wf:
        ch = wf.getnchannels()
        sr = wf.getframerate()
        sw = wf.getsampwidth()
        nf = wf.getnframes()
        raw = wf.readframes(nf)
    if sw != 2:
        raise ValueError(f"Expected 16-bit PCM (sampwidth=2), got {sw} in {path}")
    pcm = np.frombuffer(raw, dtype="<i2").astype(np.float64) / 32768.0
    pcm = pcm.reshape((-1, ch))
    return pcm, ch, sr, sw


@dataclass
class AssetAudit:
    filename: str
    kind: str
    channels: int
    sample_rate: int
    frames: int
    duration_s: float
    is_loop: bool
    peak_lin: float
    peak_dbfs: float
    rms_dbfs: float
    crest_db: float
    dc_offset: float
    clipped_samples: int
    seam_delta: float | None
    issues: list[str]
    warnings: list[str]


def audit_single(filename: str, kind: str, exp_ch: int, exp_frames: int, is_loop: bool) -> tuple[AssetAudit, np.ndarray]:
    path = os.path.join(AUDIO_DIR, filename)
    if not os.path.isfile(path):
        raise FileNotFoundError(f"Missing audio asset: {path}")

    samples, ch, sr, _sw = load_wav_float(path)
    frames = int(samples.shape[0])
    dur = frames / float(sr)

    peak_lin = float(np.max(np.abs(samples)))
    peak_dbfs = lin_to_dbfs(peak_lin)
    rms_lin = float(np.sqrt(np.mean(samples ** 2)))
    rms_dbfs = lin_to_dbfs(rms_lin)
    crest_db = peak_dbfs - rms_dbfs
    dc_offset = float(np.max(np.abs(np.mean(samples, axis=0))))
    clipped = int(np.sum(np.abs(samples) >= CLIP_THRESHOLD))
    seam_delta = float(np.max(np.abs(samples[-1] - samples[0]))) if is_loop else None

    issues: list[str] = []
    warnings: list[str] = []

    if ch != exp_ch:
        issues.append(f"channels={ch} (expected {exp_ch})")
    if sr != 44100:
        issues.append(f"sample_rate={sr} (expected 44100)")
    if frames != exp_frames:
        issues.append(f"frames={frames} (expected {exp_frames})")
    if dc_offset >= DC_OFFSET_LIMIT:
        issues.append(f"dc_offset={dc_offset:.6f} >= {DC_OFFSET_LIMIT}")
    if clipped > 0:
        issues.append(f"clipped_samples={clipped}")
    if is_loop and seam_delta is not None and seam_delta > SEAM_DELTA_LIMIT:
        issues.append(f"seam_delta={seam_delta:.6f} > {SEAM_DELTA_LIMIT}")
    if kind == "BGM" and peak_dbfs > BGM_PEAK_CEILING_DBFS:
        issues.append(f"bgm_peak={peak_dbfs:.2f} dBFS > {BGM_PEAK_CEILING_DBFS} dBFS ceiling")

    return (
        AssetAudit(
            filename=filename,
            kind=kind,
            channels=ch,
            sample_rate=sr,
            frames=frames,
            duration_s=dur,
            is_loop=is_loop,
            peak_lin=peak_lin,
            peak_dbfs=peak_dbfs,
            rms_dbfs=rms_dbfs,
            crest_db=crest_db,
            dc_offset=dc_offset,
            clipped_samples=clipped,
            seam_delta=seam_delta,
            issues=issues,
            warnings=warnings,
        ),
        samples,
    )


def tile_to_length(mono: np.ndarray, target_len: int) -> np.ndarray:
    """Tile a (N, 1) mono signal to (target_len, 2) stereo."""
    n = mono.shape[0]
    reps = (target_len + n - 1) // n
    tiled = np.tile(mono, (reps, 1))[:target_len]
    return np.repeat(tiled, 2, axis=1)


def compute_mix_headroom(loaded: dict[str, np.ndarray]) -> dict[str, object]:
    bgm_alley = loaded["prologue_bgm_alley_loop.wav"]
    bgm_sky = loaded["prologue_bgm_skybridge_loop.wav"]
    bgm_tower = loaded["prologue_bgm_bridge_tower_loop.wav"]
    n_len = bgm_alley.shape[0]

    whistle = loaded["airship_whistle_trigger.wav"]
    boiler = loaded["airship_boiler_chug_loop.wav"]
    prop = loaded["airship_propeller_thump_loop.wav"]
    wind = loaded["airship_rigging_wind_loop.wav"]

    # Equal-power mid-crossfade BGM pairs (exact PrologueBgmController curves)
    inv_s2 = 1.0 / math.sqrt(2.0)
    inv_s3 = 1.0 / math.sqrt(3.0)
    bgm_mid_12 = inv_s2 * bgm_alley + inv_s2 * bgm_sky
    bgm_mid_23 = inv_s2 * bgm_sky + inv_s2 * bgm_tower
    bgm_mid_123 = inv_s3 * bgm_alley + inv_s3 * bgm_sky + inv_s3 * bgm_tower

    bgm_peaks = {
        "mid_alley_skybridge_dbfs": lin_to_dbfs(float(np.max(np.abs(bgm_mid_12)))),
        "mid_skybridge_tower_dbfs": lin_to_dbfs(float(np.max(np.abs(bgm_mid_23)))),
        "equal_power_3way_dbfs": lin_to_dbfs(float(np.max(np.abs(bgm_mid_123)))),
    }
    worst_bgm = bgm_mid_12 if bgm_peaks["mid_alley_skybridge_dbfs"] >= bgm_peaks["mid_skybridge_tower_dbfs"] else bgm_mid_23
    if bgm_peaks["equal_power_3way_dbfs"] > max(bgm_peaks["mid_alley_skybridge_dbfs"], bgm_peaks["mid_skybridge_tower_dbfs"]):
        worst_bgm = bgm_mid_123

    # Align whistle peak with worst BGM peak to simulate true worst-case simultaneous transient
    bgm_peak_idx = int(np.argmax(np.max(np.abs(worst_bgm), axis=1)))
    whistle_peak_idx = int(np.argmax(np.abs(whistle[:, 0])))
    whistle_bed = np.zeros((n_len, 2), dtype=np.float64)
    start_idx = max(0, min(n_len - whistle.shape[0], bgm_peak_idx - whistle_peak_idx))
    whistle_bed[start_idx : start_idx + whistle.shape[0]] = np.repeat(whistle, 2, axis=1)

    boiler_bed = tile_to_length(boiler, n_len)
    prop_bed = tile_to_length(prop, n_len)
    wind_bed = tile_to_length(wind, n_len)

    # Scenario A: Unity-gain time-aligned simultaneous mix (0 dB all stems & all 4 SFX)
    mix_unity = worst_bgm + whistle_bed + boiler_bed + prop_bed + wind_bed
    mix_unity_peak_lin = float(np.max(np.abs(mix_unity)))
    mix_unity_peak_dbfs = lin_to_dbfs(mix_unity_peak_lin)
    mix_unity_clipped = int(np.sum(np.abs(mix_unity) >= 1.0))

    # Scenario B: Theoretical absolute worst-case scalar peak sum (all peaks constructively aligned)
    bgm_max_lin = float(np.max(np.abs(worst_bgm)))
    sfx_sum_lin = (
        float(np.max(np.abs(whistle)))
        + float(np.max(np.abs(boiler)))
        + float(np.max(np.abs(prop)))
        + float(np.max(np.abs(wind)))
    )
    scalar_sum_lin = bgm_max_lin + sfx_sum_lin
    scalar_sum_dbfs = lin_to_dbfs(scalar_sum_lin)

    # Scenario C: Runtime controller mix (PrologueBgmController MASTER_VOLUME_DB=-6.0 dB +
    # WingedAirshipAudioController base volumes & inverse-square attenuation at closest S1 distance ~27m,
    # unit_size=14m for whistle & 12m for loops: atten = unit_size / dist)
    def db2lin(db: float) -> float:
        return 10.0 ** (db / 20.0)

    bgm_rt_gain = db2lin(-6.0)
    # Closest player-to-airship distance at S1 spawn: ||(-2.5,27.5,-24) - (0,1.65,-2)|| = 34.0m
    # Also evaluate close pass at 20.0m (worst-case near flyover)
    dist_close = 20.0
    g_whistle = db2lin(-2.0) * min(1.0, 14.0 / dist_close)
    g_boiler = db2lin(-6.0) * min(1.0, 12.0 / dist_close)
    g_prop = db2lin(-7.0) * min(1.0, 12.0 / dist_close)
    g_wind = db2lin(-9.0) * min(1.0, 12.0 / dist_close)

    mix_runtime = (
        bgm_rt_gain * worst_bgm
        + g_whistle * whistle_bed
        + g_boiler * boiler_bed
        + g_prop * prop_bed
        + g_wind * wind_bed
    )
    mix_runtime_peak_lin = float(np.max(np.abs(mix_runtime)))
    mix_runtime_peak_dbfs = lin_to_dbfs(mix_runtime_peak_lin)

    runtime_scalar_lin = (
        bgm_rt_gain * bgm_max_lin
        + g_whistle * float(np.max(np.abs(whistle)))
        + g_boiler * float(np.max(np.abs(boiler)))
        + g_prop * float(np.max(np.abs(prop)))
        + g_wind * float(np.max(np.abs(wind)))
    )
    runtime_scalar_dbfs = lin_to_dbfs(runtime_scalar_lin)

    return {
        "bgm_crossfade_peaks": bgm_peaks,
        "unity_mix_peak_lin": mix_unity_peak_lin,
        "unity_mix_peak_dbfs": mix_unity_peak_dbfs,
        "unity_mix_clipped_samples": mix_unity_clipped,
        "unity_scalar_sum_lin": scalar_sum_lin,
        "unity_scalar_sum_dbfs": scalar_sum_dbfs,
        "runtime_20m_mix_peak_lin": mix_runtime_peak_lin,
        "runtime_20m_mix_peak_dbfs": mix_runtime_peak_dbfs,
        "runtime_20m_scalar_sum_dbfs": runtime_scalar_dbfs,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Prologue Audio DSP & Headroom Audit")
    parser.add_argument("--strict", action="store_true", help="Exit non-zero on any DSP issue")
    parser.add_argument("--json", action="store_true", help="Print JSON report")
    args = parser.parse_args()

    audits: list[AssetAudit] = []
    loaded: dict[str, np.ndarray] = {}
    for filename, kind, exp_ch, exp_frames, is_loop in ASSET_SPECS:
        a, samples = audit_single(filename, kind, exp_ch, exp_frames, is_loop)
        audits.append(a)
        loaded[filename] = samples

    mix = compute_mix_headroom(loaded)
    total_issues = sum(len(a.issues) for a in audits)

    if args.json:
        print(json.dumps({"assets": [asdict(a) for a in audits], "mix_headroom": mix}, indent=2))
        return 1 if (args.strict and total_issues > 0) else 0

    print("=" * 116)
    print("PROLOGUE AUDIO DSP & MASTERING AUDIT (assets/audio/prologue/*.wav)")
    print("=" * 116)
    hdr = (
        f"{'Asset':36s} {'Type':4s} {'Ch':2s} {'Dur(s)':7s} {'Peak(dBFS)':10s} "
        f"{'RMS(dBFS)':10s} {'Crest(dB)':9s} {'DC Off':9s} {'Clip':5s} {'SeamΔ':9s} {'Status'}"
    )
    print(hdr)
    print("-" * 116)
    for a in audits:
        seam_str = f"{a.seam_delta:.6f}" if a.seam_delta is not None else "   N/A   "
        status = "PASS" if not a.issues else "FAIL: " + "; ".join(a.issues)
        print(
            f"{a.filename:36s} {a.kind:4s} {a.channels:2d} {a.duration_s:7.3f} "
            f"{a.peak_dbfs:10.2f} {a.rms_dbfs:10.2f} {a.crest_db:9.2f} "
            f"{a.dc_offset:9.6f} {a.clipped_samples:5d} {seam_str:>9s} {status}"
        )

    print("-" * 116)
    print("\nCOMBINED MIX HEADROOM ANALYSIS:")
    bp = mix["bgm_crossfade_peaks"]
    print(f"  BGM Mid-Crossfade (Alley + Skybridge, equal-power 1/√2):  {bp['mid_alley_skybridge_dbfs']:+.2f} dBFS")
    print(f"  BGM Mid-Crossfade (Skybridge + Tower, equal-power 1/√2):  {bp['mid_skybridge_tower_dbfs']:+.2f} dBFS")
    print(f"  BGM 3-Way Equal-Power (1/√3 each):                        {bp['equal_power_3way_dbfs']:+.2f} dBFS")
    print(
        f"  Unity-Gain Worst-Case Simultaneous Mix (0 dB all 7):      "
        f"{mix['unity_mix_peak_dbfs']:+.2f} dBFS (lin={mix['unity_mix_peak_lin']:.4f}, clipped={mix['unity_mix_clipped_samples']})"
    )
    print(
        f"  Unity-Gain Theoretical Constructive Peak Sum:             "
        f"{mix['unity_scalar_sum_dbfs']:+.2f} dBFS (lin={mix['unity_scalar_sum_lin']:.4f})"
    )
    print(
        f"  In-Game Runtime Mix @ 20m Close Flyover (actual gains):   "
        f"{mix['runtime_20m_mix_peak_dbfs']:+.2f} dBFS (lin={mix['runtime_20m_mix_peak_lin']:.4f}, "
        f"constructive sum={mix['runtime_20m_scalar_sum_dbfs']:+.2f} dBFS)"
    )

    print("\nSUMMARY:")
    print(f"  Assets audited: {len(audits)}/7 | Per-asset DSP failures: {total_issues}")
    if total_issues == 0:
        print("  Per-asset DSP contract (Peak/RMS/DC/Clip/Seam/BGM<-3.8dBFS): PASS")
    else:
        print("  Per-asset DSP contract: FAIL")

    if mix["runtime_20m_mix_peak_dbfs"] < 0.0:
        print(f"  In-game runtime mix headroom (@ 20m close flyover): PASS ({-mix['runtime_20m_mix_peak_dbfs']:.2f} dB headroom below 0.0 dBFS)")
    else:
        print(f"  In-game runtime mix headroom: FAIL ({mix['runtime_20m_mix_peak_dbfs']:+.2f} dBFS)")

    if mix["unity_mix_peak_dbfs"] >= 0.0:
        print(
            f"  [NOTE] Raw 0 dB unity-gain sum of all 7 assets exceeds 0 dBFS ({mix['unity_mix_peak_dbfs']:+.2f} dBFS); "
            f"in-game playback relies on controller gain staging (-6 dB BGM, 3D distance attenuation)."
        )
    else:
        print(f"  Raw 0 dB unity-gain simultaneous mix headroom: PASS ({-mix['unity_mix_peak_dbfs']:.2f} dB headroom below 0.0 dBFS)")

    print("=" * 116)
    return 1 if (args.strict and total_issues > 0) else 0


if __name__ == "__main__":
    sys.exit(main())
