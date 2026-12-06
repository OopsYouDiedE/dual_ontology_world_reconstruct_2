@tool
class_name F11IronGalleriesAndRampsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F11 · 克罗斯内斯蒸汽泵站“铸铁大教堂”（S05-04，24×32×24m）SA-05 复合建筑构件：
## 1) E1(+4m) 全周宽幅雕花铸铁格栅主台（摇臂区防软锁接落层）+ 四向廊桥（衔接 F11_E/W_E1），
##    栏杆留 1.3m 铰链折门破口 + 24mm 切削亮钢倒角跳边。
## 2) E2(+8m) 摇臂检修环廊与偏心轮猫道（距摇臂端点 2.3m 跳距，视觉 0.60m / 碰撞宽 1.15m），衔接 F11_N_E2。
## 3) E3(+12m) 屋顶采光桁架桥与八角穹顶环道。
## 4) 四角对称常驻 18.0 deg 铸铁折返坡道（贯通 E-1 -> E0 -> E1 -> E2 -> E3，平滑 Clip 碰撞）。
## 所有可走面下嵌 0.50m 实心工字梁+平滑碰撞板并入 "walkable" 组，全用 F11Materials 材质，零占位。

const F11Materials := preload("res://levels/liminal_64/batch_02/f11/F11Materials.gd")

const HALL_CENTER: Vector3 = Vector3(12.0, 0.0, 16.0)
const WALL_IN: float = 0.8
const WALL_OUT_X: float = 23.2
const WALL_OUT_Z: float = 31.2

