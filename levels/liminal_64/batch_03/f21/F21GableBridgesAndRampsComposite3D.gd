@tool
class_name F21GableBridgesAndRampsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F21 · 重型铸造厂与三轴桥式行车厅（S06-05，24×48×20m）SA-05 组合构件：
## 1. 南北两端山墙内侧常驻横向天桥（Z=2.0m 与 Z=46.0m，标高 E2=+8.0m）+ 东西 E2 牛腿轨道检修廊；
## 2. 东西副跨南北端双向 20° 钢折返坡（E0→E1→E2→E3，避开主厅行车包络）+ 浅白石英砂登梯路标；
## 3. 炉前加料斜坡（24°）与 E-1 冷却坑 26° 逃生坡 + 砂坑外环干道；
## 4. 三变体（A_Canonical / B_QuenchDropX3 / C_BlueFlameBlastJam），全实心支撑、真实碰撞（walkable 组）、零软锁。

const F21MaterialsScript = preload("res://levels/liminal_64/batch_03/f21/F21Materials.gd")

@export_enum("A_Canonical", "B_QuenchDropX3", "C_BlueFlameBlastJam")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const HALL_W := 24.0
const HALL_L := 48.0
const E_PIT := -4.0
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
		Vector2(HALL_W, 0.0),
		Vector2(HALL_W, HALL_L),
		Vector2(0.0, HALL_L),
	])


func rebuild() -> void:
	_clear_generated_children()
	var root := Node3D.new()
	root.name = "F21GableBridgesAndRampsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_gable_transverse_bridges(root)
	_build_e2_corbel_runway_galleries(root)
	_build_side_aisle_switchback_ramps(root)
	_build_side_aisle_mezzanines_and_e3_catwalks(root)
	_build_furnace_charging_ramps(root)
	_build_cooling_pit_perimeter_and_escape_ramps(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F21Materials，无占位，可走面入 walkable 组）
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


func _add_walkable_deck(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	deck_thickness: float,
	deck_mat: Material,
	girder_depth: float = 0.42
) -> void:
	var steel := F21MaterialsScript.soot_steel_truss()
	var curb := F21MaterialsScript.pale_pit_curb_and_rail()

	# 主走道板（含 walkable 碰撞）
	_add_box(
		parent,
		node_name + "_Deck",
		Vector3(center_top.x, center_top.y - deck_thickness * 0.5, center_top.z),
		Vector3(size_xz.x, deck_thickness, size_xz.y),
		deck_mat,
		true
	)
	# 下嵌双纵工字托梁（避免悬浮薄片）
	if girder_depth > 0.05:
		var gy: float = center_top.y - deck_thickness - girder_depth * 0.5
		if size_xz.x >= size_xz.y:
			for sz: float in [-1.0, 1.0]:
				var gz: float = center_top.z + sz * maxf(0.15, size_xz.y * 0.5 - 0.16)
				_add_box(
					parent,
					"%s_Girder_%s" % [node_name, "S" if sz > 0.0 else "N"],
					Vector3(center_top.x, gy, gz),
					Vector3(size_xz.x, girder_depth, 0.18),
					steel,
					false
				)
		else:
			for sx: float in [-1.0, 1.0]:
				var gx: float = center_top.x + sx * maxf(0.15, size_xz.x * 0.5 - 0.16)
				_add_box(
					parent,
					"%s_Girder_%s" % [node_name, "E" if sx > 0.0 else "W"],
					Vector3(gx, gy, center_top.z),
					Vector3(0.18, girder_depth, size_xz.y),
					steel,
					false
				)
	# 28mm 亮钢倒角边沿
	_add_box(
		parent,
		node_name + "_CopingTrim",
		Vector3(center_top.x, center_top.y - 0.014, center_top.z),
		Vector3(size_xz.x + 0.04, 0.028, size_xz.y + 0.04),
		curb,
		false
	)


func _add_railing_segment(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	height: float = 1.05,
	with_pale_cap: bool = true
) -> void:
	var steel := F21MaterialsScript.soot_steel_truss()
	var curb := F21MaterialsScript.pale_pit_curb_and_rail()
	var delta := p1 - p0
	var horiz_len := Vector2(delta.x, delta.z).length()
	var seg_len := delta.length()
	if seg_len < 0.12:
		return

	var mid := (p0 + p1) * 0.5
	var yaw := atan2(delta.x, delta.z)
	var pitch := -atan2(delta.y, maxf(0.001, horiz_len))

	var rail_root := Node3D.new()
	rail_root.name = node_name
	rail_root.position = mid
	rail_root.rotation = Vector3(0.0, yaw, 0.0)
	rail_root.set_meta(GENERATED_META, true)
	parent.add_child(rail_root)

	# 上扶手、中横杆、踢脚板
	for idx: int in range(3):
		var y_off: float = height if idx == 0 else (height * 0.52 if idx == 1 else 0.10)
		var bar_h: float = 0.055 if idx == 0 else (0.04 if idx == 1 else 0.14)
		var bar_w: float = 0.065 if idx == 0 else (0.045 if idx == 1 else 0.035)
		var mat: Material = curb if (idx == 0 and with_pale_cap) else steel
		var mi := MeshInstance3D.new()
		mi.name = "Bar_%d" % idx
		var bm := BoxMesh.new()
		bm.size = Vector3(bar_w, bar_h, seg_len)
		mi.mesh = bm
		mi.material_override = mat
		mi.position = Vector3(0.0, y_off, 0.0)
		mi.rotation = Vector3(pitch, 0.0, 0.0)
		mi.set_meta(GENERATED_META, true)
		rail_root.add_child(mi)

	# 均匀立柱
	var post_count := maxi(2, int(ceil(seg_len / 1.8)) + 1)
	for i: int in range(post_count):
		var t: float = float(i) / float(post_count - 1)
		var pt := p0.lerp(p1, t)
		_add_box(
			parent,
			"%s_Post_%d" % [node_name, i],
			pt + Vector3(0.0, height * 0.5, 0.0),
			Vector3(0.065, height, 0.065),
			steel,
			false
		)


func _add_ramp_z(
	parent: Node3D,
	node_name: String,
	x_center: float,
	width: float,
	z_start: float,
	y_start: float,
	z_end: float,
	y_end: float,
	deck_mat: Material,
	rail_west: bool = true,
	rail_east: bool = true,
	solid_masonry_under: bool = false
) -> void:
	## 沿 Z 轴倾斜的平滑斜坡（带真实 walkable BoxShape3D 碰撞、下嵌钢纵梁、泛白边沿与铸铁扶手）
	var steel := F21MaterialsScript.soot_steel_truss()
	var curb := F21MaterialsScript.pale_pit_curb_and_rail()
	var brick := F21MaterialsScript.sooty_fire_brick()

	var dz := z_end - z_start
	var dy := y_end - y_start
	var run := absf(dz)
	var slope_len := sqrt(run * run + dy * dy)
	# Godot BoxMesh 沿 +Z 为前，绕 X 轴旋转 pitch 使 +Z 端抬升/下降
	var pitch_rad := -atan2(dy, dz)
	var pitch_deg := rad_to_deg(pitch_rad)
	var mid := Vector3(x_center, (y_start + y_end) * 0.5, (z_start + z_end) * 0.5)

	var thick := 0.24
	var normal_down := Vector3(0.0, -cos(pitch_rad), -sin(pitch_rad))

	# 主斜坡走道与平滑 Clip 碰撞体
	_add_box(
		parent,
		node_name + "_Slab",
		mid + normal_down * (thick * 0.5),
		Vector3(width, thick, slope_len),
		deck_mat,
		true,
		true,
		Vector3(pitch_deg, 0.0, 0.0)
	)

	# 双侧下嵌工字斜纵梁（深 0.36m）
	for sx: float in [-1.0, 1.0]:
		var gx := x_center + sx * (width * 0.5 - 0.10)
		_add_box(
			parent,
			"%s_Stringer_%s" % [node_name, "E" if sx > 0.0 else "W"],
			Vector3(gx, mid.y, mid.z) + normal_down * (thick + 0.18),
			Vector3(0.14, 0.36, slope_len),
			steel,
			false,
			true,
			Vector3(pitch_deg, 0.0, 0.0)
		)
		# 28mm 泛白防滑踏沿边条
		_add_box(
			parent,
			"%s_Edge_%s" % [node_name, "E" if sx > 0.0 else "W"],
			Vector3(x_center + sx * (width * 0.5 - 0.025), mid.y, mid.z) + normal_down * 0.014,
			Vector3(0.05, 0.028, slope_len),
			curb,
			false,
			true,
			Vector3(pitch_deg, 0.0, 0.0)
		)

	# 阶梯式防滑横肋（纯视觉增强工业铸铁踏感，碰撞保持平滑 Clip）
	var rib_count := int(floor(slope_len / 0.65))
	for i: int in range(1, rib_count):
		var t := float(i) / float(rib_count)
		var rp := Vector3(x_center, lerpf(y_start, y_end, t), lerpf(z_start, z_end, t))
		_add_box(
			parent,
			"%s_Rib_%d" % [node_name, i],
			rp + Vector3(0.0, 0.008, 0.0),
			Vector3(width - 0.14, 0.016, 0.045),
			curb if (i % 4 == 0) else steel,
			false
		)

	# 下方支撑结构（实心耐火砖基座或钢支撑立柱，杜绝悬空）
	var base_y := minf(y_start, y_end)
	if solid_masonry_under:
		var steps := 5
		var seg_dz := dz / float(steps)
		for i: int in range(steps):
			var t_mid := (float(i) + 0.5) / float(steps)
			var top_y := lerpf(y_start, y_end, t_mid) - 0.28
			var h := maxf(0.25, top_y - base_y)
			_add_box(
				parent,
				"%s_BrickCheek_%d" % [node_name, i],
				Vector3(x_center, base_y + h * 0.5, lerpf(z_start, z_end, t_mid)),
				Vector3(width - 0.06, h, absf(seg_dz) + 0.06),
				brick,
				false
			)
	else:
		for f_t: float in [0.33, 0.67]:
			var py := lerpf(y_start, y_end, f_t) - 0.42
			var pz := lerpf(z_start, z_end, f_t)
			var col_h := maxf(0.4, py - base_y)
			for sx: float in [-1.0, 1.0]:
				_add_box(
					parent,
					"%s_SupportCol_%d_%s" % [node_name, int(f_t * 100.0), "E" if sx > 0.0 else "W"],
					Vector3(x_center + sx * (width * 0.5 - 0.12), base_y + col_h * 0.5, pz),
					Vector3(0.16, col_h, 0.16),
					steel,
					false
				)

	# 扶手
	if rail_west:
		_add_railing_segment(
			parent,
			node_name + "_RailW",
			Vector3(x_center - width * 0.5 + 0.04, y_start, z_start),
			Vector3(x_center - width * 0.5 + 0.04, y_end, z_end)
		)
	if rail_east:
		_add_railing_segment(
			parent,
			node_name + "_RailE",
			Vector3(x_center + width * 0.5 - 0.04, y_start, z_start),
			Vector3(x_center + width * 0.5 - 0.04, y_end, z_end)
		)


func _add_quartz_wayfinding_strip(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size_xz: Vector2
) -> void:
	## 1900 无黄漆路标：浅白石英砂撒漏带与 4m 网格白线
	_add_box(
		parent,
		node_name,
		Vector3(pos.x, pos.y + 0.012, pos.z),
		Vector3(size_xz.x, 0.024, size_xz.y),
		F21MaterialsScript.quartz_sand_wayfinding(),
		false
	)


func _add_tonnage_signpost(parent: Node3D, node_name: String, pos: Vector3, facing_x: float = 1.0) -> void:
	var steel := F21MaterialsScript.soot_steel_truss()
	var brass := F21MaterialsScript.brass_lever_and_tonnage_plate()
	_add_box(parent, node_name + "_Post", pos + Vector3(0.0, 0.85, 0.0), Vector3(0.09, 1.7, 0.09), steel, false)
	_add_box(
		parent,
		node_name + "_Plate",
		pos + Vector3(facing_x * 0.06, 1.48, 0.0),
		Vector3(0.05, 0.36, 0.54),
		brass,
		false
	)


# =============================================================================
# 1. 南北两端山墙内侧常驻横向天桥（Z=2.0m 与 Z=46.0m，标高 E2=+8.0m）
# =============================================================================

func _build_gable_transverse_bridges(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "GableTransverseBridges_E2"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var steel := F21MaterialsScript.soot_steel_truss()
	var floor_mat := F21MaterialsScript.molding_sand_floor()
	var curb := F21MaterialsScript.pale_pit_curb_and_rail()
	var glass := F21MaterialsScript.graphite_smeared_glass() if variant_mode == 2 else F21MaterialsScript.cab_glass_pane()

	# 南北两端山墙内侧 Z=2.0m 与 Z=46.0m，横跨 X in [3.2 .. 20.8]（总长 17.6m，宽 1.8m）
	for end_idx: int in range(2):
		var z_c: float = 2.0 if end_idx == 0 else 46.0
		var tag := "North" if end_idx == 0 else "South"
		var inward_z: float = 1.0 if end_idx == 0 else -1.0

		# 主桥面（实心工业钢板 + 下嵌 0.65m 深铆接桁架纵梁 + walkable 碰撞）
		_add_walkable_deck(
			grp,
			"GableBridge_%s" % tag,
			Vector3(12.0, E2, z_c),
			Vector2(17.6, 1.8),
			0.24,
			floor_mat,
			0.65
		)

		# 浅白石英砂防滑中线指引带（连接东西 E2 轨道廊）
		_add_quartz_wayfinding_strip(
			grp,
			"GableBridge_%s_QuartzLine" % tag,
			Vector3(12.0, E2, z_c),
			Vector2(16.8, 0.34)
		)

		# 桥底重型钢桁架腹杆与斜撑（杜绝薄片观感）
		var truss_y := E2 - 0.58
		var bay_count := 8
		var x0 := 3.6
		var bay_w := 16.8 / float(bay_count)
		for b: int in range(bay_count):
			var bx := x0 + (float(b) + 0.5) * bay_w
			# 下弦杆横撑
			_add_box(
				grp,
				"GableBridge_%s_CrossTie_%d" % [tag, b],
				Vector3(bx, truss_y - 0.22, z_c),
				Vector3(0.14, 0.14, 1.72),
				steel,
				false
			)
			# 两侧桁架斜腹杆
			var diag_rot := 32.0 if (b % 2 == 0) else -32.0
			for sz: float in [-0.82, 0.82]:
				_add_box(
					grp,
					"GableBridge_%s_Diag_%d_%s" % [tag, b, "S" if sz > 0.0 else "N"],
					Vector3(bx, truss_y, z_c + sz),
					Vector3(1.15, 0.11, 0.10),
					steel,
					false,
					true,
					Vector3(0.0, 0.0, diag_rot)
				)

		# 两端山墙钢牛腿斜撑与主柱落地托架（锚固于 X=4.5 与 X=19.5 行车柱线）
		for sx: float in [-1.0, 1.0]:
			var col_x := 4.5 if sx < 0.0 else 19.5
			var brace_x := col_x - sx * 1.15
			_add_box(
				grp,
				"GableBridge_%s_KneeBrace_%s" % [tag, "W" if sx < 0.0 else "E"],
				Vector3(brace_x, E2 - 1.55, z_c),
				Vector3(2.4, 0.24, 1.55),
				steel,
				false,
				true,
				Vector3(0.0, 0.0, -sx * 38.0)
			)
			# 落地重型箱形柱锚固到 E0
			_add_box(
				grp,
				"GableBridge_%s_EndPier_%s" % [tag, "W" if sx < 0.0 else "E"],
				Vector3(col_x, E2 * 0.5 - 0.12, z_c),
				Vector3(0.46, E2 - 0.24, 0.56),
				steel,
				false
			)

		# 外侧（靠山墙侧）连续护栏 + 山墙高窗观察格栅玻璃
		var wall_side_z := z_c - inward_z * 0.86
		_add_railing_segment(
			grp,
			"GableBridge_%s_OuterRail" % tag,
			Vector3(3.4, E2, wall_side_z),
			Vector3(20.6, E2, wall_side_z)
		)
		# 山墙侧高窗透光/涂黑工业玻璃护屏
		_add_box(
			grp,
			"GableBridge_%s_WindowScreen" % tag,
			Vector3(12.0, E2 + 1.85, wall_side_z - inward_z * 0.22),
			Vector3(12.0, 1.9, 0.06),
			glass,
			false,
			false
		)

		# 内侧（面朝主厅行车侧）护栏：中央留 1.4m 行车登桥链门缺口（X: 11.3..12.7）
		var hall_side_z := z_c + inward_z * 0.86
		_add_railing_segment(
			grp,
			"GableBridge_%s_InnerRailW" % tag,
			Vector3(4.8, E2, hall_side_z),
			Vector3(11.3, E2, hall_side_z)
		)
		_add_railing_segment(
			grp,
			"GableBridge_%s_InnerRailE" % tag,
			Vector3(12.7, E2, hall_side_z),
			Vector3(19.2, E2, hall_side_z)
		)
		# 登桥缺口 28mm 亮钢跳边与黄铜吨位/安全铭牌
		_add_box(
			grp,
			"GableBridge_%s_GateLip" % tag,
			Vector3(12.0, E2 + 0.016, hall_side_z),
			Vector3(1.4, 0.032, 0.14),
			curb,
			false
		)
		_add_tonnage_signpost(grp, "GableBridge_%s_Sign" % tag, Vector3(11.15, E2, hall_side_z), 1.0)


# =============================================================================
# 2. 东西 E2(+8.0m) 牛腿轨道检修廊（与南北山墙天桥闭环连通）
# =============================================================================

func _build_e2_corbel_runway_galleries(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "E2CorbelRunwayGalleries"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var steel := F21MaterialsScript.soot_steel_truss()
	var floor_mat := F21MaterialsScript.molding_sand_floor()
	var curb := F21MaterialsScript.pale_pit_curb_and_rail()

	# 西廊 X in [3.4..4.8]（中心 4.1），东廊 X in [19.2..20.6]（中心 19.9），Z in [2.9..45.1]
	for side: float in [-1.0, 1.0]:
		var x_c: float = 4.1 if side < 0.0 else 19.9
		var hall_edge_x: float = 4.76 if side < 0.0 else 19.24
		var tag := "West" if side < 0.0 else "East"

		_add_walkable_deck(
			grp,
			"CorbelGallery_%s" % tag,
			Vector3(x_c, E2, 24.0),
			Vector2(1.4, 42.2),
			0.22,
			floor_mat,
			0.48
		)
		# 每 6m 设牛腿钢托架锚固至行车柱
		for iz: int in range(7):
			var bz := 6.0 + float(iz) * 6.0
			_add_box(
				grp,
				"CorbelBracket_%s_%d" % [tag, iz],
				Vector3(x_c - side * 0.25, E2 - 0.85, bz),
				Vector3(1.15, 0.22, 0.24),
				steel,
				false,
				true,
				Vector3(0.0, 0.0, side * 34.0)
			)

		# 面朝主厅侧护栏，在 Z=12, 24, 36 留 1.4m 行车驾驶室/大梁检修登桥缺口
		var segs: Array[Vector2] = [
			Vector2(2.9, 11.3),
			Vector2(12.7, 23.3),
			Vector2(24.7, 35.3),
			Vector2(36.7, 45.1),
		]
		for si: int in range(segs.size()):
			var z0: float = segs[si].x
			var z1: float = segs[si].y
			_add_railing_segment(
				grp,
				"CorbelRail_%s_%d" % [tag, si],
				Vector3(hall_edge_x, E2, z0),
				Vector3(hall_edge_x, E2, z1)
			)
		# 登桥缺口亮钢跳边
		for gz: float in [12.0, 24.0, 36.0]:
			_add_box(
				grp,
				"CorbelGateLip_%s_%d" % [tag, int(gz)],
				Vector3(hall_edge_x, E2 + 0.016, gz),
				Vector3(0.14, 0.032, 1.4),
				curb,
				false
			)


# =============================================================================
# 3. 东西副跨南北端双向 20° 钢折返坡（E0→E1→E2→E3，避开主厅行车包络）
# =============================================================================

func _build_side_aisle_switchback_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "SideAisleSwitchbackRamps_20Deg"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var floor_mat := F21MaterialsScript.molding_sand_floor()
	var steel := F21MaterialsScript.soot_steel_truss()

	# 单段 run = 11.0m, dy = 4.0m => atan(4/11) = 19.98° (严格 20° <= 28°)
	# 西副跨 X in [1.0..3.6]（外侧道 x=1.65，内侧道 x=3.05）；
	# 东副跨 X in [20.4..23.0]（外侧道 x=22.35，内侧道 x=20.95）。
	for side: float in [-1.0, 1.0]:
		var side_tag := "West" if side < 0.0 else "East"
		var x_outer: float = 1.65 if side < 0.0 else 22.35
		var x_inner: float = 3.05 if side < 0.0 else 20.95
		var x_land_c: float = 2.35 if side < 0.0 else 21.65

		for end_sign: float in [-1.0, 1.0]:
			var end_tag := "North" if end_sign < 0.0 else "South"
			var z_near: float = 5.5 if end_sign < 0.0 else 42.5
			var z_far: float = 16.5 if end_sign < 0.0 else 31.5
			var z_land_far: float = 17.65 if end_sign < 0.0 else 30.35
			var z_land_near: float = 4.2 if end_sign < 0.0 else 43.8
			var prefix := "%s_%s" % [side_tag, end_tag]

			# E0 入口浅白石英砂登梯路标
			_add_quartz_wayfinding_strip(
				grp,
				"%s_E0_QuartzMarker" % prefix,
				Vector3(x_outer, E0, z_near - end_sign * 0.9),
				Vector2(1.4, 1.6)
			)
			_add_tonnage_signpost(
				grp,
				"%s_E0_Sign" % prefix,
				Vector3(x_outer - side * 0.65, E0, z_near - end_sign * 0.6),
				-side
			)

			# 第 1 段：E0(0m) -> E1(+4m)（沿外侧道）
			_add_ramp_z(
				grp,
				"%s_Flight_E0_E1" % prefix,
				x_outer, 1.28,
				z_near, E0,
				z_far, E1,
				floor_mat,
				true, true, false
			)
			# E1 折返休息台（宽 2.7m × 长 2.3m）
			_add_walkable_deck(
				grp,
				"%s_Landing_E1" % prefix,
				Vector3(x_land_c, E1, z_land_far),
				Vector2(2.7, 2.3),
				0.22,
				floor_mat,
				0.40
			)
			_add_quartz_wayfinding_strip(
				grp,
				"%s_E1_QuartzMarker" % prefix,
				Vector3(x_land_c, E1, z_land_far),
				Vector2(2.1, 0.55)
			)

			# 第 2 段：E1(+4m) -> E2(+8m)（沿内侧道折返至山墙天桥端）
			_add_ramp_z(
				grp,
				"%s_Flight_E1_E2" % prefix,
				x_inner, 1.28,
				z_far, E1,
				z_near, E2,
				floor_mat,
				true, true, false
			)
			# E2 折返平台（宽 3.8m × 长 2.6m，直接对接山墙横向天桥与 E2 牛腿廊）
			var e2_x_c: float = 2.9 if side < 0.0 else 21.1
			_add_walkable_deck(
				grp,
				"%s_Landing_E2" % prefix,
				Vector3(e2_x_c, E2, z_land_near),
				Vector2(3.8, 2.6),
				0.24,
				floor_mat,
				0.44
			)
			_add_quartz_wayfinding_strip(
				grp,
				"%s_E2_QuartzMarker" % prefix,
				Vector3(e2_x_c, E2, z_land_near),
				Vector2(3.0, 0.55)
			)

			# 第 3 段：E2(+8m) -> E3(+12m)（沿外侧道攀升至屋架层）
			_add_ramp_z(
				grp,
				"%s_Flight_E2_E3" % prefix,
				x_outer, 1.28,
				z_near, E2,
				z_far, E3,
				floor_mat,
				true, true, false
			)
			# E3 顶层休息台
			_add_walkable_deck(
				grp,
				"%s_Landing_E3" % prefix,
				Vector3(x_land_c, E3, z_land_far),
				Vector2(2.7, 2.3),
				0.22,
				floor_mat,
				0.40
			)
			_add_quartz_wayfinding_strip(
				grp,
				"%s_E3_QuartzMarker" % prefix,
				Vector3(x_land_c, E3, z_land_far),
				Vector2(2.0, 0.5)
			)

			# 折返台四角通高钢支柱（E0 落地直达 E3，确保结构传力真实）
			for pz: float in [z_land_near, z_land_far]:
				for px: float in [x_outer - side * 0.55, x_inner + side * 0.55]:
					_add_box(
						grp,
						"%s_TowerCol_%d_%d" % [prefix, int(px * 10.0), int(pz * 10.0)],
						Vector3(px, E3 * 0.5, pz),
						Vector3(0.22, E3, 0.22),
						steel,
						false
					)


# =============================================================================
# 4. 东西副跨中段 E1(+4m) 夹层连廊与 E3(+12m) 上层检修走道
# =============================================================================

func _build_side_aisle_mezzanines_and_e3_catwalks(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "SideAisleMezzaninesAndE3"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var floor_mat := F21MaterialsScript.molding_sand_floor()
	var steel := F21MaterialsScript.soot_steel_truss()

	# 连接南北折返坡休息台：Z in [18.8 .. 29.2]（长 10.4m）
	for side: float in [-1.0, 1.0]:
		var tag := "West" if side < 0.0 else "East"
		var x_c: float = 2.35 if side < 0.0 else 21.65
		var inner_x: float = 3.68 if side < 0.0 else 20.32

		# E1(+4m) 副跨中段夹层（连接炉前加料平台）
		_add_walkable_deck(
			grp,
			"MezzanineE1_%s" % tag,
			Vector3(x_c, E1, 24.0),
			Vector2(2.7, 10.4),
			0.24,
			floor_mat,
			0.42
		)
		# 中段落地钢柱
		for pz: float in [21.0, 27.0]:
			_add_box(
				grp,
				"MezzCol_%s_%d" % [tag, int(pz)],
				Vector3(inner_x, E1 * 0.5, pz),
				Vector3(0.24, E1, 0.24),
				steel,
				false
			)

		# E3(+12m) 副跨上层屋架检修连道（连接南北 E3 休息台）
		var e3_x: float = 1.75 if side < 0.0 else 22.25
		_add_walkable_deck(
			grp,
			"CatwalkE3_%s" % tag,
			Vector3(e3_x, E3, 24.0),
			Vector2(1.4, 10.4),
			0.20,
			floor_mat,
			0.36
		)
		_add_railing_segment(
			grp,
			"CatwalkE3_%s_InnerRail" % tag,
			Vector3(e3_x - side * 0.66, E3, 18.8),
			Vector3(e3_x - side * 0.66, E3, 29.2)
		)
		# E3 上层屋架悬吊钢拉杆
		for pz: float in [21.0, 24.0, 27.0]:
			_add_cyl(
				grp,
				"CatwalkE3_%s_Hanger_%d" % [tag, int(pz)],
				Vector3(e3_x - side * 0.62, E3 + 2.0, pz),
				0.04, 4.0,
				steel
			)


# =============================================================================
# 5. 炉前加料斜坡（24°，连接 E0 地坪与 E1 夹层加料台）
# =============================================================================

func _build_furnace_charging_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "FurnaceChargingRamps"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var floor_mat := F21MaterialsScript.molding_sand_floor()
	var steel := F21MaterialsScript.soot_steel_truss()
	var molten := F21MaterialsScript.molten_ladle_glow()

	# 西侧炉前加料坡：x=5.0，从 z=29.0 (E0) 爬升至 z=20.0 (E1)（run=9.0m, 23.96°）
	_add_ramp_z(
		grp,
		"WestFurnaceChargingRamp",
		5.0, 1.55,
		29.0, E0,
		20.0, E1,
		floor_mat,
		false, true, true
	)
	# 西侧 E1 炉前加料台（对接西副跨 E1 夹层 x=3.7..5.9, z=18.2..20.2）
	_add_walkable_deck(
		grp,
		"WestChargingDeck_E1",
		Vector3(4.8, E1, 19.2),
		Vector2(2.2, 2.0),
		0.24,
		floor_mat,
		0.42
	)
	_add_quartz_wayfinding_strip(grp, "WestCharging_QuartzE0", Vector3(5.0, E0, 29.7), Vector2(1.4, 1.2))
	# 炉口耐火微光指示槽
	_add_box(grp, "WestCharging_FurnaceLipGlow", Vector3(3.75, E1 + 0.45, 19.2), Vector3(0.16, 0.72, 1.1), molten, false, false)

	# 东侧炉前加料坡：x=19.0，从 z=19.0 (E0) 爬升至 z=28.0 (E1)（run=9.0m, 23.96°）
	_add_ramp_z(
		grp,
		"EastFurnaceChargingRamp",
		19.0, 1.55,
		19.0, E0,
		28.0, E1,
		floor_mat,
		true, false, true
	)
	# 东侧 E1 炉前加料台（对接东副跨 E1 夹层 x=18.1..20.3, z=27.8..29.8）
	_add_walkable_deck(
		grp,
		"EastChargingDeck_E1",
		Vector3(19.2, E1, 28.8),
		Vector2(2.2, 2.0),
		0.24,
		floor_mat,
		0.42
	)
	_add_quartz_wayfinding_strip(grp, "EastCharging_QuartzE0", Vector3(19.0, E0, 18.3), Vector2(1.4, 1.2))
	_add_box(grp, "EastCharging_FurnaceLipGlow", Vector3(20.25, E1 + 0.45, 28.8), Vector3(0.16, 0.72, 1.1), molten, false, false)

	# 加料台下方重型支柱
	for pt: Vector3 in [Vector3(5.75, E1 * 0.5, 18.35), Vector3(18.25, E1 * 0.5, 29.65)]:
		_add_box(grp, "ChargingDeckCol_%d" % int(pt.x), pt, Vector3(0.28, E1, 0.28), steel, false)


# =============================================================================
# 6. E-1(-4.0m) 冷却坑 26° 逃生坡与 E0 砂坑外环干道
# =============================================================================

func _build_cooling_pit_perimeter_and_escape_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "CoolingPitAndEscapeRamps_26Deg"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var floor_mat := F21MaterialsScript.molding_sand_floor()
	var curb := F21MaterialsScript.pale_pit_curb_and_rail()
	var brick := F21MaterialsScript.sooty_fire_brick()

	# 冷却坑边界：X in [7.2..16.8]（宽 9.6m），Z in [10.0..38.0]（长 28.0m），底标高 E-1 = -4.0m
	# 1) E0 砂坑外环干道（北、南、西、东四向合围，实心混凝土+砖基座+walkable 碰撞）
	_add_walkable_deck(grp, "PitPerimeter_NorthRoad", Vector3(12.0, E0, 5.0), Vector2(16.0, 10.0), 0.35, floor_mat, 0.0)
	_add_walkable_deck(grp, "PitPerimeter_SouthRoad", Vector3(12.0, E0, 43.0), Vector2(16.0, 10.0), 0.35, floor_mat, 0.0)
	_add_walkable_deck(grp, "PitPerimeter_WestRoad", Vector3(5.85, E0, 24.0), Vector2(2.7, 28.0), 0.35, floor_mat, 0.0)
	_add_walkable_deck(grp, "PitPerimeter_EastRoad", Vector3(18.15, E0, 24.0), Vector2(2.7, 28.0), 0.35, floor_mat, 0.0)

	# 砂坑四向混凝土坑沿压顶（28mm 亮沿）与浅白石英砂外环导引带
	_add_box(grp, "PitCurb_North", Vector3(12.0, E0 + 0.02, 9.88), Vector3(10.0, 0.08, 0.24), curb, false)
	_add_box(grp, "PitCurb_South", Vector3(12.0, E0 + 0.02, 38.12), Vector3(10.0, 0.08, 0.24), curb, false)
	_add_box(grp, "PitCurb_West", Vector3(7.08, E0 + 0.02, 24.0), Vector3(0.24, 0.08, 28.0), curb, false)
	_add_box(grp, "PitCurb_East", Vector3(16.92, E0 + 0.02, 24.0), Vector3(0.24, 0.08, 28.0), curb, false)

	_add_quartz_wayfinding_strip(grp, "PitPerimeter_QuartzW", Vector3(6.45, E0, 24.0), Vector2(0.28, 28.4))
	_add_quartz_wayfinding_strip(grp, "PitPerimeter_QuartzE", Vector3(17.55, E0, 24.0), Vector2(0.28, 28.4))

	# 冷却坑内壁耐火红砖挡土墙（E-1 -> E0，高 4.0m）
	_add_box(grp, "PitWall_North", Vector3(12.0, -2.0, 9.8), Vector3(10.0, 4.0, 0.4), brick, false)
	_add_box(grp, "PitWall_South", Vector3(12.0, -2.0, 38.2), Vector3(10.0, 4.0, 0.4), brick, false)
	_add_box(grp, "PitWall_West", Vector3(7.0, -2.0, 24.0), Vector3(0.4, 4.0, 28.0), brick, false)
	_add_box(grp, "PitWall_East", Vector3(17.0, -2.0, 24.0), Vector3(0.4, 4.0, 28.0), brick, false)

	# E-1(-4.0m) 冷却坑底环周防软锁可走底板（walkable）
	_add_walkable_deck(grp, "PitFloor_NorthApron", Vector3(12.0, E_PIT, 14.5), Vector2(9.4, 9.0), 0.30, floor_mat, 0.0)
	_add_walkable_deck(grp, "PitFloor_SouthApron", Vector3(12.0, E_PIT, 33.5), Vector2(9.4, 9.0), 0.30, floor_mat, 0.0)
	_add_walkable_deck(grp, "PitFloor_WestDuckboard", Vector3(8.15, E_PIT + 0.12, 24.0), Vector2(1.7, 10.2), 0.24, floor_mat, 0.0)
	_add_walkable_deck(grp, "PitFloor_EastDuckboard", Vector3(15.85, E_PIT + 0.12, 24.0), Vector2(1.7, 10.2), 0.24, floor_mat, 0.0)

	# 2) 北/南双向 26° 冷却坑逃生坡（run = 8.20m, dy = 4.0m => 26.00° <= 28°）
	# 北逃生坡：沿坑西壁 x=8.10，从坑底 z=18.4 (E-1) 升至北外环干道 z=10.2 (E0)
	_add_ramp_z(
		grp,
		"PitEscapeRamp_North_26Deg",
		8.10, 1.50,
		18.4, E_PIT,
		10.2, E0,
		floor_mat,
		false, true, true
	)
	_add_quartz_wayfinding_strip(grp, "PitEscape_North_QuartzTop", Vector3(8.10, E0, 9.4), Vector2(1.4, 1.2))
	_add_quartz_wayfinding_strip(grp, "PitEscape_North_QuartzBot", Vector3(8.10, E_PIT, 19.1), Vector2(1.4, 1.2))

	# 南逃生坡：沿坑东壁 x=15.90，从坑底 z=29.6 (E-1) 升至南外环干道 z=37.8 (E0)
	_add_ramp_z(
		grp,
		"PitEscapeRamp_South_26Deg",
		15.90, 1.50,
		29.6, E_PIT,
		37.8, E0,
		floor_mat,
		true, false, true
	)
	_add_quartz_wayfinding_strip(grp, "PitEscape_South_QuartzTop", Vector3(15.90, E0, 38.6), Vector2(1.4, 1.2))
	_add_quartz_wayfinding_strip(grp, "PitEscape_South_QuartzBot", Vector3(15.90, E_PIT, 28.9), Vector2(1.4, 1.2))

	# 砂坑东西两侧安全护栏（在逃生坡口与中段留操作缺口）
	_add_railing_segment(grp, "PitEdgeRail_W1", Vector3(7.05, E0, 10.2), Vector3(7.05, E0, 22.8))
	_add_railing_segment(grp, "PitEdgeRail_W2", Vector3(7.05, E0, 25.2), Vector3(7.05, E0, 37.8))
	_add_railing_segment(grp, "PitEdgeRail_E1", Vector3(16.95, E0, 10.2), Vector3(16.95, E0, 22.8))
	_add_railing_segment(grp, "PitEdgeRail_E2", Vector3(16.95, E0, 25.2), Vector3(16.95, E0, 37.8))


# =============================================================================
# 7. 三变体专属构筑（B_QuenchDropX3 / C_BlueFlameBlastJam）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	if variant_mode == 0:
		return

	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var steel := F21MaterialsScript.soot_steel_truss()
	var floor_mat := F21MaterialsScript.molding_sand_floor()

	if variant_mode == 1:
		# B_QuenchDropX3：淬火池暗水面 + X3 中跨钢格栅应急跨越桥 + 淬火红热铸件微光
		var water := F21MaterialsScript.quench_pool_water()
		var molten := F21MaterialsScript.molten_ladle_glow()

		# 中央淬火池水面（标高 -3.55m，cast_shadow = false，四周干式鸭板仍可绕行逃生）
		_add_box(
			grp,
			"QuenchPoolSurface",
			Vector3(12.0, E_PIT + 0.45, 24.0),
			Vector3(5.8, 0.08, 10.4),
			water,
			false,
			false
		)
		# 池中刚落料的红热铸件微光
		_add_box(
			grp,
			"QuenchHotCastingGlow",
			Vector3(12.0, E_PIT + 0.55, 24.0),
			Vector3(1.4, 0.65, 1.4),
			molten,
			false,
			false
		)
		# X3（Z=24.0m）跨冷却坑应急钢格栅跨越桥（E0 标高，直连东西外环干道）
		_add_walkable_deck(
			grp,
			"QuenchDrop_X3_CrossBridge",
			Vector3(12.0, E0, 24.0),
			Vector2(10.0, 1.8),
			0.22,
			floor_mat,
			0.48
		)
		_add_railing_segment(grp, "X3_BridgeRail_N", Vector3(7.2, E0, 23.15), Vector3(16.8, E0, 23.15))
		_add_railing_segment(grp, "X3_BridgeRail_S", Vector3(7.2, E0, 24.85), Vector3(16.8, E0, 24.85))
		_add_quartz_wayfinding_strip(grp, "X3_Bridge_Quartz", Vector3(12.0, E0, 24.0), Vector2(9.2, 0.32))

	elif variant_mode == 2:
		# C_BlueFlameBlastJam：焦炉煤气青焰泄压火舌 + 山墙天桥防爆挡烟隔板与应急绕行指引
		var blue_flame := F21MaterialsScript.blue_flame_hazard_glow()
		var smeared := F21MaterialsScript.graphite_smeared_glass()

		# 西侧炉前加料口与东侧廊边青焰火舌（非阻塞路径，留足绕行宽度）
		_add_box(
			grp,
			"BlueFlame_WestFurnaceVent",
			Vector3(3.65, E1 + 1.15, 20.4),
			Vector3(0.45, 2.1, 1.25),
			blue_flame,
			false,
			false
		)
		_add_box(
			grp,
			"BlueFlame_EastRunwayLeak",
			Vector3(20.45, E2 + 0.95, 24.0),
			Vector3(0.35, 1.7, 1.4),
			blue_flame,
			false,
			false
		)
		# 南北山墙天桥上悬防爆挡烟折板与石墨涂黑防倒影观察窗
		for z_c: float in [2.0, 46.0]:
			_add_box(
				grp,
				"BlastBaffle_%d" % int(z_c),
				Vector3(12.0, E2 + 2.65, z_c),
				Vector3(14.0, 0.75, 0.14),
				steel,
				false
			)
			_add_box(
				grp,
				"BlastSmearedShield_%d" % int(z_c),
				Vector3(8.5, E2 + 1.15, z_c + (0.88 if z_c < 24.0 else -0.88)),
				Vector3(2.8, 1.1, 0.08),
				smeared,
				false
			)
		# 冷却坑北逃生坡口应急青焰警示灯柱
		_add_cyl(grp, "BlastBeaconPost", Vector3(6.8, E0 + 1.1, 10.0), 0.07, 2.2, steel)
		_add_box(grp, "BlastBeaconGlow", Vector3(6.8, E0 + 2.25, 10.0), Vector3(0.28, 0.28, 0.28), blue_flame, false, false)
