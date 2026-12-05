@tool
class_name F20AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F20 · 巴顿平旋渡槽与安德顿升船机（S05-10，28x20x44m）第 08/10 声学与 6 端口复合构件：
## 统一坐标系：X in [0..28m], Y in [-4..+16m], Z in [0..44m]。
## 1) 精确挂载 6 个 LiminalPort3D（F20_W_E1, F20_E_E1, F20_N_Em1, F20_S_Em1, F20_N_E0, F20_UP_E3）
##    + 橡胶楔形水密闸门领圈与铸铁铰接翻板实体几何（零无材质网格）。
## 2) 公开方法 update_dynamic_conductance(swing_state: int, lift_slot: int) 实时刷新 5 通道导通向量。
## 3) 真实 Area3D 混响区（reverb_zone 组，REV_2, RT60=2.4s）+ 液压/闸门 3D 声源锚点。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_03/f20/F20Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_SWUNG_AQUEDUCT_SW1 = 1,
	C_DRY_CAISSON_WALKWAY = 2,
}

@export_enum("A_Canonical", "B_SwungAqueductSW1", "C_DryCaissonWalkway") var variant_mode: int = 0:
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
var _swing_state: int = 0
var _lift_slot: int = 1

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(28.0, 0.0, 0.0)),
		to_plan(Vector3(28.0, 0.0, 44.0)),
		to_plan(Vector3(0.0, 0.0, 44.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_SWUNG_AQUEDUCT_SW1:
			_swing_state = 1
			_lift_slot = 2
		VariantMode.C_DRY_CAISSON_WALKWAY:
			_swing_state = 0
			_lift_slot = 0
		_:
			_swing_state = 0
			_lift_slot = 1
	_build_ports_and_watertight_collars()
	_build_hydraulic_acoustic_bridge()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据平旋渡槽档位（0=SW0闭合并轨, 1=SW1旋开90°）与双船槽档位（0=L0干步廊, 1=L1标准, 2=L2高位）
## 实时刷新 6 个 LiminalPort3D 的 5 通道导通向量并返回变更列表。
func update_dynamic_conductance(swing_state: int, lift_slot: int) -> Array[Dictionary]:
	_ensure_port_cache()
	var sw := clampi(swing_state, 0, 1)
	var ls := clampi(lift_slot, 0, 2)
	_swing_state = sw
	_lift_slot = ls

	var changed: Array[Dictionary] = []
	for pid in ["F20_W_E1", "F20_E_E1", "F20_N_Em1", "F20_S_Em1", "F20_N_E0", "F20_UP_E3"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, sw, ls)
		p.dynamic_note = _state_dynamic_note(pid, sw, ls)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"swing_state": sw,
				"lift_slot": ls,
			})
	return changed

func sync_ports_for_state(swing_state: int, lift_slot: int) -> Array[Dictionary]:
	return update_dynamic_conductance(swing_state, lift_slot)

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

