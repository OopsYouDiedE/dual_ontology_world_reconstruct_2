extends Control
class_name Room302OpeningFilm
## The flat (2D) opening of room 302 (Room302OpeningLevel plays it first). Three drawn shots, no
## words:
##   storm  a man walks through a blizzard to the hotel door and goes in
##   desk   he signs the register; the front desk slides a slip across the counter to him
##   slip   he tears the slip in two, lights one half at the candle and his cigarette with it
## Drawn in code on a 1280 × 720 stage, letterboxed. `pace` stretches time (tests shrink it);
## Esc / Enter / Space skips to the end (every beat is still emitted, in order).

signal beat(id: String)
signal finished()

const Sound := preload("res://gameplay/observation/ObservationSound.gd")
const STAGE := Vector2(1280, 720)
const STORM_END := 7.0
const DESK_END := 14.5
const LENGTH := 22.0
const FADE := 0.5
## [seconds, beat]
const BEATS := [
	[0.0, "storm"], [4.7, "hotel_door"], [6.0, "entered"],
	[7.0, "desk"], [8.4, "register"], [11.0, "slip_given"],
	[14.5, "slip"], [15.6, "slip_torn"], [17.5, "slip_burning"], [19.0, "cigarette_lit"],
]
const INK := Color("07080b")
const COAT := Color("111117")
const HAND := Color("2c231e")
const PAPER := Color("e9dfc8")
const FLAME := Color("ffb347")
## The tear: x offsets of the torn edge, top to bottom (both halves share it).
const TEAR := [0.0, 6.0, -4.0, 5.0, -6.0, 3.0, -5.0, 4.0, 0.0]
const HALF := Vector2(110, 120)

var pace := 1.0
## Optional Callable() -> bool: may the film make a sound now.
var sound_allowed := Callable()
var playing := false
var t := 0.0

var _next_beat := 0
var _cues: Array = []
var _next_cue := 0
var _flakes: Array[Vector4] = []
var _wind: AudioStreamPlayer
var _sfx: Array[AudioStreamPlayer] = []
var _font: Font

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	set_process(false)
	_font = ThemeDB.fallback_font
	var rng := RandomNumberGenerator.new()
	rng.seed = 302
	for i in 280:
		_flakes.append(Vector4(rng.randf_range(0, 1380), rng.randf_range(0, 760), rng.randf_range(0.55, 1.4), rng.randf_range(1.0, 2.6)))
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
	_wind.volume_db = -8.0 if t < STORM_END else (-24.0 if t < DESK_END else -32.0)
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
	if t < STORM_END:
		_draw_storm(t)
	elif t < DESK_END:
		_draw_desk(t - STORM_END)
	else:
		_draw_slip(t - DESK_END)
	var a := _shot_fade()
	if a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, STAGE), Color(0, 0, 0, a))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Black at every cut: in from the start, through each cut, out at the end.
func _shot_fade() -> float:
	var a := 1.0 - t / FADE
	for cut in [STORM_END, DESK_END]:
		a = maxf(a, 1.0 - absf(t - cut) / FADE)
	a = maxf(a, 1.0 - (LENGTH - t) / FADE)
	return clampf(a, 0.0, 1.0)

static func _ramp(u: float, a: float, b: float) -> float:
	return clampf((u - a) / (b - a), 0.0, 1.0)

func _gradient(r: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))

func _glow(c: Vector2, radius: float, col: Color, strength: float) -> void:
	for i in 6:
		draw_circle(c, radius * (1.0 - i / 6.0), Color(col, strength / 6.0))

func _flame(base: Vector2, h: float, u: float, grow := 1.0) -> void:
	if grow < 0.05:
		return
	var flick := 1.0 + 0.12 * sin(u * 23.0) + 0.06 * sin(u * 37.0)
	var hh := h * flick * grow
	var w := h * 0.36 * grow
	_glow(base + Vector2(0, -hh * 0.4), h * 2.6 * grow, FLAME, 0.35)
	draw_colored_polygon(PackedVector2Array([base + Vector2(-w, 0), base + Vector2(-w * 0.7, -hh * 0.45),
		base + Vector2(sin(u * 9.0) * w * 0.3, -hh), base + Vector2(w * 0.7, -hh * 0.45), base + Vector2(w, 0),
		base + Vector2(0, w * 0.5)]), FLAME)
	draw_colored_polygon(PackedVector2Array([base + Vector2(-w * 0.45, 0), base + Vector2(0, -hh * 0.55),
		base + Vector2(w * 0.45, 0), base + Vector2(0, w * 0.3)]), Color("fff1c0"))

