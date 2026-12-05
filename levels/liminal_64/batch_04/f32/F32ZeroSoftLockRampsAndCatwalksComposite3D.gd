@tool
class_name F32ZeroSoftLockRampsAndCatwalksComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F32 · 克利希溢流堰与分水闸巨厅（S05-06，28×40×16m，Batch 04 收官）SA-05 防软锁全高折返坡道与急流上岸槽复合体：
## 1. 跌水潭 18° 防滑上岸斜坡（17.88°）：4 条对称斜坡由 E-1(-4m) 缓水沉砂浅滩直上 E0(0m) 东西两岸干道；
## 2. 东西两岸 15° 缓坡（14.93°）与四角 24° 折返石坡（23.96°）：完整串联 E-1(-4m)→E0→E1→E2(+8m)；
## 3. 分水墩内嵌 24° 巡检铁梯坡与南北岸 E0/E1/E2 永久封闭框（任意闸门启闭零软锁）；
## 4. 三变体（A_CanonicalClichyWeir / B_MasterDispatchP3Active / C_EmergencyDrainW0Bypass），全量 F32Mats，精确碰撞（walkable 组）。

const F32Mats = preload("res://levels/liminal_64/batch_04/f32/F32Materials.gd")

@export_enum("A_CanonicalClichyWeir", "B_MasterDispatchP3Active", "C_EmergencyDrainW0Bypass")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 28.0
const AREA_L := 40.0
const E_BED := -8.0
const E_M1 := -4.0
const E0 := 0.0
const E1 := 4.0
const E2 := 8.0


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
	root.name = "F32ZeroSoftLockRampsAndCatwalksRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_stilling_basin_and_18deg_climbout_ramps(root)
	_build_banks_15deg_ramps_and_four_corner_24deg_switchbacks(root)
	_build_diversion_pier_24deg_iron_stairs(root)
	_build_north_south_permanent_closed_frames(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F32Mats，可走面入 walkable 组）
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


func _add_railing(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	height: float = 1.04
) -> void:
	var iron := F32Mats.black_cast_iron_gate()
	var brass := F32Mats.brass_handwheel()
	var seg_len := (p1 - p0).length()
	if seg_len < 0.15:
		return
	var posts := maxi(2, int(ceil(seg_len / 1.9)) + 1)
	for i: int in range(posts):
		var t := float(i) / float(posts - 1)
		var pt := p0.lerp(p1, t)
		_add_box(parent, "%s_Post_%d" % [node_name, i], pt + Vector3(0.0, height * 0.5, 0.0), Vector3(0.065, height, 0.065), iron, false)
	_add_segment_cyl(parent, node_name + "_BrassRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.032, brass)
	_add_segment_cyl(parent, node_name + "_MidBar", p0 + Vector3(0.0, height * 0.50, 0.0), p1 + Vector3(0.0, height * 0.50, 0.0), 0.022, iron)


func _add_deck(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	deck_mat: Material,
	under_depth: float = 0.44
) -> void:
	var crest := F32Mats.pale_granite_weir_crest()
	var iron := F32Mats.black_cast_iron_gate()
	var thick := 0.24

	_add_box(parent, node_name + "_Deck", Vector3(center_top.x, center_top.y - thick * 0.5, center_top.z), Vector3(size_xz.x, thick, size_xz.y), deck_mat, true)
	# 磨白花岗岩高反差堰冠/桥缘
	_add_box(parent, node_name + "_CrestEdge", Vector3(center_top.x, center_top.y - 0.014, center_top.z), Vector3(size_xz.x + 0.04, 0.028, size_xz.y + 0.04), crest, false)
	if under_depth > 0.05:
		var gy := center_top.y - thick - under_depth * 0.5
		if size_xz.x >= size_xz.y:
			for sz: float in [-1.0, 1.0]:
				_add_box(parent, "%s_Girder_%s" % [node_name, "S" if sz > 0.0 else "N"], Vector3(center_top.x, gy, center_top.z + sz * maxf(0.14, size_xz.y * 0.5 - 0.16)), Vector3(size_xz.x, under_depth, 0.18), iron, false)
		else:
			for sx: float in [-1.0, 1.0]:
				_add_box(parent, "%s_Girder_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(center_top.x + sx * maxf(0.14, size_xz.x * 0.5 - 0.16), gy, center_top.z), Vector3(0.18, under_depth, size_xz.y), iron, false)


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
	solid_stone_under: bool = true
) -> void:
	var stone := F32Mats.wet_chiseled_stone()
	var crest := F32Mats.pale_granite_weir_crest()
	var iron := F32Mats.black_cast_iron_gate()

	var dz := z_end - z_start
	var dy := y_end - y_start
	var run := absf(dz)
	var slope_len := sqrt(run * run + dy * dy)
	var pitch_rad := -atan2(dy, dz)
	var pitch_deg := rad_to_deg(pitch_rad)
	var mid := Vector3(x_center, (y_start + y_end) * 0.5, (z_start + z_end) * 0.5)
	var thick := 0.24
	var normal_down := Vector3(0.0, -cos(pitch_rad), -sin(pitch_rad))

	_add_box(parent, node_name + "_Slab", mid + normal_down * (thick * 0.5), Vector3(width_x, thick, slope_len), deck_mat, true, true, Vector3(pitch_deg, 0.0, 0.0))
	for sx: float in [-1.0, 1.0]:
		_add_box(parent, "%s_CrestEdge_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(x_center + sx * (width_x * 0.5 - 0.05), mid.y, mid.z) - normal_down * 0.014, Vector3(0.10, 0.028, slope_len), crest, false, true, Vector3(pitch_deg, 0.0, 0.0))

	# 防滑横纹（视觉增强，碰撞保持平滑 Clip）
	var rib_count := int(floor(slope_len / 0.65))
	for i: int in range(1, rib_count):
		var t := float(i) / float(rib_count)
		var rp := Vector3(x_center, lerpf(y_start, y_end, t), lerpf(z_start, z_end, t))
		_add_box(parent, "%s_Cleat_%d" % [node_name, i], rp + Vector3(0.0, 0.009, 0.0), Vector3(width_x - 0.18, 0.018, 0.06), crest if (i % 4 == 0) else iron, false)

	var base_y := minf(y_start, y_end)
	if solid_stone_under:
		var segs := 5
		var seg_dz := run / float(segs)
		for i: int in range(segs):
			var t_mid := (float(i) + 0.5) / float(segs)
			var top_y := lerpf(y_start, y_end, t_mid) - 0.24
			var h := maxf(0.35, top_y - base_y)
			_add_box(parent, "%s_StoneUnder_%d" % [node_name, i], Vector3(x_center, base_y + h * 0.5, lerpf(z_start, z_end, t_mid)), Vector3(width_x - 0.08, h, seg_dz + 0.06), stone, false)
	else:
		for f_t: float in [0.33, 0.67]:
			var pz := lerpf(z_start, z_end, f_t)
			var py := lerpf(y_start, y_end, f_t) - 0.36
			var h := maxf(0.4, py - base_y)
			_add_box(parent, "%s_IronCol_%d" % [node_name, int(f_t * 100.0)], Vector3(x_center, base_y + h * 0.5, pz), Vector3(width_x - 0.24, h, 0.22), iron, false)

	if rail_west:
		_add_railing(parent, node_name + "_RailW", Vector3(x_center - width_x * 0.5 + 0.06, y_start, z_start), Vector3(x_center - width_x * 0.5 + 0.06, y_end, z_end))
	if rail_east:
		_add_railing(parent, node_name + "_RailE", Vector3(x_center + width_x * 0.5 - 0.06, y_start, z_start), Vector3(x_center + width_x * 0.5 - 0.06, y_end, z_end))


func _add_ramp_x(
	parent: Node3D,
	node_name: String,
	z_center: float,
	width_z: float,
	x_start: float,
	y_start: float,
	x_end: float,
	y_end: float,
	deck_mat: Material,
	rail_north: bool = true,
	rail_south: bool = true
) -> void:
	var stone := F32Mats.wet_chiseled_stone()
	var crest := F32Mats.pale_granite_weir_crest()

	var dx := x_end - x_start
	var dy := y_end - y_start
	var run := absf(dx)
	var slope_len := sqrt(run * run + dy * dy)
	var roll_rad := atan2(dy, dx)
	var roll_deg := rad_to_deg(roll_rad)
	var mid := Vector3((x_start + x_end) * 0.5, (y_start + y_end) * 0.5, z_center)
	var thick := 0.24
	var normal_down := Vector3(sin(roll_rad), -cos(roll_rad), 0.0)

	_add_box(parent, node_name + "_Slab", mid + normal_down * (thick * 0.5), Vector3(slope_len, thick, width_z), deck_mat, true, true, Vector3(0.0, 0.0, roll_deg))
	for sz: float in [-1.0, 1.0]:
		_add_box(parent, "%s_CrestEdge_%s" % [node_name, "S" if sz > 0.0 else "N"], Vector3(mid.x, mid.y, z_center + sz * (width_z * 0.5 - 0.05)) - normal_down * 0.014, Vector3(slope_len, 0.028, 0.10), crest, false, true, Vector3(0.0, 0.0, roll_deg))

	var base_y := minf(y_start, y_end)
	for f_t: float in [0.33, 0.67]:
		var px := lerpf(x_start, x_end, f_t)
		var py := lerpf(y_start, y_end, f_t) - 0.34
		var h := maxf(0.4, py - base_y)
		_add_box(parent, "%s_Pier_%d" % [node_name, int(f_t * 100.0)], Vector3(px, base_y + h * 0.5, z_center), Vector3(0.36, h, width_z - 0.16), stone, false)

	if rail_north:
		_add_railing(parent, node_name + "_RailN", Vector3(x_start, y_start, z_center - width_z * 0.5 + 0.06), Vector3(x_end, y_end, z_center - width_z * 0.5 + 0.06))
	if rail_south:
		_add_railing(parent, node_name + "_RailS", Vector3(x_start, y_start, z_center + width_z * 0.5 - 0.06), Vector3(x_end, y_end, z_center + width_z * 0.5 - 0.06))


func _add_enamel_sign_and_gaslamp(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var iron := F32Mats.black_cast_iron_gate()
	var enamel := F32Mats.blue_white_enamel_sign()
	var lamp := F32Mats.warm_gas_lamp_glass()
	_add_cyl(parent, node_name + "_Post", pos + Vector3(0.0, 1.15, 0.0), 0.065, 2.3, iron)
	_add_box(parent, node_name + "_Sign", pos + Vector3(0.0, 1.55, 0.08), Vector3(0.56, 0.32, 0.05), enamel, false)
	_add_box(parent, node_name + "_Lamp", pos + Vector3(0.0, 2.44, 0.0), Vector3(0.24, 0.32, 0.24), lamp, false, false)


# =============================================================================
# 1. 跌水潭 18° 防滑上岸斜坡（E-1(-4m) 缓水沉砂浅滩 → E0(0m) 两岸干道）
# =============================================================================

func _build_stilling_basin_and_18deg_climbout_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "StillingBasinAnd18DegClimboutRamps"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var stone := F32Mats.wet_chiseled_stone()

	# E-1(-4.0m) 缓水沉砂浅滩底坪（覆盖跌水潭全底 X in [6.0..22.0], Z in [6.0..34.0]，walkable）
	_add_box(grp, "StillingBasinShoal_Em1", Vector3(14.0, E_M1 - 0.20, 20.0), Vector3(16.2, 0.40, 28.2), stone, true)

	# 4 条对称 17.88°（<= 18° <= 28°，run=12.4m, dy=4.0m）防滑上岸斜坡：由跌水潭 E-1 爬升至东西两岸 E0 干道
	_add_ramp_z(grp, "ClimboutRamp_NW_18Deg", 6.9, 1.65, 20.0, E_M1, 7.6, E0, stone, false, true, true)
	_add_ramp_z(grp, "ClimboutRamp_SW_18Deg", 6.9, 1.65, 20.0, E_M1, 32.4, E0, stone, false, true, true)
	_add_ramp_z(grp, "ClimboutRamp_NE_18Deg", 21.1, 1.65, 20.0, E_M1, 7.6, E0, stone, true, false, true)
	_add_ramp_z(grp, "ClimboutRamp_SE_18Deg", 21.1, 1.65, 20.0, E_M1, 32.4, E0, stone, true, false, true)


# =============================================================================
# 2. 东西两岸 15° 缓坡与四角 24° 折返石坡（串联 E-1 → E0 → E1 → E2）
# =============================================================================

func _build_banks_15deg_ramps_and_four_corner_24deg_switchbacks(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "Banks15DegAndFourCorner24DegRamps"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var stone := F32Mats.wet_chiseled_stone()
	var brick := F32Mats.glazed_brick_vault_wall()

	# 1) 东西两岸 E0(0m) 干道与 E1(+4m) / E2(+8m) 上层釉面砖观景巡廊
	for side: float in [-1.0, 1.0]:
		var stag := "West" if side < 0.0 else "East"
		var x_e0: float = 4.6 if side < 0.0 else 23.4
		var x_hi: float = 2.4 if side < 0.0 else 25.6
		var inner_e0: float = 5.92 if side < 0.0 else 22.08

		_add_deck(grp, "BankRoad_%s_E0" % stag, Vector3(x_e0, E0, 20.0), Vector2(2.8, 32.0), stone, 0.0)
		_add_box(grp, "BankRetainWall_%s" % stag, Vector3(x_e0, -4.12, 20.0), Vector3(2.7, 7.76, 31.8), stone, false)
		# 两岸 15° 缓坡（run = 15.0m, dy = 4.0m => 14.93° <= 15°）：E0(0m) -> E1(+4m)
		var z_lo: float = 12.5 if side < 0.0 else 27.5
		var z_hi: float = 27.5 if side < 0.0 else 12.5
		_add_ramp_z(grp, "BankGentleRamp15Deg_%s" % stag, x_hi, 1.85, z_lo, E0, z_hi, E1, stone, side > 0.0, side < 0.0, true)

		# E2(+8m) 顶层桁车巡检廊（连通南北四角 E2 折返台）
		_add_deck(grp, "TopGallery_%s_E2" % stag, Vector3(x_hi, E2, 20.0), Vector2(2.4, 31.6), stone, 0.42)
		_add_railing(grp, "TopGallery_%s_E2_Rail" % stag, Vector3(x_hi - side * 1.12, E2, 4.4), Vector3(x_hi - side * 1.12, E2, 35.6))

		# 巴黎蓝白珐琅方向牌与 2400K 煤气灯
		_add_enamel_sign_and_gaslamp(grp, "BankStation_%s_Mid" % stag, Vector3(inner_e0, E0, 20.0))

	# 2) 四角 24° 折返石坡（NW/NE/SW/SE，run = 9.0m, dy = 4.0m => 23.96° <= 24° <= 28°）：
	# 串联 E-1(-4m) -> E0(0m) -> E1(+4m) -> E2(+8m)
	var corners: Array[Array] = [
		["NW", 3.2, 2.8, 1.0, 1.0],
		["NE", 24.8, 2.8, -1.0, 1.0],
		["SW", 3.2, 37.2, 1.0, -1.0],
		["SE", 24.8, 37.2, -1.0, -1.0],
	]
	for c: Array in corners:
		var ctag: String = c[0]
		var cx: float = c[1]
		var cz: float = c[2]
		var dx_in: float = c[3]
		var dz_in: float = c[4]

		for elev: float in [E_M1, E0, E1, E2]:
			var etag := "Em1" if elev < -1.0 else "E%d" % int(elev / 4.0)
			_add_deck(grp, "Corner_%s_%s" % [ctag, etag], Vector3(cx, elev, cz), Vector2(4.4, 3.8), stone, 0.36 if elev > E_M1 else 0.0)
		_add_box(grp, "CornerBrickPier_%s" % ctag, Vector3(cx - dx_in * 1.8, 2.0, cz - dz_in * 1.4), Vector3(0.75, 12.4, 0.75), brick, false)

		# E-1(-4m) -> E0(0m)（23.96°，沿北/南端 X 向）
		_add_ramp_x(grp, "Corner24Deg_%s_Em1_E0" % ctag, cz + dz_in * 0.9, 1.50, cx + dx_in * 9.8, E_M1, cx + dx_in * 0.8, E0, stone, true, true)
		# E0(0m) -> E1(+4m)（23.96°，沿西/东侧 Z 向）
		_add_ramp_z(grp, "Corner24Deg_%s_E0_E1" % ctag, cx + dx_in * 1.35, 1.50, cz + dz_in * 1.9, E0, cz + dz_in * 10.9, E1, stone, true, true, true)
		# E1(+4m) -> E2(+8m)（23.96°，沿北/南端 X 向）
		_add_ramp_x(grp, "Corner24Deg_%s_E1_E2" % ctag, cz - dz_in * 0.85, 1.50, cx + dx_in * 9.8, E1, cx + dx_in * 0.8, E2, stone, true, true)


# =============================================================================
# 3. 中央分水墩内嵌 24° 巡检铁梯坡（E-1 → E0 → E1）
# =============================================================================

func _build_diversion_pier_24deg_iron_stairs(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "DiversionPier24DegIronStairs"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var stone := F32Mats.wet_chiseled_stone()
	var iron := F32Mats.black_cast_iron_gate()
	var brass := F32Mats.brass_handwheel()
	var green_c := F32Mats.hydraulic_status_green()
	var red_c := F32Mats.hydraulic_status_red()

	# 中央分水墩实心石基座（X in [12.7..15.3]，Z in [10.0..30.0]）
	_add_box(grp, "DiversionPier_CoreBase", Vector3(14.0, -6.0, 20.0), Vector3(2.6, 4.0, 20.0), stone, false)
	# 分水墩中段 E0(0m) 巡检平台（Z in [18.2..21.8]）与北首 E1(+4m) 闸门液压操作台（Z in [8.5..11.2]）
	_add_deck(grp, "DiversionPier_MidDeck_E0", Vector3(14.0, E0, 20.0), Vector2(2.6, 3.6), iron, 0.36)
	_add_deck(grp, "DiversionPier_NorthHead_E1", Vector3(14.0, E1, 9.8), Vector2(2.8, 3.0), iron, 0.40)

	# 内嵌下跑 23.96° 巡检铁梯坡：E-1(-4m, z=29.0) -> E0(0m, z=20.0)（run = 9.0m）
	_add_ramp_z(grp, "PierIronStair_Em1_E0", 14.0, 1.55, 29.0, E_M1, 20.0, E0, iron, true, true, true)
	# 内嵌上跑 23.96° 巡检铁梯坡：E0(0m, z=19.8) -> E1(+4m, z=10.8)（run = 9.0m）
	_add_ramp_z(grp, "PierIronStair_E0_E1", 14.0, 1.55, 19.8, E0, 10.8, E1, iron, true, true, false)

	# 分水墩顶液压手轮与红/绿活塞杆状态套环
	var collar_mat: Material = red_c if variant_mode == 2 else green_c
	_add_cyl(grp, "PierHydraulicRod", Vector3(14.0, E1 + 0.95, 9.8), 0.14, 1.9, brass)
	_add_cyl(grp, "PierStatusCollar", Vector3(14.0, E1 + 1.25, 9.8), 0.18, 0.32, collar_mat)
	_add_cyl(grp, "PierBrassWheel", Vector3(14.0, E1 + 1.92, 9.8), 0.36, 0.07, brass)
	_add_enamel_sign_and_gaslamp(grp, "PierHead_Station", Vector3(14.0, E1, 8.6))


# =============================================================================
# 4. 南北岸永久封闭框（E0 / E1 / E2 三层跨厅常驻桥，任意闸门启闭零软锁）
# =============================================================================

func _build_north_south_permanent_closed_frames(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "NorthSouthPermanentClosedFrames"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var stone := F32Mats.wet_chiseled_stone()
	var iron := F32Mats.black_cast_iron_gate()

	# 北端 Z=2.6m 与南端 Z=37.4m，在 E0 / E1 / E2 三层均架设跨厅永久桥，形成不可切断的封闭环框
	for end_i: int in range(2):
		var zc: float = 2.6 if end_i == 0 else 37.4
		var inward_z: float = 1.0 if end_i == 0 else -1.0
		var etag := "North" if end_i == 0 else "South"

		for elev: float in [E0, E1, E2]:
			var ltag := "E%d" % int(elev / 4.0)
			var mat: Material = stone if elev == E0 else iron
			_add_deck(grp, "ClosedFrame_%s_%s" % [etag, ltag], Vector3(14.0, elev, zc), Vector2(21.6, 2.2), mat, 0.44)
			_add_railing(
				grp,
				"ClosedFrame_%s_%s_InnerRail" % [etag, ltag],
				Vector3(5.6, elev, zc + inward_z * 1.04),
				Vector3(22.4, elev, zc + inward_z * 1.04)
			)

	# 连接分水墩北首 E1(+4m, z=9.8) 至北端 E1 永久封闭框（z=3.6）的短巡检桥
	_add_deck(grp, "PierToNorthFrame_E1", Vector3(14.0, E1, 6.2), Vector2(2.2, 5.2), iron, 0.36)
	_add_railing(grp, "PierToNorthFrame_RailW", Vector3(12.96, E1, 3.7), Vector3(12.96, E1, 8.6))
	_add_railing(grp, "PierToNorthFrame_RailE", Vector3(15.04, E1, 3.7), Vector3(15.04, E1, 8.6))


# =============================================================================
# 5. 三变体专属构筑（A_CanonicalClichyWeir / B_MasterDispatchP3Active / C_EmergencyDrainW0Bypass）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var water := F32Mats.dark_rushing_canal_water()
	var iron := F32Mats.black_cast_iron_gate()
	var red_c := F32Mats.hydraulic_status_red()
	var green_c := F32Mats.hydraulic_status_green()

	if variant_mode == 0:
		# A_CanonicalClichyWeir：东西双渠稳态深黑冷青激流（Y=-1.8m）与溢流跌水幕（Z=14.0m，cast_shadow=false）
		_add_box(grp, "WeirWater_West", Vector3(9.4, -1.8, 20.0), Vector3(6.4, 0.08, 30.0), water, false, false)
		_add_box(grp, "WeirWater_East", Vector3(18.6, -1.8, 20.0), Vector3(6.4, 0.08, 30.0), water, false, false)
		_add_box(grp, "WeirWaterfall_West", Vector3(9.4, -2.9, 14.0), Vector3(6.2, 2.2, 0.25), water, false, false)
		_add_box(grp, "WeirWaterfall_East", Vector3(18.6, -2.9, 14.0), Vector3(6.2, 2.2, 0.25), water, false, false)

	elif variant_mode == 1:
		# B_MasterDispatchP3Active：总调 P3 激活——西渠高水位急流（红环）/ 东渠低水位节流（绿环）+ 中跨 E1 钢调度天桥
		_add_box(grp, "DispatchP3_WestHighWater", Vector3(9.4, -0.5, 20.0), Vector3(6.4, 0.08, 30.0), water, false, false)
		_add_box(grp, "DispatchP3_EastLowWater", Vector3(18.6, -2.8, 20.0), Vector3(6.4, 0.08, 30.0), water, false, false)
		_add_cyl(grp, "DispatchP3_WestStatusRed", Vector3(9.4, E1 + 1.4, 20.0), 0.22, 0.45, red_c)
		_add_cyl(grp, "DispatchP3_EastStatusGreen", Vector3(18.6, E1 + 1.4, 20.0), 0.22, 0.45, green_c)
		# 中跨 Z=20.0m, Y=E1(+4.0m) 跨渠调度钢天桥（walkable，串联东西 E1 巡廊）
		_add_deck(grp, "DispatchP3_CenterCatwalk_E1", Vector3(14.0, E1, 20.0), Vector2(19.6, 1.9), iron, 0.40)
		_add_railing(grp, "DispatchP3_CatwalkRailN", Vector3(4.4, E1, 19.10), Vector3(23.6, E1, 19.10))
		_add_railing(grp, "DispatchP3_CatwalkRailS", Vector3(4.4, E1, 20.90), Vector3(23.6, E1, 20.90))

	elif variant_mode == 2:
		# C_EmergencyDrainW0Bypass：应急排空 W0 旁通——干涸跌水潭中跨 E-1(-4m) 应急步桥直连东西岸与分水墩
		_add_deck(grp, "EmergencyDrain_CrossBridge_Em1", Vector3(14.0, E_M1 + 0.16, 20.0), Vector2(16.0, 2.2), iron, 0.0)
		_add_railing(grp, "EmergencyDrain_RailN", Vector3(6.2, E_M1 + 0.16, 18.96), Vector3(21.8, E_M1 + 0.16, 18.96))
		_add_railing(grp, "EmergencyDrain_RailS", Vector3(6.2, E_M1 + 0.16, 21.04), Vector3(21.8, E_M1 + 0.16, 21.04))
		_add_cyl(grp, "EmergencyDrain_RedCollarW", Vector3(6.2, E0 + 1.2, 20.0), 0.20, 0.42, red_c)
		_add_cyl(grp, "EmergencyDrain_RedCollarE", Vector3(21.8, E0 + 1.2, 20.0), 0.20, 0.42, red_c)
