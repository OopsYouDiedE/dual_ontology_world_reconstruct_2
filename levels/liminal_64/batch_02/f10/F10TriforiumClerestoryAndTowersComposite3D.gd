@tool
class_name F10TriforiumClerestoryAndTowersComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F10 · 哥特中殿三叶拱暗廊与高窗检修道（S04-01，36×24×20m）SA-05 复合建筑构件：
## 1) E1(+4m) 南北侧廊上方宽阔楼廊（Tribune, z:1.0..5.5 & 14.5..19.0）+ 4m 开间跨柱石拱。
## 2) E2(+8m) 三叶拱墙内窄暗廊（0.6m 厚底板、外侧 0.5m 矮石栏+连续碰撞防跌落、低券净空 >=2.2m，
##    每两跨缺半跨留 1.1m 缺口 + 22mm 磨白石倒角压顶无黄漆路标）。
## 3) E3(+12m) 高窗壁厚检修道（视觉 0.55m / 碰撞宽 1.15m + 0.2m 矮护缘 Clip）+ 横跨中殿橡木拉梁（2.5m 跳距）
##    + 柱头常驻 1.2m 石托座二级缓冲。
## 4) 东西端四角塔常驻石砌折返坡道（24.9 deg / 20.0 deg <= 28 deg 平滑 Clip），贯通 E-1 -> E3 零软锁。
## 所有可走 StaticBody3D 均加入 "walkable" 组，全用 F10Materials 材质，零占位。

const F10Materials := preload("res://levels/liminal_64/batch_02/f10/F10Materials.gd")

const NAVE_X0: float = 2.0
const NAVE_X1: float = 34.0
const BAY_COUNT: int = 8
const BAY_LEN: float = 4.0

@export_enum("A_Canonical", "B_OrganPressureBayAdvance", "C_HourlyTraceryRift") var variant_mode: int = 0:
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
		to_plan(Vector3(36.0, 0.0, 0.0)),
		to_plan(Vector3(36.0, 0.0, 20.0)),
		to_plan(Vector3(0.0, 0.0, 20.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F10TriforiumClerestoryAndTowersRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_flagstone := F10Materials.dark_flagstone()
	var m_limestone := F10Materials.warm_gray_limestone()
	var m_coping := F10Materials.honed_white_coping()
	var m_iron := F10Materials.forged_iron_rod()
	var m_oak := F10Materials.aged_oak_tiebeam()
	var m_brass := F10Materials.brass_bell_winch()
	var m_copper := F10Materials.red_copper_weight()
	var m_pewter := F10Materials.pewter_organ_pipe()
	var m_lantern := F10Materials.lantern_amber_glow()
	var m_glass := F10Materials.stained_glass_moon()
	var m_water := F10Materials.water_channel()

	# ── 1. E1 (+4.0m) North & South wide Tribune galleries + transverse stone bay arches ──
	_build_e1_tribune_galleries(root, m_flagstone, m_limestone, m_coping)

	# ── 2. E2 (+8.0m) Triforium wall-passage dark gallery (0.6m slab, trefoil arcade, 1.1m coping gaps) ──
	_build_e2_triforium_galleries(root, m_flagstone, m_limestone, m_coping, m_lantern)

	# ── 3. E3 (+12.0m) Clerestory walkways (0.55m vis / 1.15m col + 0.2m curb) + oak tie-beams + 1.2m capital corbels ──
	_build_e3_clerestory_and_tiebeams(root, m_limestone, m_coping, m_oak, m_iron)

	# ── 4. Four permanent corner masonry ramp towers (E-1 -> E0 -> E1, <= 25 deg Clip) ──
	_build_four_corner_towers(root, m_flagstone, m_limestone, m_coping, m_iron)

	# ── 4b. In-gallery masonry flights: E1 -> E2 (beside the triforium floor) and E2 -> E3 (clerestory landing) ──
	_build_gallery_flights(root, m_flagstone, m_limestone, m_coping, m_iron)

	# ── 5. Variant B & C structural additions ──
	if variant_mode == 1:
		_build_variant_b_organ_and_water(root, m_pewter, m_copper, m_water, m_limestone)
	elif variant_mode == 2:
		_build_variant_c_tracery_rift(root, m_glass, m_brass, m_oak, m_iron)


# ==============================================================================
# 1. E1 (+4.0m) NORTH & SOUTH WIDE TRIBUNE GALLERIES + CROSS-BAY STONE ARCHES
# ==============================================================================
func _build_e1_tribune_galleries(
	parent: Node3D,
	m_flagstone: Material,
	m_limestone: Material,
	m_coping: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E1_TribuneGalleries_P4m"
	parent.add_child(grp)

	var y_e1: float = 4.0
	var span_x: float = NAVE_X1 - NAVE_X0  # 32.0m
	var x_mid: float = 18.0
	var slab_t: float = 0.60

	# North Tribune (z: 1.0..5.5) & South Tribune (z: 14.5..19.0)
	for is_north in [true, false]:
		var tag := "N" if is_north else "S"
		var z0: float = 1.0 if is_north else 14.5
		var z1: float = 5.5 if is_north else 19.0
		var z_mid: float = 0.5 * (z0 + z1)
		var w_z: float = z1 - z0  # 4.5m
		var z_nave_edge: float = z1 if is_north else z0
		var dir_in: float = -1.0 if is_north else 1.0

		# Dark flagstone deck + thick limestone vault soffit + walkable collider
		_add_box_mesh(grp, "TribuneDeck_%s" % tag, Vector3(x_mid, y_e1 - 0.10, z_mid), Vector3(span_x, 0.20, w_z), Vector3.ZERO, m_flagstone)
		_add_box_mesh(grp, "TribuneVault_%s" % tag, Vector3(x_mid, y_e1 - 0.40, z_mid), Vector3(span_x, 0.40, w_z - 0.10), Vector3.ZERO, m_limestone)
		_add_box_mesh(grp, "TribuneCoping_%s" % tag, Vector3(x_mid, y_e1 + 0.015, z_nave_edge + dir_in * 0.14), Vector3(span_x, 0.05, 0.28), Vector3.ZERO, m_coping, false)
		_add_walkable_box(grp, "Col_Tribune_%s" % tag, Vector3(x_mid, y_e1 - slab_t * 0.5, z_mid), Vector3(span_x, slab_t, w_z), Vector3.ZERO)

		# Transverse stone arch ribs & grounded piers every 4.0m bay (x = 2, 6, ..., 34)
		for b in range(BAY_COUNT + 1):
			var xb: float = NAVE_X0 + float(b) * BAY_LEN
			# Grounded bay pier from E0 (0.0m) up to E1 (+4.0m) under vault
			_add_box_mesh(grp, "BayPier_%s_%02d" % [tag, b], Vector3(xb, 2.0, z_nave_edge + dir_in * 0.45), Vector3(0.75, 4.0, 0.85), Vector3.ZERO, m_limestone)
			# Transverse stone arch rib across the 4.5m Tribune aisle (headroom = 3.0m)
			_add_box_mesh(grp, "BayArchRib_%s_%02d" % [tag, b], Vector3(xb, y_e1 + 3.15, z_mid), Vector3(0.55, 0.65, w_z), Vector3.ZERO, m_limestone)
			# Pointed-arch haunch braces at bay piers
			_add_strut_between(grp, "ArchHaunchOut_%s_%02d" % [tag, b], Vector3(xb, y_e1 + 1.8, z0 if is_north else z1), Vector3(xb, y_e1 + 3.2, z_mid), 0.36, 0.45, m_limestone)
			_add_strut_between(grp, "ArchHaunchIn_%s_%02d" % [tag, b], Vector3(xb, y_e1 + 1.8, z_nave_edge), Vector3(xb, y_e1 + 3.2, z_mid), 0.36, 0.45, m_limestone)


# ==============================================================================
# 2. E2 (+8.0m) TRIFORIUM DARK PASSAGE (0.6m SLAB, TREFOIL COLONNETTES, 1.1m GAPS)
# ==============================================================================
func _build_e2_triforium_galleries(
	parent: Node3D,
	m_flagstone: Material,
	m_limestone: Material,
	m_coping: Material,
	m_lantern: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E2_TriforiumDarkPassages_P8m"
	parent.add_child(grp)

	var y_e2: float = 8.0
	var slab_t: float = 0.60
	var span_x: float = NAVE_X1 - NAVE_X0
	var x_mid: float = 18.0

	for is_north in [true, false]:
		var tag := "N" if is_north else "S"
		var z_back: float = 3.4 if is_north else 16.6
		var z_front: float = 5.4 if is_north else 14.6
		var z_mid: float = 0.5 * (z_back + z_front)
		var dir_out: float = -1.0 if is_north else 1.0

		# 0.60m thick Triforium passage floor + blind exterior stone wall (WWR=0% dark zone)
		_add_box_mesh(grp, "TriforiumFloor_%s" % tag, Vector3(x_mid, y_e2 - 0.12, z_mid), Vector3(span_x, 0.24, 2.0), Vector3.ZERO, m_flagstone)
		_add_box_mesh(grp, "TriforiumSub_%s" % tag, Vector3(x_mid, y_e2 - 0.42, z_mid), Vector3(span_x, 0.36, 1.92), Vector3.ZERO, m_limestone)
		_add_walkable_box(grp, "Col_Triforium_%s" % tag, Vector3(x_mid, y_e2 - slab_t * 0.5, z_mid), Vector3(span_x, slab_t, 2.0), Vector3.ZERO)
		# Blind back wall sealing dark passage from exterior light
		_add_box_mesh(grp, "TriforiumBlindWall_%s" % tag, Vector3(x_mid, y_e2 + 1.70, z_back + dir_out * 0.30), Vector3(span_x, 3.40, 0.60), Vector3.ZERO, m_limestone)

		# Per-bay trefoil colonnade (>= 2.25m clear headroom) + 0.50m low stone parapet with 1.1m gaps every 2 bays
		for b in range(BAY_COUNT):
			var bx0: float = NAVE_X0 + float(b) * BAY_LEN
			var bx_mid: float = bx0 + BAY_LEN * 0.5
			var z_col: float = z_front + dir_out * 0.18

			# 3 slender trefoil colonnettes + trefoil pointed arch lintel (clear headroom = 2.35m >= 2.15m!)
			for sub in [0.9, 2.0, 3.1]:
				_add_box_mesh(grp, "TrefoilCol_%s_%d_%d" % [tag, b, int(sub * 10)], Vector3(bx0 + sub, y_e2 + 1.45, z_col), Vector3(0.22, 2.0, 0.22), Vector3.ZERO, m_limestone)
			_add_box_mesh(grp, "TrefoilLintel_%s_%d" % [tag, b], Vector3(bx_mid, y_e2 + 2.75, z_col), Vector3(BAY_LEN - 0.2, 0.65, 0.38), Vector3.ZERO, m_limestone)

			# Every 2nd bay: omit 1.1m of the 0.50m low stone parapet + lay 22mm honed white coping (no-yellow-paint wayfinding)
			if b % 2 == 1:
				_add_box_mesh(grp, "ParapetLeft_%s_%d" % [tag, b], Vector3(bx0 + 0.72, y_e2 + 0.25, z_col), Vector3(1.45, 0.50, 0.34), Vector3.ZERO, m_limestone)
				_add_box_mesh(grp, "ParapetRight_%s_%d" % [tag, b], Vector3(bx0 + 3.28, y_e2 + 0.25, z_col), Vector3(1.45, 0.50, 0.34), Vector3.ZERO, m_limestone)
				# Bright 22mm honed white coping framing the 1.1m gap
				_add_box_mesh(grp, "GapCoping_%s_%d" % [tag, b], Vector3(bx_mid, y_e2 + 0.02, z_col), Vector3(1.14, 0.05, 0.42), Vector3.ZERO, m_coping, false)
				_add_static_box(grp, "Col_ParaL_%s_%d" % [tag, b], Vector3(bx0 + 0.72, y_e2 + 0.50, z_col), Vector3(1.45, 1.00, 0.36), Vector3.ZERO)
				_add_static_box(grp, "Col_ParaR_%s_%d" % [tag, b], Vector3(bx0 + 3.28, y_e2 + 0.50, z_col), Vector3(1.45, 1.00, 0.36), Vector3.ZERO)
			else:
				_add_box_mesh(grp, "ParapetFull_%s_%d" % [tag, b], Vector3(bx_mid, y_e2 + 0.25, z_col), Vector3(BAY_LEN, 0.50, 0.34), Vector3.ZERO, m_limestone)
				# Continuous anti-fall collision plane on solid bays
				_add_static_box(grp, "Col_ParaFull_%s_%d" % [tag, b], Vector3(bx_mid, y_e2 + 0.55, z_col), Vector3(BAY_LEN, 1.10, 0.36), Vector3.ZERO)

			# Warm 2250K gas sconce lantern inside dark passage every 2 bays
			if b % 2 == 0:
				_add_box_mesh(grp, "DarkPassageLantern_%s_%d" % [tag, b], Vector3(bx_mid, y_e2 + 2.1, z_back - dir_out * 0.20), Vector3(0.24, 0.34, 0.22), Vector3.ZERO, m_lantern, false)


# ==============================================================================
# 3. E3 (+12.0m) CLERESTORY WALKWAYS + OAK TIE-BEAMS + 1.2m CAPITAL CORBELS
# ==============================================================================
func _build_e3_clerestory_and_tiebeams(
	parent: Node3D,
	m_limestone: Material,
	m_coping: Material,
	m_oak: Material,
	m_iron: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E3_ClerestoryWalkwaysAndOakTieBeams"
	parent.add_child(grp)

	var y_e3: float = 12.0
	var span_x: float = NAVE_X1 - NAVE_X0
	var x_mid: float = 18.0
	var vis_w: float = 0.55
	var col_w: float = 1.15  # Widened walkable collision + 0.2m low curb Clip!

	for is_north in [true, false]:
		var tag := "N" if is_north else "S"
		var z_walk: float = 5.15 if is_north else 14.85
		var dir_nave: float = 1.0 if is_north else -1.0

		# Visual 0.55m clerestory wall-thickness walkway + 1.15m wide BoxShape3D walkable collider
		_add_box_mesh(grp, "ClerestoryDeck_%s" % tag, Vector3(x_mid, y_e3 - 0.18, z_walk), Vector3(span_x, 0.36, vis_w), Vector3.ZERO, m_limestone)
		_add_box_mesh(grp, "ClerestoryCurb_%s" % tag, Vector3(x_mid, y_e3 + 0.10, z_walk + dir_nave * 0.22), Vector3(span_x, 0.20, 0.14), Vector3.ZERO, m_coping, false)
		_add_walkable_box(grp, "Col_ClerestoryWalk_%s" % tag, Vector3(x_mid, y_e3 - 0.18, z_walk), Vector3(span_x, 0.38, col_w), Vector3.ZERO)
		# 0.20m low curb Clip preventing accidental slide-off
		_add_static_box(grp, "Col_ClerestoryCurbClip_%s" % tag, Vector3(x_mid, y_e3 + 0.10, z_walk + dir_nave * 0.52), Vector3(span_x, 0.20, 0.12), Vector3.ZERO)

		# Every 4.0m bay: limestone corbel bracket + permanent 1.2m column-capital secondary catch ledge at y=+10.2m
		for b in range(BAY_COUNT + 1):
			var xb: float = NAVE_X0 + float(b) * BAY_LEN
			_add_strut_between(grp, "ClerestoryCorbel_%s_%02d" % [tag, b], Vector3(xb, y_e3 - 1.35, z_walk - dir_nave * 0.35), Vector3(xb, y_e3 - 0.32, z_walk + dir_nave * 0.25), 0.24, 0.28, m_limestone)
			# 1.2m secondary anti-fall stone capital ledge at y = +10.2m
			var z_cap: float = z_walk + dir_nave * 0.65
			_add_box_mesh(grp, "CapitalCatch_%s_%02d" % [tag, b], Vector3(xb, 10.0, z_cap), Vector3(1.2, 0.40, 1.2), Vector3.ZERO, m_coping)
			_add_walkable_box(grp, "Col_CapitalCatch_%s_%02d" % [tag, b], Vector3(xb, 10.0, z_cap), Vector3(1.2, 0.40, 1.2), Vector3.ZERO)

	# Cross-nave aged oak tie-beams at x = 10, 18, 26 (z: 7.65..12.35 -> exact 2.5m jump span from both clerestory walkways!)
	for xb in [10.0, 18.0, 26.0]:
		var beam_len: float = 4.70
		_add_box_mesh(grp, "OakTieBeam_%d" % int(xb), Vector3(xb, y_e3 - 0.18, 10.0), Vector3(0.55, 0.38, beam_len), Vector3.ZERO, m_oak)
		_add_box_mesh(grp, "OakTieCopingN_%d" % int(xb), Vector3(xb, y_e3 + 0.02, 7.75), Vector3(0.58, 0.05, 0.22), Vector3.ZERO, m_coping, false)
		_add_box_mesh(grp, "OakTieCopingS_%d" % int(xb), Vector3(xb, y_e3 + 0.02, 12.25), Vector3(0.58, 0.05, 0.22), Vector3.ZERO, m_coping, false)
		_add_walkable_box(grp, "Col_OakTieBeam_%d" % int(xb), Vector3(xb, y_e3 - 0.18, 10.0), Vector3(1.15, 0.40, beam_len), Vector3.ZERO)
		# Vertical forged-iron king-post suspension rod up to +20.0m vault rib
		_add_box_mesh(grp, "TieKingRod_%d" % int(xb), Vector3(xb, 16.0, 10.0), Vector3(0.10, 8.0, 0.10), Vector3.ZERO, m_iron)


# ==============================================================================
# 4. FOUR PERMANENT CORNER MASONRY RAMP TOWERS (E-1 -> E0 -> E1, <= 25 DEG)
# ==============================================================================
func _build_four_corner_towers(
	parent: Node3D,
	m_flagstone: Material,
	m_limestone: Material,
	m_coping: Material,
	m_iron: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "FourCornerMasonrySwitchbackTowers"
	parent.add_child(grp)

	# Four corner towers (West & East ends, North & South flanks):
	# Each 4.0m flight has horizontal run = 8.6m -> atan2(4.0, 8.6) = 24.94 deg <= 25 deg <= 28 deg!
	# A tower strip is only ~0.8m clear of the end wall, so it can carry just the two lower tiers
	# (E-1 -> E0 -> E1). Flights stacked in the same strip would converge on every shared landing and
	# leave < 1.4m headroom, so the upper tiers (E1 -> E2 -> E3) run along the galleries instead
	# (see _build_gallery_flights).
	var towers: Array[Dictionary] = [
		{"name": "Tower_NW", "x": 1.3,  "z0": 1.2,  "z1": 9.8},
		{"name": "Tower_SW", "x": 1.3,  "z0": 18.8, "z1": 10.2},
		{"name": "Tower_NE", "x": 34.7, "z0": 1.2,  "z1": 9.8},
		{"name": "Tower_SE", "x": 34.7, "z0": 18.8, "z1": 10.2},
	]
	for tw in towers:
		var tnode := Node3D.new()
		tnode.name = String(tw["name"])
		grp.add_child(tnode)
		var xt: float = float(tw["x"])
		var za: float = float(tw["z0"])
		var zb: float = float(tw["z1"])
		var ramp_w: float = 1.4

		# 2 stacked switchback flights: E-1(-4m) -> E0(0m) -> E1(+4m)
		var y_tiers: Array[float] = [-4.0, 0.0]
		for ti in range(y_tiers.size()):
			var y0: float = y_tiers[ti]
			var y1: float = y0 + 4.0
			var p0 := Vector3(xt, y0, za if ti % 2 == 0 else zb)
			var p1 := Vector3(xt, y1, zb if ti % 2 == 0 else za)
			var z_land: float = p1.z
			if ti == 1:
				# Climb to the near edge of the E1 landing (1.8m square centred on za) so the ramp is flush with
				# the landing top instead of ending 0.9m inside it (27.4 deg <= 28 deg).
				p1.z = za + signf(zb - za) * 0.9
			_build_stone_ramp_flight(tnode, "Flight_%d" % ti, p0, p1, ramp_w, m_flagstone, m_limestone, m_coping, m_iron)
			# Solid masonry landing connecting into each floor tier
			_add_box_mesh(tnode, "Land_%d" % ti, Vector3(xt, y1 - 0.25, z_land), Vector3(1.8, 0.50, 1.8), Vector3.ZERO, m_limestone)
			_add_walkable_box(tnode, "Col_Land_%d" % ti, Vector3(xt, y1 - 0.25, z_land), Vector3(1.8, 0.50, 1.8), Vector3.ZERO)


# ==============================================================================
# 4b. IN-GALLERY FLIGHTS: E1 TRIBUNE -> E2 TRIFORIUM -> E3 CLERESTORY LANDING
# ==============================================================================
# Per end (W/E) and flank (N/S):
#   E1 -> E2: 8.6m run along the gallery, lane z 1.0..2.4 (N) / 17.6..19.0 (S) on top of the tribune deck, rising
#             into the triforium floor; the E2 floor zone has a matching stairwell notch (F10Structure3D) and a
#             stone parapet guards the notch edge.
#   E2 -> E3: 8.6m run on the triforium slab, lane z 3.55..4.55 (N) / 15.45..16.45 (S) (clear of the stone sluice at
#             z = 4.5), rising to a masonry landing that bridges the maintenance walk and the clerestory deck.
func _build_gallery_flights(
	parent: Node3D,
	m_flagstone: Material,
	m_limestone: Material,
	m_coping: Material,
	m_iron: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "GalleryMasonryFlights"
	parent.add_child(grp)

	for is_west in [true, false]:
		for is_north in [true, false]:
			var end_tag := "W" if is_west else "E"
			var side_tag := "N" if is_north else "S"
			var sx: float = 1.0 if is_west else -1.0
			var z_of := func(zn: float) -> float:
				return zn if is_north else 20.0 - zn
			var node := Node3D.new()
			node.name = "Flights_%s%s" % [side_tag, end_tag]
			grp.add_child(node)

			# E1 (+4.0) -> E2 (+8.0), starting flush with the tribune deck edge
			var x_e1: float = 2.0 if is_west else 34.0
			var z_a: float = z_of.call(1.7)
			_build_stone_ramp_flight(node, "Flight_E1_E2", Vector3(x_e1, 4.0, z_a), Vector3(x_e1 + sx * 8.6, 8.0, z_a), 1.4, m_flagstone, m_limestone, m_coping, m_iron)
			# Stone parapet along the long edge of the E2 stairwell notch
			var x_par0: float = 1.0 if is_west else 25.4
			var x_par1: float = 10.6 if is_west else 35.0
			var z_par: float = z_of.call(2.55)
			_add_box_mesh(node, "NotchParapet", Vector3(0.5 * (x_par0 + x_par1), 8.5, z_par), Vector3(x_par1 - x_par0, 1.0, 0.30), Vector3.ZERO, m_limestone)
			_add_static_box(node, "Col_NotchParapet", Vector3(0.5 * (x_par0 + x_par1), 8.5, z_par), Vector3(x_par1 - x_par0, 1.0, 0.30), Vector3.ZERO)

			# E2 (+8.0) -> E3 (+12.0), climbing toward the end wall to a landing flush with the clerestory deck
			var x_foot: float = 11.6 if is_west else 24.4
			var x_top: float = 3.0 if is_west else 33.0
			var z_b: float = z_of.call(4.05)
			_build_stone_ramp_flight(node, "Flight_E2_E3", Vector3(x_foot, 8.0, z_b), Vector3(x_top, 12.0, z_b), 1.0, m_flagstone, m_limestone, m_coping, m_iron)
			var x_land: float = 2.1 if is_west else 33.9
			var z_land: float = z_of.call(4.0)
			_add_box_mesh(node, "ClerestoryLanding", Vector3(x_land, 11.75, z_land), Vector3(1.8, 0.50, 1.4), Vector3.ZERO, m_limestone)
			_add_walkable_box(node, "Col_ClerestoryLanding", Vector3(x_land, 11.75, z_land), Vector3(1.8, 0.50, 1.4), Vector3.ZERO)


func _build_stone_ramp_flight(
	parent: Node3D,
	fname: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	m_flagstone: Material,
	m_limestone: Material,
	m_coping: Material,
	m_iron: Material
) -> void:
	var fnode := Node3D.new()
	fnode.name = fname
	parent.add_child(fnode)

	var steps: int = 20
	var d_h := Vector2(p1.x - p0.x, p1.z - p0.z)
	var along_x: bool = absf(d_h.x) > absf(d_h.y)
	var d_run: float = (d_h.x if along_x else d_h.y) / float(steps)
	for i in range(steps):
		var u: float = float(i) + 0.5
		var yt: float = lerpf(p0.y, p1.y, float(i + 1) / float(steps))
		var step_c := Vector3(p0.x + d_h.x * u / float(steps), yt - 0.05, p0.z + d_h.y * u / float(steps))
		var nose_c := Vector3(p0.x + d_h.x * u / float(steps), yt - 0.015, p0.z + d_h.y * u / float(steps))
		if along_x:
			nose_c.x -= signf(d_run) * absf(d_run) * 0.44
			_add_box_mesh(fnode, "Step_%02d" % i, step_c, Vector3(absf(d_run) + 0.04, 0.10, width - 0.08), Vector3.ZERO, m_flagstone)
			_add_box_mesh(fnode, "Nose_%02d" % i, nose_c, Vector3(0.06, 0.03, width - 0.12), Vector3.ZERO, m_coping, false)
		else:
			nose_c.z -= signf(d_run) * absf(d_run) * 0.44
			_add_box_mesh(fnode, "Step_%02d" % i, step_c, Vector3(width - 0.08, 0.10, absf(d_run) + 0.04), Vector3.ZERO, m_flagstone)
			_add_box_mesh(fnode, "Nose_%02d" % i, nose_c, Vector3(width - 0.12, 0.03, 0.06), Vector3.ZERO, m_coping, false)

	_add_strut_between(fnode, "StoneStringer", p0 + Vector3(0.0, -0.20, 0.0), p1 + Vector3(0.0, -0.20, 0.0), 0.34, width, m_limestone)
	_add_strut_between(fnode, "IronRail", p0 + Vector3(0.0, 1.00, 0.0), p1 + Vector3(0.0, 1.00, 0.0), 0.05, 0.06, m_iron)
	# Smooth <= 28 deg (24.94 deg) walkable ramp Clip collider
	_add_walkable_ramp_between(fnode, "Col_StoneRampClip", p0 + Vector3(0.0, -0.18, 0.0), p1 + Vector3(0.0, -0.18, 0.0), width, 0.34)


# ==============================================================================
# 5. VARIANT B & C ARCHITECTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_organ_and_water(
	parent: Node3D,
	m_pewter: Material,
	m_copper: Material,
	m_water: Material,
	m_limestone: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_OrganPipesAndRoofWaterChannel"
	parent.add_child(grp)

	# Exposed tin-lead organ wind-pipes along Tribune piers & red-copper counterweights
	for xb in [6.0, 14.0, 22.0, 30.0]:
		_add_cyl_mesh(grp, "OrganPipeN_%d" % int(xb), Vector3(xb, 7.0, 5.6), 0.18, 10.0, m_pewter)
		_add_cyl_mesh(grp, "OrganPipeS_%d" % int(xb), Vector3(xb, 7.0, 14.4), 0.18, 10.0, m_pewter)
		var sm := SphereMesh.new()
		sm.radius = 0.42
		sm.height = 0.84
		var mi := MeshInstance3D.new()
		mi.name = "CopperWeight_%d" % int(xb)
		mi.mesh = sm
		mi.position = Vector3(xb, 13.6, 5.4)
		mi.material_override = m_copper
		grp.add_child(mi)

	# Roof-ridge stone water channel at y=+14.2m feeding F14
	_add_box_mesh(grp, "RoofWaterTrough", Vector3(18.0, 14.0, 1.4), Vector3(32.0, 0.50, 1.2), Vector3.ZERO, m_limestone)
	_add_box_mesh(grp, "RoofWaterSurface", Vector3(18.0, 14.22, 1.4), Vector3(31.6, 0.12, 0.85), Vector3.ZERO, m_water, false)


func _build_variant_c_tracery_rift(
	parent: Node3D,
	m_glass: Material,
	m_brass: Material,
	m_oak: Material,
	m_iron: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_HourlyTraceryRift"
	parent.add_child(grp)

	# Moonlit stained-glass tracery rift panels & brass bell-rope winch anchor
	_add_box_mesh(grp, "TraceryRiftGlassN", Vector3(18.0, 14.5, 4.9), Vector3(7.6, 4.2, 0.12), Vector3.ZERO, m_glass, false)
	_add_box_mesh(grp, "TraceryRiftGlassS", Vector3(18.0, 14.5, 15.1), Vector3(7.6, 4.2, 0.12), Vector3.ZERO, m_glass, false)
	_add_box_mesh(grp, "BrassBellWinch", Vector3(18.0, 12.6, 5.2), Vector3(0.90, 0.90, 0.65), Vector3.ZERO, m_brass)
	# Oblique diagonal oak maintenance beam spanning nave at E3
	_add_strut_between(grp, "ObliqueOakBeam", Vector3(14.0, 11.82, 5.2), Vector3(22.0, 11.82, 14.8), 0.36, 0.65, m_oak)
	_add_walkable_ramp_between(grp, "Col_ObliqueOakBeam", Vector3(14.0, 11.82, 5.2), Vector3(22.0, 11.82, 14.8), 1.15, 0.38)
	_add_box_mesh(grp, "ObliqueTieRod", Vector3(18.0, 16.0, 10.0), Vector3(0.12, 8.0, 0.12), Vector3.ZERO, m_iron)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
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


func _add_cyl_mesh(
	parent: Node3D,
	cname: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = cname
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 12
	mi.mesh = cm
	mi.position = pos
	mi.material_override = mat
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


func _add_walkable_box(
	parent: Node3D,
	cname: String,
	pos: Vector3,
	sz: Vector3,
	rot: Vector3
) -> StaticBody3D:
	var sb := _add_static_box(parent, cname, pos, sz, rot)
	sb.add_to_group(&"walkable")
	return sb


func _add_walkable_ramp_between(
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