func _snow(u: float, strength: float, alpha: float) -> void:
	for f in _flakes:
		var x := fposmod(f.x - 430.0 * strength * f.z * u, 1380.0) - 50.0
		var y := fposmod(f.y + 250.0 * f.z * u, 760.0) - 20.0
		draw_line(Vector2(x, y), Vector2(x + 16.0 * f.z * strength, y - 9.0 * f.z), Color(1, 1, 1, alpha), f.w)

# ── shot 1: the storm ────────────────────────────────────────────────────────

func _draw_storm(u: float) -> void:
	_gradient(Rect2(0, 0, 1280, 600), Color("0a111d"), Color("1f2c3f"))
	draw_rect(Rect2(0, 600, 1280, 120), Color("7f8899"))
	draw_colored_polygon(PackedVector2Array([Vector2(0, 600), Vector2(280, 584), Vector2(600, 597), Vector2(760, 600),
		Vector2(760, 720), Vector2(0, 720)]), Color("929bab"))
	# The hotel.
	draw_rect(Rect2(760, 150, 480, 450), Color("171a21"))
	for r in 4:
		for c in 5:
			var lit := (r * 5 + c) % 3 != 0
			draw_rect(Rect2(792 + c * 88, 186 + r * 66, 40, 40), Color("d9a75e", 0.75) if lit else Color("0d0f14"))
	draw_rect(Rect2(836, 100, 308, 54), Color("120d0a"))
	var neon := 0.85 + 0.15 * sin(u * 31.0) * sin(u * 7.0)
	draw_string(_font, Vector2(866, 143), "H O T E L", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color("f0c070", neon))
	draw_colored_polygon(PackedVector2Array([Vector2(866, 452), Vector2(1014, 452), Vector2(1040, 474), Vector2(840, 474)]), Color("2a1c14"))
	var door := Rect2(900, 480, 80, 120)
	draw_rect(door, Color("24170f"))
	var open := _ramp(u, 4.6, 5.1) * (1.0 - _ramp(u, 6.0, 6.4))
	if open > 0.0:
		draw_rect(Rect2(900, 480, 80.0 * open, 120), Color("ffcf8a"))
		draw_colored_polygon(PackedVector2Array([Vector2(900, 600), Vector2(900 + 80.0 * open, 600),
			Vector2(950 + 150.0 * open, 720), Vector2(880 - 60.0 * open, 720)]), Color(1, 0.8, 0.5, 0.35 * open))
	# The guest, hunched into the wind, walks to the door and goes in.
	var walk := _ramp(u, 0.2, 5.3)
	var gone := _ramp(u, 5.3, 5.9)
	if gone < 1.0:
		_walker(Vector2(lerpf(60.0, 935.0, walk), 600.0), 0.78, u, 1.0 - gone)
	_snow(u, 1.0, 0.55)

func _walker(feet: Vector2, s: float, u: float, a: float) -> void:
	var c := Color(INK, a)
	var stride := sin(u * 7.0)
	var hip := feet + Vector2(0, -62.0 - absf(stride) * 3.0) * s
	draw_line(hip, feet + Vector2(stride * 16.0, 0) * s, c, 9.0 * s)
	draw_line(hip, feet + Vector2(-stride * 16.0, 0) * s, c, 9.0 * s)
	var lean := 14.0
	var pts := PackedVector2Array()
	for p in [Vector2(-18, 14), Vector2(20, 14), Vector2(16 + lean, -58), Vector2(-6 + lean, -64), Vector2(-20 + lean * 0.5, -30)]:
		pts.append(hip + p * s)
	draw_colored_polygon(pts, c)
	# The coat tail flapping behind him.
	var flap := sin(u * 11.0) * 5.0
	draw_colored_polygon(PackedVector2Array([hip + Vector2(-18, 14) * s, hip + Vector2(-34 - flap, 4) * s, hip + Vector2(-20, -12) * s]), c)
	draw_circle(hip + Vector2(12 + lean, -78) * s, 11.0 * s, c)
	# Collar up, a hand holding it shut.
	draw_line(hip + Vector2(4 + lean, -56) * s, hip + Vector2(18 + lean, -66) * s, c, 7.0 * s)

