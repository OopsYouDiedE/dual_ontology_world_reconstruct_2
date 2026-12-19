@tool
extends "res://world/structure/StreetWorkshop.gd"

func _construct(kind: String) -> void:
	match kind:
		"HipRoof": _make_hip_roof()
		"GableInfill": _make_gable_infill()
		"EaveTile": _make_eave_tile()
		"DoubleEave": _make_double_eave()
		"FlyingCorner": _make_flying_corner()
		"TileField": _make_tile_field()
		"RidgeCrest": _make_ridge_crest()
		"RidgeStack": _make_ridge_stack()
		_: push_error("Unknown member: " + kind)

func _make_hip_roof() -> void:
	var rx: float = 0.21
	var ew: float = 0.46
	var ed: float = 0.45
	var yt: float = 0.82
	var yb: float = 0.14
	var th: float = 0.04
	var f1: float = curve * 0.075
	var rc: Color = TILE.lerp(tint, 0.16)
	var off: Vector3 = Vector3(0.0, th, 0.0)
	var nv: int = maxi(3, rows + 1)
	var ep: Array[Vector3] = []
	var en: Array[Vector3] = []
	for s in 4:
		var nu: int = (bays + 4) if (s % 2 == 0) else maxi(3, bays)
		var g: Array[Vector3] = []
		for iv in nv + 1:
			var v: float = float(iv) / float(nv)
			for iu in nu + 1:
				var u: float = -1.0 + 2.0 * float(iu) / float(nu)
				var au: float = absf(u)
				var a3: float = au * au * au
				var fl: float = f1 * a3 * v * v
				var hx: float = lerpf(rx, ew, v) + fl
				var hz: float = ed * v + fl
				var yy: float = lerpf(yt, yb, v) - curve * 0.55 * v * (1.0 - v) + curve * 0.44 * a3 * v * v
				g.append(Vector3(u * hx, yy, hz) if s == 0 else (Vector3(hx, yy, -u * hz) if s == 1 else (Vector3(-u * hx, yy, -hz) if s == 2 else Vector3(-hx, yy, u * hz))))
		for iv in nv:
			for iu in nu:
				var i0: int = iv * (nu + 1) + iu
				var i1: int = i0 + nu + 1
				var a: Vector3 = g[i0]
				var b: Vector3 = g[i1]
				var c: Vector3 = g[i1 + 1]
				var d: Vector3 = g[i0 + 1]
				_quad(a, b, c, d, rc)
				_quad(a - off, d - off, c - off, b - off, WOOD)
				if iv == nv - 1: _quad(b, b - off, c - off, c, IRON)
	_box(0.0, yt + 0.02, 0.0, rx * 2.0 + 0.04, 0.06, 0.056, TILE)
	_box(0.0, 0.07, 0.32, 0.78, 0.14, 0.05, RED)
	_box(0.0, 0.07, -0.32, 0.78, 0.14, 0.05, RED)
	_box(0.37, 0.07, 0.0, 0.05, 0.136, 0.66, RED)
	_box(-0.37, 0.07, 0.0, 0.05, 0.136, 0.66, RED)
	for ci in 4:
		var sx: float = 1.0 if ci < 2 else -1.0
		var sz: float = 1.0 if (ci == 0 or ci == 3) else -1.0
		var pv: Vector3 = Vector3(sx * rx, yt + 0.014, 0.0)
		for iv in nv:
			var v: float = float(iv + 1) / float(nv)
			var fl: float = f1 * v * v
			var cr: Vector3 = Vector3(sx * (lerpf(rx, ew, v) + fl), lerpf(yt, yb, v) - curve * 0.55 * v * (1.0 - v) + curve * 0.44 * v * v + 0.014, sz * (ed * v + fl))
			_rod(pv, cr, lerpf(0.022, 0.026, v), IRON, lerpf(0.022, 0.026, v), 6)
			pv = cr
	_cut()
	for s in 4:
		var nr: int = (bays + 3) if (s % 2 == 0) else maxi(1, bays - 1)
		var on: Vector3 = Vector3(0.0, 0.0, 0.014) if s == 0 else (Vector3(0.014, 0.0, 0.0) if s == 1 else (Vector3(0.0, 0.0, -0.014) if s == 2 else Vector3(-0.014, 0.0, 0.0)))
		for ri in nr:
			var u: float = -1.0 + 2.0 * float(ri + 1) / float(nr + 1)
			var au: float = absf(u)
			var a3: float = au * au * au
			var rp: Vector3 = Vector3.ZERO
			for iv in 3:
				var v: float = float(iv) * 0.5
				var fl: float = f1 * a3 * v * v
				var hx: float = lerpf(rx, ew, v) + fl
				var hz: float = ed * v + fl
				var yy: float = lerpf(yt, yb, v) - curve * 0.55 * v * (1.0 - v) + curve * 0.44 * a3 * v * v + 0.010
				var p: Vector3 = Vector3(u * hx, yy, hz) if s == 0 else (Vector3(hx, yy, -u * hz) if s == 1 else (Vector3(-u * hx, yy, -hz) if s == 2 else Vector3(-hx, yy, u * hz)))
				if iv > 0: _rod(rp, p, 0.010, TILE, 0.010, 4)
				rp = p
			var f7: float = f1 * a3 * 0.5184
			var x7: float = lerpf(rx, ew, 0.72) + f7
			var z7: float = ed * 0.72 + f7
			var y7: float = lerpf(yt, yb, 0.72) + curve * (0.2281 * a3 - 0.1109) - th - 0.012
			var p7: Vector3 = Vector3(u * x7, y7, z7) if s == 0 else (Vector3(x7, y7, -u * z7) if s == 1 else (Vector3(-u * x7, y7, -z7) if s == 2 else Vector3(-x7, y7, u * z7)))
			_rod(p7, rp - Vector3(0.0, th + 0.022, 0.0), 0.010, WOOD, 0.008, 4)
			ep.append(rp - Vector3(0.0, 0.004, 0.0))
			en.append(on)
			if ri % 2 == 0: _rod(Vector3(p7.x * 0.96, 0.12, p7.z * 0.96), p7 + Vector3(0.0, 0.018, 0.0), 0.013, CREAM, 0.018, 4)
	_box(0.0, yt + 0.056, 0.0, rx * 2.0 + 0.03, 0.026, 0.044, CREAM)
	_box(rx, yt + 0.05, 0.0, 0.042, 0.056, 0.058, JADE)
	_box(-rx, yt + 0.05, 0.0, 0.042, 0.056, 0.058, JADE)
	for ci in 4:
		var sx: float = 1.0 if ci < 2 else -1.0
		var sz: float = 1.0 if (ci == 0 or ci == 3) else -1.0
		var p0: Vector3 = Vector3(sx * rx, yt + 0.034, 0.0)
		var pm: Vector3 = Vector3(sx * (lerpf(rx, ew, 0.5) + f1 * 0.25), lerpf(yt, yb, 0.5) - curve * 0.0275 + 0.036, sz * (ed * 0.5 + f1 * 0.25))
		var p1: Vector3 = Vector3(sx * (ew + f1), yb + curve * 0.44 + 0.036, sz * (ed + f1))
		var bi: Vector3 = Vector3(sx * (lerpf(rx, ew, 0.72) + f1 * 0.5184), lerpf(yt, yb, 0.72) + curve * 0.1172 - th - 0.016, sz * (ed * 0.72 + f1 * 0.5184))
		var bo: Vector3 = Vector3(sx * (ew + f1 + 0.010), yb + curve * 0.44 - th + 0.022, sz * (ed + f1 + 0.010))
		_rod(p0, pm, 0.014, JADE, 0.014, 4)
		_rod(pm, p1, 0.014, JADE, 0.016, 4)
		_rod(bi, bo, 0.016, WOOD, 0.011, 5)
		_rod(Vector3(sx * 0.37, 0.12, sz * 0.32), bi + Vector3(0.0, 0.015, 0.0), 0.013, CREAM, 0.018, 4)
	_cut()
	_drum(0.84, 0.875, 0.038, 10, BRASS)
	_drum(0.875, 0.915, 0.024, 10, JADE)
	_drum(0.915, 0.955, 0.032, 10, BRASS)
	_drum(0.955, 0.995, 0.010, 8, BRASS)
	for sx_i in 2:
		var sx: float = 1.0 if sx_i == 0 else -1.0
		var d0: Vector3 = Vector3(sx * (rx - 0.01), yt + 0.055, 0.0)
		var d1: Vector3 = Vector3(sx * (rx + 0.030), yt + 0.145, 0.0)
		_rod(d0, d1, 0.016, BRASS, 0.008, 5)
		_leaf(d0, d1, Vector3(0.0, 0.0, 0.024), JADE)
	for i in ep.size():
		_rod(ep[i] - en[i] * 0.4, ep[i] + en[i], 0.012, JADE if i % 2 == 0 else BRASS, 0.012, 5)
	var nb: int = clampi(bays, 2, 3)
	for ci in 4:
		var sx: float = 1.0 if ci < 2 else -1.0
		var sz: float = 1.0 if (ci == 0 or ci == 3) else -1.0
		var tip: Vector3 = Vector3(sx * (ew + f1), yb + curve * 0.44 + 0.016, sz * (ed + f1))
		var ct: Vector3 = tip + Vector3(sx * 0.008, 0.088, sz * 0.008)
		var hg: Vector3 = Vector3(sx * (ew + f1 - 0.008), yb + curve * 0.44 - 0.020, sz * (ed + f1 - 0.008))
		_rod(tip, ct, 0.018, JADE, 0.007, 5)
		_leaf(tip + Vector3(0.0, 0.01, 0.0), ct, Vector3(-sz * 0.022, 0.0, sx * 0.022), BRASS)
		_rod(hg, hg - Vector3(0.0, 0.042, 0.0), 0.003, IRON, 0.003, 4)
		_rod(hg - Vector3(0.0, 0.040, 0.0), hg - Vector3(0.0, 0.056, 0.0), 0.016, BRASS, 0.012, 6)
		_rod(hg - Vector3(0.0, 0.056, 0.0), hg - Vector3(0.0, 0.078, 0.0), 0.012, LIGHT, 0.008, 6)
		for k in nb:
			var bv: float = 0.56 + 0.34 * float(k) / float(nb)
			var bfl: float = f1 * bv * bv
			var br: float = lerpf(0.015, 0.011, float(k) / float(nb))
			var bp: Vector3 = Vector3(sx * (lerpf(rx, ew, bv) + bfl), lerpf(yt, yb, bv) - curve * 0.55 * bv * (1.0 - bv) + curve * 0.44 * bv * bv + 0.040, sz * (ed * bv + bfl))
			_rod(bp, bp + Vector3(sx * 0.005, 0.028, sz * 0.005), br, BRASS, br * 0.55, 4)
			_leaf(bp, bp + Vector3(sx * 0.006, 0.036, sz * 0.006), Vector3(-sz * 0.012, 0.0, sx * 0.012), JADE)
		var sp: Vector3 = Vector3(sx * (lerpf(rx, ew, 0.32) + f1 * 0.1024), lerpf(yt, yb, 0.32) - curve * 0.0746 + 0.016, sz * (ed * 0.32 + f1 * 0.1024))
		var dt: Vector3 = Vector3(sx * 0.010, -0.012, sz * 0.010)
		_rod(sp - dt, sp + dt, 0.028, BRASS, 0.028, 6)

