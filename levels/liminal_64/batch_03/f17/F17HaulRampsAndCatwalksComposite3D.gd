@tool
class_name F17HaulRampsAndCatwalksComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F17 · 同心阶梯露天采石场（S10-03，44×44×20m）SA-05 复合建筑构件：
## 1) 沿外缘岩壁开凿的无断口连续 14.0 deg 盘山运石主坡道（E-2 -8m -> E2 +8m 全高，零跳跃防软锁主回环）。
## 2) 24.0 deg 阶梯切岩捷径坡与跨爆破槽外挑木栈道（视觉宽 0.70m / 碰撞宽 1.15m，2.4m 跳跨，
##    35mm 新凿泛白石棱倒角 + 木栏留 1.6m 缺口竖半截系绳桩 + 白灰车辙路标）。
## 3) 坑口 E2(+8m) 环缘巡逻道（含北侧铸铁溢流明渠）与西侧吊机检修折返梯。
## 所有可走 StaticBody3D 加入 "walkable" 组，全用 F17Materials 材质，零占位。

const F17Materials := preload("res://levels/liminal_64/batch_03/f17/F17Materials.gd")

@export_enum("A_Canonical", "B_FloodedPitBasketQ2", "C_AxiomRockslideChute") var variant_mode: int = 0:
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
		to_plan(Vector3(44.0, 0.0, 0.0)),
		to_plan(Vector3(44.0, 0.0, 44.0)),
		to_plan(Vector3(0.0, 0.0, 44.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F17HaulRampsAndCatwalksRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_timber := F17Materials.tarred_derrick_timber()
	var m_slate := F17Materials.split_welsh_slate()
	var m_bench := F17Materials.stone_dust_bench()
	var m_chisel := F17Materials.fresh_chiseled_edge()
	var m_brass := F17Materials.brass_winch_handle()
	var m_sign := F17Materials.porcelain_bench_sign()
	var m_flume := F17Materials.cast_iron_flume()
	var m_water := F17Materials.quarry_pool_water()
	var m_lamp := F17Materials.carbide_lamp_glow()
	var m_chalk := F17Materials.chalk_wheel_rut()

	# ── 1. Continuous 14.0 deg spiral perimeter haul ramp (E-2 -8m -> E2 +8m) + sump exit ──
	_build_spiral_haul_ramp_14deg(root, m_bench, m_slate, m_timber, m_chalk, m_sign)

	# ── 2. 24.0 deg cut-rock shortcut ramps & cantilevered cross-trench timber catwalks (0.70m vis / 1.15m col) ──
	_build_shortcuts_and_trench_catwalks(root, m_bench, m_slate, m_timber, m_chisel, m_chalk)

	# ── 3. E2 (+8.0m) rim patrol ring + cast-iron overflow flume + West derrick crane switchback ──
	_build_rim_patrol_and_west_crane_stairs(root, m_bench, m_slate, m_timber, m_chisel, m_flume, m_brass, m_lamp)

	# ── 4. Variant B & C architectural additions ──
	if variant_mode == 1:
		_build_variant_b_flooded_pit(root, m_water, m_timber, m_lamp)
	elif variant_mode == 2:
		_build_variant_c_rockslide_chute(root, m_slate, m_chisel, m_bench)


# ==============================================================================
# 1. CONTINUOUS 14.0 DEG SPIRAL PERIMETER HAUL RAMP (E-2 -8m -> E2 +8m)
# ==============================================================================
func _build_spiral_haul_ramp_14deg(
	parent: Node3D,
	m_bench: Material,
	m_slate: Material,
	m_timber: Material,
	m_chalk: Material,
	m_sign: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "SpiralPerimeterHaulRamp_14deg"
	parent.add_child(grp)

	# 4 continuous 4.0m-rise legs, each run = 16.0m -> atan2(4.0, 16.0) = 14.04 deg <= 28 deg!
	var legs: Array[Dictionary] = [
		# 北缘贴 E-1 南环台（z=32）：高端 y=-4 接下面的平台，平台与 E-1 南 / 东环台齐平
		{"name": "Haul_Em2_to_Em1", "p0": Vector3(14.0, -8.0, 30.4), "p1": Vector3(28.0, -4.0, 30.4)},
		{"name": "Haul_Em1_to_E0",  "p0": Vector3(34.0, -4.0, 30.0), "p1": Vector3(34.0,  0.0, 14.0)},
		{"name": "Haul_E0_to_E1",   "p0": Vector3(30.0,  0.0,  9.6), "p1": Vector3(14.0,  4.0,  9.6)},
		{"name": "Haul_E1_to_E2",   "p0": Vector3(5.6,   4.0, 14.0), "p1": Vector3(5.6,   8.0, 30.0)},
	]
	for lg in legs:
		var p0: Vector3 = lg["p0"]
		var p1: Vector3 = lg["p1"]
		var nm: String = String(lg["name"])
		var rw: float = 3.2
		# Rock-cut embankment base + stone-dust roadbed + white chalk cart ruts + smooth 14 deg walkable Clip
		_add_strut_between(grp, nm + "_Roadbed", p0 + Vector3(0.0, -0.20, 0.0), p1 + Vector3(0.0, -0.20, 0.0), 0.40, rw, m_bench)
		_add_strut_between(grp, nm + "_RockBase", p0 + Vector3(0.0, -1.20, 0.0), p1 + Vector3(0.0, -1.20, 0.0), 1.60, rw + 0.30, m_slate)
		_add_strut_between(grp, nm + "_ChalkRut", p0 + Vector3(0.0, 0.02, 0.0), p1 + Vector3(0.0, 0.02, 0.0), 0.03, 0.85, m_chalk)
		_add_walkable_ramp_between(grp, "Col_" + nm, p0 + Vector3(0.0, -0.20, 0.0), p1 + Vector3(0.0, -0.20, 0.0), rw, 0.40)

		# Timber edge bollards & porcelain bench plaque
		var pm := 0.5 * (p0 + p1)
		_add_box_mesh(grp, nm + "_Sign", pm + Vector3(0.0, 1.1, 0.0), Vector3(0.60, 0.36, 0.08), Vector3.ZERO, m_sign, false)
		for k in range(5):
			var pt := p0.lerp(p1, float(k) / 4.0)
			_add_box_mesh(grp, "%s_Bollard_%d" % [nm, k], pt + Vector3(0.0, 0.50, 0.0), Vector3(0.22, 1.00, 0.22), Vector3.ZERO, m_timber)

	# Em2 -> Em1 high-end landing (flush y=-4.0 with the E-1 south band z 32..36 and east band x 32..36)
	_add_walk_landing(grp, "Haul_Em2_to_Em1_Landing", 27.9, 32.1, 28.8, 32.1, -4.0, m_bench, m_slate)

	# Sump pit climb-out ramp (E-3 -12m -> E-2 -8m, run = 8.0m -> 26.57 deg <= 28 deg), south strip of the sump.
	# Its top end meets the sump east wall top (y=-8) flush; the pit-floor slabs above carry a matching hatch.
	_add_strut_between(grp, "SumpExitRamp_27deg", Vector3(20.0, -12.2, 26.2), Vector3(28.0, -8.2, 26.2), 0.40, 2.2, m_bench)
	_add_walkable_ramp_between(grp, "Col_SumpExitRamp", Vector3(20.0, -12.2, 26.2), Vector3(28.0, -8.2, 26.2), 2.2, 0.40)


# ==============================================================================
# 2. 24.0 DEG CUT-ROCK SHORTCUTS & CANTILEVERED BLAST-TRENCH TIMBER CATWALKS
# ==============================================================================
func _build_shortcuts_and_trench_catwalks(
	parent: Node3D,
	m_bench: Material,
	m_slate: Material,
	m_timber: Material,
	m_chisel: Material,
	m_chalk: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "CutRockShortcutsAndTrenchCatwalks"
	parent.add_child(grp)

	# Two 24.0 deg cut-rock shortcut ramps (run = 9.0m, dy = 4.0m -> 23.96 deg <= 28 deg)
	if variant_mode != 2:
		_add_strut_between(grp, "ShortcutEast_E1_E0", Vector3(37.6, 3.8, 12.0), Vector3(37.6, -0.2, 21.0), 0.40, 2.0, m_bench)
		_add_walkable_ramp_between(grp, "Col_ShortcutEast", Vector3(37.6, 3.8, 12.0), Vector3(37.6, -0.2, 21.0), 2.0, 0.40)
	_add_strut_between(grp, "ShortcutSouth_E0_Em1", Vector3(26.0, -0.2, 34.0), Vector3(17.0, -4.2, 34.0), 0.40, 2.0, m_bench)
	_add_walkable_ramp_between(grp, "Col_ShortcutSouth", Vector3(26.0, -0.2, 34.0), Vector3(17.0, -4.2, 34.0), 2.0, 0.40)

	# Cantilevered cross-blast-trench timber catwalks (visual 0.70m / BoxShape3D collision 1.15m)
	# Exact 2.4m jumpable gap (z: 20.8..23.2 at x=34.0, y=+4.0m) + 1.6m rail gap with half-height rope bollard!
	var vis_w: float = 0.70
	var col_w: float = 1.15
	# North & South opposing cantilevered arms at E1 (+4.0m) East cliff notch
	_add_box_mesh(grp, "TrenchCatwalk_N", Vector3(34.0, 3.84, 18.4), Vector3(vis_w, 0.32, 4.8), Vector3.ZERO, m_timber)
	_add_box_mesh(grp, "TrenchCatwalkEdge_N", Vector3(34.0, 4.02, 20.68), Vector3(vis_w + 0.06, 0.06, 0.24), Vector3.ZERO, m_chisel, false)
	_add_walkable_box(grp, "Col_TrenchCatwalk_N", Vector3(34.0, 3.84, 18.4), Vector3(col_w, 0.36, 4.8), Vector3.ZERO)
	_add_strut_between(grp, "TrenchBrace_N", Vector3(36.4, 2.0, 19.6), Vector3(34.0, 3.68, 20.4), 0.18, 0.18, m_timber)

	_add_box_mesh(grp, "TrenchCatwalk_S", Vector3(34.0, 3.84, 25.6), Vector3(vis_w, 0.32, 4.8), Vector3.ZERO, m_timber)
	_add_box_mesh(grp, "TrenchCatwalkEdge_S", Vector3(34.0, 4.02, 23.32), Vector3(vis_w + 0.06, 0.06, 0.24), Vector3.ZERO, m_chisel, false)
	_add_walkable_box(grp, "Col_TrenchCatwalk_S", Vector3(34.0, 3.84, 25.6), Vector3(col_w, 0.36, 4.8), Vector3.ZERO)
	_add_strut_between(grp, "TrenchBrace_S", Vector3(36.4, 2.0, 24.4), Vector3(34.0, 3.68, 23.6), 0.18, 0.18, m_timber)

	# Timber rail with 1.6m opening + half-height mooring/rope bollard post + chalk cart ruts pointing to jump
	_add_box_mesh(grp, "HalfHeightRopeBollard_N", Vector3(34.35, 4.28, 20.4), Vector3(0.20, 0.56, 0.20), Vector3.ZERO, m_timber)
	_add_box_mesh(grp, "HalfHeightRopeBollard_S", Vector3(34.35, 4.28, 23.6), Vector3(0.20, 0.56, 0.20), Vector3.ZERO, m_timber)
	_add_box_mesh(grp, "JumpChalkGuide", Vector3(35.8, 4.02, 20.4), Vector3(2.8, 0.03, 0.55), Vector3.ZERO, m_chalk, false)

	# Second cantilevered blast-trench jump at E0 (0.0m) South cliff notch (2.4m gap x: 20.8..23.2)
	_add_box_mesh(grp, "SouthTrenchCat_W", Vector3(18.4, -0.16, 31.6), Vector3(4.8, 0.32, vis_w), Vector3.ZERO, m_timber)
	_add_box_mesh(grp, "SouthTrenchTip_W", Vector3(20.68, 0.02, 31.6), Vector3(0.24, 0.06, vis_w + 0.06), Vector3.ZERO, m_chisel, false)
	_add_walkable_box(grp, "Col_SouthTrenchCat_W", Vector3(18.4, -0.16, 31.6), Vector3(4.8, 0.36, col_w), Vector3.ZERO)

	_add_box_mesh(grp, "SouthTrenchCat_E", Vector3(25.6, -0.16, 31.6), Vector3(4.8, 0.32, vis_w), Vector3.ZERO, m_timber)
	_add_box_mesh(grp, "SouthTrenchTip_E", Vector3(23.32, 0.02, 31.6), Vector3(0.24, 0.06, vis_w + 0.06), Vector3.ZERO, m_chisel, false)
	_add_walkable_box(grp, "Col_SouthTrenchCat_E", Vector3(25.6, -0.16, 31.6), Vector3(4.8, 0.36, col_w), Vector3.ZERO)
	_add_box_mesh(grp, "SouthTrenchSlateLedge", Vector3(22.0, -2.2, 32.8), Vector3(10.0, 4.0, 2.0), Vector3.ZERO, m_slate)


# ==============================================================================
# 3. E2 (+8.0m) RIM PATROL RING, OVERFLOW FLUME & WEST DERRICK CRANE SWITCHBACK
# ==============================================================================
func _build_rim_patrol_and_west_crane_stairs(
	parent: Node3D,
	m_bench: Material,
	m_slate: Material,
	m_timber: Material,
	m_chisel: Material,
	m_flume: Material,
	m_brass: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "RimPatrolRingAndWestCraneStairs"
	parent.add_child(grp)

	var y_rim: float = 8.0
	# Complete 4.0m-wide E2 (+8.0m) rim patrol ring
	_add_bench_strip(grp, "RimNorth", 0.0, 44.0, 0.0, 4.0, y_rim, 0.60, m_bench, m_slate)
	_add_bench_strip(grp, "RimSouth", 0.0, 44.0, 40.0, 44.0, y_rim, 0.60, m_bench, m_slate)
	_add_bench_strip(grp, "RimWest",  0.0, 4.0, 4.0, 40.0, y_rim, 0.60, m_bench, m_slate)
	_add_bench_strip(grp, "RimEast",  40.0, 44.0, 4.0, 40.0, y_rim, 0.60, m_bench, m_slate)

	# North rim cast-iron overflow flume feeding F18 + brass winch handle & carbide lamp
	_add_box_mesh(grp, "NorthOverflowFlume", Vector3(22.0, y_rim + 0.35, 1.8), Vector3(2.4, 0.70, 4.2), Vector3.ZERO, m_flume)
	_add_box_mesh(grp, "RimChiselEdgeN", Vector3(22.0, y_rim + 0.02, 3.90), Vector3(36.0, 0.06, 0.20), Vector3.ZERO, m_chisel, false)
	_add_box_mesh(grp, "CraneWinchBrass", Vector3(8.2, y_rim + 0.85, 6.2), Vector3(0.50, 1.1, 0.50), Vector3.ZERO, m_brass)
	_add_box_mesh(grp, "RimCarbideLamp", Vector3(8.2, y_rim + 2.2, 6.2), Vector3(0.28, 0.36, 0.28), Vector3.ZERO, m_lamp, false)

	# West derrick crane maintenance switchback stairs (E-1 -4m -> E2 +8m, 23.96 deg <= 28 deg).
	# Real switchback: the E0->E1 flight runs beside (not above) the E-1->E0 flight, otherwise its deck
	# squeezes the lower flight's headroom to < 1.4 m. Flights meet on two flat landings.
	var flights: Array[Dictionary] = [
		{"name": "CraneStair_Em1_E0", "p0": Vector3(9.4, -4.0, 14.0), "p1": Vector3(9.4, 0.0, 23.0)},
		{"name": "CraneStair_E0_E1",  "p0": Vector3(11.1,  0.0, 23.0), "p1": Vector3(11.1, 4.0, 14.0)},
		{"name": "CraneStair_E1_E2",  "p0": Vector3(9.4,  4.0, 14.0), "p1": Vector3(9.4, 8.0, 23.0)},
	]
	for fl in flights:
		var p0: Vector3 = fl["p0"]
		var p1: Vector3 = fl["p1"]
		var nm: String = String(fl["name"])
		_add_strut_between(grp, nm + "_Deck", p0 + Vector3(0.0, -0.16, 0.0), p1 + Vector3(0.0, -0.16, 0.0), 0.32, 1.5, m_timber)
		_add_strut_between(grp, nm + "_Rail", p0 + Vector3(0.70, 1.00, 0.0), p1 + Vector3(0.70, 1.00, 0.0), 0.06, 0.07, m_timber)
		_add_walkable_ramp_between(grp, "Col_" + nm, p0 + Vector3(0.0, -0.16, 0.0), p1 + Vector3(0.0, -0.16, 0.0), 1.5, 0.32)

	# E0 landing (x 8..11.95, flush with the E0 west band at x=8) and E1 landing + footbridge (y=4.0) running west
	# through the door in the west quarry face (x 2.8..4.0, z 12.2..14.0) into the E1 gallery.
	_add_walk_landing(grp, "CraneLanding_E0", 8.0, 11.95, 22.9, 25.6, 0.0, m_timber, m_slate)
	_add_walk_landing(grp, "CraneLanding_E1_Footbridge", 3.9, 11.95, 12.2, 14.0, 4.0, m_timber, m_slate)


# ==============================================================================
# 4. VARIANT B & C STRUCTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_flooded_pit(
	parent: Node3D,
	m_water: Material,
	m_timber: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_FloodedPitBasketQ2"
	parent.add_child(grp)

	_add_box_mesh(grp, "PitFloodWater", Vector3(22.0, -3.2, 22.0), Vector3(24.0, 0.16, 24.0), Vector3.ZERO, m_water, false)
	_add_box_mesh(grp, "FlumeWater", Vector3(22.0, 8.52, 1.8), Vector3(1.9, 0.14, 4.0), Vector3.ZERO, m_water, false)
	# Floating wooden quarry barge bridging to E-1 bench
	_add_box_mesh(grp, "QuarryBargeDeck", Vector3(22.0, -2.85, 16.0), Vector3(6.4, 0.55, 4.8), Vector3.ZERO, m_timber)
	_add_walkable_box(grp, "Col_QuarryBarge", Vector3(22.0, -2.85, 16.0), Vector3(6.4, 0.55, 4.8), Vector3.ZERO)
	_add_box_mesh(grp, "BargeCarbideLamp", Vector3(22.0, -1.6, 16.0), Vector3(0.30, 0.38, 0.30), Vector3.ZERO, m_lamp, false)


func _build_variant_c_rockslide_chute(
	parent: Node3D,
	m_slate: Material,
	m_chisel: Material,
	m_bench: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_H4_DirectionalRockslideChute"
	parent.add_child(grp)

	# Continuous 23.16 deg <= 28 deg rubble rockslide chute cascading across 3 benches (E1 +4m -> E-1 -4m)
	var p_top := Vector3(34.0, 4.0, 22.0)
	var p_bot := Vector3(15.3, -4.0, 22.0)
	_add_strut_between(grp, "RockslideChuteBed", p_top + Vector3(0.0, -0.35, 0.0), p_bot + Vector3(0.0, -0.35, 0.0), 0.70, 4.2, m_bench)
	_add_strut_between(grp, "RockslideChuteCore", p_top + Vector3(0.0, -1.40, 0.0), p_bot + Vector3(0.0, -1.40, 0.0), 1.60, 4.8, m_slate)
	_add_walkable_ramp_between(grp, "Col_RockslideChute", p_top + Vector3(0.0, -0.30, 0.0), p_bot + Vector3(0.0, -0.30, 0.0), 4.2, 0.60)
	# Fallen slate boulders burying East shortcut
	_add_box_mesh(grp, "SlideBoulderA", Vector3(37.6, 2.2, 16.0), Vector3(2.8, 2.4, 3.2), Vector3(0.18, 0.35, -0.14), m_slate)
	_add_box_mesh(grp, "SlideBoulderEdge", Vector3(34.2, 4.1, 20.0), Vector3(1.6, 0.6, 1.4), Vector3(0.0, 0.4, 0.12), m_chisel)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
func _add_bench_strip(parent: Node3D, sname: String, x0: float, x1: float, z0: float, z1: float, y_top: float, thick: float, m_bench: Material, m_slate: Material) -> void:
	var w: float = x1 - x0
	var d: float = z1 - z0
	var cx: float = 0.5 * (x0 + x1)
	var cz: float = 0.5 * (z0 + z1)
	_add_box_mesh(parent, sname + "_Top", Vector3(cx, y_top - 0.12, cz), Vector3(w, 0.24, d), Vector3.ZERO, m_bench)
	_add_box_mesh(parent, sname + "_Sub", Vector3(cx, y_top - 0.24 - (thick - 0.24) * 0.5, cz), Vector3(w, maxf(0.26, thick - 0.24), d), Vector3.ZERO, m_slate)
	_add_walkable_box(parent, "Col_" + sname, Vector3(cx, y_top - thick * 0.5, cz), Vector3(w, thick, d), Vector3.ZERO)


func _add_walk_landing(parent: Node3D, lname: String, x0: float, x1: float, z0: float, z1: float, y_top: float, m_top: Material, m_under: Material) -> void:
	var cx: float = 0.5 * (x0 + x1)
	var cz: float = 0.5 * (z0 + z1)
	var w: float = x1 - x0
	var d: float = z1 - z0
	_add_box_mesh(parent, lname + "_Deck", Vector3(cx, y_top - 0.16, cz), Vector3(w, 0.32, d), Vector3.ZERO, m_top)
	_add_box_mesh(parent, lname + "_Beam", Vector3(cx, y_top - 0.46, cz), Vector3(w, 0.28, minf(d, 0.4)), Vector3.ZERO, m_under)
	_add_walkable_box(parent, "Col_" + lname, Vector3(cx, y_top - 0.2, cz), Vector3(w, 0.4, d), Vector3.ZERO)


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
