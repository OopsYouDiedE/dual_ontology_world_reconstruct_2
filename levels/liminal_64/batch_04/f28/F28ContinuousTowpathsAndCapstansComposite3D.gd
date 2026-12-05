@tool
class_name F28ContinuousTowpathsAndCapstansComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F28 · 五级阶梯船闸（S05-09，20×48×20m）SA-05 组合构件：
## 1. 东西两岸并行连续 11.3° 挽马纤道长坡（X∈[1.0..5.2] 与 X∈[14.8..19.0]，Z∈[4..44]，y: 0→8m 零断口贯通），配防滑横条与 28mm 泛白闸沿；
## 2. 5 级闸室侧翼泄水暗渠检修道与 6 组人字门黄铜绞盘操作台/平衡木（铁栏在平衡木与门桥口留 1.2m 缺口）；
## 3. 白碱水线、浅白弧形踩带、白瓷 1–5 级标牌与 2400K 绞盘防风煤气灯；
## 4. 三变体（A_Canonical / B_WavefrontSurgeLK4 / C_WaterHammerBreach），全量 F28Materials，真实碰撞（walkable 组）。

const F28MaterialsScript = preload("res://levels/liminal_64/batch_04/f28/F28Materials.gd")

@export_enum("A_Canonical", "B_WavefrontSurgeLK4", "C_WaterHammerBreach")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 20.0
const AREA_L := 48.0
const E_BASE := -4.0
const Z_SOUTH := 44.0
const Z_NORTH := 4.0
const Y_SOUTH := 0.0
const Y_NORTH := 8.0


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


func _towpath_y(z: float) -> float:
	var t := clampf((Z_SOUTH - z) / (Z_SOUTH - Z_NORTH), 0.0, 1.0)
	return lerpf(Y_SOUTH, Y_NORTH, t)


func rebuild() -> void:
	_clear_generated_children()
	var root := Node3D.new()
	root.name = "F28ContinuousTowpathsAndCapstansRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_continuous_11deg_towpaths(root)
	_build_six_capstan_pads_and_balance_beams(root)
	_build_five_chamber_sluice_culverts_and_plaques(root)
	_build_lock_railings_and_end_bridges(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F28Materials，可走面入 walkable 组）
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


func _add_iron_railing(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	height: float = 1.00
) -> void:
	var iron := F28MaterialsScript.black_oak_miter_gate()
	var coping := F28MaterialsScript.pale_coping_and_footbridge()
	var seg_len := (p1 - p0).length()
	if seg_len < 0.15:
		return
	var posts := maxi(2, int(ceil(seg_len / 1.9)) + 1)
	for i: int in range(posts):
		var t := float(i) / float(posts - 1)
		var pt := p0.lerp(p1, t)
		_add_box(parent, "%s_Post_%d" % [node_name, i], pt + Vector3(0.0, height * 0.5, 0.0), Vector3(0.06, height, 0.06), iron, false)
	_add_segment_cyl(parent, node_name + "_TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.032, coping)
	_add_segment_cyl(parent, node_name + "_MidRail", p0 + Vector3(0.0, height * 0.50, 0.0), p1 + Vector3(0.0, height * 0.50, 0.0), 0.022, iron)


# =============================================================================
# 1. 东西两岸并行连续 11.3° 挽马纤道长坡（X∈[1.0..5.2] 与 X∈[14.8..19.0]，Z∈[4..44]）
# =============================================================================

func _build_continuous_11deg_towpaths(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "ContinuousTowpaths_11Deg"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var towpath := F28MaterialsScript.granite_towpath()
	var coping := F28MaterialsScript.pale_coping_and_footbridge()
	var wall := F28MaterialsScript.wet_dark_masonry_wall()

	# Z: 44.0 (y=0.0) -> 4.0 (y=8.0): dz = -40.0, dy = +8.0 => atan(8/40) = 11.31°
	var dz := Z_NORTH - Z_SOUTH
	var dy := Y_NORTH - Y_SOUTH
	var slope_len := sqrt(dz * dz + dy * dy)
	var pitch_rad := -atan2(dy, dz)
	var pitch_deg := rad_to_deg(pitch_rad)
	var thick := 0.28
	var normal_down := Vector3(0.0, -cos(pitch_rad), -sin(pitch_rad))

	for side: float in [-1.0, 1.0]:
		var stag := "West" if side < 0.0 else "East"
		var xc: float = 3.1 if side < 0.0 else 16.9
		var inner_x: float = 5.10 if side < 0.0 else 14.90
		var mid := Vector3(xc, (Y_SOUTH + Y_NORTH) * 0.5, (Z_SOUTH + Z_NORTH) * 0.5)

		# 连续零断口挽马纤道主坡面（宽 4.2m，walkable 平滑 Clip）
		_add_box(
			grp,
			"Towpath_%s_MainSlope" % stag,
			mid + normal_down * (thick * 0.5),
			Vector3(4.2, thick, slope_len),
			towpath,
			true,
			true,
			Vector3(pitch_deg, 0.0, 0.0)
		)
		# 28mm 泛白闸沿（临闸室侧连续跳边）
		_add_box(
			grp,
			"Towpath_%s_PaleCopingEdge" % stag,
			Vector3(inner_x, mid.y, mid.z) - normal_down * 0.014,
			Vector3(0.24, 0.028, slope_len),
			coping,
			false,
			true,
			Vector3(pitch_deg, 0.0, 0.0)
		)

		# 挽马防滑花岗岩横条（每 1.0m 一道，视觉微凸不破坏平滑 Clip）
		var cleat_count := 38
		for ci: int in range(1, cleat_count):
			var t := float(ci) / float(cleat_count)
			var cz := lerpf(Z_SOUTH, Z_NORTH, t)
			var cy := lerpf(Y_SOUTH, Y_NORTH, t)
			_add_box(
				grp,
				"Towpath_%s_Cleat_%d" % [stag, ci],
				Vector3(xc, cy + 0.009, cz),
				Vector3(3.4, 0.018, 0.09),
				coping if (ci % 4 == 0) else wall,
				false
			)

		# 下方阶梯式实心重力块石闸墙（落地至 E_BASE=-4.0m，杜绝任何悬空）
		var wall_segs := 10
		var seg_z := 40.0 / float(wall_segs)
		for wi: int in range(wall_segs):
			var t_mid := (float(wi) + 0.5) / float(wall_segs)
			var wz := lerpf(Z_SOUTH, Z_NORTH, t_mid)
			var top_y := lerpf(Y_SOUTH, Y_NORTH, t_mid) - 0.28
			var h := maxf(0.5, top_y - E_BASE)
			_add_box(grp, "Towpath_%s_MasonryWall_%d" % [stag, wi], Vector3(xc, E_BASE + h * 0.5, wz), Vector3(4.12, h, seg_z + 0.06), wall, false)

	# 南端平坪（Z in [44..48], y=0.0）与北端平坪（Z in [0..4], y=8.0）
	for side: float in [-1.0, 1.0]:
		var stag := "West" if side < 0.0 else "East"
		var xc: float = 3.1 if side < 0.0 else 16.9
		_add_box(grp, "SouthApron_%s" % stag, Vector3(xc, Y_SOUTH - 0.14, 46.0), Vector3(4.2, 0.28, 4.0), towpath, true)
		_add_box(grp, "SouthApronWall_%s" % stag, Vector3(xc, -2.14, 46.0), Vector3(4.12, 3.72, 3.92), wall, false)
		_add_box(grp, "NorthApron_%s" % stag, Vector3(xc, Y_NORTH - 0.14, 2.0), Vector3(4.2, 0.28, 4.0), towpath, true)
		_add_box(grp, "NorthApronWall_%s" % stag, Vector3(xc, 1.86, 2.0), Vector3(4.12, 11.72, 3.92), wall, false)


# =============================================================================
# 2. 6 组人字门黄铜绞盘操作台、平衡木、浅白弧形踩带与 2400K 防风煤气灯
# =============================================================================

func _build_six_capstan_pads_and_balance_beams(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "SixCapstanPadsAndBalanceBeams"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var oak := F28MaterialsScript.black_oak_miter_gate()
	var brass := F28MaterialsScript.brass_crank_and_plate()
	var alkali := F28MaterialsScript.alkali_waterline_band()
	var lamp := F28MaterialsScript.capstan_gaslamp_glow()
	var green_b := F28MaterialsScript.gate_beacon_green()
	var red_b := F28MaterialsScript.gate_beacon_red()

	# 6 组人字门位置：Z = 44, 36, 28, 20, 12, 4（编号 G1..G6）
	for gi: int in range(6):
		var gz := Z_SOUTH - float(gi) * 8.0
		var gy := _towpath_y(gz)
		var is_alert_gate := (variant_mode == 1 and (gi == 3 or gi == 4)) or (variant_mode == 2 and (gi == 2 or gi == 3))
		var beacon_mat: Material = red_b if is_alert_gate else green_b

		for side: float in [-1.0, 1.0]:
			var stag := "W" if side < 0.0 else "E"
			var cx: float = 4.25 if side < 0.0 else 15.75
			var pivot_x: float = 5.15 if side < 0.0 else 14.85

			# 黄铜绞盘底座、转鼓与十字摇柄
			_add_cyl(grp, "CapstanBase_G%d_%s" % [gi + 1, stag], Vector3(cx, gy + 0.14, gz - 0.85), 0.34, 0.28, oak)
			_add_cyl(grp, "CapstanDrum_G%d_%s" % [gi + 1, stag], Vector3(cx, gy + 0.62, gz - 0.85), 0.20, 0.72, brass)
			_add_box(grp, "CapstanCrankA_G%d_%s" % [gi + 1, stag], Vector3(cx, gy + 0.96, gz - 0.85), Vector3(0.95, 0.07, 0.07), brass, false)
			_add_box(grp, "CapstanCrankB_G%d_%s" % [gi + 1, stag], Vector3(cx, gy + 0.96, gz - 0.85), Vector3(0.07, 0.07, 0.95), brass, false)

			# 黑橡木包铁平衡木（从门枢横伸至纤道侧，净高 0.92m）
			_add_box(
				grp,
				"BalanceBeam_G%d_%s" % [gi + 1, stag],
				Vector3(pivot_x + side * 1.45, gy + 0.92, gz),
				Vector3(3.1, 0.24, 0.26),
				oak,
				false,
				true,
				Vector3(0.0, side * 10.0, 0.0)
			)
			# 铁齿条底座
			_add_box(grp, "GateRack_G%d_%s" % [gi + 1, stag], Vector3(pivot_x + side * 0.45, gy + 0.45, gz + 0.45), Vector3(0.95, 0.16, 0.16), oak, false)

			# 浅白弧形踩带（5 段折弧铺于平衡木推扫半径 r=2.3m 处）
			for ai: int in range(5):
				var ang := lerpf(-0.45, 0.45, float(ai) / 4.0)
				var ax := pivot_x + side * cos(ang) * 2.35
				var az := gz + sin(ang) * 2.35
				var ay := _towpath_y(az)
				_add_box(
					grp,
					"ArcTread_G%d_%s_%d" % [gi + 1, stag, ai],
					Vector3(ax, ay + 0.012, az),
					Vector3(0.36, 0.020, 0.62),
					alkali,
					false,
					true,
					Vector3(0.0, -rad_to_deg(ang) * side, 0.0)
				)

			# 2400K 绞盘防风煤气灯 + 门顶绿/红信号灯柱（仅西侧立主信号灯，东侧立防风煤气灯）
			if side < 0.0:
				_add_cyl(grp, "BeaconPost_G%d" % (gi + 1), Vector3(5.05, gy + 1.15, gz + 0.95), 0.055, 2.3, oak)
				_add_box(grp, "BeaconLight_G%d" % (gi + 1), Vector3(5.05, gy + 2.38, gz + 0.95), Vector3(0.22, 0.26, 0.22), beacon_mat, false, false)
			else:
				_add_cyl(grp, "GaslampPost_G%d" % (gi + 1), Vector3(14.95, gy + 1.15, gz + 0.95), 0.055, 2.3, oak)
				_add_box(grp, "GaslampGlow_G%d" % (gi + 1), Vector3(14.95, gy + 2.38, gz + 0.95), Vector3(0.22, 0.28, 0.22), lamp, false, false)


# =============================================================================
# 3. 每级闸室侧翼泄水暗渠检修道、白碱水线与白瓷 1–5 级标牌
# =============================================================================

func _build_five_chamber_sluice_culverts_and_plaques(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "FiveChamberCulvertsAndPlaques"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var towpath := F28MaterialsScript.granite_towpath()
	var wall := F28MaterialsScript.wet_dark_masonry_wall()
	var coping := F28MaterialsScript.pale_coping_and_footbridge()
	var brass := F28MaterialsScript.brass_crank_and_plate()
	var alkali := F28MaterialsScript.alkali_waterline_band()

	# 5 级闸室中心 Z = 40, 32, 24, 16, 8（编号 1..5）
	for ci: int in range(5):
		var cz := 40.0 - float(ci) * 8.0
		var cy := _towpath_y(cz)
		var water_y := cy - 0.95

		for side: float in [-1.0, 1.0]:
			var stag := "W" if side < 0.0 else "E"
			var outer_x: float = 0.55 if side < 0.0 else 19.45
			var inner_wall_x: float = 5.24 if side < 0.0 else 14.76

			# 侧翼泄水暗渠检修道（贴外侧 X in [0.0..1.1] 与 [18.9..20.0]，walkable，配黄铜泄水闸摇柄）
			_add_box(grp, "CulvertWalk_L%d_%s" % [ci + 1, stag], Vector3(outer_x, cy - 0.14, cz), Vector3(1.1, 0.28, 6.4), towpath, true)
			_add_box(grp, "CulvertVault_L%d_%s" % [ci + 1, stag], Vector3(outer_x, E_BASE + (cy - 0.28 - E_BASE) * 0.5, cz), Vector3(1.05, maxf(0.4, cy - 0.28 - E_BASE), 6.2), wall, false)
			_add_cyl(grp, "SluiceCrankPost_L%d_%s" % [ci + 1, stag], Vector3(outer_x + side * 0.35, cy + 0.55, cz), 0.06, 1.1, brass)
			_add_cyl(grp, "SluiceCrankWheel_L%d_%s" % [ci + 1, stag], Vector3(outer_x + side * 0.35, cy + 1.12, cz), 0.24, 0.06, brass)

			# 闸室内壁白碱水线（无黄漆自然水位标尺）
			_add_box(grp, "AlkaliWaterline_L%d_%s" % [ci + 1, stag], Vector3(inner_wall_x, water_y, cz), Vector3(0.08, 0.32, 7.2), alkali, false)

			# 白瓷 1–5 级标牌（黄铜镶框 + 对应级数 1~5 条黄铜刻度杠）
			var px := 1.18 if side < 0.0 else 18.82
			_add_box(grp, "LevelPlaqueFrame_L%d_%s" % [ci + 1, stag], Vector3(px, cy + 1.25, cz), Vector3(0.07, 0.58, 0.72), brass, false)
			_add_box(grp, "LevelPlaquePorcelain_L%d_%s" % [ci + 1, stag], Vector3(px - side * 0.03, cy + 1.25, cz), Vector3(0.03, 0.48, 0.62), coping, false)
			for bar: int in range(ci + 1):
				var bz := cz - 0.22 + float(bar) * 0.11
				_add_box(grp, "LevelTick_L%d_%s_%d" % [ci + 1, stag, bar], Vector3(px - side * 0.055, cy + 1.25, bz), Vector3(0.02, 0.30, 0.045), brass, false)


# =============================================================================
# 4. 铁栏（平衡木与门桥口留 1.2m 缺口）与南北端跨闸人行常驻桥
# =============================================================================

func _build_lock_railings_and_end_bridges(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "LockRailingsAndEndBridges"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var coping := F28MaterialsScript.pale_coping_and_footbridge()
	var oak := F28MaterialsScript.black_oak_miter_gate()

	# 沿 5 级闸室（每级长 8m）布置内缘铁栏：在每个闸门处（gz ± 0.6m）留出 1.2m 缺口供平衡木与门顶步桥通行
	for ci: int in range(5):
		var z_hi := Z_SOUTH - float(ci) * 8.0 - 0.65   # 距南闸门留 0.65m（两侧合留 >= 1.2m 缺口）
		var z_lo := Z_SOUTH - float(ci + 1) * 8.0 + 0.65
		var y_hi := _towpath_y(z_hi)
		var y_lo := _towpath_y(z_lo)
		for side: float in [-1.0, 1.0]:
			var rx: float = 5.12 if side < 0.0 else 14.88
			var stag := "W" if side < 0.0 else "E"
			_add_iron_railing(grp, "ChamberRail_L%d_%s" % [ci + 1, stag], Vector3(rx, y_hi, z_hi), Vector3(rx, y_lo, z_lo), 1.00)

	# 南端（Z=46.0, y=0.0）与北端（Z=2.0, y=8.0）常驻跨闸浅木步桥（闭合两岸零软锁环）
	for end_i: int in range(2):
		var ez: float = 46.0 if end_i == 0 else 2.0
		var ey: float = Y_SOUTH if end_i == 0 else Y_NORTH
		var etag := "South" if end_i == 0 else "North"
		_add_box(grp, "EndFootbridge_%s_Deck" % etag, Vector3(10.0, ey - 0.12, ez), Vector3(9.8, 0.24, 2.0), coping, true)
		_add_box(grp, "EndFootbridge_%s_BeamN" % etag, Vector3(10.0, ey - 0.40, ez - 0.85), Vector3(9.8, 0.34, 0.18), oak, false)
		_add_box(grp, "EndFootbridge_%s_BeamS" % etag, Vector3(10.0, ey - 0.40, ez + 0.85), Vector3(9.8, 0.34, 0.18), oak, false)
		_add_iron_railing(grp, "EndFootbridge_%s_RailN" % etag, Vector3(5.2, ey, ez - 0.94), Vector3(14.8, ey, ez - 0.94), 1.00)
		_add_iron_railing(grp, "EndFootbridge_%s_RailS" % etag, Vector3(5.2, ey, ez + 0.94), Vector3(14.8, ey, ez + 0.94), 1.00)


# =============================================================================
# 5. 三变体专属构筑（A_Canonical / B_WavefrontSurgeLK4 / C_WaterHammerBreach）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var water := F28MaterialsScript.lock_chamber_water()
	var coping := F28MaterialsScript.pale_coping_and_footbridge()
	var oak := F28MaterialsScript.black_oak_miter_gate()

	# 5 级闸室阶梯水面（cast_shadow=false；变体 B 在 LK4 抬高涌浪，变体 C 在 LK3 溃门跌水）
	for ci: int in range(5):
		var cz := 40.0 - float(ci) * 8.0
		var wy := _towpath_y(cz) - 0.95
		if variant_mode == 1 and ci == 3:
			wy += 0.65   # LK4 涌浪抬高
		elif variant_mode == 2 and ci == 2:
			wy -= 0.75   # LK3 水锤溃闸骤降
		_add_box(grp, "ChamberWater_L%d" % (ci + 1), Vector3(10.0, wy, cz), Vector3(9.5, 0.08, 7.8), water, false, false)

	if variant_mode == 1:
		# B_WavefrontSurgeLK4：在 G4(Z=20.0, y=4.8) 架设应急门顶跨闸步桥 + LK4 溢流涌浪水幕
		var y4 := _towpath_y(20.0)
		_add_box(grp, "SurgeLK4_BridgeG4", Vector3(10.0, y4 - 0.12, 20.0), Vector3(9.8, 0.24, 1.65), coping, true)
		_add_iron_railing(grp, "SurgeLK4_BridgeG4_RailN", Vector3(5.2, y4, 19.22), Vector3(14.8, y4, 19.22), 1.00)
		_add_box(grp, "SurgeLK4_WaveCrest", Vector3(10.0, y4 - 0.25, 19.4), Vector3(9.2, 0.55, 0.85), water, false, false)

	elif variant_mode == 2:
		# C_WaterHammerBreach：G3(Z=28.0) 冲歪的黑橡木人字闸门残叶 + 跌水瀑布 + G2/G5 应急步桥保底
		var y3 := _towpath_y(28.0)
		_add_box(grp, "BreachGateLeaf_W", Vector3(7.6, y3 - 1.2, 28.4), Vector3(4.8, 2.8, 0.36), oak, false, true, Vector3(0.0, 26.0, -8.0))
		_add_box(grp, "BreachGateLeaf_E", Vector3(12.6, y3 - 1.1, 28.2), Vector3(4.8, 2.8, 0.36), oak, false, true, Vector3(0.0, -32.0, 6.0))
		_add_box(grp, "BreachCascadeWater", Vector3(10.0, y3 - 1.4, 28.8), Vector3(7.6, 2.4, 0.65), water, false, false, Vector3(18.0, 0.0, 0.0))
		# G2(Z=36.0) 与 G5(Z=12.0) 常驻跨闸应急浅木步桥
		for gz: float in [36.0, 12.0]:
			var gy := _towpath_y(gz)
			_add_box(grp, "BreachBypassBridge_%d" % int(gz), Vector3(10.0, gy - 0.12, gz), Vector3(9.8, 0.24, 1.6), coping, true)
			_add_iron_railing(grp, "BreachBypassRail_%d" % int(gz), Vector3(5.2, gy, gz - 0.75), Vector3(14.8, gy, gz - 0.75), 1.00)