func _make_gable_infill() -> void:
	var c: float = clampf(curve, 0.0, 0.38)
	var plaster: Color = CREAM.lerp(tint, 0.22)
	var trim: Color = WOOD.lerp(RED, 0.18)
	var yj: float = 0.06 + 0.88 * 0.79 * (1.0 - c * 0.21)
	var nt: int = maxi(bays, 3)
	_box(0.0, 0.035, 0.0, 0.996, 0.07, 0.64, WOOD)
	_box(0.0, 0.135, 0.0, 0.036, 0.14, 0.42, WOOD)
	_box(0.0, 0.695, 0.0, 0.038, 0.50, 0.42, WOOD)
	for i: int in range(10):
		var xa: float = -0.5 + 0.1 * float(i)
		var xb: float = xa + 0.1
		var ya: float = 0.06 + 0.88 * (1.0 - absf(xa) * 2.0) * (1.0 - c * absf(xa) * 2.0)
		var yb: float = 0.06 + 0.88 * (1.0 - absf(xb) * 2.0) * (1.0 - c * absf(xb) * 2.0)
		for si: int in range(2):
			var sz: float = 1.0 if si == 0 else -1.0
			var pa: float = xa if si == 0 else xb
			var pb: float = xb if si == 0 else xa
			var qa: float = ya if si == 0 else yb
			var qb: float = yb if si == 0 else ya
			var y0: float = 0.44 if (i == 4 or i == 5) else 0.055
			if i == 4 or i == 5: _quad(Vector3(pa, 0.055, sz * 0.10), Vector3(pb, 0.055, sz * 0.10), Vector3(pb, 0.20, sz * 0.10), Vector3(pa, 0.20, sz * 0.10), plaster)
			_quad(Vector3(pa, y0, sz * 0.10), Vector3(pb, y0, sz * 0.10), Vector3(pb, qb, sz * 0.10), Vector3(pa, qa, sz * 0.10), plaster)
			var tz: float = sz * (0.46 + float(i) * 0.0008)
			_quad(Vector3(pa, qa - 0.015, tz), Vector3(pb, qb - 0.015, tz), Vector3(pb, qb + 0.025, tz), Vector3(pa, qa + 0.025, tz), TILE)
			_rod(Vector3(xa, ya - 0.012, sz * (0.24 + float(i % 2) * 0.002)), Vector3(xb, yb - 0.012, sz * (0.24 + float(i % 2) * 0.002)), 0.016, WOOD, -1.0, 6)
		_quad(Vector3(xa, ya + 0.025, 0.46), Vector3(xb, yb + 0.025, 0.46), Vector3(xb, yb + 0.025, -0.46), Vector3(xa, ya + 0.025, -0.46), TILE)
		_quad(Vector3(xa, ya - 0.015, -0.46), Vector3(xb, yb - 0.015, -0.46), Vector3(xb, yb - 0.015, 0.46), Vector3(xa, ya - 0.015, 0.46), WOOD)
	_cut()
	_box(0.0, 0.186, 0.0, 0.26, 0.032, 0.50, WOOD)
	_box(0.0, 0.454, 0.0, 0.26, 0.032, 0.48, WOOD)
	_rod(Vector3(0.0, 0.895, -0.48), Vector3(0.0, 0.895, 0.48), 0.018, WOOD, -1.0, 8)
	for si: int in range(2):
		var s: float = -1.0 if si == 0 else 1.0
		var ye: float = 0.06 + 0.88 * 0.14 * (1.0 - c * 0.86)
		_box(s * 0.465, 0.042, 0.0, 0.060, 0.076, 0.72, WOOD)
		_box(s * 0.105, 0.03 + yj * 0.5, 0.0, 0.032, yj - 0.06, 0.42, WOOD)
		_box(s * 0.43, 0.03 + ye * 0.5, 0.0, 0.030, ye - 0.06, 0.40, WOOD)
		_rod(Vector3(s * 0.105, yj - 0.035, -0.45), Vector3(s * 0.105, yj - 0.035, 0.45), 0.015, WOOD, -1.0, 8)
		_rod(Vector3(s * 0.105, 0.50, 0.0), Vector3(s * 0.012, 0.85, 0.0), 0.012, WOOD, -1.0, 6)
		_rod(Vector3(s * 0.42, 0.07, 0.0), Vector3(s * 0.32, 0.035 + 0.88 * 0.36 * (1.0 - c * 0.64), 0.0), 0.011, WOOD, -1.0, 6)
	for b: int in range(1, bays):
		var bx: float = -0.5 + float(b) / float(bays)
		var by: float = 0.06 + 0.88 * (1.0 - absf(bx) * 2.0) * (1.0 - c * absf(bx) * 2.0)
		if absf(bx) > 0.125 and by > 0.11:
			_box(bx, 0.03 + by * 0.5, 0.0, 0.032, by - 0.06, 0.42, WOOD)
			_rod(Vector3(bx, by - 0.03, -0.44), Vector3(bx, by - 0.03, 0.44), 0.014, WOOD, -1.0, 8)
	for r: int in range(1, rows + 1):
		var hy: float = 0.07 + 0.80 * float(r) / float(rows + 1)
		var u: float = clampf((hy - 0.06) / 0.88, 0.0, 1.0)
		var th: float = (1.0 - u) if c < 0.001 else ((1.0 + c) - sqrt(maxf(0.0, (1.0 + c) * (1.0 + c) - 4.0 * c * (1.0 - u)))) / (2.0 * c)
		var hw: float = clampf(0.5 * th - 0.015, 0.02, 0.48)
		if hy > 0.185 and hy < 0.455 and hw > 0.12:
			_box(-0.5 * (hw + 0.10), hy, 0.0, hw - 0.10, 0.042, 0.34, WOOD)
			_box(0.5 * (hw + 0.10), hy, 0.0, hw - 0.10, 0.042, 0.34, WOOD)
		else:
			_box(0.0, hy, 0.0, hw * 2.0, 0.042, 0.34, WOOD)
	_cut()
	_box(0.0, 0.96, 0.0, 0.075, 0.036, 0.94, TILE)
	_box(0.0, 0.87, 0.0, 0.052, 0.038, 0.46, IRON)
	_drum(0.96, 0.985, 0.018, 12, BRASS)
	_drum(0.985, 1.0, 0.009, 12, BRASS)
	_box(0.0, 0.32, 0.0, 0.011, 0.24, 0.10, trim)
	_box(0.0, 0.32, 0.0, 0.20, 0.014, 0.096, trim)
	_box(0.0, 0.32, 0.0, 0.034, 0.068, 0.13, JADE)
	_box(0.0, 0.32, 0.0, 0.014, 0.028, 0.17, BRASS)
	for si: int in range(2):
		var s: float = -1.0 if si == 0 else 1.0
		_box(s * 0.492, 0.067, 0.0, 0.016, 0.048, 0.914, TILE)
		_box(s * 0.465, 0.066, 0.0, 0.044, 0.042, 0.68, IRON)
		_box(s * 0.05, 0.32, 0.0, 0.008, 0.24, 0.08, trim)
		_rod(Vector3(s * 0.085, 0.32, 0.0), Vector3(0.0, 0.425, 0.0), 0.0055, trim, -1.0, 6)
		_rod(Vector3(s * 0.085, 0.32, 0.0), Vector3(0.0, 0.215, 0.0), 0.0055, trim, -1.0, 6)
		_rod(Vector3(0.0, 0.895, s * 0.34), Vector3(0.0, 0.72, s * 0.34), 0.008, BRASS, -1.0, 6)
		_box(0.0, 0.83, s * 0.34, 0.030, 0.032, 0.06, RED)
		_leaf(Vector3(0.0, 0.82, s * 0.34), Vector3(0.0, 0.68, s * 0.34), Vector3(0.022, 0.0, 0.0), RED)
		for fi: int in range(2):
			var fs: float = -1.0 if fi == 0 else 1.0
			_leaf(Vector3(0.0, 0.82, s * 0.34), Vector3(fs * 0.038, 0.75, s * 0.34), Vector3(0.0, 0.0, 0.025), BRASS)
		for k: int in range(1, nt + 1):
			var kx: float = 0.5 * float(k) / float(nt)
			var ky: float = 0.092 + 0.88 * (1.0 - kx * 2.0) * (1.0 - c * kx * 2.0)
			_rod(Vector3(s * kx, ky, -0.475), Vector3(s * kx, ky, 0.475), 0.015, TILE, -1.0, 6)
		for r: int in range(1, rows + 1):
			var py: float = 0.07 + 0.80 * float(r) / float(rows + 1)
			if py < yj - 0.04: _rod(Vector3(s * 0.105, py, -0.235), Vector3(s * 0.105, py, 0.235), 0.007, BRASS, -1.0, 6)

func _make_eave_tile() -> void:
	var nb:int = maxi(1, bays)
	var nr:int = maxi(1, rows)
	var nc:int = nb + 1
	var rx:float = minf(0.036, 0.24 / float(nb))
	var ry:float = clampf(rx * 6.8, 0.16, 0.24)
	var bw:float = (1.0 - 2.0 * rx) / float(nb)
	var rz:float = 0.93 / float(nr)
	var c_tile:Color = TILE.lerp(tint, 0.25)
	var c_dark:Color = c_tile.darkened(0.24)
	var c_jade:Color = JADE.lerp(c_tile, 0.45)
	var c_cream:Color = CREAM.lerp(c_tile, 0.26)
	var c_wood:Color = WOOD.darkened(0.16)
	var c_red:Color = RED.lerp(WOOD, 0.34)
	var c_gold:Color = LIGHT.lerp(BRASS, 0.48)
	for i:int in range(bays):
		var xa:float = -0.5 + float(i) / float(bays)
		var xb:float = -0.5 + float(i + 1) / float(bays)
		var sa:float = 2.0 * xa
		var sb:float = 2.0 * xb
		for k:int in range(2):
			var za:float = -0.49 + 0.43 * float(k)
			var zb:float = za + 0.43
			var ta:float = (0.45 - za) / 0.94
			var tb:float = (0.45 - zb) / 0.94
			var yaa:float = 0.30 + 0.24 * ta + curve * (0.18 * sa * sa + 0.14 * ta * ta) - 0.035
			var yba:float = 0.30 + 0.24 * ta + curve * (0.18 * sb * sb + 0.14 * ta * ta) - 0.035
			var yab:float = 0.30 + 0.24 * tb + curve * (0.18 * sa * sa + 0.14 * tb * tb) - 0.035
			var ybb:float = 0.30 + 0.24 * tb + curve * (0.18 * sb * sb + 0.14 * tb * tb) - 0.035
			_quad(Vector3(xa, yaa, za), Vector3(xb, yba, za), Vector3(xb, ybb, zb), Vector3(xa, yab, zb), c_wood)
			_quad(Vector3(xa, yab - 0.08, zb), Vector3(xb, ybb - 0.08, zb), Vector3(xb, yba - 0.08, za), Vector3(xa, yaa - 0.08, za), c_wood.darkened(0.2))
			if k == 0: _quad(Vector3(xb, yba - 0.08, za), Vector3(xb, yba, za), Vector3(xa, yaa, za), Vector3(xa, yaa - 0.08, za), c_wood.darkened(0.15))
			else: _quad(Vector3(xa, yab - 0.08, zb), Vector3(xa, yab, zb), Vector3(xb, ybb, zb), Vector3(xb, ybb - 0.08, zb), c_wood.darkened(0.15))
			if i == 0: _quad(Vector3(xa, yaa - 0.08, za), Vector3(xa, yaa, za), Vector3(xa, yab, zb), Vector3(xa, yab - 0.08, zb), c_wood.darkened(0.12))
			if i == bays - 1: _quad(Vector3(xb, ybb - 0.08, zb), Vector3(xb, ybb, zb), Vector3(xb, yba, za), Vector3(xb, yba - 0.08, za), c_wood.darkened(0.12))
		var xm:float = 0.5 * (xa + xb)
		var x0:float = -0.5 + rx + float(i) * bw
		var dw:float = bw - rx * 1.1
		var dx0:float = x0 + rx * 0.55
		var stagger: float = float(i % 2) * 0.002
		_box(xm, 0.175 + curve * 0.18 * (2.0 * xm) * (2.0 * xm), 0.335, xb - xa + 0.002, 0.159 - stagger, 0.088 - stagger, c_wood)
		for r:int in range(rows):
			var zf:float = 0.455 - float(r) * rz - float(i % 5) * 0.0012
			var zb2:float = maxf(-0.488 + float(i % 5) * 0.0012, zf - rz - 0.025)
			var tf:float = maxf(0.0, (0.45 - zf) / 0.94)
			var tb2:float = maxf(0.0, (0.45 - zb2) / 0.94)
			var lf:float = 0.022 if r > 0 else 0.0
			var pc:Color = c_tile if (i + r) % 2 == 0 else c_jade.lerp(c_tile, 0.65)
			for s:int in range(4):
				var u0:float = float(s) / 4.0
				var u1:float = float(s + 1) / 4.0
				var px0:float = x0 + u0 * bw
				var px1:float = x0 + u1 * bw
				var d0:float = 2.0 * u0 - 1.0
				var d1:float = 2.0 * u1 - 1.0
				var p0f:float = 0.30 + 0.24 * tf + curve * (0.18 * (2.0 * px0) * (2.0 * px0) + 0.14 * tf * tf) - 0.055 * (1.0 - d0 * d0) + lf
				var p1f:float = 0.30 + 0.24 * tf + curve * (0.18 * (2.0 * px1) * (2.0 * px1) + 0.14 * tf * tf) - 0.055 * (1.0 - d1 * d1) + lf
				var p0b:float = 0.30 + 0.24 * tb2 + curve * (0.18 * (2.0 * px0) * (2.0 * px0) + 0.14 * tb2 * tb2) - 0.055 * (1.0 - d0 * d0)
				var p1b:float = 0.30 + 0.24 * tb2 + curve * (0.18 * (2.0 * px1) * (2.0 * px1) + 0.14 * tb2 * tb2) - 0.055 * (1.0 - d1 * d1)
				_quad(Vector3(px0, p0b, zb2), Vector3(px1, p1b, zb2), Vector3(px1, p1f, zf), Vector3(px0, p0f, zf), pc)
				_quad(Vector3(px0, p0f - 0.024, zf), Vector3(px1, p1f - 0.024, zf), Vector3(px1, p1b - 0.024, zb2), Vector3(px0, p0b - 0.024, zb2), c_dark)
				_quad(Vector3(px0, p0f - 0.024, zf), Vector3(px0, p0f, zf), Vector3(px1, p1f, zf), Vector3(px1, p1f - 0.024, zf), c_cream.lerp(pc, 0.55))
				if r == rows - 1: _quad(Vector3(px1, p1b - 0.024, zb2), Vector3(px1, p1b, zb2), Vector3(px0, p0b, zb2), Vector3(px0, p0b - 0.024, zb2), c_dark)
		for s:int in range(6):
			var v0:float = float(s) / 6.0
			var v1:float = float(s + 1) / 6.0
			var lx0:float = dx0 + v0 * dw
			var lx1:float = dx0 + v1 * dw
			var e0:float = 2.0 * v0 - 1.0
			var e1:float = 2.0 * v1 - 1.0
			var yt0:float = 0.30 + curve * 0.18 * (2.0 * lx0) * (2.0 * lx0) - 0.055 * (1.0 - e0 * e0)
			var yt1:float = 0.30 + curve * 0.18 * (2.0 * lx1) * (2.0 * lx1) - 0.055 * (1.0 - e1 * e1)
			var yb0:float = yt0 - 0.068 - 0.102 * (1.0 - e0 * e0)
			var yb1:float = yt1 - 0.068 - 0.102 * (1.0 - e1 * e1)
			_quad(Vector3(lx0, yb0, 0.476), Vector3(lx0, yt0, 0.476), Vector3(lx1, yt1, 0.476), Vector3(lx1, yb1, 0.476), c_jade)
			_quad(Vector3(lx1, yb1, 0.448), Vector3(lx1, yt1, 0.448), Vector3(lx0, yt0, 0.448), Vector3(lx0, yb0, 0.448), c_dark)
			_quad(Vector3(lx0, yb0, 0.476), Vector3(lx1, yb1, 0.476), Vector3(lx1, yb1, 0.448), Vector3(lx0, yb0, 0.448), c_tile)
	_box(-0.494, 0.175 + curve * 0.18, 0.10, 0.012, 0.13, 0.456, c_wood.darkened(0.1))
	_box(0.494, 0.175 + curve * 0.18, 0.10, 0.012, 0.13, 0.456, c_wood.darkened(0.1))
	for c:int in range(nc):
		var cx:float = -0.5 + rx + float(c) * bw
		var sc:float = 2.0 * cx
		var yw:float = 0.285 + curve * 0.18 * sc * sc
		for r:int in range(rows):
			var z0:float = 0.455 - float(r) * rz - 0.006 - float(c % 6) * 0.0012
			var z1:float = maxf(-0.486 + float(c % 6) * 0.0012, z0 - rz - 0.025)
			var t0:float = maxf(0.0, (0.45 - z0) / 0.94)
			var t1:float = maxf(0.0, (0.45 - z1) / 0.94)
			var y0:float = 0.285 + 0.24 * t0 + curve * (0.18 * sc * sc + 0.14 * t0 * t0) + (0.026 if r > 0 else 0.0)
			var y1:float = 0.285 + 0.24 * t1 + curve * (0.18 * sc * sc + 0.14 * t1 * t1)
			var bc:Color = c_tile if r % 2 == 0 else c_tile.darkened(0.09)
			for s:int in range(6):
				var a0:float = PI * (1.06 - 1.12 * float(s) / 6.0)
				var a1:float = PI * (1.06 - 1.12 * float(s + 1) / 6.0)
				var ca0:float = cos(a0)
				var sa0:float = sin(a0)
				var ca1:float = cos(a1)
				var sa1:float = sin(a1)
				_quad(Vector3(cx + ca0 * rx * 0.92, y1 + sa0 * ry * 0.92, z1), Vector3(cx + ca1 * rx * 0.92, y1 + sa1 * ry * 0.92, z1), Vector3(cx + ca1 * rx, y0 + sa1 * ry, z0), Vector3(cx + ca0 * rx, y0 + sa0 * ry, z0), bc)
				if r > 0: _quad(Vector3(cx + ca0 * rx * 0.8, y0 + sa0 * ry * 0.8, z0), Vector3(cx + ca0 * rx, y0 + sa0 * ry, z0), Vector3(cx + ca1 * rx, y0 + sa1 * ry, z0), Vector3(cx + ca1 * rx * 0.8, y0 + sa1 * ry * 0.8, z0), c_dark)
				if r == rows - 1: _tri(Vector3(cx, y1, z1), Vector3(cx + ca1 * rx * 0.92, y1 + sa1 * ry * 0.92, z1), Vector3(cx + ca0 * rx * 0.92, y1 + sa0 * ry * 0.92, z1), c_dark)
		for s:int in range(12):
			var w0:float = TAU * float(s + 1) / 12.0
			var w1:float = TAU * float(s) / 12.0
			var cz_off: float = float(c % 3) * 0.0012
			var p0f:Vector3 = Vector3(cx + cos(w0) * rx, yw + sin(w0) * ry, 0.484 - cz_off)
			var p1f:Vector3 = Vector3(cx + cos(w1) * rx, yw + sin(w1) * ry, 0.484 - cz_off)
			var p0b:Vector3 = Vector3(cx + cos(w0) * rx, yw + sin(w0) * ry, 0.446 + cz_off)
			var p1b:Vector3 = Vector3(cx + cos(w1) * rx, yw + sin(w1) * ry, 0.446 + cz_off)
			_quad(p0b, p1b, p1f, p0f, c_tile)
			_tri(Vector3(cx, yw, 0.484), p0f, p1f, c_dark)
			_tri(Vector3(cx, yw, 0.446), p1b, p0b, c_dark)
	_cut()
	_box(0.0, 0.088 + curve * 0.06, 0.23, 0.98, 0.068, 0.085, c_wood.darkened(0.18))
	for i:int in range(bays):
		var xa:float = -0.5 + rx + float(i) * bw
		var xb:float = xa + bw
		var xm:float = 0.5 * (xa + xb)
		var yf:float = 0.175 + curve * 0.18 * (2.0 * xm) * (2.0 * xm)
		var dw:float = bw - rx * 1.1
		var dx0:float = xa + rx * 0.55
		_quad(Vector3(xa + 0.01, yf - 0.038, 0.382), Vector3(xa + 0.01, yf + 0.032, 0.382), Vector3(xb - 0.01, yf + 0.032, 0.382), Vector3(xb - 0.01, yf - 0.038, 0.382), c_red)
		for s:int in range(6):
			var v0:float = float(s) / 6.0
			var v1:float = float(s + 1) / 6.0
			var lx0:float = dx0 + v0 * dw
			var lx1:float = dx0 + v1 * dw
			var e0:float = 2.0 * v0 - 1.0
			var e1:float = 2.0 * v1 - 1.0
			var yb0:float = 0.30 + curve * 0.18 * (2.0 * lx0) * (2.0 * lx0) - 0.055 * (1.0 - e0 * e0) - 0.068 - 0.102 * (1.0 - e0 * e0)
			var yb1:float = 0.30 + curve * 0.18 * (2.0 * lx1) * (2.0 * lx1) - 0.055 * (1.0 - e1 * e1) - 0.068 - 0.102 * (1.0 - e1 * e1)
			_quad(Vector3(lx0, yb0 - 0.012, 0.486), Vector3(lx0, yb0 + 0.022, 0.486), Vector3(lx1, yb1 + 0.022, 0.486), Vector3(lx1, yb1 - 0.012, 0.486), c_cream)
			_quad(Vector3(lx0, yb0 - 0.012, 0.486), Vector3(lx1, yb1 - 0.012, 0.486), Vector3(lx1, yb1 - 0.012, 0.450), Vector3(lx0, yb0 - 0.012, 0.450), c_cream.darkened(0.15))
	for c:int in range(nc):
		var cx:float = -0.5 + rx + float(c) * bw
		var sc:float = 2.0 * cx
		var yw:float = 0.285 + curve * 0.18 * sc * sc
		var rw:float = minf(0.032, bw * 0.24)
		var yr_b:float = 0.375 + curve * (0.18 * sc * sc + 0.14)
		var yr_f:float = 0.145 + curve * 0.18 * sc * sc
		_quad(Vector3(cx - rw * 0.5, yr_f - 0.045, 0.38), Vector3(cx + rw * 0.5, yr_f - 0.045, 0.38), Vector3(cx + rw * 0.5, yr_b - 0.045, -0.44), Vector3(cx - rw * 0.5, yr_b - 0.045, -0.44), c_wood.darkened(0.12))
		_quad(Vector3(cx - rw * 0.5, yr_f - 0.045, 0.38), Vector3(cx - rw * 0.5, yr_f + 0.045, 0.38), Vector3(cx - rw * 0.5, yr_b + 0.045, -0.44), Vector3(cx - rw * 0.5, yr_b - 0.045, -0.44), c_wood)
		_quad(Vector3(cx + rw * 0.5, yr_b - 0.045, -0.44), Vector3(cx + rw * 0.5, yr_b + 0.045, -0.44), Vector3(cx + rw * 0.5, yr_f + 0.045, 0.38), Vector3(cx + rw * 0.5, yr_f - 0.045, 0.38), c_wood)
		_box(cx, yr_f, 0.385, rw * 1.08, 0.12, 0.075, c_wood)
		for r:int in range(rows):
			var zf:float = 0.452 - float(r) * rz - float(c % 6) * 0.0012
			var tf:float = maxf(0.0, (0.45 - zf) / 0.94)
			var yr:float = 0.285 + 0.24 * tf + curve * (0.18 * sc * sc + 0.14 * tf * tf) + (0.026 if r > 0 else 0.0)
			for s:int in range(6):
				var a0:float = PI * (1.0 - float(s) / 6.0)
				var a1:float = PI * (1.0 - float(s + 1) / 6.0)
				_quad(Vector3(cx + cos(a0) * rx * 1.05, yr + sin(a0) * ry * 1.06, zf - 0.032), Vector3(cx + cos(a1) * rx * 1.05, yr + sin(a1) * ry * 1.06, zf - 0.032), Vector3(cx + cos(a1) * rx * 1.05, yr + sin(a1) * ry * 1.06, zf + 0.008), Vector3(cx + cos(a0) * rx * 1.05, yr + sin(a0) * ry * 1.06, zf + 0.008), c_jade)
				_quad(Vector3(cx + cos(a0) * rx * 0.94, yr + sin(a0) * ry * 0.94, zf + 0.008), Vector3(cx + cos(a0) * rx * 1.05, yr + sin(a0) * ry * 1.06, zf + 0.008), Vector3(cx + cos(a1) * rx * 1.05, yr + sin(a1) * ry * 1.06, zf + 0.008), Vector3(cx + cos(a1) * rx * 0.94, yr + sin(a1) * ry * 0.94, zf + 0.008), c_cream)
		for s:int in range(12):
			var w0:float = TAU * float(s + 1) / 12.0
			var w1:float = TAU * float(s) / 12.0
			var o0:Vector3 = Vector3(cx + cos(w0) * rx * 1.03, yw + sin(w0) * ry * 1.03, 0.494)
			var o1:Vector3 = Vector3(cx + cos(w1) * rx * 1.03, yw + sin(w1) * ry * 1.03, 0.494)
			var i0:Vector3 = Vector3(cx + cos(w0) * rx * 0.80, yw + sin(w0) * ry * 0.80, 0.494)
			var i1:Vector3 = Vector3(cx + cos(w1) * rx * 0.80, yw + sin(w1) * ry * 0.80, 0.494)
			_quad(i0, o0, o1, i1, c_cream)
			_quad(Vector3(o0.x, o0.y, 0.476), Vector3(o1.x, o1.y, 0.476), o1, o0, c_cream.darkened(0.14))
			_quad(Vector3(i1.x, i1.y, 0.483), Vector3(i0.x, i0.y, 0.483), i0, i1, c_dark)
		_rod(Vector3(cx, yw + ry * 0.98, 0.432), Vector3(cx, yr_f + 0.02, 0.398), 0.005, IRON, 0.005, 5)
		_quad(Vector3(cx - rx * 0.38, yw + ry * 1.04, 0.415), Vector3(cx + rx * 0.38, yw + ry * 1.04, 0.415), Vector3(cx + rx * 0.38, yw + ry * 1.04, 0.448), Vector3(cx - rx * 0.38, yw + ry * 1.04, 0.448), IRON)
		if c < nc - 1: _rod(Vector3(cx, yr_f - 0.01, 0.405), Vector3(cx + bw, 0.135 + curve * 0.18 * (2.0 * (cx + bw)) * (2.0 * (cx + bw)), 0.405), 0.0055, IRON, 0.0055, 6)
	_cut()
	for i:int in range(bays):
		var x0:float = -0.5 + rx + float(i) * bw
		var xm:float = x0 + 0.5 * bw
		var dw:float = bw - rx * 1.1
		var yb_m:float = 0.30 + curve * 0.18 * (2.0 * xm) * (2.0 * xm) - 0.225
		var drx:float = minf(0.011, bw * 0.06)
		var drz:float = drx * 2.4 / 0.9
		for q:int in range(-1, 2):
			var xf:float = xm + float(q) * dw * 0.24
			var ef:float = 2.0 * (xf - (x0 + rx * 0.55)) / dw - 1.0
			var yt_q:float = 0.30 + curve * 0.18 * (2.0 * xf) * (2.0 * xf) - 0.055 * (1.0 - ef * ef) - 0.008
			var yb_q:float = yt_q - 0.06 - 0.102 * (1.0 - ef * ef)
			_quad(Vector3(xf - 0.004, yb_q + 0.014, 0.484), Vector3(xf - 0.004, yt_q, 0.481), Vector3(xf + 0.004, yt_q, 0.481), Vector3(xf + 0.004, yb_q + 0.014, 0.484), c_gold if q == 0 else c_cream)
		for s:int in range(6):
			var f0:float = TAU * float(s) / 6.0
			var f1:float = TAU * float(s + 1) / 6.0
			var b0:Vector3 = Vector3(xm + cos(f0) * drx, yb_m - 0.022, 0.464 + sin(f0) * drz)
			var b1:Vector3 = Vector3(xm + cos(f1) * drx, yb_m - 0.022, 0.464 + sin(f1) * drz)
			_tri(Vector3(xm, yb_m + 0.005, 0.464), b0, b1, BRASS)
			_tri(Vector3(xm, yb_m - 0.058, 0.464), b1, b0, c_gold)
		for g:int in range(2):
			var gx:float = xm + (0.28 if g == 1 else -0.28) * bw
			var gy:float = 0.175 + curve * 0.18 * (2.0 * gx) * (2.0 * gx)
			_tri(Vector3(gx, gy + 0.018, 0.391), Vector3(gx + 0.006, gy, 0.391), Vector3(gx - 0.006, gy, 0.391), BRASS)
			_tri(Vector3(gx, gy - 0.018, 0.391), Vector3(gx - 0.006, gy, 0.391), Vector3(gx + 0.006, gy, 0.391), BRASS)
	for c:int in range(nc):
		var cx:float = -0.5 + rx + float(c) * bw
		var sc:float = 2.0 * cx
		var yw:float = 0.285 + curve * 0.18 * sc * sc
		var yr_f:float = 0.145 + curve * 0.18 * sc * sc
		var rw:float = minf(0.032, bw * 0.24)
		_box(cx, yr_f, 0.424, rw * 0.86, 0.082, 0.012, c_red)
		_tri(Vector3(cx, yr_f + 0.022, 0.433), Vector3(cx + rw * 0.22, yr_f, 0.433), Vector3(cx - rw * 0.22, yr_f, 0.433), BRASS)
		_tri(Vector3(cx, yr_f - 0.022, 0.433), Vector3(cx - rw * 0.22, yr_f, 0.433), Vector3(cx + rw * 0.22, yr_f, 0.433), BRASS)
		for p:int in range(8):
			var pa:float = TAU * float(p) / 8.0
			var pa1:float = TAU * (float(p) + 0.45) / 8.0
			var pa2:float = TAU * (float(p) - 0.45) / 8.0
			var pc2:Color = c_cream if p % 2 == 0 else c_jade
			var p_in:Vector3 = Vector3(cx + cos(pa) * rx * 0.34, yw + sin(pa) * ry * 0.34, 0.491)
			var p_out:Vector3 = Vector3(cx + cos(pa) * rx * 0.74, yw + sin(pa) * ry * 0.74, 0.487)
			_tri(p_in, Vector3(cx + cos(pa1) * rx * 0.56, yw + sin(pa1) * ry * 0.56, 0.492), p_out, pc2)
			_tri(p_in, p_out, Vector3(cx + cos(pa2) * rx * 0.56, yw + sin(pa2) * ry * 0.56, 0.492), pc2.darkened(0.08))
			var ra0:float = TAU * float(p + 1) / 8.0
			var q0i:Vector3 = Vector3(cx + cos(ra0) * rx * 0.28, yw + sin(ra0) * ry * 0.28, 0.493)
			var q1i:Vector3 = Vector3(cx + cos(pa) * rx * 0.28, yw + sin(pa) * ry * 0.28, 0.493)
			_quad(q0i, Vector3(cx + cos(ra0) * rx * 0.38, yw + sin(ra0) * ry * 0.38, 0.491), Vector3(cx + cos(pa) * rx * 0.38, yw + sin(pa) * ry * 0.38, 0.491), q1i, BRASS)
			_tri(Vector3(cx, yw, 0.498), q0i, q1i, c_gold)
		for r:int in range(rows):
			var z0:float = 0.445 - float(r) * rz
			var z1:float = maxf(-0.485, z0 - rz - 0.015)
			var t0:float = maxf(0.0, (0.45 - z0) / 0.94)
			var t1:float = maxf(0.0, (0.45 - z1) / 0.94)
			var y0:float = 0.285 + 0.24 * t0 + curve * (0.18 * sc * sc + 0.14 * t0 * t0) + ry + (0.026 if r > 0 else 0.0)
			var y1:float = 0.285 + 0.24 * t1 + curve * (0.18 * sc * sc + 0.14 * t1 * t1) + ry * 0.92
			_quad(Vector3(cx - rx * 0.12, y1 + 0.008, z1), Vector3(cx + rx * 0.12, y1 + 0.008, z1), Vector3(cx + rx * 0.12, y0 + 0.012, z0), Vector3(cx - rx * 0.12, y0 + 0.012, z0), c_gold)
		if c == 0 or c == nc - 1:
			_rod(Vector3(cx, yr_f - 0.05, 0.405), Vector3(cx, yr_f - 0.105, 0.405), 0.005, BRASS, 0.004, 6)
			_rod(Vector3(cx - 0.008, yr_f - 0.105, 0.405), Vector3(cx + 0.008, yr_f - 0.105, 0.405), 0.0045, BRASS, 0.0045, 6)

func _make_double_eave() -> void:
	var nb: int = clampi(bays, 1, 10)
	var nr: int = clampi(rows, 1, 8)
	var cv: float = clampf(curve, 0.0, 0.38)
	var tot: int = nb * (nr + 1)
	var rr: float = minf(0.014, 0.32 / float(tot))
	var dx: float = 0.91 / float(nb)
	var rl: Color = RED.darkened(0.18)
	var jg: Color = JADE.darkened(0.14)
	_box(0.0, 0.24, -0.44, 0.94, 0.10, 0.085, WOOD.darkened(0.32))
	_box(0.0, 0.76, -0.41, 0.94, 0.10, 0.10, rl)
	for i: int in range(nb + 1):
		var bx: float = -0.455 + dx * float(i)
		var ym: float = 0.56 + cv * (0.16 + 0.448 * bx * bx)
		_box(bx, 0.417, -0.44, 0.034, 0.826, 0.075, WOOD.darkened(0.32))
		_box(bx, 0.035, -0.435, 0.052, 0.07, 0.10, IRON)
		_rod(Vector3(bx, ym - 0.02, -0.43), Vector3(bx, ym - 0.02, 0.08), 0.026, rl, 0.019, 6)
		_rod(Vector3(bx, 0.10, -0.42), Vector3(bx, ym - 0.02, -0.02), 0.022, WOOD.darkened(0.10), 0.017, 6)
		_rod(Vector3(bx, 0.79, -0.42), Vector3(bx, ym + 0.016, 0.03), rr * 1.2, WOOD.darkened(0.10), rr * 0.95, 6)
		_rod(Vector3(bx, ym + 0.088, -0.05), Vector3(bx, 0.478 + cv * (0.66 + 1.12 * bx * bx), 0.455), rr * 1.15, WOOD.lightened(0.10), rr * 0.88, 4)
	for i: int in range(nb):
		var x0: float = -0.455 + dx * float(i)
		var x1: float = x0 + dx
		var m0: float = 0.56 + cv * (0.16 + 0.448 * x0 * x0)
		var m1: float = 0.56 + cv * (0.16 + 0.448 * x1 * x1)
		var t0: float = 0.46 + cv * (0.66 + 1.12 * x0 * x0)
		var t1: float = 0.46 + cv * (0.66 + 1.12 * x1 * x1)
		_rod(Vector3(x0, m0, -0.02), Vector3(x1, m1, -0.02), 0.027, WOOD.darkened(0.32), -1.0, 6)
		_rod(Vector3(x0, m0 + 0.058, -0.01), Vector3(x1, m1 + 0.058, -0.01), 0.022, rl, -1.0, 6)
		_rod(Vector3(x0, t0, 0.425), Vector3(x1, t1, 0.425), 0.024, rl, -1.0, 6)
		var qy: float = float(i % 2) * 0.002
		_quad(Vector3(x0, 0.83 + qy, -0.42), Vector3(x1, 0.83 + qy, -0.42), Vector3(x1, m1 + 0.075 + qy, 0.02), Vector3(x0, m0 + 0.075 + qy, 0.02), TILE.darkened(0.12))
		_quad(Vector3(x0, m0 + 0.048 - qy, 0.02), Vector3(x1, m1 + 0.048 - qy, 0.02), Vector3(x1, 0.805 - qy, -0.42), Vector3(x0, 0.805 - qy, -0.42), CREAM.darkened(0.08))
		_quad(Vector3(x0, m0 + 0.112 + qy, -0.05), Vector3(x1, m1 + 0.112 + qy, -0.05), Vector3(x1, t1 + 0.04 + qy, 0.455), Vector3(x0, t0 + 0.04 + qy, 0.455), TILE.darkened(0.12))
		_quad(Vector3(x0, t0 + 0.02 - qy, 0.455), Vector3(x1, t1 + 0.02 - qy, 0.455), Vector3(x1, m1 + 0.095 - qy, -0.05), Vector3(x0, m0 + 0.095 - qy, -0.05), CREAM)
	_cut()
	_rod(Vector3(-0.455, 0.62, -0.42), Vector3(0.455, 0.62, -0.42), 0.013, WOOD.darkened(0.32), -1.0, 4)
	for i: int in range(nb + 1):
		var bx: float = -0.455 + dx * float(i)
		var ym: float = 0.56 + cv * (0.16 + 0.448 * bx * bx)
		_box(bx, ym + 0.015, -0.02, 0.044, 0.052, 0.085, rl)
		_box(bx, 0.295, -0.41, 0.048, 0.055, 0.11, rl)
		_rod(Vector3(bx, ym - 0.01, 0.05), Vector3(bx, 0.45 + cv * (0.66 + 1.12 * bx * bx), 0.42), 0.016, WOOD.darkened(0.10), 0.013, 4)
	for k: int in range(tot + 1):
		if k % (nr + 1) != 0:
			var rx: float = -0.455 + 0.91 * float(k) / float(tot)
			var ym: float = 0.56 + cv * (0.16 + 0.448 * rx * rx)
			_rod(Vector3(rx, 0.79, -0.42), Vector3(rx, ym + 0.015, 0.03), rr, WOOD.darkened(0.10), rr * 0.8, 6)
			_rod(Vector3(rx, ym + 0.088, -0.05), Vector3(rx, 0.478 + cv * (0.66 + 1.12 * rx * rx), 0.455), rr, WOOD.lightened(0.10), rr * 0.78, 4)
	_cut()
	_rod(Vector3(-0.455, 0.69, -0.415), Vector3(0.455, 0.69, -0.415), 0.008, BRASS, -1.0, 4)
	for i: int in range(nb + 1):
		var bx: float = -0.455 + dx * float(i)
		var ym: float = 0.56 + cv * (0.16 + 0.448 * bx * bx)
		_box(bx, ym - 0.02, -0.02, 0.038, 0.095, 0.068, IRON)
		_rod(Vector3(bx - 0.026, ym - 0.02, 0.065), Vector3(bx + 0.026, ym - 0.02, 0.065), 0.009, BRASS, -1.0, 4)
		_rod(Vector3(bx, ym - 0.02, 0.048), Vector3(bx, ym - 0.105, 0.048), 0.016, rl, 0.005, 5)
	for i: int in range(nb):
		var mx: float = -0.455 + dx * (float(i) + 0.5)
		var my: float = 0.46 + cv * (0.66 + 1.12 * mx * mx)
		_box(mx, my, 0.442, 0.048, 0.040, 0.018, BRASS)
		_quad(Vector3(mx, my + 0.014, 0.453), Vector3(mx + 0.014, my, 0.453), Vector3(mx, my - 0.014, 0.453), Vector3(mx - 0.014, my, 0.453), jg.lightened(0.08))
	for k: int in range(tot + 1):
		var rx: float = -0.455 + 0.91 * float(k) / float(tot)
		var yt: float = 0.46 + cv * (0.66 + 1.12 * rx * rx)
		_rod(Vector3(rx, yt + 0.016, 0.442), Vector3(rx, yt + 0.019, 0.474), rr * 1.07, BRASS, rr * 0.86, 4)
		_rod(Vector3(rx, yt + 0.046, 0.440), Vector3(rx, yt + 0.048, 0.472), rr * 1.28, jg, rr * 1.14, 6)
		_rod(Vector3(rx, 0.678 + cv * (0.16 + 0.448 * rx * rx), -0.045), Vector3(rx, yt + 0.047, 0.452), rr * 0.92, TILE.darkened(0.12), rr, 4)
		_tri(Vector3(rx - rr * 1.15, yt + 0.033, 0.464), Vector3(rx + rr * 1.15, yt + 0.033, 0.464), Vector3(rx, yt - 0.008, 0.472), jg.lightened(0.10))

