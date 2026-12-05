@tool
class_name F11AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F11 · 克罗斯内斯蒸汽泵站“铸铁大教堂”（S05-04，24x32x24m）第 08/10 声学与 8 端口复合构件：
## 1) 精确挂载 8 个 LiminalPort3D（F11_N_E0, F11_S_E0, F11_E_E1, F11_W_E1, F11_E_Em1,
##    F11_W_Em1, F11_N_E2, F11_UP_E3）+ 维多利亚铸铁涡卷拱肩板与双层钢格栅伸缩门槛（零无材质网格）。
## 2) 声学混响 Area3D（reverb_zone 组）：ReverbZone_PumpCathedral (REV_2, RT60=3.3s)
##    与 ReverbZone_WetWell（E-1 湿井混响区）。
## 3) 3D 声源锚点（摇臂低频脉动 45dBA、飞轮切风、配气阀 87dBA 换向等）。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_02/f11/F11Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_FULL_PUMP_WATER_W3 = 1,
	C_CYAN_FLAME_VALVE_BLAST = 2,
}

@export_enum("A_Canonical", "B_FullPumpWaterW3", "C_CyanFlameValveBlast") var variant_mode: int = 0:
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
var _stroke_idx: int = 0
var _water_tier: int = 1
var _valve_blasted: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(24.0, 0.0, 0.0)),
		to_plan(Vector3(24.0, 0.0, 32.0)),
		to_plan(Vector3(0.0, 0.0, 32.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_FULL_PUMP_WATER_W3:
			_stroke_idx = 3
			_water_tier = 3
			_valve_blasted = false
		VariantMode.C_CYAN_FLAME_VALVE_BLAST:
			_stroke_idx = 0
			_water_tier = 0
			_valve_blasted = true
		_:
			_stroke_idx = 1
			_water_tier = 1
			_valve_blasted = false
	_build_ports_and_victorian_spandrels()
	_build_pump_acoustic_conduits()
	_build_reverb_zones()
	_build_acoustic_anchors()

## 根据摇臂冲程档位（S0-S3）、湿井水位（W0-W3）与配气阀青焰震爆态动态刷新 8 端口导通向量
func sync_ports_for_state(stroke_idx: int, water_tier: int, valve_blasted: bool = false) -> Array[Dictionary]:
	_ensure_port_cache()
	var s := clampi(stroke_idx, 0, 3)
	var w := clampi(water_tier, 0, 3)
	_stroke_idx = s
	_water_tier = w
	_valve_blasted = valve_blasted

	var changed: Array[Dictionary] = []
	for pid in [
		"F11_N_E0", "F11_S_E0", "F11_E_E1", "F11_W_E1",
		"F11_E_Em1", "F11_W_Em1", "F11_N_E2", "F11_UP_E3",
	]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, s, w, valve_blasted)
		p.dynamic_note = _state_dynamic_note(pid, s, w, valve_blasted)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"stroke_idx": s,
				"water_tier": w,
				"valve_blasted": valve_blasted,
			})

	for t_name in ["Transition_F11_E_Em1", "Transition_F11_W_Em1"]:
		var curtain := get_node_or_null("PortTransitions/%s/WetWellFloodCurtain" % t_name)
		if curtain is Node3D:
			(curtain as Node3D).visible = (w >= 3)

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

func _compute_conductance(port_id: String, stroke_idx: int, water_tier: int, valve_blasted: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F11 第 3 节规范值 + 变体动态偏移
	match port_id:
		"F11_N_E0", "F11_S_E0":
			if valve_blasted:
				return PackedFloat32Array([0.85, 1.00, 0.72, 1.00, 0.25])
			return PackedFloat32Array([0.95, 0.90, 0.85, 0.95, 0.25])
		"F11_E_E1", "F11_W_E1":
			if stroke_idx >= 3:
				return PackedFloat32Array([0.96, 0.92, 0.88, 0.98, 0.30])
			return PackedFloat32Array([0.90, 0.90, 0.85, 0.95, 0.50])
		"F11_E_Em1", "F11_W_Em1":
			if water_tier >= 3:
				return PackedFloat32Array([0.20, 0.35, 0.25, 0.98, 0.10])
			if water_tier == 0:
				return PackedFloat32Array([0.95, 0.95, 0.78, 0.88, 0.15])
			return PackedFloat32Array([0.70, 0.95, 0.60, 0.95, 0.15])
		"F11_N_E2":
			if stroke_idx >= 3:
				return PackedFloat32Array([0.95, 0.88, 0.82, 0.92, 0.45])
			return PackedFloat32Array([0.85, 0.85, 0.75, 0.90, 0.70])
		"F11_UP_E3":
			if valve_blasted:
				return PackedFloat32Array([0.00, 1.00, 0.80, 0.95, 0.95])
			return PackedFloat32Array([0.00, 0.85, 0.95, 0.85, 0.95])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, stroke_idx: int, water_tier: int, valve_blasted: bool) -> String:
	var tag := "S%d/W%d%s" % [stroke_idx, water_tier, "/CYAN_BLAST" if valve_blasted else ""]
	match port_id:
		"F11_N_E0", "F11_S_E0":
			return "%s | AP_Nave(12x8) 维多利亚铸铁涡卷拱肩板+双层花纹钢格栅伸缩门槛" % tag
		"F11_E_E1", "F11_W_E1":
			return "%s | AP_Gallery(6x4) E1 彩绘铸铁花廊与摇臂通廊口" % tag
		"F11_E_Em1", "F11_W_Em1":
			return "%s | AP_Gallery(6x4) E-1 砖拱湿井暗渠（直连 F04，W0 露底密道/W3 淹没）" % tag
		"F11_N_E2":
			return "%s | AP_Door(2.4x3.2) E2 高廊蒸汽集箱检修门" % tag
		"F11_UP_E3":
			return "%s | AP_Oculus(12x8) 八角铸铁中庭采光气楼口" % tag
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
	p.conductance = _compute_conductance(port_id, _stroke_idx, _water_tier, _valve_blasted)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _stroke_idx, _water_tier, _valve_blasted)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_victorian_spandrels() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1-2. F11_N_E0 & F11_S_E0: AP_Nave(12x8)
	_add_liminal_port(ports_group, "F11_N_E0", "N", "E0", Vector3(12.0, 0.0, 0.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "PressureBus", "ClockPulse"]))
	_build_victorian_iron_portal(trans_group, "Transition_F11_N_E0", Vector3(12.0, 0.0, 0.5), 0.0, 12.0, 8.0, 1.25, false)

	_add_liminal_port(ports_group, "F11_S_E0", "S", "E0", Vector3(12.0, 0.0, 32.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "PressureBus", "ClockPulse"]))
	_build_victorian_iron_portal(trans_group, "Transition_F11_S_E0", Vector3(12.0, 0.0, 31.5), 180.0, 12.0, 8.0, 1.25, false)

	# 3-4. F11_E_E1 & F11_W_E1: AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F11_E_E1", "E", "E1", Vector3(24.0, 4.0, 16.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_victorian_iron_portal(trans_group, "Transition_F11_E_E1", Vector3(23.5, 4.0, 16.0), -90.0, 6.0, 4.0, 1.15, false)

	_add_liminal_port(ports_group, "F11_W_E1", "W", "E1", Vector3(0.0, 4.0, 16.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_victorian_iron_portal(trans_group, "Transition_F11_W_E1", Vector3(0.5, 4.0, 16.0), 90.0, 6.0, 4.0, 1.15, false)

	# 5-6. F11_E_Em1 & F11_W_Em1: E-1 湿井暗渠 AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F11_E_Em1", "E", "E-1", Vector3(24.0, -4.0, 16.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["WaterBus"]))
	_build_victorian_iron_portal(trans_group, "Transition_F11_E_Em1", Vector3(23.5, -4.0, 16.0), -90.0, 6.0, 4.0, 1.15, true)

	_add_liminal_port(ports_group, "F11_W_Em1", "W", "E-1", Vector3(0.0, -4.0, 16.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["WaterBus"]))
	_build_victorian_iron_portal(trans_group, "Transition_F11_W_Em1", Vector3(0.5, -4.0, 16.0), 90.0, 6.0, 4.0, 1.15, true)

	# 7. F11_N_E2: N / E2 / AP_Door(2.4x3.2)
	_add_liminal_port(ports_group, "F11_N_E2", "N", "E2", Vector3(12.0, 8.0, 0.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["PressureBus", "ClockPulse"]))
	_build_victorian_iron_portal(trans_group, "Transition_F11_N_E2", Vector3(12.0, 8.0, 0.5), 0.0, 2.4, 3.2, 1.05, false)

	# 8. F11_UP_E3: UP / 18.6m 八角天窗 AP_Oculus(12x8)
	_add_liminal_port(ports_group, "F11_UP_E3", "UP", "E3", Vector3(12.0, 18.6, 16.0), "AP_Oculus", Vector2(12.0, 8.0), PackedStringArray(["PressureBus"]))
	_build_clerestory_oculus_frame(trans_group, "Transition_F11_UP_E3", Vector3(12.0, 18.6, 16.0), 12.0, 8.0)

## 维多利亚铸铁涡卷拱肩板 + 双层花纹钢格栅伸缩门槛 + 搪瓷水位气压表
func _build_victorian_iron_portal(
	parent: Node3D,
	portal_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float,
	is_wet_well: bool
) -> void:
	var root := Node3D.new()
	root.name = portal_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_brick := Mats.dark_brick_well() if is_wet_well else Mats.red_brick_wall()
	var mat_green := Mats.victorian_green_iron()
	var mat_ochre := Mats.ochre_red_iron()
	var mat_grate := Mats.terrazzo_grating_floor()
	var mat_steel := Mats.machined_bright_steel()
	var mat_brass := Mats.brass_valve_enamel()
	var mat_gauge := Mats.enamel_gauge()
	var mat_lamp := Mats.cyan_flame_glow() if _valve_blasted else Mats.gaslight_warm_glow()

	var hw := ap_w * 0.5
	var pier_w := 0.85

	# 1) 红砖/暗砖承重门垛 + 维多利亚绿/赭红铸铁立柱与涡卷拱肩板
	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + pier_w * 0.5)
		_add_box(root, "BrickPier_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.70, depth), mat_brick, Vector3.ZERO, true)
		_add_cyl(root, "VictorianIronCol_%s" % sname, Vector3(side_s * (hw - 0.14), ap_h * 0.5, depth * 0.38), 0.18, ap_h, mat_green, Vector3.ZERO, 14, true)
		_add_box(root, "ScrollSpandrel_%s" % sname, Vector3(side_s * (hw - 0.55), ap_h - 0.55, depth * 0.36), Vector3(0.95, 0.95, 0.22), mat_ochre, Vector3(0.0, 0.0, side_s * 45.0), false)

	# 2) 铸铁彩绘门楣 + 搪瓷水位气压表 + 煤气壁灯/青焰灯
	_add_box(root, "VictorianIronHeader", Vector3(0.0, ap_h + 0.35, 0.0), Vector3(ap_w + pier_w * 2.0, 0.70, depth + 0.14), mat_green, Vector3.ZERO, true)
	_add_box(root, "BrassGaugeBezel", Vector3(0.0, ap_h + 0.35, depth * 0.58), Vector3(1.50, 0.40, 0.06), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "EnamelPressureGauge", Vector3(0.0, ap_h + 0.35, depth * 0.61), Vector3(1.36, 0.28, 0.04), mat_gauge, Vector3.ZERO, false, false)
	_add_cyl(root, "PortalGasLamp", Vector3(hw - 0.45, ap_h - 0.35, depth * 0.56), 0.15, 0.26, mat_lamp, Vector3.ZERO, 12, false)

	# 3) 双层花纹钢格栅伸缩门槛
	_add_box(root, "GratingExpansionSill_Base", Vector3(0.0, -0.10, 0.0), Vector3(ap_w, 0.20, depth + 0.22), mat_grate, Vector3.ZERO, true)
	_add_box(root, "GratingExpansionSill_Lip", Vector3(0.0, 0.01, depth * 0.5 + 0.24), Vector3(ap_w - 0.2, 0.08, 0.42), mat_steel, Vector3.ZERO, true)

	if is_wet_well:
		var flood := _add_box(root, "WetWellFloodCurtain", Vector3(0.0, 1.40, 0.15), Vector3(ap_w - 0.3, 2.70, 0.45), Mats.pump_well_water(), Vector3.ZERO, false, false)
		flood.visible = (_water_tier >= 3)

## UP / 八角中庭 12x8m 采光气楼框
func _build_clerestory_oculus_frame(parent: Node3D, frame_name: String, center: Vector3, w: float, d: float) -> void:
	var root := Node3D.new()
	root.name = frame_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_green := Mats.victorian_green_iron()
	var mat_ochre := Mats.ochre_red_iron()
	var hw := w * 0.5
	var hd := d * 0.5
	_add_box(root, "OculusBeam_N", Vector3(0.0, 0.0, -hd), Vector3(w + 0.8, 0.70, 0.55), mat_green, Vector3.ZERO, true)
	_add_box(root, "OculusBeam_S", Vector3(0.0, 0.0, hd), Vector3(w + 0.8, 0.70, 0.55), mat_green, Vector3.ZERO, true)
	_add_box(root, "OculusBeam_W", Vector3(-hw, 0.0, 0.0), Vector3(0.55, 0.70, d), mat_green, Vector3.ZERO, true)
	_add_box(root, "OculusBeam_E", Vector3(hw, 0.0, 0.0), Vector3(0.55, 0.70, d), mat_green, Vector3.ZERO, true)
	_add_box(root, "OculusCrossRib", Vector3(0.0, 0.0, 0.0), Vector3(0.45, 0.70, d), mat_ochre, Vector3.ZERO, false)

## 红铜/青铜双色明管（结构声波导，将底层闸阀震颤秒级传至顶层）
func _build_pump_acoustic_conduits() -> void:
	var group := _make_group("PumpAcousticConduits")
	var mat_copper := Mats.copper_pipe()
	var mat_bronze := Mats.bronze_pipe()
	_add_cyl(group, "CopperSteamRiser_W", Vector3(4.2, 6.0, 16.0), 0.22, 20.0, mat_copper, Vector3.ZERO, 12, false)
	_add_cyl(group, "BronzeWaterRiser_E", Vector3(19.8, 6.0, 16.0), 0.22, 20.0, mat_bronze, Vector3.ZERO, 12, false)

func _build_reverb_zones() -> void:
	# 1) 铸铁大教堂主泵厅 REV_2 混响区：RT60=3.3s, room_size=0.80, damping=0.25, wet=0.52, predelay_msec=82.0
	var hall := Area3D.new()
	hall.name = "ReverbZone_PumpCathedral"
	hall.position = Vector3(12.0, 9.0, 16.0)
	hall.monitoring = true
	hall.monitorable = false
	hall.reverb_bus_enabled = true
	hall.reverb_bus_name = &"REV_2"
	hall.reverb_bus_amount = 0.52
	hall.reverb_bus_uniformity = 0.86
	hall.add_to_group(&"reverb_zone")
	hall.set_meta(GENERATED_META, true)
	hall.set_meta(&"structure_id", "F11")
	hall.set_meta(&"variant_mode", variant_mode)
	hall.set_meta(&"reverb_tier", "REV_2")
	hall.set_meta(&"rt60_seconds", 3.3)
	hall.set_meta(&"room_size", 0.80)
	hall.set_meta(&"damping", 0.25)
	hall.set_meta(&"wet", 0.52)
	hall.set_meta(&"predelay_msec", 82.0)
	hall.set_meta(&"noise_floor_dba", 46.0)

	var hall_col := CollisionShape3D.new()
	hall_col.name = "PumpCathedralBox"
	var hall_box := BoxShape3D.new()
	hall_box.size = Vector3(22.0, 20.0, 30.0)
	hall_col.shape = hall_box
	hall_col.set_meta(GENERATED_META, true)
	hall.add_child(hall_col)
	add_child(hall)

	# 2) E-1 地下砖拱湿井混响区
	var well := Area3D.new()
	well.name = "ReverbZone_WetWell"
	well.position = Vector3(12.0, -2.5, 16.0)
	well.monitoring = true
	well.monitorable = false
	well.reverb_bus_enabled = true
	well.reverb_bus_name = &"REV_2"
	well.reverb_bus_amount = 0.58
	well.reverb_bus_uniformity = 0.82
	well.add_to_group(&"reverb_zone")
	well.set_meta(GENERATED_META, true)
	well.set_meta(&"structure_id", "F11")
	well.set_meta(&"variant_mode", variant_mode)
	well.set_meta(&"reverb_tier", "REV_2_WETWELL")
	well.set_meta(&"rt60_seconds", 2.9)

	var well_col := CollisionShape3D.new()
	well_col.name = "WetWellBox"
	var well_box := BoxShape3D.new()
	well_box.size = Vector3(22.0, 4.0, 28.0)
	well_col.shape = well_box
	well_col.set_meta(GENERATED_META, true)
	well.add_child(well_col)
	add_child(well)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_beam_lf_pulse",
			"pos": Vector3(12.0, 10.0, 16.0),
			"role": "acoustic_ambient",
			"label": "Cast-Iron Beam Engine LF Pulse (38-160Hz, 45dBA)",
		},
		{
			"id": "aco_flywheel_wind_cut",
			"pos": Vector3(12.0, 3.0, 16.0),
			"role": "acoustic_ambient",
			"label": "Flywheel Wind-Cut & Combined Floor Noise (46dBA)",
		},
		{
			"id": "aco_valve_gear_reversal",
			"pos": Vector3(8.0, 4.2, 16.0),
			"role": "acoustic_transient",
			"label": "Steam Valve-Gear Reversal Impact (87dBA, +41dB Rhythm Mask)",
		},
		{
			"id": "aco_overpressure_steam_vent",
			"pos": Vector3(19.8, 12.0, 16.0),
			"role": "acoustic_waveguide",
			"label": "Overpressure Steam Vent (92dBA) & Column Structure-Borne Surge Alert",
		},
		{
			"id": "aco_grating_cleat_hf",
			"pos": Vector3(4.0, 4.3, 12.0),
			"role": "acoustic_contrast",
			"label": "Cast-Iron Grating Footstep HF Bleed (2.5-6kHz, 73dBA, +27dB)",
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
