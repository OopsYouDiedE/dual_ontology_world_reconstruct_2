@tool
class_name F18AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F18 · 水压重力斜坡缆道（S10-04，16x48x24m）第 08/10 声学与 5 端口复合构件：
## 1) 精确挂载 5 个 LiminalPort3D（F18_S_Em1, F18_N_E2, F18_E_E0, F18_W_E1, F18_UP_E3）
##    + 楔形变平轨端渡板与顺坡咬合石砌翼墙柱墩实体几何（零无材质网格）。
## 2) 声学混响 Area3D（reverb_zone 组）：ReverbZone_FunicularCut (REV_1, RT60=1.4s)。
## 3) 3D 声源锚点（边沟泄水与托轮钢缆微震 39dBA、注水砸舱 81dBA、棘爪抱轨 88dBA 等）。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_03/f18/F18Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_MID_LOOP_HORIZONTAL_BRIDGE = 1,
	C_WATER_HAMMER_SWITCH_JAM = 2,
}

@export_enum("A_Canonical", "B_MidLoopHorizontalBridge", "C_WaterHammerSwitchJam") var variant_mode: int = 0:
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
var _car_tier: int = 0
var _switch_jammed: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(16.0, 0.0, 0.0)),
		to_plan(Vector3(16.0, 0.0, 48.0)),
		to_plan(Vector3(0.0, 0.0, 48.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_MID_LOOP_HORIZONTAL_BRIDGE:
			_car_tier = 2
			_switch_jammed = false
		VariantMode.C_WATER_HAMMER_SWITCH_JAM:
			_car_tier = 1
			_switch_jammed = true
		_:
			_car_tier = 0
			_switch_jammed = false
	_build_ports_and_viaduct_wings()
	_build_slope_cable_waveguide_hardware()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据双缆车反相步进档位（C0-C3）与水锤轨钳卡滞态动态刷新 5 端口导通向量
func sync_ports_for_state(car_tier: int, switch_jammed: bool = false) -> Array[Dictionary]:
	_ensure_port_cache()
	var c := clampi(car_tier, 0, 3)
	_car_tier = c
	_switch_jammed = switch_jammed

	var changed: Array[Dictionary] = []
	for pid in ["F18_S_Em1", "F18_N_E2", "F18_E_E0", "F18_W_E1", "F18_UP_E3"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, c, switch_jammed)
		p.dynamic_note = _state_dynamic_note(pid, c, switch_jammed)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"car_tier": c,
				"switch_jammed": switch_jammed,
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

func _compute_conductance(port_id: String, car_tier: int, switch_jammed: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F18 第 3 节规范值 + 中段横渡桥 / 卡滞偏移
	match port_id:
		"F18_S_Em1":
			return PackedFloat32Array([0.95, 0.90, 0.85, 0.85, 0.15])
		"F18_N_E2":
			return PackedFloat32Array([0.95, 0.95, 0.95, 0.85, 0.60])
		"F18_E_E0":
			if car_tier == 2 and not switch_jammed:
				return PackedFloat32Array([0.96, 0.95, 0.90, 0.85, 0.25])
			return PackedFloat32Array([0.80, 0.95, 0.90, 0.85, 0.45])
		"F18_W_E1":
			if car_tier == 2 and not switch_jammed:
				return PackedFloat32Array([0.96, 0.82, 0.76, 0.78, 0.30])
			if switch_jammed:
				return PackedFloat32Array([0.70, 0.80, 0.70, 0.85, 0.60])
			return PackedFloat32Array([0.85, 0.80, 0.70, 0.75, 0.50])
		"F18_UP_E3":
			return PackedFloat32Array([0.00, 1.00, 1.00, 0.90, 1.00])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, car_tier: int, switch_jammed: bool) -> String:
	var tag := "C%d/%s" % [car_tier, "SWITCH_JAM" if switch_jammed else ("MID_BRIDGE" if car_tier == 2 else "FUNICULAR")]
	match port_id:
		"F18_S_Em1":
			return "%s | AP_Nave(12x8) 下站楔形变平轨端渡板与排水沟口" % tag
		"F18_N_E2":
			return "%s | AP_Nave(12x8) 上站蓄水箱注水台与天轮站房口" % tag
		"F18_E_E0":
			return "%s | AP_Gallery(6x4) 东侧中段砖拱横穿连廊口" % tag
		"F18_W_E1":
			return "%s | AP_Door(2.4x3.2) 西侧检修石阶与错车中段门" % tag
		"F18_UP_E3":
			return "%s | AP_Shaft(12x24) 露天斜坡缆道堑道顶口" % tag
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
	p.conductance = _compute_conductance(port_id, _car_tier, _switch_jammed)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _car_tier, _switch_jammed)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_viaduct_wings() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1. F18_S_Em1: S / E-1(-4m) / AP_Nave(12x8)
	_add_liminal_port(ports_group, "F18_S_Em1", "S", "E-1", Vector3(8.0, -4.0, 48.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_viaduct_wedge_portal(trans_group, "Transition_F18_S_Em1", Vector3(8.0, -4.0, 47.4), 180.0, 12.0, 7.2, 1.30, true)

	# 2. F18_N_E2: N / E2(+8m) / AP_Nave(12x8)
	_add_liminal_port(ports_group, "F18_N_E2", "N", "E2", Vector3(8.0, 8.0, 0.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_viaduct_wedge_portal(trans_group, "Transition_F18_N_E2", Vector3(8.0, 8.0, 0.6), 0.0, 12.0, 7.2, 1.30, true)

	# 3. F18_E_E0: E / E0(0m) / AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F18_E_E0", "E", "E0", Vector3(16.0, 0.0, 24.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["PressureBus"]))
	_build_viaduct_wedge_portal(trans_group, "Transition_F18_E_E0", Vector3(15.4, 0.0, 24.0), -90.0, 6.0, 4.0, 1.15, false)

	# 4. F18_W_E1: W / E1(+4m) / AP_Door(2.4x3.2)
	_add_liminal_port(ports_group, "F18_W_E1", "W", "E1", Vector3(0.0, 4.0, 24.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_viaduct_wedge_portal(trans_group, "Transition_F18_W_E1", Vector3(0.6, 4.0, 24.0), 90.0, 2.4, 3.2, 1.10, false)

	# 5. F18_UP_E3: UP / 坡顶(+18m) / AP_Shaft(12x24)
	_add_liminal_port(ports_group, "F18_UP_E3", "UP", "E3", Vector3(8.0, 18.0, 24.0), "AP_Shaft", Vector2(12.0, 24.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_slope_cut_top_curb(trans_group, "Transition_F18_UP_E3", Vector3(8.0, 18.0, 24.0), 12.0, 24.0)

## 楔形变平轨端渡板 + 顺坡咬合砖石翼墙柱墩（局部 +Z 指向缆道内）
func _build_viaduct_wedge_portal(
	parent: Node3D,
	portal_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float,
	with_rail_wedge: bool
) -> void:
	var root := Node3D.new()
	root.name = portal_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_brick := Mats.wet_brick_viaduct()
	var mat_granite := Mats.granite_step_walk()
	var mat_coping := Mats.honed_brass_coping()
	var mat_rail := Mats.black_sleeper_rail()
	var mat_valve := Mats.brass_water_valve()
	var mat_lamp := Mats.station_gaslamp_glow()

	var hw := ap_w * 0.5
	var pier_w := 0.95

	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + pier_w * 0.5)
		_add_box(root, "ViaductWingPier_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.70, depth), mat_brick, Vector3.ZERO, true)
		_add_box(root, "PierCoping_%s" % sname, Vector3(px, ap_h + 0.76, 0.0), Vector3(pier_w + 0.18, 0.22, depth + 0.18), mat_coping, Vector3.ZERO, false)

	_add_box(root, "ViaductArchLintel", Vector3(0.0, ap_h + 0.35, 0.0), Vector3(ap_w + pier_w * 2.0, 0.70, depth + 0.14), mat_brick, Vector3.ZERO, true)
	_add_box(root, "GraniteStationThreshold", Vector3(0.0, -0.08, 0.0), Vector3(ap_w, 0.18, depth + 0.24), mat_granite, Vector3.ZERO, true)
	_add_cyl(root, "BrassWaterValve", Vector3(hw + 0.42, 1.55, depth * 0.56), 0.20, 0.18, mat_valve, Vector3(90.0, 0.0, 0.0), 14, false)
	_add_cyl(root, "StationGasLamp", Vector3(-hw - 0.42, ap_h - 0.45, depth * 0.58), 0.15, 0.28, mat_lamp, Vector3.ZERO, 12, false)

	if with_rail_wedge:
		# 楔形变平轨端渡板（消除 26.6° 纵坡折角）+ 双轨
		_add_box(root, "LevelingRailWedge", Vector3(0.0, -0.02, depth * 0.5 + 0.65), Vector3(minf(ap_w - 1.0, 7.6), 0.24, 1.35), mat_granite, Vector3(-8.0, 0.0, 0.0), true)
		for rx: float in [-2.2, -0.8, 0.8, 2.2]:
			_add_box(root, "WedgeRail_%d" % int((rx + 3.0) * 10.0), Vector3(rx, 0.12, depth * 0.5 + 0.65), Vector3(0.10, 0.12, 1.40), mat_rail, Vector3(-8.0, 0.0, 0.0), false)

## UP / 坡顶 12x24m 堑道护沿
func _build_slope_cut_top_curb(parent: Node3D, curb_name: String, center: Vector3, w: float, l: float) -> void:
	var root := Node3D.new()
	root.name = curb_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_coping := Mats.honed_brass_coping()
	var hw := w * 0.5
	var hl := l * 0.5
	_add_box(root, "CutRim_W", Vector3(-hw, 0.0, 0.0), Vector3(0.55, 0.50, l + 0.8), mat_coping, Vector3.ZERO, false)
	_add_box(root, "CutRim_E", Vector3(hw, 0.0, 0.0), Vector3(0.55, 0.50, l + 0.8), mat_coping, Vector3.ZERO, false)
	_add_box(root, "CutRim_N", Vector3(0.0, 0.0, -hl), Vector3(w, 0.50, 0.55), mat_coping, Vector3.ZERO, false)
	_add_box(root, "CutRim_S", Vector3(0.0, 0.0, hl), Vector3(w, 0.50, 0.55), mat_coping, Vector3.ZERO, false)

## 边沟泄水槽与托轮钢缆波导实体件
func _build_slope_cable_waveguide_hardware() -> void:
	var group := _make_group("SlopeAcousticHardware")
	_add_box(group, "SideDrainDischargeWater", Vector3(13.6, 2.0, 24.0), Vector3(0.75, 0.14, 34.0), Mats.discharge_water(), Vector3(26.6, 0.0, 0.0), false, false)
	_add_cyl(group, "SlopeHaulageCable", Vector3(8.0, 2.2, 24.0), 0.06, 36.0, Mats.black_sleeper_rail(), Vector3(63.4, 0.0, 0.0), 10, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_FunicularCut"
	area.position = Vector3(8.0, 6.0, 24.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_1"
	area.reverb_bus_amount = 0.34
	area.reverb_bus_uniformity = 0.74
	area.add_to_group(&"reverb_zone")
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F18")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_1")
	area.set_meta(&"rt60_seconds", 1.4)
	area.set_meta(&"room_size", 0.48)
	area.set_meta(&"damping", 0.54)
	area.set_meta(&"wet", 0.34)
	area.set_meta(&"predelay_msec", 36.0)
	area.set_meta(&"noise_floor_dba", 39.0)

	var col := CollisionShape3D.new()
	col.name = "FunicularCutBox"
	var box := BoxShape3D.new()
	box.size = Vector3(14.5, 22.0, 46.0)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_drain_and_cable_hum",
			"pos": Vector3(13.6, 2.2, 24.0),
			"role": "acoustic_ambient",
			"label": "Side-Drain Runoff & Pulley Cable Hum (39dBA Floor)",
		},
		{
			"id": "aco_tank_fill_slam",
			"pos": Vector3(8.0, 9.5, 4.0),
			"role": "acoustic_prewarning",
			"label": "Summit Tank Ballast Fill Slam (81dBA, 6-9s Down-Slope Release Alert)",
		},
		{
			"id": "aco_rack_pawl_clamp",
			"pos": Vector3(8.0, 2.5, 24.0),
			"role": "acoustic_transient",
			"label": "Emergency Rack-Pawl Rail Clamp Impact (88dBA, +49dB)",
		},
		{
			"id": "aco_cable_pluck_waveguide",
			"pos": Vector3(8.0, 5.2, 16.0),
			"role": "acoustic_waveguide",
			"label": "Masonry Cut Directional Slope Waveguide (700-1800Hz Cable Pluck)",
		},
		{
			"id": "aco_granite_step_contrast",
			"pos": Vector3(2.2, 2.5, 24.0),
			"role": "acoustic_contrast",
			"label": "Granite Side-Stair Footstep Contrast (66dBA, +27dB)",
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