func _make_flying_corner() -> void:
	var x0: float = -0.45
	var span: float = 0.76
	var out_k: float = 0.04 + curve * 0.22
	var lift_k: float = curve * 0.78
	var y_top: float = 0.84
	var y_eave: float = 0.42
	var deck_t: float = 0.026
	var nb: int = maxi(bays + 1, 2)
	var nr: int = maxi(rows + 1, 2)
	var n_hip: int = mini(nr + 2, 7)
	var t_seg: int = mini(nr, 3)
	var roof_c: Color = TILE.lerp(tint, 0.22)
	var soff_c: Color = CREAM.lerp(WOOD, 0.35)
	_box(-0.18, 0.03, -0.18, 0.14, 0.06, 0.14, CREAM)
	_rod(Vector3(-0.18, 0.06, -0.18), Vector3(-0.18, 0.10, -0.18), 0.058, CREAM, 0.048, 8)
	_rod(Vector3(-0.18, 0.09, -0.18), Vector3(-0.18, 0.39, -0.18), 0.042, RED, 0.038, 10)
	_box(-0.31, 0.36, -0.18, 0.30, 0.055, 0.044, WOOD)
	_box(-0.18, 0.36, -0.31, 0.044, 0.051, 0.30, WOOD)
	_box(-0.43, 0.36, -0.31, 0.04, 0.050, 0.28, WOOD)
	_box(-0.31, 0.36, -0.43, 0.28, 0.046, 0.04, WOOD)
	_rod(Vector3(-0.43, 0.36, -0.18), Vector3(-0.18, 0.36, -0.43), 0.022, WOOD, 0.022, 4)
	_rod(Vector3(-0.305, 0.36, -0.305), Vector3(-0.305, 0.69, -0.305), 0.020, WOOD, 0.018, 6)
	_rod(Vector3(-0.43, 0.36, -0.43), Vector3(-0.43, 0.79, -0.43), 0.022, WOOD, 0.020, 6)
	_rod(Vector3(-0.18, 0.22, -0.18), Vector3(-0.36, 0.35, -0.18), 0.016, RED, 0.013, 6)
	_rod(Vector3(-0.18, 0.22, -0.18), Vector3(-0.18, 0.35, -0.36), 0.016, RED, 0.013, 6)
	var dn: Vector3 = Vector3(0.0, -deck_t, 0.0)
	for w: int in range(2):
		for i: int in range(nb):
			var v0: float = float(i) / float(nb)
			var v1: float = float(i + 1) / float(nb)
			for j: int in range(nr):
				var u0: float = float(j) / float(nr)
				var u1: float = float(j + 1) / float(nr)
				var f00: float = u0 * u0 * u0 * v0 * v0
				var f01: float = u0 * u0 * u0 * v1 * v1
				var f10: float = u1 * u1 * u1 * v0 * v0
				var f11: float = u1 * u1 * u1 * v1 * v1
				var z00: float = x0 + span * u0 + out_k * f00
				var z01: float = x0 + span * u0 + out_k * f01
				var z10: float = x0 + span * u1 + out_k * f10
				var z11: float = x0 + span * u1 + out_k * f11
				var y0b: float = y_eave + (y_top - y_eave) * (1.0 - u0) * (0.45 + 0.55 * (1.0 - u0))
				var y1b: float = y_eave + (y_top - y_eave) * (1.0 - u1) * (0.45 + 0.55 * (1.0 - u1))
				var p00: Vector3 = Vector3(x0 + (z00 - x0) * v0, y0b + lift_k * f00, z00)
				var p01: Vector3 = Vector3(x0 + (z01 - x0) * v1, y0b + lift_k * f01, z01)
				var p10: Vector3 = Vector3(x0 + (z10 - x0) * v0, y1b + lift_k * f10, z10)
				var p11: Vector3 = Vector3(x0 + (z11 - x0) * v1, y1b + lift_k * f11, z11)
				if w == 0:
					_quad(p00, p01, p11, p10, roof_c)
					_quad(p00 + dn, p10 + dn, p11 + dn, p01 + dn, soff_c)
					if j == nr - 1: _quad(p10, p11, p11 + dn, p10 + dn, WOOD)
					if i == 0: _quad(p00, p10, p10 + dn, p00 + dn, RED)
				else:
					p00 = Vector3(p00.z, p00.y, p00.x)
					p01 = Vector3(p01.z, p01.y, p01.x)
					p10 = Vector3(p10.z, p10.y, p10.x)
					p11 = Vector3(p11.z, p11.y, p11.x)
					_quad(p00, p10, p11, p01, roof_c)
					_quad(p00 + dn, p01 + dn, p11 + dn, p10 + dn, soff_c)
					if j == nr - 1: _quad(p11, p10, p10 + dn, p11 + dn, WOOD)
					if i == 0: _quad(p10, p00, p00 + dn, p10 + dn, RED)
			var zf0: float = x0 + span * 0.96 + out_k * 0.885 * v0 * v0
			var zf1: float = x0 + span * 0.96 + out_k * 0.885 * v1 * v1
			var pf0: Vector3 = Vector3(x0 + (zf0 - x0) * v0, y_eave + (y_top - y_eave) * 0.0189 + lift_k * 0.885 * v0 * v0 - 0.044, zf0)
			var pf1: Vector3 = Vector3(x0 + (zf1 - x0) * v1, y_eave + (y_top - y_eave) * 0.0189 + lift_k * 0.885 * v1 * v1 - 0.044, zf1)
			_rod(Vector3(pf0.z, pf0.y, pf0.x) if w == 1 else pf0, Vector3(pf1.z, pf1.y, pf1.x) if w == 1 else pf1, 0.017, WOOD, 0.017, 5)
	for k: int in range(n_hip):
		var hu0: float = float(k) / float(n_hip)
		var hu1: float = float(k + 1) / float(n_hip)
		var d0: float = x0 + span * hu0 + out_k * hu0 * hu0 * hu0
		var d1: float = x0 + span * hu1 + out_k * hu1 * hu1 * hu1
		var hy0: float = y_eave + (y_top - y_eave) * (1.0 - hu0) * (0.45 + 0.55 * (1.0 - hu0)) + lift_k * hu0 * hu0 * hu0
		var hy1: float = y_eave + (y_top - y_eave) * (1.0 - hu1) * (0.45 + 0.55 * (1.0 - hu1)) + lift_k * hu1 * hu1 * hu1
		_rod(Vector3(d0, hy0 - 0.052, d0), Vector3(d1, hy1 - 0.052, d1), 0.030 - 0.008 * hu0, WOOD, 0.030 - 0.008 * hu1, 6)
		if hu1 > 0.30: _rod(Vector3(d0, hy0 - 0.025, d0), Vector3(d1, hy1 - 0.025, d1), 0.024 - 0.005 * hu0, RED, 0.024 - 0.005 * hu1, 6)
	var d_end: float = x0 + span + out_k
	var y_end: float = y_eave + lift_k
	var nose: Vector3 = Vector3(d_end + 0.046, y_end + 0.014 + curve * 0.08, d_end + 0.046)
	_rod(Vector3(d_end, y_end - 0.025, d_end), nose, 0.019, WOOD, 0.013, 6)
	_cut()
	_box(-0.18, 0.405, -0.18, 0.115, 0.042, 0.115, RED)
	_box(-0.18, 0.542, -0.18, 0.068, 0.066, 0.068, CREAM)
	_box(-0.18, 0.445, -0.18, 0.22, 0.034, 0.042, RED)
	_box(-0.18, 0.445, -0.18, 0.042, 0.030, 0.22, RED)
	_box(-0.18, 0.482, -0.18, 0.27, 0.032, 0.040, WOOD)
	_box(-0.18, 0.482, -0.18, 0.040, 0.028, 0.27, WOOD)
	_box(-0.085, 0.465, -0.18, 0.038, 0.024, 0.038, CREAM)
	_box(-0.18, 0.465, -0.085, 0.038, 0.024, 0.038, CREAM)
	_rod(Vector3(-0.28, 0.46, -0.28), Vector3(-0.03, 0.522, -0.03), 0.024, RED, 0.014, 4)
	for w: int in range(2):
		for i: int in range(nb):
			var vr: float = (float(i) + 0.5) / float(nb) * 0.88
			var rz0: float = x0 + span * 0.05 + out_k * 0.000125 * vr * vr
			var rz1: float = x0 + span * 0.54 + out_k * 0.157 * vr * vr
			var rz2: float = x0 + span * 0.96 + out_k * 0.885 * vr * vr
			var rz3: float = x0 + span * 0.72 + out_k * 0.373 * vr * vr
			var rp0: Vector3 = Vector3(x0 + (rz0 - x0) * vr, y_eave + (y_top - y_eave) * 0.9239 + lift_k * 0.000125 * vr * vr - 0.041, rz0)
			var rp1: Vector3 = Vector3(x0 + (rz1 - x0) * vr, y_eave + (y_top - y_eave) * 0.3234 + lift_k * 0.157 * vr * vr - 0.041, rz1)
			var rp2: Vector3 = Vector3(x0 + (rz2 - x0) * vr, y_eave + (y_top - y_eave) * 0.0189 + lift_k * 0.885 * vr * vr - 0.041, rz2)
			var rf0: Vector3 = Vector3(x0 + (rz3 - x0) * vr, y_eave + (y_top - y_eave) * 0.1691 + lift_k * 0.373 * vr * vr - 0.041, rz3)
			var rf1: Vector3 = Vector3(rp2.x + 0.042 * vr, rp2.y + 0.002 + curve * 0.032 * vr * vr, rp2.z + 0.042)
			if w == 1:
				rp0 = Vector3(rp0.z, rp0.y, rp0.x)
				rp1 = Vector3(rp1.z, rp1.y, rp1.x)
				rp2 = Vector3(rp2.z, rp2.y, rp2.x)
				rf0 = Vector3(rf0.z, rf0.y, rf0.x)
				rf1 = Vector3(rf1.z, rf1.y, rf1.x)
			_rod(rp0, rp1, 0.013, WOOD, 0.012, 5)
			_rod(rp1, rp2, 0.012, WOOD, 0.011, 5)
			_rod(rf0, rf1, 0.011, RED, 0.009, 4)
		for r: int in range(rows):
			var ur: float = float(r + 1) / float(rows + 1)
			var ry: float = y_eave + (y_top - y_eave) * (1.0 - ur) * (0.45 + 0.55 * (1.0 - ur)) - 0.056
			for ps: int in range(2):
				var pv0: float = float(ps) * 0.5
				var pv1: float = float(ps + 1) * 0.5
				var pz0: float = x0 + span * ur + out_k * ur * ur * ur * pv0 * pv0
				var pz1: float = x0 + span * ur + out_k * ur * ur * ur * pv1 * pv1
				var pq0: Vector3 = Vector3(x0 + (pz0 - x0) * pv0, ry + lift_k * ur * ur * ur * pv0 * pv0, pz0)
				var pq1: Vector3 = Vector3(x0 + (pz1 - x0) * pv1, ry + lift_k * ur * ur * ur * pv1 * pv1, pz1)
				_rod(Vector3(pq0.z, pq0.y, pq0.x) if w == 1 else pq0, Vector3(pq1.z, pq1.y, pq1.x) if w == 1 else pq1, 0.016, WOOD, 0.016, 4)
	_cut()
	for w: int in range(2):
		for i: int in range(nb):
			var vt: float = (float(i) + 0.5) / float(nb) * 0.94
			var vf: float = (float(i) + 0.5) / float(nb) * 0.88
			for ts: int in range(t_seg):
				var tu0: float = float(ts) / float(t_seg)
				var tu1: float = float(ts + 1) / float(t_seg)
				var tz0: float = x0 + span * tu0 + out_k * tu0 * tu0 * tu0 * vt * vt
				var tz1: float = x0 + span * tu1 + out_k * tu1 * tu1 * tu1 * vt * vt
				var tp0: Vector3 = Vector3(x0 + (tz0 - x0) * vt, y_eave + (y_top - y_eave) * (1.0 - tu0) * (0.45 + 0.55 * (1.0 - tu0)) + lift_k * tu0 * tu0 * tu0 * vt * vt + 0.012, tz0)
				var tp1: Vector3 = Vector3(x0 + (tz1 - x0) * vt, y_eave + (y_top - y_eave) * (1.0 - tu1) * (0.45 + 0.55 * (1.0 - tu1)) + lift_k * tu1 * tu1 * tu1 * vt * vt + 0.012, tz1)
				_rod(Vector3(tp0.z, tp0.y, tp0.x) if w == 1 else tp0, Vector3(tp1.z, tp1.y, tp1.x) if w == 1 else tp1, 0.013, TILE if i % 2 == 0 else roof_c, 0.013, 4)
			var ze: float = x0 + span + out_k * vt * vt
			var pe: Vector3 = Vector3(x0 + (ze - x0) * vt, y_eave + lift_k * vt * vt + 0.008, ze)
			var vd: Vector3 = Vector3(0.0, 0.004, 0.020)
			var pl: Vector3 = pe + Vector3(-0.016, -0.026, 0.008)
			var pr: Vector3 = pe + Vector3(0.016, -0.026, 0.008)
			if w == 1:
				pe = Vector3(pe.z, pe.y, pe.x)
				vd = Vector3(0.020, 0.004, 0.0)
				pl = pe + Vector3(0.008, -0.026, 0.016)
				pr = pe + Vector3(0.008, -0.026, -0.016)
			_rod(pe, pe + vd, 0.018, JADE, 0.016, 6)
			_tri(pl, pr, (pl + pr) * 0.5 + Vector3(0.0, -0.024, 0.0), roof_c)
			var zfr: float = x0 + span * 0.96 + out_k * 0.885 * vf * vf
			var pf: Vector3 = Vector3(x0 + (zfr - x0) * vf + 0.042 * vf, y_eave + (y_top - y_eave) * 0.0189 + lift_k * 0.885 * vf * vf - 0.039 + curve * 0.032 * vf * vf, zfr + 0.042)
			if w == 1: pf = Vector3(pf.z, pf.y, pf.x)
			_rod(pf, pf + (Vector3(0.008, 0.002, 0.014) if w == 0 else Vector3(0.014, 0.002, 0.008)), 0.011, BRASS, 0.010, 4)
	for k: int in range(n_hip):
		var ru0: float = float(k) / float(n_hip)
		var ru1: float = float(k + 1) / float(n_hip)
		var rd0: float = x0 + span * ru0 + out_k * ru0 * ru0 * ru0
		var rd1: float = x0 + span * ru1 + out_k * ru1 * ru1 * ru1
		_rod(Vector3(rd0, y_eave + (y_top - y_eave) * (1.0 - ru0) * (0.45 + 0.55 * (1.0 - ru0)) + lift_k * ru0 * ru0 * ru0 + 0.022, rd0), Vector3(rd1, y_eave + (y_top - y_eave) * (1.0 - ru1) * (0.45 + 0.55 * (1.0 - ru1)) + lift_k * ru1 * ru1 * ru1 + 0.022, rd1), 0.026 - 0.005 * ru0, JADE, 0.026 - 0.005 * ru1, 5)
	for b: int in range(3):
		var bu: float = 0.68 + float(b) * 0.11
		var bd: float = x0 + span * bu + out_k * bu * bu * bu
		var by: float = y_eave + (y_top - y_eave) * (1.0 - bu) * (0.45 + 0.55 * (1.0 - bu)) + lift_k * bu * bu * bu + 0.040
		_rod(Vector3(bd, by, bd), Vector3(bd + 0.014, by + 0.014, bd + 0.014), 0.012, BRASS, 0.009, 4)
		_leaf(Vector3(bd, by + 0.008, bd), Vector3(bd - 0.006, by + 0.048, bd - 0.006), Vector3(0.010, 0.0, -0.010), JADE)
	var hp: Vector3 = Vector3(d_end, y_end + 0.022, d_end)
	var h1: Vector3 = hp + Vector3(0.028, 0.050, 0.028)
	var h2: Vector3 = hp + Vector3(0.036, 0.105, 0.036)
	var h3: Vector3 = hp + Vector3(0.014, 0.140, 0.014)
	var h4: Vector3 = hp + Vector3(-0.010, 0.122, -0.010)
	_rod(hp, h1, 0.020, JADE, 0.015, 6)
	_rod(h1, h2, 0.015, BRASS, 0.011, 6)
	_rod(h2, h3, 0.011, BRASS, 0.007, 6)
	_rod(h3, h4, 0.007, JADE, 0.010, 6)
	var dc: float = x0 + span * 0.72 + out_k * 0.373
	var yc: float = y_eave + (y_top - y_eave) * 0.1691 + lift_k * 0.373
	_rod(nose - Vector3(0.014, 0.004, 0.014), nose + Vector3(0.006, 0.002, 0.006), 0.016, BRASS, 0.012, 6)
	_rod(Vector3(dc, yc - 0.072, dc), Vector3(dc, yc - 0.008, dc), 0.034, IRON, 0.034, 6)
	var bt: Vector3 = Vector3(d_end + 0.026, y_end + 0.004 + curve * 0.06, d_end + 0.026)
	_rod(bt, bt + Vector3(0.0, -0.044, 0.0), 0.004, IRON, 0.004, 4)
	_rod(bt + Vector3(0.0, -0.042, 0.0), bt + Vector3(0.0, -0.088, 0.0), 0.010, BRASS, 0.026, 8)
	_rod(bt + Vector3(0.0, -0.084, 0.0), bt + Vector3(0.0, -0.106, 0.0), 0.014, LIGHT, 0.012, 6)
	_rod(bt + Vector3(0.0, -0.104, 0.0), bt + Vector3(0.0, -0.130, 0.0), 0.003, IRON, 0.003, 4)
	_leaf(bt + Vector3(0.0, -0.126, 0.0), bt + Vector3(0.0, -0.212, 0.0), Vector3(0.022, 0.0, -0.022), RED)
	_leaf(bt + Vector3(0.0, -0.126, 0.0), bt + Vector3(0.0, -0.212, 0.0), Vector3(0.022, 0.0, 0.022), RED)

func _make_tile_field() -> void:
	var nb: int = maxi(1, bays) * 2
	var ns: int = maxi(1, rows) + 2
	var cv: float = clampf(curve, 0.0, 0.38)
	var cw: float = 0.90 / float(nb)
	var rt: float = minf(cw * 0.25, 0.036)
	var du: float = 1.0 / float(ns)
	var mortar: Color = CREAM.lerp(WOOD, 0.24)
	var timber: Color = WOOD.darkened(0.18)
	var dark: Color = IRON.lerp(TILE, 0.35)
	var zs: Array[float] = []
	var ys: Array[float] = []
	var zbt: Array[float] = []
	var ybt: Array[float] = []
	for i: int in range(ns + 1):
		var u: float = float(i) * du
		zs.append(-0.45 + u * 0.89)
		ys.append(0.79 - 0.55 * u - cv * 1.25 * u * (1.0 - u))
		var ub: float = minf(1.0, u + du * 1.24)
		zbt.append(-0.45 + ub * 0.89)
		ybt.append(0.79 - 0.55 * ub - cv * 1.25 * ub * (1.0 - ub))
	_quad(Vector3(0.46, ys[0], zs[0]), Vector3(-0.46, ys[0], zs[0]), Vector3(-0.46, ys[0] - 0.048, zs[0]), Vector3(0.46, ys[0] - 0.048, zs[0]), timber.darkened(0.10))
	_quad(Vector3(-0.46, ys[ns], zs[ns]), Vector3(0.46, ys[ns], zs[ns]), Vector3(0.46, ys[ns] - 0.048, zs[ns]), Vector3(-0.46, ys[ns] - 0.048, zs[ns]), timber.darkened(0.18))
	for s: int in range(ns):
		_quad(Vector3(-0.46, ys[s], zs[s]), Vector3(0.46, ys[s], zs[s]), Vector3(0.46, ys[s + 1], zs[s + 1]), Vector3(-0.46, ys[s + 1], zs[s + 1]), timber)
		_quad(Vector3(0.46, ys[s] - 0.048, zs[s]), Vector3(-0.46, ys[s] - 0.048, zs[s]), Vector3(-0.46, ys[s + 1] - 0.048, zs[s + 1]), Vector3(0.46, ys[s + 1] - 0.048, zs[s + 1]), timber.darkened(0.14))
		_quad(Vector3(-0.46, ys[s], zs[s]), Vector3(-0.46, ys[s + 1], zs[s + 1]), Vector3(-0.46, ys[s + 1] - 0.048, zs[s + 1]), Vector3(-0.46, ys[s] - 0.048, zs[s]), timber.darkened(0.12))
		_quad(Vector3(0.46, ys[s + 1], zs[s + 1]), Vector3(0.46, ys[s], zs[s]), Vector3(0.46, ys[s] - 0.048, zs[s]), Vector3(0.46, ys[s + 1] - 0.048, zs[s + 1]), timber.darkened(0.12))
		for c: int in range(nb):
			var xl: float = -0.45 + float(c) * cw + rt * 0.25
			var pw: float = cw - rt * 0.50
			var pc: Color = TILE.lerp(IRON, 0.10 + 0.22 * (0.5 + 0.5 * sin(float(c * 7 + s * 13))))
			for k: int in range(3):
				var xa: float = xl + pw * (0.0 if k == 0 else (0.32 if k == 1 else 0.68))
				var xb: float = xl + pw * (0.32 if k == 0 else (0.68 if k == 1 else 1.0))
				var da: float = 0.030 if k == 0 else 0.002
				var db: float = 0.030 if k == 2 else 0.002
				_quad(Vector3(xa, ys[s] + 0.014 + da, zs[s]), Vector3(xb, ys[s] + 0.014 + db, zs[s]), Vector3(xb, ybt[s] + 0.046 + db, zbt[s]), Vector3(xa, ybt[s] + 0.046 + da, zbt[s]), pc)
				_quad(Vector3(xb, ys[s] - 0.004 + db, zs[s]), Vector3(xa, ys[s] - 0.004 + da, zs[s]), Vector3(xa, ybt[s] + 0.028 + da, zbt[s]), Vector3(xb, ybt[s] + 0.028 + db, zbt[s]), pc.darkened(0.18))
				_quad(Vector3(xa, ybt[s] + 0.046 + da, zbt[s]), Vector3(xb, ybt[s] + 0.046 + db, zbt[s]), Vector3(xb, ybt[s] + 0.028 + db, zbt[s]), Vector3(xa, ybt[s] + 0.028 + da, zbt[s]), pc.darkened(0.12))
		for c: int in range(nb + 1):
			var xm: float = -0.45 + float(c) * cw
			_rod(Vector3(xm, ys[s] + 0.044 + rt * 0.42, zs[s]), Vector3(xm, ybt[s] + 0.076 + rt * 0.52, zbt[s] + 0.006), rt * 0.90, TILE.lerp(CREAM, 0.08).darkened(0.08 * (0.5 + 0.5 * sin(float(c * 11 + s * 5)))), rt * 1.12, 6)
	_cut()
	for p: int in range(3):
		var up: float = 0.08 + float(p) * 0.41
		var yp: float = 0.79 - 0.55 * up - cv * 1.25 * up * (1.0 - up) - 0.122
		_rod(Vector3(-0.486, yp, -0.45 + up * 0.89), Vector3(0.486, yp, -0.45 + up * 0.89), 0.040, timber.darkened(0.06), 0.040, 8)
	var yf: float = 0.79 - 0.495 - cv * 0.1125 - 0.122
	var ym: float = 0.79 - 0.275 - cv * 0.3125 - 0.068
	var vc: Color = dark.lerp(timber, 0.45)
	_box(0.0, 0.02 + (yf - 0.01) * 0.5, 0.351, 0.94, yf - 0.01, 0.095, timber.darkened(0.12))
	for c: int in range(nb + 1):
		var xm: float = -0.45 + float(c) * cw
		var rr: float = 0.028 if c % 2 == 0 else 0.022
		_rod(Vector3(xm, 0.722, -0.45), Vector3(xm, ym, -0.005), rr, timber, rr, 6)
		_rod(Vector3(xm, ym, -0.005), Vector3(xm, 0.172, 0.44), rr, timber, rr, 6)
		if c % 2 == 0:
			_box(xm, yf + 0.030, 0.351, 0.068, 0.095, 0.092, BRASS)
	for s: int in range(ns):
		_quad(Vector3(-0.455, ybt[s] + 0.032, zbt[s] - 0.017), Vector3(0.455, ybt[s] + 0.032, zbt[s] - 0.017), Vector3(0.455, ybt[s], zbt[s] - 0.017), Vector3(-0.455, ybt[s], zbt[s] - 0.017), mortar)
		_quad(Vector3(0.455, ybt[s], zbt[s] - 0.042), Vector3(-0.455, ybt[s], zbt[s] - 0.042), Vector3(-0.455, ybt[s], zbt[s] - 0.014), Vector3(0.455, ybt[s], zbt[s] - 0.014), mortar.darkened(0.14))
		_quad(Vector3(-0.480, ys[s] + 0.026, zs[s]), Vector3(-0.445, ys[s] + 0.026, zs[s]), Vector3(-0.445, ys[s + 1] + 0.026, zs[s + 1]), Vector3(-0.480, ys[s + 1] + 0.026, zs[s + 1]), vc)
		_quad(Vector3(-0.445, ys[s] - 0.105, zs[s]), Vector3(-0.480, ys[s] - 0.105, zs[s]), Vector3(-0.480, ys[s + 1] - 0.105, zs[s + 1]), Vector3(-0.445, ys[s + 1] - 0.105, zs[s + 1]), vc.darkened(0.16))
		_quad(Vector3(-0.480, ys[s] + 0.026, zs[s]), Vector3(-0.480, ys[s + 1] + 0.026, zs[s + 1]), Vector3(-0.480, ys[s + 1] - 0.105, zs[s + 1]), Vector3(-0.480, ys[s] - 0.105, zs[s]), vc.darkened(0.08))
		_quad(Vector3(0.445, ys[s] + 0.026, zs[s]), Vector3(0.480, ys[s] + 0.026, zs[s]), Vector3(0.480, ys[s + 1] + 0.026, zs[s + 1]), Vector3(0.445, ys[s + 1] + 0.026, zs[s + 1]), vc)
		_quad(Vector3(0.480, ys[s] - 0.105, zs[s]), Vector3(0.445, ys[s] - 0.105, zs[s]), Vector3(0.445, ys[s + 1] - 0.105, zs[s + 1]), Vector3(0.480, ys[s + 1] - 0.105, zs[s + 1]), vc.darkened(0.16))
		_quad(Vector3(0.480, ys[s + 1] + 0.026, zs[s + 1]), Vector3(0.480, ys[s] + 0.026, zs[s]), Vector3(0.480, ys[s] - 0.105, zs[s]), Vector3(0.480, ys[s + 1] - 0.105, zs[s + 1]), vc.darkened(0.08))
	_quad(Vector3(-0.445, ys[0] + 0.026, zs[0]), Vector3(-0.480, ys[0] + 0.026, zs[0]), Vector3(-0.480, ys[0] - 0.105, zs[0]), Vector3(-0.445, ys[0] - 0.105, zs[0]), vc.darkened(0.12))
	_quad(Vector3(0.480, ys[0] + 0.026, zs[0]), Vector3(0.445, ys[0] + 0.026, zs[0]), Vector3(0.445, ys[0] - 0.105, zs[0]), Vector3(0.480, ys[0] - 0.105, zs[0]), vc.darkened(0.12))
	_quad(Vector3(-0.480, ys[ns] + 0.026, zs[ns]), Vector3(-0.445, ys[ns] + 0.026, zs[ns]), Vector3(-0.445, ys[ns] - 0.105, zs[ns]), Vector3(-0.480, ys[ns] - 0.105, zs[ns]), vc.darkened(0.18))
	_quad(Vector3(0.445, ys[ns] + 0.026, zs[ns]), Vector3(0.480, ys[ns] + 0.026, zs[ns]), Vector3(0.480, ys[ns] - 0.105, zs[ns]), Vector3(0.445, ys[ns] - 0.105, zs[ns]), vc.darkened(0.18))
	_cut()
	var wy: float = 0.316 + rt * 0.46
	var hw: float = minf(cw * 0.32, 0.064)
	for c: int in range(nb + 1):
		var xm: float = -0.45 + float(c) * cw
		_rod(Vector3(xm, wy, 0.432), Vector3(xm, wy, 0.458), rt * 1.18, dark, rt * 1.14, 8)
		_rod(Vector3(xm, wy, 0.454), Vector3(xm, wy, 0.466), rt * 0.72, mortar.lightened(0.08), rt * 0.62, 6)
		_rod(Vector3(xm, 0.924, -0.432), Vector3(xm, 0.966, -0.432), 0.012, BRASS, 0.006, 4)
	for c: int in range(nb):
		var px: float = -0.45 + (float(c) + 0.5) * cw
		_tri(Vector3(px - hw, 0.294, 0.452), Vector3(px + hw, 0.294, 0.452), Vector3(px, 0.212, 0.456), dark)
		_tri(Vector3(px + hw, 0.294, 0.436), Vector3(px - hw, 0.294, 0.436), Vector3(px, 0.220, 0.440), dark.darkened(0.15))
		_quad(Vector3(px - hw, 0.294, 0.436), Vector3(px - hw, 0.294, 0.452), Vector3(px, 0.212, 0.456), Vector3(px, 0.220, 0.440), TILE.darkened(0.12))
		_quad(Vector3(px + hw, 0.294, 0.452), Vector3(px + hw, 0.294, 0.436), Vector3(px, 0.220, 0.440), Vector3(px, 0.212, 0.456), TILE.darkened(0.12))
		_quad(Vector3(px - hw, 0.294, 0.436), Vector3(px + hw, 0.294, 0.436), Vector3(px + hw, 0.294, 0.452), Vector3(px - hw, 0.294, 0.452), TILE)
		_leaf(Vector3(px, 0.290, 0.454), Vector3(px, 0.224, 0.459), Vector3(0.012, 0.0, 0.0), mortar)
	_box(0.0, 0.845, -0.432, 0.94, 0.110, 0.095, mortar)
	_box(0.0, 0.912, -0.432, 0.96, 0.036, 0.108, dark)
	for sd_i: int in range(2):
		var sd: float = -1.0 if sd_i == 0 else 1.0
		_rod(Vector3(sd * 0.474, 0.215, 0.410), Vector3(sd * 0.488, 0.215, 0.410), 0.030, BRASS, 0.026, 6)
		_rod(Vector3(sd * 0.485, 0.215, 0.410), Vector3(sd * 0.496, 0.215, 0.410), 0.018, JADE, 0.014, 6)

func _make_ridge_crest() -> void:
	var body_c: Color = TILE.lerp(tint, 0.25)
	var dark_c: Color = TILE.lerp(IRON, 0.35)
	var trim_c: Color = CREAM.lerp(tint, 0.12)
	var ns: int = 7 + rows
	var nb: int = 6 + bays
	var lk: float = curve * 0.32
	for i: int in range(ns):
		var y0: float = 0.18 * sin(float(i) * PI * 0.125) if i < 4 else 0.18 + 0.68 * float(i - 4) / float(ns - 4)
		var y1: float = 0.18 * sin(float(i + 1) * PI * 0.125) if i + 1 < 4 else 0.18 + 0.68 * float(i - 3) / float(ns - 4)
		var hw0: float = clampf((0.39 + (0.065 + curve * 0.05) * cos((y0 / 0.86 - 0.68) * 10.5)) * sqrt(maxf(0.04, 1.0 - (y0 / 0.86) * (y0 / 0.86) * 0.96)), 0.06, 0.45)
		var hw1: float = clampf((0.39 + (0.065 + curve * 0.05) * cos((y1 / 0.86 - 0.68) * 10.5)) * sqrt(maxf(0.04, 1.0 - (y1 / 0.86) * (y1 / 0.86) * 0.96)), 0.06, 0.45)
		var ix0: float = 0.185 * sqrt(maxf(0.0, 1.0 - minf(1.0, y0 / 0.18) * minf(1.0, y0 / 0.18)))
		var ix1: float = 0.185 * sqrt(maxf(0.0, 1.0 - minf(1.0, y1 / 0.18) * minf(1.0, y1 / 0.18)))
		var zf0: float = 0.16 + lk * (y0 / 0.86) * (y0 / 0.86)
		var zf1: float = 0.16 + lk * (y1 / 0.86) * (y1 / 0.86)
		var zb0: float = -0.055 + lk * 0.20 * (y0 / 0.86) * (y0 / 0.86)
		var zb1: float = -0.055 + lk * 0.20 * (y1 / 0.86) * (y1 / 0.86)
		for si: int in range(2):
			var s: float = -1.0 if si == 0 else 1.0
			var xm0: float = maxf(ix0, hw0 - 0.065)
			var xm1: float = maxf(ix1, hw1 - 0.065)
			_quad(Vector3(minf(s * ix0, s * xm0), y0, zf0 - 0.038), Vector3(maxf(s * ix0, s * xm0), y0, zf0 - 0.038), Vector3(maxf(s * ix1, s * xm1), y1, zf1 - 0.038), Vector3(minf(s * ix1, s * xm1), y1, zf1 - 0.038), dark_c)
			_quad(Vector3(minf(s * xm0, s * hw0), y0, zf0 - (0.038 if s > 0.0 else 0.0)), Vector3(maxf(s * xm0, s * hw0), y0, zf0 - (0.0 if s > 0.0 else 0.038)), Vector3(maxf(s * xm1, s * hw1), y1, zf1 - (0.0 if s > 0.0 else 0.038)), Vector3(minf(s * xm1, s * hw1), y1, zf1 - (0.038 if s > 0.0 else 0.0)), body_c)
			_quad(Vector3(maxf(s * ix0, s * hw0), y0, zb0), Vector3(minf(s * ix0, s * hw0), y0, zb0), Vector3(minf(s * ix1, s * hw1), y1, zb1), Vector3(maxf(s * ix1, s * hw1), y1, zb1), body_c)
			_quad(Vector3(s * hw0, y0, zf0 if s > 0.0 else zb0), Vector3(s * hw0, y0, zb0 if s > 0.0 else zf0), Vector3(s * hw1, y1, zb1 if s > 0.0 else zf1), Vector3(s * hw1, y1, zf1 if s > 0.0 else zb1), trim_c)
			if i < 4: _quad(Vector3(s * ix0, y0, zb0 if s > 0.0 else zf0 - 0.038), Vector3(s * ix0, y0, zf0 - 0.038 if s > 0.0 else zb0), Vector3(s * ix1, y1, zf1 - 0.038 if s > 0.0 else zb1), Vector3(s * ix1, y1, zb1 if s > 0.0 else zf1 - 0.038), dark_c)
			_rod(Vector3(s * hw0, y0, zf0), Vector3(s * hw1, y1, zf1), 0.025, trim_c, 0.025 - 0.008 * y1 / 0.86, 6)
	for i: int in range(nb):
		var a0: float = float(i) / float(nb) * PI
		var a1: float = float(i + 1) / float(nb) * PI
		_quad(Vector3(cos(a0) * 0.255, sin(a0) * 0.255, -0.04), Vector3(cos(a0) * 0.255, sin(a0) * 0.255, -0.44), Vector3(cos(a1) * 0.255, sin(a1) * 0.255, -0.44), Vector3(cos(a1) * 0.255, sin(a1) * 0.255, -0.04), body_c)
		_quad(Vector3(cos(a0) * 0.185, sin(a0) * 0.18, -0.44), Vector3(cos(a0) * 0.185, sin(a0) * 0.18, -0.04), Vector3(cos(a1) * 0.185, sin(a1) * 0.18, -0.04), Vector3(cos(a1) * 0.185, sin(a1) * 0.18, -0.44), dark_c)
		_quad(Vector3(cos(a0) * 0.255, sin(a0) * 0.255, -0.44), Vector3(cos(a0) * 0.185, sin(a0) * 0.18, -0.44), Vector3(cos(a1) * 0.185, sin(a1) * 0.18, -0.44), Vector3(cos(a1) * 0.255, sin(a1) * 0.255, -0.44), trim_c)
		var oz_a: float = -0.44 + float(i % 2) * 0.002
		_rod(Vector3(cos(a0) * 0.255, sin(a0) * 0.255, oz_a), Vector3(cos(a1) * 0.255, sin(a1) * 0.255, oz_a), 0.017, trim_c, 0.017, 5)
	_box(-0.28, 0.026, -0.236, 0.13, 0.048, 0.412, body_c)
	_box(0.28, 0.026, -0.236, 0.13, 0.048, 0.412, body_c)
	_box(0.0, 0.85, 0.07 + lk * 0.5, 0.13, 0.04, 0.16 + lk, trim_c)
	_drum(0.76, 0.866, 0.072, 12, body_c)
	_cut()
	for si: int in range(2):
		var s: float = -1.0 if si == 0 else 1.0
		for k: int in range(8):
			var t0: float = float(k) / 8.0
			var t1: float = float(k + 1) / 8.0
			var u0: Vector3 = Vector3(s * (0.215 + 0.145 * (1.0 - 0.80 * t0) * cos(1.9 - t0 * 5.6)), 0.57 + 0.145 * (1.0 - 0.80 * t0) * sin(1.9 - t0 * 5.6), 0.0)
			var u1: Vector3 = Vector3(s * (0.215 + 0.145 * (1.0 - 0.80 * t1) * cos(1.9 - t1 * 5.6)), 0.57 + 0.145 * (1.0 - 0.80 * t1) * sin(1.9 - t1 * 5.6), 0.0)
			var kz: float = 0.156 + float(k % 4) * 0.0012
			_rod(Vector3(u0.x, u0.y, kz + lk * (u0.y / 0.86) * (u0.y / 0.86)), Vector3(u1.x, u1.y, kz + lk * (u1.y / 0.86) * (u1.y / 0.86)), 0.028 - 0.013 * t0, trim_c, 0.028 - 0.013 * t1, 6)
			if k < 6:
				var q0: float = float(k) / 6.0
				var q1: float = float(k + 1) / 6.0
				var l0: Vector3 = Vector3(s * (0.275 + 0.115 * (1.0 - 0.78 * q0) * cos(2.1 - q0 * 5.2)), 0.19 + 0.115 * (1.0 - 0.78 * q0) * sin(2.1 - q0 * 5.2), 0.0)
				var l1: Vector3 = Vector3(s * (0.275 + 0.115 * (1.0 - 0.78 * q1) * cos(2.1 - q1 * 5.2)), 0.19 + 0.115 * (1.0 - 0.78 * q1) * sin(2.1 - q1 * 5.2), 0.0)
				var lkz: float = 0.156 + float(k % 4) * 0.0012
				_rod(Vector3(l0.x, l0.y, lkz + lk * (l0.y / 0.86) * (l0.y / 0.86)), Vector3(l1.x, l1.y, lkz + lk * (l1.y / 0.86) * (l1.y / 0.86)), 0.024 - 0.010 * q0, trim_c, 0.024 - 0.010 * q1, 5)
		_rod(Vector3(s * 0.33, 0.56, 0.16 + lk * 0.42), Vector3(s * 0.455, 0.65, 0.15 + lk * 0.57), 0.019, trim_c, 0.014, 5)
		_rod(Vector3(s * 0.455, 0.65, 0.15 + lk * 0.57), Vector3(s * 0.405, 0.75, 0.15 + lk * 0.76), 0.014, trim_c, 0.008, 5)
		_leaf(Vector3(s * 0.32, 0.58, 0.145 + lk * 0.45), Vector3(s * 0.45, 0.65, 0.145 + lk * 0.57), Vector3(0.0, 0.036, 0.0), body_c)
		_leaf(Vector3(s * 0.38, 0.21, 0.145 + lk * 0.06), Vector3(s * 0.465, 0.30, 0.145 + lk * 0.12), Vector3(0.0, 0.030, 0.0), body_c)
		_rod(Vector3(s * 0.20, 0.44, -0.02), Vector3(s * 0.22, 0.15, -0.34), 0.018, IRON, 0.015, 5)
		_box(s * 0.32, 0.022, -0.24, 0.06, 0.036, 0.38, IRON)
	for k: int in range(8):
		var b0: float = float(k) / 8.0 * PI
		var b1: float = float(k + 1) / 8.0 * PI
		_rod(Vector3(cos(b0) * 0.205, sin(b0) * 0.202, 0.158 + lk * (sin(b0) * 0.235) * (sin(b0) * 0.235)), Vector3(cos(b1) * 0.205, sin(b1) * 0.202, 0.158 + lk * (sin(b1) * 0.235) * (sin(b1) * 0.235)), 0.018, trim_c, 0.018, 5)
		var kz_r: float = 0.166 + lk * 0.205 + float(k % 2) * 0.002
		_rod(Vector3(cos(float(k) * TAU / 8.0) * 0.115, 0.39 + sin(float(k) * TAU / 8.0) * 0.115, kz_r), Vector3(cos(float(k + 1) * TAU / 8.0) * 0.115, 0.39 + sin(float(k + 1) * TAU / 8.0) * 0.115, kz_r), 0.015, BRASS, 0.015, 5)
	for r: int in range(rows):
		var rz: float = -0.09 - 0.30 * float(r) / float(maxi(1, rows - 1)) if rows > 1 else -0.24
		for k: int in range(6):
			var rzk: float = rz + float(k % 2) * 0.002
			_rod(Vector3(cos(float(k) / 6.0 * PI) * 0.262, sin(float(k) / 6.0 * PI) * 0.262, rzk), Vector3(cos(float(k + 1) / 6.0 * PI) * 0.262, sin(float(k + 1) / 6.0 * PI) * 0.262, rzk), 0.014, IRON, 0.014, 5)
	_drum(0.86, 0.905, 0.080, 10, BRASS)
	_drum(0.90, 0.955, 0.052, 10, JADE)
	_drum(0.945, 0.99, 0.022, 8, BRASS)
	_cut()
	for k: int in range(6 + bays): _leaf(Vector3(cos(float(k) / float(6 + bays) * TAU) * 0.036, 0.39 + sin(float(k) / float(6 + bays) * TAU) * 0.036, 0.168 + lk * 0.205), Vector3(cos(float(k) / float(6 + bays) * TAU) * 0.104, 0.39 + sin(float(k) / float(6 + bays) * TAU) * 0.104, 0.176 + lk * 0.205), Vector3(-sin(float(k) / float(6 + bays) * TAU) * 0.019, cos(float(k) / float(6 + bays) * TAU) * 0.019, 0.0), trim_c if k % 2 == 0 else RED)
	_box(0.0, 0.39, 0.176 + lk * 0.205, 0.056, 0.056, 0.034, JADE)
	_box(0.0, 0.39, 0.178 + lk * 0.205, 0.072, 0.014, 0.036, BRASS)
	_box(0.0, 0.39, 0.181 + lk * 0.205, 0.014, 0.072, 0.034, BRASS)
	for k: int in range(4): _rod(Vector3(cos(0.16 * PI + float(k) * 0.17 * PI) * 0.232, sin(0.16 * PI + float(k) * 0.17 * PI) * 0.232, 0.146 + lk * (sin(0.16 * PI + float(k) * 0.17 * PI) * 0.270) * (sin(0.16 * PI + float(k) * 0.17 * PI) * 0.270)), Vector3(cos(0.16 * PI + float(k + 1) * 0.17 * PI) * 0.232, sin(0.16 * PI + float(k + 1) * 0.17 * PI) * 0.232, 0.146 + lk * (sin(0.16 * PI + float(k + 1) * 0.17 * PI) * 0.270) * (sin(0.16 * PI + float(k + 1) * 0.17 * PI) * 0.270)), 0.011, RED, 0.011, 4)
	for si: int in range(2):
		var s: float = -1.0 if si == 0 else 1.0
		for k: int in range(6): _rod(Vector3(s * (0.215 + 0.132 * (1.0 - 0.78 * float(k) / 6.0) * cos(1.9 - float(k) / 6.0 * 4.2)), 0.57 + 0.132 * (1.0 - 0.78 * float(k) / 6.0) * sin(1.9 - float(k) / 6.0 * 4.2), 0.174 + lk * ((0.57 + 0.132 * (1.0 - 0.78 * float(k) / 6.0) * sin(1.9 - float(k) / 6.0 * 4.2)) / 0.86) * ((0.57 + 0.132 * (1.0 - 0.78 * float(k) / 6.0) * sin(1.9 - float(k) / 6.0 * 4.2)) / 0.86)), Vector3(s * (0.215 + 0.132 * (1.0 - 0.78 * float(k + 1) / 6.0) * cos(1.9 - float(k + 1) / 6.0 * 4.2)), 0.57 + 0.132 * (1.0 - 0.78 * float(k + 1) / 6.0) * sin(1.9 - float(k + 1) / 6.0 * 4.2), 0.174 + lk * ((0.57 + 0.132 * (1.0 - 0.78 * float(k + 1) / 6.0) * sin(1.9 - float(k + 1) / 6.0 * 4.2)) / 0.86) * ((0.57 + 0.132 * (1.0 - 0.78 * float(k + 1) / 6.0) * sin(1.9 - float(k + 1) / 6.0 * 4.2)) / 0.86)), 0.010 - 0.005 * float(k) / 6.0, BRASS, 0.010 - 0.005 * float(k + 1) / 6.0, 4)
		for k: int in range(3 + bays): _rod(Vector3(s * clampf((0.39 + (0.065 + curve * 0.05) * cos(((0.08 + float(k) / float(2 + bays) * 0.78) - 0.68) * 10.5)) * sqrt(maxf(0.04, 1.0 - (0.08 + float(k) / float(2 + bays) * 0.78) * (0.08 + float(k) / float(2 + bays) * 0.78) * 0.96)), 0.06, 0.45), (0.08 + float(k) / float(2 + bays) * 0.78) * 0.86, 0.168 + lk * (0.08 + float(k) / float(2 + bays) * 0.78) * (0.08 + float(k) / float(2 + bays) * 0.78)), Vector3(s * clampf((0.39 + (0.065 + curve * 0.05) * cos(((0.08 + float(k) / float(2 + bays) * 0.78) - 0.68) * 10.5)) * sqrt(maxf(0.04, 1.0 - (0.08 + float(k) / float(2 + bays) * 0.78) * (0.08 + float(k) / float(2 + bays) * 0.78) * 0.96)), 0.06, 0.45), (0.08 + float(k) / float(2 + bays) * 0.78) * 0.86, 0.196 + lk * (0.08 + float(k) / float(2 + bays) * 0.78) * (0.08 + float(k) / float(2 + bays) * 0.78)), 0.011, BRASS, 0.008, 4)
		_box(s * 0.215, 0.57, 0.160 + lk * 0.439, 0.036, 0.036, 0.034, JADE)
		_box(s * 0.275, 0.19, 0.160 + lk * 0.049, 0.032, 0.032, 0.032, JADE)
		_leaf(Vector3(s * 0.068, 0.79, 0.14 + lk * 0.85), Vector3(s * 0.175, 0.935, 0.12 + lk * 0.95), Vector3(s * 0.022, 0.0, 0.014), BRASS)
		_leaf(Vector3(s * 0.055, 0.83, 0.06 + lk * 0.40), Vector3(s * 0.125, 0.955, 0.05 + lk * 0.45), Vector3(s * 0.018, 0.0, 0.012), trim_c)
		_box(s * 0.35, 0.04, 0.06, 0.14, 0.08, 0.22, BRASS)
		_rod(Vector3(s * 0.31, 0.04, 0.165), Vector3(s * 0.31, 0.04, 0.184), 0.012, IRON, 0.009, 4)
		_rod(Vector3(s * 0.39, 0.04, 0.165), Vector3(s * 0.39, 0.04, 0.184), 0.012, IRON, 0.009, 4)

