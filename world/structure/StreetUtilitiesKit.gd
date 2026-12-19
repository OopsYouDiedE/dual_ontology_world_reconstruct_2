@tool
extends "res://world/structure/StreetWorkshop.gd"

func _construct(kind: String) -> void:
	match kind:
		"WellHouse": _make_well_house()
		"WaterWheel": _make_water_wheel()
		"Cistern": _make_cistern()
		"Sluice": _make_sluice()
		"Chimney": _make_chimney()
		"Cookstove": _make_cookstove()
		"Lookout": _make_lookout()
		"BambooBlind": _make_bamboo_blind()
		_: push_error("Unknown member: " + kind)

func _make_well_house() -> void:
	var ws: int = clampi(bays * 2 + 12, 16, 28)
	var lift: float = 0.032 + curve * 0.24
	var st: Color = CREAM.lerp(tint, 0.25)
	_box(0.0, 0.02, 0.0, 0.88, 0.04, 0.84, st.darkened(0.24))
	_drum(0.038, 0.062, 0.315, ws, st.darkened(0.12))
	_drum(0.063, 0.078, 0.16, ws, JADE.darkened(0.66))
	_box(0.0, 0.882, 0.0, 0.35, 0.044, 0.052, TILE.darkened(0.18))
	for i: int in range(ws):
		var c0: Vector3 = Vector3(cos(TAU * float(i) / float(ws)), 0.0, sin(TAU * float(i) / float(ws)))
		var c1: Vector3 = Vector3(cos(TAU * float(i + 1) / float(ws)), 0.0, sin(TAU * float(i + 1) / float(ws)))
		_quad(c0 * (0.238 - 0.005 * float(i % 2)) + Vector3.UP * 0.062, c1 * (0.238 - 0.005 * float(i % 2)) + Vector3.UP * 0.062, c1 * (0.238 - 0.005 * float(i % 2)) + Vector3.UP * 0.234, c0 * (0.238 - 0.005 * float(i % 2)) + Vector3.UP * 0.234, st.darkened(0.1 * float(i % 2)))
		_quad(c1 * 0.162 + Vector3.UP * 0.062, c0 * 0.162 + Vector3.UP * 0.062, c0 * 0.162 + Vector3.UP * 0.258, c1 * 0.162 + Vector3.UP * 0.258, st.darkened(0.35))
		_quad(c0 * 0.256 + Vector3.UP * 0.234, c1 * 0.256 + Vector3.UP * 0.234, c1 * 0.256 + Vector3.UP * 0.258, c0 * 0.256 + Vector3.UP * 0.258, st.lightened(0.04))
		_quad(c0 * 0.256 + Vector3.UP * 0.258, c1 * 0.256 + Vector3.UP * 0.258, c1 * 0.162 + Vector3.UP * 0.258, c0 * 0.162 + Vector3.UP * 0.258, st.lightened(0.09))
	for s: int in [-1, 1]:
		_box(float(s) * 0.35, 0.618, 0.0, 0.048, 0.068, 0.69, WOOD.darkened(0.18))
		_box(0.0, 0.618, float(s) * 0.33, 0.68, 0.06, 0.048, WOOD.darkened(0.18))
		for t: int in [-1, 1]:
			_box(float(s) * 0.35, 0.068, float(t) * 0.33, 0.11, 0.056, 0.11, st.darkened(0.08))
			_rod(Vector3(float(s) * 0.35, 0.095, float(t) * 0.33), Vector3(float(s) * 0.35, 0.655, float(t) * 0.33), 0.032, WOOD.darkened(0.12), 0.027, 12)
		for vi: int in range(clampi(rows + 2, 3, 6)):
			for ui: int in range(clampi(bays + 2, 3, 7)):
				var p0: Vector3 = Vector3(float(s) * (-1.0 + 2.0 * float(ui) / float(clampi(bays + 2, 3, 7))) * lerpf(0.16, 0.485, float(vi) / float(clampi(rows + 2, 3, 6))), lerpf(0.865, 0.565, float(vi) / float(clampi(rows + 2, 3, 6))) - (0.022 + curve * 0.06) * sin(float(vi) / float(clampi(rows + 2, 3, 6)) * PI) + lift * pow(absf(-1.0 + 2.0 * float(ui) / float(clampi(bays + 2, 3, 7))), 2.2) * pow(float(vi) / float(clampi(rows + 2, 3, 6)), 1.8), float(s) * lerpf(0.012, 0.47, float(vi) / float(clampi(rows + 2, 3, 6))))
				var p1: Vector3 = Vector3(float(s) * (-1.0 + 2.0 * float(ui + 1) / float(clampi(bays + 2, 3, 7))) * lerpf(0.16, 0.485, float(vi) / float(clampi(rows + 2, 3, 6))), lerpf(0.865, 0.565, float(vi) / float(clampi(rows + 2, 3, 6))) - (0.022 + curve * 0.06) * sin(float(vi) / float(clampi(rows + 2, 3, 6)) * PI) + lift * pow(absf(-1.0 + 2.0 * float(ui + 1) / float(clampi(bays + 2, 3, 7))), 2.2) * pow(float(vi) / float(clampi(rows + 2, 3, 6)), 1.8), float(s) * lerpf(0.012, 0.47, float(vi) / float(clampi(rows + 2, 3, 6))))
				var p2: Vector3 = Vector3(float(s) * (-1.0 + 2.0 * float(ui + 1) / float(clampi(bays + 2, 3, 7))) * lerpf(0.16, 0.485, float(vi + 1) / float(clampi(rows + 2, 3, 6))), lerpf(0.865, 0.565, float(vi + 1) / float(clampi(rows + 2, 3, 6))) - (0.022 + curve * 0.06) * sin(float(vi + 1) / float(clampi(rows + 2, 3, 6)) * PI) + lift * pow(absf(-1.0 + 2.0 * float(ui + 1) / float(clampi(bays + 2, 3, 7))), 2.2) * pow(float(vi + 1) / float(clampi(rows + 2, 3, 6)), 1.8), float(s) * lerpf(0.012, 0.47, float(vi + 1) / float(clampi(rows + 2, 3, 6))))
				var p3: Vector3 = Vector3(float(s) * (-1.0 + 2.0 * float(ui) / float(clampi(bays + 2, 3, 7))) * lerpf(0.16, 0.485, float(vi + 1) / float(clampi(rows + 2, 3, 6))), lerpf(0.865, 0.565, float(vi + 1) / float(clampi(rows + 2, 3, 6))) - (0.022 + curve * 0.06) * sin(float(vi + 1) / float(clampi(rows + 2, 3, 6)) * PI) + lift * pow(absf(-1.0 + 2.0 * float(ui) / float(clampi(bays + 2, 3, 7))), 2.2) * pow(float(vi + 1) / float(clampi(rows + 2, 3, 6)), 1.8), float(s) * lerpf(0.012, 0.47, float(vi + 1) / float(clampi(rows + 2, 3, 6))))
				_quad(p0, p1, p2, p3, TILE.lerp(tint, 0.15).darkened(0.12 * float((ui + vi) % 2)))
				_quad(Vector3(float(s) * lerpf(0.16, 0.485, float(vi) / float(clampi(rows + 2, 3, 6))), p0.y, -p0.x * lerpf(0.012, 0.47, float(vi) / float(clampi(rows + 2, 3, 6))) / lerpf(0.16, 0.485, float(vi) / float(clampi(rows + 2, 3, 6)))), Vector3(float(s) * lerpf(0.16, 0.485, float(vi) / float(clampi(rows + 2, 3, 6))), p1.y, -p1.x * lerpf(0.012, 0.47, float(vi) / float(clampi(rows + 2, 3, 6))) / lerpf(0.16, 0.485, float(vi) / float(clampi(rows + 2, 3, 6)))), Vector3(float(s) * lerpf(0.16, 0.485, float(vi + 1) / float(clampi(rows + 2, 3, 6))), p2.y, -p2.x * lerpf(0.012, 0.47, float(vi + 1) / float(clampi(rows + 2, 3, 6))) / lerpf(0.16, 0.485, float(vi + 1) / float(clampi(rows + 2, 3, 6)))), Vector3(float(s) * lerpf(0.16, 0.485, float(vi + 1) / float(clampi(rows + 2, 3, 6))), p3.y, -p3.x * lerpf(0.012, 0.47, float(vi + 1) / float(clampi(rows + 2, 3, 6))) / lerpf(0.16, 0.485, float(vi + 1) / float(clampi(rows + 2, 3, 6)))), TILE.lerp(tint, 0.15).darkened(0.06 + 0.11 * float((ui + vi) % 2)))
	_cut()
	_rod(Vector3(-0.315, 0.445, 0.0), Vector3(0.355, 0.445, 0.0), 0.012, IRON, -1, 8)
	_rod(Vector3(-0.155, 0.445, 0.0), Vector3(0.155, 0.445, 0.0), 0.044, WOOD.darkened(0.14), -1, 16)
	_rod(Vector3(0.345, 0.445, 0.0), Vector3(0.345, 0.388, 0.1), 0.011, IRON, -1, 8)
	_rod(Vector3(0.345, 0.388, 0.1), Vector3(0.43, 0.388, 0.1), 0.017, WOOD.darkened(0.22), -1, 8)
	_drum(0.215, 0.305, 0.068, 16, WOOD.darkened(0.16))
	_rod(Vector3(0.0, 0.355, 0.0), Vector3(0.0, 0.412, 0.025), 0.008, CREAM.darkened(0.22), -1, 8)
	for s: int in [-1, 1]:
		_rod(Vector3(float(s) * 0.278, 0.06, 0.0), Vector3(float(s) * 0.278, 0.455, 0.0), 0.022, WOOD.darkened(0.2), 0.019, 12)
		_box(float(s) * 0.278, 0.45, 0.0, 0.056, 0.044, 0.068, IRON)
		_rod(Vector3(float(s) * 0.15, 0.445, 0.0), Vector3(float(s) * 0.168, 0.445, 0.0), 0.058, IRON, -1, 16)
		_rod(Vector3(float(s) * 0.062, 0.298, 0.0), Vector3(0.0, 0.358, 0.0), 0.006, IRON, -1, 6)
		_drum(0.262 + float(s) * 0.028, 0.274 + float(s) * 0.028, 0.071, 16, IRON)
	_cut()
	_box(0.0, 0.592, 0.348, 0.34, 0.088, 0.028, RED)
	_box(0.0, 0.922, 0.0, 0.046, 0.052, 0.046, BRASS)
	for s: int in [-1, 1]:
		_box(float(s) * 0.172, 0.918, 0.0, 0.046, 0.072, 0.06, JADE)
		_rod(Vector3(float(s) * 0.265, 0.598, 0.335), Vector3(float(s) * 0.265, 0.525, 0.395), 0.007, IRON, -1, 6)
		_box(float(s) * 0.265, 0.469, 0.395, 0.058, 0.076, 0.058, LIGHT)
		_rod(Vector3(float(s) * 0.265, 0.506, 0.395), Vector3(float(s) * 0.265, 0.530, 0.395), 0.042, BRASS, 0.012, 12)

func _make_water_wheel() -> void:
	var n: int = 10 + (bays - (bays % 2))
	var step: float = TAU / float(n)
	var c: Vector3 = Vector3(0.0, 0.52, 0.0)
	_box(0.0, 0.015, 0.0, 0.80, 0.03, 0.568, TILE)
	_rod(c - Vector3(0.0, 0.0, 0.45), c + Vector3(0.0, 0.0, 0.45), 0.038, WOOD, -1, 8)
	for s in [-1.0, 1.0]:
		_box(0.0, 0.035, s * 0.36, 0.88, 0.07, 0.15, TILE)
		_box(0.0, 0.47, s * 0.36, 0.16, 0.042, 0.11, WOOD)
		for x in [-0.32, 0.32]:
			_rod(Vector3(x, 0.068, s * 0.36), Vector3(x * 0.17, 0.468, s * 0.36), 0.019, WOOD, 0.015, 4)
	for i in range(n):
		var d0: Vector3 = Vector3(cos(float(i) * step), sin(float(i) * step), 0.0)
		var d1: Vector3 = Vector3(cos(float(i + 1) * step), sin(float(i + 1) * step), 0.0)
		var p0: Vector3 = c + d0 * 0.35
		var p1: Vector3 = c + d0 * 0.455 + Vector3(-d0.y, d0.x, 0.0) * (0.024 + curve * 0.135)
		var nm: Vector3 = (p1 - p0).cross(Vector3.BACK).normalized() * 0.005
		_quad(p0 + nm + Vector3(0.0, 0.0, 0.199), p1 + nm + Vector3(0.0, 0.0, 0.199), p1 + nm - Vector3(0.0, 0.0, 0.199), p0 + nm - Vector3(0.0, 0.0, 0.199), tint)
		_quad(p0 - nm - Vector3(0.0, 0.0, 0.199), p1 - nm - Vector3(0.0, 0.0, 0.199), p1 - nm + Vector3(0.0, 0.0, 0.199), p0 - nm + Vector3(0.0, 0.0, 0.199), tint)
		for s in [-1.0, 1.0]:
			_rod(c + d0 * 0.405 + Vector3(0.0, 0.0, s * 0.215), c + d1 * 0.405 + Vector3(0.0, 0.0, s * 0.215), 0.019, WOOD, -1, 4)
			_rod(c + d0 * 0.275 + Vector3(0.0, 0.0, s * 0.215), c + d1 * 0.275 + Vector3(0.0, 0.0, s * 0.215), 0.016, WOOD, -1, 4)
	_cut()
	for s in [-1.0, 1.0]:
		_rod(c + Vector3(0.0, 0.0, s * 0.215 - 0.025), c + Vector3(0.0, 0.0, s * 0.215 + 0.025), 0.095, IRON, -1, 8)
		_rod(Vector3(-0.22, 0.22, s * 0.36), Vector3(0.22, 0.22, s * 0.36), 0.015, WOOD, -1, 6)
		_box(0.0, 0.515, s * 0.36, 0.105, 0.062, 0.088, IRON)
	for i in range(n):
		var d0: Vector3 = Vector3(cos(float(i) * step), sin(float(i) * step), 0.0)
		var d1: Vector3 = Vector3(cos(float(i + 1) * step), sin(float(i + 1) * step), 0.0)
		for s in [-1.0, 1.0]:
			_rod(c + d0 * 0.072 + Vector3(0.0, 0.0, s * 0.215), c + d0 * 0.408 + Vector3(0.0, 0.0, s * 0.215), 0.011, WOOD, -1, 4)
			if i % 2 == 0:
				_rod(c + d0 * 0.275 + Vector3(0.0, 0.0, s * 0.215), c + d1 * 0.405 + Vector3(0.0, 0.0, s * 0.215), 0.009, WOOD, -1, 4)
			for k in range(1 + int(rows >= 4)):
				_quad(c + d0 * (0.18 + 0.045 * float(k) + 0.007 * s) + Vector3(0.0, 0.0, s * 0.228), c + d0 * (0.18 + 0.045 * float(k) - 0.007 * s) + Vector3(0.0, 0.0, s * 0.228), c + d1 * (0.18 + 0.045 * float(k) - 0.007 * s) + Vector3(0.0, 0.0, s * 0.228), c + d1 * (0.18 + 0.045 * float(k) + 0.007 * s) + Vector3(0.0, 0.0, s * 0.228), IRON)
		if i % 2 == 0:
			_rod(c + d0 * 0.405 - Vector3(0.0, 0.0, 0.237), c + d0 * 0.405 + Vector3(0.0, 0.0, 0.237), 0.008, IRON, -1, 4)
	_cut()
	for s in [-1.0, 1.0]:
		_rod(c + Vector3(0.0, 0.0, s * 0.238), c + Vector3(0.0, 0.0, s * 0.294), 0.058, RED, -1, 8)
		_rod(c + Vector3(0.0, 0.0, s * 0.440), c + Vector3(0.0, 0.0, s * 0.478), 0.054, BRASS, 0.022, 8)
		_rod(Vector3(0.0, 0.544, s * 0.36), Vector3(0.0, 0.576, s * 0.36), 0.013, BRASS, 0.018, 6)
		_quad(Vector3(-0.065 * s, 0.483, s * 0.417), Vector3(-0.065 * s, 0.457, s * 0.417), Vector3(0.065 * s, 0.457, s * 0.417), Vector3(0.065 * s, 0.483, s * 0.417), JADE)
		_rod(Vector3(s * 0.40, 0.068, 0.36), Vector3(s * 0.40, 0.215, 0.36), 0.011, IRON, -1, 4)
		_rod(Vector3(s * 0.40, 0.212, 0.36), Vector3(s * 0.40, 0.268, 0.36), 0.022, LIGHT, -1, 6)
		_rod(Vector3(s * 0.40, 0.266, 0.36), Vector3(s * 0.40, 0.296, 0.36), 0.034, RED, 0.008, 6)
	for k in range(8):
		_leaf(c + Vector3(cos(float(k) * 0.7854), sin(float(k) * 0.7854), 0.0) * 0.034 + Vector3(0.0, 0.0, 0.448), c + Vector3(cos(float(k) * 0.7854), sin(float(k) * 0.7854), 0.0) * 0.088 + Vector3(0.0, 0.0, 0.444), Vector3(-sin(float(k) * 0.7854), cos(float(k) * 0.7854), 0.0) * 0.016, BRASS)

func _make_cistern() -> void:
	var stone: Color = CREAM.lerp(tint, 0.25).darkened(0.18)
	var dark: Color = stone.darkened(0.32)
	var bamboo: Color = WOOD.lerp(JADE, 0.28).lightened(0.12)
	var stream: Color = LIGHT.lerp(JADE, 0.48)
	_box(0.0, 0.03, 0.0, 0.96, 0.06, 0.92, dark)
	_box(0.0, 0.10, 0.06, 0.88, 0.08, 0.56, dark)
	for s: int in range(-1, 2, 2):
		_box(0.0, 0.33, 0.06 + float(s) * 0.235, 0.86, 0.38, 0.09, stone)
		_box(float(s) * 0.405, 0.33, 0.06, 0.05, 0.38, 0.38, stone)
		_box(0.0, 0.545, 0.06 + float(s) * 0.235, 0.91, 0.05, 0.12, dark.lightened(0.24))
		_box(float(s) * 0.405, 0.545, 0.06, 0.08, 0.05, 0.35, dark.lightened(0.24))
		_rod(Vector3(float(s) * 0.44, 0.06, -0.34), Vector3(float(s) * 0.44, 0.83 - float(s) * 0.08, -0.34), 0.025, bamboo.darkened(0.1), 0.023, 10)
	_quad(Vector3(-0.378, 0.41, -0.128), Vector3(-0.378, 0.41, 0.248), Vector3(0.378, 0.41, 0.248), Vector3(0.378, 0.41, -0.128), JADE.darkened(0.26))
	_drum(0.14, 0.44, 0.062, 12, dark.lightened(0.14))
	for i: int in range(bays + 2):
		_rod(Vector3(lerpf(-0.45, 0.45, float(i) / float(bays + 2)), lerpf(0.88, 0.72, float(i) / float(bays + 2)) + curve * 0.16 * sin(float(i) / float(bays + 2) * PI), -0.34 + curve * 0.12 * sin(float(i) / float(bays + 2) * PI)), Vector3(lerpf(-0.45, 0.45, float(i + 1) / float(bays + 2)), lerpf(0.88, 0.72, float(i + 1) / float(bays + 2)) + curve * 0.16 * sin(float(i + 1) / float(bays + 2) * PI), -0.34 + curve * 0.12 * sin(float(i + 1) / float(bays + 2) * PI)), 0.032, bamboo, 0.030, 10)
	_rod(Vector3(0.0, 0.785 + curve * 0.16, -0.34 + curve * 0.12), Vector3(0.0, 0.64, 0.0), 0.025, bamboo.lightened(0.06), 0.019, 10)
	_rod(Vector3(0.0, 0.635, 0.0), Vector3(0.0, 0.435, 0.0), 0.009, stream, 0.018, 8)
	_cut()
	for i: int in range(bays + 1):
		var px: float = lerpf(-0.42, 0.42, float(i) / float(bays))
		_box(px, 0.29, 0.352, 0.042, 0.46, 0.028, dark.lightened(0.08))
		_rod(Vector3(px, 0.06, -0.43), Vector3(px, lerpf(0.88, 0.72, float(i) / float(bays)) + curve * 0.16 * sin(float(i) / float(bays) * PI) - 0.02, -0.34 + curve * 0.12 * sin(float(i) / float(bays) * PI)), 0.015, WOOD, 0.012, 8)
		_rod(Vector3(px, 0.06, -0.25), Vector3(px, lerpf(0.88, 0.72, float(i) / float(bays)) + curve * 0.16 * sin(float(i) / float(bays) * PI) - 0.02, -0.34 + curve * 0.12 * sin(float(i) / float(bays) * PI)), 0.015, WOOD, 0.012, 8)
	for r: int in range(rows):
		var ry: float = 0.16 + (float(r) + 0.5) / float(rows) * 0.30
		for s: int in range(-1, 2, 2):
			_rod(Vector3(-0.448, ry, 0.073 + float(s) * 0.301), Vector3(0.448, ry, 0.073 + float(s) * 0.301), 0.008, IRON, -1, 8)
			_rod(Vector3(float(s) * 0.44, ry, -0.228), Vector3(float(s) * 0.44, ry, 0.374), 0.008, IRON, -1, 8)
	_rod(Vector3(-0.43, 0.34, -0.34), Vector3(0.43, 0.34, -0.34), 0.014, WOOD.darkened(0.15), -1, 8)
	_box(0.0, 0.775 + curve * 0.16, -0.34 + curve * 0.12, 0.08, 0.07, 0.09, WOOD.darkened(0.1))
	_box(0.0, 0.045, 0.405, 0.24, 0.09, 0.11, dark.lightened(0.1))
	_cut()
	for i: int in range(bays):
		_rod(Vector3(lerpf(-0.45, 0.45, (float(i) + 0.5) / float(bays)) - 0.008, lerpf(0.88, 0.72, (float(i) + 0.5) / float(bays)) + curve * 0.16 * sin((float(i) + 0.5) / float(bays) * PI), -0.34 + curve * 0.12 * sin((float(i) + 0.5) / float(bays) * PI)), Vector3(lerpf(-0.45, 0.45, (float(i) + 0.5) / float(bays)) + 0.008, lerpf(0.88, 0.72, (float(i) + 0.5) / float(bays)) + curve * 0.16 * sin((float(i) + 0.5) / float(bays) * PI), -0.34 + curve * 0.12 * sin((float(i) + 0.5) / float(bays) * PI)), 0.038, WOOD.darkened(0.22), -1, 10)
		_quad(Vector3(lerpf(-0.42, 0.42, (float(i) + 0.5) / float(bays)), 0.36 + minf(0.036, 0.19 / float(bays)), 0.348), Vector3(lerpf(-0.42, 0.42, (float(i) + 0.5) / float(bays)) - minf(0.045, 0.19 / float(bays)), 0.36, 0.348), Vector3(lerpf(-0.42, 0.42, (float(i) + 0.5) / float(bays)), 0.36 - minf(0.036, 0.19 / float(bays)), 0.348), Vector3(lerpf(-0.42, 0.42, (float(i) + 0.5) / float(bays)) + minf(0.045, 0.19 / float(bays)), 0.36, 0.348), TILE if i % 2 == 0 else RED.lerp(BRASS, 0.35))
	for k: int in range(8):
		_rod(Vector3(cos(float(k) * TAU / 8.0) * 0.11, 0.413, sin(float(k) * TAU / 8.0) * 0.11), Vector3(cos(float(k + 1) * TAU / 8.0) * 0.11, 0.413, sin(float(k + 1) * TAU / 8.0) * 0.11), 0.004, stream, -1, 6)
	for k: int in range(3):
		_leaf(Vector3(-0.44, 0.91, -0.34), Vector3(-0.44 + cos(-0.5 + float(k) * 0.75) * 0.11, 0.95 + sin(-0.5 + float(k) * 0.75) * 0.03, -0.34 + sin(-0.5 + float(k) * 0.75) * 0.10), Vector3(0.0, 0.025, 0.0), JADE.lightened(0.15))
	_box(0.0, 0.22, 0.362, 0.09, 0.12, 0.056, BRASS)
	_rod(Vector3(0.0, 0.22, 0.382), Vector3(0.0, 0.19, 0.44), 0.017, BRASS.lightened(0.15), 0.012, 10)
	_rod(Vector3(0.0, 0.185, 0.435), Vector3(0.0, 0.09, 0.42), 0.004, stream, 0.007, 6)
	_box(0.305, 0.568, 0.0, 0.055, 0.042, 0.075, RED.darkened(0.18))
	_rod(Vector3(0.325, 0.568, 0.02), Vector3(0.45, 0.582, 0.21), 0.008, WOOD.lightened(0.18), 0.006, 8)
	_rod(Vector3(0.44, 0.74, -0.34), Vector3(0.44, 0.74, -0.26), 0.006, IRON, -1, 6)
	_box(0.44, 0.728, -0.26, 0.062, 0.016, 0.095, TILE.darkened(0.2))
	_box(0.44, 0.678, -0.26, 0.048, 0.088, 0.076, LIGHT.lerp(RED, 0.25))

func _make_sluice() -> void:
	var step: float = 0.84 / float(bays)
	var pw: float = clampf(step * 0.30, 0.026, 0.105)
	var arch: float = curve * 0.28
	_box(0.0, 0.02, 0.0, 0.94, 0.04, 0.40, CREAM.darkened(0.18))
	for i: int in range(bays + 1):
		var px: float = -0.42 + float(i) * step
		var py: float = 0.68 + (1.0 - px * px / 0.1764) * arch
		_box(px, 0.065, 0.0, pw + 0.036, 0.13, 0.56, CREAM.darkened(0.10))
		_box(px, (py + 0.19) * 0.5, 0.0, pw, py - 0.07, 0.42, CREAM)
		_box(px, py + 0.072, 0.0, minf(pw + 0.052, step * 0.90), 0.042, 0.44, CREAM.darkened(0.06))
		for s: float in [-1.0, 1.0]:
			_quad(Vector3(px - (pw * 0.5 + 0.018) * s, 0.0, 0.28 * s), Vector3(px, 0.0, 0.44 * s), Vector3(px, 0.125, 0.40 * s), Vector3(px - (pw * 0.5 + 0.018) * s, 0.125, 0.28 * s), CREAM.darkened(0.14))
			_quad(Vector3(px, 0.0, 0.44 * s), Vector3(px + (pw * 0.5 + 0.018) * s, 0.0, 0.28 * s), Vector3(px + (pw * 0.5 + 0.018) * s, 0.125, 0.28 * s), Vector3(px, 0.125, 0.40 * s), CREAM.darkened(0.14))
			_tri(Vector3(px - (pw * 0.5 + 0.018) * s, 0.125, 0.28 * s), Vector3(px, 0.125, 0.40 * s), Vector3(px + (pw * 0.5 + 0.018) * s, 0.125, 0.28 * s), CREAM.darkened(0.05))
		if i < bays:
			_box(px + step * 0.5, 0.25 + (0.04 if i % 2 == 0 else 0.0) + (1.0 - (px + step * 0.5) * (px + step * 0.5) / 0.1764) * arch * 0.28, 0.01, step - pw + 0.022, 0.28, 0.056, WOOD)
			_box(px + step * 0.5, 0.712 + (1.0 - (px + step * 0.5) * (px + step * 0.5) / 0.1764) * arch, 0.0, step + 0.014, 0.068, 0.28, IRON)
	_cut()
	_drum(0.744 + arch, 0.865 + arch, 0.036, 10, IRON)
	_box(0.0, 0.565, -0.31, 0.84 + pw, 0.026, 0.18, WOOD.darkened(0.16))
	_rod(Vector3(-0.42, 0.72, -0.39), Vector3(0.42, 0.72, -0.39), 0.010, IRON, -1, 6)
	for i: int in range(bays + 1):
		var px: float = -0.42 + float(i) * step
		var py: float = 0.68 + (1.0 - px * px / 0.1764) * arch
		_box(px, (py + 0.12) * 0.5, 0.01, pw + 0.016, py - 0.04, 0.11, IRON)
		_rod(Vector3(px, 0.36, -0.20), Vector3(px, 0.565, -0.38), 0.011, IRON, -1, 4)
		_rod(Vector3(px, 0.565, -0.39), Vector3(px, 0.72, -0.39), 0.009, IRON, -1, 4)
		if i < bays:
			_box(px + step * 0.5, 0.406 + (0.04 if i % 2 == 0 else 0.0) + (1.0 - (px + step * 0.5) * (px + step * 0.5) / 0.1764) * arch * 0.28, 0.01, step - pw + 0.012, 0.032, 0.092, IRON)
			_box(px + step * 0.5, 0.774 + (1.0 - (px + step * 0.5) * (px + step * 0.5) / 0.1764) * arch, 0.01, minf(0.068, step * 0.58), 0.058, 0.11, IRON)
			_rod(Vector3(px + step * 0.5, 0.41 + (0.04 if i % 2 == 0 else 0.0) + (1.0 - (px + step * 0.5) * (px + step * 0.5) / 0.1764) * arch * 0.28, 0.01), Vector3(px + step * 0.5, 0.845 + (1.0 - (px + step * 0.5) * (px + step * 0.5) / 0.1764) * arch, 0.01), 0.013, BRASS, -1, 8)
			for j: int in range(rows):
				_rod(Vector3(px + pw * 0.51, 0.11 + (0.04 if i % 2 == 0 else 0.0) + (1.0 - (px + step * 0.5) * (px + step * 0.5) / 0.1764) * arch * 0.28 + (float(j) + 0.5) / float(rows) * 0.28, 0.044), Vector3(px + step - pw * 0.51, 0.11 + (0.04 if i % 2 == 0 else 0.0) + (1.0 - (px + step * 0.5) * (px + step * 0.5) / 0.1764) * arch * 0.28 + (float(j) + 0.5) / float(rows) * 0.28, 0.044), 0.011, IRON.lightened(0.08), -1, 4)
	_cut()
	for i: int in range(bays + 1):
		var px: float = -0.42 + float(i) * step
		var py: float = 0.68 + (1.0 - px * px / 0.1764) * arch
		_quad(Vector3(px - pw * 0.32, 0.22, 0.216), Vector3(px + pw * 0.32, 0.22, 0.216), Vector3(px + pw * 0.32, 0.40, 0.216), Vector3(px - pw * 0.32, 0.40, 0.216), JADE.lerp(tint, 0.30))
		for k: int in range(6):
			_tri(Vector3(px + cos(float(k + 1) * TAU / 6.0) * minf(pw * 0.5 + 0.036, minf(step * 0.47, 0.078)), py + 0.093, sin(float(k + 1) * TAU / 6.0) * 0.28), Vector3(px + cos(float(k) * TAU / 6.0) * minf(pw * 0.5 + 0.036, minf(step * 0.47, 0.078)), py + 0.093, sin(float(k) * TAU / 6.0) * 0.28), Vector3(px, py + 0.148, 0.0), TILE)
			if i < bays:
				_rod(Vector3(px + step * 0.5 + cos(float(k) * TAU / 6.0) * minf(0.044, step * 0.36), 0.835 + (1.0 - (px + step * 0.5) * (px + step * 0.5) / 0.1764) * arch, 0.01 + sin(float(k) * TAU / 6.0) * minf(0.044, step * 0.36)), Vector3(px + step * 0.5 + cos(float(k + 1) * TAU / 6.0) * minf(0.044, step * 0.36), 0.835 + (1.0 - (px + step * 0.5) * (px + step * 0.5) / 0.1764) * arch, 0.01 + sin(float(k + 1) * TAU / 6.0) * minf(0.044, step * 0.36)), 0.007, IRON, -1, 4)
				if k < 2:
					_rod(Vector3(px + step * 0.5 + cos(float(k) * TAU / 6.0) * minf(0.044, step * 0.36), 0.835 + (1.0 - (px + step * 0.5) * (px + step * 0.5) / 0.1764) * arch, 0.01 + sin(float(k) * TAU / 6.0) * minf(0.044, step * 0.36)), Vector3(px + step * 0.5 - cos(float(k) * TAU / 6.0) * minf(0.044, step * 0.36), 0.835 + (1.0 - (px + step * 0.5) * (px + step * 0.5) / 0.1764) * arch, 0.01 - sin(float(k) * TAU / 6.0) * minf(0.044, step * 0.36)), 0.006, BRASS, -1, 4)
		if i == 0 or i == bays:
			_rod(Vector3(px, py - 0.10, 0.20), Vector3(px, py - 0.07, 0.34), 0.007, BRASS, -1, 4)
			_rod(Vector3(px, py - 0.15, 0.34), Vector3(px, py - 0.095, 0.34), 0.022, LIGHT, 0.022, 6)
			_rod(Vector3(px, py - 0.095, 0.34), Vector3(px, py - 0.068, 0.34), 0.026, RED, 0.008, 6)

func _make_chimney() -> void:
	var brk: Color = RED.lerp(WOOD, 0.35).lerp(tint, 0.22)
	var trm: Color = CREAM.darkened(0.18).lerp(tint, 0.12)
	var drk: Color = IRON.darkened(0.32)
	var bp: Array[Vector3] = [Vector3(0.0, 0.016, 0.0), Vector3(0.0, 0.116, 0.0), Vector3(0.0, 0.092, 0.332), Vector3(-0.096, 0.095, 0.344), Vector3(0.096, 0.095, 0.344), Vector3(0.0, 0.158, 0.346), Vector3(0.0, 0.214, 0.0)]
	var bs: Array[Vector3] = [Vector3(0.84, 0.032, 0.84), Vector3(0.66, 0.172, 0.66), Vector3(0.16, 0.118, 0.016), Vector3(0.036, 0.126, 0.044), Vector3(0.036, 0.126, 0.044), Vector3(0.244, 0.024, 0.048), Vector3(0.74, 0.026, 0.74)]
	var bc: Array[Color] = [trm.darkened(0.18), brk.darkened(0.08), drk.darkened(0.35), trm, trm, trm.lightened(0.06), trm]
	for i: int in range(7):
		_box(bp[i].x, bp[i].y, bp[i].z, bs[i].x, bs[i].y, bs[i].z, bc[i])
		var t: float = float(i) / 6.0
		_drum(0.258 + float(i) * 0.086, 0.348 + float(i) * 0.086, lerpf(0.292, 0.172, t) + sin(t * PI) * curve * 0.075, 14, brk.darkened(float(i % 2) * 0.045))
	var cap: Array[Vector3] = [Vector3(0.225, 0.264, 0.325), Vector3(0.858, 0.880, 0.190), Vector3(0.878, 0.902, 0.218), Vector3(0.900, 0.928, 0.246), Vector3(0.926, 0.943, 0.224), Vector3(0.935, 0.945, 0.145)]
	var ccl: Array[Color] = [brk.darkened(0.14), trm, brk.darkened(0.08), trm.lightened(0.04), drk, IRON.darkened(0.6)]
	for i: int in range(6):
		_drum(cap[i].x, cap[i].y, cap[i].z, 8 if i == 0 else 14, ccl[i])
	_cut()
	var hoops: int = mini(6, maxi(3, rows + 1))
	for i: int in range(hoops):
		var hy: float = lerpf(0.285, 0.755, float(i + 1) / float(hoops + 1))
		var hr: float = lerpf(0.292, 0.172, float(clampi(int((hy - 0.267) / 0.086), 0, 6)) / 6.0) + sin(float(clampi(int((hy - 0.267) / 0.086), 0, 6)) / 6.0 * PI) * curve * 0.075
		_drum(hy - 0.005, hy + 0.005, hr + 0.009, 14, drk)
		_rod(Vector3(-0.022, hy, hr + 0.014), Vector3(0.022, hy, hr + 0.014), 0.008, BRASS, -1, 6)
		_rod(Vector3(hr - 0.010, hy, -0.055), Vector3(lerpf(0.388, 0.268, (hy - 0.228) / 0.677), hy, -0.055), 0.007, IRON, -1, 6)
		_rod(Vector3(hr - 0.010, hy, 0.055), Vector3(lerpf(0.388, 0.268, (hy - 0.228) / 0.677), hy, 0.055), 0.007, IRON, -1, 6)
	for s: int in range(2):
		_rod(Vector3(0.388, 0.032, -0.055 + float(s) * 0.110), Vector3(0.388, 0.228, -0.055 + float(s) * 0.110), 0.008, drk, -1, 6)
		_rod(Vector3(0.388, 0.228, -0.055 + float(s) * 0.110), Vector3(0.268, 0.905, -0.055 + float(s) * 0.110), 0.008, drk, -1, 6)
		_rod(Vector3(0.425, 0.50, (-1.0 + float(s) * 2.0) * 0.072), Vector3(0.372, 0.80, (-1.0 + float(s) * 2.0) * 0.072), 0.006, IRON, -1, 6)
	for i: int in range(12):
		var ry: float = lerpf(0.080, 0.870, float(i) / 11.0)
		var cy: float = 0.50 + floor(float(i) / 4.0) * 0.15
		var cx: float = lerpf(0.388, 0.268, (cy - 0.228) / 0.677) + 0.055
		var a0: float = lerpf(-2.356, 2.356, float(i % 4) / 4.0)
		_rod(Vector3(0.388 if ry < 0.228 else lerpf(0.388, 0.268, (ry - 0.228) / 0.677), ry, -0.055), Vector3(0.388 if ry < 0.228 else lerpf(0.388, 0.268, (ry - 0.228) / 0.677), ry, 0.055), 0.006, IRON, -1, 6)
		_rod(Vector3(cx + cos(a0) * 0.078, cy, sin(a0) * 0.078), Vector3(cx + cos(a0 + 1.178) * 0.078, cy, sin(a0 + 1.178) * 0.078), 0.006, IRON, -1, 6)
	_cut()
	var nc: Array[Color] = [trm, JADE.darkened(0.18), TILE.lerp(RED, 0.35)]
	for i: int in range(3):
		_drum(0.784 + float(i) * 0.023, 0.808 + float(i) * 0.024, 0.184 + (0.004 if i == 1 else 0.0), 14, nc[i])
		_rod(Vector3(-0.044 + float(i) * 0.044, 0.032, 0.344), Vector3(-0.044 + float(i) * 0.044, 0.148, 0.344), 0.005, drk, -1, 6)
	_box(0.0, 0.185, 0.342, 0.18, 0.022, 0.018, BRASS.darkened(0.08))
	var rn: int = maxi(6, mini(12, bays + 4))
	for i: int in range(rn):
		var a: float = TAU * float(i) / float(rn)
		_rod(Vector3(cos(a) * 0.226, 0.878, sin(a) * 0.226), Vector3(cos(a) * 0.236, 0.904, sin(a) * 0.236), 0.011, trm, -1, 6)
		_rod(Vector3(cos(a) * 0.172, 0.946, sin(a) * 0.172), Vector3(cos(a + TAU / float(rn)) * 0.172, 0.946, sin(a + TAU / float(rn)) * 0.172), 0.012, drk, -1, 6)
	_rod(Vector3(-0.200, 0.922, 0.0), Vector3(-0.200, 0.996, 0.0), 0.006, BRASS, 0.002, 6)
	_rod(Vector3(-0.200, 0.974, 0.0), Vector3(-0.200, 0.986, 0.0), 0.014, BRASS.lightened(0.1), 0.014, 6)
	_rod(Vector3(0.0, 0.930, 0.215), Vector3(0.0, 0.962, 0.255), 0.006, drk, -1, 6)
	_rod(Vector3(0.0, 0.958, 0.255), Vector3(0.0, 0.975, 0.255), 0.014, LIGHT, 0.010, 6)

func _make_cookstove() -> void:
	var brk: Color = RED.lerp(TILE, 0.36).lerp(tint, 0.14)
	var slt: Color = TILE.lerp(IRON, 0.26)
	_box(0.0, 0.035, 0.015, 0.94, 0.07, 0.89, slt)
	_box(0.0, 0.285, -0.145, 0.68, 0.43, 0.53, brk)
	_box(0.0, 0.285, 0.268, 0.12, 0.43, 0.296, brk)
	for s: int in [-1, 1]:
		_box(float(s) * 0.4, 0.285, -0.005, 0.12, 0.43, 0.83, CREAM.lerp(tint, 0.1))
		_box(float(s) * 0.2, 0.268, 0.264, 0.28, 0.036, 0.252, slt)
		_box(float(s) * 0.2, 0.478, 0.265, 0.28, 0.044, 0.29, brk)
		_box(float(s) * 0.2, 0.265, 0.128, 0.27, 0.39, 0.016, IRON)
	_box(0.0, 0.53, 0.015, 0.96, 0.06, 0.89, slt)
	_box(0.0, 0.66, -0.315, 0.94, 0.2, 0.13, CREAM.lerp(tint, 0.1))
	_box(0.0, 0.75, -0.35, 0.22, 0.38, 0.2, brk)
	for w: int in [-1, 1]:
		for i: int in range(12):
			_quad(Vector3(float(w) * 0.23 + cos(TAU * float(i) / 12.0) * 0.146, 0.56, 0.08 + sin(TAU * float(i) / 12.0) * 0.26), Vector3(float(w) * 0.23 + cos(TAU * float(i + 1) / 12.0) * 0.146, 0.56, 0.08 + sin(TAU * float(i + 1) / 12.0) * 0.26), Vector3(float(w) * 0.23 + cos(TAU * float(i + 1) / 12.0) * 0.162, 0.625, 0.08 + sin(TAU * float(i + 1) / 12.0) * 0.288), Vector3(float(w) * 0.23 + cos(TAU * float(i) / 12.0) * 0.162, 0.625, 0.08 + sin(TAU * float(i) / 12.0) * 0.288), IRON)
			_quad(Vector3(float(w) * 0.23 + cos(TAU * float(i) / 12.0) * 0.158, 0.625, 0.08 + sin(TAU * float(i) / 12.0) * 0.28), Vector3(float(w) * 0.23 + cos(TAU * float(i + 1) / 12.0) * 0.158, 0.625, 0.08 + sin(TAU * float(i + 1) / 12.0) * 0.28), Vector3(float(w) * 0.23 + cos(TAU * float(i + 1) / 12.0) * 0.11, 0.561, 0.08 + sin(TAU * float(i + 1) / 12.0) * 0.2), Vector3(float(w) * 0.23 + cos(TAU * float(i) / 12.0) * 0.11, 0.561, 0.08 + sin(TAU * float(i) / 12.0) * 0.2), slt)
	_cut()
	_box(0.0, 0.96, -0.35, 0.27, 0.04, 0.24, slt)
	_box(-0.2, 0.371, 0.398, 0.22, 0.144, 0.018, IRON)
	_quad(Vector3(0.118, 0.299, 0.486), Vector3(0.118, 0.443, 0.486), Vector3(0.308, 0.443, 0.4), Vector3(0.308, 0.299, 0.4), IRON)
	_quad(Vector3(0.308, 0.299, 0.392), Vector3(0.308, 0.443, 0.392), Vector3(0.118, 0.443, 0.478), Vector3(0.118, 0.299, 0.478), slt)
	for s: int in [-1, 1]:
		_box(float(s) * 0.2, 0.449, 0.396, 0.244, 0.016, 0.022, IRON)
		_box(float(s) * 0.2, 0.293, 0.396, 0.244, 0.016, 0.022, IRON)
		_rod(Vector3(float(s) * 0.308, 0.296, 0.396), Vector3(float(s) * 0.308, 0.446, 0.396), 0.008, IRON, 0.008, 6)
		_rod(Vector3(float(s) * 0.09, 0.296, 0.396), Vector3(float(s) * 0.09, 0.446, 0.396), 0.008, IRON, 0.008, 6)
		_box(float(s) * 0.29, 0.76 + (0.028 + max(0.0, min(0.38, curve)) * 0.12) * 0.5, -0.315, 0.36, 0.028 + max(0.0, min(0.38, curve)) * 0.12, 0.15, slt)
		_rod(Vector3(float(s) * 0.2 - 0.055, 0.098, 0.142), Vector3(float(s) * 0.2 - 0.055, 0.098, 0.382), 0.028, WOOD, 0.026, 7)
		_rod(Vector3(float(s) * 0.2 + 0.055, 0.098, 0.142), Vector3(float(s) * 0.2 + 0.055, 0.098, 0.382), 0.028, WOOD, 0.026, 7)
		_box(0.47, 0.405, float(s) * 0.18, 0.024, 0.022, 0.022, IRON)
	for i: int in range(12):
		_tri(Vector3(-0.23 + cos(TAU * float(i) / 12.0) * 0.162, 0.625, 0.08 + sin(TAU * float(i) / 12.0) * 0.288), Vector3(-0.23 + cos(TAU * float(i + 1) / 12.0) * 0.162, 0.625, 0.08 + sin(TAU * float(i + 1) / 12.0) * 0.288), Vector3(-0.23, 0.722, 0.08), WOOD)
		_rod(Vector3(0.23 + cos(TAU * float(i) / 12.0) * 0.16, 0.625, 0.08 + sin(TAU * float(i) / 12.0) * 0.285), Vector3(0.23 + cos(TAU * float(i + 1) / 12.0) * 0.16, 0.625, 0.08 + sin(TAU * float(i + 1) / 12.0) * 0.285), 0.01, IRON, 0.01, 6)
	_rod(Vector3(-0.23, 0.7, 0.08), Vector3(-0.23, 0.768, 0.08), 0.016, WOOD, 0.026, 8)
	_rod(Vector3(0.48, 0.405, -0.2), Vector3(0.48, 0.405, 0.2), 0.008, IRON, 0.008, 6)
	_cut()
	for r: int in range(max(1, min(6, rows))):
		_box(0.0, 0.6 + float(r) * (0.31 / float(max(1, min(6, rows)))), -0.35, 0.236, 0.014, 0.214, slt)
	for k: int in range(max(1, min(4, bays))):
		_quad(Vector3(-0.19 - float(k) * 0.072, 0.62, -0.246), Vector3(-0.19 - float(k) * 0.072, 0.71, -0.246), Vector3(-0.142 - float(k) * 0.072, 0.71, -0.246), Vector3(-0.142 - float(k) * 0.072, 0.62, -0.246), JADE)
		_quad(Vector3(0.142 + float(k) * 0.072, 0.62, -0.246), Vector3(0.142 + float(k) * 0.072, 0.71, -0.246), Vector3(0.19 + float(k) * 0.072, 0.71, -0.246), Vector3(0.19 + float(k) * 0.072, 0.62, -0.246), JADE)
	_box(0.2, 0.302, 0.25, 0.19, 0.032, 0.15, LIGHT)
	_box(0.0, 0.835, -0.244, 0.14, 0.12, 0.014, BRASS)
	_box(0.0, 0.835, -0.238, 0.106, 0.088, 0.01, RED)
	_rod(Vector3(-0.12, 0.371, 0.408), Vector3(-0.12, 0.371, 0.422), 0.016, BRASS, 0.012, 8)
	_rod(Vector3(0.142, 0.371, 0.472), Vector3(0.148, 0.371, 0.488), 0.016, BRASS, 0.012, 8)
	_rod(Vector3(0.482, 0.405, 0.06), Vector3(0.482, 0.205, 0.06), 0.006, BRASS, 0.006, 6)
	_rod(Vector3(0.472, 0.195, 0.06), Vector3(0.492, 0.195, 0.06), 0.024, BRASS, 0.018, 8)

func _make_lookout() -> void:
	var nb: int = clampi(bays, 1, 10)
	var nr: int = clampi(rows, 1, 8)
	var c: float = clampf(curve, 0.0, 0.38) * 0.65
	var bw: float = 0.92 / float(nb)
	_box(0.0, 0.43, -0.47, 0.96, 0.08, 0.06, WOOD)
	_box(0.0, 0.07, -0.47, 0.96, 0.07, 0.06, IRON)
	for i: int in range(nb + 1):
		var x0: float = -0.46 + float(i) * bw
		var z0: float = 0.43 - c * (x0 / 0.46) * (x0 / 0.46)
		_rod(Vector3(x0, 0.45, z0), Vector3(x0, 0.93, z0), 0.019, WOOD, 0.016, 8)
		_rod(Vector3(x0, 0.07, -0.45), Vector3(x0, 0.41, z0 - 0.02), 0.020, IRON, 0.016, 8)
		_rod(Vector3(x0, 0.41, -0.45), Vector3(x0, 0.41, z0 - 0.01), 0.018, IRON, 0.015, 8)
		if i < nb:
			var z1: float = 0.43 - c * ((x0 + bw) / 0.46) * ((x0 + bw) / 0.46)
			_quad(Vector3(x0, 0.46, z0), Vector3(x0 + bw, 0.46, z1), Vector3(x0 + bw, 0.46, -0.46), Vector3(x0, 0.46, -0.46), WOOD)
			_quad(Vector3(x0, 0.42, -0.46), Vector3(x0 + bw, 0.42, -0.46), Vector3(x0 + bw, 0.42, z1), Vector3(x0, 0.42, z0), WOOD)
			_quad(Vector3(x0, 0.42, z0), Vector3(x0 + bw, 0.42, z1), Vector3(x0 + bw, 0.46, z1), Vector3(x0, 0.46, z0), tint)
			_rod(Vector3(x0, 0.50, z0), Vector3(x0 + bw, 0.50, z1), 0.016, IRON, -1, 8)
			_rod(Vector3(x0, 0.91, z0), Vector3(x0 + bw, 0.91, z1), 0.022, RED, -1, 8)
	_cut()
	_box(0.0, 0.24, -0.465, 0.94, 0.032, 0.03, CREAM)
	for i: int in range(nb + 1):
		var x0: float = -0.46 + float(i) * bw
		var z0: float = 0.43 - c * (x0 / 0.46) * (x0 / 0.46)
		_rod(Vector3(x0, 0.06, -0.45), Vector3(x0, 0.44, -0.45), 0.016, WOOD, -1, 8)
		_rod(Vector3(x0, 0.24, -0.45), Vector3(x0, 0.41, (z0 - 0.45) * 0.5), 0.011, IRON, -1, 8)
		if i == 0 or i == nb:
			_box(x0, 0.49, -0.46, 0.05, 0.90, 0.05, WOOD)
			_quad(Vector3(x0, 0.42, -0.46 if i == 0 else z0), Vector3(x0, 0.42, z0 if i == 0 else -0.46), Vector3(x0, 0.46, z0 if i == 0 else -0.46), Vector3(x0, 0.46, -0.46 if i == 0 else z0), tint)
			_rod(Vector3(x0, 0.50, -0.46), Vector3(x0, 0.50, z0), 0.016, IRON, -1, 8)
			_rod(Vector3(x0, 0.91, -0.46), Vector3(x0, 0.91, z0), 0.021, RED, -1, 8)
		if i < nb:
			for r: int in range(nr):
				_rod(Vector3(x0, 0.50 + 0.41 * float(r + 1) / float(nr + 1), z0), Vector3(x0 + bw, 0.50 + 0.41 * float(r + 1) / float(nr + 1), 0.43 - c * ((x0 + bw) / 0.46) * ((x0 + bw) / 0.46)), 0.009, WOOD, -1, 4)
	_cut()
	_drum(0.35, 0.43, 0.10, 10, JADE)
	_drum(0.31, 0.35, 0.12, 10, BRASS)
	_drum(0.24, 0.31, 0.055, 8, LIGHT)
	for i: int in range(nb + 1):
		var x0: float = -0.46 + float(i) * bw
		var z0: float = 0.43 - c * (x0 / 0.46) * (x0 / 0.46)
		_box(x0, 0.94, z0, 0.048, 0.024, 0.048, CREAM)
		_rod(Vector3(x0, 0.95, z0), Vector3(x0, 0.995, z0), 0.015, BRASS, 0.003, 8)
		_leaf(Vector3(x0, 0.25, (z0 - 0.45) * 0.5), Vector3(x0, 0.35, (z0 - 0.45) * 0.5 + 0.06), Vector3(0.025, 0.0, 0.0), TILE)
		if i < nb:
			_box(x0 + bw * 0.5, 0.44, (z0 + 0.43 - c * ((x0 + bw) / 0.46) * ((x0 + bw) / 0.46)) * 0.5 + 0.014, bw * 0.44, 0.030, 0.018, JADE)
			_rod(Vector3(x0, 0.50, z0), Vector3(x0 + bw, 0.91, 0.43 - c * ((x0 + bw) / 0.46) * ((x0 + bw) / 0.46)), 0.006, BRASS, -1, 4)
			_rod(Vector3(x0 + bw, 0.50, 0.43 - c * ((x0 + bw) / 0.46) * ((x0 + bw) / 0.46)), Vector3(x0, 0.91, z0), 0.006, BRASS, -1, 4)

