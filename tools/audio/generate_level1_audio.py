#!/usr/bin/env python3
"""
Generate bespoke adaptive music stems, ambiences, and physical DSP SFX
for Level 1 (`levels/whitebox/1-1/audio/*.ogg`).

Round 2 upgrades (from Audio Critic SubAgent #1):
- Strict M/S mono-sub (<130Hz) on all stereo assets -> eliminates negative low-end phase correlation.
- Restored 2-6 kHz physical transients & bright early reflections across footsteps, switches, crates, climbs, and doors.
- Cold fluorescent ballast hum + airy abyssal shimmer in corridor ambience/BGM.
- Multi-layered tectonic Dark Shift Rumble (mono sub + concrete grind + metallic stress groan + lock clunk).
- Diegetic cold-hall Shift Complete resonance (less electronic UI chime).
- Separate Vent Duct vs. Suspended Metal Bridge footsteps with distinct acoustic tails.
- New `sfx_wake_reveal_sting` for the post-wake light-on anomaly reveal.
"""
import os
import shutil
import subprocess
import tempfile
import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
OUT_DIR = "levels/whitebox/1-1/audio"
PIANO_SRC = "Music/宿命时钟-钢琴.mp3"


def _ffmpeg_bin() -> str:
    return shutil.which("ffmpeg") or "ffmpeg"


def ensure_stereo(x: np.ndarray) -> np.ndarray:
    if x.ndim == 1:
        return np.stack([x, x], axis=1)
    return x


def butter_filter(x: np.ndarray, cutoff, btype="low", order=3) -> np.ndarray:
    nyq = SR * 0.5
    if isinstance(cutoff, (list, tuple)):
        wn = [max(10.0, min(nyq * 0.95, c)) / nyq for c in cutoff]
    else:
        wn = max(10.0, min(nyq * 0.95, cutoff)) / nyq
    sos = signal.butter(order, wn, btype=btype, output="sos")
    return signal.sosfiltfilt(sos, x, axis=0)


def mono_sub(x: np.ndarray, cutoff_hz: float = 135.0) -> np.ndarray:
    """Force frequencies below cutoff_hz strictly mono via Mid/Side high-passing of Side."""
    x = ensure_stereo(x)
    mid = 0.5 * (x[:, 0] + x[:, 1])
    side = 0.5 * (x[:, 0] - x[:, 1])
    if len(x) > 64:
        side = butter_filter(side, cutoff_hz, "high", order=3)
    return np.stack([mid + side, mid - side], axis=1)


def soft_limit(x: np.ndarray, ceiling_db: float = -1.5) -> np.ndarray:
    ceiling = 10.0 ** (ceiling_db / 20.0)
    return ceiling * np.tanh(x / ceiling)


def normalize_peak(x: np.ndarray, peak_db: float = -2.0) -> np.ndarray:
    mx = float(np.max(np.abs(x))) + 1e-12
    target = 10.0 ** (peak_db / 20.0)
    return (x / mx) * target


def make_room_ir(rt60: float = 0.65, predelay_ms: float = 12.0, damp_hz: float = 4500.0, seed: int = 42) -> np.ndarray:
    rng = np.random.default_rng(seed)
    n = int(SR * (rt60 * 1.35 + predelay_ms * 0.001))
    t = np.arange(n) / SR
    decay = np.exp(-6.9078 * np.maximum(0.0, t - predelay_ms * 0.001) / max(rt60, 0.05))
    decay[t < predelay_ms * 0.001] = 0.0
    ir_l = rng.standard_normal(n) * decay
    ir_r = rng.standard_normal(n) * decay
    ir = np.stack([ir_l, ir_r], axis=1)
    # Add crisp early reflections at 8-28ms for spatial realism
    for ms, g_l, g_r in [(8.5, 0.45, 0.30), (14.2, 0.28, 0.42), (22.0, 0.25, 0.22)]:
        idx = int(ms * 0.001 * SR)
        if idx < n:
            ir[idx, 0] += g_l * 0.35
            ir[idx, 1] += g_r * 0.35
    ir = butter_filter(ir, damp_hz, "low", order=2)
    ir = mono_sub(ir, 140.0)
    ir /= (np.sqrt(np.sum(ir ** 2)) + 1e-12)
    return ir


def add_reverb(x: np.ndarray, wet: float = 0.25, rt60: float = 0.7, predelay_ms: float = 12.0, damp_hz: float = 4500.0, seed: int = 42) -> np.ndarray:
    x = ensure_stereo(x)
    ir = make_room_ir(rt60=rt60, predelay_ms=predelay_ms, damp_hz=damp_hz, seed=seed)
    n_out = len(x) + len(ir) - 1
    out = np.zeros((n_out, 2), dtype=np.float64)
    out[:len(x)] += x * (1.0 - wet)
    for ch in range(2):
        out[:, ch] += signal.fftconvolve(x[:, ch], ir[:, ch]) * wet * 2.2
    return mono_sub(out, 135.0)


def save_ogg(name: str, audio: np.ndarray, peak_db: float = -2.0, bitrate: str = "128k") -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    audio = mono_sub(ensure_stereo(audio.astype(np.float64)), 130.0)
    audio = normalize_peak(audio, peak_db=peak_db)
    pcm = np.clip(audio * 32767.0, -32767, 32767).astype(np.int16)
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        wav_path = tf.name
    try:
        wavfile.write(wav_path, SR, pcm)
        out_path = os.path.join(OUT_DIR, f"{name}.ogg")
        subprocess.run(
            [_ffmpeg_bin(), "-y", "-i", wav_path, "-c:a", "libvorbis", "-b:a", bitrate, out_path],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True,
        )
        print(f"  wrote {out_path} ({len(pcm)/SR:.2f}s)")
    finally:
        if os.path.exists(wav_path):
            os.unlink(wav_path)


def make_loop_crossfade(x: np.ndarray, xf_sec: float = 2.0) -> np.ndarray:
    x = ensure_stereo(x)
    n_xf = int(xf_sec * SR)
    if len(x) <= n_xf * 2:
        return x
    body = x[:-n_xf].copy()
    tail = x[-n_xf:]
    w = np.linspace(0.0, 1.0, n_xf)[:, None]
    body[:n_xf] = body[:n_xf] * np.sin(w * np.pi * 0.5) + tail * np.cos(w * np.pi * 0.5)
    return body


def load_piano_excerpt(start_s: float = 0.0, dur_s: float = 34.0) -> np.ndarray:
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        wav_path = tf.name
    try:
        subprocess.run(
            [_ffmpeg_bin(), "-y", "-ss", str(start_s), "-t", str(dur_s), "-i", PIANO_SRC,
             "-ar", str(SR), "-ac", "2", wav_path],
            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=True,
        )
        _, data = wavfile.read(wav_path)
        return data.astype(np.float64) / 32768.0
    finally:
        if os.path.exists(wav_path):
            os.unlink(wav_path)


# ── 1. Adaptive Music & Ambience Stems ───────────────────────────────────────

def gen_bgm_bedroom_warm() -> None:
    """Intimate late-night piano loop derived from 宿命时钟-钢琴.mp3 with natural hammer air (<7.5kHz)."""
    raw = load_piano_excerpt(start_s=0.0, dur_s=34.0)
    warm = butter_filter(raw, 7600.0, "low", order=2)
    warm = butter_filter(warm, 50.0, "high", order=2)
    warm = add_reverb(warm, wet=0.20, rt60=1.25, predelay_ms=10.0, damp_hz=4600.0, seed=101)[:len(raw)]
    loop = make_loop_crossfade(warm, xf_sec=2.5)
    save_ogg("bgm_bedroom_warm", loop, peak_db=-2.5, bitrate="160k")


def gen_bgm_corridor_liminal() -> None:
    """Cold, cavernous blue-green liminal drone: half-speed 宿命时钟 piano + glassy overtones + fluorescent cold air."""
    raw = load_piano_excerpt(start_s=4.0, dur_s=18.0)
    n_slow = len(raw) * 2
    idx = np.linspace(0, len(raw) - 1, n_slow)
    slow = np.stack([np.interp(idx, np.arange(len(raw)), raw[:, ch]) for ch in range(2)], axis=1)
    # Trim muddy <95Hz so it never clashes with footsteps or dark void sub-bass
    slow = butter_filter(slow, [95.0, 2400.0], "band", order=2)
    slow = add_reverb(slow, wet=0.68, rt60=3.2, predelay_ms=26.0, damp_hz=3200.0, seed=202)[:n_slow]

    t = np.arange(n_slow) / SR
    rng = np.random.default_rng(209)
    lfo1 = 0.65 + 0.35 * np.sin(2.0 * np.pi * 0.08 * t)
    lfo2 = 0.60 + 0.40 * np.sin(2.0 * np.pi * 0.13 * t + 1.4)
    # Mono-safe low fifth (D2=73.42, A2=110.0) + wide cold glassy upper partials (440, 659, 1174, 1760Hz)
    low_mono = (
        0.18 * np.sin(2.0 * np.pi * 73.42 * t) * lfo1
        + 0.12 * np.sin(2.0 * np.pi * 110.0 * t) * lfo2
    )
    glass_l = (
        0.07 * np.sin(2.0 * np.pi * 293.66 * t) * lfo1
        + 0.05 * np.sin(2.0 * np.pi * 659.25 * t) * lfo2
        + 0.025 * np.sin(2.0 * np.pi * 1174.66 * t) * lfo1
        + 0.014 * np.sin(2.0 * np.pi * 2349.3 * t) * lfo2
    )
    glass_r = (
        0.07 * np.sin(2.0 * np.pi * 294.10 * t + 0.5) * lfo2
        + 0.05 * np.sin(2.0 * np.pi * 658.40 * t + 0.7) * lfo1
        + 0.025 * np.sin(2.0 * np.pi * 1176.2 * t + 0.3) * lfo2
        + 0.014 * np.sin(2.0 * np.pi * 2345.0 * t + 1.1) * lfo1
    )
    # Cold teal fluorescent ballast hum (100/200/300Hz gentle buzz + 4.5-8.5kHz cold air hiss)
    ballast = (
        0.018 * np.sin(2.0 * np.pi * 100.0 * t)
        + 0.014 * np.sin(2.0 * np.pi * 200.0 * t)
        + 0.008 * np.sin(2.0 * np.pi * 300.0 * t)
    )
    cold_air = butter_filter(rng.standard_normal((n_slow, 2)), [3800.0, 8800.0], "band", order=2) * 0.032
    drone = np.stack([low_mono + glass_l + ballast, low_mono + glass_r + ballast], axis=1) + cold_air
    mix = slow * 0.58 + drone * 0.52
    loop = make_loop_crossfade(mix, xf_sec=3.0)
    save_ogg("bgm_corridor_liminal", loop, peak_db=-3.0, bitrate="160k")


def gen_amb_room_night() -> None:
    """Natural late-night bedroom room tone + airy stillness + soft distant 60 BPM clock pulse."""
    dur = 16.0
    n = int(SR * dur)
    rng = np.random.default_rng(301)
    low_room = butter_filter(rng.standard_normal((n, 2)), [45.0, 520.0], "band", order=2) * 0.28
    air_room = butter_filter(rng.standard_normal((n, 2)), [1600.0, 6200.0], "band", order=2) * 0.055
    ticks = np.zeros((n, 2))
    for sec in range(int(dur)):
        pos = int(sec * SR)
        tk_len = int(0.035 * SR)
        if pos + tk_len < n:
            tt = np.arange(tk_len) / SR
            f0 = 1680.0 if (sec % 2 == 0) else 1380.0
            imp = (np.sin(2.0 * np.pi * f0 * tt) * np.exp(-tt * 150.0) * 0.22 +
                   np.sin(2.0 * np.pi * (f0 * 2.4) * tt) * np.exp(-tt * 240.0) * 0.10)
            ticks[pos:pos + tk_len, 0] += imp * 0.85
            ticks[pos:pos + tk_len, 1] += imp * 1.00
    ticks = add_reverb(ticks, wet=0.35, rt60=0.40, predelay_ms=8.0, damp_hz=3800.0, seed=302)[:n]
    mix = low_room + air_room + ticks * 0.42
    loop = make_loop_crossfade(mix, xf_sec=1.5)
    save_ogg("amb_room_night", loop, peak_db=-6.0)


def gen_amb_dark_void() -> None:
    """Strictly mono-safe sub-bass pressure + faint cold abyssal draft when lights are OFF."""
    dur = 14.0
    n = int(SR * dur)
    rng = np.random.default_rng(401)
    t = np.arange(n) / SR
    sub = (
        0.55 * np.sin(2.0 * np.pi * 41.2 * t) * (0.75 + 0.25 * np.sin(2.0 * np.pi * 0.14 * t))
        + 0.28 * np.sin(2.0 * np.pi * 55.0 * t + 0.7) * (0.70 + 0.30 * np.cos(2.0 * np.pi * 0.09 * t))
    )
    air_low = butter_filter(rng.standard_normal(n), [40.0, 180.0], "band", order=2) * 0.32
    air_high = butter_filter(rng.standard_normal((n, 2)), [1800.0, 5400.0], "band", order=2) * 0.04
    mix = np.stack([sub * 0.48 + air_low, sub * 0.48 + air_low], axis=1) + air_high
    loop = make_loop_crossfade(mix, xf_sec=2.0)
    save_ogg("amb_dark_void", loop, peak_db=-5.0)


# ── 2. Tactile Diegetic SFX ──────────────────────────────────────────────────

def gen_footsteps() -> None:
    # Tile footsteps (3 variations): crisp ceramic shoe-heel transient (2-5.5kHz) + bright short room ER
    for i in range(3):
        rng = np.random.default_rng(500 + i)
        n = int(SR * 0.22)
        t = np.arange(n) / SR
        f_thump = (98.0 + i * 12.0) * np.exp(-t * 14.0)
        thump = np.sin(2.0 * np.pi * np.cumsum(f_thump) / SR) * np.exp(-t * 48.0) * 0.38
        heel_click = butter_filter(rng.standard_normal(n), [1800.0 + i * 200.0, 5600.0], "band", order=2) * np.exp(-t * 95.0) * 0.65
        sole_tap = butter_filter(rng.standard_normal(n), [750.0, 2400.0], "band", order=2) * np.exp(-((t - 0.018) ** 2) / 0.00012) * 0.42
        mono = thump + heel_click + sole_tap
        st = add_reverb(mono, wet=0.26, rt60=0.35, predelay_ms=8.0, damp_hz=5800.0, seed=510 + i)[:int(SR * 0.32)]
        save_ogg(f"sfx_footstep_tile_{i+1}", st, peak_db=-2.5)

    # Vent metal duct footsteps (3 variations): tight hollow sheet-metal clank + crisp scrape
    for i in range(3):
        rng = np.random.default_rng(600 + i)
        n = int(SR * 0.34)
        t = np.arange(n) / SR
        base_f = 185.0 + i * 20.0
        ring = (
            0.36 * np.sin(2.0 * np.pi * base_f * t) * np.exp(-t * 18.0)
            + 0.26 * np.sin(2.0 * np.pi * (base_f * 1.62) * t) * np.exp(-t * 24.0)
            + 0.16 * np.sin(2.0 * np.pi * (base_f * 2.85) * t) * np.exp(-t * 34.0)
        )
        clink = butter_filter(rng.standard_normal(n), [2200.0, 5800.0], "band", order=2) * np.exp(-t * 72.0) * 0.55
        hit = butter_filter(rng.standard_normal(n), [480.0, 2100.0], "band", order=2) * np.exp(-t * 58.0) * 0.42
        mono = butter_filter(ring + hit + clink, 115.0, "high", order=2)
        st = add_reverb(mono, wet=0.32, rt60=0.48, predelay_ms=9.0, damp_hz=4400.0, seed=610 + i)[:int(SR * 0.44)]
        save_ogg(f"sfx_footstep_metal_{i+1}", st, peak_db=-2.5)

    # Suspended Abyss Bridge heavy steel-truss footsteps (3 variations):
    # Round 3: +180-320Hz hollow steel-truss body, tamed 4-9kHz thin tin highs, deep dark 2.4s abyssal reverb (damp=2200Hz)
    for i in range(3):
        rng = np.random.default_rng(650 + i)
        n = int(SR * 0.46)
        t = np.arange(n) / SR
        f_truss = 205.0 + i * 24.0
        truss = (
            0.48 * np.sin(2.0 * np.pi * f_truss * t) * np.exp(-t * 12.5)
            + 0.32 * np.sin(2.0 * np.pi * (f_truss * 1.48) * t) * np.exp(-t * 17.0)
            + 0.16 * np.sin(2.0 * np.pi * (f_truss * 2.75) * t) * np.exp(-t * 28.0)
            + 0.08 * np.sin(2.0 * np.pi * (2450.0 + i * 180.0) * t) * np.exp(-t * 58.0)
        )
        heel = butter_filter(rng.standard_normal(n), [1200.0, 3600.0], "band", order=2) * np.exp(-t * 82.0) * 0.42
        body = butter_filter(rng.standard_normal(n), [160.0, 680.0], "band", order=2) * np.exp(-t * 38.0) * 0.48
        mono = butter_filter(truss + heel + body, [110.0, 3800.0], "band", order=2)
        st = add_reverb(mono, wet=0.42, rt60=2.4, predelay_ms=28.0, damp_hz=2200.0, seed=660 + i)[:int(SR * 1.35)]
        save_ogg(f"sfx_footstep_bridge_{i+1}", st, peak_db=-3.0)


def gen_door_sfx() -> None:
    # Door open: crisp brass handle press + latch click + realistic wood swing & hinge groan
    rng = np.random.default_rng(701)
    n = int(SR * 0.72)
    t = np.arange(n) / SR
    handle = butter_filter(rng.standard_normal(n), [2400.0, 6200.0], "band", order=2) * np.exp(-t * 140.0) * 0.85
    handle += np.sin(2.0 * np.pi * 1620.0 * t) * np.exp(-t * 95.0) * 0.32
    latch = butter_filter(rng.standard_normal(n), [1200.0, 4200.0], "band", order=2) * np.exp(-((t - 0.055) ** 2) / 0.00008) * 0.65
    env_c = np.exp(-((t - 0.32) ** 2) / 0.018)
    f_creak = 225.0 + 52.0 * np.sin(2.0 * np.pi * 4.5 * t)
    creak = (np.sin(2.0 * np.pi * np.cumsum(f_creak) / SR) * 0.32 +
             np.sin(2.0 * np.pi * np.cumsum(f_creak * 2.04) / SR) * 0.18 +
             np.sin(2.0 * np.pi * np.cumsum(f_creak * 3.10) / SR) * 0.09) * env_c * 0.42
    air_whoosh = butter_filter(rng.standard_normal(n), [280.0, 1400.0], "band", order=2) * env_c * 0.20
    st = add_reverb(handle + latch + creak + air_whoosh, wet=0.25, rt60=0.45, predelay_ms=10.0, damp_hz=4500.0, seed=702)[:int(SR * 0.88)]
    save_ogg("sfx_door_open", st, peak_db=-2.0)

    # Door close: solid wooden frame thud + crisp metallic latch snap
    rng = np.random.default_rng(703)
    n = int(SR * 0.55)
    t = np.arange(n) / SR
    f_thud = 82.0 * np.exp(-t * 8.0)
    thud = np.sin(2.0 * np.pi * np.cumsum(f_thud) / SR) * np.exp(-t * 22.0) * 0.85
    wood = butter_filter(rng.standard_normal(n), [160.0, 1350.0], "band", order=2) * np.exp(-t * 36.0) * 0.65
    click = butter_filter(rng.standard_normal(n), [2000.0, 5600.0], "band", order=2) * np.exp(-((t - 0.042) ** 2) / 0.00009) * 0.55
    st = add_reverb(thud + wood + click, wet=0.26, rt60=0.52, predelay_ms=10.0, damp_hz=3800.0, seed=704)[:int(SR * 0.72)]
    save_ogg("sfx_door_close", st, peak_db=-2.0)


def gen_switch_sfx() -> None:
    # Tactile wall toggle switch ON/OFF: tamed 4-8kHz harshness + tiled-wall early reflections
    for is_on, name in [(True, "sfx_switch_on"), (False, "sfx_switch_off")]:
        rng = np.random.default_rng(801 if is_on else 802)
        n = int(SR * 0.34)
        t = np.arange(n) / SR
        f1 = 1950.0 if is_on else 1450.0
        f2 = 2750.0 if is_on else 1150.0
        snap1 = (butter_filter(rng.standard_normal(n), [f1 * 0.72, f1 * 1.32], "band", order=2)
                 * np.exp(-t * 145.0)) * 0.78
        snap2 = (butter_filter(rng.standard_normal(n), [f2 * 0.72, f2 * 1.32], "band", order=2)
                 * np.exp(-((t - 0.022) ** 2) / 0.00005)) * 0.68
        body = np.sin(2.0 * np.pi * (360.0 if is_on else 255.0) * t) * np.exp(-t * 68.0) * 0.45
        hum = np.sin(2.0 * np.pi * 120.0 * t) * np.exp(-t * 8.0) * (0.14 if is_on else 0.04)
        mono = butter_filter(snap1 + snap2 + body + hum, 4200.0, "low", order=2)
        st = add_reverb(mono, wet=0.24, rt60=0.32, predelay_ms=7.0, damp_hz=4000.0, seed=810)[:int(SR * 0.38)]
        save_ogg(name, st, peak_db=-3.0)


def gen_bed_settle() -> None:
    """Realistic mattress compression spring + crisp linen cloth rustle + soft low heartbeat sink."""
    rng = np.random.default_rng(850)
    n = int(SR * 1.40)
    t = np.arange(n) / SR
    # Two-beat linen rustle (sitting down + pulling blanket)
    e1 = np.exp(-((t - 0.28) ** 2) / 0.025)
    e2 = np.exp(-((t - 0.78) ** 2) / 0.045)
    cloth = butter_filter(rng.standard_normal((n, 2)), [420.0, 3200.0], "band", order=2) * (e1 * 0.55 + e2 * 0.45)[:, None]
    # Subtle wooden bedframe/spring creak
    f_sp = 118.0 - 24.0 * np.clip(t / 0.8, 0.0, 1.0)
    spring = np.sin(2.0 * np.pi * np.cumsum(f_sp) / SR) * e1 * 0.32
    # Deep muffled double-heartbeat (lub-dub at 0.55s and 0.74s)
    hb = (
        np.sin(2.0 * np.pi * 54.0 * np.maximum(0.0, t - 0.52)) * np.exp(-np.maximum(0.0, t - 0.52) * 18.0) * (t >= 0.52) * 0.45
        + np.sin(2.0 * np.pi * 48.0 * np.maximum(0.0, t - 0.72)) * np.exp(-np.maximum(0.0, t - 0.72) * 20.0) * (t >= 0.72) * 0.35
    )
    mix = cloth + (spring + hb)[:, None]
    mix = add_reverb(mix, wet=0.20, rt60=0.40, predelay_ms=8.0, damp_hz=3200.0, seed=851)[:n]
    save_ogg("sfx_bed_settle", mix, peak_db=-3.0)


def gen_dark_shift_rumble() -> None:
    """Round 3 physical architectural reconfiguration: controlled sub (>36Hz), grainy masonry/concrete scrape + timber/iron stress creaks + settled lock."""
    dur = 2.40
    n = int(SR * dur)
    rng = np.random.default_rng(901)
    t = np.arange(n) / SR
    env = np.sin(np.pi * np.clip(t / 2.25, 0.0, 1.0)) ** 0.75

    # 1. Restrained mono sub-pressure (44..58Hz, -4dB leaner so no limiter pumping)
    f_sub = 46.0 + 7.0 * np.sin(2.0 * np.pi * 0.40 * t)
    sub = np.sin(2.0 * np.pi * np.cumsum(f_sub) / SR) * 0.28

    # 2. Granular stone/concrete masonry friction (300Hz..1.9kHz) with irregular physical stick-slip bursts
    grains = np.zeros(n)
    for k in range(34):
        tk = 0.08 + (k / 34.0) * 2.05 + rng.uniform(-0.025, 0.025)
        idx = int(np.clip(tk * SR, 0, n - 1))
        gl = int(SR * rng.uniform(0.035, 0.085))
        if idx + gl < n:
            gt = np.arange(gl) / SR
            g_env = np.sin(np.pi * gt / (gl / SR)) ** 1.2
            grains[idx:idx + gl] += rng.standard_normal(gl) * g_env * rng.uniform(0.4, 1.0)
    stone_l = butter_filter(grains + rng.standard_normal(n) * 0.18, [300.0, 1750.0], "band", order=3) * 0.72
    stone_r = butter_filter(np.roll(grains, 420) + rng.standard_normal(n) * 0.18, [320.0, 1850.0], "band", order=3) * 0.72

    # 3. Structural timber/iron stress creaks (irregular resonant impulses at 280-900Hz)
    creak = np.zeros(n)
    for tk, fc in [(0.38, 310.0), (0.74, 465.0), (1.28, 265.0), (1.68, 540.0)]:
        idx = int(tk * SR)
        cl = int(0.32 * SR)
        if idx + cl < n:
            ct = np.arange(cl) / SR
            f_slide = fc * (1.0 - 0.14 * ct / 0.32) + 8.0 * np.sin(2.0 * np.pi * 16.0 * ct)
            c_env = np.sin(np.pi * ct / 0.32) ** 1.6
            creak[idx:idx + cl] += (np.sin(2.0 * np.pi * np.cumsum(f_slide) / SR) * 0.24 +
                                    np.sin(2.0 * np.pi * np.cumsum(f_slide * 1.98) / SR) * 0.12) * c_env

    # 4. Distant masonry dust/flecks (1.4-3.8kHz)
    grit = butter_filter(rng.standard_normal((n, 2)), [1400.0, 3600.0], "band", order=2) * (0.20 + 0.80 * np.sin(2.0 * np.pi * 3.7 * t) ** 4)[:, None] * 0.14

    # 5. Heavy stone/beam lock-in clunk around t=1.04s
    tc = np.maximum(0.0, t - 1.02)
    clunk = (np.sin(2.0 * np.pi * 98.0 * tc) * np.exp(-tc * 24.0) * 0.42 +
             butter_filter(rng.standard_normal(n), [480.0, 2200.0], "band", order=2) * np.exp(-tc * 48.0) * 0.38) * (t >= 1.02)

    mix = np.stack([
        (sub + stone_l + creak) * env + clunk,
        (sub + stone_r + creak * 0.92) * env + clunk,
    ], axis=1) + grit * env[:, None]
    mix = butter_filter(mix, 36.0, "high", order=3)
    mix = add_reverb(mix, wet=0.30, rt60=1.25, predelay_ms=16.0, damp_hz=2800.0, seed=902)[:n]
    save_ogg("sfx_dark_shift_rumble", mix, peak_db=-3.5)


def gen_shift_complete() -> None:
    """Round 3 acoustic lock-in: heavy iron beam settling + warm felt-piano harmonic resonance (zero electronic UI bell)."""
    rng = np.random.default_rng(950)
    n = int(SR * 1.50)
    t = np.arange(n) / SR
    # Physical mechanical iron bolt/beam locking into position
    f_lock = 118.0 * np.exp(-t * 6.0)
    lock_body = np.sin(2.0 * np.pi * np.cumsum(f_lock) / SR) * np.exp(-t * 22.0) * 0.58
    lock_snap = butter_filter(rng.standard_normal(n), [950.0, 3200.0], "band", order=2) * np.exp(-t * 68.0) * 0.48
    # Soft 14ms felt-piano hammer attack + warm D4/A4/D5 acoustic string bloom (ties back to 宿命时钟 piano!)
    soft_atk = 1.0 - np.exp(-t / 0.014)
    felt = (
        0.30 * np.sin(2.0 * np.pi * 293.66 * t) * np.exp(-t * 1.9)
        + 0.22 * np.sin(2.0 * np.pi * 440.00 * t) * np.exp(-t * 2.4)
        + 0.12 * np.sin(2.0 * np.pi * 587.33 * t) * np.exp(-t * 3.1)
        + 0.05 * np.sin(2.0 * np.pi * 880.00 * t) * np.exp(-t * 4.5)
    ) * soft_atk
    felt_hammer = butter_filter(rng.standard_normal(n), [350.0, 1400.0], "band", order=2) * np.exp(-t * 90.0) * 0.16
    dry = np.stack([lock_body + lock_snap + felt + felt_hammer, lock_body + lock_snap + felt * 0.96 + felt_hammer], axis=1)
    st = add_reverb(dry, wet=0.40, rt60=2.0, predelay_ms=20.0, damp_hz=3000.0, seed=951)[:int(SR * 1.95)]
    save_ogg("sfx_shift_complete", st, peak_db=-4.0)


def gen_climb_and_land() -> None:
    # Climb vault effort: crisp palm/wood contact transient + dresser creak + cloth rustle
    rng = np.random.default_rng(1001)
    n = int(SR * 0.48)
    t = np.arange(n) / SR
    palm = butter_filter(rng.standard_normal(n), [1100.0, 4200.0], "band", order=2) * np.exp(-t * 85.0) * 0.62
    f_grab = 135.0 * np.exp(-t * 10.0)
    grab = np.sin(2.0 * np.pi * np.cumsum(f_grab) / SR) * np.exp(-t * 28.0) * 0.48
    shoe = butter_filter(rng.standard_normal(n), [1600.0, 5000.0], "band", order=2) * np.exp(-((t - 0.11) ** 2) / 0.0004) * 0.50
    cloth = butter_filter(rng.standard_normal(n), [550.0, 2800.0], "band", order=2) * np.exp(-((t - 0.18) ** 2) / 0.009) * 0.35
    st = add_reverb(palm + grab + shoe + cloth, wet=0.22, rt60=0.35, predelay_ms=8.0, damp_hz=4800.0, seed=1002)[:int(SR * 0.54)]
    save_ogg("sfx_climb", st, peak_db=-2.5)

    # Vent drop landing in cavernous corridor: solid thud + shoe grit + wide corridor tail
    rng = np.random.default_rng(1003)
    n = int(SR * 0.65)
    t = np.arange(n) / SR
    f_impact = 72.0 * np.exp(-t * 9.0)
    impact = np.sin(2.0 * np.pi * np.cumsum(f_impact) / SR) * np.exp(-t * 19.0) * 0.85
    grit = butter_filter(rng.standard_normal(n), [650.0, 4800.0], "band", order=2) * np.exp(-t * 42.0) * 0.65
    st = add_reverb(impact + grit, wet=0.36, rt60=1.6, predelay_ms=22.0, damp_hz=4200.0, seed=1004)[:int(SR * 1.25)]
    save_ogg("sfx_vent_land", st, peak_db=-2.0)

    # Distinct Vent Back-Seal: heavy metallic/stone hatch slam behind player with crisp 1.5-4.5kHz latch transient
    rng = np.random.default_rng(1005)
    n = int(SR * 1.05)
    t = np.arange(n) / SR
    # Short slide-shut whoosh (0.0..0.14s) -> heavy stone+metal slam at t=0.14s
    slide = butter_filter(rng.standard_normal(n), [400.0, 2200.0], "band", order=2) * np.exp(-((t - 0.07) ** 2) / 0.002) * 0.38
    ts = np.maximum(0.0, t - 0.14)
    slam_low = np.sin(2.0 * np.pi * 62.0 * ts) * np.exp(-ts * 9.0) * (t >= 0.14) * 0.85
    slam_clang = (
        butter_filter(rng.standard_normal(n), [1400.0, 4600.0], "band", order=2) * np.exp(-ts * 48.0) * 0.72
        + np.sin(2.0 * np.pi * 420.0 * ts) * np.exp(-ts * 22.0) * 0.30
    ) * (t >= 0.14)
    st = add_reverb(slide + slam_low + slam_clang, wet=0.42, rt60=1.8, predelay_ms=26.0, damp_hz=3600.0, seed=1006)[:int(SR * 1.55)]
    save_ogg("sfx_vent_backseal", st, peak_db=-2.0)


