@tool
extends "res://world/structure/StreetWorkshop.gd"
static var _fanlight_gs := PackedFloat32Array([0.33, 0.072, 0.356, 0.108, 0.356, 0.108, 0.372, 0.14, 0.372, 0.14, 0.373, 0.158])
static var _fanlight_jw := PackedFloat32Array([0.0, 0.922, 0.01, 0.018, 0.488, 0.5, 0.0, 0.104, 0.016, 0.02, 0.055, 0.082])

func _construct(kind: String) -> void:
	match kind:
		"EarthWall": _make_earth_wall()
		"TimberBay": _make_timber_bay()
		"SkirtWall": _make_skirt_wall()
		"HangingWall": _make_hanging_wall()
		"FireWall": _make_fire_wall()
		"StoneRevetment": _make_stone_revetment()
		"BrickArch": _make_brick_arch()
		"Fanlight": _make_fanlight()
		_: push_error("Unknown member: " + kind)

func _make_earth_wall() -> void:
	var nb: int = clampi(bays, 1, 10)
	var nr: int = clampi(rows, 1, 8)
	var cv: float = clampf(curve, 0.0, 0.38)
	var pl: Color = CREAM.lerp(tint, 0.15)
	var tm: Color = WOOD.lerp(IRON, 0.20)
	var st: Color = TILE.lerp(CREAM, 0.28)
	var ea: Color = CREAM.lerp(WOOD, 0.44).lerp(tint, 0.22)
	var bm: Color = CREAM.lerp(WOOD, 0.56).lerp(BRASS, 0.18)
	var bw: float = 0.92 / float(nb)
	var nl: int = nr + 1
	var lh: float = 0.66 / float(nl)
	var ns: int = maxi(nb, 2)
	var vx: float = -0.30 if nb == 1 else -0.46 + bw * 0.5
	var vw: float = minf(0.11, bw * 0.54)
	var vl: float = vx - vw * 0.5
	var vr: float = vx + vw * 0.5
	_box(0.0, 0.03, 0.0, 0.98, 0.06, 0.88, st)
	_box(0.0, 0.085, 0.0, 0.96, 0.05, 0.78, st.lerp(CREAM, 0.18))
	_box(0.0, 0.13, 0.0, 0.96, 0.04, 0.68, tm)
	_box(0.0, 0.835, 0.0, 0.974, 0.05, 0.70, tm)
	for i in range(nb + 1): _box(-0.46 + float(i) * bw, 0.475, 0.0, 0.034, 0.724, 0.69, tm)
	for p in range(4):
		var px: float = (-0.46 + vl) * 0.5 if p == 0 else ((vr + 0.18) * 0.5 if p == 3 else vx)
		var py: float = 0.325 if p == 1 else (0.745 if p == 2 else 0.48)
		var pw: float = (vl + 0.46 if p == 0 else (0.18 - vr if p == 3 else vw)) - 0.004 - float(p) * 0.002
		var ph: float = 0.35 if p == 1 else (0.13 if p == 2 else 0.66)
		var pd_off: float = float(p % 2) * 0.004
		_box(px, py, -0.22, pw, ph, 0.16 - pd_off, pl.lerp(st, 0.14))
		if p < 3:
			_box(px, py, 0.125, pw, ph, 0.17 - pd_off, ea)
			_box(px, py, 0.255, pw, ph, 0.09 - pd_off, pl)
	for j in range(nl):
		var t: float = (float(j) + 0.5) / float(nl)
		var ym: float = 0.15 + (float(j) + 0.5) * lh
		var er: float = lerpf(0.35, 0.08, t) - sin(t * PI) * (0.02 + cv * 0.08)
		var pr: float = er - 0.14 - 0.04 * sin(t * PI)
		var jv: float = vr + 0.001 + float(j) * 0.0012
		var jp: float = vr + 0.0015 + float(j) * 0.0012
		_box((jv + er) * 0.5, ym, 0.125, maxf(0.02, er - jv), lh * 0.96, 0.165 + 0.012 * float(j % 2), ea if j % 2 == 0 else WOOD.lerp(RED, 0.26).lerp(CREAM, 0.20))
		if pr > jp + 0.015: _box((jp + pr) * 0.5, ym, 0.255, pr - jp, lh * 0.98, 0.088 + float(j % 2) * 0.004, pl)
	for s in range(ns):
		for si in range(2):
			var sg: float = 1.0 if si == 0 else -1.0
			var xa: float = -0.49 + float(s + si) * 0.98 / float(ns)
			var xb: float = -0.49 + float(s + 1 - si) * 0.98 / float(ns)
			var la: float = cv * 0.08 * (xa / 0.49) * (xa / 0.49)
			var lb: float = cv * 0.08 * (xb / 0.49) * (xb / 0.49)
			_quad(Vector3(xa, 0.855 + la * 0.45, 0.47 * sg), Vector3(xb, 0.855 + lb * 0.45, 0.47 * sg), Vector3(xb, 0.935 + lb, 0.0), Vector3(xa, 0.935 + la, 0.0), TILE.lerp(IRON, 0.14))
			_quad(Vector3(xa, 0.833 + la * 0.45, 0.47 * sg), Vector3(xa, 0.913 + la, 0.0), Vector3(xb, 0.913 + lb, 0.0), Vector3(xb, 0.833 + lb * 0.45, 0.47 * sg), tm)
			_quad(Vector3(xa, 0.833 + la * 0.45, 0.47 * sg), Vector3(xb, 0.833 + lb * 0.45, 0.47 * sg), Vector3(xb, 0.855 + lb * 0.45, 0.47 * sg), Vector3(xa, 0.855 + la * 0.45, 0.47 * sg), tm)
	_tri(Vector3(0.49, 0.833 + cv * 0.036, 0.47), Vector3(0.49, 0.833 + cv * 0.036, -0.47), Vector3(0.49, 0.935 + cv * 0.08, 0.0), tm)
	_tri(Vector3(-0.49, 0.833 + cv * 0.036, -0.47), Vector3(-0.49, 0.833 + cv * 0.036, 0.47), Vector3(-0.49, 0.935 + cv * 0.08, 0.0), tm)
	_cut()
	var nv: int = maxi(nb * 2, 7)
	var nh: int = maxi(nr * 2 + 1, 5)
	for k in range(nv):
		var bx: float = -0.06 + float(k) * 0.50 / float(nv - 1)
		var bz: float = -0.025 + (0.015 if k % 2 == 0 else -0.015)
		_rod(Vector3(bx, 0.145, bz), Vector3(bx, 0.815, bz), 0.0075, bm, -1.0, 5)
	for h in range(nh):
		var hy: float = 0.19 + float(h) * 0.58 / float(nh - 1)
		for m in range(3):
			var za: float = -0.025 + (0.026 if (h + m) % 2 == 0 else -0.026)
			_rod(Vector3(-0.08 + float(m) * 0.18, hy, za), Vector3(0.10 + float(m) * 0.18, hy, -0.050 - za), 0.0085, bm.lerp(WOOD, 0.22), -1.0, 5)
	for r in range(nr): _box((vr + 0.46) * 0.5, 0.15 + 0.66 * float(r + 1) / float(nr + 1), -0.02, 0.46 - vr, 0.026, 0.14, tm)
	_rod(Vector3(-0.45, 0.70, 0.31), Vector3(-0.34, 0.815, 0.31), 0.012, tm, -1.0, 6)
	_rod(Vector3(0.45, 0.69, 0.0), Vector3(0.33, 0.815, 0.0), 0.013, tm, -1.0, 6)
	_box(vx, 0.69, 0.0, vw + 0.04, 0.026, 0.73, tm)
	_box(vx, 0.49, 0.0, vw + 0.05, 0.030, 0.76, st)
	_box(vl - 0.013, 0.59, 0.0, 0.024, 0.20, 0.72, tm)
	_box(vr + 0.013, 0.59, 0.0, 0.024, 0.20, 0.72, tm)
	_rod(Vector3(vx - vw * 0.18, 0.50, 0.0), Vector3(vx - vw * 0.18, 0.68, 0.0), 0.0055, tm, -1.0, 5)
	_rod(Vector3(vx + vw * 0.18, 0.50, 0.0), Vector3(vx + vw * 0.18, 0.68, 0.0), 0.0055, tm, -1.0, 5)
	for q in range(nb): _box(-0.46 + (float(q) + 0.5) * bw, 0.032, 0.44, bw * 0.82, 0.044, 0.035, st if q % 2 == 0 else st.lerp(TILE, 0.24))
	_cut()
	for i in range(nb + 3):
		var rx: float = -0.45 + float(i) * 0.90 / float(nb + 2)
		var lr: float = cv * 0.08 * (rx / 0.49) * (rx / 0.49)
		_rod(Vector3(rx, 0.942 + lr, 0.01), Vector3(rx, 0.860 + lr * 0.45, 0.478), 0.016, TILE, -1.0, 6)
		_rod(Vector3(rx, 0.942 + lr, -0.01), Vector3(rx, 0.860 + lr * 0.45, -0.478), 0.016, TILE, -1.0, 6)
		if i % 2 == 0: _rod(Vector3(rx, 0.858 + lr * 0.45, 0.474), Vector3(rx, 0.858 + lr * 0.45, 0.492), 0.017, TILE.lerp(JADE, 0.25), -1.0, 6)
	for s in range(ns):
		var x0: float = -0.49 + float(s) * 0.98 / float(ns)
		var x1: float = -0.49 + float(s + 1) * 0.98 / float(ns)
		_rod(Vector3(x0, 0.948 + cv * 0.08 * (x0 / 0.49) * (x0 / 0.49), 0.0), Vector3(x1, 0.948 + cv * 0.08 * (x1 / 0.49) * (x1 / 0.49), 0.0), 0.020, TILE.lerp(IRON, 0.14), -1.0, 6)
	_box(-0.478, 0.946 + cv * 0.08, 0.0, 0.032, 0.044, 0.068, TILE)
	_box(0.478, 0.946 + cv * 0.08, 0.0, 0.032, 0.044, 0.068, TILE)
	for i in range(nb + 1):
		_box(-0.46 + float(i) * bw, 0.815, 0.352, 0.044, 0.026, 0.018, IRON)
		_rod(Vector3(-0.46 + float(i) * bw, 0.815, 0.355), Vector3(-0.46 + float(i) * bw, 0.815, 0.372), 0.008, BRASS, -1.0, 6)
	for t_i in range(4):
		var lx: float = -0.06 + float(mini(nv - 1, maxi(nv - 4, 0) + t_i)) * 0.50 / float(nv - 1)
		var ly: float = 0.19 + float(mini(nh - 1, nh - 1 - (t_i % 3))) * 0.58 / float(nh - 1)
		_rod(Vector3(lx - 0.016, ly - 0.016, -0.004), Vector3(lx + 0.016, ly + 0.016, -0.046), 0.0045, IRON, -1.0, 5)
	_box(0.0, 0.062, 0.44, 0.94, 0.012, 0.022, JADE.lerp(TILE, 0.65))

