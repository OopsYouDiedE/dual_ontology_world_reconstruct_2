@tool
class_name F09BookGalleriesAndWhisperRingComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F09 · 穹顶同心环阅览厅（S03-02，36×36×24m）SA-05 书库环廊、声学回音廊与四角螺旋坡道复合构件：
## 1) E1(+4m) 与 E2(+8m) 铸铁镂空同心书库环廊（r=12.6..16.0m，0.5m 实心防穿模碰撞板 + 锚墙铸铁牛腿 +
##    背靠鼓筒满排胡桃木通高书架与 MultiMesh 藏书脊 + 1.2m 活动插销破口 + 20mm 浅灰大理石倒角压顶；
##    E2 额外内挑 1.6m 飞檐承接 E3 跌落防软锁）。
## 2) E3(+12m) 无护栏抛光方石声学回音廊（内挑 2.0m、可走宽 1.3m、0.8m 抛光反射壁 + 0.6m 悬挑厚板；
##    变体 C 在对径反射壁加装发光黄铜共振簧腔）+ 顶部天窗检修窄梁（视觉 0.65m / 碰撞 1.15m）。
## 3) 外墙四角 4 组对称藏匿 16 deg（15.47 deg）螺旋坡道塔（贯通 E-1 -> E0 -> E1 -> E2 -> E3，平滑 Clip 碰撞）。
## 全部可走 StaticBody3D 加入 "walkable" 组，全用 F09Materials 材质，零占位。

const F09Materials := preload("res://levels/liminal_64/batch_02/f09/F09Materials.gd")

const HALL_CENTER: Vector3 = Vector3(18.0, 0.0, 18.0)
const SEG_COUNT: int = 20
const GALLERY_IN_R: float = 12.6
const GALLERY_OUT_R: float = 16.0
const E2_CATCH_IN_R: float = 11.0  # E2 1.6m inward anti-softlock catch cornice
# Corner spiral <-> radial connector threshold (tower-local metres / degrees)
const CONN_LANDING_HALF_DEG: float = 20.0  # flat story landing spans the connector axis +-this angle (r = 3.0 -> 2.1m chord)
const CONN_MOUTH_DEG: float = 17.0     # half-angle of the threshold mouth left free of guard rail
const CONN_ALONG_IN: float = 2.95      # connector starts at the landing's outer edge (r_out = 3.0)
const CONN_ALONG_OUT: float = 5.0      # reaches r = 15.07 from the hall centre (ring decks span r = 12.6..16)
const CONN_ALONG_OUT_E3: float = 5.6   # E3 walkway spans r = 13.9..15.2: overlap it by ~0.7m

@export_enum("A_Canonical", "B_OpticBridgeExtended", "C_WhisperingResonanceShatter") var variant_mode: int = 0:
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
		to_plan(Vector3(36.0, 0.0, 36.0)),
		to_plan(Vector3(0.0, 0.0, 36.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F09BookGalleriesAndWhisperRingRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_iron := F09Materials.black_cast_iron()
	var m_walnut := F09Materials.walnut_bookshelf()
	var m_cork := F09Materials.cork_quiet_floor()
	var m_whisper := F09Materials.polished_whisper_stone()
	var m_marble := F09Materials.pale_marble_coping()
	var m_brass := F09Materials.brass_pneumatic()
	var m_label := F09Materials.porcelain_label()
	var m_lamp := F09Materials.green_lamp_glow()
	var m_amber := F09Materials.amber_lightguide(variant_mode != 0)
	var m_books := F09Materials.book_spine_batch()

	# ── 1. E1 (+4.0m) & E2 (+8.0m) cast-iron book-stack ring galleries + MultiMesh books ──
	_build_book_stack_ring(root, "BookGallery_E1_P4m", 4.0, GALLERY_IN_R, GALLERY_OUT_R, false, m_iron, m_walnut, m_marble, m_brass, m_label, m_books)
	_build_book_stack_ring(root, "BookGallery_E2_P8m", 8.0, E2_CATCH_IN_R, GALLERY_OUT_R, true, m_iron, m_walnut, m_marble, m_brass, m_label, m_books)

	# ── 2. E3 (+12.0m) railing-less polished ashlar acoustic whispering gallery + skylight beams ──
	_build_e3_whispering_gallery(root, m_whisper, m_iron, m_marble, m_brass, m_amber)
	_build_skylight_inspection_beams(root, m_iron, m_marble, m_amber)

	# ── 3. Four symmetric concealed 16 deg corner helical ramp towers (E-1 -> E3) ──
	_build_four_corner_spiral_towers(root, m_cork, m_iron, m_marble, m_brass)

	# ── 4. Variant B & C architectural additions ──
	if variant_mode == 1:
		_build_variant_b_optic_dock(root, m_iron, m_marble, m_brass, m_amber, m_lamp)
	elif variant_mode == 2:
		_build_variant_c_resonance_chambers(root, m_brass, m_amber, m_iron)


# ==============================================================================
# 1. E1 (+4m) & E2 (+8m) CAST-IRON BOOK-STACK RING GALLERIES + MULTIMESH BOOKS
# ==============================================================================
func _build_book_stack_ring(
	parent: Node3D,
	gname: String,
	y_top: float,
	r_in: float,
	r_out: float,
	is_e2_catch: bool,
	m_iron: Material,
	m_walnut: Material,
	m_marble: Material,
	m_brass: Material,
	m_label: Material,
	m_books: Material
) -> void:
	var grp := Node3D.new()
	grp.name = gname
	parent.add_child(grp)

	var d_theta: float = TAU / float(SEG_COUNT)
	var r_mid: float = 0.5 * (r_in + r_out)
	var rad_w: float = r_out - r_in
	var slab_t: float = 0.50
	var book_xforms: Array[Transform3D] = []

	# Cardinal break segments (0, 5, 10, 15) leave 1.2m hinged-bolt railing gaps
	var gap_segs: Array[int] = [0, 5, 10, 15]

	for i in range(SEG_COUNT):
		var a0: float = float(i) * d_theta
		var a1: float = float(i + 1) * d_theta
		var am: float = 0.5 * (a0 + a1)
		var seg_node := Node3D.new()
		seg_node.name = "Seg_%02d" % i
		grp.add_child(seg_node)

		# Openwork iron grate deck + 0.50m solid embedded collision plate (zero clipping!)
		var deck_m := _make_arc_prism(r_in, r_out, a0, a1, y_top - slab_t, y_top)
		_add_mesh_node(seg_node, "IronGrateDeck", deck_m, HALL_CENTER, Vector3.ZERO, m_iron, true)
		var cope_m := _make_arc_prism(r_in - 0.04, r_in + 0.18, a0, a1, y_top - 0.05, y_top + 0.03)
		_add_mesh_node(seg_node, "MarbleCoping20mm", cope_m, HALL_CENTER, Vector3.ZERO, m_marble, false)

		var chord_mid: float = 2.0 * r_mid * sin(d_theta * 0.5) * 1.05
		var p_mid := HALL_CENTER + Vector3(cos(am) * r_mid, y_top - slab_t * 0.5, sin(am) * r_mid)
		_add_walkable_box(seg_node, "Col_Gallery", p_mid, Vector3(rad_w, slab_t, chord_mid), Vector3(0.0, -am, 0.0))

		# Cast-iron radial triangular corbel bracket anchored into r=16.0m drum wall
		_add_radial_corbel(seg_node, "DrumCorbel", am, y_top - slab_t, r_in + 0.20, r_out, 1.75 if is_e2_catch else 1.50, m_iron)

		# Full-height walnut bookcase backing against the drum wall (r = 15.25..15.95, h = 3.4m)
		var r_shelf: float = r_out - 0.38
		var shelf_w: float = 2.0 * r_shelf * sin(d_theta * 0.5) * 0.92
		var p_shelf := HALL_CENTER + Vector3(cos(am) * r_shelf, y_top + 1.70, sin(am) * r_shelf)
		_add_box_mesh(seg_node, "WalnutBookcase", p_shelf, Vector3(0.70, 3.40, shelf_w), Vector3(0.0, -am, 0.0), m_walnut)
		# Porcelain call-number plaque above bookcase
		var p_lbl := HALL_CENTER + Vector3(cos(am) * (r_shelf - 0.38), y_top + 3.25, sin(am) * (r_shelf - 0.38))
		_add_box_mesh(seg_node, "CallLabel", p_lbl, Vector3(0.05, 0.24, 0.52), Vector3(0.0, -am, 0.0), m_label, false)

		# Queue 4 shelf rows of leather-bound book-spine blocks for MultiMesh batching
		for row in range(4):
			var yb: float = y_top + 0.55 + float(row) * 0.72
			var pb := HALL_CENTER + Vector3(cos(am) * (r_shelf - 0.22), yb, sin(am) * (r_shelf - 0.22))
			var b_xf := Transform3D(Basis(Vector3.UP, -am), pb)
			book_xforms.append(b_xf)

		# Inner cast-iron balustrade (leaving 1.2m hinged-bolt latch gap at cardinal axes)
		var r_rail: float = r_in + 0.08
		var p0 := HALL_CENTER + Vector3(cos(a0) * r_rail, y_top, sin(a0) * r_rail)
		var p1 := HALL_CENTER + Vector3(cos(a1) * r_rail, y_top, sin(a1) * r_rail)
		if i in gap_segs:
			# Split railing with 1.2m center latch gap + brass bolt posts
			var pm_a := p0.lerp(p1, 0.32)
			var pm_b := p0.lerp(p1, 0.68)
			_add_iron_railing_seg(seg_node, "RailGapA", p0, pm_a, m_iron, m_brass)
			_add_iron_railing_seg(seg_node, "RailGapB", pm_b, p1, m_iron, m_brass)
			_add_box_mesh(seg_node, "BrassLatchPostA", pm_a + Vector3(0.0, 0.92, 0.0), Vector3(0.12, 0.16, 0.12), Vector3.ZERO, m_brass)
			_add_box_mesh(seg_node, "BrassLatchPostB", pm_b + Vector3(0.0, 0.92, 0.0), Vector3(0.12, 0.16, 0.12), Vector3.ZERO, m_brass)
		else:
			_add_iron_railing_seg(seg_node, "RailFull", p0, p1, m_iron, m_brass)

	# Batched MultiMeshInstance3D for all book-spine blocks on this tier
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var bm := BoxMesh.new()
	bm.size = Vector3(0.28, 0.42, 3.6)
	mm.mesh = bm
	mm.instance_count = book_xforms.size()
	for idx in range(book_xforms.size()):
		mm.set_instance_transform(idx, book_xforms[idx])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "MultiMesh_BookSpines"
	mmi.multimesh = mm
	mmi.material_override = m_books
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi)


# ==============================================================================
# 2. E3 (+12.0m) RAILING-LESS ACOUSTIC WHISPERING GALLERY & SKYLIGHT BEAMS
# ==============================================================================
func _build_e3_whispering_gallery(
	parent: Node3D,
	m_whisper: Material,
	m_iron: Material,
	m_marble: Material,
	m_brass: Material,
	m_amber: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E3_AcousticWhisperingGallery_P12m"
	parent.add_child(grp)

	var y_e3: float = 12.0
	var r_in: float = 13.9    # Cantilevers ~2.1m inward; 1.3m walkable width inside 0.8m reflector wall!
	var r_wall_in: float = 15.2
	var r_out: float = 16.0
	var slab_t: float = 0.60
	var d_theta: float = TAU / float(SEG_COUNT)
	var r_walk_mid: float = 0.5 * (r_in + r_wall_in)

	for i in range(SEG_COUNT):
		var a0: float = float(i) * d_theta
		var a1: float = float(i + 1) * d_theta
		var am: float = 0.5 * (a0 + a1)
		var sn := Node3D.new()
		sn.name = "WhisperSeg_%02d" % i
		grp.add_child(sn)

		# 0.60m cantilevered polished ashlar stone slab (NO RAILING!)
		var sm := _make_arc_prism(r_in, r_out, a0, a1, y_e3 - slab_t, y_e3)
		_add_mesh_node(sn, "WhisperSlab", sm, HALL_CENTER, Vector3.ZERO, m_whisper, true)
		var em := _make_arc_prism(r_in - 0.04, r_in + 0.18, a0, a1, y_e3 - 0.05, y_e3 + 0.03)
		_add_mesh_node(sn, "WhisperEdge", em, HALL_CENTER, Vector3.ZERO, m_marble, false)

		# 0.80m-thick curved polished acoustic reflector wall along outer back (r = 15.2..16.0, h = 3.4m)
		var wm := _make_arc_prism(r_wall_in, r_out, a0, a1, y_e3, y_e3 + 3.4)
		_add_mesh_node(sn, "AcousticReflectorWall", wm, HALL_CENTER, Vector3.ZERO, m_whisper, true)

		# Walkable StaticBody3D (1.3m clear walkable band)
		var chord: float = 2.0 * r_walk_mid * sin(d_theta * 0.5) * 1.05
		var p_m := HALL_CENTER + Vector3(cos(am) * r_walk_mid, y_e3 - slab_t * 0.5, sin(am) * r_walk_mid)
		_add_walkable_box(sn, "Col_WhisperWalk", p_m, Vector3(r_wall_in - r_in, slab_t, chord), Vector3(0.0, -am, 0.0))

		# Cast-iron stone corbel beneath cantilevered slab
		_add_radial_corbel(sn, "WhisperCorbel", am, y_e3 - slab_t, r_in + 0.25, r_out, 1.60, m_iron)

		# Overhead brass acoustic cornice & amber lightguide ring at +15.2m
		if i % 2 == 0:
			var p_g := HALL_CENTER + Vector3(cos(am) * (r_wall_in - 0.08), y_e3 + 3.1, sin(am) * (r_wall_in - 0.08))
			_add_box_mesh(sn, "CorniceAmber", p_g, Vector3(0.10, 0.14, chord * 0.8), Vector3(0.0, -am, 0.0), m_amber, false)
			_add_box_mesh(sn, "CorniceBrass", p_g + Vector3(0.0, -0.14, 0.0), Vector3(0.12, 0.08, chord * 0.85), Vector3(0.0, -am, 0.0), m_brass, false)


func _build_skylight_inspection_beams(
	parent: Node3D,
	m_iron: Material,
	m_marble: Material,
	m_amber: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "SkylightInspectionNarrowBeams_P16m"
	parent.add_child(grp)

	# Visual width 0.65m / BoxShape3D walkable collision width 1.15m
	var y_beam: float = 16.0
	var span: float = 28.0
	var vis_w: float = 0.65
	var col_w: float = 1.15

	# North-South & East-West orthogonal beams crossing below dome oculus
	_add_box_mesh(grp, "SkyBeam_NS", HALL_CENTER + Vector3(0.0, y_beam - 0.18, 0.0), Vector3(vis_w, 0.36, span), Vector3.ZERO, m_iron)
	_add_box_mesh(grp, "SkyBeamCap_NS", HALL_CENTER + Vector3(0.0, y_beam + 0.02, 0.0), Vector3(vis_w + 0.04, 0.04, span), Vector3.ZERO, m_marble, false)
	_add_walkable_box(grp, "Col_SkyBeam_NS", HALL_CENTER + Vector3(0.0, y_beam - 0.18, 0.0), Vector3(col_w, 0.38, span), Vector3.ZERO)

	_add_box_mesh(grp, "SkyBeam_EW", HALL_CENTER + Vector3(0.0, y_beam - 0.18, 0.0), Vector3(span, 0.36, vis_w), Vector3.ZERO, m_iron)
	_add_box_mesh(grp, "SkyBeamCap_EW", HALL_CENTER + Vector3(0.0, y_beam + 0.02, 0.0), Vector3(span, 0.04, vis_w + 0.04), Vector3.ZERO, m_marble, false)
	_add_walkable_box(grp, "Col_SkyBeam_EW", HALL_CENTER + Vector3(0.0, y_beam - 0.18, 0.0), Vector3(span, 0.38, col_w), Vector3.ZERO)

	# Vertical steel suspension hanger rods up to dome ribs (+21.0m) + central amber prism hub
	for off: float in [-10.0, -5.0, 5.0, 10.0]:
		_add_box_mesh(grp, "Hanger_NS_%d" % int(off), HALL_CENTER + Vector3(0.0, y_beam + 2.4, off), Vector3(0.12, 4.8, 0.12), Vector3.ZERO, m_iron)
		_add_box_mesh(grp, "Hanger_EW_%d" % int(off), HALL_CENTER + Vector3(off, y_beam + 2.4, 0.0), Vector3(0.12, 4.8, 0.12), Vector3.ZERO, m_iron)
	_add_box_mesh(grp, "CentralAmberRing", HALL_CENTER + Vector3(0.0, y_beam + 0.5, 0.0), Vector3(1.8, 0.24, 1.8), Vector3.ZERO, m_amber, false)


# ==============================================================================
# 3. FOUR CONCEALED CORNER 16 DEG HELICAL RAMP TOWERS (E-1 -> E3)
# ==============================================================================
func _build_four_corner_spiral_towers(
	parent: Node3D,
	m_cork: Material,
	m_iron: Material,
	m_marble: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "FourCornerSpiralRampTowers_16deg"
	parent.add_child(grp)

	# 4 symmetric corner spiral towers tucked between 36x36m outer frame & R=16m drum:
	# r_in = 1.6m, r_out = 3.0m (width = 1.4m, r_mid = 2.3m -> C = 14.45m, 4m/turn -> slope = 15.47 deg!)
	var corners: Array[Dictionary] = [
		{"name": "Tower_NW", "c": Vector3(3.8, 0.0, 3.8),   "inward": Vector3(1.0, 0.0, 1.0)},
		{"name": "Tower_NE", "c": Vector3(32.2, 0.0, 3.8),  "inward": Vector3(-1.0, 0.0, 1.0)},
		{"name": "Tower_SE", "c": Vector3(32.2, 0.0, 32.2), "inward": Vector3(-1.0, 0.0, -1.0)},
		{"name": "Tower_SW", "c": Vector3(3.8, 0.0, 32.2),  "inward": Vector3(1.0, 0.0, -1.0)},
	]
	for co in corners:
		_build_single_corner_spiral(grp, String(co["name"]), co["c"] as Vector3, (co["inward"] as Vector3).normalized(), m_cork, m_iron, m_marble, m_brass)


func _build_single_corner_spiral(
	parent: Node3D,
	tname: String,
	center: Vector3,
	inward_dir: Vector3,
	m_cork: Material,
	m_iron: Material,
	m_marble: Material,
	m_brass: Material
) -> void:
	var tnode := Node3D.new()
	tnode.name = tname
	parent.add_child(tnode)

	# Central cast-iron core pier (-4m -> +12.5m)
	_add_cyl_mesh(tnode, "CorePier", center + Vector3(0.0, 4.25, 0.0), 1.55, 16.5, m_iron)

	# Stone base slab closing the whole tower pocket at E-1 (top 5cm under the lowest landing): a capsule that
	# leaves the ramp or the side of a connector at any story lands on the slab (inside the drum / tower walls)
	# instead of dropping out of the structure, and can walk back onto the lowest landing
	var p_base := center + Vector3(signf(inward_dir.x) * 0.9, -4.30, signf(inward_dir.z) * 0.9)
	_add_box_mesh(tnode, "TowerBaseSlab", p_base, Vector3(7.4, 0.50, 7.4), Vector3.ZERO, m_marble)
	_add_walkable_box(tnode, "Col_TowerBaseSlab", p_base, Vector3(7.4, 0.50, 7.4), Vector3.ZERO)

	# The ramp is a continuous helix with one flat landing per story level (y = -4, 0, 4, 8, 12), centred on the
	# tower's own inward diagonal where its radial ConnBridge threshold leaves. The landing is flush with the
	# threshold slab, so there is never a lip between ramp and connector; the 7 climbing wedges between two
	# landings cover the remaining arc and give 4.0 m of rise per turn (about 17 deg).
	var ang_in: float = atan2(inward_dir.z, inward_dir.x)
	var half_land: float = deg_to_rad(CONN_LANDING_HALF_DEG)
	var climb_segs: int = 7
	var climb_arc: float = (TAU - 2.0 * half_land) / float(climb_segs)
	var r_in: float = 1.6
	var r_out: float = 3.0

	var a_cur: float = ang_in - half_land
	var y_cur: float = -4.0
	var s: int = 0
	for lv in range(5):
		# flat landing wedge at this story level, then (except above E3) 7 climbing wedges up to the next one
		var wedges: Array[Vector3] = [Vector3(2.0 * half_land, y_cur, y_cur)]
		if lv < 4:
			for k in range(climb_segs):
				wedges.append(Vector3(climb_arc, y_cur + 4.0 * float(k) / float(climb_segs), y_cur + 4.0 * float(k + 1) / float(climb_segs)))
		for wdg in wedges:
			var a0: float = a_cur
			var a1: float = a_cur + wdg.x
			var y0: float = wdg.y
			var y1: float = wdg.z
			a_cur = a1

			var dm := _make_helical_prism(r_in, r_out, a0, a1, y0 - 0.36, y0, y1 - 0.36, y1)
			_add_mesh_node(tnode, "SpiralStep_%02d" % s, dm, center, Vector3.ZERO, m_cork, true)

			# Collision = the exact convex hull of the visual wedge, so neighbouring steps share the same radial
			# seam (no chord-box notches on the inner / outer edge where a capsule used to wedge)
			_add_walkable_mesh_hull(tnode, "Col_SpiralClip_%02d" % s, dm, center)

			# Brass guard rail on the outer edge, left open across the threshold mouth of the radial connector
			var n_sub: int = 9
			for k in range(n_sub):
				var t0: float = float(k) / float(n_sub)
				var t1: float = float(k + 1) / float(n_sub)
				var rel: float = wrapf(lerpf(a0, a1, 0.5 * (t0 + t1)) - ang_in, -PI, PI)
				if absf(rel) < deg_to_rad(CONN_MOUTH_DEG):
					continue
				var ra: float = lerpf(a0, a1, t0)
				var rb: float = lerpf(a0, a1, t1)
				var r0 := center + Vector3(cos(ra) * (r_out - 0.08), lerpf(y0, y1, t0) + 1.0, sin(ra) * (r_out - 0.08))
				var r1 := center + Vector3(cos(rb) * (r_out - 0.08), lerpf(y0, y1, t1) + 1.0, sin(rb) * (r_out - 0.08))
				_add_strut_between(tnode, "SpiralRail_%02d_%d" % [s, k], r0, r1, 0.05, 0.06, m_brass)
			s += 1
		y_cur += 4.0

	# Radial connector threshold bridges into E-1, E0, E1, E2, E3 ring galleries. They start at the landing's
	# outer edge and reach the ring deck; the E3 one reaches further in to overlap the 1.3m whispering walkway.
	for y_lv in [-4.0, 0.0, 4.0, 8.0, 12.0]:
		var along_out: float = CONN_ALONG_OUT_E3 if y_lv > 11.0 else CONN_ALONG_OUT
		var conn_len: float = along_out - CONN_ALONG_IN
		var p_conn := center + inward_dir * (0.5 * (CONN_ALONG_IN + along_out)) + Vector3(0.0, y_lv - 0.20, 0.0)
		_add_box_mesh(tnode, "ConnBridge_%d" % int(y_lv), p_conn, Vector3(conn_len, 0.40, 1.6), Vector3(0.0, -ang_in, 0.0), m_marble)
		_add_walkable_box(tnode, "Col_ConnBridge_%d" % int(y_lv), p_conn, Vector3(conn_len, 0.40, 1.6), Vector3(0.0, -ang_in, 0.0))


# ==============================================================================
# 4. VARIANT B & C STRUCTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_optic_dock(
	parent: Node3D,
	m_iron: Material,
	m_marble: Material,
	m_brass: Material,
	m_amber: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_OpticBridgeDockSpur"
	parent.add_child(grp)

	# Radial docking spur at E2 (+8.0m) North side aligned with extended telescopic bridge
	var p_spur := HALL_CENTER + Vector3(0.0, 8.0, -9.8)
	_add_box_mesh(grp, "OpticDockDeck", p_spur + Vector3(0.0, -0.25, 0.0), Vector3(4.0, 0.50, 2.4), Vector3.ZERO, m_iron)
	_add_box_mesh(grp, "OpticDockEdge", p_spur + Vector3(0.0, 0.02, 1.12), Vector3(4.04, 0.06, 0.20), Vector3.ZERO, m_marble, false)
	_add_walkable_box(grp, "Col_OpticDock", p_spur + Vector3(0.0, -0.25, 0.0), Vector3(4.0, 0.50, 2.4), Vector3.ZERO)
	_add_strut_between(grp, "OpticDockBraceL", p_spur + Vector3(-1.6, -2.0, -1.2), p_spur + Vector3(-1.6, -0.45, 1.0), 0.18, 0.18, m_iron)
	_add_strut_between(grp, "OpticDockBraceR", p_spur + Vector3(1.6, -2.0, -1.2), p_spur + Vector3(1.6, -0.45, 1.0), 0.18, 0.18, m_iron)
	_add_box_mesh(grp, "OpticDockRailScale", p_spur + Vector3(0.0, 0.05, 0.0), Vector3(0.24, 0.04, 2.2), Vector3.ZERO, m_brass, false)
	_add_box_mesh(grp, "OpticDockAmber", p_spur + Vector3(0.0, 1.1, 1.0), Vector3(0.32, 0.32, 0.32), Vector3.ZERO, m_amber, false)
	_add_box_mesh(grp, "BankerLampE2", p_spur + Vector3(1.6, 1.15, 0.6), Vector3(0.30, 0.24, 0.30), Vector3.ZERO, m_lamp, false)


func _build_variant_c_resonance_chambers(
	parent: Node3D,
	m_brass: Material,
	m_amber: Material,
	m_iron: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_BrassResonanceReedChambers"
	parent.add_child(grp)

	# Antipodal glowing brass resonance reed chambers on E3 (+12.0m) polished reflector wall (0 deg & 180 deg)
	for ang in [0.0, PI]:
		var tag := "E" if ang < 1.0 else "W"
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var p_ch := HALL_CENTER + dir * 15.05 + Vector3(0.0, 13.6, 0.0)
		var rot := Vector3(0.0, -ang, 0.0)
		_add_box_mesh(grp, "ResonanceHousing_%s" % tag, p_ch, Vector3(0.45, 2.2, 2.4), rot, m_iron)
		_add_box_mesh(grp, "ResonanceBrassReeds_%s" % tag, p_ch - dir * 0.22, Vector3(0.18, 1.8, 1.9), rot, m_brass)
		_add_box_mesh(grp, "ResonanceGlowCore_%s" % tag, p_ch - dir * 0.28, Vector3(0.10, 1.4, 1.4), rot, m_amber, false)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
func _add_iron_railing_seg(
	parent: Node3D,
	rname: String,
	p0: Vector3,
	p1: Vector3,
	m_iron: Material,
	m_brass: Material
) -> void:
	var rail_h: float = 1.05
	if p0.distance_to(p1) < 0.15:
		return
	_add_box_mesh(parent, rname + "_Post0", p0 + Vector3(0.0, rail_h * 0.5, 0.0), Vector3(0.08, rail_h, 0.08), Vector3.ZERO, m_iron)
	_add_box_mesh(parent, rname + "_Post1", p1 + Vector3(0.0, rail_h * 0.5, 0.0), Vector3(0.08, rail_h, 0.08), Vector3.ZERO, m_iron)
	_add_strut_between(parent, rname + "_Top", p0 + Vector3(0.0, rail_h, 0.0), p1 + Vector3(0.0, rail_h, 0.0), 0.06, 0.07, m_brass)
	_add_strut_between(parent, rname + "_Mid", p0 + Vector3(0.0, rail_h * 0.5, 0.0), p1 + Vector3(0.0, rail_h * 0.5, 0.0), 0.04, 0.04, m_iron)


func _add_radial_corbel(
	parent: Node3D,
	cname: String,
	angle_rad: float,
	y_under: float,
	r_tip: float,
	r_wall: float,
	drop_h: float,
	m_iron: Material
) -> void:
	var croot := Node3D.new()
	croot.name = cname
	croot.position = HALL_CENTER + Vector3(0.0, y_under, 0.0)
	croot.rotation = Vector3(0.0, -angle_rad, 0.0)
	parent.add_child(croot)
	_add_box_mesh(croot, "WallPlate", Vector3(r_wall - 0.12, -drop_h * 0.5, 0.0), Vector3(0.24, drop_h, 0.34), Vector3.ZERO, m_iron)
	_add_strut_between(croot, "DiagStrut", Vector3(r_wall - 0.14, -drop_h + 0.16, 0.0), Vector3(r_tip, -0.10, 0.0), 0.18, 0.22, m_iron)


func _make_arc_prism(r_in: float, r_out: float, a0: float, a1: float, y_bot: float, y_top: float) -> ArrayMesh:
	return _make_helical_prism(r_in, r_out, a0, a1, y_bot, y_top, y_bot, y_top)


func _make_helical_prism(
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


func _add_walkable_box(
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
	sb.add_to_group(&"walkable")
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func _add_walkable_mesh_hull(parent: Node3D, cname: String, mesh_res: Mesh, pos: Vector3) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = cname
	sb.position = pos
	sb.add_to_group(&"walkable")
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	cs.shape = mesh_res.create_convex_shape(true, false)
	sb.add_child(cs)
	parent.add_child(sb)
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
