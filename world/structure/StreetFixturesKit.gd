@tool
extends "res://world/structure/StreetWorkshop.gd"

func _construct(kind: String) -> void:
	match kind:
		"RainHopper": _make_rain_hopper()
		"RoofVent": _make_roof_vent()
		"HangingLamp": _make_hanging_lamp()
		"StoneLight": _make_stone_light()
		"WallSconce": _make_wall_sconce()
		"BambooShade": _make_bamboo_shade()
		"RainAwning": _make_rain_awning()
		"DoorPull": _make_door_pull()
		_: push_error("Unknown member: " + kind)

func _make_rain_hopper() -> void:
	var n: int = clampi(8 + (bays / 2) * 2, 10, 14)
	var fl: float = curve * 0.16
	var rxs: Array[float] = [0.24, 0.30 + fl * 0.75, 0.36 + fl]
	var rzs: Array[float] = [0.21, 0.26 + fl * 0.65, 0.32 + fl * 0.8]
	_box(0.0, 0.022, 0.06, 0.70, 0.044, 0.74, TILE)
	_drum(0.04, 0.60, 0.14, 16, IRON)
	_drum(0.04, 0.135, 0.175, 16, IRON)
	_rod(Vector3(0.0, 0.58, 0.0), Vector3(0.0, 0.69, 0.0), 0.145, tint, 0.245, 16)
	_quad(Vector3(-0.12, 0.13, 0.02), Vector3(-0.135, 0.095, 0.34), Vector3(0.135, 0.095, 0.34), Vector3(0.12, 0.13, 0.02), IRON)
	_quad(Vector3(-0.12, 0.072, 0.02), Vector3(0.12, 0.072, 0.02), Vector3(0.135, 0.048, 0.34), Vector3(-0.135, 0.048, 0.34), IRON)
	_box(0.0, 0.885, -0.35, 0.24, 0.016, 0.26, IRON)
	for s in [-1.0, 1.0]:
		_quad(Vector3(s * 0.12, 0.072, 0.02), Vector3(s * (0.12 if s > 0.0 else 0.135), 0.13 if s > 0.0 else 0.048, 0.02 if s > 0.0 else 0.34), Vector3(s * 0.135, 0.095, 0.34), Vector3(s * (0.135 if s > 0.0 else 0.12), 0.048 if s > 0.0 else 0.13, 0.34 if s > 0.0 else 0.02), IRON)
		_box(s * 0.112, 0.916, -0.35, 0.022, 0.056, 0.26, IRON)
	for i in range(n):
		var a0: float = PI * 0.5 + PI * float(2 * i - 1) / float(n)
		var a1: float = a0 + PI * 2.0 / float(n)
		for j in range(2):
			_quad(Vector3(cos(a0) * rxs[j], 0.68 + 0.105 * float(j), sin(a0) * rzs[j]), Vector3(cos(a0) * rxs[j + 1], 0.785 + 0.105 * float(j), sin(a0) * rzs[j + 1]), Vector3(cos(a1) * rxs[j + 1], 0.785 + 0.105 * float(j), sin(a1) * rzs[j + 1]), Vector3(cos(a1) * rxs[j], 0.68 + 0.105 * float(j), sin(a1) * rzs[j]), tint if j == 0 else JADE)
			_quad(Vector3(cos(a0) * (rxs[j] - 0.036), 0.68 + 0.105 * float(j), sin(a0) * (rzs[j] - 0.036)), Vector3(cos(a1) * (rxs[j] - 0.036), 0.68 + 0.105 * float(j), sin(a1) * (rzs[j] - 0.036)), Vector3(cos(a1) * (rxs[j + 1] - 0.036), 0.785 + 0.105 * float(j), sin(a1) * (rzs[j + 1] - 0.036)), Vector3(cos(a0) * (rxs[j + 1] - 0.036), 0.785 + 0.105 * float(j), sin(a0) * (rzs[j + 1] - 0.036)), IRON)
		_quad(Vector3(cos(a0) * rxs[2], 0.89, sin(a0) * rzs[2]), Vector3(cos(a0) * (rxs[2] - 0.036), 0.89, sin(a0) * (rzs[2] - 0.036)), Vector3(cos(a1) * (rxs[2] - 0.036), 0.89, sin(a1) * (rzs[2] - 0.036)), Vector3(cos(a1) * rxs[2], 0.89, sin(a1) * rzs[2]), BRASS)
	_cut()
	_box(0.0, 0.91, -0.472, 0.44, 0.095, 0.028, WOOD)
	_box(0.0, 0.888, rzs[2] + 0.025, 0.21, 0.016, 0.13, BRASS)
	for s in [-1.0, 1.0]:
		_box(s * 0.25, 0.056, 0.17, 0.07, 0.024, 0.42, TILE)
		_rod(Vector3(s * 0.19, 0.84, -rzs[1]), Vector3(s * 0.19, 0.885, -0.46), 0.013, IRON, 0.015, 6)
	for r in range(clampi(rows, 2, 5)):
		var ry: float = 0.18 + 0.36 * float(r) / float(clampi(rows, 2, 5) - 1)
		_drum(ry - 0.012, ry + 0.012, 0.172, 14, BRASS)
		_box(0.0, ry, -0.46, 0.46, 0.026, 0.03, IRON)
		_box(0.0, ry, -0.29, 0.09, 0.022, 0.32, IRON)
	for i in range(n):
		var a0: float = PI * 0.5 + PI * float(2 * i - 1) / float(n)
		_rod(Vector3(cos(a0) * rxs[0], 0.68, sin(a0) * rzs[0]), Vector3(cos(a0) * rxs[1], 0.785, sin(a0) * rzs[1]), 0.015, BRASS, 0.016, 8)
		_rod(Vector3(cos(a0) * rxs[1], 0.785, sin(a0) * rzs[1]), Vector3(cos(a0) * rxs[2], 0.89, sin(a0) * rzs[2]), 0.016, BRASS, 0.018, 8)
		_rod(Vector3(cos(a0) * rxs[2], 0.89, sin(a0) * rzs[2]), Vector3(cos(a0 + PI * 2.0 / float(n)) * rxs[2], 0.89, sin(a0 + PI * 2.0 / float(n)) * rzs[2]), 0.014, BRASS, 0.014, 8)
	for k in range(clampi(bays + 1, 2, 5)):
		var bz: float = -0.18 + 0.36 * float(k) / float(clampi(bays + 1, 2, 5) - 1)
		_rod(Vector3(absf(bz) * 0.42 - rxs[1] - 0.015, 0.845, bz), Vector3(rxs[1] + 0.015 - absf(bz) * 0.42, 0.845, bz), 0.009, IRON, 0.009, 6)
	_cut()
	_box(0.0, 0.785, rzs[1] - 0.008, 0.21, 0.068, 0.036, BRASS)
	_box(0.0, 0.785, rzs[1] + 0.012, 0.16, 0.048, 0.014, CREAM)
	_box(0.0, 0.785, rzs[1] + 0.020, 0.068, 0.026, 0.012, RED)
	_drum(0.582, 0.602, 0.176, 14, BRASS)
	_drum(0.668, 0.684, 0.242, 14, BRASS)
	for i in range(n):
		_leaf(Vector3(cos(PI * 0.5 + PI * float(2 * i - 1) / float(n)) * rxs[2], 0.89, sin(PI * 0.5 + PI * float(2 * i - 1) / float(n)) * rzs[2]), Vector3(cos(PI * 0.5 + PI * float(2 * i - 1) / float(n)) * (rxs[2] + 0.032), 0.935, sin(PI * 0.5 + PI * float(2 * i - 1) / float(n)) * (rzs[2] + 0.032)), Vector3(-sin(PI * 0.5 + PI * float(2 * i - 1) / float(n)) * 0.032, 0.0, cos(PI * 0.5 + PI * float(2 * i - 1) / float(n)) * 0.032), BRASS)
		_leaf(Vector3(cos(PI * 0.5 + PI * float(2 * i - 1) / float(n)) * rxs[0], 0.68, sin(PI * 0.5 + PI * float(2 * i - 1) / float(n)) * rzs[0]), Vector3(cos(PI * 0.5 + PI * float(2 * i - 1) / float(n)) * (rxs[0] + 0.015), 0.638, sin(PI * 0.5 + PI * float(2 * i - 1) / float(n)) * (rzs[0] + 0.015)), Vector3(-sin(PI * 0.5 + PI * float(2 * i - 1) / float(n)) * 0.024, 0.0, cos(PI * 0.5 + PI * float(2 * i - 1) / float(n)) * 0.024), JADE)

func _make_roof_vent() -> void:
	var nb: int = clampi(bays, 1, 10)
	var nr: int = clampi(rows, 1, 8)
	var cv: float = clampf(curve, 0.0, 0.38)
	_box(0.0, 0.02, 0.0, 0.78, 0.04, 0.78, IRON)
	_box(0.0, 0.095, 0.0, 0.72, 0.09, 0.72, RED)
	_drum(0.14, 0.242, 0.268, 16, CREAM)
	_drum(0.14, 0.785, 0.145, 16, IRON.darkened(0.55))
	_drum(0.735, 0.778, 0.165, 16, JADE)
	for si in range(4):
		_quad(Vector3(cos(float(si) * PI * 0.5 + PI * 0.25) * 0.516, 0.08, sin(float(si) * PI * 0.5 + PI * 0.25) * 0.516), Vector3(cos(float(si) * PI * 0.5 + PI * 0.25) * 0.678, 0.0, sin(float(si) * PI * 0.5 + PI * 0.25) * 0.678), Vector3(cos(float(si + 1) * PI * 0.5 + PI * 0.25) * 0.678, 0.0, sin(float(si + 1) * PI * 0.5 + PI * 0.25) * 0.678), Vector3(cos(float(si + 1) * PI * 0.5 + PI * 0.25) * 0.516, 0.08, sin(float(si + 1) * PI * 0.5 + PI * 0.25) * 0.516), TILE)
	for ti in range(nr + 4):
		var t0: float = float(ti - nr) / 3.0
		var r0: float = 0.312 if ti < nr else (0.245 if ti == nr + 3 else lerpf(0.45, 0.16, t0))
		var r1: float = 0.215 if ti < nr else (0.055 if ti == nr + 3 else lerpf(0.45, 0.16, t0 + 1.0 / 3.0))
		var y0: float = lerpf(0.26, 0.515, (float(ti) + 0.5) / float(nr)) - minf(0.034, 0.09 / float(nr)) if ti < nr else (0.822 + cv * 0.02 if ti == nr + 3 else lerpf(0.55, 0.77, t0) - sin(t0 * PI) * cv * 0.18 + (1.0 - t0) * (1.0 - t0) * cv * 0.07)
		var y1: float = lerpf(0.26, 0.515, (float(ti) + 0.5) / float(nr)) + minf(0.034, 0.09 / float(nr)) if ti < nr else (0.902 if ti == nr + 3 else lerpf(0.55, 0.77, t0 + 1.0 / 3.0) - sin((t0 + 1.0 / 3.0) * PI) * cv * 0.18 + (2.0 / 3.0 - t0) * (2.0 / 3.0 - t0) * cv * 0.07)
		for si in range(16):
			var a0: float = float(si) * TAU / 16.0
			var a1: float = float(si + 1) * TAU / 16.0
			_quad(Vector3(cos(a0) * r1, y1, sin(a0) * r1), Vector3(cos(a0) * r0, y0, sin(a0) * r0), Vector3(cos(a1) * r0, y0, sin(a1) * r0), Vector3(cos(a1) * r1, y1, sin(a1) * r1), IRON if ti < nr else (TILE if ti == nr + 3 else tint))
			_quad(Vector3(cos(a0) * r1, y1 - 0.003, sin(a0) * r1), Vector3(cos(a1) * r1, y1 - 0.003, sin(a1) * r1), Vector3(cos(a1) * r0, y0 - 0.003, sin(a1) * r0), Vector3(cos(a0) * r0, y0 - 0.003, sin(a0) * r0), IRON.darkened(0.32))
			if ti == nr or ti == nr + 3:
				_quad(Vector3(cos(a0) * r0, y0, sin(a0) * r0), Vector3(cos(a0) * r0, y0 - 0.018, sin(a0) * r0), Vector3(cos(a1) * r0, y0 - 0.018, sin(a1) * r0), Vector3(cos(a1) * r0, y0, sin(a1) * r0), IRON)
	_cut()
	_box(0.0, 0.153, 0.0, 0.76, 0.026, 0.76, IRON)
	_drum(0.218, 0.248, 0.305, 16, IRON)
	_box(0.0, 0.092, 0.368, 0.22, 0.064, 0.026, IRON)
	for ci in range(4):
		var ac: float = float(ci) * PI * 0.5 + PI * 0.25
		_rod(Vector3(cos(ac) * 0.452, 0.155, sin(ac) * 0.452), Vector3(cos(ac) * 0.311, 0.238, sin(ac) * 0.311), 0.015, IRON, 0.013, 8)
		_rod(Vector3(cos(ac) * 0.311, 0.232, sin(ac) * 0.311), Vector3(cos(ac) * 0.311, 0.650 - cv * 0.16, sin(ac) * 0.311), 0.014, IRON, 0.014, 8)
		_rod(Vector3(cos(ac) * 0.155, 0.745, sin(ac) * 0.155), Vector3(cos(ac) * 0.155, 0.854, sin(ac) * 0.155), 0.011, IRON, 0.010, 8)
	for bi in range(nb):
		var ab: float = float(bi) * TAU / float(nb)
		_rod(Vector3(cos(ab) * 0.305, 0.232, sin(ab) * 0.305), Vector3(cos(ab) * 0.305, 0.652 - cv * 0.162, sin(ab) * 0.305), 0.008, IRON, 0.008, 5)
		_rod(Vector3(cos(ab) * 0.452, 0.558 + cv * 0.07, sin(ab) * 0.452), Vector3(cos(ab) * 0.305, 0.668 - cv * 0.162, sin(ab) * 0.305), 0.009, IRON.darkened(0.2), 0.008, 5)
		_rod(Vector3(cos(ab) * 0.305, 0.668 - cv * 0.162, sin(ab) * 0.305), Vector3(cos(ab) * 0.162, 0.778, sin(ab) * 0.162), 0.008, IRON.darkened(0.2), 0.007, 5)
	_cut()
	_drum(0.885, 0.908, 0.068, 12, BRASS)
	_rod(Vector3(0.0, 0.905, 0.0), Vector3(0.0, 0.992, 0.0), 0.036, BRASS, 0.004, 10)
	_rod(Vector3(0.0, 0.935, -0.29), Vector3(0.0, 0.935, 0.30), 0.008, IRON, 0.008, 6)
	_leaf(Vector3(0.0, 0.935, 0.24), Vector3(0.0, 0.935, 0.38), Vector3(0.0, 0.048, 0.0), BRASS)
	_leaf(Vector3(0.0, 0.935, -0.17), Vector3(0.0, 0.935, -0.34), Vector3(0.0, 0.056, 0.0), RED)
	_box(0.0, 0.092, 0.386, 0.16, 0.040, 0.014, CREAM)
	_box(0.0, 0.195, 0.278, 0.048, 0.026, 0.016, LIGHT)
	_rod(Vector3(0.16, 0.092, 0.345), Vector3(0.24, 0.105, 0.425), 0.008, WOOD, 0.012, 8)
	for bi in range(nb):
		_leaf(Vector3(cos(float(bi) * TAU / float(nb)) * 0.445, 0.556 + cv * 0.07, sin(float(bi) * TAU / float(nb)) * 0.445), Vector3(cos(float(bi) * TAU / float(nb)) * 0.492, 0.588 + cv * 0.13, sin(float(bi) * TAU / float(nb)) * 0.492), Vector3(0.0, 0.022, 0.0), BRASS)

func _make_hanging_lamp() -> void:
	var re:float = 0.37 + curve * 0.14
	var ye:float = 0.595 + curve * 0.06
	var rw:float = 0.32 + curve * 0.16
	var up:Vector3 = Vector3(0.0, 1.0, 0.0)
	var hx:Array[Vector3] = [Vector3(0.5, 0.0, 0.866), Vector3(1.0, 0.0, 0.0), Vector3(0.5, 0.0, -0.866), Vector3(-0.5, 0.0, -0.866), Vector3(-1.0, 0.0, 0.0), Vector3(-0.5, 0.0, 0.866)]
	_drum(0.955, 1.0, 0.145, 8, IRON)
	_drum(0.922, 0.962, 0.088, 8, BRASS)
	_rod(up * 0.72, up * 0.93, 0.017, IRON, 0.017, 6)
	_drum(0.695, 0.758, 0.128, 8, IRON)
	_drum(0.556, 0.608, 0.256, 8, WOOD)
	_drum(0.502, 0.566, 0.128, 8, CREAM)
	_drum(0.278, 0.514, 0.11, 8, LIGHT)
	_drum(0.228, 0.288, 0.128, 8, CREAM)
	_rod(up * 0.106, up * 0.236, 0.122, BRASS, 0.095, 8)
	_rod(Vector3.ZERO, up * 0.114, 0.01, RED, 0.044, 8)
	for i:int in 6:
		_quad(hx[i] * re + up * ye, hx[i] * (0.235 + curve * 0.03) + up * 0.67, hx[(i + 1) % 6] * (0.235 + curve * 0.03) + up * 0.67, hx[(i + 1) % 6] * re + up * ye, TILE)
		_quad(hx[i] * (0.235 + curve * 0.03) + up * 0.67, hx[i] * 0.115 + up * 0.745, hx[(i + 1) % 6] * 0.115 + up * 0.745, hx[(i + 1) % 6] * (0.235 + curve * 0.03) + up * 0.67, TILE)
		_quad(hx[i] * re + up * ye, hx[(i + 1) % 6] * re + up * ye, hx[(i + 1) % 6] * 0.215 + up * 0.582, hx[i] * 0.215 + up * 0.582, WOOD)
		_quad(hx[i] * 0.125 + up * 0.155, hx[i] * 0.242 + up * 0.22, hx[(i + 1) % 6] * 0.242 + up * 0.22, hx[(i + 1) % 6] * 0.125 + up * 0.155, tint)
		_rod(hx[i] * 0.242 + up * 0.22, hx[i] * rw + up * 0.44, 0.017, IRON, 0.019, 6)
		_rod(hx[i] * rw + up * 0.44, hx[i] * 0.278 + up * 0.58, 0.019, IRON, 0.017, 6)
		_rod(hx[i] * 0.278 + up * 0.58, hx[(i + 1) % 6] * 0.278 + up * 0.58, 0.016, IRON, 0.016, 4)
		_rod(hx[i] * rw + up * 0.44, hx[(i + 1) % 6] * rw + up * 0.44, 0.012, IRON, 0.012, 4)
		_rod(hx[i] * 0.242 + up * 0.22, hx[(i + 1) % 6] * 0.242 + up * 0.22, 0.015, IRON, 0.015, 4)
	_cut()
	for i:int in 6:
		_rod(hx[i] * 0.11 + up * 0.75, hx[i] * (0.235 + curve * 0.03) + up * 0.678, 0.013, IRON, 0.013, 4)
		_rod(hx[i] * (0.235 + curve * 0.03) + up * 0.678, hx[i] * (re + 0.025) + up * (ye + 0.012), 0.013, IRON, 0.011, 4)
		_rod(hx[i] * 0.095 + up * 0.185, hx[i] * 0.242 + up * 0.22, 0.011, IRON, 0.01, 4)
		_rod((hx[i] * 0.278 + up * 0.58).lerp(hx[(i + 1) % 6] * 0.278 + up * 0.58, 0.24), (hx[i] * 0.278 + up * 0.58).lerp(hx[i] * rw + up * 0.44, 0.45), 0.008, BRASS, 0.008, 4)
		_rod((hx[(i + 1) % 6] * 0.278 + up * 0.58).lerp(hx[i] * 0.278 + up * 0.58, 0.24), (hx[(i + 1) % 6] * 0.278 + up * 0.58).lerp(hx[(i + 1) % 6] * rw + up * 0.44, 0.45), 0.008, BRASS, 0.008, 4)
		for r:int in rows:
			var yl:float = 0.22 + 0.36 * float(r + 1) / float(rows + 1)
			var rl:float = lerpf(0.242, rw, (yl - 0.22) / 0.22) if yl <= 0.44 else lerpf(rw, 0.278, (yl - 0.44) / 0.14)
			_rod(hx[i] * rl + up * yl, hx[(i + 1) % 6] * rl + up * yl, 0.008, BRASS, 0.008, 4)
		for b:int in bays:
			_rod(hx[i].lerp(hx[(i + 1) % 6], float(b + 1) / float(bays + 1)) * 0.242 + up * 0.22, hx[i].lerp(hx[(i + 1) % 6], float(b + 1) / float(bays + 1)) * rw + up * 0.44, 0.006, BRASS, 0.006, 3)
			_rod(hx[i].lerp(hx[(i + 1) % 6], float(b + 1) / float(bays + 1)) * rw + up * 0.44, hx[i].lerp(hx[(i + 1) % 6], float(b + 1) / float(bays + 1)) * 0.278 + up * 0.58, 0.006, BRASS, 0.006, 3)
	_cut()
	_drum(0.81, 0.858, 0.038, 8, JADE)
	_drum(0.072, 0.112, 0.048, 8, JADE)
	for i:int in 6:
		_leaf(hx[i] * (re + 0.014) + up * (ye + 0.008), hx[i] * (re + 0.05) + up * (ye + 0.036), (hx[(i + 1) % 6] - hx[(i + 5) % 6]) * 0.011, BRASS)
		_rod(hx[i] * (re + 0.008) + up * (ye + 0.01), hx[i] * (re + 0.008) + up * (ye - 0.072), 0.006, BRASS, 0.006, 4)
		_rod(hx[i] * (re + 0.008) + up * (ye - 0.068), hx[i] * (re + 0.008) + up * (ye - 0.104), 0.014, JADE, 0.004, 4)
		_leaf(hx[i] * 0.024 + up * 0.068, hx[i] * 0.055 + up * 0.004, (hx[(i + 1) % 6] - hx[(i + 5) % 6]) * 0.008, RED)
		_box(hx[i].x * rw, 0.44, hx[i].z * rw, 0.044, 0.048, 0.044, BRASS)

func _make_stone_light() -> void:
	var sides: int = maxi(3, bays)
	var a_off: float = PI * 0.5 - PI / float(sides)
	var rs: float = float(maxi(1, rows - 1))
	_box(0.0, 0.025, 0.0, 0.62, 0.050, 0.62, tint)
	_box(0.0, 0.068, 0.0, 0.50, 0.040, 0.50, CREAM)
	for d: Array in [[0.086, 0.168, 0.175, 16, tint], [0.166, 0.225, 0.245, 16, CREAM], [0.223, 0.365, 0.125, 12, tint], [0.363, 0.418, 0.265, 16, tint], [0.416, 0.592, 0.105, 12, LIGHT], [0.590, 0.632, 0.245, 16, tint], [0.628, 0.892, 0.115, 12, IRON], [0.888, 0.916, 0.108, 12, CREAM], [0.914, 0.962, 0.064, 12, JADE]]:
		_drum(d[0], d[1], d[2], d[3], d[4])
	for idx: int in range(rows * sides * 2):
		var s: int = idx % 2
		var rf: float = floorf(float(idx) / float(sides * 2))
		var ang: float = a_off + float(int(floorf(float(idx) * 0.5)) % sides) * TAU / float(sides)
		var d0: Vector3 = Vector3(cos(ang), 0.0, sin(ang)).lerp(Vector3(cos(ang + TAU / float(sides)), 0.0, sin(ang + TAU / float(sides))), float(s) * 0.5)
		var d1: Vector3 = Vector3(cos(ang), 0.0, sin(ang)).lerp(Vector3(cos(ang + TAU / float(sides)), 0.0, sin(ang + TAU / float(sides))), float(s) * 0.5 + 0.5)
		for k: int in range(3):
			var u0: float = float(k) / 3.0
			var u1: float = float(k + 1) / 3.0
			_quad(d0 * (lerpf(0.095, lerpf(0.460, 0.245, rf / rs), u0) + curve * 0.05 * u0 * u0 * float(1 - s)) + Vector3(0.0, lerpf(0.615 + (rf + 1.0) * 0.23 / float(rows) + 0.048, 0.615 + rf * 0.23 / float(rows), u0) - curve * 0.14 * u0 * (1.0 - u0) + curve * 0.11 * u0 * u0 * float(1 - s), 0.0), d0 * (lerpf(0.095, lerpf(0.460, 0.245, rf / rs), u1) + curve * 0.05 * u1 * u1 * float(1 - s)) + Vector3(0.0, lerpf(0.615 + (rf + 1.0) * 0.23 / float(rows) + 0.048, 0.615 + rf * 0.23 / float(rows), u1) - curve * 0.14 * u1 * (1.0 - u1) + curve * 0.11 * u1 * u1 * float(1 - s), 0.0), d1 * (lerpf(0.095, lerpf(0.460, 0.245, rf / rs), u1) + curve * 0.05 * u1 * u1 * float(s)) + Vector3(0.0, lerpf(0.615 + (rf + 1.0) * 0.23 / float(rows) + 0.048, 0.615 + rf * 0.23 / float(rows), u1) - curve * 0.14 * u1 * (1.0 - u1) + curve * 0.11 * u1 * u1 * float(s), 0.0), d1 * (lerpf(0.095, lerpf(0.460, 0.245, rf / rs), u0) + curve * 0.05 * u0 * u0 * float(s)) + Vector3(0.0, lerpf(0.615 + (rf + 1.0) * 0.23 / float(rows) + 0.048, 0.615 + rf * 0.23 / float(rows), u0) - curve * 0.14 * u0 * (1.0 - u0) + curve * 0.11 * u0 * u0 * float(s), 0.0), TILE)
			_quad(d0 * (lerpf(0.095, lerpf(0.460, 0.245, rf / rs), u0) + curve * 0.05 * u0 * u0 * float(1 - s)) + Vector3(0.0, lerpf(0.615 + (rf + 1.0) * 0.23 / float(rows) + 0.048, 0.615 + rf * 0.23 / float(rows), u0) - curve * 0.14 * u0 * (1.0 - u0) + curve * 0.11 * u0 * u0 * float(1 - s) - 0.014, 0.0), d1 * (lerpf(0.095, lerpf(0.460, 0.245, rf / rs), u0) + curve * 0.05 * u0 * u0 * float(s)) + Vector3(0.0, lerpf(0.615 + (rf + 1.0) * 0.23 / float(rows) + 0.048, 0.615 + rf * 0.23 / float(rows), u0) - curve * 0.14 * u0 * (1.0 - u0) + curve * 0.11 * u0 * u0 * float(s) - 0.014, 0.0), d1 * (lerpf(0.095, lerpf(0.460, 0.245, rf / rs), u1) + curve * 0.05 * u1 * u1 * float(s)) + Vector3(0.0, lerpf(0.615 + (rf + 1.0) * 0.23 / float(rows) + 0.048, 0.615 + rf * 0.23 / float(rows), u1) - curve * 0.14 * u1 * (1.0 - u1) + curve * 0.11 * u1 * u1 * float(s) - 0.014, 0.0), d0 * (lerpf(0.095, lerpf(0.460, 0.245, rf / rs), u1) + curve * 0.05 * u1 * u1 * float(1 - s)) + Vector3(0.0, lerpf(0.615 + (rf + 1.0) * 0.23 / float(rows) + 0.048, 0.615 + rf * 0.23 / float(rows), u1) - curve * 0.14 * u1 * (1.0 - u1) + curve * 0.11 * u1 * u1 * float(1 - s) - 0.014, 0.0), WOOD)
		_quad(d0 * (lerpf(0.460, 0.245, rf / rs) + curve * 0.05 * float(1 - s)) + Vector3(0.0, 0.615 + rf * 0.23 / float(rows) + curve * 0.11 * float(1 - s), 0.0), d0 * (lerpf(0.460, 0.245, rf / rs) + curve * 0.05 * float(1 - s)) + Vector3(0.0, 0.615 + rf * 0.23 / float(rows) + curve * 0.11 * float(1 - s) - 0.014, 0.0), d1 * (lerpf(0.460, 0.245, rf / rs) + curve * 0.05 * float(s)) + Vector3(0.0, 0.615 + rf * 0.23 / float(rows) + curve * 0.11 * float(s) - 0.014, 0.0), d1 * (lerpf(0.460, 0.245, rf / rs) + curve * 0.05 * float(s)) + Vector3(0.0, 0.615 + rf * 0.23 / float(rows) + curve * 0.11 * float(s), 0.0), TILE)
	_cut()
	_box(0.0, 0.021, 0.34, 0.24, 0.042, 0.14, CREAM)
	_rod(Vector3(0.0, 0.955, 0.0), Vector3(0.0, 0.998, 0.0), 0.020, BRASS, 0.004, 8)
	for i: int in range(sides):
		var c0: Vector3 = Vector3(cos(a_off + float(i) * TAU / float(sides)), 0.0, sin(a_off + float(i) * TAU / float(sides)))
		var c1: Vector3 = Vector3(cos(a_off + float(i + 1) * TAU / float(sides)), 0.0, sin(a_off + float(i + 1) * TAU / float(sides)))
		_rod(c0 * 0.215 + Vector3(0.0, 0.412, 0.0), c0 * 0.215 + Vector3(0.0, 0.596, 0.0), 0.024, tint, 0.021, 6)
		_rod(c0 * 0.215 + Vector3(0.0, 0.436, 0.0), c1 * 0.215 + Vector3(0.0, 0.436, 0.0), 0.011, WOOD, -1, 5)
		_rod(c0 * 0.215 + Vector3(0.0, 0.576, 0.0), c1 * 0.215 + Vector3(0.0, 0.576, 0.0), 0.011, WOOD, -1, 5)
		_rod(c0 * 0.120 + Vector3(0.0, 0.315, 0.0), c0 * 0.245 + Vector3(0.0, 0.382, 0.0), 0.016, WOOD, 0.012, 5)
		for r: int in range(rows):
			var re: Vector3 = c0 * (lerpf(0.460, 0.245, float(r) / rs) + curve * 0.05) + Vector3(0.0, 0.615 + float(r) * 0.23 / float(rows) + curve * 0.11 + 0.008, 0.0)
			_rod(c0 * 0.095 + Vector3(0.0, 0.615 + float(r + 1) * 0.23 / float(rows) + 0.056, 0.0), c0 * (lerpf(0.095, lerpf(0.460, 0.245, float(r) / rs), 0.5) + curve * 0.0125) + Vector3(0.0, 0.615 + (float(r) + 0.5) * 0.23 / float(rows) + 0.032 - curve * 0.0075, 0.0), 0.014, IRON, 0.012, 5)
			_rod(c0 * (lerpf(0.095, lerpf(0.460, 0.245, float(r) / rs), 0.5) + curve * 0.0125) + Vector3(0.0, 0.615 + (float(r) + 0.5) * 0.23 / float(rows) + 0.032 - curve * 0.0075, 0.0), re, 0.012, IRON, 0.009, 5)
			_rod(c0 * 0.112 + Vector3(0.0, 0.621 + float(r) * 0.23 / float(rows), 0.0), re - Vector3(0.0, 0.026, 0.0), 0.010, WOOD, 0.008, 5)
	_cut()
	for d: Array in [[0.118, 0.136, 0.184, JADE], [0.244, 0.260, 0.136, IRON], [0.580, 0.596, 0.256, RED], [0.910, 0.924, 0.082, BRASS]]:
		_drum(d[0], d[1], d[2], 12, d[3])
	_box(0.0, 0.612, 0.248, 0.13, 0.028, 0.024, RED)
	for j: int in range(rows * sides):
		var c0: Vector3 = Vector3(cos(a_off + float(j % sides) * TAU / float(sides)), 0.0, sin(a_off + float(j % sides) * TAU / float(sides)))
		var tp: Vector3 = c0 * (lerpf(0.460, 0.245, floorf(float(j) / float(sides)) / rs) + curve * 0.05) + Vector3(0.0, 0.615 + floorf(float(j) / float(sides)) * 0.23 / float(rows) + curve * 0.11, 0.0)
		_rod(tp - c0 * 0.018 + Vector3(0.0, 0.006, 0.0), tp + c0 * 0.014 + Vector3(0.0, 0.026 + curve * 0.04, 0.0), 0.009, BRASS, 0.003, 5)
		_leaf(tp - c0 * 0.028 + Vector3(0.0, 0.014, 0.0), tp + Vector3(0.0, 0.036, 0.0), Vector3(-c0.z, 0.0, c0.x) * 0.016, JADE)
		if j < sides:
			_leaf(c0 * 0.232 + Vector3(0.0, 0.205, 0.0), c0 * 0.268 + Vector3(0.0, 0.238, 0.0), Vector3(-c0.z, 0.0, c0.x) * 0.042, CREAM)
			_leaf(c0 * 0.082 + Vector3(0.0, 0.900, 0.0), c0 * 0.112 + Vector3(0.0, 0.930, 0.0), Vector3(-c0.z, 0.0, c0.x) * 0.024, BRASS)
			_rod(tp - Vector3(0.0, 0.014, 0.0), tp - Vector3(0.0, 0.050, 0.0), 0.004, IRON, -1, 4)
			_rod(tp - Vector3(0.0, 0.048, 0.0), tp - Vector3(0.0, 0.084, 0.0), 0.009, BRASS, 0.020, 6)
			_rod(tp - Vector3(0.0, 0.082, 0.0), tp - Vector3(0.0, 0.118, 0.0), 0.007, RED, 0.002, 4)

func _make_wall_sconce() -> void:
	var ribs: int = bays + 4
	var cz: float = 0.15
	var flare: float = 0.045 + curve * 0.16
	_box(0.0, 0.50, -0.47, 0.56, 0.72, 0.06, WOOD)
	_box(0.0, 0.50, -0.432, 0.44, 0.60, 0.032, BRASS)
	_box(0.0, 0.85, -0.448, 0.36, 0.10, 0.068, BRASS)
	_box(0.0, 0.15, -0.448, 0.34, 0.10, 0.068, BRASS)
	_rod(Vector3(0.0, 0.38, -0.42), Vector3(0.0, 0.38, cz), 0.032, BRASS, 0.028, 8)
	_drum(0.28, 0.46, 0.068, 10, BRASS)
	_rod(Vector3(0.0, 0.37, cz), Vector3(0.0, 0.46, cz), 0.058, BRASS, 0.20, 14)
	_rod(Vector3(0.0, 0.455, cz), Vector3(0.0, 0.72, cz), 0.112, LIGHT, 0.105, 14)
	_rod(Vector3(0.0, 0.715, cz), Vector3(0.0, 0.805, cz), 0.228, TILE, 0.095, 14)
	_rod(Vector3(0.0, 0.79, cz), Vector3(0.0, 0.895, cz), 0.068, BRASS, 0.022, 10)
	_rod(Vector3(0.0, 0.24, cz), Vector3(0.0, 0.375, cz), 0.02, BRASS, 0.048, 8)
	_cut()
	for k: int in range(2):
		_box(0.0, 0.50 + float(k * 2 - 1) * 0.285, -0.412, 0.48, 0.038, 0.024, IRON)
		_box(float(k * 2 - 1) * 0.22, 0.50, -0.412, 0.038, 0.60, 0.024, IRON)
	_drum(0.33, 0.41, 0.082, 10, IRON)
	_rod(Vector3(0.0, 0.295, 0.0), Vector3(0.0, 0.27 - curve * 0.11, 0.0), 0.018, IRON, 0.016, 6)
	for s: int in range(6):
		_rod(Vector3(0.0, lerpf(0.18, 0.37, float(s) / 6.0) - sin(float(s) * PI / 6.0) * (0.05 + curve * 0.14), lerpf(-0.42, cz, float(s) / 6.0)), Vector3(0.0, lerpf(0.18, 0.37, float(s + 1) / 6.0) - sin(float(s + 1) * PI / 6.0) * (0.05 + curve * 0.14), lerpf(-0.42, cz, float(s + 1) / 6.0)), 0.02, IRON, 0.02, 6)
		_rod(Vector3(0.0, lerpf(0.72, 0.82, float(s) / 6.0) + sin(float(s) * PI / 6.0) * (0.08 + curve * 0.12), lerpf(-0.42, cz, float(s) / 6.0)), Vector3(0.0, lerpf(0.72, 0.82, float(s + 1) / 6.0) + sin(float(s + 1) * PI / 6.0) * (0.08 + curve * 0.12), lerpf(-0.42, cz, float(s + 1) / 6.0)), 0.018, IRON, 0.018, 6)
	for i: int in range(ribs):
		var d0: Vector3 = Vector3(cos(float(i) * TAU / float(ribs)), 0.0, sin(float(i) * TAU / float(ribs)))
		var d1: Vector3 = Vector3(cos(float(i + 1) * TAU / float(ribs)), 0.0, sin(float(i + 1) * TAU / float(ribs)))
		_rod(Vector3(0.0, 0.455, cz) + d0 * 0.195, Vector3(0.0, 0.585, cz) + d0 * (0.211 + curve * 0.04), 0.013, BRASS, 0.013, 6)
		_rod(Vector3(0.0, 0.585, cz) + d0 * (0.211 + curve * 0.04), Vector3(0.0, 0.72, cz) + d0 * 0.21, 0.013, BRASS, 0.013, 6)
		_rod(Vector3(0.0, 0.72, cz) + d0 * 0.21, Vector3(0.0, 0.715 + curve * 0.08, cz) + d0 * (0.21 + flare), 0.012, BRASS, 0.008, 6)
		for r: int in range(rows):
			var v: float = float(r + 1) / float(rows + 1)
			_rod(Vector3(0.0, lerpf(0.465, 0.71, v), cz) + d0 * (0.198 + sin(v * PI) * (0.016 + curve * 0.04)), Vector3(0.0, lerpf(0.465, 0.71, v), cz) + d1 * (0.198 + sin(v * PI) * (0.016 + curve * 0.04)), 0.01, BRASS, 0.01, 6)
	_cut()
	_rod(Vector3(0.0, 0.885, cz), Vector3(0.0, 0.945, cz), 0.022, JADE, 0.036, 10)
	_rod(Vector3(0.0, 0.94, cz), Vector3(0.0, 0.99, cz), 0.028, BRASS, 0.005, 8)
	_rod(Vector3(0.0, 0.12, cz), Vector3(0.0, 0.245, cz), 0.048, RED, 0.02, 10)
	_box(0.0, 0.92, -0.455, 0.20, 0.06, 0.055, RED)
	for r: int in range(rows):
		_box(0.0, lerpf(0.28, 0.72, float(r + 1) / float(rows + 1)), -0.410, 0.36, 0.032, 0.016, tint if r % 2 == 0 else RED)
	for i: int in range(ribs):
		var a0: float = float(i) * TAU / float(ribs)
		var p0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var p1: Vector3 = Vector3(cos(float(i + 1) * TAU / float(ribs)), 0.0, sin(float(i + 1) * TAU / float(ribs)))
		_quad(Vector3(0.0, 0.655, cz) + p1 * 0.195, Vector3(0.0, 0.655, cz) + p0 * 0.195, Vector3(0.0, 0.715, cz) + p0 * 0.205, Vector3(0.0, 0.715, cz) + p1 * 0.205, JADE if i % 2 == 0 else CREAM)
		_quad(Vector3(0.0, 0.46, cz) + p1 * 0.188, Vector3(0.0, 0.46, cz) + p0 * 0.188, Vector3(0.0, 0.51, cz) + p0 * 0.194, Vector3(0.0, 0.51, cz) + p1 * 0.194, CREAM if i % 2 == 0 else tint)
		_leaf(Vector3(0.0, 0.445, cz) + p0 * 0.195, Vector3(0.0, 0.39, cz) + p0 * (0.215 + curve * 0.06), Vector3(-sin(a0), 0.0, cos(a0)) * 0.028, BRASS)
		_leaf(Vector3(0.0, 0.715 + curve * 0.08, cz) + p0 * (0.21 + flare), Vector3(0.0, 0.67, cz) + p0 * (0.21 + flare), Vector3(-sin(a0), 0.0, cos(a0)) * 0.024, RED)

func _make_bamboo_shade() -> void:
	var n: int = bays * 2 + 4
	var rings: int = rows + 3
	var bulge: float = 0.13 + curve * 0.22
	var rs: float = 0.275 - 0.135 / float(rings) + bulge * sin(PI / float(rings)) * (1.08 - 0.16 / float(rings))
	_drum(0.58, 0.70, 0.056, 10, LIGHT)
	_drum(0.465, 0.59, 0.084, 10, LIGHT)
	for j: int in range(1, rings):
		var r0: float = 0.275 - 0.135 * (float(j) / float(rings)) + bulge * sin(PI * float(j) / float(rings)) * (1.08 - 0.16 * float(j) / float(rings))
		var r1: float = 0.275 - 0.135 * (float(j + 1) / float(rings)) + bulge * sin(PI * float(j + 1) / float(rings)) * (1.08 - 0.16 * float(j + 1) / float(rings))
		for i: int in range(n):
			var a0: float = TAU * float(i) / float(n)
			var a1: float = TAU * float(i + 1) / float(n)
			_quad(Vector3(sin(a0) * (r0 + (0.012 if (i + j) % 2 == 0 else -0.004)), 0.25 + 0.55 * float(j) / float(rings) - 0.015, cos(a0) * (r0 + (0.012 if (i + j) % 2 == 0 else -0.004))), Vector3(sin(a1) * (r0 + (0.012 if (i + 1 + j) % 2 == 0 else -0.004)), 0.25 + 0.55 * float(j) / float(rings) - 0.015, cos(a1) * (r0 + (0.012 if (i + 1 + j) % 2 == 0 else -0.004))), Vector3(sin(a1) * (r0 + (0.012 if (i + 1 + j) % 2 == 0 else -0.004)), 0.25 + 0.55 * float(j) / float(rings) + 0.015, cos(a1) * (r0 + (0.012 if (i + 1 + j) % 2 == 0 else -0.004))), Vector3(sin(a0) * (r0 + (0.012 if (i + j) % 2 == 0 else -0.004)), 0.25 + 0.55 * float(j) / float(rings) + 0.015, cos(a0) * (r0 + (0.012 if (i + j) % 2 == 0 else -0.004))), tint if j % 2 == 0 else WOOD)
			_quad(Vector3(sin(a0) * (r0 + (0.006 if (i + j) % 2 == 0 else -0.01)), 0.25 + 0.55 * float(j) / float(rings) - 0.015, cos(a0) * (r0 + (0.006 if (i + j) % 2 == 0 else -0.01))), Vector3(sin(a0) * (r0 + (0.006 if (i + j) % 2 == 0 else -0.01)), 0.25 + 0.55 * float(j) / float(rings) + 0.015, cos(a0) * (r0 + (0.006 if (i + j) % 2 == 0 else -0.01))), Vector3(sin(a1) * (r0 + (0.006 if (i + 1 + j) % 2 == 0 else -0.01)), 0.25 + 0.55 * float(j) / float(rings) + 0.015, cos(a1) * (r0 + (0.006 if (i + 1 + j) % 2 == 0 else -0.01))), Vector3(sin(a1) * (r0 + (0.006 if (i + 1 + j) % 2 == 0 else -0.01)), 0.25 + 0.55 * float(j) / float(rings) - 0.015, cos(a1) * (r0 + (0.006 if (i + 1 + j) % 2 == 0 else -0.01))), tint if j % 2 == 0 else WOOD)
			if j < rings - 1:
				_quad(Vector3(sin(a0) * (r0 - 0.017), 0.25 + 0.55 * float(j) / float(rings), cos(a0) * (r0 - 0.017)), Vector3(sin(a1) * (r0 - 0.017), 0.25 + 0.55 * float(j) / float(rings), cos(a1) * (r0 - 0.017)), Vector3(sin(a1) * (r1 - 0.017), 0.25 + 0.55 * float(j + 1) / float(rings), cos(a1) * (r1 - 0.017)), Vector3(sin(a0) * (r1 - 0.017), 0.25 + 0.55 * float(j + 1) / float(rings), cos(a0) * (r1 - 0.017)), CREAM)
				_quad(Vector3(sin(a0) * (r0 - 0.025), 0.25 + 0.55 * float(j) / float(rings), cos(a0) * (r0 - 0.025)), Vector3(sin(a0) * (r1 - 0.025), 0.25 + 0.55 * float(j + 1) / float(rings), cos(a0) * (r1 - 0.025)), Vector3(sin(a1) * (r1 - 0.025), 0.25 + 0.55 * float(j + 1) / float(rings), cos(a1) * (r1 - 0.025)), Vector3(sin(a1) * (r0 - 0.025), 0.25 + 0.55 * float(j) / float(rings), cos(a1) * (r0 - 0.025)), CREAM)
	_cut()
	_drum(0.955, 1.0, 0.11, 12, TILE)
	_drum(0.922, 0.96, 0.072, 12, BRASS)
	_drum(0.822, 0.93, 0.017, 8, IRON)
	_drum(0.79, 0.832, 0.156, 16, BRASS)
	_drum(0.695, 0.798, 0.052, 10, IRON)
	for i: int in range(n):
		var a0: float = TAU * float(i) / float(n)
		var a1: float = TAU * float(i + 1) / float(n)
		_rod(Vector3(sin(a0) * 0.275, 0.25, cos(a0) * 0.275), Vector3(sin(a1) * 0.275, 0.25, cos(a1) * 0.275), 0.012, BRASS, -1, 4)
		if i % maxi(1, int(float(n) / 3.0)) == 0:
			_rod(Vector3(sin(a0) * 0.275, 0.25, cos(a0) * 0.275), Vector3(0.0, 0.175, 0.0), 0.004, BRASS, -1, 4)
		for j: int in range(rings):
			var r0: float = 0.275 - 0.135 * (float(j) / float(rings)) + bulge * sin(PI * float(j) / float(rings)) * (1.08 - 0.16 * float(j) / float(rings))
			var r1: float = 0.275 - 0.135 * (float(j + 1) / float(rings)) + bulge * sin(PI * float(j + 1) / float(rings)) * (1.08 - 0.16 * float(j + 1) / float(rings))
			_rod(Vector3(sin(a0) * r0, 0.25 + 0.55 * float(j) / float(rings), cos(a0) * r0), Vector3(sin(a0) * r1, 0.25 + 0.55 * float(j + 1) / float(rings), cos(a0) * r1), 0.01, WOOD, 0.009, 4)
			if j == int(float(rings) * 0.5):
				_rod(Vector3(sin(a0) * ((r0 + r1) * 0.5 + 0.004), 0.25 + 0.55 * (float(j) + 0.5) / float(rings), cos(a0) * ((r0 + r1) * 0.5 + 0.004)), Vector3(sin(a1) * ((r0 + r1) * 0.5 + 0.004), 0.25 + 0.55 * (float(j) + 0.5) / float(rings), cos(a1) * ((r0 + r1) * 0.5 + 0.004)), 0.01, IRON, -1, 4)
	_cut()
	_drum(0.155, 0.195, 0.036, 10, JADE)
	_drum(0.105, 0.16, 0.011, 6, RED)
	_drum(0.085, 0.112, 0.03, 8, BRASS)
	for i: int in range(n):
		var a0: float = TAU * float(i) / float(n)
		var a1: float = TAU * float(i + 1) / float(n)
		_rod(Vector3(sin(a0) * 0.275, 0.232, cos(a0) * 0.275), Vector3(sin(a0) * 0.275, 0.272, cos(a0) * 0.275), 0.014, BRASS, 0.012, 5)
		_leaf(Vector3(sin(a0) * 0.275, 0.24, cos(a0) * 0.275), Vector3(sin(a0) * 0.302, 0.185, cos(a0) * 0.302), Vector3(cos(a0) * 0.034, 0.0, -sin(a0) * 0.034), RED)
		_quad(Vector3(sin(a0) * 0.28, 0.25, cos(a0) * 0.28), Vector3(sin(a0) * 0.28, 0.264, cos(a0) * 0.28), Vector3(sin(a1) * (rs + 0.005), 0.25 + 0.55 / float(rings) + 0.007, cos(a1) * (rs + 0.005)), Vector3(sin(a1) * (rs + 0.005), 0.25 + 0.55 / float(rings) - 0.007, cos(a1) * (rs + 0.005)), WOOD)
		_quad(Vector3(sin(a1) * 0.27, 0.25, cos(a1) * 0.27), Vector3(sin(a1) * 0.27, 0.264, cos(a1) * 0.27), Vector3(sin(a0) * (rs - 0.005), 0.25 + 0.55 / float(rings) + 0.007, cos(a0) * (rs - 0.005)), Vector3(sin(a0) * (rs - 0.005), 0.25 + 0.55 / float(rings) - 0.007, cos(a0) * (rs - 0.005)), WOOD)
		if i < 8:
			_rod(Vector3(0.0, 0.092, 0.0), Vector3(sin(TAU * float(i) / float(mini(n, 8))) * 0.036, 0.012, cos(TAU * float(i) / float(mini(n, 8))) * 0.036), 0.013, RED, 0.011, 4)

func _make_rain_awning() -> void:
	var nb: int = maxi(1, bays)
	var nr: int = maxi(1, rows)
	var cv: float = clampf(curve, 0.0, 0.38)
	var sc: int = nb * 2
	var wd: Color = WOOD.darkened(0.32)
	_box(0.0, 0.905, -0.468, 0.996, 0.09, 0.064, TILE.darkened(0.24))
	for r in range(nr):
		var t0: float = float(r) / float(nr)
		var t1: float = minf(1.0, float(r + 1) / float(nr) + 0.035)
		var k0: float = 0.44 + 0.41 * (1.0 - t0) - cv * 0.82 * t0 * (1.0 - t0)
		var k1: float = 0.44 + 0.41 * (1.0 - t1) - cv * 0.82 * t1 * (1.0 - t1)
		for c in range(sc):
			var x0: float = -0.49 + float(c) * (0.98 / float(sc)) + 0.002
			var x1: float = x0 + (0.98 / float(sc)) - 0.004
			_quad(Vector3(x0, k0 + 0.68 * cv * t0 * x0 * x0 + 0.014, -0.46 + 0.91 * t0), Vector3(x1, k0 + 0.68 * cv * t0 * x1 * x1 + 0.014, -0.46 + 0.91 * t0), Vector3(x1, k1 + 0.68 * cv * t1 * x1 * x1 + 0.044, -0.46 + 0.91 * t1), Vector3(x0, k1 + 0.68 * cv * t1 * x0 * x0 + 0.044, -0.46 + 0.91 * t1), WOOD.lerp(TILE, 0.32).darkened(0.14 + 0.08 * float((r + c) % 2)))
			_quad(Vector3(x0, k1 + 0.68 * cv * t1 * x0 * x0 + 0.044, -0.46 + 0.91 * t1), Vector3(x1, k1 + 0.68 * cv * t1 * x1 * x1 + 0.044, -0.46 + 0.91 * t1), Vector3(x1, k1 + 0.68 * cv * t1 * x1 * x1 + 0.02, -0.46 + 0.91 * t1), Vector3(x0, k1 + 0.68 * cv * t1 * x0 * x0 + 0.02, -0.46 + 0.91 * t1), wd)
			_quad(Vector3(x0, k1 + 0.68 * cv * t1 * x0 * x0 + 0.02, -0.46 + 0.91 * t1), Vector3(x0, k0 + 0.68 * cv * t0 * x0 * x0 + 0.002, -0.46 + 0.91 * t0), Vector3(x1, k0 + 0.68 * cv * t0 * x1 * x1 + 0.002, -0.46 + 0.91 * t0), Vector3(x1, k1 + 0.68 * cv * t1 * x1 * x1 + 0.02, -0.46 + 0.91 * t1), wd)
			_rod(Vector3(0.5 * (x0 + x1), 0.5 * (k0 + 0.68 * cv * t0 * x0 * x0 + k0 + 0.68 * cv * t0 * x1 * x1) + 0.026, -0.46 + 0.91 * t0), Vector3(0.5 * (x0 + x1), 0.5 * (k1 + 0.68 * cv * t1 * x0 * x0 + k1 + 0.68 * cv * t1 * x1 * x1) + 0.052, -0.46 + 0.91 * t1), 0.009, TILE.darkened(0.18), 0.0085, 6)
			if r == nr - 1:
				_quad(Vector3(x0 - 0.002, k1 + 0.68 * cv * t1 * x0 * x0 + 0.02, 0.448), Vector3(x1 + 0.002, k1 + 0.68 * cv * t1 * x1 * x1 + 0.02, 0.448), Vector3(x1 + 0.002, k1 + 0.68 * cv * t1 * x1 * x1 - 0.055, 0.448), Vector3(x0 - 0.002, k1 + 0.68 * cv * t1 * x0 * x0 - 0.055, 0.448), tint.lerp(wd, 0.45))
				_quad(Vector3(x0 - 0.002, k1 + 0.68 * cv * t1 * x0 * x0 - 0.055, 0.448), Vector3(x0 - 0.002, k1 + 0.68 * cv * t1 * x0 * x0 - 0.055, 0.422), Vector3(x1 + 0.002, k1 + 0.68 * cv * t1 * x1 * x1 - 0.055, 0.422), Vector3(x1 + 0.002, k1 + 0.68 * cv * t1 * x1 * x1 - 0.055, 0.448), wd)
		_quad(Vector3(-0.492, k1 + 0.163 * cv * t1 + 0.044, -0.46 + 0.91 * t1), Vector3(-0.492, k0 + 0.163 * cv * t0 + 0.036, -0.46 + 0.91 * t0), Vector3(-0.492, k0 + 0.163 * cv * t0 - 0.068, -0.46 + 0.91 * t0), Vector3(-0.492, k1 + 0.163 * cv * t1 - 0.068, -0.46 + 0.91 * t1), wd)
		_quad(Vector3(0.492, k0 + 0.163 * cv * t0 + 0.036, -0.46 + 0.91 * t0), Vector3(0.492, k1 + 0.163 * cv * t1 + 0.044, -0.46 + 0.91 * t1), Vector3(0.492, k1 + 0.163 * cv * t1 - 0.068, -0.46 + 0.91 * t1), Vector3(0.492, k0 + 0.163 * cv * t0 - 0.068, -0.46 + 0.91 * t0), wd)
	_cut()
	_box(0.0, 0.785, -0.47, 0.986, 0.095, 0.06, wd)
	for i in range(nb + 1):
		var tx: float = -0.465 + float(i) * (0.93 / float(nb))
		var ym: float = 0.620 - 0.202 * cv + 0.299 * cv * tx * tx
		var ye: float = 0.468 - 0.131 * cv + 0.544 * cv * tx * tx
		_box(tx, 0.145, -0.468, 0.034, 0.13, 0.062, wd)
		_box(tx, 0.455, -0.472, 0.028, 0.1, 0.054, wd)
		_box(tx, ye + 0.002, 0.268, 0.032, 0.088, 0.065, WOOD.darkened(0.2))
		_rod(Vector3(tx, 0.145, -0.448), Vector3(tx, ye - 0.026, 0.268), 0.022, WOOD.darkened(0.12), 0.016, 8)
		_rod(Vector3(tx, 0.455, -0.454), Vector3(tx, ym - 0.008, -0.06), 0.015, WOOD.darkened(0.16), 0.012, 6)
		_rod(Vector3(tx, 0.79, -0.455), Vector3(tx, ym + 0.026, -0.06), 0.018, wd, 0.016, 6)
		_rod(Vector3(tx, ym + 0.026, -0.06), Vector3(tx, 0.404 + 0.68 * cv * tx * tx, 0.465), 0.016, wd, 0.014, 6)
		if i < nb:
			_rod(Vector3(tx, ym, -0.06), Vector3(tx + 0.93 / float(nb), 0.620 - 0.202 * cv + 0.299 * cv * pow(tx + 0.93 / float(nb), 2.0), -0.06), 0.016, wd, 0.016, 6)
			_rod(Vector3(tx, ye, 0.268), Vector3(tx + 0.93 / float(nb), 0.468 - 0.131 * cv + 0.544 * cv * pow(tx + 0.93 / float(nb), 2.0), 0.268), 0.018, wd, 0.018, 6)
	_cut()
	for i in range(nb + 1):
		var ox: float = -0.465 + float(i) * (0.93 / float(nb))
		var oy: float = 0.468 - 0.131 * cv + 0.544 * cv * ox * ox
		_rod(Vector3(ox, 0.145, -0.448).lerp(Vector3(ox, oy - 0.026, 0.268), 0.12), Vector3(ox, 0.145, -0.448).lerp(Vector3(ox, oy - 0.026, 0.268), 0.19), 0.025, IRON, 0.025, 6)
		_rod(Vector3(ox, 0.145, -0.448).lerp(Vector3(ox, oy - 0.026, 0.268), 0.82), Vector3(ox, 0.145, -0.448).lerp(Vector3(ox, oy - 0.026, 0.268), 0.89), 0.02, BRASS.darkened(0.08), 0.02, 6)
		_rod(Vector3(ox, 0.404 + 0.68 * cv * ox * ox, 0.452), Vector3(ox, 0.404 + 0.68 * cv * ox * ox, 0.486), 0.019, BRASS, 0.016, 6)
		_box(ox, 0.956, -0.468, 0.024, 0.028, 0.032, BRASS)
		_box(ox, oy - 0.056, 0.258, 0.018, 0.056, 0.09, RED.darkened(0.28))
		_leaf(Vector3(ox, 0.386 + 0.68 * cv * ox * ox, 0.454), Vector3(ox, 0.33 + 0.68 * cv * ox * ox, 0.454), Vector3(0.018, 0.0, 0.0), RED.darkened(0.2))

