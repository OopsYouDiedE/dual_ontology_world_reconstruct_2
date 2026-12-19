@tool
extends "res://world/structure/StreetWorkshop.gd"

func _construct(kind: String) -> void:
	match kind:
		"SpiralStair": _make_spiral_stair()
		"CurvedFlight": _make_curved_flight()
		"StairCabinet": _make_stair_cabinet()
		"Landing": _make_landing()
		"ServiceLadder": _make_service_ladder()
		"StairWell": _make_stair_well()
		"StoneFlight": _make_stone_flight()
		"BalconyRail": _make_balcony_rail()
		_: push_error("Unknown member: " + kind)

func _make_spiral_stair() -> void:
	var cv: float = clampf(curve, 0.0, 0.38)
	var n: int = 8 + clampi(bays, 1, 10) + clampi(rows, 1, 8)
	var dy: float = 0.668 / float(n)
	var da: float = TAU * (0.76 + float(clampi(bays, 1, 10)) * 0.035) / float(n)
	var pts: Array[Vector3] = []
	_drum(0.0, 0.022, 0.455, 20, TILE)
	_drum(0.022, 0.072, 0.130, 12, IRON)
	_drum(0.072, 0.840, 0.068, 12, IRON)
	for i: int in range(n + 3):
		var s0: float = 1.822 + (float(i) * da if i < n else float(n) * da + float(i - n) * 0.314)
		var r1: float = 0.410 if i >= n else 0.385 + cv * 0.12 * maxf(0.0, 1.0 - float(i) / float(n) * 2.4) + cv * 0.05 * sin(float(i) / float(n) * PI)
		var yt: float = 0.690 if i >= n else 0.022 + float(i + 1) * dy
		var yb: float = 0.654 if i >= n else (0.022 if i == 0 else yt - 0.018)
		var c0: Vector3 = Vector3(cos(s0), 0.0, sin(s0))
		var c1: Vector3 = Vector3(cos(s0 + (da * 1.10 if i < n else 0.314)), 0.0, sin(s0 + (da * 1.10 if i < n else 0.314)))
		pts.append(c0 * (r1 - 0.014) + Vector3(0.0, yt, 0.0))
		if i == n + 2:
			pts.append(c1 * (r1 - 0.014) + Vector3(0.0, yt, 0.0))
		_quad(c0 * 0.058 + Vector3(0.0, yt, 0.0), c0 * r1 + Vector3(0.0, yt, 0.0), c1 * r1 + Vector3(0.0, yt, 0.0), c1 * 0.058 + Vector3(0.0, yt, 0.0), WOOD)
		_quad(c0 * 0.058 + Vector3(0.0, yb, 0.0), c1 * 0.058 + Vector3(0.0, yb, 0.0), c1 * r1 + Vector3(0.0, yb, 0.0), c0 * r1 + Vector3(0.0, yb, 0.0), CREAM if i >= n else WOOD)
		_quad(c1 * r1 + Vector3(0.0, yb, 0.0), c1 * r1 + Vector3(0.0, yt, 0.0), c0 * r1 + Vector3(0.0, yt, 0.0), c0 * r1 + Vector3(0.0, yb, 0.0), CREAM if i >= n else WOOD)
		_quad(c0 * r1 + Vector3(0.0, yb, 0.0), c0 * r1 + Vector3(0.0, yt, 0.0), c0 * 0.058 + Vector3(0.0, yt, 0.0), c0 * 0.058 + Vector3(0.0, yb, 0.0), CREAM if i >= n else WOOD)
		_quad(c1 * 0.058 + Vector3(0.0, yb, 0.0), c1 * 0.058 + Vector3(0.0, yt, 0.0), c1 * r1 + Vector3(0.0, yt, 0.0), c1 * r1 + Vector3(0.0, yb, 0.0), CREAM if i >= n else WOOD)
	_cut()
	_drum(0.022, 0.036, 0.148, 12, BRASS)
	_drum(0.618, 0.654, 0.102, 12, IRON)
	_drum(0.822, 0.848, 0.088, 12, BRASS)
	for i: int in range(pts.size()):
		var p: Vector3 = pts[i]
		_rod(Vector3(p.x, 0.022 if i == 0 else p.y - (0.036 if i >= n else 0.014), p.z), p + Vector3(0.0, 0.256 if i == 0 or i == pts.size() - 1 else 0.220, 0.0), 0.018 if i == 0 or i == pts.size() - 1 else 0.008, IRON, -1, 6 if i == 0 or i == pts.size() - 1 else 5)
		_rod(Vector3(p.x, 0.0, p.z).normalized() * 0.058 + Vector3(0.0, maxf(0.030, p.y - (0.070 if i >= n else dy * 0.95)), 0.0), p - Vector3(0.0, 0.036 if i >= n else 0.016, 0.0), 0.0085, IRON, -1, 5)
		if i > 0:
			_rod(pts[i - 1] - Vector3(0.0, 0.036 if i - 1 >= n else 0.016, 0.0), p - Vector3(0.0, 0.036 if i >= n else 0.016, 0.0), 0.013, IRON, -1, 5)
			_rod(pts[i - 1] + Vector3(0.0, 0.220, 0.0), p + Vector3(0.0, 0.220, 0.0), 0.0155, RED, -1, 6)
	_cut()
	_drum(0.036, 0.056, 0.138, 12, JADE)
	_drum(0.340, 0.365, 0.080, 12, tint)
	_drum(0.848, 0.872, 0.048, 10, CREAM)
	_rod(Vector3(0.0, 0.872, 0.0), Vector3(0.0, 0.938, 0.0), 0.046, LIGHT, 0.034, 8)
	_rod(Vector3(0.0, 0.934, 0.0), Vector3(0.0, 0.964, 0.0), 0.078, BRASS, 0.016, 8)
	_rod(Vector3(0.0, 0.964, 0.0), Vector3(0.0, 0.990, 0.0), 0.014, BRASS, 0.002, 6)
	for k: int in range(6):
		_leaf(Vector3(cos(float(k) * 1.0472) * 0.056, 0.846, sin(float(k) * 1.0472) * 0.056), Vector3(cos(float(k) * 1.0472) * 0.104, 0.870, sin(float(k) * 1.0472) * 0.104), Vector3(-sin(float(k) * 1.0472), 0.0, cos(float(k) * 1.0472)) * 0.024, JADE)
	for i: int in range(pts.size()):
		if i < n:
			_rod(Vector3(pts[i].x, 0.0, pts[i].z).normalized() * 0.068 + Vector3(0.0, pts[i].y + 0.002, 0.0), pts[i] + Vector3(pts[i].x, 0.0, pts[i].z).normalized() * 0.014 + Vector3(0.0, 0.002, 0.0), 0.0045, BRASS, -1, 4)
		if i > 0:
			_rod(pts[i - 1] + Vector3(0.0, 0.105, 0.0), pts[i] + Vector3(0.0, 0.105, 0.0), 0.0045, BRASS, -1, 4)
			_leaf((pts[i - 1] + pts[i]) * 0.5 + Vector3(0.0, 0.105, 0.0), (pts[i - 1] + pts[i]) * 0.5 + Vector3(0.0, 0.206, 0.0), (pts[i] - pts[i - 1]).normalized() * 0.024, JADE if i >= n else BRASS)

func _make_curved_flight() -> void:
	var n: int = clampi(bays * 2 + rows + 1, 7, 12)
	var cx0: float = -curve * 0.30
	var pts: Array[Vector3] = []
	var nrm: Array[Vector3] = []
	var sof: Array[float] = []
	for i: int in range(n + 1):
		var t: float = float(i) / float(n)
		pts.append(Vector3(curve * (0.72 * pow(sin(PI * t), 2.0) - 0.30), lerpf(0.04, 0.72, t), lerpf(0.36, -0.34, t)))
		nrm.append(Vector3(0.70, 0.0, curve * 0.72 * PI * sin(2.0 * PI * t)).normalized())
		sof.append(maxf(0.0, 0.71 * t - 0.03 - 0.02 * pow(2.0 * t - 1.0, 2.0)))
	_box(cx0, 0.02, 0.405, 0.56, 0.04, 0.15, TILE)
	_box(cx0, 0.70, -0.405, 0.56, 0.08, 0.15, CREAM)
	for s: int in [-1, 1]:
		_box(cx0 + float(s) * 0.235, 0.33, -0.405, 0.09, 0.66, 0.13, CREAM)
		_box(cx0 + float(s) * 0.235, 0.04, -0.405, 0.12, 0.08, 0.15, TILE)
		_box(cx0 + float(s) * 0.235, 0.14, 0.405, 0.085, 0.20, 0.11, CREAM)
	for i: int in range(n):
		var a: Vector3 = pts[i] - nrm[i] * 0.195
		var b: Vector3 = pts[i] + nrm[i] * 0.195
		var c: Vector3 = pts[i + 1] + nrm[i + 1] * 0.195
		var d: Vector3 = pts[i + 1] - nrm[i + 1] * 0.195
		_quad(a, b, Vector3(b.x, c.y, b.z), Vector3(a.x, d.y, a.z), CREAM.darkened(0.07))
		_quad(Vector3(a.x, d.y, a.z), Vector3(b.x, c.y, b.z), c, d, CREAM)
		_quad(Vector3(b.x, sof[i], b.z), Vector3(a.x, sof[i], a.z), Vector3(d.x, sof[i + 1], d.z), Vector3(c.x, sof[i + 1], c.z), TILE)
		_quad(Vector3(d.x, sof[i + 1], d.z), Vector3(a.x, sof[i], a.z), Vector3(a.x, d.y, a.z), d, CREAM.darkened(0.07))
		_quad(Vector3(b.x, sof[i], b.z), Vector3(c.x, sof[i + 1], c.z), c, Vector3(b.x, c.y, b.z), CREAM.darkened(0.07))
	_cut()
	for s: int in [-1, 1]:
		_box(cx0 + float(s) * 0.235, 0.635, -0.405, 0.11, 0.05, 0.15, TILE)
		_box(cx0 + float(s) * 0.235, 0.795, -0.405, 0.085, 0.11, 0.14, CREAM)
		_rod(Vector3(cx0 + float(s) * 0.19, 0.44, -0.35), Vector3(pts[n - 1].x, maxf(0.012, sof[n - 1] - 0.008), pts[n - 1].z) + nrm[n - 1] * (float(s) * 0.16), 0.012, IRON, -1, 4)
	for j: int in range(6):
		_rod(Vector3(cx0 + lerpf(-0.19, 0.19, float(j) / 6.0), 0.50 + 0.145 * sin(PI * float(j) / 6.0), -0.355), Vector3(cx0 + lerpf(-0.19, 0.19, float(j + 1) / 6.0), 0.50 + 0.145 * sin(PI * float(j + 1) / 6.0), -0.355), 0.016, TILE, -1, 4)
	for i: int in range(n):
		for s: int in [-1, 1]:
			var m0: Vector3 = Vector3(pts[i].x, minf(0.76, pts[i].y + 0.045 + 0.34 / float(n)), pts[i].z) + nrm[i] * (float(s) * 0.214)
			var m1: Vector3 = Vector3(pts[i + 1].x, minf(0.76, pts[i + 1].y + 0.045 + 0.34 / float(n)), pts[i + 1].z) + nrm[i + 1] * (float(s) * 0.214)
			_rod(m0 - Vector3.UP * 0.02, m1 - Vector3.UP * 0.02, 0.023, tint, -1, 4)
			_rod(Vector3(pts[i].x, maxf(0.012, sof[i] - 0.008), pts[i].z) + nrm[i] * (float(s) * 0.16), Vector3(pts[i + 1].x, maxf(0.012, sof[i + 1] - 0.008), pts[i + 1].z) + nrm[i + 1] * (float(s) * 0.16), 0.012, IRON, -1, 4)
			_rod(m0 + Vector3.UP * 0.09, m1 + Vector3.UP * 0.09, 0.013, WOOD, -1, 6)
			_rod(m0 + Vector3.UP * 0.045, m1 + Vector3.UP * 0.045, 0.006, BRASS, -1, 4)
			_rod((m0 + m1) * 0.5, (m0 + m1) * 0.5 + Vector3.UP * 0.09, 0.006, IRON, -1, 4)
	_cut()
	_box(cx0, 0.636, -0.348, 0.056, 0.056, 0.032, RED)
	for k: int in range(4):
		var lp: Vector3 = Vector3(cx0 + (-0.235 if k % 2 == 0 else 0.235), 0.24 if k < 2 else 0.85, 0.405 if k < 2 else -0.405)
		_box(lp.x, 0.13 if k < 2 else 0.36, 0.463 if k < 2 else -0.336, 0.052, 0.068, 0.014, JADE)
		_rod(lp, lp + Vector3.UP * 0.072, 0.022, LIGHT, 0.024, 6)
		_rod(lp + Vector3.UP * 0.072, lp + Vector3.UP * 0.105, 0.045, TILE, 0.010, 4)

func _make_stair_cabinet() -> void:
	var n: int = clampi(bays, 1, 10)
	var r: int = clampi(rows, 1, 8)
	var cv: float = clampf(curve, 0.0, 0.38)
	var w: float = 0.90 / float(n)
	_box(0.0, 0.03, -0.02, 0.92, 0.06, 0.70, TILE)
	_box(0.0, 0.07, -0.015, 0.94, 0.02, 0.74, WOOD)
	for i in range(n):
		var sx: float = -0.45 + (float(i) + 0.5) * w
		var bow: float = sin((float(i) + 0.5) / float(n) * PI) * cv * 0.08
		var ty: float = 0.08 + 0.68 * (float(i + 1) / float(n) + cv * 0.12 * sin(float(i + 1) / float(n) * PI))
		var bh: float = ty - 0.108
		_box(sx, 0.08 + bh * 0.5, -0.02 + bow * 0.4, w - 0.006, bh, 0.70, tint)
		_box(sx, ty - 0.014, 0.01 + bow * 0.6, w + 0.006, 0.028, 0.80, WOOD)
		_box(sx, 0.08 + bh * 0.5, -0.374 + bow * 0.4, w - 0.018, bh - 0.016, 0.024, CREAM.lerp(WOOD, 0.2))
		for j in range(maxi(1, int(round(float(r * (i + 1)) / float(n))))):
			_box(sx, 0.08 + (float(j) + 0.5) * (bh / float(maxi(1, int(round(float(r * (i + 1)) / float(n)))))), 0.342 + bow * 0.4, w - 0.028, bh / float(maxi(1, int(round(float(r * (i + 1)) / float(n))))) - 0.020, 0.030, RED.lerp(WOOD, 0.22) if (i + j) % 2 == 0 else CREAM.lerp(WOOD, 0.15))
	_cut()
	_box(-0.458, 0.04 + (0.08 + 0.68 * (1.0 / float(n) + cv * 0.12 * sin(PI / float(n))) - 0.028) * 0.5, -0.02, 0.024, 0.68 * (1.0 / float(n) + cv * 0.12 * sin(PI / float(n))) - 0.028, 0.70, WOOD)
	_box(0.458, 0.406, -0.02, 0.024, 0.652, 0.70, WOOD)
	for i in range(n + 1):
		var bt: float = float(i) / float(n)
		var pt: float = float(mini(i + 1, n)) / float(n)
		var y1: float = 0.08 + 0.68 * (pt + cv * 0.12 * sin(pt * PI))
		var px: float = -0.44 + bt * 0.88
		_box(-0.45 + bt * 0.90, 0.026 + y1 * 0.5, 0.340 + sin(bt * PI) * cv * 0.032, 0.022, y1 - 0.108, 0.036, WOOD)
		_rod(Vector3(px, 0.08 + 0.68 * (maxf(bt, 1.0 / float(n)) + cv * 0.12 * sin(maxf(bt, 1.0 / float(n)) * PI)), -0.335), Vector3(px, y1 + 0.145, -0.335), 0.015, WOOD, 0.013, 8)
		if i < n:
			var s1: float = 0.225 + 0.68 * (float(mini(i + 2, n)) / float(n) + cv * 0.12 * sin(float(mini(i + 2, n)) / float(n) * PI))
			_rod(Vector3(px, y1 + 0.145, -0.335), Vector3(px + 0.88 / float(n), s1, -0.335), 0.014, WOOD, -1, 8)
			_rod(Vector3(px, y1 + 0.073, -0.335), Vector3(px + 0.88 / float(n), s1 - 0.072, -0.335), 0.008, IRON, -1, 8)
			_rod(Vector3(px + 0.44 / float(n), y1, -0.335), Vector3(px + 0.44 / float(n), (y1 + 0.145 + s1) * 0.5, -0.335), 0.008, CREAM, -1, 8)
			_quad(Vector3(-0.45 + pt * 0.90, y1 - 0.055, -0.392), Vector3(-0.45 + bt * 0.90, maxf(0.08, 0.025 + 0.68 * (bt + cv * 0.12 * sin(bt * PI))), -0.392), Vector3(-0.45 + bt * 0.90, 0.08 + 0.68 * (bt + cv * 0.12 * sin(bt * PI)), -0.392), Vector3(-0.45 + pt * 0.90, y1, -0.392), IRON.lerp(WOOD, 0.5))
	_cut()
	_box(0.474, 0.41, -0.02, 0.014, 0.16, 0.16, JADE)
	for k in range(4):
		_box(-0.455 if k % 2 == 0 else 0.455, 0.03, 0.325 if k < 2 else -0.365, 0.024, 0.06, 0.024, IRON)
	_rod(Vector3(0.44, 0.902, -0.335), Vector3(0.44, 0.958, -0.335), 0.024, LIGHT, 0.024, 8)
	_rod(Vector3(0.44, 0.955, -0.335), Vector3(0.44, 0.992, -0.335), 0.038, TILE, 0.004, 8)
	for i in range(n):
		var sx: float = -0.45 + (float(i) + 0.5) * w
		var bow: float = sin((float(i) + 0.5) / float(n) * PI) * cv * 0.08
		var ty: float = 0.08 + 0.68 * (float(i + 1) / float(n) + cv * 0.12 * sin(float(i + 1) / float(n) * PI))
		_rod(Vector3(-0.44 + float(i) * (0.88 / float(n)), ty + 0.140, -0.335), Vector3(-0.44 + float(i) * (0.88 / float(n)), ty + 0.175, -0.335), 0.020, BRASS, 0.006, 8)
		_box(sx, ty - 0.014, 0.413 + bow * 0.6, minf(0.06, w * 0.34), 0.020, 0.014, JADE)
		_tri(Vector3(sx - w * 0.5 + 0.012, ty - 0.062, 0.352 + bow * 0.4), Vector3(sx - w * 0.5 + 0.012, ty - 0.028, 0.352 + bow * 0.4), Vector3(sx - w * 0.5 + 0.012, ty - 0.028, 0.406 + bow * 0.6), WOOD)
		_leaf(Vector3(sx + w * 0.5 - 0.012, ty - 0.062, 0.352 + bow * 0.4), Vector3(sx + w * 0.5 - 0.012, ty - 0.028, 0.404 + bow * 0.6), Vector3(0.012, 0.0, 0.0), RED)
		for j in range(maxi(1, int(round(float(r * (i + 1)) / float(n))))):
			_rod(Vector3(sx - minf(0.032, w * 0.25), 0.08 + (float(j) + 0.5) * ((ty - 0.108) / float(maxi(1, int(round(float(r * (i + 1)) / float(n)))))), 0.362 + bow * 0.4), Vector3(sx + minf(0.032, w * 0.25), 0.08 + (float(j) + 0.5) * ((ty - 0.108) / float(maxi(1, int(round(float(r * (i + 1)) / float(n)))))), 0.362 + bow * 0.4), 0.008, BRASS, -1, 8)

