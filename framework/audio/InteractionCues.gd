extends RefCounted
## Short original spatial cues. Synthesize each sample once, then reuse the voice.
enum Cue { UNFURL, FOLD, RETURN, BLOCK, BREAK, TICK, TOSS, RING }
const RATE := 22050
const LENGTH := [0.32, 0.24, 0.45, 0.29, 0.43, 0.16, 0.30, 0.72]
static var _samples := {}
var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0


func setup(parent: Node, volume_db := -8.0) -> void:
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	for i in 3:
		var speaker := AudioStreamPlayer3D.new()
		speaker.unit_size = 4.0
		speaker.volume_db = volume_db
		speaker.max_distance = 22.0
		parent.add_child(speaker)
		_voices.append(speaker)


func play(cue: Cue, point: Vector3, pitch := 1.0) -> void:
	if _voices.is_empty():
		return
	if not _samples.has(cue):
		_samples[cue] = make_sample(cue)
	var voice := _voices[_next]
	_next = (_next+1)%_voices.size()
	voice.global_position = point
	voice.stream = _samples[cue]
	voice.pitch_scale = pitch
	voice.play()


static func make_sample(cue: Cue) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	var rng := RandomNumberGenerator.new()
	rng.seed = 63041 + cue
	var n := roundi(RATE * LENGTH[cue])
	var bytes := PackedByteArray()
	bytes.resize(n*2)
	var air := 0.0
	for i in n:
		var u := float(i)/n
		var t := float(i)/RATE
		var noise := rng.randf_range(-1, 1)
		air += (noise-air) * (0.26 - 0.16*u)
		var sound := 0.0
		match cue:
			Cue.UNFURL:
				sound = (1.3*air + 0.12*noise)*sin(PI*u)
				var snap := t - 0.162
				if snap > 0:
					sound += (sin(TAU*125.0*snap)+0.72*noise)*exp(-42*snap)
			Cue.FOLD:
				sound = air*sin(PI*u) + (0.37*sin(TAU*840*t)+0.44*noise)*exp(-91*t)
			Cue.RETURN:
				sound = (0.55*noise + sin(TAU*t*(165-143*t)))*exp(-32*t)
				sound += (sin(TAU*t*(309+308*t))+0.52*sin(TAU*t*934))*0.48*exp(-9*t)
			Cue.BLOCK, Cue.BREAK:
				sound = (sin(TAU*t*(98.0-64*t)) + 1.28*air)*exp(-21*t)
				if cue == Cue.BREAK:
					sound += (0.49*noise + air) * sin(TAU*16*t)*sin(PI*u)
			Cue.TICK:
				sound = (sin(TAU*664*t)*0.64 + 0.5*air)*exp(-36*t)
			Cue.TOSS:
				sound = (sin(TAU*t*(128-140*t))*0.65 + air)*exp(-20*t) + air*sin(PI*u)
			Cue.RING:
				sound = (0.49*sin(TAU*659*t)+0.18*sin(TAU*1318*t)+0.13*noise*exp(-60*t))*exp(-7*t)
				if t > 0.082:
					sound += 0.46*sin(TAU*988*(t-0.082))*exp(-7*(t-0.082))
		var fade := minf(1.0, minf(i/28.0,(n-1-i)/124.0))
		bytes.encode_s16(i*2, roundi(tanh(sound)*28000*fade))
	clip.data = bytes
	return clip