func _make_timber_bay() -> void:
	var bw: float = 0.88 / float(bays)
	var pw: float = clampf(bw * 0.17, 0.015, 0.042)
	var rh: float = 0.734 / float(rows)
	var bh: float = clampf(rh * 0.17, 0.014, 0.036)
	var nb: int = maxi(bays * 2, 6)
	var wd: Color = WOOD.darkened(0.24)
	var wm: Color = WOOD.darkened(0.11)
	var st: Color = TILE.darkened(0.14).lerp(CREAM, 0.30)
	var tc: Color = TILE.darkened(0.24)
	var ac: Color = RED.darkened(0.28)
	_box(0.0, 0.032, 0.0, 0.98, 0.064, 0.90, st.darkened(0.08))
	_box(0.0, 0.084, 0.0, 0.932 + pw, 0.040, 0.80, st)
	_box(0.0, 0.884, 0.0, 0.98, 0.020, 0.56, wd)
	for r: int in range(rows):
		var ry0: float = 0.104 if r == 0 else lerpf(0.104 + bh * 0.5, 0.838 - bh * 0.5, float(r) / float(rows))
		var ry1: float = 0.838 if r == rows - 1 else lerpf(0.104 + bh * 0.5, 0.838 - bh * 0.5, float(r + 1) / float(rows))
		_box(0.0, (ry0 + ry1) * 0.5, 0.0, 0.876, ry1 - ry0, (0.34 if r == 0 else 0.28) - float(r % 2) * 0.004, CREAM.darkened(0.09).lerp(tint, 0.12) if r == 0 else CREAM.lerp(tint, 0.16))
	for i: int in range(bays + 1):
		_box(-0.44 + bw * float(i), 0.471, 0.0, pw, 0.728 - float(i % 2) * 0.002, 0.68, wd)
	for r: int in range(rows + 1):
		_box(0.0, lerpf(0.104 + bh * 0.5, 0.838 - bh * 0.5, float(r) / float(rows)), 0.0, 0.88 + pw + (0.012 if r == 0 else 0.068), bh - (0.002 if r == 0 or r == rows else 0.0), 0.74 if r == 0 else (0.76 if r == rows else 0.62), wd if (r == 0 or r == rows) else wm)
	for si: int in range(2):
		var s: float = 1.0 if si == 0 else -1.0
		_quad(Vector3(-0.48 * s, 0.064, 0.45 * s), Vector3(0.48 * s, 0.064, 0.45 * s), Vector3(0.48 * s, 0.094, 0.40 * s), Vector3(-0.48 * s, 0.094, 0.40 * s), st.lightened(0.06))
		_tri(Vector3(0.495 * s, 0.892 + curve * 0.044, 0.49 * s), Vector3(0.495 * s, 0.892 + curve * 0.044, -0.49 * s), Vector3(0.495 * s, 0.968 + curve * 0.020, 0.0), tc.darkened(0.18))
		for i: int in range(nb):
			var t0: float = -1.0 + 2.0 * float(i) / float(nb)
			var t1: float = -1.0 + 2.0 * float(i + 1) / float(nb)
			var ye0: float = 0.892 + curve * 0.044 * t0 * t0
			var ye1: float = 0.892 + curve * 0.044 * t1 * t1
			_quad(Vector3(t0 * s * 0.495, ye0, 0.49 * s), Vector3(t1 * s * 0.495, ye1, 0.49 * s), Vector3(t1 * s * 0.495, 0.968 + curve * 0.020 * t1 * t1, 0.0), Vector3(t0 * s * 0.495, 0.968 + curve * 0.020 * t0 * t0, 0.0), tc)
			_quad(Vector3(t0 * s * 0.495, 0.876, 0.28 * s), Vector3(t1 * s * 0.495, 0.876, 0.28 * s), Vector3(t1 * s * 0.495, ye1, 0.49 * s), Vector3(t0 * s * 0.495, ye0, 0.49 * s), wd)
	_cut()
	var dado_y: float = 0.104 + bh + minf(rh - bh, 0.14) * 0.56
	_box(0.0, dado_y, 0.0, 0.88, 0.018, 0.44, wm)
	for i: int in range(bays + 1):
		var py_s: float = float(i % 2) * 0.0015
		_box(-0.44 + bw * float(i), 0.130 + py_s, 0.0, pw * 1.46, 0.044 - py_s * 0.5, 0.82, st.lightened(0.05))
		_box(-0.44 + bw * float(i), 0.856, 0.0, pw * 1.16, 0.034 - float(i % 2) * 0.002, 0.72, wm)
	for i: int in range(bays):
		var bx: float = -0.44 + bw * (float(i) + 0.5)
		_box(bx, (0.104 + dado_y) * 0.5, 0.0, clampf(bw * 0.10, 0.010, 0.022), dado_y - 0.108, 0.40, wm.darkened(0.08))
		_box(bx, 0.856, 0.0, clampf(bw * 0.09, 0.010, 0.020), 0.030 - float(i % 2) * 0.002, 0.44, wd)
		for si: int in range(2):
			var s: float = -1.0 if si == 0 else 1.0
			var xp: float = bx + s * (bw * 0.5 - pw * 0.5)
			var kr: float = minf((bw - pw) * 0.34, rh * (0.40 + curve * 0.25))
			var kd: float = minf(rh * 0.42, kr * (0.90 + curve * 0.35))
			for k: int in range(3):
				var u: float = float(k) / 3.0 if s < 0.0 else float(k + 1) / 3.0
				var v: float = float(k + 1) / 3.0 if s < 0.0 else float(k) / 3.0
				var p1: Vector3 = Vector3(xp - s * kr * u, 0.838 - bh - kd * pow(1.0 - u, 1.0 + curve * 2.2), 0.22)
				var p2: Vector3 = Vector3(xp - s * kr * v, 0.838 - bh - kd * pow(1.0 - v, 1.0 + curve * 2.2), 0.22)
				_tri(Vector3(xp, 0.838 - bh, 0.22), p1, p2, WOOD.lightened(0.06))
				_tri(Vector3(xp, 0.838 - bh, -0.22), Vector3(p2.x, p2.y, -0.22), Vector3(p1.x, p1.y, -0.22), WOOD.lightened(0.06))
				_quad(p1, Vector3(p1.x, p1.y, -0.22), Vector3(p2.x, p2.y, -0.22), p2, WOOD.darkened(0.04))
	for i: int in range(nb):
		var tm: float = -0.94 + 1.88 * float(i) / float(maxi(nb - 1, 1))
		var t0: float = -1.0 + 2.0 * float(i) / float(nb)
		var t1: float = -1.0 + 2.0 * float(i + 1) / float(nb)
		_rod(Vector3(t0 * 0.495, 0.977 + curve * 0.020 * t0 * t0, 0.0), Vector3(t1 * 0.495, 0.977 + curve * 0.020 * t1 * t1, 0.0), 0.014, tc.lightened(0.14), -1.0, 6)
		for si: int in range(2):
			var s: float = 1.0 if si == 0 else -1.0
			_rod(Vector3(tm * 0.495, 0.976 + curve * 0.020 * tm * tm, 0.02 * s), Vector3(tm * 0.495, 0.900 + curve * 0.044 * tm * tm, 0.482 * s), 0.013, tc.lightened(0.08), -1.0, 6)
	_cut()
	_box(0.0, 0.856, 0.0, 0.88, 0.016, 0.30, ac)
	for i: int in range(bays + 1):
		for r: int in range(rows + 1):
			var pz: float = 0.398 if (r == 0 or r == rows) else 0.365
			_rod(Vector3(-0.44 + bw * float(i), lerpf(0.104 + bh * 0.5, 0.838 - bh * 0.5, float(r) / float(rows)), -pz), Vector3(-0.44 + bw * float(i), lerpf(0.104 + bh * 0.5, 0.838 - bh * 0.5, float(r) / float(rows)), pz), 0.011, WOOD.lightened(0.06), -1.0, 4)
	for si: int in range(2):
		var s: float = 1.0 if si == 0 else -1.0
		_rod(Vector3(0.475 * s, 0.976 + curve * 0.020, 0.0), Vector3(0.496 * s, 0.974 + curve * 0.036, 0.0), 0.012, ac, 0.007, 6)
		for ti: int in range(2):
			_box(0.44 * s, 0.174 if ti == 0 else 0.768, 0.0, pw + 0.014, 0.020, 0.72, IRON.darkened(0.18))
			_rod(Vector3(0.44 * s, 0.174 if ti == 0 else 0.768, -0.378), Vector3(0.44 * s, 0.174 if ti == 0 else 0.768, 0.378), 0.008, BRASS, -1.0, 6)
		for i: int in range(nb):
			var tm: float = -0.94 + 1.88 * float(i) / float(maxi(nb - 1, 1))
			var tz_s: float = float(i % 2) * 0.0015
			_rod(Vector3(tm * 0.495, 0.898 + curve * 0.044 * tm * tm, (0.478 - tz_s) * s), Vector3(tm * 0.495, 0.898 + curve * 0.044 * tm * tm, (0.496 - tz_s) * s), 0.014, tc.lightened(0.18), 0.012, 6)

func _make_skirt_wall() -> void:
	var c_stone: Color = TILE.lerp(IRON, 0.35)
	var c_dark: Color = WOOD.lerp(IRON, 0.28)
	var c_wood: Color = WOOD.lerp(tint, 0.16)
	var c_red: Color = RED.lerp(WOOD, 0.24)
	var c_brass: Color = BRASS.lerp(LIGHT, 0.14)
	var bw: float = 1.0 / float(bays)
	var sw_e: float = minf(0.044, bw * 0.30)
	var sw: float = minf(0.030, bw * 0.24)
	var rh: float = 0.68 / float(rows)
	var rt: float = minf(0.036, rh * 0.20)
	_box(0.0, 0.06, 0.02, 1.0, 0.12, 0.84, c_stone)
	_box(0.0, 0.135, 0.01, 0.992, 0.03, 0.72, IRON.lerp(WOOD, 0.32))
	_quad(Vector3(-0.5, 0.122, 0.44), Vector3(0.5, 0.122, 0.44), Vector3(0.498, 0.145, 0.37), Vector3(-0.498, 0.145, 0.37), c_stone)
	_box(0.0, 0.49, -0.06, 0.98, 0.70, 0.34, c_dark)
	_box(0.0, 0.855, 0.03, 0.99, 0.05, 0.554, CREAM.lerp(tint, 0.16))
	_box(0.0, 0.90, 0.04, 0.996, 0.04, 0.66, c_red)
	_box(0.0, 0.955, 0.02, 1.0, 0.07, 0.84, c_wood)
	_box(0.0, 0.992, 0.02, 0.994, 0.016, 0.72, c_dark)
	_rod(Vector3(-0.495, 0.955, 0.44), Vector3(0.495, 0.955, 0.44), 0.012, c_wood, -1.0, 8)
	for r: int in range(rows + 1):
		_box(0.0, 0.15 + rh * float(r), 0.09 if (r == 0 or r == rows) else 0.08, 0.996, rt * (1.15 if (r == 0 or r == rows) else 0.9), 0.44 if (r == 0 or r == rows) else 0.40, c_wood)
	for i: int in range(bays + 1):
		_box(-0.5 + bw * float(i) + (sw_e * 0.5 if i == 0 else (-sw_e * 0.5 if i == bays else 0.0)), 0.495, 0.06, sw_e if (i == 0 or i == bays) else sw, 0.72, 0.56 - float(i % 5) * 0.0016, c_wood)
		if i < bays:
			_quad(Vector3(-0.5 + bw * float(i), 0.875, 0.314), Vector3(-0.5 + bw * float(i + 1), 0.875, 0.314), Vector3(-0.5 + bw * float(i + 1), 0.92, 0.366 + sin(float(i + 1) * bw * PI) * curve * 0.16), Vector3(-0.5 + bw * float(i), 0.92, 0.366 + sin(float(i) * bw * PI) * curve * 0.16), c_red)
			_quad(Vector3(-0.5 + bw * float(i), 0.92, 0.372 + sin(float(i) * bw * PI) * curve * 0.16), Vector3(-0.5 + bw * float(i + 1), 0.92, 0.372 + sin(float(i + 1) * bw * PI) * curve * 0.16), Vector3(-0.5 + bw * float(i + 1), 0.958, 0.44), Vector3(-0.5 + bw * float(i), 0.958, 0.44), c_wood)
	_cut()
	for i: int in range(bays + 1):
		var pw: float = sw_e if (i == 0 or i == bays) else sw
		var px: float = -0.5 + bw * float(i) + (sw_e * 0.5 if i == 0 else (-sw_e * 0.5 if i == bays else 0.0))
		_box(px, 0.17, 0.06, pw * 0.94 if (i == 0 or i == bays) else pw * 1.12, 0.085, 0.66, c_dark)
		_box(px, 0.815, 0.08, pw * 0.94 if (i == 0 or i == bays) else pw * 1.12, 0.055, 0.64, c_dark)
		_box(px, 0.49, -0.25, pw * 0.85, 0.68, 0.10, c_wood)
		_rod(Vector3(px, 0.21, 0.345), Vector3(px, 0.79, 0.345), minf(0.008, pw * 0.26), CREAM.lerp(c_wood, 0.5), -1.0, 4)
		if i < bays:
			var lx: float = -0.5 + bw * float(i) + (sw_e if i == 0 else sw * 0.5)
			var rx: float = -0.5 + bw * float(i + 1) - (sw_e if i + 1 == bays else sw * 0.5)
			var ah: float = minf(0.028 + curve * 0.16, (rh - rt) * 0.38)
			var ty: float = 0.83 - rt * 0.55
			_rod(Vector3(-0.5 + bw * float(i), 0.92, 0.374 + sin(float(i) * bw * PI) * curve * 0.16), Vector3(-0.5 + bw * float(i + 1), 0.92, 0.374 + sin(float(i + 1) * bw * PI) * curve * 0.16), 0.009, c_brass.lerp(c_wood, 0.45), -1.0, 6)
			for k: int in range(-1, 2, 2):
				var ex: float = lx if k < 0 else rx
				var mx: float = ex - float(k) * (rx - lx) * 0.24
				_tri(Vector3(ex, ty - ah, 0.23) if k < 0 else Vector3(mx, ty - ah * 0.22, 0.23), Vector3(mx, ty - ah * 0.22, 0.23) if k < 0 else Vector3(ex, ty - ah, 0.23), Vector3(ex, ty, 0.23), c_dark)
				_rod(Vector3(ex, ty - ah, 0.245), Vector3(mx, ty - ah * 0.22, 0.275), 0.008, c_wood, -1.0, 6)
				_rod(Vector3(mx, ty - ah * 0.22, 0.275), Vector3((lx + rx) * 0.5, ty - ah * 0.06, 0.29), 0.007, c_wood, -1.0, 6)
			for r: int in range(rows):
				var y0: float = 0.15 + rh * float(r) + rt * 0.5
				var y1: float = 0.15 + rh * float(r + 1) - rt * 0.5
				var bx: float = (rx - lx) * 0.13
				var by: float = (y1 - y0) * 0.14
				var z1: float = 0.18 + curve * 0.14 * (0.6 + 0.4 * sin(float(r + 1) / float(rows + 1) * PI))
				_quad(Vector3(lx, y0, 0.11), Vector3(rx, y0, 0.11), Vector3(rx - bx, y0 + by, z1), Vector3(lx + bx, y0 + by, z1), c_dark)
				_quad(Vector3(lx + bx, y1 - by, z1), Vector3(rx - bx, y1 - by, z1), Vector3(rx, y1, 0.11), Vector3(lx, y1, 0.11), c_wood.lerp(CREAM, 0.22))
				_quad(Vector3(lx, y1, 0.11), Vector3(lx, y0, 0.11), Vector3(lx + bx, y0 + by, z1), Vector3(lx + bx, y1 - by, z1), c_dark.lerp(c_wood, 0.4))
				_quad(Vector3(rx - bx, y1 - by, z1), Vector3(rx - bx, y0 + by, z1), Vector3(rx, y0, 0.11), Vector3(rx, y1, 0.11), c_dark.lerp(c_wood, 0.4))
				_quad(Vector3(lx + bx, y0 + by, z1), Vector3(rx - bx, y0 + by, z1), Vector3(rx - bx, y1 - by, z1), Vector3(lx + bx, y1 - by, z1), JADE.lerp(TILE, 0.32) if (rows > 1 and r == 0) else (CREAM.lerp(tint, 0.16) if (rows > 2 and r == rows - 1) else c_wood.lerp(c_red, 0.35)))
	_cut()
	for i: int in range(bays + 1):
		var pw: float = sw_e if (i == 0 or i == bays) else sw
		var px: float = -0.5 + bw * float(i) + (sw_e * 0.5 if i == 0 else (-sw_e * 0.5 if i == bays else 0.0))
		_rod(Vector3(px - pw * 0.45, 0.815, 0.402), Vector3(px + pw * 0.45, 0.815, 0.402), 0.008, c_brass, -1.0, 4)
		_rod(Vector3(px, 0.175, 0.38), Vector3(px, 0.175, 0.415), minf(0.011, pw * 0.30), c_brass, 0.006, 6)
		if i < bays:
			var lx: float = -0.5 + bw * float(i) + (sw_e if i == 0 else sw * 0.5)
			var rx: float = -0.5 + bw * float(i + 1) - (sw_e if i + 1 == bays else sw * 0.5)
			var cx: float = (lx + rx) * 0.5
			var bm: float = sin((float(i) + 0.5) * bw * PI) * curve * 0.16 * 0.556
			_box(cx, 0.06, 0.435, minf(0.11, (rx - lx) * 0.58), 0.064, 0.026, IRON)
			_box(cx, 0.90, 0.362 + bm, minf(0.030, (rx - lx) * 0.24), 0.026, 0.082, c_brass)
			for k: int in range(-1, 2, 2):
				_rod(Vector3(cx - minf(0.05, (rx - lx) * 0.26), 0.06 + float(k) * 0.012, 0.448), Vector3(cx + minf(0.05, (rx - lx) * 0.26), 0.06 + float(k) * 0.012, 0.448), 0.005, c_brass.lerp(IRON, 0.4), -1.0, 4)
				_leaf(Vector3(cx + float(k) * minf(0.011, (rx - lx) * 0.08), 0.90, 0.376 + bm), Vector3(cx + float(k) * minf(0.072, (rx - lx) * 0.36), 0.90, 0.362 + bm), Vector3(0.0, 0.015, 0.0), c_brass)
			for r: int in range(rows):
				var y0: float = 0.15 + rh * float(r) + rt * 0.5
				var y1: float = 0.15 + rh * float(r + 1) - rt * 0.5
				var zf: float = 0.192 + curve * 0.14 * (0.6 + 0.4 * sin(float(r + 1) / float(rows + 1) * PI))
				for d: int in range(4):
					_rod(Vector3(cx + cos(float(d) * PI * 0.5) * (rx - lx) * 0.24, (y0 + y1) * 0.5 + sin(float(d) * PI * 0.5) * (y1 - y0) * 0.23, zf), Vector3(cx + cos(float(d + 1) * PI * 0.5) * (rx - lx) * 0.24, (y0 + y1) * 0.5 + sin(float(d + 1) * PI * 0.5) * (y1 - y0) * 0.23, zf), 0.006, c_red if (rows > 2 and r == rows - 1) else c_brass, -1.0, 4)
				_rod(Vector3(cx, (y0 + y1) * 0.5, zf - 0.015), Vector3(cx, (y0 + y1) * 0.5, zf + 0.032), minf(0.014, minf(rx - lx, y1 - y0) * 0.13), JADE.lerp(TILE, 0.32) if (rows > 1 and r == 0) else c_brass, 0.007, 6)

func _make_hanging_wall() -> void:
	var n: int = clampi(bays, 1, 10)
	var m: int = clampi(rows, 1, 8)
	var a: float = clampf(curve, 0.0, 0.38)
	var bw: float = 0.872 / float(n)
	_box(0.0, 0.99, 0.0, 1.0, 0.02, 0.94, TILE)
	_box(0.0, 0.96, 0.0, 0.98, 0.04, 0.88, WOOD)
	_box(0.0, 0.922, 0.0, 0.96, 0.036, 0.68, tint)
	_box(0.0, 0.855, 0.0, 0.94, 0.10, 0.54, WOOD)
	_box(0.0, 0.76, 0.0, 0.872, 0.08, 0.28, CREAM)
	_box(0.0, 0.70, 0.0, 0.90, 0.04, 0.48, WOOD)
	for s: int in range(-1, 2, 2):
		_box(float(s) * 0.468, 0.49, 0.0, 0.064, 0.86, 0.608, WOOD)
		_box(float(s) * 0.468, 0.055, 0.0, 0.072, 0.07, 0.68, tint)
		_box(0.0, 0.94, float(s) * 0.435, 0.99, 0.028, 0.07, tint)
	for k: int in range(n * 2):
		var x0: float = -0.436 + float(k) * bw * 0.5
		var x1: float = x0 + bw * 0.5
		var y0: float = 0.12 + a * (1.0 - x0 * x0 / 0.190096)
		var y1: float = 0.12 + a * (1.0 - x1 * x1 / 0.190096)
		_quad(Vector3(x0, y0, 0.22), Vector3(x1, y1, 0.22), Vector3(x1, y1 + 0.055, 0.22), Vector3(x0, y0 + 0.055, 0.22), WOOD)
		_quad(Vector3(x1, y1, -0.22), Vector3(x0, y0, -0.22), Vector3(x0, y0 + 0.055, -0.22), Vector3(x1, y1 + 0.055, -0.22), WOOD)
		_quad(Vector3(x0, y0 + 0.055, 0.22), Vector3(x1, y1 + 0.055, 0.22), Vector3(x1, y1 + 0.055, -0.22), Vector3(x0, y0 + 0.055, -0.22), WOOD)
		_quad(Vector3(x0, y0, -0.22), Vector3(x1, y1, -0.22), Vector3(x1, y1, 0.22), Vector3(x0, y0, 0.22), tint)
	for i: int in range(1, n):
		var mx: float = -0.436 + float(i) * bw
		var my: float = 0.135 + a * (1.0 - mx * mx / 0.190096)
		_box(mx, (my + 0.716) * 0.5, 0.0, minf(0.026, bw * 0.22), 0.716 - my, 0.42, WOOD)
		_box(mx, 0.76, 0.0, minf(0.030, bw * 0.25), 0.076, 0.34, tint)
	_cut()
	var rr: float = clampf(0.015 - float(m) * 0.0007, 0.008, 0.014)
	for s: int in range(-1, 2, 2):
		_box(float(s) * 0.405, 0.652, 0.0, 0.062, 0.062, 0.34, tint)
		_box(float(s) * 0.435, 0.855, float(s) * 0.275, 0.036, 0.105, 0.05, IRON)
		_box(float(s) * 0.435, 0.855, -float(s) * 0.275, 0.036, 0.105, 0.05, IRON)
		_box(0.0, 0.798, float(s) * 0.195, 0.868, 0.020, 0.09, WOOD)
		_box(0.0, 0.722, float(s) * 0.195, 0.868, 0.020, 0.09, WOOD)
	for i: int in range(n):
		var x0: float = -0.436 + float(i) * bw
		var y0: float = 0.12 + a * (1.0 - x0 * x0 / 0.190096)
		var y1: float = 0.12 + a * (1.0 - (x0 + bw) * (x0 + bw) / 0.190096)
		var yc: float = 0.12 + a * (1.0 - (x0 + bw * 0.5) * (x0 + bw * 0.5) / 0.190096)
		var yh: float = maxf(maxf(y0, y1), yc)
		var rz_off: float = float(i % 5) * 0.0012
		for zs: int in range(-1, 2, 2):
			_rod(Vector3(x0, y0 + 0.008, float(zs) * (0.242 + rz_off)), Vector3(x0 + bw * 0.5, yc + 0.008, float(zs) * (0.242 + rz_off)), 0.018, tint, -1, 6)
			_rod(Vector3(x0 + bw * 0.5, yc + 0.008, float(zs) * (0.242 + rz_off)), Vector3(x0 + bw, y1 + 0.008, float(zs) * (0.242 + rz_off)), 0.018, tint, -1, 6)
		_box(x0 + bw * 0.5, (yc + 0.715) * 0.5, 0.0, minf(0.013, bw * 0.12), 0.655 - yc, 0.20, WOOD)
		var dz_d: float = 0.0055 + float(i % 5) * 0.0012
		_rod(Vector3(x0, y0 + 0.04, dz_d), Vector3(x0 + bw * 0.24, lerpf(yh + 0.045, 0.68, 1.0 / float(m + 1)), dz_d), rr, tint, -1, 6)
		_rod(Vector3(x0 + bw, y1 + 0.04, dz_d + 0.0008), Vector3(x0 + bw * 0.76, lerpf(yh + 0.045, 0.68, 1.0 / float(m + 1)), dz_d + 0.0008), rr, tint, -1, 6)
		for j: int in range(m):
			var hz_off: float = -0.0045 - float((i + j) % 5) * 0.0012
			_rod(Vector3(x0, lerpf(yh + 0.045, 0.68, float(j + 1) / float(m + 1)), hz_off), Vector3(x0 + bw, lerpf(yh + 0.045, 0.68, float(j + 1) / float(m + 1)), hz_off), rr, WOOD, -1, 6)
	_cut()
	_drum(0.105 + a, 0.152 + a, 0.036, 12, BRASS)
	_drum(0.055 + a, 0.105 + a, 0.044, 12, JADE)
	_drum(0.025 + a, 0.055 + a, 0.028, 12, RED)
	_drum(0.002 + a, 0.025 + a, 0.012, 12, BRASS)
	for s: int in range(-1, 2, 2):
		_box(float(s) * 0.468, 0.048, 0.0, 0.078, 0.030, 0.72, BRASS)
		_rod(Vector3(float(s) * 0.468, 0.035, 0.0), Vector3(float(s) * 0.468, 0.002, 0.0), 0.028, BRASS, 0.006, 8)
		_box(0.0, 0.76, float(s) * 0.202, 0.12, 0.054, 0.06, BRASS)
		_box(0.0, 0.76, float(s) * 0.219, 0.086, 0.034, 0.038, JADE)
		_box(0.0, 0.855, float(s) * 0.274, 0.080, 0.046, 0.024, BRASS)
		_box(0.0, 0.855, float(s) * 0.286, 0.056, 0.032, 0.026, LIGHT)
		_leaf(Vector3(float(s) * 0.060, 0.76, 0.188), Vector3(float(s) * 0.155, 0.76, 0.188), Vector3(0.0, 0.022, 0.014), RED)
		_leaf(Vector3(float(s) * 0.060, 0.76, -0.188), Vector3(float(s) * 0.155, 0.76, -0.188), Vector3(0.0, 0.022, 0.014), RED)
	for i: int in range(n + 1):
		var rx: float = -0.436 + float(i) * bw
		_rod(Vector3(rx, 0.855, -0.305), Vector3(rx, 0.855, 0.305), 0.013, BRASS, -1, 6)
		if i < n:
			var yh2: float = 0.12 + a * (1.0 - minf(rx * rx, minf((rx + bw) * (rx + bw), (rx + bw * 0.5) * (rx + bw * 0.5))) / 0.190096)
			var ym2: float = (yh2 + 0.725) * 0.5
			var dr: float = minf(bw * 0.17, 0.042)
			var dh: float = minf((0.68 - yh2) * 0.18, 0.048)
			for d: int in range(-1, 2, 2):
				_leaf(Vector3(rx + bw * (0.5 - float(d) * 0.5) + float(d) * 0.008, 0.678, 0.0), Vector3(rx + bw * (0.5 - float(d) * 0.5) + float(d) * minf(bw * 0.34, 0.072), 0.678 - minf(0.075, (0.68 - yh2) * 0.42), 0.0), Vector3(float(d) * 0.018, 0.018, 0.036), BRASS)
				_rod(Vector3(rx + bw * 0.5 + float(d) * dr, ym2, 0.0), Vector3(rx + bw * 0.5, ym2 + dh, 0.0), 0.010, JADE, -1, 4)
				_rod(Vector3(rx + bw * 0.5 + float(d) * dr, ym2, 0.0), Vector3(rx + bw * 0.5, ym2 - dh, 0.0), 0.010, JADE, -1, 4)

func _make_fire_wall() -> void:
	var stone: Color = IRON.lerp(CREAM, 0.34)
	var lime: Color = CREAM.lerp(tint, 0.16)
	var slate: Color = TILE.darkened(0.16)
	var timber: Color = WOOD.darkened(0.20)
	var nb: int = maxi(1, bays)
	var bw: float = 0.88 / float(nb)
	var pw: float = minf(0.042, bw * 0.24)
	var hb: float = maxf(1.0, floorf(float(nb + 1) * 0.5))
	var nt: int = maxi(3, mini(6, int(bw * 16.0)))
	var kw: float = minf(0.18, bw * 0.86)
	var lift: float = curve * 0.14
	var pitch: float = 0.048 + curve * 0.055
	_box(0.0, 0.038, 0.0, 0.96, 0.076, 0.88, stone.darkened(0.18))
	_box(0.0, 0.102, 0.0, 0.92, 0.052, 0.72, stone)
	_box(0.0, 0.790, 0.0, kw, 0.140, 0.48, lime)
	_box(0.0, 0.868, 0.0, kw + 0.04, 0.032, 0.64, slate)
	_rod(Vector3(-kw * 0.5 - 0.025, 0.892, 0.0), Vector3(kw * 0.5 + 0.025, 0.892, 0.0), 0.017, TILE, -1.0, 6)
	for p: int in range(bays + 1):
		var px: float = -0.44 + float(p) * bw
		var ph: float = 0.78 - 0.30 * floorf((maxf(0.0, absf(px) - bw * 0.5) / 0.44) * hb) / hb
		_box(px, (0.125 + ph) * 0.5, 0.0, pw, ph - 0.125 - float(p % 6) * 0.0012, 0.56 - float(p % 6) * 0.0014, stone.lightened(0.08))
	for i: int in range(bays):
		var bx: float = -0.44 + (float(i) + 0.5) * bw
		var bh: float = 0.78 - 0.30 * floorf((absf(bx) / 0.44) * hb) / hb
		var ww: float = maxf(0.022, minf(bw - pw - 0.028, 0.17))
		var wt: float = bh - 0.09
		var wb: float = maxf(0.28, wt - 0.13)
		var yr: float = bh + pitch
		var x0: float = bx - bw * 0.5 - (0.022 if bx <= 0.0 else 0.0)
		var x1: float = bx + bw * 0.5 + (0.022 if bx >= 0.0 else 0.0)
		var bay_d: float = 0.44 - float(i % 5) * 0.0016
		var by_j: float = 0.002 + float(i % 5) * 0.0015
		_box(bx, (0.127 + wb) * 0.5, 0.0, bw - 0.004, wb - 0.127 - by_j, bay_d, lime)
		_box(bx, (wt + bh) * 0.5, 0.0, bw - 0.006, bh - wt - by_j, bay_d - 0.0008, lime)
		_box(bx - (bw + ww) * 0.25, (wb + wt) * 0.5, 0.0, (bw - ww) * 0.5 - 0.004, wt - wb - by_j, bay_d - 0.004, lime)
		_box(bx + (bw + ww) * 0.25, (wb + wt) * 0.5, 0.0, (bw - ww) * 0.5 - 0.004, wt - wb - by_j, bay_d - 0.005, lime)
		_rod(Vector3(x0 + 0.002, yr + 0.012, 0.0), Vector3(x1 - 0.002, yr + 0.012, 0.0), 0.016, TILE.lightened(0.08), -1.0, 6)
		_tri(Vector3(x1, yr, 0.0), Vector3(x1, bh - 0.032, 0.43), Vector3(x1, bh - 0.032, -0.43), slate)
		_tri(Vector3(x0, yr, 0.0), Vector3(x0, bh - 0.032, -0.43), Vector3(x0, bh - 0.032, 0.43), slate)
		for sg: int in _signs_i:
			var xa: float = x0 if sg > 0 else x1
			var xb: float = x1 if sg > 0 else x0
			var r_s: float = float(i % 5) * 0.0012
			var sz: float = float(sg) * (0.43 - r_s)
			_quad(Vector3(xa, yr - r_s, 0.0), Vector3(xa, bh - 0.004, sz), Vector3(xb, bh - 0.004, sz), Vector3(xb, yr - r_s, 0.0), slate)
			_quad(Vector3(xb, yr - 0.032 - r_s, 0.0), Vector3(xb, bh - 0.032, sz), Vector3(xa, bh - 0.032, sz), Vector3(xa, yr - 0.032 - r_s, 0.0), timber)
			for k: int in range(nt):
				var tx: float = lerpf(x0 + 0.02, x1 - 0.02, (float(k) + 0.5) / float(nt))
				_rod(Vector3(tx, yr + 0.008, 0.0), Vector3(tx, bh + 0.004, sz), 0.013, TILE, 0.015, 6)
	_cut()
	_box(0.0, 0.892, 0.0, 0.075, 0.026, 0.16, stone)
	for sg: int in _signs_i:
		_rod(Vector3(float(sg) * (kw * 0.5 + 0.015), 0.888, 0.0), Vector3(float(sg) * (kw * 0.5 + 0.048), 0.905 + lift, 0.0), 0.014, TILE, 0.006, 6)
	for r: int in range(rows):
		_box(0.0, 0.145 + float(r + 1) * (0.14 / float(rows + 1)), 0.0, 0.90, 0.015 if rows <= 4 else 0.009, 0.48, stone.darkened(0.08))
	for i: int in range(bays):
		var bx: float = -0.44 + (float(i) + 0.5) * bw
		var bh: float = 0.78 - 0.30 * floorf((absf(bx) / 0.44) * hb) / hb
		var ww: float = maxf(0.022, minf(bw - pw - 0.028, 0.17))
		var wt: float = bh - 0.09
		var wb: float = maxf(0.28, wt - 0.13)
		var x0: float = bx - bw * 0.5 - (0.022 if bx <= 0.0 else 0.0)
		var x1: float = bx + bw * 0.5 + (0.022 if bx >= 0.0 else 0.0)
		_box(bx, wb - 0.008, 0.0, ww + 0.036, 0.020 - float(i % 5) * 0.0008, 0.52 - float(i % 5) * 0.0014, timber)
		_box(bx, wt + 0.008, 0.0, ww + 0.036, 0.020 - float(i % 5) * 0.0008, 0.518 - float(i % 5) * 0.0014, timber)
		for sg: int in _signs_i:
			var xa: float = x0 if sg > 0 else x1
			var xb: float = x1 if sg > 0 else x0
			var sz: float = float(sg) * (0.43 - float(i % 5) * 0.0012)
			_quad(Vector3(xa, bh - 0.006, sz + float(sg) * 0.002), Vector3(xa, bh - 0.032, sz + float(sg) * 0.002), Vector3(xb, bh - 0.032, sz + float(sg) * 0.002), Vector3(xb, bh - 0.006, sz + float(sg) * 0.002), timber)
			for k: int in range(nt):
				var tx: float = lerpf(x0 + 0.02, x1 - 0.02, (float(k) + 0.5) / float(nt))
				_rod(Vector3(tx, bh + 0.004, float(sg) * 0.40), Vector3(tx, bh + 0.002, float(sg) * 0.455), 0.015, slate, 0.013, 6)
	_cut()
	_drum(0.905, 0.922, 0.032, 10, BRASS)
	_drum(0.922, 0.948, 0.024, 10, JADE)
	_drum(0.948, 0.962, 0.015, 10, BRASS)
	_rod(Vector3(0.0, 0.958, 0.0), Vector3(0.0, 0.992, 0.0), 0.009, BRASS, 0.002, 8)
	var lz: float = 0.28 if bays % 2 == 0 else 0.22
	var ly: float = 0.45 if bays % 2 == 0 else 0.25
	_box(0.0, ly, lz + 0.016, 0.026, 0.068, 0.024, IRON)
	_rod(Vector3(0.0, ly + 0.018, lz), Vector3(0.0, ly + 0.018, lz + 0.13), 0.008, IRON, -1.0, 6)
	_rod(Vector3(0.0, ly - 0.024, lz), Vector3(0.0, ly + 0.018, lz + 0.095), 0.006, IRON, -1.0, 6)
	_rod(Vector3(0.0, ly + 0.020, lz + 0.125), Vector3(0.0, ly + 0.006, lz + 0.125), 0.010, IRON, 0.026, 8)
	_rod(Vector3(0.0, ly + 0.008, lz + 0.125), Vector3(0.0, ly - 0.048, lz + 0.125), 0.019, LIGHT, 0.016, 8)
	_rod(Vector3(0.0, ly - 0.048, lz + 0.125), Vector3(0.0, ly - 0.082, lz + 0.125), 0.006, RED, 0.003, 6)
	for i: int in range(bays):
		var bx: float = -0.44 + (float(i) + 0.5) * bw
		var bh: float = 0.78 - 0.30 * floorf((absf(bx) / 0.44) * hb) / hb
		var ww: float = maxf(0.022, minf(bw - pw - 0.028, 0.17))
		var wt: float = bh - 0.09
		var wb: float = maxf(0.28, wt - 0.13)
		var ym: float = (wb + wt) * 0.5
		_rod(Vector3(bx - ww * 0.48, wb + 0.004, 0.0), Vector3(bx + ww * 0.48, wt - 0.004, 0.0), 0.006, JADE, -1.0, 4)
		_rod(Vector3(bx + ww * 0.48, wb + 0.004, 0.0), Vector3(bx - ww * 0.48, wt - 0.004, 0.0), 0.006, JADE, -1.0, 4)
		_rod(Vector3(bx - ww * 0.48, ym, 0.0), Vector3(bx + ww * 0.48, ym, 0.0), 0.006, JADE, -1.0, 4)
		_rod(Vector3(bx, wb + 0.004, 0.0), Vector3(bx, wt - 0.004, 0.0), 0.006, JADE, -1.0, 4)
		_rod(Vector3(bx, 0.22, -0.255), Vector3(bx, 0.22, 0.255), 0.009, BRASS, -1.0, 6)
		_leaf(Vector3(bx, 0.185, 0.230), Vector3(bx, 0.255, 0.230), Vector3(0.020, 0.0, 0.0), IRON)
		_leaf(Vector3(bx, 0.185, -0.230), Vector3(bx, 0.255, -0.230), Vector3(0.020, 0.0, 0.0), IRON)
		if bx <= 0.0:
			var xl: float = bx - bw * 0.5 - 0.022
			_rod(Vector3(xl, bh + pitch + 0.012, 0.0), Vector3(xl - 0.030, bh + pitch + 0.028 + lift, 0.0), 0.012, BRASS, 0.004, 6)
		if bx >= 0.0:
			var xr: float = bx + bw * 0.5 + 0.022
			_rod(Vector3(xr, bh + pitch + 0.012, 0.0), Vector3(xr + 0.030, bh + pitch + 0.028 + lift, 0.0), 0.012, BRASS, 0.004, 6)

func _make_stone_revetment() -> void:
	var nb: int = maxi(1, bays)
	var nr: int = maxi(2, rows + 1)
	var cv: float = clampf(curve, 0.0, 0.38)
	var z0: float = 0.38
	var zt: float = z0 - cv * 0.62
	var cf: float = zt - 0.045
	var sa: Color = CREAM.lerp(tint, 0.30).darkened(0.08)
	var sb: Color = CREAM.lerp(IRON, 0.24)
	var dm: Color = CREAM.lerp(JADE, 0.30).darkened(0.24)
	var cp: Color = CREAM.lerp(LIGHT, 0.16)
	var wd: Color = WOOD.darkened(0.28)
	var ir: Color = IRON.darkened(0.20)
	_box(0.0, 0.045, -0.01, 1.0, 0.09, 0.98, ir.lerp(JADE, 0.32))
	_box(0.0, 0.115, -0.024, 0.988, 0.068, 0.928, dm)
	_box(0.0, 0.495, (-0.496 + cf) * 0.5, 0.992, 0.716, cf + 0.496, sb.darkened(0.28))
	var ch: float = 0.70 / float(nr)
	var weeps: Array[Vector2] = []
	for r: int in range(nr):
		var t: float = (float(r) + 0.5) / float(nr)
		var cy: float = 0.145 + (float(r) + 0.5) * ch
		var zf: float = z0 - cv * 0.62 * t * (0.45 + 0.55 * t)
		var off: float = 0.5 if (r % 2 == 1) else 0.0
		for c: int in range(nb + (1 if r % 2 == 1 else 0)):
			var u0: float = clampf((float(c) - off) / float(nb), 0.0, 1.0)
			var u1: float = clampf((float(c) + 1.0 - off) / float(nb), 0.0, 1.0)
			if u1 - u0 < 0.02: continue
			var sw: float = u1 - u0 - 0.004
			var xc: float = -0.5 + (u0 + u1) * 0.5
			var sd: float = (zf + 0.005 + 0.003 * float((r * 3 + c * 5) % 7)) - (zt - 0.06)
			var sz: float = (zt - 0.06) + sd * 0.5
			var sc: Color = (sa if (r + c) % 2 == 0 else sb).darkened(0.05 * float((r * 7 + c * 3) % 3))
			if r == 0: sc = sc.lerp(dm, 0.55)
			if r == 0 and sw > 0.14 and (c == 0 or c == nb - 1):
				var cw: float = (sw - 0.032) * 0.5
				_box(xc - (0.032 + cw) * 0.5, cy, sz, cw, ch - 0.004, sd, sc)
				_box(xc + (0.032 + cw) * 0.5, cy, sz, cw, ch - 0.004, sd, sc)
				_quad(Vector3(xc - 0.016, cy - ch * 0.48, zf - 0.042), Vector3(xc + 0.016, cy - ch * 0.48, zf - 0.042), Vector3(xc + 0.016, cy + ch * 0.48, zf - 0.042), Vector3(xc - 0.016, cy + ch * 0.48, zf - 0.042), ir.darkened(0.55))
				weeps.append(Vector2(xc, zf))
			else: _box(xc, cy, sz, sw, ch - 0.004, sd, sc)
	_box(0.0, 0.864, (-0.494 + zt + 0.024) * 0.5, 0.994, 0.038, zt + 0.518, TILE.lerp(IRON, 0.34))
	for b: int in range(nb): _box(-0.5 + (float(b) + 0.5) / float(nb), 0.914, (-0.497 + zt + 0.068) * 0.5, 1.0 / float(nb) - 0.006, 0.064, zt + 0.565, cp.darkened(0.03 * float(b % 2)))
	_cut()
	var pw: float = minf(0.052, 0.26 / float(nb + 1))
	for i: int in range(nb + 1):
		var px: float = clampf(-0.5 + float(i) / float(nb), -0.468, 0.468)
		var zb: float = z0 - cv * 0.62 * 0.20 * (0.45 + 0.55 * 0.20) + 0.046 + float(i % 6) * 0.0012
		var zu: float = z0 - cv * 0.62 * 0.72 * (0.45 + 0.55 * 0.72) + 0.042 + float(i % 6) * 0.0012
		var cfb: float = cf + 0.002 + float(i % 6) * 0.0008
		_box(px, 0.23, (cfb + zb) * 0.5, pw + 0.010, 0.30, zb - cfb, dm.lerp(sa, 0.45))
		_box(px, 0.61, (cfb + 0.0008 + zu) * 0.5, pw, 0.50, zu - (cfb + 0.0008), sa.lightened(0.05))
		_rod(Vector3(px, 0.03, z0 + 0.066), Vector3(px, 0.895, zt + 0.066), 0.010, wd, 0.0085, 8)
		_box(px, 0.37, lerpf(z0, zt, 0.393) + 0.062, pw * 0.62, 0.052, 0.042, ir)
		_box(px, 0.72, lerpf(z0, zt, 0.798) + 0.062, pw * 0.62, 0.052, 0.042, ir)
	_box(0.0, 0.37, lerpf(z0, zt, 0.393) + 0.058, 0.99, 0.040, 0.032, wd.lightened(0.08))
	_box(0.0, 0.72, lerpf(z0, zt, 0.798) + 0.058, 0.99, 0.040, 0.032, wd.lightened(0.08))
	var wy: float = 0.145 + ch * 0.5
	var wh: float = minf(ch - 0.018, 0.13) * 0.5
	for wp: Vector2 in weeps:
		_box(wp.x, wy - wh, wp.y + 0.002, 0.052, 0.018, 0.068, cp.darkened(0.14))
		_box(wp.x, wy + wh, wp.y + 0.002, 0.052, 0.018, 0.062, cp.darkened(0.10))
		_rod(Vector3(wp.x, wy + 0.004, wp.y - 0.040), Vector3(wp.x, wy - 0.008, wp.y + 0.030), 0.0085, ir, 0.008, 6)
		_rod(Vector3(wp.x, wy - wh + 0.006, wp.y + 0.016), Vector3(wp.x, wy + wh - 0.004, wp.y + 0.016), 0.0028, ir, 0.0028, 6)
	_box(0.0, 0.972, -0.43, 1.0, 0.056, 0.14, cp.darkened(0.08))
	_cut()
	var zm: float = z0 - cv * 0.62 * 0.60 * (0.45 + 0.55 * 0.60)
	var gb: int = nb >> 1
	for b: int in range(nb):
		var bx: float = -0.5 + (float(b) + 0.5) / float(nb)
		if (b == 0 or b == nb - 1) and (nb == 1 or b != gb):
			_rod(Vector3(bx, 0.585, zm - 0.06), Vector3(bx, 0.585, zm + 0.030), 0.0055, ir, 0.0055, 6)
			for s: int in range(6): _rod(Vector3(bx + cos(TAU * float(s) / 6.0) * 0.013, 0.554 + sin(TAU * float(s) / 6.0) * 0.029, zm + 0.028), Vector3(bx + cos(TAU * float(s + 1) / 6.0) * 0.013, 0.554 + sin(TAU * float(s + 1) / 6.0) * 0.029, zm + 0.028), 0.0042, ir, 0.0042, 6)
		elif b != gb:
			_quad(Vector3(bx - 0.014, 0.555, zm + 0.024), Vector3(bx, 0.525, zm + 0.024), Vector3(bx + 0.014, 0.555, zm + 0.024), Vector3(bx, 0.585, zm + 0.024), ir)
			_rod(Vector3(bx, 0.555, zm - 0.06), Vector3(bx, 0.555, zm + 0.034), 0.0045, BRASS, 0.0045, 6)
	for j: int in range(maxi(1, nb - 1)): _box(0.0 if nb == 1 else -0.5 + float(j + 1) / float(nb), 0.949, zt - 0.06, 0.036, 0.012, 0.016, ir)
	var gx: float = 0.22 if nb == 1 else -0.5 + (float(gb) + 0.5) / float(nb)
	var gz: float = z0 - cv * 0.62 * 0.54 * (0.45 + 0.55 * 0.54) + 0.024
	_box(gx, 0.54, gz - 0.025, 0.038, 0.26, 0.056, ir)
	_box(gx, 0.54, gz + 0.002, 0.030, 0.24, 0.008, CREAM)
	for k: int in range(6): _quad(Vector3(gx - 0.011, 0.44 + float(k) * 0.04 - 0.004, gz + 0.007), Vector3(gx + 0.011, 0.44 + float(k) * 0.04 - 0.004, gz + 0.007), Vector3(gx + 0.011, 0.44 + float(k) * 0.04 + 0.004, gz + 0.007), Vector3(gx - 0.011, 0.44 + float(k) * 0.04 + 0.004, gz + 0.007), RED if k == 5 else BRASS)
	for b: int in range(nb): _quad(Vector3(-0.5 + float(b) / float(nb), 0.085, 0.443), Vector3(-0.5 + float(b + 1) / float(nb), 0.085, 0.443), Vector3(-0.5 + float(b + 1) / float(nb), 0.145, 0.443), Vector3(-0.5 + float(b) / float(nb), 0.145, 0.443), JADE.darkened(0.45))

func _make_brick_arch() -> void:
	var nb: int = maxi(1, bays)
	var nr: int = maxi(1, rows)
	var ry: float = 0.15 + clampf(curve, 0.0, 0.38) * 0.66
	var brk: Color = RED.lerp(tint, 0.12)
	var brk_d: Color = brk.darkened(0.22)
	var stn: Color = CREAM.lerp(tint, 0.06)
	var slt: Color = TILE.lerp(tint, 0.08)
	var hz: Vector3 = Vector3(0.0, 0.0, 0.40)
	_box(0.0, 0.008, 0.0, 0.486, 0.016, 0.82, stn.darkened(0.08))
	_box(0.0, 0.9175, 0.0, 0.97, 0.035, 0.87, stn)
	_box(0.0, 0.955, 0.0, 1.00, 0.040, 0.96, slt)
	_box(0.0, 0.9875, 0.0, 0.96, 0.025, 0.86, brk_d)
	for si in 2:
		var s: float = -1.0 if si == 0 else 1.0
		_box(s * 0.3625, 0.50, 0.0, 0.235, 0.796, 0.796, brk)
		_box(s * 0.3675, 0.05, 0.0, 0.245, 0.10, 0.86, stn)
	for i in 16:
		var c0: float = cos(PI * float(i) / 16.0)
		var s0: float = sin(PI * float(i) / 16.0)
		var c1: float = cos(PI * float(i + 1) / 16.0)
		var s1: float = sin(PI * float(i + 1) / 16.0)
		var p0: Vector3 = Vector3(c0 * 0.245, 0.42 + s0 * ry, 0.0)
		var p1: Vector3 = Vector3(c1 * 0.245, 0.42 + s1 * ry, 0.0)
		var v0: Vector3 = Vector3(c0 * 0.242, 0.42 + s0 * (ry - 0.0033), 0.0)
		var v1: Vector3 = Vector3(c1 * 0.242, 0.42 + s1 * (ry - 0.0033), 0.0)
		var q0: Vector3 = Vector3(c0 * 0.289, 0.42 + s0 * (ry + 0.049), 0.0)
		var q1: Vector3 = Vector3(c1 * 0.289, 0.42 + s1 * (ry + 0.049), 0.0)
		var fz: Vector3 = Vector3(0.0, 0.0, 0.426 if i % 2 == 0 else 0.415)
		var vc: Color = brk_d if i % 2 == 0 else brk.lightened(0.08)
		_quad(p1 + hz, Vector3(p1.x, 0.90, 0.40), Vector3(p0.x, 0.90, 0.40), p0 + hz, brk)
		_quad(p0 - hz, Vector3(p0.x, 0.90, -0.40), Vector3(p1.x, 0.90, -0.40), p1 - hz, brk)
		_quad(p0 + hz, p0 - hz, p1 - hz, p1 + hz, brk.darkened(0.20) if i % 2 == 0 else brk)
		_quad(v1 + fz, q1 + fz, q0 + fz, v0 + fz, vc)
		_quad(v0 - fz, q0 - fz, q1 - fz, v1 - fz, vc)
		_quad(v0 + fz, v0 - fz, v1 - fz, v1 + fz, vc.darkened(0.12))
		_quad(q1 + fz, q1 - fz, q0 - fz, q0 + fz, vc.darkened(0.15))
		_quad(v0 - fz, v0 + fz, q0 + fz, q0 - fz, vc.darkened(0.18))
		_quad(v1 + fz, v1 - fz, q1 - fz, q1 + fz, vc.darkened(0.18))
	_cut()
	var nrib: int = mini(nb, 6)
	var nd: int = mini(9, 3 + nb * 2)
	for si in 2:
		var s: float = -1.0 if si == 0 else 1.0
		_box(s * 0.448, 0.50, 0.0, 0.068, 0.794, 0.848, brk_d)
		_box(s * 0.275, 0.251, 0.0, 0.052, 0.296, 0.838, slt)
		_box(s * 0.365, 0.412, 0.0, 0.250, 0.042, 0.878, stn)
		for k in nr:
			_box(s * 0.368, lerpf(0.16, 0.35, 0.5 if nr == 1 else float(k) / float(nr - 1)), 0.0, 0.240, 0.018, 0.862, stn if k % 2 == 0 else slt)
	for d in nd:
		_box(lerpf(-0.44, 0.44, float(d) / float(nd - 1)), 0.892, 0.0, 0.036, 0.022, 0.895 - float(d % 2) * 0.002, brk_d)
	_box(0.0, 0.42 + ry + 0.032, 0.0, 0.072, 0.092, 0.905, stn)
	_box(0.0, 0.42 + ry + 0.072, 0.0, 0.090, 0.020, 0.918, stn.lightened(0.06))
	for i in 16:
		var c0: float = cos(PI * float(i) / 16.0)
		var s0: float = sin(PI * float(i) / 16.0)
		var c1: float = cos(PI * float(i + 1) / 16.0)
		var s1: float = sin(PI * float(i + 1) / 16.0)
		var a0: Vector3 = Vector3(c0 * 0.287, 0.42 + s0 * (ry + 0.047), 0.0)
		var a1: Vector3 = Vector3(c1 * 0.287, 0.42 + s1 * (ry + 0.047), 0.0)
		var b0: Vector3 = Vector3(c0 * 0.309, 0.42 + s0 * (ry + 0.071), 0.0)
		var b1: Vector3 = Vector3(c1 * 0.309, 0.42 + s1 * (ry + 0.071), 0.0)
		var az: Vector3 = Vector3(0.0, 0.0, 0.436)
		_quad(a1 + az, b1 + az, b0 + az, a0 + az, stn)
		_quad(a0 - az, b0 - az, b1 - az, a1 - az, stn)
		_quad(b1 + az, b1 - az, b0 - az, b0 + az, stn.darkened(0.10))
		_quad(a0 + az, a0 - az, a1 - az, a1 + az, stn.darkened(0.12))
		for r in nrib:
			var rz: float = 0.0 if nrib == 1 else lerpf(-0.29, 0.29, float(r) / float(nrib - 1))
			var ri0: Vector3 = Vector3(c0 * 0.231, 0.42 + s0 * (ry - 0.0155), rz)
			var ri1: Vector3 = Vector3(c1 * 0.231, 0.42 + s1 * (ry - 0.0155), rz)
			var ro0: Vector3 = Vector3(c0 * 0.248, 0.42 + s0 * (ry + 0.003), rz)
			var ro1: Vector3 = Vector3(c1 * 0.248, 0.42 + s1 * (ry + 0.003), rz)
			var dz: Vector3 = Vector3(0.0, 0.0, 0.024)
			var rc: Color = slt if r % 2 == 0 else stn.darkened(0.06)
			_quad(ri0 + dz, ri0 - dz, ri1 - dz, ri1 + dz, rc)
			_quad(ri1 + dz, ro1 + dz, ro0 + dz, ri0 + dz, rc.darkened(0.14))
			_quad(ri0 - dz, ro0 - dz, ro1 - dz, ri1 - dz, rc.darkened(0.14))
	_cut()
	for si in 2:
		var s: float = -1.0 if si == 0 else 1.0
		var px: float = s * 0.365
		_box(px, 0.805, 0.0, 0.072, 0.078, 0.830, slt)
		_rod(Vector3(px, 0.805, -0.422), Vector3(px, 0.805, 0.422), 0.028, JADE, -1.0, 12)
		_rod(Vector3(px, 0.805, -0.430), Vector3(px, 0.805, 0.430), 0.011, BRASS, -1.0, 8)
		_rod(Vector3(px, 0.66, -0.428), Vector3(px, 0.66, 0.428), 0.008, IRON, -1.0, 6)
		_box(px, 0.54, 0.408, 0.032, 0.068, 0.018, IRON)
		_rod(Vector3(px, 0.555, 0.410), Vector3(px, 0.555, 0.472), 0.005, IRON, -1.0, 6)
		_rod(Vector3(px, 0.515, 0.410), Vector3(px, 0.555, 0.456), 0.004, IRON, -1.0, 6)
		_box(px, 0.525, 0.470, 0.026, 0.044, 0.042, LIGHT)
		_box(px, 0.552, 0.470, 0.036, 0.012, 0.054, BRASS)
		_box(px, 0.498, 0.470, 0.030, 0.010, 0.046, BRASS)
		_rod(Vector3(px, 0.558, 0.470), Vector3(px, 0.574, 0.470), 0.005, BRASS, 0.001, 6)
		for fi in 2:
			var f: float = -1.0 if fi == 0 else 1.0
			var tz: float = f * 0.404
			_box(s * 0.267, 0.056, f * 0.425, 0.044, 0.108, 0.055, stn.lightened(0.05))
			_rod(Vector3(px - 0.030, 0.626, tz), Vector3(px + 0.030, 0.694, tz), 0.0055, IRON, -1.0, 6)
			_rod(Vector3(px + 0.030, 0.626, tz), Vector3(px - 0.030, 0.694, tz), 0.0055, IRON, -1.0, 6)
			_rod(Vector3(px, 0.66, f * 0.408), Vector3(px, 0.66, f * 0.422), 0.010, BRASS, -1.0, 6)
	var ay: float = 0.42 + ry - 0.017
	_rod(Vector3(0.0, ay, -0.38), Vector3(0.0, ay, 0.38), 0.006, IRON, -1.0, 6)
	for r in nrib:
		var rz: float = 0.0 if nrib == 1 else lerpf(-0.29, 0.29, float(r) / float(nrib - 1))
		_rod(Vector3(0.0, ay - 0.004, rz - 0.018), Vector3(0.0, ay - 0.004, rz + 0.018), 0.012, BRASS, -1.0, 8)

func _make_fanlight() -> void:
	var cy: float = 0.045
	var nb: int = maxi(1, bays)
	var nr: int = maxi(1, rows)
	var span: float = 0.485
	var amp: float = minf(curve * 0.11, span / float(nr) * 0.32)
	var a0: float = 0.0
	var a1: float = 0.0
	var r0: float = 0.0
	var r1: float = 0.0
	var dz: float = 0.0
	var hw: float = 0.0
	var p0: Vector3 = Vector3.ZERO
	var p1: Vector3 = Vector3.ZERO
	var p2: Vector3 = Vector3.ZERO
	var p3: Vector3 = Vector3.ZERO
	var bz: Vector3 = Vector3.ZERO
	_box(0.0, 0.017, 0.0, 1.0, 0.034, 0.98, CREAM)
	_box(0.0, 0.059, 0.0, 0.97, 0.038, 0.78, WOOD)
	_box(-0.455, 0.068, 0.0, 0.085, 0.064, 0.92, CREAM)
	_box(0.455, 0.068, 0.0, 0.085, 0.064, 0.92, CREAM)
	_box(0.0, 0.93, 0.0, 0.095, 0.11, 0.96, CREAM)
	_box(0.0, 0.97, 0.0, 0.12, 0.032, 1.0, CREAM)
	_drum(0.078, 0.13, 0.056, 12, BRASS)
	for pi: int in range(4):
		var segs: int = 32 if pi < 2 else 16
		var ri: float = 0.86 if pi == 0 else (0.76 if pi == 1 else (0.175 if pi == 2 else 0.145))
		var ro: float = 0.945 if pi == 0 else (0.865 if pi == 1 else (0.245 if pi == 2 else 0.18))
		dz = 0.42 if pi == 0 else (0.34 if pi == 1 else (0.28 if pi == 2 else 0.21))
		var col: Color = CREAM if pi == 0 else (WOOD if pi == 1 or pi == 2 else RED)
		bz = Vector3(0.0, 0.0, -dz * 2.0)
		for i: int in range(segs):
			a0 = PI * float(i) / float(segs)
			a1 = PI * float(i + 1) / float(segs)
			p0 = Vector3(cos(a0) * ri * 0.5, cy + sin(a0) * ri, dz)
			p1 = Vector3(cos(a0) * ro * 0.5, cy + sin(a0) * ro, dz)
			p2 = Vector3(cos(a1) * ro * 0.5, cy + sin(a1) * ro, dz)
			p3 = Vector3(cos(a1) * ri * 0.5, cy + sin(a1) * ri, dz)
			_quad(p0, p1, p2, p3, col)
			_quad(p3 + bz, p2 + bz, p1 + bz, p0 + bz, col)
			_quad(p1, p1 + bz, p2 + bz, p2, col)
			_quad(p3, p3 + bz, p0 + bz, p0, col)
	for i: int in range(1, nb):
		a0 = PI * float(i) / float(nb)
		bz = Vector3(0.0, 0.0, -0.548)
		var ox: float = -sin(a0) * 0.009
		var oy: float = cos(a0) * 0.018
		p0 = Vector3(cos(a0) * 0.23 * 0.5 + ox, cy + sin(a0) * 0.23 + oy, 0.274)
		p1 = Vector3(cos(a0) * 0.23 * 0.5 - ox, cy + sin(a0) * 0.23 - oy, 0.274)
		p2 = Vector3(cos(a0) * 0.775 * 0.5 - ox, cy + sin(a0) * 0.775 - oy, 0.274)
		p3 = Vector3(cos(a0) * 0.775 * 0.5 + ox, cy + sin(a0) * 0.775 + oy, 0.274)
		_quad(p0, p1, p2, p3, WOOD)
		_quad(p3 + bz, p2 + bz, p1 + bz, p0 + bz, WOOD)
		_quad(p1, p1 + bz, p2 + bz, p2, WOOD)
		_quad(p3, p3 + bz, p0 + bz, p0, WOOD)
	_cut()
	_box(0.0, 0.037, 0.0, 0.985, 0.01, 0.9, TILE)
	_box(0.0, 0.072, 0.0, 0.145, 0.016, 0.84, CREAM)
	var n_r: int = maxi(16, nb * (6 if nb <= 5 and nr <= 4 else (4 if nb <= 6 else 2)))
	for pi: int in range(nr + 1):
		var segs: int = 28 if pi == 0 else (16 if pi == 1 else n_r)
		var rb: float = 0.75 if pi == 0 else (0.252 if pi == 1 else 0.255 + span * float(pi - 1) / float(nr))
		hw = 0.015 if pi == 0 else (0.013 if pi == 1 else 0.011)
		dz = 0.214 if pi == 0 else 0.184 - float(pi) * 0.004
		var ar: float = amp if pi >= 2 else 0.0
		var col: Color = RED if pi == 0 else IRON
		bz = Vector3(0.0, 0.0, -dz * 2.0)
		for i: int in range(segs):
			a0 = PI * float(i) / float(segs)
			a1 = PI * float(i + 1) / float(segs)
			r0 = rb + ar * absf(sin(a0 * float(nb)))
			r1 = rb + ar * absf(sin(a1 * float(nb)))
			p0 = Vector3(cos(a0) * (r0 - hw) * 0.5, cy + sin(a0) * (r0 - hw), dz)
			p1 = Vector3(cos(a0) * (r0 + hw) * 0.5, cy + sin(a0) * (r0 + hw), dz)
			p2 = Vector3(cos(a1) * (r1 + hw) * 0.5, cy + sin(a1) * (r1 + hw), dz)
			p3 = Vector3(cos(a1) * (r1 - hw) * 0.5, cy + sin(a1) * (r1 - hw), dz)
			_quad(p0, p1, p2, p3, col)
			_quad(p3 + bz, p2 + bz, p1 + bz, p0 + bz, col)
			_quad(p1, p1 + bz, p2 + bz, p2, col)
			_quad(p3, p3 + bz, p0 + bz, p0, col)
	var bars: PackedFloat32Array = PackedFloat32Array()
	var rb_top: float = 0.255 + span * float(nr - 1) / float(nr)
	var rs: float = rb_top + (amp - 0.008 if nr >= 2 else -0.005)
	var rm: float = rb_top + (0.742 - rb_top) * (0.56 + curve * 0.55)
	for k: int in range(nb):
		a0 = PI * float(k) / float(nb)
		a1 = PI * float(k + 1) / float(nb)
		var am: float = (a0 + a1) * 0.5
		var q0: float = lerpf(a0, am, 0.5)
		var q1: float = lerpf(a1, am, 0.5)
		bars.append_array(PackedFloat32Array([cos(am) * rs * 0.5, cy + sin(am) * rs, cos(am) * 0.748 * 0.5, cy + sin(am) * 0.748, cos(a0) * rb_top * 0.5, cy + sin(a0) * rb_top, cos(q0) * rm * 0.5, cy + sin(q0) * rm, cos(q0) * rm * 0.5, cy + sin(q0) * rm, cos(am) * 0.742 * 0.5, cy + sin(am) * 0.742, cos(a1) * rb_top * 0.5, cy + sin(a1) * rb_top, cos(q1) * rm * 0.5, cy + sin(q1) * rm, cos(q1) * rm * 0.5, cy + sin(q1) * rm, cos(am) * 0.742 * 0.5, cy + sin(am) * 0.742]))
	var nh: int = maxi(3, nb + 2)
	for i: int in range(nh):
		a0 = PI * float(i + 1) / float(nh + 1)
		bars.append_array(PackedFloat32Array([cos(a0) * 0.05 * 0.5, cy + sin(a0) * 0.05, cos(a0) * 0.155 * 0.5, cy + sin(a0) * 0.155]))
	for i: int in range(0, bars.size(), 4):
		var bar_z: float = 0.162 - float((i / 4) % 10) * 0.001
		bz = Vector3(0.0, 0.0, -bar_z * 2.0)
		var dx: float = (bars[i + 2] - bars[i]) * 2.0
		var dy: float = bars[i + 3] - bars[i + 1]
		var ln: float = maxf(sqrt(dx * dx + dy * dy), 0.0001)
		var ox: float = -dy / ln * 0.0045
		var oy: float = dx / ln * 0.009
		p0 = Vector3(bars[i] + ox, bars[i + 1] + oy, bar_z)
		p1 = Vector3(bars[i] - ox, bars[i + 1] - oy, bar_z)
		p2 = Vector3(bars[i + 2] - ox, bars[i + 3] - oy, bar_z)
		p3 = Vector3(bars[i + 2] + ox, bars[i + 3] + oy, bar_z)
		_quad(p0, p1, p2, p3, IRON)
		_quad(p3 + bz, p2 + bz, p1 + bz, p0 + bz, IRON)
		_quad(p1, p1 + bz, p2 + bz, p2, IRON)
		_quad(p3, p3 + bz, p0 + bz, p0, IRON)
	_cut()
	_box(0.0, 0.935, 0.0, 0.026, 0.105, 0.975, BRASS)
	_drum(0.972, 1.0, 0.032, 10, BRASS)
	var nc: int = maxi(4, nb)
	var gs: PackedFloat32Array = _fanlight_gs
	for i: int in range(10):
		a0 = PI * float(i) / 10.0
		a1 = PI * float(i + 1) / 10.0
		bz = Vector3(0.0, 0.0, -0.376)
		p0 = Vector3(cos(a0) * 0.064, cy + sin(a0) * 0.128, 0.188)
		p1 = Vector3(cos(a0) * 0.075, cy + sin(a0) * 0.15, 0.188)
		p2 = Vector3(cos(a1) * 0.075, cy + sin(a1) * 0.15, 0.188)
		p3 = Vector3(cos(a1) * 0.064, cy + sin(a1) * 0.128, 0.188)
		_quad(p0, p1, p2, p3, JADE)
		_quad(p3 + bz, p2 + bz, p1 + bz, p0 + bz, JADE)
		_quad(p1, p1 + bz, p2 + bz, p2, JADE)
		_quad(p3, p3 + bz, p0 + bz, p0, JADE)
	for i: int in range(nc + 1):
		var ac: float = clampf(PI * float(i) / float(nc), 0.11, PI - 0.11)
		bz = Vector3(0.0, 0.0, -0.87)
		if absf(ac - PI * 0.5) >= 0.08:
			a0 = ac - 0.02
			a1 = ac + 0.02
			p0 = Vector3(cos(a0) * 0.384, cy + sin(a0) * 0.768, 0.435)
			p1 = Vector3(cos(a0) * 0.475, cy + sin(a0) * 0.95, 0.435)
			p2 = Vector3(cos(a1) * 0.475, cy + sin(a1) * 0.95, 0.435)
			p3 = Vector3(cos(a1) * 0.384, cy + sin(a1) * 0.768, 0.435)
			_quad(p0, p1, p2, p3, BRASS)
			_quad(p3 + bz, p2 + bz, p1 + bz, p0 + bz, BRASS)
			_quad(p1, p1 + bz, p2 + bz, p2, BRASS)
			_quad(p3, p3 + bz, p0 + bz, p0, BRASS)
	for k: int in range(nb):
		var am: float = PI * (float(k) + 0.5) / float(nb)
		var bx: float = cos(am) * 0.3575
		var by: float = cy + sin(am) * 0.715
		var tl: float = minf(0.085, 0.68 * PI / float(nb) * 0.42)
		var tx: float = -sin(am) * 0.5
		var ty: float = cos(am)
		var rx: float = -cos(am) * 0.5
		var ry: float = -sin(am)
		var ix: float = lerpf(-0.4, 0.4, (float(k) + 0.5) / float(nb))
		var pw: float = minf(0.032, 0.32 / float(nb))
		_quad(Vector3(ix - pw, 0.048, 0.398), Vector3(ix + pw, 0.048, 0.398), Vector3(ix + pw, 0.06, 0.398), Vector3(ix - pw, 0.06, 0.398), JADE)
		_quad(Vector3(ix - pw, 0.06, -0.398), Vector3(ix + pw, 0.06, -0.398), Vector3(ix + pw, 0.048, -0.398), Vector3(ix - pw, 0.048, -0.398), JADE)
		for si: int in range(2):
			var s: float = 1.0 if si == 0 else -1.0
			var zb: float = (0.192 + float(k) * 0.0022) * s
			var zt: float = 0.245 * s
			var va: Vector3 = Vector3(bx - 0.014, by, zb)
			var vb: Vector3 = Vector3(bx, by - 0.028, zb)
			var vc: Vector3 = Vector3(bx + 0.014, by, zb)
			var vd: Vector3 = Vector3(bx, by + 0.028, zb)
			var vt: Vector3 = Vector3(bx, by, zt)
			_tri(va if s > 0.0 else vb, vb if s > 0.0 else va, vt, JADE)
			_tri(vb if s > 0.0 else vc, vc if s > 0.0 else vb, vt, JADE)
			_tri(vc if s > 0.0 else vd, vd if s > 0.0 else vc, vt, JADE)
			_tri(vd if s > 0.0 else va, va if s > 0.0 else vd, vt, JADE)
			_leaf(Vector3(bx, by, zb + 0.0005 * s), Vector3(bx + tx * tl + rx * 0.03, by + ty * tl + ry * 0.03, zb + 0.0005 * s), Vector3(-rx * 0.016, -ry * 0.016, 0.0), BRASS)
			_leaf(Vector3(bx, by, zb - 0.0005 * s), Vector3(bx - tx * tl + rx * 0.03, by - ty * tl + ry * 0.03, zb - 0.0005 * s), Vector3(-rx * 0.016, -ry * 0.016, 0.0), BRASS)
	for i: int in range(nb + 1):
		var sx: float = lerpf(-0.4, 0.4, float(i) / float(nb))
		for si: int in range(2):
			var s: float = 1.0 if si == 0 else -1.0
			var zb: float = 0.395 * s
			var zt: float = 0.432 * s
			var va: Vector3 = Vector3(sx - 0.008, 0.054, zb)
			var vb: Vector3 = Vector3(sx, 0.045, zb)
			var vc: Vector3 = Vector3(sx + 0.008, 0.054, zb)
			var vd: Vector3 = Vector3(sx, 0.063, zb)
			var vt: Vector3 = Vector3(sx, 0.054, zt)
			_tri(va if s > 0.0 else vb, vb if s > 0.0 else va, vt, BRASS)
			_tri(vb if s > 0.0 else vc, vc if s > 0.0 else vb, vt, BRASS)
			_tri(vc if s > 0.0 else vd, vd if s > 0.0 else vc, vt, BRASS)
			_tri(vd if s > 0.0 else va, va if s > 0.0 else vd, vt, BRASS)
	for si: int in range(2):
		var s: float = 1.0 if si == 0 else -1.0
		for i: int in range(0, gs.size(), 4):
			var gz: float = 0.189 - float(i / 4) * 0.0012
			bz = Vector3(0.0, 0.0, -gz * 2.0)
			var dx: float = (gs[i + 2] - gs[i]) * s * 2.0
			var dy: float = gs[i + 3] - gs[i + 1]
			var ln: float = maxf(sqrt(dx * dx + dy * dy), 0.0001)
			var ox: float = -dy / ln * 0.0055
			var oy: float = dx / ln * 0.011
			p0 = Vector3(gs[i] * s + ox, gs[i + 1] + oy, gz)
			p1 = Vector3(gs[i] * s - ox, gs[i + 1] - oy, gz)
			p2 = Vector3(gs[i + 2] * s - ox, gs[i + 3] - oy, gz)
			p3 = Vector3(gs[i + 2] * s + ox, gs[i + 3] + oy, gz)
			_quad(p0, p1, p2, p3, IRON)
			_quad(p3 + bz, p2 + bz, p1 + bz, p0 + bz, IRON)
			_quad(p1, p1 + bz, p2 + bz, p2, IRON)
			_quad(p3, p3 + bz, p0 + bz, p0, IRON)
	var jw: PackedFloat32Array = _fanlight_jw
	for ji: int in range(0, jw.size(), 6):
		for si: int in range(2):
			var s: float = 1.0 if si == 0 else -1.0
			var zb: float = jw[ji + 4] * s
			var zt: float = jw[ji + 5] * s
			var va: Vector3 = Vector3(jw[ji] - jw[ji + 2], jw[ji + 1], zb)
			var vb: Vector3 = Vector3(jw[ji], jw[ji + 1] - jw[ji + 3], zb)
			var vc: Vector3 = Vector3(jw[ji] + jw[ji + 2], jw[ji + 1], zb)
			var vd: Vector3 = Vector3(jw[ji], jw[ji + 1] + jw[ji + 3], zb)
			var vt: Vector3 = Vector3(jw[ji], jw[ji + 1], zt)
			_tri(va if s > 0.0 else vb, vb if s > 0.0 else va, vt, LIGHT)
			_tri(vb if s > 0.0 else vc, vc if s > 0.0 else vb, vt, LIGHT)
			_tri(vc if s > 0.0 else vd, vd if s > 0.0 else vc, vt, LIGHT)
			_tri(vd if s > 0.0 else va, va if s > 0.0 else vd, vt, LIGHT)
