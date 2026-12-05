@tool
class_name F14AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F14 · 室外飞扶壁斜脊与滴水兽断桥（S04-02，36x24x16m）第 08/10 声学与 6 端口复合构件：
## 1) 精确挂载 6 个 LiminalPort3D（F14_N_E2, F14_S_E2, F14_W_E1, F14_E_E1, F14_E_E3, F14_DN_E0）
##    + 骑墙式尖顶小塔（Pinnacle）锚固柱墩与风化残石封口块实体几何（零无材质网格）。
## 2) 声学混响 Area3D（reverb_zone 组）：ReverbZone_OutdoorButtressWind (REV_0, RT60=0.9s)。
## 3) 3D 声源锚点（高空疾风与滴水兽空槽啸叫 46dBA、石口高频哨音预警、钟塔铜钟 89dBA 等）。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_02/f14/F14Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_FLOOD_PEAK_BRIDGE_G2 = 1,
	C_COLLAPSED_ARCH_VOID = 2,
}

@export_enum("A_Canonical", "B_FloodPeakBridgeG2", "C_CollapsedArchVoid") var variant_mode: int = 0:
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
var _bridge_tier: int = 0
var _arch_collapsed: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(36.0, 0.0, 0.0)),
		to_plan(Vector3(36.0, 0.0, 16.0)),
		to_plan(Vector3(0.0, 0.0, 16.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_FLOOD_PEAK_BRIDGE_G2:
			_bridge_tier = 2
			_arch_collapsed = false
		VariantMode.C_COLLAPSED_ARCH_VOID:
			_bridge_tier = 0
			_arch_collapsed = true
		_:
			_bridge_tier = 0
			_arch_collapsed = false
	_build_ports_and_pinnacle_piers()
	_build_gargoyle_wind_slots()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据配重滑动石桥档位（G0-G2）与断桥崩塌态刷新 6 端口导通向量
func sync_ports_for_state(bridge_tier: int, arch_collapsed: bool = false) -> Array[Dictionary]:
	_ensure_port_cache()
	var g := clampi(bridge_tier, 0, 2)
	_bridge_tier = g
	_arch_collapsed = arch_collapsed

	var changed: Array[Dictionary] = []
	for pid in ["F14_N_E2", "F14_S_E2", "F14_W_E1", "F14_E_E1", "F14_E_E3", "F14_DN_E0"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, g, arch_collapsed)
		p.dynamic_note = _state_dynamic_note(pid, g, arch_collapsed)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"bridge_tier": g,
				"arch_collapsed": arch_collapsed,
			})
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

