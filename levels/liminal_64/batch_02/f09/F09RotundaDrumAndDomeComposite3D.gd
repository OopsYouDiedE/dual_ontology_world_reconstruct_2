@tool
class_name F09RotundaDrumAndDomeComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F09 · 穹顶同心环阅览厅（S03-02，36×36×24m）圆形鼓筒与 20 肋铸铁穹顶复合构件：
## 1) 24 边形 1.0m 厚全盲砖石鼓筒（R_in=16m / R_out=17m，y=-4..12m，WWR=0%），精准留出四向端口：
##    S/E0 AP_Nave(12×8)、N/E0 AP_Gallery(6×4)、E/W E1 AP_Gallery(6×4)、N/E2 & W/E-1 AP_Door(2.4×3.2)
## 2) 四角三角形螺旋梯塔外框（填平 36m 方框与 34m 圆筒四角空隙）+ 径向扇形书架壁龛转接块 + 外环盲墙 OccluderInstance3D
## 3) y=12..22.6m 20 根铸铁放射肋穹顶（R=16m 收敛至 D16 R=8m AP_Oculus 环梁）+ 三层环形檩条 + 禁阴影高窗透光带（变体 C 碎裂缺口）
## 4) 顶部 4 条天花板琥珀导光管直指 F10/F12

const F09Mats := preload("res://levels/liminal_64/batch_02/f09/F09Materials.gd")

@export_enum("A_Canonical", "B_OpticBridgeExtended", "C_WhisperingResonanceShatter") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			mesh_changed()

@export_group("Rotunda Geometry")
@export var hall_center: Vector3 = Vector3(18.0, 0.0, 18.0):
	set(v):
		hall_center = v
		shape_changed()
@export_range(12.0, 20.0, 0.1) var inner_radius: float = 16.0:
	set(v):
		inner_radius = maxf(12.0, v)
		shape_changed()
@export_range(13.0, 21.0, 0.1) var outer_radius: float = 17.0:
	set(v):
		outer_radius = maxf(inner_radius + 0.8, v)
		shape_changed()
@export var base_y: float = -4.0:
	set(v):
		base_y = v
		shape_changed()
@export var drum_top_y: float = 12.0:
	set(v):
		drum_top_y = maxf(8.0, v)
		shape_changed()
@export var dome_top_y: float = 22.6:
	set(v):
		dome_top_y = maxf(drum_top_y + 6.0, v)
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [hall_center, inner_radius, outer_radius, base_y, drum_top_y, dome_top_y]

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

	var m_stone := F09Mats.polished_whisper_stone()
	var m_marble := F09Mats.pale_marble_coping()
	var m_iron := F09Mats.black_cast_iron()
	var m_walnut := F09Mats.walnut_bookshelf()
	var m_brass := F09Mats.brass_pneumatic()
	var m_label := F09Mats.porcelain_label()
	var m_glass := F09Mats.oculus_glass()
	var m_guide_on := F09Mats.amber_lightguide(true)
	var m_guide_off := F09Mats.amber_lightguide(false)

	var root := _make_group("F09RotundaDrumAndDomeRoot")
	root.position = Vector3(hall_center.x, 0.0, hall_center.z)

	_build_24gon_blind_drum(root, m_stone, m_marble, m_walnut, m_brass, m_label)
	_build_corner_stair_towers(root, m_stone, m_marble, m_iron)
	_build_radial_bookshelf_transitions(root, m_walnut, m_stone, m_marble)
	_build_20rib_cast_iron_dome(root, m_iron, m_marble, m_glass, m_brass)
	_build_four_amber_lightguides(root, m_brass, m_guide_on, m_guide_off)

# ── 1. 24-Sided 1.0m Thick Blind Masonry Drum (y=-4..12m, WWR=0%) ─────────────

func _build_24gon_blind_drum(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_marble: StandardMaterial3D,
	m_walnut: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_label: StandardMaterial3D
) -> void:
	var drum := Node3D.new()
	drum.name = "BlindMasonryDrum_24"
	root.add_child(drum)

	var sides := 24
	var wall_t := outer_radius - inner_radius  # 1.0m
	var r_mid := (inner_radius + outer_radius) * 0.5  # 16.5m
	var chord_w := 2.0 * outer_radius * sin(PI / float(sides)) + 0.14  # ~4.58m

	# Story bands: [-4..0], [0..4], [4..8], [8..12]
	# Cardinal indices: 0=East(+X), 6=South(+Z), 12=West(-X), 18=North(-Z)
	# Exact port openings:
	# - S/E0 AP_Nave(12x8): faces 5, 6, 7 open at y=0..8
	# - N/E0 AP_Gallery(6x4): face 18 open at y=0..4 (plus beveled relief)
	# - E/E1 AP_Gallery(6x4): face 0 open at y=4..8
	# - W/E1 AP_Gallery(6x4): face 12 open at y=4..8
	# - N/E2 AP_Door(2.4x3.2): face 18 door cutout at y=8..11.2
	# - W/E-1 AP_Door(2.4x3.2): face 12 door cutout at y=-4..-0.8
	for i in sides:
		var ang := float(i) * TAU / float(sides)
		var rot := Vector3(0.0, -ang, 0.0)
		var seg := Node3D.new()
		seg.name = "DrumFace_%02d" % i
		seg.position = Vector3(cos(ang) * r_mid, 0.0, sin(ang) * r_mid)
		seg.rotation = rot
		drum.add_child(seg)

		for band in 4:
			var y0 := base_y + float(band) * 4.0
			var y_mid := y0 + 2.0
			var is_s_nave := (i == 5 or i == 6 or i == 7) and (band == 1 or band == 2)
			var is_n_gal := (i == 18) and (band == 1)
			var is_ew_gal := (i == 0 or i == 12) and (band == 2)
			var is_n_e2_door := (i == 18) and (band == 3)
			var is_w_em1_door := (i == 12) and (band == 0)
			var is_corner_tower_door := (i == 3 or i == 9 or i == 15 or i == 21)

			if is_s_nave or is_n_gal or is_ew_gal:
				# Open portal band (place marble arch lintel on top band of opening)
				if (is_s_nave and band == 2) or is_n_gal or is_ew_gal:
					_add_mesh_box(seg, "PortalLintel_B%d" % band, Vector3(0.0, y0 + 3.82, 0.0), Vector3(wall_t + 0.18, 0.36, chord_w), Vector3.ZERO, m_marble)
			elif is_n_e2_door or is_w_em1_door or is_corner_tower_door:
				# 2.4 x 3.2m door opening cleanly cut in 4.58m face
				var dw := 2.4
				var dh := 3.2
				var jamb_w := (chord_w - dw) * 0.5
				var jz := (dw + jamb_w) * 0.5
				_add_solid_box(seg, "DoorJambL_B%d" % band, Vector3(0.0, y0 + dh * 0.5, -jz), Vector3(wall_t, dh, jamb_w), m_stone)
				_add_solid_box(seg, "DoorJambR_B%d" % band, Vector3(0.0, y0 + dh * 0.5, jz), Vector3(wall_t, dh, jamb_w), m_stone)
				_add_solid_box(seg, "DoorHeader_B%d" % band, Vector3(0.0, y0 + dh + 0.4, 0.0), Vector3(wall_t, 0.8, chord_w), m_stone)
				_add_mesh_box(seg, "DoorTrim_B%d" % band, Vector3(-wall_t * 0.5 - 0.05, y0 + dh + 0.12, 0.0), Vector3(0.10, 0.24, dw + 0.36), Vector3.ZERO, m_brass)
			else:
				# Solid 1.0m blind drum masonry wall (WWR = 0%) with StaticBody3D
				_add_solid_box(seg, "BlindWall_B%d" % band, Vector3(0.0, y_mid, 0.0), Vector3(wall_t, 4.0, chord_w), m_stone)
				# Interior walnut bookshelf wall lining on E0/E1/E2 blind faces
				if band >= 1:
					_add_mesh_box(seg, "BookAlcoveFrame_B%d" % band, Vector3(-wall_t * 0.5 - 0.12, y_mid, 0.0), Vector3(0.24, 3.4, chord_w * 0.78), Vector3.ZERO, m_walnut)
					_add_mesh_box(seg, "CallSign_B%d" % band, Vector3(-wall_t * 0.5 - 0.26, y0 + 3.45, 0.0), Vector3(0.05, 0.22, 0.72), Vector3.ZERO, m_label)

		# Projecting marble cornice bands at E0, E1, E2, E3 (drum_top_y)
		for cy: float in [0.0, 4.0, 8.0, drum_top_y]:
			_add_mesh_box(seg, "Cornice_%d" % int(cy), Vector3(-wall_t * 0.5 - 0.12, cy, 0.0), Vector3(0.28, 0.26, chord_w + 0.06), Vector3.ZERO, m_marble)

		# OccluderInstance3D anchored on non-portal blind outer drum segments
		var is_portal_face := (i == 0 or i == 3 or i == 5 or i == 6 or i == 7 or i == 9 or i == 12 or i == 15 or i == 18 or i == 21)
		if (not is_portal_face) and (i % 2 == 1):
			var occ := OccluderInstance3D.new()
			occ.name = "DrumBlindOccluder_%02d" % i
			var bocc := BoxOccluder3D.new()
			bocc.size = Vector3(0.90, 15.6, chord_w * 1.85)
			occ.occluder = bocc
			occ.position = Vector3(0.0, 4.0, 0.0)
			seg.add_child(occ)

