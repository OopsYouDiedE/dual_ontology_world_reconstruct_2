@tool
class_name F14ButtressPiersAndArchesComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F14 · 室外飞扶壁斜脊与滴水兽断桥（S04-02，36×24×16m）教堂外墙、双层飞扶壁与配重尖塔墩复合构件：
## 1) 北侧 1.0m 厚教堂主体外墙（z∈[0..1.0]，精确在 x=18, y=8 留 F14_N_E2 AP_Door(2.4×3.2) 门洞，配 OccluderInstance3D）
## 2) 南侧每 4m 一座 2.4×2.4m / 3×3m 实心方石配重尖塔墩（z∈[13..16]，配 OccluderInstance3D）+ 墩间拱廊 + 骑墙式尖顶小塔
## 3) 两跨 5m 双层石砌尖拱飞扶壁（拱厚 0.8m，倾角 24.4° <= 26° <= 28°，顶面铺 0.6m 开放水槽 + 1.20m 平顺碰撞坡道
##    + 0.25m 隐形防侧滑微抬缘，所有可走面入 walkable 组；变体 B 开放水槽与滴水兽满水喷涌；变体 C 第 4–5 跨坍塌断缺）
## 4) 纯室外 SDFGI（零 VoxelGI，悬空斜脊禁遮挡器）

const F14Mats := preload("res://levels/liminal_64/batch_02/f14/F14Materials.gd")

@export_enum("A_Canonical", "B_FloodPeakBridgeG2", "C_CollapsedArchVoid") var variant_mode: int = 0:
	set(v):
		variant_mode = clampi(v, 0, 2)
		if Engine.is_editor_hint():
			mesh_changed()

@export_group("Flying Buttress Envelope")
@export var wall_length: float = 36.0:
	set(v):
		wall_length = maxf(24.0, v)
		shape_changed()
@export var span_depth: float = 16.0:
	set(v):
		span_depth = maxf(12.0, v)
		shape_changed()
@export var base_y: float = -4.0:
	set(v):
		base_y = v
		shape_changed()

@export_group("")
@export_tool_button("Rebuild", "Reload") var rebuild_action := rebuild

func plan_kind() -> String:
	return "assembly"

func shape_key() -> Array:
	return [wall_length, span_depth, base_y]

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(wall_length, 0.0, 0.0)),
		to_plan(Vector3(wall_length, 0.0, span_depth)),
		to_plan(Vector3(0.0, 0.0, span_depth)),
	])

func rebuild() -> void:
	for child in get_children():
		if is_generated(child):
			remove_child(child)
			child.queue_free()

	var m_stone := F14Mats.warm_gray_buttress_stone()
	var m_slate := F14Mats.wet_slate_ridge()
	var m_coping := F14Mats.sun_bleached_coping()
	var m_moss := F14Mats.mossy_rain_stone()
	var m_lead := F14Mats.oxidized_lead_iron()
	var m_garg := F14Mats.bronze_gargoyle()
	var m_water := F14Mats.channel_flood_water()
	var m_brass := F14Mats.brass_pulley_clasp()

	var root := _make_group("F14ButtressPiersAndArchesRoot")
	_build_north_cathedral_wall(root, m_stone, m_coping, m_lead, m_moss)
	_build_south_pinnacle_piers(root, m_stone, m_coping, m_moss, m_garg, m_water)
	_build_double_tier_flying_buttresses(root, m_stone, m_slate, m_coping, m_water, m_brass)

# ── 1. North 1.0m Thick Cathedral Exterior Wall (z in [0..1.0]) + E1 Lead Roof

func _build_north_cathedral_wall(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_lead: StandardMaterial3D,
	m_moss: StandardMaterial3D
) -> void:
	var ng := Node3D.new()
	ng.name = "NorthCathedralExteriorWall"
	root.add_child(ng)

	var l := wall_length  # 36.0m
	var wt := 1.0

	# Lower solid cathedral wall (y = -4.0 .. +8.0m)
	_add_solid_box(ng, "NorthWall_Low", Vector3(l * 0.5, 2.0, wt * 0.5), Vector3(l, 12.0, wt), m_stone, false)
	# E2 band (y = 8.0 .. 12.0m) with exact F14_N_E2 AP_Door(2.4x3.2) at x in [16.8..19.2], y in [8.0..11.2]
	_add_solid_box(ng, "NorthWall_E2_W", Vector3(8.4, 10.0, wt * 0.5), Vector3(16.8, 4.0, wt), m_stone, false)
	_add_solid_box(ng, "NorthWall_E2_E", Vector3(27.6, 10.0, wt * 0.5), Vector3(16.8, 4.0, wt), m_stone, false)
	_add_solid_box(ng, "NorthWall_E2_Head", Vector3(18.0, 11.6, wt * 0.5), Vector3(2.4, 0.8, wt), m_stone, false)
	_add_mesh_box(ng, "PortalArchTrim_N_E2", Vector3(18.0, 11.28, wt * 0.5), Vector3(2.8, 0.28, wt + 0.20), Vector3.ZERO, m_coping)
	# Upper clerestory blind masonry parapet (y = 12.0 .. 20.0m)
	_add_solid_box(ng, "NorthWall_Upper", Vector3(l * 0.5, 16.0, wt * 0.5), Vector3(l, 8.0, wt), m_stone, false)
	_add_mesh_box(ng, "NorthEavesCoping", Vector3(l * 0.5, 19.9, wt + 0.12), Vector3(l, 0.36, 0.45), Vector3.ZERO, m_coping)

	# OccluderInstance3D anchored strictly inside North cathedral exterior wall (split around x=18 door)
	_add_occluder(ng, "NorthWallOcc_Low", Vector3(l * 0.5, 2.0, wt * 0.5), Vector3(l - 0.6, 11.6, 0.85))
	_add_occluder(ng, "NorthWallOcc_E2_W", Vector3(8.4, 10.0, wt * 0.5), Vector3(16.2, 3.8, 0.85))
	_add_occluder(ng, "NorthWallOcc_E2_E", Vector3(27.6, 10.0, wt * 0.5), Vector3(16.2, 3.8, 0.85))
	_add_occluder(ng, "NorthWallOcc_Upper", Vector3(l * 0.5, 16.0, wt * 0.5), Vector3(l - 0.6, 7.6, 0.85))

	# E1 (+4.0m) side-aisle lead-sheeted flat catch roof along North wall (z: 1.0..5.2, walkable!)
	# Cut around the E0->E1 safe-corridor stairwell (x 7..13, z 1..2.7) so the flight keeps >= 1.5 m headroom.
	_add_solid_box(ng, "AisleLeadRoofCatch_E1_W", Vector3(3.5, 3.70, 3.1), Vector3(7.0, 0.60, 4.2), m_lead, true)
	_add_solid_box(ng, "AisleLeadRoofCatch_E1_StairSide", Vector3(10.0, 3.70, 3.95), Vector3(6.0, 0.60, 2.5), m_lead, true)
	_add_solid_box(ng, "AisleLeadRoofCatch_E1_E", Vector3(24.5, 3.70, 3.1), Vector3(23.0, 0.60, 4.2), m_lead, true)
	_add_mesh_box(ng, "AisleMossBand", Vector3(l * 0.5, 4.03, 5.05), Vector3(l, 0.08, 0.30), Vector3.ZERO, m_moss)

# ── 2. South Every-4m Solid Ashlar Counterweight Pinnacle Piers (z in [13..16])

