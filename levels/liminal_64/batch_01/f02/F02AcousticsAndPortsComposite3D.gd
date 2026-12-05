@tool
class_name F02AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F02 · 帕特诺斯特循环电梯核心筒（S10-08，12x28x12m）第 08/10 声学与 7 端口复合构件：
## 1) 7 个 3D 开放截面 LiminalPort3D（F02_N_E0, F02_S_E0, F02_N_E1, F02_S_E1,
##    F02_N_E2, F02_E_Em1, F02_UP_E3）+ 黄铜深套框 + 活动防夹翻转踏板 + 0.8m 倒角壁墩实体几何。
## 2) 公开方法 sync_ports_for_state(clock_locked, reversed) -> Array[Dictionary]
##    在平层锁死成固定阶梯或离合反转时动态更新 5 通道导通向量并返回变更列表。
## 3) 真实 Area3D 声学混响区（ReverbZone_REV1, RT60=1.5s）+ 垂直驻波管与过顶链轮声波导锚点。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_01/f02/F02Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_CLOCK_LOCKED_STAIR = 1,
	C_REVERSED_LIMINAL = 2,
}

@export_enum("A_Canonical", "B_ClockLockedStair", "C_ReversedLiminal") var variant_mode: int = 0:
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
var _tread_nodes: Array[Node3D] = []
var _clock_locked: bool = false
var _reversed: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(12.0, 0.0, 0.0)),
		to_plan(Vector3(12.0, 0.0, 12.0)),
		to_plan(Vector3(0.0, 0.0, 12.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	_tread_nodes.clear()
	_clock_locked = (variant_mode == VariantMode.B_CLOCK_LOCKED_STAIR)
	_reversed = (variant_mode == VariantMode.C_REVERSED_LIMINAL)
	_build_ports_and_brass_frames()
	_build_standing_wave_baffles()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据钟脉冲锁死状态（平层锁死成固定阶梯）与离合反转状态动态刷新 7 个 LiminalPort3D.conductance，
## 返回发生变化的端口列表：
## [{"port_id": String, "conductance": PackedFloat32Array, "previous_conductance": PackedFloat32Array, "clock_locked": bool, "reversed": bool}]
func sync_ports_for_state(clock_locked: bool, reversed: bool) -> Array[Dictionary]:
	_ensure_port_cache()
	_clock_locked = clock_locked
	_reversed = reversed

	var changed: Array[Dictionary] = []
	for pid in ["F02_N_E0", "F02_S_E0", "F02_N_E1", "F02_S_E1", "F02_N_E2", "F02_E_Em1", "F02_UP_E3"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, clock_locked, reversed)
		p.dynamic_note = _state_dynamic_note(pid, clock_locked, reversed)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"clock_locked": clock_locked,
				"reversed": reversed,
			})

	# 同步活动防夹翻转踏板倾角（锁死态水平锁定，反转态微仰警示）
	var tread_pitch := 0.0 if clock_locked else (-6.5 if reversed else -2.0)
	for tread in _tread_nodes:
		if is_instance_valid(tread):
			tread.rotation_degrees.x = tread_pitch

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

func _compute_conductance(port_id: String, clock_locked: bool, reversed: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F02 第 3 节标准值 + 锁死/反转动态偏移
	match port_id:
		"F02_N_E0", "F02_S_E0":
			if clock_locked:
				return PackedFloat32Array([0.95, 0.70, 0.65, 0.70, 0.15])
			if reversed:
				return PackedFloat32Array([0.72, 0.75, 0.62, 0.88, 0.60])
			return PackedFloat32Array([0.85, 0.70, 0.65, 0.80, 0.45])
		"F02_N_E1", "F02_S_E1":
			if clock_locked:
				return PackedFloat32Array([0.95, 0.75, 0.65, 0.75, 0.25])
			if reversed:
				return PackedFloat32Array([0.72, 0.80, 0.62, 0.92, 0.80])
			return PackedFloat32Array([0.85, 0.75, 0.65, 0.85, 0.65])
		"F02_N_E2":
			if clock_locked:
				return PackedFloat32Array([0.95, 0.55, 0.45, 0.62, 0.15])
			if reversed:
				return PackedFloat32Array([0.78, 0.60, 0.42, 0.78, 0.55])
			return PackedFloat32Array([0.90, 0.55, 0.45, 0.70, 0.40])
		"F02_E_Em1":
			if clock_locked:
				return PackedFloat32Array([1.00, 0.65, 0.35, 0.65, 0.05])
			if reversed:
				return PackedFloat32Array([0.90, 0.70, 0.35, 0.85, 0.20])
			return PackedFloat32Array([1.00, 0.65, 0.35, 0.75, 0.10])
		"F02_UP_E3":
			if clock_locked:
				return PackedFloat32Array([0.00, 0.85, 0.45, 0.75, 1.00])
			if reversed:
				return PackedFloat32Array([0.00, 0.90, 0.45, 0.95, 1.00])
			return PackedFloat32Array([0.00, 0.85, 0.45, 0.90, 1.00])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, clock_locked: bool, reversed: bool) -> String:
	var mode_tag := "CLK_LOCK(固定阶梯)" if clock_locked else ("P0_REVERSED(左降右升)" if reversed else "CLK_1_CANONICAL(左升右降)")
	match port_id:
		"F02_N_E0", "F02_S_E0":
			return "%s | AP_Gallery(6x4) E0 候梯厅黄铜深套框+防夹翻转踏板（吸收 15cm 公差）" % mode_tag
		"F02_N_E1", "F02_S_E1":
			return "%s | AP_Gallery(6x4) E1 候梯厅黄铜深套框+跨井检修联接" % mode_tag
		"F02_N_E2":
			return "%s | AP_Door(2.4x3.2) E2 上层档案廊黄铜门套+防夹翻板" % mode_tag
		"F02_E_Em1":
			return "%s | AP_Door(2.4x3.2) E-1 底层转向轮坑检修门" % mode_tag
		"F02_UP_E3":
			return "%s | AP_Shaft(6x4) 顶层铸铁蜗轮机房与双链垂直驻波管口" % mode_tag
	return mode_tag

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
	p.conductance = _compute_conductance(port_id, _clock_locked, _reversed)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _clock_locked, _reversed)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_brass_frames() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1. F02_N_E0: N / E0(0m) / AP_Gallery(6x4)
	_add_liminal_port(
		ports_group, "F02_N_E0", "N", "E0", Vector3(6.0, 0.0, 0.0),
		"AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["ClockPulse", "PressureBus"])
	)
	_build_brass_deep_frame_and_tread(trans_group, "Transition_F02_N_E0", Vector3(6.0, 0.0, 0.35), 0.0, 6.0, 3.5, 0.85)

	# 2. F02_S_E0: S / E0(0m) / AP_Gallery(6x4)
	_add_liminal_port(
		ports_group, "F02_S_E0", "S", "E0", Vector3(6.0, 0.0, 12.0),
		"AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["ClockPulse", "PressureBus"])
	)
	_build_brass_deep_frame_and_tread(trans_group, "Transition_F02_S_E0", Vector3(6.0, 0.0, 11.65), 180.0, 6.0, 3.5, 0.85)

	# 3. F02_N_E1: N / E1(+4m) / AP_Gallery(6x4)
	_add_liminal_port(
		ports_group, "F02_N_E1", "N", "E1", Vector3(6.0, 4.0, 0.0),
		"AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["ClockPulse", "PressureBus"])
	)
	_build_brass_deep_frame_and_tread(trans_group, "Transition_F02_N_E1", Vector3(6.0, 4.0, 0.35), 0.0, 6.0, 3.5, 0.85)

	# 4. F02_S_E1: S / E1(+4m) / AP_Gallery(6x4)
	_add_liminal_port(
		ports_group, "F02_S_E1", "S", "E1", Vector3(6.0, 4.0, 12.0),
		"AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["ClockPulse", "PressureBus"])
	)
	_build_brass_deep_frame_and_tread(trans_group, "Transition_F02_S_E1", Vector3(6.0, 4.0, 11.65), 180.0, 6.0, 3.5, 0.85)

	# 5. F02_N_E2: N / E2(+8m) / AP_Door(2.4x3.2)
	_add_liminal_port(
		ports_group, "F02_N_E2", "N", "E2", Vector3(6.0, 8.0, 0.0),
		"AP_Door", Vector2(2.4, 3.2), PackedStringArray(["ClockPulse"])
	)
	_build_brass_deep_frame_and_tread(trans_group, "Transition_F02_N_E2", Vector3(6.0, 8.0, 0.35), 0.0, 2.4, 3.2, 0.80)

	# 6. F02_E_Em1: E / E-1(-4m) / AP_Door(2.4x3.2)
	_add_liminal_port(
		ports_group, "F02_E_Em1", "E", "E-1", Vector3(12.0, -4.0, 6.0),
		"AP_Door", Vector2(2.4, 3.2), PackedStringArray(["PressureBus"])
	)
	_build_brass_deep_frame_and_tread(trans_group, "Transition_F02_E_Em1", Vector3(11.65, -4.0, 6.0), -90.0, 2.4, 3.2, 0.80)

	# 7. F02_UP_E3: UP / 顶层机房(+24m) / AP_Shaft(6x4)
	_add_liminal_port(
		ports_group, "F02_UP_E3", "UP", "E3", Vector3(6.0, 24.0, 6.0),
		"AP_Shaft", Vector2(6.0, 4.0), PackedStringArray(["ClockPulse", "PressureBus"])
	)
	_build_machine_room_shaft_collar(trans_group, "Transition_F02_UP_E3", Vector3(6.0, 24.0, 6.0), 6.0, 4.0)

## 黄铜深套框 + 0.8m 倒角壁墩 + 0.5m 实心过梁 + 活动防夹翻转踏板（局部 +Z 指向室内候梯厅）
func _build_brass_deep_frame_and_tread(
	parent: Node3D,
	frame_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float
) -> void:
	var root := Node3D.new()
	root.name = frame_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_tile := Mats.cream_glazed_tile()
	var mat_iron := Mats.shaft_cast_iron()
	var mat_brass := Mats.brushed_brass()
	var mat_oak := Mats.liminal_mud_wood() if _reversed else Mats.light_oak()
	var mat_plaque := Mats.porcelain_plaque()
	var mat_amber := Mats.indicator_amber()

	var hw := ap_w * 0.5
	var pier_w := 0.80

	# 1) 左右 0.8m 倒角壁墩收口线脚 + 铸铁防撞踢脚
	_add_box(root, "CornerPier_L", Vector3(-hw - pier_w * 0.5, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.5, depth), mat_tile, Vector3.ZERO, true)
	_add_box(root, "CornerPier_R", Vector3(hw + pier_w * 0.5, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.5, depth), mat_tile, Vector3.ZERO, true)
	_add_box(root, "PierChamfer_L", Vector3(-hw - 0.14, ap_h * 0.5, depth * 0.45), Vector3(0.22, ap_h, 0.22), mat_brass, Vector3(0.0, 45.0, 0.0), false)
	_add_box(root, "PierChamfer_R", Vector3(hw + 0.14, ap_h * 0.5, depth * 0.45), Vector3(0.22, ap_h, 0.22), mat_brass, Vector3(0.0, 45.0, 0.0), false)
	_add_box(root, "PierPlinth_L", Vector3(-hw - pier_w * 0.5, 0.18, 0.0), Vector3(pier_w + 0.08, 0.36, depth + 0.08), mat_iron, Vector3.ZERO, false)
	_add_box(root, "PierPlinth_R", Vector3(hw + pier_w * 0.5, 0.18, 0.0), Vector3(pier_w + 0.08, 0.36, depth + 0.08), mat_iron, Vector3.ZERO, false)

	# 2) 0.5m 实心铸铁防穿模过梁 + 黄铜深套框（立框 + 顶框 + 装饰铆筋）
	_add_box(root, "SolidLintelBeam", Vector3(0.0, ap_h + 0.25, 0.0), Vector3(ap_w + pier_w * 2.0, 0.50, depth + 0.12), mat_iron, Vector3.ZERO, true)
	var casing_t := 0.16
	_add_box(root, "BrassDeepJamb_L", Vector3(-hw + casing_t * 0.5, ap_h * 0.5, 0.0), Vector3(casing_t, ap_h, depth + 0.18), mat_brass, Vector3.ZERO, true)
	_add_box(root, "BrassDeepJamb_R", Vector3(hw - casing_t * 0.5, ap_h * 0.5, 0.0), Vector3(casing_t, ap_h, depth + 0.18), mat_brass, Vector3.ZERO, true)
	_add_box(root, "BrassDeepHeader", Vector3(0.0, ap_h - casing_t * 0.5, 0.0), Vector3(ap_w, casing_t, depth + 0.22), mat_brass, Vector3.ZERO, true)

	# 3) 活动防夹翻转踏板（铰接黄铜筒轴 + 可微倾橡木/黄铜踏板 + 锁栓）
	var hinge_z := depth * 0.5 + 0.08
	_add_cyl(root, "FlipTreadHingeBar", Vector3(0.0, 0.03, hinge_z), 0.045, ap_w - 0.16, mat_brass, Vector3(0.0, 0.0, 90.0), 12, false)
	var tread_pivot := Node3D.new()
	tread_pivot.name = "AntiPinchFlipTreadPivot"
	tread_pivot.position = Vector3(0.0, 0.04, hinge_z)
	tread_pivot.rotation_degrees.x = 0.0 if _clock_locked else (-6.5 if _reversed else -2.0)
	tread_pivot.set_meta(GENERATED_META, true)
	root.add_child(tread_pivot)
	_tread_nodes.append(tread_pivot)

	# 踏板主体（宽 ap_w-0.28, 纵深 0.38m，吸收 15cm 拼接公差）
	_add_box(tread_pivot, "BrassFlipPlate", Vector3(0.0, 0.0, 0.19), Vector3(ap_w - 0.28, 0.06, 0.38), mat_brass, Vector3.ZERO, true)
	_add_box(tread_pivot, "OakTreadInlay", Vector3(0.0, 0.035, 0.19), Vector3(ap_w - 0.56, 0.025, 0.24), mat_oak, Vector3.ZERO, false, false)
	# 左右防夹限位锁销
	_add_cyl(root, "TreadSpringKnuckle_L", Vector3(-hw + 0.24, 0.06, hinge_z), 0.065, 0.14, mat_iron, Vector3(0.0, 0.0, 90.0), 10, false)
	_add_cyl(root, "TreadSpringKnuckle_R", Vector3(hw - 0.24, 0.06, hinge_z), 0.065, 0.14, mat_iron, Vector3(0.0, 0.0, 90.0), 10, false)

	# 4) 门楣白瓷层号牌 + 0.45s 步进前兆琥珀指示灯
	_add_box(root, "PorcelainFloorPlaque", Vector3(0.0, ap_h + 0.25, depth * 0.58), Vector3(1.15, 0.28, 0.05), mat_plaque, Vector3.ZERO, false, false)
	_add_cyl(root, "TelegraphAmberLamp", Vector3(hw - 0.45, ap_h + 0.25, depth * 0.60), 0.11, 0.12, mat_amber, Vector3(90.0, 0.0, 0.0), 12, false)

## UP / 顶层蜗轮机房竖井口（6x4m 铸铁井框 + 黄铜护沿 + 钢格栅检修框）
func _build_machine_room_shaft_collar(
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

	var mat_iron := Mats.shaft_cast_iron()
	var mat_brass := Mats.brushed_brass()
	var mat_grate := Mats.steel_grating()
	var mat_plaque := Mats.porcelain_plaque()

	var hw := w * 0.5
	var hd := d * 0.5
	var beam_t := 0.45
	var beam_h := 0.60

	# 四周铸铁井口环梁
	_add_box(root, "ShaftCurb_N", Vector3(0.0, 0.0, -hd - beam_t * 0.5), Vector3(w + beam_t * 2.0, beam_h, beam_t), mat_iron, Vector3.ZERO, true)
	_add_box(root, "ShaftCurb_S", Vector3(0.0, 0.0, hd + beam_t * 0.5), Vector3(w + beam_t * 2.0, beam_h, beam_t), mat_iron, Vector3.ZERO, true)
	_add_box(root, "ShaftCurb_W", Vector3(-hw - beam_t * 0.5, 0.0, 0.0), Vector3(beam_t, beam_h, d), mat_iron, Vector3.ZERO, true)
	_add_box(root, "ShaftCurb_E", Vector3(hw + beam_t * 0.5, 0.0, 0.0), Vector3(beam_t, beam_h, d), mat_iron, Vector3.ZERO, true)

	# 顶部黄铜压条与钢格栅检修框
	_add_box(root, "ShaftBrassTrim_N", Vector3(0.0, beam_h * 0.5 + 0.04, -hd), Vector3(w, 0.08, 0.14), mat_brass, Vector3.ZERO, false)
	_add_box(root, "ShaftBrassTrim_S", Vector3(0.0, beam_h * 0.5 + 0.04, hd), Vector3(w, 0.08, 0.14), mat_brass, Vector3.ZERO, false)
	_add_box(root, "ShaftDividerBeam", Vector3(0.0, 0.0, 0.0), Vector3(0.40, beam_h, d), mat_iron, Vector3.ZERO, true)
	_add_box(root, "MachineRoomGrateEdge_W", Vector3(-hw - 0.55, -0.24, 0.0), Vector3(0.65, 0.12, d + 0.8), mat_grate, Vector3.ZERO, true)
	_add_box(root, "MachineRoomGrateEdge_E", Vector3(hw + 0.55, -0.24, 0.0), Vector3(0.65, 0.12, d + 0.8), mat_grate, Vector3.ZERO, true)
	_add_box(root, "SprocketDirectionPlaque", Vector3(0.0, beam_h * 0.5 + 0.18, -hd - 0.25), Vector3(1.2, 0.28, 0.06), mat_plaque, Vector3.ZERO, false, false)

## 双联竖井垂直驻波管声学格栅（600-2400Hz 跨 3-4 层直传 + 过顶链轮咔哒声波导）
func _build_standing_wave_baffles() -> void:
	var group := _make_group("ShaftAcousticWaveguides")
	var mat_iron := Mats.shaft_cast_iron()
	var mat_brass := Mats.brushed_brass()

	for level_y in [-2.0, 2.0, 6.0, 10.0, 16.0]:
		var name_tag := "StandingWaveBaffle_Y%d" % int(level_y)
		_add_box(group, name_tag + "_L", Vector3(3.2, level_y, 6.0), Vector3(0.18, 0.55, 1.8), mat_iron, Vector3.ZERO, false, false)
		_add_box(group, name_tag + "_R", Vector3(8.8, level_y, 6.0), Vector3(0.18, 0.55, 1.8), mat_iron, Vector3.ZERO, false, false)
		_add_box(group, name_tag + "_Trim", Vector3(6.0, level_y + 0.28, 5.1), Vector3(4.8, 0.06, 0.08), mat_brass, Vector3.ZERO, false, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_REV1"
	area.position = Vector3(6.0, 10.0, 6.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_1"
	area.reverb_bus_amount = 0.36
	area.reverb_bus_uniformity = 0.78
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F02")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_1")
	area.set_meta(&"rt60_seconds", 1.5)
	area.set_meta(&"room_size", 0.50)
	area.set_meta(&"damping", 0.62)
	area.set_meta(&"wet", 0.36)
	area.set_meta(&"predelay_msec", 24.0)
	area.set_meta(&"noise_floor_dba", 43.0)

	var col := CollisionShape3D.new()
	col.name = "ReverbBox"
	var box := BoxShape3D.new()
	box.size = Vector3(11.0, 26.8, 11.0)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_shaft_standing_wave",
			"pos": Vector3(6.0, 6.0, 6.0),
			"role": "acoustic_waveguide",
			"label": "Twin-Shaft Vertical Standing Wave Pipe (600-2400Hz, 3-4 Floors)",
		},
		{
			"id": "aco_top_sprocket_click",
			"pos": Vector3(6.0, 22.5, 6.0),
			"role": "acoustic_prewarning",
			"label": "Over-Top Sprocket Slack Click (78dBA, 3s Stop/Reverse Warning)",
		},
		{
			"id": "aco_bottom_sprocket_turn",
			"pos": Vector3(6.0, -3.0, 6.0),
			"role": "acoustic_ambient",
			"label": "Bottom Chain & Sprocket Mesh (90-320Hz, 42dBA)",
		},
		{
			"id": "aco_threshold_step_contrast",
			"pos": Vector3(6.0, 0.3, 3.2),
			"role": "acoustic_contrast",
			"label": "Flip-Tread Threshold Footstep Contrast (70dBA, +27dB)",
		},
		{
			"id": "aco_worm_gearbox_hum",
			"pos": Vector3(6.0, 23.5, 4.5),
			"role": "acoustic_ambient",
			"label": "Top Cast-Iron Worm Gearbox Floor Noise (43dBA)",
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