# ── shot 2: the front desk ───────────────────────────────────────────────────

func _draw_desk(u: float) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("3a2418"))
	for i in 16:
		draw_rect(Rect2(i * 80, 0, 36, 400), Color("432a1c"))
	_glow(Vector2(720, 110), 380, Color(1, 0.82, 0.55), 0.16)
	draw_line(Vector2(720, 0), Vector2(720, 90), Color("1c120b"), 3)
	draw_circle(Vector2(720, 100), 16, Color("ffd8a0"))
	# Key pigeonholes behind the desk.
	draw_rect(Rect2(560, 150, 340, 190), Color("2b1b10"))
	for r in 3:
		for c in 6:
			draw_rect(Rect2(574 + c * 54, 162 + r * 58, 44, 46), Color("1a100a"))
	draw_rect(Rect2(736, 230, 6, 20), Color("b08d57"))
	# The front desk, behind the counter.
	var clerk_hand := _clerk_hand(u)
	draw_rect(Rect2(792, 252, 100, 160), Color("1e1510"))
	draw_circle(Vector2(842, 220), 30, Color("1e1510"))
	draw_line(Vector2(808, 286), clerk_hand, Color("1e1510"), 18)
	draw_circle(clerk_hand, 10, Color("3b2c22"))
	# Counter: top and front.
	draw_colored_polygon(PackedVector2Array([Vector2(360, 470), Vector2(1120, 470), Vector2(1080, 400), Vector2(400, 400)]), Color("5a3a22"))
	draw_rect(Rect2(360, 470, 760, 250), Color("2a1a10"))
	for i in 5:
		draw_rect(Rect2(392 + i * 148, 500, 120, 190), Color("23160d"))
	# The register, open.
	var page := Color("d8cdb4")
	draw_colored_polygon(PackedVector2Array([Vector2(580, 452), Vector2(650, 452), Vector2(655, 412), Vector2(592, 412)]), page)
	draw_colored_polygon(PackedVector2Array([Vector2(650, 452), Vector2(722, 452), Vector2(712, 412), Vector2(655, 412)]), page.darkened(0.06))
	for i in 3:
		draw_line(Vector2(598, 422 + i * 10), Vector2(644, 422 + i * 10), Color(0.3, 0.25, 0.2, 0.35), 1.5)
	var write := _ramp(u, 1.4, 3.0)
	if write > 0.0:
		draw_polyline(_scribble(write), Color("2a2018"), 1.6)
	_flame(Vector2(1010, 358), 20, u)
	draw_rect(Rect2(1004, 360, 12, 46), Color("d8cbb0"))
	draw_rect(Rect2(994, 402, 32, 6), Color("8a6b3c"))
	# The slip: slid across by the desk, taken by the guest.
	var slip := _desk_slip(u)
	if slip.x > -1.0:
		draw_colored_polygon(PackedVector2Array([slip + Vector2(-22, -8), slip + Vector2(24, -8), slip + Vector2(22, 8), slip + Vector2(-24, 8)]), PAPER)
	_guest_at_desk(u)

## Handwriting in the register: two lines, written left to right.
func _scribble(p: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := int(ceil(p * 28.0))
	for i in n + 1:
		var line := 0 if i < 14 else 1
		var j := i - line * 14
		pts.append(Vector2(662 + j * 3.2, 426 + line * 12 + (3.0 if i % 2 == 0 else -3.0)))
	return pts

func _pen(u: float) -> Vector2:
	var p := _scribble(maxf(_ramp(u, 1.4, 3.0), 0.04))
	return p[p.size() - 1]

func _clerk_hand(u: float) -> Vector2:
	var rest := Vector2(812, 398)
	if u < 3.2:
		return rest
	if u < 4.0:
		return Vector2(842, 414).lerp(Vector2(722, 428), _ramp(u, 3.2, 4.0))
	return Vector2(722, 428).lerp(rest, _ramp(u, 4.0, 4.6))

## Where the slip is (x < 0: not out yet).
func _desk_slip(u: float) -> Vector2:
	if u < 3.2:
		return Vector2(-10, -10)
	if u < 5.2:
		return Vector2(840, 414).lerp(Vector2(705, 430), _ramp(u, 3.2, 4.0))
	return _guest_hand(u) + Vector2(10, -4)

func _guest_hand(u: float) -> Vector2:
	var rest := Vector2(440, 482)
	if u < 1.0:
		return rest
	if u < 1.4:
		return rest.lerp(Vector2(662, 430), _ramp(u, 1.0, 1.4))
	if u < 3.0:
		return _pen(u) + Vector2(-4, 6)
	if u < 4.6:
		return _pen(3.0).lerp(rest, _ramp(u, 3.0, 3.5))
	if u < 5.2:
		return rest.lerp(Vector2(700, 434), _ramp(u, 4.6, 5.0))
	return Vector2(700, 434).lerp(Vector2(470, 452), _ramp(u, 5.2, 6.0))

func _guest_at_desk(u: float) -> void:
	# His back three-quarters to us, at the counter on the left; snow melting on his shoulders.
	draw_colored_polygon(PackedVector2Array([Vector2(150, 720), Vector2(200, 380), Vector2(260, 322), Vector2(360, 318),
		Vector2(410, 360), Vector2(450, 720)]), COAT)
	draw_colored_polygon(PackedVector2Array([Vector2(262, 328), Vector2(290, 280), Vector2(330, 278), Vector2(356, 322)]), COAT)
	draw_circle(Vector2(318, 254), 36, INK)
	var melt := 1.0 - _ramp(u, 0.0, 6.0)
	for i in 9:
		draw_circle(Vector2(222 + i * 18, 336 - absf(4 - i) * 5), 3.0, Color(1, 1, 1, 0.7 * melt))
	var hand := _guest_hand(u)
	draw_line(Vector2(378, 356), hand, COAT, 22)
	draw_circle(hand, 11, HAND)
	if u >= 1.4 and u < 3.0:
		draw_line(hand, hand + Vector2(-6, -18), Color("c9b37a"), 2.5)

# ── shot 3: the slip ─────────────────────────────────────────────────────────

func _draw_slip(u: float) -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("1a110b"))
	_glow(Vector2(1040, 690), 420, Color(1, 0.7, 0.4), 0.22)
	# The candle at the bottom right.
	draw_rect(Rect2(1026, 676, 28, 60), Color("d8cbb0"))
	_flame(Vector2(1040, 676), 34, u)
	# His head in profile, facing right, the cigarette in his lips.
	var face := PackedVector2Array([Vector2(520, 720), Vector2(540, 560), Vector2(500, 440), Vector2(510, 330),
		Vector2(560, 250), Vector2(640, 214), Vector2(720, 220), Vector2(784, 252), Vector2(800, 272),
		Vector2(812, 300), Vector2(818, 318), Vector2(858, 352), Vector2(824, 362), Vector2(832, 378),
		Vector2(822, 386), Vector2(830, 394), Vector2(818, 420), Vector2(800, 440), Vector2(760, 455),
		Vector2(740, 500), Vector2(730, 560), Vector2(790, 610), Vector2(830, 720)])
	draw_colored_polygon(face, INK)
	var tip := Vector2(902, 380)
	draw_line(Vector2(826, 386), tip, Color("e8e2d6"), 7)
	var lit := u >= 4.5
	# The slip, torn in two.
	var torn := u >= 1.1
	var split := _ramp(u, 1.1, 1.4) * 30.0
	var left := Vector2(530 - split, 540 + split * 0.2).lerp(Vector2(470, 860), _ramp(u, 1.6, 2.4))
	var right := _burnt_corner(u, split)
	var burn := _ramp(u, 2.95, 3.4) * (1.0 - _ramp(u, 5.6, 6.3))
	# Candle light on the face while the burning half is up close.
	var near := _ramp(u, 3.0, 3.6) * (1.0 - _ramp(u, 5.0, 5.6))
	if near > 0.0:
		var rim := PackedVector2Array()
		for i in range(9, 18):
			rim.append(face[i])
		draw_polyline(rim, Color(1.0, 0.6, 0.3, 0.6 * near), 3.0)
	if lit:
		_glow(tip, 26, Color("ff5a1a"), 0.5)
		draw_circle(tip, 5, Color("ff6a2a"))
		for i in 6:
			var age := u - 4.8 - i * 0.35
			if age > 0.0:
				var puff := tip + Vector2(10 + i * 6 + sin(age * 2.0 + i) * 14.0, -age * 46.0)
				draw_circle(puff, 10 + age * 9.0, Color(0.8, 0.8, 0.82, maxf(0.0, 0.16 - age * 0.04)))
	var drop := _ramp(u, 5.0, 6.2)
	_half(left, 0.0 if not torn else -0.08 - _ramp(u, 1.6, 2.4) * 0.3, true, 1.0, 0.0)
	_half(right, 0.0 if not torn else 0.1 - _ramp(u, 2.0, 3.0) * 0.12 + drop * 0.6, false, 1.0 - drop, burn)
	if burn > 0.0 and drop < 1.0:
		_flame(right, 26, u, burn * (1.0 - drop))
	# Hands: one keeps the left half (and pockets it), one holds the right half.
	draw_circle(left + Vector2(18, 76), 26, HAND)
	if drop < 0.5:
		draw_circle(right + Vector2(-40, 100), 26, HAND)

