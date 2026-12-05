@tool
class_name F01RotundaDrumComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F01 · 叶凯士整层液压升降大厅（S10-07）16 边形 1900 砖石圆柱鼓筒复合构件：
## - 内径 12.6m / 外径 13.8m（厚 1.2m），高 16.0m（E-1=-4.0m 至 E3=+12.0m），圆心 (14, 0, 14)
## - 北(E0)/南(E1)/东(E2)/西(E-1) 真实门洞开口与切石拱券过梁，其余 12 面内凹拱形壁龛砖墙，全带 StaticBody3D 碰撞体
## - 16 根贴壁半圆砖石壁柱 + E0/E1/E2/E3 四道环绕切石腰线/檐口环
## - E-1 底坑实心圆底（半径 13.6m，厚 0.6m 带碰撞体）+ 底坑环形排水沟缘

const F01Mats := preload("res://levels/liminal_64/batch_01/f01/F01Materials.gd")

@export_group("Rotunda Drum Geometry")
@export var drum_center: Vector3 = Vector3(14.0, 0.0, 14.0):
	set(v):
		drum_center = v
		shape_changed()
@export_range(8.0, 20.0, 0.1) var inner_radius: float = 12.6:
	set(v):
		inner_radius = maxf(8.0, v)
		shape_changed()
@export_range(9.0, 22.0, 0.1) var outer_radius: float = 13.8:
	set(v):
		outer_radius = maxf(inner_radius + 0.5, v)
		shape_changed()
@export var base_y: float = -4.0:
	set(v):
		base_y = v
		shape_changed()
@export var top_y: float = 12.0:
	set(v):
		top_y = maxf(base_y + 4.0, v)
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [drum_center, inner_radius, outer_radius, base_y, top_y]

func plan_outline() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 16:
		var ang := (float(i) + 0.5) * TAU / 16.0
		pts.append(to_plan(Vector3(
			drum_center.x + cos(ang) * outer_radius,
			0.0,
			drum_center.z + sin(ang) * outer_radius
		)))
	return pts

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_brick := F01Mats.dark_brick()
	var m_stone := F01Mats.granite_coping()
	var m_iron := F01Mats.cast_iron()
	var m_brass := F01Mats.polished_brass()
	var m_deck := F01Mats.steel_deck()

	var root := _make_group("RotundaDrumRoot")
	root.position = Vector3(drum_center.x, 0.0, drum_center.z)

	_build_drum_walls(root, m_brick, m_stone, m_iron, m_brass)
	_build_pilasters(root, m_brick, m_stone, m_iron)
	_build_cornice_rings(root, m_stone, m_iron)
	_build_pit_floor_and_drain(root, m_brick, m_stone, m_iron, m_deck)

# ── 1. 16-sided Masonry Drum Walls (4 true portals + 12 recessed arched niches)

func _build_drum_walls(
	root: Node3D,
	m_brick: StandardMaterial3D,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D
) -> void:
	var walls_group := Node3D.new()
	walls_group.name = "DrumWalls_16"
	root.add_child(walls_group)

	var side_count := 16
	var wall_t := maxf(0.8, outer_radius - inner_radius)
	var r_mid := (inner_radius + outer_radius) * 0.5
	var chord_w := 2.0 * outer_radius * sin(PI / float(side_count)) + 0.08
	var total_h := top_y - base_y

	# Portal specifications keyed by 16-gon face index:
	# i=0 (+X East, x≈27.2): E2 (+8m) gallery portal
	# i=4 (+Z South, z≈27.2): E1 (+4m) gallery portal
	# i=8 (-X West, x≈0.8): E-1 (-4m) pump room door
	# i=12 (-Z North, z≈0.8): E0 (0m) main nave portal
	var portals := {
		0: {"tag": "East_E2", "y0": 8.0, "h": 3.6, "w": 3.6},
		4: {"tag": "South_E1", "y0": 4.0, "h": 3.6, "w": 3.6},
		8: {"tag": "West_Em1", "y0": -4.0, "h": 3.2, "w": 2.4},
		12: {"tag": "North_E0", "y0": 0.0, "h": 4.8, "w": 4.0},
	}

	for i in side_count:
		var ang := float(i) * TAU / float(side_count)
		var seg := Node3D.new()
		seg.name = "DrumSeg_%02d" % i
		seg.position = Vector3(cos(ang) * r_mid, 0.0, sin(ang) * r_mid)
		# Local +X points radially outward, local +Z runs tangentially along the face
		seg.rotation = Vector3(0.0, -ang, 0.0)
		walls_group.add_child(seg)

		if portals.has(i):
			var spec: Dictionary = portals[i]
			_build_portal_segment(seg, spec, chord_w, wall_t, total_h, m_brick, m_stone, m_iron, m_brass)
		else:
			_build_niche_segment(seg, i, chord_w, wall_t, total_h, m_brick, m_stone, m_iron)

func _build_portal_segment(
	seg: Node3D,
	spec: Dictionary,
	chord_w: float,
	wall_t: float,
	_total_h: float,
	m_brick: StandardMaterial3D,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D
) -> void:
	var tag: String = spec["tag"]
	var door_y0: float = spec["y0"]
	var door_h: float = spec["h"]
	var door_y1: float = minf(top_y - 0.6, door_y0 + door_h)
	var door_w: float = minf(chord_w - 0.9, float(spec["w"]))
	var jamb_w := (chord_w - door_w) * 0.5

	# 1) Wall below sill (if portal is elevated above base_y)
	if door_y0 > base_y + 0.05:
		var low_h := door_y0 - base_y
		_add_solid_box(seg, "PortalBelow_%s" % tag, Vector3(0.0, base_y + low_h * 0.5, 0.0), Vector3(wall_t, low_h, chord_w), m_brick)

	# 2) Left & right jamb masonry piers flanking the opening
	var mid_y := (door_y0 + door_y1) * 0.5
	var open_h := door_y1 - door_y0
	var jamb_z := (door_w + jamb_w) * 0.5
	_add_solid_box(seg, "PortalJambL_%s" % tag, Vector3(0.0, mid_y, -jamb_z), Vector3(wall_t, open_h, jamb_w), m_brick)
	_add_solid_box(seg, "PortalJambR_%s" % tag, Vector3(0.0, mid_y, jamb_z), Vector3(wall_t, open_h, jamb_w), m_brick)

	# 3) Wall above arch lintel up to top_y
	if top_y > door_y1 + 0.05:
		var hi_h := top_y - door_y1
		_add_solid_box(seg, "PortalAbove_%s" % tag, Vector3(0.0, door_y1 + hi_h * 0.5, 0.0), Vector3(wall_t, hi_h, chord_w), m_brick)

	# 4) Dressed granite stone arch voussoirs, keystone, jamb trims & threshold sill
	_add_mesh_box(seg, "ThresholdSill_%s" % tag, Vector3(0.0, door_y0 - 0.12, 0.0), Vector3(wall_t + 0.24, 0.24, door_w + 0.52), Vector3.ZERO, m_stone)
	_add_mesh_box(seg, "JambStoneL_%s" % tag, Vector3(0.0, mid_y, -(door_w * 0.5 + 0.14)), Vector3(wall_t + 0.18, open_h, 0.28), Vector3.ZERO, m_stone)
	_add_mesh_box(seg, "JambStoneR_%s" % tag, Vector3(0.0, mid_y, door_w * 0.5 + 0.14), Vector3(wall_t + 0.18, open_h, 0.28), Vector3.ZERO, m_stone)
	_add_mesh_box(seg, "ArchLintelBand_%s" % tag, Vector3(0.0, door_y1 + 0.22, 0.0), Vector3(wall_t + 0.22, 0.44, door_w + 0.64), Vector3.ZERO, m_stone)

	# 7 stepped stone arch voussoirs + projecting central keystone
	var arch_r := door_w * 0.5
	var arch_spring_y := door_y1 - 0.18
	for v_idx in 7:
		var frac := float(v_idx) / 6.0
		var a := lerpf(-0.95, 0.95, frac)
		var vz := sin(a) * arch_r
		var vy := arch_spring_y + cos(a) * 0.42
		var is_key := v_idx == 3
		var v_sz := Vector3(wall_t + (0.34 if is_key else 0.24), 0.52 if is_key else 0.36, 0.38 if is_key else 0.32)
		_add_mesh_box(seg, "Voussoir_%s_%d" % [tag, v_idx], Vector3(0.0, vy, vz), v_sz, Vector3(-a * 0.45, 0.0, 0.0), m_stone)

	# Cast-iron portal tie-bar + brass elevation plaque above keystone
	_add_mesh_box(seg, "IronTieBar_%s" % tag, Vector3(-wall_t * 0.5 - 0.06, door_y1 + 0.55, 0.0), Vector3(0.10, 0.12, door_w + 0.5), Vector3.ZERO, m_iron)
	_add_mesh_box(seg, "BrassPortalPlaque_%s" % tag, Vector3(-wall_t * 0.5 - 0.10, door_y1 + 0.78, 0.0), Vector3(0.06, 0.24, 0.72), Vector3.ZERO, m_brass)

func _build_niche_segment(
	seg: Node3D,
	seg_idx: int,
	chord_w: float,
	wall_t: float,
	total_h: float,
	m_brick: StandardMaterial3D,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D
) -> void:
	# Outer solid backing brick shell (0.76m thick) with full StaticBody3D collision
	var back_t := maxf(0.65, wall_t * 0.64)
	var niche_d := wall_t - back_t
	var back_x := niche_d * 0.5
	var mid_y := (base_y + top_y) * 0.5
	_add_solid_box(seg, "NicheBacking_%02d" % seg_idx, Vector3(back_x, mid_y, 0.0), Vector3(back_t, total_h, chord_w), m_brick)

	# Inner projecting masonry piers framing the recessed arched bays on E0 (0..4m) and E1 (4..8m)
	var inner_x := -(wall_t * 0.5 - niche_d * 0.5)
	var niche_w := chord_w * 0.54
	var side_w := (chord_w - niche_w) * 0.5
	var side_z := (niche_w + side_w) * 0.5

	# Continuous inner side piers + collision
	_add_solid_box(seg, "NichePierL_%02d" % seg_idx, Vector3(inner_x, mid_y, -side_z), Vector3(niche_d, total_h, side_w), m_brick)
	_add_solid_box(seg, "NichePierR_%02d" % seg_idx, Vector3(inner_x, mid_y, side_z), Vector3(niche_d, total_h, side_w), m_brick)

	# Solid spandrel infill on E-1 (-4..0m) and E2 (+8..+12m) so recessed arched niches sit cleanly at E0 & E1
	_add_solid_box(seg, "NicheBaseWall_%02d" % seg_idx, Vector3(inner_x, -2.0, 0.0), Vector3(niche_d, 4.0, niche_w), m_brick)
	_add_solid_box(seg, "NicheUpperWall_%02d" % seg_idx, Vector3(inner_x, 10.0, 0.0), Vector3(niche_d, 4.0, niche_w), m_brick)
	# Mid spandrel band separating E0 niche from E1 niche
	_add_mesh_box(seg, "NicheMidSpandrel_%02d" % seg_idx, Vector3(inner_x, 3.85, 0.0), Vector3(niche_d + 0.06, 0.85, niche_w + 0.16), Vector3.ZERO, m_brick)

	# Arched stone heads & sills inside E0 (y=0..3.4) and E1 (y=4.3..7.6) blind niches
	for tier_y: float in [0.0, 4.25]:
		var head_y := tier_y + 3.15
		_add_mesh_box(seg, "NicheSill_%02d_%d" % [seg_idx, int(tier_y)], Vector3(inner_x - 0.06, tier_y + 0.14, 0.0), Vector3(niche_d + 0.16, 0.22, niche_w + 0.24), Vector3.ZERO, m_stone)
		_add_mesh_box(seg, "NicheArchHead_%02d_%d" % [seg_idx, int(tier_y)], Vector3(inner_x - 0.04, head_y, 0.0), Vector3(niche_d + 0.12, 0.34, niche_w + 0.20), Vector3.ZERO, m_stone)
		_add_mesh_box(seg, "NicheKeystone_%02d_%d" % [seg_idx, int(tier_y)], Vector3(inner_x - 0.10, head_y + 0.06, 0.0), Vector3(niche_d + 0.22, 0.48, 0.34), Vector3.ZERO, m_stone)
		# Cast-iron decorative sconce/tie medallion in niche recess
		_add_mesh_box(seg, "NicheTiePlate_%02d_%d" % [seg_idx, int(tier_y)], Vector3(back_x - back_t * 0.5 - 0.04, tier_y + 1.85, 0.0), Vector3(0.08, 0.38, 0.38), Vector3.ZERO, m_iron)

# ── 2. 16 Engaged Half-Round Masonry Pilasters ────────────────────────────────

func _build_pilasters(
	root: Node3D,
	m_brick: StandardMaterial3D,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D
) -> void:
	var pil_group := Node3D.new()
	pil_group.name = "EngagedPilasters_16"
	root.add_child(pil_group)

	var total_h := top_y - base_y
	var mid_y := (base_y + top_y) * 0.5
	var r_pil := inner_radius + 0.06

	for i in 16:
		var ang := (float(i) + 0.5) * TAU / 16.0
		var pnode := Node3D.new()
		pnode.name = "Pilaster_%02d" % i
		pnode.position = Vector3(cos(ang) * r_pil, 0.0, sin(ang) * r_pil)
		pnode.rotation = Vector3(0.0, -ang, 0.0)
		pil_group.add_child(pnode)

		# Half-round engaged masonry shaft
		_add_mesh_cyl(pnode, "Shaft", Vector3(0.0, mid_y, 0.0), 0.42, total_h - 1.2, Vector3.ZERO, m_brick, 12)
		# Molded granite plinth base & cornice capital
		_add_mesh_box(pnode, "PlinthBase", Vector3(-0.08, base_y + 0.45, 0.0), Vector3(0.96, 0.90, 1.04), Vector3.ZERO, m_stone)
		_add_mesh_box(pnode, "CapitalCrown", Vector3(-0.10, top_y - 0.42, 0.0), Vector3(1.02, 0.84, 1.12), Vector3.ZERO, m_stone)
		# Cast-iron banding collars at E0, E1, E2
		for collar_y: float in [0.0, 4.0, 8.0]:
			_add_mesh_cyl(pnode, "IronCollar_%d" % int(collar_y), Vector3(0.0, collar_y, 0.0), 0.48, 0.16, Vector3.ZERO, m_iron, 12)

		# Collision volume for engaged pilaster
		var sb := StaticBody3D.new()
		sb.name = "PilasterCol"
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.84, total_h, 0.84)
		col.shape = bs
		col.position = Vector3(0.0, mid_y, 0.0)
		sb.add_child(col)
		pnode.add_child(sb)

# ── 3. Projecting Dressed-Stone Stringcourses / Cornice Rings (E0, E1, E2, E3)

func _build_cornice_rings(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D
) -> void:
	var rings_group := Node3D.new()
	rings_group.name = "StringcourseCorniceRings"
	root.add_child(rings_group)

	var side_count := 16
	var r_cornice := inner_radius - 0.12
	var chord_w := 2.0 * r_cornice * sin(PI / float(side_count)) + 0.14

	var elevations := [
		{"tag": "E0", "y": 0.0, "h": 0.34, "proj": 0.38},
		{"tag": "E1", "y": 4.0, "h": 0.34, "proj": 0.38},
		{"tag": "E2", "y": 8.0, "h": 0.36, "proj": 0.42},
		{"tag": "E3", "y": 11.75, "h": 0.52, "proj": 0.58},
	]

	for e in elevations:
		var tag: String = e["tag"]
		var ey: float = e["y"]
		var eh: float = e["h"]
		var proj: float = e["proj"]
		var ring := Node3D.new()
		ring.name = "CorniceRing_%s" % tag
		rings_group.add_child(ring)

		for i in side_count:
			var ang := float(i) * TAU / float(side_count)
			var pos := Vector3(cos(ang) * r_cornice, ey, sin(ang) * r_cornice)
			_add_mesh_box(ring, "StoneBand_%s_%02d" % [tag, i], pos, Vector3(proj, eh, chord_w), Vector3(0.0, -ang, 0.0), m_stone)
			if tag == "E3" or tag == "E1":
				var trim_pos := Vector3(cos(ang) * (r_cornice - proj * 0.45), ey - eh * 0.42, sin(ang) * (r_cornice - proj * 0.45))
				_add_mesh_box(ring, "IronTrim_%s_%02d" % [tag, i], trim_pos, Vector3(0.12, 0.10, chord_w), Vector3(0.0, -ang, 0.0), m_iron)

# ── 4. Solid Circular Sump Pit Floor (r=13.6m, t=0.6m) & Annular Drainage Curb

func _build_pit_floor_and_drain(
	root: Node3D,
	m_brick: StandardMaterial3D,
	m_stone: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_deck: StandardMaterial3D
) -> void:
	var pit_group := Node3D.new()
	pit_group.name = "SumpPitFloorAndDrain"
	root.add_child(pit_group)

	var pit_r := 13.6
	var slab_t := 0.6

	# Main solid circular sump floor (top surface at y = base_y = -4.0m)
	_add_mesh_cyl(pit_group, "SumpCircularFloorMesh", Vector3(0.0, base_y - slab_t * 0.5, 0.0), pit_r, slab_t, Vector3.ZERO, m_brick, 32)
	# Outer stone ring paving band on pit floor
	_add_mesh_cyl(pit_group, "SumpOuterWalkSurface", Vector3(0.0, base_y + 0.015, 0.0), 12.55, 0.03, Vector3.ZERO, m_deck, 32)

	# StaticBody3D + CylinderShape3D collision for solid circular sump floor
	var sb := StaticBody3D.new()
	sb.name = "SumpFloorCollision"
	var col := CollisionShape3D.new()
	col.name = "SumpFloorCylShape"
	var cshape := CylinderShape3D.new()
	cshape.radius = pit_r
	cshape.height = slab_t
	col.shape = cshape
	col.position = Vector3(0.0, base_y - slab_t * 0.5, 0.0)
	sb.add_child(col)
	pit_group.add_child(sb)

	# Annular drainage trench curb (16-segment granite inner/outer curb + cast-iron grating at r=10.6m)
	var drain_r := 10.6
	var drain_chord := 2.0 * drain_r * sin(PI / 16.0) + 0.06
	for i in 16:
		var ang := float(i) * TAU / 16.0
		var rot := Vector3(0.0, -ang, 0.0)
		var pos_in := Vector3(cos(ang) * (drain_r - 0.36), base_y + 0.09, sin(ang) * (drain_r - 0.36))
		var pos_out := Vector3(cos(ang) * (drain_r + 0.36), base_y + 0.09, sin(ang) * (drain_r + 0.36))
		var pos_grate := Vector3(cos(ang) * drain_r, base_y + 0.04, sin(ang) * drain_r)
		_add_mesh_box(pit_group, "DrainCurbIn_%02d" % i, pos_in, Vector3(0.24, 0.18, drain_chord), rot, m_stone)
		_add_mesh_box(pit_group, "DrainCurbOut_%02d" % i, pos_out, Vector3(0.24, 0.18, drain_chord), rot, m_stone)
		_add_mesh_box(pit_group, "DrainGrate_%02d" % i, pos_grate, Vector3(0.50, 0.08, drain_chord * 0.96), rot, m_iron)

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

func _add_mesh_cyl(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, rot: Vector3, mat_res: Material, segs: int = 16) -> MeshInstance3D:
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
