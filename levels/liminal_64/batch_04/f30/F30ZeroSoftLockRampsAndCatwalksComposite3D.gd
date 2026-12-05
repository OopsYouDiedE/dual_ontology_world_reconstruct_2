@tool
class_name F30ZeroSoftLockRampsAndCatwalksComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F30 · 水库沉没村镇屋顶跳岛群（S09-05，Level 7，36×40×20m）SA-05 防软锁攀登坡道与屋顶跳桥复合体：
## 1. 半浸水 20° 回登木坡（间距 <= 8m）：于西南农舍、东南市政厅、西北磨坊水际布设 5 座 19.8° 半潜回登木坡；
## 2. 屋顶跳板桥与登脊木梯坡（20°）：连接 E0 平顶→E1 屋脊及西南农舍↔东南市政厅↔西北磨坊↔东北钟楼（跳口 <= 2.5m，视觉宽 0.55m / 碰撞 1.20m×0.50m）；
## 3. 东北钟楼外攀折返架（24°）：沿钟楼南/西外墙自 E1(+4m) 攀升至 E2(+8m) 坍塌阳台与 E3(+12m) 钟室环廊；
## 4. 西侧常驻无断口陆岸折返道（22°，X∈[1.2..3.2]）：自 E-1(-4m) 贯通 E0→E1→E2 直达 E3(+12m) 北侧大坝顶桥；
## 5. 三变体（A_CanonicalMoonlitFlood / B_HighWaterW3TowerBridge / C_DrainedVillageStreetW0），全量 F30Mats，精确碰撞（walkable 组）。

const F30Mats = preload("res://levels/liminal_64/batch_04/f30/F30Materials.gd")

@export_enum("A_CanonicalMoonlitFlood", "B_HighWaterW3TowerBridge", "C_DrainedVillageStreetW0")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 36.0
const AREA_L := 40.0
const E_BED := -8.0
const E_M1 := -4.0
const E0 := 0.0
const E1 := 4.0
const E2 := 8.0
const E3 := 12.0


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
	root.name = "F30ZeroSoftLockRampsAndCatwalksRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_west_embankment_22deg_route_and_north_dam(root)
	_build_submerged_20deg_water_climbout_ramps(root)
	_build_rooftop_ridge_ramps_and_plank_bridges(root)
	_build_ne_bell_tower_24deg_scaffold_and_belfry_ring(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F30Mats，可走面入 walkable 组）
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
	var timber := F30Mats.aged_timber_bridge()
	var iron := F30Mats.weathered_iron_hardware()
	var seg_len := (p1 - p0).length()
	if seg_len < 0.15:
		return
	var posts := maxi(2, int(ceil(seg_len / 1.9)) + 1)
	for i: int in range(posts):
		var t := float(i) / float(posts - 1)
		var pt := p0.lerp(p1, t)
		_add_box(parent, "%s_Post_%d" % [node_name, i], pt + Vector3(0.0, height * 0.5, 0.0), Vector3(0.08, height, 0.08), timber, false)
	_add_segment_cyl(parent, node_name + "_TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.036, timber)
	_add_segment_cyl(parent, node_name + "_MidRod", p0 + Vector3(0.0, height * 0.50, 0.0), p1 + Vector3(0.0, height * 0.50, 0.0), 0.020, iron)


func _add_deck(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	deck_mat: Material,
	beam_depth: float = 0.36
) -> void:
	var timber := F30Mats.aged_timber_bridge()
	var ridge := F30Mats.weathered_limestone_ridge()
	var thick := 0.24

	_add_box(parent, node_name + "_Deck", Vector3(center_top.x, center_top.y - thick * 0.5, center_top.z), Vector3(size_xz.x, thick, size_xz.y), deck_mat, true)
	# 风化泛白石灰岩高反差跳边压顶
	_add_box(parent, node_name + "_PaleCoping", Vector3(center_top.x, center_top.y - 0.014, center_top.z), Vector3(size_xz.x + 0.04, 0.028, size_xz.y + 0.04), ridge, false)
	if beam_depth > 0.05:
		var by := center_top.y - thick - beam_depth * 0.5
		if size_xz.x >= size_xz.y:
			for sz: float in [-1.0, 1.0]:
				_add_box(parent, "%s_Beam_%s" % [node_name, "S" if sz > 0.0 else "N"], Vector3(center_top.x, by, center_top.z + sz * maxf(0.14, size_xz.y * 0.5 - 0.16)), Vector3(size_xz.x, beam_depth, 0.18), timber, false)
		else:
			for sx: float in [-1.0, 1.0]:
				_add_box(parent, "%s_Beam_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(center_top.x + sx * maxf(0.14, size_xz.x * 0.5 - 0.16), by, center_top.z), Vector3(0.18, beam_depth, size_xz.y), timber, false)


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
	solid_stone_under: bool = false
) -> void:
	var timber := F30Mats.aged_timber_bridge()
	var ridge := F30Mats.weathered_limestone_ridge()
	var stone := F30Mats.wet_rubble_stone_wall()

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
		_add_box(parent, "%s_Stringer_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(x_center + sx * (width_x * 0.5 - 0.11), mid.y, mid.z) + normal_down * (thick + 0.16), Vector3(0.15, 0.32, slope_len), timber, false, true, Vector3(pitch_deg, 0.0, 0.0))
		_add_box(parent, "%s_PaleEdge_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(x_center + sx * (width_x * 0.5 - 0.03), mid.y, mid.z) - normal_down * 0.014, Vector3(0.06, 0.028, slope_len), ridge, false, true, Vector3(pitch_deg, 0.0, 0.0))

	# 防滑横木条（视觉增强，碰撞保持平滑 Clip）
	var rib_count := int(floor(slope_len / 0.58))
	for i: int in range(1, rib_count):
		var t := float(i) / float(rib_count)
		var rp := Vector3(x_center, lerpf(y_start, y_end, t), lerpf(z_start, z_end, t))
		_add_box(parent, "%s_Cleat_%d" % [node_name, i], rp + Vector3(0.0, 0.009, 0.0), Vector3(width_x - 0.16, 0.018, 0.055), ridge if (i % 4 == 0) else timber, false)

	var base_y := minf(y_start, y_end)
	if solid_stone_under:
		var segs := 5
		var seg_dz := run / float(segs)
		for i: int in range(segs):
			var t_mid := (float(i) + 0.5) / float(segs)
			var top_y := lerpf(y_start, y_end, t_mid) - 0.26
			var h := maxf(0.4, top_y - E_M1)
			_add_box(parent, "%s_StoneWall_%d" % [node_name, i], Vector3(x_center, E_M1 + h * 0.5, lerpf(z_start, z_end, t_mid)), Vector3(width_x - 0.06, h, seg_dz + 0.06), stone, false)
	else:
		for f_t: float in [0.33, 0.67]:
			var pz := lerpf(z_start, z_end, f_t)
			var py := lerpf(y_start, y_end, f_t) - 0.36
			var h := maxf(0.4, py - base_y)
			for sx: float in [-1.0, 1.0]:
				_add_box(parent, "%s_Post_%d_%s" % [node_name, int(f_t * 100.0), "E" if sx > 0.0 else "W"], Vector3(x_center + sx * (width_x * 0.5 - 0.14), base_y + h * 0.5, pz), Vector3(0.16, h, 0.16), timber, false)

	if rail_west:
		_add_timber_railing(parent, node_name + "_RailW", Vector3(x_center - width_x * 0.5 + 0.06, y_start, z_start), Vector3(x_center - width_x * 0.5 + 0.06, y_end, z_end))
	if rail_east:
		_add_timber_railing(parent, node_name + "_RailE", Vector3(x_center + width_x * 0.5 - 0.06, y_start, z_start), Vector3(x_center + width_x * 0.5 - 0.06, y_end, z_end))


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
	var timber := F30Mats.aged_timber_bridge()
	var ridge := F30Mats.weathered_limestone_ridge()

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
		_add_box(parent, "%s_Stringer_%s" % [node_name, "S" if sz > 0.0 else "N"], Vector3(mid.x, mid.y, z_center + sz * (width_z * 0.5 - 0.11)) + normal_down * (thick + 0.16), Vector3(slope_len, 0.32, 0.15), timber, false, true, Vector3(0.0, 0.0, roll_deg))
		_add_box(parent, "%s_PaleEdge_%s" % [node_name, "S" if sz > 0.0 else "N"], Vector3(mid.x, mid.y, z_center + sz * (width_z * 0.5 - 0.03)) - normal_down * 0.014, Vector3(slope_len, 0.028, 0.06), ridge, false, true, Vector3(0.0, 0.0, roll_deg))

	var base_y := minf(y_start, y_end)
	for f_t: float in [0.33, 0.67]:
		var px := lerpf(x_start, x_end, f_t)
		var py := lerpf(y_start, y_end, f_t) - 0.36
		var h := maxf(0.4, py - base_y)
		for sz: float in [-1.0, 1.0]:
			_add_box(parent, "%s_Post_%d_%s" % [node_name, int(f_t * 100.0), "S" if sz > 0.0 else "N"], Vector3(px, base_y + h * 0.5, z_center + sz * (width_z * 0.5 - 0.14)), Vector3(0.16, h, 0.16), timber, false)

	if rail_north:
		_add_timber_railing(parent, node_name + "_RailN", Vector3(x_start, y_start, z_center - width_z * 0.5 + 0.06), Vector3(x_end, y_end, z_center - width_z * 0.5 + 0.06))
	if rail_south:
		_add_timber_railing(parent, node_name + "_RailS", Vector3(x_start, y_start, z_center + width_z * 0.5 - 0.06), Vector3(x_end, y_end, z_center + width_z * 0.5 - 0.06))


func _add_rooftop_plank_bridge(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3
) -> void:
	## 跨屋顶跳板桥：视觉木板宽 0.55m，下附 1.20m × 0.50m 实心 walkable 碰撞盒（零踩空）
	var timber := F30Mats.aged_timber_bridge()
	var ridge := F30Mats.weathered_limestone_ridge()
	var iron := F30Mats.weathered_iron_hardware()

	var delta := p1 - p0
	var length := Vector2(delta.x, delta.z).length()
	if length < 0.2:
		return
	var mid := (p0 + p1) * 0.5
	var yaw_deg := rad_to_deg(atan2(delta.x, delta.z))

	# 视觉搭板：宽 0.55m × 厚 0.10m
	_add_box(parent, node_name + "_VisualPlank", Vector3(mid.x, mid.y - 0.05, mid.z), Vector3(0.55, 0.10, length), timber, false, true, Vector3(0.0, yaw_deg, 0.0))
	# 泛白石灰岩高反差跳边引导线
	_add_box(parent, node_name + "_PaleCenter", Vector3(mid.x, mid.y + 0.008, mid.z), Vector3(0.18, 0.016, length - 0.1), ridge, false, true, Vector3(0.0, yaw_deg, 0.0))
	# 桥下铁箍纵肋
	_add_box(parent, node_name + "_IronSpine", Vector3(mid.x, mid.y - 0.22, mid.z), Vector3(0.14, 0.24, length), iron, false, true, Vector3(0.0, yaw_deg, 0.0))

	# 精确下附 1.20m × 0.50m 实心碰撞盒（顶面齐平 mid.y）
	var body := StaticBody3D.new()
	body.name = node_name + "_SolidCol"
	body.position = Vector3(mid.x, mid.y - 0.25, mid.z)
	body.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	body.add_to_group("walkable")
	body.set_meta(GENERATED_META, true)
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(1.20, 0.50, length)
	shape.shape = box_shape
	body.add_child(shape)
	parent.add_child(body)


func _add_buoy_lantern_and_gauge(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var timber := F30Mats.aged_timber_bridge()
	var brass := F30Mats.brass_mooring_ring()
	var gauge := F30Mats.white_porcelain_water_gauge()
	var lantern := F30Mats.warm_lantern_glass()

	_add_cyl(parent, node_name + "_Post", pos + Vector3(0.0, 0.95, 0.0), 0.085, 1.9, timber)
	_add_cyl(parent, node_name + "_Ring", pos + Vector3(0.0, 0.55, 0.0), 0.13, 0.06, brass)
	_add_box(parent, node_name + "_Gauge", pos + Vector3(0.10, 0.72, 0.0), Vector3(0.05, 0.95, 0.22), gauge, false)
	_add_box(parent, node_name + "_Lantern", pos + Vector3(0.0, 2.06, 0.0), Vector3(0.22, 0.30, 0.22), lantern, false, false)


# =============================================================================
# 1. 西侧常驻无断口陆岸折返道（22°，X∈[1.2..3.2]）与北侧 E3(+12m) 大坝顶桥
# =============================================================================

func _build_west_embankment_22deg_route_and_north_dam(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "WestEmbankment22DegAndNorthDam"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var stone := F30Mats.wet_rubble_stone_wall()
	var cobble := F30Mats.mossy_cobble_street()
	var timber := F30Mats.aged_timber_bridge()

	# 西侧干石堤核心通道 X in [1.2..3.2]（中心 x = 2.2，宽 2.0m），单段 run=10.0m, dy=4.0m => 21.80° <= 22°
	# E-1(-4m) 南底起点台（Z: 36.0..39.0）
	_add_deck(grp, "WestEmbank_Landing_Em1", Vector3(2.2, E_M1, 37.5), Vector2(2.2, 3.0), cobble, 0.0)
	_add_box(grp, "WestEmbank_Base_Em1", Vector3(2.2, -6.12, 37.5), Vector3(2.2, 3.76, 3.0), stone, false)

	# Flight 1: E-1(-4m) -> E0(0m)，Z: 36.0 -> 26.0（21.80°，实心干石堤基座）
	_add_ramp_z(grp, "WestEmbank_F1_Em1_E0", 2.2, 2.0, 36.0, E_M1, 26.0, E0, cobble, false, true, true)
	# E0(0m) 平台（Z: 23.6..26.0，并向东支接西南农舍）
	_add_deck(grp, "WestEmbank_Landing_E0", Vector3(2.2, E0, 24.8), Vector2(2.2, 2.4), cobble, 0.36)

	# Flight 2: E0(0m) -> E1(+4m)，Z: 23.6 -> 13.6（21.80°）
	_add_ramp_z(grp, "WestEmbank_F2_E0_E1", 2.2, 2.0, 23.6, E0, 13.6, E1, cobble, false, true, true)
	# E1(+4m) 平台（Z: 11.4..13.6，与西北磨坊 E1 屋脊齐平衔接）
	_add_deck(grp, "WestEmbank_Landing_E1", Vector3(2.2, E1, 12.5), Vector2(2.2, 2.2), timber, 0.36)
	_add_rooftop_plank_bridge(grp, "WestEmbank_To_NWMill_E1", Vector3(3.3, E1, 12.5), Vector3(7.6, E1, 12.5))

	# Flight 3: E1(+4m) -> E2(+8m)，Z: 11.4 -> 1.4（21.80°）
	_add_ramp_z(grp, "WestEmbank_F3_E1_E2", 2.2, 2.0, 11.4, E1, 1.4, E2, timber, false, true, true)
	# E2(+8m) 北西折返台（Z: 0.4..3.2，净空 4m 转向南攀升 E2->E3）
	_add_deck(grp, "WestEmbank_Landing_E2", Vector3(2.2, E2, 1.8), Vector2(2.4, 2.8), timber, 0.38)

	# Flight 4: E2(+8m) -> E3(+12m)，Z: 3.2 -> 13.2（21.80°，凌空架于 E1->E2 上方净高 >= 4.0m）
	_add_ramp_z(grp, "WestEmbank_F4_E2_E3", 2.2, 2.0, 3.2, E2, 13.2, E3, timber, false, true, false)
	# E3(+12m) 西顶折返台 + 高架木栈道直抵北侧大坝顶桥（Z: 13.2 -> 2.0，x=2.2，净高 >= 4.0m）
	_add_deck(grp, "WestEmbank_Landing_E3_South", Vector3(2.2, E3, 14.2), Vector2(2.2, 2.2), timber, 0.36)
	_add_deck(grp, "WestEmbank_E3_ReturnWalk", Vector3(3.8, E3, 8.6), Vector2(1.8, 12.8), timber, 0.36)
	_add_timber_railing(grp, "WestEmbank_E3_ReturnRailE", Vector3(4.64, E3, 3.4), Vector3(4.64, E3, 14.8))

	# 北侧大坝顶桥（Z = 2.0m, Y = E3 = +12.0m, X in [1.2..31.0]，宽 2.6m，直连西陆岸折返道与东北钟楼 E3 钟室环廊）
	_add_deck(grp, "NorthDamTopBridge_E3", Vector3(16.1, E3, 2.0), Vector2(29.8, 2.6), cobble, 0.48)
	_add_timber_railing(grp, "NorthDam_RailS_W", Vector3(4.8, E3, 3.24), Vector3(22.2, E3, 3.24))
	_add_timber_railing(grp, "NorthDam_RailN", Vector3(1.4, E3, 0.76), Vector3(30.8, E3, 0.76))
	# 大坝桥下实心乱石桥墩（落地至 E_BED=-8m）
	for px: float in [6.0, 14.0, 22.0, 30.0]:
		_add_box(grp, "NorthDamPier_%d" % int(px), Vector3(px, 1.75, 2.0), Vector3(1.4, 19.5, 2.2), stone, false)


# =============================================================================
# 2. 半浸水 20° 回登木坡（间距 <= 8m，落水游动 <= 8m 必可重登 E0）
# =============================================================================

func _build_submerged_20deg_water_climbout_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "Submerged20DegWaterClimboutRamps"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var timber := F30Mats.aged_timber_bridge()
	var stone := F30Mats.wet_rubble_stone_wall()

	# dy = 1.80m (y: -1.80 -> 0.0), run = 5.0m => atan(1.80 / 5.0) = 19.80° <= 20° <= 28°
	# 1) 西南农舍 E0 水际平台 + 西/东双侧半浸水回登木坡
	_add_deck(grp, "SWFarmhouse_E0_Deck", Vector3(11.0, E0, 29.0), Vector2(7.0, 7.0), stone, 0.0)
	_add_ramp_z(grp, "WaterClimbout_SW_West", 6.8, 1.55, 23.8, -1.80, 28.8, E0, timber, false, true, false)
	_add_ramp_z(grp, "WaterClimbout_SW_East", 15.2, 1.55, 23.8, -1.80, 28.8, E0, timber, true, false, false)
	_add_buoy_lantern_and_gauge(grp, "Buoy_SW", Vector3(15.2, E0, 28.8))

	# 2) 东南市政厅 E0 水际平台 + 西侧半浸水回登木坡
	_add_deck(grp, "SETownHall_E0_Deck", Vector3(26.0, E0, 29.0), Vector2(8.0, 7.0), stone, 0.0)
	_add_ramp_z(grp, "WaterClimbout_SE_West", 21.2, 1.55, 23.8, -1.80, 28.8, E0, timber, false, true, false)
	_add_buoy_lantern_and_gauge(grp, "Buoy_SE", Vector3(21.2, E0, 28.8))

	# 3) 西北磨坊 E0 水际平台 + 南/东双侧半浸水回登木坡
	_add_deck(grp, "NWMill_E0_Deck", Vector3(11.0, E0, 12.0), Vector2(7.0, 7.0), stone, 0.0)
	_add_ramp_z(grp, "WaterClimbout_NW_South", 11.0, 1.60, 20.8, -1.80, 15.8, E0, timber, true, true, false)
	_add_ramp_z(grp, "WaterClimbout_NW_East", 15.2, 1.55, 17.0, -1.80, 12.0, E0, timber, true, false, false)
	_add_buoy_lantern_and_gauge(grp, "Buoy_NW", Vector3(15.2, E0, 12.0))


# =============================================================================
# 3. 屋顶登脊木梯坡（20°）与跨屋跳板桥（视觉 0.55m / 碰撞 1.20m×0.50m，跳口 <= 2.5m）
# =============================================================================

func _build_rooftop_ridge_ramps_and_plank_bridges(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "RooftopRidgeRampsAndPlankBridges"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var slate := F30Mats.rain_slate_roof_tile()
	var timber := F30Mats.aged_timber_bridge()
	var stone := F30Mats.wet_rubble_stone_wall()

	# 三座屋顶 E1(+4.0m) 屋脊平台
	_add_deck(grp, "SWFarmhouse_E1_Ridge", Vector3(11.0, E1, 29.0), Vector2(6.4, 5.2), slate, 0.34)
	_add_deck(grp, "SETownHall_E1_Ridge", Vector3(26.0, E1, 29.0), Vector2(7.2, 5.2), slate, 0.34)
	_add_deck(grp, "NWMill_E1_Ridge", Vector3(11.0, E1, 12.0), Vector2(6.4, 5.2), slate, 0.34)

	# 3 座 E0(0m) -> E1(+4m) 登脊木梯坡（run = 11.0m, dy = 4.0m => 19.98° <= 20° <= 28°）
	_add_ramp_z(grp, "RidgeRamp_SW_E0_E1", 8.8, 1.45, 36.2, E0, 25.2, E1, timber, true, false, false)
	_add_ramp_z(grp, "RidgeRamp_SE_E0_E1", 28.4, 1.45, 36.2, E0, 25.2, E1, timber, false, true, false)
	_add_ramp_z(grp, "RidgeRamp_NW_E0_E1", 8.8, 1.45, 22.8, E0, 11.8, E1, timber, true, false, false)

	# 跨屋顶跳板桥（视觉 0.55m，下附 1.20m × 0.50m 实心碰撞盒，每处跳口 <= 2.0m <= 2.5m）：
	# A. 西南农舍 ↔ 东南市政厅（Z=29.0, X: 14.2..22.4，中央设烟囱石墩 X=18.3，留 1.8m 跳口）
	_add_deck(grp, "MidPier_SW_SE_Chimney", Vector3(18.3, E1, 29.0), Vector2(1.8, 1.8), stone, 0.0)
	_add_box(grp, "MidPier_SW_SE_Shaft", Vector3(18.3, -2.12, 29.0), Vector3(1.7, 11.76, 1.7), stone, false)
	_add_rooftop_plank_bridge(grp, "RoofPlank_SW_To_Chimney", Vector3(14.1, E1, 29.0), Vector3(17.4, E1, 29.0))
	_add_rooftop_plank_bridge(grp, "RoofPlank_Chimney_To_SE", Vector3(19.2, E1, 29.0), Vector3(22.5, E1, 29.0))

	# B. 西南农舍 ↔ 西北磨坊（X=11.0, Z: 14.6..26.4，中央设山墙石墩 Z=20.5，留 1.9m 跳口）
	_add_deck(grp, "MidPier_SW_NW_Gable", Vector3(11.0, E1, 20.5), Vector2(1.8, 1.8), stone, 0.0)
	_add_box(grp, "MidPier_SW_NW_Shaft", Vector3(11.0, -2.12, 20.5), Vector3(1.7, 11.76, 1.7), stone, false)
	_add_rooftop_plank_bridge(grp, "RoofPlank_NW_To_Gable", Vector3(11.0, E1, 14.5), Vector3(11.0, E1, 18.6))
	_add_rooftop_plank_bridge(grp, "RoofPlank_Gable_To_SW", Vector3(11.0, E1, 21.4), Vector3(11.0, E1, 26.5))

	# C. 西北磨坊 ↔ 东北钟楼 E1 入口（Z=12.0, X: 14.2..22.4，中央木桩石墩 X=18.3）
	_add_deck(grp, "MidPier_NW_NE_Tower", Vector3(18.3, E1, 12.0), Vector2(1.8, 1.8), stone, 0.0)
	_add_box(grp, "MidPier_NW_NE_Shaft", Vector3(18.3, -2.12, 12.0), Vector3(1.7, 11.76, 1.7), stone, false)
	_add_rooftop_plank_bridge(grp, "RoofPlank_NW_To_MidTower", Vector3(14.1, E1, 12.0), Vector3(17.4, E1, 12.0))
	_add_rooftop_plank_bridge(grp, "RoofPlank_MidTower_To_NE", Vector3(19.2, E1, 12.0), Vector3(22.4, E1, 12.0))


# =============================================================================
# 4. 东北钟楼外攀折返架（24°，E1 → E2 坍塌阳台 → E3 钟室环廊）
# =============================================================================

func _build_ne_bell_tower_24deg_scaffold_and_belfry_ring(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "NEBellTower24DegScaffoldAndBelfry"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var timber := F30Mats.aged_timber_bridge()
	var stone := F30Mats.wet_rubble_stone_wall()
	var brass := F30Mats.brass_mooring_ring()
	var mirror := F30Mats.flood_beacon_mirror()
	var iron := F30Mats.weathered_iron_hardware()

	# 东北钟楼主体范围 X in [23.5..29.5], Z in [8.5..14.5]
	# E1(+4.0m) 钟楼西南起攀台
	_add_deck(grp, "BellTower_E1_EntryPad", Vector3(22.4, E1, 14.8), Vector2(2.4, 3.6), timber, 0.34)

	# 第 1 跑（23.96° <= 24°）：沿钟楼南外墙（z = 15.6），x: 22.4 (E1=+4m) -> 31.4 (E2=+8m)（run = 9.0m）
	_add_ramp_x(grp, "BellTower_Scaffold_E1_E2", 15.6, 1.45, 22.4, E1, 31.4, E2, timber, false, true)
	# E2(+8.0m) 东南折返台 + 钟楼南侧坍塌缺口阳台（x: 22.2..31.8, z: 14.6..16.8）
	_add_deck(grp, "BellTower_E2_CollapsedBalcony", Vector3(27.0, E2, 15.6), Vector2(9.6, 2.2), stone, 0.38)
	_add_timber_railing(grp, "BellTower_E2_BalconyRail", Vector3(23.8, E2, 16.62), Vector3(31.4, E2, 16.62))

	# 第 2 跑（23.96° <= 24°）：沿钟楼西外墙（x = 22.4），z: 15.4 (E2=+8m) -> 6.4 (E3=+12m)（run = 9.0m）
	_add_ramp_z(grp, "BellTower_Scaffold_E2_E3", 22.4, 1.45, 15.4, E2, 6.4, E3, timber, true, false, false)

	# E3(+12.0m) 钟室四向环廊（X in [21.8..31.2], Z in [6.0..16.2]，直接与北侧大坝顶桥 Z=2.0 连桥接通）
	_add_deck(grp, "BelfryRing_North", Vector3(26.5, E3, 7.2), Vector2(9.4, 2.0), timber, 0.36)
	_add_deck(grp, "BelfryRing_South", Vector3(26.5, E3, 15.4), Vector2(9.4, 1.8), timber, 0.36)
	_add_deck(grp, "BelfryRing_West", Vector3(22.6, E3, 11.3), Vector2(1.8, 6.4), timber, 0.36)
	_add_deck(grp, "BelfryRing_East", Vector3(30.4, E3, 11.3), Vector2(1.8, 6.4), timber, 0.36)
	# 连接钟室环廊北廊（Z=6.2）至北侧大坝顶桥（Z=3.3）
	_add_deck(grp, "BelfryToDam_Bridge_E3", Vector3(26.5, E3, 4.75), Vector2(2.6, 3.1), timber, 0.36)

	# 钟室环廊外缘护栏
	_add_timber_railing(grp, "BelfryRail_S", Vector3(22.0, E3, 16.22), Vector3(31.0, E3, 16.22))
	_add_timber_railing(grp, "BelfryRail_E", Vector3(31.22, E3, 6.4), Vector3(31.22, E3, 16.2))
	_add_timber_railing(grp, "BelfryRail_W", Vector3(21.78, E3, 6.4), Vector3(21.78, E3, 16.2))

	# 钟室铜钟与浮标反光镜银铜面
	_add_cyl(grp, "Belfry_BrassBell", Vector3(26.5, E3 + 2.2, 11.5), 0.72, 1.25, brass)
	_add_box(grp, "Belfry_MirrorBeacon", Vector3(26.5, E3 + 3.4, 11.5), Vector3(0.95, 0.95, 0.16), mirror, false)
	# 脚手架通高落地铁箍立柱
	for pt: Vector2 in [Vector2(21.8, 15.6), Vector2(31.4, 15.6), Vector2(21.8, 6.4)]:
		_add_box(grp, "BellScaffoldCol_%d_%d" % [int(pt.x), int(pt.y)], Vector3(pt.x, 4.0, pt.y), Vector3(0.22, 16.0, 0.22), iron, false)


# =============================================================================
# 5. 三变体专属构筑（A_CanonicalMoonlitFlood / B_HighWaterW3TowerBridge / C_DrainedVillageStreetW0）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var water := F30Mats.dark_cyan_reservoir_water()
	var timber := F30Mats.aged_timber_bridge()
	var cobble := F30Mats.mossy_cobble_street()
	var brass := F30Mats.brass_mooring_ring()

	if variant_mode == 0:
		# A_CanonicalMoonlitFlood：月光照耀的深黑冷青水库水面（Y=-0.35m，cast_shadow=false）
		_add_box(grp, "MoonlitReservoirWater", Vector3(19.5, -0.35, 21.5), Vector3(32.5, 0.08, 36.5), water, false, false)

	elif variant_mode == 1:
		# B_HighWaterW3TowerBridge：高水位 W3（Y=+2.8m）+ E2(+8.0m) 高位应急塔桥（连接西陆岸与东北钟楼 E2 阳台）
		_add_box(grp, "HighWaterW3_Surface", Vector3(19.5, 2.8, 21.5), Vector3(32.5, 0.08, 36.5), water, false, false)
		_add_deck(grp, "HighWaterW3_E2TowerBridge", Vector3(12.8, E2, 15.6), Vector2(19.6, 1.85), timber, 0.42)
		_add_timber_railing(grp, "HighWaterW3_BridgeRailN", Vector3(3.4, E2, 14.74), Vector3(22.2, E2, 14.74))
		_add_timber_railing(grp, "HighWaterW3_BridgeRailS", Vector3(3.4, E2, 16.46), Vector3(22.2, E2, 16.46))
		_add_buoy_lantern_and_gauge(grp, "HighWaterW3_LampMid", Vector3(12.8, E2, 14.8))

	elif variant_mode == 2:
		# C_DrainedVillageStreetW0：排干水库露出 E-1(-4.0m) 苔藓石板村街十字主干道 + 洪水纪念铜碑
		_add_box(grp, "DrainedStreet_EW", Vector3(18.0, E_M1 - 0.15, 20.5), Vector3(30.0, 0.30, 5.2), cobble, true)
		_add_box(grp, "DrainedStreet_NS", Vector3(18.3, E_M1 - 0.15, 21.5), Vector3(4.8, 0.30, 28.0), cobble, true)
		# 十字街口洪水纪念黄铜碑
		_add_box(grp, "FloodMemorial_Plinth", Vector3(18.3, E_M1 + 0.45, 20.5), Vector3(1.4, 0.9, 1.4), F30Mats.wet_rubble_stone_wall(), false)
		_add_box(grp, "FloodMemorial_BrassStele", Vector3(18.3, E_M1 + 1.65, 20.5), Vector3(0.75, 1.6, 0.24), brass, false)