# ── 2. Four Corner Triangular Spiral-Stair Tower Housings ─────────────────────

func _build_corner_stair_towers(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_marble: StandardMaterial3D,
	m_iron: StandardMaterial3D
) -> void:
	var towers := Node3D.new()
	towers.name = "CornerSpiralStairTowers_4"
	root.add_child(towers)

	# Fill the 4 spandrel corners between the 36x36m square lot ([-18..18]) and 34m circle (R=17m)
	var total_h := drum_top_y - base_y  # 16.0m
	var mid_y := (base_y + drum_top_y) * 0.5
	var corner_signs := [
		{"tag": "NW", "sx": -1.0, "sz": -1.0},
		{"tag": "NE", "sx": 1.0, "sz": -1.0},
		{"tag": "SW", "sx": -1.0, "sz": 1.0},
		{"tag": "SE", "sx": 1.0, "sz": 1.0},
	]
	for cs in corner_signs:
		var tag: String = cs["tag"]
		var sx: float = cs["sx"]
		var sz: float = cs["sz"]
		var tn := Node3D.new()
		tn.name = "CornerTower_%s" % tag
		towers.add_child(tn)

		# Outer square corner masonry walls enclosing the hidden spiral-stair shaft
		_add_solid_box(tn, "TowerWallX_%s" % tag, Vector3(sx * 17.5, mid_y, sz * 14.5), Vector3(1.0, total_h, 7.0), m_stone)
		_add_solid_box(tn, "TowerWallZ_%s" % tag, Vector3(sx * 14.5, mid_y, sz * 17.5), Vector3(7.0, total_h, 1.0), m_stone)
		# Closing walls from the end of each outer wall to the drum, so the stair pocket is sealed against the
		# open spandrel outside the 34m circle; their tower-side faces stand 0.6m clear of the stair's outer edge
		# (r = 3.0m about the tower axis) so no capsule can wedge between ramp edge and wall
		_add_solid_box(tn, "TowerCapA_%s" % tag, Vector3(sx * 15.5, mid_y, sz * 10.1), Vector3(5.0, total_h, 1.0), m_stone)
		_add_solid_box(tn, "TowerCapB_%s" % tag, Vector3(sx * 10.1, mid_y, sz * 15.5), Vector3(1.0, total_h, 5.0), m_stone)
		_add_mesh_box(tn, "TowerCoping_%s" % tag, Vector3(sx * 15.2, drum_top_y + 0.22, sz * 15.2), Vector3(5.6, 0.44, 5.6), Vector3.ZERO, m_marble)
		_add_mesh_cyl(tn, "TowerCoreNewel_%s" % tag, Vector3(sx * 15.2, mid_y, sz * 15.2), 0.36, total_h, Vector3.ZERO, m_iron, 10)

		# Occluder anchoring corner tower solid mass
		var occ := OccluderInstance3D.new()
		occ.name = "CornerTowerOccluder_%s" % tag
		var bocc := BoxOccluder3D.new()
		bocc.size = Vector3(4.6, total_h - 0.6, 4.6)
		occ.occluder = bocc
		occ.position = Vector3(sx * 15.4, mid_y, sz * 15.4)
		tn.add_child(occ)

# ── 3. Radial Wedge Bookshelf Transition Blocks at Cardinal Portals ───────────

func _build_radial_bookshelf_transitions(
	root: Node3D,
	m_walnut: StandardMaterial3D,
	m_stone: StandardMaterial3D,
	m_marble: StandardMaterial3D
) -> void:
	var trans := Node3D.new()
	trans.name = "RadialBookshelfTransitions"
	root.add_child(trans)

	# Wedge transition cheeks squaring the circular drum to orthogonal N/S/E/W corridors
	var p_specs := [
		{"tag": "South", "pos": Vector3(0.0, 0.0, 17.2), "rot_y": 0.0, "half_w": 6.2},
		{"tag": "North", "pos": Vector3(0.0, 0.0, -17.2), "rot_y": PI, "half_w": 3.4},
		{"tag": "East", "pos": Vector3(17.2, 0.0, 0.0), "rot_y": PI * 0.5, "half_w": 3.4},
		{"tag": "West", "pos": Vector3(-17.2, 0.0, 0.0), "rot_y": -PI * 0.5, "half_w": 3.4},
	]
	for ps in p_specs:
		var tag: String = ps["tag"]
		var hw: float = ps["half_w"]
		var pn := Node3D.new()
		pn.name = "PortalWedge_%s" % tag
		pn.position = ps["pos"]
		pn.rotation = Vector3(0.0, float(ps["rot_y"]), 0.0)
		trans.add_child(pn)
		for side: float in [-1.0, 1.0]:
			var s_tag := "L" if side < 0.0 else "R"
			_add_solid_box(pn, "WedgeBlock_%s_%s" % [tag, s_tag], Vector3(side * (hw + 0.6), 4.0, 0.0), Vector3(1.2, 16.0, 1.8), m_stone)
			_add_mesh_box(pn, "WedgeShelf_%s_%s" % [tag, s_tag], Vector3(side * (hw + 0.02), 4.0, -0.75), Vector3(0.32, 11.4, 0.90), Vector3.ZERO, m_walnut)
			_add_mesh_box(pn, "WedgeCap_%s_%s" % [tag, s_tag], Vector3(side * (hw + 0.6), 12.15, 0.0), Vector3(1.36, 0.30, 1.96), Vector3.ZERO, m_marble)

# ── 4. 20-Rib Cast-Iron Radial Dome (y=12..22.6m, R=16m -> D16 R=8m Oculus) ──

func _build_20rib_cast_iron_dome(
	root: Node3D,
	m_iron: StandardMaterial3D,
	m_marble: StandardMaterial3D,
	m_glass: StandardMaterial3D,
	m_brass: StandardMaterial3D
) -> void:
	var dome := Node3D.new()
	dome.name = "CastIronRadialDome_20Ribs"
	root.add_child(dome)

	var rib_count := 20
	var r_base := inner_radius  # 16.0m
	var r_oculus := 8.0  # D16 AP_Oculus collar
	var dome_rise := dome_top_y - drum_top_y  # 10.6m
	var segs := 6

	# Base drum ring beam at y = 12.0m (R = 16.0m)
	var base_ch := 2.0 * r_base * sin(PI / float(rib_count)) + 0.10
	for i in rib_count:
		var ang := (float(i) + 0.5) * TAU / float(rib_count)
		_add_mesh_box(dome, "DrumRingBeam_%02d" % i, Vector3(cos(ang) * r_base, drum_top_y + 0.25, sin(ang) * r_base), Vector3(0.65, 0.55, base_ch), Vector3(0.0, -ang, 0.0), m_iron)

	# 20 Segmented Curved Cast-Iron Radial Ribs
	for i in rib_count:
		var ang := float(i) * TAU / float(rib_count)
		var rnode := Node3D.new()
		rnode.name = "CastIronRib_%02d" % i
		rnode.rotation = Vector3(0.0, -ang, 0.0)
		dome.add_child(rnode)

		for s in segs:
			var t0 := float(s) / float(segs)
			var t1 := float(s + 1) / float(segs)
			var p0 := _dome_pt(t0, r_base, r_oculus, dome_rise)
			var p1 := _dome_pt(t1, r_base, r_oculus, dome_rise)
			var mid := (p0 + p1) * 0.5
			var delta := p1 - p0
			var pitch := atan2(delta.y, -delta.x)
			_add_mesh_box(rnode, "RibWeb_%d" % s, Vector3(mid.x, mid.y, 0.0), Vector3(delta.length() + 0.12, 0.44, 0.24), Vector3(0.0, 0.0, -pitch), m_iron)
			_add_mesh_box(rnode, "RibFlange_%d" % s, Vector3(mid.x - 0.14, mid.y - 0.14, 0.0), Vector3(delta.length() + 0.10, 0.12, 0.42), Vector3(0.0, 0.0, -pitch), m_iron)

	# 3 Concentric Purlin Rings + High Clerestory Glazed Band (strictly cast_shadow = OFF!)
	var purlin_ts: Array[float] = [0.22, 0.54, 0.84]
	for p_idx in purlin_ts.size():
		var pt := _dome_pt(purlin_ts[p_idx], r_base, r_oculus, dome_rise)
		var pr := pt.x
		var py := pt.y
		var pch := 2.0 * pr * sin(PI / float(rib_count)) + 0.08
		for i in rib_count:
			var ang := (float(i) + 0.5) * TAU / float(rib_count)
			_add_mesh_box(dome, "Purlin_T%d_%02d" % [p_idx, i], Vector3(cos(ang) * pr, py, sin(ang) * pr), Vector3(0.28, 0.26, pch), Vector3(0.0, -ang, 0.0), m_iron)

	# Glazed clerestory band between tier 0 and tier 2 (Variant C shatters 6 panes!)
	var g_p0 := _dome_pt(0.24, r_base, r_oculus, dome_rise)
	var g_p1 := _dome_pt(0.82, r_base, r_oculus, dome_rise)
	var g_mid := (g_p0 + g_p1) * 0.5
	var g_delta := g_p1 - g_p0
	var g_pitch := atan2(g_delta.y, -g_delta.x)
	var g_chord := 2.0 * g_mid.x * sin(PI / float(rib_count))
	for i in rib_count:
		var ang := (float(i) + 0.5) * TAU / float(rib_count)
		# Variant C: shatter/omit 6 panes around resonance nodes
		var is_shattered := (variant_mode == 2) and (i % 3 == 0)
		if is_shattered:
			# Jagged cast-iron frame stub marking shattered skylight bay
			_add_mesh_box(dome, "ShatteredFrameStub_%02d" % i, Vector3(cos(ang) * g_mid.x, g_mid.y, sin(ang) * g_mid.x), Vector3(0.14, 0.14, g_chord * 0.45), Vector3(0.0, -ang, -g_pitch), m_iron)
		else:
			var gl := _add_mesh_box(dome, "DomeClerestoryGlass_%02d" % i, Vector3(cos(ang) * (g_mid.x + 0.14), g_mid.y + 0.10, sin(ang) * (g_mid.x + 0.14)), Vector3(g_delta.length(), 0.08, g_chord * 0.94), Vector3(0.0, -ang, -g_pitch), m_glass)
			gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Top D16 (R=8.0m) Open Oculus Collar Ring Beam (AP_Oculus) at y = 22.6m
	var oc_ch := 2.0 * r_oculus * sin(PI / float(rib_count)) + 0.08
	for i in rib_count:
		var ang := (float(i) + 0.5) * TAU / float(rib_count)
		var pos := Vector3(cos(ang) * r_oculus, dome_top_y, sin(ang) * r_oculus)
		_add_mesh_box(dome, "OculusRingBeam_%02d" % i, pos, Vector3(0.58, 0.52, oc_ch), Vector3(0.0, -ang, 0.0), m_iron)
		_add_mesh_box(dome, "OculusMarbleTrim_%02d" % i, pos + Vector3(0.0, -0.30, 0.0), Vector3(0.68, 0.14, oc_ch), Vector3(0.0, -ang, 0.0), m_marble)
		if i % 5 == 0:
			_add_mesh_cyl(dome, "OculusBrassFinial_%02d" % i, pos + Vector3(0.0, -0.46, 0.0), 0.18, 0.24, Vector3.ZERO, m_brass, 10)

func _dome_pt(t: float, r_base: float, r_oculus: float, dome_rise: float) -> Vector2:
	var a := lerpf(0.0, PI * 0.44, t)
	var r := lerpf(r_base, r_oculus, t)
	var y := drum_top_y + (sin(a) / sin(PI * 0.44)) * dome_rise
	return Vector2(r, y)

# ── 5. Four Ceiling Amber Lightguides Pointing Toward F10 / F12 ───────────────

func _build_four_amber_lightguides(
	root: Node3D,
	m_brass: StandardMaterial3D,
	m_guide_on: StandardMaterial3D,
	m_guide_off: StandardMaterial3D
) -> void:
	var guides := Node3D.new()
	guides.name = "CeilingAmberLightguides_4"
	root.add_child(guides)

	var active := (variant_mode == 1)
	var g_mat := m_guide_on if active else m_guide_off
	var dirs := [
		{"tag": "ToF10_East", "ang": 0.0},
		{"tag": "ToF12_North", "ang": -PI * 0.5},
		{"tag": "ToF08_West", "ang": PI},
		{"tag": "ToNave_South", "ang": PI * 0.5},
	]
	for d in dirs:
		var tag: String = d["tag"]
		var ang: float = d["ang"]
		var gn := Node3D.new()
		gn.name = "AmberGuide_%s" % tag
		gn.rotation = Vector3(0.0, -ang, 0.0)
		guides.add_child(gn)
		# Suspended amber optical conduit running radially from oculus ring (r=8m) to drum cornice (r=15.6m)
		_add_mesh_cyl(gn, "OpticalTube_%s" % tag, Vector3(11.8, 20.6, 0.0), 0.16, 7.6, Vector3(0.0, 0.0, PI * 0.5 + 0.18), g_mat, 10)
		for bx: float in [9.2, 11.8, 14.4]:
			_add_mesh_box(gn, "BrassHanger_%s_%d" % [tag, int(bx)], Vector3(bx, 21.1, 0.0), Vector3(0.18, 0.85, 0.24), Vector3.ZERO, m_brass)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.set_meta(GENERATED_META, true)
	g.name = group_name
	add_child(g)
	return g

func _add_solid_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat_res: Material) -> Node3D:
	var mi := _add_mesh_box(parent, node_name, pos, sz, Vector3.ZERO, mat_res)
	var sb := StaticBody3D.new()
	sb.name = node_name + "_Body"
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	mi.add_child(sb)
	return mi

func _add_mesh_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, rot: Vector3, mat_res: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi

func _add_mesh_cyl(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, rot: Vector3, mat_res: Material, segs: int = 12) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = segs
	mi.mesh = c
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi
