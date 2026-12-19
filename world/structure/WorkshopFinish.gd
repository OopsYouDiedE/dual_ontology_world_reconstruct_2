@tool
extends "res://world/structure/StreetWorkshop.gd"

static var _sides_f: Array[float] = [-1.0, 1.0]
static var _sides_i: Array[int] = [-1, 1]
static var _petal_spans: Array[float] = [0.13, 0.20, 0.21, 0.155]
static var _petal_bends: Array[float] = [0.085, 0.125, 0.13, 0.095]
static var _petal_lifts: Array[float] = [0.095, 0.105, 0.105, 0.095]
static var _petal_rises: Array[float] = [0.215, 0.235, 0.225, 0.205]
static var _pine_root_angles: Array[float] = [0.62, 2.18, 3.68, 5.32]
static var _window_xs: Array[float] = [-0.28, -0.095, 0.095, 0.28]
static var _cab_leg_z: Array[float] = [-0.400, 0.400]
static var _barrel_hoop_ys: Array[float] = [0.11, 0.53, 0.93]
static var _barrel_hoop_zs: Array[float] = [0.430, 0.488, 0.430]
## Close-range geometry appended after the second LOD cut.

func _finish(kind: String) -> void:
	match kind:
		"Canal": _detail_canal()
		"Terrace": _detail_terrace()
		"Cliff": _detail_cliff()
		"Lotus": _detail_lotus()
		"Petal": _detail_petal()
		"Willow": _detail_willow()
		"Bamboo": _detail_bamboo()
		"Grass": _detail_grass()
		"Camellia": _detail_camellia()
		"Pine": _detail_pine()
		"TileRoof": _detail_tile_roof()
		"Canopy": _detail_canopy()
		"Warehouse": _detail_warehouse()
		"Townhouse": _detail_townhouse()
		"Arcade": _detail_arcade()
		"Viaduct": _detail_viaduct()
		"Fence": _detail_fence()
		"Pier": _detail_pier()
		"Stair": _detail_stair()
		"Window": _detail_window()
		"Screen": _detail_screen()
		"Gate": _detail_gate()
		"Lightbox": _detail_lightbox()
		"Shutter": _detail_shutter()
		"Cabinet": _detail_cabinet()
		"Chest": _detail_chest()
		"Settle": _detail_settle()
		"Desk": _detail_desk()
		"Bookcase": _detail_bookcase()
		"Crate": _detail_crate()
		"Flywheel": _detail_flywheel()
		"CableDrum": _detail_cable_drum()
		"Valve": _detail_valve()
		"Vase": _detail_vase()
		"Urn": _detail_urn()
		"Kettle": _detail_kettle()
		"Barrel": _detail_barrel()
		"Beacon": _detail_beacon()
		"Pendant": _detail_pendant()
		"Bollard": _detail_bollard()
		"StreetLamp": _detail_street_lamp()

func _detail_canal() -> void:
	var cx: float = clampf(curve * 0.04, -0.06, 0.06) - 0.12
	var cz: float = -0.18
	var lo: float = 1.0
	var hi: float = 0.0
	for k: int in 4:
		var sx: float = cx + (0.078 if k % 2 == 1 else -0.078)
		var sz: float = cz + (0.068 if k >= 2 else -0.068)
		var hy: float = 0.5 + 0.17 * sin((sx + 0.5) * 9.0 + (sz + 0.5) * 4.0) + 0.05 * sin((sx + 0.5) * 18.0 - (sz + 0.5) * 17.0)
		lo = minf(lo, hy)
		hi = maxf(hi, hy)
	var top: float = minf(hi + 0.09, 0.59)
	var ry: float = (lo - 0.06 + top) * 0.5
	var rh: float = maxf(top - lo + 0.06, 0.16)
	for i: int in 2:
		var s: float = -1.0 + 2.0 * float(i)
		_box(cx, ry, cz + 0.068 * s, 0.230, rh, 0.032, WOOD)
		_box(cx + 0.078 * s, top + 0.015, cz, 0.026, 0.070, 0.186, WOOD)
	for k: int in 4:
		_box(cx + (0.078 if k % 2 == 1 else -0.078), top + 0.015, cz + (0.068 if k >= 2 else -0.068), 0.034, 0.082, 0.042, IRON)
	_box(cx, top + 0.012, cz, 0.134, 0.052, 0.112, CREAM)
	_box(cx, top + 0.062, cz, 0.072, 0.064, 0.096, RED)
	_box(cx, top + 0.102, cz, 0.058, 0.028, 0.076, BRASS)
	_box(cx, top + 0.160, cz, 0.042, 0.096, 0.056, LIGHT)
	_box(cx, top + 0.222, cz, 0.094, 0.044, 0.122, TILE)
	_rod(Vector3(cx, top + 0.238, cz), Vector3(cx, top + 0.316, cz), 0.008, BRASS, 0.002, 6)
	var by: float = 0.5 + 0.17 * sin((cx + 0.82) * 9.0 + (cz + 0.74) * 4.0) + 0.05 * sin((cx + 0.82) * 18.0 - (cz + 0.74) * 17.0)
	var sy: float = minf(by + 0.28, 0.94)
	_rod(Vector3(cx + 0.088, top + 0.010, cz + 0.056), Vector3(cx + 0.32, by + 0.020, cz + 0.24), 0.014, WOOD, 0.012, 6)
	_rod(Vector3(cx + 0.078, top + 0.048, cz + 0.068), Vector3(cx + 0.32, sy - 0.055, cz + 0.24), 0.004, IRON, 0.004, 5)
	_rod(Vector3(cx + 0.32, maxf(by - 0.18, 0.02), cz + 0.24), Vector3(cx + 0.32, sy, cz + 0.24), 0.011, WOOD, 0.009, 6)
	_rod(Vector3(cx + 0.32, sy - 0.16, cz + 0.24), Vector3(cx + 0.32, sy - 0.08, cz + 0.24), 0.013, CREAM, 0.012, 6)
	_rod(Vector3(cx + 0.32, sy - 0.035, cz + 0.24), Vector3(cx + 0.32, sy + 0.015, cz + 0.24), 0.013, BRASS, 0.009, 6)
	var ly: float = 0.5 + 0.17 * sin((cx + 0.33) * 9.0 + (cz + 0.78) * 4.0) + 0.05 * sin((cx + 0.33) * 18.0 - (cz + 0.78) * 17.0)
	_rod(Vector3(cx - 0.17, ly - 0.025, cz + 0.28), Vector3(cx - 0.17, ly + 0.022, cz + 0.28), 0.028, JADE, 0.032, 6)
	_rod(Vector3(cx - 0.17, ly + 0.018, cz + 0.28), Vector3(cx - 0.17, ly + 0.118, cz + 0.28), 0.005, RED, 0.001, 5)

func _detail_terrace() -> void:
	for i in 4:
		var sz: float = -0.21 + float(i) * 0.13
		var sy: float = 0.49 + 0.72 * sz + 0.08 * sin(2.88 + 5.0 * (sz + 0.5))
		var bot: float = maxf(0.0, sy - 0.15)
		_box(-0.14, 0.5 * (bot + sy + 0.11), sz, 0.248 - float(i) * 0.012, sy + 0.11 - bot, 0.134, CREAM)
	for j in 3:
		var pz: float = -0.21 + float(j) * 0.195
		var py: float = 0.49 + 0.72 * pz + 0.08 * sin(1.744 + 5.0 * (pz + 0.5))
		_rod(Vector3(-0.282, maxf(0.0, py - 0.16), pz), Vector3(-0.282, 0.56 + float(j) * 0.175, pz), 0.013, WOOD)
	_rod(Vector3(-0.282, 0.56, -0.21), Vector3(-0.282, 0.91, 0.18), 0.012, WOOD)
	_rod(Vector3(-0.282, 0.45, -0.21), Vector3(-0.282, 0.80, 0.18), 0.007, IRON)
	_rod(Vector3(-0.282, 0.91, 0.18), Vector3(-0.282, 0.945, 0.18), 0.017, BRASS, 0.004, 8)
	_quad(Vector3(0.144, 0.60, -0.17), Vector3(0.144, 0.88, 0.27), Vector3(0.216, 0.88, 0.27), Vector3(0.216, 0.60, -0.17), WOOD)
	_quad(Vector3(0.150, 0.61, -0.17), Vector3(0.150, 0.89, 0.27), Vector3(0.210, 0.89, 0.27), Vector3(0.210, 0.61, -0.17), JADE)
	for s in 2:
		var sx: float = 0.144 + float(s) * 0.072
		_rod(Vector3(sx, 0.612, -0.17), Vector3(sx, 0.892, 0.27), 0.011, WOOD)
		_rod(Vector3(0.18, 0.365 + float(s) * 0.131, -0.06 + float(s) * 0.22), Vector3(0.18, 0.67 + float(s) * 0.14, -0.06 + float(s) * 0.22), 0.012, WOOD)
	_rod(Vector3(0.136, 0.806, 0.16), Vector3(0.224, 0.806, 0.16), 0.008, IRON)
	_box(0.18, 0.366, -0.24, 0.17, 0.348, 0.14, CREAM)
	_quad(Vector3(0.117, 0.546, -0.288), Vector3(0.117, 0.546, -0.192), Vector3(0.243, 0.546, -0.192), Vector3(0.243, 0.546, -0.288), JADE)
	_leaf(Vector3(0.275, 0.284, -0.25), Vector3(0.34, 0.534, -0.29), Vector3(0.02, 0.0, 0.03), JADE)
	_rod(Vector3(0.025, 0.568, 0.22), Vector3(0.025, 0.96, 0.22), 0.013, WOOD)
	_rod(Vector3(0.025, 0.94, 0.22), Vector3(-0.070, 0.94, 0.22), 0.006, IRON)
	_rod(Vector3(-0.070, 0.905, 0.22), Vector3(-0.070, 0.94, 0.22), 0.025, RED, 0.005, 8)
	_rod(Vector3(-0.070, 0.855, 0.22), Vector3(-0.070, 0.905, 0.22), 0.020, LIGHT, 0.016, 8)

func _detail_cliff() -> void:
	var cx: float = clampf(curve * 0.12, -0.14, 0.14)
	var lo_stone: Color = tint.darkened(0.28)
	var hi_stone: Color = tint.darkened(0.18)
	_box(cx, 0.09, -0.11, 0.42, 0.18, 0.32, hi_stone)
	for k: int in 2:
		var s: float = -1.0 if k == 0 else 1.0
		_box(cx + s * 0.14, 0.335, 0.0, 0.08, 0.37, 0.30, lo_stone)
		_box(cx + s * 0.135, 0.71, 0.095, 0.066, 0.34, 0.33, hi_stone)
	_box(cx, 0.335, 0.02, 0.21, 0.35, 0.24, tint.darkened(0.46))
	_box(cx, 0.5325, -0.025, 0.39, 0.065, 0.32, CREAM)
	_box(cx, 0.71, 0.13, 0.216, 0.33, 0.24, lo_stone)
	_box(cx - 0.05, 0.72, 0.004, 0.068, 0.10, 0.024, RED)
	_box(cx, 0.8775, 0.145, 0.40, 0.155, 0.29, CREAM)
	_box(cx, 0.959, 0.145, 0.436, 0.028, 0.33, TILE)
	_box(cx, 0.98, 0.10, 0.33, 0.036, 0.09, WOOD)
	for i: int in 3:
		_rod(Vector3(cx + (float(i) - 1.0) * 0.052, 0.17, -0.134), Vector3(cx + (float(i) - 1.0) * 0.052, 0.51, -0.134), 0.007, IRON, -1.0, 6)
	_rod(Vector3(cx - 0.105, 0.34, -0.141), Vector3(cx + 0.105, 0.34, -0.141), 0.007, IRON, -1.0, 6)
	_rod(Vector3(cx, 0.17, -0.114), Vector3(cx, 0.992, -0.114), 0.008, BRASS, -1.0, 6)
	_rod(Vector3(cx, 0.98, 0.12), Vector3(cx, 0.98, -0.124), 0.009, IRON, -1.0, 6)
	_rod(Vector3(cx - 0.068, 0.992, -0.114), Vector3(cx + 0.068, 0.992, -0.114), 0.006, BRASS, -1.0, 6)
	_rod(Vector3(cx + 0.135, 0.85, -0.04), Vector3(cx + 0.25, 0.83, -0.16), 0.007, IRON, -1.0, 6)
	_rod(Vector3(cx + 0.135, 0.76, -0.04), Vector3(cx + 0.214, 0.836, -0.122), 0.006, IRON, -1.0, 6)
	_rod(Vector3(cx + 0.25, 0.835, -0.16), Vector3(cx + 0.25, 0.785, -0.16), 0.008, BRASS, 0.028, 6)
	_rod(Vector3(cx + 0.25, 0.785, -0.16), Vector3(cx + 0.25, 0.725, -0.16), 0.019, LIGHT, 0.014, 6)
	_rod(Vector3(cx + 0.25, 0.725, -0.16), Vector3(cx + 0.25, 0.708, -0.16), 0.016, BRASS, 0.004, 6)

