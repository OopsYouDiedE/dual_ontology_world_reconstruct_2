@tool
class_name F27TimberChutesAndDockStairsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F27 · 汤普森干船坞阶梯坞壁（S05-08，28×48×16m）SA-05 组合构件：
## 1. 嵌入式 18° 运木斜坡滑槽（南北两侧各 2 条，共 4 条）：由 Y=-8m 坞底直贯 Y=-4m→0m→+4m 坞顶环道，带浅白拖拽痕路标与石阶平滑 Clip；
## 2. 北端坞首圆弧石阶、泵房竖井折梯与南端浮箱坞门顶桥，构成全坞双环防软锁；
## 3. 坞顶铁链护栏（石梯口与跳板处解开 1.6m 链口）、重型系缆柱与变体 C 偏心滑板木板；
## 4. 三变体（A_Canonical / B_FloodedCaissonG1 / C_CollapsedKeelFlood），全量 F27Materials，真实碰撞（walkable 组）。

const F27MaterialsScript = preload("res://levels/liminal_64/batch_04/f27/F27Materials.gd")

@export_enum("A_Canonical", "B_FloodedCaissonG1", "C_CollapsedKeelFlood")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 28.0
const AREA_L := 48.0
const E_BOT := -8.0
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
	root.name = "F27TimberChutesAndDockStairsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_dock_floor_and_coping_rings(root)
	_build_four_18deg_timber_chutes(root)
	_build_north_curved_head_stairs_and_pumphouse_shaft(root)
	_build_south_caisson_gate_top_bridge(root)
	_build_chain_railings_bollards_and_searchlights(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F27Materials，可走面入 walkable 组）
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


func _add_granite_terrace(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	base_y: float = E_BOT
) -> void:
	## 实心花岗岩阶梯坞台（干爽浅灰顶面 walkable + 35mm 磨白阳角 + 深灰湿花岗岩实心基座）
	var dry := F27MaterialsScript.dry_pale_granite_floor()
	var wet := F27MaterialsScript.wet_dark_granite()
	var corner := F27MaterialsScript.polished_granite_corner()

	var top_thick := 0.26
	_add_box(parent, node_name + "_Top", Vector3(center_top.x, center_top.y - top_thick * 0.5, center_top.z), Vector3(size_xz.x, top_thick, size_xz.y), dry, true)
	_add_box(parent, node_name + "_CornerTrim", Vector3(center_top.x, center_top.y - 0.018, center_top.z), Vector3(size_xz.x + 0.04, 0.036, size_xz.y + 0.04), corner, false)
	var h := center_top.y - top_thick - base_y
	if h > 0.2:
		_add_box(parent, node_name + "_MasonryBase", Vector3(center_top.x, base_y + h * 0.5, center_top.z), Vector3(size_xz.x - 0.06, h, size_xz.y - 0.06), wet, false)


func _add_timber_chute_ramp_z(
	parent: Node3D,
	node_name: String,
	x_center: float,
	width_x: float,
	z_start: float,
	y_start: float,
	z_end: float,
	y_end: float
) -> void:
	## 嵌入式 18° 运木斜坡滑槽与伴行石阶 Clip（walkable 平滑碰撞 + 浅白拖拽痕路标 + 实心花岗岩挡土墙）
	var dry := F27MaterialsScript.dry_pale_granite_floor()
	var wet := F27MaterialsScript.wet_dark_granite()
	var corner := F27MaterialsScript.polished_granite_corner()
	var stain := F27MaterialsScript.dark_green_waterline_stain()

	var dz := z_end - z_start
	var dy := y_end - y_start
	var run := absf(dz)
	var slope_len := sqrt(run * run + dy * dy)
	var pitch_rad := -atan2(dy, dz)
	var pitch_deg := rad_to_deg(pitch_rad)
	var mid := Vector3(x_center, (y_start + y_end) * 0.5, (z_start + z_end) * 0.5)
	var thick := 0.28
	var normal_down := Vector3(0.0, -cos(pitch_rad), -sin(pitch_rad))

	# 主坡面（平滑 walkable Clip，严格 17.88° <= 18° <= 28°）
	_add_box(parent, node_name + "_Slab", mid + normal_down * (thick * 0.5), Vector3(width_x, thick, slope_len), dry, true, true, Vector3(pitch_deg, 0.0, 0.0))
	# 中央浅白原木拖拽磨痕路标带
	_add_box(parent, node_name + "_DragMarkStrip", mid - normal_down * 0.014, Vector3(0.56, 0.028, slope_len - 0.16), corner, false, true, Vector3(pitch_deg, 0.0, 0.0))
	# 两侧花岗岩阳角护坎（35mm 磨白倒角）
	for sx: float in [-1.0, 1.0]:
		_add_box(
			parent,
			"%s_Cheek_%s" % [node_name, "E" if sx > 0.0 else "W"],
			Vector3(x_center + sx * (width_x * 0.5 - 0.08), mid.y, mid.z) - normal_down * 0.04,
			Vector3(0.16, 0.12, slope_len),
			corner,
			false,
			true,
			Vector3(pitch_deg, 0.0, 0.0)
		)

	# 伴行石阶视觉横纹（不破坏平滑 Clip）
	var step_count := int(floor(slope_len / 0.72))
	for i: int in range(1, step_count):
		var t := float(i) / float(step_count)
		var sp := Vector3(x_center, lerpf(y_start, y_end, t), lerpf(z_start, z_end, t))
		_add_box(parent, "%s_StepGroove_%d" % [node_name, i], sp + Vector3(0.0, 0.010, 0.0), Vector3(width_x - 0.32, 0.020, 0.08), wet if (i % 3 != 0) else corner, false)

	# 实心阶梯状深灰花岗岩托座（落地至 E_BOT=-8m）
	var base_y := minf(y_start, y_end)
	var segs := 5
	var seg_len := run / float(segs)
	for i: int in range(segs):
		var t_mid := (float(i) + 0.5) / float(segs)
		var top_y := lerpf(y_start, y_end, t_mid) - 0.28
		var h := maxf(0.35, top_y - base_y)
		_add_box(parent, "%s_GraniteUnder_%d" % [node_name, i], Vector3(x_center, base_y + h * 0.5, lerpf(z_start, z_end, t_mid)), Vector3(width_x - 0.06, h, seg_len + 0.08), wet, false)

	# 水平黑绿水渍水位线标记（在 y=-0.35m 处）
	if minf(y_start, y_end) < -0.35 and maxf(y_start, y_end) > -0.35:
		var t_w := (-0.35 - y_start) / dy
		_add_box(parent, node_name + "_WaterlineStain", Vector3(x_center, -0.35, lerpf(z_start, z_end, t_w)), Vector3(width_x + 0.04, 0.24, 0.85), stain, false)


func _add_chain_railing_segment(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	height: float = 1.02,
	unhook_start: bool = false,
	unhook_end: bool = false
) -> void:
	## 坞顶铁链护栏（立柱 + 双道铁链；断口端可垂下解开的铁链头）
	var steel := F27MaterialsScript.riveted_steel_caisson()
	var chain := F27MaterialsScript.tarred_keel_block()
	var seg_len := (p1 - p0).length()
	if seg_len < 0.2:
		return

	var posts := maxi(2, int(ceil(seg_len / 2.2)) + 1)
	for i: int in range(posts):
		var t := float(i) / float(posts - 1)
		var pt := p0.lerp(p1, t)
		_add_cyl(parent, "%s_Stanchion_%d" % [node_name, i], pt + Vector3(0.0, height * 0.5, 0.0), 0.048, height, steel)
		if i < posts - 1:
			var pt_next := p0.lerp(p1, float(i + 1) / float(posts - 1))
			var mid := (pt + pt_next) * 0.5
			# 微微下垂的铁链两段折线
			_add_segment_cyl(parent, "%s_ChainTopA_%d" % [node_name, i], pt + Vector3(0.0, height - 0.04, 0.0), mid + Vector3(0.0, height - 0.16, 0.0), 0.022, chain)
			_add_segment_cyl(parent, "%s_ChainTopB_%d" % [node_name, i], mid + Vector3(0.0, height - 0.16, 0.0), pt_next + Vector3(0.0, height - 0.04, 0.0), 0.022, chain)
			_add_segment_cyl(parent, "%s_ChainMid_%d" % [node_name, i], pt + Vector3(0.0, height * 0.48, 0.0), pt_next + Vector3(0.0, height * 0.48, 0.0), 0.018, chain)

	if unhook_start:
		_add_segment_cyl(parent, node_name + "_UnhookStart", p0 + Vector3(0.0, height - 0.04, 0.0), p0 + Vector3(0.0, 0.12, 0.0), 0.022, chain)
	if unhook_end:
		_add_segment_cyl(parent, node_name + "_UnhookEnd", p1 + Vector3(0.0, height - 0.04, 0.0), p1 + Vector3(0.0, 0.12, 0.0), 0.022, chain)


# =============================================================================
# 1. 坞底花岗岩干坪与东西坞顶 E1(+4m) 环道
# =============================================================================

func _build_dock_floor_and_coping_rings(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "DockFloorAndCopingRings"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var dry := F27MaterialsScript.dry_pale_granite_floor()
	var stain := F27MaterialsScript.dark_green_waterline_stain()

	# 坞底干爽浅灰花岗岩干坪（E_BOT=-8.0m，X in [8.0..20.0]，Z in [7.5..41.0]，walkable）
	_add_box(grp, "DockBottomFloor_Em2", Vector3(14.0, E_BOT - 0.20, 24.25), Vector3(12.2, 0.40, 33.8), dry, true)

	# 东西两侧 E1(+4.0m) 坞顶环道（X in [0.0..4.4] 与 X in [23.6..28.0]，Z in [5.0..44.0]）
	_add_granite_terrace(grp, "DockCoping_West_E1", Vector3(2.2, E1, 24.5), Vector2(4.4, 39.0), E_BOT)
	_add_granite_terrace(grp, "DockCoping_East_E1", Vector3(25.8, E1, 24.5), Vector2(4.4, 39.0), E_BOT)

	# 坞壁水位黑绿水渍带（沿东西阶梯坞壁 y = -0.35m）
	_add_box(grp, "WaterlineStain_W", Vector3(5.45, -0.35, 24.0), Vector3(0.08, 0.34, 32.0), stain, false)
	_add_box(grp, "WaterlineStain_E", Vector3(22.55, -0.35, 24.0), Vector3(0.08, 0.34, 32.0), stain, false)


# =============================================================================
# 2. 嵌入式 18° 运木斜坡滑槽（南北两侧各 2 条，共 4 条：E_BOT → E_M1 → E0 → E1）
# =============================================================================

func _build_four_18deg_timber_chutes(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "Four18DegTimberChutes"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	# 单段 run = 12.4m, dy = 4.0m => atan(4.0 / 12.4) = 17.88° (严格 <= 18° <= 28°)
	# 4 条完整三阶滑槽（NW / NE / SW / SE）：由坞底 -8m 逐阶外扩攀升至 +4m 坞顶环道
	var chutes: Array[Array] = [
		["NW", -1.0, -1.0],
		["NE", 1.0, -1.0],
		["SW", -1.0, 1.0],
		["SE", 1.0, 1.0],
	]

	for ch: Array in chutes:
		var tag: String = ch[0]
		var sx: float = ch[1]   # -1=西壁，+1=东壁
		var sz: float = ch[2]   # -1=北半坞，+1=南半坞

		var x_t1: float = 14.0 + sx * 5.6    # 8.4 / 19.6（底层 -8 -> -4）
		var x_t2: float = 14.0 + sx * 7.6    # 6.4 / 21.6（中层 -4 -> 0）
		var x_t3: float = 14.0 + sx * 9.6    # 4.4 / 23.6（顶层 0 -> +4）

		var z_mid_dock: float = 24.0 + sz * 2.0    # 22.0 / 26.0
		var z_end_dock: float = 24.0 + sz * 14.4   # 9.6 / 38.4

		# Tier 1: E_BOT(-8m) -> E_M1(-4m)
		_add_timber_chute_ramp_z(grp, "Chute_%s_T1_Em2_Em1" % tag, x_t1, 1.85, z_mid_dock, E_BOT, z_end_dock, E_M1)
		# E_M1(-4m) 阶梯转台（对接北端圆弧石阶或南端坞底环台）
		_add_granite_terrace(grp, "Chute_%s_Landing_Em1" % tag, Vector3((x_t1 + x_t2) * 0.5, E_M1, z_end_dock + sz * 1.15), Vector2(3.9, 2.3), E_BOT)

		# Tier 2: E_M1(-4m) -> E0(0m)
		_add_timber_chute_ramp_z(grp, "Chute_%s_T2_Em1_E0" % tag, x_t2, 1.85, z_end_dock, E_M1, z_mid_dock, E0)
		# E0(0m) 中段阶梯转台（连成中段检修跳板台）
		_add_granite_terrace(grp, "Chute_%s_Landing_E0" % tag, Vector3((x_t2 + x_t3) * 0.5, E0, z_mid_dock - sz * 1.0), Vector2(3.9, 2.1), E_M1)

		# Tier 3: E0(0m) -> E1(+4m)
		_add_timber_chute_ramp_z(grp, "Chute_%s_T3_E0_E1" % tag, x_t3, 1.85, z_mid_dock, E0, z_end_dock, E1)


# =============================================================================
# 3. 北端坞首圆弧石阶与泵房竖井折梯
# =============================================================================

func _build_north_curved_head_stairs_and_pumphouse_shaft(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "NorthCurvedHeadStairsAndPumpShaft"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var steel := F27MaterialsScript.riveted_steel_caisson()
	var brass := F27MaterialsScript.brass_pump_wheel_and_gauge()
	var corner := F27MaterialsScript.polished_granite_corner()

	# 1) 北端坞首圆弧阶梯（围绕中心 (14.0, y, 8.2) 分 7 段多边形圆弧台，贯通东西两岸 E_M1 / E0 / E1）
	var arc_center := Vector2(14.0, 8.2)
	var tiers: Array[Array] = [
		["Em1", E_M1, 5.2, 2.2],
		["E0", E0, 7.6, 2.4],
		["E1", E1, 10.2, 2.8],
	]
	for ti: Array in tiers:
		var t_tag: String = ti[0]
		var ty: float = ti[1]
		var rad: float = ti[2]
		var depth: float = ti[3]
		var segs := 7
		for k: int in range(segs):
			var ang := lerpf(PI * 0.12, PI * 0.88, (float(k) + 0.5) / float(segs))
			var px := arc_center.x + cos(ang) * rad
			var pz := arc_center.y - sin(ang) * rad
			var arc_w := (rad * PI * 0.78) / float(segs) + 0.55
			_add_box(
				grp,
				"NorthArc_%s_Seg_%d" % [t_tag, k],
				Vector3(px, ty - 0.15, pz),
				Vector3(arc_w, 0.30, depth),
				F27MaterialsScript.dry_pale_granite_floor(),
				true,
				true,
				Vector3(0.0, rad_to_deg(ang - PI * 0.5), 0.0)
			)
			# 下方圆弧花岗岩实心挡土墙
			var h := maxf(0.4, ty - 0.30 - E_BOT)
			_add_box(
				grp,
				"NorthArc_%s_Base_%d" % [t_tag, k],
				Vector3(px, E_BOT + h * 0.5, pz),
				Vector3(arc_w, h, depth - 0.12),
				F27MaterialsScript.wet_dark_granite(),
				false,
				true,
				Vector3(0.0, rad_to_deg(ang - PI * 0.5), 0.0)
			)

	# 北端坞顶 E1(+4.0m) 完整环路连通坪（Z in [0.0..4.8]，连接西/东 E1 坞顶环道与泵房竖井）
	_add_granite_terrace(grp, "NorthHeadCoping_E1", Vector3(14.0, E1, 2.4), Vector2(28.0, 4.8), E0)

	# 2) 东北角泵房竖井折梯（X in [22.2..27.0], Z in [0.8..5.2]，从 E1=+4m 折返下至 E_M1=-4m 泵阀间，24°）
	_add_granite_terrace(grp, "PumpShaft_Landing_E0", Vector3(24.6, E0, 3.0), Vector2(4.4, 3.6), E_BOT)
	# 泵房竖井钢折梯（两跑各 run=8.8m? 紧贴东墙向南折返或 X 向折返，确保 24° <= 28°）
	# 上跑 E1(x=15.4, z=3.4) -> E0(x=24.4, z=3.4)：run=9.0m, dy=-4.0m => 23.96°
	var run_p := 9.0
	var dy_p := 4.0
	var len_p := sqrt(run_p * run_p + dy_p * dy_p)
	var roll_p := rad_to_deg(atan2(-dy_p, run_p))
	_add_box(grp, "PumpShaft_Stair_E1_E0", Vector3(19.9, 2.0 - 0.12, 3.2), Vector3(len_p, 0.24, 1.45), steel, true, true, Vector3(0.0, 0.0, roll_p))
	_add_box(grp, "PumpShaft_StairEdge_E1_E0", Vector3(19.9, 2.0 + 0.014, 3.2), Vector3(len_p - 0.1, 0.028, 0.36), corner, false, true, Vector3(0.0, 0.0, roll_p))

	# 下跑 E0(x=24.4, z=1.6) -> E_M1(x=15.4, z=1.6)：run=9.0m, dy=-4.0m => 23.96°
	var roll_p2 := rad_to_deg(atan2(dy_p, run_p))
	_add_box(grp, "PumpShaft_Stair_E0_Em1", Vector3(19.9, -2.0 - 0.12, 1.6), Vector3(len_p, 0.24, 1.45), steel, true, true, Vector3(0.0, 0.0, roll_p2))
	_add_box(grp, "PumpShaft_StairEdge_E0_Em1", Vector3(19.9, -2.0 + 0.014, 1.6), Vector3(len_p - 0.1, 0.028, 0.36), corner, false, true, Vector3(0.0, 0.0, roll_p2))

	# 泵房黄铜泵闸轮与白瓷吃水尺
	_add_cyl(grp, "PumpHouse_BrassWheel_E1", Vector3(26.2, E1 + 1.05, 2.4), 0.36, 0.08, brass, Vector3(0.0, 0.0, 90.0))
	_add_box(grp, "PumpHouse_DraftGauge", Vector3(23.62, 0.0, 8.2), Vector3(0.08, 7.6, 0.36), brass, false)


# =============================================================================
# 4. 南端浮箱坞门顶桥（Z = 43.2m, Y = E1 = +4.0m，闭合全坞双环）
# =============================================================================

func _build_south_caisson_gate_top_bridge(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "SouthCaissonGateTopBridge_E1"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var steel := F27MaterialsScript.riveted_steel_caisson()
	var dry := F27MaterialsScript.dry_pale_granite_floor()
	var corner := F27MaterialsScript.polished_granite_corner()
	var brass := F27MaterialsScript.brass_pump_wheel_and_gauge()

	const Z_GATE := 43.2

	# 铆接钢浮箱坞门箱体（X in [4.2..23.8]，自坞底 -8.0m 至 +3.75m）
	_add_box(grp, "CaissonGate_HullBody", Vector3(14.0, -2.12, Z_GATE), Vector3(19.6, 11.76, 2.4), steel, false)
	# 浮箱坞门顶桥面（walkable，X in [2.2..25.8]，宽 2.8m，直连东西坞顶 E1 环道）
	_add_box(grp, "CaissonGate_TopDeck", Vector3(14.0, E1 - 0.14, Z_GATE), Vector3(23.6, 0.28, 2.8), dry, true)
	_add_box(grp, "CaissonGate_CopingTrim", Vector3(14.0, E1 + 0.015, Z_GATE), Vector3(23.6, 0.030, 0.42), corner, false)

	# 浮箱坞门南北双侧铁链护栏（中央留 1.6m 吊装链口）
	for sz: float in [-1.0, 1.0]:
		var rz := Z_GATE + sz * 1.32
		var stag := "S" if sz > 0.0 else "N"
		_add_chain_railing_segment(grp, "CaissonRail_%s_W" % stag, Vector3(4.5, E1, rz), Vector3(13.2, E1, rz), 1.02, false, true)
		_add_chain_railing_segment(grp, "CaissonRail_%s_E" % stag, Vector3(14.8, E1, rz), Vector3(23.5, E1, rz), 1.02, true, false)

	# 浮箱注水黄铜闸轮
	_add_cyl(grp, "CaissonValveWheel_W", Vector3(6.2, E1 + 0.95, Z_GATE + 1.0), 0.30, 0.07, brass)
	_add_cyl(grp, "CaissonValveWheel_E", Vector3(21.8, E1 + 0.95, Z_GATE + 1.0), 0.30, 0.07, brass)


# =============================================================================
# 5. 坞顶铁链护栏（石梯口与跳板处解开 1.6m 链口）、重型系缆柱与 2450K 煤气探照灯
# =============================================================================

func _build_chain_railings_bollards_and_searchlights(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "DockCopingChainsBollardsAndLamps"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var steel := F27MaterialsScript.riveted_steel_caisson()
	var glow := F27MaterialsScript.searchlight_gas_glow()

	# 东西坞顶 E1 环道内缘（x=4.32 与 x=23.68）铁链护栏：
	# 在北运木滑槽口（z=9.6）、中段跳板口（z=24.0）与南运木滑槽口（z=38.4）各解开 1.6m 链口（±0.8m）
	var segs: Array[Vector2] = [
		Vector2(5.0, 8.8),
		Vector2(10.4, 23.2),
		Vector2(24.8, 37.6),
		Vector2(39.2, 41.8),
	]
	for side: float in [-1.0, 1.0]:
		var stag := "West" if side < 0.0 else "East"
		var rx: float = 4.32 if side < 0.0 else 23.68
		var bx: float = 2.4 if side < 0.0 else 25.6

		for si: int in range(segs.size()):
			var z0: float = segs[si].x
			var z1: float = segs[si].y
			_add_chain_railing_segment(
				grp,
				"CopingChain_%s_%d" % [stag, si],
				Vector3(rx, E1, z0),
				Vector3(rx, E1, z1),
				1.02,
				si > 0,
				si < segs.size() - 1
			)

		# 重型铸铁双耳系缆柱（每 8m 一座）+ 2450K 煤气探照灯柱
		for bi: int in range(5):
			var bz := 8.0 + float(bi) * 8.0
			_add_cyl(grp, "BollardBase_%s_%d" % [stag, bi], Vector3(bx, E1 + 0.12, bz), 0.34, 0.24, steel)
			_add_cyl(grp, "BollardPost_%s_%d" % [stag, bi], Vector3(bx, E1 + 0.56, bz), 0.22, 0.72, steel)
			_add_cyl(grp, "BollardCap_%s_%d" % [stag, bi], Vector3(bx, E1 + 0.94, bz), 0.28, 0.10, steel)
			if bi % 2 == 0:
				_add_cyl(grp, "SearchlightPost_%s_%d" % [stag, bi], Vector3(bx - side * 1.1, E1 + 1.5, bz + 1.2), 0.08, 3.0, steel)
				_add_box(grp, "SearchlightGlow_%s_%d" % [stag, bi], Vector3(bx - side * 1.1, E1 + 3.12, bz + 1.2), Vector3(0.32, 0.34, 0.32), glow, false, false)


# =============================================================================
# 6. 三变体专属构筑（A_Canonical / B_FloodedCaissonG1 / C_CollapsedKeelFlood）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var keel := F27MaterialsScript.tarred_keel_block()
	var water := F27MaterialsScript.dock_harbor_water()
	var dry := F27MaterialsScript.dry_pale_granite_floor()
	var corner := F27MaterialsScript.polished_granite_corner()

	if variant_mode == 0:
		# A_Canonical：坞底中轴整齐排列的焦油黑木龙骨墩（walkable）
		for ki: int in range(9):
			var kz := 11.0 + float(ki) * 3.2
			_add_box(grp, "KeelBlock_%d" % ki, Vector3(14.0, E_BOT + 0.65, kz), Vector3(2.4, 1.3, 0.75), keel, true)

	elif variant_mode == 1:
		# B_FloodedCaissonG1：干船坞注满海水（Y=-0.35m，cast_shadow=false）+ G1(Z=24.0m) E0 浮式过坞跳板桥
		_add_box(grp, "FloodedDockWater", Vector3(14.0, -0.35, 24.5), Vector3(15.6, 0.08, 34.0), water, false, false)
		# G1(Z=24.0m) E0(0.0m) 横跨干船坞应急焦油木浮桥（直连东西 E0 阶梯平台）
		_add_box(grp, "FloodedG1_CrossPlank", Vector3(14.0, E0 - 0.14, 24.0), Vector3(14.4, 0.28, 2.0), keel, true)
		_add_box(grp, "FloodedG1_BrightStrip", Vector3(14.0, E0 + 0.015, 24.0), Vector3(14.0, 0.030, 0.42), corner, false)

	elif variant_mode == 2:
		# C_CollapsedKeelFlood：半淹龙骨坍塌态（水面 Y=-4.6m）+ 偏心滑板木板（E_M1=-4m 跨龙骨沟防软锁通道）
		_add_box(grp, "CollapsedKeelWater", Vector3(14.0, -4.6, 24.5), Vector3(13.2, 0.08, 33.5), water, false, false)
		# 倾倒错位的龙骨墩
		for ki: int in range(5):
			var kz := 13.0 + float(ki) * 5.2
			_add_box(
				grp,
				"CollapsedKeel_%d" % ki,
				Vector3(13.2 + (1.4 if ki % 2 == 0 else -1.2), E_BOT + 0.85, kz),
				Vector3(2.4, 1.2, 0.8),
				keel,
				false,
				true,
				Vector3(14.0, 22.0 * float(ki % 3 - 1), 28.0 if ki % 2 == 0 else -24.0)
			)
		# 3 块偏心滑板木板（walkable，微倾 <= 12°，连接东西 E_M1(-4.0m) 阶梯台跨越半淹龙骨槽）
		var planks: Array[Array] = [
			["North", 15.5, 4.5],
			["Mid", 24.0, -6.0],
			["South", 32.5, 5.0],
		]
		for pl: Array in planks:
			var ptag: String = pl[0]
			var pz: float = pl[1]
			var yaw_off: float = pl[2]
			_add_box(grp, "EccentricSlidePlank_%s" % ptag, Vector3(14.0, E_M1 - 0.12, pz), Vector3(11.6, 0.24, 1.55), dry, true, true, Vector3(0.0, yaw_off, 0.0))
			_add_box(grp, "EccentricSlideEdge_%s" % ptag, Vector3(14.0, E_M1 + 0.015, pz), Vector3(11.2, 0.030, 0.36), corner, false, true, Vector3(0.0, yaw_off, 0.0))
