@tool
class_name F04ManifoldAndWeirComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F04 · 涡流跌水竖井（S05-05，16×28×16m）— 顶部切向进水涡室与分水堰桥（+18..+22m）、
## 外墙 3 条带流向箭头的绿锈铜明管（直连 F01/F05/F07）与透明液位刻度柱、
## 以及 MultiMeshInstance3D 井壁法兰螺栓与顶部铸铁井箅格栅条（>= 150 实例）。

const F04Mat := preload("res://levels/liminal_64/batch_01/f04/F04Materials.gd")

@export_group("Hydraulic State")
@export_range(0.0, 4.0, 0.2) var water_level_m: float = 2.4:
	set(v):
		water_level_m = clampf(v, 0.0, 4.0)
		mesh_changed()

@export_range(0.0, 1.0, 0.05) var weir_gate_open_ratio: float = 0.6:
	set(v):
		weir_gate_open_ratio = clampf(v, 0.0, 1.0)
		mesh_changed()

@export var shaft_center_xz: Vector2 = Vector2(8.0, 8.0):
	set(v):
		shaft_center_xz = v
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [shaft_center_xz, water_level_m, weir_gate_open_ratio]

func plan_outline() -> PackedVector2Array:
	var cx := shaft_center_xz.x
	var cz := shaft_center_xz.y
	return PackedVector2Array([
		to_plan(Vector3(cx - 7.4, 0.0, cz - 7.4)),
		to_plan(Vector3(cx + 7.4, 0.0, cz - 7.4)),
		to_plan(Vector3(cx + 7.4, 0.0, cz + 7.4)),
		to_plan(Vector3(cx - 7.4, 0.0, cz + 7.4)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"wet_granite": F04Mat.wet_blue_granite(),
		"verdigris": F04Mat.verdigris_iron(),
		"dry_stone": F04Mat.dry_bush_stone(),
		"light_edge": F04Mat.light_granite_edge(),
		"brass": F04Mat.polished_brass(),
		"porcelain": F04Mat.porcelain_gauge(),
		"water": F04Mat.vortex_water(),
		"glass": F04Mat.gas_lamp_lens(),
	}

	var bolt_xforms: Array[Transform3D] = []
	_build_tangential_intake_and_weir(mats, bolt_xforms)
	_build_wellhead_truss_skybridge(mats)
	_build_three_patina_copper_pipes(mats, bolt_xforms)
	_build_external_level_gauge_column(mats)
	_build_multimesh_bolts_and_grating(mats, bolt_xforms)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _make_group(node_name: String, parent: Node3D = null) -> Node3D:
	var g := Node3D.new()
	g.name = node_name
	if parent == null:
		g.set_meta(GENERATED_META, true)
		add_child(g)
	else:
		parent.add_child(g)
	return g

func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_cyl(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, radial_segs: int = 16, cast_shadow: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var cm := CylinderMesh.new()
	cm.top_radius = top_r
	cm.bottom_radius = bot_r
	cm.height = height
	cm.radial_segments = radial_segs
	mi.mesh = cm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _add_torus(parent: Node3D, node_name: String, inner_r: float, outer_r: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var tm := TorusMesh.new()
	tm.inner_radius = inner_r
	tm.outer_radius = outer_r
	tm.rings = 22
	tm.ring_segments = 10
	mi.mesh = tm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	parent.add_child(mi)
	return mi

func _build_brass_handwheel(parent: Node3D, node_name: String, pos: Vector3, rot_deg: Vector3, radius: float, mats: Dictionary) -> void:
	var hw := _make_group(node_name, parent)
	hw.position = pos
	hw.rotation_degrees = rot_deg
	_add_torus(hw, "Rim", radius * 0.78, radius, Vector3.ZERO, mats["brass"])
	_add_box(hw, "SpokeX", Vector3(radius * 1.80, 0.04, 0.05), Vector3.ZERO, mats["brass"])
	_add_box(hw, "SpokeZ", Vector3(0.05, 0.04, radius * 1.80), Vector3.ZERO, mats["brass"])
	_add_cyl(hw, "Hub", radius * 0.22, radius * 0.22, 0.12, Vector3.ZERO, mats["verdigris"], Vector3.ZERO, 10)

func _append_ring_bolts(bolt_xforms: Array[Transform3D], center: Vector3, ring_r: float, count: int, axis: String) -> void:
	for i in range(count):
		var a := TAU * float(i) / float(count)
		var offset := Vector3.ZERO
		if axis == "Y":
			offset = Vector3(cos(a) * ring_r, 0.0, sin(a) * ring_r)
		elif axis == "X":
			offset = Vector3(0.0, cos(a) * ring_r, sin(a) * ring_r)
		else:
			offset = Vector3(cos(a) * ring_r, sin(a) * ring_r, 0.0)
		bolt_xforms.append(Transform3D(Basis.IDENTITY, center + offset))

# ── 1. Top Tangential Intake Vortex Chamber & Weir Sluice (+18..+22m) ────────

func _build_tangential_intake_and_weir(mats: Dictionary, bolt_xforms: Array[Transform3D]) -> void:
	var grp := _make_group("TangentialIntakeAndWeir")
	var cx := shaft_center_xz.x
	var cz := shaft_center_xz.y
	var y_base := 18.4

	# Tangential granite intake flume on North rim (x = 1.2..12.8, z = 1.5..4.1) feeding clockwise into shaft
	var flume_z := cz - 5.2
	_add_box(grp, "FlumeBed", Vector3(11.6, 0.55, 2.6), Vector3(cx - 1.0, y_base, flume_z), mats["wet_granite"])
	_add_box(grp, "FlumeWall_N", Vector3(11.6, 1.85, 0.50), Vector3(cx - 1.0, y_base + 1.15, flume_z - 1.25), mats["wet_granite"])
	_add_box(grp, "FlumeWall_S", Vector3(9.4, 1.85, 0.50), Vector3(cx - 2.1, y_base + 1.15, flume_z + 1.25), mats["wet_granite"])
	# Light-granite high-contrast coping strips along flume top edges
	_add_box(grp, "FlumeCoping_N", Vector3(11.7, 0.16, 0.58), Vector3(cx - 1.0, y_base + 2.12, flume_z - 1.25), mats["light_edge"])
	_add_box(grp, "FlumeCoping_S", Vector3(9.5, 0.16, 0.58), Vector3(cx - 2.1, y_base + 2.12, flume_z + 1.25), mats["light_edge"])
	# Non-shadow-casting shallow flowing water sheet inside tangential flume
	_add_box(grp, "FlumeWaterStream", Vector3(11.4, 0.14, 1.95),
		Vector3(cx - 1.0, y_base + 0.65, flume_z), mats["water"], Vector3.ZERO, false)

	# 3 Radial stone guide piers / cutwater splitters directing tangential vortex entry
	var pier_positions: Array[Vector3] = [
		Vector3(cx + 2.8, y_base + 0.9, flume_z + 0.9),
		Vector3(cx + 4.4, y_base + 0.9, cz - 2.4),
		Vector3(cx - 3.6, y_base + 0.9, flume_z + 1.1),
	]
	for pi in range(pier_positions.size()):
		var pp: Vector3 = pier_positions[pi]
		var p_node := _make_group("RadialGuidePier_%d" % pi, grp)
		p_node.position = pp
		p_node.rotation_degrees = Vector3(0.0, float(pi) * 28.0 - 15.0, 0.0)
		_add_box(p_node, "PierCore", Vector3(1.15, 2.2, 0.72), Vector3.ZERO, mats["dry_stone"])
		_add_cyl(p_node, "CutwaterNose_W", 0.36, 0.36, 2.2, Vector3(-0.58, 0.0, 0.0), mats["wet_granite"], Vector3.ZERO, 12)
		_add_cyl(p_node, "CutwaterNose_E", 0.36, 0.36, 2.2, Vector3(0.58, 0.0, 0.0), mats["wet_granite"], Vector3.ZERO, 12)
		_add_box(p_node, "PierCap", Vector3(1.72, 0.22, 0.84), Vector3(0.0, 1.18, 0.0), mats["light_edge"])

	# Cast-iron dividing weir sluice gate frame straddling the tangential flume mouth
	var gate_grp := _make_group("WeirSluiceGateFrame", grp)
	gate_grp.position = Vector3(cx + 1.2, y_base + 0.30, flume_z)
	_add_box(gate_grp, "GuidePost_N", Vector3(0.32, 4.1, 0.34), Vector3(0.0, 2.05, -1.18), mats["verdigris"])
	_add_box(gate_grp, "GuidePost_S", Vector3(0.32, 4.1, 0.34), Vector3(0.0, 2.05, 1.18), mats["verdigris"])
	_add_box(gate_grp, "HeadstockBeam", Vector3(0.46, 0.42, 2.95), Vector3(0.0, 4.05, 0.0), mats["verdigris"])
	# Sliding cast-iron weir gate leaf
	var leaf_lift := weir_gate_open_ratio * 1.45
	_add_box(gate_grp, "SluiceGateLeaf", Vector3(0.18, 1.85, 2.15), Vector3(0.0, 0.95 + leaf_lift, 0.0), mats["verdigris"])
	_add_box(gate_grp, "LeafStiffener_A", Vector3(0.28, 0.14, 2.10), Vector3(0.0, 0.55 + leaf_lift, 0.0), mats["brass"])
	_add_box(gate_grp, "LeafStiffener_B", Vector3(0.28, 0.14, 2.10), Vector3(0.0, 1.35 + leaf_lift, 0.0), mats["brass"])
	# Twin threaded brass hoist spindles + TorusMesh handwheels atop headstock
	for s_sign: float in [-0.65, 0.65]:
		_add_cyl(gate_grp, "HoistSpindle_%d" % int(s_sign * 10), 0.045, 0.045, 2.45,
			Vector3(0.0, 3.25 + leaf_lift * 0.5, s_sign), mats["brass"], Vector3.ZERO, 10)
		_build_brass_handwheel(gate_grp, "WeirWheel_%d" % int(s_sign * 10),
			Vector3(0.0, 4.48, s_sign), Vector3.ZERO, 0.34, mats)
	# Register gate frame anchor bolts for MultiMesh batching
	_append_ring_bolts(bolt_xforms, Vector3(cx + 1.2, y_base + 4.05, flume_z - 1.18), 0.18, 6, "X")
	_append_ring_bolts(bolt_xforms, Vector3(cx + 1.2, y_base + 4.05, flume_z + 1.18), 0.18, 6, "X")

# ── 2. Top Wellhead Collector Iron Truss Skybridge (+22..+24.2m) ─────────────

func _build_wellhead_truss_skybridge(mats: Dictionary) -> void:
	var grp := _make_group("WellheadTrussSkybridge")
	var cx := shaft_center_xz.x
	var cz := shaft_center_xz.y
	var y_deck := 22.1

	# Bridge deck & light-granite curb edges spanning W-E across wellhead (13.4m span)
	_add_box(grp, "DeckPlate", Vector3(13.4, 0.28, 2.4), Vector3(cx, y_deck, cz), mats["verdigris"])
	_add_box(grp, "DeckCurb_N", Vector3(13.4, 0.14, 0.22), Vector3(cx, y_deck + 0.18, cz - 1.12), mats["light_edge"])
	_add_box(grp, "DeckCurb_S", Vector3(13.4, 0.14, 0.22), Vector3(cx, y_deck + 0.18, cz + 1.12), mats["light_edge"])

	# Warren iron truss side girders (N & S faces, 6 bays)
	for side_i in range(2):
		var tz := cz + (-1.22 if side_i == 0 else 1.22)
		var tag := "N" if side_i == 0 else "S"
		_add_box(grp, "TopChord_%s" % tag, Vector3(13.4, 0.16, 0.16), Vector3(cx, y_deck + 1.55, tz), mats["verdigris"])
		_add_box(grp, "BotChord_%s" % tag, Vector3(13.4, 0.16, 0.16), Vector3(cx, y_deck - 0.10, tz), mats["verdigris"])
		for bi in range(7):
			var bx := cx - 6.3 + float(bi) * 2.1
			_add_box(grp, "TrussVert_%s_%d" % [tag, bi], Vector3(0.12, 1.65, 0.12),
				Vector3(bx, y_deck + 0.72, tz), mats["verdigris"])
			if bi < 6:
				var diag_ang := 38.0 if (bi % 2 == 0) else -38.0
				_add_box(grp, "TrussDiag_%s_%d" % [tag, bi], Vector3(0.10, 2.15, 0.10),
					Vector3(bx + 1.05, y_deck + 0.72, tz), mats["verdigris"], Vector3(0.0, 0.0, diag_ang), false)

	# Stone abutment corbels anchoring skybridge to outer caisson walls
	_add_box(grp, "Abutment_W", Vector3(0.95, 1.2, 3.0), Vector3(cx - 6.75, y_deck - 0.45, cz), mats["dry_stone"])
	_add_box(grp, "Abutment_E", Vector3(0.95, 1.2, 3.0), Vector3(cx + 6.75, y_deck - 0.45, cz), mats["dry_stone"])

# ── 3. Three Patina Copper Pipes with Flow Arrows (-> F01 / F05 / F07) ───────

func _build_three_patina_copper_pipes(mats: Dictionary, bolt_xforms: Array[Transform3D]) -> void:
	var grp := _make_group("PatinaCopperBusPipes")
	var cx := shaft_center_xz.x
	var cz := shaft_center_xz.y

	var pipe_specs: Array[Dictionary] = [
		{"name": "Pipe_to_F01", "x": cx - 4.8, "z": cz - 6.85, "y0": 4.0, "y1": 18.0, "face_yaw": 0.0, "flow_up": true},
		{"name": "Pipe_to_F05", "x": cx - 6.85, "z": cz + 1.8, "y0": -2.4, "y1": 15.6, "face_yaw": 90.0, "flow_up": false},
		{"name": "Pipe_to_F07", "x": cx + 6.85, "z": cz - 1.8, "y0": -2.4, "y1": 15.6, "face_yaw": -90.0, "flow_up": false},
	]

	for spec in pipe_specs:
		var p_name: String = spec["name"]
		var px: float = spec["x"]
		var pz: float = spec["z"]
		var y0: float = spec["y0"]
		var y1: float = spec["y1"]
		var yaw: float = spec["face_yaw"]
		var flow_up: bool = spec["flow_up"]
		var h := y1 - y0
		var y_mid := (y0 + y1) * 0.5

		var p_node := _make_group(p_name, grp)
		p_node.position = Vector3(px, 0.0, pz)
		p_node.rotation_degrees = Vector3(0.0, yaw, 0.0)

		# Main 0.48m-diameter verdigris patina copper vertical riser
		_add_cyl(p_node, "MainPipe", 0.24, 0.24, h, Vector3(0.0, y_mid, 0.0), mats["verdigris"], Vector3.ZERO, 16)
		# Horizontal wall exit stub toward target structure
		_add_cyl(p_node, "WallExitStub", 0.24, 0.24, 1.25, Vector3(0.0, y0 + 1.2, -0.55), mats["verdigris"], Vector3(90.0, 0.0, 0.0), 16)

		# Flanges + wall brackets every 3.0m (plus register 8 bolts per flange into MultiMesh)
		var flange_count := int(h / 3.0)
		for fi in range(flange_count + 1):
			var fy := y0 + float(fi) * 3.0
			if fy > y1 - 0.3:
				continue
			_add_cyl(p_node, "Flange_%d" % fi, 0.34, 0.34, 0.12, Vector3(0.0, fy, 0.0), mats["brass"], Vector3.ZERO, 14)
			_add_box(p_node, "WallBracket_%d" % fi, Vector3(0.68, 0.14, 0.48), Vector3(0.0, fy + 0.14, -0.22), mats["verdigris"], Vector3.ZERO, false)
			_append_ring_bolts(bolt_xforms, Vector3(px, fy + 0.07, pz), 0.30, 8, "Y")

		# Brass flow-direction arrow plaque (porcelain backing + 3D brass arrow)
		var arrow_y := y0 + h * 0.48
		_add_box(p_node, "ArrowBackPlaque", Vector3(0.46, 0.72, 0.06), Vector3(0.0, arrow_y, 0.28), mats["porcelain"], Vector3.ZERO, false)
		var arrow_grp := _make_group("FlowArrow", p_node)
		arrow_grp.position = Vector3(0.0, arrow_y, 0.33)
		arrow_grp.rotation_degrees = Vector3(0.0, 0.0, 0.0 if flow_up else 180.0)
		_add_box(arrow_grp, "ArrowShaft", Vector3(0.10, 0.34, 0.05), Vector3(0.0, -0.08, 0.0), mats["brass"], Vector3.ZERO, false)
		_add_cyl(arrow_grp, "ArrowTip", 0.01, 0.16, 0.22, Vector3(0.0, 0.18, 0.0), mats["brass"], Vector3.ZERO, 4, false)

		# TorusMesh brass handwheel valve station on each copper pipe
		var valve_y := y0 + 2.2
		_add_cyl(p_node, "ValveBody", 0.30, 0.30, 0.56, Vector3(0.0, valve_y, 0.0), mats["verdigris"], Vector3.ZERO, 14)
		_add_cyl(p_node, "ValveStem", 0.045, 0.045, 0.44, Vector3(0.0, valve_y, 0.32), mats["brass"], Vector3(90.0, 0.0, 0.0), 10)
		_build_brass_handwheel(p_node, "PipeHandwheel", Vector3(0.0, valve_y, 0.54), Vector3(90.0, 0.0, 0.0), 0.32, mats)

# ── 4. External Transparent Liquid-Level Gauge Column ────────────────────────

func _build_external_level_gauge_column(mats: Dictionary) -> void:
	var grp := _make_group("ExternalLevelGaugeColumn")
	grp.position = Vector3(shaft_center_xz.x - 6.75, 0.0, shaft_center_xz.y - 2.8)

	var y_bot := -3.4
	var col_h := 16.0
	var y_mid := y_bot + col_h * 0.5

	# Top & bottom cast-iron sight-glass housings + vertical glass cylinder (shadow off)
	_add_cyl(grp, "GaugeBaseFlange", 0.34, 0.36, 0.28, Vector3(0.0, y_bot, 0.0), mats["verdigris"], Vector3.ZERO, 14)
	_add_cyl(grp, "GaugeTopCap", 0.34, 0.36, 0.28, Vector3(0.0, y_bot + col_h, 0.0), mats["brass"], Vector3.ZERO, 14)
	_add_cyl(grp, "GlassSightTube", 0.18, 0.18, col_h - 0.2, Vector3(0.0, y_mid, 0.0), mats["glass"], Vector3.ZERO, 16, false)

	# Internal water column reflecting water_level_m (0.0 .. 4.0m -> scaled visibly into -3.2 .. +8.8m)
	var fill_h := maxf(0.4, (water_level_m / 4.0) * 12.0)
	_add_cyl(grp, "LiquidColumnFill", 0.13, 0.13, fill_h,
		Vector3(0.0, y_bot + 0.15 + fill_h * 0.5, 0.0), mats["water"], Vector3.ZERO, 14, false)

	# Side porcelain water-gauge scale board with W0/W1/W2/W3 brass marker rings
	_add_box(grp, "PorcelainGaugeBoard", Vector3(0.06, col_h - 0.4, 0.42),
		Vector3(0.24, y_mid, 0.0), mats["porcelain"], Vector3.ZERO, false)
	var mark_ys: Array[float] = [-3.0, 0.6, 4.2, 8.6]
	for mi in range(mark_ys.size()):
		var my: float = mark_ys[mi]
		_add_torus(grp, "WaterMarkRing_W%d" % mi, 0.19, 0.24, Vector3(0.0, my, 0.0), mats["brass"])
		_add_box(grp, "ScaleTick_W%d" % mi, Vector3(0.08, 0.07, 0.38), Vector3(0.27, my, 0.0), mats["brass"], Vector3.ZERO, false)

# ── 5. MultiMeshInstance3D: Flange Bolts + Top Wellhead Grating Bars (>=150) ─

func _build_multimesh_bolts_and_grating(mats: Dictionary, bolt_xforms: Array[Transform3D]) -> void:
	var grp := _make_group("BatchedBoltsAndWellheadGrating")
	var cx := shaft_center_xz.x
	var cz := shaft_center_xz.y

	# 5a. Flange Bolts MultiMeshInstance3D
	var mm_bolts := MultiMesh.new()
	mm_bolts.transform_format = MultiMesh.TRANSFORM_3D
	var bolt_mesh := CylinderMesh.new()
	bolt_mesh.top_radius = 0.028
	bolt_mesh.bottom_radius = 0.028
	bolt_mesh.height = 0.08
	bolt_mesh.radial_segments = 6
	mm_bolts.mesh = bolt_mesh
	mm_bolts.instance_count = bolt_xforms.size()
	for idx in range(bolt_xforms.size()):
		mm_bolts.set_instance_transform(idx, bolt_xforms[idx])

	var mmi_bolts := MultiMeshInstance3D.new()
	mmi_bolts.name = "WallFlangeBoltsMultiMesh"
	mmi_bolts.multimesh = mm_bolts
	mmi_bolts.material_override = mats["verdigris"]
	mmi_bolts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi_bolts)

	# 5b. Top Cast-Iron Wellhead Grating Bars MultiMeshInstance3D (y = +24.05m)
	var grate_xforms: Array[Transform3D] = []
	var y_grate := 24.05
	var grid_span := 11.2
	var bar_count_per_axis := 28 # 28 X-bars + 28 Z-bars = 56 heavy bars
	var step := grid_span / float(bar_count_per_axis - 1)
	for i in range(bar_count_per_axis):
		var offset := -grid_span * 0.5 + float(i) * step
		# X-aligned bar
		grate_xforms.append(Transform3D(Basis.IDENTITY, Vector3(cx, y_grate, cz + offset)))
		# Z-aligned cross bar (rotated 90 deg around Y)
		grate_xforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(cx + offset, y_grate + 0.05, cz)))

	var mm_grate := MultiMesh.new()
	mm_grate.transform_format = MultiMesh.TRANSFORM_3D
	var bar_mesh := BoxMesh.new()
	bar_mesh.size = Vector3(grid_span, 0.08, 0.07)
	mm_grate.mesh = bar_mesh
	mm_grate.instance_count = grate_xforms.size() # 56 bars; combined with ~156 bolts => >210 instances
	for idx in range(grate_xforms.size()):
		mm_grate.set_instance_transform(idx, grate_xforms[idx])

	var mmi_grate := MultiMeshInstance3D.new()
	mmi_grate.name = "WellheadGratingBarsMultiMesh"
	mmi_grate.multimesh = mm_grate
	mmi_grate.material_override = mats["verdigris"]
	mmi_grate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	grp.add_child(mmi_grate)
