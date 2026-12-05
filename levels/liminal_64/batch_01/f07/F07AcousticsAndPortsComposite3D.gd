@tool
class_name F07AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F07 · 单跨拱棚站台与下沉轨槽（S01-01，巴黎奥赛，32x24x48m）第 08/10 声学与 7 端口复合构件：
## 1) 7 个 3D 开放截面 LiminalPort3D（F07_E_E0, F07_W_E0, F07_N_E0, F07_S_E0,
##    F07_N_E1, F07_S_E1, F07_UP_E2）+ 三铰拱幕帘柱墩、玻璃百叶裙板与挡车器过渡件实体几何（零占位）。
## 2) 公开方法 sync_ports_for_state(slot_idx: int, flooded: bool) -> Array[Dictionary]
##    随平移渡桥档位 B0-B2 与轨槽干湿双态动态刷新 7 端口导通向量并返回变更列表。
## 3) 真实 Area3D 声学混响区（ReverbZone_REV3, RT60=4.8s）+ 钢轨固体高频传声与抛物面拱聚焦锚点。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_01/f07/F07Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_FLOODED_TROUGH_BARGE = 1,
	C_OPTIC_LOCK_MAINTENANCE = 2,
}

@export_enum("A_Canonical", "B_FloodedTroughBarge", "C_OpticLockMaintenance") var variant_mode: int = 0:
	set(v):
		if variant_mode == v:
			return
		variant_mode = v
		shape_changed()
		if is_inside_tree():
			rebuild()

@export var build_collision: bool = true:
	set(v):
		if build_collision == v:
			return
		build_collision = v
		shape_changed()
		if is_inside_tree():
			rebuild()

var _port_nodes: Dictionary = {}
var _slot_idx: int = 0
var _flooded: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(32.0, 0.0, 0.0)),
		to_plan(Vector3(32.0, 0.0, 48.0)),
		to_plan(Vector3(0.0, 0.0, 48.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_FLOODED_TROUGH_BARGE:
			_slot_idx = 1
			_flooded = true
		VariantMode.C_OPTIC_LOCK_MAINTENANCE:
			_slot_idx = 1
			_flooded = false
		_:
			_slot_idx = 0
			_flooded = false
	_build_ports_and_arch_curtains()
	_build_rail_acoustic_waveguides()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据平移渡桥档位（0=B0西, 1=B1中, 2=B2东）与轨槽充水态动态更新 7 个 LiminalPort3D.conductance，
## 返回发生变化的端口字典列表：
## [{"port_id": String, "conductance": PackedFloat32Array, "previous_conductance": PackedFloat32Array, "slot_idx": int, "flooded": bool}]
func sync_ports_for_state(slot_idx: int, flooded: bool) -> Array[Dictionary]:
	_ensure_port_cache()
	var s := clampi(slot_idx, 0, 2)
	_slot_idx = s
	_flooded = flooded

	var changed: Array[Dictionary] = []
	for pid in ["F07_E_E0", "F07_W_E0", "F07_N_E0", "F07_S_E0", "F07_N_E1", "F07_S_E1", "F07_UP_E2"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, s, flooded)
		p.dynamic_note = _state_dynamic_note(pid, s, flooded)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"slot_idx": s,
				"flooded": flooded,
			})

	for t_name in ["Transition_F07_N_E0", "Transition_F07_S_E0"]:
		var curtain := get_node_or_null("PortTransitions/%s/FloodedTroughCurtain" % t_name)
		if curtain is Node3D:
			(curtain as Node3D).visible = flooded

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

func _compute_conductance(port_id: String, slot_idx: int, flooded: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F07 第 3 节标准值 + 渡桥档位 B0-B2 / 满水驳船偏移
	match port_id:
		"F07_E_E0", "F07_W_E0":
			if flooded:
				return PackedFloat32Array([0.60, 0.95, 1.00, 0.98, 0.15])
			if slot_idx == 1:
				return PackedFloat32Array([0.92, 1.00, 1.00, 0.95, 0.25])
			if slot_idx == 2:
				return PackedFloat32Array([0.88, 1.00, 1.00, 0.95, 0.35])
			return PackedFloat32Array([0.85, 1.00, 1.00, 0.95, 0.40])
		"F07_N_E0", "F07_S_E0":
			if flooded:
				return PackedFloat32Array([0.55, 0.75, 0.85, 0.92, 0.05])
			return PackedFloat32Array([1.00, 0.90, 0.90, 0.85, 0.00])
		"F07_N_E1", "F07_S_E1":
			if slot_idx == 1 and not flooded:
				return PackedFloat32Array([1.00, 0.85, 0.95, 0.90, 0.30])
			if flooded:
				return PackedFloat32Array([0.95, 0.85, 0.95, 0.94, 0.45])
			return PackedFloat32Array([1.00, 0.85, 0.95, 0.90, 0.55])
		"F07_UP_E2":
			if flooded:
				return PackedFloat32Array([0.00, 0.95, 0.90, 0.86, 0.90])
			return PackedFloat32Array([0.00, 0.95, 0.95, 0.80, 0.90])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, slot_idx: int, flooded: bool) -> String:
	var tag := "B%d/%s" % [slot_idx, "FLOODED_W3_BARGE" if flooded else "DRY_TRACK"]
	match port_id:
		"F07_E_E0", "F07_W_E0":
			return "%s | AP_Chasm(24x12) 站台与下沉轨槽开放截面；三铰拱幕帘柱墩+玻璃百叶裙板" % tag
		"F07_N_E0", "F07_S_E0":
			return "%s | AP_Nave(12x8) 端头轨道与挡车器封堵过渡件+暗渠盖板" % tag
		"F07_N_E1", "F07_S_E1":
			return "%s | AP_Gallery(6x4) E1 跨轨天桥与高廊衔接口" % tag
		"F07_UP_E2":
			return "%s | AP_Oculus(20x6) 三铰拱顶通长玻璃天窗缝" % tag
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
	p.conductance = _compute_conductance(port_id, _slot_idx, _flooded)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _slot_idx, _flooded)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_arch_curtains() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")
	var all_buses := PackedStringArray(["WaterBus", "ClockPulse", "OpticPulse", "PressureBus"])

	# 1. F07_E_E0: E / E0 / AP_Chasm(24x12)
	_add_liminal_port(ports_group, "F07_E_E0", "E", "E0", Vector3(32.0, 0.0, 24.0), "AP_Chasm", Vector2(24.0, 12.0), all_buses)
	_build_three_hinged_arch_curtain(trans_group, "Transition_F07_E_E0", Vector3(31.4, 0.0, 24.0), -90.0, 24.0, 12.0, 1.35, false)

	# 2. F07_W_E0: W / E0 / AP_Chasm(24x12)
	_add_liminal_port(ports_group, "F07_W_E0", "W", "E0", Vector3(0.0, 0.0, 24.0), "AP_Chasm", Vector2(24.0, 12.0), all_buses)
	_build_three_hinged_arch_curtain(trans_group, "Transition_F07_W_E0", Vector3(0.6, 0.0, 24.0), 90.0, 24.0, 12.0, 1.35, false)

	# 3. F07_N_E0: N / E0 / AP_Nave(12x8) — 含挡车器与暗渠盖板
	_add_liminal_port(ports_group, "F07_N_E0", "N", "E0", Vector3(16.0, 0.0, 0.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "ClockPulse", "PressureBus"]))
	_build_three_hinged_arch_curtain(trans_group, "Transition_F07_N_E0", Vector3(16.0, 0.0, 0.6), 0.0, 12.0, 8.0, 1.30, true)

	# 4. F07_S_E0: S / E0 / AP_Nave(12x8) — 含挡车器与暗渠盖板
	_add_liminal_port(ports_group, "F07_S_E0", "S", "E0", Vector3(16.0, 0.0, 48.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "ClockPulse", "PressureBus"]))
	_build_three_hinged_arch_curtain(trans_group, "Transition_F07_S_E0", Vector3(16.0, 0.0, 47.4), 180.0, 12.0, 8.0, 1.30, true)

	# 5. F07_N_E1: N / E1(+4m) / AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F07_N_E1", "N", "E1", Vector3(16.0, 4.0, 0.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["ClockPulse", "OpticPulse", "PressureBus"]))
	_build_three_hinged_arch_curtain(trans_group, "Transition_F07_N_E1", Vector3(16.0, 4.0, 0.6), 0.0, 6.0, 4.0, 1.15, false)

	# 6. F07_S_E1: S / E1(+4m) / AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F07_S_E1", "S", "E1", Vector3(16.0, 4.0, 48.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["ClockPulse", "OpticPulse", "PressureBus"]))
	_build_three_hinged_arch_curtain(trans_group, "Transition_F07_S_E1", Vector3(16.0, 4.0, 47.4), 180.0, 6.0, 4.0, 1.15, false)

	# 7. F07_UP_E2: UP / 拱顶(+20m) / AP_Oculus(20x6)
	_add_liminal_port(ports_group, "F07_UP_E2", "UP", "E2", Vector3(16.0, 20.0, 24.0), "AP_Oculus", Vector2(20.0, 6.0), PackedStringArray(["OpticPulse", "PressureBus"]))
	_build_vault_skylight_oculus(trans_group, "Transition_F07_UP_E2", Vector3(16.0, 20.0, 24.0), 6.0, 20.0)

