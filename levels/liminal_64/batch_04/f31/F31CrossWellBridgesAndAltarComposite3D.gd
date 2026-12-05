@tool
class_name F31CrossWellBridgesAndAltarComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F31 · 多层交错地下圣堂与重力井 (S04-07) — SA-03 四层交错跨井石桥、井底青铜圣坛与 S-03 中央垂链
## 统一坐标系：X in [0..24m], Y in [-16..+8m], Z in [0..24m]，中央重力井 X in [8..16], Z in [8..16]
## 严格净空规范：
##   - 中央 4.4×4.4m 升降井芯 (X in [9.8..14.2], Z in [9.8..14.2], Y in [-15.2..+7.4m]) 绝无实体碰撞阻挡；
##   - E-1/E0/E1/E2 四层按 0°/90°/45°/135° 贴井缘与四角错开布置，E2(+8m) 穹窿眼十字石梁高于井芯行程 (视觉 0.65m / 碰撞 1.20m)；
##   - 中央 S-03 垂链与吊灯严格零碰撞；所有可走面入 &"walkable" 组。

const F31Mats = preload("res://levels/liminal_64/batch_04/f31/F31Materials.gd")

@export_enum("A_CanonicalGravitySanctum", "B_OpticWaterStepV3", "C_FrozenPressureLockV1")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_iron: StandardMaterial3D
var _mat_pier: StandardMaterial3D
var _mat_flagstone: StandardMaterial3D
var _mat_well_edge: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_porcelain: StandardMaterial3D
var _mat_copper: StandardMaterial3D
var _mat_candle: StandardMaterial3D
var _mat_oculus: StandardMaterial3D


func plan_kind() -> String:
	return "f31_cross_well_bridges_and_altar"


func shape_key() -> Array:
	return ["f31_cross_well_altar", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(7.0, 7.0),
		Vector2(24.0, 7.0),
		Vector2(24.0, 17.0),
		Vector2(7.0, 17.0),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F31CrossWellBridgesAndAltar"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_four_tier_staggered_bridges(root)
	_build_well_bottom_altar_and_f32_pipes(root)
	_build_central_s03_chandelier_chain(root)


func _init_materials() -> void:
	_mat_iron = F31Mats.dark_wrought_iron_grille()
	_mat_pier = F31Mats.damp_limestone_pier()
	_mat_flagstone = F31Mats.polished_warm_gray_flagstone()
	_mat_well_edge = F31Mats.pale_limestone_well_edge()
	_mat_brass = F31Mats.brass_lock_wheel()
	_mat_porcelain = F31Mats.white_porcelain_dial()
	_mat_copper = F31Mats.red_copper_pressure_pipe()
	_mat_candle = F31Mats.warm_gas_candle_glass()
	_mat_oculus = F31Mats.cold_oculus_shaft_glow()


# ==============================================================================
# 1. 四层 0°/90°/45°/135° 正交交错跨井石桥与悬挑石台 (严格避让中央 4.4×4.4m 井芯)
# ==============================================================================
func _build_four_tier_staggered_bridges(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "FourTierStaggeredWellBridges"
	parent.add_child(g)

	# --------------------------------------------------------------------------
	# Layer 1: E-1(-4.0m) 0° 东西向双拱石桥 (贴南北井壁 Z=8.8 与 Z=15.2，宽 1.20m，实心拱底封堵)
	# 净空校验：Z in [8.2..9.4] 与 [14.6..15.8]，完全在 [9.8..14.2] 井芯之外！
	# --------------------------------------------------------------------------
	for bz: float in [8.8, 15.2]:
		var tag: String = "N" if bz < 12.0 else "S"
		var well_side_z: float = bz + 0.56 if bz < 12.0 else bz - 0.56
		# 桥面主石板 (宽 1.20m, walkable)
		_add_walkable_deck(g, "Em1Bridge_%s" % tag,
			Vector3(12.0, -4.0, bz), Vector3(8.8, 0.28, 1.20), _mat_flagstone, _mat_well_edge)
		# 实心拱底封堵体 (桥下双拱实心砖石封死防卡死，Y = -5.4 .. -4.14m)
		_add_box(g, "Em1SolidArchUnderfill_%s" % tag,
			Vector3(12.0, -4.78, bz), Vector3(8.4, 1.28, 1.14), _mat_pier, true, false)
		# 双拱脚装饰石肋
		for ax: float in [9.2, 14.8]:
			_add_box(g, "Em1ArchPier_%s_%.1f" % [tag, ax],
				Vector3(ax, -5.65, bz), Vector3(0.65, 1.10, 1.24), _mat_well_edge, true, false)
		# 临井锻铁栏杆
		_add_iron_railing(g, "Em1BridgeRail_%s" % tag,
			Vector3(8.1, -3.86, well_side_z), Vector3(15.9, -3.86, well_side_z), 1.00)

	# --------------------------------------------------------------------------
	# Layer 2: E0(0.0m) 90° 南北向正交石桥 (贴东西井壁 X=8.8 与 X=15.2，宽 1.20m)
	# 净空校验：X in [8.2..9.4] 与 [14.6..15.8]，完全在 [9.8..14.2] 井芯之外！
	# --------------------------------------------------------------------------
	for bx: float in [8.8, 15.2]:
		var tag: String = "W" if bx < 12.0 else "E"
		var well_side_x: float = bx + 0.56 if bx < 12.0 else bx - 0.56
		_add_walkable_deck(g, "E0Bridge_%s" % tag,
			Vector3(bx, 0.0, 12.0), Vector3(1.20, 0.28, 8.8), _mat_flagstone, _mat_well_edge)
		# 桥底石拱肋托座
		for az: float in [9.4, 12.0, 14.6]:
			_add_box(g, "E0BridgeCorbel_%s_%.1f" % [tag, az],
				Vector3(bx, -0.45, az), Vector3(1.12, 0.62, 0.45), _mat_pier, true, false)
		_add_iron_railing(g, "E0BridgeRail_%s" % tag,
			Vector3(well_side_x, 0.14, 8.1), Vector3(well_side_x, 0.14, 15.9), 1.00)
		_build_gas_candle_sconce(g, "E0BridgeCandle_%s" % tag, Vector3(well_side_x, 1.18, 12.0))

	# --------------------------------------------------------------------------
	# Layer 3: E1(+4.0m) 45° 对角线悬挑飞桥与石经挑廊
	# 净空校验：NW 角 (7.8,10.8)->(10.8,7.8) 与 SE 角 (13.2,16.2)->(16.2,13.2)，
	# 距 [9.8..14.2] 井芯完全留空！
	# --------------------------------------------------------------------------
	_build_diagonal_cantilever_bridge(g, "E1Diag45Bridge_NW",
		Vector3(7.8, 4.0, 10.8), Vector3(10.8, 4.0, 7.8), 1.20, true)
	_build_diagonal_cantilever_bridge(g, "E1Diag45Bridge_SE",
		Vector3(13.2, 4.0, 16.2), Vector3(16.2, 4.0, 13.2), 1.20, false)

	# 其余两角 (NE 与 SW) 设石经悬挑石台 (带刻经黄铜牌与煤气烛灯)
	_add_walkable_deck(g, "E1ScriptureBalcony_NE",
		Vector3(15.2, 4.0, 8.8), Vector3(1.60, 0.26, 1.60), _mat_flagstone, _mat_well_edge)
	_add_walkable_deck(g, "E1ScriptureBalcony_SW",
		Vector3(8.8, 4.0, 15.2), Vector3(1.60, 0.26, 1.60), _mat_flagstone, _mat_well_edge)
	_add_box(g, "E1ScripturePlaque_NE", Vector3(15.85, 5.1, 8.8), Vector3(0.08, 0.85, 1.10), _mat_brass, false, false)
	_add_box(g, "E1ScripturePlaque_SW", Vector3(8.15, 5.1, 15.2), Vector3(0.08, 0.85, 1.10), _mat_brass, false, false)

	# --------------------------------------------------------------------------
	# Layer 4: E2(+8.0m) 135° 唱诗班挑廊 + 穹窿眼十字石梁 (视觉宽 0.65m / 平顶碰撞宽 1.20m)
	# --------------------------------------------------------------------------
	_build_diagonal_cantilever_bridge(g, "E2Diag135ChoirBalcony_NE",
		Vector3(13.2, 8.0, 7.8), Vector3(16.2, 8.0, 10.8), 1.25, true)
	_build_diagonal_cantilever_bridge(g, "E2Diag135ChoirBalcony_SW",
		Vector3(7.8, 8.0, 13.2), Vector3(10.8, 8.0, 16.2), 1.25, false)

	# 穹窿眼十字石梁 (Y = +8.0m，视觉宽 0.65m / 平顶 BoxShape3D 碰撞宽 1.20m，入 &"walkable")
	# 东西向石梁
	_add_visual_thin_col_wide_beam(g, "E2OculusCrossBeam_EW",
		Vector3(12.0, 8.0, 12.0), Vector3(8.8, 0.42, 0.65), Vector3(8.8, 0.42, 1.20))
	# 南北向石梁
	_add_visual_thin_col_wide_beam(g, "E2OculusCrossBeam_NS",
		Vector3(12.0, 8.0, 12.0), Vector3(0.65, 0.42, 8.8), Vector3(1.20, 0.42, 8.8))
	# 十字中心圆盘石鼓与顶部穹窿眼冷光束 (关闭阴影、零碰撞)
	_add_cylinder(g, "OculusCrossHubStone", Vector3(12.0, 8.02, 12.0), 0.78, 0.46, _mat_well_edge, Vector3.ZERO, false)
	var oculus_shaft := MeshInstance3D.new()
	oculus_shaft.name = "OculusColdLightShaft"
	var scyl := CylinderMesh.new()
	scyl.top_radius = 2.6
	scyl.bottom_radius = 3.4
	scyl.height = 16.0
	oculus_shaft.mesh = scyl
	oculus_shaft.material_override = _mat_oculus
	oculus_shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	oculus_shaft.position = Vector3(12.0, 0.5, 12.0)
	g.add_child(oculus_shaft)


func _build_diagonal_cantilever_bridge(
	parent: Node3D,
	bridge_name: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	inner_side_pos: bool
) -> void:
	var g := Node3D.new()
	g.name = bridge_name
	parent.add_child(g)

	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	var mid: Vector3 = (p0 + p1) * 0.5
	var yaw: float = atan2(diff.x, diff.z)

	# 桥面石板 (walkable)
	var mi := MeshInstance3D.new()
	mi.name = "Deck"
	var bm := BoxMesh.new()
	bm.size = Vector3(width, 0.26, length)
	mi.mesh = bm
	mi.material_override = _mat_flagstone
	mi.position = mid
	mi.rotation.y = yaw
	g.add_child(mi)

	var edge := MeshInstance3D.new()
	edge.name = "PaleEdge"
	var ebm := BoxMesh.new()
	ebm.size = Vector3(width + 0.08, 0.06, length)
	edge.mesh = ebm
	edge.material_override = _mat_well_edge
	edge.position = mid + Vector3(0.0, 0.14, 0.0)
	edge.rotation.y = yaw
	g.add_child(edge)

	var body := StaticBody3D.new()
	body.name = "Deck_Col"
	body.add_to_group(&"walkable")
	body.position = mid
	body.rotation.y = yaw
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.28, length)
	col.shape = shape
	body.add_child(col)
	g.add_child(body)

	# 悬挑石托梁与朝井侧铁栏
	var dir_h: Vector3 = Vector3(diff.x, 0.0, diff.z).normalized()
	var right_v: Vector3 = Vector3(dir_h.z, 0.0, -dir_h.x)
	var rail_sign: float = 1.0 if inner_side_pos else -1.0
	var rail_off: Vector3 = right_v * (width * 0.46 * rail_sign)
	_add_iron_railing(g, "DiagRail", p0 + rail_off + Vector3(0.0, 0.14, 0.0), p1 + rail_off + Vector3(0.0, 0.14, 0.0), 1.02)
	_build_gas_candle_sconce(g, "DiagCandle", mid + rail_off + Vector3(0.0, 1.18, 0.0))


func _add_visual_thin_col_wide_beam(
	parent: Node3D,
	beam_name: String,
	center: Vector3,
	visual_size: Vector3,
	col_size: Vector3
) -> void:
	var mi := MeshInstance3D.new()
	mi.name = beam_name
	var bm := BoxMesh.new()
	bm.size = visual_size
	mi.mesh = bm
	mi.material_override = _mat_well_edge
	mi.position = center
	parent.add_child(mi)

	var body := StaticBody3D.new()
	body.name = beam_name + "_WalkableCol"
	body.add_to_group(&"walkable")
	body.position = center
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = col_size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


# ==============================================================================
# 2. 井底青铜圣坛与星盘石坪 (Y = -16.0m) + 高压活塞缸与直穿东侧 F32 红铜高压气管
# ==============================================================================
func _build_well_bottom_altar_and_f32_pipes(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "WellBottomAltarAndF32Pipes"
	parent.add_child(g)

	var is_optic_b: bool = (variant_mode == 1)
	var is_frozen_c: bool = (variant_mode == 2)

	# 井底星盘石坪 (Y = -16.0m, X in [7.2..16.8], Z in [7.2..16.8]) — walkable
	_add_walkable_deck(g, "WellBottomAstrolabePlaza",
		Vector3(12.0, -16.0, 12.0), Vector3(9.6, 0.36, 9.6), _mat_flagstone, _mat_well_edge)

	# 八角星盘石台与镶嵌黄铜刻度环 (低矮阶台 Y = -15.80m，不阻碍中央平台落底)
	_add_cylinder(g, "OctagonAstrolabePlinth", Vector3(12.0, -15.78, 12.0), 3.35, 0.14, _mat_pier, Vector3.ZERO, true)
	_add_torus(g, "AstrolabeBrassRingOuter", Vector3(12.0, -15.69, 12.0), 2.95, 3.12, _mat_brass, Vector3.ZERO)
	_add_torus(g, "AstrolabeBrassRingInner", Vector3(12.0, -15.69, 12.0), 1.85, 1.98, _mat_brass, Vector3.ZERO)

	# 8 条辐射黄铜星盘方位线与 4 枚白瓷方位刻度盘
	for k: int in range(8):
		var ang: float = float(k) * PI * 0.25
		var ray := MeshInstance3D.new()
		ray.name = "AstrolabeRay_%d" % k
		var rbox := BoxMesh.new()
		rbox.size = Vector3(0.08, 0.04, 6.1)
		ray.mesh = rbox
		ray.material_override = _mat_brass
		ray.position = Vector3(12.0, -15.69, 12.0)
		ray.rotation.y = ang
		g.add_child(ray)

	# 井底四隅青铜圣坛光学锁柱 (避开 4.4×4.4m 中央井芯，置于 X=8.9/15.1, Z=8.9/15.1)
	for lx: float in [8.9, 15.1]:
		for lz: float in [8.9, 15.1]:
			_add_cylinder(g, "OpticLockPedestal_%.1f_%.1f" % [lx, lz],
				Vector3(lx, -15.15, lz), 0.38, 1.35, _mat_pier, Vector3.ZERO, true)
			_add_torus(g, "OpticLockBrassWheel_%.1f_%.1f" % [lx, lz],
				Vector3(lx, -14.42, lz), 0.24, 0.34, _mat_brass, Vector3.ZERO)
			_add_cylinder(g, "OpticLockPorcelainDial_%.1f_%.1f" % [lx, lz],
				Vector3(lx, -14.38, lz), 0.22, 0.06, _mat_porcelain, Vector3.ZERO, false)
			# 变体 B (B_OpticWaterStepV3)：光学锁解锁亮起冷青光球与垂直光学脉冲！
			if is_optic_b:
				_add_sphere(g, "OpticLockUnlockGlow_%.1f_%.1f" % [lx, lz],
					Vector3(lx, -14.08, lz), 0.24, _mat_oculus)
				_add_cylinder(g, "OpticLockBeam_%.1f_%.1f" % [lx, lz],
					Vector3(lx, -11.6, lz), 0.08, 4.8, _mat_oculus, Vector3.ZERO, false, false)

	# --------------------------------------------------------------------------
	# 井底高压活塞缸与直穿东侧通往 F32 的红铜高压气管 (X = 15.2 -> 24.0m)
	# --------------------------------------------------------------------------
	var piston_lift: float = 0.95 if is_optic_b else 0.0
	_add_cylinder(g, "HighPressurePistonBase", Vector3(15.35, -14.85, 12.0), 0.68, 1.95, _mat_iron, Vector3.ZERO, true)
	_add_cylinder(g, "HighPressurePistonRam",
		Vector3(15.35, -13.50 + piston_lift * 0.5, 12.0), 0.36, 1.30 + piston_lift, _mat_brass, Vector3.ZERO, true)
	_add_cylinder(g, "HighPressurePistonCap",
		Vector3(15.35, -12.82 + piston_lift, 12.0), 0.54, 0.22, _mat_copper, Vector3.ZERO, false)

	# 双股直穿东侧通往 F32 边界 (X = 24.0m) 的红铜高压气管 (Z = 11.35 与 Z = 12.65, Y = -14.4m)
	for pz: float in [11.35, 12.65]:
		_add_cylinder(g, "F32RedCopperPipe_%.2f" % pz,
			Vector3(19.65, -14.40, pz), 0.20, 8.70, _mat_copper, Vector3(0.0, 0.0, PI * 0.5), true)
		# 每 2.0m 一道黄铜法兰环
		for fx: float in [16.5, 18.5, 20.5, 22.5]:
			_add_cylinder(g, "CopperPipeFlange_%.2f_%.1f" % [pz, fx],
				Vector3(fx, -14.40, pz), 0.26, 0.12, _mat_brass, Vector3(0.0, 0.0, PI * 0.5), false)
			# 变体 C (C_FrozenPressureLockV1)：红铜高压气管覆白霜冰壳
			if is_frozen_c:
				_add_cylinder(g, "CopperPipeFrostSleeve_%.2f_%.1f" % [pz, fx],
					Vector3(fx + 0.75, -14.40, pz), 0.25, 1.25, _mat_porcelain, Vector3(0.0, 0.0, PI * 0.5), false)

	# --------------------------------------------------------------------------
	# 底层密道闸门 (位于南井壁正中 X = 12.0, Z = 16.35, Y = -15.8 .. -13.0m)
	# 变体 A/B 闭锁；变体 C 闸门升起开启，露出暖灯指引的底层密道！
	# --------------------------------------------------------------------------
	_add_box(g, "SecretGateJambW", Vector3(10.75, -14.4, 16.35), Vector3(0.45, 2.9, 0.55), _mat_pier, true, false)
	_add_box(g, "SecretGateJambE", Vector3(13.25, -14.4, 16.35), Vector3(0.45, 2.9, 0.55), _mat_pier, true, false)
	_add_box(g, "SecretGateLintel", Vector3(12.0, -12.85, 16.35), Vector3(3.0, 0.42, 0.62), _mat_well_edge, true, false)

	var gate_lift: float = 2.15 if is_frozen_c else 0.0
	_add_box(g, "BottomSecretSluiceGate",
		Vector3(12.0, -14.45 + gate_lift, 16.35), Vector3(2.05, 2.65, 0.20), _mat_iron, not is_frozen_c, false)
	_add_torus(g, "SecretGateBrassWheel",
		Vector3(12.0, -14.35 + gate_lift, 16.18), 0.24, 0.32, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0))
	if is_frozen_c:
		_add_walkable_deck(g, "SecretPassageThreshold",
			Vector3(12.0, -16.0, 17.6), Vector3(2.2, 0.32, 2.6), _mat_flagstone, _mat_well_edge)
		_build_gas_candle_sconce(g, "SecretPassageLantern", Vector3(11.1, -14.6, 17.2))


# ==============================================================================
# 3. 中央纹丝不动铸铁吊灯垂链 (S-03 不动点：X=12.0, Z=12.0, Y=-14.5..+7.8m，严格零碰撞！)
# ==============================================================================
func _build_central_s03_chandelier_chain(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "CentralS03ChandelierChain"
	parent.add_child(g)

	# 穹顶悬挂铁环 @ (12.0, 7.75, 12.0)
	_add_torus(g, "OculusCeilingAnchorRing", Vector3(12.0, 7.75, 12.0), 0.18, 0.26, _mat_iron, Vector3(PI * 0.5, 0.0, 0.0))

	# 垂直贯通细铁链主轴 (Y = -14.5 .. +7.8m，共 22.3m，严格无碰撞体！)
	_add_cylinder(g, "S03MainChainRod", Vector3(12.0, -3.35, 12.0), 0.032, 22.3, _mat_iron, Vector3.ZERO, false)

	# 每隔 1.4m 交错铸铁链节环 (视觉细化，全零碰撞)
	for i: int in range(16):
		var ly: float = -13.8 + float(i) * 1.38
		var rot_y: float = 0.0 if (i % 2 == 0) else PI * 0.5
		_add_torus(g, "ChainLink_%d" % i, Vector3(12.0, ly, 12.0), 0.055, 0.085, _mat_iron, Vector3(PI * 0.5, rot_y, 0.0))

	# 井底悬停的多臂铸铁大吊灯环 (Y = -13.85m，严格无碰撞，不阻挡井底与重力井升降台)
	_add_torus(g, "S03ChandelierRing", Vector3(12.0, -13.85, 12.0), 0.88, 0.98, _mat_iron, Vector3.ZERO)
	for k: int in range(6):
		var ang: float = float(k) * PI / 3.0
		var ax: float = 12.0 + cos(ang) * 0.93
		var az: float = 12.0 + sin(ang) * 0.93
		_add_strut(g, "ChandelierArm_%d" % k, Vector3(12.0, -13.25, 12.0), Vector3(ax, -13.85, az), 0.04, _mat_iron)
		_add_sphere(g, "ChandelierCandle_%d" % k, Vector3(ax, -13.68, az), 0.11, _mat_candle)

	# 垂链底端黄铜测垂陀 (S-03 不动点铅锤 @ Y = -14.5m)
	_add_cylinder(g, "S03BrassPlumbBob", Vector3(12.0, -14.50, 12.0), 0.12, 0.36, _mat_brass, Vector3.ZERO, false)


# ==============================================================================
# 通用构建辅助方法 (严格类型、可走面入 &"walkable" 组)
# ==============================================================================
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

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.045, _mat_iron)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.032, _mat_iron)

	var posts: int = maxi(2, int(ceil(length / 1.6)) + 1)
	for i: int in range(posts):
		var t: float = float(i) / float(posts - 1)
		var pos: Vector3 = p0.lerp(p1, t)
		_add_box(g, "Post_%d" % i,
			pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.055, height, 0.055), _mat_iron, false, false)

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


func _build_gas_candle_sconce(parent: Node3D, sconce_name: String, pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = sconce_name
	g.position = pos
	parent.add_child(g)

	_add_cylinder(g, "Holder", Vector3(0.0, -0.10, 0.0), 0.06, 0.20, _mat_brass, Vector3.ZERO, false)
	_add_sphere(g, "FlameGlobe", Vector3(0.0, 0.08, 0.0), 0.13, _mat_candle)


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
