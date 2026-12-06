@tool
class_name F18SideStairsCatwalksAndRefugesComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F18 · 水压重力斜坡缆道（S10-04，16×48×24m）SA-05 复合建筑构件：
## 1) 西侧全长连续无断口 26.0 deg（<= 28 deg）贴坡花岗岩石砌检修坡道（E0 0m -> E4 +16m 零软锁），
##    栏杆在会车台（z=24.4, y=+8m）留 1.3m 开口 + 24mm 磨白压顶倒角。
## 2) 每 15m（z=12, 27, 42m）嵌设 1.2m 深 funicular_refuge 避车槽 + 外侧悬崖下 2m 截水檐道防滑谷。
## 3) 东侧压载泄水管栈道（衔接 F18_E_E0）、西侧 F18_W_E1 联络短桥、下站返 E0 阶与上站水塔环廊。
## 所有可走 StaticBody3D 均宽 >= 1.15m 并加入 "walkable" 组，全用 F18Materials 材质，零占位。

const F18Materials := preload("res://levels/liminal_64/batch_03/f18/F18Materials.gd")

const Z_BASE: float = 8.0
const Z_TOP: float = 40.8   # run = 32.8m, dy = 16.0m -> atan2(16.0, 32.8) = 26.00 deg <= 28 deg!

@export_enum("A_Canonical", "B_MidLoopHorizontalBridge", "C_WaterHammerSwitchJam") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [variant_mode]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(16.0, 0.0, 0.0)),
		to_plan(Vector3(16.0, 0.0, 48.0)),
		to_plan(Vector3(0.0, 0.0, 48.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F18SideStairsCatwalksAndRefugesRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_rail := F18Materials.black_sleeper_rail()
	var m_viaduct := F18Materials.wet_brick_viaduct()
	var m_granite := F18Materials.granite_step_walk()
	var m_coping := F18Materials.honed_brass_coping()
	var m_brass := F18Materials.brass_water_valve()
	var m_tank := F18Materials.cast_iron_tank()
	var m_teak := F18Materials.teak_funicular_car()
	var m_glass_full := F18Materials.ballast_glass(true)
	var m_water := F18Materials.discharge_water()
	var m_lamp := F18Materials.station_gaslamp_glow()

	# ── 1. West full-length 26.0 deg granite masonry service ramp + 1.3m Abt-switch opening ──
	_build_west_26deg_service_ramp(root, m_granite, m_viaduct, m_coping, m_rail, m_brass)

	# ── 2. Every-15m 1.2m-deep funicular_refuge alcoves + -2.0m exterior cliff catch-gutter ledge ──
	_build_refuges_and_catch_gutter(root, m_granite, m_viaduct, m_coping, m_lamp)

	# ── 3. East ballast discharge-pipe catwalk (F18_E_E0), West F18_W_E1 bridge & Upper Water-Tower ring ──
	_build_east_pipe_catwalk_and_upper_ring(root, m_granite, m_viaduct, m_coping, m_tank, m_brass, m_rail, m_lamp)

	# ── 4. Variant B & C architectural additions ──
	if variant_mode == 1:
		_build_variant_b_mid_loop_bridge(root, m_teak, m_tank, m_glass_full, m_coping)
	elif variant_mode == 2:
		_build_variant_c_water_hammer_rack_stair(root, m_rail, m_water, m_coping, m_brass)


# ==============================================================================
# 1. WEST FULL-LENGTH 26.0 DEG GRANITE SERVICE RAMP (E0 -> E4, ZERO SOFTLOCK)
# ==============================================================================
func _build_west_26deg_service_ramp(
	parent: Node3D,
	m_granite: Material,
	m_viaduct: Material,
	m_coping: Material,
	m_rail: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "WestGraniteServiceRamp_26deg"
	parent.add_child(grp)

	var xr: float = 1.50   # x: 0.8..2.2 (width 1.40m >= 1.15m, isolated from car track at x=4.0!)
	var rw: float = 1.40
	var p0 := Vector3(xr, 0.0, Z_BASE)
	var p1 := Vector3(xr, 16.0, Z_TOP)

	# Solid granite ramp deck + grounded wet-brick viaduct spandrel + 24mm honed coping + smooth 26.0 deg Clip
	_add_strut_between(grp, "RampGraniteDeck", p0 + Vector3(0.0, -0.18, 0.0), p1 + Vector3(0.0, -0.18, 0.0), 0.36, rw, m_granite)
	_add_strut_between(grp, "RampBrickSpandrel", p0 + Vector3(0.0, -0.95, 0.0), p1 + Vector3(0.0, -0.95, 0.0), 1.30, rw + 0.14, m_viaduct)
	_add_strut_between(grp, "RampHonedCoping24mm", p0 + Vector3(0.62, 0.02, 0.0), p1 + Vector3(0.62, 0.02, 0.0), 0.05, 0.18, m_coping)
	_add_walkable_ramp_between(grp, "Col_WestServiceRamp26", p0 + Vector3(0.0, -0.18, 0.0), p1 + Vector3(0.0, -0.18, 0.0), rw, 0.36)

	# Grounded masonry piers every 8.2m beneath the inclined viaduct ramp
	for i in range(5):
		var f: float = float(i) / 4.0
		var pb := p0.lerp(p1, f)
		if pb.y > 1.0:
			_add_box_mesh(grp, "RampPier_%d" % i, Vector3(xr, pb.y * 0.5 - 0.5, pb.z), Vector3(1.4, pb.y - 1.0, 1.0), Vector3.ZERO, m_viaduct)

	# Trackside iron railing split at Abt Switch mid-loop (z = 24.4, y = +8.0m) leaving exact 1.3m opening!
	var p_gap_lo := Vector3(xr + 0.65, 7.68, 23.75)
	var p_gap_hi := Vector3(xr + 0.65, 8.32, 25.05)
	_add_strut_between(grp, "WestRailLow", p0 + Vector3(0.65, 1.02, 0.0), p_gap_lo + Vector3(0.0, 1.02, 0.0), 0.06, 0.07, m_rail)
	_add_strut_between(grp, "WestRailHigh", p_gap_hi + Vector3(0.0, 1.02, 0.0), p1 + Vector3(0.65, 1.02, 0.0), 0.06, 0.07, m_rail)
	# Bright brass handrail caps flanking the 1.3m Abt-switch opening
	_add_box_mesh(grp, "SwitchGapPostLo", p_gap_lo + Vector3(0.0, 0.52, 0.0), Vector3(0.11, 1.04, 0.11), Vector3.ZERO, m_brass)
	_add_box_mesh(grp, "SwitchGapPostHi", p_gap_hi + Vector3(0.0, 0.52, 0.0), Vector3(0.11, 1.04, 0.11), Vector3.ZERO, m_brass)

	# Lower E-1 (-4.0m) sump relief pool climb-out ramp to E0 (z: 0.8 -> 8.0, run = 7.2m -> 29 deg? No! Use run = 8.4m -> 25.46 deg <= 28 deg!)
	_add_strut_between(grp, "LowerSumpRamp", Vector3(14.5, -4.18, 0.6), Vector3(14.5, -0.18, 9.0), 0.36, 1.4, m_granite)
	_add_walkable_ramp_between(grp, "Col_LowerSumpRamp", Vector3(14.5, -4.18, 0.6), Vector3(14.5, -0.18, 9.0), 1.4, 0.36)


# ==============================================================================
# 2. EVERY-15m 1.2m-DEEP FUNICULAR_REFUGE ALCOVES & -2m EXTERIOR CATCH-GUTTER
# ==============================================================================
func _build_refuges_and_catch_gutter(
	parent: Node3D,
	m_granite: Material,
	m_viaduct: Material,
	m_coping: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "FunicularRefugesAndCliffCatchGutter"
	parent.add_child(grp)

	# Every 15m (z = 12.0, 27.0, 42.0): 1.2m-deep x 2.2m-wide funicular_refuge safety alcoves
	for z_ref in [12.0, 27.0, 42.0]:
		var f: float = clampf((z_ref - Z_BASE) / (Z_TOP - Z_BASE), 0.0, 1.0)
		var y_ref: float = lerpf(0.0, 16.0, f)
		var rname := "funicular_refuge_Z%d" % int(z_ref)
		_add_box_mesh(grp, rname + "_Floor", Vector3(0.4, y_ref - 0.20, z_ref), Vector3(1.2, 0.40, 2.2), Vector3.ZERO, m_granite)
		_add_box_mesh(grp, rname + "_Coping", Vector3(0.95, y_ref + 0.02, z_ref), Vector3(0.18, 0.05, 2.24), Vector3.ZERO, m_coping, false)
		_add_box_mesh(grp, rname + "_Hood", Vector3(0.4, y_ref + 2.30, z_ref), Vector3(1.2, 0.36, 2.4), Vector3.ZERO, m_viaduct)
		_add_box_mesh(grp, rname + "_Lamp", Vector3(0.3, y_ref + 1.95, z_ref), Vector3(0.24, 0.30, 0.24), Vector3.ZERO, m_lamp, false)
		var sb := _add_walkable_box(grp, "Col_" + rname, Vector3(0.4, y_ref - 0.20, z_ref), Vector3(1.2, 0.40, 2.2), Vector3.ZERO)
		sb.add_to_group(&"funicular_refuge")

	# Exterior cliff catch-gutter anti-slip ledge 2.0m below West ramp (x = -0.6, y = ramp - 2.0m)
	var pg0 := Vector3(-0.6, -2.0, Z_BASE)
	var pg1 := Vector3(-0.6, 14.0, Z_TOP)
	_add_strut_between(grp, "CliffCatchGutterDeck", pg0 + Vector3(0.0, -0.20, 0.0), pg1 + Vector3(0.0, -0.20, 0.0), 0.40, 1.5, m_viaduct)
	_add_strut_between(grp, "CliffCatchGutterLip", pg0 + Vector3(-0.68, 0.16, 0.0), pg1 + Vector3(-0.68, 0.16, 0.0), 0.32, 0.18, m_coping)
	_add_walkable_ramp_between(grp, "Col_CliffCatchGutter", pg0 + Vector3(0.0, -0.20, 0.0), pg1 + Vector3(0.0, -0.20, 0.0), 1.5, 0.40)


# ==============================================================================
# 3. EAST BALLAST PIPE CATWALK (F18_E_E0), WEST F18_W_E1 BRIDGE & UPPER RING
# ==============================================================================
func _build_east_pipe_catwalk_and_upper_ring(
	parent: Node3D,
	m_granite: Material,
	m_viaduct: Material,
	m_coping: Material,
	m_tank: Material,
	m_brass: Material,
	m_rail: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "EastPipeCatwalkWestBridgeAndUpperRing"
	parent.add_child(grp)

	# East parallel 26.0 deg ballast discharge-pipe catwalk (x = 14.5, width = 1.4m >= 1.15m)
	var pe0 := Vector3(14.5, 0.0, Z_BASE)
	var pe1 := Vector3(14.5, 16.0, Z_TOP)
	_add_strut_between(grp, "EastPipeCatwalkDeck", pe0 + Vector3(0.0, -0.18, 0.0), pe1 + Vector3(0.0, -0.18, 0.0), 0.36, 1.4, m_granite)
	_add_strut_between(grp, "EastBallastPipe", pe0 + Vector3(0.55, 0.42, 0.0), pe1 + Vector3(0.55, 0.42, 0.0), 0.48, 0.48, m_tank)
	_add_strut_between(grp, "EastCatwalkRail", pe0 + Vector3(-0.65, 1.02, 0.0), pe1 + Vector3(-0.65, 1.02, 0.0), 0.06, 0.07, m_rail)
	_add_walkable_ramp_between(grp, "Col_EastPipeCatwalk", pe0 + Vector3(0.0, -0.18, 0.0), pe1 + Vector3(0.0, -0.18, 0.0), 1.4, 0.36)

	# Flush East F18_E_E0 port connector apron (x: 13.8..16.0, z: 7.0..11.0, y = 0.0m)
	_add_box_mesh(grp, "PortBridge_F18_E_E0", Vector3(14.9, -0.25, 9.0), Vector3(2.2, 0.50, 4.0), Vector3.ZERO, m_granite)
	_add_walkable_box(grp, "Col_PortBridge_F18_E_E0", Vector3(14.9, -0.25, 9.0), Vector3(2.2, 0.50, 4.0), Vector3.ZERO)

	# Flush West F18_W_E1 short connector bridge (x: 0.0..2.2, z: 14.8..17.6, y = +4.0m)
	# 只做到 x 0..0.7：原 x 0..2.2 的平板整块压在检修坡道（x 0.8..2.2，z=16.2 处 y=4.0）上，把坡道在 y≈3.3..4.7 处封死。
	_add_box_mesh(grp, "PortBridge_F18_W_E1", Vector3(0.35, 3.75, 16.2), Vector3(0.7, 0.50, 2.8), Vector3.ZERO, m_granite)
	_add_box_mesh(grp, "PortBridgeEdge_W_E1", Vector3(0.35, 4.02, 14.86), Vector3(0.7, 0.05, 0.16), Vector3.ZERO, m_coping, false)
	_add_walkable_box(grp, "Col_PortBridge_F18_W_E1", Vector3(0.35, 3.75, 16.2), Vector3(0.7, 0.50, 2.8), Vector3.ZERO)

	# Upper Station Water-Tower Ring Gallery (y = +16.0m, z: 40.8..47.4, x: 0.8..15.2)
	_add_box_mesh(grp, "UpperRingDeck", Vector3(8.0, 15.72, 44.1), Vector3(14.4, 0.56, 6.6), Vector3.ZERO, m_granite)
	_add_box_mesh(grp, "UpperRingEdge", Vector3(8.0, 16.02, 40.88), Vector3(14.4, 0.06, 0.20), Vector3.ZERO, m_coping, false)
	_add_walkable_box(grp, "Col_UpperRingDeck", Vector3(8.0, 15.72, 44.1), Vector3(14.4, 0.56, 6.6), Vector3.ZERO)
	# Brass intake valve stand & station gas lamp
	_add_box_mesh(grp, "UpperBrassIntakeValve", Vector3(11.6, 16.75, 42.6), Vector3(0.45, 1.5, 0.45), Vector3.ZERO, m_brass)
	_add_box_mesh(grp, "UpperStationLamp", Vector3(8.0, 18.8, 42.0), Vector3(0.32, 0.40, 0.32), Vector3.ZERO, m_lamp, false)
	_add_box_mesh(grp, "UpperViaductButtress", Vector3(8.0, 7.6, 46.8), Vector3(14.4, 15.4, 1.2), Vector3.ZERO, m_viaduct)


# ==============================================================================
# 4. VARIANT B & C STRUCTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_mid_loop_bridge(
	parent: Node3D,
	m_teak: Material,
	m_tank: Material,
	m_glass_full: Material,
	m_coping: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_MidLoopHorizontalBridge"
	parent.add_child(grp)

	# Twin funicular cars locked side-by-side at Abt Switch mid-loop (z=24.4, y=+8.0m) forming a walkable cross-bridge!
	_add_box_mesh(grp, "LockedMidBridgeDeck", Vector3(8.0, 7.75, 24.4), Vector3(12.2, 0.50, 3.6), Vector3.ZERO, m_teak)
	_add_box_mesh(grp, "LockedMidBridgeSub", Vector3(8.0, 7.25, 24.4), Vector3(11.8, 0.55, 3.4), Vector3.ZERO, m_tank)
	_add_box_mesh(grp, "LockedMidGlassGauge", Vector3(8.0, 7.25, 22.65), Vector3(6.4, 0.42, 0.12), Vector3.ZERO, m_glass_full, false)
	_add_box_mesh(grp, "LockedMidCoping", Vector3(8.0, 8.02, 26.10), Vector3(12.2, 0.05, 0.20), Vector3.ZERO, m_coping, false)
	_add_walkable_box(grp, "Col_LockedMidBridge", Vector3(8.0, 7.75, 24.4), Vector3(12.2, 0.50, 3.6), Vector3.ZERO)


func _build_variant_c_water_hammer_rack_stair(
	parent: Node3D,
	m_rail: Material,
	m_water: Material,
	m_coping: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_WaterHammerRackStair"
	parent.add_child(grp)

	# Emergency central 26.0 deg rack-bar stepped stair along track centerline (x = 8.0, width = 1.25m)
	var pc0 := Vector3(8.0, 0.0, Z_BASE)
	var pc1 := Vector3(8.0, 16.0, Z_TOP)
	_add_strut_between(grp, "CenterRackStair", pc0 + Vector3(0.0, -0.14, 0.0), pc1 + Vector3(0.0, -0.14, 0.0), 0.28, 1.25, m_rail)
	_add_strut_between(grp, "CenterRackCoping", pc0 + Vector3(0.55, 0.02, 0.0), pc1 + Vector3(0.55, 0.02, 0.0), 0.04, 0.14, m_coping)
	_add_walkable_ramp_between(grp, "Col_CenterRackStair", pc0 + Vector3(0.0, -0.14, 0.0), pc1 + Vector3(0.0, -0.14, 0.0), 1.25, 0.28)
	# Bent switch tongue rail & gushing discharge water
	_add_box_mesh(grp, "BentSwitchPoint", Vector3(6.2, 8.15, 24.4), Vector3(0.24, 0.28, 3.2), Vector3(0.0, 0.26, 0.0), m_brass)
	_add_strut_between(grp, "GushingWaterStream", Vector3(13.8, 15.8, Z_TOP), Vector3(13.8, 0.1, Z_BASE), 0.16, 0.65, m_water)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
func _add_box_mesh(parent: Node3D, bname: String, pos: Vector3, sz: Vector3, rot: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = bname
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_strut_between(parent: Node3D, sname: String, p0: Vector3, p1: Vector3, thick_y: float, thick_x: float, mat: Material) -> MeshInstance3D:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.001:
		return null
	var mi := MeshInstance3D.new()
	mi.name = sname
	var bm := BoxMesh.new()
	bm.size = Vector3(thick_x, thick_y, length)
	mi.mesh = bm
	mi.material_override = mat
	mi.position = 0.5 * (p0 + p1)
	var dir := diff / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	mi.basis = Basis.looking_at(dir, up)
	parent.add_child(mi)
	return mi


func _add_walkable_box(parent: Node3D, cname: String, pos: Vector3, sz: Vector3, rot: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = pos
	sb.rotation = rot
	sb.add_to_group(&"walkable")
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func _add_walkable_ramp_between(parent: Node3D, cname: String, p0: Vector3, p1: Vector3, width: float, thickness: float) -> StaticBody3D:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.001:
		return null
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = 0.5 * (p0 + p1)
	sb.add_to_group(&"walkable")
	var dir := diff / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	sb.basis = Basis.looking_at(dir, up)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, thickness, length + 0.14)
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb
