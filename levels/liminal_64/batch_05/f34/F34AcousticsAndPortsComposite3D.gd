@tool
class_name F34AcousticsAndPortsComposite3D
extends "res://world/structure/StructurePiece3D.gd"

## F34 · 地下盐矿大教堂与木构排架（S08-07）
## SA-08：声学混响区（REV_3, RT60=4.9s）与 7 大标准 LiminalPort3D 拼接端口。
## 统一坐标系：X in [0..28m], Y in [-16..+4m], Z in [0..44m]。

signal port_conductance_changed(port_id: String, conductance: Array)

const F34Materials := preload("res://levels/liminal_64/batch_05/f34/F34Materials.gd")
const LiminalPort3DScript := preload("res://levels/liminal_64/LiminalPort3D.gd")
const LevelAnchor3DScript := preload("res://world/structure/LevelAnchor3D.gd")

const REVERB_VOLUME_SIZE := Vector3(28.0, 20.0, 44.0)

@export_enum("A_CanonicalSaltCathedral", "B_OpticPressureLiftS3", "C_ClockCounterStepCLK4") var variant_mode: int = 0:
	set(value):
		var clamped := clampi(value, 0, 2)
		if variant_mode == clamped:
			return
		variant_mode = clamped
		if Engine.is_editor_hint() and is_inside_tree():
			mesh_changed()

@export var build_collision: bool = true:
	set(value):
		if build_collision == value:
			return
		build_collision = value
		if Engine.is_editor_hint() and is_inside_tree():
			mesh_changed()

var _ports: Dictionary = {}
var _trestle_bridge_e: Node3D = null
var _trestle_bridge_w: Node3D = null
var _chandelier_prism: MeshInstance3D = null
var _current_trestle_slot: int = 1


func _ready() -> void:
	if Engine.is_editor_hint():
		set_notify_local_transform(true)
	if _try_bind_existing_children():
		_built_inputs = input_hash()
		Queue.remember(self)
		_apply_variant_trestle_slot(false)
		return
	super._ready()


func shape_key() -> Array:
	return ["f34_acoustics_and_ports", variant_mode, build_collision]


func plan_kind() -> String:
	return "liminal_acoustics_ports"


func plan_outline() -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(28.0, 0.0),
		Vector2(28.0, 44.0),
		Vector2(0.0, 44.0),
	])


func rebuild() -> void:
	_clear_generated_children()
	_ports.clear()
	_trestle_bridge_e = null
	_trestle_bridge_w = null
	_chandelier_prism = null

	_build_reverb_zone()
	_build_acoustic_anchors()
	_build_all_ports()
	_apply_variant_trestle_slot(false)


func _try_bind_existing_children() -> bool:
	var reverb_node := get_node_or_null("ReverbZone_SaltCathedral")
	var ports_root := get_node_or_null("LiminalPorts")
	if reverb_node == null or ports_root == null:
		return false

	_ports.clear()
	var expected_ids: Array[String] = [
		"F34_N_E0",
		"F34_S_E0",
		"F34_E_E1",
		"F34_W_E1",
		"F34_W_E2",
		"F34_E_Em1",
		"F34_UP_E3",
	]
	for pid: String in expected_ids:
		var p := ports_root.get_node_or_null(pid) as Marker3D
		if p == null:
			return false
		_ports[pid] = p

	_trestle_bridge_e = ports_root.get_node_or_null("F34_E_E1/RetractableTimberTruss") as Node3D
	_trestle_bridge_w = ports_root.get_node_or_null("F34_W_E1/RetractableTimberTruss") as Node3D
	_chandelier_prism = ports_root.get_node_or_null("F34_UP_E3/SaltCrystalPrismRing") as MeshInstance3D
	return true


func _apply_variant_trestle_slot(emit_signals: bool) -> void:
	var slot: int = 1
	match variant_mode:
		1:
			slot = 3
		2:
			slot = 2
		_:
			slot = 1
	_apply_trestle_state_internal(slot, emit_signals)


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
	area.name = "ReverbZone_SaltCathedral"
	area.position = Vector3(14.0, -6.0, 22.0)
	area.monitoring = true
	area.monitorable = true
	area.reverb_bus_enabled = true
	area.reverb_bus_name = &"REV_3"
	area.reverb_bus_amount = 0.62
	area.reverb_bus_uniformity = 0.80
	area.add_to_group(&"reverb_zone")

	area.set_meta(&"structure_id", "F34")
	area.set_meta(&"reverb_tier", "REV_3")
	area.set_meta(&"rt60", 4.9)
	area.set_meta(&"rt60_seconds", 4.9)
	area.set_meta(&"room_size", 0.93)
	area.set_meta(&"damping", 0.34)
	area.set_meta(&"wet", 0.62)
	area.set_meta(&"predelay_msec", 126.0)
	area.set_meta(&"noise_floor_dba", 31.0)
	area.set_meta(&"noise_floor_source", "岩盐地压蠕变微响 (30-90Hz) 与干涩木纹松弛底噪")
	area.set_meta(&"salt_crunch_step_dba", 60.0)
	area.set_meta(&"wedge_crack_dba", 81.0)
	area.set_meta(&"minecart_bumper_dba", 85.0)
	area.set_meta(&"waveguide_chisel_hz", Vector2(1200.0, 4000.0))

	var shape_node := CollisionShape3D.new()
	shape_node.name = "ReverbBounds"
	var box := BoxShape3D.new()
	box.size = REVERB_VOLUME_SIZE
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
		"F34_ACO_RockSaltCreepFloor",
		"ambient_floor",
		"岩盐地压蠕变微响 30-90Hz 与干木松弛底噪 (31 dBA)",
		Vector3(14.0, -4.0, 22.0),
		31.0
	)
	_add_acoustic_anchor(
		root,
		"F34_ACO_SaltCrystalCrunch",
		"acoustic_reflector",
		"结晶盐坪脆踏与 4.9s 共鸣厅全向反射 (60 dBA)",
		Vector3(14.0, 0.2, 22.0),
		60.0
	)
	_add_acoustic_anchor(
		root,
		"F34_ACO_CribbingWedgeCrack",
		"transient_source",
		"井字叠木排架承重木楔崩裂瞬态 (81 dBA)",
		Vector3(6.0, 2.0, 22.0),
		81.0
	)
	_add_acoustic_anchor(
		root,
		"F34_ACO_SaltCartBumper",
		"transient_source",
		"盐矿车撞挡器与矿井铜铃单响前兆 (85 dBA)",
		Vector3(22.0, -3.5, 22.0),
		85.0
	)
	_add_acoustic_anchor(
		root,
		"F34_ACO_ChiselChuteWaveguide",
		"waveguide_shaft",
		"垂直通风溜井 1.2-4kHz 钢钎凿击金属钟鸣预警波导",
		Vector3(14.0, 3.2, 22.0),
		72.0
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

	# 1. F34_N_E0: (14, 0, 0)
	var p_n_e0 := _create_port(
		ports_root,
		"F34_N_E0",
		"N",
		"E0(0m)",
		Vector3(14.0, 0.0, 0.0),
		"AP_Chasm",
		Vector2(16.0, 12.0),
		PackedFloat32Array([0.95, 0.85, 0.90, 0.95, 0.30]),
		PackedStringArray(["PressureBus", "OpticPulse"]),
		"北侧盐矿主殿叠木井字垛框与盐霜渐变石膏裙边口"
	)
	_build_salt_nave_chasm_transition(p_n_e0, 1.0)

	# 2. F34_S_E0: (14, 0, 44)
	var p_s_e0 := _create_port(
		ports_root,
		"F34_S_E0",
		"S",
		"E0(0m)",
		Vector3(14.0, 0.0, 44.0),
		"AP_Chasm",
		Vector2(16.0, 12.0),
		PackedFloat32Array([0.95, 0.85, 0.90, 0.95, 0.30]),
		PackedStringArray(["PressureBus", "OpticPulse"]),
		"南侧盐矿主殿叠木井字垛框与盐雕阶梯口"
	)
	_build_salt_nave_chasm_transition(p_s_e0, -1.0)

	# 3. F34_E_E1: (28, 4, 22)
	var p_e_e1 := _create_port(
		ports_root,
		"F34_E_E1",
		"E",
		"E1(+4m)",
		Vector3(28.0, 4.0, 22.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.90, 0.85, 0.85, 0.90, 0.65]),
		PackedStringArray(["PressureBus", "ClockPulse"]),
		"东侧贴壁木构排架栈道与伸缩木桁天桥接口"
	)
	_trestle_bridge_e = _build_cribbing_gallery_transition(p_e_e1, -1.0, true)

	# 4. F34_W_E1: (0, 4, 22)
	var p_w_e1 := _create_port(
		ports_root,
		"F34_W_E1",
		"W",
		"E1(+4m)",
		Vector3(0.0, 4.0, 22.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.90, 0.85, 0.85, 0.90, 0.65]),
		PackedStringArray(["PressureBus", "ClockPulse"]),
		"西侧贴壁木构排架栈道与明敷红铜气管接口（通 F35）"
	)
	_trestle_bridge_w = _build_cribbing_gallery_transition(p_w_e1, 1.0, true)

	# 5. F34_W_E2: (0, 4, 12)
	var p_w_e2 := _create_port(
		ports_root,
		"F34_W_E2",
		"W",
		"E2(+4m)",
		Vector3(0.0, 4.0, 12.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.85, 0.85, 0.90, 0.90, 0.85]),
		PackedStringArray(["OpticPulse", "PressureBus"]),
		"西侧高位盐雕祭坛露台与绞盘台口；S3 光学抬升时全通"
	)
	_build_cribbing_gallery_transition(p_w_e2, 1.0, false)

	# 6. F34_E_Em1: (28, -4, 22)
	var p_e_em1 := _create_port(
		ports_root,
		"F34_E_Em1",
		"E",
		"E-1(-4m)",
		Vector3(28.0, -4.0, 22.0),
		"AP_Gallery",
		Vector2(6.0, 4.0),
		PackedFloat32Array([0.75, 0.80, 0.65, 0.90, 0.15]),
		PackedStringArray(["PressureBus"]),
		"东侧采空区卤水沟盖板与原木垛间穿行道口"
	)
	_build_cribbing_gallery_transition(p_e_em1, -1.0, false)

	# 7. F34_UP_E3: (14, 4, 22)
	var p_up_e3 := _create_port(
		ports_root,
		"F34_UP_E3",
		"UP",
		"E3(+4m)",
		Vector3(14.0, 4.0, 22.0),
		"AP_Shaft",
		Vector2(8.0, 8.0),
		PackedFloat32Array([0.00, 0.90, 0.70, 0.90, 1.00]),
		PackedStringArray(["OpticPulse", "WindBus"]),
		"8x8m 穹顶原木顶撑通风溜井与盐晶吊灯分光口（向 F40 输出 OPT_S）"
	)
	_chandelier_prism = _build_salt_vent_shaft_transition(p_up_e3)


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


func _build_salt_nave_chasm_transition(port: Marker3D, inward_z: float) -> void:
	var floor_mat := F34Materials.dark_brown_salt_floor()
	var wall_mat := F34Materials.pale_chiseled_rock_salt_wall()
	var crib_mat := F34Materials.brine_soaked_spruce_cribbing()
	var edge_mat := F34Materials.pure_white_salt_crust_edge()
	var sign_mat := F34Materials.brass_winch_and_porcelain_sign()
	var lamp_mat := F34Materials.warm_mine_lamp_glass()
	var brine_mat := F34Materials.shallow_brine_pool()

	# 盐岩地坪门槛 + 浅卤水导流槽
	_add_box_mesh(
		port,
		"SaltFloorThreshold",
		Vector3(16.0, 0.60, 2.6),
		Vector3(0.0, -0.30, inward_z * 1.3),
		floor_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"SaltCrustEdgeLine",
		Vector3(15.4, 0.14, 0.36),
		Vector3(0.0, 0.07, inward_z * 2.4),
		edge_mat,
		false
	)
	var brine_groove := _add_box_mesh(
		port,
		"ShallowBrineChannel",
		Vector3(14.8, 0.08, 0.70),
		Vector3(0.0, 0.02, inward_z * 0.55),
		brine_mat,
		false
	)
	brine_groove.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# 两侧叠木井字垛框柱墩（整体包络盒防卡缝）+ 岩盐裙边 + 矿灯牌
	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"CribbingTowerPier_" + ("R" if side > 0.0 else "L"),
			Vector3(2.2, 10.4, 2.4),
			Vector3(side * 8.6, 5.1, inward_z * 1.2),
			crib_mat,
			build_collision
		)
		_add_box_mesh(
			port,
			"SaltPlasterSkirt_" + ("R" if side > 0.0 else "L"),
			Vector3(0.55, 9.6, 2.2),
			Vector3(side * 7.35, 4.7, inward_z * 1.2),
			wall_mat,
			false
		)
		_add_box_mesh(
			port,
			"PorcelainDriftSign_" + ("R" if side > 0.0 else "L"),
			Vector3(0.14, 0.55, 0.42),
			Vector3(side * 7.05, 2.4, inward_z * 0.8),
			sign_mat,
			false
		)
		_add_box_mesh(
			port,
			"MineLampSconce_" + ("R" if side > 0.0 else "L"),
			Vector3(0.28, 0.36, 0.28),
			Vector3(side * 7.0, 3.4, inward_z * 1.1),
			lamp_mat,
			false
		)


func _build_cribbing_gallery_transition(
	port: Marker3D,
	inward_x: float,
	has_retractable_truss: bool
) -> Node3D:
	var crib_mat := F34Materials.brine_soaked_spruce_cribbing()
	var wall_mat := F34Materials.pale_chiseled_rock_salt_wall()
	var edge_mat := F34Materials.pure_white_salt_crust_edge()
	var pipe_mat := F34Materials.red_copper_air_pipe()
	var sign_mat := F34Materials.brass_winch_and_porcelain_sign()

	# 平顶 1.20m 以上木排架栈道门槛 + 纯白盐霜析出木缘
	_add_box_mesh(
		port,
		"CribbingGalleryDeck",
		Vector3(2.2, 0.45, 6.0),
		Vector3(inward_x * 1.1, -0.22, 0.0),
		crib_mat,
		build_collision
	)
	_add_box_mesh(
		port,
		"PureWhiteSaltRim",
		Vector3(0.36, 0.16, 5.8),
		Vector3(inward_x * 2.0, 0.08, 0.0),
		edge_mat,
		false
	)

	for side: float in [-1.0, 1.0]:
		_add_box_mesh(
			port,
			"SaltGalleryPier_" + ("S" if side > 0.0 else "N"),
			Vector3(1.6, 4.2, 1.1),
			Vector3(inward_x * 0.8, 2.1, side * 3.35),
			wall_mat,
			build_collision
		)

	_add_box_mesh(
		port,
		"CribbingHeaderTimber",
		Vector3(1.6, 0.55, 7.6),
		Vector3(inward_x * 0.8, 4.2, 0.0),
		crib_mat,
		build_collision
	)
	# 明敷红铜气管（通 F35，零阴影）
	var air_pipe := _add_cyl_mesh(
		port,
		"RedCopperAirPipe",
		0.14,
		0.14,
		5.6,
		Vector3(inward_x * 1.2, 3.65, 0.0),
		pipe_mat,
		false
	)
	air_pipe.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	air_pipe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_add_cyl_mesh(
		port,
		"BrassWinchCapstan",
		0.22,
		0.22,
		0.40,
		Vector3(inward_x * 1.4, 0.45, -2.5),
		sign_mat,
		false
	)

	if has_retractable_truss:
		var truss := Node3D.new()
		truss.name = "RetractableTimberTruss"
		truss.position = Vector3(inward_x * 2.4, 0.04, 0.0)
		port.add_child(truss)
		_add_box_mesh(
			truss,
			"TrussTimberDeck",
			Vector3(3.4, 0.32, 2.2),
			Vector3.ZERO,
			crib_mat,
			false
		)
		_add_box_mesh(
			truss,
			"TrussSaltCrustEdge",
			Vector3(3.5, 0.12, 0.24),
			Vector3(0.0, 0.18, 0.98),
			edge_mat,
			false
		)
		return truss

	return null


func _build_salt_vent_shaft_transition(port: Marker3D) -> MeshInstance3D:
	var crib_mat := F34Materials.brine_soaked_spruce_cribbing()
	var edge_mat := F34Materials.pure_white_salt_crust_edge()
	var crystal_mat := F34Materials.salt_crystal_chandelier_glass()

	# 8×8m 穹顶原木顶撑通风溜井框 + 中央盐晶分光吊灯环（零碰撞、零阴影）
	for side: float in [-1.0, 1.0]:
		var beam_ns := _add_box_mesh(
			port,
			"VentBeamNS_" + ("S" if side > 0.0 else "N"),
			Vector3(8.6, 0.50, 0.55),
			Vector3(0.0, 0.0, side * 4.2),
			crib_mat,
			false
		)
		beam_ns.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var beam_ew := _add_box_mesh(
			port,
			"VentBeamEW_" + ("E" if side > 0.0 else "W"),
			Vector3(0.55, 0.50, 8.6),
			Vector3(side * 4.2, 0.0, 0.0),
			edge_mat,
			false
		)
		beam_ew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var prism := _add_cyl_mesh(
		port,
		"SaltCrystalPrismRing",
		1.4,
		0.9,
		1.2,
		Vector3(0.0, -1.2, 0.0),
		crystal_mat,
		false
	)
	prism.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return prism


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


## 根据重木排架 4 档运盐升降台与伸缩木桁天桥档位 slot (0..3 对应 S0..S3)
## 动态更新 7 端口导通率与木桥伸展状态，并发射 port_conductance_changed。
func set_trestle_state(slot: int) -> Array[Dictionary]:
	return _apply_trestle_state_internal(slot, true)


func update_dynamic_conductance(slot: int) -> Array[Dictionary]:
	return _apply_trestle_state_internal(slot, true)


