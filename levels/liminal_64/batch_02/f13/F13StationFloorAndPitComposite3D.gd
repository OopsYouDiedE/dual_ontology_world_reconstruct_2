@tool
class_name F13StationFloorAndPitComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F13 · 木构过山车排架空腔（S02-07，48×20×24m）—
## 1) E-1(-4m) 柱基下沉砾石维修沟、底撑三角死角封堵、中央配重坑（变体 C 井盖逼开）、3 处 21.8° 回登缓坡与北侧 F13_N_Em1 衔接
## 2) E0(0m) 底层主纵廊、博览会发车站台、可调坡木枕踏步桥与带混凝土石墩基座的 H6 承重主立柱
## 3) 底层自开木检修闸门与外露拉索滑轮组基座（直牵 F14/F16）

const F13Mat := preload("res://levels/liminal_64/batch_02/f13/F13Materials.gd")

@export_group("Variant State")
@export_enum("A_Canonical", "B_RatchetCartAtT4", "C_JammedCartBrokenCatwalk") var variant_mode: int = 0:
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
		to_plan(Vector3(48.0, 0.0, 0.0)),
		to_plan(Vector3(48.0, 0.0, 24.0)),
		to_plan(Vector3(0.0, 0.0, 24.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"iron": F13Mat.black_iron_bolt(),
		"dark_pine": F13Mat.asphalt_dark_pine(),
		"catwalk": F13Mat.gray_pine_catwalk(),
		"hardwood": F13Mat.bleached_hardwood_edge(),
		"brass": F13Mat.brass_brake_lever(),
		"porcelain": F13Mat.porcelain_zone_plaque(),
		"concrete": F13Mat.concrete_boot_wall(),
		"gravel": F13Mat.gravel_trench_bed(),
		"redwood": F13Mat.redwood_coaster_car(),
		"lamp": F13Mat.lantern_warm_glow(),
		"grease": F13Mat.grease_drop_mark(),
	}

	_build_em1_gravel_trench_and_counterweight_pit(mats)
	_build_e0_corridor_station_and_h6_columns(mats)
	_build_service_gate_and_cable_pulley_bases(mats)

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
	tm.rings = 24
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

# ── 1. E-1(-4m) Gravel Maintenance Trench, Dead-Angle Blocks & Pit ───────────

func _build_em1_gravel_trench_and_counterweight_pit(mats: Dictionary) -> void:
	var grp := _make_group("Em1_GravelTrenchAndPit")
	var is_var_c := (variant_mode == 2)

	# Full E-1 gravel maintenance trench floor surrounding central counterweight pit (x=21..27, z=10..14)
	_add_walkable_box(grp, "Em1_Gravel_W", Vector3(21.0, 0.60, 24.0), Vector3(10.5, -4.30, 12.0), mats["gravel"])
	_add_walkable_box(grp, "Em1_Gravel_E", Vector3(21.0, 0.60, 24.0), Vector3(37.5, -4.30, 12.0), mats["gravel"])
	_add_walkable_box(grp, "Em1_Gravel_N", Vector3(6.0, 0.60, 10.0), Vector3(24.0, -4.30, 5.0), mats["gravel"])
	_add_walkable_box(grp, "Em1_Gravel_S", Vector3(6.0, 0.60, 10.0), Vector3(24.0, -4.30, 19.0), mats["gravel"])
	# North port F13_N_Em1 (AP_Nave 12x8) concrete entry sill
	_add_box(grp, "NorthPortConcreteSill", Vector3(12.0, 0.08, 1.8), Vector3(24.0, -3.97, 0.9), mats["concrete"], Vector3.ZERO, false)

	# Smooth BoxShape3D anti-snag concrete blocks sealing low diagonal-brace triangular dead-angles along N & S plinth rows
	for i in range(6):
		var bx := 4.0 + float(i) * 8.0
		for bz: float in [2.4, 21.6]:
			var tag := "N" if bz < 12.0 else "S"
			var blk_pos := Vector3(bx, -3.25, bz)
			_add_box(grp, "DeadAngleBlock_%d_%s" % [i, tag], Vector3(2.2, 1.5, 1.4), blk_pos, mats["concrete"])
			var bsb := StaticBody3D.new()
			bsb.name = "DeadAngleCol_%d_%s" % [i, tag]
			grp.add_child(bsb)
			var bcol := CollisionShape3D.new()
			bcol.name = "Col"
			var bsh := BoxShape3D.new()
			bsh.size = Vector3(2.25, 1.55, 1.45)
			bcol.shape = bsh
			bcol.position = blk_pos
			bsb.add_child(bcol)

	# Central Underground Counterweight Pit (x = 21..27, z = 10..14, floor at y = -6.0m)
	var pit := _make_group("CentralCounterweightPit", grp)
	pit.position = Vector3(24.0, -4.0, 12.0)
	_add_walkable_box(pit, "PitBottomSlab", Vector3(6.2, 0.50, 4.2), Vector3(0.0, -2.25, 0.0), mats["concrete"])
	_add_box(pit, "PitWall_N", Vector3(6.4, 2.2, 0.40), Vector3(0.0, -1.1, -2.1), mats["concrete"])
	_add_box(pit, "PitWall_S", Vector3(6.4, 2.2, 0.40), Vector3(0.0, -1.1, 2.1), mats["concrete"])
	_add_box(pit, "PitWall_W", Vector3(0.40, 2.2, 4.0), Vector3(-3.1, -1.1, 0.0), mats["concrete"])
	_add_box(pit, "PitWall_E", Vector3(0.40, 2.2, 4.0), Vector3(3.1, -1.1, 0.0), mats["concrete"])
	# Heavy iron & redwood counterweight block inside the pit
	_add_box(pit, "CounterweightMass", Vector3(2.2, 1.35, 1.8), Vector3(-1.1, -1.25, 0.0), mats["redwood"])
	_add_box(pit, "CounterweightIronFrame", Vector3(2.35, 0.20, 1.95), Vector3(-1.1, -0.52, 0.0), mats["iron"])
	_add_cyl(pit, "PitInspectLamp", 0.16, 0.16, 0.24, Vector3(2.2, -0.65, 0.0), mats["lamp"], Vector3.ZERO, 10, false)

	if is_var_c:
		# Variant C: S-07 forced open the central maintenance hatch, exposing counterweight pit entry + iron ladder
		_add_box(pit, "ForcedOpenHatchCover", Vector3(5.8, 0.22, 3.8),
			Vector3(3.4, 0.95, 0.0), mats["iron"], Vector3(0.0, 0.0, -68.0))
		for ri in range(5):
			_add_cyl(pit, "PitLadderRung_%d" % ri, 0.025, 0.025, 0.65,
				Vector3(2.65, -0.35 - float(ri) * 0.38, 0.0), mats["iron"], Vector3(90.0, 0.0, 0.0), 8, false)
	else:
		# Variant A/B: Closed heavy riveted iron maintenance hatch cover (walkable)
		_add_walkable_box(pit, "ClosedHatchCover", Vector3(6.0, 0.24, 4.0), Vector3(0.0, -0.12, 0.0), mats["iron"])

	# 3 Gentle Return Ramps ascending from E-1(-4.0m) to E0(0.0m):
	# Rise = 4.0m, Horizontal run = 10.0m -> atan(4/10) = 21.8 deg <= 28 deg, slope len = 10.77m
	var ramp_deg := rad_to_deg(atan2(4.0, 10.0))
	var ramp_len := 10.77
	var ramp_xs: Array[float] = [6.5, 24.0, 41.5]
	for ri in range(ramp_xs.size()):
		var rx: float = ramp_xs[ri]
		var rz := 12.0 if ri != 1 else 16.5
		_add_walkable_box(grp, "ReturnRamp_%d_22deg" % ri, Vector3(2.2, 0.36, ramp_len),
			Vector3(rx, -2.18, rz), mats["catwalk"], Vector3(ramp_deg, 0.0, 0.0))
		_add_box(grp, "RampEdge_W_%d" % ri, Vector3(0.14, 0.12, ramp_len),
			Vector3(rx - 1.05, -1.96, rz), mats["hardwood"], Vector3(ramp_deg, 0.0, 0.0), false)
		_add_box(grp, "RampEdge_E_%d" % ri, Vector3(0.14, 0.12, ramp_len),
			Vector3(rx + 1.05, -1.96, rz), mats["hardwood"], Vector3(ramp_deg, 0.0, 0.0), false)

# ── 2. E0(0m) Main Corridor, Exposition Station, Sleeper Bridges & H6 Columns

func _build_e0_corridor_station_and_h6_columns(mats: Dictionary) -> void:
	var grp := _make_group("E0_CorridorStationAndH6Columns")

	# E0 longitudinal gray-pine corridors flanking central trestle void (walkable)
	_add_walkable_box(grp, "E0_Corridor_N", Vector3(48.0, 0.50, 8.0), Vector3(24.0, -0.25, 4.0), mats["catwalk"])
	_add_walkable_box(grp, "E0_Corridor_S", Vector3(48.0, 0.50, 8.0), Vector3(24.0, -0.25, 20.0), mats["catwalk"])
	_add_walkable_box(grp, "E0_EndDeck_W", Vector3(5.0, 0.50, 8.0), Vector3(2.5, -0.25, 12.0), mats["catwalk"])
	_add_walkable_box(grp, "E0_EndDeck_E", Vector3(5.0, 0.50, 8.0), Vector3(45.5, -0.25, 12.0), mats["catwalk"])

	# Exposition Coaster Boarding Station Platform (x = 5..17, z = 4.2..8.6, y = +0.80m, walkable)
	var st := _make_group("ExpositionBoardingStation", grp)
	st.position = Vector3(11.0, 0.0, 6.4)
	_add_walkable_box(st, "StationDeck", Vector3(12.0, 0.80, 4.4), Vector3(0.0, 0.40, 0.0), mats["catwalk"])
	_add_box(st, "StationHardwoodLip", Vector3(12.0, 0.10, 0.34), Vector3(0.0, 0.82, 2.08), mats["hardwood"], Vector3.ZERO, false)
	_add_box(st, "StationRedwoodBack", Vector3(12.0, 1.35, 0.24), Vector3(0.0, 1.48, -2.08), mats["redwood"])
	# Gentle boarding access ramp on West end of station (rise 0.8m / run 2.6m -> 17.1 deg)
	_add_walkable_box(st, "StationAccessRamp", Vector3(2.72, 0.22, 3.6),
		Vector3(-7.3, 0.35, 0.0), mats["catwalk"], Vector3(0.0, 0.0, 17.1))
	# Access ramp handrails on both flanks: 0.62m kick-boards (solid) + sloped pine handrail on posts. The side faces of the
	# tilted ramp box are a 0..0.8m wall a capsule cannot climb, so the kick-boards seal them and keep walkers on the west
	# (low end) approach instead of shouldering into the side from the south/north.
	var ramp_slope := tan(deg_to_rad(17.1))
	for rs in range(2):
		var rz := -1.92 if rs == 0 else 1.92
		var rtag := "N" if rs == 0 else "S"
		var kick := _add_box(st, "AccessRampKickBoard_%s" % rtag, Vector3(2.9, 0.62, 0.12), Vector3(-7.35, 0.31, rz), mats["hardwood"])
		var kick_body := StaticBody3D.new()
		kick_body.name = "Col"
		kick.add_child(kick_body)
		var kick_col := CollisionShape3D.new()
		var kick_box := BoxShape3D.new()
		kick_box.size = Vector3(2.9, 0.62, 0.12)
		kick_col.shape = kick_box
		kick_body.add_child(kick_col)
		_add_box(st, "AccessRampHandrail_%s" % rtag, Vector3(2.8, 0.05, 0.07), Vector3(-7.3, 1.30, rz), mats["dark_pine"], Vector3(0.0, 0.0, 17.1), false)
		for px: float in [-8.4, -6.3]:
			var rail_y: float = 1.30 + (px + 7.3) * ramp_slope
			_add_box(st, "AccessRampPost_%s_%d" % [rtag, int(absf(px) * 10.0)], Vector3(0.07, rail_y, 0.07), Vector3(px, rail_y * 0.5, rz), mats["dark_pine"], Vector3.ZERO, false)
	# Brass dispatch brake levers & warm station signal lamps
	for li in range(3):
		_add_cyl(st, "BrassBrakeLever_%d" % li, 0.032, 0.036, 1.25,
			Vector3(3.8 + float(li) * 0.45, 1.42, 1.55), mats["brass"], Vector3(0.0, 0.0, -18.0 + float(li) * 16.0), 10)
	_add_cyl(st, "DispatchLamp_W", 0.16, 0.16, 0.28, Vector3(-5.2, 2.35, -1.8), mats["lamp"], Vector3.ZERO, 12, false)
	_add_cyl(st, "DispatchLamp_E", 0.16, 0.16, 0.28, Vector3(5.2, 2.35, -1.8), mats["lamp"], Vector3.ZERO, 12, false)

	# Two Adjustable-Slope Timber-Sleeper Step Bridges crossing central void (x = 18.0 & x = 34.0)
	for bi in range(2):
		var bx := 18.0 if bi == 0 else 34.0
		var br := _make_group("TimberSleeperBridge_%d" % bi, grp)
		br.position = Vector3(bx, 0.0, 12.0)
		_add_walkable_box(br, "BridgeDeck", Vector3(2.6, 0.36, 8.2), Vector3(0.0, -0.18, 0.0), mats["catwalk"])
		_add_box(br, "BridgeCurb_W", Vector3(0.18, 0.16, 8.2), Vector3(-1.22, 0.06, 0.0), mats["hardwood"], Vector3.ZERO, false)
		_add_box(br, "BridgeCurb_E", Vector3(0.18, 0.16, 8.2), Vector3(1.22, 0.06, 0.0), mats["hardwood"], Vector3.ZERO, false)
		for si in range(9):
			var sz := -3.6 + float(si) * 0.90
			_add_box(br, "Sleeper_%d" % si, Vector3(2.4, 0.05, 0.22), Vector3(0.0, 0.02, sz), mats["dark_pine"], Vector3.ZERO, false)

	# 12 Heavy Load-Bearing Main Timber Columns on Concrete Stone Boots (H6 Hourly Fixed-Wall Anchors)
	for ci in range(6):
		var cx := 4.0 + float(ci) * 8.0
		for cz: float in [4.0, 20.0]:
			var tag := "N" if cz < 12.0 else "S"
			var col_g := _make_group("H6_MainColumn_%02d_%s" % [ci, tag], grp)
			col_g.position = Vector3(cx, 0.0, cz)
			# Concrete boot pier descending to E-1(-4.0m) + rising +1.1m above E0
			_add_box(col_g, "ConcreteBoot", Vector3(1.18, 5.1, 1.18), Vector3(0.0, -1.45, 0.0), mats["concrete"])
			# Heavy 0.55x0.55m asphalt dark-pine timber post ascending into trestle
			_add_box(col_g, "TimberPost", Vector3(0.56, 8.0, 0.56), Vector3(0.0, 4.0, 0.0), mats["dark_pine"])
			# Iron anchor strap & porcelain zone number plaque (T0..T4 / H6)
			_add_box(col_g, "IronBootStrap", Vector3(0.66, 0.18, 0.66), Vector3(0.0, 1.18, 0.0), mats["iron"])
			_add_box(col_g, "ZonePlaque", Vector3(0.46, 0.26, 0.05),
				Vector3(0.0, 2.25, 0.30 if cz < 12.0 else -0.30), mats["porcelain"], Vector3.ZERO, false)

# ── 3. Self-Opening Wooden Service Gate & Exposed Cable Pulley Bases ─────────

func _build_service_gate_and_cable_pulley_bases(mats: Dictionary) -> void:
	var grp := _make_group("ServiceGateAndCablePulleys")
	var is_var_b := (variant_mode == 1)

	# 3a. Ground-level self-opening wooden maintenance gate (South corridor x = 24.0, z = 22.8)
	var gate := _make_group("WoodenServiceGate", grp)
	gate.position = Vector3(24.0, 0.0, 22.8)
	_add_box(gate, "GatePost_W", Vector3(0.28, 3.2, 0.32), Vector3(-1.45, 1.6, 0.0), mats["dark_pine"])
	_add_box(gate, "GatePost_E", Vector3(0.28, 3.2, 0.32), Vector3(1.45, 1.6, 0.0), mats["dark_pine"])
	_add_box(gate, "GateLintel", Vector3(3.2, 0.34, 0.36), Vector3(0.0, 3.15, 0.0), mats["dark_pine"])
	var open_deg := 35.0 if variant_mode != 0 else 0.0
	for side_i in range(2):
		var hx := -1.30 if side_i == 0 else 1.30
		var sgn := 1.0 if side_i == 0 else -1.0
		var leaf := _make_group("GateLeaf_%d" % side_i, gate)
		leaf.position = Vector3(hx, 0.0, 0.0)
		leaf.rotation_degrees = Vector3(0.0, sgn * open_deg, 0.0)
		_add_box(leaf, "TimberPanel", Vector3(1.26, 2.85, 0.12), Vector3(sgn * 0.63, 1.425, 0.0), mats["dark_pine"])
		_add_box(leaf, "IronHingeStrap", Vector3(1.10, 0.10, 0.16), Vector3(sgn * 0.56, 2.35, 0.0), mats["iron"], Vector3.ZERO, false)
		_add_box(leaf, "BrassLatch", Vector3(0.14, 0.22, 0.18), Vector3(sgn * 1.18, 1.25, 0.0), mats["brass"], Vector3.ZERO, false)

	# 3b. Two Exposed Cable Pulley Bases pulling directly toward F14 (South) & F16 (East)
	var pulleys: Array[Dictionary] = [
		{"name": "CablePulley_to_F14", "pos": Vector3(24.0, 0.0, 20.6), "yaw": 0.0, "cable_len": 3.4},
		{"name": "CablePulley_to_F16", "pos": Vector3(44.2, 0.0, 12.0), "yaw": 90.0, "cable_len": 3.8},
	]
	for ps in pulleys:
		var pn := _make_group(ps["name"], grp)
		pn.position = ps["pos"]
		pn.rotation_degrees = Vector3(0.0, ps["yaw"], 0.0)
		_add_box(pn, "ConcreteBase", Vector3(1.9, 0.55, 1.9), Vector3(0.0, 0.275, 0.0), mats["concrete"])
		_add_box(pn, "GreaseDropMark", Vector3(1.7, 0.03, 1.7), Vector3(0.0, 0.56, 0.0), mats["grease"], Vector3.ZERO, false)
		_add_box(pn, "PulleyYoke_W", Vector3(0.18, 1.35, 0.48), Vector3(-0.48, 1.15, 0.0), mats["iron"])
		_add_box(pn, "PulleyYoke_E", Vector3(0.18, 1.35, 0.48), Vector3(0.48, 1.15, 0.0), mats["iron"])
		# Twin heavy iron cable sheaves with brass axle caps
		_add_torus(pn, "CableSheave_A", 0.52, 0.68, Vector3(-0.18, 1.35, 0.0), mats["iron"], Vector3(0.0, 0.0, 90.0))
		_add_torus(pn, "CableSheave_B", 0.52, 0.68, Vector3(0.18, 1.35, 0.0), mats["iron"], Vector3(0.0, 0.0, 90.0))
		_add_cyl(pn, "BrassAxle", 0.10, 0.10, 1.25, Vector3(0.0, 1.35, 0.0), mats["brass"], Vector3(0.0, 0.0, 90.0), 12)
		# Exposed taut traction cables extending directly to F14 / F16 boundary
		var clen: float = ps["cable_len"]
		_add_cyl(pn, "TractionCable_A", 0.032, 0.032, clen, Vector3(-0.18, 1.95, clen * 0.5), mats["iron"], Vector3(90.0, 0.0, 0.0), 8, false)
		_add_cyl(pn, "TractionCable_B", 0.032, 0.032, clen, Vector3(0.18, 1.95, clen * 0.5), mats["iron"], Vector3(90.0, 0.0, 0.0), 8, false)
		if is_var_b:
			_add_cyl(pn, "T4PulseIndicator", 0.14, 0.14, 0.22, Vector3(0.0, 2.25, 0.0), mats["lamp"], Vector3.ZERO, 10, false)
