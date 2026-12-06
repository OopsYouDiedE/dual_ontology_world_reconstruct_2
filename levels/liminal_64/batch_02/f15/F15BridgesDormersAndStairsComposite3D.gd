@tool
class_name F15BridgesDormersAndStairsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F15 · 爱丁堡叠层坡地石屋（S07-01，24×28×24m）SA-05 复合建筑构件：
## 1) E1(+4m) 跨巷 8m 石拱桥（0.8m 实心桥板 + 26mm 磨白砂岩倒角压顶）+ 悬挑连廊
##    （衔接 F15_E/W_E1 AP_Gallery(6×4)，外挂铁栏留 1.2m 缺口绑麻绳）。
## 2) E3(+12m) 阁楼老虎窗檐道与烟囱木桥（2.4m 可跳跨度，视觉 0.65m / 碰撞宽 1.10m）。
## 3) 东西两翼常驻 26.0 deg 室外之字贴崖石阶坡与室内公共楼梯井（全标高 E-1 <-> E3 串联零软锁，平滑 Clip）。
## 所有可走 StaticBody3D 加入 "walkable" 组，全用 F15Materials 材质，零占位。

const F15Materials := preload("res://levels/liminal_64/batch_02/f15/F15Materials.gd")

@export_enum("A_Canonical", "B_FloodPeakFloatingBridge", "C_DoubleLoopCellarCut") var variant_mode: int = 0:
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
		to_plan(Vector3(24.0, 0.0, 28.0)),
		to_plan(Vector3(0.0, 0.0, 28.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F15BridgesDormersAndStairsRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_iron := F15Materials.black_cast_iron_stair()
	var m_sandstone := F15Materials.soot_sandstone()
	var m_cobble := F15Materials.rain_granite_cobble()
	var m_coping := F15Materials.honed_sandstone_coping()
	var m_brass := F15Materials.brass_lamp_valve()
	var m_sign := F15Materials.porcelain_close_sign()
	var m_weight := F15Materials.red_counterweight()
	var m_culvert := F15Materials.bronze_culvert()
	var m_slate := F15Materials.slate_pitched_roof()
	var m_water := F15Materials.close_flood_water()
	var m_lamp := F15Materials.gas_streetlamp_glow()
	var m_moss := F15Materials.moss_drain_stain()

	# ── 1. E1 (+4.0m) 8m cross-alley stone arch bridge + cantilevered galleries (connects F15_E/W_E1) ──
	_build_e1_arch_bridge_and_galleries(root, m_cobble, m_sandstone, m_coping, m_iron, m_brass, m_sign, m_lamp, m_weight)

	# ── 2. E3 (+12.0m) attic dormer cornice walks & chimney timber bridges (0.65m vis / 1.10m col, 2.4m jump) ──
	_build_e3_dormers_and_chimney_bridges(root, m_sandstone, m_coping, m_slate, m_iron)

	# ── 3. Permanent 26.0 deg exterior zigzag cliff stairs & interior public stairwells (E-1 -> E3) ──
	_build_exterior_and_interior_stairs(root, m_cobble, m_sandstone, m_coping, m_iron)

	# ── 4. Variant B & C architectural additions ──
	if variant_mode == 1:
		_build_variant_b_flood_floating_bridge(root, m_water, m_cobble, m_culvert, m_brass)
	elif variant_mode == 2:
		_build_variant_c_cellar_shortcut(root, m_cobble, m_sandstone, m_coping, m_iron, m_moss)


# ==============================================================================
# 1. E1 (+4.0m) 8m CROSS-ALLEY STONE ARCH BRIDGE & CANTILEVERED GALLERIES
# ==============================================================================
func _build_e1_arch_bridge_and_galleries(
	parent: Node3D,
	m_cobble: Material,
	m_sandstone: Material,
	m_coping: Material,
	m_iron: Material,
	m_brass: Material,
	m_sign: Material,
	m_lamp: Material,
	m_weight: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E1_StoneArchBridgeAndGalleries_P4m"
	parent.add_child(grp)

	var y_e1: float = 4.0
	# 8.0m-span stone arch bridge across central Close (x: 8.0..16.0, z: 12.2..15.8, thickness = 0.80m)
	_add_box_mesh(grp, "ArchBridgeDeck", Vector3(12.0, y_e1 - 0.12, 14.0), Vector3(8.0, 0.24, 3.6), Vector3.ZERO, m_cobble)
	_add_box_mesh(grp, "ArchBridgeVaultCore", Vector3(12.0, y_e1 - 0.52, 14.0), Vector3(8.0, 0.56, 3.5), Vector3.ZERO, m_sandstone)
	# 26mm honed sandstone 45-deg beveled coping along both parapets
	_add_box_mesh(grp, "BridgeCopingN", Vector3(12.0, y_e1 + 0.02, 12.30), Vector3(8.0, 0.06, 0.24), Vector3.ZERO, m_coping, false)
	_add_box_mesh(grp, "BridgeCopingS", Vector3(12.0, y_e1 + 0.02, 15.70), Vector3(8.0, 0.06, 0.24), Vector3.ZERO, m_coping, false)
	# The 19-deg Close ramp (x 10.2..13.8) climbs through the span and reaches deck level (y=4) at z~13.1,
	# so only the two haunches beside the ramp carry collision; the ramp itself is the deck in the middle.
	_add_walkable_box(grp, "Col_ArchBridge_W", Vector3(9.1, y_e1 - 0.40, 14.0), Vector3(2.2, 0.80, 3.6), Vector3.ZERO)
	_add_walkable_box(grp, "Col_ArchBridge_E", Vector3(14.9, y_e1 - 0.40, 14.0), Vector3(2.2, 0.80, 3.6), Vector3.ZERO)

	# Heavy sandstone arch haunch ribs anchoring bridge into West (x=8.0) & East (x=16.0) tenement walls
	for sz in [12.5, 15.5]:
		_add_strut_between(grp, "ArchHaunchW_%d" % int(sz * 10), Vector3(8.0, 0.8, sz), Vector3(11.4, y_e1 - 0.65, sz), 0.55, 0.50, m_sandstone)
		_add_strut_between(grp, "ArchHaunchE_%d" % int(sz * 10), Vector3(16.0, 0.8, sz), Vector3(12.6, y_e1 - 0.65, sz), 0.55, 0.50, m_sandstone)

	# Porcelain Edinburgh Close plaque + red hoist counterweight + corner gas streetlamp
	_add_box_mesh(grp, "EdinburghCloseSign", Vector3(12.0, y_e1 + 1.4, 12.24), Vector3(1.1, 0.36, 0.06), Vector3.ZERO, m_sign, false)
	_add_box_mesh(grp, "RedCounterweight", Vector3(8.4, y_e1 + 2.0, 10.2), Vector3(0.42, 1.4, 0.42), Vector3.ZERO, m_weight)
	_add_box_mesh(grp, "CornerStreetLamp", Vector3(8.3, y_e1 + 2.4, 12.3), Vector3(0.28, 0.40, 0.28), Vector3.ZERO, m_lamp, false)

	# Cantilevered side galleries (x: 6.9..8.0 West & 16.0..17.1 East, collision width = 1.10m)
	# Plus flush East/West port connector passages to F15_W_E1 (x=0.8) & F15_E_E1 (x=23.2)
	for is_west in [true, false]:
		var tag := "W" if is_west else "E"
		var xg: float = 7.45 if is_west else 16.55
		var x_wall: float = 8.0 if is_west else 16.0
		var x_rail: float = 6.98 if is_west else 17.02
		var dir_out: float = -1.0 if is_west else 1.0

		_add_box_mesh(grp, "SideGallery_%s" % tag, Vector3(xg, y_e1 - 0.22, 14.0), Vector3(1.10, 0.44, 20.0), Vector3.ZERO, m_cobble)
		_add_walkable_box(grp, "Col_SideGallery_%s" % tag, Vector3(xg, y_e1 - 0.22, 14.0), Vector3(1.10, 0.44, 20.0), Vector3.ZERO)
		# Cast-iron corbel brackets every 4.0m
		for zc in [6.0, 10.0, 14.0, 18.0, 22.0]:
			_add_strut_between(grp, "GalCorbel_%s_%d" % [tag, int(zc)], Vector3(x_wall, y_e1 - 1.4, zc), Vector3(x_rail, y_e1 - 0.36, zc), 0.16, 0.18, m_iron)

		# External iron balustrade leaving 1.2m hemp-rope/brass-cord gap at z: 16.4..17.6
		_add_iron_rail(grp, "GalRailA_%s" % tag, Vector3(x_rail, y_e1, 4.2), Vector3(x_rail, y_e1, 16.4), m_iron, m_brass)
		_add_iron_rail(grp, "GalRailB_%s" % tag, Vector3(x_rail, y_e1, 17.6), Vector3(x_rail, y_e1, 23.8), m_iron, m_brass)
		# Hemp-rope / brass tie-cord sag across the 1.2m gap
		var p_sag := Vector3(x_rail, y_e1 + 0.58, 17.0)
		_add_strut_between(grp, "RopeGapA_%s" % tag, Vector3(x_rail, y_e1 + 0.92, 16.4), p_sag, 0.05, 0.05, m_coping)
		_add_strut_between(grp, "RopeGapB_%s" % tag, p_sag, Vector3(x_rail, y_e1 + 0.92, 17.6), 0.05, 0.05, m_coping)

		# Flush East/West AP_Gallery(6x4) port connector passage
		var x_port_mid: float = 4.0 if is_west else 20.0
		_add_box_mesh(grp, "PortBridge_%s" % tag, Vector3(x_port_mid, y_e1 - 0.25, 14.0), Vector3(6.4, 0.50, 4.0), Vector3.ZERO, m_cobble)
		_add_walkable_box(grp, "Col_PortBridge_%s" % tag, Vector3(x_port_mid, y_e1 - 0.25, 14.0), Vector3(6.4, 0.50, 4.0), Vector3.ZERO)


# ==============================================================================
# 2. E3 (+12.0m) ATTIC DORMER CORNICE WALKS & CHIMNEY TIMBER BRIDGES (2.4m JUMP)
# ==============================================================================
func _build_e3_dormers_and_chimney_bridges(
	parent: Node3D,
	m_sandstone: Material,
	m_coping: Material,
	m_slate: Material,
	m_iron: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E3_AtticDormersAndChimneyBridges_P12m"
	parent.add_child(grp)

	var y_e3: float = 12.0
	var vis_w: float = 0.65
	var col_w: float = 1.10

	# West & East attic dormer cornice eaves walks (x = 7.6 & x = 16.4, z: 4.0..24.0)
	for is_west in [true, false]:
		var tag := "W" if is_west else "E"
		var xe: float = 7.6 if is_west else 16.4
		var x_roof: float = 6.2 if is_west else 17.8
		_add_box_mesh(grp, "DormerWalk_%s" % tag, Vector3(xe, y_e3 - 0.18, 14.0), Vector3(vis_w, 0.36, 20.0), Vector3.ZERO, m_sandstone)
		_add_box_mesh(grp, "DormerEdge_%s" % tag, Vector3(xe, y_e3 + 0.02, 14.0), Vector3(vis_w + 0.04, 0.05, 20.0), Vector3.ZERO, m_coping, false)
		_add_walkable_box(grp, "Col_DormerWalk_%s" % tag, Vector3(xe, y_e3 - 0.18, 14.0), Vector3(col_w, 0.38, 20.0), Vector3.ZERO)

		# Slate dormer hoods & masonry chimney stacks every 8m
		for zd in [8.0, 16.0, 22.0]:
			_add_box_mesh(grp, "DormerHood_%s_%d" % [tag, int(zd)], Vector3(x_roof, y_e3 + 1.4, zd), Vector3(1.8, 2.2, 2.2), Vector3.ZERO, m_slate)
			_add_box_mesh(grp, "DormerCorbel_%s_%d" % [tag, int(zd)], Vector3(xe, y_e3 - 0.70, zd), Vector3(0.70, 0.75, 0.40), Vector3.ZERO, m_sandstone)

	# Chimney timber bridges with exact 2.4m jumpable gaps (z = 8.0 & z = 20.0, 0.65m vis / 1.10m col)
	# Bridge 1 (z = 8.0): spans x: 7.9 .. 13.6 (leaving 2.4m jump to East dormer at x = 16.0!)
	_add_box_mesh(grp, "ChimneyBridge_N", Vector3(10.75, y_e3 - 0.16, 8.0), Vector3(5.7, 0.32, vis_w), Vector3.ZERO, m_slate)
	_add_box_mesh(grp, "ChimneyBridgeTip_N", Vector3(13.48, y_e3 + 0.02, 8.0), Vector3(0.24, 0.05, vis_w + 0.04), Vector3.ZERO, m_coping, false)
	_add_walkable_box(grp, "Col_ChimneyBridge_N", Vector3(10.75, y_e3 - 0.16, 8.0), Vector3(5.7, 0.34, col_w), Vector3.ZERO)
	_add_strut_between(grp, "ChimneyBrace_N", Vector3(7.6, y_e3 - 2.0, 8.0), Vector3(11.6, y_e3 - 0.30, 8.0), 0.16, 0.16, m_iron)

	# Bridge 2 (z = 20.0): spans x: 10.4 .. 16.1 (leaving 2.4m jump to West dormer at x = 8.0!)
	_add_box_mesh(grp, "ChimneyBridge_S", Vector3(13.25, y_e3 - 0.16, 20.0), Vector3(5.7, 0.32, vis_w), Vector3.ZERO, m_slate)
	_add_box_mesh(grp, "ChimneyBridgeTip_S", Vector3(10.52, y_e3 + 0.02, 20.0), Vector3(0.24, 0.05, vis_w + 0.04), Vector3.ZERO, m_coping, false)
	_add_walkable_box(grp, "Col_ChimneyBridge_S", Vector3(13.25, y_e3 - 0.16, 20.0), Vector3(5.7, 0.34, col_w), Vector3.ZERO)
	_add_strut_between(grp, "ChimneyBrace_S", Vector3(16.4, y_e3 - 2.0, 20.0), Vector3(12.4, y_e3 - 0.30, 20.0), 0.16, 0.16, m_iron)


# ==============================================================================
# 3. PERMANENT 26.0 DEG EXTERIOR ZIGZAG CLIFF STAIRS & INTERIOR STAIRWELLS
# ==============================================================================
func _build_exterior_and_interior_stairs(
	parent: Node3D,
	m_cobble: Material,
	m_sandstone: Material,
	m_coping: Material,
	m_iron: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "ExteriorCliffZigzagAndInteriorStairs_26deg"
	parent.add_child(grp)

	# Exterior West & East 26.0 deg zigzag stone stair-ramps (E-1 -4m -> E3 +12m)
	# Each 4.0m vertical story: horizontal run = 8.20m -> atan2(4.0, 8.20) = 26.00 deg <= 28 deg!
	var ext_sides: Array[Dictionary] = [
		{"name": "ExtZigzag_West", "x": 1.8,  "za": 3.8,  "zb": 12.0},
		{"name": "ExtZigzag_East", "x": 22.2, "za": 24.2, "zb": 16.0},
	]
	for sd in ext_sides:
		var snode := Node3D.new()
		snode.name = String(sd["name"])
		grp.add_child(snode)
		var xs: float = float(sd["x"])
		var za: float = float(sd["za"])
		var zb: float = float(sd["zb"])
		for ti in range(4):  # -4->0, 0->4, 4->8, 8->12
			var y0: float = -4.0 + float(ti) * 4.0
			var y1: float = y0 + 4.0
			var p0 := Vector3(xs, y0, za if ti % 2 == 0 else zb)
			var p1 := Vector3(xs, y1, zb if ti % 2 == 0 else za)
			_build_26deg_stair_flight(snode, "Flight_%d" % ti, p0, p1, 1.4, m_cobble, m_sandstone, m_coping, m_iron)
			_add_box_mesh(snode, "Land_%d" % ti, Vector3(xs, y1 - 0.24, p1.z), Vector3(1.8, 0.48, 1.8), Vector3.ZERO, m_sandstone)
			_add_walkable_box(snode, "Col_Land_%d" % ti, Vector3(xs, y1 - 0.24, p1.z), Vector3(1.8, 0.48, 1.8), Vector3.ZERO)

	# Interior public tenement stairwells (West x=5.4 & East x=18.6, E0 -> E1 -> E2)
	for is_west in [true, false]:
		var tag := "W" if is_west else "E"
		var xi: float = 5.4 if is_west else 18.6
		_build_26deg_stair_flight(grp, "IntStair_%s_E0_E1" % tag, Vector3(xi, 0.0, 16.0), Vector3(xi, 4.0, 24.2), 1.3, m_cobble, m_sandstone, m_coping, m_iron)
		_build_26deg_stair_flight(grp, "IntStair_%s_E1_E2" % tag, Vector3(xi, 4.0, 24.2), Vector3(xi, 8.0, 16.0), 1.3, m_cobble, m_sandstone, m_coping, m_iron)

	# Public stairwell E2 -> E4 inside the S/E2 nave hall (x 6..18, z 17..27), kept clear of the E3 cornice walks
	# (x 7.05..8.15 / 15.85..16.95) and of the ramp slot (x 10.2..13.8): flight A climbs south on the west side
	# to a y=12 landing that spans the hall, flight B turns back north on the east side through the notch in the
	# E4 High Street deck (Floor_E4_HighStreet, x 13.6..15.6) and tops out at y=16 on the deck at z=18.3.
	var hall := Node3D.new()
	hall.name = "HallStairs_E2_E4"
	grp.add_child(hall)
	_build_26deg_stair_flight(hall, "HallStair_A_E2_E3", Vector3(9.2, 8.0, 18.2), Vector3(9.2, 12.0, 24.2), 1.4, m_cobble, m_sandstone, m_coping, m_iron)
	_add_box_mesh(hall, "HallLanding_E3", Vector3(11.9, 11.76, 25.6), Vector3(6.8, 0.48, 2.8), Vector3.ZERO, m_sandstone)
	_add_walkable_box(hall, "Col_HallLanding_E3", Vector3(11.9, 11.76, 25.6), Vector3(6.8, 0.48, 2.8), Vector3.ZERO)
	_build_26deg_stair_flight(hall, "HallStair_B_E3_E4", Vector3(14.6, 12.0, 25.9), Vector3(14.6, 16.0, 19.9), 1.4, m_cobble, m_sandstone, m_coping, m_iron)
	# Level top step inside the deck notch: the flight ends flush with it (y=16) before the capsule reaches the deck edge (z=18.3).
	_add_box_mesh(hall, "HallTopStep_E4", Vector3(14.6, 15.76, 19.05), Vector3(2.0, 0.48, 1.7), Vector3.ZERO, m_cobble)
	_add_walkable_box(hall, "Col_HallTopStep_E4", Vector3(14.6, 15.76, 19.05), Vector3(2.0, 0.48, 1.7), Vector3.ZERO)

func _build_26deg_stair_flight(
	parent: Node3D,
	fname: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	m_cobble: Material,
	m_sandstone: Material,
	m_coping: Material,
	m_iron: Material
) -> void:
	var fnode := Node3D.new()
	fnode.name = fname
	parent.add_child(fnode)

	var steps: int = 20
	var dz: float = (p1.z - p0.z) / float(steps)
	for i in range(steps):
		var zt: float = p0.z + (float(i) + 0.5) * dz
		var yt: float = lerpf(p0.y, p1.y, float(i + 1) / float(steps))
		_add_box_mesh(fnode, "Step_%02d" % i, Vector3(p0.x, yt - 0.05, zt), Vector3(width - 0.08, 0.10, absf(dz) + 0.04), Vector3.ZERO, m_cobble)
		_add_box_mesh(fnode, "Nose_%02d" % i, Vector3(p0.x, yt - 0.015, zt - signf(dz) * absf(dz) * 0.44), Vector3(width - 0.12, 0.03, 0.06), Vector3.ZERO, m_coping, false)

	_add_strut_between(fnode, "StoneStringer", p0 + Vector3(0.0, -0.20, 0.0), p1 + Vector3(0.0, -0.20, 0.0), 0.34, width, m_sandstone)
	_add_strut_between(fnode, "IronHandrail", p0 + Vector3(0.0, 1.00, 0.0), p1 + Vector3(0.0, 1.00, 0.0), 0.05, 0.06, m_iron)
	# Smooth 26.0 deg <= 28 deg walkable ramp Clip collider
	_add_walkable_ramp_between(fnode, "Col_StairClip", p0 + Vector3(0.0, -0.18, 0.0), p1 + Vector3(0.0, -0.18, 0.0), width, 0.34)


# ==============================================================================
# 4. VARIANT B & C STRUCTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_flood_floating_bridge(
	parent: Node3D,
	m_water: Material,
	m_cobble: Material,
	m_culvert: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_FloodPeakFloatingBridge"
	parent.add_child(grp)

	_add_box_mesh(grp, "AlleyFloodWater", Vector3(12.0, 0.80, 14.0), Vector3(8.0, 0.14, 26.0), Vector3.ZERO, m_water, false)
	_add_box_mesh(grp, "FloatingSlabBridge", Vector3(12.0, 1.25, 19.0), Vector3(7.6, 0.50, 2.4), Vector3.ZERO, m_cobble)
	_add_walkable_box(grp, "Col_FloatingSlabBridge", Vector3(12.0, 1.25, 19.0), Vector3(7.6, 0.50, 2.4), Vector3.ZERO)
	_add_box_mesh(grp, "BronzeCulvertChute", Vector3(8.3, 2.6, 19.0), Vector3(0.55, 0.55, 12.0), Vector3(0.28, 0.0, 0.0), m_culvert)
	_add_box_mesh(grp, "WaterwheelBrassValve", Vector3(8.4, 2.0, 19.0), Vector3(0.45, 0.45, 0.45), Vector3.ZERO, m_brass)


func _build_variant_c_cellar_shortcut(
	parent: Node3D,
	m_cobble: Material,
	m_sandstone: Material,
	m_coping: Material,
	m_iron: Material,
	m_moss: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_DryCellarShortcut"
	parent.add_child(grp)

	# Exposed dry E-2 (-8.0m) cellar shortcut floor + 26 deg stair up to E-1 (-4.0m)
	_add_box_mesh(grp, "CellarFloor_Em2", Vector3(12.0, -8.25, 14.0), Vector3(8.0, 0.50, 20.0), Vector3.ZERO, m_cobble)
	_add_walkable_box(grp, "Col_CellarFloor_Em2", Vector3(12.0, -8.25, 14.0), Vector3(8.0, 0.50, 20.0), Vector3.ZERO)
	_build_26deg_stair_flight(grp, "CellarStair_Em2_Em1", Vector3(10.0, -8.0, 6.0), Vector3(10.0, -4.0, 14.2), 1.4, m_cobble, m_sandstone, m_coping, m_iron)
	# Vertical moss-stained drain-pipe drop markers
	_add_box_mesh(grp, "MossDropAxisW", Vector3(8.08, 2.0, 10.0), Vector3(0.18, 12.0, 0.45), Vector3.ZERO, m_moss, false)
	_add_box_mesh(grp, "MossDropAxisE", Vector3(15.92, 2.0, 18.0), Vector3(0.18, 12.0, 0.45), Vector3.ZERO, m_moss, false)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
func _add_iron_rail(parent: Node3D, rname: String, p0: Vector3, p1: Vector3, m_iron: Material, m_brass: Material) -> void:
	var length: float = p0.distance_to(p1)
	if length < 0.2:
		return
	var h: float = 1.05
	var posts: int = maxi(2, int(ceil(length / 2.2)) + 1)
	for i in range(posts):
		var pt := p0.lerp(p1, float(i) / float(posts - 1))
		_add_box_mesh(parent, "%s_P%d" % [rname, i], pt + Vector3(0.0, h * 0.5, 0.0), Vector3(0.08, h, 0.08), Vector3.ZERO, m_iron)
	_add_strut_between(parent, rname + "_Top", p0 + Vector3(0.0, h, 0.0), p1 + Vector3(0.0, h, 0.0), 0.06, 0.07, m_brass)
	_add_strut_between(parent, rname + "_Mid", p0 + Vector3(0.0, h * 0.5, 0.0), p1 + Vector3(0.0, h * 0.5, 0.0), 0.04, 0.04, m_iron)


func _add_box_mesh(parent: Node3D, bname: String, pos: Vector3, sz: Vector3, rot: Vector3, mat: Material, cast_shadow: bool = true) -> MeshInstance3D:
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
