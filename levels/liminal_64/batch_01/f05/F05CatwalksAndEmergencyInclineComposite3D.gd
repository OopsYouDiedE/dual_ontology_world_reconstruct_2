@tool
class_name F05CatwalksAndEmergencyInclineComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F05 · 矿井提升井架与科佩双笼对重井（S06-09，20×36×32m）复合建筑构件：
## 1) 多层马头门车场（E-3 -12m / E-2 -8m / E-1 -4m）、地面装车台（E0 0m）、井架稳罐猫道（E1 +4m）、
##    防过卷阻车台与天轮下廊（E2 +8m）及机房环廊（E3 +12m / E4 +16m），
##    全部配底面工字钢斜撑托架与 >=1.2m 宽 StaticBody3D 碰撞体（零悬空薄板），
##    E1/E2 猫道下各设 1.4m 宽错位防坠接落台。
## 2) 双笼井筒外侧独立常驻应急斜井（-12m -> 0m 西侧折返）与 A 字井架贴撑折坡（0m -> +16m 东侧折返），
##    全段坡度 23.96 deg <= 26 deg、宽 1.6m，含逐级踏步、双斜梁、支柱与平滑斜坡碰撞体，零软锁。

const F05Materials := preload("res://levels/liminal_64/batch_01/f05/F05Materials.gd")

const HALL_W: float = 20.0
const HALL_D: float = 32.0
const WALL_IN: float = 0.8
const WALL_OUT_X: float = 19.2
const WALL_OUT_Z: float = 31.2

# Central twin Koepe cage shaft void (x: 6.0..14.0, z: 13.8..18.2)
const SHAFT_X0: float = 6.0
const SHAFT_X1: float = 14.0
const SHAFT_Z0: float = 13.8
const SHAFT_Z1: float = 18.2

# Independent emergency incline (West) & A-frame switchback (East) bands
const STAIR_W: float = 1.6
const WEST_STAIR_X: float = 2.2
const EAST_STAIR_X: float = 17.8
# E1->E2 低侧窄踏跑（x 16.6..17.8）与 E2 平直廊道（x 17.9..19.2）并排占满东侧外廊 16.6..19.2。
const EAST_LOW_X: float = 17.2
const EAST_LOW_W: float = 1.2

@export_enum("A_Canonical", "B_WaterBallastL3", "C_MidShaftTransfer") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		shape_changed()

