@tool
extends "res://world/structure/StreetWorkshop.gd"

static var _sg: Array[float] = [-1.0, 1.0]

func _construct(kind: String) -> void:
	match kind:
		"Dougong": _make_dougong()
		"RainbowBeam": _make_rainbow_beam()
		"KingTruss": _make_king_truss()
		"PurlinRack": _make_purlin_rack()
		"Cantilever": _make_cantilever()
		"CeilingGrid": _make_ceiling_grid()
		"FloorJoist": _make_floor_joist()
		"CarvedBeam": _make_carved_beam()
		_: push_error("Unknown member: " + kind)

func _make_dougong() -> void:
	var nr: int = maxi(1, rows)
	var nb: int = maxi(1, bays)
	var lift: float = clampf(curve, 0.0, 0.38) * 0.20
	var dy: float = 0.525 / float(nr)
	var ah: float = minf(0.068, dy * 0.48)
	_drum(0.0, 0.118, 0.126, 14, RED)
	_drum(0.118, 0.158, 0.174, 14, RED)
	_box(0.0, 0.106, 0.0, 0.96, 0.092, 0.135, RED)
	_box(0.0, 0.178, 0.0, 0.245, 0.052, 0.225, WOOD)
	_box(0.0, (0.198 + 0.265 + dy * 0.5 - ah * 0.30) * 0.5, 0.0, 0.335, maxf(0.068, 0.265 + dy * 0.5 - ah * 0.30 - 0.198), 0.295, WOOD)
	for r: int in range(nr):
		var yr: float = 0.265 + float(r) * dy + dy * 0.5
		var ws: float = 0.44 + 0.46 * float(r + 1) / float(nr)
		var df: float = 0.17 + 0.22 * float(r + 1) / float(nr)
		var bh: float = maxf(0.025, minf(0.805, yr + dy) - yr)
		_box(0.0, yr, df * 0.03, ws, ah, 0.088, WOOD)
		_box(0.0, yr, df * 0.10, 0.092, ah * 1.06, df * 1.80, RED)
		_box(0.0, yr + ah * 0.44, df * 0.84, ws * 0.94, ah * 0.80, 0.072, WOOD)
		_box(0.0, yr + ah * 0.44, -df * 0.66, ws * 0.84, ah * 0.78, 0.068, WOOD)
		_box(-ws * 0.32, yr + ah * 0.18, df * 0.09, 0.068, ah * 0.88, df * 1.48, tint)
		_box(ws * 0.32, yr + ah * 0.18, df * 0.09, 0.068, ah * 0.88, df * 1.48, tint)
		_box(0.0, yr + bh * 0.5, 0.0, 0.132, bh, 0.124, WOOD)
		_box(0.0, yr + bh * 0.5, df * 0.84, 0.112, bh, 0.104, WOOD)
		_box(0.0, yr + bh * 0.5, -df * 0.66, 0.104, bh, 0.096, WOOD)
	_box(0.0, 0.838, 0.34, 0.96, 0.112, 0.128, RED)
	_box(0.0, 0.858, 0.0, 0.95, 0.116, 0.155, WOOD)
	_box(0.0, 0.838, -0.275, 0.92, 0.108, 0.122, RED)
	_box(0.0, 0.918, 0.035, 0.97, 0.048, 0.83, WOOD)
	_box(0.0, 0.966, 0.035, 0.985, 0.052, 0.88, TILE)
	_cut()
	for k: int in range(2):
		var s: float = float(k * 2 - 1)
		_rod(Vector3(s * 0.11, 0.132, 0.0), Vector3(s * (0.44 + 0.46 / float(nr)) * 0.44, 0.265 + dy * 0.5 - ah * 0.25, 0.0), 0.026, RED, 0.020, 8)
		_rod(Vector3(0.0, 0.132, s * 0.06), Vector3(0.0, 0.265 + dy * 0.5 - ah * 0.25, s * 0.155), 0.025, WOOD, 0.019, 8)
		_rod(Vector3(s * 0.145, 0.795, -0.29), Vector3(s * 0.145, 0.43 - lift * 0.12, 0.415), 0.027, WOOD, 0.014, 8)
	_rod(Vector3(0.0, 0.805, -0.31), Vector3(0.0, 0.365 - lift * 0.14, 0.455), 0.035, RED, 0.014, 8)
	for r: int in range(nr):
		var t: float = float(r + 1) / float(nr)
		_rod(Vector3(-(0.44 + 0.46 * t) * 0.45, 0.265 + (float(r) + 0.5) * dy + ah * 0.44, (0.17 + 0.22 * t) * 0.84), Vector3(-(0.44 + 0.46 * t) * 0.46 - 0.025, 0.301 + (float(r) + 0.5) * dy + ah * 0.44 + lift * 0.55, (0.17 + 0.22 * t) * 0.84 + 0.016), 0.020, WOOD, 0.012, 6)
		_rod(Vector3((0.44 + 0.46 * t) * 0.45, 0.265 + (float(r) + 0.5) * dy + ah * 0.44, (0.17 + 0.22 * t) * 0.84), Vector3((0.44 + 0.46 * t) * 0.46 + 0.025, 0.301 + (float(r) + 0.5) * dy + ah * 0.44 + lift * 0.55, (0.17 + 0.22 * t) * 0.84 + 0.016), 0.020, WOOD, 0.012, 6)
	for b: int in range(nb):
		var bx: float = 0.0 if nb == 1 else lerpf(-0.39, 0.39, float(b) / float(nb - 1))
		_box(bx, 0.785, 0.335, minf(0.088, 0.62 / float(nb)), 0.068, 0.086, CREAM)
		_box(bx, 0.785, -0.272, minf(0.081, 0.57 / float(nb)), 0.064, 0.080, CREAM)
		_rod(Vector3(bx, 0.865, 0.34), Vector3(bx, 0.922 + lift * 0.30, 0.465), 0.019, WOOD, 0.013, 6)
		_rod(Vector3(bx, 0.858, -0.275), Vector3(bx, 0.916 + lift * 0.16, -0.395), 0.018, WOOD, 0.013, 6)
	_box(0.0, 0.892, 0.035, 0.90, 0.012, 0.62, JADE)
	_cut()
	_drum(0.104, 0.122, 0.146, 14, BRASS)
	_drum(0.028, 0.044, 0.132, 12, IRON)
	_rod(Vector3(-0.475, 0.880, 0.406), Vector3(0.475, 0.880, 0.406), 0.011, BRASS, 0.011, 6)
	for b: int in range(nb):
		var bx: float = 0.0 if nb == 1 else lerpf(-0.39, 0.39, float(b) / float(nb - 1))
		_box(bx, 0.834, 0.404, minf(0.068, 0.52 / float(nb)), 0.056, 0.014, JADE)
		_rod(Vector3(bx, 0.966, 0.455), Vector3(bx, 0.966, 0.486), 0.022, TILE, 0.021, 8)
		_rod(Vector3(bx, 0.966, 0.480), Vector3(bx, 0.966, 0.492), 0.009, BRASS, 0.007, 6)
	for r: int in range(nr):
		var t: float = float(r + 1) / float(nr)
		_rod(Vector3(-(0.44 + 0.46 * t) * 0.41, 0.265 + (float(r) + 0.5) * dy + ah * 0.44, (0.17 + 0.22 * t) * 0.84 + 0.026), Vector3(-(0.44 + 0.46 * t) * 0.41, 0.265 + (float(r) + 0.5) * dy + ah * 0.44, (0.17 + 0.22 * t) * 0.84 + 0.048), 0.011, BRASS, 0.009, 6)
		_rod(Vector3((0.44 + 0.46 * t) * 0.41, 0.265 + (float(r) + 0.5) * dy + ah * 0.44, (0.17 + 0.22 * t) * 0.84 + 0.026), Vector3((0.44 + 0.46 * t) * 0.41, 0.265 + (float(r) + 0.5) * dy + ah * 0.44, (0.17 + 0.22 * t) * 0.84 + 0.048), 0.011, BRASS, 0.009, 6)
	_rod(Vector3(0.0, 0.381 - lift * 0.14, 0.43), Vector3(0.0, 0.319 - lift * 0.14, 0.43), 0.007, IRON, 0.010, 6)
	_rod(Vector3(0.0, 0.321 - lift * 0.14, 0.43), Vector3(0.0, 0.267 - lift * 0.14, 0.43), 0.022, LIGHT, 0.018, 8)
	_rod(Vector3(0.0, 0.269 - lift * 0.14, 0.43), Vector3(0.0, 0.237 - lift * 0.14, 0.43), 0.016, BRASS, 0.004, 6)
	_leaf(Vector3(-0.455, 0.795, 0.34), Vector3(-0.34, 0.265 + float(nr - 1) * dy + dy * 0.5 + ah * 0.44, 0.328), Vector3(0.0, 0.0, 0.028), BRASS)
	_leaf(Vector3(0.455, 0.795, 0.34), Vector3(0.34, 0.265 + float(nr - 1) * dy + dy * 0.5 + ah * 0.44, 0.328), Vector3(0.0, 0.0, 0.028), BRASS)

