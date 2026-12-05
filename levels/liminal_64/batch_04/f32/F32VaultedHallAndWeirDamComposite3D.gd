@tool
class_name F32VaultedHallAndWeirDamComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F32 · 克利希溢流堰与分水闸巨厅（S05-06，Batch 04 收官 / 巴黎克利希总排污分水站，28×16×40m+扁壳拱）
## SA-02：1.00m 斩假石挡土边墙、26m 净跨 1.00m 厚浅暖灰釉面砖扁壳筒拱（含 4 座 2×2m 采光通风竖井 WWR=4%）、
##        北端 3 条净高 5.40m 进水隧洞、南端通高 14.0m 尾水深槽、长弧形阶梯锯齿花岗岩溢流堰坝
##       （含堰底倒虹吸暗涵捷径）与 6 孔分水石墩（内嵌 0.60m 铸铁闸门槽）及 E0/E2 两岸干道与监测环廊。
## 统一坐标系：X in [0..28m]，Y in [-8..+8m]（E-2=-8m 至 E2=+8m，扁壳拱顶至 +11.6m），Z in [0..40m]。
## 约束：全部材质使用 F32Mats，零占位；水面、跌水幕、锻铁拉杆、煤气灯严格 SHADOW_CASTING_SETTING_OFF；
##       OccluderInstance3D 仅锚定实心外墙与堰体核（严格避开堰底倒虹吸暗涵与全部 8 处拼接端口）。

const F32Mats = preload("res://levels/liminal_64/batch_04/f32/F32Materials.gd")

const FOOTPRINT_X: float = 28.0
const FOOTPRINT_Z: float = 40.0
const BASE_Y: float = -8.0
const TOP_Y: float = 8.0

@export_enum("A_CanonicalClichyWeir", "B_MasterDispatchP3Active", "C_EmergencyDrainW0Bypass") var variant_mode: int = 0:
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
	root.name = "F32ClichyWeirHallRoot"
	_mark_generated(root)
	add_child(root)

	_build_retaining_walls_and_end_tunnels(root)
	_build_26m_flat_shell_barrel_vault(root)
	_build_curved_sawtooth_weir_and_siphon(root)
	_build_six_sluice_piers_and_banks(root)
	_build_canal_water_and_variants(root)
	_build_hall_lamps_multimesh(root)
	_build_wall_and_weir_occluders(root)


# ==============================================================================
# 1. 1.00m 斩假石挡土边墙、北端 3 条 5.40m 进水隧洞与南端通高 14.0m 尾水深槽（预留 8 端口）
# ==============================================================================
func _build_retaining_walls_and_end_tunnels(parent: Node3D) -> void:
	var g := _make_group(parent, "RetainingWallsAndEndTunnels")
	var mat_stone := F32Mats.wet_chiseled_stone()
	var mat_brick := F32Mats.glazed_brick_vault_wall()
	var mat_crest := F32Mats.pale_granite_weir_crest()

	# --- 东西 1.00m 防水斩假石挡土边墙（X=0.5 与 X=27.5，Y in [-8..+8.4]） ---
	# 精确留出东西两侧 E0 端口 (Z in [17..23], Y in [0..4]) 与 E2 监测廊端口 (Z in [18..22], Y in [8..11])
	for side_idx: int in range(2):
		var wx: float = 0.5 if side_idx == 0 else 27.5
		var stag: String = "W" if side_idx == 0 else "E"
		_add_box(g, "SideWall_%s_N" % stag, Vector3(wx, 0.2, 8.5), Vector3(1.0, 16.4, 17.0), mat_stone, true, false)
		_add_box(g, "SideWall_%s_S" % stag, Vector3(wx, 0.2, 31.5), Vector3(1.0, 16.4, 17.0), mat_stone, true, false)
		_add_box(g, "SideWall_%s_MidSub" % stag, Vector3(wx, -4.0, 20.0), Vector3(1.0, 8.0, 6.0), mat_stone, true, false)
		_add_box(g, "SideWall_%s_MidUp" % stag, Vector3(wx, 6.2, 20.0), Vector3(1.0, 4.4, 6.0), mat_brick, true, false)

	# --- 北端 3 条进水隧洞（Z=0..3.6，净高 5.40m：Y in [-4.0..+1.4m]，中心 X=7, 14, 21，宽 4.6m） ---
	# 上游北前池底板（Z in [0..18], Y=-4.0m，可走）
	_add_box(g, "NorthForebayFloor", Vector3(14.0, -4.4, 9.0), Vector3(26.0, 0.8, 18.0), mat_stone, true, true)
	# 4 道隧洞隔墙墩（X=2.2, 10.5, 17.5, 25.8，Z in [0..3.6]，留出 3 条 4.6m×5.40m 进水隧洞）
	_add_box(g, "IntakePier_0", Vector3(2.35, -1.3, 1.8), Vector3(4.7, 5.4, 3.6), mat_stone, true, false)
	_add_box(g, "IntakePier_1", Vector3(10.5, -1.3, 1.8), Vector3(2.4, 5.4, 3.6), mat_stone, true, false)
	_add_box(g, "IntakePier_2", Vector3(17.5, -1.3, 1.8), Vector3(2.4, 5.4, 3.6), mat_stone, true, false)
	_add_box(g, "IntakePier_3", Vector3(25.65, -1.3, 1.8), Vector3(4.7, 5.4, 3.6), mat_stone, true, false)
	# 隧洞上方釉面砖拱端墙（Y in [1.4..11.2]，留出北端 E2 监测口 X in [11..17], Y in [8..11]）
	_add_box(g, "NorthEndWall_Mid", Vector3(14.0, 4.7, 0.5), Vector3(28.0, 6.6, 1.0), mat_brick, true, false)
	_add_box(g, "NorthEndWall_TopW", Vector3(5.5, 9.6, 0.5), Vector3(11.0, 3.2, 1.0), mat_brick, true, false)
	_add_box(g, "NorthEndWall_TopE", Vector3(22.5, 9.6, 0.5), Vector3(11.0, 3.2, 1.0), mat_brick, true, false)
	for tx: float in [7.0, 14.0, 21.0]:
		_add_box(g, "IntakeTunnelLint_%.0f" % tx, Vector3(tx, 1.55, 3.55), Vector3(4.8, 0.30, 0.36), mat_crest, false, false)

	# --- 南端尾水深槽（Z in [24..40], 底 Y=-8.0m，至拱顶通高 >14.0m！） ---
	_add_box(g, "SouthTailraceFloor_Em2", Vector3(14.0, -8.4, 32.0), Vector3(26.0, 0.8, 16.0), mat_stone, true, true)
	# 南端墙（Z=39.5），精确留出南尾水主口（X in [8..20], Y in [-8..0]）与 E0/E2 端口
	_add_box(g, "SouthEndWall_W", Vector3(4.0, 1.6, 39.5), Vector3(8.0, 19.2, 1.0), mat_stone, true, false)
	_add_box(g, "SouthEndWall_E", Vector3(24.0, 1.6, 39.5), Vector3(8.0, 19.2, 1.0), mat_stone, true, false)
	_add_box(g, "SouthEndWall_MidHeader", Vector3(14.0, 4.0, 39.5), Vector3(12.0, 8.0, 1.0), mat_brick, true, false)
	_add_box(g, "SouthEndWall_TopW", Vector3(9.5, 9.6, 39.5), Vector3(3.0, 3.2, 1.0), mat_brick, true, false)
	_add_box(g, "SouthEndWall_TopE", Vector3(18.5, 9.6, 39.5), Vector3(3.0, 3.2, 1.0), mat_brick, true, false)


# ==============================================================================
# 2. 26m 净跨 1.00m 厚浅暖灰釉面砖扁壳筒拱（每 4m 拱肋与零阴影锻铁拉杆 + 4 座 2×2m 天窗竖井 WWR=4%）
# ==============================================================================
func _build_26m_flat_shell_barrel_vault(parent: Node3D) -> void:
	var g := _make_group(parent, "FlatShellBarrelVault_26m")
	var mat_brick := F32Mats.glazed_brick_vault_wall()
	var mat_iron := F32Mats.black_cast_iron_gate()
	var mat_crest := F32Mats.pale_granite_weir_crest()

	# 扁壳筒拱：跨 X in [1..27]（净跨 26m），从起拱点 Y=8.0m 缓弧拱起至拱顶 Y=11.4m，厚 1.00m
	var segs: int = 8
	for s: int in range(segs):
		var t0: float = float(s) / float(segs)
		var t1: float = float(s + 1) / float(segs)
		var tm: float = (t0 + t1) * 0.5
		var xa: float = 1.0 + t0 * 26.0
		var xb: float = 1.0 + t1 * 26.0
		var ya: float = 8.0 + 3.4 * sin(PI * t0)
		var yb: float = 8.0 + 3.4 * sin(PI * t1)
		var xm: float = (xa + xb) * 0.5
		var ym: float = (ya + yb) * 0.5
		var sw: float = sqrt((xb - xa) * (xb - xa) + (yb - ya) * (yb - ya)) + 0.16
		var rot_z: float = atan2(yb - ya, xb - xa)

		# 中央两段（s==3 或 s==4，覆盖 X in [10.75..17.25]）在 Z=8, 16, 24, 32 留出 4 座 2×2m 采光通风竖井！
		if s == 3 or s == 4:
			var solid_spans: Array[Vector2] = [
				Vector2(0.0, 7.0), Vector2(9.0, 15.0), Vector2(17.0, 23.0), Vector2(25.0, 31.0), Vector2(33.0, 40.0)
			]
			for sp_idx: int in range(solid_spans.size()):
				var z0: float = solid_spans[sp_idx].x
				var z1: float = solid_spans[sp_idx].y
				var vn := Node3D.new()
				vn.name = "VaultShell_%d_Sp%d" % [s, sp_idx]
				vn.position = Vector3(xm, ym + 0.5, (z0 + z1) * 0.5)
				vn.rotation = Vector3(0.0, 0.0, rot_z)
				g.add_child(vn)
				_add_box(vn, "BrickShell", Vector3.ZERO, Vector3(sw, 1.00, z1 - z0), mat_brick, true, false)
		else:
			var vn := Node3D.new()
			vn.name = "VaultShell_%d" % s
			vn.position = Vector3(xm, ym + 0.5, 20.0)
			vn.rotation = Vector3(0.0, 0.0, rot_z)
			g.add_child(vn)
			_add_box(vn, "BrickShell", Vector3.ZERO, Vector3(sw, 1.00, 40.0), mat_brick, true, false)

	# 4 座 2×2m 铸铁通风采光竖井井框与零阴影铸铁格栅（WWR=4%，Z = 8, 16, 24, 32）
	for vz: float in [8.0, 16.0, 24.0, 32.0]:
		_add_box(g, "VentShaftCurbN_%.0f" % vz, Vector3(14.0, 11.7, vz - 1.1), Vector3(2.4, 1.2, 0.24), mat_iron, false, false)
		_add_box(g, "VentShaftCurbS_%.0f" % vz, Vector3(14.0, 11.7, vz + 1.1), Vector3(2.4, 1.2, 0.24), mat_iron, false, false)
		_add_box(g, "VentShaftCurbW_%.0f" % vz, Vector3(12.9, 11.7, vz), Vector3(0.24, 1.2, 2.0), mat_iron, false, false)
		_add_box(g, "VentShaftCurbE_%.0f" % vz, Vector3(15.1, 11.7, vz), Vector3(0.24, 1.2, 2.0), mat_iron, false, false)
		var grille := _add_box_mesh(g, "VentShaftGrille_%.0f" % vz, Vector3(14.0, 12.1, vz), Vector3(2.0, 0.10, 2.0), mat_iron)
		grille.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 沿 Z 每 4.0m 设扁壳拱肋与水平锻铁拉杆（细拉杆严格零阴影）
	for i: int in range(11):
		var rz: float = float(i) * 4.0
		_add_box(g, "VaultRibBeam_%02d" % i, Vector3(14.0, 11.15, rz), Vector3(25.6, 0.36, 0.36), mat_crest, false, false)
		var tie := _add_box_mesh(g, "WroughtIronTieRod_%02d" % i, Vector3(14.0, 8.2, rz), Vector3(26.0, 0.10, 0.10), mat_iron)
		tie.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 3. 长弧形阶梯锯齿花岗岩溢流堰坝（Z in [18..24]，堰顶 E0 宽 1.6m + 阶梯跌水护坦 + 堰底倒虹吸暗涵）
# ==============================================================================
func _build_curved_sawtooth_weir_and_siphon(parent: Node3D) -> void:
	var g := _make_group(parent, "CurvedSawtoothWeirAndSiphon")
	var mat_stone := F32Mats.wet_chiseled_stone()
	var mat_crest := F32Mats.pale_granite_weir_crest()

	# 5 段微弧折线溢流堰顶宽道（宽 1.6m，位于 E0=0.0m，磨白花岗岩压顶，全可走）
	# 弧线向上游北侧拱出：中心 X=14 处 Z=18.8，两端 X=4/24 处 Z=20.2
	for s: int in range(5):
		var x0: float = 4.0 + float(s) * 4.0
		var x1: float = x0 + 4.0
		var xm: float = (x0 + x1) * 0.5
		var norm_x: float = (xm - 14.0) / 10.0
		var cz: float = 18.8 + 1.4 * norm_x * norm_x
		var yaw: float = -norm_x * 0.26

		var wn := Node3D.new()
		wn.name = "WeirArcSeg_%d" % s
		wn.position = Vector3(xm, 0.0, cz)
		wn.rotation = Vector3(0.0, yaw, 0.0)
		g.add_child(wn)

		# 堰顶 1.6m 宽磨白花岗岩压顶道（Y=0.0m，可走）
		_add_box(wn, "WeirCrestWalk_1p6m", Vector3(0.0, -0.35, 0.0), Vector3(4.35, 0.70, 1.60), mat_crest, true, true)
		# 堰身实体（中段 s==2 底部 Y in [-8.0..-5.0] 留出 3.2m×3.0m 堰底倒虹吸暗涵捷径！）
		if s == 2:
			_add_box(wn, "WeirBodyUpper", Vector3(0.0, -2.85, 0.15), Vector3(4.35, 4.3, 2.2), mat_stone, true, false)
			_add_box(wn, "SiphonPortalTrim", Vector3(0.0, -4.95, 1.28), Vector3(3.4, 0.24, 0.24), mat_crest, false, false)
		else:
			_add_box(wn, "WeirBodyFull", Vector3(0.0, -4.35, 0.15), Vector3(4.35, 7.3, 2.2), mat_stone, true, false)

	# 下游阶梯锯齿跌水护坦（Z in [20.6..24.4]，4 级锯齿跌水消能台阶，避开中央 X in [12.4..15.6] 暗涵出口）
	for step_idx: int in range(4):
		var sy: float = -2.0 - float(step_idx) * 1.65
		var sz: float = 20.8 + float(step_idx) * 1.05
		# 西半护坦 X in [4..12.2]
		_add_box(g, "SawtoothApronW_%d" % step_idx, Vector3(8.1, sy - 0.8, sz), Vector3(8.2, 1.6, 1.15), mat_stone, true, true)
		_add_box(g, "SawtoothLipW_%d" % step_idx, Vector3(8.1, sy + 0.04, sz + 0.52), Vector3(8.2, 0.12, 0.16), mat_crest, false, false)
		# 东半护坦 X in [15.8..24]
		_add_box(g, "SawtoothApronE_%d" % step_idx, Vector3(19.9, sy - 0.8, sz), Vector3(8.2, 1.6, 1.15), mat_stone, true, true)
		_add_box(g, "SawtoothLipE_%d" % step_idx, Vector3(19.9, sy + 0.04, sz + 0.52), Vector3(8.2, 0.12, 0.16), mat_crest, false, false)

	# 堰底倒虹吸暗涵通道底板与侧壁（X in [12.4..15.6], Z in [16.5..25.0], Y=-8.0m，C 变体枯水可直穿！）
	_add_box(g, "SiphonCulvertFloor", Vector3(14.0, -8.35, 20.8), Vector3(3.6, 0.7, 9.0), mat_crest, true, true)
	# 从北前池 Y=-4.0 缓坡下入倒虹吸暗涵口 Y=-8.0（Z in [10..17]，28°内斜坡）
	var r_in := Node3D.new()
	r_in.name = "SiphonNorthRamp"
	r_in.position = Vector3(14.0, -6.0, 13.5)
	r_in.rotation = Vector3(-0.44, 0.0, 0.0)
	g.add_child(r_in)
	_add_box(r_in, "RampDeck", Vector3(0.0, -0.22, 0.0), Vector3(3.0, 0.44, 9.2), mat_stone, true, true)


# ==============================================================================
# 4. 6 孔分水石墩（间距 4.0m，内嵌 0.60m 铸铁闸门槽）与 E0 两岸干道 / E2 监测环廊
# ==============================================================================
func _build_six_sluice_piers_and_banks(parent: Node3D) -> void:
	var g := _make_group(parent, "SixSluicePiersAndBanks")
	var mat_stone := F32Mats.wet_chiseled_stone()
	var mat_crest := F32Mats.pale_granite_weir_crest()
	var mat_iron := F32Mats.black_cast_iron_gate()
	var mat_brass := F32Mats.brass_handwheel()
	var mat_sign := F32Mats.blue_white_enamel_sign()
	var mat_red := F32Mats.hydraulic_status_red()
	var mat_green := F32Mats.hydraulic_status_green()

	# --- E0(0m) 两岸干道（X in [1..4] 与 X in [24..27], Z in [0..40]，可走） ---
	_add_box(g, "BankWalk_E0_W", Vector3(2.5, -4.0, 20.0), Vector3(3.0, 8.0, 40.0), mat_stone, true, true)
	_add_box(g, "BankCoping_E0_W", Vector3(3.88, 0.05, 20.0), Vector3(0.28, 0.12, 40.0), mat_crest, false, false)
	_add_box(g, "BankWalk_E0_E", Vector3(25.5, -4.0, 20.0), Vector3(3.0, 8.0, 40.0), mat_stone, true, true)
	_add_box(g, "BankCoping_E0_E", Vector3(24.12, 0.05, 20.0), Vector3(0.28, 0.12, 40.0), mat_crest, false, false)

	# 巴黎蓝白珐琅方向水尺牌（两岸干道立面）
	for sz: float in [10.0, 20.0, 30.0]:
		_add_box(g, "EnamelSign_W_%.0f" % sz, Vector3(1.06, 2.2, sz), Vector3(0.06, 0.65, 1.4), mat_sign, false, false)
		_add_box(g, "EnamelSign_E_%.0f" % sz, Vector3(26.94, 2.2, sz), Vector3(0.06, 0.65, 1.4), mat_sign, false, false)

	# --- E2(+8m) 高墙悬挑监测环廊（四周贯通可走） ---
	_add_box(g, "MonitorGallery_E2_W", Vector3(2.2, 7.8, 20.0), Vector3(2.4, 0.4, 38.0), mat_crest, true, true)
	_add_box(g, "MonitorGallery_E2_E", Vector3(25.8, 7.8, 20.0), Vector3(2.4, 0.4, 38.0), mat_crest, true, true)
	_add_box(g, "MonitorGallery_E2_N", Vector3(14.0, 7.8, 2.2), Vector3(21.6, 0.4, 2.4), mat_crest, true, true)
	_add_box(g, "MonitorGallery_E2_S", Vector3(14.0, 7.8, 37.8), Vector3(21.6, 0.4, 2.4), mat_crest, true, true)
	# 监测环廊铸铁护栏
	_add_box(g, "MonitorRail_W", Vector3(3.35, 8.5, 20.0), Vector3(0.10, 1.0, 35.6), mat_iron, true, false)
	_add_box(g, "MonitorRail_E", Vector3(24.65, 8.5, 20.0), Vector3(0.10, 1.0, 35.6), mat_iron, true, false)

	# --- 6 孔分水石墩（间距 4.0m：5 座中墩 X=8, 12, 16, 20 加上两岸边墩 X=4, 24 -> 构成 5+1=6 孔分水闸口） ---
	# 注：为了精确 6 孔（每孔净宽 ~3.0m，间距 4.0m），以 X=2, 6, 10, 14, 18, 22, 26 或 X=4..24 分 5 中墩；
	# 这里采用间距 4.0m 的 5 座河中分水石墩 X = 6.0, 10.0, 14.0, 18.0, 22.0（加上两岸 X=4/24 正好 6 孔！Z=16.0m）
	var pier_xs: Array[float] = [6.0, 10.0, 14.0, 18.0, 22.0]
	for idx: int in range(pier_xs.size()):
		var px: float = pier_xs[idx]
		# 斩假石分水墩（Y in [-4.0..+2.2]）
		_add_box(g, "SluicePier_%d" % idx, Vector3(px, -0.9, 16.0), Vector3(1.0, 6.2, 3.6), mat_stone, true, false)
		_add_box(g, "SluicePierCap_%d" % idx, Vector3(px, 2.28, 16.0), Vector3(1.16, 0.18, 3.8), mat_crest, false, false)

		# 两侧内嵌 0.60m 铸铁闸门导槽（给 SA-04 动态闸门提供精确轨槽）
		_add_box(g, "GateSlotW_%d" % idx, Vector3(px - 0.54, -0.9, 16.0), Vector3(0.16, 6.0, 0.60), mat_iron, true, false)
		_add_box(g, "GateSlotE_%d" % idx, Vector3(px + 0.54, -0.9, 16.0), Vector3(0.16, 6.0, 0.60), mat_iron, true, false)

		# 墩顶黄铜启闭手轮 + 红/绿液压活塞状态套环（随三态变体切换）
		_add_cylinder(g, "PierBrassWheel_%d" % idx, Vector3(px, 2.85, 16.0), 0.30, 0.10, mat_brass, Vector3.ZERO)
		var status_mat: Material = mat_green
		if variant_mode == 2:
			status_mat = mat_red # C 变体紧急泄空全红锁止
		elif variant_mode == 0 and idx % 2 == 1:
			status_mat = mat_red
		_add_cylinder(g, "HydraulicCollar_%d" % idx, Vector3(px, 2.55, 16.0), 0.18, 0.36, status_mat, Vector3.ZERO)


# ==============================================================================
# 5. 暗渠激流与溢流跌水幕（三态水位差异，严格 SHADOW_CASTING_SETTING_OFF）
# ==============================================================================
func _build_canal_water_and_variants(parent: Node3D) -> void:
	var g := _make_group(parent, "CanalWaterAndVariants")
	var mat_water := F32Mats.dark_rushing_canal_water()
	var mat_crest := F32Mats.pale_granite_weir_crest()

	if variant_mode == 2:
		# C_EmergencyDrainW0Bypass：全厅紧急排空枯水，露出堰底倒虹吸暗涵与枯水踏石
		for sz: float in [26.0, 30.0, 34.0]:
			_add_box(g, "DryTailraceSteppingStone_%.0f" % sz, Vector3(14.0, -7.88, sz), Vector3(3.6, 0.24, 1.4), mat_crest, true, true)
		return

	var up_y: float = 0.15 if variant_mode == 1 else -0.35
	var dn_y: float = -3.6 if variant_mode == 1 else -5.6

	# 上游北前池水面（Z in [0..19], X in [4..24]）
	var up_w := _add_box_mesh(g, "UpstreamForebayWater", Vector3(14.0, up_y, 9.5), Vector3(19.8, 0.08, 18.8), mat_water)
	up_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 溢流堰跌水幕（沿锯齿堰面倾斜倾泻，严格不投阴影）
	var curtain := Node3D.new()
	curtain.name = "WeirOverflowCurtain"
	curtain.position = Vector3(14.0, (up_y + dn_y) * 0.5, 22.0)
	curtain.rotation = Vector3(-0.62, 0.0, 0.0)
	g.add_child(curtain)
	var cm := _add_box_mesh(curtain, "CascadeSheet", Vector3.ZERO, Vector3(19.4, 0.12, 7.6), mat_water)
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 下游南尾水深槽水面（Z in [24..40], X in [4..24]）
	var dn_w := _add_box_mesh(g, "DownstreamTailraceWater", Vector3(14.0, dn_y, 32.0), Vector3(19.8, 0.08, 15.8), mat_water)
	dn_w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


# ==============================================================================
# 6. 2400K 巨厅煤气灯 MultiMeshInstance3D 合批（严格零阴影）
# ==============================================================================
func _build_hall_lamps_multimesh(parent: Node3D) -> void:
	var transforms: Array[Transform3D] = []
	for iz: int in range(8):
		var lz: float = 4.0 + float(iz) * 4.5
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(3.4, 3.2, lz)))
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(24.6, 3.2, lz)))
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(3.4, 9.6, lz)))
		transforms.append(Transform3D(Basis.IDENTITY, Vector3(24.6, 9.6, lz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.28, 0.42, 0.28)
	mm.mesh = bm
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])

	var mmi := MultiMeshInstance3D.new()
	mmi.name = "ClichyGasLamps_MM"
	mmi.multimesh = mm
	mmi.material_override = F32Mats.warm_gas_lamp_glass()
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)


# ==============================================================================
# 7. 实心外墙与堰体核 OccluderInstance3D（避开堰底倒虹吸暗涵与全部 8 端口）
# ==============================================================================
func _build_wall_and_weir_occluders(parent: Node3D) -> void:
	var g := _make_group(parent, "WallAndWeirOccluders")
	# 东西 1.00m 实心挡土边墙南北段（避开中央 Z in [17..23] 端口）
	_add_occluder_box(g, "Occ_SideWall_WN", Vector3(0.5, 0.2, 8.5), Vector3(0.6, 15.6, 16.0))
	_add_occluder_box(g, "Occ_SideWall_WS", Vector3(0.5, 0.2, 31.5), Vector3(0.6, 15.6, 16.0))
	_add_occluder_box(g, "Occ_SideWall_EN", Vector3(27.5, 0.2, 8.5), Vector3(0.6, 15.6, 16.0))
	_add_occluder_box(g, "Occ_SideWall_ES", Vector3(27.5, 0.2, 31.5), Vector3(0.6, 15.6, 16.0))
	# 溢流堰坝东西两侧实心堰体核（严格避开中央 X in [12.4..15.6] 倒虹吸暗涵！）
	_add_occluder_box(g, "Occ_WeirCore_W", Vector3(8.0, -4.2, 20.0), Vector3(7.4, 6.4, 1.8))
	_add_occluder_box(g, "Occ_WeirCore_E", Vector3(20.0, -4.2, 20.0), Vector3(7.4, 6.4, 1.8))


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
