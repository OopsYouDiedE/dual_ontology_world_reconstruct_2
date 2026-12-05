@tool
class_name F06ConcentricTowerComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F06 · 离岸礁石灯塔内外双螺旋（S08-06，16x36x16m，1881 阿尔芒）复合建筑构件：
## 1) 阿尔芒榫卯咬合花岗岩 16 边形收分同心双筒（圆心 (8,0,8)，y=-4m..+28m，底径 12m 收分至顶径 8m）：
##    - E-1(-4m..0m) 宽 1.8m 环形防波堤礁石基台（含防滑出外沿隐形护墙与西侧潮汐洞库口）+ 中央空心吊物井石柱
##    - 1.0m 厚外筒壁与 0.8m 厚内筒实心圆柱隔墙（仅在 +12m / +20m / +28m 开设厚石拱门连通，外筒每层设深 0.8m 斜切箭窗）
## 2) 顶层 +28m..+34m 菲涅尔灯室：75% 窗墙比环形铸铁窗棂玻璃灯笼（玻璃 cast_shadow = OFF）+ 拱形铜顶穹盖与避雷针尖顶

const F06Mats := preload("res://levels/liminal_64/batch_01/f06/F06Materials.gd")

@export_group("Armeng Lighthouse Geometry")
@export var tower_center: Vector3 = Vector3(8.0, 0.0, 8.0):
	set(v):
		tower_center = v
		shape_changed()
@export_range(4.5, 8.0, 0.1) var base_outer_radius: float = 6.0:
	set(v):
		base_outer_radius = maxf(4.5, v)
		shape_changed()
@export_range(3.0, 6.0, 0.1) var top_outer_radius: float = 4.0:
	set(v):
		top_outer_radius = clampf(v, 3.0, base_outer_radius)
		shape_changed()
@export var base_y: float = -4.0:
	set(v):
		base_y = v
		shape_changed()
@export var lantern_base_y: float = 28.0:
	set(v):
		lantern_base_y = maxf(16.0, v)
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [tower_center, base_outer_radius, top_outer_radius, base_y, lantern_base_y]

func plan_outline() -> PackedVector2Array:
	var pts := PackedVector2Array()
	var r := base_outer_radius + 1.8
	for i in 16:
		var ang := (float(i) + 0.5) * TAU / 16.0
		pts.append(to_plan(Vector3(
			tower_center.x + cos(ang) * r,
			0.0,
			tower_center.z + sin(ang) * r
		)))
	return pts

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_granite := F06Mats.wet_granite_step()
	var m_wall := F06Mats.limewash_wall()
	var m_sill := F06Mats.salt_limestone_sill()
	var m_iron := F06Mats.salt_cast_iron()
	var m_brass := F06Mats.brass_lens_gear()
	var m_glass := F06Mats.fresnel_glass()
	var m_porcelain := F06Mats.porcelain_lantern()
	var m_salt := F06Mats.sea_salt_crust()
	var m_water := F06Mats.tidal_water()

	var root := _make_group("F06ConcentricTowerRoot")
	root.position = Vector3(tower_center.x, 0.0, tower_center.z)

	_build_reef_breakwater_base(root, m_granite, m_sill, m_iron, m_salt, m_water)
	_build_tapered_concentric_drums(root, m_wall, m_granite, m_sill, m_iron, m_porcelain, m_salt)
	_build_central_hoist_column(root, m_wall, m_sill, m_iron)
	_build_fresnel_lantern_room(root, m_sill, m_iron, m_glass, m_brass, m_porcelain)

func _outer_r_at(y: float) -> float:
	var t := clampf(y / maxf(1.0, lantern_base_y), 0.0, 1.0)
	return lerpf(base_outer_radius, top_outer_radius, t)

# ── 1. E-1 (-4m..0m) 1.8m Annular Reef Breakwater Plinth & Anti-Slip Barrier ──

func _build_reef_breakwater_base(
	root: Node3D,
	m_granite: StandardMaterial3D,
	m_sill: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_salt: StandardMaterial3D,
	m_water: StandardMaterial3D
) -> void:
	var reef := Node3D.new()
	reef.name = "ReefBreakwaterBase"
	root.add_child(reef)

	var apron_r := base_outer_radius + 1.8  # 7.8m

	# Solid circular wet-granite reef plinth (y = -5.0 .. -4.0m) with CylinderShape3D collision
	_add_mesh_cyl(reef, "ReefPlinthFloor", Vector3(0.0, base_y - 0.50, 0.0), apron_r, 1.0, Vector3.ZERO, m_granite, 32)
	var sb := StaticBody3D.new()
	sb.name = "ReefPlinthCollision"
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = apron_r
	cs.height = 1.0
	col.shape = cs
	col.position = Vector3(0.0, base_y - 0.50, 0.0)
	sb.add_child(col)
	reef.add_child(sb)

	# 16-segment outer breakwater curb + salt crust + invisible anti-slip-out safety airwall (prevents falling into sea)
	var chord := 2.0 * apron_r * sin(PI / 16.0) + 0.14
	for i in 16:
		var ang := float(i) * TAU / 16.0
		var rot := Vector3(0.0, -ang, 0.0)
		var curb_pos := Vector3(cos(ang) * (apron_r - 0.20), base_y + 0.22, sin(ang) * (apron_r - 0.20))
		_add_solid_box_rot(reef, "BreakwaterCurb_%02d" % i, curb_pos, Vector3(0.42, 0.44, chord), rot, m_granite)
		_add_mesh_box(reef, "SaltCrustBand_%02d" % i, curb_pos + Vector3(0.0, 0.24, 0.0), Vector3(0.36, 0.08, chord * 0.92), rot, m_salt)
		# Invisible outer safety collision wall (except West tidal cavern opening i=8)
		if i != 8:
			var air_sb := StaticBody3D.new()
			air_sb.name = "AntiSlipBarrier_%02d" % i
			air_sb.position = Vector3(cos(ang) * (apron_r - 0.05), base_y + 1.25, sin(ang) * (apron_r - 0.05))
			air_sb.rotation = rot
			var air_col := CollisionShape3D.new()
			var air_bs := BoxShape3D.new()
			air_bs.size = Vector3(0.25, 2.50, chord)
			air_col.shape = air_bs
			air_sb.add_child(air_col)
			reef.add_child(air_sb)
			_add_mesh_cyl(reef, "StormPost_%02d" % i, Vector3(cos(ang) * (apron_r - 0.22), base_y + 0.85, sin(ang) * (apron_r - 0.22)), 0.055, 0.90, Vector3.ZERO, m_iron, 8)

	# E-1 (-4m..0m) lower tower masonry drum (r = 5.0..6.0m) with West tidal cavern opening (i=8)
	var r_mid := base_outer_radius - 0.50
	var b_chord := 2.0 * base_outer_radius * sin(PI / 16.0) + 0.12
	for i in 16:
		var ang := float(i) * TAU / 16.0
		var pos := Vector3(cos(ang) * r_mid, base_y + 2.0, sin(ang) * r_mid)
		var rot := Vector3(0.0, -ang, 0.0)
		if i == 8:
			# West tidal cavern arch lintel (leaves lower 3.2m clear)
			_add_solid_box_rot(reef, "TidalCavernLintel", Vector3(cos(ang) * r_mid, base_y + 3.60, sin(ang) * r_mid), Vector3(1.0, 0.80, b_chord), rot, m_sill)
		else:
			_add_solid_box_rot(reef, "ReefBaseDrum_%02d" % i, pos, Vector3(1.0, 4.0, b_chord), rot, m_granite)

	# Translucent tidal sea water plane around reef apron (cast_shadow = OFF)
	var water_mi := _add_mesh_cyl(reef, "TidalSeaPlane", Vector3(0.0, base_y + 0.18, 0.0), apron_r + 0.2, 0.06, Vector3.ZERO, m_water, 32)
	water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ── 2. Tapered 16-Sided Concentric Outer (1.0m) & Inner (0.8m) Granite Drums ──

func _build_tapered_concentric_drums(
	root: Node3D,
	m_wall: StandardMaterial3D,
	m_granite: StandardMaterial3D,
	m_sill: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_porcelain: StandardMaterial3D,
	m_salt: StandardMaterial3D
) -> void:
	var drums := Node3D.new()
	drums.name = "ConcentricTaperedDrums"
	root.add_child(drums)

	var stories := 7  # y = 0, 4, 8, 12, 16, 20, 24 -> up to +28m
	var story_h := 4.0

	for st in stories:
		var y0 := float(st) * story_h
		var y_mid := y0 + story_h * 0.5
		var r_out := _outer_r_at(y_mid)
		var out_t := 1.0
		var r_out_mid := r_out - out_t * 0.5
		var out_chord := 2.0 * r_out * sin(PI / 16.0) + 0.12

		# Inner concentric cylindrical partition wall (0.8m thick, isolated except at +12m, +20m, +28m)
		var r_in_mid := maxf(2.1, r_out - 2.35)
		var in_t := 0.8
		var in_chord := 2.0 * (r_in_mid + in_t * 0.5) * sin(PI / 16.0) + 0.10
		var is_transfer_level := (st == 3 or st == 5)  # +12m (st=3) and +20m (st=5); +28m is open lantern deck

		for i in 16:
			var ang := float(i) * TAU / 16.0
			var rot := Vector3(0.0, -ang, 0.0)
			var opos := Vector3(cos(ang) * r_out_mid, y_mid, sin(ang) * r_out_mid)

			# Outer 1.0m wall openings:
			# E0 (st=0): N(i=12) inner-helix door & S(i=4) outer-helix door
			# E2 (st=3, +12m): E(i=0) viaduct gallery arch
			var is_outer_portal := (st == 0 and (i == 4 or i == 12)) or (st == 3 and i == 0)
			var is_arrow_slit := (not is_outer_portal) and (st >= 1) and ((i + st * 2) % 4 == 0)

			if is_outer_portal:
				# Portal lintel above 3.2m opening + limestone arch trim + heraldic plaque
				_add_solid_box_rot(drums, "OuterPortalLintel_S%d_%02d" % [st, i], Vector3(cos(ang) * r_out_mid, y0 + 3.60, sin(ang) * r_out_mid), Vector3(out_t, 0.80, out_chord), rot, m_sill)
				_add_mesh_box(drums, "PortalPlaque_S%d_%02d" % [st, i], Vector3(cos(ang) * (r_out + 0.04), y0 + 3.55, sin(ang) * (r_out + 0.04)), Vector3(0.06, 0.34, 0.72), rot, m_porcelain)
			elif is_arrow_slit:
				# Deep 0.8m beveled arrow-slit window & peephole (slit width 0.55m, height 1.5m)
				_add_solid_box_rot(drums, "SlitLow_S%d_%02d" % [st, i], Vector3(cos(ang) * r_out_mid, y0 + 0.65, sin(ang) * r_out_mid), Vector3(out_t, 1.30, out_chord), rot, m_wall)
				_add_solid_box_rot(drums, "SlitHi_S%d_%02d" % [st, i], Vector3(cos(ang) * r_out_mid, y0 + 3.40, sin(ang) * r_out_mid), Vector3(out_t, 1.20, out_chord), rot, m_wall)
				var side_w := maxf(0.45, (out_chord - 0.55) * 0.5)
				var side_off := (0.55 + side_w) * 0.5
				var tang := Vector3(-sin(ang), 0.0, cos(ang))
				_add_solid_box_rot(drums, "SlitCheekL_S%d_%02d" % [st, i], opos - tang * side_off, Vector3(out_t, 1.50, side_w), rot, m_wall)
				_add_solid_box_rot(drums, "SlitCheekR_S%d_%02d" % [st, i], opos + tang * side_off, Vector3(out_t, 1.50, side_w), rot, m_wall)
				# Beveled 0.8m deep salt-limestone sill
				_add_mesh_box(drums, "SlitSill_S%d_%02d" % [st, i], Vector3(cos(ang) * r_out_mid, y0 + 1.34, sin(ang) * r_out_mid), Vector3(out_t + 0.14, 0.16, 0.76), Vector3(0.0, -ang, 0.12), m_sill)
			else:
				var wall_mat := m_granite if st == 0 else m_wall
				_add_solid_box_rot(drums, "OuterWall_S%d_%02d" % [st, i], opos, Vector3(out_t, story_h, out_chord), rot, wall_mat)

			# Inner 0.8m solid cylindrical partition wall (transfer arches ONLY at +12m & +20m on i=0, i=8)
			var is_inner_arch := is_transfer_level and (i == 0 or i == 8)
			var ipos := Vector3(cos(ang) * r_in_mid, y_mid, sin(ang) * r_in_mid)
			if is_inner_arch:
				# Thick stone transfer arch lintel above 3.0m passage
				_add_solid_box_rot(drums, "InnerArchLintel_S%d_%02d" % [st, i], Vector3(cos(ang) * r_in_mid, y0 + 3.50, sin(ang) * r_in_mid), Vector3(in_t, 1.00, in_chord), rot, m_sill)
				_add_mesh_box(drums, "InnerArchSill_S%d_%02d" % [st, i], Vector3(cos(ang) * r_in_mid, y0 + 0.08, sin(ang) * r_in_mid), Vector3(in_t + 0.12, 0.16, in_chord), rot, m_sill)
			else:
				_add_solid_box_rot(drums, "InnerPartition_S%d_%02d" % [st, i], ipos, Vector3(in_t, story_h, in_chord), rot, m_wall)

		# Exterior horizontal stone stringcourse + salt bloom ring every 2 stories
		if st % 2 == 0 and st > 0:
			var r_belt := _outer_r_at(y0) + 0.08
			var b_ch := 2.0 * r_belt * sin(PI / 16.0) + 0.08
			for i in 16:
				var ang := float(i) * TAU / 16.0
				_add_mesh_box(drums, "StoneBelt_S%d_%02d" % [st, i], Vector3(cos(ang) * r_belt, y0, sin(ang) * r_belt), Vector3(0.24, 0.28, b_ch), Vector3(0.0, -ang, 0.0), m_sill)
				if st == 2:
					_add_mesh_box(drums, "SaltStreak_%02d" % i, Vector3(cos(ang) * (r_belt + 0.04), y0 - 0.45, sin(ang) * (r_belt + 0.04)), Vector3(0.08, 0.60, b_ch * 0.7), Vector3(0.0, -ang, 0.0), m_salt)
		# Suppress unused warning
		if m_iron == null:
			pass

# ── 3. Central Hollow Stone Hoist-Well Column (y = -4m .. +28m) ───────────────

func _build_central_hoist_column(
	root: Node3D,
	m_wall: StandardMaterial3D,
	m_sill: StandardMaterial3D,
	m_iron: StandardMaterial3D
) -> void:
	var col_g := Node3D.new()
	col_g.name = "CentralHoistColumn"
	root.add_child(col_g)

	var total_h := lantern_base_y - base_y  # 32.0m
	var mid_y := (base_y + lantern_base_y) * 0.5

	# 8-segment hollow stone hoist-well shaft (outer r=1.05m, inner hollow core r=0.65m)
	for i in 8:
		var ang := float(i) * TAU / 8.0
		var r_m := 0.85
		var cw := 2.0 * 1.05 * sin(PI / 8.0) + 0.05
		_add_mesh_box(col_g, "HoistCoreWall_%d" % i, Vector3(cos(ang) * r_m, mid_y, sin(ang) * r_m), Vector3(0.38, total_h, cw), Vector3(0.0, -ang, 0.0), m_wall)
	# Banding collars every 4m
	var cy := 0.0
	var ci := 0
	while cy <= lantern_base_y:
		_add_mesh_cyl(col_g, "CoreCollar_%d" % ci, Vector3(0.0, cy, 0.0), 1.12, 0.22, Vector3.ZERO, m_sill if ci % 2 == 0 else m_iron, 16)
		cy += 4.0
		ci += 1

	# Smooth CylinderShape3D collision for central stone column (per Section 10 spec)
	var sb := StaticBody3D.new()
	sb.name = "CentralColumnCollision"
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 1.08
	cs.height = total_h
	col.shape = cs
	col.position = Vector3(0.0, mid_y, 0.0)
	sb.add_child(col)
	col_g.add_child(sb)

# ── 4. Top +28m..+34m Fresnel Lantern Room (75% WWR Glass + Copper Dome) ──────

func _build_fresnel_lantern_room(
	root: Node3D,
	m_sill: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_glass: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_porcelain: StandardMaterial3D
) -> void:
	var lantern := Node3D.new()
	lantern.name = "FresnelLanternRoom"
	lantern.position = Vector3(0.0, lantern_base_y, 0.0)
	root.add_child(lantern)

	var deck_r := top_outer_radius + 0.75  # 4.75m cantilevered service gallery
	var glass_r := top_outer_radius - 0.55  # 3.45m lantern glazing radius
	var glass_h := 3.0  # 75% WWR over 4.0m lantern drum height (y=28..32m)

	# Cantilevered granite gallery floor slab (y = 27.4..28.0) with CylinderShape3D collision
	_add_mesh_cyl(lantern, "LanternGallerySlab", Vector3(0.0, -0.30, 0.0), deck_r, 0.60, Vector3.ZERO, m_sill, 24)
	var sb := StaticBody3D.new()
	sb.name = "LanternGalleryCollision"
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = deck_r
	cs.height = 0.60
	col.shape = cs
	col.position = Vector3(0.0, -0.30, 0.0)
	sb.add_child(col)
	lantern.add_child(sb)

	# Perimeter cast-iron storm railing around exterior lantern walkway (r = deck_r - 0.12)
	var rail_r := deck_r - 0.14
	var rail_ch := 2.0 * rail_r * sin(PI / 16.0) + 0.04
	for i in 16:
		var ang := float(i) * TAU / 16.0
		var rot := Vector3(0.0, -ang, 0.0)
		_add_mesh_cyl(lantern, "RailPost_%02d" % i, Vector3(cos(ang) * rail_r, 0.55, sin(ang) * rail_r), 0.045, 1.10, Vector3.ZERO, m_iron, 8)
		_add_mesh_box(lantern, "RailTop_%02d" % i, Vector3(cos(ang) * rail_r, 1.08, sin(ang) * rail_r), Vector3(0.08, 0.07, rail_ch), rot, m_brass)
		_add_mesh_box(lantern, "RailMid_%02d" % i, Vector3(cos(ang) * rail_r, 0.56, sin(ang) * rail_r), Vector3(0.06, 0.05, rail_ch), rot, m_iron)

	# 1.0m low cast-iron/stone lantern murette parapet + 75% WWR glass cylinder (cast_shadow = OFF)
	var g_chord := 2.0 * glass_r * sin(PI / 16.0) + 0.05
	for i in 16:
		var ang := float(i) * TAU / 16.0
		var rot := Vector3(0.0, -ang, 0.0)
		# Low murette base (y = 0.0 .. 1.0 local) with collision (leave i=4 doorway gap to exterior balcony)
		if i != 4:
			_add_solid_box_rot(lantern, "Murette_%02d" % i, Vector3(cos(ang) * glass_r, 0.50, sin(ang) * glass_r), Vector3(0.32, 1.00, g_chord), rot, m_iron)
		# Slender vertical & diagonal cast-iron window mullions (y = 1.0 .. 4.0)
		_add_mesh_box(lantern, "LanternMullion_%02d" % i, Vector3(cos(ang) * glass_r, 2.50, sin(ang) * glass_r), Vector3(0.12, glass_h, 0.10), rot, m_iron)
		# Glazed Fresnel lantern window pane (75% WWR, cast_shadow = OFF)
		var pane_ang := ang + PI / 16.0
		var pane_mi := _add_mesh_box(lantern, "LanternGlass_%02d" % i, Vector3(cos(pane_ang) * glass_r, 2.50, sin(pane_ang) * glass_r), Vector3(0.06, glass_h - 0.12, g_chord * 0.94), Vector3(0.0, -pane_ang, 0.0), m_glass)
		pane_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Upper lantern cornice ring (y = 4.0 local -> +32.0m world)
	_add_mesh_cyl(lantern, "LanternUpperCornice", Vector3(0.0, 4.10, 0.0), glass_r + 0.35, 0.28, Vector3.ZERO, m_iron, 24)
	# Porcelain interior ceiling reflector ring
	_add_mesh_cyl(lantern, "LanternPorcelainReflector", Vector3(0.0, 3.92, 0.0), glass_r - 0.20, 0.12, Vector3.ZERO, m_porcelain, 20)

	# Arched copper dome cupola (y = 4.2 .. 6.2m local -> +32.2 .. +34.2m world) + lightning rod spire
	var dome_mi := MeshInstance3D.new()
	dome_mi.name = "CopperDomeCupola"
	var sph := SphereMesh.new()
	sph.radius = glass_r + 0.15
	sph.height = 2.2
	sph.is_hemisphere = true
	sph.radial_segments = 24
	sph.rings = 10
	dome_mi.mesh = sph
	dome_mi.position = Vector3(0.0, 4.20, 0.0)
	dome_mi.material_override = m_brass
	dome_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	lantern.add_child(dome_mi)

	# 8 exterior cast-iron dome ribs + ventilator ball + tall lightning rod finial
	for r_idx in 8:
		var ang := float(r_idx) * TAU / 8.0
		_add_mesh_box(lantern, "DomeRib_%d" % r_idx, Vector3(cos(ang) * (glass_r * 0.58), 5.20, sin(ang) * (glass_r * 0.58)), Vector3(glass_r * 0.92, 0.14, 0.12), Vector3(0.0, -ang, 0.52), m_iron)
	_add_mesh_cyl(lantern, "VentCupolaNeck", Vector3(0.0, 6.45, 0.0), 0.52, 0.55, Vector3.ZERO, m_iron, 12)
	var ball_mi := MeshInstance3D.new()
	ball_mi.name = "BrassVentBall"
	var bsph := SphereMesh.new()
	bsph.radius = 0.42
	bsph.height = 0.84
	ball_mi.mesh = bsph
	ball_mi.position = Vector3(0.0, 6.95, 0.0)
	ball_mi.material_override = m_brass
	ball_mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	lantern.add_child(ball_mi)
	_add_mesh_cyl(lantern, "LightningRodSpire", Vector3(0.0, 8.20, 0.0), 0.045, 2.20, Vector3.ZERO, m_brass, 8)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.set_meta(GENERATED_META, true)
	g.name = group_name
	add_child(g)
	return g

func _add_solid_box_rot(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, rot: Vector3, mat_res: Material) -> Node3D:
	var mi := _add_mesh_box(parent, node_name, pos, sz, rot, mat_res)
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