## The top right corner of the right half (where it burns) over the shot.
func _burnt_corner(u: float, split: float) -> Vector2:
	var torn := Vector2(750 + split, 540 - split * 0.3)
	if u < 2.0:
		return torn
	if u < 3.0:
		return torn.lerp(Vector2(1036, 650), _ramp(u, 2.0, 3.0))
	if u < 3.2:
		return Vector2(1036, 650)
	if u < 5.0:
		return Vector2(1036, 650).lerp(Vector2(906, 384), _ramp(u, 3.2, 4.4))
	return Vector2(906, 384).lerp(Vector2(980, 840), _ramp(u, 5.0, 6.2))

## One half of the slip: `left` hangs from its top-left corner, the right half from its top-right
## corner; the torn edge is the shared zigzag.
func _half(anchor: Vector2, angle: float, left: bool, alpha: float, burn: float) -> void:
	if alpha <= 0.0:
		return
	var pts := PackedVector2Array()
	var n := TEAR.size() - 1
	if left:
		pts.append(Vector2(0, 0))
		for i in TEAR.size():
			pts.append(Vector2(HALF.x + TEAR[i], HALF.y * i / n))
		pts.append(Vector2(0, HALF.y))
	else:
		pts.append(Vector2(0, 0))
		pts.append(Vector2(0, HALF.y))
		for i in range(TEAR.size() - 1, -1, -1):
			pts.append(Vector2(-HALF.x + TEAR[i], HALF.y * i / n))
	var xf := Transform2D(angle, anchor)
	var poly := xf * pts
	var col := PAPER.lerp(Color("6b5a44"), burn * 0.4)
	draw_colored_polygon(poly, Color(col, alpha))
	# Lines of print, cut off at the tear.
	for i in 4:
		var y := 24.0 + i * 22.0
		var a := Vector2(12, y) if left else Vector2(-HALF.x + 14, y)
		var b := Vector2(HALF.x - 6, y) if left else Vector2(-14, y)
		draw_line(xf * a, xf * b, Color(0.25, 0.2, 0.15, 0.45 * alpha), 2.0)
	if burn > 0.0 and not left:
		draw_circle(anchor, 16.0 * burn, Color(0.16, 0.1, 0.06, alpha))
