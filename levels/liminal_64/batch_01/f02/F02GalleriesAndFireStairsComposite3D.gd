@tool
class_name F02GalleriesAndFireStairsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F02 · 帕特诺斯特循环电梯核心筒（S10-08，12×28×12m）复合建筑构件：
## 1) 多标高环形候梯廊（E-1 -4m, E0 0m, E1 +4m, E2 +8m, E3 +12m 及 +16m/+20m/+24m 机房环廊）
##    暗灰水磨石地面（厚 >=0.52m）+ 底面铸铁工字梁与三角斜撑托架 + 真实 StaticBody3D 碰撞体，
##    精准避开中央双联井道口（x:3.8..8.2, z:4.6..7.4）与东西剪刀梯井。
## 2) E1 (+4.0m) 跨井格栅短桥（碰撞宽 1.10m，带双侧钢桁架边梁与锚固斜撑）
##    与 E2 (+8.0m) 15 deg 错层办公连廊短坡。
## 3) 井筒外围常驻 25.5 deg 剪刀形消防折返钢梯（沿西壁/东壁从 E-1 -4.0m 逐层贯通至 +24.0m 顶机房，
##    含逐级格栅踏步、双铸铁斜梁、休息平台、立柱支承与平滑斜坡碰撞体，零软锁）。

const F02Materials := preload("res://levels/liminal_64/batch_01/f02/F02Materials.gd")

const CORE_W: float = 12.0
const CORE_D: float = 12.0
const WALL_IN: float = 0.6
const WALL_OUT_X: float = 11.4
const WALL_OUT_Z: float = 11.4

# Central twin Paternoster shaft void (strictly clear)
const SHAFT_X0: float = 3.8
const SHAFT_X1: float = 8.2
const SHAFT_Z0: float = 4.6
const SHAFT_Z1: float = 7.4

# West & East scissor fire-stair bands
const STAIR_W: float = 1.4
const WEST_STAIR_X_MID: float = 1.35
const EAST_STAIR_X_MID: float = 10.65
# North end pulled to 1.9 (was 1.5): the north landing (z 0.6..1.9) must leave a >= 1.1m free band beside the
# port corner pier (which protrudes to z 0.775), otherwise the foot of the west flights / arrival of the east
# flights is a 0.72m slot the capsule (and navmesh) cannot use once the flight has its inner guard.
const STAIR_Z_NORTH: float = 1.9
const STAIR_Z_SOUTH: float = 9.9  # run = 8.0m, dy = 4.0m -> atan2(4.0, 8.0) = 26.57 deg (< 50 deg max floor angle)

@export_enum("A_Canonical", "B_ClockLockedStair", "C_ReversedLiminal") var variant_mode: int = 0:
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
		to_plan(Vector3(CORE_W, 0.0, 0.0)),
		to_plan(Vector3(CORE_W, 0.0, CORE_D)),
		to_plan(Vector3(0.0, 0.0, CORE_D)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F02GalleriesAndFireStairsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_terrazzo := F02Materials.dark_terrazzo()
	var m_iron := F02Materials.shaft_cast_iron()
	var m_grating := F02Materials.steel_grating()
	var m_brass := F02Materials.brushed_brass()
	var m_oak := F02Materials.light_oak()
	var m_tile := F02Materials.cream_glazed_tile()
	var m_plaque := F02Materials.porcelain_plaque()
	var m_amber := F02Materials.indicator_amber()
	var m_mud := F02Materials.liminal_mud_wood()

	# ── 1. Four continuous corner cast-iron structural columns (-4m -> +24m) ──
	_build_corner_columns(root, m_iron, m_tile)

	# ── 2. Multi-level ring elevator lobbies (-4m, 0m, +4m, +8m, +12m, +16m, +20m, +24m) ──
	var levels: Array[Dictionary] = [
		{"tag": "Em1_Pit", "y": -4.0, "cut_w": false, "cut_e": false, "grounded": true},
		{"tag": "E0_Main", "y": 0.0, "cut_w": true, "cut_e": false, "grounded": false},
		{"tag": "E1_Mid", "y": 4.0, "cut_w": false, "cut_e": true, "grounded": false},
		{"tag": "E2_Office", "y": 8.0, "cut_w": true, "cut_e": false, "grounded": false},
		{"tag": "E3_Upper", "y": 12.0, "cut_w": false, "cut_e": true, "grounded": false},
		{"tag": "E4_Maint", "y": 16.0, "cut_w": true, "cut_e": false, "grounded": false},
		{"tag": "E5_Maint", "y": 20.0, "cut_w": false, "cut_e": true, "grounded": false},
		{"tag": "E6_Machine", "y": 24.0, "cut_w": true, "cut_e": false, "grounded": false},
	]
	for lv in levels:
		var deck_mat: Material = m_terrazzo
		if variant_mode == 2 and float(lv["y"]) < 0.0:
			deck_mat = m_mud
		_build_ring_level(
			root,
			String(lv["tag"]),
			float(lv["y"]),
			bool(lv["cut_w"]),
			bool(lv["cut_e"]),
			bool(lv["grounded"]),
			deck_mat, m_iron, m_brass, m_plaque
		)

	# ── 3. E1 (+4.0m) cross-shaft steel grating bridge (collision width 1.10m) ──
	var bridge_deck_mat: Material = m_mud if variant_mode == 2 else m_grating
	_build_e1_cross_shaft_bridge(root, bridge_deck_mat, m_iron, m_brass)

	# ── 4. E2 (+8.0m) 15 deg split-level office connector ramp ──
	_build_e2_split_level_ramp(root, m_terrazzo, m_iron, m_brass)

	# ── 5. Permanent 25.5 deg scissor fire-escape steel stairs (-4m -> +24m) ──
	_build_scissor_fire_stairs(root, m_grating, m_iron, m_brass)

	# ── 6. Variant-specific architectural details ──
	if variant_mode == 1:
		_build_variant_b_clock_lock_thresholds(root, m_oak, m_brass, m_iron, m_amber)
	elif variant_mode == 2:
		_build_variant_c_liminal_pit_catwalk(root, m_mud, m_iron, m_brass, m_amber)


# ==============================================================================
# 1. CONTINUOUS CAST-IRON CORNER COLUMNS
# ==============================================================================
func _build_corner_columns(parent: Node3D, m_iron: Material, m_tile: Material) -> void:
	var grp := Node3D.new()
	grp.name = "CoreCornerColumns"
	parent.add_child(grp)

	var col_h: float = 28.0
	var y_mid: float = 10.0  # -4.0 .. +24.0
	var shaft_corners: Array[Vector2] = [
		Vector2(SHAFT_X0 - 0.16, SHAFT_Z0 - 0.16),
		Vector2(SHAFT_X1 + 0.16, SHAFT_Z0 - 0.16),
		Vector2(SHAFT_X0 - 0.16, SHAFT_Z1 + 0.16),
		Vector2(SHAFT_X1 + 0.16, SHAFT_Z1 + 0.16),
	]
	for i in range(shaft_corners.size()):
		var pt: Vector2 = shaft_corners[i]
		_add_box_mesh(grp, "ShaftCornerCol_%02d" % i, Vector3(pt.x, y_mid, pt.y), Vector3(0.32, col_h, 0.32), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "ShaftColPlinth_%02d" % i, Vector3(pt.x, -3.7, pt.y), Vector3(0.56, 0.60, 0.56), Vector3.ZERO, m_tile)
		_add_static_box(grp, "Col_ShaftCorner_%02d" % i, Vector3(pt.x, y_mid, pt.y), Vector3(0.34, col_h, 0.34), Vector3.ZERO)


# ==============================================================================
# 2. MULTI-LEVEL RING GALLERIES (TERAZZO >= 0.52m + I-BEAMS + WALL CORBELS)
# ==============================================================================
func _build_ring_level(
	parent: Node3D,
	tag: String,
	y_top: float,
	cut_west_stair: bool,
	cut_east_stair: bool,
	is_grounded_pit: bool,
	m_deck: Material,
	m_iron: Material,
	m_brass: Material,
	m_plaque: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "Level_%s" % tag
	parent.add_child(grp)

	var slab_t: float = 0.54
	var x_left_start: float = 2.15 if cut_west_stair else WALL_IN
	var x_right_end: float = 9.85 if cut_east_stair else WALL_OUT_X

	# North lobby slab (z: 0.6 .. 4.6)
	_add_gallery_slab(grp, "NorthLobby", x_left_start, x_right_end, WALL_IN, SHAFT_Z0, y_top, slab_t, m_deck, m_iron)
	# South lobby slab (z: 7.4 .. 11.4)
	_add_gallery_slab(grp, "SouthLobby", x_left_start, x_right_end, SHAFT_Z1, WALL_OUT_Z, y_top, slab_t, m_deck, m_iron)

	# Stair landing tabs at the ends where the scissor stairs arrive/depart
	if cut_west_stair:
		# West stair climbs N->S (z: 1.5 -> 9.9), so South landing (z: 9.8..11.4) & North apron (z: 0.6..1.5) are solid
		_add_gallery_slab(grp, "WestNorthApron", WALL_IN, 2.15, WALL_IN, STAIR_Z_NORTH, y_top, slab_t, m_deck, m_iron)
		_add_gallery_slab(grp, "WestSouthLanding", WALL_IN, 2.15, STAIR_Z_SOUTH, WALL_OUT_Z, y_top, slab_t, m_deck, m_iron)
	if cut_east_stair:
		# East stair climbs S->N (z: 9.9 -> 1.5), so North landing (z: 0.6..1.5) & South apron (z: 9.9..11.4) are solid
		_add_gallery_slab(grp, "EastNorthLanding", 9.85, WALL_OUT_X, WALL_IN, STAIR_Z_NORTH, y_top, slab_t, m_deck, m_iron)
		_add_gallery_slab(grp, "EastSouthApron", 9.85, WALL_OUT_X, STAIR_Z_SOUTH, WALL_OUT_Z, y_top, slab_t, m_deck, m_iron)

	# West & East narrow walkways alongside the central twin shaft (z: 4.6 .. 7.4)
	_add_gallery_slab(grp, "WestSideWalk", x_left_start, SHAFT_X0, SHAFT_Z0, SHAFT_Z1, y_top, slab_t, m_deck, m_iron)
	_add_gallery_slab(grp, "EastSideWalk", SHAFT_X1, x_right_end, SHAFT_Z0, SHAFT_Z1, y_top, slab_t, m_deck, m_iron)

	# Brushed brass shaft-edge threshold nosing around twin shaft opening (x:3.8..8.2, z:4.6..7.4)
	_add_box_mesh(grp, "BrassRim_N", Vector3(6.0, y_top + 0.015, SHAFT_Z0 - 0.08), Vector3(SHAFT_X1 - SHAFT_X0 + 0.32, 0.04, 0.16), Vector3.ZERO, m_brass)
	_add_box_mesh(grp, "BrassRim_S", Vector3(6.0, y_top + 0.015, SHAFT_Z1 + 0.08), Vector3(SHAFT_X1 - SHAFT_X0 + 0.32, 0.04, 0.16), Vector3.ZERO, m_brass)
	_add_box_mesh(grp, "BrassRim_W", Vector3(SHAFT_X0 - 0.08, y_top + 0.015, 6.0), Vector3(0.16, 0.04, SHAFT_Z1 - SHAFT_Z0), Vector3.ZERO, m_brass)
	_add_box_mesh(grp, "BrassRim_E", Vector3(SHAFT_X1 + 0.08, y_top + 0.015, 6.0), Vector3(0.16, 0.04, SHAFT_Z1 - SHAFT_Z0), Vector3.ZERO, m_brass)

	# Porcelain floor number plaque mounted on north shaft lintel column
	_add_box_mesh(grp, "FloorPlaque", Vector3(SHAFT_X0 - 0.25, y_top + 2.1, SHAFT_Z0 - 0.20), Vector3(0.42, 0.28, 0.05), Vector3.ZERO, m_plaque)

	# Structural under-beams & triangular cast-iron wall corbels (zero floating slabs!)
	if not is_grounded_pit:
		var y_beam: float = y_top - slab_t
		# Transverse cast-iron I-beams spanning North & South of the shaft
		for zb in [2.4, SHAFT_Z0 - 0.16, SHAFT_Z1 + 0.16, 9.6]:
			var bx0: float = x_left_start
			var bx1: float = x_right_end
			var bw: float = bx1 - bx0
			_add_box_mesh(grp, "IBeamWeb_Z%d" % int(zb * 10), Vector3(0.5 * (bx0 + bx1), y_beam - 0.16, zb), Vector3(bw, 0.32, 0.12), Vector3.ZERO, m_iron)
			_add_box_mesh(grp, "IBeamFlg_Z%d" % int(zb * 10), Vector3(0.5 * (bx0 + bx1), y_beam - 0.34, zb), Vector3(bw, 0.07, 0.28), Vector3.ZERO, m_iron)

		# Triangular diagonal wall corbel brackets anchored into North & South brick walls
		for xc in [3.2, 6.0, 8.8]:
			_add_rect_corbel(grp, "Corbel_N_%d" % int(xc), Vector3(xc, y_beam, WALL_IN), Vector3(0.0, 0.0, 1.0), 1.8, 1.35, m_iron)
			_add_rect_corbel(grp, "Corbel_S_%d" % int(xc), Vector3(xc, y_beam, WALL_OUT_Z), Vector3(0.0, 0.0, -1.0), 1.8, 1.35, m_iron)

		# Wall corbels on West & East walls where not occupied by scissor stair cutout
		if not cut_west_stair:
			_add_rect_corbel(grp, "Corbel_W_Mid", Vector3(WALL_IN, y_beam, 6.0), Vector3(1.0, 0.0, 0.0), 1.6, 1.25, m_iron)
		if not cut_east_stair:
			_add_rect_corbel(grp, "Corbel_E_Mid", Vector3(WALL_OUT_X, y_beam, 6.0), Vector3(-1.0, 0.0, 0.0), 1.6, 1.25, m_iron)

	# Safety iron railings along West & East shaft flanks (leaving North/South cabin boarding portals open)
	_add_guard_rail(grp, "ShaftRail_W", Vector3(SHAFT_X0 - 0.08, y_top, SHAFT_Z0), Vector3(SHAFT_X0 - 0.08, y_top, SHAFT_Z1), m_iron, m_brass)
	_add_guard_rail(grp, "ShaftRail_E", Vector3(SHAFT_X1 + 0.08, y_top, SHAFT_Z0), Vector3(SHAFT_X1 + 0.08, y_top, SHAFT_Z1), m_iron, m_brass)

	# Guard rails protecting open scissor stairwells
	if cut_west_stair:
		_add_guard_rail(grp, "StairWellRail_W", Vector3(2.18, y_top, STAIR_Z_NORTH), Vector3(2.18, y_top, STAIR_Z_SOUTH), m_iron, m_brass)
	if cut_east_stair:
		_add_guard_rail(grp, "StairWellRail_E", Vector3(9.82, y_top, STAIR_Z_NORTH), Vector3(9.82, y_top, STAIR_Z_SOUTH), m_iron, m_brass)


func _add_gallery_slab(
	parent: Node3D,
	sname: String,
	x0: float,
	x1: float,
	z0: float,
	z1: float,
	y_top: float,
	thick: float,
	m_deck: Material,
	m_iron: Material
) -> void:
	var w: float = x1 - x0
	var d: float = z1 - z0
	if w < 0.1 or d < 0.1:
		return
	var cx: float = 0.5 * (x0 + x1)
	var cz: float = 0.5 * (z0 + z1)
	var deck_h: float = 0.14
	var shell_h: float = maxf(0.36, thick - deck_h)

	_add_box_mesh(parent, sname + "_Deck", Vector3(cx, y_top - deck_h * 0.5, cz), Vector3(w, deck_h, d), Vector3.ZERO, m_deck)
	_add_box_mesh(parent, sname + "_UnderShell", Vector3(cx, y_top - deck_h - shell_h * 0.5, cz), Vector3(w, shell_h, d), Vector3.ZERO, m_iron)
	_add_static_box(parent, "Col_" + sname, Vector3(cx, y_top - thick * 0.5, cz), Vector3(w, thick, d), Vector3.ZERO)


func _add_rect_corbel(
	parent: Node3D,
	cname: String,
	wall_origin: Vector3,
	inward_dir: Vector3,
	reach: float,
	drop_h: float,
	m_iron: Material
) -> void:
	var dir := inward_dir.normalized()
	var p_wall_top := wall_origin + dir * 0.10
	var p_wall_bot := wall_origin + dir * 0.10 + Vector3(0.0, -drop_h, 0.0)
	var p_tip := wall_origin + dir * reach + Vector3(0.0, -0.14, 0.0)

	# Wall anchor plate
	_add_strut_between(parent, cname + "_Plate", p_wall_top, p_wall_bot, 0.18, 0.26, m_iron)
	# Diagonal cast-iron compression strut
	_add_strut_between(parent, cname + "_Diag", p_wall_bot + Vector3(0.0, 0.14, 0.0), p_tip, 0.16, 0.18, m_iron)
	# Inner gusset rib
	_add_strut_between(parent, cname + "_Gusset", p_wall_top.lerp(p_wall_bot, 0.45), p_wall_top.lerp(p_tip, 0.55), 0.10, 0.12, m_iron)


# ==============================================================================
# 3. E1 (+4.0m) CROSS-SHAFT STEEL GRATING SHORT BRIDGE (COLLISION WIDTH 1.10m)
# ==============================================================================
func _build_e1_cross_shaft_bridge(
	parent: Node3D,
	m_grating: Material,
	m_iron: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E1_CrossShaftGratingBridge"
	parent.add_child(grp)

	var y_top: float = 4.0
	var x_c: float = 6.0  # Center divider between West (up) and East (down) cabins
	var z0: float = SHAFT_Z0 - 0.12
	var z1: float = SHAFT_Z1 + 0.12
	var span: float = z1 - z0
	var z_mid: float = 0.5 * (z0 + z1)
	var col_w: float = 1.10
	var half_w: float = col_w * 0.5

	# Grating deck + real 1.10m-wide StaticBody3D collider
	_add_box_mesh(grp, "GratingDeck", Vector3(x_c, y_top - 0.08, z_mid), Vector3(0.84, 0.14, span), Vector3.ZERO, m_grating)
	_add_static_box(grp, "Col_GratingBridge", Vector3(x_c, y_top - 0.16, z_mid), Vector3(col_w, 0.32, span), Vector3.ZERO)

	# Twin steel truss edge beams (0.58m tall) with Warren diagonals & brass handrail cap
	var truss_h: float = 0.58
	var bays: int = 4
	var bay_l: float = span / float(bays)
	for sx in [-1.0, 1.0]:
		var tag := "R" if sx > 0 else "L"
		var gx: float = x_c + sx * (half_w - 0.07)
		# Bottom flange girder + top chord + brass top bar
		_add_box_mesh(grp, "GirderBot_%s" % tag, Vector3(gx, y_top - 0.16, z_mid), Vector3(0.14, 0.24, span + 0.2), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "GirderTop_%s" % tag, Vector3(gx, y_top + truss_h, z_mid), Vector3(0.10, 0.08, span), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "GirderBrass_%s" % tag, Vector3(gx, y_top + truss_h + 0.05, z_mid), Vector3(0.08, 0.04, span), Vector3.ZERO, m_brass)

		for i in range(bays + 1):
			var zp: float = z0 + float(i) * bay_l
			_add_box_mesh(grp, "TrussPost_%s_%d" % [tag, i], Vector3(gx, y_top + truss_h * 0.5, zp), Vector3(0.08, truss_h, 0.08), Vector3.ZERO, m_iron)
			if i < bays:
				var p_a := Vector3(gx, y_top + (0.04 if i % 2 == 0 else truss_h - 0.04), zp)
				var p_b := Vector3(gx, y_top + (truss_h - 0.04 if i % 2 == 0 else 0.04), zp + bay_l)
				_add_strut_between(grp, "TrussDiag_%s_%d" % [tag, i], p_a, p_b, 0.06, 0.06, m_iron)

		# Anchored diagonal knee-braces into North & South E1 gallery girders
		_add_strut_between(grp, "BridgeBraceN_%s" % tag, Vector3(gx, y_top - 0.95, z0 - 0.1), Vector3(gx, y_top - 0.20, z0 + 0.85), 0.12, 0.12, m_iron)
		_add_strut_between(grp, "BridgeBraceS_%s" % tag, Vector3(gx, y_top - 0.95, z1 + 0.1), Vector3(gx, y_top - 0.20, z1 - 0.85), 0.12, 0.12, m_iron)


# ==============================================================================
# 4. E2 (+8.0m) 15 DEG SPLIT-LEVEL OFFICE CONNECTOR RAMP
# ==============================================================================
func _build_e2_split_level_ramp(
	parent: Node3D,
	m_terrazzo: Material,
	m_iron: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E2_SplitLevelConnectorRamp_15deg"
	parent.add_child(grp)

	# Connects E2 (+8.0m) South-West lobby to a raised +9.0m South-East split-level office bay
	# Horizontal run = 3.74m, vertical rise = 1.00m -> atan2(1.0, 3.74) = 14.97 deg (~15 deg)
	var z_ramp: float = 9.6
	var ramp_w: float = 1.6
	var p_low := Vector3(3.2, 8.0, z_ramp)
	var p_high := Vector3(6.94, 9.0, z_ramp)

	# Raised split-level office landing at +9.0m (x: 6.94 .. 9.85, z: 8.6 .. 11.2). It stops at the east stair
	# channel (x >= 9.85): the E2 -> E3 east flight starts at (10.65, 8.0, 9.9) and a landing slab 0.5m above
	# that foot left only 0.5m of headroom, so the flight could never be entered.
	_add_gallery_slab(grp, "SplitOfficeLanding_P9m", 6.94, 9.85, 8.6, 11.2, 9.0, 0.50, m_terrazzo, m_iron)
	_add_guard_rail(grp, "SplitLandingRail_E", Vector3(9.78, 9.0, 8.6), Vector3(9.78, 9.0, 11.2), m_iron, m_brass)
	# Support columns grounding +9.0m landing onto E2 (+8.0m) slab
	for cx in [7.15, 9.65]:
		for cz in [8.8, 10.95]:
			_add_box_mesh(grp, "SplitCol_%d_%d" % [int(cx * 10), int(cz * 10)], Vector3(cx, 8.25, cz), Vector3(0.20, 0.50, 0.20), Vector3.ZERO, m_iron)

	# 15-degree inclined ramp slab + steel side stringers + handrails + smooth collider
	var ramp_dir := (p_high - p_low).normalized()
	var ramp_len: float = p_low.distance_to(p_high)
	var ramp_mid := 0.5 * (p_low + p_high)

	var mi := MeshInstance3D.new()
	mi.name = "Ramp15_Deck"
	var bm := BoxMesh.new()
	bm.size = Vector3(ramp_w, 0.26, ramp_len)
	mi.mesh = bm
	mi.material_override = m_terrazzo
	mi.position = ramp_mid + Vector3(0.0, -0.13, 0.0)
	mi.basis = Basis.looking_at(ramp_dir, Vector3.UP)
	grp.add_child(mi)

	_add_static_ramp_between(grp, "Col_Ramp15", p_low + Vector3(0.0, -0.13, 0.0), p_high + Vector3(0.0, -0.13, 0.0), ramp_w, 0.26)

	# The ramp rails are real guards: the ramp is entered at its foot / head only, never over its low flank.
	for sz in [-0.88, 0.88]:
		_add_static_slope_guard(
			grp,
			"Col_Ramp15_Guard_%s" % ("S" if sz > 0 else "N"),
			p_low.lerp(p_high, 0.06) + Vector3(0.0, 0.0, sz),
			p_high + Vector3(0.0, 0.0, sz),
			0.16, 1.02
		)

	for sz in [-0.76, 0.76]:
		var tag := "S" if sz > 0 else "N"
		var s0 := p_low + Vector3(0.0, -0.10, sz)
		var s1 := p_high + Vector3(0.0, -0.10, sz)
		_add_strut_between(grp, "Ramp15_Stringer_%s" % tag, s0, s1, 0.24, 0.09, m_iron)
		_add_strut_between(grp, "Ramp15_BrassRail_%s" % tag, s0 + Vector3(0.0, 1.05, 0.0), s1 + Vector3(0.0, 1.05, 0.0), 0.06, 0.06, m_brass)
		for f in [0.0, 0.5, 1.0]:
			var pp := s0.lerp(s1, f)
			_add_box_mesh(grp, "Ramp15_Post_%s_%d" % [tag, int(f * 10)], pp + Vector3(0.0, 0.52, 0.0), Vector3(0.07, 1.05, 0.07), Vector3.ZERO, m_iron)


# ==============================================================================
# 5. PERMANENT 25.5 DEG SCISSOR FIRE-ESCAPE STEEL STAIRS (-4m -> +24m)
# ==============================================================================
func _build_scissor_fire_stairs(
	parent: Node3D,
	m_grating: Material,
	m_iron: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "PerimeterScissorFireStairs_25p5deg"
	parent.add_child(grp)

	# 7 continuous alternating flights from E-1 (-4.0m) up to +24.0m top machine room:
	# Each flight: dy = 4.0m, dz = 8.40m -> slope = atan2(4.0, 8.40) = 25.46 deg <= 25.5 deg!
	var flights: Array[Dictionary] = [
		{"name": "Flight_01_W_Em1_E0", "y0": -4.0, "y1": 0.0, "west": true},
		{"name": "Flight_02_E_E0_E1", "y0": 0.0, "y1": 4.0, "west": false},
		{"name": "Flight_03_W_E1_E2", "y0": 4.0, "y1": 8.0, "west": true},
		{"name": "Flight_04_E_E2_E3", "y0": 8.0, "y1": 12.0, "west": false},
		{"name": "Flight_05_W_E3_E4", "y0": 12.0, "y1": 16.0, "west": true},
		{"name": "Flight_06_E_E4_E5", "y0": 16.0, "y1": 20.0, "west": false},
		{"name": "Flight_07_W_E5_E6", "y0": 20.0, "y1": 24.0, "west": true},
	]
	for fl in flights:
		_build_straight_stair_flight(
			grp,
			String(fl["name"]),
			float(fl["y0"]),
			float(fl["y1"]),
			bool(fl["west"]),
			m_grating, m_iron, m_brass
		)


func _build_straight_stair_flight(
	parent: Node3D,
	fname: String,
	y0: float,
	y1: float,
	is_west: bool,
	m_grating: Material,
	m_iron: Material,
	m_brass: Material
) -> void:
	var fnode := Node3D.new()
	fnode.name = fname
	parent.add_child(fnode)

	var x_mid: float = WEST_STAIR_X_MID if is_west else EAST_STAIR_X_MID
	var z_start: float = STAIR_Z_NORTH if is_west else STAIR_Z_SOUTH
	var z_end: float = STAIR_Z_SOUTH if is_west else STAIR_Z_NORTH
	var x_in: float = x_mid + (STAIR_W * 0.5 if is_west else -STAIR_W * 0.5)
	var x_wall: float = WALL_IN if is_west else WALL_OUT_X

	var p0 := Vector3(x_mid, y0, z_start)
	var p1 := Vector3(x_mid, y1, z_end)

	# 1) 20 real steel-grating treads + brass nosing lips (0.20m rise, 0.42m tread run)
	var steps: int = 20
	var dy: float = (y1 - y0) / float(steps)
	var dz: float = (z_end - z_start) / float(steps)
	for i in range(steps):
		var zt: float = z_start + (float(i) + 0.5) * dz
		var yt: float = y0 + (float(i) + 1.0) * dy
		_add_box_mesh(fnode, "Tread_%02d" % i, Vector3(x_mid, yt - 0.035, zt), Vector3(STAIR_W - 0.10, 0.07, absf(dz) + 0.04), Vector3.ZERO, m_grating)
		var z_nose: float = zt - signf(dz) * (absf(dz) * 0.46)
		_add_box_mesh(fnode, "Nose_%02d" % i, Vector3(x_mid, yt - 0.015, z_nose), Vector3(STAIR_W - 0.14, 0.03, 0.06), Vector3.ZERO, m_brass)

	# 2) Twin cast-iron inclined stringers + inner handrail + baluster posts
	for sx in [-STAIR_W * 0.48, STAIR_W * 0.48]:
		var tag := "R" if sx > 0 else "L"
		var s0 := p0 + Vector3(sx, -0.14, 0.0)
		var s1 := p1 + Vector3(sx, -0.14, 0.0)
		_add_strut_between(fnode, "Stringer_%s" % tag, s0, s1, 0.28, 0.09, m_iron)

	var r0 := Vector3(x_in, y0 + 1.02, z_start)
	var r1 := Vector3(x_in, y1 + 1.02, z_end)
	_add_strut_between(fnode, "BrassHandrail", r0, r1, 0.06, 0.07, m_brass)
	_add_strut_between(fnode, "MidGuardBar", r0 + Vector3(0.0, -0.46, 0.0), r1 + Vector3(0.0, -0.46, 0.0), 0.04, 0.04, m_iron)
	# The inner handrail line is a real guard: it keeps the lobby-side edge of the flight closed so the
	# flight is only entered at its foot and left at its head. Without it the navmesh (max climb 0.4m) and any
	# corner-cutting walker try to climb the low flank of the ramp from the side, where a capsule cannot.
	# Guard line sits flush with the tread edge (outside the walkable width), not over it.
	var x_guard: float = x_in + (0.08 if x_in > x_mid else -0.08)
	_add_static_slope_guard(
		fnode,
		"Col_StairInnerGuard",
		Vector3(x_guard, lerpf(y0, y1, 0.025), lerpf(z_start, z_end, 0.025)),
		Vector3(x_guard, y1, z_end),
		0.16, 1.02
	)
	for k in range(5):
		var f: float = float(k) / 4.0
		var bp := Vector3(x_in, lerpf(y0, y1, f) + 0.50, lerpf(z_start, z_end, f))
		_add_box_mesh(fnode, "RailPost_%d" % k, bp, Vector3(0.07, 1.02, 0.07), Vector3.ZERO, m_iron)

	# 3) Mid-flight cast-iron support column + wall-anchored diagonal bracket (zero floating)
	var z_mid: float = 0.5 * (z_start + z_end)
	var y_mid: float = 0.5 * (y0 + y1)
	var col_h: float = maxf(0.4, y_mid - y0 - 0.16)
	_add_box_mesh(fnode, "MidSupportCol", Vector3(x_in, y0 + col_h * 0.5, z_mid), Vector3(0.16, col_h, 0.16), Vector3.ZERO, m_iron)
	_add_strut_between(fnode, "MidWallBracket", Vector3(x_wall, y_mid - 1.1, z_mid), Vector3(x_in, y_mid - 0.20, z_mid), 0.14, 0.14, m_iron)

	# 4) Smooth 25.46-deg inclined StaticBody3D ramp collider
	_add_static_ramp_between(fnode, "Col_StairRamp", p0 + Vector3(0.0, -0.14, 0.0), p1 + Vector3(0.0, -0.14, 0.0), STAIR_W, 0.26)


# ==============================================================================
# 6. VARIANT B & C SPECIFIC ARCHITECTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_clock_lock_thresholds(
	parent: Node3D,
	m_oak: Material,
	m_brass: Material,
	m_iron: Material,
	m_amber: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_ClockLockedThresholds"
	parent.add_child(grp)

	# Flat-locked hinged threshold bridges + amber lock beacons on E0..E3
	for y_lv in [0.0, 4.0, 8.0, 12.0]:
		for zb in [SHAFT_Z0 + 0.22, SHAFT_Z1 - 0.22]:
			_add_box_mesh(grp, "LockBridge_%d_%d" % [int(y_lv), int(zb * 10)], Vector3(6.0, y_lv - 0.06, zb), Vector3(4.2, 0.12, 0.44), Vector3.ZERO, m_oak)
			_add_box_mesh(grp, "LockTrim_%d_%d" % [int(y_lv), int(zb * 10)], Vector3(6.0, y_lv - 0.01, zb), Vector3(4.2, 0.04, 0.12), Vector3.ZERO, m_brass)
			_add_static_box(grp, "Col_LockBridge_%d_%d" % [int(y_lv), int(zb * 10)], Vector3(6.0, y_lv - 0.10, zb), Vector3(4.2, 0.20, 0.44), Vector3.ZERO)
		# Overhead lintel lock indicator
		_add_box_mesh(grp, "LockBeacon_%d" % int(y_lv), Vector3(6.0, y_lv + 2.85, SHAFT_Z0 - 0.15), Vector3(0.60, 0.22, 0.16), Vector3.ZERO, m_amber, false)
		_add_box_mesh(grp, "LockCasing_%d" % int(y_lv), Vector3(6.0, y_lv + 2.85, SHAFT_Z0 - 0.12), Vector3(0.72, 0.30, 0.12), Vector3.ZERO, m_iron)


func _build_variant_c_liminal_pit_catwalk(
	parent: Node3D,
	m_mud: Material,
	m_iron: Material,
	m_brass: Material,
	m_amber: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_LiminalPitOverhang"
	parent.add_child(grp)

	# Grounded E-1 (-2.0m) maintenance observation catwalk supported on 4 pit-floor iron columns
	var y_cat: float = -2.0
	_add_gallery_slab(grp, "PitCatwalk_N", 2.4, 9.6, 2.8, 4.4, y_cat, 0.50, m_mud, m_iron)
	for cx in [2.6, 9.4]:
		for cz in [3.0, 4.2]:
			_add_box_mesh(grp, "PitCatCol_%d_%d" % [int(cx * 10), int(cz * 10)], Vector3(cx, -3.25, cz), Vector3(0.24, 1.50, 0.24), Vector3.ZERO, m_iron)
	_add_guard_rail(grp, "PitCatRail", Vector3(2.4, y_cat, 4.32), Vector3(9.6, y_cat, 4.32), m_iron, m_brass)
	# Reversed-loop amber warning lamps along East descending portals
	for y_lv in [0.0, 4.0, 8.0, 12.0]:
		_add_box_mesh(grp, "ReverseLamp_%d" % int(y_lv), Vector3(SHAFT_X1 + 0.25, y_lv + 2.4, SHAFT_Z0 - 0.18), Vector3(0.24, 0.32, 0.20), Vector3.ZERO, m_amber, false)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
func _add_guard_rail(
	parent: Node3D,
	rname: String,
	p0: Vector3,
	p1: Vector3,
	m_iron: Material,
	m_brass: Material
) -> void:
	var rail_h: float = 1.05
	var length: float = p0.distance_to(p1)
	if length < 0.2:
		return
	var posts: int = maxi(2, int(ceil(length / 1.8)) + 1)
	for i in range(posts):
		var pt := p0.lerp(p1, float(i) / float(posts - 1))
		_add_box_mesh(parent, "%s_P%d" % [rname, i], pt + Vector3(0.0, rail_h * 0.5, 0.0), Vector3(0.07, rail_h, 0.07), Vector3.ZERO, m_iron)
	_add_strut_between(parent, rname + "_Top", p0 + Vector3(0.0, rail_h, 0.0), p1 + Vector3(0.0, rail_h, 0.0), 0.06, 0.07, m_brass)
	_add_strut_between(parent, rname + "_Mid", p0 + Vector3(0.0, rail_h * 0.5, 0.0), p1 + Vector3(0.0, rail_h * 0.5, 0.0), 0.04, 0.04, m_iron)
	_add_strut_between(parent, rname + "_Toe", p0 + Vector3(0.0, 0.08, 0.0), p1 + Vector3(0.0, 0.08, 0.0), 0.14, 0.04, m_iron)

	var dir := (p1 - p0) / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var sb := StaticBody3D.new()
	sb.name = "Col_" + rname
	sb.position = 0.5 * (p0 + p1) + Vector3(0.0, rail_h * 0.5, 0.0)
	sb.basis = Basis.looking_at(dir, up)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.14, rail_h, length)
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)


func _add_box_mesh(
	parent: Node3D,
	bname: String,
	pos: Vector3,
	sz: Vector3,
	rot: Vector3,
	mat: Material,
	cast_shadow: bool = true
) -> MeshInstance3D:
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


## Thin guard prism that follows a flight / ramp slope but keeps VERTICAL end faces (a tilted box would poke
## its upper corner past the foot and snag the capsule on the landing). a / b are points on the walking
## surface along the guard line; the prism spans from just inside the tread up to `height` above it.
func _add_static_slope_guard(
	parent: Node3D,
	cname: String,
	a: Vector3,
	b: Vector3,
	width: float,
	height: float
) -> StaticBody3D:
	var run := Vector3(b.x - a.x, 0.0, b.z - a.z).normalized()
	var lat := Vector3(run.z, 0.0, -run.x) * (width * 0.5)
	var pts := PackedVector3Array()
	for sgn in [-1.0, 1.0]:
		for pt in [a, b]:
			pts.append(pt + lat * sgn + Vector3(0.0, -0.10, 0.0))
			pts.append(pt + lat * sgn + Vector3(0.0, height, 0.0))
	var sb := StaticBody3D.new()
	sb.name = cname
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var shape := ConvexPolygonShape3D.new()
	shape.points = pts
	cs.shape = shape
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
