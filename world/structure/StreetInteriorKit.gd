@tool
extends "res://world/structure/StreetWorkshop.gd"

func _construct(kind: String) -> void:
	match kind:
		"ToolRack": _make_tool_rack()
		"WallCupboard": _make_wall_cupboard()
		"WindowBench": _make_window_bench()
		"CashDesk": _make_cash_desk()
		"ScrollStand": _make_scroll_stand()
		"Parasol": _make_parasol()
		"MedicineSet": _make_medicine_set()
		"HangingScroll": _make_hanging_scroll()
		_: push_error("Unknown member: " + kind)

func _make_tool_rack() -> void:
	var dw: Color = WOOD.darkened(0.28)
	var lift: float = curve * 0.24
	var bw: float = 0.78 / float(bays)
	for side: int in range(2):
		var px: float = -0.43 if side == 0 else 0.43
		_box(px, 0.032, 0.0, 0.060, 0.064, 0.74, dw)
		_box(px, 0.445, -0.02, 0.044, 0.762, 0.15, WOOD)
		_rod(Vector3(px, 0.060, 0.23), Vector3(px, 0.222, 0.23), 0.019, dw, 0.016, 8)
		_rod(Vector3(px, 0.060, -0.30), Vector3(px, 0.56, -0.08), 0.020, dw, 0.015, 8)
	_box(0.0, 0.233, 0.05, 0.90, 0.030, 0.46, WOOD.lerp(tint, 0.12))
	_box(0.0, 0.098, -0.02, 0.82, 0.044, 0.08, dw)
	_box(0.0, 0.830, 0.0, 0.94, 0.056, 0.14, dw)
	_box(0.0, 0.769, 0.0, 0.816, 0.066, 0.08, CREAM.lerp(tint, 0.08))
	for s: int in range(5):
		var x0: float = -0.49 + float(s) * 0.196
		var y0: float = 0.858 + lift * (x0 * x0 / 0.2401)
		var y1: float = 0.858 + lift * ((x0 + 0.196) * (x0 + 0.196) / 0.2401)
		_quad(Vector3(x0, y0 - 0.065, 0.26), Vector3(x0 + 0.196, y1 - 0.065, 0.26), Vector3(x0 + 0.196, y1, 0.0), Vector3(x0, y0, 0.0), TILE)
		_quad(Vector3(x0, y0, 0.0), Vector3(x0 + 0.196, y1, 0.0), Vector3(x0 + 0.196, y1 - 0.060, -0.24), Vector3(x0, y0 - 0.060, -0.24), TILE)
		_quad(Vector3(x0, y0 - 0.078, 0.26), Vector3(x0, y0 - 0.013, 0.0), Vector3(x0 + 0.196, y1 - 0.013, 0.0), Vector3(x0 + 0.196, y1 - 0.078, 0.26), dw)
		_rod(Vector3(x0, y0 + 0.008, 0.0), Vector3(x0 + 0.196, y1 + 0.008, 0.0), 0.018, TILE.darkened(0.25), 0.018, 8)
	_cut()
	_box(0.0, 0.258, 0.266, 0.90, 0.024, 0.024, dw)
	for side: int in range(2):
		_rod(Vector3(-0.415 if side == 0 else 0.415, 0.62, 0.0), Vector3(-0.28 if side == 0 else 0.28, 0.806, 0.0), 0.016, dw, 0.014, 8)
		_rod(Vector3(-0.43 if side == 0 else 0.43, 0.77, 0.0), Vector3(-0.48 if side == 0 else 0.48, 0.858 + lift * 0.96, 0.0), 0.017, dw, 0.014, 8)
	for b: int in range(bays):
		_box(-0.39 + (float(b) + 0.5) * bw, 0.494, -0.055, bw * 0.42, 0.492, 0.026, WOOD.lightened(0.06))
		_rod(Vector3(-0.39 + (float(b) + 0.5) * bw, 0.118, -0.02), Vector3(-0.39 + (float(b) + 0.5) * bw, 0.220, -0.02), 0.012, dw, 0.012, 8)
	for r: int in range(rows):
		var ry: float = 0.535 if rows == 1 else lerp(0.40, 0.67, float(r) / float(rows - 1))
		_box(0.0, ry, -0.026, 0.83, 0.034, 0.040, dw)
		for b: int in range(bays):
			_rod(Vector3(-0.39 + (float(b) + 0.5) * bw, ry, -0.010), Vector3(-0.39 + (float(b) + 0.5) * bw, ry + 0.012, 0.090), 0.008, IRON, 0.007, 8)
	_cut()
	_drum(0.848, 0.912, 0.028, 12, BRASS)
	_drum(0.246, 0.285, 0.046, 12, JADE)
	_box(0.0, 0.769, 0.046, 0.24, 0.046, 0.014, RED)
	for side: int in range(2):
		_leaf(Vector3(-0.48 if side == 0 else 0.48, 0.793 + lift * 0.96, 0.255), Vector3(-0.498 if side == 0 else 0.498, 0.838 + lift, 0.275), Vector3(0.0, 0.018, 0.010), JADE)
		_rod(Vector3(-0.465 if side == 0 else 0.465, 0.795 + lift * 0.90, 0.24), Vector3(-0.465 if side == 0 else 0.465, 0.715 + lift * 0.90, 0.24), 0.011, RED, 0.014, 8)
	for i: int in range(bays * rows):
		var bx: float = -0.39 + (float(i % bays) + 0.5) * bw
		var ry: float = 0.535 if rows == 1 else lerp(0.40, 0.67, float(floori(float(i) / float(bays))) / float(rows - 1))
		_box(bx + (0.010 if (i % bays + floori(float(i) / float(bays))) % 2 == 1 and (i % bays) % 2 == 1 else 0.0), ry - 0.002, 0.068, 0.068 if (i % bays + floori(float(i) / float(bays))) % 2 == 0 else (0.032 if (i % bays) % 2 == 0 else 0.062), 0.024 if (i % bays) % 2 == 0 or (i % bays + floori(float(i) / float(bays))) % 2 == 1 else 0.034, 0.040, (IRON if (i % bays) % 2 == 0 else WOOD) if (i % bays + floori(float(i) / float(bays))) % 2 == 0 else (RED if (i % bays) % 2 == 0 else dw))
		if (i % bays + floori(float(i) / float(bays))) % 2 == 0:
			_rod(Vector3(bx, ry + 0.008, 0.068), Vector3(bx, ry - 0.104, 0.068), 0.008, WOOD.lightened(0.18), 0.007, 8)
		else:
			_box(bx - (0.0 if (i % bays) % 2 == 0 else 0.014), ry - 0.056, 0.068, 0.044 if (i % bays) % 2 == 0 else 0.018, 0.092, 0.010, LIGHT.darkened(0.22) if (i % bays) % 2 == 0 else BRASS)

func _make_wall_cupboard() -> void:
	var nb: int = clampi(bays, 1, 10)
	var nr: int = clampi(rows, 1, 8)
	var cv: float = clampf(curve, 0.0, 0.38)
	var dk: Color = WOOD.darkened(0.32)
	var bw: float = 0.836 / float(nb)
	_box(0.0, 0.425, -0.46, 0.924, 0.85, 0.05, dk)
	_box(-0.44, 0.425, -0.02, 0.044, 0.85, 0.83, WOOD)
	_box(0.44, 0.425, -0.02, 0.044, 0.85, 0.83, WOOD)
	_box(0.0, 0.09, -0.035, 0.836, 0.036, 0.80, WOOD)
	_box(0.0, 0.365, -0.005, 0.836, 0.05, 0.86, dk)
	_box(0.0, 0.87, -0.015, 0.968, 0.04, 0.92, dk)
	_box(0.0, 0.905, -0.02, 0.90, 0.03, 0.84, RED.lerp(WOOD, 0.26))
	for i: int in range(6):
		var t: float = (float(i) - 2.5) / 3.0
		var ch: float = 0.04 + cv * 0.10 * t * t
		var ah: float = 0.072 - cv * 0.09 * (1.0 - t * t)
		_box(t * 0.475, 0.92 + ch * 0.5, 0.0, 0.155, ch, 0.95, TILE)
		_box(t * 0.405, 0.072 - ah * 0.5, 0.335, 0.133, ah, 0.038, dk)
	_cut()
	for r: int in range(nr - 1):
		var ry: float = float(r + 1) / float(nr)
		_box(0.0, 0.39 + ry * 0.46, -0.07, 0.832, 0.022, 0.72, WOOD)
		_rod(Vector3(-0.378, 0.556 + ry * 0.252, 0.374), Vector3(-0.046, 0.556 + ry * 0.252, 0.374), 0.008, dk, -1, 6)
		_rod(Vector3(0.046, 0.556 + ry * 0.252, 0.374), Vector3(0.378, 0.556 + ry * 0.252, 0.374), 0.008, dk, -1, 6)
	for s: int in [-1, 1]:
		for x: float in [0.028, 0.396]:
			_box(float(s) * x, 0.62, 0.365, 0.036, 0.448, 0.044, WOOD)
		for y: float in [0.414, 0.54, 0.826]:
			_box(float(s) * 0.212, y, 0.365, 0.332, 0.034, 0.040, WOOD)
		_box(float(s) * 0.212, 0.478, 0.354, 0.328, 0.092, 0.018, RED.lerp(WOOD, 0.26))
		_box(float(s) * 0.212, 0.682, 0.354, 0.018, 0.252, 0.018, dk)
	for i: int in range(nb + 1):
		var px: float = clampf(-0.418 + float(i) * bw, -0.402, 0.402)
		_rod(Vector3(px, 0.108, 0.27), Vector3(px, 0.34, 0.27), 0.011, dk, -1, 6)
		_rod(Vector3(px, 0.108, -0.04), Vector3(px, 0.34, -0.22), 0.009, WOOD, -1, 6)
	_rod(Vector3(-0.418, 0.155, 0.29), Vector3(0.418, 0.155, 0.29), 0.011, IRON, -1, 8)
	_cut()
	_drum(0.955, 0.992, 0.034, 10, BRASS)
	for i: int in range(nb):
		var bx: float = -0.418 + (float(i) + 0.5) * bw
		var pr: float = minf(bw * 0.36, 0.072)
		_rod(Vector3(bx, 0.108 + pr, -0.08), Vector3(bx, 0.118 + pr, 0.05), pr * 0.5, CREAM.lerp(tint, 0.12), pr, 10)
		_rod(Vector3(bx, 0.118 + pr, 0.05), Vector3(bx, 0.124 + pr, 0.12), pr, JADE if i % 2 == 0 else TILE.lightened(0.18), pr * 0.86, 10)
		_rod(Vector3(bx, 0.905, 0.398), Vector3(bx, 0.905, 0.424), 0.011, BRASS, 0.007, 8)
	for s: int in [-1, 1]:
		_rod(Vector3(float(s) * 0.044, 0.57, 0.386), Vector3(float(s) * 0.044, 0.57, 0.398), 0.022, BRASS, -1, 10)
		_rod(Vector3(float(s) * 0.044, 0.56, 0.402), Vector3(float(s) * 0.044, 0.515, 0.408), 0.008, BRASS, 0.011, 8)
		_rod(Vector3(float(s) * 0.415, 0.46, 0.385), Vector3(float(s) * 0.415, 0.82, 0.385), 0.009, BRASS, -1, 8)
		_leaf(Vector3(float(s) * 0.385, 0.305, 0.34), Vector3(float(s) * 0.23, 0.332, 0.34), Vector3(0.0, 0.022, 0.0), BRASS)

func _make_window_bench() -> void:
	var bw: float = 0.87 / float(bays)
	var cz: float = curve * 0.20
	_box(0.0, 0.045, -0.09, 0.87, 0.09, 0.71, WOOD.darkened(0.46))
	_box(0.0, 0.045, 0.274, 0.87, 0.075, 0.024, TILE)
	_box(0.0, 0.72, -0.45, 0.91, 0.40, 0.045, WOOD.darkened(0.10))
	_box(0.0, 0.92, -0.415, 0.98, 0.04, 0.15, WOOD)
	for s: int in [-1, 1]:
		_box(float(s) * 0.465, 0.47, -0.05, 0.06, 0.76, 0.82, WOOD.darkened(0.10))
		_box(float(s) * 0.465, 0.045, 0.30, 0.058, 0.09, 0.08, WOOD.darkened(0.46))
		_box(float(s) * 0.465, 0.045, -0.415, 0.058, 0.09, 0.08, WOOD.darkened(0.46))
		_rod(Vector3(float(s) * 0.388, 0.715, -0.25), Vector3(float(s) * 0.388, 0.715, 0.29), 0.048, RED.lerp(tint, 0.20), 0.048, 8)
	for i: int in range(bays):
		var bx: float = -0.435 + bw * (float(i) + 0.5)
		var bz: float = cz * sin((float(i) + 0.5) / float(bays) * PI)
		_box(bx, 0.305, -0.04 + bz * 0.5, bw - 0.008, 0.43, 0.74 + bz, WOOD.darkened(0.46))
		_box(bx, 0.54, -0.045 + bz * 0.5, bw - 0.004, 0.04, 0.79 + bz, WOOD)
		_box(bx, 0.615, -0.045 + bz * 0.5, bw - 0.014, 0.11, 0.75 + bz, CREAM.lerp(tint, 0.28))
	_cut()
	for i: int in range(bays + 1):
		var px: float = -0.435 + bw * float(i)
		var pz: float = 0.346 + cz * sin(float(i) / float(bays) * PI)
		_box(px, 0.305, pz, 0.026, 0.43, 0.042, WOOD)
		_rod(Vector3(px, 0.555, -0.42), Vector3(px, 0.905, -0.42), 0.014, WOOD, 0.014, 6)
	for s: int in [-1, 1]:
		_rod(Vector3(float(s) * 0.465, 0.875, -0.42), Vector3(float(s) * 0.465, 0.86, 0.355), 0.032, WOOD, 0.030, 8)
		_rod(Vector3(float(s) * 0.438, 0.855, 0.365), Vector3(float(s) * 0.494, 0.855, 0.365), 0.032, WOOD, 0.032, 8)
		_box(float(s) * 0.495, 0.47, -0.05, 0.008, 0.48, 0.56, JADE.darkened(0.32))
	for i: int in range(bays):
		var bx: float = -0.435 + bw * (float(i) + 0.5)
		var bz: float = cz * sin((float(i) + 0.5) / float(bays) * PI)
		_rod(Vector3(bx - bw * 0.44, 0.498, 0.348 + bz), Vector3(bx + bw * 0.44, 0.498, 0.348 + bz), 0.016, WOOD, 0.016, 6)
		_rod(Vector3(bx - bw * 0.44, 0.108, 0.348 + bz), Vector3(bx + bw * 0.44, 0.108, 0.348 + bz), 0.016, WOOD, 0.016, 6)
		_rod(Vector3(bx - bw * 0.5, 0.936 + curve * 0.11 * sin(float(i) / float(bays) * PI), -0.465), Vector3(bx + bw * 0.5, 0.936 + curve * 0.11 * sin(float(i + 1) / float(bays) * PI), -0.465), 0.020, WOOD, 0.020, 8)
		_box(bx, 0.77, -0.382, bw - 0.032, 0.21, 0.062, RED.lerp(tint, 0.20))
		for r: int in range(rows):
			_box(bx, 0.13 + (0.34 / float(rows)) * (float(r) + 0.5), 0.342 + bz, bw - 0.032, 0.34 / float(rows) - 0.014, 0.022, WOOD.darkened(0.10))
	_cut()
	for s: int in [-1, 1]:
		_box(float(s) * 0.465, 0.018, 0.30, 0.062, 0.036, 0.086, BRASS)
		_rod(Vector3(float(s) * 0.465, 0.855, 0.394), Vector3(float(s) * 0.465, 0.855, 0.408), 0.016, BRASS, 0.012, 6)
		_rod(Vector3(float(s) * 0.388, 0.715, 0.288), Vector3(float(s) * 0.388, 0.715, 0.302), 0.018, BRASS, 0.013, 6)
		_leaf(Vector3(float(s) * 0.465, 0.77, 0.365), Vector3(float(s) * 0.465, 0.65, 0.365), Vector3(0.018, 0.0, 0.0), BRASS)
	for i: int in range(bays):
		var bx: float = -0.435 + bw * (float(i) + 0.5)
		var bz: float = cz * sin((float(i) + 0.5) / float(bays) * PI)
		_rod(Vector3(bx, 0.13 + 0.34 * (float(rows) - 0.5) / float(rows), 0.352 + bz), Vector3(bx, 0.13 + 0.34 * (float(rows) - 0.5) / float(rows), 0.370 + bz), 0.013, BRASS, 0.010, 6)
		_rod(Vector3(bx - bw * 0.5 + 0.012, 0.668, 0.326 + bz), Vector3(bx + bw * 0.5 - 0.012, 0.668, 0.326 + bz), 0.008, RED.lerp(tint, 0.20), 0.008, 6)
		_rod(Vector3(bx, 0.668, -0.02 + bz * 0.5), Vector3(bx, 0.678, -0.02 + bz * 0.5), 0.013, LIGHT, 0.011, 6)
		_leaf(Vector3(bx, 0.902, -0.336), Vector3(bx, 0.938, -0.336), Vector3(0.022, 0.0, 0.0), JADE)

func _make_cash_desk() -> void:
	var dk: Color = WOOD.darkened(0.22)
	var bw: float = 0.804 / float(bays)
	_box(0.0, 0.020, 0.0, 0.90, 0.040, 0.72, IRON)
	_box(0.0, 0.054, 0.0, 0.87, 0.036, 0.67, CREAM.lerp(tint, 0.14))
	_box(0.0, 0.245, -0.02, 0.84, 0.354, 0.58, WOOD)
	_box(0.0, 0.439, 0.04, 0.90, 0.042, 0.78, dk)
	_box(-0.425, 0.624, 0.02, 0.048, 0.344, 0.34, WOOD)
	_box(0.425, 0.624, 0.02, 0.048, 0.344, 0.34, WOOD)
	_box(0.0, 0.831, 0.04, 0.90, 0.092, 0.44, WOOD)
	for s: int in range(6):
		var u0: float = float(s) / 3.0 - 1.0
		var u1: float = float(s + 1) / 3.0 - 1.0
		_box((u0 + u1) * 0.23, 0.935 + curve * 0.04 * (u0 * u0 + u1 * u1), 0.0, 0.17, 0.026 + float(s % 2) * 0.006, 0.076 + float(s % 2) * 0.008, TILE.darkened(0.16))
		_quad(Vector3(u0 * 0.46, 0.935 + curve * 0.08 * u0 * u0, 0.0), Vector3(u0 * 0.46, 0.868 + curve * 0.16 * u0 * u0, 0.38 + curve * 0.09 * (1.0 - u0 * u0)), Vector3(u1 * 0.46, 0.868 + curve * 0.16 * u1 * u1, 0.38 + curve * 0.09 * (1.0 - u1 * u1)), Vector3(u1 * 0.46, 0.935 + curve * 0.08 * u1 * u1, 0.0), TILE)
		_quad(Vector3(u1 * 0.46, 0.920 + curve * 0.08 * u1 * u1, 0.0), Vector3(u1 * 0.46, 0.853 + curve * 0.16 * u1 * u1, 0.38 + curve * 0.09 * (1.0 - u1 * u1)), Vector3(u0 * 0.46, 0.853 + curve * 0.16 * u0 * u0, 0.38 + curve * 0.09 * (1.0 - u0 * u0)), Vector3(u0 * 0.46, 0.920 + curve * 0.08 * u0 * u0, 0.0), dk)
		_quad(Vector3(u1 * 0.46, 0.935 + curve * 0.08 * u1 * u1, 0.0), Vector3(u1 * 0.46, 0.868 + curve * 0.16 * u1 * u1, -0.38), Vector3(u0 * 0.46, 0.868 + curve * 0.16 * u0 * u0, -0.38), Vector3(u0 * 0.46, 0.935 + curve * 0.08 * u0 * u0, 0.0), TILE.darkened(0.16))
	_cut()
	for r: int in range(rows):
		_rod(Vector3(-0.402, 0.58 + float(r + 1) * 0.18 / float(rows + 1), 0.16), Vector3(0.402, 0.58 + float(r + 1) * 0.18 / float(rows + 1), 0.16), 0.005, dk, -1, 6)
	for i: int in range(bays + 1):
		_box(-0.402 + float(i) * bw, 0.625, 0.16, 0.020, 0.344, 0.064, WOOD)
	for s: int in range(7):
		var u: float = float(s) / 3.0 - 1.0
		_rod(Vector3(u * 0.46, 0.938 + curve * 0.08 * u * u, 0.0), Vector3(u * 0.46, 0.870 + curve * 0.16 * u * u, 0.38 + curve * 0.09 * (1.0 - u * u)), 0.008, TILE.darkened(0.08), -1, 6)
		_rod(Vector3(u * 0.46, 0.938 + curve * 0.08 * u * u, 0.0), Vector3(u * 0.46, 0.870 + curve * 0.16 * u * u, -0.38), 0.008, TILE.darkened(0.08), -1, 6)
	for i: int in range(bays):
		var cx: float = -0.402 + (float(i) + 0.5) * bw
		_box(cx, 0.245, 0.278, bw * 0.78, 0.25, 0.024, RED.lerp(tint, 0.22))
		_box(cx, 0.466, 0.16, bw * 0.60, 0.014, 0.14, BRASS)
		_box(cx, 0.556, 0.16, bw - 0.01, 0.016, 0.050, WOOD)
		_rod(Vector3(cx, 0.556, 0.16), Vector3(cx, 0.79, 0.16), 0.006, dk, -1, 6)
		_rod(Vector3(cx - bw * 0.28, 0.46, 0.16), Vector3(cx - bw * 0.28, 0.79, 0.16), 0.006, dk, -1, 6)
		_rod(Vector3(cx + bw * 0.28, 0.46, 0.16), Vector3(cx + bw * 0.28, 0.79, 0.16), 0.006, dk, -1, 6)
	_cut()
	_box(0.0, 0.439, 0.434, 0.904, 0.022, 0.018, BRASS)
	_box(0.0, 0.826, 0.276, 0.44, 0.066, 0.022, BRASS)
	_box(0.0, 0.826, 0.290, 0.39, 0.050, 0.014, RED)
	_drum(0.930, 0.972, 0.024, 8, BRASS)
	_drum(0.970, 0.996, 0.012, 8, JADE)
	for g: int in range(3):
		_box(float(g - 1) * 0.105, 0.826, 0.301, 0.055, 0.028, 0.010, BRASS)
	for i: int in range(bays):
		_box(-0.402 + (float(i) + 0.5) * bw, 0.245, 0.294, bw * 0.22, 0.08, 0.014, JADE)
	for sd: float in [-1.0, 1.0]:
		_leaf(Vector3(sd * 0.46, 0.870 + curve * 0.16, 0.38), Vector3(sd * 0.488, 0.916 + curve * 0.16, 0.405), Vector3(0.0, 0.0, 0.022), BRASS)
		_rod(Vector3(sd * 0.39, 0.882 + curve * 0.12, 0.33), Vector3(sd * 0.39, 0.648, 0.33), 0.004, BRASS, -1, 6)
		_box(sd * 0.39, 0.742, 0.33, 0.028, 0.058, 0.088, LIGHT)
		_box(sd * 0.39, 0.778, 0.33, 0.036, 0.012, 0.108, BRASS)

func _make_scroll_stand() -> void:
	var bw: float = 0.88 / float(bays)
	var rh: float = 0.62 / float(rows)
	var lift: float = curve * 0.24
	var sr: float = minf(0.048, rh * 0.34)
	_box(0.0, 0.11, 0.0, 0.94, 0.05, 0.56, WOOD)
	_box(0.0, 0.775, 0.22, 0.92, 0.045, 0.075, WOOD)
	_box(0.0, 0.775, -0.22, 0.92, 0.045, 0.075, WOOD)
	for i in range(2):
		var sx: float = -0.44 + float(i) * 0.88
		_box(sx, 0.045, 0.0, 0.065, 0.09, 0.82, WOOD)
		_box(sx, 0.44 + lift * 0.405, 0.22, 0.045, 0.72 + lift * 0.81, 0.09, WOOD)
		_box(sx, 0.44 + lift * 0.405, -0.22, 0.045, 0.72 + lift * 0.81, 0.09, WOOD)
	for k in range(6):
		var u0: float = float(k) / 3.0 - 1.0
		var u1: float = float(k + 1) / 3.0 - 1.0
		_quad(Vector3(u0 * 0.49, 0.79 + lift * u0 * u0, 0.42), Vector3(u1 * 0.49, 0.79 + lift * u1 * u1, 0.42), Vector3(u1 * 0.49, 0.865 + lift * u1 * u1, 0.0), Vector3(u0 * 0.49, 0.865 + lift * u0 * u0, 0.0), TILE)
		_quad(Vector3(u1 * 0.49, 0.79 + lift * u1 * u1, -0.42), Vector3(u0 * 0.49, 0.79 + lift * u0 * u0, -0.42), Vector3(u0 * 0.49, 0.865 + lift * u0 * u0, 0.0), Vector3(u1 * 0.49, 0.865 + lift * u1 * u1, 0.0), TILE)
		_rod(Vector3(u0 * 0.49, 0.87 + lift * u0 * u0, 0.0), Vector3(u1 * 0.49, 0.87 + lift * u1 * u1, 0.0), 0.018, IRON, 0.018, 4)
	_cut()
	_rod(Vector3(-0.44, 0.045, 0.0), Vector3(0.44, 0.045, 0.0), 0.024, IRON, 0.024, 4)
	for i in range(bays + 1):
		var bx: float = -0.44 + float(i) * bw
		_box(bx, 0.462 + lift * (bx / 0.49) * (bx / 0.49) * 0.5, 0.0, 0.022, 0.655 + lift * (bx / 0.49) * (bx / 0.49), 0.36, WOOD)
	for r in range(rows):
		var sy: float = 0.16 + float(r) * rh
		_box(0.0, sy, 0.0, 0.88, 0.016, 0.42, WOOD)
		_rod(Vector3(-0.44, sy + 0.026, 0.22), Vector3(0.44, sy + 0.026, 0.22), 0.009, BRASS, 0.009, 4)
		_rod(Vector3(-0.44, sy + 0.032, -0.22), Vector3(0.44, sy + 0.032, -0.22), 0.011, IRON, 0.011, 4)
		for b in range(bays):
			var ax: float = -0.44 + float(b) * bw + 0.018
			_rod(Vector3(ax, sy + sr + 0.008, 0.09), Vector3(ax + bw - 0.036, sy + sr + 0.008, 0.09), sr, CREAM, sr, 6)
			_rod(Vector3(ax, sy + sr * 0.85 + 0.008, -0.075), Vector3(ax + bw - 0.036, sy + sr * 0.85 + 0.008, -0.075), sr * 0.85, tint, sr * 0.85, 5)
	_cut()
	_drum(0.86, 0.91, 0.042, 6, BRASS)
	_drum(0.91, 0.955, 0.022, 6, JADE)
	_box(0.0, 0.775, 0.268, 0.14, 0.044, 0.026, RED)
	for i in range(2):
		var ex: float = -0.44 + float(i) * 0.88
		_box(ex, 0.035, 0.37, 0.078, 0.07, 0.09, BRASS)
		_rod(Vector3(ex * 1.07, 0.865 + lift, 0.0), Vector3(ex * 1.11, 0.895 + lift, 0.0), 0.018, BRASS, 0.006, 5)
	for r in range(rows):
		var ry: float = 0.16 + float(r) * rh + sr + 0.008
		for b in range(bays):
			var ax: float = -0.44 + float(b) * bw + 0.018
			_rod(Vector3(ax + 0.006, ry, 0.09), Vector3(ax - 0.012, ry, 0.09), sr * 0.42, BRASS if (b + r) % 2 == 0 else JADE, sr * 0.56, 5)
			_rod(Vector3(ax + bw - 0.042, ry, 0.09), Vector3(ax + bw - 0.024, ry, 0.09), sr * 0.42, BRASS if (b + r) % 2 == 0 else JADE, sr * 0.56, 5)
			_rod(Vector3(ax + (bw - 0.036) * 0.22, ry, 0.09), Vector3(ax + (bw - 0.036) * 0.34, ry, 0.09), sr + 0.006, RED if (b + r) % 2 == 0 else JADE, sr + 0.006, 5)
			_rod(Vector3(ax + (bw - 0.036) * 0.66, ry, 0.09), Vector3(ax + (bw - 0.036) * 0.78, ry, 0.09), sr + 0.006, RED if (b + r) % 2 == 0 else JADE, sr + 0.006, 5)
			_quad(Vector3(ax + (bw - 0.036) * 0.23, ry - sr * 0.85, 0.108 + sr), Vector3(ax + (bw - 0.036) * 0.33, ry - sr * 0.85, 0.108 + sr), Vector3(ax + (bw - 0.036) * 0.33, ry, 0.098 + sr), Vector3(ax + (bw - 0.036) * 0.23, ry, 0.098 + sr), LIGHT)

func _make_parasol() -> void:
	var n: int = 12 + clampi(bays, 1, 10)
	var rings: int = clampi(rows, 1, 8) + 2
	var drop: float = 0.2 + clampf(curve, 0.0, 0.38) * 0.25
	var pw: float = 1.15 + clampf(curve, 0.0, 0.38) * 1.6
	var rim_y: float = 0.895 - drop
	var mid_y: float = 0.895 - drop * pow(0.5, pw) - 0.0045
	for i: int in range(n):
		var a0: float = TAU * float(i) / float(n)
		var a1: float = TAU * float(i + 1) / float(n)
		for j: int in range(rings):
			var t0: float = float(j) / float(rings)
			var t1: float = float(j + 1) / float(rings)
			var y0: float = 0.895 - drop * pow(t0, pw)
			var y1: float = 0.895 - drop * pow(t1, pw)
			_quad(Vector3((0.042 + 0.428 * t0) * cos(a0), y0 + 0.009, (0.042 + 0.428 * t0) * sin(a0)), Vector3((0.042 + 0.428 * t0) * cos(a1), y0 + 0.009, (0.042 + 0.428 * t0) * sin(a1)), Vector3((0.042 + 0.428 * t1) * cos(a1), y1 + 0.009, (0.042 + 0.428 * t1) * sin(a1)), Vector3((0.042 + 0.428 * t1) * cos(a0), y1 + 0.009, (0.042 + 0.428 * t1) * sin(a0)), RED if j == rings - 1 else (JADE if j == rings - 2 and rings >= 4 else CREAM))
			_quad(Vector3((0.042 + 0.428 * t0) * cos(a0), y0 + 0.001, (0.042 + 0.428 * t0) * sin(a0)), Vector3((0.042 + 0.428 * t1) * cos(a0), y1 + 0.001, (0.042 + 0.428 * t1) * sin(a0)), Vector3((0.042 + 0.428 * t1) * cos(a1), y1 + 0.001, (0.042 + 0.428 * t1) * sin(a1)), Vector3((0.042 + 0.428 * t0) * cos(a1), y0 + 0.001, (0.042 + 0.428 * t0) * sin(a1)), RED if j == rings - 1 else CREAM)
		_quad(Vector3(0.47 * cos(a0), rim_y + 0.009, 0.47 * sin(a0)), Vector3(0.47 * cos(a1), rim_y + 0.009, 0.47 * sin(a1)), Vector3(0.47 * cos(a1), rim_y + 0.001, 0.47 * sin(a1)), Vector3(0.47 * cos(a0), rim_y + 0.001, 0.47 * sin(a0)), RED)
	_rod(Vector3(0.0, 0.115, 0.0), Vector3(0.0, 0.945, 0.0), 0.016, WOOD, 0.014, 10)
	for k: int in range(8):
		_rod(Vector3(0.0, 0.115 + 0.095 * sin(PI + PI * float(k) / 8.0), 0.095 + 0.095 * cos(PI + PI * float(k) / 8.0)), Vector3(0.0, 0.115 + 0.095 * sin(PI + PI * float(k + 1) / 8.0), 0.095 + 0.095 * cos(PI + PI * float(k + 1) / 8.0)), 0.02, WOOD, 0.02, 8)
	_drum(0.89, 0.935, 0.074, 16, RED)
	_drum(0.935, 0.955, 0.04, 12, BRASS)
	_cut()
	_drum(0.858, 0.892, 0.044, 14, WOOD)
	_drum(0.558, 0.608, 0.036, 14, WOOD)
	_drum(0.573, 0.593, 0.04, 12, BRASS)
	_drum(0.112, 0.132, 0.023, 12, BRASS)
	_box(0.0, 0.542, 0.018, 0.014, 0.028, 0.014, IRON)
	for m: int in range(3):
		_drum(0.24 + float(m) * 0.115, 0.252 + float(m) * 0.115, 0.019, 10, WOOD)
	for i: int in range(n):
		var pm: Vector3 = Vector3(0.256 * cos(TAU * float(i) / float(n)), mid_y, 0.256 * sin(TAU * float(i) / float(n)))
		_rod(Vector3(0.04 * cos(TAU * float(i) / float(n)), 0.885, 0.04 * sin(TAU * float(i) / float(n))), pm, 0.0055, WOOD, 0.005, 6)
		_rod(pm, Vector3(0.47 * cos(TAU * float(i) / float(n)), rim_y - 0.0045, 0.47 * sin(TAU * float(i) / float(n))), 0.005, WOOD, 0.004, 6)
		_rod(Vector3(0.032 * cos(TAU * float(i) / float(n)), 0.583, 0.032 * sin(TAU * float(i) / float(n))), pm, 0.0045, WOOD, 0.004, 5)
	_cut()
	_drum(0.955, 0.985, 0.018, 10, BRASS)
	_drum(0.985, 1.0, 0.01, 8, JADE)
	_rod(Vector3(0.0, 0.115, 0.19), Vector3(0.0, 0.144, 0.19), 0.021, BRASS, 0.015, 8)
	_rod(Vector3(0.0, 0.583, 0.038), Vector3(0.0, 0.436, 0.038), 0.003, RED, 0.003, 6)
	_rod(Vector3(0.0, 0.44, 0.038), Vector3(0.0, 0.414, 0.038), 0.012, JADE, 0.012, 8)
	for q: int in range(4):
		_leaf(Vector3(0.0, 0.416, 0.038), Vector3(0.014 * cos(TAU * float(q) / 4.0 + 0.785), 0.32, 0.038 + 0.014 * sin(TAU * float(q) / 4.0 + 0.785)), Vector3(-0.005 * sin(TAU * float(q) / 4.0 + 0.785), 0.0, 0.005 * cos(TAU * float(q) / 4.0 + 0.785)), RED)
	for i: int in range(n):
		_rod(Vector3(0.256 * cos(TAU * float(i) / float(n)), mid_y - 0.007, 0.256 * sin(TAU * float(i) / float(n))), Vector3(0.256 * cos(TAU * float(i + 1) / float(n)), mid_y - 0.007, 0.256 * sin(TAU * float(i + 1) / float(n))), 0.0028, RED, 0.0028, 4)
		_rod(Vector3(0.1552 * cos(TAU * float(i) / float(n)), lerpf(0.583, mid_y, 0.55) - 0.005, 0.1552 * sin(TAU * float(i) / float(n))), Vector3(0.1552 * cos(TAU * float(i + 1) / float(n)), lerpf(0.583, mid_y, 0.55) - 0.005, 0.1552 * sin(TAU * float(i + 1) / float(n))), 0.0026, tint, 0.0026, 4)
		_leaf(Vector3(0.466 * cos(TAU * float(i) / float(n)), rim_y - 0.0025, 0.466 * sin(TAU * float(i) / float(n))), Vector3(0.492 * cos(TAU * float(i) / float(n)), rim_y - 0.018, 0.492 * sin(TAU * float(i) / float(n))), Vector3(-0.011 * sin(TAU * float(i) / float(n)), 0.0, 0.011 * cos(TAU * float(i) / float(n))), BRASS)
		_leaf(Vector3(0.068 * cos(TAU * float(i) / float(n)), 0.895 - drop * pow(0.0607, pw) + 0.014, 0.068 * sin(TAU * float(i) / float(n))), Vector3(0.145 * cos(TAU * float(i) / float(n)), 0.895 - drop * pow(0.2407, pw) + 0.013, 0.145 * sin(TAU * float(i) / float(n))), Vector3(-0.012 * sin(TAU * float(i) / float(n)), 0.0, 0.012 * cos(TAU * float(i) / float(n))), BRASS)

func _make_medicine_set() -> void:
	var bw: float = 0.78 / float(bays)
	var rd: float = 0.54 / float(rows)
	var br: float = minf(bw * 0.34, minf(rd * 0.42, 0.088))
	var step_y: float = 0.34 / float(max(rows - 1, 1))
	var glass: Array[Color] = [JADE.darkened(0.12), WOOD.lerp(BRASS, 0.48), TILE.darkened(0.15), LIGHT.lerp(tint, 0.35)]
	var pts: Array[Vector4] = []
	_box(0.0, 0.075, -0.01, 0.94, 0.07, 0.88, WOOD)
	_box(0.0, 0.50, -0.395, 0.83, 0.80, 0.05, WOOD.darkened(0.22))
	for s in [-1, 1]:
		_box(float(s) * 0.435, 0.485, -0.10, 0.06, 0.81, 0.66, WOOD)
		_box(float(s) * 0.435, 0.25, 0.32, 0.052, 0.34, 0.18, WOOD.darkened(0.22))
	for r in range(rows):
		var sy: float = 0.12 + float(r) * step_y
		var df: float = 0.24 - float(r) * rd + curve * 0.14 + 0.045
		_box(0.0, sy - (0.0075 if r == 0 else step_y * 0.5), (df - 0.380) * 0.5, 0.81, 0.015 if r == 0 else step_y, df + 0.380, WOOD.darkened(0.22) if r % 2 == 1 else WOOD)
		for i in range(bays):
			var t: float = (float(i) + 0.5) / float(bays)
			var p: Vector4 = Vector4(-0.39 + 0.78 * t, sy, 0.24 - (float(r) + 0.5) * rd + curve * 0.56 * t * (1.0 - t), 0.29 + (0.045 if (i + r) % 2 == 0 else -0.02))
			pts.append(p)
			_rod(Vector3(p.x, p.y, p.z), Vector3(p.x, p.y + p.w * 0.60, p.z), br, glass[(i + r) % 4], br * 0.96, 10)
			_rod(Vector3(p.x, p.y + p.w * 0.60, p.z), Vector3(p.x, p.y + p.w * 0.80, p.z), br * 0.96, glass[(i + r) % 4], br * 0.36, 8)
	_cut()
	_drum(0.0, 0.048, 0.09, 10, WOOD.darkened(0.28))
	_box(0.0, 0.905, -0.375, 0.94, 0.042, 0.13, WOOD)
	for s in [-1, 1]:
		_rod(Vector3(float(s) * 0.482, 0.48, -0.18), Vector3(float(s) * 0.482, 0.48, 0.02), 0.011, IRON, -1, 6)
		_rod(Vector3(float(s) * 0.455, 0.48, -0.18), Vector3(float(s) * 0.482, 0.48, -0.18), 0.009, BRASS, -1, 6)
		_rod(Vector3(float(s) * 0.455, 0.48, 0.02), Vector3(float(s) * 0.482, 0.48, 0.02), 0.009, BRASS, -1, 6)
		_rod(Vector3(float(s) * 0.39, 0.0, -0.34), Vector3(float(s) * 0.39, 0.052, -0.34), 0.048, IRON, 0.036, 6)
		_rod(Vector3(float(s) * 0.39, 0.0, 0.32), Vector3(float(s) * 0.39, 0.052, 0.32), 0.048, IRON, 0.036, 6)
		for r in range(rows):
			_rod(Vector3(float(s) * 0.402, 0.12 + float(r) * step_y, 0.24 - (float(r) + 0.5) * rd + br + 0.044), Vector3(float(s) * 0.402, 0.178 + float(r) * step_y, 0.24 - (float(r) + 0.5) * rd + br + 0.044), 0.009, BRASS, 0.009, 6)
			_rod(Vector3(float(s) * 0.402, 0.17 + float(r) * step_y, 0.24 - (float(r) + 0.5) * rd + br + 0.044), Vector3(0.0, 0.17 + float(r) * step_y, 0.24 - (float(r) + 0.5) * rd + br + 0.044 + curve * 0.14), 0.008, BRASS, 0.008, 6)
	for k in range(pts.size()):
		_rod(Vector3(pts[k].x, pts[k].y + pts[k].w * 0.80, pts[k].z), Vector3(pts[k].x, pts[k].y + pts[k].w * 0.96, pts[k].z), br * 0.36, glass[((k % bays) + int(floor(float(k) / float(bays)))) % 4], br * 0.33, 6)
		_rod(Vector3(pts[k].x, pts[k].y + pts[k].w * 0.95, pts[k].z), Vector3(pts[k].x, pts[k].y + pts[k].w, pts[k].z), br * 0.44, glass[((k % bays) + int(floor(float(k) / float(bays)))) % 4].lightened(0.16), br * 0.44, 6)
		_rod(Vector3(pts[k].x, pts[k].y + pts[k].w * 0.99, pts[k].z), Vector3(pts[k].x, pts[k].y + pts[k].w + 0.052, pts[k].z), br * 0.31, CREAM.lerp(WOOD, 0.42), br * 0.40, 8)
	_cut()
	_box(0.0, 0.935 + curve * 0.04, -0.365, 0.34, 0.068, 0.045, BRASS)
	_box(0.0, 0.935 + curve * 0.04, -0.342, 0.29, 0.048, 0.018, RED)
	for s in [-1, 1]:
		_box(float(s) * 0.455, 0.075, 0.415, 0.045, 0.068, 0.045, BRASS)
		_rod(Vector3(float(s) * 0.435, 0.920, -0.365), Vector3(float(s) * 0.435, 0.972, -0.365), 0.024, BRASS, 0.008, 6)
		_leaf(Vector3(float(s) * 0.165, 0.922, -0.365), Vector3(float(s) * 0.39, 0.955 + curve * 0.03, -0.365), Vector3(0.0, 0.022, 0.0), BRASS)
	for p in pts:
		_quad(Vector3(p.x - br * 0.48, p.y + p.w * 0.22, p.z + br + 0.006), Vector3(p.x + br * 0.48, p.y + p.w * 0.22, p.z + br + 0.006), Vector3(p.x + br * 0.48, p.y + p.w * 0.54, p.z + br + 0.006), Vector3(p.x - br * 0.48, p.y + p.w * 0.54, p.z + br + 0.006), CREAM)
		_quad(Vector3(p.x - br * 0.17, p.y + p.w * 0.27, p.z + br + 0.010), Vector3(p.x + br * 0.17, p.y + p.w * 0.27, p.z + br + 0.010), Vector3(p.x + br * 0.17, p.y + p.w * 0.36, p.z + br + 0.010), Vector3(p.x - br * 0.17, p.y + p.w * 0.36, p.z + br + 0.010), RED)
		_rod(Vector3(p.x, p.y + p.w + 0.048, p.z), Vector3(p.x, p.y + p.w + 0.064, p.z), br * 0.43, RED, br * 0.34, 6)

func _make_hanging_scroll() -> void:
	var c: float = 0.0 if rows < 2 else curve * 0.28
	_box(0.0, 0.822, -0.22, 0.54, 0.024, 0.48, WOOD.darkened(0.15))
	_box(0.0, 0.822, 0.01, 0.78, 0.034, 0.34, WOOD)
	_rod(Vector3(-0.39, 0.822, 0.01), Vector3(0.39, 0.822, 0.01), 0.02, WOOD, -1, 10)
	_box(0.0, 0.088, 0.01, 0.82, 0.052, 0.40, WOOD.darkened(0.15))
	_rod(Vector3(-0.41, 0.088, 0.01), Vector3(0.41, 0.088, 0.01), 0.032, WOOD, -1, 12)
	_box(0.0, 0.465, -0.01, 0.75, 0.70, 0.036, CREAM.lerp(tint, 0.3))
	for r: int in range(rows):
		var z0: float = 0.022 + sin(float(r) / float(rows) * PI) * c
		var z1: float = 0.022 + sin(float(r + 1) / float(rows) * PI) * c
		_quad(Vector3(-0.31, 0.21 + 0.49 * float(r) / float(rows), z0), Vector3(-0.31, 0.21 + 0.49 * float(r + 1) / float(rows), z1), Vector3(0.31, 0.21 + 0.49 * float(r + 1) / float(rows), z1), Vector3(0.31, 0.21 + 0.49 * float(r) / float(rows), z0), CREAM)
	_cut()
	_drum(0.938, 0.985, 0.044, 12, BRASS)
	_box(0.0, 0.96, -0.44, 0.11, 0.055, 0.06, BRASS)
	_rod(Vector3(0.0, 0.96, -0.46), Vector3(0.0, 0.96, 0.13), 0.013, IRON, 0.009, 8)
	_box(0.0, 0.706, 0.022, 0.76, 0.020, 0.065, WOOD.darkened(0.18))
	_box(0.0, 0.204, 0.022, 0.76, 0.020, 0.065, WOOD.darkened(0.18))
	for s: int in [-1, 1]:
		_rod(Vector3(float(s) * 0.30, 0.088, -0.46), Vector3(float(s) * 0.30, 0.088, 0.01), 0.011, IRON, -1, 8)
		_rod(Vector3(float(s) * 0.25, 0.838, 0.01), Vector3(0.0, 0.955, 0.05), 0.008, RED.darkened(0.28), -1, 8)
		_rod(Vector3(float(s) * 0.25, 0.805, 0.01), Vector3(float(s) * 0.25, 0.848, 0.01), 0.016, BRASS, -1, 8)
		_rod(Vector3(float(s) * 0.33, 0.822, 0.01), Vector3(float(s) * 0.38, 0.822, 0.01), 0.025, BRASS, -1, 8)
		_rod(Vector3(float(s) * 0.36, 0.088, 0.01), Vector3(float(s) * 0.405, 0.088, 0.01), 0.038, BRASS, -1, 10)
		for r: int in range(rows):
			_rod(Vector3(float(s) * 0.318, 0.21 + 0.49 * float(r) / float(rows), 0.022 + sin(float(r) / float(rows) * PI) * c), Vector3(float(s) * 0.318, 0.21 + 0.49 * float(r + 1) / float(rows), 0.022 + sin(float(r + 1) / float(rows) * PI) * c), 0.01, WOOD, -1, 6)
	_cut()
	_drum(0.016, 0.062, 0.022, 10, BRASS)
	_box(-0.23, 0.26, 0.078 + sin(0.147 * PI) * c, 0.044, 0.044, 0.022, RED)
	for s: int in [-1, 1]:
		_rod(Vector3(float(s) * 0.38, 0.822, 0.01), Vector3(float(s) * 0.445, 0.822, 0.01), 0.024, JADE, 0.014, 10)
		_rod(Vector3(float(s) * 0.405, 0.088, 0.01), Vector3(float(s) * 0.448, 0.088, 0.01), 0.036, WOOD, 0.024, 10)
		_rod(Vector3(float(s) * 0.448, 0.088, 0.01), Vector3(float(s) * 0.482, 0.088, 0.01), 0.026, JADE, 0.010, 10)
		_rod(Vector3(float(s) * 0.34, 0.062, 0.01), Vector3(float(s) * 0.34, 0.044, 0.01), 0.012, BRASS, 0.016, 8)
		_rod(Vector3(float(s) * 0.34, 0.044, 0.01), Vector3(float(s) * 0.34, 0.014, 0.01), 0.012, RED, 0.022, 8)
		_leaf(Vector3(float(s) * 0.16, 0.812, 0.048), Vector3(float(s) * 0.18, 0.655, 0.068 + sin(0.91 * PI) * c), Vector3(0.028, 0.0, 0.01), RED)
	for i: int in range(bays):
		var bx0: float = -0.30 + 0.60 * float(i) / float(bays)
		var bx1: float = -0.30 + 0.60 * float(i + 1) / float(bays)
		var ph: float = 0.50 + 0.14 * absf(sin(float(i) * 1.9 + 0.4))
		var zm: float = 0.05 + sin((ph - 0.21) / 0.49 * PI) * c
		_tri(Vector3(bx0, 0.39, 0.048 + sin(0.367 * PI) * c), Vector3((bx0 + bx1) * 0.5, ph, zm), Vector3(bx1, 0.39, 0.048 + sin(0.367 * PI) * c), JADE.lerp(CREAM, 0.45))
		_quad(Vector3(bx0 + 0.01, 0.34, 0.056 + sin(0.265 * PI) * c), Vector3(bx0 + 0.01, ph - 0.07, zm + 0.008), Vector3(bx1 - 0.01, ph - 0.05, zm + 0.008), Vector3(bx1 - 0.01, 0.34, 0.056 + sin(0.265 * PI) * c), IRON.lerp(TILE, 0.35))
		_rod(Vector3(bx0 + 0.01, ph - 0.068, zm + 0.012), Vector3(bx1 - 0.01, ph - 0.048, zm + 0.012), 0.006, TILE, -1, 6)
		_quad(Vector3(bx0, 0.245 + 0.03 * float(i % 2), 0.066 + sin(0.10 * PI) * c), Vector3(bx0, 0.275 + 0.03 * float(i % 2), 0.066 + sin(0.12 * PI) * c), Vector3(bx1, 0.265 + 0.03 * float(i % 2), 0.066 + sin(0.12 * PI) * c), Vector3(bx1, 0.235 + 0.03 * float(i % 2), 0.066 + sin(0.10 * PI) * c), LIGHT.lerp(JADE, 0.4))
	for k: int in range(8):
		_tri(Vector3(0.16, 0.625, 0.044 + sin(0.77 * PI) * c), Vector3(0.16 + cos(float(k + 1) * TAU / 8.0) * 0.048, 0.625 + sin(float(k + 1) * TAU / 8.0) * 0.036, 0.044 + sin(0.77 * PI) * c), Vector3(0.16 + cos(float(k) * TAU / 8.0) * 0.048, 0.625 + sin(float(k) * TAU / 8.0) * 0.036, 0.044 + sin(0.77 * PI) * c), RED)
	for k: int in range(4):
		_rod(Vector3(-0.14 + 0.07 * float(k), 0.28 + 0.055 * sin(float(k) * PI / 4.0), 0.072 + sin(0.25 * PI) * c), Vector3(-0.07 + 0.07 * float(k), 0.28 + 0.055 * sin(float(k + 1) * PI / 4.0), 0.072 + sin(0.25 * PI) * c), 0.008, WOOD, -1, 6)
