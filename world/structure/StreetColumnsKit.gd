@tool
extends "res://world/structure/StreetWorkshop.gd"

func _construct(kind: String) -> void:
	match kind:
		"RoundColumn": _make_round_column()
		"StonePedestal": _make_stone_pedestal()
		"CornerPost": _make_corner_post()
		"IronCapital": _make_iron_capital()
		"StiltBent": _make_stilt_bent()
		"BundledPier": _make_bundled_pier()
		"FootCollar": _make_foot_collar()
		"LintelGate": _make_lintel_gate()
		_: push_error("Unknown member: " + kind)

func _make_round_column() -> void:
	var wood_l: Color = WOOD.lightened(0.10).lerp(tint, 0.08)
	var wood_d: Color = WOOD.darkened(0.24)
	var stone: Color = CREAM.lerp(TILE, 0.22).lerp(tint, 0.10)
	var prof: Array[Vector2] = [Vector2(0.430, 0.032), Vector2(0.412, 0.050), Vector2(0.355, 0.068)]
	for i: int in range(13): prof.append(Vector2(lerpf(0.305, 0.258, float(i) / 12.0) + sin(PI * pow(float(i) / 12.0, 0.80)) * curve * 0.41, 0.088 + float(i) / 12.0 * 0.780))
	for i: int in range(1, 4): prof.append(Vector2(0.258 + pow(float(i) / 3.0, 1.35) * 0.160, 0.868 + float(i) / 3.0 * 0.056))
	_box(0.0, 0.018, 0.0, 0.90, 0.036, 0.90, stone)
	_drum(0.064, 0.094, 0.335, 20, IRON)
	for i: int in range(prof.size() - 1):
		if i == 2: continue
		var p0: Vector2 = prof[i]
		var p1: Vector2 = prof[i + 1]
		var bc: Color = stone.darkened(0.06 * float(i)) if i < 2 else wood_d.lerp(wood_l, 0.28 + 0.55 * clampf((p0.y - 0.088) / 0.780, 0.0, 1.0))
		for j: int in range(20):
			var a0: float = TAU * float(j) / 20.0
			var a1: float = TAU * float(j + 1) / 20.0
			_quad(Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x), Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x), Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x), Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x), bc if i < 2 else bc.lerp(wood_d, 0.13 * float(j % 2)))
	_box(0.0, 0.942, 0.0, 0.84, 0.044, 0.84, wood_d)
	_box(0.0, 0.974, 0.0, 0.68, 0.026, 0.68, stone.lightened(0.06))
	_box(0.0, 0.992, 0.0, 0.38, 0.016, 0.38, IRON.lerp(wood_d, 0.60))
	_cut()
	var hoops: Array[float] = [0.06]
	for k: int in range(rows): hoops.append(0.42 if rows == 1 else 0.20 + float(k) / float(rows - 1) * 0.58)
	hoops.append(0.94)
	var c_n: int = 1 if bays == 1 else 2
	for ht: float in hoops:
		var hy: float = 0.088 + ht * 0.780
		var hr: float = lerpf(0.305, 0.258, ht) + sin(PI * pow(ht, 0.80)) * curve * 0.41
		_drum(hy - 0.0115, hy + 0.0115, hr + 0.019, 20, IRON)
		for m: int in range(c_n):
			var ca: float = PI * 0.5 + float(m) * PI
			for side: int in range(-1, 2, 2): _rod(Vector3(cos(ca) * (hr + 0.028) - sin(ca) * float(side) * 0.026, hy - 0.013, sin(ca) * (hr + 0.028) + cos(ca) * float(side) * 0.026), Vector3(cos(ca) * (hr + 0.028) - sin(ca) * float(side) * 0.026, hy + 0.013, sin(ca) * (hr + 0.028) + cos(ca) * float(side) * 0.026), 0.012, IRON.lightened(0.08), -1.0, 4)
	var r_lo: float = lerpf(0.305, 0.258, 0.18) + sin(PI * pow(0.18, 0.80)) * curve * 0.41 + 0.014
	var r_hi: float = lerpf(0.305, 0.258, 0.94) + sin(PI * pow(0.94, 0.80)) * curve * 0.41 + 0.014
	for j: int in range(bays):
		var sa: float = TAU * float(j) / float(bays) + PI * 0.25
		_rod(Vector3(cos(sa) * 0.410, 0.024, sin(sa) * 0.410), Vector3(cos(sa) * 0.348, 0.088, sin(sa) * 0.348), 0.016, IRON, -1.0, 4)
		_rod(Vector3(cos(sa) * 0.324, 0.090, sin(sa) * 0.324), Vector3(cos(sa) * r_lo, 0.2284, sin(sa) * r_lo), 0.013, IRON, -1.0, 4)
		_rod(Vector3(cos(sa) * r_hi, 0.8212, sin(sa) * r_hi), Vector3(cos(sa) * 0.408, 0.922, sin(sa) * 0.408), 0.014, IRON.lerp(BRASS, 0.25), -1.0, 4)
	for cx: int in range(-1, 2, 2):
		for cz: int in range(-1, 2, 2):
			_box(float(cx) * 0.422, 0.022, float(cz) * 0.422, 0.076, 0.040, 0.076, IRON)
			_box(float(cx) * 0.398, 0.942, float(cz) * 0.398, 0.072, 0.048, 0.072, BRASS.darkened(0.26))
	_cut()
	var riv_n: int = maxi(6, mini(12, bays * 2))
	for ht: float in hoops:
		var hy: float = 0.088 + ht * 0.780
		var hr: float = lerpf(0.305, 0.258, ht) + sin(PI * pow(ht, 0.80)) * curve * 0.41 + 0.023
		for j: int in range(riv_n):
			var ra: float = (float(j) + 0.5) * TAU / float(riv_n)
			if (c_n == 2 and absf(sin(ra)) > 0.95) or (c_n == 1 and sin(ra) > 0.95): continue
			_rod(Vector3(cos(ra) * hr, hy - 0.0028, sin(ra) * hr), Vector3(cos(ra) * hr, hy + 0.0028, sin(ra) * hr), 0.016, BRASS.lerp(IRON, 0.35), -1.0, 4)
	_drum(0.062, 0.068, 0.365, 20, JADE.lerp(tint, 0.15))
	_drum(0.092, 0.097, 0.340, 20, BRASS)
	_drum(0.843, 0.849, 0.286, 20, BRASS)
	_drum(0.848, 0.869, 0.278, 20, RED.lerp(tint, 0.10))
	_drum(0.867, 0.873, 0.287, 20, BRASS)
	for j: int in range(riv_n): _rod(Vector3(cos(float(j) * TAU / float(riv_n)) * 0.284, 0.855, sin(float(j) * TAU / float(riv_n)) * 0.284), Vector3(cos(float(j) * TAU / float(riv_n)) * 0.284, 0.861, sin(float(j) * TAU / float(riv_n)) * 0.284), 0.018, BRASS.lightened(0.15), -1.0, 4)
	var rt: float = 0.5 * (hoops[1] + hoops[2])
	var rr: float = lerpf(0.305, 0.258, rt) + sin(PI * pow(rt, 0.80)) * curve * 0.41
	_box(0.0, 0.092 + rt * 0.780, rr + 0.006, 0.14, 0.018, 0.022, BRASS.darkened(0.26))
	for j: int in range(6): _rod(Vector3(cos(TAU * float(j) / 6.0) * 0.068, 0.082 + rt * 0.780 + sin(TAU * float(j) / 6.0) * 0.0093, rr + 0.022), Vector3(cos(TAU * float(j + 1) / 6.0) * 0.068, 0.082 + rt * 0.780 + sin(TAU * float(j + 1) / 6.0) * 0.0093, rr + 0.022), 0.012, BRASS, -1.0, 4)
	_box(0.0, 0.018, 0.452, 0.24, 0.024, 0.018, BRASS.darkened(0.26))
	_box(0.0, 0.018, 0.458, 0.19, 0.016, 0.010, RED.lerp(tint, 0.15))

func _make_stone_pedestal() -> void:
	var stone: Color = CREAM.lerp(tint, 0.32)
	var dark: Color = TILE.lerp(tint, 0.35)
	var pale: Color = CREAM.lerp(LIGHT, 0.2)
	var jade: Color = JADE.lerp(dark, 0.48)
	var brass: Color = BRASS.lerp(IRON, 0.18)
	var seg: int = maxi(16, mini(32, bays * 2 + 16))
	var prof: int = maxi(5, mini(9, rows + 3))
	var petals: int = maxi(8, mini(16, bays + 8))
	var cv: float = clampf(curve, 0.0, 0.38)
	var rb: float = 0.375 + cv * 0.09
	var bp: float = 0.75 + cv * 0.5
	var dt: float = TAU / float(seg)
	_box(0.0, 0.055, 0.0, 0.96, 0.11, 0.96, dark)
	_box(0.0, 0.215, 0.0, 0.88, 0.22, 0.88, stone)
	_box(0.0, 0.35, 0.0, 0.92, 0.07, 0.92, pale)
	_box(0.0, 0.405, 0.0, 0.78, 0.05, 0.78, dark)
	_drum(0.425, 0.485, 0.385, seg, stone)
	_drum(0.48, 0.515, 0.355, seg, dark)
	for j: int in prof:
		var v0: float = float(j) / float(prof)
		var v1: float = float(j + 1) / float(prof)
		var r0: float = 0.255 + (rb - 0.255) * pow(cos(v0 * PI * 0.5), bp) + sin(v0 * PI) * cv * 0.09
		var r1: float = 0.255 + (rb - 0.255) * pow(cos(v1 * PI * 0.5), bp) + sin(v1 * PI) * cv * 0.09
		var y0: float = 0.51 + v0 * 0.325
		var y1: float = 0.51 + v1 * 0.325
		for i: int in seg:
			var s0: float = sin(float(i) * dt)
			var c0: float = cos(float(i) * dt)
			var s1: float = sin(float(i + 1) * dt)
			var c1: float = cos(float(i + 1) * dt)
			_quad(Vector3(s0 * r0, y0, c0 * r0), Vector3(s0 * r1, y1, c0 * r1), Vector3(s1 * r1, y1, c1 * r1), Vector3(s1 * r0, y0, c1 * r0), stone.lerp(pale, v0 * 0.55))
			if j == 0: _quad(Vector3(s0 * 0.34, y0, c0 * 0.34), Vector3(s0 * r0, y0, c0 * r0), Vector3(s1 * r0, y0, c1 * r0), Vector3(s1 * 0.34, y0, c1 * 0.34), dark)
			if j == prof - 1: _quad(Vector3(s0 * r1, y1, c0 * r1), Vector3(s0 * 0.23, y1, c0 * 0.23), Vector3(s1 * 0.23, y1, c1 * 0.23), Vector3(s1 * r1, y1, c1 * r1), dark)
	_drum(0.83, 0.875, 0.24, seg, dark)
	_drum(0.87, 0.94, 0.275, seg, pale)
	for i: int in seg:
		var s0: float = sin(float(i) * dt)
		var c0: float = cos(float(i) * dt)
		var s1: float = sin(float(i + 1) * dt)
		var c1: float = cos(float(i + 1) * dt)
		_quad(Vector3(s0 * 0.245, 0.935, c0 * 0.245), Vector3(s0 * 0.245, 0.997, c0 * 0.245), Vector3(s1 * 0.245, 0.997, c1 * 0.245), Vector3(s1 * 0.245, 0.935, c1 * 0.245), stone)
		_quad(Vector3(s0 * 0.245, 0.997, c0 * 0.245), Vector3(s0 * 0.078, 0.997, c0 * 0.078), Vector3(s1 * 0.078, 0.997, c1 * 0.078), Vector3(s1 * 0.245, 0.997, c1 * 0.245), pale)
		_quad(Vector3(s1 * 0.078, 0.942, c1 * 0.078), Vector3(s1 * 0.078, 0.997, c1 * 0.078), Vector3(s0 * 0.078, 0.997, c0 * 0.078), Vector3(s0 * 0.078, 0.942, c0 * 0.078), dark)
		_tri(Vector3(0.0, 0.942, 0.0), Vector3(s1 * 0.078, 0.942, c1 * 0.078), Vector3(s0 * 0.078, 0.942, c0 * 0.078), IRON)
	_cut()
	_box(0.0, 0.215, 0.0, 0.888, 0.125, 0.888, jade)
	_box(0.0, 0.135, 0.0, 0.905, 0.036, 0.905, pale)
	_box(0.0, 0.295, 0.0, 0.905, 0.036, 0.905, pale)
	var m: int = maxi(1, mini(3, int(float(bays) * 0.5)))
	for f: int in 4:
		var fd: Vector3 = Vector3(sin(float(f) * PI * 0.5), 0.0, cos(float(f) * PI * 0.5))
		var ft: Vector3 = Vector3(fd.z, 0.0, -fd.x)
		var fc: Vector3 = Vector3(sin(float(f) * PI * 0.5 + PI * 0.25), 0.0, cos(float(f) * PI * 0.5 + PI * 0.25))
		_box(fc.x * 0.587, 0.215, fc.z * 0.587, 0.095, 0.21, 0.095, stone)
		_box(fc.x * 0.516, 0.405, fc.z * 0.516, 0.11, 0.06, 0.11, stone)
		_rod(fc * 0.48 + Vector3(0.0, 0.415, 0.0), fc * 0.35 + Vector3(0.0, 0.478, 0.0), 0.036, pale, 0.022, 6)
		for k: int in m:
			var u: float = -0.36 + float(k + 1) * (0.72 / float(m + 1))
			_rod(fd * 0.443 + ft * u + Vector3(0.0, 0.15, 0.0), fd * 0.443 + ft * u + Vector3(0.0, 0.28, 0.0), 0.015, stone, 0.015, 4)
		for s: int in 2:
			var sx: float = -0.24 + float(s) * 0.48
			_rod(fd * 0.482 + ft * sx + Vector3(0.0, 0.06, 0.0), fd * 0.452 + ft * sx + Vector3(0.0, 0.125, 0.0), 0.014, IRON, 0.012, 4)
	for i: int in seg:
		var s0: float = sin(float(i) * dt)
		var c0: float = cos(float(i) * dt)
		var s1: float = sin(float(i + 1) * dt)
		var c1: float = cos(float(i + 1) * dt)
		_quad(Vector3(s0 * 0.353, 0.486, c0 * 0.353), Vector3(s0 * 0.372, 0.496, c0 * 0.372), Vector3(s1 * 0.372, 0.496, c1 * 0.372), Vector3(s1 * 0.353, 0.486, c1 * 0.353), brass)
		_quad(Vector3(s0 * 0.372, 0.496, c0 * 0.372), Vector3(s0 * 0.353, 0.506, c0 * 0.353), Vector3(s1 * 0.353, 0.506, c1 * 0.353), Vector3(s1 * 0.372, 0.496, c1 * 0.372), brass)
		_quad(Vector3(s0 * 0.238, 0.838, c0 * 0.238), Vector3(s0 * 0.256, 0.851, c0 * 0.256), Vector3(s1 * 0.256, 0.851, c1 * 0.256), Vector3(s1 * 0.238, 0.838, c1 * 0.238), brass)
		_quad(Vector3(s0 * 0.256, 0.851, c0 * 0.256), Vector3(s0 * 0.238, 0.864, c0 * 0.238), Vector3(s1 * 0.238, 0.864, c1 * 0.238), Vector3(s1 * 0.256, 0.851, c1 * 0.256), brass)
		_quad(Vector3(s1 * 0.075, 0.942, c1 * 0.075), Vector3(s1 * 0.075, 1.0, c1 * 0.075), Vector3(s0 * 0.075, 1.0, c0 * 0.075), Vector3(s0 * 0.075, 0.942, c0 * 0.075), IRON)
		_quad(Vector3(s0 * 0.09, 1.0, c0 * 0.09), Vector3(s0 * 0.075, 1.0, c0 * 0.075), Vector3(s1 * 0.075, 1.0, c1 * 0.075), Vector3(s1 * 0.09, 1.0, c1 * 0.09), IRON)
	_cut()
	var pd: float = TAU / float(petals)
	var hw: float = pd * 0.42
	var pr0: float = 0.255 + (rb - 0.255) * pow(cos(0.90 * PI * 0.5), bp) + sin(0.90 * PI) * cv * 0.09
	var pr1: float = 0.255 + (rb - 0.255) * pow(cos(0.56 * PI * 0.5), bp) + sin(0.56 * PI) * cv * 0.09
	var pr2: float = 0.255 + (rb - 0.255) * pow(cos(0.26 * PI * 0.5), bp) + sin(0.26 * PI) * cv * 0.09
	var pr3: float = 0.255 + (rb - 0.255) * pow(cos(0.08 * PI * 0.5), bp) + sin(0.08 * PI) * cv * 0.09
	for k: int in petals:
		var a: float = float(k) * pd
		var am: float = a + pd * 0.5
		var l0: Vector3 = Vector3(sin(a - hw * 0.55) * (pr0 - 0.001), 0.8025, cos(a - hw * 0.55) * (pr0 - 0.001))
		var r0p: Vector3 = Vector3(sin(a + hw * 0.55) * (pr0 - 0.001), 0.8025, cos(a + hw * 0.55) * (pr0 - 0.001))
		var m0: Vector3 = Vector3(sin(a) * (pr0 + 0.006), 0.8025, cos(a) * (pr0 + 0.006))
		var l1: Vector3 = Vector3(sin(a - hw) * (pr1 - 0.001), 0.692, cos(a - hw) * (pr1 - 0.001))
		var r1p: Vector3 = Vector3(sin(a + hw) * (pr1 - 0.001), 0.692, cos(a + hw) * (pr1 - 0.001))
		var m1: Vector3 = Vector3(sin(a) * (pr1 + 0.015), 0.692, cos(a) * (pr1 + 0.015))
		var l2: Vector3 = Vector3(sin(a - hw * 0.8) * (pr2 - 0.001), 0.5945, cos(a - hw * 0.8) * (pr2 - 0.001))
		var r2p: Vector3 = Vector3(sin(a + hw * 0.8) * (pr2 - 0.001), 0.5945, cos(a + hw * 0.8) * (pr2 - 0.001))
		var m2: Vector3 = Vector3(sin(a) * (pr2 + 0.018), 0.5945, cos(a) * (pr2 + 0.018))
		var tip: Vector3 = Vector3(sin(a) * (pr3 + 0.002), 0.536, cos(a) * (pr3 + 0.002))
		_quad(l1, l0, m0, m1, pale)
		_quad(m1, m0, r0p, r1p, pale)
		_quad(l2, l1, m1, m2, pale)
		_quad(m2, m1, r1p, r2p, pale)
		_tri(l2, m2, tip, pale)
		_tri(m2, r2p, tip, pale)
		_leaf(Vector3(sin(am) * (pr0 + 0.002), 0.8025, cos(am) * (pr0 + 0.002)), Vector3(sin(am) * (pr1 + 0.008), 0.692, cos(am) * (pr1 + 0.008)), Vector3(cos(am) * 0.032, 0.0, -sin(am) * 0.032), stone.lerp(jade, 0.25))
		_rod(Vector3(sin(a) * 0.366, 0.496, cos(a) * 0.366), Vector3(sin(a) * 0.382, 0.496, cos(a) * 0.382), 0.009, brass, 0.005, 4)
		_rod(Vector3(sin(a) * 0.25, 0.851, cos(a) * 0.25), Vector3(sin(a) * 0.266, 0.851, cos(a) * 0.266), 0.008, brass, 0.004, 4)
	for f: int in 4:
		var fd: Vector3 = Vector3(sin(float(f) * PI * 0.5), 0.0, cos(float(f) * PI * 0.5))
		var ft: Vector3 = Vector3(fd.z, 0.0, -fd.x)
		var fc: Vector3 = Vector3(sin(float(f) * PI * 0.5 + PI * 0.25), 0.0, cos(float(f) * PI * 0.5 + PI * 0.25))
		_rod(fc * 0.55 + Vector3(0.0, 0.428, 0.0), fc * 0.485 + Vector3(0.0, 0.47, 0.0), 0.022, pale, 0.015, 6)
		_rod(fc * 0.485 + Vector3(0.0, 0.47, 0.0), fc * 0.36 + Vector3(0.0, 0.468, 0.0), 0.016, pale, 0.01, 6)
		_rod(fd * 0.095 + Vector3(0.0, 0.996, 0.0), fd * 0.228 + Vector3(0.0, 0.996, 0.0), 0.004, brass, 0.004, 5)
		for p: int in m + 1:
			var up: float = -0.36 + (float(p) + 0.5) * (0.72 / float(m + 1))
			_rod(fd * 0.442 + ft * up + Vector3(0.0, 0.215, 0.0), fd * 0.454 + ft * up + Vector3(0.0, 0.215, 0.0), 0.024, brass, 0.01, 6)

func _make_corner_post() -> void:
	var nb: int = clampi(bays, 1, 10)
	var nr: int = clampi(rows, 1, 8)
	var cv: float = clampf(curve, 0.0, 0.38)
	var dr: float = 0.37 + cv * 0.16
	var ch: float = 0.202 + cv * 0.068
	_box(0.0, 0.018, 0.0, 0.86, 0.036, 0.86, CREAM)
	_box(0.0, 0.048, 0.0, 0.74, 0.026, 0.74, TILE)
	_rod(Vector3(0.0, 0.060, 0.0), Vector3(0.0, 0.088, 0.0), 0.34, CREAM, dr, 16)
	_drum(0.086, 0.106, dr, 16, TILE)
	_rod(Vector3(0.0, 0.104, 0.0), Vector3(0.0, 0.130, 0.0), dr, CREAM, 0.25, 16)
	_box(0.0, 0.136, 0.0, 0.47, 0.026, 0.47, IRON)
	for i: int in range(nr):
		var tm: float = (float(i) + 0.5) / float(nr)
		var w: float = 0.39 + sin(tm * PI) * cv * 0.14
		_box(0.0, 0.140 + tm * 0.685, 0.0, w, 0.685 / float(nr) + 0.004, w, WOOD)
	for d: int in range(2):
		_box(float(1 - d) * 0.30, 0.805, float(d) * 0.30, 0.34 if d == 0 else 0.21, 0.048, 0.21 if d == 0 else 0.34, tint)
		_box(float(1 - d) * 0.31, 0.836, float(d) * 0.31, 0.35 if d == 0 else 0.25, 0.018, 0.25 if d == 0 else 0.35, TILE)
		_box(float(1 - d) * 0.455, 0.805, float(d) * 0.455, 0.06 if d == 0 else 0.12, 0.028, 0.12 if d == 0 else 0.06, RED)
		_rod(Vector3(float(1 - d) * 0.16, 0.59, float(d) * 0.16), Vector3(float(1 - d) * 0.41, 0.788, float(d) * 0.41), 0.036, WOOD, 0.030, 8)
	_box(0.0, 0.835, 0.0, 0.43, 0.028, 0.43, RED)
	_rod(Vector3(0.0, 0.845, 0.0), Vector3(0.0, 0.885, 0.0), 0.23, WOOD, 0.31 + cv * 0.16, 16)
	_drum(0.882, 0.908, 0.31 + cv * 0.16, 16, TILE)
	_box(0.0, 0.922, 0.0, 0.66, 0.032, 0.66, CREAM)
	_box(0.0, 0.950, 0.0, 0.78, 0.028, 0.78, TILE)
	_rod(Vector3(0.0, 0.960, 0.0), Vector3(0.0, 1.000, 0.0), 0.20, IRON, 0.12, 12)
	_cut()
	for c: int in range(4):
		var sx: float = -1.0 if (c & 1) == 0 else 1.0
		var sz: float = -1.0 if (c & 2) == 0 else 1.0
		_rod(Vector3(sx * 0.33, 0.052, sz * 0.33), Vector3(sx * 0.21, 0.140, sz * 0.21), 0.022, IRON, 0.018, 6)
		_rod(Vector3(sx * 0.202, 0.140, sz * 0.202), Vector3(sx * ch, 0.4825, sz * ch), 0.022, IRON, 0.022, 6)
		_rod(Vector3(sx * ch, 0.4825, sz * ch), Vector3(sx * 0.202, 0.830, sz * 0.202), 0.022, IRON, 0.022, 6)
	for i: int in range(nr):
		var ry: float = 0.20 + (float(i) + 0.5) / float(nr) * 0.36
		var cw: float = 0.42 + sin(((ry - 0.140) / 0.685) * PI) * cv * 0.14
		var sp: float = minf(0.019, 0.10 / float(nr))
		var tr: float = minf(0.010, sp * 0.54)
		_box(0.0, ry, 0.0, cw, 0.026, cw, IRON)
		for d: int in range(2):
			_box(float(1 - d) * (cw * 0.5 + 0.004), ry, float(d) * (cw * 0.5 + 0.004), 0.032 if d == 0 else 0.088, sp * 2.0 + tr * 2.0 + 0.010, 0.088 if d == 0 else 0.032, IRON)
			_rod(Vector3(float(1 - d) * 0.17, ry + sp, float(d) * 0.17), Vector3(float(1 - d) * 0.44, ry + sp, float(d) * 0.44), tr, tint, tr * 0.9, 6)
			_rod(Vector3(float(1 - d) * 0.17, ry - sp, float(d) * 0.17), Vector3(float(1 - d) * 0.44, ry - sp, float(d) * 0.44), tr, tint, tr * 0.9, 6)
			_rod(Vector3(float(1 - d) * 0.38, ry - sp - tr - 0.010, float(d) * 0.38), Vector3(float(1 - d) * 0.38, ry + sp + tr + 0.014, float(d) * 0.38), tr * 0.85, RED, tr * 0.55, 6)
	for j: int in range(nb):
		var u0: float = float(j) / float(nb)
		var u1: float = float(j + 1) / float(nb)
		for d: int in range(2):
			_rod(Vector3(float(1 - d) * (0.19 + u0 * 0.25), 0.65 + u0 * 0.135 - sin(u0 * PI) * (0.015 + cv * 0.11), float(d) * (0.19 + u0 * 0.25)), Vector3(float(1 - d) * (0.19 + u1 * 0.25), 0.65 + u1 * 0.135 - sin(u1 * PI) * (0.015 + cv * 0.11), float(d) * (0.19 + u1 * 0.25)), 0.016, RED, 0.015, 6)
	_rod(Vector3(-0.20, 0.745, -0.20), Vector3(-0.33, 0.745, -0.33), 0.012, IRON, 0.010, 6)
	_rod(Vector3(-0.20, 0.665, -0.20), Vector3(-0.30, 0.745, -0.30), 0.010, IRON, 0.008, 6)
	_cut()
	_drum(0.089, 0.102, dr + 0.008, 16, BRASS)
	_drum(0.848, 0.863, 0.242 + cv * 0.04, 16, JADE)
	_drum(0.962, 0.976, 0.206, 12, BRASS)
	for c: int in range(4):
		var sx: float = -1.0 if (c & 1) == 0 else 1.0
		var sz: float = -1.0 if (c & 2) == 0 else 1.0
		_box(sx * 0.332 if c < 2 else 0.0, 0.922, sx * 0.332 if c >= 2 else 0.0, 0.016 if c < 2 else 0.16, 0.020, 0.16 if c < 2 else 0.016, JADE)
		_rod(Vector3(-0.33 + sx * 0.024, 0.720, -0.33 + sz * 0.024), Vector3(-0.33 + sx * 0.024, 0.672, -0.33 + sz * 0.024), 0.005, IRON, 0.005, 4)
		for i: int in range(nr):
			var ry: float = 0.20 + (float(i) + 0.5) / float(nr) * 0.36
			var cf: float = 0.21 + sin(((ry - 0.140) / 0.685) * PI) * cv * 0.07
			_rod(Vector3(sx * cf, ry, sz * cf), Vector3(sx * (cf + 0.015), ry, sz * (cf + 0.015)), 0.008, BRASS, 0.005, 5)
	for j: int in range(nb):
		var off: float = 0.0 if nb == 1 else -0.12 + 0.24 * float(j) / float(nb - 1)
		var u: float = (float(j) + 0.5) / float(nb)
		var py: float = 0.655 + u * 0.125 - sin(u * PI) * (0.015 + cv * 0.11)
		for d: int in range(2):
			_rod(Vector3(-0.198 if d == 0 else off, 0.145, off if d == 0 else -0.198), Vector3(-ch if d == 0 else off, 0.4825, off if d == 0 else -ch), 0.008, tint, 0.008, 5)
			_rod(Vector3(-ch if d == 0 else off, 0.4825, off if d == 0 else -ch), Vector3(-0.198 if d == 0 else off, 0.820, off if d == 0 else -0.198), 0.008, tint, 0.008, 5)
			_leaf(Vector3(float(1 - d) * (0.21 + u * 0.21), py, float(d) * (0.21 + u * 0.21)), Vector3(float(1 - d) * (0.224 + u * 0.21), 0.785, float(d) * (0.224 + u * 0.21)), Vector3(float(d), 0.0, float(1 - d)), BRASS)
	_rod(Vector3(-0.33, 0.742, -0.33), Vector3(-0.33, 0.718, -0.33), 0.016, TILE, 0.056, 6)
	_rod(Vector3(-0.33, 0.718, -0.33), Vector3(-0.33, 0.674, -0.33), 0.030, LIGHT, 0.025, 6)
	_rod(Vector3(-0.33, 0.674, -0.33), Vector3(-0.33, 0.654, -0.33), 0.032, BRASS, 0.008, 6)
	_rod(Vector3(0.47, 0.805, 0.0), Vector3(0.492, 0.805, 0.0), 0.018, BRASS, 0.014, 6)
	_rod(Vector3(0.0, 0.805, 0.47), Vector3(0.0, 0.805, 0.492), 0.018, BRASS, 0.014, 6)

func _make_iron_capital() -> void:
	var n: int = bays * 2 if bays > 1 else 4
	var lv: int = rows if rows > 0 else 1
	var cv: float = clampf(curve, 0.0, 0.38)
	var fl: float = 0.14 + cv * 0.22
	_drum(0.0, 0.048, 0.258, 16, IRON)
	_drum(0.048, 0.088, 0.195, 16, IRON)
	_drum(0.088, 0.122, 0.265, 20, IRON)
	_drum(0.122, 0.168, 0.195, 16, IRON)
	_drum(0.132, 0.158, 0.208, 16, JADE)
	_drum(0.168, 0.195, 0.236, 20, BRASS)
	_drum(0.192, 0.772, 0.19, 16, IRON)
	for s: int in lv + 1:
		for k: int in 16:
			var t0: float = float(s) / float(lv + 1)
			var t1: float = float(s + 1) / float(lv + 1)
			var a0: float = float(k) * TAU / 16.0
			var a1: float = float(k + 1) * TAU / 16.0
			_quad(Vector3(cos(a0) * (0.21 + fl * pow(t0, 1.45)), 0.175 + 0.6 * t0, sin(a0) * (0.21 + fl * pow(t0, 1.45))), Vector3(cos(a1) * (0.21 + fl * pow(t0, 1.45)), 0.175 + 0.6 * t0, sin(a1) * (0.21 + fl * pow(t0, 1.45))), Vector3(cos(a1) * (0.21 + fl * pow(t1, 1.45)), 0.175 + 0.6 * t1, sin(a1) * (0.21 + fl * pow(t1, 1.45))), Vector3(cos(a0) * (0.21 + fl * pow(t1, 1.45)), 0.175 + 0.6 * t1, sin(a0) * (0.21 + fl * pow(t1, 1.45))), IRON)
	_drum(0.76, 0.798, 0.225 + fl, 20, BRASS)
	_drum(0.795, 0.835, (0.21 + fl) * 0.90, 16, IRON)
	_box(0.0, 0.845, 0.0, 0.74, 0.05, 0.74, IRON)
	_box(0.0, 0.882, 0.0, 0.86, 0.032, 0.86, BRASS)
	_box(0.0, 0.925, 0.0, 0.84, 0.06, 0.84, tint)
	_box(0.0, 0.978, 0.0, 0.96, 0.044, 0.96, IRON)
	for c: int in 4:
		_box(cos(PI * 0.25 + float(c) * PI * 0.5) * 0.566, 0.916, sin(PI * 0.25 + float(c) * PI * 0.5) * 0.566, 0.16, 0.092, 0.16, IRON)
	_cut()
	for c: int in 4:
		var dv: Vector3 = Vector3(cos(PI * 0.25 + float(c) * PI * 0.5), 0.0, sin(PI * 0.25 + float(c) * PI * 0.5))
		var cd: float = 0.52 + cv * 0.08
		for j: int in 3:
			_rod(dv * (0.21 + (cd - 0.21) * (float(j) / 3.0) + 0.045 * sin(float(j) / 3.0 * PI)) + Vector3.UP * (0.34 + 0.18 * float(j)), dv * (0.21 + (cd - 0.21) * (float(j + 1) / 3.0) + 0.045 * sin(float(j + 1) / 3.0 * PI)) + Vector3.UP * (0.34 + 0.18 * float(j + 1)), 0.032 - 0.001 * float(j), IRON, 0.031 - 0.001 * float(j), 5)
		for j: int in 5:
			var th0: float = PI * 0.5 - float(j) / 5.0 * PI * 1.95
			var th1: float = PI * 0.5 - float(j + 1) / 5.0 * PI * 1.95
			_rod(dv * (cd + cos(th0) * 0.095 * (1.0 - 0.144 * float(j))) + Vector3.UP * (0.785 + sin(th0) * 0.095 * (1.0 - 0.144 * float(j))), dv * (cd + cos(th1) * 0.095 * (1.0 - 0.144 * float(j + 1))) + Vector3.UP * (0.785 + sin(th1) * 0.095 * (1.0 - 0.144 * float(j + 1))), 0.025 - 0.0022 * float(j), IRON, 0.0228 - 0.0022 * float(j), 5)
		_rod(dv * 0.27 + Vector3.UP * 0.60, dv * 0.45 + Vector3.UP * 0.84, 0.013, BRASS, 0.010, 4)
		var fv: Vector3 = Vector3(cos(float(c) * PI * 0.5), 0.0, sin(float(c) * PI * 0.5))
		_rod(fv * 0.26 + Vector3.UP * 0.48, fv * 0.35 + Vector3.UP * 0.70, 0.018, IRON, 0.015, 4)
		_rod(fv * 0.35 + Vector3.UP * 0.70, fv * 0.415 + Vector3.UP * 0.875, 0.015, IRON, 0.013, 4)
		_rod(fv * 0.35 + Vector3.UP * 0.70, fv * 0.39 + Vector3(-fv.z, 0.0, fv.x) * 0.13 + Vector3.UP * 0.872, 0.011, BRASS, 0.008, 4)
		_rod(fv * 0.35 + Vector3.UP * 0.70, fv * 0.39 - Vector3(-fv.z, 0.0, fv.x) * 0.13 + Vector3.UP * 0.872, 0.011, BRASS, 0.008, 4)
	for i: int in n:
		var rv: Vector3 = Vector3(cos(float(i) * TAU / float(n)), 0.0, sin(float(i) * TAU / float(n)))
		for j: int in 3:
			_rod(rv * (0.214 + fl * pow(float(j) / 3.0, 1.45)) + Vector3.UP * (0.175 + 0.2 * float(j)), rv * (0.214 + fl * pow(float(j + 1) / 3.0, 1.45)) + Vector3.UP * (0.175 + 0.2 * float(j + 1)), 0.015 - 0.001 * float(j), IRON, 0.014 - 0.001 * float(j), 4)
	_cut()
	for r: int in lv:
		var tb: float = float(r) / float(lv) * 0.52
		var tt: float = tb + 0.40 - float(r) / float(lv) * 0.05
		for i: int in n:
			var a: float = (float(i) + 0.5 * float(r % 2)) * TAU / float(n)
			var pa: Vector3 = Vector3(cos(a) * (0.215 + fl * pow(tb, 1.45)), 0.175 + 0.6 * tb, sin(a) * (0.215 + fl * pow(tb, 1.45)))
			var pb: Vector3 = Vector3(cos(a) * minf(0.242 + fl * pow(tt, 1.45) + cv * 0.075, 0.44), 0.175 + 0.6 * tt, sin(a) * minf(0.242 + fl * pow(tt, 1.45) + cv * 0.075, 0.44))
			_leaf(pa, pb, Vector3(-sin(a), 0.0, cos(a)) * (0.062 - float(r) / float(lv) * 0.012), tint if r % 2 == 0 else IRON)
			if r == lv - 1:
				_rod(pa, pa.lerp(pb, 0.92), 0.008, BRASS, 0.004, 4)
	for c: int in 4:
		var dv: Vector3 = Vector3(cos(PI * 0.25 + float(c) * PI * 0.5), 0.0, sin(PI * 0.25 + float(c) * PI * 0.5))
		var fv: Vector3 = Vector3(cos(float(c) * PI * 0.5), 0.0, sin(float(c) * PI * 0.5))
		_rod(dv * (0.52 + cv * 0.08) + Vector3.UP * 0.785 - Vector3(-dv.z, 0.0, dv.x) * 0.052, dv * (0.52 + cv * 0.08) + Vector3.UP * 0.785 + Vector3(-dv.z, 0.0, dv.x) * 0.052, 0.022, BRASS, 0.022, 6)
		_rod(fv * 0.415 + Vector3.UP * 0.925, fv * 0.448 + Vector3.UP * 0.925, 0.036, BRASS, 0.030, 6)
		_rod(fv * 0.444 + Vector3.UP * 0.925, fv * 0.460 + Vector3.UP * 0.925, 0.019, JADE, 0.013, 6)
		for p: int in 4:
			var pf: float = float(p % 2) * 0.002
			_leaf(fv * (0.422 + pf) + Vector3.UP * 0.925, fv * (0.432 + pf) + Vector3.UP * 0.925 + (Vector3(-fv.z, 0.0, fv.x) * cos(float(p) * PI * 0.5) + Vector3.UP * sin(float(p) * PI * 0.5)) * 0.042, (Vector3.UP * cos(float(p) * PI * 0.5) - Vector3(-fv.z, 0.0, fv.x) * sin(float(p) * PI * 0.5)) * 0.016, BRASS)
	for i: int in 12:
		_rod(Vector3(cos(float(i) * TAU / 12.0) * 0.263, 0.094, sin(float(i) * TAU / 12.0) * 0.263), Vector3(cos(float(i) * TAU / 12.0) * 0.263, 0.116, sin(float(i) * TAU / 12.0) * 0.263), 0.013, BRASS, 0.013, 4)
	for i: int in 8:
		_rod(Vector3(cos((float(i) + 0.5) * TAU / 8.0) * 0.228, 0.048, sin((float(i) + 0.5) * TAU / 8.0) * 0.228), Vector3(cos((float(i) + 0.5) * TAU / 8.0) * 0.228, 0.070, sin((float(i) + 0.5) * TAU / 8.0) * 0.228), 0.014, BRASS, 0.014, 6)

func _make_stilt_bent() -> void:
	var nb: int = clampi(bays, 1, 10)
	var nr: int = clampi(rows, 1, 8)
	var cv: float = clampf(curve, 0.0, 0.38)
	var span: float = 0.86
	var dx: float = span / float(nb)
	var pw: float = minf(0.082, dx * 0.38)
	var fz: float = 0.30
	var dark_w: Color = WOOD.darkened(0.24)
	var warm_w: Color = WOOD.lerp(tint, 0.25)
	_box(0.0, 0.95, fz, 0.996, 0.10, 0.16, WOOD)
	_box(0.0, 0.95, -fz, 0.996, 0.10, 0.16, WOOD)
	_box(0.0, 0.945, 0.0, 0.94, 0.07, 0.13, dark_w)
	for s in 8:
		var x0: float = -0.48 + 0.12 * float(s)
		var x1: float = x0 + 0.12
		var y0: float = 0.70 + cv * 0.34 * (1.0 - 4.0 * x0 * x0)
		var y1: float = 0.70 + cv * 0.34 * (1.0 - 4.0 * x1 * x1)
		for fi in 2:
			var zc: float = (-1.0 if fi == 0 else 1.0) * fz
			var a: Vector3 = Vector3(x0, y0, zc + 0.075)
			var b: Vector3 = Vector3(x1, y1, zc + 0.075)
			var c: Vector3 = Vector3(x1, y1 + 0.072, zc + 0.075)
			var d: Vector3 = Vector3(x0, y0 + 0.072, zc + 0.075)
			_quad(a, b, c, d, warm_w)
			_quad(Vector3(x1, y1, zc - 0.075), Vector3(x0, y0, zc - 0.075), Vector3(x0, y0 + 0.072, zc - 0.075), Vector3(x1, y1 + 0.072, zc - 0.075), warm_w)
			_quad(d, c, Vector3(x1, y1 + 0.072, zc - 0.075), Vector3(x0, y0 + 0.072, zc - 0.075), dark_w)
			_quad(Vector3(x0, y0, zc - 0.075), Vector3(x1, y1, zc - 0.075), b, a, dark_w)
			if s == 0: _quad(Vector3(x0, y0, zc - 0.075), a, d, Vector3(x0, y0 + 0.072, zc - 0.075), dark_w)
			if s == 7: _quad(b, Vector3(x1, y1, zc - 0.075), Vector3(x1, y1 + 0.072, zc - 0.075), c, dark_w)
	for i in nb + 1:
		var px: float = -span * 0.5 + float(i) * dx
		var ay: float = 0.70 + cv * 0.34 * (1.0 - 4.0 * px * px)
		_box(px, 0.032, 0.0, pw * 1.65, 0.064, 0.90, TILE)
		var sy_i: float = float(i % 6) * 0.0012
		_box(px, 0.096, 0.0, pw * 1.32, 0.062 - sy_i, 0.80 - sy_i, CREAM)
		_box(px, 0.165, 0.0, pw * 0.94, 0.072 - sy_i, 0.76 - sy_i, dark_w)
		for fi in 2:
			var zc: float = (-1.0 if fi == 0 else 1.0) * fz
			for si in 2:
				var ps_off: float = float((i * 2 + si) % 6) * 0.0012
				_box(px + (-1.0 if si == 0 else 1.0) * pw * 0.29, (0.19 + ay) * 0.5, zc, pw * 0.34, ay - 0.19 - ps_off * 2.0, 0.135 - float(si) * 0.004, WOOD)
		_box(px, (ay - 0.02 + 0.908) * 0.5, 0.0, pw * 0.94, 0.928 - ay, 0.80, dark_w)
	_cut()
	for fi in 2: _rod(Vector3(-span * 0.5, 0.24, (-1.0 if fi == 0 else 1.0) * fz), Vector3(span * 0.5, 0.24, (-1.0 if fi == 0 else 1.0) * fz), 0.007, IRON, 0.007, 6)
	for i in nb + 1:
		var px: float = -span * 0.5 + float(i) * dx
		var ay: float = 0.70 + cv * 0.34 * (1.0 - 4.0 * px * px)
		for r in nr:
			var hy: float = 0.23 + (ay - 0.29) * float(r + 1) / float(nr + 1)
			_rod(Vector3(px, hy, -fz - 0.06), Vector3(px, hy, fz + 0.06), 0.009, IRON, 0.009, 4)
			for fi in 2:
				var f: float = -1.0 if fi == 0 else 1.0
				_quad(Vector3(px - pw * 0.52 * f, hy - 0.014, f * (fz + 0.078)), Vector3(px + pw * 0.52 * f, hy - 0.014, f * (fz + 0.078)), Vector3(px + pw * 0.52 * f, hy + 0.014, f * (fz + 0.078)), Vector3(px - pw * 0.52 * f, hy + 0.014, f * (fz + 0.078)), IRON)
		_box(px, ay + 0.012, 0.0, pw * 1.30, 0.056 - float(i % 6) * 0.0012, 0.84 - float(i % 6) * 0.0012, warm_w)
	for b in nb:
		var mx: float = -span * 0.5 + (float(b) + 0.5) * dx
		var p0: float = mx - dx * 0.5
		var p1: float = mx + dx * 0.5
		for fi in 2:
			var zc: float = (-1.0 if fi == 0 else 1.0) * fz
			_rod(Vector3(p0 + pw * 0.40, 0.52 + cv * 0.34 * (1.0 - 4.0 * p0 * p0), zc), Vector3(p0 + dx * 0.26, 0.72 + cv * 0.34 * (1.0 - 4.0 * pow(p0 + dx * 0.26, 2.0)), zc), 0.012, warm_w, 0.012, 5)
			_rod(Vector3(p1 - pw * 0.40, 0.52 + cv * 0.34 * (1.0 - 4.0 * p1 * p1), zc), Vector3(p1 - dx * 0.26, 0.72 + cv * 0.34 * (1.0 - 4.0 * pow(p1 - dx * 0.26, 2.0)), zc), 0.012, warm_w, 0.012, 5)
			_rod(Vector3(mx, 0.75 + cv * 0.34 * (1.0 - 4.0 * mx * mx), zc), Vector3(mx, 0.915, zc), 0.010, dark_w, 0.010, 4)
	_cut()
	_drum(0.84, 0.92, 0.025, 10, BRASS)
	_drum(0.81, 0.842, 0.032, 10, JADE)
	_drum(0.79, 0.812, 0.013, 8, BRASS)
	for fi in 2:
		var f: float = -1.0 if fi == 0 else 1.0
		_box(0.0, 0.736 + cv * 0.34, f * (fz + 0.082), 0.058, 0.086, 0.024, JADE)
		for si in 2: _box((-1.0 if si == 0 else 1.0) * 0.488, 0.95, f * fz, 0.024, 0.112, 0.172, RED)
		for i in nb + 1:
			var px: float = -span * 0.5 + float(i) * dx
			var ay: float = 0.70 + cv * 0.34 * (1.0 - 4.0 * px * px)
			_rod(Vector3(px, ay + 0.012, f * 0.39), Vector3(px, ay + 0.012, f * 0.445), 0.012, BRASS, 0.010, 6)
			var jqz: float = f * (0.403 + float(i % 6) * 0.0008)
			_quad(Vector3(px - pw * 0.66 * f, 0.118, jqz), Vector3(px + pw * 0.66 * f, 0.118, jqz), Vector3(px + pw * 0.66 * f, 0.132, jqz), Vector3(px - pw * 0.66 * f, 0.132, jqz), JADE)
			for si in 2: _leaf(Vector3(px + (-1.0 if si == 0 else 1.0) * pw * 0.50, ay - 0.01, f * 0.365), Vector3(px + (-1.0 if si == 0 else 1.0) * pw * 0.98, ay - 0.075, f * 0.365), Vector3(0.0, 0.0, f * 0.025), RED)
		for b in nb: _rod(Vector3(-span * 0.5 + (float(b) + 0.5) * dx - 0.018, 0.24, f * fz), Vector3(-span * 0.5 + (float(b) + 0.5) * dx + 0.018, 0.24, f * fz), 0.012, BRASS, 0.012, 4)

func _make_bundled_pier() -> void:
	var n: int = 4 + (bays >> 1) * 2
	var segs: int = maxi(3, rows + 1)
	var sf: float = 1.0 if n <= 8 else (0.78 if n <= 10 else 0.66)
	var st: Color = CREAM.lerp(tint, 0.25)
	var dk: Color = st.darkened(0.14)
	var ir: Color = IRON.darkened(0.10)
	_box(0.0, 0.024, 0.0, 0.94, 0.048, 0.94, TILE.darkened(0.18))
	_box(0.0, 0.068, 0.0, 0.80, 0.052, 0.80, dk)
	_rod(Vector3(0.0, 0.088, 0.0), Vector3(0.0, 0.146, 0.0), 0.37, st, 0.31, 12)
	for j: int in range(segs):
		var t0: float = float(j) / float(segs)
		var t1: float = float(j + 1) / float(segs)
		_rod(Vector3(0.0, 0.135 + 0.675 * t0, 0.0), Vector3(0.0, 0.141 + 0.675 * t1, 0.0), 0.195 + sin(t0 * PI) * curve * 0.09 - 0.022 * t0, dk, 0.195 + sin(t1 * PI) * curve * 0.09 - 0.022 * t1, 8)
		for i: int in range(n):
			var a: float = TAU * float(i) / float(n)
			var db: float = 0.205 if (i % 2 == 0 or n < 6) else 0.192
			var sr: float = (0.076 if (i % 2 == 0 or n < 6) else 0.056) * sf
			var yoff: float = 0.001 + float(i % 8) * 0.0008
			_rod(Vector3(cos(a) * (db + sin(t0 * PI) * curve * 0.13 - 0.024 * t0), 0.135 + 0.675 * t0 + yoff, sin(a) * (db + sin(t0 * PI) * curve * 0.13 - 0.024 * t0)), Vector3(cos(a) * (db + sin(t1 * PI) * curve * 0.13 - 0.024 * t1), 0.141 + 0.675 * t1 + yoff, sin(a) * (db + sin(t1 * PI) * curve * 0.13 - 0.024 * t1)), sr * (1.0 + sin(t0 * PI) * curve * 0.35 - 0.10 * t0), st, sr * (1.0 + sin(t1 * PI) * curve * 0.35 - 0.10 * t1), 6)
			if j == 0: _rod(Vector3(cos(a) * db, 0.135 + yoff, sin(a) * db), Vector3(cos(a) * db, 0.168 + yoff, sin(a) * db), sr * 1.18, dk, sr * 1.02, 5)
			if j == segs - 1: _rod(Vector3(cos(a) * (db - 0.024), 0.778 + yoff, sin(a) * (db - 0.024)), Vector3(cos(a) * (db - 0.024), 0.812 + yoff, sin(a) * (db - 0.024)), sr * 0.94, dk, sr * 1.16, 5)
	_rod(Vector3(0.0, 0.788, 0.0), Vector3(0.0, 0.822, 0.0), 0.285, TILE.darkened(0.18), 0.315, 10)
	_rod(Vector3(0.0, 0.818, 0.0), Vector3(0.0, 0.865, 0.0), 0.275, st, 0.345 + curve * 0.10, 12)
	_rod(Vector3(0.0, 0.860, 0.0), Vector3(0.0, 0.908, 0.0), 0.340 + curve * 0.09, st, 0.410 + curve * 0.12, 12)
	_box(0.0, 0.924, 0.0, 0.84, 0.048, 0.84, dk)
	_box(0.0, 0.972, 0.0, 0.94, 0.056, 0.94, TILE.darkened(0.18))
	_cut()
	for k: int in range(segs):
		var bt: float = (0.085 + 0.51 * float(k) / float(segs - 1)) / 0.675
		for i: int in range(n):
			var h0: float = (0.205 if (i % 2 == 0 or n < 6) else 0.192) + sin(bt * PI) * curve * 0.13 - 0.024 * bt + (0.076 if (i % 2 == 0 or n < 6) else 0.056) * sf * (1.0 + sin(bt * PI) * curve * 0.35 - 0.10 * bt) * 0.96
			var h1: float = (0.205 if ((i + 1) % 2 == 0 or n < 6) else 0.192) + sin(bt * PI) * curve * 0.13 - 0.024 * bt + (0.076 if ((i + 1) % 2 == 0 or n < 6) else 0.056) * sf * (1.0 + sin(bt * PI) * curve * 0.35 - 0.10 * bt) * 0.96
			_rod(Vector3(cos(TAU * float(i) / float(n)) * h0, 0.135 + 0.675 * bt, sin(TAU * float(i) / float(n)) * h0), Vector3(cos(TAU * float(i + 1) / float(n)) * h1, 0.135 + 0.675 * bt, sin(TAU * float(i + 1) / float(n)) * h1), 0.015, ir, -1.0, 5)
	for i: int in range(n):
		_rod(Vector3(cos(TAU * (float(i) + 0.5) / float(n)) * (0.216 + curve * 0.06), 0.140, sin(TAU * (float(i) + 0.5) / float(n)) * (0.216 + curve * 0.06)), Vector3(cos(TAU * (float(i) + 0.5) / float(n)) * (0.196 + curve * 0.06), 0.800, sin(TAU * (float(i) + 0.5) / float(n)) * (0.196 + curve * 0.06)), 0.017, WOOD.darkened(0.16), -1.0, 5)
	for c: int in range(4):
		var ab: float = float(c) * PI * 0.5
		_rod(Vector3(cos(ab + PI * 0.25) * 0.37, 0.082, sin(ab + PI * 0.25) * 0.37), Vector3(cos(ab + PI * 0.25) * 0.24, 0.238, sin(ab + PI * 0.25) * 0.24), 0.032, ir, 0.022, 6)
		_rod(Vector3(cos(ab) * 0.235, 0.735, sin(ab) * 0.235), Vector3(cos(ab) * 0.385, 0.892, sin(ab) * 0.385), 0.022, ir, 0.026, 5)
		_box(cos(ab) * 0.365, 0.895 + float(c % 4) * 0.0012, sin(ab) * 0.365, 0.14 if c % 2 == 1 else 0.10, 0.028 - float(c % 4) * 0.0012, 0.10 if c % 2 == 1 else 0.14, WOOD.darkened(0.16))
	_cut()
	for k: int in range(segs):
		var bt: float = (0.085 + 0.51 * float(k) / float(segs - 1)) / 0.675
		for i: int in range(n):
			var a: float = TAU * float(i) / float(n)
			var hr: float = (0.205 if (i % 2 == 0 or n < 6) else 0.192) + sin(bt * PI) * curve * 0.13 - 0.024 * bt + (0.076 if (i % 2 == 0 or n < 6) else 0.056) * sf * (1.0 + sin(bt * PI) * curve * 0.35 - 0.10 * bt) * 0.96
			_rod(Vector3(cos(a) * (hr - 0.004), 0.137 + 0.675 * bt, sin(a) * (hr - 0.004)), Vector3(cos(a) * (hr + 0.022), 0.137 + 0.675 * bt, sin(a) * (hr + 0.022)), 0.011, BRASS, -1.0, 6)
	_box(0.0, 0.070, 0.0, 0.818, 0.030, 0.818, RED.darkened(0.08))
	_box(0.0, 0.926, 0.0, 0.862, 0.020, 0.862, JADE)
	for c: int in range(4): _box(cos(float(c) * PI * 0.5) * 0.412, 0.070 + float(c % 4) * 0.0012, sin(float(c) * PI * 0.5) * 0.412, 0.34 if c % 2 == 1 else 0.018, 0.018 - float(c % 4) * 0.0012, 0.018 if c % 2 == 1 else 0.34, JADE)
	_rod(Vector3(0.0, 0.144, 0.0), Vector3(0.0, 0.151, 0.0), 0.345, BRASS, 0.345, 10)
	_rod(Vector3(0.0, 0.785, 0.0), Vector3(0.0, 0.793, 0.0), 0.330, BRASS, 0.330, 10)
	for i: int in range(n):
		var a: float = TAU * float(i) / float(n)
		var pr: float = (0.205 if (i % 2 == 0 or n < 6) else 0.192) + (0.076 if (i % 2 == 0 or n < 6) else 0.056) * sf * 1.18
		_leaf(Vector3(cos(a) * (pr + 0.015), 0.128, sin(a) * (pr + 0.015)), Vector3(cos(a) * (pr + 0.008), 0.198, sin(a) * (pr + 0.008)), Vector3(-sin(a) * 0.052, 0.0, cos(a) * 0.052), RED.darkened(0.08) if i % 2 == 0 else BRASS)
		_leaf(Vector3(cos(a) * 0.298, 0.806, sin(a) * 0.298), Vector3(cos(a) * (0.378 + curve * 0.10), 0.882, sin(a) * (0.378 + curve * 0.10)), Vector3(-sin(a) * 0.052, 0.0, cos(a) * 0.052), JADE if i % 2 == 0 else BRASS)
	_rod(Vector3(0.0, 0.680, 0.16), Vector3(0.0, 0.680, 0.428), 0.013, ir, -1.0, 5)
	_rod(Vector3(0.0, 0.618, 0.16), Vector3(0.0, 0.678, 0.365), 0.010, ir, -1.0, 5)
	_rod(Vector3(0.0, 0.658, 0.415), Vector3(0.0, 0.684, 0.415), 0.050, BRASS, 0.014, 6)
	_rod(Vector3(0.0, 0.616, 0.415), Vector3(0.0, 0.660, 0.415), 0.036, LIGHT, 0.038, 6)
	_rod(Vector3(0.0, 0.602, 0.415), Vector3(0.0, 0.618, 0.415), 0.010, BRASS, 0.040, 6)

func _make_foot_collar() -> void:
	var nb: int = clampi(bays, 1, 10)
	var nr: int = clampi(rows, 1, 8)
	var cv: float = clampf(curve, 0.0, 0.38)
	var b_dk: Color = BRASS.darkened(0.24)
	var b_lt: Color = BRASS.lightened(0.20)
	var i_lt: Color = IRON.lightened(0.16)
	var st_c: Color = CREAM.lerp(tint, 0.14)
	_rod(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.032, 0.0), 0.465, st_c, 0.452, 8)
	_rod(Vector3(0.0, 0.030, 0.0), Vector3(0.0, 0.076, 0.0), 0.448, st_c, 0.420, 8)
	_rod(Vector3(0.0, 0.072, 0.0), Vector3(0.0, 0.100, 0.0), 0.425, IRON, 0.410, 18)
	_rod(Vector3(0.0, 0.098, 0.0), Vector3(0.0, 0.132, 0.0), 0.372 + cv * 0.08, IRON, 0.352 + cv * 0.08, 18)
	for si: int in range(5):
		var u0: float = 1.0 - float(si) / 5.0
		var u1: float = 1.0 - float(si + 1) / 5.0
		_rod(Vector3(0.0, 1.0 - u0 * 0.885, 0.0), Vector3(0.0, 1.0 - u1 * 0.885, 0.0), 0.270 + 0.028 * u0 * u0 + cv * 0.135 * u0 * u0 * u0, WOOD.darkened(0.22) if si == 0 else WOOD, 0.270 + 0.028 * u1 * u1 + cv * 0.135 * u1 * u1 * u1, 16)
	var bh: float = 0.170 if nr == 1 else clampf(0.145 - float(nr - 2) * 0.014, 0.058, 0.145)
	var y_c0: float = 0.285 if nr == 1 else 0.235
	var u0c: float = (1.0 - y_c0) / 0.885
	var r_c0: float = 0.270 + 0.028 * u0c * u0c + cv * 0.135 * u0c * u0c * u0c + 0.028
	for ri: int in range(nr):
		var yc: float = y_c0 if nr == 1 else 0.235 + 0.580 * float(ri) / float(nr - 1)
		var ua: float = (1.0 - yc + bh * 0.5) / 0.885
		var ub: float = (1.0 - yc - bh * 0.5) / 0.885
		var ra: float = 0.270 + 0.028 * ua * ua + cv * 0.135 * ua * ua * ua + (0.028 if ri == 0 else 0.024)
		var rb: float = 0.270 + 0.028 * ub * ub + cv * 0.135 * ub * ub * ub + (0.028 if ri == 0 else 0.024)
		_rod(Vector3(0.0, yc - bh * 0.5, 0.0), Vector3(0.0, yc + bh * 0.5, 0.0), ra, BRASS, rb, 16)
		if ri == 0: _rod(Vector3(0.0, yc - bh * 0.5 - 0.008, 0.0), Vector3(0.0, yc - bh * 0.5 + 0.012, 0.0), ra + 0.010, b_dk, ra + 0.008, 16)
		if ri == nr - 1: _rod(Vector3(0.0, yc + bh * 0.5 - 0.012, 0.0), Vector3(0.0, yc + bh * 0.5 + 0.008, 0.0), rb + 0.008, b_dk, rb + 0.010, 16)
	_rod(Vector3(0.0, 0.916, 0.0), Vector3(0.0, 0.946, 0.0), 0.278, RED.darkened(0.18), 0.278, 16)
	_rod(Vector3(0.0, 0.944, 0.0), Vector3(0.0, 0.986, 0.0), 0.294, BRASS, 0.286, 16)
	_cut()
	var rm: float = 0.270 + 0.028 * 0.54 * 0.54 + cv * 0.135 * 0.54 * 0.54 * 0.54
	for i: int in range(nb):
		var a: float = PI * 0.5 + PI / float(nb) + float(i) * TAU / float(nb)
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		var tg: Vector3 = Vector3(-d.z, 0.0, d.x)
		_rod(d * (0.308 + cv * 0.135) + Vector3(0.0, 0.125, 0.0), d * (rm + 0.011) + Vector3(0.0, 0.522, 0.0), 0.018, b_dk, 0.016, 6)
		_rod(d * (rm + 0.011) + Vector3(0.0, 0.522, 0.0), d * 0.281 + Vector3(0.0, 0.955, 0.0), 0.016, b_dk, 0.014, 6)
		_rod(d * 0.396 + Vector3(0.0, 0.074 + float(i % 5) * 0.001, 0.0), d * 0.396 + Vector3(0.0, 0.122, 0.0), 0.038, IRON, 0.030, 6)
		_rod(d * 0.396 + Vector3(0.0, 0.105, 0.0), d * (0.382 + cv * 0.05) + Vector3(0.0, 0.185, 0.0), 0.026, IRON, 0.023, 6)
		_rod(d * (0.382 + cv * 0.05) + Vector3(0.0, 0.185, 0.0), d * (0.352 + cv * 0.07) + Vector3(0.0, 0.265, 0.0), 0.023, IRON, 0.020, 6)
		_rod(d * (0.352 + cv * 0.07) + Vector3(0.0, 0.265, 0.0), d * (r_c0 - 0.014) + Vector3(0.0, y_c0 + bh * 0.25, 0.0), 0.020, IRON, 0.018, 6)
		_rod(d * 0.386 + Vector3(0.0, 0.108, 0.0), d * (r_c0 - 0.018) + Vector3(0.0, y_c0 - bh * 0.15, 0.0), 0.015, i_lt, 0.013, 5)
		if i % (2 if nb > 5 else 1) == 0:
			_rod(d * (r_c0 - 0.006) + tg * 0.025 + Vector3(0.0, y_c0, 0.0), d * (r_c0 + 0.058) + tg * 0.025 + Vector3(0.0, y_c0, 0.0), 0.016, b_lt, 0.013, 5)
			_rod(d * (r_c0 - 0.006) - tg * 0.025 + Vector3(0.0, y_c0, 0.0), d * (r_c0 + 0.058) - tg * 0.025 + Vector3(0.0, y_c0, 0.0), 0.016, b_lt, 0.013, 5)
			_rod(d * (r_c0 + 0.042) - tg * 0.046 + Vector3(0.0, y_c0, 0.0), d * (r_c0 + 0.042) + tg * 0.046 + Vector3(0.0, y_c0, 0.0), 0.011, i_lt, 0.011, 5)
	_cut()
	var rcnt: int = clampi(nb * 3, 8, 12 if nr <= 4 else 8)
	for ri: int in range(nr):
		var yc: float = y_c0 if nr == 1 else 0.235 + 0.580 * float(ri) / float(nr - 1)
		var uc: float = (1.0 - yc) / 0.885
		var rc: float = 0.270 + 0.028 * uc * uc + cv * 0.135 * uc * uc * uc + (0.028 if ri == 0 else 0.024)
		for k: int in range(rcnt):
			var rd: Vector3 = Vector3(cos((float(k) + 0.5) * TAU / float(rcnt)), 0.0, sin((float(k) + 0.5) * TAU / float(rcnt)))
			_rod(rd * (rc - 0.010) + Vector3(0.0, yc, 0.0), rd * (rc + 0.014) + Vector3(0.0, yc, 0.0), 0.014, b_lt, 0.005, 5)
			if ri == 0 and nr <= 4 and sin(float(k) * TAU / float(rcnt)) < 0.92:
				var r2: Vector3 = Vector3(cos(float(k) * TAU / float(rcnt)), 0.0, sin(float(k) * TAU / float(rcnt)))
				_rod(r2 * (rc - 0.007) + Vector3(0.0, yc - bh * 0.28, 0.0), r2 * (rc + 0.015) + Vector3(0.0, yc - bh * 0.28, 0.0), 0.012, b_lt, 0.004, 5)
	var acnt: int = clampi(nb * 2, 4, 10)
	for k: int in range(acnt):
		var aa: float = PI * 0.5 + PI / float(nb) + (float(k) + 0.5) * TAU / float(acnt)
		_rod(Vector3(cos(aa) * 0.396, 0.092, sin(aa) * 0.396), Vector3(cos(aa) * 0.396, 0.120, sin(aa) * 0.396), 0.022, i_lt, 0.013, 6)
		if k < nb:
			var fa: float = PI * 0.5 + PI / float(nb) + float(k) * TAU / float(nb)
			_rod(Vector3(cos(fa) * 0.285, 0.950, sin(fa) * 0.285), Vector3(cos(fa) * 0.285, 0.996, sin(fa) * 0.285), 0.015, b_lt, 0.006, 5)
	var ph: float = minf(0.070, bh * 0.85)
	_box(0.0, y_c0, r_c0 + 0.004, 0.138, ph, 0.026, b_dk)
	_box(0.0, y_c0, r_c0 + 0.009, 0.110, ph * 0.66, 0.020, JADE)
	_rod(Vector3(-0.056, y_c0, r_c0 + 0.010), Vector3(-0.056, y_c0, r_c0 + 0.026), 0.008, b_lt, 0.003, 5)
	_rod(Vector3(0.056, y_c0, r_c0 + 0.010), Vector3(0.056, y_c0, r_c0 + 0.026), 0.008, b_lt, 0.003, 5)

func _make_lintel_gate() -> void:
	var rn: int = maxi(6, mini(12, bays * 2))
	for k in 2:
		var s: float = -1.0 if k == 0 else 1.0
		_box(s * 0.34, 0.0225, 0.0, 0.115, 0.045, 0.58, CREAM)
		_box(s * 0.34, 0.07, 0.0, 0.092, 0.056, 0.46, CREAM)
		_box(s * 0.424, 0.022, 0.0, 0.068, 0.04, 0.42, CREAM)
		_box(s * 0.424, 0.075, 0.0, 0.052, 0.078, 0.36, CREAM)
		_box(s * 0.34, 0.445, 0.0, 0.068, 0.71, 0.32, WOOD)
		_box(s * 0.34, 0.79, 0.0, 0.09, 0.038, 0.428, RED)
		_rod(Vector3(s * 0.424, 0.105, 0.0), Vector3(s * 0.348, 0.46, 0.0), 0.011, WOOD, 0.01, 6)
		_rod(Vector3(s * 0.322, 0.515, 0.0), Vector3(s * 0.205, 0.618, 0.0), 0.011, RED, 0.01, 6)
		_rod(Vector3(s * 0.356, 0.585, 0.0), Vector3(s * 0.442, 0.728, 0.0), 0.011, RED, 0.01, 6)
		for f in 2:
			var sz: float = -1.0 if f == 0 else 1.0
			_rod(Vector3(s * 0.34, 0.048, sz * 0.27), Vector3(s * 0.34, 0.255, sz * 0.14), 0.016, CREAM, 0.012, 6)
	_box(0.0, 0.625, 0.0, 0.80, 0.042, 0.26, WOOD)
	_box(0.0, 0.752, 0.0, 0.90, 0.072, 0.34, WOOD)
	_box(0.0, 0.816, 0.0, 0.89, 0.038, 0.42, RED)
	var dt: Vector3 = Vector3(0.0, -0.026, 0.0)
	for i in rn:
		var x0: float = -0.48 + 0.96 * float(i) / float(rn)
		var x1: float = -0.48 + 0.96 * float(i + 1) / float(rn)
		var r0: Vector3 = Vector3(x0, 0.892 + curve * 0.17 * (x0 / 0.48) * (x0 / 0.48), 0.0)
		var r1: Vector3 = Vector3(x1, 0.892 + curve * 0.17 * (x1 / 0.48) * (x1 / 0.48), 0.0)
		_rod(r0 + Vector3(0.0, 0.012, 0.0), r1 + Vector3(0.0, 0.012, 0.0), 0.015, TILE, 0.015, 6)
		for f in 2:
			var sz: float = -1.0 if f == 0 else 1.0
			var a0: Vector3 = r0 if sz > 0.0 else r1
			var a1: Vector3 = r1 if sz > 0.0 else r0
			var b0: Vector3 = Vector3(a0.x, a0.y - 0.092, sz * 0.46)
			var b1: Vector3 = Vector3(a1.x, a1.y - 0.092, sz * 0.46)
			_quad(a0, a1, b1, b0, TILE)
			_quad(b0, b1, b1 + dt, b0 + dt, WOOD)
			_quad(b0 + dt, b1 + dt, a1 + dt, a0 + dt, WOOD)
			if (i == 0 and sz > 0.0) or (i == rn - 1 and sz < 0.0): _quad(a0, b0, b0 + dt, a0 + dt, WOOD)
			if (i == rn - 1 and sz > 0.0) or (i == 0 and sz < 0.0): _quad(b1, a1, a1 + dt, b1 + dt, WOOD)
	_cut()
	for i in bays + 1:
		var mx: float = -0.31 + 0.62 * float(i) / float(bays)
		_box(mx, 0.681, 0.0, 0.014, 0.082, 0.14, RED)
		_box(mx, 0.788, 0.0, 0.028, 0.028, 0.48, RED if i == 0 or i == bays else tint)
		if i < bays:
			var nx: float = -0.31 + 0.62 * float(i + 1) / float(bays)
			_rod(Vector3(mx, 0.652, 0.0), Vector3(0.5 * (mx + nx), 0.71, 0.0), 0.005, tint, 0.005, 4)
			_rod(Vector3(0.5 * (mx + nx), 0.71, 0.0), Vector3(nx, 0.652, 0.0), 0.005, tint, 0.005, 4)
	for j in rows: _box(0.0, 0.646 + 0.07 * float(j + 1) / float(rows + 1), 0.0, 0.62, 0.01, 0.11, WOOD)
	for i in rn + 1:
		var rx: float = -0.48 + 0.96 * float(i) / float(rn)
		var ry: float = 0.892 + curve * 0.17 * (rx / 0.48) * (rx / 0.48)
		for f in 2:
			var sz: float = -1.0 if f == 0 else 1.0
			_rod(Vector3(rx, ry + 0.006, sz * 0.014), Vector3(rx, ry - 0.086, sz * 0.455), 0.01, TILE, 0.01, 5)
			_rod(Vector3(rx, ry - 0.098, sz * 0.34), Vector3(rx, ry - 0.122, sz * 0.468), 0.008, WOOD, 0.008, 4)
	for k in 2:
		var s: float = -1.0 if k == 0 else 1.0
		_box(s * 0.34, 0.625, 0.0, 0.084, 0.052, 0.38, RED)
		_rod(Vector3(s * 0.34, 0.625, -0.22), Vector3(s * 0.34, 0.625, 0.22), 0.009, WOOD, 0.009, 4)
		_rod(Vector3(s * 0.34, 0.752, -0.21), Vector3(s * 0.34, 0.752, 0.21), 0.01, WOOD, 0.01, 4)
	_cut()
	_drum(0.90, 0.918, 0.022, 8, BRASS)
	_drum(0.918, 0.94, 0.014, 8, JADE)
	_drum(0.94, 0.962, 0.021, 8, BRASS)
	_drum(0.962, 0.988, 0.007, 8, BRASS)
	for f in 2:
		var sz: float = -1.0 if f == 0 else 1.0
		_box(0.0, 0.752, sz * 0.18, 0.22, 0.068, 0.044, RED)
		_box(0.0, 0.752, sz * 0.194, 0.18, 0.048, 0.036, JADE)
		_rod(Vector3(-0.045, 0.752, sz * 0.215), Vector3(0.045, 0.752, sz * 0.215), 0.005, BRASS, 0.005, 4)
	for i in rn + 1:
		var dx: float = -0.48 + 0.96 * float(i) / float(rn)
		var dy: float = 0.892 + curve * 0.17 * (dx / 0.48) * (dx / 0.48) - 0.105
		for f in 2: _rod(Vector3(dx, dy, (-1.0 if f == 0 else 1.0) * 0.452), Vector3(dx, dy, (-1.0 if f == 0 else 1.0) * 0.478), 0.009, CREAM, 0.009, 5)
	for k in 2:
		var s: float = -1.0 if k == 0 else 1.0
		var ey: float = 0.892 + curve * 0.17 * (0.468 / 0.48) * (0.468 / 0.48)
		_box(s * 0.34, 0.115, 0.0, 0.076, 0.024, 0.35, BRASS)
		_box(s * 0.45, 0.752, 0.0, 0.028, 0.084, 0.365, BRASS)
		_rod(Vector3(s * 0.468, ey + 0.008, 0.0), Vector3(s * 0.478, ey + 0.038, 0.0), 0.012, BRASS, 0.005, 6)
		_leaf(Vector3(s * 0.466, ey + 0.014, 0.0), Vector3(s * 0.482, ey + 0.04, 0.0), Vector3(0.0, 0.0, 0.018), BRASS)
		_rod(Vector3(s * 0.355, 0.585, 0.14), Vector3(s * 0.425, 0.585, 0.28), 0.007, IRON, 0.006, 6)
		_rod(Vector3(s * 0.355, 0.525, 0.14), Vector3(s * 0.405, 0.585, 0.24), 0.006, IRON, 0.005, 5)
		_rod(Vector3(s * 0.425, 0.585, 0.28), Vector3(s * 0.425, 0.55, 0.28), 0.004, IRON, 0.004, 4)
		_box(s * 0.425, 0.542, 0.28, 0.044, 0.018, 0.2, BRASS)
		_box(s * 0.425, 0.5, 0.28, 0.038, 0.066, 0.175, LIGHT)
		_box(s * 0.425, 0.458, 0.28, 0.042, 0.018, 0.19, RED)
		_rod(Vector3(s * 0.425, 0.45, 0.28), Vector3(s * 0.425, 0.398, 0.28), 0.007, RED, 0.002, 5)
		_rod(Vector3(s * 0.468, ey - 0.118, 0.44), Vector3(s * 0.468, ey - 0.165, 0.44), 0.004, BRASS, 0.002, 4)
		_leaf(Vector3(s * 0.468, ey - 0.16, 0.44), Vector3(s * 0.468, ey - 0.195, 0.44), Vector3(0.008, 0.0, 0.0), BRASS)