## 三铰拱幕帘柱墩 + 可伸缩玻璃百叶裙板 + 挡车器封堵过渡件（局部 +Z 指向站厅内）
func _build_three_hinged_arch_curtain(
	parent: Node3D,
	curtain_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float,
	with_buffer_stops: bool
) -> void:
	var root := Node3D.new()
	root.name = curtain_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_stone := Mats.warm_limestone()
	var mat_iron := Mats.smoked_arch_iron()
	var mat_curb := Mats.pale_granite_curb()
	var mat_glass := Mats.skylight_glass()
	var mat_brass := Mats.brass_lever_clock()
	var mat_clock := Mats.porcelain_clock_face()
	var mat_lamp := Mats.globe_lamp_lens()

	var hw := ap_w * 0.5
	var pier_w := 1.05

	# 1) 学院派石灰岩幕帘柱墩 + 烟熏铁三铰拱靴座
	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + pier_w * 0.5)
		_add_box(root, "BeauxArtsPier_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.90, depth), mat_stone, Vector3.ZERO, true)
		_add_box(root, "PierCopingCap_%s" % sname, Vector3(px, ap_h + 0.98, 0.0), Vector3(pier_w + 0.22, 0.22, depth + 0.20), mat_curb, Vector3.ZERO, false)
		# 三铰拱底部铰销靴座
		_add_cyl(root, "ArchHingePin_%s" % sname, Vector3(side_s * (hw - 0.10), ap_h * 0.65, 0.0), 0.24, depth + 0.24, mat_brass, Vector3(90.0, 0.0, 0.0), 14, false)

	# 2) 三铰拱顶部桁架横梁 + 中央铰销 + 可伸缩玻璃百叶裙板
	_add_box(root, "ThreeHingedArchBeam", Vector3(0.0, ap_h + 0.45, 0.0), Vector3(ap_w + pier_w * 2.0, 0.72, depth + 0.14), mat_iron, Vector3.ZERO, true)
	_add_cyl(root, "CrownHingePin", Vector3(0.0, ap_h + 0.45, depth * 0.56), 0.26, 0.22, mat_brass, Vector3(90.0, 0.0, 0.0), 16, false)
	# 玻璃百叶幕帘裙板（3 层斜百叶）
	for li in range(3):
		var ly := ap_h - 0.28 - float(li) * 0.34
		_add_box(root, "GlassLouverApron_%d" % li, Vector3(0.0, ly, depth * 0.38), Vector3(ap_w - 0.3, 0.22, 0.08), mat_glass, Vector3(24.0, 0.0, 0.0), false, false)

	# 3) 浅灰花岗岩 45° 倒角站台缘压顶 + 车站白瓷钟面徽章 + 煤气球灯
	_add_box(root, "GranitePlatformCurb", Vector3(0.0, -0.08, 0.0), Vector3(ap_w, 0.18, depth + 0.22), mat_curb, Vector3.ZERO, true)
	_add_cyl(root, "StationClockMedallion", Vector3(0.0, ap_h + 0.45, depth * 0.66), 0.55, 0.08, mat_clock, Vector3(90.0, 0.0, 0.0), 20, false)
	_add_cyl(root, "PortalGlobeLamp_L", Vector3(-hw + 0.45, ap_h - 0.55, depth * 0.52), 0.22, 0.32, mat_lamp, Vector3.ZERO, 12, false)
	_add_cyl(root, "PortalGlobeLamp_R", Vector3(hw - 0.45, ap_h - 0.55, depth * 0.52), 0.22, 0.32, mat_lamp, Vector3.ZERO, 12, false)

	# 4) 轨槽端头挡车器封堵过渡件 + 暗渠盖板 + 动态充水水幕
	if with_buffer_stops:
		var mat_wood := Mats.carriage_wood()
		var mat_basalt := Mats.basalt_platform()
		# 双股道挡车器（A 字铁架 + 柚木缓冲梁 + 双黄铜弹簧缓冲柱）
		for bx: float in [-2.8, 2.8]:
			var bname := "W" if bx < 0.0 else "E"
			_add_box(root, "BufferFrame_%s" % bname, Vector3(bx, 0.65, depth * 0.5 + 0.75), Vector3(1.85, 1.15, 0.95), mat_iron, Vector3.ZERO, true)
			_add_box(root, "BufferWoodBeam_%s" % bname, Vector3(bx, 1.05, depth * 0.5 + 1.28), Vector3(2.05, 0.32, 0.22), mat_wood, Vector3.ZERO, true)
			_add_cyl(root, "BufferPlungerL_%s" % bname, Vector3(bx - 0.62, 1.05, depth * 0.5 + 1.48), 0.14, 0.28, mat_brass, Vector3(90.0, 0.0, 0.0), 12, false)
			_add_cyl(root, "BufferPlungerR_%s" % bname, Vector3(bx + 0.62, 1.05, depth * 0.5 + 1.48), 0.14, 0.28, mat_brass, Vector3(90.0, 0.0, 0.0), 12, false)
		# 暗渠可掀玄武岩盖板
		_add_box(root, "CulvertCoverSlab", Vector3(0.0, -0.18, depth * 0.5 + 0.90), Vector3(ap_w - 0.4, 0.22, 1.40), mat_basalt, Vector3.ZERO, true)
		var water_curtain := _add_box(root, "FloodedTroughCurtain", Vector3(0.0, 1.25, 0.15), Vector3(ap_w - 0.4, 2.40, 0.45), Mats.trough_water(), Vector3.ZERO, false, false)
		water_curtain.visible = _flooded

## UP / 拱顶 20x6m 三铰拱通长玻璃天窗缝框
func _build_vault_skylight_oculus(parent: Node3D, oculus_name: String, center: Vector3, w: float, l: float) -> void:
	var root := Node3D.new()
	root.name = oculus_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_iron := Mats.smoked_arch_iron()
	var mat_glass := Mats.skylight_glass()
	var hw := w * 0.5
	var hl := l * 0.5
	_add_box(root, "SkylightCurb_W", Vector3(-hw, 0.0, 0.0), Vector3(0.45, 0.65, l + 0.8), mat_iron, Vector3.ZERO, true)
	_add_box(root, "SkylightCurb_E", Vector3(hw, 0.0, 0.0), Vector3(0.45, 0.65, l + 0.8), mat_iron, Vector3.ZERO, true)
	_add_box(root, "SkylightCurb_N", Vector3(0.0, 0.0, -hl), Vector3(w, 0.65, 0.45), mat_iron, Vector3.ZERO, true)
	_add_box(root, "SkylightCurb_S", Vector3(0.0, 0.0, hl), Vector3(w, 0.65, 0.45), mat_iron, Vector3.ZERO, true)
	for rz: float in [-6.0, 0.0, 6.0]:
		_add_box(root, "SkylightPurlin_%d" % int(rz + 6.0), Vector3(0.0, 0.18, rz), Vector3(w, 0.24, 0.24), mat_iron, Vector3.ZERO, false)
	_add_box(root, "SkylightGlassStrip", Vector3(0.0, 0.28, 0.0), Vector3(w - 0.4, 0.08, l - 0.4), mat_glass, Vector3.ZERO, false, false)

## 钢轨固体高频传声波导 + 通往 F06 的立柱气动汽笛管
func _build_rail_acoustic_waveguides() -> void:
	var group := _make_group("RailAcousticWaveguides")
	var mat_iron := Mats.smoked_arch_iron()
	var mat_brass := Mats.brass_lever_clock()

	# 下沉轨槽 3 股道连续钢轨（固体传导 800-2200Hz 高频鸣震提前 6-10s 预警列车）
	for tx: float in [10.0, 16.0, 22.0]:
		_add_box(group, "AcousticRail_%d_L" % int(tx), Vector3(tx - 0.72, -1.85, 24.0), Vector3(0.10, 0.14, 44.0), mat_iron, Vector3.ZERO, false, false)
		_add_box(group, "AcousticRail_%d_R" % int(tx), Vector3(tx + 0.72, -1.85, 24.0), Vector3(0.10, 0.14, 44.0), mat_iron, Vector3.ZERO, false, false)
	# 通往 F06 的立柱黄铜气动汽笛管（x=25.6, z=24.0）
	_add_cyl(group, "PneumaticWhistlePipe_F06", Vector3(25.6, 8.0, 24.0), 0.14, 16.0, mat_brass, Vector3.ZERO, 12, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_REV3"
	area.position = Vector3(16.0, 9.0, 24.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_3"
	area.reverb_bus_amount = 0.62
	area.reverb_bus_uniformity = 0.88
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F07")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_3")
	area.set_meta(&"rt60_seconds", 4.8)
	area.set_meta(&"room_size", 0.94)
	area.set_meta(&"damping", 0.30)
	area.set_meta(&"wet", 0.62)
	area.set_meta(&"predelay_msec", 140.0)
	area.set_meta(&"noise_floor_dba", 38.0)

	var col := CollisionShape3D.new()
	col.name = "ReverbBox"
	var box := BoxShape3D.new()
	box.size = Vector3(30.0, 22.0, 46.0)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_rail_solid_hf_waveguide",
			"pos": Vector3(16.0, -1.7, 24.0),
			"role": "acoustic_waveguide",
			"label": "Steel Rail Solid-Borne HF Ringing (800-2200Hz, 6-10s Train Warning)",
		},
		{
			"id": "aco_parabolic_vault_focus",
			"pos": Vector3(16.0, 17.5, 24.0),
			"role": "acoustic_focus",
			"label": "Three-Hinged Parabolic Vault Cross-Platform Footstep Focus",
		},
		{
			"id": "aco_switch_point_snap",
			"pos": Vector3(16.0, -1.5, 10.0),
			"role": "acoustic_transient",
			"label": "Pneumatic Track Switch Snap (80dBA, +42dB)",
		},
		{
			"id": "aco_split_flap_clatter",
			"pos": Vector3(16.0, 10.5, 24.0),
			"role": "acoustic_transient",
			"label": "Overhead Split-Flap Timetable Board Lock (74dBA)",
		},
		{
			"id": "aco_steam_draft_floor",
			"pos": Vector3(4.0, 4.3, 24.0),
			"role": "acoustic_ambient",
			"label": "Residual Locomotive Steam & Through-Draft Floor (150-600Hz, 38dBA)",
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
