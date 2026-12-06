@tool
class_name F03CatwalksAndZigzagStairsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F03 · 巨型塔钟重力擒纵齿轮室（S06-10，16×32×16m）复合建筑构件：
## 1) 多层旧松木/钢网环廊栈道（E-1 -4m 摆坑环道、E0 0m 底座廊、E0+1.5m 防坠连续检修钢网+20°返坡、
##    E1 +4m/+12m 定轴栈道、E2 +8m/+16m 表盘背廊、E3 +20m/+24m 鸣钟内环），
##    全部带厚实工字钢边梁、锚入 1.0m 方石塔壁的铸铁三角斜撑托架与 >=1.2m 宽 StaticBody3D 碰撞体。
## 2) 塔壁内角常驻 24.0 deg（23.96 deg）贴墙之字形钢坡梯：从 E-1(-4m) 逐层折返贯通至 +24m 鸣钟层，
##    含逐级松木踏步、切削亮钢踏沿、双熟铁斜梁、转角平台、支柱与黄铜扶手，零软锁。

const F03Materials := preload("res://levels/liminal_64/batch_01/f03/F03Materials.gd")

const TOWER_SIZE: float = 16.0
const WALL_IN: float = 1.0
const WALL_OUT: float = 15.0
const CORNER_LANDING: float = 2.5  # 1.0..3.5 and 12.5..15.0 -> 9.0m clear stair run!
const STAIR_RUN: float = 9.0       # dy=4.0m, run=9.0m -> atan2(4.0, 9.0) = 23.96 deg <= 24 deg
const STAIR_W: float = 1.5
# Flight_03 hugs the east wall everywhere else; at E2 the port bridge (x 13.67..14.87, y 7.5..8.0,
# z 5.15..10.85 - AcousticsAndPorts, Transition_F03_E_E2) crosses the east lane, so the lane is
# moved inboard by 1.35 m to leave the bridge and the E1/E2 east galleries free of the stair.
const S_LANE_RAIL_Z: float = WALL_OUT - STAIR_W - 0.05 - 0.07 - 0.02  # 13.36: hard against the S flights
const FLIGHT3_X: float = 12.85
const FLIGHT3_OUTER_X: float = FLIGHT3_X + STAIR_W * 0.5  # 13.6

@export_enum("A_Canonical", "B_HourlyShiftOpen", "C_StalledClockLock") var variant_mode: int = 0:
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
		to_plan(Vector3(TOWER_SIZE, 0.0, 0.0)),
		to_plan(Vector3(TOWER_SIZE, 0.0, TOWER_SIZE)),
		to_plan(Vector3(0.0, 0.0, TOWER_SIZE)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F03CatwalksAndZigzagStairsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_iron := F03Materials.wrought_iron()
	var m_pine := F03Materials.aged_pine()
	var m_steel := F03Materials.machined_steel()
	var m_brass := F03Materials.polished_brass()
	var m_stone := F03Materials.limestone_ashlar()
	var m_lantern := F03Materials.gas_lantern_lens()
	var m_scale := F03Materials.porcelain_scale()

	# ── 1. Four continuous interior corner steel-frame columns (-4m -> +24m) ──
	_build_tower_frame_columns(root, m_iron, m_stone)

	# ── 2. Multi-level perimeter catwalk rings (zero floating thin slabs) ──
	# Each level notes which wall has an arriving stair cutout so headroom is 100% clear.
	var rings: Array[Dictionary] = [
		{"tag": "Em1_PendulumPit", "y": -4.0, "w": 2.4, "cut": "", "grounded": true},
		{"tag": "E0_FrameBase", "y": 0.0, "w": 2.4, "cut": "W", "grounded": false, "s_rail_z": S_LANE_RAIL_Z},
		{"tag": "E1_GearAxis_Low", "y": 4.0, "w": 2.0, "cut": "S", "grounded": false, "e_in": FLIGHT3_OUTER_X - 0.15, "e_rail_pad": 0.3},
		{"tag": "E2_Escapement_Low", "y": 8.0, "w": 1.8, "cut": "", "grounded": false, "e_in": FLIGHT3_OUTER_X - 0.15},
		{"tag": "E1_GearAxis_High", "y": 12.0, "w": 2.0, "cut": "N", "grounded": false},
		{"tag": "E2_DialBack_High", "y": 16.0, "w": 1.8, "cut": "W", "grounded": false, "s_rail_z": S_LANE_RAIL_Z},
		{"tag": "E3_Belfry_Low", "y": 20.0, "w": 1.6, "cut": "S", "grounded": false},
		{"tag": "E3_Belfry_Top", "y": 24.0, "w": 1.6, "cut": "E", "grounded": false},
	]
	for rg in rings:
		_build_perimeter_catwalk_ring(
			root,
			String(rg["tag"]),
			float(rg["y"]),
			float(rg["w"]),
			String(rg["cut"]),
			bool(rg["grounded"]),
			m_pine, m_iron, m_steel, m_brass,
			float(rg.get("e_in", -1.0)),
			float(rg.get("s_rail_z", -1.0)),
			float(rg.get("e_rail_pad", 0.0))
		)

	# ── 3. E0+1.5m continuous anti-softlock steel catch-mesh deck + 20 deg return ramp ──
	_build_e0_catch_mesh_and_ramp(root, m_iron, m_steel, m_brass)

	# ── 4. Permanent 24 deg wall-hugging zigzag steel stairs (-4m -> +24m) ──
	_build_wall_zigzag_stairs(root, m_pine, m_iron, m_steel, m_brass)

	# ── 5. Variant-specific structural additions ──
	if variant_mode == 1:
		_build_variant_b_hourly_shift_docks(root, m_steel, m_iron, m_brass, m_lantern)
	elif variant_mode == 2:
		_build_variant_c_stalled_axial_bridges(root, m_steel, m_iron, m_brass, m_scale)


# ==============================================================================
# 1. CONTINUOUS CORNER STEEL COLUMNS
# ==============================================================================
func _build_tower_frame_columns(parent: Node3D, m_iron: Material, m_stone: Material) -> void:
	var grp := Node3D.new()
	grp.name = "TowerCornerSteelColumns"
	parent.add_child(grp)

	var col_h: float = 28.0
	var y_mid: float = 10.0  # -4.0 .. +24.0
	var inner_corners: Array[Vector2] = [
		# Set well inside the ring corners: the W walkway (x 2.7..3.5) passes the corner rows and
		# Flight_03 (x 12.1..13.6) climbs past the east pair, neither may be narrowed by a column
		Vector2(4.4, 4.4),
		Vector2(11.6, 4.4),
		Vector2(11.6, 11.6),
		Vector2(4.4, 11.6),
	]
	for i in range(inner_corners.size()):
		var pt: Vector2 = inner_corners[i]
		_add_box_mesh(grp, "InnerFrameCol_%02d" % i, Vector3(pt.x, y_mid, pt.y), Vector3(0.34, col_h, 0.34), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "ColPlinth_%02d" % i, Vector3(pt.x, -3.65, pt.y), Vector3(0.68, 0.70, 0.68), Vector3.ZERO, m_stone)
		_add_static_box(grp, "Col_InnerFrame_%02d" % i, Vector3(pt.x, y_mid, pt.y), Vector3(0.36, col_h, 0.36), Vector3.ZERO)


# ==============================================================================
# 2. PERIMETER CATWALK RINGS (PINE DECK + HEAVY I-BEAMS + WALL CORBELS)
# ==============================================================================
func _build_perimeter_catwalk_ring(
	parent: Node3D,
	tag: String,
	y_top: float,
	ring_w: float,
	cut_wall: String,
	is_grounded: bool,
	m_pine: Material,
	m_iron: Material,
	m_steel: Material,
	m_brass: Material,
	e_in: float = -1.0,
	s_rail_z: float = -1.0,
	e_rail_pad: float = 0.0
) -> void:
	var grp := Node3D.new()
	grp.name = "CatwalkRing_%s" % tag
	parent.add_child(grp)

	var col_w: float = maxf(1.25, ring_w)
	var slab_t: float = 0.50
	var x_in_l: float = WALL_IN + col_w
	# e_in overrides the inner edge of the East span. Flight_03 (E1 -> E2) climbs the east side in
	# x FLIGHT3_X-0.75 .. FLIGHT3_OUTER_X, so on the E1 / E2 rings the East span is only the strip
	# outboard of that lane (it is walkable beside the stair, and clear of the E2 port bridge).
	var x_in_r: float = e_in if e_in > 0.0 else WALL_OUT - col_w
	var e_w: float = WALL_OUT - x_in_r
	var z_in_n: float = WALL_IN + col_w
	var z_in_s: float = WALL_OUT - col_w

	# Four corner landing platforms (2.5 x 2.5m always solid for zigzag stair landings)
	var c0: float = WALL_IN
	var c1: float = WALL_IN + CORNER_LANDING
	var c2: float = WALL_OUT - CORNER_LANDING
	var c3: float = WALL_OUT
	_add_catwalk_slab(grp, "Corner_NW", c0, c1, c0, c1, y_top, slab_t, m_pine, m_iron, m_steel)
	_add_catwalk_slab(grp, "Corner_NE", c2, c3, c0, c1, y_top, slab_t, m_pine, m_iron, m_steel)
	_add_catwalk_slab(grp, "Corner_SW", c0, c1, c2, c3, y_top, slab_t, m_pine, m_iron, m_steel)
	_add_catwalk_slab(grp, "Corner_SE", c2, c3, c2, c3, y_top, slab_t, m_pine, m_iron, m_steel)

	# Four straight mid-wall catwalk spans (leaving clear headroom where the arriving stair rises)
	# North span (x: 3.5..12.5)
	if cut_wall != "N":
		_add_catwalk_slab(grp, "Span_N", c1, c2, WALL_IN, z_in_n, y_top, slab_t, m_pine, m_iron, m_steel)
		_add_guard_rail(grp, "Rail_N", Vector3(c1, y_top, z_in_n - 0.08), Vector3(c2, y_top, z_in_n - 0.08), m_iron, m_brass)
	else:
		# Narrow inner bypass rail along North stair opening
		_add_guard_rail(grp, "StairWellRail_N", Vector3(c1, y_top, WALL_IN + STAIR_W + 0.12), Vector3(c2, y_top, WALL_IN + STAIR_W + 0.12), m_iron, m_brass)

	# South span (x: 3.5..12.5)
	if cut_wall != "S":
		_add_catwalk_slab(grp, "Span_S", c1, c2, z_in_s, WALL_OUT, y_top, slab_t, m_pine, m_iron, m_steel)
		# s_rail_z: where Flight_02 / Flight_06 climb over this span the rail runs hard along the stair's
		# inner edge, so there is no 0.8 m side lane in which a walker could meet the rising stair flank
		var rz: float = s_rail_z if s_rail_z > 0.0 else z_in_s + 0.08
		_add_guard_rail(grp, "Rail_S", Vector3(c1, y_top, rz), Vector3(c2, y_top, rz), m_iron, m_brass)
	else:
		_add_guard_rail(grp, "StairWellRail_S", Vector3(c1, y_top, WALL_OUT - STAIR_W - 0.12), Vector3(c2, y_top, WALL_OUT - STAIR_W - 0.12), m_iron, m_brass)

	# West span (z: 3.5..12.5)
	if cut_wall != "W":
		_add_catwalk_slab(grp, "Span_W", WALL_IN, x_in_l, c1, c2, y_top, slab_t, m_pine, m_iron, m_steel)
		_add_guard_rail(grp, "Rail_W", Vector3(x_in_l - 0.08, y_top, c1), Vector3(x_in_l - 0.08, y_top, c2), m_iron, m_brass)
	else:
		_add_guard_rail(grp, "StairWellRail_W", Vector3(WALL_IN + STAIR_W + 0.12, y_top, c1), Vector3(WALL_IN + STAIR_W + 0.12, y_top, c2), m_iron, m_brass)

	# East span (z: 3.5..12.5)
	if cut_wall != "E":
		_add_catwalk_slab(grp, "Span_E", x_in_r, WALL_OUT, c1, c2, y_top, slab_t, m_pine, m_iron, m_steel)
		# e_rail_pad (E1): the rail stops 0.3 m short of each corner landing so its end faces do not pinch
		# walkers turning in from the landings; it must not stop much earlier, because the rail also keeps
		# walkers off the flank of Flight_03, which a path-follower would otherwise try to climb sideways.
		_add_guard_rail(grp, "Rail_E", Vector3(x_in_r + 0.08, y_top, c1 + e_rail_pad), Vector3(x_in_r + 0.08, y_top, c2 - e_rail_pad), m_iron, m_brass)
	else:
		_add_guard_rail(grp, "StairWellRail_E", Vector3(WALL_OUT - STAIR_W - 0.12, y_top, c1), Vector3(WALL_OUT - STAIR_W - 0.12, y_top, c2), m_iron, m_brass)

	# Heavy under-slung I-beam edge girders + cast-iron triangular wall corbel brackets (zero floating!)
	if not is_grounded:
		var y_under: float = y_top - slab_t
		for coord in [5.5, 8.0, 10.5]:
			if cut_wall != "N":
				_add_wall_corbel(grp, "Corbel_N_%d" % int(coord * 10), Vector3(coord, y_under, WALL_IN), Vector3(0.0, 0.0, 1.0), col_w - 0.15, 1.55, m_iron)
			if cut_wall != "S":
				_add_wall_corbel(grp, "Corbel_S_%d" % int(coord * 10), Vector3(coord, y_under, WALL_OUT), Vector3(0.0, 0.0, -1.0), col_w - 0.15, 1.55, m_iron)
			if cut_wall != "W":
				_add_wall_corbel(grp, "Corbel_W_%d" % int(coord * 10), Vector3(WALL_IN, y_under, coord), Vector3(1.0, 0.0, 0.0), col_w - 0.15, 1.55, m_iron)
			if cut_wall != "E":
				_add_wall_corbel(grp, "Corbel_E_%d" % int(coord * 10), Vector3(WALL_OUT, y_under, coord), Vector3(-1.0, 0.0, 0.0), e_w - 0.15, 1.55, m_iron)

		# Corner diagonal corbel struts anchoring all 4 corner landings into outer ashlar walls
		_add_wall_corbel(grp, "Corbel_CNW", Vector3(WALL_IN + 1.2, y_under, WALL_IN), Vector3(0.0, 0.0, 1.0), 2.2, 1.65, m_iron)
		_add_wall_corbel(grp, "Corbel_CNE", Vector3(WALL_OUT - 1.2, y_under, WALL_IN), Vector3(0.0, 0.0, 1.0), 2.2, 1.65, m_iron)
		_add_wall_corbel(grp, "Corbel_CSW", Vector3(WALL_IN + 1.2, y_under, WALL_OUT), Vector3(0.0, 0.0, -1.0), 2.2, 1.65, m_iron)
		_add_wall_corbel(grp, "Corbel_CSE", Vector3(WALL_OUT - 1.2, y_under, WALL_OUT), Vector3(0.0, 0.0, -1.0), 2.2, 1.65, m_iron)


func _add_catwalk_slab(
	parent: Node3D,
	sname: String,
	x0: float,
	x1: float,
	z0: float,
	z1: float,
	y_top: float,
	thick: float,
	m_deck: Material,
	m_iron: Material,
	m_steel: Material
) -> void:
	var w: float = x1 - x0
	var d: float = z1 - z0
	if w < 0.1 or d < 0.1:
		return
	var cx: float = 0.5 * (x0 + x1)
	var cz: float = 0.5 * (z0 + z1)
	var deck_h: float = 0.14
	var beam_h: float = maxf(0.34, thick - deck_h)

	# Aged pine deck + wrought-iron under-frame + machined-steel edge trim
	_add_box_mesh(parent, sname + "_Deck", Vector3(cx, y_top - deck_h * 0.5, cz), Vector3(w, deck_h, d), Vector3.ZERO, m_deck)
	_add_box_mesh(parent, sname + "_IBeamBox", Vector3(cx, y_top - deck_h - beam_h * 0.5, cz), Vector3(w - 0.08, beam_h, d - 0.08), Vector3.ZERO, m_iron)
	_add_box_mesh(parent, sname + "_SteelRim", Vector3(cx, y_top - 0.03, cz), Vector3(w + 0.04, 0.06, d + 0.04), Vector3.ZERO, m_steel, false)
	# Real StaticBody3D collision (>= 1.2m width guaranteed by caller)
	_add_static_box(parent, "Col_" + sname, Vector3(cx, y_top - thick * 0.5, cz), Vector3(w, thick, d), Vector3.ZERO)


# ==============================================================================
# 3. E0+1.5m ANTI-SOFTLOCK CONTINUOUS STEEL CATCH-MESH & 20 DEG RETURN RAMP
# ==============================================================================
func _build_e0_catch_mesh_and_ramp(
	parent: Node3D,
	m_iron: Material,
	m_steel: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "CatchMesh_E0_Plus1p5m"
	parent.add_child(grp)

	# Continuous horizontal steel inspection mesh below gear shafts at y = +1.5m
	# Framing inner 6.4x6.4m pendulum opening (x: 4.8..11.2, z: 4.8..11.2)
	var y_net: float = 1.5
	var t_net: float = 0.34
	# West edge starts at x=3.7 (not 3.4): the E0 W walkway (x 2.7..4.0) runs beneath it, and the mesh
	# edge would otherwise leave only 0.7 m of headroom-free width between it and the stair-well rail
	_add_catwalk_slab(grp, "CatchMesh_N", 3.7, 12.6, 3.4, 4.8, y_net, t_net, m_steel, m_iron, m_steel)
	_add_catwalk_slab(grp, "CatchMesh_S", 3.7, 12.6, 11.2, 12.6, y_net, t_net, m_steel, m_iron, m_steel)
	_add_catwalk_slab(grp, "CatchMesh_W", 3.7, 4.8, 4.8, 11.2, y_net, t_net, m_steel, m_iron, m_steel)
	_add_catwalk_slab(grp, "CatchMesh_E", 11.2, 12.6, 4.8, 11.2, y_net, t_net, m_steel, m_iron, m_steel)

	# Grounded steel columns supporting catch-mesh down to E0 (0.0m) & pit floor (-4.0m)
	for cx in [3.6, 12.4]:
		for cz in [3.6, 8.0, 12.4]:
			_add_box_mesh(grp, "CatchCol_%d_%d" % [int(cx * 10), int(cz * 10)], Vector3(cx, y_net - 2.9, cz), Vector3(0.20, 5.5, 0.20), Vector3.ZERO, m_iron)

	# 20 deg short return ramp from E0+1.5m (z=12.6) down to E0 South ring (z=12.6, x: 5.5 -> 9.65)
	# dy = 1.5m, run = 4.15m -> atan2(1.5, 4.15) = 19.87 deg <= 20 deg!
	# Lane centre z=12.85 / 1.2 m wide (z 12.25..13.45): flight 2 (S wall, z 13.45..14.95) climbs the
	# opposite way over the same x range, so the ramp must stay clear of its lane.
	var ramp_z: float = 12.85
	var ramp_w: float = 1.2
	var p_top := Vector3(5.5, y_net, ramp_z)
	var p_bot := Vector3(9.65, 0.0, ramp_z)
	var rdir := (p_bot - p_top).normalized()
	var rlen: float = p_top.distance_to(p_bot)
	var mi := MeshInstance3D.new()
	mi.name = "CatchReturnRamp_20deg"
	var bm := BoxMesh.new()
	bm.size = Vector3(ramp_w, 0.24, rlen)
	mi.mesh = bm
	mi.material_override = m_steel
	mi.position = 0.5 * (p_top + p_bot) + Vector3(0.0, -0.12, 0.0)
	mi.basis = Basis.looking_at(rdir, Vector3.UP)
	grp.add_child(mi)
	_add_static_ramp_between(grp, "Col_CatchReturnRamp", p_top + Vector3(0.0, -0.12, 0.0), p_bot + Vector3(0.0, -0.12, 0.0), ramp_w, 0.24)
	_add_strut_between(grp, "CatchRampRail_N", p_top + Vector3(0.0, 0.95, 0.56), p_bot + Vector3(0.0, 0.95, 0.56), 0.05, 0.06, m_brass)


# ==============================================================================
# 4. PERMANENT 24 DEG WALL-HUGGING ZIGZAG STEEL STAIRS (-4m -> +24m)
# ==============================================================================
func _build_wall_zigzag_stairs(
	parent: Node3D,
	m_pine: Material,
	m_iron: Material,
	m_steel: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "WallZigzagSteelStairs_24deg"
	parent.add_child(grp)

	# 7 continuous 4.0m-rise flights cycling W -> S -> E -> N -> W -> S -> E
	# Every flight: run = 9.0m, dy = 4.0m -> atan2(4.0, 9.0) = 23.96 deg <= 24.0 deg!
	var c1: float = WALL_IN + CORNER_LANDING    # 3.5
	var c2: float = WALL_OUT - CORNER_LANDING   # 12.5
	var off_w: float = WALL_IN + STAIR_W * 0.5 + 0.05   # 1.80
	var off_e: float = WALL_OUT - STAIR_W * 0.5 - 0.05  # 14.20

	var flights: Array[Dictionary] = [
		{"name": "Flight_01_W_Em1_E0", "p0": Vector3(off_w, -4.0, c1), "p1": Vector3(off_w, 0.0, c2), "wall": "W"},
		{"name": "Flight_02_S_E0_E1",  "p0": Vector3(c1, 0.0, off_e),  "p1": Vector3(c2, 4.0, off_e), "wall": "S"},
		{"name": "Flight_03_E_E1_E2",  "p0": Vector3(FLIGHT3_X, 4.0, c2),  "p1": Vector3(FLIGHT3_X, 8.0, c1), "wall": "E", "wall_gap": off_e - FLIGHT3_X},
		{"name": "Flight_04_N_E2_E1h", "p0": Vector3(c2, 8.0, off_w),  "p1": Vector3(c1, 12.0, off_w), "wall": "N"},
		{"name": "Flight_05_W_E1h_E2h","p0": Vector3(off_w, 12.0, c1), "p1": Vector3(off_w, 16.0, c2), "wall": "W"},
		{"name": "Flight_06_S_E2h_E3l","p0": Vector3(c1, 16.0, off_e), "p1": Vector3(c2, 20.0, off_e), "wall": "S"},
		{"name": "Flight_07_E_E3l_E3t","p0": Vector3(off_e, 20.0, c2), "p1": Vector3(off_e, 24.0, c1), "wall": "E"},
	]
	for fl in flights:
		_build_zigzag_flight(grp, String(fl["name"]), fl["p0"] as Vector3, fl["p1"] as Vector3, String(fl["wall"]), m_pine, m_iron, m_steel, m_brass, float(fl.get("wall_gap", 0.0)))


func _build_zigzag_flight(
	parent: Node3D,
	fname: String,
	p0: Vector3,
	p1: Vector3,
	wall_side: String,
	m_pine: Material,
	m_iron: Material,
	m_steel: Material,
	m_brass: Material,
	wall_gap: float = 0.0
) -> void:
	var fnode := Node3D.new()
	fnode.name = fname
	parent.add_child(fnode)

	var horiz_vec := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
	var horiz_dir := horiz_vec.normalized()
	var inward_normal: Vector3
	match wall_side:
		"W": inward_normal = Vector3(1.0, 0.0, 0.0)
		"E": inward_normal = Vector3(-1.0, 0.0, 0.0)
		"N": inward_normal = Vector3(0.0, 0.0, 1.0)
		_:   inward_normal = Vector3(0.0, 0.0, -1.0)

	# 1) 20 real aged-pine treads + machined-steel nosing lips
	var steps: int = 20
	var step_run: float = horiz_vec.length() / float(steps)
	var tread_rot_y: float = atan2(horiz_dir.x, horiz_dir.z)
	for i in range(steps):
		var frac: float = (float(i) + 0.5) / float(steps)
		var y_t: float = lerpf(p0.y, p1.y, float(i + 1) / float(steps))
		var pos_t := Vector3(lerpf(p0.x, p1.x, frac), y_t - 0.04, lerpf(p0.z, p1.z, frac))
		_add_box_mesh(fnode, "Tread_%02d" % i, pos_t, Vector3(STAIR_W - 0.10, 0.08, step_run + 0.04), Vector3(0.0, tread_rot_y, 0.0), m_pine)
		var pos_nose := pos_t - horiz_dir * (step_run * 0.44) + Vector3(0.0, 0.025, 0.0)
		_add_box_mesh(fnode, "Nose_%02d" % i, pos_nose, Vector3(STAIR_W - 0.14, 0.03, 0.06), Vector3(0.0, tread_rot_y, 0.0), m_steel)

	# 2) Twin wrought-iron inclined stringers + inner brass handrail & balusters
	for s_sign: float in [-1.0, 1.0]:
		var side_off: Vector3 = inward_normal * (s_sign * STAIR_W * 0.48)
		var tag := "In" if s_sign > 0 else "Wall"
		_add_strut_between(fnode, "Stringer_%s" % tag, p0 + side_off + Vector3(0.0, -0.14, 0.0), p1 + side_off + Vector3(0.0, -0.14, 0.0), 0.30, 0.10, m_iron)

	var rail_off := inward_normal * (STAIR_W * 0.48)
	_add_strut_between(fnode, "BrassHandrail", p0 + rail_off + Vector3(0.0, 1.05, 0.0), p1 + rail_off + Vector3(0.0, 1.05, 0.0), 0.06, 0.07, m_brass)
	_add_strut_between(fnode, "MidRailBar", p0 + rail_off + Vector3(0.0, 0.55, 0.0), p1 + rail_off + Vector3(0.0, 0.55, 0.0), 0.04, 0.04, m_iron)
	for k in range(5):
		var f: float = float(k) / 4.0
		var bp := p0.lerp(p1, f) + rail_off + Vector3(0.0, 0.52, 0.0)
		_add_box_mesh(fnode, "Post_%d" % k, bp, Vector3(0.07, 1.05, 0.07), Vector3.ZERO, m_iron)

	# 3) Mid-flight grounded support column + wall-anchored diagonal bracket (zero floating!)
	var pm := 0.5 * (p0 + p1)
	var col_h: float = maxf(0.5, pm.y - p0.y - 0.16)
	var p_col := Vector3(pm.x, p0.y + col_h * 0.5, pm.z) + rail_off
	_add_box_mesh(fnode, "MidSupportCol", p_col, Vector3(0.18, col_h, 0.18), Vector3.ZERO, m_iron)
	var p_wall_anchor := pm - inward_normal * (STAIR_W * 0.5 + 0.05 + wall_gap) + Vector3(0.0, -1.2, 0.0)
	var p_beam_inner := pm + rail_off + Vector3(0.0, -0.20, 0.0)
	_add_strut_between(fnode, "MidWallBracket", p_wall_anchor, p_beam_inner, 0.14, 0.16, m_iron)

	# 4) Smooth 23.96 deg StaticBody3D ramp collider
	_add_static_ramp_between(fnode, "Col_ZigzagRamp", p0 + Vector3(0.0, -0.14, 0.0), p1 + Vector3(0.0, -0.14, 0.0), STAIR_W, 0.26)


# ==============================================================================
# 5. VARIANT B & C STRUCTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_hourly_shift_docks(
	parent: Node3D,
	m_steel: Material,
	m_iron: Material,
	m_brass: Material,
	m_lantern: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_HourlyShiftDockBalconies"
	parent.add_child(grp)

	# High-altitude machined-steel rack docking spurs at +12m and +16m with heavy diagonal wall braces
	for y_lv in [12.0, 16.0]:
		_add_catwalk_slab(grp, "ShiftDock_S_%d" % int(y_lv), 6.2, 9.8, 11.4, 13.2, y_lv, 0.48, m_steel, m_iron, m_steel)
		_add_wall_corbel(grp, "ShiftDockBraceL_%d" % int(y_lv), Vector3(6.8, y_lv - 0.48, 13.2), Vector3(0.0, 0.0, -1.0), 1.6, 1.4, m_iron)
		_add_wall_corbel(grp, "ShiftDockBraceR_%d" % int(y_lv), Vector3(9.2, y_lv - 0.48, 13.2), Vector3(0.0, 0.0, -1.0), 1.6, 1.4, m_iron)
		# Gas lantern beacon marking hourly bridge alignment
		_add_box_mesh(grp, "DockLantern_%d" % int(y_lv), Vector3(8.0, y_lv + 1.4, 11.5), Vector3(0.28, 0.42, 0.28), Vector3.ZERO, m_lantern, false)
		_add_box_mesh(grp, "DockLanternCap_%d" % int(y_lv), Vector3(8.0, y_lv + 1.66, 11.5), Vector3(0.36, 0.10, 0.36), Vector3.ZERO, m_brass)


func _build_variant_c_stalled_axial_bridges(
	parent: Node3D,
	m_steel: Material,
	m_iron: Material,
	m_brass: Material,
	m_scale: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_StalledAxialTrussBridges"
	parent.add_child(grp)

	# Self-locked G0 central axial steel-truss bridges at E1 (+4.0m) & E1h (+12.0m)
	for y_lv in [4.0, 12.0]:
		var span_z0: float = 3.0
		var span_z1: float = 13.0
		var span_l: float = span_z1 - span_z0
		var z_mid: float = 8.0
		var bw: float = 1.6
		_add_box_mesh(grp, "AxialDeck_%d" % int(y_lv), Vector3(8.0, y_lv - 0.08, z_mid), Vector3(bw, 0.16, span_l), Vector3.ZERO, m_steel)
		_add_box_mesh(grp, "AxialUnderBox_%d" % int(y_lv), Vector3(8.0, y_lv - 0.30, z_mid), Vector3(bw - 0.16, 0.28, span_l), Vector3.ZERO, m_iron)
		_add_static_box(grp, "Col_AxialBridge_%d" % int(y_lv), Vector3(8.0, y_lv - 0.22, z_mid), Vector3(bw, 0.44, span_l), Vector3.ZERO)
		for sx in [-0.74, 0.74]:
			var tag := "E" if sx > 0 else "W"
			_add_guard_rail(grp, "AxialRail_%d_%s" % [int(y_lv), tag], Vector3(8.0 + sx, y_lv, span_z0), Vector3(8.0 + sx, y_lv, span_z1), m_iron, m_brass)
			_add_strut_between(grp, "AxialKneeN_%d_%s" % [int(y_lv), tag], Vector3(8.0 + sx, y_lv - 1.5, span_z0), Vector3(8.0 + sx, y_lv - 0.35, span_z0 + 2.0), 0.16, 0.16, m_iron)
			_add_strut_between(grp, "AxialKneeS_%d_%s" % [int(y_lv), tag], Vector3(8.0 + sx, y_lv - 1.5, span_z1), Vector3(8.0 + sx, y_lv - 0.35, span_z1 - 2.0), 0.16, 0.16, m_iron)
		# Porcelain E0 lock plaque at bridge head
		_add_box_mesh(grp, "LockScalePlaque_%d" % int(y_lv), Vector3(8.0, y_lv + 1.25, span_z0 + 0.10), Vector3(0.75, 0.32, 0.06), Vector3.ZERO, m_scale)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
func _add_wall_corbel(
	parent: Node3D,
	cname: String,
	wall_origin: Vector3,
	inward_dir: Vector3,
	reach: float,
	drop_h: float,
	m_iron: Material
) -> void:
	var dir := inward_dir.normalized()
	var p_top := wall_origin + dir * 0.10
	var p_bot := wall_origin + dir * 0.10 + Vector3(0.0, -drop_h, 0.0)
	var p_tip := wall_origin + dir * reach + Vector3(0.0, -0.14, 0.0)
	_add_strut_between(parent, cname + "_Plate", p_top, p_bot, 0.20, 0.28, m_iron)
	_add_strut_between(parent, cname + "_Diag", p_bot + Vector3(0.0, 0.15, 0.0), p_tip, 0.18, 0.20, m_iron)
	_add_strut_between(parent, cname + "_Web", p_top.lerp(p_bot, 0.45), p_top.lerp(p_tip, 0.55), 0.12, 0.14, m_iron)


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
	var posts: int = maxi(2, int(ceil(length / 2.0)) + 1)
	for i in range(posts):
		var pt := p0.lerp(p1, float(i) / float(posts - 1))
		_add_box_mesh(parent, "%s_P%d" % [rname, i], pt + Vector3(0.0, rail_h * 0.5, 0.0), Vector3(0.08, rail_h, 0.08), Vector3.ZERO, m_iron)
	_add_strut_between(parent, rname + "_Top", p0 + Vector3(0.0, rail_h, 0.0), p1 + Vector3(0.0, rail_h, 0.0), 0.06, 0.07, m_brass)
	_add_strut_between(parent, rname + "_Mid", p0 + Vector3(0.0, rail_h * 0.52, 0.0), p1 + Vector3(0.0, rail_h * 0.52, 0.0), 0.04, 0.04, m_iron)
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
