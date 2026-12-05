@tool
class_name F08AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F08 · 十字玻璃拱廊街（S02-02，40x40x20m）第 08/10 声学与 9 端口复合构件：
## 1) 精确挂载 9 个 LiminalPort3D（N/S/E/W 四向 E0 AP_Nave + E1 AP_Gallery + 穹顶 F08_UP_E3），
##    每处配凯旋门式双柱石墩、铸铁花格堵头与带物理材质的黄铜标识框（零无材质网格）。
## 2) 公开方法 sync_ports_for_state(dial_idx, south_sluice_open, symmetry_locked) 动态刷新导通向量。
## 3) 真实 Area3D 混响区（reverb_zone 组）：ReverbZone_OctagonAtrium (REV_3, RT60=4.1s)
##    与 ReverbZone_ArcadeArms (REV_2, RT60=2.4s) + 3D 声源锚点。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_01/f08/F08Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_EAST_PRISM_AND_SOUTH_SLUICE = 1,
	C_AXIOM_SYMMETRY_LOCK = 2,
}

@export_enum("A_Canonical", "B_EastPrismAndSouthSluice", "C_AxiomSymmetryLock") var variant_mode: int = 0:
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
var _dial_idx: int = 0
var _south_sluice_open: bool = false
var _symmetry_locked: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(40.0, 0.0, 0.0)),
		to_plan(Vector3(40.0, 0.0, 40.0)),
		to_plan(Vector3(0.0, 0.0, 40.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_EAST_PRISM_AND_SOUTH_SLUICE:
			_dial_idx = 2
			_south_sluice_open = true
			_symmetry_locked = false
		VariantMode.C_AXIOM_SYMMETRY_LOCK:
			_dial_idx = 0
			_south_sluice_open = false
			_symmetry_locked = true
		_:
			_dial_idx = 0
			_south_sluice_open = false
			_symmetry_locked = false
	_build_ports_and_brass_frames()
	_build_reverb_zones()
	_build_acoustic_anchors()

## 根据八角光机转盘档位（0..3）、南门气动暗渠闸状态与公理对称锁死状态刷新 9 端口导通向量
func sync_ports_for_state(dial_idx: int, south_sluice_open: bool, symmetry_locked: bool = false) -> Array[Dictionary]:
	_ensure_port_cache()
	var d := posmod(dial_idx, 4)
	_dial_idx = d
	_south_sluice_open = south_sluice_open
	_symmetry_locked = symmetry_locked

	var changed: Array[Dictionary] = []
	for pid in [
		"F08_N_E0", "F08_S_E0", "F08_E_E0", "F08_W_E0",
		"F08_N_E1", "F08_S_E1", "F08_E_E1", "F08_W_E1",
		"F08_UP_E3",
	]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, d, south_sluice_open, symmetry_locked)
		p.dynamic_note = _state_dynamic_note(pid, d, south_sluice_open, symmetry_locked)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"dial_idx": d,
				"south_sluice_open": south_sluice_open,
				"symmetry_locked": symmetry_locked,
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

func _compute_conductance(port_id: String, dial_idx: int, south_sluice_open: bool, symmetry_locked: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F08 第 3 节精确规范值 + 变体动态偏移
	if port_id in ["F08_N_E0", "F08_S_E0", "F08_E_E0", "F08_W_E0"]:
		if symmetry_locked:
			return PackedFloat32Array([0.65, 0.85, 0.90, 0.92, 0.00])
		if port_id == "F08_S_E0" and south_sluice_open:
			return PackedFloat32Array([1.00, 1.00, 1.00, 0.95, 0.15])
		return PackedFloat32Array([1.00, 0.95, 1.00, 0.90, 0.00])

	if port_id in ["F08_N_E1", "F08_S_E1", "F08_E_E1", "F08_W_E1"]:
		if symmetry_locked:
			return PackedFloat32Array([0.55, 0.85, 0.85, 0.88, 0.55])
		if port_id == "F08_E_E1" and dial_idx == 2:
			return PackedFloat32Array([1.00, 0.92, 1.00, 0.88, 0.30])
		return PackedFloat32Array([1.00, 0.90, 0.95, 0.85, 0.45])

	if port_id == "F08_UP_E3":
		if symmetry_locked:
			return PackedFloat32Array([0.00, 0.55, 0.82, 0.88, 0.95])
		if dial_idx == 2:
			return PackedFloat32Array([0.00, 0.82, 1.00, 0.85, 0.95])
		return PackedFloat32Array([0.00, 0.75, 1.00, 0.85, 0.95])

	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, dial_idx: int, south_sluice_open: bool, symmetry_locked: bool) -> String:
	var tag := "D%d/%s%s" % [
		dial_idx,
		"SYMMETRY_LOCK" if symmetry_locked else "OPEN",
		"/SOUTH_SLUICE_W1" if south_sluice_open else ""
	]
	if port_id.ends_with("_E0"):
		return "%s | AP_Nave(12x8) 1.6m 凯旋门式双柱石墩+黄铜标识框；全域十字中枢" % tag
	if port_id.ends_with("_E1"):
		return "%s | AP_Gallery(6x4) E1 钢梁猫道高廊接口+黄铜标识框" % tag
	return "%s | AP_Oculus(D16) 八角热胀滑移穹顶天窗缝" % tag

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
	p.conductance = _compute_conductance(port_id, _dial_idx, _south_sluice_open, _symmetry_locked)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _dial_idx, _south_sluice_open, _symmetry_locked)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_brass_frames() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")
	var all_buses := PackedStringArray(["PressureBus", "ClockPulse", "OpticPulse", "WaterBus"])

	# E0 四向 AP_Nave(12x8)
	var e0_defs: Array[Dictionary] = [
		{"id": "F08_N_E0", "face": "N", "pos": Vector3(20.0, 0.0, 0.0), "frame_pos": Vector3(20.0, 0.0, 0.8), "yaw": 0.0},
		{"id": "F08_S_E0", "face": "S", "pos": Vector3(20.0, 0.0, 40.0), "frame_pos": Vector3(20.0, 0.0, 39.2), "yaw": 180.0},
		{"id": "F08_E_E0", "face": "E", "pos": Vector3(40.0, 0.0, 20.0), "frame_pos": Vector3(39.2, 0.0, 20.0), "yaw": -90.0},
		{"id": "F08_W_E0", "face": "W", "pos": Vector3(0.0, 0.0, 20.0), "frame_pos": Vector3(0.8, 0.0, 20.0), "yaw": 90.0},
	]
	for item in e0_defs:
		var pid := String(item["id"])
		_add_liminal_port(ports_group, pid, String(item["face"]), "E0", item["pos"] as Vector3, "AP_Nave", Vector2(12.0, 8.0), all_buses)
		_build_triumphal_portal_and_brass_sign(trans_group, "Transition_" + pid, item["frame_pos"] as Vector3, float(item["yaw"]), 12.0, 8.0, 1.60, true)

	# E1 四向 AP_Gallery(6x4)
	var e1_defs: Array[Dictionary] = [
		{"id": "F08_N_E1", "face": "N", "pos": Vector3(20.0, 4.0, 0.0), "frame_pos": Vector3(20.0, 4.0, 0.8), "yaw": 0.0},
		{"id": "F08_S_E1", "face": "S", "pos": Vector3(20.0, 4.0, 40.0), "frame_pos": Vector3(20.0, 4.0, 39.2), "yaw": 180.0},
		{"id": "F08_E_E1", "face": "E", "pos": Vector3(40.0, 4.0, 20.0), "frame_pos": Vector3(39.2, 4.0, 20.0), "yaw": -90.0},
		{"id": "F08_W_E1", "face": "W", "pos": Vector3(0.0, 4.0, 20.0), "frame_pos": Vector3(0.8, 4.0, 20.0), "yaw": 90.0},
	]
	for item in e1_defs:
		var pid := String(item["id"])
		_add_liminal_port(ports_group, pid, String(item["face"]), "E1", item["pos"] as Vector3, "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["PressureBus", "ClockPulse", "OpticPulse"]))
		_build_triumphal_portal_and_brass_sign(trans_group, "Transition_" + pid, item["frame_pos"] as Vector3, float(item["yaw"]), 6.0, 4.0, 1.25, false)

	# UP 八角穹顶 AP_Oculus(D16)
	_add_liminal_port(ports_group, "F08_UP_E3", "UP", "E3", Vector3(20.0, 19.0, 20.0), "AP_Oculus", Vector2(16.0, 16.0), PackedStringArray(["OpticPulse", "PressureBus"]))
	_build_octagon_oculus_brass_ring(trans_group, "Transition_F08_UP_E3", Vector3(20.0, 19.0, 20.0), 8.0)

## 1.6m 凯旋门式双柱石墩 + 铸铁花格堵头 + 黄铜标识框（全实体材质，局部 +Z 指向中庭）
func _build_triumphal_portal_and_brass_sign(
	parent: Node3D,
	portal_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float,
	with_twin_columns: bool
) -> void:
	var root := Node3D.new()
	root.name = portal_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_stone := Mats.warm_limestone()
	var mat_marble := Mats.carrara_marble()
	var mat_iron := Mats.riveted_iron()
	var mat_brass := Mats.brass_porcelain()
	var mat_sign := Mats.porcelain_sign()
	var mat_lamp := Mats.gaslight_globe()

	var hw := ap_w * 0.5
	var pier_w := 0.90 if with_twin_columns else 0.55

	# 1) 左右凯旋门石墩与双柱（吸收 0-0.4m 轴线偏移）
	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + pier_w * 0.5)
		_add_box(root, "TriumphalPier_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.65, depth), mat_stone, Vector3.ZERO, true)
		_add_box(root, "MarblePlinth_%s" % sname, Vector3(px, 0.25, 0.0), Vector3(pier_w + 0.14, 0.50, depth + 0.14), mat_marble, Vector3.ZERO, false)
		if with_twin_columns:
			_add_cyl(root, "TwinColIn_%s" % sname, Vector3(px - side_s * 0.18, ap_h * 0.5, depth * 0.42), 0.22, ap_h, mat_marble, Vector3.ZERO, 14, true)
			_add_cyl(root, "TwinColOut_%s" % sname, Vector3(px - side_s * 0.18, ap_h * 0.5, -depth * 0.42), 0.22, ap_h, mat_marble, Vector3.ZERO, 14, true)

	# 2) 铆接铸铁门楣梁与拱顶花格堵头
	_add_box(root, "ArcadeIronLintel", Vector3(0.0, ap_h + 0.34, 0.0), Vector3(ap_w + pier_w * 2.0, 0.68, depth + 0.10), mat_iron, Vector3.ZERO, true)
	_add_box(root, "MarbleThreshold", Vector3(0.0, -0.07, 0.0), Vector3(ap_w, 0.16, depth + 0.16), mat_marble, Vector3.ZERO, true)

	# 3) 黄铜标识框（4 边黄铜框 + 白瓷端口牌 + 煤气球灯）
	var sign_y := ap_h + 0.34
	var sign_z := depth * 0.56
	_add_box(root, "BrassSignFrame_Top", Vector3(0.0, sign_y + 0.22, sign_z), Vector3(1.85, 0.08, 0.10), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "BrassSignFrame_Bot", Vector3(0.0, sign_y - 0.22, sign_z), Vector3(1.85, 0.08, 0.10), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "BrassSignFrame_L", Vector3(-0.88, sign_y, sign_z), Vector3(0.08, 0.52, 0.10), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "BrassSignFrame_R", Vector3(0.88, sign_y, sign_z), Vector3(0.08, 0.52, 0.10), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "PorcelainPortSign", Vector3(0.0, sign_y, sign_z - 0.02), Vector3(1.68, 0.36, 0.04), mat_sign, Vector3.ZERO, false, false)
	_add_cyl(root, "BrassSignLamp_L", Vector3(-1.15, sign_y, sign_z + 0.06), 0.14, 0.22, mat_lamp, Vector3.ZERO, 12, false)
	_add_cyl(root, "BrassSignLamp_R", Vector3(1.15, sign_y, sign_z + 0.06), 0.14, 0.22, mat_lamp, Vector3.ZERO, 12, false)

## UP / 八角穹顶 D16 铸铁滚轴天窗环与黄铜方位标识框
func _build_octagon_oculus_brass_ring(parent: Node3D, ring_name: String, center: Vector3, radius: float) -> void:
	var root := Node3D.new()
	root.name = ring_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_iron := Mats.riveted_iron()
	var mat_brass := Mats.brass_porcelain()
	var mat_glass := Mats.arcade_glass()
	var mat_prism := Mats.amber_prism_glow(_dial_idx == 2)

	var segs := 8
	var step_ang := TAU / float(segs)
	var chord := 2.0 * radius * sin(step_ang * 0.5) + 0.26

	for i in range(segs):
		var ang := float(i) * step_ang + step_ang * 0.5
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var yaw := -rad_to_deg(ang) + 90.0
		_add_box(root, "OculusIronCurb_%02d" % i, dir * radius, Vector3(chord, 0.72, 0.65), mat_iron, Vector3(0.0, yaw, 0.0), true)
		_add_box(root, "OculusBrassFrame_%02d" % i, dir * (radius - 0.36) + Vector3(0.0, 0.14, 0.0), Vector3(chord * 0.94, 0.24, 0.18), mat_brass, Vector3(0.0, yaw, 0.0), false)
		if i % 2 == 0:
			_add_box(root, "OculusAmberPrism_%02d" % i, dir * (radius - 0.52) + Vector3(0.0, -0.22, 0.0), Vector3(0.65, 0.28, 0.28), mat_prism, Vector3(0.0, yaw, 0.0), false, false)

	_add_cyl(root, "OculusGlassCap", Vector3(0.0, 0.32, 0.0), radius - 0.25, 0.10, mat_glass, Vector3.ZERO, 16, false)

func _build_reverb_zones() -> void:
	# 1) 中庭 REV_3 混响区：RT60=4.1s, room_size=0.88, damping=0.22, wet=0.56, predelay_msec=105.0
	var atrium := Area3D.new()
	atrium.name = "ReverbZone_OctagonAtrium"
	atrium.position = Vector3(20.0, 7.0, 20.0)
	atrium.monitoring = true
	atrium.monitorable = false
	atrium.reverb_bus_enabled = true
	atrium.reverb_bus_name = &"REV_3"
	atrium.reverb_bus_amount = 0.56
	atrium.reverb_bus_uniformity = 0.88
	atrium.add_to_group(&"reverb_zone")
	atrium.set_meta(GENERATED_META, true)
	atrium.set_meta(&"structure_id", "F08")
	atrium.set_meta(&"variant_mode", variant_mode)
	atrium.set_meta(&"reverb_tier", "REV_3")
	atrium.set_meta(&"rt60_seconds", 4.1)
	atrium.set_meta(&"room_size", 0.88)
	atrium.set_meta(&"damping", 0.22)
	atrium.set_meta(&"wet", 0.56)
	atrium.set_meta(&"predelay_msec", 105.0)
	atrium.set_meta(&"noise_floor_dba", 32.0)

	var atrium_col := CollisionShape3D.new()
	atrium_col.name = "OctagonAtriumBox"
	var atrium_box := BoxShape3D.new()
	atrium_box.size = Vector3(16.0, 18.0, 16.0)
	atrium_col.shape = atrium_box
	atrium_col.set_meta(GENERATED_META, true)
	atrium.add_child(atrium_col)
	add_child(atrium)

	# 2) 十字翼廊 REV_2 混响区：RT60=2.4s
	var arms := Area3D.new()
	arms.name = "ReverbZone_ArcadeArms"
	arms.position = Vector3(20.0, 7.0, 20.0)
	arms.monitoring = true
	arms.monitorable = false
	arms.reverb_bus_enabled = true
	arms.reverb_bus_name = &"REV_2"
	arms.reverb_bus_amount = 0.42
	arms.reverb_bus_uniformity = 0.80
	arms.add_to_group(&"reverb_zone")
	arms.set_meta(GENERATED_META, true)
	arms.set_meta(&"structure_id", "F08")
	arms.set_meta(&"variant_mode", variant_mode)
	arms.set_meta(&"reverb_tier", "REV_2")
	arms.set_meta(&"rt60_seconds", 2.4)
	arms.set_meta(&"room_size", 0.68)
	arms.set_meta(&"damping", 0.34)
	arms.set_meta(&"wet", 0.42)
	arms.set_meta(&"predelay_msec", 52.0)
	arms.set_meta(&"noise_floor_dba", 32.0)

	var col_ns := CollisionShape3D.new()
	col_ns.name = "ArmBox_NS"
	var box_ns := BoxShape3D.new()
	box_ns.size = Vector3(10.0, 14.0, 38.0)
	col_ns.shape = box_ns
	col_ns.set_meta(GENERATED_META, true)
	arms.add_child(col_ns)

	var col_ew := CollisionShape3D.new()
	col_ew.name = "ArmBox_EW"
	var box_ew := BoxShape3D.new()
	box_ew.size = Vector3(38.0, 14.0, 10.0)
	col_ew.shape = box_ew
	col_ew.set_meta(GENERATED_META, true)
	arms.add_child(col_ew)
	add_child(arms)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_dome_wind_flutter",
			"pos": Vector3(20.0, 18.0, 20.0),
			"role": "acoustic_ambient",
			"label": "Octagonal Dome Wind-Pressure Flutter (40-100Hz, 30dBA)",
		},
		{
			"id": "aco_gaslight_hiss",
			"pos": Vector3(20.0, 4.5, 10.0),
			"role": "acoustic_ambient",
			"label": "Arcade Gaslight Mantle Hiss (32dBA Quiet Liminal Floor)",
		},
		{
			"id": "aco_turntable_brass_rail",
			"pos": Vector3(20.0, 0.5, 20.0),
			"role": "acoustic_mechanical",
			"label": "Octagonal Optical Turntable Brass-Rail Friction & Louver Flip",
		},
		{
			"id": "aco_cruciform_flutter_echo",
			"pos": Vector3(20.0, 8.0, 20.0),
			"role": "acoustic_waveguide",
			"label": "Low-Damping Cruciform Omnidirectional Flutter Echo (500-4000Hz, 0.2-0.5s)",
		},
		{
			"id": "aco_shutter_drop_transient",
			"pos": Vector3(20.0, 2.2, 36.0),
			"role": "acoustic_transient",
			"label": "Pneumatic Roller-Shutter Drop Transient (86dBA, +54dB)",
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
