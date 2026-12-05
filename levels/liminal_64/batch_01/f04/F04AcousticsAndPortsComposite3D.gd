@tool
class_name F04AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F04 · 涡流跌水竖井（S05-05，16x28x16m）第 08/10 声学与 5 端口复合构件：
## 1) 5 个 3D 开放截面 LiminalPort3D（F04_N_E2, F04_E_E1, F04_S_Em1, F04_W_E0, F04_UP_E3）
##    + 双环花岗岩护筒领圈 + 底部阶梯防浪挡水坎与滴水线槽实体几何（零占位）。
## 2) 公开方法 sync_ports_for_state(water_tier: int, locked: bool) -> Array[Dictionary]
##    随 W0-W3 水位与气动关闸状态动态刷新底道与上廊端口 5 通道导通向量并返回变更列表。
## 3) 真实 Area3D 声学混响区（ReverbZone_REV2, RT60=3.1s）+ 上游水锤低频波导与井壁高频螺旋传声锚点。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_01/f04/F04Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_HIGH_WATER_W3 = 1,
	C_DRAINED_SUMP_W0 = 2,
}

@export_enum("A_Canonical", "B_HighWaterW3", "C_DrainedSumpW0") var variant_mode: int = 0:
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
var _water_tier: int = 1
var _locked: bool = false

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
		VariantMode.B_HIGH_WATER_W3:
			_water_tier = 3
			_locked = false
		VariantMode.C_DRAINED_SUMP_W0:
			_water_tier = 0
			_locked = false
		_:
			_water_tier = 1
			_locked = false
	_build_ports_and_granite_collars()
	_build_acoustic_waveguide_rings()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据离散水位档位（0=W0/0m, 1=W1/1.2m, 2=W2/2.4m, 3=W3/4.0m）与气动关闸锁死态
## 动态刷新 5 个 LiminalPort3D.conductance，并返回发生变化的端口列表：
## [{"port_id": String, "conductance": PackedFloat32Array, "previous_conductance": PackedFloat32Array, "water_tier": int, "locked": bool}]
func sync_ports_for_state(water_tier: int, locked: bool) -> Array[Dictionary]:
	_ensure_port_cache()
	var w_tier := clampi(water_tier, 0, 3)
	_water_tier = w_tier
	_locked = locked

	var changed: Array[Dictionary] = []
	for pid in ["F04_N_E2", "F04_E_E1", "F04_S_Em1", "F04_W_E0", "F04_UP_E3"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, w_tier, locked)
		p.dynamic_note = _state_dynamic_note(pid, w_tier, locked)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"water_tier": w_tier,
				"locked": locked,
			})

	var flood_seal := get_node_or_null("PortTransitions/Transition_F04_S_Em1/FloodWaterSeal")
	if flood_seal is Node3D:
		(flood_seal as Node3D).visible = (w_tier >= 3)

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

func _compute_conductance(port_id: String, water_tier: int, locked: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F04 第 3 节标准值 + W0/W2/W3 水位与关闸偏移
	match port_id:
		"F04_N_E2":
			if water_tier >= 3:
				return PackedFloat32Array([0.85, 0.95, 0.95, 1.00, 0.45])
			if water_tier == 0:
				return PackedFloat32Array([0.15, 0.95, 0.95, 0.90, 0.98])
			return PackedFloat32Array([0.35, 0.95, 0.95, 1.00, 0.95])
		"F04_E_E1":
			if locked:
				return PackedFloat32Array([0.40, 0.55, 0.60, 0.85, 0.75])
			if water_tier >= 3:
				return PackedFloat32Array([0.92, 0.85, 0.85, 0.98, 0.50])
			if water_tier == 0:
				return PackedFloat32Array([0.75, 0.85, 0.85, 0.88, 0.80])
			return PackedFloat32Array([0.80, 0.85, 0.85, 0.95, 0.75])
		"F04_S_Em1":
			if water_tier >= 3:
				return PackedFloat32Array([0.15, 0.30, 0.25, 1.00, 0.10])
			if water_tier == 2:
				return PackedFloat32Array([0.40, 0.65, 0.55, 1.00, 0.15])
			if water_tier == 0:
				return PackedFloat32Array([0.95, 0.95, 0.90, 0.82, 0.20])
			return PackedFloat32Array([0.65, 0.95, 0.80, 1.00, 0.20])
		"F04_W_E0":
			if locked:
				return PackedFloat32Array([0.25, 0.25, 0.20, 0.60, 0.15])
			if water_tier >= 3:
				return PackedFloat32Array([0.85, 0.55, 0.45, 0.82, 0.15])
			return PackedFloat32Array([0.95, 0.60, 0.45, 0.75, 0.15])
		"F04_UP_E3":
			if water_tier == 0:
				return PackedFloat32Array([0.00, 1.00, 0.92, 0.86, 1.00])
			return PackedFloat32Array([0.00, 1.00, 0.90, 0.95, 1.00])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, water_tier: int, locked: bool) -> String:
	var tag := "W%d/%s" % [water_tier, "P2_GATE_LOCKED" if locked else "OPEN"]
	match port_id:
		"F04_N_E2":
			return "%s | AP_Chasm(16x12) 双环花岗岩护筒领圈+高架引水渠切向口；W3 浮桥托举通顶环廊" % tag
		"F04_E_E1":
			return "%s | AP_Gallery(6x4) 螺旋砖拱中层检修廊双环领圈+防浪挡水坎" % tag
		"F04_S_Em1":
			return "%s | AP_Nave(12x8) 底层消力池排水暗渠；W0 露底暗门，W3 淹底道" % tag
		"F04_W_E0":
			return "%s | AP_Door(2.4x3.2) 西侧气动关闸检修门+阶梯防浪挡水坎" % tag
		"F04_UP_E3":
			return "%s | AP_Shaft(D14) 顶部铸铁井箅与双环花岗岩井口领圈" % tag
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
	p.conductance = _compute_conductance(port_id, _water_tier, _locked)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _water_tier, _locked)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_granite_collars() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1. F04_N_E2: N / E2(+8m) / AP_Chasm(16x12)
	_add_liminal_port(
		ports_group, "F04_N_E2", "N", "E2", Vector3(8.0, 8.0, 0.0),
		"AP_Chasm", Vector2(16.0, 12.0), PackedStringArray(["WaterBus", "PressureBus"])
	)
	_build_double_granite_collar_and_sill(trans_group, "Transition_F04_N_E2", Vector3(8.0, 8.0, 0.5), 0.0, 12.0, 8.0, 1.35, false)

	# 2. F04_E_E1: E / E1(+4m) / AP_Gallery(6x4)
	_add_liminal_port(
		ports_group, "F04_E_E1", "E", "E1", Vector3(16.0, 4.0, 8.0),
		"AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["WaterBus", "PressureBus"])
	)
	_build_double_granite_collar_and_sill(trans_group, "Transition_F04_E_E1", Vector3(15.5, 4.0, 8.0), -90.0, 6.0, 4.0, 1.25, false)

	# 3. F04_S_Em1: S / E-1(-4m) / AP_Nave(12x8)
	_add_liminal_port(
		ports_group, "F04_S_Em1", "S", "E-1", Vector3(8.0, -4.0, 16.0),
		"AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus"])
	)
	_build_double_granite_collar_and_sill(trans_group, "Transition_F04_S_Em1", Vector3(8.0, -4.0, 15.5), 180.0, 12.0, 8.0, 1.40, true)

	# 4. F04_W_E0: W / E0(0m) / AP_Door(2.4x3.2)
	_add_liminal_port(
		ports_group, "F04_W_E0", "W", "E0", Vector3(0.0, 0.0, 8.0),
		"AP_Door", Vector2(2.4, 3.2), PackedStringArray(["WaterBus", "PressureBus"])
	)
	_build_double_granite_collar_and_sill(trans_group, "Transition_F04_W_E0", Vector3(0.5, 0.0, 8.0), 90.0, 2.4, 3.2, 1.15, false)

	# 5. F04_UP_E3: UP / 井口(+24m) / AP_Shaft(D14)
	_add_liminal_port(
		ports_group, "F04_UP_E3", "UP", "E3", Vector3(8.0, 24.0, 8.0),
		"AP_Shaft", Vector2(14.0, 14.0), PackedStringArray(["WaterBus", "PressureBus"])
	)
	_build_shaft_mouth_double_collar(trans_group, "Transition_F04_UP_E3", Vector3(8.0, 24.0, 8.0), 7.0)

## 双环花岗岩护筒领圈 + 底部阶梯防浪挡水坎与滴水线槽（局部 +Z 指向井内）
func _build_double_granite_collar_and_sill(
	parent: Node3D,
	collar_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float,
	with_flood_seal: bool
) -> void:
	var root := Node3D.new()
	root.name = collar_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_wet := Mats.wet_blue_granite()
	var mat_dry := Mats.dry_bush_stone()
	var mat_edge := Mats.light_granite_edge()
	var mat_iron := Mats.verdigris_iron()
	var mat_brass := Mats.polished_brass()
	var mat_gauge := Mats.porcelain_gauge()

	var hw := ap_w * 0.5
	var outer_w := 0.85
	var inner_w := 0.45

	# 1) 外环湿青花岗岩护筒领圈（咬合沉井外壁）
	_add_box(root, "OuterGraniteCollar_L", Vector3(-hw - outer_w * 0.5, ap_h * 0.5, -0.15), Vector3(outer_w, ap_h + 0.90, depth), mat_wet, Vector3.ZERO, true)
	_add_box(root, "OuterGraniteCollar_R", Vector3(hw + outer_w * 0.5, ap_h * 0.5, -0.15), Vector3(outer_w, ap_h + 0.90, depth), mat_wet, Vector3.ZERO, true)
	_add_box(root, "OuterGraniteLintel", Vector3(0.0, ap_h + 0.45, -0.15), Vector3(ap_w + outer_w * 2.0, 0.90, depth + 0.14), mat_wet, Vector3.ZERO, true)

	# 2) 内环干斩假石护筒领圈（消解圆筒与方形廊道交线）
	_add_box(root, "InnerGraniteCollar_L", Vector3(-hw + inner_w * 0.35, ap_h * 0.5, depth * 0.38), Vector3(inner_w, ap_h + 0.45, 0.58), mat_dry, Vector3(0.0, 16.0, 0.0), true)
	_add_box(root, "InnerGraniteCollar_R", Vector3(hw - inner_w * 0.35, ap_h * 0.5, depth * 0.38), Vector3(inner_w, ap_h + 0.45, 0.58), mat_dry, Vector3(0.0, -16.0, 0.0), true)
	_add_box(root, "InnerGraniteArchBand", Vector3(0.0, ap_h + 0.18, depth * 0.42), Vector3(ap_w + 0.40, 0.48, 0.54), mat_dry, Vector3.ZERO, true)
	# 顶部滴水线槽（铸铁挑檐）
	_add_box(root, "DripLineGrooveLip", Vector3(0.0, ap_h - 0.08, depth * 0.62), Vector3(ap_w + 0.20, 0.14, 0.24), mat_iron, Vector3(18.0, 0.0, 0.0), false)

	# 3) 铜绿铸铁防水闸槽框
	_add_box(root, "SluiceSlotFrame_L", Vector3(-hw + 0.12, ap_h * 0.5, 0.0), Vector3(0.24, ap_h, depth + 0.12), mat_iron, Vector3.ZERO, true)
	_add_box(root, "SluiceSlotFrame_R", Vector3(hw - 0.12, ap_h * 0.5, 0.0), Vector3(0.24, ap_h, depth + 0.12), mat_iron, Vector3.ZERO, true)

	# 4) 底部阶梯防浪挡水坎 + 45° 倒角浅灰花岗岩压顶 + 排水滴水线槽
	_add_box(root, "WaveBaffleSill_Lower", Vector3(0.0, 0.10, 0.15), Vector3(ap_w, 0.20, depth + 0.35), mat_wet, Vector3.ZERO, true)
	_add_box(root, "WaveBaffleSill_Upper", Vector3(0.0, 0.26, -0.05), Vector3(ap_w - 0.16, 0.16, 0.46), mat_edge, Vector3.ZERO, true)
	_add_box(root, "SillChamferLip_In", Vector3(0.0, 0.34, 0.18), Vector3(ap_w - 0.24, 0.08, 0.08), mat_edge, Vector3(45.0, 0.0, 0.0), false)
	_add_box(root, "DripDrainChannel", Vector3(0.0, 0.04, depth * 0.5 + 0.38), Vector3(ap_w - 0.2, 0.08, 0.22), mat_iron, Vector3.ZERO, false, false)

	# 5) 侧壁黄铜水位标尺牌与白瓷流量刻度
	_add_box(root, "BrassGaugeBack", Vector3(hw + 0.42, 1.80, depth * 0.52), Vector3(0.36, 1.35, 0.06), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "PorcelainGaugeFace", Vector3(hw + 0.42, 1.80, depth * 0.55), Vector3(0.26, 1.20, 0.04), mat_gauge, Vector3.ZERO, false, false)

	if with_flood_seal:
		var seal := _add_box(root, "FloodWaterSeal", Vector3(0.0, 1.80, 0.10), Vector3(ap_w - 0.3, 3.40, 0.45), Mats.vortex_water(), Vector3.ZERO, false, false)
		seal.visible = (_water_tier >= 3)

## UP / 井口 D14 双环花岗岩领圈 + 铸铁井箅肋
func _build_shaft_mouth_double_collar(
	parent: Node3D,
	collar_name: String,
	center: Vector3,
	radius: float
) -> void:
	var root := Node3D.new()
	root.name = collar_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_wet := Mats.wet_blue_granite()
	var mat_edge := Mats.light_granite_edge()
	var mat_iron := Mats.verdigris_iron()

	var segs := 16
	var step_ang := TAU / float(segs)
	var chord := 2.0 * radius * sin(step_ang * 0.5) + 0.24

	for i in range(segs):
		var ang := float(i) * step_ang
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var yaw := -rad_to_deg(ang) + 90.0
		# 外环湿青花岗岩领圈
		_add_box(
			root, "ShaftOuterCollar_%02d" % i,
			dir * (radius + 0.45),
			Vector3(chord * 1.06, 0.85, 0.72),
			mat_wet, Vector3(0.0, yaw, 0.0), true
		)
		# 内环浅灰花岗岩压顶领圈
		_add_box(
			root, "ShaftInnerCollar_%02d" % i,
			dir * (radius - 0.15) + Vector3(0.0, 0.14, 0.0),
			Vector3(chord * 0.96, 0.42, 0.44),
			mat_edge, Vector3(0.0, yaw, 0.0), true
		)

	# 顶部铜绿铸铁井箅横肋（保留 WWR=2% 采光缝）
	for gi: float in [-3.5, 0.0, 3.5]:
		_add_box(root, "ShaftGrateBar_X_%d" % int(gi + 4.0), Vector3(0.0, 0.18, gi), Vector3(radius * 1.85, 0.22, 0.26), mat_iron, Vector3.ZERO, false)
		_add_box(root, "ShaftGrateBar_Z_%d" % int(gi + 4.0), Vector3(gi, 0.18, 0.0), Vector3(0.26, 0.22, radius * 1.85), mat_iron, Vector3.ZERO, false)

## 内壁 4 圈青铜水位声学反射环 + 螺旋传声导槽
func _build_acoustic_waveguide_rings() -> void:
	var group := _make_group("ShaftAcousticWaveguides")
	var mat_brass := Mats.polished_brass()
	var mat_iron := Mats.verdigris_iron()

	for level_y: float in [-2.8, -1.6, 0.0, 4.0]:
		var segs := 12
		var r := 4.15
		var step_ang := TAU / float(segs)
		var chord := 2.0 * r * sin(step_ang * 0.5) + 0.10
		for i in range(segs):
			var ang := float(i) * step_ang
			var dir := Vector3(cos(ang), 0.0, sin(ang))
			var yaw := -rad_to_deg(ang) + 90.0
			_add_box(
				group, "BronzeWaterLine_Y%d_%02d" % [int(level_y * 10.0), i],
				Vector3(8.0, level_y, 8.0) + dir * r,
				Vector3(chord, 0.10, 0.14),
				mat_brass, Vector3(0.0, yaw, 0.0), false, false
			)
	# 上游水锤低频传声铸铁竖管（x=12.6, z=2.2）
	_add_cyl(group, "WaterHammerAcousticPipe", Vector3(12.6, 8.0, 2.2), 0.24, 24.0, mat_iron, Vector3.ZERO, 12, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_REV2"
	area.position = Vector3(8.0, 10.0, 8.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_2"
	area.reverb_bus_amount = 0.55
	area.reverb_bus_uniformity = 0.84
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F04")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_2")
	area.set_meta(&"rt60_seconds", 3.1)
	area.set_meta(&"room_size", 0.78)
	area.set_meta(&"damping", 0.52)
	area.set_meta(&"wet", 0.55)
	area.set_meta(&"predelay_msec", 65.0)
	area.set_meta(&"noise_floor_dba", 48.0)

	var col := CollisionShape3D.new()
	col.name = "ReverbBox"
	var box := BoxShape3D.new()
	box.size = Vector3(14.5, 26.2, 14.5)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_upstream_water_hammer",
			"pos": Vector3(8.0, 9.0, 1.5),
			"role": "acoustic_waveguide",
			"label": "Upstream Water-Hammer LF Waveguide (35-90Hz, 88dBA, 5-8s Surge Warning)",
		},
		{
			"id": "aco_spiral_wall_hf_guide",
			"pos": Vector3(12.2, 12.0, 8.0),
			"role": "acoustic_waveguide",
			"label": "Spiral Brick-Shaft HF Acoustic Guide (2-5kHz Metal Strike to Shaft Mouth)",
		},
		{
			"id": "aco_vortex_curtain_mask",
			"pos": Vector3(8.0, 4.0, 8.0),
			"role": "acoustic_ambient",
			"label": "Vortex Waterfall & Cavitation Pink Noise (120-1800Hz, 48dBA)",
		},
		{
			"id": "aco_grate_footstep_contrast",
			"pos": Vector3(13.5, 4.3, 8.0),
			"role": "acoustic_contrast",
			"label": "Iron Grate Heavy Footstep Contrast (75dBA, +27dB)",
		},
		{
			"id": "aco_culvert_outflow_waveguide",
			"pos": Vector3(8.0, -3.2, 14.5),
			"role": "acoustic_waveguide",
			"label": "Lower Outflow Culvert High-Humidity LF Waveguide",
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
