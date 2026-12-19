@tool
extends "res://world/structure/StreetWorkshop.gd"

func _construct(kind: String) -> void:
	match kind:
		"Cedar": _make_cedar()
		"Maple": _make_maple()
		"Oak": _make_oak()
		"ReedBamboo": _make_reed_bamboo()
		"MossRock": _make_moss_rock()
		"GardenStone": _make_garden_stone()
		"Chrysanthemum": _make_chrysanthemum()
		"Yew": _make_yew()
		_: push_error("Unknown member: " + kind)

func _make_cedar() -> void:
	var bcount: int = maxi(3, bays + 1)
	var bark: Color = WOOD.darkened(0.24)
	var b_tc: Array[Vector3] = []
	var b_rd: Array[Vector3] = []
	_drum(0.0, 0.022, 0.165, 10, TILE.darkened(0.30))
	_drum(0.016, 0.068, 0.072, 10, bark.darkened(0.14))
	for i in range(rows + 3):
		var s0: float = float(i) / float(rows + 3)
		var s1: float = float(i + 1) / float(rows + 3)
		_rod(Vector3(curve * 0.14 * sin(s0 * PI * 1.15), lerpf(0.016, 0.90, s0), curve * 0.12 * sin(s0 * PI * 0.85)), Vector3(curve * 0.14 * sin(s1 * PI * 1.15), lerpf(0.016, 0.90, s1), curve * 0.12 * sin(s1 * PI * 0.85)), lerpf(0.056, 0.010, s0), bark, lerpf(0.056, 0.010, s1), 6)
	_rod(Vector3(curve * 0.14 * sin(PI * 1.15), 0.90, curve * 0.12 * sin(PI * 0.85)), Vector3(curve * 0.14 * sin(PI * 1.15), 0.968, curve * 0.12 * sin(PI * 0.85)), 0.010, bark, 0.002, 5)
	for k in range((rows + 2) * bcount):
		var tf: float = float(k - k % bcount) / float((rows + 1) * bcount)
		var tc: Vector3 = Vector3(curve * 0.14 * sin((lerpf(0.22, 0.84, tf) - 0.016) / 0.884 * PI * 1.15), lerpf(0.22, 0.84, tf), curve * 0.12 * sin((lerpf(0.22, 0.84, tf) - 0.016) / 0.884 * PI * 0.85))
		var rd: Vector3 = Vector3(cos(float(k % bcount) * TAU / float(bcount) + float(k - k % bcount) / float(bcount) * 1.28), 0.0, sin(float(k % bcount) * TAU / float(bcount) + float(k - k % bcount) / float(bcount) * 1.28))
		var bl: float = 0.075 + 0.250 * pow(1.0 - tf, 0.78)
		b_tc.append(tc)
		b_rd.append(rd)
		for fi in range(4):
			var fd: Vector3 = (rd + Vector3(-rd.z, 0.0, rd.x) * ((float(fi) - 1.5) * 0.35)).normalized()
			_leaf(tc + rd * (bl * (0.26 + 0.18 * float(fi % 2))) + Vector3(0.0, (-bl * 0.14 + 0.016 * tf) * (0.48 + 0.34 * float(fi % 2)) + 0.008 + 0.010 * float(fi % 2), 0.0), tc + rd * (bl * (0.26 + 0.18 * float(fi % 2))) + fd * bl * (0.48 + 0.14 * (1.0 - absf(float(fi) - 1.5) * 0.31)) + Vector3(0.0, (-bl * 0.14 + 0.016 * tf) * (0.48 + 0.34 * float(fi % 2)) + (0.028 if fi == 1 or fi == 2 else 0.002), 0.0), Vector3(-fd.z, 0.0, fd.x) * (0.042 + 0.048 * (1.0 - tf)) + Vector3(0.0, 0.012 if fi % 2 == 0 else -0.012, 0.0), JADE.darkened(0.32).lerp(tint, 0.12).lerp(JADE, 0.35 * float(fi % 2) + 0.18 * tf))
	for ai in range(5):
		_leaf(Vector3(curve * 0.14 * sin(PI * 1.15), 0.918, curve * 0.12 * sin(PI * 0.85)), Vector3(curve * 0.14 * sin(PI * 1.15) + cos(float(ai) * 1.2566) * 0.055, 0.972, curve * 0.12 * sin(PI * 0.85) + sin(float(ai) * 1.2566) * 0.055), Vector3(-sin(float(ai) * 1.2566) * 0.022, 0.0, cos(float(ai) * 1.2566) * 0.022), JADE.lerp(tint, 0.14))
	_cut()
	for ki in range(6):
		_rod(Vector3(cos(float(ki) * TAU / 6.0) * 0.152, 0.014, sin(float(ki) * TAU / 6.0) * 0.152), Vector3(cos(float(ki) * TAU / 6.0) * 0.152, 0.072, sin(float(ki) * TAU / 6.0) * 0.152), 0.009, IRON.darkened(0.12), 0.008, 4)
		_rod(Vector3(cos(float(ki) * TAU / 6.0) * 0.152, 0.058, sin(float(ki) * TAU / 6.0) * 0.152), Vector3(cos(float(ki + 1) * TAU / 6.0) * 0.152, 0.058, sin(float(ki + 1) * TAU / 6.0) * 0.152), 0.007, IRON.darkened(0.12), 0.007, 4)
	for ri in range(bcount):
		var rr: Vector3 = Vector3(cos(float(ri) * TAU / float(bcount) + 0.35), 0.0, sin(float(ri) * TAU / float(bcount) + 0.35))
		_rod(Vector3(rr.x * 0.036, 0.145, rr.z * 0.036), Vector3(rr.x * 0.132, 0.008, rr.z * 0.132), 0.022, bark, 0.007, 5)
		_rod(Vector3(rr.x * 0.054, 0.020, rr.z * 0.054), Vector3(curve * 0.107 + rr.x * 0.044, 0.23, curve * 0.072 + rr.z * 0.044), 0.008, bark.darkened(0.28), 0.005, 4)
	for k in range(b_tc.size()):
		var mid: Vector3 = b_tc[k] + b_rd[k] * ((0.075 + 0.250 * pow(1.0 - float(k - k % bcount) / float((rows + 1) * bcount), 0.78)) * 0.54) + Vector3(0.0, -(0.075 + 0.250 * pow(1.0 - float(k - k % bcount) / float((rows + 1) * bcount), 0.78)) * 0.14 + 0.016 * float(k - k % bcount) / float((rows + 1) * bcount), 0.0)
		_rod(b_tc[k], mid, lerpf(0.016, 0.007, float(k - k % bcount) / float((rows + 1) * bcount)), bark, lerpf(0.010, 0.005, float(k - k % bcount) / float((rows + 1) * bcount)), 4)
		_rod(mid, b_tc[k] + b_rd[k] * (0.075 + 0.250 * pow(1.0 - float(k - k % bcount) / float((rows + 1) * bcount), 0.78)) + Vector3(0.0, -(0.075 + 0.250 * pow(1.0 - float(k - k % bcount) / float((rows + 1) * bcount), 0.78)) * 0.03 + 0.022 * float(k - k % bcount) / float((rows + 1) * bcount) + 0.016, 0.0), lerpf(0.010, 0.005, float(k - k % bcount) / float((rows + 1) * bcount)), bark, 0.003, 4)
		_rod(mid, mid + (b_rd[k] * 0.72 + Vector3(-b_rd[k].z, 0.0, b_rd[k].x) * 0.58) * ((0.075 + 0.250 * pow(1.0 - float(k - k % bcount) / float((rows + 1) * bcount), 0.78)) * 0.44) + Vector3(0.0, 0.012, 0.0), lerpf(0.007, 0.004, float(k - k % bcount) / float((rows + 1) * bcount)), bark, 0.002, 3)
		_rod(mid, mid + (b_rd[k] * 0.72 - Vector3(-b_rd[k].z, 0.0, b_rd[k].x) * 0.58) * ((0.075 + 0.250 * pow(1.0 - float(k - k % bcount) / float((rows + 1) * bcount), 0.78)) * 0.44) + Vector3(0.0, 0.012, 0.0), lerpf(0.007, 0.004, float(k - k % bcount) / float((rows + 1) * bcount)), bark, 0.002, 3)
	_cut()
	_drum(0.056, 0.070, 0.075, 10, BRASS)
	_box(0.0, 0.040, 0.135, 0.068, 0.040, 0.018, WOOD.lerp(RED, 0.25))
	for ki in range(6):
		_rod(Vector3(cos(float(ki) * TAU / 6.0) * 0.152, 0.070, sin(float(ki) * TAU / 6.0) * 0.152), Vector3(cos(float(ki) * TAU / 6.0) * 0.152, 0.088, sin(float(ki) * TAU / 6.0) * 0.152), 0.011, BRASS, 0.003, 4)
	for k in range(b_tc.size()):
		var mid: Vector3 = b_tc[k] + b_rd[k] * ((0.075 + 0.250 * pow(1.0 - float(k - k % bcount) / float((rows + 1) * bcount), 0.78)) * 0.54) + Vector3(0.0, -(0.075 + 0.250 * pow(1.0 - float(k - k % bcount) / float((rows + 1) * bcount), 0.78)) * 0.14 + 0.016 * float(k - k % bcount) / float((rows + 1) * bcount), 0.0)
		_leaf(b_tc[k].lerp(mid, 0.62) + Vector3(0.0, 0.014, 0.0), b_tc[k].lerp(mid, 0.62) + (b_rd[k] + Vector3(-b_rd[k].z, 0.0, b_rd[k].x) * 0.34).normalized() * ((0.075 + 0.250 * pow(1.0 - float(k - k % bcount) / float((rows + 1) * bcount), 0.78)) * 0.44) + Vector3(0.0, 0.038, 0.0), Vector3(-b_rd[k].z, 0.0, b_rd[k].x) * (0.026 + 0.032 * (1.0 - float(k - k % bcount) / float((rows + 1) * bcount))) + Vector3(0.0, 0.010, 0.0), CREAM.lerp(JADE, 0.56).lerp(tint, 0.18))
		_leaf(b_tc[k].lerp(mid, 0.62) + Vector3(0.0, 0.014, 0.0), b_tc[k].lerp(mid, 0.62) + (b_rd[k] - Vector3(-b_rd[k].z, 0.0, b_rd[k].x) * 0.34).normalized() * ((0.075 + 0.250 * pow(1.0 - float(k - k % bcount) / float((rows + 1) * bcount), 0.78)) * 0.44) + Vector3(0.0, 0.038, 0.0), Vector3(-b_rd[k].z, 0.0, b_rd[k].x) * (0.026 + 0.032 * (1.0 - float(k - k % bcount) / float((rows + 1) * bcount))) + Vector3(0.0, -0.010, 0.0), CREAM.lerp(JADE, 0.56).lerp(tint, 0.18))
		if k % 2 == 0:
			_rod(b_tc[k].lerp(mid, 0.52) + Vector3(0.0, 0.002, 0.0), b_tc[k].lerp(mid, 0.52) + Vector3(0.0, 0.034 + 0.010 * (1.0 - float(k - k % bcount) / float((rows + 1) * bcount)), 0.0), 0.011, WOOD.lerp(RED, 0.32), 0.004, 5)

