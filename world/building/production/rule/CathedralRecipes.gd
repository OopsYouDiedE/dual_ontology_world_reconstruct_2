@tool
extends RefCounted
## Procedural Notre-Dame de Paris cathedral architectural recipes in native
## ArchBuilder Z-up RecipeGeometry space, calibrated for visual parity with
## the Blender 5.3 Cycles reference renders (true upright rose tracery,
## Lutetian limestone / blue-grey lead / verdigris bronze / luminous stained
## glass PBR palette, curved vaults, checkerboard floor, and full enclosures).

const Geo = preload("res://world/building/recipes/Shared/RecipeGeometry.gd")

static var _nd_palette: Dictionary = {}


static func _stained_glass_texture(tint_a: Color, tint_b: Color, accent: Color) -> ImageTexture:
	var sz := 96
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var cells := 8
	var step := sz / cells
	for y in sz:
		for x in sz:
			var gx := int(x / step)
			var gy := int(y / step)
			var lx := x % step
			var ly := y % step
			var border := lx == 0 or ly == 0 or lx == step - 1 or ly == step - 1
			var diag := absf(float(lx) - float(ly)) < 1.1 or absf(float(lx + ly) - float(step - 1)) < 1.1
			if border or (diag and ((gx + gy) % 3 == 0)):
				img.set_pixel(x, y, Color(0.10, 0.11, 0.14, 0.96))
			else:
				var h := (gx * 37 + gy * 73) % 7
				var col := tint_a if h < 3 else (tint_b if h < 6 else accent)
				img.set_pixel(x, y, col)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _nd_mats() -> Dictionary:
	if not _nd_palette.is_empty():
		return _nd_palette
	var p := {}
	p["stone"] = Geo.gen_solid_material("ND_Limestone_Main", "#CFC0A4", 0.78, 0.0, 0.0, false)
	p["trim"] = Geo.gen_solid_material("ND_Limestone_Trim", "#DDD0B8", 0.70, 0.0, 0.0, false)
	p["dark"] = Geo.gen_solid_material("ND_Limestone_Dark", "#837868", 0.84, 0.0, 0.0, false)
	p["lead"] = Geo.gen_solid_material("ND_Lead_Roof", "#606B77", 0.56, 0.28, 0.0, false)
	p["patina"] = Geo.gen_solid_material("ND_Bronze_Patina", "#3C7F6A", 0.38, 0.72, 0.0, false)
	p["bronze"] = Geo.gen_solid_material("ND_Bronze_Altar", "#4A3624", 0.28, 0.85, 0.0, false)
	p["gold"] = Geo.gen_solid_material("ND_Gold_Gilt", "#F2C44B", 0.20, 0.95, 0.0, false)
	p["oak"] = Geo.gen_solid_material("ND_Oak_Dark", "#5E3C26", 0.50, 0.0, 0.0, false)
	p["pipes"] = Geo.gen_solid_material("ND_Organ_Pipes", "#BCC2C7", 0.25, 0.92, 0.0, false)
	p["marble_w"] = Geo.gen_solid_material("ND_Marble_White", "#ECE7DC", 0.24, 0.0, 0.0, false)
	p["marble_b"] = Geo.gen_solid_material("ND_Marble_Black", "#464C56", 0.24, 0.0, 0.0, false)

	var tex_rose_b := _stained_glass_texture(Color(0.20, 0.36, 0.88, 0.84), Color(0.30, 0.50, 0.94, 0.84), Color(0.92, 0.72, 0.26, 0.86))
	var tex_rose_r := _stained_glass_texture(Color(0.80, 0.18, 0.34, 0.84), Color(0.28, 0.42, 0.86, 0.84), Color(0.95, 0.76, 0.30, 0.86))
	var tex_cler := _stained_glass_texture(Color(0.32, 0.50, 0.88, 0.78), Color(0.68, 0.24, 0.40, 0.78), Color(0.88, 0.70, 0.30, 0.80))

	var rose_blue: StandardMaterial3D = Geo.gen_solid_material("ND_Glass_Rose_Blue", "#FFFFFF", 0.18, 0.0, 1.35, true)
	rose_blue.albedo_texture = tex_rose_b
	rose_blue.emission_texture = tex_rose_b
	rose_blue.uv1_triplanar = true
	rose_blue.uv1_scale = Vector3(0.42, 0.42, 0.42)
	rose_blue.cull_mode = BaseMaterial3D.CULL_DISABLED
	p["rose_blue"] = rose_blue

	var rose_ruby: StandardMaterial3D = Geo.gen_solid_material("ND_Glass_Rose_Ruby", "#FFFFFF", 0.18, 0.0, 1.35, true)
	rose_ruby.albedo_texture = tex_rose_r
	rose_ruby.emission_texture = tex_rose_r
	rose_ruby.uv1_triplanar = true
	rose_ruby.uv1_scale = Vector3(0.42, 0.42, 0.42)
	rose_ruby.cull_mode = BaseMaterial3D.CULL_DISABLED
	p["rose_ruby"] = rose_ruby

	var glass_cler: StandardMaterial3D = Geo.gen_solid_material("ND_Glass_Clerestory", "#FFFFFF", 0.22, 0.0, 1.05, true)
	glass_cler.albedo_texture = tex_cler
	glass_cler.emission_texture = tex_cler
	glass_cler.uv1_triplanar = true
	glass_cler.uv1_scale = Vector3(0.48, 0.48, 0.48)
	glass_cler.cull_mode = BaseMaterial3D.CULL_DISABLED
	p["glass"] = glass_cler

	# Ensure roof/vault sheet materials render cleanly from both sides
	(p["lead"] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	(p["stone"] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	(p["dark"] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	(p["trim"] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	(p["oak"] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED
	_nd_palette = p
	return _nd_palette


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


static func _upright_rose_disc(label: String, cx: float, cy: float, cz: float, radius: float, mat_a, mat_b, parent, segs: int = 24) -> void:
	## Build an upright stained-glass rose disc standing in the local X-Z plane (facing Y).
	var verts_a: Array = [[cx, cy, cz]]
	var faces_a: Array = []
	var verts_b: Array = [[cx, cy, cz]]
	var faces_b: Array = []
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var p0 := [cx + radius * cos(a0), cy, cz + radius * sin(a0)]
		var p1 := [cx + radius * cos(a1), cy, cz + radius * sin(a1)]
		if i % 2 == 0:
			var base := verts_a.size()
			verts_a.append(p0)
			verts_a.append(p1)
			faces_a.append([0, base, base + 1])
		else:
			var base := verts_b.size()
			verts_b.append(p0)
			verts_b.append(p1)
			faces_b.append([0, base, base + 1])
	Geo.gen_mesh(label + "_GlassA", verts_a, faces_a, mat_a, parent, 0)
	Geo.gen_mesh(label + "_GlassB", verts_b, faces_b, mat_b, parent, 0)


static func _upright_rose_spandrel(label: String, cx: float, cy: float, cz: float, half_w: float, z0: float, z1: float, radius: float, depth: float, mat, parent, segs: int = 24) -> void:
	## Solid masonry spandrel framing a true circular opening in the local X-Z plane (thickness along Y).
	var hd := depth * 0.5
	var verts: Array = []
	var faces: Array = []
	for i in segs:
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var ix0 := cx + radius * cos(a0)
		var iz0 := cz + radius * sin(a0)
		var ix1 := cx + radius * cos(a1)
		var iz1 := cz + radius * sin(a1)
		# Project radially onto bounding rectangle [cx-half_w, cx+half_w] x [z0, z1]
		var ox0 := cx + clampf((half_w / maxf(0.01, absf(cos(a0)))) * cos(a0), -half_w, half_w)
		var oz0 := cz + clampf(((z1 - cz if sin(a0) >= 0.0 else cz - z0) / maxf(0.01, absf(sin(a0)))) * sin(a0), z0 - cz, z1 - cz)
		var ox1 := cx + clampf((half_w / maxf(0.01, absf(cos(a1)))) * cos(a1), -half_w, half_w)
		var oz1 := cz + clampf(((z1 - cz if sin(a1) >= 0.0 else cz - z0) / maxf(0.01, absf(sin(a1)))) * sin(a1), z0 - cz, z1 - cz)
		var b := verts.size()
		verts.append_array([
			[ix0, cy - hd, iz0], [ox0, cy - hd, oz0], [ox1, cy - hd, oz1], [ix1, cy - hd, iz1],
			[ix0, cy + hd, iz0], [ox0, cy + hd, oz0], [ox1, cy + hd, oz1], [ix1, cy + hd, iz1],
		])
		faces.append([b, b + 1, b + 2, b + 3])
		faces.append([b + 7, b + 6, b + 5, b + 4])
		faces.append([b, b + 3, b + 7, b + 4])
	Geo.gen_mesh(label, verts, faces, mat, parent, 0)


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


static func _checker_floor(label: String, x0: float, x1: float, y0: float, y1: float, tile_sz: float, m_w, m_b, parent, max_r: float = -1.0) -> void:
	var verts_w: Array = []
	var faces_w: Array = []
	var verts_b: Array = []
	var faces_b: Array = []
	var nx := maxi(1, int(round((x1 - x0) / tile_sz)))
	var ny := maxi(1, int(round((y1 - y0) / tile_sz)))
	var dx := (x1 - x0) / float(nx)
	var dy := (y1 - y0) / float(ny)
	for ix in nx:
		for iy in ny:
			var xa := x0 + float(ix) * dx
			var xb := xa + dx
			var ya := y0 + float(iy) * dy
			var yb := ya + dy
			if max_r > 0.0:
				var cx := 0.5 * (xa + xb)
				var cy := 0.5 * (ya + yb)
				if cx * cx + cy * cy > max_r * max_r:
					continue
			if (ix + iy) % 2 == 0:
				var b := verts_w.size()
				verts_w.append_array([[xa, ya, 0.03], [xb, ya, 0.03], [xb, yb, 0.03], [xa, yb, 0.03]])
				faces_w.append([b, b + 1, b + 2, b + 3])
			else:
				var b := verts_b.size()
				verts_b.append_array([[xa, ya, 0.03], [xb, ya, 0.03], [xb, yb, 0.03], [xa, yb, 0.03]])
				faces_b.append([b, b + 1, b + 2, b + 3])
	if not faces_w.is_empty():
		Geo.gen_mesh(label + "_White", verts_w, faces_w, m_w, parent, 0)
	if not faces_b.is_empty():
		Geo.gen_mesh(label + "_Black", verts_b, faces_b, m_b, parent, 0)


# ---------------------------------------------------------------------------
# 1. Cathedral Portal Bay
# ---------------------------------------------------------------------------
static func gen_cathedral_portal_bay(label: String, _mats: Dictionary, span: float = 12.6, height: float = 19.8, depth: float = 3.2, orders: int = 5, has_gable: bool = false, door_width: float = 4.6, door_height: float = 5.0, parent = null):
	var m := _nd_mats()
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var n_ord := clampi(int(orders), 2, 7)
	var hw := maxf(2.4, float(span) * 0.5)
	var d_hw := clampf(float(door_width) * 0.5, 1.0, hw - 0.6)
	var d_h := clampf(float(door_height), 2.8, height * 0.55)
	var step_d := maxf(0.25, float(depth) / float(n_ord))

	var cheek_w := maxf(0.8, hw - d_hw - 1.4)
	Geo.gen_box(label + "_CheekL", [-hw + cheek_w * 0.5, 0.0, height * 0.5], [cheek_w, depth, height], m.stone, 0.0, group)
	Geo.gen_box(label + "_CheekR", [hw - cheek_w * 0.5, 0.0, height * 0.5], [cheek_w, depth, height], m.stone, 0.0, group)
	var arch_top := minf(height - 1.2, d_h + d_hw * 3.1)
	Geo.gen_box(label + "_UpperWall", [0.0, 0.0, (arch_top + height) * 0.5], [span, depth * 0.92, maxf(0.6, height - arch_top)], m.stone, 0.0, group)
	# Solid masonry backing behind stepped archivolts and doors to seal spandrel corners
	Geo.gen_box(label + "_BackWall", [0.0, depth * 0.5 + 0.16, height * 0.5], [span, 0.55, height], m.stone, 0.0, group)

	for i in n_ord:
		var t := float(i) / float(maxi(1, n_ord - 1))
		var py := -depth * 0.5 + (float(i) + 0.5) * step_d
		var ohw := lerpf(hw - cheek_w * 0.65, d_hw + 0.18, t)
		var spring := lerpf(d_h + 1.2, d_h + 0.35, t)
		var rise := lerpf(arch_top - spring, d_hw * 1.15, t)
		_pointed_arch_beams("%s_Ord%d" % [label, i], Vector3(0.0, py, spring), ohw, rise, 0.28, step_d * 1.05, m.trim if i > 0 else m.stone, group, 6, false)
		for s: float in [-1.0, 1.0]:
			Geo.gen_box("%s_Jamb_%d_%d" % [label, i, int(s)], [s * (ohw + 0.18), py, spring * 0.5], [0.36, step_d * 1.02, spring], m.trim, 0.0, group)
			if i >= 1:
				_statue("%s_St_%d_%d" % [label, i, int(s)], s * (ohw + 0.05), py - 0.08, 1.5, 2.2, m.trim, group, false)

	var y_door := depth * 0.5 - 0.35
	Geo.gen_box(label + "_Tymp", [0.0, y_door + 0.12, d_h + d_hw * 0.65], [d_hw * 2.1, 0.45, d_hw * 1.3], m.dark, 0.0, group)
	Geo.gen_box(label + "_Lintel", [0.0, y_door, d_h + 0.22], [d_hw * 2.2, 0.48, 0.45], m.trim, 0.0, group)
	Geo.gen_box(label + "_DoorL", [-d_hw * 0.52, y_door + 0.08, d_h * 0.5], [d_hw * 0.88, 0.28, d_h], m.oak, 0.0, group)
	Geo.gen_box(label + "_DoorR", [d_hw * 0.52, y_door + 0.08, d_h * 0.5], [d_hw * 0.88, 0.28, d_h], m.oak, 0.0, group)
	Geo.gen_box(label + "_Trumeau", [0.0, y_door, d_h * 0.5], [0.46, 0.52, d_h], m.trim, 0.0, group)
	_statue(label + "_TrumeauSt", 0.0, y_door - 0.25, 1.4, 2.4, m.trim, group, false)

	if has_gable:
		var g_hw := hw - cheek_w * 0.5
		var gz0 := d_h + 2.2
		var gz1 := height - 0.2
		var y_g := -depth * 0.5 - 0.12
		var gv := [[-g_hw, y_g, gz0], [g_hw, y_g, gz0], [0.0, y_g, gz1]]
		Geo.gen_mesh(label + "_GableFill", gv, [[0, 1, 2], [2, 1, 0]], m.stone, group, 0)
		Geo.gen_beam(label + "_GableL", [-g_hw, y_g - 0.08, gz0], [0.0, y_g - 0.08, gz1], 0.36, 0.42, m.trim, group, 0.0)
		Geo.gen_beam(label + "_GableR", [g_hw, y_g - 0.08, gz0], [0.0, y_g - 0.08, gz1], 0.36, 0.42, m.trim, group, 0.0)
	return group


# ---------------------------------------------------------------------------
# 2. Gallery of Kings (28 statues + Virgin balustrade)
# ---------------------------------------------------------------------------
static func gen_cathedral_kings_gallery(label: String, _mats: Dictionary, width: float = 43.5, height: float = 4.6, depth: float = 2.6, statue_count: int = 28, has_balustrade: bool = true, parent = null):
	var m := _nd_mats()
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var hw := maxf(2.0, float(width) * 0.5)
	var n := clampi(int(statue_count), 4, 36)

	Geo.gen_box(label + "_LowerCornice", [0.0, 0.0, 0.28], [width + 0.5, depth + 0.4, 0.56], m.trim, 0.0, group)
	Geo.gen_box(label + "_UpperCornice", [0.0, 0.0, height - 0.28], [width + 0.4, depth + 0.35, 0.56], m.trim, 0.0, group)
	Geo.gen_box(label + "_BackWall", [0.0, depth * 0.18, height * 0.5], [width - 0.2, depth * 0.65, height - 1.1], m.dark, 0.0, group)

	var y_col := -depth * 0.45
	var step := (width - 1.2) / float(n)
	for i in range(n + 1):
		var px := -hw + 0.6 + float(i) * step
		Geo.gen_cylinder("%s_Col%d" % [label, i], [px, y_col, 0.56 + (height - 1.65) * 0.5], 0.12, height - 1.65, m.trim, 6, group)
	for i in n:
		var cx := -hw + 0.6 + (float(i) + 0.5) * step
		_pointed_arch_beams("%s_Arc%d" % [label, i], Vector3(cx, y_col, height - 1.15), step * 0.46, 0.62, 0.14, 0.24, m.trim, group, 3, false)
		_statue("%s_King%d" % [label, i], cx, y_col + 0.18, 0.56, height - 1.35, m.trim, group, true)

	if has_balustrade:
		_balustrade(label + "_VirginBal", -hw + 0.2, hw - 0.2, -depth * 0.48, height, 1.25, 0.28, m.trim, group, false)
	return group


# ---------------------------------------------------------------------------
# 3. West Rose Window Tier (4 Stepped Buttresses 0->45m, 9.6m Rose, Twin Lancets & Tower Flanks)
# ---------------------------------------------------------------------------
static func gen_cathedral_west_rose_tier(label: String, _mats: Dictionary, width: float = 43.5, tier_height: float = 15.0, rose_radius: float = 4.8, flank_depth: float = 12.0, parent = null):
	var m := _nd_mats()
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var hw := width * 0.5
	var h := maxf(10.0, float(tier_height))
	var rr := clampf(float(rose_radius), 2.5, 5.5)

	# Four continuous vertical stepped buttresses spanning full facade height (-24.6 -> +20.4 relative to Z=24.6)
	for bx: float in [-hw + 1.1, -8.06, 6.84, hw - 1.1]:
		Geo.gen_box("%s_ButLow_%d" % [label, int(bx)], [bx, 0.0, -12.3], [3.1, 3.2, 24.6], m.stone, 0.0, group)
		Geo.gen_box("%s_ButMid_%d" % [label, int(bx)], [bx, 0.18, h * 0.5], [2.2, 2.8, h], m.stone, 0.0, group)
		Geo.gen_box("%s_ButTop_%d" % [label, int(bx)], [bx, 0.32, h + 2.75], [2.05, 2.5, 5.5], m.stone, 0.0, group)
	# Solid masonry pier infill sealing gaps between the three asymmetric West Portals
	for gap: Array in [[-20.85, 2.2], [-7.25, 3.6], [8.15, 3.4], [20.85, 2.2]]:
		Geo.gen_box("%s_PortalInfill_%d" % [label, int(gap[0] * 10)], [gap[0], 0.9, -14.7], [gap[1], 1.8, 19.8], m.stone, 0.0, group)
	# West Parvis plaza steps in front of the three portals
	Geo.gen_box(label + "_Parvis", [0.0, -3.4, -24.55], [width + 3.0, 4.6, 0.26], m.trim, 0.0, group)

	# Central Bay: Upright 9.6m West Rose Window with true circular spandrel & 12/24 tracery
	var rc_x := -0.61
	var rc_z := 7.0
	_upright_rose_spandrel(label + "_RoseSpandrel", rc_x, 0.15, rc_z, 6.3, 0.0, h, rr, 1.4, m.stone, group, 24)
	_upright_rose_disc(label + "_RoseGlass", rc_x, 0.15, rc_z, rr - 0.08, m.rose_blue, m.rose_ruby, group, 24)
	for r_ring: float in [0.75, 2.35, rr]:
		var segs := 24
		for i in segs:
			var a0 := TAU * float(i) / float(segs)
			var a1 := TAU * float(i + 1) / float(segs)
			Geo.gen_beam("%s_WR_%d_%d" % [label, int(r_ring * 10), i],
				[rc_x + r_ring * cos(a0), 0.0, rc_z + r_ring * sin(a0)],
				[rc_x + r_ring * cos(a1), 0.0, rc_z + r_ring * sin(a1)], 0.16, 0.34, m.trim, group, 0.0)
	for i in 24:
		var a := TAU * float(i) / 24.0
		var r0 := 0.75 if (i % 2 == 0) else 2.35
		Geo.gen_beam("%s_WSp_%d" % [label, i],
			[rc_x + r0 * cos(a), 0.0, rc_z + r0 * sin(a)],
			[rc_x + rr * cos(a), 0.0, rc_z + rr * sin(a)], 0.09, 0.24, m.trim, group, 0.0)
	# Virgin & Child + 2 flanking angels on the Virgin Gallery ledge
	_statue(label + "_Virgin", rc_x, -1.1, 0.2, 3.8, m.trim, group, true)
	_statue(label + "_AngelL", rc_x - 1.55, -1.1, 0.2, 3.1, m.trim, group, false)
	_statue(label + "_AngelR", rc_x + 1.55, -1.1, 0.2, 3.1, m.trim, group, false)

	# North & South Flanking Bays: Twin pointed lancets + upper oculus inside stone surround
	for cx: float in [-14.90, 14.30]:
		Geo.gen_box("%s_FlankTop_%d" % [label, int(cx)], [cx, 0.15, h - 1.5], [10.6, 1.45, 3.0], m.stone, 0.0, group)
		Geo.gen_box("%s_FlankBack_%d" % [label, int(cx)], [cx, 0.65, h * 0.5], [10.8, 0.85, h], m.dark, 0.0, group)
		Geo.gen_box("%s_FlankSpandrel_%d" % [label, int(cx)], [cx, 0.32, 11.1], [9.6, 0.95, 3.8], m.stone, 0.0, group)
		Geo.gen_box("%s_FlankL_%d" % [label, int(cx)], [cx - 4.4, 0.15, h * 0.5], [1.9, 1.35, h], m.stone, 0.0, group)
		Geo.gen_box("%s_FlankR_%d" % [label, int(cx)], [cx + 4.4, 0.15, h * 0.5], [1.9, 1.35, h], m.stone, 0.0, group)
		Geo.gen_box("%s_FlankMull_%d" % [label, int(cx)], [cx, 0.15, 4.8], [0.42, 0.75, 9.6], m.trim, 0.0, group)
		_pointed_arch_beams("%s_FlankBig_%d" % [label, int(cx)], Vector3(cx, -0.35, 7.0), 3.7, 6.0, 0.34, 0.65, m.trim, group, 6, false)
		for s: float in [-1.0, 1.0]:
			_pointed_arch_beams("%s_Lanc_%d_%d" % [label, int(cx), int(s)], Vector3(cx + s * 1.85, 0.0, 6.6), 1.55, 2.8, 0.22, 0.55, m.trim, group, 5, false)
			Geo.gen_box("%s_LancG_%d_%d" % [label, int(cx), int(s)], [cx + s * 1.85, 0.18, 4.8], [3.0, 0.08, 8.8], m.glass, 0.0, group)
		_upright_rose_disc("%s_Oc_%d" % [label, int(cx)], cx, -0.18, 10.8, 1.25, m.rose_blue, m.rose_ruby, group, 12)

	# Side tower-base enclosure walls & west aisle return walls connecting West Facade to Nave (Y in [0, flank_depth])
	for sx: float in [-1.0, 1.0]:
		Geo.gen_box("%s_SideWall_%d" % [label, int(sx)], [sx * (hw - 1.0), flank_depth * 0.5, -2.1], [2.0, flank_depth, 45.0], m.stone, 0.0, group)
		Geo.gen_box("%s_WestAisleEnd_%d" % [label, int(sx)], [sx * 14.25, flank_depth, -14.8], [15.5, 1.1, 19.6], m.stone, 0.0, group)
	# Narthex ceiling & roof connecting West Facade back to Nave roof (Z = 34.5 -> 43.5 => local 9.9 -> 18.9)
	Geo.gen_box(label + "_NarthexVault", [0.0, flank_depth * 0.5, 9.5], [14.0, flank_depth, 0.55], m.stone, 0.0, group)
	for sx: float in [-1.0, 1.0]:
		var rv := [[sx * 7.2, 1.5, 9.9], [sx * 7.2, flank_depth, 9.9], [0.0, flank_depth, 18.9], [0.0, 1.5, 18.9]]
		Geo.gen_mesh("%s_NarthexRoof_%d" % [label, int(sx)], rv, [[0, 1, 2, 3], [3, 2, 1, 0]], m.lead, group, 0)
	return group


# ---------------------------------------------------------------------------
# 4. Grand Gallery Openwork Colonnade & Chimera Parapet
# ---------------------------------------------------------------------------
static func gen_cathedral_grand_gallery(label: String, _mats: Dictionary, width: float = 43.5, depth: float = 3.0, height: float = 5.5, bay_count: int = 24, has_chimeras: bool = true, parent = null):
	var m := _nd_mats()
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var hw := maxf(2.0, float(width) * 0.5)
	var n := clampi(int(bay_count), 4, 32)
	var y_col := -depth * 0.42

	Geo.gen_box(label + "_BaseCornice", [0.0, 0.0, 0.25], [width + 0.5, depth + 0.3, 0.50], m.trim, 0.0, group)
	Geo.gen_box(label + "_TopCornice", [0.0, 0.0, height - 0.28], [width + 0.6, depth + 0.4, 0.56], m.trim, 0.0, group)
	# Recessed masonry backing & tower-base deck so the twin bell towers do not appear to float
	Geo.gen_box(label + "_BackWall", [0.0, depth * 0.35, height * 0.5], [width - 0.4, 0.9, height - 0.5], m.dark, 0.0, group)
	Geo.gen_box(label + "_TowerDeck", [0.0, 4.8, height - 0.22], [width - 0.4, 11.4, 0.45], m.stone, 0.0, group)
	var step := (width - 1.0) / float(n)
	for i in range(n + 1):
		var px := -hw + 0.5 + float(i) * step
		Geo.gen_cylinder("%s_C%d" % [label, i], [px, y_col, 0.50 + (height - 1.65) * 0.5], 0.10, height - 1.65, m.trim, 6, group)
	for i in n:
		var cx := -hw + 0.5 + (float(i) + 0.5) * step
		_pointed_arch_beams("%s_A%d" % [label, i], Vector3(cx, y_col, height - 1.25), step * 0.47, 0.72, 0.13, 0.24, m.trim, group, 3, false)

	_balustrade(label + "_ChimeraBal", -hw, hw, -depth * 0.48, height, 1.45, 0.32, m.trim, group, false)
	if has_chimeras:
		for cx: float in [-hw, -hw * 0.34, hw * 0.34, hw]:
			Geo.gen_box("%s_Chim_%d" % [label, int(cx)], [cx, -depth * 0.55, height + 1.85], [0.55, 0.95, 0.85], m.dark, 0.0, group)
	return group


# ---------------------------------------------------------------------------
# 5. Twin Bell Tower Belfry Stage
# ---------------------------------------------------------------------------
static func gen_cathedral_bell_tower(label: String, _mats: Dictionary, width: float = 14.3, depth: float = 11.4, height: float = 24.0, louver_count: int = 12, pinnacle_height: float = 3.2, parent = null):
	var m := _nd_mats()
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var hw := maxf(3.0, float(width) * 0.5)
	var hd := maxf(3.0, float(depth) * 0.5)
	var bw := 2.1
	var wall_t := 1.4

	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var cx := sx * (hw - bw * 0.5)
			var cy := sy * (hd - bw * 0.5)
			Geo.gen_box("%s_Corner_%d_%d" % [label, int(sx), int(sy)], [cx, cy, height * 0.5], [bw, bw, height], m.stone, 0.0, group)
			_pinnacle("%s_Pin_%d_%d" % [label, int(sx), int(sy)], cx, cy, height, 0.65, pinnacle_height, m.stone, m.trim, group)

	var n_louv := clampi(int(louver_count), 4, 20)
	for sy: float in [-1.0, 1.0]:
		var fy := sy * (hd - wall_t * 0.5)
		Geo.gen_box("%s_MidX_%d" % [label, int(sy)], [0.0, fy, height * 0.5], [1.25, wall_t, height], m.stone, 0.0, group)
		Geo.gen_box("%s_TopX_%d" % [label, int(sy)], [0.0, fy, height - 1.5], [width - bw, wall_t, 3.0], m.stone, 0.0, group)
		var l_hw := (width - 2.0 * bw - 1.25) * 0.25
		for side: float in [-1.0, 1.0]:
			var lx := side * (0.625 + l_hw)
			_pointed_arch_beams("%s_ArchX_%d_%d" % [label, int(sy), int(side)], Vector3(lx, fy, height - 7.5), l_hw * 0.92, 4.8, 0.26, wall_t + 0.2, m.trim, group, 5, false)
			for iz in n_louv:
				var zl := 2.2 + float(iz) * ((height - 9.0) / float(n_louv))
				Geo.gen_box("%s_Lvx_%d_%d_%d" % [label, int(sy), int(side), iz], [lx, fy, zl], [l_hw * 1.75, wall_t * 0.55, 0.16], m.oak, 0.0, group)

	for sx: float in [-1.0, 1.0]:
		var fx := sx * (hw - wall_t * 0.5)
		Geo.gen_box("%s_MidY_%d" % [label, int(sx)], [fx, 0.0, height * 0.5], [wall_t, 1.20, height], m.stone, 0.0, group)
		Geo.gen_box("%s_TopY_%d" % [label, int(sx)], [fx, 0.0, height - 1.5], [wall_t, depth - bw, 3.0], m.stone, 0.0, group)
		var l_hd := (depth - 2.0 * bw - 1.20) * 0.25
		for side: float in [-1.0, 1.0]:
			var ly := side * (0.60 + l_hd)
			_pointed_arch_beams("%s_ArchY_%d_%d" % [label, int(sx), int(side)], Vector3(fx, ly, height - 7.5), l_hd * 0.92, 4.8, 0.26, wall_t + 0.2, m.trim, group, 5, true)
			for iz in n_louv:
				var zl := 2.2 + float(iz) * ((height - 9.0) / float(n_louv))
				Geo.gen_box("%s_Lvy_%d_%d_%d" % [label, int(sx), int(side), iz], [fx, ly, zl], [wall_t * 0.55, l_hd * 1.75, 0.16], m.oak, 0.0, group)

	Geo.gen_box(label + "_Cornice", [0.0, 0.0, height - 0.25], [width + 0.8, depth + 0.8, 0.65], m.trim, 0.0, group)
	Geo.gen_box(label + "_LeadRoof", [0.0, 0.0, height + 0.05], [width - 0.6, depth - 0.6, 0.35], m.lead, 0.0, group)
	_balustrade(label + "_BalS", -hw, hw, -hd, height + 0.1, 1.5, 0.30, m.trim, group, false)
	_balustrade(label + "_BalN", -hw, hw, hd, height + 0.1, 1.5, 0.30, m.trim, group, false)
	_balustrade(label + "_BalW", -hd, hd, -hw, height + 0.1, 1.5, 0.30, m.trim, group, true)
	_balustrade(label + "_BalE", -hd, hd, hw, height + 0.1, 1.5, 0.30, m.trim, group, true)
	return group


# ---------------------------------------------------------------------------
# 6. Nave / Choir Double-Bay (Checkerboard Floor + 3-Tier + Curved Sexpartite Vault + Lead Roof)
# ---------------------------------------------------------------------------
static func gen_cathedral_nave_bay(label: String, _mats: Dictionary, bay_length: float = 12.0, nave_width: float = 13.0, aisle_width: float = 5.9, vault_height: float = 33.0, include_pews: bool = true, parent = null):
	var m := _nd_mats()
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var hl := maxf(4.0, float(bay_length) * 0.5)
	var yn := maxf(3.5, float(nave_width) * 0.5)
	var yi := yn + aisle_width
	var yo := yi + aisle_width
	var yc := yo + 3.7
	var z_spring := vault_height - 12.0
	var z_eave := vault_height + 1.5
	var z_ridge := z_eave + 9.0

	_checker_floor(label + "_Floor", -hl, hl, -yc, yc, 1.5, m.marble_w, m.marble_b, group)

	for px: float in [-hl, 0.0, hl]:
		for side: float in [-1.0, 1.0]:
			var py := side * yn
			Geo.gen_box("%s_Pl_%d_%d" % [label, int(px), int(side)], [px, py, 0.28], [1.7, 1.7, 0.56], m.trim, 0.0, group)
			Geo.gen_cylinder("%s_Pier_%d_%d" % [label, int(px), int(side)], [px, py, 4.15], 0.625, 6.8, m.stone, 12, group)
			Geo.gen_cylinder("%s_Cap_%d_%d" % [label, int(px), int(side)], [px, py, 7.9], 0.78, 0.85, m.trim, 10, group)
			Geo.gen_box("%s_Ab_%d_%d" % [label, int(px), int(side)], [px, py, 8.45], [1.65, 1.65, 0.26], m.trim, 0.0, group)
			Geo.gen_cylinder("%s_Sh_%d_%d" % [label, int(px), int(side)], [px, py - side * 0.52, (8.6 + z_spring) * 0.5], 0.16, z_spring - 8.6, m.trim, 8, group)
			Geo.gen_cylinder("%s_Sec_%d_%d" % [label, int(px), int(side)], [px, side * yi, 4.1], 0.50, 7.6, m.stone, 10, group)
			Geo.gen_box("%s_ChapDiv_%d_%d" % [label, int(px), int(side)], [px, side * (yo + 1.85), 5.1], [0.85, 3.7, 10.2], m.stone, 0.0, group)

	var single_len := bay_length * 0.5
	for bi in 2:
		var xc := -hl + (float(bi) + 0.5) * single_len
		for side: float in [-1.0, 1.0]:
			var py := side * yn
			_pointed_arch_beams("%s_Arc_%d_%d" % [label, bi, int(side)], Vector3(xc, py, 8.5), single_len * 0.42, 2.0, 0.34, 0.90, m.trim, group, 5, false)
			Geo.gen_box("%s_SpandArc_%d_%d" % [label, bi, int(side)], [xc, py, 10.85], [single_len, 0.92, 0.70], m.stone, 0.0, group)
			Geo.gen_box("%s_TribFloor_%d_%d" % [label, bi, int(side)], [xc, side * (yn + aisle_width * 0.5), 11.0], [single_len, aisle_width, 0.45], m.stone, 0.0, group)
			Geo.gen_box("%s_AisleCeil_%d_%d" % [label, bi, int(side)], [xc, side * (yi + (yc - yi) * 0.5), 9.65], [single_len, yc - yi, 0.35], m.stone, 0.0, group)
			# Sloped lead lean-to roof over outer aisle & chapels (yi -> yc, z = 11.4 -> 9.8)
			var ar_v := [[xc - single_len * 0.5, side * yi, 11.4], [xc + single_len * 0.5, side * yi, 11.4],
						 [xc + single_len * 0.5, side * (yc + 0.35), 9.8], [xc - single_len * 0.5, side * (yc + 0.35), 9.8]]
			Geo.gen_mesh("%s_AisleRoof_%d_%d" % [label, bi, int(side)], ar_v, [[0, 1, 2, 3]], m.lead, group, 0)
			Geo.gen_box("%s_ChapSill_%d_%d" % [label, bi, int(side)], [xc, side * yc, 1.3], [single_len - 0.8, 0.85, 2.6], m.stone, 0.0, group)
			Geo.gen_box("%s_ChapJambL_%d_%d" % [label, bi, int(side)], [xc - 2.25, side * yc, 5.8], [0.95, 0.85, 6.4], m.stone, 0.0, group)
			Geo.gen_box("%s_ChapJambR_%d_%d" % [label, bi, int(side)], [xc + 2.25, side * yc, 5.8], [0.95, 0.85, 6.4], m.stone, 0.0, group)
			Geo.gen_box("%s_ChapTop_%d_%d" % [label, bi, int(side)], [xc, side * yc, 9.7], [single_len - 0.8, 0.85, 1.8], m.stone, 0.0, group)
			Geo.gen_box("%s_ChapMull_%d_%d" % [label, bi, int(side)], [xc, side * yc, 5.6], [0.22, 0.36, 6.0], m.trim, 0.0, group)
			_pointed_arch_beams("%s_ChapArc_%d_%d" % [label, bi, int(side)], Vector3(xc, side * yc, 6.8), 1.85, 2.0, 0.24, 0.55, m.trim, group, 5, false)
			Geo.gen_box("%s_ChapGlass_%d_%d" % [label, bi, int(side)], [xc, side * yc, 5.7], [3.6, 0.08, 6.2], m.glass, 0.0, group)
			# Tribune Gallery (inner arcade facing nave + 2F outer wall window + sloped lead roof)
			Geo.gen_box("%s_TribRail_%d_%d" % [label, bi, int(side)], [xc, py, 11.75], [single_len - 1.0, 0.35, 0.95], m.trim, 0.0, group)
			for k in 2:
				Geo.gen_cylinder("%s_TCol_%d_%d_%d" % [label, bi, int(side), k], [xc - 0.78 + float(k) * 1.56, py, 14.0], 0.11, 3.6, m.trim, 6, group)
			for k in 3:
				_pointed_arch_beams("%s_TSub_%d_%d_%d" % [label, bi, int(side), k], Vector3(xc - 1.56 + float(k) * 1.56, py, 15.8), 0.74, 1.05, 0.20, 0.32, m.trim, group, 4, false)
			_pointed_arch_beams("%s_TArc_%d_%d" % [label, bi, int(side)], Vector3(xc, py, 16.0), single_len * 0.41, 2.5, 0.28, 0.85, m.trim, group, 5, false)
			Geo.gen_box("%s_TribTop_%d_%d" % [label, bi, int(side)], [xc, py, 19.15], [single_len, 0.95, 1.75], m.stone, 0.0, group)
			# 2F Outer Tribune wall & lancet stained-glass window at yi
			Geo.gen_box("%s_TribOutSill_%d_%d" % [label, bi, int(side)], [xc, side * yi, 12.1], [single_len - 0.6, 0.80, 2.0], m.stone, 0.0, group)
			Geo.gen_box("%s_TribOutJL_%d_%d" % [label, bi, int(side)], [xc - 2.30, side * yi, 15.6], [1.0, 0.80, 5.4], m.stone, 0.0, group)
			Geo.gen_box("%s_TribOutJR_%d_%d" % [label, bi, int(side)], [xc + 2.30, side * yi, 15.6], [1.0, 0.80, 5.4], m.stone, 0.0, group)
			Geo.gen_box("%s_TribOutTop_%d_%d" % [label, bi, int(side)], [xc, side * yi, 18.4], [single_len - 0.6, 0.80, 2.2], m.stone, 0.0, group)
			Geo.gen_box("%s_TribOutMull_%d_%d" % [label, bi, int(side)], [xc, side * yi, 15.1], [0.20, 0.32, 4.4], m.trim, 0.0, group)
			_pointed_arch_beams("%s_TribOutArc_%d_%d" % [label, bi, int(side)], Vector3(xc, side * yi, 16.0), 1.80, 1.8, 0.22, 0.50, m.trim, group, 5, false)
			Geo.gen_box("%s_TribOutGlass_%d_%d" % [label, bi, int(side)], [xc, side * yi, 15.2], [3.6, 0.07, 4.5], m.glass, 0.0, group)
			Geo.gen_box("%s_TribCeil_%d_%d" % [label, bi, int(side)], [xc, side * (yn + aisle_width * 0.5), 18.75], [single_len, aisle_width, 0.35], m.stone, 0.0, group)
			var tr_v := [[xc - single_len * 0.5, side * yn, 20.3], [xc + single_len * 0.5, side * yn, 20.3],
						 [xc + single_len * 0.5, side * (yi + 0.35), 18.9], [xc - single_len * 0.5, side * (yi + 0.35), 18.9]]
			Geo.gen_mesh("%s_TribRoof_%d_%d" % [label, bi, int(side)], tr_v, [[0, 1, 2, 3]], m.lead, group, 0)
			# Clerestory + twin lancets + upper spandrel wall sealing up to roof eave
			Geo.gen_box("%s_ClerSill_%d_%d" % [label, bi, int(side)], [xc, py, 20.1], [single_len, 1.10, 0.35], m.trim, 0.0, group)
			Geo.gen_box("%s_ClerP_%d_%d" % [label, bi, int(side)], [xc - single_len * 0.44, py, 27.0], [0.95, 0.95, 14.0], m.stone, 0.0, group)
			Geo.gen_box("%s_ClerPR_%d_%d" % [label, bi, int(side)], [xc + single_len * 0.44, py, 27.0], [0.95, 0.95, 14.0], m.stone, 0.0, group)
			Geo.gen_box("%s_ClerSpandrel_%d_%d" % [label, bi, int(side)], [xc, py, 32.3], [single_len, 0.95, 4.4], m.stone, 0.0, group)
			Geo.gen_box("%s_ClerMull_%d_%d" % [label, bi, int(side)], [xc, py, 24.4], [0.22, 0.38, 8.2], m.trim, 0.0, group)
			for s_l: float in [-1.0, 1.0]:
				_pointed_arch_beams("%s_ClerSub_%d_%d_%d" % [label, bi, int(side), int(s_l)], Vector3(xc + s_l * 1.15, py, 26.8), 1.05, 1.75, 0.18, 0.34, m.trim, group, 4, false)
			Geo.gen_box("%s_ClerGlass_%d_%d" % [label, bi, int(side)], [xc, py, 25.8], [single_len - 1.4, 0.06, 10.6], m.glass, 0.0, group)
			_pointed_arch_beams("%s_ClerArc_%d_%d" % [label, bi, int(side)], Vector3(xc, py, 28.0), single_len * 0.42, 4.0, 0.28, 0.90, m.trim, group, 5, false)
			Geo.gen_box("%s_Eave_%d_%d" % [label, bi, int(side)], [xc, py, z_eave - 0.15], [single_len, 1.35, 0.45], m.trim, 0.0, group)

	# Curved Sexpartite Ribbed Vault Webbing + Ribs + Keystone
	for px: float in [-hl, 0.0, hl]:
		_pointed_arch_beams("%s_Trans_%d" % [label, int(px)], Vector3(px, 0.0, z_spring), yn, vault_height - z_spring, 0.42 if px != 0.0 else 0.30, 0.38, m.trim, group, 7, true)
	for s: float in [-1.0, 1.0]:
		Geo.gen_beam("%s_DiagA_%d" % [label, int(s)], [-hl, -s * yn, z_spring], [0.0, 0.0, vault_height], 0.30, 0.38, m.trim, group, 0.0)
		Geo.gen_beam("%s_DiagB_%d" % [label, int(s)], [hl, s * yn, z_spring], [0.0, 0.0, vault_height], 0.30, 0.38, m.trim, group, 0.0)
	Geo.gen_cylinder(label + "_Keystone", [0.0, 0.0, vault_height - 0.15], 0.56, 0.42, m.trim, 10, group)

	# Curved vault stone ceiling grid (7x7 smooth pointed arch cross-section)
	var v_verts: Array = []
	var v_faces: Array = []
	var res := 6
	for ix in range(res + 1):
		var u := lerpf(-hl, hl, float(ix) / float(res))
		for iy in range(res + 1):
			var vn := lerpf(-1.0, 1.0, float(iy) / float(res))
			var y := vn * yn
			var arch_z := z_spring + (vault_height - z_spring) * pow(maxf(0.0, cos(vn * PI * 0.5)), 0.58)
			v_verts.append([u, y, arch_z + 0.18])
	for ix in res:
		for iy in res:
			var a := ix * (res + 1) + iy
			var b := a + 1
			var c := (ix + 1) * (res + 1) + iy + 1
			var d := (ix + 1) * (res + 1) + iy
			v_faces.append([a, b, c, d])
	Geo.gen_mesh(label + "_VaultShell", v_verts, v_faces, m.stone, group, 0)

	# Steep 55-deg Blue-Grey Lead Pitched Roof + Ridge Cresting
	for s: float in [-1.0, 1.0]:
		var rv := [[-hl, s * (yn + 0.7), z_eave], [hl, s * (yn + 0.7), z_eave], [hl, 0.0, z_ridge], [-hl, 0.0, z_ridge]]
		Geo.gen_mesh("%s_LeadRoof_%d" % [label, int(s)], rv, [[0, 1, 2, 3]], m.lead, group, 0)
	Geo.gen_box(label + "_Ridge", [0.0, 0.0, z_ridge + 0.22], [bay_length, 0.30, 0.45], m.lead, 0.0, group)

	if include_pews:
		for r in 6:
			var px := -hl + 1.0 + float(r) * (bay_length / 6.0)
			for side: float in [-1.0, 1.0]:
				Geo.gen_box("%s_Pew_%d_%d" % [label, r, int(side)], [px, side * 3.85, 0.45], [0.48, 4.0, 0.08], m.oak, 0.0, group)
				Geo.gen_box("%s_PewB_%d_%d" % [label, r, int(side)], [px - 0.20, side * 3.85, 0.72], [0.08, 4.0, 0.52], m.oak, 0.0, group)
	return group


# ---------------------------------------------------------------------------
# 7. Crossing & Full Transept Arms (Piers, 33m Vaults, Clerestory Walls, Lead Roof & High Altar)
# ---------------------------------------------------------------------------
static func gen_cathedral_crossing_bay(label: String, _mats: Dictionary, width: float = 14.0, length: float = 13.0, vault_height: float = 33.0, include_altar: bool = true, parent = null):
	var m := _nd_mats()
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var hx := width * 0.5
	var hy := length * 0.5
	var z_sp := vault_height - 11.0
	var z_eave := vault_height + 1.5
	var z_ridge := z_eave + 9.0

	_checker_floor(label + "_Floor", -hx, hx, -23.6, 23.6, 1.5, m.marble_w, m.marble_b, group)

	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var px := sx * hx
			var py := sy * hy
			Geo.gen_box("%s_Pl_%d_%d" % [label, int(sx), int(sy)], [px, py, 0.45], [2.7, 2.7, 0.90], m.dark, 0.0, group)
			Geo.gen_cylinder("%s_Core_%d_%d" % [label, int(sx), int(sy)], [px, py, 11.5], 0.92, 21.2, m.stone, 12, group)
			for k in 4:
				var a := float(k) * PI * 0.5
				Geo.gen_cylinder("%s_Sh_%d_%d_%d" % [label, int(sx), int(sy), k], [px + cos(a) * 0.90, py + sin(a) * 0.90, 11.5], 0.24, 21.0, m.trim, 8, group)
			Geo.gen_box("%s_Cap_%d_%d" % [label, int(sx), int(sy)], [px, py, z_sp], [2.55, 2.55, 0.55], m.trim, 0.0, group)
			Geo.gen_box("%s_Upper_%d_%d" % [label, int(sx), int(sy)], [px, py, (z_sp + z_eave) * 0.5], [1.85, 1.85, z_eave - z_sp], m.stone, 0.0, group)

	for sy: float in [-1.0, 1.0]:
		_pointed_arch_beams("%s_ArcNS_%d" % [label, int(sy)], Vector3(0.0, sy * hy, z_sp), hx - 0.6, vault_height - z_sp, 0.65, 1.25, m.trim, group, 7, false)
	for sx: float in [-1.0, 1.0]:
		_pointed_arch_beams("%s_ArcEW_%d" % [label, int(sx)], Vector3(sx * hx, 0.0, z_sp), hy - 0.6, vault_height - z_sp, 0.65, 1.25, m.trim, group, 7, true)
	for s: float in [-1.0, 1.0]:
		Geo.gen_beam("%s_DiagA_%d" % [label, int(s)], [-hx, -s * hy, z_sp], [0.0, 0.0, vault_height], 0.36, 0.42, m.trim, group, 0.0)
		Geo.gen_beam("%s_DiagB_%d" % [label, int(s)], [hx, s * hy, z_sp], [0.0, 0.0, vault_height], 0.36, 0.42, m.trim, group, 0.0)
	Geo.gen_cylinder(label + "_Keystone", [0.0, 0.0, vault_height - 0.15], 0.72, 0.55, m.gold, 12, group)

	# Full North & South Transept Arm Clerestory Walls, Ribbed Vaults & Lower Enclosures
	for sign_y: float in [-1.0, 1.0]:
		for bi in 3:
			var y0 := sign_y * (6.5 + float(bi) * 5.7)
			var y1 := sign_y * (6.5 + float(bi + 1) * 5.7)
			var ym := 0.5 * (y0 + y1)
			_pointed_arch_beams("%s_TrV_%d_%d" % [label, int(sign_y), bi], Vector3(0.0, y1, z_sp), hx - 0.4, vault_height - z_sp, 0.34, 0.38, m.trim, group, 6, false)
			for sx: float in [-1.0, 1.0]:
				Geo.gen_box("%s_TrClP_%d_%d_%d" % [label, int(sign_y), bi, int(sx)], [sx * (hx - 0.2), y1, 27.0], [0.95, 1.1, 14.8], m.stone, 0.0, group)
				Geo.gen_box("%s_TrClG_%d_%d_%d" % [label, int(sign_y), bi, int(sx)], [sx * (hx - 0.2), ym, 25.0], [0.08, 4.4, 9.2], m.glass, 0.0, group)
				Geo.gen_box("%s_TrClSp_%d_%d_%d" % [label, int(sign_y), bi, int(sx)], [sx * (hx - 0.2), ym, 32.1], [0.95, 5.7, 4.6], m.stone, 0.0, group)
				if absf(ym) > 12.2:
					Geo.gen_box("%s_TrLow_%d_%d_%d" % [label, int(sign_y), bi, int(sx)], [sx * (hx - 0.2), ym, 10.0], [1.05, 5.7, 20.0], m.stone, 0.0, group)

	# Curved Transept & Crossing Vault Shells under Lead Roof
	var tv_verts: Array = []
	var tv_faces: Array = []
	var tres := 6
	for iy in range(13):
		var vy := lerpf(-23.6, 23.6, float(iy) / 12.0)
		for ix in range(tres + 1):
			var vn := lerpf(-1.0, 1.0, float(ix) / float(tres))
			var vx := vn * hx
			var vz := z_sp + (vault_height - z_sp) * pow(maxf(0.0, cos(vn * PI * 0.5)), 0.58)
			tv_verts.append([vx, vy, vz + 0.18])
	for iy in 12:
		for ix in tres:
			var a := iy * (tres + 1) + ix
			var b := a + 1
			var c := (iy + 1) * (tres + 1) + ix + 1
			var d := (iy + 1) * (tres + 1) + ix
			tv_faces.append([a, b, c, d])
	Geo.gen_mesh(label + "_VaultShell", tv_verts, tv_faces, m.stone, group, 0)

	# Steep 55-deg N-S Lead Pitched Roof over Transept
	for sx: float in [-1.0, 1.0]:
		var rv := [[sx * (hx + 0.2), -23.6, z_eave], [sx * (hx + 0.2), 23.6, z_eave], [0.0, 23.6, z_ridge], [0.0, -23.6, z_ridge]]
		Geo.gen_mesh("%s_TrRoof_%d" % [label, int(sx)], rv, [[0, 1, 2, 3]], m.lead, group, 0)
	Geo.gen_box(label + "_TrRidge", [0.0, 0.0, z_ridge + 0.22], [0.30, 47.2, 0.45], m.lead, 0.0, group)

	if include_altar:
		Geo.gen_box(label + "_Dais1", [0.0, 0.0, 0.075], [5.6, 4.8, 0.15], m.trim, 0.0, group)
		Geo.gen_box(label + "_Dais2", [0.0, 0.0, 0.225], [4.6, 3.8, 0.15], m.trim, 0.0, group)
		Geo.gen_box(label + "_Dais3", [0.0, 0.0, 0.375], [3.6, 2.8, 0.15], m.trim, 0.0, group)
		Geo.gen_box(label + "_Altar", [0.0, 0.0, 0.45 + 0.575], [1.85, 1.00, 1.15], m.bronze, 0.0, group)
		Geo.gen_box(label + "_AltarCrossV", [0.0, 0.0, 2.00], [0.06, 0.06, 0.80], m.gold, 0.0, group)
		Geo.gen_box(label + "_AltarCrossH", [0.0, 0.0, 2.18], [0.46, 0.06, 0.06], m.gold, 0.0, group)
		for cx: float in [-1.45, 0.0, 1.45]:
			for cy: float in [-0.95, 0.95]:
				Geo.gen_cylinder("%s_Cnd_%d_%d" % [label, int(cx * 10), int(cy * 10)], [cx, cy, 1.05], 0.04, 1.2, m.gold, 8, group)
	return group


# ---------------------------------------------------------------------------
# 8. Transept Rayonnant Rose Facade (Upright 13.1 m Rose Window + Gable)
# ---------------------------------------------------------------------------
static func gen_cathedral_transept_facade(label: String, _mats: Dictionary, width: float = 14.5, height: float = 34.0, rose_radius: float = 6.55, gable_height: float = 11.0, parent = null):
	var m := _nd_mats()
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var hw := width * 0.5

	for sx: float in [-1.0, 1.0]:
		Geo.gen_box("%s_Turret_%d" % [label, int(sx)], [sx * hw, 0.0, height * 0.5], [2.4, 2.6, height], m.stone, 0.0, group)
		_pinnacle("%s_Pin_%d" % [label, int(sx)], sx * hw, 0.0, height, 1.2, 13.5, m.stone, m.trim, group)

	Geo.gen_box(label + "_PortalL", [-4.8, 0.0, 7.0], [2.8, 1.4, 14.0], m.stone, 0.0, group)
	Geo.gen_box(label + "_PortalR", [4.8, 0.0, 7.0], [2.8, 1.4, 14.0], m.stone, 0.0, group)
	Geo.gen_box(label + "_PortalJambL", [-2.95, 0.0, 7.0], [1.3, 1.4, 14.0], m.stone, 0.0, group)
	Geo.gen_box(label + "_PortalJambR", [2.95, 0.0, 7.0], [1.3, 1.4, 14.0], m.stone, 0.0, group)
	Geo.gen_box(label + "_PortalBack", [0.0, 0.38, 7.2], [12.4, 0.65, 14.4], m.stone, 0.0, group)
	Geo.gen_box(label + "_PortalSpandrel", [0.0, 0.0, 12.3], [7.2, 1.35, 4.2], m.stone, 0.0, group)
	Geo.gen_box(label + "_PortalTymp", [0.0, 0.05, 9.0], [6.0, 0.65, 5.6], m.dark, 0.0, group)
	Geo.gen_box(label + "_PortalLintel", [0.0, -0.05, 6.15], [5.2, 0.95, 0.55], m.trim, 0.0, group)
	Geo.gen_box(label + "_Door", [0.0, -0.02, 3.0], [4.8, 0.45, 6.0], m.oak, 0.0, group)
	Geo.gen_box(label + "_Trumeau", [0.0, -0.18, 3.0], [0.46, 0.55, 6.0], m.trim, 0.0, group)
	_pointed_arch_beams(label + "_PortalArc", Vector3(0.0, -0.35, 6.2), 3.6, 6.8, 0.55, 1.2, m.trim, group, 6, false)
	var pg_v := [[-4.2, -0.55, 10.0], [4.2, -0.55, 10.0], [0.0, -0.55, 14.2],
				 [-4.2, -0.15, 10.0], [4.2, -0.15, 10.0], [0.0, -0.15, 14.2]]
	Geo.gen_mesh(label + "_PortalGable", pg_v, [[0, 1, 2], [5, 4, 3]], m.trim, group, 0)

	Geo.gen_box(label + "_TrifBot", [0.0, 0.0, 14.4], [width - 1.5, 1.5, 0.45], m.trim, 0.0, group)
	Geo.gen_box(label + "_TrifTop", [0.0, 0.0, 19.6], [width - 1.5, 1.5, 0.45], m.trim, 0.0, group)
	Geo.gen_box(label + "_TrifSpandrel", [0.0, 0.0, 19.1], [width - 1.8, 0.95, 1.1], m.stone, 0.0, group)
	Geo.gen_box(label + "_TrifGlass", [0.0, 0.0, 17.0], [width - 2.2, 0.08, 4.8], m.glass, 0.0, group)
	for i in 9:
		Geo.gen_cylinder("%s_TC%d" % [label, i], [-5.6 + float(i) * 1.4, 0.0, 17.0], 0.12, 4.8, m.trim, 6, group)
		if i < 8:
			_pointed_arch_beams("%s_TA%d" % [label, i], Vector3(-4.9 + float(i) * 1.4, -0.12, 18.0), 0.65, 1.1, 0.18, 0.36, m.trim, group, 4, false)

	# Upright 13.1 m Rayonnant Rose Window + Circular Spandrel (FIXED upright orientation!)
	var rz := 26.5
	var rr := clampf(float(rose_radius), 2.5, 7.2)
	_upright_rose_spandrel(label + "_RoseSpandrel", 0.0, 0.0, rz, hw - 0.8, 19.6, height, rr, 1.2, m.stone, group, 24)
	_upright_rose_disc(label + "_RoseGlass", 0.0, 0.0, rz, rr - 0.08, m.rose_blue, m.rose_ruby, group, 24)
	for r_ring: float in [0.95, 2.75, 4.65, rr]:
		var segs := 24
		for i in segs:
			var a0 := TAU * float(i) / float(segs)
			var a1 := TAU * float(i + 1) / float(segs)
			Geo.gen_beam("%s_RR_%d_%d" % [label, int(r_ring * 10), i],
				[r_ring * cos(a0), 0.0, rz + r_ring * sin(a0)],
				[r_ring * cos(a1), 0.0, rz + r_ring * sin(a1)], 0.18, 0.34, m.trim, group, 0.0)
	for i in 24:
		var a := TAU * float(i) / 24.0
		var r0 := 0.95 if (i % 2 == 0) else 2.75
		Geo.gen_beam("%s_Sp_%d" % [label, i],
			[r0 * cos(a), 0.0, rz + r0 * sin(a)],
			[rr * cos(a), 0.0, rz + rr * sin(a)], 0.11, 0.24, m.trim, group, 0.0)

	Geo.gen_box(label + "_GableCornice", [0.0, 0.0, height], [width - 0.8, 1.5, 0.60], m.trim, 0.0, group)
	var gv := [[-hw + 0.5, -0.45, height], [hw - 0.5, -0.45, height], [0.0, -0.45, height + gable_height],
			   [-hw + 0.5, 0.45, height], [hw - 0.5, 0.45, height], [0.0, 0.45, height + gable_height]]
	Geo.gen_mesh(label + "_GableWall", gv, [[0, 1, 2], [5, 4, 3], [0, 3, 5, 2], [1, 2, 5, 4]], m.stone, group, 0)
	Geo.gen_beam(label + "_GableL", [-hw + 0.4, -0.55, height], [0.0, -0.55, height + gable_height + 0.2], 0.36, 0.36, m.trim, group, 0.0)
	Geo.gen_beam(label + "_GableR", [hw - 0.4, -0.55, height], [0.0, -0.55, height + gable_height + 0.2], 0.36, 0.36, m.trim, group, 0.0)
	_pinnacle(label + "_GableFinial", 0.0, 0.0, height + gable_height, 0.32, 2.4, m.trim, m.trim, group)
	return group


# ---------------------------------------------------------------------------
# 9. Viollet-le-Duc 96 m Crossing Spire (Flèche)
# ---------------------------------------------------------------------------
static func gen_cathedral_crossing_spire(label: String, _mats: Dictionary, base_width: float = 7.6, spire_height: float = 54.0, stage_count: int = 2, include_apostles: bool = true, parent = null):
	var m := _nd_mats()
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var h := maxf(24.0, float(spire_height))

	Geo.gen_box(label + "_Base", [0.0, 0.0, 2.5], [base_width, base_width, 5.0], m.lead, 0.0, group)
	Geo.gen_cylinder(label + "_OctBase", [0.0, 0.0, 5.5], base_width * 0.56, 2.0, m.lead, 8, group)

	if include_apostles:
		for k in 4:
			var ang := PI * 0.25 + float(k) * PI * 0.5
			var dx := cos(ang)
			var dy := sin(ang)
			Geo.gen_beam("%s_DiagRidge_%d" % [label, k], [dx * 5.8, dy * 5.8, 0.2], [dx * 3.2, dy * 3.2, 6.8], 0.65, 0.65, m.lead, group, 0.0)
			for s in 4:
				var dist := 5.4 - float(s) * 0.72
				var zb := 0.8 + float(s) * 1.45
				_statue("%s_Ap_%d_%d" % [label, k, s], dx * dist, dy * dist, zb, 2.8, m.patina, group, false)

	var n_st := clampi(int(stage_count), 1, 3)
	var z_curr := 6.0
	for st_i in n_st:
		var st_h := 8.0 if st_i == 0 else 7.5
		var r_st := 3.65 - float(st_i) * 0.90
		Geo.gen_cylinder("%s_StBase_%d" % [label, st_i], [0.0, 0.0, z_curr + 0.35], r_st * 1.08, 0.7, m.lead, 8, group)
		Geo.gen_cylinder("%s_StCore_%d" % [label, st_i], [0.0, 0.0, z_curr + st_h * 0.5], r_st * 0.42, st_h, m.lead, 8, group)
		for i in 8:
			var a := PI / 8.0 + TAU * float(i) / 8.0
			Geo.gen_cylinder("%s_StCol_%d_%d" % [label, st_i, i], [r_st * cos(a), r_st * sin(a), z_curr + st_h * 0.5], 0.24, st_h, m.lead, 6, group)
			_pinnacle("%s_StPin_%d_%d" % [label, st_i, i], r_st * 1.06 * cos(a), r_st * 1.06 * sin(a), z_curr + st_h - 0.2, 0.30, 3.0, m.lead, m.lead, group)
		z_curr += st_h

	var needle_h := maxf(10.0, h - 5.0 - z_curr)
	var segs := 8
	for i in segs:
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var r := maxf(0.14, 2.35 * (1.0 - t0 * 0.92))
		Geo.gen_cylinder("%s_Needle_%d" % [label, i], [0.0, 0.0, z_curr + (t0 + t1) * 0.5 * needle_h], r, needle_h / float(segs), m.lead, 8, group)

	var z_top := h - 5.0
	Geo.gen_cylinder(label + "_Crown", [0.0, 0.0, z_top + 0.4], 0.46, 0.85, m.gold, 10, group)
	Geo.gen_cylinder(label + "_CrossV", [0.0, 0.0, z_top + 2.5], 0.08, 4.0, m.gold, 8, group)
	Geo.gen_box(label + "_CrossH", [0.0, 0.0, z_top + 2.8], [2.3, 0.14, 0.14], m.gold, 0.0, group)
	Geo.gen_box(label + "_Rooster", [0.0, 0.0, h - 0.25], [0.75, 0.16, 0.55], m.gold, 0.0, group)
	return group


# ---------------------------------------------------------------------------
# 10. Semicircular Apse / Chevet
# ---------------------------------------------------------------------------
static func gen_cathedral_apse_chevet(label: String, _mats: Dictionary, inner_radius: float = 6.5, outer_radius: float = 23.0, vault_height: float = 33.0, segments: int = 5, include_golden_cross: bool = true, parent = null):
	var m := _nd_mats()
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var n := clampi(int(segments), 4, 8)
	var r1 := maxf(4.0, float(inner_radius))
	var r2 := r1 + (outer_radius - r1) * 0.36
	var r3 := r1 + (outer_radius - r1) * 0.72
	var r4 := outer_radius
	var z_eave := vault_height + 1.5
	var z_ridge := z_eave + 9.0

	_checker_floor(label + "_Floor", 0.0, r4, -r4, r4, 1.5, m.marble_w, m.marble_b, group, r4 - 0.5)

	for i in range(n + 1):
		var a := -PI * 0.5 + PI * float(i) / float(n)
		var ca := cos(a)
		var sa := sin(a)
		Geo.gen_cylinder("%s_P1_%d" % [label, i], [r1 * ca, r1 * sa, 16.5], 0.62, vault_height, m.stone, 10, group)
		Geo.gen_cylinder("%s_P2_%d" % [label, i], [r2 * ca, r2 * sa, 5.25], 0.50, 10.5, m.stone, 10, group)
		Geo.gen_cylinder("%s_P3_%d" % [label, i], [r3 * ca, r3 * sa, 5.25], 0.52, 10.5, m.stone, 10, group)
		Geo.gen_beam("%s_UmbRib_%d" % [label, i], [r1 * ca, r1 * sa, vault_height - 11.0], [0.0, 0.0, vault_height], 0.32, 0.36, m.trim, group, 0.0)

	# Curved radial umbrella vault shell over apse
	var av_verts: Array = [[0.0, 0.0, vault_height + 0.15]]
	var av_faces: Array = []
	for i in range(n + 1):
		var a := -PI * 0.5 + PI * float(i) / float(n)
		var ca := cos(a)
		var sa := sin(a)
		av_verts.append([r1 * ca * 0.5, r1 * sa * 0.5, vault_height - 2.2])
		av_verts.append([r1 * ca, r1 * sa, vault_height - 10.8])
	for i in n:
		var m0 := 1 + i * 2
		var b0 := m0 + 1
		var m1 := 1 + (i + 1) * 2
		var b1 := m1 + 1
		av_faces.append([0, m0, m1])
		av_faces.append([m0, b0, b1, m1])
	Geo.gen_mesh(label + "_VaultShell", av_verts, av_faces, m.stone, group, 0)

	for i in n:
		var a0 := -PI * 0.5 + PI * float(i) / float(n)
		var a1 := -PI * 0.5 + PI * float(i + 1) / float(n)
		var am := 0.5 * (a0 + a1)
		var p0 := Vector2(r1 * cos(a0), r1 * sin(a0))
		var p1 := Vector2(r1 * cos(a1), r1 * sin(a1))
		var pm := (p0 + p1) * 0.5
		var chord := p0.distance_to(p1)
		var g_box = Geo.gen_box("%s_ClerG_%d" % [label, i], [pm.x, pm.y, 26.0], [0.12, chord * 0.78, 10.5], m.glass, 0.0, group)
		g_box.rotation_euler[2] = am
		var sp_box = Geo.gen_box("%s_ClerSp_%d" % [label, i], [pm.x, pm.y, 32.3], [0.95, chord * 1.06, 4.4], m.stone, 0.0, group)
		sp_box.rotation_euler[2] = am
		Geo.gen_beam("%s_Eave_%d" % [label, i], [p0.x, p0.y, z_eave], [p1.x, p1.y, z_eave], 0.95, 0.85, m.trim, group, 0.0)
		# Solid lower apse wall (0->20m) & ambulatory/chapel perimeter enclosure walls
		var p_in_m := (p0 + p1) * 0.5
		var w_in = Geo.gen_box("%s_ApseLow_%d" % [label, i], [p_in_m.x, p_in_m.y, 10.0], [0.85, chord * 1.04, 20.0], m.stone, 0.0, group)
		w_in.rotation_euler[2] = am
		var q0 := Vector2(r3 * cos(a0), r3 * sin(a0))
		var q1 := Vector2(r3 * cos(a1), r3 * sin(a1))
		var qm := (q0 + q1) * 0.5
		var w_amb = Geo.gen_box("%s_AmbWall_%d" % [label, i], [qm.x, qm.y, 5.25], [1.1, q0.distance_to(q1) * 1.06, 10.5], m.stone, 0.0, group)
		w_amb.rotation_euler[2] = am
		var t0 := Vector2(r2 * cos(a0), r2 * sin(a0))
		var t1 := Vector2(r2 * cos(a1), r2 * sin(a1))
		var tm := (t0 + t1) * 0.5
		var w_trib = Geo.gen_box("%s_TribWall_%d" % [label, i], [tm.x, tm.y, 14.8], [0.95, t0.distance_to(t1) * 1.06, 9.6], m.stone, 0.0, group)
		w_trib.rotation_euler[2] = am
		var rv := [[p0.x * 1.08, p0.y * 1.08, z_eave], [p1.x * 1.08, p1.y * 1.08, z_eave], [0.0, 0.0, z_ridge]]
		Geo.gen_mesh("%s_LeadSeg_%d" % [label, i], rv, [[0, 1, 2]], m.lead, group, 0)
		# Sloped lead roofs over both Inner Gallery (r1->r2) and Outer Ambulatory (r2->r3)
		var gr_v := [[p0.x, p0.y, 20.3], [p1.x, p1.y, 20.3], [t1.x, t1.y, 18.8], [t0.x, t0.y, 18.8]]
		Geo.gen_mesh("%s_GalRoof_%d" % [label, i], gr_v, [[0, 1, 2, 3]], m.lead, group, 0)
		var ar_v := [[t0.x, t0.y, 11.4], [t1.x, t1.y, 11.4], [q1.x, q1.y, 9.8], [q0.x, q0.y, 9.8]]
		Geo.gen_mesh("%s_AmbOutRoof_%d" % [label, i], ar_v, [[0, 1, 2, 3]], m.lead, group, 0)
		var cx := (r3 + r4) * 0.5 * cos(am)
		var cy := (r3 + r4) * 0.5 * sin(am)
		var chap_r := maxf(2.2, (r4 - r3) * 0.58)
		Geo.gen_cylinder("%s_Chap_%d" % [label, i], [cx, cy, 5.2], chap_r, 10.4, m.stone, 6, group)
		Geo.gen_cylinder("%s_ChapG_%d" % [label, i], [cx + cos(am) * chap_r * 0.85, cy + sin(am) * chap_r * 0.85, 5.8], chap_r * 0.35, 5.8, m.glass, 6, group)
		Geo.gen_lathe("%s_ChapRoof_%d" % [label, i], [[chap_r * 1.08, 10.4], [0.0, 13.8]], 6, m.lead, group, [cx, cy, 0.0])

	Geo.gen_cylinder(label + "_ApseKeystone", [0.0, 0.0, vault_height - 0.15], 0.62, 0.45, m.trim, 10, group)
	if include_golden_cross:
		Geo.gen_box(label + "_PietaBase", [3.6, 0.0, 0.9], [2.4, 3.2, 1.8], m.trim, 0.0, group)
		Geo.gen_box(label + "_GoldCrossV", [4.2, 0.0, 4.6], [0.16, 0.16, 5.6], m.gold, 0.0, group)
		Geo.gen_box(label + "_GoldCrossH", [4.2, 0.0, 6.0], [0.16, 2.6, 0.16], m.gold, 0.0, group)
	return group


# ---------------------------------------------------------------------------
# 11. Gothic Flying Buttress
# ---------------------------------------------------------------------------
static func gen_cathedral_flying_buttress(label: String, _mats: Dictionary, span: float = 15.0, pier_height: float = 28.0, spring_height: float = 21.5, target_height: float = 31.8, double_tier: bool = true, pinnacle_height: float = 8.5, parent = null):
	var m := _nd_mats()
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var sp := maxf(4.0, float(span))

	Geo.gen_box(label + "_OuterLower", [sp, 0.0, pier_height * 0.28], [3.2, 1.85, pier_height * 0.56], m.stone, 0.0, group)
	Geo.gen_box(label + "_OuterUpper", [sp - 0.25, 0.0, pier_height * 0.78], [2.5, 1.65, pier_height * 0.44], m.stone, 0.0, group)
	_pinnacle(label + "_OuterPin", sp - 0.25, 0.0, pier_height, 0.92, pinnacle_height, m.stone, m.trim, group)
	Geo.gen_beam(label + "_Gargoyle", [sp + 0.8, 0.0, pier_height - 1.2], [sp + 2.6, 0.0, pier_height - 1.4], 0.34, 0.36, m.dark, group, 0.0)

	var p0 := Vector3(sp - 1.0, 0.0, spring_height)
	var p1 := Vector3(sp * 0.48, 0.0, (spring_height + target_height) * 0.5 + 2.4)
	var p2 := Vector3(0.0, 0.0, target_height)
	var segs := 8
	for i in segs:
		var a := _qbez(p0, p1, p2, float(i) / float(segs))
		var b := _qbez(p0, p1, p2, float(i + 1) / float(segs))
		Geo.gen_beam("%s_FlyUp_%d" % [label, i], [a.x, a.y, a.z], [b.x, b.y, b.z], 0.82, 1.15, m.trim, group, 0.0)

	if double_tier:
		var mid_x := sp * 0.45
		Geo.gen_box(label + "_MidPier", [mid_x, 0.0, pier_height * 0.46], [1.65, 1.45, pier_height * 0.92], m.stone, 0.0, group)
		_pinnacle(label + "_MidPin", mid_x, 0.0, pier_height * 0.92, 0.62, pinnacle_height * 0.62, m.stone, m.trim, group)
		var q0 := Vector3(sp - 1.0, 0.0, spring_height - 6.8)
		var q1 := Vector3(sp * 0.48, 0.0, (spring_height + target_height) * 0.5 - 5.2)
		var q2 := Vector3(0.0, 0.0, target_height - 7.2)
		for i in segs:
			var a := _qbez(q0, q1, q2, float(i) / float(segs))
			var b := _qbez(q0, q1, q2, float(i + 1) / float(segs))
			Geo.gen_beam("%s_FlyLo_%d" % [label, i], [a.x, a.y, a.z], [b.x, b.y, b.z], 0.72, 0.95, m.stone, group, 0.0)
	return group


# ---------------------------------------------------------------------------
# 12. Interior West Grand Organ
# ---------------------------------------------------------------------------
static func gen_cathedral_grand_organ(label: String, _mats: Dictionary, width: float = 10.0, height: float = 13.5, depth: float = 4.2, tower_count: int = 5, parent = null):
	var m := _nd_mats()
	var group = Geo.gen_group(label, [0, 0, 0], 0, parent)
	var hw := width * 0.5

	Geo.gen_box(label + "_Loft", [0.0, 0.0, -0.45], [width + 2.4, depth, 0.90], m.trim, 0.0, group)
	_balustrade(label + "_LoftBal", -hw - 1.0, hw + 1.0, depth * 0.48, 0.0, 1.15, 0.25, m.trim, group, false)
	Geo.gen_box(label + "_CaseBase", [0.0, -depth * 0.25, 1.75], [width, 1.8, 3.5], m.oak, 0.0, group)
	var n_t := clampi(int(tower_count), 3, 7)
	for i in n_t:
		var frac := float(i) / float(maxi(1, n_t - 1)) * 2.0 - 1.0
		var tx := frac * (hw - 0.85)
		var th := height * (1.0 if absf(frac) < 0.15 else (0.90 if absf(frac) > 0.75 else 0.76))
		var tw := 1.75 if absf(frac) < 0.15 else 1.25
		Geo.gen_box("%s_Tw_%d" % [label, i], [tx, -depth * 0.22, 3.5 + (th - 3.5) * 0.5], [tw, 1.85, th - 3.5], m.oak, 0.0, group)
		Geo.gen_box("%s_TwCap_%d" % [label, i], [tx, -depth * 0.18, th + 0.15], [tw + 0.25, 2.05, 0.45], m.oak, 0.0, group)
		for p in 5:
			var px := tx - tw * 0.36 + (float(p) / 4.0) * (tw * 0.72)
			var ph := (th - 3.8) * 0.92
			Geo.gen_cylinder("%s_Pipe_%d_%d" % [label, i, p], [px, -depth * 0.22 + 1.02, 3.6 + ph * 0.5], 0.075, ph, m.pipes, 6, group)
	return group
