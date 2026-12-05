@tool
class_name F05AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F05 · 矿井提升井架与科佩双笼对重井（S06-09，20x36x32m）第 08/10 声学与 6 端口复合构件：
## 1) 6 个 3D 开放截面 LiminalPort3D（F05_N_E0, F05_S_E0, F05_E_Em1, F05_W_E2, F05_UP_E3, F05_DN_Em1）
##    + 可变坡度矿车轨距渡桥（吸收 0-20cm 轨差）+ A 字钢桁架靴座柱墩实体几何（零占位）。
## 2) 公开方法 sync_ports_for_state(cage_a_tier: int, aux_unlocked: bool) -> Array[Dictionary]
##    随双笼镜像档位 L0-L3 与副笼解锁状态动态刷新端口 5 通道导通向量并返回变更列表。
## 3) 真实 Area3D 声学混响区（ReverbZone_REV2, RT60=2.5s）+ 烟囱 L 型井底信号铃波导锚点。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_01/f05/F05Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_WATER_BALLAST_L3 = 1,
	C_MID_SHAFT_TRANSFER = 2,
}

@export_enum("A_Canonical", "B_WaterBallastL3", "C_MidShaftTransfer") var variant_mode: int = 0:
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
var _bridge_pivots: Array[Node3D] = []
var _cage_a_tier: int = 0
var _aux_unlocked: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(20.0, 0.0, 0.0)),
		to_plan(Vector3(20.0, 0.0, 32.0)),
		to_plan(Vector3(0.0, 0.0, 32.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	_bridge_pivots.clear()
	match variant_mode:
		VariantMode.B_WATER_BALLAST_L3:
			_cage_a_tier = 3
			_aux_unlocked = false
		VariantMode.C_MID_SHAFT_TRANSFER:
			_cage_a_tier = 1
			_aux_unlocked = true
		_:
			_cage_a_tier = 0
			_aux_unlocked = false
	_build_ports_and_truss_boots()
	_build_chimney_bell_waveguide_hardware()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据主笼 A 档位（0..3，镜像 B 笼为 3-tier）与副笼安全门解锁状态动态刷新 6 个端口导通向量，
## 返回发生变化的端口字典列表：
## [{"port_id": String, "conductance": PackedFloat32Array, "previous_conductance": PackedFloat32Array, "cage_a_tier": int, "aux_unlocked": bool}]
func sync_ports_for_state(cage_a_tier: int, aux_unlocked: bool) -> Array[Dictionary]:
	_ensure_port_cache()
	var tier := clampi(cage_a_tier, 0, 3)
	_cage_a_tier = tier
	_aux_unlocked = aux_unlocked

	var changed: Array[Dictionary] = []
	for pid in ["F05_N_E0", "F05_S_E0", "F05_E_Em1", "F05_W_E2", "F05_UP_E3", "F05_DN_Em1"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, tier, aux_unlocked)
		p.dynamic_note = _state_dynamic_note(pid, tier, aux_unlocked)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"cage_a_tier": tier,
				"aux_unlocked": aux_unlocked,
			})

	var bridge_pitch := -3.5 if tier == 3 else (-1.5 if tier == 1 or tier == 2 else 0.0)
	for bp in _bridge_pivots:
		if is_instance_valid(bp):
			bp.rotation_degrees.x = bridge_pitch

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

func _compute_conductance(port_id: String, cage_a_tier: int, aux_unlocked: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F05 第 3 节标准值 + 双笼镜像档位 / 副笼解锁动态偏移
	var mid_transfer := (cage_a_tier == 1 or cage_a_tier == 2)
	match port_id:
		"F05_N_E0", "F05_S_E0":
			if mid_transfer and aux_unlocked:
				return PackedFloat32Array([0.92, 0.90, 0.85, 0.92, 0.35])
			if cage_a_tier == 3:
				return PackedFloat32Array([0.78, 0.90, 0.85, 0.92, 0.65])
			return PackedFloat32Array([0.85, 0.90, 0.85, 0.90, 0.55])
		"F05_E_Em1":
			if cage_a_tier == 3:
				return PackedFloat32Array([0.98, 0.80, 0.72, 0.88, 0.10])
			return PackedFloat32Array([0.95, 0.80, 0.70, 0.85, 0.15])
		"F05_W_E2":
			if cage_a_tier == 3:
				return PackedFloat32Array([0.95, 0.90, 0.90, 0.85, 0.25])
			if mid_transfer and aux_unlocked:
				return PackedFloat32Array([0.88, 0.90, 0.90, 0.88, 0.55])
			return PackedFloat32Array([0.80, 0.90, 0.90, 0.85, 0.80])
		"F05_UP_E3":
			if cage_a_tier == 3:
				return PackedFloat32Array([0.00, 1.00, 0.95, 0.94, 1.00])
			return PackedFloat32Array([0.00, 1.00, 0.95, 0.90, 1.00])
		"F05_DN_Em1":
			if mid_transfer:
				return PackedFloat32Array([0.00, 0.85, 0.75, 0.92, 1.00])
			return PackedFloat32Array([0.00, 0.85, 0.70, 0.90, 1.00])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, cage_a_tier: int, aux_unlocked: bool) -> String:
	var tag := "A=L%d/B=L%d/%s" % [cage_a_tier, 3 - cage_a_tier, "AUX_OPEN" if aux_unlocked else "AUX_LOCKED"]
	match port_id:
		"F05_N_E0", "F05_S_E0":
			return "%s | AP_Nave(12x8) 可变坡度矿车轨距渡桥（0-20cm 轨差）+ A 字钢桁架靴座柱墩" % tag
		"F05_E_Em1":
			return "%s | AP_Gallery(6x4) 井底马头门矿道与水力配重排水联接" % tag
		"F05_W_E2":
			return "%s | AP_Gallery(6x4) 高架栈桥出车口；A=L3 时平层直通" % tag
		"F05_UP_E3":
			return "%s | AP_Shaft(12x12) A 字井架天轮顶口与烟囱抽风口" % tag
		"F05_DN_Em1":
			return "%s | AP_Shaft(8x6) 双笼对重深井口与 L 型信号铃声波导" % tag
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
	p.conductance = _compute_conductance(port_id, _cage_a_tier, _aux_unlocked)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _cage_a_tier, _aux_unlocked)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_truss_boots() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1. F05_N_E0: N / E0(0m) / AP_Nave(12x8)
	_add_liminal_port(
		ports_group, "F05_N_E0", "N", "E0", Vector3(10.0, 0.0, 0.0),
		"AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "PressureBus"])
	)
	_build_truss_boot_and_minecart_bridge(trans_group, "Transition_F05_N_E0", Vector3(10.0, 0.0, 0.5), 0.0, 12.0, 8.0, 1.35)

	# 2. F05_S_E0: S / E0(0m) / AP_Nave(12x8)
	_add_liminal_port(
		ports_group, "F05_S_E0", "S", "E0", Vector3(10.0, 0.0, 32.0),
		"AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "PressureBus"])
	)
	_build_truss_boot_and_minecart_bridge(trans_group, "Transition_F05_S_E0", Vector3(10.0, 0.0, 31.5), 180.0, 12.0, 8.0, 1.35)

	# 3. F05_E_Em1: E / E-1(-4m) / AP_Gallery(6x4)
	_add_liminal_port(
		ports_group, "F05_E_Em1", "E", "E-1", Vector3(20.0, -4.0, 16.0),
		"AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["WaterBus", "PressureBus"])
	)
	_build_truss_boot_and_minecart_bridge(trans_group, "Transition_F05_E_Em1", Vector3(19.5, -4.0, 16.0), -90.0, 6.0, 4.0, 1.15)

	# 4. F05_W_E2: W / E2(+8m) / AP_Gallery(6x4)
	_add_liminal_port(
		ports_group, "F05_W_E2", "W", "E2", Vector3(0.0, 8.0, 16.0),
		"AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["PressureBus"])
	)
	_build_truss_boot_and_minecart_bridge(trans_group, "Transition_F05_W_E2", Vector3(0.5, 8.0, 16.0), 90.0, 6.0, 4.0, 1.15)

	# 5. F05_UP_E3: UP / 井架顶(+32m) / AP_Shaft(12x12)
	_add_liminal_port(
		ports_group, "F05_UP_E3", "UP", "E3", Vector3(10.0, 32.0, 16.0),
		"AP_Shaft", Vector2(12.0, 12.0), PackedStringArray(["PressureBus"])
	)
	_build_headframe_top_collar(trans_group, "Transition_F05_UP_E3", Vector3(10.0, 32.0, 16.0), 12.0, 12.0)

	# 6. F05_DN_Em1: DOWN / E-1(-4m) / AP_Shaft(8x6)
	_add_liminal_port(
		ports_group, "F05_DN_Em1", "DOWN", "E-1", Vector3(10.0, -4.0, 16.0),
		"AP_Shaft", Vector2(8.0, 6.0), PackedStringArray(["WaterBus", "PressureBus"])
	)
	_build_sump_shaft_collar(trans_group, "Transition_F05_DN_Em1", Vector3(10.0, -4.0, 16.0), 8.0, 6.0)

## A 字钢桁架靴座柱墩 + 可变坡度矿车轨距渡桥（局部 +Z 指向井内）
func _build_truss_boot_and_minecart_bridge(
	parent: Node3D,
	collar_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float
) -> void:
	var root := Node3D.new()
	root.name = collar_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_truss := Mats.soot_steel_truss()
	var mat_brick := Mats.red_brown_brick()
	var mat_conc := Mats.concrete_deck()
	var mat_plank := Mats.pine_plank()
	var mat_rail := Mats.bright_steel_edge()
	var mat_brass := Mats.brass_bell()
	var mat_sign := Mats.porcelain_sign()
	var mat_lamp := Mats.carbide_lamp_lens()

	var hw := ap_w * 0.5
	var boot_w := 1.05

	# 1) A 字钢桁架靴座柱墩（混凝土底座 + 红褐砖墩 + 铆接钢靴座 + 斜撑腿）
	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + boot_w * 0.5)
		_add_box(root, "BootConcreteBase_%s" % sname, Vector3(px, 0.55, 0.0), Vector3(boot_w + 0.30, 1.10, depth + 0.35), mat_conc, Vector3.ZERO, true)
		_add_box(root, "BrickPier_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(boot_w, ap_h + 0.60, depth), mat_brick, Vector3.ZERO, true)
		_add_box(root, "TrussBootPlate_%s" % sname, Vector3(px - side_s * 0.35, 1.25, depth * 0.45), Vector3(0.45, 0.65, 0.55), mat_truss, Vector3.ZERO, true)
		_add_box(root, "AFrameLeg_%s" % sname, Vector3(px - side_s * 0.52, ap_h * 0.55, depth * 0.32), Vector3(0.32, ap_h * 0.88, 0.32), mat_truss, Vector3(0.0, 0.0, side_s * 10.0), true)

	# 顶部格构钢门楣与角撑
	_add_box(root, "TrussPortalHeader", Vector3(0.0, ap_h + 0.32, 0.0), Vector3(ap_w + boot_w * 2.0, 0.64, depth + 0.16), mat_truss, Vector3.ZERO, true)
	_add_box(root, "HeaderKneeBrace_L", Vector3(-hw + 0.55, ap_h - 0.55, 0.0), Vector3(1.10, 0.24, 0.36), mat_truss, Vector3(0.0, 0.0, 45.0), false)
	_add_box(root, "HeaderKneeBrace_R", Vector3(hw - 0.55, ap_h - 0.55, 0.0), Vector3(1.10, 0.24, 0.36), mat_truss, Vector3(0.0, 0.0, -45.0), false)

	# 2) 可变坡度矿车轨距渡桥（铰接轴 + 实心松木钢梁桥板 + 亮钢矿车双轨 + 黄铜调平螺杆）
	var hinge_z := depth * 0.5 + 0.10
	_add_cyl(root, "TransferBridgeHinge", Vector3(0.0, 0.04, hinge_z), 0.06, ap_w - 0.3, mat_truss, Vector3(0.0, 0.0, 90.0), 12, false)
	var bridge_pivot := Node3D.new()
	bridge_pivot.name = "VariableSlopeMinecartBridge"
	bridge_pivot.position = Vector3(0.0, 0.06, hinge_z)
	bridge_pivot.rotation_degrees.x = -3.5 if _cage_a_tier == 3 else (-1.5 if _cage_a_tier == 1 or _cage_a_tier == 2 else 0.0)
	bridge_pivot.set_meta(GENERATED_META, true)
	root.add_child(bridge_pivot)
	_bridge_pivots.append(bridge_pivot)

	var bridge_len := 1.45
	var bridge_w := minf(ap_w - 0.4, 4.4)
	_add_box(bridge_pivot, "BridgeSteelChassis", Vector3(0.0, -0.14, bridge_len * 0.5), Vector3(bridge_w, 0.28, bridge_len), mat_truss, Vector3.ZERO, true)
	_add_box(bridge_pivot, "BridgePineDeck", Vector3(0.0, 0.03, bridge_len * 0.5), Vector3(bridge_w - 0.16, 0.08, bridge_len - 0.08), mat_plank, Vector3.ZERO, true)
	# 双轨矿车轨距（900mm 轨距亮钢轨）
	_add_box(bridge_pivot, "MinecartRail_L", Vector3(-0.45, 0.09, bridge_len * 0.5), Vector3(0.08, 0.07, bridge_len + 0.10), mat_rail, Vector3.ZERO, false)
	_add_box(bridge_pivot, "MinecartRail_R", Vector3(0.45, 0.09, bridge_len * 0.5), Vector3(0.08, 0.07, bridge_len + 0.10), mat_rail, Vector3.ZERO, false)
	# 黄铜调平千斤顶螺杆
	_add_cyl(root, "LevelingJack_L", Vector3(-bridge_w * 0.5 - 0.18, 0.35, hinge_z + bridge_len * 0.75), 0.07, 0.70, mat_brass, Vector3.ZERO, 10, false)
	_add_cyl(root, "LevelingJack_R", Vector3(bridge_w * 0.5 + 0.18, 0.35, hinge_z + bridge_len * 0.75), 0.07, 0.70, mat_brass, Vector3.ZERO, 10, false)

	# 3) 白瓷中段标牌 + 门楣电石信号灯
	_add_box(root, "PorcelainLevelSign", Vector3(0.0, ap_h + 0.32, depth * 0.60), Vector3(1.45, 0.34, 0.05), mat_sign, Vector3.ZERO, false, false)
	_add_cyl(root, "CarbidePortalLamp", Vector3(hw - 0.48, ap_h - 0.22, depth * 0.58), 0.14, 0.24, mat_lamp, Vector3.ZERO, 12, false)

## UP / 井架顶 12x12m 天轮钢桁架冠框
func _build_headframe_top_collar(parent: Node3D, collar_name: String, center: Vector3, w: float, d: float) -> void:
	var root := Node3D.new()
	root.name = collar_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_truss := Mats.soot_steel_truss()
	var mat_edge := Mats.bright_steel_edge()
	var hw := w * 0.5
	var hd := d * 0.5
	_add_box(root, "CrownBeam_N", Vector3(0.0, 0.0, -hd), Vector3(w + 0.8, 0.65, 0.55), mat_truss, Vector3.ZERO, true)
	_add_box(root, "CrownBeam_S", Vector3(0.0, 0.0, hd), Vector3(w + 0.8, 0.65, 0.55), mat_truss, Vector3.ZERO, true)
	_add_box(root, "CrownBeam_W", Vector3(-hw, 0.0, 0.0), Vector3(0.55, 0.65, d), mat_truss, Vector3.ZERO, true)
	_add_box(root, "CrownBeam_E", Vector3(hw, 0.0, 0.0), Vector3(0.55, 0.65, d), mat_truss, Vector3.ZERO, true)
	_add_box(root, "SheaveCenterGirder", Vector3(0.0, 0.0, 0.0), Vector3(0.50, 0.72, d), mat_edge, Vector3.ZERO, true)

## DOWN / 井底 8x6m 双笼对重井框 + 0.5m 中央罐道隔梁 + 红白钢索标尺
func _build_sump_shaft_collar(parent: Node3D, collar_name: String, center: Vector3, w: float, d: float) -> void:
	var root := Node3D.new()
	root.name = collar_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_conc := Mats.concrete_deck()
	var mat_truss := Mats.soot_steel_truss()
	var hw := w * 0.5
	var hd := d * 0.5
	_add_box(root, "SumpCurb_N", Vector3(0.0, 0.0, -hd - 0.35), Vector3(w + 1.4, 0.70, 0.70), mat_conc, Vector3.ZERO, true)
	_add_box(root, "SumpCurb_S", Vector3(0.0, 0.0, hd + 0.35), Vector3(w + 1.4, 0.70, 0.70), mat_conc, Vector3.ZERO, true)
	_add_box(root, "SumpCurb_W", Vector3(-hw - 0.35, 0.0, 0.0), Vector3(0.70, 0.70, d), mat_conc, Vector3.ZERO, true)
	_add_box(root, "SumpCurb_E", Vector3(hw + 0.35, 0.0, 0.0), Vector3(0.70, 0.70, d), mat_conc, Vector3.ZERO, true)
	# 双笼间 0.5m 实心罐道隔梁 + 红(A)/白(B)钢索深度标尺
	_add_box(root, "CageBuntonDivider", Vector3(0.0, 0.0, 0.0), Vector3(0.50, 0.75, d), mat_truss, Vector3.ZERO, true)
	_add_cyl(root, "CableMarker_A_Red", Vector3(-2.0, 0.55, -hd + 0.35), 0.09, 1.1, Mats.cable_red(), Vector3.ZERO, 10, false)
	_add_cyl(root, "CableMarker_B_White", Vector3(2.0, 0.55, -hd + 0.35), 0.09, 1.1, Mats.cable_white(), Vector3.ZERO, 10, false)

## 烟囱 L 型井底信号铃与传声拉绳管硬件（1.8-3.2kHz 上传预警错车/失速）
func _build_chimney_bell_waveguide_hardware() -> void:
	var group := _make_group("ChimneyBellWaveguide")
	var mat_bell := Mats.brass_bell()
	var mat_truss := Mats.soot_steel_truss()

	# 竖井信号拉绳钢管（x=14.4, z=16.0, y=-3..22）+ 井底与井口双铜铃
	_add_cyl(group, "SignalPullWireConduit", Vector3(14.4, 9.5, 16.0), 0.07, 25.0, mat_truss, Vector3.ZERO, 10, false)
	_add_cyl(group, "SumpSignalBell_Bottom", Vector3(14.4, -2.2, 16.0), 0.28, 0.34, mat_bell, Vector3.ZERO, 16, false)
	_add_cyl(group, "CollarSignalBell_Top", Vector3(14.4, 18.2, 16.0), 0.28, 0.34, mat_bell, Vector3.ZERO, 16, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_REV2"
	area.position = Vector3(10.0, 14.0, 16.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_2"
	area.reverb_bus_amount = 0.44
	area.reverb_bus_uniformity = 0.80
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F05")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_2")
	area.set_meta(&"rt60_seconds", 2.5)
	area.set_meta(&"room_size", 0.70)
	area.set_meta(&"damping", 0.45)
	area.set_meta(&"wet", 0.44)
	area.set_meta(&"predelay_msec", 72.0)
	area.set_meta(&"noise_floor_dba", 40.0)

	var col := CollisionShape3D.new()
	col.name = "ReverbBox"
	var box := BoxShape3D.new()
	box.size = Vector3(18.5, 34.0, 30.0)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_chimney_l_waveguide",
			"pos": Vector3(14.4, 2.0, 16.0),
			"role": "acoustic_waveguide",
			"label": "Deep-Shaft & Pit-Bottom L-Chimney Acoustic Waveguide",
		},
		{
			"id": "aco_sump_signal_bell",
			"pos": Vector3(14.4, -2.2, 16.0),
			"role": "acoustic_prewarning",
			"label": "Pit-Bottom Brass Signal Bell (1.8-3.2kHz, 81dBA Passing/Stall Alert)",
		},
		{
			"id": "aco_keps_catch_lock",
			"pos": Vector3(10.0, 0.4, 16.0),
			"role": "acoustic_transient",
			"label": "Cage Keps Catch Lock Impact (85dBA, +45dB)",
		},
		{
			"id": "aco_koepe_rope_hum",
			"pos": Vector3(10.0, 20.0, 24.0),
			"role": "acoustic_ambient",
			"label": "Koepe Friction Pulley & Wire-Rope Wind Hum (60-260Hz, 40dBA)",
		},
		{
			"id": "aco_rocking_deck_step",
			"pos": Vector3(10.0, 0.3, 4.0),
			"role": "acoustic_contrast",
			"label": "Rocking Transfer Bridge Footstep Contrast (68dBA, +28dB)",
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
