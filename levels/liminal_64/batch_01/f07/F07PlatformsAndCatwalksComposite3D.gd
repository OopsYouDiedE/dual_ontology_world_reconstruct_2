@tool
class_name F07PlatformsAndCatwalksComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F07 · 单跨拱棚站台与下沉轨槽（S01-01，巴黎奥赛，32×24×48m）复合建筑构件：
## 1) 东西双侧 6m 主站台（y=+4.0m）与中央岛台：临轨悬挑沿下真实留出 0.9m宽×1.3m高 内缩防碾压避车安全槽
##    （背后实墙封死），每隔 12m 内嵌双向 22 deg 防滑逃生坡回登站台，底部设站台下砖拱管廊。
## 2) 高层跨轨系统（零悬空薄板，全配桁架、立柱与牛腿斜撑）：E1(+8m) 端头铸铁人行天桥与信号挑台、
##    E2(+12m) 起拱线纵向检修马道、E3(+16m) 拱顶弦灯具天桥与拉杆栈道（碰撞宽 >=1.10m），
##    以及南北端常驻 22.8 deg 折返钢梯贯通 E0(+4m) -> E3(+16m)。

const F07Materials := preload("res://levels/liminal_64/batch_01/f07/F07Materials.gd")

const HALL_W: float = 32.0
const HALL_D: float = 48.0
const WALL_IN: float = 1.0
const WALL_OUT_X: float = 31.0
const WALL_OUT_Z: float = 47.0

@export_enum("A_Canonical", "B_FloodedTroughBarge", "C_OpticLockMaintenance") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [variant_mode]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(HALL_W, 0.0, 0.0)),
		to_plan(Vector3(HALL_W, 0.0, HALL_D)),
		to_plan(Vector3(0.0, 0.0, HALL_D)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F07PlatformsAndCatwalksRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_iron := F07Materials.smoked_arch_iron()
	var m_basalt := F07Materials.basalt_platform()
	var m_stone := F07Materials.warm_limestone()
	var m_curb := F07Materials.pale_granite_curb()
	var m_brass := F07Materials.brass_lever_clock()
	var m_clock := F07Materials.porcelain_clock_face()
	var m_lamp := F07Materials.globe_lamp_lens()
	var m_wood := F07Materials.carriage_wood()
	var m_water := F07Materials.trough_water()

	# ── 1. East & West 6.0m main platforms (y=+4.0m) with 0.9x1.3m anti-crush refuge niches & under-galleries ──
	_build_side_platform(root, "WestPlatform_6m", true, m_basalt, m_stone, m_curb, m_iron, m_brass)
	_build_side_platform(root, "EastPlatform_6m", false, m_basalt, m_stone, m_curb, m_iron, m_brass)

	# ── 2. Central island platform (y=+4.0m, x: 14.2..17.8, z: 10..38) ──
	_build_central_island(root, m_basalt, m_stone, m_curb, m_iron, m_brass, m_clock)

	# ── 3. Embedded 22 deg escape ramps every 12m (z = 12, 24, 36) from sunken trough (0m) to platforms (+4m) ──
	_build_trough_escape_ramps(root, m_basalt, m_curb, m_iron, m_brass)

	# ── 4. E1 (+8.0m) end cast-iron truss footbridges & cantilevered signal balconies ──
	_build_e1_footbridges(root, m_basalt, m_iron, m_curb, m_brass, m_clock, m_lamp)

	# ── 5. E2 (+12.0m) springline longitudinal catwalks on heavy wall corbels ──
	_build_e2_springline_catwalks(root, m_iron, m_curb, m_brass)

	# ── 6. E3 (+16.0m) arch-crown lighting footbridge & tie-rod cross-catwalks (width >= 1.2m) ──
	_build_e3_crown_catwalks(root, m_iron, m_curb, m_brass, m_lamp)

	# ── 7. Permanent end switchback stairs (22.8 deg) connecting E0(+4m) -> E1(+8m) -> E2(+12m) -> E3(+16m) ──
	_build_end_switchback_stairs(root, m_basalt, m_iron, m_curb, m_brass)

	# ── 8. Variant-specific structural additions ──
	if variant_mode == 1:
		_build_variant_b_flooded_barge(root, m_wood, m_iron, m_brass, m_water)
	elif variant_mode == 2:
		_build_variant_c_optic_maintenance(root, m_iron, m_curb, m_brass, m_lamp)


# ==============================================================================
# 1. EAST & WEST 6.0m MAIN PLATFORMS + 0.9x1.3m ANTI-CRUSH REFUGE + UNDER-GALLERY
# ==============================================================================
func _build_side_platform(
	parent: Node3D,
	pname: String,
	is_west: bool,
	m_basalt: Material,
	m_stone: Material,
	m_curb: Material,
	m_iron: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = pname
	parent.add_child(grp)

	var x0: float = WALL_IN if is_west else 25.0
	var x1: float = 7.0 if is_west else WALL_OUT_X
	var x_edge: float = x1 if is_west else x0
	var dir_in: float = -1.0 if is_west else 1.0  # inward from track edge toward outer wall
	var z_len: float = WALL_OUT_Z - WALL_IN       # 46.0m
	var z_mid: float = 0.5 * (WALL_IN + WALL_OUT_Z)

	# 1) Top 6.0m-wide platform slab (y: 3.40..4.00, 0.60m thick) + bright 45-deg pale granite curb
	var cx: float = 0.5 * (x0 + x1)
	_add_box_mesh(grp, "PlatformTopDeck", Vector3(cx, 3.70, z_mid), Vector3(6.0, 0.60, z_len), Vector3.ZERO, m_basalt)
	_add_box_mesh(grp, "TracksideCurb", Vector3(x_edge + dir_in * 0.16, 4.02, z_mid), Vector3(0.32, 0.08, z_len), Vector3.ZERO, m_curb, false)
	_add_static_box(grp, "Col_PlatformTop", Vector3(cx, 3.70, z_mid), Vector3(6.0, 0.60, z_len), Vector3.ZERO)

	# 2) Anti-crush recessed safety niche directly under trackside cantilever:
	#    Width = 0.90m (x_edge inward by 0.90m), Height = 1.55m (y: 0.00..1.55),
	#    backed by a solid 0.80m limestone wall sealing the back!
	var x_niche_back: float = x_edge + dir_in * (0.90 + 0.40)
	# A 1.8m-wide service doorway (z = 4.5..6.3, clear height 2.3m) is cut through the backing wall and
	# the upper haunch at the north concourse so the E0 under-gallery is reachable on foot from the concourse.
	_add_slab_with_doorway(grp, "RefugeBackingWall", x_niche_back, 0.0, 3.40, 0.80, WALL_IN, WALL_OUT_Z, m_stone)

	# Upper masonry haunch & cast-iron cantilever corbels above the 1.30m refuge niche (y: 1.55..3.40)
	var x_haunch: float = x_edge + dir_in * 0.45
	_add_slab_with_doorway(grp, "RefugeUpperHaunch", x_haunch, REFUGE_CLEAR_H, 3.40, 0.90, WALL_IN, WALL_OUT_Z, m_stone)

	# Refuge niche floor lip at y = 0.0m + cast-iron cantilever brackets every 4.0m
	_add_box_mesh(grp, "RefugeFloorStrip", Vector3(x_haunch, -0.15, z_mid), Vector3(0.95, 0.30, z_len), Vector3.ZERO, m_basalt)
	for zb in range(4, 46, 4):
		_add_box_mesh(grp, "CantileverRib_%02d" % zb, Vector3(x_edge + dir_in * 0.45, 1.68, float(zb)), Vector3(0.86, 0.28, 0.22), Vector3.ZERO, m_iron)

	# 3) Under-platform brick/limestone arched utility gallery (y: 0.0..3.4 behind backing wall)
	var x_gal_mid: float = 0.5 * ((WALL_IN if is_west else WALL_OUT_X) + (x_niche_back + dir_in * 0.40))
	var gal_w: float = absf((WALL_IN if is_west else WALL_OUT_X) - (x_niche_back + dir_in * 0.40))
	_add_box_mesh(grp, "UnderGalleryFloor", Vector3(x_gal_mid, -0.25, z_mid), Vector3(gal_w, 0.50, z_len), Vector3.ZERO, m_basalt)
	_add_static_box(grp, "Col_UnderGalleryFloor", Vector3(x_gal_mid, -0.25, z_mid), Vector3(gal_w, 0.50, z_len), Vector3.ZERO)
	# Transverse masonry arch piers dividing under-platform gallery every 8.0m
	for zp in [8.0, 16.0, 24.0, 32.0, 40.0]:
		_add_box_mesh(grp, "UnderPierL_%d" % int(zp), Vector3(x_gal_mid - gal_w * 0.35, 1.70, zp), Vector3(0.60, 3.40, 0.65), Vector3.ZERO, m_stone)
		_add_box_mesh(grp, "UnderPierR_%d" % int(zp), Vector3(x_gal_mid + gal_w * 0.35, 1.70, zp), Vector3(0.60, 3.40, 0.65), Vector3.ZERO, m_stone)
		_add_box_mesh(grp, "UnderArchLintel_%d" % int(zp), Vector3(x_gal_mid, 3.10, zp), Vector3(gal_w, 0.55, 0.65), Vector3.ZERO, m_stone)

	# Platform-side brass pneumatic whistle pipe along outer wall
	var x_pipe: float = (WALL_IN + 0.25) if is_west else (WALL_OUT_X - 0.25)
	_add_box_mesh(grp, "PneumaticWhistlePipe", Vector3(x_pipe, 6.2, z_mid), Vector3(0.22, 0.22, z_len - 2.0), Vector3.ZERO, m_brass)


# ==============================================================================
# 2. CENTRAL ISLAND PLATFORM (y=+4.0m, x: 14.2..17.8, z: 10..38)
# ==============================================================================
func _build_central_island(
	parent: Node3D,
	m_basalt: Material,
	m_stone: Material,
	m_curb: Material,
	m_iron: Material,
	m_brass: Material,
	m_clock: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "CentralIslandPlatform"
	parent.add_child(grp)

	var span_z: float = 28.0
	var z_mid: float = 24.0
	# Top 3.6m-wide deck + bright granite curbs on both track edges
	_add_box_mesh(grp, "IslandDeck", Vector3(16.0, 3.70, z_mid), Vector3(3.6, 0.60, span_z), Vector3.ZERO, m_basalt)
	_add_box_mesh(grp, "IslandCurbW", Vector3(14.34, 4.02, z_mid), Vector3(0.28, 0.08, span_z), Vector3.ZERO, m_curb, false)
	_add_box_mesh(grp, "IslandCurbE", Vector3(17.66, 4.02, z_mid), Vector3(0.28, 0.08, span_z), Vector3.ZERO, m_curb, false)
	_add_static_box(grp, "Col_IslandDeck", Vector3(16.0, 3.70, z_mid), Vector3(3.6, 0.60, span_z), Vector3.ZERO)

	# Recessed masonry core (2.4m wide -> leaves 0.6m anti-crush recess on both sides at y: 0..1.3m)
	_add_box_mesh(grp, "IslandCore", Vector3(16.0, 1.70, z_mid), Vector3(2.4, 3.40, span_z - 0.8), Vector3.ZERO, m_stone)
	# Collision core is 3.2m wide (mesh stays 2.4m): the 0.6m trackside recesses are narrower than the player capsule
	# (0.58m) and than the navmesh agent (0.6m), so they must read as solid wall, not as an enterable slot.
	_add_static_box(grp, "Col_IslandCore", Vector3(16.0, 1.70, z_mid), Vector3(3.2, 3.40, span_z - 0.8), Vector3.ZERO)

	# Central cast-iron canopy stanchions + porcelain timetable board + brass lever frame
	for zs in [14.0, 24.0, 34.0]:
		_add_box_mesh(grp, "IslandPost_%d" % int(zs), Vector3(16.0, 5.8, zs), Vector3(0.28, 3.6, 0.28), Vector3.ZERO, m_iron)
	_add_box_mesh(grp, "IslandFlipBoard", Vector3(16.0, 6.8, 24.0), Vector3(2.6, 0.90, 0.18), Vector3.ZERO, m_clock)
	_add_box_mesh(grp, "IslandLeverFrame", Vector3(16.0, 4.55, 16.0), Vector3(0.55, 1.10, 1.6), Vector3.ZERO, m_brass)


# ==============================================================================
# 3. EMBEDDED 22 DEG ESCAPE RAMPS EVERY 12m (z = 12, 24, 36)
# ==============================================================================
func _build_trough_escape_ramps(
	parent: Node3D,
	m_basalt: Material,
	m_curb: Material,
	m_iron: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "TroughEscapeRamps_22deg"
	parent.add_child(grp)

	# Every 12m (z_base = 12, 24, 36): bidirectional 22.0 deg non-slip escape ramps
	# dy = 4.0m, run = 9.90m -> atan2(4.0, 9.90) = 22.00 deg!
	var ramp_w: float = 1.35
	var run_z: float = 9.90
	for idx in range(3):
		var z_c: float = 12.0 + float(idx) * 12.0
		var dir_z: float = 1.0 if idx % 2 == 0 else -1.0
		var z_bot: float = z_c - dir_z * (run_z * 0.5)
		var z_top: float = z_c + dir_z * (run_z * 0.5)

		for is_west in [true, false]:
			var side_tag := "W" if is_west else "E"
			var xr: float = 7.75 if is_west else 24.25
			var p0 := Vector3(xr, 0.0, z_bot)
			var p1 := Vector3(xr, 4.0, z_top)
			var rdir := (p1 - p0).normalized()
			var rlen: float = p0.distance_to(p1)

			var mi := MeshInstance3D.new()
			mi.name = "EscapeRamp_%s_%d" % [side_tag, idx]
			var bm := BoxMesh.new()
			bm.size = Vector3(ramp_w, 0.34, rlen)
			mi.mesh = bm
			mi.material_override = m_basalt
			mi.position = 0.5 * (p0 + p1) + Vector3(0.0, -0.17, 0.0)
			mi.basis = Basis.looking_at(rdir, Vector3.UP)
			grp.add_child(mi)

			# Bright coping strip & brass handrail along track-facing side
			var rail_x: float = xr + (0.62 if is_west else -0.62)
			_add_strut_between(grp, "EscapeRail_%s_%d" % [side_tag, idx], Vector3(rail_x, 1.02, z_bot), Vector3(rail_x, 5.02, z_top), 0.06, 0.06, m_brass)
			_add_box_mesh(grp, "EscapeColMid_%s_%d" % [side_tag, idx], Vector3(rail_x, 0.90, z_c), Vector3(0.18, 1.80, 0.18), Vector3.ZERO, m_iron)
			_add_box_mesh(grp, "EscapeLandingCurb_%s_%d" % [side_tag, idx], Vector3(xr, 4.02, z_top), Vector3(ramp_w, 0.08, 0.25), Vector3.ZERO, m_curb, false)
			_add_static_ramp_between(grp, "Col_EscapeRamp_%s_%d" % [side_tag, idx], p0 + Vector3(0.0, -0.17, 0.0), p1 + Vector3(0.0, -0.17, 0.0), ramp_w, 0.34)

			# 1.0m x 0.2m platform-side parapet along the whole ramp (vertical end faces, solid, stops at the landing): the
			# climber is led up to the landing instead of cutting the corner into the 4.0m deck face with a 0.3m step.
			var gx: float = (7.0 + 0.175) if is_west else (25.0 - 0.175)
			_add_ramp_parapet(grp, "EscapeGuard_%s_%d" % [side_tag, idx], gx, 0.2, p0.z, p1.z, p0.y, p1.y, 1.0, m_iron)

			# Level 1.2m landing at the ramp head, flush with the platform deck (y=4.0) and butting its edge, so the
			# climber can step sideways onto the platform instead of having to turn on the last centimetres of the ramp.
			var x_edge: float = 7.0 if is_west else 25.0
			var x_far: float = xr + (ramp_w * 0.5 if is_west else -ramp_w * 0.5)
			var land_w: float = absf(x_far - x_edge)
			var land_pos := Vector3(0.5 * (x_edge + x_far), 3.83, z_top + dir_z * 0.6)
			_add_box_mesh(grp, "EscapeLanding_%s_%d" % [side_tag, idx], land_pos, Vector3(land_w, 0.34, 1.2), Vector3.ZERO, m_basalt)
			_add_static_box(grp, "Col_EscapeLanding_%s_%d" % [side_tag, idx], land_pos, Vector3(land_w, 0.34, 1.2), Vector3.ZERO)


# ==============================================================================
# 4. E1 (+8.0m) END CAST-IRON TRUSS FOOTBRIDGES & SIGNAL BALCONIES
# ==============================================================================
func _build_e1_footbridges(
	parent: Node3D,
	m_basalt: Material,
	m_iron: Material,
	m_curb: Material,
	m_brass: Material,
	m_clock: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E1_TrussFootbridgesAndSignalBalconies"
	parent.add_child(grp)

	var y_b: float = 8.0
	var bw: float = 2.6
	var span_x: float = 30.0
	for zb in [5.5, 42.5]:
		var tag := "N" if zb < 24.0 else "S"
		var bnode := Node3D.new()
		bnode.name = "Footbridge_%s" % tag
		grp.add_child(bnode)

		# Deck + steel under-girders + StaticBody3D collider
		_add_box_mesh(bnode, "Deck", Vector3(16.0, y_b - 0.10, zb), Vector3(span_x, 0.20, bw), Vector3.ZERO, m_basalt)
		_add_box_mesh(bnode, "UnderBox", Vector3(16.0, y_b - 0.36, zb), Vector3(span_x, 0.32, bw - 0.20), Vector3.ZERO, m_iron)
		_add_static_box(bnode, "Col_Bridge", Vector3(16.0, y_b - 0.26, zb), Vector3(span_x, 0.52, bw), Vector3.ZERO)

		# 1.15m-tall riveted cast-iron Warren side trusses on North & South faces
		var truss_h: float = 1.15
		var bays: int = 10
		var bay_w: float = span_x / float(bays)
		for sz: float in [-1.22, 1.22]:
			var stag := "S" if sz > 0.0 else "N"
			var tz: float = zb + sz
			_add_box_mesh(bnode, "TopChord_%s" % stag, Vector3(16.0, y_b + truss_h, tz), Vector3(span_x, 0.12, 0.12), Vector3.ZERO, m_iron)
			_add_box_mesh(bnode, "BrassCap_%s" % stag, Vector3(16.0, y_b + truss_h + 0.07, tz), Vector3(span_x, 0.05, 0.10), Vector3.ZERO, m_brass)
			for i in range(bays + 1):
				var xp: float = WALL_IN + float(i) * bay_w
				_add_box_mesh(bnode, "Post_%s_%02d" % [stag, i], Vector3(xp, y_b + truss_h * 0.5, tz), Vector3(0.10, truss_h, 0.10), Vector3.ZERO, m_iron)
				if i < bays:
					var pa := Vector3(xp, y_b + (0.06 if i % 2 == 0 else truss_h - 0.06), tz)
					var pb := Vector3(xp + bay_w, y_b + (truss_h - 0.06 if i % 2 == 0 else 0.06), tz)
					_add_strut_between(bnode, "Diag_%s_%02d" % [stag, i], pa, pb, 0.08, 0.08, m_iron)

		# Grounded steel support columns landing on East & West platforms (y: 4.0..8.0) + end wall knee-braces
		for xc in [6.4, 25.6]:
			_add_box_mesh(bnode, "BridgeCol_%d" % int(xc), Vector3(xc, 5.8, zb), Vector3(0.36, 3.6, 0.36), Vector3.ZERO, m_iron)
			_add_strut_between(bnode, "BridgeKnee_%d" % int(xc), Vector3(xc, 5.4, zb), Vector3(xc + (2.4 if xc < 16.0 else -2.4), 7.5, zb), 0.18, 0.18, m_iron)

		# Cantilevered signal balcony + iconic 03:38 porcelain double-faced station clock
		var z_sig: float = zb + (2.0 if zb < 24.0 else -2.0)
		_add_box_mesh(bnode, "SignalBalcony", Vector3(16.0, y_b - 0.18, z_sig), Vector3(4.0, 0.36, 1.6), Vector3.ZERO, m_iron)
		_add_box_mesh(bnode, "SignalCurb", Vector3(16.0, y_b + 0.02, z_sig), Vector3(4.04, 0.06, 1.64), Vector3.ZERO, m_curb, false)
		_add_static_box(bnode, "Col_SignalBalcony", Vector3(16.0, y_b - 0.18, z_sig), Vector3(4.0, 0.36, 1.6), Vector3.ZERO)
		_add_cyl_mesh(bnode, "StationClockFace", Vector3(16.0, y_b + 3.4, z_sig), 1.15, 0.22, m_clock, Vector3(PI * 0.5, 0.0, 0.0))
		_add_cyl_mesh(bnode, "StationClockRim", Vector3(16.0, y_b + 3.4, z_sig), 1.24, 0.16, m_brass, Vector3(PI * 0.5, 0.0, 0.0))
		_add_box_mesh(bnode, "BridgeGlobeLamp", Vector3(16.0, y_b - 0.85, zb), Vector3(0.45, 0.45, 0.45), Vector3.ZERO, m_lamp, false)


# ==============================================================================
# 5. E2 (+12.0m) SPRINGLINE LONGITUDINAL MAINTENANCE CATWALKS
# ==============================================================================
func _build_e2_springline_catwalks(
	parent: Node3D,
	m_iron: Material,
	m_curb: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E2_SpringlineCatwalks_P12m"
	parent.add_child(grp)

	var y_c: float = 12.0
	var cw: float = 1.6  # >= 1.10m collision width
	var z_len: float = 46.0
	var z_mid: float = 24.0

	for is_west in [true, false]:
		var tag := "W" if is_west else "E"
		var xc: float = (WALL_IN + cw * 0.5) if is_west else (WALL_OUT_X - cw * 0.5)
		var x_in: float = (WALL_IN + cw) if is_west else (WALL_OUT_X - cw)
		var x_wall: float = WALL_IN if is_west else WALL_OUT_X
		var dir_in: Vector3 = Vector3(1.0, 0.0, 0.0) if is_west else Vector3(-1.0, 0.0, 0.0)

		_add_box_mesh(grp, "SpringDeck_%s" % tag, Vector3(xc, y_c - 0.20, z_mid), Vector3(cw, 0.40, z_len), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "SpringCurb_%s" % tag, Vector3(x_in - dir_in.x * 0.10, y_c + 0.02, z_mid), Vector3(0.18, 0.05, z_len), Vector3.ZERO, m_curb, false)
		_add_static_box(grp, "Col_SpringCatwalk_%s" % tag, Vector3(xc, y_c - 0.20, z_mid), Vector3(cw, 0.40, z_len), Vector3.ZERO)
		_add_guard_rail(grp, "SpringRail_%s" % tag, Vector3(x_in - dir_in.x * 0.08, y_c, 1.5), Vector3(x_in - dir_in.x * 0.08, y_c, 46.5), m_iron, m_brass)

		# Heavy triangular cast-iron wall corbels every 8.0m (aligned with the 6 arch bays!)
		for z_bay in [4.0, 12.0, 20.0, 28.0, 36.0, 44.0]:
			var p_top := Vector3(x_wall, y_c - 0.40, z_bay) + dir_in * 0.10
			var p_bot := p_top + Vector3(0.0, -1.8, 0.0)
			var p_tip := Vector3(x_in - dir_in.x * 0.12, y_c - 0.44, z_bay)
			_add_strut_between(grp, "SpringCorbel_%s_%d" % [tag, int(z_bay)], p_bot, p_tip, 0.20, 0.22, m_iron)
			_add_strut_between(grp, "SpringPlate_%s_%d" % [tag, int(z_bay)], p_top, p_bot, 0.20, 0.26, m_iron)


# ==============================================================================
# 6. E3 (+16.0m) ARCH-CROWN LIGHTING FOOTBRIDGE & TIE-ROD CATWALKS
# ==============================================================================
func _build_e3_crown_catwalks(
	parent: Node3D,
	m_iron: Material,
	m_curb: Material,
	m_brass: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E3_CrownLightingCatwalks_P16m"
	parent.add_child(grp)

	var y_e3: float = 16.0
	var z_len: float = 46.0
	var z_mid: float = 24.0
	var crown_w: float = 1.4  # >= 1.10m

	# Longitudinal arch-crown lighting catwalk along x = 16.0
	_add_box_mesh(grp, "CrownDeck", Vector3(16.0, y_e3 - 0.18, z_mid), Vector3(crown_w, 0.36, z_len), Vector3.ZERO, m_iron)
	_add_box_mesh(grp, "CrownEdgeW", Vector3(16.0 - 0.62, y_e3 + 0.02, z_mid), Vector3(0.14, 0.04, z_len), Vector3.ZERO, m_curb, false)
	_add_box_mesh(grp, "CrownEdgeE", Vector3(16.0 + 0.62, y_e3 + 0.02, z_mid), Vector3(0.14, 0.04, z_len), Vector3.ZERO, m_curb, false)
	_add_static_box(grp, "Col_CrownDeck", Vector3(16.0, y_e3 - 0.18, z_mid), Vector3(crown_w, 0.36, z_len), Vector3.ZERO)
	_add_guard_rail(grp, "CrownRailW", Vector3(16.0 - 0.65, y_e3, 1.5), Vector3(16.0 - 0.65, y_e3, 46.5), m_iron, m_brass)
	_add_guard_rail(grp, "CrownRailE", Vector3(16.0 + 0.65, y_e3, 1.5), Vector3(16.0 + 0.65, y_e3, 46.5), m_iron, m_brass)

	# Vertical steel suspension hanger rods up to arch crown (y = 21.5m) + pendant globe lamps
	for zh in [4.0, 12.0, 20.0, 28.0, 36.0, 44.0]:
		for sx: float in [-0.66, 0.66]:
			_add_box_mesh(grp, "CrownHanger_%d_%s" % [int(zh), "E" if sx > 0 else "W"], Vector3(16.0 + sx, 18.8, zh), Vector3(0.12, 5.6, 0.12), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "CrownLamp_%d" % int(zh), Vector3(16.0, y_e3 - 0.65, zh), Vector3(0.42, 0.42, 0.42), Vector3.ZERO, m_lamp, false)

	# Three transverse tie-rod cross-catwalks at z = 12, 24, 36 (collision width = 1.2m >= 1.10m)
	for zt in [12.0, 24.0, 36.0]:
		_add_box_mesh(grp, "TieCatwalk_%d" % int(zt), Vector3(16.0, y_e3 - 0.16, zt), Vector3(28.0, 0.32, 1.2), Vector3.ZERO, m_iron)
		_add_static_box(grp, "Col_TieCatwalk_%d" % int(zt), Vector3(16.0, y_e3 - 0.16, zt), Vector3(28.0, 0.32, 1.2), Vector3.ZERO)
		# Diagonal sway-braces anchoring tie-rod catwalk ends down to E2 (+12m) springline piers
		_add_strut_between(grp, "TieBraceW_%d" % int(zt), Vector3(2.2, 12.0, zt), Vector3(6.0, 15.8, zt), 0.16, 0.16, m_iron)
		_add_strut_between(grp, "TieBraceE_%d" % int(zt), Vector3(29.8, 12.0, zt), Vector3(26.0, 15.8, zt), 0.16, 0.16, m_iron)


# ==============================================================================
# 7. PERMANENT END SWITCHBACK STAIRS (E0 +4m -> E3 +16m, 22.8 DEG)
# ==============================================================================
func _build_end_switchback_stairs(
	parent: Node3D,
	m_basalt: Material,
	m_iron: Material,
	m_curb: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "EndSwitchbackStairs_E0_to_E3"
	parent.add_child(grp)

	# North & South end switchback stairs: each 4.0m rise has 9.5m horizontal run -> 22.83 deg <= 24 deg!
	for is_north in [true, false]:
		var tag := "N" if is_north else "S"
		var zs: float = 2.4 if is_north else 45.6
		# Flight 1: E0(+4m) -> E1(+8m) (x: 11.5 -> 2.0)
		_build_x_stair_flight(grp, "Stair_%s_E0_E1" % tag, Vector3(11.5, 4.0, zs), Vector3(2.0, 8.0, zs), 1.6, m_basalt, m_iron, m_curb, m_brass)
		# Flight 2: E1(+8m) -> E2(+12m) (x: 11.5 -> 2.0 on East side mirrored: 20.5 -> 30.0)
		_build_x_stair_flight(grp, "Stair_%s_E1_E2" % tag, Vector3(20.5, 8.0, zs), Vector3(30.0, 12.0, zs), 1.6, m_basalt, m_iron, m_curb, m_brass)
		# Flight 3: E2(+12m) -> E3(+16m) (x: 2.4 -> 15.2, run = 12.8m -> 17.35 deg!)
		_build_x_stair_flight(grp, "Stair_%s_E2_E3" % tag, Vector3(2.4, 12.0, zs), Vector3(15.2, 16.0, zs), 1.4, m_basalt, m_iron, m_curb, m_brass)


func _build_x_stair_flight(
	parent: Node3D,
	fname: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	m_deck: Material,
	m_iron: Material,
	m_curb: Material,
	m_brass: Material
) -> void:
	var fnode := Node3D.new()
	fnode.name = fname
	parent.add_child(fnode)

	var steps: int = 20
	var dx: float = (p1.x - p0.x) / float(steps)
	for i in range(steps):
		var xt: float = p0.x + (float(i) + 0.5) * dx
		var yt: float = lerpf(p0.y, p1.y, float(i + 1) / float(steps))
		_add_box_mesh(fnode, "Tread_%02d" % i, Vector3(xt, yt - 0.04, p0.z), Vector3(absf(dx) + 0.04, 0.08, width - 0.10), Vector3.ZERO, m_deck)
		_add_box_mesh(fnode, "Nose_%02d" % i, Vector3(xt - signf(dx) * absf(dx) * 0.44, yt - 0.015, p0.z), Vector3(0.06, 0.03, width - 0.14), Vector3.ZERO, m_curb, false)

	for sz: float in [-width * 0.48, width * 0.48]:
		var stag := "S" if sz > 0.0 else "N"
		_add_strut_between(fnode, "Stringer_%s" % stag, p0 + Vector3(0.0, -0.14, sz), p1 + Vector3(0.0, -0.14, sz), 0.28, 0.10, m_iron)
		_add_strut_between(fnode, "Rail_%s" % stag, p0 + Vector3(0.0, 1.02, sz), p1 + Vector3(0.0, 1.02, sz), 0.06, 0.06, m_brass)

	var pm := 0.5 * (p0 + p1)
	_add_box_mesh(fnode, "MidCol", Vector3(pm.x, p0.y + 0.9, pm.z), Vector3(0.20, 1.8, 0.20), Vector3.ZERO, m_iron)
	_add_static_ramp_between(fnode, "Col_EndRamp", p0 + Vector3(0.0, -0.14, 0.0), p1 + Vector3(0.0, -0.14, 0.0), width, 0.26)


# ==============================================================================
# 8. VARIANT B & C STRUCTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_flooded_barge(
	parent: Node3D,
	m_wood: Material,
	m_iron: Material,
	m_brass: Material,
	m_water: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_FloodedTroughAndBarge"
	parent.add_child(grp)

	# Translucent W3 flood surface across sunken trough (y = 3.2m, cast_shadow = false)
	_add_box_mesh(grp, "FloodWaterSurface", Vector3(16.0, 3.15, 24.0), Vector3(18.0, 0.12, 46.0), Vector3.ZERO, m_water, false)
	# Floating wooden-deck steel transfer barge bridging West platform (x=7.0) to Central Island (x=14.2)
	_add_box_mesh(grp, "BargeDeck", Vector3(10.6, 3.65, 24.0), Vector3(7.0, 0.50, 5.2), Vector3.ZERO, m_wood)
	_add_box_mesh(grp, "BargeHull", Vector3(10.6, 3.10, 24.0), Vector3(6.8, 0.65, 5.0), Vector3.ZERO, m_iron)
	_add_static_box(grp, "Col_Barge", Vector3(10.6, 3.65, 24.0), Vector3(7.0, 0.50, 5.2), Vector3.ZERO)
	for sz: float in [-2.2, 2.2]:
		_add_cyl_mesh(grp, "MooringBollard_%d" % int(sz * 10), Vector3(7.4, 4.25, 24.0 + sz), 0.16, 0.50, m_brass, Vector3.ZERO)


func _build_variant_c_optic_maintenance(
	parent: Node3D,
	m_iron: Material,
	m_curb: Material,
	m_brass: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_OpticLockMaintenanceStair"
	parent.add_child(grp)

	# Deployed maintenance stair from Central Island (+4m) up to +8m overhead maintenance deck (24 deg)
	_add_box_mesh(grp, "OpticMaintDeck_P8m", Vector3(16.0, 7.80, 24.0), Vector3(4.0, 0.40, 6.0), Vector3.ZERO, m_iron)
	_add_box_mesh(grp, "OpticMaintCurb", Vector3(16.0, 8.02, 24.0), Vector3(4.04, 0.05, 6.04), Vector3.ZERO, m_curb, false)
	_add_static_box(grp, "Col_OpticMaintDeck", Vector3(16.0, 7.80, 24.0), Vector3(4.0, 0.40, 6.0), Vector3.ZERO)
	for sx: float in [-1.8, 1.8]:
		for sz: float in [-2.6, 2.6]:
			_add_box_mesh(grp, "MaintCol_%d_%d" % [int(sx * 10), int(sz * 10)], Vector3(16.0 + sx, 5.8, 24.0 + sz), Vector3(0.24, 3.8, 0.24), Vector3.ZERO, m_iron)
	_add_static_ramp_between(grp, "Col_OpticStair", Vector3(16.0, 4.0, 12.0), Vector3(16.0, 8.0, 21.0), 1.4, 0.26)
	_add_strut_between(grp, "OpticStairBeam", Vector3(16.0, 3.86, 12.0), Vector3(16.0, 7.86, 21.0), 0.28, 1.35, m_iron)
	_add_strut_between(grp, "OpticStairRail", Vector3(16.7, 5.0, 12.0), Vector3(16.7, 9.0, 21.0), 0.06, 0.06, m_brass)
	_add_box_mesh(grp, "OpticSignalGlobe", Vector3(16.0, 9.4, 24.0), Vector3(0.46, 0.46, 0.46), Vector3.ZERO, m_lamp, false)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
func _add_guard_rail(
	parent: Node3D,
	rname: String,
	p0: Vector3,
	p1: Vector3,
	m_iron: Material,
	m_brass: Material
) -> void:
	var rail_h: float = 1.05
	var length: float = p0.distance_to(p1)
	if length < 0.2:
		return
	var posts: int = maxi(2, int(ceil(length / 3.0)) + 1)
	for i in range(posts):
		var pt := p0.lerp(p1, float(i) / float(posts - 1))
		_add_box_mesh(parent, "%s_P%d" % [rname, i], pt + Vector3(0.0, rail_h * 0.5, 0.0), Vector3(0.08, rail_h, 0.08), Vector3.ZERO, m_iron)
	_add_strut_between(parent, rname + "_Top", p0 + Vector3(0.0, rail_h, 0.0), p1 + Vector3(0.0, rail_h, 0.0), 0.06, 0.07, m_brass)
	_add_strut_between(parent, rname + "_Mid", p0 + Vector3(0.0, rail_h * 0.52, 0.0), p1 + Vector3(0.0, rail_h * 0.52, 0.0), 0.04, 0.04, m_iron)


## Box slab along z (y0..y1, thickness sx at x_c) with one doorway span (DOOR_Z0..DOOR_Z1) that keeps only the
## lintel above DOOR_CLEAR_Y; every piece gets matching mesh + collision.
## Refuge niche clear height under the upper haunch: 1.55m (> player capsule 1.38m), so the recess strip beside the
## trackside curb is real, walkable floor instead of a 1.3m crawl-space the navmesh and the capsule disagree about.
const REFUGE_CLEAR_H: float = 1.55
const DOOR_Z0: float = 4.5
const DOOR_Z1: float = 6.3
const DOOR_CLEAR_Y: float = 2.3

func _add_slab_with_doorway(parent: Node3D, base: String, x_c: float, y0: float, y1: float, sx: float, z0: float, z1: float, mat: Material) -> void:
	var pieces: Array[Dictionary] = [
		{"tag": "N", "za": z0, "zb": DOOR_Z0, "ya": y0},
		{"tag": "Lintel", "za": DOOR_Z0, "zb": DOOR_Z1, "ya": maxf(y0, DOOR_CLEAR_Y)},
		{"tag": "S", "za": DOOR_Z1, "zb": z1, "ya": y0},
	]
	for pc in pieces:
		var ya: float = pc["ya"]
		var za: float = pc["za"]
		var zb: float = pc["zb"]
		var size := Vector3(sx, y1 - ya, zb - za)
		var pos := Vector3(x_c, 0.5 * (ya + y1), 0.5 * (za + zb))
		_add_box_mesh(parent, "%s_%s" % [base, pc["tag"]], pos, size, Vector3.ZERO, mat)
		_add_static_box(parent, "Col_%s_%s" % [base, pc["tag"]], pos, size, Vector3.ZERO)



## Vertical-ended prism (profile in z/y, extruded 'thick' along x) that follows a ramp surface from (z0, y0) to (z1, y1),
## from 0.2m below the surface up to 'height' above it. Mesh and convex collision are built from the same eight points.
func _add_ramp_parapet(parent: Node3D, pname: String, x_c: float, thick: float, z0: float, z1: float, y0: float, y1: float, height: float, mat: Material) -> void:
	var prof: Array[Vector2] = [Vector2(z0, y0 - 0.2), Vector2(z1, y1 - 0.2), Vector2(z1, y1 + height), Vector2(z0, y0 + height)]
	var pts := PackedVector3Array()
	for sx in [-0.5, 0.5]:
		for v in prof:
			pts.append(Vector3(x_c + sx * thick, v.y, v.x))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# quads as index lists + outward normal hint
	var quads: Array = [
		[[0, 1, 2, 3], Vector3(-1, 0, 0)],
		[[4, 5, 6, 7], Vector3(1, 0, 0)],
		[[0, 1, 5, 4], Vector3(0, -1, 0)],
		[[3, 2, 6, 7], Vector3(0, 1, 0)],
		[[0, 3, 7, 4], Vector3(0, 0, -1) if z1 > z0 else Vector3(0, 0, 1)],
		[[1, 2, 6, 5], Vector3(0, 0, 1) if z1 > z0 else Vector3(0, 0, -1)],
	]
	for q in quads:
		var ix: Array = q[0]
		var hint: Vector3 = q[1]
		var a: Vector3 = pts[ix[0]]
		var b: Vector3 = pts[ix[1]]
		var c: Vector3 = pts[ix[2]]
		var d: Vector3 = pts[ix[3]]
		var tri_a: Array[Vector3] = [a, b, c]
		var tri_b: Array[Vector3] = [a, c, d]
		for tri in [tri_a, tri_b]:
			var nrm: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0])
			if nrm.dot(hint) < 0.0:
				tri = [tri[0], tri[2], tri[1]]
			for vtx in tri:
				st.add_vertex(vtx)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = pname
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	var sb := StaticBody3D.new()
	sb.name = "Col_" + pname
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var shp := ConvexPolygonShape3D.new()
	shp.points = pts
	cs.shape = shp
	sb.add_child(cs)
	parent.add_child(sb)


func _add_box_mesh(
	parent: Node3D,
	bname: String,
	pos: Vector3,
	sz: Vector3,
	rot: Vector3,
	mat: Material,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = bname
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_cyl_mesh(
	parent: Node3D,
	cname: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot: Vector3
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = cname
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	mi.mesh = cm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	parent.add_child(mi)
	return mi


func _add_strut_between(
	parent: Node3D,
	sname: String,
	p0: Vector3,
	p1: Vector3,
	thick_y: float,
	thick_x: float,
	mat: Material
) -> MeshInstance3D:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.001:
		return null
	var mi := MeshInstance3D.new()
	mi.name = sname
	var bm := BoxMesh.new()
	bm.size = Vector3(thick_x, thick_y, length)
	mi.mesh = bm
	mi.material_override = mat
	mi.position = 0.5 * (p0 + p1)
	var dir := diff / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	mi.basis = Basis.looking_at(dir, up)
	parent.add_child(mi)
	return mi


func _add_static_box(
	parent: Node3D,
	cname: String,
	pos: Vector3,
	sz: Vector3,
	rot: Vector3
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = pos
	sb.rotation = rot
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func _add_static_ramp_between(
	parent: Node3D,
	cname: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	thickness: float
) -> StaticBody3D:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.001:
		return null
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = 0.5 * (p0 + p1)
	var dir := diff / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	sb.basis = Basis.looking_at(dir, up)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, thickness, length + 0.14)
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb
