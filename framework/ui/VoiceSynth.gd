extends Node
## Copyright-free procedural human vocal-tract mumble synthesizer (NO musical instruments).
## Generates warm, hushed human mumbling using a soft Rosenberg glottal pulse filtered
## through 3 vocal-tract formant resonators (F1/F2/F3) + breathy consonant air + natural pitch contour.

const SAMPLE_RATE := 22050

# Formant frequencies (F1, F2, F3 in Hz) for muffled, non-harsh human vowels (uh, oo, oh, mm, eh)
const VOWELS := [
	[420.0, 1080.0, 2250.0], # ə (uh)
	[340.0, 820.0, 2150.0],  # u (oo)
	[460.0, 920.0, 2200.0],  # o (oh)
	[310.0, 1150.0, 2100.0], # m (nasal hum)
	[510.0, 1320.0, 2300.0], # e (soft eh)
]

const PROFILES := {
	"hale": {
		"f0_hz": 116.0,       # Warm low baritone male voice
		"f0_span": 16.0,
		"tract_scale": 0.94,  # Slightly deeper vocal tract
		"breath": 0.14,
		"syllable_ms": 105.0,
		"gap_ms": 42.0,
		"cutoff": 1450.0,     # Keeps speech hushed & warm, never piercing
	},
	"elder": {
		"f0_hz": 98.0,        # Deep gravelly elder voice
		"f0_span": 12.0,
		"tract_scale": 0.88,
		"breath": 0.18,
		"syllable_ms": 118.0,
		"gap_ms": 54.0,
		"cutoff": 1280.0,
	},
	"resident": {
		"f0_hz": 168.0,       # Soft alto / mid-low human voice
		"f0_span": 22.0,
		"tract_scale": 1.06,
		"breath": 0.15,
		"syllable_ms": 92.0,
		"gap_ms": 38.0,
		"cutoff": 1580.0,
	},
}

## Hard ceiling of the mumble's low-pass (Hz): never bright or piercing.
const MAX_CUTOFF := 3000.0
## A new line from the same voice this soon after the last is dropped (spam guard).
const MIN_GAP_S := 0.07
## Fade at both ends of every line (s): no clicks when a line starts or is cut.
const EDGE_FADE_S := 0.01
## Maximum cached synthesized AudioStreamWAV entries (FIFO/LRU-bounded).
const MAX_CACHE_ENTRIES := 64

static var _wav_cache: Dictionary = {}
static var _wav_cache_order: Array[String] = []

static func clear_cache() -> void:
	_wav_cache.clear()
	_wav_cache_order.clear()

## One channel per voice (max polyphony 1): a new line from a speaker replaces their last one;
## different speakers may overlap. {voice id: AudioStreamPlayer}
var _channels := {}
var _last_text := {}
var _last_at := {}
var _clock := 0.0

func _process(dt: float) -> void:
	_clock += dt

func _channel(voice_id: String) -> AudioStreamPlayer:
	var p: AudioStreamPlayer = _channels.get(voice_id)
	if not is_instance_valid(p):
		p = AudioStreamPlayer.new()
		p.volume_db = -14.0
		add_child(p)
		_channels[voice_id] = p
	return p

func speak_line(text: String, speaker_id: String = "hale") -> void:
	if not is_inside_tree() or text.strip_edges().is_empty():
		return
	var voice_id := speaker_id.to_lower()
	var p := _channel(voice_id)
	if _clock - float(_last_at.get(voice_id, -1.0)) < MIN_GAP_S:
		return
	# The same line pushed again while it is still being said (e.g. a door pushed twice) keeps
	# the one already playing instead of restarting it on top of itself.
	if p.playing and str(_last_text.get(voice_id, "")) == text:
		return
	var profile: Dictionary = PROFILES.get(voice_id, PROFILES["hale"])
	var wav := synthesize_mumble_wav(text, profile)
	if wav != null:
		_last_at[voice_id] = _clock
		_last_text[voice_id] = text
		p.stop()
		p.stream = wav
		p.play()

func stop_voice() -> void:
	for p in _channels.values():
		if is_instance_valid(p):
			p.stop()
	_last_text.clear()

## Synthesizes a copyright-free human mumble AudioStreamWAV (no musical notes).
static func synthesize_mumble_wav(text: String, profile: Dictionary) -> AudioStreamWAV:
	var f0_base: float = float(profile.get("f0_hz", 116.0))
	var f0_span: float = float(profile.get("f0_span", 16.0))
	var tract_scale: float = float(profile.get("tract_scale", 0.95))
	var breath_amt: float = float(profile.get("breath", 0.14))
	var syl_samples := int(SAMPLE_RATE * float(profile.get("syllable_ms", 105.0)) / 1000.0)
	var gap_samples := int(SAMPLE_RATE * float(profile.get("gap_ms", 42.0)) / 1000.0)
	var cutoff_hz: float = minf(float(profile.get("cutoff", 1450.0)), MAX_CUTOFF)

	var cache_key := "%.1f|%.1f|%.2f|%.2f|%d|%d|%.0f|%s" % [
		f0_base, f0_span, tract_scale, breath_amt, syl_samples, gap_samples, cutoff_hz, text.strip_edges()
	]
	if _wav_cache.has(cache_key):
		var cached := _wav_cache[cache_key] as AudioStreamWAV
		if cached != null:
			_wav_cache_order.erase(cache_key)
			_wav_cache_order.append(cache_key)
			return cached

	var syllables: Array[Dictionary] = []
	var chars := text.strip_edges()
	var idx := 0
	var max_syls := 14
	while idx < chars.length() and syllables.size() < max_syls:
		var ch := chars.unicode_at(idx)
		if ch <= 32:
			idx += 1
			continue
		var is_pause := ch in [0x3002, 0xFF0C, 0xFF1F, 0xFF01, 0x2014, 0x2026, 46, 44, 63, 33]
		if is_pause:
			if not syllables.is_empty():
				syllables[-1]["tail"] = ch
			idx += 1
			continue
		syllables.append({
			"v": int((ch * 19 + idx * 7) % VOWELS.size()),
			"tail": 0,
			"seed": ch * 13 + idx * 29,
		})
		idx += 2

	if syllables.is_empty():
		return null

	var total_samples := 0
	for s in syllables:
		total_samples += syl_samples + gap_samples + (gap_samples if int(s["tail"]) != 0 else 0)
	total_samples += int(SAMPLE_RATE * 0.10)

	var pcm := PackedByteArray()
	pcm.resize(total_samples * 2)

	var dt := 1.0 / float(SAMPLE_RATE)
	var rc := 1.0 / (TAU * cutoff_hz)
	var lp_a := dt / (rc + dt)
	var lp := 0.0

	# Three parallel 2-pole formant resonator states (F1, F2, F3)
	var y1_1 := 0.0; var y1_2 := 0.0
	var y2_1 := 0.0; var y2_2 := 0.0
	var y3_1 := 0.0; var y3_2 := 0.0

	var cursor := 0
	var rng := RandomNumberGenerator.new()
	for s_i in syllables.size():
		var s: Dictionary = syllables[s_i]
		rng.seed = int(s["seed"])
		var vowel: Array = VOWELS[int(s["v"])]
		var f1: float = float(vowel[0]) * tract_scale
		var f2: float = float(vowel[1]) * tract_scale
		var f3: float = float(vowel[2]) * tract_scale

		# Resonator coefficients for F1 (BW 95Hz), F2 (BW 140Hz), and F3 (BW 190Hz)
		var r1 := exp(-PI * 95.0 * dt)
		var c1 := 2.0 * r1 * cos(TAU * f1 * dt)
		var g1 := 1.0 - r1 * r1

		var r2 := exp(-PI * 140.0 * dt)
		var c2 := 2.0 * r2 * cos(TAU * f2 * dt)
		var g2 := (1.0 - r2 * r2) * 0.48

		var r3 := exp(-PI * 190.0 * dt)
		var c3 := 2.0 * r3 * cos(TAU * f3 * dt)
		var g3 := (1.0 - r3 * r3) * 0.24

		var tail_ch := int(s["tail"])
		# Natural speech declination across sentence + punctuation contour (non-musical)
		var sentence_decl := 1.0 - 0.11 * (float(s_i) / float(maxi(syllables.size(), 1)))
		var f0_start := (f0_base + rng.randf_range(-f0_span, f0_span)) * sentence_decl
		var f0_end := f0_start * (1.16 if tail_ch in [0xFF1F, 63] else (0.84 if tail_ch in [0x3002, 46] else (1.05 if tail_ch in [0xFF0C, 44] else 0.94)))

		var phase := 0.0
		for n in syl_samples:
			var u := float(n) / float(syl_samples)
			# Soft syllable envelope with gentle consonant breath at onset
			var env := 1.0
			if u < 0.18:
				env = 0.5 - 0.5 * cos(PI * u / 0.18)
			elif u > 0.58:
				env = 0.5 + 0.5 * cos(PI * (u - 0.58) / 0.42)

			# Subtle human vocal vibrato/jitter (~5.2Hz)
			var vib := 1.0 + 0.012 * sin(float(cursor) * dt * TAU * 5.2)
			var freq := lerpf(f0_start, f0_end, u) * vib
			phase = fmod(phase + freq * dt, 1.0)

			# Soft Rosenberg glottal pulse (smooth vocal-cord wave, not harsh sawtooth/square)
			var glottal := 0.0
			if phase < 0.42:
				glottal = 0.5 * (1.0 - cos(PI * phase / 0.42))
			elif phase < 0.60:
				glottal = cos(PI * 0.5 * (phase - 0.42) / 0.18)
			glottal = (glottal - 0.35) * 1.45

			# Breathy consonant onset + aspiration noise
			var air := rng.randf_range(-1.0, 1.0) * breath_amt * (1.8 if u < 0.16 else 0.65)
			var exc := (glottal + air) * env

			# Pass through vocal-tract formant resonators F1 + F2 + F3
			var o1 := g1 * exc + c1 * y1_1 - (r1 * r1) * y1_2
			y1_2 = y1_1; y1_1 = o1
			var o2 := g2 * exc + c2 * y2_1 - (r2 * r2) * y2_2
			y2_2 = y2_1; y2_1 = o2
			var o3 := g3 * exc + c3 * y3_1 - (r3 * r3) * y3_2
			y3_2 = y3_1; y3_1 = o3

			var vocal := (o1 * 0.68 + o2 * 0.34 + o3 * 0.18) * 0.44
			lp += lp_a * (vocal - lp)

			var i16 := clampi(int(lp * 32767.0), -32768, 32767)
			var bi := cursor * 2
			pcm[bi] = i16 & 0xFF
			pcm[bi + 1] = (i16 >> 8) & 0xFF
			cursor += 1

		var rest := gap_samples + (gap_samples if tail_ch != 0 else 0)
		for _r in rest:
			y1_1 *= 0.92; y1_2 *= 0.92; y2_1 *= 0.92; y2_2 *= 0.92; y3_1 *= 0.92; y3_2 *= 0.92
			lp *= 0.94
			var i16 := clampi(int(lp * 32767.0), -32768, 32767)
			var bi := cursor * 2
			pcm[bi] = i16 & 0xFF
			pcm[bi + 1] = (i16 >> 8) & 0xFF
			cursor += 1

	_fade_edges(pcm, int(SAMPLE_RATE * EDGE_FADE_S))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm

	_wav_cache[cache_key] = wav
	_wav_cache_order.append(cache_key)
	while _wav_cache_order.size() > MAX_CACHE_ENTRIES:
		var evict_key: String = _wav_cache_order.pop_front()
		_wav_cache.erase(evict_key)
	return wav

static func _fade_edges(pcm: PackedByteArray, fade: int) -> void:
	var count := pcm.size() >> 1
	fade = mini(fade, count >> 1)
	for i in fade:
		var k := float(i) / float(maxi(fade, 1))
		for idx: int in [i, count - 1 - i]:
			var v := pcm.decode_s16(idx * 2)
			pcm.encode_s16(idx * 2, int(v * k))
