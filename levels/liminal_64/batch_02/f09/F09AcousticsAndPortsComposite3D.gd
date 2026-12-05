@tool
class_name F09AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F09 · 穹顶同心环阅览厅（S03-02，36x36x24m）第 08/10 声学回音廊与 7 端口复合构件：
## 1) 精确挂载 7 个 LiminalPort3D（F09_S_E0, F09_N_E0, F09_E_E1, F09_W_E1, F09_N_E2,
##    F09_W_Em1, F09_UP_E3）+ 径向扇形书架壁龛转接块与黄铜标识框（零无材质网格）。
## 2) 声学混响 Area3D（reverb_zone 组）：ReverbZone_DomeReadingHall (REV_3, RT60=4.6s)
##    与 ReverbZone_WhisperingGallery（E3 +12m 180° 环形高频回音波导区）。
## 3) 3D 声源锚点（暖气蒸汽回流 30dBA、气动送书管微嘶、黄铜传书盖等）。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_02/f09/F09Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_OPTIC_BRIDGE_EXTENDED = 1,
	C_WHISPERING_RESONANCE_SHATTER = 2,
}

@export_enum("A_Canonical", "B_OpticBridgeExtended", "C_WhisperingResonanceShatter") var variant_mode: int = 0:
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
var _bridge_tier: int = 0
var _resonance_shattered: bool = false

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
		VariantMode.B_OPTIC_BRIDGE_EXTENDED:
			_bridge_tier = 2
			_resonance_shattered = false
		VariantMode.C_WHISPERING_RESONANCE_SHATTER:
			_bridge_tier = 0
			_resonance_shattered = true
		_:
			_bridge_tier = 0
			_resonance_shattered = false
	_build_ports_and_alcove_transitions()
	_build_whispering_gallery_reflectors()
	_build_reverb_zones()
	_build_acoustic_anchors()

## 根据径向伸缩天桥档位（0=R0缩回, 1=R1中, 2=R2伸出）与回音共振碎裂态刷新 7 端口导通向量
func sync_ports_for_state(bridge_tier: int, resonance_shattered: bool = false) -> Array[Dictionary]:
	_ensure_port_cache()
	var b := clampi(bridge_tier, 0, 2)
	_bridge_tier = b
	_resonance_shattered = resonance_shattered

	var changed: Array[Dictionary] = []
	for pid in ["F09_S_E0", "F09_N_E0", "F09_E_E1", "F09_W_E1", "F09_N_E2", "F09_W_Em1", "F09_UP_E3"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, b, resonance_shattered)
		p.dynamic_note = _state_dynamic_note(pid, b, resonance_shattered)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"bridge_tier": b,
				"resonance_shattered": resonance_shattered,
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

func _compute_conductance(port_id: String, bridge_tier: int, resonance_shattered: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F09 第 3 节规范值 + 变体动态偏移
	match port_id:
		"F09_S_E0":
			if resonance_shattered:
				return PackedFloat32Array([0.90, 0.90, 0.90, 0.92, 0.00])
			return PackedFloat32Array([1.00, 0.90, 0.95, 0.80, 0.00])
		"F09_N_E0":
			if resonance_shattered:
				return PackedFloat32Array([0.92, 0.85, 0.82, 0.88, 0.00])
			return PackedFloat32Array([1.00, 0.85, 0.85, 0.75, 0.00])
		"F09_E_E1", "F09_W_E1":
			if bridge_tier >= 2:
				return PackedFloat32Array([1.00, 0.85, 0.96, 0.82, 0.15])
			if resonance_shattered:
				return PackedFloat32Array([0.85, 0.85, 0.88, 0.92, 0.45])
			return PackedFloat32Array([1.00, 0.85, 0.90, 0.80, 0.35])
		"F09_N_E2":
			if bridge_tier >= 2:
				return PackedFloat32Array([1.00, 0.78, 0.88, 0.75, 0.30])
			return PackedFloat32Array([0.95, 0.75, 0.80, 0.75, 0.55])
		"F09_W_Em1":
			return PackedFloat32Array([1.00, 0.65, 0.45, 0.60, 0.00])
		"F09_UP_E3":
			if resonance_shattered:
				return PackedFloat32Array([0.00, 0.85, 1.00, 0.95, 0.95])
			return PackedFloat32Array([0.00, 0.70, 1.00, 0.85, 0.95])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, bridge_tier: int, resonance_shattered: bool) -> String:
	var tag := "R%d/%s" % [bridge_tier, "WHISPER_SHATTER" if resonance_shattered else "QUIET_HALL"]
	match port_id:
		"F09_S_E0":
			return "%s | AP_Nave(12x8) 径向扇形书架壁龛转接块+双层铸铁透空栏板收口框" % tag
		"F09_N_E0":
			return "%s | AP_Gallery(6x4) 北向阅览廊与径向书架转接壁龛" % tag
		"F09_E_E1", "F09_W_E1":
			return "%s | AP_Gallery(6x4) E1 书架环廊接口（R2 伸出天桥贯通中心台）" % tag
		"F09_N_E2":
			return "%s | AP_Door(2.4x3.2) E2 夹壁密道与光脉冲折射廊门" % tag
		"F09_W_Em1":
			return "%s | AP_Door(2.4x3.2) 地下气动送书库常通门" % tag
		"F09_UP_E3":
			return "%s | AP_Oculus(D16) 穹顶采光眼与 8 分度分光镜环" % tag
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
	p.conductance = _compute_conductance(port_id, _bridge_tier, _resonance_shattered)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _bridge_tier, _resonance_shattered)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_alcove_transitions() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1. F09_S_E0: S / E0 / AP_Nave(12x8)
	_add_liminal_port(ports_group, "F09_S_E0", "S", "E0", Vector3(18.0, 0.0, 36.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["OpticPulse", "ClockPulse", "PressureBus"]))
	_build_bookshelf_alcove_portal(trans_group, "Transition_F09_S_E0", Vector3(18.0, 0.0, 35.3), 180.0, 12.0, 8.0, 1.35)

	# 2. F09_N_E0: N / E0 / AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F09_N_E0", "N", "E0", Vector3(18.0, 0.0, 0.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["OpticPulse", "ClockPulse"]))
	_build_bookshelf_alcove_portal(trans_group, "Transition_F09_N_E0", Vector3(18.0, 0.0, 0.7), 0.0, 6.0, 4.0, 1.25)

	# 3. F09_E_E1: E / E1 / AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F09_E_E1", "E", "E1", Vector3(36.0, 4.0, 18.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["OpticPulse", "PressureBus"]))
	_build_bookshelf_alcove_portal(trans_group, "Transition_F09_E_E1", Vector3(35.3, 4.0, 18.0), -90.0, 6.0, 4.0, 1.25)

	# 4. F09_W_E1: W / E1 / AP_Gallery(6x4)
	_add_liminal_port(ports_group, "F09_W_E1", "W", "E1", Vector3(0.0, 4.0, 18.0), "AP_Gallery", Vector2(6.0, 4.0), PackedStringArray(["OpticPulse", "PressureBus"]))
	_build_bookshelf_alcove_portal(trans_group, "Transition_F09_W_E1", Vector3(0.7, 4.0, 18.0), 90.0, 6.0, 4.0, 1.25)

	# 5. F09_N_E2: N / E2 / AP_Door(2.4x3.2)
	_add_liminal_port(ports_group, "F09_N_E2", "N", "E2", Vector3(18.0, 8.0, 0.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["OpticPulse"]))
	_build_bookshelf_alcove_portal(trans_group, "Transition_F09_N_E2", Vector3(18.0, 8.0, 0.7), 0.0, 2.4, 3.2, 1.15)

	# 6. F09_W_Em1: W / E-1 / AP_Door(2.4x3.2)
	_add_liminal_port(ports_group, "F09_W_Em1", "W", "E-1", Vector3(0.0, -4.0, 18.0), "AP_Door", Vector2(2.4, 3.2), PackedStringArray(["PressureBus"]))
	_build_bookshelf_alcove_portal(trans_group, "Transition_F09_W_Em1", Vector3(0.7, -4.0, 18.0), 90.0, 2.4, 3.2, 1.15)

	# 7. F09_UP_E3: UP / E3(+22.6m 穹顶采光眼) / AP_Oculus(D16)
	_add_liminal_port(ports_group, "F09_UP_E3", "UP", "E3", Vector3(18.0, 22.6, 18.0), "AP_Oculus", Vector2(16.0, 16.0), PackedStringArray(["OpticPulse"]))
	_build_dome_oculus_ring(trans_group, "Transition_F09_UP_E3", Vector3(18.0, 22.6, 18.0), 8.0)

## 径向扇形书架壁龛转接块 + 双层铸铁透空栏板收口框 + 黄铜标识框（局部 +Z 指向阅览厅圆心）
func _build_bookshelf_alcove_portal(
	parent: Node3D,
	portal_name: String,
	origin: Vector3,
	yaw_deg: float,
	ap_w: float,
	ap_h: float,
	depth: float
) -> void:
	var root := Node3D.new()
	root.name = portal_name
	root.position = origin
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_walnut := Mats.walnut_bookshelf()
	var mat_books := Mats.book_spine_batch()
	var mat_iron := Mats.black_cast_iron()
	var mat_coping := Mats.pale_marble_coping()
	var mat_brass := Mats.brass_pneumatic()
	var mat_label := Mats.porcelain_label()
	var mat_lamp := Mats.green_lamp_glow()

	var hw := ap_w * 0.5
	var jamb_w := 0.85

	# 1) 左右径向扇形胡桃木书架壁龛转接块（填平圆墙与正交通道夹角）
	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + jamb_w * 0.5)
		_add_box(root, "WalnutAlcovePier_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(jamb_w, ap_h + 0.60, depth), mat_walnut, Vector3.ZERO, true)
		_add_box(root, "FanBookcaseCheek_%s" % sname, Vector3(px + side_s * 0.52, ap_h * 0.5, depth * 0.28), Vector3(0.75, ap_h + 0.50, 0.70), mat_walnut, Vector3(0.0, -side_s * 18.0, 0.0), true)
		_add_box(root, "BookSpineBlock_%s" % sname, Vector3(px + side_s * 0.42, ap_h * 0.45, depth * 0.58), Vector3(0.55, ap_h * 0.65, 0.14), mat_books, Vector3(0.0, -side_s * 18.0, 0.0), false, false)

	# 2) 双层黑铸铁透空栏板收口框 + 浅大理石门槛
	_add_box(root, "CastIronHeader", Vector3(0.0, ap_h + 0.30, 0.0), Vector3(ap_w + jamb_w * 2.0, 0.60, depth + 0.12), mat_iron, Vector3.ZERO, true)
	_add_box(root, "CastIronJamb_L", Vector3(-hw + 0.12, ap_h * 0.5, 0.0), Vector3(0.24, ap_h, depth + 0.10), mat_iron, Vector3.ZERO, true)
	_add_box(root, "CastIronJamb_R", Vector3(hw - 0.12, ap_h * 0.5, 0.0), Vector3(0.24, ap_h, depth + 0.10), mat_iron, Vector3.ZERO, true)
	_add_box(root, "MarbleThreshold", Vector3(0.0, -0.08, 0.0), Vector3(ap_w, 0.16, depth + 0.18), mat_coping, Vector3.ZERO, true)

	# 3) 黄铜标识框 + 白瓷类目牌 + 绿罩煤气壁灯
	var sy := ap_h + 0.30
	var sz := depth * 0.58
	_add_box(root, "BrassSignBack", Vector3(0.0, sy, sz), Vector3(1.55, 0.40, 0.06), mat_brass, Vector3.ZERO, false, false)
	_add_box(root, "PorcelainClassLabel", Vector3(0.0, sy, sz + 0.03), Vector3(1.38, 0.28, 0.04), mat_label, Vector3.ZERO, false, false)
	_add_cyl(root, "GreenLampAccent_L", Vector3(-hw + 0.42, ap_h - 0.35, sz), 0.15, 0.20, mat_lamp, Vector3.ZERO, 12, false)
	_add_cyl(root, "GreenLampAccent_R", Vector3(hw - 0.42, ap_h - 0.35, sz), 0.15, 0.20, mat_lamp, Vector3.ZERO, 12, false)

## UP / 穹顶采光眼 D16 铸铁与黄铜环 + 4 条琥珀导光管口
func _build_dome_oculus_ring(parent: Node3D, ring_name: String, center: Vector3, radius: float) -> void:
	var root := Node3D.new()
	root.name = ring_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	var mat_iron := Mats.black_cast_iron()
	var mat_brass := Mats.brass_pneumatic()
	var mat_glass := Mats.oculus_glass()
	var mat_amber := Mats.amber_lightguide(_bridge_tier >= 2)

	var segs := 16
	var step_ang := TAU / float(segs)
	var chord := 2.0 * radius * sin(step_ang * 0.5) + 0.22
	for i in range(segs):
		var ang := float(i) * step_ang
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var yaw := -rad_to_deg(ang) + 90.0
		_add_box(root, "OculusIronRib_%02d" % i, dir * radius, Vector3(chord, 0.70, 0.55), mat_iron, Vector3(0.0, yaw, 0.0), true)
		_add_box(root, "OculusBrassTrim_%02d" % i, dir * (radius - 0.30) + Vector3(0.0, 0.10, 0.0), Vector3(chord * 0.94, 0.18, 0.16), mat_brass, Vector3(0.0, yaw, 0.0), false)
		if i % 4 == 0:
			_add_box(root, "AmberLightguidePort_%02d" % i, dir * (radius - 0.45) + Vector3(0.0, -0.35, 0.0), Vector3(0.55, 0.32, 0.35), mat_amber, Vector3(0.0, yaw, 0.0), false, false)

	_add_cyl(root, "OculusSkylightCap", Vector3(0.0, 0.32, 0.0), radius - 0.25, 0.10, mat_glass, Vector3.ZERO, 20, false)

## E3(+12m) 180° 抛光方石回音廊声学反射壁 + 气动黄铜传书管柱
func _build_whispering_gallery_reflectors() -> void:
	var group := _make_group("WhisperingGalleryHardware")
	var mat_whisper := Mats.polished_whisper_stone()
	var mat_brass := Mats.brass_pneumatic()

	var segs := 16
	var r := 15.2
	var step_ang := TAU / float(segs)
	var chord := 2.0 * r * sin(step_ang * 0.5) + 0.16
	for i in range(segs):
		var ang := float(i) * step_ang
		var dir := Vector3(cos(ang), 0.0, sin(ang))
		var yaw := -rad_to_deg(ang) + 90.0
		_add_box(
			group, "WhisperReflectorStone_%02d" % i,
			Vector3(18.0, 13.0, 18.0) + dir * r,
			Vector3(chord, 1.45, 0.35),
			mat_whisper, Vector3(0.0, yaw, 0.0), false
		)
	# 中央司书台气动送书黄铜立管与传书盖
	_add_cyl(group, "PneumaticBookTube_Central", Vector3(18.0, -0.5, 16.4), 0.18, 7.0, mat_brass, Vector3.ZERO, 14, false)
	_add_cyl(group, "BrassBookHatchLid", Vector3(18.0, 1.15, 16.4), 0.26, 0.10, mat_brass, Vector3.ZERO, 14, false)

func _build_reverb_zones() -> void:
	# 1) 主阅览厅 REV_3 混响区：RT60=4.6s, room_size=0.92, damping=0.42, wet=0.56, predelay_msec=122.0
	var hall := Area3D.new()
	hall.name = "ReverbZone_DomeReadingHall"
	hall.position = Vector3(18.0, 10.0, 18.0)
	hall.monitoring = true
	hall.monitorable = false
	hall.reverb_bus_enabled = true
	hall.reverb_bus_name = &"REV_3"
	hall.reverb_bus_amount = 0.56
	hall.reverb_bus_uniformity = 0.90
	hall.add_to_group(&"reverb_zone")
	hall.set_meta(GENERATED_META, true)
	hall.set_meta(&"structure_id", "F09")
	hall.set_meta(&"variant_mode", variant_mode)
	hall.set_meta(&"reverb_tier", "REV_3")
	hall.set_meta(&"rt60_seconds", 4.6)
	hall.set_meta(&"room_size", 0.92)
	hall.set_meta(&"damping", 0.42)
	hall.set_meta(&"wet", 0.56)
	hall.set_meta(&"predelay_msec", 122.0)
	hall.set_meta(&"noise_floor_dba", 30.0)

	var hall_col := CollisionShape3D.new()
	hall_col.name = "DomeReadingHallBox"
	var hall_box := BoxShape3D.new()
	hall_box.size = Vector3(32.0, 24.0, 32.0)
	hall_col.shape = hall_box
	hall_col.set_meta(GENERATED_META, true)
	hall.add_child(hall_col)
	add_child(hall)

	# 2) E3(+12m) 180° 环形高频波导回音区（1.0-4.0kHz 轻语绕行 180° 无损直达对岸盲区）
	var whisper := Area3D.new()
	whisper.name = "ReverbZone_WhisperingGallery"
	whisper.position = Vector3(18.0, 13.5, 18.0)
	whisper.monitoring = true
	whisper.monitorable = false
	whisper.reverb_bus_enabled = true
	whisper.reverb_bus_name = &"REV_3"
	whisper.reverb_bus_amount = 0.64
	whisper.reverb_bus_uniformity = 0.95
	whisper.add_to_group(&"reverb_zone")
	whisper.set_meta(GENERATED_META, true)
	whisper.set_meta(&"structure_id", "F09")
	whisper.set_meta(&"variant_mode", variant_mode)
	whisper.set_meta(&"reverb_tier", "REV_3_WHISPER")
	whisper.set_meta(&"rt60_seconds", 5.0)
	whisper.set_meta(&"hf_waveguide_hz", "1000-4000")
	whisper.set_meta(&"arc_propagation_deg", 180.0)

	var w_col := CollisionShape3D.new()
	w_col.name = "WhisperingGalleryCyl"
	var w_cyl := CylinderShape3D.new()
	w_cyl.radius = 15.5
	w_cyl.height = 3.6
	w_col.shape = w_cyl
	w_col.set_meta(GENERATED_META, true)
	whisper.add_child(w_col)
	add_child(whisper)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_steam_radiator_return",
			"pos": Vector3(6.0, 0.8, 18.0),
			"role": "acoustic_ambient",
			"label": "Steam Radiator Return Floor (30dBA Ultra-Quiet Liminal Threshold)",
		},
		{
			"id": "aco_pneumatic_book_tube",
			"pos": Vector3(18.0, 1.2, 16.4),
			"role": "acoustic_waveguide",
			"label": "Pneumatic Book-Tube Hiss & Underground Vault Impact Waveguide",
		},
		{
			"id": "aco_brass_book_hatch",
			"pos": Vector3(18.0, 1.3, 16.4),
			"role": "acoustic_transient",
			"label": "Brass Pneumatic Book-Hatch Snap (79dBA, +49dB)",
		},
		{
			"id": "aco_whisper_gallery_180",
			"pos": Vector3(18.0, 13.2, 3.0),
			"role": "acoustic_waveguide",
			"label": "E3 Whispering Gallery 180-Deg HF Waveguide (1.0-4.0kHz)",
		},
		{
			"id": "aco_folio_slam_contrast",
			"pos": Vector3(18.0, 0.9, 22.0),
			"role": "acoustic_contrast",
			"label": "Folio Slam (74dBA) & Cork-Floor Step Contrast (58dBA, +28dB)",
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