func _make_bamboo_blind() -> void:
	var dark: Color = WOOD.darkened(0.32)
	var ns: int = 10 + rows * 2
	_box(0.0, 0.90, 0.0, 0.92, 0.066, 0.30, WOOD.lerp(tint, 0.18))
	_box(0.0, 0.948, -0.08, 0.97, 0.026, 0.72, TILE.lerp(dark, 0.28))
	_quad(Vector3(-0.485, 0.942, 0.40), Vector3(0.485, 0.942, 0.40), Vector3(0.485, 0.988, -0.44), Vector3(-0.485, 0.988, -0.44), TILE.darkened(0.15))
	for i in range(ns):
		var t: float = float(i) / float(ns - 1)
		_rod(Vector3(-0.42, 0.46 + t * 0.395, -0.04 + sin(t * PI) * curve * 0.12), Vector3(0.42, 0.46 + t * 0.395, -0.04 + sin(t * PI) * curve * 0.12), 0.165 / float(ns), WOOD.lerp(CREAM, 0.56 if i % 2 == 0 else 0.72), -1, 6)
	_rod(Vector3(-0.42, 0.43, 0.10), Vector3(0.42, 0.43, 0.10), 0.040, dark, -1, 10)
	for i in range(16):
		var ang: float = TAU * float(i) / 16.0
		_rod(Vector3(-0.42, 0.43 + sin(ang) * 0.052 * (1.0 + 0.005 * float(i)), 0.10 + cos(ang) * 0.23 * (1.0 + 0.005 * float(i))), Vector3(0.42, 0.43 + sin(ang) * 0.052 * (1.0 + 0.005 * float(i)), 0.10 + cos(ang) * 0.23 * (1.0 + 0.005 * float(i))), 0.014, WOOD.lerp(CREAM, 0.56) if i % 2 == 0 else WOOD.lerp(CREAM, 0.72).lerp(tint, 0.20), -1, 6)
	_cut()
	_box(0.0, 0.90, -0.44, 0.88, 0.074, 0.07, dark)
	for s in [-1.0, 1.0]:
		_box(s * 0.43, 0.86, -0.40, 0.046, 0.14, 0.06, IRON)
		_box(s * 0.43, 0.90, -0.20, 0.042, 0.050, 0.40, dark)
		_box(s * 0.475, 0.90, 0.0, 0.032, 0.046, 0.20, dark)
		_rod(Vector3(s * 0.43, 0.80, -0.39), Vector3(s * 0.43, 0.88, 0.02), 0.011, IRON, -1, 6)
	_rod(Vector3(-0.42, 0.60, -0.065), Vector3(0.42, 0.60, -0.065), 0.009, dark, -1, 6)
	_rod(Vector3(-0.42, 0.77, -0.065), Vector3(0.42, 0.77, -0.065), 0.009, dark, -1, 6)
	for i in range(bays + 1):
		var rx: float = -0.37 + 0.74 * float(i) / float(bays)
		_box(rx, 0.876, 0.26, 0.022, 0.028, 0.24, IRON)
		_rod(Vector3(rx, 0.475, -0.04), Vector3(rx, 0.872, -0.04), 0.006, CREAM.lerp(WOOD, 0.30), -1, 6)
		_rod(Vector3(rx, 0.43, 0.365), Vector3(rx, 0.872, 0.365), 0.008, CREAM.lerp(WOOD, 0.30), -1, 6)
		_rod(Vector3(rx, 0.43, -0.165), Vector3(rx, 0.872, -0.165), 0.008, CREAM.lerp(WOOD, 0.30), -1, 6)
		for k in range(3):
			_rod(Vector3(rx, 0.43 - sin(PI * float(k) / 3.0) * 0.072, 0.10 + cos(PI * float(k) / 3.0) * 0.265), Vector3(rx, 0.43 - sin(PI * float(k + 1) / 3.0) * 0.072, 0.10 + cos(PI * float(k + 1) / 3.0) * 0.265), 0.008, CREAM.lerp(WOOD, 0.30), -1, 6)
		_rod(Vector3(rx - 0.018, 0.876, 0.365), Vector3(rx + 0.018, 0.876, 0.365), 0.016, BRASS, -1, 8)
	_cut()
	_box(0.0, 0.90, 0.165, 0.14, 0.052, 0.025, RED.darkened(0.15))
	_quad(Vector3(0.0, 0.922, 0.186), Vector3(-0.042, 0.90, 0.186), Vector3(0.0, 0.878, 0.186), Vector3(0.042, 0.90, 0.186), JADE)
	_rod(Vector3(0.0, 0.90, 0.185), Vector3(0.0, 0.90, 0.200), 0.008, LIGHT, -1, 6)
	for i in range(bays):
		var x0: float = -0.40 + 0.80 * float(i) / float(bays)
		var x1: float = -0.40 + 0.80 * float(i + 1) / float(bays)
		_quad(Vector3(x0, 0.87, 0.18), Vector3(x0, 0.81, 0.18), Vector3((x0 + x1) * 0.5, 0.775 - curve * 0.08, 0.19), Vector3((x0 + x1) * 0.5, 0.87, 0.18), RED.darkened(0.18))
		_quad(Vector3((x0 + x1) * 0.5, 0.87, 0.18), Vector3((x0 + x1) * 0.5, 0.775 - curve * 0.08, 0.19), Vector3(x1, 0.81, 0.18), Vector3(x1, 0.87, 0.18), RED.darkened(0.18))
	for s in [-1.0, 1.0]:
		_box(s * 0.462, 0.90, 0.0, 0.024, 0.074, 0.32, BRASS)
		_rod(Vector3(s * 0.470, 0.90, 0.0), Vector3(s * 0.496, 0.90, 0.0), 0.018, BRASS, 0.008, 8)
		_rod(Vector3(s * 0.42, 0.43, 0.10), Vector3(s * 0.458, 0.43, 0.10), 0.036, BRASS, 0.020, 8)
		_leaf(Vector3(s * 0.075, 0.90, 0.178), Vector3(s * 0.155, 0.908, 0.182), Vector3(0.0, 0.018, 0.0), BRASS)
		_rod(Vector3(s * 0.468, 0.18, 0.135), Vector3(s * 0.468, 0.866, 0.135), 0.006, RED, -1, 6)
		_rod(Vector3(s * 0.468, 0.155, 0.135), Vector3(s * 0.468, 0.185, 0.135), 0.011, BRASS, -1, 6)
		_rod(Vector3(s * 0.468, 0.125, 0.135), Vector3(s * 0.468, 0.155, 0.135), 0.015, JADE, -1, 8)
		_rod(Vector3(s * 0.468, 0.020, 0.135), Vector3(s * 0.468, 0.125, 0.135), 0.019, RED, 0.008, 8)