func _apply_trestle_state_internal(slot: int, emit_signals: bool) -> Array[Dictionary]:
	_current_trestle_slot = clampi(slot, 0, 3)

	var ext_dist: float = float(_current_trestle_slot) * 1.2
	if _trestle_bridge_e != null:
		_trestle_bridge_e.position.x = -2.0 - ext_dist
		_trestle_bridge_e.visible = (_current_trestle_slot > 0)
	if _trestle_bridge_w != null:
		var w_ext: float = ext_dist if _current_trestle_slot != 2 else (ext_dist * 0.5)
		_trestle_bridge_w.position.x = 2.0 + w_ext
		_trestle_bridge_w.visible = (_current_trestle_slot > 0)

	if _chandelier_prism != null:
		_chandelier_prism.rotation_degrees.y = float(_current_trestle_slot) * 30.0

	var ns_cond := PackedFloat32Array([0.95, 0.85, 0.90, 0.95, 0.30])
	var e1_cond := PackedFloat32Array([0.90, 0.85, 0.85, 0.90, 0.65])
	var w1_cond := PackedFloat32Array([0.90, 0.85, 0.85, 0.90, 0.65])
	var w2_cond := PackedFloat32Array([0.85, 0.85, 0.90, 0.90, 0.85])
	var em1_cond := PackedFloat32Array([0.75, 0.80, 0.65, 0.90, 0.15])

	var ns_note := "S%d 盐矿大教堂主殿常通" % _current_trestle_slot
	var e1_note := "S%d 东侧木构排架栈道" % _current_trestle_slot
	var w1_note := "S%d 西侧木构排架栈道" % _current_trestle_slot
	var w2_note := "S%d 高位盐雕祭坛露台" % _current_trestle_slot
	var em1_note := "S%d 底层采空区卤水沟道" % _current_trestle_slot

	match _current_trestle_slot:
		0:
			e1_cond[0] = 0.75
			w1_cond[0] = 0.75
			w2_cond[0] = 0.60
			em1_cond[0] = 0.92
			e1_note = "S0 泄压 P0 抱死缩桥，向 F35 发 P0"
			w1_note = "S0 泄压缩桥，需走外围盐岩螺旋斜坡"
			w2_note = "S0 升降台沉底，高位祭坛露台断开"
			em1_note = "S0 底层原木垛间与卤水沟道全通"
		2:
			e1_cond[0] = 0.95
			w1_cond[0] = 0.88
			w2_cond[0] = 0.92
			em1_cond[0] = 0.85
			e1_note = "S2 响应 F38 CLK_4：两侧吊笼反相步进成阶梯跳台"
			w1_note = "S2 响应 F38 CLK_4：反相阶梯跳台可逐级跨跃"
		3:
			ns_cond[0] = 0.98
			e1_cond[0] = 0.95
			w1_cond[0] = 0.95
			w2_cond[0] = 0.98
			em1_cond[0] = 0.70
			e1_note = "S3(F37 P2 + F38 OpticPulse)：伸缩木桥全伸 4m"
			w1_note = "S3 盐晶二次分光向 F40 输 OPT_S，向 F35 透传 P2"
			w2_note = "S3 运盐升降台顶升就位，高位祭坛露台全通"

	_apply_port_state("F34_N_E0", ns_cond, ns_note, emit_signals)
	_apply_port_state("F34_S_E0", ns_cond, ns_note, emit_signals)
	_apply_port_state("F34_E_E1", e1_cond, e1_note, emit_signals)
	_apply_port_state("F34_W_E1", w1_cond, w1_note, emit_signals)
	_apply_port_state("F34_W_E2", w2_cond, w2_note, emit_signals)
	_apply_port_state("F34_E_Em1", em1_cond, em1_note, emit_signals)

	var snapshot: Array[Dictionary] = []
	for pid: String in _ports.keys():
		var p: Marker3D = _ports[pid]
		snapshot.append({
			"port_id": pid,
			"conductance": p.get("conductance"),
			"dynamic_note": p.get("dynamic_note"),
			"trestle_slot": _current_trestle_slot,
		})
	return snapshot


func _apply_port_state(
	port_id: String,
	conductance: PackedFloat32Array,
	note: String,
	emit_signals: bool
) -> void:
	if not _ports.has(port_id):
		return
	var port: Marker3D = _ports[port_id]
	port.set("conductance", conductance)
	port.set("dynamic_note", note)
	if emit_signals:
		var cond_arr: Array = []
		for v: float in conductance:
			cond_arr.append(v)
		port_conductance_changed.emit(port_id, cond_arr)
