@tool
class_name F03ClockTowerShellComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F03 · 巨型塔钟重力擒纵齿轮室（S06-10，16x32x16m）方石塔筒与四面 6m 乳白玻璃大钟面复合构件：
## 1) 16x16x32m（x:0..16, z:0..16, y:-4..+28）1.0m 厚深灰石灰岩方石塔筒（壁柱、分层石腰线、拱形壁龛、底坑实心底板与顶部拱肋天花）
## 2) 西 E1(+4m)、东 E2(+8m)、北 E0(0m) 精准留出门洞并配熟铁过梁与石拱套，全带 StaticBody3D 碰撞体
## 3) 上段 +20..+26m 四面墙开设直径 6.0m 巨型圆形钟面窗洞（12 道放射铸铁窗棂 + 2 道同心圆环 + 乳白玻璃盘禁阴影 + 内外黄铜罗马刻度与时分针骨架）
## 4) 东侧/北侧内壁重锤竖井石砌导槽与底部钟摆扫掠深坑护壁

const F03Mats := preload("res://levels/liminal_64/batch_01/f03/F03Materials.gd")

@export_group("Tower Shell Envelope")
@export var tower_width: float = 16.0:
	set(v):
		tower_width = maxf(12.0, v)
		shape_changed()
@export var tower_depth: float = 16.0:
	set(v):
		tower_depth = maxf(12.0, v)
		shape_changed()
@export var base_y: float = -4.0:
	set(v):
		base_y = v
		shape_changed()
@export var top_y: float = 28.0:
	set(v):
		top_y = maxf(base_y + 16.0, v)
		shape_changed()
@export var wall_thickness: float = 1.0:
	set(v):
		wall_thickness = maxf(0.6, v)
		shape_changed()

@export_group("Clock Face Hands")
@export_range(0.0, 12.0, 0.25) var display_hour: float = 10.15:
	set(v):
		display_hour = v
		mesh_changed()
@export_range(0.0, 60.0, 1.0) var display_minute: float = 10.0:
	set(v):
		display_minute = v
		mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [tower_width, tower_depth, base_y, top_y, wall_thickness]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(tower_width, 0.0, 0.0)),
		to_plan(Vector3(tower_width, 0.0, tower_depth)),
		to_plan(Vector3(0.0, 0.0, tower_depth)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_stone := F03Mats.limestone_ashlar()
	var m_iron := F03Mats.wrought_iron()
	var m_steel := F03Mats.machined_steel()
	var m_brass := F03Mats.polished_brass()
	var m_glass := F03Mats.milk_glass_dial()
	var m_scale := F03Mats.porcelain_scale()
	var m_pine := F03Mats.aged_pine()

	var root := _make_group("F03ClockTowerShellRoot")
	_build_lower_tower_walls(root, m_stone, m_iron, m_brass, m_scale)
	_build_four_clock_faces(root, m_stone, m_iron, m_brass, m_glass)
	_build_pilasters_and_belt_courses(root, m_stone, m_iron)
	_build_pit_floor_and_pendulum_guard(root, m_stone, m_iron, m_steel, m_pine)
	_build_weight_chutes(root, m_stone, m_iron, m_steel, m_scale)
	_build_ribbed_vault_ceiling(root, m_stone, m_iron, m_brass)

# ── 1. Lower & Mid Tower Walls (y = -4 .. +20m) with exact port openings ──────

func _build_lower_tower_walls(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_scale: StandardMaterial3D
) -> void:
	var wg := Node3D.new()
	wg.name = "LowerTowerWalls"
	root.add_child(wg)

	var t := wall_thickness
	var w := tower_width
	var d := tower_depth
	var clock_base_y := 20.0

	# North wall (z = t * 0.5): opening at E0(0m) AP_Door(2.4x3.2) -> x: 6.8..9.2, y: 0.0..3.2
	_build_wall_x_with_opening(wg, "Wall_North_Lower", t * 0.5, t, w, base_y, clock_base_y, 6.8, 9.2, 0.0, 3.2, "N_E0", m_stone, m_iron, m_brass, m_scale)

	# South wall (z = d - t * 0.5): solid lower ashlar wall with recessed arched masonry niches on E0 & E1
	var low_h := clock_base_y - base_y
	_add_solid_box(wg, "Wall_South_Lower", Vector3(w * 0.5, base_y + low_h * 0.5, d - t * 0.5), Vector3(w, low_h, t), m_stone)
	for ny: float in [0.0, 8.0]:
		_add_mesh_box(wg, "SouthNicheArch_%d" % int(ny), Vector3(w * 0.5, ny + 3.2, d - t - 0.10), Vector3(4.4, 0.42, 0.22), Vector3.ZERO, m_iron)
		_add_mesh_box(wg, "SouthNichePierL_%d" % int(ny), Vector3(w * 0.5 - 2.2, ny + 1.6, d - t - 0.10), Vector3(0.36, 3.2, 0.22), Vector3.ZERO, m_stone)
		_add_mesh_box(wg, "SouthNichePierR_%d" % int(ny), Vector3(w * 0.5 + 2.2, ny + 1.6, d - t - 0.10), Vector3(0.36, 3.2, 0.22), Vector3.ZERO, m_stone)

	# West wall (x = t * 0.5): opening at E1(+4m) AP_Nave(12x8) -> z: 2.0..14.0, y: 4.0..11.6
	_build_wall_z_with_opening(wg, "Wall_West_Lower", t * 0.5, t, d, base_y, clock_base_y, 2.0, 14.0, 4.0, 11.6, "W_E1", m_stone, m_iron, m_brass, m_scale)

	# East wall (x = w - t * 0.5): opening at E2(+8m) AP_Gallery(6x4) -> z: 5.0..11.0, y: 8.0..11.6
	_build_wall_z_with_opening(wg, "Wall_East_Lower", w - t * 0.5, t, d, base_y, clock_base_y, 5.0, 11.0, 8.0, 11.6, "E_E2", m_stone, m_iron, m_brass, m_scale)

func _build_wall_x_with_opening(
	parent: Node3D,
	wname: String,
	zc: float,
	thick: float,
	span_x: float,
	y_bot: float,
	y_top: float,
	a0: float,
	a1: float,
	oy0: float,
	oy1: float,
	tag: String,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_scale: StandardMaterial3D
) -> void:
	var g := Node3D.new()
	g.name = wname
	parent.add_child(g)
	if oy0 > y_bot + 0.05:
		var bh := oy0 - y_bot
		_add_solid_box(g, "%s_Below" % wname, Vector3(span_x * 0.5, y_bot + bh * 0.5, zc), Vector3(span_x, bh, thick), m_stone)
	var oh := oy1 - oy0
	if a0 > 0.05:
		_add_solid_box(g, "%s_Left" % wname, Vector3(a0 * 0.5, oy0 + oh * 0.5, zc), Vector3(a0, oh, thick), m_stone)
	if span_x - a1 > 0.05:
		var rw := span_x - a1
		_add_solid_box(g, "%s_Right" % wname, Vector3(a1 + rw * 0.5, oy0 + oh * 0.5, zc), Vector3(rw, oh, thick), m_stone)
	if y_top > oy1 + 0.05:
		var th := y_top - oy1
		_add_solid_box(g, "%s_Above" % wname, Vector3(span_x * 0.5, oy1 + th * 0.5, zc), Vector3(span_x, th, thick), m_stone)
	# Riveted wrought-iron portal frame + lintel beam + brass plaque
	var ox := (a0 + a1) * 0.5
	var ow := a1 - a0
	_add_mesh_box(g, "PortalLintel_%s" % tag, Vector3(ox, oy1 + 0.22, zc), Vector3(ow + 0.70, 0.44, thick + 0.16), Vector3.ZERO, m_iron)
	_add_mesh_box(g, "PortalJambL_%s" % tag, Vector3(a0 - 0.14, oy0 + oh * 0.5, zc), Vector3(0.28, oh, thick + 0.12), Vector3.ZERO, m_iron)
	_add_mesh_box(g, "PortalJambR_%s" % tag, Vector3(a1 + 0.14, oy0 + oh * 0.5, zc), Vector3(0.28, oh, thick + 0.12), Vector3.ZERO, m_iron)
	_add_mesh_box(g, "PortalBrassTrim_%s" % tag, Vector3(ox, oy1 + 0.48, zc + thick * 0.5 + 0.05), Vector3(ow + 0.40, 0.10, 0.08), Vector3.ZERO, m_brass)
	_add_mesh_box(g, "PortalPlaque_%s" % tag, Vector3(ox, oy1 + 0.72, zc + thick * 0.5 + 0.05), Vector3(0.84, 0.26, 0.05), Vector3.ZERO, m_scale)

func _build_wall_z_with_opening(
	parent: Node3D,
	wname: String,
	xc: float,
	thick: float,
	span_z: float,
	y_bot: float,
	y_top: float,
	a0: float,
	a1: float,
	oy0: float,
	oy1: float,
	tag: String,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_scale: StandardMaterial3D
) -> void:
	var g := Node3D.new()
	g.name = wname
	parent.add_child(g)
	var z_min := thick
	var z_max := span_z - thick
	var inner_span := z_max - z_min
	if oy0 > y_bot + 0.05:
		var bh := oy0 - y_bot
		_add_solid_box(g, "%s_Below" % wname, Vector3(xc, y_bot + bh * 0.5, span_z * 0.5), Vector3(thick, bh, inner_span), m_stone)
	var oh := oy1 - oy0
	if a0 > z_min + 0.05:
		var lw := a0 - z_min
		_add_solid_box(g, "%s_North" % wname, Vector3(xc, oy0 + oh * 0.5, z_min + lw * 0.5), Vector3(thick, oh, lw), m_stone)
	if z_max - a1 > 0.05:
		var rw := z_max - a1
		_add_solid_box(g, "%s_South" % wname, Vector3(xc, oy0 + oh * 0.5, a1 + rw * 0.5), Vector3(thick, oh, rw), m_stone)
	if y_top > oy1 + 0.05:
		var th := y_top - oy1
		_add_solid_box(g, "%s_Above" % wname, Vector3(xc, oy1 + th * 0.5, span_z * 0.5), Vector3(thick, th, inner_span), m_stone)
	var oz := (a0 + a1) * 0.5
	var ow := a1 - a0
	var in_sign := 1.0 if xc < tower_width * 0.5 else -1.0
	_add_mesh_box(g, "PortalLintel_%s" % tag, Vector3(xc, oy1 + 0.24, oz), Vector3(thick + 0.16, 0.48, ow + 0.70), Vector3.ZERO, m_iron)
	_add_mesh_box(g, "PortalJambN_%s" % tag, Vector3(xc, oy0 + oh * 0.5, a0 - 0.14), Vector3(thick + 0.12, oh, 0.28), Vector3.ZERO, m_iron)
	_add_mesh_box(g, "PortalJambS_%s" % tag, Vector3(xc, oy0 + oh * 0.5, a1 + 0.14), Vector3(thick + 0.12, oh, 0.28), Vector3.ZERO, m_iron)
	_add_mesh_box(g, "PortalBrassTrim_%s" % tag, Vector3(xc + in_sign * (thick * 0.5 + 0.05), oy1 + 0.52, oz), Vector3(0.08, 0.10, ow + 0.40), Vector3.ZERO, m_brass)
	_add_mesh_box(g, "PortalPlaque_%s" % tag, Vector3(xc + in_sign * (thick * 0.5 + 0.05), oy1 + 0.78, oz), Vector3(0.05, 0.26, 0.84), Vector3.ZERO, m_scale)

# ── 2. Upper Clock-Face Chamber (+20..+28m): 4 Giant 6.0m Milk-Glass Dials ────

func _build_four_clock_faces(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_glass: StandardMaterial3D
) -> void:
	var cf_root := Node3D.new()
	cf_root.name = "ClockFaceChamber_4Sides"
	root.add_child(cf_root)

	var t := wall_thickness
	var half_w := tower_width * 0.5
	var half_d := tower_depth * 0.5
	var dial_cy := 23.0

	# Four faces rotated so local +Z points outward, local +X runs horizontally along wall, local +Y is up
	var faces := [
		{"tag": "North", "pos": Vector3(half_w, dial_cy, t * 0.5), "rot_y": PI, "span": tower_width},
		{"tag": "South", "pos": Vector3(half_w, dial_cy, tower_depth - t * 0.5), "rot_y": 0.0, "span": tower_width},
		{"tag": "East", "pos": Vector3(tower_width - t * 0.5, dial_cy, half_d), "rot_y": PI * 0.5, "span": tower_depth},
		{"tag": "West", "pos": Vector3(t * 0.5, dial_cy, half_d), "rot_y": -PI * 0.5, "span": tower_depth},
	]

	for f in faces:
		var tag: String = f["tag"]
		var span: float = f["span"]
		var fn := Node3D.new()
		fn.name = "ClockFaceWall_%s" % tag
		fn.position = f["pos"]
		fn.rotation = Vector3(0.0, float(f["rot_y"]), 0.0)
		cf_root.add_child(fn)

		# Surrounding 1.0m stone piers flanking the 6.0m circular window (local y: -3..+5 -> world 20..28)
		var dial_r := 3.0
		var side_w := (span - dial_r * 2.0) * 0.5
		if side_w > 0.1:
			_add_solid_box(fn, "DialPierL_%s" % tag, Vector3(-(dial_r + side_w * 0.5), 1.0, 0.0), Vector3(side_w, 8.0, t), m_stone)
			_add_solid_box(fn, "DialPierR_%s" % tag, Vector3(dial_r + side_w * 0.5, 1.0, 0.0), Vector3(side_w, 8.0, t), m_stone)
		# Top stone parapet above the 6.0m circle (local y: +3..+5 -> world 26..28)
		_add_solid_box(fn, "DialParapetTop_%s" % tag, Vector3(0.0, 4.0, 0.0), Vector3(dial_r * 2.0, 2.0, t), m_stone)

		# 16-segment stone circular arch surround ring framing the 6.0m aperture (closes square corners)
		var ring_segs := 16
		var bezel_r := dial_r + 0.18
		var seg_w := 2.0 * bezel_r * sin(PI / float(ring_segs)) + 0.14
		for i in ring_segs:
			var ang := float(i) * TAU / float(ring_segs)
			var bx := cos(ang) * bezel_r
			var by := sin(ang) * bezel_r
			_add_mesh_box(fn, "StoneRing_%s_%02d" % [tag, i], Vector3(bx, by, 0.0), Vector3(0.56, seg_w, t + 0.12), Vector3(0.0, 0.0, ang), m_stone)

		# 6.0m Milk-Glass translucent dial disc (cast_shadow = OFF for Forward+ compliance!)
		var glass_mi := _add_mesh_cyl(fn, "MilkGlassDisc_%s" % tag, Vector3.ZERO, dial_r - 0.04, 0.10, Vector3(PI * 0.5, 0.0, 0.0), m_glass, 32)
		glass_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Radial cast-iron mullions: 12 hour spokes + 2 concentric iron rings (r=1.65m & r=2.88m)
		for h_idx in 12:
			var ang := float(h_idx) * TAU / 12.0
			var spoke_r := (dial_r - 0.10) * 0.5
			var sx := sin(ang) * spoke_r
			var sy := cos(ang) * spoke_r
			_add_mesh_box(fn, "IronSpoke_%s_%02d" % [tag, h_idx], Vector3(sx, sy, 0.0), Vector3(0.09, dial_r - 0.10, 0.18), Vector3(0.0, 0.0, -ang), m_iron)

		for ring_cfg in [{"name": "InnerRing", "r": 1.65, "th": 0.11}, {"name": "OuterBezel", "r": 2.90, "th": 0.16}]:
			var rr: float = ring_cfg["r"]
			var rth: float = ring_cfg["th"]
			var rname: String = ring_cfg["name"]
			var c_segs := 24
			var c_len := 2.0 * rr * sin(PI / float(c_segs)) + 0.04
			for s in c_segs:
				var a := float(s) * TAU / float(c_segs)
				_add_mesh_box(fn, "%s_%s_%02d" % [rname, tag, s], Vector3(cos(a) * rr, sin(a) * rr, 0.0), Vector3(rth, c_len, 0.22), Vector3(0.0, 0.0, a), m_iron)

		# Interior & Exterior Giant Brass Roman Hour Markers + Sculpted Hour/Minute Hand Skeletons
		var hr_ang := (display_hour / 12.0) * TAU
		var min_ang := (display_minute / 60.0) * TAU
		for side_z: float in [-0.22, 0.22]:
			var s_tag := "In" if side_z < 0.0 else "Out"
			# Central brass boss hub
			_add_mesh_cyl(fn, "DialHub_%s_%s" % [tag, s_tag], Vector3(0.0, 0.0, side_z), 0.28, 0.16, Vector3(PI * 0.5, 0.0, 0.0), m_brass, 16)
			# 12 Brass Roman numeral bars around chapter ring (r = 2.28m)
			for m_idx in 12:
				var ang := float(m_idx) * TAU / 12.0
				var is_cardinal := (m_idx % 3 == 0)
				var mr := 2.26
				var mx := sin(ang) * mr
				var my := cos(ang) * mr
				if is_cardinal:
					var perp := Vector3(cos(ang) * 0.11, -sin(ang) * 0.11, 0.0)
					_add_mesh_box(fn, "RomanA_%s_%s_%02d" % [tag, s_tag, m_idx], Vector3(mx, my, side_z) - perp, Vector3(0.10, 0.58, 0.07), Vector3(0.0, 0.0, -ang), m_brass)
					_add_mesh_box(fn, "RomanB_%s_%s_%02d" % [tag, s_tag, m_idx], Vector3(mx, my, side_z) + perp, Vector3(0.10, 0.58, 0.07), Vector3(0.0, 0.0, -ang), m_brass)
				else:
					_add_mesh_box(fn, "Roman_%s_%s_%02d" % [tag, s_tag, m_idx], Vector3(mx, my, side_z), Vector3(0.11, 0.46, 0.07), Vector3(0.0, 0.0, -ang), m_brass)

			# Brass Hour Hand skeleton (length 1.70m) + counterweight tail
			var h_z := side_z + (0.06 if side_z > 0.0 else -0.06)
			_add_mesh_box(fn, "HourHand_%s_%s" % [tag, s_tag], Vector3(sin(hr_ang) * 0.65, cos(hr_ang) * 0.65, h_z), Vector3(0.18, 1.75, 0.06), Vector3(0.0, 0.0, -hr_ang), m_brass)
			# Brass Minute Hand skeleton (length 2.55m) + counterweight tail
			var m_z := side_z + (0.12 if side_z > 0.0 else -0.12)
			_add_mesh_box(fn, "MinuteHand_%s_%s" % [tag, s_tag], Vector3(sin(min_ang) * 1.00, cos(min_ang) * 1.00, m_z), Vector3(0.12, 2.55, 0.05), Vector3(0.0, 0.0, -min_ang), m_brass)

# ── 3. Engaged Corner/Mid Pilasters & Layered Stone Belt Courses ──────────────

func _build_pilasters_and_belt_courses(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D
) -> void:
	var trim := Node3D.new()
	trim.name = "PilastersAndBeltCourses"
	root.add_child(trim)

	var total_h := top_y - base_y
	var mid_y := (base_y + top_y) * 0.5
	var t := wall_thickness
	var w := tower_width
	var d := tower_depth

	# 4 heavy interior corner pilasters (with StaticBody3D)
	var corners: Array[Vector3] = [
		Vector3(t + 0.35, mid_y, t + 0.35),
		Vector3(w - t - 0.35, mid_y, t + 0.35),
		Vector3(t + 0.35, mid_y, d - t - 0.35),
		Vector3(w - t - 0.35, mid_y, d - t - 0.35),
	]
	for i in corners.size():
		_add_solid_box(trim, "CornerPilaster_%d" % i, corners[i], Vector3(0.70, total_h, 0.70), m_stone)

	# Layered dressed-stone belt courses every 4.0m (exterior + interior cornice line)
	var by := 0.0
	var bi := 0
	while by <= 24.1:
		_add_mesh_box(trim, "ExtBeltN_%d" % bi, Vector3(w * 0.5, by, -0.14), Vector3(w + 0.56, 0.38, 0.28), Vector3.ZERO, m_stone)
		_add_mesh_box(trim, "ExtBeltS_%d" % bi, Vector3(w * 0.5, by, d + 0.14), Vector3(w + 0.56, 0.38, 0.28), Vector3.ZERO, m_stone)
		_add_mesh_box(trim, "ExtBeltW_%d" % bi, Vector3(-0.14, by, d * 0.5), Vector3(0.28, 0.38, d + 0.56), Vector3.ZERO, m_stone)
		_add_mesh_box(trim, "ExtBeltE_%d" % bi, Vector3(w + 0.14, by, d * 0.5), Vector3(0.28, 0.38, d + 0.56), Vector3.ZERO, m_stone)
		if bi % 2 == 0:
			_add_mesh_box(trim, "IntIronTieN_%d" % bi, Vector3(w * 0.5, by - 0.12, t + 0.08), Vector3(w - t * 2.0, 0.16, 0.14), Vector3.ZERO, m_iron)
			_add_mesh_box(trim, "IntIronTieS_%d" % bi, Vector3(w * 0.5, by - 0.12, d - t - 0.08), Vector3(w - t * 2.0, 0.16, 0.14), Vector3.ZERO, m_iron)
		by += 4.0
		bi += 1

# ── 4. Solid Pit Floor & Pendulum Sweep Deep-Pit Guard Wall ───────────────────

func _build_pit_floor_and_pendulum_guard(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_steel: StandardMaterial3D,
	m_pine: StandardMaterial3D
) -> void:
	var pit := Node3D.new()
	pit.name = "PitFloorAndPendulumGuard"
	root.add_child(pit)

	# Solid 0.8m stone pit base slab across 16x16m (y: -4.8 .. -4.0)
	_add_solid_box(pit, "PitFloorSlab", Vector3(tower_width * 0.5, base_y - 0.40, tower_depth * 0.5), Vector3(tower_width, 0.80, tower_depth), m_stone)

	# Central pendulum sweep pit guard parapet (x: 5.2..10.8, z: 5.2..10.8, height 1.2m above pit floor)
	var gy := base_y + 0.60
	_add_solid_box(pit, "PendulumGuardN", Vector3(8.0, gy, 5.2), Vector3(6.1, 1.20, 0.50), m_stone)
	_add_solid_box(pit, "PendulumGuardS", Vector3(8.0, gy, 10.8), Vector3(6.1, 1.20, 0.50), m_stone)
	_add_solid_box(pit, "PendulumGuardW", Vector3(5.2, gy, 8.0), Vector3(0.50, 1.20, 5.1), m_stone)
	_add_solid_box(pit, "PendulumGuardE", Vector3(10.8, gy, 8.0), Vector3(0.50, 1.20, 5.1), m_stone)
	# Machined-steel coping rail & pine inspection duckboards around pendulum pit
	_add_mesh_box(pit, "GuardRailN", Vector3(8.0, base_y + 1.26, 5.2), Vector3(6.2, 0.10, 0.56), Vector3.ZERO, m_steel)
	_add_mesh_box(pit, "GuardRailS", Vector3(8.0, base_y + 1.26, 10.8), Vector3(6.2, 0.10, 0.56), Vector3.ZERO, m_steel)
	_add_mesh_box(pit, "PitDuckboardW", Vector3(3.0, base_y + 0.04, 8.0), Vector3(2.2, 0.08, 10.0), Vector3.ZERO, m_pine)
	_add_mesh_box(pit, "PitCrossBeam", Vector3(8.0, base_y + 0.20, 8.0), Vector3(5.0, 0.24, 0.32), Vector3.ZERO, m_iron)

# ── 5. East & North Interior Counterweight Stone Guide Chutes ─────────────────

func _build_weight_chutes(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_steel: StandardMaterial3D,
	m_scale: StandardMaterial3D
) -> void:
	var chutes := Node3D.new()
	chutes.name = "CounterweightStoneChutes"
	root.add_child(chutes)

	var chute_h := 23.6
	var chute_mid_y := base_y + chute_h * 0.5

	# Two vertical masonry guide chutes in the NE / SE tower corners. Each is a pair of 0.45 m square
	# stone cheek piers flush against the east wall, the outer one in the N / S wall corner, flanking
	# the 1.2 m drop channel. They stay in the outer 0.45 m east strip of the corner landings: the
	# stair lanes (x <= 13.6 for Flight_03, x <= 12.5 for Flights 02/04/06) and the east galleries
	# (walkway x 13.85..15 between z 3.5 and 12.5) keep a free diagonal past them.
	var chute_specs := [
		{"tag": "EastChute", "pos": Vector3(14.775, 0.0, 13.95)},
		{"tag": "NorthChute", "pos": Vector3(14.775, 0.0, 2.05)},
	]
	for cs in chute_specs:
		var tag: String = cs["tag"]
		var p: Vector3 = cs["pos"]
		var cn := Node3D.new()
		cn.name = tag
		cn.position = p
		chutes.add_child(cn)
		# Two 0.45m stone guide cheek piers flanking the 1.2m weight drop channel (with StaticBody3D)
		_add_solid_box(cn, "CheekN_%s" % tag, Vector3(0.0, chute_mid_y, -0.825), Vector3(0.45, chute_h, 0.45), m_stone)
		_add_solid_box(cn, "CheekS_%s" % tag, Vector3(0.0, chute_mid_y, 0.825), Vector3(0.45, chute_h, 0.45), m_stone)
		# Machined steel vertical guide rails + wrought-iron tie brackets every 4m
		_add_mesh_box(cn, "GuideRailN_%s" % tag, Vector3(-0.17, chute_mid_y, -0.58), Vector3(0.12, chute_h - 0.4, 0.10), Vector3.ZERO, m_steel)
		_add_mesh_box(cn, "GuideRailS_%s" % tag, Vector3(-0.17, chute_mid_y, 0.58), Vector3(0.12, chute_h - 0.4, 0.10), Vector3.ZERO, m_steel)
		for sy: float in [0.0, 4.0, 8.0, 12.0, 16.0]:
			_add_mesh_box(cn, "ChuteBracket_%s_%d" % [tag, int(sy)], Vector3(-0.30, sy + 1.0, 0.0), Vector3(0.12, 0.16, 2.15), Vector3.ZERO, m_iron)
			_add_mesh_box(cn, "ScaleBoard_%s_%d" % [tag, int(sy)], Vector3(-0.26, sy + 2.0, -0.825), Vector3(0.06, 0.65, 0.34), Vector3.ZERO, m_scale)

# ── 6. Top Ribbed Vault Ceiling (+27.4 .. +28.0m) ─────────────────────────────

func _build_ribbed_vault_ceiling(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D
) -> void:
	var ceil_g := Node3D.new()
	ceil_g.name = "RibbedVaultCeiling"
	root.add_child(ceil_g)

	var cx := tower_width * 0.5
	var cz := tower_depth * 0.5
	var span := tower_width - wall_thickness * 2.0

	# Solid 0.6m stone roof cap slab (with StaticBody3D)
	_add_solid_box(ceil_g, "RoofCapSlab", Vector3(cx, top_y + 0.30, cz), Vector3(tower_width, 0.60, tower_depth), m_stone)

	# 2 orthogonal + 2 diagonal wrought-iron/stone vault ribs meeting at central oculus boss
	var diag_len := sqrt(span * span * 2.0)
	_add_mesh_box(ceil_g, "VaultRib_NS", Vector3(cx, top_y - 0.32, cz), Vector3(0.46, 0.64, span), Vector3.ZERO, m_iron)
	_add_mesh_box(ceil_g, "VaultRib_EW", Vector3(cx, top_y - 0.32, cz), Vector3(span, 0.64, 0.46), Vector3.ZERO, m_iron)
	_add_mesh_box(ceil_g, "VaultRib_DiagA", Vector3(cx, top_y - 0.28, cz), Vector3(0.42, 0.56, diag_len), Vector3(0.0, PI * 0.25, 0.0), m_stone)
	_add_mesh_box(ceil_g, "VaultRib_DiagB", Vector3(cx, top_y - 0.28, cz), Vector3(0.42, 0.56, diag_len), Vector3(0.0, -PI * 0.25, 0.0), m_stone)

	# Central vaulted boss medallion
	_add_mesh_cyl(ceil_g, "VaultBossRing", Vector3(cx, top_y - 0.38, cz), 1.45, 0.42, Vector3.ZERO, m_iron, 16)
	_add_mesh_cyl(ceil_g, "VaultBossBrassCap", Vector3(cx, top_y - 0.58, cz), 0.72, 0.16, Vector3.ZERO, m_brass, 16)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.set_meta(GENERATED_META, true)
	g.name = group_name
	add_child(g)
	return g

func _add_solid_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat_res: Material) -> Node3D:
	var mi := _add_mesh_box(parent, node_name, pos, sz, Vector3.ZERO, mat_res)
	var sb := StaticBody3D.new()
	sb.name = node_name + "_Body"
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	mi.add_child(sb)
	return mi

func _add_mesh_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, rot: Vector3, mat_res: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi

func _add_mesh_cyl(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, rot: Vector3, mat_res: Material, segs: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = segs
	mi.mesh = c
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi
