extends Node
## Distant clock-tower sounds for the Hall's time line (story hooks tower_click / bell_toll):
## a dry gear "clack" high up, and a low bronze bell struck N times. Synthesised in code so the
## hall needs no audio asset; volume is kept far away (the tower is outside the hall).

const RATE := 22050

var _player: AudioStreamPlayer
var _left := 0
var _gap := 0.0

func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.volume_db = -9.0
	add_child(_player)

func click() -> void:
	_play(_click_wav())

## Strike the bell `count` times, 2.2 s apart.
func toll(count: int) -> void:
	_left = count
	_gap = 0.0

func _process(dt: float) -> void:
	if _left <= 0:
		return
	_gap -= dt
	if _gap <= 0.0:
		_left -= 1
		_gap = 2.2
		_play(_bell_wav())

func _play(wav: AudioStreamWAV) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := AudioStreamPlayer.new()
	p.stream = wav
	p.volume_db = _player.volume_db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

static func _click_wav() -> AudioStreamWAV:
	var n := int(RATE * 0.12)
	var data := PackedByteArray()
	data.resize(n * 2)
	var seed := 17
	for i in n:
		var t := float(i) / RATE
		seed = (seed * 1103515245 + 12345) & 0x7fffffff
		var noise := float(seed % 2000) / 1000.0 - 1.0
		var v := (0.5 * noise + 0.5 * sin(TAU * 1900.0 * t)) * exp(-t * 60.0) * 0.5
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(data)

## Inharmonic partials of a large bell (hum, prime, tierce, quint, nominal), long decay.
static func _bell_wav() -> AudioStreamWAV:
	var n := int(RATE * 5.5)
	var data := PackedByteArray()
	data.resize(n * 2)
	var f := 98.0
	var partials := [[0.5, 0.35, 0.6], [1.0, 0.45, 0.9], [1.2, 0.25, 1.4], [1.5, 0.15, 1.8], [2.0, 0.3, 2.4], [2.74, 0.12, 3.5]]
	for i in n:
		var t := float(i) / RATE
		var v := 0.0
		for p in partials:
			v += float(p[1]) * sin(TAU * f * float(p[0]) * t) * exp(-t * float(p[2]))
		v *= minf(t * 400.0, 1.0) * 0.32
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32767.0))
	return _wav(data)

static func _wav(data: PackedByteArray) -> AudioStreamWAV:
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	return w