@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [variant_mode]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(HALL_W, 0.0, 0.0)),
		to_plan(Vector3(HALL_W, 0.0, HALL_D)),
		to_plan(Vector3(0.0, 0.0, HALL_D)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F05CatwalksAndEmergencyInclineRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_steel := F05Materials.soot_steel_truss()
	var m_brick := F05Materials.red_brown_brick()
	var m_concrete := F05Materials.concrete_deck()
	var m_pine := F05Materials.pine_plank()
	var m_edge := F05Materials.bright_steel_edge()
	var m_brass := F05Materials.brass_bell()
	var m_sign := F05Materials.porcelain_sign()
	var m_red := F05Materials.cable_red()
	var m_white := F05Materials.cable_white()
	var m_lamp := F05Materials.carbide_lamp_lens()

	# ── 1. Continuous heavy vertical steel shaft-frame & flank columns (-12m -> +16m) ──
	_build_vertical_frame_columns(root, m_steel, m_brick)

	# ── 2. Underground inset stations (-12m, -8m, -4m) & E0 (0m) surface loading hall ──
	_build_station_ring(root, "Inset_Em3_M12m", -12.0, true, false, false, m_concrete, m_steel, m_edge, m_brass, m_sign)
	_build_station_ring(root, "Inset_Em2_M8m",  -8.0,  false, true, false, m_concrete, m_steel, m_edge, m_brass, m_sign)
	_build_station_ring(root, "Inset_Em1_M4m",  -4.0,  false, true, false, m_concrete, m_steel, m_edge, m_brass, m_sign)
	_build_station_ring(root, "Surface_E0_0m",   0.0,  false, true, false, m_concrete, m_steel, m_edge, m_brass, m_sign)

	# ── 3. Above-ground stabilizer catwalks (E1 +4m, E2 +8m) with 1.4m offset catch landings ──
	_build_catwalk_tier(root, "Catwalk_E1_P4m", 4.0, 2.6, m_pine, m_steel, m_edge, m_brass, m_lamp)
	_build_catwalk_tier(root, "Catwalk_E2_P8m", 8.0, 6.6, m_pine, m_steel, m_edge, m_brass, m_lamp)

	# ── 4. Upper Koepe friction-sheave machine room rings (E3 +12m, E4 +16m) ──
	_build_station_ring(root, "SheaveRing_E3_P12m", 12.0, false, false, true, m_concrete, m_steel, m_edge, m_brass, m_sign)
	_build_station_ring(root, "SheaveRing_E4_P16m", 16.0, false, false, true, m_concrete, m_steel, m_edge, m_brass, m_sign)

	# ── 5. Permanent <= 26 deg (23.96 deg) emergency incline (-12m->0m) & A-frame switchbacks (0m->+16m) ──
	_build_emergency_incline_and_switchbacks(root, m_pine, m_steel, m_edge, m_brass)

	# ── 6. Variant-specific architectural details ──
	if variant_mode == 1:
		_build_variant_b_ballast_spurs(root, m_steel, m_edge, m_brass, m_red, m_white, m_lamp)
	elif variant_mode == 2:
		_build_variant_c_mid_shaft_transfer(root, m_pine, m_steel, m_edge, m_brass, m_sign)


# ==============================================================================
# 1. CONTINUOUS VERTICAL FRAME COLUMNS (-12m -> +16m)
# ==============================================================================
func _build_vertical_frame_columns(parent: Node3D, m_steel: Material, m_brick: Material) -> void:
	var grp := Node3D.new()
	grp.name = "VerticalShaftFrameColumns"
	parent.add_child(grp)

	var col_h: float = 28.0
	var y_mid: float = 2.0  # -12.0 .. +16.0
	var pts: Array[Vector2] = [
		Vector2(5.7, 13.5), Vector2(14.3, 13.5),
		Vector2(5.7, 18.5), Vector2(14.3, 18.5),
		Vector2(3.6, 5.0),  Vector2(16.4, 5.0),
		Vector2(3.6, 27.0), Vector2(16.4, 27.0),
	]
	for i in range(pts.size()):
		var pt: Vector2 = pts[i]
		_add_box_mesh(grp, "FrameCol_%02d" % i, Vector3(pt.x, y_mid, pt.y), Vector3(0.42, col_h, 0.42), Vector3.ZERO, m_steel)
		_add_box_mesh(grp, "FramePlinth_%02d" % i, Vector3(pt.x, -11.6, pt.y), Vector3(0.85, 0.80, 0.85), Vector3.ZERO, m_brick)
		_add_static_box(grp, "Col_FrameCol_%02d" % i, Vector3(pt.x, y_mid, pt.y), Vector3(0.44, col_h, 0.44), Vector3.ZERO)


# ==============================================================================
# 2. UNDERGROUND INSET STATIONS, E0 LOADING DECK & MACHINE ROOM RINGS
# ==============================================================================
func _build_station_ring(
	parent: Node3D,
	tag: String,
	y_top: float,
	is_grounded: bool,
	cut_west_incline: bool,
	cut_east_switchback: bool,
	m_deck: Material,
	m_steel: Material,
	m_edge: Material,
	m_brass: Material,
	m_sign: Material
) -> void:
	var grp := Node3D.new()
	grp.name = tag
	parent.add_child(grp)

	var slab_t: float = 0.56
	var x_l: float = 3.4 if cut_west_incline else WALL_IN
	var x_r: float = 16.6 if cut_east_switchback else WALL_OUT_X

	# North & South main hall aprons framing central twin shaft (z: 13.8..18.2)
	_add_framed_slab(grp, "NorthDeck", x_l, x_r, WALL_IN, SHAFT_Z0, y_top, slab_t, m_deck, m_steel)
	_add_framed_slab(grp, "SouthDeck", x_l, x_r, SHAFT_Z1, WALL_OUT_Z, y_top, slab_t, m_deck, m_steel)
	# West & East shaft-flank walkways
	_add_framed_slab(grp, "WestWalk", x_l, SHAFT_X0, SHAFT_Z0, SHAFT_Z1, y_top, slab_t, m_deck, m_steel)
	_add_framed_slab(grp, "EastWalk", SHAFT_X1, x_r, SHAFT_Z0, SHAFT_Z1, y_top, slab_t, m_deck, m_steel)

	# Stair landing pads at North (z: 0.8..4.2), Mid (z: 13.0..19.0) & South (z: 27.8..31.2)
	if cut_west_incline:
		_add_framed_slab(grp, "WestLand_N", WALL_IN, 3.4, WALL_IN, 4.2, y_top, slab_t, m_deck, m_steel)
		_add_framed_slab(grp, "WestLand_M", WALL_IN, 3.4, 13.0, 19.0, y_top, slab_t, m_deck, m_steel)
		_add_framed_slab(grp, "WestLand_S", WALL_IN, 3.4, 27.8, WALL_OUT_Z, y_top, slab_t, m_deck, m_steel)
	if cut_east_switchback:
		# 垫板南缘与踏跑末端（z=4.0）平齐：06/07 北端上来时不留台阶，真实胶囊才踏得上去
		_add_framed_slab(grp, "EastLand_N", 16.6, WALL_OUT_X, WALL_IN, 4.0, y_top, slab_t, m_deck, m_steel)
		_add_framed_slab(grp, "EastLand_M", 16.6, WALL_OUT_X, 13.0, 19.0, y_top, slab_t, m_deck, m_steel)
		_add_framed_slab(grp, "EastLand_S", 16.6, WALL_OUT_X, 27.8, WALL_OUT_Z, y_top, slab_t, m_deck, m_steel)

	# Bright steel curb edges around twin cage shaft + porcelain depth plaque + brass signal bell
	_add_box_mesh(grp, "ShaftRim_N", Vector3(10.0, y_top + 0.02, SHAFT_Z0 - 0.10), Vector3(8.4, 0.05, 0.20), Vector3.ZERO, m_edge, false)
	_add_box_mesh(grp, "ShaftRim_S", Vector3(10.0, y_top + 0.02, SHAFT_Z1 + 0.10), Vector3(8.4, 0.05, 0.20), Vector3.ZERO, m_edge, false)
	_add_box_mesh(grp, "DepthPlaque", Vector3(SHAFT_X0 - 0.35, y_top + 2.2, SHAFT_Z0 - 0.25), Vector3(0.55, 0.35, 0.06), Vector3.ZERO, m_sign)
	_add_cyl_mesh(grp, "SignalBell", Vector3(SHAFT_X1 + 0.35, y_top + 1.9, SHAFT_Z0 - 0.25), 0.18, 0.24, m_brass)

	# Shaft side guard rails (leaving North & South boarding gates open)
	_add_guard_rail(grp, "ShaftRail_W", Vector3(SHAFT_X0 - 0.10, y_top, SHAFT_Z0), Vector3(SHAFT_X0 - 0.10, y_top, SHAFT_Z1), m_steel, m_brass)
	_add_guard_rail(grp, "ShaftRail_E", Vector3(SHAFT_X1 + 0.10, y_top, SHAFT_Z0), Vector3(SHAFT_X1 + 0.10, y_top, SHAFT_Z1), m_steel, m_brass)

	# Under-slung I-beams + triangular wall corbel brackets (zero floating!)
	if not is_grounded:
		var y_u: float = y_top - slab_t
		for z_b in [6.0, SHAFT_Z0 - 0.20, SHAFT_Z1 + 0.20, 26.0]:
			_add_box_mesh(grp, "IBeamWeb_%d" % int(z_b), Vector3(0.5 * (x_l + x_r), y_u - 0.18, z_b), Vector3(x_r - x_l, 0.36, 0.14), Vector3.ZERO, m_steel)
			_add_box_mesh(grp, "IBeamFlg_%d" % int(z_b), Vector3(0.5 * (x_l + x_r), y_u - 0.38, z_b), Vector3(x_r - x_l, 0.08, 0.32), Vector3.ZERO, m_steel)
		for xc in [6.0, 10.0, 14.0]:
			_add_wall_corbel(grp, "CorbelN_%d" % int(xc), Vector3(xc, y_u, WALL_IN), Vector3(0.0, 0.0, 1.0), 2.4, 1.7, m_steel)
			_add_wall_corbel(grp, "CorbelS_%d" % int(xc), Vector3(xc, y_u, WALL_OUT_Z), Vector3(0.0, 0.0, -1.0), 2.4, 1.7, m_steel)


# ==============================================================================
# 3. E1/E2 HEADFRAME STABILIZER CATWALKS + 1.4m OFFSET CATCH LANDINGS
# ==============================================================================
func _build_catwalk_tier(
	parent: Node3D,
	tag: String,
	y_top: float,
	y_catch: float,
	m_pine: Material,
	m_steel: Material,
	m_edge: Material,
	m_brass: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = tag
	parent.add_child(grp)

	var slab_t: float = 0.50
	# Perimeter stabilizer catwalk loop around twin shaft (width = 2.0m >= 1.2m)
	_add_framed_slab(grp, "Cat_N", 3.6, 16.4, 11.8, SHAFT_Z0, y_top, slab_t, m_pine, m_steel)
	_add_framed_slab(grp, "Cat_S", 3.6, 16.4, SHAFT_Z1, 20.2, y_top, slab_t, m_pine, m_steel)
	_add_framed_slab(grp, "Cat_W", 3.6, SHAFT_X0, SHAFT_Z0, SHAFT_Z1, y_top, slab_t, m_pine, m_steel)
	_add_framed_slab(grp, "Cat_E", SHAFT_X1, 16.4, SHAFT_Z0, SHAFT_Z1, y_top, slab_t, m_pine, m_steel)

	# East switchback stair landing spur connecting catwalk to East A-frame stair
	_add_framed_slab(grp, "EastStairSpur", 16.4, WALL_OUT_X, 13.0, 19.0, y_top, slab_t, m_pine, m_steel)

	# Diagonal steel knee-braces anchoring catwalk to shaft corner columns (zero floating)
	for cx in [5.7, 14.3]:
		_add_strut_between(grp, "CatBraceN_%d" % int(cx * 10), Vector3(cx, y_top - 2.0, 13.5), Vector3(cx, y_top - 0.45, 11.9), 0.18, 0.18, m_steel)
		_add_strut_between(grp, "CatBraceS_%d" % int(cx * 10), Vector3(cx, y_top - 2.0, 18.5), Vector3(cx, y_top - 0.45, 20.1), 0.18, 0.18, m_steel)

	# Bright steel inner edge & railings
	_add_box_mesh(grp, "CatEdgeN", Vector3(10.0, y_top + 0.02, SHAFT_Z0 - 0.08), Vector3(8.2, 0.04, 0.16), Vector3.ZERO, m_edge, false)
	_add_box_mesh(grp, "CatEdgeS", Vector3(10.0, y_top + 0.02, SHAFT_Z1 + 0.08), Vector3(8.2, 0.04, 0.16), Vector3.ZERO, m_edge, false)
	_add_guard_rail(grp, "CatRail_OuterN", Vector3(3.6, y_top, 11.88), Vector3(16.4, y_top, 11.88), m_steel, m_brass)
	_add_guard_rail(grp, "CatRail_OuterS", Vector3(3.6, y_top, 20.12), Vector3(16.4, y_top, 20.12), m_steel, m_brass)

	# 1.4m-wide offset anti-softlock catch landing below catwalk (y_catch = y_top - 1.4m)
	_add_framed_slab(grp, "CatchLanding_N", 5.6, 14.4, 10.4, 11.8, y_catch, 0.42, m_pine, m_steel)
	_add_framed_slab(grp, "CatchLanding_S", 5.6, 14.4, 20.2, 21.6, y_catch, 0.42, m_pine, m_steel)
	for cx in [6.2, 13.8]:
		_add_strut_between(grp, "CatchBraceN_%d" % int(cx * 10), Vector3(cx, y_catch - 1.5, 13.4), Vector3(cx, y_catch - 0.35, 10.6), 0.16, 0.16, m_steel)
		_add_strut_between(grp, "CatchBraceS_%d" % int(cx * 10), Vector3(cx, y_catch - 1.5, 18.6), Vector3(cx, y_catch - 0.35, 21.4), 0.16, 0.16, m_steel)

	# Carbide work lamp
	_add_box_mesh(grp, "CatLamp", Vector3(5.6, y_top + 2.2, 12.2), Vector3(0.24, 0.32, 0.24), Vector3.ZERO, m_lamp, false)


# ==============================================================================
# 4. PERMANENT <= 26 DEG (23.96 DEG) EMERGENCY INCLINE & A-FRAME SWITCHBACKS
# ==============================================================================
func _build_emergency_incline_and_switchbacks(
	parent: Node3D,
	m_pine: Material,
	m_steel: Material,
	m_edge: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "EmergencyInclineAndAFrameSwitchbacks_24deg"
	parent.add_child(grp)

	# Every flight: dy = 4.0m, horizontal run = 9.0m -> atan2(4.0, 9.0) = 23.96 deg <= 26.0 deg!
	# Underground emergency incline (-12m -> 0m) along West wall (x = 2.2)
	var flights: Array[Dictionary] = [
		{"name": "Incline_01_W_M12_M8", "p0": Vector3(WEST_STAIR_X, -12.0, 4.0),  "p1": Vector3(WEST_STAIR_X, -8.0, 13.0), "west": true},
		{"name": "Incline_02_W_M8_M4",  "p0": Vector3(WEST_STAIR_X, -8.0,  19.0), "p1": Vector3(WEST_STAIR_X, -4.0, 28.0), "west": true},
		{"name": "Incline_03_W_M4_0",   "p0": Vector3(WEST_STAIR_X, -4.0,  28.0), "p1": Vector3(WEST_STAIR_X,  0.0, 19.0), "west": true},
		# Above-ground A-frame strut switchback stairs (0m -> +16m) along East flank (x = 17.8)
		{"name": "AFrame_04_E_0_P4",    "p0": Vector3(EAST_STAIR_X,  0.0,  4.0),  "p1": Vector3(EAST_STAIR_X,  4.0, 13.0), "west": false},
		# E1 -> E2：窄踏跑贴东侧外廊的西半条（x 17.2，宽 1.2），到 S 端垫板后沿东墙的平直廊道（东半条）回到 E2 马道。
		# 原先 05 与 06 同 x 叠成回折，06 在 z≈26 处离 05 只剩 <1.4m 净空，真实玩家被顶死、到不了 E2 / E3。
		{"name": "AFrame_05_E_P4_P8",   "p0": Vector3(EAST_LOW_X,     4.0,  19.0), "p1": Vector3(EAST_LOW_X,     8.0, 28.0), "west": false, "width": EAST_LOW_W},
		# E2 -> E3：从 E2 马道（z 13）向北上到 E3 环的东北垫板（z 4），与 04（0..4m）、07（12..16m）上下错开 >= 4m。
		{"name": "AFrame_06_E_P8_P12",  "p0": Vector3(EAST_STAIR_X,  8.0,  13.0), "p1": Vector3(EAST_STAIR_X, 12.0,  4.0), "west": false},
		{"name": "AFrame_07_E_P12_P16", "p0": Vector3(EAST_STAIR_X, 12.0,  13.0), "p1": Vector3(EAST_STAIR_X, 16.0,  4.0), "west": false},
	]
	for fl in flights:
		_build_incline_flight(grp, String(fl["name"]), fl["p0"] as Vector3, fl["p1"] as Vector3, bool(fl["west"]), m_pine, m_steel, m_edge, m_brass, float(fl.get("width", STAIR_W)))
	_build_e2_south_corridor(grp, m_pine, m_steel, m_edge, m_brass)


func _build_incline_flight(
	parent: Node3D,
	fname: String,
	p0: Vector3,
	p1: Vector3,
	is_west: bool,
	m_pine: Material,
	m_steel: Material,
	m_edge: Material,
	m_brass: Material,
	width: float = STAIR_W
) -> void:
	var fnode := Node3D.new()
	fnode.name = fname
	parent.add_child(fnode)

	var dz: float = p1.z - p0.z
	var steps: int = 20
	var step_z: float = dz / float(steps)
	var x_in: float = p0.x + (width * 0.5 if is_west else -width * 0.5)
	var x_wall: float = WALL_IN if is_west else WALL_OUT_X

	# 20 pine plank treads + bright steel nosing
	for i in range(steps):
		var zt: float = p0.z + (float(i) + 0.5) * step_z
		var yt: float = lerpf(p0.y, p1.y, float(i + 1) / float(steps))
		_add_box_mesh(fnode, "Tread_%02d" % i, Vector3(p0.x, yt - 0.04, zt), Vector3(width - 0.12, 0.08, absf(step_z) + 0.04), Vector3.ZERO, m_pine)
		var zn: float = zt - signf(step_z) * (absf(step_z) * 0.44)
		_add_box_mesh(fnode, "Nose_%02d" % i, Vector3(p0.x, yt - 0.015, zn), Vector3(width - 0.16, 0.03, 0.06), Vector3.ZERO, m_edge, false)

	# Twin soot-steel inclined stringers + brass handrail + balusters
	for sx: float in [-width * 0.48, width * 0.48]:
		var tag := "R" if sx > 0.0 else "L"
		_add_strut_between(fnode, "Stringer_%s" % tag, p0 + Vector3(sx, -0.14, 0.0), p1 + Vector3(sx, -0.14, 0.0), 0.30, 0.10, m_steel)

	_add_strut_between(fnode, "BrassHandrail", Vector3(x_in, p0.y + 1.05, p0.z), Vector3(x_in, p1.y + 1.05, p1.z), 0.06, 0.07, m_brass)
	for k in range(5):
		var f: float = float(k) / 4.0
		_add_box_mesh(fnode, "Post_%d" % k, Vector3(x_in, lerpf(p0.y, p1.y, f) + 0.52, lerpf(p0.z, p1.z, f)), Vector3(0.07, 1.05, 0.07), Vector3.ZERO, m_steel)

	# Mid-flight grounded support column + wall anchor diagonal brace
	var pm := 0.5 * (p0 + p1)
	var col_h: float = maxf(0.5, pm.y - p0.y - 0.18)
	_add_box_mesh(fnode, "MidCol", Vector3(x_in, p0.y + col_h * 0.5, pm.z), Vector3(0.18, col_h, 0.18), Vector3.ZERO, m_steel)
	_add_strut_between(fnode, "WallBrace", Vector3(x_wall, pm.y - 1.3, pm.z), Vector3(x_in, pm.y - 0.20, pm.z), 0.15, 0.16, m_steel)

	# Smooth 23.96 deg ramp StaticBody3D collider
	_add_static_ramp_between(fnode, "Col_InclineRamp", p0 + Vector3(0.0, -0.14, 0.0), p1 + Vector3(0.0, -0.14, 0.0), width, 0.26)


# E2 (+8m) 东侧平直廊道：05 在 S 端（z 28）上到 +8m 的垫板后，沿东墙 x 17.9..19.2 回走到 E2 马道（z 13..19）。
func _build_e2_south_corridor(parent: Node3D, m_pine: Material, m_steel: Material, m_edge: Material, m_brass: Material) -> void:
	var grp := Node3D.new()
	grp.name = "E2_SouthLanding_And_Corridor"
	parent.add_child(grp)
	_add_framed_slab(grp, "E2_SouthPad", 16.6, WALL_OUT_X, 28.0, WALL_OUT_Z, 8.0, 0.5, m_pine, m_steel)
	_add_framed_slab(grp, "E2_EastCorridor", 17.9, WALL_OUT_X, 19.0, 28.0, 8.0, 0.5, m_pine, m_steel)
	_add_guard_rail(grp, "E2_CorridorRail", Vector3(17.9, 8.0, 19.0), Vector3(17.9, 8.0, 28.0), m_steel, m_brass)


# ==============================================================================
# 5. VARIANT B & C ARCHITECTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_ballast_spurs(
	parent: Node3D,
	m_steel: Material,
	m_edge: Material,
	m_brass: Material,
	m_red: Material,
	m_white: Material,
	m_lamp: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_WaterBallastL3_Spurs"
	parent.add_child(grp)

	# High-level booster pump pipe gallery + red/white Koepe cable guide indicators
	_add_framed_slab(grp, "BoosterSpur_E3", 6.0, 14.0, 11.2, 13.6, 12.0, 0.48, m_edge, m_steel)
	_add_box_mesh(grp, "BrassHydraulicMain", Vector3(6.2, 13.4, 12.0), Vector3(0.32, 0.32, 16.0), Vector3.ZERO, m_brass)
	_add_cyl_mesh(grp, "CableGuideRed_A", Vector3(8.0, 14.0, 13.9), 0.08, 12.0, m_red)
	_add_cyl_mesh(grp, "CableGuideWhite_B", Vector3(12.0, 14.0, 13.9), 0.08, 12.0, m_white)
	_add_box_mesh(grp, "BoosterLamp", Vector3(10.0, 14.2, 12.0), Vector3(0.30, 0.36, 0.30), Vector3.ZERO, m_lamp, false)


func _build_variant_c_mid_shaft_transfer(
	parent: Node3D,
	m_pine: Material,
	m_steel: Material,
	m_edge: Material,
	m_brass: Material,
	m_sign: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_MidShaftTransferBridge"
	parent.add_child(grp)

	# Mid-shaft transfer bridge spanning twin cages at E1 (+4.0m) along z = 16.0 (x: 6.0..14.0)
	var y_b: float = 4.0
	_add_framed_slab(grp, "MidTransferDeck", SHAFT_X0, SHAFT_X1, 15.2, 16.8, y_b, 0.44, m_pine, m_steel)
	_add_box_mesh(grp, "MidTransferEdgeN", Vector3(10.0, y_b + 0.02, 15.26), Vector3(8.0, 0.04, 0.14), Vector3.ZERO, m_edge, false)
	_add_guard_rail(grp, "MidTransferRailN", Vector3(SHAFT_X0, y_b, 15.26), Vector3(SHAFT_X1, y_b, 15.26), m_steel, m_brass)
	_add_guard_rail(grp, "MidTransferRailS", Vector3(SHAFT_X0, y_b, 16.74), Vector3(SHAFT_X1, y_b, 16.74), m_steel, m_brass)
	# Heavy diagonal steel knee-braces anchored into shaft walls
	_add_strut_between(grp, "TransferBraceW", Vector3(SHAFT_X0 - 0.1, y_b - 1.8, 16.0), Vector3(SHAFT_X0 + 2.2, y_b - 0.40, 16.0), 0.18, 0.18, m_steel)
	_add_strut_between(grp, "TransferBraceE", Vector3(SHAFT_X1 + 0.1, y_b - 1.8, 16.0), Vector3(SHAFT_X1 - 2.2, y_b - 0.40, 16.0), 0.18, 0.18, m_steel)
	_add_box_mesh(grp, "TransferSign", Vector3(10.0, y_b + 1.3, 15.22), Vector3(0.90, 0.30, 0.06), Vector3.ZERO, m_sign)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
func _add_framed_slab(
	parent: Node3D,
	sname: String,
	x0: float,
	x1: float,
	z0: float,
	z1: float,
	y_top: float,
	thick: float,
	m_deck: Material,
	m_steel: Material
) -> void:
	var w: float = x1 - x0
	var d: float = z1 - z0
	if w < 0.1 or d < 0.1:
		return
	var cx: float = 0.5 * (x0 + x1)
	var cz: float = 0.5 * (z0 + z1)
	var deck_h: float = 0.14
	var sub_h: float = maxf(0.28, thick - deck_h)
	_add_box_mesh(parent, sname + "_Deck", Vector3(cx, y_top - deck_h * 0.5, cz), Vector3(w, deck_h, d), Vector3.ZERO, m_deck)
	_add_box_mesh(parent, sname + "_SteelSub", Vector3(cx, y_top - deck_h - sub_h * 0.5, cz), Vector3(w - 0.06, sub_h, d - 0.06), Vector3.ZERO, m_steel)
	_add_static_box(parent, "Col_" + sname, Vector3(cx, y_top - thick * 0.5, cz), Vector3(w, thick, d), Vector3.ZERO)


func _add_wall_corbel(
	parent: Node3D,
	cname: String,
	wall_origin: Vector3,
	inward_dir: Vector3,
	reach: float,
	drop_h: float,
	m_steel: Material
) -> void:
	var dir := inward_dir.normalized()
	var p_top := wall_origin + dir * 0.10
	var p_bot := wall_origin + dir * 0.10 + Vector3(0.0, -drop_h, 0.0)
	var p_tip := wall_origin + dir * reach + Vector3(0.0, -0.14, 0.0)
	_add_strut_between(parent, cname + "_Plate", p_top, p_bot, 0.20, 0.28, m_steel)
	_add_strut_between(parent, cname + "_Diag", p_bot + Vector3(0.0, 0.16, 0.0), p_tip, 0.18, 0.20, m_steel)
	_add_strut_between(parent, cname + "_Web", p_top.lerp(p_bot, 0.45), p_top.lerp(p_tip, 0.55), 0.12, 0.14, m_steel)


func _add_guard_rail(
	parent: Node3D,
	rname: String,
	p0: Vector3,
	p1: Vector3,
	m_steel: Material,
	m_brass: Material
) -> void:
	var rail_h: float = 1.05
	var length: float = p0.distance_to(p1)
	if length < 0.2:
		return
	var posts: int = maxi(2, int(ceil(length / 2.2)) + 1)
	for i in range(posts):
		var pt := p0.lerp(p1, float(i) / float(posts - 1))
		_add_box_mesh(parent, "%s_P%d" % [rname, i], pt + Vector3(0.0, rail_h * 0.5, 0.0), Vector3(0.08, rail_h, 0.08), Vector3.ZERO, m_steel)
	_add_strut_between(parent, rname + "_Top", p0 + Vector3(0.0, rail_h, 0.0), p1 + Vector3(0.0, rail_h, 0.0), 0.06, 0.07, m_brass)
	_add_strut_between(parent, rname + "_Mid", p0 + Vector3(0.0, rail_h * 0.52, 0.0), p1 + Vector3(0.0, rail_h * 0.52, 0.0), 0.04, 0.04, m_steel)
	_add_strut_between(parent, rname + "_Toe", p0 + Vector3(0.0, 0.08, 0.0), p1 + Vector3(0.0, 0.08, 0.0), 0.14, 0.04, m_steel)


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
	cm.radial_segments = 12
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


func _add_static_box(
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
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	parent.add_child(sb)
	return sb


func _add_static_ramp_between(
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
