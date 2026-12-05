@tool
class_name F06AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F06 · 离岸礁石灯塔内外双螺旋（S08-06，16x36x16m）第 08/10 声学与 5 端口复合构件：
## 1) 5 个 3D 开放截面 LiminalPort3D（F06_S_E0, F06_N_E0, F06_W_Em1, F06_E_E2, F06_UP_E3）
##    + 弧面楔形石鼓过渡段（圆柱转正交接口）+ 双梯独立门楣徽章与错层门槛实体几何（零占位）。
## 2) 公开方法 sync_ports_for_state(quadrant_idx: int, shutter_closed: bool) -> Array[Dictionary]
##    随菲涅尔透镜 4 象限转位（Q0-Q3）与遮光罩/潮汐闸状态动态刷新 5 端口导通向量并返回变更列表。
## 3) 真实 Area3D 声学混响区（ReverbZone_REV0, RT60=1.1s）+ 中央空心立柱耳语廊与雾号蓄压声波导锚点。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_01/f06/F06Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_SHUTTER_TIDE_W3 = 1,
	C_FOG_HORN_LOCK = 2,
}

@export_enum("A_Canonical", "B_ShutterTideW3", "C_FogHornLock") var variant_mode: int = 0:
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
var _quadrant_idx: int = 0
var _shutter_closed: bool = false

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
		VariantMode.B_SHUTTER_TIDE_W3:
			_quadrant_idx = 1
			_shutter_closed = true
		VariantMode.C_FOG_HORN_LOCK:
			_quadrant_idx = 2
			_shutter_closed = false
		_:
			_quadrant_idx = 0
			_shutter_closed = false
	_build_ports_and_stone_wedges()
	_build_whisper_and_foghorn_hardware()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据透镜象限（0=N, 1=E, 2=S, 3=W）与遮光罩/潮汐闸闭合状态动态更新 5 个 LiminalPort3D.conductance，
## 返回发生变化的端口列表：
## [{"port_id": String, "conductance": PackedFloat32Array, "previous_conductance": PackedFloat32Array, "quadrant_idx": int, "shutter_closed": bool}]
func sync_ports_for_state(quadrant_idx: int, shutter_closed: bool) -> Array[Dictionary]:
	_ensure_port_cache()
	var q := posmod(quadrant_idx, 4)
	_quadrant_idx = q
	_shutter_closed = shutter_closed

	var changed: Array[Dictionary] = []
	for pid in ["F06_S_E0", "F06_N_E0", "F06_W_Em1", "F06_E_E2", "F06_UP_E3"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, q, shutter_closed)
		p.dynamic_note = _state_dynamic_note(pid, q, shutter_closed)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"quadrant_idx": q,
				"shutter_closed": shutter_closed,
			})

	var tide_sill := get_node_or_null("PortTransitions/Transition_F06_W_Em1/TidalWaterSill")
	if tide_sill is Node3D:
		(tide_sill as Node3D).visible = shutter_closed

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

func _compute_conductance(port_id: String, quadrant_idx: int, shutter_closed: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F06 第 3 节标准值 + 象限转位 / 遮光罩合拢 W3 潮汐动态偏移
	match port_id:
		"F06_S_E0":
			if shutter_closed:
				return PackedFloat32Array([0.45, 0.55, 0.35, 0.55, 0.05])
			return PackedFloat32Array([1.00, 0.55, 0.40, 0.50, 0.05])
		"F06_N_E0":
			if shutter_closed:
				return PackedFloat32Array([1.00, 0.60, 0.45, 0.55, 0.05])
			if quadrant_idx == 2:
				return PackedFloat32Array([0.85, 0.55, 0.40, 0.58, 0.05])
			return PackedFloat32Array([1.00, 0.55, 0.40, 0.50, 0.05])
		"F06_W_Em1":
			if shutter_closed:
				return PackedFloat32Array([0.25, 0.35, 0.30, 0.95, 0.15])
			return PackedFloat32Array([0.70, 0.85, 0.65, 0.90, 0.25])
		"F06_E_E2":
			if shutter_closed:
				return PackedFloat32Array([0.65, 0.80, 0.55, 0.80, 0.70])
			if quadrant_idx == 1:
				return PackedFloat32Array([0.95, 0.80, 0.98, 0.78, 0.55])
			if quadrant_idx == 2:
				return PackedFloat32Array([0.85, 0.80, 0.94, 0.82, 0.70])
			return PackedFloat32Array([0.85, 0.80, 0.90, 0.75, 0.70])
		"F06_UP_E3":
			if shutter_closed:
				return PackedFloat32Array([0.00, 0.55, 0.15, 0.75, 0.85])
			if quadrant_idx == 2:
				return PackedFloat32Array([0.00, 0.70, 1.00, 0.92, 0.85])
			return PackedFloat32Array([0.00, 0.70, 1.00, 0.70, 0.85])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, quadrant_idx: int, shutter_closed: bool) -> String:
	var q_labels := ["Q0(N)", "Q1(E)", "Q2(S)", "Q3(W)"]
	var tag := "%s/%s" % [q_labels[quadrant_idx], "SHUTTER_CLOSED_W3" if shutter_closed else "BEAM_OPEN"]
	match port_id:
		"F06_S_E0":
			return "%s | AP_Door(2.4x3.2) 外螺旋独立入口弧面楔形石鼓过渡段+徽章门槛" % tag
		"F06_N_E0":
			return "%s | AP_Door(2.4x3.2) 内螺旋独立入口（E0-E1 隔离）+ 错层门槛" % tag
		"F06_W_Em1":
			return "%s | AP_Gallery(6x4) 潮汐洞库/暗渠接口（SHUTTER_CLOSED 时开 W3 潮汐闸）" % tag
		"F06_E_E2":
			return "%s | AP_Gallery(6x4) 高架栈廊与架空铜质导光管接口" % tag
		"F06_UP_E3":
			return "%s | AP_Oculus(D8) 顶灯室菲涅尔透镜光束输出口" % tag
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
	p.conductance = _compute_conductance(port_id, _quadrant_idx, _shutter_closed)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _quadrant_idx, _shutter_closed)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_stone_wedges() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1. F06_S_E0: S / E0(0m) / AP_Door(2.4x3.2) — 外螺旋独立入口
	_add_liminal_port(
		ports_group, "F06_S_E0", "S", "E0", Vector3(8.0, 0.0, 16.0),
		"AP_Door", Vector2(2.4, 3.2), PackedStringArray(["OpticPulse", "ClockPulse"])
	)
	_build_curved_wedge_drum_portal(trans_group, "Transition_F06_S_E0", Vector3(8.0, 0.0, 15.2), 180.0, 2.4, 3.2, 1.25, 0.0, false)

	# 2. F06_N_E0: N / E0(0m) / AP_Door(2.4x3.2) — 内螺旋独立入口（错层门槛 +0.18m）
	_add_liminal_port(
		ports_group, "F06_N_E0", "N", "E0", Vector3(8.0, 0.0, 0.0),
		"AP_Door", Vector2(2.4, 3.2), PackedStringArray(["OpticPulse", "ClockPulse"])
	)
	_build_curved_wedge_drum_portal(trans_group, "Transition_F06_N_E0", Vector3(8.0, 0.0, 0.8), 0.0, 2.4, 3.2, 1.25, 0.18, false)

	# 3. F06_W_Em1: W / E-1(-4m) / AP_Gallery(6x4) — 潮汐洞库/暗渠
	_add_liminal_port(
		ports_group, "F06_W_Em1", "W", "E-1", Vector3(0.0, -4.0, 8.0),
		"AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["WaterBus"])
	)
	_build_curved_wedge_drum_portal(trans_group, "Transition_F06_W_Em1", Vector3(0.8, -4.0, 8.0), 90.0, 6.0, 4.0, 1.35, 0.0, true)

	# 4. F06_E_E2: E / E2(+8m) / AP_Gallery(6x4) — 高架栈廊
	_add_liminal_port(
		ports_group, "F06_E_E2", "E", "E2", Vector3(16.0, 8.0, 8.0),
		"AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["OpticPulse", "ClockPulse"])
	)
	_build_curved_wedge_drum_portal(trans_group, "Transition_F06_E_E2", Vector3(15.2, 8.0, 8.0), -90.0, 6.0, 4.0, 1.30, 0.0, false)

	# 5. F06_UP_E3: UP / 顶灯室(+32m) / AP_Oculus(D8) — 菲涅尔透镜光束输出口
	_add_liminal_port(
		ports_group, "F06_UP_E3", "UP", "E3", Vector3(8.0, 32.0, 8.0),
		"AP_Oculus", Vector2(8.0, 8.0), PackedStringArray(["OpticPulse", "ClockPulse"])
	)
	_build_fresnel_lantern_oculus(trans_group, "Transition_F06_UP_E3", Vector3(8.0, 32.0, 8.0), 4.0)

