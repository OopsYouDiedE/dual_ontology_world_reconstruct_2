extends RefCounted
## Short original spatial & UI cues. Synthesize each sample once, then reuse the voice.
enum Cue {
	UNFURL,
	FOLD,
	RETURN,
	BLOCK,
	BREAK,
	TICK,
	TOSS,
	RING,
	PAPER_FLIP,
	MIRROR_CLICK,
	CAMERA_SHUTTER,
	GATE_UNLOCK,
	SWITCH_TOGGLE,
	IMPACT_WOOD,
	IMPACT_METAL,
	IMPACT_STONE,
	IMPACT_FABRIC,
	SPRING_BOING,
	ROPE_CREAK,
	WOOD_CREAK,
	WHEEL_ROLL_TICK,
	WATER_PLUNGE,
}
const RATE := 22050
const LENGTH := [
	0.32, 0.24, 0.45, 0.29, 0.43, 0.16, 0.30, 0.72,
	0.26, 0.18, 0.24, 0.52, 0.20,
	0.22, 0.32, 0.28, 0.18, 0.42, 0.28, 0.26, 0.08, 0.44,
]
const _CUE_NAMES := {
	&"unfurl": Cue.UNFURL,
	&"fold": Cue.FOLD,
	&"return": Cue.RETURN,
	&"block": Cue.BLOCK,
	&"break": Cue.BREAK,
	&"tick": Cue.TICK,
	&"toss": Cue.TOSS,
	&"ring": Cue.RING,
	&"paper_flip": Cue.PAPER_FLIP,
	&"mirror_click": Cue.MIRROR_CLICK,
	&"camera_shutter": Cue.CAMERA_SHUTTER,
	&"gate_unlock": Cue.GATE_UNLOCK,
	&"switch_toggle": Cue.SWITCH_TOGGLE,
	&"impact_wood": Cue.IMPACT_WOOD,
	&"impact_metal": Cue.IMPACT_METAL,
	&"impact_stone": Cue.IMPACT_STONE,
	&"impact_fabric": Cue.IMPACT_FABRIC,
	&"spring_boing": Cue.SPRING_BOING,
	&"rope_creak": Cue.ROPE_CREAK,
	&"wood_creak": Cue.WOOD_CREAK,
	&"wheel_roll_tick": Cue.WHEEL_ROLL_TICK,
	&"water_plunge": Cue.WATER_PLUNGE,
}
static var _samples := {}
var _voices: Array[AudioStreamPlayer3D] = []
var _next := 0
var _base_volume_db := -8.0


static func cue_from_name(cue_name: StringName) -> int:
	var key := StringName(String(cue_name).strip_edges().to_lower())
	return int(_CUE_NAMES.get(key, -1))


static func _resolve_bus(preferred: StringName) -> StringName:
	if AudioServer.get_bus_index(preferred) != -1:
		return preferred
	return &"Master"


func setup(parent: Node, volume_db := -8.0, voice_count := 6) -> void:
	if parent == null:
		return
	if not _voices.is_empty():
		if is_instance_valid(_voices[0]):
			return
		_voices.clear()
		_next = 0
	_base_volume_db = volume_db
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	var bus_name := _resolve_bus(&"Sfx")
	var count := clampi(voice_count, 1, 16)
	for i in count:
		var speaker := AudioStreamPlayer3D.new()
		speaker.bus = bus_name
		speaker.unit_size = 4.0
		speaker.volume_db = volume_db
		speaker.max_distance = 22.0
		speaker.max_db = 0.0
		parent.add_child(speaker)
		_voices.append(speaker)


func play(cue: Cue, point: Vector3, pitch := 1.0, volume_db_override := NAN) -> void:
	if _voices.is_empty():
		return
	if not _samples.has(cue):
		_samples[cue] = make_sample(cue)
	var voice := _voices[_next]
	_next = (_next + 1) % _voices.size()
	if not is_instance_valid(voice):
		return
	voice.global_position = point
	voice.stream = _samples[cue]
	voice.pitch_scale = clampf(pitch, 0.35, 2.2)
	voice.volume_db = _base_volume_db if is_nan(volume_db_override) else clampf(volume_db_override, -40.0, 6.0)
	voice.play()


func play_named(cue_name: StringName, point: Vector3 = Vector3.ZERO, pitch := 1.0) -> bool:
	var cue_id := cue_from_name(cue_name)
	if cue_id < 0:
		return false
	play(cue_id as Cue, point, pitch)
	return true


