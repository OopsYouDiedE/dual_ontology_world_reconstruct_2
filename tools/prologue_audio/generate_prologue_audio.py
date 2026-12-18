#!/usr/bin/env python3
"""Deterministic procedural audio generator for Prologue (Chongqing Historical v2).

Generates 7 production WAV files (44100 Hz, 16-bit PCM) into assets/audio/prologue/:
  - 3-Layer Phase-Locked Placeholder BGM (Stereo 2ch, 78 BPM, 3/4 waltz, D-major pentatonic,
    exact 1,628,308 samples = 36.9231s):
      1. prologue_bgm_alley_loop.wav        (S1-S4, target peak -5.0 dBTP)
      2. prologue_bgm_skybridge_loop.wav    (S5-S8, target peak -5.0 dBTP)
      3. prologue_bgm_bridge_tower_loop.wav (S9-S10, target peak -5.0 dBTP)
  - 4-Layer Steam Airship 3D SFX (Mono 1ch):
      4. airship_whistle_trigger.wav        (3.80s, 167,580 samples, One-Shot, peak -3.5 dBTP)
      5. airship_boiler_chug_loop.wav       (6.00s, 264,600 samples, Loop, peak -4.5 dBTP)
      6. airship_propeller_thump_loop.wav   (10.00s, 441,000 samples, Loop, peak -4.5 dBTP)
      7. airship_rigging_wind_loop.wav      (8.00s, 352,800 samples, Loop, peak -4.5 dBTP)

Pure Python (numpy / scipy / wave), deterministic seed 1900, < 10s runtime.
"""

from __future__ import annotations

import math
import time
import wave
from pathlib import Path

import numpy as np
from scipy import signal

# ---------------------------------------------------------------------------
# Global constants
# ---------------------------------------------------------------------------
SR = 44100
SEED = 1900

BGM_BPM = 78.0
BGM_BEATS_PER_BAR = 3
BGM_BARS = 16
BGM_SAMPLES = 1_628_308  # round(16 * 3 * (60 / 78) * 44100) = 1,628,308 (36.9231s)
BGM_BEAT_SEC = 60.0 / BGM_BPM
BGM_BAR_SEC = BGM_BEAT_SEC * BGM_BEATS_PER_BAR
BGM_TAIL_SAMPLES = int(3.5 * SR)  # tail buffer for wrap-around folding

REPO_ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = REPO_ROOT / "assets" / "audio" / "prologue"

# D-major pentatonic note frequencies (A4 = 440 Hz)
NOTE_FREQ = {
    "A0": 27.50,
    "B0": 30.87,
    "D1": 36.71,
    "E1": 41.20,
    "F#1": 46.25,
    "A1": 55.00,
    "B1": 61.74,
    "D2": 73.42,
    "E2": 82.41,
    "F#2": 92.50,
    "A2": 110.00,
    "B2": 123.47,
    "D3": 146.83,
    "E3": 164.81,
    "F#3": 185.00,
    "A3": 220.00,
    "B3": 246.94,
    "D4": 293.66,
    "E4": 329.63,
    "F#4": 369.99,
    "A4": 440.00,
    "B4": 493.88,
    "D5": 587.33,
    "E5": 659.25,
    "F#5": 739.99,
    "A5": 880.00,
    "B5": 987.77,
    "D6": 1174.66,
    "E6": 1318.51,
    "F#6": 1479.98,
}

# Shared 16-bar harmonic progression in D-major pentatonic (phase-locked across all 3 BGM layers)
# Each bar: (bass_root, chord_tones_mid, arpeggio_tones)
PROGRESSION = [
    ("D2", ("D3", "F#3", "A3"), ("D4", "F#4", "A4", "D5", "A4", "F#4")),  # Bar 1: D
    ("D2", ("D3", "E3", "A3"), ("D4", "A4", "E5", "F#5", "E5", "A4")),   # Bar 2: Dadd9
    ("B1", ("B2", "D3", "F#3"), ("B3", "F#4", "B4", "D5", "B4", "F#4")), # Bar 3: Bm
    ("A1", ("A2", "E3", "B3"), ("A3", "E4", "A4", "B4", "A4", "E4")),    # Bar 4: A5/add9
    ("E2", ("E3", "B3", "D4"), ("E4", "B4", "D5", "F#5", "D5", "B4")),   # Bar 5: Em7
    ("A1", ("A2", "D3", "F#3"), ("A3", "E4", "F#4", "A4", "F#4", "E4")), # Bar 6: A6sus4
    ("D2", ("D3", "F#3", "A3"), ("D4", "A4", "D5", "F#5", "D5", "A4")),  # Bar 7: D
    ("A1", ("A2", "E3", "A3"), ("A3", "E4", "A4", "E5", "B4", "A4")),    # Bar 8: A5
    ("B1", ("B2", "D3", "F#3"), ("B3", "D4", "F#4", "B4", "F#4", "D4")), # Bar 9: Bm
    ("E2", ("E3", "B3", "D4"), ("E4", "B4", "E5", "F#5", "E5", "B4")),   # Bar 10: Em7
    ("F#2", ("F#3", "A3", "D4"), ("F#4", "A4", "D5", "F#5", "D5", "A4")),# Bar 11: D/F#
    ("A1", ("A2", "E3", "B3"), ("A3", "E4", "B4", "E5", "B4", "E4")),    # Bar 12: A5
    ("D2", ("D3", "F#3", "A3"), ("D4", "F#4", "A4", "D5", "F#5", "A4")), # Bar 13: D
    ("B1", ("B2", "F#3", "D4"), ("B3", "F#4", "B4", "D5", "F#5", "D5")), # Bar 14: Bm
    ("E2", ("E3", "B3", "A3"), ("E4", "B4", "D5", "A4", "E5", "B4")),    # Bar 15: Em7->A
    ("D2", ("D3", "F#3", "A3"), ("D4", "A4", "F#4", "D4", "A3", "D4")),  # Bar 16: D (resolve)
]


# ---------------------------------------------------------------------------
# DSP Utility Functions
# ---------------------------------------------------------------------------
def make_rng(salt: int) -> np.random.Generator:
    """Create a deterministic per-asset RNG derived from global SEED."""
    return np.random.default_rng(SEED * 1009 + salt)


def periodic_colored_noise(
    n_samples: int,
    rng: np.random.Generator,
    slope: float = -0.5,
    f_low: float = 20.0,
    f_high: float = 18000.0,
) -> np.ndarray:
    """Generate exact-period colored noise via FFT shaping (zero loop seam).

    slope: 0.0 = white, -0.5 = pink (1/f power), -1.0 = brown (1/f^2 power).
    """
    freqs = np.fft.rfftfreq(n_samples, d=1.0 / SR)
    mag = np.zeros_like(freqs)
    mask = (freqs >= f_low) & (freqs <= f_high)
    mag[mask] = np.power(np.maximum(freqs[mask], 1.0), slope)
    if f_low > 0:
        lo_taper = np.clip((freqs - f_low * 0.7) / max(f_low * 0.6, 1.0), 0.0, 1.0)
        mag *= lo_taper
    hi_taper = np.clip((f_high * 1.15 - freqs) / max(f_high * 0.3, 1.0), 0.0, 1.0)
    mag *= hi_taper

    phases = rng.uniform(0.0, 2.0 * np.pi, size=freqs.shape)
    phases[0] = 0.0
    if n_samples % 2 == 0:
        phases[-1] = 0.0
    y = np.fft.irfft(mag * np.exp(1j * phases), n=n_samples)
    std = np.std(y)
    if std > 1e-12:
        y /= std
    return y


def fast_loopable_pink_noise(
    n_samples: int,
    rng: np.random.Generator,
    f_low: float = 180.0,
    f_high: float = 2100.0,
    xfade: int = 8192,
) -> np.ndarray:
    """Fast O(N) time-domain pink noise with equal-power loop crossfade (avoids prime-length FFT)."""
    raw = rng.standard_normal(n_samples + xfade)
    # 3-pole/3-zero pinking approximation filter (~-3 dB/oct over 20 Hz - 16 kHz)
    b_pink = np.array([0.049922035, -0.095993537, 0.050612699, -0.004408786])
    a_pink = np.array([1.0, -2.494956002, 2.017265875, -0.522189400])
    pink = signal.lfilter(b_pink, a_pink, raw)
    sos_bp = signal.butter(2, [f_low / (0.5 * SR), f_high / (0.5 * SR)], btype="band", output="sos")
    pink = signal.sosfilt(sos_bp, pink)
    # Equal-power wrap-around crossfade
    out = pink[:n_samples].copy()
    tail = pink[n_samples : n_samples + xfade]
    angle = np.linspace(0.0, 0.5 * np.pi, xfade, endpoint=False)
    out[:xfade] = out[:xfade] * np.sin(angle) + tail * np.cos(angle)
    std = np.std(out)
    if std > 1e-12:
        out /= std
    return out


def periodic_resonant_noise(
    n_samples: int,
    rng: np.random.Generator,
    center_hz: float,
    q: float,
) -> np.ndarray:
    """Generate exact-period narrowband resonant noise around center_hz with quality Q."""
    freqs = np.fft.rfftfreq(n_samples, d=1.0 / SR)
    bw = center_hz / q
    mag = 1.0 / np.sqrt(1.0 + ((freqs - center_hz) / (0.5 * bw)) ** 2)
    mag[0] = 0.0
    phases = rng.uniform(0.0, 2.0 * np.pi, size=freqs.shape)
    phases[0] = 0.0
    if n_samples % 2 == 0:
        phases[-1] = 0.0
    y = np.fft.irfft(mag * np.exp(1j * phases), n=n_samples)
    std = np.std(y)
    if std > 1e-12:
        y /= std
    return y


def fold_tail(buf: np.ndarray, target_len: int) -> np.ndarray:
    """Fold wrap-around reverb/decay tail [target_len:] back into [0:tail_len]."""
    out = buf[:target_len].copy()
    tail = buf[target_len:]
    if len(tail) > 0:
        n_fold = min(len(tail), target_len)
        out[:n_fold] += tail[:n_fold]
    return out


def apply_loop_zero_crossfade(audio: np.ndarray, fade_samples: int = 1024) -> np.ndarray:
    """Ensure seamless loop boundary via short wrap-around cosine smoothing."""
    out = audio.copy()
    n = out.shape[0]
    m = min(fade_samples, n // 16)
    delta = out[0] - out[-1]
    t = np.linspace(0.0, 1.0, m, endpoint=False)
    ramp = 0.5 * (1.0 - np.cos(np.pi * t))
    if out.ndim == 2:
        ramp = ramp[:, None]
    out[-m:] += ramp * delta
    return out


def add_note_stereo(
    buf: np.ndarray,
    start_sample: int,
    note: np.ndarray,
    pan: float = 0.0,
    gain: float = 1.0,
) -> None:
    """Mix a mono note into a stereo buffer at start_sample with constant-power pan [-1, 1]."""
    if start_sample >= buf.shape[0]:
        return
    end_sample = min(start_sample + len(note), buf.shape[0])
    n = end_sample - start_sample
    if n <= 0:
        return
    angle = (np.clip(pan, -1.0, 1.0) + 1.0) * (np.pi / 4.0)
    gl = math.cos(angle) * gain
    gr = math.sin(angle) * gain
    seg = note[:n]
    buf[start_sample:end_sample, 0] += seg * gl
    buf[start_sample:end_sample, 1] += seg * gr


def stereo_reverb_folded(
    dry_with_tail: np.ndarray,
    rng: np.random.Generator,
    rt60: float = 1.6,
    wet: float = 0.28,
    predelay_ms: float = 18.0,
    damp_hz: float = 3800.0,
) -> np.ndarray:
    """Apply fast FFT stereo reverb via fftconvolve + exact wrap-around tail folding."""
    ir_len = int(min(rt60 * 1.35, 2.2) * SR)
    t = np.arange(ir_len) / SR
    decay = np.exp(-6.907755 * t / rt60)
    predelay = int(predelay_ms * 0.001 * SR)

    sos_lp = signal.butter(2, damp_hz / (0.5 * SR), btype="low", output="sos")
    sos_hp = signal.butter(2, 110.0 / (0.5 * SR), btype="high", output="sos")

    out = np.zeros((BGM_SAMPLES, 2), dtype=np.float64)
    for ch in range(2):
        ir = rng.standard_normal(ir_len) * decay
        if 0 < predelay < ir_len:
            ir[:predelay] = 0.0
            for tap_ms, tap_g in [(11.0, 0.35), (19.0 + ch * 3.0, 0.28), (31.0 - ch * 2.0, 0.22)]:
                idx = int(tap_ms * 0.001 * SR)
                if idx < ir_len:
                    ir[idx] += tap_g
        ir = signal.sosfilt(sos_lp, ir)
        ir = signal.sosfilt(sos_hp, ir)
        ir /= np.sqrt(np.sum(ir ** 2)) + 1e-12

        dry_folded = fold_tail(dry_with_tail[:, ch], BGM_SAMPLES)
        # Linear FFT convolution (uses fast radix sizes) + exact tail folding == circular convolution
        wet_full = signal.fftconvolve(dry_folded, ir, mode="full")
        wet_sig = fold_tail(wet_full, BGM_SAMPLES)
        out[:, ch] = (1.0 - wet * 0.35) * dry_folded + wet * wet_sig
    return out


def compute_true_peak_dbtp(audio: np.ndarray) -> float:
    """Compute 4x oversampled True Peak in dBTP."""
    if audio.ndim == 1:
        up = signal.resample_poly(audio, 4, 1)
        peak = float(np.max(np.abs(up)))
    else:
        up = signal.resample_poly(audio, 4, 1, axis=0)
        peak = float(np.max(np.abs(up)))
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


# ---------------------------------------------------------------------------
# Instrument Synthesizers (Vectorized)
# ---------------------------------------------------------------------------
def synth_music_box(freq: float, dur: float, vel: float = 0.8) -> np.ndarray:
    """Brass music-box tine: sparkling metallic partials with crisp hammer transient."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    partials = [
        (1.0, 1.00, 1.8),
        (2.0, 0.32, 3.2),
        (3.98, 0.14, 5.5),
        (6.03, 0.06, 9.0),
    ]
    y = np.zeros(n, dtype=np.float64)
    for ratio, amp, decay in partials:
        if freq * ratio < 0.45 * SR:
            y += amp * np.sin(2.0 * np.pi * freq * ratio * t) * np.exp(-decay * t)
    click = np.sin(2.0 * np.pi * min(freq * 5.2, 9000.0) * t) * np.exp(-90.0 * t)
    y += 0.18 * click
    env = (1.0 - np.exp(-t / 0.0025)) * np.exp(-0.55 * t)
    fade = min(int(0.02 * SR), n // 4)
    if fade > 0:
        env[-fade:] *= np.linspace(1.0, 0.0, fade)
    return y * env * vel


def synth_guzheng_harp(freq: float, dur: float, vel: float = 0.75) -> np.ndarray:
    """Plucked guzheng / harp string with warm silk-string harmonic rolloff & subtle shimmer."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    pitch_mult = 1.0 + 0.0045 * np.exp(-t / 0.035)
    phase = 2.0 * np.pi * freq * np.cumsum(pitch_mult) / SR

    y = np.zeros(n, dtype=np.float64)
    for h in range(1, 8):
        if freq * h >= 0.45 * SR:
            break
        amp = (1.0 / (h ** 1.35)) * (1.0 if h % 3 != 0 else 0.75)
        decay = 1.4 + 0.65 * h
        y += amp * np.sin(h * phase) * np.exp(-decay * t)
    attack = 1.0 - np.exp(-t / 0.003)
    fade = min(int(0.025 * SR), n // 4)
    if fade > 0:
        attack[-fade:] *= np.linspace(1.0, 0.0, fade)
    return y * attack * vel


def synth_celesta(freq: float, dur: float, vel: float = 0.7) -> np.ndarray:
    """Delicate bell-like celesta (felt hammer on steel plate over wood resonator)."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = (
        1.00 * np.sin(2.0 * np.pi * freq * t) * np.exp(-2.2 * t)
        + 0.30 * np.sin(2.0 * np.pi * freq * 2.0 * t) * np.exp(-4.5 * t)
        + 0.10 * np.sin(2.0 * np.pi * freq * 3.99 * t) * np.exp(-8.5 * t)
    )
    env = 1.0 - np.exp(-t / 0.004)
    fade = min(int(0.02 * SR), n // 4)
    if fade > 0:
        env[-fade:] *= np.linspace(1.0, 0.0, fade)
    return y * env * vel


def synth_french_horn(freq: float, dur: float, vel: float = 0.8) -> np.ndarray:
    """Warm French horn swell with mellow brass harmonic bloom."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    n_atk = max(1, int(0.32 * dur * SR))
    n_rel = max(1, int(0.28 * dur * SR))
    env = np.ones(n, dtype=np.float64)
    env[:n_atk] = 0.5 * (1.0 - np.cos(np.pi * np.linspace(0.0, 1.0, n_atk)))
    env[-n_rel:] = 0.5 * (1.0 + np.cos(np.pi * np.linspace(0.0, 1.0, n_rel)))

    vib = 1.0 + 0.0028 * np.sin(2.0 * np.pi * 4.8 * t) * np.clip((t - 0.3) / 0.5, 0.0, 1.0)
    phase = 2.0 * np.pi * freq * np.cumsum(vib) / SR

    y = np.zeros(n, dtype=np.float64)
    for h, amp in [(1, 1.0), (2, 0.68), (3, 0.42), (4, 0.22), (5, 0.11), (6, 0.05)]:
        if freq * h < 0.45 * SR:
            y += amp * np.power(env, 1.0 + 0.22 * (h - 1)) * np.sin(h * phase)
    return y * vel


def synth_solemn_brass(freq: float, dur: float, vel: float = 0.85) -> np.ndarray:
    """Solemn orchestral brass (trombones + trumpets) with rich warm harmonics."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    n_atk = max(1, int(min(0.16, 0.22 * dur) * SR))
    n_rel = max(1, int(min(0.28, 0.30 * dur) * SR))
    env = np.ones(n, dtype=np.float64)
    env[:n_atk] = np.sin(0.5 * np.pi * np.linspace(0.0, 1.0, n_atk)) ** 1.4
    env[-n_rel:] = np.cos(0.5 * np.pi * np.linspace(0.0, 1.0, n_rel)) ** 1.4

    y = np.zeros(n, dtype=np.float64)
    for detune in (-0.0018, 0.0018):
        f = freq * (1.0 + detune)
        phase = 2.0 * np.pi * f * t
        for h in range(1, 7):
            if f * h >= 0.45 * SR:
                break
            amp = 1.0 / (h ** 1.08)
            y += 0.5 * amp * np.power(env, 1.0 + 0.18 * (h - 1)) * np.sin(h * phase)
    return y * vel


def synth_bronze_bell(freq: float, dur: float, vel: float = 0.85) -> np.ndarray:
    """Ceremonial bronze bell using authentic inharmonic modal partials with beating pairs."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    modes = [
        (0.50, 0.65, 0.42, 0.35),
        (1.00, 1.00, 0.65, 0.60),
        (1.19, 0.55, 0.95, 0.85),
        (1.50, 0.42, 1.20, 0.50),
        (2.00, 0.50, 1.55, 1.10),
        (2.51, 0.24, 2.20, 1.40),
        (3.01, 0.16, 2.90, 1.70),
        (4.16, 0.10, 4.10, 2.00),
    ]
    y = np.zeros(n, dtype=np.float64)
    for ratio, amp, decay, beat in modes:
        f = freq * ratio
        if f < 0.45 * SR:
            y += (
                amp
                * 0.5
                * (np.sin(2.0 * np.pi * f * t) + np.sin(2.0 * np.pi * (f + beat) * t))
                * np.exp(-decay * t)
            )
    env = 1.0 - np.exp(-t / 0.002)
    fade = min(int(0.08 * SR), n // 4)
    if fade > 0:
        env[-fade:] *= np.linspace(1.0, 0.0, fade)
    return y * env * vel


def synth_double_bass_timpani(freq: float, dur: float, accent: float = 1.0) -> np.ndarray:
    """Warm double-bass pizzicato + soft timpani 3/4 pulse."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f_inst = freq * (1.0 + 0.12 * np.exp(-t / 0.065))
    phase = 2.0 * np.pi * np.cumsum(f_inst) / SR
    y = (
        1.00 * np.sin(phase) * np.exp(-2.6 * t)
        + 0.42 * np.sin(2.0 * phase) * np.exp(-4.2 * t)
        + 0.16 * np.sin(3.0 * phase) * np.exp(-6.5 * t)
        + 0.20 * np.sin(1.50 * phase) * np.exp(-5.5 * t)
    )
    env = 1.0 - np.exp(-t / 0.006)
    fade = min(int(0.03 * SR), n // 4)
    if fade > 0:
        env[-fade:] *= np.linspace(1.0, 0.0, fade)
    return y * env * accent


def synth_concert_bass_drum(dur: float = 1.2, vel: float = 0.9) -> np.ndarray:
    """Resonant orchestral concert bass drum (pitch drop 72 Hz -> 36 Hz + low membrane thump)."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    f_inst = 36.0 + 38.0 * np.exp(-t / 0.055)
    phase = 2.0 * np.pi * np.cumsum(f_inst) / SR
    body = np.sin(phase) * np.exp(-3.4 * t) + 0.35 * np.sin(1.62 * phase) * np.exp(-6.2 * t)
    env = 1.0 - np.exp(-t / 0.004)
    fade = min(int(0.04 * SR), n // 4)
    if fade > 0:
        env[-fade:] *= np.linspace(1.0, 0.0, fade)
    return body * env * vel


def synth_string_pad_stereo(
    notes_per_bar: list[tuple[str, ...]],
    detune_cents: tuple[float, ...] = (-7.0, -2.5, 2.5, 7.0),
    brightness_hz: float = 2300.0,
    gain: float = 0.25,
) -> np.ndarray:
    """Render a seamless, phase-locked stereo detuned string ensemble across all 16 bars."""
    buf = np.zeros((BGM_SAMPLES + BGM_TAIL_SAMPLES, 2), dtype=np.float64)
    dur = BGM_BAR_SEC * 1.18
    n = int(dur * SR)
    t = np.arange(n) / SR
    n_atk = int(0.32 * SR)
    n_rel = int(0.42 * SR)
    env = np.ones(n, dtype=np.float64)
    env[:n_atk] = 0.5 * (1.0 - np.cos(np.pi * np.linspace(0.0, 1.0, n_atk)))
    env[-n_rel:] = 0.5 * (1.0 + np.cos(np.pi * np.linspace(0.0, 1.0, n_rel)))

    # Precompute vibrato phase deviations per detuned voice
    vib_phases = [
        0.0022 * np.cumsum(np.sin(2.0 * np.pi * (4.6 + 0.3 * v_idx) * t + v_idx)) / SR
        for v_idx in range(len(detune_cents))
    ]
    detune_mults = [2.0 ** (c / 1200.0) for c in detune_cents]
    pans = [-0.65 + 1.30 * (v / max(len(detune_cents) - 1, 1)) for v in range(len(detune_cents))]

    # Cache synthesized stereo bars by chord tuple to avoid redundant sin evaluations
    chord_cache: dict[tuple[str, ...], np.ndarray] = {}
    for chord in set(notes_per_bar):
        bar_st = np.zeros((n, 2), dtype=np.float64)
        scale = gain / (len(chord) * len(detune_cents))
        for note_name in chord:
            base_f = NOTE_FREQ[note_name]
            for v_idx, mult in enumerate(detune_mults):
                f = base_f * mult
                phase = 2.0 * np.pi * f * (t + vib_phases[v_idx])
                # Bandlimited bowed sawtooth (5 rich harmonics -> shaped by LP filter below)
                sig = (
                    1.00 * np.sin(phase)
                    + 0.50 * np.sin(2.0 * phase)
                    + 0.31 * np.sin(3.0 * phase)
                    + 0.21 * np.sin(4.0 * phase)
                    + 0.14 * np.sin(5.0 * phase)
                ) * env
                angle = (pans[v_idx] + 1.0) * (np.pi / 4.0)
                bar_st[:, 0] += sig * (math.cos(angle) * scale)
                bar_st[:, 1] += sig * (math.sin(angle) * scale)
        chord_cache[chord] = bar_st

    for bar_idx, chord in enumerate(notes_per_bar):
        start_s = int(round(bar_idx * BGM_BAR_SEC * SR))
        end_s = min(start_s + n, buf.shape[0])
        buf[start_s:end_s] += chord_cache[chord][: end_s - start_s]

    out = fold_tail(buf, BGM_SAMPLES)
    sos = signal.butter(2, brightness_hz / (0.5 * SR), btype="low", output="sos")
    pad = 2048
    padded = np.concatenate([out[-pad:], out, out[:pad]], axis=0)
    filtered = signal.sosfiltfilt(sos, padded, axis=0)
    return filtered[pad:-pad]


# ---------------------------------------------------------------------------
# 1-3: 3-Layer Phase-Locked BGM Generators
# ---------------------------------------------------------------------------
def generate_bgm_alley() -> np.ndarray:
    """S1-S4: Brass music-box + plucked guzheng/harp 3/4 arpeggio + warm cello drone + mist bed."""
    rng = make_rng(1)
    buf = np.zeros((BGM_SAMPLES + BGM_TAIL_SAMPLES, 2), dtype=np.float64)

    melody = [
        (0, 0.0, "F#5", 2.0, 0.85), (0, 2.0, "A5", 1.0, 0.72),
        (1, 0.0, "E5", 2.5, 0.80), (1, 2.5, "D5", 0.5, 0.65),
        (2, 0.0, "D5", 2.0, 0.82), (2, 2.0, "B4", 1.0, 0.70),
        (3, 0.0, "A4", 3.0, 0.78),
        (4, 0.0, "B4", 1.5, 0.80), (4, 1.5, "D5", 1.5, 0.82),
        (5, 0.0, "F#5", 2.0, 0.84), (5, 2.0, "E5", 1.0, 0.72),
        (6, 0.0, "D5", 2.5, 0.86), (6, 2.5, "A4", 0.5, 0.65),
        (7, 0.0, "E5", 3.0, 0.76),
        (8, 0.0, "F#5", 1.5, 0.86), (8, 1.5, "A5", 1.5, 0.88),
        (9, 0.0, "B5", 2.0, 0.84), (9, 2.0, "A5", 1.0, 0.74),
        (10, 0.0, "F#5", 2.0, 0.82), (10, 2.0, "D5", 1.0, 0.72),
        (11, 0.0, "E5", 3.0, 0.78),
        (12, 0.0, "A5", 2.0, 0.86), (12, 2.0, "F#5", 1.0, 0.74),
        (13, 0.0, "D5", 2.0, 0.82), (13, 2.0, "B4", 1.0, 0.70),
        (14, 0.0, "E5", 1.5, 0.78), (14, 1.5, "F#5", 1.5, 0.76),
        (15, 0.0, "D5", 3.0, 0.84),
    ]
    for bar, beat_off, note_name, dur_beats, vel in melody:
        start_s = int(round((bar * 3.0 + beat_off) * BGM_BEAT_SEC * SR))
        note = synth_music_box(NOTE_FREQ[note_name], dur_beats * BGM_BEAT_SEC + 0.85, vel=vel)
        pan = -0.22 + 0.12 * math.sin(bar * 0.7)
        add_note_stereo(buf, start_s, note, pan=pan, gain=0.34)

    # Cache guzheng plucks by note name for speed
    harp_cache: dict[str, np.ndarray] = {}
    for bar_idx, (_, _, arp_notes) in enumerate(PROGRESSION):
        for step, note_name in enumerate(arp_notes):
            if note_name not in harp_cache:
                harp_cache[note_name] = synth_guzheng_harp(NOTE_FREQ[note_name], 1.35, vel=1.0)
            beat_pos = bar_idx * 3.0 + step * 0.5
            start_s = int(round(beat_pos * BGM_BEAT_SEC * SR))
            vel = 0.82 if step == 0 else (0.64 if step in (2, 4) else 0.52)
            pan = 0.25 + 0.18 * ((step - 2.5) / 2.5)
            add_note_stereo(buf, start_s, harp_cache[note_name], pan=pan, gain=0.26 * vel)

    # Warm cello drone following bass roots
    cello_cache: dict[str, np.ndarray] = {}
    dur_c = BGM_BAR_SEC * 1.15
    n_c = int(dur_c * SR)
    t_c = np.arange(n_c) / SR
    n_atk = int(0.28 * SR)
    n_rel = int(0.35 * SR)
    env_c = np.ones(n_c, dtype=np.float64)
    env_c[:n_atk] = 0.5 * (1.0 - np.cos(np.pi * np.linspace(0.0, 1.0, n_atk)))
    env_c[-n_rel:] = 0.5 * (1.0 + np.cos(np.pi * np.linspace(0.0, 1.0, n_rel)))
    vib_c = 0.0025 * np.cumsum(np.sin(2.0 * np.pi * 4.5 * t_c)) / SR

    for bar_idx, (bass_root, _, _) in enumerate(PROGRESSION):
        if bass_root not in cello_cache:
            f = NOTE_FREQ[bass_root]
            phase = 2.0 * np.pi * f * (t_c + vib_c)
            cello_cache[bass_root] = (
                1.00 * np.sin(phase)
                + 0.55 * np.sin(2.0 * phase)
                + 0.28 * np.sin(3.0 * phase)
                + 0.14 * np.sin(4.0 * phase)
                + 0.06 * np.sin(5.0 * phase)
            ) * env_c
        start_s = int(round(bar_idx * BGM_BAR_SEC * SR))
        add_note_stereo(buf, start_s, cello_cache[bass_root], pan=-0.10, gain=0.22)

    mix = stereo_reverb_folded(buf, rng, rt60=1.65, wet=0.28, damp_hz=3600.0)

    # Gentle mist pink-noise bed (fast O(N) loopable stereo pink noise)
    t_full = np.arange(BGM_SAMPLES) / SR
    lfo = 0.78 + 0.22 * np.sin(2.0 * np.pi * 3.0 * t_full / (BGM_SAMPLES / SR))
    mist_l = fast_loopable_pink_noise(BGM_SAMPLES, rng, f_low=180.0, f_high=2100.0)
    mist_r = fast_loopable_pink_noise(BGM_SAMPLES, rng, f_low=180.0, f_high=2100.0)
    mix[:, 0] += mist_l * lfo * 0.022
    mix[:, 1] += mist_r * lfo * 0.022

    mix = apply_loop_zero_crossfade(mix, fade_samples=1024)
    return soft_limit_and_normalize(mix, target_dbtp=-5.0)


def generate_bgm_skybridge() -> np.ndarray:
    """S5-S8: Detuned string ensemble + warm French horn swell + double-bass/timpani 3/4 + celesta."""
    rng = make_rng(2)
    buf = np.zeros((BGM_SAMPLES + BGM_TAIL_SAMPLES, 2), dtype=np.float64)

    chord_list = [chord for _, chord, _ in PROGRESSION]
    strings = synth_string_pad_stereo(
        chord_list,
        detune_cents=(-8.0, -3.0, 3.0, 8.0),
        brightness_hz=2400.0,
        gain=0.38,
    )

    horn_phrases = [
        (0, 0.0, "A3", 5.5, 0.85),
        (2, 0.0, "D4", 5.5, 0.88),
        (4, 0.0, "B3", 5.5, 0.82),
        (6, 0.0, "F#4", 5.5, 0.90),
        (8, 0.0, "D4", 5.5, 0.88),
        (10, 0.0, "A4", 5.5, 0.92),
        (12, 0.0, "F#4", 5.5, 0.90),
        (14, 0.0, "E4", 3.0, 0.80),
        (15, 0.0, "D4", 3.0, 0.85),
    ]
    for bar, beat_off, note_name, dur_beats, vel in horn_phrases:
        start_s = int(round((bar * 3.0 + beat_off) * BGM_BEAT_SEC * SR))
        note = synth_french_horn(NOTE_FREQ[note_name], dur_beats * BGM_BEAT_SEC, vel=vel)
        add_note_stereo(buf, start_s, note, pan=-0.18, gain=0.30)

    bass_cache: dict[tuple[str, bool], np.ndarray] = {}
    for bar_idx, (bass_root, _, _) in enumerate(PROGRESSION):
        f_bass = NOTE_FREQ[bass_root]
        if (bass_root, True) not in bass_cache:
            bass_cache[(bass_root, True)] = synth_double_bass_timpani(f_bass, 1.15, accent=1.0)
            bass_cache[(bass_root, False)] = synth_double_bass_timpani(f_bass * 1.5, 0.65, accent=0.45)
        s1 = int(round((bar_idx * 3.0) * BGM_BEAT_SEC * SR))
        s3 = int(round((bar_idx * 3.0 + 2.0) * BGM_BEAT_SEC * SR))
        add_note_stereo(buf, s1, bass_cache[(bass_root, True)], pan=0.0, gain=0.34)
        add_note_stereo(buf, s3, bass_cache[(bass_root, False)], pan=0.08, gain=0.22)

    celesta_cache: dict[float, np.ndarray] = {}
    for bar_idx, (_, _, arp_notes) in enumerate(PROGRESSION):
        pattern = [(0.0, 0), (1.0, 2), (1.5, 3), (2.0, 4), (2.5, 5)]
        for beat_off, idx in pattern:
            start_s = int(round((bar_idx * 3.0 + beat_off) * BGM_BEAT_SEC * SR))
            freq = NOTE_FREQ[arp_notes[idx]] * 2.0
            if freq > 2200.0:
                freq *= 0.5
            if freq not in celesta_cache:
                celesta_cache[freq] = synth_celesta(freq, 1.05, vel=1.0)
            vel = 0.76 if beat_off == 0.0 else 0.55
            pan = 0.32 - 0.14 * (idx / 5.0)
            add_note_stereo(buf, start_s, celesta_cache[freq], pan=pan, gain=0.20 * vel)

    wet_mix = stereo_reverb_folded(buf, rng, rt60=1.85, wet=0.30, damp_hz=3800.0)
    mix = wet_mix + strings * 0.85
    mix = apply_loop_zero_crossfade(mix, fade_samples=1024)
    return soft_limit_and_normalize(mix, target_dbtp=-5.0)


def generate_bgm_bridge_tower() -> np.ndarray:
    """S9-S10: Solemn brass fanfare + pipe organ 16'/8'/4' pedal + bronze bell + full strings & bass drum."""
    rng = make_rng(3)
    buf = np.zeros((BGM_SAMPLES + BGM_TAIL_SAMPLES, 2), dtype=np.float64)

    chord_list = [(chord[0], chord[1], chord[2], arp[3]) for _, chord, arp in PROGRESSION]
    strings = synth_string_pad_stereo(
        chord_list,
        detune_cents=(-8.0, -2.5, 2.5, 8.0),
        brightness_hz=3100.0,
        gain=0.40,
    )

    # Pipe organ 16' / 8' / 4' pedal (cached per bass root)
    organ_cache: dict[str, np.ndarray] = {}
    dur_o = BGM_BAR_SEC * 1.06
    n_o = int(dur_o * SR)
    t_o = np.arange(n_o) / SR
    n_atk = int(0.08 * SR)
    n_rel = int(0.14 * SR)
    env_o = np.ones(n_o, dtype=np.float64)
    env_o[:n_atk] = np.linspace(0.0, 1.0, n_atk)
    env_o[-n_rel:] = np.linspace(1.0, 0.0, n_rel)

    for bar_idx, (bass_root, _, _) in enumerate(PROGRESSION):
        if bass_root not in organ_cache:
            f8 = NOTE_FREQ[bass_root]
            f16 = f8 * 0.5
            f4 = f8 * 2.0
            f2 = f8 * 4.0
            organ_cache[bass_root] = (
                0.85 * np.sin(2.0 * np.pi * f16 * t_o)
                + 1.00 * np.sin(2.0 * np.pi * f8 * t_o)
                + 0.45 * np.sin(2.0 * np.pi * f4 * t_o)
                + 0.22 * np.sin(2.0 * np.pi * f8 * 3.0 * t_o)
                + 0.14 * np.sin(2.0 * np.pi * f2 * t_o)
            ) * env_o
        start_s = int(round(bar_idx * BGM_BAR_SEC * SR))
        add_note_stereo(buf, start_s, organ_cache[bass_root], pan=0.0, gain=0.22)

    fanfare = [
        (0, 0.0, "D4", 2.0, 0.90), (0, 2.0, "A4", 1.0, 0.85),
        (1, 0.0, "F#4", 3.0, 0.88),
        (2, 0.0, "B4", 2.0, 0.90), (2, 2.0, "A4", 1.0, 0.82),
        (3, 0.0, "E4", 3.0, 0.86),
        (4, 0.0, "E4", 1.5, 0.84), (4, 1.5, "F#4", 1.5, 0.88),
        (5, 0.0, "A4", 3.0, 0.90),
        (6, 0.0, "D5", 2.0, 0.94), (6, 2.0, "A4", 1.0, 0.86),
        (7, 0.0, "B4", 3.0, 0.88),
        (8, 0.0, "F#4", 2.0, 0.88), (8, 2.0, "B4", 1.0, 0.88),
        (9, 0.0, "E5", 2.0, 0.94), (9, 2.0, "D5", 1.0, 0.88),
        (10, 0.0, "A4", 3.0, 0.90),
        (11, 0.0, "B4", 2.0, 0.88), (11, 2.0, "E4", 1.0, 0.82),
        (12, 0.0, "D5", 2.0, 0.96), (12, 2.0, "B4", 1.0, 0.88),
        (13, 0.0, "F#4", 3.0, 0.88),
        (14, 0.0, "E4", 1.5, 0.86), (14, 1.5, "A4", 1.5, 0.90),
        (15, 0.0, "D4", 3.0, 0.94),
    ]
    for bar, beat_off, note_name, dur_beats, vel in fanfare:
        start_s = int(round((bar * 3.0 + beat_off) * BGM_BEAT_SEC * SR))
        f = NOTE_FREQ[note_name]
        lead = synth_solemn_brass(f, dur_beats * BGM_BEAT_SEC, vel=vel)
        sub = synth_solemn_brass(f * 0.5, dur_beats * BGM_BEAT_SEC, vel=vel * 0.72)
        add_note_stereo(buf, start_s, lead, pan=-0.16, gain=0.25)
        add_note_stereo(buf, start_s, sub, pan=0.16, gain=0.22)

    bell_strikes = [
        (0, "D3", 0.95, -0.25),
        (4, "E3", 0.85, 0.25),
        (8, "B2", 0.90, -0.25),
        (12, "D3", 1.00, 0.20),
    ]
    for bar_idx, note_name, vel, pan in bell_strikes:
        start_s = int(round(bar_idx * BGM_BAR_SEC * SR))
        bell = synth_bronze_bell(NOTE_FREQ[note_name], 4.2, vel=vel)
        add_note_stereo(buf, start_s, bell, pan=pan, gain=0.28)

    bass_drum_hit = synth_concert_bass_drum(1.3, vel=1.0)
    for bar_idx in (0, 2, 4, 6, 8, 10, 12, 13, 14, 15):
        start_s = int(round(bar_idx * BGM_BAR_SEC * SR))
        vel = 1.0 if bar_idx in (0, 8, 12, 15) else 0.75
        add_note_stereo(buf, start_s, bass_drum_hit, pan=0.0, gain=0.34 * vel)

    wet_mix = stereo_reverb_folded(buf, rng, rt60=2.15, wet=0.32, damp_hz=3500.0)
    mix = wet_mix + strings * 0.80
    mix = apply_loop_zero_crossfade(mix, fade_samples=1024)
    return soft_limit_and_normalize(mix, target_dbtp=-5.0)


# ---------------------------------------------------------------------------
# 4-7: 4-Layer Steam Airship 3D SFX Generators (Mono 1ch)
# ---------------------------------------------------------------------------
def generate_airship_whistle() -> np.ndarray:
    """One-Shot (3.80s, 167,580 samples, Mono): 1900s dual-chime brass steam whistle.

    D4 293.66 Hz + A4 440.38 Hz, pressure-scoop attack -35c, pressure-sag release -45c,
    plus dual-BPF pressurized steam hiss. Peak target -3.5 dBTP.
    """
    rng = make_rng(4)
    n = 167_580
    t = np.arange(n) / SR

    cents = np.zeros(n, dtype=np.float64)
    atk_end = 0.30
    rel_start = 2.55
    rel_end = 3.65

    m_atk = t < atk_end
    u_atk = t[m_atk] / atk_end
    cents[m_atk] = -35.0 * (1.0 - np.sin(0.5 * np.pi * u_atk) ** 1.3)

    m_rel = t >= rel_start
    u_rel = np.clip((t[m_rel] - rel_start) / (rel_end - rel_start), 0.0, 1.0)
    cents[m_rel] = -45.0 * (u_rel ** 1.45)

    vib_env = np.clip((t - 0.15) / 0.35, 0.0, 1.0) * np.clip((3.4 - t) / 0.6, 0.0, 1.0)
    cents += 4.2 * np.sin(2.0 * np.pi * 5.6 * t) * vib_env

    pitch_ratio = np.power(2.0, cents / 1200.0)

    tone_env = np.zeros(n, dtype=np.float64)
    m1 = (t >= 0.04) & (t < 0.28)
    tone_env[m1] = np.sin(0.5 * np.pi * (t[m1] - 0.04) / 0.24) ** 1.2
    m2 = (t >= 0.28) & (t < rel_start)
    tone_env[m2] = 1.0 - 0.04 * np.sin(2.0 * np.pi * 3.2 * t[m2])
    m3 = (t >= rel_start) & (t < 3.60)
    u3 = (t[m3] - rel_start) / (3.60 - rel_start)
    tone_env[m3] = np.cos(0.5 * np.pi * u3) ** 1.8

    chime = np.zeros(n, dtype=np.float64)
    cum_pitch = np.cumsum(pitch_ratio) / SR
    for base_f, weight in [(293.66, 1.0), (440.38, 0.86)]:
        phase = 2.0 * np.pi * base_f * cum_pitch
        for h, amp in [(1, 1.00), (2, 0.48), (3, 0.34), (4, 0.16), (5, 0.14), (6, 0.07), (7, 0.04)]:
            chime += weight * amp * np.sin(h * phase)
    chime *= tone_env

    raw_noise = rng.standard_normal(n)
    sos_bp1 = signal.butter(3, [1550.0 / (0.5 * SR), 3300.0 / (0.5 * SR)], btype="band", output="sos")
    sos_bp2 = signal.butter(3, [4600.0 / (0.5 * SR), 8600.0 / (0.5 * SR)], btype="band", output="sos")
    hiss1 = signal.sosfilt(sos_bp1, raw_noise)
    hiss2 = signal.sosfilt(sos_bp2, raw_noise)

    hiss_env = np.zeros(n, dtype=np.float64)
    hm1 = t < 0.14
    hiss_env[hm1] = np.sin(0.5 * np.pi * t[hm1] / 0.14)
    hm2 = (t >= 0.14) & (t < 2.65)
    hiss_env[hm2] = 0.72 + 0.28 * np.exp(-(t[hm2] - 0.14) / 0.22)
    hm3 = (t >= 2.65) & (t < 3.74)
    hiss_env[hm3] = 0.72 * (np.cos(0.5 * np.pi * (t[hm3] - 2.65) / (3.74 - 2.65)) ** 1.5)

    steam_hiss = (0.65 * hiss1 + 0.45 * hiss2) * hiss_env
    mix = chime * 0.78 + steam_hiss * 0.28
    fi = int(0.006 * SR)
    fo = int(0.08 * SR)
    mix[:fi] *= np.linspace(0.0, 1.0, fi)
    mix[-fo:] *= np.linspace(1.0, 0.0, fo)
    return soft_limit_and_normalize(mix, target_dbtp=-3.5)


def generate_airship_boiler_chug() -> np.ndarray:
    """Seamless Loop (6.00s, 264,600 samples, Mono): compound twin-cylinder steam boiler.

    2.0 Hz compound twin-cylinder chug = exact 12 cycles + 42/63 Hz firebox sub-rumble
    + 1.5s & 4.5s 3800 Hz relief-valve hiss. Peak target -4.5 dBTP.
    """
    rng = make_rng(5)
    n = 264_600
    t = np.arange(n) / SR

    cyc = (t * 2.0) % 1.0
    hp_env = np.exp(-cyc / 0.075) * (1.0 - np.exp(-cyc / 0.008))
    cyc2 = (cyc - 0.48) % 1.0
    lp_env = 0.72 * np.exp(-cyc2 / 0.095) * (1.0 - np.exp(-cyc2 / 0.010))
    chug_env = hp_env + lp_env

    steam_mid = periodic_colored_noise(n, rng, slope=-0.25, f_low=320.0, f_high=1600.0)
    steam_hi = periodic_colored_noise(n, rng, slope=0.0, f_low=1700.0, f_high=4200.0)
    piston_thump = (
        0.55 * np.sin(2.0 * np.pi * 84.0 * t)
        + 0.35 * np.sin(2.0 * np.pi * 126.0 * t)
        + 0.20 * np.sin(2.0 * np.pi * 190.0 * t)
    ) * (hp_env + 0.65 * lp_env)
    chug_layer = (0.55 * steam_mid + 0.28 * steam_hi) * chug_env + 0.42 * piston_thump

    rumble_mod = 0.82 + 0.12 * np.sin(2.0 * np.pi * 0.5 * t) + 0.06 * np.sin(2.0 * np.pi * 1.0 * t + 0.8)
    firebox_tones = (
        0.75 * np.sin(2.0 * np.pi * 42.0 * t)
        + 0.50 * np.sin(2.0 * np.pi * 63.0 * t + 0.4)
        + 0.22 * np.sin(2.0 * np.pi * 105.0 * t)
    ) * rumble_mod
    firebox_roar = periodic_colored_noise(n, rng, slope=-1.0, f_low=26.0, f_high=125.0) * rumble_mod
    firebox_layer = 0.48 * firebox_tones + 0.36 * firebox_roar

    valve_noise = periodic_resonant_noise(n, rng, center_hz=3800.0, q=6.5)
    valve_sizzle = periodic_colored_noise(n, rng, slope=0.0, f_low=2800.0, f_high=7200.0)
    valve_env = np.zeros(n, dtype=np.float64)
    for center_s in (1.5, 4.5):
        dt = t - center_s
        mask = (dt >= 0.0) & (dt < 0.48)
        u = dt[mask]
        burst = (1.0 - np.exp(-u / 0.012)) * np.exp(-u / 0.11)
        burst *= np.clip((0.48 - u) / 0.05, 0.0, 1.0)
        valve_env[mask] += burst
    valve_layer = (0.72 * valve_noise + 0.28 * valve_sizzle) * valve_env * 0.52

    mix = chug_layer + firebox_layer + valve_layer
    mix = apply_loop_zero_crossfade(mix, fade_samples=512)
    return soft_limit_and_normalize(mix, target_dbtp=-4.5)


def generate_airship_propeller_thump() -> np.ndarray:
    """Seamless Loop (10.00s, 441,000 samples, Mono): twin 4-blade wood propellers.

    14.5 Hz (145 cycles) & 15.1 Hz (151 cycles) = exact 6 acoustic phasing beats
    + modulated blade-tip vortex noise. Peak target -4.5 dBTP.
    """
    rng = make_rng(6)
    n = 441_000
    t = np.arange(n) / SR

    def prop_wave(f: float, phase_off: float = 0.0) -> tuple[np.ndarray, np.ndarray]:
        p = 2.0 * np.pi * f * t + phase_off
        thump = (
            1.00 * np.sin(p)
            + 0.72 * np.sin(2.0 * p + 0.2)
            + 0.48 * np.sin(3.0 * p + 0.4)
            + 0.30 * np.sin(4.0 * p)
            + 0.18 * np.sin(5.0 * p)
            + 0.10 * np.sin(6.0 * p)
            + 0.06 * np.sin(8.0 * p)
        )
        env = 0.20 + 0.80 * (0.5 + 0.5 * np.cos(p)) ** 2.6
        return thump, env

    thump1, env1 = prop_wave(14.5, 0.0)
    thump2, env2 = prop_wave(15.1, 0.35)

    vortex1 = (
        0.65 * periodic_colored_noise(n, rng, slope=-0.5, f_low=180.0, f_high=1400.0)
        + 0.35 * periodic_colored_noise(n, rng, slope=-0.2, f_low=1400.0, f_high=4400.0)
    ) * env1
    vortex2 = (
        0.65 * periodic_colored_noise(n, rng, slope=-0.5, f_low=180.0, f_high=1400.0)
        + 0.35 * periodic_colored_noise(n, rng, slope=-0.2, f_low=1400.0, f_high=4400.0)
    ) * env2

    mix = 0.52 * (thump1 + thump2) + 0.34 * (vortex1 + vortex2)
    mix = apply_loop_zero_crossfade(mix, fade_samples=512)
    return soft_limit_and_normalize(mix, target_dbtp=-4.5)


def generate_airship_rigging_wind() -> np.ndarray:
    """Seamless Loop (8.00s, 352,800 samples, Mono): high-altitude rigging & hull wind.

    4 high-Q Aeolian cable singing modes tuned to D-pentatonic (370/587/880/1319 Hz)
    + 48 Hz fabric hull flutter + high-altitude airflow. Peak target -4.5 dBTP.
    """
    rng = make_rng(7)
    n = 352_800
    t = np.arange(n) / SR
    dur = 8.0

    gust_a = 0.65 + 0.35 * np.sin(2.0 * np.pi * (2.0 / dur) * t)
    gust_b = 0.60 + 0.40 * np.sin(2.0 * np.pi * (3.0 / dur) * t + 1.1)
    gust_c = 0.55 + 0.45 * np.sin(2.0 * np.pi * (4.0 / dur) * t + 2.3)

    aeolian_specs = [
        (370.0, 48.0, 0.34, gust_a),
        (587.0, 56.0, 0.32, gust_b),
        (880.0, 62.0, 0.24, gust_c),
        (1319.0, 68.0, 0.16, 0.5 * (gust_a + gust_c)),
    ]
    aeolian = np.zeros(n, dtype=np.float64)
    for hz, q, weight, mod in aeolian_specs:
        res_noise = periodic_resonant_noise(n, rng, center_hz=hz, q=q)
        sing_tone = np.sin(2.0 * np.pi * hz * t + rng.uniform(0.0, 2.0 * np.pi))
        aeolian += weight * (0.82 * res_noise + 0.18 * sing_tone) * mod

    flutter_mod = 0.55 + 0.45 * (0.5 + 0.5 * np.sin(2.0 * np.pi * 48.0 * t))
    flutter_carrier = periodic_colored_noise(n, rng, slope=-0.8, f_low=32.0, f_high=190.0)
    flutter_tone = 0.55 * np.sin(2.0 * np.pi * 48.0 * t) + 0.25 * np.sin(2.0 * np.pi * 96.0 * t)
    hull_flutter = (0.65 * flutter_carrier * flutter_mod + 0.35 * flutter_tone) * gust_b * 0.42

    air_lo = periodic_colored_noise(n, rng, slope=-0.6, f_low=140.0, f_high=950.0) * gust_a
    air_hi = periodic_colored_noise(n, rng, slope=-0.35, f_low=950.0, f_high=4200.0) * gust_c
    airflow = (0.48 * air_lo + 0.30 * air_hi) * 0.55

    mix = aeolian + hull_flutter + airflow
    mix = apply_loop_zero_crossfade(mix, fade_samples=512)
    return soft_limit_and_normalize(mix, target_dbtp=-4.5)


# ---------------------------------------------------------------------------
# Main Entry & Self-Verification
# ---------------------------------------------------------------------------
SPECS = [
    ("prologue_bgm_alley_loop.wav", generate_bgm_alley, BGM_SAMPLES, 2, -5.0, True),
    ("prologue_bgm_skybridge_loop.wav", generate_bgm_skybridge, BGM_SAMPLES, 2, -5.0, True),
    ("prologue_bgm_bridge_tower_loop.wav", generate_bgm_bridge_tower, BGM_SAMPLES, 2, -5.0, True),
    ("airship_whistle_trigger.wav", generate_airship_whistle, 167_580, 1, -3.5, False),
    ("airship_boiler_chug_loop.wav", generate_airship_boiler_chug, 264_600, 1, -4.5, True),
    ("airship_propeller_thump_loop.wav", generate_airship_propeller_thump, 441_000, 1, -4.5, True),
    ("airship_rigging_wind_loop.wav", generate_airship_rigging_wind, 352_800, 1, -4.5, True),
]


def main() -> None:
    t0 = time.perf_counter()
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    print(f"Generating 7 prologue audio assets into {OUT_DIR} (seed={SEED})...")

    for idx, (filename, gen_fn, exp_samples, exp_ch, target_dbtp, is_loop) in enumerate(SPECS, start=1):
        t_start = time.perf_counter()
        audio = gen_fn()
        dither_rng = make_rng(100 + idx)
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