func _compute_conductance(port_id: String, swing_state: int, lift_slot: int) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F20 第 3 节规范值 + 渡槽旋开 SW1 / 船槽 L0-L2 动态偏移
	match port_id:
		"F20_W_E1", "F20_E_E1":
			if swing_state >= 1:
				return PackedFloat32Array([0.15, 0.95, 0.95, 0.90, 0.95])
			if lift_slot == 0:
				return PackedFloat32Array([0.92, 0.95, 0.95, 0.85, 0.45])
			return PackedFloat32Array([0.65, 0.95, 0.95, 0.90, 0.70])
		"F20_N_Em1", "F20_S_Em1":
			if swing_state >= 1:
				return PackedFloat32Array([0.75, 0.95, 0.95, 0.92, 0.20])
			if lift_slot == 0:
				return PackedFloat32Array([0.85, 0.95, 0.95, 0.82, 0.15])
			return PackedFloat32Array([0.55, 0.95, 0.95, 0.90, 0.25])
		"F20_N_E0":
			return PackedFloat32Array([0.95, 0.85, 0.80, 0.85, 0.35])
		"F20_UP_E3":
			return PackedFloat32Array([0.00, 1.00, 1.00, 0.90, 1.00])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, swing_state: int, lift_slot: int) -> String:
	var tag := "SW%d/L%d" % [swing_state, lift_slot]
	match port_id:
		"F20_W_E1", "F20_E_E1":
			return "%s | AP_Chasm(16x12) 高架平旋渡槽接口（橡胶楔形水密领圈；SW1 旋开时 nav->0.15, grav->0.95）" % tag
		"F20_N_Em1", "F20_S_Em1":
			return "%s | AP_Chasm(16x12) 低运河航道大截面（SW1 旋开时畅通下航道）" % tag
		"F20_N_E0":
			return "%s | AP_Gallery(6x4) 北侧纤道与回转控制塔口" % tag
		"F20_UP_E3":
			return "%s | AP_Shaft(16x12) 露天升船机门架顶口" % tag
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
	p.conductance = _compute_conductance(port_id, _swing_state, _lift_slot)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _swing_state, _lift_slot)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_watertight_collars() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1-2. F20_W_E1 & F20_E_E1: E2(+8m) 高架平旋渡槽接口 AP_Chasm(16x12)
	_add_liminal_port(ports_group, "F20_W_E1", "W", "E2", Vector3(0.0, 8.0, 22.0), "AP_Chasm", Vector2(16.0, 12.0), PackedStringArray(["WaterBus", "PressureBus", "ClockPulse"]))
	_build_watertight_aqueduct_collar(trans_group, "Transition_F20_W_E1", Vector3(0.6, 8.0, 22.0), 90.0, 10.0, 6.0, 1.35, true)

	_add_liminal_port(ports_group, "F20_E_E1", "E", "E2", Vector3(28.0, 8.0, 22.0), "AP_Chasm", Vector2(16.0, 12.0), PackedStringArray(["WaterBus", "PressureBus", "ClockPulse"]))
	_build_watertight_aqueduct_collar(trans_group, "Transition_F20_E_E1", Vector3(27.4, 8.0, 22.0), -90.0, 10.0, 6.0, 1.35, true)

	# 3-4. F20_N_Em1 & F20_S_Em1: E-1(-4m) 低运河航道 AP_Chasm(16x12)
	_add_liminal_port(ports_group, "F20_N_Em1", "N", "E-1", Vector3(14.0, -4.0, 0.0), "AP_Chasm", Vector2(16.0, 12.0), PackedStringArray(["WaterBus"]))
	_build_watertight_aqueduct_collar(trans_group, "Transition_F20_N_Em1", Vector3(14.0, -4.0, 0.6), 0.0, 16.0, 6.0, 1.30, false)

	_add_liminal_port(ports_group, "F20_S_Em1", "S", "E-1", Vector3(14.0, -4.0, 44.0), "AP_Chasm", Vector2(16.0, 12.0), PackedStringArray(["WaterBus"]))
	_build_watertight_aqueduct_collar(trans_group, "Transition_F20_S_Em1", Vector3(14.0, -4.0, 43.4), 180.0, 16.0, 6.0, 1.30, false)

	# 5. F20_N_E0: N / E0(0m) 纤道与控制塔口 AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F20_N_E0", "N", "E0", Vector3(3.0, 0.0, 0.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["PressureBus", "ClockPulse"]))
	_build_watertight_aqueduct_collar(trans_group, "Transition_F20_N_E0", Vector3(3.0, 0.0, 0.6), 0.0, 5.2, 4.0, 1.15, false)

	# 6. F20_UP_E3: UP / E3(+12m) 露天顶部 AP_Shaft(16x12)
	_add_liminal_port(ports_group, "F20_UP_E3", "UP", "E3", Vector3(14.0, 12.0, 22.0), "AP_Shaft", Vector2(16.0, 12.0), PackedStringArray(["PressureBus"]))
	_build_gantry_top_curb(trans_group, "Transition_F20_UP_E3", Vector3(14.0, 12.0, 22.0), 16.0, 12.0)

## 橡胶楔形水密闸门领圈 + 铸铁铰接翻板 + 白瓷水尺（局部 +Z 指向运河内）
func _build_watertight_aqueduct_collar(
	parent: Node3D,
	collar_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float,
	with_rubber_seal: bool
) -> void:
	var root := Node3D.new()
	root.name = collar_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_pier := Mats.wet_brick_pier()
	var mat_iron := Mats.asphalt_cast_iron()
	var mat_tow := Mats.granite_towpath()
	var mat_edge := Mats.pale_coping_steel_edge()
	var mat_rubber := Mats.rubber_seal_gasket()
	var mat_brass := Mats.brass_lever_and_gauge()
	var mat_gauge := Mats.porcelain_water_gauge()
	var mat_lamp := Mats.tower_gaslamp_glow()
	var mat_lime := Mats.lime_waterline_stain()

	var hw := ap_w * 0.5
	var pier_w := 1.05

	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + pier_w * 0.5)
		_add_box(root, "WetBrickPier_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.65, depth), mat_pier, Vector3.ZERO, true)
		_add_box(root, "LimeWaterline_%s" % sname, Vector3(px - side_s * 0.48, 0.75, depth * 0.44), Vector3(0.14, 0.35, 0.24), mat_lime, Vector3.ZERO, false, false)

	_add_box(root, "IronGateHeader", Vector3(0.0, ap_h + 0.32, 0.0), Vector3(ap_w + pier_w * 2.0, 0.64, depth + 0.14), mat_iron, Vector3.ZERO, true)
	_add_box(root, "GraniteSillThreshold", Vector3(0.0, -0.08, 0.0), Vector3(ap_w, 0.18, depth + 0.22), mat_tow, Vector3.ZERO, true)

	if with_rubber_seal:
		# 橡胶楔形水密闸门领圈 + 铸铁铰接翻板
		_add_box(root, "RubberWedgeSeal_L", Vector3(-hw + 0.12, ap_h * 0.5, depth * 0.42), Vector3(0.24, ap_h, 0.34), mat_rubber, Vector3.ZERO, true)
		_add_box(root, "RubberWedgeSeal_R", Vector3(hw - 0.12, ap_h * 0.5, depth * 0.42), Vector3(0.24, ap_h, 0.34), mat_rubber, Vector3.ZERO, true)
		_add_box(root, "RubberWedgeSeal_Bot", Vector3(0.0, 0.10, depth * 0.42), Vector3(ap_w, 0.22, 0.34), mat_rubber, Vector3.ZERO, true)
		_add_box(root, "CastIronHingedApron", Vector3(0.0, 0.02, depth * 0.5 + 0.48), Vector3(ap_w - 0.3, 0.10, 0.75), mat_edge, Vector3.ZERO, true)

	_add_box(root, "BrassDialFrame", Vector3(hw + 0.45, 2.2, depth * 0.56), Vector3(0.45, 1.25, 0.06), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "PorcelainWaterGauge", Vector3(hw + 0.45, 2.2, depth * 0.59), Vector3(0.32, 1.10, 0.04), mat_gauge, Vector3.ZERO, false, false)
	_add_cyl(root, "ControlTowerGasLamp", Vector3(-hw - 0.42, ap_h - 0.42, depth * 0.58), 0.16, 0.28, mat_lamp, Vector3.ZERO, 12, false)

## UP / E3(+12m) 升船机门架顶口护沿
func _build_gantry_top_curb(parent: Node3D, curb_name: String, center: Vector3, w: float, d: float) -> void:
	var root := Node3D.new()
	root.name = curb_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_iron := Mats.asphalt_cast_iron()
	var hw := w * 0.5
	var hd := d * 0.5
	_add_box(root, "GantryBeam_N", Vector3(0.0, 0.0, -hd), Vector3(w + 0.8, 0.55, 0.50), mat_iron, Vector3.ZERO, false)
	_add_box(root, "GantryBeam_S", Vector3(0.0, 0.0, hd), Vector3(w + 0.8, 0.55, 0.50), mat_iron, Vector3.ZERO, false)
	_add_box(root, "GantryBeam_W", Vector3(-hw, 0.0, 0.0), Vector3(0.50, 0.55, d), mat_iron, Vector3.ZERO, false)
	_add_box(root, "GantryBeam_E", Vector3(hw, 0.0, 0.0), Vector3(0.50, 0.55, d), mat_iron, Vector3.ZERO, false)

## 液压柱塞传导桥与水面全反射声学件
func _build_hydraulic_acoustic_bridge() -> void:
	var group := _make_group("HydraulicAcousticBridge")
	_add_cyl(group, "HydraulicRamAcousticColumn", Vector3(22.0, 2.0, 22.0), 0.42, 12.0, Mats.asphalt_cast_iron(), Vector3.ZERO, 14, false)
	_add_box(group, "LowerCanalReflectivePlane", Vector3(14.0, -2.2, 22.0), Vector3(15.2, 0.20, 42.0), Mats.canal_water(), Vector3.ZERO, false, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_SwingAqueduct"
	area.position = Vector3(14.0, 6.0, 22.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_2"
	area.reverb_bus_amount = 0.46
	area.reverb_bus_uniformity = 0.80
	area.add_to_group(&"reverb_zone")
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F20")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_2")
	area.set_meta(&"rt60_seconds", 2.4)
	area.set_meta(&"room_size", 0.68)
	area.set_meta(&"damping", 0.38)
	area.set_meta(&"wet", 0.46)
	area.set_meta(&"predelay_msec", 54.0)
	area.set_meta(&"noise_floor_dba", 41.0)
	area.set_meta(&"turntable_start_dba", 84.0)
	area.set_meta(&"guillotine_gate_dba", 89.0)

	var col := CollisionShape3D.new()
	col.name = "SwingAqueductBox"
	var box := BoxShape3D.new()
	box.size = Vector3(26.5, 20.0, 42.0)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_seal_seepage_ram_hum",
			"pos": Vector3(14.0, 4.0, 22.0),
			"role": "acoustic_ambient",
			"label": "Gate-Seal High-Pressure Seepage & Hydraulic Ram Hum (41dBA Floor)",
		},
		{
			"id": "aco_turntable_ring_start",
			"pos": Vector3(14.0, 7.6, 22.0),
			"role": "acoustic_transient",
			"label": "Swing Aqueduct Turntable Gear Start (84dBA, 4-6s Valve Pre-Warning)",
		},
		{
			"id": "aco_guillotine_gate_drop",
			"pos": Vector3(2.0, 8.2, 22.0),
			"role": "acoustic_transient",
			"label": "Watertight Guillotine End-Gate Drop Splash (89dBA, +48dB)",
		},
		{
			"id": "aco_canal_mirror_waveguide",
			"pos": Vector3(14.0, -2.0, 22.0),
			"role": "acoustic_waveguide",
			"label": "Canal Surface Mirror Reflection & Hydraulic Piston Acoustic Bridge",
		},
		{
			"id": "aco_towpath_step_contrast",
			"pos": Vector3(3.0, 0.3, 10.0),
			"role": "acoustic_contrast",
			"label": "Granite Towpath Footstep Contrast (68dBA, +27dB)",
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