func _make_landing() -> void:
	_box(0.0, 0.02, 0.0, 0.80, 0.04, 0.80, tint)
	_box(0.0, 0.11, 0.0, 0.74, 0.14, 0.74, TILE)
	_box(0.0, 0.21, 0.0, 0.94, 0.06, 0.94, CREAM)
	_box(0.0, 0.246, 0.0, 0.68, 0.012, 0.68, RED)
	_drum(0.252, 0.264, 0.23, 18, JADE)
	for w: int in range(2):
		_box(0.0 if w == 0 else -0.415, 0.27, -0.415 if w == 0 else 0.0, 0.734 if w == 0 else 0.084, 0.06, 0.084 if w == 0 else 0.734, CREAM)
		_box(0.05 if w == 0 else 0.445, 0.247, 0.445 if w == 0 else 0.05, 0.62 if w == 0 else 0.05, 0.014, 0.05 if w == 0 else 0.62, WOOD)
	for ci: int in range(4):
		var sx: float = -0.415 if ci < 2 else 0.415
		var sz: float = -0.415 if ci % 2 == 0 else 0.415
		var nh: float = 0.58 if ci == 0 else (0.10 if ci == 3 else 0.52)
		_box(sx, 0.09, sz, 0.13, 0.18, 0.13, CREAM)
		_box(sx, 0.24 + nh * 0.5, sz, 0.096, nh, 0.096, WOOD if ci < 3 else CREAM)
		_box(sx, 0.256 + nh, sz, 0.122, 0.032, 0.122, CREAM)
	_cut()
	for w: int in range(4):
		var s: float = -0.395 if w < 2 else 0.395
		_box(0.0 if w % 2 == 0 else s, 0.155, s if w % 2 == 0 else 0.0, 0.70 if w % 2 == 0 else 0.05, 0.05, 0.05 if w % 2 == 0 else 0.70, WOOD)
	for i: int in range(bays):
		var um: float = (float(i) + 0.5) / float(bays)
		var ym: float = 0.71 + sin(um * PI) * curve * 0.16
		var bm: float = sin(um * PI) * curve * 0.08
		for w: int in range(2):
			_rod(Vector3(-0.375 + float(i) / float(bays) * 0.75, 0.71 + sin(float(i) / float(bays) * PI) * curve * 0.16, -0.415) if w == 0 else Vector3(-0.415, 0.71 + sin(float(i) / float(bays) * PI) * curve * 0.16, -0.375 + float(i) / float(bays) * 0.75), Vector3(-0.375 + float(i + 1) / float(bays) * 0.75, 0.71 + sin(float(i + 1) / float(bays) * PI) * curve * 0.16, -0.415) if w == 0 else Vector3(-0.415, 0.71 + sin(float(i + 1) / float(bays) * PI) * curve * 0.16, -0.375 + float(i + 1) / float(bays) * 0.75), 0.026, WOOD, -1, 8)
			_rod(Vector3(-0.375 + um * 0.75, 0.30, -0.415) if w == 0 else Vector3(-0.415, 0.30, -0.375 + um * 0.75), Vector3(-0.375 + um * 0.75, (ym + 0.30) * 0.5, -0.415 - bm) if w == 0 else Vector3(-0.415 - bm, (ym + 0.30) * 0.5, -0.375 + um * 0.75), 0.011, IRON, -1, 6)
			_rod(Vector3(-0.375 + um * 0.75, (ym + 0.30) * 0.5, -0.415 - bm) if w == 0 else Vector3(-0.415 - bm, (ym + 0.30) * 0.5, -0.375 + um * 0.75), Vector3(-0.375 + um * 0.75, ym, -0.415) if w == 0 else Vector3(-0.415, ym, -0.375 + um * 0.75), 0.011, IRON, -1, 6)
			_rod(Vector3(-0.28 + um * 0.56, 0.04, 0.36) if w == 0 else Vector3(0.36, 0.04, -0.28 + um * 0.56), Vector3(-0.28 + um * 0.56, 0.18, 0.455) if w == 0 else Vector3(0.455, 0.18, -0.28 + um * 0.56), 0.017, WOOD, 0.012, 6)
	for r: int in range(rows):
		var v: float = float(r + 1) / float(rows + 1)
		for s: int in range(3):
			_rod(Vector3(-0.375 + float(s) / 3.0 * 0.75, 0.32 + v * (0.35 + sin(float(s) / 3.0 * PI) * curve * 0.16), -0.415 - sin(v * PI) * sin(float(s) / 3.0 * PI) * curve * 0.08), Vector3(-0.375 + float(s + 1) / 3.0 * 0.75, 0.32 + v * (0.35 + sin(float(s + 1) / 3.0 * PI) * curve * 0.16), -0.415 - sin(v * PI) * sin(float(s + 1) / 3.0 * PI) * curve * 0.08), 0.009, IRON, -1, 6)
			_rod(Vector3(-0.415 - sin(v * PI) * sin(float(s) / 3.0 * PI) * curve * 0.08, 0.32 + v * (0.35 + sin(float(s) / 3.0 * PI) * curve * 0.16), -0.375 + float(s) / 3.0 * 0.75), Vector3(-0.415 - sin(v * PI) * sin(float(s + 1) / 3.0 * PI) * curve * 0.08, 0.32 + v * (0.35 + sin(float(s + 1) / 3.0 * PI) * curve * 0.16), -0.375 + float(s + 1) / 3.0 * 0.75), 0.009, IRON, -1, 6)
	_cut()
	_drum(0.264, 0.272, 0.13, 16, BRASS)
	_drum(0.272, 0.278, 0.075, 16, RED)
	_box(-0.415, 0.916, -0.415, 0.068, 0.072, 0.068, LIGHT)
	_rod(Vector3(-0.415, 0.974, -0.415), Vector3(-0.415, 0.996, -0.415), 0.012, BRASS, 0.002, 8)
	for ci: int in range(4):
		var ang: float = float(ci) * PI * 0.5
		_rod(Vector3(-0.415 + cos(ang + 0.7854) * 0.052, 0.878, -0.415 + sin(ang + 0.7854) * 0.052), Vector3(-0.415 + cos(ang + 0.7854) * 0.052, 0.948, -0.415 + sin(ang + 0.7854) * 0.052), 0.006, IRON, -1, 4)
		_tri(Vector3(-0.415 + cos(ang + 2.3562) * 0.060, 0.944, -0.415 + sin(ang + 2.3562) * 0.060), Vector3(-0.415 + cos(ang + 0.7854) * 0.060, 0.944, -0.415 + sin(ang + 0.7854) * 0.060), Vector3(-0.415, 0.978, -0.415), TILE)
		_leaf(Vector3(cos(ang) * 0.075, 0.270, sin(ang) * 0.075), Vector3(cos(ang) * 0.220, 0.267, sin(ang) * 0.220), Vector3(-sin(ang) * 0.022, 0.0, cos(ang) * 0.022), BRASS)
		_rod(Vector3(-0.415 if ci < 2 else 0.415, 0.852 if ci == 0 else (0.372 if ci == 3 else 0.792), -0.415 if ci % 2 == 0 else 0.415), Vector3(-0.415 if ci < 2 else 0.415, 0.880 if ci == 0 else (0.402 if ci == 3 else 0.872), -0.415 if ci % 2 == 0 else 0.415), 0.032 if ci == 0 else (0.036 if ci == 3 else 0.028), BRASS, 0.022 if ci == 0 else (0.014 if ci == 3 else 0.004), 8)
	for i: int in range(bays):
		var um: float = (float(i) + 0.5) / float(bays)
		_leaf(Vector3(-0.375 + um * 0.75, (0.71 + sin(um * PI) * curve * 0.16 + 0.30) * 0.5 - 0.038, -0.415 - sin(um * PI) * curve * 0.08), Vector3(-0.375 + um * 0.75, (0.71 + sin(um * PI) * curve * 0.16 + 0.30) * 0.5 + 0.038, -0.415 - sin(um * PI) * curve * 0.08), Vector3(0.10 / float(bays), 0.0, 0.0), JADE)
		_leaf(Vector3(-0.415 - sin(um * PI) * curve * 0.08, (0.71 + sin(um * PI) * curve * 0.16 + 0.30) * 0.5 - 0.038, -0.375 + um * 0.75), Vector3(-0.415 - sin(um * PI) * curve * 0.08, (0.71 + sin(um * PI) * curve * 0.16 + 0.30) * 0.5 + 0.038, -0.375 + um * 0.75), Vector3(0.0, 0.0, 0.10 / float(bays)), JADE)

func _make_service_ladder() -> void:
	var iron_d: Color = IRON.darkened(0.28)
	var iron_m: Color = IRON.lerp(tint, 0.16)
	var rung_n: int = maxi(5, bays * 3)
	var hoop_n: int = maxi(3, rows + 2)
	var bow: float = curve * 0.14
	for s: int in range(-1, 2, 2):
		var sx: float = float(s) * 0.25
		_box(sx, 0.015, -0.26, 0.13, 0.03, 0.14, iron_d)
		_rod(Vector3(sx, 0.02, -0.26), Vector3(sx, 0.88, -0.26), 0.024, iron_m, -1, 8)
		for g: int in range(4):
			_rod(Vector3(sx, 0.88 + sin(float(g) * 0.25 * PI) * 0.09, -0.36 + cos(float(g) * 0.25 * PI) * 0.10), Vector3(sx, 0.88 + sin(float(g + 1) * 0.25 * PI) * 0.09, -0.36 + cos(float(g + 1) * 0.25 * PI) * 0.10), 0.021, iron_m, -1, 6)
	for i: int in range(rung_n):
		_rod(Vector3(-0.25, 0.08 + float(i) / float(rung_n - 1) * 0.76, -0.26), Vector3(0.25, 0.08 + float(i) / float(rung_n - 1) * 0.76, -0.26), 0.011, iron_m, -1, 6)
	for j: int in range(hoop_n):
		var t: float = float(j) / float(hoop_n - 1)
		var fl: float = 0.04 if j == 0 else sin(t * PI) * bow
		for k: int in range(6):
			var a0: float = (float(k) / 6.0 - 0.5) * 1.54 * PI
			var a1: float = (float(k + 1) / 6.0 - 0.5) * 1.54 * PI
			var r0: float = 0.38 + sin(float(k) / 6.0 * PI) * fl
			var r1: float = 0.38 + sin(float(k + 1) / 6.0 * PI) * fl
			_rod(Vector3(sin(a0) * r0, 0.38 + t * 0.52, 0.03 + cos(a0) * r0), Vector3(sin(a1) * r1, 0.38 + t * 0.52, 0.03 + cos(a1) * r1), 0.010, iron_m, -1, 6)
			if j < hoop_n - 1 and k > 0:
				var rv: float = 0.38 + sin(float(k) / 6.0 * PI) * sin(float(j + 1) / float(hoop_n - 1) * PI) * bow
				_rod(Vector3(sin(a0) * r0, 0.38 + t * 0.52, 0.03 + cos(a0) * r0), Vector3(sin(a0) * rv, 0.38 + float(j + 1) / float(hoop_n - 1) * 0.52, 0.03 + cos(a0) * rv), 0.009, iron_d, -1, 6)
	_cut()
	for s: int in range(-1, 2, 2):
		var sx: float = float(s) * 0.25
		_box(sx, 0.88, -0.48, 0.11, 0.055, 0.04, iron_d)
		for b: int in range(3):
			var by: float = 0.12 + float(b) * 0.30
			_box(sx, by, -0.48, 0.12, 0.13, 0.04, iron_d)
			_rod(Vector3(sx, by, -0.47), Vector3(sx, by, -0.26), 0.013, iron_d, -1, 6)
			_rod(Vector3(sx, by - 0.05, -0.465), Vector3(sx, by, -0.28), 0.010, iron_d, -1, 5)
		for j: int in range(hoop_n):
			_rod(Vector3(sx, 0.368 + float(j) / float(hoop_n - 1) * 0.52, -0.26), Vector3(sx, 0.392 + float(j) / float(hoop_n - 1) * 0.52, -0.26), 0.032, iron_d, -1, 6)
	_cut()
	for s: int in range(-1, 2, 2):
		_rod(Vector3(float(s) * 0.25, 0.19, -0.26), Vector3(float(s) * 0.25, 0.33, -0.26), 0.029, WOOD, -1, 8)
		_rod(Vector3(float(s) * 0.25, 0.85, -0.26), Vector3(float(s) * 0.25, 0.875, -0.26), 0.031, BRASS, -1, 6)
	_rod(Vector3(0.25, 0.86, -0.26), Vector3(0.42, 0.86, -0.26), 0.011, BRASS, -1, 6)
	_rod(Vector3(0.42, 0.835, -0.26), Vector3(0.42, 0.865, -0.26), 0.056, JADE, 0.014, 8)
	_rod(Vector3(0.42, 0.802, -0.26), Vector3(0.42, 0.837, -0.26), 0.030, LIGHT, -1, 8)
	_rod(Vector3(0.42, 0.790, -0.26), Vector3(0.42, 0.804, -0.26), 0.034, BRASS, -1, 6)
	_box(0.0, 0.38, 0.462, 0.25, 0.046, 0.014, RED)
	_box(0.0, 0.38, 0.472, 0.21, 0.034, 0.010, CREAM)
	_quad(Vector3(0.0, 0.394, 0.479), Vector3(-0.022, 0.38, 0.479), Vector3(0.0, 0.366, 0.479), Vector3(0.022, 0.38, 0.479), JADE)
	for j: int in range(1, hoop_n):
		_rod(Vector3(0.0, 0.38 + float(j) / float(hoop_n - 1) * 0.52, 0.404 + sin(float(j) / float(hoop_n - 1) * PI) * bow), Vector3(0.0, 0.38 + float(j) / float(hoop_n - 1) * 0.52, 0.428 + sin(float(j) / float(hoop_n - 1) * PI) * bow), 0.015, BRASS, 0.010, 6)

func _make_stair_well() -> void:
	var nb: int = clampi(bays, 1, 10)
	var nr: int = clampi(rows, 1, 8)
	var cv: float = clampf(curve, 0.0, 0.38)
	var bd: float = 0.84 / float(nb)
	for s: float in [-1.0, 1.0]:
		_box(s * 0.375, 0.56, 0.0, 0.13, 0.60, 0.94, WOOD)
		_box(s * 0.455, 0.69, 0.0, 0.06, 0.38, 0.96, CREAM.lerp(tint, 0.22))
		_box(s * 0.390, 0.89, 0.0, 0.19, 0.10, 0.98, TILE)
		_box(s * 0.305, 0.77, 0.0, 0.036, 0.16, 0.90, CREAM)
		_box(0.0, 0.58, s * 0.455, 0.66, 0.56, 0.068, WOOD)
		_box(0.0, 0.875, s * 0.455, 0.60, 0.085, 0.074, TILE)
		for i: int in range(nb):
			var bz: float = -0.42 + (float(i) + 0.5) * bd
			var sy: float = 0.06 + cv * (1.0 - (bz / 0.42) * (bz / 0.42)) * 0.58
			_box(s * 0.375, (sy + 0.35) * 0.5, bz, 0.10, 0.35 - sy, bd - 0.004, CREAM.lerp(tint, 0.22))
			_quad(Vector3(s * 0.324, sy, bz - s * bd * 0.49), Vector3(s * 0.324, sy, bz + s * bd * 0.49), Vector3(s * 0.308, maxf(sy + 0.06, 0.30), bz + s * bd * 0.49), Vector3(s * 0.308, maxf(sy + 0.06, 0.30), bz - s * bd * 0.49), WOOD.darkened(0.22))
	_cut()
	for s: float in [-1.0, 1.0]:
		for j: int in range(nb + 1):
			var pz: float = -0.42 + float(j) * bd
			var py: float = 0.14 + cv * (1.0 - (pz / 0.42) * (pz / 0.42)) * 0.58
			_rod(Vector3(s * 0.486, 0.50, pz), Vector3(s * 0.486, 0.86, pz), 0.008, IRON, 0.008, 6)
			_rod(Vector3(s * 0.424, py, pz), Vector3(s * 0.482, 0.52, pz), 0.011, IRON, 0.009, 8)
			_rod(Vector3(s * 0.305, py - 0.01, pz), Vector3(s * 0.305, 0.85, pz), 0.009, IRON, 0.009, 8)
		for r: int in range(nr):
			var tf: float = 0.5 if nr == 1 else float(r) / float(nr - 1)
			_rod(Vector3(s * 0.486, 0.55 + tf * 0.26, -0.478), Vector3(s * 0.486, 0.55 + tf * 0.26, 0.478), 0.005, IRON, -1.0, 6)
			_rod(Vector3(s * 0.303, 0.42 + tf * 0.24, -0.422), Vector3(s * 0.303, 0.42 + tf * 0.24, 0.422), 0.005, BRASS, -1.0, 6)
		for e: float in [-1.0, 1.0]:
			_box(s * 0.375, 0.17, e * 0.455, 0.152, 0.34, 0.082, IRON)
			_box(s * 0.295, 0.72, e * 0.415, 0.045, 0.14, 0.045, IRON)
	_cut()
	for s: float in [-1.0, 1.0]:
		_box(s * 0.390, 0.955, 0.445, 0.068, 0.08, 0.062, BRASS)
		_box(s * 0.390, 0.955, -0.445, 0.068, 0.08, 0.062, BRASS)
		_quad(Vector3(-s * 0.29, 0.34, s * 0.491), Vector3(s * 0.29, 0.34, s * 0.491), Vector3(s * 0.29, 0.48, s * 0.491), Vector3(-s * 0.29, 0.48, s * 0.491), RED)
		_quad(Vector3(-s * 0.048, 0.41, s * 0.496), Vector3(0.0, 0.32, s * 0.496), Vector3(s * 0.048, 0.41, s * 0.496), Vector3(0.0, 0.50, s * 0.496), JADE)
		_rod(Vector3(-0.27, 0.41, s * 0.494), Vector3(-0.06, 0.41, s * 0.494), 0.005, BRASS, -1.0, 6)
		_rod(Vector3(0.06, 0.41, s * 0.494), Vector3(0.27, 0.41, s * 0.494), 0.005, BRASS, -1.0, 6)
		for i: int in range(nb):
			var bz: float = -0.42 + (float(i) + 0.5) * bd
			_quad(Vector3(s * 0.492, 0.69, bz - s * bd * 0.22), Vector3(s * 0.492, 0.77, bz), Vector3(s * 0.492, 0.69, bz + s * bd * 0.22), Vector3(s * 0.492, 0.61, bz), JADE)
			_leaf(Vector3(s * 0.422, 0.21 + cv * (1.0 - (bz / 0.42) * (bz / 0.42)) * 0.58, bz), Vector3(s * 0.456, 0.49, bz), Vector3(0.0, 0.0, 0.028), BRASS)
			_quad(Vector3(s * 0.285, 0.74, bz - s * bd * 0.34), Vector3(s * 0.285, 0.74, bz + s * bd * 0.34), Vector3(s * 0.285, 0.80, bz + s * bd * 0.34), Vector3(s * 0.285, 0.80, bz - s * bd * 0.34), RED)
			if i % 2 == 0:
				_box(s * 0.302, 0.54, bz, 0.018, 0.088, 0.038, BRASS)
				_box(s * 0.290, 0.54, bz, 0.012, 0.058, 0.024, LIGHT)

func _make_stone_flight() -> void:
	var st: Color = CREAM.lerp(tint, 0.16)
	var tr: Color = TILE.lerp(CREAM, 0.34)
	var dk: Color = TILE.lerp(IRON, 0.35)
	var ns: int = rows + 2
	var sd: float = 0.56 / float(ns)
	_drum(0.0, 0.038, 0.458, 14, dk)
	_box(0.0, 0.022, 0.39, 0.86, 0.044, 0.14, dk)
	_box(0.0, 0.305, -0.36, 0.70, 0.61, 0.24, st)
	for i: int in range(ns):
		var sy: float = 0.044 + 0.58 * float(i + 1) / float(ns + 1)
		var sz: float = 0.32 - sd * float(i) + curve * 0.12 * (1.0 - float(i) / float(ns))
		_box(0.0, (sy - 0.026) * 0.5, sz - sd * 0.5 - 0.006, 0.684, sy - 0.026, sd + 0.012, st)
	for s: float in [-1.0, 1.0]:
		_box(s * 0.395, 0.036, 0.0, 0.116, 0.072, 0.90, dk)
		_box(s * (0.395 + curve * 0.056), 0.17, 0.34, 0.112, 0.20, 0.20, st)
		_box(s * 0.395, 0.255, 0.01, 0.104, 0.37, 0.13, st)
		_box(s * 0.395, 0.40, -0.355, 0.112, 0.80, 0.23, st)
		_rod(Vector3(s * (0.395 + curve * 0.056), 0.26, 0.28), Vector3(s * 0.395, 0.60, -0.25), 0.044, st, 0.044, 8)
	_cut()
	_box(0.0, 0.61, -0.355, 0.70, 0.028, 0.26, tr)
	for i: int in range(ns):
		var sy: float = 0.044 + 0.58 * float(i + 1) / float(ns + 1)
		var sz: float = 0.32 - sd * float(i) + curve * 0.12 * (1.0 - float(i) / float(ns))
		_box(0.0, sy - 0.013, sz - sd * 0.5, 0.692, 0.026, sd + 0.026, tr)
		_rod(Vector3(-0.342, sy - 0.013, sz + 0.012), Vector3(0.342, sy - 0.013, sz + 0.012), 0.013, tr, -1.0, 5)
	for s: float in [-1.0, 1.0]:
		_box(s * 0.395, 0.818, -0.355, 0.138, 0.036, 0.256, tr)
		_rod(Vector3(s * (0.395 + curve * 0.056) - 0.046, 0.365, 0.35), Vector3(s * (0.395 + curve * 0.056) + 0.046, 0.365, 0.35), 0.105, st, -1.0, 14)
		_rod(Vector3(s * (0.395 + curve * 0.056), 0.46, 0.28), Vector3(s * 0.395, 0.80, -0.25), 0.022, WOOD, -1.0, 8)
		_rod(Vector3(s * (0.395 + curve * 0.056), 0.34, 0.28), Vector3(s * 0.395, 0.69, -0.25), 0.012, IRON, -1.0, 6)
		_rod(Vector3(s * 0.395, 0.40, 0.05), Vector3(s * (0.395 + curve * 0.056), 0.23, 0.26), 0.017, dk, 0.013, 6)
		_rod(Vector3(s * 0.395, 0.40, -0.03), Vector3(s * 0.395, 0.56, -0.26), 0.017, dk, 0.013, 6)
		for b: int in range(bays):
			var t: float = (float(b) + 0.5) / float(bays)
			_rod(Vector3(s * (0.395 + curve * 0.056 * (1.0 - t)), lerp(0.26, 0.60, t), lerp(0.28, -0.25, t)), Vector3(s * (0.395 + curve * 0.056 * (1.0 - t)), lerp(0.46, 0.80, t), lerp(0.28, -0.25, t)), 0.012, IRON, -1.0, 5)
	_cut()
	for s: float in [-1.0, 1.0]:
		_rod(Vector3(s * (0.395 + curve * 0.056) - 0.052, 0.365, 0.35), Vector3(s * (0.395 + curve * 0.056) + 0.052, 0.365, 0.35), 0.072, JADE, -1.0, 12)
		_rod(Vector3(s * (0.395 + curve * 0.056) - 0.059, 0.365, 0.35), Vector3(s * (0.395 + curve * 0.056) + 0.059, 0.365, 0.35), 0.036, RED, -1.0, 10)
		_rod(Vector3(s * (0.395 + curve * 0.056) - 0.066, 0.365, 0.35), Vector3(s * (0.395 + curve * 0.056) + 0.066, 0.365, 0.35), 0.015, BRASS, -1.0, 8)
		_box(s * 0.453, 0.52, -0.355, 0.008, 0.34, 0.13, JADE)
		_box(s * 0.459, 0.52, -0.355, 0.006, 0.18, 0.065, RED)
		_box(s * 0.395, 0.848, -0.355, 0.088, 0.028, 0.088, dk)
		_rod(Vector3(s * 0.395, 0.858, -0.355), Vector3(s * 0.395, 0.928, -0.355), 0.028, LIGHT, -1.0, 8)
		_rod(Vector3(s * 0.395, 0.924, -0.355), Vector3(s * 0.395, 0.962, -0.355), 0.066, dk, 0.015, 8)
		_rod(Vector3(s * 0.395, 0.958, -0.355), Vector3(s * 0.395, 0.996, -0.355), 0.014, BRASS, 0.002, 8)
		for k: int in range(4):
			_rod(Vector3(s * 0.395 + cos(float(k) * 1.5708 + 0.7854) * 0.036, 0.858, -0.355 + sin(float(k) * 1.5708 + 0.7854) * 0.036), Vector3(s * 0.395 + cos(float(k) * 1.5708 + 0.7854) * 0.036, 0.928, -0.355 + sin(float(k) * 1.5708 + 0.7854) * 0.036), 0.0045, IRON, -1.0, 4)
			_rod(Vector3(s * (0.395 + curve * 0.056), 0.365 + sin(float(k) * 0.58 - 0.22) * 0.095, 0.35 + cos(float(k) * 0.58 - 0.22) * 0.095), Vector3(s * (0.395 + curve * 0.056), 0.365 + sin(float(k) * 0.58 - 0.22) * 0.114, 0.35 + cos(float(k) * 0.58 - 0.22) * 0.114), 0.010, BRASS, 0.005, 4)

func _make_balcony_rail() -> void:
	var n: int = clampi(bays, 1, 10)
	var rc: int = clampi(rows, 1, 8)
	var cv: float = clampf(curve, 0.0, 0.38) * 0.52
	var st: Color = CREAM.lerp(tint, 0.18)
	var bw: float = 0.91 / float(n)
	var br: float = minf(0.024, (bw - 0.052) / float(rc + 1) * 0.35)
	for s: int in range(maxi(n * 2, 4)):
		var x0: float = lerpf(-0.455, 0.455, float(s) / float(maxi(n * 2, 4)))
		var x1: float = lerpf(-0.455, 0.455, float(s + 1) / float(maxi(n * 2, 4)))
		var z0: float = cv * (1.0 - 4.0 * x0 * x0)
		var z1: float = cv * (1.0 - 4.0 * x1 * x1)
		for rp: Array in [[0.0, 0.055, 0.22, TILE], [0.054, 0.115, 0.175, st], [0.78, 0.84, 0.155, st], [0.838, 0.908, 0.215, WOOD]]:
			_quad(Vector3(x0, rp[0], z0 + rp[2]), Vector3(x0, rp[1], z0 + rp[2]), Vector3(x1, rp[1], z1 + rp[2]), Vector3(x1, rp[0], z1 + rp[2]), rp[3])
			_quad(Vector3(x1, rp[0], z1 - rp[2]), Vector3(x1, rp[1], z1 - rp[2]), Vector3(x0, rp[1], z0 - rp[2]), Vector3(x0, rp[0], z0 - rp[2]), rp[3])
			_quad(Vector3(x0, rp[1], z0 - rp[2]), Vector3(x1, rp[1], z1 - rp[2]), Vector3(x1, rp[1], z1 + rp[2]), Vector3(x0, rp[1], z0 + rp[2]), rp[3])
			_quad(Vector3(x0, rp[0], z0 + rp[2]), Vector3(x1, rp[0], z1 + rp[2]), Vector3(x1, rp[0], z1 - rp[2]), Vector3(x0, rp[0], z0 - rp[2]), rp[3])
	for i: int in range(n + 1):
		var px: float = lerpf(-0.455, 0.455, float(i) / float(n))
		var pz: float = cv * (1.0 - 4.0 * px * px)
		_box(px, 0.4875 if (i == 0 or i == n) else 0.4775, pz, 0.072 if (i == 0 or i == n) else 0.052, 0.875 if (i == 0 or i == n) else 0.855, 0.42 if (i == 0 or i == n) else 0.37, st)
		if i < n:
			for k: int in range(rc):
				var vx: float = px + 0.026 + (bw - 0.052) * float(k + 1) / float(rc + 1)
				var vz: float = cv * (1.0 - 4.0 * vx * vx)
				for bp: Array in [[0.11, 0.225, 0.78, 0.50, st], [0.225, 0.395, 0.50, 1.0, JADE], [0.395, 0.635, 1.0, 0.44, st], [0.635, 0.785, 0.44, 0.78, st]]:
					_rod(Vector3(vx, bp[0], vz), Vector3(vx, bp[1], vz), br * bp[2], bp[4], br * bp[3], 6)
	_cut()
	for i: int in range(n + 1):
		var px: float = lerpf(-0.455, 0.455, float(i) / float(n))
		var pz: float = cv * (1.0 - 4.0 * px * px)
		_box(px, 0.029, pz, 0.088 if (i == 0 or i == n) else 0.068, 0.058, 0.47 if (i == 0 or i == n) else 0.42, TILE)
		_box(px, 0.925 if (i == 0 or i == n) else 0.905, pz, 0.090 if (i == 0 or i == n) else 0.068, 0.040, 0.48 if (i == 0 or i == n) else 0.43, st)
		if i < n:
			for rd: Array in [[0.21, 0.21, 0.0, 0.5, 0.008, IRON], [0.21, 0.21, 0.5, 1.0, 0.008, IRON], [0.67, 0.67, 0.0, 0.5, 0.008, IRON], [0.67, 0.67, 0.5, 1.0, 0.008, IRON], [0.922, 0.922, 0.0, 0.5, 0.015, WOOD], [0.922, 0.922, 0.5, 1.0, 0.015, WOOD], [0.67, 0.785, 0.0, 0.22, 0.007, IRON], [0.67, 0.785, 1.0, 0.78, 0.007, IRON]]:
				_rod(Vector3(px + bw * rd[2], rd[0], cv * (1.0 - 4.0 * (px + bw * rd[2]) * (px + bw * rd[2]))), Vector3(px + bw * rd[3], rd[1], cv * (1.0 - 4.0 * (px + bw * rd[3]) * (px + bw * rd[3]))), rd[4], rd[5], -1, 5)
	_cut()
	for i: int in range(n + 1):
		var px: float = lerpf(-0.455, 0.455, float(i) / float(n))
		var pz: float = cv * (1.0 - 4.0 * px * px)
		_rod(Vector3(px, 0.941 if (i == 0 or i == n) else 0.921, pz), Vector3(px, 0.963 if (i == 0 or i == n) else 0.943, pz), 0.020, BRASS if (i == 0 or i == n) else RED, 0.012, 6)
		_rod(Vector3(px, 0.961 if (i == 0 or i == n) else 0.941, pz), Vector3(px, 0.997 if (i == 0 or i == n) else 0.977, pz), 0.017 if (i == 0 or i == n) else 0.014, LIGHT if (i == 0 or i == n) else BRASS, 0.005, 6)
		for sf: float in [-1.0, 1.0]:
			_quad(Vector3(px - sf * 0.017, 0.24, pz + sf * (0.215 if (i == 0 or i == n) else 0.19)), Vector3(px - sf * 0.017, 0.70, pz + sf * (0.215 if (i == 0 or i == n) else 0.19)), Vector3(px + sf * 0.017, 0.70, pz + sf * (0.215 if (i == 0 or i == n) else 0.19)), Vector3(px + sf * 0.017, 0.24, pz + sf * (0.215 if (i == 0 or i == n) else 0.19)), RED)
			_quad(Vector3(px, 0.36, pz + sf * (0.220 if (i == 0 or i == n) else 0.195)), Vector3(px - sf * 0.011, 0.47, pz + sf * (0.220 if (i == 0 or i == n) else 0.195)), Vector3(px, 0.58, pz + sf * (0.220 if (i == 0 or i == n) else 0.195)), Vector3(px + sf * 0.011, 0.47, pz + sf * (0.220 if (i == 0 or i == n) else 0.195)), JADE)
			_leaf(Vector3(px + sf * 0.012, 0.943 if (i == 0 or i == n) else 0.923, pz), Vector3(px + sf * 0.036, 0.967 if (i == 0 or i == n) else 0.947, pz), Vector3(0.0, 0.0, 0.022), BRASS)
		if i < n:
			for k: int in range(rc):
				var vx: float = px + 0.026 + (bw - 0.052) * float(k + 1) / float(rc + 1)
				_rod(Vector3(vx, 0.620, cv * (1.0 - 4.0 * vx * vx)), Vector3(vx, 0.648, cv * (1.0 - 4.0 * vx * vx)), br * 0.56, BRASS, br * 0.56, 6)
