@tool
class_name F33CrossStreetArchesAndCellarsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F33 · 玛丽金街被埋地下旧街 (S07-02) — SA-03 跨街石拱桥、窗台腰线栈道、地窖排水暗道与拱下检修猫道
## 统一坐标系：X in [0..20m], Y in [-12..+4m], Z in [0..36m]，中央旧街 X in [8..12]
## 建筑规范：
##   - 所有低矮拱门与桥下净空严格 >= 2.15m；
##   - 窗台外侧腰线栈道采用视觉 0.60m / 平顶 BoxShape3D 碰撞 1.10m，栏杆在跃窗处留 1.1m 缺口；
##   - 所有可走面带真实碰撞入 &"walkable" 组，水体与灯罩关闭投射阴影。

const F33Mats = preload("res://levels/liminal_64/batch_05/f33/F33Materials.gd")

@export_enum("A_CanonicalBuriedClose", "B_PneumaticCellarOpenP2", "C_FloodedShopBridgeW3")
var variant_mode: int = 0:
	set(v):
		variant_mode = v
		if Engine.is_editor_hint():
			mesh_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

var _mat_timber: StandardMaterial3D
var _mat_sandstone: StandardMaterial3D
var _mat_cobble: StandardMaterial3D
var _mat_sill: StandardMaterial3D
var _mat_brass: StandardMaterial3D
var _mat_number: StandardMaterial3D
var _mat_steam_pipe: StandardMaterial3D
var _mat_oak_floor: StandardMaterial3D
var _mat_water: StandardMaterial3D
var _mat_sconce: StandardMaterial3D


func plan_kind() -> String:
	return "f33_cross_street_arches_and_cellars"


func shape_key() -> Array:
	return ["f33_cross_street_cellars", variant_mode]


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(3.5, 1.0),
		Vector2(16.5, 1.0),
		Vector2(16.5, 35.0),
		Vector2(3.5, 35.0),
	])


func rebuild() -> void:
	for c: Node in get_children():
		if is_generated(c):
			remove_child(c)
			c.queue_free()

	_init_materials()

	var root := Node3D.new()
	root.name = "F33CrossStreetArchesAndCellars"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_cross_street_arches_and_beams(root)
	_build_windowsill_belt_catwalks(root)
	_build_cellars_hatches_and_downspouts(root)
	_build_vault_soffit_catwalk_and_variants(root)


func _init_materials() -> void:
	_mat_timber = F33Mats.tar_black_timber_brace()
	_mat_sandstone = F33Mats.damp_dark_sandstone_wall()
	_mat_cobble = F33Mats.worn_granite_steep_cobble()
	_mat_sill = F33Mats.pale_sandstone_windowsill()
	_mat_brass = F33Mats.brass_wall_lamp_valve()
	_mat_number = F33Mats.white_porcelain_house_number()
	_mat_steam_pipe = F33Mats.ochre_steam_pipe()
	_mat_oak_floor = F33Mats.aged_oak_tenement_floor()
	_mat_water = F33Mats.dark_seepage_water()
	_mat_sconce = F33Mats.warm_gas_sconce_glass()


# ==============================================================================
# 1. 跨街飞拱与木梁 (Z = 10m / 18m / 26m，宽 1.10m 可走碰撞，桥下净空 >= 2.15m)
# ==============================================================================
func _build_cross_street_arches_and_beams(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "CrossStreetArchesAndBeams"
	parent.add_child(g)

	var arch_zs: Array[float] = [10.0, 18.0, 26.0]
	for az: float in arch_zs:
		# ---- E1 二层跨街石拱桥 (Y = -3.60m，碰撞宽 1.10m，入 &"walkable") ----
		# 桥面距下层街面净空 >= 3.2m (远高于 2.15m)
		_add_walkable_deck(g, "E1StoneArchBridge_Z%.0f" % az,
			Vector3(10.0, -3.60, az), Vector3(4.60, 0.24, 1.10), _mat_sandstone, _mat_sill)
		# 分段砂岩拱肋 (在 X in [8.0..12.0] 间起拱，拱底最低处位于贴墙 Y=-4.5m，中央净高充足)
		for k: int in range(5):
			var t0: float = float(k) / 5.0
			var t1: float = float(k + 1) / 5.0
			var x0: float = lerpf(7.9, 12.1, t0)
			var x1: float = lerpf(7.9, 12.1, t1)
			var y0: float = -4.55 + sin(t0 * PI) * 0.78
			var y1: float = -4.55 + sin(t1 * PI) * 0.78
			_add_strut(g, "StoneArchRibN_%.0f_%d" % [az, k],
				Vector3(x0, y0, az - 0.44), Vector3(x1, y1, az - 0.44), 0.22, _mat_sandstone)
			_add_strut(g, "StoneArchRibS_%.0f_%d" % [az, k],
				Vector3(x0, y0, az + 0.44), Vector3(x1, y1, az + 0.44), 0.22, _mat_sandstone)
		# 桥侧低矮护栏
		_add_timber_railing(g, "E1BridgeRailN_Z%.0f" % az,
			Vector3(8.55, -3.48, az - 0.50), Vector3(11.45, -3.48, az - 0.50), 0.96)
		_add_timber_railing(g, "E1BridgeRailS_Z%.0f" % az,
			Vector3(8.55, -3.48, az + 0.50), Vector3(11.45, -3.48, az + 0.50), 0.96)

		# ---- 三层跨巷重型橡木梁 (Y = -0.80m，净空 2.55m > 2.15m；视觉 0.55m / 可走碰撞 1.10m) ----
		_add_visual_thin_col_wide(g, "UpperOakCrossBeam_Z%.0f" % az,
			Vector3(10.0, -0.80, az), Vector3(4.60, 0.34, 0.56), Vector3(4.60, 0.34, 1.10), _mat_timber, true)
		_add_box(g, "UpperOakTopPlank_Z%.0f" % az,
			Vector3(10.0, -0.60, az), Vector3(4.50, 0.06, 0.62), _mat_oak_floor, false, false)
		# 橡木斜角撑 (贴墙下斜，不侵入中央通行净空)
		_add_strut(g, "OakKneeBraceW_Z%.0f" % az, Vector3(8.02, -1.75, az), Vector3(8.85, -0.88, az), 0.18, _mat_timber)
		_add_strut(g, "OakKneeBraceE_Z%.0f" % az, Vector3(11.98, -1.75, az), Vector3(11.15, -0.88, az), 0.18, _mat_timber)

		# 白瓷旧街门牌与壁挂暖光煤气壁灯
		_add_box(g, "HouseNumberPlaqueW_Z%.0f" % az,
			Vector3(8.04, -2.55, az + 0.85), Vector3(0.05, 0.34, 0.46), _mat_number, false, false)
		_add_box(g, "HouseNumberPlaqueE_Z%.0f" % az,
			Vector3(11.96, -2.55, az - 0.85), Vector3(0.05, 0.34, 0.46), _mat_number, false, false)
		_build_wall_gas_sconce(g, "CloseSconceW_Z%.0f" % az, Vector3(8.18, -2.15, az + 0.85))
		_build_wall_gas_sconce(g, "CloseSconceE_Z%.0f" % az, Vector3(11.82, -2.15, az - 0.85))


# ==============================================================================
# 2. 窗台外侧腰线栈道 (视觉 0.60m / 碰撞 1.10m 磨白砂岩，跃向对面破窗台留 1.1m 缺口)
# ==============================================================================
func _build_windowsill_belt_catwalks(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "WindowsillBeltCatwalks"
	parent.add_child(g)

	# 两层腰线窗台栈道：二层 Y = -3.60m，三层 Y = -0.80m (层间净高 2.55m >= 2.15m)
	var belt_ys: Array[float] = [-3.60, -0.80]
	for by: float in belt_ys:
		var tier_tag: String = "L2" if by < -2.0 else "L3"
		for is_west: bool in [true, false]:
			var side_tag: String = "W" if is_west else "E"
			# 视觉 0.60m 磨白砂岩外挑窗台 (紧贴排屋立面 X=8.0 / X=12.0)
			var vis_x: float = 8.30 if is_west else 11.70
			# 平顶 1.10m 宽可走 BoxShape3D 碰撞体 (确保跑跳稳固防滑落，入 &"walkable")
			var col_x: float = 8.45 if is_west else 11.55
			_add_visual_thin_col_wide(g, "BeltSillCatwalk_%s_%s" % [tier_tag, side_tag],
				Vector3(vis_x, by, 18.0), Vector3(0.60, 0.22, 32.0), Vector3(1.10, 0.22, 32.0), _mat_sill, true, Vector3(col_x - vis_x, 0.0, 0.0))

			# 每 2.5m 一枚砂岩托石牛腿
			for ci: int in range(13):
				var cz: float = 3.0 + float(ci) * 2.5
				_add_box(g, "SillCorbel_%s_%s_%d" % [tier_tag, side_tag, ci],
					Vector3(vis_x - (0.08 if is_west else -0.08), by - 0.24, cz),
					Vector3(0.46, 0.28, 0.22), _mat_sandstone, false, false)

			# 窗台栈道栏杆：在跨街桥口 (Z=10,18,26) 与破窗跃点 (Z=6,14,22,30) 精确留出 1.10m 缺口！
			var rail_x: float = 8.58 if is_west else 11.42
			var rail_spans: Array[Vector2] = [
				Vector2(2.2, 5.45),
				Vector2(6.55, 9.45),
				Vector2(10.55, 13.45),
				Vector2(14.55, 17.45),
				Vector2(18.55, 21.45),
				Vector2(22.55, 25.45),
				Vector2(26.55, 29.45),
				Vector2(30.55, 33.8),
			]
			for r_idx: int in range(rail_spans.size()):
				var sp: Vector2 = rail_spans[r_idx]
				_add_timber_railing(g, "SillRail_%s_%s_%d" % [tier_tag, side_tag, r_idx],
					Vector3(rail_x, by + 0.11, sp.x), Vector3(rail_x, by + 0.11, sp.y), 0.96)

			# 破窗跃点 1.1m 缺口处的黄铜阀门标柱与崩裂窗框暗示
			for gap_z: float in [6.0, 14.0, 22.0, 30.0]:
				_add_cylinder(g, "JumpGapMarker_%s_%s_%.0f" % [tier_tag, side_tag, gap_z],
					Vector3(rail_x, by + 0.56, gap_z - 0.55), 0.045, 0.90, _mat_brass, Vector3.ZERO, false)


# ==============================================================================
# 3. 底层地窖室 (Y = -12.0m)、石板下地窖暗门框架与垂直贯穿铸铁排水立管
# ==============================================================================
func _build_cellars_hatches_and_downspouts(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "CellarsHatchesAndDownspouts"
	parent.add_child(g)

	var is_pneumatic_open_b: bool = (variant_mode == 1)

	# --------------------------------------------------------------------------
	# Y = -12.0m 底层地窖排水暗道与东西地窖室 (净高 3.6m >= 2.15m)
	# --------------------------------------------------------------------------
	# 两侧地窖可走花岗岩地坪 (X in [4.2..9.1] 与 [10.9..15.8]，中央留 1.8m 排水暗沟) — walkable
	_add_walkable_deck(g, "CellarFloorWest",
		Vector3(6.65, -12.0, 18.0), Vector3(4.90, 0.28, 32.0), _mat_cobble, _mat_sill)
	_add_walkable_deck(g, "CellarFloorEast",
		Vector3(13.35, -12.0, 18.0), Vector3(4.90, 0.28, 32.0), _mat_cobble, _mat_sill)
	# 中央下凹排水暗沟底面 (Y = -12.45m) 与渗流水体 (禁阴影)
	_add_walkable_deck(g, "CellarDrainGutterFloor",
		Vector3(10.0, -12.45, 18.0), Vector3(1.80, 0.24, 32.0), _mat_sandstone, _mat_cobble)
	_add_box(g, "CellarDrainWater",
		Vector3(10.0, -12.18, 18.0), Vector3(1.68, 0.06, 31.6), _mat_water, false, false, false)

	# 跨暗沟小石板过桥 (Z = 8, 16, 24, 32m, walkable)
	for gz: float in [8.0, 16.0, 24.0, 32.0]:
		_add_walkable_deck(g, "CellarGutterSlab_Z%.0f" % gz,
			Vector3(10.0, -12.0, gz), Vector3(2.00, 0.20, 1.40), _mat_sill, _mat_cobble)

	# 地窖外墙与分段砖石隔拱墩 (Y = -12.0 .. -8.2m，留 2.6m 高宽大拱门通道)
	_add_box(g, "CellarOuterWallW", Vector3(4.10, -10.1, 18.0), Vector3(0.45, 3.8, 32.0), _mat_sandstone, true, false)
	_add_box(g, "CellarOuterWallE", Vector3(15.90, -10.1, 18.0), Vector3(0.45, 3.8, 32.0), _mat_sandstone, true, false)
	for pz: float in [6.0, 12.0, 18.0, 24.0, 30.0]:
		_add_box(g, "CellarVaultPierW_%.0f" % pz, Vector3(8.85, -10.1, pz), Vector3(0.65, 3.8, 0.85), _mat_sandstone, true, false)
		_add_box(g, "CellarVaultPierE_%.0f" % pz, Vector3(11.15, -10.1, pz), Vector3(0.65, 3.8, 0.85), _mat_sandstone, true, false)
		_add_box(g, "CellarVaultCrossLintel_%.0f" % pz, Vector3(10.0, -8.55, pz), Vector3(2.8, 0.65, 0.72), _mat_sandstone, true, false)
		_build_wall_gas_sconce(g, "CellarSconce_%.0f" % pz, Vector3(8.45, -9.6, pz))

	# --------------------------------------------------------------------------
	# 石板下地窖暗门框架 (位于 Y = -8.0m 街面下 Z = 14.0m 与 Z = 22.0m)
	# 变体 B (B_PneumaticCellarOpenP2)：气动暗门大敞，露出下地窖木梯与蒸汽释压阀！
	# --------------------------------------------------------------------------
	for hz: float in [14.0, 22.0]:
		var hatch := Node3D.new()
		hatch.name = "CellarTrapdoorHatch_Z%.0f" % hz
		hatch.position = Vector3(10.0, -8.0, hz)
		g.add_child(hatch)

		# 暗门砂岩框沿 (2.2 × 2.4m)
		_add_box(hatch, "FrameW", Vector3(-1.05, 0.0, 0.0), Vector3(0.24, 0.34, 2.40), _mat_sill, true, true)
		_add_box(hatch, "FrameE", Vector3(1.05, 0.0, 0.0), Vector3(0.24, 0.34, 2.40), _mat_sill, true, true)
		_add_box(hatch, "FrameN", Vector3(0.0, 0.0, -1.10), Vector3(2.00, 0.34, 0.24), _mat_sill, true, true)
		_add_box(hatch, "FrameS", Vector3(0.0, 0.0, 1.10), Vector3(2.00, 0.34, 0.24), _mat_sill, true, true)

		# 暗门盖板铰链：变体 B 气动推开 78°；变体 A/C 平闭可走
		var leaf_pivot := Node3D.new()
		leaf_pivot.name = "HatchLeafPivot"
		leaf_pivot.position = Vector3(-0.92, 0.14, 0.0)
		if is_pneumatic_open_b:
			leaf_pivot.rotation.z = 1.36
		hatch.add_child(leaf_pivot)
		_add_box(leaf_pivot, "HatchDoorLeaf",
			Vector3(0.92, 0.0, 0.0), Vector3(1.84, 0.14, 1.96), _mat_oak_floor, true, not is_pneumatic_open_b)
		_add_cylinder(leaf_pivot, "PneumaticBrassLock",
			Vector3(1.65, 0.12, 0.0), 0.14, 0.12, _mat_brass, Vector3.ZERO, false)

		if is_pneumatic_open_b:
			# 通往 Y=-12.0m 地窖的木构阶梯 (平滑 walkable)
			_build_timber_stair_flight(g, "CellarAccessStair_Z%.0f" % hz,
				Vector3(10.0, -8.0, hz + 0.9), Vector3(10.0, -12.0, hz - 4.4), 1.15)

	# --------------------------------------------------------------------------
	# 沿排屋立面垂直贯穿的铸铁排水立管与赭色蒸汽管 (Y = -12.0 .. +3.2m)
	# --------------------------------------------------------------------------
	for dz: float in [6.0, 14.0, 22.0, 30.0]:
		for is_west: bool in [true, false]:
			var px: float = 8.12 if is_west else 11.88
			var tag: String = "W" if is_west else "E"
			# 垂直铸铁排水立管 (全高 15.2m)
			_add_cylinder(g, "CastIronDownspout_%s_%.0f" % [tag, dz],
				Vector3(px, -4.4, dz), 0.11, 15.2, _mat_timber, Vector3.ZERO, false)
			# 并行赭色蒸汽立管与黄铜抱箍
			_add_cylinder(g, "OchreSteamRiser_%s_%.0f" % [tag, dz],
				Vector3(px, -4.4, dz + 0.32), 0.075, 15.2, _mat_steam_pipe, Vector3.ZERO, false)
			for cy: float in [-10.0, -6.0, -2.0, 1.2]:
				_add_cylinder(g, "PipeBracket_%s_%.0f_%.0f" % [tag, dz, cy],
					Vector3(px, cy, dz), 0.15, 0.10, _mat_brass, Vector3.ZERO, false)


# ==============================================================================
# 4. 拱券下方检修猫道 (Y = +1.6m 贴筒拱下弦) 与变体 C 淹没商铺木渡桥
# ==============================================================================
func _build_vault_soffit_catwalk_and_variants(parent: Node3D) -> void:
	var g := Node3D.new()
	g.name = "VaultSoffitCatwalkAndVariants"
	parent.add_child(g)

	# Y = +1.60m 拱券下方检修猫道 (X = 10.0, Z in [1.6..34.4], 宽 1.20m，上方至 +3.85m 净空 2.25m >= 2.15m)
	_add_walkable_deck(g, "VaultSoffitInspectionCatwalk",
		Vector3(10.0, 1.60, 18.0), Vector3(1.20, 0.18, 32.8), _mat_oak_floor, _mat_sill)
	_add_timber_railing(g, "VaultCatwalkRailW", Vector3(9.44, 1.69, 1.8), Vector3(9.44, 1.69, 34.2), 0.96)
	_add_timber_railing(g, "VaultCatwalkRailE", Vector3(10.56, 1.69, 1.8), Vector3(10.56, 1.69, 34.2), 0.96)

	# 贴筒拱下弦的砖石/焦油木吊拱肋与吊杆 (每 4.0m 一道)
	for rz: float in [4.0, 8.0, 12.0, 16.0, 20.0, 24.0, 28.0, 32.0]:
		_add_strut(g, "VaultRibL_%.0f" % rz, Vector3(7.6, 2.2, rz), Vector3(10.0, 3.85, rz), 0.24, _mat_sandstone)
		_add_strut(g, "VaultRibR_%.0f" % rz, Vector3(12.4, 2.2, rz), Vector3(10.0, 3.85, rz), 0.24, _mat_sandstone)
		_add_strut(g, "CatwalkHangerW_%.0f" % rz, Vector3(9.42, 1.68, rz), Vector3(9.42, 3.45, rz), 0.06, _mat_timber)
		_add_strut(g, "CatwalkHangerE_%.0f" % rz, Vector3(10.58, 1.68, rz), Vector3(10.58, 3.45, rz), 0.06, _mat_timber)

	# 连接 Y=-0.80m 三层跨巷橡木梁至 Y=+1.60m 拱下猫道的短斜梯 (Z = 10..15m 与 Z = 26..21m)
	_build_timber_stair_flight(g, "StairToVaultCatwalkN",
		Vector3(10.0, -0.80, 10.2), Vector3(10.0, 1.60, 15.0), 1.05)
	_build_timber_stair_flight(g, "StairToVaultCatwalkS",
		Vector3(10.0, -0.80, 25.8), Vector3(10.0, 1.60, 21.0), 1.05)

	# 变体 C (C_FloodedShopBridgeW3)：旧街下层积水淹没商铺门面，铺设应急木板跨店渡桥 (Y = -5.55m)
	if variant_mode == 2:
		_add_box(g, "FloodedCloseWaterPlane",
			Vector3(10.0, -5.85, 18.0), Vector3(4.20, 0.10, 33.0), _mat_water, false, false, false)
		_add_walkable_deck(g, "EmergencyShopBridgeWalkway",
			Vector3(10.0, -5.55, 18.0), Vector3(1.30, 0.16, 30.0), _mat_oak_floor, _mat_timber)
		for fz: float in [8.0, 16.0, 24.0, 32.0]:
			_add_cylinder(g, "BridgeFloatBarrelL_%.0f" % fz,
				Vector3(9.25, -5.80, fz), 0.24, 0.75, _mat_timber, Vector3(PI * 0.5, 0.0, 0.0), false)
			_add_cylinder(g, "BridgeFloatBarrelR_%.0f" % fz,
				Vector3(10.75, -5.80, fz), 0.24, 0.75, _mat_timber, Vector3(PI * 0.5, 0.0, 0.0), false)


# ==============================================================================
# 通用构建辅助方法 (严格类型、可走面入 &"walkable" 组)
# ==============================================================================
func _add_visual_thin_col_wide(
	parent: Node3D,
	node_name: String,
	center: Vector3,
	visual_size: Vector3,
	col_size: Vector3,
	mat: Material,
	is_walkable: bool,
	col_offset: Vector3 = Vector3.ZERO
) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = visual_size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = center
	parent.add_child(mi)

	var body := StaticBody3D.new()
	body.name = node_name + "_Col"
	body.position = center + col_offset
	if is_walkable:
		body.add_to_group(&"walkable")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = col_size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


func _build_timber_stair_flight(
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
	_add_strut(g, "StringerL", p_start + side_vec, p_end + side_vec, 0.10, _mat_timber)
	_add_strut(g, "StringerR", p_start - side_vec, p_end - side_vec, 0.10, _mat_timber)
	_add_strut(g, "HandrailL",
		p_start + side_vec + Vector3(0.0, 0.95, 0.0),
		p_end + side_vec + Vector3(0.0, 0.95, 0.0), 0.045, _mat_sill)
	_add_strut(g, "HandrailR",
		p_start - side_vec + Vector3(0.0, 0.95, 0.0),
		p_end - side_vec + Vector3(0.0, 0.95, 0.0), 0.045, _mat_sill)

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
		tread.material_override = _mat_oak_floor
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


func _build_wall_gas_sconce(parent: Node3D, sconce_name: String, pos: Vector3) -> void:
	var g := Node3D.new()
	g.name = sconce_name
	g.position = pos
	parent.add_child(g)

	_add_cylinder(g, "BrassBracket", Vector3(0.0, -0.10, 0.0), 0.05, 0.22, _mat_brass, Vector3.ZERO, false)
	var glow := MeshInstance3D.new()
	glow.name = "GasGlobe"
	var sm := SphereMesh.new()
	sm.radius = 0.13
	sm.height = 0.26
	glow.mesh = sm
	glow.material_override = _mat_sconce
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = Vector3(0.0, 0.08, 0.0)
	g.add_child(glow)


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
			Vector3(center.x, center.y + size.y * 0.5 + 0.012, center.z - size.z * 0.5 + 0.05),
			Vector3(size.x, 0.024, 0.10), edge_mat, false, false)
		_add_box(parent, deck_name + "_EdgeS",
			Vector3(center.x, center.y + size.y * 0.5 + 0.012, center.z + size.z * 0.5 - 0.05),
			Vector3(size.x, 0.024, 0.10), edge_mat, false, false)
	else:
		_add_box(parent, deck_name + "_EdgeW",
			Vector3(center.x - size.x * 0.5 + 0.05, center.y + size.y * 0.5 + 0.012, center.z),
			Vector3(0.10, 0.024, size.z), edge_mat, false, false)
		_add_box(parent, deck_name + "_EdgeE",
			Vector3(center.x + size.x * 0.5 - 0.05, center.y + size.y * 0.5 + 0.012, center.z),
			Vector3(0.10, 0.024, size.z), edge_mat, false, false)


func _add_timber_railing(parent: Node3D, rail_name: String, p0: Vector3, p1: Vector3, height: float) -> void:
	var diff: Vector3 = p1 - p0
	var length: float = diff.length()
	if length < 0.05:
		return
	var g := Node3D.new()
	g.name = rail_name
	parent.add_child(g)

	_add_strut(g, "TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.05, _mat_timber)
	_add_strut(g, "MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.035, _mat_timber)

	var posts: int = maxi(2, int(ceil(length / 1.6)) + 1)
	for i: int in range(posts):
		var t: float = float(i) / float(posts - 1)
		var pos: Vector3 = p0.lerp(p1, t)
		_add_box(g, "Post_%d" % i,
			pos + Vector3(0.0, height * 0.5, 0.0), Vector3(0.06, height, 0.06), _mat_timber, false, false)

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
	mesh.radial_segments = 16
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