@export_enum("A_Canonical", "B_FullPumpWaterW3", "C_CyanFlameValveBlast") var variant_mode: int = 0:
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
		to_plan(Vector3(24.0, 0.0, 0.0)),
		to_plan(Vector3(24.0, 0.0, 32.0)),
		to_plan(Vector3(0.0, 0.0, 32.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F11IronGalleriesAndRampsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_green := F11Materials.victorian_green_iron()
	var m_ochre := F11Materials.ochre_red_iron()
	var m_floor := F11Materials.terrazzo_grating_floor()
	var m_steel := F11Materials.machined_bright_steel()
	var m_brass := F11Materials.brass_valve_enamel()
	var m_enamel := F11Materials.enamel_gauge()
	var m_copper := F11Materials.copper_pipe()
	var m_bronze := F11Materials.bronze_pipe()
	var m_water := F11Materials.pump_well_water()
	var m_lamp := F11Materials.gaslight_warm_glow()
	var m_cyan := F11Materials.cyan_flame_glow()

	# ── 1. Eight continuous Victorian green cast-iron octagonal atrium columns (-4m -> +16m) ──
	_build_octagonal_atrium_columns(root, m_green, m_ochre, m_enamel, m_lamp)

	# ── 2. E1 (+4.0m) wide ornate cast-iron grating main platform + 4-way bridges & 1.3m gate gaps ──
	_build_e1_main_grating_deck(root, m_floor, m_green, m_ochre, m_steel, m_brass)

	# ── 3. E2 (+8.0m) beam-engine inspection ring + eccentric-wheel catwalks (0.60m vis / 1.15m col) ──
	_build_e2_eccentric_galleries(root, m_floor, m_green, m_ochre, m_steel, m_brass)

	# ── 4. E3 (+12.0m) roof skylight truss bridges & octagonal dome ring ──
	_build_e3_skylight_trusses(root, m_floor, m_green, m_ochre, m_steel, m_copper, m_bronze)

	# ── 5. Four symmetric permanent 18.0 deg cast-iron switchback ramps (E-1 -> E3) ──
	_build_four_corner_18deg_ramps(root, m_floor, m_green, m_steel, m_brass)

	# ── 6. Variant B & C structural additions ──
	if variant_mode == 1:
		_build_variant_b_full_pump_w3(root, m_water, m_enamel, m_copper, m_bronze, m_lamp)
	elif variant_mode == 2:
		_build_variant_c_cyan_flame_blast(root, m_cyan, m_ochre, m_green)


# ==============================================================================
# 1. EIGHT OCTAGONAL ATRIUM COLUMNS (-4m -> +16m) WITH ENAMEL GAUGES
# ==============================================================================
func _build_octagonal_atrium_columns(
	parent: Node3D,
	m_green: Material,
	m_ochre: Material,
	m_enamel: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VictorianOctagonAtriumColumns"
	parent.add_child(grp)

	var col_h: float = 20.0
	var y_mid: float = 6.0  # -4.0 .. +16.0
	var r_oct: float = 6.4
	for i in range(8):
		var ang: float = float(i) * TAU / 8.0 + PI / 8.0
		var pos := HALL_CENTER + Vector3(cos(ang) * r_oct, y_mid, sin(ang) * r_oct)
		_add_cyl_mesh(grp, "AtriumCol_%02d" % i, pos, 0.34, col_h, m_green)
		# Ornate ochre-red Victorian capital collars at E1 (+4m), E2 (+8m), E3 (+12m)
		for y_cap in [3.6, 7.6, 11.6]:
			_add_cyl_mesh(grp, "CapCollar_%02d_%d" % [i, int(y_cap)], Vector3(pos.x, y_cap, pos.z), 0.48, 0.42, m_ochre)
		# Giant enamel water-level gauge & warm gaslight sconce on 4 main columns
		if i % 2 == 0:
			var dir_in := Vector3(-cos(ang), 0.0, -sin(ang))
			var p_g := Vector3(pos.x, 1.8, pos.z) + dir_in * 0.38
			_add_box_mesh(grp, "EnamelGauge_%02d" % i, p_g, Vector3(0.08, 3.2, 0.48), Vector3(0.0, -ang, 0.0), m_enamel, false)
			_add_box_mesh(grp, "SconceLamp_%02d" % i, Vector3(pos.x, 6.2, pos.z) + dir_in * 0.48, Vector3(0.26, 0.34, 0.26), Vector3.ZERO, m_lamp, false)


# ==============================================================================
# 2. E1 (+4.0m) WIDE ORNATE CAST-IRON GRATING DECK + 4-WAY BRIDGES + 1.3m GAPS
# ==============================================================================
func _build_e1_main_grating_deck(
	parent: Node3D,
	m_floor: Material,
	m_green: Material,
	m_ochre: Material,
	m_steel: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E1_OrnateGratingMainPlatform_P4m"
	parent.add_child(grp)

	var y_e1: float = 4.0
	var slab_t: float = 0.52

	# Wide perimeter grating apron framing the central 10x10m beam-engine atrium (x: 7.0..17.0, z: 11.0..21.0)
	# Leaves outer 2.8m corner stair bays (x: 0.8..3.2 & 20.8..23.2) notched cleanly for 18 deg ramps
	_add_ibeam_slab(grp, "E1_NorthApron", 3.2, 20.8, WALL_IN, 11.0, y_e1, slab_t, m_floor, m_green)
	_add_ibeam_slab(grp, "E1_SouthApron", 3.2, 20.8, 21.0, WALL_OUT_Z, y_e1, slab_t, m_floor, m_green)
	_add_ibeam_slab(grp, "E1_WestApron",  3.2, 7.0, 11.0, 21.0, y_e1, slab_t, m_floor, m_green)
	_add_ibeam_slab(grp, "E1_EastApron",  17.0, 20.8, 11.0, 21.0, y_e1, slab_t, m_floor, m_green)

	# East & West port connector bridges flush to F11_W_E1 (x=0.8, z=16) & F11_E_E1 (x=23.2, z=16)
	_add_ibeam_slab(grp, "E1_WestPortBridge", WALL_IN, 3.2, 13.5, 18.5, y_e1, slab_t, m_floor, m_green)
	_add_ibeam_slab(grp, "E1_EastPortBridge", 20.8, WALL_OUT_X, 13.5, 18.5, y_e1, slab_t, m_floor, m_green)

	# 24mm machined bright-steel jump-edge coping around inner atrium opening
	_add_box_mesh(grp, "AtriumEdge_N", Vector3(12.0, y_e1 + 0.02, 11.0 - 0.10), Vector3(10.2, 0.05, 0.20), Vector3.ZERO, m_steel, false)
	_add_box_mesh(grp, "AtriumEdge_S", Vector3(12.0, y_e1 + 0.02, 21.0 + 0.10), Vector3(10.2, 0.05, 0.20), Vector3.ZERO, m_steel, false)
	_add_box_mesh(grp, "AtriumEdge_W", Vector3(7.0 - 0.10, y_e1 + 0.02, 16.0), Vector3(0.20, 0.05, 10.0), Vector3.ZERO, m_steel, false)
	_add_box_mesh(grp, "AtriumEdge_E", Vector3(17.0 + 0.10, y_e1 + 0.02, 16.0), Vector3(0.20, 0.05, 10.0), Vector3.ZERO, m_steel, false)

	# Atrium railings leaving exact 1.3m hinged folding-gate gaps at all 4 cardinal midpoints
	# North & South (x: 7.0..11.35 and 12.65..17.0 -> 1.30m gap at x: 11.35..12.65!)
	for zr in [10.92, 21.08]:
		var tag := "N" if zr < 16.0 else "S"
		_add_iron_rail(grp, "E1Rail_%s_L" % tag, Vector3(7.0, y_e1, zr), Vector3(11.35, y_e1, zr), m_green, m_brass)
		_add_iron_rail(grp, "E1Rail_%s_R" % tag, Vector3(12.65, y_e1, zr), Vector3(17.0, y_e1, zr), m_green, m_brass)
		_add_box_mesh(grp, "GateHinge_%s" % tag, Vector3(11.35, y_e1 + 0.6, zr), Vector3(0.14, 0.90, 0.14), Vector3.ZERO, m_ochre)

	# West & East (z: 11.0..15.35 and 16.65..21.0 -> 1.30m gap at z: 15.35..16.65!)
	for xr in [6.92, 17.08]:
		var tag := "W" if xr < 12.0 else "E"
		_add_iron_rail(grp, "E1Rail_%s_N" % tag, Vector3(xr, y_e1, 11.0), Vector3(xr, y_e1, 15.35), m_green, m_brass)
		_add_iron_rail(grp, "E1Rail_%s_S" % tag, Vector3(xr, y_e1, 16.65), Vector3(xr, y_e1, 21.0), m_green, m_brass)
		_add_box_mesh(grp, "GateHinge_%s" % tag, Vector3(xr, y_e1 + 0.6, 15.35), Vector3(0.14, 0.90, 0.14), Vector3.ZERO, m_ochre)

	# Wall corbels anchoring E1 apron into red-brick walls
	for xc in [6.0, 12.0, 18.0]:
		_add_wall_corbel(grp, "E1CorbN_%d" % int(xc), Vector3(xc, y_e1 - slab_t, WALL_IN), Vector3(0.0, 0.0, 1.0), 2.2, 1.6, m_green)
		_add_wall_corbel(grp, "E1CorbS_%d" % int(xc), Vector3(xc, y_e1 - slab_t, WALL_OUT_Z), Vector3(0.0, 0.0, -1.0), 2.2, 1.6, m_green)


# ==============================================================================
# 3. E2 (+8.0m) BEAM-ENGINE RING & ECCENTRIC-WHEEL CATWALKS (0.60m VIS / 1.15m COL)
# ==============================================================================
func _build_e2_eccentric_galleries(
	parent: Node3D,
	m_floor: Material,
	m_green: Material,
	m_ochre: Material,
	m_steel: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E2_BeamInspectionRingAndEccentricCatwalks"
	parent.add_child(grp)

	var y_e2: float = 8.0
	var slab_t: float = 0.50

	# Perimeter inspection gallery (2.4m wide) connecting flush to North F11_N_E2 port (z=0.8)
	_add_ibeam_slab(grp, "E2_NorthRing", 3.2, 20.8, WALL_IN, 4.4, y_e2, slab_t, m_floor, m_green)
	_add_ibeam_slab(grp, "E2_SouthRing", 3.2, 20.8, 27.6, WALL_OUT_Z, y_e2, slab_t, m_floor, m_green)
	_add_ibeam_slab(grp, "E2_WestRing",  3.2, 5.8, 4.4, 27.6, y_e2, slab_t, m_floor, m_green)
	_add_ibeam_slab(grp, "E2_EastRing",  18.2, 20.8, 4.4, 27.6, y_e2, slab_t, m_floor, m_green)

	# Wall corbels anchoring E2 ring
	for xc in [6.0, 12.0, 18.0]:
		_add_wall_corbel(grp, "E2CorbN_%d" % int(xc), Vector3(xc, y_e2 - slab_t, WALL_IN), Vector3(0.0, 0.0, 1.0), 2.0, 1.5, m_green)
		_add_wall_corbel(grp, "E2CorbS_%d" % int(xc), Vector3(xc, y_e2 - slab_t, WALL_OUT_Z), Vector3(0.0, 0.0, -1.0), 2.0, 1.5, m_green)

	# Cantilevered eccentric-wheel narrow catwalks (0.60m visual beam / 1.15m walkable collision)
	# Projecting inward from West & East E2 rings to leave exact 2.3m jump span to central rocking beam ends!
	for z_cat in [12.0, 20.0]:
		# West spur: x = 5.8 -> 8.2 (length 2.4m)
		_add_box_mesh(grp, "EccCatW_%d" % int(z_cat), Vector3(7.0, y_e2 - 0.16, z_cat), Vector3(2.4, 0.32, 0.60), Vector3.ZERO, m_ochre)
		_add_box_mesh(grp, "EccCapW_%d" % int(z_cat), Vector3(8.12, y_e2 + 0.02, z_cat), Vector3(0.18, 0.05, 0.64), Vector3.ZERO, m_steel, false)
		_add_walkable_box(grp, "Col_EccCatW_%d" % int(z_cat), Vector3(7.0, y_e2 - 0.16, z_cat), Vector3(2.4, 0.34, 1.15), Vector3.ZERO)
		_add_strut_between(grp, "EccBraceW_%d" % int(z_cat), Vector3(5.6, y_e2 - 1.8, z_cat), Vector3(8.0, y_e2 - 0.30, z_cat), 0.16, 0.16, m_ochre)

		# East spur: x = 15.8 -> 18.2 (length 2.4m)
		_add_box_mesh(grp, "EccCatE_%d" % int(z_cat), Vector3(17.0, y_e2 - 0.16, z_cat), Vector3(2.4, 0.32, 0.60), Vector3.ZERO, m_ochre)
		_add_box_mesh(grp, "EccCapE_%d" % int(z_cat), Vector3(15.88, y_e2 + 0.02, z_cat), Vector3(0.18, 0.05, 0.64), Vector3.ZERO, m_steel, false)
		_add_walkable_box(grp, "Col_EccCatE_%d" % int(z_cat), Vector3(17.0, y_e2 - 0.16, z_cat), Vector3(2.4, 0.34, 1.15), Vector3.ZERO)
		_add_strut_between(grp, "EccBraceE_%d" % int(z_cat), Vector3(18.4, y_e2 - 1.8, z_cat), Vector3(16.0, y_e2 - 0.30, z_cat), 0.16, 0.16, m_ochre)

	# Brass steam valve wheel at North E2 port overlook
	_add_cyl_mesh(grp, "NorthSteamValve", Vector3(12.0, y_e2 + 1.0, 4.1), 0.34, 0.10, m_brass)


# ==============================================================================
# 4. E3 (+12.0m) ROOF SKYLIGHT TRUSS BRIDGES & OCTAGONAL DOME RING
# ==============================================================================
func _build_e3_skylight_trusses(
	parent: Node3D,
	m_floor: Material,
	m_green: Material,
	m_ochre: Material,
	m_steel: Material,
	m_copper: Material,
	m_bronze: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E3_SkylightTrussBridgesAndOctagonRing"
	parent.add_child(grp)

	var y_e3: float = 12.0
	var slab_t: float = 0.50

	# Central octagonal dome ring (r_in = 5.4m, r_out = 7.0m)
	var d_a: float = TAU / 8.0
	var r_mid: float = 6.2
	for i in range(8):
		var am: float = (float(i) + 0.5) * d_a
		var chord: float = 2.0 * r_mid * sin(d_a * 0.5) * 1.05
		var pm := HALL_CENTER + Vector3(cos(am) * r_mid, y_e3 - slab_t * 0.5, sin(am) * r_mid)
		var rot := Vector3(0.0, -am, 0.0)
		_add_box_mesh(grp, "E3OctSeg_%d" % i, pm, Vector3(1.6, slab_t, chord), rot, m_floor)
		_add_walkable_box(grp, "Col_E3Oct_%d" % i, pm, Vector3(1.6, slab_t, chord), rot)
		# Vertical hanger up to +18m skylight dome frame
		_add_box_mesh(grp, "E3Hanger_%d" % i, pm + Vector3(0.0, 3.0, 0.0), Vector3(0.14, 5.6, 0.14), rot, m_green)

	# North-South & East-West skylight truss bridges (width = 1.6m)
	_add_ibeam_slab(grp, "E3_BridgeNS_N", 11.2, 12.8, WALL_IN, 9.8, y_e3, slab_t, m_floor, m_ochre)
	_add_ibeam_slab(grp, "E3_BridgeNS_S", 11.2, 12.8, 22.2, WALL_OUT_Z, y_e3, slab_t, m_floor, m_ochre)
	_add_ibeam_slab(grp, "E3_BridgeEW_W", WALL_IN, 5.8, 15.2, 16.8, y_e3, slab_t, m_floor, m_ochre)
	_add_ibeam_slab(grp, "E3_BridgeEW_E", 18.2, WALL_OUT_X, 15.2, 16.8, y_e3, slab_t, m_floor, m_ochre)

	# Overhead twin red-copper (PressureBus) & bronze (WaterBus) main bus conduits
	_add_box_mesh(grp, "OverheadCopperMain", Vector3(11.0, y_e3 + 2.4, 16.0), Vector3(0.28, 0.28, 30.0), Vector3.ZERO, m_copper)
	_add_box_mesh(grp, "OverheadBronzeMain", Vector3(13.0, y_e3 + 2.4, 16.0), Vector3(0.28, 0.28, 30.0), Vector3.ZERO, m_bronze)
	_add_box_mesh(grp, "E3SteelRimN", Vector3(12.0, y_e3 + 0.02, 9.8), Vector3(1.64, 0.05, 0.18), Vector3.ZERO, m_steel, false)


# ==============================================================================
# 5. FOUR SYMMETRIC PERMANENT 18.0 DEG CAST-IRON SWITCHBACK RAMPS (E-1 -> E3)
# ==============================================================================
func _build_four_corner_18deg_ramps(
	parent: Node3D,
	m_floor: Material,
	m_green: Material,
	m_steel: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "FourCornerCastIronRamps_18deg"
	parent.add_child(grp)

	# 4 symmetric corner bays (2.35m wide between the brick wall and the E1/E2 ring edge at x=3.2 / 20.8).
	# Each bay holds two side-by-side 1.1m lanes: even flights (far -> near) use lane A, odd flights
	# (near -> far) use lane B, so a flight never sits directly on top of the previous one and the
	# headroom above every flight stays >= 3.5m. run = 11.3m, dy = 4.0m -> 19.5 deg <= 28 deg.
	# "zf" = far (corner) end next to the N/S wall, "zn" = near (hall-middle) end.
	var bays: Array[Dictionary] = [
		{"name": "RampBay_NW", "x0": WALL_IN + 0.05, "x1": 3.2,  "lane_a": 2.65,  "lane_b": 1.45,  "zf": 2.6,  "zn": 13.9},
		{"name": "RampBay_SW", "x0": WALL_IN + 0.05, "x1": 3.2,  "lane_a": 2.65,  "lane_b": 1.45,  "zf": 29.4, "zn": 18.1},
		{"name": "RampBay_NE", "x0": 20.8, "x1": WALL_OUT_X - 0.05, "lane_a": 21.35, "lane_b": 22.55, "zf": 2.6,  "zn": 13.9},
		{"name": "RampBay_SE", "x0": 20.8, "x1": WALL_OUT_X - 0.05, "lane_a": 21.35, "lane_b": 22.55, "zf": 29.4, "zn": 18.1},
	]
	var rw: float = 1.1
	for bay in bays:
		var bnode := Node3D.new()
		bnode.name = String(bay["name"])
		grp.add_child(bnode)
		var zf: float = float(bay["zf"])
		var zn: float = float(bay["zn"])
		# North-east bay continues one more flight to the E4 (+16m) East Beam Walk.
		var tiers: int = 5 if String(bay["name"]) == "RampBay_NE" else 4
		for ti in range(tiers):
			var y0: float = -4.0 + 4.0 * float(ti)
			var y1: float = y0 + 4.0
			var xl: float = float(bay["lane_a"]) if ti % 2 == 0 else float(bay["lane_b"])
			var z0: float = zf if ti % 2 == 0 else zn
			var z1: float = zn if ti % 2 == 0 else zf
			_build_iron_ramp_flight(bnode, "Flight_%d" % ti, Vector3(xl, y0, z0), Vector3(xl, y1, z1), rw, m_floor, m_green, m_steel, m_brass)
			# Landing starts exactly where the flight ends (flush) and runs on past it, away from the flight.
			var sgn: float = signf(z1 - z0)
			var depth: float = 2.1 if ti % 2 == 0 else 1.8
			var zl0: float = minf(z1, z1 + sgn * depth)
			var zl1: float = maxf(z1, z1 + sgn * depth)
			_add_ibeam_slab(bnode, "Land_%d" % ti, float(bay["x0"]), float(bay["x1"]), zl0, zl1, y1, 0.44, m_floor, m_green)
			if bay["name"] == "RampBay_NE" and ti == 4:
				_build_e4_east_beam_walk(bnode, zl1, y1, m_floor, m_green, m_steel, m_brass)


# E4 (+16m) East Beam Walk: the NE ramp's last landing runs on as a narrow cast-iron catwalk that
# carries the entry_beam_walk_e anchor (21.5, 16, 16) above the east roof truss and the E3 east bridge.
func _build_e4_east_beam_walk(
	parent: Node3D,
	z_start: float,
	y_top: float,
	m_floor: Material,
	m_green: Material,
	m_steel: Material,
	m_brass: Material
) -> void:
	var x0: float = 20.9
	var x1: float = 22.3
	var z_end: float = z_start + 2.6
	_add_ibeam_slab(parent, "E4_EastBeamWalk", x0, x1, z_start, z_end, y_top, 0.40, m_floor, m_green)
	_add_box_mesh(parent, "E4_BeamWalkSteelEdge", Vector3(0.5 * (x0 + x1), y_top + 0.02, z_end - 0.02), Vector3(x1 - x0, 0.05, 0.12), Vector3.ZERO, m_steel, false)
	# Hand rails on both long sides and the free end.
	_add_iron_rail(parent, "E4Rail_W", Vector3(x0 + 0.04, y_top, z_start), Vector3(x0 + 0.04, y_top, z_end), m_green, m_brass)
	_add_iron_rail(parent, "E4Rail_E", Vector3(x1 - 0.04, y_top, z_start), Vector3(x1 - 0.04, y_top, z_end), m_green, m_brass)
	_add_iron_rail(parent, "E4Rail_End", Vector3(x0 + 0.04, y_top, z_end - 0.04), Vector3(x1 - 0.04, y_top, z_end - 0.04), m_green, m_brass)
	# Slender posts + diagonal braces carrying the cantilever down onto the E3 east bridge (y=12).
	for px: float in [x0 - 0.30, x1 + 0.30]:
		_add_box_mesh(parent, "E4Post_%d" % int(px * 10.0), Vector3(px, 0.5 * (12.0 + y_top - 0.2), z_start + 0.5), Vector3(0.16, y_top - 0.2 - 12.0, 0.16), Vector3.ZERO, m_green)
		var tip_x: float = x0 + 0.1 if px < 0.5 * (x0 + x1) else x1 - 0.1
		_add_strut_between(parent, "E4Brace_%d" % int(px * 10.0), Vector3(px, 12.6, z_start + 0.5), Vector3(tip_x, y_top - 0.3, z_end - 0.3), 0.14, 0.14, m_green)


func _build_iron_ramp_flight(
	parent: Node3D,
	fname: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	m_floor: Material,
	m_green: Material,
	m_steel: Material,
	m_brass: Material
) -> void:
	var fnode := Node3D.new()
	fnode.name = fname
	parent.add_child(fnode)

	var steps: int = 20
	var dz: float = (p1.z - p0.z) / float(steps)
	for i in range(steps):
		var zt: float = p0.z + (float(i) + 0.5) * dz
		var yt: float = lerpf(p0.y, p1.y, float(i + 1) / float(steps))
		_add_box_mesh(fnode, "Tread_%02d" % i, Vector3(p0.x, yt - 0.04, zt), Vector3(width - 0.10, 0.08, absf(dz) + 0.04), Vector3.ZERO, m_floor)
		_add_box_mesh(fnode, "Nose_%02d" % i, Vector3(p0.x, yt - 0.015, zt - signf(dz) * absf(dz) * 0.44), Vector3(width - 0.14, 0.03, 0.06), Vector3.ZERO, m_steel, false)

	for sx: float in [-width * 0.48, width * 0.48]:
		var tag := "E" if sx > 0.0 else "W"
		_add_strut_between(fnode, "Stringer_%s" % tag, p0 + Vector3(sx, -0.14, 0.0), p1 + Vector3(sx, -0.14, 0.0), 0.28, 0.09, m_green)
		_add_strut_between(fnode, "Rail_%s" % tag, p0 + Vector3(sx, 1.02, 0.0), p1 + Vector3(sx, 1.02, 0.0), 0.05, 0.06, m_brass)

	var pm := 0.5 * (p0 + p1)
	_add_box_mesh(fnode, "MidCol", Vector3(pm.x, p0.y + 0.9, pm.z), Vector3(0.18, 1.8, 0.18), Vector3.ZERO, m_green)
	# Smooth 18.01 deg <= 28 deg walkable ramp Clip collider
	_add_walkable_ramp_between(fnode, "Col_IronRampClip", p0 + Vector3(0.0, -0.14, 0.0), p1 + Vector3(0.0, -0.14, 0.0), width, 0.26)
	# Solid hand-rail walls on both flanks: nobody steps (or falls) sideways off a flight, and the
	# only way onto it is from its landing end.
	for sx: float in [-width * 0.5 + 0.03, width * 0.5 - 0.03]:
		_add_ramp_side_wall(fnode, "Col_RampRail_%s" % ("E" if sx > 0.0 else "W"), p0 + Vector3(sx, 0.0, 0.0), p1 + Vector3(sx, 0.0, 0.0), 0.06, 1.1)


# ==============================================================================
# 6. VARIANT B & C ARCHITECTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_full_pump_w3(
	parent: Node3D,
	m_water: Material,
	m_enamel: Material,
	m_copper: Material,
	m_bronze: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_FullPumpWaterW3"
	parent.add_child(grp)

	# Flooded E-1 wet well water surface (y = -1.6m, cast_shadow = false)
	_add_box_mesh(grp, "WetWellWaterW3", Vector3(12.0, -1.6, 16.0), Vector3(14.0, 0.14, 18.0), Vector3.ZERO, m_water, false)
	_add_box_mesh(grp, "MasterWaterGauge", Vector3(12.0, 2.2, 11.2), Vector3(1.2, 3.6, 0.10), Vector3.ZERO, m_enamel, false)
	_add_cyl_mesh(grp, "HighPressCopperRiser", Vector3(7.4, 6.0, 11.4), 0.22, 12.0, m_copper)
	_add_cyl_mesh(grp, "HighHeadBronzeRiser", Vector3(16.6, 6.0, 11.4), 0.22, 12.0, m_bronze)
	_add_box_mesh(grp, "PumpHeadLamp", Vector3(12.0, 5.2, 11.2), Vector3(0.36, 0.36, 0.36), Vector3.ZERO, m_lamp, false)


func _build_variant_c_cyan_flame_blast(
	parent: Node3D,
	m_cyan: Material,
	m_ochre: Material,
	m_green: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_CyanFlameValveBlast"
	parent.add_child(grp)

	# Cyan-flame scorch glow along E-1 culvert grates & blast vent louvers
	_add_box_mesh(grp, "CyanCulvertGlowN", Vector3(12.0, -2.8, 12.0), Vector3(6.4, 0.18, 2.2), Vector3.ZERO, m_cyan, false)
	_add_box_mesh(grp, "CyanCulvertGlowS", Vector3(12.0, -2.8, 20.0), Vector3(6.4, 0.18, 2.2), Vector3.ZERO, m_cyan, false)
	# Heavy ochre-red blast baffle shields flanking E1 atrium ports (corner 18 deg ramps remain open)
	for xr in [6.4, 17.6]:
		_add_box_mesh(grp, "BlastBaffle_%d" % int(xr), Vector3(xr, 5.2, 16.0), Vector3(0.24, 2.2, 2.8), Vector3.ZERO, m_ochre)
		_add_box_mesh(grp, "BlastFrame_%d" % int(xr), Vector3(xr, 6.35, 16.0), Vector3(0.32, 0.16, 3.0), Vector3.ZERO, m_green)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
func _add_ibeam_slab(
	parent: Node3D,
	sname: String,
	x0: float,
	x1: float,
	z0: float,
	z1: float,
	y_top: float,
	thick: float,
	m_deck: Material,
	m_beam: Material
) -> void:
	var w: float = x1 - x0
	var d: float = z1 - z0
	if w < 0.1 or d < 0.1:
		return
	var cx: float = 0.5 * (x0 + x1)
	var cz: float = 0.5 * (z0 + z1)
	var deck_h: float = 0.14
	var beam_h: float = maxf(0.32, thick - deck_h)
	_add_box_mesh(parent, sname + "_Grate", Vector3(cx, y_top - deck_h * 0.5, cz), Vector3(w, deck_h, d), Vector3.ZERO, m_deck)
	_add_box_mesh(parent, sname + "_IBeamBox", Vector3(cx, y_top - deck_h - beam_h * 0.5, cz), Vector3(w - 0.06, beam_h, d - 0.06), Vector3.ZERO, m_beam)
	_add_walkable_box(parent, "Col_" + sname, Vector3(cx, y_top - thick * 0.5, cz), Vector3(w, thick, d), Vector3.ZERO)


func _add_wall_corbel(
	parent: Node3D,
	cname: String,
	wall_origin: Vector3,
	inward_dir: Vector3,
	reach: float,
	drop_h: float,
	mat: Material
) -> void:
	var dir := inward_dir.normalized()
	var p_top := wall_origin + dir * 0.10
	var p_bot := p_top + Vector3(0.0, -drop_h, 0.0)
	var p_tip := wall_origin + dir * reach + Vector3(0.0, -0.12, 0.0)
	_add_strut_between(parent, cname + "_Plate", p_top, p_bot, 0.18, 0.24, mat)
	_add_strut_between(parent, cname + "_Diag", p_bot + Vector3(0.0, 0.14, 0.0), p_tip, 0.16, 0.18, mat)


func _add_iron_rail(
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
	cm.radial_segments = 14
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


func _add_ramp_side_wall(
	parent: Node3D,
	cname: String,
	p0: Vector3,
	p1: Vector3,
	thickness: float,
	height: float
) -> StaticBody3D:
	# Start the wall 0.5m up the slope from the low end: the box's tilted end face would otherwise
	# overhang the lower landing by height * sin(slope) and clip a player turning in front of the flight.
	var lo_end: Vector3 = p0 if p0.y < p1.y else p1
	var hi_end: Vector3 = p1 if p0.y < p1.y else p0
	p0 = lo_end + (hi_end - lo_end).normalized() * 0.5
	p1 = hi_end
	var diff := p1 - p0
	var length := diff.length()
	if length < 0.001:
		return null
	var sb := StaticBody3D.new()
	sb.name = cname
	var dir := diff / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	sb.basis = Basis.looking_at(dir, up)
	# Local +Y of the ramp frame is the deck normal; the wall stands on the deck.
	sb.position = 0.5 * (p0 + p1) + sb.basis.y * (height * 0.5)
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = Vector3(thickness, height, length)
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb
