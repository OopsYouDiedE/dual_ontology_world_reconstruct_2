@tool
class_name F06ConcentricTowerComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F06 · 离岸礁石灯塔内外双螺旋（S08-06，16x36x16m，1881 阿尔芒）复合建筑构件：
## 1) 阿尔芒榫卯咬合花岗岩 16 边形收分同心双筒（圆心 (8,0,8)，y=-4m..+28m，底径 12m 收分至顶径 8m）：
##    - E-1(-4m..0m) 宽 1.8m 环形防波堤礁石基台（含防滑出外沿隐形护墙与西侧潮汐洞库口）+ 中央空心吊物井石柱
##    - 1.0m（顶部渐薄至 0.55m）外筒壁（E0 南北两门、+12m / +16m 东侧拱门通向外螺旋，外筒每层设深 0.8m 斜切箭窗）；
##      筒内不再设 0.8m 内隔墙——内螺旋（r = 1.9..3.3m）与 +8m 环廊（r = 3.25..筒壁内面）整体敞开，真人才能从 E0 一路走上去
## 2) 顶层 +28m..+34m 菲涅尔灯室：75% 窗墙比环形铸铁窗棂玻璃灯笼（玻璃 cast_shadow = OFF）+ 拱形铜顶穹盖与避雷针尖顶

const F06Mats := preload("res://levels/liminal_64/batch_01/f06/F06Materials.gd")

## 内螺旋石梯的半径带（须与 F06DualHelixStairsComposite3D.INNER_R0 / INNER_R1 一致）：灯室楼板在此带上让出最后半圈的梯口。
const STAIR_R0: float = 1.9
const STAIR_R1: float = 3.3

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

# ── 2. Tapered 16-Sided Concentric Outer (1.0m) Granite Drum (open stair well inside) ──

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
		# Wall thickness tapers 1.0m -> 0.55m with height like a real lighthouse shaft, so the inner face stays
		# outside the inner stair band (r <= 3.3m) all the way up (it would be at r = 3.14m with a constant 1.0m wall)
		var out_t := lerpf(1.0, 0.55, clampf(y_mid / lantern_base_y, 0.0, 1.0))
		var r_out_mid := r_out - out_t * 0.5
		var out_chord := 2.0 * r_out * sin(PI / 16.0) + 0.12

		for i in 16:
			var ang := float(i) * TAU / 16.0
			var rot := Vector3(0.0, -ang, 0.0)
			var opos := Vector3(cos(ang) * r_out_mid, y_mid, sin(ang) * r_out_mid)

			# Outer 1.0m wall openings:
			# E0 (st=0): N(i=12) inner-helix door & S(i=4) outer-helix door
			# E2 (st=3, +12m) / E3 (st=4, +16m): E(i=0) viaduct gallery arches, each landing on the crossover sill
			# that bridges inner and outer helix at that level (zero-jump hand-over, also in variants B/C)
			# E2 (st=2, +8m): W(i=8) watch-gallery door onto the E2 ring (closed by a waist-high stone parapet)
			var is_outer_portal := (st == 0 and (i == 4 or i == 12)) or ((st == 3 or st == 4) and i == 0) or (st == 2 and i == 8)
			var is_arrow_slit := (not is_outer_portal) and (st >= 1) and ((i + st * 2) % 4 == 0)

			if is_outer_portal:
				# Portal lintel above 3.2m opening + limestone arch trim + heraldic plaque
				_add_solid_box_rot(drums, "OuterPortalLintel_S%d_%02d" % [st, i], Vector3(cos(ang) * r_out_mid, y0 + 3.60, sin(ang) * r_out_mid), Vector3(out_t, 0.80, out_chord), rot, m_sill)
				_add_mesh_box(drums, "PortalPlaque_S%d_%02d" % [st, i], Vector3(cos(ang) * (r_out + 0.04), y0 + 3.55, sin(ang) * (r_out + 0.04)), Vector3(0.06, 0.34, 0.72), rot, m_porcelain)
				if st == 2:
					# Watch gallery: the E2 ring ends at the portal; a stone parapet closes the 2.1m drop to the outer helix
					_add_solid_box_rot(drums, "WatchGalleryParapet_%02d" % i, Vector3(cos(ang) * (r_out - 0.30), y0 + 0.55, sin(ang) * (r_out - 0.30)), Vector3(0.20, 1.10, out_chord - 0.1), rot, m_sill)
			elif is_arrow_slit:
				# Deep 0.8m beveled arrow-slit window & peephole (slit width 0.55m, height 1.5m)
				_add_solid_box_rot(drums, "SlitLow_S%d_%02d" % [st, i], Vector3(cos(ang) * r_out_mid, y0 + 0.65, sin(ang) * r_out_mid), Vector3(out_t, 1.30, out_chord), rot, m_wall)
				_add_solid_box_rot(drums, "SlitHi_S%d_%02d" % [st, i], Vector3(cos(ang) * r_out_mid, y0 + 3.40, sin(ang) * r_out_mid), Vector3(out_t, 1.20, out_chord), rot, m_wall)
				# cheeks are 1.64m tall: they overlap the sill block below and the lintel block above (no 5cm open crack
				# between cheek and lintel that would leave sliver surfaces for the walkable-surface bake)
				var side_w := maxf(0.45, (out_chord - 0.55) * 0.5)
				var side_off := (0.55 + side_w) * 0.5
				var tang := Vector3(-sin(ang), 0.0, cos(ang))
				_add_solid_box_rot(drums, "SlitCheekL_S%d_%02d" % [st, i], opos - tang * side_off, Vector3(out_t, 1.64, side_w), rot, m_wall)
				_add_solid_box_rot(drums, "SlitCheekR_S%d_%02d" % [st, i], opos + tang * side_off, Vector3(out_t, 1.64, side_w), rot, m_wall)
				# Beveled 0.8m deep salt-limestone sill
				_add_mesh_box(drums, "SlitSill_S%d_%02d" % [st, i], Vector3(cos(ang) * r_out_mid, y0 + 1.34, sin(ang) * r_out_mid), Vector3(out_t + 0.14, 0.16, 0.76), Vector3(0.0, -ang, 0.12), m_sill)
			else:
				var wall_mat := m_granite if st == 0 else m_wall
				_add_solid_box_rot(drums, "OuterWall_S%d_%02d" % [st, i], opos, Vector3(out_t, story_h, out_chord), rot, wall_mat)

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

	# E0 hoist-well kerb: knee-high stone ring around the column at the foot of the stair (r = 1.55..1.75m, the stair
	# rim is r = 1.9m). It leaves a 0.15m open joint to the stair rim, too narrow to walk, so the floor beside the first
	# steps cannot be mistaken for a way onto the rising stair deck (ledge 0.1..0.4m cannot be climbed).
	for i in 16:
		var kang := (float(i) + 0.5) * TAU / 16.0
		var kchord := 2.0 * 1.75 * sin(PI / 16.0) + 0.06
		_add_solid_box_rot(col_g, "HoistKerb_%02d" % i, Vector3(cos(kang) * 1.65, 0.55, sin(kang) * 1.65), Vector3(0.20, 1.10, kchord), Vector3(0.0, -kang, 0.0), m_sill)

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

	# Cantilevered granite gallery floor slab (y = 27.4..28.0). The inner service helix (r = STAIR_R0..STAIR_R1)
	# climbs through it during its last turn (angles 160..360 deg, head clearance >= 1.4m), so that stretch of the stair
	# band is left open (no ceiling over the walker). Hub and outer deck keep a 0.4m open joint to the stair rim there:
	# a flush slab 0.1..0.4m above the rising deck would read as a climbable ledge but is not.
	var stair_in := STAIR_R0 - 0.4
	var stair_out := STAIR_R1 + 0.4
	_add_gallery_slab_piece(lantern, "LanternGallerySlab_Hub", 0.05, stair_in, 0.0, TAU, m_sill)
	_add_gallery_slab_piece(lantern, "LanternGallerySlab_StairRoof", stair_in, stair_out, 0.0, deg_to_rad(160.0), m_sill)
	_add_gallery_slab_piece(lantern, "LanternGallerySlab_Deck", stair_out, deck_r, 0.0, TAU, m_sill)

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

## 0.60m-thick annular-sector slab (top at local y = 0): granite mesh + one convex collision prism per <= 15 deg slice.
func _add_gallery_slab_piece(parent: Node3D, node_name: String, r_in: float, r_out: float, a0: float, a1: float, mat_res: Material) -> void:
	var slices := maxi(1, ceili(absf(a1 - a0) / (PI / 12.0)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := StaticBody3D.new()
	body.name = node_name + "_Body"
	for k in slices:
		var t0 := lerpf(a0, a1, float(k) / float(slices))
		var t1 := lerpf(a0, a1, float(k + 1) / float(slices))
		var in0 := Vector3(cos(t0) * r_in, 0.0, sin(t0) * r_in)
		var out0 := Vector3(cos(t0) * r_out, 0.0, sin(t0) * r_out)
		var out1 := Vector3(cos(t1) * r_out, 0.0, sin(t1) * r_out)
		var in1 := Vector3(cos(t1) * r_in, 0.0, sin(t1) * r_in)
		var drop := Vector3(0.0, -0.60, 0.0)
		_slab_quad(st, in0, out0, out1, in1)
		_slab_quad(st, in1 + drop, out1 + drop, out0 + drop, in0 + drop)
		_slab_quad(st, in0 + drop, in0, in1, in1 + drop)
		_slab_quad(st, out1 + drop, out1, out0, out0 + drop)
		_slab_quad(st, out0 + drop, out0, in0, in0 + drop)
		_slab_quad(st, in1 + drop, in1, out1, out1 + drop)
		var col := CollisionShape3D.new()
		var cp := ConvexPolygonShape3D.new()
		cp.points = PackedVector3Array([in0, out0, out1, in1, in0 + drop, out0 + drop, out1 + drop, in1 + drop])
		col.shape = cp
		body.add_child(col)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	mi.add_child(body)
	parent.add_child(mi)

func _slab_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for v in [[a, Vector2(0, 0)], [b, Vector2(1, 0)], [c, Vector2(1, 1)], [a, Vector2(0, 0)], [c, Vector2(1, 1)], [d, Vector2(0, 1)]]:
		st.set_uv(v[1])
		st.add_vertex(v[0])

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