func _make_rainbow_beam() -> void:
	var bow: float = curve * 0.58
	var cy0: float = 0.50 + bow
	var pt: float = cy0 - 0.092
	var pb: float = 0.11 + bow * 0.44
	var ph: float = pt - pb
	_box(0.0, 0.985, 0.0, 0.98, 0.030, 0.44, TILE)
	_box(0.0, 0.9375, 0.0, 1.00, 0.075, 0.90, WOOD)
	_box(0.0, 0.880, 0.0, 0.996, 0.050, 0.64, tint)
	for s_i: int in 2:
		var s: float = -1.0 if s_i == 0 else 1.0
		_box(s * 0.464, 0.0375, 0.0, 0.072, 0.075, 0.86, TILE)
		_box(s * 0.468, 0.465, 0.0, 0.056, 0.790, 0.68, WOOD)
		_box(s * 0.464, 0.8325, 0.0, 0.070, 0.065, 0.80, WOOD)
	var prev: Array[Vector3] = []
	for seg: int in 17:
		var x: float = -0.475 + 0.950 * float(seg) / 16.0
		var t2: float = (x * x) / 0.225625
		var cy: float = 0.50 + bow * (1.0 - t2 * (0.68 + 0.32 * t2))
		var hh: float = 0.112 - 0.024 * t2
		var ring: Array[Vector3] = [Vector3(x, cy - hh, 0.205), Vector3(x, cy - hh + 0.026, 0.28), Vector3(x, cy + hh - 0.026, 0.28), Vector3(x, cy + hh, 0.205), Vector3(x, cy + hh, -0.205), Vector3(x, cy + hh - 0.026, -0.28), Vector3(x, cy - hh + 0.026, -0.28), Vector3(x, cy - hh, -0.205)]
		if seg == 0 or seg == 16:
			for k: int in range(1, 7): _tri(ring[0], ring[k if seg == 0 else k + 1], ring[k + 1 if seg == 0 else k], WOOD)
		if seg > 0:
			for k: int in 8: _quad(prev[k], ring[k], ring[(k + 1) % 8], prev[(k + 1) % 8], RED if k == 0 or k == 7 else WOOD)
		prev = ring
	_box(0.0, 0.5 * (0.87 + cy0 + 0.087), 0.0, 0.038, 0.87 - (cy0 + 0.087), 0.34, WOOD)
	_box(0.0, 0.5 * (pt + pb), 0.0, 0.030, ph, 0.28, WOOD)
	_drum(pb + 0.09, pt - 0.04, 0.024, 10, RED)
	_drum(pt - 0.04, pt + 0.01, 0.030, 10, WOOD)
	_drum(pb + 0.04, pb + 0.09, 0.019, 10, WOOD)
	_cut()
	for s_i: int in 2:
		var s: float = -1.0 if s_i == 0 else 1.0
		for st: int in 3:
			var bx: float = s * (0.415 - float(st) * 0.0425)
			var bt2: float = (bx * bx) / 0.225625
			var bh: float = 0.20 - float(st) * 0.065
			_box(bx, 0.50 + bow * (1.0 - bt2 * (0.68 + 0.32 * bt2)) - (0.112 - 0.024 * bt2) - bh * 0.5 + 0.015, 0.0, 0.052 - float(st) * 0.008, bh, 0.32 - float(st) * 0.04, RED if st == 1 else WOOD)
		_rod(Vector3(s * 0.445, 0.22, 0.0), Vector3(s * 0.26, 0.50 + bow * (1.0 - 0.2996 * (0.68 + 0.32 * 0.2996)) - (0.112 - 0.024 * 0.2996) + 0.015, 0.0), 0.012, WOOD, 0.009, 8)
	for b: int in bays:
		var xa: float = -0.44 + 0.88 * float(b) / float(bays)
		var xb: float = -0.44 + 0.88 * float(b + 1) / float(bays)
		var pt2: float = (xa * xa) / 0.225625
		var pcy: float = 0.50 + bow * (1.0 - pt2 * (0.68 + 0.32 * pt2))
		var phh: float = 0.112 - 0.024 * pt2
		_rod(Vector3(xa, pcy + phh - 0.015, 0.0), Vector3(0.5 * (xa + xb), 0.86, 0.0), 0.009, CREAM, 0.007, 6)
		_rod(Vector3(xb, 0.50 + bow * (1.0 - (xb * xb / 0.225625) * (0.68 + 0.32 * (xb * xb / 0.225625))) + 0.097 - 0.024 * (xb * xb / 0.225625), 0.0), Vector3(0.5 * (xa + xb), 0.86, 0.0), 0.009, CREAM, 0.007, 6)
		if b > 0 and absf(xa) >= 0.03:
			var dy: float = 0.16 + 0.04 * (1.0 - absf(xa) / 0.475)
			_box(xa, 0.5 * (pcy + phh + 0.855), 0.0, 0.022, 0.885 - pcy - phh, 0.26, WOOD)
			_rod(Vector3(xa, pcy - phh + 0.015, 0.0), Vector3(xa, pcy - phh - dy, 0.0), 0.012, RED, 0.003, 8)
			_box(xa, pcy - phh - dy * 0.42, 0.0, 0.032, 0.045, 0.34, WOOD)
	for r_i: int in rows:
		var ry: float = pb + 0.10 + (ph - 0.15) * (float(r_i) + 0.5) / float(rows)
		var sw: float = 1.0 + 0.25 * float(r_i % 2)
		for k: int in 8: _quad(Vector3(cos(float(k) * TAU / 8.0) * 0.014, ry - 0.022, sin(float(k) * TAU / 8.0) * 0.13), Vector3(cos(float(k) * TAU / 8.0) * 0.024 * sw, ry + 0.020, sin(float(k) * TAU / 8.0) * 0.26 * sw), Vector3(cos(float(k + 1) * TAU / 8.0) * 0.024 * sw, ry + 0.020, sin(float(k + 1) * TAU / 8.0) * 0.26 * sw), Vector3(cos(float(k + 1) * TAU / 8.0) * 0.014, ry - 0.022, sin(float(k + 1) * TAU / 8.0) * 0.13), CREAM if r_i % 2 == 1 else RED)
	_cut()
	for k: int in bays + 1:
		var sx: float = -0.40 + 0.80 * float(k) / float(bays)
		var st2: float = (sx * sx) / 0.225625
		var scy: float = 0.50 + bow * (1.0 - st2 * (0.68 + 0.32 * st2))
		_box(sx, scy, 0.0, 0.015, (0.112 - 0.024 * st2) * 2.12, 0.61, BRASS)
		_rod(Vector3(sx, scy, -0.33), Vector3(sx, scy, 0.33), 0.007, IRON, -1.0, 6)
	for r_i: int in rows:
		var ly: float = pb + 0.11 + (ph - 0.16) * (float(r_i) + 0.35) / float(rows)
		for p_i: int in 8: _leaf(Vector3(cos((float(p_i) + 0.5 * float(r_i % 2)) * TAU / 8.0) * 0.016, ly, sin((float(p_i) + 0.5 * float(r_i % 2)) * TAU / 8.0) * 0.18), Vector3(cos((float(p_i) + 0.5 * float(r_i % 2)) * TAU / 8.0) * 0.036, ly - 0.064, sin((float(p_i) + 0.5 * float(r_i % 2)) * TAU / 8.0) * 0.36), Vector3(-sin((float(p_i) + 0.5 * float(r_i % 2)) * TAU / 8.0) * 0.008, 0.0, cos((float(p_i) + 0.5 * float(r_i % 2)) * TAU / 8.0) * 0.08), RED if r_i % 2 == 0 else CREAM)
	for s_i: int in 2:
		var s: float = -1.0 if s_i == 0 else 1.0
		_box(s * 0.464, 0.075, 0.0, 0.068, 0.018, 0.80, BRASS)
		_box(0.0, cy0, s * 0.305, 0.048, 0.115, 0.042, BRASS)
		_box(0.0, cy0, s * 0.320, 0.034, 0.082, 0.032, JADE)
		_box(0.0, cy0, s * 0.332, 0.012, 0.032, 0.024, LIGHT)
	_drum(pb + 0.045, pb + 0.088, 0.017, 10, LIGHT)
	_rod(Vector3(0.0, pb + 0.045, 0.0), Vector3(0.0, pb, 0.0), 0.011, BRASS, 0.002, 8)
	for d_i: int in bays * 2: _rod(Vector3(-0.42 + 0.84 * (float(d_i) + 0.5) / float(bays * 2), 0.88, -0.35), Vector3(-0.42 + 0.84 * (float(d_i) + 0.5) / float(bays * 2), 0.88, 0.35), 0.006, BRASS if d_i % 2 == 0 else tint, -1.0, 6)

