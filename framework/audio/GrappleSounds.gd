extends RefCounted
## Original spatial cues for the pawl, airborne cord, contact and moving drum.
enum Cue { CAST, CATCH, REEL, RETURN, DOCK }
const RATE := 22050
const LENGTH := [0.41, 0.32, 0.5, 0.30, 0.16]
static var _samples: Array[AudioStreamWAV] = []
var _voices: Array[AudioStreamPlayer3D] = []


func setup(parent: Node) -> void:
	if parent == null:
		return
	if not _voices.is_empty():
		if is_instance_valid(_voices[0]):
			return
		_voices.clear()
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	if _samples.is_empty():
		for cue in LENGTH.size():
			_samples.append(_make(cue))
	var bus_name: StringName = &"Sfx" if AudioServer.get_bus_index(&"Sfx") != -1 else &"Master"
	for clip in _samples:
		var speaker := AudioStreamPlayer3D.new()
		speaker.bus = bus_name
		speaker.stream = clip
		speaker.unit_size = 4.0
		speaker.max_distance = 26.0
		speaker.max_db = 0.0
		speaker.volume_db = -8.0
		parent.add_child(speaker)
		_voices.append(speaker)


func play(cue: Cue, point: Vector3) -> void:
	if _voices.is_empty() or cue < 0 or cue >= _voices.size():
		return
	var voice := _voices[cue]
	if not is_instance_valid(voice):
		return
	voice.global_position = point
	voice.play()


func reel(point: Vector3, active: bool) -> void:
	if _voices.is_empty():
		return
	var drum := _voices[Cue.REEL]
	if not is_instance_valid(drum):
		return
	drum.global_position = point
	if drum.playing != active:
		drum.playing = active


func stop() -> void:
	for speaker in _voices:
		if is_instance_valid(speaker):
			speaker.stop()


static func _make(cue: int) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	var rng := RandomNumberGenerator.new()
	rng.seed = 3571 + cue
	var count := roundi(RATE * LENGTH[cue])
	var pcm := PackedByteArray()
	pcm.resize(2 * count)
	var air := 0.0
	for i in count:
		var t := float(i) / RATE
		var u := float(i) / count
		var noise := rng.randf_range(-1.0, 1.0)
		air += (noise-air)*lerpf(0.76, 0.11, u)
		var mix := 0.0
		match cue:
			Cue.CAST:
				mix = (0.70*sin(TAU*176*t) + noise)*exp(-88*t)
				mix += (air + 0.13*sin(TAU*t*(820.0-730.0*t))) * (1-u) * smoothstep(0.0,0.036,t)
			Cue.CATCH:
				mix = (sin(TAU*342*t)*0.37 + sin(TAU*919*t)*0.29 + sin(TAU*1487*t)*0.12) * exp(-16*t)
				mix += (air + 0.6*sin(TAU*106*t))*exp(-65*t)
			Cue.REEL:
				var tooth := fmod(t, 1.0/28.0)
				mix = (0.18*sin(TAU*647*tooth) + air*0.39)*exp(-133*tooth) + 0.049*sin(TAU*148*t)
			Cue.RETURN:
				mix = (air*0.84+0.11*sin(TAU*t*(240+900*t))) * sin(PI*u)
			Cue.DOCK:
				mix = (sin(TAU*265*t)*0.5 + noise)*exp(-62*t)
		var fade := minf(1.0, minf(i/32.0,(count-1-i)/112.0))
		pcm.encode_s16(2*i, roundi(tanh(mix)*29500.0*fade))
	stream.data = pcm
	if cue == Cue.REEL:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream
