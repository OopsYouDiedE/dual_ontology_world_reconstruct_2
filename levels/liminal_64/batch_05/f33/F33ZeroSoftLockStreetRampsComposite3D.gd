@tool
class_name F33ZeroSoftLockStreetRampsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F33 · 玛丽金街被埋地下旧街（S07-02，20×36×16m）SA-05 全段 <=28° 陡街斜坡与东西石屋室内折返坡复合体：
## 1. 被埋主旧街 21° 平滑石阶斜坡（21.04°）：从南低端 Y=-10.0m 连贯升至北高端 Y=-6.0m，并经 21.04° 下行坡接通地窖 Y=-12.0m；
## 2. 东西两侧打通的石屋内部 25° 螺旋石梯折坡（24.94°/24.78°）：串联地窖→底层商铺→二层窗廊→三层残楼板→E2(+3m)拱下检修猫道与通风井出口；
## 3. 垮塌楼板下方全实心保底地面与跨巷短接坡 + 赭石蒸汽管/白瓷门牌/煤气壁灯；
## 4. 三变体（A_CanonicalBuriedClose / B_PneumaticCellarOpenP2 / C_FloodedShopBridgeW3），全量 F33Mats，精确碰撞（walkable 组）。

const F33Mats = preload("res://levels/liminal_64/batch_05/f33/F33Materials.gd")

@export_enum("A_CanonicalBuriedClose", "B_PneumaticCellarOpenP2", "C_FloodedShopBridgeW3")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 20.0
const AREA_L := 36.0
const Y_CELLAR := -12.0
const Y_STREET_S := -10.0
const Y_SHOP := -8.0
const Y_STREET_N := -6.0
const Y_2F := -4.0
const Y_3F := 0.0
const Y_E2 := 3.0


func shape_key() -> Array:
	return [variant_mode]


func plan_kind() -> String:
	return "assembly"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(AREA_W, 0.0),
		Vector2(AREA_W, AREA_L),
		Vector2(0.0, AREA_L),
	])


func rebuild() -> void:
	_clear_generated_children()
	var root := Node3D.new()
	root.name = "F33ZeroSoftLockStreetRampsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_buried_main_street_21deg_and_cellar(root)
	_build_tenement_solid_safety_floors_and_25deg_stairs(root)
	_build_cross_close_bridges_e2_catwalk_and_steam_pipe(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F33Mats，可走面入 walkable 组）
# =============================================================================

func _add_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	walkable: bool = false,
	cast_shadow: bool = true,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)

	if walkable:
		var body := StaticBody3D.new()
		body.name = node_name + "_Col"
		body.position = pos
		if rot_deg != Vector3.ZERO:
			body.rotation_degrees = rot_deg
		body.add_to_group("walkable")
		body.set_meta(GENERATED_META, true)
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.add_child(shape)
		parent.add_child(body)
	return mi


func _add_cyl(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 10
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	if rot_deg != Vector3.ZERO:
		mi.rotation_degrees = rot_deg
	if not cast_shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)
	return mi


func _add_segment_cyl(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	radius: float,
	mat: Material
) -> void:
	var delta := p1 - p0
	var length := delta.length()
	if length < 0.05:
		return
	var mid := (p0 + p1) * 0.5
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 8
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = mid
	var up := delta.normalized()
	var basis := Basis.IDENTITY
	if absf(up.dot(Vector3.UP)) > 0.999:
		basis = Basis.IDENTITY if up.y > 0.0 else Basis(Vector3.RIGHT, PI)
	else:
		var axis := Vector3.UP.cross(up).normalized()
		var angle := acos(clampf(Vector3.UP.dot(up), -1.0, 1.0))
		basis = Basis(axis, angle)
	mi.basis = basis
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)


func _add_timber_railing(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	height: float = 1.00
) -> void:
	var brace := F33Mats.tar_black_timber_brace()
	var sill := F33Mats.pale_sandstone_windowsill()
	var seg_len := (p1 - p0).length()
	if seg_len < 0.15:
		return
	var posts := maxi(2, int(ceil(seg_len / 1.85)) + 1)
	for i: int in range(posts):
		var t := float(i) / float(posts - 1)
		var pt := p0.lerp(p1, t)
		_add_box(parent, "%s_Post_%d" % [node_name, i], pt + Vector3(0.0, height * 0.5, 0.0), Vector3(0.07, height, 0.07), brace, false)
	_add_segment_cyl(parent, node_name + "_TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.032, sill)
	_add_segment_cyl(parent, node_name + "_MidRail", p0 + Vector3(0.0, height * 0.50, 0.0), p1 + Vector3(0.0, height * 0.50, 0.0), 0.022, brace)


func _add_deck(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	deck_mat: Material,
	beam_depth: float = 0.34
) -> void:
	var brace := F33Mats.tar_black_timber_brace()
	var sill := F33Mats.pale_sandstone_windowsill()
	var thick := 0.24

	_add_box(parent, node_name + "_Deck", Vector3(center_top.x, center_top.y - thick * 0.5, center_top.z), Vector3(size_xz.x, thick, size_xz.y), deck_mat, true)
	_add_box(parent, node_name + "_PaleSillEdge", Vector3(center_top.x, center_top.y - 0.013, center_top.z), Vector3(size_xz.x + 0.04, 0.026, size_xz.y + 0.04), sill, false)
	if beam_depth > 0.05:
		var by := center_top.y - thick - beam_depth * 0.5
		if size_xz.x >= size_xz.y:
			for sz: float in [-1.0, 1.0]:
				_add_box(parent, "%s_Beam_%s" % [node_name, "S" if sz > 0.0 else "N"], Vector3(center_top.x, by, center_top.z + sz * maxf(0.14, size_xz.y * 0.5 - 0.16)), Vector3(size_xz.x, beam_depth, 0.18), brace, false)
		else:
			for sx: float in [-1.0, 1.0]:
				_add_box(parent, "%s_Beam_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(center_top.x + sx * maxf(0.14, size_xz.x * 0.5 - 0.16), by, center_top.z), Vector3(0.18, beam_depth, size_xz.y), brace, false)


func _add_ramp_z(
	parent: Node3D,
	node_name: String,
	x_center: float,
	width_x: float,
	z_start: float,
	y_start: float,
	z_end: float,
	y_end: float,
	deck_mat: Material,
	rail_west: bool = true,
	rail_east: bool = true,
	solid_wall_under: bool = true
) -> void:
	var wall := F33Mats.damp_dark_sandstone_wall()
	var sill := F33Mats.pale_sandstone_windowsill()
	var brace := F33Mats.tar_black_timber_brace()

	var dz := z_end - z_start
	var dy := y_end - y_start
	var run := absf(dz)
	var slope_len := sqrt(run * run + dy * dy)
	var pitch_rad := -atan2(dy, dz)
	var pitch_deg := rad_to_deg(pitch_rad)
	var mid := Vector3(x_center, (y_start + y_end) * 0.5, (z_start + z_end) * 0.5)
	var thick := 0.26
	var normal_down := Vector3(0.0, -cos(pitch_rad), -sin(pitch_rad))

	_add_box(parent, node_name + "_Slab", mid + normal_down * (thick * 0.5), Vector3(width_x, thick, slope_len), deck_mat, true, true, Vector3(pitch_deg, 0.0, 0.0))
	for sx: float in [-1.0, 1.0]:
		_add_box(parent, "%s_PaleEdge_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(x_center + sx * (width_x * 0.5 - 0.05), mid.y, mid.z) - normal_down * 0.013, Vector3(0.10, 0.026, slope_len), sill, false, true, Vector3(pitch_deg, 0.0, 0.0))

	# 视觉石阶横条（碰撞保持平滑 Clip）
	var step_count := int(floor(slope_len / 0.62))
	for i: int in range(1, step_count):
		var t := float(i) / float(step_count)
		var rp := Vector3(x_center, lerpf(y_start, y_end, t), lerpf(z_start, z_end, t))
		_add_box(parent, "%s_Step_%d" % [node_name, i], rp + Vector3(0.0, 0.009, 0.0), Vector3(width_x - 0.18, 0.018, 0.07), sill if (i % 4 == 0) else wall, false)

	var base_y := minf(y_start, y_end)
	if solid_wall_under:
		var segs := 5
		var seg_dz := run / float(segs)
		for i: int in range(segs):
			var t_mid := (float(i) + 0.5) / float(segs)
			var top_y := lerpf(y_start, y_end, t_mid) - 0.26
			var h := maxf(0.35, top_y - base_y)
			_add_box(parent, "%s_WallUnder_%d" % [node_name, i], Vector3(x_center, base_y + h * 0.5, lerpf(z_start, z_end, t_mid)), Vector3(width_x - 0.06, h, seg_dz + 0.06), wall, false)
	else:
		for f_t: float in [0.33, 0.67]:
			var pz := lerpf(z_start, z_end, f_t)
			var py := lerpf(y_start, y_end, f_t) - 0.36
			var h := maxf(0.4, py - base_y)
			_add_box(parent, "%s_BracePost_%d" % [node_name, int(f_t * 100.0)], Vector3(x_center, base_y + h * 0.5, pz), Vector3(width_x - 0.24, h, 0.22), brace, false)

	if rail_west:
		_add_timber_railing(parent, node_name + "_RailW", Vector3(x_center - width_x * 0.5 + 0.06, y_start, z_start), Vector3(x_center - width_x * 0.5 + 0.06, y_end, z_end))
	if rail_east:
		_add_timber_railing(parent, node_name + "_RailE", Vector3(x_center + width_x * 0.5 - 0.06, y_start, z_start), Vector3(x_center + width_x * 0.5 - 0.06, y_end, z_end))


func _add_close_sconce_and_plaque(parent: Node3D, node_name: String, pos: Vector3, facing_x: float = 1.0) -> void:
	var brass := F33Mats.brass_wall_lamp_valve()
	var porcelain := F33Mats.white_porcelain_house_number()
	var sconce := F33Mats.warm_gas_sconce_glass()
	_add_box(parent, node_name + "_Valve", pos + Vector3(facing_x * 0.08, 1.50, -0.35), Vector3(0.14, 0.14, 0.14), brass, false)
	_add_box(parent, node_name + "_NumberPlaque", pos + Vector3(facing_x * 0.04, 1.55, 0.35), Vector3(0.04, 0.26, 0.36), porcelain, false)
	_add_box(parent, node_name + "_LampGlass", pos + Vector3(facing_x * 0.20, 2.05, 0.0), Vector3(0.20, 0.28, 0.20), sconce, false, false)


# =============================================================================
# 1. 被埋主旧街 21° 平滑石阶斜坡（Y=-10m → -6m）与地窖连通坡（Y=-12m）
# =============================================================================

func _build_buried_main_street_21deg_and_cellar(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "BuriedMainStreet21DegAndCellar"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var cobble := F33Mats.worn_granite_steep_cobble()
	var wall := F33Mats.damp_dark_sandstone_wall()

	# 1) 地窖底坪（Y=-12.0m，Z in [29.0..35.8]，X in [1.2..18.8]，walkable）
	_add_box(grp, "CellarFloor_Ym12", Vector3(10.0, Y_CELLAR - 0.20, 32.4), Vector3(17.6, 0.40, 6.8), cobble, true)

	# 2) 南低端旧街平坪（Y=-10.0m，Z in [24.4..29.6]，X in [6.8..13.2]）
	_add_deck(grp, "SouthClosePlaza_Ym10", Vector3(10.0, Y_STREET_S, 27.0), Vector2(6.4, 5.2), cobble, 0.0)
	_add_box(grp, "SouthCloseUnder_Ym10", Vector3(10.0, -11.12, 27.0), Vector3(6.3, 1.76, 5.1), wall, false)

	# 3) 南端主街 → 地窖 21.04° 下行石坡（dy=2.0m, run=5.2m，Z: 28.0(-10m) -> 33.2(-12m)）
	_add_ramp_z(grp, "CellarEntryRamp_21Deg", 10.0, 2.8, 28.0, Y_STREET_S, 33.2, Y_CELLAR, cobble, true, true, true)

	# 4) 主旧街 21.04° 平滑石阶斜坡（dy=4.0m, run=10.4m，Z: 24.4(-10m) -> 14.0(-6m)，宽 6.4m）
	_add_ramp_z(grp, "MainBuriedStreet_21Deg", 10.0, 6.4, 24.4, Y_STREET_S, 14.0, Y_STREET_N, cobble, false, false, true)

	# 5) 北高端旧街平坪（Y=-6.0m，Z in [1.0..14.0]，X in [6.8..13.2]）
	_add_deck(grp, "NorthClosePlaza_Ym6", Vector3(10.0, Y_STREET_N, 7.5), Vector2(6.4, 13.0), cobble, 0.0)
	_add_box(grp, "NorthCloseUnder_Ym6", Vector3(10.0, -9.12, 7.5), Vector3(6.3, 5.76, 12.9), wall, false)

	# 街巷两侧白瓷门牌与 2300K 煤气壁灯
	for pz: float in [8.0, 18.0, 27.0]:
		var py := Y_STREET_N if pz < 14.0 else (Y_STREET_S if pz > 24.4 else lerpf(Y_STREET_S, Y_STREET_N, (24.4 - pz) / 10.4))
		_add_close_sconce_and_plaque(grp, "StreetWallW_%d" % int(pz), Vector3(6.85, py, pz), 1.0)
		_add_close_sconce_and_plaque(grp, "StreetWallE_%d" % int(pz), Vector3(13.15, py, pz), -1.0)


# =============================================================================
# 2. 垮塌楼板下方全实心保底地面 + 东西石屋内部 25° 螺旋石梯折坡
# =============================================================================

func _build_tenement_solid_safety_floors_and_25deg_stairs(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "TenementSafetyFloorsAnd25DegStairs"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var cobble := F33Mats.worn_granite_steep_cobble()
	var oak := F33Mats.aged_oak_tenement_floor()
	var wall := F33Mats.damp_dark_sandstone_wall()
	var sill := F33Mats.pale_sandstone_windowsill()

	# 东西两侧排屋对称构筑：西屋 X∈[1.2..6.6]（外跑 x=2.2，内跑 x=4.6）；东屋 X∈[13.4..18.8]（外跑 x=17.8，内跑 x=15.4）
	for side: float in [-1.0, 1.0]:
		var stag := "West" if side < 0.0 else "East"
		var x_outer: float = 2.2 if side < 0.0 else 17.8
		var x_inner: float = 4.6 if side < 0.0 else 15.4
		var x_mid: float = 3.9 if side < 0.0 else 16.1
		var close_edge_x: float = 6.65 if side < 0.0 else 13.35

		# A. 垮塌楼板下方全实心保底地面（Y=-8.0m 底层商铺实心石坪，Z in [4.0..28.0]，walkable，任何楼板跌落均安全着陆）
		_add_deck(grp, "ShopSafetyFloor_%s_Ym8" % stag, Vector3(x_mid, Y_SHOP, 16.0), Vector2(5.4, 24.0), cobble, 0.0)
		_add_box(grp, "ShopSafetySubbase_%s" % stag, Vector3(x_mid, -10.12, 16.0), Vector3(5.3, 3.76, 23.8), wall, false)

		# 底层商铺与主旧街（Z=19.2 处 Y=-8.0m）平接入口，以及地窖 Y=-12m → 商铺 Y=-8m 的 24.94° 折坡（run=8.6m）
		_add_ramp_z(grp, "TenementStair_%s_CellarToShop" % stag, x_outer, 1.55, 31.6, Y_CELLAR, 23.0, Y_SHOP, cobble, false, true, true)

		# B. 25° 室内折返石梯第 1 跑：底层商铺 Y=-8.0m -> 二层窗廊 Y=-4.0m（run=8.6m => 24.94° <= 25°）
		_add_ramp_z(grp, "TenementStair_%s_ShopTo2F" % stag, x_outer, 1.55, 10.0, Y_SHOP, 18.6, Y_2F, oak, false, true, true)
		# 二层窗廊平台（Y=-4.0m，Z in [18.6..25.6]，带磨白砂岩俯瞰旧街窗台）
		_add_deck(grp, "WindowGallery2F_%s" % stag, Vector3(x_mid, Y_2F, 22.1), Vector2(5.4, 7.0), oak, 0.34)
		_add_box(grp, "WindowSill2F_%s" % stag, Vector3(close_edge_x, Y_2F + 0.85, 22.1), Vector3(0.32, 0.16, 6.2), sill, false)

		# C. 25° 室内折返石梯第 2 跑：二层窗廊 Y=-4.0m -> 三层残楼板 Y=0.0m（run=8.6m => 24.94°）
		_add_ramp_z(grp, "TenementStair_%s_2FTo3F" % stag, x_inner, 1.55, 18.6, Y_2F, 10.0, Y_3F, oak, true, true, false)
		# 三层残楼板平台（Y=0.0m，Z in [6.0..10.2] 与 Z in [11.5..14.5] 留局部垮塌缺口但下方有实心保底地面）
		_add_deck(grp, "RuinedFloor3F_%s_North" % stag, Vector3(x_mid, Y_3F, 8.2), Vector2(5.4, 4.4), oak, 0.34)
		_add_deck(grp, "RuinedFloor3F_%s_BridgePad" % stag, Vector3(x_inner, Y_3F, 12.2), Vector2(2.6, 3.6), oak, 0.34)

		# D. 25° 室内折返石梯第 3 跑：三层残楼板 Y=0.0m -> E2(+3.0m) 拱下检修猫道与通风井出口（dy=3.0m, run=6.5m => 24.78°）
		_add_ramp_z(grp, "TenementStair_%s_3FToE2" % stag, x_outer, 1.50, 10.0, Y_3F, 16.5, Y_E2, oak, false, true, false)
		# E2(+3.0m) 拱下检修猫道（沿 Z in [2.5..18.5] 通向北端通风井出口）
		_add_deck(grp, "UnderVaultCatwalkE2_%s" % stag, Vector3(x_mid, Y_E2, 10.5), Vector2(4.4, 16.0), oak, 0.34)
		_add_timber_railing(grp, "UnderVaultCatwalkE2_%s_Rail" % stag, Vector3(close_edge_x - side * 0.55, Y_E2, 3.0), Vector3(close_edge_x - side * 0.55, Y_E2, 18.2))

		# 排屋四角承重砂岩墙柱（Y=-12m 直达 Y=+3m）
		for pz: float in [4.5, 16.0, 27.5]:
			_add_box(grp, "TenementPier_%s_%d" % [stag, int(pz)], Vector3(x_outer - side * 1.15, -4.5, pz), Vector3(0.55, 15.2, 0.65), wall, false)


# =============================================================================
# 3. 跨巷短接坡/桥、E2 拱顶通风井出口与明敷赭石色包箍蒸汽管（直指 F37）
# =============================================================================

func _build_cross_close_bridges_e2_catwalk_and_steam_pipe(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "CrossCloseBridgesAndOchreSteamPipe"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var oak := F33Mats.aged_oak_tenement_floor()
	var brace := F33Mats.tar_black_timber_brace()
	var pipe := F33Mats.ochre_steam_pipe()
	var brass := F33Mats.brass_wall_lamp_valve()

	# 1) 二层窗廊跨巷短接木桥（Z = 21.5m, Y = -4.0m，连接东西二层窗廊）
	_add_deck(grp, "CrossCloseBridge_2F", Vector3(10.0, Y_2F, 21.5), Vector2(7.0, 1.85), oak, 0.36)
	_add_timber_railing(grp, "CrossCloseBridge_2F_RailN", Vector3(6.6, Y_2F, 20.64), Vector3(13.4, Y_2F, 20.64))
	_add_timber_railing(grp, "CrossCloseBridge_2F_RailS", Vector3(6.6, Y_2F, 22.36), Vector3(13.4, Y_2F, 22.36))
	# 桥下焦油黑木斜撑（锚固东西砂岩墙）
	for sx: float in [-1.0, 1.0]:
		_add_box(grp, "CrossBridge2F_Strut_%s" % ("E" if sx > 0.0 else "W"), Vector3(10.0 + sx * 2.1, Y_2F - 1.2, 21.5), Vector3(2.4, 0.22, 0.24), brace, false, true, Vector3(0.0, 0.0, -sx * 36.0))

	# 2) 三层残楼板跨巷短接桥（Z = 12.2m, Y = 0.0m，连接东西三层残楼板）
	_add_deck(grp, "CrossCloseBridge_3F", Vector3(10.0, Y_3F, 12.2), Vector2(7.0, 1.75), oak, 0.36)
	_add_timber_railing(grp, "CrossCloseBridge_3F_RailN", Vector3(6.6, Y_3F, 11.40), Vector3(13.4, Y_3F, 11.40))
	_add_timber_railing(grp, "CrossCloseBridge_3F_RailS", Vector3(6.6, Y_3F, 13.00), Vector3(13.4, Y_3F, 13.00))

	# 3) E2(+3.0m) 拱下跨巷检修猫道与北端通风井出口平台（Z = 4.0m 与 Z = 17.5m）
	_add_deck(grp, "VaultCatwalkCross_E2_South", Vector3(10.0, Y_E2, 17.5), Vector2(7.6, 1.65), oak, 0.32)
	_add_timber_railing(grp, "VaultCatwalkCross_RailS", Vector3(6.4, Y_E2, 18.26), Vector3(13.6, Y_E2, 18.26))
	_add_deck(grp, "VentShaftExitPlatform_E2_North", Vector3(10.0, Y_E2, 3.8), Vector2(12.4, 2.6), oak, 0.36)
	_add_timber_railing(grp, "VentShaftExit_RailS", Vector3(4.2, Y_E2, 5.02), Vector3(15.8, Y_E2, 5.02))

	# 4) 拱顶明敷赭石色包箍蒸汽管（直指 F37，沿中轴 X=10.0, Y=+3.65m 贯穿全长）
	_add_cyl(grp, "OchreSteamPipe_Main", Vector3(10.0, 3.65, 18.0), 0.28, 34.0, pipe, Vector3(90.0, 0.0, 0.0))
	for bi: int in range(8):
		var bz := 4.0 + float(bi) * 4.0
		_add_cyl(grp, "SteamPipeBrassBand_%d" % bi, Vector3(10.0, 3.65, bz), 0.32, 0.14, brass, Vector3(90.0, 0.0, 0.0))


# =============================================================================
# 4. 三变体专属构筑（B_PneumaticCellarOpenP2 / C_FloodedShopBridgeW3）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	if variant_mode == 0:
		return

	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var pipe := F33Mats.ochre_steam_pipe()
	var brass := F33Mats.brass_wall_lamp_valve()
	var oak := F33Mats.aged_oak_tenement_floor()

	if variant_mode == 1:
		# B_PneumaticCellarOpenP2：开启气动地窖 P2——地窖赭石气压总管、黄铜泄压阀站与加宽应急检修坡
		_add_cyl(grp, "PneumaticCellar_Pipe", Vector3(10.0, Y_CELLAR + 1.85, 32.8), 0.24, 15.0, pipe, Vector3(0.0, 0.0, 90.0))
		_add_cyl(grp, "PneumaticCellar_ValveW", Vector3(4.8, Y_CELLAR + 1.2, 32.8), 0.28, 0.07, brass)
		_add_cyl(grp, "PneumaticCellar_ValveE", Vector3(15.2, Y_CELLAR + 1.2, 32.8), 0.28, 0.07, brass)
		_add_close_sconce_and_plaque(grp, "PneumaticCellar_Lamp", Vector3(10.0, Y_CELLAR, 35.4), 1.0)

	elif variant_mode == 2:
		# C_FloodedShopBridgeW3：地下渗水倒灌南低街与地窖（Y=-9.4m，cast_shadow=false）+ 干式架空木跳板桥（Y=-9.1m）
		var water := F33Mats.dark_seepage_water()
		_add_box(grp, "FloodedCloseWater_W3", Vector3(10.0, -9.4, 29.8), Vector3(18.0, 0.08, 12.0), water, false, false)
		# 南低街干式架空橡木步桥（walkable，避开积水直连 21° 主旧街坡底）
		_add_deck(grp, "FloodedShopBridge_SouthClose", Vector3(10.0, -9.10, 29.5), Vector2(2.2, 10.6), oak, 0.30)
		_add_timber_railing(grp, "FloodedShopBridge_RailW", Vector3(8.96, -9.10, 24.5), Vector3(8.96, -9.10, 34.5))
		_add_timber_railing(grp, "FloodedShopBridge_RailE", Vector3(11.04, -9.10, 24.5), Vector3(11.04, -9.10, 34.5))