func _make_door_pull() -> void:
	var plate: Color = WOOD.lerp(IRON, 0.62)
	var trim: Color = BRASS.lerp(tint, 0.22)
	var stud: Color = BRASS.lightened(0.18)
	var accent: Color = RED.lerp(WOOD, 0.28)
	var well: Color = IRON.darkened(0.28)
	var ze: float = 0.08 + curve * 0.22
	var bow: float = 0.13 + curve * 0.34
	_box(0.0, 0.50, -0.44, 0.76, 0.68, 0.09, well)
	for s: int in [-1, 1]:
		_box(s * 0.335, 0.50, -0.15, 0.13, 0.52, 0.50, plate)
		_box(s * 0.425, 0.50, -0.12, 0.09, 0.30, 0.40, trim)
	for v: int in [-1, 1]:
		_box(0.0, 0.50 + v * 0.335, -0.14, 0.84, 0.15, 0.53, plate)
		_box(0.0, 0.50 + v * 0.432, -0.09, 0.58, 0.072, 0.47, plate)
		_box(0.0, 0.50 + v * 0.474, -0.08, 0.32, 0.044, 0.42, trim)
	_quad(Vector3(-0.21, 0.27, -0.395), Vector3(-0.21, 0.73, -0.395), Vector3(-0.268, 0.758, 0.098), Vector3(-0.268, 0.242, 0.098), well.lightened(0.08))
	_quad(Vector3(0.21, 0.27, -0.395), Vector3(0.268, 0.242, 0.098), Vector3(0.268, 0.758, 0.098), Vector3(0.21, 0.73, -0.395), well.lightened(0.08))
	_quad(Vector3(-0.21, 0.27, -0.395), Vector3(-0.268, 0.242, 0.098), Vector3(0.268, 0.242, 0.098), Vector3(0.21, 0.27, -0.395), well.lightened(0.14))
	_quad(Vector3(-0.21, 0.73, -0.395), Vector3(0.21, 0.73, -0.395), Vector3(0.268, 0.758, 0.098), Vector3(-0.268, 0.758, 0.098), well.darkened(0.12))
	_cut()
	for s: int in [-1, 1]:
		_box(s * 0.292, 0.50, 0.132, 0.044, 0.532, 0.068, trim)
		_box(s * 0.398, 0.50, 0.095, 0.032, 0.50, 0.07, IRON.lightened(0.08))
	for v: int in [-1, 1]:
		_box(0.0, 0.50 + v * 0.262, 0.148, 0.64, 0.044, 0.066, trim)
		_box(0.0, 0.50 + v * 0.382, 0.142, 0.80, 0.032, 0.044, trim)
		_box(0.0, 0.50 + v * 0.202, -0.362, 0.22, 0.068, 0.076, trim)
		_rod(Vector3(0.0, 0.50 + v * 0.202, -0.34), Vector3(0.0, 0.50 + v * 0.202, ze), 0.044, trim, 0.034, 10)
		_rod(Vector3(-0.075, 0.50 + v * 0.202, ze), Vector3(0.075, 0.50 + v * 0.202, ze), 0.046, stud, 0.046, 10)
	for i: int in range(6):
		_rod(Vector3(0.0, 0.298 + i / 6.0 * 0.404, ze + sin(PI * i / 6.0) * bow), Vector3(0.0, 0.298 + (i + 1) / 6.0 * 0.404, ze + sin(PI * (i + 1) / 6.0) * bow), 0.036 + 0.012 * sin(PI * i / 6.0), stud, 0.036 + 0.012 * sin(PI * (i + 1) / 6.0), 12)
	for i: int in range(maxi(1, rows)):
		_box(0.0, 0.35 + (i + 0.5) / float(maxi(1, rows)) * 0.30, -0.386, 0.38, 0.016, 0.028, well.lightened(0.22))
	_cut()
	for v: int in [-1, 1]:
		for i: int in range(maxi(2, bays)):
			_rod(Vector3(-0.33 + 0.66 * i / float(maxi(1, bays - 1)), 0.50 + v * 0.332, 0.122), Vector3(-0.33 + 0.66 * i / float(maxi(1, bays - 1)), 0.50 + v * 0.332, 0.172), 0.024, stud, 0.011, 10)
		_box(0.0, 0.50 + v * 0.432, 0.148, 0.42, 0.028, 0.024, accent)
		_rod(Vector3(0.0, 0.50 + v * 0.432, 0.146), Vector3(0.0, 0.50 + v * 0.432, 0.194), 0.042, JADE.lerp(CREAM, 0.14) if v > 0 else CREAM, 0.028, 12)
		for s: int in [-1, 1]:
			_box(s * 0.352, 0.50 + v * 0.256, 0.132, 0.068, 0.052, 0.04, accent)
			_leaf(Vector3(s * 0.14, 0.50 + v * 0.466, 0.136), Vector3(s * 0.27, 0.50 + v * 0.448, 0.148), Vector3(0.0, v * 0.024, 0.018), stud)
	for s: int in [-1, 1]:
		_box(s * 0.422, 0.50, 0.085, 0.036, 0.22, 0.022, TILE)
		_rod(Vector3(s * 0.454, 0.37, 0.082), Vector3(s * 0.454, 0.63, 0.082), 0.018, stud, 0.018, 8)
		for i: int in range(maxi(1, rows)):
			_rod(Vector3(s * 0.352, 0.50 if rows <= 1 else 0.32 + 0.36 * i / float(maxi(1, rows - 1)), 0.098), Vector3(s * 0.352, 0.50 if rows <= 1 else 0.32 + 0.36 * i / float(maxi(1, rows - 1)), 0.146), 0.022, stud, 0.010, 10)
	for k: int in [-1, 0, 1]:
		_rod(Vector3(0.0, 0.489 + k * 0.097, ze + sin(PI * (0.5 + k * 0.24)) * bow), Vector3(0.0, 0.511 + k * 0.097, ze + sin(PI * (0.5 + k * 0.24)) * bow), 0.056, trim if k == 0 else accent, 0.056, 12)
