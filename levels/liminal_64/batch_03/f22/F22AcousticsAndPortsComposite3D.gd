@tool
class_name F22AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F22 · 可沉降模块化浮桥与木桩码头网（S09-07，32x16x40m）第 08/10 声学与 8 端口复合构件：
## 统一坐标系：X in [0..32m], Y in [-4..+12m], Z in [0..40m]。
## 1) 精确挂载 8 个 LiminalPort3D（F22_N_E0, F22_S_E0, F22_E_E0, F22_W_E0, F22_N_E1,
##    F22_E_Em1, F22_W_Em1, F22_UP_E3）+ 铰接钢木浮动引坡、群桩系缆墩与护舷实体几何（零无材质网格）。
## 2) 公开方法 update_dynamic_conductance(water_tier: int)（浮桥沉降时 E0 端口 nav->0.20）。
## 3) 真实 Area3D 混响区（reverb_zone 组，REV_0, RT60=1.0s）+ 薄层水面与浮箱共鸣腔声源锚点。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_03/f22/F22Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_HIGH_TIDE_W3 = 1,
	C_SUNKEN_PONTOON_LOW_TIDE = 2,
}

@export_enum("A_Canonical", "B_HighTideW3", "C_SunkenPontoonLowTide") var variant_mode: int = 0:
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
var _ramp_pivots: Array[Node3D] = []
var _water_tier: int = 2

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(32.0, 0.0, 0.0)),
		to_plan(Vector3(32.0, 0.0, 40.0)),
		to_plan(Vector3(0.0, 0.0, 40.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	_ramp_pivots.clear()
	match variant_mode:
		VariantMode.B_HIGH_TIDE_W3:
			_water_tier = 3
		VariantMode.C_SUNKEN_PONTOON_LOW_TIDE:
			_water_tier = 0
		_:
			_water_tier = 2
	_build_ports_and_pile_bollards()
	_build_harbor_acoustic_resonance_cavity()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据离散水位档位（0=W0沉降坐底, 1=W1低潮, 2=W2标准, 3=W3高潮齐平）动态刷新 8 个端口导通向量
func update_dynamic_conductance(water_tier: int) -> Array[Dictionary]:
	_ensure_port_cache()
	var w := clampi(water_tier, 0, 3)
	_water_tier = w

	var changed: Array[Dictionary] = []
	for pid in [
		"F22_N_E0", "F22_S_E0", "F22_E_E0", "F22_W_E0",
		"F22_N_E1", "F22_E_Em1", "F22_W_Em1", "F22_UP_E3",
	]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, w)
		p.dynamic_note = _state_dynamic_note(pid, w)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"water_tier": w,
			})

	# 随水位自动俯仰铰接钢木浮动引坡
	var ramp_pitch := 10.0 if w == 0 else (-8.0 if w >= 3 else 0.0)
	for rp in _ramp_pivots:
		if is_instance_valid(rp):
			rp.rotation_degrees.x = ramp_pitch

	return changed

func sync_ports_for_state(water_tier: int) -> Array[Dictionary]:
	return update_dynamic_conductance(water_tier)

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

func _compute_conductance(port_id: String, water_tier: int) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F22 第 3 节规范值；浮桥沉降（W0）时 E0 端口 nav->0.20
	if port_id in ["F22_N_E0", "F22_S_E0", "F22_E_E0", "F22_W_E0"]:
		if water_tier == 0:
			return PackedFloat32Array([0.20, 1.00, 1.00, 0.90, 0.65])
		if water_tier >= 3:
			return PackedFloat32Array([0.95, 1.00, 1.00, 0.85, 0.25])
		return PackedFloat32Array([0.80, 1.00, 1.00, 0.85, 0.40])
	if port_id == "F22_N_E1":
		return PackedFloat32Array([0.95, 0.95, 0.95, 0.85, 0.65])
	if port_id in ["F22_E_Em1", "F22_W_Em1"]:
		if water_tier == 0:
			return PackedFloat32Array([0.85, 1.00, 0.95, 0.85, 0.10])
		return PackedFloat32Array([0.30, 1.00, 0.95, 0.90, 0.15])
	if port_id == "F22_UP_E3":
		return PackedFloat32Array([0.00, 1.00, 1.00, 0.90, 1.00])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, water_tier: int) -> String:
	var tag := "W%d/%s" % [water_tier, "SUNKEN_PONTOON" if water_tier == 0 else ("HIGH_TIDE" if water_tier >= 3 else "FLOATING")]
	if port_id.ends_with("_E0"):
		return "%s | AP_Nave(12x8) 铰接钢木浮动引坡+群桩系缆墩（沉降时 nav->0.20）" % tag
	if port_id == "F22_N_E1":
		return "%s | AP_Gallery(6x4) 绞盘货栈高廊常通口" % tag
	if port_id.ends_with("_Em1"):
		return "%s | AP_Chasm(24x12) 潮汐港池航道（W0 露滩涂沉船暗道）" % tag
	return "%s | AP_Shaft(24x24) 露天潮汐港池顶口" % tag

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
	p.conductance = _compute_conductance(port_id, _water_tier)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _water_tier)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_pile_bollards() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1-4. E0 四向 AP_Nave(12x8)
	var e0_defs: Array[Dictionary] = [
		{"id": "F22_N_E0", "face": "N", "pos": Vector3(16.0, 0.0, 0.0), "orig": Vector3(16.0, 0.0, 0.6), "yaw": 0.0},
		{"id": "F22_S_E0", "face": "S", "pos": Vector3(16.0, 0.0, 40.0), "orig": Vector3(16.0, 0.0, 39.4), "yaw": 180.0},
		{"id": "F22_E_E0", "face": "E", "pos": Vector3(32.0, 0.0, 20.0), "orig": Vector3(31.4, 0.0, 20.0), "yaw": -90.0},
		{"id": "F22_W_E0", "face": "W", "pos": Vector3(0.0, 0.0, 20.0), "orig": Vector3(0.6, 0.0, 20.0), "yaw": 90.0},
	]
	for item in e0_defs:
		var pid := String(item["id"])
		_add_liminal_port(ports_group, pid, String(item["face"]), "E0", item["pos"] as Vector3, "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "PressureBus"]))
		_build_pier_bollard_and_hinged_ramp(trans_group, "Transition_" + pid, item["orig"] as Vector3, float(item["yaw"]), 10.0, 4.5, true)

	# 5. F22_N_E1: N / E1(+4m) 货栈高廊 AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F22_N_E1", "N", "E1", Vector3(16.0, 4.0, 0.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["PressureBus"]))
	_build_pier_bollard_and_hinged_ramp(trans_group, "Transition_F22_N_E1", Vector3(16.0, 4.0, 0.6), 0.0, 6.0, 4.0, false)

	# 6-7. F22_E_Em1 & F22_W_Em1: E,W / E-1(-4m) 航道 AP_Chasm(24x12)
	_add_liminal_port(ports_group, "F22_E_Em1", "E", "E-1", Vector3(32.0, -4.0, 20.0), "AP_Chasm", Vector2(24.0, 12.0), PackedStringArray(["WaterBus"]))
	_add_liminal_port(ports_group, "F22_W_Em1", "W", "E-1", Vector3(0.0, -4.0, 20.0), "AP_Chasm", Vector2(24.0, 12.0), PackedStringArray(["WaterBus"]))

	# 8. F22_UP_E3: UP / 港池顶(+12m) AP_Shaft(24x24)
	_add_liminal_port(ports_group, "F22_UP_E3", "UP", "E3", Vector3(16.0, 12.0, 20.0), "AP_Shaft", Vector2(24.0, 24.0), PackedStringArray(["WaterBus"]))

## 群桩系缆墩 + 麻绳护舷 + 铰接钢木浮动引坡 + 白瓷潮位尺（局部 +Z 指向港池内）
func _build_pier_bollard_and_hinged_ramp(
	parent: Node3D,
	pier_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	with_floating_ramp: bool
) -> void:
	var root := Node3D.new()
	root.name = pier_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_pile := Mats.tarred_oak_pile()
	var mat_deck := Mats.weathered_oak_deck()
	var mat_beam := Mats.salt_frosted_beam()
	var mat_fender := Mats.hemp_rope_and_fender()
	var mat_algae := Mats.algae_tide_ring()
	var mat_valve := Mats.brass_air_valve()
	var mat_gauge := Mats.porcelain_tide_gauge()
	var mat_lamp := Mats.bollard_gaslamp_glow()

	var hw := ap_w * 0.5

	# 1) 左右焦油橡木群桩系缆墩 + 麻绳护舷 + 藻类潮位环
	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + 0.55)
		_add_cyl(root, "MooringPile_%s" % sname, Vector3(px, 0.5, 0.0), 0.34, 7.2, mat_pile, Vector3.ZERO, 12, true)
		_add_cyl(root, "HempFender_%s" % sname, Vector3(px, 0.9, 0.32), 0.42, 0.85, mat_fender, Vector3.ZERO, 12, false)
		_add_cyl(root, "AlgaeTideRing_%s" % sname, Vector3(px, -0.4, 0.0), 0.36, 0.45, mat_algae, Vector3.ZERO, 12, false)
		_add_cyl(root, "BollardGasLamp_%s" % sname, Vector3(px, 4.25, 0.0), 0.16, 0.32, mat_lamp, Vector3.ZERO, 12, false)

	# 2) 白瓷潮位尺与黄铜压载气阀
	_add_box(root, "PorcelainTideGauge", Vector3(hw + 0.55, 2.0, 0.42), Vector3(0.32, 1.45, 0.05), mat_gauge, Vector3.ZERO, false, false)
	_add_cyl(root, "BrassBallastAirValve", Vector3(-hw - 0.55, 1.8, 0.42), 0.18, 0.16, mat_valve, Vector3(90.0, 0.0, 0.0), 12, false)

	# 3) 铰接钢木浮动引坡（随水位自动俯仰）
	if with_floating_ramp:
		var pivot := Node3D.new()
		pivot.name = "HingedFloatingRamp"
		pivot.position = Vector3(0.0, 0.0, 0.30)
		pivot.rotation_degrees.x = 10.0 if _water_tier == 0 else (-8.0 if _water_tier >= 3 else 0.0)
		pivot.set_meta(GENERATED_META, true)
		root.add_child(pivot)
		_ramp_pivots.append(pivot)

		var ramp_w := minf(ap_w - 0.4, 4.8)
		_add_box(pivot, "RampOakDeck", Vector3(0.0, 0.0, 1.10), Vector3(ramp_w, 0.24, 2.20), mat_deck, Vector3.ZERO, true)
		_add_box(pivot, "RampSaltCurb_L", Vector3(-ramp_w * 0.5 + 0.12, 0.18, 1.10), Vector3(0.22, 0.22, 2.20), mat_beam, Vector3.ZERO, false)
		_add_box(pivot, "RampSaltCurb_R", Vector3(ramp_w * 0.5 - 0.12, 0.18, 1.10), Vector3(0.22, 0.22, 2.20), mat_beam, Vector3.ZERO, false)
	else:
		_add_box(root, "WarehouseBrickLintel", Vector3(0.0, ap_h + 0.30, 0.0), Vector3(ap_w + 1.6, 0.65, 0.90), Mats.warehouse_brick(), Vector3.ZERO, true)
		_add_box(root, "GalleryOakThreshold", Vector3(0.0, -0.08, 0.0), Vector3(ap_w, 0.18, 1.10), mat_deck, Vector3.ZERO, true)

