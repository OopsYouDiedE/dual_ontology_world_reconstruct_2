@tool
class_name F01AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F01 · 叶凯士整层液压升降大厅（S10-07）v3 声学与 5 端口复合构件：
## 1) 5 个 LiminalPort3D（F01_N_E0, F01_S_E1, F01_E_E2, F01_W_Em1, F01_UP_E3）
##    精准贴合 16 边形砖石鼓筒外缘（半径 13.4m），每处实体生成切石拱门套 + 环形铸铁裙边伸缩缝。
## 2) 公开方法 sync_ports_for_state(disk_tier, water_tier) -> Array[Dictionary]
##    实时更新 5 通道导通向量并返回变化列表，供 F01Structure3D 发射 port_conductance_changed 信号。
## 3) 真实声学混响区 Area3D（ReverbZone_REV3, RT60=4.4s）与 5 个声波导/听觉反差锚点。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_01/f01/F01Materials.gd")

const HALL_CENTER_XZ := Vector2(14.0, 14.0)
const DRUM_OUTER_RADIUS := 13.4
const DRUM_SIDES := 16

enum VariantMode {
	A_CANONICAL = 0,
	B_ELEVATED = 1,
	C_FLOODED = 2,
}

@export_enum("A_Canonical", "B_Elevated", "C_Flooded") var variant_mode: int = 0:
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
var _current_disk_tier: int = 0
var _current_water_tier: int = 0

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(DRUM_SIDES):
		var ang := float(i) * (TAU / float(DRUM_SIDES))
		pts.append(to_plan(Vector3(
			HALL_CENTER_XZ.x + cos(ang) * DRUM_OUTER_RADIUS,
			0.0,
			HALL_CENTER_XZ.y + sin(ang) * DRUM_OUTER_RADIUS
		)))
	return pts

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	_current_disk_tier = 2 if variant_mode == VariantMode.B_ELEVATED else 0
	_current_water_tier = 2 if variant_mode == VariantMode.C_FLOODED else 0
	_build_ports_and_archways()
	_build_ring_seam_acoustic_louvers()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据圆盘实时档位（0=H0/0m, 1=H1/+4m, 2=H2/+8m）与底坑水位（0=干, 1=浅水, 2=充水）
## 动态更新 5 个 LiminalPort3D.conductance，并返回发生变化的端口字典列表：
## [{"port_id": String, "conductance": PackedFloat32Array, "previous_conductance": PackedFloat32Array, "disk_tier": int, "water_tier": int}]
func sync_ports_for_state(disk_tier: int, water_tier: int) -> Array[Dictionary]:
	_ensure_port_cache()
	var d_tier := clampi(disk_tier, 0, 2)
	var w_tier := clampi(water_tier, 0, 2)
	_current_disk_tier = d_tier
	_current_water_tier = w_tier

	var changed: Array[Dictionary] = []
	for pid in ["F01_N_E0", "F01_S_E1", "F01_E_E2", "F01_W_Em1", "F01_UP_E3"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, d_tier, w_tier)
		p.dynamic_note = _state_dynamic_note(pid, d_tier, w_tier)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"disk_tier": d_tier,
				"water_tier": w_tier,
			})

	var water_cuff := get_node_or_null("PortTransitions/Transition_F01_W_Em1/FloodedSumpWaterCuff")
	if water_cuff is Node3D:
		(water_cuff as Node3D).visible = (w_tier >= 2)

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

func _compute_conductance(port_id: String, disk_tier: int, water_tier: int) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav]
	match port_id:
		"F01_N_E0":
			if disk_tier == 0:
				return PackedFloat32Array([
					0.90,
					0.90 if water_tier >= 2 else 0.95,
					0.95,
					0.92 if water_tier >= 2 else 0.90,
					0.35,
				])
			return PackedFloat32Array([0.00, 0.95, 0.95, 0.90, 0.90])
		"F01_S_E1":
			if disk_tier == 1:
				return PackedFloat32Array([0.80, 0.85, 0.90, 0.85, 0.55])
			return PackedFloat32Array([
				0.00,
				0.80 if water_tier >= 2 else 0.85,
				0.85 if water_tier >= 2 else 0.90,
				0.88 if water_tier >= 2 else 0.85,
				0.90,
			])
		"F01_E_E2":
			if disk_tier == 2:
				return PackedFloat32Array([0.95, 0.85, 0.95, 0.90, 0.10])
			return PackedFloat32Array([
				0.00,
				0.82 if water_tier >= 2 else 0.85,
				0.90 if water_tier >= 2 else 0.95,
				0.90,
				0.90,
			])
		"F01_W_Em1":
			if water_tier >= 2:
				return PackedFloat32Array([0.35, 0.20, 0.25, 0.80, 0.15])
			if water_tier == 1:
				return PackedFloat32Array([0.70, 0.40, 0.32, 0.68, 0.08])
			return PackedFloat32Array([1.00, 0.60, 0.40, 0.55, 0.00])
		"F01_UP_E3":
			if disk_tier == 2:
				return PackedFloat32Array([0.00, 0.85, 0.90, 0.82, 0.95])
			if water_tier >= 2:
				return PackedFloat32Array([0.00, 0.75, 0.75, 0.78, 0.95])
			return PackedFloat32Array([0.00, 0.80, 0.85, 0.75, 0.95])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, disk_tier: int, water_tier: int) -> String:
	var tag := "H%d(%+dm)/W%d" % [disk_tier, disk_tier * 4, water_tier]
	match port_id:
		"F01_N_E0":
			return "%s | AP_Nave(12x8) 16边形鼓筒外缘切石拱门套+环形铸铁裙边伸缩缝；圆盘离位时 nav->0.00, grav->0.90" % tag
		"F01_S_E1":
			return "%s | AP_Gallery(6x4) 16边形鼓筒外缘切石拱门套+环形铸铁裙边伸缩缝；H1(+4m) 停靠导通" % tag
		"F01_E_E2":
			return "%s | AP_Gallery(6x4) 16边形鼓筒外缘切石拱门套+环形铸铁裙边伸缩缝；H2(+8m) 停靠导通" % tag
		"F01_W_Em1":
			return "%s | AP_Door(2.4x3.2) 地下液压泵房切石拱闸口；W2 充水转为潜水检修暗道" % tag
		"F01_UP_E3":
			return "%s | AP_Oculus(D16) 16段切石天窗环+环形铸铁裙边伸缩缝" % tag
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
	p.conductance = _compute_conductance(port_id, _current_disk_tier, _current_water_tier)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _current_disk_tier, _current_water_tier)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_archways() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	var cx := HALL_CENTER_XZ.x
	var cz := HALL_CENTER_XZ.y
	var r := DRUM_OUTER_RADIUS

	# 1. F01_N_E0: N / E0(0m) / AP_Nave(12x8) — 贴合 16 边形鼓筒北缘 z = 14.0 - 13.4 = 0.6
	var pos_n := Vector3(cx, 0.0, cz - r)
	_add_liminal_port(
		ports_group, "F01_N_E0", "N", "E0", pos_n,
		"AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["WaterBus", "PressureBus"])
	)
	_build_dressed_stone_archway_collar(
		trans_group, "Transition_F01_N_E0", pos_n, 0.0,
		12.0, 8.0, 1.55, 9, false
	)

	# 2. F01_S_E1: S / E1(+4m) / AP_Gallery(6x4) — 贴合 16 边形鼓筒南缘 z = 14.0 + 13.4 = 27.4
	var pos_s := Vector3(cx, 4.0, cz + r)
	_add_liminal_port(
		ports_group, "F01_S_E1", "S", "E1", pos_s,
		"AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["PressureBus", "ClockPulse"])
	)
	_build_dressed_stone_archway_collar(
		trans_group, "Transition_F01_S_E1", pos_s, 180.0,
		6.0, 4.0, 1.35, 7, false
	)

	# 3. F01_E_E2: E / E2(+8m) / AP_Gallery(6x4) — 贴合 16 边形鼓筒东缘 x = 14.0 + 13.4 = 27.4
	var pos_e := Vector3(cx + r, 8.0, cz)
	_add_liminal_port(
		ports_group, "F01_E_E2", "E", "E2", pos_e,
		"AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["PressureBus"])
	)
	_build_dressed_stone_archway_collar(
		trans_group, "Transition_F01_E_E2", pos_e, -90.0,
		6.0, 4.0, 1.35, 7, false
	)

	# 4. F01_W_Em1: W / E-1(-4m) / AP_Door(2.4x3.2) — 贴合 16 边形鼓筒西缘 x = 14.0 - 13.4 = 0.6
	var pos_w := Vector3(cx - r, -4.0, cz)
	_add_liminal_port(
		ports_group, "F01_W_Em1", "W", "E-1", pos_w,
		"AP_Door", Vector2(2.4, 3.2), PackedStringArray(["WaterBus", "PressureBus"])
	)
	_build_dressed_stone_archway_collar(
		trans_group, "Transition_F01_W_Em1", pos_w, 90.0,
		2.4, 3.2, 1.25, 7, true
	)

	# 5. F01_UP_E3: UP / E3(+12m) / AP_Oculus(D16) — 穹顶正中 16 段切石天窗环 + 铸铁裙边伸缩缝
	var pos_up := Vector3(cx, 12.0, cz)
	_add_liminal_port(
		ports_group, "F01_UP_E3", "UP", "E3", pos_up,
		"AP_Oculus", Vector2(16.0, 16.0), PackedStringArray(["PressureBus"])
	)
	_build_oculus_stone_and_iron_ring(trans_group, "Transition_F01_UP_E3", pos_up, 8.0)

