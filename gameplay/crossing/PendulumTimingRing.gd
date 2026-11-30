extends Control
## Three-beat pendulum timing read in peripheral vision: a charge ring right of centre at
## ANCHOR (fraction of the 3D view), so the bob passing the bottom stays unobstructed in the
## middle of the screen. The ring fills toward the next bottom pass; in the last PRE_CUE_S an
## outer ring closes in and a soft tick sounds. Three beat dots below; a press leaves an early
## (cold blue) or late (amber) mark at its angle for MARK_LIFE_S; a counted beat pops the ring
## (1.0 → 1.22 → 1.0 in POP_S) and clicks a little higher each beat. Nothing here touches
## Engine.time_scale: the pendulum keeps its phase.

const UiStyle := preload("res://framework/ui/UiTheme.gd")
const R18n := preload("res://framework/ui/R18n.gd")

const ANCHOR := Vector2(0.64, 0.52)
const RADIUS := 42.0
const WIDTH := 7.0
const PRE_CUE_S := 0.30
const MARK_LIFE_S := 0.35
const POP_S := 0.16
const POP_SCALE := 1.22
## Brightness pulse of the closing ring, kept at or below 2.5 Hz (photosensitivity).
const PULSE_HZ := 2.0
const COL_TRACK := Color(0.84, 0.86, 0.89, 0.35)
const COL_FILL := Color("2f6fd0")
const COL_EARLY := Color("8fc1ff")
const COL_LATE := Color("f2a33a")
const COL_BRASS := Color("c9a35b")
const COL_INK := Color("f2efe9")

## Where the 3D view sits on screen (the ring anchors to it, not to the window).
var view_rect := Rect2()
var hits := 0
var beats := 3
## 0 just after a bottom pass → 1 at the next one.
var progress := 0.0
## Seconds left to the next bottom pass.
var to_bottom := 9.0
var elapsed_text := ""
var _marks: Array = []   # {angle, color, born}
var _pop_at := -10.0
var _time := 0.0
var _font: Font
var _cued := false
var _audio: AudioStreamPlayer

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font = UiStyle.make_font()
	_audio = AudioStreamPlayer.new()
	_audio.volume_db = -16.0
	_audio.stream = click_wav()
	add_child(_audio)
	hide()

func begin() -> void:
	hits = 0
	_marks.clear()
	elapsed_text = ""
	_cued = false
	show()
	queue_redraw()

func end() -> void:
	hide()

## Per frame while timing.
func track(bottom_progress: float, seconds_to_bottom: float, hit_count: int) -> void:
	progress = clampf(bottom_progress, 0.0, 1.0)
	to_bottom = seconds_to_bottom
	hits = hit_count
	if to_bottom <= PRE_CUE_S and not _cued:
		_cued = true
		_play(0.82, -22.0)
	elif to_bottom > PRE_CUE_S + 0.1:
		_cued = false
	queue_redraw()

## A press: offset (s) from the bottom pass, < 0 early, > 0 late; counted = it scored a beat.
func mark(offset: float, counted: bool) -> void:
	var span := 0.30
	var angle := clampf(offset / span, -1.0, 1.0) * deg_to_rad(40.0)
	var col := COL_BRASS if counted and absf(offset) <= 0.085 else (COL_EARLY if offset < 0.0 else COL_LATE)
	_marks.append({"angle": angle, "color": col, "born": _time})
	if counted:
		_pop_at = _time
		_play(1.0 + 0.06 * float(hits), -14.0)
	queue_redraw()

func _play(pitch: float, db: float) -> void:
	if is_instance_valid(_audio) and is_inside_tree():
		_audio.pitch_scale = pitch
		_audio.volume_db = db
		_audio.play()

func _process(dt: float) -> void:
	_time += dt
	if visible:
		queue_redraw()

func center() -> Vector2:
	var r := view_rect if view_rect.size.x > 1.0 else Rect2(global_position, size)
	return r.position + r.size * ANCHOR - global_position

func _draw() -> void:
	var c := center()
	var pop_t := (_time - _pop_at) / POP_S
	var scale_k := 1.0
	if pop_t >= 0.0 and pop_t < 1.0:
		scale_k = 1.0 + (POP_SCALE - 1.0) * sin(PI * pop_t)
	var r := RADIUS * scale_k
	# Closing outer ring in the last PRE_CUE_S before the bottom pass.
	if to_bottom <= PRE_CUE_S:
		var k := to_bottom / PRE_CUE_S
		var pulse := 0.65 + 0.35 * sin(TAU * PULSE_HZ * _time)
		draw_arc(c, r + 6.0 + 18.0 * k, 0.0, TAU, 56, Color(COL_BRASS, 0.55 * pulse), 1.6, true)
	draw_arc(c, r, 0.0, TAU, 64, COL_TRACK, WIDTH, true)
	var top := -PI * 0.5
	if progress > 0.002:
		draw_arc(c, r, top, top + TAU * progress, maxi(8, int(64 * progress)), COL_FILL, WIDTH + 0.5, true)
	# Press marks at their angle around 12 o'clock (the bottom pass).
	var keep: Array = []
	for m in _marks:
		var age := _time - float(m.born)
		if age > MARK_LIFE_S:
			continue
		keep.append(m)
		var a := top + float(m.angle)
		var col: Color = m.color
		col.a = 1.0 - age / MARK_LIFE_S
		draw_line(c + Vector2(cos(a), sin(a)) * (r - 9.0), c + Vector2(cos(a), sin(a)) * (r + 9.0), col, 4.0, true)
	_marks = keep
	# The key, in the middle.
	var key := Rect2(c - Vector2(19, 19), Vector2(38, 38))
	draw_rect(key, Color(0.067, 0.078, 0.094, 0.92), true)
	draw_rect(key, Color(COL_BRASS, 0.7), false, 1.2)
	if _font != null:
		draw_string(_font, c + Vector2(-7, 8), "E", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, COL_INK)
	# Beat dots.
	for i in beats:
		var p := c + Vector2((i - 1) * 18.0, RADIUS + 22.0)
		var pts := PackedVector2Array([p + Vector2(0, -5), p + Vector2(5, 0), p + Vector2(0, 5), p + Vector2(-5, 0)])
		if i < hits:
			draw_colored_polygon(pts, COL_BRASS)
		else:
			pts.append(pts[0])
			draw_polyline(pts, Color(COL_INK, 0.7), 1.4, true)
	if _font != null:
		var label := ("%s · %d/%d" % [elapsed_text, hits, beats]) if not elapsed_text.is_empty() else ("%d/%d" % [hits, beats])
		var w := _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(_font, c + Vector2(-w * 0.5, RADIUS + 46.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, COL_INK)

## A short dry tick (a watch click with a brass edge), shared by the cue and the beats.
static func click_wav() -> AudioStreamWAV:
	var rate := 22050
	var n := int(rate * 0.045)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * 140.0) * minf(1.0, t / 0.0015)
		var v := (sin(TAU * 3100.0 * t) * 0.55 + sin(TAU * 1720.0 * t) * 0.3 + rng.randf_range(-1, 1) * 0.25) * env * 0.6
		var s := clampi(int(v * 32767.0), -32768, 32767)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	return wav