func _detail_lotus() -> void:
	var base: Vector3 = Vector3(0.0, 0.58, 0.0)
	var pod_mid: Vector3 = Vector3(0.0, 0.76, 0.0)
	var pod_top: Vector3 = Vector3(0.0, 0.935, 0.0)
	var stem_yaw: float = 0.45 + curve * 0.35
	_rod(Vector3(0.0, 0.002, 0.0), Vector3(0.0, 0.048, 0.0), 0.034, JADE, 0.016, 10)
	_rod(Vector3(0.0, 0.24, 0.0), Vector3(0.0, 0.275, 0.0), 0.024, JADE, 0.016, 8)
	_rod(Vector3(0.0, 0.49, 0.0), base, 0.018, JADE, 0.058, 10)
	_rod(base, pod_mid, 0.014, JADE, 0.024, 10)
	_rod(pod_mid, pod_top, 0.024, JADE, 0.060, 12)
	_rod(Vector3(0.0, 0.918, 0.0), Vector3(0.0, 0.930, 0.0), 0.059, BRASS, 0.063, 12)
	_rod(Vector3(0.0, 0.928, 0.0), Vector3(0.0, 0.946, 0.0), 0.058, JADE.darkened(0.18), 0.054, 12)
	_rod(Vector3(0.0, 0.942, 0.0), Vector3(0.0, 0.970, 0.0), 0.013, CREAM, 0.008, 8)
	for j: int in 2:
		var ba: float = stem_yaw + float(j) * 2.75
		var bdir: Vector3 = Vector3(cos(ba), 0.0, sin(ba))
		var bside: Vector3 = bdir.cross(Vector3.UP)
		_leaf(Vector3(0.0, 0.252, 0.0) + bdir * 0.012, Vector3(0.0, 0.355, 0.0) + bdir * 0.185, bside * 0.048, JADE)
	for i: int in 6:
		var sa: float = TAU * float(i) / 6.0 + 0.26
		var dir: Vector3 = Vector3(cos(sa), 0.0, sin(sa))
		var side: Vector3 = dir.cross(Vector3.UP)
		_leaf(Vector3(0.0, 0.545, 0.0) + dir * 0.036, Vector3(0.0, 0.625, 0.0) + dir * 0.23, side * 0.066, JADE)
		_rod(Vector3(0.0, 0.940, 0.0) + dir * 0.034, Vector3(0.0, 0.966, 0.0) + dir * 0.039, 0.010, CREAM, 0.006, 8)

func _detail_petal() -> void:
	var base: Vector3 = Vector3(0.0, 0.0, -0.48)
	var mid_end: Vector3 = Vector3(0.0, 0.65, 0.22)
	var vein_col: Color = CREAM.lerp(tint.lightened(0.35), 0.28)
	var spans: Array[float] = _petal_spans
	var bends: Array[float] = _petal_bends
	var lifts: Array[float] = _petal_lifts
	var rises: Array[float] = _petal_rises
	_rod(mid_end, Vector3(0.0, 0.85, 0.42), 0.006, CREAM, 0.002, 8)
	for side_i: int in 2:
		var sx: float = -1.0 if side_i == 0 else 1.0
		_rod(Vector3(sx * 0.006, 0.012, -0.472), Vector3(sx * 0.095, 0.125, -0.340), 0.015, JADE, 0.004, 8)
		for i: int in 4:
			var f: float = 0.16 + float(i) * 0.20
			var root: Vector3 = base.lerp(mid_end, f)
			var ey: float = root.y + lifts[i]
			var ty: float = root.y + rises[i]
			var elbow: Vector3 = Vector3(sx * bends[i], ey, -0.48 + 1.076 * ey)
			var tip: Vector3 = Vector3(sx * spans[i], ty, -0.48 + 1.076 * ty)
			var r0: float = 0.0085 - 0.002 * f
			var r1: float = 0.0055 - 0.0012 * f
			_rod(root, elbow, r0, CREAM, r1, 6)
			_rod(elbow, tip, r1, vein_col, 0.0028, 6)
	_rod(Vector3(0.0, 0.040, -0.432), Vector3(0.0, 0.064, -0.402), 0.018, BRASS, 0.012, 8)
	_rod(Vector3(-0.022, 0.258, -0.198), Vector3(-0.026, 0.276, -0.178), 0.013, BRASS, 0.009, 8)
	_rod(Vector3(0.028, 0.390, -0.056), Vector3(0.032, 0.406, -0.038), 0.011, BRASS, 0.007, 8)

func _detail_willow() -> void:
	for i: int in 4:
		var ra: float = float(i) * (TAU * 0.25) + PI * 0.25
		var rd: Vector3 = Vector3(cos(ra), 0.0, sin(ra))
		_rod(rd * 0.040 + Vector3.UP * 0.090, rd * 0.155, 0.021, WOOD, 0.010, 6)
	for i: int in 6:
		var a0: float = float(i) * (TAU / 6.0)
		var a1: float = float(i + 1) * (TAU / 6.0)
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		_rod(d0 * 0.072 + Vector3.UP * 0.095, d1 * 0.072 + Vector3.UP * 0.095, 0.006, IRON, 0.006, 6)
		_rod(d0 * 0.068 + Vector3.UP * 0.175, d1 * 0.068 + Vector3.UP * 0.175, 0.006, IRON, 0.006, 6)
	_box(0.0, 0.095, 0.062, 0.036, 0.044, 0.016, IRON)
	_rod(Vector3(0.0, 0.095, 0.066), Vector3(0.0, 0.095, 0.102), 0.007, BRASS, 0.007, 6)
	var ring_pts: Array[Vector3] = [Vector3(0.0, 0.092, 0.096), Vector3(0.028, 0.072, 0.096), Vector3(0.0, 0.052, 0.096), Vector3(-0.028, 0.072, 0.096)]
	for i: int in 4:
		var rr: float = 0.006 if i % 2 == 0 else 0.0052
		_rod(ring_pts[i], ring_pts[(i + 1) % 4], rr, BRASS, rr, 6)
	_leaf(Vector3(0.034, 0.175, 0.061), Vector3(0.060, 0.085, 0.096), Vector3(0.012, 0.0, -0.008), RED)
	_leaf(Vector3(-0.034, 0.175, 0.061), Vector3(-0.056, 0.100, 0.092), Vector3(0.011, 0.0, 0.008), RED)

func _detail_bamboo() -> void:
	_rod(Vector3(0.0, 0.002, 0.0), Vector3(0.0, 0.014, 0.0), 0.195, CREAM, 0.185, 8)
	_rod(Vector3(0.0, 0.0155, 0.0), Vector3(0.0, 0.028, 0.0), 0.150, TILE, 0.138, 8)
	_rod(Vector3(0.0, 0.050, 0.0), Vector3(0.0, 0.064, 0.0), 0.074, IRON, 0.072, 10)
	_rod(Vector3(0.0, 0.134, 0.0), Vector3(0.0, 0.152, 0.0), 0.078, BRASS, 0.076, 10)
	for i: int in range(3):
		var a0: float = PI / 6.0 + float(i) * TAU / 3.0
		var a1: float = a0 + TAU / 3.0
		var d0: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var d1: Vector3 = Vector3(cos(a1), 0.0, sin(a1))
		_rod(d0 * 0.29 + Vector3(0.0, 0.002, 0.0), d0 * 0.29 + Vector3(0.0, 0.018, 0.0), 0.028, IRON, 0.023, 8)
		_rod(d0 * 0.29 + Vector3(0.0, 0.004, 0.0), d0 * 0.07 + Vector3(0.0, 0.143, 0.0), 0.018, WOOD, 0.016, 8)
		_rod(d0 * 0.208 + Vector3(0.0, 0.056 + float(i) * 0.0015, 0.0), d1 * 0.208 + Vector3(0.0, 0.056 + float(i) * 0.0015, 0.0), 0.006, WOOD, 0.006, 6)
	_rod(Vector3(0.0, 0.149, 0.068), Vector3(0.0, 0.149, 0.186), 0.0045, BRASS, 0.0045, 8)
	_rod(Vector3(0.0, 0.135, 0.068), Vector3(0.0, 0.149, 0.140), 0.0038, BRASS, 0.0038, 6)
	_rod(Vector3(0.0, 0.149, 0.172), Vector3(0.0, 0.136, 0.172), 0.004, IRON, 0.004, 6)
	_rod(Vector3(-0.058, 0.136, 0.172), Vector3(0.058, 0.136, 0.172), 0.005, BRASS, 0.005, 8)
	_rod(Vector3(-0.058, 0.088, 0.172), Vector3(0.058, 0.088, 0.172), 0.005, BRASS, 0.005, 8)
	_rod(Vector3(-0.050, 0.088, 0.172), Vector3(-0.050, 0.136, 0.172), 0.006, RED, 0.006, 8)
	_rod(Vector3(0.050, 0.088, 0.172), Vector3(0.050, 0.136, 0.172), 0.006, RED, 0.006, 8)
	_quad(Vector3(-0.048, 0.090, 0.1745), Vector3(-0.048, 0.134, 0.1745), Vector3(0.048, 0.134, 0.1745), Vector3(0.048, 0.090, 0.1745), CREAM)
	_quad(Vector3(0.048, 0.090, 0.1695), Vector3(0.048, 0.134, 0.1695), Vector3(-0.048, 0.134, 0.1695), Vector3(-0.048, 0.090, 0.1695), CREAM)
	_rod(Vector3(0.0, 0.086, 0.172), Vector3(0.0, 0.062, 0.172), 0.004, RED, 0.011, 8)

func _detail_grass() -> void:
	var ring_y: float = 0.22
	var ring_r: float = 0.205
	_rod(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.052, 0.0), 0.155, tint.darkened(0.42), 0.092, 10)
	_rod(Vector3(-0.105, 0.002, 0.145), Vector3(-0.105, 0.042, 0.145), 0.048, TILE, 0.032, 6)
	_rod(Vector3(0.125, 0.0035, 0.120), Vector3(0.125, 0.034, 0.120), 0.040, CREAM.darkened(0.28), 0.026, 6)
	_rod(Vector3(-0.045, 0.005, -0.155), Vector3(-0.045, 0.046, -0.155), 0.052, TILE.darkened(0.12), 0.034, 6)
	for i in 8:
		var a0: float = float(i) * TAU / 8.0
		var a1: float = float(i + 1) * TAU / 8.0
		var p0: Vector3 = Vector3(cos(a0) * ring_r, ring_y, sin(a0) * ring_r)
		var p1: Vector3 = Vector3(cos(a1) * ring_r, ring_y, sin(a1) * ring_r)
		_rod(p0, p1, 0.011, WOOD.lightened(0.12), -1.0, 8)
	for s in 2:
		var sx: float = -ring_r if s == 0 else ring_r
		_rod(Vector3(sx, 0.0, 0.0), Vector3(sx, 0.296, 0.0), 0.019, WOOD.darkened(0.22), 0.015, 8)
		_rod(Vector3(sx, 0.290, 0.0), Vector3(sx, 0.332, 0.0), 0.020, BRASS, 0.006, 8)
		_rod(Vector3(sx, 0.196, 0.0), Vector3(sx, 0.244, 0.0), 0.023, RED, 0.023, 8)
	_box(0.0, ring_y, 0.208, 0.052, 0.036, 0.028, BRASS)
	_box(0.0, ring_y, -ring_r, 0.040, 0.030, 0.026, BRASS)
	_leaf(Vector3(-0.008, 0.208, 0.220), Vector3(-0.042, 0.072, 0.248), Vector3(0.017, 0.0, 0.006), RED)
	_leaf(Vector3(0.008, 0.208, 0.220), Vector3(0.036, 0.098, 0.242), Vector3(0.016, 0.0, -0.005), RED.lightened(0.08))

func _detail_camellia() -> void:
	var stem_jade: Color = JADE.darkened(0.18)
	var sepal_jade: Color = JADE.darkened(0.12)
	var bud_dir: Vector3 = Vector3(0.20, 0.0, 0.98).normalized()
	var bud_side: Vector3 = bud_dir.cross(Vector3.UP)
	var bud_seat: Vector3 = bud_dir * 0.255 + Vector3.UP * 0.545
	var bud_axis: Vector3 = (bud_dir * 0.45 + Vector3.UP * 0.89).normalized()
	var bud_up: Vector3 = bud_side.cross(bud_axis).normalized()
	_rod(Vector3(0.0, 0.002, 0.0), Vector3(0.0, 0.075, 0.0), 0.044, WOOD, 0.022, 8)
	_rod(Vector3(0.0, 0.385, 0.0), Vector3(0.0, 0.435, 0.0), 0.020, stem_jade, 0.020, 8)
	_rod(Vector3(0.0, 0.495, 0.0), Vector3(0.0, 0.595, 0.0), 0.026, stem_jade, 0.074, 8)
	for i: int in 5:
		var a: float = 0.38 + TAU * float(i) / 5.0
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		_leaf(Vector3(0.0, 0.545, 0.0) + d * 0.032, Vector3(0.0, 0.655, 0.0) + d * 0.255, d.cross(Vector3.UP) * 0.078, sepal_jade)
	_rod(Vector3(0.0, 0.58, 0.0), Vector3(0.0, 0.905, 0.0), 0.030, CREAM.darkened(0.08), 0.018, 8)
	for i: int in 3:
		var sa: float = 0.55 + TAU * float(i) / 3.0
		var sd: Vector3 = Vector3(cos(sa), 0.0, sin(sa))
		_rod(Vector3(0.0, 0.895, 0.0), Vector3(0.0, 0.978, 0.0) + sd * 0.044, 0.011, CREAM, 0.017, 6)
	_rod(Vector3(0.0, 0.41, 0.0), bud_seat, 0.011, JADE, 0.019, 6)
	_rod(bud_seat - bud_axis * 0.015, bud_seat + bud_axis * 0.045, 0.022, stem_jade, 0.052, 8)
	_rod(bud_seat + bud_axis * 0.032, bud_seat + bud_axis * 0.145, 0.048, tint, 0.018, 8)
	for i: int in 3:
		var ba: float = 0.45 + TAU * float(i) / 3.0
		var bd: Vector3 = bud_side * cos(ba) + bud_up * sin(ba)
		_leaf(bud_seat + bud_axis * 0.025 + bd * 0.044, bud_seat + bud_axis * 0.115 + bd * 0.060, bd.cross(bud_axis) * 0.032, sepal_jade)

func _detail_pine() -> void:
	var root_angles: Array[float] = _pine_root_angles
	for i: int in 4:
		var a: float = root_angles[i]
		var reach: float = 0.145 + 0.012 * float(i % 2)
		_rod(Vector3(cos(a) * 0.036, 0.085, sin(a) * 0.036), Vector3(cos(a) * reach, 0.008, sin(a) * reach), 0.025, WOOD, 0.013, 8)
	for k: int in 6:
		var a0: float = float(k) * TAU / 6.0
		var a1: float = float(k + 1) * TAU / 6.0
		var rr: float = 0.0085 - float(k % 6) * 0.0007
		_rod(Vector3(cos(a0) * 0.062, 0.155, sin(a0) * 0.062), Vector3(cos(a1) * 0.062, 0.155, sin(a1) * 0.062), rr, RED, rr, 6)
	_box(0.0, 0.125, 0.060, 0.068, 0.046, 0.012, WOOD)
	_quad(Vector3(-0.027, 0.107, 0.0675), Vector3(0.027, 0.107, 0.0675), Vector3(0.027, 0.144, 0.0675), Vector3(-0.027, 0.144, 0.0675), CREAM)
	_quad(Vector3(-0.009, 0.114, 0.0688), Vector3(0.009, 0.114, 0.0688), Vector3(0.009, 0.128, 0.0688), Vector3(-0.009, 0.128, 0.0688), RED)
	_box(0.0, 0.151, 0.066, 0.072, 0.008, 0.012, BRASS)
	_box(0.0, 0.0995, 0.065, 0.072, 0.006, 0.014, BRASS)
	_leaf(Vector3(-0.032, 0.154, 0.066), Vector3(-0.056, 0.072, 0.090), Vector3(0.009, 0.0, 0.002), RED)
	_leaf(Vector3(0.032, 0.154, 0.066), Vector3(0.054, 0.064, 0.096), Vector3(0.009, 0.0, -0.002), RED)
	_box(0.255, 0.011, 0.0, 0.088, 0.022, 0.088, TILE)
	_rod(Vector3(0.255, 0.018, 0.0), Vector3(0.255, 0.222, 0.0), 0.016, WOOD, 0.013, 8)
	_box(0.255, 0.214, 0.0, 0.036, 0.012, 0.036, BRASS)
	_rod(Vector3(0.255, 0.214, 0.0), Vector3(0.255, 0.270, -0.028), 0.010, WOOD, 0.008, 6)
	_rod(Vector3(0.255, 0.214, 0.0), Vector3(0.255, 0.270, 0.028), 0.010, WOOD, 0.008, 6)
	_rod(Vector3(0.255, 0.244, -0.022), Vector3(0.255, 0.244, 0.022), 0.0055, IRON, 0.0055, 6)
	_rod(Vector3(-0.025, 0.192, 0.016), Vector3(-0.112, 0.192, 0.072), 0.0055, IRON, 0.0045, 6)
	_rod(Vector3(-0.112, 0.192, 0.072), Vector3(-0.112, 0.174, 0.072), 0.0035, IRON, 0.0035, 4)
	_box(-0.112, 0.171, 0.072, 0.048, 0.009, 0.048, BRASS)
	_box(-0.112, 0.149, 0.072, 0.042, 0.036, 0.042, LIGHT)
	_box(-0.112, 0.128, 0.072, 0.038, 0.008, 0.038, BRASS)
	_leaf(Vector3(-0.112, 0.125, 0.072), Vector3(-0.112, 0.090, 0.076), Vector3(0.009, 0.0, 0.0), RED)

func _detail_tile_roof() -> void:
	var ry: float = 0.94
	_rod(Vector3(-0.068, ry, 0.0), Vector3(0.068, ry, 0.0), 0.068, IRON, -1, 16)
	_rod(Vector3(0.0, ry, -0.082), Vector3(0.0, ry, 0.082), 0.022, BRASS, -1, 12)
	_rod(Vector3(0.0, 0.97, 0.0), Vector3(0.0, 1.05, 0.0), 0.045, RED, 0.032, 12)
	_rod(Vector3(0.0, 1.045, 0.0), Vector3(0.0, 1.095, 0.0), 0.026, JADE, 0.036, 12)
	_rod(Vector3(0.0, 1.092, 0.0), Vector3(0.0, 1.132, 0.0), 0.036, JADE, 0.016, 12)
	_rod(Vector3(0.0, 1.126, 0.0), Vector3(0.0, 1.21, 0.0), 0.012, BRASS, 0.004, 8)
	var sides: Array[float] = _sides_f
	for s: float in sides:
		_rod(Vector3(s * 0.226, ry, 0.0), Vector3(s * 0.254, ry, 0.0), 0.062, IRON, -1, 12)
		_rod(Vector3(s * 0.442, ry, 0.0), Vector3(s * 0.474, ry, 0.0), 0.062, IRON, -1, 12)
		_rod(Vector3(s * 0.24, ry, 0.0), Vector3(s * 0.24, 1.036, 0.0), 0.018, BRASS, 0.014, 8)
		_rod(Vector3(s * 0.03, 1.03, 0.0), Vector3(s * 0.478, 1.03, 0.0), 0.015, IRON, -1, 8)
		_rod(Vector3(s * 0.062, 0.965, 0.0), Vector3(s * 0.24, 1.03, 0.0), 0.011, BRASS, -1, 8)
		_rod(Vector3(s * 0.458, 0.965, 0.0), Vector3(s * 0.24, 1.03, 0.0), 0.011, BRASS, -1, 8)
		_rod(Vector3(s * 0.458, ry, 0.0), Vector3(s * 0.486, 1.04, 0.0), 0.035, TILE, 0.026, 10)
		_rod(Vector3(s * 0.482, 1.03, 0.0), Vector3(s * 0.448, 1.125, 0.0), 0.025, BRASS, 0.011, 10)
		_rod(Vector3(s * 0.465, 1.077, -0.026), Vector3(s * 0.465, 1.077, 0.026), 0.015, JADE, -1, 10)

func _detail_canopy() -> void:
	var sides: Array[int] = _sides_i
	_box(0.0, 0.942, -0.46, 0.936, 0.056, 0.072, WOOD)
	_rod(Vector3(-0.468, 0.978, -0.46), Vector3(0.468, 0.978, -0.46), 0.014, BRASS, -1.0, 10)
	_box(0.0, 0.942, -0.419, 0.076, 0.068, 0.016, BRASS)
	_box(0.0, 0.942, -0.409, 0.052, 0.044, 0.010, JADE)
	_rod(Vector3(-0.38, 0.58, -0.22), Vector3(0.38, 0.58, -0.22), 0.018, WOOD, -1.0, 8)
	_box(0.0, 0.58, -0.22, 0.026, 0.048, 0.048, BRASS)
	_rod(Vector3(0.0, 0.558, -0.22), Vector3(0.0, 0.486, -0.22), 0.008, BRASS, 0.005, 8)
	_rod(Vector3(0.0, 0.488, -0.22), Vector3(0.0, 0.432, -0.22), 0.010, RED, 0.006, 8)
	for side: int in sides:
		var cap_x: float = float(side) * 0.484
		var sx: float = float(side) * 0.38
		_box(cap_x, 0.946, -0.46, 0.032, 0.078, 0.080, BRASS)
		_box(sx, 0.942, -0.419, 0.018, 0.066, 0.016, IRON)
		_rod(Vector3(sx, 0.942, -0.413), Vector3(sx, 0.942, -0.398), 0.009, BRASS, 0.007, 8)
		_box(sx, 0.54, -0.455, 0.026, 0.76, 0.052, WOOD)
		_box(sx, 0.178, -0.455, 0.036, 0.064, 0.064, IRON)
		_rod(Vector3(sx, 0.24, -0.436), Vector3(sx, 0.58, -0.22), 0.017, WOOD, 0.014, 8)
		_rod(Vector3(sx, 0.80, -0.436), Vector3(sx, 0.58, -0.22), 0.010, IRON, -1.0, 8)
		_box(sx, 0.58, -0.22, 0.032, 0.048, 0.048, BRASS)

func _detail_warehouse() -> void:
	var dx: float = 0.86 * ((float(floori(float(bays) * 0.5)) + 0.5) / float(bays) - 0.5)
	_box(dx, 0.872, 0.44, 0.156, 0.024, 0.032, WOOD)
	_box(dx, 0.832, 0.415, 0.038, 0.032, 0.35, WOOD)
	_rod(Vector3(dx, 0.74, 0.495), Vector3(dx, 0.82, 0.56), 0.012, WOOD)
	_quad(Vector3(dx + 0.088, 0.892, 0.52), Vector3(dx + 0.088, 0.892, 0.196), Vector3(dx, 0.935, 0.11), Vector3(dx, 0.935, 0.52), TILE)
	_quad(Vector3(dx - 0.088, 0.892, 0.196), Vector3(dx - 0.088, 0.892, 0.52), Vector3(dx, 0.935, 0.52), Vector3(dx, 0.935, 0.11), TILE)
	_rod(Vector3(dx, 0.935, 0.11), Vector3(dx, 0.935, 0.53), 0.011, IRON)
	_box(dx, 0.832, 0.576, 0.048, 0.04, 0.036, IRON)
	_rod(Vector3(dx - 0.009, 0.8, 0.576), Vector3(dx + 0.009, 0.8, 0.576), 0.021, BRASS, -1, 12)
	_rod(Vector3(dx, 0.785, 0.576), Vector3(dx, 0.478, 0.576), 0.005, IRON)
	_box(dx, 0.464, 0.576, 0.026, 0.036, 0.032, BRASS)
	_rod(Vector3(dx, 0.448, 0.576), Vector3(dx, 0.416, 0.576), 0.006, IRON)
	_rod(Vector3(dx, 0.416, 0.576), Vector3(dx + 0.018, 0.424, 0.576), 0.006, IRON)
	_box(dx, 0.872, 0.459, 0.094, 0.036, 0.008, BRASS)
	_box(dx, 0.872, 0.464, 0.082, 0.026, 0.008, RED)
	for side: int in [-1, 1]:
		var px: float = dx + float(side) * 0.056
		var lx: float = dx + float(side) * 0.14
		_box(px, 0.81, 0.44, 0.022, 0.18, 0.028, WOOD)
		_rod(Vector3(px, 0.872, 0.454), Vector3(dx, 0.848, 0.576), 0.006, IRON)
		_rod(Vector3(lx, 0.74, 0.515), Vector3(lx, 0.648, 0.515), 0.004, IRON)
		_rod(Vector3(lx, 0.632, 0.515), Vector3(lx, 0.65, 0.515), 0.026, BRASS, 0.007, 8)
		_box(lx, 0.614, 0.515, 0.024, 0.036, 0.028, LIGHT)

