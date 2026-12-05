@tool
class_name F34ZeroSoftLockSaltRampsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F34 · 地下盐矿大教堂与木构排架（S08-07，28×44×20m）SA-05 全高盐岩螺旋斜坡与木构伴行坡复合体：
## 1. 矿壁外围常驻 17° 全盐岩螺旋折返主坡（16.86°）：由底层盐岩广场 Y=-16m 盘旋直通顶层通风平巷 Y=+4m；
## 2. 排架斜撑 24° 木质伴行坡（23.96°）与东西叠木塔内阶：连接各层错位防坠平台与中殿天桥；
## 3. 浅卤水池四向 16° 防滑上岸木坡 + 盐晶吊灯与通向 F35 的红铜高压气管；
## 4. 三变体（A_CanonicalSaltCathedral / B_OpticPressureLiftS3 / C_ClockCounterStepCLK4），全量 F34Mats，平顶 BoxShape3D 碰撞（walkable 组）。

const F34Mats = preload("res://levels/liminal_64/batch_05/f34/F34Materials.gd")

@export_enum("A_CanonicalSaltCathedral", "B_OpticPressureLiftS3", "C_ClockCounterStepCLK4")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 28.0
const AREA_L := 44.0
const E_M4 := -16.0
const E_M3 := -12.0
const E_M2 := -8.0
const E_M1 := -4.0
const E0 := 0.0
const E1 := 4.0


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
	root.name = "F34ZeroSoftLockSaltRampsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_bottom_plaza_brine_pool_and_climbout_ramps(root)
	_build_outer_17deg_rock_salt_spiral_ramp(root)
	_build_cribbing_towers_24deg_ramps_and_nave_bridges(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F34Mats，可走面入 walkable 组）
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
	height: float = 1.02
) -> void:
	var spruce := F34Mats.brine_soaked_spruce_cribbing()
	var crust := F34Mats.pure_white_salt_crust_edge()
	var seg_len := (p1 - p0).length()
	if seg_len < 0.15:
		return
	var posts := maxi(2, int(ceil(seg_len / 1.9)) + 1)
	for i: int in range(posts):
		var t := float(i) / float(posts - 1)
		var pt := p0.lerp(p1, t)
		_add_box(parent, "%s_Post_%d" % [node_name, i], pt + Vector3(0.0, height * 0.5, 0.0), Vector3(0.08, height, 0.08), spruce, false)
	_add_segment_cyl(parent, node_name + "_TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.036, crust)
	_add_segment_cyl(parent, node_name + "_MidRail", p0 + Vector3(0.0, height * 0.50, 0.0), p1 + Vector3(0.0, height * 0.50, 0.0), 0.026, spruce)


func _add_deck(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	deck_mat: Material,
	under_depth: float = 0.42
) -> void:
	var spruce := F34Mats.brine_soaked_spruce_cribbing()
	var crust := F34Mats.pure_white_salt_crust_edge()
	var thick := 0.24

	_add_box(parent, node_name + "_Deck", Vector3(center_top.x, center_top.y - thick * 0.5, center_top.z), Vector3(size_xz.x, thick, size_xz.y), deck_mat, true)
	# 纯白盐霜析出高反差边沿
	_add_box(parent, node_name + "_SaltEdge", Vector3(center_top.x, center_top.y - 0.014, center_top.z), Vector3(size_xz.x + 0.04, 0.028, size_xz.y + 0.04), crust, false)
	if under_depth > 0.05:
		var by := center_top.y - thick - under_depth * 0.5
		if size_xz.x >= size_xz.y:
			for sz: float in [-1.0, 1.0]:
				_add_box(parent, "%s_Beam_%s" % [node_name, "S" if sz > 0.0 else "N"], Vector3(center_top.x, by, center_top.z + sz * maxf(0.14, size_xz.y * 0.5 - 0.16)), Vector3(size_xz.x, under_depth, 0.20), spruce, false)
		else:
			for sx: float in [-1.0, 1.0]:
				_add_box(parent, "%s_Beam_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(center_top.x + sx * maxf(0.14, size_xz.x * 0.5 - 0.16), by, center_top.z), Vector3(0.20, under_depth, size_xz.y), spruce, false)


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
	rail_south: bool = true,
	soffit_salt: bool = true
) -> void:
	var salt_wall := F34Mats.pale_chiseled_rock_salt_wall()
	var spruce := F34Mats.brine_soaked_spruce_cribbing()
	var crust := F34Mats.pure_white_salt_crust_edge()

	var dx := x_end - x_start
	var dy := y_end - y_start
	var run := absf(dx)
	var slope_len := sqrt(run * run + dy * dy)
	var roll_rad := atan2(dy, dx)
	var roll_deg := rad_to_deg(roll_rad)
	var mid := Vector3((x_start + x_end) * 0.5, (y_start + y_end) * 0.5, z_center)
	var thick := 0.26
	var normal_down := Vector3(sin(roll_rad), -cos(roll_rad), 0.0)

	_add_box(parent, node_name + "_Slab", mid + normal_down * (thick * 0.5), Vector3(slope_len, thick, width_z), deck_mat, true, true, Vector3(0.0, 0.0, roll_deg))
	_add_box(parent, node_name + "_Soffit", mid + normal_down * (thick + 0.34), Vector3(slope_len, 0.68, width_z - 0.14), salt_wall if soffit_salt else spruce, false, true, Vector3(0.0, 0.0, roll_deg))
	for sz: float in [-1.0, 1.0]:
		_add_box(parent, "%s_SaltEdge_%s" % [node_name, "S" if sz > 0.0 else "N"], Vector3(mid.x, mid.y, z_center + sz * (width_z * 0.5 - 0.05)) - normal_down * 0.014, Vector3(slope_len, 0.028, 0.10), crust, false, true, Vector3(0.0, 0.0, roll_deg))

	if rail_north:
		_add_timber_railing(parent, node_name + "_RailN", Vector3(x_start, y_start, z_center - width_z * 0.5 + 0.06), Vector3(x_end, y_end, z_center - width_z * 0.5 + 0.06))
	if rail_south:
		_add_timber_railing(parent, node_name + "_RailS", Vector3(x_start, y_start, z_center + width_z * 0.5 - 0.06), Vector3(x_end, y_end, z_center + width_z * 0.5 - 0.06))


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
	soffit_salt: bool = true
) -> void:
	var salt_wall := F34Mats.pale_chiseled_rock_salt_wall()
	var spruce := F34Mats.brine_soaked_spruce_cribbing()
	var crust := F34Mats.pure_white_salt_crust_edge()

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
	_add_box(parent, node_name + "_Soffit", mid + normal_down * (thick + 0.34), Vector3(width_x - 0.14, 0.68, slope_len), salt_wall if soffit_salt else spruce, false, true, Vector3(pitch_deg, 0.0, 0.0))
	for sx: float in [-1.0, 1.0]:
		_add_box(parent, "%s_SaltEdge_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(x_center + sx * (width_x * 0.5 - 0.05), mid.y, mid.z) - normal_down * 0.014, Vector3(0.10, 0.028, slope_len), crust, false, true, Vector3(pitch_deg, 0.0, 0.0))

	if rail_west:
		_add_timber_railing(parent, node_name + "_RailW", Vector3(x_center - width_x * 0.5 + 0.06, y_start, z_start), Vector3(x_center - width_x * 0.5 + 0.06, y_end, z_end))
	if rail_east:
		_add_timber_railing(parent, node_name + "_RailE", Vector3(x_center + width_x * 0.5 - 0.06, y_start, z_start), Vector3(x_center + width_x * 0.5 - 0.06, y_end, z_end))


func _add_mine_lamp_and_sign(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var spruce := F34Mats.brine_soaked_spruce_cribbing()
	var sign_mat := F34Mats.brass_winch_and_porcelain_sign()
	var lamp := F34Mats.warm_mine_lamp_glass()
	_add_box(parent, node_name + "_Post", pos + Vector3(0.0, 1.1, 0.0), Vector3(0.12, 2.2, 0.12), spruce, false)
	_add_box(parent, node_name + "_Sign", pos + Vector3(0.0, 1.55, 0.09), Vector3(0.54, 0.30, 0.05), sign_mat, false)
	_add_box(parent, node_name + "_Lamp", pos + Vector3(0.0, 2.34, 0.0), Vector3(0.22, 0.30, 0.22), lamp, false, false)


# =============================================================================
# 1. 底层盐岩广场（Y=-16m）、浅卤水池与四向 16° 防滑上岸木坡
# =============================================================================

func _build_bottom_plaza_brine_pool_and_climbout_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "BottomSaltPlazaAndBrinePoolClimbouts"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var salt_floor := F34Mats.dark_brown_salt_floor()
	var spruce := F34Mats.brine_soaked_spruce_cribbing()
	var brine := F34Mats.shallow_brine_pool()

	# 底层盐岩广场环周平坪（Y=-16.0m，中央留浅卤水池 X in [9.5..18.5], Z in [15.0..29.0]）
	_add_box(grp, "Plaza_North", Vector3(14.0, E_M4 - 0.20, 8.5), Vector3(24.0, 0.40, 13.0), salt_floor, true)
	_add_box(grp, "Plaza_South", Vector3(14.0, E_M4 - 0.20, 35.5), Vector3(24.0, 0.40, 13.0), salt_floor, true)
	_add_box(grp, "Plaza_West", Vector3(5.75, E_M4 - 0.20, 22.0), Vector3(7.5, 0.40, 14.0), salt_floor, true)
	_add_box(grp, "Plaza_East", Vector3(22.25, E_M4 - 0.20, 22.0), Vector3(7.5, 0.40, 14.0), salt_floor, true)

	# 浅卤水池池底（Y=-16.8m，walkable）与高反射卤水面（Y=-16.18m，cast_shadow=false）
	_add_box(grp, "BrinePool_Bed", Vector3(14.0, E_M4 - 1.00, 22.0), Vector3(9.4, 0.40, 14.4), salt_floor, true)
	_add_box(grp, "BrinePool_Surface", Vector3(14.0, E_M4 - 0.18, 22.0), Vector3(9.0, 0.06, 14.0), brine, false, false)

	# 浅卤水池四向 15.95°（<= 16° <= 28°）防滑上岸木坡（dy=0.8m, run=2.8m）
	_add_ramp_z(grp, "BrineClimbout_North", 14.0, 2.2, 17.8, E_M4 - 0.80, 15.0, E_M4, spruce, false, false, false)
	_add_ramp_z(grp, "BrineClimbout_South", 14.0, 2.2, 26.2, E_M4 - 0.80, 29.0, E_M4, spruce, false, false, false)
	_add_ramp_x(grp, "BrineClimbout_West", 22.0, 2.2, 12.3, E_M4 - 0.80, 9.5, E_M4, spruce, false, false, false)
	_add_ramp_x(grp, "BrineClimbout_East", 22.0, 2.2, 15.7, E_M4 - 0.80, 18.5, E_M4, spruce, false, false, false)


# =============================================================================
# 2. 矿壁外围常驻 17° 全盐岩螺旋折返主坡（Y=-16m → Y=+4m 顶层通风平巷）
# =============================================================================

func _build_outer_17deg_rock_salt_spiral_ramp(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "Outer17DegRockSaltSpiralRamp"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var salt_floor := F34Mats.dark_brown_salt_floor()
	var salt_wall := F34Mats.pale_chiseled_rock_salt_wall()
	var copper := F34Mats.red_copper_air_pipe()

	# 单段 run = 13.2m, dy = 4.0m => atan(4.0 / 13.2) = 16.86° (严格 <= 17° <= 28°)
	# 外围中心线：西 x=2.8、东 x=25.2、北 z=2.8、南 z=41.2，宽 2.4m
	# Leg 0: 南壁 E-4(-16) -> E-3(-12)，x: 7.4 -> 20.6, z=41.2
	_add_deck(grp, "SaltSpiral_SW_Em4", Vector3(4.6, E_M4, 41.2), Vector2(5.6, 2.8), salt_floor, 0.0)
	_add_ramp_x(grp, "SaltSpiral_Leg0_South_Em4_Em3", 41.2, 2.4, 7.4, E_M4, 20.6, E_M3, salt_floor, true, false, true)

	# Leg 1: 东壁 E-3(-12) -> E-2(-8)，z: 35.2 -> 22.0, x=25.2
	_add_deck(grp, "SaltSpiral_SE_Em3", Vector3(23.8, E_M3, 39.2), Vector2(6.4, 6.4), salt_floor, 0.55)
	_add_mine_lamp_and_sign(grp, "SaltSpiral_Lamp_Em3", Vector3(25.2, E_M3, 41.0))
	_add_ramp_z(grp, "SaltSpiral_Leg1_East_Em3_Em2", 25.2, 2.4, 35.2, E_M3, 22.0, E_M2, salt_floor, true, false, true)
	_add_deck(grp, "SaltSpiral_EastGallery_Em2", Vector3(25.2, E_M2, 12.4), Vector2(2.6, 19.6), salt_floor, 0.55)
	_add_timber_railing(grp, "SaltSpiral_EastGallery_Em2_Rail", Vector3(23.95, E_M2, 4.2), Vector3(23.95, E_M2, 21.8))

	# Leg 2: 北壁 E-2(-8) -> E-1(-4)，x: 20.6 -> 7.4, z=2.8
	_add_deck(grp, "SaltSpiral_NE_Em2", Vector3(23.4, E_M2, 2.8), Vector2(5.6, 2.8), salt_floor, 0.55)
	_add_mine_lamp_and_sign(grp, "SaltSpiral_Lamp_Em2", Vector3(25.2, E_M2, 2.8))
	_add_ramp_x(grp, "SaltSpiral_Leg2_North_Em2_Em1", 2.8, 2.4, 20.6, E_M2, 7.4, E_M1, salt_floor, false, true, true)

	# Leg 3: 西壁 E-1(-4) -> E0(0)，z: 8.8 -> 22.0, x=2.8
	_add_deck(grp, "SaltSpiral_NW_Em1", Vector3(4.2, E_M1, 5.4), Vector2(6.4, 6.4), salt_floor, 0.55)
	_add_mine_lamp_and_sign(grp, "SaltSpiral_Lamp_Em1", Vector3(2.8, E_M1, 2.8))
	_add_ramp_z(grp, "SaltSpiral_Leg3_West_Em1_E0", 2.8, 2.4, 8.8, E_M1, 22.0, E0, salt_floor, false, true, true)
	_add_deck(grp, "SaltSpiral_WestGallery_E0", Vector3(2.8, E0, 31.6), Vector2(2.6, 19.6), salt_floor, 0.55)
	_add_timber_railing(grp, "SaltSpiral_WestGallery_E0_Rail", Vector3(4.05, E0, 22.2), Vector3(4.05, E0, 39.8))

	# Leg 4: 南壁 E0(0) -> E1(+4)，x: 7.4 -> 20.6, z=41.2
	_add_deck(grp, "SaltSpiral_SW_E0", Vector3(4.6, E0, 41.2), Vector2(5.6, 2.8), salt_floor, 0.55)
	_add_mine_lamp_and_sign(grp, "SaltSpiral_Lamp_E0", Vector3(2.8, E0, 41.2))
	_add_ramp_x(grp, "SaltSpiral_Leg4_South_E0_E1", 41.2, 2.4, 7.4, E0, 20.6, E1, salt_floor, true, false, true)

	# 顶层通风平巷（Y = +4.0m，全周闭环，含明敷红铜高压气管通向 F35）
	_add_deck(grp, "VentDrift_East_E1", Vector3(25.2, E1, 22.0), Vector2(2.8, 41.2), salt_floor, 0.55)
	_add_deck(grp, "VentDrift_North_E1", Vector3(14.0, E1, 2.8), Vector2(24.0, 2.8), salt_floor, 0.55)
	_add_deck(grp, "VentDrift_West_E1", Vector3(2.8, E1, 22.0), Vector2(2.8, 41.2), salt_floor, 0.55)
	_add_timber_railing(grp, "VentDrift_RailE", Vector3(23.86, E1, 4.2), Vector3(23.86, E1, 39.8))
	_add_timber_railing(grp, "VentDrift_RailN", Vector3(4.2, E1, 4.14), Vector3(23.8, E1, 4.14))
	_add_timber_railing(grp, "VentDrift_RailW", Vector3(4.14, E1, 4.2), Vector3(4.14, E1, 39.8))
	_add_mine_lamp_and_sign(grp, "VentDrift_Lamp_E1", Vector3(25.2, E1, 41.2))

	# 通向 F35 的顶层明敷红铜高压气管
	_add_cyl(grp, "TopDrift_CopperAirPipe", Vector3(24.2, E1 + 2.4, 22.0), 0.24, 38.0, copper, Vector3(90.0, 0.0, 0.0))

	# 四角原生岩盐巨柱（落地贯通 Y=-16..+4m）
	for cx: float in [1.4, 26.6]:
		for cz: float in [1.4, 42.6]:
			_add_box(grp, "RockSaltCornerPillar_%d_%d" % [int(cx), int(cz)], Vector3(cx, -6.0, cz), Vector3(1.1, 20.4, 1.1), salt_wall, false)


# =============================================================================
# 3. 排架斜撑 24° 木质伴行坡、叠木塔内阶、错位防坠平台与中殿天桥
# =============================================================================

func _build_cribbing_towers_24deg_ramps_and_nave_bridges(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "CribbingTowers24DegRampsAndNaveBridges"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var spruce := F34Mats.brine_soaked_spruce_cribbing()
	var chandelier := F34Mats.salt_crystal_chandelier_glass()
	var brass := F34Mats.brass_winch_and_porcelain_sign()

	# 1) 两座井字叠木排架塔（西塔中心 X=7.4, Z=14.0；东塔中心 X=20.6, Z=30.0），内含 23.96°（run=9.0m）叠木内阶
	for ti: int in range(2):
		var is_west := (ti == 0)
		var ttag := "WestTower" if is_west else "EastTower"
		var tx: float = 7.4 if is_west else 20.6
		var tz_a: float = 10.5 if is_west else 25.5
		var tz_b: float = 19.5 if is_west else 34.5

		# 四角通高黑云杉叠木主柱（Y=-16..+4m）与每 2.0m 井字横木框架
		for sx: float in [-1.8, 1.8]:
			for sz: float in [-4.5, 4.5]:
				_add_box(grp, "%s_Col_%s_%s" % [ttag, "E" if sx > 0.0 else "W", "S" if sz > 0.0 else "N"], Vector3(tx + sx, -6.0, (tz_a + tz_b) * 0.5 + sz), Vector3(0.32, 20.4, 0.32), spruce, false)
		for lvl: int in range(5):
			var y0 := E_M4 + float(lvl) * 4.0
			var y1 := y0 + 4.0
			var forward := (lvl % 2 == 0)
			var lane_x := tx + (-0.85 if forward else 0.85)
			var z0 := tz_a if forward else tz_b
			var z1 := tz_b if forward else tz_a
			var land_z := (tz_a - 1.2) if forward else (tz_b + 1.2)
			_add_deck(grp, "%s_Landing_%d" % [ttag, lvl], Vector3(tx, y0, land_z), Vector2(3.8, 2.4), spruce, 0.34)
			_add_ramp_z(grp, "%s_InnerStair24Deg_%d" % [ttag, lvl], lane_x, 1.45, z0, y0, z1, y1, spruce, true, true, false)

		_add_deck(grp, "%s_TopLanding_E1" % ttag, Vector3(tx, E1, tz_b + 1.2), Vector2(3.8, 2.4), spruce, 0.34)

	# 2) 中殿错位防坠平台与跨中殿天桥（串联东西叠木塔与外围盐岩螺旋坡，最大净跨零软锁）
	var bridges: Array[Array] = [
		["Bridge_Em3", E_M3, 35.5],
		["Bridge_Em2", E_M2, 10.5],
		["Bridge_Em1", E_M1, 25.5],
		["Bridge_E0", E0, 19.5],
		["Bridge_E1", E1, 22.0],
	]
	for br: Array in bridges:
		var btag: String = br[0]
		var by: float = br[1]
		var bz: float = br[2]
		_add_deck(grp, btag, Vector3(14.0, by, bz), Vector2(20.4, 2.1), spruce, 0.42)
		_add_timber_railing(grp, btag + "_RailN", Vector3(4.2, by, bz - 0.98), Vector3(23.8, by, bz - 0.98))
		_add_timber_railing(grp, btag + "_RailS", Vector3(4.2, by, bz + 0.98), Vector3(23.8, by, bz + 0.98))
		# 排架斜撑木臂（从塔身斜撑至天桥底部）
		for sx: float in [-1.0, 1.0]:
			_add_box(grp, "%s_KneeBrace_%s" % [btag, "E" if sx > 0.0 else "W"], Vector3(14.0 + sx * 6.2, by - 1.5, bz), Vector3(3.2, 0.26, 0.26), spruce, false, true, Vector3(0.0, 0.0, -sx * 38.0))

	# 3) 中殿悬挂 2450K 盐晶吊灯（cast_shadow=false）
	for cz: float in [14.0, 22.0, 30.0]:
		_add_cyl(grp, "ChandelierChain_%d" % int(cz), Vector3(14.0, 1.6, cz), 0.04, 4.8, brass)
		_add_cyl(grp, "SaltChandelier_%d" % int(cz), Vector3(14.0, -1.2, cz), 1.35, 1.15, chandelier, Vector3.ZERO, false)


# =============================================================================
# 4. 三变体专属构筑（B_OpticPressureLiftS3 / C_ClockCounterStepCLK4）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	if variant_mode == 0:
		return

	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var spruce := F34Mats.brine_soaked_spruce_cribbing()
	var brass := F34Mats.brass_winch_and_porcelain_sign()
	var copper := F34Mats.red_copper_air_pipe()
	var crystal := F34Mats.salt_crystal_chandelier_glass()

	if variant_mode == 1:
		# B_OpticPressureLiftS3：压力升井 S3——垂直红铜高压气管束 + Y=-4m 中殿绞盘吊笼平台与接驳木桥
		for sx: float in [-1.8, 1.8]:
			_add_cyl(grp, "LiftS3_CopperRiser_%s" % ("E" if sx > 0.0 else "W"), Vector3(14.0 + sx, -6.0, 22.0), 0.22, 20.0, copper)
		_add_deck(grp, "LiftS3_CageDeck_Em1", Vector3(14.0, E_M1, 22.0), Vector2(3.6, 3.6), spruce, 0.36)
		_add_cyl(grp, "LiftS3_BrassWinch", Vector3(14.0, E_M1 + 1.05, 22.0), 0.34, 0.72, brass)
		_add_deck(grp, "LiftS3_LinkBridge", Vector3(14.0, E_M1, 24.1), Vector2(2.2, 2.0), spruce, 0.30)

	elif variant_mode == 2:
		# C_ClockCounterStepCLK4：中殿错层平衡木踏台（Y=-10 / -6 / -2m）+ 盐晶钟灯
		var steps: Array[Array] = [
			["CLK_Low", -10.0, 16.0],
			["CLK_Mid", -6.0, 22.0],
			["CLK_High", -2.0, 28.0],
		]
		for st: Array in steps:
			var stag: String = st[0]
			var sy: float = st[1]
			var sz: float = st[2]
			_add_deck(grp, "CounterStep_%s" % stag, Vector3(14.0, sy, sz), Vector2(4.2, 3.2), spruce, 0.38)
			_add_box(grp, "CounterStepLamp_%s" % stag, Vector3(14.0, sy + 2.2, sz), Vector3(0.42, 0.56, 0.42), crystal, false, false)
