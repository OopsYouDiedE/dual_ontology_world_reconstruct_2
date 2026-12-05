@tool
class_name F17AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F17 · 同心阶梯露天采石场（S10-03，44x44x20m）第 08/10 声学与 5 端口复合构件：
## 1) 精确挂载 5 个 LiminalPort3D（F17_N_E2, F17_E_E1, F17_S_E0, F17_W_Em1, F17_UP_E3）
##    + 阶梯毛石挡土翼墙、岩面叠层护坡片与坑底铸铁排水篦子门槛实体几何（零无材质网格）。
## 2) 声学混响 Area3D（reverb_zone 组）：ReverbZone_QuarryAmphitheater (REV_2, RT60=2.6s)。
## 3) 3D 声源锚点（抽水机低鸣 36dBA、桅杆棘轮 82dBA、坑底预警铜哨等）。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_03/f17/F17Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_FLOODED_PIT_BASKET_Q2 = 1,
	C_AXIOM_ROCKSLIDE_CHUTE = 2,
}

@export_enum("A_Canonical", "B_FloodedPitBasketQ2", "C_AxiomRockslideChute") var variant_mode: int = 0:
	set(v):
		if variant_mode == v:
			return
		variant_mode = v
		shape_changed()
		if Engine.is_editor_hint() and is_inside_tree():
			rebuild()

@export var build_collision: bool = true:
	set(v):
		if build_collision == v:
			return
		build_collision = v
		shape_changed()
		if Engine.is_editor_hint() and is_inside_tree():
			rebuild()

var _port_nodes: Dictionary = {}
var _basket_tier: int = 0
var _water_tier: int = 0
var _rockslide_active: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(44.0, 0.0, 0.0)),
		to_plan(Vector3(44.0, 0.0, 44.0)),
		to_plan(Vector3(0.0, 0.0, 44.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_FLOODED_PIT_BASKET_Q2:
			_basket_tier = 2
			_water_tier = 3
			_rockslide_active = false
		VariantMode.C_AXIOM_ROCKSLIDE_CHUTE:
			_basket_tier = 1
			_water_tier = 0
			_rockslide_active = true
		_:
			_basket_tier = 0
			_water_tier = 0
			_rockslide_active = false
	_build_ports_and_slate_wings()
	_build_quarry_flume_and_whistle()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据运石吊篮档位（Q0-Q3）、坑底水位（W0-W3）与滑坡槽状态动态刷新 5 端口导通向量
func sync_ports_for_state(basket_tier: int, water_tier: int, rockslide_active: bool = false) -> Array[Dictionary]:
	_ensure_port_cache()
	var q := clampi(basket_tier, 0, 3)
	var w := clampi(water_tier, 0, 3)
	_basket_tier = q
	_water_tier = w
	_rockslide_active = rockslide_active

	var changed: Array[Dictionary] = []
	for pid in ["F17_N_E2", "F17_E_E1", "F17_S_E0", "F17_W_Em1", "F17_UP_E3"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, q, w, rockslide_active)
		p.dynamic_note = _state_dynamic_note(pid, q, w, rockslide_active)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"basket_tier": q,
				"water_tier": w,
				"rockslide_active": rockslide_active,
			})

	var seal := get_node_or_null("PortTransitions/Transition_F17_W_Em1/QuarryFloodSeal")
	if seal is Node3D:
		(seal as Node3D).visible = (w >= 3)

	return changed

func _ensure_port_cache() -> void:
	if not _port_nodes.is_empty():
		return
	var ports_group := get_node_or_null("Ports")
	if ports_group == null:
		return
	for child in ports_group.get_children():
		if child.get_script() == PortScript or "port_id" in child:
			_port_nodes[String(child.port_id)] = child

func _conductance_equal(a: PackedFloat32Array, b: PackedFloat32Array) -> bool:
	if a.size() != b.size():
		return false
	for i in range(a.size()):
		if absf(a[i] - b[i]) > 0.0005:
			return false
	return true

func _compute_conductance(port_id: String, basket_tier: int, water_tier: int, rockslide_active: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F17 第 3 节规范值 + 变体动态偏移
	match port_id:
		"F17_N_E2":
			if water_tier >= 3:
				return PackedFloat32Array([0.98, 1.00, 1.00, 0.92, 0.50])
			return PackedFloat32Array([0.95, 1.00, 1.00, 0.90, 0.65])
		"F17_E_E1":
			if basket_tier >= 2:
				return PackedFloat32Array([1.00, 1.00, 0.95, 0.90, 0.30])
			if rockslide_active:
				return PackedFloat32Array([0.65, 1.00, 0.90, 0.95, 0.60])
			return PackedFloat32Array([0.95, 1.00, 0.95, 0.90, 0.45])
		"F17_S_E0":
			if rockslide_active:
				return PackedFloat32Array([0.80, 0.95, 0.85, 0.95, 0.35])
			return PackedFloat32Array([1.00, 0.95, 0.90, 0.90, 0.25])
		"F17_W_Em1":
			if water_tier >= 3:
				return PackedFloat32Array([0.20, 0.35, 0.25, 0.92, 0.05])
			return PackedFloat32Array([0.90, 0.85, 0.65, 0.85, 0.05])
		"F17_UP_E3":
			return PackedFloat32Array([0.00, 1.00, 1.00, 0.95, 1.00])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, basket_tier: int, water_tier: int, rockslide_active: bool) -> String:
	var tag := "Q%d/W%d%s" % [basket_tier, water_tier, "/ROCKSLIDE" if rockslide_active else ""]
	match port_id:
		"F17_N_E2":
			return "%s | AP_Chasm(24x12) 坑口溢流明渠与阶梯毛石挡土翼墙（直通 F18）" % tag
		"F17_E_E1":
			return "%s | AP_Nave(12x8) E1 运石台阶主道与岩面叠层护坡片" % tag
		"F17_S_E0":
			return "%s | AP_Nave(12x8) E0 矿车运石坡道主口" % tag
		"F17_W_Em1":
			return "%s | AP_Gallery(6x4) 坑底排水暗道与铸铁排水篦子门槛（W3 淹封）" % tag
		"F17_UP_E3":
			return "%s | AP_Shaft(24x24) 露天同心阶梯采石场聚声坑口" % tag
	return tag

func _clear_generated_children() -> void:
	for child in get_children():
		if child.has_meta(GENERATED_META) or child.owner == null:
			remove_child(child)
			child.queue_free()

func _make_group(group_name: String) -> Node3D:
	var g := Node3D.new()
	g.name = group_name
	g.set_meta(GENERATED_META, true)
	add_child(g)
	return g

func _add_box(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	size: Vector3,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	with_col: bool = false,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)

	if with_col and build_collision:
		var sb := StaticBody3D.new()
		sb.name = node_name + "_Col"
		sb.set_meta(GENERATED_META, true)
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		sb.add_child(cs)
		mi.add_child(sb)
	return mi

func _add_cyl(
	parent: Node3D,
	node_name: String,
	pos: Vector3,
	radius: float,
	height: float,
	mat: Material,
	rot_deg: Vector3 = Vector3.ZERO,
	radial_segments: int = 14,
	cast_shadow: bool = true
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = radial_segments
	mi.mesh = cm
	mi.material_override = mat
	mi.set_meta(GENERATED_META, true)
	parent.add_child(mi)
	return mi

func _add_liminal_port(
	parent: Node3D,
	port_id: String,
	face: String,
	elev: String,
	pos: Vector3,
	family: String,
	ap_size: Vector2,
	buses: PackedStringArray
) -> Node3D:
	var p: Node3D = PortScript.new()
	p.name = port_id
	p.port_id = port_id
	p.face = face
	p.elevation_tag = elev
	p.position = pos
	p.aperture_family = family
	p.aperture_size = ap_size
	p.conductance = _compute_conductance(port_id, _basket_tier, _water_tier, _rockslide_active)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _basket_tier, _water_tier, _rockslide_active)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_slate_wings() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1. F17_N_E2: N / E2(+8m) / AP_Chasm(24x12)
	_add_liminal_port(ports_group, "F17_N_E2", "N", "E2", Vector3(22.0, 8.0, 0.0), "AP_Chasm", Vector2(24.0, 12.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_quarry_wing_portal(trans_group, "Transition_F17_N_E2", Vector3(22.0, 8.0, 0.6), 0.0, 20.0, 6.0, 1.35, false)

	# 2. F17_E_E1: E / E1(+4m) / AP_Nave(12x8)
	_add_liminal_port(ports_group, "F17_E_E1", "E", "E1", Vector3(44.0, 4.0, 22.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_quarry_wing_portal(trans_group, "Transition_F17_E_E1", Vector3(43.4, 4.0, 22.0), -90.0, 12.0, 6.0, 1.25, false)

	# 3. F17_S_E0: S / E0(0m) / AP_Nave(12x8)
	_add_liminal_port(ports_group, "F17_S_E0", "S", "E0", Vector3(22.0, 0.0, 44.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_quarry_wing_portal(trans_group, "Transition_F17_S_E0", Vector3(22.0, 0.0, 43.4), 180.0, 12.0, 6.0, 1.25, false)

	# 4. F17_W_Em1: W / E-1(-4m) / AP_Gallery(6x4) — 坑底排水暗道
	_add_liminal_port(ports_group, "F17_W_Em1", "W", "E-1", Vector3(0.0, -4.0, 22.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["WaterBus"]))
	_build_quarry_wing_portal(trans_group, "Transition_F17_W_Em1", Vector3(0.6, -4.0, 22.0), 90.0, 6.0, 4.0, 1.20, true)

	# 5. F17_UP_E3: UP / 坑口(+10m) / AP_Shaft(24x24)
	_add_liminal_port(ports_group, "F17_UP_E3", "UP", "E3", Vector3(22.0, 10.0, 22.0), "AP_Shaft", Vector2(24.0, 24.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_quarry_rim_collar(trans_group, "Transition_F17_UP_E3", Vector3(22.0, 10.0, 22.0), 24.0)

## 阶梯毛石挡土翼墙 + 岩面叠层护坡片 + 坑底铸铁排水篦子门槛（局部 +Z 指向坑内）
func _build_quarry_wing_portal(
	parent: Node3D,
	portal_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float,
	is_sump_drain: bool
) -> void:
	var root := Node3D.new()
	root.name = portal_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_slate := Mats.split_welsh_slate()
	var mat_bench := Mats.stone_dust_bench()
	var mat_edge := Mats.fresh_chiseled_edge()
	var mat_timber := Mats.tarred_derrick_timber()
	var mat_flume := Mats.cast_iron_flume()
	var mat_brass := Mats.brass_winch_handle()
	var mat_sign := Mats.porcelain_bench_sign()
	var mat_lamp := Mats.carbide_lamp_glow()
	var mat_rut := Mats.chalk_wheel_rut()

	var hw := ap_w * 0.5
	var wing_w := 1.10

	# 1) 左右阶梯板岩挡土翼墙 + 叠层护坡片 + 焦油重木门柱
	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + wing_w * 0.5)
		_add_box(root, "SlateWingWall_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(wing_w, ap_h, depth), mat_slate, Vector3.ZERO, true)
		_add_box(root, "LayeredRevetment_%s" % sname, Vector3(px + side_s * 0.72, ap_h * 0.34, depth * 0.35), Vector3(0.85, ap_h * 0.68, 0.78), mat_bench, Vector3.ZERO, true)
		_add_box(root, "DerrickPost_%s" % sname, Vector3(side_s * (hw - 0.18), ap_h * 0.5, depth * 0.42), Vector3(0.36, ap_h + 0.4, 0.36), mat_timber, Vector3.ZERO, true)

	# 2) 新凿花岗岩起跳沿 + 铸铁排水篦子门槛 + 粉笔车辙路标
	_add_box(root, "DrainGrateThreshold", Vector3(0.0, -0.08, 0.0), Vector3(ap_w, 0.18, depth + 0.24), mat_flume, Vector3.ZERO, true)
	_add_box(root, "ChiseledEdgeCoping", Vector3(0.0, 0.02, depth * 0.5 + 0.14), Vector3(ap_w - 0.2, 0.10, 0.18), mat_edge, Vector3(45.0, 0.0, 0.0), false)
	_add_box(root, "ChalkWheelRut", Vector3(0.0, 0.02, depth * 0.5 + 0.65), Vector3(minf(ap_w * 0.5, 3.2), 0.04, 0.85), mat_rut, Vector3.ZERO, false, false)

	# 3) 阶台白瓷标牌 + 黄铜卷扬手柄 + 电石作业灯
	_add_box(root, "BrassSignBacking", Vector3(hw + 0.52, 2.2, depth * 0.56), Vector3(0.85, 0.38, 0.06), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "PorcelainBenchSign", Vector3(hw + 0.52, 2.2, depth * 0.59), Vector3(0.74, 0.28, 0.04), mat_sign, Vector3.ZERO, false, false)
	_add_cyl(root, "CarbideWorkLamp", Vector3(-hw - 0.45, 2.6, depth * 0.56), 0.14, 0.26, mat_lamp, Vector3.ZERO, 12, false)

	if is_sump_drain:
		var seal := _add_box(root, "QuarryFloodSeal", Vector3(0.0, 1.35, 0.18), Vector3(ap_w - 0.3, 2.60, 0.45), Mats.quarry_pool_water(), Vector3.ZERO, false, false)
		seal.visible = (_water_tier >= 3)

## UP / 露天采石场坑口 24x24m 护沿框
func _build_quarry_rim_collar(parent: Node3D, rim_name: String, center: Vector3, span: float) -> void:
	var root := Node3D.new()
	root.name = rim_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_edge := Mats.fresh_chiseled_edge()
	var hs := span * 0.5
	_add_box(root, "RimCoping_N", Vector3(0.0, 0.0, -hs), Vector3(span + 0.8, 0.45, 0.55), mat_edge, Vector3.ZERO, false)
	_add_box(root, "RimCoping_S", Vector3(0.0, 0.0, hs), Vector3(span + 0.8, 0.45, 0.55), mat_edge, Vector3.ZERO, false)
	_add_box(root, "RimCoping_W", Vector3(-hs, 0.0, 0.0), Vector3(0.55, 0.45, span), mat_edge, Vector3.ZERO, false)
	_add_box(root, "RimCoping_E", Vector3(hs, 0.0, 0.0), Vector3(0.55, 0.45, span), mat_edge, Vector3.ZERO, false)

## 坑口铸铁溢流明渠（直通 F18）与坑底预警黄铜汽哨
func _build_quarry_flume_and_whistle() -> void:
	var group := _make_group("QuarryAcousticHardware")
	_add_box(group, "OverflowIronFlume_N", Vector3(22.0, 8.2, 4.5), Vector3(2.2, 0.65, 8.5), Mats.cast_iron_flume(), Vector3.ZERO, false)
	_add_cyl(group, "PitWarningBrassWhistle", Vector3(22.0, -9.8, 22.0), 0.24, 0.85, Mats.brass_winch_handle(), Vector3.ZERO, 14, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_QuarryAmphitheater"
	area.position = Vector3(22.0, -1.0, 22.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_2"
	area.reverb_bus_amount = 0.42
	area.reverb_bus_uniformity = 0.76
	area.add_to_group(&"reverb_zone")
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F17")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_2")
	area.set_meta(&"rt60_seconds", 2.6)
	area.set_meta(&"room_size", 0.72)
	area.set_meta(&"damping", 0.40)
	area.set_meta(&"wet", 0.42)
	area.set_meta(&"predelay_msec", 165.0)
	area.set_meta(&"noise_floor_dba", 36.0)

	var col := CollisionShape3D.new()
	col.name = "QuarryAmphitheaterCyl"
	var cyl := CylinderShape3D.new()
	cyl.radius = 20.5
	cyl.height = 22.0
	col.shape = cyl
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_pit_pump_hum",
			"pos": Vector3(22.0, -10.5, 22.0),
			"role": "acoustic_ambient",
			"label": "Pit Dewatering Pump Hum & Cliff Wind Shear (36dBA Floor)",
		},
		{
			"id": "aco_derrick_ratchet_clack",
			"pos": Vector3(22.0, 4.5, 10.0),
			"role": "acoustic_transient",
			"label": "Timber Derrick Winch Ratchet Clack (82dBA)",
		},
		{
			"id": "aco_pit_brass_whistle",
			"pos": Vector3(22.0, -9.5, 22.0),
			"role": "acoustic_waveguide",
			"label": "Pit-Bottom Brass Warning Whistle Amphitheater Focus (900-2800Hz)",
		},
		{
			"id": "aco_distant_blast_echo",
			"pos": Vector3(8.0, 0.5, 8.0),
			"role": "acoustic_transient",
			"label": "Distant Quarry Test-Blast Reverb (93dBA, +57dB)",
		},
		{
			"id": "aco_cascade_scree_echo",
			"pos": Vector3(32.0, 0.5, 22.0),
			"role": "acoustic_contrast",
			"label": "Bench Scree Slide (63dBA) & 0.15-0.4s Cascading Pit Echo",
		},
	]

	for item in anchors_data:
		var a: Node3D = AnchorScript.new()
		a.name = "Anchor_" + String(item["id"])
		a.anchor_id = String(item["id"])
		a.position = item["pos"] as Vector3
		a.role = String(item["role"])
		a.label = String(item["label"])
		a.set_meta(GENERATED_META, true)
		group.add_child(a)
