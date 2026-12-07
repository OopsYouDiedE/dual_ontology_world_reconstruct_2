extends Control
class_name Room302OpeningFilm
## The 2D painterly opening short film of Room 302 (Room302OpeningLevel plays it first).
## Six continuous Banana-painted keyframes with Ken Burns camera motion, cross-dissolves,
## atmospheric rain/snow, warm candlelight flicker, and rising cigarette smoke:
##   1 storm      weary man trudges through a rainy/snowy night toward the glowing hotel door
##   2 desk       leaning over the front desk to sign the guest register
##   3 slip_given front desk slides a paper slip across the counter to him
##   4 slip_torn  his two hands tear the paper slip in half
##   5 slip_burn  dipping one torn half into the candle flame until it catches fire
##   6 cigarette  side profile lighting his cigarette with the burning half-slip
## Drawn on a 1280 × 720 stage, letterboxed. `pace` stretches time (tests shrink it);
## Esc / Enter / Space skips to the end (every beat is still emitted, in order).

signal beat(id: String)
signal finished()

const Sound := preload("res://gameplay/observation/ObservationSound.gd")
const STAGE := Vector2(1280, 720)
const LENGTH := 22.0
const EDGE_FADE := 0.55

## [seconds, beat] — preserved in exact narrative order.
const BEATS := [
	[0.0, "storm"], [4.7, "hotel_door"], [6.0, "entered"],
	[7.0, "desk"], [8.4, "register"], [11.0, "slip_given"],
	[14.5, "slip"], [15.6, "slip_torn"], [17.5, "slip_burning"], [19.0, "cigarette_lit"],
]

const FRAME_DIR := "res://assets/textures/room302_opening/"

## Shot timeline:
## { path, start, end, dissolve, zoom0, zoom1, pan0 (normalized -1..1), pan1, fx }
const SHOTS := [
	{
		"path": FRAME_DIR + "01_storm_walk.png",
		"start": 0.0, "end": 6.8, "dissolve": 0.0,
		"zoom0": 1.07, "zoom1": 1.17,
		"pan0": Vector2(-0.35, 0.02), "pan1": Vector2(0.55, 0.08),
		"fx": "storm",
	},
	{
		"path": FRAME_DIR + "02_desk_register.png",
		"start": 6.4, "end": 11.1, "dissolve": 0.65,
		"zoom0": 1.02, "zoom1": 1.09,
		"pan0": Vector2(-0.18, 0.0), "pan1": Vector2(0.10, 0.06),
		"fx": "desk_candle",
	},
	{
		"path": FRAME_DIR + "03_desk_slip.png",
		"start": 10.7, "end": 14.6, "dissolve": 0.50,
		"zoom0": 1.04, "zoom1": 1.11,
		"pan0": Vector2(0.22, -0.05), "pan1": Vector2(-0.15, 0.08),
		"fx": "slip_candle",
	},
	{
		"path": FRAME_DIR + "04_slip_tear.png",
		"start": 14.3, "end": 17.4, "dissolve": 0.35,
		"zoom0": 1.03, "zoom1": 1.12,
		"pan0": Vector2(-0.08, 0.04), "pan1": Vector2(0.06, -0.02),
		"fx": "tear_candle",
	},
	{
		"path": FRAME_DIR + "05_slip_burn.png",
		"start": 17.1, "end": 19.2, "dissolve": 0.40,
		"zoom0": 1.04, "zoom1": 1.12,
		"pan0": Vector2(-0.12, 0.0), "pan1": Vector2(0.18, 0.06),
		"fx": "burn_flame",
	},
	{
		"path": FRAME_DIR + "06_cigarette_lit.png",
		"start": 18.8, "end": 22.0, "dissolve": 0.45,
		"zoom0": 1.02, "zoom1": 1.10,
		"pan0": Vector2(-0.08, 0.06), "pan1": Vector2(0.14, -0.08),
		"fx": "cigarette_smoke",
	},
]

const FLAME_COL := Color("ffb347")
const RAIN_COL := Color(0.82, 0.88, 0.96, 1.0)

var pace := 1.0
## Optional Callable() -> bool: may the film make a sound now.
var sound_allowed := Callable()
var playing := false
var t := 0.0

var _next_beat := 0
var _cues: Array = []
var _next_cue := 0
var _textures: Array[Texture2D] = []
var _flakes: Array[Vector4] = []
var _rain: Array[Vector4] = []
var _wind: AudioStreamPlayer
var _sfx: Array[AudioStreamPlayer] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	set_process(false)
	_load_frames()
	var rng := RandomNumberGenerator.new()
	rng.seed = 302
	for i in 140:
		_flakes.append(Vector4(rng.randf_range(0, 1380), rng.randf_range(0, 760), rng.randf_range(0.55, 1.35), rng.randf_range(1.2, 2.8)))
	for i in 160:
		_rain.append(Vector4(rng.randf_range(0, 1420), rng.randf_range(0, 760), rng.randf_range(0.85, 1.65), rng.randf_range(1.0, 1.7)))
	_wind = AudioStreamPlayer.new()
	_wind.name = "Wind"
	_wind.stream = Sound.wind_loop()
	add_child(_wind)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.name = "Sfx%d" % i
		add_child(p)
		_sfx.append(p)
	_cues = [
		[4.7, Sound.creak(), -10.0],
		[6.1, Sound.thud(), -12.0],
		[15.5, Sound.paper_tear(), -6.0],
		[17.5, Sound.lighter(), -8.0],
	]

func _load_frames() -> void:
	_textures.clear()
	for s in SHOTS:
		var path := str(s["path"])
		var tex: Texture2D = null
		if ResourceLoader.exists(path):
			tex = load(path) as Texture2D
		if tex == null:
			var abs_path := ProjectSettings.globalize_path(path)
			if FileAccess.file_exists(abs_path):
				var img := Image.load_from_file(abs_path)
				if img != null and not img.is_empty():
					tex = ImageTexture.create_from_image(img)
		_textures.append(tex)

## Plays the film from the start; returns when it is over (or skipped).
func play() -> void:
	t = 0.0
	_next_beat = 0
	_next_cue = 0
	visible = true
	playing = true
	if _sound_on():
		_wind.volume_db = -8.0
		_wind.play()
	set_process(true)
	queue_redraw()
	await finished

func skip() -> void:
	if not playing:
		return
	t = LENGTH
	_emit_due()
	_end()

func _process(delta: float) -> void:
	if not playing:
		return
	t += delta / maxf(pace, 0.001)
	_emit_due()
	while _next_cue < _cues.size() and t >= float(_cues[_next_cue][0]):
		_play(_cues[_next_cue][1], float(_cues[_next_cue][2]))
		_next_cue += 1
	_wind.volume_db = -8.0 if t < 6.6 else (-24.0 if t < 14.4 else -32.0)
	queue_redraw()
	if t >= LENGTH:
		_end()

func _emit_due() -> void:
	while _next_beat < BEATS.size() and t >= float(BEATS[_next_beat][0]):
		beat.emit(str(BEATS[_next_beat][1]))
		_next_beat += 1

func _end() -> void:
	playing = false
	set_process(false)
	_wind.stop()
	finished.emit()

func _input(event: InputEvent) -> void:
	if not playing or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var code := (event as InputEventKey).physical_keycode
	if code == KEY_ESCAPE or code == KEY_ENTER or code == KEY_SPACE:
		get_viewport().set_input_as_handled()
		skip()

func _sound_on() -> bool:
	return not sound_allowed.is_valid() or bool(sound_allowed.call())

func _play(stream: AudioStream, volume_db: float) -> void:
	if not _sound_on():
		return
	var p := _sfx[0] if not _sfx[0].playing else _sfx[1]
	p.stream = stream
	p.volume_db = volume_db
	p.play()

# ── drawing ──────────────────────────────────────────────────────────────────

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var k := minf(size.x / STAGE.x, size.y / STAGE.y)
	var off := (size - STAGE * k) * 0.5
	draw_set_transform(off, 0.0, Vector2(k, k))
	draw_rect(Rect2(Vector2.ZERO, STAGE), Color("07090e"))

	# Render active shots (with smooth cross-dissolves where shots overlap).
	for i in SHOTS.size():
		var s: Dictionary = SHOTS[i]
		var start_t := float(s["start"])
		var end_t := float(s["end"])
		if t < start_t or t > end_t:
			continue
		var dissolve := float(s["dissolve"])
		var alpha := 1.0
		if dissolve > 0.0 and t < start_t + dissolve:
			alpha = _smoothstep((t - start_t) / dissolve)
		_draw_shot(i, s, alpha)

	_draw_vignette()

	# Letterbox bars & start/end fade.
	var bar_h := 34.0
	draw_rect(Rect2(0, 0, STAGE.x, bar_h), Color.BLACK)
	draw_rect(Rect2(0, STAGE.y - bar_h, STAGE.x, bar_h), Color.BLACK)
	var fade_a := _edge_fade()
	if fade_a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, STAGE), Color(0, 0, 0, fade_a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_shot(idx: int, s: Dictionary, alpha: float) -> void:
	var start_t := float(s["start"])
	var end_t := float(s["end"])
	var u := clampf((t - start_t) / maxf(end_t - start_t, 0.001), 0.0, 1.0)
	var ease_u := _ease_in_out(u)
	var zoom := lerpf(float(s["zoom0"]), float(s["zoom1"]), ease_u)
	var pan: Vector2 = (s["pan0"] as Vector2).lerp(s["pan1"] as Vector2, ease_u)

	# Subtle camera jolt right when the paper tears (t ~ 15.55s).
	var shake := Vector2.ZERO
	if idx == 3 and t >= 15.5 and t < 15.95:
		var dt := (t - 15.5) / 0.45
		var env := (1.0 - dt) * (1.0 - dt)
		shake = Vector2(sin(dt * 42.0) * 5.0, cos(dt * 31.0) * 3.0) * env

	var draw_size := STAGE * zoom
	var slack := (draw_size - STAGE) * 0.5
	var pos := -slack - Vector2(pan.x * slack.x, pan.y * slack.y) + shake
	var rect := Rect2(pos, draw_size)

	if idx < _textures.size() and _textures[idx] != null:
		draw_texture_rect(_textures[idx], rect, false, Color(1, 1, 1, alpha))

	# Subtle live atmospheric overlays matching each Banana keyframe.
	match str(s["fx"]):
		"storm":
			_fx_storm(t - start_t, alpha)
		"desk_candle":
			_fx_candle_glow(Vector2(805, 480), 210.0, t, alpha * 0.16)
		"slip_candle":
			_fx_candle_glow(Vector2(1210, 415), 250.0, t, alpha * 0.18)
		"tear_candle":
			_fx_candle_glow(Vector2(1180, 445), 240.0, t, alpha * 0.18)
		"burn_flame":
			_fx_candle_glow(Vector2(855, 340), 290.0, t, alpha * 0.24)
		"cigarette_smoke":
			_fx_cigarette_smoke(t - start_t, alpha)

func _fx_storm(u: float, alpha: float) -> void:
	# Slanting rain streaks & drifting snow flecks.
	for r in _rain:
		var x := fposmod(r.x - 280.0 * r.z * u, 1420.0) - 70.0
		var y := fposmod(r.y + 620.0 * r.z * u, 760.0) - 20.0
		draw_line(Vector2(x, y), Vector2(x + 12.0 * r.z, y - 26.0 * r.z), Color(RAIN_COL, 0.22 * alpha), r.w)
	for f in _flakes:
		var x := fposmod(f.x - 190.0 * f.z * u + sin(u * 2.1 + f.y * 0.02) * 14.0, 1380.0) - 50.0
		var y := fposmod(f.y + 150.0 * f.z * u, 760.0) - 20.0
		draw_circle(Vector2(x, y), f.w * 0.85, Color(0.92, 0.95, 1.0, 0.34 * alpha))
	# Warm doorway light bloom as he nears the open hotel entrance (4.6 - 6.2s).
	var door_warmth := _ramp(u, 4.4, 5.8)
	if door_warmth > 0.0:
		_glow(Vector2(1040, 390), 340.0, FLAME_COL, 0.22 * door_warmth * alpha)

func _fx_candle_glow(center: Vector2, radius: float, u: float, strength: float) -> void:
	var flick := 0.88 + 0.09 * sin(u * 17.0) + 0.05 * sin(u * 29.0)
	_glow(center, radius * flick, FLAME_COL, strength * flick)

func _fx_cigarette_smoke(u: float, alpha: float) -> void:
	var flick := 0.85 + 0.11 * sin(u * 19.0) + 0.06 * sin(u * 33.0)
	_glow(Vector2(810, 465), 250.0 * flick, FLAME_COL, 0.22 * alpha * flick)
	# Animated rising translucent smoke puffs curling up from the lit cigarette tip.
	var tip := Vector2(785, 480)
	for i in 8:
		var age := fposmod(u * 0.95 + i * 0.42, 3.2)
		var life := age / 3.2
		var p := tip + Vector2(22.0 * life + sin(age * 2.4 + i) * (10.0 + 18.0 * life), -age * 92.0)
		var rad := 10.0 + age * 14.0
		var a := sin(life * PI) * 0.14 * alpha
		if a > 0.005:
			draw_circle(p, rad, Color(0.76, 0.82, 0.90, a))

func _draw_vignette() -> void:
	var edge := Color(0.02, 0.03, 0.05, 0.42)
	var clear := Color(0.02, 0.03, 0.05, 0.0)
	_grad_rect(Rect2(0, 0, STAGE.x, 120), edge, clear, true)
	_grad_rect(Rect2(0, STAGE.y - 120, STAGE.x, 120), clear, edge, true)
	_grad_rect(Rect2(0, 0, 140, STAGE.y), edge, clear, false)
	_grad_rect(Rect2(STAGE.x - 140, 0, 140, STAGE.y), clear, edge, false)

func _grad_rect(r: Rect2, c0: Color, c1: Color, vertical: bool) -> void:
	var cols := PackedColorArray([c0, c0, c1, c1]) if vertical else PackedColorArray([c0, c1, c1, c0])
	draw_polygon(
		PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		cols
	)

func _glow(c: Vector2, radius: float, col: Color, strength: float) -> void:
	for i in 6:
		draw_circle(c, radius * (1.0 - i / 6.0), Color(col, strength / 6.0))

func _edge_fade() -> float:
	var a := 1.0 - t / EDGE_FADE
	a = maxf(a, 1.0 - (LENGTH - t) / EDGE_FADE)
	return clampf(a, 0.0, 1.0)

static func _ramp(u: float, a: float, b: float) -> float:
	return clampf((u - a) / maxf(b - a, 0.0001), 0.0, 1.0)

static func _smoothstep(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)

static func _ease_in_out(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return 0.5 - 0.5 * cos(c * PI)
