@tool
class_name F02ShaftCoreComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F02 · 帕特诺斯特循环电梯核心筒（S10-08，12x28x12m）复合建筑构件：
## 1) 12x12x28m 砖砌外筒（0.6m 厚奶油白釉面砖墙、四角 0.8m 倒角壁墩、每 4m 层间线脚、精准门洞开口）
## 2) 中央 4.4x2.8m 双联竖井核心（0.5m 厚黑铸铁+砖壁、铸铁格栅中隔墙、E0–+20m 双面双联 1.6x2.6m 敞开门洞、0.5m 实心过梁与黄铜铰接防夹翻板）
## 3) 顶底换向区（y=-4m 与 y=+24m）0.6m 实心检修隔离板（全部带 StaticBody3D 碰撞体与 F02Materials 材质）

const F02Mats := preload("res://levels/liminal_64/batch_01/f02/F02Materials.gd")

@export_group("Core Envelope")
@export var core_width: float = 12.0:
	set(v):
		core_width = maxf(8.0, v)
		shape_changed()
@export var core_depth: float = 12.0:
	set(v):
		core_depth = maxf(8.0, v)
		shape_changed()
@export var base_y: float = -4.0:
	set(v):
		base_y = v
		shape_changed()
@export var top_y: float = 24.0:
	set(v):
		top_y = maxf(base_y + 8.0, v)
		shape_changed()
@export var outer_wall_thickness: float = 0.6:
	set(v):
		outer_wall_thickness = maxf(0.5, v)
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [core_width, core_depth, base_y, top_y, outer_wall_thickness]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(core_width, 0.0, 0.0)),
		to_plan(Vector3(core_width, 0.0, core_depth)),
		to_plan(Vector3(0.0, 0.0, core_depth)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_tile := F02Mats.cream_glazed_tile()
	var m_terrazzo := F02Mats.dark_terrazzo()
	var m_iron := F02Mats.shaft_cast_iron()
	var m_oak := F02Mats.light_oak()
	var m_brass := F02Mats.brushed_brass()
	var m_plaque := F02Mats.porcelain_plaque()
	var m_grate := F02Mats.steel_grating()
	var m_amber := F02Mats.indicator_amber()

	var root := _make_group("F02ShaftCoreRoot")
	_build_outer_masonry_shell(root, m_tile, m_iron, m_brass, m_plaque)
	_build_corner_chamfer_piers(root, m_tile, m_iron, m_brass)
	_build_story_moldings(root, m_tile, m_brass)
	_build_twin_paternoster_shaft(root, m_iron, m_tile, m_grate, m_brass, m_oak, m_plaque, m_amber)
	_build_turnaround_isolation_slabs(root, m_terrazzo, m_iron, m_grate, m_brass)

# ── 1. Outer 0.6m Masonry Shell with exact port openings ──────────────────────

func _build_outer_masonry_shell(
	root: Node3D,
	m_tile: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_plaque: StandardMaterial3D
) -> void:
	var shell := Node3D.new()
	shell.name = "OuterMasonryShell"
	root.add_child(shell)

	var t := outer_wall_thickness
	var w := core_width
	var d := core_depth
	var total_h := top_y - base_y

	# North wall (z = t * 0.5): openings at E0 (x:3..9, y:0..3.6), E1 (x:3..9, y:4..7.6), E2 (x:4.8..7.2, y:8..11.2)
	var north_openings: Array[Dictionary] = [
		{"a0": 3.0, "a1": 9.0, "y0": 0.0, "y1": 3.6, "tag": "N_E0"},
		{"a0": 3.0, "a1": 9.0, "y0": 4.0, "y1": 7.6, "tag": "N_E1"},
		{"a0": 4.8, "a1": 7.2, "y0": 8.0, "y1": 11.2, "tag": "N_E2"},
	]
	_build_slotted_wall_x(shell, "Wall_North", t * 0.5, t, w, north_openings, m_tile, m_brass, m_plaque)

	# South wall (z = d - t * 0.5): openings at E0 (x:3..9, y:0..3.6), E1 (x:3..9, y:4..7.6)
	var south_openings: Array[Dictionary] = [
		{"a0": 3.0, "a1": 9.0, "y0": 0.0, "y1": 3.6, "tag": "S_E0"},
		{"a0": 3.0, "a1": 9.0, "y0": 4.0, "y1": 7.6, "tag": "S_E1"},
	]
	_build_slotted_wall_x(shell, "Wall_South", d - t * 0.5, t, w, south_openings, m_tile, m_brass, m_plaque)

	# East wall (x = w - t * 0.5): opening at E-1 (z:4.8..7.2, y:-4.0..-0.8)
	var east_openings: Array[Dictionary] = [
		{"a0": 4.8, "a1": 7.2, "y0": -4.0, "y1": -0.8, "tag": "E_Em1"},
	]
	_build_slotted_wall_z(shell, "Wall_East", w - t * 0.5, t, d, east_openings, m_tile, m_brass, m_plaque)

	# West wall (x = t * 0.5): solid glazed-tile wall with cast-iron vertical stiffening ribs
	_add_solid_box(shell, "Wall_West_Solid", Vector3(t * 0.5, (base_y + top_y) * 0.5, d * 0.5), Vector3(t, total_h, d - t * 2.0), m_tile)
	for rz: float in [3.2, 6.0, 8.8]:
		_add_mesh_box(shell, "WestRib_%d" % int(rz * 10.0), Vector3(t + 0.05, (base_y + top_y) * 0.5, rz), Vector3(0.10, total_h - 0.6, 0.22), Vector3.ZERO, m_iron)

func _build_slotted_wall_x(
	parent: Node3D,
	wall_name: String,
	z_center: float,
	thick: float,
	span_x: float,
	openings: Array[Dictionary],
	m_tile: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_plaque: StandardMaterial3D
) -> void:
	var wg := Node3D.new()
	wg.name = wall_name
	parent.add_child(wg)

	# Build story-by-story from base_y to top_y in 4.0m bands so openings are exact
	var y_cur := base_y
	var band_i := 0
	while y_cur < top_y - 0.01:
		var y_next := minf(top_y, y_cur + 4.0)
		var matched: Dictionary = {}
		for op in openings:
			if float(op["y0"]) >= y_cur - 0.05 and float(op["y0"]) < y_next - 0.05:
				matched = op
				break
		if matched.is_empty():
			var h := y_next - y_cur
			_add_solid_box(wg, "%s_Band_%d" % [wall_name, band_i], Vector3(span_x * 0.5, y_cur + h * 0.5, z_center), Vector3(span_x, h, thick), m_tile)
		else:
			var a0: float = matched["a0"]
			var a1: float = matched["a1"]
			var oy0: float = matched["y0"]
			var oy1: float = matched["y1"]
			var tag: String = matched["tag"]
			var open_h := oy1 - oy0
			# Left & right jamb walls
			if a0 > 0.05:
				_add_solid_box(wg, "%s_Left_%s" % [wall_name, tag], Vector3(a0 * 0.5, oy0 + open_h * 0.5, z_center), Vector3(a0, open_h, thick), m_tile)
			if span_x - a1 > 0.05:
				var rw := span_x - a1
				_add_solid_box(wg, "%s_Right_%s" % [wall_name, tag], Vector3(a1 + rw * 0.5, oy0 + open_h * 0.5, z_center), Vector3(rw, open_h, thick), m_tile)
			# Lintel spandrel above opening
			if y_next - oy1 > 0.05:
				var lh := y_next - oy1
				_add_solid_box(wg, "%s_Lintel_%s" % [wall_name, tag], Vector3(span_x * 0.5, oy1 + lh * 0.5, z_center), Vector3(span_x, lh, thick), m_tile)
			# Brushed brass deep frame trim + porcelain portal plaque
			var ow := a1 - a0
			var ox := (a0 + a1) * 0.5
			_add_mesh_box(wg, "BrassFrameL_%s" % tag, Vector3(a0 - 0.08, oy0 + open_h * 0.5, z_center), Vector3(0.16, open_h, thick + 0.14), Vector3.ZERO, m_brass)
			_add_mesh_box(wg, "BrassFrameR_%s" % tag, Vector3(a1 + 0.08, oy0 + open_h * 0.5, z_center), Vector3(0.16, open_h, thick + 0.14), Vector3.ZERO, m_brass)
			_add_mesh_box(wg, "BrassHeader_%s" % tag, Vector3(ox, oy1 + 0.10, z_center), Vector3(ow + 0.32, 0.20, thick + 0.16), Vector3.ZERO, m_brass)
			var inward_sign := 1.0 if z_center < core_depth * 0.5 else -1.0
			_add_mesh_box(wg, "PortalPlaque_%s" % tag, Vector3(ox, oy1 + 0.28, z_center + inward_sign * (thick * 0.5 + 0.04)), Vector3(0.90, 0.22, 0.05), Vector3.ZERO, m_plaque)
		y_cur = y_next
		band_i += 1

func _build_slotted_wall_z(
	parent: Node3D,
	wall_name: String,
	x_center: float,
	thick: float,
	span_z: float,
	openings: Array[Dictionary],
	m_tile: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_plaque: StandardMaterial3D
) -> void:
	var wg := Node3D.new()
	wg.name = wall_name
	parent.add_child(wg)

	var z_min := thick
	var z_max := span_z - thick
	var y_cur := base_y
	var band_i := 0
	while y_cur < top_y - 0.01:
		var y_next := minf(top_y, y_cur + 4.0)
		var matched: Dictionary = {}
		for op in openings:
			if float(op["y0"]) >= y_cur - 0.05 and float(op["y0"]) < y_next - 0.05:
				matched = op
				break
		if matched.is_empty():
			var h := y_next - y_cur
			_add_solid_box(wg, "%s_Band_%d" % [wall_name, band_i], Vector3(x_center, y_cur + h * 0.5, span_z * 0.5), Vector3(thick, h, z_max - z_min), m_tile)
		else:
			var a0: float = matched["a0"]
			var a1: float = matched["a1"]
			var oy0: float = matched["y0"]
			var oy1: float = matched["y1"]
			var tag: String = matched["tag"]
			var open_h := oy1 - oy0
			if a0 > z_min + 0.05:
				var lw := a0 - z_min
				_add_solid_box(wg, "%s_North_%s" % [wall_name, tag], Vector3(x_center, oy0 + open_h * 0.5, z_min + lw * 0.5), Vector3(thick, open_h, lw), m_tile)
			if z_max - a1 > 0.05:
				var rw := z_max - a1
				_add_solid_box(wg, "%s_South_%s" % [wall_name, tag], Vector3(x_center, oy0 + open_h * 0.5, a1 + rw * 0.5), Vector3(thick, open_h, rw), m_tile)
			if y_next - oy1 > 0.05:
				var lh := y_next - oy1
				_add_solid_box(wg, "%s_Lintel_%s" % [wall_name, tag], Vector3(x_center, oy1 + lh * 0.5, span_z * 0.5), Vector3(thick, lh, z_max - z_min), m_tile)
			var ow := a1 - a0
			var oz := (a0 + a1) * 0.5
			_add_mesh_box(wg, "BrassFrameN_%s" % tag, Vector3(x_center, oy0 + open_h * 0.5, a0 - 0.08), Vector3(thick + 0.14, open_h, 0.16), Vector3.ZERO, m_brass)
			_add_mesh_box(wg, "BrassFrameS_%s" % tag, Vector3(x_center, oy0 + open_h * 0.5, a1 + 0.08), Vector3(thick + 0.14, open_h, 0.16), Vector3.ZERO, m_brass)
			_add_mesh_box(wg, "BrassHeader_%s" % tag, Vector3(x_center, oy1 + 0.10, oz), Vector3(thick + 0.16, 0.20, ow + 0.32), Vector3.ZERO, m_brass)
			_add_mesh_box(wg, "PortalPlaque_%s" % tag, Vector3(x_center - (thick * 0.5 + 0.04), oy1 + 0.28, oz), Vector3(0.05, 0.22, 0.80), Vector3.ZERO, m_plaque)
		y_cur = y_next
		band_i += 1

# ── 2. Four 0.8m Chamfered Corner Piers ───────────────────────────────────────

func _build_corner_chamfer_piers(
	root: Node3D,
	m_tile: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_brass: StandardMaterial3D
) -> void:
	var piers := Node3D.new()
	piers.name = "CornerChamferPiers"
	root.add_child(piers)

	var total_h := top_y - base_y
	var mid_y := (base_y + top_y) * 0.5
	var t := outer_wall_thickness
	var corners: Array[Vector3] = [
		Vector3(t + 0.28, mid_y, t + 0.28),
		Vector3(core_width - t - 0.28, mid_y, t + 0.28),
		Vector3(t + 0.28, mid_y, core_depth - t - 0.28),
		Vector3(core_width - t - 0.28, mid_y, core_depth - t - 0.28),
	]
	for i in corners.size():
		var cpos: Vector3 = corners[i]
		var pn := Node3D.new()
		pn.name = "CornerPier_%d" % i
		pn.position = cpos
		pn.rotation = Vector3(0.0, PI * 0.25, 0.0)
		piers.add_child(pn)
		_add_solid_box(pn, "ChamferShaft", Vector3.ZERO, Vector3(0.80, total_h, 0.80), m_tile)
		# Brass & cast-iron trim bands at every 4m story
		var by := base_y + 4.0
		var bi := 0
		while by < top_y - 0.5:
			_add_mesh_box(pn, "CornerBand_%d" % bi, Vector3(0.0, by - mid_y, 0.0), Vector3(0.90, 0.22, 0.90), Vector3.ZERO, m_brass)
			_add_mesh_box(pn, "CornerIronCollar_%d" % bi, Vector3(0.0, by - mid_y - 0.16, 0.0), Vector3(0.86, 0.10, 0.86), Vector3.ZERO, m_iron)
			by += 4.0
			bi += 1

# ── 3. Horizontal Story Moldings (every 4m) ───────────────────────────────────

func _build_story_moldings(
	root: Node3D,
	m_tile: StandardMaterial3D,
	m_brass: StandardMaterial3D
) -> void:
	var molds := Node3D.new()
	molds.name = "StoryMoldings"
	root.add_child(molds)

	var t := outer_wall_thickness
	var y_m := 0.0
	var idx := 0
	while y_m <= top_y - 0.1:
		# Interior perimeter moldings along all 4 outer walls at ceiling/slab line (y_m - 0.14)
		var my := y_m - 0.14
		_add_mesh_box(molds, "MoldN_%d" % idx, Vector3(core_width * 0.5, my, t + 0.06), Vector3(core_width - t * 2.0, 0.24, 0.12), Vector3.ZERO, m_tile)
		_add_mesh_box(molds, "MoldS_%d" % idx, Vector3(core_width * 0.5, my, core_depth - t - 0.06), Vector3(core_width - t * 2.0, 0.24, 0.12), Vector3.ZERO, m_tile)
		_add_mesh_box(molds, "MoldW_%d" % idx, Vector3(t + 0.06, my, core_depth * 0.5), Vector3(0.12, 0.24, core_depth - t * 2.0), Vector3.ZERO, m_tile)
		_add_mesh_box(molds, "MoldE_%d" % idx, Vector3(core_width - t - 0.06, my, core_depth * 0.5), Vector3(0.12, 0.24, core_depth - t * 2.0), Vector3.ZERO, m_tile)
		# Fine brass fillet along the upper edge
		_add_mesh_box(molds, "BrassFilletW_%d" % idx, Vector3(t + 0.11, my + 0.10, core_depth * 0.5), Vector3(0.05, 0.06, core_depth - t * 2.0), Vector3.ZERO, m_brass)
		_add_mesh_box(molds, "BrassFilletE_%d" % idx, Vector3(core_width - t - 0.11, my + 0.10, core_depth * 0.5), Vector3(0.05, 0.06, core_depth - t * 2.0), Vector3.ZERO, m_brass)
		y_m += 4.0
		idx += 1

# ── 4. Central 4.4x2.8m Twin Paternoster Shaft Core ───────────────────────────

func _build_twin_paternoster_shaft(
	root: Node3D,
	m_iron: StandardMaterial3D,
	m_tile: StandardMaterial3D,
	m_grate: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_oak: StandardMaterial3D,
	m_plaque: StandardMaterial3D,
	m_amber: StandardMaterial3D
) -> void:
	var shaft := Node3D.new()
	shaft.name = "TwinPaternosterShaftCore"
	root.add_child(shaft)

	# Footprint: x: 3.8..8.2 (4.4m), z: 4.6..7.4 (2.8m), wall thickness 0.5m
	var x0 := 3.8
	var x1 := 8.2
	var z0 := 4.6
	var z1 := 7.4
	var st := 0.5
	var total_h := top_y - base_y
	var mid_y := (base_y + top_y) * 0.5

	# Solid West & East 0.5m shaft walls (full height, StaticBody3D)
	_add_solid_box(shaft, "ShaftWall_West", Vector3(x0 + st * 0.5, mid_y, (z0 + z1) * 0.5), Vector3(st, total_h, z1 - z0), m_iron)
	_add_solid_box(shaft, "ShaftWall_East", Vector3(x1 - st * 0.5, mid_y, (z0 + z1) * 0.5), Vector3(st, total_h, z1 - z0), m_iron)

	# Central cast-iron grating divider (x = 6.0) separating Left Up-Shaft (3.8..6.0) & Right Down-Shaft (6.0..8.2)
	var div := Node3D.new()
	div.name = "CentralGratingDivider"
	shaft.add_child(div)
	# Vertical iron mullions + horizontal grating bars
	for mz: float in [5.25, 6.0, 6.75]:
		_add_mesh_box(div, "DividerMullion_%d" % int(mz * 100.0), Vector3(6.0, mid_y, mz), Vector3(0.14, total_h - 0.8, 0.12), Vector3.ZERO, m_iron)
	var gy := base_y + 0.8
	var gi := 0
	while gy < top_y - 0.5:
		_add_mesh_box(div, "DividerGrateBar_%02d" % gi, Vector3(6.0, gy, 6.0), Vector3(0.10, 0.08, 1.85), Vector3.ZERO, m_grate)
		gy += 1.0
		gi += 1
	# Thin solid collision plane along center divider so players cannot clip between up & down shafts
	var div_sb := StaticBody3D.new()
	div_sb.name = "CentralDividerCollision"
	var div_col := CollisionShape3D.new()
	var div_bs := BoxShape3D.new()
	div_bs.size = Vector3(0.16, total_h, 1.90)
	div_col.shape = div_bs
	div_col.position = Vector3(6.0, mid_y, 6.0)
	div_sb.add_child(div_col)
	div.add_child(div_sb)

	# Pit level (y: -4.0 .. 0.0) solid North & South shaft walls enclosing lower sprocket turnaround
	_add_solid_box(shaft, "ShaftPitWall_North", Vector3(6.0, -2.0, z0 + st * 0.5), Vector3(x1 - x0 - st * 2.0, 4.0, st), m_iron)
	_add_solid_box(shaft, "ShaftPitWall_South", Vector3(6.0, -2.0, z1 - st * 0.5), Vector3(x1 - x0 - st * 2.0, 4.0, st), m_iron)

	# Landing levels E0(0m), E1(+4m), E2(+8m), E3(+12m), +16m, +20m:
	# Twin open Paternoster doorways (width 1.6m, height 2.6m) on BOTH North (z=4.85) and South (z=7.15)
	# Left shaft opening x: 4.3..5.9 (center 5.1); Center mullion x: 5.9..6.1 (0.2m); Right shaft opening x: 6.1..7.7 (center 6.9)
	var landing_ys: Array[float] = [0.0, 4.0, 8.0, 12.0, 16.0, 20.0]
	for ly: float in landing_ys:
		var floor_idx := int(round(ly / 4.0))
		for side_cfg in [
			{"tag": "N", "zc": z0 + st * 0.5, "out_dir": -1.0},
			{"tag": "S", "zc": z1 - st * 0.5, "out_dir": 1.0},
		]:
			var stag: String = side_cfg["tag"]
			var zc: float = side_cfg["zc"]
			var out_dir: float = side_cfg["out_dir"]

			# Center cast-iron mullion pier between left & right shafts (width 0.20m, height 2.60m, depth 0.5m)
			_add_solid_box(shaft, "CenterMullion_%s_F%d" % [stag, floor_idx], Vector3(6.0, ly + 1.30, zc), Vector3(0.20, 2.60, st), m_iron)

			# 0.5m solid lintel spandrel above the 2.6m twin doorways (y: ly+2.6 .. ly+4.0, height 1.4m)
			_add_solid_box(shaft, "LintelSpandrel_%s_F%d" % [stag, floor_idx], Vector3(6.0, ly + 3.30, zc), Vector3(x1 - x0 - st * 2.0, 1.40, st), m_iron)
			# Glazed tile fascia panel on landing-facing side of spandrel
			_add_mesh_box(shaft, "SpandrelTile_%s_F%d" % [stag, floor_idx], Vector3(6.0, ly + 3.45, zc + out_dir * (st * 0.5 + 0.03)), Vector3(3.30, 0.85, 0.06), Vector3.ZERO, m_tile)

			# 0.5m thick solid brass-trimmed safety lintel beam directly over doorway head (y: ly+2.6 .. ly+3.1)
			_add_mesh_box(shaft, "SafetyLintelBeam_%s_F%d" % [stag, floor_idx], Vector3(6.0, ly + 2.85, zc + out_dir * 0.04), Vector3(3.60, 0.50, st + 0.08), Vector3.ZERO, m_brass)

			# Porcelain floor indicator plaque + amber step-telegraph lamp centered above twin doors
			_add_mesh_box(shaft, "FloorPlaque_%s_F%d" % [stag, floor_idx], Vector3(6.0, ly + 3.42, zc + out_dir * (st * 0.5 + 0.08)), Vector3(0.76, 0.34, 0.05), Vector3.ZERO, m_plaque)
			_add_mesh_box(shaft, "TelegraphAmber_%s_F%d" % [stag, floor_idx], Vector3(6.0, ly + 2.92, zc + out_dir * (st * 0.5 + 0.09)), Vector3(0.30, 0.14, 0.08), Vector3.ZERO, m_amber)

			# Left (Up) & Right (Down) doorway brass jamb trims + hinged anti-pinch safety flaps at sill
			for door_x: float in [5.1, 6.9]:
				var d_tag := "L" if door_x < 6.0 else "R"
				# Brass deep door jamb trims
				_add_mesh_box(shaft, "DoorJambA_%s%s_F%d" % [stag, d_tag, floor_idx], Vector3(door_x - 0.77, ly + 1.30, zc), Vector3(0.06, 2.60, st + 0.08), Vector3.ZERO, m_brass)
				_add_mesh_box(shaft, "DoorJambB_%s%s_F%d" % [stag, d_tag, floor_idx], Vector3(door_x + 0.77, ly + 1.30, zc), Vector3(0.06, 2.60, st + 0.08), Vector3.ZERO, m_brass)
				# Oak landing threshold strip
				_add_mesh_box(shaft, "OakThreshold_%s%s_F%d" % [stag, d_tag, floor_idx], Vector3(door_x, ly + 0.02, zc + out_dir * 0.24), Vector3(1.58, 0.05, 0.22), Vector3.ZERO, m_oak)
				# Brushed brass hinged anti-pinch safety flap overhanging shaft lip
				var flap_z := zc - out_dir * 0.16
				_add_mesh_box(shaft, "AntiPinchFlap_%s%s_F%d" % [stag, d_tag, floor_idx], Vector3(door_x, ly + 0.03, flap_z), Vector3(1.54, 0.05, 0.24), Vector3(out_dir * 0.08, 0.0, 0.0), m_brass)
				# Brass hinge knuckles along threshold edge
				for hx: float in [door_x - 0.55, door_x, door_x + 0.55]:
					_add_mesh_cyl(shaft, "HingePin_%s%s_F%d_%d" % [stag, d_tag, floor_idx, int(hx * 10.0)], Vector3(hx, ly + 0.05, zc - out_dir * 0.04), 0.028, 0.14, Vector3(0.0, 0.0, PI * 0.5), m_brass, 8)

# ── 5. Top & Bottom Turnaround 0.6m Solid Isolation Slabs ─────────────────────

func _build_turnaround_isolation_slabs(
	root: Node3D,
	m_terrazzo: StandardMaterial3D,
	m_iron: StandardMaterial3D,
	m_grate: StandardMaterial3D,
	m_brass: StandardMaterial3D
) -> void:
	var slabs := Node3D.new()
	slabs.name = "TurnaroundIsolationSlabs"
	root.add_child(slabs)

	# Bottom pit (y = -4.0m): 0.6m solid foundation slab across full 12x12m footprint
	_add_solid_box(slabs, "PitFloorSlab_06", Vector3(core_width * 0.5, base_y - 0.30, core_depth * 0.5), Vector3(core_width, 0.60, core_depth), m_terrazzo)
	# Bottom chain-chamber 0.6m solid isolation maintenance baffle (y: -3.1..-2.5) separating sprocket shear zone
	_add_solid_box(slabs, "BottomChainIsolationSlab", Vector3(6.0, base_y + 1.20, 6.0), Vector3(4.20, 0.60, 2.60), m_iron)
	_add_mesh_box(slabs, "BottomInspectionGrateRim", Vector3(6.0, base_y + 1.53, 6.0), Vector3(4.32, 0.08, 2.72), Vector3.ZERO, m_brass)

	# Top drive machine room (y = +24.0m): 0.6m solid isolation deck around AP_Shaft(6x4) service hatch
	# North & South deck strips (z: 0.6..4.0 and 8.0..11.4)
	_add_solid_box(slabs, "TopMachineDeck_North", Vector3(6.0, top_y - 0.30, 2.30), Vector3(10.80, 0.60, 3.40), m_terrazzo)
	_add_solid_box(slabs, "TopMachineDeck_South", Vector3(6.0, top_y - 0.30, 9.70), Vector3(10.80, 0.60, 3.40), m_terrazzo)
	# West & East deck strips flanking 6x4m hatch (x: 0.6..3.0 and 9.0..11.4, z: 4.0..8.0)
	_add_solid_box(slabs, "TopMachineDeck_West", Vector3(1.80, top_y - 0.30, 6.0), Vector3(2.40, 0.60, 4.00), m_terrazzo)
	_add_solid_box(slabs, "TopMachineDeck_East", Vector3(10.20, top_y - 0.30, 6.0), Vector3(2.40, 0.60, 4.00), m_terrazzo)
	# 0.6m solid chain-cavity isolation maintenance plate inside top turnaround (y: 23.1..23.7)
	_add_solid_box(slabs, "TopChainIsolationSlab", Vector3(6.0, top_y - 0.60, 6.0), Vector3(4.40, 0.60, 2.80), m_grate)
	# Cast-iron curb framing the top AP_Shaft(6x4) roof core hatch
	_add_mesh_box(slabs, "RoofHatchCurb_N", Vector3(6.0, top_y + 0.12, 3.92), Vector3(6.24, 0.24, 0.18), Vector3.ZERO, m_iron)
	_add_mesh_box(slabs, "RoofHatchCurb_S", Vector3(6.0, top_y + 0.12, 8.08), Vector3(6.24, 0.24, 0.18), Vector3.ZERO, m_iron)
	_add_mesh_box(slabs, "RoofHatchCurb_W", Vector3(2.92, top_y + 0.12, 6.0), Vector3(0.18, 0.24, 4.00), Vector3.ZERO, m_iron)
	_add_mesh_box(slabs, "RoofHatchCurb_E", Vector3(9.08, top_y + 0.12, 6.0), Vector3(0.18, 0.24, 4.00), Vector3.ZERO, m_iron)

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