func _compute_conductance(port_id: String, bridge_tier: int, arch_collapsed: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F14 第 3 节规范值 + 变体动态偏移
	match port_id:
		"F14_N_E2", "F14_S_E2":
			if arch_collapsed:
				return PackedFloat32Array([0.55, 0.98, 0.95, 0.90, 0.95])
			if bridge_tier >= 2:
				return PackedFloat32Array([0.95, 0.95, 0.92, 0.88, 0.60])
			return PackedFloat32Array([0.85, 0.95, 0.90, 0.85, 0.85])
		"F14_W_E1", "F14_E_E1":
			if arch_collapsed:
				return PackedFloat32Array([0.20, 1.00, 1.00, 0.98, 1.00])
			if bridge_tier >= 2:
				return PackedFloat32Array([0.80, 1.00, 1.00, 0.95, 0.75])
			return PackedFloat32Array([0.45, 1.00, 1.00, 0.95, 0.95])
		"F14_E_E3":
			if bridge_tier >= 2:
				return PackedFloat32Array([0.90, 1.00, 1.00, 0.92, 0.70])
			if arch_collapsed:
				return PackedFloat32Array([0.25, 1.00, 1.00, 0.95, 1.00])
			return PackedFloat32Array([0.65, 1.00, 1.00, 0.90, 0.95])
		"F14_DN_E0":
			return PackedFloat32Array([0.00, 1.00, 1.00, 0.95, 1.00])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, bridge_tier: int, arch_collapsed: bool) -> String:
	var tag := "G%d/%s" % [bridge_tier, "ARCH_COLLAPSED" if arch_collapsed else "INTACT"]
	match port_id:
		"F14_N_E2", "F14_S_E2":
			return "%s | AP_Door(2.4x3.2) 骑墙式尖顶小塔锚固柱墩（紧贴 F10 三叶拱暗廊）" % tag
		"F14_W_E1", "F14_E_E1":
			return "%s | AP_Chasm(16x12) 室外飞扶壁断桥风洞大截面（G2 全伸贯通）" % tag
		"F14_E_E3":
			return "%s | AP_Gallery(6x4) E3 斜脊水槽高空连廊口" % tag
		"F14_DN_E0":
			return "%s | AP_Shaft(16x12) 深谷云海垂直坠落井口" % tag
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
	p.conductance = _compute_conductance(port_id, _bridge_tier, _arch_collapsed)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _bridge_tier, _arch_collapsed)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_pinnacle_piers() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1-2. F14_N_E2 & F14_S_E2: N,S / E2(+8m) / AP_Door(2.4x3.2)
	_add_liminal_port(ports_group, "F14_N_E2", "N", "E2", Vector3(18.0, 8.0, 0.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["WaterBus", "PressureBus", "OpticPulse"]))
	_build_pinnacle_anchor_portal(trans_group, "Transition_F14_N_E2", Vector3(18.0, 8.0, 0.6), 0.0, 2.4, 3.2, 1.15)

	_add_liminal_port(ports_group, "F14_S_E2", "S", "E2", Vector3(18.0, 8.0, 16.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["WaterBus", "PressureBus", "OpticPulse"]))
	_build_pinnacle_anchor_portal(trans_group, "Transition_F14_S_E2", Vector3(18.0, 8.0, 15.4), 180.0, 2.4, 3.2, 1.15)

	# 3-4. F14_W_E1 & F14_E_E1: W,E / E1(+4m) / AP_Chasm(16x12)
	_add_liminal_port(ports_group, "F14_W_E1", "W", "E1", Vector3(0.0, 4.0, 8.0), "AP_Chasm", Vector2(16.0, 12.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_pinnacle_anchor_portal(trans_group, "Transition_F14_W_E1", Vector3(0.6, 4.0, 8.0), 90.0, 14.0, 12.0, 1.25)

	_add_liminal_port(ports_group, "F14_E_E1", "E", "E1", Vector3(36.0, 4.0, 8.0), "AP_Chasm", Vector2(16.0, 12.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_pinnacle_anchor_portal(trans_group, "Transition_F14_E_E1", Vector3(35.4, 4.0, 8.0), -90.0, 14.0, 12.0, 1.25)

	# 5. F14_E_E3: E / E3(+12m) / AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F14_E_E3", "E", "E3", Vector3(36.0, 12.0, 8.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["OpticPulse", "WaterBus"]))
	_build_pinnacle_anchor_portal(trans_group, "Transition_F14_E_E3", Vector3(35.4, 12.0, 8.0), -90.0, 6.0, 4.0, 1.15)

	# 6. F14_DN_E0: DOWN / E0(0m) / AP_Shaft(16x12)
	_add_liminal_port(ports_group, "F14_DN_E0", "DOWN", "E0", Vector3(18.0, 0.0, 8.0), "AP_Shaft", Vector2(16.0, 12.0), PackedStringArray(["WaterBus"]))
	_build_chasm_drop_curb(trans_group, "Transition_F14_DN_E0", Vector3(18.0, 0.0, 8.0), 16.0, 12.0)

## 骑墙式尖顶小塔（Pinnacle）锚固柱墩 + 风化残石封口块 + 滴水兽泄水嘴（局部 +Z 指向桥面内）
func _build_pinnacle_anchor_portal(
	parent: Node3D,
	portal_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float
) -> void:
	var root := Node3D.new()
	root.name = portal_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_stone := Mats.warm_gray_buttress_stone()
	var mat_coping := Mats.sun_bleached_coping()
	var mat_moss := Mats.mossy_rain_stone()
	var mat_slate := Mats.wet_slate_ridge()
	var mat_garg := Mats.bronze_gargoyle()
	var mat_brass := Mats.brass_pulley_clasp()
	var mat_lamp := Mats.windproof_lantern_glow()

	var hw := ap_w * 0.5
	var pier_w := 0.95

	# 1) 左右骑墙式尖顶小塔锚固柱墩（含收分尖塔帽）
	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + pier_w * 0.5)
		_add_box(root, "PinnaclePier_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.8, depth), mat_stone, Vector3.ZERO, true)
		_add_box(root, "PinnacleSpireCap_%s" % sname, Vector3(px, ap_h + 1.45, 0.0), Vector3(0.65, 1.35, 0.65), mat_coping, Vector3(0.0, 45.0, 0.0), false)
		_add_box(root, "WeatheredSealBlock_%s" % sname, Vector3(px - side_s * 0.15, 0.45, depth * 0.42), Vector3(0.70, 0.90, 0.48), mat_moss, Vector3.ZERO, true)

	# 2) 石砌门楣 + 青铜滴水兽泄水嘴 + 防风煤气灯 + 湿板岩门槛
	_add_box(root, "ButtressStoneLintel", Vector3(0.0, ap_h + 0.35, 0.0), Vector3(ap_w + pier_w * 2.0, 0.70, depth + 0.12), mat_stone, Vector3.ZERO, true)
	_add_box(root, "BronzeGargoyleSpout", Vector3(0.0, ap_h + 0.35, depth * 0.78), Vector3(0.38, 0.32, 0.95), mat_garg, Vector3(12.0, 0.0, 0.0), false)
	_add_cyl(root, "BrassPulleyClasp", Vector3(hw + 0.30, 1.65, depth * 0.56), 0.16, 0.18, mat_brass, Vector3(90.0, 0.0, 0.0), 12, false)
	_add_cyl(root, "WindproofGasLantern", Vector3(-hw - 0.30, ap_h - 0.55, depth * 0.56), 0.14, 0.28, mat_lamp, Vector3.ZERO, 12, false)
	_add_box(root, "WetSlateThreshold", Vector3(0.0, -0.08, 0.0), Vector3(ap_w, 0.16, depth + 0.22), mat_slate, Vector3.ZERO, true)

	if _bridge_tier >= 2:
		_add_box(root, "FloodPeakRunoffStream", Vector3(0.0, ap_h + 0.15, depth * 1.15), Vector3(0.28, 0.22, 0.85), Mats.channel_flood_water(), Vector3(28.0, 0.0, 0.0), false, false)

## DOWN / E0 深谷云海坠落口石栏缘
func _build_chasm_drop_curb(parent: Node3D, curb_name: String, center: Vector3, w: float, d: float) -> void:
	var root := Node3D.new()
	root.name = curb_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_stone := Mats.warm_gray_buttress_stone()
	var mat_coping := Mats.sun_bleached_coping()
	var hw := w * 0.5
	var hd := d * 0.5
	_add_box(root, "DropCurb_N", Vector3(0.0, 0.0, -hd), Vector3(w + 0.8, 0.60, 0.55), mat_stone, Vector3.ZERO, true)
	_add_box(root, "DropCurb_S", Vector3(0.0, 0.0, hd), Vector3(w + 0.8, 0.60, 0.55), mat_stone, Vector3.ZERO, true)
	_add_box(root, "DropCoping_W", Vector3(-hw, 0.15, 0.0), Vector3(0.55, 0.45, d), mat_coping, Vector3.ZERO, true)
	_add_box(root, "DropCoping_E", Vector3(hw, 0.15, 0.0), Vector3(0.55, 0.45, d), mat_coping, Vector3.ZERO, true)

## 滴水兽风洞空槽与悬吊红铜水斗配重声学件
func _build_gargoyle_wind_slots() -> void:
	var group := _make_group("GargoyleWindHardware")
	var mat_garg := Mats.bronze_gargoyle()
	var mat_bucket := Mats.copper_water_bucket()
	var mat_iron := Mats.oxidized_lead_iron()

	for gx: float in [9.0, 18.0, 27.0]:
		_add_box(group, "WindTunnelGargoyle_%d" % int(gx), Vector3(gx, 11.4, 8.0), Vector3(0.45, 0.36, 1.45), mat_garg, Vector3.ZERO, false)
	_add_cyl(group, "CopperWaterBucket", Vector3(18.0, 6.2, 8.0), 0.65, 1.15, mat_bucket, Vector3.ZERO, 14, true)
	_add_cyl(group, "BucketIronChain", Vector3(18.0, 9.2, 8.0), 0.06, 5.2, mat_iron, Vector3.ZERO, 10, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_OutdoorButtressWind"
	area.position = Vector3(18.0, 10.0, 8.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_0"
	area.reverb_bus_amount = 0.24
	area.reverb_bus_uniformity = 0.65
	area.add_to_group(&"reverb_zone")
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F14")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_0")
	area.set_meta(&"rt60_seconds", 0.9)
	area.set_meta(&"room_size", 0.32)
	area.set_meta(&"damping", 0.58)
	area.set_meta(&"wet", 0.24)
	area.set_meta(&"predelay_msec", 48.0)
	area.set_meta(&"noise_floor_dba", 46.0)

	var col := CollisionShape3D.new()
	col.name = "OutdoorButtressWindBox"
	var box := BoxShape3D.new()
	box.size = Vector3(34.0, 22.0, 14.5)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_buttress_wind_gargoyle",
			"pos": Vector3(18.0, 11.4, 8.0),
			"role": "acoustic_ambient",
			"label": "High-Altitude Gale & Hollow Gargoyle Howl (220-1200Hz, 46dBA Floor)",
		},
		{
			"id": "aco_wind_tunnel_whistle",
			"pos": Vector3(9.0, 10.2, 8.0),
			"role": "acoustic_prewarning",
			"label": "Stone-Aperture HF Wind Whistle (750-1100Hz, 3-5s Crosswind Push Warning)",
		},
		{
			"id": "aco_belfry_bronze_bell",
			"pos": Vector3(32.0, 18.0, 8.0),
			"role": "acoustic_transient",
			"label": "Adjacent Bell-Tower Bronze Bell Strike (89dBA)",
		},
		{
			"id": "aco_gravel_ridge_slide",
			"pos": Vector3(18.0, 8.3, 4.0),
			"role": "acoustic_contrast",
			"label": "Loose Gravel Ridge-Walk Slide Step (72dBA, +26dB)",
		},
		{
			"id": "aco_falling_stone_impact",
			"pos": Vector3(24.0, 4.5, 8.0),
			"role": "acoustic_transient",
			"label": "Falling Masonry Bridge Strike (84dBA)",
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