## 薄层港池水面导管与浮箱排气共鸣腔
func _build_harbor_acoustic_resonance_cavity() -> void:
	var group := _make_group("HarborAcousticCavity")
	_add_box(group, "HarborWaterSurface", Vector3(16.0, -1.2, 20.0), Vector3(31.2, 0.20, 39.2), Mats.harbor_water(), Vector3.ZERO, false, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_TidalPierGrid"
	area.position = Vector3(16.0, 4.0, 20.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_0"
	area.reverb_bus_amount = 0.28
	area.reverb_bus_uniformity = 0.68
	area.add_to_group(&"reverb_zone")
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F22")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_0")
	area.set_meta(&"rt60_seconds", 1.0)
	area.set_meta(&"room_size", 0.36)
	area.set_meta(&"damping", 0.55)
	area.set_meta(&"wet", 0.28)
	area.set_meta(&"predelay_msec", 26.0)
	area.set_meta(&"noise_floor_dba", 38.0)
	area.set_meta(&"hinge_pin_dba", 81.0)
	area.set_meta(&"sink_exhaust_valve_dba", 86.0)

	var col := CollisionShape3D.new()
	col.name = "TidalPierGridBox"
	var box := BoxShape3D.new()
	box.size = Vector3(30.5, 16.0, 38.5)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_tide_pile_slap",
			"pos": Vector3(16.0, -0.5, 20.0),
			"role": "acoustic_ambient",
			"label": "Tidal Pile Slap, Pontoon Thud & Anchor Chain Floor (38dBA)",
		},
		{
			"id": "aco_hinge_iron_pin_clank",
			"pos": Vector3(16.0, 0.3, 4.0),
			"role": "acoustic_transient",
			"label": "Hinged Ramp Iron-Pin Lock Clank (81dBA)",
		},
		{
			"id": "aco_sink_exhaust_valve_burst",
			"pos": Vector3(16.0, 0.2, 20.0),
			"role": "acoustic_prewarning",
			"label": "Pontoon Ballast Exhaust Valve Burst (86dBA, 90-350Hz 4-6s Sink Alert)",
		},
		{
			"id": "aco_water_layer_waveguide",
			"pos": Vector3(8.0, -0.8, 20.0),
			"role": "acoustic_waveguide",
			"label": "Thin Water-Layer & Pontoon Cavity Chain-Resonance Waveguide",
		},
		{
			"id": "aco_pontoon_deck_step",
			"pos": Vector3(24.0, 0.4, 20.0),
			"role": "acoustic_contrast",
			"label": "Hollow Pontoon Deck Footstep Contrast (66dBA, +28dB)",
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
