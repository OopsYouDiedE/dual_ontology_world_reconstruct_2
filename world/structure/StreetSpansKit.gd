@tool
extends "res://world/structure/StreetWorkshop.gd"

func _construct(kind: String) -> void:
	match kind:
		"BridgeAbutment": _make_bridge_abutment()
		"PileDock": _make_pile_dock()
		"CoveredWalk": _make_covered_walk()
		"ArchedSpan": _make_arched_span()
		"BambooHedge": _make_bamboo_hedge()
		"WovenFence": _make_woven_fence()
		"PagodaDrum": _make_pagoda_drum()
		"GateCanopy": _make_gate_canopy()
		_: push_error("Unknown member: " + kind)

func _make_bridge_abutment() -> void:
	var nb: int = clampi(bays, 1, 10)
	var nr: int = clampi(rows, 1, 8)
	var cv: float = clampf(curve, 0.0, 0.38)
	var ws: float = cv * 0.24
	var wh: float = 0.37 - cv * 0.09
	_box(0.0, 0.045, -0.02, 0.98, 0.09, 0.72, TILE)
	_box(0.0, 0.115, -0.05, 0.92, 0.06, 0.56, tint)
	_box(0.0, 0.365, -0.29, 0.68, 0.47, 0.34, tint)
	_box(0.0, 0.62, -0.315, 0.66, 0.05, 0.31, TILE)
	_drum(0.0, 0.15, 0.25, 16, TILE)
	_drum(0.145, 0.565, 0.17, 16, tint)
	_box(0.0, 0.585, -0.015, 0.52, 0.05, 0.35, CREAM)
	for s: int in [-1, 1]:
		_box(s * 0.32, 0.45, 0.02, 0.14, 0.67, 0.30, tint)
		_box(s * 0.32, 0.80, 0.02, 0.172, 0.042, 0.332, TILE)
		_box(s * 0.43, 0.085 + wh * 0.5, 0.03 + ws, 0.10, wh, 0.26, tint)
		_box(s * 0.43, 0.085 + wh + 0.018, 0.03 + ws, 0.124, 0.038, 0.292, TILE)
		_quad(Vector3(s * 0.32 - 0.12, 0.09, 0.32), Vector3(s * 0.32 + 0.12, 0.09, 0.32), Vector3(s * 0.32 + 0.12, 0.145, 0.23), Vector3(s * 0.32 - 0.12, 0.145, 0.23), TILE)
		for r: int in range(nr):
			var ry: float = 0.15 + (float(r) + 0.5) * ((wh - 0.10) / float(nr))
			_box(s * 0.43, ry, 0.03 + ws, 0.112, 0.024, 0.274, CREAM)
	_cut()
	var bw: float = minf(0.082, 0.36 / float(nb))
	for i: int in range(nb):
		var bx: float = 0.0 if nb == 1 else -0.19 + 0.38 * float(i) / float(maxi(1, nb - 1))
		_box(bx, 0.632, -0.015, bw, 0.048, 0.22, IRON)
		_rod(Vector3(bx - bw * 0.48, 0.672, -0.015), Vector3(bx + bw * 0.48, 0.672, -0.015), 0.022, BRASS, -1, 10)
	for s: int in [-1, 1]:
		_rod(Vector3(s * 0.43, 0.0, 0.20 + ws), Vector3(s * 0.43, 0.40, 0.20 + ws), 0.024, WOOD, 0.020, 10)
		_rod(Vector3(s * 0.24, 0.0, 0.22), Vector3(s * 0.24, 0.48, 0.22), 0.024, WOOD, 0.021, 10)
		_rod(Vector3(s * 0.24, 0.30, 0.228), Vector3(s * 0.43, 0.30, 0.208 + ws), 0.016, WOOD, -1, 8)
		_rod(Vector3(s * 0.24, 0.30, 0.22), Vector3(s * 0.28, 0.30, 0.14), 0.010, IRON, -1, 8)
		_rod(Vector3(s * 0.21, 0.145, 0.04), Vector3(s * 0.21, 0.565, 0.04), 0.011, IRON, -1, 8)
		_rod(Vector3(s * 0.16, 0.44, 0.04), Vector3(s * 0.26, 0.44, 0.04), 0.010, IRON, -1, 8)
	_cut()
	_box(0.0, 0.41, 0.174, 0.11, 0.12, 0.022, RED)
	_box(0.0, 0.245, 0.174, 0.028, 0.17, 0.018, BRASS)
	_box(0.0, 0.525, 0.176, 0.056, 0.058, 0.024, JADE)
	for s: int in [-1, 1]:
		_box(s * 0.32, 0.752, 0.02, 0.156, 0.028, 0.316, RED)
		_box(s * 0.32, 0.52, 0.178, 0.068, 0.20, 0.018, JADE)
		_rod(Vector3(s * 0.32, 0.818, 0.04), Vector3(s * 0.32, 0.848, 0.04), 0.042, BRASS, 0.030, 8)
		_rod(Vector3(s * 0.32, 0.844, 0.04), Vector3(s * 0.32, 0.916, 0.04), 0.034, LIGHT, 0.034, 10)
		_rod(Vector3(s * 0.32, 0.910, 0.04), Vector3(s * 0.32, 0.956, 0.04), 0.068, TILE, 0.010, 10)
		_rod(Vector3(s * 0.32, 0.952, 0.04), Vector3(s * 0.32, 0.988, 0.04), 0.010, BRASS, 0.002, 6)
		_rod(Vector3(s * 0.43, 0.115 + wh, 0.08 + ws), Vector3(s * 0.43, 0.175 + wh, 0.08 + ws), 0.024, BRASS, 0.012, 8)
		_rod(Vector3(s * 0.43, 0.158 + wh, 0.08 + ws), Vector3(s * 0.388, 0.62, 0.08), 0.009, BRASS, -1, 6)
		_leaf(Vector3(s * 0.052, 0.41, 0.184), Vector3(s * 0.128, 0.465, 0.145), Vector3(0.0, 0.023, 0.0), BRASS)

func _make_pile_dock() -> void:
	var w_dk: Color = WOOD.lerp(IRON, 0.34)
	var pts: Array[Vector3] = []
	for i: int in range(bays + 1):
		var u: float = float(i) / float(bays) * 2.0 - 1.0
		var p: Vector3 = Vector3(-0.43 + float(i) * (0.86 / float(bays)), 0.56 + curve * 0.24 * (1.0 - u * u), curve * 0.10 * (1.0 - u * u))
		pts.append(p)
		for j: int in range(rows + 1):
			_rod(Vector3(p.x, 0.0, -0.32 + float(j) * (0.64 / float(rows)) + p.z), Vector3(p.x, p.y - 0.064, -0.32 + float(j) * (0.64 / float(rows)) + p.z), 0.021, w_dk, 0.018, 6)
		_box(p.x, p.y - 0.090, p.z, 0.050, 0.050, 0.72, w_dk)
	for i: int in range(bays):
		for j: int in range(rows + 1):
			_rod(Vector3(pts[i].x, pts[i].y - 0.048, -0.32 + float(j) * (0.64 / float(rows)) + pts[i].z), Vector3(pts[i + 1].x, pts[i + 1].y - 0.048, -0.32 + float(j) * (0.64 / float(rows)) + pts[i + 1].z), 0.017, WOOD, 0.017, 4)
		_quad(Vector3(pts[i].x, pts[i].y, -0.36 + pts[i].z), Vector3(pts[i].x, pts[i].y, 0.36 + pts[i].z), Vector3(pts[i + 1].x, pts[i + 1].y, 0.36 + pts[i + 1].z), Vector3(pts[i + 1].x, pts[i + 1].y, -0.36 + pts[i + 1].z), WOOD.lerp(tint, 0.24 if i % 2 == 0 else 0.08))
		_quad(Vector3(pts[i].x, pts[i].y - 0.032, -0.36 + pts[i].z), Vector3(pts[i + 1].x, pts[i + 1].y - 0.032, -0.36 + pts[i + 1].z), Vector3(pts[i + 1].x, pts[i + 1].y - 0.032, 0.36 + pts[i + 1].z), Vector3(pts[i].x, pts[i].y - 0.032, 0.36 + pts[i].z), w_dk)
		_quad(Vector3(pts[i].x, pts[i].y - 0.032, 0.36 + pts[i].z), Vector3(pts[i + 1].x, pts[i + 1].y - 0.032, 0.36 + pts[i + 1].z), Vector3(pts[i + 1].x, pts[i + 1].y, 0.36 + pts[i + 1].z), Vector3(pts[i].x, pts[i].y, 0.36 + pts[i].z), RED.lerp(WOOD, 0.35))
		_quad(Vector3(pts[i + 1].x, pts[i + 1].y - 0.032, -0.36 + pts[i + 1].z), Vector3(pts[i].x, pts[i].y - 0.032, -0.36 + pts[i].z), Vector3(pts[i].x, pts[i].y, -0.36 + pts[i].z), Vector3(pts[i + 1].x, pts[i + 1].y, -0.36 + pts[i + 1].z), RED.lerp(WOOD, 0.35))
	_cut()
	for i: int in range(bays + 1):
		_rod(Vector3(pts[i].x, 0.0, 0.43 + pts[i].z), Vector3(pts[i].x, pts[i].y - 0.02, 0.345 + pts[i].z), 0.019, w_dk, 0.016, 6)
		_rod(Vector3(pts[i].x, 0.0, 0.32 + pts[i].z), Vector3(pts[i].x, 0.058, 0.32 + pts[i].z), 0.030, CREAM, 0.028, 6)
		_rod(Vector3(pts[i].x, 0.0, -0.32 + pts[i].z), Vector3(pts[i].x, 0.058, -0.32 + pts[i].z), 0.030, CREAM, 0.028, 6)
		_rod(Vector3(pts[i].x, 0.18, -0.32 + pts[i].z), Vector3(pts[i].x, 0.18, 0.32 + pts[i].z), 0.014, IRON, 0.014, 4)
		_rod(Vector3(pts[i].x, 0.18, -0.32 + pts[i].z), Vector3(pts[i].x, pts[i].y - 0.09, 0.32 + pts[i].z), 0.009, IRON, 0.009, 4)
		_rod(Vector3(pts[i].x, 0.18, 0.32 + pts[i].z), Vector3(pts[i].x, pts[i].y - 0.09, -0.32 + pts[i].z), 0.009, IRON, 0.009, 4)
		_rod(Vector3(pts[i].x, pts[i].y - 0.005, -0.32 + pts[i].z), Vector3(pts[i].x, pts[i].y + 0.15, -0.32 + pts[i].z), 0.014, w_dk, 0.012, 6)
		if i < bays:
			for s: float in [-0.32, 0.32]:
				_rod(Vector3(pts[i].x, 0.18, s + pts[i].z), Vector3(pts[i + 1].x, 0.18, s + pts[i + 1].z), 0.013, IRON, 0.013, 4)
				_rod(Vector3(pts[i].x, 0.18, s + pts[i].z), Vector3(pts[i + 1].x, pts[i + 1].y - 0.09, s + pts[i + 1].z), 0.008, IRON, 0.008, 4)
				_rod(Vector3(pts[i + 1].x, 0.18, s + pts[i + 1].z), Vector3(pts[i].x, pts[i].y - 0.09, s + pts[i].z), 0.008, IRON, 0.008, 4)
			_rod(Vector3(pts[i].x, pts[i].y + 0.135, -0.32 + pts[i].z), Vector3(pts[i + 1].x, pts[i + 1].y + 0.135, -0.32 + pts[i + 1].z), 0.012, WOOD, 0.012, 4)
			_rod(Vector3(pts[i].x, pts[i].y + 0.068, -0.32 + pts[i].z), Vector3(pts[i + 1].x, pts[i + 1].y + 0.068, -0.32 + pts[i + 1].z), 0.009, IRON, 0.009, 4)
	_cut()
	for i: int in range(bays + 1):
		_rod(Vector3(pts[i].x, pts[i].y - 0.005, 0.25 + pts[i].z), Vector3(pts[i].x, pts[i].y + 0.066, 0.25 + pts[i].z), 0.022, IRON, 0.019, 8)
		_rod(Vector3(pts[i].x, pts[i].y + 0.066, 0.25 + pts[i].z), Vector3(pts[i].x, pts[i].y + 0.086, 0.25 + pts[i].z), 0.027, BRASS, 0.024, 8)
		if i == 0 or i == bays:
			var lx: float = pts[i].x + (0.09 if i == 0 else -0.09)
			_box(pts[i].x, pts[i].y - 0.016, pts[i].z, 0.022, 0.036, 0.728, w_dk)
			_rod(Vector3(pts[i].x, pts[i].y - 0.005, 0.325), Vector3(pts[i].x, pts[i].y + 0.295, 0.325), 0.017, RED.lerp(w_dk, 0.45), 0.015, 6)
			_rod(Vector3(pts[i].x, pts[i].y + 0.275, 0.325), Vector3(lx, pts[i].y + 0.275, 0.325), 0.009, IRON, 0.009, 4)
			_rod(Vector3(lx, pts[i].y + 0.180, 0.325), Vector3(lx, pts[i].y + 0.246, 0.325), 0.026, LIGHT, 0.026, 8)
			_rod(Vector3(lx, pts[i].y + 0.246, 0.325), Vector3(lx, pts[i].y + 0.278, 0.325), 0.044, TILE, 0.009, 6)
			_rod(Vector3(lx, pts[i].y + 0.278, 0.325), Vector3(lx, pts[i].y + 0.306, 0.325), 0.008, BRASS, 0.003, 6)
		if i < bays:
			var mp: Vector3 = pts[i].lerp(pts[i + 1], (pts[i].y - 0.27) / (pts[i].y + pts[i + 1].y - 0.54))
			_rod(Vector3(mp.x, 0.18 + (pts[i].y - 0.27) * (pts[i + 1].y - 0.27) / (pts[i].y + pts[i + 1].y - 0.54) - 0.018, mp.z + 0.32), Vector3(mp.x, 0.18 + (pts[i].y - 0.27) * (pts[i + 1].y - 0.27) / (pts[i].y + pts[i + 1].y - 0.54) + 0.018, mp.z + 0.32), 0.017, BRASS, 0.017, 6)
			_rod(Vector3(pts[i].lerp(pts[i + 1], 0.18).x, pts[i].lerp(pts[i + 1], 0.18).y - 0.016, pts[i].lerp(pts[i + 1], 0.18).z + 0.366), Vector3(pts[i].lerp(pts[i + 1], 0.82).x, pts[i].lerp(pts[i + 1], 0.82).y - 0.016, pts[i].lerp(pts[i + 1], 0.82).z + 0.366), 0.010, JADE, 0.010, 4)

func _make_covered_walk() -> void:
	var n: int = clampi(bays, 1, 10)
	var r: int = clampi(rows, 1, 8)
	var sag: float = clampf(curve, 0.0, 0.38) * 0.48
	var lift: float = 0.018 + clampf(curve, 0.0, 0.38) * 0.08
	var xs: Array[float] = [-0.49, -0.30, 0.30, 0.49]
	_box(0.0, 0.036, -0.02, 0.88, 0.072, 0.78, CREAM)
	_box(0.0, 0.018, 0.415, 0.86, 0.036, 0.11, CREAM)
	_box(0.0, 0.076, -0.02, 0.85, 0.010, 0.73, WOOD)
	_box(0.0, 0.882, 0.0, 0.99, 0.036, 0.044, IRON)
	for s: float in [-1.0, 1.0]:
		for k: int in range(r):
			var t0: float = float(k) / float(r)
			var t1: float = float(k + 1) / float(r)
			for j: int in range(3):
				_quad(Vector3(s * xs[j], 0.865 - 0.247 * t0 - sag * t0 * (1.0 - t0) + lift * t0 * t0 * (1.0 if absf(xs[j]) > 0.35 else 0.0), s * 0.46 * t0), Vector3(s * xs[j], 0.865 - 0.247 * t1 - sag * t1 * (1.0 - t1) + (0.007 if k < r - 1 else 0.0) + lift * t1 * t1 * (1.0 if absf(xs[j]) > 0.35 else 0.0), s * 0.46 * t1), Vector3(s * xs[j + 1], 0.865 - 0.247 * t1 - sag * t1 * (1.0 - t1) + (0.007 if k < r - 1 else 0.0) + lift * t1 * t1 * (1.0 if absf(xs[j + 1]) > 0.35 else 0.0), s * 0.46 * t1), Vector3(s * xs[j + 1], 0.865 - 0.247 * t0 - sag * t0 * (1.0 - t0) + lift * t0 * t0 * (1.0 if absf(xs[j + 1]) > 0.35 else 0.0), s * 0.46 * t0), TILE)
				_quad(Vector3(s * xs[j + 1], 0.843 - 0.247 * t0 - sag * t0 * (1.0 - t0) + lift * t0 * t0 * (1.0 if absf(xs[j + 1]) > 0.35 else 0.0), s * 0.46 * t0), Vector3(s * xs[j + 1], 0.843 - 0.247 * t1 - sag * t1 * (1.0 - t1) + lift * t1 * t1 * (1.0 if absf(xs[j + 1]) > 0.35 else 0.0), s * 0.46 * t1), Vector3(s * xs[j], 0.843 - 0.247 * t1 - sag * t1 * (1.0 - t1) + lift * t1 * t1 * (1.0 if absf(xs[j]) > 0.35 else 0.0), s * 0.46 * t1), Vector3(s * xs[j], 0.843 - 0.247 * t0 - sag * t0 * (1.0 - t0) + lift * t0 * t0 * (1.0 if absf(xs[j]) > 0.35 else 0.0), s * 0.46 * t0), WOOD)
		_quad(Vector3(s * 0.39, 0.812, 0.0), Vector3(s * 0.39, 0.668 - sag * 0.227, s * 0.305), Vector3(s * 0.39, 0.618, s * 0.305), Vector3(s * 0.39, 0.618, 0.0), CREAM)
		_quad(Vector3(-s * 0.39, 0.812, 0.0), Vector3(-s * 0.39, 0.618, 0.0), Vector3(-s * 0.39, 0.618, s * 0.305), Vector3(-s * 0.39, 0.668 - sag * 0.227, s * 0.305), CREAM)
	_cut()
	_rod(Vector3(-0.485, 0.832, 0.0), Vector3(0.485, 0.832, 0.0), 0.013, WOOD, -1.0, 4)
	_rod(Vector3(-0.39, 0.285, -0.31), Vector3(0.39, 0.285, -0.31), 0.011, WOOD, -1.0, 4)
	_rod(Vector3(-0.39, 0.130, -0.31), Vector3(0.39, 0.130, -0.31), 0.009, WOOD, -1.0, 4)
	for s: float in [-1.0, 1.0]:
		_box(0.0, 0.618, s * 0.31, 0.88, 0.040, 0.036, WOOD)
		_rod(Vector3(-0.485, 0.708 - sag * 0.25, s * 0.23), Vector3(0.485, 0.708 - sag * 0.25, s * 0.23), 0.011, WOOD, -1.0, 4)
	for i: int in range(n + 1):
		var cx: float = -0.39 + 0.78 * float(i) / float(n)
		_rod(Vector3(cx, 0.618, -0.31), Vector3(cx, 0.618, 0.31), 0.013, WOOD, -1.0, 4)
		_rod(Vector3(cx, 0.618, 0.0), Vector3(cx, 0.836, 0.0), 0.012, WOOD, -1.0, 4)
		if i < n:
			_rod(Vector3(cx + 0.39 / float(n), 0.130, -0.31), Vector3(cx + 0.39 / float(n), 0.285, -0.31), 0.007, WOOD, -1.0, 4)
		for s: float in [-1.0, 1.0]:
			_rod(Vector3(cx, 0.080, s * 0.31), Vector3(cx, 0.145, s * 0.31), 0.026, CREAM, 0.020, 8)
			_rod(Vector3(cx, 0.142, s * 0.31), Vector3(cx, 0.625, s * 0.31), 0.016, RED, 0.014, 8)
			_rod(Vector3(cx, 0.614, s * 0.31), Vector3(cx, 0.658 - sag * 0.18, s * 0.31), 0.020, WOOD, 0.027, 4)
			_rod(Vector3(cx, 0.834, 0.0), Vector3(cx, 0.708 - sag * 0.25, s * 0.23), 0.010, WOOD, -1.0, 4)
			_rod(Vector3(cx, 0.708 - sag * 0.25, s * 0.23), Vector3(cx, 0.598, s * 0.445), 0.009, WOOD, -1.0, 4)
	_cut()
	_drum(0.896, 0.946, 0.024, 10, BRASS)
	_rod(Vector3(0.0, 0.942, 0.0), Vector3(0.0, 0.994, 0.0), 0.016, BRASS, 0.003, 8)
	_box(0.0, 0.618, 0.330, 0.19, 0.036, 0.014, BRASS)
	_box(0.0, 0.618, 0.334, 0.16, 0.024, 0.012, JADE)
	for s: float in [-1.0, 1.0]:
		_rod(Vector3(s * 0.478, 0.896, 0.0), Vector3(s * 0.492, 0.962, 0.0), 0.018, BRASS, 0.006, 6)
		_leaf(Vector3(s * 0.472, 0.618 + lift * 0.85, 0.445), Vector3(s * 0.488, 0.648 + lift, 0.472), Vector3(-0.010, 0.0, s * 0.010), BRASS)
		_leaf(Vector3(s * 0.472, 0.618 + lift * 0.85, -0.445), Vector3(s * 0.488, 0.648 + lift, -0.472), Vector3(0.010, 0.0, s * 0.010), BRASS)
		_rod(Vector3(-0.39, 0.593, s * 0.31), Vector3(0.39, 0.593, s * 0.31), 0.008, tint, -1.0, 4)
		_rod(Vector3(s * 0.25 if n == 1 else s * (0.39 - 0.39 / float(n)), 0.598, 0.31), Vector3(s * 0.25 if n == 1 else s * (0.39 - 0.39 / float(n)), 0.562, 0.31), 0.005, IRON, -1.0, 4)
		_rod(Vector3(s * 0.25 if n == 1 else s * (0.39 - 0.39 / float(n)), 0.564, 0.31), Vector3(s * 0.25 if n == 1 else s * (0.39 - 0.39 / float(n)), 0.508, 0.31), 0.023, LIGHT, 0.017, 8)

func _make_arched_span() -> void:
	var rise: float = 0.34 + curve * 0.22
	var cb: float = 0.035 + curve * 0.085
	for sx: float in [-0.445, 0.445]:
		_box(sx, 0.065, 0.0, 0.115, 0.13, 0.96, TILE)
		_box(sx, (0.57 + cb * 0.208) * 0.5, 0.0, 0.11, 0.57 + cb * 0.208, 0.89, tint)
		_box(sx * 1.088, 0.575 + cb * 0.208, 0.0, 0.03, 0.048, 0.96, TILE)
	for i: int in range(10):
		var p0: Vector3 = Vector3(-0.39 * cos(PI * i * 0.1), 0.11 + rise * sin(PI * i * 0.1), 0.0)
		var p1: Vector3 = Vector3(-0.39 * cos(PI * (i + 1) * 0.1), 0.11 + rise * sin(PI * (i + 1) * 0.1), 0.0)
		_quad(p0 + Vector3(0, 0, -0.41), p1 + Vector3(0, 0, -0.41), p1 + Vector3(0, 0, 0.41), p0 + Vector3(0, 0, 0.41), tint)
		_quad(Vector3(p0.x * 1.077, p0.y + 0.075 * sin(PI * i * 0.1), 0.41), Vector3(p1.x * 1.077, p1.y + 0.075 * sin(PI * (i + 1) * 0.1), 0.41), Vector3(p1.x * 1.077, p1.y + 0.075 * sin(PI * (i + 1) * 0.1), -0.41), Vector3(p0.x * 1.077, p0.y + 0.075 * sin(PI * i * 0.1), -0.41), CREAM)
		_quad(p0 + Vector3(0, 0, 0.432), p1 + Vector3(0, 0, 0.432), Vector3(p1.x * 1.077, p1.y + 0.075 * sin(PI * (i + 1) * 0.1), 0.432), Vector3(p0.x * 1.077, p0.y + 0.075 * sin(PI * i * 0.1), 0.432), CREAM if i % 2 == 0 else tint)
		_quad(p1 + Vector3(0, 0, -0.432), p0 + Vector3(0, 0, -0.432), Vector3(p0.x * 1.077, p0.y + 0.075 * sin(PI * i * 0.1), -0.432), Vector3(p1.x * 1.077, p1.y + 0.075 * sin(PI * (i + 1) * 0.1), -0.432), CREAM if i % 2 == 0 else tint)
		_quad(Vector3(-0.5 + i * 0.1, 0.59 + cb * (1.0 - (-0.5 + i * 0.1) * (-0.5 + i * 0.1) * 4.0), 0.475), Vector3(-0.4 + i * 0.1, 0.59 + cb * (1.0 - (-0.4 + i * 0.1) * (-0.4 + i * 0.1) * 4.0), 0.475), Vector3(-0.4 + i * 0.1, 0.59 + cb * (1.0 - (-0.4 + i * 0.1) * (-0.4 + i * 0.1) * 4.0), -0.475), Vector3(-0.5 + i * 0.1, 0.59 + cb * (1.0 - (-0.5 + i * 0.1) * (-0.5 + i * 0.1) * 4.0), -0.475), TILE)
		_quad(Vector3(-0.5 + i * 0.1, 0.548 + cb * (1.0 - (-0.5 + i * 0.1) * (-0.5 + i * 0.1) * 4.0), -0.475), Vector3(-0.4 + i * 0.1, 0.548 + cb * (1.0 - (-0.4 + i * 0.1) * (-0.4 + i * 0.1) * 4.0), -0.475), Vector3(-0.4 + i * 0.1, 0.548 + cb * (1.0 - (-0.4 + i * 0.1) * (-0.4 + i * 0.1) * 4.0), 0.475), Vector3(-0.5 + i * 0.1, 0.548 + cb * (1.0 - (-0.5 + i * 0.1) * (-0.5 + i * 0.1) * 4.0), 0.475), tint)
		_quad(Vector3(-0.5 + i * 0.1, 0.548 + cb * (1.0 - (-0.5 + i * 0.1) * (-0.5 + i * 0.1) * 4.0), 0.475), Vector3(-0.4 + i * 0.1, 0.548 + cb * (1.0 - (-0.4 + i * 0.1) * (-0.4 + i * 0.1) * 4.0), 0.475), Vector3(-0.4 + i * 0.1, 0.59 + cb * (1.0 - (-0.4 + i * 0.1) * (-0.4 + i * 0.1) * 4.0), 0.475), Vector3(-0.5 + i * 0.1, 0.59 + cb * (1.0 - (-0.5 + i * 0.1) * (-0.5 + i * 0.1) * 4.0), 0.475), CREAM)
		_quad(Vector3(-0.4 + i * 0.1, 0.548 + cb * (1.0 - (-0.4 + i * 0.1) * (-0.4 + i * 0.1) * 4.0), -0.475), Vector3(-0.5 + i * 0.1, 0.548 + cb * (1.0 - (-0.5 + i * 0.1) * (-0.5 + i * 0.1) * 4.0), -0.475), Vector3(-0.5 + i * 0.1, 0.59 + cb * (1.0 - (-0.5 + i * 0.1) * (-0.5 + i * 0.1) * 4.0), -0.475), Vector3(-0.4 + i * 0.1, 0.59 + cb * (1.0 - (-0.4 + i * 0.1) * (-0.4 + i * 0.1) * 4.0), -0.475), CREAM)
	_cut()
	for i: int in range(bays + 1):
		var px: float = -0.46 + 0.92 * float(i) / float(bays)
		var py: float = 0.59 + cb * (1.0 - px * px * 4.0)
		for sz: float in [-1.0, 1.0]:
			_box(px, py + 0.11, sz * 0.435, 0.036, 0.24, 0.046, CREAM)
			if absf(px) < 0.36:
				_box(px, (0.08 + (rise + 0.07) * sqrt(maxf(0.0, 1.0 - (px / 0.42) * (px / 0.42))) + py) * 0.5, sz * 0.385, 0.032, py - 0.12 - (rise + 0.07) * sqrt(maxf(0.0, 1.0 - (px / 0.42) * (px / 0.42))), 0.042, tint)
	for i: int in range(10):
		for sz: float in [-1.0, 1.0]:
			_rod(Vector3(-0.46 + i * 0.092, 0.815 + cb * (1.0 - (-0.46 + i * 0.092) * (-0.46 + i * 0.092) * 4.0), sz * 0.435), Vector3(-0.368 + i * 0.092, 0.815 + cb * (1.0 - (-0.368 + i * 0.092) * (-0.368 + i * 0.092) * 4.0), sz * 0.435), 0.017, TILE, -1.0, 4)
			_rod(Vector3(-0.46 + i * 0.092, 0.615 + cb * (1.0 - (-0.46 + i * 0.092) * (-0.46 + i * 0.092) * 4.0), sz * 0.435), Vector3(-0.368 + i * 0.092, 0.615 + cb * (1.0 - (-0.368 + i * 0.092) * (-0.368 + i * 0.092) * 4.0), sz * 0.435), 0.014, tint, -1.0, 4)
			_rod(Vector3(-0.39 * cos(PI * i * 0.1), 0.11 + rise * sin(PI * i * 0.1), sz * 0.44), Vector3(-0.39 * cos(PI * (i + 1) * 0.1), 0.11 + rise * sin(PI * (i + 1) * 0.1), sz * 0.44), 0.016, CREAM, -1.0, 4)
	_cut()
	for sz: float in [-1.0, 1.0]:
		_box(0.0, 0.148 + rise, sz * 0.452, 0.068, 0.084, 0.038, RED)
		_quad(Vector3(-0.02 * sz, 0.148 + rise, sz * 0.473), Vector3(0.0, 0.122 + rise, sz * 0.473), Vector3(0.02 * sz, 0.148 + rise, sz * 0.473), Vector3(0.0, 0.174 + rise, sz * 0.473), BRASS)
		_rod(Vector3(-0.468, 0.34, sz * 0.455), Vector3(-0.422, 0.34, sz * 0.455), 0.01, IRON, -1.0, 4)
		_rod(Vector3(0.422, 0.34, sz * 0.455), Vector3(0.468, 0.34, sz * 0.455), 0.01, IRON, -1.0, 4)
		for i: int in range(bays + 1):
			var fx: float = -0.46 + 0.92 * float(i) / float(bays)
			var fy: float = 0.59 + cb * (1.0 - fx * fx * 4.0)
			_rod(Vector3(fx, fy + 0.23, sz * 0.435), Vector3(fx, fy + (0.285 if i == 0 or i == bays else 0.278), sz * 0.435), 0.019 if i == 0 or i == bays else 0.022, LIGHT if i == 0 or i == bays else BRASS, 0.019 if i == 0 or i == bays else 0.005, 6)
			if i == 0 or i == bays:
				_rod(Vector3(fx, fy + 0.284, sz * 0.435), Vector3(fx, fy + 0.322, sz * 0.435), 0.032, BRASS, 0.004, 6)
			if i < bays:
				var bx: float = fx + 0.46 / float(bays)
				_leaf(Vector3(bx, 0.622 + cb * (1.0 - bx * bx * 4.0), sz * 0.435), Vector3(bx - minf(0.042, 0.28 / float(bays)), 0.725 + cb * (1.0 - bx * bx * 4.0), sz * 0.435), Vector3(0.0, 0.022, 0.0), JADE)
				_leaf(Vector3(bx, 0.622 + cb * (1.0 - bx * bx * 4.0), sz * 0.435), Vector3(bx + minf(0.042, 0.28 / float(bays)), 0.725 + cb * (1.0 - bx * bx * 4.0), sz * 0.435), Vector3(0.0, 0.022, 0.0), JADE)
				for r: int in range(rows):
					_rod(Vector3(fx + 0.016, fy + 0.032 + 0.185 * float(r + 1) / float(rows + 1), sz * 0.435), Vector3(fx + 0.92 / float(bays) - 0.016, 0.59 + cb * (1.0 - (fx + 0.92 / float(bays)) * (fx + 0.92 / float(bays)) * 4.0) + 0.032 + 0.185 * float(r + 1) / float(rows + 1), sz * 0.435), 0.006, IRON, -1.0, 4)

func _make_bamboo_hedge() -> void:
	var stone: Color = TILE.lerp(CREAM, 0.25)
	var post_col: Color = WOOD.lerp(JADE, 0.22).darkened(0.14)
	var culm_col: Color = WOOD.lerp(CREAM, 0.18).lerp(tint, 0.1)
	var xs: Array[float] = []
	var zs: Array[float] = []
	for i: int in range(bays + 1):
		xs.append(-0.46 + float(i) / float(bays) * 0.92)
		zs.append((sin(float(i) / float(bays) * PI) - 0.5) * curve * 0.9)
	for i: int in range(bays + 1):
		_box(xs[i], 0.08, zs[i], 0.072, 0.16, 0.42, stone)
		_rod(Vector3(xs[i], 0.12, zs[i]), Vector3(xs[i], 0.88 if (i == 0 or i == bays) else 0.8, zs[i]), 0.024, post_col, 0.019, 6)
		if i < bays:
			_quad(Vector3(xs[i], 0.0, zs[i] + 0.16), Vector3(xs[i + 1], 0.0, zs[i + 1] + 0.16), Vector3(xs[i + 1], 0.12, zs[i + 1] + 0.16), Vector3(xs[i], 0.12, zs[i] + 0.16), stone)
			_quad(Vector3(xs[i + 1], 0.0, zs[i + 1] - 0.16), Vector3(xs[i], 0.0, zs[i] - 0.16), Vector3(xs[i], 0.12, zs[i] - 0.16), Vector3(xs[i + 1], 0.12, zs[i + 1] - 0.16), stone)
			_quad(Vector3(xs[i], 0.12, zs[i] + 0.16), Vector3(xs[i + 1], 0.12, zs[i + 1] + 0.16), Vector3(xs[i + 1], 0.12, zs[i + 1] - 0.16), Vector3(xs[i], 0.12, zs[i] - 0.16), stone.lightened(0.08))
			_rod(Vector3(xs[i], 0.15, zs[i]), Vector3(xs[i + 1], 0.15, zs[i + 1]), 0.015, post_col, -1.0, 6)
			_rod(Vector3(xs[i], 0.54, zs[i]), Vector3(xs[i + 1], 0.54, zs[i + 1]), 0.014, post_col, -1.0, 6)
			_rod(Vector3(xs[i], 0.72, zs[i]), Vector3(xs[i + 1], 0.72, zs[i + 1]), 0.017, post_col.darkened(0.1), -1.0, 6)
			for k: int in range(5):
				var t: float = (float(k) + 0.5) / 5.0
				_rod(Vector3(lerpf(xs[i], xs[i + 1], t), 0.1, lerpf(zs[i], zs[i + 1], t) + (0.016 if k % 2 == 0 else -0.016)), Vector3(lerpf(xs[i], xs[i + 1], t), 0.74 + float(k % 2) * 0.03, lerpf(zs[i], zs[i + 1], t) + (0.016 if k % 2 == 0 else -0.016)), 0.008, culm_col, 0.006, 5)
	_cut()
	for i: int in range(bays + 1):
		for r: int in range(rows):
			var ry: float = 0.22 + (float(r) + 0.5) / float(rows) * 0.26
			_rod(Vector3(xs[i], ry - 0.018, zs[i]), Vector3(xs[i], ry + 0.018, zs[i]), 0.029, IRON, -1.0, 6)
			if i < bays:
				_rod(Vector3(xs[i], ry, zs[i] + 0.042), Vector3(xs[i + 1], ry, zs[i + 1] + 0.042), 0.007, culm_col.darkened(0.15), -1.0, 5)
				_rod(Vector3(xs[i], ry, zs[i] - 0.042), Vector3(xs[i + 1], ry, zs[i + 1] - 0.042), 0.007, culm_col.darkened(0.15), -1.0, 5)
		if i < bays:
			_rod(Vector3(xs[i], 0.15, zs[i] + 0.03), Vector3(xs[i + 1], 0.54, zs[i + 1] + 0.03), 0.007, post_col, -1.0, 5)
			_rod(Vector3(xs[i], 0.54, zs[i] - 0.03), Vector3(xs[i + 1], 0.15, zs[i + 1] - 0.03), 0.007, post_col, -1.0, 5)
			_rod(Vector3(xs[i], 0.54, zs[i] + 0.02), Vector3(xs[i + 1], 0.72, zs[i + 1] + 0.02), 0.009, culm_col, -1.0, 5)
			_rod(Vector3(xs[i], 0.72, zs[i] - 0.02), Vector3(xs[i + 1], 0.54, zs[i + 1] - 0.02), 0.009, culm_col, -1.0, 5)
	_cut()
	for i: int in range(bays + 1):
		_rod(Vector3(xs[i], (0.88 if (i == 0 or i == bays) else 0.8) - 0.04, zs[i]), Vector3(xs[i], (0.88 if (i == 0 or i == bays) else 0.8) + 0.015, zs[i]), 0.025, BRASS.lerp(LIGHT, 0.12), 0.021, 6)
		_rod(Vector3(xs[i], (0.88 if (i == 0 or i == bays) else 0.8) + 0.01, zs[i]), Vector3(xs[i], (0.88 if (i == 0 or i == bays) else 0.8) + (0.08 if (i == 0 or i == bays) else 0.055), zs[i]), 0.02, RED.lerp(tint, 0.1), 0.004, 6)
		if i < bays:
			_quad(Vector3((xs[i] + xs[i + 1]) * 0.5, 0.578, (zs[i] + zs[i + 1]) * 0.5 + 0.038), Vector3((xs[i] + xs[i + 1]) * 0.5 + minf(0.048, 0.32 / float(bays)), 0.63, (zs[i] + zs[i + 1]) * 0.5 + 0.038), Vector3((xs[i] + xs[i + 1]) * 0.5, 0.682, (zs[i] + zs[i + 1]) * 0.5 + 0.038), Vector3((xs[i] + xs[i + 1]) * 0.5 - minf(0.048, 0.32 / float(bays)), 0.63, (zs[i] + zs[i + 1]) * 0.5 + 0.038), RED.lerp(tint, 0.1))
			_quad(Vector3((xs[i] + xs[i + 1]) * 0.5 - minf(0.048, 0.32 / float(bays)), 0.63, (zs[i] + zs[i + 1]) * 0.5 - 0.038), Vector3((xs[i] + xs[i + 1]) * 0.5, 0.682, (zs[i] + zs[i + 1]) * 0.5 - 0.038), Vector3((xs[i] + xs[i + 1]) * 0.5 + minf(0.048, 0.32 / float(bays)), 0.63, (zs[i] + zs[i + 1]) * 0.5 - 0.038), Vector3((xs[i] + xs[i + 1]) * 0.5, 0.578, (zs[i] + zs[i + 1]) * 0.5 - 0.038), RED.lerp(tint, 0.1))
			_rod(Vector3((xs[i] + xs[i + 1]) * 0.5, 0.63, (zs[i] + zs[i + 1]) * 0.5 - 0.046), Vector3((xs[i] + xs[i + 1]) * 0.5, 0.63, (zs[i] + zs[i + 1]) * 0.5 + 0.046), 0.011, BRASS, -1.0, 6)
			_rod(Vector3((xs[i] + xs[i + 1]) * 0.5, 0.54, (zs[i] + zs[i + 1]) * 0.5), Vector3((xs[i] + xs[i + 1]) * 0.5, 0.585, (zs[i] + zs[i + 1]) * 0.5), 0.007, RED.darkened(0.15), -1.0, 4)
			for k: int in range(4):
				var tb: Vector3 = Vector3(lerpf(xs[i], xs[i + 1], (float(k) + 0.5) / 4.0), 0.7, lerpf(zs[i], zs[i + 1], (float(k) + 0.5) / 4.0))
				var tt: Vector3 = tb + Vector3((float(k) - 1.5) * 0.072 / float(bays), 0.21 + float(k % 2) * 0.06, (1.0 if k % 2 == 0 else -1.0) * 0.11)
				_rod(tb, tt, 0.006, culm_col, 0.0025, 4)
				_leaf(tb.lerp(tt, 0.55), tt + Vector3((1.0 if k % 2 == 0 else -1.0) * 0.025, -0.02, (1.0 if k % 2 == 0 else -1.0) * 0.06), Vector3(0.012, 0.008, 0.0), JADE.lerp(CREAM, 0.08).lerp(tint, 0.12))
				_leaf(tb.lerp(tt, 0.35), tb + Vector3((1.0 if k % 2 == 0 else -1.0) * 0.032, -0.02, (1.0 if k % 2 == 0 else -1.0) * 0.095), Vector3(0.012, 0.006, 0.0), JADE.lerp(CREAM, 0.08).lerp(tint, 0.12).darkened(0.12))

func _make_woven_fence() -> void:
	var n: int = clampi(bays, 1, 10)
	var rn: int = clampi(rows, 1, 8)
	var cv: float = clampf(curve, 0.0, 0.38) * 0.80
	var dy: float = 0.44 / float(rn)
	var pts: Array[Vector3] = []
	var mids: Array[Vector3] = []
	for i: int in range(n + 1):
		var u: float = float(i) / float(n)
		pts.append(Vector3(-0.44 + 0.88 * u, 0.0, (sin(u * PI) - 0.5) * cv))
		mids.append(Vector3(-0.44 + 0.88 * (u + 0.5 / float(n)), 0.0, (sin((u + 0.5 / float(n)) * PI) - 0.5) * cv))
	for i: int in range(n + 1):
		var ep: bool = i == 0 or i == n
		_box(pts[i].x, 0.045, pts[i].z, 0.056 if ep else 0.046, 0.09, 0.36 if ep else 0.30, TILE)
		_box(pts[i].x, 0.465 if ep else 0.44, pts[i].z, 0.026 if ep else 0.021, 0.87 if ep else 0.82, 0.22 if ep else 0.18, WOOD)
		if i < n:
			_rod(pts[i] + Vector3.UP * 0.040, pts[i + 1] + Vector3.UP * 0.040, 0.040, TILE, -1, 6)
			_rod(pts[i] + Vector3.UP * 0.145, pts[i + 1] + Vector3.UP * 0.145, 0.013, WOOD, -1, 6)
			_rod(pts[i] + Vector3.UP * 0.680, pts[i + 1] + Vector3.UP * 0.680, 0.013, WOOD, -1, 6)
			_rod(pts[i] + Vector3.UP * 0.852, pts[i + 1] + Vector3.UP * 0.852, 0.022, TILE, -1, 6)
			for r: int in range(rn):
				var sd: float = 0.068 if r % 2 == 0 else -0.068
				for s: int in range(4):
					_rod(Vector3(-0.44 + 0.88 * (float(i) + float(s) * 0.25) / float(n), 0.19 + (float(r) + 0.5) * dy, (sin((float(i) + float(s) * 0.25) / float(n) * PI) - 0.5) * cv + sin(float(s) * PI * 0.5) * sd), Vector3(-0.44 + 0.88 * (float(i) + float(s + 1) * 0.25) / float(n), 0.19 + (float(r) + 0.5) * dy, (sin((float(i) + float(s + 1) * 0.25) / float(n) * PI) - 0.5) * cv + sin(float(s + 1) * PI * 0.5) * sd), minf(0.015, dy * 0.24), WOOD if r % 2 == 0 else CREAM.lerp(tint, 0.22), -1, 4)
	_cut()
	for i: int in range(n + 1):
		_box(pts[i].x, 0.096, pts[i].z, 0.064 if i == 0 or i == n else 0.054, 0.022, 0.40 if i == 0 or i == n else 0.34, CREAM)
		if i < n:
			_rod(pts[i] + Vector3.UP * 0.086, pts[i + 1] + Vector3.UP * 0.086, 0.017, CREAM, -1, 5)
			_rod(pts[i] + Vector3.UP * 0.878, pts[i + 1] + Vector3.UP * 0.878, 0.012, RED, -1, 5)
			_rod(pts[i] + Vector3(0.0, 0.832, 0.095), pts[i + 1] + Vector3(0.0, 0.832, 0.095), 0.014, TILE, -1, 4)
			_rod(pts[i] + Vector3(0.0, 0.832, -0.095), pts[i + 1] + Vector3(0.0, 0.832, -0.095), 0.014, TILE, -1, 4)
			_rod(pts[i] + Vector3.UP * 0.680, mids[i] + Vector3.UP * 0.835, 0.010, CREAM, -1, 4)
			_rod(mids[i] + Vector3.UP * 0.835, pts[i + 1] + Vector3.UP * 0.680, 0.010, CREAM, -1, 4)
			_rod(Vector3(-0.44 + 0.88 * (float(i) + 0.25) / float(n), 0.145, (sin((float(i) + 0.25) / float(n) * PI) - 0.5) * cv), Vector3(-0.44 + 0.88 * (float(i) + 0.25) / float(n), 0.680, (sin((float(i) + 0.25) / float(n) * PI) - 0.5) * cv), 0.012, WOOD, -1, 5)
			_rod(Vector3(-0.44 + 0.88 * (float(i) + 0.75) / float(n), 0.145, (sin((float(i) + 0.75) / float(n) * PI) - 0.5) * cv), Vector3(-0.44 + 0.88 * (float(i) + 0.75) / float(n), 0.680, (sin((float(i) + 0.75) / float(n) * PI) - 0.5) * cv), 0.012, WOOD, -1, 5)
	_cut()
	for i: int in range(n + 1):
		var ep: bool = i == 0 or i == n
		_rod(pts[i] + Vector3.UP * (0.892 if ep else 0.842), pts[i] + Vector3.UP * (0.918 if ep else 0.868), 0.025 if ep else 0.022, RED, -1, 6)
		if ep:
			_rod(pts[i] + Vector3.UP * 0.915, pts[i] + Vector3.UP * 0.952, 0.021, LIGHT, -1, 6)
		_rod(pts[i] + Vector3.UP * (0.948 if ep else 0.864), pts[i] + Vector3.UP * (0.998 if ep else 0.920), 0.025 if ep else 0.020, BRASS, 0.002, 6)
		_rod(pts[i] + Vector3(0.0, 0.680, -0.14), pts[i] + Vector3(0.0, 0.680, 0.14), 0.009, IRON, -1, 5)
		if i < n:
			_leaf(mids[i] + Vector3.UP * 0.682, mids[i] + Vector3.UP * 0.848, Vector3(0.028, 0.0, 0.0), JADE)
			_leaf(mids[i] + Vector3(0.0, 0.758, -0.055), mids[i] + Vector3(0.0, 0.758, 0.055), Vector3(0.0, 0.028, 0.0), JADE)
			_rod(Vector3(-0.44 + 0.88 * (float(i) + 0.25) / float(n), 0.680, (sin((float(i) + 0.25) / float(n) * PI) - 0.5) * cv - 0.060), Vector3(-0.44 + 0.88 * (float(i) + 0.25) / float(n), 0.680, (sin((float(i) + 0.25) / float(n) * PI) - 0.5) * cv + 0.060), 0.011, BRASS, -1, 4)
			_rod(Vector3(-0.44 + 0.88 * (float(i) + 0.75) / float(n), 0.680, (sin((float(i) + 0.75) / float(n) * PI) - 0.5) * cv - 0.060), Vector3(-0.44 + 0.88 * (float(i) + 0.75) / float(n), 0.680, (sin((float(i) + 0.75) / float(n) * PI) - 0.5) * cv + 0.060), 0.011, BRASS, -1, 4)

func _make_pagoda_drum() -> void:
	_drum(0.0, 0.068, 0.365, 12, CREAM)
	_drum(0.068, 0.985, 0.222, 12, IRON)
	_box(0.0, 0.042, 0.418, 0.19, 0.084, 0.058, CREAM)
	for i:int in range(8):
		var u0:Vector3 = Vector3(sin((float(i) - 0.5) * PI * 0.25), 0.0, cos((float(i) - 0.5) * PI * 0.25))
		var u1:Vector3 = Vector3(sin((float(i) + 0.5) * PI * 0.25), 0.0, cos((float(i) + 0.5) * PI * 0.25))
		var ya:float = 0.084 if i == 0 else 0.215
		_quad(u0 * 0.435, u1 * 0.435, u1 * 0.415 + Vector3.UP * 0.070, u0 * 0.415 + Vector3.UP * 0.070, CREAM)
		_quad(u0 * 0.415 + Vector3.UP * 0.070, u1 * 0.415 + Vector3.UP * 0.070, u1 * 0.345 + Vector3.UP * 0.070, u0 * 0.345 + Vector3.UP * 0.070, CREAM)
		_quad(u0 * 0.358 + Vector3.UP * 0.070, u1 * 0.358 + Vector3.UP * 0.070, u1 * (0.358 - (ya - 0.070) * 0.0937) + Vector3.UP * ya, u0 * (0.358 - (ya - 0.070) * 0.0937) + Vector3.UP * ya, tint)
		_quad(u0 * (0.358 - (ya - 0.070) * 0.0937) + Vector3.UP * ya, u0.lerp(u1, 0.22) * (0.358 - (ya - 0.070) * 0.0937) + Vector3.UP * ya, u0.lerp(u1, 0.22) * 0.318 + Vector3.UP * 0.500, u0 * 0.318 + Vector3.UP * 0.500, tint)
		_quad(u0.lerp(u1, 0.78) * (0.358 - (ya - 0.070) * 0.0937) + Vector3.UP * ya, u1 * (0.358 - (ya - 0.070) * 0.0937) + Vector3.UP * ya, u1 * 0.318 + Vector3.UP * 0.500, u0.lerp(u1, 0.78) * 0.318 + Vector3.UP * 0.500, tint)
		_quad(u0 * 0.318 + Vector3.UP * 0.500, u1 * 0.318 + Vector3.UP * 0.500, u1 * 0.306 + Vector3.UP * 0.625, u0 * 0.306 + Vector3.UP * 0.625, tint)
		_quad(u0.lerp(u1, 0.22) * (0.336 - (ya - 0.070) * 0.0937) + Vector3.UP * ya, u0.lerp(u1, 0.78) * (0.336 - (ya - 0.070) * 0.0937) + Vector3.UP * ya, u0.lerp(u1, 0.78) * 0.296 + Vector3.UP * 0.500, u0.lerp(u1, 0.22) * 0.296 + Vector3.UP * 0.500, LIGHT)
		_quad(u0 * 0.308 + Vector3.UP * 0.625, u1 * 0.308 + Vector3.UP * 0.625, u1 * 0.332 + Vector3.UP * 0.692, u0 * 0.332 + Vector3.UP * 0.692, RED)
		_quad(u0 * 0.278 + Vector3.UP * 0.855, u1 * 0.278 + Vector3.UP * 0.855, u1 * 0.258 + Vector3.UP * 0.985, u0 * 0.258 + Vector3.UP * 0.985, JADE)
		for k:int in range(maxi(1, mini(rows, 6))):
			var t0:float = float(k) / float(maxi(1, mini(rows, 6)))
			var t1:float = float(k + 1) / float(maxi(1, mini(rows, 6)))
			_quad(u0 * lerpf(0.256, 0.468, t1) * (1.0 + t1 * t1 * (0.02 + curve * 0.045)) + Vector3.UP * (0.865 - 0.175 * t1 - 0.045 * sin(t1 * PI) + t1 * t1 * (0.018 + curve * 0.105)), (u0 + u1) * 0.5 * lerpf(0.256, 0.468, t1) + Vector3.UP * (0.865 - 0.175 * t1 - 0.045 * sin(t1 * PI) + t1 * t1 * curve * 0.04), (u0 + u1) * 0.5 * lerpf(0.256, 0.468, t0) + Vector3.UP * (0.865 - 0.175 * t0 - 0.045 * sin(t0 * PI) + t0 * t0 * curve * 0.04), u0 * lerpf(0.256, 0.468, t0) * (1.0 + t0 * t0 * (0.02 + curve * 0.045)) + Vector3.UP * (0.865 - 0.175 * t0 - 0.045 * sin(t0 * PI) + t0 * t0 * (0.018 + curve * 0.105)), TILE)
			_quad((u0 + u1) * 0.5 * lerpf(0.256, 0.468, t1) + Vector3.UP * (0.865 - 0.175 * t1 - 0.045 * sin(t1 * PI) + t1 * t1 * curve * 0.04), u1 * lerpf(0.256, 0.468, t1) * (1.0 + t1 * t1 * (0.02 + curve * 0.045)) + Vector3.UP * (0.865 - 0.175 * t1 - 0.045 * sin(t1 * PI) + t1 * t1 * (0.018 + curve * 0.105)), u1 * lerpf(0.256, 0.468, t0) * (1.0 + t0 * t0 * (0.02 + curve * 0.045)) + Vector3.UP * (0.865 - 0.175 * t0 - 0.045 * sin(t0 * PI) + t0 * t0 * (0.018 + curve * 0.105)), (u0 + u1) * 0.5 * lerpf(0.256, 0.468, t0) + Vector3.UP * (0.865 - 0.175 * t0 - 0.045 * sin(t0 * PI) + t0 * t0 * curve * 0.04), TILE)
			_quad(u0 * lerpf(0.256, 0.468, t0) * (1.0 + t0 * t0 * (0.02 + curve * 0.045)) + Vector3.UP * (0.849 - 0.175 * t0 - 0.045 * sin(t0 * PI) + t0 * t0 * (0.018 + curve * 0.105)), (u0 + u1) * 0.5 * lerpf(0.256, 0.468, t0) + Vector3.UP * (0.849 - 0.175 * t0 - 0.045 * sin(t0 * PI) + t0 * t0 * curve * 0.04), (u0 + u1) * 0.5 * lerpf(0.256, 0.468, t1) + Vector3.UP * (0.849 - 0.175 * t1 - 0.045 * sin(t1 * PI) + t1 * t1 * curve * 0.04), u0 * lerpf(0.256, 0.468, t1) * (1.0 + t1 * t1 * (0.02 + curve * 0.045)) + Vector3.UP * (0.849 - 0.175 * t1 - 0.045 * sin(t1 * PI) + t1 * t1 * (0.018 + curve * 0.105)), WOOD)
			_quad((u0 + u1) * 0.5 * lerpf(0.256, 0.468, t0) + Vector3.UP * (0.849 - 0.175 * t0 - 0.045 * sin(t0 * PI) + t0 * t0 * curve * 0.04), u1 * lerpf(0.256, 0.468, t0) * (1.0 + t0 * t0 * (0.02 + curve * 0.045)) + Vector3.UP * (0.849 - 0.175 * t0 - 0.045 * sin(t0 * PI) + t0 * t0 * (0.018 + curve * 0.105)), u1 * lerpf(0.256, 0.468, t1) * (1.0 + t1 * t1 * (0.02 + curve * 0.045)) + Vector3.UP * (0.849 - 0.175 * t1 - 0.045 * sin(t1 * PI) + t1 * t1 * (0.018 + curve * 0.105)), (u0 + u1) * 0.5 * lerpf(0.256, 0.468, t1) + Vector3.UP * (0.849 - 0.175 * t1 - 0.045 * sin(t1 * PI) + t1 * t1 * curve * 0.04), WOOD)
	_cut()
	_rod(Vector3(0.0746, 0.172, 0.3215), Vector3(0.1538, 0.172, 0.3714), 0.009, WOOD, -1, 4)
	for i:int in range(8):
		var u0:Vector3 = Vector3(sin((float(i) - 0.5) * PI * 0.25), 0.0, cos((float(i) - 0.5) * PI * 0.25))
		var u1:Vector3 = Vector3(sin((float(i) + 0.5) * PI * 0.25), 0.0, cos((float(i) + 0.5) * PI * 0.25))
		var ya:float = 0.084 if i == 0 else 0.215
		_rod(u0 * 0.360 + Vector3.UP * 0.068, u0 * 0.308 + Vector3.UP * 0.625, 0.016, WOOD, 0.013, 4)
		_rod(u0 * 0.402 + Vector3.UP * 0.068, u0 * 0.402 + Vector3.UP * 0.180, 0.010, WOOD, -1, 4)
		_rod(u0 * 0.402 + Vector3.UP * 0.172, (u0.lerp(u1, 0.22) * 0.348 if i == 0 else u1 * 0.402) + Vector3.UP * 0.172, 0.009, WOOD, -1, 4)
		_rod(u0.lerp(u1, 0.22) * (0.347 - (ya - 0.070) * 0.0937) + Vector3.UP * ya, u0.lerp(u1, 0.22) * 0.307 + Vector3.UP * 0.502, 0.014, CREAM, -1, 4)
		_rod(u0.lerp(u1, 0.78) * (0.347 - (ya - 0.070) * 0.0937) + Vector3.UP * ya, u0.lerp(u1, 0.78) * 0.307 + Vector3.UP * 0.502, 0.014, CREAM, -1, 4)
		_rod(u0.lerp(u1, 0.18) * 0.320 + Vector3.UP * 0.502, u0.lerp(u1, 0.82) * 0.320 + Vector3.UP * 0.502, 0.013, CREAM, -1, 4)
		_leaf(u0 * 0.312 + Vector3.UP * 0.625, u0 * 0.435 + Vector3.UP * (0.701 + curve * 0.075), Vector3.UP * 0.024, WOOD)
		for j:int in range(maxi(1, mini(bays, 4)) if i > 0 else 0):
			_rod(u0.lerp(u1, float(j + 1) / float(maxi(1, mini(bays, 4)) + 1)) * 0.402 + Vector3.UP * 0.068, u0.lerp(u1, float(j + 1) / float(maxi(1, mini(bays, 4)) + 1)) * 0.402 + Vector3.UP * 0.172, 0.006, WOOD, -1, 4)
		for k:int in range(maxi(1, mini(rows, 6))):
			_rod(u0 * lerpf(0.256, 0.468, float(k) / float(maxi(1, mini(rows, 6)))) * (1.0 + pow(float(k) / float(maxi(1, mini(rows, 6))), 2.0) * (0.02 + curve * 0.045)) + Vector3.UP * (0.873 - 0.175 * float(k) / float(maxi(1, mini(rows, 6))) - 0.045 * sin(float(k) / float(maxi(1, mini(rows, 6))) * PI) + pow(float(k) / float(maxi(1, mini(rows, 6))), 2.0) * (0.018 + curve * 0.105)), u0 * lerpf(0.256, 0.468, float(k + 1) / float(maxi(1, mini(rows, 6)))) * (1.0 + pow(float(k + 1) / float(maxi(1, mini(rows, 6))), 2.0) * (0.02 + curve * 0.045)) + Vector3.UP * (0.873 - 0.175 * float(k + 1) / float(maxi(1, mini(rows, 6))) - 0.045 * sin(float(k + 1) / float(maxi(1, mini(rows, 6))) * PI) + pow(float(k + 1) / float(maxi(1, mini(rows, 6))), 2.0) * (0.018 + curve * 0.105)), 0.013, IRON, 0.010, 4)
	_cut()
	_box(0.0, 0.562, 0.296, 0.15, 0.056, 0.024, RED)
	for i:int in range(8):
		var u0:Vector3 = Vector3(sin((float(i) - 0.5) * PI * 0.25), 0.0, cos((float(i) - 0.5) * PI * 0.25))
		var p:Vector3 = u0 * (0.468 * (1.02 + curve * 0.045)) + Vector3.UP * (0.708 + curve * 0.105)
		_rod(p, p + u0 * 0.024 + Vector3.UP * 0.048, 0.009, BRASS, 0.003, 4)
		_rod(p - Vector3.UP * 0.012, p - Vector3.UP * 0.056, 0.003, IRON, -1, 3)
		_rod(p - Vector3.UP * 0.052, p - Vector3.UP * 0.088, 0.015, LIGHT, 0.012, 4)
		_leaf(p - Vector3.UP * 0.086, p - Vector3.UP * 0.114, Vector3(u0.z, 0.0, -u0.x) * 0.008, RED)

func _make_gate_canopy() -> void:
	_box(0.0, 0.62, -0.465, 0.99, 0.46, 0.07, CREAM)
	_box(0.0, 0.890, -0.44, 0.98, 0.072, 0.10, TILE)
	for j: int in range(rows):
		var t0: float = float(j) / float(rows)
		var t1: float = float(j + 1) / float(rows)
		for i: int in range(bays * 2):
			var u0: float = -1.0 + float(i) / float(bays)
			var u1: float = -1.0 + float(i + 1) / float(bays)
			var p00: Vector3 = Vector3(u0 * 0.48, 0.855 - 0.345 * t0 - curve * 0.16 * t0 * (1.0 - t0) + curve * 0.42 * u0 * u0 * t0 * t0, -0.44 + 0.90 * t0)
			var p10: Vector3 = Vector3(u1 * 0.48, 0.855 - 0.345 * t0 - curve * 0.16 * t0 * (1.0 - t0) + curve * 0.42 * u1 * u1 * t0 * t0, -0.44 + 0.90 * t0)
			var p11: Vector3 = Vector3(u1 * 0.48, 0.855 - 0.345 * t1 - curve * 0.16 * t1 * (1.0 - t1) + curve * 0.42 * u1 * u1 * t1 * t1, -0.44 + 0.90 * t1)
			var p01: Vector3 = Vector3(u0 * 0.48, 0.855 - 0.345 * t1 - curve * 0.16 * t1 * (1.0 - t1) + curve * 0.42 * u0 * u0 * t1 * t1, -0.44 + 0.90 * t1)
			_quad(p00, p10, p11, p01, TILE)
			_quad(p00 - Vector3(0.0, 0.024, 0.0), p01 - Vector3(0.0, 0.024, 0.0), p11 - Vector3(0.0, 0.024, 0.0), p10 - Vector3(0.0, 0.024, 0.0), WOOD)
			_rod(p00 + Vector3(0.0, 0.02, 0.0), p01 + Vector3(0.0, 0.014, 0.0), 0.012, TILE, 0.010, 5)
			if j == rows - 1:
				_quad(p01, p11, p11 - Vector3(0.0, 0.024, 0.0), p01 - Vector3(0.0, 0.024, 0.0), WOOD)
			if i == bays * 2 - 1:
				_rod(p10 + Vector3(0.0, 0.02, 0.0), p11 + Vector3(0.0, 0.014, 0.0), 0.012, TILE, 0.010, 5)
	_cut()
	_box(0.0, 0.48, -0.422, 0.90, 0.14, 0.026, tint)
	_box(0.0, 0.562, -0.415, 0.94, 0.028, 0.04, WOOD)
	_box(0.0, 0.398, -0.415, 0.94, 0.028, 0.04, WOOD)
	for k: int in range(bays + 1):
		var u: float = -1.0 + 2.0 * float(k) / float(bays)
		var ye: float = 0.538 - curve * 0.012 + curve * 0.356 * u * u
		_box(u * 0.455, (ye - 0.01) * 0.5, -0.455, 0.036, ye - 0.03, 0.06, WOOD)
		_rod(Vector3(u * 0.455, ye - 0.040, -0.44), Vector3(u * 0.455, ye - 0.040, 0.388), 0.016, WOOD, 0.012, 6)
		_rod(Vector3(u * 0.455, 0.09, -0.435), Vector3(u * 0.455, ye - 0.042, 0.19), 0.015, WOOD, 0.011, 6)
		_rod(Vector3(u * 0.455, 0.90, -0.43), Vector3(u * 0.455, ye + 0.012, 0.40), 0.007, IRON, 0.007, 6)
		if k < bays:
			var un: float = u + 2.0 / float(bays)
			_rod(Vector3(u * 0.475, ye - 0.036, 0.388), Vector3(un * 0.475, 0.502 - curve * 0.012 + curve * 0.356 * un * un, 0.388), 0.015, WOOD, 0.015, 6)
			_rod(Vector3(u * 0.475, 0.654 - curve * 0.040 + curve * 0.097 * u * u, -0.008), Vector3(un * 0.475, 0.654 - curve * 0.040 + curve * 0.097 * un * un, -0.008), 0.013, WOOD, 0.013, 6)
	_cut()
	_rod(Vector3(0.0, 0.922, -0.44), Vector3(0.0, 0.990, -0.44), 0.016, BRASS, 0.005, 6)
	for i: int in range(bays * 2 + 1):
		var u: float = -1.0 + float(i) / float(bays)
		var yw: float = 0.510 + curve * 0.42 * u * u
		_rod(Vector3(u * 0.48, yw + 0.012, 0.448), Vector3(u * 0.48, yw + 0.012, 0.474), 0.013, JADE, 0.013, 6)
		if i < bays * 2:
			_tri(Vector3((u + 0.25 / float(bays)) * 0.48, 0.502 + curve * 0.42 * (u + 0.5 / float(bays)) * (u + 0.5 / float(bays)), 0.462), Vector3((u + 0.75 / float(bays)) * 0.48, 0.502 + curve * 0.42 * (u + 0.5 / float(bays)) * (u + 0.5 / float(bays)), 0.462), Vector3((u + 0.5 / float(bays)) * 0.48, 0.478 + curve * 0.42 * (u + 0.5 / float(bays)) * (u + 0.5 / float(bays)), 0.468), JADE)
	for s: int in [-1, 1]:
		_rod(Vector3(float(s) * 0.485, 0.918, -0.44), Vector3(float(s) * 0.496, 0.985, -0.42), 0.013, BRASS, 0.004, 6)
		_rod(Vector3(float(s) * 0.48, 0.520 + curve * 0.42, 0.455), Vector3(float(s) * 0.496, 0.595 + curve * 0.42, 0.485), 0.012, BRASS, 0.004, 6)
		_rod(Vector3(float(s) * 0.309, 0.514 - curve * 0.012 + curve * 0.150, 0.388), Vector3(float(s) * 0.309, 0.399 - curve * 0.012 + curve * 0.150, 0.388), 0.005, BRASS, 0.005, 6)
		_rod(Vector3(float(s) * 0.309, 0.399 - curve * 0.012 + curve * 0.150, 0.388), Vector3(float(s) * 0.309, 0.374 - curve * 0.012 + curve * 0.150, 0.388), 0.025, RED, 0.020, 8)
		_rod(Vector3(float(s) * 0.309, 0.374 - curve * 0.012 + curve * 0.150, 0.388), Vector3(float(s) * 0.309, 0.264 - curve * 0.012 + curve * 0.150, 0.388), 0.022, LIGHT, 0.022, 8)
		_rod(Vector3(float(s) * 0.309, 0.264 - curve * 0.012 + curve * 0.150, 0.388), Vector3(float(s) * 0.309, 0.174 - curve * 0.012 + curve * 0.150, 0.388), 0.024, RED, 0.003, 6)