func play_scaled(
	cue: Cue,
	point: Vector3,
	intensity_01: float,
	mass_kg: float = 5.0,
	pitch_jitter: float = 0.06
) -> void:
	if _voices.is_empty():
		return
	var inten := clampf(intensity_01 if is_finite(intensity_01) else 0.5, 0.05, 1.0)
	var m := maxf(mass_kg if is_finite(mass_kg) else 5.0, 0.2)
	var vol_db := lerpf(-22.0, -3.0, pow(inten, 0.7))
	var mass_pitch := clampf(pow(5.0 / m, 0.16), 0.68, 1.38)
	var vel_pitch := 1.0 + 0.10 * (inten - 0.5)
	var jitter := 1.0 + randf_range(-absf(pitch_jitter), absf(pitch_jitter))
	play(cue, point, mass_pitch * vel_pitch * jitter, vol_db)


func play_named_scaled(
	cue_name: StringName,
	point: Vector3,
	intensity_01: float,
	mass_kg: float = 5.0,
	pitch_jitter: float = 0.06
) -> bool:
	var cue_id := cue_from_name(cue_name)
	if cue_id < 0:
		return false
	play_scaled(cue_id as Cue, point, intensity_01, mass_kg, pitch_jitter)
	return true


static func play_2d(parent: Node, cue: Cue, volume_db := -10.0, pitch := 1.0, bus: StringName = &"UI") -> void:
	if parent == null or not parent.is_inside_tree():
		return
	if Engine.is_editor_hint() or DisplayServer.get_name() == "headless":
		return
	if not _samples.has(cue):
		_samples[cue] = make_sample(cue)
	var player := AudioStreamPlayer.new()
	player.bus = _resolve_bus(bus)
	player.volume_db = clampf(volume_db, -40.0, 6.0)
	player.pitch_scale = clampf(pitch, 0.35, 2.2)
	player.stream = _samples[cue]
	player.finished.connect(player.queue_free)
	parent.add_child(player)
	player.play()