func _detail_townhouse() -> void:
	_box(0.0, 0.850, 0.265, 0.260, 0.130, 0.250, WOOD)
	_box(0.0, 0.862, 0.392, 0.230, 0.098, 0.012, CREAM)
	_box(0.0, 0.862, 0.399, 0.160, 0.074, 0.010, LIGHT)
	_box(0.0, 0.862, 0.405, 0.012, 0.076, 0.010, WOOD)
	_box(0.0, 0.866, 0.405, 0.162, 0.010, 0.006, WOOD)
	_box(0.0, 0.818, 0.405, 0.210, 0.014, 0.028, BRASS)
	_box(0.0, 0.913, 0.402, 0.280, 0.014, 0.030, WOOD)
	_quad(Vector3(-0.130, 0.914, 0.393), Vector3(0.130, 0.914, 0.393), Vector3(0.012, 0.956, 0.393), Vector3(-0.012, 0.956, 0.393), CREAM)
	for side_i: int in 2:
		var s: float = -1.0 if side_i == 0 else 1.0
		if s > 0.0: _quad(Vector3(0.162, 0.906, 0.430), Vector3(0.162, 0.906, 0.140), Vector3(0.0, 0.962, 0.040), Vector3(0.0, 0.962, 0.430), TILE)
		else: _quad(Vector3(0.0, 0.962, 0.430), Vector3(0.0, 0.962, 0.040), Vector3(-0.162, 0.906, 0.140), Vector3(-0.162, 0.906, 0.430), TILE)
		_rod(Vector3(0.0, 0.962, 0.428), Vector3(s * 0.164, 0.905, 0.428), 0.011, WOOD)
	_rod(Vector3(0.0, 0.964, 0.045), Vector3(0.0, 0.964, 0.440), 0.013, IRON)
	_rod(Vector3(0.0, 0.970, 0.438), Vector3(0.0, 0.996, 0.438), 0.010, BRASS, 0.004, 8)
	_rod(Vector3(-0.485, 0.711, 0.506), Vector3(0.490, 0.711, 0.506), 0.011, BRASS)
	_box(0.485, 0.696, 0.508, 0.030, 0.030, 0.028, BRASS)
	_rod(Vector3(0.485, 0.690, 0.506), Vector3(0.485, 0.642, 0.506), 0.010, IRON)
	_rod(Vector3(0.485, 0.642, 0.506), Vector3(0.485, 0.585, 0.331), 0.010, IRON)
	_rod(Vector3(0.485, 0.585, 0.331), Vector3(0.485, 0.035, 0.331), 0.010, IRON)
	_rod(Vector3(0.485, 0.035, 0.331), Vector3(0.485, 0.014, 0.395), 0.010, IRON, 0.014, 8)
	_box(0.468, 0.220, 0.331, 0.036, 0.016, 0.026, IRON)
	_box(0.468, 0.480, 0.331, 0.036, 0.016, 0.026, IRON)

func _detail_arcade() -> void:
	_box(0.0, 0.312, 0.483, 0.26, 0.078, 0.012, WOOD)
	_box(0.0, 0.312, 0.491, 0.22, 0.056, 0.006, CREAM)
	_box(0.0, 0.352, 0.487, 0.28, 0.01, 0.018, BRASS)
	_box(0.0, 0.272, 0.487, 0.28, 0.01, 0.018, BRASS)
	_box(0.0, 0.312, 0.4955, 0.024, 0.03, 0.005, RED)
	_box(0.0, 0.19, -0.26, 0.87, 0.022, 0.22, WOOD)
	_box(0.0, 0.19, -0.148, 0.874, 0.014, 0.01, BRASS)
	_box(0.0, 0.27, -0.34, 0.85, 0.144, 0.02, LIGHT)
	_box(0.0, 0.28, -0.325, 0.854, 0.014, 0.016, WOOD)
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		_box(s * 0.128, 0.312, 0.486, 0.012, 0.07, 0.014, BRASS)
		_box(s * 0.064, 0.312, 0.4955, 0.056, 0.012, 0.005, WOOD)
		_rod(Vector3(s * 0.43, 0.078, 0.39), Vector3(s * 0.43, 0.102, 0.39), 0.028, BRASS, 0.024, 10)
		_rod(Vector3(s * 0.438, 0.205, 0.396), Vector3(s * 0.469, 0.286, 0.445), 0.009, IRON, -1.0, 8)
		_box(s * 0.469, 0.281, 0.445, 0.026, 0.012, 0.024, BRASS)
		_box(s * 0.16, 0.27, -0.327, 0.022, 0.140, 0.014, WOOD)
		_rod(Vector3(s * 0.28, 0.199, -0.22), Vector3(s * 0.28, 0.244, -0.22), 0.022, BRASS, 0.014, 8)

func _detail_viaduct() -> void:
	var fb: float = float(bays)
	var rx: float = 0.46 / fb
	for i in bays:
		var cx: float = 0.92 * ((float(i) + 0.5) / fb - 0.5)
		_box(cx, 0.818, 0.0, minf(0.038, 0.18 / fb), 0.105, 0.92, CREAM)
		for k in 12:
			var a: float = PI * float(k) / 12.0
			var b: float = PI * float(k + 1) / 12.0
			var x0: float = cx + rx * cos(a)
			var x1: float = cx + rx * cos(b)
			var y0: float = 0.27 + 0.51 * sin(a)
			var y1: float = 0.27 + 0.51 * sin(b)
			var ox0: float = cx + clampf((rx + 0.010) * cos(a), -rx, rx)
			var ox1: float = cx + clampf((rx + 0.010) * cos(b), -rx, rx)
			var vc: Color = CREAM if k % 2 == 0 else CREAM.darkened(0.10)
			_quad(Vector3(x0, y0, 0.43), Vector3(x1, y1, 0.43), Vector3(x1, y1, -0.43), Vector3(x0, y0, -0.43), tint.darkened(0.14 + 0.08 * float(k % 2)))
			for side in [-1, 1]:
				var z: float = 0.436 * float(side)
				_quad(Vector3(x0, y0, z), Vector3(ox0, minf(0.844, 0.27 + 0.558 * sin(a)), z), Vector3(ox1, minf(0.844, 0.27 + 0.558 * sin(b)), z), Vector3(x1, y1, z), vc)
	for i in bays + 1:
		_box(0.92 * (float(i) / fb - 0.5), 0.50, 0.0, 0.024, 0.74, 0.91, IRON)
	_box(0.0, 0.858, 0.462, 0.994, 0.028, 0.072, IRON)
	_box(0.0, 0.955, 0.472, 0.996, 0.034, 0.052, RED)
	_rod(Vector3(-0.47, 0.985, -0.4), Vector3(0.47, 0.985, -0.4), 0.012, BRASS, -1, 8)

func _detail_fence() -> void:
	_box(0.0, 0.160, 0.0, 0.92, 0.044, 0.56, IRON)
	_box(0.0, 0.848, 0.0, 0.92, 0.032, 0.62, RED)
	_box(0.0, 0.821, 0.0, 0.92, 0.026, 0.50, JADE)
	for k: int in 2:
		var ex: float = -0.46 if k == 0 else 0.46
		_box(ex, 0.966, 0.34, 0.078, 0.022, 0.30, IRON)
		_rod(Vector3(ex, 0.972, 0.35), Vector3(ex, 1.0, 0.35), 0.024, BRASS, 0.013, 8)
	var gap: float = 0.92 / float(bays) - 0.071
	var mw: float = minf(0.036, gap * 0.36)
	var fw: float = minf(0.118, gap * 0.62)
	for i: int in bays:
		var cx: float = 0.92 * ((float(i) + 0.5) / float(bays) - 0.5)
		_box(cx, 0.497, 0.0, mw, 0.676, 0.54, IRON)
		if bays <= 4:
			_box(cx, 0.495, 0.0, fw, 0.215, 0.58, BRASS)
			_box(cx, 0.495, 0.0, fw * 0.68, 0.152, 0.63, JADE)
			_box(cx, 0.495, 0.0, fw * 0.24, 0.056, 0.68, RED)
		elif bays <= 8:
			_box(cx, 0.495, 0.0, fw, 0.160, 0.58, BRASS)

func _detail_pier() -> void:
	var timber: Color = WOOD.darkened(0.22)
	var fender_wood: Color = WOOD.darkened(0.28)
	var lacquer: Color = RED.darkened(0.16)
	_rod(Vector3(-0.33, 0.14, 0.32), Vector3(0.33, 0.74, 0.32), 0.017, IRON)
	_rod(Vector3(0.33, 0.14, 0.32), Vector3(-0.33, 0.74, 0.32), 0.017, IRON)
	_rod(Vector3(-0.33, 0.14, 0.32), Vector3(0.33, 0.14, 0.32), 0.019, IRON)
	_box(0.0, 0.44, 0.32, 0.075, 0.11, 0.052, BRASS)
	_box(0.0, 0.785, 0.32, 0.84, 0.12, 0.08, timber)
	_box(0.0, 0.795, 0.45, 0.92, 0.11, 0.068, lacquer)
	for i in 2:
		var sx: float = -0.33 if i == 0 else 0.33
		_rod(Vector3(sx, 0.22, -0.32), Vector3(sx, 0.22, 0.32), 0.016, IRON)
		_rod(Vector3(sx, 0.22, -0.32), Vector3(sx, 0.74, 0.32), 0.015, IRON)
		_box(sx, 0.785, 0.375, 0.078, 0.084, 0.13, IRON)
		_box(sx, 0.423, 0.47, 0.07, 0.846, 0.036, fender_wood)
		_rod(Vector3(sx, 0.14, 0.32), Vector3(sx, 0.14, 0.47), 0.018, IRON)
	_box(0.0, 0.795, 0.484, 0.168, 0.096, 0.012, BRASS)
	_box(0.0, 0.795, 0.491, 0.144, 0.076, 0.012, JADE)
	_box(0.33, 0.41, 0.491, 0.048, 0.56, 0.012, CREAM)
	for k in 3:
		var ty: float = 0.25 + float(k) * 0.16
		_box(0.33, ty, 0.496, 0.036, 0.05, 0.008, RED)
	_box(-0.33, 0.675, 0.486, 0.042, 0.022, 0.028, BRASS)
	_box(-0.33, 0.625, 0.487, 0.028, 0.088, 0.024, LIGHT)

