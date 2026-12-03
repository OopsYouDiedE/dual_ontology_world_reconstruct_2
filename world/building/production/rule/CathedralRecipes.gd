@tool
extends RefCounted
## Procedural Notre-Dame de Paris cathedral architectural recipes in native
## ArchBuilder Z-up RecipeGeometry space (decomposed from the 4-module cathedral
## model into reusable parametric components registered in catalog.json).

const Geo = preload("res://world/building/recipes/Shared/RecipeGeometry.gd")


static func _qbez(p0: Vector3, p1: Vector3, p2: Vector3, t: float) -> Vector3:
	var u := 1.0 - t
	return p0 * (u * u) + p1 * (2.0 * u * t) + p2 * (t * t)


static func _pointed_pts(half_span: float, rise: float, segs: int = 8) -> Array:
	var pts: Array = []
	var p0 := Vector3(-half_span, 0.0, 0.0)
	var p1 := Vector3(-half_span, 0.0, rise * 0.68)
	var p2 := Vector3(0.0, 0.0, rise)
	for i in range(segs + 1):
		pts.append(_qbez(p0, p1, p2, float(i) / float(segs)))
	for i in range(segs - 1, -1, -1):
		var v: Vector3 = pts[i]
		pts.append(Vector3(-v.x, 0.0, v.z))
	return pts


static func _pointed_arch_beams(label: String, origin: Vector3, half_span: float, rise: float, width: float, depth: float, mat, parent, segs: int = 6, axis_y: bool = false) -> void:
	var pts := _pointed_pts(half_span, rise, segs)
	for i in range(pts.size() - 1):
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var pa := [origin.x + (0.0 if axis_y else a.x), origin.y + (a.x if axis_y else 0.0), origin.z + a.z]
		var pb := [origin.x + (0.0 if axis_y else b.x), origin.y + (b.x if axis_y else 0.0), origin.z + b.z]
		Geo.gen_beam("%s_S%d" % [label, i], pa, pb, width, depth, mat, parent, 0.0)


static func _pinnacle(label: String, cx: float, cy: float, z0: float, radius: float, height: float, stone, trim, parent) -> void:
	var shaft_h := height * 0.42
	var spire_h := height * 0.58
	Geo.gen_cylinder(label + "_Shaft", [cx, cy, z0 + shaft_h * 0.5], radius, shaft_h, stone, 8, parent)
	Geo.gen_cylinder(label + "_Cap", [cx, cy, z0 + shaft_h], radius * 1.15, 0.22, trim, 8, parent)
	var steps := 4
	for i in steps:
		var t0 := float(i) / float(steps)
		var t1 := float(i + 1) / float(steps)
		var r := maxf(0.06, radius * (1.0 - t0 * 0.88))
		var h := spire_h / float(steps)
		Geo.gen_cylinder("%s_Sp%d" % [label, i], [cx, cy, z0 + shaft_h + (t0 + t1) * 0.5 * spire_h], r, h, trim, 8, parent)


static func _statue(label: String, cx: float, cy: float, z0: float, height: float, mat, parent, crowned: bool = false) -> void:
	var r := clampf(height * 0.11, 0.12, 0.42)
	Geo.gen_box(label + "_Ped", [cx, cy, z0 + height * 0.08], [r * 2.2, r * 2.2, height * 0.16], mat, 0.0, parent)
	Geo.gen_cylinder(label + "_Body", [cx, cy, z0 + height * 0.48], r, height * 0.64, mat, 8, parent)
	Geo.gen_cylinder(label + "_Head", [cx, cy, z0 + height * 0.88], r * 0.72, height * 0.18, mat, 8, parent)
	if crowned:
		Geo.gen_cylinder(label + "_Crown", [cx, cy, z0 + height * 0.99], r * 0.85, height * 0.08, mat, 8, parent)


static func _balustrade(label: String, x0: float, x1: float, y0: float, z0: float, height: float, thick: float, mat, parent, axis_y: bool = false) -> void:
	var span := absf(x1 - x0)
	if span < 0.2:
		return
	var mid := (x0 + x1) * 0.5
	var n := clampi(int(round(span / 0.85)), 2, 36)
	if not axis_y:
		Geo.gen_box(label + "_Bot", [mid, y0, z0 + 0.10], [span, thick, 0.20], mat, 0.0, parent)
		Geo.gen_box(label + "_Top", [mid, y0, z0 + height - 0.09], [span, thick * 1.15, 0.18], mat, 0.0, parent)
		for i in range(n + 1):
			var px := lerpf(x0, x1, float(i) / float(n))
			Geo.gen_box("%s_P%d" % [label, i], [px, y0, z0 + height * 0.5], [0.10, thick * 0.85, height - 0.28], mat, 0.0, parent)
	else:
		Geo.gen_box(label + "_Bot", [y0, mid, z0 + 0.10], [thick, span, 0.20], mat, 0.0, parent)
		Geo.gen_box(label + "_Top", [y0, mid, z0 + height - 0.09], [thick * 1.15, span, 0.18], mat, 0.0, parent)
		for i in range(n + 1):
			var py := lerpf(x0, x1, float(i) / float(n))
			Geo.gen_box("%s_P%d" % [label, i], [y0, py, z0 + height * 0.5], [thick * 0.85, 0.10, height - 0.28], mat, 0.0, parent)


# ---------------------------------------------------------------------------
# 1. Cathedral Portal Bay (West Facade asymmetric portals & Transept portals)
# ---------------------------------------------------------------------------
static func gen_cathedral_portal_bay(label: String, mats: Dictionary, span: float = 12.6, height: float = 19.8, depth: float = 3.2, orders: int = 5, has_gable: bool = false, door_width: float = 4.6, door_height: float = 5.0, parent = null):
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var stone = mats.get("stone", mats.cream)
	var trim = mats.get("cream", stone)
	var dark = mats.get("stone_dark", stone)
	var oak = mats.get("wood_dark", dark)
	var n_ord := clampi(int(orders), 2, 7)
	var hw := maxf(2.4, float(span) * 0.5)
	var d_hw := clampf(float(door_width) * 0.5, 1.0, hw - 0.6)
	var d_h := clampf(float(door_height), 2.8, height * 0.55)
	var step_d := maxf(0.25, float(depth) / float(n_ord))

	# Flanking buttress cheeks & upper wall spandrel
	var cheek_w := maxf(0.8, hw - d_hw - 1.4)
	Geo.gen_box(label + "_CheekL", [-hw + cheek_w * 0.5, 0.0, height * 0.5], [cheek_w, depth, height], stone, 0.0, group)
	Geo.gen_box(label + "_CheekR", [hw - cheek_w * 0.5, 0.0, height * 0.5], [cheek_w, depth, height], stone, 0.0, group)
	var arch_top := minf(height - 1.2, d_h + d_hw * 3.1)
	Geo.gen_box(label + "_UpperWall", [0.0, 0.0, (arch_top + height) * 0.5], [span, depth * 0.92, maxf(0.6, height - arch_top)], stone, 0.0, group)

	# Stepped splayed archivolt orders
	for i in n_ord:
		var t := float(i) / float(maxi(1, n_ord - 1))
		var py := -depth * 0.5 + (float(i) + 0.5) * step_d
		var ohw := lerpf(hw - cheek_w * 0.65, d_hw + 0.18, t)
		var spring := lerpf(d_h + 1.2, d_h + 0.35, t)
		var rise := lerpf(arch_top - spring, d_hw * 1.15, t)
		_pointed_arch_beams("%s_Ord%d" % [label, i], Vector3(0.0, py, spring), ohw, rise, 0.28, step_d * 1.05, trim if i > 0 else stone, group, 6, false)
		for s: float in [-1.0, 1.0]:
			Geo.gen_box("%s_Jamb_%d_%d" % [label, i, int(s)], [s * (ohw + 0.18), py, spring * 0.5], [0.36, step_d * 1.02, spring], trim, 0.0, group)
			if i >= 1:
				_statue("%s_St_%d_%d" % [label, i, int(s)], s * (ohw + 0.05), py - 0.08, 1.5, 2.2, trim, group, false)

	# Tympanum, lintel, dark oak double doors & trumeau statue
	var y_door := depth * 0.5 - 0.35
	Geo.gen_box(label + "_Tymp", [0.0, y_door + 0.12, d_h + d_hw * 0.65], [d_hw * 2.1, 0.45, d_hw * 1.3], dark, 0.0, group)
	Geo.gen_box(label + "_Lintel", [0.0, y_door, d_h + 0.22], [d_hw * 2.2, 0.48, 0.45], trim, 0.0, group)
	Geo.gen_box(label + "_DoorL", [-d_hw * 0.52, y_door + 0.08, d_h * 0.5], [d_hw * 0.88, 0.28, d_h], oak, 0.0, group)
	Geo.gen_box(label + "_DoorR", [d_hw * 0.52, y_door + 0.08, d_h * 0.5], [d_hw * 0.88, 0.28, d_h], oak, 0.0, group)
	Geo.gen_box(label + "_Trumeau", [0.0, y_door, d_h * 0.5], [0.46, 0.52, d_h], trim, 0.0, group)
	_statue(label + "_TrumeauSt", 0.0, y_door - 0.25, 1.4, 2.4, trim, group, false)

	# Distinctive acute triangular gable (Portal of the Virgin)
	if has_gable:
		var g_hw := hw - cheek_w * 0.5
		var gz0 := d_h + 2.2
		var gz1 := height - 0.2
		var y_g := -depth * 0.5 - 0.12
		Geo.gen_beam(label + "_GableL", [-g_hw, y_g, gz0], [0.0, y_g, gz1], 0.36, 0.42, trim, group, 0.0)
		Geo.gen_beam(label + "_GableR", [g_hw, y_g, gz0], [0.0, y_g, gz1], 0.36, 0.42, trim, group, 0.0)
		Geo.gen_beam(label + "_GableBase", [-g_hw, y_g, gz0], [g_hw, y_g, gz0], 0.28, 0.32, trim, group, 0.0)
	return group


# ---------------------------------------------------------------------------
# 2. Gallery of Kings (28 statues in trefoil niches + Gallery of the Virgin)
# ---------------------------------------------------------------------------
static func gen_cathedral_kings_gallery(label: String, mats: Dictionary, width: float = 43.5, height: float = 4.6, depth: float = 2.6, statue_count: int = 28, has_balustrade: bool = true, parent = null):
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var stone = mats.get("stone", mats.cream)
	var trim = mats.get("cream", stone)
	var dark = mats.get("stone_dark", stone)
	var hw := maxf(2.0, float(width) * 0.5)
	var n := clampi(int(statue_count), 4, 36)

	Geo.gen_box(label + "_LowerCornice", [0.0, 0.0, 0.28], [width + 0.5, depth + 0.4, 0.56], trim, 0.0, group)
	Geo.gen_box(label + "_UpperCornice", [0.0, 0.0, height - 0.28], [width + 0.4, depth + 0.35, 0.56], trim, 0.0, group)
	Geo.gen_box(label + "_BackWall", [0.0, depth * 0.18, height * 0.5], [width - 0.2, depth * 0.65, height - 1.1], dark, 0.0, group)

	var y_col := -depth * 0.45
	var step := (width - 1.2) / float(n)
	for i in range(n + 1):
		var px := -hw + 0.6 + float(i) * step
		Geo.gen_cylinder("%s_Col%d" % [label, i], [px, y_col, 0.56 + (height - 1.65) * 0.5], 0.12, height - 1.65, trim, 6, group)
	for i in n:
		var cx := -hw + 0.6 + (float(i) + 0.5) * step
		_pointed_arch_beams("%s_Arc%d" % [label, i], Vector3(cx, y_col, height - 1.15), step * 0.46, 0.62, 0.14, 0.24, trim, group, 3, false)
		_statue("%s_King%d" % [label, i], cx, y_col + 0.18, 0.56, height - 1.35, trim, group, true)

	if has_balustrade:
		_balustrade(label + "_VirginBal", -hw + 0.2, hw - 0.2, -depth * 0.48, height, 1.25, 0.28, trim, group, false)
	return group


# ---------------------------------------------------------------------------
# 3. Grand Gallery Openwork Colonnade & Chimera Parapet
# ---------------------------------------------------------------------------
static func gen_cathedral_grand_gallery(label: String, mats: Dictionary, width: float = 43.5, depth: float = 3.0, height: float = 5.5, bay_count: int = 24, has_chimeras: bool = true, parent = null):
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var trim = mats.get("cream", mats.stone)
	var dark = mats.get("stone_dark", trim)
	var hw := maxf(2.0, float(width) * 0.5)
	var n := clampi(int(bay_count), 4, 32)
	var y_col := -depth * 0.42

	Geo.gen_box(label + "_BaseCornice", [0.0, 0.0, 0.25], [width + 0.5, depth + 0.3, 0.50], trim, 0.0, group)
	Geo.gen_box(label + "_TopCornice", [0.0, 0.0, height - 0.28], [width + 0.6, depth + 0.4, 0.56], trim, 0.0, group)
	var step := (width - 1.0) / float(n)
	for i in range(n + 1):
		var px := -hw + 0.5 + float(i) * step
		Geo.gen_cylinder("%s_C%d" % [label, i], [px, y_col, 0.50 + (height - 1.65) * 0.5], 0.10, height - 1.65, trim, 6, group)
	for i in n:
		var cx := -hw + 0.5 + (float(i) + 0.5) * step
		_pointed_arch_beams("%s_A%d" % [label, i], Vector3(cx, y_col, height - 1.25), step * 0.47, 0.72, 0.13, 0.24, trim, group, 3, false)

	_balustrade(label + "_ChimeraBal", -hw, hw, -depth * 0.48, height, 1.45, 0.32, trim, group, false)
	if has_chimeras:
		for cx: float in [-hw, -hw * 0.34, hw * 0.34, hw]:
			Geo.gen_box("%s_Chim_%d" % [label, int(cx)], [cx, -depth * 0.55, height + 1.85], [0.55, 0.95, 0.85], dark, 0.0, group)
	return group


# ---------------------------------------------------------------------------
# 4. Twin Bell Tower Belfry Stage (North 14.91m / South 13.69m x 24m)
# ---------------------------------------------------------------------------
static func gen_cathedral_bell_tower(label: String, mats: Dictionary, width: float = 14.3, depth: float = 11.4, height: float = 24.0, louver_count: int = 12, pinnacle_height: float = 3.2, parent = null):
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var stone = mats.get("stone", mats.cream)
	var trim = mats.get("cream", stone)
	var lead = mats.get("iron_dark", mats.stone_dark)
	var oak = mats.get("wood_dark", lead)
	var hw := maxf(3.0, float(width) * 0.5)
	var hd := maxf(3.0, float(depth) * 0.5)
	var bw := 2.1
	var wall_t := 1.4

	# 4 Corner Buttress Piers + Corner Pinnacles
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var cx := sx * (hw - bw * 0.5)
			var cy := sy * (hd - bw * 0.5)
			Geo.gen_box("%s_Corner_%d_%d" % [label, int(sx), int(sy)], [cx, cy, height * 0.5], [bw, bw, height], stone, 0.0, group)
			_pinnacle("%s_Pin_%d_%d" % [label, int(sx), int(sy)], cx, cy, height, 0.65, pinnacle_height, stone, trim, group)

	# 4 Faces with twin tall louvered lancet openings
	var n_louv := clampi(int(louver_count), 4, 20)
	for sy: float in [-1.0, 1.0]:
		var fy := sy * (hd - wall_t * 0.5)
		Geo.gen_box("%s_MidX_%d" % [label, int(sy)], [0.0, fy, height * 0.5], [1.25, wall_t, height], stone, 0.0, group)
		Geo.gen_box("%s_TopX_%d" % [label, int(sy)], [0.0, fy, height - 1.5], [width - bw, wall_t, 3.0], stone, 0.0, group)
		var l_hw := (width - 2.0 * bw - 1.25) * 0.25
		for side: float in [-1.0, 1.0]:
			var lx := side * (0.625 + l_hw)
			_pointed_arch_beams("%s_ArchX_%d_%d" % [label, int(sy), int(side)], Vector3(lx, fy, height - 7.5), l_hw * 0.92, 4.8, 0.26, wall_t + 0.2, trim, group, 5, false)
			for iz in n_louv:
				var zl := 2.2 + float(iz) * ((height - 9.0) / float(n_louv))
				Geo.gen_box("%s_Lvx_%d_%d_%d" % [label, int(sy), int(side), iz], [lx, fy, zl], [l_hw * 1.75, wall_t * 0.55, 0.16], oak, 0.0, group)

	for sx: float in [-1.0, 1.0]:
		var fx := sx * (hw - wall_t * 0.5)
		Geo.gen_box("%s_MidY_%d" % [label, int(sx)], [fx, 0.0, height * 0.5], [wall_t, 1.20, height], stone, 0.0, group)
		Geo.gen_box("%s_TopY_%d" % [label, int(sx)], [fx, 0.0, height - 1.5], [wall_t, depth - bw, 3.0], stone, 0.0, group)
		var l_hd := (depth - 2.0 * bw - 1.20) * 0.25
		for side: float in [-1.0, 1.0]:
			var ly := side * (0.60 + l_hd)
			_pointed_arch_beams("%s_ArchY_%d_%d" % [label, int(sx), int(side)], Vector3(fx, ly, height - 7.5), l_hd * 0.92, 4.8, 0.26, wall_t + 0.2, trim, group, 5, true)
			for iz in n_louv:
				var zl := 2.2 + float(iz) * ((height - 9.0) / float(n_louv))
				Geo.gen_box("%s_Lvy_%d_%d_%d" % [label, int(sx), int(side), iz], [fx, ly, zl], [wall_t * 0.55, l_hd * 1.75, 0.16], oak, 0.0, group)

	# Flat lead terrace roof + top cornice + 4-sided parapet balustrade
	Geo.gen_box(label + "_Cornice", [0.0, 0.0, height - 0.25], [width + 0.8, depth + 0.8, 0.65], trim, 0.0, group)
	Geo.gen_box(label + "_LeadRoof", [0.0, 0.0, height + 0.05], [width - 0.6, depth - 0.6, 0.35], lead, 0.0, group)
	_balustrade(label + "_BalS", -hw, hw, -hd, height + 0.1, 1.5, 0.30, trim, group, false)
	_balustrade(label + "_BalN", -hw, hw, hd, height + 0.1, 1.5, 0.30, trim, group, false)
	_balustrade(label + "_BalW", -hd, hd, -hw, height + 0.1, 1.5, 0.30, trim, group, true)
	_balustrade(label + "_BalE", -hd, hd, hw, height + 0.1, 1.5, 0.30, trim, group, true)
	return group


# ---------------------------------------------------------------------------
# 5. Nave / Choir Double-Bay Structural Slice (12m x 44m, 3-Tier + Sexpartite Vault + Lead Roof)
# ---------------------------------------------------------------------------
static func gen_cathedral_nave_bay(label: String, mats: Dictionary, bay_length: float = 12.0, nave_width: float = 13.0, aisle_width: float = 5.9, vault_height: float = 33.0, include_pews: bool = true, parent = null):
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var stone = mats.get("stone", mats.cream)
	var trim = mats.get("cream", stone)
	var dark = mats.get("stone_dark", stone)
	var lead = mats.get("iron_dark", dark)
	var oak = mats.get("wood_dark", dark)
	var glass = mats.get("glass", trim)

	var hl := maxf(4.0, float(bay_length) * 0.5)
	var yn := maxf(3.5, float(nave_width) * 0.5)
	var yi := yn + aisle_width
	var yo := yi + aisle_width
	var yc := yo + 3.7
	var z_spring := vault_height - 12.0
	var z_eave := vault_height + 1.5
	var z_ridge := z_eave + 9.0

	# Cylindrical main piers (at x = -hl, 0, +hl) & secondary aisle piers
	for px: float in [-hl, 0.0, hl]:
		for side: float in [-1.0, 1.0]:
			var py := side * yn
			Geo.gen_box("%s_Pl_%d_%d" % [label, int(px), int(side)], [px, py, 0.28], [1.7, 1.7, 0.56], trim, 0.0, group)
			Geo.gen_cylinder("%s_Pier_%d_%d" % [label, int(px), int(side)], [px, py, 4.15], 0.625, 6.8, stone, 12, group)
			Geo.gen_cylinder("%s_Cap_%d_%d" % [label, int(px), int(side)], [px, py, 7.9], 0.78, 0.85, trim, 10, group)
			Geo.gen_box("%s_Ab_%d_%d" % [label, int(px), int(side)], [px, py, 8.45], [1.65, 1.65, 0.26], trim, 0.0, group)
			# Clustered wall shafts rising to vault springing
			Geo.gen_cylinder("%s_Sh_%d_%d" % [label, int(px), int(side)], [px, py - side * 0.52, (8.6 + z_spring) * 0.5], 0.16, z_spring - 8.6, trim, 8, group)
			# Secondary aisle pier & chapel divider wall
			Geo.gen_cylinder("%s_Sec_%d_%d" % [label, int(px), int(side)], [px, side * yi, 4.1], 0.50, 7.6, stone, 10, group)
			Geo.gen_box("%s_ChapDiv_%d_%d" % [label, int(px), int(side)], [px, side * (yo + 1.85), 5.1], [0.85, 3.7, 10.2], stone, 0.0, group)

	# 2 Single-Bay Elevations (Ground Arcade + Tribune Gallery + Clerestory + Double Aisles)
	var single_len := bay_length * 0.5
	for bi in 2:
		var xc := -hl + (float(bi) + 0.5) * single_len
		for side: float in [-1.0, 1.0]:
			var py := side * yn
			# Ground arcade arch & spandrel
			_pointed_arch_beams("%s_Arc_%d_%d" % [label, bi, int(side)], Vector3(xc, py, 8.5), single_len * 0.42, 2.0, 0.34, 0.90, trim, group, 5, false)
			Geo.gen_box("%s_TribFloor_%d_%d" % [label, bi, int(side)], [xc, side * (yn + aisle_width * 0.5), 11.0], [single_len, aisle_width, 0.45], stone, 0.0, group)
			# Outer aisle flat roof & chapel stained-glass window
			Geo.gen_box("%s_AisleRoof_%d_%d" % [label, bi, int(side)], [xc, side * (yi + (yc - yi) * 0.5), 10.5], [single_len, yc - yi, 0.45], dark, 0.0, group)
			Geo.gen_box("%s_ChapSill_%d_%d" % [label, bi, int(side)], [xc, side * yc, 1.3], [single_len - 0.8, 0.85, 2.6], stone, 0.0, group)
			Geo.gen_box("%s_ChapGlass_%d_%d" % [label, bi, int(side)], [xc, side * yc, 6.2], [single_len - 1.8, 0.08, 7.0], glass, 0.0, group)
			# Tribune gallery triple colonnettes & terrace roof
			Geo.gen_box("%s_TribRail_%d_%d" % [label, bi, int(side)], [xc, py, 11.75], [single_len - 1.0, 0.35, 0.95], trim, 0.0, group)
			for k in 2:
				Geo.gen_cylinder("%s_TCol_%d_%d_%d" % [label, bi, int(side), k], [xc - 0.78 + float(k) * 1.56, py, 14.0], 0.11, 3.6, trim, 6, group)
			_pointed_arch_beams("%s_TArc_%d_%d" % [label, bi, int(side)], Vector3(xc, py, 16.0), single_len * 0.41, 2.5, 0.28, 0.85, trim, group, 5, false)
			Geo.gen_box("%s_TribRoof_%d_%d" % [label, bi, int(side)], [xc, side * (yn + aisle_width * 0.5), 19.6], [single_len, aisle_width + 0.4, 0.55], dark, 0.0, group)
			# Clerestory twin lancets + oculus + eaves cornice
			Geo.gen_box("%s_ClerSill_%d_%d" % [label, bi, int(side)], [xc, py, 20.1], [single_len, 1.10, 0.35], trim, 0.0, group)
			Geo.gen_box("%s_ClerMull_%d_%d" % [label, bi, int(side)], [xc, py, 24.4], [0.22, 0.38, 8.2], trim, 0.0, group)
			Geo.gen_box("%s_ClerGlass_%d_%d" % [label, bi, int(side)], [xc, py, 25.8], [single_len - 1.4, 0.06, 10.6], glass, 0.0, group)
			_pointed_arch_beams("%s_ClerArc_%d_%d" % [label, bi, int(side)], Vector3(xc, py, 28.0), single_len * 0.42, 4.0, 0.28, 0.90, trim, group, 5, false)
			Geo.gen_box("%s_Eave_%d_%d" % [label, bi, int(side)], [xc, py, z_eave - 0.15], [single_len, 1.35, 0.45], trim, 0.0, group)

	# Sexpartite Ribbed Vault (transverse, intermediate, diagonal crossing ribs + keystone + shell)
	for px: float in [-hl, 0.0, hl]:
		_pointed_arch_beams("%s_Trans_%d" % [label, int(px)], Vector3(px, 0.0, z_spring), yn, vault_height - z_spring, 0.42 if px != 0.0 else 0.30, 0.38, trim, group, 7, true)
	for s: float in [-1.0, 1.0]:
		Geo.gen_beam("%s_DiagA_%d" % [label, int(s)], [-hl, -s * yn, z_spring], [0.0, 0.0, vault_height], 0.30, 0.38, trim, group, 0.0)
		Geo.gen_beam("%s_DiagB_%d" % [label, int(s)], [hl, s * yn, z_spring], [0.0, 0.0, vault_height], 0.30, 0.38, trim, group, 0.0)
	Geo.gen_cylinder(label + "_Keystone", [0.0, 0.0, vault_height - 0.15], 0.56, 0.42, trim, 10, group)
	# Vault stone ceiling shell & steep 55-deg lead pitched roof
	for s: float in [-1.0, 1.0]:
		var rv := [[-hl, s * (yn + 0.7), z_eave], [hl, s * (yn + 0.7), z_eave], [hl, 0.0, z_ridge], [-hl, 0.0, z_ridge]]
		Geo.gen_mesh("%s_LeadRoof_%d" % [label, int(s)], rv, [[0, 1, 2, 3], [3, 2, 1, 0]], lead, group, 0)
		var sv := [[-hl, s * yn, z_spring + 7.5], [hl, s * yn, z_spring + 7.5], [hl, 0.0, vault_height + 0.2], [-hl, 0.0, vault_height + 0.2]]
		Geo.gen_mesh("%s_VaultShell_%d" % [label, int(s)], sv, [[0, 1, 2, 3], [3, 2, 1, 0]], stone, group, 0)
	Geo.gen_box(label + "_Ridge", [0.0, 0.0, z_ridge + 0.22], [bay_length, 0.30, 0.45], lead, 0.0, group)

	# Oak Nave Pews (leaving 3.2 m central processional aisle)
	if include_pews:
		for r in 6:
			var px := -hl + 1.0 + float(r) * (bay_length / 6.0)
			for side: float in [-1.0, 1.0]:
				Geo.gen_box("%s_Pew_%d_%d" % [label, r, int(side)], [px, side * 3.85, 0.45], [0.48, 4.0, 0.08], oak, 0.0, group)
				Geo.gen_box("%s_PewB_%d_%d" % [label, r, int(side)], [px - 0.20, side * 3.85, 0.72], [0.08, 4.0, 0.52], oak, 0.0, group)
	return group


# ---------------------------------------------------------------------------
# 6. Crossing Bay (4 Compound Piers, 33m Star Vault & 2024 Dark Bronze High Altar)
# ---------------------------------------------------------------------------
static func gen_cathedral_crossing_bay(label: String, mats: Dictionary, width: float = 14.0, length: float = 13.0, vault_height: float = 33.0, include_altar: bool = true, parent = null):
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var stone = mats.get("stone", mats.cream)
	var trim = mats.get("cream", stone)
	var dark = mats.get("stone_dark", stone)
	var bronze = mats.get("iron_dark", dark)
	var gold = mats.get("gold", trim)
	var lead = mats.get("iron_dark", dark)
	var hx := width * 0.5
	var hy := length * 0.5
	var z_sp := vault_height - 11.0

	# 4 Compound Crossing Piers
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var px := sx * hx
			var py := sy * hy
			Geo.gen_box("%s_Pl_%d_%d" % [label, int(sx), int(sy)], [px, py, 0.45], [2.7, 2.7, 0.90], dark, 0.0, group)
			Geo.gen_cylinder("%s_Core_%d_%d" % [label, int(sx), int(sy)], [px, py, 11.5], 0.92, 21.2, stone, 12, group)
			for k in 4:
				var a := float(k) * PI * 0.5
				Geo.gen_cylinder("%s_Sh_%d_%d_%d" % [label, int(sx), int(sy), k], [px + cos(a) * 0.90, py + sin(a) * 0.90, 11.5], 0.24, 21.0, trim, 8, group)
			Geo.gen_box("%s_Cap_%d_%d" % [label, int(sx), int(sy)], [px, py, z_sp], [2.55, 2.55, 0.55], trim, 0.0, group)
			Geo.gen_box("%s_Upper_%d_%d" % [label, int(sx), int(sy)], [px, py, (z_sp + vault_height + 1.5) * 0.5], [1.85, 1.85, vault_height + 1.5 - z_sp], stone, 0.0, group)

	# 4 Great 33m Arches + Star Vault Ribs + Keystone
	for sy: float in [-1.0, 1.0]:
		_pointed_arch_beams("%s_ArcNS_%d" % [label, int(sy)], Vector3(0.0, sy * hy, z_sp), hx - 0.6, vault_height - z_sp, 0.65, 1.25, trim, group, 7, false)
	for sx: float in [-1.0, 1.0]:
		_pointed_arch_beams("%s_ArcEW_%d" % [label, int(sx)], Vector3(sx * hx, 0.0, z_sp), hy - 0.6, vault_height - z_sp, 0.65, 1.25, trim, group, 7, true)
	for s: float in [-1.0, 1.0]:
		Geo.gen_beam("%s_DiagA_%d" % [label, int(s)], [-hx, -s * hy, z_sp], [0.0, 0.0, vault_height], 0.36, 0.42, trim, group, 0.0)
		Geo.gen_beam("%s_DiagB_%d" % [label, int(s)], [hx, s * hy, z_sp], [0.0, 0.0, vault_height], 0.36, 0.42, trim, group, 0.0)
	Geo.gen_cylinder(label + "_Keystone", [0.0, 0.0, vault_height - 0.15], 0.72, 0.55, gold, 12, group)

	# Crossing N-S Transept Roof Span (over Y in [-23.6, +23.6])
	var z_eave := vault_height + 1.5
	var z_ridge := z_eave + 9.0
	for sx: float in [-1.0, 1.0]:
		var rv := [[sx * (hx + 0.2), -23.6, z_eave], [sx * (hx + 0.2), 23.6, z_eave], [0.0, 23.6, z_ridge], [0.0, -23.6, z_ridge]]
		Geo.gen_mesh("%s_TrRoof_%d" % [label, int(sx)], rv, [[0, 1, 2, 3], [3, 2, 1, 0]], lead, group, 0)
	Geo.gen_box(label + "_TrRidge", [0.0, 0.0, z_ridge + 0.22], [0.30, 47.2, 0.45], lead, 0.0, group)

	# 2024 Dark Bronze High Altar on 3-step Dais + Candlesticks
	if include_altar:
		Geo.gen_box(label + "_Dais1", [0.0, 0.0, 0.075], [5.6, 4.8, 0.15], trim, 0.0, group)
		Geo.gen_box(label + "_Dais2", [0.0, 0.0, 0.225], [4.6, 3.8, 0.15], trim, 0.0, group)
		Geo.gen_box(label + "_Dais3", [0.0, 0.0, 0.375], [3.6, 2.8, 0.15], trim, 0.0, group)
		Geo.gen_box(label + "_Altar", [0.0, 0.0, 0.45 + 0.575], [1.85, 1.00, 1.15], bronze, 0.0, group)
		Geo.gen_box(label + "_AltarCrossV", [0.0, 0.0, 2.00], [0.06, 0.06, 0.80], gold, 0.0, group)
		Geo.gen_box(label + "_AltarCrossH", [0.0, 0.0, 2.18], [0.46, 0.06, 0.06], gold, 0.0, group)
		for cx: float in [-1.45, 0.0, 1.45]:
			for cy: float in [-0.95, 0.95]:
				Geo.gen_cylinder("%s_Cnd_%d_%d" % [label, int(cx * 10), int(cy * 10)], [cx, cy, 1.05], 0.04, 1.2, gold, 8, group)
	return group


# ---------------------------------------------------------------------------
# 7. Transept Rayonnant Rose Facade (13.1 m Rose Window + Glazed Triforium + Gable)
# ---------------------------------------------------------------------------
static func gen_cathedral_transept_facade(label: String, mats: Dictionary, width: float = 14.5, height: float = 34.0, rose_radius: float = 6.55, gable_height: float = 11.0, parent = null):
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var stone = mats.get("stone", mats.cream)
	var trim = mats.get("cream", stone)
	var oak = mats.get("wood_dark", mats.stone_dark)
	var glass = mats.get("glass", trim)
	var hw := width * 0.5

	# Two monumental flanking buttress turrets with 49 m pinnacles
	for sx: float in [-1.0, 1.0]:
		Geo.gen_box("%s_Turret_%d" % [label, int(sx)], [sx * hw, 0.0, height * 0.5], [2.4, 2.6, height], stone, 0.0, group)
		_pinnacle("%s_Pin_%d" % [label, int(sx)], sx * hw, 0.0, height, 1.2, 13.5, stone, trim, group)

	# Portal tier (0 -> 14 m) + Glazed Triforium (14.5 -> 19.5 m)
	Geo.gen_box(label + "_Door", [0.0, 0.0, 3.0], [4.8, 0.45, 6.0], oak, 0.0, group)
	_pointed_arch_beams(label + "_PortalArc", Vector3(0.0, -0.35, 6.2), 3.6, 6.8, 0.55, 1.2, trim, group, 6, false)
	Geo.gen_box(label + "_TrifBot", [0.0, 0.0, 14.4], [width - 1.5, 1.5, 0.45], trim, 0.0, group)
	Geo.gen_box(label + "_TrifTop", [0.0, 0.0, 19.6], [width - 1.5, 1.5, 0.45], trim, 0.0, group)
	Geo.gen_box(label + "_TrifGlass", [0.0, 0.0, 17.0], [width - 2.2, 0.08, 4.8], glass, 0.0, group)
	for i in 9:
		var cx := -5.6 + float(i) * 1.4
		Geo.gen_cylinder("%s_TC%d" % [label, i], [cx, 0.0, 17.0], 0.12, 4.8, trim, 6, group)

	# Monumental 13.1 m Rayonnant Rose Window (center Z = 26.5 m)
	var rz := 26.5
	var rr := clampf(float(rose_radius), 2.5, 7.2)
	Geo.gen_cylinder(label + "_RoseGlass", [0.0, 0.0, rz], rr - 0.08, 0.06, glass, 24, group)
	for r_ring: float in [0.95, 2.75, 4.65, rr]:
		var segs := 24
		for i in segs:
			var a0 := TAU * float(i) / float(segs)
			var a1 := TAU * float(i + 1) / float(segs)
			Geo.gen_beam("%s_RR_%d_%d" % [label, int(r_ring * 10), i],
				[r_ring * cos(a0), 0.0, rz + r_ring * sin(a0)],
				[r_ring * cos(a1), 0.0, rz + r_ring * sin(a1)], 0.18, 0.30, trim, group, 0.0)
	for i in 24:
		var a := TAU * float(i) / 24.0
		var r0 := 0.95 if (i % 2 == 0) else 2.75
		Geo.gen_beam("%s_Sp_%d" % [label, i],
			[r0 * cos(a), 0.0, rz + r0 * sin(a)],
			[rr * cos(a), 0.0, rz + rr * sin(a)], 0.11, 0.22, trim, group, 0.0)

	# Monumental Openwork Triangular Gable (34.0 -> 45.0 m)
	Geo.gen_box(label + "_GableCornice", [0.0, 0.0, height], [width - 0.8, 1.5, 0.60], trim, 0.0, group)
	var gv := [[-hw + 0.5, -0.45, height], [hw - 0.5, -0.45, height], [0.0, -0.45, height + gable_height],
			   [-hw + 0.5, 0.45, height], [hw - 0.5, 0.45, height], [0.0, 0.45, height + gable_height]]
	Geo.gen_mesh(label + "_GableWall", gv, [[0, 1, 2], [5, 4, 3], [0, 3, 5, 2], [1, 2, 5, 4]], stone, group, 0)
	Geo.gen_beam(label + "_GableL", [-hw + 0.4, -0.55, height], [0.0, -0.55, height + gable_height + 0.2], 0.36, 0.36, trim, group, 0.0)
	Geo.gen_beam(label + "_GableR", [hw - 0.4, -0.55, height], [0.0, -0.55, height + gable_height + 0.2], 0.36, 0.36, trim, group, 0.0)
	_pinnacle(label + "_GableFinial", 0.0, 0.0, height + gable_height, 0.32, 2.4, trim, trim, group)
	return group


# ---------------------------------------------------------------------------
# 8. Viollet-le-Duc 96 m Crossing Spire (Flèche, Z = 0 -> 54 m above roof ridge)
# ---------------------------------------------------------------------------
static func gen_cathedral_crossing_spire(label: String, mats: Dictionary, base_width: float = 7.6, spire_height: float = 54.0, stage_count: int = 2, include_apostles: bool = true, parent = null):
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var lead = mats.get("iron_dark", mats.stone_dark)
	var patina = mats.get("green", lead)
	var gold = mats.get("gold", mats.cream)
	var h := maxf(24.0, float(spire_height))

	# Square-to-octagonal lead base pedestal (0 -> 6 m)
	Geo.gen_box(label + "_Base", [0.0, 0.0, 2.5], [base_width, base_width, 5.0], lead, 0.0, group)
	Geo.gen_cylinder(label + "_OctBase", [0.0, 0.0, 5.5], base_width * 0.56, 2.0, lead, 8, group)

	# 16 Verdigris Bronze Apostle & Evangelist Statues along 4 diagonal roof ridges
	if include_apostles:
		for k in 4:
			var ang := PI * 0.25 + float(k) * PI * 0.5
			var dx := cos(ang)
			var dy := sin(ang)
			Geo.gen_beam("%s_DiagRidge_%d" % [label, k], [dx * 5.8, dy * 5.8, 0.2], [dx * 3.2, dy * 3.2, 6.8], 0.65, 0.65, lead, group, 0.0)
			for s in 4:
				var dist := 5.4 - float(s) * 0.72
				var zb := 0.8 + float(s) * 1.45
				_statue("%s_Ap_%d_%d" % [label, k, s], dx * dist, dy * dist, zb, 2.8, patina, group, false)

	# Two Octagonal Openwork Gothic Stages (6 -> 22 m)
	var n_st := clampi(int(stage_count), 1, 3)
	var z_curr := 6.0
	for st_i in n_st:
		var st_h := 8.0 if st_i == 0 else 7.5
		var r_st := 3.65 - float(st_i) * 0.90
		Geo.gen_cylinder("%s_StBase_%d" % [label, st_i], [0.0, 0.0, z_curr + 0.35], r_st * 1.08, 0.7, lead, 8, group)
		Geo.gen_cylinder("%s_StCore_%d" % [label, st_i], [0.0, 0.0, z_curr + st_h * 0.5], r_st * 0.42, st_h, lead, 8, group)
		for i in 8:
			var a := PI / 8.0 + TAU * float(i) / 8.0
			Geo.gen_cylinder("%s_StCol_%d_%d" % [label, st_i, i], [r_st * cos(a), r_st * sin(a), z_curr + st_h * 0.5], 0.24, st_h, lead, 6, group)
			_pinnacle("%s_StPin_%d_%d" % [label, st_i, i], r_st * 1.06 * cos(a), r_st * 1.06 * sin(a), z_curr + st_h - 0.2, 0.30, 3.0, lead, lead, group)
		z_curr += st_h

	# Slender Octagonal Needle Spire with Crockets (z_curr -> h - 5.0)
	var needle_h := maxf(10.0, h - 5.0 - z_curr)
	var segs := 8
	for i in segs:
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var r := maxf(0.14, 2.35 * (1.0 - t0 * 0.92))
		Geo.gen_cylinder("%s_Needle_%d" % [label, i], [0.0, 0.0, z_curr + (t0 + t1) * 0.5 * needle_h], r, needle_h / float(segs), lead, 8, group)

	# Gilded Summit Crown, Cross & Rooster Weathervane (h - 5.0 -> h)
	var z_top := h - 5.0
	Geo.gen_cylinder(label + "_Crown", [0.0, 0.0, z_top + 0.4], 0.46, 0.85, gold, 10, group)
	Geo.gen_cylinder(label + "_CrossV", [0.0, 0.0, z_top + 2.5], 0.08, 4.0, gold, 8, group)
	Geo.gen_box(label + "_CrossH", [0.0, 0.0, z_top + 2.8], [2.3, 0.14, 0.14], gold, 0.0, group)
	Geo.gen_box(label + "_Rooster", [0.0, 0.0, h - 0.25], [0.75, 0.16, 0.55], gold, 0.0, group)
	return group


# ---------------------------------------------------------------------------
# 9. Semicircular Apse / Chevet with Double Ambulatory & Radiating Chapels
# ---------------------------------------------------------------------------
static func gen_cathedral_apse_chevet(label: String, mats: Dictionary, inner_radius: float = 6.5, outer_radius: float = 23.0, vault_height: float = 33.0, segments: int = 5, include_golden_cross: bool = true, parent = null):
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var stone = mats.get("stone", mats.cream)
	var trim = mats.get("cream", stone)
	var dark = mats.get("stone_dark", stone)
	var lead = mats.get("iron_dark", dark)
	var gold = mats.get("gold", trim)
	var glass = mats.get("glass", trim)

	var n := clampi(int(segments), 4, 8)
	var r1 := maxf(4.0, float(inner_radius))
	var r2 := r1 + (outer_radius - r1) * 0.36
	var r3 := r1 + (outer_radius - r1) * 0.72
	var r4 := outer_radius
	var z_eave := vault_height + 1.5
	var z_ridge := z_eave + 9.0

	# Semicircular polygon vertices from -90 deg to +90 deg (+X eastward)
	for i in range(n + 1):
		var a := -PI * 0.5 + PI * float(i) / float(n)
		var ca := cos(a)
		var sa := sin(a)
		# Inner apse pier (height 33m) + ambulatory piers
		Geo.gen_cylinder("%s_P1_%d" % [label, i], [r1 * ca, r1 * sa, 16.5], 0.62, vault_height, stone, 10, group)
		Geo.gen_cylinder("%s_P2_%d" % [label, i], [r2 * ca, r2 * sa, 5.25], 0.50, 10.5, stone, 10, group)
		Geo.gen_cylinder("%s_P3_%d" % [label, i], [r3 * ca, r3 * sa, 5.25], 0.52, 10.5, stone, 10, group)
		# Umbrella rib to apse keystone
		Geo.gen_beam("%s_UmbRib_%d" % [label, i], [r1 * ca, r1 * sa, vault_height - 11.0], [0.0, 0.0, vault_height], 0.32, 0.36, trim, group, 0.0)

	for i in n:
		var a0 := -PI * 0.5 + PI * float(i) / float(n)
		var a1 := -PI * 0.5 + PI * float(i + 1) / float(n)
		var am := 0.5 * (a0 + a1)
		var p0 := Vector2(r1 * cos(a0), r1 * sin(a0))
		var p1 := Vector2(r1 * cos(a1), r1 * sin(a1))
		var pm := (p0 + p1) * 0.5
		var chord := p0.distance_to(p1)
		# Clerestory stained glass panel & upper wall
		Geo.gen_box("%s_ClerG_%d" % [label, i], [pm.x, pm.y, 26.0], [0.12, chord * 0.78, 10.5], glass, 0.0, group)
		Geo.gen_beam("%s_Eave_%d" % [label, i], [p0.x, p0.y, z_eave], [p1.x, p1.y, z_eave], 0.95, 0.85, trim, group, 0.0)
		# Half-conical lead apse roof segment
		var rv := [[p0.x * 1.08, p0.y * 1.08, z_eave], [p1.x * 1.08, p1.y * 1.08, z_eave], [0.0, 0.0, z_ridge]]
		Geo.gen_mesh("%s_LeadSeg_%d" % [label, i], rv, [[0, 1, 2], [2, 1, 0]], lead, group, 0)
		# Radiating Chapel at R3 -> R4 with conical lead roof
		var cx := (r3 + r4) * 0.5 * cos(am)
		var cy := (r3 + r4) * 0.5 * sin(am)
		var chap_r := maxf(2.2, (r4 - r3) * 0.58)
		Geo.gen_cylinder("%s_Chap_%d" % [label, i], [cx, cy, 5.2], chap_r, 10.4, stone, 6, group)
		Geo.gen_cylinder("%s_ChapG_%d" % [label, i], [cx + cos(am) * chap_r * 0.85, cy + sin(am) * chap_r * 0.85, 5.8], chap_r * 0.35, 5.8, glass, 6, group)
		Geo.gen_cylinder("%s_ChapRoof_%d" % [label, i], [cx, cy, 11.8], chap_r * 0.85, 2.8, lead, 6, group)
		# Ambulatory & tribune terrace rings
		var ax := (r1 + r2) * 0.5 * cos(am)
		var ay := (r1 + r2) * 0.5 * sin(am)
		Geo.gen_cylinder("%s_AmbRoof_%d" % [label, i], [ax, ay, 19.4], (r2 - r1) * 0.65, 0.55, dark, 6, group)

	Geo.gen_cylinder(label + "_ApseKeystone", [0.0, 0.0, vault_height - 0.15], 0.62, 0.45, trim, 10, group)
	# Eastern Sanctuary High Altar & Iconic Golden Cross
	if include_golden_cross:
		Geo.gen_box(label + "_PietaBase", [3.6, 0.0, 0.9], [2.4, 3.2, 1.8], trim, 0.0, group)
		Geo.gen_box(label + "_GoldCrossV", [4.2, 0.0, 4.6], [0.16, 0.16, 5.6], gold, 0.0, group)
		Geo.gen_box(label + "_GoldCrossH", [4.2, 0.0, 6.0], [0.16, 2.6, 0.16], gold, 0.0, group)
	return group


# ---------------------------------------------------------------------------
# 10. Gothic Flying Buttress (Single-Span 15m Chevet or Double-Tier Nave/Choir)
# ---------------------------------------------------------------------------
static func gen_cathedral_flying_buttress(label: String, mats: Dictionary, span: float = 15.0, pier_height: float = 28.0, spring_height: float = 21.5, target_height: float = 31.8, double_tier: bool = true, pinnacle_height: float = 8.5, parent = null):
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var stone = mats.get("stone", mats.cream)
	var trim = mats.get("cream", stone)
	var dark = mats.get("stone_dark", stone)
	var sp := maxf(4.0, float(span))

	# Outer stepped buttress pier at X = sp, leaping inward to X = 0
	Geo.gen_box(label + "_OuterLower", [sp, 0.0, pier_height * 0.28], [3.2, 1.85, pier_height * 0.56], stone, 0.0, group)
	Geo.gen_box(label + "_OuterUpper", [sp - 0.25, 0.0, pier_height * 0.78], [2.5, 1.65, pier_height * 0.44], stone, 0.0, group)
	_pinnacle(label + "_OuterPin", sp - 0.25, 0.0, pier_height, 0.92, pinnacle_height, stone, trim, group)
	# Projecting Gargoyle Waterspout
	Geo.gen_beam(label + "_Gargoyle", [sp + 0.8, 0.0, pier_height - 1.2], [sp + 2.6, 0.0, pier_height - 1.4], 0.34, 0.36, dark, group, 0.0)

	# Upper sweeping flying arch from outer pier to clerestory wall (X = sp -> 0)
	var p0 := Vector3(sp - 1.0, 0.0, spring_height)
	var p1 := Vector3(sp * 0.48, 0.0, (spring_height + target_height) * 0.5 + 2.4)
	var p2 := Vector3(0.0, 0.0, target_height)
	var segs := 8
	for i in segs:
		var a := _qbez(p0, p1, p2, float(i) / float(segs))
		var b := _qbez(p0, p1, p2, float(i + 1) / float(segs))
		Geo.gen_beam("%s_FlyUp_%d" % [label, i], [a.x, a.y, a.z], [b.x, b.y, b.z], 0.82, 1.15, trim, group, 0.0)

	# Optional Double-Tier intermediate pier & lower flying arch (Nave & Choir flanks)
	if double_tier:
		var mid_x := sp * 0.45
		Geo.gen_box(label + "_MidPier", [mid_x, 0.0, pier_height * 0.46], [1.65, 1.45, pier_height * 0.92], stone, 0.0, group)
		_pinnacle(label + "_MidPin", mid_x, 0.0, pier_height * 0.92, 0.62, pinnacle_height * 0.62, stone, trim, group)
		var q0 := Vector3(sp - 1.0, 0.0, spring_height - 6.8)
		var q1 := Vector3(sp * 0.48, 0.0, (spring_height + target_height) * 0.5 - 5.2)
		var q2 := Vector3(0.0, 0.0, target_height - 7.2)
		for i in segs:
			var a := _qbez(q0, q1, q2, float(i) / float(segs))
			var b := _qbez(q0, q1, q2, float(i + 1) / float(segs))
			Geo.gen_beam("%s_FlyLo_%d" % [label, i], [a.x, a.y, a.z], [b.x, b.y, b.z], 0.72, 0.95, stone, group, 0.0)
	return group


# ---------------------------------------------------------------------------
# 11. Interior West Grand Organ & Stone Tribune Loft
# ---------------------------------------------------------------------------
static func gen_cathedral_grand_organ(label: String, mats: Dictionary, width: float = 10.0, height: float = 13.5, depth: float = 4.2, tower_count: int = 5, parent = null):
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var trim = mats.get("cream", mats.stone)
	var oak = mats.get("wood_dark", mats.stone_dark)
	var pipes = mats.get("iron", mats.cream)
	var hw := width * 0.5

	# Stone organ loft platform & balustrade
	Geo.gen_box(label + "_Loft", [0.0, 0.0, -0.45], [width + 2.4, depth, 0.90], trim, 0.0, group)
	_balustrade(label + "_LoftBal", -hw - 1.0, hw + 1.0, depth * 0.48, 0.0, 1.15, 0.25, trim, group, false)

	# Dark oak organ buffet case + 5 gothic pipe towers + pewter pipe arrays
	Geo.gen_box(label + "_CaseBase", [0.0, -depth * 0.25, 1.75], [width, 1.8, 3.5], oak, 0.0, group)
	var n_t := clampi(int(tower_count), 3, 7)
	for i in n_t:
		var frac := float(i) / float(maxi(1, n_t - 1)) * 2.0 - 1.0
		var tx := frac * (hw - 0.85)
		var th := height * (1.0 if absf(frac) < 0.15 else (0.90 if absf(frac) > 0.75 else 0.76))
		var tw := 1.75 if absf(frac) < 0.15 else 1.25
		Geo.gen_box("%s_Tw_%d" % [label, i], [tx, -depth * 0.22, 3.5 + (th - 3.5) * 0.5], [tw, 1.85, th - 3.5], oak, 0.0, group)
		Geo.gen_box("%s_TwCap_%d" % [label, i], [tx, -depth * 0.18, th + 0.15], [tw + 0.25, 2.05, 0.45], oak, 0.0, group)
		for p in 5:
			var px := tx - tw * 0.36 + (float(p) / 4.0) * (tw * 0.72)
			var ph := (th - 3.8) * 0.92
			Geo.gen_cylinder("%s_Pipe_%d_%d" % [label, i, p], [px, -depth * 0.22 + 1.02, 3.6 + ph * 0.5], 0.075, ph, pipes, 6, group)
	return group
