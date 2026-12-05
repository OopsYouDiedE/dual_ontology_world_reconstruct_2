@tool
class_name F27SteppedAltarWallsAndDockFloorComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F27 · 汤普森干船坞阶梯坞壁（S05-08，贝尔法斯特汤普森干船坞，28×16×48m）
## SA-02：贝尔法斯特三级阶梯花岗岩坞壁（ab_dock_altar_ledge）、1.2m 抗浮倒拱坞底干坪、
##        北端圆弧花岗岩坞首与泵房涵洞、南端坞门槽钢密封框（精确留空 Z=44m 给 SA-04 ab_caisson_gate）。
## 统一坐标系：
##   - X in [0..28m]（逐级内收：坞口 4..24 [20m]、中阶 6..22 [16m]、下阶与坞底 8..20 [12m]）
##   - Y in [-8..+8m]（Y=-8 坞底干坪、Y=-4 下阶 ab_dock_altar_ledge、Y=0 中阶、Y=+4 坞口顶环、Y=+8 起重机天桥）
##   - Z in [0..48m]（北端圆弧坞首与泵房涵洞 0..6、主坞槽 6..42、南端浮箱坞门槽 42..48）
## 约束：全部材质使用 F27Materials，零占位；OccluderInstance3D 仅锚定实心厚坞壁内核与圆弧坞头；
##       水面、水渍贴片、探照灯罩严格 SHADOW_CASTING_SETTING_OFF。

const F27Materials := preload("res://levels/liminal_64/batch_04/f27/F27Materials.gd")

const FOOTPRINT_X: float = 28.0
const FOOTPRINT_Z: float = 48.0
const BASE_Y: float = -8.0
const TOP_Y: float = 8.0

@export_enum("A_Canonical", "B_FloodedCaissonG1", "C_CollapsedKeelFlood") var variant_mode: int = 0:
	set(value):
		if variant_mode == value:
			return
		variant_mode = value
		if Engine.is_editor_hint():
			mesh_changed()


func plan_kind() -> String:
	return "assembly"


func shape_key() -> Array:
	return [FOOTPRINT_X, FOOTPRINT_Z, BASE_Y, TOP_Y, variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(FOOTPRINT_X, 0.0, 0.0)),
		to_plan(Vector3(FOOTPRINT_X, 0.0, FOOTPRINT_Z)),
		to_plan(Vector3(0.0, 0.0, FOOTPRINT_Z)),
	])


func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F27ThompsonDryDockRoot"
	_mark_generated(root)
	add_child(root)

	_build_stepped_altar_walls(root)
	_build_dock_floor_and_keel_hatch(root)
	_build_north_curved_dock_head(root)
	_build_south_caisson_gate_frame(root)
	_build_crane_catwalk_and_ramps(root)
	_build_variant_water_and_debris(root)
	_build_keel_blocks_multimesh(root)
	_build_dock_wall_occluders(root)


# ==============================================================================
# 1. 贝尔法斯特三级阶梯花岗岩坞壁（ab_dock_altar_ledge，单级落差 4.0m、宽 2.0m）
# ==============================================================================
func _build_stepped_altar_walls(parent: Node3D) -> void:
	var g := _make_group(parent, "SteppedAltarWalls")
	var mat_wet := F27Materials.wet_dark_granite()
	var mat_dry := F27Materials.dry_pale_granite_floor()
	var mat_corner := F27Materials.polished_granite_corner()
	var mat_stain := F27Materials.dark_green_waterline_stain()
	var mat_light := F27Materials.searchlight_gas_glow()
	var mat_steel := F27Materials.riveted_steel_caisson()

	# --- Tier 1 (Y=-4.0m): 下阶 ab_dock_altar_ledge（宽 2.0m，X in [6..8] 与 [20..22]，Z in [6..42]） ---
	_add_box(g, "ab_dock_altar_ledge_W", Vector3(7.0, -6.0, 24.0), Vector3(2.0, 4.0, 36.0), mat_wet, true, true)
	_add_box(g, "ab_dock_altar_ledge_E", Vector3(21.0, -6.0, 24.0), Vector3(2.0, 4.0, 36.0), mat_wet, true, true)
	_add_box(g, "AltarCorner_LowW", Vector3(7.92, -3.96, 24.0), Vector3(0.20, 0.12, 36.0), mat_corner, false, false)
	_add_box(g, "AltarCorner_LowE", Vector3(20.08, -3.96, 24.0), Vector3(0.20, 0.12, 36.0), mat_corner, false, false)

	# --- Tier 2 (Y=0.0m): 中阶 ab_dock_altar_ledge（宽 2.0m，X in [4..6] 与 [22..24]，Z in [6..42]） ---
	_add_box(g, "ab_dock_altar_ledge_MidW", Vector3(5.0, -4.0, 24.0), Vector3(2.0, 8.0, 36.0), mat_wet, true, true)
	_add_box(g, "ab_dock_altar_ledge_MidE", Vector3(23.0, -4.0, 24.0), Vector3(2.0, 8.0, 36.0), mat_wet, true, true)
	_add_box(g, "AltarCorner_MidW", Vector3(5.92, 0.04, 24.0), Vector3(0.20, 0.12, 36.0), mat_corner, false, false)
	_add_box(g, "AltarCorner_MidE", Vector3(22.08, 0.04, 24.0), Vector3(0.20, 0.12, 36.0), mat_corner, false, false)

	# --- Tier 3 (Y=+4.0m): 坞口顶环（厚实心外坞壁 X in [0..4] 与 [24..28]，Z in [0..48]） ---
	_add_box(g, "DockCopingWall_W", Vector3(2.0, -2.0, 24.0), Vector3(4.0, 12.0, 48.0), mat_wet, true, true)
	_add_box(g, "DockCopingWall_E", Vector3(26.0, -2.0, 24.0), Vector3(4.0, 12.0, 48.0), mat_wet, true, true)
	_add_box(g, "DockCopingDeck_W", Vector3(2.0, 4.02, 24.0), Vector3(3.8, 0.08, 48.0), mat_dry, false, false)
	_add_box(g, "DockCopingDeck_E", Vector3(26.0, 4.02, 24.0), Vector3(3.8, 0.08, 48.0), mat_dry, false, false)
	_add_box(g, "AltarCorner_TopW", Vector3(3.92, 4.06, 24.0), Vector3(0.24, 0.14, 48.0), mat_corner, false, false)
	_add_box(g, "AltarCorner_TopE", Vector3(24.08, 4.06, 24.0), Vector3(0.24, 0.14, 48.0), mat_corner, false, false)

	# 水平黑绿水渍水位阶标线（3 档自然水渍带，严格不投阴影）
	var stain_levels: Array[Dictionary] = [
		{"x": 8.03, "y": -5.8, "side": "W1"},
		{"x": 19.97, "y": -5.8, "side": "E1"},
		{"x": 6.03, "y": -1.8, "side": "W2"},
		{"x": 21.97, "y": -1.8, "side": "E2"},
		{"x": 4.03, "y": 2.2, "side": "W3"},
		{"x": 23.97, "y": 2.2, "side": "E3"},
	]
	for sd: Dictionary in stain_levels:
		var sm := _add_box_mesh(g, "WaterlineStain_%s" % String(sd["side"]), Vector3(float(sd["x"]), float(sd["y"]), 24.0), Vector3(0.05, 0.42, 35.6), mat_stain)
		sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 坞口 2450K 煤气探照灯柱（零阴影）
	for lz: float in [10.0, 24.0, 38.0]:
		for lx: float in [3.2, 24.8]:
			_add_cylinder(g, "LampPost_%.0f_%.0f" % [lx, lz], Vector3(lx, 5.4, lz), 0.10, 2.8, mat_steel, Vector3.ZERO)
			var glow := _add_box_mesh(g, "SearchlightGlow_%.0f_%.0f" % [lx, lz], Vector3(lx, 6.95, lz), Vector3(0.36, 0.42, 0.36), mat_light)
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 2. 1.2m 抗浮倒拱花岗岩坞底干坪（Y=-8.0m）、排水暗沟盖板与中央龙骨墩暗门
# ==============================================================================
func _build_dock_floor_and_keel_hatch(parent: Node3D) -> void:
	var g := _make_group(parent, "DockFloorAndKeelHatch")
	var mat_dry := F27Materials.dry_pale_granite_floor()
	var mat_steel := F27Materials.riveted_steel_caisson()
	var mat_brass := F27Materials.brass_pump_wheel_and_gauge()

	# 1.2m 厚抗浮倒拱花岗岩坞底干坪（X in [8..20], Z in [6..48], Y in [-9.2..-8.0]，可走）
	_add_box(g, "DockDryFloor_1p2m", Vector3(14.0, -8.6, 27.0), Vector3(12.0, 1.2, 42.0), mat_dry, true, true)

	# 东西两侧铸铁排水暗沟盖板（X=8.8 与 X=19.2, Z in [6..42]）
	_add_box(g, "DrainTrenchGrate_W", Vector3(8.8, -7.97, 24.0), Vector3(0.75, 0.06, 35.6), mat_steel, false, false)
	_add_box(g, "DrainTrenchGrate_E", Vector3(19.2, -7.97, 24.0), Vector3(0.75, 0.06, 35.6), mat_steel, false, false)

	# 中央龙骨墩暗门（位于 (14.0, -8.0, 24.0)）
	_add_box(g, "KeelHatchFrame", Vector3(14.0, -7.95, 24.0), Vector3(2.2, 0.12, 2.2), mat_steel, true, false)
	if variant_mode != 2:
		_add_box(g, "KeelHatchLidClosed", Vector3(14.0, -7.90, 24.0), Vector3(1.85, 0.08, 1.85), mat_steel, true, true)
		_add_cylinder(g, "KeelHatchWheel", Vector3(14.0, -7.75, 24.0), 0.24, 0.08, mat_brass, Vector3.ZERO)
	else:
		# 变体 C：中央龙骨墩暗门掀开暴露（伴随 2m 灌水）
		_add_box(g, "KeelHatchLidBlown", Vector3(15.3, -7.35, 24.0), Vector3(0.12, 1.75, 1.85), mat_steel, true, false)


# ==============================================================================
# 3. 北端圆弧花岗岩坞首与泵房涵洞（Z in [0..6]）
# ==============================================================================
func _build_north_curved_dock_head(parent: Node3D) -> void:
	var g := _make_group(parent, "NorthCurvedDockHead")
	var mat_wet := F27Materials.wet_dark_granite()
	var mat_dry := F27Materials.dry_pale_granite_floor()
	var mat_corner := F27Materials.polished_granite_corner()
	var mat_steel := F27Materials.riveted_steel_caisson()
	var mat_brass := F27Materials.brass_pump_wheel_and_gauge()

	# 北端顶面环坪（Y=+4.0m，X in [4..24], Z in [0..3.0]，可走）
	_add_box(g, "NorthHeadCopingDeck", Vector3(14.0, 3.6, 1.5), Vector3(20.0, 0.8, 3.0), mat_dry, true, true)
	_add_box(g, "NorthHeadCopingEdge", Vector3(14.0, 4.05, 3.0), Vector3(20.0, 0.12, 0.24), mat_corner, false, false)

	# 6 段折面圆弧花岗岩坞首壁（沿 R=6.0m 弧线贴合 Z in [1.5..6.0]，底留中央泵房涵洞 X in [12..16], Y in [-8..-4.8]）
	_add_box(g, "DockHeadWall_W", Vector3(8.0, -2.0, 3.2), Vector3(8.0, 12.0, 5.6), mat_wet, true, false)
	_add_box(g, "DockHeadWall_E", Vector3(20.0, -2.0, 3.2), Vector3(8.0, 12.0, 5.6), mat_wet, true, false)
	# 中央涵洞上方实心弧形坞首墙（X in [12..16], Y in [-4.8..4.0]）
	_add_box(g, "DockHeadWall_CenterTop", Vector3(14.0, -0.4, 2.2), Vector3(4.2, 8.8, 4.2), mat_wet, true, false)

	# 两侧斜切圆弧倒角面（塑造经典汤普森圆弧船首轮廓）
	for side_idx: int in range(2):
		var sx: float = 9.4 if side_idx == 0 else 18.6
		var ang: float = 0.58 if side_idx == 0 else -0.58
		var facet := Node3D.new()
		facet.name = "CurvedHeadFacet_%d" % side_idx
		facet.position = Vector3(sx, -2.0, 4.8)
		facet.rotation = Vector3(0.0, ang, 0.0)
		g.add_child(facet)
		_add_box(facet, "GraniteFace", Vector3.ZERO, Vector3(3.8, 12.0, 2.4), mat_wet, true, false)

	# 泵房排水涵洞（X in [12..16], Y in [-8.0..-4.8], Z in [0..4.2]）+ 铸铁格栅与黄铜泵闸轮
	_add_box(g, "PumpCulvertFloor", Vector3(14.0, -8.4, 3.0), Vector3(4.4, 0.8, 6.0), mat_dry, true, true)
	_add_box(g, "PumpCulvertGrate", Vector3(14.0, -6.4, 4.25), Vector3(3.8, 3.0, 0.16), mat_steel, false, false)
	_add_cylinder(g, "PumpHouseBrassWheel", Vector3(14.0, -4.4, 4.38), 0.36, 0.14, mat_brass, Vector3(PI * 0.5, 0.0, 0.0))


# ==============================================================================
# 4. 南端浮箱坞门槽钢密封框（Z in [42..48]，精确留空 Z=44m 给 SA-04 ab_caisson_gate！）
# ==============================================================================
func _build_south_caisson_gate_frame(parent: Node3D) -> void:
	var g := _make_group(parent, "SouthCaissonGateFrame")
	var mat_wet := F27Materials.wet_dark_granite()
	var mat_steel := F27Materials.riveted_steel_caisson()
	var mat_brass := F27Materials.brass_pump_wheel_and_gauge()

	# 东西两侧实心花岗岩坞门墩台（X in [4..8] 与 [20..24], Z in [42..48], Y in [-8..4]）
	# 在 Z in [42.6..45.4]（以 Z=44.0 为中心宽 2.8m）形成精确门槽，中跨 X in [8..20] 全净空给 ab_caisson_gate！
	for side_idx: int in range(2):
		var sx: float = 6.0 if side_idx == 0 else 22.0
		var stag: String = "W" if side_idx == 0 else "E"
		var lip_x: float = 7.85 if side_idx == 0 else 20.15
		_add_box(g, "GatePier_N_%s" % stag, Vector3(sx, -2.0, 42.3), Vector3(4.0, 12.0, 0.6), mat_wet, true, false)
		_add_box(g, "GatePier_S_%s" % stag, Vector3(sx, -2.0, 46.7), Vector3(4.0, 12.0, 2.6), mat_wet, true, false)
		# 铆接钢密封止水门槽框（Z=42.55 与 Z=45.45 夹持 Z=44.0 浮箱门槽）
		_add_box(g, "SteelSealJambN_%s" % stag, Vector3(lip_x, -2.0, 42.55), Vector3(0.35, 12.0, 0.30), mat_steel, true, false)
		_add_box(g, "SteelSealJambS_%s" % stag, Vector3(lip_x, -2.0, 45.45), Vector3(0.35, 12.0, 0.30), mat_steel, true, false)
		# 白瓷/黄铜吃水深度尺
		_add_box(g, "DraftGauge_%s" % stag, Vector3(lip_x, -2.0, 42.15), Vector3(0.10, 11.2, 0.36), mat_brass, false, false)

	# 坞门底槛钢密封梁（Z=42.55 与 Z=45.45，Y=-8.0）
	_add_box(g, "SteelGateSill_N", Vector3(14.0, -7.95, 42.55), Vector3(12.2, 0.16, 0.32), mat_steel, true, false)
	_add_box(g, "SteelGateSill_S", Vector3(14.0, -7.95, 45.45), Vector3(12.2, 0.16, 0.32), mat_steel, true, false)


# ==============================================================================
# 5. Y=+8m 起重机天桥与阶梯防软锁石坡（<=24°）
# ==============================================================================
func _build_crane_catwalk_and_ramps(parent: Node3D) -> void:
	var g := _make_group(parent, "CraneCatwalkAndRamps")
	var mat_steel := F27Materials.riveted_steel_caisson()
	var mat_dry := F27Materials.dry_pale_granite_floor()
	var mat_corner := F27Materials.polished_granite_corner()

	# 坞口两侧起重机钢轨（X=2.4 与 X=25.6, Y=4.06, Z in [4..46]）
	_add_box(g, "CraneRail_W", Vector3(2.4, 4.08, 25.0), Vector3(0.24, 0.16, 42.0), mat_steel, false, false)
	_add_box(g, "CraneRail_E", Vector3(25.6, 4.08, 25.0), Vector3(0.24, 0.16, 42.0), mat_steel, false, false)

	# 北端 Y=+8.0m 跨坞固定起重机检修天桥（Z=7.5, X in [1.5..26.5]，可走）
	_add_box(g, "CraneGantryLeg_W", Vector3(2.4, 6.0, 7.5), Vector3(0.55, 4.0, 1.4), mat_steel, true, false)
	_add_box(g, "CraneGantryLeg_E", Vector3(25.6, 6.0, 7.5), Vector3(0.55, 4.0, 1.4), mat_steel, true, false)
	_add_box(g, "CraneSkybridge_Y8", Vector3(14.0, 7.85, 7.5), Vector3(25.0, 0.36, 2.2), mat_steel, true, true)
	_add_box(g, "SkybridgeEdge_N", Vector3(14.0, 8.05, 6.48), Vector3(24.6, 0.08, 0.14), mat_corner, false, false)
	_add_box(g, "SkybridgeEdge_S", Vector3(14.0, 8.05, 8.52), Vector3(24.6, 0.08, 0.14), mat_corner, false, false)

	# 三段贴壁 23° 登阶石坡（连通 Y=-8 -> -4 -> 0 -> +4 防软锁，全部入 walkable 组）
	_add_wall_ramp_z(g, "DockRamp_Em2_Em1", Vector3(8.9, -6.0, 12.5), Vector3(1.7, 0.40, 10.2), -0.40, mat_dry, mat_corner)
	_add_wall_ramp_z(g, "DockRamp_Em1_E0", Vector3(21.0, -2.0, 12.5), Vector3(1.8, 0.40, 10.2), -0.40, mat_dry, mat_corner)
	_add_wall_ramp_z(g, "DockRamp_E0_E1", Vector3(5.0, 2.0, 35.5), Vector3(1.8, 0.40, 10.2), 0.40, mat_dry, mat_corner)


func _add_wall_ramp_z(parent: Node3D, rname: String, pos: Vector3, size: Vector3, rot_x: float, mat_w: Material, mat_e: Material) -> void:
	var rn := Node3D.new()
	rn.name = rname
	rn.position = pos
	rn.rotation = Vector3(rot_x, 0.0, 0.0)
	parent.add_child(rn)
	_add_box(rn, "Deck", Vector3(0.0, -size.y * 0.5, 0.0), size, mat_w, true, true)
	_add_box(rn, "Edge", Vector3(0.0, 0.04, 0.0), Vector3(size.x, 0.06, size.z), mat_e, false, false)


# ==============================================================================
# 6. 三态变体水体与坍塌龙骨墩（所有水面严格 SHADOW_CASTING_SETTING_OFF）
# ==============================================================================
func _build_variant_water_and_debris(parent: Node3D) -> void:
	var g := _make_group(parent, "VariantWaterAndDebris")
	var mat_water := F27Materials.dock_harbor_water()
	var mat_keel := F27Materials.tarred_keel_block()

	if variant_mode == 1:
		# B_FloodedCaissonG1：全坞注水至 Y=+1.8m（覆盖 -8m/-4m/0m 三级阶梯，托浮浮箱坞门）
		var high_w := _add_box_mesh(g, "DockFloodWater_G1", Vector3(14.0, 1.8, 25.0), Vector3(19.8, 0.08, 41.6), mat_water)
		high_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif variant_mode == 2:
		# C_CollapsedKeelFlood：坞底 2.0m 灌水（Y=-6.0m，零阴影）+ 歪斜倾倒的焦油木龙骨墩残骸
		var flood_2m := _add_box_mesh(g, "DockFloodWater_2m", Vector3(14.0, -6.0, 25.0), Vector3(11.9, 0.08, 41.6), mat_water)
		flood_2m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for k: int in range(4):
			var kz: float = 16.0 + float(k) * 4.8
			var tilt_n := Node3D.new()
			tilt_n.name = "CollapsedKeelBlock_%d" % k
			tilt_n.position = Vector3(13.2 + float(k % 2) * 1.6, -7.2, kz)
			tilt_n.rotation = Vector3(0.24, 0.45 * float(k + 1), 0.36)
			g.add_child(tilt_n)
			_add_box(tilt_n, "Timber", Vector3.ZERO, Vector3(2.8, 1.1, 1.0), mat_keel, true, false)


# ==============================================================================
# 7. 中央焦油木龙骨墩列 MultiMeshInstance3D 合批（避开 Z=24m 中央暗门）
# ==============================================================================
func _build_keel_blocks_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	for i: int in range(15):
		var kz: float = 9.0 + float(i) * 2.2
		if absf(kz - 24.0) < 2.4:
			continue
		if variant_mode == 2 and kz > 15.0 and kz < 32.0:
			continue
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(14.0, -7.45, kz)))

	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(2.6, 1.1, 0.85)
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "KeelBlockRow_MM"
	mmi.multimesh = mm
	mmi.material_override = F27Materials.tarred_keel_block()
	parent.add_child(mmi)


# ==============================================================================
# 8. 实心厚坞壁内核与圆弧坞头 OccluderInstance3D
# ==============================================================================
func _build_dock_wall_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "DockWallOccluders")
	# 东西厚实心外坞壁（X in [0.4..3.6] 与 [24.4..27.6]）
	_add_occluder_box(g, "Occ_DockWall_W", Vector3(2.0, -2.0, 24.0), Vector3(3.2, 11.2, 46.8))
	_add_occluder_box(g, "Occ_DockWall_E", Vector3(26.0, -2.0, 24.0), Vector3(3.2, 11.2, 46.8))
	# 中阶以下实心岩壁核（Y in [-7.6..-0.6]）
	_add_occluder_box(g, "Occ_AltarCore_W", Vector3(5.0, -4.1, 24.0), Vector3(1.4, 6.8, 34.8))
	_add_occluder_box(g, "Occ_AltarCore_E", Vector3(23.0, -4.1, 24.0), Vector3(1.4, 6.8, 34.8))
	# 北端圆弧坞头两侧与涵洞上方实心岩核
	_add_occluder_box(g, "Occ_NorthHead_W", Vector3(8.0, -2.0, 2.8), Vector3(6.8, 11.0, 4.4))
	_add_occluder_box(g, "Occ_NorthHead_E", Vector3(20.0, -2.0, 2.8), Vector3(6.8, 11.0, 4.4))
	_add_occluder_box(g, "Occ_NorthHead_CenterTop", Vector3(14.0, -0.4, 2.2), Vector3(3.6, 8.0, 3.4))


# ==============================================================================
# 通用几何构造辅助函数
# ==============================================================================
func _make_group(parent: Node3D, node_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	parent.add_child(n)
	return n


func _add_box_mesh(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _add_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	with_collision: bool,
	is_walkable: bool
) -> StaticBody3D:
	_add_box_mesh(parent, node_name, pos, size, mat)
	if not with_collision:
		return null
	var sb := StaticBody3D.new()
	sb.name = node_name + "_Col"
	sb.position = pos
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	sb.add_child(cs)
	if is_walkable:
		sb.add_to_group(&"walkable")
	parent.add_child(sb)
	return sb


func _add_cylinder(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot: Vector3
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 14
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi


func _add_occluder_box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3) -> void:
	var occ := OccluderInstance3D.new()
	occ.name = node_name
	var box_occ := BoxOccluder3D.new()
	box_occ.size = size
	occ.occluder = box_occ
	occ.position = pos
	parent.add_child(occ)


func _mark_generated(node: Node) -> void:
	node.set_meta(GENERATED_META, true)
