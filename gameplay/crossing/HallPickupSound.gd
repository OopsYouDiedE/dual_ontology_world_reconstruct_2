extends RefCounted
## Short procedural pickup sounds for the Hall's bedside things (no samples): a brass watch
## chink, the lantern's glass and bail, paper pages. One AudioStreamWAV per kind, cached.

const RATE := 22050
static var _cache := {}

static func stream(kind: String) -> AudioStreamWAV:
	if not _cache.has(kind):
		_cache[kind] = _make(kind)
	return _cache[kind]

static func _make(kind: String) -> AudioStreamWAV:
	var dur := 0.22 if kind == "paper" else 0.16
	var n := int(RATE * dur)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var lp := 0.0
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		match kind:
			"watch":  # two light metal chinks
				for at: float in [0.0, 0.055]:
					var u := t - at
					if u >= 0.0:
						v += (sin(TAU * 4200.0 * u) * 0.5 + sin(TAU * 2650.0 * u) * 0.35) * exp(-u * 90.0)
			"lamp":  # glass ring over a bail creak
				v = sin(TAU * 1980.0 * t) * 0.35 * exp(-t * 18.0) + sin(TAU * 2970.0 * t) * 0.18 * exp(-t * 26.0)
				v += rng.randf_range(-1, 1) * 0.18 * exp(-t * 60.0)
			_:  # paper: filtered noise swish with a soft attack
				var env := minf(1.0, t / 0.03) * exp(-maxf(0.0, t - 0.03) * 16.0)
				lp += 0.35 * (rng.randf_range(-1, 1) - lp)
				v = lp * env * 1.1
		var fade := minf(1.0, (n - i) / (RATE * 0.01))
		var s := clampi(int(v * fade * 0.55 * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.data = pcm
	return wav
