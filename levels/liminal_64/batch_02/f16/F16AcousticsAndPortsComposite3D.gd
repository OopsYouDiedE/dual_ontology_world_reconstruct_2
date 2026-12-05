@tool
class_name F16AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F16 · 360° 螺旋穿山铁路隧道（S08-08，36x36x16m）第 08/10 声学与 5 端口复合构件：
## 1) 精确挂载 5 个 LiminalPort3D（F16_W_Em1, F16_W_E1, F16_E_E0, F16_S_E0, F16_UP_E3）
##    + 双层叠摞粗琢花岗岩护坡洞门、缓和纵坡道砟楔块与红铜气压回流管（零无材质网格）。
## 2) 声学混响 Area3D（reverb_zone 组）：ReverbZone_SpiralTunnelTube (REV_2, RT60=3.6s)。
## 3) 3D 声源锚点（岩缝渗水与风压驻波 36dBA、钢轨多普勒啸叫、远方机车汽笛 94dBA 等）。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_02/f16/F16Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_FLOOD_GATE_CLOSED_K3 = 1,
	C_PHASE_SHIFT_COLLAPSE = 2,
}

@export_enum("A_Canonical", "B_FloodGateClosedK3", "C_PhaseShiftCollapse") var variant_mode: int = 0:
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
var _trolley_idx: int = 0
var _flood_gate_closed: bool = false
var _phase_collapsed: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(36.0, 0.0, 0.0)),
		to_plan(Vector3(36.0, 0.0, 36.0)),
		to_plan(Vector3(0.0, 0.0, 36.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_FLOOD_GATE_CLOSED_K3:
			_trolley_idx = 3
			_flood_gate_closed = true
			_phase_collapsed = false
		VariantMode.C_PHASE_SHIFT_COLLAPSE:
			_trolley_idx = 1
			_flood_gate_closed = false
			_phase_collapsed = true
		_:
			_trolley_idx = 0
			_flood_gate_closed = false
			_phase_collapsed = false
	_build_ports_and_tunnel_portals()
	_build_curved_waveguide_hardware()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据螺旋检修台车档位（K0-K3）、下洞口防洪铁闸状态与相移塌方状态刷新 5 端口导通向量
func sync_ports_for_state(trolley_idx: int, flood_gate_closed: bool, phase_collapsed: bool = false) -> Array[Dictionary]:
	_ensure_port_cache()
	var k := clampi(trolley_idx, 0, 3)
	_trolley_idx = k
	_flood_gate_closed = flood_gate_closed
	_phase_collapsed = phase_collapsed

	var changed: Array[Dictionary] = []
	for pid in ["F16_W_Em1", "F16_W_E1", "F16_E_E0", "F16_S_E0", "F16_UP_E3"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, k, flood_gate_closed, phase_collapsed)
		p.dynamic_note = _state_dynamic_note(pid, k, flood_gate_closed, phase_collapsed)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"trolley_idx": k,
				"flood_gate_closed": flood_gate_closed,
				"phase_collapsed": phase_collapsed,
			})

	var gate := get_node_or_null("PortTransitions/Transition_F16_W_Em1/FloodGateShutter")
	if gate is Node3D:
		(gate as Node3D).visible = flood_gate_closed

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

func _compute_conductance(port_id: String, trolley_idx: int, flood_gate_closed: bool, phase_collapsed: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F16 第 3 节规范值 + 防洪闸 / 相移塌方动态偏移
	match port_id:
		"F16_W_Em1":
			if flood_gate_closed:
				return PackedFloat32Array([0.10, 0.25, 0.10, 0.70, 0.05])
			if phase_collapsed:
				return PackedFloat32Array([0.45, 0.65, 0.25, 0.85, 0.15])
			return PackedFloat32Array([0.95, 0.90, 0.55, 0.95, 0.05])
		"F16_W_E1":
			if trolley_idx >= 3 and not phase_collapsed:
				return PackedFloat32Array([1.00, 0.90, 0.62, 0.95, 0.20])
			if phase_collapsed:
				return PackedFloat32Array([0.55, 0.75, 0.35, 0.88, 0.35])
			return PackedFloat32Array([0.95, 0.90, 0.55, 0.95, 0.25])
		"F16_E_E0":
			return PackedFloat32Array([0.90, 0.85, 0.70, 0.90, 0.40])
		"F16_S_E0":
			if phase_collapsed:
				return PackedFloat32Array([0.85, 0.55, 0.30, 0.80, 0.05])
			return PackedFloat32Array([1.00, 0.60, 0.35, 0.75, 0.05])
		"F16_UP_E3":
			return PackedFloat32Array([0.00, 0.95, 0.50, 0.90, 1.00])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, trolley_idx: int, flood_gate_closed: bool, phase_collapsed: bool) -> String:
	var tag := "K%d/%s%s" % [
		trolley_idx,
		"FLOOD_GATE_CLOSED" if flood_gate_closed else "GATE_OPEN",
		"/PHASE_COLLAPSE" if phase_collapsed else ""
	]
	match port_id:
		"F16_W_Em1":
			return "%s | AP_Nave(12x8) 下洞口（与上洞口同向叠摞差 8m；W3 降防洪铁闸锁闭）" % tag
		"F16_W_E1":
			return "%s | AP_Nave(12x8) 上洞口（双层叠摞粗琢花岗岩护坡洞门）" % tag
		"F16_E_E0":
			return "%s | AP_Gallery(6x4) 半山崖壁采光检修窗洞" % tag
		"F16_S_E0":
			return "%s | AP_Door(2.4x3.2) 勘探支洞常通门" % tag
		"F16_UP_E3":
			return "%s | AP_Shaft(D6) 中央排烟竖井口" % tag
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
	p.conductance = _compute_conductance(port_id, _trolley_idx, _flood_gate_closed, _phase_collapsed)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _trolley_idx, _flood_gate_closed, _phase_collapsed)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_tunnel_portals() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1. F16_W_Em1: W / E-1(-4m) / AP_Nave(12x8) — 下洞口（带防洪铁闸）
	_add_liminal_port(ports_group, "F16_W_Em1", "W", "E-1", Vector3(0.0, -4.0, 18.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "PressureBus", "ClockPulse"]))
	_build_granite_tunnel_portal(trans_group, "Transition_F16_W_Em1", Vector3(0.6, -4.0, 18.0), 90.0, 12.0, 8.0, 1.35, true)

	# 2. F16_W_E1: W / E1(+4m) / AP_Nave(12x8) — 上洞口（与下洞口垂直叠摞差 8m）
	_add_liminal_port(ports_group, "F16_W_E1", "W", "E1", Vector3(0.0, 4.0, 18.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["PressureBus", "ClockPulse"]))
	_build_granite_tunnel_portal(trans_group, "Transition_F16_W_E1", Vector3(0.6, 4.0, 18.0), 90.0, 12.0, 8.0, 1.35, false)

	# 3. F16_E_E0: E / E0(0m) / AP_Gallery(6x4) — 半山崖壁采光检修窗洞
	_add_liminal_port(ports_group, "F16_E_E0", "E", "E0", Vector3(36.0, 0.0, 18.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["PressureBus"]))
	_build_granite_tunnel_portal(trans_group, "Transition_F16_E_E0", Vector3(35.4, 0.0, 18.0), -90.0, 6.0, 4.0, 1.20, false)

	# 4. F16_S_E0: S / E0(0m) / AP_Door(2.4x3.2) — 勘探支洞
	_add_liminal_port(ports_group, "F16_S_E0", "S", "E0", Vector3(18.0, 0.0, 36.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["WaterBus", "PressureBus"]))
	_build_granite_tunnel_portal(trans_group, "Transition_F16_S_E0", Vector3(18.0, 0.0, 35.4), 180.0, 2.4, 3.2, 1.15, false)

	# 5. F16_UP_E3: UP / E3(+12m) / AP_Shaft(D6) — 中央排烟竖井口
	_add_liminal_port(ports_group, "F16_UP_E3", "UP", "E3", Vector3(18.0, 12.0, 18.0), "AP_Shaft", Vector2(6.0, 6.0), PackedStringArray(["PressureBus"]))
	_build_exhaust_shaft_collar(trans_group, "Transition_F16_UP_E3", Vector3(18.0, 12.0, 18.0), 3.0)

## 粗琢花岗岩护坡洞门 + 缓和纵坡道砟楔块 + 白瓷里程牌与红绿信号灯（局部 +Z 指向隧道内）
func _build_granite_tunnel_portal(
	parent: Node3D,
	portal_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float,
	with_flood_gate: bool
) -> void:
	var root := Node3D.new()
	root.name = portal_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_lining := Mats.wet_granite_lining()
	var mat_coping := Mats.pale_refuge_coping()
	var mat_steel := Mats.soot_arch_steel()
	var mat_ballast := Mats.crushed_ballast()
	var mat_sleeper := Mats.creosote_sleeper()
	var mat_brass := Mats.brass_phone_box()
	var mat_km := Mats.porcelain_km_marker()
	var mat_alkali := Mats.white_alkali_stain()
	var mat_lamp := Mats.semaphore_red_glow() if (_flood_gate_closed or _phase_collapsed) else Mats.signal_lamp_glow()

	var hw := ap_w * 0.5
	var pier_w := 1.05

	# 1) 左右粗琢花岗岩护坡洞门翼墩 + 渗水白碱痕
	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + pier_w * 0.5)
		_add_box(root, "GranitePortalPier_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.90, depth), mat_lining, Vector3.ZERO, true)
		_add_box(root, "AlkaliSeepage_%s" % sname, Vector3(px - side_s * 0.45, ap_h * 0.45, depth * 0.44), Vector3(0.16, ap_h * 0.55, 0.14), mat_alkali, Vector3.ZERO, false, false)

	# 2) 马蹄形花岗岩洞门拱眉 + 烟熏钢拱肋
	_add_box(root, "GranitePortalHeadwall", Vector3(0.0, ap_h + 0.45, 0.0), Vector3(ap_w + pier_w * 2.0, 0.90, depth + 0.16), mat_lining, Vector3.ZERO, true)
	_add_box(root, "PalePortalCoping", Vector3(0.0, ap_h + 0.96, 0.0), Vector3(ap_w + pier_w * 2.0 + 0.30, 0.24, depth + 0.32), mat_coping, Vector3.ZERO, false)
	_add_box(root, "SootSteelArchRib", Vector3(0.0, ap_h - 0.14, depth * 0.42), Vector3(ap_w, 0.28, 0.30), mat_steel, Vector3.ZERO, true)

	# 3) 缓和纵坡道砟楔块 + 杂酚油枕木
	_add_box(root, "BallastGradeWedge", Vector3(0.0, -0.10, 0.0), Vector3(ap_w, 0.22, depth + 0.30), mat_ballast, Vector3.ZERO, true)
	for si in range(3):
		var sz := -0.45 + float(si) * 0.45
		_add_box(root, "CreosoteSleeper_%d" % si, Vector3(0.0, 0.04, sz), Vector3(minf(ap_w - 0.8, 2.8), 0.14, 0.22), mat_sleeper, Vector3.ZERO, false)

	# 4) 白瓷里程牌 + 黄铜应急电话箱 + 信号臂板灯
	_add_box(root, "PorcelainKmMarker", Vector3(0.0, ap_h + 0.45, depth * 0.60), Vector3(1.35, 0.32, 0.05), mat_km, Vector3.ZERO, false, false)
	_add_box(root, "BrassEmergencyPhoneBox", Vector3(hw + 0.42, 1.55, depth * 0.56), Vector3(0.38, 0.55, 0.24), mat_brass, Vector3.ZERO, false)
	_add_cyl(root, "TunnelSignalLamp", Vector3(-hw - 0.42, ap_h - 0.55, depth * 0.58), 0.16, 0.28, mat_lamp, Vector3.ZERO, 12, false)

	if with_flood_gate:
		var gate := _add_box(root, "FloodGateShutter", Vector3(0.0, 2.0, 0.18), Vector3(ap_w - 0.3, 4.0, 0.45), mat_steel, Vector3.ZERO, true)
		gate.visible = _flood_gate_closed
		var trench := _add_box(root, "PortalTrenchWater", Vector3(-hw + 0.55, 0.06, 0.0), Vector3(0.75, 0.12, depth + 0.25), Mats.trench_water(), Vector3.ZERO, false, false)
		trench.visible = _flood_gate_closed

## UP / 中央排烟竖井口 D6（12 段花岗岩与烟熏钢环）
func _build_exhaust_shaft_collar(parent: Node3D, collar_name: String, center: Vector3, radius: float) -> void:
	var root := Node3D.new()
	root.name = collar_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_lining := Mats.wet_granite_lining()
	var mat_steel := Mats.soot_arch_steel()
	var segs := 12
	var step_ang := TAU / float(segs)
	var chord := 2.0 * radius * sin(step_ang * 0.5) + 0.18
	for i in range(segs):
		var ang := float(i) * step_ang
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var yaw := -rad_to_deg(ang) + 90.0
		_add_box(root, "ExhaustCurb_%02d" % i, dir * radius, Vector3(chord, 0.72, 0.55), mat_lining, Vector3(0.0, yaw, 0.0), true)
	_add_box(root, "ExhaustGrateBar_X", Vector3(0.0, 0.20, 0.0), Vector3(radius * 1.9, 0.22, 0.24), mat_steel, Vector3.ZERO, false)
	_add_box(root, "ExhaustGrateBar_Z", Vector3(0.0, 0.20, 0.0), Vector3(0.24, 0.22, radius * 1.9), mat_steel, Vector3.ZERO, false)

## 螺旋拱顶红铜气压回流管与钢轨弯曲声导管实体件
func _build_curved_waveguide_hardware() -> void:
	var group := _make_group("CurvedWaveguideHardware")
	var mat_pipe := Mats.copper_air_pipe()
	var mat_km := Mats.porcelain_km_marker()
	var segs := 12
	var r := 12.0
	var step_ang := TAU / float(segs)
	for i in range(segs):
		var ang := float(i) * step_ang
		var y := -1.0 + (float(i) / float(segs)) * 8.0
		var pos := Vector3(18.0 + cos(ang) * r, y + 3.2, 18.0 + sin(ang) * r)
		var yaw := -rad_to_deg(ang) + 90.0
		_add_cyl(group, "CopperAirReturnPipe_%02d" % i, pos, 0.12, 6.2, mat_pipe, Vector3(0.0, yaw, 90.0), 10, false)
		if i % 3 == 0:
			_add_box(group, "VaultKmPlaque_%02d" % i, pos + Vector3(0.0, -0.5, 0.0), Vector3(0.85, 0.26, 0.05), mat_km, Vector3(0.0, yaw, 0.0), false, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_SpiralTunnelTube"
	area.position = Vector3(18.0, 4.0, 18.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_2"
	area.reverb_bus_amount = 0.58
	area.reverb_bus_uniformity = 0.86
	area.add_to_group(&"reverb_zone")
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F16")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_2")
	area.set_meta(&"rt60_seconds", 3.6)
	area.set_meta(&"room_size", 0.84)
	area.set_meta(&"damping", 0.34)
	area.set_meta(&"wet", 0.58)
	area.set_meta(&"predelay_msec", 68.0)
	area.set_meta(&"noise_floor_dba", 36.0)

	var col := CollisionShape3D.new()
	col.name = "SpiralTunnelTubeCyl"
	var cyl := CylinderShape3D.new()
	cyl.radius = 16.5
	cyl.height = 16.0
	col.shape = cyl
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_seepage_standing_wave",
			"pos": Vector3(18.0, 0.5, 30.0),
			"role": "acoustic_ambient",
			"label": "Rock-Crack Seepage & Portal Wind-Pressure Standing Wave (36dBA Floor)",
		},
		{
			"id": "aco_rail_doppler_whine",
			"pos": Vector3(30.0, 1.0, 18.0),
			"role": "acoustic_waveguide",
			"label": "Curved Steel-Rail HF Doppler Whine (1.0-2.8kHz, 12-18s Train Pre-Warning)",
		},
		{
			"id": "aco_distant_loco_whistle",
			"pos": Vector3(6.0, 4.5, 18.0),
			"role": "acoustic_transient",
			"label": "Distant Locomotive Whistle Amplified by Curved Lining (94dBA, +58dB)",
		},
		{
			"id": "aco_signal_box_clack",
			"pos": Vector3(18.0, 4.2, 6.0),
			"role": "acoustic_transient",
			"label": "Relay Signal-Box Relay Clack (77dBA)",
		},
		{
			"id": "aco_ballast_step_waveguide",
			"pos": Vector3(18.0, -3.5, 29.0),
			"role": "acoustic_contrast",
			"label": "Ballast Step Outer-Arc Waveguide Contrast (64dBA, +28dB)",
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