func _make_king_truss() -> void:
	var nb:int = clampi(bays, 1, 10)
	var nr:int = clampi(rows, 1, 8)
	var cv:float = clampf(curve, 0.0, 0.38)
	var seg:int = maxi(4, nb * 2)
	var s:float = 1.0
	var sz:float = 1.0
	_box(0.0, 0.10, 0.0, 0.99, 0.11, 0.42, WOOD)
	_box(0.0, 0.48, 0.0, 0.038, 0.78, 0.416, WOOD)
	_box(0.0, 0.21, 0.0, 0.068, 0.11, 0.44, WOOD)
	_box(0.0, 0.80, 0.0, 0.064, 0.11, 0.44, WOOD)
	_box(0.0, 0.895, 0.0, 0.074, 0.055, 0.52, IRON)
	for side:int in range(2):
		s = -1.0 if side == 0 else 1.0
		_box(s * 0.42, 0.022, 0.0, 0.15, 0.044, 0.52, IRON)
		_box(s * 0.41, 0.17, 0.0, 0.11, 0.06, 0.46, WOOD)
		for k:int in range(seg + 1):
			var st:bool = k == seg
			var u0:float = (0.46 if side == 0 else 0.041) if st else (1.0 - float(k) / float(seg) if side == 0 else float(k) / float(seg))
			var u1:float = (0.041 if side == 0 else 0.46) if st else (1.0 - float(k + 1) / float(seg) if side == 0 else float(k + 1) / float(seg))
			var ax:float = s * 0.488 * u0
			var bx:float = s * 0.488 * u1
			var ay:float = (0.86 - 0.695 * 0.46 - cv * 0.26 * sin(PI * 0.46) - 0.01 if side == 0 else 0.205) if st else (0.86 - 0.695 * u0 - cv * 0.26 * sin(PI * u0))
			var by:float = (0.205 if side == 0 else 0.86 - 0.695 * 0.46 - cv * 0.26 * sin(PI * 0.46) - 0.01) if st else (0.86 - 0.695 * u1 - cv * 0.26 * sin(PI * u1))
			var ln:float = maxf(0.001, sqrt((bx - ax) * (bx - ax) * 36.0 + (by - ay) * (by - ay) * 4.84))
			var ht:float = 0.072 if st else 0.105
			var zh:float = 0.17 if st else 0.19 - float(k % 2) * 0.002
			var ox:float = -(by - ay) * 2.2 / ln * ht / 6.0
			var oy:float = (bx - ax) * 6.0 / ln * ht / 2.2
			var dz:Vector3 = Vector3(0.0, 0.0, zh * 2.0)
			var p0:Vector3 = Vector3(clampf(ax + ox, -0.5, 0.5), clampf(ay + oy, 0.0, 1.0), zh)
			var p1:Vector3 = Vector3(clampf(ax - ox, -0.5, 0.5), clampf(ay - oy, 0.0, 1.0), zh)
			var p2:Vector3 = Vector3(clampf(bx + ox, -0.5, 0.5), clampf(by + oy, 0.0, 1.0), zh)
			var p3:Vector3 = Vector3(clampf(bx - ox, -0.5, 0.5), clampf(by - oy, 0.0, 1.0), zh)
			_quad(p1, p3, p2, p0, WOOD)
			_quad(p0 - dz, p2 - dz, p3 - dz, p1 - dz, WOOD)
			_quad(p0, p2, p2 - dz, p0 - dz, WOOD)
			_quad(p1 - dz, p3 - dz, p3, p1, WOOD)
			_quad(p0 - dz, p1 - dz, p1, p0, WOOD)
			_quad(p2, p3, p3 - dz, p2 - dz, WOOD)
	_cut()
	_box(0.0, 0.036, 0.0, 0.052, 0.018, 0.52, IRON)
	_box(0.0, 0.86 - 0.695 * 0.30 - cv * 0.26 * sin(PI * 0.30) - 0.02, 0.0, 0.295, 0.050, 0.30, WOOD)
	for side:int in range(2):
		s = -1.0 if side == 0 else 1.0
		sz = s
		_box(0.0, 0.165, sz * 0.231, 0.042, 0.26, 0.030, IRON)
		_box(0.0, 0.805, sz * 0.222, 0.088, 0.14, 0.030, IRON)
		_box(0.0, 0.062, sz * 0.215, 0.72, 0.026, 0.024, RED)
		_box(-0.42, 0.135, sz * 0.229, 0.095, 0.14, 0.036, IRON)
		_box(0.42, 0.135, sz * 0.229, 0.095, 0.14, 0.036, IRON)
		for r:int in range(nr):
			var rt:float = 0.16 + 0.72 * (float(r) + 0.5) / float(nr)
			var ry:float = 0.86 - 0.695 * rt - cv * 0.26 * sin(PI * rt)
			_box(s * 0.488 * rt, ry + 0.046, 0.0, 0.032, 0.052, 0.84, tint)
			_box(s * 0.488 * rt, ry + 0.008, 0.0, 0.024, 0.032, 0.60, RED)
		for bi:int in range(nb):
			var t0:float = 0.12 + 0.72 * float(bi) / float(nb)
			var t1:float = 0.12 + 0.72 * float(bi + 1) / float(nb)
			var yt0:float = 0.86 - 0.695 * t0 - cv * 0.26 * sin(PI * t0)
			var yt1:float = 0.86 - 0.695 * t1 - cv * 0.26 * sin(PI * t1)
			_box(s * 0.488 * t1, 0.148, 0.0, 0.024, 0.022, 0.484, IRON)
			for m:int in range(2):
				var is_d:bool = m == 1
				var px0:float = s * 0.488 * (t0 if is_d else t1)
				var px1:float = s * 0.488 * t1
				var py0:float = (yt0 if bi % 2 == 0 else 0.145) if is_d else 0.145
				var py1:float = (0.145 if bi % 2 == 0 else yt1 - 0.01) if is_d else yt1 - 0.01
				if px0 > px1:
					var tmp:float = px0
					px0 = px1
					px1 = tmp
					tmp = py0
					py0 = py1
					py1 = tmp
				var wl:float = maxf(0.001, sqrt((px1 - px0) * (px1 - px0) * 36.0 + (py1 - py0) * (py1 - py0) * 4.84))
				var wh:float = 0.050 if is_d else 0.058
				var wz:float = (0.10 if is_d else 0.13) - float(bi % 5) * 0.002 - float(side) * 0.001
				var wx:float = -(py1 - py0) * 2.2 / wl * wh / 6.0
				var wy:float = (px1 - px0) * 6.0 / wl * wh / 2.2
				var wdz:Vector3 = Vector3(0.0, 0.0, wz * 2.0)
				var q0:Vector3 = Vector3(clampf(px0 + wx, -0.5, 0.5), clampf(py0 + wy, 0.0, 1.0), wz)
				var q1:Vector3 = Vector3(clampf(px0 - wx, -0.5, 0.5), clampf(py0 - wy, 0.0, 1.0), wz)
				var q2:Vector3 = Vector3(clampf(px1 + wx, -0.5, 0.5), clampf(py1 + wy, 0.0, 1.0), wz)
				var q3:Vector3 = Vector3(clampf(px1 - wx, -0.5, 0.5), clampf(py1 - wy, 0.0, 1.0), wz)
				_quad(q1, q3, q2, q0, WOOD)
				_quad(q0 - wdz, q2 - wdz, q3 - wdz, q1 - wdz, WOOD)
				_quad(q0, q2, q2 - wdz, q0 - wdz, WOOD)
				_quad(q1 - wdz, q3 - wdz, q3, q1, WOOD)
				_quad(q0 - wdz, q1 - wdz, q1, q0, WOOD)
				_quad(q2, q3, q3 - wdz, q2 - wdz, WOOD)
	_cut()
	_drum(0.92, 0.938, 0.026, 8, BRASS)
	_drum(0.938, 0.962, 0.012, 8, JADE)
	_drum(0.962, 0.984, 0.020, 8, BRASS)
	_drum(0.984, 1.0, 0.008, 6, IRON)
	_drum(0.014, 0.030, 0.022, 8, BRASS)
	_drum(0.002, 0.014, 0.012, 6, RED)
	_box(0.0, 0.48, 0.0, 0.044, 0.038, 0.46, BRASS)
	for bt:int in range(3):
		_box(0.0, 0.10 + float(bt) * 0.075, 0.0, 0.008, 0.018, 0.58, BRASS)
		_box((float(bt) - 1.0) * 0.026, 0.825 - absf(float(bt) - 1.0) * 0.045, 0.0, 0.008, 0.018, 0.58, BRASS)
	for side:int in range(2):
		s = -1.0 if side == 0 else 1.0
		_box(s * 0.485, 0.165, 0.0, 0.018, 0.092, 0.46, BRASS)
		_box(s * 0.42, 0.105, 0.0, 0.008, 0.018, 0.58, BRASS)
		_box(s * 0.42, 0.165, 0.0, 0.008, 0.018, 0.58, BRASS)
		_rod(Vector3(-0.41, 0.088, s * 0.245), Vector3(0.41, 0.088, s * 0.245), 0.011, IRON, -1.0, 6)
		_box(s * 0.20, 0.088, 0.245, 0.032, 0.026, 0.038, BRASS)
		_box(s * 0.20, 0.088, -0.245, 0.032, 0.026, 0.038, BRASS)
		for fz:int in range(2):
			sz = -1.0 if fz == 0 else 1.0
			_leaf(Vector3(s * 0.03, 0.25, sz * 0.20), Vector3(s * 0.095, 0.31, sz * 0.20), Vector3(0.0, 0.026, 0.0), RED)
			_leaf(Vector3(s * 0.028, 0.75, sz * 0.21), Vector3(s * 0.095, 0.79, sz * 0.21), Vector3(0.0, 0.024, 0.0), BRASS)
			_leaf(Vector3(s * 0.35, 0.16, sz * 0.19), Vector3(s * 0.28, 0.22, sz * 0.19), Vector3(0.0, 0.022, 0.0), JADE)
		for bi:int in range(nb):
			var xm:float = s * 0.488 * (0.14 + 0.64 * (float(bi) + 0.5) / float(nb))
			_quad(Vector3(xm, 0.107, 0.214), Vector3(xm + 0.011, 0.126, 0.214), Vector3(xm, 0.145, 0.214), Vector3(xm - 0.011, 0.126, 0.214), JADE)
			_quad(Vector3(xm, 0.107, -0.214), Vector3(xm - 0.011, 0.126, -0.214), Vector3(xm, 0.145, -0.214), Vector3(xm + 0.011, 0.126, -0.214), JADE)

func _make_purlin_rack() -> void:
	var nb: int = clampi(bays, 1, 10)
	var nr: int = clampi(rows, 1, 8)
	var cf: float = clampf(curve, 0.0, 0.38) * 1.4
	var bh: float = minf(0.052, 0.22 / float(nr))
	var cb: Color = WOOD.lerp(tint, 0.14)
	var cp: Color = WOOD.lerp(RED, 0.32)
	var zs: Array[float] = []
	var ys: Array[float] = []
	for k: int in range(nr + 1):
		var t: float = float(k) / float(nr)
		zs.append(0.41 * (1.0 - t))
		ys.append(0.24 + 0.61 * (t - cf * t * (1.0 - t)))
	_rod(Vector3(-0.482, 0.85, 0.0), Vector3(0.482, 0.85, 0.0), 0.025, RED.darkened(0.28), -1.0, 8)
	for si: int in range(-1, 2, 2):
		_box(0.0, 0.029, float(si) * 0.41, 0.925, 0.058, 0.062, WOOD.darkened(0.22))
		for k: int in range(nr):
			_rod(Vector3(-0.482, ys[k], float(si) * zs[k]), Vector3(0.482, ys[k], float(si) * zs[k]), 0.021 if k == 0 else 0.019, cb, -1.0, 8)
		for i: int in range(nb + 1):
			var xi: float = -0.44 + 0.88 * float(i) / float(nb)
			_rod(Vector3(xi, 0.004, float(si) * 0.41), Vector3(xi, 0.232, float(si) * 0.41), 0.022, WOOD.darkened(0.14), -1.0, 6)
	for i: int in range(nb + 1):
		var xi: float = -0.44 + 0.88 * float(i) / float(nb)
		_box(xi, 0.095, 0.0, 0.030, 0.068, 0.910, cb)
		var pt: float = 0.130
		for k: int in range(1, nr):
			var bt: float = ys[k] - 0.020
			_box(xi, bt - bh * 0.5 - 0.002, 0.0, 0.026, bh - 0.004, (zs[k] + 0.036) * 2.0 - float(k % 2) * 0.004, cb)
			for si: int in range(-1, 2, 2):
				_rod(Vector3(xi, pt - 0.007 - float(i % 2) * 0.002, float(si) * zs[k]), Vector3(xi, bt - bh + 0.007 + float(i % 2) * 0.002, float(si) * zs[k]), 0.017, cp, 0.014, 6)
			pt = bt
		_rod(Vector3(xi, pt - 0.005, 0.0), Vector3(xi, 0.832, 0.0), 0.020, RED.darkened(0.28), 0.016, 6)
	_cut()
	var yt: float = 0.264 - (ys[1] - 0.24) * (0.064 * float(nr) / 0.41)
	for si: int in range(-1, 2, 2):
		var s: float = float(si)
		_rod(Vector3(-0.482, yt - 0.005, s * 0.474), Vector3(0.482, yt - 0.005, s * 0.474), 0.013, TILE, -1.0, 4)
		for i: int in range(nb + 1):
			var xi: float = -0.44 + 0.88 * float(i) / float(nb)
			_rod(Vector3(xi, ys[nr - 1] - 0.022 if nr > 1 else 0.126, s * (zs[nr - 1] * 0.78 if nr > 1 else 0.266)), Vector3(xi, 0.808, s * 0.016), 0.010, cp, -1.0, 4)
			if si > 0:
				_rod(Vector3(maxf(xi - 0.052, -0.478), 0.825, 0.0), Vector3(minf(xi + 0.052, 0.478), 0.825, 0.0), 0.014, WOOD.darkened(0.16), -1.0, 4)
			for k: int in range(nr):
				_rod(Vector3(xi, yt if k == 0 else ys[k] + 0.024, s * (0.474 if k == 0 else zs[k])), Vector3(xi, ys[k + 1] + 0.024, s * zs[k + 1]), 0.011, WOOD.lightened(0.08), -1.0, 4)
				_rod(Vector3(maxf(xi - 0.052, -0.478), ys[k] - 0.024, s * zs[k]), Vector3(minf(xi + 0.052, 0.478), ys[k] - 0.024, s * zs[k]), 0.013, WOOD.darkened(0.16), -1.0, 4)
			if i < nb:
				var u: bool = (i % 2 == 0)
				var mi: int = maxi(nr / 2, 1)
				_rod(Vector3(xi, (0.24 if u else ys[mi]) - 0.020, s * (0.395 if u else zs[mi])), Vector3(-0.44 + 0.88 * float(i + 1) / float(nb), (ys[mi] if u else 0.24) - 0.020, s * (zs[mi] if u else 0.395)), 0.0048, IRON, -1.0, 4)
	_cut()
	_box(0.0, 0.876, 0.0, 0.098, 0.020, 0.048, CREAM)
	_box(0.0, 0.886, 0.0, 0.068, 0.016, 0.054, RED)
	_drum(0.870, 0.898, 0.025, 10, JADE)
	_drum(0.898, 0.926, 0.016, 10, BRASS)
	_drum(0.926, 0.956, 0.007, 10, BRASS)
	for ei: int in range(-1, 2, 2):
		_rod(Vector3(float(ei) * 0.477, 0.85, 0.0), Vector3(float(ei) * 0.495, 0.85, 0.0), 0.028, BRASS, -1.0, 6)
		for si: int in range(-1, 2, 2):
			for k: int in range(nr):
				_rod(Vector3(float(ei) * 0.477, ys[k], float(si) * zs[k]), Vector3(float(ei) * (0.491 + float(k % 2) * 0.004), ys[k], float(si) * zs[k]), 0.024 if k == 0 else 0.022, BRASS, -1.0, 6)
	for si: int in range(-1, 2, 2):
		var s: float = float(si)
		for i: int in range(nb + 1):
			var xi: float = -0.44 + 0.88 * float(i) / float(nb)
			_tri(Vector3(xi + 0.005, 0.126, s * 0.394), Vector3(xi + 0.005, 0.126, s * 0.312), Vector3(xi + 0.005, 0.218, s * 0.394), cp)
			_tri(Vector3(xi - 0.005, 0.126, s * 0.394), Vector3(xi - 0.005, 0.218, s * 0.394), Vector3(xi - 0.005, 0.126, s * 0.312), cp)
			_quad(Vector3(xi + 0.005, 0.126, s * 0.312), Vector3(xi - 0.005, 0.126, s * 0.312), Vector3(xi - 0.005, 0.218, s * 0.394), Vector3(xi + 0.005, 0.218, s * 0.394), cp.darkened(0.15))
			_rod(Vector3(xi, 0.094, s * 0.454), Vector3(xi, 0.094, s * 0.466), 0.015, BRASS, -1.0, 4)

func _make_cantilever() -> void:
	var nb: int = maxi(1, bays)
	var span: float = 0.84 / float(nb)
	var sep: float = minf(0.022, span * 0.16)
	var r_st: float = minf(0.014, sep * 0.62)
	var rise: float = curve * 0.24
	var yp: float = 0.80 + rise * 0.781
	var zm: float = -0.035 - curve * 0.095625
	var ym: float = 0.47 + rise * 0.40 + curve * 0.2125
	var zt: float = 0.175 - curve * 0.065637
	var yt: float = 0.6548 + rise * 0.624 + curve * 0.14586
	_box(0.0, 0.80, -0.43, 0.94, 0.08, 0.06, WOOD)
	_box(0.0, 0.14, -0.43, 0.94, 0.075, 0.06, WOOD)
	_rod(Vector3(-0.47, yp + 0.028, 0.34), Vector3(0.47, yp + 0.028, 0.34), 0.026, RED, -1.0, 8)
	for i: int in bays + 1:
		var bx: float = -0.42 + float(i) * span
		_box(bx, 0.47, -0.43, minf(0.026, span * 0.34), 0.86, 0.062, WOOD)
		_box(bx, 0.035, -0.43, minf(0.038, span * 0.46), 0.07, 0.076, IRON)
		_box(bx, yp + 0.008, 0.34, minf(0.068, span * 0.72), 0.036, 0.072, WOOD)
		_rod(Vector3(bx, 0.80, -0.42), Vector3(bx, 0.80 + rise * 0.111, -0.133), 0.019, tint, -1.0, 5)
		_rod(Vector3(bx, 0.80 + rise * 0.111, -0.133), Vector3(bx, 0.80 + rise * 0.444, 0.153), 0.019, tint, -1.0, 5)
		_rod(Vector3(bx, 0.80 + rise * 0.444, 0.153), Vector3(bx, 0.80 + rise, 0.44), 0.019, tint, -1.0, 5)
		for k: int in 4:
			var u0: float = float(k) * 0.25
			var u1: float = u0 + 0.25
			var b0: float = curve * u0 * (1.0 - u0)
			var b1: float = curve * u1 * (1.0 - u1)
			_rod(Vector3(bx - sep, lerpf(0.14, 0.80 + rise * 0.80, u0) + b0 * 0.85, lerpf(-0.41, 0.34, u0) - b0 * 0.3825), Vector3(bx - sep, lerpf(0.14, 0.80 + rise * 0.80, u1) + b1 * 0.85, lerpf(-0.41, 0.34, u1) - b1 * 0.3825), r_st, WOOD.darkened(0.08), -1.0, 5)
			_rod(Vector3(bx + sep, lerpf(0.14, 0.80 + rise * 0.80, u0) + b0 * 0.85, lerpf(-0.41, 0.34, u0) - b0 * 0.3825), Vector3(bx + sep, lerpf(0.14, 0.80 + rise * 0.80, u1) + b1 * 0.85, lerpf(-0.41, 0.34, u1) - b1 * 0.3825), r_st, WOOD.darkened(0.08), -1.0, 5)
	_cut()
	_rod(Vector3(-0.45, yt, zt), Vector3(0.45, yt, zt), 0.011, WOOD.darkened(0.14), -1.0, 5)
	for i: int in bays + 1:
		var bx: float = -0.42 + float(i) * span
		_rod(Vector3(bx - sep, ym, zm), Vector3(bx + sep, ym, zm), 0.009, IRON, -1.0, 4)
		_rod(Vector3(bx, 0.848, -0.43), Vector3(bx, 0.85 + rise * 0.25, 0.0), 0.011, WOOD.darkened(0.16), -1.0, 4)
		_rod(Vector3(bx, 0.85 + rise * 0.25, 0.0), Vector3(bx, 0.848 + rise, 0.44), 0.011, WOOD.darkened(0.16), -1.0, 4)
		for r: int in rows:
			var ur: float = float(r + 1) / float(rows + 1)
			var br: float = curve * ur * (1.0 - ur)
			var zr: float = lerpf(-0.41, 0.34, ur) - br * 0.3825
			var yr: float = lerpf(0.14, 0.80 + rise * 0.80, ur) + br * 0.85
			var ayr: float = 0.80 + rise * pow(clampf((zr + 0.42) / 0.86, 0.0, 1.0), 2.0)
			if i == 0: _rod(Vector3(-0.46, ayr + 0.028, zr), Vector3(0.46, ayr + 0.028, zr), 0.013, tint, -1.0, 5)
			_rod(Vector3(bx - sep, yr, zr), Vector3(bx - sep, ayr + 0.026, zr), minf(0.0085, r_st * 0.72), WOOD.lightened(0.08), -1.0, 4)
			_rod(Vector3(bx + sep, yr, zr), Vector3(bx + sep, ayr + 0.026, zr), minf(0.0085, r_st * 0.72), WOOD.lightened(0.08), -1.0, 4)
		if i < bays:
			_rod(Vector3(bx + sep, ym, zm), Vector3(bx + span - sep, ym, zm), 0.007, IRON.lightened(0.06), -1.0, 4)
			_rod(Vector3(bx + sep, yt, zt), Vector3(bx + span * 0.28, yp + 0.022, 0.34), 0.009, RED.darkened(0.18), -1.0, 4)
			_rod(Vector3(bx + span - sep, yt, zt), Vector3(bx + span * 0.72, yp + 0.022, 0.34), 0.009, RED.darkened(0.18), -1.0, 4)
			_tri(Vector3(bx + sep, yp + 0.012, 0.34), Vector3(bx + sep, yt, zt), Vector3(bx + span * 0.28, yp + 0.012, 0.34), CREAM)
			_tri(Vector3(bx + span - sep, yp + 0.012, 0.34), Vector3(bx + span * 0.72, yp + 0.012, 0.34), Vector3(bx + span - sep, yt, zt), CREAM)
	_cut()
	_box(0.0, 0.862 + rise, 0.422, 0.94, 0.018, 0.046, TILE)
	_box(0.0, 0.848 + rise, 0.432, 0.94, 0.010, 0.024, CREAM)
	_rod(Vector3(-0.47, yp + 0.028, 0.34), Vector3(-0.492, yp + 0.028, 0.34), 0.029, BRASS, 0.016, 6)
	_rod(Vector3(0.47, yp + 0.028, 0.34), Vector3(0.492, yp + 0.028, 0.34), 0.029, BRASS, 0.016, 6)
	for i: int in bays + 1:
		var bx: float = -0.42 + float(i) * span
		_box(bx, yp + 0.008, 0.34, minf(0.074, span * 0.78), 0.016, 0.078, IRON)
		_rod(Vector3(bx, 0.796 + rise, 0.425), Vector3(bx, 0.806 + rise, 0.458), 0.022, BRASS, 0.015, 5)
		_rod(Vector3(bx, yp - 0.008, 0.34), Vector3(bx, yp - 0.056, 0.34), 0.014, BRASS, 0.005, 5)
		_rod(Vector3(bx, yp + 0.008, 0.372), Vector3(bx, yp + 0.008, 0.386), 0.013, JADE, 0.009, 6)
		_rod(Vector3(bx - sep - 0.008, 0.14, -0.398), Vector3(bx + sep + 0.008, 0.14, -0.398), 0.007, BRASS, -1.0, 4)
		if i < bays: _rod(Vector3(bx + span * 0.5 - 0.016, ym, zm), Vector3(bx + span * 0.5 + 0.016, ym, zm), 0.012, BRASS, -1.0, 4)

func _make_ceiling_grid() -> void:
	var nx: int = clampi(bays, 1, 10)
	var nz: int = clampi(rows, 1, 8)
	var cv: float = clampf(curve, 0.0, 0.38)
	var dk: Color = WOOD.darkened(0.32)
	var wd: Color = WOOD.lerp(tint, 0.22)
	var rd: Color = RED.darkened(0.18)
	var jd: Color = JADE.lerp(CREAM, 0.26)
	var cr: Color = CREAM.lerp(tint, 0.14)
	var sg: Array[float] = _sg
	var dx: float = 0.92 / float(nx)
	var dz: float = 0.92 / float(nz)
	var bw: float = clampf(minf(dx, dz) * 0.16, 0.018, 0.052)
	var zr: float = clampf(minf(dx, dz), 0.22, 0.29)
	var yd: float = 0.72 + cv * 0.22
	var ko: float = zr * 0.414
	for s: float in sg:
		_box(0.0, 0.24, s * 0.48, 1.0, 0.48, 0.04, dk)
		_box(s * 0.48, 0.24, 0.0, 0.04, 0.476, 0.916, dk)
		_box(0.0, 0.56, s * 0.468, 0.976, 0.20, 0.048, wd)
		_box(s * 0.468, 0.56, 0.0, 0.048, 0.196, 0.888, wd)
		_box(0.0, (0.42 + yd) * 0.5, s * zr, zr * 2.0 + 0.036, yd - 0.42, 0.036, dk)
		_box(s * zr, (0.42 + yd) * 0.5, 0.0, 0.036, yd - 0.424, zr * 2.0 - 0.036, dk)
	for i: int in range(1, nx):
		_box(-0.46 + float(i) * dx, 0.224, 0.0, bw, 0.440, 0.916, dk)
	for j: int in range(1, nz):
		_box(0.0, 0.224, -0.46 + float(j) * dz, 0.916, 0.436, bw, dk)
	for i: int in range(nx):
		for j: int in range(nz):
			var cx: float = -0.46 + (float(i) + 0.5) * dx
			var cz: float = -0.46 + (float(j) + 0.5) * dz
			var cy: float = 0.52 + clampf(1.0 - (cx * cx + cz * cz) * 3.0, 0.0, 1.0) * cv * 0.40
			var hx: float = dx * 0.5
			var hz: float = dz * 0.5
			var bt: Array[Vector3] = [Vector3(cx - hx, 0.36, cz - hz), Vector3(cx + hx, 0.36, cz - hz), Vector3(cx + hx, 0.36, cz + hz), Vector3(cx - hx, 0.36, cz + hz)]
			var tp: Array[Vector3] = [Vector3(cx - hx * 0.68, cy, cz - hz * 0.68), Vector3(cx + hx * 0.68, cy, cz - hz * 0.68), Vector3(cx + hx * 0.68, cy, cz + hz * 0.68), Vector3(cx - hx * 0.68, cy, cz + hz * 0.68)]
			for m: int in range(4):
				_quad(bt[m], bt[(m + 1) % 4], tp[(m + 1) % 4], tp[m], rd)
			if absf(cx) >= zr * 0.72 or absf(cz) >= zr * 0.72:
				var t_off: float = float((i * 3 + j) % 4) * 0.0012
				_box(cx, cy + 0.024, cz, dx * 0.96, 0.048 - t_off, dz * 0.96, cr if (i + j) % 2 == 0 else jd)
	if nx == 1 and nz == 1:
		for s: float in sg:
			_quad(Vector3(s * 0.46, 0.52, s * 0.46), Vector3(-s * 0.46, 0.52, s * 0.46), Vector3(-s * zr, 0.54 + cv * 0.40, s * zr), Vector3(s * zr, 0.54 + cv * 0.40, s * zr), jd)
			_quad(Vector3(s * 0.46, 0.52, -s * 0.46), Vector3(s * 0.46, 0.52, s * 0.46), Vector3(s * zr, 0.54 + cv * 0.40, s * zr), Vector3(s * zr, 0.54 + cv * 0.40, -s * zr), jd)
	_drum(0.812, 0.863, zr * 0.78, 16, LIGHT)
	_drum(0.867, 0.928, zr * 0.86, 16, BRASS)
	_drum(0.932, 1.0, zr * 0.96, 16, TILE)
	_cut()
	for s: float in sg:
		_box(0.0, 0.686, s * 0.468, 0.984, 0.05, 0.056, TILE)
		_box(s * 0.468, 0.686, 0.0, 0.056, 0.046, 0.872, TILE)
	for i: int in range(nx):
		for j: int in range(nz):
			var x0: float = -0.46 + float(i) * dx + (bw * 0.5 if i > 0 else 0.0)
			var x1: float = -0.46 + float(i + 1) * dx - (bw * 0.5 if i < nx - 1 else 0.0)
			var z0: float = -0.46 + float(j) * dz + (bw * 0.5 if j > 0 else 0.0)
			var z1: float = -0.46 + float(j + 1) * dz - (bw * 0.5 if j < nz - 1 else 0.0)
			var mx: float = (x0 + x1) * 0.5
			var mz: float = (z0 + z1) * 0.5
			var ym: float = 0.28 + clampf(1.0 - (mx * mx + mz * mz) * 3.0, 0.0, 1.0) * cv * 0.24
			var md: Array[Vector3] = [Vector3(x0, ym, z0), Vector3(x1, ym, z0), Vector3(x1, ym, z1), Vector3(x0, ym, z1)]
			for m: int in range(4):
				_rod(md[m], md[(m + 1) % 4], 0.012, wd, -1.0, 4)
				_tri(md[m], md[m].lerp(md[(m + 1) % 4], 0.30), md[m].lerp(md[(m + 3) % 4], 0.30), rd)
	var oc: Array[Vector3] = [Vector3(zr, yd, -ko), Vector3(zr, yd, ko), Vector3(ko, yd, zr), Vector3(-ko, yd, zr), Vector3(-zr, yd, ko), Vector3(-zr, yd, -ko), Vector3(-ko, yd, -zr), Vector3(ko, yd, -zr)]
	for m: int in range(8):
		var a0: float = (float(m) - 0.5) * TAU / 8.0
		var a1: float = (float(m) + 0.5) * TAU / 8.0
		var p0: Vector3 = Vector3(cos(a0) * zr * 0.84, 0.87, sin(a0) * zr * 0.84)
		var p1: Vector3 = Vector3(cos(a1) * zr * 0.84, 0.87, sin(a1) * zr * 0.84)
		_rod(oc[m], oc[(m + 1) % 8], 0.019 - float(m % 4) * 0.0012, rd if m % 2 == 1 else wd, -1.0, 6)
		_quad(oc[m], oc[(m + 1) % 8], p1, p0, jd if m % 2 == 0 else cr)
		_rod(oc[m], p0, 0.014, wd, -1.0, 6)
	for sx: float in sg:
		for sz: float in sg:
			var c1: Vector3 = Vector3(sx * (ko if sx * sz > 0.0 else zr), yd, sz * (zr if sx * sz > 0.0 else ko))
			var c2: Vector3 = Vector3(sx * (zr if sx * sz > 0.0 else ko), yd, sz * (ko if sx * sz > 0.0 else zr))
			_tri(Vector3(sx * zr, yd, sz * zr), c1, c2, dk)
			_rod(Vector3(sx * zr, 0.65, sz * zr), Vector3(sx * 0.46, 0.62, sz * 0.46), 0.018, dk, -1.0, 6)
	_cut()
	for i: int in range(nx + 1):
		for j: int in range(nz + 1):
			var px: float = -0.48 if i == 0 else (0.48 if i == nx else -0.46 + float(i) * dx)
			var pz: float = -0.48 if j == 0 else (0.48 if j == nz else -0.46 + float(j) * dz)
			var r_off: float = float((i + j) % 4) * 0.0012
			_rod(Vector3(px, 0.005 + r_off, pz), Vector3(px, 0.054 + r_off, pz), 0.020, BRASS, 0.011, 6)
			if i > 0 and i < nx and j > 0 and j < nz:
				for m: int in range(4):
					var aa: float = float(m) * TAU / 4.0
					_leaf(Vector3(px, 0.008, pz), Vector3(px + cos(aa) * 0.032, 0.008, pz + sin(aa) * 0.032), Vector3(-sin(aa) * 0.010, 0.002, cos(aa) * 0.010), BRASS)
	for sx: float in sg:
		for sz: float in sg:
			_rod(Vector3(sx * 0.488, 0.004, sz * 0.488), Vector3(sx * 0.488, 0.68, sz * 0.488), 0.012, IRON, -1.0, 6)
			_leaf(Vector3(sx * 0.465, 0.012, sz * 0.465), Vector3(sx * 0.39, 0.012, sz * 0.39), Vector3(-sz * 0.014, 0.0, sx * 0.014), BRASS)
	for m: int in range(8):
		var a: float = float(m) * TAU / 8.0
		_leaf(Vector3(cos(a) * zr * 0.34, 0.790, sin(a) * zr * 0.34), Vector3(cos(a) * zr * 0.74, 0.806, sin(a) * zr * 0.74), Vector3(-sin(a) * 0.030, 0.0, cos(a) * 0.030), BRASS)
		_rod(Vector3(cos(a) * 0.032, 0.795, sin(a) * 0.032), Vector3(cos(a) * zr * 0.84, 0.805, sin(a) * zr * 0.84), 0.008, IRON, -1.0, 4)
	_drum(0.732, 0.808, 0.046, 12, BRASS)
	_drum(0.662, 0.728, 0.024, 12, rd)
	_drum(0.620, 0.658, 0.014, 10, BRASS)

func _make_floor_joist() -> void:
	var nb: int = maxi(bays, 1)
	var nr: int = maxi(rows, 1)
	var na: int = maxi(nb, 4)
	var bw: float = 0.90 / float(nb)
	var rd: float = 0.50 / float(nr)
	var arch: float = clampf(curve, 0.0, 0.38) * 0.50
	var tw: float = minf(bw * 0.24, 0.046)
	var pd: float = minf(rd * 0.30, 0.048)
	_box(-0.455, 0.441, 0.0, 0.072, 0.878, 0.86, WOOD)
	_box(0.455, 0.441, 0.0, 0.072, 0.878, 0.86, WOOD)
	_box(0.0, 0.58, 0.29, 0.96, 0.30, 0.10, WOOD)
	_box(0.0, 0.58, -0.35, 0.96, 0.30, 0.10, WOOD)
	_box(0.0, 0.925, 0.445, 0.985, 0.13, 0.085, tint)
	_box(0.0, 0.925, -0.445, 0.985, 0.13, 0.085, tint)
	_box(0.0, 0.72, 0.43, 0.94, 0.18, 0.026, RED)
	for i: int in range(na):
		var x0: float = -0.45 + float(i) * (0.90 / float(na))
		var y0: float = arch * (1.0 - (x0 / 0.45) * (x0 / 0.45)) + 0.024
		var y1: float = arch * (1.0 - ((x0 + 0.90 / float(na)) / 0.45) * ((x0 + 0.90 / float(na)) / 0.45)) + 0.024
		var web_d: float = 0.085 - float(i % 6) * 0.0012
		var wy_off: float = 0.002 + float(i % 6) * 0.0008
		_box(x0 + 0.45 / float(na), 0.23 + (y0 + y1) * 0.25 - wy_off * 0.5, 0.29, 0.90 / float(na) + 0.006, 0.46 - (y0 + y1) * 0.5 - wy_off, web_d, WOOD)
		_box(x0 + 0.45 / float(na), 0.23 + (y0 + y1) * 0.25 - wy_off * 0.5, -0.35, 0.90 / float(na) + 0.006, 0.46 - (y0 + y1) * 0.5 - wy_off, web_d, WOOD)
		_rod(Vector3(x0, y0, 0.29), Vector3(x0 + 0.90 / float(na), y1, 0.29), 0.022, RED, -1.0, 8)
		_rod(Vector3(x0, y0, -0.35), Vector3(x0 + 0.90 / float(na), y1, -0.35), 0.022, RED, -1.0, 8)
	for i: int in range(nb + 1):
		var xi: float = -0.45 + float(i) * bw
		var jy_off: float = float(i % 6) * 0.0012
		_box(xi, 0.72, 0.0, tw, 0.276 - jy_off, 0.94 - float(i % 6) * 0.0012, WOOD)
		_box(xi, 0.52, 0.39, tw * 0.88, 0.24 - jy_off, 0.156 - float(i % 6) * 0.0012, WOOD)
	for j: int in range(nr):
		var zj: float = -0.28 + (float(j) + 0.5) * rd
		var rj_off: float = float(j % 4) * 0.0012
		_box(0.0, 0.78, zj, 0.92 - rj_off, 0.22 - rj_off, pd, WOOD)
		_box(0.0, 0.928, zj, 0.98 - rj_off, 0.116 - rj_off, pd * 0.85, tint)
	_cut()
	_rod(Vector3(-0.486, 0.47, 0.365), Vector3(0.486, 0.47, 0.365), 0.010, IRON, -1.0, 8)
	_rod(Vector3(-0.486, 0.47, -0.285), Vector3(0.486, 0.47, -0.285), 0.010, IRON, -1.0, 8)
	for k: int in range(2):
		var s: float = -1.0 if k == 0 else 1.0
		_box(s * 0.455, 0.03, 0.0, 0.084, 0.06, 0.88, IRON)
		_rod(Vector3(s * 0.482, 0.47, 0.365), Vector3(s * 0.496, 0.47, 0.365), 0.020, IRON, -1.0, 8)
		_rod(Vector3(s * 0.482, 0.47, -0.285), Vector3(s * 0.496, 0.47, -0.285), 0.020, IRON, -1.0, 8)
		_rod(Vector3(s * 0.425, 0.14, 0.29), Vector3(s * 0.34, 0.45, 0.29), 0.011, IRON, -1.0, 6)
		_rod(Vector3(s * 0.425, 0.14, -0.35), Vector3(s * 0.34, 0.45, -0.35), 0.011, IRON, -1.0, 6)
	for i: int in range(nb + 1):
		var xi: float = -0.45 + float(i) * bw
		var ip_off: float = float(i % 6) * 0.0014
		_box(xi, 0.58, 0.342 + float(i % 6) * 0.0008, tw + 0.042, 0.236 - ip_off, 0.018, IRON)
		_box(xi, 0.58, -0.402 - float(i % 6) * 0.0008, tw + 0.042, 0.236 - ip_off, 0.018, IRON)
	for i: int in range(nb):
		var ax: float = -0.45 + float(i) * bw + tw * 0.45
		var bx: float = ax + bw - tw * 0.90
		for j: int in range(nr):
			var zg: float = -0.28 + (float(j) + 0.06) * rd
			_rod(Vector3(ax, 0.60, zg), Vector3(bx, 0.84, zg), 0.007, IRON, -1.0, 6)
			_rod(Vector3(ax, 0.84, zg + 0.0025), Vector3(bx, 0.60, zg + 0.0025), 0.007, IRON, -1.0, 6)
	_cut()
	_box(0.0, 0.845, 0.456, 0.985, 0.032, 0.026, CREAM)
	_box(0.0, 0.985, 0.488, 0.99, 0.020, 0.016, BRASS)
	for i: int in range(nb + 1):
		var xi: float = -0.45 + float(i) * bw
		_leaf(Vector3(xi, 0.44, 0.34), Vector3(xi, 0.62, 0.46), Vector3(0.016, 0.0, 0.0), JADE)
		var sz_off: float = float(i % 6) * 0.0008
		_rod(Vector3(xi, 0.77, 0.462 + sz_off), Vector3(xi, 0.77, 0.486 - sz_off), 0.015, BRASS, -1.0, 8)
		_rod(Vector3(xi, 0.52, 0.462 + sz_off), Vector3(xi, 0.52, 0.484 - sz_off), 0.012, BRASS, -1.0, 6)
	for i: int in range(nb):
		var xm: float = -0.45 + (float(i) + 0.5) * bw
		_rod(Vector3(xm - 0.026, 0.47, 0.365), Vector3(xm + 0.026, 0.47, 0.365), 0.017, BRASS, -1.0, 8)
		var jz: float = 0.444 + float(i % 5) * 0.0008
		_rod(Vector3(xm - bw * 0.5 + tw * 0.45, 0.64, jz), Vector3(xm, 0.77, jz), 0.006, JADE, -1.0, 6)
		_rod(Vector3(xm + bw * 0.5 - tw * 0.45, 0.64, jz + 0.0012), Vector3(xm, 0.77, jz + 0.0012), 0.006, JADE, -1.0, 6)
		var qz: float = 0.453 + float(i % 5) * 0.0008
		_quad(Vector3(xm, 0.755, qz), Vector3(xm - minf(bw * 0.14, 0.028), 0.71, qz), Vector3(xm, 0.665, qz), Vector3(xm + minf(bw * 0.14, 0.028), 0.71, qz), BRASS)

func _make_carved_beam() -> void:
	var nb: int = maxi(1, bays)
	var nr: int = maxi(1, rows)
	var arch: float = clampf(curve, 0.0, 0.38) * 0.56
	var bw: float = 0.82 / float(nb)
	var pw: float = minf(0.020, bw * 0.16)
	var sw: float = 0.82 / float(nb * 2)
	_box(0.0, 0.965, 0.0, 1.0, 0.07, 0.94, TILE)
	_box(0.0, 0.915, 0.0, 0.94, 0.036, 0.80, WOOD)
	_box(0.0, 0.865, 0.0, 0.90, 0.06, 0.76, WOOD)
	_box(0.0, 0.785, 0.0, 0.84, 0.14, 0.62, RED)
	_box(0.0, 0.695, 0.0, 0.90, 0.06, 0.76, WOOD)
	for s: int in range(2):
		var sx: float = -1.0 if s == 0 else 1.0
		_box(sx * 0.445, 0.79, 0.0, 0.088, 0.30 - float(s) * 0.002, 0.84, WOOD)
		_box(sx * 0.484, 0.79, 0.0, 0.032, 0.21, 0.56, RED)
		_box(sx * 0.445, 0.38, 0.0, 0.066, 0.58, 0.68, WOOD)
		_box(sx * 0.445, 0.045, 0.0, 0.086, 0.09, 0.80, IRON)
	for k: int in range(nb * 2):
		var x0: float = -0.41 + float(k) * sw
		var x1: float = x0 + sw
		var y0: float = 0.25 + arch * (1.0 - (x0 / 0.41) * (x0 / 0.41))
		var y1: float = 0.25 + arch * (1.0 - (x1 / 0.41) * (x1 / 0.41))
		_quad(Vector3(x0, y0 - 0.022, 0.18), Vector3(x1, y1 - 0.022, 0.18), Vector3(x1, y1 + 0.022, 0.18), Vector3(x0, y0 + 0.022, 0.18), WOOD)
		_quad(Vector3(x1, y1 - 0.022, -0.18), Vector3(x0, y0 - 0.022, -0.18), Vector3(x0, y0 + 0.022, -0.18), Vector3(x1, y1 + 0.022, -0.18), WOOD)
		_quad(Vector3(x0, y0 - 0.022, -0.18), Vector3(x1, y1 - 0.022, -0.18), Vector3(x1, y1 - 0.022, 0.18), Vector3(x0, y0 - 0.022, 0.18), tint)
		_quad(Vector3(x0, y0 + 0.022, 0.18), Vector3(x1, y1 + 0.022, 0.18), Vector3(x1, y1 + 0.022, -0.18), Vector3(x0, y0 + 0.022, -0.18), WOOD)
	for i: int in range(nb + 1):
		var px: float = -0.41 + float(i) * bw
		var py: float = 0.25 + arch * (1.0 - (px / 0.41) * (px / 0.41))
		var top_y: float = 0.68 - float(i % 6) * 0.0012
		_box(px, (py + top_y) * 0.5, 0.0, pw, top_y - py, 0.354 - float(i % 6) * 0.0012, WOOD)
	_cut()
	var brk: float = minf(0.08, bw * 0.42)
	for s: int in range(2):
		var sx: float = -1.0 if s == 0 else 1.0
		_box(sx * 0.402, 0.787, 0.0, 0.018, 0.296, 0.86, IRON)
		_box(sx * 0.480, 0.792, 0.0, 0.014, 0.236, 0.62, BRASS)
		_box(sx * 0.445, 0.382, 0.0, 0.044, 0.416, 0.72, RED)
		_box(sx * 0.445, 0.115, 0.0, 0.078, 0.06, 0.74, WOOD)
		_rod(Vector3(sx * 0.415, 0.36, 0.0), Vector3(sx * (0.415 - brk * 0.58), 0.58, 0.0), 0.014, WOOD, 0.011, 6)
		_rod(Vector3(sx * (0.415 - brk * 0.58), 0.58, 0.0), Vector3(sx * (0.415 - brk), 0.67, 0.0), 0.011, tint, 0.009, 6)
	for i: int in range(1, nb):
		var ix: float = -0.41 + float(i) * bw
		var iy: float = 0.25 + arch * (1.0 - (ix / 0.41) * (ix / 0.41))
		_box(ix, 0.785, 0.0, 0.013, 0.28 - float(i % 6) * 0.0014, 0.80 - float(i % 6) * 0.0014, IRON)
		_box(ix, iy - 0.055, 0.0, pw * 0.85, 0.09, 0.30, RED)
	for b: int in range(nb):
		var bx0: float = -0.41 + float(b) * bw + pw * 0.42
		var bx1: float = -0.41 + float(b + 1) * bw - pw * 0.42
		var bm: float = (bx0 + bx1) * 0.5
		var yb0: float = 0.25 + arch * (1.0 - (bx0 / 0.41) * (bx0 / 0.41))
		var yb1: float = 0.25 + arch * (1.0 - (bx1 / 0.41) * (bx1 / 0.41))
		var ybm: float = 0.25 + arch * (1.0 - (bm / 0.41) * (bm / 0.41))
		for r: int in range(nr):
			var t1: float = float(r + 1) / float(nr + 1)
			var t2: float = float(r + 2) / float(nr + 1)
			var tz: float = float((b + r) % 5) * 0.0012
			_rod(Vector3(bx0, lerpf(yb0, 0.665, t1), tz), Vector3(bm, lerpf(ybm, 0.665, t1), tz), 0.012, tint, -1.0, 5)
			_rod(Vector3(bm, lerpf(ybm, 0.665, t1), tz), Vector3(bx1, lerpf(yb1, 0.665, t1), tz), 0.012, tint, -1.0, 5)
			if r == 0 or r == nr - 1:
				var lc: Color = JADE if r == nr - 1 else WOOD
				_rod(Vector3(bx0, lerpf(yb0, 0.665, t2), 0.0), Vector3(bm, lerpf(ybm, 0.665, t1), 0.0), 0.008, lc, -1.0, 5)
				_rod(Vector3(bm, lerpf(ybm, 0.665, t1), 0.0), Vector3(bx1, lerpf(yb1, 0.665, t2), 0.0), 0.008, lc, -1.0, 5)
	_cut()
	for d: int in range(nb * 2 + 1):
		_box(-0.46 + float(d) * (0.92 / float(nb * 2)), 0.915, 0.0, 0.015, 0.032 - float(d % 11) * 0.0008, 0.87 - float(d % 11) * 0.0008, CREAM)
	for b: int in range(nb):
		var xm: float = -0.41 + (float(b) + 0.5) * bw
		_box(xm, 0.785, 0.0, bw * 0.64, 0.09 - float(b % 5) * 0.0014, 0.66 - float(b % 5) * 0.0014, JADE)
		for f: int in range(2):
			var fz: float = -0.34 if f == 0 else 0.34
			_rod(Vector3(xm - bw * 0.34, 0.745, fz), Vector3(xm, 0.835, fz), 0.007, BRASS, -1.0, 5)
			_rod(Vector3(xm, 0.835, fz), Vector3(xm + bw * 0.34, 0.745, fz), 0.007, BRASS, -1.0, 5)
	_box(0.0, 0.785, 0.0, 0.036, 0.141, 0.73, BRASS)
	_box(0.0, 0.785, 0.0, 0.025, 0.101, 0.77, JADE)
	_box(0.0, 0.785, 0.0, 0.012, 0.046, 0.81, LIGHT)
	for f: int in range(2):
		var fz: float = -0.37 if f == 0 else 0.37
		for p: int in range(2):
			var sg: float = -1.0 if p == 0 else 1.0
			_leaf(Vector3(0.0, 0.785, fz + sg * 0.0006), Vector3(sg * 0.048, 0.785, fz + sg * 0.0006), Vector3(0.0, 0.042, 0.0), BRASS)
			_leaf(Vector3(0.0, 0.785, fz * 1.004 + sg * 0.0006), Vector3(0.0, 0.785 + sg * 0.105, fz * 1.004 + sg * 0.0006), Vector3(0.013, 0.0, 0.0), CREAM)
		for s: int in range(2):
			var sx: float = -1.0 if s == 0 else 1.0
			_rod(Vector3(sx * 0.445, 0.65, fz * 1.15), Vector3(sx * 0.482, 0.80, fz * 1.15), 0.009, BRASS, 0.006, 5)
			_leaf(Vector3(sx * 0.445, 0.56, fz * 0.99 + sx * 0.0006), Vector3(sx * 0.418, 0.30, fz * 0.99 + sx * 0.0006), Vector3(sx * 0.016, 0.022, 0.0), CREAM)
	for s: int in range(2):
		var sx: float = -1.0 if s == 0 else 1.0
		_box(sx * 0.402, 0.73, 0.0, 0.008, 0.032, 0.88, BRASS)
		_box(sx * 0.402, 0.84, 0.0, 0.008, 0.032, 0.88, BRASS)
	var yc: float = 0.25 + arch
	_drum(yc - 0.032, yc + 0.012, 0.011, 8, BRASS)
	_drum(yc - 0.088, yc - 0.030, 0.017, 8, JADE)
	_drum(yc - 0.122, yc - 0.086, 0.010, 8, BRASS)
	_drum(yc - 0.142, yc - 0.120, 0.005, 6, LIGHT)