func _detail_stair() -> void:
	var step_d: float = 1.0 / float(rows)
	var knee_off: float = 0.54 * step_d + 0.03
	var rail_h: float = 0.36 if rows == 1 else maxf(0.36, knee_off + 0.17)
	var post_h: float = rail_h + 0.04
	var y_bot: float = step_d + 0.02
	var z_bot: float = 0.5 - 0.5 * step_d
	var y_mid: float = (floor(float(rows) * 0.5) + 1.0) * step_d + 0.02
	var z_mid: float = 0.5 - (floor(float(rows) * 0.5) + 0.5) * step_d
	for s_i in 2:
		var x: float = -0.42 if s_i == 0 else 0.42
		var p_top: float = y_bot + post_h
		_rod(Vector3(x, y_bot, z_bot), Vector3(x, p_top, z_bot), 0.022, IRON, 0.018)
		_box(x, p_top + 0.015, z_bot, 0.068, 0.030, 0.068, BRASS)
		_box(x, p_top + 0.0775, z_bot, 0.050, 0.095, 0.050, LIGHT)
		_rod(Vector3(x, p_top + 0.125, z_bot), Vector3(x, p_top + 0.175, z_bot), 0.056, TILE, 0.008, 4)
		_rod(Vector3(x, p_top + 0.172, z_bot), Vector3(x, p_top + 0.210, z_bot), 0.010, BRASS, 0.002, 6)
		if rows > 1:
			_rod(Vector3(x, 1.02, -z_bot), Vector3(x, 1.02 + post_h, -z_bot), 0.022, IRON, 0.018)
			_rod(Vector3(x, 1.02 + post_h, -z_bot), Vector3(x, 1.075 + post_h, -z_bot), 0.028, JADE, 0.010, 6)
			_rod(Vector3(x, y_bot + rail_h, z_bot), Vector3(x, 1.02 + rail_h, -z_bot), 0.020, RED)
			_rod(Vector3(x, y_bot + knee_off, z_bot), Vector3(x, 1.02 + knee_off, -z_bot), 0.012, IRON)
			if rows >= 3:
				_rod(Vector3(x, y_mid, z_mid), Vector3(x, y_mid + rail_h, z_mid), 0.015, IRON)
				_rod(Vector3(x, y_bot + knee_off, z_bot), Vector3(x, y_mid + rail_h, z_mid), 0.010, BRASS)
				_rod(Vector3(x, y_mid + knee_off, z_mid), Vector3(x, 1.02 + rail_h, -z_bot), 0.010, BRASS)
			else:
				_rod(Vector3(x, y_bot + knee_off, z_bot), Vector3(x, 1.02 + rail_h, -z_bot), 0.010, BRASS)

func _detail_window() -> void:
	var z_rail: float = 0.425
	var y_lo: float = 0.14
	var y_hi: float = 0.265
	var y_mid: float = 0.2025
	var xs: Array[float] = _window_xs
	_box(0.0, 0.985, 0.476, 0.98, 0.026, 0.048, WOOD)
	_box(0.0, 0.942, 0.476, 0.076, 0.06, 0.026, BRASS)
	_box(0.0, 0.015, 0.476, 0.98, 0.026, 0.048, WOOD)
	_box(0.0, 0.058, 0.476, 0.068, 0.054, 0.026, BRASS)
	_rod(Vector3(-0.432, y_hi, z_rail), Vector3(0.432, y_hi, z_rail), 0.012, BRASS)
	_rod(Vector3(-0.432, y_lo, z_rail), Vector3(0.432, y_lo, z_rail), 0.009, IRON)
	for vx: float in xs:
		_rod(Vector3(vx, 0.082, z_rail), Vector3(vx, y_hi, z_rail), 0.008, IRON)
	for i: int in range(2):
		var s: float = -1.0 if i == 0 else 1.0
		_box(s * 0.355, 0.902, 0.418, 0.15, 0.028, 0.056, WOOD)
		_box(s * 0.416, 0.828, 0.418, 0.028, 0.12, 0.048, WOOD)
		_box(s * 0.384, 0.87, 0.418, 0.036, 0.036, 0.04, BRASS)
		_rod(Vector3(s * 0.295, 0.892, 0.418), Vector3(s * 0.412, 0.782, 0.418), 0.008, BRASS)
		_rod(Vector3(0.0, y_hi, z_rail), Vector3(s * 0.095, y_mid, z_rail), 0.008, BRASS)
		_rod(Vector3(s * 0.095, y_mid, z_rail), Vector3(0.0, y_lo, z_rail), 0.008, BRASS)
	_rod(Vector3(-0.095, y_mid, z_rail), Vector3(0.095, y_mid, z_rail), 0.007, BRASS)
	_box(0.0, y_mid, z_rail, 0.036, 0.044, 0.044, JADE)

func _detail_screen() -> void:
	_box(0.0, 0.021, 0.474, 0.86, 0.04, 0.036, IRON)
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		_box(0.0, 0.5 + s * 0.429, 0.472, 0.86, 0.018, 0.032, BRASS)
		_box(s * 0.43, 0.5, 0.444, 0.048, 0.062, 0.088, IRON)
		_box(0.0, 0.5 + s * 0.416, 0.448, 0.062, 0.048, 0.096, IRON)
		var hy: float = 0.5 + s * 0.22
		_box(-0.465, hy, 0.465, 0.06, 0.072, 0.06, IRON)
		_rod(Vector3(-0.496, hy - 0.052, 0.466), Vector3(-0.496, hy + 0.052, 0.466), 0.014, BRASS)
	_box(0.0, 0.5, 0.408, 0.87, 0.014, 0.036, BRASS)
	_box(0.0, 0.5, 0.408, 0.014, 0.842, 0.036, BRASS)
	_box(0.465, 0.28, 0.465, 0.056, 0.156, 0.06, IRON)
	for i: int in 2:
		var sy: float = -1.0 if i == 0 else 1.0
		_box(0.465, 0.28 + sy * 0.05, 0.494, 0.036, 0.022, 0.03, BRASS)
		for j: int in 2:
			var sx: float = -1.0 if j == 0 else 1.0
			_rod(Vector3(sx * 0.155, 0.5, 0.425), Vector3(0.0, 0.5 + sy * 0.155, 0.425), 0.013, BRASS)
	_rod(Vector3(0.465, 0.214, 0.506), Vector3(0.465, 0.346, 0.506), 0.01, BRASS)
	_box(0.0, 0.5, 0.405, 0.14, 0.14, 0.056, RED)
	_box(0.0, 0.5, 0.448, 0.092, 0.092, 0.044, JADE)
	_rod(Vector3(0.0, 0.5, 0.464), Vector3(0.0, 0.5, 0.496), 0.02, BRASS, 0.011)

func _detail_gate() -> void:
	_box(0.0, 0.958, 0.476, 0.50, 0.056, 0.028, RED)
	_box(0.0, 0.958, 0.492, 0.36, 0.032, 0.016, CREAM)
	for side in [-1.0, 1.0]:
		var sx: float = float(side)
		_box(0.0, 0.958 + sx * 0.030, 0.480, 0.54, 0.010, 0.042, BRASS)
		_box(sx * 0.260, 0.958, 0.480, 0.022, 0.072, 0.046, BRASS)
		for h in [0.24, 0.76]:
			var hy: float = float(h)
			_box(sx * 0.463, hy, 0.462, 0.062, 0.036, 0.024, IRON)
			var px: float = sx * 0.434
			_rod(Vector3(px, hy - 0.032, 0.476), Vector3(px, hy + 0.032, 0.476), 0.014, BRASS)
		var kx: float = sx * 0.085
		var p_l: Vector3 = Vector3(kx - 0.018, 0.482, 0.450)
		var p_r: Vector3 = Vector3(kx + 0.018, 0.482, 0.450)
		var b_l: Vector3 = Vector3(kx - 0.030, 0.422, 0.440)
		var b_r: Vector3 = Vector3(kx + 0.030, 0.422, 0.440)
		_rod(p_l, b_l, 0.0085, BRASS)
		_rod(p_r, b_r, 0.0085, BRASS)
		_rod(b_l, b_r, 0.0095, BRASS)
		_box(kx, 0.422, 0.418, 0.046, 0.020, 0.038, BRASS)
	_box(0.0, 0.405, 0.414, 0.096, 0.016, 0.028, BRASS)
	_box(0.0, 0.036, 0.475, 0.78, 0.044, 0.030, IRON)

func _detail_lightbox() -> void:
	_box(0.0, 1.016, 0.025, 1.03, 0.048, 1.01, IRON)
	_box(0.0, 0.978, 0.518, 1.04, 0.056, 0.04, IRON)
	_box(0.0, 0.944, 0.518, 1.01, 0.02, 0.026, BRASS)
	_box(0.0, 0.968, 0.54, 0.13, 0.098, 0.028, BRASS)
	_box(0.0, 0.968, 0.553, 0.106, 0.072, 0.014, RED)
	_rod(Vector3(0.0, 0.968, 0.555), Vector3(0.0, 0.968, 0.57), 0.02, JADE, 0.012)
	_box(0.0, 0.021, 0.492, 1.02, 0.038, 0.092, IRON)
	_rod(Vector3(-0.22, 0.058, 0.488), Vector3(0.22, 0.058, 0.488), 0.01, BRASS)
	for i: int in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var hx: float = side * 0.31
		_box(hx, 1.08, 0.02, 0.048, 0.092, 0.24, IRON)
		_rod(Vector3(hx - 0.042, 1.095, 0.02), Vector3(hx + 0.042, 1.095, 0.02), 0.016, BRASS)
		_box(hx, 0.938, 0.484, 0.038, 0.038, 0.064, IRON)
		_box(side * 0.22, 0.056, 0.474, 0.046, 0.052, 0.036, BRASS)
		for j: int in 2:
			var top: bool = j == 1
			var py: float = 0.9 if top else 0.1
			var ey: float = 0.8 if top else 0.2
			var ry: float = 0.92 if top else 0.08
			_box(side * 0.465, py, 0.462, 0.078, 0.11, 0.036, BRASS)
			_rod(Vector3(side * 0.435, ey, 0.415), Vector3(side * 0.37, ry, 0.415), 0.011, BRASS)

func _detail_shutter() -> void:
	_box(0.0, 0.50, 0.460, 0.864, 0.044, 0.020, WOOD)
	_box(0.0, 0.50, 0.470, 0.024, 0.840, 0.028, IRON)
	_box(0.0, 0.50, 0.476, 0.056, 0.068, 0.028, BRASS)
	_rod(Vector3(-0.044, 0.50, 0.492), Vector3(0.044, 0.50, 0.492), 0.008, RED, 0.008, 8)
	for i in 2:
		var ey: float = 0.024 if i == 0 else 0.976
		var by: float = 0.064 if i == 0 else 0.936
		var hy: float = 0.27 if i == 0 else 0.73
		_box(0.0, ey, 0.473, 0.858, 0.022, 0.024, IRON)
		_box(0.0, by, 0.474, 0.088, 0.032, 0.040, IRON)
		_rod(Vector3(0.0, by, 0.490), Vector3(0.0, by, 0.500), 0.009, BRASS, 0.006, 8)
		_box(-0.464, hy, 0.464, 0.068, 0.036, 0.024, IRON)
		_rod(Vector3(-0.491, hy - 0.028, 0.468), Vector3(-0.491, hy + 0.028, 0.468), 0.009, IRON, 0.009, 8)
		_rod(Vector3(-0.448, hy, 0.472), Vector3(-0.448, hy, 0.494), 0.008, BRASS, 0.006, 8)
	_box(-0.430, 0.50, 0.464, 0.064, 0.052, 0.022, IRON)
	_rod(Vector3(-0.448, 0.50, 0.472), Vector3(-0.448, 0.50, 0.492), 0.008, BRASS, 0.006, 8)
	_box(0.465, 0.50, 0.464, 0.064, 0.088, 0.022, IRON)
	_box(0.388, 0.50, 0.476, 0.024, 0.048, 0.026, IRON)
	_rod(Vector3(0.368, 0.50, 0.479), Vector3(0.490, 0.50, 0.479), 0.008, IRON, 0.008, 8)
	_rod(Vector3(0.468, 0.50, 0.482), Vector3(0.468, 0.50, 0.500), 0.011, BRASS, 0.008, 8)

func _detail_cabinet() -> void:
	_box(0.0, 0.990, 0.502, 1.004, 0.018, 0.012, BRASS)
	_box(0.0, 0.955, 0.505, 0.340, 0.046, 0.016, BRASS)
	_box(0.0, 0.955, 0.513, 0.300, 0.032, 0.008, RED)
	_box(0.0, 0.955, 0.517, 0.220, 0.012, 0.006, CREAM)
	_box(0.0, 0.150, 0.454, 0.966, 0.020, 0.014, BRASS)
	_box(0.0, 0.100, 0.402, 0.800, 0.044, 0.038, WOOD)
	_box(0.0, 0.072, 0.422, 0.120, 0.046, 0.014, RED)
	_rod(Vector3(0.0, 0.072, 0.426), Vector3(0.0, 0.072, 0.438), 0.017, JADE, 0.014, 8)
	var sides: Array[float] = _sides_f
	var leg_z: Array[float] = _cab_leg_z
	for sx: float in sides:
		_box(sx * 0.486, 0.955, 0.503, 0.032, 0.046, 0.014, BRASS)
		_rod(Vector3(sx * 0.402, 0.052, 0.402), Vector3(sx * 0.270, 0.092, 0.402), 0.015, WOOD, 0.012, 6)
		_box(sx * 0.466, 0.560, 0.0, 0.009, 0.068, 0.250, IRON)
		_rod(Vector3(sx * 0.466, 0.560, -0.075), Vector3(sx * 0.490, 0.560, -0.075), 0.010, BRASS, 0.010, 6)
		_rod(Vector3(sx * 0.466, 0.560, 0.075), Vector3(sx * 0.490, 0.560, 0.075), 0.010, BRASS, 0.010, 6)
		_rod(Vector3(sx * 0.490, 0.560, -0.095), Vector3(sx * 0.490, 0.560, 0.095), 0.010, BRASS, 0.010, 8)
		for lz: float in leg_z:
			var lx: float = sx * 0.435
			_rod(Vector3(lx, 0.002, lz), Vector3(lx, 0.036, lz), 0.046, BRASS, 0.0472, 8)

func _detail_chest() -> void:
	var signs: Array[float] = _sides_f
	for sx: float in signs:
		for sz: float in signs:
			_box(sx * 0.466, 0.968, sz * 0.466, 0.088, 0.084, 0.088, BRASS)
		var strap_x: float = sx * 0.31
		_box(strap_x, 1.007, 0.0, 0.056, 0.016, 1.012, BRASS)
		_box(strap_x, 0.962, 0.510, 0.062, 0.084, 0.022, BRASS)
		_box(strap_x, 0.960, -0.510, 0.066, 0.084, 0.022, IRON)
		_rod(Vector3(strap_x - 0.044, 0.994, -0.520), Vector3(strap_x + 0.044, 0.994, -0.520), 0.014, BRASS)
		_box(sx * 0.468, 0.630, 0.0, 0.022, 0.140, 0.340, IRON)
		for hz: float in signs:
			_rod(Vector3(sx * 0.474, 0.650, hz * 0.115), Vector3(sx * 0.520, 0.560, hz * 0.115), 0.012, IRON)
		_rod(Vector3(sx * 0.520, 0.560, -0.125), Vector3(sx * 0.520, 0.560, 0.125), 0.018, BRASS)
	_box(0.0, 0.963, 0.509, 0.172, 0.082, 0.020, BRASS)
	_rod(Vector3(-0.068, 0.963, 0.525), Vector3(0.068, 0.963, 0.525), 0.013, IRON)
	_box(0.0, 1.004, 0.0, 0.260, 0.012, 0.280, BRASS)
	_box(0.0, 1.009, 0.0, 0.200, 0.010, 0.200, JADE)

func _detail_settle() -> void:
	for i: int in 2:
		var sx: float = -0.435 if i == 0 else 0.435
		_rod(Vector3(sx, 0.18, -0.40), Vector3(sx, 0.18, 0.40), 0.020, WOOD)
		_box(sx, 0.355, 0.0, 0.042, 0.070, 0.80, WOOD)
		_rod(Vector3(sx, 0.44, 0.30), Vector3(sx, 0.655, 0.34), 0.026, WOOD)
		_rod(Vector3(sx, 0.665, -0.428), Vector3(sx, 0.655, 0.39), 0.032, WOOD, 0.028)
		_box(sx, 0.655, 0.396, 0.062, 0.062, 0.042, BRASS)
		_rod(Vector3(sx, 0.555, -0.413), Vector3(sx, 0.555, 0.321), 0.012, BRASS)
		var fx: float = -0.26 if i == 0 else 0.26
		_box(fx, 0.91, -0.408, 0.16, 0.018, 0.014, BRASS)
	_rod(Vector3(-0.435, 0.15, 0.40), Vector3(0.435, 0.15, 0.40), 0.022, WOOD)
	_rod(Vector3(-0.435, 0.15, -0.40), Vector3(0.435, 0.15, -0.40), 0.020, WOOD)
	_box(0.0, 0.15, 0.40, 0.44, 0.052, 0.052, BRASS)
	_box(0.0, 0.355, 0.40, 0.87, 0.064, 0.042, WOOD)
	_box(0.0, 0.355, 0.423, 0.15, 0.040, 0.014, BRASS)
	_box(0.0, 0.986, -0.45, 0.79, 0.022, 0.092, BRASS)
	_box(0.0, 0.91, -0.406, 0.26, 0.106, 0.028, BRASS)
	_box(0.0, 0.91, -0.394, 0.214, 0.072, 0.018, JADE)
	_box(0.0, 0.474, 0.03, 0.59, 0.034, 0.78, RED)
	_rod(Vector3(-0.298, 0.475, 0.42), Vector3(0.298, 0.475, 0.42), 0.018, CREAM)

func _detail_desk() -> void:
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		var lx: float = 0.435 * s
		for j: int in 2:
			var lz: float = -0.40 if j == 0 else 0.40
			_rod(Vector3(lx, 0.002, lz), Vector3(lx, 0.08, lz), 0.049, BRASS, 0.052)
		_rod(Vector3(lx, 0.22, -0.40), Vector3(lx, 0.22, 0.40), 0.022, WOOD)
		_box(0.22 * s, 0.83, 0.445, 0.26, 0.018, 0.012, BRASS)
		_rod(Vector3(0.43 * s, 1.052, -0.455), Vector3(0.43 * s, 1.125, -0.455), 0.013, BRASS, 0.015)
		_rod(Vector3(0.43 * s, 1.116, -0.455), Vector3(0.43 * s, 0.998, -0.22), 0.011, BRASS, 0.013)
	_rod(Vector3(-0.435, 0.22, -0.40), Vector3(0.435, 0.22, -0.40), 0.022, WOOD)
	_box(0.0, 1.027, -0.455, 0.92, 0.058, 0.045, WOOD)
	_rod(Vector3(-0.44, 1.116, -0.455), Vector3(0.44, 1.116, -0.455), 0.012, BRASS)
	_box(0.0, 1.005, 0.12, 0.56, 0.014, 0.50, JADE)
	_box(-0.02, 1.016, 0.13, 0.24, 0.012, 0.32, CREAM)
	_box(-0.02, 1.029, 0.02, 0.19, 0.018, 0.042, BRASS)
	_box(-0.34, 1.015, -0.30, 0.092, 0.034, 0.155, BRASS)
	_rod(Vector3(-0.34, 1.028, -0.30), Vector3(-0.34, 1.24, -0.30), 0.011, BRASS, 0.009)
	_rod(Vector3(-0.34, 1.232, -0.30), Vector3(-0.265, 1.278, -0.195), 0.009, BRASS, 0.008)
	_box(-0.25, 1.285, -0.18, 0.155, 0.046, 0.175, JADE)
	_box(-0.25, 1.258, -0.18, 0.132, 0.016, 0.145, LIGHT)
	_box(0.345, 1.015, -0.22, 0.115, 0.034, 0.27, RED)

func _detail_bookcase() -> void:
	var sides: Array[float] = _sides_f
	var step: float = 0.74 / float(rows)
	var rail_lift: float = minf((step - 0.05) * 0.22, 0.055)
	_box(0.0, 0.964, 0.504, 0.88, 0.036, 0.012, RED)
	_box(0.0, 0.964, 0.512, 0.24, 0.052, 0.016, BRASS)
	_box(0.0, 0.964, 0.518, 0.19, 0.036, 0.010, JADE)
	_box(0.0, 1.012, 0.36, 0.36, 0.028, 0.20, WOOD)
	_box(0.0, 0.104, 0.402, 0.82, 0.038, 0.042, RED)
	_box(0.0, 0.103, 0.425, 0.11, 0.030, 0.014, BRASS)
	for s: float in sides:
		_box(s * 0.47, 0.964, 0.504, 0.068, 0.058, 0.028, BRASS)
		_box(s * 0.335, 0.911, 0.420, 0.135, 0.038, 0.044, WOOD)
		_rod(Vector3(s * 0.392, 0.838, 0.422), Vector3(s * 0.292, 0.906, 0.422), 0.012, BRASS)
		for sz: float in sides:
			_rod(Vector3(s * 0.435, 0.002, sz * 0.4), Vector3(s * 0.435, 0.055, sz * 0.4), 0.046, BRASS, 0.048, 8)
	for i: int in range(rows):
		var ry: float = 0.212 + step * float(i) + rail_lift
		_rod(Vector3(-0.41, ry, 0.398), Vector3(0.41, ry, 0.398), 0.005, BRASS)

func _detail_crate() -> void:
	var hasp_x: float = 0.33
	var plate_x: float = 0.464
	var grip_x: float = 0.489
	for i: int in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		var bx: float = sx * hasp_x
		_box(bx, 1.008, 0.481, 0.044, 0.018, 0.064, BRASS)
		_box(bx, 0.942, 0.504, 0.04, 0.124, 0.014, BRASS)
		_box(bx, 0.902, 0.494, 0.024, 0.032, 0.05, IRON)
		_box(sx * plate_x, 0.68, 0.0, 0.012, 0.11, 0.34, IRON)
		_rod(Vector3(sx * 0.466, 0.68, -0.11), Vector3(sx * grip_x, 0.65, -0.11), 0.012, IRON, 0.01)
		_rod(Vector3(sx * 0.466, 0.68, 0.11), Vector3(sx * grip_x, 0.65, 0.11), 0.012, IRON, 0.01)
		_rod(Vector3(sx * grip_x, 0.65, -0.125), Vector3(sx * grip_x, 0.65, 0.125), 0.011, BRASS, 0.011)
		_box(sx * 0.465, 0.28, 0.0, 0.022, 0.068, 0.74, WOOD)
	_box(0.0, 0.54, 0.452, 0.38, 0.34, 0.016, RED)
	_box(0.0, 0.54, 0.462, 0.32, 0.28, 0.01, CREAM)
	_box(0.0, 0.632, 0.468, 0.24, 0.036, 0.008, IRON)
	_box(0.092, 0.505, 0.468, 0.056, 0.13, 0.008, RED)
	_box(-0.044, 0.515, 0.468, 0.152, 0.03, 0.008, IRON)
	_box(0.0, 1.003, 0.34, 0.072, 0.01, 0.33, CREAM)
	_box(0.0, 1.01, 0.31, 0.052, 0.008, 0.076, RED)
	_box(0.0, 0.968, 0.503, 0.068, 0.076, 0.008, CREAM)

func _detail_flywheel() -> void:
	var c: Vector3 = Vector3(0.0, 0.5, 0.0)
	_rod(c + Vector3(0.0, 0.0, -0.05), c + Vector3(0.0, 0.0, 0.06), 0.19, IRON, -1.0, 16)
	_rod(c + Vector3(0.0, 0.0, 0.082), c + Vector3(0.0, 0.0, 0.175), 0.142, IRON, -1.0, 6)
	_box(0.0, 0.612, 0.295, 0.04, 0.032, 0.27, BRASS)
	_rod(c + Vector3(0.0, 0.0, 0.405), c + Vector3(0.0, 0.0, 0.468), 0.128, BRASS, -1.0, 12)
	_rod(c + Vector3(0.0, 0.0, -0.175), c + Vector3(0.0, 0.0, -0.072), 0.132, IRON, -1.0, 8)
	for i: int in 6:
		var ba: float = (float(i) + 0.5) * TAU / 6.0
		var bp: Vector3 = c + Vector3(cos(ba), sin(ba), 0.0) * 0.17
		_rod(bp + Vector3(0.0, 0.0, 0.05), bp + Vector3(0.0, 0.0, 0.092), 0.014, BRASS, -1.0, 6)
	for k: int in 5:
		var a0: float = PI - 0.78 + 0.312 * float(k) - 0.025
		var a1: float = PI - 0.78 + 0.312 * float(k + 1) + 0.025
		_rod(c + Vector3(cos(a0), sin(a0), 0.0) * 0.356, c + Vector3(cos(a1), sin(a1), 0.0) * 0.356, 0.060 - float(k) * 0.0012, RED, -1.0, 10)
	for j: int in 2:
		var side: float = -1.0 if j == 0 else 1.0
		var cd: Vector3 = Vector3(cos(PI + side * 0.78), sin(PI + side * 0.78), 0.0)
		var pp: Vector3 = c + Vector3(cos(PI + side * 0.38), sin(PI + side * 0.38), 0.0) * 0.356
		_rod(c + cd * 0.288, c + cd * 0.445, 0.066, BRASS, -1.0, 8)
		_rod(pp + Vector3(0.0, 0.0, 0.042), pp + Vector3(0.0, 0.0, 0.094), 0.022, BRASS, -1.0, 6)
	_rod(Vector3(0.33, 0.5, -0.052), Vector3(0.33, 0.5, 0.084), 0.054, IRON, -1.0, 12)
	_rod(Vector3(0.33, 0.5, 0.076), Vector3(0.33, 0.5, 0.165), 0.035, BRASS, -1.0, 12)
	_rod(Vector3(0.33, 0.5, 0.155), Vector3(0.33, 0.5, 0.44), 0.029, WOOD, 0.024, 12)
	_rod(Vector3(0.33, 0.5, 0.432), Vector3(0.33, 0.5, 0.472), 0.031, BRASS, 0.02, 12)

