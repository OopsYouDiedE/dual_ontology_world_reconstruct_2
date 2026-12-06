@tool
class_name F14ParapetWalksAndSafeCorridorComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F14 · 室外飞扶壁斜脊与滴水兽断桥（S04-02，36×24×16m）SA-05 复合建筑构件：
## 1) E2(+8m) 檐口步道与滴水兽断桥残段（宽 2.0m、中跨 2.5m 缺口、1.5m 锯齿坍塌女儿墙缺口 +
##    32mm 日晒泛白石沿倒角 + 衔接南侧 F14_S_E2）。
## 2) E3(+12m) 上层脊道、小尖塔环台与檐沟巡道（衔接东侧 F14_E_E3 AP_Gallery(6×4)，外侧陡屋面加防卡斜板）。
## 3) 贴北侧主墙内侧 3m 处常驻石阶暗廊（E0 <-> E1 <-> E2 <-> E3 连续 21.8 deg 折返坡道，平滑 Clip 碰撞，零软锁）。
## 所有可走 StaticBody3D 加入 "walkable" 组，全用 F14Materials 材质，零占位。

const F14Materials := preload("res://levels/liminal_64/batch_02/f14/F14Materials.gd")

@export_enum("A_Canonical", "B_FloodPeakBridgeG2", "C_CollapsedArchVoid") var variant_mode: int = 0:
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
		to_plan(Vector3(36.0, 0.0, 16.0)),
		to_plan(Vector3(0.0, 0.0, 16.0)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var root := Node3D.new()
	root.name = "F14ParapetWalksAndSafeCorridorRoot"
	root.set_meta(GENERATED_META, true)
	add_child(root)

	var m_slate := F14Materials.wet_slate_ridge()
	var m_stone := F14Materials.warm_gray_buttress_stone()
	var m_coping := F14Materials.sun_bleached_coping()
	var m_lead := F14Materials.oxidized_lead_iron()
	var m_brass := F14Materials.brass_pulley_clasp()
	var m_copper := F14Materials.copper_water_bucket()
	var m_gargoyle := F14Materials.bronze_gargoyle()
	var m_moss := F14Materials.mossy_rain_stone()
	var m_water := F14Materials.channel_flood_water()
	var m_lantern := F14Materials.windproof_lantern_glow()

	# ── 1. E2 (+8.0m) cornice parapet walk & gargoyle broken bridge (connects F14_S_E2) ──
	_build_e2_cornice_and_gargoyle_bridge(root, m_slate, m_stone, m_coping, m_gargoyle, m_moss, m_lantern)

	# ── 2. E3 (+12.0m) upper ridge walk, pinnacle ring terraces & gutter patrol walk (connects F14_E_E3) ──
	_build_e3_ridge_pinnacles_and_gutter(root, m_slate, m_stone, m_coping, m_lead)

	# ── 3. Permanent embedded North masonry stair dark corridor (E0 <-> E1 <-> E2 <-> E3, 21.8 deg) ──
	_build_north_embedded_safe_corridor(root, m_slate, m_stone, m_coping, m_lead)

	# ── 4. Variant B & C architectural additions ──
	if variant_mode == 1:
		_build_variant_b_flood_peak_g2(root, m_slate, m_coping, m_water, m_copper, m_brass)
	elif variant_mode == 2:
		_build_variant_c_collapsed_arch_void(root, m_stone, m_coping, m_moss)


# ==============================================================================
# 1. E2 (+8.0m) CORNICE PARAPET WALK & GARGOYLE BROKEN BRIDGE
# ==============================================================================
func _build_e2_cornice_and_gargoyle_bridge(
	parent: Node3D,
	m_slate: Material,
	m_stone: Material,
	m_coping: Material,
	m_gargoyle: Material,
	m_moss: Material,
	m_lantern: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E2_CorniceParapetAndGargoyleBridge"
	parent.add_child(grp)

	var y_e2: float = 8.0
	var slab_t: float = 0.60
	var z_mid: float = 10.0  # z: 9.0..11.0 (width = 2.0m)

	# Gap widens in Variant C (x: 15.0..21.0), exact 2.5m jump gap in Variant A/B (x: 16.75..19.25)
	var x_gap_l: float = 15.0 if variant_mode == 2 else 16.75
	var x_gap_r: float = 21.0 if variant_mode == 2 else 19.25

	# West & East cornice parapet walk segments
	_add_stone_walk_slab(grp, "E2_CorniceWest", 2.0, x_gap_l, 9.0, 11.0, y_e2, slab_t, m_slate, m_stone)
	_add_stone_walk_slab(grp, "E2_CorniceEast", x_gap_r, 34.0, 9.0, 11.0, y_e2, slab_t, m_slate, m_stone)

	# South port connector apron flush to F14_S_E2 (x: 9.0..15.0, z: 11.0..15.4)
	_add_stone_walk_slab(grp, "E2_SouthPortApron", 9.0, 15.0, 11.0, 15.4, y_e2, slab_t, m_slate, m_stone)

	# Grounded buttress piers every 4.0m supporting E2 cornice walk down to E0 (0.0m)
	for xp in [2.0, 6.0, 10.0, 14.0, 22.0, 26.0, 30.0, 34.0]:
		_add_box_mesh(grp, "ButtressPier_%d" % int(xp), Vector3(xp, 3.7, 10.6), Vector3(1.4, 7.4, 1.6), Vector3.ZERO, m_stone)
		_add_box_mesh(grp, "MossRainStreak_%d" % int(xp), Vector3(xp, 4.2, 11.42), Vector3(0.65, 6.0, 0.06), Vector3.ZERO, m_moss, false)

	# 32mm sun-bleached white stone coping along both broken-bridge jump lips + 1.5m jagged parapet breach
	_add_box_mesh(grp, "JumpLipWest32mm", Vector3(x_gap_l - 0.14, y_e2 + 0.02, z_mid), Vector3(0.28, 0.06, 2.04), Vector3.ZERO, m_coping, false)
	_add_box_mesh(grp, "JumpLipEast32mm", Vector3(x_gap_r + 0.14, y_e2 + 0.02, z_mid), Vector3(0.28, 0.06, 2.04), Vector3.ZERO, m_coping, false)

	# South stone parapet wall leaving jagged 1.5m collapsed breach flanking each jump lip
	_add_box_mesh(grp, "ParapetWallWest", Vector3(0.5 * (2.0 + x_gap_l - 1.5), y_e2 + 0.55, 10.85), Vector3(maxf(0.5, x_gap_l - 3.5), 1.10, 0.32), Vector3.ZERO, m_stone)
	_add_box_mesh(grp, "ParapetWallEast", Vector3(0.5 * (x_gap_r + 1.5 + 34.0), y_e2 + 0.55, 10.85), Vector3(maxf(0.5, 32.5 - x_gap_r), 1.10, 0.32), Vector3.ZERO, m_stone)
	# Jagged stepped collapse teeth on both parapet breach ends
	_add_box_mesh(grp, "JaggedToothW", Vector3(x_gap_l - 1.1, y_e2 + 0.30, 10.85), Vector3(0.75, 0.60, 0.32), Vector3(0.0, 0.0, -0.18), m_coping)
	_add_box_mesh(grp, "JaggedToothE", Vector3(x_gap_r + 1.1, y_e2 + 0.30, 10.85), Vector3(0.75, 0.60, 0.32), Vector3(0.0, 0.0, 0.18), m_coping)

	# Bronze gargoyle spouts & 2200K windproof gas lanterns flanking the broken bridge
	for gx in [x_gap_l - 0.5, x_gap_r + 0.5]:
		_add_box_mesh(grp, "BronzeGargoyle_%d" % int(gx * 10), Vector3(gx, y_e2 + 0.45, 11.55), Vector3(0.42, 0.38, 1.35), Vector3(0.10, 0.0, 0.0), m_gargoyle)
		_add_box_mesh(grp, "WindLantern_%d" % int(gx * 10), Vector3(gx, y_e2 + 1.45, 9.2), Vector3(0.26, 0.36, 0.26), Vector3.ZERO, m_lantern, false)


# ==============================================================================
# 2. E3 (+12.0m) UPPER RIDGE WALK, PINNACLE RING TERRACES & GUTTER PATROL WALK
# ==============================================================================
func _build_e3_ridge_pinnacles_and_gutter(
	parent: Node3D,
	m_slate: Material,
	m_stone: Material,
	m_coping: Material,
	m_lead: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "E3_UpperRidgePinnaclesAndGutterWalk"
	parent.add_child(grp)

	var y_e3: float = 12.0
	var slab_t: float = 0.55

	# North gutter patrol walk along nave cornice (z: 2.2..4.2, x: 2.0..34.0)
	_add_stone_walk_slab(grp, "E3_GutterPatrolWalk", 2.0, 34.0, 2.2, 4.2, y_e3, slab_t, m_slate, m_stone)
	# East port threshold apron flush to F14_E_E3 AP_Gallery(6x4) (x: 34.0..35.8, z: 5.0..11.0)
	_add_stone_walk_slab(grp, "E3_EastPortApron", 34.0, 35.8, 5.0, 11.0, y_e3, slab_t, m_slate, m_stone)
	_add_stone_walk_slab(grp, "E3_EastConnector", 32.2, 34.2, 4.0, 11.0, y_e3, slab_t, m_slate, m_stone)

	# Four pinnacle counterweight ring terraces at x = 6, 14, 22, 30 along z = 11.6 (2.6x2.6m)
	for xp in [6.0, 14.0, 22.0, 30.0]:
		_add_stone_walk_slab(grp, "PinnacleRing_%d" % int(xp), xp - 1.3, xp + 1.3, 10.3, 12.9, y_e3, 0.60, m_slate, m_stone)
		_add_box_mesh(grp, "PinnacleCore_%d" % int(xp), Vector3(xp, y_e3 + 2.4, 11.6), Vector3(1.1, 4.8, 1.1), Vector3.ZERO, m_stone)
		_add_box_mesh(grp, "PinnacleCoping_%d" % int(xp), Vector3(xp, y_e3 + 0.02, 10.38), Vector3(2.64, 0.06, 0.18), Vector3.ZERO, m_coping, false)
		# Flying buttress inclined stone ridge connecting pinnacle (z=10.3) back to North gutter walk (z=4.2)
		_add_stone_walk_slab(grp, "ButtressRidge_%d" % int(xp), xp - 0.8, xp + 0.8, 4.2, 10.3, y_e3, 0.60, m_slate, m_stone)
		_add_strut_between(grp, "ButtressArchRib_%d" % int(xp), Vector3(xp, y_e3 - 2.6, 10.4), Vector3(xp, y_e3 - 0.50, 4.2), 0.55, 0.80, m_stone)

	# Longitudinal ridge walkways linking pinnacle pairs (x: 6..14 & 22..30)
	_add_stone_walk_slab(grp, "E3_RidgeLinkW", 7.3, 12.7, 10.9, 12.3, y_e3, 0.50, m_slate, m_stone)
	_add_stone_walk_slab(grp, "E3_RidgeLinkE", 23.3, 28.7, 10.9, 12.3, y_e3, 0.50, m_slate, m_stone)

	# Oxidized-lead steep roof anti-snag slide deflectors along North eaves (z: 0.6..2.2)
	_add_box_mesh(grp, "RoofSlideDeflector", Vector3(18.0, y_e3 + 2.2, 1.3), Vector3(32.0, 0.24, 2.2), Vector3(0.68, 0.0, 0.0), m_lead)
	_add_static_box(grp, "Col_RoofSlideDeflector", Vector3(18.0, y_e3 + 2.2, 1.3), Vector3(32.0, 0.28, 2.2), Vector3(0.68, 0.0, 0.0))


# ==============================================================================
# 3. PERMANENT NORTH EMBEDDED MASONRY STAIR DARK CORRIDOR (E0 <-> E3, 21.8 DEG)
# ==============================================================================
func _build_north_embedded_safe_corridor(
	parent: Node3D,
	m_slate: Material,
	m_stone: Material,
	m_coping: Material,
	m_lead: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "NorthEmbeddedMasonrySafeCorridor_21p8deg"
	parent.add_child(grp)

	# Sheltered inside 3m North masonry wall zone (z = 1.6 & z = 2.8)
	# Every 4.0m vertical flight has run = 10.0m -> atan2(4.0, 10.0) = 21.80 deg <= 28 deg!
	_build_corridor_flight(grp, "SafeFlight_E0_E1", Vector3(3.0, 0.0, 1.8), Vector3(13.0, 4.0, 1.8), 1.6, m_slate, m_stone, m_coping, m_lead)
	_add_stone_walk_slab(grp, "SafeLand_E1", 13.0, 15.2, 0.8, 3.2, 4.0, 0.50, m_slate, m_stone)

	_build_corridor_flight(grp, "SafeFlight_E1_E2", Vector3(15.0, 4.0, 1.8), Vector3(25.0, 8.0, 1.8), 1.6, m_slate, m_stone, m_coping, m_lead)
	_add_stone_walk_slab(grp, "SafeLand_E2", 25.0, 27.4, 0.8, 3.4, 8.0, 0.50, m_slate, m_stone)

	# E2 -> E3 -> E4 run on the south side of the E2 walk (z 4.2..5.7) so the E2 parapet walk (z 2.7..4.0 beside the
	# E1 -> E2 stairwell) stays a free lane to the west gargoyle entry; E2 landing is extended south to meet it.
	_add_stone_walk_slab(grp, "SafeLand_E2_South", 25.0, 27.4, 3.4, 5.8, 8.0, 0.50, m_slate, m_stone)
	_build_corridor_flight(grp, "SafeFlight_E2_E3", Vector3(25.0, 8.0, 4.95), Vector3(15.0, 12.0, 4.95), 1.5, m_slate, m_stone, m_coping, m_lead)
	_add_stone_walk_slab(grp, "SafeLand_E3", 12.4, 15.2, 4.2, 5.9, 12.0, 0.50, m_slate, m_stone)
	# E3 -> E4: from the gutter-walk side (x 5.9..7.5) east-up to the clerestory parapet-door landing (x 17.5..21, y 16).
	_add_stone_walk_slab(grp, "SafeLand_E3_West", 5.9, 7.5, 4.2, 5.9, 12.0, 0.50, m_slate, m_stone)
	_build_corridor_flight(grp, "SafeFlight_E3_E4", Vector3(7.5, 12.0, 4.95), Vector3(17.5, 16.0, 4.95), 1.5, m_slate, m_stone, m_coping, m_lead)
	_add_stone_walk_slab(grp, "SafeLand_E4_ParapetDoor", 17.5, 21.0, 1.0, 5.9, 16.0, 0.50, m_slate, m_stone)
	_add_box_mesh(grp, "E4_LandingCorbel", Vector3(19.25, 14.7, 1.5), Vector3(3.3, 1.7, 1.0), Vector3.ZERO, m_stone)

	# West & East E2 transverse buttress bypass walkways connecting North safe corridor (z=3.2) to South E2 cornice (z=9.0)
	_add_stone_walk_slab(grp, "E2_SafeBypassW", 2.0, 4.0, 3.2, 9.0, 8.0, 0.55, m_slate, m_stone)
	_add_stone_walk_slab(grp, "E2_SafeBypassE", 32.0, 34.0, 3.2, 9.0, 8.0, 0.55, m_slate, m_stone)


func _build_corridor_flight(
	parent: Node3D,
	fname: String,
	p0: Vector3,
	p1: Vector3,
	width: float,
	m_slate: Material,
	m_stone: Material,
	m_coping: Material,
	m_lead: Material
) -> void:
	var fnode := Node3D.new()
	fnode.name = fname
	parent.add_child(fnode)

	var steps: int = 20
	var dx: float = (p1.x - p0.x) / float(steps)
	for i in range(steps):
		var xt: float = p0.x + (float(i) + 0.5) * dx
		var yt: float = lerpf(p0.y, p1.y, float(i + 1) / float(steps))
		_add_box_mesh(fnode, "Step_%02d" % i, Vector3(xt, yt - 0.05, p0.z), Vector3(absf(dx) + 0.04, 0.10, width - 0.08), Vector3.ZERO, m_slate)
		_add_box_mesh(fnode, "Nose_%02d" % i, Vector3(xt - signf(dx) * absf(dx) * 0.44, yt - 0.015, p0.z), Vector3(0.06, 0.03, width - 0.12), Vector3.ZERO, m_coping, false)

	_add_strut_between(fnode, "StoneSpandrel", p0 + Vector3(0.0, -0.22, 0.0), p1 + Vector3(0.0, -0.22, 0.0), 0.38, width, m_stone)
	_add_strut_between(fnode, "IronHandrail", p0 + Vector3(0.0, 1.00, width * 0.46), p1 + Vector3(0.0, 1.00, width * 0.46), 0.05, 0.06, m_lead)
	_add_walkable_ramp_between(fnode, "Col_SafeRampClip", p0 + Vector3(0.0, -0.20, 0.0), p1 + Vector3(0.0, -0.20, 0.0), width, 0.36)


# ==============================================================================
# 4. VARIANT B & C ARCHITECTURAL ADDITIONS
# ==============================================================================
func _build_variant_b_flood_peak_g2(
	parent: Node3D,
	m_slate: Material,
	m_coping: Material,
	m_water: Material,
	m_copper: Material,
	m_brass: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantB_FloodPeakBridgeG2"
	parent.add_child(grp)

	# Full-extended G2 counterweight stone bridge closing the 2.5m gap at E2 (+8.0m)
	_add_box_mesh(grp, "ExtendedBridgeG2", Vector3(18.0, 7.72, 10.0), Vector3(2.8, 0.56, 2.0), Vector3.ZERO, m_slate)
	_add_box_mesh(grp, "ExtendedBridgeEdge", Vector3(18.0, 8.02, 10.92), Vector3(2.84, 0.06, 0.18), Vector3.ZERO, m_coping, false)
	_add_walkable_box(grp, "Col_ExtendedBridgeG2", Vector3(18.0, 7.72, 10.0), Vector3(2.8, 0.56, 2.0), Vector3.ZERO)
	# Suspended copper water-bucket counterweight + brass pulley + floodwater spout
	_add_cyl_mesh(grp, "CopperCounterweightBucket", Vector3(18.0, 5.2, 12.2), 0.65, 1.4, m_copper)
	_add_cyl_mesh(grp, "BrassPulleySheave", Vector3(18.0, 8.8, 11.4), 0.38, 0.16, m_brass)
	_add_box_mesh(grp, "RidgeFloodWater", Vector3(18.0, 12.18, 3.2), Vector3(32.0, 0.14, 0.90), Vector3.ZERO, m_water, false)
	_add_box_mesh(grp, "GargoyleWaterJet", Vector3(16.25, 4.2, 12.4), Vector3(0.32, 7.8, 0.32), Vector3(0.12, 0.0, 0.0), m_water, false)


func _build_variant_c_collapsed_arch_void(
	parent: Node3D,
	m_stone: Material,
	m_coping: Material,
	m_moss: Material
) -> void:
	var grp := Node3D.new()
	grp.name = "VariantC_CollapsedArchVoid"
	parent.add_child(grp)

	# Fractured flying-buttress ribs & fallen stone masonry blocks at E0 below the widened breach
	_add_box_mesh(grp, "CollapsedStubW", Vector3(15.6, 7.6, 10.0), Vector3(1.4, 0.50, 1.8), Vector3(0.0, 0.0, -0.24), m_coping)
	_add_box_mesh(grp, "CollapsedStubE", Vector3(20.4, 7.6, 10.0), Vector3(1.4, 0.50, 1.8), Vector3(0.0, 0.0, 0.24), m_coping)
	_add_box_mesh(grp, "FallenArchDebrisA", Vector3(17.5, 0.55, 10.2), Vector3(2.4, 1.1, 2.2), Vector3(0.12, 0.35, 0.16), m_stone)
	_add_box_mesh(grp, "FallenArchDebrisB", Vector3(19.2, 0.45, 9.6), Vector3(1.8, 0.9, 1.8), Vector3(-0.10, -0.25, 0.14), m_moss)


# ==============================================================================
# GEOMETRY & COLLISION HELPERS
# ==============================================================================
func _add_stone_walk_slab(
	parent: Node3D,
	sname: String,
	x0: float,
	x1: float,
	z0: float,
	z1: float,
	y_top: float,
	thick: float,
	m_deck: Material,
	m_stone: Material
) -> void:
	var w: float = x1 - x0
	var d: float = z1 - z0
	if w < 0.1 or d < 0.1:
		return
	var cx: float = 0.5 * (x0 + x1)
	var cz: float = 0.5 * (z0 + z1)
	var deck_h: float = 0.16
	var sub_h: float = maxf(0.32, thick - deck_h)
	_add_box_mesh(parent, sname + "_Slate", Vector3(cx, y_top - deck_h * 0.5, cz), Vector3(w, deck_h, d), Vector3.ZERO, m_deck)
	_add_box_mesh(parent, sname + "_StoneSub", Vector3(cx, y_top - deck_h - sub_h * 0.5, cz), Vector3(w - 0.06, sub_h, d - 0.06), Vector3.ZERO, m_stone)
	_add_walkable_box(parent, "Col_" + sname, Vector3(cx, y_top - thick * 0.5, cz), Vector3(w, thick, d), Vector3.ZERO)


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


func _add_cyl_mesh(parent: Node3D, cname: String, pos: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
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


func _add_static_box(parent: Node3D, cname: String, pos: Vector3, sz: Vector3, rot: Vector3) -> StaticBody3D:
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


func _add_walkable_box(parent: Node3D, cname: String, pos: Vector3, sz: Vector3, rot: Vector3) -> StaticBody3D:
	var sb := _add_static_box(parent, cname, pos, sz, rot)
	sb.add_to_group(&"walkable")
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
