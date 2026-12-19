@tool
extends "res://world/structure/StreetWorkshop.gd"

func _construct(kind: String) -> void:
	match kind:
		"BayWindow": _make_bay_window()
		"DiamondTransom": _make_diamond_transom()
		"PaperSlider": _make_paper_slider()
		"PanelSlider": _make_panel_slider()
		"StudDoor": _make_stud_door()
		"SixLight": _make_six_light()
		"Dormer": _make_dormer()
		"SillFrame": _make_sill_frame()
		_: push_error("Unknown member: " + kind)

func _make_bay_window() -> void:
	var wood_d: Color = WOOD.darkened(0.26)
	var wood_m: Color = WOOD.lerp(tint, 0.22)
	var red_t: Color = RED.darkened(0.10)
	var tile_d: Color = TILE.darkened(0.20)
	var brass_d: Color = BRASS.darkened(0.12)
	var nb: int = maxi(1, bays)
	var nr: int = maxi(1, rows)
	var nbk: int = clampi(nb + 1, 2, 6)
	var nt: int = clampi(nb + 3, 5, 11)
	var rs: int = 6
	var bw: float = 0.84 / float(nb)
	var rh: float = 0.354 / float(nr)
	var wx: float = 0.42
	var z0: float = -0.46
	var z1: float = 0.33
	var zm: float = -0.065
	var lr: float = minf(0.0052, minf(bw, rh) * 0.055)
	var dw: float = minf(0.036, bw * 0.28)
	_box(0.0, 0.195, -0.472, 0.92, 0.042, 0.052, wood_d)
	_box(0.0, 0.022, -0.472, 0.88, 0.044, 0.052, wood_d)
	_box(0.0, 0.222, -0.04, 0.94, 0.030, 0.89, wood_d)
	_box(0.0, 0.402, z1, 0.88, 0.028, 0.062, wood_d)
	_box(0.0, 0.785, z1, 0.88, 0.030, 0.062, wood_d)
	_box(0.0, 0.822, z1 + 0.008, 0.92, 0.034, 0.072, wood_m)
	_box(0.0, 0.312, z1, 0.84, 0.156, 0.028, CREAM)
	_box(0.0, 0.882, -0.468, 0.86, 0.128, 0.042, wood_d)
	for sxi: int in range(2):
		var sx: float = -1.0 if sxi == 0 else 1.0
		_box(sx * wx, 0.472, z0, 0.032, 0.944, 0.060, wood_d)
		_box(sx * wx, 0.525, z1, 0.032, 0.620, 0.060, wood_d)
		_box(sx * wx, 0.402, zm, 0.030, 0.028, 0.79, wood_d)
		_box(sx * wx, 0.785, zm, 0.030, 0.030, 0.79, wood_d)
		_box(sx * wx, 0.822, zm, 0.034, 0.034, 0.81, wood_m)
		_box(sx * wx, 0.312, zm, 0.014, 0.156, 0.76, CREAM)
		_box(sx * wx, 0.593, zm, 0.020, 0.365, 0.044, wood_m)
		if sxi == 0: _tri(Vector3(-wx, 0.838, -0.46), Vector3(-wx, 0.838, 0.35), Vector3(-wx, 0.932 + curve * 0.027, -0.46), wood_d)
		else: _tri(Vector3(wx, 0.838, 0.35), Vector3(wx, 0.838, -0.46), Vector3(wx, 0.932 + curve * 0.027, -0.46), wood_d)
	for i: int in range(nbk):
		var bx: float = lerpf(-0.39, 0.39, float(i) / float(nbk - 1))
		_box(bx, 0.175, -0.08, 0.026, 0.032, 0.76, wood_d)
		_box(bx, 0.090, -0.43, 0.028, 0.170, 0.072, wood_d)
	for i: int in range(1, nb): _box(-wx + bw * float(i), 0.593, z1, 0.020, 0.365, 0.046, wood_m)
	for ix: int in range(rs):
		var x0: float = lerpf(-0.496, 0.496, float(ix) / float(rs))
		var x1: float = lerpf(-0.496, 0.496, float(ix + 1) / float(rs))
		var u0: float = x0 / 0.496
		var u1: float = x1 / 0.496
		for iz: int in range(2):
			var v0: float = float(iz) * 0.5
			var v1: float = float(iz + 1) * 0.5
			var rz0: float = lerpf(-0.495, 0.495, v0)
			var rz1: float = lerpf(-0.495, 0.495, v1)
			var y00: float = lerpf(0.952, 0.868, v0) - curve * 0.075 * sin(v0 * PI) + curve * 0.11 * u0 * u0 * (0.35 + 0.65 * v0)
			var y10: float = lerpf(0.952, 0.868, v0) - curve * 0.075 * sin(v0 * PI) + curve * 0.11 * u1 * u1 * (0.35 + 0.65 * v0)
			var y01: float = lerpf(0.952, 0.868, v1) - curve * 0.075 * sin(v1 * PI) + curve * 0.11 * u0 * u0 * (0.35 + 0.65 * v1)
			var y11: float = lerpf(0.952, 0.868, v1) - curve * 0.075 * sin(v1 * PI) + curve * 0.11 * u1 * u1 * (0.35 + 0.65 * v1)
			_quad(Vector3(x0, y00, rz0), Vector3(x0, y01, rz1), Vector3(x1, y11, rz1), Vector3(x1, y10, rz0), TILE)
			_quad(Vector3(x0, y00 - 0.020, rz0), Vector3(x1, y10 - 0.020, rz0), Vector3(x1, y11 - 0.020, rz1), Vector3(x0, y01 - 0.020, rz1), wood_d)
			if iz == 1: _quad(Vector3(x0, y01 - 0.020, rz1), Vector3(x1, y11 - 0.020, rz1), Vector3(x1, y11, rz1), Vector3(x0, y01, rz1), tile_d)
			if iz == 0: _quad(Vector3(x1, y10 - 0.020, rz0), Vector3(x0, y00 - 0.020, rz0), Vector3(x0, y00, rz0), Vector3(x1, y10, rz0), wood_d)
			if ix == 0: _quad(Vector3(x0, y00 - 0.020, rz0), Vector3(x0, y01 - 0.020, rz1), Vector3(x0, y01, rz1), Vector3(x0, y00, rz0), wood_d)
			if ix == rs - 1: _quad(Vector3(x1, y11 - 0.020, rz1), Vector3(x1, y10 - 0.020, rz0), Vector3(x1, y10, rz0), Vector3(x1, y11, rz1), wood_d)
	_cut()
	_box(0.0, 0.165, 0.285, 0.84, 0.022, 0.044, wood_m)
	_rod(Vector3(-0.43, 0.376, z1 + 0.017), Vector3(0.43, 0.376, z1 + 0.017), 0.008, red_t, -1, 4)
	_rod(Vector3(-0.43, 0.248, z1 + 0.017), Vector3(0.43, 0.248, z1 + 0.017), 0.008, red_t, -1, 4)
	for sxi: int in range(2):
		var sx: float = -1.0 if sxi == 0 else 1.0
		_rod(Vector3(sx * (wx + 0.010), 0.376, -0.44), Vector3(sx * (wx + 0.010), 0.376, 0.32), 0.007, red_t, -1, 4)
		_rod(Vector3(sx * (wx + 0.010), 0.248, -0.44), Vector3(sx * (wx + 0.010), 0.248, 0.32), 0.007, red_t, -1, 4)
		for j: int in range(1, nr): _rod(Vector3(sx * wx, 0.416 + rh * float(j), -0.44), Vector3(sx * wx, 0.416 + rh * float(j), 0.31), 0.008, wood_m, -1, 4)
	for i: int in range(nbk):
		var bx: float = lerpf(-0.39, 0.39, float(i) / float(nbk - 1))
		for s: int in range(2):
			var t0: float = float(s) * 0.5
			var t1: float = float(s + 1) * 0.5
			_rod(Vector3(bx, lerpf(0.032, 0.165, t0) - (0.020 + curve * 0.10) * sin(t0 * PI), lerpf(-0.42, 0.285, t0)), Vector3(bx, lerpf(0.032, 0.165, t1) - (0.020 + curve * 0.10) * sin(t1 * PI), lerpf(-0.42, 0.285, t1)), 0.012, wood_m, -1, 5)
	for j: int in range(1, nr): _box(0.0, 0.416 + rh * float(j), z1, 0.84, 0.016, 0.040, wood_m)
	for j: int in range(nr):
		var ry0: float = 0.416 + rh * float(j)
		var ry1: float = ry0 + rh
		for i: int in range(nb):
			var fx0: float = -wx + bw * float(i)
			var fx1: float = fx0 + bw
			var fxc: float = (fx0 + fx1) * 0.5
			_rod(Vector3(fx0, ry0, z1), Vector3(fxc if j == nr - 1 else fx1, ry1, z1), lr, red_t if j == nr - 1 else wood_d, -1, 4)
			_rod(Vector3(fxc if j == nr - 1 else fx0, ry1, z1), Vector3(fx1, ry0, z1), lr, red_t if j == nr - 1 else wood_d, -1, 4)
		for sxi: int in range(2):
			var sx: float = -1.0 if sxi == 0 else 1.0
			for k: int in range(2):
				var sz0: float = lerpf(-0.43, 0.30, float(k) * 0.5)
				var sz1: float = lerpf(-0.43, 0.30, float(k + 1) * 0.5)
				var szc: float = (sz0 + sz1) * 0.5
				_rod(Vector3(sx * wx, ry0, sz0), Vector3(sx * wx, ry1, szc if j == nr - 1 else sz1), lr, red_t if j == nr - 1 else wood_d, -1, 4)
				_rod(Vector3(sx * wx, ry1, szc if j == nr - 1 else sz0), Vector3(sx * wx, ry0, sz1), lr, red_t if j == nr - 1 else wood_d, -1, 4)
	for ir: int in range(4):
		var rx0: float = lerpf(-0.492, 0.492, float(ir) * 0.25)
		var rx1: float = lerpf(-0.492, 0.492, float(ir + 1) * 0.25)
		var ru0: float = rx0 / 0.496
		var ru1: float = rx1 / 0.496
		_rod(Vector3(rx0, 0.960 + curve * 0.0385 * ru0 * ru0, -0.484), Vector3(rx1, 0.960 + curve * 0.0385 * ru1 * ru1, -0.484), 0.013, tile_d, -1, 5)
	for it: int in range(nt):
		var tx: float = lerpf(-0.470, 0.470, float(it) / float(nt - 1))
		var tu: float = tx / 0.496
		var ty0: float = 0.952 + curve * 0.0385 * tu * tu
		var tym: float = 0.910 - curve * 0.075 + curve * 0.07425 * tu * tu
		var ty1: float = 0.868 + curve * 0.11 * tu * tu
		_rod(Vector3(tx, ty0 + 0.007, -0.486), Vector3(tx, tym + 0.007, 0.0), 0.010, tile_d, -1, 5)
		_rod(Vector3(tx, tym + 0.007, 0.0), Vector3(tx, ty1 + 0.007, 0.490), 0.010, tile_d, -1, 5)
		_rod(Vector3(tx, ty0 - 0.028, -0.450), Vector3(tx, tym - 0.028, 0.0), 0.008, wood_m, -1, 4)
		_rod(Vector3(tx, tym - 0.028, 0.0), Vector3(tx, ty1 - 0.028, 0.455), 0.008, wood_m, -1, 4)
	_cut()
	_box(0.0, 0.954, -0.492, 0.94, 0.020, 0.014, IRON)
	_box(0.0, 0.54, z1 + 0.026, 0.016, 0.056, 0.012, BRASS)
	_rod(Vector3(0.0, 0.515, z1 + 0.036), Vector3(0.0, 0.565, z1 + 0.036), 0.006, BRASS, -1, 5)
	for i: int in range(nb):
		var px: float = -wx + bw * (float(i) + 0.5)
		var cy: float = 0.416 + rh * (float(nr) - 0.5)
		var bz: float = z1 + 0.0165
		var jz: float = z1 + 0.0185
		_quad(Vector3(px, 0.312 - dw * 1.15, bz), Vector3(px + dw * 1.15, 0.312, bz), Vector3(px, 0.312 + dw * 1.15, bz), Vector3(px - dw * 1.15, 0.312, bz), brass_d)
		_quad(Vector3(px, 0.312 - dw * 0.84, jz), Vector3(px + dw * 0.84, 0.312, jz), Vector3(px, 0.312 + dw * 0.84, jz), Vector3(px - dw * 0.84, 0.312, jz), JADE)
		_quad(Vector3(px, cy - 0.011, z1 + 0.006), Vector3(px + 0.011, cy, z1 + 0.006), Vector3(px, cy + 0.011, z1 + 0.006), Vector3(px - 0.011, cy, z1 + 0.006), LIGHT)
	for sxi: int in range(2):
		var sx: float = -1.0 if sxi == 0 else 1.0
		var ypk: float = 0.952 + curve * 0.0385
		_rod(Vector3(sx * 0.486, ypk + 0.006, -0.486), Vector3(sx * 0.499, ypk + 0.028, -0.486), 0.014, BRASS, 0.005, 6)
		_rod(Vector3(sx * 0.43, 0.806, 0.345), Vector3(sx * 0.43, 0.766, 0.345), 0.011, red_t, 0.003, 5)
		_rod(Vector3(sx * (wx - 0.008), 0.47, z1 + 0.030), Vector3(sx * (wx - 0.008), 0.51, z1 + 0.030), 0.005, BRASS, -1, 4)
		_rod(Vector3(sx * (wx - 0.008), 0.67, z1 + 0.030), Vector3(sx * (wx - 0.008), 0.71, z1 + 0.030), 0.005, BRASS, -1, 4)
		for k: int in range(2):
			var sz: float = lerpf(-0.43, 0.30, (float(k) + 0.5) * 0.5)
			var bx0: float = sx * (wx + 0.009)
			var jx0: float = sx * (wx + 0.011)
			if sxi == 0:
				_quad(Vector3(bx0, 0.270, sz), Vector3(bx0, 0.312, sz + 0.042), Vector3(bx0, 0.354, sz), Vector3(bx0, 0.312, sz - 0.042), brass_d)
				_quad(Vector3(jx0, 0.281, sz), Vector3(jx0, 0.312, sz + 0.031), Vector3(jx0, 0.343, sz), Vector3(jx0, 0.312, sz - 0.031), JADE)
			else: _quad(Vector3(bx0, 0.270, sz), Vector3(bx0, 0.312, sz - 0.042), Vector3(bx0, 0.354, sz), Vector3(bx0, 0.312, sz + 0.042), brass_d)
			_quad(Vector3(jx0, 0.281, sz), Vector3(jx0, 0.312, sz - 0.031), Vector3(jx0, 0.343, sz), Vector3(jx0, 0.312, sz + 0.031), JADE)
	for i: int in range(nbk):
		var bx: float = lerpf(-0.39, 0.39, float(i) / float(nbk - 1))
		_box(bx, 0.175, -0.445, 0.034, 0.022, 0.016, IRON)
		_rod(Vector3(bx - 0.018, 0.175, 0.285), Vector3(bx + 0.018, 0.175, 0.285), 0.006, BRASS, -1, 5)
		_quad(Vector3(bx - 0.010, 0.812, z1 + 0.046), Vector3(bx + 0.010, 0.812, z1 + 0.046), Vector3(bx + 0.010, 0.832, z1 + 0.046), Vector3(bx - 0.010, 0.832, z1 + 0.046), brass_d)
	for it: int in range(nt):
		var tx: float = lerpf(-0.470, 0.470, float(it) / float(nt - 1))
		var tu: float = tx / 0.496
		var ty1: float = 0.868 + curve * 0.11 * tu * tu
		_rod(Vector3(tx, ty1 + 0.006, 0.480), Vector3(tx, ty1 + 0.006, 0.499), 0.015, red_t, -1, 6)
		_quad(Vector3(tx, ty1 - 0.001, 0.4995), Vector3(tx + 0.007, ty1 + 0.006, 0.4995), Vector3(tx, ty1 + 0.013, 0.4995), Vector3(tx - 0.007, ty1 + 0.006, 0.4995), BRASS)

