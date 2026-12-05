@tool
class_name F16SpiralTunnelShellComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F16 · 360° 螺旋穿山铁路隧道（S08-08，36×36×16m）螺旋马蹄形衬砌、上下双洞门与内圈岩芯遮挡体复合构件：
## 1) 12 段 30° 马蹄形阿尔卑斯方石+青砖复合衬砌（圆心 (18,0,18)，中线 R=12.0m，断面宽 6.0m、净高 6.4m，
##    从西侧下洞口 y=-4.0m 逆时针整圈盘升 8.0m 至西侧上洞口 y=+4.0m，上下圈间严格保留 1.60m 实心岩砖隔层）；
##    内壁每 30°（间距 ~6.3m）嵌设 1.2m深×1.8m宽×2.3m高避车壁龛（tunnel_refuge 组），配浅白石框与白碱水渍路标；
##    变体 B 关闭下洞防洪铁闸并蓄水边沟；变体 C 在第 7 号避车洞后方塌方落石堵断下洞。
## 2) 西侧 x=0 双层叠摞粗琢花岗岩护坡洞门（收口 F16_W_Em1 与正上方 +8m F16_W_E1）+ 东侧半山窗 F16_E_E0 + 南侧勘探支洞 F16_S_E0
## 3) 中央 D6(R=3.0m) 排烟竖井筒壁（y=-4..12m，衔接 F16_UP_E3）+ 内圈实心山体岩芯 OccluderInstance3D（彻底阻断对侧 180° 渲染）

const F16Mats := preload("res://levels/liminal_64/batch_02/f16/F16Materials.gd")

@export_enum("A_Canonical", "B_FloodGateClosedK3", "C_PhaseShiftCollapse") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			mesh_changed()

@export_group("Spiral Tunnel Geometry")
@export var center_xz: Vector2 = Vector2(18.0, 18.0):
	set(v):
		center_xz = v
		shape_changed()
@export_range(10.0, 14.0, 0.2) var centerline_radius: float = 12.0:
	set(v):
		centerline_radius = clampf(v, 10.0, 14.0)
		shape_changed()
@export var start_y: float = -4.0:
	set(v):
		start_y = v
		shape_changed()
@export var total_rise: float = 8.0:
	set(v):
		total_rise = maxf(6.0, v)
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [center_xz, centerline_radius, start_y, total_rise]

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

	var m_lining := F16Mats.wet_granite_lining()
	var m_ballast := F16Mats.crushed_ballast()
	var m_coping := F16Mats.pale_refuge_coping()
	var m_steel := F16Mats.soot_arch_steel()
	var m_brass := F16Mats.brass_phone_box()
	var m_km := F16Mats.porcelain_km_marker()
	var m_copper := F16Mats.copper_air_pipe()
	var m_sleeper := F16Mats.creosote_sleeper()
	var m_alkali := F16Mats.white_alkali_stain()
	var m_water := F16Mats.trench_water()

	var root := _make_group("F16SpiralTunnelShellRoot")
	_build_12_spiral_tunnel_segments(root, m_lining, m_ballast, m_coping, m_steel, m_brass, m_km, m_copper, m_sleeper, m_alkali, m_water)
	_build_west_double_portal_headwall(root, m_lining, m_coping, m_steel)
	_build_central_vent_shaft_and_core_occluders(root, m_lining, m_coping, m_steel)

# ── 1. 12 Modular 30° Horseshoe Spiral Tunnel Segments (CCW, y=-4..+4m) ───────

func _build_12_spiral_tunnel_segments(
	root: Node3D,
	m_lining: StandardMaterial3D,
	m_ballast: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_steel: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	m_km: StandardMaterial3D,
	m_copper: StandardMaterial3D,
	m_sleeper: StandardMaterial3D,
	m_alkali: StandardMaterial3D,
	m_water: StandardMaterial3D
) -> void:
	var tun := Node3D.new()
	tun.name = "SpiralTunnelLining_12Segs"
	root.add_child(tun)

	var segs := 12
	var r := centerline_radius  # 12.0m
	var d_ang := TAU / float(segs)  # 30°
	var dy := total_rise / float(segs)  # 0.667m per segment
	var chord_len := 2.0 * r * sin(d_ang * 0.5) + 0.35  # ~6.56m
	var slope_pitch := atan2(dy, 2.0 * r * sin(d_ang * 0.5))

	for i in segs:
		# Counter-clockwise from West (angle = PI -> cos=-1, sin=0 -> x=6, z=18)
		# Wait: x = cx + cos(a)*r, z = cz + sin(a)*r:
		# a = PI (180°): West (6, 18); a = PI/2 (90°): South (18, 30); a = 0: East (30, 18); a = -PI/2: North (18, 6)
		# Going CCW in top-down XZ (decreasing a from PI -> PI/2 -> 0 -> -PI/2 -> -PI):
		var a_mid := PI - (float(i) + 0.5) * d_ang
		var y_mid := start_y + (float(i) + 0.5) * dy

		var px := center_xz.x + cos(a_mid) * r
		var pz := center_xz.y + sin(a_mid) * r
		# Forward tangent along decreasing angle: (sin(a), 0, -cos(a))
		var fwd := Vector3(sin(a_mid), 0.0, -cos(a_mid)).normalized()
		var out_rad := Vector3(cos(a_mid), 0.0, sin(a_mid)).normalized()
		var seg_basis := Basis(out_rad, Vector3.UP, -fwd)
		# Pitch slightly upward along local -Z (forward)
		seg_basis = seg_basis * Basis(Vector3.RIGHT, slope_pitch)

		var sn := Node3D.new()
		sn.name = "TunnelSeg_%02d" % i
		sn.transform = Transform3D(seg_basis, Vector3(px, y_mid, pz))
		tun.add_child(sn)

		# 1) Ballast floor deck (6.0m wide x 1.0m thick, walkable StaticBody3D) + rails + sleepers + side walkways
		_add_solid_box(sn, "BallastDeck", Vector3(0.0, -0.50, 0.0), Vector3(6.8, 1.0, chord_len), m_ballast, true)
		_add_mesh_box(sn, "SideWalkIn", Vector3(-2.3, 0.08, 0.0), Vector3(1.2, 0.16, chord_len), Vector3.ZERO, m_coping)
		_add_mesh_box(sn, "SideWalkOut", Vector3(2.3, 0.08, 0.0), Vector3(1.2, 0.16, chord_len), Vector3.ZERO, m_coping)
		_add_mesh_box(sn, "RailIn", Vector3(-0.72, 0.14, 0.0), Vector3(0.10, 0.14, chord_len), Vector3.ZERO, m_steel)
		_add_mesh_box(sn, "RailOut", Vector3(0.72, 0.14, 0.0), Vector3(0.10, 0.14, chord_len), Vector3.ZERO, m_steel)
		for sz: float in [-2.0, 0.0, 2.0]:
			_add_mesh_box(sn, "Sleeper_%d" % int(sz + 4.0), Vector3(0.0, 0.04, sz), Vector3(2.2, 0.10, 0.24), Vector3.ZERO, m_sleeper)

		# 2) Outer 0.8m Alpine Granite Wall (x = +3.4m):
		# Open at i=3 (South exploration adit F16_S_E0) and i=6 (East cliff relief window F16_E_E0)
		if i == 3 or i == 6:
			_add_solid_box(sn, "OuterPortalL", Vector3(3.4, 2.2, -2.2), Vector3(0.8, 4.4, 2.0), m_lining, false)
			_add_solid_box(sn, "OuterPortalR", Vector3(3.4, 2.2, 2.2), Vector3(0.8, 4.4, 2.0), m_lining, false)
			_add_solid_box(sn, "OuterPortalHead", Vector3(3.4, 4.0, 0.0), Vector3(0.8, 0.8, 2.8), m_coping, false)
		else:
			_add_solid_box(sn, "OuterWall", Vector3(3.4, 2.2, 0.0), Vector3(0.8, 4.4, chord_len), m_lining, false)

		# 3) Inner 0.8m Wall (x = -3.4m) with 1.2m deep x 1.8m wide x 2.3m high Refuge Niche (tunnel_refuge!)
		var flank_len := (chord_len - 1.8) * 0.5
		var flank_z := (1.8 + flank_len) * 0.5
		_add_solid_box(sn, "InnerWallF", Vector3(-3.4, 2.2, -flank_z), Vector3(0.8, 4.4, flank_len), m_lining, false)
		_add_solid_box(sn, "InnerWallB", Vector3(-3.4, 2.2, flank_z), Vector3(0.8, 4.4, flank_len), m_lining, false)
		_add_solid_box(sn, "RefugeHeader", Vector3(-3.4, 3.35, 0.0), Vector3(0.8, 2.1, 1.8), m_lining, false)
		# Recessed 1.2m deep refuge back wall + pale stone frame + alkali seepage stain + km marker + brass phone
		var refuge_node := Node3D.new()
		refuge_node.name = "RefugeNiche_%02d" % i
		refuge_node.add_to_group(&"tunnel_refuge")
		sn.add_child(refuge_node)
		_add_solid_box(refuge_node, "RefugeBack", Vector3(-4.4, 1.15, 0.0), Vector3(0.5, 2.3, 2.0), m_lining, false)
		_add_mesh_box(refuge_node, "RefugeFrameTop", Vector3(-3.05, 2.36, 0.0), Vector3(0.24, 0.20, 2.04), Vector3.ZERO, m_coping)
		_add_mesh_box(refuge_node, "RefugeAlkaliStain", Vector3(-2.96, 1.40, 1.15), Vector3(0.06, 2.20, 0.45), Vector3.ZERO, m_alkali)
		_add_mesh_box(refuge_node, "KmPlaque", Vector3(-2.96, 2.65, 0.0), Vector3(0.06, 0.34, 0.62), Vector3.ZERO, m_km)
		if i % 3 == 0:
			_add_mesh_box(refuge_node, "BrassPhoneBox", Vector3(-4.08, 1.35, 0.0), Vector3(0.24, 0.48, 0.32), Vector3.ZERO, m_brass)

		# 4) Horseshoe Vaulted Arch Crown (y = 4.4..6.4m clear, 0.6m thick + 1.0m rock interlayer = 1.60m solid separation!)
		_add_mesh_box(sn, "ArchHaunchIn", Vector3(-2.1, 5.2, 0.0), Vector3(2.4, 0.65, chord_len), Vector3(0.0, 0.0, 0.62), m_lining)
		_add_mesh_box(sn, "ArchHaunchOut", Vector3(2.1, 5.2, 0.0), Vector3(2.4, 0.65, chord_len), Vector3(0.0, 0.0, -0.62), m_lining)
		_add_solid_box(sn, "ArchCrownInterlayer_160", Vector3(0.0, 6.70, 0.0), Vector3(4.2, 1.0, chord_len), m_lining, false)
		# Reinforcing steel arch rib + overhead copper pressure return pipe
		_add_mesh_box(sn, "SteelArchRib", Vector3(0.0, 6.12, 0.0), Vector3(4.6, 0.24, 0.28), Vector3.ZERO, m_steel)
		_add_mesh_cyl(sn, "CopperAirPipe", Vector3(-1.4, 5.75, 0.0), 0.11, chord_len, Vector3(PI * 0.5, 0.0, 0.0), m_copper, 8)

		# Variant B: Flooded side drainage trench water (cast_shadow = OFF)
		if variant_mode == 1:
			var tw := _add_mesh_box(sn, "TrenchFloodWater", Vector3(1.55, 0.06, 0.0), Vector3(0.65, 0.10, chord_len), Vector3.ZERO, m_water)
			tw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Variant C: Local rockfall collapse right behind Refuge #7 (i == 7) blocking lower tunnel!
		if variant_mode == 2 and i == 7:
			_add_solid_box(sn, "CollapseBoulderA_VarC", Vector3(0.4, 1.6, -1.6), Vector3(4.8, 3.2, 2.8), m_lining, false)
			_add_solid_box(sn, "CollapseBoulderB_VarC", Vector3(-0.8, 1.1, -2.4), Vector3(3.2, 2.2, 2.2), m_lining, false)

