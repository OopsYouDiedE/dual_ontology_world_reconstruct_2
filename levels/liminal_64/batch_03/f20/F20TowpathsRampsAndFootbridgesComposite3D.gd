@tool
class_name F20TowpathsRampsAndFootbridgesComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F20 · 巴顿平旋渡槽与安德顿升船机（S05-10，28×20×44m）SA-05 复合建筑构件：
## 1) 升船机东岸南北两翼（X:21.0..23.5）常驻静态 24.0 deg（23.96 deg <= 28 deg）折返坡，贯通 E0 -> E3。
## 2) 中央回转控制岛塔钢坡（E2 -> E0 环岛折返）与 E2 -> E3 控制塔顶廊旋转检修钢梯。
## 3) 上运河闸门外（Z=16.0m, Y=+8.0m）常驻固定铸铁人行拱桥，渡槽任意转角零软锁。
## 4) 东西两岸 E0 纤道 16 deg 缓坡、20 deg 登岸石坡、1.5m 链口锻铁护栏、纤绳磨白亮槽与水苔白碱标线。
## 所有可走 StaticBody3D 加入 "walkable" 组，全用 F20Materials 材质，零占位。

const F20Materials := preload("res://levels/liminal_64/batch_03/f20/F20Materials.gd")

const ISLAND_CENTER: Vector3 = Vector3(14.0, 0.0, 22.0)

@export_enum("A_Canonical", "B_SwungOpenSW1", "C_Jammed45HalfSwing") var variant_mode: int = 0:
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
		to_plan(Vector3(28.0, 0.0, 0.0)),
		to_plan(Vector3(28.0, 0.0, 44.0)),
		to_plan(Vector3(0.0, 0.0, 44.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F20TowpathsRampsAndFootbridgesRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_iron := F20Materials.asphalt_cast_iron()
	var m_brick := F20Materials.wet_brick_pier()
	var m_towpath := F20Materials.granite_towpath()
	var m_coping := F20Materials.pale_coping_steel_edge()
	var m_brass := F20Materials.brass_lever_and_gauge()
	var m_gauge := F20Materials.porcelain_water_gauge()
	var m_gasket := F20Materials.rubber_seal_gasket()
	var m_lamp := F20Materials.tower_gaslamp_glow()
	var m_lime := F20Materials.lime_waterline_stain()

	# ── 1. Anderton boat-lift twin-wing permanent 24.0 deg switchback ramps (X: 21.0..23.5, E0 -> E3) ──
	_build_boatlift_twin_wing_ramps(root, m_towpath, m_iron, m_coping, m_brass)

	# ── 2. Central pivot control island steel ramps (E2 -> E0) & E2 -> E3 helical tower stair ──
	_build_pivot_island_ramps_and_tower_stair(root, m_iron, m_brick, m_coping, m_brass, m_gauge)

	# ── 3. Permanent fixed cast-iron pedestrian arch footbridge at Z=16.0m, Y=E2(+8.0m) ──
	_build_fixed_pedestrian_arch_footbridge(root, m_iron, m_towpath, m_coping, m_brass)

	# ── 4. E0 towpaths 16 deg gentle ramps, 20 deg climb-out ramps, 1.5m chain-gate rails & lime stains ──
	_build_towpaths_chain_rails_and_cues(root, m_towpath, m_iron, m_coping, m_lime, m_gauge)

	# ── 5. Variant B & C architectural additions ──
	if variant_mode == 1:
		_build_variant_b_swung_open_sw1(root, m_iron, m_gasket, m_lamp, m_coping)
	elif variant_mode == 2:
		_build_variant_c_jammed_45_half_swing(root, m_iron, m_brass, m_lamp, m_coping)


# ==============================================================================
# 1. BOAT-LIFT TWIN-WING PERMANENT 24.0 DEG SWITCHBACK RAMPS (E0 -> E3)
# ==============================================================================
func _build_boatlift_twin_wing_ramps(
	parent: Node3D,
	m_towpath: Material,
	m_iron: Material,
	m_coping: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "BoatLiftTwinWingRamps_24deg"
	parent.add_child(grp)

	# East bank X in [21.0..23.5] (x_mid = 22.25, width = 1.6m), clear of central caisson shaft (Z: 17..27)
	# Each 4.0m story: run = 9.0m -> atan2(4.0, 9.0) = 23.96 deg <= 24 deg <= 28 deg!
	var wings: Array[Dictionary] = [
		{"name": "LiftWing_North", "za": 6.0,  "zb": 15.0},
		{"name": "LiftWing_South", "za": 38.0, "zb": 29.0},
	]
	for wg in wings:
		var wnode := Node3D.new()
		wnode.name = String(wg["name"])
		grp.add_child(wnode)
		var xr: float = 22.25
		var za: float = float(wg["za"])
		var zb: float = float(wg["zb"])
		var rw: float = 1.6

		for ti in range(3):  # E0(0)->E1(4), E1(4)->E2(8), E2(8)->E3(12)
			var y0: float = float(ti) * 4.0
			var y1: float = y0 + 4.0
			var p0 := Vector3(xr, y0, za if ti % 2 == 0 else zb)
			var p1 := Vector3(xr, y1, zb if ti % 2 == 0 else za)

			_add_strut_between(wnode, "Deck_%d" % ti, p0 + Vector3(0.0, -0.16, 0.0), p1 + Vector3(0.0, -0.16, 0.0), 0.32, rw, m_towpath)
			_add_strut_between(wnode, "StringerW_%d" % ti, p0 + Vector3(-0.78, -0.22, 0.0), p1 + Vector3(-0.78, -0.22, 0.0), 0.34, 0.10, m_iron)
			_add_strut_between(wnode, "StringerE_%d" % ti, p0 + Vector3(0.78, -0.22, 0.0), p1 + Vector3(0.78, -0.22, 0.0), 0.34, 0.10, m_iron)
			_add_strut_between(wnode, "RailW_%d" % ti, p0 + Vector3(-0.78, 1.02, 0.0), p1 + Vector3(-0.78, 1.02, 0.0), 0.06, 0.06, m_iron)
			_add_strut_between(wnode, "RailE_%d" % ti, p0 + Vector3(0.78, 1.02, 0.0), p1 + Vector3(0.78, 1.02, 0.0), 0.06, 0.06, m_brass)
			_add_walkable_ramp_between(wnode, "Col_WingRamp_%d" % ti, p0 + Vector3(0.0, -0.16, 0.0), p1 + Vector3(0.0, -0.16, 0.0), rw, 0.32)

			# Grounded iron support columns & landings at each tier
			_add_box_mesh(wnode, "Land_%d" % ti, Vector3(xr, y1 - 0.24, p1.z), Vector3(2.4, 0.48, 2.0), Vector3.ZERO, m_towpath)
			_add_box_mesh(wnode, "LandEdge_%d" % ti, Vector3(xr - 1.12, y1 + 0.02, p1.z), Vector3(0.18, 0.05, 2.04), Vector3.ZERO, m_coping, false)
			_add_walkable_box(wnode, "Col_Land_%d" % ti, Vector3(xr, y1 - 0.24, p1.z), Vector3(2.4, 0.48, 2.0), Vector3.ZERO)
			_add_box_mesh(wnode, "SupportCol_%d" % ti, Vector3(xr - 0.9, y1 * 0.5 - 0.25, p1.z), Vector3(0.24, y1 - 0.5, 0.24), Vector3.ZERO, m_iron)


# ==============================================================================
# 2. CENTRAL PIVOT CONTROL ISLAND STEEL RAMPS (E2->E0) & TOWER HELICAL STAIR (E2->E3)
# ==============================================================================
func _build_pivot_island_ramps_and_tower_stair(
	parent: Node3D,
	m_iron: Material,
	m_brick: Material,
	m_coping: Material,
	m_brass: Material,
	m_gauge: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "PivotIslandRampsAndControlTowerStair"
	parent.add_child(grp)

	# Two 22.6 deg steel ramp legs wrapping West & South flanks of 8x8m pivot island (E2 +8m -> E1 +4m -> E0 0m)
	# Each leg: dy = 4.0m, run = 9.6m -> atan2(4.0, 9.6) = 22.62 deg <= 28 deg!
	var p_e2 := Vector3(9.4, 8.0, 17.2)
	var p_e1 := Vector3(9.4, 4.0, 26.8)
	var p_e0 := Vector3(19.0, 0.0, 26.8)

	_add_strut_between(grp, "IslandRamp_E2_E1", p_e2 + Vector3(0.0, -0.15, 0.0), p_e1 + Vector3(0.0, -0.15, 0.0), 0.30, 1.3, m_iron)
	_add_strut_between(grp, "IslandRail_E2_E1", p_e2 + Vector3(-0.60, 1.00, 0.0), p_e1 + Vector3(-0.60, 1.00, 0.0), 0.06, 0.06, m_brass)
	_add_walkable_ramp_between(grp, "Col_IslandRamp_E2_E1", p_e2 + Vector3(0.0, -0.15, 0.0), p_e1 + Vector3(0.0, -0.15, 0.0), 1.3, 0.30)

	_add_box_mesh(grp, "IslandMidLand_E1", Vector3(9.4, 3.78, 26.8), Vector3(2.0, 0.44, 2.0), Vector3.ZERO, m_brick)
	_add_walkable_box(grp, "Col_IslandMidLand_E1", Vector3(9.4, 3.78, 26.8), Vector3(2.0, 0.44, 2.0), Vector3.ZERO)

	_add_strut_between(grp, "IslandRamp_E1_E0", p_e1 + Vector3(0.0, -0.15, 0.0), p_e0 + Vector3(0.0, -0.15, 0.0), 0.30, 1.3, m_iron)
	_add_strut_between(grp, "IslandRail_E1_E0", p_e1 + Vector3(0.0, 1.00, 0.60), p_e0 + Vector3(0.0, 1.00, 0.60), 0.06, 0.06, m_brass)
	_add_walkable_ramp_between(grp, "Col_IslandRamp_E1_E0", p_e1 + Vector3(0.0, -0.15, 0.0), p_e0 + Vector3(0.0, -0.15, 0.0), 1.3, 0.30)

	# Helical steel maintenance stair wrapping central control tower (E2 +8m -> E3 +12m, 12.8 deg <= 28 deg!)
	var segs: int = 12
	var d_a: float = TAU / float(segs)
	var r_in: float = 2.1
	var r_out: float = 3.3
	var r_mid: float = 2.7
	var dy: float = 4.0 / float(segs)
	for s in range(segs):
		var a0: float = float(s) * d_a
		var a1: float = float(s + 1) * d_a
		var y0: float = 8.0 + float(s) * dy
		var y1: float = 8.0 + float(s + 1) * dy
		var sm := _make_helical_prism(r_in, r_out, a0, a1, y0 - 0.30, y0, y1 - 0.30, y1)
		_add_mesh_node(grp, "TowerHelix_%02d" % s, sm, ISLAND_CENTER, Vector3.ZERO, m_iron, true)
		var q0 := ISLAND_CENTER + Vector3(cos(a0) * r_mid, y0 - 0.15, sin(a0) * r_mid)
		var q1 := ISLAND_CENTER + Vector3(cos(a1) * r_mid, y1 - 0.15, sin(a1) * r_mid)
		_add_walkable_ramp_between(grp, "Col_TowerHelix_%02d" % s, q0, q1, 1.2, 0.30)
		_add_strut_between(grp, "TowerHelixRail_%02d" % s, ISLAND_CENTER + Vector3(cos(a0) * r_out, y0 + 1.0, sin(a0) * r_out), ISLAND_CENTER + Vector3(cos(a1) * r_out, y1 + 1.0, sin(a1) * r_out), 0.05, 0.06, m_brass)

	# E3 (+12.0m) control tower top ring gallery & porcelain dial gauge
	for i in range(segs):
		var a0: float = float(i) * d_a
		var a1: float = float(i + 1) * d_a
		var am: float = 0.5 * (a0 + a1)
		var rm := _make_helical_prism(2.1, 3.6, a0, a1, 11.60, 12.0, 11.60, 12.0)
		_add_mesh_node(grp, "TowerTopRing_%02d" % i, rm, ISLAND_CENTER, Vector3.ZERO, m_iron, true)
		var chord: float = 2.0 * 2.85 * sin(d_a * 0.5) * 1.05
		_add_walkable_box(grp, "Col_TowerTop_%02d" % i, ISLAND_CENTER + Vector3(cos(am) * 2.85, 11.80, sin(am) * 2.85), Vector3(1.5, 0.40, chord), Vector3(0.0, -am, 0.0))
	_add_box_mesh(grp, "TowerTopCoping", ISLAND_CENTER + Vector3(0.0, 12.02, -3.5), Vector3(1.8, 0.05, 0.20), Vector3.ZERO, m_coping, false)
	_add_box_mesh(grp, "TowerDegreeGauge", ISLAND_CENTER + Vector3(0.0, 13.0, -2.2), Vector3(0.90, 0.45, 0.08), Vector3.ZERO, m_gauge, false)


# ==============================================================================
# 3. PERMANENT FIXED CAST-IRON PEDESTRIAN ARCH FOOTBRIDGE (Z=16.0m, Y=E2 +8.0m)
# ==============================================================================
func _build_fixed_pedestrian_arch_footbridge(
	parent: Node3D,
	m_iron: Material,
	m_towpath: Material,
	m_coping: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "FixedPedestrianArchFootbridge_Z16_E2"
	parent.add_child(grp)

	var zb: float = 16.0
	var yb: float = 8.0
	var span_x: float = 18.0  # X: 5.0..23.0 spanning across lower canal
	var bw: float = 2.0

	_add_box_mesh(grp, "FootbridgeDeck", Vector3(14.0, yb - 0.12, zb), Vector3(span_x, 0.24, bw), Vector3.ZERO, m_towpath)
	_add_box_mesh(grp, "FootbridgeGirder", Vector3(14.0, yb - 0.38, zb), Vector3(span_x, 0.28, bw - 0.18), Vector3.ZERO, m_iron)
	_add_box_mesh(grp, "FootbridgeEdgeN", Vector3(14.0, yb + 0.02, zb - 0.92), Vector3(span_x, 0.05, 0.16), Vector3.ZERO, m_coping, false)
	_add_walkable_box(grp, "Col_Footbridge", Vector3(14.0, yb - 0.26, zb), Vector3(span_x, 0.52, bw), Vector3.ZERO)

	# Light cast-iron arch ribs & side truss railings on North & South faces
	for sz: float in [-0.94, 0.94]:
		var tag := "S" if sz > 0.0 else "N"
		var tz: float = zb + sz
		_add_strut_between(grp, "ArchRibW_%s" % tag, Vector3(5.0, yb - 2.6, tz), Vector3(14.0, yb - 0.45, tz), 0.24, 0.20, m_iron)
		_add_strut_between(grp, "ArchRibE_%s" % tag, Vector3(23.0, yb - 2.6, tz), Vector3(14.0, yb - 0.45, tz), 0.24, 0.20, m_iron)
		_add_strut_between(grp, "BridgeBrassTop_%s" % tag, Vector3(5.0, yb + 1.05, tz), Vector3(23.0, yb + 1.05, tz), 0.06, 0.07, m_brass)
		for i in range(10):
			var xp: float = lerpf(5.0, 23.0, float(i) / 9.0)
			_add_box_mesh(grp, "BridgePost_%s_%d" % [tag, i], Vector3(xp, yb + 0.52, tz), Vector3(0.08, 1.05, 0.08), Vector3.ZERO, m_iron)


# ==============================================================================
# 4. E0 TOWPATH 16 DEG RAMPS, 20 DEG CLIMB-OUT RAMPS, 1.5m CHAIN-GATE RAILS & CUES
# ==============================================================================
func _build_towpaths_chain_rails_and_cues(
	parent: Node3D,
	m_towpath: Material,
	m_iron: Material,
	m_coping: Material,
	m_lime: Material,
	m_gauge: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "TowpathsChainRailsAndWaterlineCues"
	parent.add_child(grp)

	# Gentle 16 deg (15.95 deg <= 28 deg) bank approach ramps on West (X=4.0) & East (X=24.0) towpaths
	_add_strut_between(grp, "TowpathGentleRampW", Vector3(4.0, -0.18, 2.0), Vector3(4.0, 1.82, 9.0), 0.36, 2.0, m_towpath)
	_add_walkable_ramp_between(grp, "Col_TowpathGentleRampW", Vector3(4.0, -0.18, 2.0), Vector3(4.0, 1.82, 9.0), 2.0, 0.36)

	_add_strut_between(grp, "TowpathGentleRampE", Vector3(24.0, -0.18, 42.0), Vector3(24.0, 1.82, 35.0), 0.36, 2.0, m_towpath)
	_add_walkable_ramp_between(grp, "Col_TowpathGentleRampE", Vector3(24.0, -0.18, 42.0), Vector3(24.0, 1.82, 35.0), 2.0, 0.36)

	# Half-submerged 20 deg canal climb-out stone ramps every 12m (zero water softlock!)
	for z_cl in [8.0, 20.0, 32.0]:
		_add_strut_between(grp, "ClimbOutW_%d" % int(z_cl), Vector3(8.0, -2.2, z_cl), Vector3(8.0, 0.0, z_cl + 6.0), 0.34, 1.3, m_towpath)
		_add_walkable_ramp_between(grp, "Col_ClimbOutW_%d" % int(z_cl), Vector3(8.0, -2.2, z_cl), Vector3(8.0, 0.0, z_cl + 6.0), 1.3, 0.34)

	# Wrought-iron towpath railings with 1.5m openable chain-gate gaps (z: 21.25..22.75), rope-worn bright grooves & lime waterline stains
	for is_west in [true, false]:
		var tag := "W" if is_west else "E"
		var xr: float = 7.12 if is_west else 20.08
		_add_strut_between(grp, "TowRailN_%s" % tag, Vector3(xr, 1.02, 1.0), Vector3(xr, 1.02, 21.25), 0.06, 0.07, m_iron)
		_add_strut_between(grp, "TowRailS_%s" % tag, Vector3(xr, 1.02, 22.75), Vector3(xr, 1.02, 43.0), 0.06, 0.07, m_iron)
		# Sagging chain across 1.5m gate opening
		var p_sag := Vector3(xr, 0.56, 22.0)
		_add_strut_between(grp, "ChainGateA_%s" % tag, Vector3(xr, 0.96, 21.25), p_sag, 0.05, 0.05, m_iron)
		_add_strut_between(grp, "ChainGateB_%s" % tag, p_sag, Vector3(xr, 0.96, 22.75), 0.05, 0.05, m_iron)
		# Rope-worn bright coping groove along towpath rim & lime waterline stain below
		_add_box_mesh(grp, "RopeWornGroove_%s" % tag, Vector3(xr, 0.02, 22.0), Vector3(0.22, 0.04, 40.0), Vector3.ZERO, m_coping, false)
		_add_box_mesh(grp, "LimeWaterline_%s" % tag, Vector3(xr + (0.14 if is_west else -0.14), -0.65, 22.0), Vector3(0.06, 0.36, 40.0), Vector3.ZERO, m_lime, false)
		_add_box_mesh(grp, "TowWaterGauge_%s" % tag, Vector3(xr, 0.85, 21.0), Vector3(0.08, 1.2, 0.28), Vector3.ZERO, m_gauge, false)


# ==============================================================================
# 5. VARIANT B & C STRUCTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_swung_open_sw1(
	parent: Node3D,
	m_iron: Material,
	m_gasket: Material,
	m_lamp: Material,
	m_coping: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_SwungOpenSW1"
	parent.add_child(grp)

	# Rubber watertight seal collars exposed at aqueduct approach heads + East lift E2 transfer gangway
	_add_box_mesh(grp, "ExposedGasketN", Vector3(14.0, 9.2, 11.8), Vector3(8.2, 2.8, 0.32), Vector3.ZERO, m_gasket)
	_add_box_mesh(grp, "ExposedGasketS", Vector3(14.0, 9.2, 32.2), Vector3(8.2, 2.8, 0.32), Vector3.ZERO, m_gasket)
	_add_box_mesh(grp, "LiftTransferGangway_E2", Vector3(21.4, 7.82, 22.0), Vector3(3.4, 0.36, 2.4), Vector3.ZERO, m_iron)
	_add_box_mesh(grp, "LiftTransferEdge", Vector3(19.75, 8.02, 22.0), Vector3(0.18, 0.05, 2.44), Vector3.ZERO, m_coping, false)
	_add_walkable_box(grp, "Col_LiftTransferGangway", Vector3(21.4, 7.82, 22.0), Vector3(3.4, 0.36, 2.4), Vector3.ZERO)
	_add_box_mesh(grp, "SW1ClearanceLamp", Vector3(14.0, 11.2, 11.8), Vector3(0.32, 0.38, 0.32), Vector3.ZERO, m_lamp, false)


func _build_variant_c_jammed_45_half_swing(
	parent: Node3D,
	m_iron: Material,
	m_brass: Material,
	m_lamp: Material,
	m_coping: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_Jammed45HalfSwing"
	parent.add_child(grp)

	# 45-degree half-swing jump-boarding guide lamp post on pivot island pointing toward jammed trough
	var p_post := ISLAND_CENTER + Vector3(3.6, 8.0, -3.6)
	_add_box_mesh(grp, "GuideLampPost45", p_post + Vector3(0.0, 1.4, 0.0), Vector3(0.18, 2.8, 0.18), Vector3.ZERO, m_iron)
	_add_box_mesh(grp, "GuideLampBrassArm", p_post + Vector3(0.45, 2.6, -0.45), Vector3(1.1, 0.12, 0.12), Vector3(0.0, PI * 0.25, 0.0), m_brass)
	_add_box_mesh(grp, "GuideLampGlobe45", p_post + Vector3(0.75, 2.45, -0.75), Vector3(0.34, 0.42, 0.34), Vector3.ZERO, m_lamp, false)
	_add_box_mesh(grp, "JumpBoardLip45", p_post + Vector3(0.2, 0.02, -0.2), Vector3(1.8, 0.06, 0.24), Vector3(0.0, PI * 0.25, 0.0), m_coping, false)

	# Hidden upstream chamber maintenance iron stair (24 deg <= 28 deg) leading into forced 0.8m gate gap
	_add_strut_between(grp, "HiddenChamberIronStair", Vector3(14.0, 8.0, 11.2), Vector3(14.0, 4.0, 2.2), 0.30, 1.25, m_iron)
	_add_strut_between(grp, "HiddenChamberRail", Vector3(14.6, 9.0, 11.2), Vector3(14.6, 5.0, 2.2), 0.05, 0.06, m_brass)
	_add_walkable_ramp_between(grp, "Col_HiddenChamberStair", Vector3(14.0, 8.0, 11.2), Vector3(14.0, 4.0, 2.2), 1.25, 0.30)


# ==============================================================================
# HELICAL PRISM & GEOMETRY HELPERS
# ==============================================================================
func _make_helical_prism(r_in: float, r_out: float, a0: float, a1: float, y0_bot: float, y0_top: float, y1_bot: float, y1_top: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var p_in0_b := Vector3(cos(a0) * r_in, y0_bot, sin(a0) * r_in)
	var p_out0_b := Vector3(cos(a0) * r_out, y0_bot, sin(a0) * r_out)
	var p_out1_b := Vector3(cos(a1) * r_out, y1_bot, sin(a1) * r_out)
	var p_in1_b := Vector3(cos(a1) * r_in, y1_bot, sin(a1) * r_in)

	var p_in0_t := Vector3(p_in0_b.x, y0_top, p_in0_b.z)
	var p_out0_t := Vector3(p_out0_b.x, y0_top, p_out0_b.z)
	var p_out1_t := Vector3(p_out1_b.x, y1_top, p_out1_b.z)
	var p_in1_t := Vector3(p_in1_b.x, y1_top, p_in1_b.z)

	_st_quad(st, p_in0_t, p_out0_t, p_out1_t, p_in1_t)
	_st_quad(st, p_in1_b, p_out1_b, p_out0_b, p_in0_b)
	_st_quad(st, p_in0_b, p_in0_t, p_in1_t, p_in1_b)
	_st_quad(st, p_out1_b, p_out1_t, p_out0_t, p_out0_b)
	_st_quad(st, p_out0_b, p_out0_t, p_in0_t, p_in0_b)
	_st_quad(st, p_in1_b, p_in1_t, p_out1_t, p_out1_b)

	st.generate_normals()
	return st.commit()


func _st_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(b)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(c)

	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(c)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(d)


func _add_mesh_node(parent: Node3D, mname: String, mesh_res: Mesh, pos: Vector3, rot: Vector3, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mname
	mi.mesh = mesh_res
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_box_mesh(parent: Node3D, bname: String, pos: Vector3, sz: Vector3, rot: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	return _add_mesh_node(parent, bname, bm, pos, rot, mat, cast_shadow)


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
