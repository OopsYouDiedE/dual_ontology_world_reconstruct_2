extends RefCounted
class_name ObservationSound
## The sounds of a room rearranging itself while nobody looks, synthesised (no asset files):
## a switch, timber taking load, something heavy settling, a chain falling, a latch. Played from
## where the change happens, so shut eyes can tell where it was and that it is over.

const RATE := 22050

static var _cache := {}

static func lamp_click() -> AudioStreamWAV:
	return _cached("click", _gen_click)

static func _gen_click() -> PackedFloat32Array:
	var n := int(RATE * 0.07)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng(11)
	for i in n:
		var t := float(i) / RATE
		out[i] = (rng.randf_range(-1.0, 1.0) * exp(-t * 220.0) * 0.5 + sin(TAU * 1900.0 * t) * exp(-t * 90.0) * 0.5) * 0.8
	return out

## Timber or plaster taking load: a slow stick-slip groan.
static func creak() -> AudioStreamWAV:
	return _cached("creak", _gen_creak)

static func _gen_creak() -> PackedFloat32Array:
	var n := int(RATE * 1.25)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng(23)
	var phase := 0.0
	var grit := 0.0
	for i in n:
		var t := float(i) / RATE
		var u := t / 1.25
		var freq := 82.0 + 46.0 * u + 9.0 * sin(TAU * 5.3 * t)
		phase += TAU * freq / RATE
		# Stick-slip: a saw that catches and lets go.
		var saw := fposmod(phase / TAU, 1.0) * 2.0 - 1.0
		grit = lerpf(grit, rng.randf_range(-1.0, 1.0), 0.18)
		var env := sin(PI * u) * (0.55 + 0.45 * sin(TAU * 3.1 * t))
		out[i] = (saw * 0.34 + sin(phase * 2.01) * 0.16 + grit * 0.22) * env * 0.7
	return out

## Something heavy coming to rest.
static func thud() -> AudioStreamWAV:
	return _cached("thud", _gen_thud)

static func _gen_thud() -> PackedFloat32Array:
	var n := int(RATE * 0.55)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng(37)
	var phase := 0.0
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		phase += TAU * (46.0 + 44.0 * exp(-t * 18.0)) / RATE
		low = lerpf(low, rng.randf_range(-1.0, 1.0), 0.06)
		out[i] = (sin(phase) * exp(-t * 7.5) * 0.9 + low * exp(-t * 26.0) * 0.8) * 0.9
	return out

## A door chain and its tag hitting the floor.
static func chain_drop() -> AudioStreamWAV:
	return _cached("chain", _gen_chain)

static func _gen_chain() -> PackedFloat32Array:
	var n := int(RATE * 0.8)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng(53)
	var t0 := 0.0
	for k in 9:
		var freq := rng.randf_range(2600.0, 5200.0)
		var gain := rng.randf_range(0.25, 0.6) * (1.0 - float(k) / 12.0)
		var start := int(t0 * RATE)
		for i in range(start, n):
			var t := float(i - start) / RATE
			if t > 0.12:
				break
			out[i] += sin(TAU * freq * t) * exp(-t * 55.0) * gain
		t0 += rng.randf_range(0.03, 0.09)
	return out

## One clean latch: it is over, open your eyes.
static func latch() -> AudioStreamWAV:
	return _cached("latch", _gen_latch)

static func _gen_latch() -> PackedFloat32Array:
	var n := int(RATE * 0.22)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in n:
		var t := float(i) / RATE
		var a := sin(TAU * 1500.0 * t) * exp(-t * 140.0)
		var t2 := t - 0.075
		var b := sin(TAU * 2350.0 * t2) * exp(-t2 * 120.0) if t2 > 0.0 else 0.0
		out[i] = (a * 0.55 + b * 0.75) * 0.8
	return out

## Paper torn down its length (the rule slip).
static func paper_tear() -> AudioStreamWAV:
	return _cached("tear", _gen_tear)

static func _gen_tear() -> PackedFloat32Array:
	var n := int(RATE * 0.62)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng(89)
	var hp := 0.0
	var prev := 0.0
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		hp = 0.86 * (hp + white - prev)
		prev = white
		# Fibres letting go in bursts.
		var bursts := 0.35 + 0.65 * absf(sin(TAU * 23.0 * t + sin(TAU * 7.0 * t) * 2.0))
		var env := minf(1.0, t / 0.03) * (1.0 - t / 0.62)
		out[i] = hp * bursts * env * 0.55
	return out

## A lighter wheel and the flame catching.
static func lighter() -> AudioStreamWAV:
	return _cached("lighter", _gen_lighter)

static func _gen_lighter() -> PackedFloat32Array:
	var n := int(RATE * 0.9)
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng(97)
	var low := 0.0
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		var strike := white * exp(-t * 60.0) * 0.8
		low = lerpf(low, white, 0.05)
		var flame := low * 1.6 * smoothstep(0.08, 0.2, t) * (1.0 - smoothstep(0.6, 0.9, t))
		out[i] = strike + flame * 0.5
	return out

## Wind and snow against a window (4 s loop).
static func wind_loop() -> AudioStreamWAV:
	return _cached("wind", _gen_wind, true)

static func _gen_wind() -> PackedFloat32Array:
	var n := RATE * 4
	var out := PackedFloat32Array()
	out.resize(n)
	var rng := _rng(71)
	var low := 0.0
	var mid := 0.0
	for i in n:
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, white, 0.012)
		mid = lerpf(mid, white, 0.09)
		# Whole periods over the loop, so its ends meet.
		var gust := 0.55 + 0.30 * sin(TAU * 0.25 * t) + 0.15 * sin(TAU * 0.75 * t + 1.3)
		out[i] = (low * 2.6 + (mid - low) * 0.35) * gust * 0.5
	# Cross-fade the seam.
	var fade := RATE >> 2
	for i in fade:
		var k := float(i) / fade
		out[i] = out[i] * k + out[n - fade + i] * (1.0 - k)
	out.resize(n - fade)
	return out

static func _cached(key: String, make: Callable, loop := false) -> AudioStreamWAV:
	if not _cache.has(key):
		_cache[key] = _wav(make.call(), loop)
	return _cache[key]

static func _rng(rng_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	return rng

static func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = bytes
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav
