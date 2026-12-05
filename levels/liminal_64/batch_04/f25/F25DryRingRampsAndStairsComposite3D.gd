@tool
class_name F25DryRingRampsAndStairsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F25 · 地下玻璃水族馆（S02-09，24×36×16m）SA-05 组合构件：
## 1. 外圈石砌维护夹层常驻全干燥环形坡道（15°/23°）：南北两端 Z∈[1..5] 与 Z∈[31..35] 贯通 E-2(-8m)→E-1→E0→E1→E2(+8m)，配铸铁旋梯与铜扶手；
## 2. 水底观景隧洞至主展厅 20° 折返钢坡与防滑登岸坡；
## 3. 淡绿铜锈底框、水磨石浅亮中央干燥石砖带、铜质水尺刻度板、白瓷铭牌与 2300K 煤气壁灯；
## 4. 三变体（A_Canonical / B_FullFloodOpticW3 / C_DrainedShatteredTank），全量 F25Materials，真实碰撞（walkable 组）。

const F25MaterialsScript = preload("res://levels/liminal_64/batch_04/f25/F25Materials.gd")

@export_enum("A_Canonical", "B_FullFloodOpticW3", "C_DrainedShatteredTank")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 24.0
const AREA_L := 36.0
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
	root.name = "F25DryRingRampsAndStairsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_north_and_south_dry_ring_ramps(root)
	_build_side_dry_ring_corridors_and_spiral_stairs(root)
	_build_tunnel_to_hall_20deg_ramps_and_climbouts(root)
	_build_gauges_plaques_and_gas_sconces(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F25Materials，可走面入 walkable 组）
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


func _add_copper_railing(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	height: float = 1.02
) -> void:
	## 铸铁立柱 + 黄铜圆管扶手 + 淡绿铜锈底框挡边
	var iron := F25MaterialsScript.blackened_cast_iron()
	var brass := F25MaterialsScript.brass_pump_valve()
	var verdigris := F25MaterialsScript.verdigris_copper_trim()
	var seg_len := (p1 - p0).length()
	if seg_len < 0.15:
		return

	var posts := maxi(2, int(ceil(seg_len / 1.85)) + 1)
	for i: int in range(posts):
		var t := float(i) / float(posts - 1)
		var pt := p0.lerp(p1, t)
		_add_cyl(parent, "%s_Post_%d" % [node_name, i], pt + Vector3(0.0, height * 0.5, 0.0), 0.032, height, iron)

	_add_segment_cyl(parent, node_name + "_BrassTopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.034, brass)
	_add_segment_cyl(parent, node_name + "_MidBar", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.022, iron)
	_add_segment_cyl(parent, node_name + "_VerdigrisBase", p0 + Vector3(0.0, 0.11, 0.0), p1 + Vector3(0.0, 0.11, 0.0), 0.036, verdigris)


func _add_terrazzo_deck(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	girder_depth: float = 0.36
) -> void:
	## 水磨石地坪（walkable）+ 淡绿铜锈底框 + 中央浅亮干燥石砖带 + 22mm 磨白大理石止水槛
	var terrazzo := F25MaterialsScript.grey_terrazzo_floor()
	var marble := F25MaterialsScript.pale_marble_coping()
	var verdigris := F25MaterialsScript.verdigris_copper_trim()
	var iron := F25MaterialsScript.blackened_cast_iron()

	var thick := 0.24
	_add_box(
		parent,
		node_name + "_Deck",
		Vector3(center_top.x, center_top.y - thick * 0.5, center_top.z),
		Vector3(size_xz.x, thick, size_xz.y),
		terrazzo,
		true
	)
	# 浅亮中央干燥石砖带
	var strip_w := 0.44 if size_xz.x >= size_xz.y else minf(0.44, size_xz.x * 0.36)
	var strip_size := Vector3(size_xz.x - 0.16, 0.022, strip_w) if size_xz.x >= size_xz.y else Vector3(strip_w, 0.022, size_xz.y - 0.16)
	_add_box(parent, node_name + "_DryStoneStrip", Vector3(center_top.x, center_top.y + 0.011, center_top.z), strip_size, marble, false)

	# 淡绿铜锈底框
	_add_box(
		parent,
		node_name + "_VerdigrisFrame",
		Vector3(center_top.x, center_top.y - thick - 0.06, center_top.z),
		Vector3(size_xz.x + 0.06, 0.12, size_xz.y + 0.06),
		verdigris,
		false
	)
	# 22mm 磨白大理石台沿
	_add_box(
		parent,
		node_name + "_MarbleEdge",
		Vector3(center_top.x, center_top.y - 0.011, center_top.z),
		Vector3(size_xz.x + 0.04, 0.022, size_xz.y + 0.04),
		marble,
		false
	)
	if girder_depth > 0.05:
		var gy := center_top.y - thick - 0.12 - girder_depth * 0.5
		if size_xz.x >= size_xz.y:
			for sz: float in [-1.0, 1.0]:
				_add_box(parent, "%s_Beam_%s" % [node_name, "S" if sz > 0.0 else "N"], Vector3(center_top.x, gy, center_top.z + sz * maxf(0.14, size_xz.y * 0.5 - 0.16)), Vector3(size_xz.x, girder_depth, 0.16), iron, false)
		else:
			for sx: float in [-1.0, 1.0]:
				_add_box(parent, "%s_Beam_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(center_top.x + sx * maxf(0.14, size_xz.x * 0.5 - 0.16), gy, center_top.z), Vector3(0.16, girder_depth, size_xz.y), iron, false)


func _add_ramp_x(
	parent: Node3D,
	node_name: String,
	z_center: float,
	width_z: float,
	x_start: float,
	y_start: float,
	x_end: float,
	y_end: float,
	rail_north: bool = true,
	rail_south: bool = true
) -> void:
	## 沿 X 轴干燥环形坡道（15°/23°，walkable 平滑 Clip + 水磨石亮踩带 + 淡绿铜锈底框 + 玄武岩实心托墩）
	var terrazzo := F25MaterialsScript.grey_terrazzo_floor()
	var marble := F25MaterialsScript.pale_marble_coping()
	var verdigris := F25MaterialsScript.verdigris_copper_trim()
	var basalt := F25MaterialsScript.wet_basalt_grotto()

	var dx := x_end - x_start
	var dy := y_end - y_start
	var run := absf(dx)
	var slope_len := sqrt(run * run + dy * dy)
	var roll_rad := atan2(dy, dx)
	var roll_deg := rad_to_deg(roll_rad)
	var mid := Vector3((x_start + x_end) * 0.5, (y_start + y_end) * 0.5, z_center)
	var thick := 0.24
	var normal_down := Vector3(sin(roll_rad), -cos(roll_rad), 0.0)

	_add_box(parent, node_name + "_Slab", mid + normal_down * (thick * 0.5), Vector3(slope_len, thick, width_z), terrazzo, true, true, Vector3(0.0, 0.0, roll_deg))
	# 中央水磨石浅亮干燥石砖带
	_add_box(parent, node_name + "_DryStrip", mid - normal_down * 0.011, Vector3(slope_len - 0.16, 0.022, 0.42), marble, false, true, Vector3(0.0, 0.0, roll_deg))
	# 下嵌淡绿铜锈底框纵梁
	for sz: float in [-1.0, 1.0]:
		_add_box(
			parent,
			"%s_VerdigrisBeam_%s" % [node_name, "S" if sz > 0.0 else "N"],
			Vector3(mid.x, mid.y, z_center + sz * (width_z * 0.5 - 0.10)) + normal_down * (thick + 0.14),
			Vector3(slope_len, 0.28, 0.14),
			verdigris,
			false,
			true,
			Vector3(0.0, 0.0, roll_deg)
		)

	# 实心玄武岩支撑墙墩（落地至下层标高，杜绝悬空）
	var base_y := minf(y_start, y_end)
	for f_t: float in [0.33, 0.67]:
		var px := lerpf(x_start, x_end, f_t)
		var top_y := lerpf(y_start, y_end, f_t) - 0.36
		var h := maxf(0.4, top_y - base_y)
		_add_box(parent, "%s_BasaltPier_%d" % [node_name, int(f_t * 100.0)], Vector3(px, base_y + h * 0.5, z_center), Vector3(0.38, h, width_z - 0.14), basalt, false)

	if rail_north:
		_add_copper_railing(parent, node_name + "_RailN", Vector3(x_start, y_start, z_center - width_z * 0.5 + 0.06), Vector3(x_end, y_end, z_center - width_z * 0.5 + 0.06))
	if rail_south:
		_add_copper_railing(parent, node_name + "_RailS", Vector3(x_start, y_start, z_center + width_z * 0.5 - 0.06), Vector3(x_end, y_end, z_center + width_z * 0.5 - 0.06))


func _add_ramp_z(
	parent: Node3D,
	node_name: String,
	x_center: float,
	width_x: float,
	z_start: float,
	y_start: float,
	z_end: float,
	y_end: float,
	rail_west: bool = true,
	rail_east: bool = true
) -> void:
	## 沿 Z 轴倾斜的 20° 折返钢坡/防滑登岸坡（walkable 平滑 Clip + 浅亮干燥石砖带 + 铸铁纵梁）
	var terrazzo := F25MaterialsScript.grey_terrazzo_floor()
	var marble := F25MaterialsScript.pale_marble_coping()
	var iron := F25MaterialsScript.blackened_cast_iron()
	var verdigris := F25MaterialsScript.verdigris_copper_trim()

	var dz := z_end - z_start
	var dy := y_end - y_start
	var run := absf(dz)
	var slope_len := sqrt(run * run + dy * dy)
	var pitch_rad := -atan2(dy, dz)
	var pitch_deg := rad_to_deg(pitch_rad)
	var mid := Vector3(x_center, (y_start + y_end) * 0.5, (z_start + z_end) * 0.5)
	var thick := 0.22
	var normal_down := Vector3(0.0, -cos(pitch_rad), -sin(pitch_rad))

	_add_box(parent, node_name + "_Slab", mid + normal_down * (thick * 0.5), Vector3(width_x, thick, slope_len), terrazzo, true, true, Vector3(pitch_deg, 0.0, 0.0))
	_add_box(parent, node_name + "_DryStrip", mid - normal_down * 0.011, Vector3(0.40, 0.022, slope_len - 0.16), marble, false, true, Vector3(pitch_deg, 0.0, 0.0))
	for sx: float in [-1.0, 1.0]:
		_add_box(
			parent,
			"%s_IronStringer_%s" % [node_name, "E" if sx > 0.0 else "W"],
			Vector3(x_center + sx * (width_x * 0.5 - 0.10), mid.y, mid.z) + normal_down * (thick + 0.15),
			Vector3(0.14, 0.30, slope_len),
			iron,
			false,
			true,
			Vector3(pitch_deg, 0.0, 0.0)
		)
	# 防滑横肋（视觉增强）
	var rib_count := int(floor(slope_len / 0.65))
	for i: int in range(1, rib_count):
		var t := float(i) / float(rib_count)
		var rp := Vector3(x_center, lerpf(y_start, y_end, t), lerpf(z_start, z_end, t))
		_add_box(parent, "%s_SlipRib_%d" % [node_name, i], rp + Vector3(0.0, 0.008, 0.0), Vector3(width_x - 0.16, 0.016, 0.045), verdigris if (i % 3 == 0) else iron, false)

	var base_y := minf(y_start, y_end)
	for f_t: float in [0.35, 0.68]:
		var pz := lerpf(z_start, z_end, f_t)
		var py := lerpf(y_start, y_end, f_t) - 0.36
		var h := maxf(0.35, py - base_y)
		_add_box(parent, "%s_Support_%d" % [node_name, int(f_t * 100.0)], Vector3(x_center, base_y + h * 0.5, pz), Vector3(width_x - 0.22, h, 0.22), iron, false)

	if rail_west:
		_add_copper_railing(parent, node_name + "_RailW", Vector3(x_center - width_x * 0.5 + 0.06, y_start, z_start), Vector3(x_center - width_x * 0.5 + 0.06, y_end, z_end))
	if rail_east:
		_add_copper_railing(parent, node_name + "_RailE", Vector3(x_center + width_x * 0.5 - 0.06, y_start, z_start), Vector3(x_center + width_x * 0.5 - 0.06, y_end, z_end))


func _add_water_gauge_and_plaque(parent: Node3D, node_name: String, pos: Vector3, facing_z: float = 1.0) -> void:
	## 铜质水尺刻度板 + 白瓷铭牌 + 2300K 暗廊煤气壁灯
	var brass := F25MaterialsScript.brass_pump_valve()
	var marble := F25MaterialsScript.pale_marble_coping()
	var verdigris := F25MaterialsScript.verdigris_copper_trim()
	var glow := F25MaterialsScript.gallery_gas_sconce_glow()
	var iron := F25MaterialsScript.blackened_cast_iron()

	# 铜质水尺刻度板
	_add_box(parent, node_name + "_GaugeBack", pos + Vector3(-0.35, 1.35, 0.0), Vector3(0.24, 1.85, 0.05), verdigris, false)
	for ti: int in range(6):
		_add_box(parent, "%s_Tick_%d" % [node_name, ti], pos + Vector3(-0.35, 0.65 + float(ti) * 0.28, facing_z * 0.032), Vector3(0.18 if ti % 2 == 0 else 0.11, 0.03, 0.025), brass, false)

	# 白瓷铭牌（黄铜镶框）
	_add_box(parent, node_name + "_PlaqueFrame", pos + Vector3(0.28, 1.50, 0.0), Vector3(0.62, 0.38, 0.05), brass, false)
	_add_box(parent, node_name + "_PlaqueFace", pos + Vector3(0.28, 1.50, facing_z * 0.028), Vector3(0.54, 0.30, 0.02), marble, false)

	# 2300K 煤气壁灯
	_add_box(parent, node_name + "_SconceArm", pos + Vector3(0.0, 2.25, facing_z * 0.12), Vector3(0.08, 0.08, 0.24), iron, false)
	_add_box(parent, node_name + "_SconceGlow", pos + Vector3(0.0, 2.38, facing_z * 0.22), Vector3(0.20, 0.28, 0.20), glow, false, false)


# =============================================================================
# 1. 南北外圈石砌维护夹层全干燥环形坡道（15°/23°，E-2 → E2 全高贯通）
# =============================================================================

func _build_north_and_south_dry_ring_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "DryRingMasonryRamps_FullHeight"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var basalt := F25MaterialsScript.wet_basalt_grotto()

	# 北端 Z in [1.0..5.0]（外道 z=2.0，内道 z=4.0）；南端 Z in [31.0..35.0]（外道 z=34.0，内道 z=32.0）
	# 下两段（E-2->E-1->E0）采用 14.93°（run=15.0m, x: 4.5 <-> 19.5）；
	# 上两段（E0->E1->E2）采用 23.05°（run=9.4m, x: 4.5 <-> 13.9）。
	for end_idx: int in range(2):
		var is_north := (end_idx == 0)
		var tag := "NorthRing" if is_north else "SouthRing"
		var z_outer: float = 2.0 if is_north else 34.0
		var z_inner: float = 4.0 if is_north else 32.0
		var z_mid: float = 3.0 if is_north else 33.0
		var face_z: float = 1.0 if is_north else -1.0

		# E-2(-8m) 西端起点平台
		_add_terrazzo_deck(grp, "%s_Landing_Em2_W" % tag, Vector3(2.85, E_M2, z_mid), Vector2(3.3, 3.8), 0.0)
		# Flight 1: E-2(-8m) -> E-1(-4m)（14.93°，沿外道）
		_add_ramp_x(grp, "%s_Flight1_15Deg_Em2_Em1" % tag, z_outer, 1.55, 4.5, E_M2, 19.5, E_M1, true, true)
		# E-1(-4m) 东端折返平台（含玄武岩实心墙基座落地）
		_add_terrazzo_deck(grp, "%s_Landing_Em1_E" % tag, Vector3(21.15, E_M1, z_mid), Vector2(3.3, 3.8), 0.36)
		_add_box(grp, "%s_BasePier_Em1_E" % tag, Vector3(21.15, -6.2, z_mid), Vector3(3.1, 3.6, 3.6), basalt, false)

		# Flight 2: E-1(-4m) -> E0(0m)（14.93°，沿内道）
		_add_ramp_x(grp, "%s_Flight2_15Deg_Em1_E0" % tag, z_inner, 1.55, 19.5, E_M1, 4.5, E0, true, true)
		# E0(0m) 西端与东端贯通连廊平台
		_add_terrazzo_deck(grp, "%s_Landing_E0_W" % tag, Vector3(2.85, E0, z_mid), Vector2(3.3, 3.8), 0.36)
		_add_terrazzo_deck(grp, "%s_Landing_E0_E" % tag, Vector3(21.15, E0, z_mid), Vector2(3.3, 3.8), 0.36)

		# Flight 3: E0(0m) -> E1(+4m)（23.05°，沿外道 x: 4.5 -> 13.9）
		_add_ramp_x(grp, "%s_Flight3_23Deg_E0_E1" % tag, z_outer, 1.55, 4.5, E0, 13.9, E1, true, true)
		# E1(+4m) 中东折返平台（延伸至 x=22.8 对接东侧维护环廊）
		_add_terrazzo_deck(grp, "%s_Landing_E1_E" % tag, Vector3(18.35, E1, z_mid), Vector2(8.9, 3.8), 0.36)

		# Flight 4: E1(+4m) -> E2(+8m)（23.05°，沿内道 x: 13.9 -> 4.5）
		_add_ramp_x(grp, "%s_Flight4_23Deg_E1_E2" % tag, z_inner, 1.55, 13.9, E1, 4.5, E2, true, true)
		# E2(+8m) 顶层全宽干廊观景台（x: 1.2..22.8, z_outer）
		_add_terrazzo_deck(grp, "%s_TopGallery_E2" % tag, Vector3(12.0, E2, z_outer), Vector2(21.6, 1.8), 0.36)
		_add_copper_railing(
			grp,
			"%s_TopGallery_E2_Rail" % tag,
			Vector3(1.4, E2, z_outer + face_z * 0.84),
			Vector3(22.6, E2, z_outer + face_z * 0.84)
		)

		# 四角通高玄武岩维护柱（E-2 -> E2）
		for px: float in [1.35, 22.65]:
			_add_box(grp, "%s_CornerPier_%d" % [tag, int(px)], Vector3(px, 0.0, z_outer), Vector3(0.55, 16.0, 0.55), basalt, false)


# =============================================================================
# 2. 东西外圈干廊（E0 & E1）与南北角铸铁旋梯（配铜扶手）
# =============================================================================

func _build_side_dry_ring_corridors_and_spiral_stairs(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "SideDryCorridorsAndCastIronSpirals"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var iron := F25MaterialsScript.blackened_cast_iron()
	var brass := F25MaterialsScript.brass_pump_valve()
	var marble := F25MaterialsScript.pale_marble_coping()

	# 东西两侧外圈全干燥维护走廊（X in [1.0..2.8] 与 [21.2..23.0]，Z in [4.9..31.1]），闭环连接南北坡道
	for side: float in [-1.0, 1.0]:
		var tag := "West" if side < 0.0 else "East"
		var xc: float = 1.9 if side < 0.0 else 22.1
		var inner_x: float = 2.74 if side < 0.0 else 21.26

		for elev: float in [E0, E1]:
			var ltag := "E0" if elev < 2.0 else "E1"
			_add_terrazzo_deck(grp, "SideDryCorridor_%s_%s" % [tag, ltag], Vector3(xc, elev, 18.0), Vector2(1.8, 26.2), 0.34)
			_add_copper_railing(grp, "SideDryCorridor_%s_%s_Rail" % [tag, ltag], Vector3(inner_x, elev, 5.2), Vector3(inner_x, elev, 30.8))

		# 走廊外侧每 6.5m 铸铁承重柱（E-2 -> E1）
		for iz: int in range(5):
			var pz := 6.0 + float(iz) * 6.0
			_add_cyl(grp, "SideRingCol_%s_%d" % [tag, iz], Vector3(xc - side * 0.72, -2.0, pz), 0.14, 12.0, iron)

	# 两座全高铸铁旋梯（位于北西角 (2.6, z=3.2) 与南东角 (21.4, z=32.8)，贯通 E-2 -> E2，铜扶手）
	var spiral_centers: Array[Vector2] = [Vector2(2.6, 3.2), Vector2(21.4, 32.8)]
	for si: int in range(spiral_centers.size()):
		var sc := spiral_centers[si]
		var stag := "NW" if si == 0 else "SE"
		# 中央铸铁主轴柱
		_add_cyl(grp, "SpiralCore_%s" % stag, Vector3(sc.x, 0.0, sc.y), 0.16, 16.4, iron)
		# 32 级铸铁扇形踏板（每层 8 级，步高 0.5m，walkable 碰撞）+ 连续黄铜螺旋扶手
		var total_steps := 32
		var r_step := 0.92
		var prev_rail := Vector3.ZERO
		for k: int in range(total_steps):
			var y_k := E_M2 + float(k + 1) * 0.5
			var ang := float(k) * (TAU / 8.0)
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var step_pos := Vector3(sc.x, y_k - 0.05, sc.y) + dir * (r_step * 0.58)
			_add_box(grp, "SpiralTread_%s_%d" % [stag, k], step_pos, Vector3(0.95, 0.09, 0.42), iron, true, true, Vector3(0.0, -rad_to_deg(ang), 0.0))
			_add_box(grp, "SpiralLip_%s_%d" % [stag, k], step_pos + Vector3(0.0, 0.052, 0.0), Vector3(0.90, 0.018, 0.08), marble, false, true, Vector3(0.0, -rad_to_deg(ang), 0.0))

			var rail_pt := Vector3(sc.x, y_k + 0.95, sc.y) + dir * (r_step + 0.06)
			_add_cyl(grp, "SpiralBaluster_%s_%d" % [stag, k], rail_pt - Vector3(0.0, 0.48, 0.0), 0.022, 0.96, iron)
			if k > 0:
				_add_segment_cyl(grp, "SpiralBrassRail_%s_%d" % [stag, k], prev_rail, rail_pt, 0.032, brass)
			prev_rail = rail_pt


# =============================================================================
# 3. 水底观景隧洞至主展厅 20° 折返钢坡与防滑登岸坡
# =============================================================================

func _build_tunnel_to_hall_20deg_ramps_and_climbouts(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "TunnelToHallRampsAndClimbouts_20Deg"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var iron := F25MaterialsScript.blackened_cast_iron()
	var glass := F25MaterialsScript.thick_cast_glass()

	# 中央水底观景隧洞底板（E-1=-4.0m，X in [9.5..14.5], Z in [10.0..26.0]）及拱形观景玻璃顶框
	_add_terrazzo_deck(grp, "UnderwaterTunnel_FloorEm1", Vector3(12.0, E_M1, 18.0), Vector2(5.0, 16.0), 0.0)
	for iz: int in range(5):
		var az := 11.0 + float(iz) * 3.5
		for sx: float in [-2.45, 2.45]:
			_add_box(grp, "TunnelRibSide_%d_%s" % [iz, "E" if sx > 0.0 else "W"], Vector3(12.0 + sx, E_M1 + 1.6, az), Vector3(0.18, 3.2, 0.22), iron, false)
		_add_box(grp, "TunnelRibTop_%d" % iz, Vector3(12.0, E_M1 + 3.25, az), Vector3(5.08, 0.20, 0.22), iron, false)
	# 观景隧洞两侧厚浇铸玻璃（变体 C 破裂时不生成西侧中段整块玻璃）
	if variant_mode != 2:
		_add_box(grp, "TunnelGlass_West", Vector3(9.55, E_M1 + 1.6, 18.0), Vector3(0.08, 3.0, 15.2), glass, false, false)
		_add_box(grp, "TunnelGlass_East", Vector3(14.45, E_M1 + 1.6, 18.0), Vector3(0.08, 3.0, 15.2), glass, false, false)
	else:
		_add_box(grp, "TunnelGlass_EastIntact", Vector3(14.45, E_M1 + 1.6, 18.0), Vector3(0.08, 3.0, 15.2), glass, false, false)

	# 隧洞南北两端 E-1 过渡厅（连接东西两侧 20° 折返钢坡）
	_add_terrazzo_deck(grp, "TunnelPortal_NorthEm1", Vector3(12.0, E_M1, 9.0), Vector2(14.0, 2.4), 0.0)
	_add_terrazzo_deck(grp, "TunnelPortal_SouthEm1", Vector3(12.0, E_M1, 27.0), Vector2(14.0, 2.4), 0.0)

	# 四座 20° 折返钢坡（run=11.0m, dy=4.0m => 19.98° <= 20° <= 28°）：连接水底隧洞 E-1 至主展厅 E0 与南北干环
	_add_ramp_z(grp, "TunnelRamp_NW_20Deg", 5.8, 1.55, 16.5, E_M1, 5.5, E0, true, true)
	_add_ramp_z(grp, "TunnelRamp_NE_20Deg", 18.2, 1.55, 16.5, E_M1, 5.5, E0, true, true)
	_add_ramp_z(grp, "TunnelRamp_SW_20Deg", 5.8, 1.55, 19.5, E_M1, 30.5, E0, true, true)
	_add_ramp_z(grp, "TunnelRamp_SE_20Deg", 18.2, 1.55, 19.5, E_M1, 30.5, E0, true, true)

	# 主展厅 E0 防滑登岸坡（20°，从 -1.6m 涉水深处爬升至 E0=0.0m，run=4.4m => 19.98°，杜绝落水软锁）
	_add_ramp_z(grp, "HallClimbout_North_20Deg", 12.0, 1.8, 9.8, -1.6, 5.4, E0, true, true)
	_add_ramp_z(grp, "HallClimbout_South_20Deg", 12.0, 1.8, 26.2, -1.6, 30.6, E0, true, true)


# =============================================================================
# 4. 铜质水尺刻度板、白瓷铭牌与 2300K 煤气壁灯
# =============================================================================

func _build_gauges_plaques_and_gas_sconces(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "CopperGaugesPlaquesAndSconces"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	# 南北干环各标高转台与隧洞口布置铜质水尺、白瓷铭牌与煤气壁灯
	var markers: Array[Array] = [
		["North_E0", Vector3(3.2, E0, 1.15), 1.0],
		["North_E1", Vector3(18.0, E1, 1.15), 1.0],
		["North_E2", Vector3(12.0, E2, 1.15), 1.0],
		["South_E0", Vector3(20.8, E0, 34.85), -1.0],
		["South_E1", Vector3(18.0, E1, 34.85), -1.0],
		["South_E2", Vector3(12.0, E2, 34.85), -1.0],
		["Tunnel_North", Vector3(12.0, E_M1, 7.85), 1.0],
		["Tunnel_South", Vector3(12.0, E_M1, 28.15), -1.0],
	]
	for m: Array in markers:
		_add_water_gauge_and_plaque(grp, "Station_%s" % String(m[0]), m[1] as Vector3, float(m[2]))


# =============================================================================
# 5. 三变体专属构筑（B_FullFloodOpticW3 / C_DrainedShatteredTank）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	if variant_mode == 0:
		return

	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var iron := F25MaterialsScript.blackened_cast_iron()
	var brass := F25MaterialsScript.brass_pump_valve()
	var glass := F25MaterialsScript.thick_cast_glass()

	if variant_mode == 1:
		# B_FullFloodOpticW3：主展厅满水冷青水体（cast_shadow=false）+ 观景割边水密玻璃墙 + W3 黄铜水泵阀组
		var water := F25MaterialsScript.aquarium_deep_water()
		_add_box(grp, "FullFlood_MainTankWater", Vector3(12.0, -0.4, 18.0), Vector3(14.6, 5.2, 21.0), water, false, false)
		# 外圈干廊与水体之间的厚浇铸割边观景玻璃（确保外圈干环 100% 干燥可走）
		_add_box(grp, "FullFlood_BulkheadGlass_W", Vector3(3.0, E0 + 1.8, 18.0), Vector3(0.10, 3.6, 25.0), glass, false, false)
		_add_box(grp, "FullFlood_BulkheadGlass_E", Vector3(21.0, E0 + 1.8, 18.0), Vector3(0.10, 3.6, 25.0), glass, false, false)
		# W3(Z=18.0m) 东西干廊黄铜主水泵阀轮
		for sx: float in [-1.0, 1.0]:
			var vx := 2.65 if sx < 0.0 else 21.35
			_add_cyl(grp, "W3_PumpValve_%s" % ("W" if sx < 0.0 else "E"), Vector3(vx, E0 + 1.1, 18.0), 0.34, 0.08, brass, Vector3(0.0, 0.0, 90.0))

	elif variant_mode == 2:
		# C_DrainedShatteredTank：排空碎裂玻璃缸——溢流湿咸白盐霜地洼 + 倾斜碎裂厚玻璃片 + 干式应急铁栈桥
		var salt_puddle := F25MaterialsScript.salt_frost_puddle()
		_add_box(grp, "DrainedTank_SaltPuddle_Em1", Vector3(12.0, E_M1 + 0.02, 18.0), Vector3(13.0, 0.04, 18.0), salt_puddle, false)
		_add_box(grp, "DrainedTank_SaltPuddle_E0N", Vector3(12.0, E0 + 0.02, 6.2), Vector3(12.0, 0.04, 2.2), salt_puddle, false)
		# 碎裂浇铸玻璃残片（避开中线通道）
		for si: int in range(5):
			var sz := 12.5 + float(si) * 2.7
			_add_box(
				grp,
				"ShatteredGlassShard_%d" % si,
				Vector3(9.85 + (0.25 if si % 2 == 0 else -0.15), E_M1 + 0.72, sz),
				Vector3(0.08, 1.45, 1.35),
				glass,
				false,
				false,
				Vector3(12.0 if si % 2 == 0 else -14.0, 18.0 * float(si % 3 - 1), 22.0)
			)
		# 排空缸底干式架空应急铁格栅步道（walkable，跳过玻璃碎渣区）
		_add_box(grp, "ShatteredTank_EmergencyDuckboard", Vector3(12.0, E_M1 + 0.24, 18.0), Vector3(1.8, 0.16, 15.8), iron, true)
