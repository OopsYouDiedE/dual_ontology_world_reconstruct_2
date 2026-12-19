extends RefCounted
## Short mono cues. Bake once per session so an impact never generates audio on the fly.
enum Cue { TAKEOFF, IMPACT, BUBBLES, JET }
const RATE := 22050
const LENGTH := [0.33, 0.94, 0.55, 0.73]
static var _bank: Array[AudioStreamWAV] = []


static func voice(cue: Cue) -> AudioStreamPlayer3D:
	if _bank.is_empty():
		for i in LENGTH.size():
			_bank.append(_bake(i))
	var speaker := AudioStreamPlayer3D.new()
	speaker.bus = &"Sfx" if AudioServer.get_bus_index(&"Sfx") != -1 else &"Master"
	speaker.stream = _bank[cue]
	speaker.unit_size = 3.0
	speaker.max_distance = 18.0
	speaker.max_db = -5.0
	return speaker


static func _bake(cue: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7124 + cue
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * LENGTH[cue]))
	var low := 0.0
	var band := 0.0
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		var noise := rng.randf_range(-1.0, 1.0)
		low += (noise - low) * 0.045
		band += (noise - band) * (0.14 + 0.52 * exp(-6.0 * t))
		match cue:
			Cue.TAKEOFF:
				samples[i] = 0.55 * sin(TAU * 112.0 * t) * exp(-32.0*t) + band * sin(PI * t / LENGTH[cue]) * 0.28
			Cue.IMPACT:
				phase += TAU * (63.0 + 98.0 * exp(-22.0*t)) / RATE
				samples[i] = (0.47 * sin(phase) + low) * exp(-15.0*t) + band * exp(-3.6*t)
			Cue.BUBBLES:
				samples[i] = low * exp(-4.0*t) * 0.55
			Cue.JET:
				phase += TAU * (85.0 + 530.0 * t) / RATE
				samples[i] = (band + 0.17 * sin(phase)) * exp(-3.8*t) * smoothstep(0.0, 0.055, t)
	# Air pockets rise in pitch as they close. Stagger both their onset and pitch.
	if cue in [Cue.IMPACT, Cue.BUBBLES, Cue.JET]:
		for i in (44 if cue == Cue.IMPACT else 20):
			var offset := int(rng.randf_range(0.015, LENGTH[cue] - 0.08) * RATE)
			var hz := rng.randf_range(240, 1800)
			var level := rng.randf_range(0.035, 0.14)
			for j in int(RATE * 0.078):
				var t := float(j) / RATE
				samples[offset+j] += level * sin(TAU * hz * t * (1.0 + 1.6 * t)) * exp(-68.0*t)
	var pcm := PackedByteArray()
	pcm.resize(samples.size()*2)
	for i in samples.size():
		var fade := minf(1.0, minf(i / 64.0, (samples.size()-1-i) / 500.0))
		pcm.encode_s16(2*i, roundi(tanh(samples[i]) * fade * 29500))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = pcm
	return stream
