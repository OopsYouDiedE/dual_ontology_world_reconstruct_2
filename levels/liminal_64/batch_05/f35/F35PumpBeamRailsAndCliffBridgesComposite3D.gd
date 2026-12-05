@tool
class_name F35PumpBeamRailsAndCliffBridgesComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F35 · 海崖嵌壁锡矿与海底矿道 (S08-09) — SA-03 外露蒸汽抽水摇臂、45° 运矿斜井轨、跨海蚀沟铁桥与 E3 出矿桥
## 统一坐标系：X in [0..20m], Y in [-16..+12m], Z in [0..40m]
## 建筑规范：
##   - 外露康沃尔抽水摇臂自 E2(+8m) 探出悬崖，垂向泵杆直达 E-4(-16m)，旁挂铸铁排水总管直泻向 F36；
##   - 45° 运矿斜井独立矿车轨槽口填平防卡脚，与步行通道分流；
##   - 跨海蚀沟铁桥视觉宽 0.65m / 平顶 BoxShape3D 碰撞宽 1.15m，可走面全入 &"walkable" 组。

const F35Mats = preload("res://levels/liminal_64/batch_05/f35/F35Materials.gd")

@export_enum("A_CanonicalCliffTinMine", "B_FullPumpDrainP3W0", "C_PumpFailSeaFloodP0W3")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_timber: StandardMaterial3D
var _mat_cliff: StandardMaterial3D
var _mat_ledge: StandardMaterial3D
var _mat_coping: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_iron: StandardMaterial3D
var _mat_verdigris: StandardMaterial3D
var _mat_sea: StandardMaterial3D
var _mat_lamp: StandardMaterial3D


func plan_kind() -> String:
	return "f35_pump_beam_rails_and_cliff_bridges"


func shape_key() -> Array:
	return ["f35_pump_beam_bridges", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(1.5, 2.0),
		Vector2(19.2, 2.0),
		Vector2(19.2, 40.0),
		Vector2(1.5, 40.0),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F35PumpBeamRailsAndCliffBridges"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_cornish_beam_engine_and_f36_drain(root)
	_build_45deg_ore_incline_rails(root)
	_build_e2_galleries_chasm_bridge_and_e3_ore_bridge(root)
	_build_variant_overlays(root)


func _init_materials() -> void:
	_mat_timber = F35Mats.tar_black_mine_timber()
	_mat_cliff = F35Mats.dark_hornfels_cliff_rock()
	_mat_ledge = F35Mats.light_gray_crushed_rock_ledge()
	_mat_coping = F35Mats.salt_bleached_granite_coping()
	_mat_brass = F35Mats.brass_pump_valve_and_porcelain_depth()
	_mat_iron = F35Mats.cast_iron_pump_bob_and_rails()
	_mat_verdigris = F35Mats.verdigris_waterline_stone()
	_mat_sea = F35Mats.atlantic_tidal_seawater()
	_mat_lamp = F35Mats.warm_carbide_lamp_glass()


# ==============================================================================
# 1. 外露康沃尔蒸汽抽水摇臂 (Beam Engine Bob)、垂向泵杆 (至 E-4=-16m) 与直泻 F36 排水总管
# ==============================================================================
func _build_cornish_beam_engine_and_f36_drain(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "CornishBeamEngineAndF36Drain"
	parent.add_child(g)

	var is_full_drain_b: bool = (variant_mode == 1)
	var is_pump_fail_c: bool = (variant_mode == 2)

	# 摇臂支座花岗岩山墙 (Bob Wall @ X = 7.4, Z = 12.0, Y = 4.0 .. 9.1m)
	_add_box(g, "BobWallGranitePier", Vector3(7.4, 6.55, 12.0), Vector3(1.40, 5.10, 2.20), _mat_cliff, true, false)
	_add_box(g, "BobWallCapStone", Vector3(7.4, 9.22, 12.0), Vector3(1.56, 0.28, 2.36), _mat_coping, true, false)
	_add_cylinder(g, "BobTrunnionBearing",
		Vector3(7.4, 9.55, 12.0), 0.34, 1.45, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0), false)

	# 康沃尔巨型菱形铸铁抽水摇臂 (从 X=3.4 室内汽缸端探出至 X=13.2 悬崖抽水井口)
	var bob_tilt: float = 0.08
	if is_full_drain_b:
		bob_tilt = 0.20  # 高压抽排满冲程扬起
	elif is_pump_fail_c:
		bob_tilt = -0.22 # 停机塌头下坠

	var bob_pivot := Node3D.new()
	bob_pivot.name = "CornishBeamBobPivot"
	bob_pivot.position = Vector3(7.4, 9.55, 12.0)
	bob_pivot.rotation.z = bob_tilt
	g.add_child(bob_pivot)

	# 双片并联菱形铸铁摇臂主梁
	for dz: float in [-0.38, 0.38]:
		_add_box(bob_pivot, "BobMainSpine_%.2f" % dz, Vector3(0.9, 0.0, dz), Vector3(10.0, 0.62, 0.16), _mat_iron, false, false)
		_add_strut(bob_pivot, "BobTopRibW_%.2f" % dz, Vector3(-4.0, 0.15, dz), Vector3(0.0, 1.35, dz), 0.18, _mat_iron)
		_add_strut(bob_pivot, "BobTopRibE_%.2f" % dz, Vector3(0.0, 1.35, dz), Vector3(5.8, 0.15, dz), 0.18, _mat_iron)
		_add_strut(bob_pivot, "BobBotRibW_%.2f" % dz, Vector3(-4.0, -0.15, dz), Vector3(0.0, -1.15, dz), 0.18, _mat_iron)
		_add_strut(bob_pivot, "BobBotRibE_%.2f" % dz, Vector3(0.0, -1.15, dz), Vector3(5.8, -0.15, dz), 0.18, _mat_iron)
	# 摇臂鼻端黄铜连杆销轴与尾端平衡配重铁块
	_add_cylinder(bob_pivot, "BobNosePin", Vector3(5.8, 0.0, 0.0), 0.24, 1.15, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0), false)
	_add_box(bob_pivot, "BobTailCounterweight", Vector3(-3.8, -0.15, 0.0), Vector3(1.10, 1.25, 1.05), _mat_iron, false, false)

	# 垂向铸铁泵杆 (Spear Rod：从摇臂鼻端 X=13.2, Y=+9.5m 直插海底 E-4=-16.0m，全长 25.5m)
	var rod_y_shift: float = sin(bob_tilt) * 5.8
	_add_cylinder(g, "VerticalCastIronPumpRod",
		Vector3(13.2, -3.25 + rod_y_shift * 0.5, 12.0), 0.16, 25.5 + rod_y_shift, _mat_iron, Vector3.ZERO, true)
	# 每 4.0m 一道黄铜联轴节与抽水井焦油木导向框
	for ry: float in [-14.0, -10.0, -6.0, -2.0, 2.0, 6.0]:
		_add_cylinder(g, "PumpRodCoupling_%.0f" % ry, Vector3(13.2, ry, 12.0), 0.24, 0.28, _mat_brass, Vector3.ZERO, false)
		_add_box(g, "PumpShaftGuideTimberN_%.0f" % ry, Vector3(13.2, ry, 11.15), Vector3(1.8, 0.24, 0.24), _mat_timber, false, false)
		_add_box(g, "PumpShaftGuideTimberS_%.0f" % ry, Vector3(13.2, ry, 12.85), Vector3(1.8, 0.24, 0.24), _mat_timber, false, false)

	# 井壁白瓷/黄铜水深尺标 (贯通 Y = -14 .. +8m)
	_add_box(g, "ShaftPorcelainDepthBoard", Vector3(12.25, -3.0, 11.05), Vector3(0.10, 22.0, 0.34), _mat_brass, false, false)

	# --------------------------------------------------------------------------
	# 旁挂铸铁排水总管：自海底 E-4(-16m) 垂直抽升至 Y=+4.6m，弯头后沿崖壁直泻南端 F36 (Z=40.0m)
	# --------------------------------------------------------------------------
	_add_cylinder(g, "DewateringRiserPipe",
		Vector3(14.35, -5.7, 12.0), 0.28, 20.6, _mat_iron, Vector3.ZERO, true)
	_add_cylinder(g, "DewateringCheckValve",
		Vector3(14.35, 4.65, 12.0), 0.38, 0.65, _mat_brass, Vector3.ZERO, true)
	# 沿悬崖向南倾斜直泻向 F36 (Z = 12.0 -> 40.0m, Y = +4.65 -> -1.80m)
	_add_strut(g, "F36DrainDischargeMain",
		Vector3(14.35, 4.65, 12.0), Vector3(14.35, -1.80, 40.0), 0.52, _mat_iron)
	# 每 7m 一道崖壁锚固箍环与铜绿渗水石墩
	for dz: float in [16.0, 23.0, 30.0, 37.0]:
		var t: float = (dz - 12.0) / 28.0
		var dy: float = lerpf(4.65, -1.80, t)
		_add_box(g, "DrainPipeCliffBracket_%.0f" % dz,
			Vector3(14.35, dy - 0.55, dz), Vector3(0.85, 0.70, 0.55), _mat_verdigris, true, false)


# ==============================================================================
# 2. 45° 穿海运矿斜井独立矿车轨 (轨道槽填平防卡脚，与步行联络斜井完全分流)
# ==============================================================================
func _build_45deg_ore_incline_rails(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "OreIncline45DegRails"
	parent.add_child(g)

	# 45° 运矿斜井：从井口 (5.4, 8.0, 16.0) 精确按 45° 俯冲至海底 (5.4, -16.0, 40.0)
	var p_top := Vector3(5.4, 8.0, 16.0)
	var p_bot := Vector3(5.4, -16.0, 40.0)
	var diff: Vector3 = p_bot - p_top
	var total_len: float = diff.length() # 24 * sqrt(2) ≈ 33.94m
	var mid: Vector3 = (p_top + p_bot) * 0.5
	var pitch: float = PI * 0.25 # 精确 45°

	# 填平碎石道床底板 (轨道槽全填平防卡脚！统一平滑 BoxShape3D 碰撞)
	var bed := MeshInstance3D.new()
	bed.name = "InclineFlushedBallastBed"
	var bbm := BoxMesh.new()
	bbm.size = Vector3(1.85, 0.28, total_len)
	bed.mesh = bbm
	bed.material_override = _mat_ledge
	bed.position = mid - Vector3(0.0, 0.14, 0.0)
	bed.rotation = Vector3(pitch, 0.0, 0.0)
	g.add_child(bed)

	var bed_body := StaticBody3D.new()
	bed_body.name = "InclineBallast_Col"
	bed_body.position = mid - Vector3(0.0, 0.14, 0.0)
	bed_body.rotation = Vector3(pitch, 0.0, 0.0)
	var bed_col := CollisionShape3D.new()
	var bed_shape := BoxShape3D.new()
	bed_shape.size = Vector3(1.85, 0.28, total_len)
	bed_col.shape = bed_shape
	bed_body.add_child(bed_col)
	g.add_child(bed_body)

	# 双列嵌平铸铁矿车钢轨 (与道床齐平微凸 0.03m，绝不设卡脚凹槽！)
	for dx: float in [-0.55, 0.55]:
		_add_strut(g, "InclineOreRail_%.2f" % dx,
			p_top + Vector3(dx, 0.02, 0.0), p_bot + Vector3(dx, 0.02, 0.0), 0.08, _mat_iron)

	# 沿 45° 斜井每 3.0m 一道焦油木门框棚架 (与一侧步行斜井清晰物理分流)
	for k: int in range(11):
		var t: float = float(k) / 10.0
		var pt: Vector3 = p_top.lerp(p_bot, t)
		_add_box(g, "InclineTimberSetW_%d" % k, pt + Vector3(-1.02, 1.25, 0.0), Vector3(0.22, 2.6, 0.22), _mat_timber, true, false)
		_add_box(g, "InclineTimberSetE_%d" % k, pt + Vector3(1.02, 1.25, 0.0), Vector3(0.22, 2.6, 0.22), _mat_timber, true, false)
		_add_box(g, "InclineTimberCap_%d" % k, pt + Vector3(0.0, 2.55, 0.0), Vector3(2.30, 0.24, 0.24), _mat_timber, false, false)

	# 独立运矿轨上的静态停驻铸铁矿车与提升钢缆
	var cart := Node3D.new()
	cart.name = "ParkedOreSkipCart"
	cart.position = p_top.lerp(p_bot, 0.35) + Vector3(0.0, 0.55, 0.0)
	cart.rotation = Vector3(pitch, 0.0, 0.0)
	g.add_child(cart)
	_add_box(cart, "OreSkipBody", Vector3.ZERO, Vector3(1.22, 0.85, 1.65), _mat_iron, true, false)
	_add_box(cart, "OreLoadHeap", Vector3(0.0, 0.45, 0.0), Vector3(1.05, 0.24, 1.40), _mat_cliff, false, false)
	_add_strut(g, "OreSkipHaulageCable",
		p_top.lerp(p_bot, 0.35) + Vector3(0.0, 0.45, 0.0), Vector3(5.4, 13.1, 15.8), 0.05, _mat_iron)


# ==============================================================================
# 3. E2(+8m) 引擎房摇臂检修廊、跨海蚀沟铁桥 (视觉 0.65m / 碰撞 1.15m) 与 E3(+12m) 高架出矿桥
# ==============================================================================
func _build_e2_galleries_chasm_bridge_and_e3_ore_bridge(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E2GalleriesChasmBridgeAndE3OreBridge"
	parent.add_child(g)

	# ---- E2(+8.0m) 引擎房摇臂检修廊 (环绕摇臂山墙 X in [7.2..14.6], Z in [7.4..16.6]) ----
	_add_walkable_deck(g, "E2BobGalleryNorth",
		Vector3(10.9, 8.0, 8.30), Vector3(7.4, 0.24, 1.80), _mat_ledge, _mat_coping)
	_add_walkable_deck(g, "E2BobGallerySouth",
		Vector3(10.9, 8.0, 15.70), Vector3(7.4, 0.24, 1.80), _mat_ledge, _mat_coping)
	_add_walkable_deck(g, "E2BobGalleryEastRim",
		Vector3(14.8, 8.0, 12.0), Vector3(1.60, 0.24, 9.20), _mat_iron, _mat_coping)
	# 检修廊栏杆与节气黄铜阀台
	_add_iron_railing(g, "E2BobRailN", Vector3(7.2, 8.12, 7.46), Vector3(15.55, 8.12, 7.46), 1.05)
	_add_iron_railing(g, "E2BobRailS", Vector3(7.2, 8.12, 16.54), Vector3(15.55, 8.12, 16.54), 1.05)
	_add_iron_railing(g, "E2BobRailE", Vector3(15.55, 8.12, 7.46), Vector3(15.55, 8.12, 16.54), 1.05)
	_add_torus(g, "SteamThrottleBrassWheel", Vector3(8.5, 9.15, 8.95), 0.24, 0.32, _mat_brass, Vector3.ZERO)
	_build_carbide_lamp(g, "E2BobGalleryLampN", Vector3(14.9, 8.12, 7.8))
	_build_carbide_lamp(g, "E2BobGalleryLampS", Vector3(14.9, 8.12, 16.2))

	# ---- 跨海蚀沟铁桥 (Y = +8.0m, Z = 22.0m, 跨 X in [6.8..18.2]) ----
	# 严格遵循规范：视觉宽 0.65m / 平顶 BoxShape3D 碰撞宽 1.15m，入 &"walkable" 组！
	var ch_mi := MeshInstance3D.new()
	ch_mi.name = "ChasmIronBridgeVisual"
	var ch_bm := BoxMesh.new()
	ch_bm.size = Vector3(11.4, 0.22, 0.65)
	ch_mi.mesh = ch_bm
	ch_mi.material_override = _mat_iron
	ch_mi.position = Vector3(12.5, 8.0, 22.0)
	g.add_child(ch_mi)

	var ch_body := StaticBody3D.new()
	ch_body.name = "ChasmIronBridge_WalkableCol"
	ch_body.add_to_group(&"walkable")
	ch_body.position = Vector3(12.5, 8.0, 22.0)
	var ch_col := CollisionShape3D.new()
	var ch_shape := BoxShape3D.new()
	ch_shape.size = Vector3(11.4, 0.24, 1.15) # 精确 1.15m 可走碰撞宽
	ch_col.shape = ch_shape
	ch_body.add_child(ch_col)
	g.add_child(ch_body)

	# 跨海蚀沟铁桥双侧窄铁栏与下腹斜撑钢臂
	_add_iron_railing(g, "ChasmBridgeRailN", Vector3(7.0, 8.11, 21.68), Vector3(18.0, 8.11, 21.68), 1.00)
	_add_iron_railing(g, "ChasmBridgeRailS", Vector3(7.0, 8.11, 22.32), Vector3(18.0, 8.11, 22.32), 1.00)
	_add_strut(g, "ChasmBridgeStrutW", Vector3(6.8, 4.4, 22.0), Vector3(10.6, 7.9, 22.0), 0.22, _mat_iron)
	_add_strut(g, "ChasmBridgeStrutE", Vector3(18.2, 4.4, 22.0), Vector3(14.4, 7.9, 22.0), 0.22, _mat_iron)
	_build_carbide_lamp(g, "ChasmBridgeLampW", Vector3(7.1, 8.11, 21.68))
	_build_carbide_lamp(g, "ChasmBridgeLampE", Vector3(17.9, 8.11, 21.68))

	# 东崖衔接石栈道 (X in [16.8..19.0], Z in [12.0..34.0], Y = +8.0m) 与登顶楼梯至 E3(+12.0m)
	_add_walkable_deck(g, "E2EastCliffLedgeWalk",
		Vector3(17.9, 8.0, 23.0), Vector3(2.20, 0.26, 22.0), _mat_ledge, _mat_coping)
	_build_mine_stair_flight(g, "StairE2ToE3EastCliff",
		Vector3(17.9, 8.0, 25.0), Vector3(17.9, 12.0, 32.0), 1.25)

	# ---- E3(+12.0m) 高架出矿桥 (横跨井口与 45° 斜井天轮架 X in [2.0..18.8], Z = 16.0m + 东侧出矿栈桥) ----
	_add_walkable_deck(g, "E3HighOreTrestleBridge",
		Vector3(10.4, 12.0, 16.0), Vector3(16.8, 0.26, 2.40), _mat_timber, _mat_coping)
	_add_walkable_deck(g, "E3EastOreRunway",
		Vector3(17.4, 12.0, 20.0), Vector3(2.60, 0.26, 32.0), _mat_timber, _mat_coping)
	# E3 出矿桥双侧护栏与填平矿轨
	_add_iron_railing(g, "E3OreBridgeRailN", Vector3(2.2, 12.13, 14.85), Vector3(16.2, 12.13, 14.85), 1.05)
	_add_iron_railing(g, "E3OreBridgeRailS", Vector3(2.2, 12.13, 17.15), Vector3(16.2, 12.13, 17.15), 1.05)
	_add_iron_railing(g, "E3EastRunwayRailW1", Vector3(16.15, 12.13, 4.2), Vector3(16.15, 12.13, 14.85), 1.05)
	_add_iron_railing(g, "E3EastRunwayRailW2", Vector3(16.15, 12.13, 17.15), Vector3(16.15, 12.13, 35.8), 1.05)
	# 斜井井口铸铁天轮架 (Headframe Sheave @ X=5.4, Y=13.2, Z=15.8)
	_add_strut(g, "HeadframeLegW", Vector3(4.3, 12.1, 15.8), Vector3(5.4, 14.2, 15.8), 0.20, _mat_timber)
	_add_strut(g, "HeadframeLegE", Vector3(6.5, 12.1, 15.8), Vector3(5.4, 14.2, 15.8), 0.20, _mat_timber)
	_add_torus(g, "HeadframeSheaveWheel", Vector3(5.4, 13.3, 15.8), 0.68, 0.84, _mat_iron, Vector3(0.0, 0.0, PI * 0.5))


# ==============================================================================
# 4. 变体专属叠加层 (变体 B 满载排涝瀑流 / 变体 C 泵停海水倒灌淹没)
# ==============================================================================
func _build_variant_overlays(parent: Node3D) -> void:
	if variant_mode == 1:
		# 变体 B (B_FullPumpDrainP3W0)：F36 排水总管出口奔涌高流量排水柱 + 亮灯标
		var g := Node3D.new()
		g.name = "VariantB_FullPumpDrain"
		parent.add_child(g)
		_add_cylinder(g, "F36DrainDischargeCascade",
			Vector3(14.35, -5.8, 39.6), 0.48, 8.2, _mat_sea, Vector3.ZERO, false, false)
		_add_sphere(g, "PumpFullPressureBeacon", Vector3(7.4, 10.6, 12.0), 0.24, _mat_lamp)

	elif variant_mode == 2:
		# 变体 C (C_PumpFailSeaFloodP0W3)：海水倒灌淹没海底矿道与海蚀沟 (Y = -7.5m，禁用阴影)
		var g := Node3D.new()
		g.name = "VariantC_SeaFloodP0W3"
		parent.add_child(g)
		_add_box(g, "SeaFloodHighTidePlane",
			Vector3(10.0, -7.5, 20.0), Vector3(19.6, 0.14, 39.6), _mat_sea, false, false, false)
		_add_box(g, "ChasmWaveSurgeSpray",
			Vector3(12.5, -5.2, 22.0), Vector3(6.4, 4.2, 3.2), _mat_sea, false, false, false)


# ==============================================================================
# 通用构建辅助方法 (严格类型、可走面入 &"walkable" 组)
# ==============================================================================
func _build_mine_stair_flight(
	parent: Node3D,
	stair_name: String,
	p_start: Vector3,
	p_end: Vector3,
	width: float
) -> void:
	var g := Node3D.new()
	g.name = stair_name
	parent.add_child(g)

	var diff: Vector3 = p_end - p_start
	var horiz_len: float = Vector2(diff.x, diff.z).length()
	var total_len: float = diff.length()
	if total_len < 0.1:
		return

	var dir_h: Vector3 = Vector3(diff.x, 0.0, diff.z).normalized()
	var side_vec: Vector3 = Vector3(-dir_h.z, 0.0, dir_h.x) * (width * 0.46)
	_add_strut(g, "StringerL", p_start + side_vec, p_end + side_vec, 0.12, _mat_timber)
	_add_strut(g, "StringerR", p_start - side_vec, p_end - side_vec, 0.12, _mat_timber)
	_add_strut(g, "HandrailL",
		p_start + side_vec + Vector3(0.0, 1.0, 0.0),
		p_end + side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_coping)
	_add_strut(g, "HandrailR",
		p_start - side_vec + Vector3(0.0, 1.0, 0.0),
		p_end - side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_coping)

	var steps: int = maxi(4, int(round(absf(diff.y) / 0.25)))
	var tread_depth: float = horiz_len / float(steps) + 0.05
	var yaw: float = atan2(diff.x, diff.z)
	for i: int in range(steps):
		var t: float = (float(i) + 0.5) / float(steps)
		var sp: Vector3 = p_start.lerp(p_end, t)
		var tread := MeshInstance3D.new()
		tread.name = "Tread_%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(width, 0.06, tread_depth)
		tread.mesh = box
		tread.material_override = _mat_coping if (i % 3 == 0) else _mat_timber
		tread.position = sp
		tread.rotation.y = yaw
		g.add_child(tread)

	var ramp_body := StaticBody3D.new()
	ramp_body.name = "StairWalkableClip"
	ramp_body.add_to_group(&"walkable")
	ramp_body.position = (p_start + p_end) * 0.5 - Vector3(0.0, 0.06, 0.0)
	var pitch: float = atan2(diff.y, horiz_len)
	ramp_body.rotation = Vector3(-pitch, yaw, 0.0)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.14, total_len)
	col.shape = shape
	ramp_body.add_child(col)
	g.add_child(ramp_body)


func _build_carbide_lamp(parent: Node3D, lamp_name: String, base_pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = lamp_name
	g.position = base_pos
	parent.add_child(g)

	_add_cylinder(g, "Post", Vector3(0.0, 0.80, 0.0), 0.045, 1.60, _mat_iron, Vector3.ZERO, false)
	_add_sphere(g, "CarbideGlow", Vector3(0.0, 1.72, 0.0), 0.15, _mat_lamp)


func _add_walkable_deck(
	parent: Node3D,
	deck_name: String,
	center: Vector3,
	size: Vector3,
	main_mat: Material,
	edge_mat: Material
) -> void:
	_add_box(parent, deck_name, center, size, main_mat, true, true)
	if size.x >= size.z:
		_add_box(parent, deck_name + "_EdgeN",
			Vector3(center.x, center.y + size.y * 0.5 + 0.012, center.z - size.z * 0.5 + 0.06),
			Vector3(size.x, 0.024, 0.12), edge_mat, false, false)
		_add_box(parent, deck_name + "_EdgeS",
			Vector3(center.x, center.y + size.y * 0.5 + 0.012, center.z + size.z * 0.5 - 0.06),
			Vector3(size.x, 0.024, 0.12), edge_mat, false, false)
	else:
		_add_box(parent, deck_name + "_EdgeW",
			Vector3(center.x - size.x * 0.5 + 0.06, center.y + size.y * 0.5 + 0.012, center.z),
			Vector3(0.12, 0.024, size.z), edge_mat, false, false)
		_add_box(parent, deck_name + "_EdgeE",
			Vector3(center.x + size.x * 0.5 - 0.06, center.y + size.y * 0.5 + 0.012, center.z),
			Vector3(0.12, 0.024, size.z), edge_mat, false, false)


func _add_iron_railing(parent: Node3D, rail_name: String, p0: Vector3, p1: Vector3, height: float) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.05:
		return
	var g := Node3D.new()
	g.name = rail_name
	parent.add_child(g)

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.045, _mat_coping)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.032, _mat_iron)

	var posts: int = maxi(2, int(ceil(length / 1.8)) + 1)
	for i: int in range(posts):
		var t: float = float(i) / float(posts - 1)
		var pos: Vector3 = p0.lerp(p1, t)
		_add_box(g, "Post_%d" % i,
			pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.06, height, 0.06), _mat_iron, false, false)

	var mid: Vector3 = (p0 + p1) * 0.5 + Vector3(0.0, height * 0.5, 0.0)
	var body := StaticBody3D.new()
	body.name = "RailCollider"
	body.position = mid
	body.rotation.y = atan2(diff.x, diff.z)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.08, height, length)
	col.shape = shape
	body.add_child(col)
	g.add_child(body)


func _add_box(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	size: Vector3,
	mat: Material,
	with_collider: bool,
	is_walkable: bool,
	cast_shadows: bool = true
) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	if with_collider:
		var body := StaticBody3D.new()
		body.name = node_name + "_Col"
		body.position = center
		if is_walkable:
			body.add_to_group(&"walkable")
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		col.shape = shape
		body.add_child(col)
		parent.add_child(body)


func _add_cylinder(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot: Vector3,
	with_collider: bool,
	cast_shadows: bool = true
) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 18
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	mi.rotation = rot
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)

	if with_collider:
		var body := StaticBody3D.new()
		body.name = node_name + "_Col"
		body.position = center
		body.rotation = rot
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = radius
		shape.height = height
		col.shape = shape
		body.add_child(col)
		parent.add_child(body)


func _add_sphere(parent: Node3D, node_name: String, center: Vector3, radius: float, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _add_torus(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	inner_r: float,
	outer_r: float,
	mat: Material,
	rot: Vector3
) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_r
	mesh.outer_radius = outer_r
	mesh.rings = 20
	mesh.ring_segments = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	mi.rotation = rot
	parent.add_child(mi)


func _add_strut(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	thickness: float,
	mat: Material
) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.01:
		return
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = Vector3(thickness, thickness, length)
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = (p0 + p1) * 0.5
	var dir: Vector3 = diff / length
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	mi.basis = Basis.looking_at(dir, up_ref)
	parent.add_child(mi)
