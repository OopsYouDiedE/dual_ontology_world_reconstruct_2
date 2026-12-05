@tool
class_name F10AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F10 · 哥特中殿三叶拱暗廊与高窗检修道（S04-01，36x24x20m）第 08/10 声学与 7 端口复合构件：
## 1) 精确挂载 7 个 LiminalPort3D（F10_W_E0, F10_E_E0, F10_N_E1, F10_S_E1, F10_N_E2,
##    F10_S_E2, F10_W_Em1）+ 1.2m 束柱尖券端墙墩与三叶拱石过梁深套实体几何（零无材质网格）。
## 2) 声学混响 Area3D（reverb_zone 组）：ReverbZone_GothicNave (REV_3, RT60=5.4s)
##    与 ReverbZone_TriforiumCoupled（暗廊窄腔耦合波导区）。
## 3) 3D 声源锚点（高窗铅条风震 33dBA、管风琴风箱残漏、悬垂香炉等）。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_02/f10/F10Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_ORGAN_PRESSURE_BAY_ADVANCE = 1,
	C_HOURLY_TRACERY_RIFT = 2,
}

@export_enum("A_Canonical", "B_OrganPressureBayAdvance", "C_HourlyTraceryRift") var variant_mode: int = 0:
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
var _bay_idx: int = 0
var _tracery_rift_open: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(36.0, 0.0, 0.0)),
		to_plan(Vector3(36.0, 0.0, 20.0)),
		to_plan(Vector3(0.0, 0.0, 20.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_ORGAN_PRESSURE_BAY_ADVANCE:
			_bay_idx = 2
			_tracery_rift_open = false
		VariantMode.C_HOURLY_TRACERY_RIFT:
			_bay_idx = 3
			_tracery_rift_open = true
		_:
			_bay_idx = 0
			_tracery_rift_open = false
	_build_ports_and_gothic_transitions()
	_build_nave_acoustic_hardware()
	_build_reverb_zones()
	_build_acoustic_anchors()

## 根据高窗吊篮桥档位（Bay0-Bay3）与整点花窗裂隙态刷新 7 端口 5 通道导通向量
func sync_ports_for_state(bay_idx: int, tracery_rift_open: bool = false) -> Array[Dictionary]:
	_ensure_port_cache()
	var b := clampi(bay_idx, 0, 3)
	_bay_idx = b
	_tracery_rift_open = tracery_rift_open

	var changed: Array[Dictionary] = []
	for pid in ["F10_W_E0", "F10_E_E0", "F10_N_E1", "F10_S_E1", "F10_N_E2", "F10_S_E2", "F10_W_Em1"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, b, tracery_rift_open)
		p.dynamic_note = _state_dynamic_note(pid, b, tracery_rift_open)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"bay_idx": b,
				"tracery_rift_open": tracery_rift_open,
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

func _compute_conductance(port_id: String, bay_idx: int, tracery_rift_open: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F10 第 3 节规范值 + 变体动态偏移
	match port_id:
		"F10_W_E0", "F10_E_E0":
			return PackedFloat32Array([1.00, 0.95, 1.00, 1.00, 0.05])
		"F10_N_E1", "F10_S_E1":
			if tracery_rift_open:
				return PackedFloat32Array([0.95, 0.80, 0.65, 0.90, 0.30])
			return PackedFloat32Array([0.90, 0.65, 0.45, 0.80, 0.30])
		"F10_N_E2", "F10_S_E2":
			if tracery_rift_open:
				return PackedFloat32Array([0.92, 0.92, 0.88, 0.95, 0.50])
			if bay_idx >= 2:
				return PackedFloat32Array([0.90, 0.85, 0.78, 0.88, 0.45])
			return PackedFloat32Array([0.75, 0.80, 0.70, 0.85, 0.65])
		"F10_W_Em1":
			return PackedFloat32Array([1.00, 0.70, 0.50, 0.85, 0.00])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, bay_idx: int, tracery_rift_open: bool) -> String:
	var tag := "Bay%d/%s" % [bay_idx, "TRACERY_RIFT" if tracery_rift_open else "CANONICAL"]
	match port_id:
		"F10_W_E0", "F10_E_E0":
			return "%s | AP_Chasm(16x12) 1.2m 束柱尖券端墙墩（尖拱转矩形大截面）" % tag
		"F10_N_E1", "F10_S_E1":
			return "%s | AP_Door(2.4x3.2) 三叶拱石过梁深套（侧廊入口）" % tag
		"F10_N_E2", "F10_S_E2":
			return "%s | AP_Door(2.4x3.2) 三叶拱暗廊气动石闸门（直连 F14 飞扶壁）" % tag
		"F10_W_Em1":
			return "%s | AP_Gallery(6x4) 底层墓室柱底声波导暗廊" % tag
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
	radial_segments: int = 16,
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
	p.conductance = _compute_conductance(port_id, _bay_idx, _tracery_rift_open)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _bay_idx, _tracery_rift_open)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_gothic_transitions() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1. F10_W_E0 & F10_E_E0: W,E / E0 / AP_Chasm(16x12)
	_add_liminal_port(ports_group, "F10_W_E0", "W", "E0", Vector3(0.0, 0.0, 10.0), "AP_Chasm", Vector2(16.0, 12.0), PackedStringArray(["PressureBus", "OpticPulse", "WaterBus"]))
	_build_clustered_pier_arch_portal(trans_group, "Transition_F10_W_E0", Vector3(0.6, 0.0, 10.0), 90.0, 16.0, 12.0, 1.20)

	_add_liminal_port(ports_group, "F10_E_E0", "E", "E0", Vector3(36.0, 0.0, 10.0), "AP_Chasm", Vector2(16.0, 12.0), PackedStringArray(["PressureBus", "OpticPulse", "WaterBus"]))
	_build_clustered_pier_arch_portal(trans_group, "Transition_F10_E_E0", Vector3(35.4, 0.0, 10.0), -90.0, 16.0, 12.0, 1.20)

	# 2. F10_N_E1 & F10_S_E1: N,S / E1(+4m) / AP_Door(2.4x3.2)
	_add_liminal_port(ports_group, "F10_N_E1", "N", "E1", Vector3(18.0, 4.0, 0.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["PressureBus", "OpticPulse"]))
	_build_trefoil_lintel_door(trans_group, "Transition_F10_N_E1", Vector3(18.0, 4.0, 0.6), 0.0, 2.4, 3.2, 1.10)

	_add_liminal_port(ports_group, "F10_S_E1", "S", "E1", Vector3(18.0, 4.0, 20.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["PressureBus", "OpticPulse"]))
	_build_trefoil_lintel_door(trans_group, "Transition_F10_S_E1", Vector3(18.0, 4.0, 19.4), 180.0, 2.4, 3.2, 1.10)

	# 3. F10_N_E2 & F10_S_E2: N,S / E2(+8m) / AP_Door(2.4x3.2) — 直连 F14 飞扶壁
	_add_liminal_port(ports_group, "F10_N_E2", "N", "E2", Vector3(18.0, 8.0, 0.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["WaterBus", "PressureBus", "OpticPulse"]))
	_build_trefoil_lintel_door(trans_group, "Transition_F10_N_E2", Vector3(18.0, 8.0, 0.6), 0.0, 2.4, 3.2, 1.10)

	_add_liminal_port(ports_group, "F10_S_E2", "S", "E2", Vector3(18.0, 8.0, 20.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["WaterBus", "PressureBus", "OpticPulse"]))
	_build_trefoil_lintel_door(trans_group, "Transition_F10_S_E2", Vector3(18.0, 8.0, 19.4), 180.0, 2.4, 3.2, 1.10)

	# 4. F10_W_Em1: W / E-1(-4m) / AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F10_W_Em1", "W", "E-1", Vector3(0.0, -4.0, 10.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_trefoil_lintel_door(trans_group, "Transition_F10_W_Em1", Vector3(0.6, -4.0, 10.0), 90.0, 6.0, 4.0, 1.20)

## 1.2m 纵深束柱尖券端墙墩（尖拱转矩形 AP_Chasm 16x12，局部 +Z 指向中殿内）
func _build_clustered_pier_arch_portal(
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

	var mat_stone := Mats.warm_gray_limestone()
	var mat_coping := Mats.honed_white_coping()
	var mat_iron := Mats.forged_iron_rod()
	var mat_glass := Mats.stained_glass_moon()
	var mat_pipe := Mats.pewter_organ_pipe()

	var hw := ap_w * 0.5
	var pier_w := 1.10

	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + pier_w * 0.5)
		_add_box(root, "ClusteredPier_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 1.2, depth), mat_stone, Vector3.ZERO, true)
		_add_cyl(root, "EngagedShaftIn_%s" % sname, Vector3(px - side_s * 0.45, ap_h * 0.5, depth * 0.42), 0.24, ap_h, mat_coping, Vector3.ZERO, 12, true)
		_add_cyl(root, "OrganWindPipe_%s" % sname, Vector3(px - side_s * 0.15, ap_h * 0.5, depth * 0.58), 0.14, ap_h * 0.9, mat_pipe, Vector3.ZERO, 12, false)

	# 尖券斜肋过梁 + 锻铁拉杆 + 彩窗眉带
	_add_box(root, "PointedArchLintel_L", Vector3(-hw * 0.48, ap_h + 0.55, 0.0), Vector3(hw * 1.12, 0.72, depth + 0.12), mat_stone, Vector3(0.0, 0.0, 16.0), true)
	_add_box(root, "PointedArchLintel_R", Vector3(hw * 0.48, ap_h + 0.55, 0.0), Vector3(hw * 1.12, 0.72, depth + 0.12), mat_stone, Vector3(0.0, 0.0, -16.0), true)
	_add_cyl(root, "ForgedIronTieRod", Vector3(0.0, ap_h - 0.35, 0.0), 0.08, ap_w + 0.6, mat_iron, Vector3(0.0, 0.0, 90.0), 10, false)
	_add_box(root, "ClerestoryMoonTransom", Vector3(0.0, ap_h + 0.15, depth * 0.25), Vector3(ap_w * 0.65, 0.85, 0.10), mat_glass, Vector3.ZERO, false, false)
	_add_box(root, "HonedWhiteThreshold", Vector3(0.0, -0.08, 0.0), Vector3(ap_w, 0.16, depth + 0.18), mat_coping, Vector3.ZERO, true)

## 三叶拱石过梁深套（E1/E2 侧门与 E-1 墓室暗廊）
func _build_trefoil_lintel_door(
	parent: Node3D,
	door_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float
) -> void:
	var root := Node3D.new()
	root.name = door_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_stone := Mats.warm_gray_limestone()
	var mat_coping := Mats.honed_white_coping()
	var mat_brass := Mats.brass_bell_winch()
	var mat_lantern := Mats.lantern_amber_glow()

	var hw := ap_w * 0.5
	var jamb_w := 0.68
	_add_box(root, "TrefoilJamb_L", Vector3(-hw - jamb_w * 0.5, ap_h * 0.5, 0.0), Vector3(jamb_w, ap_h + 0.65, depth), mat_stone, Vector3.ZERO, true)
	_add_box(root, "TrefoilJamb_R", Vector3(hw + jamb_w * 0.5, ap_h * 0.5, 0.0), Vector3(jamb_w, ap_h + 0.65, depth), mat_stone, Vector3.ZERO, true)
	_add_box(root, "TrefoilLintel", Vector3(0.0, ap_h + 0.34, 0.0), Vector3(ap_w + jamb_w * 2.0, 0.68, depth + 0.14), mat_stone, Vector3.ZERO, true)
	# 三叶拱石花饰凸叶
	_add_box(root, "TrefoilCusp_L", Vector3(-hw * 0.55, ap_h - 0.18, depth * 0.36), Vector3(0.42, 0.42, 0.28), mat_coping, Vector3(0.0, 0.0, 45.0), false)
	_add_box(root, "TrefoilCusp_R", Vector3(hw * 0.55, ap_h - 0.18, depth * 0.36), Vector3(0.42, 0.42, 0.28), mat_coping, Vector3(0.0, 0.0, 45.0), false)
	_add_box(root, "TrefoilThreshold", Vector3(0.0, -0.07, 0.0), Vector3(ap_w, 0.16, depth + 0.16), mat_coping, Vector3.ZERO, true)
	_add_cyl(root, "BrassWinchRing", Vector3(hw + 0.35, 1.55, depth * 0.55), 0.16, 0.18, mat_brass, Vector3(90.0, 0.0, 0.0), 12, false)
	_add_cyl(root, "TriforiumLantern", Vector3(0.0, ap_h + 0.34, depth * 0.62), 0.14, 0.26, mat_lantern, Vector3.ZERO, 12, false)

## 悬垂香炉与管风琴锡铅风管声学实体件
func _build_nave_acoustic_hardware() -> void:
	var group := _make_group("NaveAcousticHardware")
	var mat_iron := Mats.forged_iron_rod()
	var mat_brass := Mats.brass_bell_winch()
	var mat_copper := Mats.red_copper_weight()
	var mat_pipe := Mats.pewter_organ_pipe()

	# 中殿悬垂巨型黄铜香炉（84dBA 撞击瞬态源）
	_add_cyl(group, "CenserChain", Vector3(18.0, 12.5, 10.0), 0.05, 17.0, mat_iron, Vector3.ZERO, 10, false)
	_add_cyl(group, "HangingBrassCenser", Vector3(18.0, 3.8, 10.0), 0.52, 0.85, mat_brass, Vector3.ZERO, 16, true)
	# 管风琴锡铅低音风管束与红铜配重球
	for i in range(4):
		var px := 6.0 + float(i) * 8.0
		_add_cyl(group, "OrganPipeCluster_%d" % i, Vector3(px, 14.0, 4.8), 0.22, 10.0, mat_pipe, Vector3.ZERO, 12, false)
		_add_cyl(group, "CopperCounterweight_%d" % i, Vector3(px, 16.5, 15.2), 0.36, 0.72, mat_copper, Vector3.ZERO, 14, false)

func _build_reverb_zones() -> void:
	# 1) 哥特中殿巨厅 REV_3 混响区：RT60=5.4s, room_size=0.96, damping=0.26, wet=0.65, predelay_msec=135.0
	var nave := Area3D.new()
	nave.name = "ReverbZone_GothicNave"
	nave.position = Vector3(18.0, 11.0, 10.0)
	nave.monitoring = true
	nave.monitorable = false
	nave.reverb_bus_enabled = true
	nave.reverb_bus_name = &"REV_3"
	nave.reverb_bus_amount = 0.65
	nave.reverb_bus_uniformity = 0.92
	nave.add_to_group(&"reverb_zone")
	nave.set_meta(GENERATED_META, true)
	nave.set_meta(&"structure_id", "F10")
	nave.set_meta(&"variant_mode", variant_mode)
	nave.set_meta(&"reverb_tier", "REV_3")
	nave.set_meta(&"rt60_seconds", 5.4)
	nave.set_meta(&"room_size", 0.96)
	nave.set_meta(&"damping", 0.26)
	nave.set_meta(&"wet", 0.65)
	nave.set_meta(&"predelay_msec", 135.0)
	nave.set_meta(&"noise_floor_dba", 33.0)

	var nave_col := CollisionShape3D.new()
	nave_col.name = "GothicNaveBox"
	var nave_box := BoxShape3D.new()
	nave_box.size = Vector3(34.0, 22.0, 10.0)
	nave_col.shape = nave_box
	nave_col.set_meta(GENERATED_META, true)
	nave.add_child(nave_col)
	add_child(nave)

	# 2) 三叶拱暗廊窄腔耦合波导区（南北双条 E2 暗廊耦合至 5.4s 中殿）
	var trif := Area3D.new()
	trif.name = "ReverbZone_TriforiumCoupled"
	trif.position = Vector3(18.0, 9.8, 10.0)
	trif.monitoring = true
	trif.monitorable = false
	trif.reverb_bus_enabled = true
	trif.reverb_bus_name = &"REV_2"
	trif.reverb_bus_amount = 0.52
	trif.reverb_bus_uniformity = 0.84
	trif.add_to_group(&"reverb_zone")
	trif.set_meta(GENERATED_META, true)
	trif.set_meta(&"structure_id", "F10")
	trif.set_meta(&"variant_mode", variant_mode)
	trif.set_meta(&"reverb_tier", "REV_2_COUPLED")
	trif.set_meta(&"rt60_seconds", 3.6)
	trif.set_meta(&"coupled_target", "ReverbZone_GothicNave")

	var col_n := CollisionShape3D.new()
	col_n.name = "TriforiumBox_N"
	col_n.position = Vector3(0.0, 0.0, -7.8)
	var box_n := BoxShape3D.new()
	box_n.size = Vector3(34.0, 3.6, 3.2)
	col_n.shape = box_n
	col_n.set_meta(GENERATED_META, true)
	trif.add_child(col_n)

	var col_s := CollisionShape3D.new()
	col_s.name = "TriforiumBox_S"
	col_s.position = Vector3(0.0, 0.0, 7.8)
	var box_s := BoxShape3D.new()
	box_s.size = Vector3(34.0, 3.6, 3.2)
	col_s.shape = box_s
	col_s.set_meta(GENERATED_META, true)
	trif.add_child(col_s)
	add_child(trif)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_clerestory_lead_wind",
			"pos": Vector3(18.0, 15.5, 4.5),
			"role": "acoustic_ambient",
			"label": "Clerestory Lead-Came Wind Vibration (33dBA Floor)",
		},
		{
			"id": "aco_organ_bellows_leak",
			"pos": Vector3(6.0, 10.0, 4.8),
			"role": "acoustic_ambient",
			"label": "Organ Bellows Residual Air Leak & Bass Pipe Pre-Warning",
		},
		{
			"id": "aco_hanging_censer",
			"pos": Vector3(18.0, 3.8, 10.0),
			"role": "acoustic_transient",
			"label": "Hanging Brass Censer Impact Transient (84dBA, +51dB)",
		},
		{
			"id": "aco_triforium_coupled_waveguide",
			"pos": Vector3(18.0, 9.6, 2.2),
			"role": "acoustic_waveguide",
			"label": "Triforium Narrow-Cavity to 5.4s Nave Coupled Waveguide",
		},
		{
			"id": "aco_crypt_pillar_rumble",
			"pos": Vector3(10.0, -2.5, 10.0),
			"role": "acoustic_waveguide",
			"label": "Crypt & West Portal LF Rumble Upward Pillar Waveguide (45-150Hz)",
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
