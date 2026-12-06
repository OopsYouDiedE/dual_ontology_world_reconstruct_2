@tool
class_name F05HeadframeAndShaftComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F05 · 矿井提升井架与科佩双笼对重井（S06-09，20x36x32m）复合建筑构件：
## 1) 鲁尔区铆接格构钢 A 字提升井架（y=0..+32m，中心 (10,0,16)）：4 根倾斜主格构钢腿 + 2 根后斜撑 + 多层横撑与 X 斜腹杆
##    + 顶部 +30m 双联 4.5m 辐条天轮架 + +24m 防过卷阻车台 + 红白双笼钢索（视觉无碰撞）
## 2) 0.8m 厚暗红褐防渗地下砖井与地面翻车厅（y=-12m..+8m）：3 层地下马头门车场（-12/-8/-4m）+ E0 地面出车厅
##    + 后置科佩摩擦轮卷扬机房砖石外壳（含巨型摩擦轮组与驱动机座）+ 双笼间 0.5m 实心罐道隔梁，全部带 StaticBody3D 碰撞体

const F05Mats := preload("res://levels/liminal_64/batch_01/f05/F05Materials.gd")

@export_group("Colliery Dimensions")
@export var hall_width: float = 20.0:
	set(v):
		hall_width = maxf(16.0, v)
		shape_changed()
@export var hall_depth: float = 32.0:
	set(v):
		hall_depth = maxf(24.0, v)
		shape_changed()
@export var shaft_center_xz: Vector2 = Vector2(10.0, 16.0):
	set(v):
		shaft_center_xz = v
		shape_changed()
@export var pit_bottom_y: float = -12.0:
	set(v):
		pit_bottom_y = minf(-4.0, v)
		shape_changed()
@export var headframe_top_y: float = 32.0:
	set(v):
		headframe_top_y = maxf(24.0, v)
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [hall_width, hall_depth, shaft_center_xz, pit_bottom_y, headframe_top_y]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(hall_width, 0.0, 0.0)),
		to_plan(Vector3(hall_width, 0.0, hall_depth)),
		to_plan(Vector3(0.0, 0.0, hall_depth)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_truss := F05Mats.soot_steel_truss()
	var m_brick := F05Mats.red_brown_brick()
	var m_conc := F05Mats.concrete_deck()
	var m_pine := F05Mats.pine_plank()
	var m_edge := F05Mats.bright_steel_edge()
	var m_brass := F05Mats.brass_bell()
	var m_sign := F05Mats.porcelain_sign()
	var m_red := F05Mats.cable_red()
	var m_white := F05Mats.cable_white()

	var root := _make_group("F05HeadframeAndShaftRoot")
	_build_ruhr_headframe(root, m_truss, m_conc, m_pine, m_edge, m_brass, m_red, m_white)
	_build_underground_brick_shaft(root, m_brick, m_conc, m_edge, m_sign, m_truss)
	_build_collar_and_engine_house(root, m_brick, m_conc, m_truss, m_edge, m_brass, m_sign)
	_build_cage_guide_divider(root, m_brick, m_truss, m_edge)

# ── 1. Ruhr-District Riveted Lattice Steel A-Frame Headframe (y=0..+32m) ──────

func _build_ruhr_headframe(
	root: Node3D,
	m_truss: StandardMaterial3D,
	m_conc: StandardMaterial3D,
	m_pine: StandardMaterial3D,
	m_edge: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_red: StandardMaterial3D,
	m_white: StandardMaterial3D
) -> void:
	var hf := Node3D.new()
	hf.name = "RuhrLatticeHeadframe"
	root.add_child(hf)

	var cx := shaft_center_xz.x
	var cz := shaft_center_xz.y
	var crown_y := headframe_top_y - 3.5  # +28.5m

	# 4 inclined main A-frame lattice legs (base 12x13m tapering to crown 7x5m)
	var leg_bases: Array[Vector3] = [
		Vector3(cx - 6.0, 0.0, cz - 6.5),
		Vector3(cx + 6.0, 0.0, cz - 6.5),
		Vector3(cx - 6.0, 0.0, cz + 6.5),
		Vector3(cx + 6.0, 0.0, cz + 6.5),
	]
	var leg_tops: Array[Vector3] = [
		Vector3(cx - 3.4, crown_y, cz - 2.6),
		Vector3(cx + 3.4, crown_y, cz - 2.6),
		Vector3(cx - 3.4, crown_y, cz + 2.6),
		Vector3(cx + 3.4, crown_y, cz + 2.6),
	]

	for i in 4:
		var p0: Vector3 = leg_bases[i]
		var p1: Vector3 = leg_tops[i]
		# Heavy concrete shoe pedestal with StaticBody3D
		_add_solid_box(hf, "LegShoe_%d" % i, p0 + Vector3(0.0, 0.45, 0.0), Vector3(1.4, 0.9, 1.4), m_conc)
		_add_mesh_box(hf, "LegShoeCap_%d" % i, p0 + Vector3(0.0, 0.94, 0.0), Vector3(1.1, 0.12, 1.1), Vector3.ZERO, m_edge)
		# Main riveted steel box leg strut (with collision)
		_add_beam_between(hf, "MainLeg_%d" % i, p0, p1, 0.56, 0.56, m_truss, true)

	# 2 heavy rear backstay raking legs bracing toward the Koepe winding house (z = 26.2)
	var back_bases: Array[Vector3] = [
		Vector3(cx - 4.2, 0.0, cz + 10.6),
		Vector3(cx + 4.2, 0.0, cz + 10.6),
	]
	for b in 2:
		_add_solid_box(hf, "BackstayShoe_%d" % b, back_bases[b] + Vector3(0.0, 0.45, 0.0), Vector3(1.5, 0.9, 1.5), m_conc)
		_add_beam_between(hf, "BackstayLeg_%d" % b, back_bases[b], leg_tops[2 + b] - Vector3(0.0, 1.2, 0.0), 0.52, 0.52, m_truss, true)

	# Multi-level horizontal struts & X-diagonal lattice bracing (y = 4, 8, 12, 16, 20, 24, 28m)
	var tier_count := 7
	var prev_ring: Array[Vector3] = leg_bases
	for t_idx in range(1, tier_count + 1):
		var frac := float(t_idx) / float(tier_count)
		var ring: Array[Vector3] = []
		for i in 4:
			ring.append(leg_bases[i].lerp(leg_tops[i], frac))
		# 4 horizontal perimeter struts
		var edges := [[0, 1], [1, 3], [3, 2], [2, 0]]
		for e_idx in edges.size():
			var a: int = edges[e_idx][0]
			var b: int = edges[e_idx][1]
			_add_beam_between(hf, "Strut_T%d_E%d" % [t_idx, e_idx], ring[a], ring[b], 0.28, 0.32, m_truss, false)
			# X-diagonal web bracing on every tier above E1
			if t_idx >= 2:
				_add_beam_between(hf, "DiagA_T%d_E%d" % [t_idx, e_idx], prev_ring[a], ring[b], 0.16, 0.16, m_truss, false)
				_add_beam_between(hf, "DiagB_T%d_E%d" % [t_idx, e_idx], prev_ring[b], ring[a], 0.16, 0.16, m_truss, false)
		prev_ring = ring

	# Anti-overwind arrestor deck at y = +24.0m (solid walkable platform with StaticBody3D)
	var ov_y := 24.0
	_add_solid_box(hf, "OverwindDeck_North", Vector3(cx, ov_y - 0.25, cz - 3.6), Vector3(9.2, 0.50, 2.2), m_pine)
	_add_solid_box(hf, "OverwindDeck_South", Vector3(cx, ov_y - 0.25, cz + 3.6), Vector3(9.2, 0.50, 2.2), m_pine)
	_add_solid_box(hf, "OverwindDeck_West", Vector3(cx - 4.0, ov_y - 0.25, cz), Vector3(1.6, 0.50, 5.2), m_pine)
	_add_solid_box(hf, "OverwindDeck_East", Vector3(cx + 4.0, ov_y - 0.25, cz), Vector3(1.6, 0.50, 5.2), m_pine)
	_add_mesh_box(hf, "OverwindCopingN", Vector3(cx, ov_y + 0.05, cz - 2.55), Vector3(6.8, 0.12, 0.18), Vector3.ZERO, m_edge)
	_add_mesh_box(hf, "OverwindCopingS", Vector3(cx, ov_y + 0.05, cz + 2.55), Vector3(6.8, 0.12, 0.18), Vector3.ZERO, m_edge)

	# Top Twin Giant 4.5m Spoked Sheave Wheels at y = +30.0m (x = cx - 2.4 & cx + 2.4)
	var sheave_y := headframe_top_y - 2.0  # +30.0m
	var sheave_r := 2.25  # 4.5m diameter
	# Twin bearing girder beams supporting the sheave axles
	_add_solid_box(hf, "SheaveGirder_W", Vector3(cx - 3.4, crown_y + 0.25, cz), Vector3(0.55, 0.70, 6.2), m_truss)
	_add_solid_box(hf, "SheaveGirder_M", Vector3(cx, crown_y + 0.25, cz), Vector3(0.55, 0.70, 6.2), m_truss)
	_add_solid_box(hf, "SheaveGirder_E", Vector3(cx + 3.4, crown_y + 0.25, cz), Vector3(0.55, 0.70, 6.2), m_truss)

	for w_idx in 2:
		var wx := cx + (-2.4 if w_idx == 0 else 2.4)
		var wn := Node3D.new()
		wn.name = "SheaveWheel_%s" % ("A" if w_idx == 0 else "B")
		wn.position = Vector3(wx, sheave_y, cz)
		hf.add_child(wn)

		# Heavy axle shaft + twin brass pillow blocks
		_add_mesh_cyl(wn, "AxleShaft", Vector3.ZERO, 0.20, 2.2, Vector3(0.0, 0.0, PI * 0.5), m_edge, 12)
		_add_mesh_box(wn, "PillowBlockL", Vector3(-0.92, -0.35, 0.0), Vector3(0.32, 0.55, 0.60), Vector3.ZERO, m_brass)
		_add_mesh_box(wn, "PillowBlockR", Vector3(0.92, -0.35, 0.0), Vector3(0.32, 0.55, 0.60), Vector3.ZERO, m_brass)
		_add_mesh_cyl(wn, "CentralHub", Vector3.ZERO, 0.48, 0.52, Vector3(0.0, 0.0, PI * 0.5), m_truss, 14)

		# 24-segment grooved wheel rim (diameter 4.5m)
		var rim_segs := 24
		var seg_len := 2.0 * sheave_r * sin(PI / float(rim_segs)) + 0.06
		for s in rim_segs:
			var ang := float(s) * TAU / float(rim_segs)
			var rpos := Vector3(0.0, cos(ang) * sheave_r, sin(ang) * sheave_r)
			_add_mesh_box(wn, "RimSeg_%02d" % s, rpos, Vector3(0.32, 0.22, seg_len), Vector3(ang, 0.0, 0.0), m_truss)
			_add_mesh_box(wn, "GrooveFlangeL_%02d" % s, rpos + Vector3(-0.18, 0.0, 0.0), Vector3(0.06, 0.30, seg_len), Vector3(ang, 0.0, 0.0), m_edge)
			_add_mesh_box(wn, "GrooveFlangeR_%02d" % s, rpos + Vector3(0.18, 0.0, 0.0), Vector3(0.06, 0.30, seg_len), Vector3(ang, 0.0, 0.0), m_edge)

		# 12 radial spokes
		for sp in 12:
			var ang := float(sp) * TAU / 12.0
			var sp_r := sheave_r * 0.5
			_add_mesh_box(wn, "Spoke_%02d" % sp, Vector3(0.0, cos(ang) * sp_r, sin(ang) * sp_r), Vector3(0.12, sheave_r - 0.25, 0.14), Vector3(ang, 0.0, 0.0), m_truss)

		# Visual Red (A) / White (B) Hoist Cables (zero collision, cast_shadow = OFF)
		var c_mat := m_red if w_idx == 0 else m_white
		var vert_h := sheave_y - pit_bottom_y
		var v_cable := _add_mesh_cyl(hf, "VertHoistRope_%d" % w_idx, Vector3(wx, pit_bottom_y + vert_h * 0.5, cz - sheave_r * 0.15), 0.06, vert_h, Vector3.ZERO, c_mat, 8)
		v_cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var back_rope := _add_beam_between(hf, "BackstayRope_%d" % w_idx, Vector3(wx, sheave_y + 0.5, cz + sheave_r * 0.65), Vector3(wx, 5.2, 26.8), 0.09, 0.09, c_mat, false)
		if back_rope is MeshInstance3D:
			(back_rope as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ── 2. 0.8m Waterproof Underground Brick Shaft & 3 Pit-Eye Landings (-12..-4m)

func _build_underground_brick_shaft(
	root: Node3D,
	m_brick: StandardMaterial3D,
	m_conc: StandardMaterial3D,
	m_edge: StandardMaterial3D,
	m_sign: StandardMaterial3D,
	m_truss: StandardMaterial3D
) -> void:
	var ug := Node3D.new()
	ug.name = "UndergroundBrickShaft"
	root.add_child(ug)

	var w := hall_width
	var d := hall_depth
	var wt := 0.8
	var ug_h := 0.0 - pit_bottom_y  # 12.0m
	var ug_mid_y := pit_bottom_y + ug_h * 0.5

	# Outer 0.8m waterproof red-brown brick shaft enclosure (y = -12.0 .. 0.0m, StaticBody3D)
	_add_solid_box(ug, "UG_Wall_North", Vector3(w * 0.5, ug_mid_y, wt * 0.5), Vector3(w, ug_h, wt), m_brick)
	_add_solid_box(ug, "UG_Wall_South", Vector3(w * 0.5, ug_mid_y, d - wt * 0.5), Vector3(w, ug_h, wt), m_brick)
	_add_solid_box(ug, "UG_Wall_West", Vector3(wt * 0.5, ug_mid_y, d * 0.5), Vector3(wt, ug_h, d - wt * 2.0), m_brick)

	# East underground wall with true E-1(-4m) AP_Gallery(6x4) opening (z: 13.0..19.0, y: -4.0..-0.4)
	_add_solid_box(ug, "UG_Wall_East_Lower", Vector3(w - wt * 0.5, -8.0, d * 0.5), Vector3(wt, 8.0, d - wt * 2.0), m_brick)
	_add_solid_box(ug, "UG_Wall_East_Em1_N", Vector3(w - wt * 0.5, -2.2, 6.9), Vector3(wt, 3.6, 12.2), m_brick)
	_add_solid_box(ug, "UG_Wall_East_Em1_S", Vector3(w - wt * 0.5, -2.2, 25.1), Vector3(wt, 3.6, 12.2), m_brick)
	_add_solid_box(ug, "UG_Wall_East_Em1_Lint", Vector3(w - wt * 0.5, -0.2, 16.0), Vector3(wt, 0.4, 6.0), m_brick)
	_add_mesh_box(ug, "UG_EastPortalBeam", Vector3(w - wt * 0.5, -0.35, 16.0), Vector3(wt + 0.16, 0.34, 6.4), Vector3.ZERO, m_truss)

	# 3 Underground Pit-Eye Landing Decks (-12m sump, -8m mid pit-eye, -4m E-1 pit-eye)
	# Central twin-cage shaft opening: x: 4.8..15.2 (10.4m), z: 12.4..19.6 (7.2m)
	_add_solid_box(ug, "PitSumpFloor_m12", Vector3(w * 0.5, pit_bottom_y - 0.40, d * 0.5), Vector3(w, 0.80, d), m_conc)

	for ly: float in [-8.0, -4.0]:
		var ltag := "m%d" % int(absf(ly))
		_add_solid_box(ug, "PitEye_%s_North" % ltag, Vector3(w * 0.5, ly - 0.30, 6.2), Vector3(w - wt * 2.0, 0.60, 12.4), m_conc)
		_add_solid_box(ug, "PitEye_%s_South" % ltag, Vector3(w * 0.5, ly - 0.30, 25.8), Vector3(w - wt * 2.0, 0.60, 12.4), m_conc)
		_add_solid_box(ug, "PitEye_%s_West" % ltag, Vector3(2.8, ly - 0.30, 16.0), Vector3(4.0, 0.60, 7.2), m_conc)
		_add_solid_box(ug, "PitEye_%s_East" % ltag, Vector3(17.2, ly - 0.30, 16.0), Vector3(4.0, 0.60, 7.2), m_conc)
		# Bright steel shaft lip coping + porcelain depth indicator sign
		_add_mesh_box(ug, "ShaftLipN_%s" % ltag, Vector3(10.0, ly + 0.04, 12.4), Vector3(10.6, 0.10, 0.24), Vector3.ZERO, m_edge)
		_add_mesh_box(ug, "ShaftLipS_%s" % ltag, Vector3(10.0, ly + 0.04, 19.6), Vector3(10.6, 0.10, 0.24), Vector3.ZERO, m_edge)
		_add_mesh_box(ug, "DepthSign_%s" % ltag, Vector3(10.0, ly + 2.4, 12.25), Vector3(1.2, 0.42, 0.06), Vector3.ZERO, m_sign)

# ── 3. Surface Collar Hall (E0..+8m) & Rear Koepe Winding Engine House ────────

func _build_collar_and_engine_house(
	root: Node3D,
	m_brick: StandardMaterial3D,
	m_conc: StandardMaterial3D,
	m_truss: StandardMaterial3D,
	m_edge: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_sign: StandardMaterial3D
) -> void:
	var surf := Node3D.new()
	surf.name = "CollarHallAndEngineHouse"
	root.add_child(surf)

	var w := hall_width
	var d := hall_depth
	var wt := 0.8

	# E0 (0.0m) Surface Collar Deck wrapping around central twin-cage shaft
	_add_solid_box(surf, "CollarDeck_North", Vector3(w * 0.5, -0.30, 6.2), Vector3(w - wt * 2.0, 0.60, 12.4), m_conc)
	# 西侧应急斜井 Incline_03（x 1.4..3.0，z 19..28，0m -> -4m）从此处下行：楼板在 x 0.8..3.4、z 19.0..27.8
	# 开出井口（Surface_E0 环同样在 x < 3.4 处留切口），井口尽头 z 27.8..32 保留 E0 垫板。
	_add_solid_box(surf, "CollarDeck_South", Vector3(0.5 * (3.4 + (w - wt)), -0.30, 25.8), Vector3((w - wt) - 3.4, 0.60, 12.4), m_conc)
	_add_solid_box(surf, "CollarDeck_SouthWestLanding", Vector3(0.5 * (wt + 3.4), -0.30, 0.5 * (27.8 + d)), Vector3(3.4 - wt, 0.60, d - 27.8), m_conc)
	_add_solid_box(surf, "CollarDeck_West", Vector3(2.8, -0.30, 15.7), Vector3(4.0, 0.60, 6.6), m_conc)
	_add_solid_box(surf, "CollarDeck_WestStairLip", Vector3(0.5 * (3.4 + 4.8), -0.30, 19.3), Vector3(4.8 - 3.4, 0.60, 0.6), m_conc)
	_add_solid_box(surf, "CollarDeck_East", Vector3(17.2, -0.30, 16.0), Vector3(4.0, 0.60, 7.2), m_conc)
	_add_mesh_box(surf, "CollarLipN", Vector3(10.0, 0.05, 12.4), Vector3(10.6, 0.12, 0.26), Vector3.ZERO, m_edge)
	_add_mesh_box(surf, "CollarLipS", Vector3(10.0, 0.05, 19.6), Vector3(10.6, 0.12, 0.26), Vector3.ZERO, m_edge)

	# North Collar Hall facade (z = 0.4, y = 0..8m) with AP_Nave(12x8) portal x: 4..16, y: 0..7.0
	_add_solid_box(surf, "CollarNorth_L", Vector3(2.0, 4.0, wt * 0.5), Vector3(4.0, 8.0, wt), m_brick)
	_add_solid_box(surf, "CollarNorth_R", Vector3(18.0, 4.0, wt * 0.5), Vector3(4.0, 8.0, wt), m_brick)
	_add_solid_box(surf, "CollarNorth_Lint", Vector3(10.0, 7.5, wt * 0.5), Vector3(12.0, 1.0, wt), m_brick)
	_add_mesh_box(surf, "CollarNorth_Beam", Vector3(10.0, 7.05, wt * 0.5), Vector3(12.6, 0.36, wt + 0.16), Vector3.ZERO, m_truss)
	_add_mesh_cyl(surf, "CollarSignalBell", Vector3(4.6, 2.6, 1.15), 0.22, 0.30, Vector3.ZERO, m_brass, 12)
	_add_mesh_box(surf, "CollarDepthBoard", Vector3(15.4, 2.8, 1.10), Vector3(0.95, 1.40, 0.08), Vector3.ZERO, m_sign)

	# Rear Koepe Winding Engine House Brick Shell (z = 22..32m, y = 0..12m)
	# South wall (z = 31.6) with AP_Nave(12x8) portal x: 4..16, y: 0..7.0
	_add_solid_box(surf, "EngineSouth_L", Vector3(2.0, 6.0, d - wt * 0.5), Vector3(4.0, 12.0, wt), m_brick)
	_add_solid_box(surf, "EngineSouth_R", Vector3(18.0, 6.0, d - wt * 0.5), Vector3(4.0, 12.0, wt), m_brick)
	_add_solid_box(surf, "EngineSouth_Above", Vector3(10.0, 9.5, d - wt * 0.5), Vector3(12.0, 5.0, wt), m_brick)
	_add_mesh_box(surf, "EngineSouth_Beam", Vector3(10.0, 7.05, d - wt * 0.5), Vector3(12.6, 0.36, wt + 0.16), Vector3.ZERO, m_truss)
	# East & West brick walls of Engine House & Collar Hall (y = 0..8m on collar, 0..12m on engine house)
	_add_solid_box(surf, "EngineWest_Wall", Vector3(wt * 0.5, 6.0, 27.0), Vector3(wt, 12.0, 10.0), m_brick)
	_add_solid_box(surf, "EngineEast_Wall", Vector3(w - wt * 0.5, 6.0, 27.0), Vector3(wt, 12.0, 10.0), m_brick)
	_add_solid_box(surf, "CollarWest_Low", Vector3(wt * 0.5, 4.0, 11.0), Vector3(wt, 8.0, 21.2), m_brick)
	_add_solid_box(surf, "CollarEast_Low", Vector3(w - wt * 0.5, 4.0, 11.0), Vector3(wt, 8.0, 21.2), m_brick)
	# Engine House roof steel trusses (y = 11.6m)
	for rz: float in [23.0, 26.8, 30.6]:
		_add_mesh_box(surf, "EngineRoofTruss_%d" % int(rz), Vector3(10.0, 11.6, rz), Vector3(18.8, 0.55, 0.42), Vector3.ZERO, m_truss)

	# Giant Koepe Friction-Wheel Winding Drum & Drive Bed (center = (10.0, 3.6, 26.8))
	var koepe := Node3D.new()
	koepe.name = "KoepeFrictionWinder"
	koepe.position = Vector3(10.0, 0.0, 26.8)
	surf.add_child(koepe)
	# Solid concrete drive bed & bearing pedestals (StaticBody3D)
	_add_solid_box(koepe, "WinderBedPlinth", Vector3(0.0, 0.70, 0.0), Vector3(8.6, 1.40, 4.4), m_conc)
	_add_solid_box(koepe, "BearingPedestalL", Vector3(-3.0, 2.40, 0.0), Vector3(1.2, 2.20, 2.6), m_truss)
	_add_solid_box(koepe, "BearingPedestalR", Vector3(3.0, 2.40, 0.0), Vector3(1.2, 2.20, 2.6), m_truss)
	# Giant 4.6m diameter friction drum + drive shaft + dual brake calipers + brass hydraulic pipes
	_add_mesh_cyl(koepe, "FrictionDrumMain", Vector3(0.0, 3.50, 0.0), 2.30, 2.60, Vector3(0.0, 0.0, PI * 0.5), m_truss, 24)
	_add_mesh_cyl(koepe, "FrictionGrooveRingL", Vector3(-0.75, 3.50, 0.0), 2.36, 0.24, Vector3(0.0, 0.0, PI * 0.5), m_edge, 24)
	_add_mesh_cyl(koepe, "FrictionGrooveRingR", Vector3(0.75, 3.50, 0.0), 2.36, 0.24, Vector3(0.0, 0.0, PI * 0.5), m_edge, 24)
	_add_mesh_cyl(koepe, "WinderDriveShaft", Vector3(0.0, 3.50, 0.0), 0.36, 7.60, Vector3(0.0, 0.0, PI * 0.5), m_edge, 14)
	_add_mesh_box(koepe, "BrakeCaliperN", Vector3(0.0, 2.80, -2.35), Vector3(2.8, 1.60, 0.45), Vector3.ZERO, m_truss)
	_add_mesh_box(koepe, "BrakeCaliperS", Vector3(0.0, 2.80, 2.35), Vector3(2.8, 1.60, 0.45), Vector3.ZERO, m_truss)
	_add_mesh_cyl(koepe, "HydraulicPipe_F01", Vector3(6.8, 3.2, 0.0), 0.14, 6.4, Vector3.ZERO, m_brass, 10)

# ── 4. 0.5m Solid Cage-Guide Divider Beam between Twin Cages ──────────────────

func _build_cage_guide_divider(
	root: Node3D,
	m_brick: StandardMaterial3D,
	m_truss: StandardMaterial3D,
	m_edge: StandardMaterial3D
) -> void:
	var div := Node3D.new()
	div.name = "CageGuideDivider_05m"
	root.add_child(div)

	var cx := shaft_center_xz.x
	var cz := shaft_center_xz.y
	var div_bot := pit_bottom_y
	var div_top := 24.0
	var div_h := div_top - div_bot
	var div_mid_y := (div_bot + div_top) * 0.5

	# Continuous 0.5m thick solid bunton divider separating Cage A (west) & Cage B (east)
	_add_solid_box(div, "DividerSolidWall_05m", Vector3(cx, div_mid_y, cz), Vector3(0.50, div_h, 7.0), m_truss)
	# Brick reinforcement base inside underground pit (-12..0m)
	_add_mesh_box(div, "DividerBrickPlinth", Vector3(cx, -6.0, cz), Vector3(0.56, 12.0, 6.8), Vector3.ZERO, m_brick)
	# Twin bright-steel vertical cage guide rails on both A & B faces
	for sx: float in [-0.28, 0.28]:
		for sz: float in [-1.8, 1.8]:
			_add_mesh_box(div, "GuideRail_%d_%d" % [int(sx > 0.0), int(sz > 0.0)], Vector3(cx + sx, div_mid_y, cz + sz), Vector3(0.10, div_h, 0.14), Vector3.ZERO, m_edge)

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

func _add_beam_between(parent: Node3D, node_name: String, p0: Vector3, p1: Vector3, w: float, h: float, mat_res: Material, with_col: bool) -> Node3D:
	var delta := p1 - p0
	var length := delta.length()
	if length < 0.05:
		return Node3D.new()
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = Vector3(w, h, length)
	mi.mesh = b
	var dir := delta / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.98 else Vector3.RIGHT
	var basis := Basis.looking_at(dir, up)
	mi.transform = Transform3D(basis, (p0 + p1) * 0.5)
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	if with_col:
		var sb := StaticBody3D.new()
		sb.name = node_name + "_Body"
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(w, h, length)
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

func _add_mesh_cyl(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, rot: Vector3, mat_res: Material, segs: int = 12) -> MeshInstance3D:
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