func _detail_cable_drum() -> void:
	var hub: Vector3 = Vector3(0.0, 0.5, 0.0)
	_rod(hub + Vector3(0.0, 0.0, 0.43), hub + Vector3(0.0, 0.0, 0.468), 0.27, IRON, 0.255, 16)
	_rod(hub + Vector3(0.0, 0.0, -0.468), hub + Vector3(0.0, 0.0, -0.43), 0.255, IRON, 0.27, 16)
	_box(0.0, 0.835, 0.44, 0.165, 0.1, 0.02, BRASS)
	_box(0.0, 0.835, 0.449, 0.135, 0.072, 0.02, RED)
	for i: int in range(6):
		var a: float = TAU * float(i) / 6.0
		var bp: Vector3 = hub + Vector3(cos(a) * 0.228, sin(a) * 0.228, 0.0)
		_rod(bp + Vector3(0.0, 0.0, 0.462), bp + Vector3(0.0, 0.0, 0.484), 0.016, BRASS, -1, 6)
	for i: int in range(4):
		var a: float = TAU * (float(i) / 4.0 + 5.0 / 48.0)
		var dir: Vector3 = Vector3(cos(a), sin(a), 0.0)
		var tp: Vector3 = hub + dir * 0.42
		_rod(hub + dir * 0.25 + Vector3(0.0, 0.0, 0.443), hub + dir * 0.478 + Vector3(0.0, 0.0, 0.443), 0.02, IRON, 0.018, 4)
		_rod(tp + Vector3(0.0, 0.0, -0.458), tp + Vector3(0.0, 0.0, 0.486), 0.015, IRON, -1, 8)
		_rod(tp + Vector3(0.0, 0.0, 0.452), tp + Vector3(0.0, 0.0, 0.474), 0.025, BRASS, -1, 6)
	var tail_a: Vector3 = Vector3(cos(1.05) * 0.372, 0.5 + sin(1.05) * 0.372, -0.22)
	var tail_b: Vector3 = Vector3(cos(1.25) * 0.372, 0.5 + sin(1.25) * 0.372, 0.18)
	var lead: Vector3 = tail_b - tail_a
	_rod(tail_a, tail_b, 0.024, tint, -1, 10)
	_rod(tail_a + lead * 0.78, tail_b + lead * 0.06, 0.031, BRASS, -1, 10)

func _detail_valve() -> void:
	_rod(Vector3(0.0, 0.5, -0.11), Vector3(0.0, 0.5, 0.06), 0.155, IRON, 0.132, 16)
	_rod(Vector3(0.0, 0.5, 0.05), Vector3(0.0, 0.5, 0.145), 0.148, BRASS, -1, 8)
	_rod(Vector3(0.0, 0.5, 0.14), Vector3(0.0, 0.5, 0.235), 0.126, IRON, -1, 16)
	for k: int in 8:
		var sx: float = -1.0 if (k & 1) == 0 else 1.0
		var sy: float = -1.0 if (k & 2) == 0 else 1.0
		var sz: float = -1.0 if (k & 4) == 0 else 1.0
		_rod(Vector3(sx * 0.395, 0.5 + sy * 0.14, -0.21 + sz * 0.14), Vector3(sx * 0.505, 0.5 + sy * 0.14, -0.21 + sz * 0.14), 0.024, IRON, -1, 6)
	_rod(Vector3(0.0, 0.5, 0.395), Vector3(0.0, 0.5, 0.422), 0.144, IRON, -1, 16)
	_rod(Vector3(0.0, 0.5, 0.418), Vector3(0.0, 0.5, 0.478), 0.136, BRASS, -1, 6)
	_rod(Vector3(0.0, 0.5, 0.475), Vector3(0.0, 0.5, 0.508), 0.088, RED, 0.068, 16)
	_rod(Vector3(0.0, 0.5, 0.504), Vector3(0.0, 0.5, 0.516), 0.042, CREAM, -1, 12)
	_rod(Vector3(0.0, 0.635, -0.21), Vector3(0.0, 0.688, -0.21), 0.056, BRASS, -1, 6)
	_rod(Vector3(0.0, 0.682, -0.21), Vector3(0.0, 0.742, -0.21), 0.028, BRASS, -1, 10)
	_rod(Vector3(0.0, 0.815, -0.258), Vector3(0.0, 0.815, -0.162), 0.098, BRASS, -1, 20)
	_rod(Vector3(0.0, 0.815, -0.166), Vector3(0.0, 0.815, -0.156), 0.082, CREAM, -1, 20)
	var ang: float = sin(curve) * 0.45 + 0.65
	var dial: Vector3 = Vector3(0.0, 0.815, -0.153)
	var dir: Vector3 = Vector3(cos(ang), sin(ang), 0.0)
	_rod(dial - dir * 0.018, dial + dir * 0.064, 0.009, RED, 0.004, 6)
	_rod(Vector3(0.0, 0.815, -0.16), Vector3(0.0, 0.815, -0.14), 0.016, BRASS, -1, 8)
	_rod(Vector3(0.0, 0.365, -0.21), Vector3(0.0, 0.245, -0.21), 0.042, BRASS, 0.032, 6)
	_rod(Vector3(0.0, 0.255, -0.21), Vector3(0.0, 0.195, -0.175), 0.024, IRON, 0.017, 10)
	_rod(Vector3(-0.088, 0.295, -0.21), Vector3(0.088, 0.295, -0.21), 0.015, RED, -1, 8)

func _detail_vase() -> void:
	# Twin brass scroll ear handles with pinned hanging rings and front/back shoulder medallions.
	for side_i in 2:
		var s: float = -1.0 if side_i == 0 else 1.0
		var p0: Vector3 = Vector3(s * 0.155, 0.950, 0.0)
		var p1: Vector3 = Vector3(s * 0.280, 0.965, 0.0)
		var p2: Vector3 = Vector3(s * 0.395, 0.905, 0.0)
		var p3: Vector3 = Vector3(s * 0.426, 0.815, 0.0)
		var p4: Vector3 = Vector3(s * 0.382, 0.720, 0.0)
		_rod(p0, p1, 0.024, BRASS, 0.022, 8)
		_rod(p1, p2, 0.022, BRASS, 0.020, 8)
		_rod(p2, p3, 0.020, BRASS, 0.022, 8)
		_rod(p3, p4, 0.022, BRASS, 0.028, 8)
		_rod(Vector3(s * 0.422, 0.815, 0.0), Vector3(s * 0.458, 0.815, 0.0), 0.017, BRASS, 0.013, 6)
		var rc: Vector3 = Vector3(s * 0.452, 0.783, 0.0)
		for k in 6:
			var a0: float = TAU * (float(k) + 0.5) / 6.0
			var a1: float = TAU * (float(k) + 1.5) / 6.0
			var r0: Vector3 = rc + Vector3(0.0, 0.037 * cos(a0), 0.056 * sin(a0))
			var r1: Vector3 = rc + Vector3(0.0, 0.037 * cos(a1), 0.056 * sin(a1))
			_rod(r0, r1, 0.011, BRASS, -1.0, 6)
		var mn: Vector3 = Vector3(0.0, 0.10, s * 0.13).normalized()
		var mp: Vector3 = Vector3(0.0, 0.645, s * 0.448)
		_rod(mp - mn * 0.028, mp + mn * 0.016, 0.052, BRASS, 0.042, 8)

func _detail_urn() -> void:
	# Stepped wood lid with iron batten, rivets, brass crown, and jade finial
	_rod(Vector3(0.0, 0.985, 0.0), Vector3(0.0, 1.028, 0.0), 0.292, WOOD, 0.258, 12)
	_box(0.0, 1.026, 0.0, 0.496, 0.020, 0.046, IRON)
	_rod(Vector3(0.0, 1.024, 0.0), Vector3(0.0, 1.050, 0.0), 0.128, BRASS, 0.094, 10)
	_rod(Vector3(0.0, 1.046, 0.0), Vector3(0.0, 1.092, 0.0), 0.056, JADE, 0.022, 8)
	# Twin riveted brass ear-handles seated on neck band and upper belly
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		_rod(Vector3(s * 0.195, 1.030, 0.0), Vector3(s * 0.195, 1.044, 0.0), 0.016, BRASS, 0.012, 6)
		_box(s * 0.324, 0.90, 0.0, 0.044, 0.046, 0.072, BRASS)
		_box(s * 0.451, 0.742, 0.0, 0.046, 0.054, 0.078, BRASS)
		_rod(Vector3(s * 0.332, 0.90, 0.0), Vector3(s * 0.442, 0.892, 0.0), 0.018, BRASS, 0.015, 8)
		_rod(Vector3(s * 0.434, 0.898, 0.0), Vector3(s * 0.480, 0.814, 0.0), 0.015, BRASS, 0.020, 8)
		_rod(Vector3(s * 0.480, 0.824, 0.0), Vector3(s * 0.480, 0.746, 0.0), 0.019, BRASS, 0.016, 8)
		_rod(Vector3(s * 0.482, 0.748, 0.0), Vector3(s * 0.454, 0.742, 0.0), 0.016, BRASS, 0.018, 8)
	# Front (+Z) brass-framed red lacquer ward nameplate with jade cabochon
	_box(0.0, 0.705, 0.462, 0.124, 0.104, 0.052, BRASS)
	_box(0.0, 0.705, 0.469, 0.092, 0.072, 0.046, RED)
	_box(0.0, 0.749, 0.474, 0.134, 0.014, 0.042, BRASS)
	_box(0.0, 0.661, 0.474, 0.134, 0.014, 0.042, BRASS)
	_rod(Vector3(0.0, 0.705, 0.488), Vector3(0.0, 0.705, 0.499), 0.020, JADE, 0.016, 8)

func _detail_kettle() -> void:
	var sa: Vector3 = Vector3(0.23, 0.25, 0.0)
	var sd: Vector3 = Vector3(0.23, 0.31, 0.0)
	var sdir: Vector3 = sd.normalized()
	var snrm: Vector3 = Vector3(-sdir.y, sdir.x, 0.0)
	var hinge: Vector3 = sa + sd * 0.94 + snrm * 0.054
	var fspan: Vector3 = -snrm * cos(1.65) + sdir * sin(1.65)
	var fnrm: Vector3 = sdir * cos(1.65) + snrm * sin(1.65)
	var fctr: Vector3 = hinge + fspan * 0.044
	_rod(sa + sd * 0.46, sa + sd * 0.53, 0.081, BRASS, 0.077, 10)
	_rod(sa + sd * 0.86, sa + sd * 0.97, 0.057, BRASS, 0.053, 10)
	_rod(hinge - Vector3(0.0, 0.0, 0.048), hinge + Vector3(0.0, 0.0, 0.048), 0.011, IRON, -1.0, 6)
	_rod(fctr - fnrm * 0.008, fctr + fnrm * 0.008, 0.048, BRASS, -1.0, 10)
	_rod(hinge, hinge - sdir * 0.046 + snrm * 0.024, 0.010, BRASS, 0.007, 6)
	for i in 2:
		var s: float = -1.0 if i == 0 else 1.0
		_rod(Vector3(s * 0.298, 0.468, 0.036), Vector3(s * 0.275, 0.518, 0.036), 0.015, BRASS, 0.013, 6)
		_rod(Vector3(s * 0.298, 0.468, -0.036), Vector3(s * 0.275, 0.518, -0.036), 0.015, BRASS, 0.013, 6)
		_rod(Vector3(s * 0.275, 0.518, -0.056), Vector3(s * 0.275, 0.518, 0.056), 0.010, IRON, -1.0, 6)
		var p6: Vector3 = Vector3(s * 0.28 * cos(PI * 6.0 / 16.0), 0.42 + 0.55 * sin(PI * 6.0 / 16.0), 0.0)
		var p7: Vector3 = Vector3(s * 0.28 * cos(PI * 7.0 / 16.0), 0.42 + 0.55 * sin(PI * 7.0 / 16.0), 0.0)
		var top_pt: Vector3 = Vector3(0.0, 0.97, 0.0)
		_rod(p6.lerp(p7, 0.45), p6.lerp(p7, 0.96), 0.035, BRASS, -1.0, 8)
		_rod(p7.lerp(top_pt, 0.04), p7.lerp(top_pt, 0.96), 0.030, CREAM.darkened(0.32), -1.0, 8)
	_rod(Vector3(0.0, 0.692, 0.0), Vector3(0.0, 0.720, 0.0), 0.058, BRASS, 0.042, 10)
	_rod(Vector3(0.0, 0.718, 0.0), Vector3(0.0, 0.748, 0.0), 0.040, JADE, 0.062, 10)
	_rod(Vector3(0.0, 0.748, 0.0), Vector3(0.0, 0.782, 0.0), 0.062, JADE, 0.026, 10)
	_rod(Vector3(0.0, 0.780, 0.0), Vector3(0.0, 0.802, 0.0), 0.024, BRASS, 0.008, 8)
	var vp: Vector3 = Vector3(-0.09, 0.62, 0.12)
	var vn: Vector3 = Vector3(-0.036, 0.16, 0.048).normalized()
	_rod(vp - vn * 0.014, vp + vn * 0.018, 0.022, BRASS, -1.0, 8)
	_rod(vp, vp + vn * 0.021, 0.012, IRON, -1.0, 8)
	_box(0.0, 0.382, 0.314, 0.144, 0.094, 0.044, BRASS)
	_box(0.0, 0.382, 0.320, 0.116, 0.068, 0.040, RED)
	_box(0.0, 0.382, 0.341, 0.020, 0.048, 0.008, BRASS)

func _detail_barrel() -> void:
	var clasp: Color = IRON.darkened(0.15)
	var hoop_ys: Array[float] = _barrel_hoop_ys
	var hoop_zs: Array[float] = _barrel_hoop_zs
	for i in 3:
		_box(0.0, hoop_ys[i], hoop_zs[i], 0.068, 0.034, 0.024, clasp)
	_rod(Vector3(0.0, 0.200, 0.415), Vector3(0.0, 0.200, 0.452), 0.038, IRON, 0.030, 8)
	_rod(Vector3(0.0, 0.200, 0.442), Vector3(0.0, 0.200, 0.484), 0.019, BRASS, 0.016, 8)
	_rod(Vector3(0.0, 0.202, 0.478), Vector3(0.0, 0.155, 0.478), 0.015, BRASS, 0.011, 8)
	_rod(Vector3(0.0, 0.204, 0.472), Vector3(0.0, 0.256, 0.472), 0.012, BRASS, 0.010, 8)
	_rod(Vector3(-0.044, 0.252, 0.472), Vector3(0.044, 0.252, 0.472), 0.009, BRASS, -1.0, 8)
	_box(0.0, 0.670, 0.464, 0.120, 0.150, 0.044, RED)
	_box(0.0, 0.664, 0.476, 0.082, 0.104, 0.026, CREAM)
	_box(0.0, 0.634, 0.486, 0.032, 0.024, 0.018, RED.darkened(0.08))
	_rod(Vector3(0.0, 0.730, 0.472), Vector3(0.0, 0.730, 0.493), 0.009, BRASS, 0.007, 8)
	for side_idx in 2:
		var s: float = -1.0 if side_idx == 0 else 1.0
		_box(s * 0.436, 0.840, 0.0, 0.038, 0.088, 0.128, IRON)
		_rod(Vector3(s * 0.486, 0.802, -0.056), Vector3(s * 0.486, 0.802, 0.056), 0.011, IRON, -1.0, 8)
		_rod(Vector3(s * 0.442, 0.858, -0.048), Vector3(s * 0.486, 0.802, -0.048), 0.010, IRON, -1.0, 6)
		_rod(Vector3(s * 0.442, 0.858, 0.048), Vector3(s * 0.486, 0.802, 0.048), 0.010, IRON, -1.0, 6)
	_box(0.0, 1.004, 0.0, 0.720, 0.020, 0.088, WOOD.darkened(0.18))
	_rod(Vector3(-0.150, 0.992, 0.150), Vector3(-0.150, 1.014, 0.150), 0.070, IRON, 0.062, 10)
	_rod(Vector3(-0.150, 0.996, 0.150), Vector3(-0.150, 1.025, 0.150), 0.048, CREAM.darkened(0.45), 0.042, 8)
	_rod(Vector3(-0.150, 1.020, 0.150), Vector3(-0.150, 1.030, 0.150), 0.030, RED, 0.026, 8)

func _detail_beacon() -> void:
	for k: int in 4:
		var a: float = PI * 0.25 + float(k) * PI * 0.5
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		_rod(d * 0.49 + Vector3.UP * 0.788, d * 0.162 + Vector3.UP * 0.942, 0.021, BRASS, 0.015, 6)
		_rod(d * 0.455 + Vector3.UP * 0.778, d * 0.555 + Vector3.UP * 0.835, 0.021, BRASS, 0.008, 6)
		_box(d.x * 0.495, 0.0365, d.z * 0.495, 0.105, 0.069, 0.105, IRON)
	for i: int in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		_rod(Vector3(sx * 0.36, 0.675, 0.0), Vector3(sx * 0.455, 0.615, 0.0), 0.016, BRASS, 0.016, 6)
		_rod(Vector3(sx * 0.455, 0.621, 0.0), Vector3(sx * 0.455, 0.169, 0.0), 0.020, BRASS, 0.020, 6)
		_rod(Vector3(sx * 0.455, 0.175, 0.0), Vector3(sx * 0.365, 0.120, 0.0), 0.016, BRASS, 0.016, 6)
		_rod(Vector3(sx * 0.145, 0.135, 0.343), Vector3(sx * 0.145, 0.665, 0.328), 0.016, BRASS, 0.016, 6)
	_box(0.0, 0.545, 0.382, 0.34, 0.032, 0.136, RED)
	_box(0.0, 0.255, 0.372, 0.33, 0.026, 0.104, BRASS)
	_rod(Vector3(0.0, 0.924, 0.0), Vector3(0.0, 0.962, 0.0), 0.188, BRASS, 0.148, 8)
	_rod(Vector3(0.0, 0.958, 0.0), Vector3(0.0, 0.992, 0.0), 0.144, RED, 0.090, 8)

func _detail_pendant() -> void:
	_box(0.0, 0.912, 0.0, 0.36, 0.030, 0.36, IRON)
	_box(0.0, 0.980, 0.0, 0.28, 0.028, 0.044, BRASS)
	_box(0.0, 0.030, 0.0, 0.33, 0.032, 0.33, BRASS)
	_box(0.0, 0.014, 0.0, 0.29, 0.024, 0.29, RED)
	for i: int in range(4):
		var a: float = PI * (0.25 + 0.5 * float(i))
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		_rod(d * 0.230 + Vector3.UP * 0.900, d * 0.390 + Vector3.UP * 0.800, 0.020, BRASS, 0.014, 6)
		_rod(d * 0.382 + Vector3.UP * 0.802, d * 0.475 + Vector3.UP * 0.848, 0.014, BRASS, 0.009, 6)
		_rod(d * 0.455 + Vector3.UP * 0.838, d * 0.455 + Vector3.UP * 0.728, 0.010, RED, 0.018, 6)
		_rod(d * 0.215 + Vector3.UP * 0.038, d * 0.422 + Vector3.UP * 0.278, 0.016, BRASS, 0.014, 6)
		_rod(d * 0.440 + Vector3.UP * 0.652, d * 0.440 + Vector3.UP * 0.708, 0.018, JADE, 0.018, 6)

func _detail_bollard() -> void:
	for i: int in 2:
		var sx: float = -1.0 if i == 0 else 1.0
		_rod(Vector3(sx * 0.28, 0.62, 0.0), Vector3(sx * 0.335, 0.62, 0.0), 0.046, BRASS, -1.0, 8)
		_rod(Vector3(sx * 0.32, 0.62, 0.0), Vector3(sx * 0.445, 0.62, 0.0), 0.031, IRON, 0.028, 8)
		_rod(Vector3(sx * 0.43, 0.62, 0.0), Vector3(sx * 0.478, 0.62, 0.0), 0.038, BRASS, 0.018, 8)
	_box(0.0, 0.575, 0.335, 0.068, 0.046, 0.11, IRON)
	_rod(Vector3(0.0, 0.575, 0.382), Vector3(0.0, 0.575, 0.402), 0.02, BRASS, 0.012, 8)
	var rx: float = 0.11
	var ry: float = 0.0445
	var cy: float = 0.575 - ry
	for k: int in 8:
		var a0: float = TAU * float(k) / 8.0 + PI * 0.5
		var a1: float = TAU * float(k + 1) / 8.0 + PI * 0.5
		var p0: Vector3 = Vector3(rx * cos(a0), cy + ry * sin(a0), 0.365)
		var p1: Vector3 = Vector3(rx * cos(a1), cy + ry * sin(a1), 0.365)
		_rod(p0, p1, 0.014, BRASS, -1.0, 6)
	_box(0.0, 0.305, 0.312, 0.21, 0.165, 0.056, BRASS)
	_box(0.0, 0.305, 0.336, 0.165, 0.132, 0.016, RED)
	_box(0.0, 0.305, 0.345, 0.115, 0.024, 0.008, CREAM)
	_rod(Vector3(0.0, 0.98, 0.0), Vector3(0.0, 0.995, 0.0), 0.264, BRASS, 0.142, 12)
	for j: int in 4:
		var ang: float = TAU * float(j) / 4.0
		var dx: float = cos(ang)
		var dz: float = sin(ang)
		_rod(Vector3(dx * 0.438, 0.79, dz * 0.438), Vector3(dx * 0.446, 0.872, dz * 0.446), 0.016, BRASS, -1.0, 6)

func _detail_street_lamp() -> void:
	_rod(Vector3(0.0, 0.240, 0.0), Vector3(0.0, 0.252, 0.0), 0.118, BRASS, 0.116, 8)
	_rod(Vector3(0.0, 0.338, 0.0), Vector3(0.0, 0.350, 0.0), 0.112, BRASS, 0.110, 8)
	_box(0.0, 0.295, 0.063, 0.160, 0.094, 0.126, IRON)
	_box(0.0, 0.295, 0.129, 0.136, 0.076, 0.010, BRASS)
	_box(0.0, 0.295, 0.135, 0.114, 0.064, 0.008, IRON)
	_rod(Vector3(-0.060, 0.268, 0.136), Vector3(-0.060, 0.322, 0.136), 0.008, BRASS, 0.008, 6)
	_rod(Vector3(0.038, 0.295, 0.135), Vector3(0.038, 0.295, 0.152), 0.012, BRASS, 0.007, 6)
	_rod(Vector3(0.0, 0.598, 0.0), Vector3(0.0, 0.622, 0.0), 0.092, IRON, 0.092, 8)
	_rod(Vector3(-0.360, 0.610, 0.0), Vector3(0.360, 0.610, 0.0), 0.012, IRON, 0.012, 8)
	var sides: Array[float] = _sides_f
	for s: float in sides:
		_rod(Vector3(s * 0.348, 0.610, 0.0), Vector3(s * 0.405, 0.610, 0.0), 0.025, BRASS, 0.010, 8)
		_rod(Vector3(s * 0.060, 0.555, 0.0), Vector3(s * 0.138, 0.576, 0.0), 0.010, IRON, 0.010, 6)
		_rod(Vector3(s * 0.138, 0.576, 0.0), Vector3(s * 0.220, 0.610, 0.0), 0.010, IRON, 0.010, 6)
	for k: int in range(4):
		var a: float = PI * 0.25 + PI * 0.5 * float(k)
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		_rod(d * 0.052 + Vector3.UP * 0.640, d * 0.212 + Vector3.UP * 0.702, 0.010, IRON, 0.010, 6)
	_rod(Vector3(0.272, 0.610, 0.0), Vector3(0.272, 0.584, 0.0), 0.005, BRASS, 0.005, 6)
	_rod(Vector3(0.318, 0.610, 0.0), Vector3(0.318, 0.584, 0.0), 0.005, BRASS, 0.005, 6)
	_box(0.295, 0.562, 0.0, 0.090, 0.048, 0.012, BRASS)
	_box(0.295, 0.562, 0.0, 0.072, 0.038, 0.018, RED)
	_rod(Vector3(0.295, 0.540, 0.0), Vector3(0.295, 0.514, 0.0), 0.014, JADE, 0.006, 6)