func _make_diamond_transom() -> void:
	var drop: float = curve * 0.42
	var sh_y: float = 0.93 - drop
	var dx: float = 0.84 / float(bays)
	var ring: Array[Vector2] = [Vector2(-0.076, -0.35), Vector2(-0.076, 0.35), Vector2(-0.062, 0.35), Vector2(-0.062, 0.366), Vector2(-0.014, 0.366), Vector2(-0.014, 0.35), Vector2(0.0, 0.35), Vector2(0.0, 0.47), Vector2(0.036, 0.47), Vector2(0.036, -0.45), Vector2(0.0, -0.45), Vector2(0.0, -0.35)]
	_box(0.0, 0.04, 0.0, 1.0, 0.08, 0.86, WOOD)
	_box(0.0, 0.022, 0.39, 0.98, 0.032, 0.22, TILE)
	_box(0.0, 0.098, 0.0, 0.90, 0.044, 0.60, CREAM)
	for s in [-1.0, 1.0]:
		_box(s * 0.468, (0.09 + sh_y) * 0.5, 0.0, 0.064, sh_y - 0.05, 0.78, WOOD)
		_box(s * 0.434, (0.07 + sh_y) * 0.5, 0.0, 0.026, sh_y - 0.15, 0.52, tint)
		_box(s * 0.472, sh_y + 0.018, 0.01, 0.056, 0.048, 0.94, TILE)
	for i in range(10):
		var t0: float = float(i) * 0.2 - 1.0
		for k in range(12):
			_quad(Vector3(t0 * 0.48, 0.93 - drop * t0 * t0 + ring[k].x, ring[k].y), Vector3((t0 + 0.2) * 0.48, 0.93 - drop * (t0 + 0.2) * (t0 + 0.2) + ring[k].x, ring[k].y), Vector3((t0 + 0.2) * 0.48, 0.93 - drop * (t0 + 0.2) * (t0 + 0.2) + ring[(k + 1) % 12].x, ring[(k + 1) % 12].y), Vector3(t0 * 0.48, 0.93 - drop * t0 * t0 + ring[(k + 1) % 12].x, ring[(k + 1) % 12].y), TILE if k >= 6 and k <= 10 else (CREAM if k >= 2 and k <= 4 else WOOD))
	_cut()
	for i in range(bays + 1):
		var sx: float = -0.42 + dx * float(i)
		_box(sx, 0.491 - drop * sx * sx / 0.4608, 0.0, 0.020, 0.756 - drop * sx * sx / 0.2304, 0.28, WOOD)
		_box(sx, 0.138, 0.0, 0.030, 0.044, 0.36, IRON)
	for bi in range(bays):
		var bx: float = -0.42 + dx * float(bi)
		var btop: float = 0.844 - drop * maxf(absf(bx), absf(bx + dx)) * maxf(absf(bx), absf(bx + dx)) / 0.2304
		var dy: float = (btop - 0.12) / float(rows)
		_rod(Vector3(bx, btop, 0.0), Vector3(bx + dx, btop, 0.0), 0.012, WOOD, -1, 4)
		_rod(Vector3(bx, btop, 0.0), Vector3(bx + dx * 0.5, 0.858 - drop * (bx + dx * 0.5) * (bx + dx * 0.5) / 0.2304, 0.0), 0.009, IRON, -1, 4)
		_rod(Vector3(bx + dx * 0.5, 0.858 - drop * (bx + dx * 0.5) * (bx + dx * 0.5) / 0.2304, 0.0), Vector3(bx + dx, btop, 0.0), 0.009, IRON, -1, 4)
		for ri in range(rows):
			var c: Vector3 = Vector3(bx + dx * 0.5, 0.12 + dy * (float(ri) + 0.5), 0.0)
			for k in range(4):
				_rod(c + (Vector3(0.0, dy * 0.5, 0.0) if k % 2 == 0 else Vector3(dx * 0.5, 0.0, 0.0)) * (1.0 if k < 2 else -1.0), c + (Vector3(dx * 0.5, 0.0, 0.0) if k % 2 == 0 else Vector3(0.0, -dy * 0.5, 0.0)) * (1.0 if k < 2 else -1.0), 0.011, WOOD, -1, 4)
	_cut()
	_drum(0.958, 0.988, 0.036, 8, BRASS)
	_drum(0.982, 1.0, 0.016, 6, JADE)
	_box(0.0, 0.056, 0.436, 0.09, 0.044, 0.032, BRASS)
	for s in [-1.0, 1.0]:
		_box(s * 0.468, (0.10 + sh_y) * 0.5, 0.398, 0.034, (sh_y - 0.14) * 0.56, 0.028, RED)
		_rod(Vector3(s * 0.468, 0.075, 0.40), Vector3(s * 0.425, 0.145, 0.24), 0.011, BRASS, 0.006, 5)
	for i in range(10):
		_tri(Vector3((float(i) * 0.2 - 0.9) * 0.48 - 0.024, 0.964 - drop * (float(i) * 0.2 - 0.9) * (float(i) * 0.2 - 0.9), 0.468), Vector3((float(i) * 0.2 - 0.9) * 0.48 + 0.024, 0.964 - drop * (float(i) * 0.2 - 0.9) * (float(i) * 0.2 - 0.9), 0.468), Vector3((float(i) * 0.2 - 0.9) * 0.48, 0.99 - drop * (float(i) * 0.2 - 0.9) * (float(i) * 0.2 - 0.9), 0.456), BRASS)
	for idx in range(bays * rows):
		var bx: float = -0.42 + dx * float(int(floor(float(idx) / float(rows) + 0.0001)))
		var dy: float = (0.844 - drop * maxf(absf(bx), absf(bx + dx)) * maxf(absf(bx), absf(bx + dx)) / 0.2304 - 0.12) / float(rows)
		var c: Vector3 = Vector3(bx + dx * 0.5, 0.12 + dy * (float(idx % rows) + 0.5), 0.0)
		_rod(c + Vector3(0.0, 0.0, -0.048), c + Vector3(0.0, 0.0, 0.048), 0.020, BRASS, -1, 6)
		_rod(c + Vector3(0.0, 0.0, 0.044), c + Vector3(0.0, 0.0, 0.068), 0.010, LIGHT, 0.005, 5)
		for k in range(4):
			_leaf(c, c + (Vector3(0.0, dy * 0.5, 0.0) if k < 2 else Vector3(dx * 0.5, 0.0, 0.0)) * (1.0 if k % 2 == 0 else -1.0), Vector3(dx * 0.12, 0.0, 0.020) if k < 2 else Vector3(0.0, dy * 0.12, 0.020), JADE)

func _make_paper_slider() -> void:
	var nb: int = maxi(1, bays)
	var cv: float = maxf(0.0, curve) * 0.14
	var wf: Color = WOOD.lerp(tint, 0.18)
	_box(0.0, 0.018, 0.0, 1.0, 0.036, 0.96, TILE)
	_box(0.0, 0.049, 0.0, 0.96, 0.026, 0.86, wf)
	_box(0.0, 0.773, 0.0, 0.876, 0.042, 0.84, wf)
	_box(0.0, 0.830, 0.0, 0.872, 0.072, 0.012, LIGHT)
	_box(0.0, 0.876, 0.0, 0.992, 0.024, 0.88, wf)
	for k: int in range(5):
		var kh: float = cv * sin(PI * (float(k) + 0.5) / 5.0)
		_box(-0.396 + float(k) * 0.198, 0.876 + kh * 0.5, 0.0, 0.190, 0.020 + kh, 0.72, RED)
		_box(-0.396 + float(k) * 0.198, 0.892 + kh, 0.0, 0.194, 0.026, 0.96, TILE)
	for s: int in range(-1, 2, 2):
		var lx: float = float(s) * 0.20
		var lz: float = float(-s) * 0.16
		_box(float(s) * 0.467, 0.460, 0.0, 0.062, 0.848, 0.86, wf)
		_box(lx, 0.257, lz, 0.396, 0.034, 0.114, wf)
		_box(lx, 0.171, lz, 0.396, 0.142, 0.056, RED)
		_box(lx, 0.494, lz, 0.396, 0.444, 0.008, CREAM)
		for f: int in range(-1, 2, 2):
			_box(lx, 0.408 + float(f) * 0.325, lz, 0.396, 0.038, 0.114, wf)
			_box(lx + float(f) * 0.216, 0.408, lz, 0.040, 0.688, 0.120, wf)
	_cut()
	_box(0.0, 0.068, 0.0, 0.880, 0.016, 0.08, wf)
	_box(0.0, 0.748, 0.0, 0.880, 0.016, 0.08, wf)
	for b: int in range(nb):
		_box(-0.436 + (float(b) + 0.5) * (0.872 / float(nb)), 0.830, 0.0, 0.012, 0.072, 0.068, wf)
	for s: int in range(-1, 2, 2):
		_box(0.0, 0.064, float(-s) * 0.16, 0.872, 0.008, 0.04, IRON)
		_box(0.0, 0.751, float(-s) * 0.16, 0.872, 0.008, 0.04, IRON)
		_box(0.0, 0.069, float(s) * 0.34, 0.876, 0.016, 0.12, wf)
		_box(float(s) * 0.20, 0.068, float(-s) * 0.16, 0.380, 0.014, 0.132, BRASS)
		for b: int in range(1, nb):
			_box(float(s) * 0.20 - 0.196 + float(b) * (0.392 / float(nb)), 0.494, float(-s) * 0.16, 0.010, 0.444, 0.056, wf)
		for r: int in range(1, maxi(1, rows)):
			_box(float(s) * 0.20, 0.274 + float(r) * (0.440 / float(maxi(1, rows))), float(-s) * 0.16, 0.392, 0.010, 0.048, wf)
	_cut()
	_drum(0.062, 0.076, 0.020, 14, BRASS)
	_drum(0.898 + cv, 0.922 + cv, 0.056, 18, TILE)
	_drum(0.920 + cv, 0.942 + cv, 0.030, 16, BRASS)
	for k: int in range(4):
		_rod(Vector3(-0.396 + float(k) * 0.198, 0.905 + cv * sin(PI * (float(k) + 0.5) / 5.0), 0.0), Vector3(-0.198 + float(k) * 0.198, 0.905 + cv * sin(PI * (float(k) + 1.5) / 5.0), 0.0), 0.010, BRASS, -1, 6)
	for s: int in range(-1, 2, 2):
		for f: int in range(-1, 2, 2):
			_box(float(s) * 0.467, 0.462 + float(f) * 0.396, 0.0, 0.066, 0.036, 0.90, BRASS)
			_rod(Vector3(float(s) * 0.436, 0.794, float(f) * 0.30), Vector3(float(s) * 0.320, 0.866, float(f) * 0.30), 0.011, wf, -1, 6)
			_box(float(s) * 0.416, 0.420, float(-s) * 0.16 + float(f) * 0.064, 0.018, 0.095, 0.014, BRASS)
			_rod(Vector3(float(s) * 0.416, 0.388, float(-s) * 0.16 + float(f) * 0.075), Vector3(float(s) * 0.416, 0.452, float(-s) * 0.16 + float(f) * 0.075), 0.008, BRASS, -1, 8)
			_leaf(Vector3(float(s) * 0.20 - 0.065, 0.171, float(-s) * 0.16 + float(f) * 0.036), Vector3(float(s) * 0.20 + 0.065, 0.171, float(-s) * 0.16 + float(f) * 0.036), Vector3(0.0, 0.044, 0.0), JADE)

func _make_panel_slider() -> void:
	var nb: int = clampi(bays, 1, 10)
	var lw: float = 0.904 / float(nb)
	var w_dk: Color = WOOD.darkened(0.14)
	_box(0.0, 0.023, 0.0, 1.0, 0.046, 0.90, CREAM)
	_box(0.0, 0.892, 0.0, 1.0, 0.048, 0.68, w_dk)
	_box(0.0, 0.877, 0.35, 1.0, 0.074, 0.08, w_dk)
	for s: float in [-1.0, 1.0]:
		_box(s * 0.476, 0.096, 0.0, 0.048, 0.10, 0.72, CREAM)
		_box(s * 0.478, 0.507, 0.0, 0.044, 0.722, 0.64, WOOD)
		_box(s * 0.432, 0.812, 0.26, 0.048, 0.056, 0.11, w_dk)
		_box(s * 0.479, 0.935, 0.0, 0.042, 0.056, 0.82, TILE.darkened(0.10))
	for k: int in range(5):
		var kx: float = -0.38 + float(k) * 0.19
		var ky: float = 0.942 + clampf(curve, 0.0, 0.38) * 0.12 * (1.0 - 4.0 * kx * kx)
		_box(kx, 0.5 * (0.912 + ky), 0.015, 0.184, ky - 0.912, 0.91, TILE)
	for i: int in range(nb):
		var tz: float = 0.12 if (nb <= 2 or (((nb - 1) >> 1) - (i if i < (nb >> 1) else nb - 1 - i)) % 2 == 0) else -0.12
		_box(-0.452 + (float(i) + 0.5) * lw, 0.458, tz, lw - 0.008, 0.804, 0.08, WOOD.lerp(tint, 0.32))
	_cut()
	_drum(0.046, 0.064, 0.024, 8, BRASS)
	for zt: float in [-0.12, 0.12]:
		_box(0.0, 0.054, zt, 0.904, 0.016, 0.05, IRON)
		_box(0.0, 0.896, zt, 0.904, 0.018, 0.05, IRON)
	for i: int in range(nb):
		var tz: float = 0.12 if (nb <= 2 or (((nb - 1) >> 1) - (i if i < (nb >> 1) else nb - 1 - i)) % 2 == 0) else -0.12
		var lx: float = -0.452 + (float(i) + 0.5) * lw
		_box(lx, 0.088, tz, lw - 0.008, 0.060, 0.144, IRON)
		_box(lx, 0.873, tz, (lw - 0.008) * 0.34, 0.030, 0.11, IRON)
		for es: float in [-1.0, 1.0]:
			_box(lx + es * (lw * 0.5 - 0.016), 0.486, tz, 0.024, 0.736, 0.14, w_dk)
			_quad(Vector3(lx + es * (lw * 0.5 - 0.016) - 0.008, 0.122, tz + 0.075), Vector3(lx + es * (lw * 0.5 - 0.016) + 0.008, 0.122, tz + 0.075), Vector3(lx + es * (lw * 0.5 - 0.016) + 0.008, 0.850, tz + 0.075), Vector3(lx + es * (lw * 0.5 - 0.016) - 0.008, 0.850, tz + 0.075), BRASS)
		for r: int in range(1, clampi(rows, 1, 8)):
			_box(lx, 0.118 + float(r) * (0.736 / float(clampi(rows, 1, 8))), tz, lw - 0.056, 0.022, 0.132, w_dk)
	_cut()
	_box(0.0, 0.876, 0.398, 0.24, 0.056, 0.024, BRASS)
	_box(0.0, 0.876, 0.412, 0.214, 0.038, 0.018, RED)
	_rod(Vector3(-0.145, 0.876, 0.386), Vector3(-0.145, 0.876, 0.422), 0.011, LIGHT, -1, 6)
	_rod(Vector3(0.145, 0.876, 0.386), Vector3(0.145, 0.876, 0.422), 0.011, LIGHT, -1, 6)
	for k: int in range(6):
		var rx: float = -0.45 + float(k) * 0.18
		_rod(Vector3(rx, 0.946 + clampf(curve, 0.0, 0.38) * 0.12 * (1.0 - 4.0 * rx * rx), -0.44), Vector3(rx, 0.946 + clampf(curve, 0.0, 0.38) * 0.12 * (1.0 - 4.0 * rx * rx), 0.46), 0.008, TILE.darkened(0.10), -1, 6)
	for i: int in range(nb):
		var tz: float = 0.12 if (nb <= 2 or (((nb - 1) >> 1) - (i if i < (nb >> 1) else nb - 1 - i)) % 2 == 0) else -0.12
		var lx: float = -0.452 + (float(i) + 0.5) * lw
		var hx: float = lx + (1.0 if (nb == 1 or i < (nb >> 1)) else -1.0) * (lw * 0.5 - minf(0.032, lw * 0.25))
		_rod(Vector3(hx, 0.39, tz + (0.14 if tz > 0.0 else 0.12)), Vector3(hx, 0.53, tz + (0.14 if tz > 0.0 else 0.12)), 0.008, BRASS, -1, 6)
		_quad(Vector3(lx, 0.854 - 0.368 / float(clampi(rows, 1, 8)) - minf(0.032, 0.24 / float(clampi(rows, 1, 8))), tz + 0.048), Vector3(lx + minf(0.022, lw * 0.16), 0.854 - 0.368 / float(clampi(rows, 1, 8)), tz + 0.048), Vector3(lx, 0.854 - 0.368 / float(clampi(rows, 1, 8)) + minf(0.032, 0.24 / float(clampi(rows, 1, 8))), tz + 0.048), Vector3(lx - minf(0.022, lw * 0.16), 0.854 - 0.368 / float(clampi(rows, 1, 8)), tz + 0.048), JADE)
		for sy: float in [0.40, 0.52]:
			_rod(Vector3(hx, sy, tz + 0.06), Vector3(hx, sy, tz + (0.14 if tz > 0.0 else 0.12)), 0.005, BRASS, -1, 6)

func _make_stud_door() -> void:
	var n_roof: int = maxi(4, mini(9, bays + 2))
	var cols: int = maxi(2, mini(4, (bays + 3) >> 1))
	var r_cnt: int = maxi(1, mini(6, rows))
	_box(0.0, 0.036, 0.05, 0.72, 0.072, 0.56, CREAM)
	_box(0.0, 0.440, -0.25, 0.86, 0.880, 0.08, WOOD)
	for s: int in [-1, 1]:
		_box(s * 0.39, 0.440, -0.02, 0.10, 0.840, 0.48, CREAM)
		_box(s * 0.39, 0.052, 0.03, 0.125, 0.104, 0.58, CREAM)
		_box(s * 0.17, 0.396, -0.06, 0.332, 0.656, 0.16, RED)
	_box(0.0, 0.742, 0.02, 0.90, 0.044, 0.58, WOOD)
	_box(0.0, 0.804, -0.11, 0.69, 0.088, 0.04, LIGHT)
	for i: int in n_roof:
		var t0: float = float(i) / float(n_roof) * 2.0 - 1.0
		var t1: float = float(i + 1) / float(n_roof) * 2.0 - 1.0
		var l0: float = curve * (0.11 * (1.0 - t0 * t0) + 0.09 * t0 * t0 * t0 * t0)
		var l1: float = curve * (0.11 * (1.0 - t1 * t1) + 0.09 * t1 * t1 * t1 * t1)
		_quad(Vector3(t0 * 0.48, 0.868 + l0, 0.47), Vector3(t1 * 0.48, 0.868 + l1, 0.47), Vector3(t1 * 0.48, 0.910 + l1, 0.0), Vector3(t0 * 0.48, 0.910 + l0, 0.0), TILE)
		_quad(Vector3(t0 * 0.48, 0.844 + l0, 0.47), Vector3(t1 * 0.48, 0.844 + l1, 0.47), Vector3(t1 * 0.48, 0.868 + l1, 0.47), Vector3(t0 * 0.48, 0.868 + l0, 0.47), TILE)
		_quad(Vector3(t0 * 0.48, 0.886 + l0, 0.0), Vector3(t1 * 0.48, 0.886 + l1, 0.0), Vector3(t1 * 0.48, 0.844 + l1, 0.47), Vector3(t0 * 0.48, 0.844 + l0, 0.47), WOOD)
		_quad(Vector3(t0 * 0.46, 0.836, 0.34), Vector3(t1 * 0.46, 0.836, 0.34), Vector3(t1 * 0.46, 0.870 + l1, 0.34), Vector3(t0 * 0.46, 0.870 + l0, 0.34), tint)
	_cut()
	_box(0.0, 0.396, -0.04, 0.032, 0.656, 0.11, WOOD)
	for s: int in [-1, 1]:
		_box(s * 0.39, 0.832, 0.02, 0.128, 0.038, 0.56, CREAM)
		_rod(Vector3(s * 0.34, 0.60, 0.12), Vector3(s * 0.22, 0.725, 0.12), 0.022, WOOD, 0.016, 6)
		_box(s * 0.17, 0.116, 0.030, 0.328, 0.096, 0.034, IRON)
		_box(s * 0.17, 0.390, 0.030, 0.328, 0.042, 0.034, IRON)
		_box(s * 0.312, 0.396, 0.032, 0.042, 0.654, 0.038, IRON)
		for hy: float in [0.22, 0.63]:
			_box(s * 0.275, hy, 0.042, 0.130, 0.030, 0.034, IRON)
			_rod(Vector3(s * 0.338, hy - 0.032, 0.068), Vector3(s * 0.338, hy + 0.032, 0.068), 0.014, IRON, 0.014, 5)
	for i: int in mini(9, (bays >> 1) * 2 + 3):
		_rod(Vector3((float(i) / float(mini(8, (bays >> 1) * 2 + 2)) * 2.0 - 1.0) * 0.28, 0.764, -0.055), Vector3((float(i) / float(mini(8, (bays >> 1) * 2 + 2)) * 2.0 - 1.0) * 0.28, 0.842, -0.055), 0.011, WOOD, 0.011, 4)
	for i: int in n_roof + 1:
		var ti: float = float(i) / float(n_roof) * 2.0 - 1.0
		_rod(Vector3(ti * 0.48, 0.878 + curve * (0.11 * (1.0 - ti * ti) + 0.09 * ti * ti * ti * ti), 0.468), Vector3(ti * 0.48, 0.920 + curve * (0.11 * (1.0 - ti * ti) + 0.09 * ti * ti * ti * ti), 0.0), 0.012, TILE, 0.010, 5)
	_cut()
	for s: int in [-1, 1]:
		for idx: int in cols * r_cnt:
			var sx: float = s * (0.068 + (float(idx % cols) + 0.5) / float(cols) * 0.212)
			var sy: float = 0.468 + (float(floori(float(idx) / float(cols))) + 0.5) / float(r_cnt) * 0.204
			_quad(Vector3(sx, sy - 0.016, 0.030), Vector3(sx + 0.018, sy, 0.030), Vector3(sx, sy + 0.016, 0.030), Vector3(sx - 0.018, sy, 0.030), IRON)
			_rod(Vector3(sx, sy, 0.022), Vector3(sx, sy, 0.118), 0.015, BRASS, 0.007, 5)
		_box(s * 0.105, 0.390, 0.052, 0.072, 0.066, 0.036, IRON)
		_rod(Vector3(s * 0.105, 0.384, 0.050), Vector3(s * 0.105, 0.384, 0.146), 0.016, BRASS, 0.010, 8)
		for k: int in 8:
			_rod(Vector3(s * 0.105 + sin(float(k) * TAU / 8.0) * 0.038, 0.352 + cos(float(k) * TAU / 8.0) * 0.032, 0.122), Vector3(s * 0.105 + sin(float(k + 1) * TAU / 8.0) * 0.038, 0.352 + cos(float(k + 1) * TAU / 8.0) * 0.032, 0.122), 0.009, BRASS, 0.009, 5)
	_quad(Vector3(0.0, 0.772, -0.030), Vector3(0.054, 0.804, -0.030), Vector3(0.0, 0.836, -0.030), Vector3(-0.054, 0.804, -0.030), JADE)
	_drum(0.896 + curve * 0.11, 0.952 + curve * 0.11, 0.034, 10, BRASS)

func _make_six_light() -> void:
	var n: int = clampi(bays, 1, 10)
	var r: int = clampi(rows, 1, 8)
	var c: float = clampf(curve, 0.0, 0.38)
	var bw: float = 0.88 / float(n)
	_box(0.0, 0.036, 0.01, 0.96, 0.072, 0.38, CREAM)
	_box(0.0, 0.085, 0.17, 0.98, 0.034, 0.54, TILE)
	_box(0.0, 0.128, -0.01, 0.91, 0.056, 0.26, WOOD)
	_box(0.0, 0.455, -0.01, 0.90, 0.044, 0.24, WOOD)
	for s: float in [-1.0, 1.0]:
		_box(s * 0.448, 0.48, -0.02, 0.044, 0.77, 0.30, WOOD)
		_box(s * 0.474, 0.475, -0.03, 0.036, 0.76, 0.36, CREAM)
		_rod(Vector3(s * 0.44, 0.83, 0.39), Vector3(s * 0.486, 0.895, 0.42), 0.011, TILE, 0.005, 6)
	for i: int in range(n):
		var x0: float = -0.44 + float(i) * bw
		var a0: float = c * 0.18 * (1.0 - 4.0 * x0 * x0)
		var a1: float = c * 0.18 * (1.0 - 4.0 * (x0 + bw) * (x0 + bw))
		_box(x0 + bw * 0.5, 0.815 + (a0 + a1) * 0.5, -0.02 + (a0 + a1) * 0.39, bw + 0.008, 0.13, 0.26, CREAM)
		_box(x0 + bw * 0.5, 0.830 + (a0 + a1) * 0.5, 0.40 + (a0 + a1) * 0.39, bw + 0.016, 0.038, 0.06, TILE)
		_quad(Vector3(x0, 0.880 + a0, 0.04 + a0 * 0.78), Vector3(x0, 0.840 + a0, 0.42 + a0 * 0.78), Vector3(x0 + bw, 0.840 + a1, 0.42 + a1 * 0.78), Vector3(x0 + bw, 0.880 + a1, 0.04 + a1 * 0.78), TILE)
		_quad(Vector3(x0, 0.845 + a0, 0.04 + a0 * 0.78), Vector3(x0 + bw, 0.845 + a1, 0.04 + a1 * 0.78), Vector3(x0 + bw, 0.815 + a1, 0.42 + a1 * 0.78), Vector3(x0, 0.815 + a0, 0.42 + a0 * 0.78), WOOD)
		if i > 0:
			_box(x0, 0.465 + a0 * 0.5, -0.01 + a0 * 0.78, 0.032, 0.66 + a0, 0.22, WOOD)
	_cut()
	for i: int in range(n + 1):
		_box(-0.44 + float(i) * bw, 0.034, 0.30, 0.034, 0.068, 0.20, CREAM)
	for i: int in range(n):
		var ux: float = -0.44 + (float(i) + 0.5) * bw
		var am: float = c * 0.18 * (1.0 - 4.0 * ux * ux)
		var by: float = 0.505 + am * 0.35
		_box(ux, 0.74 + am, 0.06 + am * 0.78, bw - 0.036, 0.026, 0.044, tint)
		_box(ux, by, 0.31 + am * 0.78, bw - 0.036, 0.028, 0.044, tint)
		for s: float in [-1.0, 1.0]:
			_rod(Vector3(ux + s * bw * 0.36, 0.74 + am, 0.06 + am * 0.78), Vector3(ux + s * bw * 0.36, by, 0.31 + am * 0.78), 0.010, tint, -1.0, 6)
			_rod(Vector3(ux + s * (bw * 0.5 - 0.008), by + 0.048, 0.04 + am * 0.78), Vector3(ux + s * bw * 0.36, by, 0.30 + am * 0.78), 0.005, IRON, -1.0, 6)
		for j: int in range(r):
			_rod(Vector3(ux - bw * 0.49, 0.156 + float(j + 1) * 0.28 / float(r + 1), -0.02 + am * 0.78), Vector3(ux + bw * 0.49, 0.156 + float(j + 1) * 0.28 / float(r + 1), -0.02 + am * 0.78), 0.005, IRON, -1.0, 6)
	_cut()
	_drum(0.845 + c * 0.18, 0.898 + c * 0.18, 0.068, 10, CREAM)
	_drum(0.894 + c * 0.18, 0.922 + c * 0.18, 0.038, 8, BRASS)
	for i: int in range(n):
		var ux: float = -0.44 + (float(i) + 0.5) * bw
		var am: float = c * 0.18 * (1.0 - 4.0 * ux * ux)
		_box(ux, 0.128, 0.12, bw * 0.56, 0.034, 0.028, JADE)
		_box(ux, 0.455, 0.112, minf(bw * 0.36, 0.11), 0.024, 0.022, RED)
		_quad(Vector3(ux - bw * 0.36, 0.718 + am, 0.015 + am * 0.78), Vector3(ux + bw * 0.36, 0.718 + am, 0.015 + am * 0.78), Vector3(ux + bw * 0.36, 0.752 + am, 0.015 + am * 0.78), Vector3(ux - bw * 0.36, 0.752 + am, 0.015 + am * 0.78), LIGHT)
		_rod(Vector3(ux - 0.020, 0.505 + am * 0.35, 0.338 + am * 0.78), Vector3(ux + 0.020, 0.505 + am * 0.35, 0.338 + am * 0.78), 0.008, BRASS, -1.0, 6)
		_rod(Vector3(ux, 0.830 + am, 0.418 + am * 0.78), Vector3(ux, 0.830 + am, 0.442 + am * 0.78), 0.015, TILE, 0.013, 8)
		for s: float in [-1.0, 1.0]:
			_leaf(Vector3(ux + s * bw * 0.44, 0.434, 0.04 + am * 0.78), Vector3(ux + s * bw * 0.28, 0.365, 0.04 + am * 0.78), Vector3(s * 0.010, 0.014, 0.0), IRON)

func _make_dormer() -> void:
	_box(0.0, 0.035, -0.02, 0.76, 0.07, 0.76, IRON)
	_box(0.0, 0.31, -0.38, 0.74, 0.49, 0.06, CREAM)
	_box(0.0, 0.098, 0.32, 0.78, 0.066, 0.11, tint)
	_box(0.0, 0.535, 0.312, 0.78, 0.07, 0.105, tint)
	_quad(Vector3(-0.275, 0.125, 0.21), Vector3(0.275, 0.125, 0.21), Vector3(0.275, 0.505, 0.21), Vector3(-0.275, 0.505, 0.21), LIGHT)
	for s in [-1.0, 1.0]:
		_box(s * 0.335, 0.305, -0.02, 0.07, 0.48, 0.66, CREAM)
		_box(s * 0.315, 0.315, 0.308, 0.09, 0.37, 0.078, CREAM)
		_quad(Vector3(s * 0.37, 0.005, 0.38), Vector3(s * (0.46 if s > 0.0 else 0.37), 0.005 if s > 0.0 else 0.23, 0.38 if s > 0.0 else -0.42), Vector3(s * 0.46, 0.23, -0.42), Vector3(s * (0.37 if s > 0.0 else 0.46), 0.23 if s > 0.0 else 0.005, -0.42 if s > 0.0 else 0.38), TILE)
		_tri(Vector3(s * 0.46, 0.005, 0.38), Vector3(s * 0.46, 0.005 if s > 0.0 else 0.23, -0.42), Vector3(s * 0.46, 0.23 if s > 0.0 else 0.005, -0.42), IRON)
		_tri(Vector3(0.0, 0.562, 0.312), Vector3(s * 0.34, 0.562, 0.312) if s > 0.0 else Vector3(0.0, 0.762 + curve * 0.118, 0.312), Vector3(0.0, 0.762 + curve * 0.118, 0.312) if s > 0.0 else Vector3(s * 0.34, 0.562, 0.312), CREAM)
		_tri(Vector3(0.0, 0.548, -0.411), Vector3(0.0, 0.762 + curve * 0.174, -0.411) if s > 0.0 else Vector3(s * 0.34, 0.548, -0.411), Vector3(s * 0.34, 0.548, -0.411) if s > 0.0 else Vector3(0.0, 0.762 + curve * 0.174, -0.411), CREAM)
		for q in 8:
			var u0: float = 0.5 * float(q & 1)
			var v0: float = -1.0 + 0.5 * float(q >> 1)
			var a: Vector3 = Vector3(s * u0 * (0.445 + curve * 0.1 * v0 * v0), lerpf(0.77 + curve * 0.2 * v0 * v0, 0.5 + curve * 0.17 * v0 * v0, u0) - curve * 0.16 * u0 * (1.0 - u0), -0.015 + 0.425 * v0)
			var b: Vector3 = Vector3(s * u0 * (0.445 + curve * 0.1 * (v0 + 0.5) * (v0 + 0.5)), lerpf(0.77 + curve * 0.2 * (v0 + 0.5) * (v0 + 0.5), 0.5 + curve * 0.17 * (v0 + 0.5) * (v0 + 0.5), u0) - curve * 0.16 * u0 * (1.0 - u0), 0.1975 + 0.425 * v0)
			var c: Vector3 = Vector3(s * (u0 + 0.5) * (0.445 + curve * 0.1 * (v0 + 0.5) * (v0 + 0.5)), lerpf(0.77 + curve * 0.2 * (v0 + 0.5) * (v0 + 0.5), 0.5 + curve * 0.17 * (v0 + 0.5) * (v0 + 0.5), u0 + 0.5) - curve * 0.16 * (u0 + 0.5) * (0.5 - u0), 0.1975 + 0.425 * v0)
			var d: Vector3 = Vector3(s * (u0 + 0.5) * (0.445 + curve * 0.1 * v0 * v0), lerpf(0.77 + curve * 0.2 * v0 * v0, 0.5 + curve * 0.17 * v0 * v0, u0 + 0.5) - curve * 0.16 * (u0 + 0.5) * (0.5 - u0), -0.015 + 0.425 * v0)
			_quad(a + Vector3(0.0, 0.025, 0.0), (b if s > 0.0 else d) + Vector3(0.0, 0.025, 0.0), c + Vector3(0.0, 0.025, 0.0), (d if s > 0.0 else b) + Vector3(0.0, 0.025, 0.0), TILE)
			_quad(a, d if s > 0.0 else b, c, b if s > 0.0 else d, WOOD)
	_cut()
	_box(0.0, 0.138, 0.242, 0.54, 0.022, 0.064, WOOD)
	_box(0.0, 0.491, 0.242, 0.54, 0.022, 0.064, WOOD)
	for i in maxi(0, bays - 1):
		_rod(Vector3(-0.25 + 0.5 * float(i + 1) / float(bays), 0.145, 0.236), Vector3(-0.25 + 0.5 * float(i + 1) / float(bays), 0.485, 0.236), 0.01, WOOD, -1, 8)
	for j in maxi(0, rows - 1):
		_rod(Vector3(-0.25, 0.145 + 0.34 * float(j + 1) / float(rows), 0.231), Vector3(0.25, 0.145 + 0.34 * float(j + 1) / float(rows), 0.231), 0.009, WOOD, -1, 8)
	for i in 4:
		_rod(Vector3(0.0, 0.798 + curve * 0.2 * (-1.0 + 0.5 * float(i)) * (-1.0 + 0.5 * float(i)), -0.44 + 0.2125 * float(i)), Vector3(0.0, 0.798 + curve * 0.2 * (-0.5 + 0.5 * float(i)) * (-0.5 + 0.5 * float(i)), -0.2275 + 0.2125 * float(i)), 0.024, IRON, -1, 8)
	for s in [-1.0, 1.0]:
		_box(s * 0.259, 0.315, 0.242, 0.026, 0.345, 0.064, WOOD)
		_box(s * 0.368, 0.315, 0.332, 0.036, 0.37, 0.044, WOOD)
		_rod(Vector3(0.0, 0.785 + curve * 0.175, 0.382), Vector3(s * (0.222 + curve * 0.044), 0.648 + curve * 0.121, 0.382), 0.018, RED, -1, 8)
		_rod(Vector3(s * (0.222 + curve * 0.044), 0.648 + curve * 0.121, 0.382), Vector3(s * (0.445 + curve * 0.087), 0.515 + curve * 0.148, 0.382), 0.018, RED, -1, 8)
		for i in 3 + (bays >> 1):
			var vr: float = -0.94 + 1.88 * float(i) / float(2 + (bays >> 1))
			_rod(Vector3(0.0, 0.798 + curve * 0.2 * vr * vr, -0.015 + 0.415 * vr), Vector3(s * (0.222 + curve * 0.05 * vr * vr), 0.663 + curve * (0.185 * vr * vr - 0.04), -0.015 + 0.415 * vr), 0.015, TILE, -1, 8)
			_rod(Vector3(s * (0.222 + curve * 0.05 * vr * vr), 0.663 + curve * (0.185 * vr * vr - 0.04), -0.015 + 0.415 * vr), Vector3(s * (0.445 + curve * 0.1 * vr * vr), 0.528 + curve * 0.17 * vr * vr, -0.015 + 0.415 * vr), 0.015, TILE, -1, 8)
			_rod(Vector3(s * 0.37, 0.522 + curve * 0.17 * vr * vr, -0.015 + 0.415 * vr), Vector3(s * (0.45 + curve * 0.1 * vr * vr), 0.492 + curve * 0.17 * vr * vr, -0.015 + 0.415 * vr), 0.011, WOOD, -1, 6)
	_cut()
	_drum(0.79, 0.845, 0.044, 12, IRON)
	_drum(0.845, 0.905, 0.024, 12, BRASS)
	_box(0.0, 0.642, 0.326, 0.044, 0.044, 0.034, JADE)
	_box(0.0, 0.535, 0.368, 0.19, 0.046, 0.018, RED)
	_rod(Vector3(0.0, 0.785 + curve * 0.18, 0.39), Vector3(0.0, 0.888 + curve * 0.18, 0.39), 0.018, BRASS, 0.004, 10)
	_leaf(Vector3(0.0, 0.786 + curve * 0.18, 0.395), Vector3(0.0, 0.73 + curve * 0.18, 0.395), Vector3(0.022, 0.0, 0.0), RED)
	for m in 12:
		_leaf(Vector3(0.0, 0.642, 0.322) + Vector3(cos(float(m) * TAU / 12.0), sin(float(m) * TAU / 12.0), 0.0) * 0.02, Vector3(0.0, 0.642, 0.322) + Vector3(cos(float(m) * TAU / 12.0), sin(float(m) * TAU / 12.0), 0.0) * 0.056, Vector3(-sin(float(m) * TAU / 12.0), cos(float(m) * TAU / 12.0), 0.0) * 0.013, BRASS if m % 2 == 0 else JADE)

func _make_sill_frame() -> void:
	var stone: Color = CREAM.lerp(tint, 0.22).darkened(0.16)
	var wood: Color = WOOD.lerp(tint, 0.10)
	var arch: float = curve * 0.105
	_box(0.0, 0.026, 0.0, 0.98, 0.052, 0.94, stone)
	_box(0.0, 0.078, 0.04, 0.70, 0.054, 0.36, stone.lightened(0.07))
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		_box(s * 0.405, 0.122, 0.01, 0.164, 0.142, 0.78, stone.lightened(0.04))
		_box(s * 0.40, 0.542, -0.02, 0.118, 0.706, 0.62, wood)
		_box(s * 0.464, 0.470, -0.19, 0.064, 0.84, 0.46, stone.darkened(0.08))
	_box(0.0, 0.718, 0.02, 0.936, 0.054, 0.68, wood.darkened(0.07))
	_box(0.0, 0.882, 0.04, 0.96, 0.048, 0.76, wood.darkened(0.11))
	for k: int in 5:
		var u: float = float(k) * 0.5 - 1.0
		_box(u * 0.39, 0.918 + arch * (1.0 - u * u) * 0.5, 0.04, 0.192, 0.028 + arch * (1.0 - u * u), 0.86 - absf(u) * 0.03, TILE.lerp(tint, 0.16))
	_cut()
	_box(0.0, 0.058, 0.375, 0.70, 0.018, 0.16, stone.lightened(0.10))
	_rod(Vector3(-0.345, 0.106, 0.21), Vector3(0.345, 0.106, 0.21), 0.011, stone.lightened(0.12), 0.011, 12)
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		_box(s * 0.405, 0.201, 0.015, 0.178, 0.022, 0.80, stone.lightened(0.08))
		_box(s * 0.333, 0.400, -0.08, 0.028, 0.592, 0.42, wood.darkened(0.14))
		_box(s * 0.294, 0.668, 0.02, 0.106, 0.048, 0.48, RED.lerp(WOOD, 0.50))
		_rod(Vector3(s * 0.345, 0.565, 0.12), Vector3(s * 0.22, 0.695, 0.12), 0.014, RED.lerp(WOOD, 0.50), 0.010, 8)
		_rod(Vector3(s * 0.455, 0.790, -0.18), Vector3(s * 0.455, 0.875, 0.28), 0.011, IRON, 0.010, 8)
	for b: int in bays + 1:
		_rod(Vector3(-0.34 + 0.68 * float(b) / float(bays), 0.742, 0.02), Vector3(-0.34 + 0.68 * float(b) / float(bays), 0.862, 0.02), 0.009, wood.darkened(0.06), 0.009, 8)
	for r: int in rows:
		_rod(Vector3(-0.345, 0.745 + 0.113 * float(r + 1) / float(rows + 1), 0.02), Vector3(0.345, 0.745 + 0.113 * float(r + 1) / float(rows + 1), 0.02), 0.008, wood.darkened(0.08), 0.008, 8)
	for k: int in 6:
		var t: float = float(k) * 0.4 - 1.0
		_rod(Vector3(t * 0.486, 0.942 + arch * (1.0 - t * t), -0.37), Vector3(t * 0.486, 0.928 + arch * (1.0 - t * t), 0.465), 0.012, TILE.lerp(tint, 0.16).darkened(0.16), 0.010, 10)
	_cut()
	_box(0.0, 0.718, 0.368, 0.24, 0.068, 0.022, BRASS)
	_box(0.0, 0.718, 0.382, 0.206, 0.048, 0.016, JADE)
	_leaf(Vector3(-0.025, 0.718, 0.392), Vector3(0.025, 0.718, 0.392), Vector3(0.0, 0.016, 0.0), RED)
	for i: int in 2:
		var s: float = -1.0 if i == 0 else 1.0
		_box(s * 0.405, 0.218, 0.315, 0.072, 0.020, 0.072, BRASS)
		_box(s * 0.40, 0.455, 0.294, 0.124, 0.028, 0.022, IRON)
		_box(s * 0.40, 0.718, 0.362, 0.092, 0.042, 0.022, BRASS)
		_box(s * 0.398, 0.810, 0.298, 0.062, 0.072, 0.024, BRASS)
		_box(s * 0.398, 0.810, 0.312, 0.044, 0.054, 0.016, LIGHT)
		_rod(Vector3(s * 0.248, 0.694, 0.12), Vector3(s * 0.248, 0.642, 0.12), 0.014, BRASS, 0.004, 10)
		_leaf(Vector3(s * 0.15, 0.718, 0.365), Vector3(s * 0.31, 0.718, 0.365), Vector3(0.0, 0.018, 0.0), RED.lerp(WOOD, 0.50))
	for b: int in 6:
		var t0: float = float(b) / 3.0 - 1.0
		_rod(Vector3(t0 * 0.34, 0.77 + (0.042 + arch) * (1.0 - t0 * t0), 0.06), Vector3((t0 + 1.0 / 3.0) * 0.34, 0.77 + (0.042 + arch) * (1.0 - (t0 + 1.0 / 3.0) * (t0 + 1.0 / 3.0)), 0.06), 0.009, BRASS, 0.009, 10)
