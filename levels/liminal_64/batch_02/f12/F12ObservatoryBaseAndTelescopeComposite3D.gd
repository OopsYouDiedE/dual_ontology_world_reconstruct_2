@tool
class_name F12ObservatoryBaseAndTelescopeComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F12 · 尼斯天文台浮式旋转穹顶（S10-06，28×28×24m）—
## 1) E-1(-4m) 地下恒温钟室环道（精密天文摆钟柜 + 恒温气压筒）
## 2) E0(0m) 方形基座玄武岩门厅与外圈备品廊（衔接 F12_S_E0 端口）
## 3) 中央 4×4m 隔震石墩顶部 1900 大型黄铜赤道仪 + 12m 折射望远镜主镜筒（含寻星镜、配重锤、目镜观测梯台；变体 C 蒙厚帆布罩）
## 4) 围绕 E2(+8m) 的 8 根方位柱（A0–A7）配白瓷方位环刻度牌

const F12Mat := preload("res://levels/liminal_64/batch_02/f12/F12Materials.gd")
const CENTER := Vector3(14.0, 0.0, 14.0)

@export_group("Variant State")
@export_enum("A_Canonical", "B_BrineFloatOpticAlign", "C_DrySumpSaltRime") var variant_mode: int = 0:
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
		to_plan(Vector3(28.0, 0.0, 0.0)),
		to_plan(Vector3(28.0, 0.0, 28.0)),
		to_plan(Vector3(0.0, 0.0, 28.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var mats := {
		"dome_steel": F12Mat.dark_steel_blue_dome(),
		"basalt": F12Mat.basalt_floor(),
		"limestone": F12Mat.garnier_limestone(),
		"granite": F12Mat.pale_granite_coping(),
		"brass": F12Mat.brass_equatorial(),
		"porcelain": F12Mat.porcelain_azimuth(),
		"red_line": F12Mat.red_float_line(),
		"brine": F12Mat.brine_water(),
		"salt": F12Mat.salt_rime_crust(),
		"starlight": F12Mat.starlight_beam_glow(),
		"canvas": F12Mat.canvas_shroud(),
	}

	_build_em1_constant_temp_clock_vault(mats)
	_build_e0_plinth_foyer_and_instrument_ring(mats)
	_build_seismic_pier_and_12m_equatorial_telescope(mats)
	_build_e2_azimuth_columns_and_ring(mats)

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
	tm.rings = 32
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

# ── 1. E-1(-4m) Constant-Temperature Astronomical Clock Vault ────────────────

func _build_em1_constant_temp_clock_vault(mats: Dictionary) -> void:
	var grp := _make_group("Em1_ConstantTempClockVault")

	# Basalt annular vault floor surrounding the 4x4m seismic pier (walkable)
	_add_walkable_box(grp, "VaultFloor_N", Vector3(22.0, 0.60, 9.0), Vector3(14.0, -4.30, 7.5), mats["basalt"])
	_add_walkable_box(grp, "VaultFloor_S", Vector3(22.0, 0.60, 9.0), Vector3(14.0, -4.30, 20.5), mats["basalt"])
	_add_walkable_box(grp, "VaultFloor_W", Vector3(9.0, 0.60, 4.0), Vector3(7.5, -4.30, 14.0), mats["basalt"])
	_add_walkable_box(grp, "VaultFloor_E", Vector3(9.0, 0.60, 4.0), Vector3(20.5, -4.30, 14.0), mats["basalt"])

	# 4 Precision Astronomical Pendulum Clock Cabinets (cardinal positions at R = 6.5m)
	for ci in range(4):
		var a := float(ci) * PI * 0.5
		var cpos := Vector3(CENTER.x + cos(a) * 6.5, -4.0, CENTER.z + sin(a) * 6.5)
		var cab := _make_group("AstronomicalClockCabinet_%d" % ci, grp)
		cab.position = cpos
		cab.rotation.y = -a + PI * 0.5
		_add_box(cab, "CabinetPlinth", Vector3(1.15, 0.35, 0.85), Vector3(0.0, 0.175, 0.0), mats["granite"])
		_add_box(cab, "CabinetBody", Vector3(0.95, 2.55, 0.68), Vector3(0.0, 1.62, 0.0), mats["dome_steel"])
		_add_cyl(cab, "ClockDial", 0.32, 0.32, 0.06, Vector3(0.0, 2.38, 0.36), mats["porcelain"], Vector3(90.0, 0.0, 0.0), 18, false)
		_add_cyl(cab, "DialBezel", 0.36, 0.36, 0.05, Vector3(0.0, 2.38, 0.34), mats["brass"], Vector3(90.0, 0.0, 0.0), 18)
		_add_cyl(cab, "MercuryPendulumRod", 0.025, 0.025, 1.35, Vector3(0.0, 1.35, 0.36), mats["brass"], Vector3.ZERO, 8, false)
		_add_cyl(cab, "MercuryBob", 0.14, 0.14, 0.32, Vector3(0.0, 0.72, 0.36), mats["brass"], Vector3.ZERO, 12)

	# 4 Constant-Temperature Barometric Pressure Cylinders (intercardinal corners at R = 7.8m)
	for bi in range(4):
		var a := float(bi) * PI * 0.5 + PI * 0.25
		var bpos := Vector3(CENTER.x + cos(a) * 7.8, -4.0, CENTER.z + sin(a) * 7.8)
		var baro := _make_group("ConstantTempBaroCylinder_%d" % bi, grp)
		baro.position = bpos
		_add_cyl(baro, "StoneFoot", 0.62, 0.68, 0.34, Vector3(0.0, 0.17, 0.0), mats["granite"], Vector3.ZERO, 16)
		_add_cyl(baro, "BrassBaroVessel", 0.44, 0.44, 2.35, Vector3(0.0, 1.50, 0.0), mats["brass"], Vector3.ZERO, 20)
		_add_cyl(baro, "VesselDomeCap", 0.28, 0.44, 0.26, Vector3(0.0, 2.80, 0.0), mats["dome_steel"], Vector3.ZERO, 18)
		_add_cyl(baro, "BaroDial", 0.16, 0.16, 0.08, Vector3(0.0, 1.85, 0.46), mats["porcelain"], Vector3(90.0, 0.0, 0.0), 14, false)

# ── 2. E0(0m) Square Basalt Plinth Foyer & Outer Instrument Gallery ──────────

func _build_e0_plinth_foyer_and_instrument_ring(mats: Dictionary) -> void:
	var grp := _make_group("E0_PlinthFoyerAndInstrumentRing")

	# 28x28m basalt foyer & perimeter gallery slabs surrounding central 4x4m seismic pier (walkable)
	_add_walkable_box(grp, "E0_Basalt_N", Vector3(28.0, 0.56, 12.0), Vector3(14.0, -0.28, 6.0), mats["basalt"])
	_add_walkable_box(grp, "E0_Basalt_S", Vector3(28.0, 0.56, 12.0), Vector3(14.0, -0.28, 22.0), mats["basalt"])
	_add_walkable_box(grp, "E0_Basalt_W", Vector3(12.0, 0.56, 4.0), Vector3(6.0, -0.28, 14.0), mats["basalt"])
	_add_walkable_box(grp, "E0_Basalt_E", Vector3(12.0, 0.56, 4.0), Vector3(22.0, -0.28, 14.0), mats["basalt"])

	# South port F12_S_E0 pale granite ceremonial threshold & flanking plinths
	_add_box(grp, "SouthPortThreshold", Vector3(6.4, 0.06, 2.4), Vector3(14.0, 0.02, 26.8), mats["granite"], Vector3.ZERO, false)
	_add_box(grp, "FoyerPylon_SW", Vector3(1.1, 2.4, 1.1), Vector3(10.2, 1.2, 25.5), mats["limestone"])
	_add_box(grp, "FoyerPylon_SE", Vector3(1.1, 2.4, 1.1), Vector3(17.8, 1.2, 25.5), mats["limestone"])

	# 4 Instrument spare-parts storage benches in outer perimeter gallery
	var bench_poses: Array[Vector3] = [
		Vector3(5.2, 0.0, 5.2),
		Vector3(22.8, 0.0, 5.2),
		Vector3(5.2, 0.0, 22.8),
		Vector3(22.8, 0.0, 22.8),
	]
	for bi in range(bench_poses.size()):
		var bp: Vector3 = bench_poses[bi]
		_add_box(grp, "InstrumentBench_%d" % bi, Vector3(3.2, 0.92, 1.25), bp + Vector3(0.0, 0.46, 0.0), mats["limestone"])
		_add_box(grp, "BenchCoping_%d" % bi, Vector3(3.32, 0.10, 1.36), bp + Vector3(0.0, 0.96, 0.0), mats["granite"])
		_add_cyl(grp, "SpareLensCase_%d" % bi, 0.36, 0.36, 0.42, bp + Vector3(-0.75, 1.22, 0.0), mats["brass"], Vector3.ZERO, 14)

# ── 3. Central 4x4m Seismic Pier, Brass Equatorial Mount & 12m Refractor ─────

func _build_seismic_pier_and_12m_equatorial_telescope(mats: Dictionary) -> void:
	var grp := _make_group("SeismicPierAnd12mTelescope")
	var is_var_b := (variant_mode == 1)
	var is_var_c := (variant_mode == 2)

	# 3a. Independent 4.0x4.0m Garnier limestone seismic isolation pier (-4.0m .. +8.4m)
	var pier := _make_group("CentralSeismicPier", grp)
	pier.position = Vector3(CENTER.x, -4.0, CENTER.z)
	_add_box(pier, "PierPlinth", Vector3(4.6, 0.90, 4.6), Vector3(0.0, 0.45, 0.0), mats["granite"])
	_add_box(pier, "PierShaft", Vector3(4.0, 11.0, 4.0), Vector3(0.0, 6.40, 0.0), mats["limestone"])
	_add_box(pier, "PierCornice", Vector3(4.5, 0.50, 4.5), Vector3(0.0, 12.15, 0.0), mats["granite"])
	var psb := StaticBody3D.new()
	psb.name = "SeismicPierCol"
	pier.add_child(psb)
	var pcol := CollisionShape3D.new()
	pcol.name = "ColPier"
	var pbx := BoxShape3D.new()
	pbx.size = Vector3(4.1, 12.4, 4.1)
	pcol.shape = pbx
	pcol.position = Vector3(0.0, 6.2, 0.0)
	psb.add_child(pcol)

	# 3b. 1900 Large Brass Equatorial Mount Pedestal atop pier (y = 8.4m)
	var mount := _make_group("BrassEquatorialMount", grp)
	mount.position = Vector3(CENTER.x, 8.4, CENTER.z)
	# Variant B aligns azimuth to A1 (+45 deg) toward F09
	var az_yaw := -45.0 if is_var_b else 0.0
	mount.rotation_degrees = Vector3(0.0, az_yaw, 0.0)

	_add_cyl(mount, "EquatorialBasePlate", 1.75, 1.95, 0.35, Vector3(0.0, 0.175, 0.0), mats["dome_steel"], Vector3.ZERO, 20)
	_add_cyl(mount, "BrassPedestalColumn", 0.92, 1.35, 2.55, Vector3(0.0, 1.62, 0.0), mats["brass"], Vector3.ZERO, 20)
	_add_torus(mount, "AzimuthGearRing", 1.12, 1.36, Vector3(0.0, 2.85, 0.0), mats["salt"] if is_var_c else mats["brass"])

	# Tilted Polar Axis (43.7 deg Nice Observatory latitude) & Declination Counterweights
	var head := _make_group("EquatorialHead", mount)
	head.position = Vector3(0.0, 3.25, 0.0)
	var polar := _make_group("PolarAxis", head)
	polar.rotation_degrees = Vector3(43.7, 0.0, 0.0)
	_add_cyl(polar, "PolarCasing", 0.44, 0.48, 2.45, Vector3.ZERO, mats["brass"], Vector3(90.0, 0.0, 0.0), 20)
	_add_cyl(polar, "RAGearWheel", 0.84, 0.84, 0.14, Vector3(0.0, 0.0, 0.88), mats["salt"] if is_var_c else mats["brass"], Vector3(90.0, 0.0, 0.0), 24)

	# Declination axis & 3 heavy counterweights on West (-X)
	var dec := _make_group("DeclinationAxis", polar)
	dec.position = Vector3(0.0, 0.0, -1.05)
	_add_cyl(dec, "DecSleeve", 0.34, 0.34, 2.2, Vector3.ZERO, mats["brass"], Vector3(0.0, 0.0, 90.0), 18)
	_add_cyl(dec, "CounterweightBar", 0.11, 0.11, 3.8, Vector3(-0.85, 0.0, 0.0), mats["dome_steel"], Vector3(0.0, 0.0, 90.0), 14)
	for cwi in range(3):
		_add_cyl(dec, "Counterweight_%d" % cwi, 0.56, 0.56, 0.28,
			Vector3(-1.55 - float(cwi) * 0.38, 0.0, 0.0), mats["dome_steel"], Vector3(0.0, 0.0, 90.0), 20)

	# 3c. 12m Segmented Tapered Refractor Telescope Main Tube (pointing toward dome slit -Z, pitched +34 deg)
	var tube := _make_group("NiceRefractorTube_12m", head)
	tube.position = Vector3(1.15, 0.95, -0.35)
	tube.rotation_degrees = Vector3(34.0, 0.0, 0.0)

	# Central cradle (len 2.0m: z = -1.0..+1.0)
	_add_cyl(tube, "CenterCradle", 0.62, 0.62, 2.0, Vector3.ZERO, mats["brass"], Vector3(90.0, 0.0, 0.0), 22)
	# Forward tapered steel-blue barrel (len 7.2m: z = -1.0..-8.2)
	_add_cyl(tube, "FwdSec1", 0.55, 0.60, 2.4, Vector3(0.0, 0.0, -2.2), mats["dome_steel"], Vector3(90.0, 0.0, 0.0), 22)
	_add_cyl(tube, "FwdBand1", 0.59, 0.59, 0.14, Vector3(0.0, 0.0, -3.4), mats["brass"], Vector3(90.0, 0.0, 0.0), 22)
	_add_cyl(tube, "FwdSec2", 0.50, 0.55, 2.4, Vector3(0.0, 0.0, -4.6), mats["dome_steel"], Vector3(90.0, 0.0, 0.0), 22)
	_add_cyl(tube, "FwdBand2", 0.54, 0.54, 0.14, Vector3(0.0, 0.0, -5.8), mats["brass"], Vector3(90.0, 0.0, 0.0), 22)
	_add_cyl(tube, "FwdSec3", 0.46, 0.50, 2.2, Vector3(0.0, 0.0, -6.9), mats["dome_steel"], Vector3(90.0, 0.0, 0.0), 22)
	# Brass objective collar & lens (with Variant B starlight alignment beam glow)
	_add_cyl(tube, "ObjectiveBrassCell", 0.52, 0.52, 0.48, Vector3(0.0, 0.0, -8.15), mats["brass"], Vector3(90.0, 0.0, 0.0), 24)
	_add_cyl(tube, "ObjectiveLens", 0.45, 0.45, 0.06, Vector3(0.0, 0.0, -8.38),
		mats["starlight"] if is_var_b else mats["brine"], Vector3(90.0, 0.0, 0.0), 22, false)

	# Rear tapered barrel toward eyepiece (len 2.8m: z = +1.0..+3.8 -> total 12.0m)
	_add_cyl(tube, "RearSec1", 0.58, 0.46, 1.8, Vector3(0.0, 0.0, 1.9), mats["dome_steel"], Vector3(90.0, 0.0, 0.0), 22)
	_add_cyl(tube, "RearFocuser", 0.36, 0.24, 0.85, Vector3(0.0, 0.0, 3.2), mats["brass"], Vector3(90.0, 0.0, 0.0), 18)
	_add_cyl(tube, "EyepieceTube", 0.14, 0.14, 0.55, Vector3(0.0, 0.0, 3.85), mats["brass"], Vector3(90.0, 0.0, 0.0), 14)

	# Variant C: Heavy canvas shroud draped over the eyepiece to block Axiom 06 glass reflection
	if is_var_c:
		_add_cyl(tube, "EyepieceCanvasShroud", 0.48, 0.38, 1.35, Vector3(0.0, 0.0, 3.55), mats["canvas"], Vector3(90.0, 0.0, 0.0), 16)
		_add_box(tube, "ShroudDrapeTail", Vector3(0.72, 0.85, 0.55), Vector3(0.0, -0.45, 3.85), mats["canvas"], Vector3(-22.0, 0.0, 0.0))

	# Parallel 3.2m Brass Finder Scope mounted on upper-right side of main barrel
	var fpos := Vector3(0.60, 0.55, 0.65)
	_add_cyl(tube, "FinderTube", 0.09, 0.10, 3.2, fpos, mats["brass"], Vector3(90.0, 0.0, 0.0), 14)
	_add_box(tube, "FinderMount_F", Vector3(0.28, 0.28, 0.10), Vector3(0.42, 0.38, -0.45), mats["dome_steel"])
	_add_box(tube, "FinderMount_B", Vector3(0.28, 0.28, 0.10), Vector3(0.42, 0.38, 1.75), mats["dome_steel"])

	# 3d. Eyepiece Observation Ladder Platform at E2(+8.0m) South of seismic pier (walkable)
	var obs := _make_group("EyepieceObservationPlatform", grp)
	obs.position = Vector3(CENTER.x, 8.0, CENTER.z + 3.6)
	_add_walkable_box(obs, "ObsDeckUpper", Vector3(4.2, 0.32, 2.2), Vector3(0.0, 1.65, 0.0), mats["granite"])
	_add_box(obs, "ObsFrame_W", Vector3(0.18, 1.65, 2.1), Vector3(-1.95, 0.825, 0.0), mats["dome_steel"])
	_add_box(obs, "ObsFrame_E", Vector3(0.18, 1.65, 2.1), Vector3(1.95, 0.825, 0.0), mats["dome_steel"])
	_add_box(obs, "ObsRail_S", Vector3(4.2, 0.95, 0.08), Vector3(0.0, 2.28, 1.05), mats["brass"])
	# <= 26 deg access ramp up to the observation platform (rise 1.65m / run 3.6m -> 24.6 deg)
	var obs_deg := rad_to_deg(atan2(1.65, 3.6))
	_add_walkable_box(obs, "ObsAccessRamp", Vector3(3.96, 0.24, 1.45),
		Vector3(-3.8, 0.82, 0.0), mats["granite"], Vector3(0.0, 0.0, obs_deg))

# ── 4. E2(+8m) Eight Azimuth Columns (A0–A7) & Porcelain Azimuth Ring ────────

func _build_e2_azimuth_columns_and_ring(mats: Dictionary) -> void:
	var grp := _make_group("E2_AzimuthColumns_A0_A7")
	grp.position = Vector3(CENTER.x, 8.0, CENTER.z)
	var r_az := 9.6
	var is_var_c := (variant_mode == 2)

	# Continuous elevated porcelain & brass azimuth degree ring linking all 8 columns
	_add_torus(grp, "AzimuthPorcelainRing", r_az - 0.16, r_az + 0.16, Vector3(0.0, 3.85, 0.0), mats["porcelain"])
	_add_torus(grp, "AzimuthBrassTrim", r_az - 0.22, r_az - 0.12, Vector3(0.0, 3.70, 0.0), mats["brass"])

	for ai in range(8):
		var a := TAU * float(ai) / 8.0 - PI * 0.5 # A0 at due North (-Z), A1 at NE, ...
		var cpos := Vector3(cos(a) * r_az, 0.0, sin(a) * r_az)
		var yaw := -rad_to_deg(a)
		var col_node := _make_group("AzimuthColumn_A%d" % ai, grp)
		col_node.position = cpos
		col_node.rotation_degrees = Vector3(0.0, yaw, 0.0)

		_add_box(col_node, "ColBase", Vector3(0.95, 0.42, 0.95), Vector3(0.0, 0.21, 0.0), mats["granite"])
		_add_cyl(col_node, "ColShaft", 0.36, 0.40, 3.65, Vector3(0.0, 2.22, 0.0), mats["limestone"], Vector3.ZERO, 16)
		_add_box(col_node, "ColCap", Vector3(0.92, 0.34, 0.92), Vector3(0.0, 4.20, 0.0), mats["granite"])
		# Porcelain A0..A7 azimuth degree plaque facing center
		_add_box(col_node, "AzimuthPlaque_A%d" % ai, Vector3(0.08, 0.65, 0.72), Vector3(-0.44, 2.65, 0.0), mats["porcelain"], Vector3.ZERO, false)
		_add_box(col_node, "PlaqueBrassFrame_A%d" % ai, Vector3(0.06, 0.74, 0.80), Vector3(-0.42, 2.65, 0.0), mats["brass"], Vector3.ZERO, false)
		if is_var_c:
			_add_box(col_node, "SaltRimeCrust_A%d" % ai, Vector3(1.06, 0.24, 1.06), Vector3(0.0, 0.48, 0.0), mats["salt"], Vector3.ZERO, false)

		var csb := StaticBody3D.new()
		csb.name = "AzCol_%d" % ai
		col_node.add_child(csb)
		var ccol := CollisionShape3D.new()
		ccol.name = "Col"
		var csh := CylinderShape3D.new()
		csh.radius = 0.45
		csh.height = 4.4
		ccol.shape = csh
		ccol.position = Vector3(0.0, 2.2, 0.0)
		csb.add_child(ccol)
