@tool
class_name F03AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F03 · 巨型塔钟重力擒纵齿轮室（S06-10，16x32x16m）第 08/10 声学与 5 端口复合构件：
## 1) 5 个 3D 开放截面 LiminalPort3D（F03_W_E1, F03_E_E2, F03_N_E0, F03_S_E2, F03_DN_Em1）
##    + 铆接工字钢门框 + 悬挑格栅过渡桥 + 铸铁齿板遮光围框实体几何（零占位）。
## 2) 公开方法 sync_ports_for_state(gear_idx: int, clock_locked: bool) -> Array[Dictionary]
##    随 12 齿分度 G0-G11 与 CLK_LOCK 状态动态刷新端口 5 通道导通向量并返回变更列表。
## 3) 真实 Area3D 声学混响区（ReverbZone_REV2, RT60=2.8s）+ 摆锤槽与击锤拉杆孔双向刚性声桥锚点。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_01/f03/F03Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_HOURLY_SHIFT_OPEN = 1,
	C_STALLED_CLOCK_LOCK = 2,
}

@export_enum("A_Canonical", "B_HourlyShiftOpen", "C_StalledClockLock") var variant_mode: int = 0:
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
var _gear_idx: int = 0
var _clock_locked: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(16.0, 0.0, 0.0)),
		to_plan(Vector3(16.0, 0.0, 16.0)),
		to_plan(Vector3(0.0, 0.0, 16.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_HOURLY_SHIFT_OPEN:
			_gear_idx = 3
			_clock_locked = false
		VariantMode.C_STALLED_CLOCK_LOCK:
			_gear_idx = 0
			_clock_locked = true
		_:
			_gear_idx = 0
			_clock_locked = false
	_build_ports_and_steel_frames()
	_build_acoustic_bridge_hardware()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据主齿轮 12 齿分度（G0-G11）与停钟锁死态动态更新 5 个 LiminalPort3D.conductance，
## 返回发生变化的端口列表：
## [{"port_id": String, "conductance": PackedFloat32Array, "previous_conductance": PackedFloat32Array, "gear_idx": int, "clock_locked": bool}]
func sync_ports_for_state(gear_idx: int, clock_locked: bool) -> Array[Dictionary]:
	_ensure_port_cache()
	var g := posmod(gear_idx, 12)
	_gear_idx = g
	_clock_locked = clock_locked

	var changed: Array[Dictionary] = []
	for pid in ["F03_W_E1", "F03_E_E2", "F03_N_E0", "F03_S_E2", "F03_DN_Em1"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, g, clock_locked)
		p.dynamic_note = _state_dynamic_note(pid, g, clock_locked)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"gear_idx": g,
				"clock_locked": clock_locked,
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

func _compute_conductance(port_id: String, gear_idx: int, clock_locked: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F03 第 3 节标准值 + 整点重排 / 锁死态动态偏移
	var hourly_open := (gear_idx == 3 or gear_idx == 6 or gear_idx == 9)
	match port_id:
		"F03_W_E1":
			if clock_locked:
				return PackedFloat32Array([0.95, 0.90, 0.80, 0.80, 0.15])
			if hourly_open:
				return PackedFloat32Array([0.92, 0.90, 0.84, 0.95, 0.28])
			return PackedFloat32Array([0.75, 0.90, 0.75, 0.95, 0.45])
		"F03_E_E2":
			if clock_locked:
				return PackedFloat32Array([0.95, 0.80, 0.75, 0.76, 0.20])
			if hourly_open:
				return PackedFloat32Array([0.92, 0.82, 0.78, 0.92, 0.40])
			return PackedFloat32Array([0.85, 0.80, 0.70, 0.90, 0.60])
		"F03_N_E0":
			if clock_locked:
				return PackedFloat32Array([1.00, 0.50, 0.35, 0.68, 0.05])
			return PackedFloat32Array([1.00, 0.50, 0.35, 0.80, 0.05])
		"F03_S_E2":
			if clock_locked:
				return PackedFloat32Array([0.00, 0.35, 0.60, 0.60, 0.30])
			if hourly_open:
				return PackedFloat32Array([0.00, 0.35, 0.92, 0.74, 0.30])
			return PackedFloat32Array([0.00, 0.35, 0.75, 0.70, 0.30])
		"F03_DN_Em1":
			if clock_locked:
				return PackedFloat32Array([0.00, 0.85, 0.60, 0.80, 1.00])
			return PackedFloat32Array([0.00, 0.85, 0.60, 0.95, 1.00])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, gear_idx: int, clock_locked: bool) -> String:
	var tag := "G%d/CLK_LOCK" % gear_idx if clock_locked else "G%d/RUNNING" % gear_idx
	match port_id:
		"F03_W_E1":
			return "%s | AP_Nave(12x8) 铆接工字钢门框+悬挑格栅过渡桥+铸铁齿板遮光围框" % tag
		"F03_E_E2":
			return "%s | AP_Gallery(6x4) 铆接工字钢高廊门框+整点重排钢桥接口" % tag
		"F03_N_E0":
			return "%s | AP_Door(2.4x3.2) 底层重锤廊常通方石门框" % tag
		"F03_S_E2":
			return "%s | AP_Oculus(D10) 乳白玻璃钟面与铸铁齿板遮光围框（OPT_N 光脉冲入口）" % tag
		"F03_DN_Em1":
			return "%s | AP_Shaft(4x8) 摆锤与重锤竖井双向刚性声桥口" % tag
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
	p.conductance = _compute_conductance(port_id, _gear_idx, _clock_locked)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _gear_idx, _clock_locked)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_steel_frames() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1. F03_W_E1: W / E1(+4m) / AP_Nave(12x8)
	_add_liminal_port(
		ports_group, "F03_W_E1", "W", "E1", Vector3(0.0, 4.0, 8.0),
		"AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["ClockPulse", "PressureBus"])
	)
	_build_riveted_ibeam_portal(trans_group, "Transition_F03_W_E1", Vector3(0.5, 4.0, 8.0), 90.0, 12.0, 8.0, 1.2, true, true)

	# 2. F03_E_E2: E / E2(+8m) / AP_Gallery(6x4)
	_add_liminal_port(
		ports_group, "F03_E_E2", "E", "E2", Vector3(16.0, 8.0, 8.0),
		"AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["ClockPulse", "PressureBus"])
	)
	_build_riveted_ibeam_portal(trans_group, "Transition_F03_E_E2", Vector3(15.5, 8.0, 8.0), -90.0, 6.0, 4.0, 1.1, true, true)

	# 3. F03_N_E0: N / E0(0m) / AP_Door(2.4x3.2)
	_add_liminal_port(
		ports_group, "F03_N_E0", "N", "E0", Vector3(8.0, 0.0, 0.0),
		"AP_Door", Vector2(2.4, 3.2), PackedStringArray(["ClockPulse"])
	)
	_build_riveted_ibeam_portal(trans_group, "Transition_F03_N_E0", Vector3(8.0, 0.0, 0.5), 0.0, 2.4, 3.2, 1.0, false, false)

	# 4. F03_S_E2: S / E2(+8m) / AP_Oculus(D10) — 钟面光脉冲圆孔 + 12 齿铸铁遮光围框
	_add_liminal_port(
		ports_group, "F03_S_E2", "S", "E2", Vector3(8.0, 8.0, 16.0),
		"AP_Oculus", Vector2(10.0, 10.0), PackedStringArray(["OpticPulse", "ClockPulse"])
	)
	_build_toothed_oculus_shroud(trans_group, "Transition_F03_S_E2", Vector3(8.0, 13.0, 15.5), 5.0)

	# 5. F03_DN_Em1: DOWN / E-1(-4m) / AP_Shaft(4x8) — 摆锤与重锤竖井口
	_add_liminal_port(
		ports_group, "F03_DN_Em1", "DOWN", "E-1", Vector3(8.0, -4.0, 8.0),
		"AP_Shaft", Vector2(4.0, 8.0), PackedStringArray(["PressureBus", "ClockPulse"])
	)
	_build_weight_shaft_collar(trans_group, "Transition_F03_DN_Em1", Vector3(8.0, -4.0, 8.0), 4.0, 8.0)

## 铆接工字钢门框 + 悬挑格栅过渡桥 + 铸铁齿板遮光围框（局部 +Z 指向室内）
func _build_riveted_ibeam_portal(
	parent: Node3D,
	portal_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float,
	with_cantilever_bridge: bool,
	with_gear_baffle: bool
) -> void:
	var root := Node3D.new()
	root.name = portal_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_stone := Mats.limestone_ashlar()
	var mat_iron := Mats.wrought_iron()
	var mat_steel := Mats.machined_steel()
	var mat_brass := Mats.polished_brass()
	var mat_pine := Mats.aged_pine()
	var mat_scale := Mats.porcelain_scale()

	var hw := ap_w * 0.5
	var pier_w := 0.80

	# 1) 外方石承重门垛
	_add_box(root, "AshlarPier_L", Vector3(-hw - pier_w * 0.5, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.7, depth), mat_stone, Vector3.ZERO, true)
	_add_box(root, "AshlarPier_R", Vector3(hw + pier_w * 0.5, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.7, depth), mat_stone, Vector3.ZERO, true)

	# 2) 铆接工字钢立柱与过梁（腹板 + 内外翼缘 + 角撑节点板）
	for side_tag: float in [-1.0, 1.0]:
		var sx := side_tag * (hw - 0.16)
		var sname := "L" if side_tag < 0.0 else "R"
		_add_box(root, "IBeamWeb_%s" % sname, Vector3(sx, ap_h * 0.5, 0.0), Vector3(0.14, ap_h, depth + 0.10), mat_iron, Vector3.ZERO, true)
		_add_box(root, "IBeamFlangeIn_%s" % sname, Vector3(sx, ap_h * 0.5, depth * 0.5 + 0.06), Vector3(0.34, ap_h, 0.08), mat_iron, Vector3.ZERO, false)
		_add_box(root, "IBeamFlangeOut_%s" % sname, Vector3(sx, ap_h * 0.5, -depth * 0.5 - 0.06), Vector3(0.34, ap_h, 0.08), mat_iron, Vector3.ZERO, false)
		# 黄铜铆钉角撑
		_add_box(root, "GussetPlate_%s" % sname, Vector3(sx - side_tag * 0.25, ap_h - 0.45, depth * 0.48), Vector3(0.50, 0.50, 0.08), mat_steel, Vector3(0.0, 0.0, side_tag * 45.0), false)

	# 顶部铆接工字钢过梁
	_add_box(root, "IBeamHeaderWeb", Vector3(0.0, ap_h + 0.28, 0.0), Vector3(ap_w + pier_w * 2.0, 0.46, depth + 0.12), mat_iron, Vector3.ZERO, true)
	_add_box(root, "IBeamHeaderFlangeBot", Vector3(0.0, ap_h + 0.02, 0.0), Vector3(ap_w + 0.4, 0.10, depth + 0.26), mat_iron, Vector3.ZERO, false)
	_add_box(root, "IBeamHeaderFlangeTop", Vector3(0.0, ap_h + 0.56, 0.0), Vector3(ap_w + pier_w * 2.0, 0.10, depth + 0.26), mat_iron, Vector3.ZERO, false)

	# 3) 铸铁齿板遮光围框（防大齿轮穿墙漏光）
	if with_gear_baffle:
		var baffle_z := depth * 0.5 + 0.28
		_add_box(root, "GearBaffleShroud_Top", Vector3(0.0, ap_h - 0.18, baffle_z), Vector3(ap_w + 0.5, 0.36, 0.28), mat_iron, Vector3.ZERO, true)
		var tooth_n := clampi(int(ap_w * 1.2), 6, 14)
		var tooth_step := (ap_w - 0.6) / float(tooth_n)
		for ti in range(tooth_n):
			var tx := -hw + 0.3 + (float(ti) + 0.5) * tooth_step
			_add_box(root, "BaffleTooth_%02d" % ti, Vector3(tx, ap_h - 0.42, baffle_z), Vector3(tooth_step * 0.48, 0.18, 0.20), mat_iron, Vector3.ZERO, false, false)

	# 4) 悬挑格栅过渡桥（0.5m 实心箱梁底 + 机加工钢格栅踏面 + 黄铜止挡销）
	if with_cantilever_bridge:
		var bridge_z := depth * 0.5 + 0.68
		_add_box(root, "CantileverBoxGirder", Vector3(0.0, -0.26, bridge_z), Vector3(ap_w - 0.3, 0.50, 1.20), mat_iron, Vector3.ZERO, true)
		_add_box(root, "CantileverGrateDeck", Vector3(0.0, 0.01, bridge_z), Vector3(ap_w - 0.4, 0.08, 1.12), mat_steel, Vector3.ZERO, true)
		_add_cyl(root, "BrassStopPin_L", Vector3(-hw + 0.35, 0.12, bridge_z + 0.48), 0.08, 0.22, mat_brass, Vector3.ZERO, 10, false)
		_add_cyl(root, "BrassStopPin_R", Vector3(hw - 0.35, 0.12, bridge_z + 0.48), 0.08, 0.22, mat_brass, Vector3.ZERO, 10, false)
	else:
		_add_box(root, "PineThreshold", Vector3(0.0, -0.06, 0.0), Vector3(ap_w, 0.14, depth + 0.14), mat_pine, Vector3.ZERO, true)

	# 5) 1900 白瓷刻度端口牌 + 黄铜框
	_add_box(root, "BrassPlaqueFrame", Vector3(0.0, ap_h + 0.28, depth * 0.58), Vector3(1.40, 0.38, 0.06), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "PorcelainScalePlaque", Vector3(0.0, ap_h + 0.28, depth * 0.61), Vector3(1.26, 0.26, 0.04), mat_scale, Vector3.ZERO, false, false)

## S / E2(+8m) 直径 10m 钟面圆孔：12 段铸铁齿板遮光围框 + 乳白玻璃钟面光圈 + 黄铜时标
func _build_toothed_oculus_shroud(
	parent: Node3D,
	shroud_name: String,
	center: Vector3,
	radius: float
) -> void:
	var root := Node3D.new()
	root.name = shroud_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_iron := Mats.wrought_iron()
	var mat_brass := Mats.polished_brass()
	var mat_glass := Mats.milk_glass_dial()

	var segs := 12
	var step_ang := TAU / float(segs)
	var chord := 2.0 * radius * sin(step_ang * 0.5) + 0.24

	for i in range(segs):
		var ang := float(i) * step_ang
		var dir := Vector3(cos(ang), sin(ang), 0.0)
		var roll_deg := rad_to_deg(ang) + 90.0
		# 外环铸铁遮光围框
		_add_box(
			root, "OculusIronRim_%02d" % i,
			dir * radius,
			Vector3(chord, 0.68, 0.85),
			mat_iron, Vector3(0.0, 0.0, roll_deg), true
		)
		# 内侧遮光齿板凸齿（防大齿轮边缘漏光）
		_add_box(
			root, "OculusBaffleTooth_%02d" % i,
			dir * (radius - 0.42) + Vector3(0.0, 0.0, -0.25),
			Vector3(0.42, 0.52, 0.32),
			mat_iron, Vector3(0.0, 0.0, roll_deg), false
		)
		# 黄铜钟盘罗马时标肋
		_add_box(
			root, "BrassHourSpoke_%02d" % i,
			dir * (radius - 0.90) + Vector3(0.0, 0.0, 0.12),
			Vector3(0.16, 1.10, 0.14),
			mat_brass, Vector3(0.0, 0.0, roll_deg), false, false
		)
	# 乳白玻璃钟面透光环（无碰撞无阴影，允许 OPT_N 光脉冲透射）
	_add_cyl(root, "MilkGlassDialDisk", Vector3(0.0, 0.0, 0.18), radius - 0.35, 0.12, mat_glass, Vector3(90.0, 0.0, 0.0), 24, false)

## DOWN / E-1(-4m) 摆锤与重锤竖井口（4x8m 铆接工字钢井框 + 铅锤导向槽）
func _build_weight_shaft_collar(
	parent: Node3D,
	collar_name: String,
	center: Vector3,
	w: float,
	d: float
) -> void:
	var root := Node3D.new()
	root.name = collar_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_iron := Mats.wrought_iron()
	var mat_stone := Mats.limestone_ashlar()
	var mat_steel := Mats.machined_steel()
	var mat_lead := Mats.weight_lead()

	var hw := w * 0.5
	var hd := d * 0.5
	var t := 0.50
	var h := 0.65

	_add_box(root, "ShaftCurb_N", Vector3(0.0, 0.0, -hd - t * 0.5), Vector3(w + t * 2.0, h, t), mat_stone, Vector3.ZERO, true)
	_add_box(root, "ShaftCurb_S", Vector3(0.0, 0.0, hd + t * 0.5), Vector3(w + t * 2.0, h, t), mat_stone, Vector3.ZERO, true)
	_add_box(root, "ShaftCurb_W", Vector3(-hw - t * 0.5, 0.0, 0.0), Vector3(t, h, d), mat_iron, Vector3.ZERO, true)
	_add_box(root, "ShaftCurb_E", Vector3(hw + t * 0.5, 0.0, 0.0), Vector3(t, h, d), mat_iron, Vector3.ZERO, true)
	# 摆锤槽刚性钢导轨与重锤缓冲铅墩
	_add_box(root, "PendulumSlotRail_W", Vector3(-hw + 0.14, 0.0, 0.0), Vector3(0.18, h + 0.3, d - 0.4), mat_steel, Vector3.ZERO, false)
	_add_box(root, "PendulumSlotRail_E", Vector3(hw - 0.14, 0.0, 0.0), Vector3(0.18, h + 0.3, d - 0.4), mat_steel, Vector3.ZERO, false)
	_add_box(root, "WeightStopPad_N", Vector3(0.0, -0.20, -hd + 0.65), Vector3(1.4, 0.45, 0.9), mat_lead, Vector3.ZERO, true)

## 摆锤槽与击锤拉杆孔双向刚性声桥硬件（1.2-3.5kHz 上层报时预紧声下传预警）
func _build_acoustic_bridge_hardware() -> void:
	var group := _make_group("RigidAcousticBridges")
	var mat_iron := Mats.wrought_iron()
	var mat_brass := Mats.polished_brass()
	var mat_steel := Mats.machined_steel()

	# 贯穿塔筒的击锤钢拉杆与黄铜穿楼套管（x=13.6, z=2.4, y=-2..24）
	_add_cyl(group, "StrikeRodAcousticShaft", Vector3(13.6, 11.0, 2.4), 0.09, 26.0, mat_steel, Vector3.ZERO, 12, false)
	for collar_y: float in [0.0, 4.0, 8.0, 12.0, 20.0]:
		_add_cyl(group, "StrikeRodBrassBushing_%d" % int(collar_y), Vector3(13.6, collar_y, 2.4), 0.22, 0.35, mat_brass, Vector3.ZERO, 14, false)
	# 摆锤槽竖向声桥导槽（x=8.0, z=12.6, y=-3..16）
	_add_box(group, "PendulumSlotConduit_L", Vector3(7.1, 6.5, 12.6), Vector3(0.24, 19.0, 0.42), mat_iron, Vector3.ZERO, false)
	_add_box(group, "PendulumSlotConduit_R", Vector3(8.9, 6.5, 12.6), Vector3(0.24, 19.0, 0.42), mat_iron, Vector3.ZERO, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_REV2"
	area.position = Vector3(8.0, 12.0, 8.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_2"
	area.reverb_bus_amount = 0.48
	area.reverb_bus_uniformity = 0.82
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F03")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_2")
	area.set_meta(&"rt60_seconds", 2.8)
	area.set_meta(&"room_size", 0.74)
	area.set_meta(&"damping", 0.32)
	area.set_meta(&"wet", 0.48)
	area.set_meta(&"predelay_msec", 58.0)
	area.set_meta(&"noise_floor_dba", 35.0)

	var col := CollisionShape3D.new()
	col.name = "ReverbBox"
	var box := BoxShape3D.new()
	box.size = Vector3(14.5, 30.0, 14.5)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_pendulum_slot_bridge",
			"pos": Vector3(8.0, 4.0, 12.6),
			"role": "acoustic_bridge",
			"label": "Pendulum Slot Bidirectional Rigid Acoustic Bridge (Downward Alert)",
		},
		{
			"id": "aco_strike_rod_conduit",
			"pos": Vector3(13.6, 16.0, 2.4),
			"role": "acoustic_bridge",
			"label": "Strike-Rod Bore Pre-Chime Tension Waveguide (1.2-3.5kHz)",
		},
		{
			"id": "aco_escapement_lock_pulse",
			"pos": Vector3(8.0, 14.0, 8.0),
			"role": "acoustic_transient",
			"label": "Denison Gravity Escapement 2s Lock Pulse (84dBA, +49dB)",
		},
		{
			"id": "aco_chime_ratchet_tension",
			"pos": Vector3(8.0, 22.0, 8.0),
			"role": "acoustic_prewarning",
			"label": "Hourly Chime Ratchet Wind-Up (76dBA)",
		},
		{
			"id": "aco_gear_cable_floor",
			"pos": Vector3(8.0, -2.5, 8.0),
			"role": "acoustic_ambient",
			"label": "Steel Cable Hum & Brass Gear Mesh Floor (70-220Hz, 35dBA)",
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