func _build_south_pinnacle_piers(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_moss: StandardMaterial3D,
	m_garg: StandardMaterial3D,
	m_water: StandardMaterial3D
) -> void:
	var pg := Node3D.new()
	pg.name = "SouthCounterweightPinnaclePiers"
	root.add_child(pg)

	var bay_xs: Array[float] = [2.0, 6.0, 10.0, 14.0, 18.0, 22.0, 26.0, 30.0, 34.0]
	for idx in bay_xs.size():
		var px: float = bay_xs[idx]
		var is_major := (idx == 0 or idx == 4 or idx == 8)
		var pw := 3.0 if is_major else 2.4
		var pd := 3.0 if is_major else 2.6
		var pz := 14.5

		# Solid counterweight masonry pier from y=-4.0 to y=+16.0m (height 20.0m)
		_add_solid_box(pg, "SouthPier_%02d" % idx, Vector3(px, 6.0, pz), Vector3(pw, 20.0, pd), m_stone, true)
		_add_mesh_box(pg, "PierMossPlinth_%02d" % idx, Vector3(px, -3.4, pz), Vector3(pw + 0.35, 1.2, pd + 0.35), Vector3.ZERO, m_moss)
		for cy: float in [0.0, 4.0, 8.0, 12.0, 16.0]:
			_add_mesh_box(pg, "PierCornice_%02d_%d" % [idx, int(cy)], Vector3(px, cy, pz), Vector3(pw + 0.30, 0.28, pd + 0.30), Vector3.ZERO, m_coping)

		# OccluderInstance3D anchored inside each solid South counterweight pier
		_add_occluder(pg, "SouthPierOcc_%02d" % idx, Vector3(px, 6.0, pz), Vector3(pw - 0.25, 19.4, pd - 0.25))

		# Gothic pointed Pinnacle turret riding atop each pier (y = 16.0 .. 22.2m)
		_add_mesh_box(pg, "PinnacleBase_%02d" % idx, Vector3(px, 17.2, pz), Vector3(1.65, 2.4, 1.65), Vector3.ZERO, m_stone)
		_add_mesh_cone(pg, "PinnacleSpire_%02d" % idx, Vector3(px, 20.3, pz), 0.92, 3.8, m_coping, 8)

		# Bronze Gargoyle waterspout projecting southward at y=11.6m
		_add_mesh_box(pg, "BronzeGargoyle_%02d" % idx, Vector3(px, 11.6, pz + pd * 0.5 + 0.65), Vector3(0.42, 0.44, 1.40), Vector3(-0.18, 0.0, 0.0), m_garg)
		# Variant B: Flood-peak water jet pouring from gargoyle mouth (cast_shadow = OFF)
		if variant_mode == 1:
			var jet := _add_mesh_cyl(pg, "GargoyleJet_%02d" % idx, Vector3(px, 5.6, pz + pd * 0.5 + 1.35), 0.14, 11.8, Vector3(0.08, 0.0, 0.0), m_water, 8)
			jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Inter-pier ground arcade arch lintel between adjacent South piers (y = 3.4..4.4m)
		if idx < bay_xs.size() - 1:
			var mid_x := (px + bay_xs[idx + 1]) * 0.5
			_add_solid_box(pg, "ArcadeArchSpan_%02d" % idx, Vector3(mid_x, 3.85, pz), Vector3(2.0, 1.10, 1.6), m_stone, false)

		# Intermediate buttress pier at z = 7.2 dividing the 12m chasm into two ~5.2m arches
		_add_solid_box(pg, "MidButtressPier_%02d" % idx, Vector3(px, 5.0, 7.2), Vector3(1.6, 18.0, 1.6), m_stone, true)
		_add_mesh_box(pg, "MidPierCap_%02d" % idx, Vector3(px, 14.1, 7.2), Vector3(1.9, 0.34, 1.9), Vector3.ZERO, m_coping)

# ── 3. Two-Span 5m Double-Tier Stone Pointed Flying Buttresses (24.4° <= 28°) ─

func _build_double_tier_flying_buttresses(
	root: Node3D,
	m_stone: StandardMaterial3D,
	m_slate: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_water: StandardMaterial3D,
	m_brass: StandardMaterial3D
) -> void:
	var fb := Node3D.new()
	fb.name = "DoubleTierFlyingButtresses"
	root.add_child(fb)

	var bay_xs: Array[float] = [2.0, 6.0, 10.0, 14.0, 18.0, 22.0, 26.0, 30.0, 34.0]
	# Two 5.2m spans: Outer (z=13.2 -> 8.0) and Inner (z=6.4 -> 1.0)
	# Vertical rise per 5.2m span = 2.35m -> atan2(2.35, 5.2) = 24.32° <= 26° <= 28°!
	for idx in bay_xs.size():
		var px: float = bay_xs[idx]
		var is_collapsed_bay := (variant_mode == 2) and (idx == 3 or idx == 4)  # x=14 & x=18 bays

		# Lower Tier (E1 -> E2): Outer span y=6.2->8.55, Inner span y=8.55->10.90
		_build_single_buttress_span(fb, "FB_LowOut_%02d" % idx, Vector3(px, 6.20, 13.2), Vector3(px, 8.55, 8.0), is_collapsed_bay, m_stone, m_slate, m_coping, m_water, m_brass)
		_build_single_buttress_span(fb, "FB_LowIn_%02d" % idx, Vector3(px, 8.55, 6.4), Vector3(px, 10.90, 1.0), false, m_stone, m_slate, m_coping, m_water, m_brass, false)

		# Upper Tier (E2 -> E3): Outer span y=10.6->12.95, Inner span y=12.95->15.30
		_build_single_buttress_span(fb, "FB_HiOut_%02d" % idx, Vector3(px, 10.60, 13.2), Vector3(px, 12.95, 8.0), is_collapsed_bay, m_stone, m_slate, m_coping, m_water, m_brass)
		_build_single_buttress_span(fb, "FB_HiIn_%02d" % idx, Vector3(px, 12.95, 6.4), Vector3(px, 15.30, 1.0), false, m_stone, m_slate, m_coping, m_water, m_brass, false)

func _build_single_buttress_span(
	parent: Node3D,
	sname: String,
	p_south: Vector3,
	p_north: Vector3,
	collapsed: bool,
	m_stone: StandardMaterial3D,
	m_slate: StandardMaterial3D,
	m_coping: StandardMaterial3D,
	m_water: StandardMaterial3D,
	m_brass: StandardMaterial3D,
	walkable_ramp: bool = true
) -> void:
	if collapsed:
		# Variant C: jagged broken buttress stubs leaving central void
		var stub_s := p_south.lerp(p_north, 0.24)
		var stub_n := p_north.lerp(p_south, 0.22)
		_add_arch_prism(parent, sname + "_StubS", p_south, stub_s, 0.85, 0.80, m_coping, false)
		_add_arch_prism(parent, sname + "_StubN", stub_n, p_north, 0.85, 0.80, m_coping, false)
		return

	var delta := p_north - p_south
	var span_len := delta.length()
	var mid := (p_south + p_north) * 0.5
	var dir := delta / maxf(0.001, span_len)
	var xf := Transform3D(Basis.looking_at(dir, Vector3.UP), mid)
	var up := xf.basis.y.normalized()
	var right := xf.basis.x.normalized()

	# 1) 0.8m thick stone flying buttress arch body
	_add_xform_box(parent, sname + "_ArchBody", Transform3D(xf.basis, mid - up * 0.40), Vector3(0.84, 0.80, span_len + 0.16), m_stone)
	# 2) Top 0.6m open rainwater channel trough + sun-bleached coping curbs
	_add_xform_box(parent, sname + "_ChannelBed", Transform3D(xf.basis, mid + up * 0.04), Vector3(0.64, 0.12, span_len + 0.08), m_slate)
	_add_xform_box(parent, sname + "_CurbW", Transform3D(xf.basis, mid - right * 0.36 + up * 0.16), Vector3(0.14, 0.24, span_len + 0.08), m_coping)
	_add_xform_box(parent, sname + "_CurbE", Transform3D(xf.basis, mid + right * 0.36 + up * 0.16), Vector3(0.14, 0.24, span_len + 0.08), m_coping)
	# Brass drainage sluice clasp near mid-span
	_add_xform_box(parent, sname + "_BrassClasp", Transform3D(xf.basis, mid + up * 0.18), Vector3(0.92, 0.12, 0.22), m_brass)

	# Variant B: Flood-peak flowing water inside open rainwater channel (cast_shadow = OFF)
	if variant_mode == 1:
		var wmi := _add_xform_box(parent, sname + "_FloodWater", Transform3D(xf.basis, mid + up * 0.15), Vector3(0.56, 0.12, span_len + 0.06), m_water)
		wmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Inner spans (z 6.4 -> 1.0) hang right above the North safe-corridor stairs / E2-E3 landings and end in the wall:
	# they are visual arches only (no walkable ramp), otherwise their 0.6m collision slab sits across the corridor
	# at stair head height (e.g. FB_LowIn at x=18/22 over the E2-E3 flight).
	if not walkable_ramp:
		return

	# 3) 1.20m wide smooth walkable collision ramp (strictly in "walkable" group!)
	#    + twin 0.25m invisible anti-slip raised collision edges preventing side roll-off
	var sb := StaticBody3D.new()
	sb.name = sname + "_WalkableRampCol"
	sb.add_to_group(&"walkable")
	sb.transform = xf
	var col_main := CollisionShape3D.new()
	var bs_main := BoxShape3D.new()
	bs_main.size = Vector3(1.20, 0.60, span_len + 0.20)
	col_main.shape = bs_main
	col_main.position = Vector3(0.0, -0.22, 0.0)
	sb.add_child(col_main)
	for side_x: float in [-0.62, 0.62]:
		var lip := CollisionShape3D.new()
		var bs_lip := BoxShape3D.new()
		bs_lip.size = Vector3(0.10, 0.25, span_len + 0.16)
		lip.shape = bs_lip
		lip.position = Vector3(side_x, 0.20, 0.0)
		sb.add_child(lip)
	parent.add_child(sb)

# ── Helpers ───────────────────────────────────────────────────────────────────

func _add_arch_prism(parent: Node3D, node_name: String, p0: Vector3, p1: Vector3, w: float, h: float, mat_res: Material, walkable: bool) -> void:
	var delta := p1 - p0
	var length := maxf(0.1, delta.length())
	var xf := Transform3D(Basis.looking_at(delta / length, Vector3.UP), (p0 + p1) * 0.5)
	_add_xform_box(parent, node_name, xf, Vector3(w, h, length), mat_res)
	var sb := StaticBody3D.new()
	sb.name = node_name + "_Body"
	if walkable:
		sb.add_to_group(&"walkable")
	sb.transform = xf
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(w, h, length)
	col.shape = bs
	sb.add_child(col)
	parent.add_child(sb)

func _add_occluder(parent: Node3D, occ_name: String, pos: Vector3, sz: Vector3) -> void:
	var occ := OccluderInstance3D.new()
	occ.name = occ_name
	var bo := BoxOccluder3D.new()
	bo.size = sz
	occ.occluder = bo
	occ.position = pos
	parent.add_child(occ)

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

func _add_xform_box(parent: Node3D, node_name: String, xf: Transform3D, sz: Vector3, mat_res: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.transform = xf
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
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

func _add_mesh_cone(parent: Node3D, node_name: String, pos: Vector3, bottom_r: float, height: float, mat_res: Material, segs: int = 8) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var c := CylinderMesh.new()
	c.top_radius = 0.06
	c.bottom_radius = bottom_r
	c.height = height
	c.radial_segments = segs
	mi.mesh = c
	mi.position = pos
	mi.material_override = mat_res
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	parent.add_child(mi)
	return mi