static func make_sample(cue: Cue) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = RATE
	var rng := RandomNumberGenerator.new()
	rng.seed = 63041 + cue
	var n := roundi(RATE * LENGTH[cue])
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	var air := 0.0
	for i in n:
		var u := float(i) / n
		var t := float(i) / RATE
		var noise := rng.randf_range(-1, 1)
		air += (noise - air) * (0.26 - 0.16 * u)
		var sound := 0.0
		match cue:
			Cue.UNFURL:
				sound = (1.3 * air + 0.12 * noise) * sin(PI * u)
				var snap := t - 0.162
				if snap > 0:
					sound += (sin(TAU * 125.0 * snap) + 0.72 * noise) * exp(-42 * snap)
			Cue.FOLD:
				sound = air * sin(PI * u) + (0.37 * sin(TAU * 840 * t) + 0.44 * noise) * exp(-91 * t)
			Cue.RETURN:
				sound = (0.55 * noise + sin(TAU * t * (165 - 143 * t))) * exp(-32 * t)
				sound += (sin(TAU * t * (309 + 308 * t)) + 0.52 * sin(TAU * t * 934)) * 0.48 * exp(-9 * t)
			Cue.BLOCK, Cue.BREAK:
				sound = (sin(TAU * t * (98.0 - 64 * t)) + 1.28 * air) * exp(-21 * t)
				if cue == Cue.BREAK:
					sound += (0.49 * noise + air) * sin(TAU * 16 * t) * sin(PI * u)
			Cue.TICK:
				sound = (sin(TAU * 664 * t) * 0.64 + 0.5 * air) * exp(-36 * t)
			Cue.TOSS:
				sound = (sin(TAU * t * (128 - 140 * t)) * 0.65 + air) * exp(-20 * t) + air * sin(PI * u)
			Cue.RING:
				sound = (0.49 * sin(TAU * 659 * t) + 0.18 * sin(TAU * 1318 * t) + 0.13 * noise * exp(-60 * t)) * exp(-7 * t)
				if t > 0.082:
					sound += 0.46 * sin(TAU * 988 * (t - 0.082)) * exp(-7 * (t - 0.082))
			Cue.PAPER_FLIP:
				var rustle := (0.95 * (noise - air) + 0.65 * air) * sin(PI * u)
				sound = rustle * (0.55 + 0.45 * sin(PI * minf(1.0, u * 1.4)))
				var crease := t - 0.088
				if crease > 0.0:
					sound += (0.48 * noise + 0.24 * sin(TAU * 420.0 * crease)) * exp(-46.0 * crease)
			Cue.MIRROR_CLICK:
				sound = (0.68 * sin(TAU * 1480.0 * t) + 0.42 * sin(TAU * 2960.0 * t) + 0.34 * noise) * exp(-54.0 * t)
				sound += 0.22 * sin(TAU * 1120.0 * t) * exp(-18.0 * t)
			Cue.CAMERA_SHUTTER:
				sound = (0.62 * noise + 0.44 * sin(TAU * 1240.0 * t)) * exp(-78.0 * t)
				var close_t := t - 0.075
				if close_t > 0.0:
					sound += (0.72 * noise + 0.52 * sin(TAU * 820.0 * close_t) + 0.28 * sin(TAU * 2150.0 * close_t)) * exp(-55.0 * close_t)
			Cue.GATE_UNLOCK:
				sound = (0.52 * sin(TAU * 920.0 * t) + 0.30 * noise) * exp(-42.0 * t)
				var bolt_t := t - 0.090
				if bolt_t > 0.0:
					sound += (0.76 * sin(TAU * bolt_t * (145.0 - 45.0 * bolt_t)) + 0.55 * air) * exp(-14.0 * bolt_t)
				var latch_t := t - 0.220
				if latch_t > 0.0:
					sound += (0.48 * sin(TAU * 440.0 * latch_t) + 0.30 * sin(TAU * 660.0 * latch_t)) * exp(-9.5 * latch_t)
			Cue.SWITCH_TOGGLE:
				sound = (0.68 * sin(TAU * 1180.0 * t) + 0.48 * noise) * exp(-65.0 * t)
				var thump_t := t - 0.028
				if thump_t > 0.0:
					sound += (0.58 * sin(TAU * 260.0 * thump_t) + 0.34 * air) * exp(-34.0 * thump_t)
			Cue.IMPACT_WOOD:
				sound = (0.82 * sin(TAU * t * (145.0 - 55.0 * t)) + 0.42 * sin(TAU * 420.0 * t) * exp(-38.0 * t)) * exp(-19.0 * t)
				sound += 0.52 * air * exp(-46.0 * t)
			Cue.IMPACT_METAL:
				sound = (0.55 * sin(TAU * 620.0 * t) + 0.42 * sin(TAU * 1480.0 * t) + 0.28 * sin(TAU * 2610.0 * t)) * exp(-12.5 * t)
				sound += 0.50 * noise * exp(-85.0 * t)
			Cue.IMPACT_STONE:
				sound = (0.95 * sin(TAU * t * (82.0 - 30.0 * t)) + 0.68 * air) * exp(-16.0 * t)
				sound += 0.45 * noise * exp(-52.0 * t)
			Cue.IMPACT_FABRIC:
				sound = (0.55 * sin(TAU * 95.0 * t) + 0.92 * air) * exp(-18.0 * t) * sin(PI * minf(1.0, u * 1.6))
			Cue.SPRING_BOING:
				var f0 := 145.0 + 165.0 * (1.0 - exp(-9.5 * t))
				var wob := 1.0 + 0.14 * sin(TAU * 18.0 * t)
				sound = (0.62 * sin(TAU * f0 * t) + 0.28 * sin(TAU * f0 * 2.02 * t) + 0.14 * sin(TAU * f0 * 3.05 * t)) * wob * exp(-6.8 * t)
				sound += 0.35 * air * exp(-42.0 * t)
			Cue.ROPE_CREAK:
				var fm := 190.0 + 35.0 * sin(TAU * 14.0 * t)
				sound = (0.52 * sin(TAU * fm * t) + 0.48 * air) * sin(PI * u) * (0.65 + 0.35 * sin(TAU * 22.0 * t))
			Cue.WOOD_CREAK:
				var fm_w := 265.0 + 42.0 * sin(TAU * 11.0 * t)
				sound = (0.56 * sin(TAU * fm_w * t) + 0.36 * (noise - air)) * sin(PI * u) * exp(-4.5 * t)
			Cue.WHEEL_ROLL_TICK:
				sound = (0.58 * sin(TAU * 320.0 * t) + 0.34 * sin(TAU * 880.0 * t) + 0.42 * air) * exp(-68.0 * t)
			Cue.WATER_PLUNGE:
				var cavity := sin(TAU * t * (185.0 - 110.0 * minf(t, 0.35))) * exp(-12.0 * t)
				var splash := (0.85 * air + 0.35 * noise) * sin(PI * u) * exp(-4.8 * t)
				sound = 0.72 * cavity + 0.88 * splash
		var fade := minf(1.0, minf(i / 28.0, (n - 1 - i) / 124.0))
		bytes.encode_s16(i * 2, roundi(tanh(sound) * 28000 * fade))
	clip.data = bytes
	return clip
