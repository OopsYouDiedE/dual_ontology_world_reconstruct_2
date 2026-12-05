@tool
class_name F24CliffRampsAndAuxBridgeComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F24 · 峡谷铁索吊桥与输水压力管（S10-05，16×48×24m）SA-05 组合构件：
## 1. 压力管伴行 27° 贴崖检修坡（严格 26.85° <= 28°）：紧贴南侧压力管与两端锚碇石塔贯通 E-1(-4m)→E0→E1→E2→E3(+12m)；
## 2. 两岸锚碇石塔旋坡与 E0(0m) 下层副索桥（单桥断裂零软锁）；
## 3. 主吊桥两端 20° 垂度过渡坡与压力管顶每 4m 滑车标桩及格栅通道；
## 4. 三变体（A_Canonical / B_PressurizedH1C3 / C_RupturedWaterCurtain），全量 F24Materials，真实碰撞（walkable 组）。

const F24MaterialsScript = preload("res://levels/liminal_64/batch_03/f24/F24Materials.gd")

@export_enum("A_Canonical", "B_PressurizedH1C3", "C_RupturedWaterCurtain")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 16.0
const AREA_L := 48.0
const E_CHASM := -8.0
const E_M1 := -4.0
const E0 := 0.0
const E1 := 4.0
const E2 := 8.0
const E3 := 12.0

const BRIDGE_X := 5.5
const PIPE_X := 11.2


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
	root.name = "F24CliffRampsAndAuxBridgeRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_anchor_tower_and_penstock_27deg_ramps(root)
	_build_lower_aux_cable_bridge_e0(root)
	_build_main_bridge_20deg_sag_ramps(root)
	_build_penstock_top_grating_and_4m_trolley_posts(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F24Materials，可走面入 walkable 组）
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


func _add_steel_railing(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	height: float = 1.05
) -> void:
	var cable := F24MaterialsScript.black_steel_cable_and_pipe()
	var tread := F24MaterialsScript.brushed_steel_tread()
	var seg_len := (p1 - p0).length()
	if seg_len < 0.15:
		return

	var posts := maxi(2, int(ceil(seg_len / 1.9)) + 1)
	for i: int in range(posts):
		var t := float(i) / float(posts - 1)
		var pt := p0.lerp(p1, t)
		_add_box(parent, "%s_Post_%d" % [node_name, i], pt + Vector3(0.0, height * 0.5, 0.0), Vector3(0.065, height, 0.065), cable, false)

	_add_segment_cyl(parent, node_name + "_TopBar", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.032, tread)
	_add_segment_cyl(parent, node_name + "_MidCable", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.020, cable)
	_add_segment_cyl(parent, node_name + "_LowCable", p0 + Vector3(0.0, height * 0.22, 0.0), p1 + Vector3(0.0, height * 0.22, 0.0), 0.018, cable)


func _add_steel_deck(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	deck_mat: Material,
	deck_thick: float = 0.22,
	girder_depth: float = 0.38
) -> void:
	var steel := F24MaterialsScript.black_steel_cable_and_pipe()
	var tread := F24MaterialsScript.brushed_steel_tread()

	_add_box(
		parent,
		node_name + "_Deck",
		Vector3(center_top.x, center_top.y - deck_thick * 0.5, center_top.z),
		Vector3(size_xz.x, deck_thick, size_xz.y),
		deck_mat,
		true
	)
	if girder_depth > 0.05:
		var gy := center_top.y - deck_thick - girder_depth * 0.5
		if size_xz.x >= size_xz.y:
			for sz: float in [-1.0, 1.0]:
				_add_box(
					parent,
					"%s_Girder_%s" % [node_name, "S" if sz > 0.0 else "N"],
					Vector3(center_top.x, gy, center_top.z + sz * maxf(0.14, size_xz.y * 0.5 - 0.16)),
					Vector3(size_xz.x, girder_depth, 0.16),
					steel,
					false
				)
		else:
			for sx: float in [-1.0, 1.0]:
				_add_box(
					parent,
					"%s_Girder_%s" % [node_name, "E" if sx > 0.0 else "W"],
					Vector3(center_top.x + sx * maxf(0.14, size_xz.x * 0.5 - 0.16), gy, center_top.z),
					Vector3(0.16, girder_depth, size_xz.y),
					steel,
					false
				)
	# 30mm 拉丝亮钢踏沿
	_add_box(
		parent,
		node_name + "_BrightEdge",
		Vector3(center_top.x, center_top.y - 0.015, center_top.z),
		Vector3(size_xz.x + 0.04, 0.030, size_xz.y + 0.04),
		tread,
		false
	)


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
	## 沿 X 轴攀升的 27° 贴崖钢检修坡（walkable 平滑 Clip + 30mm 拉丝亮钢踏沿 + 深青花岗岩实心支撑墩）
	var steel := F24MaterialsScript.black_steel_cable_and_pipe()
	var plank := F24MaterialsScript.grey_plank_and_pier()
	var tread := F24MaterialsScript.brushed_steel_tread()
	var granite := F24MaterialsScript.deep_blue_granite_cliff()

	var dx := x_end - x_start
	var dy := y_end - y_start
	var run := absf(dx)
	var slope_len := sqrt(run * run + dy * dy)
	var roll_rad := atan2(dy, dx)
	var roll_deg := rad_to_deg(roll_rad)
	var mid := Vector3((x_start + x_end) * 0.5, (y_start + y_end) * 0.5, z_center)
	var thick := 0.24
	var normal_down := Vector3(sin(roll_rad), -cos(roll_rad), 0.0)

	# 主坡面（walkable）
	_add_box(
		parent,
		node_name + "_Slab",
		mid + normal_down * (thick * 0.5),
		Vector3(slope_len, thick, width_z),
		plank,
		true,
		true,
		Vector3(0.0, 0.0, roll_deg)
	)
	# 双侧钢纵梁与 30mm 亮钢踏沿
	for sz: float in [-1.0, 1.0]:
		_add_box(
			parent,
			"%s_Stringer_%s" % [node_name, "S" if sz > 0.0 else "N"],
			Vector3(mid.x, mid.y, z_center + sz * (width_z * 0.5 - 0.10)) + normal_down * (thick + 0.16),
			Vector3(slope_len, 0.32, 0.14),
			steel,
			false,
			true,
			Vector3(0.0, 0.0, roll_deg)
		)
		_add_box(
			parent,
			"%s_BrightEdge_%s" % [node_name, "S" if sz > 0.0 else "N"],
			Vector3(mid.x, mid.y, z_center + sz * (width_z * 0.5 - 0.025)) - normal_down * 0.015,
			Vector3(slope_len, 0.030, 0.05),
			tread,
			false,
			true,
			Vector3(0.0, 0.0, roll_deg)
		)

	# 亮钢防滑横踏肋（纯视觉）
	var rib_count := int(floor(slope_len / 0.60))
	for i: int in range(1, rib_count):
		var t := float(i) / float(rib_count)
		var rp := Vector3(lerpf(x_start, x_end, t), lerpf(y_start, y_end, t), z_center)
		_add_box(
			parent,
			"%s_TreadRib_%d" % [node_name, i],
			rp + Vector3(0.0, 0.010, 0.0),
			Vector3(0.05, 0.020, width_z - 0.16),
			tread if (i % 3 == 0) else steel,
			false
		)

	# 下方花岗岩/钢支柱实心传力支撑（避免悬浮）
	var base_y := minf(y_start, y_end) - 0.4
	for f_t: float in [0.30, 0.70]:
		var px := lerpf(x_start, x_end, f_t)
		var top_y := lerpf(y_start, y_end, f_t) - 0.40
		var col_h := maxf(0.5, top_y - base_y)
		_add_box(
			parent,
			"%s_Pier_%d" % [node_name, int(f_t * 100.0)],
			Vector3(px, base_y + col_h * 0.5, z_center),
			Vector3(0.32, col_h, width_z - 0.18),
			granite,
			false
		)

	if rail_north:
		_add_steel_railing(
			parent,
			node_name + "_RailN",
			Vector3(x_start, y_start, z_center - width_z * 0.5 + 0.05),
			Vector3(x_end, y_end, z_center - width_z * 0.5 + 0.05)
		)
	if rail_south:
		_add_steel_railing(
			parent,
			node_name + "_RailS",
			Vector3(x_start, y_start, z_center + width_z * 0.5 - 0.05),
			Vector3(x_end, y_end, z_center + width_z * 0.5 - 0.05)
		)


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
	## 沿 Z 轴倾斜的 20° 垂度过渡坡（walkable 平滑 Clip + 30mm 亮钢踏沿 + 钢桁托梁）
	var steel := F24MaterialsScript.black_steel_cable_and_pipe()
	var plank := F24MaterialsScript.grey_plank_and_pier()
	var tread := F24MaterialsScript.brushed_steel_tread()

	var dz := z_end - z_start
	var dy := y_end - y_start
	var run := absf(dz)
	var slope_len := sqrt(run * run + dy * dy)
	var pitch_rad := -atan2(dy, dz)
	var pitch_deg := rad_to_deg(pitch_rad)
	var mid := Vector3(x_center, (y_start + y_end) * 0.5, (z_start + z_end) * 0.5)
	var thick := 0.22
	var normal_down := Vector3(0.0, -cos(pitch_rad), -sin(pitch_rad))

	_add_box(
		parent,
		node_name + "_Slab",
		mid + normal_down * (thick * 0.5),
		Vector3(width_x, thick, slope_len),
		plank,
		true,
		true,
		Vector3(pitch_deg, 0.0, 0.0)
	)
	for sx: float in [-1.0, 1.0]:
		_add_box(
			parent,
			"%s_Stringer_%s" % [node_name, "E" if sx > 0.0 else "W"],
			Vector3(x_center + sx * (width_x * 0.5 - 0.12), mid.y, mid.z) + normal_down * (thick + 0.18),
			Vector3(0.16, 0.36, slope_len),
			steel,
			false,
			true,
			Vector3(pitch_deg, 0.0, 0.0)
		)
		_add_box(
			parent,
			"%s_BrightEdge_%s" % [node_name, "E" if sx > 0.0 else "W"],
			Vector3(x_center + sx * (width_x * 0.5 - 0.025), mid.y, mid.z) - normal_down * 0.015,
			Vector3(0.05, 0.030, slope_len),
			tread,
			false,
			true,
			Vector3(pitch_deg, 0.0, 0.0)
		)

	if rail_west:
		_add_steel_railing(
			parent,
			node_name + "_RailW",
			Vector3(x_center - width_x * 0.5 + 0.05, y_start, z_start),
			Vector3(x_center - width_x * 0.5 + 0.05, y_end, z_end)
		)
	if rail_east:
		_add_steel_railing(
			parent,
			node_name + "_RailE",
			Vector3(x_center + width_x * 0.5 - 0.05, y_start, z_start),
			Vector3(x_center + width_x * 0.5 - 0.05, y_end, z_end)
		)


func _add_anchor_gaslamp(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var steel := F24MaterialsScript.black_steel_cable_and_pipe()
	var brass := F24MaterialsScript.brass_relief_valve()
	var glow := F24MaterialsScript.anchor_gaslamp_glow()
	_add_cyl(parent, node_name + "_Post", pos + Vector3(0.0, 1.05, 0.0), 0.075, 2.1, steel)
	_add_cyl(parent, node_name + "_Ring", pos + Vector3(0.0, 2.12, 0.0), 0.11, 0.08, brass)
	_add_box(parent, node_name + "_Lantern", pos + Vector3(0.0, 2.34, 0.0), Vector3(0.24, 0.34, 0.24), glow, false, false)


# =============================================================================
# 1. 压力管伴行 27° 贴崖检修坡 + 两岸锚碇石塔旋坡（E-1 → E0 → E1 → E2 → E3）
# =============================================================================

func _build_anchor_tower_and_penstock_27deg_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "CliffRampsAndAnchorTowerSpirals_27Deg"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var plank := F24MaterialsScript.grey_plank_and_pier()
	var granite := F24MaterialsScript.deep_blue_granite_cliff()
	var brass := F24MaterialsScript.brass_relief_valve()
	var stain := F24MaterialsScript.verdigris_alkali_stain()

	# 单段 run = 7.90m, dy = 4.0m => atan(4.0 / 7.90) = 26.85° (严格 <= 27° <= 28°)
	# 两岸对称构筑：北岸 Z in [1.2..9.6]（锚碇石塔旋坡），南岸 Z in [38.4..46.8]（压力管伴行贴崖检修坡）
	for end_idx: int in range(2):
		var is_north := (end_idx == 0)
		var tag := "NorthTower" if is_north else "SouthCliff"
		var dir_out: float = -1.0 if is_north else 1.0
		var z_base: float = 8.8 if is_north else 39.2

		# 四段连续折返旋坡（E-1 -> E0 -> E1 -> E2 -> E3）
		var z_f1 := z_base
		var z_f2 := z_base + dir_out * 2.1
		var z_f3 := z_base + dir_out * 4.2
		var z_f4 := z_base + dir_out * 6.3

		# E-1(-4.0m) 底部起点岩台（实心落地至 E_CHASM=-8m）
		_add_steel_deck(grp, "%s_Landing_Em1" % tag, Vector3(4.5, E_M1, z_f1), Vector2(2.6, 2.2), plank, 0.26, 0.0)
		_add_box(grp, "%s_Em1Base" % tag, Vector3(4.5, -6.13, z_f1), Vector3(2.5, 3.74, 2.1), granite, false)

		# Flight 1: E-1(-4m) -> E0(0m)，x: 5.5 -> 13.4（26.85°）
		_add_ramp_x(grp, "%s_Flight1_Em1_E0" % tag, z_f1, 1.45, 5.5, E_M1, 13.4, E0, true, true)
		# E0 东侧折返休息台（x=13.2..15.2）+ E0 横向连廊直通下层副索桥桥头（x=5.5）
		_add_steel_deck(grp, "%s_Landing_E0_East" % tag, Vector3(14.2, E0, (z_f1 + z_f2) * 0.5), Vector2(2.2, 3.8), plank)
		_add_steel_deck(grp, "%s_AuxBridgeHead_E0" % tag, Vector3(BRIDGE_X, E0, z_base - dir_out * 0.35), Vector2(2.8, 2.2), plank)
		_add_steel_deck(grp, "%s_E0_CrossLink" % tag, Vector3(9.4, E0, z_f1 - dir_out * 1.15), Vector2(9.2, 1.5), plank)
		_add_anchor_gaslamp(grp, "%s_Lamp_E0" % tag, Vector3(4.2, E0, z_base - dir_out * 0.6))

		# Flight 2: E0(0m) -> E1(+4m)，x: 13.4 -> 5.5（26.85°）
		_add_ramp_x(grp, "%s_Flight2_E0_E1" % tag, z_f2, 1.45, 13.4, E0, 5.5, E1, true, true)
		# E1 西侧折返休息台 + E1 横向连廊直通压力管顶格栅（x=11.2）
		_add_steel_deck(grp, "%s_Landing_E1_West" % tag, Vector3(4.5, E1, (z_f2 + z_f3) * 0.5), Vector2(2.4, 3.8), plank)
		_add_steel_deck(grp, "%s_PenstockEntry_E1" % tag, Vector3(8.5, E1, z_base - dir_out * 0.2), Vector2(7.6, 1.8), plank)
		# 黄铜泄压阀与铜锈水渍爬点路标
		_add_cyl(grp, "%s_ReliefValve_E1" % tag, Vector3(PIPE_X + 0.9, E1 + 0.85, z_base), 0.22, 0.95, brass)
		_add_box(grp, "%s_VerdigrisMark_E1" % tag, Vector3(PIPE_X, E1 - 0.35, z_base), Vector3(1.1, 0.55, 0.35), stain, false)

		# Flight 3: E1(+4m) -> E2(+8m)，x: 5.5 -> 13.4（26.85°）
		_add_ramp_x(grp, "%s_Flight3_E1_E2" % tag, z_f3, 1.45, 5.5, E1, 13.4, E2, true, true)
		# E2 东侧折返休息台 + E2 主吊桥桥头平台（x=5.5, z=z_base）
		_add_steel_deck(grp, "%s_Landing_E2_East" % tag, Vector3(14.2, E2, (z_f3 + z_f4) * 0.5), Vector2(2.2, 3.8), plank)
		_add_steel_deck(grp, "%s_MainBridgeHead_E2" % tag, Vector3(9.4, E2, z_f3 - dir_out * 1.4), Vector2(10.8, 2.2), plank)
		_add_anchor_gaslamp(grp, "%s_Lamp_E2" % tag, Vector3(4.1, E2, z_f3 - dir_out * 1.4))

		# Flight 4: E2(+8m) -> E3(+12m)，x: 13.4 -> 5.5（26.85°）
		_add_ramp_x(grp, "%s_Flight4_E2_E3" % tag, z_f4, 1.45, 13.4, E2, 5.5, E3, true, true)
		# E3(+12.0m) 锚碇石塔顶层观景/缆鞍检修平台
		_add_steel_deck(grp, "%s_TowerTop_E3" % tag, Vector3(4.8, E3, z_f4), Vector2(3.2, 2.4), plank)
		_add_steel_railing(
			grp,
			"%s_TowerTop_RailFront" % tag,
			Vector3(3.3, E3, z_f4 - dir_out * 1.12),
			Vector3(6.3, E3, z_f4 - dir_out * 1.12)
		)
		# 通高重力方石锚碇塔柱（从 E_CHASM=-8m 直达 E3=+12m，确保旋坡与主索结构落地）
		for tx: float in [3.2, 14.8]:
			_add_box(
				grp,
				"%s_GraniteTowerPier_%d" % [tag, int(tx)],
				Vector3(tx, (E_CHASM + E3) * 0.5, z_f2 + dir_out * 1.2),
				Vector3(0.85, E3 - E_CHASM, 5.6),
				granite,
				false
			)


# =============================================================================
# 2. E0(0m) 下层副索桥（单桥断裂零软锁保底跨谷通路，Z in [9.6..38.4]）
# =============================================================================

func _build_lower_aux_cable_bridge_e0(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "LowerAuxCableBridge_E0"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var steel := F24MaterialsScript.black_steel_cable_and_pipe()
	var plank := F24MaterialsScript.grey_plank_and_pier()
	var tread := F24MaterialsScript.brushed_steel_tread()

	const Z0 := 9.6
	const Z1 := 38.4
	const SPAN := Z1 - Z0
	const DECK_W := 1.85

	# 主走道桥面（walkable，下嵌 0.40m 双钢纵梁 + 30mm 亮钢踏沿）
	_add_steel_deck(grp, "AuxBridgeE0_MainSpan", Vector3(BRIDGE_X, E0, (Z0 + Z1) * 0.5), Vector2(DECK_W, SPAN), plank, 0.22, 0.40)

	# 两侧钢缆护栏（中跨 Z=23.35..24.65 留 1.3m 检修跳边缺口）
	for sx: float in [-1.0, 1.0]:
		var rx := BRIDGE_X + sx * (DECK_W * 0.5 - 0.05)
		var tag := "E" if sx > 0.0 else "W"
		_add_steel_railing(grp, "AuxBridgeE0_Rail_%s_N" % tag, Vector3(rx, E0, Z0 + 0.1), Vector3(rx, E0, 23.35))
		_add_steel_railing(grp, "AuxBridgeE0_Rail_%s_S" % tag, Vector3(rx, E0, 24.65), Vector3(rx, E0, Z1 - 0.1))
		_add_box(grp, "AuxBridgeE0_CutoutLip_%s" % tag, Vector3(rx, E0 + 0.015, 24.0), Vector3(0.10, 0.030, 1.3), tread, false)

	# 抛物线双主黑钢承重索 + 竖向吊杆（锚固于南北石塔 Y=+5.2m，中跨垂度至 Y=+1.45m）
	var segs := 12
	var y_anchor := 5.2
	var sag := 3.75
	for sx: float in [-1.0, 1.0]:
		var cx := BRIDGE_X + sx * (DECK_W * 0.5 - 0.06)
		var tag := "E" if sx > 0.0 else "W"
		for i: int in range(segs):
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var pz0 := lerpf(Z0, Z1, t0)
			var pz1 := lerpf(Z0, Z1, t1)
			var py0 := y_anchor - 4.0 * sag * t0 * (1.0 - t0)
			var py1 := y_anchor - 4.0 * sag * t1 * (1.0 - t1)
			_add_segment_cyl(grp, "AuxCable_%s_%d" % [tag, i], Vector3(cx, py0, pz0), Vector3(cx, py1, pz1), 0.052, steel)
			if i > 0:
				_add_segment_cyl(grp, "AuxHanger_%s_%d" % [tag, i], Vector3(cx, py0, pz0), Vector3(cx, E0 - 0.10, pz0), 0.022, steel)

	# 桥下横向抗风撑杆
	for iz: int in range(6):
		var bz := 12.0 + float(iz) * 4.8
		_add_box(grp, "AuxWindStrut_%d" % iz, Vector3(BRIDGE_X, E0 - 0.44, bz), Vector3(DECK_W + 0.2, 0.14, 0.16), steel, false)


# =============================================================================
# 3. 主吊桥两端 20° 垂度过渡坡（X=5.5m，从 E2=+8.0m 过渡至主跨垂度标高 +6.47m）
# =============================================================================

func _build_main_bridge_20deg_sag_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "MainBridgeSagRamps_20Deg"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var steel := F24MaterialsScript.black_steel_cable_and_pipe()
	var brass := F24MaterialsScript.brass_relief_valve()

	# run = 4.20m, slope = 20.0° => dy = 4.20 * tan(20°) = 1.529m => y_low = 6.471m
	var run := 4.20
	var y_low := E2 - run * tan(deg_to_rad(20.0))

	# 北端 20° 垂度过渡坡：Z: 9.6 (E2=8.0) -> 13.8 (6.47)
	_add_ramp_z(grp, "MainBridge_NorthSagRamp_20Deg", BRIDGE_X, 2.2, 9.6, E2, 9.6 + run, y_low, true, true)
	# 南端 20° 垂度过渡坡：Z: 38.4 (E2=8.0) -> 34.2 (6.47)
	_add_ramp_z(grp, "MainBridge_SouthSagRamp_20Deg", BRIDGE_X, 2.2, 38.4, E2, 38.4 - run, y_low, true, true)

	# 两端桥头重型铰接钢转轴与黄铜限位销
	for pz: float in [9.6, 38.4]:
		_add_cyl(grp, "SagHingeAxle_%d" % int(pz), Vector3(BRIDGE_X, E2 - 0.12, pz), 0.14, 2.5, steel, Vector3(0.0, 0.0, 90.0))
		_add_cyl(grp, "SagHingeBrassPin_%d" % int(pz), Vector3(BRIDGE_X, E2 - 0.12, pz), 0.075, 2.68, brass, Vector3(0.0, 0.0, 90.0))


# =============================================================================
# 4. 压力管顶格栅通道与每 4m 滑车标桩（X=11.2m，Y=E1=+4.0m，Z in [8.0..40.0]）
# =============================================================================

func _build_penstock_top_grating_and_4m_trolley_posts(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "PenstockTopGratingAnd4mTrolleyPosts"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var steel := F24MaterialsScript.black_steel_cable_and_pipe()
	var tread := F24MaterialsScript.brushed_steel_tread()
	var brass := F24MaterialsScript.brass_relief_valve()
	var bronze := F24MaterialsScript.bronze_copper_flow_ring()
	var stain := F24MaterialsScript.verdigris_alkali_stain()

	# 压力管顶拉丝亮钢格栅检修步道（walkable，宽 1.25m，贯通南北 E1 石塔平台）
	_add_steel_deck(grp, "PenstockTop_GratingWalk", Vector3(PIPE_X, E1, 24.0), Vector2(1.25, 32.0), tread, 0.16, 0.28)
	# 管顶单侧（西侧面向峡谷）安全钢缆护栏
	_add_steel_railing(grp, "PenstockTop_RailW", Vector3(PIPE_X - 0.58, E1, 8.2), Vector3(PIPE_X - 0.58, E1, 39.8), 1.02)

	# 压力管顶每 4m 设滑车标桩、青铜流向环、白碱铜锈垂痕与黄铜表盘（Z = 8, 12, 16, 20, 24, 28, 32, 36, 40）
	for idx: int in range(9):
		var pz := 8.0 + float(idx) * 4.0
		# 压力管鞍座环箍与青铜/红铜流向环
		_add_cyl(grp, "PenstockFlowRing_%d" % idx, Vector3(PIPE_X, E1 - 0.95, pz), 0.98, 0.28, bronze, Vector3(90.0, 0.0, 0.0))
		_add_box(grp, "PenstockAlkaliStain_%d" % idx, Vector3(PIPE_X - 0.85, E1 - 1.15, pz), Vector3(0.22, 0.72, 0.34), stain, false)
		# 滑车标桩（东侧 X = PIPE_X + 0.62）
		_add_cyl(grp, "TrolleyMarkerPost_%d" % idx, Vector3(PIPE_X + 0.62, E1 + 0.78, pz), 0.065, 1.56, steel)
		_add_cyl(grp, "TrolleyMarkerDial_%d" % idx, Vector3(PIPE_X + 0.62, E1 + 1.58, pz), 0.14, 0.08, brass, Vector3(0.0, 0.0, 90.0))
		# 滑车导向短轨托架
		_add_box(grp, "TrolleyBracket_%d" % idx, Vector3(PIPE_X + 0.36, E1 + 1.15, pz), Vector3(0.55, 0.09, 0.14), steel, false)

	# 贯通滑车导向顶轨
	_add_box(grp, "PenstockTrolleyGuideRail", Vector3(PIPE_X + 0.62, E1 + 1.25, 24.0), Vector3(0.08, 0.10, 32.0), tread, false)


# =============================================================================
# 5. 三变体专属构筑（B_PressurizedH1C3 / C_RupturedWaterCurtain）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	if variant_mode == 0:
		return

	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var steel := F24MaterialsScript.black_steel_cable_and_pipe()
	var tread := F24MaterialsScript.brushed_steel_tread()
	var brass := F24MaterialsScript.brass_relief_valve()
	var bronze := F24MaterialsScript.bronze_copper_flow_ring()

	if variant_mode == 1:
		# B_PressurizedH1C3：H1(Z=16) 与 C3(Z=32) 增压黄铜泄压阀组 + 中跨 E1→E0 应急联络斜梯
		for pz: float in [16.0, 32.0]:
			_add_cyl(grp, "PressurizedManifold_%d" % int(pz), Vector3(PIPE_X + 0.85, E1 + 0.65, pz), 0.32, 1.3, bronze)
			_add_cyl(grp, "PressurizedWheel_%d" % int(pz), Vector3(PIPE_X + 1.18, E1 + 0.95, pz), 0.34, 0.08, brass, Vector3(0.0, 0.0, 90.0))
			_add_anchor_gaslamp(grp, "PressurizedLamp_%d" % int(pz), Vector3(PIPE_X - 0.65, E1, pz))
		# 中跨 E1 管顶格栅 -> E0 副索桥 26.5° 纵行联络钢梯（位于 X=8.4，Z: 20.0(E1) -> 28.0(E0)，避开桥面不穿模）
		_add_steel_deck(grp, "MidSpanTransfer_E1Link", Vector3(9.6, E1, 20.0), Vector2(2.4, 1.5), tread)
		_add_ramp_z(grp, "MidSpanTransfer_RampZ", 8.4, 1.25, 20.0, E1, 28.0, E0, true, true)
		_add_steel_deck(grp, "MidSpanTransfer_E0Link", Vector3(7.4, E0, 28.0), Vector2(2.4, 1.6), tread)

	elif variant_mode == 2:
		# C_RupturedWaterCurtain：高压侧喷水幕（Z=20 与 Z=28，cast_shadow=false）+ 谷底急流 + E0 副桥钢防溅雨棚
		var water := F24MaterialsScript.high_pressure_water_jet()
		# 两道高压爆管侧喷水幕（从压力管 X=11.2 向西横喷至 X=3.2）
		for pz: float in [20.0, 28.0]:
			_add_box(grp, "RupturedWaterCurtain_%d" % int(pz), Vector3(7.2, E1 - 1.2, pz), Vector3(8.2, 5.2, 0.24), water, false, false)
			_add_box(grp, "RupturedMistPlume_%d" % int(pz), Vector3(4.5, E0 - 2.2, pz), Vector3(3.4, 5.8, 1.2), water, false, false)
		# 谷底急流水面（Y=-6.6m）
		_add_box(grp, "CanyonFloorTorrent", Vector3(8.0, -6.6, 24.0), Vector3(14.0, 0.10, 30.0), water, false, false)
		# E0 下层副索桥中段钢制防溅拱棚（净高 2.5m，保证玩家可安全穿越水幕零软锁）
		_add_box(grp, "AuxBridgeSplashCanopy_Top", Vector3(BRIDGE_X, E0 + 2.55, 24.0), Vector3(2.2, 0.14, 12.0), steel, false)
		for pz: float in [18.5, 21.25, 24.0, 26.75, 29.5]:
			for sx: float in [-0.92, 0.92]:
				_add_box(grp, "CanopyStrut_%d_%s" % [int(pz * 10.0), "E" if sx > 0.0 else "W"], Vector3(BRIDGE_X + sx, E0 + 1.28, pz), Vector3(0.09, 2.55, 0.09), steel, false)
		_add_anchor_gaslamp(grp, "RuptureCanopyLamp_N", Vector3(BRIDGE_X - 0.85, E0, 17.8))
		_add_anchor_gaslamp(grp, "RuptureCanopyLamp_S", Vector3(BRIDGE_X - 0.85, E0, 30.2))