func _make_maple() -> void:
	var n:int = bays + 2
	var lean:float = 0.035 + curve * 0.16
	var bark:Color = WOOD.darkened(0.32)
	var fork:Vector3 = Vector3(lean * 0.65, 0.37, lean * 0.35)
	_drum(0.0, 0.03, 0.145, 10, bark.darkened(0.22))
	_drum(0.025, 0.072, 0.088, 10, bark)
	for s:int in range(4):
		_rod(Vector3(lean * 0.65 * (float(s) * 0.25) * (float(s) * 0.25) + sin(float(s) * 0.25 * PI) * lean * 0.35, 0.05 + 0.32 * float(s) * 0.25, lean * 0.35 * float(s) * 0.25), Vector3(lean * 0.65 * (float(s + 1) * 0.25) * (float(s + 1) * 0.25) + sin(float(s + 1) * 0.25 * PI) * lean * 0.35, 0.05 + 0.32 * float(s + 1) * 0.25, lean * 0.35 * float(s + 1) * 0.25), 0.068 - 0.03 * float(s) * 0.25, bark, 0.068 - 0.03 * float(s + 1) * 0.25, 10)
	for i:int in range(n):
		var ang:float = float(i) * TAU / float(n) + 0.35
		var mid:Vector3 = fork + Vector3(cos(ang) * (0.12 + 0.025 * sin(float(i) * 2.1)), 0.15 + 0.055 * sin(float(i) * 2.3), sin(ang) * (0.12 + 0.025 * sin(float(i) * 2.1)))
		_rod(fork, mid, 0.032, bark, 0.02, 8)
		for f:int in range(2):
			var fa:float = ang + float(f * 2 - 1) * 0.44
			var tip:Vector3 = mid + Vector3(cos(fa) * (0.125 - 0.04 * float(f)), 0.11 + 0.16 * float(f) + 0.035 * cos(float(i) * 1.9), sin(fa) * (0.125 - 0.04 * float(f)))
			_rod(mid, tip, 0.018, bark, 0.008, 6)
			for j in 16:
				var angle := fa + j * 2.4
				var dir := Vector3(cos(angle), 0, sin(angle))
				var point := mid.lerp(tip, .7 + .1 * (j % 4))
				_leaf(point, point + dir * (.12 + .045 * sin(j)) + Vector3.UP * (.02 + .08 * cos(3.8*j)), dir.cross(Vector3.UP) * .047, tint.lightened(.065 * (j % 5)))
			for k:int in range(5):
				_leaf(tip + Vector3(0.0, float(k) * 0.002, 0.0), tip + Vector3(cos(fa + float(k - 2) * 0.52) * 0.082 * (1.0 - absf(float(k - 2)) * 0.15), float(k) * 0.002 - 0.014 - 0.004 * absf(float(k - 2)), sin(fa + float(k - 2) * 0.52) * 0.082 * (1.0 - absf(float(k - 2)) * 0.15)), Vector3(-sin(fa + float(k - 2) * 0.52), 0.0, cos(fa + float(k - 2) * 0.52)) * (0.024 * (1.0 - absf(float(k - 2)) * 0.15)), JADE.lerp(tint, 0.22) if f == 0 else JADE.lightened(0.22).lerp(LIGHT, 0.15))
	_cut()
	for c:int in range(8):
		_rod(Vector3(cos(float(c) * TAU / 8.0) * 0.215, 0.02, sin(float(c) * TAU / 8.0) * 0.215), Vector3(cos(float(c + 1) * TAU / 8.0) * 0.215, 0.02, sin(float(c + 1) * TAU / 8.0) * 0.215), 0.02, CREAM.darkened(0.24), 0.02, 6)
		_rod(Vector3(cos(float(c) * TAU / 8.0) * 0.085, 0.018, sin(float(c) * TAU / 8.0) * 0.085), Vector3(cos(float(c) * TAU / 8.0) * 0.205, 0.018, sin(float(c) * TAU / 8.0) * 0.205), 0.006, IRON, 0.006, 4)
	var pt:Vector3 = fork + Vector3(cos(0.35) * 0.12, 0.15, sin(0.35) * 0.12)
	var pb:Vector3 = Vector3(pt.x, 0.0, pt.z).normalized() * 0.29 + Vector3(0.0, 0.024, 0.0)
	_box(pb.x, 0.012, pb.z, 0.056, 0.024, 0.056, CREAM.darkened(0.24))
	_rod(pb, pt - Vector3(0.0, 0.014, 0.0), 0.015, WOOD.darkened(0.1), 0.012, 6)
	for sd:int in range(2):
		_rod(pb.lerp(pt - Vector3(0.0, 0.014, 0.0), 0.88), pt + Vector3(0.022 * float(sd * 2 - 1) * sin(0.35), 0.016, -0.022 * float(sd * 2 - 1) * cos(0.35)), 0.009, WOOD.darkened(0.1), 0.007, 5)
	for i:int in range(n):
		var ang:float = float(i) * TAU / float(n) + 0.35
		_rod(Vector3(lean * 0.22 + cos(ang) * 0.038, 0.11, lean * 0.065 + sin(ang) * 0.038), Vector3(cos(ang) * 0.175, 0.01, sin(ang) * 0.175), 0.022, bark, 0.009, 6)
		var mid:Vector3 = fork + Vector3(cos(ang) * (0.12 + 0.025 * sin(float(i) * 2.1)), 0.15 + 0.055 * sin(float(i) * 2.3), sin(ang) * (0.12 + 0.025 * sin(float(i) * 2.1)))
		for r:int in range(rows):
			var tw:Vector3 = mid + Vector3(cos(ang + float(r - 1) * 0.56 + 0.16) * 0.135, 0.03 + 0.09 * float(r) / float(max(rows, 1)), sin(ang + float(r - 1) * 0.56 + 0.16) * 0.135)
			_rod(mid, tw, 0.011, bark, 0.005, 5)
			for k:int in range(5):
				_leaf(tw + Vector3(0.0, float(k) * 0.002, 0.0), tw + Vector3(cos(ang + float(r - 1) * 0.56 + 0.16 + float(k - 2) * 0.5) * 0.072 * (1.0 - absf(float(k - 2)) * 0.16), float(k) * 0.002 - 0.014, sin(ang + float(r - 1) * 0.56 + 0.16 + float(k - 2) * 0.5) * 0.072 * (1.0 - absf(float(k - 2)) * 0.16)), Vector3(-sin(ang + float(r - 1) * 0.56 + 0.16 + float(k - 2) * 0.5), 0.0, cos(ang + float(r - 1) * 0.56 + 0.16 + float(k - 2) * 0.5)) * (0.02 * (1.0 - absf(float(k - 2)) * 0.16)), JADE.darkened(0.28) if r == 0 else JADE.lerp(tint, 0.16))
	_cut()
	for c:int in range(8):
		_rod(Vector3(cos(float(c) * TAU / 8.0) * 0.215, 0.034, sin(float(c) * TAU / 8.0) * 0.215), Vector3(cos(float(c) * TAU / 8.0) * 0.215, 0.048, sin(float(c) * TAU / 8.0) * 0.215), 0.011, BRASS, 0.008, 6)
	_rod(Vector3(lean * 0.492, 0.2, lean * 0.165), Vector3(lean * 0.542, 0.225, lean * 0.193), 0.056, IRON, 0.054, 10)
	_box(lean * 0.518, 0.212, lean * 0.178 + 0.057, 0.044, 0.036, 0.01, BRASS.lerp(WOOD, 0.35))
	for i:int in range(n):
		var op:Vector3 = fork + Vector3(cos(float(i) * TAU / float(n) + 0.35) * (0.12 + 0.025 * sin(float(i) * 2.1)), 0.15 + 0.055 * sin(float(i) * 2.3), sin(float(i) * TAU / float(n) + 0.35) * (0.12 + 0.025 * sin(float(i) * 2.1))) + Vector3(cos(float(i) * TAU / float(n) + 0.79) * 0.085, 0.27 + 0.035 * cos(float(i) * 1.9), sin(float(i) * TAU / float(n) + 0.79) * 0.085)
		for k:int in range(5):
			_leaf(op + Vector3(0.0, float(k) * 0.002 + 0.005, 0.0), op + Vector3(cos(float(i) * TAU / float(n) + 0.79 + float(k - 2) * 0.48) * 0.068 * (1.0 - absf(float(k - 2)) * 0.16), float(k) * 0.002 + 0.028, sin(float(i) * TAU / float(n) + 0.79 + float(k - 2) * 0.48) * 0.068 * (1.0 - absf(float(k - 2)) * 0.16)), Vector3(-sin(float(i) * TAU / float(n) + 0.79 + float(k - 2) * 0.48), 0.0, cos(float(i) * TAU / float(n) + 0.79 + float(k - 2) * 0.48)) * 0.018, RED.lerp(WOOD, 0.25).lerp(tint, 0.2) if i % 2 == 0 else JADE.lightened(0.28).lerp(LIGHT, 0.18))
		_leaf(op, op + Vector3(cos(float(i) * TAU / float(n) + 0.35) * 0.032, -0.056, sin(float(i) * TAU / float(n) + 0.35) * 0.032), Vector3(-sin(float(i) * TAU / float(n) + 0.35), 0.0, cos(float(i) * TAU / float(n) + 0.35)) * 0.014, RED.lerp(BRASS, 0.38))
		_leaf(op + Vector3(0.0, -0.002, 0.0), op + Vector3(cos(float(i) * TAU / float(n) + 0.35) * -0.022, -0.054, sin(float(i) * TAU / float(n) + 0.35) * -0.022), Vector3(-sin(float(i) * TAU / float(n) + 0.35), 0.0, cos(float(i) * TAU / float(n) + 0.35)) * 0.014, RED.lerp(BRASS, 0.38))

func _make_oak() -> void:
	var bark: Color = WOOD.darkened(0.32)
	var leaf_d: Color = JADE.darkened(0.42).lerp(WOOD, 0.14)
	var leaf_m: Color = JADE.darkened(0.20).lerp(tint, 0.14)
	var limbs: int = clampi(bays + 2, 4, 8)
	var lean: float = 0.018 + curve * 0.14
	var fork: Vector3 = Vector3(sin(PI * 1.15) * lean, 0.44, -0.025 * curve)
	var apex: Vector3 = fork + Vector3(-lean * 0.2, 0.34, 0.01)
	var tips: Array[Vector3] = []
	var angs: Array[float] = []
	_drum(0.0, 0.020, 0.202, 8, WOOD.darkened(0.48))
	_drum(0.008, 0.058, 0.098, 8, bark)
	for i: int in range(5):
		var t0: float = float(i) * 0.2
		_rod(Vector3(sin(t0 * PI * 1.15) * lean, t0 * 0.44, -0.025 * curve * t0), Vector3(sin(minf(1.02, t0 + 0.225) * PI * 1.15) * lean, minf(1.02, t0 + 0.225) * 0.44, -0.025 * curve * minf(1.02, t0 + 0.225)), lerpf(0.088, 0.048, t0), bark, lerpf(0.088, 0.048, minf(t0 + 0.225, 1.0)), 8)
		_rod(Vector3(sin(0.2875 * PI) * lean, 0.11, -0.00625 * curve), Vector3(cos(float(i) * TAU / 5.0 + 0.28) * 0.172, 0.014, sin(float(i) * TAU / 5.0 + 0.28) * 0.165), 0.034, bark, 0.014, 6)
	_rod(fork - Vector3(0.0, 0.03, 0.0), apex, 0.042, bark, 0.020, 7)
	_rod(apex - Vector3(0.0, 0.02, 0.0), apex + Vector3(0.0, 0.06, 0.0), 0.125, leaf_d, 0.138, 8)
	_rod(apex + Vector3(0.0, 0.055, 0.0), apex + Vector3(0.0, 0.125, 0.0), 0.132, leaf_m, 0.055, 8)
	for i: int in range(limbs):
		var ang: float = float(i) * TAU / float(limbs) + 0.96 + sin(float(i) * 2.1) * 0.14
		var p2: Vector3 = fork + Vector3(cos(ang) * (0.265 + 0.055 * sin(float(i) * 2.7 + 0.5)), 0.205 + 0.05 * cos(float(i) * 1.9), sin(ang) * (0.265 + 0.055 * sin(float(i) * 2.7 + 0.5)) * 0.94)
		tips.append(p2)
		angs.append(ang)
		_rod(fork - Vector3(0.0, 0.032, 0.0), fork.lerp(p2, 0.56) + Vector3(0.0, 0.036, 0.0), 0.034, bark, 0.024, 7)
		_rod(fork.lerp(p2, 0.56) + Vector3(0.0, 0.028, 0.0), p2, 0.025, WOOD.darkened(0.14), 0.014, 6)
		_rod(p2 - Vector3(0.0, 0.022, 0.0), p2 + Vector3(0.0, 0.038, 0.0), 0.098, leaf_d, 0.116, 7)
		_rod(p2 + Vector3(0.0, 0.032, 0.0), p2 + Vector3(0.0, 0.092, 0.0), 0.112, leaf_m, 0.048, 7)
	_cut()
	for i: int in range(8):
		var a0: float = float(i) * TAU / 8.0 + 0.19
		_rod(Vector3(cos(a0) * 0.214, 0.022 - 0.001 * float(i % 2), sin(a0) * 0.214), Vector3(cos(a0 + TAU / 8.0) * 0.214, 0.022 - 0.001 * float(i % 2), sin(a0 + TAU / 8.0) * 0.214), 0.022 - 0.001 * float(i % 2), CREAM.darkened(0.26).lerp(IRON, 0.18), 0.022 - 0.001 * float(i % 2), 6)
		if i % 2 == 0:
			_rod(Vector3(cos(a0) * 0.214, 0.0, sin(a0) * 0.214), Vector3(cos(a0) * 0.214, 0.068, sin(a0) * 0.214), 0.014, IRON, 0.014, 6)
	for i: int in range(limbs):
		var sp: Vector3 = fork.lerp(tips[i], 0.56) + Vector3(-sin(angs[i]), 0.0, cos(angs[i])) * (0.105 if i % 2 == 0 else -0.105) + Vector3(0.0, 0.088, 0.0)
		_rod(fork.lerp(tips[i], 0.56) + Vector3(0.0, 0.028, 0.0), sp, 0.018, WOOD.darkened(0.14), 0.009, 5)
		_rod(sp - Vector3(0.0, 0.015, 0.0), sp + Vector3(0.0, 0.048, 0.0), 0.078, leaf_d, 0.042, 6)
	_cut()
	var bp: Vector3 = Vector3(sin(0.575 * PI) * lean, 0.22, -0.0125 * curve)
	_rod(bp, bp + Vector3(0.0, 0.024, 0.0), 0.073, IRON, 0.073, 10)
	_box(bp.x, 0.232, bp.z + 0.076, 0.048, 0.032, 0.014, BRASS)
	for i: int in range(limbs):
		_rod(tips[i] + Vector3(0.0, -0.012, 0.0), tips[i] + Vector3(0.0, -0.052, 0.0), 0.011, BRASS.darkened(0.28), 0.005, 5)
		_leaf(apex + Vector3(0.0, 0.088, 0.0), apex + Vector3(cos(angs[i]) * 0.132, 0.145, sin(angs[i]) * 0.132), Vector3(-sin(angs[i]), 0.0, cos(angs[i])) * 0.054, JADE.lerp(CREAM, 0.24).lerp(tint, 0.14))
		if i < 4:
			_rod(Vector3(cos(float(i) * PI * 0.5 + 0.19) * 0.214, 0.066, sin(float(i) * PI * 0.5 + 0.19) * 0.214), Vector3(cos(float(i) * PI * 0.5 + 0.19) * 0.214, 0.088, sin(float(i) * PI * 0.5 + 0.19) * 0.214), 0.018, BRASS, 0.004, 6)
		for r: int in range(clampi(rows, 1, 5) + 2):
			var ld: Vector3 = Vector3(cos(angs[i] + (float(r) - float(clampi(rows, 1, 5) + 1) * 0.5) * 0.78), 0.24 + 0.22 * float(r % 2), sin(angs[i] + (float(r) - float(clampi(rows, 1, 5) + 1) * 0.5) * 0.78)).normalized()
			_leaf(tips[i] + Vector3(0.0, 0.055, 0.0) + ld * 0.022, tips[i] + Vector3(0.0, 0.055, 0.0) + ld * 0.118, ld.cross(Vector3.UP).normalized() * 0.050, leaf_m if r % 2 == 0 else JADE.lerp(CREAM, 0.24).lerp(tint, 0.14))

