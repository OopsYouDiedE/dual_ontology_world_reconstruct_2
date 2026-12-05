@tool
class_name F29CorkBypassRampsAndCatwalksComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F29 · 地下氨冷库与亚稳态冰窖腔室（S06-08，24×28×16m）SA-05 组合构件：
## 1. 西侧双层软木保温夹层常驻无冰连续折返坡道（22°，X∈[1.4..5.2]）：贯通 E-2(-8m)→E-1→E0→E1→E2(+8m)，零跳跃防软锁；
## 2. 16° 运冰缓坡、防滑草垫/木格栅干道与东侧吊冰竖井检修直梯（配护笼）；
## 3. 暗地坪浅白融冰粗盐霜印、淡绿铜锈阀门路标、白瓷冻结线标牌与 2250K 防爆煤气壁灯；
## 4. 三变体（A_Canonical / B_FlashFreezeW3P3 / C_BlueFlameShatter），全量 F29Materials，真实碰撞（walkable 组）。

const F29MaterialsScript = preload("res://levels/liminal_64/batch_04/f29/F29Materials.gd")

@export_enum("A_Canonical", "B_FlashFreezeW3P3", "C_BlueFlameShatter")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 24.0
const AREA_L := 28.0
const E_M2 := -8.0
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
	root.name = "F29CorkBypassRampsAndCatwalksRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_west_cork_bypass_22deg_ramps(root)
	_build_16deg_ice_hauling_ramps(root)
	_build_dry_cork_grating_walkways_and_hoist_ladder(root)
	_build_salt_frost_valves_and_freeze_plaques(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F29Materials，可走面入 walkable 组）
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
	height: float = 1.02
) -> void:
	var iron := F29MaterialsScript.ammonia_compressor_iron()
	var brass := F29MaterialsScript.brass_cutoff_valve()
	var seg_len := (p1 - p0).length()
	if seg_len < 0.15:
		return
	var posts := maxi(2, int(ceil(seg_len / 1.9)) + 1)
	for i: int in range(posts):
		var t := float(i) / float(posts - 1)
		var pt := p0.lerp(p1, t)
		_add_cyl(parent, "%s_Post_%d" % [node_name, i], pt + Vector3(0.0, height * 0.5, 0.0), 0.032, height, iron)
	_add_segment_cyl(parent, node_name + "_BrassTop", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.032, brass)
	_add_segment_cyl(parent, node_name + "_MidBar", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.022, iron)


func _add_insulated_deck(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	deck_mat: Material,
	girder_depth: float = 0.34
) -> void:
	var iron := F29MaterialsScript.ammonia_compressor_iron()
	var frost := F29MaterialsScript.white_frost_ice_edge()
	var thick := 0.24

	_add_box(parent, node_name + "_Deck", Vector3(center_top.x, center_top.y - thick * 0.5, center_top.z), Vector3(size_xz.x, thick, size_xz.y), deck_mat, true)
	# 22mm 浅白粗盐霜印/亮边
	_add_box(parent, node_name + "_SaltEdge", Vector3(center_top.x, center_top.y - 0.011, center_top.z), Vector3(size_xz.x + 0.04, 0.022, size_xz.y + 0.04), frost, false)
	if girder_depth > 0.05:
		var gy := center_top.y - thick - girder_depth * 0.5
		if size_xz.x >= size_xz.y:
			for sz: float in [-1.0, 1.0]:
				_add_box(parent, "%s_Beam_%s" % [node_name, "S" if sz > 0.0 else "N"], Vector3(center_top.x, gy, center_top.z + sz * maxf(0.14, size_xz.y * 0.5 - 0.16)), Vector3(size_xz.x, girder_depth, 0.16), iron, false)
		else:
			for sx: float in [-1.0, 1.0]:
				_add_box(parent, "%s_Beam_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(center_top.x + sx * maxf(0.14, size_xz.x * 0.5 - 0.16), gy, center_top.z), Vector3(0.16, girder_depth, size_xz.y), iron, false)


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
	rail_east: bool = true
) -> void:
	var iron := F29MaterialsScript.ammonia_compressor_iron()
	var frost := F29MaterialsScript.white_frost_ice_edge()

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
		_add_box(parent, "%s_Stringer_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(x_center + sx * (width_x * 0.5 - 0.10), mid.y, mid.z) + normal_down * (thick + 0.16), Vector3(0.14, 0.32, slope_len), iron, false, true, Vector3(pitch_deg, 0.0, 0.0))
		_add_box(parent, "%s_SaltEdge_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(x_center + sx * (width_x * 0.5 - 0.025), mid.y, mid.z) - normal_down * 0.011, Vector3(0.05, 0.022, slope_len), frost, false, true, Vector3(pitch_deg, 0.0, 0.0))

	# 防滑软木/草垫横条（视觉增强，碰撞保持平滑 Clip）
	var rib_count := int(floor(slope_len / 0.62))
	for i: int in range(1, rib_count):
		var t := float(i) / float(rib_count)
		var rp := Vector3(x_center, lerpf(y_start, y_end, t), lerpf(z_start, z_end, t))
		_add_box(parent, "%s_Cleat_%d" % [node_name, i], rp + Vector3(0.0, 0.008, 0.0), Vector3(width_x - 0.16, 0.016, 0.06), frost if (i % 4 == 0) else iron, false)

	var base_y := minf(y_start, y_end)
	for f_t: float in [0.33, 0.67]:
		var pz := lerpf(z_start, z_end, f_t)
		var py := lerpf(y_start, y_end, f_t) - 0.38
		var h := maxf(0.4, py - base_y)
		_add_box(parent, "%s_Support_%d" % [node_name, int(f_t * 100.0)], Vector3(x_center, base_y + h * 0.5, pz), Vector3(width_x - 0.22, h, 0.24), iron, false)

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
	var iron := F29MaterialsScript.ammonia_compressor_iron()
	var frost := F29MaterialsScript.white_frost_ice_edge()
	var basalt := F29MaterialsScript.wet_cold_basalt_floor()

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
	# 中央融冰粗盐拖拽亮带
	_add_box(parent, node_name + "_SaltTrail", mid - normal_down * 0.011, Vector3(slope_len - 0.2, 0.022, 0.46), frost, false, true, Vector3(0.0, 0.0, roll_deg))

	var base_y := minf(y_start, y_end)
	var segs := 5
	var seg_w := run / float(segs)
	for i: int in range(segs):
		var t_mid := (float(i) + 0.5) / float(segs)
		var top_y := lerpf(y_start, y_end, t_mid) - 0.26
		var h := maxf(0.35, top_y - base_y)
		_add_box(parent, "%s_BaseWall_%d" % [node_name, i], Vector3(lerpf(x_start, x_end, t_mid), base_y + h * 0.5, z_center), Vector3(seg_w + 0.06, h, width_z - 0.08), basalt, false)

	for sz: float in [-1.0, 1.0]:
		_add_box(parent, "%s_Curb_%s" % [node_name, "S" if sz > 0.0 else "N"], Vector3(mid.x, mid.y, z_center + sz * (width_z * 0.5 - 0.06)) - normal_down * 0.02, Vector3(slope_len, 0.08, 0.12), iron, false, true, Vector3(0.0, 0.0, roll_deg))

	if rail_north:
		_add_railing(parent, node_name + "_RailN", Vector3(x_start, y_start, z_center - width_z * 0.5 + 0.06), Vector3(x_end, y_end, z_center - width_z * 0.5 + 0.06))
	if rail_south:
		_add_railing(parent, node_name + "_RailS", Vector3(x_start, y_start, z_center + width_z * 0.5 - 0.06), Vector3(x_end, y_end, z_center + width_z * 0.5 - 0.06))


func _add_freeze_plaque_and_sconce(parent: Node3D, node_name: String, pos: Vector3, facing_x: float = 1.0) -> void:
	## 淡绿铜锈阀门路标 + 黄铜截止阀 + 白瓷冻结线标牌 + 2250K 防爆煤气壁灯
	var brass := F29MaterialsScript.brass_cutoff_valve()
	var verdigris := F29MaterialsScript.verdigris_valve_marker()
	var frost := F29MaterialsScript.white_frost_ice_edge()
	var glow := F29MaterialsScript.explosion_proof_sconce_glow()
	var iron := F29MaterialsScript.ammonia_compressor_iron()

	# 淡绿铜锈底牌 + 白瓷冻结线标牌
	_add_box(parent, node_name + "_VerdigrisBack", pos + Vector3(0.0, 1.38, -0.45), Vector3(0.06, 0.52, 0.52), verdigris, false)
	_add_cyl(parent, node_name + "_BrassValve", pos + Vector3(facing_x * 0.14, 1.38, -0.45), 0.19, 0.06, brass, Vector3(0.0, 0.0, 90.0))

	_add_box(parent, node_name + "_PlaqueFrame", pos + Vector3(0.0, 1.42, 0.35), Vector3(0.06, 0.44, 0.64), brass, false)
	_add_box(parent, node_name + "_PlaqueFace", pos + Vector3(facing_x * 0.032, 1.42, 0.35), Vector3(0.02, 0.36, 0.56), frost, false)
	_add_box(parent, node_name + "_FreezeLine", pos + Vector3(facing_x * 0.048, 1.36, 0.35), Vector3(0.02, 0.045, 0.50), verdigris, false)

	# 2250K 防爆煤气壁灯
	_add_box(parent, node_name + "_SconceArm", pos + Vector3(facing_x * 0.12, 2.20, 0.0), Vector3(0.24, 0.08, 0.08), iron, false)
	_add_box(parent, node_name + "_SconceGlow", pos + Vector3(facing_x * 0.24, 2.34, 0.0), Vector3(0.22, 0.30, 0.22), glow, false, false)


# =============================================================================
# 1. 西侧双层软木保温夹层常驻无冰连续折返坡道（22°，X∈[1.4..5.2]，E-2 → E2）
# =============================================================================

func _build_west_cork_bypass_22deg_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "WestCorkBypassRamps_22Deg"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var cork := F29MaterialsScript.cork_insulation_panel()
	var plaster := F29MaterialsScript.frosted_plaster_wall()
	var iron := F29MaterialsScript.ammonia_compressor_iron()

	# 双层软木保温夹层：X in [1.4..5.2]（外道 x=2.25，内道 x=4.35，宽 1.65m）
	# 单段 run = 10.0m (Z: 9.0 <-> 19.0), dy = 4.0m => atan(4.0 / 10.0) = 21.80° (严格 <= 22° <= 28°)
	# 夹层外侧与内侧双层软木保温衬板（X=1.32 西墙软木层；X=5.28 隔冷夹层门框柱，在折返口留门洞）
	_add_box(grp, "CorkOuterLiningWall", Vector3(1.25, 0.0, 14.0), Vector3(0.18, 16.4, 21.0), cork, false)
	_add_box(grp, "CorkInnerInsulSpine", Vector3(5.32, 0.0, 14.0), Vector3(0.22, 16.4, 9.6), cork, false)
	_add_box(grp, "CorkPlasterBacking", Vector3(0.95, 0.0, 14.0), Vector3(0.42, 16.4, 22.0), plaster, false)

	# 5 层折返平台：北台 Z∈[5.0..9.0]（E-2, E0, E2），南台 Z∈[19.0..23.0]（E-1, E1）
	_add_insulated_deck(grp, "CorkLanding_Em2_N", Vector3(3.3, E_M2, 7.0), Vector2(3.8, 4.0), cork, 0.0)
	_add_insulated_deck(grp, "CorkLanding_Em1_S", Vector3(3.3, E_M1, 21.0), Vector2(3.8, 4.0), cork, 0.34)
	_add_insulated_deck(grp, "CorkLanding_E0_N", Vector3(3.3, E0, 7.0), Vector2(3.8, 4.0), cork, 0.34)
	_add_insulated_deck(grp, "CorkLanding_E1_S", Vector3(3.3, E1, 21.0), Vector2(3.8, 4.0), cork, 0.34)
	_add_insulated_deck(grp, "CorkLanding_E2_N", Vector3(3.3, E2, 7.0), Vector2(3.8, 4.0), cork, 0.34)
	# 额外补齐 E0 南端连台（Z=23.0..26.0），无缝衔接南侧 16° 运冰缓坡与干道
	_add_insulated_deck(grp, "CorkLanding_E0_S_Ext", Vector3(3.3, E0, 24.5), Vector2(3.8, 3.0), cork, 0.34)
	_add_insulated_deck(grp, "CorkLanding_E0_SideBridge", Vector3(3.3, E0, 14.0), Vector2(1.4, 10.2), cork, 0.30)

	# 4 段 21.80° 无冰软木折返坡道
	_add_ramp_z(grp, "CorkRamp_F1_Em2_Em1", 2.25, 1.65, 9.0, E_M2, 19.0, E_M1, cork, false, true)
	_add_ramp_z(grp, "CorkRamp_F2_Em1_E0", 4.35, 1.65, 19.0, E_M1, 9.0, E0, cork, true, true)
	_add_ramp_z(grp, "CorkRamp_F3_E0_E1", 2.25, 1.65, 9.0, E0, 19.0, E1, cork, false, true)
	_add_ramp_z(grp, "CorkRamp_F4_E1_E2", 4.35, 1.65, 19.0, E1, 9.0, E2, cork, true, true)

	# 夹层通高铸铁角柱（E-2 -> E2，杜绝悬空）
	for pz: float in [5.2, 9.0, 19.0, 22.8]:
		for px: float in [1.5, 5.1]:
			_add_box(grp, "CorkCoreCol_%d_%d" % [int(px * 10.0), int(pz * 10.0)], Vector3(px, 0.0, pz), Vector3(0.22, 16.0, 0.22), iron, false)


# =============================================================================
# 2. 16° 运冰缓坡（南北双坡：E-1→E0 与 E0→E1）
# =============================================================================

func _build_16deg_ice_hauling_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "IceHaulingRamps_16Deg"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var basalt := F29MaterialsScript.wet_cold_basalt_floor()
	var cork := F29MaterialsScript.cork_insulation_panel()

	# run = 14.0m (X: 6.2 <-> 20.2), dy = 4.0m => atan(4.0 / 14.0) = 15.95° <= 16° <= 28°
	# 北侧 16° 运冰缓坡：E-1(-4m, x=20.2) -> E0(0m, x=6.2)，Z = 3.2m，宽 2.1m
	_add_ramp_x(grp, "IceHaulRamp_North_Em1_E0", 3.2, 2.1, 20.2, E_M1, 6.2, E0, basalt, false, true)
	_add_insulated_deck(grp, "IceHaulApron_NW_E0", Vector3(4.8, E0, 3.8), Vector2(3.0, 2.8), cork, 0.34)
	_add_insulated_deck(grp, "IceHaulApron_NE_Em1", Vector3(21.4, E_M1, 3.8), Vector2(2.6, 2.8), basalt, 0.0)

	# 南侧 16° 运冰缓坡：E0(0m, x=6.2) -> E1(+4m, x=20.2)，Z = 24.8m，宽 2.1m
	_add_ramp_x(grp, "IceHaulRamp_South_E0_E1", 24.8, 2.1, 6.2, E0, 20.2, E1, basalt, true, false)
	_add_insulated_deck(grp, "IceHaulApron_SW_E0", Vector3(5.4, E0, 24.8), Vector2(2.0, 2.4), cork, 0.34)
	_add_insulated_deck(grp, "IceHaulApron_SE_E1", Vector3(21.4, E1, 24.8), Vector2(2.6, 2.8), cork, 0.34)


# =============================================================================
# 3. 防滑草垫/木格栅干道 + 东侧吊冰竖井检修直梯（配护笼）与 E2 顶廊
# =============================================================================

func _build_dry_cork_grating_walkways_and_hoist_ladder(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "DryCorkWalkwaysAndHoistLadder"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var cork := F29MaterialsScript.cork_insulation_panel()
	var iron := F29MaterialsScript.ammonia_compressor_iron()
	var brass := F29MaterialsScript.brass_cutoff_valve()

	# 1) E0(0m) 环周防滑草垫/木格栅干道（北/南/东三向连接西软木夹层）
	_add_insulated_deck(grp, "DryMatWalk_North_E0", Vector3(13.4, E0, 7.0), Vector2(16.4, 2.2), cork, 0.30)
	_add_insulated_deck(grp, "DryMatWalk_South_E0", Vector3(13.4, E0, 21.0), Vector2(16.4, 2.2), cork, 0.30)
	_add_insulated_deck(grp, "DryMatWalk_East_E0", Vector3(20.8, E0, 14.0), Vector2(2.2, 16.2), cork, 0.30)
	_add_railing(grp, "DryMatWalk_East_E0_Rail", Vector3(19.76, E0, 8.2), Vector3(19.76, E0, 19.8))

	# 2) E1(+4m) 东侧检修干道与 E2(+8m) 顶层横跨吊冰检修猫道
	_add_insulated_deck(grp, "Catwalk_East_E1", Vector3(20.8, E1, 14.0), Vector2(2.2, 19.6), cork, 0.32)
	_add_railing(grp, "Catwalk_East_E1_Rail", Vector3(19.76, E1, 4.4), Vector3(19.76, E1, 23.6))

	_add_insulated_deck(grp, "TopHoistCatwalk_E2", Vector3(13.6, E2, 7.0), Vector2(16.8, 2.0), cork, 0.36)
	_add_railing(grp, "TopHoistCatwalk_E2_RailS", Vector3(5.4, E2, 7.94), Vector3(21.8, E2, 7.94))
	_add_insulated_deck(grp, "TopHoistEast_E2", Vector3(20.8, E2, 10.8), Vector2(2.2, 6.4), cork, 0.34)

	# 3) 东侧吊冰竖井检修直梯（位于 X=22.15, Z=14.0，贯通 E-2(-8m) -> E2(+8m)，全高 16m）
	const LX := 22.15
	const LZ := 14.0
	for sz: float in [-0.28, 0.28]:
		_add_cyl(grp, "HoistLadder_Rail_%s" % ("S" if sz > 0.0 else "N"), Vector3(LX, 0.0, LZ + sz), 0.032, 16.4, iron)
	# 44 级防滑直梯踏棍（间距 0.36m）
	for ri: int in range(44):
		var ry := E_M2 + 0.30 + float(ri) * 0.36
		_add_cyl(grp, "HoistLadder_Rung_%d" % ri, Vector3(LX, ry, LZ), 0.018, 0.56, brass if (ri % 5 == 0) else iron, Vector3(90.0, 0.0, 0.0))
	# 安全防坠半圆铁护笼（每 1.3m 一环）
	for ci: int in range(11):
		var cy := E_M2 + 1.8 + float(ci) * 1.3
		_add_box(grp, "HoistCageBack_%d" % ci, Vector3(LX - 0.65, cy, LZ), Vector3(0.05, 0.06, 0.82), iron, false)
		for sz: float in [-0.40, 0.40]:
			_add_box(grp, "HoistCageSide_%d_%s" % [ci, "S" if sz > 0.0 else "N"], Vector3(LX - 0.33, cy, LZ + sz), Vector3(0.66, 0.06, 0.05), iron, false)
	# 吊冰竖井各层检修挑台
	_add_insulated_deck(grp, "HoistShaft_Pad_Em2", Vector3(20.8, E_M2, LZ), Vector2(2.4, 2.8), cork, 0.0)
	_add_insulated_deck(grp, "HoistShaft_Pad_Em1", Vector3(20.8, E_M1, LZ), Vector2(2.4, 2.8), cork, 0.30)


# =============================================================================
# 4. 暗地坪浅白融冰粗盐霜印、淡绿铜锈阀门路标与白瓷冻结线标牌
# =============================================================================

func _build_salt_frost_valves_and_freeze_plaques(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "SaltFrostValvesAndFreezePlaques"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var frost := F29MaterialsScript.white_frost_ice_edge()

	# 暗玄武岩地坪浅白融冰粗盐霜印引导带（E0 南北干道边缘与运冰坡口）
	_add_box(grp, "SaltFrostStrip_E0_North", Vector3(13.4, E0 + 0.012, 8.25), Vector3(15.6, 0.020, 0.34), frost, false)
	_add_box(grp, "SaltFrostStrip_E0_South", Vector3(13.4, E0 + 0.012, 19.75), Vector3(15.6, 0.020, 0.34), frost, false)
	_add_box(grp, "SaltFrostStrip_Em1_East", Vector3(19.6, E_M1 + 0.012, 14.0), Vector3(0.38, 0.020, 18.0), frost, false)

	# 西侧软木夹层与东侧竖井口白瓷冻结线标牌 + 淡绿铜锈阀门路标 + 2250K 防爆壁灯
	var stations: Array[Array] = [
		["West_Em2", Vector3(1.38, E_M2, 7.0), 1.0],
		["West_Em1", Vector3(1.38, E_M1, 21.0), 1.0],
		["West_E0", Vector3(1.38, E0, 7.0), 1.0],
		["West_E1", Vector3(1.38, E1, 21.0), 1.0],
		["West_E2", Vector3(1.38, E2, 7.0), 1.0],
		["East_E0", Vector3(21.85, E0, 11.5), -1.0],
		["East_E1", Vector3(21.85, E1, 11.5), -1.0],
	]
	for st: Array in stations:
		_add_freeze_plaque_and_sconce(grp, "Marker_%s" % String(st[0]), st[1] as Vector3, float(st[2]))


# =============================================================================
# 5. 三变体专属构筑（B_FlashFreezeW3P3 / C_BlueFlameShatter）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	if variant_mode == 0:
		return

	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var ice := F29MaterialsScript.solid_metastable_ice()
	var frost := F29MaterialsScript.white_frost_ice_edge()
	var cork := F29MaterialsScript.cork_insulation_panel()

	if variant_mode == 1:
		# B_FlashFreezeW3P3：主腔室瞬冻高反光亚稳态冰晶面（cast_shadow=false）+ 防滑软木跨冰应急栈桥
		_add_box(grp, "FlashFreezeIceSheet_E0", Vector3(12.6, E0 + 0.04, 14.0), Vector3(13.4, 0.08, 10.6), ice, false, false)
		_add_box(grp, "FlashFreezeIceSheet_Em1", Vector3(12.6, E_M1 + 0.04, 14.0), Vector3(13.4, 0.08, 14.0), ice, false, false)
		# 白霜冰棱排管结霜幕
		for iz: int in range(4):
			_add_box(grp, "FlashFreezeIcicle_%d" % iz, Vector3(19.6, E0 + 1.8, 10.0 + float(iz) * 2.6), Vector3(0.18, 2.2, 0.65), frost, false)
		# 中轴 Z=14.0m 铺设防滑软木应急跨冰干道（walkable，零打滑穿越）
		_add_insulated_deck(grp, "FlashFreeze_CorkBridge_E0", Vector3(12.6, E0 + 0.14, 14.0), Vector2(14.8, 1.8), cork, 0.0)

	elif variant_mode == 2:
		# C_BlueFlameShatter：液氨微漏青焰震爆火舌 + 碎裂亚稳态冰晶残片 + E1(+4m) 高位绕行钢木猫道
		var blue_flame := F29MaterialsScript.blue_flame_ammonia_glow()
		_add_box(grp, "AmmoniaBlueFlame_N", Vector3(19.4, E0 + 1.2, 10.4), Vector3(0.45, 2.2, 1.3), blue_flame, false, false)
		_add_box(grp, "AmmoniaBlueFlame_S", Vector3(19.4, E0 + 1.2, 17.6), Vector3(0.45, 2.2, 1.3), blue_flame, false, false)
		# 碎裂亚稳态冰晶倾倒块
		for si: int in range(5):
			var sx := 8.5 + float(si) * 2.1
			_add_box(
				grp,
				"ShatteredIceBlock_%d" % si,
				Vector3(sx, E0 + 0.55, 14.0 + (1.4 if si % 2 == 0 else -1.4)),
				Vector3(1.4, 0.95, 0.35),
				ice,
				false,
				false,
				Vector3(16.0 if si % 2 == 0 else -18.0, 24.0 * float(si % 3 - 1), 14.0)
			)
		# E1(+4.0m) 跨中庭高位软木钢猫道（Z=14.0m，避开碎冰与青焰区，零软锁连通东西）
		_add_insulated_deck(grp, "ShatterBypassCatwalk_E1", Vector3(12.6, E1, 14.0), Vector2(15.2, 1.75), cork, 0.34)
		_add_railing(grp, "ShatterBypassCatwalk_RailN", Vector3(5.2, E1, 13.18), Vector3(19.8, E1, 13.18))
		_add_railing(grp, "ShatterBypassCatwalk_RailS", Vector3(5.2, E1, 14.82), Vector3(19.8, E1, 14.82))
