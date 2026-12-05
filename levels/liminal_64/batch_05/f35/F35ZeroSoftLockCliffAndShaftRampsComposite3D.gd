@tool
class_name F35ZeroSoftLockCliffAndShaftRampsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F35 · 海崖嵌壁锡矿与海底矿道（S08-09，20×40×28m）SA-05 避风干燥岩体 26° 联络斜井与海崖之字形石坡复合体：
## 1. 花岗岩山体内常驻避风干燥 26° 联络斜井步行坡（X∈[14.0..18.6]）：与 45° 矿车轨分流，贯通海底矿道 E-4(-16m) 直达崖顶分选场 E3(+12m)；
## 2. 贴海崖 20° 之字形运矿石坡（19.98°，X∈[1.8..5.8]）：配 0.95m 防浪石矮墙与微挡沿防坠海；
## 3. 北中通风天井 25.5° 爬梯折返坡（X∈[7.2..11.2]）：独立全高垂直保底回环；
## 4. 三变体（A_CanonicalCliffTinMine / B_FullPumpDrainP3W0 / C_PumpFailSeaFloodP0W3），全量 F35Mats，精确碰撞（walkable 组）。

const F35Mats = preload("res://levels/liminal_64/batch_05/f35/F35Materials.gd")

@export_enum("A_CanonicalCliffTinMine", "B_FullPumpDrainP3W0", "C_PumpFailSeaFloodP0W3")
var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

const AREA_W := 20.0
const AREA_L := 40.0
const E_M4 := -16.0
const E_M3 := -12.0
const E_M2 := -8.0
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
	root.name = "F35ZeroSoftLockCliffAndShaftRampsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	_build_sheltered_26deg_dry_inclined_shaft(root)
	_build_cliff_20deg_zigzag_ore_ramps(root)
	_build_ventilation_raise_switchback_ramps(root)
	_build_45deg_visual_haulage_rail_and_terminals(root)
	_build_variant_overlays(root)


func _clear_generated_children() -> void:
	for child: Node in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()


# =============================================================================
# 基础几何与碰撞工具（全部使用 F35Mats，可走面入 walkable 组）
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


func _add_mine_railing(
	parent: Node3D,
	node_name: String,
	p0: Vector3,
	p1: Vector3,
	height: float = 1.02
) -> void:
	var timber := F35Mats.tar_black_mine_timber()
	var iron := F35Mats.cast_iron_pump_bob_and_rails()
	var seg_len := (p1 - p0).length()
	if seg_len < 0.15:
		return
	var posts := maxi(2, int(ceil(seg_len / 1.9)) + 1)
	for i: int in range(posts):
		var t := float(i) / float(posts - 1)
		var pt := p0.lerp(p1, t)
		_add_box(parent, "%s_Post_%d" % [node_name, i], pt + Vector3(0.0, height * 0.5, 0.0), Vector3(0.08, height, 0.08), timber, false)
	_add_segment_cyl(parent, node_name + "_TopBar", p0 + Vector3(0.0, height, 0.0), p1 + Vector3(0.0, height, 0.0), 0.032, iron)
	_add_segment_cyl(parent, node_name + "_MidBar", p0 + Vector3(0.0, height * 0.50, 0.0), p1 + Vector3(0.0, height * 0.50, 0.0), 0.022, iron)


func _add_rock_deck(
	parent: Node3D,
	node_name: String,
	center_top: Vector3,
	size_xz: Vector2,
	deck_mat: Material,
	soffit_depth: float = 0.52
) -> void:
	var rock := F35Mats.dark_hornfels_cliff_rock()
	var coping := F35Mats.salt_bleached_granite_coping()
	var thick := 0.24

	_add_box(parent, node_name + "_Deck", Vector3(center_top.x, center_top.y - thick * 0.5, center_top.z), Vector3(size_xz.x, thick, size_xz.y), deck_mat, true)
	_add_box(parent, node_name + "_SaltCoping", Vector3(center_top.x, center_top.y - 0.014, center_top.z), Vector3(size_xz.x + 0.04, 0.028, size_xz.y + 0.04), coping, false)
	if soffit_depth > 0.05:
		_add_box(parent, node_name + "_RockSoffit", Vector3(center_top.x, center_top.y - thick - soffit_depth * 0.5, center_top.z), Vector3(size_xz.x - 0.08, soffit_depth, size_xz.y - 0.08), rock, false)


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
	wave_parapet_west: bool = false,
	solid_rock_under: bool = true
) -> void:
	var rock := F35Mats.dark_hornfels_cliff_rock()
	var coping := F35Mats.salt_bleached_granite_coping()
	var timber := F35Mats.tar_black_mine_timber()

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
	# 微挡沿防滑护坎（高 0.18m，配海盐泛白压顶）
	for sx: float in [-1.0, 1.0]:
		_add_box(parent, "%s_Curb_%s" % [node_name, "E" if sx > 0.0 else "W"], Vector3(x_center + sx * (width_x * 0.5 - 0.07), mid.y, mid.z) - normal_down * 0.09, Vector3(0.14, 0.18, slope_len), coping, false, true, Vector3(pitch_deg, 0.0, 0.0))

	# 临海侧防浪石矮墙（0.95m 高实心角页岩防浪墙 + 泛白花岗岩压顶防坠海）
	if wave_parapet_west:
		var wx := x_center - width_x * 0.5 - 0.14
		_add_box(parent, node_name + "_WaveParapet", Vector3(wx, mid.y, mid.z) - normal_down * 0.48, Vector3(0.32, 0.96, slope_len), rock, true, true, Vector3(pitch_deg, 0.0, 0.0))
		_add_box(parent, node_name + "_WaveParapetCap", Vector3(wx, mid.y, mid.z) - normal_down * 0.98, Vector3(0.38, 0.08, slope_len), coping, false, true, Vector3(pitch_deg, 0.0, 0.0))

	# 下方实心岩体挡土或矿木棚架支撑
	if solid_rock_under:
		_add_box(parent, node_name + "_RockSoffit", mid + normal_down * (thick + 0.42), Vector3(width_x - 0.08, 0.84, slope_len), rock, false, true, Vector3(pitch_deg, 0.0, 0.0))
	else:
		var base_y := minf(y_start, y_end)
		for f_t: float in [0.33, 0.67]:
			var pz := lerpf(z_start, z_end, f_t)
			var py := lerpf(y_start, y_end, f_t) - 0.36
			var h := maxf(0.4, py - base_y)
			_add_box(parent, "%s_TimberProp_%d" % [node_name, int(f_t * 100.0)], Vector3(x_center, base_y + h * 0.5, pz), Vector3(width_x - 0.22, h, 0.22), timber, false)

	if rail_west and not wave_parapet_west:
		_add_mine_railing(parent, node_name + "_RailW", Vector3(x_center - width_x * 0.5 + 0.06, y_start, z_start), Vector3(x_center - width_x * 0.5 + 0.06, y_end, z_end))
	if rail_east:
		_add_mine_railing(parent, node_name + "_RailE", Vector3(x_center + width_x * 0.5 - 0.06, y_start, z_start), Vector3(x_center + width_x * 0.5 - 0.06, y_end, z_end))


func _add_timber_portal_and_carbide_lamp(parent: Node3D, node_name: String, pos: Vector3) -> void:
	## 焦油黑矿木门字支护棚架 + 黄铜深海标高牌 + 2350K 电石灯
	var timber := F35Mats.tar_black_mine_timber()
	var brass := F35Mats.brass_pump_valve_and_porcelain_depth()
	var lamp := F35Mats.warm_carbide_lamp_glass()
	for sx: float in [-0.95, 0.95]:
		_add_box(parent, "%s_Leg_%s" % [node_name, "E" if sx > 0.0 else "W"], pos + Vector3(sx, 1.35, 0.0), Vector3(0.22, 2.7, 0.22), timber, false)
	_add_box(parent, node_name + "_CapBeam", pos + Vector3(0.0, 2.75, 0.0), Vector3(2.25, 0.24, 0.24), timber, false)
	_add_box(parent, node_name + "_DepthSign", pos + Vector3(-0.82, 1.65, 0.14), Vector3(0.28, 0.42, 0.05), brass, false)
	_add_box(parent, node_name + "_CarbideLamp", pos + Vector3(0.0, 2.50, 0.16), Vector3(0.20, 0.26, 0.20), lamp, false, false)


# =============================================================================
# 1. 花岗岩山体内常驻避风干燥 26° 联络斜井步行坡（E-4(-16m) → E3(+12m)）
# =============================================================================

func _build_sheltered_26deg_dry_inclined_shaft(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "Sheltered26DegDryInclinedShaft"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var ledge := F35Mats.light_gray_crushed_rock_ledge()
	var rock := F35Mats.dark_hornfels_cliff_rock()

	# 位于东侧花岗岩山体内部 X in [14.0..18.6]（外跑 x=15.2，内跑 x=17.4，宽 1.65m）
	# 单段 run = 8.20m (Z: 15.0 <-> 23.2), dy = 4.0m => atan(4.0 / 8.20) = 26.00° <= 28°
	# 7 跑连续折返贯通 E-4(-16m) -> E3(+12m)，由 X=13.3 实心岩肋与 45° 矿车轨彻底隔离
	_add_box(grp, "ShelteredShaft_RockDivider", Vector3(13.35, -2.0, 19.1), Vector3(0.95, 28.4, 14.5), rock, false)
	_add_box(grp, "ShelteredShaft_EastBacking", Vector3(19.2, -2.0, 19.1), Vector3(1.1, 28.4, 16.0), rock, false)

	for fi: int in range(7):
		var y0 := E_M4 + float(fi) * 4.0
		var y1 := y0 + 4.0
		var going_south := (fi % 2 == 0)
		var x_lane: float = 15.2 if going_south else 17.4
		var z0: float = 15.0 if going_south else 23.2
		var z1: float = 23.2 if going_south else 15.0
		var land_z: float = 13.6 if going_south else 24.6

		_add_rock_deck(grp, "DryShaft_Landing_%d" % fi, Vector3(16.3, y0, land_z), Vector2(4.6, 2.8), ledge, 0.48)
		_add_timber_portal_and_carbide_lamp(grp, "DryShaft_Portal_%d" % fi, Vector3(16.3, y0, land_z))
		_add_ramp_z(grp, "DryShaft_26DegFlight_%d" % fi, x_lane, 1.65, z0, y0, z1, y1, ledge, true, false, false, true)

	# 顶层 E3(+12m) 出口折返台
	_add_rock_deck(grp, "DryShaft_TopLanding_E3", Vector3(16.3, E3, 24.6), Vector2(4.6, 2.8), ledge, 0.50)


# =============================================================================
# 2. 贴海崖 20° 之字形运矿石坡（配防浪石矮墙与微挡沿防坠海，E0 → E3）
# =============================================================================

func _build_cliff_20deg_zigzag_ore_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "Cliff20DegZigzagOreRamps"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var ledge := F35Mats.light_gray_crushed_rock_ledge()
	var rock := F35Mats.dark_hornfels_cliff_rock()
	var verdigris := F35Mats.verdigris_waterline_stone()

	# 位于西侧临海角页岩海崖 X in [1.8..5.8]（外跑 x=2.7，内跑 x=4.9，宽 1.70m）
	# 单段 run = 11.0m (Z: 15.0 <-> 26.0), dy = 4.0m => atan(4.0 / 11.0) = 19.98° <= 20° <= 28°
	# 3 跑之字攀升 E0(0m) -> E1(+4m) -> E2(+8m) -> E3(+12m) 崖顶分选场
	for fi: int in range(3):
		var y0 := E0 + float(fi) * 4.0
		var y1 := y0 + 4.0
		var going_north := (fi % 2 == 0)
		var x_lane: float = 2.7 if going_north else 4.9
		var z0: float = 26.0 if going_north else 15.0
		var z1: float = 15.0 if going_north else 26.0
		var land_z: float = 27.6 if going_north else 13.4

		_add_rock_deck(grp, "CliffZigzag_Landing_%d" % fi, Vector3(3.8, y0, land_z), Vector2(4.2, 3.2), ledge, 0.55)
		# 外侧临海防浪石矮墙（0.95m）
		_add_box(grp, "CliffZigzag_LandingParapet_%d" % fi, Vector3(1.78, y0 + 0.48, land_z), Vector3(0.34, 0.96, 3.2), rock, true)
		_add_ramp_z(grp, "CliffZigzag_20DegFlight_%d" % fi, x_lane, 1.70, z0, y0, z1, y1, ledge, false, true, going_north, true)

	# 淡绿铜锈水渍线安全石（沿 E0 海崖浪溅带）
	_add_box(grp, "CliffWaterline_VerdigrisBand", Vector3(1.68, E0 - 0.35, 20.5), Vector3(0.24, 0.55, 16.0), verdigris, false)
	# 海崖下方实心角页岩基座（落地至 E-4=-16m）
	_add_box(grp, "CliffHornfels_BaseMass", Vector3(3.6, -8.2, 20.5), Vector3(4.2, 15.6, 18.0), rock, false)


# =============================================================================
# 3. 北中通风天井爬梯折返坡（E-4(-16m) → E3(+12m) 独立垂直回环）
# =============================================================================

func _build_ventilation_raise_switchback_ramps(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "VentilationRaiseSwitchbackRamps"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var timber := F35Mats.tar_black_mine_timber()

	# 位于北中通风天井 X in [7.2..11.2]（西跑 x=8.1，东跑 x=10.1，宽 1.25m），Z in [2.6..11.6]
	# 单段 run = 8.4m (Z: 3.0 <-> 11.4), dy = 4.0m => atan(4.0 / 8.4) = 25.46° <= 28°
	for fi: int in range(7):
		var y0 := E_M4 + float(fi) * 4.0
		var y1 := y0 + 4.0
		var going_south := (fi % 2 == 0)
		var x_lane: float = 8.1 if going_south else 10.1
		var z0: float = 3.0 if going_south else 11.4
		var z1: float = 11.4 if going_south else 3.0
		var land_z: float = 1.9 if going_south else 12.5

		_add_rock_deck(grp, "VentRaise_Landing_%d" % fi, Vector3(9.1, y0, land_z), Vector2(3.8, 2.2), timber, 0.32)
		_add_ramp_z(grp, "VentRaise_Flight_%d" % fi, x_lane, 1.25, z0, y0, z1, y1, timber, true, true, false, false)


# =============================================================================
# 4. 45° 矿车轨（视觉分流对照）、海底矿道 E-4 底坪与崖顶分选场 E3 顶坪
# =============================================================================

func _build_45deg_visual_haulage_rail_and_terminals(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "Visual45DegHaulageRailAndTerminals"
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var ledge := F35Mats.light_gray_crushed_rock_ledge()
	var iron := F35Mats.cast_iron_pump_bob_and_rails()
	var brass := F35Mats.brass_pump_valve_and_porcelain_depth()

	# 1) 海底矿道 E-4(-16.0m) 实心底坪（连接避风斜井、通风天井与海底采区）
	_add_rock_deck(grp, "SubmarineDriftFloor_Em4", Vector3(11.5, E_M4, 20.0), Vector2(14.0, 26.0), ledge, 0.8)

	# 2) 崖顶分选场 E3(+12.0m) 顶坪（连接避风斜井出口、海崖之字石坡顶与通风天井口）
	_add_rock_deck(grp, "CliffTopSortingYard_E3", Vector3(10.0, E3, 18.0), Vector2(16.8, 16.0), ledge, 0.55)
	_add_cyl(grp, "SortingYard_BrassPumpValve", Vector3(12.2, E3 + 1.0, 14.0), 0.32, 0.08, brass)

	# 3) 中轴 45° 矿车斜轨（X = 12.0，纯视觉分流，与东侧 26° 避风步行坡彻底隔离）
	# Z: 36.0 (y=-16) -> 8.0 (y=+12): dz=-28, dy=+28 => 45.0°
	var rail_len := sqrt(28.0 * 28.0 + 28.0 * 28.0)
	for sx: float in [-0.45, 0.45]:
		_add_box(grp, "HaulageRail45Deg_%s" % ("E" if sx > 0.0 else "W"), Vector3(12.0 + sx, -2.0, 22.0), Vector3(0.09, 0.12, rail_len), iron, false, true, Vector3(45.0, 0.0, 0.0))
	# 铸铁排水总管伴随 45° 矿车井道上行
	_add_cyl(grp, "MainCastIronDrainPipe", Vector3(11.1, -2.0, 22.0), 0.22, rail_len, iron, Vector3(-45.0, 0.0, 0.0))


# =============================================================================
# 5. 三变体专属构筑（A_CanonicalCliffTinMine / B_FullPumpDrainP3W0 / C_PumpFailSeaFloodP0W3）
# =============================================================================

func _build_variant_overlays(root: Node3D) -> void:
	var grp := Node3D.new()
	grp.name = "VariantOverlay_%d" % variant_mode
	grp.set_meta(GENERATED_META, true)
	root.add_child(grp)

	var sea := F35Mats.atlantic_tidal_seawater()
	var ledge := F35Mats.light_gray_crushed_rock_ledge()
	var timber := F35Mats.tar_black_mine_timber()

	if variant_mode == 0:
		# A_CanonicalCliffTinMine：西崖外大西洋潮汐水面（Y=-0.5m，cast_shadow=false）
		_add_box(grp, "AtlanticSea_Canonical", Vector3(0.9, -0.5, 20.0), Vector3(2.4, 0.08, 38.0), sea, false, false)

	elif variant_mode == 1:
		# B_FullPumpDrainP3W0：全泵抽干——退潮海面（Y=-4.2m），露出 E-1(-4.0m) 潮间海蚀岩台与 20° 联络木桥
		_add_box(grp, "AtlanticSea_LowTide", Vector3(0.9, -4.2, 20.0), Vector3(2.4, 0.08, 38.0), sea, false, false)
		_add_rock_deck(grp, "ExposedTideBench_Em1", Vector3(4.5, E_M1, 20.0), Vector2(5.2, 16.0), ledge, 0.60)
		_add_rock_deck(grp, "ExposedTideLink_Em1", Vector3(10.5, E_M1, 13.0), Vector2(7.6, 2.2), timber, 0.34)

	elif variant_mode == 2:
		# C_PumpFailSeaFloodP0W3：抽水失效海水倒灌海底矿道（Y=-8.5m）+ E-2(-8.0m) 应急干式木栈桥保底撤离
		_add_box(grp, "SeaFlood_SubmarineDrift", Vector3(11.0, -8.5, 20.0), Vector3(17.0, 0.08, 34.0), sea, false, false)
		_add_rock_deck(grp, "FloodEscapeBridge_Em2", Vector3(11.5, E_M2, 13.5), Vector2(8.8, 2.2), timber, 0.34)
		_add_timber_portal_and_carbide_lamp(grp, "FloodEscape_Beacon", Vector3(11.5, E_M2, 13.5))