func _make_reed_bamboo() -> void:
	var node_c: Color = CREAM.lerp(JADE, 0.46).lerp(tint, 0.1)
	var leaf_a: Color = JADE.darkened(0.26).lerp(tint, 0.12)
	var leaf_b: Color = JADE.lightened(0.16).lerp(CREAM, 0.26).lerp(tint, 0.15)
	var joints: Array[Vector3] = []
	var dirs: Array[Vector3] = []
	var outs: Array[Vector3] = []
	var twigs: Array[Vector3] = []
	var touts: Array[Vector3] = []
	_drum(0.0, 0.048, 0.23, 12, WOOD.darkened(0.55))
	_drum(0.036, 0.068, 0.16, 10, JADE.darkened(0.45).lerp(WOOD.darkened(0.4), 0.35))
	for i: int in range(bays):
		for j: int in range(rows):
			var u: float = 0.0 if bays <= 1 else float(i) / float(bays - 1) - 0.5
			var v: float = 0.0 if rows <= 1 else float(j) / float(rows - 1) - 0.5
			var bx: float = u * 0.25 + sin(float(i) * 2.1 + float(j) * 3.7) * 0.024
			var bz: float = v * 0.21 + cos(float(i) * 2.7 + float(j) * 1.9) * 0.024 - 0.02
			var out: Vector3 = Vector3(0.0, 0.0, 1.0) if Vector2(bx, bz + 0.02).length() < 0.01 else Vector3(bx, 0.0, bz + 0.02).normalized()
			var h: float = 0.82 - absf(u) * 0.2 - maxf(v, 0.0) * 0.24 + sin(float(i) * 3.3 + float(j) * 2.1) * 0.06
			var prev: Vector3 = Vector3(bx, 0.02, bz)
			for k: int in range(1, 5):
				var t: float = float(k) * 0.25
				var nxt: Vector3 = Vector3(bx, 0.02 + h * t, bz) + out * ((0.055 + curve * 0.24) * t * t) + Vector3(-out.z, 0.0, out.x) * ((0.012 if k % 2 == 0 else -0.012) * (1.0 - t * 0.35))
				_rod(prev, nxt, lerpf(0.021, 0.007, t - 0.25), WOOD.lerp(JADE, 0.48 + t * 0.52).lerp(tint, t * 0.22), lerpf(0.021, 0.007, t), 6)
				if k < 4:
					joints.append(nxt)
					dirs.append((nxt - prev).normalized())
					outs.append((out + Vector3(-out.z, 0.0, out.x) * (0.45 if k % 2 == 0 else -0.45)).normalized())
				prev = nxt
			twigs.append(prev)
			touts.append(out)
	_cut()
	for n: int in range(joints.size()):
		var rn: float = lerpf(0.021, 0.007, float(n % 3 + 1) * 0.25)
		_rod(joints[n] - dirs[n] * 0.008, joints[n] + dirs[n] * 0.008, rn * 1.38, node_c, rn * 1.24, 5)
		if n % 3 >= 1:
			var te: Vector3 = joints[n] + (outs[n] * 0.72 + Vector3.UP * 0.68).normalized() * (0.068 + 0.016 * float(n % 2))
			_rod(joints[n], te, rn * 0.5, JADE.darkened(0.16).lerp(tint, 0.18), rn * 0.25, 4)
			twigs.append(te)
			touts.append(outs[n])
	_cut()
	for s: int in range(3):
		var a: float = float(s) * 2.0944 + 0.45
		_rod(Vector3(cos(a) * 0.145, 0.02, sin(a) * 0.125 - 0.02), Vector3(cos(a) * 0.167, 0.15 + float(s % 2) * 0.055, sin(a) * 0.147 - 0.02), 0.014, node_c.lerp(WOOD, 0.3), 0.003, 5)
		_box(cos(a + 0.95) * 0.19, 0.017, sin(a + 0.95) * 0.165 - 0.02, 0.052, 0.034, 0.044, IRON.lerp(WOOD, 0.3))
	for m: int in range(twigs.size()):
		for l: int in range(-1, 2):
			_leaf(twigs[m], twigs[m] + (touts[m] * 0.86 + Vector3(-touts[m].z, 0.0, touts[m].x) * float(l) * 0.55 + Vector3.DOWN * (0.22 + curve * 0.44)).normalized() * (0.12 + 0.018 * (1.0 - absf(float(l)))), (Vector3(-touts[m].z, 0.0, touts[m].x) + Vector3.UP * (0.25 + 0.15 * float(l))).normalized() * 0.022, leaf_a.lerp(leaf_b, 0.35 + 0.3 * float(l + 1)))

