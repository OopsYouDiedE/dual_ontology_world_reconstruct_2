@tool
class_name F13AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F13 · 木构过山车排架空腔（S02-07，48x20x24m）第 08/10 声学与 6 端口复合构件：
## 1) 精确挂载 6 个 LiminalPort3D（F13_W_E0, F13_E_E0, F13_N_E1, F13_S_E2, F13_N_Em1, F13_UP_E3）
##    + 条形混凝土靴座 + 铸铁剪刀撑端框 + 可调坡木枕踏步桥实体几何（零无材质网格）。
## 2) 声学混响 Area3D（reverb_zone 组）：ReverbZone_TimberTrestle (REV_1, RT60=1.6s)。
## 3) 3D 声源锚点（木梁风载吱嘎 38dBA、拉升坡棘爪连击、钢轮过弯 90dBA 掩蔽窗口等）。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_02/f13/F13Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_RATCHET_CART_AT_T4 = 1,
	C_JAMMED_CART_BROKEN_CATWALK = 2,
}

@export_enum("A_Canonical", "B_RatchetCartAtT4", "C_JammedCartBrokenCatwalk") var variant_mode: int = 0:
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
var _cart_tier: int = 0
var _jammed: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(48.0, 0.0, 0.0)),
		to_plan(Vector3(48.0, 0.0, 24.0)),
		to_plan(Vector3(0.0, 0.0, 24.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_RATCHET_CART_AT_T4:
			_cart_tier = 4
			_jammed = false
		VariantMode.C_JAMMED_CART_BROKEN_CATWALK:
			_cart_tier = 2
			_jammed = true
		_:
			_cart_tier = 0
			_jammed = false
	_build_ports_and_trestle_frames()
	_build_skeleton_acoustic_stringers()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据棘轮轨道台车档位（T0-T4）与卡滞断桥状态动态刷新 6 端口导通向量
func sync_ports_for_state(cart_tier: int, jammed: bool = false) -> Array[Dictionary]:
	_ensure_port_cache()
	var t := clampi(cart_tier, 0, 4)
	_cart_tier = t
	_jammed = jammed

	var changed: Array[Dictionary] = []
	for pid in ["F13_W_E0", "F13_E_E0", "F13_N_E1", "F13_S_E2", "F13_N_Em1", "F13_UP_E3"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, t, jammed)
		p.dynamic_note = _state_dynamic_note(pid, t, jammed)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"cart_tier": t,
				"jammed": jammed,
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

func _compute_conductance(port_id: String, cart_tier: int, jammed: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F13 第 3 节规范值 + 台车档位 / 断桥动态偏移
	match port_id:
		"F13_W_E0", "F13_E_E0":
			if jammed:
				return PackedFloat32Array([0.55, 1.00, 0.85, 0.98, 0.75])
			return PackedFloat32Array([0.70, 1.00, 0.85, 0.95, 0.65])
		"F13_N_E1":
			if jammed:
				return PackedFloat32Array([0.45, 0.95, 0.80, 0.92, 0.85])
			if cart_tier >= 2:
				return PackedFloat32Array([0.92, 0.95, 0.80, 0.90, 0.55])
			return PackedFloat32Array([0.80, 0.95, 0.80, 0.90, 0.75])
		"F13_S_E2":
			if cart_tier >= 4 and not jammed:
				return PackedFloat32Array([0.95, 1.00, 0.92, 0.92, 0.55])
			if jammed:
				return PackedFloat32Array([0.35, 1.00, 0.90, 0.94, 0.95])
			return PackedFloat32Array([0.75, 1.00, 0.90, 0.90, 0.90])
		"F13_N_Em1":
			return PackedFloat32Array([0.95, 0.95, 0.75, 0.90, 0.10])
		"F13_UP_E3":
			return PackedFloat32Array([0.00, 1.00, 0.95, 0.95, 1.00])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, cart_tier: int, jammed: bool) -> String:
	var tag := "T%d/%s" % [cart_tier, "JAMMED_BROKEN" if jammed else "RATCHET_OK"]
	match port_id:
		"F13_W_E0", "F13_E_E0":
			return "%s | AP_Chasm(24x12) 条形混凝土靴座+铸铁剪刀撑端框+木枕踏步桥" % tag
		"F13_N_E1":
			return "%s | AP_Gallery(6x4) E1 排架检修栈道口" % tag
		"F13_S_E2":
			return "%s | AP_Gallery(6x4) E2 高空轨道台车停靠口（T4 压过向 F16 发 P2）" % tag
		"F13_N_Em1":
			return "%s | AP_Nave(12x8) 底层碎石沟常通防软锁主干道" % tag
		"F13_UP_E3":
			return "%s | AP_Shaft(24x12) 排架顶部过山车拉升坡露天大口" % tag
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
	p.conductance = _compute_conductance(port_id, _cart_tier, _jammed)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _cart_tier, _jammed)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_trestle_frames() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1-2. F13_W_E0 & F13_E_E0: AP_Chasm(24x12)
	_add_liminal_port(ports_group, "F13_W_E0", "W", "E0", Vector3(0.0, 0.0, 12.0), "AP_Chasm", Vector2(24.0, 12.0), PackedStringArray(["ClockPulse", "PressureBus"]))
	_build_trestle_scissor_frame(trans_group, "Transition_F13_W_E0", Vector3(0.5, 0.0, 12.0), 90.0, 20.0, 12.0, 1.10)

	_add_liminal_port(ports_group, "F13_E_E0", "E", "E0", Vector3(48.0, 0.0, 12.0), "AP_Chasm", Vector2(24.0, 12.0), PackedStringArray(["ClockPulse", "PressureBus"]))
	_build_trestle_scissor_frame(trans_group, "Transition_F13_E_E0", Vector3(47.5, 0.0, 12.0), -90.0, 20.0, 12.0, 1.10)

	# 3. F13_N_E1: N / E1 / AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F13_N_E1", "N", "E1", Vector3(24.0, 4.0, 0.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["ClockPulse", "PressureBus"]))
	_build_trestle_scissor_frame(trans_group, "Transition_F13_N_E1", Vector3(24.0, 4.0, 0.5), 0.0, 6.0, 4.0, 1.00)

	# 4. F13_S_E2: S / E2 / AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F13_S_E2", "S", "E2", Vector3(24.0, 8.0, 24.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["ClockPulse", "PressureBus"]))
	_build_trestle_scissor_frame(trans_group, "Transition_F13_S_E2", Vector3(24.0, 8.0, 23.5), 180.0, 6.0, 4.0, 1.00)

	# 5. F13_N_Em1: N / E-1 / AP_Nave(12x8)
	_add_liminal_port(ports_group, "F13_N_Em1", "N", "E-1", Vector3(24.0, -4.0, 0.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["PressureBus"]))
	_build_trestle_scissor_frame(trans_group, "Transition_F13_N_Em1", Vector3(24.0, -4.0, 0.5), 0.0, 12.0, 8.0, 1.10)

	# 6. F13_UP_E3: UP / 18.5m / AP_Shaft(24x12)
	_add_liminal_port(ports_group, "F13_UP_E3", "UP", "E3", Vector3(24.0, 18.5, 12.0), "AP_Shaft", Vector2(24.0, 12.0), PackedStringArray(["ClockPulse", "PressureBus"]))
	_build_trestle_crown_shaft(trans_group, "Transition_F13_UP_E3", Vector3(24.0, 18.5, 12.0), 24.0, 12.0)

## 条形混凝土靴座 + 铸铁剪刀撑端框 + 可调坡木枕踏步桥（局部 +Z 指向排架空腔内）
func _build_trestle_scissor_frame(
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

	var mat_conc := Mats.concrete_boot_wall()
	var mat_pine := Mats.asphalt_dark_pine()
	var mat_walk := Mats.gray_pine_catwalk()
	var mat_edge := Mats.bleached_hardwood_edge()
	var mat_iron := Mats.black_iron_bolt()
	var mat_brass := Mats.brass_brake_lever()
	var mat_plaque := Mats.porcelain_zone_plaque()
	var mat_lamp := Mats.lantern_warm_glow()

	var hw := ap_w * 0.5
	var post_w := 0.55

	# 1) 条形混凝土靴座 + 重木立柱 + 铸铁剪刀撑端框
	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + post_w * 0.5)
		_add_box(root, "ConcreteBootWall_%s" % sname, Vector3(px, 0.45, 0.0), Vector3(post_w + 0.35, 0.90, depth + 0.30), mat_conc, Vector3.ZERO, true)
		_add_box(root, "TimberEndPost_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(post_w, ap_h + 0.5, post_w), mat_pine, Vector3.ZERO, true)
		_add_box(root, "IronScissorBrace_%s" % sname, Vector3(px - side_s * 0.45, ap_h - 0.65, 0.0), Vector3(1.15, 0.18, 0.22), mat_iron, Vector3(0.0, 0.0, side_s * 42.0), false)

	_add_box(root, "TimberPortalBeam", Vector3(0.0, ap_h + 0.28, 0.0), Vector3(ap_w + post_w * 2.0, 0.56, post_w + 0.12), mat_pine, Vector3.ZERO, true)
	# 2) 可调坡木枕踏步桥 + 漂白硬木起跳沿
	_add_box(root, "SleeperStepBridge", Vector3(0.0, -0.10, depth * 0.45), Vector3(minf(ap_w, 6.0), 0.22, 1.25), mat_walk, Vector3.ZERO, true)
	_add_box(root, "HardwoodEdgeNosings", Vector3(0.0, 0.02, depth * 0.45 + 0.58), Vector3(minf(ap_w, 6.0), 0.08, 0.14), mat_edge, Vector3(45.0, 0.0, 0.0), false)
	# 3) 区间白瓷编号牌 + 黄铜制动柄 + 煤气灯笼
	_add_box(root, "BrassPlaqueBacking", Vector3(0.0, ap_h + 0.28, 0.38), Vector3(1.40, 0.36, 0.06), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "PorcelainZonePlaque", Vector3(0.0, ap_h + 0.28, 0.41), Vector3(1.26, 0.26, 0.04), mat_plaque, Vector3.ZERO, false, false)
	_add_cyl(root, "TrestleGasLantern", Vector3(hw - 0.35, ap_h - 0.35, 0.40), 0.14, 0.24, mat_lamp, Vector3.ZERO, 12, false)

## UP / 18.5m 排架顶部 24x12m 露天轨框
func _build_trestle_crown_shaft(parent: Node3D, crown_name: String, center: Vector3, w: float, d: float) -> void:
	var root := Node3D.new()
	root.name = crown_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_pine := Mats.asphalt_dark_pine()
	var mat_iron := Mats.black_iron_bolt()
	var mat_car := Mats.redwood_coaster_car()
	var hw := w * 0.5
	var hd := d * 0.5
	_add_box(root, "CrownBeam_N", Vector3(0.0, 0.0, -hd), Vector3(w + 0.6, 0.55, 0.55), mat_pine, Vector3.ZERO, true)
	_add_box(root, "CrownBeam_S", Vector3(0.0, 0.0, hd), Vector3(w + 0.6, 0.55, 0.55), mat_pine, Vector3.ZERO, true)
	_add_box(root, "CrownBeam_W", Vector3(-hw, 0.0, 0.0), Vector3(0.55, 0.55, d), mat_pine, Vector3.ZERO, true)
	_add_box(root, "CrownBeam_E", Vector3(hw, 0.0, 0.0), Vector3(0.55, 0.55, d), mat_pine, Vector3.ZERO, true)
	_add_box(root, "TrackStringer_N", Vector3(0.0, 0.28, -1.2), Vector3(w, 0.26, 0.28), mat_car, Vector3.ZERO, false)
	_add_box(root, "TrackStringer_S", Vector3(0.0, 0.28, 1.2), Vector3(w, 0.26, 0.28), mat_iron, Vector3.ZERO, false)

## 骨架传导主梁与防倒退棘爪波导实体件
func _build_skeleton_acoustic_stringers() -> void:
	var group := _make_group("SkeletonAcousticStringers")
	var mat_iron := Mats.black_iron_bolt()
	var mat_grease := Mats.grease_drop_mark()
	_add_box(group, "RatchetRackBeam", Vector3(24.0, 12.2, 12.0), Vector3(44.0, 0.24, 0.36), mat_iron, Vector3.ZERO, false, false)
	_add_box(group, "GreaseDropBand_Mid", Vector3(24.0, 0.04, 12.0), Vector3(12.0, 0.04, 1.8), mat_grease, Vector3.ZERO, false, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_TimberTrestle"
	area.position = Vector3(24.0, 9.0, 12.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_1"
	area.reverb_bus_amount = 0.35
	area.reverb_bus_uniformity = 0.72
	area.add_to_group(&"reverb_zone")
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F13")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_1")
	area.set_meta(&"rt60_seconds", 1.6)
	area.set_meta(&"room_size", 0.54)
	area.set_meta(&"damping", 0.68)
	area.set_meta(&"wet", 0.35)
	area.set_meta(&"predelay_msec", 34.0)
	area.set_meta(&"noise_floor_dba", 38.0)

	var col := CollisionShape3D.new()
	col.name = "TimberTrestleBox"
	var box := BoxShape3D.new()
	box.size = Vector3(46.0, 22.0, 22.0)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_timber_wind_creak",
			"pos": Vector3(24.0, 8.0, 12.0),
			"role": "acoustic_ambient",
			"label": "Heavy Timber Trestle Wind-Load Creak (38dBA Floor)",
		},
		{
			"id": "aco_lift_hill_ratchet",
			"pos": Vector3(14.0, 12.2, 12.0),
			"role": "acoustic_waveguide",
			"label": "Lift-Hill Anti-Rollback Ratchet Clatter (800-2000Hz, 8-12s Beam Warning)",
		},
		{
			"id": "aco_steel_wheel_mask",
			"pos": Vector3(32.0, 14.5, 12.0),
			"role": "acoustic_masking",
			"label": "Overhead Steel-Wheel Curve Roar (90dBA, +52dB, 4s Acoustic Mask Window)",
		},
		{
			"id": "aco_sleeper_footstep",
			"pos": Vector3(24.0, 4.3, 4.0),
			"role": "acoustic_contrast",
			"label": "Timber Sleeper Footstep Contrast (65dBA, +27dB)",
		},
		{
			"id": "aco_bolt_snap_transient",
			"pos": Vector3(24.0, 8.4, 20.0),
			"role": "acoustic_transient",
			"label": "Track-Clamp Iron Bolt Snap (74dBA)",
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
