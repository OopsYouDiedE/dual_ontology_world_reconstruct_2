@tool
class_name F19CatwalksWindBracingAndStairsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F19 · 双层抛物线铁拱桥（S01-06，48×24×16m）SA-05 复合建筑构件：
## 1) E2(+8m) 拱腹水平拉杆猫道网（视觉 0.60m / 碰撞宽 1.20m，与 E0 下桥面构成双层防跌落接落网，
##    中跨 x:20..28 设铸钢梳齿伸缩缝精准对接 D2 升降段）。
## 2) E1(+4m) 拱肋间横向风撑跨跳梁（视觉 0.60m / 碰撞 1.20m，精确 2.5m 跳跨，桥栏留 1.4m 拱背检修缺口 +
##    32mm 亮钢倒角 + 铁锈暗渍路标）。
## 3) 东西两岸桥塔内常驻 22.0 deg（<= 28 deg 平滑 Clip）钢构折返坡道（贯通 E-1 <-> E3 全高防软锁闭环）。
## 所有可走 StaticBody3D 加入 "walkable" 组，全用 F19Materials 材质，零占位。

const F19Materials := preload("res://levels/liminal_64/batch_03/f19/F19Materials.gd")

@export_enum("A_Canonical", "B_MidSpanLiftedD2", "C_ResonanceSnappedHangers") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [variant_mode]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(48.0, 0.0, 0.0)),
		to_plan(Vector3(48.0, 0.0, 16.0)),
		to_plan(Vector3(0.0, 0.0, 16.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F19CatwalksWindBracingAndStairsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_iron := F19Materials.dark_wrought_iron()
	var m_granite := F19Materials.dark_granite_abutment()
	var m_deck := F19Materials.flagstone_deck()
	var m_edge := F19Materials.pale_curb_steel_edge()
	var m_brass := F19Materials.brass_signal_gate()
	var m_comb := F19Materials.cast_steel_comb_joint()
	var m_lamp := F19Materials.bridge_gaslamp_glow()
	var m_rust := F19Materials.rust_drip_stain()

	# ── 1. E2 (+8.0m) arch-belly horizontal tie-rod catwalk net & D2 docking frame ──
	_build_e2_arch_belly_catwalk_net(root, m_iron, m_edge, m_comb, m_brass, m_lamp)

	# ── 2. E1 (+4.0m) inter-rib transverse wind-bracing jump beams (2.5m jump + 1.4m arch-back gap) ──
	_build_e1_wind_bracing_jumps(root, m_iron, m_edge, m_rust)

	# ── 3. West & East stone abutment towers permanent 22.0 deg steel switchback ramps (E-1 -> E3) ──
	_build_abutment_tower_22deg_ramps(root, m_deck, m_iron, m_granite, m_edge, m_brass)

	# ── 4. Variant B & C architectural additions ──
	if variant_mode == 1:
		_build_variant_b_d2_lifted_deck(root, m_deck, m_iron, m_comb, m_brass)
	elif variant_mode == 2:
		_build_variant_c_snapped_hangers(root, m_iron, m_edge, m_deck)


# ==============================================================================
# 1. E2 (+8.0m) ARCH-BELLY HORIZONTAL TIE-ROD CATWALK NET (0.60m VIS / 1.20m COL)
# ==============================================================================
func _build_e2_arch_belly_catwalk_net(
	parent: Node3D,
	m_iron: Material,
	m_edge: Material,
	m_comb: Material,
	m_brass: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E2_ArchBellyCatwalkNet_P8m"
	parent.add_child(grp)

	var y_e2: float = 8.0
	var vis_w: float = 0.60
	var col_w: float = 1.20

	# Twin longitudinal arch-belly catwalks along North (z = 3.2) & South (z = 12.8) ribs (x: 8.0..40.0)
	for sz in [3.2, 12.8]:
		var tag := "N" if sz < 8.0 else "S"
		_add_box_mesh(grp, "BellyLong_%s" % tag, Vector3(24.0, y_e2 - 0.16, sz), Vector3(32.0, 0.32, vis_w), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "BellyEdge_%s" % tag, Vector3(24.0, y_e2 + 0.02, sz), Vector3(32.0, 0.05, vis_w + 0.04), Vector3.ZERO, m_edge, false)
		_add_walkable_box(grp, "Col_BellyLong_%s" % tag, Vector3(24.0, y_e2 - 0.16, sz), Vector3(32.0, 0.34, col_w), Vector3.ZERO)
		# Vertical suspension hangers up to E3 (+12.0m) upper deck every 4.0m
		for xh in [12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0]:
			_add_box_mesh(grp, "Hanger_%s_%d" % [tag, int(xh)], Vector3(xh, 10.0, sz), Vector3(0.14, 4.0, 0.14), Vector3.ZERO, m_iron)

	# Transverse tie-rod cross-catwalks framing central D2 docking bay (x = 12, 16, 20, 28, 32, 36)
	for xt in [12.0, 16.0, 20.0, 28.0, 32.0, 36.0]:
		_add_box_mesh(grp, "BellyCross_%d" % int(xt), Vector3(xt, y_e2 - 0.16, 8.0), Vector3(vis_w, 0.32, 9.6), Vector3.ZERO, m_iron)
		_add_walkable_box(grp, "Col_BellyCross_%d" % int(xt), Vector3(xt, y_e2 - 0.16, 8.0), Vector3(col_w, 0.34, 9.6), Vector3.ZERO)

	# Cast-steel comb expansion joints framing D2 lift-deck docking edges (x = 20.0 & x = 28.0)
	_add_box_mesh(grp, "D2CombJoint_W", Vector3(20.25, y_e2 + 0.02, 8.0), Vector3(0.32, 0.06, 8.4), Vector3.ZERO, m_comb, false)
	_add_box_mesh(grp, "D2CombJoint_E", Vector3(27.75, y_e2 + 0.02, 8.0), Vector3(0.32, 0.06, 8.4), Vector3.ZERO, m_comb, false)

	# Overhead brass steam main pipe beneath E3 (+11.2m) & 2500K gas lanterns
	_add_box_mesh(grp, "UpperBellySteamMain", Vector3(24.0, 11.2, 8.0), Vector3(36.0, 0.28, 0.28), Vector3.ZERO, m_brass)
	for xl in [14.0, 24.0, 34.0]:
		_add_box_mesh(grp, "BellyLamp_%d" % int(xl), Vector3(xl, 10.6, 8.0), Vector3(0.28, 0.36, 0.28), Vector3.ZERO, m_lamp, false)


# ==============================================================================
# 2. E1 (+4.0m) INTER-RIB WIND-BRACING JUMP BEAMS (2.5m JUMP + 1.4m RAIL GAP)
# ==============================================================================
func _build_e1_wind_bracing_jumps(
	parent: Node3D,
	m_iron: Material,
	m_edge: Material,
	m_rust: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E1_WindBracingJumpBeams_P4m"
	parent.add_child(grp)

	var y_e1: float = 4.0
	var vis_w: float = 0.60
	var col_w: float = 1.20

	# At x = 12, 16, 32, 36: opposing cantilevered wind-bracing beams leaving exact 2.5m gap (z: 6.75..9.25)!
	for xw in [12.0, 16.0, 32.0, 36.0]:
		# North spur: z: 2.6 .. 6.75 (length 4.15m)
		_add_box_mesh(grp, "WindBeamN_%d" % int(xw), Vector3(xw, y_e1 - 0.16, 4.675), Vector3(vis_w, 0.32, 4.15), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "WindTipN_%d" % int(xw), Vector3(xw, y_e1 + 0.02, 6.63), Vector3(vis_w + 0.06, 0.06, 0.24), Vector3.ZERO, m_edge, false)
		_add_walkable_box(grp, "Col_WindBeamN_%d" % int(xw), Vector3(xw, y_e1 - 0.16, 4.675), Vector3(col_w, 0.34, 4.15), Vector3.ZERO)
		_add_strut_between(grp, "WindBraceN_%d" % int(xw), Vector3(xw, y_e1 - 1.8, 2.6), Vector3(xw, y_e1 - 0.30, 5.4), 0.16, 0.16, m_iron)

		# South spur: z: 9.25 .. 13.4 (length 4.15m)
		_add_box_mesh(grp, "WindBeamS_%d" % int(xw), Vector3(xw, y_e1 - 0.16, 11.325), Vector3(vis_w, 0.32, 4.15), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "WindTipS_%d" % int(xw), Vector3(xw, y_e1 + 0.02, 9.37), Vector3(vis_w + 0.06, 0.06, 0.24), Vector3.ZERO, m_edge, false)
		_add_walkable_box(grp, "Col_WindBeamS_%d" % int(xw), Vector3(xw, y_e1 - 0.16, 11.325), Vector3(col_w, 0.34, 4.15), Vector3.ZERO)
		_add_strut_between(grp, "WindBraceS_%d" % int(xw), Vector3(xw, y_e1 - 1.8, 13.4), Vector3(xw, y_e1 - 0.30, 10.6), 0.16, 0.16, m_iron)

		# Vertical rust drip stain cue along arch rib guiding player toward arch-back access
		_add_box_mesh(grp, "RustCue_%d" % int(xw), Vector3(xw, y_e1 + 1.4, 2.55), Vector3(0.32, 2.6, 0.05), Vector3.ZERO, m_rust, false)

	# Lower-deck arch-back inspection rail leaving explicit 1.4m gap at x: 11.3..12.7 & x: 35.3..36.7
	_add_strut_between(grp, "DeckRailMid", Vector3(12.7, 1.02, 2.65), Vector3(35.3, 1.02, 2.65), 0.07, 0.07, m_iron)
	for xp in [11.3, 12.7, 35.3, 36.7]:
		_add_box_mesh(grp, "GapPost_%d" % int(xp * 10), Vector3(xp, 0.52, 2.65), Vector3(0.10, 1.04, 0.10), Vector3.ZERO, m_edge)


# ==============================================================================
# 3. WEST & EAST ABUTMENT TOWERS PERMANENT 22.0 DEG STEEL SWITCHBACK RAMPS
# ==============================================================================
func _build_abutment_tower_22deg_ramps(
	parent: Node3D,
	m_deck: Material,
	m_iron: Material,
	m_granite: Material,
	m_edge: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "AbutmentTowerSteelSwitchbacks_22deg"
	parent.add_child(grp)

	# West tower (x = 4.0) & East tower (x = 44.0):
	# Each 4.0m story has horizontal run = 9.90m (z: 3.05 <-> 12.95) -> atan2(4.0, 9.90) = 22.00 deg <= 28 deg!
	for is_west in [true, false]:
		var tag := "WestTower" if is_west else "EastTower"
		var tnode := Node3D.new()
		tnode.name = tag
		grp.add_child(tnode)
		var xt: float = 4.0 if is_west else 44.0

		var y_tiers: Array[float] = [-4.0, 0.0, 4.0, 8.0]
		for ti in range(y_tiers.size()):
			var y0: float = y_tiers[ti]
			var y1: float = y0 + 4.0
			var za: float = 3.05 if ti % 2 == 0 else 12.95
			var zb: float = 12.95 if ti % 2 == 0 else 3.05
			var p0 := Vector3(xt, y0, za)
			var p1 := Vector3(xt, y1, zb)

			_add_strut_between(tnode, "RampDeck_%d" % ti, p0 + Vector3(0.0, -0.15, 0.0), p1 + Vector3(0.0, -0.15, 0.0), 0.30, 1.4, m_deck)
			_add_strut_between(tnode, "RampStringer_%d" % ti, p0 + Vector3(0.68, -0.22, 0.0), p1 + Vector3(0.68, -0.22, 0.0), 0.32, 0.10, m_iron)
			_add_strut_between(tnode, "RampRail_%d" % ti, p0 + Vector3(0.68, 1.00, 0.0), p1 + Vector3(0.68, 1.00, 0.0), 0.06, 0.06, m_brass)
			_add_walkable_ramp_between(tnode, "Col_TowerRamp_%d" % ti, p0 + Vector3(0.0, -0.15, 0.0), p1 + Vector3(0.0, -0.15, 0.0), 1.4, 0.30)

			# Solid granite landing at each floor tier
			_add_box_mesh(tnode, "Land_%d" % ti, Vector3(xt, y1 - 0.25, zb), Vector3(2.4, 0.50, 2.2), Vector3.ZERO, m_granite)
			_add_box_mesh(tnode, "LandEdge_%d" % ti, Vector3(xt, y1 + 0.02, zb), Vector3(2.44, 0.05, 0.20), Vector3.ZERO, m_edge, false)
			_add_walkable_box(tnode, "Col_Land_%d" % ti, Vector3(xt, y1 - 0.25, zb), Vector3(2.4, 0.50, 2.2), Vector3.ZERO)


# ==============================================================================
# 4. VARIANT B & C STRUCTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_d2_lifted_deck(
	parent: Node3D,
	m_deck: Material,
	m_iron: Material,
	m_comb: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_MidSpanLiftedD2"
	parent.add_child(grp)

	# 8x8m lower mid-span lift deck docked flush at E2 (+8.0m) uniting arch-belly catwalk net
	_add_box_mesh(grp, "LiftedDeckD2_Slab", Vector3(24.0, 7.65, 8.0), Vector3(7.6, 0.70, 8.4), Vector3.ZERO, m_deck)
	_add_box_mesh(grp, "LiftedDeckD2_Box", Vector3(24.0, 7.10, 8.0), Vector3(7.4, 0.45, 8.0), Vector3.ZERO, m_iron)
	_add_box_mesh(grp, "LiftedDeckD2_Seam", Vector3(20.2, 8.02, 8.0), Vector3(0.28, 0.05, 8.4), Vector3.ZERO, m_comb, false)
	_add_box_mesh(grp, "TopLimitValveBrass", Vector3(24.0, 9.2, 3.6), Vector3(0.45, 1.4, 0.45), Vector3.ZERO, m_brass)
	_add_walkable_box(grp, "Col_LiftedDeckD2", Vector3(24.0, 7.65, 8.0), Vector3(7.6, 0.70, 8.4), Vector3.ZERO)


func _build_variant_c_snapped_hangers(
	parent: Node3D,
	m_iron: Material,
	m_edge: Material,
	m_deck: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_ResonanceSnappedHangers"
	parent.add_child(grp)

	# Two snapped central hanger rods dangling obliquely + tilted lower-deck breach
	_add_box_mesh(grp, "SnappedHangerN", Vector3(24.0, 6.2, 3.2), Vector3(0.18, 5.4, 0.18), Vector3(0.18, 0.0, 0.28), m_iron)
	_add_box_mesh(grp, "SnappedHangerS", Vector3(24.0, 6.2, 12.8), Vector3(0.18, 5.4, 0.18), Vector3(-0.22, 0.0, -0.24), m_iron)
	_add_box_mesh(grp, "WarpedLowerDeckStub", Vector3(24.0, -0.6, 8.0), Vector3(6.8, 0.65, 8.0), Vector3(0.14, 0.0, -0.18), m_deck)
	# Dislodged E3 tollhouse roof maintenance ramp (+12m -> +15.2m)
	_add_strut_between(grp, "TollhouseRoofRamp", Vector3(26.0, 11.85, 8.0), Vector3(33.2, 15.05, 8.0), 0.30, 1.20, m_edge)
	_add_walkable_ramp_between(grp, "Col_TollhouseRoofRamp", Vector3(26.0, 11.85, 8.0), Vector3(33.2, 15.05, 8.0), 1.20, 0.30)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
func _add_box_mesh(parent: Node3D, bname: String, pos: Vector3, sz: Vector3, rot: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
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


func _add_strut_between(parent: Node3D, sname: String, p0: Vector3, p1: Vector3, thick_y: float, thick_x: float, mat: Material) -> MeshInstance3D:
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


func _add_walkable_box(parent: Node3D, cname: String, pos: Vector3, sz: Vector3, rot: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = pos
	sb.rotation = rot
	sb.add_to_group(&"walkable")
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func _add_walkable_ramp_between(parent: Node3D, cname: String, p0: Vector3, p1: Vector3, width: float, thickness: float) -> StaticBody3D:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.001:
		return null
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = 0.5 * (p0 + p1)
	sb.add_to_group(&"walkable")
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