func _make_moss_rock() -> void:
	var stone: Color = TILE.lerp(CREAM, 0.22).lerp(tint, 0.28)
	var wet: Color = TILE.lerp(IRON, 0.34).lerp(tint, 0.20)
	var moss: Color = JADE.lerp(CREAM, 0.12).lerp(tint, 0.16)
	var grass: Color = JADE.lerp(LIGHT, 0.24).lerp(WOOD, 0.10)
	var bow: float = curve * 0.26
	var nb: int = maxi(bays, 1)
	var nr: int = maxi(rows, 1)
	_drum(0.0, 0.11, 0.43, 24, wet)
	_drum(0.09, 0.19, 0.35, 20, stone)
	_drum(0.17, 0.25, 0.24, 16, stone.lerp(moss, 0.28))
	_rod(Vector3(-0.22, 0.12, -0.06), Vector3(-0.18, 0.68, -0.02 + bow * 0.35), 0.16, stone, 0.10, 12)
	_rod(Vector3(-0.18, 0.56, -0.02 + bow * 0.35), Vector3(-0.15, 0.88, -0.06), 0.11, moss.lerp(stone, 0.38), 0.06, 10)
	_rod(Vector3(0.23, 0.12, 0.02 + bow * 0.25), Vector3(0.20, 0.58, -0.02), 0.14, stone.lerp(wet, 0.24), 0.09, 12)
	_rod(Vector3(0.20, 0.46, -0.02), Vector3(0.28, 0.68, -0.08), 0.095, moss.lerp(stone, 0.40), 0.055, 10)
	_rod(Vector3(-0.16, 0.56, -0.08), Vector3(0.18, 0.50, -0.07), 0.085, stone.lerp(moss, 0.44), 0.075, 10)
	for i: int in range(nb * 2):
		var ang: float = float(i) * TAU / float(nb * 2) + 0.35
		var p: Vector3 = Vector3(sin(ang) * 0.37, 0.14 + 0.045 * sin(ang * 3.0), cos(ang) * (0.31 + bow * 0.18))
		_rod(Vector3(p.x * 0.72, 0.04, p.z * 0.72), p, 0.09, stone.lerp(wet, 0.30), 0.065, 8)
		_box(p.x * 0.88, p.y + 0.015, p.z * 0.88, 0.13, 0.055, 0.11, moss.lerp(stone, 0.26))
	_cut()
	for r: int in range(nr):
		var ry: float = 0.18 + float(r) * (0.20 / float(nr))
		var rz: float = -0.08 + float(r) * 0.04
		_rod(Vector3(-0.33, ry, rz), Vector3(-0.17, ry + 0.025, rz - 0.08), 0.044, wet.lerp(stone, 0.35), 0.030, 8)
		_rod(Vector3(0.32, ry - 0.01, rz + 0.04), Vector3(0.16, ry + 0.02, rz - 0.06), 0.042, wet.lerp(stone, 0.30), 0.028, 8)
		_quad(Vector3(-0.35, 0.09 + float(r) * 0.01, rz), Vector3(-0.24, 0.09 + float(r) * 0.01, rz + 0.14), Vector3(-0.21, ry + 0.01, rz + 0.06), Vector3(-0.30, ry + 0.02, rz - 0.04), stone.lerp(moss, 0.34))
	for i: int in range(nb + 2):
		var a: float = -1.15 + float(i) * (2.30 / float(nb + 1))
		var c: Vector3 = Vector3(sin(a) * 0.41, 0.065 + 0.009 * float(i % 2), cos(a) * (0.37 + bow * 0.22))
		_box(c.x, c.y, c.z, 0.085, 0.11, 0.065, stone.lerp(CREAM, 0.16))
		_rod(Vector3(c.x * 1.03, 0.0, c.z * 1.04), Vector3(c.x, 0.165, c.z * 1.01), 0.014, WOOD.lerp(IRON, 0.24), 0.011, 6)
	_box(-0.18, 0.19, 0.16, 0.14, 0.09, 0.13, stone.lerp(CREAM, 0.24))
	_rod(Vector3(0.16, 0.17, 0.21), Vector3(0.16, 0.30, 0.21), 0.019, IRON, 0.016, 8)
	_rod(Vector3(0.11, 0.27, 0.21), Vector3(0.21, 0.27, 0.21), 0.011, IRON, 0.011, 8)
	_cut()
	for i: int in range(nb * 3):
		var ga: float = float(i) * TAU / float(nb * 3) + 0.20
		var root: Vector3 = Vector3(sin(ga) * 0.27, 0.18, cos(ga) * 0.24) if i % 3 == 2 else (Vector3(-0.19 + cos(ga) * 0.06, 0.54, -0.02 + bow * 0.25 + sin(ga) * 0.05) if i % 3 == 0 else Vector3(0.21 + cos(ga) * 0.05, 0.46, -0.01 + bow * 0.08 + sin(ga) * 0.04))
		for k: int in range(3):
			var ba: float = ga + float(k - 1) * 0.72
			_leaf(root, root + Vector3(cos(ba) * 0.072, 0.075 + 0.02 * float(k), sin(ba) * 0.072), Vector3(-sin(ba), 0.12, cos(ba)) * 0.018, grass.lerp(moss, 0.25 * float(k)))
		_rod(root, root + Vector3(cos(ga) * 0.045, 0.115, sin(ga) * 0.045), 0.008, grass.lerp(LIGHT, 0.14), 0.002, 5)
	for r: int in range(nr + 3):
		var u: float = float(r) / float(nr + 2)
		var cp: Vector3 = Vector3(-0.13 + u * 0.29, 0.60 - u * 0.05, -0.08 + u * 0.01)
		_rod(cp, cp + Vector3(0.03 * sin(u * 6.0), 0.10 + 0.04 * sin(u * PI), 0.03), 0.007, grass.lerp(LIGHT, 0.18), 0.002, 5)
		_rod(Vector3(-0.34 + u * 0.68, 0.020, 0.34 + bow * 0.15 + 0.04 * sin(u * 7.0)), Vector3(-0.30 + u * 0.68, 0.028, 0.36 + bow * 0.15 + 0.04 * sin(u * 7.0)), 0.024, wet.lerp(CREAM, 0.22), 0.018, 6)
	_rod(Vector3(0.16, 0.295, 0.21), Vector3(0.16, 0.318, 0.21), 0.023, BRASS, 0.020, 10)

