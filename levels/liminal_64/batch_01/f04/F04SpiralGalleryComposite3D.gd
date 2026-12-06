@tool
class_name F04SpiralGalleryComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F04 · 涡流跌水竖井（S05-05，16×28×16m）复合建筑构件：
## 1) 贴沉井外壁无断口连续螺旋石砌检修道（每盘一圈升 4.0m，从 E-1 -4.0m 盘旋至 +20m/+24m 进水挑台与井口天桥，
##    宽 2.2m、中线坡度 6.23 deg / 内沿 7.64 deg 严格 <= 20 deg，底面全配 0.6m 厚青砖拱券托架与 6 根贯通实心砖垛）。
## 2) E-1 (-4.0m) 消力池外圈防滑石道（含双侧 18 deg 浅滩上岸斜坡）与 E0 (0.0m) 2.4m 宽闸门环廊 + 4 座落地径向导流墩跳台。
## 3) +20.0m 切向进水涡室挑台与 +24.0m 井口集水天桥；三变体差异化（A 标准 / B W3 高水位浮桥对接环 / C W0 干涸井底暗门步道）。

const F04Materials := preload("res://levels/liminal_64/batch_01/f04/F04Materials.gd")

const SHAFT_CENTER: Vector3 = Vector3(8.0, 0.0, 8.0)
const OUTER_WALL_R: float = 7.0
const SPIRAL_IN_R: float = 4.8
const SPIRAL_OUT_R: float = 7.0   # width = 2.2m
const E0_IN_R: float = 4.6        # width = 2.4m
const SEGS_PER_TURN: int = 12
const RISE_PER_TURN: float = 4.0
## 螺旋道第 0 圈 (s < SPIRAL_FIRST_SEG) 被 E0 楼板整圈盖住（净空 < 胶囊），无法步行；
## 改由 BasinDescent 下行坡承担 E0 -> E-1，螺旋道从 E0 平面（θ=300 deg）起步。
const SPIRAL_FIRST_SEG: int = 10
## E0(0.0m) -> E-1 顶面(-3.4m) 的下行坡覆盖 θ = 90..180 deg（南->西），20.5 deg，宽 2.1m。
const DESCENT_A_TOP: float = PI
const DESCENT_A_BOT: float = PI * 0.5
const DESCENT_R_IN: float = 4.9

@export_enum("A_Canonical", "B_HighWaterW3", "C_DrainedSumpW0") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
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
		to_plan(Vector3(16.0, 0.0, 16.0)),
		to_plan(Vector3(0.0, 0.0, 16.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F04SpiralGalleryRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_stone := F04Materials.dry_bush_stone()
	var m_brick := F04Materials.glazed_brick()
	var m_granite := F04Materials.wet_blue_granite()
	var m_edge := F04Materials.light_granite_edge()
	var m_iron := F04Materials.verdigris_iron()
	var m_brass := F04Materials.polished_brass()
	var m_gauge := F04Materials.porcelain_gauge()
	var m_lamp := F04Materials.gas_lamp_lens()

	# ── 1. Six continuous vertical glazed-brick structural piers (-4m -> +24m) ──
	_build_vertical_brick_piers(root, m_brick, m_granite)

	# ── 2. E-1 (-4.0m) stilling-basin outer non-slip dry ring + twin 18 deg beach ramps ──
	_build_em1_basin_ring_and_ramps(root, m_stone, m_granite, m_edge, m_iron, m_brass)

	# ── 3. E0 (0.0m) 2.4m-wide sluice gate ring + 4 grounded radial flow-guide piers ──
	_build_e0_sluice_ring_and_piers(root, m_stone, m_brick, m_edge, m_iron, m_brass)

	# ── 3b. E0 (0.0m) -> E-1 (-3.4m) walkable descent ramp (south-west quadrant) ──
	_build_basin_descent_ramp(root, m_stone, m_brick, m_edge, m_iron, m_brass)

	# ── 4. Continuous helical stone inspection gallery (-4.0m -> +24.0m, 7 turns, 0.6m brick vault) ──
	_build_continuous_spiral_gallery(root, m_stone, m_brick, m_edge, m_iron, m_brass, m_lamp)

	# ── 5. +20.0m tangential intake balcony & +24.0m wellhead collector skybridge ──
	_build_top_intake_and_skybridge(root, m_stone, m_brick, m_edge, m_iron, m_brass)

	# ── 6. Variant-specific structural additions ──
	if variant_mode == 1:
		_build_variant_b_high_water_dock(root, m_edge, m_iron, m_brass, m_gauge, m_lamp)
	elif variant_mode == 2:
		_build_variant_c_drained_sump_walkways(root, m_stone, m_edge, m_iron, m_brass, m_granite)


# ==============================================================================
# 1. SIX CONTINUOUS SOLID GLAZED-BRICK PIERS (-4m -> +24m)
# ==============================================================================
func _build_vertical_brick_piers(parent: Node3D, m_brick: Material, m_granite: Material) -> void:
	var grp := Node3D.new()
	grp.name = "SpiralSupportBrickPiers"
	parent.add_child(grp)

	var pier_h: float = 28.0
	var y_mid: float = 10.0  # -4.0 .. +24.0
	for i in range(6):
		var ang: float = float(i) * TAU / 6.0
		# 垛外侧面须退到 r<=4.60（螺旋内沿 4.8），给贴内沿走的胶囊(0.29)留足余量，否则会被垛角卡住
		var r_pier: float = SPIRAL_IN_R - 0.40
		var pos := SHAFT_CENTER + Vector3(cos(ang) * r_pier, y_mid, sin(ang) * r_pier)
		var rot := Vector3(0.0, -ang, 0.0)
		_add_box_mesh(grp, "BrickPier_%02d" % i, pos, Vector3(0.40, pier_h, 0.65), rot, m_brick)
		_add_box_mesh(grp, "PierFoot_%02d" % i, SHAFT_CENTER + Vector3(cos(ang) * r_pier, -3.65, sin(ang) * r_pier), Vector3(0.85, 0.70, 0.90), rot, m_granite)
		_add_static_box(grp, "Col_BrickPier_%02d" % i, pos, Vector3(0.40, pier_h, 0.66), rot)


# ==============================================================================
# 2. E-1 (-4.0m) STILLING BASIN RING & TWIN 18 DEG BEACH CLIMB-OUT RAMPS
# ==============================================================================
func _build_em1_basin_ring_and_ramps(
	parent: Node3D,
	m_stone: Material,
	m_granite: Material,
	m_edge: Material,
	m_iron: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "Em1_StillingBasinDryRing"
	parent.add_child(grp)

	var y_top: float = -3.4
	var y_bot: float = -4.0
	var d_theta: float = TAU / float(SEGS_PER_TURN)
	var r_mid: float = 0.5 * (E0_IN_R + OUTER_WALL_R)
	var rad_w: float = OUTER_WALL_R - E0_IN_R

	for i in range(SEGS_PER_TURN):
		var a0: float = float(i) * d_theta
		var a1: float = float(i + 1) * d_theta
		var am: float = 0.5 * (a0 + a1)
		var deck_m := _make_helical_prism_mesh(E0_IN_R, OUTER_WALL_R, a0, a1, y_bot, y_top, y_bot, y_top)
		_add_mesh_node(grp, "BasinRing_%02d" % i, deck_m, SHAFT_CENTER, Vector3.ZERO, m_stone, true)
		var edge_m := _make_helical_prism_mesh(E0_IN_R - 0.04, E0_IN_R + 0.18, a0, a1, y_top - 0.08, y_top + 0.03, y_top - 0.08, y_top + 0.03)
		_add_mesh_node(grp, "BasinEdge_%02d" % i, edge_m, SHAFT_CENTER, Vector3.ZERO, m_edge, false)

		var chord: float = 2.0 * r_mid * sin(d_theta * 0.5) * 1.05
		var p_mid := SHAFT_CENTER + Vector3(cos(am) * r_mid, 0.5 * (y_bot + y_top), sin(am) * r_mid)
		_add_static_box(grp, "Col_BasinRing_%02d" % i, p_mid, Vector3(rad_w, y_top - y_bot, chord), Vector3(0.0, -am, 0.0))

	# Twin 18 deg anti-softlock climb-out stone ramps from -4.0m shallow beach up to -3.4m dry ring
	# dy = 0.60m, run = 1.85m -> atan2(0.60, 1.85) = 17.97 deg (~18 deg)
	for ramp_ang in [PI * 0.5, PI * 1.5]:
		var tag := "S" if ramp_ang < PI else "N"
		var dir_out := Vector3(cos(ramp_ang), 0.0, sin(ramp_ang))
		var p_low := SHAFT_CENTER + dir_out * (E0_IN_R - 1.85) + Vector3(0.0, -4.0, 0.0)
		var p_high := SHAFT_CENTER + dir_out * E0_IN_R + Vector3(0.0, -3.4, 0.0)
		var rdir := (p_high - p_low).normalized()
		var rlen: float = p_low.distance_to(p_high)
		var mi := MeshInstance3D.new()
		mi.name = "BeachClimbRamp18_%s" % tag
		var bm := BoxMesh.new()
		bm.size = Vector3(1.8, 0.36, rlen)
		mi.mesh = bm
		mi.material_override = m_granite
		mi.position = 0.5 * (p_low + p_high) + Vector3(0.0, -0.18, 0.0)
		mi.basis = Basis.looking_at(rdir, Vector3.UP)
		grp.add_child(mi)
		_add_static_ramp_between(grp, "Col_BeachRamp_%s" % tag, p_low + Vector3(0.0, -0.18, 0.0), p_high + Vector3(0.0, -0.18, 0.0), 1.8, 0.36)
		# Brass grab rail along ramp edge
		var side := Vector3(-dir_out.z, 0.0, dir_out.x) * 0.85
		_add_strut_between(grp, "BeachRail_%s" % tag, p_low + side + Vector3(0.0, 0.95, 0.0), p_high + side + Vector3(0.0, 0.95, 0.0), 0.06, 0.06, m_brass)
		_add_box_mesh(grp, "BeachPost_%s" % tag, p_low + side + Vector3(0.0, 0.48, 0.0), Vector3(0.08, 0.96, 0.08), Vector3.ZERO, m_iron)


# ==============================================================================
# 3. E0 (0.0m) 2.4m-WIDE SLUICE GATE RING & 4 GROUNDED RADIAL GUIDE PIERS
# ==============================================================================
func _build_e0_sluice_ring_and_piers(
	parent: Node3D,
	m_stone: Material,
	m_brick: Material,
	m_edge: Material,
	m_iron: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E0_SluiceRingAndGuidePiers"
	parent.add_child(grp)

	var y_top: float = 0.0
	var slab_t: float = 0.60
	var d_theta: float = TAU / float(SEGS_PER_TURN)
	var r_mid: float = 0.5 * (E0_IN_R + OUTER_WALL_R)
	var rad_w: float = OUTER_WALL_R - E0_IN_R

	# E0 horizontal ring gallery on 0.60m glazed-brick vault soffit + wall corbels
	for i in range(SEGS_PER_TURN):
		# Leave clean opening at segment 0 so the continuous helical ramp transitions smoothly through E0
		if i == 0:
			continue
		# Segments 3..5 (θ 90..180 deg) are replaced by the BasinDescent ramp
		if i >= 3 and i <= 5:
			continue
		var a0: float = float(i) * d_theta
		var a1: float = float(i + 1) * d_theta
		var am: float = 0.5 * (a0 + a1)
		var deck_m := _make_helical_prism_mesh(E0_IN_R, OUTER_WALL_R, a0, a1, y_top - 0.16, y_top, y_top - 0.16, y_top)
		_add_mesh_node(grp, "E0Deck_%02d" % i, deck_m, SHAFT_CENTER, Vector3.ZERO, m_stone, true)
		var vault_m := _make_helical_prism_mesh(E0_IN_R + 0.06, OUTER_WALL_R, a0, a1, y_top - slab_t, y_top - 0.16, y_top - slab_t, y_top - 0.16)
		_add_mesh_node(grp, "E0Vault_%02d" % i, vault_m, SHAFT_CENTER, Vector3.ZERO, m_brick, true)
		var edge_m := _make_helical_prism_mesh(E0_IN_R - 0.04, E0_IN_R + 0.18, a0, a1, y_top - 0.06, y_top + 0.03, y_top - 0.06, y_top + 0.03)
		_add_mesh_node(grp, "E0Edge_%02d" % i, edge_m, SHAFT_CENTER, Vector3.ZERO, m_edge, false)

		var chord: float = 2.0 * r_mid * sin(d_theta * 0.5) * 1.05
		var p_mid := SHAFT_CENTER + Vector3(cos(am) * r_mid, y_top - slab_t * 0.5, sin(am) * r_mid)
		_add_static_box(grp, "Col_E0Ring_%02d" % i, p_mid, Vector3(rad_w, slab_t, chord), Vector3(0.0, -am, 0.0))

		# Brick arch-corbel bracket anchored into outer granite wall
		_add_radial_brick_corbel(grp, "E0Corbel_%02d" % i, am, y_top - slab_t, E0_IN_R + 0.2, OUTER_WALL_R, 1.5, m_brick, m_iron)

	# Four grounded radial flow-guide masonry piers projecting into shaft at E0 (0, 90, 180, 270 deg)
	for k in range(4):
		var ang: float = float(k) * PI * 0.5
		var r_pier_in: float = 2.8
		var r_pier_out: float = E0_IN_R
		var r_pc: float = 0.5 * (r_pier_in + r_pier_out)
		var plen: float = r_pier_out - r_pier_in
		var pier_h: float = 4.0  # Grounded all the way down to -4.0m basin floor!
		var p_pos := SHAFT_CENTER + Vector3(cos(ang) * r_pc, -pier_h * 0.5, sin(ang) * r_pc)
		var rot := Vector3(0.0, -ang, 0.0)
		_add_box_mesh(grp, "GuidePierBody_%d" % k, p_pos, Vector3(plen, pier_h, 1.4), rot, m_brick)
		# Bright chamfered granite jump-platform cap at y = 0.0m
		_add_box_mesh(grp, "GuidePierCap_%d" % k, SHAFT_CENTER + Vector3(cos(ang) * r_pc, 0.02, sin(ang) * r_pc), Vector3(plen + 0.08, 0.12, 1.52), rot, m_edge)
		_add_static_box(grp, "Col_GuidePier_%d" % k, p_pos, Vector3(plen + 0.08, pier_h + 0.08, 1.52), rot)
		# Brass sluice handwheel post on outer side of guide pier
		var p_wheel := SHAFT_CENTER + Vector3(cos(ang) * (r_pier_out - 0.25), 0.85, sin(ang) * (r_pier_out - 0.25))
		_add_box_mesh(grp, "ValvePost_%d" % k, p_wheel - Vector3(0.0, 0.42, 0.0), Vector3(0.12, 0.85, 0.12), Vector3.ZERO, m_iron)
		_add_cyl_mesh(grp, "ValveWheel_%d" % k, p_wheel, 0.28, 0.08, m_brass)


# ==============================================================================
# 3b. E0 (0.0m) -> E-1 (-3.4m) HELICAL DESCENT RAMP (θ = 180 -> 90 deg, 20.5 deg)
# ==============================================================================
func _build_basin_descent_ramp(
	parent: Node3D,
	m_stone: Material,
	m_brick: Material,
	m_edge: Material,
	m_iron: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "BasinDescentRamp_E0_to_Em1"
	parent.add_child(grp)

	var sub_segs: int = 6
	var y_hi: float = 0.0
	var y_lo: float = -3.4
	var r_out: float = OUTER_WALL_R
	var r_in: float = DESCENT_R_IN
	var deck_h: float = 0.16
	var vault_h: float = 0.60

	for k in range(sub_segs):
		# k = 0 is the low (E-1, θ=90 deg) end; angle increases toward E0 (θ=180 deg)
		var t0: float = float(k) / float(sub_segs)
		var t1: float = float(k + 1) / float(sub_segs)
		var a0: float = lerpf(DESCENT_A_BOT, DESCENT_A_TOP, t0)
		var a1: float = lerpf(DESCENT_A_BOT, DESCENT_A_TOP, t1)
		var am: float = 0.5 * (a0 + a1)
		var y0: float = lerpf(y_lo, y_hi, t0)
		var y1: float = lerpf(y_lo, y_hi, t1)
		var ym: float = 0.5 * (y0 + y1)

		var seg_node := Node3D.new()
		seg_node.name = "DescentSeg_%02d" % k
		grp.add_child(seg_node)

		var deck_m := _make_helical_prism_mesh(r_in, r_out, a0, a1, y0 - deck_h, y0, y1 - deck_h, y1)
		_add_mesh_node(seg_node, "Deck", deck_m, SHAFT_CENTER, Vector3.ZERO, m_stone, true)
		var vault_m := _make_helical_prism_mesh(r_in + 0.08, r_out, a0, a1, y0 - deck_h - vault_h, y0 - deck_h, y1 - deck_h - vault_h, y1 - deck_h)
		_add_mesh_node(seg_node, "BrickVaultSoffit", vault_m, SHAFT_CENTER, Vector3.ZERO, m_brick, true)
		var edge_m := _make_helical_prism_mesh(r_in - 0.04, r_in + 0.16, a0, a1, y0 - 0.06, y0 + 0.03, y1 - 0.06, y1 + 0.03)
		_add_mesh_node(seg_node, "JumpEdge", edge_m, SHAFT_CENTER, Vector3.ZERO, m_edge, false)

		# 螺旋坡面须用与网格共棱的 trimesh 碰撞：弦向斜盒在 15 deg 接缝处会错出 ~0.1m 的棱，
		# 20 deg 坡上会把行走中的胶囊卡住（soak 每个接缝停 3 s）。
		var col_m := _make_helical_prism_mesh(r_in, r_out, a0, a1, y0 - vault_h, y0, y1 - vault_h, y1)
		_add_static_trimesh(seg_node, "Col_DescentRamp", col_m)

		if k % 2 == 1 and ym > -2.5:
			_add_radial_brick_corbel(seg_node, "VaultCorbel", am, ym - deck_h - vault_h, r_in + 0.20, r_out, 1.45, m_brick, m_iron)

		# Inner verdigris-iron pipe guardrail + brass handrail (matches the spiral gallery)
		var r_rail: float = r_in + 0.04
		var q0 := SHAFT_CENTER + Vector3(cos(a0) * r_rail, y0, sin(a0) * r_rail)
		var q1 := SHAFT_CENTER + Vector3(cos(a1) * r_rail, y1, sin(a1) * r_rail)
		_add_box_mesh(seg_node, "RailPost", q0 + Vector3(0.0, 0.60, 0.0), Vector3(0.08, 1.20, 0.08), Vector3.ZERO, m_iron)
		_add_strut_between(seg_node, "TopBrassRail", q0 + Vector3(0.0, 1.18, 0.0), q1 + Vector3(0.0, 1.18, 0.0), 0.06, 0.06, m_brass)
		_add_strut_between(seg_node, "MidPipeRail", q0 + Vector3(0.0, 0.62, 0.0), q1 + Vector3(0.0, 0.62, 0.0), 0.05, 0.05, m_iron)


# ==============================================================================
# 4. CONTINUOUS HELICAL STONE GALLERY (-4.0m -> +24.0m, 0.6m BRICK VAULT SOFFIT)
# ==============================================================================
func _build_continuous_spiral_gallery(
	parent: Node3D,
	m_stone: Material,
	m_brick: Material,
	m_edge: Material,
	m_iron: Material,
	m_brass: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "ContinuousSpiralStoneGallery_7Turns"
	parent.add_child(grp)

	# 7 full turns from y = -3.4m (E-1 dry ring) up to y = +24.0m wellhead:
	# Total rise = 27.4m over 7 turns -> 3.914m/turn (~4.0m/turn)
	# Centerline slope = atan2(3.914, 37.07) = 6.03 deg, inner-edge slope = 7.40 deg (strictly <= 20 deg!)
	var total_segs: int = SEGS_PER_TURN * 7
	var y_start: float = -3.4
	var y_end: float = 24.0
	var dy_seg: float = (y_end - y_start) / float(total_segs)
	var d_theta: float = TAU / float(SEGS_PER_TURN)
	var r_mid: float = 0.5 * (SPIRAL_IN_R + SPIRAL_OUT_R)
	var rad_w: float = SPIRAL_OUT_R - SPIRAL_IN_R  # 2.2m
	var deck_h: float = 0.16
	var vault_h: float = 0.60

	for s in range(SPIRAL_FIRST_SEG, total_segs):
		var a0: float = float(s) * d_theta
		var a1: float = float(s + 1) * d_theta
		var am: float = 0.5 * (a0 + a1)
		var y0: float = y_start + float(s) * dy_seg
		var y1: float = y_start + float(s + 1) * dy_seg
		var ym: float = 0.5 * (y0 + y1)

		var seg_node := Node3D.new()
		seg_node.name = "SpiralSeg_%03d" % s
		grp.add_child(seg_node)

		# Dry bush-stone walking surface + 0.60m glazed-brick arched vault soffit beneath
		var deck_m := _make_helical_prism_mesh(SPIRAL_IN_R, SPIRAL_OUT_R, a0, a1, y0 - deck_h, y0, y1 - deck_h, y1)
		_add_mesh_node(seg_node, "Deck", deck_m, SHAFT_CENTER, Vector3.ZERO, m_stone, true)

		var vault_m := _make_helical_prism_mesh(SPIRAL_IN_R + 0.08, SPIRAL_OUT_R, a0, a1, y0 - deck_h - vault_h, y0 - deck_h, y1 - deck_h - vault_h, y1 - deck_h)
		_add_mesh_node(seg_node, "BrickVaultSoffit", vault_m, SHAFT_CENTER, Vector3.ZERO, m_brick, true)

		# Bright granite chamfered inner edge strip
		var edge_m := _make_helical_prism_mesh(SPIRAL_IN_R - 0.04, SPIRAL_IN_R + 0.16, a0, a1, y0 - 0.06, y0 + 0.03, y1 - 0.06, y1 + 0.03)
		_add_mesh_node(seg_node, "JumpEdge", edge_m, SHAFT_CENTER, Vector3.ZERO, m_edge, false)

		# Smooth inclined StaticBody3D ramp collider (2.2m wide, 0.60m thick)
		var p_m0 := SHAFT_CENTER + Vector3(cos(a0) * r_mid, y0 - 0.30, sin(a0) * r_mid)
		var p_m1 := SHAFT_CENTER + Vector3(cos(a1) * r_mid, y1 - 0.30, sin(a1) * r_mid)
		_add_static_ramp_between(seg_node, "Col_SpiralRamp", p_m0, p_m1, rad_w, 0.60)

		# Every 2nd segment: glazed-brick arch corbel anchored into outer 1.0m granite caisson wall
		if s % 2 == 0 and ym > -2.5:
			_add_radial_brick_corbel(seg_node, "VaultCorbel", am, ym - deck_h - vault_h, SPIRAL_IN_R + 0.20, OUTER_WALL_R, 1.45, m_brick, m_iron)

		# Inner 1.2m verdigris-iron pipe guardrail + brass handrail (skip every 6th segment for shaft access gap)
		if s % 6 != 3:
			var r_rail: float = SPIRAL_IN_R + 0.08
			var r0 := SHAFT_CENTER + Vector3(cos(a0) * r_rail, y0, sin(a0) * r_rail)
			var r1 := SHAFT_CENTER + Vector3(cos(a1) * r_rail, y1, sin(a1) * r_rail)
			_add_box_mesh(seg_node, "RailPost", r0 + Vector3(0.0, 0.60, 0.0), Vector3(0.08, 1.20, 0.08), Vector3.ZERO, m_iron)
			_add_strut_between(seg_node, "TopBrassRail", r0 + Vector3(0.0, 1.18, 0.0), r1 + Vector3(0.0, 1.18, 0.0), 0.06, 0.06, m_brass)
			_add_strut_between(seg_node, "MidPipeRail", r0 + Vector3(0.0, 0.62, 0.0), r1 + Vector3(0.0, 0.62, 0.0), 0.05, 0.05, m_iron)

		# Staggered moisture-proof 2300K gas wall lamps along outer caisson wall
		if s % 8 == 2:
			var p_lamp := SHAFT_CENTER + Vector3(cos(am) * (OUTER_WALL_R - 0.25), ym + 2.2, sin(am) * (OUTER_WALL_R - 0.25))
			_add_box_mesh(seg_node, "WallGasLamp", p_lamp, Vector3(0.24, 0.34, 0.24), Vector3.ZERO, m_lamp, false)
			_add_box_mesh(seg_node, "LampBracket", p_lamp + Vector3(0.0, 0.20, 0.0), Vector3(0.32, 0.08, 0.32), Vector3.ZERO, m_iron)


# ==============================================================================
# 5. +20.0m TANGENTIAL INTAKE BALCONY & +24.0m WELLHEAD COLLECTOR SKYBRIDGE
# ==============================================================================
func _build_top_intake_and_skybridge(
	parent: Node3D,
	m_stone: Material,
	m_brick: Material,
	m_edge: Material,
	m_iron: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "TopIntakeBalconyAndWellheadSkybridge"
	parent.add_child(grp)

	# +20.0m Tangential Intake Sluice Terrace (North chord inside caisson, z: 1.2..4.2, x: 4.0..12.0)
	_add_box_mesh(grp, "IntakeTerrace_Deck", Vector3(8.0, 19.90, 2.7), Vector3(8.0, 0.20, 3.0), Vector3.ZERO, m_stone)
	_add_box_mesh(grp, "IntakeTerrace_Vault", Vector3(8.0, 19.50, 2.7), Vector3(7.8, 0.60, 2.8), Vector3.ZERO, m_brick)
	_add_box_mesh(grp, "IntakeTerrace_Edge", Vector3(8.0, 20.01, 4.15), Vector3(8.0, 0.06, 0.20), Vector3.ZERO, m_edge, false)
	_add_static_box(grp, "Col_IntakeTerrace", Vector3(8.0, 19.65, 2.7), Vector3(8.0, 0.70, 3.0), Vector3.ZERO)
	# Twin heavy diagonal brick/iron arch struts supporting +20m terrace from North caisson wall
	for sx in [5.4, 10.6]:
		_add_strut_between(grp, "IntakeBrace_%d" % int(sx), Vector3(sx, 17.6, 1.2), Vector3(sx, 19.3, 4.0), 0.26, 0.28, m_brick)

	# +24.0m Wellhead Collector Skybridge spanning across the 8.0m shaft opening (x: 6.8..9.2, z: 1.2..14.8)
	var span_l: float = 13.6
	var bw: float = 2.4
	_add_box_mesh(grp, "WellheadBridge_Deck", Vector3(8.0, 23.90, 8.0), Vector3(bw, 0.20, span_l), Vector3.ZERO, m_stone)
	_add_box_mesh(grp, "WellheadBridge_Girder", Vector3(8.0, 23.56, 8.0), Vector3(bw - 0.24, 0.48, span_l), Vector3.ZERO, m_iron)
	_add_static_box(grp, "Col_WellheadBridge", Vector3(8.0, 23.70, 8.0), Vector3(bw, 0.60, span_l), Vector3.ZERO)

	# Twin verdigris-iron side trusses + brass handrails + end knee-braces
	for sx in [-1.12, 1.12]:
		var tag := "E" if sx > 0 else "W"
		var tx: float = 8.0 + sx
		_add_strut_between(grp, "SkyBridgeRail_%s" % tag, Vector3(tx, 25.10, 1.4), Vector3(tx, 25.10, 14.6), 0.06, 0.07, m_brass)
		_add_strut_between(grp, "SkyBridgeMid_%s" % tag, Vector3(tx, 24.55, 1.4), Vector3(tx, 24.55, 14.6), 0.05, 0.05, m_iron)
		for k in range(7):
			var zp: float = lerpf(1.4, 14.6, float(k) / 6.0)
			_add_box_mesh(grp, "SkyBridgePost_%s_%d" % [tag, k], Vector3(tx, 24.55, zp), Vector3(0.08, 1.10, 0.08), Vector3.ZERO, m_iron)
		_add_strut_between(grp, "SkyBridgeKneeN_%s" % tag, Vector3(tx, 21.8, 1.2), Vector3(tx, 23.4, 3.6), 0.20, 0.20, m_iron)
		_add_strut_between(grp, "SkyBridgeKneeS_%s" % tag, Vector3(tx, 21.8, 14.8), Vector3(tx, 23.4, 12.4), 0.20, 0.20, m_iron)


# ==============================================================================
# 6. VARIANT B & C STRUCTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_high_water_dock(
	parent: Node3D,
	m_edge: Material,
	m_iron: Material,
	m_brass: Material,
	m_gauge: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_W3_PontoonDockRing"
	parent.add_child(grp)

	# Grounded W3 (+4.0m) pontoon docking spur on East & West piers + vertical guide stanchions
	for ang in [0.0, PI]:
		var tag := "E" if ang < 1.0 else "W"
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var p_dock := SHAFT_CENTER + dir * 4.0 + Vector3(0.0, 4.0, 0.0)
		var rot := Vector3(0.0, -ang, 0.0)
		_add_box_mesh(grp, "W3DockDeck_%s" % tag, p_dock + Vector3(0.0, -0.15, 0.0), Vector3(1.6, 0.30, 2.2), rot, m_edge)
		_add_static_box(grp, "Col_W3Dock_%s" % tag, p_dock + Vector3(0.0, -0.15, 0.0), Vector3(1.6, 0.30, 2.2), rot)
		# Vertical guide stanchion extending down to E0 guide pier (zero floating)
		_add_box_mesh(grp, "W3GuidePost_%s" % tag, SHAFT_CENTER + dir * 3.4 + Vector3(0.0, 2.0, 0.0), Vector3(0.24, 4.0, 0.24), rot, m_iron)
		# Porcelain W3 water gauge + warm lamp
		_add_box_mesh(grp, "W3Gauge_%s" % tag, SHAFT_CENTER + dir * 4.5 + Vector3(0.0, 4.6, 0.0), Vector3(0.08, 0.80, 0.36), rot, m_gauge)
		_add_box_mesh(grp, "W3Lamp_%s" % tag, SHAFT_CENTER + dir * 4.4 + Vector3(0.0, 5.2, 0.0), Vector3(0.24, 0.30, 0.24), rot, m_lamp, false)
		_add_box_mesh(grp, "W3LampCap_%s" % tag, SHAFT_CENTER + dir * 4.4 + Vector3(0.0, 5.38, 0.0), Vector3(0.30, 0.08, 0.30), rot, m_brass)


func _build_variant_c_drained_sump_walkways(
	parent: Node3D,
	m_stone: Material,
	m_edge: Material,
	m_iron: Material,
	m_brass: Material,
	m_granite: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_W0_DrainedSumpFloor"
	parent.add_child(grp)

	# Exposed dry -4.0m central sump floor + cruciform dry-stone walkways to central drain secret door
	_add_box_mesh(grp, "DrainedSumpSlab", SHAFT_CENTER + Vector3(0.0, -4.25, 0.0), Vector3(9.4, 0.50, 9.4), Vector3.ZERO, m_granite)
	_add_static_box(grp, "Col_DrainedSumpSlab", SHAFT_CENTER + Vector3(0.0, -4.25, 0.0), Vector3(9.4, 0.50, 9.4), Vector3.ZERO)
	_add_box_mesh(grp, "SumpWalk_NS", SHAFT_CENTER + Vector3(0.0, -3.92, 0.0), Vector3(1.8, 0.16, 9.2), Vector3.ZERO, m_stone)
	_add_box_mesh(grp, "SumpWalk_EW", SHAFT_CENTER + Vector3(0.0, -3.92, 0.0), Vector3(9.2, 0.16, 1.8), Vector3.ZERO, m_stone)
	# Central bronze/iron drain hatch ring
	_add_cyl_mesh(grp, "CentralDrainFrame", SHAFT_CENTER + Vector3(0.0, -3.82, 0.0), 1.25, 0.18, m_iron)
	_add_cyl_mesh(grp, "CentralDrainBrassRim", SHAFT_CENTER + Vector3(0.0, -3.72, 0.0), 1.32, 0.06, m_brass)
	_add_box_mesh(grp, "DrainMarkerEdge", SHAFT_CENTER + Vector3(0.0, -3.86, 1.5), Vector3(1.4, 0.08, 0.4), Vector3.ZERO, m_edge, false)


# ==============================================================================
# HELICAL PRISM & CORBEL HELPERS
# ==============================================================================
func _add_radial_brick_corbel(
	parent: Node3D,
	cname: String,
	angle_rad: float,
	y_under: float,
	r_tip: float,
	r_wall: float,
	drop_h: float,
	m_brick: Material,
	m_iron: Material
) -> void:
	var croot := Node3D.new()
	croot.name = cname
	croot.position = SHAFT_CENTER + Vector3(0.0, y_under, 0.0)
	croot.rotation = Vector3(0.0, -angle_rad, 0.0)
	parent.add_child(croot)

	# Glazed-brick masonry wall pilaster pad
	_add_box_mesh(croot, "WallPad", Vector3(r_wall - 0.14, -drop_h * 0.5, 0.0), Vector3(0.28, drop_h, 0.42), Vector3.ZERO, m_brick)
	# Diagonal brick/iron arch-corbel rib
	var p_wall := Vector3(r_wall - 0.18, -drop_h + 0.16, 0.0)
	var p_tip := Vector3(r_tip, -0.10, 0.0)
	_add_strut_between(croot, "ArchCorbelRib", p_wall, p_tip, 0.24, 0.30, m_brick)
	# Iron tension tie beneath vault
	_add_strut_between(croot, "IronTie", Vector3(r_wall - 0.18, -0.12, 0.0), p_tip, 0.10, 0.12, m_iron)


func _make_helical_prism_mesh(
	r_in: float,
	r_out: float,
	a0: float,
	a1: float,
	y0_bot: float,
	y0_top: float,
	y1_bot: float,
	y1_top: float
) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var p_in0_b := Vector3(cos(a0) * r_in, y0_bot, sin(a0) * r_in)
	var p_out0_b := Vector3(cos(a0) * r_out, y0_bot, sin(a0) * r_out)
	var p_out1_b := Vector3(cos(a1) * r_out, y1_bot, sin(a1) * r_out)
	var p_in1_b := Vector3(cos(a1) * r_in, y1_bot, sin(a1) * r_in)

	var p_in0_t := Vector3(p_in0_b.x, y0_top, p_in0_b.z)
	var p_out0_t := Vector3(p_out0_b.x, y0_top, p_out0_b.z)
	var p_out1_t := Vector3(p_out1_b.x, y1_top, p_out1_b.z)
	var p_in1_t := Vector3(p_in1_b.x, y1_top, p_in1_b.z)

	_st_quad(st, p_in0_t, p_out0_t, p_out1_t, p_in1_t)
	_st_quad(st, p_in1_b, p_out1_b, p_out0_b, p_in0_b)
	_st_quad(st, p_in0_b, p_in0_t, p_in1_t, p_in1_b)
	_st_quad(st, p_out1_b, p_out1_t, p_out0_t, p_out0_b)
	_st_quad(st, p_out0_b, p_out0_t, p_in0_t, p_in0_b)
	_st_quad(st, p_in1_b, p_in1_t, p_out1_t, p_out1_b)

	st.generate_normals()
	return st.commit()


func _st_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(b)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(c)

	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(a)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(c)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(d)


func _add_mesh_node(
	parent: Node3D,
	mname: String,
	mesh_res: Mesh,
	pos: Vector3,
	rot: Vector3,
	mat: Material,
	cast_shadow: bool
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mname
	mi.mesh = mesh_res
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_box_mesh(
	parent: Node3D,
	bname: String,
	pos: Vector3,
	sz: Vector3,
	rot: Vector3,
	mat: Material,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	return _add_mesh_node(parent, bname, bm, pos, rot, mat, cast_shadow)


func _add_cyl_mesh(
	parent: Node3D,
	cname: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material
) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 16
	return _add_mesh_node(parent, cname, cm, pos, Vector3.ZERO, mat, true)


func _add_strut_between(
	parent: Node3D,
	sname: String,
	p0: Vector3,
	p1: Vector3,
	thick_y: float,
	thick_x: float,
	mat: Material
) -> MeshInstance3D:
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


func _add_static_box(
	parent: Node3D,
	cname: String,
	pos: Vector3,
	sz: Vector3,
	rot: Vector3
) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = pos
	sb.rotation = rot
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func _add_static_trimesh(parent: Node3D, cname: String, mesh_res: Mesh) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = SHAFT_CENTER
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = mesh_res.create_trimesh_shape()
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func _add_static_ramp_between(
	parent: Node3D,
	cname: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	thickness: float
) -> StaticBody3D:
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.001:
		return null
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = 0.5 * (p0 + p1)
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
