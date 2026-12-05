@tool
class_name F16VentShaftAndShortcutsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F16 · 360° 螺旋穿山铁路隧道（S08-08，36×36×16m）SA-05 复合建筑构件：
## 1) 中央 D6 排烟竖井内壁常驻 25 deg（15.0 deg 中线 / 20.0 deg 内沿 <= 25 deg）带护栏螺旋检修支道
##    （贯通 E-1 -4m -> E3 +12m 全高，防软锁垂直捷径）+ 顶部 E3 信号台与 2.2m 短跳跃梁。
## 2) 4 条径向联络横洞（K0–K3 主螺旋洞直通中央 D6 排烟竖井，净高 3.4m，附白碱水渍、红铜气压管与里程牌）。
## 3) 西侧洞外悬崖护坡木栈道（15.95 deg 连续贯通下洞口 E0 -> 上洞口 E2）与南侧勘探支洞（洞外回环）。
## 所有可走 StaticBody3D 加入 "walkable" 组，全用 F16Materials 材质，零占位。

const F16Materials := preload("res://levels/liminal_64/batch_02/f16/F16Materials.gd")

const SHAFT_CENTER: Vector3 = Vector3(18.0, 0.0, 18.0)
const VENT_IN_R: float = 3.0
const VENT_OUT_R: float = 3.8
const RAMP_IN_R: float = 1.75
const RAMP_OUT_R: float = 3.00  # width = 1.25m

@export_enum("A_Canonical", "B_FloodGateClosedK3", "C_PhaseShiftCollapse") var variant_mode: int = 0:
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
	root.name = "F16VentShaftAndShortcutsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_steel := F16Materials.soot_arch_steel()
	var m_lining := F16Materials.wet_granite_lining()
	var m_ballast := F16Materials.crushed_ballast()
	var m_coping := F16Materials.pale_refuge_coping()
	var m_brass := F16Materials.brass_phone_box()
	var m_marker := F16Materials.porcelain_km_marker()
	var m_copper := F16Materials.copper_air_pipe()
	var m_sleeper := F16Materials.creosote_sleeper()
	var m_lamp := F16Materials.signal_lamp_glow()
	var m_red := F16Materials.semaphore_red_glow()
	var m_water := F16Materials.trench_water()
	var m_alkali := F16Materials.white_alkali_stain()

	# ── 1. Central D6 exhaust vent shaft inner 25 deg helical escape ramp (-4m -> +12m) & E3 signal deck ──
	_build_central_vent_shaft_helix(root, m_lining, m_sleeper, m_steel, m_coping, m_brass, m_marker, m_lamp, m_red)

	# ── 2. Four radial connecting adits (K0-K3 -> D6 vent shaft, clear height 3.4m) ──
	_build_four_radial_adits(root, m_ballast, m_lining, m_steel, m_coping, m_copper, m_marker, m_alkali)

	# ── 3. West exterior cliff slope-protection timber catwalk & South exploration adit ──
	_build_exterior_cliff_catwalk_and_south_adit(root, m_sleeper, m_ballast, m_lining, m_steel, m_coping, m_lamp)

	# ── 4. Variant B & C architectural additions ──
	if variant_mode == 1:
		_build_variant_b_flood_k3(root, m_water, m_steel, m_red)
	elif variant_mode == 2:
		_build_variant_c_collapse_k2(root, m_lining, m_steel)


# ==============================================================================
# 1. CENTRAL D6 VENT SHAFT HELICAL ESCAPE RAMP (-4m -> +12m) & E3 SIGNAL DECK
# ==============================================================================
func _build_central_vent_shaft_helix(
	parent: Node3D,
	m_lining: Material,
	m_sleeper: Material,
	m_steel: Material,
	m_coping: Material,
	m_brass: Material,
	m_marker: Material,
	m_lamp: Material,
	m_red: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "CentralD6VentShaftHelix_M4m_to_P12m"
	parent.add_child(grp)

	# 12-segment masonry exhaust shaft cylinder (-4m -> +12m, r = 3.0..3.8m)
	var segs: int = 12
	var d_a: float = TAU / float(segs)
	for i in range(segs):
		var a0: float = float(i) * d_a
		var a1: float = float(i + 1) * d_a
		var wm := _make_helical_prism(VENT_IN_R, VENT_OUT_R, a0, a1, -4.0, 12.0, -4.0, 12.0)
		_add_mesh_node(grp, "ShaftWall_%02d" % i, wm, SHAFT_CENTER, Vector3.ZERO, m_lining, true)

	# Continuous inner wall-hugging helical ramp: 4 full turns (-4.0m -> +12.0m, 4.0m/turn)
	# Centerline r = 2.375m -> C = 14.92m -> slope = 15.0 deg; inner r = 1.75m -> slope = 19.98 deg <= 25 deg!
	var total_segs: int = segs * 4
	var dy: float = 4.0 / float(segs)
	var r_mid: float = 0.5 * (RAMP_IN_R + RAMP_OUT_R)
	var ramp_w: float = RAMP_OUT_R - RAMP_IN_R

	for s in range(total_segs):
		var a0: float = float(s) * d_a
		var a1: float = float(s + 1) * d_a
		var am: float = 0.5 * (a0 + a1)
		var y0: float = -4.0 + float(s) * dy
		var y1: float = -4.0 + float(s + 1) * dy
		var ym: float = 0.5 * (y0 + y1)

		var dm := _make_helical_prism(RAMP_IN_R, RAMP_OUT_R, a0, a1, y0 - 0.34, y0, y1 - 0.34, y1)
		_add_mesh_node(grp, "VentRamp_%02d" % s, dm, SHAFT_CENTER, Vector3.ZERO, m_sleeper, true)
		var em := _make_helical_prism(RAMP_IN_R - 0.03, RAMP_IN_R + 0.14, a0, a1, y0 - 0.05, y0 + 0.03, y1 - 0.05, y1 + 0.03)
		_add_mesh_node(grp, "VentEdge_%02d" % s, em, SHAFT_CENTER, Vector3.ZERO, m_coping, false)

		var p0 := SHAFT_CENTER + Vector3(cos(a0) * r_mid, y0 - 0.17, sin(a0) * r_mid)
		var p1 := SHAFT_CENTER + Vector3(cos(a1) * r_mid, y1 - 0.17, sin(a1) * r_mid)
		_add_walkable_ramp_between(grp, "Col_VentRamp_%02d" % s, p0, p1, ramp_w, 0.34)

		# Steel bracket anchored into vent shaft wall every 2 segments
		if s % 2 == 0 and ym > -3.2:
			var p_wall := SHAFT_CENTER + Vector3(cos(am) * VENT_IN_R, ym - 1.15, sin(am) * VENT_IN_R)
			var p_tip := SHAFT_CENTER + Vector3(cos(am) * (RAMP_IN_R + 0.12), ym - 0.32, sin(am) * (RAMP_IN_R + 0.12))
			_add_strut_between(grp, "VentCorbel_%02d" % s, p_wall, p_tip, 0.14, 0.16, m_steel)

		# Inner railed guard bar
		var r0 := SHAFT_CENTER + Vector3(cos(a0) * (RAMP_IN_R + 0.06), y0 + 1.0, sin(a0) * (RAMP_IN_R + 0.06))
		var r1 := SHAFT_CENTER + Vector3(cos(a1) * (RAMP_IN_R + 0.06), y1 + 1.0, sin(a1) * (RAMP_IN_R + 0.06))
		_add_strut_between(grp, "VentRail_%02d" % s, r0, r1, 0.05, 0.06, m_steel)

	# Top E3 (+12.0m) Signal Platform Ring + 2.2m Short Jump Beams across vent eye
	for i in range(segs):
		var a0: float = float(i) * d_a
		var a1: float = float(i + 1) * d_a
		var am: float = 0.5 * (a0 + a1)
		var sm := _make_helical_prism(2.0, 3.8, a0, a1, 11.55, 12.0, 11.55, 12.0)
		_add_mesh_node(grp, "E3SigRing_%02d" % i, sm, SHAFT_CENTER, Vector3.ZERO, m_steel, true)
		var chord: float = 2.0 * 2.9 * sin(d_a * 0.5) * 1.05
		_add_walkable_box(grp, "Col_E3Sig_%02d" % i, SHAFT_CENTER + Vector3(cos(am) * 2.9, 11.77, sin(am) * 2.9), Vector3(1.8, 0.45, chord), Vector3(0.0, -am, 0.0))

	# Twin opposing short jump beams projecting into D6 eye (leaving exact 2.2m jump gap x: 16.9..19.1)
	_add_box_mesh(grp, "E3JumpBeamW", SHAFT_CENTER + Vector3(-1.55, 11.82, 0.0), Vector3(0.90, 0.36, 0.60), Vector3.ZERO, m_steel)
	_add_box_mesh(grp, "E3JumpTipW", SHAFT_CENTER + Vector3(-1.14, 12.02, 0.0), Vector3(0.18, 0.05, 0.64), Vector3.ZERO, m_coping, false)
	_add_walkable_box(grp, "Col_E3JumpBeamW", SHAFT_CENTER + Vector3(-1.55, 11.82, 0.0), Vector3(0.90, 0.38, 1.15), Vector3.ZERO)

	_add_box_mesh(grp, "E3JumpBeamE", SHAFT_CENTER + Vector3(1.55, 11.82, 0.0), Vector3(0.90, 0.36, 0.60), Vector3.ZERO, m_steel)
	_add_box_mesh(grp, "E3JumpTipE", SHAFT_CENTER + Vector3(1.14, 12.02, 0.0), Vector3(0.18, 0.05, 0.64), Vector3.ZERO, m_coping, false)
	_add_walkable_box(grp, "Col_E3JumpBeamE", SHAFT_CENTER + Vector3(1.55, 11.82, 0.0), Vector3(0.90, 0.38, 1.15), Vector3.ZERO)

	# E3 brass telephone box, porcelain km marker & semaphore signal lamp
	_add_box_mesh(grp, "E3BrassPhoneBox", SHAFT_CENTER + Vector3(0.0, 13.1, -3.2), Vector3(0.45, 0.72, 0.32), Vector3.ZERO, m_brass)
	_add_box_mesh(grp, "E3KmMarker", SHAFT_CENTER + Vector3(0.8, 13.4, -3.2), Vector3(0.50, 0.30, 0.06), Vector3.ZERO, m_marker, false)
	_add_box_mesh(grp, "E3SignalLamp", SHAFT_CENTER + Vector3(-0.8, 13.6, -3.2), Vector3(0.28, 0.36, 0.28), Vector3.ZERO, m_red if variant_mode == 1 else m_lamp, false)


# ==============================================================================
# 2. FOUR RADIAL CONNECTING ADITS (K0-K3 -> D6 VENT SHAFT, HEIGHT 3.4m)
# ==============================================================================
func _build_four_radial_adits(
	parent: Node3D,
	m_ballast: Material,
	m_lining: Material,
	m_steel: Material,
	m_coping: Material,
	m_copper: Material,
	m_marker: Material,
	m_alkali: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "FourRadialConnectingAdits_K0_to_K3"
	parent.add_child(grp)

	# 4 radial adits connecting main spiral tunnel (r=9.0m) into central D6 shaft (r=3.0m)
	# Clear height = 3.4m, width = 2.6m, length = 6.0m
	var adits: Array[Dictionary] = [
		{"tag": "K0_East",  "ang": 0.0,        "y": 0.0},
		{"tag": "K1_South", "ang": PI * 0.5,   "y": 2.0},
		{"tag": "K2_West",  "ang": PI,         "y": 4.0},
		{"tag": "K3_North", "ang": PI * 1.5,   "y": 6.0},
	]
	for ad in adits:
		var anode := Node3D.new()
		anode.name = "Adit_%s" % String(ad["tag"])
		anode.position = SHAFT_CENTER + Vector3(0.0, float(ad["y"]), 0.0)
		anode.rotation = Vector3(0.0, -float(ad["ang"]), 0.0)
		grp.add_child(anode)

		var adit_l: float = 6.0  # local x: 3.0 .. 9.0
		var xm: float = 6.0
		# Walkable ballast floor (0.50m thick)
		_add_box_mesh(anode, "Floor", Vector3(xm, -0.25, 0.0), Vector3(adit_l, 0.50, 2.6), Vector3.ZERO, m_ballast)
		_add_walkable_box(anode, "Col_Floor", Vector3(xm, -0.25, 0.0), Vector3(adit_l, 0.50, 2.6), Vector3.ZERO)
		# Side granite-lined walls (0.60m thick, 3.4m clear height) + vaulted roof slab
		_add_box_mesh(anode, "WallL", Vector3(xm, 1.70, -1.60), Vector3(adit_l, 3.40, 0.60), Vector3.ZERO, m_lining)
		_add_box_mesh(anode, "WallR", Vector3(xm, 1.70, 1.60), Vector3(adit_l, 3.40, 0.60), Vector3.ZERO, m_lining)
		_add_box_mesh(anode, "RoofVault", Vector3(xm, 3.70, 0.0), Vector3(adit_l, 0.60, 3.80), Vector3.ZERO, m_lining)
		# Steel arch bracing ribs, pale refuge coping frame, copper air pipe & alkali stain cue
		for xr in [4.0, 6.0, 8.0]:
			_add_box_mesh(anode, "SteelRibTop_%d" % int(xr), Vector3(xr, 3.30, 0.0), Vector3(0.20, 0.22, 2.6), Vector3.ZERO, m_steel)
		_add_box_mesh(anode, "PortalFrameTop", Vector3(8.85, 3.25, 0.0), Vector3(0.32, 0.28, 2.8), Vector3.ZERO, m_coping, false)
		_add_box_mesh(anode, "CopperAirPipe", Vector3(xm, 3.05, -1.12), Vector3(adit_l, 0.16, 0.16), Vector3.ZERO, m_copper)
		_add_box_mesh(anode, "AlkaliStainCue", Vector3(8.6, 1.6, 1.28), Vector3(0.8, 2.4, 0.04), Vector3.ZERO, m_alkali, false)
		_add_box_mesh(anode, "AditMarker", Vector3(8.8, 2.6, -1.25), Vector3(0.06, 0.30, 0.48), Vector3.ZERO, m_marker, false)


# ==============================================================================
# 3. WEST EXTERIOR CLIFF TIMBER CATWALK & SOUTH EXPLORATION ADIT
# ==============================================================================
func _build_exterior_cliff_catwalk_and_south_adit(
	parent: Node3D,
	m_sleeper: Material,
	m_ballast: Material,
	m_lining: Material,
	m_steel: Material,
	m_coping: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "ExteriorCliffCatwalkAndSouthAdit"
	parent.add_child(grp)

	# West exterior cliff slope-protection timber catwalk (x = 2.0, z: 32.0 -> 4.0, y: 0.0 -> +8.0m)
	# Horizontal run = 28.0m, dy = 8.0m -> atan2(8.0, 28.0) = 15.95 deg <= 28 deg!
	var p0 := Vector3(2.0, 0.0, 32.0)
	var p1 := Vector3(2.0, 8.0, 4.0)
	var cw: float = 1.6
	_add_strut_between(grp, "CliffCatwalkDeck", p0 + Vector3(0.0, -0.16, 0.0), p1 + Vector3(0.0, -0.16, 0.0), 0.32, cw, m_sleeper)
	_add_strut_between(grp, "CliffCatwalkRailW", p0 + Vector3(-0.74, 1.02, 0.0), p1 + Vector3(-0.74, 1.02, 0.0), 0.06, 0.08, m_steel)
	_add_walkable_ramp_between(grp, "Col_CliffCatwalkClip", p0 + Vector3(0.0, -0.16, 0.0), p1 + Vector3(0.0, -0.16, 0.0), cw, 0.32)

	# Grounded timber trestle posts & diagonal cliff braces every 4.0m
	for i in range(8):
		var f: float = float(i) / 7.0
		var pb := p0.lerp(p1, f)
		if pb.y > 0.5:
			_add_box_mesh(grp, "CliffPostW_%d" % i, Vector3(1.3, pb.y * 0.5 - 0.16, pb.z), Vector3(0.28, pb.y - 0.32, 0.28), Vector3.ZERO, m_sleeper)
			_add_strut_between(grp, "CliffBrace_%d" % i, Vector3(3.4, pb.y - 1.8, pb.z), Vector3(1.3, pb.y - 0.28, pb.z), 0.16, 0.16, m_steel)

	# Upper portal landing connecting West cliff catwalk into E2 (+8.0m) upper tunnel portal
	_add_box_mesh(grp, "UpperPortalLanding", Vector3(6.0, 7.75, 4.0), Vector3(8.0, 0.50, 2.4), Vector3.ZERO, m_sleeper)
	_add_box_mesh(grp, "UpperPortalEdge", Vector3(6.0, 8.02, 2.86), Vector3(8.0, 0.05, 0.18), Vector3.ZERO, m_coping, false)
	_add_walkable_box(grp, "Col_UpperPortalLanding", Vector3(6.0, 7.75, 4.0), Vector3(8.0, 0.50, 2.4), Vector3.ZERO)

	# South exploration adit (z = 34.0, x: 2.0..18.0, y = 0.0m, clear height 3.4m) linking West catwalk foot to lower portal
	_add_box_mesh(grp, "SouthAditFloor", Vector3(10.0, -0.25, 34.0), Vector3(16.0, 0.50, 2.4), Vector3.ZERO, m_ballast)
	_add_walkable_box(grp, "Col_SouthAditFloor", Vector3(10.0, -0.25, 34.0), Vector3(16.0, 0.50, 2.4), Vector3.ZERO)
	_add_box_mesh(grp, "SouthAditWallN", Vector3(10.0, 1.70, 32.5), Vector3(14.0, 3.40, 0.60), Vector3.ZERO, m_lining)
	_add_box_mesh(grp, "SouthAditRoof", Vector3(10.0, 3.70, 34.0), Vector3(14.0, 0.60, 3.20), Vector3.ZERO, m_lining)
	_add_box_mesh(grp, "SouthAditLamp", Vector3(10.0, 2.9, 32.9), Vector3(0.24, 0.34, 0.24), Vector3.ZERO, m_lamp, false)


# ==============================================================================
# 4. VARIANT B & C STRUCTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_flood_k3(
	parent: Node3D,
	m_water: Material,
	m_steel: Material,
	m_red: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_FloodGateClosedK3"
	parent.add_child(grp)

	_add_box_mesh(grp, "LowerTrenchWater", SHAFT_CENTER + Vector3(0.0, -1.2, 0.0), Vector3(24.0, 0.14, 24.0), Vector3.ZERO, m_water, false)
	_add_box_mesh(grp, "FloodGateClosedK0", SHAFT_CENTER + Vector3(8.4, 1.7, 0.0), Vector3(0.45, 3.4, 2.6), Vector3.ZERO, m_steel)
	_add_box_mesh(grp, "K3WarningRedLamp", SHAFT_CENTER + Vector3(0.0, 8.8, -8.5), Vector3(0.32, 0.32, 0.32), Vector3.ZERO, m_red, false)


func _build_variant_c_collapse_k2(
	parent: Node3D,
	m_lining: Material,
	m_steel: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_PhaseShiftCollapseK2"
	parent.add_child(grp)

	# Rockfall masonry debris & bent steel arch rib blocking West Adit K2 (K0/K1/K3 + cliff catwalk remain open!)
	_add_box_mesh(grp, "K2RockfallBlockA", SHAFT_CENTER + Vector3(-6.2, 5.1, 0.0), Vector3(2.2, 2.2, 2.4), Vector3(0.14, 0.22, -0.18), m_lining)
	_add_box_mesh(grp, "K2BentArchRib", SHAFT_CENTER + Vector3(-5.0, 6.2, 0.2), Vector3(0.24, 2.6, 0.24), Vector3(0.35, 0.0, 0.42), m_steel)


# ==============================================================================
# HELICAL PRISM & GEOMETRY HELPERS
# ==============================================================================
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


func _add_mesh_node(parent: Node3D, mname: String, mesh_res: Mesh, pos: Vector3, rot: Vector3, mat: Material, cast_shadow: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mname
	mi.mesh = mesh_res
	mi.position = pos
	mi.rotation = rot
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_box_mesh(parent: Node3D, bname: String, pos: Vector3, sz: Vector3, rot: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	return _add_mesh_node(parent, bname, bm, pos, rot, mat, cast_shadow)


func _add_strut_between(parent: Node3D, sname: String, p0: Vector3, p1: Vector3, thick_y: float, thick_x: float, mat: Material) -> MeshInstance3D:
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


func _add_walkable_box(parent: Node3D, cname: String, pos: Vector3, sz: Vector3, rot: Vector3) -> StaticBody3D:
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


func _add_walkable_ramp_between(parent: Node3D, cname: String, p0: Vector3, p1: Vector3, width: float, thickness: float) -> StaticBody3D:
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
