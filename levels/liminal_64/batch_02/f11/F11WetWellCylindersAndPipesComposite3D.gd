@tool
class_name F11WetWellCylindersAndPipesComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F11 · 克罗斯内斯蒸汽泵站“铸铁大教堂”（S05-04，24×32×24m）—
## 1) E-1(-4m) 砖拱蓄水涵洞干道、飞轮底坑外缘廊、2.2m 泵坑避险槽、24° 集水井逃生坡（变体 C 排污闸崩开露总管检修道）
## 2) E0(0m) 八角柱廊浅灰水磨石底面、4 组大型铸铁立式蒸汽汽缸机座与 0.5m 实心飞轮围堰（带 24mm 亮钢倒角）
## 3) 4 根铸铁柱巨幅白瓷搪瓷水位尺 + 双面黄铜气压表（变体 C 碎裂）+ 红铜/青铜双色明管直指 F04/F10/F12/F15

const F11Mat := preload("res://levels/liminal_64/batch_02/f11/F11Materials.gd")

@export_group("Variant State")
@export_enum("A_Canonical", "B_FullPumpWaterW3", "C_CyanFlameValveBlast") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			mesh_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [variant_mode]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(24.0, 0.0, 0.0)),
		to_plan(Vector3(24.0, 0.0, 32.0)),
		to_plan(Vector3(0.0, 0.0, 32.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"green_iron": F11Mat.victorian_green_iron(),
		"ochre_iron": F11Mat.ochre_red_iron(),
		"brick_well": F11Mat.dark_brick_well(),
		"terrazzo": F11Mat.terrazzo_grating_floor(),
		"bright_steel": F11Mat.machined_bright_steel(),
		"brass": F11Mat.brass_valve_enamel(),
		"enamel": F11Mat.enamel_gauge(),
		"copper": F11Mat.copper_pipe(),
		"bronze": F11Mat.bronze_pipe(),
		"water": F11Mat.pump_well_water(),
		"cyan_flame": F11Mat.cyan_flame_glow(),
	}

	_build_em1_wet_well_culvert_and_escape_ramp(mats)
	_build_e0_terrazzo_cylinders_and_cofferdam(mats)
	_build_gauges_and_dual_metal_bus_pipes(mats)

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

func _add_cyl(parent: Node3D, node_name: String, top_r: float, bot_r: float, height: float, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO, radial_segs: int = 20, cast_shadow: bool = true) -> MeshInstance3D:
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

func _add_walkable_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material, rot_deg: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.name = node_name
	sb.position = pos
	sb.rotation_degrees = rot_deg
	sb.add_to_group(&"walkable")
	parent.add_child(sb)
	_add_box(sb, "Mesh", size, Vector3.ZERO, mat)
	var col := CollisionShape3D.new()
	col.name = "Col"
	var bx := BoxShape3D.new()
	bx.size = size
	col.shape = bx
	sb.add_child(col)
	return sb

# ── 1. E-1(-4m) Wet Well Culvert, 2.2m Safe Alcove & 24-deg Escape Ramp ──────

func _build_em1_wet_well_culvert_and_escape_ramp(mats: Dictionary) -> void:
	var grp := _make_group("Em1_WetWellAndCulvert")
	var is_var_b := (variant_mode == 1)
	var is_var_c := (variant_mode == 2)

	# Full E-1 culvert & perimeter walkways flanking central sump shear pit (walkable)
	_add_walkable_box(grp, "Em1_CulvertMain_W", Vector3(8.0, 0.60, 32.0), Vector3(4.0, -4.30, 16.0), mats["brick_well"])
	_add_walkable_box(grp, "Em1_CulvertMain_E", Vector3(8.0, 0.60, 32.0), Vector3(20.0, -4.30, 16.0), mats["brick_well"])
	_add_walkable_box(grp, "Em1_FlywheelRim_N", Vector3(8.0, 0.60, 9.0), Vector3(12.0, -4.30, 4.5), mats["brick_well"])
	_add_walkable_box(grp, "Em1_FlywheelRim_S", Vector3(8.0, 0.60, 9.0), Vector3(12.0, -4.30, 27.5), mats["brick_well"])
	# Deep central pump sump floor at y = -4.6m
	_add_walkable_box(grp, "Em1_CentralSumpBed", Vector3(8.2, 0.60, 14.2), Vector3(12.0, -4.90, 16.0), mats["brick_well"])

	# Brick culvert arch ribs framing East/West F11_E/W_Em1 ports (z = 13..19)
	for ax: float in [1.2, 4.8, 19.2, 22.8]:
		_add_box(grp, "CulvertArchPier_N_%d" % int(ax), Vector3(0.65, 3.6, 0.85), Vector3(ax, -2.2, 12.6), mats["brick_well"])
		_add_box(grp, "CulvertArchPier_S_%d" % int(ax), Vector3(0.65, 3.6, 0.85), Vector3(ax, -2.2, 19.4), mats["brick_well"])
		_add_box(grp, "CulvertArchLintel_%d" % int(ax), Vector3(0.65, 0.55, 7.6), Vector3(ax, -0.55, 16.0), mats["brick_well"])

	# 2.2m High Pump-Pit Safe Refuge Alcove (North of central sump: x = 9.0..15.0, z = 7.4..9.6)
	var alcove := _make_group("PumpPitSafeRefugeAlcove_220cm", grp)
	alcove.position = Vector3(12.0, -4.0, 8.2)
	_add_walkable_box(alcove, "RefugeFloor", Vector3(5.6, 0.24, 2.2), Vector3(0.0, 0.12, 0.0), mats["terrazzo"])
	_add_box(alcove, "RefugeRoofSlab", Vector3(6.2, 0.48, 2.4), Vector3(0.0, 2.44, 0.0), mats["brick_well"])
	_add_box(alcove, "RefugeSideW", Vector3(0.55, 2.2, 2.2), Vector3(-2.95, 1.10, 0.0), mats["brick_well"])
	_add_box(alcove, "RefugeSideE", Vector3(0.55, 2.2, 2.2), Vector3(2.95, 1.10, 0.0), mats["brick_well"])
	_add_box(alcove, "RefugeSteelLip", Vector3(5.6, 0.08, 0.10), Vector3(0.0, 2.20, 1.18), mats["bright_steel"], Vector3.ZERO, false)

	# Drainage Sluice Gate & Main-Pipe Maintenance Tunnel (West culvert alcove x = 2.4, z = 22.5)
	var sluice := _make_group("DrainageSluiceGate", grp)
	sluice.position = Vector3(2.4, -4.0, 22.5)
	_add_box(sluice, "SluiceFrame_N", Vector3(0.45, 3.2, 0.45), Vector3(0.0, 1.6, -1.45), mats["green_iron"])
	_add_box(sluice, "SluiceFrame_S", Vector3(0.45, 3.2, 0.45), Vector3(0.0, 1.6, 1.45), mats["green_iron"])
	_add_box(sluice, "SluiceHeader", Vector3(0.55, 0.42, 3.35), Vector3(0.0, 3.25, 0.0), mats["green_iron"])
	_add_walkable_box(sluice, "MainPipeServiceWalk", Vector3(4.2, 0.40, 2.6), Vector3(-2.1, -0.20, 0.0), mats["terrazzo"])
	if is_var_c:
		# Variant C: Cyan-flame blast blew the rusted sluice gate off its tracks, exposing the service tunnel
		_add_box(sluice, "BlastedGateLeaf", Vector3(0.24, 2.6, 2.5),
			Vector3(1.45, 0.42, 1.35), mats["ochre_iron"], Vector3(14.0, 32.0, 74.0))
		_add_box(sluice, "CyanBlastScorch", Vector3(0.20, 1.8, 2.4),
			Vector3(0.18, 1.25, 0.0), mats["cyan_flame"], Vector3.ZERO, false)
	else:
		# Variant A/B: Rusted sluice gate sealed shut
		_add_box(sluice, "SealedGateLeaf", Vector3(0.24, 2.95, 2.55), Vector3(0.0, 1.48, 0.0), mats["ochre_iron"])
		_add_cyl(sluice, "GateSpindle", 0.045, 0.045, 1.4, Vector3(0.0, 3.7, 0.0), mats["bright_steel"], Vector3.ZERO, 10)
		var gsb := StaticBody3D.new()
		gsb.name = "SealedGateCol"
		sluice.add_child(gsb)
		var gcol := CollisionShape3D.new()
		gcol.name = "Col"
		var gbx := BoxShape3D.new()
		gbx.size = Vector3(0.40, 3.0, 2.6)
		gcol.shape = gbx
		gcol.position = Vector3(0.0, 1.5, 0.0)
		gsb.add_child(gcol)

	# 24-degree Sump Escape Ramp ascending from E-1(-4.0m) to E0(0.0m) along East wall (x = 21.4)
	# Rise = 4.0m, Horizontal run = 9.0m -> atan(4/9) = 23.96 deg <= 24 deg, slope len = 9.849m
	var ramp_deg := rad_to_deg(atan2(4.0, 9.0))
	var ramp_len := 9.849
	_add_walkable_box(grp, "SumpEscapeRamp_24deg", Vector3(2.2, 0.42, ramp_len),
		Vector3(21.4, -2.20, 8.5), mats["terrazzo"], Vector3(ramp_deg, 0.0, 0.0))
	_add_box(grp, "EscapeRampHandrail_W", Vector3(0.08, 0.96, ramp_len),
		Vector3(20.35, -1.55, 8.5), mats["green_iron"], Vector3(ramp_deg, 0.0, 0.0))

	# Sump water surface (SHADOW_CASTING_SETTING_OFF): Variant B floods to W2/W3 (-1.6m)
	var water_y := -1.60 if is_var_b else -3.72
	_add_box(grp, "WetWellWaterSurface", Vector3(8.0, 0.08, 14.0),
		Vector3(12.0, water_y, 16.0), mats["water"], Vector3.ZERO, false)

# ── 2. E0(0m) Terrazzo Deck, 4 Vertical Steam Cylinders & 0.5m Cofferdam ─────

func _build_e0_terrazzo_cylinders_and_cofferdam(mats: Dictionary) -> void:
	var grp := _make_group("E0_TerrazzoCylindersAndCofferdam")

	# E0 pale-gray terrazzo colonnade floor framing the central flywheel & pump well (walkable)
	_add_walkable_box(grp, "E0_Terrazzo_N", Vector3(24.0, 0.56, 10.0), Vector3(12.0, -0.28, 5.0), mats["terrazzo"])
	_add_walkable_box(grp, "E0_Terrazzo_S", Vector3(24.0, 0.56, 10.0), Vector3(12.0, -0.28, 27.0), mats["terrazzo"])
	_add_walkable_box(grp, "E0_Terrazzo_W", Vector3(8.0, 0.56, 12.0), Vector3(4.0, -0.28, 16.0), mats["terrazzo"])
	_add_walkable_box(grp, "E0_Terrazzo_E", Vector3(8.0, 0.56, 12.0), Vector3(20.0, -0.28, 16.0), mats["terrazzo"])

	# 0.5m solid masonry flywheel cofferdam curb around central pit (x = 8..16, z = 10..22) with 24mm bright-steel bevels
	var curbs: Array[Dictionary] = [
		# N / S curbs are split around the 1.6m gap (x 10.0..11.6) that admits the pit service bridge.
		{"n": "Cofferdam_N_W", "s": Vector3(2.25, 1.05, 0.50), "p": Vector3(8.875, 0.525, 9.75)},
		{"n": "Cofferdam_N_E", "s": Vector3(4.65, 1.05, 0.50), "p": Vector3(13.925, 0.525, 9.75)},
		{"n": "Cofferdam_S_W", "s": Vector3(2.25, 1.05, 0.50), "p": Vector3(8.875, 0.525, 22.25)},
		{"n": "Cofferdam_S_E", "s": Vector3(4.65, 1.05, 0.50), "p": Vector3(13.925, 0.525, 22.25)},
		{"n": "Cofferdam_W", "s": Vector3(0.50, 1.05, 12.0), "p": Vector3(7.75, 0.525, 16.0)},
		{"n": "Cofferdam_E", "s": Vector3(0.50, 1.05, 12.0), "p": Vector3(16.25, 0.525, 16.0)},
	]
	for cb in curbs:
		var cname: String = cb["n"]
		var csize: Vector3 = cb["s"]
		var cpos: Vector3 = cb["p"]
		_add_box(grp, cname, csize, cpos, mats["brick_well"])
		# 24mm bright-steel machined bevel coping along top edge
		_add_box(grp, cname + "_BrightBevel", Vector3(csize.x + 0.05, 0.06, csize.z + 0.05),
			cpos + Vector3(0.0, 0.54, 0.0), mats["bright_steel"], Vector3.ZERO, false)
		var csb := StaticBody3D.new()
		csb.name = cname + "_Col"
		grp.add_child(csb)
		var ccol := CollisionShape3D.new()
		ccol.name = "Col"
		var cbx := BoxShape3D.new()
		cbx.size = csize
		ccol.shape = cbx
		ccol.position = cpos
		csb.add_child(ccol)

	# Pit service bridge: 1.2m cast-iron grating gangway from the north terrazzo deck to the south one,
	# crossing the flywheel pit beside the flywheel disc (x 11.57..12.43). It puts the hub anchor
	# (12, 0, 16) within a step of walkable E0 floor. Side rails carry collision so nobody drops into the sealed pit.
	var br_x0 := 10.2
	var br_x1 := 11.4
	var br_len := 12.5
	var br := _add_walkable_box(grp, "PitServiceBridge", Vector3(br_x1 - br_x0, 0.30, br_len), Vector3(0.5 * (br_x0 + br_x1), -0.15, 16.0), mats["terrazzo"])
	_add_box(br, "BridgeIBeam_W", Vector3(0.12, 0.40, br_len), Vector3(-0.54, -0.30, 0.0), mats["green_iron"])
	_add_box(br, "BridgeIBeam_E", Vector3(0.12, 0.40, br_len), Vector3(0.54, -0.30, 0.0), mats["green_iron"])
	for rail_sx: float in [-1.0, 1.0]:
		var rtag := "W" if rail_sx < 0.0 else "E"
		var rail_x: float = 0.5 * (br_x0 + br_x1) + rail_sx * 0.56
		_add_box(grp, "BridgeRailTop_%s" % rtag, Vector3(0.06, 0.06, 12.0), Vector3(rail_x, 1.05, 16.0), mats["brass"])
		_add_box(grp, "BridgeRailMid_%s" % rtag, Vector3(0.04, 0.04, 12.0), Vector3(rail_x, 0.55, 16.0), mats["green_iron"])
		for pz in range(7):
			_add_box(grp, "BridgeRailPost_%s_%d" % [rtag, pz], Vector3(0.07, 1.05, 0.07), Vector3(rail_x, 0.525, 10.0 + float(pz) * 2.0), mats["green_iron"])
		var rsb := StaticBody3D.new()
		rsb.name = "BridgeRailCol_%s" % rtag
		grp.add_child(rsb)
		var rcol := CollisionShape3D.new()
		rcol.name = "Col"
		var rbx := BoxShape3D.new()
		rbx.size = Vector3(0.08, 1.05, 12.0)
		rcol.shape = rbx
		rcol.position = Vector3(rail_x, 0.525, 16.0)
		rsb.add_child(rcol)

	# 4 Large Victorian Cast-Iron Vertical Steam Cylinders (NW / NE / SW / SE quadrants)
	var cyl_coords: Array[Vector3] = [
		Vector3(5.6, 0.0, 10.5),
		Vector3(18.4, 0.0, 10.5),
		Vector3(5.6, 0.0, 21.5),
		Vector3(18.4, 0.0, 21.5),
	]
	for ci in range(cyl_coords.size()):
		var cp: Vector3 = cyl_coords[ci]
		var cyl := _make_group("SteamCylinder_%02d" % ci, grp)
		cyl.position = cp
		# Heavy stepped cast-iron bedplate + bright-steel 24mm chamfer lip
		_add_box(cyl, "Bedplate", Vector3(2.8, 0.45, 2.8), Vector3(0.0, 0.225, 0.0), mats["green_iron"])
		_add_box(cyl, "BedplateSteelLip", Vector3(2.86, 0.05, 2.86), Vector3(0.0, 0.46, 0.0), mats["bright_steel"], Vector3.ZERO, false)
		# Main vertical steam cylinder barrel (diameter 2.1m, height 3.4m) + ochre-red stiffening bands
		_add_cyl(cyl, "CylinderJacket", 1.05, 1.08, 3.40, Vector3(0.0, 2.15, 0.0), mats["green_iron"], Vector3.ZERO, 24)
		_add_cyl(cyl, "OchreFlange_Bot", 1.18, 1.18, 0.18, Vector3(0.0, 0.85, 0.0), mats["ochre_iron"], Vector3.ZERO, 24)
		_add_cyl(cyl, "OchreFlange_Top", 1.20, 1.20, 0.22, Vector3(0.0, 3.78, 0.0), mats["ochre_iron"], Vector3.ZERO, 24)
		# Top stuffing-box gland & machined steel piston rod ascending to E1/E2 rocker beam
		_add_cyl(cyl, "BrassPackingGland", 0.42, 0.46, 0.35, Vector3(0.0, 4.05, 0.0), mats["brass"], Vector3.ZERO, 16)
		_add_cyl(cyl, "SteelPistonRod", 0.14, 0.14, 5.20, Vector3(0.0, 6.75, 0.0), mats["bright_steel"], Vector3.ZERO, 14)
		# Side steam slide-valve chest & TorusMesh brass handwheel
		var side_dir := 1.0 if cp.x < 12.0 else -1.0
		_add_box(cyl, "SlideValveChest", Vector3(0.68, 1.85, 0.88), Vector3(side_dir * 1.18, 2.15, 0.0), mats["ochre_iron"])
		_add_torus(cyl, "SteamValveWheel", 0.24, 0.31, Vector3(side_dir * 1.66, 2.15, 0.0), mats["brass"], Vector3(0.0, 0.0, 90.0))

# ── 3. Enamel Water Gauges, Dual Pressure Dials & Copper/Bronze Bus Pipes ────

func _build_gauges_and_dual_metal_bus_pipes(mats: Dictionary) -> void:
	var grp := _make_group("GaugesAndDualMetalPipes")
	var is_var_c := (variant_mode == 2)

	# 4 Core Cast-Iron Columns bearing Giant White Enamel Water-Level Scales + Double-Sided Brass Pressure Gauges
	var gauge_cols: Array[Vector3] = [
		Vector3(8.0, 0.0, 10.0),
		Vector3(16.0, 0.0, 10.0),
		Vector3(16.0, 0.0, 22.0),
		Vector3(8.0, 0.0, 22.0),
	]
	for gi in range(gauge_cols.size()):
		var gp: Vector3 = gauge_cols[gi]
		var gnode := _make_group("ColumnGaugeSet_%d" % gi, grp)
		gnode.position = gp
		var inward_x := 0.56 if gp.x < 12.0 else -0.56

		# Giant White Porcelain Enamel Water-Level Scale (y = -3.4m .. +5.0m, height 8.4m)
		_add_box(gnode, "EnamelScaleBack", Vector3(0.10, 8.4, 0.62), Vector3(inward_x, 0.8, 0.0), mats["green_iron"])
		_add_box(gnode, "EnamelScaleFace", Vector3(0.04, 8.2, 0.52), Vector3(inward_x + signf(inward_x) * 0.06, 0.8, 0.0), mats["enamel"], Vector3.ZERO, false)
		for ti in range(9):
			var ty := -3.0 + float(ti) * 1.0
			_add_box(gnode, "LevelTick_%d" % ti, Vector3(0.04, 0.06, 0.44),
				Vector3(inward_x + signf(inward_x) * 0.085, ty, 0.0), mats["ochre_iron"], Vector3.ZERO, false)

		# Double-Sided Brass Pressure Gauge Dial at y = 2.45m (shattered & crooked in Variant C)
		var dial_grp := _make_group("DualPressureDial", gnode)
		dial_grp.position = Vector3(inward_x + signf(inward_x) * 0.34, 2.45, 0.0)
		if is_var_c:
			dial_grp.rotation_degrees = Vector3(24.0, 0.0, -32.0)
		_add_cyl(dial_grp, "DialBezel", 0.36, 0.36, 0.16, Vector3.ZERO, mats["brass"], Vector3(90.0, 0.0, 0.0), 20)
		var face_mat: Material = mats["brick_well"] if is_var_c else mats["enamel"]
		_add_cyl(dial_grp, "DialFace_N", 0.30, 0.30, 0.03, Vector3(0.0, 0.0, -0.085), face_mat, Vector3(90.0, 0.0, 0.0), 18, false)
		_add_cyl(dial_grp, "DialFace_S", 0.30, 0.30, 0.03, Vector3(0.0, 0.0, 0.085), face_mat, Vector3(90.0, 0.0, 0.0), 18, false)

	# 4 Exposed Copper (Steam/Pressure -> F10/F15) & Bronze (Water -> F04/F12) Bus Main Pipes
	# 1) Bronze Water Main -> F04 (East wall x = 22.6, vertical & horizontal run to F11_E_Em1)
	_build_bus_pipe_run(grp, "BronzePipe_to_F04", Vector3(22.6, 4.0, 16.0), 16.0, mats["bronze"], mats, false)
	# 2) Bronze Water Main -> F12 (South wall z = 30.6, vertical & horizontal run)
	_build_bus_pipe_run(grp, "BronzePipe_to_F12", Vector3(12.0, 5.5, 30.6), 17.0, mats["bronze"], mats, false)
	# 3) Copper Pressure Main -> F10 (North wall z = 1.4; ruptured in Variant C)
	_build_bus_pipe_run(grp, "CopperPipe_to_F10", Vector3(12.0, 5.5, 1.4), 17.0, mats["copper"], mats, is_var_c)
	# 4) Copper Pressure Main -> F15 (West wall x = 1.4)
	_build_bus_pipe_run(grp, "CopperPipe_to_F15", Vector3(1.4, 4.0, 16.0), 16.0, mats["copper"], mats, false)

func _build_bus_pipe_run(parent: Node3D, node_name: String, pos: Vector3, height: float, pipe_mat: Material, mats: Dictionary, ruptured: bool) -> void:
	var p := _make_group(node_name, parent)
	p.position = pos
	if ruptured:
		# Split ruptured main steam pipe with cyan/steam gap in Variant C
		_add_cyl(p, "PipeLower", 0.24, 0.24, height * 0.44, Vector3(0.0, -height * 0.28, 0.0), pipe_mat, Vector3.ZERO, 16)
		_add_cyl(p, "PipeUpper", 0.24, 0.24, height * 0.44, Vector3(0.18, height * 0.28, 0.0), pipe_mat, Vector3(0.0, 0.0, -7.0), 16)
		_add_cyl(p, "RuptureGlow", 0.20, 0.20, 0.45, Vector3(0.06, 0.0, 0.0), mats["cyan_flame"], Vector3.ZERO, 12, false)
	else:
		_add_cyl(p, "PipeShaft", 0.24, 0.24, height, Vector3.ZERO, pipe_mat, Vector3.ZERO, 16)

	for fi in range(5):
		var fy := -height * 0.42 + float(fi) * (height * 0.21)
		_add_cyl(p, "BrassFlange_%d" % fi, 0.34, 0.34, 0.12, Vector3(0.0, fy, 0.0), mats["brass"], Vector3.ZERO, 14)
	_add_torus(p, "MainHandwheel", 0.24, 0.32, Vector3(0.0, -height * 0.18, 0.42), mats["brass"], Vector3(90.0, 0.0, 0.0))
