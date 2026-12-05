@tool
class_name F32SluiceBridgeAndSignageComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F32 · 克利希溢流堰与分水闸巨厅 (S05-06) — SA-03 E1 跨厅砖石闸桥、E3 钢制天桥、四向巴黎蓝白珐琅水尺牌与 E-1 沉砂池暗渠廊
## 统一坐标系：X in [0..28m], Y in [-8..+8m], Z in [0..40m]
## 所有可走面带真实碰撞入 &"walkable" 组，水体与发光灯罩关闭投射阴影。

const F32Mats = preload("res://levels/liminal_64/batch_04/f32/F32Materials.gd")

@export_enum("A_CanonicalClichyWeir", "B_MasterDispatchP3Active", "C_EmergencyDrainW0Bypass")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_iron: StandardMaterial3D
var _mat_stone: StandardMaterial3D
var _mat_brick: StandardMaterial3D
var _mat_crest: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_enamel: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_lamp: StandardMaterial3D
var _mat_red: StandardMaterial3D
var _mat_green: StandardMaterial3D


func plan_kind() -> String:
	return "f32_sluice_bridge_and_signage"


func shape_key() -> Array:
	return ["f32_sluice_bridge_signage", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.8, 0.8),
		Vector2(27.2, 0.8),
		Vector2(27.2, 39.2),
		Vector2(0.8, 39.2),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F32SluiceBridgeAndSignage"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_e1_masonry_sluice_bridges(root)
	_build_e3_vault_steel_catwalk(root)
	_build_four_cardinal_enamel_signboards(root)
	_build_e_minus1_desilting_and_siphon_galleries(root)


func _init_materials() -> void:
	_mat_iron = F32Mats.black_cast_iron_gate()
	_mat_stone = F32Mats.wet_chiseled_stone()
	_mat_brick = F32Mats.glazed_brick_vault_wall()
	_mat_crest = F32Mats.pale_granite_weir_crest()
	_mat_brass = F32Mats.brass_handwheel()
	_mat_enamel = F32Mats.blue_white_enamel_sign()
	_mat_water = F32Mats.dark_rushing_canal_water()
	_mat_lamp = F32Mats.warm_gas_lamp_glass()
	_mat_red = F32Mats.hydraulic_status_red()
	_mat_green = F32Mats.hydraulic_status_green()


# ==============================================================================
# 1. E1(+4m) 跨厅砖石拱桥与齿条手摇闸门操作栈道 (宽 3.0m, Z in [12..15] 与 Z in [25..28])
# ==============================================================================
func _build_e1_masonry_sluice_bridges(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E1MasonrySluiceBridges"
	parent.add_child(g)

	var bridge_zs: Array[float] = [13.5, 26.5] # Z in [12..15] 与 Z in [25..28]，宽严格 3.0m
	for b_idx: int in range(bridge_zs.size()):
		var bz: float = bridge_zs[b_idx]
		var b_node := Node3D.new()
		b_node.name = "SluiceArchBridge_%d" % (b_idx + 1)
		g.add_child(b_node)

		# 桥面主通道 (X in [1.0..27.0], 宽 3.0m, Y = +4.0m) — walkable
		_add_walkable_deck(b_node, "BridgeDeck",
			Vector3(14.0, 4.0, bz), Vector3(26.0, 0.34, 3.00), _mat_stone, _mat_crest)

		# 桥下釉面砖拱肩与水下凿石分水墩 (X = 4.6, 14.0, 23.4，留空宽大泄水主拱通道)
		for px: float in [4.6, 14.0, 23.4]:
			_add_box(b_node, "BridgeCutwaterPier_%.1f" % px,
				Vector3(px, -0.9, bz), Vector3(1.55, 9.5, 3.15), _mat_stone, true, false)
			_add_box(b_node, "PierCapTrim_%.1f" % px,
				Vector3(px, 3.72, bz), Vector3(1.75, 0.24, 3.30), _mat_crest, false, false)

		# 拱桥两跨分段釉面砖拱肋 (X in [5.4..13.2] 与 X in [14.8..22.6])
		var span_pairs: Array[Vector2] = [Vector2(5.4, 13.2), Vector2(14.8, 22.6)]
		for s_i: int in range(span_pairs.size()):
			var sp: Vector2 = span_pairs[s_i]
			for k: int in range(6):
				var t0: float = float(k) / 6.0
				var t1: float = float(k + 1) / 6.0
				var x0: float = lerpf(sp.x, sp.y, t0)
				var x1: float = lerpf(sp.x, sp.y, t1)
				var y0: float = 2.0 + sin(t0 * PI) * 1.75
				var y1: float = 2.0 + sin(t1 * PI) * 1.75
				_add_strut(b_node, "BrickArchRibN_%d_%d" % [s_i, k],
					Vector3(x0, y0, bz - 1.32), Vector3(x1, y1, bz - 1.32), 0.32, _mat_brick)
				_add_strut(b_node, "BrickArchRibS_%d_%d" % [s_i, k],
					Vector3(x0, y0, bz + 1.32), Vector3(x1, y1, bz + 1.32), 0.32, _mat_brick)

		# 桥面南北双侧铸铁栏杆 (两端留通往侧廊与楼梯的出口)
		_add_iron_railing(b_node, "BridgeRailN", Vector3(2.8, 4.17, bz - 1.44), Vector3(25.2, 4.17, bz - 1.44), 1.05)
		_add_iron_railing(b_node, "BridgeRailS", Vector3(2.8, 4.17, bz + 1.44), Vector3(25.2, 4.17, bz + 1.44), 1.05)

		# 每座闸桥安装 3 组 (总计 6 组) 铸铁蜗杆齿条启闭机座、黄铜手轮与分水铜铃！
		var gear_xs: Array[float] = [8.2, 14.0, 19.8]
		for gx: float in gear_xs:
			_build_worm_rack_sluice_gear(b_node, "WormRackGear_%.1f" % gx, Vector3(gx, 4.17, bz - 0.95))

	# 东西两侧 E1(+4m) 纵向联络栈道 (衔接南北两座闸桥 Z in [15.0..25.0]) — walkable
	_add_walkable_deck(g, "E1WestSideGallery",
		Vector3(1.90, 4.0, 20.0), Vector3(1.80, 0.28, 10.2), _mat_stone, _mat_crest)
	_add_walkable_deck(g, "E1EastSideGallery",
		Vector3(26.10, 4.0, 20.0), Vector3(1.80, 0.28, 10.2), _mat_stone, _mat_crest)
	_add_iron_railing(g, "E1WestGalleryRail", Vector3(2.74, 4.14, 15.0), Vector3(2.74, 4.14, 25.0), 1.05)
	_add_iron_railing(g, "E1EastGalleryRail", Vector3(25.26, 4.14, 15.0), Vector3(25.26, 4.14, 25.0), 1.05)

	# 桥头暖光煤气灯柱
	for lz: float in [12.15, 14.85, 25.15, 27.85]:
		_build_gas_lamp_post(g, "BridgeLampW_%.2f" % lz, Vector3(3.1, 4.17, lz))
		_build_gas_lamp_post(g, "BridgeLampE_%.2f" % lz, Vector3(24.9, 4.17, lz))


func _build_worm_rack_sluice_gear(parent: Node3D, gear_name: String, base_pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = gear_name
	g.position = base_pos
	parent.add_child(g)

	# 铸铁蜗杆齿条启闭机座
	_add_box(g, "GearPedestal", Vector3(0.0, 0.56, 0.0), Vector3(0.76, 1.12, 0.58), _mat_iron, true, false)
	_add_cylinder(g, "WormGearDrum", Vector3(0.0, 1.18, 0.0), 0.26, 0.52, _mat_iron, Vector3(0.0, 0.0, PI * 0.5), false)

	# 竖向钢齿条丝杆 (变体 B 提闸升起，变体 C 压低锁闭)
	var rack_lift: float = 0.0
	if variant_mode == 1:
		rack_lift = 0.58
	elif variant_mode == 2:
		rack_lift = -0.35
	_add_box(g, "ToothedRackStem", Vector3(0.0, 1.45 + rack_lift, 0.0), Vector3(0.11, 1.65, 0.11), _mat_iron, false, false)
	_add_cylinder(g, "RackCapNut", Vector3(0.0, 2.30 + rack_lift, 0.0), 0.10, 0.12, _mat_brass, Vector3.ZERO, false)

	# 黄铜大号手轮 (面向栈道中线 +Z)
	_add_torus(g, "BrassHandwheel", Vector3(0.0, 1.18, 0.36), 0.28, 0.36, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0))
	_add_cylinder(g, "HandwheelHub", Vector3(0.0, 1.18, 0.32), 0.08, 0.16, _mat_brass, Vector3(PI * 0.5, 0.0, 0.0), false)

	# 分水铜铃 (侧挂于机座旁短悬铁臂上)
	_add_strut(g, "BellBracket", Vector3(0.36, 1.05, 0.0), Vector3(0.68, 1.32, 0.0), 0.04, _mat_iron)
	_add_tapered_cylinder(g, "DiversionBrassBell", Vector3(0.68, 1.12, 0.0), 0.06, 0.18, 0.26, _mat_brass)


# ==============================================================================
# 2. E3(+6.8m) 拱顶下弦钢制检修天桥 (纵向贯通主厅高空，供高位俯瞰与避雾)
# ==============================================================================
func _build_e3_vault_steel_catwalk(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "E3VaultSteelCatwalk"
	parent.add_child(g)

	# 纵向贯通主厅高空的钢制检修天桥 (X = 14.0, Y = +6.80m, Z in [1.6..38.4], 宽 1.50m) — walkable
	_add_walkable_deck(g, "E3MainLongitudinalCatwalk",
		Vector3(14.0, 6.80, 20.0), Vector3(1.50, 0.18, 36.8), _mat_iron, _mat_crest)

	# 拱顶下弦横向钢拉杆与吊杆 (每隔 4.0m 跨越 X in [1.2..26.8])
	for tz: float in [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0, 36.0]:
		_add_strut(g, "VaultTieBeam_%.0f" % tz, Vector3(1.2, 6.72, tz), Vector3(26.8, 6.72, tz), 0.16, _mat_iron)
		_add_strut(g, "CatwalkHangerW_%.0f" % tz, Vector3(13.25, 6.85, tz), Vector3(13.25, 8.0, tz), 0.08, _mat_iron)
		_add_strut(g, "CatwalkHangerE_%.0f" % tz, Vector3(14.75, 6.85, tz), Vector3(14.75, 8.0, tz), 0.08, _mat_iron)

	# E3 双侧安全护栏 (在 Z=13.5 与 Z=26.5 横向登桥处留出 1.4m 路口)
	_add_iron_railing(g, "E3RailW1", Vector3(13.28, 6.89, 1.8), Vector3(13.28, 6.89, 12.8), 1.00)
	_add_iron_railing(g, "E3RailW2", Vector3(13.28, 6.89, 14.2), Vector3(13.28, 6.89, 25.8), 1.00)
	_add_iron_railing(g, "E3RailW3", Vector3(13.28, 6.89, 27.2), Vector3(13.28, 6.89, 38.2), 1.00)
	_add_iron_railing(g, "E3RailE1", Vector3(14.72, 6.89, 1.8), Vector3(14.72, 6.89, 12.8), 1.00)
	_add_iron_railing(g, "E3RailE2", Vector3(14.72, 6.89, 14.2), Vector3(14.72, 6.89, 25.8), 1.00)
	_add_iron_railing(g, "E3RailE3", Vector3(14.72, 6.89, 27.2), Vector3(14.72, 6.89, 38.2), 1.00)

	# 两条横向支天桥 (Z = 13.5 与 Z = 26.5，连接西/东侧登顶斜梯) — walkable
	_add_walkable_deck(g, "E3CrossBranchWest",
		Vector3(7.90, 6.80, 13.5), Vector3(10.8, 0.18, 1.35), _mat_iron, _mat_crest)
	_add_walkable_deck(g, "E3CrossBranchEast",
		Vector3(20.10, 6.80, 26.5), Vector3(10.8, 0.18, 1.35), _mat_iron, _mat_crest)
	_add_iron_railing(g, "E3CrossWestRailN", Vector3(2.6, 6.89, 12.85), Vector3(13.28, 6.89, 12.85), 1.00)
	_add_iron_railing(g, "E3CrossWestRailS", Vector3(2.6, 6.89, 14.15), Vector3(13.28, 6.89, 14.15), 1.00)
	_add_iron_railing(g, "E3CrossEastRailN", Vector3(14.72, 6.89, 25.85), Vector3(25.4, 6.89, 25.85), 1.00)
	_add_iron_railing(g, "E3CrossEastRailS", Vector3(14.72, 6.89, 27.15), Vector3(25.4, 6.89, 27.15), 1.00)

	# E1(+4.0m) <-> E3(+6.8m) 钢构斜梯 (平滑 walkable 斜坡碰撞)
	_build_steel_stair_flight(g, "StairE1ToE3West", Vector3(1.90, 4.0, 19.6), Vector3(1.90, 6.80, 13.8), 1.15)
	_build_steel_stair_flight(g, "StairE1ToE3East", Vector3(26.10, 4.0, 20.4), Vector3(26.10, 6.80, 26.2), 1.15)


# ==============================================================================
# 3. 4 座巨型巴黎蓝白珐琅方向水尺牌 (北 F25 / 东 F29 / 南 F30 / 西 F04·F11) + 红/绿液压活塞杆
# ==============================================================================
func _build_four_cardinal_enamel_signboards(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "FourCardinalEnamelSignboards"
	parent.add_child(g)

	# 状态规则：
	#   A_Canonical (0)：北/西绿杆常开，东绿中位，南红待命
	#   B_MasterDispatchP3Active (1)：北(F25)/东(F29)绿杆高举，南(F30)红杆闭合，西(F04·F11)绿杆开启
	#   C_EmergencyDrainW0Bypass (2)：四向全红杆锁闭！
	var north_green: bool = (variant_mode != 2)
	var north_high: bool = (variant_mode == 1)
	var east_green: bool = (variant_mode != 2)
	var east_high: bool = (variant_mode == 1)
	var south_green: bool = false # 变体 B 南红杆闭合，变体 C 全红锁闭，变体 A 南红待命
	var west_green: bool = (variant_mode != 2)

	# 北向牌 (F25) — 高悬于北闸桥南侧面对中厅
	_build_enamel_signboard_unit(g, "Signboard_North_F25",
		Vector3(14.0, 5.85, 11.45), 0.0, north_green, north_high)
	# 南向牌 (F30) — 高悬于南闸桥北侧面对中厅
	_build_enamel_signboard_unit(g, "Signboard_South_F30",
		Vector3(14.0, 5.85, 28.55), PI, south_green, false)
	# 东向牌 (F29) — 高悬于东分水口面对中厅
	_build_enamel_signboard_unit(g, "Signboard_East_F29",
		Vector3(24.65, 5.85, 20.0), -PI * 0.5, east_green, east_high)
	# 西向牌 (F04·F11) — 高悬于西分水口面对中厅
	_build_enamel_signboard_unit(g, "Signboard_West_F04_F11",
		Vector3(3.35, 5.85, 20.0), PI * 0.5, west_green, false)


func _build_enamel_signboard_unit(
	parent: Node3D,
	sign_name: String,
	center: Vector3,
	yaw: float,
	is_green_open: bool,
	is_high_raised: bool
) -> void:
	var g := Node3D.new()
	g.name = sign_name
	g.position = center
	g.rotation.y = yaw
	parent.add_child(g)

	# 巨型巴黎蓝白珐琅招牌主体 (4.4 × 1.45m) + 铸铁吊框与花岗岩压条
	_add_box(g, "IronFrame", Vector3.ZERO, Vector3(4.56, 1.62, 0.18), _mat_iron, false, false)
	_add_box(g, "EnamelPlateFront", Vector3(0.0, 0.0, 0.08), Vector3(4.32, 1.38, 0.06), _mat_enamel, false, false)
	_add_box(g, "EnamelPlateBack", Vector3(0.0, 0.0, -0.08), Vector3(4.32, 1.38, 0.06), _mat_enamel, false, false)
	# 顶部双吊杆挂至拱顶
	_add_cylinder(g, "HangerL", Vector3(-1.85, 1.45, 0.0), 0.055, 1.65, _mat_iron, Vector3.ZERO, false)
	_add_cylinder(g, "HangerR", Vector3(1.85, 1.45, 0.0), 0.055, 1.65, _mat_iron, Vector3.ZERO, false)

	# 左右双侧红/绿液压活塞杆指示器 (绿杆高举表示主调度放水，红杆下拉表示锁闭！)
	var status_mat: Material = _mat_green if is_green_open else _mat_red
	var piston_y_off: float = 0.72 if (is_green_open and is_high_raised) else (0.28 if is_green_open else -0.45)

	for side_x: float in [-2.55, 2.55]:
		# 铸铁液压缸筒底座
		_add_cylinder(g, "PistonCylinder_%.2f" % side_x,
			Vector3(side_x, -0.35, 0.0), 0.18, 1.30, _mat_iron, Vector3.ZERO, false)
		# 黄铜密封压盖
		_add_cylinder(g, "PistonCollar_%.2f" % side_x,
			Vector3(side_x, 0.32, 0.0), 0.22, 0.12, _mat_brass, Vector3.ZERO, false)
		# 可升降红/绿发光液压活塞指示杆与顶球
		_add_cylinder(g, "HydraulicStatusRod_%.2f" % side_x,
			Vector3(side_x, 0.78 + piston_y_off, 0.0), 0.11, 1.35, status_mat, Vector3.ZERO, false, false)
		_add_sphere(g, "HydraulicStatusBeacon_%.2f" % side_x,
			Vector3(side_x, 1.48 + piston_y_off, 0.0), 0.22, status_mat)


# ==============================================================================
# 4. E-1(-4m) 沉砂池清淤检修道与倒虹吸暗渠廊 (贴南/北端低水位区布置)
# ==============================================================================
func _build_e_minus1_desilting_and_siphon_galleries(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "EMinus1DesiltingAndSiphonGalleries"
	parent.add_child(g)

	var is_drained_c: bool = (variant_mode == 2)
	var is_high_b: bool = (variant_mode == 1)

	# 南北两端低水位沉砂池清淤检修道 (Y = -4.0m, Z in [1.0..9.2] 与 Z in [30.8..39.0])
	for is_north: bool in [true, false]:
		var tag: String = "North" if is_north else "South"
		var end_walk_z: float = 2.40 if is_north else 37.60
		var basin_cz: float = 6.20 if is_north else 33.80
		var culvert_wall_z: float = 0.85 if is_north else 39.15

		# 端头横向清淤检修道 (宽 2.4m, walkable)
		_add_walkable_deck(g, "DesiltingEndWalk_%s" % tag,
			Vector3(14.0, -4.0, end_walk_z), Vector3(25.6, 0.28, 2.40), _mat_stone, _mat_crest)
		# 东西侧沿清淤窄道 (宽 1.6m, walkable)
		_add_walkable_deck(g, "DesiltingSideW_%s" % tag,
			Vector3(2.00, -4.0, basin_cz), Vector3(1.60, 0.26, 6.20), _mat_stone, _mat_crest)
		_add_walkable_deck(g, "DesiltingSideE_%s" % tag,
			Vector3(26.00, -4.0, basin_cz), Vector3(1.60, 0.26, 6.20), _mat_stone, _mat_crest)

		# 下沉沉砂池底坪 (Y = -5.80m，变体 C 排空后可直接通行绕行！) — walkable
		_add_walkable_deck(g, "GritSettlingBasinFloor_%s" % tag,
			Vector3(14.0, -5.80, basin_cz), Vector3(22.4, 0.28, 5.80), _mat_stone, _mat_brick)

		# 水体覆盖面：A/B 充水奔流 (禁阴影)，C 排空露底
		if not is_drained_c:
			var wy: float = -3.85 if is_high_b else -4.45
			_add_box(g, "SettlingBasinWater_%s" % tag,
				Vector3(14.0, wy, basin_cz), Vector3(22.2, 0.10, 5.60), _mat_water, false, false, false)

		# 倒虹吸暗渠廊三连釉面砖拱口 (X = 8.0, 14.0, 20.0)
		for sx: float in [8.0, 14.0, 20.0]:
			# 拱口两侧湿石墩与釉面砖顶拱
			_add_box(g, "SiphonPierL_%s_%.0f" % [tag, sx],
				Vector3(sx - 1.45, -2.4, culvert_wall_z), Vector3(0.56, 3.2, 1.10), _mat_brick, true, false)
			_add_box(g, "SiphonPierR_%s_%.0f" % [tag, sx],
				Vector3(sx + 1.45, -2.4, culvert_wall_z), Vector3(0.56, 3.2, 1.10), _mat_brick, true, false)
			_add_box(g, "SiphonArchHead_%s_%.0f" % [tag, sx],
				Vector3(sx, -0.68, culvert_wall_z), Vector3(3.50, 0.52, 1.18), _mat_crest, true, false)
			# 倒虹吸拦污铁栅 (变体 C 中央 X=14.0 铁栅上提开启，供紧急排空暗渠绕行！)
			var open_bypass: bool = is_drained_c and is_equal_approx(sx, 14.0)
			if not open_bypass:
				for bar_i: int in range(5):
					var bx: float = sx - 0.90 + float(bar_i) * 0.45
					_add_cylinder(g, "SiphonTrashBar_%s_%.0f_%d" % [tag, sx, bar_i],
						Vector3(bx, -2.4, culvert_wall_z), 0.045, 3.10, _mat_iron, Vector3.ZERO, true)
			else:
				# 暗渠开启状态：拦污铁栅升起并亮起暗渠引导煤气灯
				_add_box(g, "SiphonOpenGrateLifted_%s" % tag,
					Vector3(sx, -1.05, culvert_wall_z), Vector3(2.2, 0.45, 0.12), _mat_iron, false, false)
				_build_gas_lamp_post(g, "SiphonBypassLamp_%s" % tag, Vector3(sx - 1.15, -3.86, end_walk_z))

		# 清淤检修道煤气灯与黄铜清淤冲水阀
		_build_gas_lamp_post(g, "DesiltingLampW_%s" % tag, Vector3(2.2, -3.86, end_walk_z))
		_build_gas_lamp_post(g, "DesiltingLampE_%s" % tag, Vector3(25.8, -3.86, end_walk_z))
		_add_torus(g, "DesiltingFlushWheel_%s" % tag,
			Vector3(11.0, -3.15, end_walk_z), 0.22, 0.30, _mat_brass, Vector3.ZERO)


# ==============================================================================
# 通用构建辅助方法 (严格类型、可走面入 &"walkable" 组)
# ==============================================================================
func _build_steel_stair_flight(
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
	_add_strut(g, "StringerL", p_start + side_vec, p_end + side_vec, 0.10, _mat_iron)
	_add_strut(g, "StringerR", p_start - side_vec, p_end - side_vec, 0.10, _mat_iron)
	_add_strut(g, "HandrailL",
		p_start + side_vec + Vector3(0.0, 1.0, 0.0),
		p_end + side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_crest)
	_add_strut(g, "HandrailR",
		p_start - side_vec + Vector3(0.0, 1.0, 0.0),
		p_end - side_vec + Vector3(0.0, 1.0, 0.0), 0.045, _mat_crest)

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
		tread.material_override = _mat_crest if (i % 3 == 0) else _mat_iron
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


func _build_gas_lamp_post(parent: Node3D, lamp_name: String, base_pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = lamp_name
	g.position = base_pos
	parent.add_child(g)

	_add_cylinder(g, "Post", Vector3(0.0, 0.95, 0.0), 0.045, 1.90, _mat_iron, Vector3.ZERO, false)
	_add_sphere(g, "LampGlobe", Vector3(0.0, 2.02, 0.0), 0.16, _mat_lamp)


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

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.045, _mat_crest)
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


func _add_tapered_cylinder(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	top_r: float,
	bot_r: float,
	height: float,
	mat: Material
) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bot_r
	mesh.height = height
	mesh.radial_segments = 16
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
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