func _make_garden_stone() -> void:
	var stone: Color = CREAM.lerp(tint, 0.26)
	var dark: Color = stone.darkened(0.28)
	var bronze: Color = BRASS.lerp(IRON, 0.32)
	var sway: float = curve * 0.26
	_drum(0.0, 0.022, 0.485, 24, dark.darkened(0.16))
	_drum(0.022, 0.046, 0.455, 20, dark)
	_box(0.0, 0.082, 0.0, 0.62, 0.072, 0.56, stone.darkened(0.12))
	_box(0.0, 0.135, 0.0, 0.50, 0.034, 0.44, dark)
	var rspan: float = 0.64 / float(rows)
	var br: float = 0.042 if rspan * 0.28 > 0.042 else rspan * 0.28
	var pl: Vector3 = Vector3(-0.13, 0.145, 0.02)
	var pr: Vector3 = Vector3(0.14, 0.145, -0.02)
	for r: int in range(rows):
		var t: float = float(r + 1) / float(rows)
		var sx: float = sway * sin(t * PI * 1.3)
		var cl: Vector3 = Vector3(-0.13 - 0.13 * t - 0.05 * sin(t * PI) + sx, 0.145 + rspan * float(r + 1), 0.02 + sway * 0.32 * sin(t * PI))
		var cr: Vector3 = Vector3(0.14 + 0.11 * t + 0.04 * cos(t * PI * 0.5) + sx, 0.145 + rspan * float(r + 1) - 0.015 * sin(t * PI), -0.02 - sway * 0.28 * sin(t * PI))
		_rod(pl, cl, 0.068 - 0.01 * t, stone, 0.058 - 0.008 * t, 14)
		_rod(pr, cr, 0.064 - 0.008 * t, stone.darkened(0.08), 0.056 - 0.006 * t, 14)
		var notch := cl.lerp(cr, .34 + .18*sin(r*3.8)) + Vector3(.025, br*1.4, .048)
		_rod(cl, notch, br * 1.9, stone.lightened(.05), br * .87, 7)
		_rod(notch, cr, br, stone, br * 1.5, 8)
		for j in 4:
			var anchor := pl.lerp(cl, j * .25) if j % 2 == 0 else pr.lerp(cr, j * .25)
			var spur := Vector3(sin(r * 2.1 + j) * .12, .07, cos(r + j * 2.1) * .1)
			_rod(anchor, anchor + spur, .083, stone.darkened(.075 * j), .034, 6)
		_rod(pl + Vector3(0.0, 0.0, -0.052), cl + Vector3(0.02, 0.0, -0.058), 0.046, dark, 0.04, 12)
		_rod(pr + Vector3(0.0, 0.0, -0.052), cr + Vector3(-0.02, 0.0, -0.058), 0.046, dark, 0.04, 12)
		pl = cl
		pr = cr
	for b: int in range(bays):
		var u: float = 0.0 if bays == 1 else (float(b) / float(bays - 1) - 0.5)
		var rt: Vector3 = pl.lerp(pr, u + 0.5)
		_rod(rt + Vector3(0.0, -0.025, 0.0), Vector3(rt.x + u * 0.09 + sway * 0.3, 0.89 + 0.075 * cos(u * TAU), 0.03 * sin(u * 5.0)), 0.066, stone.lightened(0.04), 0.02, 14)
	_cut()
	for s: int in [-1, 1]:
		_box(float(s) * 0.295, 0.088, 0.265, 0.068, 0.084, 0.068, dark.darkened(0.06))
		_box(float(s) * 0.295, 0.088, -0.265, 0.068, 0.084, 0.068, dark.darkened(0.06))
		_box(0.0, 0.168, float(s) * 0.205, 0.50, 0.032, 0.046, WOOD.darkened(0.3))
		_box(float(s) * 0.227, 0.168, 0.0, 0.046, 0.032, 0.364, WOOD.darkened(0.3))
		_rod(Vector3(float(s) * 0.135, 0.164, 0.18), Vector3(float(s) * 0.135, 0.164, -0.18), 0.016, bronze, 0.016, 12)
	for b: int in range(bays):
		var px: float = 0.0 if bays == 1 else ((float(b) / float(bays - 1) - 0.5) * 0.38)
		_rod(Vector3(0.32, 0.046, px), Vector3(0.32, 0.118, px), 0.013, bronze, 0.013, 12)
		_rod(Vector3(-0.32, 0.046, px), Vector3(-0.32, 0.118, px), 0.013, bronze, 0.013, 12)
	_cut()
	_quad(Vector3(-0.202, 0.164, -0.18), Vector3(0.202, 0.164, -0.18), Vector3(0.202, 0.164, 0.18), Vector3(-0.202, 0.164, 0.18), TILE.lerp(JADE, 0.45))
	_box(0.0, 0.082, 0.288, 0.22, 0.048, 0.014, BRASS)
	_box(0.0, 0.082, 0.298, 0.18, 0.034, 0.008, RED.darkened(0.18))
	for i: int in range(bays):
		var ux: float = 0.0 if bays == 1 else (float(i) / float(bays - 1) - 0.5)
		var lpos: Vector3 = pl.lerp(pr, ux + 0.5)
		_leaf(lpos + Vector3(0.0, 0.01, 0.045), lpos + Vector3(0.05 * (ux + 0.3), -0.055, 0.105), Vector3(0.035, 0.01, 0.0), stone.lerp(JADE, 0.48))
		_rod(Vector3(ux * 0.34, 0.152, 0.156), Vector3(ux * 0.34, 0.192, 0.156), 0.014, LIGHT if (i == 0 or i == bays - 1) else JADE.darkened(0.22), 0.011, 10)

func _make_chrysanthemum() -> void:
	var tilt: float = 0.22 + curve * 0.42
	var head: Vector3 = Vector3(0.0, 0.69, curve * 0.16)
	var up_dir: Vector3 = Vector3(0.0, cos(tilt), sin(tilt))
	var fwd_dir: Vector3 = Vector3(0.0, -sin(tilt), cos(tilt))
	_drum(0.055, 0.095, 0.215, 14, WOOD)
	_drum(0.090, 0.205, 0.200, 16, TILE)
	_drum(0.195, 0.305, 0.245, 16, TILE)
	_drum(0.298, 0.345, 0.278, 16, RED)
	_drum(0.310, 0.360, 0.232, 12, IRON)
	_rod(Vector3(0.0, 0.34, 0.0), head - up_dir * 0.042, 0.026, JADE, 0.019, 8)
	_rod(head - up_dir * 0.042, head + up_dir * 0.008, 0.028, JADE.darkened(0.2), 0.092, 12)
	var p_n: int = 8 + bays * 2
	for k: int in range((rows + 1) * p_n):
		var r: int = int(floor(float(k) / float(p_n)))
		var f: float = float(r) / float(max(rows, 1))
		var a: float = (float(k % p_n) + float(r) * 0.5) * TAU / float(p_n)
		var rd: Vector3 = Vector3(cos(a), 0.0, 0.0) + fwd_dir * sin(a)
		var td: Vector3 = Vector3(-sin(a), 0.0, 0.0) + fwd_dir * cos(a)
		for s: int in range(4):
			var u: float = float(s) * 0.25
			var p0: Vector3 = head + rd * (lerp(0.062, 0.028, f) + (lerp(0.27, 0.13, f) + curve * 0.05) * (u - u * u * u * (0.16 + f * 0.62 + curve * 0.42))) + up_dir * (0.006 + f * 0.024 + sin(u * PI * (0.62 + f * 0.26)) * lerp(0.065, 0.135, f) + u * u * (0.038 + f * 0.052))
			var p1: Vector3 = head + rd * (lerp(0.062, 0.028, f) + (lerp(0.27, 0.13, f) + curve * 0.05) * ((u + 0.25) - (u + 0.25) * (u + 0.25) * (u + 0.25) * (0.16 + f * 0.62 + curve * 0.42))) + up_dir * (0.006 + f * 0.024 + sin((u + 0.25) * PI * (0.62 + f * 0.26)) * lerp(0.065, 0.135, f) + (u + 0.25) * (u + 0.25) * (0.038 + f * 0.052))
			_quad(p0 - td * ((0.005 + 0.029 * sin(u * PI)) * lerp(1.12, 0.74, f)), p1 - td * ((0.005 + 0.029 * sin((u + 0.25) * PI)) * lerp(1.12, 0.74, f)), p1 + td * ((0.005 + 0.029 * sin((u + 0.25) * PI)) * lerp(1.12, 0.74, f)), p0 + td * ((0.005 + 0.029 * sin(u * PI)) * lerp(1.12, 0.74, f)), tint.lerp(CREAM, f * 0.62))
	_cut()
	_drum(0.188, 0.208, 0.252, 16, BRASS)
	_drum(0.272, 0.290, 0.256, 16, BRASS)
	for i: int in range(3 + bays):
		if i < 4:
			_box(cos((float(i) + 0.5) * TAU * 0.25) * 0.155, 0.036, sin((float(i) + 0.5) * TAU * 0.25) * 0.155, 0.068, 0.072, 0.068, WOOD)
		var lt: float = lerp(0.16, 0.74, float(i) / float(2 + bays))
		var lb: Vector3 = Vector3(0.0, lerp(0.34, head.y - up_dir.y * 0.042, lt), (head.z - up_dir.z * 0.042) * lt)
		var ld: Vector3 = Vector3(cos(float(i) * 2.399), 0.14 - float(i) * 0.025, sin(float(i) * 2.399)).normalized()
		var ls: Vector3 = Vector3(-sin(float(i) * 2.399), 0.0, cos(float(i) * 2.399))
		_rod(lb, lb + ld * 0.13, 0.0085, JADE.darkened(0.18), 0.005, 5)
		_leaf(lb + ld * 0.12, lb + ld * 0.29, ls * 0.072, JADE)
		_leaf(lb + ld * 0.14 + Vector3(0.0, 0.003, 0.0), lb + ld * 0.24 - ls * 0.085, ls * 0.038, JADE.lightened(0.07))
		_leaf(lb + ld * 0.14 - Vector3(0.0, 0.003, 0.0), lb + ld * 0.24 + ls * 0.085, ls * 0.038, JADE.lightened(0.07))
	_cut()
	_rod(head - up_dir * 0.004, head + up_dir * 0.038, 0.072, BRASS, 0.048, 10)
	for i: int in range(p_n):
		var a: float = (float(i) + 0.5) * TAU / float(p_n)
		var rd: Vector3 = Vector3(cos(a), 0.0, 0.0) + fwd_dir * sin(a)
		var td: Vector3 = Vector3(-sin(a), 0.0, 0.0) + fwd_dir * cos(a)
		for s: int in range(3):
			var q0: Vector3 = head + rd * (0.058 + (0.31 + curve * 0.06) * (float(s) / 3.0)) + up_dir * (-0.004 + sin((float(s) / 3.0) * PI * 0.85) * 0.042 - (float(s) / 3.0) * (float(s) / 3.0) * (0.095 + curve * 0.14))
			var q1: Vector3 = head + rd * (0.058 + (0.31 + curve * 0.06) * (float(s + 1) / 3.0)) + up_dir * (-0.004 + sin((float(s + 1) / 3.0) * PI * 0.85) * 0.042 - (float(s + 1) / 3.0) * (float(s + 1) / 3.0) * (0.095 + curve * 0.14))
			_quad(q0 - td * (0.004 + 0.027 * sin((float(s) / 3.0) * PI)), q1 - td * (0.004 + 0.027 * sin((float(s + 1) / 3.0) * PI)), q1 + td * (0.004 + 0.027 * sin((float(s + 1) / 3.0) * PI)), q0 + td * (0.004 + 0.027 * sin((float(s) / 3.0) * PI)), tint.darkened(0.08))
		_rod(head + rd * (0.024 + 0.022 * float(i % 2)) + up_dir * 0.018, head + rd * (0.036 + 0.028 * float(i % 2)) + up_dir * (0.064 - 0.012 * float(i % 2)), 0.007, LIGHT.lerp(BRASS, float(i % 2) * 0.65), 0.004, 5)
		_rod(Vector3(cos(a) * 0.246, 0.198, sin(a) * 0.246), Vector3(cos(a) * 0.264, 0.198, sin(a) * 0.264), 0.010, BRASS.lightened(0.15), 0.005, 6)

func _make_yew() -> void:
	var m: int = clampi(bays, 1, 10) + 6
	var sc: int = clampi(rows, 1, 8) + 1
	var cv: float = clampf(curve, 0.0, 0.38)
	var bc: Color = WOOD.lerp(IRON, 0.35)
	var pts: PackedVector3Array = PackedVector3Array([Vector3(0.0, 0.02, 0.0)])
	var bn: PackedVector3Array = PackedVector3Array()
	var tw: PackedVector3Array = PackedVector3Array()
	_drum(0.0, 0.055, 0.092, 8, bc)
	for j: int in 4:
		var t: float = float(j + 1) * 0.25
		pts.append(Vector3(sin(t * PI) * (0.03 + cv * 0.14) - t * 0.02, 0.02 + t * 0.86, sin(t * 2.2) * (0.025 + cv * 0.12) + t * 0.04))
		_rod(pts[j], pts[j + 1], 0.068 - float(j) * 0.012, bc.lerp(WOOD, float(j) * 0.2), 0.057 - float(j) * 0.012, 7)
		var ra: float = float(j) * 1.5708 + 0.45
		_rod(Vector3(cos(ra) * 0.042, 0.125, sin(ra) * 0.042), Vector3(cos(ra) * 0.195, 0.006, sin(ra) * 0.175), 0.038, bc, 0.018, 6)
	for i: int in m:
		var u: float = float(i) / float(m - 1)
		var ix: int = mini(int((0.24 + u * 0.72) * 4.0), 3)
		var p0: Vector3 = pts[ix].lerp(pts[ix + 1], (0.24 + u * 0.72) * 4.0 - float(ix))
		var hd: Vector3 = Vector3(cos(float(i) * 2.39996 + 0.55), 0.0, sin(float(i) * 2.39996 + 0.55))
		var sp: float = (0.31 - u * 0.14) * (0.94 + 0.10 * sin(float(i) * 1.9))
		var p1: Vector3 = p0 + hd * (sp * 0.56) + Vector3(0.0, sp * (0.06 + u * 0.16) - cv * 0.05, 0.0)
		var p2: Vector3 = p0 + hd * sp + Vector3(0.0, sp * (0.16 + u * 0.25) - cv * 0.02, 0.0)
		_rod(p0, p1, 0.031 - u * 0.013, bc, (0.031 - u * 0.013) * 0.64, 6)
		_rod(p1, p2, (0.031 - u * 0.013) * 0.64, WOOD, (0.031 - u * 0.013) * 0.28, 6)
		bn.append_array(PackedVector3Array([p0, p1, p2]))
		# Keep a fan of green needles even in the distant silhouette.
		for needle in 13:
			var dir := hd.rotated(Vector3.UP, (needle - 6) * .22)
			var start := p1.lerp(p2, (needle % 4) * .21)
			_leaf(start, start + dir * .17 + Vector3.UP * (.044 + .024 * sin(needle * 2.4)), dir.cross(Vector3.UP) * .039, tint.darkened(.08 * (needle % 4)))
	_cut()
	for i: int in m:
		var hd: Vector3 = Vector3(bn[i * 3 + 2].x - bn[i * 3].x, 0.0, bn[i * 3 + 2].z - bn[i * 3].z).normalized()
		for j: int in sc:
			var f: float = 0.30 + float(j) / float(sc - 1) * 0.66
			var ta: Vector3 = bn[i * 3].lerp(bn[i * 3 + 1], f * 2.0) if f < 0.5 else bn[i * 3 + 1].lerp(bn[i * 3 + 2], (f - 0.5) * 2.0)
			var td: Vector3 = (hd * 0.42 + Vector3(-hd.z, 0.0, hd.x) * ((-1.0 if j % 2 == 0 else 1.0) * 0.88) + Vector3(0.0, 0.14, 0.0)).normalized()
			var tb: Vector3 = ta + td * (0.095 + (1.0 - float(i) / float(m)) * 0.045)
			_rod(ta, tb, 0.009, WOOD, 0.004, 5)
			tw.append_array(PackedVector3Array([ta, tb]))
			for k: int in 3:
				var la: Vector3 = ta.lerp(tb, 0.22 + float(k) * 0.33)
				_leaf(la, la + td * 0.024 + td.cross(Vector3.UP).normalized() * 0.048 + Vector3(0.0, 0.010, 0.0), td * 0.015, JADE.lerp(IRON, 0.22) if (i + j + k) % 2 == 0 else JADE.lerp(tint, 0.32))
				_leaf(la, la + td * 0.024 - td.cross(Vector3.UP).normalized() * 0.048 + Vector3(0.0, 0.010, 0.0), -td * 0.015, JADE.lerp(IRON, 0.22) if (i + j + k) % 2 == 0 else JADE.lerp(tint, 0.32))
	_cut()
	for i: int in range(0, tw.size(), 2):
		var td: Vector3 = (tw[i + 1] - tw[i]).normalized()
		var ar: Vector3 = tw[i].lerp(tw[i + 1], 0.54) + Vector3(0.0, 0.022, 0.0) + td * 0.005
		_rod(ar - Vector3(0.0, 0.021, 0.0) - td * 0.005, ar, 0.014, RED, 0.011, 6)
		_rod(ar - Vector3(0.0, 0.002, 0.0), ar + Vector3(0.0, 0.006, 0.0), 0.0065, IRON, 0.004, 4)
		_rod(tw[i].lerp(tw[i + 1], 0.86) - Vector3(0.0, 0.018, 0.0), tw[i].lerp(tw[i + 1], 0.86) + Vector3(0.0, 0.002, 0.0), 0.010, RED.lerp(IRON, 0.14), 0.011, 5)
		_leaf(tw[i + 1] - td * 0.006, tw[i + 1] + td * 0.036 + Vector3(0.0, 0.012, 0.0), td.cross(Vector3.UP).normalized() * -0.013, JADE.lerp(tint, 0.55))
