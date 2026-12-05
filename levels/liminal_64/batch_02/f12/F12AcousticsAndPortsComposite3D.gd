@tool
class_name F12AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F12 · 尼斯天文台浮式旋转穹顶（S10-06，28x28x24m）第 08/10 声学与 5 端口复合构件：
## 1) 精确挂载 5 个 LiminalPort3D（F12_S_E0, F12_E_E1, F12_W_E1, F12_N_E2, F12_UP_E3）
##    + 方基座-圆浮槽双层石砌檐口与迷宫防漏光刷毛挡板实体几何（零无材质网格）。
## 2) 声学混响 Area3D（reverb_zone 组）：ReverbZone_SteelDomeBell (REV_3, RT60=4.2s)
##    与 ReverbZone_BrineTrough（氯化镁盐水浮槽全反射区）。
## 3) 3D 声源锚点（盐水拍击铁壁 35dBA、手摇齿轮颤鸣 81dBA、天窗滑门止挡 86dBA 等）。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_02/f12/F12Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_BRINE_FLOAT_OPTIC_ALIGN = 1,
	C_DRY_SUMP_SALT_RIME = 2,
}

@export_enum("A_Canonical", "B_BrineFloatOpticAlign", "C_DrySumpSaltRime") var variant_mode: int = 0:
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
var _azimuth_idx: int = 0
var _brine_floating: bool = true

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(28.0, 0.0, 0.0)),
		to_plan(Vector3(28.0, 0.0, 28.0)),
		to_plan(Vector3(0.0, 0.0, 28.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_BRINE_FLOAT_OPTIC_ALIGN:
			_azimuth_idx = 1
			_brine_floating = true
		VariantMode.C_DRY_SUMP_SALT_RIME:
			_azimuth_idx = 4
			_brine_floating = false
		_:
			_azimuth_idx = 0
			_brine_floating = true
	_build_ports_and_garnier_cornices()
	_build_brine_trough_waveguide_rim()
	_build_reverb_zones()
	_build_acoustic_anchors()

## 根据穹顶 8 象限方位（A0-A7）与盐水托浮态动态刷新 5 端口导通向量
func sync_ports_for_state(azimuth_idx: int, brine_floating: bool) -> Array[Dictionary]:
	_ensure_port_cache()
	var az := posmod(azimuth_idx, 8)
	_azimuth_idx = az
	_brine_floating = brine_floating

	var changed: Array[Dictionary] = []
	for pid in ["F12_S_E0", "F12_E_E1", "F12_W_E1", "F12_N_E2", "F12_UP_E3"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, az, brine_floating)
		p.dynamic_note = _state_dynamic_note(pid, az, brine_floating)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"azimuth_idx": az,
				"brine_floating": brine_floating,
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

func _compute_conductance(port_id: String, azimuth_idx: int, brine_floating: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F12 第 3 节规范值 + 方位错相 / 干槽锁死偏移
	match port_id:
		"F12_S_E0":
			return PackedFloat32Array([1.00, 0.75, 0.70, 0.70, 0.00])
		"F12_E_E1", "F12_W_E1":
			if not brine_floating:
				return PackedFloat32Array([1.00, 0.75, 0.65, 0.70, 0.20])
			return PackedFloat32Array([0.90, 0.70, 0.60, 0.75, 0.30])
		"F12_N_E2":
			if azimuth_idx == 1 and brine_floating:
				return PackedFloat32Array([0.95, 0.88, 1.00, 0.82, 0.45])
			if azimuth_idx != 0 and azimuth_idx != 1:
				return PackedFloat32Array([0.00, 0.60, 0.20, 0.75, 0.75])
			return PackedFloat32Array([0.75, 0.85, 0.95, 0.80, 0.65])
		"F12_UP_E3":
			if not brine_floating:
				return PackedFloat32Array([0.00, 0.85, 0.85, 0.72, 0.95])
			return PackedFloat32Array([0.00, 0.90, 1.00, 0.75, 0.95])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, azimuth_idx: int, brine_floating: bool) -> String:
	var tag := "A%d/%s" % [azimuth_idx, "BRINE_FLOAT_W2+" if brine_floating else "DRY_SUMP_LOCKED"]
	match port_id:
		"F12_S_E0":
			return "%s | AP_Gallery(6x4) 加尼叶方石基座常通主口" % tag
		"F12_E_E1", "F12_W_E1":
			return "%s | AP_Door(2.4x3.2) E1 氯化镁盐水浮槽检修口（W0 干槽露环槽暗道）" % tag
		"F12_N_E2":
			return "%s | AP_Gallery(6x4) E2 观星台口；穹顶错相时 nav->0.00, los->0.20" % tag
		"F12_UP_E3":
			return "%s | AP_Oculus(D18) 埃菲尔双壳钢穹顶可旋天窗缝" % tag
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
	p.conductance = _compute_conductance(port_id, _azimuth_idx, _brine_floating)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _azimuth_idx, _brine_floating)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_garnier_cornices() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1. F12_S_E0: S / E0 / AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F12_S_E0", "S", "E0", Vector3(14.0, 0.0, 28.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["WaterBus", "ClockPulse"]))
	_build_garnier_portal_collar(trans_group, "Transition_F12_S_E0", Vector3(14.0, 0.0, 27.3), 180.0, 6.0, 4.0, 1.30, false)

	# 2-3. F12_E_E1 & F12_W_E1: E,W / E1 / AP_Door(2.4x3.2)
	_add_liminal_port(ports_group, "F12_E_E1", "E", "E1", Vector3(28.0, 4.0, 14.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["WaterBus"]))
	_build_garnier_portal_collar(trans_group, "Transition_F12_E_E1", Vector3(27.3, 4.0, 14.0), -90.0, 2.4, 3.2, 1.20, true)

	_add_liminal_port(ports_group, "F12_W_E1", "W", "E1", Vector3(0.0, 4.0, 14.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["WaterBus"]))
	_build_garnier_portal_collar(trans_group, "Transition_F12_W_E1", Vector3(0.7, 4.0, 14.0), 90.0, 2.4, 3.2, 1.20, true)

	# 4. F12_N_E2: N / E2 / AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F12_N_E2", "N", "E2", Vector3(14.0, 8.0, 0.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["OpticPulse", "ClockPulse", "WaterBus"]))
	_build_garnier_portal_collar(trans_group, "Transition_F12_N_E2", Vector3(14.0, 8.0, 0.7), 0.0, 6.0, 4.0, 1.30, false)

	# 5. F12_UP_E3: UP / 22.0m 旋转天窗缝 AP_Oculus(D18)
	_add_liminal_port(ports_group, "F12_UP_E3", "UP", "E3", Vector3(14.0, 22.0, 14.0), "AP_Oculus", Vector2(18.0, 18.0), PackedStringArray(["OpticPulse", "ClockPulse"]))
	_build_dome_oculus_shutter_ring(trans_group, "Transition_F12_UP_E3", Vector3(14.0, 22.0, 14.0), 9.0)

## 方基座-圆浮槽双层石砌檐口 + 迷宫防漏光刷毛挡板 + 方位刻度牌（局部 +Z 指向穹顶中心）
func _build_garnier_portal_collar(
	parent: Node3D,
	collar_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float,
	is_trough_level: bool
) -> void:
	var root := Node3D.new()
	root.name = collar_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_stone := Mats.garnier_limestone()
	var mat_coping := Mats.pale_granite_coping()
	var mat_dome := Mats.dark_steel_blue_dome()
	var mat_shroud := Mats.canvas_shroud()
	var mat_brass := Mats.brass_equatorial()
	var mat_az := Mats.porcelain_azimuth()
	var mat_red := Mats.red_float_line()
	var mat_lamp := Mats.gaslight_trough_glow()

	var hw := ap_w * 0.5
	var jamb_w := 0.90

	# 1) 加尼叶方石双层檐口门垛
	_add_box(root, "GarnierPier_L", Vector3(-hw - jamb_w * 0.5, ap_h * 0.5, 0.0), Vector3(jamb_w, ap_h + 0.80, depth), mat_stone, Vector3.ZERO, true)
	_add_box(root, "GarnierPier_R", Vector3(hw + jamb_w * 0.5, ap_h * 0.5, 0.0), Vector3(jamb_w, ap_h + 0.80, depth), mat_stone, Vector3.ZERO, true)
	_add_box(root, "DoubleCornice_Lower", Vector3(0.0, ap_h + 0.30, 0.0), Vector3(ap_w + jamb_w * 2.0, 0.55, depth + 0.16), mat_stone, Vector3.ZERO, true)
	_add_box(root, "DoubleCornice_Upper", Vector3(0.0, ap_h + 0.70, 0.0), Vector3(ap_w + jamb_w * 2.0 + 0.35, 0.32, depth + 0.34), mat_coping, Vector3.ZERO, false)

	# 2) 钢蓝穹顶收口框 + 迷宫防漏光帆布刷毛挡板
	_add_box(root, "SteelBlueFrame_L", Vector3(-hw + 0.12, ap_h * 0.5, 0.0), Vector3(0.24, ap_h, depth + 0.10), mat_dome, Vector3.ZERO, true)
	_add_box(root, "SteelBlueFrame_R", Vector3(hw - 0.12, ap_h * 0.5, 0.0), Vector3(0.24, ap_h, depth + 0.10), mat_dome, Vector3.ZERO, true)
	_add_box(root, "LabyrinthBrushBaffle_L", Vector3(-hw + 0.28, ap_h * 0.5, depth * 0.42), Vector3(0.14, ap_h - 0.2, 0.22), mat_shroud, Vector3.ZERO, false, false)
	_add_box(root, "LabyrinthBrushBaffle_R", Vector3(hw - 0.28, ap_h * 0.5, depth * 0.42), Vector3(0.14, ap_h - 0.2, 0.22), mat_shroud, Vector3.ZERO, false, false)
	_add_box(root, "GraniteThreshold", Vector3(0.0, -0.08, 0.0), Vector3(ap_w, 0.16, depth + 0.20), mat_coping, Vector3.ZERO, true)

	# 3) 黄铜赤道方位标识框 + 白瓷方位牌 + 煤气灯
	_add_box(root, "BrassAzimuthFrame", Vector3(0.0, ap_h + 0.30, depth * 0.60), Vector3(1.50, 0.38, 0.06), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "PorcelainAzimuthPlaque", Vector3(0.0, ap_h + 0.30, depth * 0.63), Vector3(1.34, 0.26, 0.04), mat_az, Vector3.ZERO, false, false)
	_add_cyl(root, "TroughGasLamp", Vector3(hw - 0.42, ap_h - 0.32, depth * 0.56), 0.14, 0.24, mat_lamp, Vector3.ZERO, 12, false)

	# 4) 浮槽层专属：2.4m 浮起红标线 + 变体 C 盐霜结壳
	if is_trough_level:
		_add_box(root, "FloatLine24mRed", Vector3(hw + 0.42, 2.40, depth * 0.52), Vector3(0.65, 0.10, 0.06), mat_red, Vector3.ZERO, false, false)
		if not _brine_floating:
			_add_box(root, "SaltRimeThresholdCrust", Vector3(0.0, 0.06, depth * 0.5 + 0.24), Vector3(ap_w, 0.10, 0.36), Mats.salt_rime_crust(), Vector3.ZERO, false, false)

## UP / 22.0m D18 埃菲尔双壳钢穹顶可旋天窗环
func _build_dome_oculus_shutter_ring(parent: Node3D, ring_name: String, center: Vector3, radius: float) -> void:
	var root := Node3D.new()
	root.name = ring_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_dome := Mats.dark_steel_blue_dome()
	var mat_brass := Mats.brass_equatorial()
	var mat_star := Mats.starlight_beam_glow()

	var segs := 16
	var step_ang := TAU / float(segs)
	var chord := 2.0 * radius * sin(step_ang * 0.5) + 0.24
	for i in range(segs):
		var ang := float(i) * step_ang
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var yaw := -rad_to_deg(ang) + 90.0
		_add_box(root, "DomeOculusSteel_%02d" % i, dir * radius, Vector3(chord, 0.65, 0.60), mat_dome, Vector3(0.0, yaw, 0.0), true)
		_add_box(root, "DomeShutterRail_%02d" % i, dir * (radius - 0.32) + Vector3(0.0, 0.18, 0.0), Vector3(chord * 0.94, 0.16, 0.16), mat_brass, Vector3(0.0, yaw, 0.0), false)

	_add_box(root, "StarlightSlitGlowStrip", Vector3(0.0, 0.12, 0.0), Vector3(3.2, 0.10, radius * 1.85), mat_star, Vector3.ZERO, false, false)

## 氯化镁盐水浮槽全反射声学环（500-3000Hz 聚焦直击圆心镜座）
func _build_brine_trough_waveguide_rim() -> void:
	var group := _make_group("BrineTroughAcousticRim")
	var mat_rim := Mats.brine_water() if _brine_floating else Mats.salt_rime_crust()
	var mat_red := Mats.red_float_line()
	var segs := 16
	var r := 11.4
	var step_ang := TAU / float(segs)
	var chord := 2.0 * r * sin(step_ang * 0.5) + 0.14
	for i in range(segs):
		var ang := float(i) * step_ang
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var yaw := -rad_to_deg(ang) + 90.0
		_add_box(group, "BrineAcousticSurface_%02d" % i, Vector3(14.0, 6.4, 14.0) + dir * r, Vector3(chord, 0.14, 1.45), mat_rim, Vector3(0.0, yaw, 0.0), false, false)
		_add_box(group, "FloatLineMark_%02d" % i, Vector3(14.0, 6.65, 14.0) + dir * (r + 0.72), Vector3(chord, 0.08, 0.08), mat_red, Vector3(0.0, yaw, 0.0), false, false)

func _build_reverb_zones() -> void:
	# 1) 金属钟罩主穹顶 REV_3 混响区：RT60=4.2s, room_size=0.89, damping=0.20, wet=0.60, predelay_msec=95.0
	var bell := Area3D.new()
	bell.name = "ReverbZone_SteelDomeBell"
	bell.position = Vector3(14.0, 14.0, 14.0)
	bell.monitoring = true
	bell.monitorable = false
	bell.reverb_bus_enabled = true
	bell.reverb_bus_name = &"REV_3"
	bell.reverb_bus_amount = 0.60
	bell.reverb_bus_uniformity = 0.92
	bell.add_to_group(&"reverb_zone")
	bell.set_meta(GENERATED_META, true)
	bell.set_meta(&"structure_id", "F12")
	bell.set_meta(&"variant_mode", variant_mode)
	bell.set_meta(&"reverb_tier", "REV_3")
	bell.set_meta(&"rt60_seconds", 4.2)
	bell.set_meta(&"room_size", 0.89)
	bell.set_meta(&"damping", 0.20)
	bell.set_meta(&"wet", 0.60)
	bell.set_meta(&"predelay_msec", 95.0)
	bell.set_meta(&"noise_floor_dba", 35.0)

	var bell_col := CollisionShape3D.new()
	bell_col.name = "SteelDomeBellCyl"
	var bell_cyl := CylinderShape3D.new()
	bell_cyl.radius = 12.0
	bell_cyl.height = 14.6
	bell_col.shape = bell_cyl
	bell_col.set_meta(GENERATED_META, true)
	bell.add_child(bell_col)
	add_child(bell)

	# 2) 氯化镁盐水浮槽全反射区
	var trough := Area3D.new()
	trough.name = "ReverbZone_BrineTrough"
	trough.position = Vector3(14.0, 6.2, 14.0)
	trough.monitoring = true
	trough.monitorable = false
	trough.reverb_bus_enabled = true
	trough.reverb_bus_name = &"REV_2"
	trough.reverb_bus_amount = 0.54
	trough.reverb_bus_uniformity = 0.86
	trough.add_to_group(&"reverb_zone")
	trough.set_meta(GENERATED_META, true)
	trough.set_meta(&"structure_id", "F12")
	trough.set_meta(&"variant_mode", variant_mode)
	trough.set_meta(&"reverb_tier", "REV_2_BRINE")
	trough.set_meta(&"rt60_seconds", 3.4)
	trough.set_meta(&"reflective_band_hz", "500-3000")

	var t_col := CollisionShape3D.new()
	t_col.name = "BrineTroughCyl"
	var t_cyl := CylinderShape3D.new()
	t_cyl.radius = 12.6
	t_cyl.height = 4.0
	t_col.shape = t_cyl
	t_col.set_meta(GENERATED_META, true)
	trough.add_child(t_col)
	add_child(trough)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_brine_wall_lap",
			"pos": Vector3(14.0, 6.4, 2.6),
			"role": "acoustic_ambient",
			"label": "Brine Trough Iron-Wall Lapping (35dBA Floor, 5s Pre-Rotation Slosh Alert)",
		},
		{
			"id": "aco_hand_crank_gear_whir",
			"pos": Vector3(24.0, 8.8, 14.0),
			"role": "acoustic_transient",
			"label": "Hand-Crank Dome Rotation Gear Whir (81dBA)",
		},
		{
			"id": "aco_shutter_stop_slam",
			"pos": Vector3(14.0, 21.0, 14.0),
			"role": "acoustic_transient",
			"label": "Dome Skylight Sliding Shutter Stop Slam (86dBA, +51dB)",
		},
		{
			"id": "aco_steel_bell_focus",
			"pos": Vector3(14.0, 10.5, 14.0),
			"role": "acoustic_focus",
			"label": "Steel Dome Bell Acoustic Focus (500-3000Hz Brine Reflection to Center Pier)",
		},
		{
			"id": "aco_steel_deck_step",
			"pos": Vector3(14.0, 8.3, 21.0),
			"role": "acoustic_contrast",
			"label": "Steel-Plate Walkway Step Contrast (64dBA, +29dB)",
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