# ── 2. West (x=0) Double-Stacked Rough-Hewn Granite Portal Headwall ───────────

func _build_west_double_portal_headwall(
	root: Node3D,
	m_lining: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_steel: StandardMaterial3D
) -> void:
	var wp := Node3D.new()
	wp.name = "WestDoubleStackedPortalHeadwall"
	root.add_child(wp)

	# Massive rough-hewn Alpine granite retaining headwall along x = 0.8 (z: 8..28, y: -4..12m)
	# Frames BOTH lower portal F16_W_Em1 (z: 15..21, y: -4.0..+2.4m) AND upper portal F16_W_E1 (z: 15..21, y: +4.0..+10.4m)
	# with the exact 1.60m solid dressed-stone interlayer (y: +2.4..+4.0m)!
	var hx := 0.9
	var ht := 1.8
	_add_solid_box(wp, "HeadwallWingN", Vector3(hx, 4.0, 11.5), Vector3(ht, 16.0, 7.0), m_lining, false)
	_add_solid_box(wp, "HeadwallWingS", Vector3(hx, 4.0, 24.5), Vector3(ht, 16.0, 7.0), m_lining, false)
	# 1.60m solid interlayer separating lower & upper stacked portals (y: 2.4..4.0m)
	_add_solid_box(wp, "PortalInterlayer_160", Vector3(hx, 3.2, 18.0), Vector3(ht + 0.2, 1.60, 6.4), m_lining, false)
	_add_mesh_box(wp, "InterlayerCoping", Vector3(hx - 0.1, 3.95, 18.0), Vector3(ht + 0.45, 0.28, 7.0), Vector3.ZERO, m_coping)
	# Top crown parapet above upper portal (y: 10.4..12.2m)
	_add_solid_box(wp, "HeadwallCrown", Vector3(hx, 11.3, 18.0), Vector3(ht + 0.2, 1.8, 6.4), m_lining, false)
	_add_mesh_box(wp, "HeadwallTopCoping", Vector3(hx, 12.25, 18.0), Vector3(ht + 0.4, 0.30, 20.4), Vector3.ZERO, m_coping)

	# Portal arch voussoir surrounds for lower (-4..+2.4m) and upper (+4..+10.4m) tunnel mouths
	for py: float in [2.35, 10.35]:
		_add_mesh_box(wp, "PortalArchRing_%d" % int(py), Vector3(hx - 0.15, py, 18.0), Vector3(ht + 0.35, 0.42, 6.6), Vector3.ZERO, m_coping)

	# Variant B: Heavy steel floodgate K3 closed at West lower portal (y = -4..+2.2m)
	if variant_mode == 1:
		_add_solid_box(wp, "FloodGateClosedK3_VarB", Vector3(1.6, -0.9, 18.0), Vector3(0.45, 6.2, 6.0), m_steel, false)

# ── 3. Central D6(R=3.0m) Vent Shaft & Inner Mountain Rock-Core Occluders ─────

func _build_central_vent_shaft_and_core_occluders(
	root: Node3D,
	m_lining: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_steel: StandardMaterial3D
) -> void:
	var core := Node3D.new()
	core.name = "CentralVentShaftAndRockCore"
	core.position = Vector3(center_xz.x, 0.0, center_xz.y)
	root.add_child(core)

	# Central D6 (R=3.0m) smoke-exhaust vertical shaft lining (y = -4.0 .. +12.0m, connects to F16_UP_E3)
	var vent_r := 3.3
	var vent_ch := 2.0 * (vent_r + 0.3) * sin(PI / 12.0) + 0.08
	for i in 12:
		var ang := float(i) * TAU / 12.0
		var rot := Vector3(0.0, -ang, 0.0)
		_add_solid_box_rot(core, "VentShaftWall_%02d" % i, Vector3(cos(ang) * vent_r, 4.0, sin(ang) * vent_r), Vector3(0.6, 16.0, vent_ch), rot, m_lining)
		_add_mesh_box(core, "VentCollarTop_%02d" % i, Vector3(cos(ang) * vent_r, 12.15, sin(ang) * vent_r), Vector3(0.8, 0.32, vent_ch), rot, m_coping)
	# Steel exhaust damper grille near top of vent shaft (y = 11.4m)
	_add_mesh_box(core, "VentDamperBarA", Vector3(0.0, 11.4, 0.0), Vector3(5.8, 0.16, 0.24), Vector3.ZERO, m_steel)
	_add_mesh_box(core, "VentDamperBarB", Vector3(0.0, 11.4, 0.0), Vector3(0.24, 0.16, 5.8), Vector3.ZERO, m_steel)

	# 8 Massive Mountain Rock-Core OccluderInstance3D blocks between R=3.8m and R=8.2m
	# Completely blocks 180° cross-tunnel rendering for Forward+ performance!
	var r_occ := 6.0
	for i in 8:
		var ang := float(i) * TAU / 8.0
		var occ := OccluderInstance3D.new()
		occ.name = "MountainCoreOccluder_%d" % i
		var bo := BoxOccluder3D.new()
		bo.size = Vector3(3.8, 15.6, 4.6)
		occ.occluder = bo
		occ.position = Vector3(cos(ang) * r_occ, 4.0, sin(ang) * r_occ)
		occ.rotation = Vector3(0.0, -ang, 0.0)
		core.add_child(occ)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.set_meta(GENERATED_META, true)
	g.name = group_name
	add_child(g)
	return g

func _add_solid_box(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, mat_res: Material, walkable: bool) -> Node3D:
	var mi := _add_mesh_box(parent, node_name, pos, sz, Vector3.ZERO, mat_res)
	var sb := StaticBody3D.new()
	sb.name = node_name + "_Body"
	if walkable:
		sb.add_to_group(&"walkable")
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col.shape = bs
	sb.add_child(col)
	mi.add_child(sb)
	return mi

func _add_solid_box_rot(parent: Node3D, node_name: String, pos: Vector3, sz: Vector3, rot: Vector3, mat_res: Material) -> Node3D:
	var mi := _add_mesh_box(parent, node_name, pos, sz, rot, mat_res)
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

func _add_mesh_cyl(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, rot: Vector3, mat_res: Material, segs: int = 10) -> MeshInstance3D:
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
