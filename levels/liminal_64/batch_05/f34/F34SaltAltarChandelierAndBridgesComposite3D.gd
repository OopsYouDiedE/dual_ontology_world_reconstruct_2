@tool
class_name F34SaltAltarChandelierAndBridgesComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F34 · 地下盐矿大教堂与木构排架 (S08-07) — SA-03 盐雕祭坛露台、巨型盐晶吊灯与原木桁架天桥
## 统一坐标系：X in [0..28m], Y in [-16..+4m], Z in [0..44m]
## 严格碰撞规范：
##   - 全脚本严禁使用 CylinderShape3D 作为行走碰撞，所有栈道、原木桁架桥、猫道与石阶均采用宽 >= 1.20m 平顶 BoxShape3D 入 &"walkable" 组；
##   - 所有盐晶玻璃、盐水池与矿灯光束关闭投射阴影。

const F34Mats = preload("res://levels/liminal_64/batch_05/f34/F34Materials.gd")

@export_enum("A_CanonicalSaltCathedral", "B_OpticPressureLiftS3", "C_ClockCounterStepCLK4")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_spruce: StandardMaterial3D
var _mat_salt_floor: StandardMaterial3D
var _mat_salt_wall: StandardMaterial3D
var _mat_salt_edge: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_crystal: StandardMaterial3D
var _mat_copper: StandardMaterial3D
var _mat_brine: StandardMaterial3D
var _mat_lamp: StandardMaterial3D


func plan_kind() -> String:
	return "f34_salt_altar_chandelier_and_bridges"


func shape_key() -> Array:
	return ["f34_salt_altar_bridges", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(1.0, 1.5),
		Vector2(27.8, 1.5),
		Vector2(27.8, 42.5),
		Vector2(1.0, 42.5),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F34SaltAltarChandelierAndBridges"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_north_salt_altar_terrace_and_stairs(root)
	_build_giant_salt_crystal_chandelier(root)
	_build_timber_cribbing_truss_bridges_and_vault_catwalk(root)
	_build_winches_bells_and_f35_copper_pipes(root)


func _init_materials() -> void:
	_mat_spruce = F34Mats.brine_soaked_spruce_cribbing()
	_mat_salt_floor = F34Mats.dark_brown_salt_floor()
	_mat_salt_wall = F34Mats.pale_chiseled_rock_salt_wall()
	_mat_salt_edge = F34Mats.pure_white_salt_crust_edge()
	_mat_brass = F34Mats.brass_winch_and_porcelain_sign()
	_mat_crystal = F34Mats.salt_crystal_chandelier_glass()
	_mat_copper = F34Mats.red_copper_air_pipe()
	_mat_brine = F34Mats.shallow_brine_pool()
	_mat_lamp = F34Mats.warm_mine_lamp_glass()


# ==============================================================================
# 1. 北端盐雕祭坛露台与双翼盐雕石阶 (Z in [2..15], X in [6..22], Y = -16..-12m)
# ==============================================================================
func _build_north_salt_altar_terrace_and_stairs(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "NorthSaltAltarTerraceAndStairs"
	parent.add_child(g)

	# 祭坛露台实体盐岩基座 (Y = -16.0 .. -12.0m, X in [7.6..20.4], Z in [2.0..8.8])
	_add_box(g, "AltarTerraceBaseMass",
		Vector3(14.0, -14.0, 5.4), Vector3(12.8, 4.0, 6.8), _mat_salt_wall, true, false)
	# 祭坛露台顶面 (Y = -12.0m，平顶 BoxShape3D 入 &"walkable")
	_add_walkable_deck(g, "AltarTerraceDeck",
		Vector3(14.0, -12.0, 5.4), Vector3(13.2, 0.28, 7.0), _mat_salt_floor, _mat_salt_edge)

	# 盐岩浮雕祭坛背壁 (Reredos) @ Z = 2.6m, Y = -12.0 .. -5.2m
	_add_box(g, "AltarReliefBackdrop", Vector3(14.0, -8.6, 2.55), Vector3(9.6, 6.6, 0.90), _mat_salt_wall, true, false)
	for rx: float in [9.8, 12.0, 16.0, 18.2]:
		_add_box(g, "AltarReliefPilaster_%.1f" % rx,
			Vector3(rx, -8.5, 3.05), Vector3(0.55, 6.8, 0.42), _mat_salt_edge, true, false)
	# 中央盐雕尖拱龛与祭坛石桌
	_add_strut(g, "AltarNicheArchL", Vector3(12.0, -5.8, 3.05), Vector3(14.0, -4.4, 3.05), 0.36, _mat_salt_edge)
	_add_strut(g, "AltarNicheArchR", Vector3(16.0, -5.8, 3.05), Vector3(14.0, -4.4, 3.05), 0.36, _mat_salt_edge)
	_add_box(g, "SaltCarvedAltarTable", Vector3(14.0, -11.35, 5.2), Vector3(3.2, 1.05, 1.35), _mat_salt_wall, true, false)
	_add_box(g, "AltarTopSlab", Vector3(14.0, -10.78, 5.2), Vector3(3.45, 0.14, 1.55), _mat_salt_edge, false, false)

	# 祭坛四角华盖柱与暖光矿灯
	for ax: float in [11.6, 16.4]:
		for az: float in [4.0, 6.6]:
			_add_box(g, "CiboriumSaltCol_%.1f_%.1f" % [ax, az],
				Vector3(ax, -9.2, az), Vector3(0.42, 5.4, 0.42), _mat_salt_wall, true, false)
		_build_mine_lamp_post(g, "AltarTerraceLamp_%.1f" % ax, Vector3(ax, -11.86, 8.2))

	# 双翼盐雕石阶 (西翼 X=6.8 与东翼 X=21.2，从 Y=-16.0m, Z=15.4 稳步登至 Y=-12.0m, Z=8.6)
	# 平顶 BoxShape3D 宽 1.80m >= 1.20m，入 &"walkable"
	_build_salt_stair_flight(g, "AltarWingStairWest",
		Vector3(6.8, -16.0, 15.4), Vector3(6.8, -12.0, 8.6), 1.80)
	_build_salt_stair_flight(g, "AltarWingStairEast",
		Vector3(21.2, -16.0, 15.4), Vector3(21.2, -12.0, 8.6), 1.80)
	# 中央下沉仪仗盐阶 (连通至露台前阶坪)
	_build_salt_stair_flight(g, "AltarCenterStair",
		Vector3(14.0, -16.0, 15.6), Vector3(14.0, -12.0, 8.8), 2.40)

	# 露台前双侧浅卤水倒影池 (关闭阴影)
	_add_box(g, "BrineReflectionPoolW", Vector3(10.4, -15.86, 12.2), Vector3(4.2, 0.08, 5.8), _mat_brine, false, false, false)
	_add_box(g, "BrineReflectionPoolE", Vector3(17.6, -15.86, 12.2), Vector3(4.2, 0.08, 5.8), _mat_brine, false, false, false)


# ==============================================================================
# 2. 中殿巨型盐晶主吊灯 (中心 (14.0, -1.0, 22.0)，B 变体折射高亮分光)
# ==============================================================================
func _build_giant_salt_crystal_chandelier(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "GiantSaltCrystalChandelier"
	g.position = Vector3(14.0, -1.0, 22.0)
	if variant_mode == 2:
		# 变体 C (C_ClockCounterStepCLK4)：发条反步偏转角
		g.rotation = Vector3(0.05, 0.39, -0.04)
	parent.add_child(g)

	var is_optic_b: bool = (variant_mode == 1)

	# 顶部穹顶悬吊主轴与铁链 (至 Y = +3.8m -> 局部 Y = +4.8m，纯视觉无碰撞)
	_add_visual_cylinder(g, "ChandelierMainRod", Vector3(0.0, 1.8, 0.0), 0.10, 6.2, _mat_spruce, Vector3.ZERO)
	_add_visual_cylinder(g, "ChandelierBrassBoss", Vector3(0.0, -2.55, 0.0), 0.42, 0.55, _mat_brass, Vector3.ZERO)

	# 三层八角锻铁环 + 垂挂盐晶棱柱簇 + 矿灯球
	var tiers: Array[Vector3] = [
		Vector3(3.15, -1.35, 16.0), # 下层巨环：半径 3.15m，Y=-2.35m，16 簇盐晶
		Vector3(2.15, 0.00, 12.0),  # 中层主环：半径 2.15m，Y=-1.00m，12 簇盐晶
		Vector3(1.15, 1.35, 8.0),   # 上层冠环：半径 1.15m，Y=+0.35m，8 簇盐晶
	]
	for t_i: int in range(tiers.size()):
		var td: Vector3 = tiers[t_i]
		var rad: float = td.x
		var ty: float = td.y
		var cnt: int = int(td.z)

		# 八角锻铁承重环 (8 段直杆组成清晰八边形工业大教堂轮廓)
		for side: int in range(8):
			var a0: float = float(side) * PI * 0.25
			var a1: float = float(side + 1) * PI * 0.25
			var p0 := Vector3(cos(a0) * rad, ty, sin(a0) * rad)
			var p1 := Vector3(cos(a1) * rad, ty, sin(a1) * rad)
			_add_strut(g, "OctRing_%d_%d" % [t_i, side], p0, p1, 0.14, _mat_spruce)
			# 斜拉悬链至主轴
			if side % 2 == 0:
				_add_strut(g, "RingChain_%d_%d" % [t_i, side], p0, Vector3(0.0, ty + 1.85, 0.0), 0.045, _mat_brass)

		# 环绕悬吊的盐晶晶体簇 (全部关闭阴影)
		for k: int in range(cnt):
			var ang: float = float(k) * TAU / float(cnt)
			var cx: float = cos(ang) * rad
			var cz: float = sin(ang) * rad
			# 垂挂尖盐晶棱柱
			var crys := MeshInstance3D.new()
			crys.name = "SaltCrystalCluster_%d_%d" % [t_i, k]
			var bm := BoxMesh.new()
			bm.size = Vector3(0.24, 0.92 + float(k % 2) * 0.35, 0.24)
			crys.mesh = bm
			crys.material_override = _mat_crystal
			crys.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			crys.position = Vector3(cx, ty - 0.52, cz)
			crys.rotation = Vector3(0.08, ang + 0.4, 0.08)
			g.add_child(crys)

			# 环顶暖光矿灯珠
			if k % 2 == 0:
				_add_sphere(g, "ChandelierLamp_%d_%d" % [t_i, k],
					Vector3(cx, ty + 0.26, cz), 0.16 if not is_optic_b else 0.22, _mat_lamp)

	# 变体 B (B_OpticPressureLiftS3)：巨型盐晶主吊灯折射高亮分光光束 (全部禁阴影、零碰撞)
	if is_optic_b:
		# 向下直射中殿的中央分光主柱
		_add_visual_cylinder(g, "OpticCentralDownBeam",
			Vector3(0.0, -7.2, 0.0), 1.45, 11.5, _mat_crystal, Vector3.ZERO, false)
		# 四向斜射祭坛、东西排架与 F35 气管的折射分光束
		var ray_targets: Array[Vector3] = [
			Vector3(0.0, -8.5, -14.0),  # 射向北盐雕祭坛
			Vector3(10.5, -5.5, 0.0),   # 射向东侧 F35 红铜气管与绞盘
			Vector3(-10.5, -5.5, 0.0),  # 射向西侧原木排架
			Vector3(0.0, -4.2, 10.0),   # 射向南侧原木桁架桥
		]
		for r_i: int in range(ray_targets.size()):
			var tgt: Vector3 = ray_targets[r_i]
			var beam := MeshInstance3D.new()
			beam.name = "OpticRefractedRay_%d" % r_i
			var rlen: float = tgt.length()
			var rbox := BoxMesh.new()
			rbox.size = Vector3(0.42, 0.42, rlen)
			beam.mesh = rbox
			beam.material_override = _mat_lamp if (r_i % 2 == 0) else _mat_crystal
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			beam.position = tgt * 0.5
			beam.basis = Basis.looking_at(tgt / rlen, Vector3.UP)
			g.add_child(beam)


# ==============================================================================
# 3. 贴壁木构排架各层栈道、原木桁架天桥与穹顶下原木顶撑猫道 (全平顶 BoxShape3D 宽 >= 1.20m)
# ==============================================================================
func _build_timber_cribbing_truss_bridges_and_vault_catwalk(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "TimberCribbingAndTrussBridges"
	parent.add_child(g)

	# ---- A. 东西贴壁木构排架立柱与三层栈道 (Y = -12m, -8m, -4m) ----
	var bent_zs: Array[float] = [8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0, 40.0]
	for is_west: bool in [true, false]:
		var tag: String = "W" if is_west else "E"
		var outer_x: float = 1.45 if is_west else 26.55
		var inner_x: float = 3.55 if is_west else 24.45
		var mid_x: float = (outer_x + inner_x) * 0.5

		# 竖向卤水浸渍云杉排架主立柱 (Y = -16.0 .. +3.6m，使用 BoxShape3D 碰撞)
		for bz: float in bent_zs:
			_add_box(g, "CribbingColOut_%s_%.0f" % [tag, bz],
				Vector3(outer_x, -6.2, bz), Vector3(0.36, 19.6, 0.36), _mat_spruce, true, false)
			_add_box(g, "CribbingColIn_%s_%.0f" % [tag, bz],
				Vector3(inner_x, -6.2, bz), Vector3(0.36, 19.6, 0.36), _mat_spruce, true, false)
			# 排架横向木撑
			for hy: float in [-12.0, -8.0, -4.0, 1.6]:
				_add_box(g, "CribbingTie_%s_%.0f_%.0f" % [tag, bz, hy],
					Vector3(mid_x, hy - 0.25, bz), Vector3(2.3, 0.28, 0.28), _mat_spruce, false, false)

		# 三层贴壁栈道 (宽 2.20m >= 1.20m，平顶 BoxShape3D 入 &"walkable")
		for ty: float in [-12.0, -8.0, -4.0]:
			_add_walkable_deck(g, "WallCribbingWalk_%s_Y%.0f" % [tag, ty],
				Vector3(mid_x, ty, 24.0), Vector3(2.20, 0.24, 33.2), _mat_spruce, _mat_salt_edge)
			var rail_x: float = inner_x + (0.04 if is_west else -0.04)
			# 避开跨厅桁架桥入口 (Z=14 在 Y=-8，Z=30 在 Y=-4)
			if is_equal_approx(ty, -8.0):
				_add_timber_railing(g, "CribRail_%s_m8_A" % tag, Vector3(rail_x, ty + 0.12, 7.6), Vector3(rail_x, ty + 0.12, 13.2), 1.02)
				_add_timber_railing(g, "CribRail_%s_m8_B" % tag, Vector3(rail_x, ty + 0.12, 14.8), Vector3(rail_x, ty + 0.12, 40.4), 1.02)
			elif is_equal_approx(ty, -4.0):
				_add_timber_railing(g, "CribRail_%s_m4_A" % tag, Vector3(rail_x, ty + 0.12, 7.6), Vector3(rail_x, ty + 0.12, 29.2), 1.02)
				_add_timber_railing(g, "CribRail_%s_m4_B" % tag, Vector3(rail_x, ty + 0.12, 30.8), Vector3(rail_x, ty + 0.12, 40.4), 1.02)
			else:
				_add_timber_railing(g, "CribRail_%s_m12" % tag, Vector3(rail_x, ty + 0.12, 7.6), Vector3(rail_x, ty + 0.12, 40.4), 1.02)

	# 各层间折返木楼梯 (平滑 BoxShape3D 宽 1.25m >= 1.20m，入 &"walkable")
	_build_salt_stair_flight(g, "CribStairW_m12_to_m8", Vector3(2.5, -12.0, 38.6), Vector3(2.5, -8.0, 31.8), 1.25)
	_build_salt_stair_flight(g, "CribStairW_m8_to_m4", Vector3(2.5, -8.0, 20.8), Vector3(2.5, -4.0, 27.6), 1.25)
	_build_salt_stair_flight(g, "CribStairE_m12_to_m8", Vector3(25.5, -12.0, 38.6), Vector3(25.5, -8.0, 31.8), 1.25)
	_build_salt_stair_flight(g, "CribStairE_m8_to_m4", Vector3(25.5, -8.0, 12.2), Vector3(25.5, -4.0, 19.0), 1.25)

	# ---- B. 两座跨厅原木桁架天桥 (Z = 14.0m @ Y = -8.0m，Z = 30.0m @ Y = -4.0m) ----
	# 严禁圆柱碰撞，严格使用宽 1.50m (>= 1.20m) 平顶 BoxShape3D 入 &"walkable"！
	_build_log_truss_bridge(g, "LogTrussBridge_Z14_Ym8", 14.0, -8.0)
	_build_log_truss_bridge(g, "LogTrussBridge_Z30_Ym4", 30.0, -4.0)

	# ---- C. 穹顶下原木顶撑猫道 (Y = +1.60m，贴近 +3.8m 盐洞顶，宽 1.30m 平顶 BoxShape3D) ----
	_add_walkable_deck(g, "VaultCatwalkWest",
		Vector3(4.15, 1.60, 22.0), Vector3(1.30, 0.20, 26.0), _mat_spruce, _mat_salt_edge)
	_add_walkable_deck(g, "VaultCatwalkEast",
		Vector3(23.85, 1.60, 22.0), Vector3(1.30, 0.20, 26.0), _mat_spruce, _mat_salt_edge)
	_add_walkable_deck(g, "VaultCatwalkNorthCross",
		Vector3(14.0, 1.60, 10.0), Vector3(19.0, 0.20, 1.30), _mat_spruce, _mat_salt_edge)
	_add_walkable_deck(g, "VaultCatwalkSouthCross",
		Vector3(14.0, 1.60, 34.0), Vector3(19.0, 0.20, 1.30), _mat_spruce, _mat_salt_edge)

	# 穹顶下原木顶撑立柱 (Y = +1.70 .. +3.90m 顶紧洞顶岩盐)
	for px: float in [4.15, 10.0, 18.0, 23.85]:
		for pz: float in [10.0, 34.0]:
			_add_visual_cylinder(g, "VaultRoofLogProp_%.1f_%.0f" % [px, pz],
				Vector3(px, 2.80, pz), 0.22, 2.30, _mat_spruce, Vector3.ZERO)
	# 从 E0(-4.0m) 登上穹顶猫道 (Y = +1.60m) 的东西长斜梯 (宽 1.25m, walkable)
	_build_salt_stair_flight(g, "StairToVaultCatwalkW", Vector3(4.15, -4.0, 28.0), Vector3(4.15, 1.60, 18.2), 1.25)
	_build_salt_stair_flight(g, "StairToVaultCatwalkE", Vector3(23.85, -4.0, 16.0), Vector3(23.85, 1.60, 25.8), 1.25)


func _build_log_truss_bridge(parent: Node3D, bridge_name: String, bz: float, by: float) -> void:
	var g := Node3D.new()
	g.name = bridge_name
	parent.add_child(g)

	# 平顶可走主桥面 (宽 1.50m >= 1.20m，BoxShape3D 入 &"walkable"，零圆柱碰撞！)
	_add_walkable_deck(g, "Deck",
		Vector3(14.0, by, bz), Vector3(21.2, 0.26, 1.50), _mat_spruce, _mat_salt_edge)

	# 视觉圆原木纵梁与上弦豪式桁架 (纯视觉，不挂 CylinderShape3D)
	for side_z: float in [-0.72, 0.72]:
		_add_visual_cylinder(g, "LowerLogChord_%.2f" % side_z,
			Vector3(14.0, by - 0.18, bz + side_z), 0.18, 21.4, _mat_spruce, Vector3(0.0, 0.0, PI * 0.5))
		_add_visual_cylinder(g, "UpperLogChord_%.2f" % side_z,
			Vector3(14.0, by + 1.85, bz + side_z), 0.14, 19.6, _mat_spruce, Vector3(0.0, 0.0, PI * 0.5))
		for k: int in range(6):
			var x0: float = 4.2 + float(k) * 3.25
			var x1: float = x0 + 3.25
			_add_strut(g, "TrussVert_%d_%.2f" % [k, side_z], Vector3(x0, by, bz + side_z), Vector3(x0, by + 1.85, bz + side_z), 0.12, _mat_spruce)
			_add_strut(g, "TrussDiag_%d_%.2f" % [k, side_z], Vector3(x0, by, bz + side_z), Vector3(x1, by + 1.85, bz + side_z), 0.11, _mat_spruce)

	# 桥侧防护栏杆与矿灯
	_add_timber_railing(g, "BridgeRailN", Vector3(3.6, by + 0.13, bz - 0.70), Vector3(24.4, by + 0.13, bz - 0.70), 1.02)
	_add_timber_railing(g, "BridgeRailS", Vector3(3.6, by + 0.13, bz + 0.70), Vector3(24.4, by + 0.13, bz + 0.70), 1.02)
	_build_mine_lamp_post(g, "BridgeCenterLamp", Vector3(14.0, by + 0.13, bz - 0.70))


# ==============================================================================
# 4. 黄铜绞盘台、矿井铜铃与明敷红铜高压气管直通东侧 F35
# ==============================================================================
func _build_winches_bells_and_f35_copper_pipes(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "WinchesBellsAndF35Pipes"
	parent.add_child(g)

	# 东西两座黄铜绞盘台 (含绞盘鼓、白瓷标牌与矿井铜铃)
	_build_brass_winch_station(g, "EastBrassWinchStation", Vector3(25.2, -8.0, 22.0))
	_build_brass_winch_station(g, "WestBrassWinchStation", Vector3(2.8, -4.0, 22.0))

	# 矿井铜铃 (悬于祭坛入口与两座原木桁架桥端头)
	_build_mine_signal_bell(g, "AltarMineBell", Vector3(8.4, -9.8, 8.6))
	_build_mine_signal_bell(g, "BridgeZ14MineBell", Vector3(24.2, -5.9, 13.3))
	_build_mine_signal_bell(g, "BridgeZ30MineBell", Vector3(3.8, -1.9, 29.3))

	# 明敷红铜高压气管直通东侧 F35 (沿东排架爬升并在 Y=-8.0m 与 Y=-4.0m 直穿 X = 28.0m 边界！)
	for py: float in [-7.1, -3.1]:
		for pz: float in [20.6, 23.4]:
			# 水平直穿东侧 F35 边界的红铜主管 (X = 23.6 .. 28.0m)
			_add_visual_cylinder(g, "F35CopperAirPipe_Y%.0f_Z%.1f" % [py, pz],
				Vector3(25.8, py, pz), 0.16, 4.4, _mat_copper, Vector3(0.0, 0.0, PI * 0.5))
			# 黄铜穿墙法兰与截止阀轮
			_add_visual_cylinder(g, "F35PipeFlange_Y%.0f_Z%.1f" % [py, pz],
				Vector3(27.85, py, pz), 0.28, 0.14, _mat_brass, Vector3(0.0, 0.0, PI * 0.5))
			_add_torus(g, "F35PipeBrassValve_Y%.0f_Z%.1f" % [py, pz],
				Vector3(24.6, py + 0.34, pz), 0.16, 0.22, _mat_brass, Vector3.ZERO)
		# 竖向红铜汇流总立管 (Y = -15.5 .. -2.5m @ X = 23.8, Z = 22.0)
		_add_visual_cylinder(g, "F35CopperRiser_Y%.0f" % py,
			Vector3(23.8, -9.0, 22.0), 0.20, 13.0, _mat_copper, Vector3.ZERO)


func _build_brass_winch_station(parent: Node3D, winch_name: String, base_pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = winch_name
	g.position = base_pos
	parent.add_child(g)

	# 绞盘木框架 + 视觉黄铜绞盘鼓 (外挂 BoxShape3D 整体碰撞，绝不用 CylinderShape3D)
	_add_box(g, "WinchFrameBox", Vector3(0.0, 0.72, 0.0), Vector3(1.10, 1.25, 1.85), _mat_spruce, true, false)
	_add_visual_cylinder(g, "BrassWinchDrum", Vector3(0.0, 0.88, 0.0), 0.42, 1.45, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0))
	_add_torus(g, "WinchHandwheel", Vector3(0.0, 0.92, 0.98), 0.28, 0.36, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0))
	_add_box(g, "WinchPorcelainSign", Vector3(0.0, 1.65, 0.0), Vector3(0.10, 0.42, 0.85), _mat_salt_edge, false, false)


func _build_mine_signal_bell(parent: Node3D, bell_name: String, pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = bell_name
	g.position = pos
	parent.add_child(g)

	_add_strut(g, "Bracket", Vector3(0.0, 0.25, 0.0), Vector3(0.0, 0.0, 0.0), 0.05, _mat_spruce)
	var mi := MeshInstance3D.new()
	mi.name = "BrassBell"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.22
	cyl.height = 0.30
	mi.mesh = cyl
	mi.material_override = _mat_brass
	mi.position = Vector3(0.0, -0.15, 0.0)
	g.add_child(mi)


# ==============================================================================
# 通用构建辅助方法 (严格禁止 CylinderShape3D，所有碰撞均用 BoxShape3D)
# ==============================================================================
func _build_salt_stair_flight(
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
	_add_strut(g, "StringerL", p_start + side_vec, p_end + side_vec, 0.14, _mat_spruce)
	_add_strut(g, "StringerR", p_start - side_vec, p_end - side_vec, 0.14, _mat_spruce)
	_add_strut(g, "HandrailL",
		p_start + side_vec + Vector3(0.0, 1.0, 0.0),
		p_end + side_vec + Vector3(0.0, 1.0, 0.0), 0.05, _mat_salt_edge)
	_add_strut(g, "HandrailR",
		p_start - side_vec + Vector3(0.0, 1.0, 0.0),
		p_end - side_vec + Vector3(0.0, 1.0, 0.0), 0.05, _mat_salt_edge)

	var steps: int = maxi(4, int(round(absf(diff.y) / 0.25)))
	var tread_depth: float = horiz_len / float(steps) + 0.06
	var yaw: float = atan2(diff.x, diff.z)
	for i: int in range(steps):
		var t: float = (float(i) + 0.5) / float(steps)
		var sp: Vector3 = p_start.lerp(p_end, t)
		var tread := MeshInstance3D.new()
		tread.name = "Tread_%d" % i
		var box := BoxMesh.new()
		box.size = Vector3(width, 0.08, tread_depth)
		tread.mesh = box
		tread.material_override = _mat_salt_edge if (i % 3 == 0) else _mat_salt_wall
		tread.position = sp
		tread.rotation.y = yaw
		g.add_child(tread)

	# 平顶 BoxShape3D 斜坡碰撞 Clip (宽 >= 1.20m，入 &"walkable")
	var ramp_body := StaticBody3D.new()
	ramp_body.name = "StairWalkableClip"
	ramp_body.add_to_group(&"walkable")
	ramp_body.position = (p_start + p_end) * 0.5 - Vector3(0.0, 0.06, 0.0)
	var pitch: float = atan2(diff.y, horiz_len)
	ramp_body.rotation = Vector3(-pitch, yaw, 0.0)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(maxf(width, 1.20), 0.16, total_len)
	col.shape = shape
	ramp_body.add_child(col)
	g.add_child(ramp_body)


func _build_mine_lamp_post(parent: Node3D, lamp_name: String, base_pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = lamp_name
	g.position = base_pos
	parent.add_child(g)

	_add_visual_cylinder(g, "Post", Vector3(0.0, 0.85, 0.0), 0.05, 1.70, _mat_spruce, Vector3.ZERO)
	_add_sphere(g, "MineLampGlow", Vector3(0.0, 1.82, 0.0), 0.16, _mat_lamp)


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


func _add_timber_railing(parent: Node3D, rail_name: String, p0: Vector3, p1: Vector3, height: float) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.05:
		return
	var g := Node3D.new()
	g.name = rail_name
	parent.add_child(g)

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.06, _mat_salt_edge)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.045, _mat_spruce)

	var posts: int = maxi(2, int(ceil(length / 2.0)) + 1)
	for i: int in range(posts):
		var t: float = float(i) / float(posts - 1)
		var pos: Vector3 = p0.lerp(p1, t)
		_add_box(g, "Post_%d" % i,
			pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.07, height, 0.07), _mat_spruce, false, false)

	var mid: Vector3 = (p0 + p1) * 0.5 + Vector3(0.0, height * 0.5, 0.0)
	var body := StaticBody3D.new()
	body.name = "RailCollider"
	body.position = mid
	body.rotation.y = atan2(diff.x, diff.z)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.10, height, length)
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


func _add_visual_cylinder(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot: Vector3,
	cast_shadows: bool = true
) -> void:
	# 纯视觉圆柱体，严格不挂 CylinderShape3D
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	mi.rotation = rot
	if not cast_shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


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