## 16 边形鼓筒外缘真实切石拱门套 + 环形铸铁裙边伸缩缝（局部 +Z 指向室内圆心）
func _build_dressed_stone_archway_collar(
	parent: Node3D,
	collar_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float,
	voussoir_count: int,
	is_pump_door: bool
) -> void:
	var root := Node3D.new()
	root.name = collar_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_stone := Mats.dressed_stone()
	var mat_iron := Mats.cast_iron()
	var mat_coping := Mats.granite_coping()
	var mat_brass := Mats.polished_brass()
	var mat_plaque := Mats.porcelain_plaque()
	var mat_steel := Mats.steel_deck()

	var hw := ap_w * 0.5
	var jamb_w := 0.85 if not is_pump_door else 0.72
	var arch_rise := minf(ap_w * 0.24, 1.55)
	var spring_y := ap_h - arch_rise * 0.55
	var arch_top_y := spring_y + arch_rise + 0.65

	# 1) 左右切石门垛 + 16 边形鼓筒切线收口翼墩（11.25°/22.5° 贴合 16 边形圆筒壁）
	_add_box(root, "StonePier_L", Vector3(-hw - jamb_w * 0.5, spring_y * 0.5, 0.0), Vector3(jamb_w, spring_y, depth), mat_stone, Vector3.ZERO, true)
	_add_box(root, "StonePier_R", Vector3(hw + jamb_w * 0.5, spring_y * 0.5, 0.0), Vector3(jamb_w, spring_y, depth), mat_stone, Vector3.ZERO, true)
	# 切石柱础与起拱石帽（Impost Capital）
	_add_box(root, "StonePlinth_L", Vector3(-hw - jamb_w * 0.5, 0.24, 0.0), Vector3(jamb_w + 0.16, 0.48, depth + 0.14), mat_stone, Vector3.ZERO, false)
	_add_box(root, "StonePlinth_R", Vector3(hw + jamb_w * 0.5, 0.24, 0.0), Vector3(jamb_w + 0.16, 0.48, depth + 0.14), mat_stone, Vector3.ZERO, false)
	_add_box(root, "StoneImpost_L", Vector3(-hw - jamb_w * 0.5, spring_y + 0.16, 0.0), Vector3(jamb_w + 0.22, 0.32, depth + 0.18), mat_stone, Vector3.ZERO, false)
	_add_box(root, "StoneImpost_R", Vector3(hw + jamb_w * 0.5, spring_y + 0.16, 0.0), Vector3(jamb_w + 0.22, 0.32, depth + 0.18), mat_stone, Vector3.ZERO, false)
	# 16 边形切面贴合翼墩
	_add_box(root, "DrumTangentCheek_L", Vector3(-hw - jamb_w - 0.32, arch_top_y * 0.5, depth * 0.28), Vector3(0.78, arch_top_y, 0.72), mat_stone, Vector3(0.0, 22.5, 0.0), true)
	_add_box(root, "DrumTangentCheek_R", Vector3(hw + jamb_w + 0.32, arch_top_y * 0.5, depth * 0.28), Vector3(0.78, arch_top_y, 0.72), mat_stone, Vector3(0.0, -22.5, 0.0), true)

	# 2) 真实切石拱券（分段辐射拱石 Voussoirs + 中央花岗岩拱心石 + 拱肩填石）
	var arch_span_half := hw + 0.28
	var seg_n := maxi(5, voussoir_count)
	var mid_idx := seg_n / 2
	var v_block_w := (ap_w + 0.85) / float(seg_n) * 1.12
	var v_block_h := 0.58 if not is_pump_door else 0.46
	for i in range(seg_n):
		var t := (float(i) + 0.5) / float(seg_n)
		var theta := lerpf(PI * 0.86, PI * 0.14, t)
		var vx := cos(theta) * arch_span_half
		var vy := spring_y + sin(theta) * arch_rise + 0.18
		var roll_deg := rad_to_deg(theta - PI * 0.5) * 0.65
		var is_key := (i == mid_idx)
		_add_box(
			root,
			"ArchKeystone" if is_key else "ArchVoussoir_%02d" % i,
			Vector3(vx, vy + (0.08 if is_key else 0.0), 0.0),
			Vector3(v_block_w * (1.08 if is_key else 1.0), v_block_h * (1.28 if is_key else 1.0), depth + (0.24 if is_key else 0.12)),
			mat_coping if is_key else mat_stone,
			Vector3(0.0, 0.0, roll_deg),
			true
		)
	# 顶部切石水平压檐（整合拱肩与鼓筒墙）
	_add_box(root, "ArchCornice", Vector3(0.0, arch_top_y + 0.18, 0.0), Vector3(ap_w + jamb_w * 2.0 + 0.5, 0.36, depth + 0.22), mat_stone, Vector3.ZERO, true)

	# 3) 铆接黑铸铁内套框（立框 + 顶梁 + 铸铁肋）
	var frame_t := 0.24
	_add_box(root, "CastIronFrame_L", Vector3(-hw + frame_t * 0.5, spring_y * 0.5, 0.0), Vector3(frame_t, spring_y, depth + 0.10), mat_iron, Vector3.ZERO, true)
	_add_box(root, "CastIronFrame_R", Vector3(hw - frame_t * 0.5, spring_y * 0.5, 0.0), Vector3(frame_t, spring_y, depth + 0.10), mat_iron, Vector3.ZERO, true)
	_add_box(root, "CastIronFrame_Top", Vector3(0.0, spring_y + arch_rise * 0.62, 0.0), Vector3(ap_w, frame_t, depth + 0.12), mat_iron, Vector3.ZERO, true)

	# 4) 45° 倒角浅灰花岗岩门槛压顶（无黄漆 0.5 秒路标）
	_add_box(root, "GraniteThreshold", Vector3(0.0, -0.10, 0.0), Vector3(ap_w, 0.20, depth + 0.20), mat_coping, Vector3.ZERO, true)
	_add_box(root, "ThresholdBevel_In", Vector3(0.0, -0.01, depth * 0.5 + 0.08), Vector3(ap_w - 0.2, 0.08, 0.08), mat_coping, Vector3(45.0, 0.0, 0.0), false)

	# 5) 贴合 16 边形圆筒弧线的环形铸铁裙边伸缩缝（三段折弧铸铁裙边 + 滑移封板 + 黄铜定位销）
	var skirt_z := depth * 0.5 + 0.44
	var wing_w := clampf(ap_w * 0.28, 0.9, 3.0)
	var mid_w := maxf(ap_w * 0.52, 1.4)
	_add_box(root, "ExpansionSkirt_Center", Vector3(0.0, -0.14, skirt_z), Vector3(mid_w, 0.30, 0.56), mat_iron, Vector3.ZERO, true)
	_add_box(root, "ExpansionSkirt_WingL", Vector3(-mid_w * 0.5 - wing_w * 0.44, -0.14, skirt_z - 0.14), Vector3(wing_w, 0.30, 0.56), mat_iron, Vector3(0.0, 11.25, 0.0), true)
	_add_box(root, "ExpansionSkirt_WingR", Vector3(mid_w * 0.5 + wing_w * 0.44, -0.14, skirt_z - 0.14), Vector3(wing_w, 0.30, 0.56), mat_iron, Vector3(0.0, -11.25, 0.0), true)
	_add_box(root, "ExpansionSlidePlate", Vector3(0.0, -0.02, skirt_z + 0.32), Vector3(ap_w, 0.08, 0.34), mat_steel, Vector3.ZERO, true)
	_add_cyl(root, "BrassExpansionPin_L", Vector3(-hw + 0.42, 0.05, skirt_z), 0.08, 0.16, mat_brass, Vector3.ZERO, 12, false)
	_add_cyl(root, "BrassExpansionPin_R", Vector3(hw - 0.42, 0.05, skirt_z), 0.08, 0.16, mat_brass, Vector3.ZERO, 12, false)

	# 6) 1900 白瓷端口编号牌 + 黄铜框
	_add_box(root, "BrassPlaqueBack", Vector3(0.0, arch_top_y + 0.18, depth * 0.58), Vector3(1.50, 0.42, 0.06), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "PorcelainPlaque", Vector3(0.0, arch_top_y + 0.18, depth * 0.61), Vector3(1.36, 0.30, 0.04), mat_plaque, Vector3.ZERO, false, false)

	# 7) W / E-1 地下液压泵房口专属：油渍导流槽 + 黄铜泄压阀 + 动态水位袖口
	if is_pump_door:
		_add_box(root, "OilDripBand", Vector3(0.0, 0.02, skirt_z + 0.55), Vector3(ap_w + 0.4, 0.04, 0.50), Mats.oil_stain(), Vector3.ZERO, false, false)
		_add_cyl(root, "BrassReliefValve", Vector3(hw + 0.36, 1.55, depth * 0.56), 0.18, 0.24, mat_brass, Vector3(90.0, 0.0, 0.0), 14, false)
		var cuff := _add_box(root, "FloodedSumpWaterCuff", Vector3(0.0, 0.75, 0.20), Vector3(ap_w - 0.3, 1.50, 0.42), Mats.sump_water(), Vector3.ZERO, false, false)
		cuff.visible = (_current_water_tier >= 2)

## UP / E3(+12m) 直径 16m 穹顶天窗缝：16 段切石拱环 + 环形铸铁裙边伸缩缝（对齐 16 边形鼓筒）
func _build_oculus_stone_and_iron_ring(
	parent: Node3D,
	ring_name: String,
	center: Vector3,
	radius: float
) -> void:
	var root := Node3D.new()
	root.name = ring_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_stone := Mats.dressed_stone()
	var mat_iron := Mats.cast_iron()
	var mat_steel := Mats.steel_deck()
	var mat_coping := Mats.granite_coping()
	var mat_brass := Mats.polished_brass()

	var step_ang := TAU / float(DRUM_SIDES)
	var inner_chord := 2.0 * radius * sin(step_ang * 0.5) + 0.24

	for i in range(DRUM_SIDES):
		var ang := float(i) * step_ang
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var yaw := -rad_to_deg(ang) + 90.0

		# 外圈切石拱圈梁
		_add_box(
			root, "OculusStoneRing_%02d" % i,
			dir * (radius + 0.58) + Vector3(0.0, 0.42, 0.0),
			Vector3(inner_chord * 1.08, 0.84, 0.72),
			mat_stone, Vector3(0.0, yaw, 0.0), true
		)
		# 内环铸铁裙边伸缩缝
		_add_box(
			root, "OculusIronSkirt_%02d" % i,
			dir * radius + Vector3(0.0, 0.28, 0.0),
			Vector3(inner_chord, 0.62, 0.52),
			mat_iron, Vector3(0.0, yaw, 0.0), true
		)
		# 内檐花岗岩 45° 压顶唇边
		_add_box(
			root, "OculusCoping_%02d" % i,
			dir * (radius - 0.30) + Vector3(0.0, 0.06, 0.0),
			Vector3(inner_chord * 0.96, 0.14, 0.30),
			mat_coping, Vector3(0.0, yaw, 0.0), false
		)
		if i % 4 == 0:
			_add_box(
				root, "RollerShoe_%02d" % i,
				dir * (radius + 0.96) + Vector3(0.0, 0.46, 0.0),
				Vector3(0.85, 0.45, 0.55),
				mat_steel, Vector3(0.0, yaw, 0.0), false
			)
			_add_box(
				root, "BrassAzimuthIndex_%02d" % i,
				dir * (radius - 0.34) + Vector3(0.0, 0.22, 0.0),
				Vector3(0.45, 0.16, 0.10),
				mat_brass, Vector3(0.0, yaw, 0.0), false, false
			)

## 外缘环缝声波导物理百叶件（贴合 16 边形鼓筒内壁 r=12.4m，提前 4–6s 导上 120–240Hz 泵房啸叫）
func _build_ring_seam_acoustic_louvers() -> void:
	var group := _make_group("AcousticWaveguideHardware")
	var mat_iron := Mats.cast_iron()
	var mat_brass := Mats.polished_brass()
	var mat_oil := Mats.oil_stain()

	var cx := HALL_CENTER_XZ.x
	var cz := HALL_CENTER_XZ.y
	var r_in := DRUM_OUTER_RADIUS - 1.0

	var louver_spots: Array[Dictionary] = [
		{"name": "SeamWaveguideGrille_N", "pos": Vector3(cx, -2.8, cz - r_in), "yaw": 0.0},
		{"name": "SeamWaveguideGrille_S", "pos": Vector3(cx, -2.8, cz + r_in), "yaw": 180.0},
		{"name": "SeamWaveguideGrille_W", "pos": Vector3(cx - r_in, -2.8, cz), "yaw": 90.0},
		{"name": "SeamWaveguideGrille_E", "pos": Vector3(cx + r_in, -2.8, cz), "yaw": -90.0},
	]
	for item in louver_spots:
		var holder := Node3D.new()
		holder.name = String(item["name"])
		holder.position = item["pos"] as Vector3
		holder.rotation_degrees = Vector3(0.0, float(item["yaw"]), 0.0)
		holder.set_meta(GENERATED_META, true)
		group.add_child(holder)

		_add_box(holder, "GrilleFrame", Vector3.ZERO, Vector3(2.2, 0.65, 0.22), mat_iron, Vector3.ZERO, false)
		for slat_i in range(4):
			var sy := -0.18 + float(slat_i) * 0.12
			_add_box(holder, "Slat_%d" % slat_i, Vector3(0.0, sy, 0.06), Vector3(1.96, 0.05, 0.16), mat_brass, Vector3(-28.0, 0.0, 0.0), false, false)
		_add_box(holder, "OilCondensateStreak", Vector3(0.0, -0.45, 0.08), Vector3(1.8, 0.35, 0.04), mat_oil, Vector3.ZERO, false, false)

func _reverb_profile() -> Dictionary:
	match variant_mode:
		VariantMode.B_ELEVATED:
			return {
				"reverb_tier": "REV_3",
				"rt60_seconds": 3.4,
				"room_size": 0.76,
				"damping": 0.42,
				"wet": 0.46,
				"predelay_msec": 82.0,
				"noise_floor_dba": 39.0,
			}
		VariantMode.C_FLOODED:
			return {
				"reverb_tier": "REV_3",
				"rt60_seconds": 4.8,
				"room_size": 0.93,
				"damping": 0.31,
				"wet": 0.62,
				"predelay_msec": 124.0,
				"noise_floor_dba": 41.0,
			}
		_:
			return {
				"reverb_tier": "REV_3",
				"rt60_seconds": 4.4,
				"room_size": 0.90,
				"damping": 0.38,
				"wet": 0.58,
				"predelay_msec": 115.0,
				"noise_floor_dba": 36.0,
			}

func _build_reverb_zone() -> void:
	var profile := _reverb_profile()
	var area := Area3D.new()
	area.name = "ReverbZone_REV3"
	area.position = Vector3(HALL_CENTER_XZ.x, 7.0, HALL_CENTER_XZ.y)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_3"
	area.reverb_bus_amount = float(profile["wet"])
	area.reverb_bus_uniformity = 0.85
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F01")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", String(profile["reverb_tier"]))
	area.set_meta(&"rt60_seconds", float(profile["rt60_seconds"]))
	area.set_meta(&"room_size", float(profile["room_size"]))
	area.set_meta(&"damping", float(profile["damping"]))
	area.set_meta(&"wet", float(profile["wet"]))
	area.set_meta(&"predelay_msec", float(profile["predelay_msec"]))
	area.set_meta(&"noise_floor_dba", float(profile["noise_floor_dba"]))

	var col := CollisionShape3D.new()
	col.name = "ReverbBox"
	var box := BoxShape3D.new()
	box.size = Vector3(26.0, 22.0, 26.0)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var disk_y := 8.0 if variant_mode == VariantMode.B_ELEVATED else 0.0

	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_pump_waveguide",
			"pos": Vector3(14.0, -3.0, 1.6),
			"role": "acoustic_waveguide",
			"label": "Ring Seam Pump Whistle 120-240Hz (4-6s Pre-Warning)",
		},
		{
			"id": "aco_dome_focus_center",
			"pos": Vector3(14.0, 12.0, 14.0),
			"role": "acoustic_focus",
			"label": "Dome Acoustic Focus to Center (Upper Footstep Misdirection)",
		},
		{
			"id": "aco_hydraulic_hum_sump",
			"pos": Vector3(14.0, -3.5, 14.0),
			"role": "acoustic_ambient",
			"label": "Hydraulic Accumulator Hum 45-110Hz (34dBA)",
		},
		{
			"id": "aco_check_valve_bleed",
			"pos": Vector3(6.0, 0.5, 6.0),
			"role": "acoustic_transient",
			"label": "Check Valve Pressure Bleed Transient (82dBA, +46dB)",
		},
		{
			"id": "aco_deck_footstep_ring",
			"pos": Vector3(14.0, disk_y + 0.5, 22.0),
			"role": "acoustic_contrast",
			"label": "Lift Deck Footstep Acoustic Contrast (66dBA, +30dB)",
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