## 弧面楔形石鼓过渡段（圆柱转正交接口）+ 双梯独立门楣徽章与错层门槛（局部 +Z 指向塔内）
func _build_curved_wedge_drum_portal(
	parent: Node3D,
	portal_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float,
	step_offset_y: float,
	is_tidal_culvert: bool
) -> void:
	var root := Node3D.new()
	root.name = portal_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_granite := Mats.wet_granite_step()
	var mat_wall := Mats.limewash_wall()
	var mat_sill := Mats.salt_limestone_sill()
	var mat_iron := Mats.salt_cast_iron()
	var mat_brass := Mats.brass_lens_gear()
	var mat_salt := Mats.sea_salt_crust()
	var mat_porc := Mats.porcelain_lantern()

	var hw := ap_w * 0.5
	var jamb_w := 0.82

	# 1) 左右正交花岗岩门垛 + 两级弧面楔形石鼓过渡翼（15°/30° 贴合圆柱塔筒）
	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		_add_box(root, "OrthogonalPier_%s" % sname, Vector3(side_s * (hw + jamb_w * 0.5), ap_h * 0.5, 0.0), Vector3(jamb_w, ap_h + 0.75, depth), mat_granite, Vector3.ZERO, true)
		_add_box(root, "CurvedDrumWedge1_%s" % sname, Vector3(side_s * (hw + jamb_w + 0.34), ap_h * 0.5, depth * 0.25), Vector3(0.75, ap_h + 0.70, 0.85), mat_wall, Vector3(0.0, -side_s * 16.0, 0.0), true)
		_add_box(root, "CurvedDrumWedge2_%s" % sname, Vector3(side_s * (hw + jamb_w + 0.92), ap_h * 0.5, depth * 0.65), Vector3(0.70, ap_h + 0.65, 0.75), mat_granite, Vector3(0.0, -side_s * 32.0, 0.0), true)

	# 2) 榫卯石拱过梁 + 盐渍铸铁防浪门框
	_add_box(root, "DovetailedLintel", Vector3(0.0, ap_h + 0.38, 0.0), Vector3(ap_w + jamb_w * 2.0, 0.76, depth + 0.16), mat_granite, Vector3.ZERO, true)
	_add_box(root, "SaltIronFrame_L", Vector3(-hw + 0.14, ap_h * 0.5, 0.0), Vector3(0.28, ap_h, depth + 0.12), mat_iron, Vector3.ZERO, true)
	_add_box(root, "SaltIronFrame_R", Vector3(hw - 0.14, ap_h * 0.5, 0.0), Vector3(0.28, ap_h, depth + 0.12), mat_iron, Vector3.ZERO, true)
	_add_box(root, "SaltIronFrame_Top", Vector3(0.0, ap_h - 0.14, 0.0), Vector3(ap_w, 0.28, depth + 0.14), mat_iron, Vector3.ZERO, true)

	# 3) 错层海盐石灰岩门槛 + 海盐结壳防潮带
	_add_box(root, "StaggeredLimestoneSill", Vector3(0.0, 0.10 + step_offset_y * 0.5, 0.0), Vector3(ap_w, 0.20 + step_offset_y, depth + 0.24), mat_sill, Vector3.ZERO, true)
	_add_box(root, "SeaSaltWaterlineBand", Vector3(0.0, 0.24, depth * 0.5 + 0.16), Vector3(ap_w + 1.2, 0.18, 0.14), mat_salt, Vector3.ZERO, false, false)

	# 4) 双梯独立门楣黄铜徽章与白瓷灯塔编号牌
	_add_cyl(root, "BrassSpiralEmblem", Vector3(0.0, ap_h + 0.38, depth * 0.58), 0.32, 0.10, mat_brass, Vector3(90.0, 0.0, 0.0), 16, false)
	_add_box(root, "PorcelainPortPlaque", Vector3(0.0, ap_h - 0.02, depth * 0.58), Vector3(1.10, 0.22, 0.05), mat_porc, Vector3.ZERO, false, false)

	if is_tidal_culvert:
		var tide_sill := _add_box(root, "TidalWaterSill", Vector3(0.0, 1.35, 0.15), Vector3(ap_w - 0.3, 2.60, 0.45), Mats.tidal_water(), Vector3.ZERO, false, false)
		tide_sill.visible = _shutter_closed

## UP / 顶灯室 D8 菲涅尔透镜圆框与 4 向架空铜质导光管接口
func _build_fresnel_lantern_oculus(parent: Node3D, oculus_name: String, center: Vector3, radius: float) -> void:
	var root := Node3D.new()
	root.name = oculus_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_iron := Mats.salt_cast_iron()
	var mat_brass := Mats.brass_lens_gear()
	var mat_glass := Mats.fresnel_glass()

	var segs := 12
	var step_ang := TAU / float(segs)
	var chord := 2.0 * radius * sin(step_ang * 0.5) + 0.18
	for i in range(segs):
		var ang := float(i) * step_ang
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var yaw := -rad_to_deg(ang) + 90.0
		_add_box(root, "LanternIronCurb_%02d" % i, dir * radius, Vector3(chord, 0.65, 0.50), mat_iron, Vector3(0.0, yaw, 0.0), true)
		_add_box(root, "LanternBrassMullion_%02d" % i, dir * (radius - 0.10) + Vector3(0.0, 0.95, 0.0), Vector3(0.16, 1.40, 0.16), mat_brass, Vector3(0.0, yaw, 0.0), false)

	# 菲涅尔光学环（无阴影）+ 四向铜质导光管口（指向 F03/F07/F08）
	_add_cyl(root, "FresnelOpticalBelt", Vector3(0.0, 0.95, 0.0), radius - 0.35, 1.25, mat_glass, Vector3.ZERO, 20, false)
	for q_ang: float in [0.0, 90.0, 180.0, 270.0]:
		var rad := deg_to_rad(q_ang)
		var d := Vector3(sin(rad), 0.0, -cos(rad))
		_add_cyl(root, "OpticWaveguideStub_%d" % int(q_ang), d * (radius + 0.55) + Vector3(0.0, 0.55, 0.0), 0.22, 1.10, mat_brass, Vector3(90.0, q_ang, 0.0), 12, false)

## 中央空心立柱耳语廊换气缝 + 顶至底雾号蓄压黄铜号管
func _build_whisper_and_foghorn_hardware() -> void:
	var group := _make_group("WhisperAndFoghornHardware")
	var mat_brass := Mats.brass_lens_gear()
	var mat_iron := Mats.salt_cast_iron()

	# 中央空心立柱耳语廊声学换气缝（每 4m 一层）
	for ly: float in [2.0, 6.0, 10.0, 14.0, 18.0, 22.0]:
		_add_box(group, "WhisperVentSlit_Y%d_N" % int(ly), Vector3(8.0, ly, 6.8), Vector3(0.75, 0.32, 0.16), mat_iron, Vector3.ZERO, false, false)
		_add_box(group, "WhisperVentSlit_Y%d_S" % int(ly), Vector3(8.0, ly, 9.2), Vector3(0.75, 0.32, 0.16), mat_iron, Vector3.ZERO, false, false)
	# 雾号蓄压铜管（直贯塔底提前 4s 预警）
	_add_cyl(group, "FogHornPressureTube", Vector3(9.4, 14.0, 8.0), 0.16, 30.0, mat_brass, Vector3.ZERO, 12, false)
	_add_cyl(group, "FogHornBellMouth", Vector3(9.4, 29.2, 8.0), 0.45, 0.70, mat_brass, Vector3(0.0, 0.0, 90.0), 16, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_REV0"
	area.position = Vector3(8.0, 14.0, 8.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_0"
	area.reverb_bus_amount = 0.34
	area.reverb_bus_uniformity = 0.75
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F06")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_0")
	area.set_meta(&"rt60_seconds", 1.1)
	area.set_meta(&"room_size", 0.38)
	area.set_meta(&"damping", 0.28)
	area.set_meta(&"wet", 0.34)
	area.set_meta(&"predelay_msec", 20.0)
	area.set_meta(&"noise_floor_dba", 38.0)

	var col := CollisionShape3D.new()
	col.name = "ReverbBox"
	var box := BoxShape3D.new()
	box.size = Vector3(14.0, 34.0, 14.0)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_central_whisper_column",
			"pos": Vector3(8.0, 12.0, 8.0),
			"role": "acoustic_waveguide",
			"label": "Hollow Central Column Whisper Gallery (400-2500Hz Cross-Stair Bleed)",
		},
		{
			"id": "aco_foghorn_pressure_waveguide",
			"pos": Vector3(9.4, 29.0, 8.0),
			"role": "acoustic_prewarning",
			"label": "Foghorn Pre-Exhaust Waveguide (800-1600Hz, 83dBA, 4s Tower Reset Warning)",
		},
		{
			"id": "aco_reef_wave_rumble",
			"pos": Vector3(8.0, -3.0, 8.0),
			"role": "acoustic_ambient",
			"label": "Offshore Reef Wave Impact Rumble (30-85Hz, 38dBA Floor)",
		},
		{
			"id": "aco_spiral_step_contrast",
			"pos": Vector3(8.0, 4.3, 12.2),
			"role": "acoustic_contrast",
			"label": "Granite Spiral Step Contrast (66dBA, +28dB)",
		},
		{
			"id": "aco_lens_mercury_trough",
			"pos": Vector3(8.0, 30.5, 8.0),
			"role": "acoustic_ambient",
			"label": "Fresnel Lens Mercury-Trough Slide Floor",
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
