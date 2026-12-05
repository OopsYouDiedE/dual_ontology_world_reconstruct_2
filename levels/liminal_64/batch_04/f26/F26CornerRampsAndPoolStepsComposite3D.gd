@tool
class_name F26CornerRampsAndPoolStepsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F26 · 维多利亚公共浴场巨池（S05-07，Level 37，28×40×16m）SA-05 组合构件：
## 1. 四角对称 4 组 20° 瓷砖折返坡道与双跑柚木梯：位于 (3,y,3), (25,y,3), (3,y,37), (25,y,37)，贯通 E-1(-4m)→E0→E1→E2→E3(+11m)；
## 2. 巨池四边 12° 渐进缓坡入水区、浅水卡拉拉大理石跳岛与防滑排水篦子带；
## 3. 黄铜进水阀、白瓷水深牌、更衣帘幕隔断架与 2550K 柱廊煤气球灯；
## 4. 三变体（A_Canonical / B_DrainedFloorW0 / C_BacksuckedMistDrop），全量 F26Materials，真实碰撞（walkable 组）。

const F26MaterialsScript = preload("res://levels/liminal_64/batch_04/f26/F26Materials.gd")

@export_enum("A_Canonical", "B_DrainedFloorW0", "C_BacksuckedMistDrop")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 28.0
const AREA_L := 40.0
const E_M1 := -4.0
const E0 := 0.0
const E1 := 4.0
const E2 := 8.0
const E3 := 11.0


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
	root.name = "F26CornerRampsAndPoolStepsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_four_corner_20deg_ramps_and_teak_stairs(root)
	_build_poolside_deck_drainage_and_12deg_entries(root)
	_build_shallow_stepping_stone_islands(root)
	_build_valves_depth_plates_and_changing_cubicles(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F26Materials，可走面入 walkable 组）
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


func _add_bronze_railing(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	height: float = 1.02
) -> void:
	var bronze := F26MaterialsScript.dark_bronze_railing()
	var brass := F26MaterialsScript.brass_valve_and_depth_plate()
	var seg_len := (p1 - p0).length()
	if seg_len < 0.15:
		return

	var posts := maxi(2, int(ceil(seg_len / 1.85)) + 1)
	for i: int in range(posts):
		var t := float(i) / float(posts - 1)
		var pt := p0.lerp(p1, t)
		_add_cyl(parent, "%s_Post_%d" % [node_name, i], pt + Vector3(0.0, height * 0.5, 0.0), 0.032, height, bronze)

	_add_segment_cyl(parent, node_name + "_TopRail", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.034, brass)
	_add_segment_cyl(parent, node_name + "_MidRail", p0 + Vector3(0.0, height * 0.52, 0.0), p1 + Vector3(0.0, height * 0.52, 0.0), 0.022, bronze)


func _add_tile_deck(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	deck_mat: Material,
	under_depth: float = 0.34
) -> void:
	var marble := F26MaterialsScript.carrara_marble_coping()
	var cream := F26MaterialsScript.cream_glazed_tile()
	var thick := 0.24

	_add_box(parent, node_name + "_Deck", Vector3(center_top.x, center_top.y - thick * 0.5, center_top.z), Vector3(size_xz.x, thick, size_xz.y), deck_mat, true)
	# 20mm 卡拉拉大理石跳边压顶
	_add_box(parent, node_name + "_MarbleCoping", Vector3(center_top.x, center_top.y - 0.010, center_top.z), Vector3(size_xz.x + 0.04, 0.020, size_xz.y + 0.04), marble, false)
	if under_depth > 0.05:
		_add_box(parent, node_name + "_TileApron", Vector3(center_top.x, center_top.y - thick - under_depth * 0.5, center_top.z), Vector3(size_xz.x - 0.08, under_depth, size_xz.y - 0.08), cream, false)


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
	is_teak_stair: bool = false,
	rail_north: bool = true,
	rail_south: bool = true
) -> void:
	var marble := F26MaterialsScript.carrara_marble_coping()
	var cream := F26MaterialsScript.cream_glazed_tile()
	var bronze := F26MaterialsScript.dark_bronze_railing()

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
		_add_box(
			parent,
			"%s_Coping_%s" % [node_name, "S" if sz > 0.0 else "N"],
			Vector3(mid.x, mid.y, z_center + sz * (width_z * 0.5 - 0.03)) - normal_down * 0.010,
			Vector3(slope_len, 0.020, 0.06),
			marble,
			false,
			true,
			Vector3(0.0, 0.0, roll_deg)
		)
	# 双跑木梯视觉踏板或瓷砖防滑横肋（碰撞保持平滑 Clip）
	var step_pitch := 0.45 if is_teak_stair else 0.72
	var step_count := int(floor(slope_len / step_pitch))
	for i: int in range(1, step_count):
		var t := float(i) / float(step_count)
		var sp := Vector3(lerpf(x_start, x_end, t), lerpf(y_start, y_end, t), z_center)
		_add_box(parent, "%s_Rib_%d" % [node_name, i], sp + Vector3(0.0, 0.009, 0.0), Vector3(0.07, 0.018, width_z - 0.14), marble if (i % 4 == 0) else bronze, false)

	# 下方瓷砖实心墙墩或古铜支柱支撑
	var base_y := minf(y_start, y_end)
	for f_t: float in [0.35, 0.68]:
		var px := lerpf(x_start, x_end, f_t)
		var top_y := lerpf(y_start, y_end, f_t) - 0.30
		var h := maxf(0.35, top_y - base_y)
		_add_box(parent, "%s_Pier_%d" % [node_name, int(f_t * 100.0)], Vector3(px, base_y + h * 0.5, z_center), Vector3(0.36, h, width_z - 0.16), cream, false)

	if rail_north:
		_add_bronze_railing(parent, node_name + "_RailN", Vector3(x_start, y_start, z_center - width_z * 0.5 + 0.06), Vector3(x_end, y_end, z_center - width_z * 0.5 + 0.06))
	if rail_south:
		_add_bronze_railing(parent, node_name + "_RailS", Vector3(x_start, y_start, z_center + width_z * 0.5 - 0.06), Vector3(x_end, y_end, z_center + width_z * 0.5 - 0.06))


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
	is_teak_stair: bool = false,
	rail_west: bool = true,
	rail_east: bool = true
) -> void:
	var marble := F26MaterialsScript.carrara_marble_coping()
	var cream := F26MaterialsScript.cream_glazed_tile()
	var bronze := F26MaterialsScript.dark_bronze_railing()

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
		_add_box(
			parent,
			"%s_Coping_%s" % [node_name, "E" if sx > 0.0 else "W"],
			Vector3(x_center + sx * (width_x * 0.5 - 0.03), mid.y, mid.z) - normal_down * 0.010,
			Vector3(0.06, 0.020, slope_len),
			marble,
			false,
			true,
			Vector3(pitch_deg, 0.0, 0.0)
		)
	var step_pitch := 0.45 if is_teak_stair else 0.72
	var step_count := int(floor(slope_len / step_pitch))
	for i: int in range(1, step_count):
		var t := float(i) / float(step_count)
		var sp := Vector3(x_center, lerpf(y_start, y_end, t), lerpf(z_start, z_end, t))
		_add_box(parent, "%s_Rib_%d" % [node_name, i], sp + Vector3(0.0, 0.009, 0.0), Vector3(width_x - 0.14, 0.018, 0.07), marble if (i % 4 == 0) else bronze, false)

	var base_y := minf(y_start, y_end)
	for f_t: float in [0.35, 0.68]:
		var pz := lerpf(z_start, z_end, f_t)
		var top_y := lerpf(y_start, y_end, f_t) - 0.30
		var h := maxf(0.35, top_y - base_y)
		_add_box(parent, "%s_Pier_%d" % [node_name, int(f_t * 100.0)], Vector3(x_center, base_y + h * 0.5, pz), Vector3(width_x - 0.16, h, 0.36), cream, false)

	if rail_west:
		_add_bronze_railing(parent, node_name + "_RailW", Vector3(x_center - width_x * 0.5 + 0.06, y_start, z_start), Vector3(x_center - width_x * 0.5 + 0.06, y_end, z_end))
	if rail_east:
		_add_bronze_railing(parent, node_name + "_RailE", Vector3(x_center + width_x * 0.5 - 0.06, y_start, z_start), Vector3(x_center + width_x * 0.5 - 0.06, y_end, z_end))


func _add_cloister_gas_globe(parent: Node3D, node_name: String, pos: Vector3) -> void:
	var bronze := F26MaterialsScript.dark_bronze_railing()
	var glow := F26MaterialsScript.cloister_gas_globe_glow()
	_add_cyl(parent, node_name + "_Stem", pos + Vector3(0.0, 1.15, 0.0), 0.055, 2.3, bronze)
	_add_box(parent, node_name + "_Globe", pos + Vector3(0.0, 2.42, 0.0), Vector3(0.28, 0.28, 0.28), glow, false, false)


# =============================================================================
# 1. 四角对称 4 组 20° 瓷砖折返坡道与双跑柚木梯（贯通 E-1 → E0 → E1 → E2 → E3）
# =============================================================================

func _build_four_corner_20deg_ramps_and_teak_stairs(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "FourCornerRampsAndTeakStairs_20Deg"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var slate := F26MaterialsScript.slate_poolside_tile()
	var cream := F26MaterialsScript.cream_glazed_tile()
	var teak := F26MaterialsScript.teak_retractable_bridge()

	# 四角核心坐标：(3, y, 3), (25, y, 3), (3, y, 37), (25, y, 37)
	var corners: Array[Array] = [
		["NW", 3.0, 3.0, 1.0, 1.0],
		["NE", 25.0, 3.0, -1.0, 1.0],
		["SW", 3.0, 37.0, 1.0, -1.0],
		["SE", 25.0, 37.0, -1.0, -1.0],
	]

	for c: Array in corners:
		var tag: String = c[0]
		var cx: float = c[1]
		var cz: float = c[2]
		var dx_in: float = c[3]   # 指向厅心 X=14 的方向
		var dz_in: float = c[4]   # 指向厅心 Z=20 的方向

		# 四角五层折返平台（4.6m × 4.6m）：E-1(-4), E0(0), E1(+4), E2(+8), E3(+11)
		for elev: float in [E_M1, E0, E1, E2, E3]:
			var etag := "Em1" if elev < -1.0 else ("E%d" % int(elev / 4.0) if elev < 10.0 else "E3")
			var mat: Material = slate if elev <= 4.0 else teak
			_add_tile_deck(grp, "Corner_%s_Landing_%s" % [tag, etag], Vector3(cx, elev, cz), Vector2(4.6, 4.6), mat, 0.30 if elev > E_M1 else 0.0)

		# 四角通高奶油白釉面瓷砖承重角柱（E-1 -> E3）
		_add_box(grp, "Corner_%s_TilePier" % tag, Vector3(cx - dx_in * 1.95, 3.5, cz - dz_in * 1.95), Vector3(0.68, 15.2, 0.68), cream, false)
		_add_cloister_gas_globe(grp, "Corner_%s_LampE0" % tag, Vector3(cx + dx_in * 1.9, E0, cz + dz_in * 1.9))
		_add_cloister_gas_globe(grp, "Corner_%s_LampE2" % tag, Vector3(cx + dx_in * 1.9, E2, cz + dz_in * 1.9))

		# 第 1 跑：E-1(-4m) -> E0(0m) 瓷砖折返坡（沿北/南外墙 X 向，run=10.6m => 20.67° <= 28°）
		_add_ramp_x(
			grp,
			"Corner_%s_Ramp_Em1_E0" % tag,
			cz - dz_in * 1.15, 1.55,
			cx + dx_in * 10.6, E_M1,
			cx + dx_in * 2.1, E0,
			slate, false, true, true
		)

		# 第 2 跑：E0(0m) -> E1(+4m) 瓷砖折返坡（沿西/东外墙 Z 向，run=11.0m => 19.98°）
		_add_ramp_z(
			grp,
			"Corner_%s_Ramp_E0_E1" % tag,
			cx - dx_in * 1.05, 1.60,
			cz + dz_in * 2.3, E0,
			cz + dz_in * 13.3, E1,
			slate, false, true, true
		)

		# 第 3 跑：E1(+4m) -> E2(+8m) 双跑柚木梯（沿北/南外墙 X 向，run=11.0m => 19.98°）
		_add_ramp_x(
			grp,
			"Corner_%s_TeakStair_E1_E2" % tag,
			cz + dz_in * 1.05, 1.55,
			cx + dx_in * 2.3, E1,
			cx + dx_in * 13.3, E2,
			teak, true, true, true
		)

		# 第 4 跑：E2(+8m) -> E3(+11m) 双跑柚木梯（沿西/东外墙 Z 向，dy=3.0m, run=8.4m => 19.65°）
		_add_ramp_z(
			grp,
			"Corner_%s_TeakStair_E2_E3" % tag,
			cx + dx_in * 1.05, 1.50,
			cz + dz_in * 2.3, E2,
			cz + dz_in * 10.7, E3,
			teak, true, true, true
		)

	# 东西中段 E1(+4m) 共享连廊平台（Z in [16.3..23.7]）与 E3(+11m) 上层观景连道（Z in [13.7..26.3]）
	for side: float in [-1.0, 1.0]:
		var stag := "West" if side < 0.0 else "East"
		var xc: float = 3.0 if side < 0.0 else 25.0
		var inner_x: float = 5.2 if side < 0.0 else 22.8
		_add_tile_deck(grp, "MidCloister_%s_E1" % stag, Vector3(xc, E1, 20.0), Vector2(4.6, 7.6), slate, 0.34)
		_add_bronze_railing(grp, "MidCloister_%s_E1_Rail" % stag, Vector3(inner_x, E1, 16.4), Vector3(inner_x, E1, 23.6))
		_add_tile_deck(grp, "MidCloister_%s_E3" % stag, Vector3(xc + (1.05 if side < 0.0 else -1.05), E3, 20.0), Vector2(1.8, 12.8), teak, 0.28)
		_add_bronze_railing(grp, "MidCloister_%s_E3_Rail" % stag, Vector3(xc + (1.88 if side < 0.0 else -1.88), E3, 13.8), Vector3(xc + (1.88 if side < 0.0 else -1.88), E3, 26.2))

	# 南北中段 E1 / E2 共享连廊平台（X in [11.0..17.0]）
	for end_s: float in [-1.0, 1.0]:
		var etag := "North" if end_s < 0.0 else "South"
		var zc: float = 3.0 if end_s < 0.0 else 37.0
		_add_tile_deck(grp, "MidCloister_%s_E1" % etag, Vector3(14.0, E1, zc), Vector2(17.4, 4.4), slate, 0.34)
		_add_tile_deck(grp, "MidCloister_%s_E2" % etag, Vector3(14.0, E2, zc), Vector2(6.4, 4.4), teak, 0.32)
		_add_bronze_railing(grp, "MidCloister_%s_E2_Rail" % etag, Vector3(11.0, E2, zc - end_s * 2.1), Vector3(17.0, E2, zc - end_s * 2.1))


# =============================================================================
# 2. E0 池畔防滑排水篦子带 + 巨池四边 12° 渐进缓坡入水区
# =============================================================================

func _build_poolside_deck_drainage_and_12deg_entries(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "PoolsideDeckDrainageAnd12DegEntries"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var slate := F26MaterialsScript.slate_poolside_tile()
	var marble := F26MaterialsScript.carrara_marble_coping()
	var bronze := F26MaterialsScript.dark_bronze_railing()
	var mosaic := F26MaterialsScript.mosaic_waterline_blue()

	# 巨池边界：X in [6.0..22.0]（宽 16m），Z in [8.0..32.0]（长 24m）
	# 1) 四周 E0(0.0m) 池畔主干道（walkable）
	_add_tile_deck(grp, "PoolsideDeck_North", Vector3(14.0, E0, 6.6), Vector2(18.0, 2.8), slate, 0.0)
	_add_tile_deck(grp, "PoolsideDeck_South", Vector3(14.0, E0, 33.4), Vector2(18.0, 2.8), slate, 0.0)
	_add_tile_deck(grp, "PoolsideDeck_West", Vector3(4.8, E0, 20.0), Vector2(2.4, 24.0), slate, 0.0)
	_add_tile_deck(grp, "PoolsideDeck_East", Vector3(23.2, E0, 20.0), Vector2(2.4, 24.0), slate, 0.0)

	# 2) 四边防滑排水篦子带（距池沿 0.55m，暗古铜条状篦子 + 大理石镶边）
	_add_box(grp, "DrainGrate_North", Vector3(14.0, E0 + 0.012, 7.35), Vector3(16.8, 0.024, 0.36), bronze, false)
	_add_box(grp, "DrainGrate_South", Vector3(14.0, E0 + 0.012, 32.65), Vector3(16.8, 0.024, 0.36), bronze, false)
	_add_box(grp, "DrainGrate_West", Vector3(5.35, E0 + 0.012, 20.0), Vector3(0.36, 0.024, 24.8), bronze, false)
	_add_box(grp, "DrainGrate_East", Vector3(22.65, E0 + 0.012, 20.0), Vector3(0.36, 0.024, 24.8), bronze, false)

	# 深蓝马赛克水位线镶带（沿巨池四壁 y = -0.35m）
	_add_box(grp, "MosaicLine_North", Vector3(14.0, -0.35, 8.04), Vector3(15.9, 0.28, 0.06), mosaic, false)
	_add_box(grp, "MosaicLine_South", Vector3(14.0, -0.35, 31.96), Vector3(15.9, 0.28, 0.06), mosaic, false)
	_add_box(grp, "MosaicLine_West", Vector3(6.04, -0.35, 20.0), Vector3(0.06, 0.28, 23.9), mosaic, false)
	_add_box(grp, "MosaicLine_East", Vector3(21.96, -0.35, 20.0), Vector3(0.06, 0.28, 23.9), mosaic, false)

	# 3) 巨池四边 12° 渐进缓坡入水区（dy = 1.28m, run = 6.0m => atan(1.28/6.0) = 12.04° <= 28°）
	# 北边入水缓坡（X=14.0, 宽 7.6m, Z: 8.0(0.0m) -> 14.0(-1.28m)）
	_add_ramp_z(grp, "PoolEntryRamp_North_12Deg", 14.0, 7.6, 8.0, E0, 14.0, -1.28, marble, false, false, false)
	# 南边入水缓坡（X=14.0, 宽 7.6m, Z: 32.0(0.0m) -> 26.0(-1.28m)）
	_add_ramp_z(grp, "PoolEntryRamp_South_12Deg", 14.0, 7.6, 32.0, E0, 26.0, -1.28, marble, false, false, false)
	# 西边入水缓坡（Z=20.0, 宽 7.2m, X: 6.0(0.0m) -> 11.0(-1.06m), 11.97°）
	_add_ramp_x(grp, "PoolEntryRamp_West_12Deg", 20.0, 7.2, 6.0, E0, 11.0, -1.06, marble, false, false, false)
	# 东边入水缓坡（Z=20.0, 宽 7.2m, X: 22.0(0.0m) -> 17.0(-1.06m), 11.97°）
	_add_ramp_x(grp, "PoolEntryRamp_East_12Deg", 20.0, 7.2, 22.0, E0, 17.0, -1.06, marble, false, false, false)


# =============================================================================
# 3. 浅水卡拉拉大理石墩跳岛（最大跨度 <= 2.2m，全落地至 E-1=-4m）
# =============================================================================

func _build_shallow_stepping_stone_islands(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "ShallowSteppingStoneIslands"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var marble := F26MaterialsScript.carrara_marble_coping()
	var cream := F26MaterialsScript.cream_glazed_tile()
	var mosaic := F26MaterialsScript.mosaic_waterline_blue()

	var islands: Array[Array] = [
		["Center", Vector2(14.0, 20.0), Vector2(3.2, 3.2)],
		["NW", Vector2(10.8, 15.2), Vector2(2.2, 2.2)],
		["NE", Vector2(17.2, 15.2), Vector2(2.2, 2.2)],
		["SW", Vector2(10.8, 24.8), Vector2(2.2, 2.2)],
		["SE", Vector2(17.2, 24.8), Vector2(2.2, 2.2)],
	]

	for isl: Array in islands:
		var tag: String = isl[0]
		var xz: Vector2 = isl[1]
		var sz: Vector2 = isl[2]

		# 顶部卡拉拉大理石踏面（Y=+0.08m，walkable）
		_add_box(grp, "Island_%s_Top" % tag, Vector3(xz.x, -0.04, xz.y), Vector3(sz.x, 0.24, sz.y), marble, true)
		# 深蓝马赛克水线环带
		_add_box(grp, "Island_%s_MosaicRing" % tag, Vector3(xz.x, -0.35, xz.y), Vector3(sz.x + 0.04, 0.26, sz.y + 0.04), mosaic, false)
		# 水下奶油白瓷砖实心方墩（直抵 E-1=-4.0m）
		_add_box(grp, "Island_%s_SubmergedPier" % tag, Vector3(xz.x, -2.08, xz.y), Vector3(sz.x - 0.14, 3.84, sz.y - 0.14), cream, false)


# =============================================================================
# 4. 黄铜进水阀、白瓷水深牌与更衣帘幕隔断架
# =============================================================================

func _build_valves_depth_plates_and_changing_cubicles(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "ValvesDepthPlatesAndChangingCubicles"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var brass := F26MaterialsScript.brass_valve_and_depth_plate()
	var marble := F26MaterialsScript.carrara_marble_coping()
	var bronze := F26MaterialsScript.dark_bronze_railing()
	var cream := F26MaterialsScript.cream_glazed_tile()
	var teak := F26MaterialsScript.teak_retractable_bridge()
	var mosaic := F26MaterialsScript.mosaic_waterline_blue()

	# 1) 四边中点黄铜进水阀 + 白瓷水深牌
	var valve_pts: Array[Array] = [
		["North", Vector3(14.0, E0, 7.65), 0.0],
		["South", Vector3(14.0, E0, 32.35), 180.0],
		["West", Vector3(5.65, E0, 20.0), 90.0],
		["East", Vector3(22.35, E0, 20.0), -90.0],
	]
	for vp: Array in valve_pts:
		var tag: String = vp[0]
		var pos: Vector3 = vp[1]
		var rot_y: float = vp[2]
		_add_cyl(grp, "InletPipe_%s" % tag, pos + Vector3(0.0, 0.55, 0.0), 0.11, 1.1, bronze)
		_add_cyl(grp, "BrassValveWheel_%s" % tag, pos + Vector3(0.0, 1.12, 0.0), 0.28, 0.06, brass)
		# 白瓷水深牌（卡拉拉白瓷面 + 黄铜边框 + 深蓝马赛克水位条）
		var plate_off := Vector3(1.1, 0.0, 0.0).rotated(Vector3.UP, deg_to_rad(rot_y))
		_add_box(grp, "DepthPlateFrame_%s" % tag, pos + plate_off + Vector3(0.0, 0.92, 0.0), Vector3(0.56, 0.44, 0.06), brass, false, true, Vector3(0.0, rot_y, 0.0))
		_add_box(grp, "DepthPlateFace_%s" % tag, pos + plate_off + Vector3(0.0, 0.92, 0.0), Vector3(0.48, 0.36, 0.08), marble, false, true, Vector3(0.0, rot_y, 0.0))
		_add_box(grp, "DepthPlateBand_%s" % tag, pos + plate_off + Vector3(0.0, 0.80, 0.0), Vector3(0.46, 0.06, 0.09), mosaic, false, true, Vector3(0.0, rot_y, 0.0))

	# 2) 更衣帘幕隔断架（布置于西/东 E1=+4.0m 柱廊中段 Z=17.5..22.5）
	for side: float in [-1.0, 1.0]:
		var tag := "West" if side < 0.0 else "East"
		var bx: float = 1.65 if side < 0.0 else 26.35
		for ci: int in range(3):
			var cz := 17.8 + float(ci) * 2.2
			# 瓷砖隔断矮墙
			_add_box(grp, "CubicleWall_%s_%d" % [tag, ci], Vector3(bx, E1 + 1.05, cz), Vector3(1.55, 2.1, 0.12), cream, false)
			# 古铜更衣帘幕顶框杆
			_add_cyl(grp, "CubicleRod_%s_%d" % [tag, ci], Vector3(bx + (0.72 if side < 0.0 else -0.72), E1 + 2.12, cz + 1.1), 0.025, 2.15, bronze, Vector3(90.0, 0.0, 0.0))
			# 柚木更衣长凳
			_add_box(grp, "CubicleBench_%s_%d" % [tag, ci], Vector3(bx - (0.35 if side < 0.0 else -0.35), E1 + 0.45, cz + 1.1), Vector3(0.48, 0.08, 1.45), teak, false)


# =============================================================================
# 5. 三变体专属构筑（A_Canonical / B_DrainedFloorW0 / C_BacksuckedMistDrop）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var water := F26MaterialsScript.pool_aqua_water()
	var slate := F26MaterialsScript.slate_poolside_tile()
	var teak := F26MaterialsScript.teak_retractable_bridge()
	var bronze := F26MaterialsScript.dark_bronze_railing()
	var mosaic := F26MaterialsScript.mosaic_waterline_blue()
	var mist := F26MaterialsScript.frosted_skylight_glass()

	if variant_mode == 0:
		# A_Canonical：维多利亚温热池水（Y=-0.35m，cast_shadow=false）
		_add_box(grp, "CanonicalPoolWater", Vector3(14.0, -0.35, 20.0), Vector3(15.9, 0.08, 23.9), water, false, false)

	elif variant_mode == 1:
		# B_DrainedFloorW0：排空池底（暴露 E-1=-4.0m 完整可走青灰陶砖池底 + 泳道蓝马赛克线 + 20° 下池检修柚木坡）
		_add_box(grp, "DrainedPoolBottom_Em1", Vector3(14.0, E_M1 - 0.15, 20.0), Vector3(16.0, 0.30, 24.0), slate, true)
		for lx: float in [9.5, 14.0, 18.5]:
			_add_box(grp, "DrainedLaneMosaic_%d" % int(lx * 10.0), Vector3(lx, E_M1 + 0.012, 20.0), Vector3(0.24, 0.024, 21.0), mosaic, false)
		_add_box(grp, "DrainedCenterGrate", Vector3(14.0, E_M1 + 0.015, 20.0), Vector3(1.6, 0.03, 1.6), bronze, false)
		# 南北 20° 排空下池检修柚木坡（从浅水台 -1.28m 下至池底 -4.0m，run=7.5m => 19.93°）
		_add_ramp_z(grp, "DrainedAccessRamp_N", 8.2, 1.45, 13.8, -1.28, 21.3, E_M1, teak, true, true, true)
		_add_ramp_z(grp, "DrainedAccessRamp_S", 19.8, 1.45, 26.2, -1.28, 18.7, E_M1, teak, true, true, true)

	elif variant_mode == 2:
		# C_BacksuckedMistDrop：回吸水雾骤降态——低水位池面（Y=-2.2m）+ 悬雾层 + 跨池柚木应急伸缩桥（Z=20.0m, Y=E0）
		_add_box(grp, "BacksuckedLowWater", Vector3(14.0, -2.2, 20.0), Vector3(15.9, 0.08, 23.9), water, false, false)
		_add_box(grp, "BacksuckedMistLayer", Vector3(14.0, -0.75, 20.0), Vector3(15.6, 0.12, 23.4), mist, false, false)
		# 跨池 Z=20.0m 应急柚木活动桥（直连东西 E0 池畔与中央石墩）
		_add_tile_deck(grp, "EmergencyTeakBridge_E0", Vector3(14.0, E0, 20.0), Vector2(16.2, 1.85), teak, 0.30)
		_add_bronze_railing(grp, "EmergencyTeakBridge_RailN", Vector3(6.2, E0, 19.15), Vector3(21.8, E0, 19.15))
		_add_bronze_railing(grp, "EmergencyTeakBridge_RailS", Vector3(6.2, E0, 20.85), Vector3(21.8, E0, 20.85))
