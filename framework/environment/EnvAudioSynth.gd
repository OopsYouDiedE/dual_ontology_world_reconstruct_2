extends RefCounted
class_name EnvAudioSynth
## Copyright-free procedural audio generator for environment-field cues (axioms IV–VII):
## distant ship foghorn / surf (H2), corridor clock tick (08), bronze hourly chime (H6),
## high-pitched cognitive tinnitus (H3), and vacuum cavity suction drone (H4).
## All streams are cached in-memory AudioStreamWAVs with zero external asset dependencies.

const RATE := 22050
static var _cache := {}

static func clear_cache() -> void:
	_cache.clear()

static func _crossfade_loop_tail(raw: PackedFloat32Array, loop_len: int, fade_len: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(loop_len)
	for i in loop_len:
		out[i] = raw[i]
	var xf := mini(fade_len, mini(loop_len, raw.size() - loop_len))
	for i in xf:
		var w := float(i) / float(maxi(xf, 1))
		out[i] = raw[i] * w + raw[loop_len + i] * (1.0 - w)
	return out

static func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var buf := PackedByteArray()
	buf.resize(samples.size() * 2)
	for i in samples.size():
		var s := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		buf[i * 2] = s & 0xFF
		buf[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = buf
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav

## Distant low-frequency ship foghorn (axiom V / H2).
static func foghorn() -> AudioStreamWAV:
	if _cache.has("foghorn"):
		return _cache["foghorn"]
	var dur := 3.2
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in n:
		var t := float(i) / RATE
		var attack := clampf(t / 0.45, 0.0, 1.0)
		var release := clampf((dur - t) / 0.85, 0.0, 1.0)
		var env := attack * release
		var wob := 1.0 + 0.008 * sin(TAU * 1.4 * t)
		var f := 76.0 * wob
		phase += TAU * f / RATE
		var s := 0.55 * sin(phase) + 0.28 * sin(phase * 1.5) + 0.14 * sin(phase * 2.0) + 0.06 * sin(phase * 3.0)
		out[i] = s * env * 0.55
	var w := _wav(out, false)
	_cache["foghorn"] = w
	return w

## Distant surf swell (axiom V / H2).
static func surf() -> AudioStreamWAV:
	if _cache.has("surf"):
		return _cache["surf"]
	var dur := 3.0
	var n := int(RATE * dur)
	var fade := int(RATE * 0.15)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var lp := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 90125
	for i in raw.size():
		var t := float(i) / RATE
		var swell := 0.5 - 0.5 * cos(TAU * t / dur)
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.94 + noise * 0.06
		raw[i] = lp * (0.25 + 0.75 * swell) * 0.9
	var out := _crossfade_loop_tail(raw, n, fade)
	var w := _wav(out, true)
	_cache["surf"] = w
	return w

## Crisp mechanical escapement tick-tock loop (1 Hz, rule 08).
static func clock_tick() -> AudioStreamWAV:
	if _cache.has("clock_tick"):
		return _cache["clock_tick"]
	var dur := 2.0
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 40812
	for beat in [[0.0, 1450.0, 1.0], [1.0, 1180.0, 0.78]]:
		var start := int(beat[0] * RATE)
		var freq: float = beat[1]
		var amp: float = beat[2]
		var len_s := int(0.032 * RATE)
		for j in len_s:
			if start + j >= n:
				break
			var t := float(j) / RATE
			var env := exp(-t * 145.0)
			var click := sin(TAU * freq * t) * 0.65 + rng.randf_range(-0.35, 0.35)
			out[start + j] += click * env * amp * 0.42
	var w := _wav(out, true)
	_cache["clock_tick"] = w
	return w

## Bronze clock-tower hourly chime (axiom VII / H6).
static func hour_chime() -> AudioStreamWAV:
	if _cache.has("hour_chime"):
		return _cache["hour_chime"]
	var dur := 4.5
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var strike := clampf(t / 0.012, 0.0, 1.0)
		var s := 0.0
		s += 0.50 * sin(TAU * 110.0 * t) * exp(-t * 0.75)
		s += 0.32 * sin(TAU * 220.0 * t) * exp(-t * 1.1)
		s += 0.22 * sin(TAU * 261.6 * t) * exp(-t * 1.45)
		s += 0.14 * sin(TAU * 329.6 * t) * exp(-t * 1.9)
		s += 0.08 * sin(TAU * 466.0 * t) * exp(-t * 2.8)
		out[i] = s * strike * 0.55
	var w := _wav(out, false)
	_cache["hour_chime"] = w
	return w

## High-frequency tinnitus ringing for H3 reversible ink-bleed warning (4.5-6.0 s).
static func tinnitus() -> AudioStreamWAV:
	if _cache.has("tinnitus"):
		return _cache["tinnitus"]
	var dur := 2.0
	var n := int(RATE * dur)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var pulse := 0.85 + 0.15 * sin(TAU * 2.5 * t)
		var s := 0.65 * sin(TAU * 3680.0 * t) + 0.35 * sin(TAU * 3920.0 * t)
		out[i] = s * pulse * 0.18
	var w := _wav(out, true)
	_cache["tinnitus"] = w
	return w

## Vacuum suction sub-bass drone for H4 open metric cavity.
static func cavity_suction() -> AudioStreamWAV:
	if _cache.has("cavity_suction"):
		return _cache["cavity_suction"]
	var dur := 2.0
	var n := int(RATE * dur)
	var fade := int(RATE * 0.12)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var lp := 0.0
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 77104
	for i in raw.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		lp = lp * 0.90 + noise * 0.10
		var f := 52.0 + 14.0 * sin(TAU * 1.5 * t)
		phase += TAU * f / RATE
		var sub := sin(phase)
		raw[i] = (0.45 * sub + 0.55 * lp) * 0.45
	var out := _crossfade_loop_tail(raw, n, fade)
	var w := _wav(out, true)
	_cache["cavity_suction"] = w
	return w