def gen_crate_slide() -> None:
    """Round 3 heavy wooden crate dragging on cold tile: 95Hz HPF, carved 120-220Hz mud, genuine irregular wood stick-slip micro-grains."""
    rng = np.random.default_rng(1101)
    dur = 0.95
    n = int(SR * dur)
    t = np.arange(n) / SR
    env = np.sin(np.pi * np.clip(t / dur, 0.0, 1.0)) ** 0.55

    # Authentic dry wood-on-tile stick-slip micro-impulses (uneven chatter grains)
    chatter = np.zeros(n)
    cursor = 0.04
    while cursor < 0.84:
        idx = int(cursor * SR)
        gl = int(SR * rng.uniform(0.012, 0.028))
        if idx + gl < n:
            gt = np.arange(gl) / SR
            f_w = rng.uniform(290.0, 620.0)
            grain = (np.sin(2.0 * np.pi * f_w * gt) * 0.45 + rng.standard_normal(gl) * 0.55) * np.exp(-gt * 140.0)
            chatter[idx:idx + gl] += grain * rng.uniform(0.45, 1.0)
        cursor += rng.uniform(0.022, 0.048)

    dry_scrape = butter_filter(chatter, [850.0, 3200.0], "band", order=2) * 0.85
    wood_box = butter_filter(chatter, [240.0, 720.0], "band", order=3) * 0.62
    # Start shove & stop impact (high-passed >95Hz so never muddies corridor drone)
    thud1 = butter_filter(np.sin(2.0 * np.pi * 125.0 * t) * np.exp(-t * 34.0) * 0.48 +
                          rng.standard_normal(n) * np.exp(-t * 65.0) * 0.30, [100.0, 2600.0], "band", order=2)
    t2 = np.maximum(0.0, t - 0.80)
    thud2 = (np.sin(2.0 * np.pi * 115.0 * t2) * np.exp(-t2 * 30.0) * 0.62 +
             butter_filter(rng.standard_normal(n), [750.0, 3000.0], "band", order=2) * np.exp(-t2 * 52.0) * 0.48) * (t >= 0.80)
    mono = butter_filter((dry_scrape + wood_box) * env + thud1 + thud2, 95.0, "high", order=3)
    st = add_reverb(mono, wet=0.28, rt60=1.1, predelay_ms=16.0, damp_hz=3800.0, seed=1102)[:int(SR * 1.25)]
    save_ogg("sfx_crate_slide", st, peak_db=-3.0)


def gen_bridge_reveal_and_exit() -> None:
    """Round 3 transparent crystalline D-add9 abyssal swell: 185Hz HPF, phase-coherent mid-side width (corr >= +0.55)."""
    dur = 3.2
    n = int(SR * dur)
    t = np.arange(n) / SR
    env = (1.0 - np.exp(-t * 4.8)) * np.exp(-np.maximum(0.0, t - 0.45) * 1.15)
    atk = (
        0.18 * np.sin(2.0 * np.pi * 1174.66 * t) * np.exp(-t * 4.5)
        + 0.13 * np.sin(2.0 * np.pi * 1760.0 * t) * np.exp(-t * 5.8)
        + 0.08 * np.sin(2.0 * np.pi * 2637.02 * t) * np.exp(-t * 7.5)
    )
    freqs = [(293.66, 0.30), (329.63, 0.18), (440.0, 0.24), (659.25, 0.16), (880.0, 0.10)]
    mid = atk.copy()
    side = np.zeros(n)
    for idx_f, (f, amp) in enumerate(freqs):
        mid += amp * np.sin(2.0 * np.pi * f * t + idx_f * 0.3) * env
        side += (amp * 0.26) * np.sin(2.0 * np.pi * (f * 1.0015) * t + idx_f * 0.7) * env
    chord = np.stack([mid + side, mid - side], axis=1)
    chord = butter_filter(chord, 185.0, "high", order=3)
    chord = add_reverb(chord, wet=0.42, rt60=2.3, predelay_ms=22.0, damp_hz=4400.0, seed=1201)[:int(SR * 3.6)]
    # Enforce controlled stereo width so mono fold-down stays full (corr >= +0.55)
    m = 0.5 * (chord[:, 0] + chord[:, 1])
    s = 0.5 * (chord[:, 0] - chord[:, 1]) * 0.55
    chord = np.stack([m + s, m - s], axis=1)
    save_ogg("sfx_bridge_reveal", chord, peak_db=-4.5)

    # Exit door heavy brass latch unlock + warm acoustic felt-piano D-fifth resolution (bridges back to opening piano!)
    rng = np.random.default_rng(1205)
    n = int(SR * 1.35)
    t = np.arange(n) / SR
    soft_atk = 1.0 - np.exp(-t / 0.012)
    clunk = np.sin(2.0 * np.pi * 220.0 * t) * np.exp(-t * 34.0) * 0.52 * soft_atk
    snap = butter_filter(rng.standard_normal(n), [1500.0, 4200.0], "band", order=2) * np.exp(-((t - 0.042) ** 2) / 0.00012) * 0.42
    # Warm felt-piano D4 + A4 + F#5 soft overtone bloom after latch releases (t >= 0.06s)
    tp = np.maximum(0.0, t - 0.06)
    piano_res = (
        0.26 * np.sin(2.0 * np.pi * 293.66 * tp) * np.exp(-tp * 2.1)
        + 0.20 * np.sin(2.0 * np.pi * 440.00 * tp) * np.exp(-tp * 2.6)
        + 0.10 * np.sin(2.0 * np.pi * 587.33 * tp) * np.exp(-tp * 3.4)
    ) * (1.0 - np.exp(-tp / 0.015)) * (t >= 0.06)
    st = add_reverb(clunk + snap + piano_res, wet=0.36, rt60=1.45, predelay_ms=18.0, damp_hz=3400.0, seed=1206)[:int(SR * 1.65)]
    save_ogg("sfx_exit_latch", st, peak_db=-4.2)


def gen_wake_reveal_sting() -> None:
    """Round 3 chilling anomaly sting: low piano bass + razor-thin dissonant bowed-metal/violin scrape (1.5-3.5kHz)."""
    rng = np.random.default_rng(1300)
    dur = 2.4
    n = int(SR * dur)
    t = np.arange(n) / SR
    env = (1.0 - np.exp(-t * 18.0)) * np.exp(-t * 1.45)
    bass = (0.42 * np.sin(2.0 * np.pi * 73.42 * t) + 0.20 * np.sin(2.0 * np.pi * 146.83 * t)) * np.exp(-t * 2.4)
    # Sharp unsettling bowed-string / sul ponticello metallic harmonic scrape (1.5-3.4kHz)
    bow_env = (1.0 - np.exp(-t * 45.0)) * np.exp(-t * 4.2)
    f_b1 = 1864.6 + 22.0 * np.sin(2.0 * np.pi * 6.5 * t)
    f_b2 = 1975.5 - 18.0 * np.sin(2.0 * np.pi * 5.8 * t)  # minor-second tension rub!
    bow_rosin = butter_filter(rng.standard_normal(n), [1550.0, 3500.0], "band", order=3) * bow_env * 0.24
    bow_tone = (np.sin(2.0 * np.pi * np.cumsum(f_b1) / SR) * 0.14 +
                np.sin(2.0 * np.pi * np.cumsum(f_b2) / SR) * 0.12) * bow_env
    eerie_l = (0.14 * np.sin(2.0 * np.pi * 311.13 * t) + 0.09 * np.sin(2.0 * np.pi * 622.25 * t)) * env + bow_tone + bow_rosin
    eerie_r = (0.14 * np.sin(2.0 * np.pi * 312.10 * t + 0.4) + 0.09 * np.sin(2.0 * np.pi * 620.90 * t + 0.6)) * env + bow_tone * 0.90 - bow_rosin * 0.65
    mix = np.stack([bass + eerie_l, bass + eerie_r], axis=1)
    st = add_reverb(mix, wet=0.45, rt60=2.1, predelay_ms=14.0, damp_hz=4400.0, seed=1301)[:int(SR * 2.8)]
    save_ogg("sfx_wake_reveal_sting", st, peak_db=-4.0)


def main() -> None:
    print("Generating Level 1 adaptive music & SFX (Round 3)...")
    gen_bgm_bedroom_warm()
    gen_bgm_corridor_liminal()
    gen_amb_room_night()
    gen_amb_dark_void()
    gen_footsteps()
    gen_door_sfx()
    gen_switch_sfx()
    gen_bed_settle()
    gen_dark_shift_rumble()
    gen_shift_complete()
    gen_climb_and_land()
    gen_crate_slide()
    gen_bridge_reveal_and_exit()
    gen_wake_reveal_sting()
    print("Done generating Level 1 audio assets (Round 3).")


if __name__ == "__main__":
    main()
