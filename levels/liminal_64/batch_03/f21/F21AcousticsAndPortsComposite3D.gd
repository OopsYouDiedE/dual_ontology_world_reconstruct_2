@tool
class_name F21AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F21 · 重型铸造厂与三轴桥式行车厅（S06-05，24x20x48m）第 08/10 声学与 8 端口复合构件：
## 统一坐标系：X in [0..24m], Y in [-4..+16m], Z in [0..48m]。
## 1) 精确挂载 8 个 LiminalPort3D（F21_W_E0, F21_E_E0, F21_N_E0, F21_S_E0, F21_N_E2,
##    F21_S_E2, F21_W_Em1, F21_UP_E3）+ 铆接双肢钢柱-耐火砖垛组合墩与耐热铸铁地轨过渡板（零无材质网格）。
## 2) 公开方法 update_dynamic_conductance(bridge_slot: int, locked: bool) 实时刷新 5 通道导通向量。
## 3) 真实 Area3D 混响区（reverb_zone 组，REV_3, RT60=4.3s）+ 顶部钢轨/地下砂型沟双波导声源锚点。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_03/f21/F21Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_QUENCH_STEAM_LOCK = 1,
	C_BLUE_FLAME_LADLE_HAZARD = 2,
}

@export_enum("A_Canonical", "B_QuenchSteamLock", "C_BlueFlameLadleHazard") var variant_mode: int = 0:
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
var _bridge_slot: int = 0
var _locked: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(24.0, 0.0, 0.0)),
		to_plan(Vector3(24.0, 0.0, 48.0)),
		to_plan(Vector3(0.0, 0.0, 48.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_QUENCH_STEAM_LOCK:
			_bridge_slot = 2
			_locked = true
		VariantMode.C_BLUE_FLAME_LADLE_HAZARD:
			_bridge_slot = 3
			_locked = false
		_:
			_bridge_slot = 0
			_locked = false
	_build_ports_and_foundry_piers()
	_build_crane_rail_waveguide_hardware()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据三轴桥式行车大车档位（0..3）与三轴抱死锁台状态动态刷新 8 个端口 5 通道导通向量
func update_dynamic_conductance(bridge_slot: int, locked: bool) -> Array[Dictionary]:
	_ensure_port_cache()
	var s := clampi(bridge_slot, 0, 3)
	_bridge_slot = s
	_locked = locked

	var changed: Array[Dictionary] = []
	for pid in [
		"F21_W_E0", "F21_E_E0", "F21_N_E0", "F21_S_E0",
		"F21_N_E2", "F21_S_E2", "F21_W_Em1", "F21_UP_E3",
	]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, s, locked)
		p.dynamic_note = _state_dynamic_note(pid, s, locked)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"bridge_slot": s,
				"locked": locked,
			})
	return changed

func sync_ports_for_state(bridge_slot: int, locked: bool) -> Array[Dictionary]:
	return update_dynamic_conductance(bridge_slot, locked)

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

func _compute_conductance(port_id: String, bridge_slot: int, locked: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F21 第 3 节规范值 + 行车档位 / 抱死锁台动态偏移
	match port_id:
		"F21_W_E0", "F21_E_E0":
			if locked:
				return PackedFloat32Array([0.95, 0.90, 0.90, 0.88, 0.20])
			return PackedFloat32Array([0.95, 0.90, 0.90, 0.95, 0.20])
		"F21_N_E0", "F21_S_E0":
			return PackedFloat32Array([1.00, 0.85, 0.85, 0.90, 0.05])
		"F21_N_E2", "F21_S_E2":
			if locked:
				return PackedFloat32Array([0.98, 0.95, 0.95, 0.90, 0.35])
			if bridge_slot >= 2:
				return PackedFloat32Array([0.95, 0.95, 0.95, 0.95, 0.55])
			return PackedFloat32Array([0.85, 0.95, 0.95, 0.95, 0.80])
		"F21_W_Em1":
			return PackedFloat32Array([1.00, 0.75, 0.45, 0.80, 0.00])
		"F21_UP_E3":
			return PackedFloat32Array([0.00, 1.00, 0.85, 0.85, 0.95])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, bridge_slot: int, locked: bool) -> String:
	var tag := "X%d/%s" % [bridge_slot, "CRANE_LOCKED" if locked else "CRANE_ACTIVE"]
	match port_id:
		"F21_W_E0", "F21_E_E0":
			return "%s | AP_Chasm(16x12) 铆接双肢钢柱-耐火砖垛组合墩+耐热铸铁地轨过渡板" % tag
		"F21_N_E0", "F21_S_E0":
			return "%s | AP_Nave(12x8) 铸造主厅南北地轨大口" % tag
		"F21_N_E2", "F21_S_E2":
			return "%s | AP_Gallery(6x4) E2 行车猫道高廊口（抱死/对齐时成固定空中跳台）" % tag
		"F21_W_Em1":
			return "%s | AP_Door(2.4x3.2) E-1 地下砂型沟检修门" % tag
		"F21_UP_E3":
			return "%s | AP_Oculus(20x6) 波朗索钢屋架气楼排烟天窗" % tag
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
	p.conductance = _compute_conductance(port_id, _bridge_slot, _locked)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _bridge_slot, _locked)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_foundry_piers() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1-2. F21_W_E0 & F21_E_E0: E0 AP_Chasm(16x12)
	_add_liminal_port(ports_group, "F21_W_E0", "W", "E0", Vector3(0.0, 0.0, 24.0), "AP_Chasm", Vector2(16.0, 12.0), PackedStringArray(["PressureBus", "ClockPulse", "WaterBus"]))
	_build_foundry_double_column_portal(trans_group, "Transition_F21_W_E0", Vector3(0.6, 0.0, 24.0), 90.0, 16.0, 10.0, 1.25)

	_add_liminal_port(ports_group, "F21_E_E0", "E", "E0", Vector3(24.0, 0.0, 24.0), "AP_Chasm", Vector2(16.0, 12.0), PackedStringArray(["PressureBus", "ClockPulse", "WaterBus"]))
	_build_foundry_double_column_portal(trans_group, "Transition_F21_E_E0", Vector3(23.4, 0.0, 24.0), -90.0, 16.0, 10.0, 1.25)

	# 3-4. F21_N_E0 & F21_S_E0: E0 AP_Nave(12x8)
	_add_liminal_port(ports_group, "F21_N_E0", "N", "E0", Vector3(12.0, 0.0, 0.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["PressureBus", "ClockPulse"]))
	_build_foundry_double_column_portal(trans_group, "Transition_F21_N_E0", Vector3(12.0, 0.0, 0.6), 0.0, 12.0, 8.0, 1.25)

	_add_liminal_port(ports_group, "F21_S_E0", "S", "E0", Vector3(12.0, 0.0, 48.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["PressureBus", "ClockPulse"]))
	_build_foundry_double_column_portal(trans_group, "Transition_F21_S_E0", Vector3(12.0, 0.0, 47.4), 180.0, 12.0, 8.0, 1.25)

	# 5-6. F21_N_E2 & F21_S_E2: E2(+8m) AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F21_N_E2", "N", "E2", Vector3(12.0, 8.0, 0.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["PressureBus", "ClockPulse"]))
	_build_foundry_double_column_portal(trans_group, "Transition_F21_N_E2", Vector3(12.0, 8.0, 0.6), 0.0, 6.0, 4.0, 1.10)

	_add_liminal_port(ports_group, "F21_S_E2", "S", "E2", Vector3(12.0, 8.0, 48.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["PressureBus", "ClockPulse"]))
	_build_foundry_double_column_portal(trans_group, "Transition_F21_S_E2", Vector3(12.0, 8.0, 47.4), 180.0, 6.0, 4.0, 1.10)

	# 7. F21_W_Em1: W / E-1(-4m) AP_Door(2.4x3.2)
	_add_liminal_port(ports_group, "F21_W_Em1", "W", "E-1", Vector3(0.0, -4.0, 24.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_foundry_double_column_portal(trans_group, "Transition_F21_W_Em1", Vector3(0.6, -4.0, 24.0), 90.0, 2.4, 3.2, 1.10)

	# 8. F21_UP_E3: UP / 14.0m 气楼天窗 AP_Oculus(20x6)
	_add_liminal_port(ports_group, "F21_UP_E3", "UP", "E3", Vector3(12.0, 14.0, 24.0), "AP_Oculus", Vector2(20.0, 6.0), PackedStringArray(["PressureBus"]))
	_build_monitor_skylight_curb(trans_group, "Transition_F21_UP_E3", Vector3(12.0, 14.0, 24.0), 6.0, 20.0)

## 铆接双肢钢柱-耐火砖垛组合墩 + 耐热铸铁地轨过渡板 + 吨位黄铜铭牌（局部 +Z 指向厅内）
func _build_foundry_double_column_portal(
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

	var mat_brick := Mats.sooty_fire_brick()
	var mat_steel := Mats.soot_steel_truss()
	var mat_curb := Mats.pale_pit_curb_and_rail()
	var mat_brass := Mats.brass_lever_and_tonnage_plate()
	var mat_glow := Mats.blue_flame_hazard_glow() if variant_mode == VariantMode.C_BLUE_FLAME_LADLE_HAZARD else Mats.molten_ladle_glow()
	var mat_sand := Mats.quartz_sand_wayfinding()

	var hw := ap_w * 0.5
	var pier_w := 0.95

	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + pier_w * 0.5)
		_add_box(root, "FireBrickPier_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.70, depth), mat_brick, Vector3.ZERO, true)
		# 双肢铆接钢柱
		_add_box(root, "TwinSteelLegIn_%s" % sname, Vector3(side_s * (hw - 0.16), ap_h * 0.5, depth * 0.35), Vector3(0.24, ap_h, 0.24), mat_steel, Vector3.ZERO, true)
		_add_box(root, "TwinSteelLegOut_%s" % sname, Vector3(side_s * (hw - 0.16), ap_h * 0.5, -depth * 0.35), Vector3(0.24, ap_h, 0.24), mat_steel, Vector3.ZERO, true)

	_add_box(root, "FoundrySteelHeader", Vector3(0.0, ap_h + 0.35, 0.0), Vector3(ap_w + pier_w * 2.0, 0.70, depth + 0.16), mat_steel, Vector3.ZERO, true)
	_add_box(root, "HeatResistingRailPlate", Vector3(0.0, -0.08, 0.0), Vector3(ap_w, 0.18, depth + 0.28), mat_curb, Vector3.ZERO, true)
	_add_box(root, "QuartzSandGuideStrip", Vector3(0.0, 0.02, depth * 0.5 + 0.45), Vector3(minf(ap_w * 0.55, 3.0), 0.04, 0.65), mat_sand, Vector3.ZERO, false, false)
	_add_box(root, "BrassTonnagePlate", Vector3(0.0, ap_h + 0.35, depth * 0.60), Vector3(1.65, 0.40, 0.06), mat_brass, Vector3.ZERO, false, false)
	_add_cyl(root, "FoundryWarningBeacon", Vector3(hw - 0.45, ap_h - 0.35, depth * 0.58), 0.14, 0.22, mat_glow, Vector3.ZERO, 12, false)

## UP / 14.0m 气楼天窗 20x6m 钢架框
func _build_monitor_skylight_curb(parent: Node3D, curb_name: String, center: Vector3, w: float, l: float) -> void:
	var root := Node3D.new()
	root.name = curb_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_steel := Mats.soot_steel_truss()
	var mat_glass := Mats.graphite_smeared_glass()
	var hw := w * 0.5
	var hl := l * 0.5
	_add_box(root, "MonitorCurb_W", Vector3(-hw, 0.0, 0.0), Vector3(0.45, 0.65, l + 0.8), mat_steel, Vector3.ZERO, true)
	_add_box(root, "MonitorCurb_E", Vector3(hw, 0.0, 0.0), Vector3(0.45, 0.65, l + 0.8), mat_steel, Vector3.ZERO, true)
	_add_box(root, "MonitorCurb_N", Vector3(0.0, 0.0, -hl), Vector3(w, 0.65, 0.45), mat_steel, Vector3.ZERO, true)
	_add_box(root, "MonitorCurb_S", Vector3(0.0, 0.0, hl), Vector3(w, 0.65, 0.45), mat_steel, Vector3.ZERO, true)
	_add_box(root, "MonitorGlassStrip", Vector3(0.0, 0.28, 0.0), Vector3(w - 0.4, 0.08, l - 0.4), mat_glass, Vector3.ZERO, false, false)

## 顶部工字钢轨与地下砂型沟双声波导硬件
func _build_crane_rail_waveguide_hardware() -> void:
	var group := _make_group("CraneRailWaveguides")
	var mat_rail := Mats.pale_pit_curb_and_rail()
	_add_box(group, "OverheadCraneRail_W", Vector3(3.6, 9.6, 24.0), Vector3(0.26, 0.36, 44.0), mat_rail, Vector3.ZERO, false, false)
	_add_box(group, "OverheadCraneRail_E", Vector3(20.4, 9.6, 24.0), Vector3(0.26, 0.36, 44.0), mat_rail, Vector3.ZERO, false, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_FoundryHall"
	area.position = Vector3(12.0, 6.0, 24.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_3"
	area.reverb_bus_amount = 0.56
	area.reverb_bus_uniformity = 0.88
	area.add_to_group(&"reverb_zone")
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F21")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_3")
	area.set_meta(&"rt60_seconds", 4.3)
	area.set_meta(&"room_size", 0.90)
	area.set_meta(&"damping", 0.30)
	area.set_meta(&"wet", 0.56)
	area.set_meta(&"predelay_msec", 110.0)
	area.set_meta(&"noise_floor_dba", 46.0)
	area.set_meta(&"crane_brake_dba", 88.0)
	area.set_meta(&"ladle_pour_peak_dba", 95.0)

	var col := CollisionShape3D.new()
	col.name = "FoundryHallBox"
	var box := BoxShape3D.new()
	box.size = Vector3(22.5, 20.0, 46.0)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_cupola_blast_floor",
			"pos": Vector3(16.0, 3.0, 10.0),
			"role": "acoustic_ambient",
			"label": "Cupola Furnace Blast Roar & Rail Hum (46dBA Floor)",
		},
		{
			"id": "aco_crane_rail_screech",
			"pos": Vector3(3.6, 9.8, 24.0),
			"role": "acoustic_waveguide",
			"label": "Overhead I-Beam Crane Start Screech (1.2-3.5kHz, 5-7s Cruise Alert)",
		},
		{
			"id": "aco_crane_brake_clamp",
			"pos": Vector3(12.0, 10.2, 24.0),
			"role": "acoustic_transient",
			"label": "Three-Axis Bridge Crane Brake Clamp (88dBA)",
		},
		{
			"id": "aco_ladle_pour_hammer",
			"pos": Vector3(12.0, 1.5, 14.0),
			"role": "acoustic_transient",
			"label": "Forging Hammer & Molten Ladle Quench Peak (95dBA, +49dB)",
		},
		{
			"id": "aco_sand_pit_waveguide",
			"pos": Vector3(12.0, -3.2, 24.0),
			"role": "acoustic_waveguide",
			"label": "Subterranean Molding-Sand Trench Acoustic Waveguide",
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
