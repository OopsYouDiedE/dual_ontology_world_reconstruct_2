@tool
class_name F13CatwalksLiftRampAndBridgesComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F13 · 木构过山车排架空腔（S02-07，48×20×24m）SA-05 复合建筑构件：
## 1) 沿提升坡主脊常驻 24.0 deg（23.96 deg <= 28 deg）无断口护栏木坡道（E0 -> E3 +12m 顶峰制动台）+ 北侧外绕坡道。
## 2) E1(+4m) 波谷检修栈道与横梁走道（衔接 F13_N_E1）、每 12m 设 1.2m 避车安全台、每降 4m 错位布 1.5m 防坠平台。
## 3) E2(+8m) 弯道内侧悬挑木栈道与 2 条中段跨架连桥（衔接 F13_S_E2；变体 C 中该两条连桥断裂塌落，保留外侧绕行坡）。
## 4) E3(+12m) 顶峰制动台与最高横梁（2.6m 跳跨、26mm 日晒发白硬木倒角 + 拆单跨留 1.2m 净口露平木榫）。
## 窄梁视觉 0.45m / 碰撞宽 1.20m + 0.18m 防滑缘，所有可走 StaticBody3D 加入 "walkable" 组，全用 F13Materials，零占位。

const F13Materials := preload("res://levels/liminal_64/batch_02/f13/F13Materials.gd")

@export_enum("A_Canonical", "B_RatchetCartAtT4", "C_JammedCartBrokenCatwalk") var variant_mode: int = 0:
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
		to_plan(Vector3(48.0, 0.0, 24.0)),
		to_plan(Vector3(0.0, 0.0, 24.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F13CatwalksLiftRampAndBridgesRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_dark_pine := F13Materials.asphalt_dark_pine()
	var m_catwalk := F13Materials.gray_pine_catwalk()
	var m_bleached := F13Materials.bleached_hardwood_edge()
	var m_bolt := F13Materials.black_iron_bolt()
	var m_brass := F13Materials.brass_brake_lever()
	var m_plaque := F13Materials.porcelain_zone_plaque()
	var m_boot := F13Materials.concrete_boot_wall()
	var m_redwood := F13Materials.redwood_coaster_car()
	var m_lantern := F13Materials.lantern_warm_glow()
	var m_grease := F13Materials.grease_drop_mark()

	# ── 1. Continuous 24.0 deg lift-hill parallel timber ramp (E0 -> E3) + North outer bypass ramp ──
	_build_lift_hill_and_bypass_ramps(root, m_catwalk, m_dark_pine, m_bleached, m_boot, m_plaque, m_bolt)

	# ── 2. E1 (+4.0m) valley catwalk (connects F13_N_E1) + 12m refuges + 4m staggered 1.5m catch platforms ──
	_build_e1_valley_refuges_and_catches(root, m_catwalk, m_dark_pine, m_bleached, m_bolt, m_lantern)

	# ── 3. E2 (+8.0m) inner curve catwalk (connects F13_S_E2) + 2 mid-span cross-trestle bridges ──
	var bridges_collapsed: bool = (variant_mode == 2)
	_build_e2_curve_and_mid_bridges(root, bridges_collapsed, m_catwalk, m_dark_pine, m_bleached, m_bolt, m_boot)

	# ── 4. E3 (+12.0m) summit brake platform + highest narrow cross-beams (2.6m jump, 0.45m vis / 1.20m col) ──
	_build_e3_summit_and_high_beams(root, m_catwalk, m_dark_pine, m_bleached, m_brass, m_plaque, m_grease, m_boot)

	# ── 5. Variant B docked T4 redwood railcar & gas lanterns ──
	if variant_mode == 1:
		_build_variant_b_t4_cart(root, m_redwood, m_bolt, m_brass, m_lantern)


# ==============================================================================
# 1. CONTINUOUS 24.0 DEG LIFT-HILL RAMP (E0 -> E3) & NORTH OUTER BYPASS RAMP
# ==============================================================================
func _build_lift_hill_and_bypass_ramps(
	parent: Node3D,
	m_catwalk: Material,
	m_dark_pine: Material,
	m_bleached: Material,
	m_boot: Material,
	m_plaque: Material,
	m_bolt: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "LiftHillAndBypassTimberRamps_24deg"
	parent.add_child(grp)

	# Main lift-hill parallel inspection ramp: x = 6.0 -> 33.0 (run = 27.0m), y = 0.0 -> 12.0m
	# Slope = atan2(12.0, 27.0) = 23.96 deg <= 24 deg <= 28 deg!
	_build_long_timber_ramp(grp, "MainLiftRamp_24deg", Vector3(6.0, 0.0, 7.2), Vector3(33.0, 12.0, 7.2), 1.6, m_catwalk, m_dark_pine, m_bleached, m_boot, m_plaque, m_bolt)

	# Outer North perimeter bypass ramp (E3 +12m -> E0 0m): x = 31.0 -> 4.0 (run = 27.0m), z = 2.4
	# Guarantees zero softlock even in Variant C when mid-span bridges collapse!
	_build_long_timber_ramp(grp, "OuterBypassRamp_24deg", Vector3(31.0, 12.0, 2.4), Vector3(4.0, 0.0, 2.4), 1.5, m_catwalk, m_dark_pine, m_bleached, m_boot, m_plaque, m_bolt)
	# Crest track deck (E3, y=+12.0, x 31..36.5, z 1.2..5.2): landing at the head of the bypass ramp (holds crest_deck anchor
	# (32,12,3)); its south edge abuts the summit brake deck (z=5.2) so both ramps meet on the same +12.0 level.
	_add_box_mesh(grp, "CrestTrackDeck", Vector3(33.75, 11.75, 3.2), Vector3(5.5, 0.50, 4.0), Vector3.ZERO, m_catwalk)
	_add_walkable_box(grp, "Col_CrestTrackDeck", Vector3(33.75, 11.75, 3.2), Vector3(5.5, 0.50, 4.0), Vector3.ZERO)
	_add_box_mesh(grp, "CrestTrackDeckEdge", Vector3(33.75, 12.02, 1.32), Vector3(5.5, 0.06, 0.22), Vector3.ZERO, m_bleached, false)


func _build_long_timber_ramp(
	parent: Node3D,
	rname: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	m_catwalk: Material,
	m_dark_pine: Material,
	m_bleached: Material,
	m_boot: Material,
	m_plaque: Material,
	m_bolt: Material
) -> void:
	var rnode := Node3D.new()
	rnode.name = rname
	parent.add_child(rnode)

	# Continuous plank ramp deck + twin heavy timber stringers + handrails + smooth 23.96 deg walkable Clip
	_add_strut_between(rnode, "RampDeck", p0 + Vector3(0.0, -0.14, 0.0), p1 + Vector3(0.0, -0.14, 0.0), 0.28, width, m_catwalk)
	_add_walkable_ramp_between(rnode, "Col_RampClip", p0 + Vector3(0.0, -0.14, 0.0), p1 + Vector3(0.0, -0.14, 0.0), width, 0.28)

	for sz: float in [-width * 0.48, width * 0.48]:
		var tag := "S" if sz > 0.0 else "N"
		_add_strut_between(rnode, "Stringer_%s" % tag, p0 + Vector3(0.0, -0.26, sz), p1 + Vector3(0.0, -0.26, sz), 0.34, 0.14, m_dark_pine)
		_add_strut_between(rnode, "TopRail_%s" % tag, p0 + Vector3(0.0, 1.04, sz), p1 + Vector3(0.0, 1.04, sz), 0.08, 0.08, m_bleached)
		_add_strut_between(rnode, "MidRail_%s" % tag, p0 + Vector3(0.0, 0.54, sz), p1 + Vector3(0.0, 0.54, sz), 0.06, 0.06, m_dark_pine)

	# Grounded 4m-interval timber bents with concrete boots + porcelain zone plaques
	var bents: int = 7
	for i in range(bents):
		var f: float = float(i) / float(bents - 1)
		var pb := p0.lerp(p1, f)
		if pb.y > 0.6:
			var col_h: float = pb.y - 0.28
			for sz: float in [-width * 0.44, width * 0.44]:
				_add_box_mesh(rnode, "BentPost_%d_%s" % [i, "S" if sz > 0 else "N"], Vector3(pb.x, col_h * 0.5, pb.z + sz), Vector3(0.32, col_h, 0.32), Vector3.ZERO, m_dark_pine)
				_add_box_mesh(rnode, "Boot_%d_%s" % [i, "S" if sz > 0 else "N"], Vector3(pb.x, 0.25, pb.z + sz), Vector3(0.55, 0.50, 0.55), Vector3.ZERO, m_boot)
			_add_box_mesh(rnode, "BoltTie_%d" % i, Vector3(pb.x, pb.y - 0.40, pb.z), Vector3(0.18, 0.18, width + 0.16), Vector3.ZERO, m_bolt)
			_add_box_mesh(rnode, "ZonePlaque_%d" % i, Vector3(pb.x, pb.y + 0.72, pb.z + width * 0.52), Vector3(0.42, 0.26, 0.05), Vector3.ZERO, m_plaque, false)


# ==============================================================================
# 2. E1 (+4.0m) VALLEY CATWALK + 12m REFUGES + STAGGERED 1.5m CATCH PLATFORMS
# ==============================================================================
func _build_e1_valley_refuges_and_catches(
	parent: Node3D,
	m_catwalk: Material,
	m_dark_pine: Material,
	m_bleached: Material,
	m_bolt: Material,
	m_lantern: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E1_ValleyCatwalkRefugesAndCatches"
	parent.add_child(grp)

	var y_e1: float = 4.0
	# Main longitudinal valley narrow-beam catwalk (z = 11.8, x: 2.0..46.0)
	# Visual beam 0.45m / walkable BoxShape3D collision width 1.20m + 0.18m anti-slip curb!
	_add_narrow_beam_walkway(grp, "E1_ValleyBeam", Vector3(2.0, y_e1, 11.8), Vector3(46.0, y_e1, 11.8), true, m_catwalk, m_dark_pine, m_bleached)

	# North connector spur bridging to F13_N_E1 port (x = 24.0, z: 0.6..11.8)
	_add_box_mesh(grp, "E1_NorthPortSpur", Vector3(24.0, y_e1 - 0.22, 6.2), Vector3(2.4, 0.44, 11.2), Vector3.ZERO, m_catwalk)
	_add_walkable_box(grp, "Col_E1_NorthPortSpur", Vector3(24.0, y_e1 - 0.22, 6.2), Vector3(2.4, 0.44, 11.2), Vector3.ZERO)
	for zs in [4.0, 8.0]:
		_add_box_mesh(grp, "SpurPostW_%d" % int(zs), Vector3(22.9, 2.0, zs), Vector3(0.32, 3.8, 0.32), Vector3.ZERO, m_dark_pine)
		_add_box_mesh(grp, "SpurPostE_%d" % int(zs), Vector3(25.1, 2.0, zs), Vector3(0.32, 3.8, 0.32), Vector3.ZERO, m_dark_pine)

	# Every 12m (x = 12, 24, 36): 1.2m-wide car-refuge safety platforms along valley catwalk
	for xr in [12.0, 24.0, 36.0]:
		_add_box_mesh(grp, "RefugeBay_%d" % int(xr), Vector3(xr, y_e1 - 0.20, 13.0), Vector3(2.6, 0.40, 1.2), Vector3.ZERO, m_catwalk)
		_add_box_mesh(grp, "RefugeEdge_%d" % int(xr), Vector3(xr, y_e1 + 0.02, 13.52), Vector3(2.64, 0.05, 0.16), Vector3.ZERO, m_bleached, false)
		_add_walkable_box(grp, "Col_RefugeBay_%d" % int(xr), Vector3(xr, y_e1 - 0.20, 13.0), Vector3(2.6, 0.40, 1.2), Vector3.ZERO)
		_add_box_mesh(grp, "RefugeGuardBolt_%d" % int(xr), Vector3(xr - 1.2, y_e1 + 0.55, 13.5), Vector3(0.14, 1.1, 0.14), Vector3.ZERO, m_bolt)
		_add_box_mesh(grp, "RefugeLantern_%d" % int(xr), Vector3(xr, y_e1 + 1.8, 13.4), Vector3(0.24, 0.32, 0.24), Vector3.ZERO, m_lantern, false)

	# Staggered 1.5m-wide anti-fall catch platforms every 4m vertical drop (y = +2.0m, +6.0m, +10.0m)
	var catches: Array[Dictionary] = [
		{"name": "Catch_P2m",  "x": 18.0, "y": 2.0,  "z": 15.2},
		{"name": "Catch_P6m",  "x": 26.0, "y": 6.0,  "z": 15.2},
		{"name": "Catch_P10m", "x": 34.0, "y": 10.0, "z": 15.2},
	]
	for ca in catches:
		var cx: float = float(ca["x"])
		var cy: float = float(ca["y"])
		var cz: float = float(ca["z"])
		var nm: String = String(ca["name"])
		_add_box_mesh(grp, nm + "_Deck", Vector3(cx, cy - 0.20, cz), Vector3(4.8, 0.40, 1.5), Vector3.ZERO, m_catwalk)
		_add_walkable_box(grp, "Col_" + nm, Vector3(cx, cy - 0.20, cz), Vector3(4.8, 0.40, 1.5), Vector3.ZERO)
		# Diagonal timber knee-braces anchored into adjacent trestle bents
		_add_strut_between(grp, nm + "_BraceL", Vector3(cx - 2.2, cy - 1.9, cz + 1.4), Vector3(cx - 2.2, cy - 0.35, cz - 0.6), 0.18, 0.18, m_dark_pine)
		_add_strut_between(grp, nm + "_BraceR", Vector3(cx + 2.2, cy - 1.9, cz + 1.4), Vector3(cx + 2.2, cy - 0.35, cz - 0.6), 0.18, 0.18, m_dark_pine)


# ==============================================================================
# 3. E2 (+8.0m) INNER CURVE CATWALK & 2 MID-SPAN CROSS-TRESTLE BRIDGES
# ==============================================================================
func _build_e2_curve_and_mid_bridges(
	parent: Node3D,
	bridges_collapsed: bool,
	m_catwalk: Material,
	m_dark_pine: Material,
	m_bleached: Material,
	m_bolt: Material,
	m_boot: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E2_InnerCurveCatwalkAndMidBridges"
	parent.add_child(grp)

	var y_e2: float = 8.0
	# South inner curve cantilevered timber catwalk (z = 19.6, x: 4.0..44.0, width = 1.6m)
	_add_box_mesh(grp, "E2_SouthCurveDeck", Vector3(24.0, y_e2 - 0.22, 19.6), Vector3(40.0, 0.44, 1.6), Vector3.ZERO, m_catwalk)
	_add_box_mesh(grp, "E2_SouthCurveEdge", Vector3(24.0, y_e2 + 0.02, 18.88), Vector3(40.0, 0.05, 0.18), Vector3.ZERO, m_bleached, false)
	_add_walkable_box(grp, "Col_E2_SouthCurve", Vector3(24.0, y_e2 - 0.22, 19.6), Vector3(40.0, 0.44, 1.6), Vector3.ZERO)
	# South port apron connecting flush to F13_S_E2 (x = 24.0, z: 19.6..23.4)
	_add_box_mesh(grp, "E2_SouthPortApron", Vector3(24.0, y_e2 - 0.22, 21.5), Vector3(4.0, 0.44, 3.8), Vector3.ZERO, m_catwalk)
	_add_walkable_box(grp, "Col_E2_SouthPortApron", Vector3(24.0, y_e2 - 0.22, 21.5), Vector3(4.0, 0.44, 3.8), Vector3.ZERO)

	# Grounded 8m-interval heavy timber bents supporting E2 curve catwalk down to y = 0.0m
	for xb in [8.0, 16.0, 24.0, 32.0, 40.0]:
		_add_box_mesh(grp, "E2Bent_%d" % int(xb), Vector3(xb, 3.8, 20.2), Vector3(0.38, 7.6, 0.38), Vector3.ZERO, m_dark_pine)
		_add_box_mesh(grp, "E2Boot_%d" % int(xb), Vector3(xb, 0.25, 20.2), Vector3(0.65, 0.50, 0.65), Vector3.ZERO, m_boot)
		_add_strut_between(grp, "E2Knee_%d" % int(xb), Vector3(xb, 6.2, 20.2), Vector3(xb, 7.65, 18.9), 0.18, 0.18, m_dark_pine)

	# 2 Mid-span cross-trestle bridges at x = 24.0 and x = 32.0 (z: 8.0..19.6). The west bridge sits at x=24 because the
	# main lift ramp (z 6.4..8.0) is exactly at +8.0 there, so the bridge deck springs flush from the ramp's south edge.
	# Bridges are 2.4m wide so they pass the 0.54m trestle bent column at z=18 (x = bridge axis) with >0.9m clear each side.
	for x_br in [24.0, 32.0]:
		var tag := "W" if x_br < 28.0 else "E"
		if not bridges_collapsed:
			_add_box_mesh(grp, "MidCrossBridge_%s" % tag, Vector3(x_br, y_e2 - 0.20, 13.8), Vector3(2.4, 0.40, 11.6), Vector3.ZERO, m_catwalk)
			_add_box_mesh(grp, "MidCrossEdge_%s" % tag, Vector3(x_br + 1.12, y_e2 + 0.02, 13.8), Vector3(0.16, 0.05, 11.6), Vector3.ZERO, m_bleached, false)
			_add_walkable_box(grp, "Col_MidCrossBridge_%s" % tag, Vector3(x_br, y_e2 - 0.20, 13.8), Vector3(2.4, 0.40, 11.6), Vector3.ZERO)
			_add_strut_between(grp, "MidBridgeRail_%s" % tag, Vector3(x_br - 1.15, y_e2 + 1.0, 8.2), Vector3(x_br - 1.15, y_e2 + 1.0, 19.4), 0.07, 0.07, m_dark_pine)
			_add_box_mesh(grp, "MidBridgeBolt_%s" % tag, Vector3(x_br, y_e2 - 0.42, 13.8), Vector3(2.5, 0.16, 0.24), Vector3.ZERO, m_bolt)
		else:
			# Variant C: fractured cantilevered stubs + collapsed deck debris on E0 floor!
			_add_box_mesh(grp, "BrokenStubN_%s" % tag, Vector3(x_br, y_e2 - 0.20, 8.6), Vector3(1.4, 0.40, 2.8), Vector3(0.14, 0.0, 0.0), m_dark_pine)
			_add_box_mesh(grp, "BrokenStubS_%s" % tag, Vector3(x_br, y_e2 - 0.20, 18.2), Vector3(1.4, 0.40, 2.8), Vector3(-0.18, 0.0, 0.0), m_dark_pine)
			_add_box_mesh(grp, "FallenDebris_%s" % tag, Vector3(x_br + 0.4, 0.35, 13.4), Vector3(1.8, 0.45, 7.2), Vector3(0.08, 0.22, 0.12), m_catwalk)


# ==============================================================================
# 4. E3 (+12.0m) SUMMIT BRAKE PLATFORM & HIGHEST CROSS-BEAMS (2.6m JUMP)
# ==============================================================================
func _build_e3_summit_and_high_beams(
	parent: Node3D,
	m_catwalk: Material,
	m_dark_pine: Material,
	m_bleached: Material,
	m_brass: Material,
	m_plaque: Material,
	m_grease: Material,
	m_boot: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E3_SummitBrakePlatformAndHighBeams"
	parent.add_child(grp)

	var y_e3: float = 12.0
	# Summit brake deck (x: 33.0..44.0, z: 5.2..11.2, y = +12.0m)
	_add_box_mesh(grp, "SummitBrakeDeck", Vector3(38.5, y_e3 - 0.25, 8.2), Vector3(11.0, 0.50, 6.0), Vector3.ZERO, m_catwalk)
	# 26mm sun-bleached hardwood 45-deg jump edge along South edge (z = 11.2)
	_add_box_mesh(grp, "SummitBleachedEdge", Vector3(38.5, y_e3 + 0.02, 11.10), Vector3(11.0, 0.06, 0.22), Vector3.ZERO, m_bleached, false)
	_add_walkable_box(grp, "Col_SummitBrakeDeck", Vector3(38.5, y_e3 - 0.25, 8.2), Vector3(11.0, 0.50, 6.0), Vector3.ZERO)

	# Grounded heavy corner bents down to E0 (y = 0.0m)
	for cx in [33.5, 43.5]:
		for cz in [5.5, 10.9]:
			_add_box_mesh(grp, "SummitCol_%d_%d" % [int(cx), int(cz)], Vector3(cx, 5.8, cz), Vector3(0.42, 11.6, 0.42), Vector3.ZERO, m_dark_pine)
			_add_box_mesh(grp, "SummitBoot_%d_%d" % [int(cx), int(cz)], Vector3(cx, 0.25, cz), Vector3(0.75, 0.50, 0.75), Vector3.ZERO, m_boot)

	# Railing along South jump edge omitting a single bay (x: 35.4..36.6 -> exact 1.2m clear gap!)
	# Exposing flat wooden tenons (露平木榫) on flanking posts as 0.5s no-yellow-paint wayfinding
	_add_strut_between(grp, "SummitRailL", Vector3(33.2, y_e3 + 1.0, 11.12), Vector3(35.4, y_e3 + 1.0, 11.12), 0.08, 0.08, m_dark_pine)
	_add_strut_between(grp, "SummitRailR", Vector3(36.6, y_e3 + 1.0, 11.12), Vector3(43.8, y_e3 + 1.0, 11.12), 0.08, 0.08, m_dark_pine)
	for xp in [35.4, 36.6]:
		_add_box_mesh(grp, "TenonPost_%d" % int(xp * 10), Vector3(xp, y_e3 + 0.52, 11.12), Vector3(0.14, 1.04, 0.14), Vector3.ZERO, m_dark_pine)
		_add_box_mesh(grp, "ExposedTenon_%d" % int(xp * 10), Vector3(xp, y_e3 + 1.08, 11.12), Vector3(0.08, 0.12, 0.08), Vector3.ZERO, m_bleached, false)

	# Brass brake lever stand & porcelain T4 marker
	_add_box_mesh(grp, "BrakeLeverStand", Vector3(41.5, y_e3 + 0.65, 8.2), Vector3(0.28, 1.30, 0.28), Vector3(0.0, 0.0, 0.25), m_brass)
	_add_box_mesh(grp, "Plaque_T4", Vector3(43.2, y_e3 + 1.4, 6.0), Vector3(0.60, 0.36, 0.06), Vector3.ZERO, m_plaque, false)

	# Highest cross-beams (z: 13.8..19.6 -> exact 2.6m jumpable gap from summit deck z=11.2!)
	# Visual width 0.45m / BoxShape3D walkable collision width 1.20m + 0.18m anti-slip curb!
	for xb in [22.0, 28.0, 36.0]:
		_add_narrow_beam_walkway(grp, "HighCrossBeam_%d" % int(xb), Vector3(xb, y_e3, 13.8), Vector3(xb, y_e3, 19.6), false, m_catwalk, m_dark_pine, m_bleached)
		# Natural axle-grease drop landing mark on beam takeoff/landing end
		_add_box_mesh(grp, "GreaseMark_%d" % int(xb), Vector3(xb, y_e3 + 0.02, 14.3), Vector3(0.36, 0.03, 0.72), Vector3.ZERO, m_grease, false)


# ==============================================================================
# 5. VARIANT B DOCKED T4 REDWOOD RAILCAR
# ==============================================================================
func _build_variant_b_t4_cart(
	parent: Node3D,
	m_redwood: Material,
	m_bolt: Material,
	m_brass: Material,
	m_lantern: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_DockedT4RedwoodCar"
	parent.add_child(grp)

	# Docked 1900 redwood coaster car at T4 summit station (walkable deck step)
	_add_box_mesh(grp, "CarChassis", Vector3(38.0, 12.45, 8.2), Vector3(4.2, 0.45, 2.2), Vector3.ZERO, m_bolt)
	_add_box_mesh(grp, "CarBody", Vector3(38.0, 13.10, 8.2), Vector3(4.0, 0.90, 2.0), Vector3.ZERO, m_redwood)
	_add_box_mesh(grp, "CarBrassRail", Vector3(38.0, 13.62, 8.2), Vector3(4.04, 0.08, 2.04), Vector3.ZERO, m_brass)
	_add_walkable_box(grp, "Col_CarStep", Vector3(38.0, 13.10, 8.2), Vector3(4.0, 0.95, 2.0), Vector3.ZERO)
	_add_box_mesh(grp, "CarHeadLamp", Vector3(35.9, 13.2, 8.2), Vector3(0.22, 0.30, 0.30), Vector3.ZERO, m_lantern, false)


# ==============================================================================
# NARROW BEAM (0.45m VIS / 1.20m COL + 0.18m CURB) & GEOMETRY HELPERS
# ==============================================================================
func _add_narrow_beam_walkway(
	parent: Node3D,
	bname: String,
	p0: Vector3,
	p1: Vector3,
	along_x: bool,
	m_catwalk: Material,
	m_dark_pine: Material,
	m_bleached: Material
) -> void:
	var length: float = p0.distance_to(p1)
	var pm := 0.5 * (p0 + p1)
	var vis_w: float = 0.45
	var col_w: float = 1.20
	var vis_sz := Vector3(length, 0.34, vis_w) if along_x else Vector3(vis_w, 0.34, length)
	var edge_sz := Vector3(length, 0.05, vis_w + 0.04) if along_x else Vector3(vis_w + 0.04, 0.05, length)
	var col_sz := Vector3(length, 0.36, col_w) if along_x else Vector3(col_w, 0.36, length)
	var curb_sz := Vector3(length, 0.18, 0.10) if along_x else Vector3(0.10, 0.18, length)
	var curb_off := Vector3(0.0, 0.09, 0.54) if along_x else Vector3(0.54, 0.09, 0.0)

	_add_box_mesh(parent, bname + "_Vis", pm + Vector3(0.0, -0.17, 0.0), vis_sz, Vector3.ZERO, m_catwalk)
	_add_box_mesh(parent, bname + "_Cap", pm + Vector3(0.0, 0.02, 0.0), edge_sz, Vector3.ZERO, m_bleached, false)
	_add_walkable_box(parent, "Col_" + bname, pm + Vector3(0.0, -0.18, 0.0), col_sz, Vector3.ZERO)
	# Twin 0.18m anti-slip edge curbs
	_add_static_box(parent, "Col_" + bname + "_CurbA", pm + curb_off, curb_sz, Vector3.ZERO)
	_add_static_box(parent, "Col_" + bname + "_CurbB", pm - curb_off, curb_sz, Vector3.ZERO)
	# Under-slung timber knee-strut support
	_add_box_mesh(parent, bname + "_SubTimber", pm + Vector3(0.0, -0.44, 0.0), Vector3(length * 0.9, 0.22, 0.32) if along_x else Vector3(0.32, 0.22, length * 0.9), Vector3.ZERO, m_dark_pine)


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


func _add_static_box(parent: Node3D, cname: String, pos: Vector3, sz: Vector3, rot: Vector3) -> StaticBody3D:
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


func _add_walkable_box(parent: Node3D, cname: String, pos: Vector3, sz: Vector3, rot: Vector3) -> StaticBody3D:
	var sb := _add_static_box(parent, cname, pos, sz, rot)
	sb.add_to_group(&"walkable")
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