func _make_ridge_stack() -> void:
	var nb: int = clampi(bays, 1, 10)
	var nr: int = clampi(rows, 1, 8)
	var sc: float = clampf(curve, 0.0, 0.38) * 0.5 / 0.1521
	var bw: float = 0.78 / float(nb)
	var ct: float = 0.69 + sc * 0.1521
	_box(0.0, 0.055, 0.0, 0.94, 0.11, 0.42, TILE)
	_drum(0.54, 0.69, 0.072, 12, TILE)
	for s: int in range(-1, 2, 2):
		_box(float(s) * 0.43, ct * 0.5, 0.0, 0.10, ct, 0.40, CREAM)
		_box(float(s) * 0.435, ct + 0.015, 0.0, 0.115, 0.04, 0.43, TILE)
	for i: int in range(nb + 1):
		var xp: float = -0.39 + float(i) * bw
		_box(xp, 0.07 + (0.31 + sc * xp * xp) * 0.5, 0.0, minf(0.032, bw * 0.24), 0.31 + sc * xp * xp, 0.27, CREAM)
	for r: int in range(nr + 2):
		var y0: float = 0.34 if r == 0 else 0.385 + float(r - 1) * 0.19 / float(nr)
		var y1: float = 0.39 if r == 0 else (0.625 if r == nr + 1 else y0 + 0.19 / float(nr) + 0.004)
		var hz: float = 0.162 if r == 0 else (0.186 if r == nr + 1 else (0.172 if r % 2 == 1 else 0.146) - float(r) * 0.004)
		var col: Color = CREAM if r == 0 else (TILE if r == nr + 1 else (tint if r % 2 == 1 else CREAM))
		for k: int in range(6):
			var xa: float = -0.39 + float(k) * 0.13
			_quad(Vector3(xa, y1 + sc * xa * xa, hz), Vector3(xa + 0.13, y1 + sc * (xa + 0.13) * (xa + 0.13), hz), Vector3(xa + 0.13, y0 + sc * (xa + 0.13) * (xa + 0.13), hz), Vector3(xa, y0 + sc * xa * xa, hz), col)
			_quad(Vector3(xa + 0.13, y1 + sc * (xa + 0.13) * (xa + 0.13), -hz), Vector3(xa, y1 + sc * xa * xa, -hz), Vector3(xa, y0 + sc * xa * xa, -hz), Vector3(xa + 0.13, y0 + sc * (xa + 0.13) * (xa + 0.13), -hz), col)
			_quad(Vector3(xa, y1 + sc * xa * xa, -hz), Vector3(xa + 0.13, y1 + sc * (xa + 0.13) * (xa + 0.13), -hz), Vector3(xa + 0.13, y1 + sc * (xa + 0.13) * (xa + 0.13), hz), Vector3(xa, y1 + sc * xa * xa, hz), col)
			_quad(Vector3(xa, y0 + sc * xa * xa, hz), Vector3(xa + 0.13, y0 + sc * (xa + 0.13) * (xa + 0.13), hz), Vector3(xa + 0.13, y0 + sc * (xa + 0.13) * (xa + 0.13), -hz), Vector3(xa, y0 + sc * xa * xa, -hz), col)
	_cut()
	for s: int in range(-1, 2, 2):
		_box(float(s) * 0.43, ct * 0.34, 0.0, 0.114, 0.026, 0.424, IRON)
		_box(float(s) * 0.43, ct * 0.80, 0.0, 0.114, 0.026, 0.424, IRON)
		_rod(Vector3(float(s) * 0.30, 0.09, 0.155), Vector3(float(s) * 0.395, 0.25 + sc * 0.1521, 0.155), 0.012, WOOD, -1, 6)
		_rod(Vector3(float(s) * 0.30, 0.09, -0.155), Vector3(float(s) * 0.395, 0.25 + sc * 0.1521, -0.155), 0.012, WOOD, -1, 6)
	for k: int in range(6):
		var xa: float = -0.39 + float(k) * 0.13
		_rod(Vector3(xa, 0.345 + sc * xa * xa, 0.166), Vector3(xa + 0.13, 0.345 + sc * (xa + 0.13) * (xa + 0.13), 0.166), 0.013, IRON, -1, 6)
		_rod(Vector3(xa, 0.345 + sc * xa * xa, -0.166), Vector3(xa + 0.13, 0.345 + sc * (xa + 0.13) * (xa + 0.13), -0.166), 0.013, IRON, -1, 6)
	for i: int in range(nb):
		var xp: float = -0.39 + float(i) * bw
		_box(xp + bw, 0.08 + (0.31 + sc * (xp + bw) * (xp + bw)) * 0.5, 0.0, minf(0.018, bw * 0.14), 0.31 + sc * (xp + bw) * (xp + bw), 0.33, WOOD)
		_rod(Vector3(xp + 0.008, 0.105, 0.0), Vector3(xp + bw - 0.008, 0.35 + sc * (xp + bw) * (xp + bw), 0.0), 0.008, JADE, -1, 6)
		_rod(Vector3(xp + 0.008, 0.35 + sc * xp * xp, 0.0), Vector3(xp + bw - 0.008, 0.105, 0.0), 0.008, JADE, -1, 6)
	_cut()
	_drum(0.68, 0.77, 0.048, 12, BRASS)
	_drum(0.76, 0.87, 0.036, 12, JADE)
	_rod(Vector3(0.0, 0.86, 0.0), Vector3(0.0, 0.99, 0.0), 0.018, BRASS, 0.003, 8)
	_box(0.0, 0.648, 0.0, 0.024, 0.036, 0.164, LIGHT)
	for s: int in range(-1, 2, 2):
		_rod(Vector3(float(s) * 0.435, ct + 0.02, 0.0), Vector3(float(s) * 0.482, ct + 0.055, 0.0), 0.018, BRASS, 0.012, 8)
		_rod(Vector3(float(s) * 0.482, ct + 0.055, 0.0), Vector3(float(s) * 0.464, minf(0.985, ct + 0.105), 0.0), 0.012, BRASS, 0.004, 8)
		_box(float(s) * 0.43, ct * 0.56, 0.0, 0.056, 0.17, 0.418, RED)
		_box(float(s) * 0.43, ct * 0.56, 0.0, 0.026, 0.056, 0.432, BRASS)
