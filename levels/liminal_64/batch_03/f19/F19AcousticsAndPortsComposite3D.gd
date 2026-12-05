@tool
class_name F19AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"
## F19 · 双层抛物线铁拱桥（S01-06，48x24x16m）第 08/10 声学与 7 端口复合构件：
## 1) 精确挂载 7 个 LiminalPort3D（F19_W_E0, F19_E_E0, F19_W_E2, F19_E_E2, F19_N_Em1,
##    F19_S_Em1, F19_DN_Em1）+ 双层花岗岩桥台门楼墩与 0.3m 铸钢梳齿伸缩缝（零无材质网格）。
## 2) 声学混响 Area3D（reverb_zone 组）：ReverbZone_IronArchSpan (REV_1, RT60=1.7s)。
## 3) 3D 声源锚点（横风桁架风琴啸叫 42dBA、铆钉崩响 80dBA、上层车轮碾伸缩缝 86dBA 等）。

const PortScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const AnchorScript := preload("res://world/structure/LevelAnchor3D.gd")
const Mats := preload("res://levels/liminal_64/batch_03/f19/F19Materials.gd")

enum VariantMode {
	A_CANONICAL = 0,
	B_MID_SPAN_LIFTED_D2 = 1,
	C_RESONANCE_SNAPPED_HANGERS = 2,
}

@export_enum("A_Canonical", "B_MidSpanLiftedD2", "C_ResonanceSnappedHangers") var variant_mode: int = 0:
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
var _lift_tier: int = 0
var _hangers_snapped: bool = false

func shape_key() -> Array:
	return [variant_mode, build_collision]

func plan_kind() -> String:
	return "assembly"

func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		to_plan(Vector3(0.0, 0.0, 0.0)),
		to_plan(Vector3(48.0, 0.0, 0.0)),
		to_plan(Vector3(48.0, 0.0, 16.0)),
		to_plan(Vector3(0.0, 0.0, 16.0)),
	])

func rebuild() -> void:
	_clear_generated_children()
	_port_nodes.clear()
	match variant_mode:
		VariantMode.B_MID_SPAN_LIFTED_D2:
			_lift_tier = 2
			_hangers_snapped = false
		VariantMode.C_RESONANCE_SNAPPED_HANGERS:
			_lift_tier = 1
			_hangers_snapped = true
		_:
			_lift_tier = 0
			_hangers_snapped = false
	_build_ports_and_abutment_towers()
	_build_arch_resonance_conduits()
	_build_reverb_zone()
	_build_acoustic_anchors()

## 根据下层中跨升降档位（D0-D2）与吊杆共振崩断态动态刷新 7 端口导通向量
func sync_ports_for_state(lift_tier: int, hangers_snapped: bool = false) -> Array[Dictionary]:
	_ensure_port_cache()
	var d := clampi(lift_tier, 0, 2)
	_lift_tier = d
	_hangers_snapped = hangers_snapped

	var changed: Array[Dictionary] = []
	for pid in ["F19_W_E0", "F19_E_E0", "F19_W_E2", "F19_E_E2", "F19_N_Em1", "F19_S_Em1", "F19_DN_Em1"]:
		var p: Node3D = _port_nodes.get(pid, null)
		if p == null:
			continue
		var prev_cond: PackedFloat32Array = p.conductance.duplicate()
		var next_cond: PackedFloat32Array = _compute_conductance(pid, d, hangers_snapped)
		p.dynamic_note = _state_dynamic_note(pid, d, hangers_snapped)
		if not _conductance_equal(prev_cond, next_cond):
			p.conductance = next_cond
			changed.append({
				"port_id": pid,
				"conductance": next_cond,
				"previous_conductance": prev_cond,
				"lift_tier": d,
				"hangers_snapped": hangers_snapped,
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

func _compute_conductance(port_id: String, lift_tier: int, hangers_snapped: bool) -> PackedFloat32Array:
	# [nav, gas, los, aco, grav] — F19 第 3 节规范值 + 中跨升降 / 吊杆崩断偏移
	match port_id:
		"F19_W_E0", "F19_E_E0":
			if hangers_snapped:
				return PackedFloat32Array([0.35, 1.00, 1.00, 0.95, 0.90])
			if lift_tier >= 2:
				return PackedFloat32Array([0.40, 1.00, 1.00, 0.90, 0.85])
			return PackedFloat32Array([1.00, 1.00, 1.00, 0.90, 0.55])
		"F19_W_E2", "F19_E_E2":
			if hangers_snapped:
				return PackedFloat32Array([0.75, 1.00, 1.00, 0.95, 0.92])
			return PackedFloat32Array([1.00, 1.00, 1.00, 0.90, 0.85])
		"F19_N_Em1", "F19_S_Em1":
			return PackedFloat32Array([0.25, 1.00, 1.00, 0.95, 0.95])
		"F19_DN_Em1":
			return PackedFloat32Array([0.00, 1.00, 1.00, 0.95, 1.00])
	return PackedFloat32Array([1.0, 1.0, 1.0, 1.0, 0.0])

func _state_dynamic_note(port_id: String, lift_tier: int, hangers_snapped: bool) -> String:
	var tag := "D%d/%s" % [lift_tier, "HANGERS_SNAPPED" if hangers_snapped else "ARCH_INTACT"]
	match port_id:
		"F19_W_E0", "F19_E_E0":
			return "%s | AP_Nave(12x8) 下桥面花岗岩桥台门楼墩+0.3m 铸钢梳齿伸缩缝" % tag
		"F19_W_E2", "F19_E_E2":
			return "%s | AP_Nave(12x8) 上桥面(+12m)桥台门楼墩+铸钢梳齿伸缩缝" % tag
		"F19_N_Em1", "F19_S_Em1":
			return "%s | AP_Chasm(24x12) 桥下河谷航道大截面（直连 F22）" % tag
		"F19_DN_Em1":
			return "%s | AP_Shaft(24x12) 桥下深谷急流河道口" % tag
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
	p.conductance = _compute_conductance(port_id, _lift_tier, _hangers_snapped)
	p.buses = buses
	p.dynamic_note = _state_dynamic_note(port_id, _lift_tier, _hangers_snapped)
	p.set_meta(GENERATED_META, true)
	parent.add_child(p)
	_port_nodes[port_id] = p
	return p

func _build_ports_and_abutment_towers() -> void:
	var ports_group := _make_group("Ports")
	var trans_group := _make_group("PortTransitions")

	# 1-2. F19_W_E0 & F19_E_E0: 下层桥面 AP_Nave(12x8)
	_add_liminal_port(ports_group, "F19_W_E0", "W", "E0", Vector3(0.0, 0.0, 8.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["PressureBus", "ClockPulse"]))
	_build_abutment_comb_joint_portal(trans_group, "Transition_F19_W_E0", Vector3(0.6, 0.0, 8.0), 90.0, 10.0, 7.2, 1.35)

	_add_liminal_port(ports_group, "F19_E_E0", "E", "E0", Vector3(48.0, 0.0, 8.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["PressureBus", "ClockPulse"]))
	_build_abutment_comb_joint_portal(trans_group, "Transition_F19_E_E0", Vector3(47.4, 0.0, 8.0), -90.0, 10.0, 7.2, 1.35)

	# 3-4. F19_W_E2 & F19_E_E2: 上层桥面(+12m) AP_Nave(12x8)
	_add_liminal_port(ports_group, "F19_W_E2", "W", "E2", Vector3(0.0, 12.0, 8.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["PressureBus", "ClockPulse"]))
	_build_abutment_comb_joint_portal(trans_group, "Transition_F19_W_E2", Vector3(0.6, 12.0, 8.0), 90.0, 10.0, 7.2, 1.35)

	_add_liminal_port(ports_group, "F19_E_E2", "E", "E2", Vector3(48.0, 12.0, 8.0), "AP_Nave", Vector2(12.0, 8.0), PackedStringArray(["PressureBus", "ClockPulse"]))
	_build_abutment_comb_joint_portal(trans_group, "Transition_F19_E_E2", Vector3(47.4, 12.0, 8.0), -90.0, 10.0, 7.2, 1.35)

	# 5-6. F19_N_Em1 & F19_S_Em1: 桥下河谷航道 AP_Chasm(24x12)
	_add_liminal_port(ports_group, "F19_N_Em1", "N", "E-1", Vector3(24.0, -4.0, 0.0), "AP_Chasm", Vector2(24.0, 12.0), PackedStringArray(["WaterBus"]))
	_add_liminal_port(ports_group, "F19_S_Em1", "S", "E-1", Vector3(24.0, -4.0, 16.0), "AP_Chasm", Vector2(24.0, 12.0), PackedStringArray(["WaterBus"]))
	_build_gorge_waterway_markers(trans_group, "Transition_F19_Waterway", Vector3(24.0, -4.0, 8.0))

	# 7. F19_DN_Em1: DOWN / 河道 AP_Shaft(24x12)
	_add_liminal_port(ports_group, "F19_DN_Em1", "DOWN", "E-1", Vector3(24.0, -4.0, 8.0), "AP_Shaft", Vector2(24.0, 12.0), PackedStringArray(["WaterBus"]))

## 双层花岗岩桥台门楼墩 + 0.3m 铸钢梳齿伸缩缝（局部 +Z 指向桥跨内）
func _build_abutment_comb_joint_portal(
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

	var mat_granite := Mats.dark_granite_abutment()
	var mat_iron := Mats.dark_wrought_iron()
	var mat_deck := Mats.flagstone_deck()
	var mat_edge := Mats.pale_curb_steel_edge()
	var mat_comb := Mats.cast_steel_comb_joint()
	var mat_brass := Mats.brass_signal_gate()
	var mat_lamp := Mats.bridge_gaslamp_glow()
	var mat_rust := Mats.rust_drip_stain()

	var hw := ap_w * 0.5
	var pier_w := 1.10

	for side_s: float in [-1.0, 1.0]:
		var sname := "L" if side_s < 0.0 else "R"
		var px := side_s * (hw + pier_w * 0.5)
		_add_box(root, "GraniteGatePier_%s" % sname, Vector3(px, ap_h * 0.5, 0.0), Vector3(pier_w, ap_h + 0.80, depth), mat_granite, Vector3.ZERO, true)
		_add_box(root, "RustDripMark_%s" % sname, Vector3(px - side_s * 0.45, ap_h * 0.4, depth * 0.46), Vector3(0.16, ap_h * 0.5, 0.14), mat_rust, Vector3.ZERO, false, false)

	_add_box(root, "AbutmentArchLintel", Vector3(0.0, ap_h + 0.40, 0.0), Vector3(ap_w + pier_w * 2.0, 0.80, depth + 0.14), mat_granite, Vector3.ZERO, true)
	_add_box(root, "WroughtIronPortalBeam", Vector3(0.0, ap_h - 0.16, depth * 0.45), Vector3(ap_w, 0.32, 0.28), mat_iron, Vector3.ZERO, true)

	# 0.3m 铸钢梳齿伸缩缝 + 石板桥面压沿
	_add_box(root, "FlagstoneApproach", Vector3(0.0, -0.08, 0.0), Vector3(ap_w, 0.16, depth), mat_deck, Vector3.ZERO, true)
	_add_box(root, "CastSteelCombJoint", Vector3(0.0, 0.01, depth * 0.5 + 0.18), Vector3(ap_w - 0.2, 0.10, 0.32), mat_comb, Vector3.ZERO, true)
	_add_box(root, "PaleCurbEdge", Vector3(0.0, 0.04, depth * 0.5 + 0.38), Vector3(ap_w - 0.2, 0.08, 0.12), mat_edge, Vector3.ZERO, false)

	# 黄铜信号门标识与桥面煤气路灯
	_add_box(root, "BrassSignalHeader", Vector3(0.0, ap_h + 0.40, depth * 0.60), Vector3(1.65, 0.38, 0.08), mat_brass, Vector3.ZERO, false, false)
	_add_cyl(root, "BridgeGasLamp_L", Vector3(-hw - 0.35, ap_h - 0.45, depth * 0.58), 0.16, 0.30, mat_lamp, Vector3.ZERO, 12, false)
	_add_cyl(root, "BridgeGasLamp_R", Vector3(hw + 0.35, ap_h - 0.45, depth * 0.58), 0.16, 0.30, mat_lamp, Vector3.ZERO, 12, false)

## 桥下河道航标墩与深谷水面片
func _build_gorge_waterway_markers(parent: Node3D, marker_name: String, center: Vector3) -> void:
	var root := Node3D.new()
	root.name = marker_name
	root.position = center
	root.set_meta(GENERATED_META, true)
	parent.add_child(root)

	_add_box(root, "RiverGorgeWaterPlane", Vector3(0.0, -1.5, 0.0), Vector3(24.0, 0.20, 15.6), Mats.river_gorge_water(), Vector3.ZERO, false, false)
	_add_box(root, "ArchSpringingBase_W", Vector3(-13.0, 0.2, 0.0), Vector3(2.2, 2.4, 12.0), Mats.dark_granite_abutment(), Vector3.ZERO, true)
	_add_box(root, "ArchSpringingBase_E", Vector3(13.0, 0.2, 0.0), Vector3(2.2, 2.4, 12.0), Mats.dark_granite_abutment(), Vector3.ZERO, true)

## 上桥腹明敷黄铜蒸汽主管（直连 F20/F21）与结构钢共振弦梁
func _build_arch_resonance_conduits() -> void:
	var group := _make_group("ArchResonanceConduits")
	_add_cyl(group, "UpperDeckBrassSteamMain", Vector3(24.0, 11.1, 4.2), 0.18, 44.0, Mats.brass_signal_gate(), Vector3(0.0, 0.0, 90.0), 12, false)
	_add_box(group, "SteelCombExpansionResonator", Vector3(24.0, 12.02, 8.0), Vector3(0.32, 0.10, 9.6), Mats.cast_steel_comb_joint(), Vector3.ZERO, false, false)

func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_IronArchSpan"
	area.position = Vector3(24.0, 6.0, 8.0)
	area.monitoring = true
	area.monitorable = false
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_1"
	area.reverb_bus_amount = 0.32
	area.reverb_bus_uniformity = 0.72
	area.add_to_group(&"reverb_zone")
	area.set_meta(GENERATED_META, true)
	area.set_meta(&"structure_id", "F19")
	area.set_meta(&"variant_mode", variant_mode)
	area.set_meta(&"reverb_tier", "REV_1")
	area.set_meta(&"rt60_seconds", 1.7)
	area.set_meta(&"room_size", 0.56)
	area.set_meta(&"damping", 0.36)
	area.set_meta(&"wet", 0.32)
	area.set_meta(&"predelay_msec", 62.0)
	area.set_meta(&"noise_floor_dba", 42.0)

	var col := CollisionShape3D.new()
	col.name = "IronArchSpanBox"
	var box := BoxShape3D.new()
	box.size = Vector3(46.0, 22.0, 15.0)
	col.shape = box
	col.set_meta(GENERATED_META, true)
	area.add_child(col)
	add_child(area)

func _build_acoustic_anchors() -> void:
	var group := _make_group("AcousticAnchors")
	var anchors_data: Array[Dictionary] = [
		{
			"id": "aco_crosswind_truss_organ",
			"pos": Vector3(24.0, 6.5, 8.0),
			"role": "acoustic_ambient",
			"label": "Crosswind Truss Organ Howl & Gorge Rapids (42dBA Floor)",
		},
		{
			"id": "aco_rivet_shear_pop",
			"pos": Vector3(16.0, 4.0, 8.0),
			"role": "acoustic_transient",
			"label": "Structural Rivet Shear Pop (80dBA)",
		},
		{
			"id": "aco_upper_comb_joint_wheel",
			"pos": Vector3(24.0, 12.2, 8.0),
			"role": "acoustic_waveguide",
			"label": "Upper-Deck Wheel Comb-Joint Thud (86dBA, 40-160Hz 5-8s Rib Warning)",
		},
		{
			"id": "aco_lower_deck_step",
			"pos": Vector3(24.0, 0.3, 8.0),
			"role": "acoustic_contrast",
			"label": "Lower-Deck Dual-Plate Cavity Step Contrast (69dBA, +27dB)",
		},
		{
			"id": "aco_tower_bronze_bell",
			"pos": Vector3(6.0, 14.0, 8.0),
			"role": "acoustic_prewarning",
			"label": "Bridge Tower Lift-Release Triple Bell",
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
