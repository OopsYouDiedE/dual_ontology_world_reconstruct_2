@tool
class_name F24AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F24 · 峡谷铁索吊桥与输水压力管（S10-05）
## SA-08：声学混响区（REV_2, RT60=2.9s）与 7 大标准 LiminalPort3D 拼接端口。
## 统一坐标系：X in [0..16m], Y in [-8..+16m], Z in [0..48m]。

const F24Materials := preload("res://levels/liminal_64/batch_03/f24/F24Materials.gd")
const LiminalPort3DScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const LevelAnchor3DScript := preload("res://world/structure/LevelAnchor3D.gd")

const ENVELOPE_SIZE := Vector3(16.0, 24.0, 48.0)

@export_enum("A_Canonical", "B_DeckLiftedH1TrolleyC2", "C_BlowoutWaterCurtain") var variant_mode: int = 0:
	set(value):
		variant_mode = clampi(value, 0, 2)
		if Engine.is_editor_hint() and is_inside_tree():
			rebuild()

@export var build_collision: bool = true:
	set(value):
		build_collision = value
		if Engine.is_editor_hint() and is_inside_tree():
			rebuild()

var _ports: Dictionary = {}
var _trolley_marker: Node3D = null
var _deck_collar_w: Node3D = null
var _deck_collar_e: Node3D = null
var _blowout_jet: MeshInstance3D = null
var _current_deck_slot: int = 0
var _current_trolley_slot: int = 0


func shape_key() -> Array:
	return ["f24_acoustics_and_ports", variant_mode, build_collision]


func plan_kind() -> String:
	return "liminal_acoustics_ports"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(16.0, 0.0),
		Vector2(16.0, 48.0),
		Vector2(0.0, 48.0),
	])


func rebuild() -> void:
	_clear_generated_children()
	_ports.clear()
	_trolley_marker = null
	_deck_collar_w = null
	_deck_collar_e = null
	_blowout_jet = null

	_build_reverb_zone()
	_build_acoustic_anchors()
	_build_all_ports()

	match variant_mode:
		1:
			update_dynamic_conductance(1, 2)
		2:
			update_dynamic_conductance(0, 3)
		_:
			update_dynamic_conductance(0, 0)

	mesh_changed()


func _clear_generated_children() -> void:
	var to_remove: Array[Node] = []
	for child: Node in get_children():
		if child.has_meta(GENERATED_META):
			to_remove.append(child)
	for node: Node in to_remove:
		remove_child(node)
		node.queue_free()


func _mark_generated(node: Node) -> void:
	node.set_meta(GENERATED_META, true)


func _build_reverb_zone() -> void:
	var area := Area3D.new()
	area.name = "ReverbZone_CanyonSuspensionPenstock"
	area.position = Vector3(8.0, 4.0, 24.0)
	area.monitoring = true
	area.monitorable = true
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_2"
	area.reverb_bus_amount = 0.44
	area.reverb_bus_uniformity = 0.58
	area.add_to_group(&"reverb_zone")

	area.set_meta(&"structure_id", "F24")
	area.set_meta(&"reverb_tier", "REV_2")
	area.set_meta(&"rt60_seconds", 2.9)
	area.set_meta(&"room_size", 0.76)
	area.set_meta(&"damping", 0.36)
	area.set_meta(&"wet", 0.44)
	area.set_meta(&"predelay_msec", 145.0)
	area.set_meta(&"noise_floor_dba", 43.0)
	area.set_meta(&"noise_floor_source", "压力管高压湍流嗡震 (45-160Hz, 42dBA) + 悬索风鸣")
	area.set_meta(&"bridge_footstep_dba", 70.0)
	area.set_meta(&"anchorage_slip_dba", 84.0)
	area.set_meta(&"relief_jet_screech_dba", 90.0)
	area.set_meta(&"waveguide_waterhammer_hz", Vector2(30.0, 110.0))

	var shape_node := CollisionShape3D.new()
	shape_node.name = "ReverbBounds"
	var box := BoxShape3D.new()
	box.size = ENVELOPE_SIZE
	shape_node.shape = box
	area.add_child(shape_node)

	_mark_generated(area)
	add_child(area)


func _build_acoustic_anchors() -> void:
	var root := Node3D.new()
	root.name = "AcousticAnchors"
	_mark_generated(root)
	add_child(root)

	_add_acoustic_anchor(
		root,
		"F24_ACO_PenstockTurbulence",
		"ambient_floor",
		"压力管高压湍流嗡震底噪 45-160Hz (43 dBA)",
		Vector3(12.0, 4.5, 24.0),
		43.0
	)
	_add_acoustic_anchor(
		root,
		"F24_ACO_CableSolidWaveguide",
		"waveguide_cable",
		"主悬索与压力管双线固体声波导 30-110Hz (70 dBA)",
		Vector3(5.0, 6.5, 24.0),
		70.0
	)
	_add_acoustic_anchor(
		root,
		"F24_ACO_WestAnchorageSlip",
		"mechanical_source",
		"西桥塔铸铁锚碇张紧滑移声源 (84 dBA)",
		Vector3(8.0, 4.2, 2.5),
		84.0
	)
	_add_acoustic_anchor(
		root,
		"F24_ACO_ReliefValveJet",
		"transient_source",
		"黄铜泄压阀高压喷水啸叫 (90 dBA)",
		Vector3(12.0, 6.0, 32.0),
		90.0
	)
	_add_acoustic_anchor(
		root,
		"F24_ACO_TailraceEcho",
		"acoustic_reflector",
		"绝壁长尾回声与尾水渠前池折射 (145ms predelay)",
		Vector3(8.0, -4.0, 12.0),
		64.0
	)


func _add_acoustic_anchor(
	parent: Node3D,
	anchor_id: String,
	role: String,
	label_text: String,
	pos: Vector3,
	spl_dba: float
) -> void:
	var anchor: Node3D = LevelAnchor3DScript.new()
	anchor.name = anchor_id
	anchor.set("anchor_id", anchor_id)
	anchor.set("role", role)
	anchor.set("label", label_text)
	anchor.position = pos
	anchor.set_meta(&"spl_dba", spl_dba)
	parent.add_child(anchor)


func _build_all_ports() -> void:
	var ports_root := Node3D.new()
	ports_root.name = "LiminalPorts"
	_mark_generated(ports_root)
	add_child(ports_root)

	# 1. F24_W_E1: W / E1(+4m)
	var p_w_e1 := _create_port(
		ports_root,
		"F24_W_E1",
		"W",
		"E1(+4m)",
		Vector3(8.0, 4.0, 0.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.80, 1.00, 1.00, 0.90, 0.90]),
		PackedStringArray(["PressureBus", "MechanicalBus"]),
		"西侧铸铁锚碇索塔与吊桥/管顶马道入口；高压水幕冲断吊桥时 nav 降至 0.25"
	)
	_deck_collar_w = _build_anchorage_gallery_transition(p_w_e1, 1.0, false)

	# 2. F24_E_E1: E / E1(+4m)
	var p_e_e1 := _create_port(
		ports_root,
		"F24_E_E1",
		"E",
		"E1(+4m)",
		Vector3(8.0, 4.0, 48.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.80, 1.00, 1.00, 0.90, 0.90]),
		PackedStringArray(["PressureBus", "MechanicalBus"]),
		"东侧铸铁锚碇索塔与吊桥出口；高压水幕冲断吊桥时 nav 降至 0.25"
	)
	_deck_collar_e = _build_anchorage_gallery_transition(p_e_e1, -1.0, false)

	# 3. F24_E_E2: E / E2(+8m)
	var p_e_e2 := _create_port(
		ports_root,
		"F24_E_E2",
		"E",
		"E2(+8m)",
		Vector3(12.0, 8.0, 48.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.70, 0.95, 0.95, 0.90, 0.85]),
		PackedStringArray(["PressureBus", "OpticPulse"]),
		"东侧高位压力管顶猫道与气动滑车接驳口；H1(+4m) 升起齐平管顶时 nav 升至 0.92"
	)
	_build_anchorage_gallery_transition(p_e_e2, -1.0, true)

	# 4. F24_W_Em1: W / E-1(-4m)
	var p_w_em1 := _create_port(
		ports_root,
		"F24_W_Em1",
		"W",
		"E-1(-4m)",
		Vector3(8.0, -4.0, 0.0),
		"AP_Nave",
		Vector2(12.0, 8.0),
		PackedFloat32Array([0.80, 0.95, 0.85, 0.95, 0.25]),
		PackedStringArray(["WaterBus", "PressureBus"]),
		"西侧谷底尾水渠与双列压力管镇墩穿墙箍套（直连 F11/F04）"
	)
	_build_penstock_thrust_nave_transition(p_w_em1)

	# 5. F24_N_E0: N / E0(0m)
	var p_n_e0 := _create_port(
		ports_root,
		"F24_N_E0",
		"N",
		"E0(0m)",
		Vector3(0.0, 0.0, 24.0),
		"AP_Chasm",
		Vector2(24.0, 12.0),
		PackedFloat32Array([0.20, 1.00, 1.00, 0.95, 0.95]),
		PackedStringArray(["WindBus", "FogBus"]),
		"北侧峡谷深渊敞口截面与下层副索桥锚点"
	)
	_build_canyon_chasm_transition(p_n_e0, 1.0)

	# 6. F24_S_E0: S / E0(0m)
	var p_s_e0 := _create_port(
		ports_root,
		"F24_S_E0",
		"S",
		"E0(0m)",
		Vector3(16.0, 0.0, 24.0),
		"AP_Chasm",
		Vector2(24.0, 12.0),
		PackedFloat32Array([0.20, 1.00, 1.00, 0.95, 0.95]),
		PackedStringArray(["WindBus", "FogBus"]),
		"南侧峡谷深渊敞口截面与双列压力管伴行侧壁"
	)
	_build_canyon_chasm_transition(p_s_e0, -1.0)

	# 7. F24_UP_E3: UP / 峡谷顶
	var p_up_e3 := _create_port(
		ports_root,
		"F24_UP_E3",
		"UP",
		"E3(+12m)",
		Vector3(8.0, 12.0, 24.0),
		"AP_Shaft",
		Vector2(24.0, 16.0),
		PackedFloat32Array([0.00, 1.00, 1.00, 0.95, 1.00]),
		PackedStringArray(["WindBus", "OpticPulse"]),
		"24x16m 峡谷顶敞空天口与塔顶主索鞍座连梁"
	)
	_build_canyon_top_shaft_transition(p_up_e3)


func _create_port(
	parent: Node3D,
	port_id: String,
	face: String,
	elevation_tag: String,
	pos: Vector3,
	aperture_family: String,
	aperture_size: Vector2,
	conductance: PackedFloat32Array,
	buses: PackedStringArray,
	dynamic_note: String
) -> Marker3D:
	var port: Marker3D = LiminalPort3DScript.new()
	port.name = port_id
	port.position = pos
	port.set("port_id", port_id)
	port.set("face", face)
	port.set("elevation_tag", elevation_tag)
	port.set("aperture_family", aperture_family)
	port.set("aperture_size", aperture_size)
	port.set("conductance", conductance)
	port.set("buses", buses)
	port.set("dynamic_note", dynamic_note)
	parent.add_child(port)
	_ports[port_id] = port
	return port


func _build_anchorage_gallery_transition(
	port: Marker3D,
	inward_z: float,
	is_penstock_upper: bool
) -> Node3D:
	var granite_mat := F24Materials.deep_blue_granite_cliff()
	var plank_mat := F24Materials.grey_plank_and_pier()
	var tread_mat := F24Materials.brushed_steel_tread()
	var steel_mat := F24Materials.black_steel_cable_and_pipe()
	var valve_mat := F24Materials.brass_relief_valve()
	var ring_mat := F24Materials.bronze_copper_flow_ring()
	var stain_mat := F24Materials.verdigris_alkali_stain()
	var lamp_mat := F24Materials.anchor_gaslamp_glow()
	var jet_mat := F24Materials.high_pressure_water_jet()

	# 2.0m 纵深铸铁锚碇索塔石墩门槛
	_add_box_mesh(
		port,
		"AnchorageThreshold",
		Vector3(6.0, 0.55, 2.2),
		Vector3(0.0, -0.28, inward_z * 1.1),
		plank_mat,
		build_collision
	)
	# 拉丝亮钢踏沿（45°视觉边沿提示）
	_add_box_mesh(
		port,
		"BrushedSteelEdge",
		Vector3(5.6, 0.14, 0.35),
		Vector3(0.0, 0.07, inward_z * 2.05),
		tread_mat,
		false
	)

	# 两侧 2.0m 纵深重力方石桥塔侧墩与铸铁锚碇座
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"AnchorageTowerPier_" + ("R" if side > 0.0 else "L"),
			Vector3(1.2, 4.4, 2.2),
			Vector3(side * 3.4, 2.1, inward_z * 1.1),
			granite_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"AlkaliWaterStain_" + ("R" if side > 0.0 else "L"),
			Vector3(0.08, 1.4, 1.8),
			Vector3(side * 2.76, 1.1, inward_z * 1.1),
			stain_mat,
			false
		)
		# 悬索锚碇拉杆（细铁索禁投影）
		var cable := _add_cyl_mesh(
			port,
			"AnchorCable_" + ("R" if side > 0.0 else "L"),
			0.09,
			0.09,
			3.2,
			Vector3(side * 2.6, 2.8, inward_z * 1.6),
			steel_mat,
			false
		)
		cable.rotation_degrees = Vector3(inward_z * 32.0, 0.0, 0.0)
		cable.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 门楣钢梁 + 锚碇室煤气风灯
	_add_box_mesh(
		port,
		"TowerLintelBeam",
		Vector3(7.6, 0.55, 2.0),
		Vector3(0.0, 4.25, inward_z * 1.1),
		steel_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"AnchorGaslampGlobe",
		Vector3(0.30, 0.38, 0.30),
		Vector3(0.0, 3.78, inward_z * 1.1),
		lamp_mat,
		false
	)

	if is_penstock_upper:
		# 压力管顶青铜/红铜流向环 + 黄铜泄压阀 + C0-C3 气动滑车标桩
		_add_cyl_mesh(
			port,
			"PenstockFlowCollar",
			1.08,
			1.08,
			0.45,
			Vector3(0.0, -1.25, inward_z * 1.3),
			ring_mat,
			false
		)
		_add_cyl_mesh(
			port,
			"BrassReliefValveWheel",
			0.26,
			0.26,
			0.14,
			Vector3(-2.35, 1.15, inward_z * 1.3),
			valve_mat,
			false
		)

		var trolley := Node3D.new()
		trolley.name = "PneumaticTrolleyMarker"
		trolley.position = Vector3(0.0, 0.25, inward_z * 2.4)
		port.add_child(trolley)
		_add_box_mesh(
			trolley,
			"TrolleyCarriage",
			Vector3(1.4, 0.32, 1.2),
			Vector3.ZERO,
			tread_mat,
			false
		)
		_add_box_mesh(
			trolley,
			"TrolleyValveCap",
			Vector3(0.35, 0.22, 0.35),
			Vector3(0.0, 0.24, 0.0),
			valve_mat,
			false
		)
		_trolley_marker = trolley

		var jet := _add_box_mesh(
			port,
			"BlowoutWaterCurtain",
			Vector3(5.4, 3.6, 0.45),
			Vector3(-2.4, 1.8, inward_z * 2.6),
			jet_mat,
			false
		)
		jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		jet.visible = false
		_blowout_jet = jet
		return trolley

	# E1 吊桥端头可随 H0/H1 指示抬升的钢踏板衔接口
	var collar := Node3D.new()
	collar.name = "DeckElevationCollar"
	collar.position = Vector3(0.0, 0.0, inward_z * 2.15)
	port.add_child(collar)
	_add_box_mesh(
		collar,
		"BridgeDeckTransitionPlate",
		Vector3(3.0, 0.26, 1.2),
		Vector3.ZERO,
		tread_mat,
		false
	)
	_add_box_mesh(
		collar,
		"BridgeFlowIndicator",
		Vector3(3.15, 0.14, 0.24),
		Vector3(0.0, 0.18, 0.0),
		ring_mat,
		false
	)
	return collar


func _build_penstock_thrust_nave_transition(port: Marker3D) -> void:
	var granite_mat := F24Materials.deep_blue_granite_cliff()
	var plank_mat := F24Materials.grey_plank_and_pier()
	var steel_mat := F24Materials.black_steel_cable_and_pipe()
	var ring_mat := F24Materials.bronze_copper_flow_ring()
	var stain_mat := F24Materials.verdigris_alkali_stain()
	var valve_mat := F24Materials.brass_relief_valve()

	# 谷底尾水渠干道地板与混凝土镇墩基座
	_add_box_mesh(
		port,
		"TailraceFloorSlab",
		Vector3(12.0, 0.7, 2.8),
		Vector3(0.0, -0.35, 1.4),
		plank_mat,
		build_collision
	)

	# 两侧镇墩翼墙 + 双列 2.0m 径铆接压力管穿墙圆管箍套（防漏光）
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"ThrustBlockPier_" + ("R" if side > 0.0 else "L"),
			Vector3(1.6, 8.2, 2.8),
			Vector3(side * 6.4, 4.0, 1.4),
			granite_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"ThrustAlkaliBand_" + ("R" if side > 0.0 else "L"),
			Vector3(0.12, 2.4, 2.4),
			Vector3(side * 5.56, 1.4, 1.4),
			stain_mat,
			false
		)

		var pipe_sleeve := _add_cyl_mesh(
			port,
			"PenstockWallSleeve_" + ("R" if side > 0.0 else "L"),
			1.18,
			1.18,
			2.4,
			Vector3(side * 2.8, 5.2, 1.2),
			steel_mat,
			build_collision
		)
		pipe_sleeve.rotation_degrees = Vector3(90.0, 0.0, 0.0)

		var copper_collar := _add_cyl_mesh(
			port,
			"PenstockCopperRing_" + ("R" if side > 0.0 else "L"),
			1.26,
			1.26,
			0.36,
			Vector3(side * 2.8, 5.2, 2.15),
			ring_mat,
			false
		)
		copper_collar.rotation_degrees = Vector3(90.0, 0.0, 0.0)

	_add_cyl_mesh(
		port,
		"TailraceDrainValve",
		0.30,
		0.30,
		0.20,
		Vector3(0.0, 1.2, 1.8),
		valve_mat,
		false
	)


func _build_canyon_chasm_transition(port: Marker3D, inward_x: float) -> void:
	var granite_mat := F24Materials.deep_blue_granite_cliff()
	var steel_mat := F24Materials.black_steel_cable_and_pipe()
	var stain_mat := F24Materials.verdigris_alkali_stain()

	# 24×12m 峡谷深渊两侧绝壁限框与副索桥横拉锚杆
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"ChasmCliffEdge_" + ("S" if side > 0.0 else "N"),
			Vector3(1.4, 12.0, 1.8),
			Vector3(inward_x * 0.7, 5.5, side * 12.6),
			granite_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"CliffSeepStain_" + ("S" if side > 0.0 else "N"),
			Vector3(1.5, 2.6, 0.12),
			Vector3(inward_x * 0.75, 2.0, side * 11.65),
			stain_mat,
			false
		)

	var guy_wire := _add_cyl_mesh(
		port,
		"SubBridgeGuyCable",
		0.07,
		0.07,
		23.6,
		Vector3(inward_x * 0.85, 0.25, 0.0),
		steel_mat,
		false
	)
	guy_wire.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	guy_wire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_canyon_top_shaft_transition(port: Marker3D) -> void:
	var steel_mat := F24Materials.black_steel_cable_and_pipe()
	var ring_mat := F24Materials.bronze_copper_flow_ring()

	# 24×16m 峡谷顶敞空天口主索鞍座连梁（细构禁投影、零遮挡）
	for side: float in [-1.0, 1.0]:
		var beam_z := _add_box_mesh(
			port,
			"TopCableTieBeam_" + ("S" if side > 0.0 else "N"),
			Vector3(15.6, 0.45, 0.65),
			Vector3(0.0, 0.0, side * 12.0),
			steel_mat,
			false
		)
		beam_z.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var saddle := _add_box_mesh(
			port,
			"CableSaddleCap_" + ("E" if side > 0.0 else "W"),
			Vector3(0.75, 0.55, 24.0),
			Vector3(side * 7.8, 0.1, 0.0),
			ring_mat,
			false
		)
		saddle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _add_box_mesh(
	parent: Node3D,
	mesh_name: String,
	size: Vector3,
	pos: Vector3,
	mat: Material,
	with_collision: bool
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

	if with_collision:
		var body := StaticBody3D.new()
		body.name = mesh_name + "_Col"
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)

	return mi


func _add_cyl_mesh(
	parent: Node3D,
	mesh_name: String,
	top_radius: float,
	bottom_radius: float,
	height: float,
	pos: Vector3,
	mat: Material,
	with_collision: bool
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = mesh_name
	var cyl := CylinderMesh.new()
	cyl.top_radius = top_radius
	cyl.bottom_radius = bottom_radius
	cyl.height = height
	cyl.radial_segments = 12
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)

	if with_collision:
		var body := StaticBody3D.new()
		body.name = mesh_name + "_Col"
		var cs := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = maxf(top_radius, bottom_radius)
		shape.height = height
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)

	return mi


## 根据吊桥中段刚性升降档位 deck_slot (0=H0 0m, 1=H1 +4.0m齐平管顶)
## 与管顶气动滑车档位 trolley_slot (0..3 对应 C0..C3，每步 4.0m)
## 动态更新 7 端口导通率与指示件位置。
## 注意：严格不调用 mesh_changed()，避免触发外部重建环。
func update_dynamic_conductance(deck_slot: int, trolley_slot: int) -> Array[Dictionary]:
	_current_deck_slot = clampi(deck_slot, 0, 1)
	_current_trolley_slot = clampi(trolley_slot, 0, 3)

	var lift_y: float = 0.0 if _current_deck_slot == 0 else 0.9
	if _deck_collar_w != null:
		_deck_collar_w.position.y = lift_y
		_deck_collar_w.visible = (variant_mode != 2)
	if _deck_collar_e != null:
		_deck_collar_e.position.y = lift_y
		_deck_collar_e.visible = (variant_mode != 2)

	if _trolley_marker != null:
		_trolley_marker.position.z = -2.4 - float(_current_trolley_slot) * 4.0

	if _blowout_jet != null:
		_blowout_jet.visible = (variant_mode == 2)

	var e1_cond := PackedFloat32Array([0.80, 1.00, 1.00, 0.90, 0.90])
	var e2_cond := PackedFloat32Array([0.70, 0.95, 0.95, 0.90, 0.85])
	var em1_cond := PackedFloat32Array([0.80, 0.95, 0.85, 0.95, 0.25])
	var e1_note := "H0 常态吊桥通行，主索稳定"
	var e2_note := "管顶猫道 C%d 滑车就位" % _current_trolley_slot
	var em1_note := "尾水渠与镇墩双列压力管常通"

	if variant_mode == 2:
		e1_cond = PackedFloat32Array([0.25, 0.92, 0.72, 0.96, 0.98])
		e2_cond = PackedFloat32Array([0.35, 0.90, 0.70, 0.96, 0.95])
		em1_cond = PackedFloat32Array([0.55, 0.92, 0.80, 0.96, 0.35])
		e1_note = "法兰胶垫冲毁形成永久失控高压水幕，吊桥双向中断"
		e2_note = "泄压阀失控高压水幕横扫，管顶通道受阻"
		em1_note = "下游泄洪增压，尾水渠涉水降速"
	elif _current_deck_slot == 1:
		e1_cond = PackedFloat32Array([0.65, 1.00, 1.00, 0.92, 0.92])
		e2_cond = PackedFloat32Array([0.92, 0.95, 0.95, 0.92, 0.75])
		e1_note = "H1(+4.0m) 吊桥中段抬升接管顶栈道，低位平直段断开"
		e2_note = "H1 齐平管顶且气动滑车位于 C%d，高位全通" % _current_trolley_slot
		if _current_trolley_slot == 2:
			e2_note = "OpticPulse 锁定滑车 C2 放垂直梯连通下层悬索，F17 稳流 W2"

	_apply_port_state("F24_W_E1", e1_cond, e1_note)
	_apply_port_state("F24_E_E1", e1_cond, e1_note)
	_apply_port_state("F24_E_E2", e2_cond, e2_note)
	_apply_port_state("F24_W_Em1", em1_cond, em1_note)

	var snapshot: Array[Dictionary] = []
	for pid: String in _ports.keys():
		var p: Marker3D = _ports[pid]
		snapshot.append({
			"port_id": pid,
			"conductance": p.get("conductance"),
			"dynamic_note": p.get("dynamic_note"),
			"deck_slot": _current_deck_slot,
			"trolley_slot": _current_trolley_slot,
		})
	return snapshot


func sync_ports_for_state(deck_slot: int, trolley_slot: int) -> Array[Dictionary]:
	return update_dynamic_conductance(deck_slot, trolley_slot)


func _apply_port_state(port_id: String, conductance: PackedFloat32Array, note: String) -> void:
	if not _ports.has(port_id):
		return
	var port: Marker3D = _ports[port_id]
	port.set("conductance", conductance)
	port.set("dynamic_note", note)
