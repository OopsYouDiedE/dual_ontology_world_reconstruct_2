@tool
class_name F04BelgrandShaftComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F04 · 涡流跌水竖井（S05-05，16x28x16m）巴黎贝尔格朗式沉井与螺旋跌水内筒复合构件：
## 1) 16 边形防水沉井外壁（圆心 (8,0,8)，外径 8.0m / 内径 7.0m / 厚 1.0m，高 28m y=-4..+24m）：
##    16 根贴壁半圆壁柱、内环砖拱窗券、底部 1.0m 消力池实心底板（含 E-1 浅滩上岸斜台）、顶部铸铁井箅天窗盖，
##    并在 N E2、E E1、S E-1、W E0 留出真实拱门洞，全带 StaticBody3D 碰撞体。
## 2) 内径 4.0m（直径 8.0m）青砖跌水内筒 + 沿内壁盘旋下降的实心石砌螺旋水槽 + 4 圈内壁黄铜水位标线环
##    + 半透明螺旋跌水幕（cast_shadow = OFF）。

const F04Mats := preload("res://levels/liminal_64/batch_01/f04/F04Materials.gd")

@export_group("Belgrand Caisson Geometry")
@export var shaft_center: Vector3 = Vector3(8.0, 0.0, 8.0):
	set(v):
		shaft_center = v
		shape_changed()
@export_range(5.5, 12.0, 0.1) var outer_radius: float = 8.0:
	set(v):
		outer_radius = maxf(5.5, v)
		shape_changed()
@export_range(4.5, 11.0, 0.1) var inner_radius: float = 7.0:
	set(v):
		inner_radius = minf(outer_radius - 0.5, maxf(4.5, v))
		shape_changed()
@export_range(2.5, 5.0, 0.1) var drop_cylinder_radius: float = 4.0:
	set(v):
		drop_cylinder_radius = clampf(v, 2.5, inner_radius - 1.2)
		shape_changed()
@export var base_y: float = -4.0:
	set(v):
		base_y = v
		shape_changed()
@export var top_y: float = 24.0:
	set(v):
		top_y = maxf(base_y + 12.0, v)
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [shaft_center, outer_radius, inner_radius, drop_cylinder_radius, base_y, top_y]

func plan_outline() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 16:
		var ang := (float(i) + 0.5) * TAU / 16.0
		pts.append(to_plan(Vector3(
			shaft_center.x + cos(ang) * outer_radius,
			0.0,
			shaft_center.z + sin(ang) * outer_radius
		)))
	return pts

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_granite := F04Mats.wet_blue_granite()
	var m_brick := F04Mats.glazed_brick()
	var m_dry_stone := F04Mats.dry_bush_stone()
	var m_edge := F04Mats.light_granite_edge()
	var m_iron := F04Mats.verdigris_iron()
	var m_brass := F04Mats.polished_brass()
	var m_gauge := F04Mats.porcelain_gauge()
	var m_water := F04Mats.vortex_water()

	var root := _make_group("F04BelgrandShaftRoot")
	root.position = Vector3(shaft_center.x, 0.0, shaft_center.z)

	_build_outer_caisson_walls(root, m_granite, m_brick, m_edge, m_iron, m_brass)
	_build_outer_pilasters(root, m_granite, m_edge, m_iron)
	_build_stilling_basin_and_shoal(root, m_granite, m_dry_stone, m_edge, m_water)
	_build_top_cast_iron_grate(root, m_edge, m_iron)
	_build_inner_vortex_cylinder(root, m_brick, m_edge, m_granite, m_brass, m_gauge, m_water)

# ── 1. 16-Sided Waterproof Caisson Outer Wall (r=7.0..8.0m, y=-4..+24m) ───────

func _build_outer_caisson_walls(
	root: Node3D,
	m_granite: StandardMaterial3D,
	m_brick: StandardMaterial3D,
	m_edge: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D
) -> void:
	var wg := Node3D.new()
	wg.name = "OuterCaissonWalls_16"
	root.add_child(wg)

	var side_count := 16
	var wall_t := maxf(0.8, outer_radius - inner_radius)
	var r_mid := (inner_radius + outer_radius) * 0.5
	var chord_w := 2.0 * outer_radius * sin(PI / float(side_count)) + 0.10
	var total_h := top_y - base_y

	# 4 true arched portals:
	# i=0 (East +X): E1 (+4m) gallery arch
	# i=4 (South +Z): E-1 (-4m) nave outflow arch
	# i=8 (West -X): E0 (0m) service door arch
	# i=12 (North -Z): E2 (+8m) intake arch
	var portals := {
		0: {"tag": "East_E1", "y0": 4.0, "h": 3.6, "w": 2.3},
		4: {"tag": "South_Em1", "y0": -4.0, "h": 3.6, "w": 2.4},
		8: {"tag": "West_E0", "y0": 0.0, "h": 3.2, "w": 2.1},
		12: {"tag": "North_E2", "y0": 8.0, "h": 3.8, "w": 2.4},
	}

	for i in side_count:
		var ang := float(i) * TAU / float(side_count)
		var seg := Node3D.new()
		seg.name = "CaissonFace_%02d" % i
		seg.position = Vector3(cos(ang) * r_mid, 0.0, sin(ang) * r_mid)
		seg.rotation = Vector3(0.0, -ang, 0.0)
		wg.add_child(seg)

		if portals.has(i):
			var spec: Dictionary = portals[i]
			_build_caisson_portal(seg, spec, chord_w, wall_t, m_granite, m_edge, m_iron, m_brass)
		else:
			_build_caisson_arched_bay(seg, i, chord_w, wall_t, total_h, m_granite, m_brick, m_edge)

func _build_caisson_portal(
	seg: Node3D,
	spec: Dictionary,
	chord_w: float,
	wall_t: float,
	m_granite: StandardMaterial3D,
	m_edge: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D
) -> void:
	var tag: String = spec["tag"]
	var dy0: float = spec["y0"]
	var dh: float = spec["h"]
	var dy1: float = minf(top_y - 0.6, dy0 + dh)
	var dw: float = minf(chord_w - 0.6, float(spec["w"]))
	var jamb_w := (chord_w - dw) * 0.5

	if dy0 > base_y + 0.05:
		var bh := dy0 - base_y
		_add_solid_box(seg, "PortalBelow_%s" % tag, Vector3(0.0, base_y + bh * 0.5, 0.0), Vector3(wall_t, bh, chord_w), m_granite)
	var open_h := dy1 - dy0
	var mid_y := (dy0 + dy1) * 0.5
	var jz := (dw + jamb_w) * 0.5
	_add_solid_box(seg, "PortalJambL_%s" % tag, Vector3(0.0, mid_y, -jz), Vector3(wall_t, open_h, jamb_w), m_granite)
	_add_solid_box(seg, "PortalJambR_%s" % tag, Vector3(0.0, mid_y, jz), Vector3(wall_t, open_h, jamb_w), m_granite)
	if top_y > dy1 + 0.05:
		var th := top_y - dy1
		_add_solid_box(seg, "PortalAbove_%s" % tag, Vector3(0.0, dy1 + th * 0.5, 0.0), Vector3(wall_t, th, chord_w), m_granite)

	# Dressed light-granite threshold, jambs & 5-voussoir stone arch
	_add_mesh_box(seg, "PortalSill_%s" % tag, Vector3(0.0, dy0 - 0.10, 0.0), Vector3(wall_t + 0.22, 0.20, dw + 0.40), Vector3.ZERO, m_edge)
	_add_mesh_box(seg, "PortalTrimL_%s" % tag, Vector3(0.0, mid_y, -(dw * 0.5 + 0.10)), Vector3(wall_t + 0.16, open_h, 0.20), Vector3.ZERO, m_edge)
	_add_mesh_box(seg, "PortalTrimR_%s" % tag, Vector3(0.0, mid_y, dw * 0.5 + 0.10), Vector3(wall_t + 0.16, open_h, 0.20), Vector3.ZERO, m_edge)
	var arch_r := dw * 0.5
	for v in 5:
		var a := lerpf(-0.90, 0.90, float(v) / 4.0)
		var is_key := (v == 2)
		_add_mesh_box(
			seg,
			"PortalVoussoir_%s_%d" % [tag, v],
			Vector3(0.0, dy1 - 0.10 + cos(a) * 0.34, sin(a) * arch_r),
			Vector3(wall_t + (0.30 if is_key else 0.20), 0.44 if is_key else 0.30, 0.30),
			Vector3(-a * 0.45, 0.0, 0.0),
			m_edge
		)
	_add_mesh_box(seg, "PortalIronTie_%s" % tag, Vector3(-wall_t * 0.5 - 0.06, dy1 + 0.46, 0.0), Vector3(0.08, 0.10, dw + 0.36), Vector3.ZERO, m_iron)
	_add_mesh_box(seg, "PortalBrassTag_%s" % tag, Vector3(-wall_t * 0.5 - 0.08, dy1 + 0.68, 0.0), Vector3(0.05, 0.20, 0.56), Vector3.ZERO, m_brass)

func _build_caisson_arched_bay(
	seg: Node3D,
	seg_idx: int,
	chord_w: float,
	wall_t: float,
	total_h: float,
	m_granite: StandardMaterial3D,
	m_brick: StandardMaterial3D,
	m_edge: StandardMaterial3D
) -> void:
	var mid_y := (base_y + top_y) * 0.5
	# Full 1.0m waterproof caisson wall with StaticBody3D collision
	_add_solid_box(seg, "CaissonWall_%02d" % seg_idx, Vector3(0.0, mid_y, 0.0), Vector3(wall_t, total_h, chord_w), m_granite)
	# Inner ring brick arch window niches (blind relieving arches at E0, E1, E2, +12m, +16m)
	var in_x := -wall_t * 0.5 - 0.08
	for ny: float in [0.0, 4.0, 8.0, 12.0, 16.0]:
		_add_mesh_box(seg, "ArchHead_%02d_%d" % [seg_idx, int(ny)], Vector3(in_x, ny + 3.05, 0.0), Vector3(0.18, 0.32, chord_w * 0.64), Vector3.ZERO, m_brick)
		_add_mesh_box(seg, "ArchSill_%02d_%d" % [seg_idx, int(ny)], Vector3(in_x, ny + 0.18, 0.0), Vector3(0.20, 0.18, chord_w * 0.68), Vector3.ZERO, m_edge)
		_add_mesh_box(seg, "ArchPierL_%02d_%d" % [seg_idx, int(ny)], Vector3(in_x, ny + 1.60, -chord_w * 0.30), Vector3(0.16, 2.70, 0.22), Vector3.ZERO, m_brick)
		_add_mesh_box(seg, "ArchPierR_%02d_%d" % [seg_idx, int(ny)], Vector3(in_x, ny + 1.60, chord_w * 0.30), Vector3(0.16, 2.70, 0.22), Vector3.ZERO, m_brick)

# ── 2. 16 Engaged Half-Round Masonry Pilasters ────────────────────────────────

func _build_outer_pilasters(
	root: Node3D,
	m_granite: StandardMaterial3D,
	m_edge: StandardMaterial3D,
	m_iron: StandardMaterial3D
) -> void:
	var pg := Node3D.new()
	pg.name = "OuterPilasters_16"
	root.add_child(pg)

	var total_h := top_y - base_y
	var mid_y := (base_y + top_y) * 0.5
	var r_pil := inner_radius + 0.06

	for i in 16:
		var ang := (float(i) + 0.5) * TAU / 16.0
		var pn := Node3D.new()
		pn.name = "Pilaster_%02d" % i
		pn.position = Vector3(cos(ang) * r_pil, 0.0, sin(ang) * r_pil)
		pn.rotation = Vector3(0.0, -ang, 0.0)
		pg.add_child(pn)

		_add_mesh_cyl(pn, "Shaft", Vector3(0.0, mid_y, 0.0), 0.34, total_h - 1.0, Vector3.ZERO, m_granite, 12)
		_add_mesh_box(pn, "BasePlinth", Vector3(-0.06, base_y + 0.45, 0.0), Vector3(0.76, 0.90, 0.80), Vector3.ZERO, m_edge)
		_add_mesh_box(pn, "Capital", Vector3(-0.08, top_y - 0.40, 0.0), Vector3(0.82, 0.80, 0.86), Vector3.ZERO, m_edge)
		for cy: float in [0.0, 4.0, 8.0, 12.0, 16.0, 20.0]:
			_add_mesh_cyl(pn, "IronBand_%d" % int(cy), Vector3(0.0, cy, 0.0), 0.39, 0.14, Vector3.ZERO, m_iron, 12)

		var sb := StaticBody3D.new()
		sb.name = "PilasterCol"
		var col := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.66, total_h, 0.66)
		col.shape = bs
		col.position = Vector3(0.0, mid_y, 0.0)
		sb.add_child(col)
		pn.add_child(sb)

# ── 3. 1.0m Solid Stilling Basin Floor + E-1 Shoal Exit Ramp ──────────────────

func _build_stilling_basin_and_shoal(
	root: Node3D,
	m_granite: StandardMaterial3D,
	m_dry_stone: StandardMaterial3D,
	m_edge: StandardMaterial3D,
	m_water: StandardMaterial3D
) -> void:
	var basin := Node3D.new()
	basin.name = "StillingBasinFloor"
	root.add_child(basin)

	# 1.0m solid concrete/granite stilling basin floor slab (y: -5.0 .. -4.0)
	_add_mesh_cyl(basin, "BasinSolidSlab", Vector3(0.0, base_y - 0.50, 0.0), outer_radius, 1.0, Vector3.ZERO, m_granite, 32)
	# Outer dry non-slip bush-stone perimeter apron (r: 4.5..7.0m, raised +0.35m above shallow pool)
	for i in 16:
		var ang := float(i) * TAU / 16.0
		var r_apron := 5.75
		var chord := 2.0 * r_apron * sin(PI / 16.0) + 0.18
		var pos := Vector3(cos(ang) * r_apron, base_y + 0.18, sin(ang) * r_apron)
		_add_solid_box_rot(basin, "DryApronSeg_%02d" % i, pos, Vector3(2.50, 0.36, chord), Vector3(0.0, -ang, 0.0), m_dry_stone)

	# StaticBody3D + CylinderShape3D for the 1.0m solid stilling basin floor
	var sb := StaticBody3D.new()
	sb.name = "BasinFloorCollision"
	var col := CollisionShape3D.new()
	var cshape := CylinderShape3D.new()
	cshape.radius = outer_radius
	cshape.height = 1.0
	col.shape = cshape
	col.position = Vector3(0.0, base_y - 0.50, 0.0)
	sb.add_child(col)
	basin.add_child(sb)

	# E-1 Shallow Shoal Exit Ramp (SW quadrant, gentle <= 16 deg stone slope out of central pool to outer dry walk)
	_add_solid_box_rot(basin, "ShoalExitRamp_Main", Vector3(-3.3, base_y + 0.18, 2.2), Vector3(2.60, 0.32, 2.20), Vector3(0.0, -0.55, 0.14), m_dry_stone)
	_add_mesh_box(basin, "ShoalEdgeCoping", Vector3(-4.2, base_y + 0.38, 2.8), Vector3(0.32, 0.14, 2.40), Vector3(0.0, -0.55, 0.0), m_edge)

	# Central stilling basin shallow vortex water plane (water depth ~0.3m, cast_shadow = OFF)
	var pool_mi := _add_mesh_cyl(basin, "StillingBasinWaterSurface", Vector3(0.0, base_y + 0.30, 0.0), drop_cylinder_radius + 0.45, 0.06, Vector3.ZERO, m_water, 32)
	pool_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# ── 4. Top Cast-Iron Grating Oculus Cap (y = +24.0m) ──────────────────────────

func _build_top_cast_iron_grate(
	root: Node3D,
	m_edge: StandardMaterial3D,
	m_iron: StandardMaterial3D
) -> void:
	var cap := Node3D.new()
	cap.name = "TopCastIronGrateCap"
	cap.position = Vector3(0.0, top_y, 0.0)
	root.add_child(cap)

	# 16-segment outer granite coping collar ring
	var r_cap := (inner_radius + outer_radius) * 0.5
	var chord := 2.0 * outer_radius * sin(PI / 16.0) + 0.12
	for i in 16:
		var ang := float(i) * TAU / 16.0
		_add_solid_box_rot(cap, "WellheadCoping_%02d" % i, Vector3(cos(ang) * r_cap, 0.18, sin(ang) * r_cap), Vector3(1.15, 0.36, chord), Vector3(0.0, -ang, 0.0), m_edge)

	# Heavy cast-iron wellhead grating grid (orthogonal + concentric ring ribs)
	var bar_span := inner_radius * 2.0
	for offset: float in [-4.5, -2.25, 0.0, 2.25, 4.5]:
		var chord_len := 2.0 * sqrt(maxf(1.0, inner_radius * inner_radius - offset * offset))
		_add_mesh_box(cap, "GrateBarX_%d" % int(offset * 10.0), Vector3(0.0, 0.08, offset), Vector3(chord_len, 0.18, 0.16), Vector3.ZERO, m_iron)
		_add_mesh_box(cap, "GrateBarZ_%d" % int(offset * 10.0), Vector3(offset, 0.08, 0.0), Vector3(0.16, 0.18, chord_len), Vector3.ZERO, m_iron)
	# Concentric cast-iron inner ring over the 8m drop cylinder
	for i in 16:
		var ang := float(i) * TAU / 16.0
		var r_ring := drop_cylinder_radius
		var rc := 2.0 * r_ring * sin(PI / 16.0) + 0.08
		_add_mesh_box(cap, "GrateRing_%02d" % i, Vector3(cos(ang) * r_ring, 0.08, sin(ang) * r_ring), Vector3(0.24, 0.22, rc), Vector3(0.0, -ang, 0.0), m_iron)
	# Suppress unused var warning
	if bar_span < 0.0:
		pass

# ── 5. Inner r=4.0m Blue-Brick Drop Cylinder, Spiral Chute, Brass Rings & Water

func _build_inner_vortex_cylinder(
	root: Node3D,
	m_brick: StandardMaterial3D,
	m_edge: StandardMaterial3D,
	m_granite: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_gauge: StandardMaterial3D,
	m_water: StandardMaterial3D
) -> void:
	var inner := Node3D.new()
	inner.name = "InnerVortexDropCylinder"
	root.add_child(inner)

	var side_count := 16
	var r_in := drop_cylinder_radius
	var cyl_t := 0.50
	var r_mid := r_in + cyl_t * 0.5
	var chord_w := 2.0 * (r_in + cyl_t) * sin(PI / float(side_count)) + 0.06

	# 16 pierced blue-brick piers & spandrel arches (y = -1.6 .. +22.0m; open below -1.6m to basin)
	var pier_h := 23.6
	var pier_mid_y := -1.6 + pier_h * 0.5
	for i in side_count:
		var ang := float(i) * TAU / float(side_count)
		var seg := Node3D.new()
		seg.name = "DropCylSeg_%02d" % i
		seg.position = Vector3(cos(ang) * r_mid, 0.0, sin(ang) * r_mid)
		seg.rotation = Vector3(0.0, -ang, 0.0)
		inner.add_child(seg)

		# Alternating solid masonry piers (even) and arched viewing bays (odd)
		if i % 2 == 0:
			_add_solid_box(seg, "BrickPier_%02d" % i, Vector3(0.0, pier_mid_y, 0.0), Vector3(cyl_t, pier_h, chord_w), m_brick)
		else:
			# Horizontal spandrel bands between 4m viewing arches (with StaticBody3D)
			for sy: float in [-1.0, 3.2, 7.2, 11.2, 15.2, 19.2]:
				_add_solid_box(seg, "ArchSpandrel_%02d_%d" % [i, int(sy)], Vector3(0.0, sy, 0.0), Vector3(cyl_t, 1.25, chord_w), m_brick)
				_add_mesh_box(seg, "ArchCoping_%02d_%d" % [i, int(sy)], Vector3(0.0, sy + 0.66, 0.0), Vector3(cyl_t + 0.12, 0.14, chord_w + 0.06), Vector3.ZERO, m_edge)

	# Solid Masonry Spiral Water Chute (48 segments, 3 full helical turns from y=+20.0m down to y=-1.6m)
	var chute_g := Node3D.new()
	chute_g.name = "SpiralStoneWaterChute"
	inner.add_child(chute_g)
	var chute_segs := 48
	var y_start := 20.0
	var y_end := -1.6
	var turns := 3.0
	var r_chute := r_in - 0.42
	var d_theta := (turns * TAU) / float(chute_segs)
	var dy_step := (y_end - y_start) / float(chute_segs)
	var seg_len := sqrt((r_chute * d_theta) * (r_chute * d_theta) + dy_step * dy_step) + 0.12
	var pitch_ang := atan2(dy_step, r_chute * d_theta)

	for s in chute_segs:
		var t_mid := (float(s) + 0.5) / float(chute_segs)
		var ang := t_mid * turns * TAU
		var cy := lerpf(y_start, y_end, t_mid)
		var cpos := Vector3(cos(ang) * r_chute, cy, sin(ang) * r_chute)
		var crot := Vector3(pitch_ang, -ang, 0.0)
		# Solid stone chute floor + inner retaining lip (StaticBody3D)
		_add_solid_box_rot(chute_g, "ChuteSlab_%02d" % s, cpos, Vector3(0.86, 0.34, seg_len), crot, m_granite)
		var lip_pos := Vector3(cos(ang) * (r_chute - 0.38), cy + 0.24, sin(ang) * (r_chute - 0.38))
		_add_mesh_box(chute_g, "ChuteLip_%02d" % s, lip_pos, Vector3(0.16, 0.28, seg_len), crot, m_edge)
		# Translucent spiral falling water curtain ribbon hugging the chute (cast_shadow = OFF)
		var w_pos := Vector3(cos(ang) * (r_chute - 0.14), cy + 0.18, sin(ang) * (r_chute - 0.14))
		var w_mi := _add_mesh_box(chute_g, "SpiralWaterCurtain_%02d" % s, w_pos, Vector3(0.54, 0.16, seg_len + 0.04), crot, m_water)
		w_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Vertical translucent water veil sheet dropping off chute lip every 2nd segment (cast_shadow = OFF)
		if s % 2 == 0:
			var veil_pos := Vector3(cos(ang) * (r_chute - 0.46), cy - 0.70, sin(ang) * (r_chute - 0.46))
			var v_mi := _add_mesh_box(chute_g, "WaterVeil_%02d" % s, veil_pos, Vector3(0.08, 1.65, seg_len * 0.92), Vector3(0.0, -ang, 0.0), m_water)
			v_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 4 Polished Brass Water-Level Marker Rings (W0, W1, W2, W3) + Porcelain Gauge Plaques
	var rings_g := Node3D.new()
	rings_g.name = "BrassWaterLevelRings_4"
	inner.add_child(rings_g)
	var level_ys: Array[float] = [-2.5, 1.5, 7.5, 15.5]
	var r_ring := r_in - 0.04
	var ring_chord := 2.0 * r_ring * sin(PI / 16.0) + 0.05
	for li in level_ys.size():
		var ly: float = level_ys[li]
		for i in 16:
			var ang := float(i) * TAU / 16.0
			_add_mesh_box(rings_g, "BrassLevel_W%d_%02d" % [li, i], Vector3(cos(ang) * r_ring, ly, sin(ang) * r_ring), Vector3(0.10, 0.14, ring_chord), Vector3(0.0, -ang, 0.0), m_brass)
		# Porcelain water-level gauge plaque on North inner face
		_add_mesh_box(rings_g, "PorcelainGauge_W%d" % li, Vector3(0.0, ly + 0.35, -(r_ring - 0.08)), Vector3(0.55, 0.42, 0.06), Vector3.ZERO, m_gauge)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.set_meta(GENERATED_META, true)
	g.name = group_name
	add_child(g)
	return g

func _add_solid_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat_res: Material) -> Node3D:
	return _add_solid_box_rot(parent, node_name, pos, sz, Vector3.ZERO, mat_res)

func _add_solid_box_rot(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, rot: Vector3, mat_res: Material) -> Node3D:
	var mi := _add_mesh_box(parent, node_name, pos, sz, rot, mat_res)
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
